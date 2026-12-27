--!strict
-- Every color the dressed world may use (docs/SERIES.md): the world is warm
-- stone, terracotta, cream and faded green with navy shadows; the
-- Trencadis accents are rare and mean something (awnings, mosaic, garlands).
-- tests/client/city_test.luau holds every piece to this list.
local Palette = {
	-- Series accents.
	navy = "#14203d",
	deep = "#0b1430",
	raised = "#1d2c52",
	cream = "#f4f1ea",
	saffron = "#ffb020",
	turquoise = "#1fc9b7",
	magenta = "#e5487a",
	leaf = "#8bcb3c",
	coral = "#ff6b5a",
	-- Stone and paving.
	panot = "#c2b394",
	panot_dark = "#b0a07e",
	panot_flower = "#b9a987", -- barely there: the square stays calm
	grout = "#a08f6e",
	kerb = "#a99f90",
	sidewalk = "#cfc3ab",
	asphalt = "#4a4a52",
	asphalt_patch = "#55555e",
	paint = "#efe9da",
	iron = "#2e3438", -- cast iron: bollards, grates, railings
	iron_green = "#2f4a40", -- modernista ironwork and lampposts
	-- Facades, warm and faded.
	ochre = "#d9a866",
	sand = "#e3c89c",
	plaster = "#eadbc0",
	rose = "#e2b6a0",
	terracotta = "#c96a4b",
	brick = "#b5654a",
	stucco = "#cfb08a",
	cornice = "#efe4cf",
	plinth = "#8f7f6b",
	-- Persianes (shutters) and woodwork.
	shutter = "#5e8a6a",
	shutter_blue = "#5a7a96",
	wood = "#a66e3f",
	wood_dark = "#6e4a2c",
	glass = "#5b6f8c",
	roller = "#8a8f8c", -- a shop's roll-down shutter
	-- Green things.
	leaf_dark = "#69a62d",
	foliage = "#7fae4a",
	foliage_dark = "#5c8a3a",
	trunk = "#6b4f3a",
	hill = "#6f8f55",
	water = "#1fc9b7",
	foam = "#dffaf5",
	sea = "#3f8fb0",
	-- Laundry and awnings stay soft.
	linen = "#f2ede0",
	sky_cloth = "#9cc7e0",
	-- Christmas (festive.luau), from December to Reis.
	pine = "#2f6b3f",
	pine_dark = "#24533a",
	holly = "#c8202f",
	gold = "#e0b23a",
	bulb = "#ffe7a3",
	-- Sim kind colors the dressing keeps.
	hydrant = "#b8352c",
	bin = "#4f6b3e",
}

local SET: { [string]: boolean } = {}
for _, hex in Palette :: any do
	SET[hex] = true
end

function Palette.has(hex: string): boolean
	return SET[hex] == true
end

-- The mosaic's chips in order, for trencadis on benches, the fountain and
-- the garlands.
Palette.MOSAIC = {
	Palette.saffron,
	Palette.turquoise,
	Palette.magenta,
	Palette.leaf,
	Palette.cream,
}

Palette.FACADES = {
	Palette.ochre,
	Palette.sand,
	Palette.plaster,
	Palette.rose,
	Palette.stucco,
	Palette.terracotta,
}

return Palette
