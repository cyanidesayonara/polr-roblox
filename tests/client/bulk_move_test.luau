--!strict
-- What a frame asks of a phone: each pair and Tofu move all their parts in
-- one engine call, and small parts cast no shadow of their own.
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

-- Runs step with BulkMoveTo only counting: the calls, the parts it was
-- given, and the names of parts something else moved.
local function watch(place: any, step: () -> ()): (number, number, { string })
	local before = {}
	for _, d in place.workspace:GetDescendants() do
		if d:IsA("BasePart") then
			before[d] = d.CFrame
		end
	end
	local calls, given = 0, 0
	rawset(place.workspace, "BulkMoveTo", function(_ws: any, parts: any, frames: any)
		calls += 1
		given += #parts
		T.eq(#parts, #frames, "a place for every part")
	end)
	step()
	rawset(place.workspace, "BulkMoveTo", nil)
	local others = {}
	for part, was in before do
		if part.CFrame ~= was then
			table.insert(others, part.Name)
		end
	end
	return calls, given, others
end

for _, dog in Goals.DOGS do
	T.test(`{dog.name} and her human move in one call`, function()
		local place = Fake.place({})
		local PairView = Fake.load(place, "src/client/pair_view.luau")
		local v3 = place.vector3
		local view = PairView.new(place.workspace, nil, nil, nil, dog.name)
		local calls, given, others = watch(place, function()
			PairView.update(view, {
				dog_at = v3(5, 0, 5),
				dog_facing = v3(1, 0, 0),
				planted = false,
				human_at = v3(3, 0, 5),
				human_facing = v3(1, 0, 0),
				hand = v3(3, 1, 5),
				tug_state = 0,
				flung = false,
			}, 1 / 60)
		end)
		local parts, shadows = 0, 0
		for _, d in view.folder:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				shadows += if d.CastShadow then 1 else 0
			end
		end
		T.eq(calls, 1, "one call")
		T.eq(#others, 0, `nothing on its own ({table.concat(others, ", ")})`)
		T.eq(given, parts, "every part of them")
		T.ok(shadows <= 40, `few enough shadows ({shadows} of {parts})`)
	end)
end

T.test("Tofu moves in one call", function()
	local place = Fake.place({})
	local TofuView = Fake.load(place, "src/client/tofu_view.luau")
	local cat = TofuView.new(place.workspace)
	local calls, given, others = watch(place, function()
		TofuView.update(cat, 1 / 60, {})
	end)
	T.eq(calls, 1)
	T.ok(given > 10, `all of her ({given})`)
	T.eq(#others, 0, table.concat(others, ", "))
end)

return T
