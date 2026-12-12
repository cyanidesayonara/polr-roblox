--!strict
-- RopeLift: a determined pull held while the leash is caught round a low
-- snag box lifts it over low snag boxes, and nothing else does. Ported from
-- PoLR 2 tests/unit/test_rope_lift.gd, with a hand-built chair and lamppost
-- in place of its plaza layout.
local K = require("../lib/rope_kit")
local RopeLift = require("../../src/sim/rope_lift")
local RopeObstacles = require("../../src/sim/rope_obstacles")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimMath = require("../../src/sim/sim_math")
local T = require("../lib/t")
local Tuning = require("../../src/sim/rope_tuning")

local v = K.v
local N = Tuning.N
local STEPS = SimClock.HZ
-- Points laid on the arc round the obstacle, all touching it.
local ARC_FROM = 7
local ARC_TO = 18
local HALF_TURN = SimMath.PI

local OBS = RopeObstacles.from_solids({
	-- A cafe chair from PoLR 2's registry: 0.45 x 0.85 x 0.45 m, snag.
	K.box("chair", v(0, 0.425, 0), v(0.225, 0.425, 0.225)),
	K.pole("lamp", v(5, 0, 0), 0.08, 4),
})
local CHAIR = 1
local LAMP = 2

-- A rope wound sweep rad round obstacle o, every point on the arc touching
-- it, from an end at height a to one at height b.
local function rope_on(o: number, a: number, b: number, sweep: number)
	local c = OBS.center[o]
	local r = OBS.reach[o]
	local rope = RopeSim.new()
	RopeSim.reset(rope, v(c.x - 2, a, c.y + r), v(c.x - 2, b, c.y - r))
	for i = ARC_FROM, ARC_TO do
		local f = (i - ARC_FROM) / (ARC_TO - ARC_FROM)
		local ang = SimMath.PI / 2 - sweep * f
		local y = SimMath.lerpf(a, b, (i - 1) / (N - 1))
		rope.points[i] = v(c.x + math.cos(ang) * r, y, c.y + math.sin(ang) * r)
		rope.touch[i] = o
	end
	return rope
end

local function pull(rope, secs: number, pulling: boolean)
	for _ = 1, math.round(secs * STEPS) do
		RopeLift.step(rope, OBS, pulling)
	end
end

T.test("a held pull lifts the rope after the heave time", function()
	local rope = rope_on(CHAIR, 0.5, 1, HALF_TURN)
	T.ok(RopeLift.caught_turn(rope, OBS) >= RopeLift.CAUGHT_TURN, "caught round the chair")
	local first = -1
	for t = 1, math.round(2 * STEPS) do
		RopeLift.step(rope, OBS, true)
		if first < 0 and rope.lift > 0 then
			first = t
		end
	end
	T.near(first * SimClock.DT, RopeLift.HEAVE_TIME, SimClock.DT, "lifted after the heave")
	T.ok(rope.lift <= RopeLift.LIFT_TIME, "the lift ends")
end)

T.test("letting up starts the heave again", function()
	local rope = rope_on(CHAIR, 0.5, 1, HALF_TURN)
	pull(rope, RopeLift.HEAVE_TIME * 0.75, true)
	RopeLift.step(rope, OBS, false)
	T.eq(rope.heave, 0, "a step without the pull")
	pull(rope, RopeLift.HEAVE_TIME * 0.75, true)
	T.eq(rope.lift, 0, "not lifted by two short pulls")
end)

T.test("a leash brushing a chair keeps its grip", function()
	local rope = rope_on(CHAIR, 0.5, 1, SimMath.TAU * 0.15)
	T.ok(RopeLift.caught_turn(rope, OBS) < RopeLift.CAUGHT_TURN, "only bent round it")
	pull(rope, 2, true)
	T.eq(rope.lift, 0, "a brush never lifts")
end)

T.test("a box above both ends is never ridden over", function()
	local rope = rope_on(CHAIR, 0.3, 0.4, HALF_TURN)
	pull(rope, 2, true)
	T.eq(rope.lift, 0, "a chair above the leash")
end)

T.test("a pole never lifts the rope", function()
	local rope = rope_on(LAMP, 0.5, 1, HALF_TURN)
	pull(rope, 2, true)
	T.eq(rope.lift, 0, "a lamppost holds a wrap")
end)

T.test("the ride top is set only while lifted", function()
	local rope = rope_on(CHAIR, 0.5, 1, HALF_TURN)
	local d = v(0, 0.5, 0)
	local h = v(1, 1, 0)
	T.eq(RopeLift.ride_top(rope, d, h), -math.huge, "not lifted")
	rope.lift = RopeLift.LIFT_TIME
	T.near(RopeLift.ride_top(rope, d, h), 1 + RopeLift.LIFT_OVER, 1e-9, "the higher end")
end)

return T
