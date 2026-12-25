--!strict
-- The ground round the plaça as pieces: asphalt, the sidewalks of every
-- block with their cut corners and kerbs, zebra crossings, the line of the
-- parking strip and manhole covers. Flat things only; what stands on the
-- streets is in street_props.luau.
local Grid = require("./grid")
local Palette = require("./palette")
local Piece = require("./piece")

local Streets = {}

type List = { Piece.Piece }

local SLAB = 0.15 -- a sidewalk's thickness above the road
local KERB_W = 0.22
local KERB_PROUD = 0.015 -- kerb sits slightly proud of the sidewalk edge so they never z-fight
local PAINT_H = 0.024
local STRIPE_LONG = 2.6 -- a zebra stripe, along the traffic
local STRIPE_WIDE = 0.5
local STRIPE_STEP = 1.0
local CROSSING_FROM = 6.2 -- m from an intersection's middle to its crossing
local PARKING_W = 2.2

-- yaw for a flat right triangle whose legs run from its right angle toward
-- (sx, sz); see flat_triangle.
local TRI_YAW = {
	["-1,-1"] = 0,
	["-1,1"] = math.pi / 2,
	["1,1"] = math.pi,
	["1,-1"] = -math.pi / 2,
}

-- A flat right triangle of leg len lying on the ground, its right angle at
-- (cx, cz) and its legs running toward sx and sz (each -1 or 1): a wedge
-- turned on its side.
function Streets.flat_triangle(
	list: List,
	name: string,
	cx: number,
	cz: number,
	len: number,
	sx: number,
	sz: number,
	top: number,
	thick: number,
	color: string,
	material: string?
): Piece.Piece
	local yaw = TRI_YAW[`{sx},{sz}`]
	return Piece.make(
		list,
		name,
		"wedge",
		vector.create(thick, len, len),
		vector.create(cx + sx * len / 2, top - thick / 2, cz + sz * len / 2),
		color,
		material,
		vector.create(0, yaw, math.pi / 2)
	)
end

local function rect(
	list: List,
	name: string,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	top: number,
	thick: number,
	color: string,
	material: string?
)
	if x1 - x0 <= 0.001 or z1 - z0 <= 0.001 then
		return
	end
	Piece.make(
		list,
		name,
		"block",
		vector.create(x1 - x0, thick, z1 - z0),
		vector.create((x0 + x1) / 2, top - thick / 2, (z0 + z1) / 2),
		color,
		material
	)
end

export type Cuts = { nw: boolean, ne: boolean, sw: boolean, se: boolean }

-- A slab over x0..x1, z0..z1 with the corners named in cuts cut off at 45
-- degrees, leg len.
function Streets.chamfer_slab(
	list: List,
	name: string,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	len: number,
	cuts: Cuts,
	top: number,
	thick: number,
	color: string,
	material: string?
)
	local function cut(c: boolean): number
		return if c then len else 0
	end
	rect(list, name, x0 + len, x1 - len, z0, z1, top, thick, color, material)
	rect(
		list,
		name,
		x0,
		x0 + len,
		z0 + cut(cuts.nw),
		z1 - cut(cuts.sw),
		top,
		thick,
		color,
		material
	)
	rect(
		list,
		name,
		x1 - len,
		x1,
		z0 + cut(cuts.ne),
		z1 - cut(cuts.se),
		top,
		thick,
		color,
		material
	)
	if cuts.nw then
		Streets.flat_triangle(
			list,
			name,
			x0 + len,
			z0 + len,
			len,
			-1,
			-1,
			top,
			thick,
			color,
			material
		)
	end
	if cuts.ne then
		Streets.flat_triangle(
			list,
			name,
			x1 - len,
			z0 + len,
			len,
			1,
			-1,
			top,
			thick,
			color,
			material
		)
	end
	if cuts.sw then
		Streets.flat_triangle(
			list,
			name,
			x0 + len,
			z1 - len,
			len,
			-1,
			1,
			top,
			thick,
			color,
			material
		)
	end
	if cuts.se then
		Streets.flat_triangle(
			list,
			name,
			x1 - len,
			z1 - len,
			len,
			1,
			1,
			top,
			thick,
			color,
			material
		)
	end
end

-- Granite kerbs along a chamfered slab's edges.
function Streets.kerbs(
	list: List,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	len: number,
	cuts: Cuts,
	top: number
)
	local function cut(c: boolean): number
		return if c then len else 0
	end
	local function strip(ax: number, az: number, bx: number, bz: number, lift: number)
		local h = SLAB + lift
		local y = top + lift - h / 2
		local dx, dz = bx - ax, bz - az
		local length = math.sqrt(dx * dx + dz * dz)
		if length < 0.1 then
			return
		end
		-- Inset half a kerb toward the slab's middle, leaving KERB_PROUD outside
		-- so the granite face never lies flush with the sidewalk slab.
		local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
		local cx, cz = (ax + bx) / 2, (az + bz) / 2
		local nx, nz = -dz / length, dx / length
		if nx * (mx - cx) + nz * (mz - cz) < 0 then
			nx, nz = -nx, -nz
		end
		local inset = KERB_W / 2 - KERB_PROUD
		Piece.make(
			list,
			"kerb",
			"block",
			vector.create(length, h, KERB_W),
			vector.create(cx + nx * inset, y, cz + nz * inset),
			Palette.kerb,
			"Granite",
			vector.create(0, math.atan2(-dz, dx), 0)
		)
	end
	strip(x0 + cut(cuts.nw), z0, x1 - cut(cuts.ne), z0, 0.02)
	strip(x0 + cut(cuts.sw), z1, x1 - cut(cuts.se), z1, 0.02)
	strip(x0, z0 + cut(cuts.nw), x0, z1 - cut(cuts.sw), 0.02)
	strip(x1, z0 + cut(cuts.ne), x1, z1 - cut(cuts.se), 0.02)
	-- Chamfer kerbs sit 1 cm lower than straight ones so their tops never
	-- share a plane where they meet at a corner.
	if cuts.nw then
		strip(x0, z0 + len, x0 + len, z0, 0.01)
	end
	if cuts.ne then
		strip(x1 - len, z0, x1, z0 + len, 0.01)
	end
	if cuts.sw then
		strip(x0, z1 - len, x0 + len, z1, 0.01)
	end
	if cuts.se then
		strip(x1 - len, z1, x1, z1 - len, 0.01)
	end
end

local function paint(list: List, name: string, x: number, z: number, sx: number, sz: number)
	Piece.make(
		list,
		name,
		"block",
		vector.create(sx, PAINT_H, sz),
		vector.create(x, Grid.ROAD_TOP + PAINT_H / 2, z),
		Palette.paint,
		"SmoothPlastic"
	)
end

-- Zebra crossings on every arm of an intersection centered at (ix, iz).
local function crossings(list: List, ix: number, iz: number)
	local half = Grid.ROAD_W / 2
	for _, dir in { -1, 1 } do
		-- Across the east-west road, then across the north-south one.
		local k = -half + STRIPE_STEP / 2
		while k < half do
			paint(list, "zebra", ix + dir * CROSSING_FROM, iz + k, STRIPE_LONG, STRIPE_WIDE)
			paint(list, "zebra", ix + k, iz + dir * CROSSING_FROM, STRIPE_WIDE, STRIPE_LONG)
			k += STRIPE_STEP
		end
	end
end

local function manhole(list: List, x: number, z: number)
	Piece.make(
		list,
		"manhole",
		"cylinder",
		vector.create(0.02, 0.7, 0.7),
		vector.create(x, Grid.ROAD_TOP + 0.01, z),
		Palette.iron,
		"DiamondPlate",
		vector.create(0, 0, math.pi / 2)
	)
end

-- The asphalt, every block's sidewalk and kerbs, the crossings and the
-- parking lines.
function Streets.build(): List
	local list: List = {}
	local lo, hi, outer = Grid.ROAD_LO, Grid.ROAD_HI, Grid.OUTER
	-- One sheet of asphalt under everything.
	rect(
		list,
		"asphalt",
		-outer,
		outer + 40,
		-outer,
		outer + 40,
		Grid.ROAD_TOP,
		0.4,
		Palette.asphalt,
		"Asphalt"
	)
	-- The plaça's own island: its sidewalk ring sits a hair under the sim's
	-- paving, so the two never flicker where they meet.
	local all: Cuts = { nw = true, ne = true, sw = true, se = true }
	local a, b = Grid.ISLAND_LO, Grid.ISLAND_HI
	Streets.chamfer_slab(
		list,
		"island_walk",
		a,
		b,
		a,
		b,
		Grid.ISLAND_CHAMFER,
		all,
		-0.01,
		SLAB,
		Palette.sidewalk,
		"Pavement"
	)
	Streets.kerbs(list, a, b, a, b, Grid.ISLAND_CHAMFER, all, -0.01)
	-- The eight blocks round it: a sidewalk ring each (the buildings sit on
	-- it) with every corner cut.
	for _, blk in Grid.blocks() do
		Streets.chamfer_slab(
			list,
			`walk_{blk.name}`,
			blk.x0,
			blk.x1,
			blk.z0,
			blk.z1,
			Grid.BLOCK_CHAMFER,
			all,
			0,
			SLAB,
			Palette.sidewalk,
			"Pavement"
		)
		Streets.kerbs(list, blk.x0, blk.x1, blk.z0, blk.z1, Grid.BLOCK_CHAMFER, all, 0)
	end
	-- Crossings at the four intersections round the island.
	local mid_lo, mid_hi = (lo + a) / 2, (b + hi) / 2
	for _, ix in { mid_lo, mid_hi } do
		for _, iz in { mid_lo, mid_hi } do
			crossings(list, ix, iz)
		end
	end
	-- A solid line along each road's parking strip, on the far side from
	-- the plaça, between the crossings.
	local run0, run1 = mid_lo + CROSSING_FROM + 2, mid_hi - CROSSING_FROM - 2
	local line_lo, line_hi = lo + PARKING_W, hi - PARKING_W
	paint(list, "parking_line", (run0 + run1) / 2, line_lo, run1 - run0, 0.12)
	paint(list, "parking_line", (run0 + run1) / 2, line_hi, run1 - run0, 0.12)
	paint(list, "parking_line", line_lo, (run0 + run1) / 2, 0.12, run1 - run0)
	paint(list, "parking_line", line_hi, (run0 + run1) / 2, 0.12, run1 - run0)
	-- A few patches and covers so the asphalt is not one flat sheet.
	for _, p in
		{ { 12, -1.4 }, { 29, -0.6 }, { -1.6, 15 }, { 41.6, 26 }, { 20, 41.4 }, { -1.2, 33 } }
	do
		manhole(list, p[1], p[2])
	end
	for _, p in { { 24, -2, 3.2, 1.6 }, { 42, 9, 1.4, 2.6 }, { 7, 41.9, 2.4, 1.3 } } do
		Piece.make(
			list,
			"patch",
			"block",
			vector.create(p[3], 0.018, p[4]),
			vector.create(p[1], Grid.ROAD_TOP + 0.009, p[2]),
			Palette.asphalt_patch,
			"Asphalt"
		)
	end
	return list
end

Streets.PARKING_W = PARKING_W
Streets.CROSSING_FROM = CROSSING_FROM

return Streets
