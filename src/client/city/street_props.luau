--!strict
-- What stands on the streets round the plaça: parked cars and scooters in
-- the parking strips, plane trees in iron grates, tall street lamps, a
-- newspaper kiosk and a flower stall on the plaça's own sidewalk. All of it
-- outside the sim's wall, so the leash never meets it. Cars are generic
-- toys: no brands or plates.
local Grid = require("./grid")
local Palette = require("./palette")
local Piece = require("./piece")
local Rng = require("./rng")
local Streets = require("./streets")

local StreetProps = {}

type List = { Piece.Piece }

local CAR_LEN = 3.9
local CAR_GAP = 1.1
local TREE_STEP = 7.5
local LAMP_STEP = 15
local CAR_COLORS = {
	Palette.cornice,
	Palette.raised,
	Palette.shutter,
	Palette.rose,
	Palette.sky_cloth,
	Palette.terracotta,
	Palette.saffron,
	Palette.cream,
}

-- A frame at (x, z) turned by yaw: local x along the car.
local function at(x: number, z: number, yaw: number, lx: number, y: number, lz: number): vector
	return vector.create(x, 0, z) + Piece.turn(vector.create(0, yaw, 0), vector.create(lx, y, lz))
end

local function car(list: List, rng: Rng.Rng, x: number, z: number, yaw: number)
	local rot = vector.create(0, yaw, 0)
	local base = Grid.ROAD_TOP
	local color = Rng.pick(rng, CAR_COLORS)
	local function block(
		name: string,
		lx: number,
		y: number,
		lz: number,
		sx: number,
		sy: number,
		sz: number,
		c: string,
		mat: string?
	)
		Piece.make(
			list,
			name,
			"block",
			vector.create(sx, sy, sz),
			at(x, z, yaw, lx, base + y, lz),
			c,
			mat,
			rot
		)
	end
	block("car_body", 0, 0.62, 0, CAR_LEN, 0.62, 1.7, color, "SmoothPlastic")
	block("car_cabin", -0.2, 1.17, 0, 2.1, 0.5, 1.5, color, "SmoothPlastic")
	local glass = Piece.make(
		list,
		"car_glass",
		"block",
		vector.create(2.16, 0.38, 1.54),
		at(x, z, yaw, -0.2, base + 1.15, 0),
		Palette.glass,
		"Glass",
		rot
	)
	glass.alpha = 0.1
	block("car_bumper", CAR_LEN / 2, 0.45, 0, 0.12, 0.2, 1.6, Palette.iron, "Metal")
	block("car_bumper", -CAR_LEN / 2, 0.45, 0, 0.12, 0.2, 1.6, Palette.iron, "Metal")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Piece.make(
				list,
				"car_wheel",
				"cylinder",
				vector.create(0.24, 0.62, 0.62),
				at(x, z, yaw, sx * 1.25, base + 0.31, sz * 0.78),
				Palette.iron,
				"Rubber",
				vector.create(0, yaw + math.pi / 2, 0)
			)
		end
	end
	local lamp = Piece.make(
		list,
		"car_light",
		"block",
		vector.create(0.06, 0.14, 1.3),
		at(x, z, yaw, CAR_LEN / 2 + 0.02, base + 0.75, 0),
		Palette.cream,
		"SmoothPlastic",
		rot
	)
	lamp.glow = true
end

local function scooter(list: List, rng: Rng.Rng, x: number, z: number, yaw: number)
	local rot = vector.create(0, yaw, 0)
	local base = Grid.ROAD_TOP
	local color = Rng.pick(
		rng,
		{ Palette.coral, Palette.cornice, Palette.raised, Palette.leaf, Palette.sky_cloth }
	)
	Piece.make(
		list,
		"scooter_body",
		"block",
		vector.create(1.3, 0.35, 0.4),
		at(x, z, yaw, 0, base + 0.55, 0),
		color,
		"SmoothPlastic",
		rot
	)
	Piece.make(
		list,
		"scooter_seat",
		"block",
		vector.create(0.6, 0.12, 0.32),
		at(x, z, yaw, -0.25, base + 0.8, 0),
		Palette.iron,
		"Leather",
		rot
	)
	Piece.make(
		list,
		"scooter_stem",
		"block",
		vector.create(0.1, 0.7, 0.12),
		at(x, z, yaw, 0.55, base + 0.85, 0),
		Palette.iron,
		"Metal",
		rot
	)
	for _, sx in { -1, 1 } do
		Piece.make(
			list,
			"scooter_wheel",
			"cylinder",
			vector.create(0.12, 0.42, 0.42),
			at(x, z, yaw, sx * 0.5, base + 0.21, 0),
			Palette.iron,
			"Rubber",
			vector.create(0, yaw + math.pi / 2, 0)
		)
	end
end

-- A plane tree in an iron grate on a block's sidewalk; its canopy fades when
-- it hides a pair.
local function street_tree(list: List, rng: Rng.Rng, x: number, z: number)
	Piece.box(list, "street_grate", x, 0, z, 1.2, 0.028, 1.2, Palette.iron, "DiamondPlate")
	local h = Rng.range(rng, 4.2, 5.2)
	Piece.post(list, "street_trunk", x, 0, z, 0.17, h, Palette.trunk, "Wood")
	for _ = 1, 3 do
		local p = Piece.make(
			list,
			"street_leaves",
			"ball",
			vector.create(
				Rng.range(rng, 2.6, 3.6),
				Rng.range(rng, 1.8, 2.4),
				Rng.range(rng, 2.6, 3.6)
			),
			vector.create(
				x + Rng.range(rng, -0.7, 0.7),
				h + Rng.range(rng, 0, 1.1),
				z + Rng.range(rng, -0.7, 0.7)
			),
			Rng.pick(rng, { Palette.foliage, Palette.foliage_dark, Palette.leaf_dark }),
			"Grass"
		)
		p.fade = true
		p.sway = "leaves"
	end
end

-- A tall street lamp on a sidewalk's kerb, its arm over the road.
local function street_lamp(list: List, x: number, z: number, out_x: number, out_z: number)
	Piece.post(list, "fanal_foot", x, 0, z, 0.16, 0.5, Palette.iron_green, "Metal")
	Piece.post(list, "fanal_pole", x, 0.5, z, 0.08, 6.5, Palette.iron_green, "Metal")
	local yaw = math.atan2(-out_z, out_x)
	Piece.make(
		list,
		"fanal_arm",
		"block",
		vector.create(1.4, 0.07, 0.07),
		vector.create(x + out_x * 0.7, 6.9, z + out_z * 0.7),
		Palette.iron_green,
		"Metal",
		vector.create(0, yaw, 0)
	)
	local head = Piece.box(
		list,
		"fanal_head",
		x + out_x * 1.35,
		6.55,
		z + out_z * 1.35,
		0.5,
		0.3,
		0.5,
		Palette.cream
	)
	head.glow = true
end

local function kiosk(list: List, x: number, z: number)
	-- A newspaper kiosk: a green box, a roof, racks of colored covers.
	Piece.box(list, "kiosk", x, 0, z, 2.6, 2.3, 1.5, Palette.iron_green, "Metal")
	Piece.box(list, "kiosk_roof", x, 2.3, z, 3.0, 0.18, 1.9, Palette.iron_green, "Metal")
	local covers = {
		Palette.saffron,
		Palette.coral,
		Palette.turquoise,
		Palette.cream,
		Palette.magenta,
		Palette.leaf,
	}
	for i = 1, 6 do
		for row = 0, 1 do
			Piece.box(
				list,
				"kiosk_cover",
				x - 1.05 + (i - 1) * 0.42,
				0.8 + row * 0.55,
				z + 0.77,
				0.32,
				0.42,
				0.03,
				covers[(i + row * 2 - 1) % #covers + 1]
			)
		end
	end
	local sign = Piece.box(list, "sign", x, 2.48, z + 0.9, 2.2, 0.32, 0.05, Palette.navy)
	sign.sign = { text = "DIARIS", color = Palette.cream }
	sign.rot = vector.create(0, math.pi, 0)
end

local function flower_stall(list: List, x: number, z: number)
	Piece.box(list, "stall", x, 0, z, 2.4, 0.8, 1.2, Palette.wood_dark, "Wood")
	local blooms = { Palette.coral, Palette.saffron, Palette.magenta, Palette.cream, Palette.leaf }
	for i = 1, 5 do
		Piece.post(
			list,
			"stall_bucket",
			x - 0.96 + (i - 1) * 0.48,
			0.8,
			z,
			0.18,
			0.25,
			Palette.iron,
			"Metal"
		)
		Piece.make(
			list,
			"stall_flowers",
			"ball",
			vector.create(0.42, 0.32, 0.42),
			vector.create(x - 0.96 + (i - 1) * 0.48, 1.18, z),
			blooms[i],
			"Grass"
		)
	end
	Piece.box(list, "stall_canopy", x, 2.2, z, 2.8, 0.1, 1.6, Palette.cream, "Fabric")
	for _, sx in { -1, 1 } do
		Piece.post(list, "stall_pole", x + sx * 1.3, 0.8, z + 0.7, 0.04, 1.4, Palette.iron, "Metal")
	end
end

-- Cars along a parking strip from a to b at a fixed cross position.
local function park_row(
	list: List,
	rng: Rng.Rng,
	along_x: boolean,
	from: number,
	to: number,
	cross: number,
	yaw: number
)
	local p = from
	while p + CAR_LEN <= to do
		if Rng.chance(rng, 0.75) then
			local c = p + CAR_LEN / 2
			if along_x then
				car(list, rng, c, cross, yaw)
			else
				car(list, rng, cross, c, yaw)
			end
			p += CAR_LEN + CAR_GAP
		elseif Rng.chance(rng, 0.5) then
			for k = 0, 2 do
				local c = p + 0.4 + k * 0.9
				-- Scooters park nose to the kerb.
				if along_x then
					scooter(list, rng, c, cross, yaw + math.pi / 2)
				else
					scooter(list, rng, cross, c, yaw + math.pi / 2)
				end
			end
			p += 3.2
		else
			p += 2.5
		end
	end
end

function StreetProps.build(seed: number): List
	local list: List = {}
	local rng = Rng.new(seed)
	local lo, hi = Grid.ROAD_LO, Grid.ROAD_HI
	local a, b = Grid.ISLAND_LO, Grid.ISLAND_HI
	local mid_lo, mid_hi = (lo + a) / 2, (b + hi) / 2
	local run0, run1 = mid_lo + Streets.CROSSING_FROM + 2, mid_hi - Streets.CROSSING_FROM - 2
	local strip = Streets.PARKING_W / 2
	-- Cars on the far side of every road round the island.
	park_row(list, rng, true, run0, run1, lo + strip, 0)
	park_row(list, rng, true, run0, run1, hi - strip, math.pi)
	park_row(list, rng, false, run0, run1, lo + strip, math.pi / 2)
	park_row(list, rng, false, run0, run1, hi - strip, -math.pi / 2)
	-- Trees and lamps on the sidewalks of the blocks across the street.
	local walk_tree = 1.0 -- m in from the kerb
	local t = run0 + 1
	while t < run1 do
		street_tree(list, rng, t, lo - walk_tree)
		street_tree(list, rng, lo - walk_tree, t)
		street_tree(list, rng, hi + walk_tree, t)
		street_tree(list, rng, t, hi + walk_tree)
		t += TREE_STEP
	end
	local l = run0 + 4
	while l < run1 do
		street_lamp(list, l, lo - 0.45, 0, 1)
		street_lamp(list, lo - 0.45, l, 1, 0)
		street_lamp(list, hi + 0.45, l, -1, 0)
		street_lamp(list, l, hi + 0.45, 0, -1)
		l += LAMP_STEP
	end
	-- On the plaça's own sidewalk, north side, facing the square's camera.
	kiosk(list, 13, 2.45)
	flower_stall(list, 27, 2.5)
	return list
end

return StreetProps
