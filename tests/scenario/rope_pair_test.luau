--!strict
-- The rope in the street: each pair is joined, the stretch cap drags an
-- idle dog after her human, a lap of a lamppost wraps it, the rope is in the
-- world's state, and a session replays. Ported from PoLR 2
-- tests/scenario/test_rope_pair.gd; its timing test is tools/bench_rope.
local Collide = require("../../src/sim/collide")
local DogSim = require("../../src/sim/dog_sim")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local Replay = require("../lib/replay")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimMath = require("../../src/sim/sim_math")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")
local Tuning = require("../../src/sim/rope_tuning")

local N = Tuning.N
local LAP_RADIUS = 1.0 -- m round the lamppost

-- Turns the rope makes round center, collar to hand.
local function turns_round(rope: RopeSim.Rope, c: vector): number
	local total = 0
	for i = 1, N - 1 do
		local a, b = rope.points[i], rope.points[i + 1]
		total += SimMath.turn(a.x - c.x, a.z - c.z, b.x - c.x, b.z - c.z)
	end
	return total / SimMath.TAU
end

T.test("each pair has a rope from dog to hand", function()
	local w = Street.world(2)
	T.eq(#w.ropes, 2, "a rope per pair")
	for i = 1, 2 do
		local r = w.ropes[i]
		T.near(r.points[1].x, w.dogs[i].position.x, 1e-6, "starts at the dog")
		T.near(r.points[N].z, HumanSim.hand(w.humans[i]).z, 1e-6, "ends at the hand")
	end
end)

T.test("an idle dog is dragged and the rope never overstretches", function()
	local w = Street.world(1)
	local start = w.dogs[1].position
	local most = 0
	for _ = 1, 15 * SimClock.HZ do
		SimWorld.step(w, { InputFrame.IDLE })
		most = math.max(most, w.ropes[1].stretch)
	end
	-- Body clearance bends the rope round the human's torso (about 0.01).
	T.ok(most <= Tuning.STRETCH_CAP + 0.03, `stretch stays at the cap (most {most})`)
	T.ok(w.dogs[1].position.x - start.x > 5, "the dog was dragged east")
	T.ok(w.humans[1].position.x > w.dogs[1].position.x, "the human leads")
end)

-- Also the guard on side memory: with the lock off this lap cuts through
-- the pole and winds nothing.
T.test("a lap of a lamppost wraps it", function()
	local w = Street.world(1)
	local c = Street.post(w, "lamp_s1")
	local h = w.humans[1]
	HumanSim.start(h, c + vector.create(-3, 0, 1), {})
	local dog = w.dogs[1]
	dog.position = c + vector.create(0, 0, LAP_RADIUS)
	RopeSim.reset(w.ropes[1], DogSim.collar(dog), HumanSim.hand(h))
	local before = turns_round(w.ropes[1], c)
	local sweep = Street.sweep(dog.position, c)
	local limit = 5 * SimClock.HZ
	local laps = 0
	while laps < 1 and w.tick < limit do
		SimWorld.step(w, { InputFrame.make(Street.lap(dog.position, c, LAP_RADIUS, 1)) })
		laps = Street.laps(sweep, dog.position)
	end
	T.ok(w.tick < limit, `the lap ends in time ({w.tick} ticks)`)
	for _ = 1, 60 do
		SimWorld.step(w, { InputFrame.IDLE })
	end
	local wound = math.abs(turns_round(w.ropes[1], c) - before)
	T.near(wound, 1, 0.15, "one lap, one turn round the lamppost")
	T.ok(w.ropes[1].nearest_pole > 0, "the rope holds a pole")
end)

-- The floor is the highest ground top under a point, so a rope across the
-- curb never sinks into the sidewalk.
T.test("two pairs walking the street keep every point above its floor", function()
	local w = Street.world(2)
	local worst = math.huge
	local where = vector.zero
	for t = 0, 20 * SimClock.HZ - 1 do
		local mx, mz = math.cos(t * 0.011) * 0.8, math.sin(t * 0.011) * 0.8
		SimWorld.step(w, { InputFrame.make(mx, mz), InputFrame.make(-mx, -mz, InputFrame.SPRINT) })
		if t % 12 ~= 0 then
			continue
		end
		for _, r in w.ropes do
			for _, p in r.points do
				local floor_y = Collide.floor_y(w.solids, vector.create(p.x, 100, p.z), 0)
				if p.y - floor_y < worst then
					worst = p.y - floor_y
					where = p
				end
			end
		end
	end
	T.ok(
		worst >= Tuning.CLEARANCE - 0.005,
		`lowest point {worst} m above its floor at ({where.x}, {where.z})`
	)
end)

T.test("a dog behind her human keeps the rope outside the human's body", function()
	local w = Street.world(1)
	local h = w.humans[1]
	local center = vector.create(28, Street.SIDEWALK_Y, 10)
	HumanSim.start(h, center, {})
	h.facing = vector.create(1, 0, 0)
	HumanSim.reset_hand(h)
	-- The dog starts behind the human and runs west, so the rope pulls taut
	-- past the torso.
	w.dogs[1].position = center + vector.create(-2.5, 0, -0.15)
	RopeSim.reset(w.ropes[1], DogSim.collar(w.dogs[1]), HumanSim.hand(h))
	for _ = 1, 2 * SimClock.HZ do
		SimWorld.step(w, { InputFrame.make(-1, 0) })
	end
	local nearest = math.huge
	for i = 2, N - 1 do
		local p = w.ropes[1].points[i]
		if p.y < h.position.y + HumanSim.HEIGHT then
			nearest =
				math.min(nearest, math.sqrt((p.x - h.position.x) ^ 2 + (p.z - h.position.z) ^ 2))
		end
	end
	T.ok(
		nearest >= Tuning.HUMAN_BODY_RADIUS + Tuning.CLEARANCE - 0.015,
		`the rope clears the torso (nearest {nearest} m)`
	)
	T.eq(w.ropes[1].contacts, 0, "the human's body is not an obstacle contact")
end)

T.test("the rope is in the world's state", function()
	local a = Street.world(1)
	local b = Street.world(1)
	T.ok(SimWorld.state(a) == SimWorld.state(b), "the same start")
	local p = b.ropes[1].points[8]
	b.ropes[1].points[8] = p + vector.create(0.01, 0, 0)
	T.ok(SimWorld.state(a) ~= SimWorld.state(b), "a moved rope point changes the state")
end)

T.test("a session with ropes is deterministic", function()
	local a = Street.world(2)
	local b = Street.world(2)
	for t = 0, 2399 do
		local mx, mz = math.cos(t * 0.013), math.sin(t * 0.013)
		local inputs = { InputFrame.make(mx, mz), InputFrame.make(-mx, -mz, InputFrame.SPRINT) }
		SimWorld.step(a, inputs)
		SimWorld.step(b, inputs)
	end
	T.ok(SimWorld.state(a) == SimWorld.state(b), "same inputs, same ropes")
end)

T.test("a recorded wrap replays to the same state", function()
	local w = Street.world(1)
	local c = Street.post(w, "lamp_s1")
	local r = Replay.new(1)
	local touched = 0
	for _ = 1, 6 * SimClock.HZ do
		Replay.step(r, w, { InputFrame.make(Street.lap(w.dogs[1].position, c, LAP_RADIUS, 1, 1)) })
		touched = math.max(touched, w.ropes[1].contacts)
	end
	T.ok(touched > 0, "the session wound the rope round something")
	local again = Street.world(1)
	T.eq(Replay.verify(r, again), -1, "every checkpoint matches")
	T.ok(SimWorld.state(again) == SimWorld.state(w), "the same rope at the end")
end)

return T
