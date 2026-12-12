--!strict
--!native
-- The layout's solids by where they stand, for collide: a body tests the
-- solids near it, not every solid in the map. Built once per world; solids
-- never move. A query returns solid indices in ascending order, the order of
-- the full list, and leaves out only solids that cannot touch the query's
-- square, so collide's answers are bit for bit the full list's. Ported from
-- PoLR 2 sim/solid_grid.gd.
local Kind = require("./kind")
local Solid = require("./solid")

-- Cell edge in meters: a body's query touches one to four cells.
local CELL = 4.0
-- Footprints grow by this much, so rounding never leaves out a solid that
-- just touches.
local PAD = 0.01

export type SolidGrid = {
	solids: { Solid.Solid },
	-- Per solid: true where it blocks bodies (not ground, and solid to bodies).
	blocker: { boolean },
	-- Per solid: true where it is ground, which gives bodies their floor.
	ground: { boolean },
	top: { number },
	bottom: { number },
	-- Per solid: its footprint's box on the ground plane.
	lo_x: { number },
	lo_z: { number },
	hi_x: { number },
	hi_z: { number },
	cells: { [number]: { [number]: { number } } },
	-- The query that last marked each solid, so a solid in two cells is
	-- listed once.
	mark: { number },
	query: number,
}

local SolidGrid = {}

local function cell(v: number): number
	return math.floor(v / CELL)
end

function SolidGrid.new(solids: { Solid.Solid }?): SolidGrid
	local list: { Solid.Solid } = solids or {}
	local g: SolidGrid = {
		solids = list,
		blocker = {},
		ground = {},
		top = {},
		bottom = {},
		lo_x = {},
		lo_z = {},
		hi_x = {},
		hi_z = {},
		cells = {},
		mark = {},
		query = 0,
	}
	for i, s in list do
		local is_ground = s.kind.shape == "ground"
		g.ground[i] = is_ground
		g.blocker[i] = not is_ground and Kind.is_solid(s.kind)
		g.top[i] = Solid.top(s)
		g.bottom[i] = Solid.bottom(s)
		g.mark[i] = 0
		local c = math.abs(s.cos_yaw)
		local n = math.abs(s.sin_yaw)
		local ex = c * s.half.x + n * s.half.z
		local ez = n * s.half.x + c * s.half.z
		if s.kind.shape == "pole" then
			ex = math.max(ex, Solid.radius(s))
			ez = math.max(ez, Solid.radius(s))
		end
		g.lo_x[i] = s.center.x - ex - PAD
		g.lo_z[i] = s.center.z - ez - PAD
		g.hi_x[i] = s.center.x + ex + PAD
		g.hi_z[i] = s.center.z + ez + PAD
		for cx = cell(g.lo_x[i]), cell(g.hi_x[i]) do
			local col = g.cells[cx]
			if col == nil then
				col = {}
				g.cells[cx] = col
			end
			for cz = cell(g.lo_z[i]), cell(g.hi_z[i]) do
				local list_at = col[cz]
				if list_at == nil then
					list_at = {}
					col[cz] = list_at
				end
				table.insert(list_at, i)
			end
		end
	end
	return g
end

-- Into out: the solids whose footprint, grown by reach, overlaps the square
-- of half-size half round (x, z), in ascending order.
function SolidGrid.near(
	g: SolidGrid,
	x: number,
	z: number,
	half: number,
	reach: number,
	out: { number }
)
	table.clear(out)
	g.query += 1
	local q = g.query
	local r = half + reach
	for cx = cell(x - r), cell(x + r) do
		local col = g.cells[cx]
		if col == nil then
			continue
		end
		for cz = cell(z - r), cell(z + r) do
			local ids = col[cz]
			if ids == nil then
				continue
			end
			for _, i in ids do
				if g.mark[i] == q then
					continue
				end
				g.mark[i] = q
				if g.lo_x[i] - reach > x + half or g.hi_x[i] + reach < x - half then
					continue
				end
				if g.lo_z[i] - reach > z + half or g.hi_z[i] + reach < z - half then
					continue
				end
				table.insert(out, i)
			end
		end
	end
	table.sort(out)
end

return SolidGrid
