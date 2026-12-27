--!strict
-- The fountain in the middle of the plaça as pieces: a basin with a mosaic
-- coping, and a spout. Its water moves (src/client/ambient.luau): the jet,
-- the drops it throws and the rings they make.
local Palette = require("./palette")
local Piece = require("./piece")

local Fountain = {}

local DROPS = 14
local RIPPLES = 3 -- rings spreading at once

-- c, h: the middle and half extents of the sim's solid.
function Fountain.build(list: { Piece.Piece }, c: vector, h: vector)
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
	for k = 1, RIPPLES do
		local ring = Piece.make(
			list,
			"fountain_ripple",
			"cylinder",
			vector.create(0.004, 0.5, 0.5),
			vector.create(c.x, top - 0.1 + 0.004 * k, c.z),
			Palette.cream,
			nil,
			vector.create(0, 0, math.pi / 2)
		)
		ring.alpha = 0.7
		ring.sway = "ripple"
	end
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
		vector.create(0.16, 0.5, 0.16),
		vector.create(c.x, top + 0.85, c.z),
		Palette.water,
		"Glass"
	)
	jet.alpha = 0.35
	jet.sway = "jet"
	-- Drops thrown up from it, that fall in the basin (Ambient moves them).
	for _ = 1, DROPS do
		local drop = Piece.make(
			list,
			"fountain_spout_drop",
			"ball",
			vector.create(0.07, 0.08, 0.07),
			vector.create(c.x, top + 0.6, c.z),
			Palette.foam
		)
		drop.sway = "drop"
	end
end

return Fountain
