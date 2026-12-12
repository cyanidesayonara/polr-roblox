--!strict
-- Tug of war, the plant grip and the eased yank in the street. Ported from
-- PoLR 2 tests/scenario/test_tug_and_yank.gd.
local DogSim = require("../../src/sim/dog_sim")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local Replay = require("../lib/replay")
local RopeEnds = require("../../src/sim/rope_ends")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")
local Tuning = require("../../src/sim/rope_tuning")
local TugSim = require("../../src/sim/tug_sim")

local Conv = TugSim.Conv
local IDLE = InputFrame.IDLE
local PLANT = InputFrame.make(0, 0, InputFrame.PLANT)
-- Across the street: a pull north from the spawn ends on the barrier with
-- the tension fading just as the warning runs out.
local PULL = InputFrame.make(0, -1)

T.test("a planted dog holds her human back far more than an idle dog", function()
	local idle = Street.world(1)
	local planted = Street.world(1)
	local start_dog = idle.dogs[1].position.x
	local start_human = idle.humans[1].position.x
	for _ = 1, 8 * SimClock.HZ do
		SimWorld.step(idle, { IDLE })
		SimWorld.step(planted, { PLANT })
	end
	local idle_drag = idle.dogs[1].position.x - start_dog
	local plant_drag = planted.dogs[1].position.x - start_dog
	local idle_walk = idle.humans[1].position.x - start_human
	local plant_walk = planted.humans[1].position.x - start_human
	T.ok(
		plant_drag < idle_drag - 1,
		`planted dog skids much less (planted {plant_drag} m vs idle {idle_drag} m)`
	)
	T.ok(
		plant_walk < idle_walk - 1,
		`planted dog holds her human back (planted {plant_walk} m vs idle {idle_walk} m)`
	)
end)

T.test("a sustained pull draws a yank that reels the dog back", function()
	local w = Street.world(1)
	local saw_warn, saw_yank = false, false
	local gap_at, gap_after = 0, 0
	for _ = 1, 12 * SimClock.HZ do
		SimWorld.step(w, { PULL })
		local st = w.tugs[1].state
		local gap = vector.magnitude(w.dogs[1].position - w.humans[1].position)
		if st == Conv.WARN then
			saw_warn = true
		elseif st == Conv.YANK and not saw_yank then
			saw_yank = true
			gap_at = gap
		elseif st == Conv.GRACE and saw_yank then
			gap_after = gap
			break
		end
	end
	T.ok(saw_warn, "the human warned")
	T.ok(saw_yank, "the human yanked")
	T.ok(gap_after < gap_at - 0.3, `the yank reeled the dog in ({gap_at} -> {gap_after} m)`)
end)

T.test("a leash reset mid-yank or mid-whirl gets its full reel and grip", function()
	local w = Street.world(1)
	local yank_ticks = 0
	for _ = 1, 12 * SimClock.HZ do
		SimWorld.step(w, { PULL })
		if w.tugs[1].state == Conv.YANK then
			yank_ticks += 1
			if yank_ticks >= math.round(0.15 * SimClock.HZ) then
				break
			end
		end
	end
	local rope = w.ropes[1]
	T.ok(rope.rest < Tuning.REST - 0.1, "the yank eased the reel in")
	rope.whirl = true
	rope.free_slip = 0.5
	SimWorld.reset_leash(w, 1)
	T.near(rope.rest, Tuning.REST, 1e-6, "full reel")
	T.ok(not rope.whirl and rope.free_slip == 0, "the rope grips again")
	for _ = 1, 2 * SimClock.HZ do
		SimWorld.step(w, { IDLE })
	end
	T.near(rope.rest, Tuning.REST, 1e-6, "and keeps it")
end)

T.test("the world step splits the cap by inverse mass", function()
	local w = Street.world(1)
	local h = w.humans[1]
	HumanSim.start(h, h.position, {})
	local dog = w.dogs[1]
	dog.position = h.position + vector.create(Tuning.REST * (Tuning.STRETCH_CAP + 0.1), 0, 0)
	dog.velocity = vector.zero
	RopeSim.reset(w.ropes[1], DogSim.collar(dog), HumanSim.hand(h))
	local d0, h0 = dog.position, h.position
	SimWorld.step(w, { IDLE })
	local share = RopeEnds.cap_share(w.tugs[1].dog_mass, w.tugs[1].human_mass)
	local dog_in = d0.x - dog.position.x
	local hand_in = h.position.x - h0.x
	T.ok(dog_in > 0 and hand_in > 0, `towards each other ({dog_in}, {hand_in})`)
	T.near(dog_in / (dog_in + hand_in), share, 0.05, "the dog takes her share")
end)

T.test("a yank reels a planted dog back", function()
	local w = Street.world(1)
	local saw_yank = false
	local at, after = 0, 0
	for _ = 1, 14 * SimClock.HZ do
		SimWorld.step(w, { PLANT })
		local st = w.tugs[1].state
		if st == Conv.YANK and not saw_yank then
			saw_yank = true
			at = w.dogs[1].position.x
		elseif st == Conv.GRACE and saw_yank then
			after = w.dogs[1].position.x
			break
		end
	end
	T.ok(saw_yank, "the yank fires while she holds Plant")
	T.ok(after > at + 0.3, `the yank pulls her east ({at} -> {after})`)
end)

T.test("a session with tug, plant and yank replays to the same state", function()
	local w = Street.world(1)
	local r = Replay.new(1)
	local saw_yank = false
	-- Planted while the human walks off, then pulling across the street.
	for t = 0, 11 * SimClock.HZ - 1 do
		Replay.step(r, w, { if t < 600 then PLANT else PULL })
		saw_yank = saw_yank or w.tugs[1].state == Conv.YANK
	end
	T.ok(saw_yank, "the session yanked")
	local again = Street.world(1)
	T.eq(Replay.verify(r, again), -1, "every checkpoint matches")
	T.ok(SimWorld.state(again) == SimWorld.state(w), "the same world after tug, plant and yank")
end)

return T
