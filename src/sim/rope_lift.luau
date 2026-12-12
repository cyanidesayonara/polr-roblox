--!strict
-- A leash pulled the same way from both ends round a low snag box (a chair,
-- a table, a bench) has nothing to slide off by. A determined pull, the dog
-- straining at a hard tension, held HEAVE_TIME while the rope turns
-- CAUGHT_TURN or more round a low snag box, lifts it over every low snag box
-- for LIFT_TIME. A leash that only brushes a row of chairs keeps their grip.
-- Ported from PoLR 2 sim/rope_lift.gd.
local RopeObstacles = require("./rope_obstacles")
local SimClock = require("./sim_clock")
local SimMath = require("./sim_math")
local T = require("./rope_tuning")
local Types = require("./rope_types")

type Rope = Types.Rope
type Obs = RopeObstacles.RopeObstacles

local RopeLift = {
	HEAVE_TIME = 0.8, -- s
	LIFT_TIME = 0.6, -- s
	-- A snag box is low when its top is at most this far above the rope's
	-- higher end.
	LIFT_OVER = 0.1, -- m
	-- How far the rope winds round one low snag box to be caught on it: past
	-- a quarter turn both ends pull on the same side of it.
	CAUGHT_TURN = SimMath.TAU / 4,
}

local function low_snag(obs: Obs, o: number, top: number): boolean
	return obs.grip[o] == RopeObstacles.Grip.SNAG
		and not RopeObstacles.is_pole(obs, o)
		and not RopeObstacles.is_bar(obs, o)
		and obs.top[o] <= top
end

-- The most the rope winds (rad, unsigned) round any one low snag box.
function RopeLift.caught_turn(rope: Rope, obs: Obs): number
	local n = #rope.points
	if n < 3 then
		return 0
	end
	local top = math.max(rope.points[1].y, rope.points[n].y) + RopeLift.LIFT_OVER
	local wound: { [number]: number } = {}
	for i = 2, n - 1 do
		local o = rope.touch[i]
		if o <= 0 or not low_snag(obs, o, top) then
			continue
		end
		local c = obs.center[o]
		local p = rope.points[i]
		local q = rope.points[i + 1]
		local qx = q.x - c.x
		local qz = q.z - c.y
		local near = math.sqrt(qx * qx + qz * qz) < obs.reach[o] + T.COIL_NEAR
		local turn = 0
		if rope.touch[i + 1] == o or (i + 1 < n and near) then
			turn = SimMath.turn(p.x - c.x, p.z - c.y, qx, qz)
		end
		wound[o] = (wound[o] or 0) + turn
	end
	local most = 0
	for _, w in wound do
		most = math.max(most, math.abs(w))
	end
	return most
end

-- Once a step, after the stretch cap: `pulling` is a determined pull this
-- step. Letting up or coming free starts the heave again.
function RopeLift.step(rope: Rope, obs: Obs, pulling: boolean)
	if rope.lift > 0 then
		rope.lift = math.max(0, rope.lift - SimClock.DT)
		rope.heave = 0
		return
	end
	if pulling and RopeLift.caught_turn(rope, obs) >= RopeLift.CAUGHT_TURN then
		rope.heave += SimClock.DT
		if rope.heave >= RopeLift.HEAVE_TIME then
			rope.heave = 0
			rope.lift = RopeLift.LIFT_TIME
		end
	else
		rope.heave = 0
	end
end

-- The highest top a snag box may have for the rope to ride over it this
-- step, between the collar d and the hand h; -inf when not lifted.
function RopeLift.ride_top(rope: Rope, d: vector, h: vector): number
	return if rope.lift > 0 then math.max(d.y, h.y) + RopeLift.LIFT_OVER else -math.huge
end

return RopeLift
