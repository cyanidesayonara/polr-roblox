--!strict
local T = require("../lib/t")
local SimClock = require("../../src/sim/sim_clock")

T.test("a 60 Hz frame runs two steps", function()
	local clock = SimClock.new()
	local total = 0
	for _ = 1, 60 do
		total += SimClock.advance(clock, 1 / 60)
	end
	T.eq(total, 120, "steps in one second")
	T.eq(clock.tick, 120, "tick")
end)

T.test("a long hitch is capped, then time is dropped", function()
	local clock = SimClock.new()
	T.eq(SimClock.advance(clock, 2.0), SimClock.MAX_STEPS, "steps after a 2 s stall")
	T.eq(SimClock.alpha(clock), 0, "alpha after dropping time")
	T.near(clock.dropped, 2.0 - SimClock.MAX_STEPS * SimClock.DT, 1e-9, "the time thrown away")
end)

T.test("steady frames drop nothing", function()
	local clock = SimClock.new()
	for _ = 1, 600 do
		SimClock.advance(clock, 1 / 60)
	end
	T.eq(clock.dropped, 0, "dropped")
end)

T.test("negative frame time runs nothing", function()
	local clock = SimClock.new()
	T.eq(SimClock.advance(clock, -1), 0, "steps")
end)

T.test("alpha stays between 0 and 1", function()
	local clock = SimClock.new()
	SimClock.advance(clock, SimClock.DT * 1.5)
	T.near(SimClock.alpha(clock), 0.5, 1e-6, "alpha")
end)

return T
