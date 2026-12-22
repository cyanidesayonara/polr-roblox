--!strict
-- Films the game itself without Studio: the real server and client scripts
-- played headless (tests/lib/fake_party.luau), drawn a frame at a time
-- (tools/lib/photo.luau) and joined into an MP4. Every dog is walked by
-- the game's own bots, yours too (the away autopilot). Needs node with
-- Playwright, a Chrome and ffmpeg on the path. Run from the repo root:
--   lune run tools/film                             -- 5 s of Fetch
--   lune run tools/film --round=Tio --festive --seconds=6
--   lune run tools/film --title                     -- the flyover
--   lune run tools/film --round=Tag --friend=a06    -- a second person
-- Flags: --round=, --device=, --friend= (a second person's device, filmed
-- side by side in the same game), --title (from the first frame), --at=
-- (seconds of play before it rolls, 24: the autopilot takes over at 20),
-- --seconds=, --fps=, --festive, --jobs= (4), --out= (default
-- out/film/<round>.mp4).
-- For looking at motion and showing it round. The world is drawn by our
-- renderer, not Roblox: never publish this as footage of the game.
local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")

local Party = require("../tests/lib/fake_party") :: any
local Photo = require("./lib/photo") :: any

local AUTOPILOT = 20 -- s idle before the bot walks your dog, the least allowed
local ROLL_AT = 24
local LOAD = 0.1 -- s

local flags: { [string]: string } = {}
for _, arg in process.args do
	local key, value = string.match(arg, "^%-%-([%w%-]+)=(.*)$")
	if key and value then
		flags[key] = value
	elseif string.sub(arg, 1, 2) == "--" then
		flags[string.sub(arg, 3)] = "true"
	else
		print(`unknown argument: {arg}`)
		process.exit(2)
	end
end

local round = flags.round or "Fetch"
local seconds = tonumber(flags.seconds) or 5
local fps = tonumber(flags.fps) or 20
local jobs = tonumber(flags.jobs) or 4
local at = tonumber(flags.at) or (if flags.title then LOAD else ROLL_AT)
local out = flags.out or `out/film/{string.lower(round)}.mp4`
local dir = (string.gsub(out, "%.%w+$", "")) .. "-frames"
local frames = math.floor(seconds * fps)

-- One worker: plays the whole game and draws every jobs-th frame of it.
local function draw(worker: number)
	local party = Party.new({
		net_attributes = {
			Round = round,
			Festive = flags.festive ~= nil,
			AwaySeconds = AUTOPILOT,
		},
	})
	local guests = {
		Party.join(party, {
			name = "Anna",
			id = 1001,
			device = flags.device or "desktop",
			load = LOAD,
			fps = 60,
		}),
	}
	if flags.friend then
		table.insert(
			guests,
			Party.join(party, {
				name = "Biel",
				id = 1002,
				device = flags.friend,
				load = LOAD,
				fps = 60,
			})
		)
	end
	Party.run(party, at)
	for k = 0, frames - 1 do
		Party.run(party, 1 / fps)
		if k % jobs == worker then
			for g, guest in guests do
				local place = guest.place
				-- The autopilot is the film crew's, not part of the picture.
				place.player:SetAttribute("Away", false)
				local name = string.format("%d-%04d", g, k)
				local pieces = Photo.pieces(place)
				fs.writeFile(`{dir}/{name}-world.png`, Photo.world(place, pieces, false))
				fs.writeFile(
					`{dir}/{name}.html`,
					Photo.html(place, pieces, name, `{name}-world.png`)
				)
			end
		end
	end
end

if flags.worker then
	draw(tonumber(flags.worker) :: number)
	process.exit(0)
end

local function run(program: string, args: { string })
	local done = process.exec(program, args)
	assert(done.ok, `{program} failed: {done.stderr}`)
end

if fs.isDir(dir) then
	fs.removeDir(dir)
end
fs.writeDir(dir)
local left = jobs
local failed: string? = nil
for worker = 0, jobs - 1 do
	task.spawn(function()
		local args = { "run", "tools/film" }
		for key, value in flags do
			table.insert(args, `--{key}={value}`)
		end
		table.insert(args, `--worker={worker}`)
		local done = process.exec("lune", args)
		if not done.ok then
			failed = done.stderr
		end
		left -= 1
	end)
end
while left > 0 do
	task.wait(0.2)
end
assert(failed == nil, failed)

run("node", { "tools/lib/film_pages.js", dir })
local inputs = { "-y", "-loglevel", "error" }
for g = 1, if flags.friend then 2 else 1 do
	for _, arg in { "-framerate", tostring(fps), "-i", `{dir}/{g}-%04d.png` } do
		table.insert(inputs, arg)
	end
end
-- Two screens side by side at one height, or the one at 720 high.
local filter = if flags.friend
	then "[0:v]scale=-2:500:flags=lanczos[a];[1:v]scale=-2:500:flags=lanczos[b];[a][b]hstack=inputs=2"
	else "scale=-2:720:flags=lanczos"
for _, arg in
	{ "-filter_complex", filter, "-c:v", "libx264", "-crf", "19", "-pix_fmt", "yuv420p", out }
do
	table.insert(inputs, arg)
end
run("ffmpeg", inputs)
fs.removeDir(dir)
print(`wrote {out} ({frames} frames)`)
