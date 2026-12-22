--!strict
-- What players keep when Roblox's data stores hiccup (src/server/store.luau,
-- goal_store.luau, stats_store.luau), and how fast a dog can change.
local Fake = require("../lib/fake_roblox") :: any
local T = require("../lib/t")

local ID = 1001

local function goals(place: any): { string }
	local r = place.stores.Goals1[`user_{ID}`]
	return if r then r.done else {}
end

T.test("a store that fails twice still loads a returning player's goals and dog", function()
	local saved = { done = { "tio", "race" }, dog = "Pipa" }
	local place = Fake.place({})
	place.stores = { Goals1 = { [`user_{ID}`] = saved } }
	local GoalStore = Fake.load(
		place,
		"src/server/goal_store.luau",
		place.game.ServerScriptService:FindFirstChild("goal_store")
	)
	place.store_failures = 2
	GoalStore.join(place.player)
	T.eq(place.player:GetAttribute("Goals"), "tio,race")
	T.eq(place.player:GetAttribute("Dog"), "Pipa")
end)

T.test("a goal is written at the third try", function()
	local place = Fake.game()
	Fake.run(place, 0.5)
	place.store_failures = 2
	place.net.GoalDone:FireServer("tio")
	Fake.run(place, 0.5)
	T.eq(table.concat(goals(place), ","), "tio")
end)

T.test("a goal the store never took is written with the next one", function()
	local place = Fake.game()
	Fake.run(place, 0.5)
	place.store_failures = 3
	place.net.GoalDone:FireServer("tio")
	Fake.run(place, 0.5)
	T.eq(#goals(place), 0, "the store was down")
	place.net.GoalDone:FireServer("race")
	Fake.run(place, 0.5)
	T.eq(table.concat(goals(place), ","), "tio,race")
end)

T.test("or when they leave, or when the server closes", function()
	for _, last in { "leave", "close" } do
		local place = Fake.game()
		Fake.run(place, 0.5)
		place.store_failures = 3
		place.net.GoalDone:FireServer("tio")
		Fake.run(place, 0.5)
		if last == "leave" then
			place.services.Players.PlayerRemoving:Fire(place.player)
		else
			Fake.close(place)
		end
		T.eq(table.concat(goals(place), ","), "tio", last)
	end
end)

T.test("Studio without API access is not asked twice", function()
	local place = Fake.place({})
	local GoalStore = Fake.load(
		place,
		"src/server/goal_store.luau",
		place.game.ServerScriptService:FindFirstChild("goal_store")
	)
	place.store_failures = 9
	place.store_error = "403: StudioAccessToApisNotAllowed"
	GoalStore.join(place.player)
	T.eq(place.store_calls, 1)
	T.eq(place.player:GetAttribute("Goals"), "", "and the session starts empty")
end)

T.test("flicking through dogs changes yours once a second, to the last asked for", function()
	local place = Fake.game()
	Fake.run(place, 0.5)
	for _, goal in { "tio", "race", "tag" } do
		place.net.GoalDone:FireServer(goal)
	end
	local changes = 0
	place.player:GetAttributeChangedSignal("Dog"):Connect(function()
		changes += 1
	end)
	for i = 1, 180 do
		place.net.PickDog:FireServer(({ "Pipa", "Mochi", "Millie" })[i % 3 + 1])
		Fake.run(place, 1 / 60)
	end
	T.ok(changes >= 2 and changes <= 4, `{changes} in 3 s`)
	place.net.PickDog:FireServer("Mochi")
	Fake.run(place, 1.2)
	T.eq(place.player:GetAttribute("Dog"), "Mochi", "the last one comes")
end)

T.test("leaving at once keeps the dog just picked", function()
	local place = Fake.game()
	Fake.run(place, 0.5)
	for _, goal in { "tio", "race", "tag" } do
		place.net.GoalDone:FireServer(goal)
	end
	place.net.PickDog:FireServer("Pipa")
	place.net.PickDog:FireServer("Mochi")
	place.services.Players.PlayerRemoving:Fire(place.player)
	T.eq(place.stores.Goals1[`user_{ID}`].dog, "Mochi")
	T.eq(#goals(place), 3, "with the goals")
end)

return T
