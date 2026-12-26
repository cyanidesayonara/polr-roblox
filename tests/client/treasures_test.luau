--!strict
-- Fetch frenzy's things (src/client/treasures.luau): the sizes the round
-- promises, true shapes, light enough for a full plaça, and a buried one
-- that shows what it is.
local FetchRound = require("../../src/sim/fetch_round")
local Piece = require("../../src/client/city/piece")
local T = require("../lib/t")
local Treasures = require("../../src/client/treasures")

local LOOKS: { Treasures.Look } = { "bone", "ball", "stick", "buried_bone", "buried_ball" }
local MAX_PARTS = 320 -- a round's 20 mounds and 3 sticks

T.test("each is light and truly shaped", function()
	local most = 0
	for _, look in LOOKS do
		local list = Treasures.build(look)
		if string.sub(look, 1, 6) == "buried" then
			most = math.max(most, #list)
		end
		for _, p in list do
			local s = p.size
			if p.shape == "cylinder" then
				T.ok(math.abs(s.y - s.z) < 1e-6, `{look}'s {p.name} is a round cylinder`)
			end
		end
	end
	local all = most * FetchRound.DIG_SPOTS + #Treasures.build("stick") * FetchRound.STICKS
	T.ok(all <= MAX_PARTS, `{all} parts`)
end)

T.test("the big stick is 1.5 m across and lies clear of the paving", function()
	local lo, hi, low = math.huge, -math.huge, math.huge
	for _, p in Treasures.build("stick") do
		local a, b = Piece.bounds(p)
		lo, hi, low = math.min(lo, a.x), math.max(hi, b.x), math.min(low, a.y)
	end
	T.ok(math.abs(hi - lo - 1.5) < 0.1, `{hi - lo} m`)
	T.ok(Treasures.REST.stick + low > 0.07, "over the paving at the bottom of its bob")
end)

T.test("what is buried sticks out of its mound", function()
	for _, look in { "buried_bone", "buried_ball" } :: { Treasures.Look } do
		local soil, peek = 0, 0
		for _, p in Treasures.build(look) do
			local _, hi = Piece.bounds(p)
			if p.name == "peek" then
				peek = math.max(peek, hi.y)
			else
				soil = math.max(soil, hi.y)
			end
		end
		T.ok(peek > soil + 0.12, `{look}: {peek} m over soil at {soil} m`)
	end
end)

return T
