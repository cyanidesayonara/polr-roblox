--!strict
-- Whirl and fling in the street: wrapping a lamppost and pulling taut
-- whirls the human round it, flings them off, frees the coil, and replays
-- deterministically; looping a post in passing never does. Ported from
-- PoLR 2 tests/scenario/test_whirl_and_fling.gd.
local DogSim = require("../../src/sim/dog_sim")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local LeashProbe = require("../lib/leash_probe")
local Replay = require("../lib/replay")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimMath = require("../../src/sim/sim_math")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")
local Tuning = require("../../src/sim/rope_tuning")
local WhirlSim = require("../../src/sim/whirl_sim")

local State = WhirlSim.State
local TAU = SimMath.TAU
local LAP_RADIUS = 1.0
local HUG_MAX = 0.3 -- turns of leash round the body that read as a tangle
local CLEAR_OF_POST = 1.0 -- m from the post's axis, a second after the cooldown
-- The soak's limits on stretch (PoLR 2 tests/lib/soak.gd).
local STRETCH_TOL = 0.05
local OVERSTRETCH_TICKS = 12

-- One pair at lamp_s1: the human standing 3 m west and 1 m south of it, the
-- dog on the lap circle south of it.
local function at_lamp(dog_r: number?, route: { vector }?)
	local w = Street.world(1)
	local c = Street.post(w, "lamp_s1")
	local h = w.humans[1]
	HumanSim.start(h, c + vector.create(-3, 0, 1), route or {})
	local dog = w.dogs[1]
	dog.position = c + vector.create(0, 0, dog_r or LAP_RADIUS)
	RopeSim.reset(w.ropes[1], DogSim.collar(dog), HumanSim.hand(h))
	return w, c, h, dog
end

T.test("wrapping a lamppost and pulling taut whirls and flings the human", function()
	local w, c, h, dog = at_lamp()
	-- The dog runs 1.5 laps round lamp_s1, then pulls straight east.
	local sweep = Street.sweep(dog.position, c)
	local laps = 0
	local saw_whirl, saw_flung = false, false
	local fling_start, fling_end = vector.zero, vector.zero
	for _ = 1, 10 * SimClock.HZ do
		local x, z = 1, 0
		if laps < 1.5 and not saw_whirl then
			x, z = Street.lap(dog.position, c, LAP_RADIUS, 1)
		end
		SimWorld.step(w, { InputFrame.make(x, z) })
		laps = Street.laps(sweep, dog.position)
		local st = w.whirls[1].state
		if st == State.WHIRLING then
			saw_whirl = true
		elseif st == State.FLUNG and not saw_flung then
			saw_flung = true
			fling_start = h.position
		elseif st == State.COOLDOWN and saw_flung then
			fling_end = h.position
			break
		end
	end
	T.ok(saw_whirl, "the human whirled round the lamppost")
	T.ok(saw_flung, "the human was flung off it")
	local slid =
		vector.magnitude(vector.create(fling_end.x - fling_start.x, 0, fling_end.z - fling_start.z))
	T.ok(slid > 1, `the human slid {slid} m on the fling`)
	T.ok(
		math.abs(w.ropes[1].static_winding) < 0.25,
		`the coil cleared ({w.ropes[1].static_winding} turns)`
	)
end)

T.test("a whirl and fling replays to the same state", function()
	local w, c, _, dog = at_lamp()
	local start = SimWorld.state(w)
	local r = Replay.new(1)
	local sweep = Street.sweep(dog.position, c)
	local laps = 0
	local saw_whirl, saw_flung = false, false
	for _ = 1, 12 * SimClock.HZ do
		local x, z = 1, 0
		if laps < 1.5 and not saw_whirl then
			x, z = Street.lap(dog.position, c, LAP_RADIUS, 1, 1)
		end
		Replay.step(r, w, { InputFrame.make(x, z) })
		laps = Street.laps(sweep, dog.position)
		local st = w.whirls[1].state
		saw_whirl = saw_whirl or st == State.WHIRLING
		saw_flung = saw_flung or st == State.FLUNG
	end
	T.ok(saw_whirl and saw_flung, "the session whirled and flung")
	local again = at_lamp()
	T.ok(SimWorld.state(again) == start, "the same start")
	T.eq(Replay.verify(r, again), -1, "every checkpoint matches")
	T.ok(SimWorld.state(again) == SimWorld.state(w), "the same world after whirl and fling")
end)

-- PoLR 2's PR 12 playtest: "way too easy to do even accidentally". A dog
-- that loops a lamppost while her human walks on, then stands or trots
-- after them, pulls the coil taut by the human's walk, not her own: no
-- whirl. The long loop with a trot passes every threshold but the strain
-- gate: the test shows that gate is what holds it.
T.test("looping a lamppost in passing does not whirl", function()
	for _, laps in { 0.75, 1.5, 4.5 } do
		for _, trot in { 0, 0.6, 1.0 } do
			local c0 = Street.post(Street.world(1), "lamp_s1")
			local w, c, h, dog = at_lamp(0.8, { c0 + vector.create(20, 0, 1) })
			local sweep = Street.sweep(dog.position, c)
			local looping = true
			local swept = 0
			local whirled = false
			local ungated, ungated_most = 0, 0
			for _ = 1, 8 * SimClock.HZ do
				looping = looping and swept < laps
				local x, z
				if looping then
					x, z = Street.lap(dog.position, c, 0.8, 1)
				else
					local ax, az = h.position.x - dog.position.x, h.position.z - dog.position.z
					local l = math.sqrt(ax * ax + az * az)
					x, z = ax / l * trot, az / l * trot
				end
				SimWorld.step(w, { InputFrame.make(x, z) })
				swept = Street.laps(sweep, dog.position)
				-- WhirlSim's arm timer as it would run without the strain gate.
				local rope = w.ropes[1]
				local turns =
					math.max(math.abs(rope.nearest_pole_coil) / TAU, math.abs(rope.static_winding))
				local bar = if ungated <= 0 then WhirlSim.ARM_TENSION else WhirlSim.ARM_TENSION_HOLD
				if turns >= WhirlSim.ARM_TURNS and w.tugs[1].tension >= bar then
					ungated += SimClock.DT
				else
					ungated = math.max(0, ungated - SimClock.DT)
				end
				ungated_most = math.max(ungated_most, ungated)
				whirled = whirled or w.whirls[1].state ~= State.IDLE
			end
			T.ok(not whirled, `{laps} laps, trot {trot}: no whirl`)
			if laps > 4 and trot > 0 then
				T.ok(
					ungated_most >= WhirlSim.ARM_TIME,
					`4.5 laps, trot {trot}, would arm without the strain gate ({ungated_most} s)`
				)
			end
		end
	end
end)

-- The other side of the gate: a lap and a half round lamp_s1, the human
-- standing, then pulling straight out from the post arms the whirl soon
-- after the leash comes taut, and so does a pull away east.
T.test("a wrap and a pull away whirls promptly", function()
	for _, pull in { "out", "east" } do
		local w, c, _, dog = at_lamp()
		local sweep = Street.sweep(dog.position, c)
		local swept = 0
		local lap_end = -1
		local armed = -1
		for t = 0, 6 * SimClock.HZ - 1 do
			local tx, tz = dog.position.x - c.x, dog.position.z - c.z
			local l = math.sqrt(tx * tx + tz * tz)
			local x, z = 1, 0
			if pull == "out" then
				x, z = tx / l, tz / l
			end
			if lap_end < 0 and swept < 1.5 then
				x, z = Street.lap(dog.position, c, LAP_RADIUS, 1)
			elseif lap_end < 0 then
				lap_end = t
			end
			SimWorld.step(w, { InputFrame.make(x, z) })
			swept = Street.laps(sweep, dog.position)
			if w.whirls[1].state == State.WHIRLING then
				armed = t
				break
			end
		end
		T.ok(armed >= 0, `pull {pull}: whirled`)
		-- ARM_TIME held, after the pull takes the slack up (about 0.3 s).
		local after = (armed - lap_end) * SimClock.DT
		T.ok(after <= WhirlSim.ARM_TIME + 0.5, `pull {pull}: armed {after} s after the lap`)
	end
end)

-- PoLR 2's PR 13 playtest: "the human gets tangled on the leash while
-- spinning". Wound either way round lamp_s1 and pulled out or east: the
-- leash never wraps the human's body in the whirl or the fling, and a
-- second after the cooldown the human is clear of the post, the coil is
-- off it and no second whirl has started.
T.test("a whirl ends with the human clear of the post and the leash", function()
	for _, way in { 1, -1 } do
		for _, pull in { "out", "east" } do
			local case = `{if way > 0 then "ccw" else "cw"} lap, pull {pull}`
			local w, c, h, dog = at_lamp()
			local sweep = Street.sweep(dog.position, c)
			local swept = 0
			local lapping = true
			local whirls = 0
			local was = State.IDLE
			local hug_most = 0
			local facing_worst = 1
			local after = -1
			for _ = 1, 12 * SimClock.HZ do
				local tx, tz = dog.position.x - c.x, dog.position.z - c.z
				local l = math.sqrt(tx * tx + tz * tz)
				local x, z = 1, 0
				if pull == "out" then
					x, z = tx / l, tz / l
				end
				lapping = lapping and swept < 1.5
				if lapping then
					x, z = Street.lap(dog.position, c, LAP_RADIUS, way)
				end
				SimWorld.step(w, { InputFrame.make(x, z) })
				swept = Street.laps(sweep, dog.position)
				local wh = w.whirls[1]
				local st = wh.state
				if st == State.WHIRLING and was ~= State.WHIRLING then
					whirls += 1
				end
				if st == State.WHIRLING or st == State.FLUNG then
					hug_most = math.max(hug_most, math.abs(LeashProbe.body_wrap(w.ropes[1], h)))
				end
				if st == State.WHIRLING then
					-- Facing runs along the orbit.
					local ax = -SimMath.sin(wh.angle) * wh.spin_dir
					local az = SimMath.cos(wh.angle) * wh.spin_dir
					facing_worst = math.min(facing_worst, ax * h.facing.x + az * h.facing.z)
				elseif st == State.FLUNG and vector.magnitude(wh.fling_vel) > 0.1 then
					local fv = vector.normalize(wh.fling_vel)
					facing_worst = math.min(facing_worst, vector.dot(fv, h.facing))
				end
				if whirls > 0 and st == State.IDLE and was == State.COOLDOWN then
					after = 0
				end
				was = st
				if after >= 0 then
					after += 1
					if after >= SimClock.HZ then
						break
					end
				end
			end
			T.ok(whirls >= 1, `{case}: whirled`)
			T.ok(after >= 0, `{case}: the whirl ended`)
			T.ok(whirls == 1, `{case}: one whirl, not a second off the same post`)
			T.ok(hug_most < HUG_MAX, `{case}: the leash never wraps the human ({hug_most} turns)`)
			T.ok(
				facing_worst > 0.9,
				`{case}: faces along the orbit and the throw (worst {facing_worst})`
			)
			local off = math.sqrt((h.position.x - c.x) ^ 2 + (h.position.z - c.z) ^ 2)
			T.ok(off >= CLEAR_OF_POST, `{case}: the human is clear of the post ({off} m)`)
			T.ok(
				math.abs(w.ropes[1].static_winding) < 0.5,
				`{case}: the coil is off the post ({w.ropes[1].static_winding} turns)`
			)
			local hug = LeashProbe.body_wrap(w.ropes[1], h)
			T.ok(math.abs(hug) < HUG_MAX, `{case}: and off the human ({hug} turns)`)
		end
	end
end)

-- PoLR 2's soak, seed 42, tick 5124: flung while the dog stood against the
-- bollard her leash wrapped, the cap gave the dog most of its move, the
-- bollard took it back, and the rope stayed at 1.2 to 1.3 times its reel.
T.test("a flung human is held by the leash when the dog is pinned", function()
	local w = Street.world(1)
	local b = Street.solid(w, "bollard_1")
	local cx, cz = b.center.x, b.center.z
	local h = w.humans[1]
	local dog = w.dogs[1]
	dog.position = vector.create(cx + 0.42, Street.SIDEWALK_Y, cz)
	HumanSim.start(h, vector.create(cx - 4, Street.SIDEWALK_Y, cz - 0.6), {})
	h.facing = vector.create(-1, 0, 0)
	HumanSim.reset_hand(h)
	local rope = w.ropes[1]
	RopeSim.reset(rope, DogSim.collar(dog), HumanSim.hand(h))
	-- A turn and a quarter round the bollard from her collar, then to the hand.
	local coil = 10
	local hug = b.half.x + Tuning.CLEARANCE
	for k = 1, coil do
		local a = -TAU * 1.25 * k / coil
		rope.points[k + 1] = vector.create(cx + math.cos(a) * hug, 0.5, cz + math.sin(a) * hug)
	end
	local from = rope.points[coil + 1]
	local hand = HumanSim.hand(h)
	for k = coil + 1, Tuning.N - 1 do
		rope.points[k + 1] = from + (hand - from) * ((k - coil) / (Tuning.N - 1 - coil))
	end
	for k = 1, Tuning.N do
		rope.prev[k] = rope.points[k]
	end
	local whirl = w.whirls[1]
	whirl.state = State.FLUNG
	whirl.fling_vel = vector.create(-WhirlSim.FLING_MAX, 0, 0)
	local cap = Tuning.REST * (Tuning.STRETCH_CAP + STRETCH_TOL)
	local over, longest = 0, 0
	for _ = 1, 0.5 * SimClock.HZ do
		SimWorld.step(w, { InputFrame.IDLE })
		over = if rope.length > cap then over + 1 else 0
		longest = math.max(longest, over)
	end
	T.ok(longest <= OVERSTRETCH_TICKS, `over the cap at most 0.1 s ({longest} ticks)`)
end)

T.test("a dog the cap pins against a bollard loses her speed", function()
	local w = Street.world(1)
	local b = Street.solid(w, "bollard_1")
	local dog = w.dogs[1]
	dog.position = vector.create(b.center.x + 0.42, Street.SIDEWALK_Y, b.center.z)
	DogSim.collide(dog, w.solid_grid)
	dog.velocity = vector.create(0, 0, 2)
	local got = SimWorld.cap_body(w, dog, nil, vector.create(-0.2, 0, 0), 0.2)
	T.ok(got < 0.2 * SimWorld.CAP_HOLD_KEPT, `the bollard takes the move back ({got})`)
	T.ok(vector.magnitude(dog.velocity) < 1e-6, "she circles it no further")
	dog.velocity = vector.create(0, 0, 2)
	got = SimWorld.cap_body(w, dog, nil, vector.create(0.2, 0, 0), 0.2)
	T.near(got, 0.2, 1e-6, "a free move takes it all")
	T.ok(vector.magnitude(dog.velocity) > 1.9, "and keeps her speed")
end)

return T
