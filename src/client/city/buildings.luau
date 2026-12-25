--!strict
-- Eixample buildings round the plaça, as pieces: a shop or a doorway on
-- every ground floor (striped awnings, painted signs, fruit crates), green
-- persianes (shutters) and iron balconies above, laundry on some, a cornice
-- and a terrat (roof terrace) on top. Facades that face the plaça get every
-- detail; the rest get windows only, for the title flyover. Parody shops
-- only, signs in Catalan (docs/BACKLOG.md item 39 has the glosses).
local Palette = require("./palette")
local Piece = require("./piece")
local Rng = require("./rng")

local Buildings = {}

type List = { Piece.Piece }

local GROUND_FLOOR = 4.4 -- m
local FLOOR = 3.1
local BAY = 2.6 -- m of facade per window
local DEPTH = 12 -- a building's depth behind its facade
local WIN_W, WIN_H = 1.1, 2.2
local SHUTTER_W = 1.75
local BALCONY_OUT = 0.7
local AWNING_OUT = 1.3
local LAUNDRY_CHANCE = 0.22
local SHOP_CHANCE = 0.8

-- Ground floor shops: the sign, its awning colors and what stands outside.
local SHOPS = {
	{ sign = "FORN", stripe = Palette.saffron, goods = nil },
	{ sign = "FRUITES", stripe = Palette.leaf, goods = "fruit" },
	{ sign = "GELATS", stripe = Palette.magenta, goods = nil },
	{ sign = "LLIBRES", stripe = Palette.turquoise, goods = nil },
	{ sign = "FERRETERIA", stripe = Palette.navy, goods = nil },
	{ sign = "PERRUQUERIA CANINA", stripe = Palette.turquoise, goods = nil },
	{ sign = "FLORS", stripe = Palette.coral, goods = "flowers" },
	{ sign = "ORXATA", stripe = Palette.saffron, goods = nil },
	{ sign = "PAPERERIA", stripe = Palette.leaf, goods = nil },
	{ sign = "BICICLETES", stripe = Palette.coral, goods = nil },
}

export type Facade = {
	center: vector, -- on the facade line, at ground level
	normal: vector, -- outward, on the ground plane
	length: number,
	detail: boolean,
	-- Plain facades far from the plaça get floor bands but no windows, to
	-- keep the part count a phone can carry.
	windows: boolean?,
	floors: number?, -- upper floors; picked when nil
	height_bias: number?, -- small vertical step so intersecting block corners never share a roof plane
}

-- A frame on a facade: local x runs along it, y up, local -z out of it
-- (a part's front face, where signs are painted).
type Frame = {
	origin: vector,
	rot: vector,
}

local function frame_of(f: Facade): Frame
	local tx, tz = -f.normal.z, f.normal.x
	return { origin = f.center, rot = vector.create(0, math.atan2(-tz, tx), 0) }
end

-- A block in a facade's frame: (x, y0, z) is the center of its foot, z out
-- of the facade negative.
local function fblock(
	list: List,
	fr: Frame,
	name: string,
	x: number,
	y0: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
	mat: string?
): Piece.Piece
	local at = fr.origin + Piece.turn(fr.rot, vector.create(x, y0 + sy / 2, z))
	return Piece.make(list, name, "block", vector.create(sx, sy, sz), at, color, mat, fr.rot)
end

local function fwedge(
	list: List,
	fr: Frame,
	name: string,
	x: number,
	y0: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string
): Piece.Piece
	local at = fr.origin + Piece.turn(fr.rot, vector.create(x, y0 + sy / 2, z))
	return Piece.make(list, name, "wedge", vector.create(sx, sy, sz), at, color, "Fabric", fr.rot)
end

local function awning(list: List, fr: Frame, x: number, w: number, stripe: string)
	local stripes = math.max(3, math.floor(w / 0.45))
	local sw = w / stripes
	for i = 1, stripes do
		local color = if i % 2 == 1 then stripe else Palette.linen
		local sx = x - w / 2 + (i - 0.5) * sw
		local p = fwedge(
			list,
			fr,
			"awning",
			sx,
			3.05,
			-AWNING_OUT / 2 - 0.01,
			sw,
			0.6,
			AWNING_OUT - 0.02,
			color
		)
		p.sway = "awning"
	end
	-- The valance along its front edge, stopping cleanly under the awning.
	fblock(list, fr, "valance", x, 2.85, -AWNING_OUT + 0.02, w, 0.2, 0.04, stripe, "Fabric")
end

local function goods(list: List, fr: Frame, rng: Rng.Rng, x: number, w: number, kind: string)
	-- Crates on a stand under the awning, against the wall.
	local n = math.max(2, math.floor(w / 0.8))
	local colors = if kind == "fruit"
		then { Palette.saffron, Palette.coral, Palette.leaf, Palette.saffron }
		else { Palette.magenta, Palette.cream, Palette.coral, Palette.saffron }
	fblock(list, fr, "stand", x, 0, -0.45, w - 0.3, 0.55, 0.7, Palette.wood_dark, "Wood")
	for i = 1, n do
		local cx = x - (w - 0.5) / 2 + (i - 0.5) * (w - 0.5) / n
		fblock(
			list,
			fr,
			"crate",
			cx,
			0.55,
			-0.45,
			(w - 0.5) / n - 0.08,
			0.16,
			0.6,
			Palette.wood,
			"Wood"
		)
		fblock(
			list,
			fr,
			"produce",
			cx,
			0.71,
			-0.45,
			(w - 0.5) / n - 0.16,
			0.1,
			0.5,
			Rng.pick(rng, colors),
			"Grass"
		)
	end
end

local function shopfront(list: List, fr: Frame, rng: Rng.Rng, x: number, w: number, shop: any)
	fblock(list, fr, "shop_frame", x, 0.4, -0.04, w - 0.2, 3.0, 0.08, Palette.wood_dark, "Wood")
	local glass =
		fblock(list, fr, "shop_glass", x, 0.55, -0.09, w - 0.6, 2.4, 0.04, Palette.glass, "Glass")
	glass.alpha = 0.05
	awning(list, fr, x, w - 0.1, shop.stripe)
	local board = fblock(
		list,
		fr,
		"sign",
		x,
		3.75,
		-0.08,
		math.min(w - 0.3, 0.5 + #shop.sign * 0.24),
		0.5,
		0.06,
		Palette.navy
	)
	board.sign = { text = shop.sign, color = Palette.cream }
	if shop.goods then
		goods(list, fr, rng, x, w, shop.goods)
	end
end

local function doorway(list: List, fr: Frame, x: number)
	fblock(list, fr, "portal_arch", x, 0, -0.03, 1.9, 3.5, 0.06, Palette.cornice, "Limestone")
	fblock(list, fr, "portal_door", x, 0, -0.07, 1.5, 2.9, 0.06, Palette.wood, "Wood")
	local fan =
		fblock(list, fr, "portal_fanlight", x, 2.95, -0.07, 1.3, 0.4, 0.05, Palette.glass, "Glass")
	fan.alpha = 0.05
	fblock(list, fr, "portal_step", x, 0, -0.25, 2.0, 0.12, 0.4, Palette.plinth, "Granite")
end

local function closed_shop(list: List, fr: Frame, x: number, w: number)
	fblock(list, fr, "shop_frame", x, 0.4, -0.04, w - 0.2, 3.0, 0.08, Palette.wood_dark, "Wood")
	fblock(list, fr, "roller", x, 0.45, -0.08, w - 0.6, 2.8, 0.05, Palette.roller, "CorrodedMetal")
end

-- Laundry on a line across a balcony.
local function laundry(list: List, fr: Frame, rng: Rng.Rng, x: number, y: number, z: number)
	fblock(list, fr, "laundry_line", x, y + 0.85, z, 1.5, 0.02, 0.02, Palette.iron)
	local colors =
		{ Palette.linen, Palette.sky_cloth, Palette.coral, Palette.saffron, Palette.cream }
	for i = 1, 3 do
		local p = fblock(
			list,
			fr,
			"laundry",
			x - 0.75 + i * 0.38,
			y + 0.35,
			z,
			0.3,
			Rng.range(rng, 0.35, 0.5),
			0.02,
			Rng.pick(rng, colors),
			"Fabric"
		)
		p.sway = "laundry"
	end
end

local function window_bay(
	list: List,
	fr: Frame,
	rng: Rng.Rng,
	x: number,
	y: number,
	balcony: boolean,
	shutter: string
)
	fblock(list, fr, "shutters", x, y + 0.45, -0.02, SHUTTER_W, WIN_H + 0.1, 0.04, shutter, "Wood")
	fblock(list, fr, "window", x, y + 0.5, -0.05, WIN_W, WIN_H, 0.04, Palette.glass, "Glass")
	fblock(
		list,
		fr,
		"lintel",
		x,
		y + 0.5 + WIN_H,
		-0.06,
		WIN_W + 0.3,
		0.14,
		0.12,
		Palette.cornice,
		"Limestone"
	)
	if balcony then
		fblock(
			list,
			fr,
			"balcony",
			x,
			y + 0.42,
			-BALCONY_OUT / 2,
			1.7,
			0.12,
			BALCONY_OUT,
			Palette.cornice,
			"Limestone"
		)
		fblock(
			list,
			fr,
			"rail",
			x,
			y + 1.4,
			-BALCONY_OUT + 0.03,
			1.7,
			0.05,
			0.05,
			Palette.iron,
			"Metal"
		)
		for _, side in { -1, 1 } do
			fblock(
				list,
				fr,
				"rail_post",
				x + side * 0.83,
				y + 0.54,
				-BALCONY_OUT + 0.03,
				0.04,
				0.86,
				0.04,
				Palette.iron,
				"Metal"
			)
		end
		if Rng.chance(rng, LAUNDRY_CHANCE) then
			laundry(list, fr, rng, x, y + 0.54, -BALCONY_OUT + 0.12)
		end
	end
end

local function roof(list: List, fr: Frame, rng: Rng.Rng, length: number, h: number, color: string)
	fblock(
		list,
		fr,
		"cornice",
		0,
		h - 0.32,
		-0.225,
		length - 0.02,
		0.36,
		0.45,
		Palette.cornice,
		"Limestone"
	)
	fblock(list, fr, "parapet", 0, h, 0.15, length - 0.02, 0.8, 0.3, color, "Plaster")
	fblock(
		list,
		fr,
		"terrat",
		0,
		h,
		(0.3 + DEPTH - 0.2) / 2,
		length - 0.2,
		0.08,
		DEPTH - 0.5,
		Palette.terracotta,
		"Brick"
	)
	-- A stair hut, a water tank and laundry on the roof.
	local hx = Rng.range(rng, -length / 4, length / 4)
	fblock(list, fr, "stair_hut", hx, h + 0.08, DEPTH * 0.6, 2.4, 2.3, 2.6, color, "Plaster")
	local tx = Rng.range(rng, -length / 3, length / 3)
	local tank = fr.origin + Piece.turn(fr.rot, vector.create(tx, h + 0.68, DEPTH * 0.3))
	Piece.make(
		list,
		"water_tank",
		"cylinder",
		vector.create(1.6, 1.0, 1.0),
		tank,
		Palette.cornice,
		"Concrete",
		fr.rot + vector.create(0, math.pi / 2, 0)
	)
	fblock(
		list,
		fr,
		"chimney",
		-tx * 0.7,
		h + 0.08,
		DEPTH * 0.8,
		0.5,
		1.4,
		0.5,
		Palette.brick,
		"Brick"
	)
	if Rng.chance(rng, 0.6) then
		local lx = Rng.range(rng, -length / 4, length / 4)
		fblock(list, fr, "roof_line", lx, h + 1.5, DEPTH * 0.45, 3, 0.03, 0.03, Palette.iron)
		for i = 1, 4 do
			local p = fblock(
				list,
				fr,
				"laundry",
				lx - 1.5 + i * 0.6,
				h + 0.95,
				DEPTH * 0.45,
				0.45,
				0.55,
				0.03,
				Rng.pick(rng, { Palette.linen, Palette.sky_cloth, Palette.coral, Palette.cream }),
				"Fabric"
			)
			p.sway = "laundry"
		end
	end
end

-- One building: a body, its facade and its roof. Returns its height.
local function building(list: List, f: Facade, rng: Rng.Rng): number
	local fr = frame_of(f)
	local floors = f.floors or Rng.int(rng, 4, 5)
	local h = GROUND_FLOOR + floors * FLOOR + 0.3 + (f.height_bias or 0)
	local color = Rng.pick(rng, Palette.FACADES)
	local shutter = if Rng.chance(rng, 0.7) then Palette.shutter else Palette.shutter_blue
	fblock(list, fr, "body", 0, 0, DEPTH / 2, f.length, h, DEPTH, color, "Plaster")
	local bays = math.max(1, math.floor(f.length / BAY))
	local bay_w = f.length / bays
	if f.detail then
		fblock(
			list,
			fr,
			"plinth",
			0,
			0,
			-0.035,
			f.length - 0.02,
			0.5,
			0.07,
			Palette.plinth,
			"Granite"
		)
		-- Ground floor: a doorway in one bay, shops in the rest.
		local door = Rng.int(rng, 1, bays)
		for i = 1, bays do
			local x = -f.length / 2 + (i - 0.5) * bay_w
			if i == door then
				doorway(list, fr, x)
			elseif Rng.chance(rng, SHOP_CHANCE) then
				shopfront(list, fr, rng, x, bay_w, Rng.pick(rng, SHOPS))
			else
				closed_shop(list, fr, x, bay_w)
			end
		end
	end
	if not f.detail and f.windows then
		for i = 1, bays do
			local x = -f.length / 2 + (i - 0.5) * bay_w
			fblock(
				list,
				fr,
				"shop_glass",
				x,
				0.4,
				-0.03,
				bay_w - 0.7,
				2.8,
				0.06,
				Palette.glass,
				"Glass"
			)
		end
	end
	for k = 1, floors do
		local y = GROUND_FLOOR + (k - 1) * FLOOR
		fblock(
			list,
			fr,
			"floor_band",
			0,
			y - 0.08,
			-0.06,
			f.length - 0.02,
			0.16,
			0.12,
			Palette.cornice,
			"Limestone"
		)
		-- The principal floor gets one long balcony.
		if f.detail and k == 1 then
			fblock(
				list,
				fr,
				"balcony_long",
				0,
				y + 0.42,
				-BALCONY_OUT / 2,
				f.length - 0.4,
				0.14,
				BALCONY_OUT,
				Palette.cornice,
				"Limestone"
			)
			fblock(
				list,
				fr,
				"rail_long",
				0,
				y + 1.4,
				-BALCONY_OUT + 0.03,
				f.length - 0.4,
				0.06,
				0.06,
				Palette.iron_green,
				"Metal"
			)
		end
		for i = 1, bays do
			local x = -f.length / 2 + (i - 0.5) * bay_w
			if f.detail then
				window_bay(list, fr, rng, x, y, k > 1 and k < floors, shutter)
			elseif f.windows then
				fblock(
					list,
					fr,
					"window",
					x,
					y + 0.5,
					-0.03,
					WIN_W,
					WIN_H,
					0.06,
					Palette.glass,
					"Glass"
				)
			end
		end
	end
	if f.detail then
		roof(list, fr, rng, f.length, h, color)
	else
		fblock(
			list,
			fr,
			"cornice",
			0,
			h - 0.28,
			-0.15,
			f.length - 0.02,
			0.32,
			0.3,
			Palette.cornice,
			"Limestone"
		)
	end
	return h
end

-- A run of buildings along one facade line, split into widths of 7 to 12 m.
function Buildings.run(list: List, f: Facade, rng: Rng.Rng)
	local n = math.max(1, math.floor(f.length / Rng.range(rng, 7.5, 11)))
	local tx, tz = -f.normal.z, f.normal.x
	local t = vector.create(tx, 0, tz)
	local each = f.length / n
	for i = 1, n do
		local offset = -f.length / 2 + (i - 0.5) * each
		building(list, {
			center = f.center + t * offset,
			normal = f.normal,
			length = each,
			detail = f.detail,
			windows = f.windows,
			floors = f.floors,
			height_bias = f.height_bias,
		}, rng)
	end
end

-- A single building on a cut corner (xamfrà).
function Buildings.corner(list: List, f: Facade, rng: Rng.Rng)
	building(list, f, rng)
end

-- Plain massing for blocks far from the plaça, seen only from the flyover:
-- a box with a cornice and a roof.
function Buildings.mass(
	list: List,
	cx: number,
	cz: number,
	sx: number,
	sz: number,
	h: number,
	color: string
)
	Piece.box(list, "mass", cx, 0, cz, sx, h, sz, color, "Plaster")
	Piece.box(list, "mass_roof", cx, h, cz, sx - 0.6, 0.1, sz - 0.6, Palette.terracotta, "Brick")
end

Buildings.DEPTH = DEPTH
Buildings.GROUND_FLOOR = GROUND_FLOOR

return Buildings
