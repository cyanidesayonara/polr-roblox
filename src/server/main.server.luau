--!strict
-- Server entry. For now it only proves the sim loads in Studio and steps at
-- 120 Hz from Heartbeat.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SimClock = require(ReplicatedStorage.Sim.sim_clock)

local clock = SimClock.new()
RunService.Heartbeat:Connect(function(dt: number)
	SimClock.advance(clock, dt)
end)

task.delay(5, function()
	print(`sim: {clock.tick} steps in about 5 s (expect about {5 * SimClock.HZ})`)
end)
