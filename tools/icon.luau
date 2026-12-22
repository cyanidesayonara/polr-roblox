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
local City = require("../src/client/city/city")
local Fake = require("../tests/lib/fake_roblox") :: any
local Layout = require("../src/sim/layout")
local Millie = require("../src/client/millie")
local Photo = require("./lib/photo") :: any
local Piece = require("../src/client/city/piece")
local Raster = require("./lib/raster")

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
local LEASH_LINKS = 28
local LEASH_THICK = 0.045 -- m, thicker than in play so it reads small
-- The camera: low in front of her, on the sun's side, looking up past her so
-- the sky leaves room for the wordmark.
local EYE = vector.create(16.35, 0.5, 25.45)
local LOOK = vector.create(16.98, 0.9, 24.2)
local FOV = 60
local SETTLE = 60 -- frames for the poses to ease in

local place = Fake.place({})
local v3 = place.vector3
local function at(p: vector): any
	return v3(p.x, p.y, p.z)
end
local PairView = Fake.load(place, "src/client/pair_view.luau")
local TofuView = Fake.load(place, "src/client/tofu_view.luau")
local wear = if festive then Fake.load(place, "src/client/winter_wear.luau").build() else nil
local pair = PairView.new(place.workspace, nil, nil, wear)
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

local function leash(list: { Piece.Piece }, a: vector, b: vector)
	local prev = a
	for i = 1, LEASH_LINKS do
		local t = i / LEASH_LINKS
		local p = a + (b - a) * t - vector.create(0, LEASH_SAG * 4 * t * (1 - t), 0)
		local d = p - prev
		local len = vector.magnitude(d)
		local mid = (p + prev) / 2
		local yaw = math.atan2(-d.x, -d.z)
		local pitch = math.atan2(d.y, math.sqrt(d.x * d.x + d.z * d.z))
		Piece.make(
			list,
			"leash",
			"block",
			vector.create(LEASH_THICK, LEASH_THICK, len + LEASH_THICK * 0.6),
			mid,
			Millie.COLLAR,
			"SmoothPlastic",
			vector.create(pitch, yaw, 0)
		)
		prev = p
	end
end

local doc = require("../src/sim/layouts/grey_placa")
local pieces = City.build(Layout.from_doc(doc).solids, festive)
for _, p in Photo.pieces(place) do
	table.insert(pieces, p)
end
-- From the back of her collar to his hand.
local back = -vector.normalize(DOG_FACING)
leash(pieces, DOG_AT + vector.create(0, 0.56, 0) - back * 0.16, HAND)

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
