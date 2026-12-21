--!strict
-- What the pairs wear while the plaça's Christmas lights are up (BACKLOG
-- item 49, the same days as item 44): Millie a red hat with a white
-- trim, its tip flopping back to a pompom between her ears, and your
-- human a red knitted beanie with a cream cuff and pompom, and a green
-- scarf with a red-tipped end hanging down his chest. Pure Luau, like the
-- city: each piece is placed from the figure's feet, -z forward, as
-- `src/client/pair_view.luau` places her body and his. Hats sit between
-- her folded ears and above his hair, so neither face is covered; the
-- scarf stays clear of the phone hand. Tested in
-- `tests/client/winter_wear_test.luau`.
local Palette = require("./city/palette")
local Piece = require("./city/piece")

local WinterWear = {}

export type Wear = { dog: { Piece.Piece }, human: { Piece.Piece } }

-- Millie's head, from pair_view: center (0, 0.52, -0.36), 0.26 a side;
-- her grizzled crown's top is 0.675 m up and her ears stand at x 0.1.
WinterWear.DOG_CROWN = 0.675
WinterWear.DOG_HEAD_Z = -0.37
-- Your human's hair cap tops out at 1.82 m; his head's center is 1.62 m.
WinterWear.HUMAN_HAIR_TOP = 1.82
WinterWear.HUMAN_HEAD_Y = 1.62

local TRIM = 0.035 -- m, the dog hat's white band
local HAT_FLOP = 0.7 -- rad, how far her hat's tip falls back
local HAT_LEAN = 0.18 -- rad, her hat's tilt to one side

local function add(
	list: { Piece.Piece },
	name: string,
	shape: Piece.Shape,
	size: vector,
	at: vector,
	color: string,
	rot: vector?,
	material: string?
)
	Piece.make(list, name, shape, size, at, color, material, rot)
end

function WinterWear.build(): Wear
	local dog: { Piece.Piece } = {}
	local z = WinterWear.DOG_HEAD_Z
	local y = WinterWear.DOG_CROWN
	-- Each tier sits back and over a little more, so the hat leans.
	local tiers = { -- { width, height, back, pitch }
		{ 0.125, 0.07, 0.005, HAT_FLOP * 0.25 },
		{ 0.09, 0.065, 0.03, HAT_FLOP * 0.6 },
		{ 0.06, 0.06, 0.07, HAT_FLOP },
	}
	add(
		dog,
		"hat_trim",
		"block",
		vector.create(0.17, TRIM, 0.17),
		vector.create(0, y + TRIM / 2, z),
		Palette.cream,
		vector.create(0, 0, HAT_LEAN),
		"Fabric"
	)
	local h = y + TRIM
	for i, t in tiers do
		local width, height, back, pitch = t[1], t[2], t[3], t[4]
		add(
			dog,
			`hat_{i}`,
			"block",
			vector.create(width, height, width),
			vector.create(-HAT_LEAN * (h - y), h + height / 2 - 0.01, z + back),
			Palette.holly,
			vector.create(pitch, 0, HAT_LEAN),
			"Fabric"
		)
		h += height - 0.02
	end
	add(
		dog,
		"hat_pompom",
		"ball",
		vector.create(0.065, 0.065, 0.065),
		vector.create(-HAT_LEAN * (h - y), h + 0.01, z + 0.115),
		Palette.cream,
		nil,
		"Fabric"
	)

	local human: { Piece.Piece } = {}
	local top = WinterWear.HUMAN_HAIR_TOP
	add(
		human,
		"beanie_cuff",
		"block",
		vector.create(0.355, 0.075, 0.355),
		vector.create(0, top - 0.06, 0.01),
		Palette.cream,
		nil,
		"Fabric"
	)
	-- A dome: Roblox's balls are always round, and its lower half is in
	-- his head.
	add(
		human,
		"beanie",
		"ball",
		vector.create(0.33, 0.33, 0.33),
		vector.create(0, top - 0.03, 0.01),
		Palette.holly,
		nil,
		"Fabric"
	)
	add(
		human,
		"beanie_pompom",
		"ball",
		vector.create(0.11, 0.11, 0.11),
		vector.create(0, top + 0.155, 0.01),
		Palette.cream,
		nil,
		"Fabric"
	)
	-- The scarf: a band round his neck over the shirt's top and one end
	-- down his chest on the left, away from the phone in his right hand.
	add(
		human,
		"scarf",
		"block",
		vector.create(0.36, 0.08, 0.32),
		vector.create(0, 1.47, 0),
		Palette.pine,
		nil,
		"Fabric"
	)
	add(
		human,
		"scarf_end",
		"block",
		vector.create(0.1, 0.3, 0.04),
		vector.create(-0.1, 1.3, -0.16),
		Palette.pine,
		vector.create(0, 0, -0.08),
		"Fabric"
	)
	add(
		human,
		"scarf_stripe",
		"block",
		vector.create(0.105, 0.05, 0.045),
		vector.create(-0.112, 1.16, -0.16),
		Palette.holly,
		vector.create(0, 0, -0.08),
		"Fabric"
	)
	return { dog = dog, human = human }
end

return WinterWear
