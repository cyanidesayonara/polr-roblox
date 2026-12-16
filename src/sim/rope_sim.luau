--!strict
--!native
-- The leash (PoLR 2 docs/specs/rope.md): a verlet chain whose points the
-- obstacles physically hold, so the rope the player sees is the constraint.
-- Wrapping works on XZ; height adds gravity, the floor and the tops of
-- things. No separate wrap bookkeeping: each segment remembers only which side
-- of a pole it was on last step. Ported from PoLR 2 sim/rope_sim.gd; its
-- tuning is in rope_tuning, unchanged.
--
-- Point 1 is the dog's collar, point N the human's hand. Obstacle ids are
-- 1-based; 0 is none.
local Geom2 = require("./geom2")
local RopeEnds = require("./rope_ends")
local RopeLift = require("./rope_lift")
local RopeNear = require("./rope_near")
local RopeObstacles = require("./rope_obstacles")
local RopePoints = require("./rope_points")
local RopeWire = require("./rope_wire")
local SimClock = require("./sim_clock")
local SimMath = require("./sim_math")
local T = require("./rope_tuning")
local Types = require("./rope_types")

export type Rope = Types.Rope
type Obs = RopeObstacles.RopeObstacles
type Body = RopePoints.Body

local N = T.N
local CLEARANCE = T.CLEARANCE
local PI = SimMath.PI
local TAU = SimMath.TAU
local Grip = RopeObstacles.Grip
local v2 = Geom2.v2
local NO_BODY: Body = table.freeze({ x = 0, y = 0, z = 0, w = -1 })

local RopeSim = {}

local function lerp3(a: vector, b: vector, t: number): vector
	return a + (b - a) * t
end

local function fill(t: { number }, v: number)
	for i = 1, N do
		t[i] = v
	end
end

function RopeSim.new(): Rope
	local rope: Rope = {
		points = {},
		prev = {},
		touch = {},
		grounded = {},
		rest = T.REST,
		free_slip = 0,
		whirl = false,
		let_go = false,
		heave = 0,
		lift = 0,
		length = 0,
		stretch = 1,
		taut = 0,
		winding = 0,
		human_end_winding = 0,
		contacts = 0,
		crossing = 0,
		static_winding = 0,
		nearest_pole = 0,
		nearest_pole_coil = 0,
		hand_body = NO_BODY,
		last = {},
		obs = nil,
		near = {},
		nb = RopeNear.new(),
		ground = {},
		floor = {},
		lifted = {},
		on_top = {},
		lift_top = -math.huge,
		bodies = RopePoints.new_bodies(),
		body_own = 0,
	}
	return rope
end

-- How much of a contact point's move round a pole it keeps.
function RopeSim.pole_slip(stretch: number): number
	return math.clamp(T.POLE_SLIP_MIN + (stretch - 1) * T.POLE_SLIP_RAMP, T.POLE_SLIP_MIN, 1)
end

-- How much of a contact point's move along a snag box it keeps.
function RopeSim.snag_slip(stretch: number): number
	local t = math.clamp((stretch - 1) / (T.STRETCH_CAP - 1), 0, 1)
	return T.SNAG_SLIP_MIN + (1 - T.SNAG_SLIP_MIN) * t
end

-- Signed turn (rad) at b between segments a-b and b-c; 0 if either is tiny.
local function turn_at(a: vector, b: vector, c: vector): number
	local ux = b.x - a.x
	local uz = b.z - a.z
	local vx = c.x - b.x
	local vz = c.z - b.z
	if math.sqrt(ux * ux + uz * uz) < 1e-4 or math.sqrt(vx * vx + vz * vz) < 1e-4 then
		return 0
	end
	return SimMath.turn(ux, uz, vx, vz)
end

-- Length, stretch and tautness: all stick-slip reads.
local function measure_length(rope: Rope)
	local pts = rope.points
	local span = 0
	for i = 1, N - 1 do
		span += vector.magnitude(pts[i + 1] - pts[i])
	end
	rope.length = span
	rope.stretch = span / rope.rest
	rope.taut = SimMath.smoothstep(T.TAUT_START, T.TAUT_END, rope.stretch)
end

-- Total turning (rad) along interior points within reach of a pole.
local function pole_winding(rope: Rope, obs: Obs, o: number): number
	local c = obs.center[o]
	local reach = obs.radius[o] + T.POLE_WINDING_REACH
	local pts = rope.points
	local total = 0
	for i = 2, N - 1 do
		local p = pts[i]
		local dx = p.x - c.x
		local dz = p.z - c.y
		if math.sqrt(dx * dx + dz * dz) >= reach then
			continue
		end
		total += turn_at(pts[i - 1], p, pts[i + 1])
	end
	return if math.abs(total) < T.POLE_WINDING_MIN then 0 else total
end

local function measure(rope: Rope)
	measure_length(rope)
	local pts = rope.points
	local wind = 0
	local end_wind = 0
	for i = 2, N - 1 do
		local turn = turn_at(pts[i - 1], pts[i], pts[i + 1])
		wind += turn
		if i >= N - T.END_SEGMENTS then
			end_wind += turn
		end
	end
	rope.winding = wind / TAU
	rope.human_end_winding = end_wind
	local obs = rope.obs
	-- Coil per touched obstacle, summed in the order first touched.
	local order: { number } = {}
	local coil: { [number]: number } = {}
	if obs then
		for i = 2, N - 1 do
			local o = rope.touch[i]
			if o <= 0 then
				continue
			end
			local sum = coil[o]
			if sum == nil then
				sum = 0
				table.insert(order, o)
			end
			if not RopeObstacles.is_bar(obs, o) then
				local q = pts[i + 1]
				local c = obs.center[o]
				local qx = q.x - c.x
				local qz = q.z - c.y
				local q_near = i + 1 < N
					and math.sqrt(qx * qx + qz * qz) < obs.reach[o] + T.COIL_NEAR
				if rope.touch[i + 1] == o or q_near then
					local p = pts[i]
					sum += SimMath.turn(p.x - c.x, p.z - c.y, qx, qz)
				end
			end
			coil[o] = sum
		end
	end
	rope.contacts = #order
	local sw = 0
	for _, o in order do
		sw += coil[o]
	end
	rope.static_winding = sw / TAU
	rope.nearest_pole = 0
	rope.nearest_pole_coil = 0
	if obs then
		for i = N - 1, 2, -1 do
			local o = rope.touch[i]
			if o > 0 then
				if RopeObstacles.is_pole(obs, o) then
					rope.nearest_pole = o
					rope.nearest_pole_coil = pole_winding(rope, obs, o)
				end
				break
			end
		end
	end
end

-- A straight rope from the dog to the hand (start, re-clip).
function RopeSim.reset(rope: Rope, dog: vector, hand: vector)
	table.clear(rope.points)
	table.clear(rope.prev)
	table.clear(rope.last)
	for i = 1, N do
		local p = lerp3(dog, hand, (i - 1) / (N - 1))
		rope.points[i] = p
		rope.prev[i] = p
		rope.last[i] = p
	end
	fill(rope.touch, 0)
	fill(rope.grounded, 0)
	fill(rope.lifted, 0)
	fill(rope.on_top, 0)
	fill(rope.floor, 0)
	rope.obs = nil
	measure(rope)
end

-- Whether a near obstacle stands within POLE_CLEARANCE of the dog-hand line.
local function near_line(rope: Rope, obs: Obs, d: vector, h: vector): boolean
	local a = v2(d.x, d.z)
	local b = v2(h.x, h.z)
	local low = math.min(d.y, h.y) - T.NEAR_DROP
	local high = math.max(d.y, h.y) + T.NEAR_DROP
	for _, o in rope.near do
		if obs.top[o] < low then
			continue
		end
		if RopeObstacles.is_bar(obs, o) and obs.bottom[o] > high then
			continue
		end
		if RopeObstacles.segment_distance(obs, o, a, b) < T.POLE_CLEARANCE then
			return true
		end
	end
	return false
end

-- Points two apart stay at least BEND_MIN segments apart, except near an
-- obstacle, so the rope can hug a pole.
local function bend(rope: Rope, obs: Obs, seg: number)
	local pts = rope.points
	local nb = rope.nb
	local min_d = T.BEND_MIN * seg
	local x0 = nb.reach[1] - T.BEND_NEAR
	local z0 = nb.reach[2] - T.BEND_NEAR
	local x1 = nb.reach[3] + T.BEND_NEAR
	local z1 = nb.reach[4] + T.BEND_NEAR
	for i = 1, N - 2 do
		local q = pts[i + 1]
		if
			q.x > x0
			and q.x < x1
			and q.z > z0
			and q.z < z1
			and RopeNear.touches(nb, obs, q, T.BEND_NEAR)
		then
			continue
		end
		local a = pts[i]
		local c = pts[i + 2]
		local dv = c - a
		local dist = math.max(vector.magnitude(dv), 1e-5)
		if dist < min_d then
			local corr = dv * ((min_d - dist) / dist * 0.5 * T.BEND_K)
			if i > 1 then
				pts[i] = a - corr
			end
			if i + 2 < N then
				pts[i + 2] = c + corr
			end
		end
	end
end

-- Stiff when stretched, soft when compressed, so slack drapes: slack buckles,
-- never holding itself up against gravity. The end segments move only their
-- inner point; the rest split the move evenly. The rope's hottest loop.
local function distance(pts: { vector }, seg: number)
	local KS = T.K_STRETCHED
	local KC = T.K_COMPRESSED
	local a = pts[1]
	local b = pts[2]
	local dv = b - a
	local dist = math.max(vector.magnitude(dv), 1e-5)
	local diff = dist - seg
	local corr = dv * (diff / dist * (if diff > 0 then KS else KC))
	if diff < 0 then
		corr = vector.create(corr.x, 0, corr.z)
	end
	a = b - corr
	-- Each segment's far end is written by the next segment, as its near end.
	for i = 2, N - 2 do
		b = pts[i + 1]
		dv = b - a
		dist = math.max(vector.magnitude(dv), 1e-5)
		diff = dist - seg
		corr = dv * (diff / dist * (if diff > 0 then KS else KC) * 0.5)
		if diff < 0 then
			corr = vector.create(corr.x, 0, corr.z)
		end
		pts[i] = a + corr
		a = b - corr
	end
	b = pts[N]
	dv = b - a
	dist = math.max(vector.magnitude(dv), 1e-5)
	diff = dist - seg
	corr = dv * (diff / dist * (if diff > 0 then KS else KC))
	if diff < 0 then
		corr = vector.create(corr.x, 0, corr.z)
	end
	pts[N - 1] = a + corr
end

-- Each interior point out of poles, boxes and bars, then onto its floor.
local function push_points(rope: Rope, obs: Obs)
	local nb = rope.nb
	local pts = rope.points
	local floor = rope.floor
	local grounded = rope.grounded
	local lifted = rope.lifted
	local on_top = rope.on_top
	local np = #nb.pole_ids
	local nbx = #nb.box_ids
	local nr = #nb.bar_ids
	if np == 0 and nbx == 0 and nr == 0 then
		RopePoints.push_onto_floors(pts, floor, grounded, lifted, on_top)
		return
	end
	local pole_top, pole_c, pole_r, pole_ids = nb.pole_top, nb.pole_c, nb.pole_r, nb.pole_ids
	local box_top, box_bottom, box_c, box_e, box_ids =
		nb.box_top, nb.box_bottom, nb.box_c, nb.box_e, nb.box_ids
	local bar_ids = nb.bar_ids
	local rx0, rz0, rx1, rz1 = nb.reach[1], nb.reach[2], nb.reach[3], nb.reach[4]
	local lift_top = rope.lift_top
	fill(on_top, 0)
	fill(grounded, 0)
	for i = 2, N - 1 do
		local p = pts[i]
		if p.x <= rx0 or p.x >= rx1 or p.z <= rz0 or p.z >= rz1 then
			-- Beyond every pole and box: what the loops below leave of it.
			local f = floor[i]
			if p.y <= f then
				grounded[i] = 1
				lifted[i] = 1
				if f ~= p.y then
					pts[i] = vector.create(p.x, f, p.z)
				end
			end
			continue
		end
		local qx = p.x
		local qz = p.z
		local y = p.y
		local hit = 0
		for k = 1, np do
			local top = pole_top[k]
			if y >= top then
				continue
			end
			local c = pole_c[k]
			local dx = qx - c.x
			local dz = qz - c.y
			local want = pole_r[k]
			local d2 = dx * dx + dz * dz
			if d2 < want * want then
				local span = math.sqrt(d2)
				if top - y < want - span then
					y = top
					on_top[i] = 1
					lifted[i] = 1
				elseif span > 1e-5 then
					local sc = want / span
					qx = c.x + dx * sc
					qz = c.y + dz * sc
				else
					qx = c.x + want
				end
				hit = pole_ids[k]
			end
		end
		for k = 1, nbx do
			local top = box_top[k]
			if y >= top or y <= box_bottom[k] then
				continue
			end
			local id = box_ids[k]
			local ride = top <= lift_top and obs.grip[id] == Grip.SNAG
			local bc = box_c[k]
			local be = box_e[k]
			if
				math.abs(qx - bc.x) >= be.x + CLEARANCE
				or math.abs(qz - bc.y) >= be.y + CLEARANCE
			then
				continue
			end
			local q = v2(qx, qz)
			local fixed = RopeObstacles.push_out(obs, id, q, CLEARANCE)
			if fixed ~= q then
				if ride or top - y < vector.magnitude(fixed - q) then
					y = top
					on_top[i] = 1
					lifted[i] = 1
				else
					qx = fixed.x
					qz = fixed.y
				end
				hit = id
			end
		end
		for k = 1, nr do
			local cur = vector.create(qx, y, qz)
			local out = RopeObstacles.push_bar_point(obs, bar_ids[k], cur, CLEARANCE)
			if out ~= cur then
				if out.y > y then
					lifted[i] = 1
				end
				qx = out.x
				y = out.y
				qz = out.z
				hit = bar_ids[k]
			end
		end
		if y <= floor[i] then
			y = floor[i]
			grounded[i] = 1
			lifted[i] = 1
		end
		if hit > 0 then
			rope.touch[i] = hit
		end
		if hit > 0 or y ~= p.y then
			pts[i] = vector.create(qx, y, qz)
		end
	end
end

-- Push segments back to the side of a pole or bar they were on last step.
local function push_segments(rope: Rope, obs: Obs)
	local nb = rope.nb
	local np = #nb.pole_ids
	local nr = #nb.bar_ids
	if np == 0 and nr == 0 then
		return
	end
	local lock = not rope.whirl and rope.free_slip <= 0 and rope.stretch <= T.SIDE_LOCK_STRETCH
	if np > 0 then
		RopeObstacles.push_pole_segments(
			obs,
			rope.points,
			rope.last,
			rope.touch,
			nb.pole_ids,
			nb.pole_c,
			nb.pole_r,
			nb.pole_top,
			lock
		)
	end
	if nr > 0 then
		RopeObstacles.push_bar_segments(
			obs,
			rope.points,
			rope.last,
			rope.touch,
			rope.lifted,
			rope.grounded,
			rope.floor,
			nb.bar_ids,
			CLEARANCE,
			lock
		)
	end
end

-- A point touching an obstacle keeps only part of its move this step: round
-- a pole by angle, along a box or over a top by distance, on the ground plane.
-- Touching points lose half their velocity; a taut rope touching nothing
-- loses a little of its swing. A lifted point keeps none of the lift as
-- upward speed.
function RopeSim.stick_slip(rope: Rope)
	local obs = rope.obs
	local pts = rope.points
	local prev = rope.prev
	local all_free = rope.whirl or rope.free_slip > 0 or rope.let_go
	rope.let_go = false
	local p_slip = RopeSim.pole_slip(rope.stretch)
	-- Riding over snag boxes (rope_lift) they stop gripping; a pole keeps its grip.
	local s_slip = if rope.lift > 0 then 1 else RopeSim.snag_slip(rope.stretch)
	local free_keep = 1 - T.TAUT_DAMP * rope.taut
	local ground_keep = 1 - T.GROUND_FRICTION
	for i = 2, N - 1 do
		local p = pts[i]
		local o = rope.touch[i]
		if o <= 0 or obs == nil then
			local v = (p - prev[i]) * free_keep
			if rope.grounded[i] == 1 then
				v = vector.create(v.x * ground_keep, v.y, v.z * ground_keep)
			end
			if rope.lifted[i] == 1 then
				v = vector.create(v.x, math.min(v.y, 0), v.z)
			end
			prev[i] = p - v
			continue
		end
		local g = obs.grip[o]
		local slip = 1
		if not all_free then
			slip = if g == Grip.POLE then p_slip elseif g == Grip.SNAG then s_slip else 1
		end
		if slip < 1 then
			local q = prev[i]
			if g == Grip.POLE and RopeObstacles.is_pole(obs, o) and rope.on_top[i] == 0 then
				local c = obs.center[o]
				local a0 = SimMath.atan2(q.z - c.y, q.x - c.x)
				local a1 = SimMath.atan2(p.z - c.y, p.x - c.x)
				local keep = a0 + SimMath.wrapf(a1 - a0, -PI, PI) * slip
				local rx = p.x - c.x
				local rz = p.z - c.y
				local rad = math.sqrt(rx * rx + rz * rz)
				p = vector.create(c.x + SimMath.cos(keep) * rad, p.y, c.y + SimMath.sin(keep) * rad)
			else
				p = vector.create(q.x + (p.x - q.x) * slip, p.y, q.z + (p.z - q.z) * slip)
				if
					not RopeObstacles.is_bar(obs, o)
					and rope.on_top[i] == 0
					and p.y < obs.top[o] + CLEARANCE
					and p.y > obs.bottom[o] - CLEARANCE
				then
					-- Last step's spot and this one can lie on two faces of a
					-- box: the chord between them cuts the corner.
					local out = RopeObstacles.push_out(obs, o, v2(p.x, p.z), CLEARANCE)
					p = vector.create(out.x, p.y, out.y)
				end
			end
			pts[i] = p
		end
		local np = prev[i] + (p - prev[i]) * T.CONTACT_FRICTION
		if rope.lifted[i] == 1 and np.y < p.y then
			np = vector.create(np.x, p.y, np.z)
		end
		prev[i] = np
	end
end

-- The rope's and both ends' footprint: min x, min z, max x, max z.
local function bounds(rope: Rope, d: vector, h: vector): (vector, vector)
	local x0, z0 = math.min(d.x, h.x), math.min(d.z, h.z)
	local x1, z1 = math.max(d.x, h.x), math.max(d.z, h.z)
	for _, p in rope.points do
		x0 = math.min(x0, p.x)
		z0 = math.min(z0, p.z)
		x1 = math.max(x1, p.x)
		z1 = math.max(z1, p.z)
	end
	return v2(x0, z0), v2(x1, z1)
end

-- One 120 Hz step. dog is her collar, hand the human's. bodies are optional
-- upright cylinders; point 2 skips own_dog so the leash leaves her collar
-- cleanly; own_human is the body the hand belongs to, which the hand end's
-- tangent looks past. Indices are into bodies, 0 for none.
function RopeSim.step(
	rope: Rope,
	dog: vector,
	hand: vector,
	obs: Obs,
	bodies: { Body }?,
	own_dog: number?,
	own_human: number?
)
	local body_list = bodies or {}
	local own_d = own_dog or 0
	local own_h = own_human or 0
	rope.obs = obs
	rope.hand_body = if own_h > 0 and body_list[own_h] then body_list[own_h] else NO_BODY
	local lo, hi = bounds(rope, dog, hand)
	RopeObstacles.near_into(obs, lo, hi, T.BROADPHASE_PAD, rope.near)
	RopeObstacles.near_ground_into(obs, lo, hi, T.BROADPHASE_PAD, rope.ground)
	RopeNear.split(rope.nb, obs, rope.near)
	rope.body_own =
		RopePoints.filter_bodies(body_list, own_d, lo, hi, T.BROADPHASE_PAD, CLEARANCE, rope.bodies)
	rope.lift_top = RopeLift.ride_top(rope, dog, hand)
	local chord = vector.magnitude(dog - hand)
	local free = not rope.whirl
		and rope.contacts == 0
		and rope.crossing == 0
		and rope.free_slip <= 0
		and not near_line(rope, obs, dog, hand)
	local seg = (if free then math.min(rope.rest, chord * T.FREE_SLACK) else rope.rest) / (N - 1)
	if rope.free_slip > 0 then
		rope.free_slip -= SimClock.DT
	end
	local pts = rope.points
	local prev = rope.prev
	for i = 1, N do
		rope.last[i] = pts[i]
	end
	local fall = T.GRAVITY * SimClock.DT * SimClock.DT
	fill(rope.lifted, 0)
	fill(rope.on_top, 0)
	for i = 2, N - 1 do
		local p = pts[i]
		local v = p - prev[i]
		v = vector.create(v.x * T.DAMPING, v.y * T.DAMPING_Y - fall, v.z * T.DAMPING)
		prev[i] = p
		pts[i] = p + v
		rope.touch[i] = 0
		rope.grounded[i] = 0
	end
	RopeObstacles.floors_into(obs, rope.ground, pts, CLEARANCE, rope.floor)
	local has_bodies = #rope.bodies.x > 0
	for it = 0, T.ITERATIONS - 1 do
		pts[1] = dog
		pts[N] = hand
		if it == 0 then
			bend(rope, obs, seg)
		end
		distance(pts, seg)
		if has_bodies and (it == 4 or it == 8 or it == T.ITERATIONS - 1) then
			RopePoints.push_bodies(pts, rope.lifted, rope.floor, rope.bodies, rope.body_own)
		end
		push_points(rope, obs)
		push_segments(rope, obs)
	end
	measure_length(rope)
	RopeSim.stick_slip(rope)
	measure(rope)
end

-- Each interior point back out of the obstacles near it, after another
-- leash pushed it (RopeCross runs after every rope's step): a leash may
-- slip through a leash, never into the fountain.
function RopeSim.settle(rope: Rope)
	if rope.obs then
		push_points(rope, rope.obs)
	end
end

-- Unit directions along the rope at each end: from the dog, from the hand.
function RopeSim.ends(rope: Rope): (vector, vector)
	return RopeEnds.of(rope)
end

-- Moves that bring the rope back to STRETCH_CAP times its reel, split by
-- inverse mass: for the dog, for the hand. Zero when within it.
function RopeSim.cap(rope: Rope, dog_mass: number, human_mass: number): (vector, vector)
	return RopeEnds.cap(rope, dog_mass, human_mass)
end

-- The rope's whole state as bytes: what a replay, a hash or the network
-- needs to rebuild it exactly. That includes the measures a step reads from
-- the step before (stretch and contacts among them); vectors go as 4-byte
-- floats, exact for single precision.
local POINT = "<ffffffi2B"
local TAIL = "<ddBBdd" .. "ddddddi2i2di2"

local TAIL_WIRE = (string.gsub(TAIL, "d", "f"))

-- Every piece of the rope's state as bytes; with an anchor, the network's
-- smaller, inexact form (RopeWire, its tail in single precision).
function RopeSim.state(rope: Rope, anchor: vector?): string
	local wire = anchor ~= nil
	local parts = table.create(N + 1)
	if anchor then
		parts[1] = RopeWire.pack(rope, anchor)
	else
		for i = 1, N do
			local p = rope.points[i]
			local q = rope.prev[i]
			parts[i] = string.pack(
				POINT,
				p.x,
				p.y,
				p.z,
				q.x,
				q.y,
				q.z,
				rope.touch[i] or 0,
				rope.grounded[i] or 0
			)
		end
	end
	table.insert(
		parts,
		string.pack(
			if wire then TAIL_WIRE else TAIL,
			rope.rest,
			rope.free_slip,
			if rope.whirl then 1 else 0,
			if rope.let_go then 1 else 0,
			rope.heave,
			rope.lift,
			rope.length,
			rope.stretch,
			rope.taut,
			rope.winding,
			rope.human_end_winding,
			rope.static_winding,
			rope.contacts,
			rope.crossing,
			rope.nearest_pole_coil,
			rope.nearest_pole
		)
	)
	return table.concat(parts)
end

-- Reads RopeSim.state back from s at pos; returns the position after it.
-- With an anchor, reads the network's form (RopeSim.state with the same
-- anchor).
function RopeSim.load(rope: Rope, s: string, pos: number, anchor: vector?): number
	if anchor then
		pos = RopeWire.unpack(rope, s, pos, anchor)
	else
		for i = 1, N do
			local px, py, pz, qx, qy, qz, touch, grounded, after = string.unpack(POINT, s, pos)
			rope.points[i] = vector.create(px, py, pz)
			rope.prev[i] = vector.create(qx, qy, qz)
			rope.touch[i] = touch
			rope.grounded[i] = grounded
			pos = after
		end
	end
	local rest, free_slip, whirl, let_go, heave, lift, length, stretch, taut, winding, end_winding, static_winding, contacts, crossing, coil, pole, after =
		string.unpack(if anchor then TAIL_WIRE else TAIL, s, pos)
	rope.rest = rest
	rope.free_slip = free_slip
	rope.whirl = whirl == 1
	rope.let_go = let_go == 1
	rope.heave = heave
	rope.lift = lift
	rope.length = length
	rope.stretch = stretch
	rope.taut = taut
	rope.winding = winding
	rope.human_end_winding = end_winding
	rope.static_winding = static_winding
	rope.contacts = contacts
	rope.crossing = crossing
	rope.nearest_pole_coil = coil
	rope.nearest_pole = pole
	return after
end

return RopeSim
