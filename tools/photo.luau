--!strict
-- Photographs the game itself without Studio: plays the real server and
-- client scripts headless (tests/lib/fake_roblox.luau) for a while, then
-- draws what the client's camera and screen show. Run from the repo root:
--   lune run tools/photo                              -- Fetch, 8 s in
--   lune run tools/photo --round=Tio --at=12 --festive
--   lune run tools/photo --device=a06 --keys=M        -- the menu on a phone
--   lune run tools/photo --round=Wall --hold=W --at=6
-- Flags: --round= (a round to lock), --at= (seconds of play), --device= (a
-- name in tests/lib/fake_gui.luau), --festive, --skip (past the title),
-- --keys=A,B (tapped at the end, a second before the picture), --press=
-- (a button's words, tapped after the keys), --hold=W, --scores (stop on the
-- scoreboard, --at seconds into it), --ss (sharper), --zoom=0.8 (the play
-- camera that much of its distance away), --goals=6 (that many goals done),
-- --dog=Pipa (the dog on the leash, if they earn her), --out= (default
-- out/photo/<round>.html).
-- Writes the HTML page and its world picture; with a Chrome at --chrome=, a
-- PNG of the page too.
local fs = require("@lune/fs")
local process = require("@lune/process")

local Fake = require("../tests/lib/fake_roblox") :: any
local Goals = require("../src/sim/goals")
local Photo = require("./lib/photo") :: any

local ROUND_SECONDS = 30 -- with --scores, as short as Configs allows
local TAP = 0.1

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
local device = flags.device or "desktop"
local at = tonumber(flags.at) or 8
local configs: { [string]: any }? = nil
if flags.scores then
	configs = { ScoreboardSeconds = 15 }
	for _, name in { "Fetch", "Tag", "Tangle", "Football", "Loop", "Wall", "Tio" } do
		(configs :: any)[name .. "RoundSeconds"] = ROUND_SECONDS
	end
end
local place = Fake.game({
	device = device,
	configs = configs,
	-- A locked round has no vote, so the scoreboard comes from the rotation.
	net_attributes = {
		Round = if flags.scores then nil else round,
		Festive = flags.festive ~= nil,
	},
})

local function tap(key: string)
	Fake.key(place, key, true)
	Fake.run(place, TAP)
	Fake.key(place, key, false)
end

if flags.skip then
	Fake.run(place, 0.5)
	tap("H")
	tap("H")
end
for i = 1, tonumber(flags.goals) or 0 do
	place.net.GoalDone:FireServer(Goals.LIST[i].id)
end
if flags.dog then
	place.net.PickDog:FireServer(flags.dog)
end
if flags.hold then
	Fake.key(place, flags.hold, true)
end
if flags.scores then
	while (place.net:GetAttribute("Vote") or "") == "" do
		Fake.run(place, 0.25)
	end
end
Fake.run(place, at)
for _, key in string.split(flags.keys or "", ",") do
	if key ~= "" then
		tap(key)
		Fake.run(place, 1)
	end
end
if flags.press then
	local found = false
	for _, d in place.player_gui:GetDescendants() do
		if d.ClassName == "TextButton" and string.find(d.Text, flags.press, 1, true) then
			d.Activated:Fire()
			found = true
			break
		end
	end
	assert(found, `no button says {flags.press}`)
	Fake.run(place, 0.5)
end

if flags.zoom then
	-- Along its own line of sight to the paving, as the wheel moves it.
	local camera = place.workspace.CurrentCamera
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local back = eye.Y / -look.Y * (1 - (tonumber(flags.zoom) or 1))
	camera.CFrame += look * back
end

local out = flags.out or `out/photo/{string.lower(round)}.html`
local base = string.gsub(out, "%.%w+$", "")
local dir = string.match(base, "^(.*)/[^/]*$")
if dir and not fs.isDir(dir) then
	fs.writeDir(dir)
end
local file = string.match(base, "[^/]+$") :: string
local pieces = Photo.pieces(place)
fs.writeFile(base .. "-world.png", Photo.world(place, pieces, flags.ss ~= nil))
fs.writeFile(
	base .. ".html",
	Photo.html(place, pieces, `{round} on {device}`, file .. "-world.png")
)
print(`wrote {base}.html ({#pieces} pieces, {device})`)

if flags.chrome then
	local view = place.workspace.CurrentCamera.ViewportSize
	local shot = process.exec(flags.chrome, {
		"--headless",
		"--no-sandbox",
		"--hide-scrollbars",
		"--force-device-scale-factor=2",
		`--window-size={view.X},{view.Y}`,
		`--screenshot={process.cwd}/{base}.png`,
		`file://{process.cwd}/{base}.html`,
	})
	assert(shot.ok, shot.stderr)
	print(`wrote {base}.png`)
end
