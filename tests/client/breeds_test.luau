--!strict
-- The dogs' shapes (src/client/breeds.luau): each stands on the ground, is
-- light enough for a full plaça, keeps the family's eyes, collar and tag,
-- looks like no other, and wears the winter hat on her crown.
local Breeds = require("../../src/client/breeds")
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local Millie = require("../../src/client/millie")
local T = require("../lib/t")

local MAX_PARTS = 60 -- as Millie's
local TINT = "#123456"

local function count(m: Millie.Millie): number
	return #m.body + #m.head + #m.ears[1].pieces + #m.ears[2].pieces + #m.tail + 2 * #m.hips
end

for _, dog in Goals.DOGS do
	T.test(`{dog.name} is light, whole and on the ground`, function()
		local m = Breeds.build(dog.name, TINT)
		T.ok(count(m) <= MAX_PARTS, `{count(m)} parts`)
		T.eq(#m.hips, 4, "four legs")
		for _, hip in m.hips do
			local toe = hip.y + m.toe.at.y - m.toe.size.y / 2
			local top = hip.y + m.leg.at.y + m.leg.size.y / 2
			T.ok(math.abs(toe) < 0.01, `toe at {toe}`)
			local belly = m.body[1].at.y - m.body[1].size.y / 2
			T.ok(top > belly, "her legs meet her body")
		end
		local names: { [string]: string } = {}
		for _, list in { m.body, m.head } do
			for _, p in list do
				names[p.name] = p.color
			end
		end
		T.eq(names.dog_iris, Millie.AMBER, "amber eyes")
		T.eq(names.dog_collar, TINT, "the pair's collar")
		T.eq(names.dog_tag, Millie.TAG, "a yellow tag")
		T.ok(names.dog_body ~= nil and names.dog_nose ~= nil, "a body and a nose")
		T.ok(m.head[1].name == "dog_head", "her head comes first: the bubble hangs on it")
		local top = -math.huge
		for _, p in m.head do
			if p.name ~= "dog_brow" and p.name ~= "dog_eye" then
				top = math.max(top, p.at.y + p.size.y / 2)
			end
		end
		T.ok(math.abs(top - m.crown) < 0.03, `crown at {m.crown}, head ends at {top}`)
	end)
end

T.test("no two dogs share a coat, and an unknown name is Millie", function()
	local seen: { [string]: string } = {}
	for _, dog in Goals.DOGS do
		local m = Breeds.build(dog.name, nil)
		local look = `{m.body[1].color} {m.body[1].size} {m.head[1].size}`
		T.eq(seen[look], nil, `{dog.name} looks like {seen[look]}`)
		seen[look] = dog.name
		T.ok(dog.name == "Millie" or m.body[1].color ~= Millie.FUR, `{dog.name} is Millie`)
	end
	T.eq(Breeds.build("Rex", nil).body[1].color, Millie.FUR, "Rex is Millie")
end)

T.test("the winter hat sits on every dog's crown", function()
	for _, dog in Goals.DOGS do
		local place = Fake.place({})
		local PairView = Fake.load(place, "src/client/pair_view.luau")
		local wear = Fake.load(place, "src/client/winter_wear.luau").build()
		local v3 = place.vector3
		local view = PairView.new(place.workspace, nil, nil, wear, dog.name)
		local pose = {
			dog_at = v3(0, 0, 0),
			dog_facing = v3(0, 0, -1),
			planted = false,
			human_at = v3(3, 0, 0),
			human_facing = v3(1, 0, 0),
			hand = v3(3, 1, 0),
			tug_state = 0,
			flung = false,
		}
		PairView.update(view, pose, 1 / 60)
		local trim = view.folder:FindFirstChild("hat_trim")
		local crown = Breeds.build(dog.name, nil).crown
		local gap = trim.CFrame.Position.Y - trim.Size.Y / 2 - crown
		T.ok(math.abs(gap) < 0.03, `{dog.name}: hat {gap} m off her head`)
	end
end)

T.test("a player starts as the only Millie, among the bots' own dogs", function()
	local place = Fake.game({ net_attributes = { Round = "Fetch" } })
	Fake.run(place, 3)
	local coats: { [string]: number } = {}
	for _, pair in place.workspace:GetChildren() do
		if pair.Name == "Pair" then
			local coat = "#" .. pair:FindFirstChild("dog_body").Color:ToHex()
			coats[coat] = (coats[coat] or 0) + 1
		end
	end
	for _, name in { "Millie", "Corgi", "Pipa", "Bichon" } do
		T.eq(coats[Breeds.build(name, nil).body[1].color], 1, `one {name}`)
	end
end)

T.test("each dog's leash is drawn to her own collar, and its human end is left alone", function()
	for _, name in { "Pipa", "Tito" } do
		local place = Fake.game({ net_attributes = { Round = "Fetch", EveryDog = true } })
		place.net.PickDog:FireServer(name)
		Fake.key(place, "D", true)
		Fake.run(place, 4)
		local collar, best = nil, math.huge
		local clip = nil
		for _, a in place.workspace.Terrain:GetChildren() do
			if a.Name ~= "leash_1" then
				continue
			end
			for _, pair in place.workspace:GetChildren() do
				local band = pair.Name == "Pair" and pair:FindFirstChild("dog_collar")
				local breed = band and pair:FindFirstChild("dog_stripe")
				if band and (name == "Tito" or breed) then
					local d = (band.CFrame.Position - a.Position).Magnitude
					if d < best then
						collar, best, clip = band, d, a
					end
				end
			end
		end
		T.ok(collar ~= nil and clip ~= nil, `{name} is on a leash`)
		T.ok(best < collar.Size.Z, `{name}: clipped {best} m from her collar's middle`)
	end
end)

return T
