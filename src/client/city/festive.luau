--!strict
-- Christmas in the plaça (BACKLOG item 44): what the city puts up from the
-- start of December to Reis (Epiphany, 6 January). Strings of warm bulbs
-- from the plaça's four lamps up to a star over the fountain, a wreath on
-- each lamp, a decorated tree on the plaça's north sidewalk in line with
-- the fountain, a star hung from every street lamp and bulbs strung
-- between the street lamps along each road. All of it overhead or outside
-- the wall, so the leash never meets it (tests/client/city_test.luau).
-- Pure Luau, like the rest of the city.
local Palette = require("./palette")
local Piece = require("./piece")

local Festive = {}

type List = { Piece.Piece }

export type SolidLike = { id: string, kind: { id: string }, center: vector, half: vector }

-- The star over the fountain.
Festive.STAR_AT = vector.create(20, 6.8, 20)
local STAR_R = 0.75 -- m, middle to a point
local STAR_BAR = 0.09 -- m, a stroke's thickness
-- Bulbs from the lamps to the star.
local CANOPY_BULBS = 16
local CANOPY_SAG = 0.7 -- m at the middle of a string
local BULB = 0.2 -- m across
-- The tree on the plaça's north sidewalk, its star facing the camera.
Festive.TREE_AT = vector.create(20, 0, 2.45)
local TREE_TIERS = { -- { y, radius, height }
	{ 1.0, 1.0, 1.1 },
	{ 1.75, 0.82, 0.95 },
	{ 2.45, 0.62, 0.85 },
	{ 3.05, 0.42, 0.7 },
}
local TREE_BAUBLES = 14
-- Wreaths on the plaça's lamps, above anything a pair reaches.
local WREATH_Y = 2.7 -- m
local WREATH_R = 0.26 -- m
local WREATH_TUFTS = 8
-- Bulbs between street lamps.
local STREET_STEP = 1.2 -- m between bulbs
local STREET_SAG = 0.9 -- m
local STREET_SEGMENTS = 4
-- Lamps further apart than this along a road are not strung together.
local STREET_SPAN_MAX = 16

local BULB_COLORS = { Palette.bulb, Palette.bulb, Palette.saffron, Palette.holly, Palette.bulb }
local BAUBLE_COLORS =
	{ Palette.holly, Palette.gold, Palette.cream, Palette.turquoise, Palette.magenta }

-- In season: from 1 December to 6 January (Reis), when Barcelona's
-- streets are lit.
function Festive.in_season(month: number, day: number): boolean
	return month == 12 or (month == 1 and day <= 6)
end

-- A thin bar from a to b.
local function bar(
	list: List,
	name: string,
	a: vector,
	b: vector,
	thick: number,
	color: string
): Piece.Piece
	local d = b - a
	local flat = math.sqrt(d.x * d.x + d.z * d.z)
	local yaw = math.atan2(-d.z, d.x)
	local rise = math.atan2(d.y, flat)
	return Piece.make(
		list,
		name,
		"block",
		vector.create(vector.magnitude(d), thick, thick),
		(a + b) / 2,
		color,
		"SmoothPlastic",
		vector.create(0, yaw, rise)
	)
end

-- A five-pointed star of glowing strokes at c, in the plane whose normal
-- is facing (flat).
local function star(list: List, name: string, c: vector, r: number, facing: vector, color: string)
	-- across: the star's own sideways, flat and square to facing.
	local across = vector.create(-facing.z, 0, facing.x)
	local points = {}
	for k = 0, 4 do
		local a = math.rad(k * 72)
		table.insert(points, c + across * (math.sin(a) * r) + vector.create(0, math.cos(a) * r, 0))
	end
	for k = 1, 5 do
		local a, b = points[k], points[(k + 1) % 5 + 1]
		-- Along the stroke, out to the points' tips, stepped slightly along
		-- facing so crossing bars do not share a plane.
		local d = vector.normalize(b - a)
		local lift = facing * ((k - 3) * 0.004)
		local p = bar(
			list,
			name,
			a - d * STAR_BAR * 0.5 + lift,
			b + d * STAR_BAR * 0.5 + lift,
			STAR_BAR,
			color
		)
		p.glow = true
	end
end

-- The point t (0 to 1) along a string hung from a to b, sagging sag.
local function hang(a: vector, b: vector, t: number, sag: number): vector
	return a + (b - a) * t - vector.create(0, sag * 4 * t * (1 - t), 0)
end

-- A sagging string from a to b with bulbs bulbs along it.
local function string_of_bulbs(
	list: List,
	a: vector,
	b: vector,
	sag: number,
	segments: number,
	bulbs: number,
	first: number
): number
	for k = 1, segments do
		bar(
			list,
			"xmas_wire",
			hang(a, b, (k - 1) / segments, sag),
			hang(a, b, k / segments, sag),
			0.025,
			Palette.iron
		)
	end
	for k = 1, bulbs do
		local p = Piece.make(
			list,
			"xmas_bulb",
			"ball",
			vector.create(BULB, BULB, BULB),
			hang(a, b, k / (bulbs + 1), sag) - vector.create(0, BULB * 0.4, 0),
			BULB_COLORS[(first + k - 2) % #BULB_COLORS + 1]
		)
		p.glow = true
	end
	return first + bulbs
end

-- The plaça's lamps: where each stands and where its crown is.
local function lamps(solids: { SolidLike }): { { at: vector, top: number, r: number } }
	local out = {}
	for _, s in solids do
		if s.kind.id == "lamppost" then
			table.insert(out, {
				at = vector.create(s.center.x, 0, s.center.z),
				top = s.center.y + s.half.y,
				r = s.half.x,
			})
		end
	end
	return out
end

local function canopy(list: List, solids: { SolidLike })
	local n = 1
	for _, l in lamps(solids) do
		local from = l.at + vector.create(0, l.top + 0.1, 0)
		n = string_of_bulbs(
			list,
			from,
			Festive.STAR_AT - vector.create(0, STAR_R * 0.6, 0),
			CANOPY_SAG,
			4,
			CANOPY_BULBS,
			n
		)
	end
	-- The star faces south, toward the camera.
	star(list, "xmas_star", Festive.STAR_AT, STAR_R, vector.create(0, 0, 1), Palette.gold)
	local core = Piece.make(
		list,
		"xmas_star_core",
		"ball",
		vector.create(0.36, 0.36, 0.12),
		Festive.STAR_AT,
		Palette.bulb
	)
	core.glow = true
	core.light = { range = 12, brightness = 0.6, color = Palette.saffron }
end

local function wreaths(list: List, solids: { SolidLike })
	for _, l in lamps(solids) do
		local r = l.r + WREATH_R
		for k = 1, WREATH_TUFTS do
			local a = k / WREATH_TUFTS * math.pi * 2
			Piece.make(
				list,
				"xmas_wreath",
				"ball",
				vector.create(0.2, 0.17, 0.2),
				l.at + vector.create(math.cos(a) * r, WREATH_Y, math.sin(a) * r),
				if k % 2 == 0 then Palette.pine else Palette.pine_dark,
				"Grass"
			)
		end
		-- A red bow on the side the camera sees.
		local front = l.at + vector.create(0, WREATH_Y, r + 0.08)
		for _, side in { -1, 1 } do
			Piece.make(
				list,
				"xmas_bow",
				"block",
				vector.create(0.16, 0.1, 0.04),
				front + vector.create(side * 0.08, 0.02, side * 0.004),
				Palette.holly,
				"Fabric",
				vector.create(0, 0, side * 0.35)
			)
		end
	end
end

local function tree(list: List)
	local c = Festive.TREE_AT
	Piece.box(list, "xmas_tree_tub", c.x, 0, c.z, 0.7, 0.5, 0.7, Palette.holly, "Fabric")
	Piece.post(list, "xmas_tree_trunk", c.x, 0.5, c.z, 0.1, 0.5, Palette.trunk, "Wood")
	for i, t in TREE_TIERS do
		Piece.make(
			list,
			"xmas_tree",
			"ball",
			vector.create(t[2] * 2, t[3], t[2] * 2),
			vector.create(c.x, t[1], c.z),
			if i % 2 == 0 then Palette.pine_dark else Palette.pine,
			"Grass"
		)
	end
	-- Baubles round the tiers, a golden angle apart so they spread.
	for k = 1, TREE_BAUBLES do
		local tier = TREE_TIERS[(k - 1) % #TREE_TIERS + 1]
		local a = k * 2.39996
		local r = tier[2] * 0.92
		local p = Piece.make(
			list,
			"xmas_bauble",
			"ball",
			vector.create(0.16, 0.16, 0.16),
			vector.create(c.x + math.cos(a) * r, tier[1] - tier[3] * 0.15, c.z + math.sin(a) * r),
			BAUBLE_COLORS[(k - 1) % #BAUBLE_COLORS + 1]
		)
		p.glow = k % 3 == 0
	end
	local top = TREE_TIERS[#TREE_TIERS]
	star(
		list,
		"xmas_tree_star",
		vector.create(c.x, top[1] + top[3] * 0.5 + 0.35, c.z),
		0.3,
		vector.create(0, 0, 1),
		Palette.gold
	)
end

-- The street lamps already in list: a star under each head, and bulbs
-- strung between neighbors along a road.
local function streets(list: List, built: List)
	local heads: { { at: vector, out: vector } } = {}
	local poles: { vector } = {}
	for _, p in built do
		if p.name == "fanal_pole" then
			table.insert(poles, p.at)
		end
	end
	for _, p in built do
		if p.name == "fanal_head" then
			local best, best_d = nil, math.huge
			for _, q in poles do
				local d = (q.x - p.at.x) ^ 2 + (q.z - p.at.z) ^ 2
				if d < best_d then
					best, best_d = q, d
				end
			end
			if best then
				local out = vector.normalize(vector.create(p.at.x - best.x, 0, p.at.z - best.z))
				table.insert(heads, { at = p.at, out = out })
			end
		end
	end
	for _, h in heads do
		star(list, "xmas_fanal_star", h.at - vector.create(0, 0.95, 0), 0.42, h.out, Palette.gold)
	end
	local n = 1
	for i, a in heads do
		for j = i + 1, #heads do
			local b = heads[j]
			local same_road = vector.magnitude(a.out - b.out) < 1e-3
			local d = vector.magnitude(b.at - a.at)
			local in_line = math.abs(vector.dot(b.at - a.at, a.out)) < 0.05
			if same_road and in_line and d <= STREET_SPAN_MAX then
				local bulbs = math.max(1, math.floor(d / STREET_STEP) - 1)
				local lift = vector.create(0, 0.2, 0)
				n = string_of_bulbs(
					list,
					a.at + lift,
					b.at + lift,
					STREET_SAG,
					STREET_SEGMENTS,
					bulbs,
					n
				)
			end
		end
	end
end

-- Every festive piece; built: the city's pieces so far (for the street
-- lamps), solids: the layout's.
function Festive.build(solids: { SolidLike }, built: List): List
	local list: List = {}
	canopy(list, solids)
	wreaths(list, solids)
	tree(list)
	streets(list, built)
	return list
end

return Festive
