--!strict
-- Draws the game icon's scene (BACKLOG item 51) to a PNG with the headless
-- renderer: Millie planted on the plaça's paving, her red leash taut up to
-- your human on the phone, the fountain and the plaça behind. The
-- wordmark goes on afterward (tools/icon_wordmark.py). Run from the repo
-- root:
--   lune run tools/icon                  -- out/launch/icon-scene.png
--   lune run tools/icon --festive        -- the Christmas lights, hat and scarf
--   lune run tools/icon --size=1024 --out=path.png
-- The figures are stand-ins built from src/client/pair_view.luau's numbers
-- (sizes, offsets and colors at rest); redraw if Millie or your human change.
local fs = require("@lune/fs")
local process = require("@lune/process")
local City = require("../src/client/city/city")
local Layout = require("../src/sim/layout")
local Piece = require("../src/client/city/piece")
local WinterWear = require("../src/client/winter_wear")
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

-- Where she stands and which way she faces (yaw, radians; 0 faces -z).
local DOG_AT = vector.create(12.8, 0, 28.2)
local DOG_YAW = math.rad(140)
-- Her human, back along the leash, eyes on the phone.
local HUMAN_BACK = 2.3 -- m behind her
local HUMAN_SIDE = -0.2 -- m to her left
local HUMAN_YAW = math.rad(125)
local LEASH_SAG = 0.12 -- m at the middle: she is pulling it nearly straight
local LEASH_LINKS = 28
local LEASH_THICK = 0.045 -- m, thicker than in play so it reads small
-- The camera: low and close in front of her, a little to her right,
-- looking up past her at the plaça so the sky leaves room for the
-- wordmark.
local CAM_DIST = 1.75 -- m
local CAM_ANGLE = math.rad(30) -- from her nose round to her right
local CAM_H = 0.45 -- m
local LOOK_BACK = 0.5 -- m along the leash, so she sits low on the left
local LOOK_H = 0.95 -- m
local FOV = 60

local FORWARD = vector.create(-math.sin(DOG_YAW), 0, -math.cos(DOG_YAW))
local RIGHT = vector.create(math.cos(DOG_YAW), 0, -math.sin(DOG_YAW))
local HUMAN_AT = DOG_AT - FORWARD * HUMAN_BACK - RIGHT * HUMAN_SIDE
local EYE = DOG_AT
	+ (FORWARD * math.cos(CAM_ANGLE) + RIGHT * math.sin(CAM_ANGLE)) * CAM_DIST
	+ vector.create(0, CAM_H, 0)
local LOOK = DOG_AT + (HUMAN_AT - DOG_AT) * (LOOK_BACK / HUMAN_BACK) + vector.create(0, LOOK_H, 0)

local FUR, UNDER, WHITE, EYE_C = "#242124", "#171517", "#f4f1ea", "#120f10"
local COLLAR = "#b82924"

type Spec = { any } -- name, shape, size, offset, color, rot?

local function place(
	list: { Piece.Piece },
	origin: vector,
	yaw: number,
	specs: { Spec },
	squat: number?
)
	local c, s = math.cos(yaw), math.sin(yaw)
	local pitch = squat or 0
	local cp, sp = math.cos(pitch), math.sin(pitch)
	for _, spec in specs do
		local o = spec[4]
		-- Pitch about x (the squat: rear down, chest up), then yaw about y.
		local y1 = o[2] * cp - o[3] * sp
		local z1 = o[2] * sp + o[3] * cp
		local x, z = o[1] * c + z1 * s, -o[1] * s + z1 * c
		local r = spec[6] or { 0, 0, 0 }
		local p = Piece.make(
			list,
			spec[1],
			spec[2],
			vector.create(spec[3][1], spec[3][2], spec[3][3]),
			origin + vector.create(x, y1, z),
			spec[5],
			nil,
			vector.create(r[1] + pitch, yaw, r[3])
		)
		p.material = "SmoothPlastic"
	end
end

-- Millie at rest, from pair_view: -z is forward, offsets from her feet.
local MILLIE: { Spec } = {
	{ "dog_body", "block", { 0.34, 0.28, 0.62 }, { 0, 0.34, 0 }, FUR },
	{ "dog_belly", "block", { 0.28, 0.04, 0.5 }, { 0, 0.2, 0 }, UNDER },
	{ "dog_blaze", "block", { 0.14, 0.14, 0.03 }, { 0, 0.3, -0.31 }, WHITE },
	{ "dog_head", "block", { 0.26, 0.26, 0.3 }, { 0, 0.52, -0.36 }, FUR },
	{ "dog_face", "block", { 0.22, 0.1, 0.04 }, { 0, 0.5, -0.5 }, "#6e665e" },
	{ "dog_crown", "block", { 0.2, 0.03, 0.2 }, { 0, 0.66, -0.37 }, "#bdb8b1" },
	{ "dog_muzzle", "block", { 0.15, 0.13, 0.16 }, { 0, 0.46, -0.57 }, "#9e9994" },
	{ "dog_beard", "block", { 0.12, 0.06, 0.1 }, { 0, 0.38, -0.58 }, "#9e9994" },
	{ "dog_nose", "block", { 0.08, 0.06, 0.04 }, { 0, 0.5, -0.66 }, EYE_C },
	{ "dog_collar", "block", { 0.37, 0.08, 0.12 }, { 0, 0.47, -0.25 }, COLLAR },
	{ "dog_tag", "ball", { 0.07, 0.07, 0.07 }, { 0, 0.42, -0.34 }, "#f2c230" },
	{ "dog_tail", "block", { 0.06, 0.06, 0.26 }, { 0, 0.52, 0.4 }, FUR, { 0.6, 0, 0 } },
}
for _, side in { -1, 1 } do
	table.insert(
		MILLIE,
		{ "dog_eye", "ball", { 0.07, 0.07, 0.07 }, { side * 0.075, 0.56, -0.5 }, EYE_C }
	)
	table.insert(
		MILLIE,
		{ "dog_catchlight", "ball", { 0.025, 0.025, 0.025 }, { side * 0.085, 0.575, -0.53 }, WHITE }
	)
	table.insert(
		MILLIE,
		{ "dog_ear", "block", { 0.07, 0.09, 0.07 }, { side * 0.1, 0.69, -0.34 }, FUR }
	)
	table.insert(MILLIE, {
		"dog_ear_tip",
		"block",
		{ 0.08, 0.03, 0.12 },
		{ side * 0.1, 0.71, -0.42 },
		FUR,
		{ math.rad(-40), 0, 0 },
	})
end
for _, l in { { -0.11, -0.2 }, { 0.11, -0.2 }, { -0.11, 0.2 }, { 0.11, 0.2 } } do
	table.insert(MILLIE, { "dog_leg", "block", { 0.08, 0.24, 0.08 }, { l[1], 0.12, l[2] }, FUR })
	table.insert(
		MILLIE,
		{ "dog_toe", "block", { 0.085, 0.03, 0.1 }, { l[1], 0.015, l[2] - 0.01 }, WHITE }
	)
end

-- Your human at rest, eyes on the phone in his right hand; the reel in
-- his left, where the leash ends.
local SHIRT, TROUSERS = "#3d73c7", "#40455c"
local HUMAN: { Spec } = {
	{ "human_torso", "block", { 0.48, 0.6, 0.28 }, { 0, 1.15, 0 }, SHIRT },
	{
		"human_arm_r",
		"block",
		{ 0.13, 0.46, 0.13 },
		{ 0.28, 1.24, -0.14 },
		SHIRT,
		{ math.rad(45), 0, 0 },
	},
	{
		"human_arm_l",
		"block",
		{ 0.13, 0.52, 0.13 },
		{ -0.3, 1.14, -0.06 },
		SHIRT,
		{ math.rad(20), 0, 0 },
	},
	{ "human_head", "ball", { 0.32, 0.32, 0.32 }, { 0, 1.62, 0 }, "#e9bf98" },
	{ "human_hair", "block", { 0.34, 0.12, 0.34 }, { 0, 1.76, 0.01 }, "#6b4026" },
	{ "human_hair_back", "block", { 0.3, 0.16, 0.08 }, { 0, 1.66, 0.14 }, "#6b4026" },
	{
		"human_phone",
		"block",
		{ 0.1, 0.16, 0.03 },
		{ 0.18, 1.4, -0.28 },
		"#14203d",
		{ math.rad(-30), 0, 0 },
	},
	{ "human_leg_l", "block", { 0.15, 0.84, 0.18 }, { -0.11, 0.42, 0 }, TROUSERS },
	{ "human_leg_r", "block", { 0.15, 0.84, 0.18 }, { 0.11, 0.42, 0 }, TROUSERS },
	{ "human_shoe_l", "block", { 0.16, 0.08, 0.26 }, { -0.11, 0.04, -0.04 }, "#f2ede0" },
	{ "human_shoe_r", "block", { 0.16, 0.08, 0.26 }, { 0.11, 0.04, -0.04 }, "#f2ede0" },
	{ "human_reel", "ball", { 0.14, 0.14, 0.14 }, { -0.32, 0.88, -0.14 }, "#14203d" },
}

local function to_world(origin: vector, yaw: number, o: { number }): vector
	local c, s = math.cos(yaw), math.sin(yaw)
	return origin + vector.create(o[1] * c + o[3] * s, o[2], -o[1] * s + o[3] * c)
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
			COLLAR,
			"SmoothPlastic",
			vector.create(pitch, yaw, 0)
		)
		prev = p
	end
end

local doc = require("../src/sim/layouts/grey_placa")
local pieces = City.build(Layout.from_doc(doc).solids, festive)

local SQUAT = math.rad(10)
place(pieces, DOG_AT + vector.create(0, -0.05, 0), DOG_YAW, MILLIE, SQUAT)
place(pieces, HUMAN_AT, HUMAN_YAW, HUMAN)
if festive then
	local wear = WinterWear.build()
	local function specs(list: { Piece.Piece }): { Spec }
		local out = {}
		for _, p in list do
			local r = p.rot or vector.zero
			table.insert(
				out,
				{
					p.name,
					p.shape,
					{ p.size.x, p.size.y, p.size.z },
					{ p.at.x, p.at.y, p.at.z },
					p.color,
					{ r.x, 0, r.z },
				} :: Spec
			)
		end
		return out
	end
	place(pieces, DOG_AT + vector.create(0, -0.05, 0), DOG_YAW, specs(wear.dog), SQUAT)
	place(pieces, HUMAN_AT, HUMAN_YAW, specs(wear.human))
end
-- From under her collar to the reel. The collar point rides her squat.
local collar = to_world(DOG_AT, DOG_YAW, { 0, 0.47 + 0.25 * math.sin(SQUAT) - 0.05, -0.22 })
local reel = to_world(HUMAN_AT, HUMAN_YAW, { -0.32, 0.88, -0.14 })
leash(pieces, collar, reel)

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
