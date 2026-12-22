--!strict
-- Draws the launch thumbnails (docs/launch/README.md) with the headless
-- renderer: the game's own dogs, humans and plaça, posed. Run from the repo
-- root, one at a time or side by side:
--   lune run tools/thumbnails --scene=cross          -- out/launch/thumb-cross.png
--   lune run tools/thumbnails --scene=whirl --festive
--   lune run tools/thumbnails --scene=dogs --width=960
-- 1920 by 1080 and sharpened unless --width= says a draft.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Raster = require("./lib/raster")
local Staging = require("./lib/staging") :: any

local flags: { [string]: string } = {}
for _, arg in process.args do
	local key, value = string.match(arg, "^%-%-([%w%-]+)=(.*)$")
	if key and value then
		flags[key] = value
	elseif string.sub(arg, 1, 2) == "--" then
		flags[string.sub(arg, 3)] = "true"
	end
end

local RED, SAFFRON, TURQUOISE, LEAF = "#b82924", "#ffb020", "#1fc9b7", "#8bcb3c"
local v = vector.create

type Scene = { eye: vector, look: vector, fov: number, set: (any) -> () }

local SCENES: { [string]: Scene } = {
	-- Two dogs bolt past each other at the camera and their leashes cross.
	cross = {
		eye = v(16.1, 1.25, 29.1),
		look = v(16.1, 0.76, 25),
		fov = 47,
		set = function(stage)
			local function run(breed, color, at, facing, human, gaze, seconds)
				local clip, hand = Staging.pair(stage, {
					breed = breed,
					collar = color,
					dog_at = at,
					facing = facing,
					run = 5,
					human_at = human,
					human_facing = gaze,
					seconds = seconds,
				})
				Staging.leash(stage, { clip, hand }, 0.08, color)
			end
			run(
				"Millie",
				RED,
				v(16.95, 0, 26.6),
				v(-0.3, 0, 1),
				v(14.7, 0, 24.5),
				v(0.6, 0, 1),
				1.05
			)
			run(
				"Pipa",
				TURQUOISE,
				v(15.05, 0, 26.6),
				v(0.35, 0, 1),
				v(17.6, 0, 24.2),
				v(-0.6, 0, 1),
				1.2
			)
			run("Pep", SAFFRON, v(16.1, 0, 24.2), v(0.1, 0, 1), v(16.2, 0, 21.9), v(0, 0, 1), 1.1)
		end,
	},
	-- Millie plants, the leash goes round the lamppost and he takes off.
	whirl = {
		eye = v(26.6, 0.6, 31),
		look = v(27.75, 1.25, 27),
		fov = 54,
		set = function(stage)
			local clip, hand = Staging.pair(stage, {
				breed = "Millie",
				collar = RED,
				dog_at = v(26.75, 0, 28.6),
				facing = v(-0.35, 0, 1),
				human_at = v(29.35, 1.05, 27.9),
				human_facing = v(-1, 0, 0.75),
				hand = v(29.32, 1.98, 28.1),
				flung = true,
			})
			Staging.leash(
				stage,
				{ clip, v(27.82, 0.95, 27.02), v(27.95, 1.05, 26.83), v(28.17, 1.15, 26.92), hand },
				0.02,
				RED
			)
			local c2, h2 = Staging.pair(stage, {
				breed = "Lola",
				collar = LEAF,
				dog_at = v(25.7, 0, 27),
				facing = v(0.4, 0, 1),
				human_at = v(25.2, 0, 25.2),
				human_facing = v(0.5, 0, 1),
				seconds = 4,
			})
			Staging.leash(stage, { c2, h2 }, 0.25, LEAF)
		end,
	},
	-- All nine, on one human's leashes.
	dogs = {
		eye = v(16.6, 0.75, 32),
		look = v(16.6, 1.15, 26),
		fov = 36.5,
		set = function(stage)
			local row =
				{ "Bruna", "Tito", "Pipa", "Mochi", "Millie", "Pep", "Duna", "Lola", "Perla" }
			local colors = { TURQUOISE, SAFFRON, LEAF }
			local hand
			for _, i in { 5, 1, 2, 3, 4, 6, 7, 8, 9 } do
				local color = if i == 5 then RED else colors[i % 3 + 1]
				local x = (i - 5) * 0.63
				local clip, reel = Staging.pair(stage, {
					breed = row[i],
					collar = color,
					dog_at = v(16.6 + x, 0, 27.4 - 0.05 * x * x),
					facing = v(-0.12 * x, 0, 1),
					human_at = if i == 5 then v(16.25, 0, 25.3) else v(16, -9, 0),
					human_facing = v(0, 0, 1),
					seconds = 0.2 + 0.13 * i,
				})
				hand = hand or reel
				Staging.leash(stage, { clip, hand }, 0.1, color)
			end
		end,
	},
}

local name = flags.scene or "cross"
local scene = SCENES[name]
assert(scene, `no scene {name}`)
local width = tonumber(flags.width) or 1920
local stage = Staging.new(flags.festive ~= nil)
scene.set(stage)
local img = Raster.render(Staging.all(stage), {
	camera = { eye = scene.eye, look = scene.look, fov = scene.fov },
	width = width,
	height = math.round(width * 9 / 16),
	supersample = flags.width == nil or flags.ss ~= nil,
	shadows = true,
})
local out = flags.out or `out/launch/thumb-{name}.png`
local dir = string.match(out, "^(.*)/[^/]*$")
if dir and dir ~= "" and not fs.isDir(dir) then
	fs.writeDir(dir)
end
fs.writeFile(out, Raster.png(img))
print(`wrote {out}`)
