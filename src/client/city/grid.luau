--!strict
-- The street grid round the plaça, in meters: where roads, sidewalks and
-- building lines run. Eixample-style: square blocks with their corners cut
-- at 45 degrees (xamfrans), one-way streets of one lane and a parking
-- strip. The plaça's island is the middle block; its walled square is the
-- sim's (src/sim/layouts/grey_placa.luau), 4 to 36 on both axes.
local Grid = {}

Grid.WALL_LO = 4 -- the sim's wall lines
Grid.WALL_HI = 36
Grid.WALL_HALF = 0.2
Grid.ISLAND_LO = 1.2 -- the plaça's sidewalk ring runs from the wall to here
Grid.ISLAND_HI = 38.8
Grid.ROAD_W = 6
Grid.WALK_W = 3 -- sidewalks of the blocks across the street
Grid.BLOCK_DEPTH = 40 -- the eight blocks round the island
Grid.ISLAND_CHAMFER = 3
Grid.BLOCK_CHAMFER = 6 -- leg of a block's cut corner, at its kerb
Grid.ROAD_TOP = -0.15 -- the road sits a kerb's height under the sidewalks
Grid.OUTER = 130 -- how far the massing and the ground reach

-- The near edge of the roads on each side of the island and where the next
-- blocks' kerbs start.
Grid.ROAD_LO = Grid.ISLAND_LO - Grid.ROAD_W -- -4.8
Grid.ROAD_HI = Grid.ISLAND_HI + Grid.ROAD_W -- 44.8

export type Block = {
	name: string,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	-- Which side faces the plaça: "s" means its south side does.
	faces: { string },
	-- Upper floors for every side but the far one; nil picks 4 or 5. The
	-- block south of the plaça stands between the camera and the pair, so
	-- it is a row of one-floor shops (tests/client/city_test.luau).
	floors: number?,
}

-- The eight blocks round the island, each with the sides that face it.
function Grid.blocks(): { Block }
	local lo, hi, d = Grid.ROAD_LO, Grid.ROAD_HI, Grid.BLOCK_DEPTH
	local a, b = Grid.ISLAND_LO, Grid.ISLAND_HI
	return {
		{ name = "north", x0 = a, x1 = b, z0 = lo - d, z1 = lo, faces = { "s" } },
		{ name = "south", x0 = a, x1 = b, z0 = hi, z1 = hi + d, faces = { "n" }, floors = 1 },
		{ name = "west", x0 = lo - d, x1 = lo, z0 = a, z1 = b, faces = { "e" } },
		{ name = "east", x0 = hi, x1 = hi + d, z0 = a, z1 = b, faces = { "w" } },
		{ name = "nw", x0 = lo - d, x1 = lo, z0 = lo - d, z1 = lo, faces = { "se" } },
		{ name = "ne", x0 = hi, x1 = hi + d, z0 = lo - d, z1 = lo, faces = { "sw" } },
		{ name = "sw", x0 = lo - d, x1 = lo, z0 = hi, z1 = hi + d, faces = { "ne" } },
		{ name = "se", x0 = hi, x1 = hi + d, z0 = hi, z1 = hi + d, faces = { "nw" } },
	}
end

return Grid
