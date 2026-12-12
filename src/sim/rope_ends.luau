--!strict
--!native
-- Where the rope leaves each end, and the stretch cap's moves along those
-- directions (PoLR 2 docs/specs/rope.md, The stretch cap). Read by the tug,
-- the whirl and the world after a rope step. Ported from PoLR 2
-- sim/rope_ends.gd. End 1 is the dog, end 2 the hand.
local T = require("./rope_tuning")
local Types = require("./rope_types")

type Rope = Types.Rope

local TANGENT_RUN = 3 -- segments an end tangent looks along
-- The stretch cap moves bodies on the ground plane; a steep end needs a
-- longer move to take out its overshoot, up to this many times longer.
local CAP_STEEP_MAX = 4.0
-- A point this close to the human's body surface is wrapped round it: the
-- hand end's direction starts past it.
local BODY_WRAP_PAD = 0.02 -- m

local RopeEnds = {
	TANGENT_RUN = TANGENT_RUN,
	CAP_STEEP_MAX = CAP_STEEP_MAX,
	BODY_WRAP_PAD = BODY_WRAP_PAD,
}

-- The point an end's direction aims at: TANGENT_RUN segments along, or one
-- when the rope touches something right at that end.
local function aim(rope: Rope, from: number, dir: number): number
	for k = 1, TANGENT_RUN do
		if rope.touch[from + dir * k] > 0 then
			return from + dir
		end
	end
	return from + dir * TANGENT_RUN
end

local function tangent(rope: Rope, from: number, dir: number): vector
	local pts = rope.points
	local j = aim(rope, from, dir)
	local v = pts[j] - pts[from]
	if vector.magnitude(v) <= 1e-4 then
		v = pts[from + dir] - pts[from]
	end
	local len = vector.magnitude(v)
	return if len > 1e-9 then v / len else vector.zero
end

-- The first point from the hand that is not wrapped round its own body (N,
-- the hand itself, when nothing is).
function RopeEnds.hand_leave(rope: Rope): number
	local n = T.N
	local body = rope.hand_body
	if body.w < 0 or #rope.points ~= n then
		return n
	end
	local wrap_r = body.w + T.CLEARANCE + BODY_WRAP_PAD
	local k = n - 1
	while k > TANGENT_RUN + 1 do
		local p = rope.points[k]
		local dx = p.x - body.x
		local dz = p.z - body.z
		if p.y >= body.y + T.CLEARANCE or dx * dx + dz * dz >= wrap_r * wrap_r then
			break
		end
		k -= 1
	end
	return if k == n - 1 then n else k
end

-- Unit directions along the rope at each end: from the dog, from the hand.
-- One segment only when the rope touches something right at that end. Where
-- the rope wraps round the human's own body the hand's direction is where it
-- leaves the body.
function RopeEnds.of(rope: Rope): (vector, vector)
	return tangent(rope, 1, 1), tangent(rope, RopeEnds.hand_leave(rope), -1)
end

-- How far the rope is past STRETCH_CAP times its reel, 0 within it.
function RopeEnds.over_cap(rope: Rope): number
	return math.max(0, rope.length - rope.rest * T.STRETCH_CAP)
end

-- The dog's share of the cap's move, by inverse mass.
function RopeEnds.cap_share(dog_mass: number, human_mass: number): number
	local inv_d = 1 / dog_mass
	local inv_h = 1 / human_mass
	return inv_d / (inv_d + inv_h)
end

-- A move on the ground plane along the end tangent t that shortens the rope
-- by about `by`: the flat part scaled by 1 / |t.xz|^2, at most CAP_STEEP_MAX.
function RopeEnds.cap_move(t: vector, by: number): vector
	local flat = vector.create(t.x, 0, t.z)
	local h2 = math.max(vector.dot(flat, flat), 1 / CAP_STEEP_MAX)
	return flat * (by / h2)
end

-- The move for one end (1 the dog, 2 the hand) that takes `by` off the rope.
function RopeEnds.cap_end(rope: Rope, which: number, by: number): vector
	local d, h = RopeEnds.of(rope)
	return RopeEnds.cap_move(if which == 1 then d else h, by)
end

-- Moves that bring the rope back to STRETCH_CAP times its reel, split by
-- inverse mass: for the dog, for the hand. Zero when within it.
function RopeEnds.cap(rope: Rope, dog_mass: number, human_mass: number): (vector, vector)
	local over = RopeEnds.over_cap(rope)
	if over <= 0 then
		return vector.zero, vector.zero
	end
	local share = RopeEnds.cap_share(dog_mass, human_mass)
	local d, h = RopeEnds.of(rope)
	return RopeEnds.cap_move(d, over * share), RopeEnds.cap_move(h, over * (1 - share))
end

-- How much moving one end (1 the dog, 2 the hand) along its direction can
-- take off the rope this step: the distance to the point the direction aims
-- at. A longer move runs past that point and folds the rope instead.
function RopeEnds.reach(rope: Rope, which: number): number
	local from = if which == 1 then 1 else RopeEnds.hand_leave(rope)
	local dir = if which == 1 then 1 else -1
	local j = aim(rope, from, dir)
	return vector.magnitude(rope.points[j] - rope.points[from])
end

return RopeEnds
