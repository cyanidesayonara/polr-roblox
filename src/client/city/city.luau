--!strict
-- The whole dressed world as pieces: the plaça from the sim's solids, the
-- streets and blocks round it, and plain massing out to the horizon for
-- the title flyover. Pure and seeded, so every client builds the same city
-- and tests/client/city_test.luau checks the very pieces the game draws.
local Buildings = require("./buildings")
local Festive = require("./festive")
local Grid = require("./grid")
local Palette = require("./palette")
local Piece = require("./piece")
local Placa = require("./placa")
local Rng = require("./rng")
local StreetProps = require("./street_props")
local Streets = require("./streets")

local City = {}

City.SEED = 1888 -- the year of the Exposició Universal, a fixed city

type List = { Piece.Piece }

local SQRT2 = math.sqrt(2)
-- An intersection's chamfers are drawn in full when this near its middle.
local DETAIL_NEAR = 12
-- Plain facades this near the plaça's middle still get windows.
local WINDOWS_NEAR = 46
local MIDDLE = vector.create(20, 0, 20)

local function append(into: List, from: List)
	for _, p in from do
		table.insert(into, p)
	end
end

local function has(list: { string }, s: string): boolean
	return table.find(list, s) ~= nil
end

-- The four sides and four cut corners of one block's buildings.
local function block_buildings(list: List, blk: Grid.Block, rng: Rng.Rng, near: { vector })
	local w = Grid.WALK_W
	local x0, x1, z0, z1 = blk.x0 + w, blk.x1 - w, blk.z0 + w, blk.z1 - w
	local leg = Grid.BLOCK_CHAMFER + w * SQRT2 - 2 * w
	local sides = {
		{ "n", vector.create((x0 + x1) / 2, 0, z0), vector.create(0, 0, -1), x1 - x0 - 2 * leg, 0 },
		{ "s", vector.create((x0 + x1) / 2, 0, z1), vector.create(0, 0, 1), x1 - x0 - 2 * leg, 0 },
		{
			"w",
			vector.create(x0, 0, (z0 + z1) / 2),
			vector.create(-1, 0, 0),
			z1 - z0 - 2 * leg,
			-0.24,
		},
		{
			"e",
			vector.create(x1, 0, (z0 + z1) / 2),
			vector.create(1, 0, 0),
			z1 - z0 - 2 * leg,
			-0.24,
		},
	}
	for _, s in sides do
		Buildings.run(list, {
			center = s[2],
			normal = s[3],
			length = s[4],
			detail = has(blk.faces, s[1]),
			windows = vector.magnitude(s[2] - MIDDLE) < WINDOWS_NEAR,
			floors = if s[1] == "s" then nil else blk.floors,
			height_bias = s[5],
		}, rng)
	end
	local corners = {
		{ x0, z0, -1, -1 },
		{ x1, z0, 1, -1 },
		{ x0, z1, -1, 1 },
		{ x1, z1, 1, 1 },
	}
	for _, c in corners do
		local cx, cz, sx, sz = c[1], c[2], c[3], c[4]
		-- The cut runs from (cx - sx * leg, cz) to (cx, cz - sz * leg).
		local mid = vector.create(cx - sx * leg / 2, 0, cz - sz * leg / 2)
		local detail = false
		for _, n in near do
			if vector.magnitude(mid - n) < DETAIL_NEAR then
				detail = true
			end
		end
		Buildings.corner(list, {
			center = mid,
			normal = vector.create(sx / SQRT2, 0, sz / SQRT2),
			length = leg * SQRT2,
			detail = detail,
			windows = vector.magnitude(mid - MIDDLE) < WINDOWS_NEAR,
			floors = if sz < 0 then blk.floors else nil,
			height_bias = -0.48,
		}, rng)
	end
end

-- Plain blocks of the next ring out, for the flyover: a sidewalk and a ring
-- of boxes round a courtyard.
local function outer_blocks(list: List, rng: Rng.Rng)
	local spans = {
		{
			Grid.ROAD_LO - Grid.BLOCK_DEPTH * 2 - Grid.ROAD_W,
			Grid.ROAD_LO - Grid.BLOCK_DEPTH - Grid.ROAD_W,
		},
		{ Grid.ROAD_LO - Grid.BLOCK_DEPTH, Grid.ROAD_LO },
		{ Grid.ISLAND_LO, Grid.ISLAND_HI },
		{ Grid.ROAD_HI, Grid.ROAD_HI + Grid.BLOCK_DEPTH },
		{
			Grid.ROAD_HI + Grid.BLOCK_DEPTH + Grid.ROAD_W,
			Grid.ROAD_HI + Grid.BLOCK_DEPTH * 2 + Grid.ROAD_W,
		},
	}
	local all: Streets.Cuts = { nw = true, ne = true, sw = true, se = true }
	for i, xs in spans do
		for j, zs in spans do
			if i == 1 or i == 5 or j == 1 or j == 5 then
				local x0, x1, z0, z1 = xs[1], xs[2], zs[1], zs[2]
				Streets.chamfer_slab(
					list,
					"outer_walk",
					x0,
					x1,
					z0,
					z1,
					Grid.BLOCK_CHAMFER,
					all,
					0,
					0.15,
					Palette.sidewalk,
					"Pavement"
				)
				local w, d = Grid.WALK_W, Buildings.DEPTH
				local bx0, bx1, bz0, bz1 = x0 + w, x1 - w, z0 + w, z1 - w
				local function h(): number
					return Rng.range(rng, 15, 21)
				end
				local function c(): string
					return Rng.pick(rng, Palette.FACADES)
				end
				local cut = Grid.BLOCK_CHAMFER
				Buildings.mass(list, (bx0 + bx1) / 2, bz0 + d / 2, bx1 - bx0 - cut * 2, d, h(), c())
				Buildings.mass(list, (bx0 + bx1) / 2, bz1 - d / 2, bx1 - bx0 - cut * 2, d, h(), c())
				Buildings.mass(list, bx0 + d / 2, (bz0 + bz1) / 2, d, bz1 - bz0 - cut * 2, h(), c())
				Buildings.mass(list, bx1 - d / 2, (bz0 + bz1) / 2, d, bz1 - bz0 - cut * 2, h(), c())
				for _, k in { { bx0, bz0 }, { bx1, bz0 }, { bx0, bz1 }, { bx1, bz1 } } do
					local p = Piece.box(list, "mass", k[1], 0, k[2], d, h(), d, c(), "Plaster")
					p.rot = vector.create(0, math.pi / 4, 0)
					p.at = vector.create(
						k[1] + (if k[1] == bx0 then cut else -cut),
						p.at.y,
						k[2] + (if k[2] == bz0 then cut else -cut)
					)
				end
			end
		end
	end
end

-- The hills of Collserola to the north and the sea to the south east,
-- far beyond the streets.
local function horizon(list: List)
	-- A long low ridge of overlapping humps, hazy in the distance.
	local humps = {
		{ -330, -380, 70 },
		{ -220, -350, 85 },
		{ -110, -390, 110 },
		{ 10, -360, 95 },
		{ 130, -400, 125 },
		{ 250, -370, 90 },
		{ 360, -390, 75 },
	}
	for _, h in humps do
		Piece.make(
			list,
			"hill",
			"ball",
			vector.create(260, h[3], 160),
			vector.create(h[1], 0, h[2]),
			Palette.hill,
			"Grass"
		)
	end
	Piece.make(
		list,
		"sea",
		"block",
		vector.create(1200, 0.4, 500),
		vector.create(20, -0.6, 430),
		Palette.sea,
		"Glass"
	)
end

-- Every piece of the dressed world. solids: the layout's sim solids;
-- festive: with the Christmas lights up (Festive.in_season).
function City.build(solids: { Placa.SolidLike }, festive: boolean?): List
	local list: List = {}
	append(list, Placa.build(solids))
	append(list, Streets.build())
	local rng = Rng.new(City.SEED)
	append(list, StreetProps.build(City.SEED + 1))
	if festive then
		append(list, Festive.build(solids :: any, list))
	end
	local mid_lo = (Grid.ROAD_LO + Grid.ISLAND_LO) / 2
	local mid_hi = (Grid.ISLAND_HI + Grid.ROAD_HI) / 2
	local near = {
		vector.create(mid_lo, 0, mid_lo),
		vector.create(mid_hi, 0, mid_lo),
		vector.create(mid_lo, 0, mid_hi),
		vector.create(mid_hi, 0, mid_hi),
	}
	for _, blk in Grid.blocks() do
		block_buildings(list, blk, rng, near)
	end
	outer_blocks(list, rng)
	horizon(list)
	return list
end

return City
