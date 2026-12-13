--!strict
-- Leash on leash, two ropes alone (RopeCross, BACKLOG item 6b, ported from
-- PoLR 2 tests/unit/test_rope_cross.gd): a slack leash over a taut one
-- drapes on it, pulled down it drags the other instead of passing through,
-- grips like a pole, lets go when lifted, and lives in SimWorld.state.
local RopeCross = require("../../src/sim/rope_cross")
local RopeObstacles = require("../../src/sim/rope_obstacles")
local RopeSim = require("../../src/sim/rope_sim")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")

local STEPS = 600
local B0 = vector.create(0, 2.8, -2.48)
local B1 = vector.create(0, 2.8, 2.48)
local A_HALF = 1.5 -- m
local A_Y = 2.85 -- m
local CARRY = 1.0 -- m along B
local CARRY_STEPS = 180

local function make_ropes(): { RopeSim.Rope }
	local a = RopeSim.new()
	local b = RopeSim.new()
	RopeSim.reset(a, vector.create(-A_HALF, A_Y, 0), vector.create(A_HALF, A_Y, 0))
	RopeSim.reset(b, B0, B1)
	return { a, b }
end

local function step_both(ropes: { RopeSim.Rope }, cross: RopeCross.RopeCross?, n: number, y: number)
	local obs = RopeObstacles.from_solids({})
	local a0 = vector.create(-A_HALF, y, 0)
	local a1 = vector.create(A_HALF, y, 0)
	for _ = 1, n do
		RopeSim.step(ropes[1], a0, a1, obs)
		RopeSim.step(ropes[2], B0, B1, obs)
		if cross then
			RopeCross.step(cross, ropes)
		end
	end
end

local function meeting(ropes: { RopeSim.Rope }): (vector, vector)
	local pa = ropes[1].points[1]
	for _, p in ropes[1].points do
		if math.abs(p.x) < math.abs(pa.x) then
			pa = p
		end
	end
	local pb = ropes[2].points[1]
	for _, p in ropes[2].points do
		if math.abs(p.z) < math.abs(pb.z) then
			pb = p
		end
	end
	return pa, pb
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

T.test("closest points of two crossing segments", function()
	local u, v = RopeCross.closest(
		vector.create(-1, 0, 0),
		vector.create(1, 0, 0),
		vector.create(0, 1, -1),
		vector.create(0, 1, 1)
	)
	T.near(u, 0.5, 1e-6, "the middle of the first")
	T.near(v, 0.5, 1e-6, "the middle of the second")
end)

T.test("a slack leash drapes over a taut one", function()
	local ropes = make_ropes()
	local cross = RopeCross.new(2)
	step_both(ropes, cross, STEPS, A_Y)
	local pa, pb = meeting(ropes)
	T.ok(pa.y > pb.y, `A rests on top of B ({pa.y} over {pb.y})`)
	T.ok(pa.y - pb.y < 0.12, `touching ({pa.y - pb.y} apart)`)
	local lowest = math.huge
	for _, p in ropes[1].points do
		lowest = math.min(lowest, p.y)
	end
	T.ok(lowest < pb.y - 0.3, `its arms hang down either side (lowest {lowest})`)
	T.ok(ropes[1].crossing > 0 and ropes[2].crossing > 0, "each knows the other is near")
	T.eq(RopeCross.crossed_with(cross, 2, 1), 1, "pair 1 crossed with 1 other")
	T.eq(cross.slips, 0, "nothing passed through")
end)

T.test("pulled down it drags the other instead of passing through", function()
	local ropes = make_ropes()
	local cross = RopeCross.new(2)
	step_both(ropes, cross, STEPS, A_Y)
	local _, pb_before = meeting(ropes)
	for k = 1, 240 do
		step_both(ropes, cross, 1, lerp(A_Y, B0.y - 1.5, k / 240))
	end
	step_both(ropes, cross, STEPS, B0.y - 1.5)
	local pa, pb = meeting(ropes)
	T.ok(pa.y > pb.y, `A still on top of B ({pa.y} over {pb.y})`)
	T.ok(pa.y > B0.y - 1.0, `A hangs over B, its ends 1.5 m below ({pa.y})`)
	T.ok(pb.y < pb_before.y - 0.03, `B dragged down ({pb.y} from {pb_before.y})`)
	T.eq(cross.slips, 0, "nothing passed through")
end)

local function carried(grip: boolean): number
	local ropes = make_ropes()
	local cross = RopeCross.new(2)
	cross.grip = grip
	step_both(ropes, cross, STEPS, A_Y)
	local obs = RopeObstacles.from_solids({})
	for k = 1, CARRY_STEPS + STEPS do
		local z = CARRY * math.min(1, k / CARRY_STEPS)
		RopeSim.step(ropes[1], vector.create(-A_HALF, A_Y, z), vector.create(A_HALF, A_Y, z), obs)
		RopeSim.step(ropes[2], B0, B1, obs)
		RopeCross.step(cross, ropes)
	end
	local pa = meeting(ropes)
	return pa.z
end

T.test("a crossing grips like a pole", function()
	local gripped = carried(true)
	local slid = carried(false)
	T.ok(slid > 0.4, `without grip the crossing slides after A's ends ({slid} m)`)
	T.ok(gripped < 0.25, `with grip it holds near where it was ({gripped} m)`)
end)

T.test("a taut crossing slips", function()
	local slack = RopeCross.slip_of(1.0, 1.0, false)
	local taut = RopeCross.slip_of(1.0, 1.15, false)
	T.near(slack, RopeSim.pole_slip(1.0), 1e-9, "slack: a pole's grip")
	T.near(taut, RopeSim.pole_slip(1.15), 1e-9, "the tauter one rules")
	T.eq(RopeCross.slip_of(1.0, 1.0, true), 1.0, "in free slip or a whirl, no grip")
end)

T.test("lifted away it lets go", function()
	local ropes = make_ropes()
	local cross = RopeCross.new(2)
	step_both(ropes, cross, STEPS, A_Y)
	for k = 1, 120 do
		step_both(ropes, cross, 1, lerp(A_Y, A_Y + 4.0, k / 120))
	end
	step_both(ropes, cross, STEPS, A_Y + 4.0)
	T.eq(ropes[1].crossing, 0, "A free again")
	T.eq(ropes[2].crossing, 0, "B free again")
	local _, pb = meeting(ropes)
	T.ok(pb.y > B0.y - 0.6, "B hangs on its own again")
	T.eq(cross.slips, 0, "nothing passed through")
end)

T.test("without the cross it falls through", function()
	local ropes = make_ropes()
	local obs = RopeObstacles.from_solids({})
	for _ = 1, STEPS do
		ropes[1].crossing = 1
		RopeSim.step(ropes[1], vector.create(-A_HALF, A_Y, 0), vector.create(A_HALF, A_Y, 0), obs)
		RopeSim.step(ropes[2], B0, B1, obs)
	end
	local pa, pb = meeting(ropes)
	T.ok(pa.y < pb.y, "with nothing between them A sags through B: the drape is the cross")
end)

T.test("the cross is in the world state and loads back cleanly", function()
	local lay = Street.layout(Street.STREET)
	local w1 = SimWorld.new(2, lay)
	local w2 = SimWorld.new(2, lay)
	T.ok(SimWorld.state(w1) == SimWorld.state(w2), "same worlds, same state")
	local c2 = w2.cross :: RopeCross.RopeCross
	c2.sides[1][1] = 1
	c2.held[1] = 3
	T.ok(SimWorld.state(w1) ~= SimWorld.state(w2), "a remembered side changes state")
	SimWorld.load(w1, SimWorld.state(w2))
	T.ok(SimWorld.state(w1) == SimWorld.state(w2), "load restores cross state exactly")
end)

return T
