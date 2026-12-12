--!strict
-- Horizontal bars, body clearance and the regression guards PoLR 2's soak
-- found. Ported from PoLR 2 tests/unit/test_rope_bars.gd; its state-hash
-- pins are Godot bytes and are not carried over.
local K = require("../lib/rope_kit")
local RopeObstacles = require("../../src/sim/rope_obstacles")
local RopePoints = require("../../src/sim/rope_points")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimMath = require("../../src/sim/sim_math")
local Solid = require("../../src/sim/solid")
local T = require("../lib/t")
local Tuning = require("../../src/sim/rope_tuning")

local v = K.v
local N = Tuning.N
local CLEARANCE = Tuning.CLEARANCE
local BAR_Y = 0.9 -- m, handrail top
local BAR_R = 0.04 -- m, handrail radius
local SETTLE = 360
local STILL = 0.001
local HUMAN_R = 0.28
local DOG_R = 0.22
local NONE = RopeObstacles.from_solids({})

local function body(x: number, top: number, z: number, r: number): RopePoints.Body
	return { x = x, y = top, z = z, w = r }
end

local function rail(ax: number, bx: number, top_y: number?)
	return RopeObstacles.from_solids({ K.bar("rail", ax, 0, bx, 0, top_y or BAR_Y, BAR_R) })
end

local function lift_interior(rope, y: number)
	for i = 2, N - 1 do
		local p = rope.points[i]
		rope.points[i] = v(p.x, y, p.z)
		rope.prev[i] = rope.points[i]
	end
end

T.test("a slack rope dropped across a handrail rests on it", function()
	local obs = rail(-2, 2)
	local rope = RopeSim.new()
	local a = v(0, 0.35, -2.1)
	local b = v(0, 0.35, 2.1)
	RopeSim.reset(rope, a, b)
	lift_interior(rope, 1.4)
	for _ = 1, SETTLE do
		RopeSim.step(rope, a, b, obs)
	end
	local highest, over = -math.huge, 0
	for _, p in rope.points do
		if math.abs(p.z) < 0.25 then
			over += 1
			highest = math.max(highest, p.y)
		end
	end
	T.ok(over >= 1, `at least one point spans the bar ({over})`)
	T.near(highest, BAR_Y + CLEARANCE, 0.03, "apex rests on top of the bar")
	T.ok(rope.contacts >= 1, `touches the bar ({rope.contacts})`)
	T.ok(K.fastest(rope) < STILL, `at rest ({K.fastest(rope)} m a step)`)
	K.check_finite(rope)
end)

T.test("a rope between low ends passes under a handrail", function()
	local obs = rail(-2, 2)
	local rope = RopeSim.new()
	local a = v(0, 0.35, -1.5)
	local b = v(0, 0.35, 1.5)
	RopeSim.reset(rope, a, b)
	for _ = 1, SETTLE do
		RopeSim.step(rope, a, b, obs)
	end
	for _, p in rope.points do
		T.ok(p.y < BAR_Y - BAR_R, `stays under the handrail (y {p.y})`)
	end
	T.eq(rope.contacts, 0, "passes cleanly under without touching")
end)

local function hook_under(obs)
	local rope = RopeSim.new()
	local a = v(0, 0.5, -2)
	local b = v(0, 0.5, 2)
	RopeSim.reset(rope, a, b)
	local up = v(0, 2.2 * SimClock.DT, 0)
	for _ = 1, 60 do
		a += up
		b += up
		RopeSim.step(rope, a, b, obs)
	end
	return rope, a, b
end

T.test("pulling fast across a handrail never tunnels through", function()
	local obs = rail(-2, 2)
	local rope = hook_under(obs)
	local under = 0
	for i = 1, N - 1 do
		local p = rope.points[i]
		local q = rope.points[i + 1]
		if (p.z < 0) ~= (q.z < 0) then
			local y = SimMath.lerpf(p.y, q.y, -p.z / (q.z - p.z))
			T.ok(y < BAR_Y - BAR_R, `crosses z = 0 underneath the bar (y {y})`)
			under += 1
		end
	end
	T.ok(under >= 1, "the rope spans the bar")
	T.ok(rope.contacts >= 1, "hooks the bar")
	K.check_finite(rope)
end)

T.test("pulling sideways past a handrail's end frees the rope", function()
	local obs = rail(-1, 1)
	local rope, a, b = hook_under(obs)
	T.ok(rope.contacts >= 1, "hooked under the bar first")
	local side = v(2 * SimClock.DT, 0, 0)
	for _ = 1, 180 do
		a += side
		b += side
		RopeSim.step(rope, a, b, obs)
	end
	T.eq(rope.contacts, 0, "slipped cleanly off the end")
end)

T.test("the rope clears a human body without counting it as a contact", function()
	local rope = RopeSim.new()
	local dog = v(-2.5, 0.35, -0.2)
	local hand = v(0.25, 0.9, 0.2)
	local bodies = { body(0, K.HUMAN_HEIGHT, 0, HUMAN_R) }
	RopeSim.reset(rope, dog, hand)
	for _ = 1, SETTLE do
		RopeSim.step(rope, dog, hand, NONE, bodies)
	end
	local nearest = math.huge
	for i = 2, N - 1 do
		local p = rope.points[i]
		if p.y < K.HUMAN_HEIGHT then
			nearest = math.min(nearest, math.sqrt(p.x * p.x + p.z * p.z))
		end
	end
	T.ok(nearest >= HUMAN_R + CLEARANCE - 0.01, `no point inside the torso ({nearest} m)`)
	T.eq(rope.contacts, 0, "a body is not an obstacle contact")
end)

T.test("a leash on the pavement slides under a person's feet, not a dog's", function()
	local floor_y = 0.15 + CLEARANCE
	local on_ground = v(0.1, floor_y, 0)
	local at_knee = v(0.1, floor_y + Tuning.FEET_GAP + 0.05, 0)
	local person = body(0, 0.15 + K.HUMAN_HEIGHT + CLEARANCE, 0, HUMAN_R + CLEARANCE)
	local dog = body(0, 0.15 + K.DOG_HEIGHT + CLEARANCE, 0, DOG_R + CLEARANCE)
	for _, case in
		{
			{ person, on_ground, false, "a person, on the ground" },
			{ person, at_knee, true, "a person, at the knee" },
			{ dog, on_ground, true, "the dog" },
		}
	do
		local b = case[1] :: RopePoints.Body
		local pushed = case[3] :: boolean
		local points = { v(-3, 1, 0), case[2] :: vector, v(3, 1, 0) }
		local bodies = RopePoints.new_bodies()
		bodies.x[1], bodies.top[1], bodies.z[1], bodies.r[1] = b.x, b.y, b.z, b.w
		RopePoints.push_bodies(points, { 0, 0, 0 }, { floor_y, floor_y, floor_y }, bodies, 0)
		local out = math.sqrt(points[2].x ^ 2 + points[2].z ^ 2)
		if pushed then
			T.ok(out >= b.w - 1e-6, `{case[4]}: pushed out to {out} m`)
		else
			T.near(out, 0.1, 1e-6, `{case[4]}: left under the feet`)
		end
	end
end)

T.test("the hand end points past a wrap round its own body", function()
	local dog = v(-2, 0.35, -1.4)
	local hand = v(0.25, 0.9, 0.2)
	local bodies = { body(0, K.HUMAN_HEIGHT, 0, HUMAN_R) }
	local to = vector.normalize(v(dog.x - hand.x, 0, dog.z - hand.z))
	local aim = {}
	for _, own in { 0, 1 } do
		local rope = RopeSim.new()
		RopeSim.reset(rope, dog, hand)
		for _ = 1, SETTLE do
			RopeSim.step(rope, dog, hand, NONE, bodies, 0, own)
		end
		local _, e = RopeSim.ends(rope)
		table.insert(aim, vector.dot(vector.normalize(v(e.x, 0, e.z)), to))
	end
	T.ok(aim[1] < 0.8, `the wrap itself turns away from the dog ({aim[1]})`)
	T.ok(aim[2] > 0.95, `the hand end points at the dog past the wrap ({aim[2]})`)
end)

T.test("the rope clears the dog's own body except the collar's neighbor", function()
	local rope = RopeSim.new()
	local dog = v(0, 0.35, 0)
	local hand = v(-2, 0.35, 0)
	local bodies = { body(0, K.DOG_HEIGHT, 0, DOG_R) }
	RopeSim.reset(rope, dog, hand)
	for i = 3, 5 do
		rope.points[i] = v(0.05, 0.25, 0.02 * (i - 1))
		rope.prev[i] = rope.points[i]
	end
	for _ = 1, 60 do
		RopeSim.step(rope, dog, hand, NONE, bodies, 1)
	end
	for i = 3, N - 1 do
		local p = rope.points[i]
		if p.y < K.DOG_HEIGHT + CLEARANCE - 0.01 then
			local d = math.sqrt(p.x * p.x + p.z * p.z)
			T.ok(d >= DOG_R + CLEARANCE - 0.01, `point {i} clears the dog (d {d} m, y {p.y})`)
		end
	end
	T.eq(rope.contacts, 0, "the dog's body is not a contact")
end)

T.test("a yawed box pushes the rope outside its rotated footprint", function()
	local box = K.box("bench", v(0, 0.6, 0), v(1, 0.6, 0.3), "snag", SimMath.PI * 0.25)
	local obs = RopeObstacles.from_solids({ box })
	local rope = RopeSim.new()
	local a = v(-2, 0.4, 0)
	local b = v(2, 0.4, 0)
	RopeSim.reset(rope, a, b)
	for _ = 1, 120 do
		RopeSim.step(rope, a, b, obs)
	end
	T.ok(rope.contacts >= 1, "touches the rotated box")
	for i = 2, N - 1 do
		local p = rope.points[i]
		if p.y < Solid.top(box) then
			local d = RopeObstacles.distance(obs, 1, vector.create(p.x, p.z, 0))
			T.ok(d >= CLEARANCE - 0.01, `point {i} outside the rotated box (d {d} m)`)
		end
	end
end)

T.test("a thin pole holds the rope on its side by side memory", function()
	-- Diameter plus clearance is under a segment: the point push alone cannot
	-- stop a fast pull from tunneling; side memory must hold it.
	local obs = RopeObstacles.from_solids({ K.pole("sign", vector.zero, 0.04, 3) })
	local rope = RopeSim.new()
	local hand = v(-2, 0.5, 0.4)
	local dog = v(2, 0.5, 0.4)
	RopeSim.reset(rope, dog, hand)
	local step = v(0, 0, K.DOG_SPEED * K.DOG_TURBO * SimClock.DT)
	for _ = 1, 50 do
		dog -= step
		RopeSim.step(rope, dog, hand, obs)
	end
	local crossings = 0
	for i = 1, N - 1 do
		local p = rope.points[i]
		local q = rope.points[i + 1]
		if (p.x < 0) ~= (q.x < 0) then
			local z = SimMath.lerpf(p.z, q.z, -p.x / (q.x - p.x))
			T.ok(z > 0.04, `crosses x = 0 on the starting side (z {z})`)
			crossings += 1
		end
	end
	T.ok(crossings >= 1, "the rope spans the thin pole")
end)

T.test("a yawed wrap bar pushes cleanly without a rotation bug", function()
	local obs = RopeObstacles.from_solids({
		K.bar("wrap_rail", -1.5, -1.5, 1.5, 1.5, BAR_Y, BAR_R, "wrap"),
	})
	local rope = RopeSim.new()
	local a = v(-1.4, 0.35, 1.4)
	local b = v(1.4, 0.35, -1.4)
	RopeSim.reset(rope, a, b)
	lift_interior(rope, 1.4)
	for _ = 1, SETTLE do
		RopeSim.step(rope, a, b, obs)
	end
	T.ok(rope.contacts >= 1, "touches the yawed wrap bar")
	T.near(rope.static_winding, 0, 1e-6, "bars add no bogus winding")
	local apex = -math.huge
	for _, p in rope.points do
		apex = math.max(apex, p.y)
	end
	T.ok(apex >= BAR_Y + CLEARANCE - 0.03, `stays on top of the yawed bar ({apex})`)
end)

T.test("hooked under a low bar, the rope never goes below the floor", function()
	local obs = rail(-2, 2, 0.12)
	local rope = RopeSim.new()
	local a = v(0, 0.05, -2)
	local b = v(0, 0.05, 2)
	RopeSim.reset(rope, a, b)
	local up = v(0, 1.5 * SimClock.DT, 0)
	for _ = 1, 60 do
		a += up
		b += up
		RopeSim.step(rope, a, b, obs)
	end
	for i = 2, N - 1 do
		T.ok(
			rope.points[i].y >= CLEARANCE - 1e-4,
			`point {i} stays above the floor (y {rope.points[i].y})`
		)
	end
end)

T.test("point 2 clears another pair's dog", function()
	local rope = RopeSim.new()
	local dog = v(0, 0.35, 0)
	local hand = v(2, 0.35, 0)
	local bodies = { body(0, K.DOG_HEIGHT, 0, DOG_R), body(0.22, K.DOG_HEIGHT, 0, DOG_R) }
	RopeSim.reset(rope, dog, hand)
	for _ = 1, 60 do
		RopeSim.step(rope, dog, hand, NONE, bodies, 1)
	end
	local p = rope.points[2]
	local clear_xz = math.sqrt((p.x - 0.22) ^ 2 + p.z ^ 2) >= DOG_R + CLEARANCE - 0.015
	local clear_y = p.y >= K.DOG_HEIGHT + CLEARANCE - 0.015
	T.ok(clear_xz or clear_y, `point 2 clears the other dog's body ({p})`)
end)

return T
