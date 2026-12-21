--!strict
-- What the pairs wear for Christmas (src/client/winter_wear.luau) stays
-- on their heads and necks, off their faces and out of the phone hand.
local Palette = require("../../src/client/city/palette")
local WinterWear = require("../../src/client/winter_wear")
local T = require("../lib/t")

-- Millie's eyes reach 0.595 m; her ears stand from x 0.065 to 0.135.
local DOG_EYE_TOP = 0.595
-- The dog's bubble hangs 1 m over her head's center (0.52 m).
local DOG_BUBBLE = 1.52
-- His phone: (0.18, 1.4, -0.28), 0.1 by 0.16; his face looks down at it
-- from the head's front, below its center.
local PHONE = vector.create(0.18, 1.4, -0.28)
local PIECES_MAX = 12 -- parts a pair gains; eight pairs share the budget
local MATERIALS = { Fabric = true, SmoothPlastic = true }

-- A piece's lowest and highest points, ignoring its small tilt.
local function span(p: any): (number, number)
	local r = math.max(p.size.x, p.size.y, p.size.z) / 2
	local tilted = p.rot ~= nil and (math.abs(p.rot.x) + math.abs(p.rot.z)) > 0
	local half = if tilted then r else p.size.y / 2
	return p.at.y - half, p.at.y + half
end

T.test("every piece is in the palette and a real material", function()
	local wear = WinterWear.build()
	for _, list in { wear.dog, wear.human } do
		for _, p in list do
			T.ok(Palette.has(p.color), `{p.name} uses {p.color}, not in the palette`)
			T.ok(MATERIALS[p.material or "SmoothPlastic"] == true, `{p.name}'s material`)
		end
	end
	T.ok(#wear.dog + #wear.human <= PIECES_MAX, `{#wear.dog + #wear.human} pieces`)
end)

T.test("Millie's hat sits on her crown, clear of her eyes and her bubble", function()
	local wear = WinterWear.build()
	T.ok(#wear.dog > 0, "she wears something")
	local highest = 0
	for _, p in wear.dog do
		local low, high = span(p)
		T.ok(low > DOG_EYE_TOP, `{p.name} reaches down to {low}, over her eyes`)
		T.ok(high < DOG_BUBBLE - 0.3, `{p.name} reaches up into her bubble`)
		T.ok(math.abs(p.at.z - WinterWear.DOG_HEAD_Z) < 0.15, `{p.name} is off her head`)
		highest = math.max(highest, high)
		if p.name ~= "hat_trim" then
			T.ok(math.abs(p.at.x) + p.size.x / 2 < 0.1, `{p.name} is wider than between her ears`)
		end
	end
	T.ok(highest > WinterWear.DOG_CROWN + 0.15, "her hat stands up enough to read from above")
end)

T.test("your human's beanie and scarf leave his face and phone hand free", function()
	local wear = WinterWear.build()
	local names = {}
	for _, p in wear.human do
		names[p.name] = true
		local low = span(p)
		if string.find(p.name, "beanie") then
			T.ok(low > WinterWear.HUMAN_HEAD_Y, `{p.name} comes down over his face`)
		else
			-- The scarf stays below his chin and on the left of his chest.
			local _, high = span(p)
			T.ok(high < WinterWear.HUMAN_HEAD_Y - 0.1, `{p.name} reaches his face`)
			local near = math.abs(p.at.x - PHONE.x) < p.size.x / 2 + 0.06
				and math.abs(p.at.z - PHONE.z) < p.size.z / 2 + 0.03
				and math.abs(p.at.y - PHONE.y) < p.size.y / 2 + 0.09
			T.ok(not near, `{p.name} is in his phone hand`)
		end
	end
	T.ok(names.beanie and names.scarf, "a beanie and a scarf")
end)

T.test("the same clothes every build", function()
	local a, b = WinterWear.build(), WinterWear.build()
	for i, p in a.dog do
		T.eq(p.at, b.dog[i].at)
	end
	T.eq(#a.human, #b.human)
end)

return T
