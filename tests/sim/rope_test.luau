--!strict
-- The rope alone: straight, wrap, unwrap, no tunneling, grip, slack, a hard
-- pull. Ported from PoLR 2 tests/unit/test_rope.gd; the hand is held still
-- and the dog is moved by hand.
local K = require("../lib/rope_kit")
local RopeEnds = require("../../src/sim/rope_ends")
local RopeObstacles = require("../../src/sim/rope_obstacles")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimMath = require("../../src/sim/sim_math")
local T = require("../lib/t")
local Tuning = require("../../src/sim/rope_tuning")

local v = K.v
local PI = SimMath.PI
local TAU = SimMath.TAU
local N = Tuning.N
local HAND = v(-3, 0, 0)
local CIRCLE = 1.2 -- m, how far from the pole the dog runs round it
-- Far heavier than the dog, so the stretch cap moves only her.
local STILL_HAND = 1e9

local function on_circle(angle: number): vector
	return v(math.cos(angle), 0, math.sin(angle)) * CIRCLE
end

local function run_round(rope, obs, from: number, sweep: number, secs: number): vector
	local ticks = math.round(secs * SimClock.HZ)
	local dog = on_circle(from)
	for t = 1, ticks do
		dog = on_circle(from + sweep * t / ticks)
		RopeSim.step(rope, dog, HAND, obs)
	end
	return dog
end

local function settle(rope, obs, dog: vector, ticks: number)
	for _ = 1, ticks do
		RopeSim.step(rope, dog, HAND, obs)
	end
end

T.test("a rope between still ends settles along the chord", function()
	local rope = RopeSim.new()
	local dog = v(1, 0, 0)
	RopeSim.reset(rope, dog, HAND)
	local none = RopeObstacles.from_solids({})
	for _ = 1, 240 do
		RopeSim.step(rope, dog, HAND, none)
	end
	T.ok(
		rope.length >= 3.99 and rope.length <= 4 * Tuning.FREE_SLACK + 0.02,
		`length is the chord plus its slack ({rope.length})`
	)
	T.eq(rope.contacts, 0, "contacts")
	K.check_finite(rope)
end)

T.test("running round a lamppost wraps it and running back unwraps", function()
	local obs = RopeObstacles.from_solids({ K.pole("lamp", vector.zero, 0.08) })
	local rope = RopeSim.new()
	RopeSim.reset(rope, on_circle(PI * 0.5), HAND)
	local before = K.turns_round(rope, 0, 0)
	local dog = run_round(rope, obs, PI * 0.5, TAU, 3)
	settle(rope, obs, dog, 120)
	T.near(K.turns_round(rope, 0, 0) - before, 1, 0.1, "one lap, one turn round the pole")
	T.ok(rope.contacts >= 1, `touches the pole ({rope.contacts})`)
	K.check_clear_of(rope, 0, 0, 0.08)
	dog = run_round(rope, obs, PI * 2.5, -TAU, 3)
	settle(rope, obs, dog, 240)
	T.near(K.turns_round(rope, 0, 0) - before, 0, 0.1, "unwound")
	T.eq(rope.contacts, 0, "free of the pole")
	K.check_finite(rope)
end)

T.test("a sprint bends the rope round a bollard", function()
	local obs = RopeObstacles.from_solids({ K.pole("bollard", vector.zero, 0.1) })
	local rope = RopeSim.new()
	local hand = v(-2.5, 0, 0.5)
	local dog = v(2.5, 0, 0.5)
	RopeSim.reset(rope, dog, hand)
	local step = K.DOG_SPEED * K.DOG_TURBO * SimClock.DT
	for _ = 1, 50 do
		dog -= v(0, 0, step)
		RopeSim.step(rope, dog, hand, obs)
	end
	-- The rope started north (+z) of the bollard; wherever it crosses x = 0
	-- it must still pass north of it, wrapped round, not through.
	local crossings = 0
	for i = 1, N - 1 do
		local a = rope.points[i]
		local b = rope.points[i + 1]
		if (a.x < 0) ~= (b.x < 0) then
			local z = SimMath.lerpf(a.z, b.z, -a.x / (b.x - a.x))
			T.ok(z > 0.1, `crosses x = 0 north of the bollard (z {z})`)
			crossings += 1
		end
	end
	T.ok(crossings >= 1, "the rope spans the bollard")
	K.check_finite(rope)
end)

T.test("poles grip, snags let go at the cap", function()
	T.ok(RopeSim.pole_slip(1) <= 0.25, "a pole grips at rest")
	T.ok(RopeSim.pole_slip(1) < RopeSim.snag_slip(1), "harder than a snag")
	T.ok(RopeSim.snag_slip(Tuning.STRETCH_CAP) >= 0.95, "a snag lets go at the cap")
	T.near(RopeSim.pole_slip(3), 1, 1e-9, "a pole slips when hauled hard")
end)

T.test("slack hangs instead of coiling", function()
	local rope = RopeSim.new()
	local dog = v(-1, 0, 0)
	RopeSim.reset(rope, v(2, 0, 0), HAND)
	local none = RopeObstacles.from_solids({})
	for _ = 1, 240 do
		RopeSim.step(rope, dog, HAND, none)
	end
	local widest = 0
	for _, p in rope.points do
		widest = math.max(widest, math.abs(p.z))
	end
	T.ok(widest < 0.1, `no sideways coils ({widest} m)`)
	T.ok(rope.stretch < 1, "slack")
end)

T.test("a hard pull holds a coil without cutting through", function()
	local obs = RopeObstacles.from_solids({ K.pole("lamp", vector.zero, 0.08) })
	local rope = RopeSim.new()
	RopeSim.reset(rope, on_circle(PI * 0.5), HAND)
	local before = K.turns_round(rope, 0, 0)
	-- Nearly two laps, ending due east, so pulling east moves her straight away.
	local dog = run_round(rope, obs, PI * 0.5, 2 * TAU - PI * 0.5, 5)
	local wound = K.turns_round(rope, 0, 0)
	T.ok(wound - before > 1.6, `wound nearly twice ({wound - before})`)
	for _ = 1, math.round(10 * SimClock.HZ) do
		dog += v(K.DOG_SPEED * SimClock.DT, 0, 0)
		RopeSim.step(rope, dog, HAND, obs)
		local fix = RopeSim.cap(rope, 1, STILL_HAND)
		dog += fix
	end
	T.near(K.turns_round(rope, 0, 0), wound, 0.1, "the coil holds")
	T.ok(rope.stretch <= Tuning.STRETCH_CAP + 0.02, `held at the cap ({rope.stretch})`)
	T.ok(dog.x < Tuning.REST * Tuning.STRETCH_CAP, `the dog is held (x {dog.x})`)
	K.check_clear_of(rope, 0, 0, 0.08)
	K.check_finite(rope)
end)

T.test("the cap splits by inverse mass", function()
	local rope = RopeSim.new()
	local dog = v(4, 0, 0)
	RopeSim.reset(rope, dog, HAND)
	RopeSim.step(rope, dog, HAND, RopeObstacles.from_solids({}))
	local over = rope.length - rope.rest * Tuning.STRETCH_CAP
	local fd, fh = RopeSim.cap(rope, 1, 4)
	T.near(vector.magnitude(fd), over * 0.8, over * 0.01, "the dog moves four fifths")
	T.near(vector.magnitude(fh), over * 0.2, over * 0.01, "the hand one fifth")
	T.ok(fd.x < 0 and fh.x > 0, "towards each other")
end)

T.test("an end reaches only as far as the point it aims at", function()
	local rope = RopeSim.new()
	local dog = v(4, 0, 0)
	RopeSim.reset(rope, dog, HAND)
	RopeSim.step(rope, dog, HAND, RopeObstacles.from_solids({}))
	local aim = vector.magnitude(rope.points[RopeEnds.TANGENT_RUN + 1] - rope.points[1])
	T.near(RopeEnds.reach(rope, 1), aim, 1e-9, "the dog reaches her aim point")
	rope.touch[2] = 1
	T.near(
		RopeEnds.reach(rope, 1),
		vector.magnitude(rope.points[2] - rope.points[1]),
		1e-9,
		"one segment when the rope touches right at her end"
	)
end)

T.test("a rope the cap could not bring in lets go of a pole", function()
	local obs = RopeObstacles.from_solids({ K.pole("lamp", vector.zero, 0.08) })
	local r = 0.08 + Tuning.CLEARANCE
	local kept = {}
	for _, let_go in { false, true } do
		local rope = RopeSim.new()
		RopeSim.reset(rope, v(2, 0, 0), HAND)
		RopeSim.step(rope, v(2, 0, 0), HAND, obs)
		rope.prev[3] = v(r, 0.2, 0)
		rope.points[3] = v(0, 0.2, r)
		rope.touch[3] = 1
		rope.stretch = 1
		rope.let_go = let_go
		RopeSim.stick_slip(rope)
		table.insert(kept, SimMath.atan2(rope.points[3].z, rope.points[3].x) / (PI * 0.5))
		T.ok(not rope.let_go, "let_go lasts one step")
	end
	T.ok(kept[1] < 0.5, `a pole grips (kept {kept[1]} of the move)`)
	T.near(kept[2], 1, 1e-6, "and lets go when the cap could not hold")
end)

T.test("a side-pushed point ends outside the pole", function()
	local c = vector.create(1, 2, 0)
	local out = RopeObstacles.outside_pole(v(1.03, 0.5, 2.01), c, 0.135, 1.085)
	T.near(math.sqrt((out.x - c.x) ^ 2 + (out.z - c.y) ^ 2), 0.135, 1e-6, "moved out to the pole")
	T.near(out.y, 0.5, 1e-6, "at its height")
	local over = RopeObstacles.outside_pole(v(1.03, 1.2, 2.01), c, 0.135, 1.085)
	T.ok(over == v(1.03, 1.2, 2.01), "above its top it stays")
end)

T.test("state covers every field", function()
	local function fresh()
		local r = RopeSim.new()
		RopeSim.reset(r, vector.zero, HAND)
		return r
	end
	local base = RopeSim.state(fresh())
	T.eq(RopeSim.state(fresh()), base, "same rope, same bytes")
	local changes = {
		points = function(r)
			r.points[6] += v(0, 0, 0.001)
		end,
		prev = function(r)
			r.prev[6] += v(0.001, 0, 0)
		end,
		touch = function(r)
			r.touch[6] = 3
		end,
		grounded = function(r)
			r.grounded[6] = 1
		end,
		rest = function(r)
			r.rest += 0.1
		end,
		free_slip = function(r)
			r.free_slip = 0.5
		end,
		whirl = function(r)
			r.whirl = true
		end,
		let_go = function(r)
			r.let_go = true
		end,
		heave = function(r)
			r.heave = 0.5
		end,
		lift = function(r)
			r.lift = 0.5
		end,
	}
	for field, change in changes do
		local r = fresh()
		change(r)
		T.ok(RopeSim.state(r) ~= base, `{field} is in the state`)
	end
end)

return T
