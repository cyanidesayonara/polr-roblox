--!strict
-- Every dog and her human, in winter clothes, stay within the parts the
-- performance soak allows a pair (tools/studio/perf_soak.luau).
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local Perf = require("../../tools/studio/perf_soak")
local T = require("../lib/t")

T.test("every pair in winter clothes is within the soak's cap on parts", function()
	for _, dog in Goals.DOGS do
		local place = Fake.place({})
		local PairView = Fake.load(place, "src/client/pair_view.luau")
		local WinterWear = Fake.load(place, "src/client/winter_wear.luau")
		PairView.new(place.workspace, nil, nil, WinterWear.build(), dog.name)
		local parts = 0
		for _, d in place.workspace:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			end
		end
		T.ok(parts > 50, `{dog.name}'s pair was built ({parts} parts)`)
		local cap = Perf.BUDGET.parts_per_pair
		T.ok(parts <= cap, `{dog.name}'s pair has {parts} parts, over {cap}`)
	end
end)

return T
