--!strict
-- Your human on autopilot: walks the route they want, point to point, eyes
-- on the phone. The leash can pull them off it (sim_world); they walk back.
-- Ported from PoLR 2 sim/human_sim.gd.
local Collide = require("./collide")
local RopeObstacles = require("./rope_obstacles")
local SimMath = require("./sim_math")
local SolidGrid = require("./solid_grid")
local T = require("./rope_tuning")
local Vec = require("./vec")

type Obs = RopeObstacles.RopeObstacles

export type Human = {
	position: vector,
	velocity: vector,
	facing: vector,
	-- Unit direction on the ground plane from the body's axis to the hand.
	hand_dir: vector,
	-- The hand from the body's axis on the ground plane: hand_dir held out,
	-- stopped short of anything solid at its height (fit_hand).
	hand_off: vector,
	route: { vector },
	next: number, -- 1-based index into route
	-- Walks the route round and round instead of stopping at its end.
	loop: boolean,
	arrived: boolean,
	paused: boolean,
	stop_timer: number, -- s left standing still (e.g. a nearby bark in Tag)
	hurry_timer: number, -- s left hurrying (The loop's "Come on!")
	-- Their own route while a round has them walk another (SimWorld.walk).
	home: { vector }?,
}

local HumanSim = {
	WALK_SPEED = 1.35, -- m/s, PoLR 1's 92 px/s at 68 px = 1 m
	RADIUS = 0.3, -- m
	HEIGHT = 1.75, -- m
	-- Where the leash hand starts: ahead of the body, to the right, at hip
	-- height. From there it follows the leash (follow_leash).
	HAND_FORWARD = 0.25, -- m
	HAND_SIDE = 0.2, -- m
	HAND_HEIGHT = 0.9, -- m
	-- The hand is held out this far from the body's axis, clear of the body
	-- and the rope's clearance: a leash from it runs straight out, never
	-- round the waist.
	HAND_OUT = 0.45, -- m
	-- Fastest the hand goes round the body after the leash: a whirl orbits at
	-- up to 12 rad/s and a coil leaving a post swings the leash's side by
	-- half a turn at once, so the hand catches up within a tenth of a second.
	HAND_TURN = 30.0, -- rad/s
	-- Where the leash has left the body: past this from the axis.
	LEAVE_REACH = 0.6, -- m
	-- How much faster a hurried human walks (HumanSim.hurry).
	HURRY_BOOST = 0.4,
}

-- Scratch for the obstacle query; the sim runs on one thread.
local near: { number } = {}

function HumanSim.new(): Human
	local h: Human = {
		position = vector.zero,
		velocity = vector.zero,
		facing = vector.create(0, 0, -1),
		hand_dir = vector.create(0, 0, -1),
		hand_off = vector.zero,
		route = {},
		next = 1,
		loop = false,
		arrived = true,
		paused = false,
		stop_timer = 0,
		hurry_timer = 0,
		home = nil,
	}
	HumanSim.reset_hand(h)
	return h
end

-- The hand back ahead and to the right of facing.
function HumanSim.reset_hand(h: Human)
	local f = h.facing
	local right = vector.create(-f.z, 0, f.x)
	h.hand_dir = Vec.normalized(f * HumanSim.HAND_FORWARD + right * HumanSim.HAND_SIDE)
	h.hand_off = h.hand_dir * HumanSim.HAND_OUT
end

function HumanSim.start(h: Human, at: vector, wanted: { vector }, loop: boolean?)
	h.position = at
	h.velocity = vector.zero
	h.route = wanted
	h.next = 1
	h.loop = loop == true
	h.arrived = #wanted == 0
	h.paused = false
	h.stop_timer = 0
	h.hurry_timer = 0
	HumanSim.reset_hand(h)
end

-- Pushed out of what they were pulled into, and stood on the floor.
function HumanSim.collide(h: Human, grid: SolidGrid.SolidGrid)
	local p = Collide.push_out_near(grid, h.position, HumanSim.RADIUS, HumanSim.HEIGHT)
	h.position = vector.create(p.x, Collide.floor_near(grid, p, p.y), p.z)
end

-- Stops the human in place for at least seconds (eyes up from the phone).
function HumanSim.stop(h: Human, seconds: number)
	h.stop_timer = math.max(h.stop_timer, seconds)
end

-- Hurries the human along for at least seconds (The loop's "Come on!").
function HumanSim.hurry(h: Human, seconds: number)
	h.hurry_timer = math.max(h.hurry_timer, seconds)
end

-- pace scales the walk (1 when omitted): The loop's human answers a pull
-- by stepping out (SimWorld.pace).
function HumanSim.step(h: Human, dt: number, grid: SolidGrid.SolidGrid, pace: number?)
	local hurry = 1
	if h.hurry_timer > 0 then
		h.hurry_timer = math.max(0, h.hurry_timer - dt)
		hurry += HumanSim.HURRY_BOOST
	end
	if h.stop_timer > 0 then
		h.stop_timer = math.max(0, h.stop_timer - dt)
		return
	end
	if h.arrived or h.paused then
		return
	end
	-- A snapshot names the point a human heads for by its place in the
	-- route; a client that has not yet switched to a round's own loop
	-- (SimWorld.walk) may hold a shorter route for a moment.
	if h.next > #h.route then
		if not h.loop or #h.route == 0 then
			h.arrived = true
			return
		end
		h.next = (h.next - 1) % #h.route + 1
	end
	local budget = HumanSim.WALK_SPEED * (pace or 1) * hurry * dt
	-- Points reached this step: a looped route of one point, or of points
	-- all in one place, would otherwise never use the budget up.
	local reached = 0
	while budget > 0 and not h.arrived and reached <= #h.route do
		local target = h.route[h.next]
		local to = vector.create(target.x - h.position.x, 0, target.z - h.position.z)
		local dist = vector.magnitude(to)
		if dist <= budget then
			h.position = vector.create(target.x, h.position.y, target.z)
			budget -= dist
			reached += 1
			h.next += 1
			if h.next > #h.route and h.loop then
				h.next = 1
			end
			h.arrived = h.next > #h.route
		else
			h.facing = to / dist
			h.position += h.facing * budget
			budget = 0
		end
	end
	-- A human pulled off their route walks straight back to it, so the walk
	-- goes round what is in the way.
	HumanSim.collide(h, grid)
end

-- The leash hand, held out on the side the leash goes.
function HumanSim.hand(h: Human): vector
	return h.position + h.hand_off + vector.create(0, HumanSim.HAND_HEIGHT, 0)
end

-- The hand goes round the body after the leash, as a person turns or passes
-- the leash round behind them: from the hand along the rope until it has
-- left the body (past LEAVE_REACH, or down past the shoes, which it slides
-- under), by however much the rope swept round the body on the way, so a
-- leash wound round the waist unwinds rather than settling a turn short.
-- points run from the dog's collar to the hand.
function HumanSim.follow_leash(h: Human, points: { vector }, dt: number)
	local n = #points
	if n < 2 then
		return
	end
	local cx, cz = h.position.x, h.position.z
	local feet = h.position.y + T.CLEARANCE + T.FEET_GAP
	local fx, fz = h.hand_dir.x, h.hand_dir.z
	local lx, lz = fx, fz
	local sweep = 0
	for k = n - 1, 1, -1 do
		local px = points[k].x - cx
		local pz = points[k].z - cz
		local l2 = px * px + pz * pz
		if l2 < 1e-8 then
			break
		end
		sweep += SimMath.turn(lx, lz, px, pz)
		lx, lz = px, pz
		if math.sqrt(l2) > HumanSim.LEAVE_REACH or points[k].y < feet then
			break
		end
	end
	local a = math.clamp(sweep, -HumanSim.HAND_TURN * dt, HumanSim.HAND_TURN * dt)
	local s = SimMath.sin(a)
	local c = SimMath.cos(a)
	h.hand_dir = Vec.normalized(vector.create(fx * c - fz * s, 0, fx * s + fz * c))
end

-- How far along the ray from (fx, fz) along unit (dx, dz) obstacle o begins,
-- with the rope's clearance round it; most when it does not within that.
local function entry(
	obs: Obs,
	o: number,
	fx: number,
	fz: number,
	dx: number,
	dz: number,
	most: number
): number
	local clear = T.CLEARANCE
	local oc = obs.center[o]
	if obs.shape[o] == RopeObstacles.Shape.POLE then
		local ex, ez = fx - oc.x, fz - oc.y
		local r = obs.radius[o] + clear
		local b = ex * dx + ez * dz
		local c = ex * ex + ez * ez - r * r
		if c <= 0 then
			return 0
		end
		local disc = b * b - c
		if disc < 0 then
			return most
		end
		local t = -b - math.sqrt(disc)
		return if t >= 0 and t < most then t else most
	end
	-- A box: the slab test in its own frame.
	local cy = obs.cos_yaw[o]
	local sy = obs.sin_yaw[o]
	local rx, rz = fx - oc.x, fz - oc.y
	local p = { rx * cy - rz * sy, rx * sy + rz * cy }
	local v = { dx * cy - dz * sy, dx * sy + dz * cy }
	local half = obs.half[o]
	local hh = { half.x + clear, half.y + clear }
	local near_t = -math.huge
	local far_t = math.huge
	for axis = 1, 2 do
		if math.abs(v[axis]) < 1e-9 then
			if math.abs(p[axis]) >= hh[axis] then
				return most
			end
			continue
		end
		local t0 = (-hh[axis] - p[axis]) / v[axis]
		local t1 = (hh[axis] - p[axis]) / v[axis]
		near_t = math.max(near_t, math.min(t0, t1))
		far_t = math.min(far_t, math.max(t0, t1))
	end
	if near_t > far_t or far_t < 0 then
		return most
	end
	return math.clamp(near_t, 0, most)
end

-- The hand held out along hand_dir, stopped short of whatever the rope
-- wraps or snags at its height: a person by a lamppost holds the leash on
-- their side of it, not inside or beyond it.
function HumanSim.fit_hand(h: Human, obs: Obs)
	local y = h.position.y + HumanSim.HAND_HEIGHT
	local fx, fz = h.position.x, h.position.z
	local dx, dz = h.hand_dir.x, h.hand_dir.z
	local reach = HumanSim.HAND_OUT
	local tx, tz = fx + dx * reach, fz + dz * reach
	local lo = vector.create(math.min(fx, tx), math.min(fz, tz), 0)
	local hi = vector.create(math.max(fx, tx), math.max(fz, tz), 0)
	RopeObstacles.near_into(obs, lo, hi, T.CLEARANCE, near)
	for _, o in near do
		if RopeObstacles.is_bar(obs, o) or y >= obs.top[o] or y <= obs.bottom[o] then
			continue
		end
		reach = math.min(reach, entry(obs, o, fx, fz, dx, dz, reach))
	end
	h.hand_off = vector.create(dx, 0, dz) * reach
end

-- The hand pointed at `at` on the ground plane (after a teleport: the leash
-- is laid straight from the hand, so it must start on the leash's side).
function HumanSim.aim_hand(h: Human, at: vector)
	local d = vector.create(at.x - h.position.x, 0, at.z - h.position.z)
	if vector.dot(d, d) > 1e-8 then
		h.hand_dir = Vec.normalized(d)
	end
end

-- The human's state as bytes; the route itself is the world's to rebuild.
function HumanSim.state(h: Human): string
	local parts = {}
	for _, v in { h.position, h.velocity, h.facing, h.hand_dir, h.hand_off } do
		table.insert(parts, string.pack("<fff", v.x, v.y, v.z))
	end
	table.insert(
		parts,
		string.pack(
			"<i4BBBfB",
			h.next,
			if h.arrived then 1 else 0,
			if h.paused then 1 else 0,
			if h.loop then 1 else 0,
			h.stop_timer,
			-- In hundredths, one byte: a hurry lasts under 2.55 s.
			math.clamp(math.round(h.hurry_timer * 100), 0, 255)
		)
	)
	return table.concat(parts)
end

-- Reads HumanSim.state back from s at pos; returns the position after it.
function HumanSim.load(h: Human, s: string, pos: number): number
	local v: { vector } = {}
	for k = 1, 5 do
		local x, y, z, after = string.unpack("<fff", s, pos)
		v[k] = vector.create(x, y, z)
		pos = after
	end
	h.position, h.velocity, h.facing, h.hand_dir, h.hand_off = v[1], v[2], v[3], v[4], v[5]
	local nxt, arrived, paused, loop, stop_timer, hurry, after = string.unpack("<i4BBBfB", s, pos)
	h.next = nxt
	h.arrived = arrived == 1
	h.paused = paused == 1
	h.loop = loop == 1
	h.stop_timer = stop_timer
	h.hurry_timer = hurry / 100
	return after
end

return HumanSim
