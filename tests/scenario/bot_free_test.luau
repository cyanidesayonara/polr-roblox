--!strict
-- Bots pulling at a taut leash give way (src/sim/bot_free.luau): in a
-- bots-only match no dog strains on the spot for long.
local InputFrame = require("../../src/sim/input_frame")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local Vec = require("../../src/sim/vec")
local T = require("../lib/t")

local SECONDS = 75
local NEAR = 0.35 -- m: got nowhere
local LONGEST = 4.0 -- s; she may get stuck again right after giving way
local SHARE = 0.02 -- of the bots' time, stuck for over 2 s

T.test("in Square football no bot strains at her leash for long", function()
	local h = PartyHost.new("A", 2, { locked = "Football", bots_alone = true } :: any)
	local since: { [number]: { dog: vector, human: vector, t: number } } = {}
	local longest, stuck, all = 0, 0, 0
	for tick = 1, SECONDS * SimClock.HZ do
		PartyHost.step(h)
		local w = (h.scheme.world :: any)()
		local now = tick * SimClock.DT
		for _, id in h.bots do
			local i = (h.scheme.index :: any)(id)
			local dog, human = w.dogs[i], w.humans[i]
			local f = h.brains[id].frame
			local s = since[id]
			local push = f.x * f.x + f.z * f.z > 0.25 and not InputFrame.held(f, InputFrame.PLANT)
			if
				s == nil
				or not push
				or Vec.flat_distance(dog.position, s.dog) > NEAR
				or Vec.flat_distance(human.position, s.human) > NEAR
			then
				since[id] = { dog = dog.position, human = human.position, t = now }
			else
				longest = math.max(longest, now - s.t)
				stuck += if now - s.t > 2 then 1 else 0
			end
			all += 1
		end
	end
	T.ok(longest <= LONGEST, `stuck for {longest} s`)
	T.ok(stuck / all <= SHARE, `stuck {100 * stuck / all}% of the time`)
	print(string.format("        longest %.1f s, %.2f%% of the time", longest, 100 * stuck / all))
end)

return T
