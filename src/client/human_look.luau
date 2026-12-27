--!strict
-- What the humans look like. Yours is the series' default him: brown hair,
-- blue shirt, slate trousers, off-white sneakers. Everyone else's human is
-- somebody else, so you can find yours in a crowded square. Colors only,
-- and longer hair; the body is the same.
local HumanLook = {}

export type Look = {
	skin: string,
	hair: string,
	long: boolean?, -- hair to the shoulders
	shirt: string,
	trousers: string,
	shorts: boolean?, -- bare shins
}

HumanLook.YOURS = {
	skin = "#e9bf98",
	hair = "#6b4026",
	shirt = "#3d73c7",
	trousers = "#40455c",
} :: Look

-- One for each other seat in a full square. No shirt is near your blue or
-- the paving's sand.
HumanLook.OTHERS = {
	{ skin = "#8d5a3b", hair = "#2b1d18", long = true, shirt = "#b8433a", trousers = "#2f3a55" },
	{ skin = "#f0cfae", hair = "#c98f35", shirt = "#3f8250", trousers = "#5b4a3a" },
	{ skin = "#c98f62", hair = "#1f1a1c", long = true, shirt = "#7a4f9a", trousers = "#2c3142" },
	{ skin = "#e9bf98", hair = "#9a3f22", shirt = "#2e3440", trousers = "#7a5c3c" },
	{ skin = "#6f4630", hair = "#1c1512", shirt = "#d0722a", trousers = "#33415c", shorts = true },
	{ skin = "#f0cfae", hair = "#77777d", long = true, shirt = "#c2487c", trousers = "#40455c" },
	{ skin = "#c98f62", hair = "#4a2c1a", shirt = "#5c6b2e", trousers = "#2c3142", shorts = true },
} :: { Look }

-- seat: whose place among the others, from 1.
function HumanLook.of(yours: boolean, seat: number): Look
	if yours then
		return HumanLook.YOURS
	end
	return HumanLook.OTHERS[(seat - 1) % #HumanLook.OTHERS + 1]
end

return HumanLook
