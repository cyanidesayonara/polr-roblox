--!strict
-- The rope with height: sag, the ground, a kerb, over and round a bollard,
-- across a bench. Ported from PoLR 2 tests/unit/test_rope_height.gd.
local K = require("../lib/rope_kit")
local RopeObstacles = require("../../src/sim/rope_obstacles")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimMath = require("../../src/sim/sim_math")
local T = require("../lib/t")
local Tuning = require("../../src/sim/rope_tuning")

local v = K.v
local N = Tuning.N
local CLEARANCE = Tuning.CLEARANCE
local SIDEWALK_TOP = 0.15
local COLLAR = 0.35 -- m, DogSim.COLLAR_HEIGHT on flat ground
local HAND_Y = 0.9 -- m, HumanSim.HAND_HEIGHT on flat ground
local SETTLE = 360 -- ticks, 3 s
local STILL = 0.001 -- m a step: a point moving less is at rest
local KERB_REACH = 0.25 -- m, about a segment
local UP = v(0, 1, 0)

local function street()
	return RopeObstacles.from_solids({
		K.ground("road", v(0, 0, 0), v(10, 0, 10)),
		K.ground("walk", v(5, SIDEWALK_TOP, 0), v(5, 0, 10)),
	})
end

local function run(rope, a: vector, b: vector, obs, ticks: number)
	for _ = 1, ticks do
		RopeSim.step(rope, a, b, obs)
	end
end

T.test("a slack rope sags between collar and hand and comes to rest", function()
	local rope = RopeSim.new()
	local dog = v(1.5, COLLAR, 0)
	local hand = v(-1.5, HAND_Y, 0)
	RopeSim.reset(rope, dog, hand)
	run(rope, dog, hand, RopeObstacles.from_solids({}), SETTLE)
	local mid = rope.points[math.floor(N * 0.5) + 1]
	local line_y = SimMath.lerpf(COLLAR, HAND_Y, 0.5)
	T.ok(mid.y < line_y - 0.15, `the middle sags ({line_y - mid.y} m under the chord)`)
	T.ok(mid.y > CLEARANCE, `and hangs above the floor ({mid.y} m)`)
	T.ok(K.fastest(rope) < STILL, `at rest (fastest {K.fastest(rope)} m a step)`)
	K.check_finite(rope)
end)

T.test("a rope with both ends on the floor lies on it", function()
	local rope = RopeSim.new()
	local dog = v(2, 0, 0)
	local hand = v(-2, 0, 0)
	RopeSim.reset(rope, dog + UP, hand + UP)
	run(rope, dog, hand, RopeObstacles.from_solids({}), SETTLE)
	for i = 2, N - 1 do
		local y = rope.points[i].y
		T.ok(
			y >= CLEARANCE - 1e-4 and y <= CLEARANCE + 0.01,
			`point {i} at {y} m, resting on the floor`
		)
	end
	T.eq(rope.contacts, 0, "the ground is not a contact")
end)

T.test("a rope over a kerb steps up onto the sidewalk", function()
	local obs = street()
	local rope = RopeSim.new()
	local dog = v(2, SIDEWALK_TOP, 0)
	local hand = v(-2, 0, 0)
	RopeSim.reset(rope, dog + UP, hand + UP)
	run(rope, dog, hand, obs, SETTLE)
	local on_walk, on_road = 0, 0
	for i = 2, N - 1 do
		local p = rope.points[i]
		local floor_y = if p.x > 0 then SIDEWALK_TOP else 0
		T.ok(p.y >= floor_y + CLEARANCE - 1e-4, `point {i} above its floor`)
		if p.x > 0.3 then
			on_walk += 1
			T.near(p.y, SIDEWALK_TOP + CLEARANCE, 0.01, `point {i} on the sidewalk`)
		elseif p.x < -0.3 then
			on_road += 1
			T.near(p.y, CLEARANCE, 0.01, `point {i} on the road`)
		end
	end
	T.ok(on_walk > 3 and on_road > 3, `both sides seen ({on_walk}, {on_road})`)
end)

T.test("a rope above a bollard passes over it and one below bends round", function()
	local obs = RopeObstacles.from_solids({ K.pole("bollard", vector.zero, 0.1, 0.9) })
	local high = RopeSim.new()
	local a = v(-1.5, 1.5, 0)
	local b = v(1.5, 1.5, 0)
	RopeSim.reset(high, a, b)
	run(high, a, b, obs, SETTLE)
	T.eq(high.contacts, 0, "a rope above the top touches nothing")
	local crosses = false
	for i = 1, N - 1 do
		if math.sign(high.points[i].x) ~= math.sign(high.points[i + 1].x) then
			crosses = true
		end
	end
	T.ok(crosses, "and crosses the bollard")
	local over = math.huge
	for _, p in high.points do
		if math.abs(p.x) < 0.2 then
			over = math.min(over, p.y)
		end
	end
	T.ok(over < 1.4 and over > 0.9, `sagging over it, above its top ({over} m)`)
	local low = RopeSim.new()
	a = v(-2.9, COLLAR, 0)
	b = v(2.9, COLLAR, 0)
	RopeSim.reset(low, a, b)
	run(low, a, b, obs, SETTLE)
	T.ok(low.contacts > 0, "a rope below the top touches it")
	local nearest = math.huge
	for _, p in low.points do
		if p.y < 0.9 then
			nearest = math.min(nearest, math.sqrt(p.x * p.x + p.z * p.z))
		end
	end
	T.ok(nearest >= 0.1 + CLEARANCE - 1e-3, `and stays outside it ({nearest} m)`)
end)

T.test("a slack rope dropped across a bench lies on it", function()
	local obs = RopeObstacles.from_solids({ K.box("bench", v(0, 0.425, 0), v(0.9, 0.425, 0.3)) })
	local rope = RopeSim.new()
	local a = v(0, 0, -2)
	local b = v(0, 0, 2)
	RopeSim.reset(rope, a + UP * 1.2, b + UP * 1.2)
	for i = 1, N do
		rope.points[i] = v(rope.points[i].x, 1.2, rope.points[i].z)
		rope.prev[i] = rope.points[i]
	end
	run(rope, a, b, obs, SETTLE)
	local on_top = 0
	for _, p in rope.points do
		if math.abs(p.z) < 0.25 then
			on_top += 1
			T.near(p.y, 0.85 + CLEARANCE, 0.02, "on the bench's top")
		end
	end
	T.ok(on_top >= 1, `a point over the bench ({on_top})`)
	T.ok(rope.contacts > 0, "the bench is touched, so it grips")
end)

T.test("a rope dragged over a kerb stays on the ground", function()
	local obs = street()
	local rope = RopeSim.new()
	local dog = v(-1, 0, -1.5)
	local hand = v(-1, 0, 1.5)
	RopeSim.reset(rope, dog, hand)
	run(rope, dog, hand, obs, SETTLE)
	local highest = 0
	local function above_floor(p: vector): number
		return p.y - (if p.x > -KERB_REACH then SIDEWALK_TOP else 0)
	end
	for _ = 1, math.round(2 * SimClock.HZ) do
		local x = dog.x + 1.4 * SimClock.DT
		local f = if x > 0 then SIDEWALK_TOP else 0
		dog = v(x, f, dog.z)
		hand = v(x, f, hand.z)
		RopeSim.step(rope, dog, hand, obs)
		for i = 2, N - 1 do
			highest = math.max(highest, above_floor(rope.points[i]))
		end
	end
	T.ok(dog.x > 1, "the rope crossed the kerb")
	T.ok(highest < 0.15, `at most {highest} m above its floor`)
	run(rope, dog, hand, obs, SimClock.HZ)
	local after = 0
	for i = 2, N - 1 do
		after = math.max(after, above_floor(rope.points[i]))
	end
	T.ok(after < 0.05, `back on the ground a second later ({after} m)`)
end)

T.test("a rope dropped over a thin pole stays on its top", function()
	local obs = RopeObstacles.from_solids({ K.pole("bollard", vector.zero, 0.1, 0.9) })
	local rope = RopeSim.new()
	local apex = v(0, 0.9 + CLEARANCE + 0.01, 0)
	local a = v(-2.3, 0, 0)
	local b = v(2.3, 0, 0)
	RopeSim.reset(rope, a, b)
	for i = 1, N do
		local t = (i - 1) / (N - 1)
		local p = if t < 0.5 then a + (apex - a) * (t * 2) else apex + (b - apex) * (t * 2 - 1)
		rope.points[i] = p
		rope.prev[i] = p
	end
	run(rope, a, b, obs, SETTLE)
	local on_top = 0
	for _, p in rope.points do
		if math.sqrt(p.x * p.x + p.z * p.z) < 0.1 + CLEARANCE and p.y > 0.9 then
			on_top += 1
		end
	end
	T.ok(on_top >= 1, `a point still on the top after 3 s ({on_top})`)
	T.ok(rope.contacts > 0, "touching the bollard")
end)

T.test("the cap takes out the overshoot when the end is steep", function()
	local rope = RopeSim.new()
	local dog = vector.zero
	local hand = v(5.2, 3, 0) -- 30 degrees up, past the cap
	RopeSim.reset(rope, dog, hand)
	RopeSim.step(rope, dog, hand, RopeObstacles.from_solids({}))
	local over = rope.length - rope.rest * Tuning.STRETCH_CAP
	T.ok(over > 0, `past the cap ({over})`)
	local fd = RopeSim.cap(rope, 1, 4)
	T.near(fd.y, 0, 1e-9, "on the ground plane")
	local end_d = RopeSim.ends(rope)
	T.near(
		vector.dot(fd, end_d),
		over * 0.8,
		over * 0.05,
		"the dog's share of the overshoot, along the rope"
	)
end)

T.test("a point snagged round a box corner stays outside it", function()
	local obs =
		RopeObstacles.from_solids({ K.box("cafe_chair", v(0, 0.425, 0), v(0.225, 0.425, 0.225)) })
	local rope = RopeSim.new()
	local dog = v(-1.5, 0.5, 0)
	local hand = v(1.5, 0.5, -1.5)
	RopeSim.reset(rope, dog, hand)
	RopeSim.step(rope, dog, hand, obs)
	-- Last step on the west face, this step on the north face: keeping a
	-- snag's share of the move cuts the corner.
	local face = 0.225 + CLEARANCE
	rope.prev[3] = v(-face, 0.5, -0.12)
	rope.points[3] = v(-0.12, 0.5, -face)
	rope.touch[3] = 1
	rope.stretch = 1
	RopeSim.stick_slip(rope)
	local p = rope.points[3]
	local d = RopeObstacles.distance(obs, 1, vector.create(p.x, p.z, 0))
	T.ok(d >= CLEARANCE - 1e-6, `the point stays outside ({d} m)`)
end)

return T
