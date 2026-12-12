--!strict
-- Server entry. For now it proves the sim loads in Studio: the rope modules
-- require each other by relative string path, as they do under Lune. One
-- rope swings from a still hand for 5 seconds at 120 Hz, then reports.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local RopeObstacles = require(Sim:WaitForChild("rope_obstacles"))
local RopeSim = require(Sim:WaitForChild("rope_sim"))
local SimClock = require(Sim:WaitForChild("sim_clock"))

local clock = SimClock.new()
local obs = RopeObstacles.from_solids({})
local rope = RopeSim.new()
local hand = vector.create(0, 0.9, 0)
local dog = vector.create(4, 0.35, 0)
RopeSim.reset(rope, dog, hand)

local cost = 0
RunService.Heartbeat:Connect(function(dt: number)
	local t0 = os.clock()
	for _ = 1, SimClock.advance(clock, dt) do
		RopeSim.step(rope, dog, hand, obs)
	end
	cost += os.clock() - t0
end)

task.delay(5, function()
	print(
		string.format(
			"sim: %d steps in about 5 s (expect about %d); rope length %.2f m, %.3f ms a step",
			clock.tick,
			5 * SimClock.HZ,
			rope.length,
			cost / math.max(clock.tick, 1) * 1000
		)
	)
end)
