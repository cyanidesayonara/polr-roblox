--!strict
-- The plaça (square) itself as pieces: each sim solid dressed in the
-- Trencadis palette, the panot paving and its inlays, and the festa
-- garlands. Honest by rule (tests/client/city_test.luau): below head height
-- nothing stands where the sim has no solid, and nothing stands much taller
-- or wider than its solid, so the leash never seems to pass through a thing.
local Palette = require("./palette")
local Piece = require("./piece")

local Placa = {}

-- What the dressing needs of a sim solid (src/sim/solid.luau); duck typed,
-- because the client cannot require the sim by a relative path in Studio.
export type SolidLike = {
	id: string,
	kind: { id: string, shape: string },
	center: vector,
	half: vector,
	yaw: number,
}

type List = { Piece.Piece }

local GROUT_STEP = 2 -- m between grout lines on the paving
local GROUT_W = 0.05
-- Flat paving inlays sit in distinct vertical layers under 0.03 m so none
-- share a plane where they cross.
local INLAY_H = 0.006
local GROUT_X_TOP = 0.008
local GROUT_Z_TOP = 0.011
local BORDER_TOP = 0.014
local PATH_A_TOP = 0.017
local PATH_B_TOP = 0.020
local RING_TOP = 0.023
local BORDER_W = 0.8 -- the darker band of paving inside the wall
local WALL_INSET = 0.2 -- perimeter wall half-thickness so border slabs stay clear of the walls
local PILASTER_STEP = 4 -- m between the wall's pilasters
local GARLAND_FLAGS = 11 -- pennants between two lamps
local GARLAND_SAG = 0.65
local Y_UP = vector.create(0, 1, 0)
-- Square football's pitch, as FootballRound has it (tests/client/
-- city_test.luau checks they agree): the goal mouths against the north
-- and south walls, painted on the wall like street goals, with their goal
-- lines, the halfway line and the kick-off spot painted on the paving.
local PITCH = {
	middle_x = 20,
	mouth = 2,
	north = 4.2,
	south = 35.8,
	line = 2.0,
	kickoff = vector.create(24, 0, 20),
	fountain = 1.5, -- the basin's half width; the halfway line stops short
}
local LINE_W = 0.1
local PAINT_H = 0.006
local PAINT_Y = 0.029 - PAINT_H / 2 -- over every paving inlay and tree grate, under 0.03 m
local CROSSBAR_Y = 1.0 -- m: the painted crossbar, under the coping

local function yaw_rot(yaw: number): vector?
	if math.abs(yaw) < 1e-6 then
		return nil
	end
	return vector.create(0, yaw, 0)
end

-- A flat inlay lying on the paving with its top face at top_y.
local function inlay(
	list: List,
	name: string,
	x: number,
	z: number,
	sx: number,
	sz: number,
	color: string,
	top_y: number,
	yaw: number?
)
	local p = Piece.make(
		list,
		name,
		"block",
		vector.create(sx, INLAY_H, sz),
		vector.create(x, top_y - INLAY_H / 2, z),
		color,
		"SmoothPlastic",
		if yaw then vector.create(0, yaw, 0) else nil
	)
	return p
end

local function paving(list: List, s: SolidLike)
	local c, h = s.center, s.half
	local top = c.y + h.y
	local x0, x1, z0, z1 = c.x - h.x, c.x + h.x, c.z - h.z, c.z + h.z
	Piece.make(list, "paving", "block", h * 2, c, Palette.panot, "Pavement")
	-- A darker band inside the wall, like the plain slabs round a square,
	-- inset clear of the wall blocks.
	local inner_x = h.x - WALL_INSET
	local inner_z = h.z - WALL_INSET
	for _, side in { -1, 1 } do
		inlay(
			list,
			"border_ns",
			c.x,
			c.z + side * (inner_z - BORDER_W / 2),
			inner_x * 2,
			BORDER_W,
			Palette.panot_dark,
			BORDER_TOP
		)
		inlay(
			list,
			"border_ew",
			c.x + side * (inner_x - BORDER_W / 2),
			c.z,
			BORDER_W,
			inner_z * 2 - BORDER_W * 2,
			Palette.panot_dark,
			BORDER_TOP
		)
	end
	-- Grout lines on a two-meter grid of big panots.
	local x = x0 + GROUT_STEP
	while x < x1 - 0.5 do
		inlay(
			list,
			"grout_x",
			x,
			c.z,
			GROUT_W,
			inner_z * 2 - BORDER_W * 2,
			Palette.grout,
			GROUT_X_TOP
		)
		x += GROUT_STEP
	end
	local z = z0 + GROUT_STEP
	while z < z1 - 0.5 do
		inlay(
			list,
			"grout_z",
			c.x,
			z,
			inner_x * 2 - BORDER_W * 2,
			GROUT_W,
			Palette.grout,
			GROUT_Z_TOP
		)
		z += GROUT_STEP
	end
	-- Two diagonal paths of dark slabs crossing the square, corner to corner,
	-- and a ring of mosaic chips round where the fountain stands.
	local span = math.sqrt((inner_x * 2) ^ 2 + (inner_z * 2) ^ 2) - BORDER_W * 4
	inlay(list, "path_a", c.x, c.z, span, 0.7, Palette.panot_dark, PATH_A_TOP, math.pi / 4)
	inlay(list, "path_b", c.x, c.z, span, 0.7, Palette.panot_dark, PATH_B_TOP, -math.pi / 4)
	local _ = top
end

-- The mosaic ring of chips round the fountain, on the paving.
local function fountain_ring(list: List, c: vector, radius: number)
	local chips = 28
	for i = 1, chips do
		local a = (i - 1) / chips * math.pi * 2
		inlay(
			list,
			"ring_chip",
			c.x + math.cos(a) * radius,
			c.z + math.sin(a) * radius,
			0.5,
			0.28,
			Palette.MOSAIC[(i - 1) % #Palette.MOSAIC + 1],
			RING_TOP,
			-a
		)
	end
end

local function fountain(list: List, s: SolidLike)
	local c, h = s.center, s.half
	local top = c.y + h.y
	-- The basin: a plinth, its wall and a coping a hair wider.
	Piece.box(
		list,
		"fountain_base",
		c.x,
		0,
		c.z,
		h.x * 2,
		0.15,
		h.z * 2,
		Palette.plinth,
		"Concrete"
	)
	Piece.box(
		list,
		"fountain_wall",
		c.x,
		0.15,
		c.z,
		h.x * 2 - 0.1,
		top - 0.27,
		h.z * 2 - 0.1,
		Palette.navy,
		"SmoothPlastic"
	)
	-- The coping is a ring of four stones round the water.
	local rim = 0.28
	for _, side in { -1, 1 } do
		Piece.box(
			list,
			"fountain_coping",
			c.x,
			top - 0.12,
			c.z + side * (h.z - rim / 2 + 0.04),
			h.x * 2 + 0.08,
			0.12,
			rim,
			Palette.cornice,
			"Limestone"
		)
		Piece.box(
			list,
			"fountain_coping",
			c.x + side * (h.x - rim / 2 + 0.04),
			top - 0.12,
			c.z,
			rim,
			0.12,
			h.z * 2 - rim * 2 + 0.08,
			Palette.cornice,
			"Limestone"
		)
	end
	Piece.box(
		list,
		"fountain_floor",
		c.x,
		top - 0.45,
		c.z,
		h.x * 2 - 0.3,
		0.1,
		h.z * 2 - 0.3,
		Palette.navy,
		"SmoothPlastic"
	)
	-- Trencadis chips on the coping, round all four sides.
	local idx = 1
	for _, axis in { "x", "z" } do
		local len = if axis == "x" then h.x else h.z
		local t = -len + 0.35
		while t <= len - 0.35 do
			for _, side in { -1, 1 } do
				local px = if axis == "x" then c.x + t else c.x + side * (h.x - 0.02)
				local pz = if axis == "x" then c.z + side * (h.z - 0.02) else c.z + t
				local p = Piece.box(
					list,
					"fountain_chip",
					px,
					top,
					pz,
					if axis == "x" then 0.42 else 0.12,
					0.03,
					if axis == "x" then 0.12 else 0.42,
					Palette.MOSAIC[(idx - 1) % #Palette.MOSAIC + 1]
				)
				p.rot = vector.create(0, (idx % 3 - 1) * 0.12, 0)
				idx += 1
			end
			t += 0.62
		end
	end
	-- Water, a middle column and a small bowl with a jet. The column stands
	-- in the basin's middle, where the leash rides over the rim, not the
	-- spout (tests/client/city_test.luau lets it stand tall).
	local water = Piece.box(
		list,
		"fountain_water",
		c.x,
		top - 0.16, -- clear of the block under it: level, the two flickered
		c.z,
		h.x * 2 - 0.3,
		0.06,
		h.z * 2 - 0.3,
		Palette.water,
		"Glass"
	)
	water.alpha = 0.25
	water.sway = "water"
	Piece.post(
		list,
		"fountain_spout",
		c.x,
		top - 0.2,
		c.z,
		0.16,
		0.75,
		Palette.cornice,
		"Limestone"
	)
	Piece.post(
		list,
		"fountain_spout_bowl",
		c.x,
		top + 0.5,
		c.z,
		0.42,
		0.1,
		Palette.cornice,
		"Limestone"
	)
	local jet = Piece.make(
		list,
		"fountain_spout_jet",
		"ball",
		vector.create(0.3, 0.55, 0.3),
		vector.create(c.x, top + 0.85, c.z),
		Palette.water,
		"Glass"
	)
	jet.alpha = 0.35
	jet.sway = "jet"
	fountain_ring(list, c, h.x + 1.05)
end

local function lamppost(list: List, s: SolidLike, lamps: { vector })
	local c, h = s.center, s.half
	local r = h.x
	local top = c.y + h.y
	-- Its foot is slim enough for a leash wound at the sim's radius to show.
	Piece.post(list, s.id .. "_foot", c.x, 0, c.z, r + 0.03, 0.35, Palette.iron_green, "Metal")
	Piece.post(list, s.id .. "_shaft", c.x, 0.35, c.z, r, top - 0.35, Palette.iron_green, "Metal")
	Piece.post(list, s.id .. "_ring", c.x, 1.6, c.z, r + 0.04, 0.1, Palette.iron_green, "Metal")
	-- Above head height: arms and three lanterns, modernista style.
	Piece.post(
		list,
		s.id .. "_crown",
		c.x,
		top - 0.3,
		c.z,
		r + 0.05,
		0.25,
		Palette.iron_green,
		"Metal"
	)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + math.pi / 2
		local dx, dz = math.cos(a), math.sin(a)
		local ax, az = dx * 0.45, dz * 0.45
		Piece.make(
			list,
			s.id .. "_arm",
			"block",
			vector.create(0.38, 0.05, 0.05),
			vector.create(c.x + dx * 0.26, top - 0.15, c.z + dz * 0.26),
			Palette.iron_green,
			"Metal",
			vector.create(0, -a, 0)
		)
		Piece.box(
			list,
			s.id .. "_cap",
			c.x + ax,
			top - 0.05,
			c.z + az,
			0.26,
			0.08,
			0.26,
			Palette.iron_green,
			"Metal"
		)
		local glass = Piece.box(
			list,
			s.id .. "_lantern",
			c.x + ax,
			top - 0.45,
			c.z + az,
			0.2,
			0.4,
			0.2,
			Palette.cream
		)
		glass.glow = true
		if i == 0 then
			glass.light = { range = 14, brightness = 0.8, color = Palette.saffron }
		end
	end
	table.insert(lamps, vector.create(c.x, top - 0.2, c.z))
end

local function pole(list: List, s: SolidLike, lamps: { vector })
	local c, h = s.center, s.half
	local r = h.x
	local top = c.y + h.y
	local kind = s.kind.id
	if kind == "lamppost" then
		lamppost(list, s, lamps)
	elseif kind == "tree" then
		-- A plane tree in an iron grate, the canopy high and fading when it
		-- hides a pair (the client's ambient script).
		Piece.box(list, s.id .. "_grate", c.x, 0, c.z, 1.3, 0.02, 1.3, Palette.iron, "DiamondPlate")
		Piece.post(list, s.id .. "_trunk", c.x, 0, c.z, r, top - 1.5, Palette.trunk, "Wood")
		local canopy = {
			{ 0, 0, 0, 4.2, 2.6, Palette.foliage },
			{ 0.9, 0.7, -0.6, 2.8, 2.0, Palette.foliage_dark },
			{ -1.0, 0.4, 0.5, 2.6, 1.8, Palette.leaf_dark },
			{ 0.2, 1.3, 0.3, 2.2, 1.6, Palette.foliage },
		}
		for i, b in canopy do
			local p = Piece.make(
				list,
				`{s.id}_leaves_{i}`,
				"ball",
				vector.create(b[4], b[5], b[4]),
				vector.create(c.x + b[1], top - 1.2 + b[2], c.z + b[3]),
				b[6],
				"Grass"
			)
			p.fade = true
			p.sway = "leaves"
		end
	elseif kind == "bollard" then
		-- A Barcelona pilona: cast iron, a collar and a round head.
		Piece.post(list, s.id, c.x, 0, c.z, r, top - 0.1, Palette.iron, "Metal")
		Piece.post(
			list,
			s.id .. "_collar",
			c.x,
			top - 0.3,
			c.z,
			r + 0.015,
			0.06,
			Palette.iron,
			"Metal"
		)
		Piece.make(
			list,
			s.id .. "_head",
			"ball",
			vector.create(r * 2, 0.2, r * 2),
			vector.create(c.x, top - 0.1, c.z),
			Palette.iron,
			"Metal"
		)
		Piece.post(list, s.id .. "_band", c.x, top - 0.45, c.z, r + 0.01, 0.05, Palette.saffron)
	elseif kind == "hydrant" then
		Piece.post(list, s.id, c.x, 0, c.z, r - 0.02, top - 0.12, Palette.hydrant, "Metal")
		Piece.post(list, s.id .. "_cap", c.x, top - 0.12, c.z, r, 0.12, Palette.hydrant, "Metal")
		Piece.make(
			list,
			s.id .. "_nozzle",
			"cylinder",
			vector.create(r * 2 + 0.02, 0.08, 0.08),
			vector.create(c.x, top - 0.3, c.z),
			Palette.iron,
			"Metal"
		)
	else
		Piece.post(list, s.id, c.x, c.y - h.y, c.z, r, h.y * 2, "#3a3a3a")
	end
end

local function bench(list: List, s: SolidLike)
	local c, h = s.center, s.half
	local top = c.y + h.y
	local rot = yaw_rot(s.yaw)
	local function at(lx: number, y: number, lz: number): vector
		return vector.create(c.x, 0, c.z) + Piece.turn(rot, vector.create(lx, y, lz))
	end
	local function block(
		name: string,
		lx: number,
		y: number,
		lz: number,
		sx: number,
		sy: number,
		sz: number,
		color: string,
		mat: string?
	)
		Piece.make(list, name, "block", vector.create(sx, sy, sz), at(lx, y, lz), color, mat, rot)
	end
	-- Two stone feet, a wooden seat of three slats and a backrest, mosaic
	-- on the ends.
	for _, side in { -1, 1 } do
		block(
			s.id .. "_foot",
			side * (h.x - 0.2),
			0.2,
			0,
			0.3,
			0.4,
			h.z * 2 - 0.05,
			Palette.cornice,
			"Limestone"
		)
	end
	for i = -1, 1 do
		block(s.id .. "_slat", 0, 0.44, i * 0.16 + 0.04, h.x * 2, 0.06, 0.13, Palette.wood, "Wood")
	end
	block(s.id .. "_back", 0, top - 0.12, -h.z + 0.06, h.x * 2, 0.22, 0.08, Palette.wood, "Wood")
	block(s.id .. "_back_post", 0, 0.62, -h.z + 0.06, 0.1, 0.36, 0.06, Palette.iron, "Metal")
	for i, side in { -1, 1 } do
		block(
			`{s.id}_mosaic_{i}`,
			side * (h.x - 0.06),
			0.24,
			0,
			0.14,
			0.4,
			h.z * 2 - 0.02,
			Palette.MOSAIC[i + 1]
		)
	end
end

local function box_prop(list: List, s: SolidLike)
	local c, h = s.center, s.half
	local kind = s.kind.id
	if kind == "fountain" then
		fountain(list, s)
	elseif kind == "bench" then
		bench(list, s)
	elseif kind == "bin" then
		-- A paperera: a round bin on a post.
		Piece.post(list, s.id .. "_post", c.x, 0, c.z, 0.05, 0.5, Palette.iron, "Metal")
		Piece.post(list, s.id, c.x, 0.4, c.z, h.x - 0.04, 0.55, Palette.bin, "Metal")
		Piece.post(list, s.id .. "_rim", c.x, 0.93, c.z, h.x - 0.02, 0.05, Palette.iron, "Metal")
	elseif kind == "perimeter" then
		local rot = yaw_rot(s.yaw)
		local top = c.y + h.y
		local coping_h = 0.14
		-- Trim the north-south pair's perpendicular neighbors (east/west walls)
		-- so bodies, copings and footings butt cleanly at the four corners.
		local trim = if math.abs(math.sin(s.yaw)) > 0.5 then h.z * 2 else 0
		local body_h = h.y * 2 - coping_h
		-- A low stone wall stopping under its terracotta coping, with pilasters.
		Piece.make(
			list,
			s.id,
			"block",
			vector.create(h.x * 2 - trim, body_h, h.z * 2),
			vector.create(c.x, top - coping_h - body_h / 2, c.z),
			Palette.plaster,
			"Limestone",
			rot
		)
		Piece.make(
			list,
			s.id .. "_coping",
			"block",
			vector.create(
				if trim > 0 then h.x * 2 - trim - 0.1 else h.x * 2 + 0.1,
				coping_h,
				h.z * 2 + 0.1
			),
			vector.create(c.x, top - coping_h / 2, c.z),
			Palette.terracotta,
			"Brick",
			rot
		)
		Piece.make(
			list,
			s.id .. "_footing",
			"block",
			vector.create(
				if trim > 0 then h.x * 2 - trim - 0.06 else h.x * 2 + 0.06,
				0.2,
				h.z * 2 + 0.06
			),
			vector.create(c.x, 0.1, c.z),
			Palette.plinth,
			"Concrete",
			rot
		)
		local n = math.floor(h.x * 2 / PILASTER_STEP)
		for i = 1, n - 1 do
			local lx = -h.x + i * PILASTER_STEP
			local at = c + Piece.turn(rot, vector.create(lx, 0, 0))
			Piece.make(
				list,
				s.id .. "_pilaster",
				"block",
				vector.create(0.45, h.y * 2 + 0.04, h.z * 2 + 0.08),
				at,
				Palette.cornice,
				"Limestone",
				rot
			)
			-- A pot of geraniums on every other pilaster.
			if i % 2 == 0 then
				Piece.post(
					list,
					s.id .. "_pot",
					at.x,
					top,
					at.z,
					0.16,
					0.16,
					Palette.terracotta,
					"Brick"
				)
				Piece.make(
					list,
					s.id .. "_flowers",
					"ball",
					vector.create(0.34, 0.18, 0.34),
					vector.create(at.x, top + 0.2, at.z),
					Palette.coral,
					"Grass"
				)
			end
		end
	else
		Piece.make(list, s.id, "block", h * 2, c, "#8c7b6b", nil, yaw_rot(s.yaw))
	end
end

-- Pennants strung high between neighboring lamps, well above the leash.
local function garlands(list: List, lamps: { vector })
	if #lamps < 2 then
		return
	end
	local mid = vector.zero
	for _, p in lamps do
		mid += p
	end
	mid /= #lamps
	table.sort(lamps, function(a, b)
		return math.atan2(a.z - mid.z, a.x - mid.x) < math.atan2(b.z - mid.z, b.x - mid.x)
	end)
	local idx = 1
	for i = 1, #lamps do
		local a = lamps[i]
		local b = lamps[i % #lamps + 1]
		local d = b - a
		local yaw = math.atan2(-d.z, d.x)
		Piece.make(
			list,
			"garland_string",
			"block",
			vector.create(math.max(0.1, vector.magnitude(d) - 0.12), 0.02, 0.02),
			(a + b) / 2 - Y_UP * GARLAND_SAG * 0.7,
			Palette.cream,
			nil,
			vector.create(0, yaw, 0)
		)
		for k = 1, GARLAND_FLAGS do
			local t = k / (GARLAND_FLAGS + 1)
			local sag = GARLAND_SAG * 4 * t * (1 - t)
			local pos = a + d * t - Y_UP * (sag + 0.18)
			local p = Piece.make(
				list,
				"pennant",
				"wedge",
				vector.create(0.03, 0.36, 0.3),
				pos,
				Palette.MOSAIC[(idx - 1) % #Palette.MOSAIC + 1],
				nil,
				vector.create(math.pi, yaw + math.pi / 2, 0)
			)
			p.sway = "pennant"
			idx += 1
		end
	end
end

-- A line of paint on the paving from a to b.
local function paint(list: List, name: string, a: vector, b: vector)
	local d = b - a
	local l = vector.magnitude(d)
	Piece.make(
		list,
		name,
		"block",
		vector.create(l, PAINT_H, LINE_W),
		vector.create((a.x + b.x) / 2, PAINT_Y, (a.z + b.z) / 2),
		Palette.cream,
		"SmoothPlastic",
		yaw_rot(math.atan2(-d.z, d.x))
	)
end

-- Square football's pitch: each goal painted on its wall in the colors of
-- the team that keeps it (SOL saffron in the north, MAR turquoise in the
-- south), over a dark net; the goal box, the halfway line and the
-- kick-off spot on the paving.
local function pitch(list: List)
	local m, w = PITCH.middle_x, PITCH.mouth
	for _, goal in
		{
			{ z = PITCH.north, out = 1, color = Palette.saffron },
			{ z = PITCH.south, out = -1, color = Palette.turquoise },
		}
	do
		-- Proud of the wall's pilasters (0.04 m), so the middle one is under
		-- the net, not through it.
		local face = goal.z + goal.out * 0.05
		Piece.make(
			list,
			"goal_net",
			"block",
			vector.create(w * 2, CROSSBAR_Y - 0.25, 0.012),
			vector.create(m, 0.25 + (CROSSBAR_Y - 0.25) / 2, face),
			Palette.deep,
			"SmoothPlastic"
		)
		local post_h = CROSSBAR_Y - 0.07
		for _, side in { -1, 1 } do
			Piece.make(
				list,
				"goal_post",
				"block",
				vector.create(0.14, post_h, 0.016),
				vector.create(m + side * w, post_h / 2, face + goal.out * 0.02),
				goal.color,
				"SmoothPlastic"
			)
		end
		Piece.make(
			list,
			"goal_crossbar",
			"block",
			vector.create(w * 2 + 0.14, 0.14, 0.016),
			vector.create(m, CROSSBAR_Y, face + goal.out * 0.02),
			goal.color,
			"SmoothPlastic"
		)
		local line_z = goal.z + goal.out * PITCH.line
		paint(
			list,
			"goal_line",
			vector.create(m - w - LINE_W / 2, 0, line_z),
			vector.create(m + w + LINE_W / 2, 0, line_z)
		)
		for _, side in { -1, 1 } do
			paint(
				list,
				"goal_box",
				vector.create(m + side * w, 0, goal.z + goal.out * 0.05),
				vector.create(m + side * w, 0, line_z - goal.out * LINE_W / 2)
			)
		end
	end
	-- The square's wall faces are the same on every side.
	local west, east, gap = PITCH.north, PITCH.south, PITCH.fountain + 0.6
	paint(list, "halfway_line", vector.create(west, 0, 20), vector.create(m - gap, 0, 20))
	paint(list, "halfway_line", vector.create(m + gap, 0, 20), vector.create(east, 0, 20))
	local k = PITCH.kickoff
	Piece.make(
		list,
		"kickoff_spot",
		"cylinder",
		vector.create(PAINT_H, 0.5, 0.5),
		vector.create(k.x, PAINT_Y, k.z),
		Palette.cream,
		"SmoothPlastic",
		vector.create(0, 0, math.pi / 2)
	)
end

-- Every sim solid dressed, plus the paving's pattern and the garlands.
function Placa.build(solids: { SolidLike }): List
	local list: List = {}
	local lamps: { vector } = {}
	for _, s in solids do
		local shape = s.kind.shape
		if shape == "ground" then
			paving(list, s)
		elseif shape == "pole" then
			pole(list, s, lamps)
		else
			box_prop(list, s)
		end
	end
	garlands(list, lamps)
	pitch(list)
	return list
end

Placa.PITCH = PITCH

return Placa
