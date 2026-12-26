--!strict
-- Draws the game icon's scene (BACKLOG item 51) to a PNG with the headless
-- renderer: Millie planted on the plaça's paving, sun on her face, her red
-- leash up to your human on the phone, and Tofu on the fountain's rim with
-- her back to it all. The wordmark goes on afterward
-- (tools/icon_wordmark.py). Run from the repo root:
--   lune run tools/icon                  -- out/launch/icon-scene.png
--   lune run tools/icon --festive        -- the Christmas lights, hat and scarf
--   lune run tools/icon --size=1024 --ss --out=path.png
-- The figures are the game's own (pair_view and tofu_view, run headless), so
-- a change to Millie, Tofu or your human only needs a redraw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Fake = require("../tests/lib/fake_roblox") :: any
local Millie = require("../src/client/millie")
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
local festive = flags.festive ~= nil
local SIZE = tonumber(flags.size) or 1024

local DOG_AT = vector.create(17.3, 0, 24.2)
local DOG_FACING = vector.create(-0.35, 0, 1)
local HUMAN_AT = vector.create(16.6, 0, 22.2)
local HUMAN_FACING = vector.create(-0.3, 0, 1)
local HAND = vector.create(16.95, 0.95, 22.45)
local TOFU_AT = vector.create(18.68, 0.83, 20.9)
local TOFU_WATCHES = vector.create(16, 0, 26)
local LEASH_SAG = 0.12 -- m at the middle: she is pulling it nearly straight
-- The camera: low in front of her, on the sun's side, looking up past her so
-- the sky leaves room for the wordmark.
local EYE = vector.create(16.35, 0.5, 25.45)
local LOOK = vector.create(16.98, 0.9, 24.2)
local FOV = 60
local SETTLE = 60 -- frames for the poses to ease in

local stage = Staging.new(festive)
local place = stage.place
local v3 = place.vector3
local function at(p: vector): any
	return v3(p.x, p.y, p.z)
end
local PairView = stage.PairView
local TofuView = Fake.load(place, "src/client/tofu_view.luau")
local pair = PairView.new(place.workspace, nil, nil, stage.wear)
local cat = TofuView.new(place.workspace)
cat.cat.at = TOFU_AT
for _ = 1, SETTLE do
	PairView.update(pair, {
		dog_at = at(DOG_AT),
		dog_facing = at(DOG_FACING),
		planted = false,
		human_at = at(HUMAN_AT),
		human_facing = at(HUMAN_FACING),
		hand = at(HAND),
		tug_state = 0,
		flung = false,
	}, 1 / 60)
	TofuView.update(cat, 1 / 60, { TOFU_WATCHES })
end

-- From the back of her collar to his hand.
local back = -vector.normalize(DOG_FACING)
local grip = PairView.grip(pair)
Staging.leash(
	stage,
	{ DOG_AT + vector.create(0, 0.56, 0) - back * 0.16, vector.create(grip.X, grip.Y, grip.Z) },
	LEASH_SAG,
	Millie.COLLAR
)
local pieces = Staging.all(stage)

local img = Raster.render(pieces, {
	camera = { eye = EYE, look = LOOK, fov = FOV },
	width = SIZE,
	height = SIZE,
	supersample = flags.ss ~= nil,
	shadows = true,
})
local out = flags.out
	or (if festive then "out/launch/icon-scene-festive.png" else "out/launch/icon-scene.png")
local dir = string.match(out, "^(.*)/[^/]*$")
if dir and dir ~= "" and not fs.isDir(dir) then
	fs.writeDir(dir)
end
fs.writeFile(out, Raster.png(img))
print(`wrote {out} ({SIZE}x{SIZE}, {#pieces} pieces)`)
