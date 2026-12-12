--!strict
-- Builders and checks shared by the rope tests: hand-made solids, the turns
-- a rope sweeps round a point, finiteness. Body sizes are PoLR 2's
-- DogSim and HumanSim values until those modules are ported.
local Kind = require("../../src/sim/kind")
local RopeSim = require("../../src/sim/rope_sim")
local SimMath = require("../../src/sim/sim_math")
local Solid = require("../../src/sim/solid")
local T = require("./t")
local Tuning = require("../../src/sim/rope_tuning")

local Kit = {
	DOG_SPEED = 4.85, -- m/s, PoLR 2 DogSim.SPEED
	DOG_TURBO = 1.7, -- DogSim.TURBO_MULT
	DOG_HEIGHT = 0.55, -- DogSim.HEIGHT
	HUMAN_HEIGHT = 1.75, -- HumanSim.HEIGHT
}

function Kit.v(x: number, y: number, z: number): vector
	return vector.create(x, y, z)
end

function Kit.pole(id: string, at: vector, radius: number, height: number?): Solid.Solid
	local h = height or 2
	local k = Kind.new(id, "pole", "wrap")
	return Solid.make(
		id,
		k,
		at + vector.create(0, h * 0.5, 0),
		vector.create(radius, h * 0.5, radius)
	)
end

function Kit.box(
	id: string,
	center: vector,
	half: vector,
	rope: Kind.Rope?,
	yaw: number?
): Solid.Solid
	local k = Kind.new(id, "box", rope or "snag")
	return Solid.make(id, k, center, half, yaw)
end

-- A ground slab whose top is at center.y.
function Kit.ground(id: string, center: vector, half: vector): Solid.Solid
	local k = Kind.new(id, "ground", "none", "walk_through")
	return Solid.make(
		id,
		k,
		center - vector.create(0, 0.05, 0),
		vector.create(half.x, 0.05, half.z)
	)
end

-- A bar along (ax, az) -> (bx, bz) whose top is at top_y.
function Kit.bar(
	id: string,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	top_y: number,
	radius: number,
	rope: Kind.Rope?
): Solid.Solid
	local k = Kind.new(id, "bar", rope or "slip")
	return Solid.along(
		id,
		k,
		vector.create(ax, az, 0),
		vector.create(bx, bz, 0),
		top_y - 2 * radius,
		vector.create(radius, radius, 0)
	)
end

-- Turns the rope sweeps round a point, seen from it, hand to dog: changes by
-- one for every lap the rope is wound, whatever its shape.
function Kit.turns_round(rope: RopeSim.Rope, cx: number, cz: number): number
	local total = 0
	local pts = rope.points
	for i = 1, #pts - 1 do
		local a = SimMath.atan2(pts[i].z - cz, pts[i].x - cx)
		local b = SimMath.atan2(pts[i + 1].z - cz, pts[i + 1].x - cx)
		total += SimMath.wrapf(b - a, -SimMath.PI, SimMath.PI)
	end
	return -total / SimMath.TAU
end

function Kit.check_finite(rope: RopeSim.Rope)
	for _, p in rope.points do
		if not (SimMath.is_finite(p.x) and SimMath.is_finite(p.y) and SimMath.is_finite(p.z)) then
			T.ok(false, "a point is not finite")
		end
	end
end

-- No point within radius + clearance of a pole's axis at (cx, cz).
function Kit.check_clear_of(rope: RopeSim.Rope, cx: number, cz: number, radius: number)
	local nearest = math.huge
	for _, p in rope.points do
		nearest = math.min(nearest, math.sqrt((p.x - cx) ^ 2 + (p.z - cz) ^ 2))
	end
	T.ok(nearest >= radius + Tuning.CLEARANCE - 1e-3, `no point inside the pole ({nearest} m)`)
end

function Kit.fastest(rope: RopeSim.Rope): number
	local fastest = 0
	for i = 1, #rope.points do
		fastest = math.max(fastest, vector.magnitude(rope.points[i] - rope.prev[i]))
	end
	return fastest
end

return Kit
