--!strict
-- Embolic (Tangle) (docs/rounds/tangle.md): crossing leashes score per second,
-- flinging a human into the fountain splash zone scores 10 points with a
-- cooldown, Bark shows your knot count and the biggest active knot earns a
-- bonus at round end.
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")
local TangleRound = require("../../src/sim/tangle_round")

local function view_of(n: number): TangleRound.View
	local v: TangleRound.View = { humans = {}, flung = {}, crossings = {} }
	for i = 1, n do
		v.humans[i] = vector.create(5 + i * 3, 0, 5)
		v.flung[i] = false
		v.crossings[i] = 0
	end
	return v
end

T.test("crossing leashes score 1 point per second per other leash", function()
	local r = TangleRound.new(3)
	local v = view_of(3)
	v.crossings = { 2, 1, 1 }
	for _ = 1, 5 * SimClock.HZ do
		TangleRound.step(r, v, SimClock.DT)
	end
	T.eq(TangleRound.points(r, 1), 10, "2 crossings for 5 s = 10 points")
	T.eq(TangleRound.points(r, 2), 5, "1 crossing for 5 s = 5 points")
	T.eq(TangleRound.points(r, 3), 5, "1 crossing for 5 s = 5 points")
end)

T.test("flinging a human into the fountain splash zone scores 10 once per fling", function()
	local r = TangleRound.new(2)
	local v = view_of(2)
	-- Pair 1's human flies into the fountain splash ring.
	v.humans[1] = TangleRound.FOUNTAIN + vector.create(2.5, 0, 0)
	v.flung[1] = true
	for _ = 1, SimClock.HZ do
		TangleRound.step(r, v, SimClock.DT)
	end
	T.eq(#r.splashes, 1, "one splash scored during the fling")
	T.eq(TangleRound.points(r, 1), TangleRound.SPLASH_BONUS, "10 points")
	-- After cooldown, another fling into the ring scores again.
	TangleRound.step(r, v, TangleRound.SPLASH_COOLDOWN)
	TangleRound.step(r, v, SimClock.DT)
	T.eq(#r.splashes, 2, "second splash after cooldown")
end)

T.test("bark shows the crossing count and round end awards the knot bonus", function()
	local r = TangleRound.new(3)
	local v = view_of(3)
	v.crossings = { 2, 1, 1 }
	TangleRound.step(r, v, 1)
	T.eq(TangleRound.bark(r, 1), 2, "bark reports 2 active crossings")
	T.eq(r.knot_show[1], TangleRound.KNOT_SHOW_TIME, "knot display timer set")

	-- Finish the round with pair 1 at the heart of the knot.
	TangleRound.step(r, v, TangleRound.LENGTH)
	T.ok(r.over, "round ended")
	T.eq(r.final_knots, 2, "2 active leash crossings on the plaça")
	T.ok(
		TangleRound.points(r, 1) >= TangleRound.LENGTH * 2 + TangleRound.KNOT_BONUS,
		"pair 1 received the knot bonus"
	)
end)

T.test("pairs join and leave cleanly", function()
	local r = TangleRound.new(2)
	TangleRound.join(r)
	T.eq(#r.scores, 3, "three pairs")
	TangleRound.leave(r, 2)
	T.eq(#r.scores, 2, "two pairs")
end)

return T
