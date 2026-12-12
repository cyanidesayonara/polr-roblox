--!strict
-- Server entry. For now it proves the sim loads in Studio: the rope modules
-- require each other by relative string path, as they do under Lune. One
-- rope swings from a still hand at 120 Hz. After a 2 s warm-up (Play's own
-- startup hitches) it counts steps for 5 s, then reports the steady rate,
-- the time the clock dropped on hitches, the longest frame and the cost.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local RopeObstacles = require(Sim:WaitForChild("rope_obstacles"))
local RopeSim = require(Sim:WaitForChild("rope_sim"))
local SimClock = require(Sim:WaitForChild("sim_clock"))

local WARM_UP = 2 -- s
local WINDOW = 5 -- s

local clock = SimClock.new()
local obs = RopeObstacles.from_solids({})
local rope = RopeSim.new()
local hand = vector.create(0, 0.9, 0)
local dog = vector.create(4, 0.35, 0)
RopeSim.reset(rope, dog, hand)

local cost = 0
local longest = 0
local counting = false
RunService.Heartbeat:Connect(function(dt: number)
	if counting then
		longest = math.max(longest, dt)
	end
	local t0 = os.clock()
	for _ = 1, SimClock.advance(clock, dt) do
		RopeSim.step(rope, dog, hand, obs)
	end
	if counting then
		cost += os.clock() - t0
	end
end)

task.delay(WARM_UP, function()
	print(
		string.format("sim: warm-up %d steps, %.2f s dropped on hitches", clock.tick, clock.dropped)
	)
	local tick0 = clock.tick
	local dropped0 = clock.dropped
	counting = true
	task.wait(WINDOW)
	counting = false
	local steps = clock.tick - tick0
	print(
		string.format(
			"sim: %d steps in %d s (expect %d), %.2f s dropped, longest frame %.0f ms; rope %.2f m, %.3f ms a step",
			steps,
			WINDOW,
			WINDOW * SimClock.HZ,
			clock.dropped - dropped0,
			longest * 1000,
			rope.length,
			cost / math.max(steps, 1) * 1000
		)
	)
end)
