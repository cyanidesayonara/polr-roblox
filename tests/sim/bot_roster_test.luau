--!strict
-- Bot pairs top a round up to four and give their place up to people.
local BotRoster = require("../../src/sim/bot_roster")
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

T.test("a round is topped up to four pairs, never past the room", function()
	T.eq(BotRoster.wanted(0, 8), 0, "an empty server wants no bots")
	T.eq(BotRoster.wanted(0, 8, true), 4, "unless bots may play alone")
	T.eq(BotRoster.wanted(1, 8), 3, "one person, three bots")
	T.eq(BotRoster.wanted(3, 8), 1, "three people, one bot")
	T.eq(BotRoster.wanted(4, 8), 0, "four people, none")
	T.eq(BotRoster.wanted(9, 8), 0, "an overfull server, none")
	T.eq(BotRoster.wanted(1, 2), 1, "no more bots than seats")
end)

T.test("the newest bots leave first and a new bot takes the lowest free id", function()
	local add, drop = BotRoster.plan({}, 3)
	T.eq(table.concat(add, ","), "-1,-2,-3", "three new bots")
	T.eq(#drop, 0, "nobody drops")
	add, drop = BotRoster.plan({ -1, -2, -3 }, 1)
	T.eq(#add, 0, "nobody new")
	T.eq(table.concat(drop, ","), "-3,-2", "the newest two leave")
	add, drop = BotRoster.plan({ -2 }, 2)
	T.eq(table.concat(add, ","), "-1", "the free id -1 comes back")
	T.eq(#drop, 0, "nobody drops")
end)

T.test("bots are named for their dogs and say they are bots", function()
	T.ok(BotRoster.is_bot(-1), "-1 is a bot")
	T.ok(not BotRoster.is_bot(1234), "a user id is not")
	T.eq(BotRoster.name(-1), "Pep (bot)", "the first bot")
end)

T.test("each bot there can be walks a dog of its own, none of them Millie", function()
	local seen: { [string]: boolean } = {}
	for k = 1, BotRoster.FILL do
		local dog = BotRoster.dog(-k)
		T.ok(dog ~= nil and dog ~= Goals.FIRST_DOG, `bot {k} has a dog that is not Millie`)
		T.eq(Goals.dog(dog, 0, true), dog, `{dog} is a dog of ours`)
		T.ok(not seen[dog :: string], `one {dog} only`)
		seen[dog :: string] = true
	end
	T.eq(BotRoster.dog(-99), nil, "no dog past the list")
end)

return T
