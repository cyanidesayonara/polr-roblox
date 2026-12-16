--!strict
-- How a bot starts and ends a whirl round a pole (BACKLOG item 33): only
-- with a pole near, CHANCE of the time, never twice within EVERY seconds,
-- and a stopped whirl waits as long as one that ran its course.
local BotWhirl = require("../../src/sim/bot_whirl")
local T = require("../lib/t")

local POLES: { BotWhirl.Pole } = { { center = vector.create(0, 0, 0), radius = 0.3 } }
local NEAR = vector.create(2, 0, 0)
local FAR = vector.create(20, 0, 0)

T.test("a whirl starts only with a pole near and a lucky draw", function()
	local p = BotWhirl.new()
	T.eq(BotWhirl.start(p, POLES, FAR, 0, 0, 0), false, "no pole within reach")
	T.eq(BotWhirl.start(p, POLES, NEAR, 0, 0.9, 0), false, "an unlucky draw")
	T.eq(BotWhirl.start(p, POLES, NEAR, 1, 0, 0), false, "then no second try within EVERY")
	T.eq(BotWhirl.start(p, POLES, NEAR, BotWhirl.EVERY, 0, 0), true, "a lucky draw later")
	T.ok(p.pole ~= nil, "the pole is lapped")
end)

T.test("a stopped whirl ends and waits EVERY seconds", function()
	local p = BotWhirl.new()
	T.eq(BotWhirl.start(p, POLES, NEAR, 0, 0, 0), true, "started")
	BotWhirl.stop(p, 3)
	T.eq(p.pole, nil, "stopped")
	local me = { dog = NEAR, human = NEAR, whirling = false, flung = false }
	T.eq(BotWhirl.step(p, me, 3), nil, "no input once stopped")
	T.eq(BotWhirl.start(p, POLES, NEAR, 3 + BotWhirl.EVERY - 0.1, 0, 0), false, "still waiting")
	T.eq(BotWhirl.start(p, POLES, NEAR, 3 + BotWhirl.EVERY, 0, 0), true, "free again")
end)

T.test("a far treasure is what makes a Fetch bot whirl", function()
	local p = BotWhirl.new()
	T.eq(BotWhirl.consider(p, POLES, NEAR, NEAR, NEAR, 0, 0, 0), false, "treasure close by")
	T.eq(BotWhirl.consider(p, POLES, NEAR, NEAR, FAR, 0, 0, 0), true, "treasure far off")
end)

return T
