--!strict
-- Square football's ball (docs/rounds/square-football.md, BACKLOG item 38):
-- one big soft ball on the ground plane, lighter than a dog. Dogs push it
-- with their bodies, a leash sweeps it, a human stops it dead and a flung
-- one knocks it across the square; it rolls, slows, and bounces off walls
-- and props. A bark near it kicks it.
--
-- The ball moves only itself: bodies and leashes are far heavier than it,
-- or held by someone, so nothing in the world feels it push back. Steps
-- after SimWorld.step, solids last, so it never ends a tick inside one.
local Collide = require("./collide")
local DogSim = require("./dog_sim")
local HumanSim = require("./human_sim")
local SimMath = require("./sim_math")
local SimWorld = require("./sim_world")
local SolidGrid = require("./solid_grid")
local T = require("./rope_tuning")
local Vec = require("./vec")
local WhirlSim = require("./whirl_sim")

export type Ball = {
	position: vector, -- the bottom of the ball, on the floor
	velocity: vector, -- on the ground plane
	-- The pair that last moved it (0 before anyone has): who scored.
	last_touch: number,
	-- Per pair, the ball's clock when that dog may kick again.
	kick_ready: { [number]: number },
	clock: number, -- s the ball has stepped
}

local BallSim = {
	RADIUS = 0.6, -- m: 1.2 m across
	-- Masses in dogs. A human weighs four (the tug's masses).
	MASS = 0.6,
	DOG_MASS = 1,
	HUMAN_MASS = 4,
	-- Rolling: speed falls by this share a second, and under STOP_SPEED the
	-- ball stops. From 5 m/s it rolls about 4 m.
	DRAG = 1.2, -- 1/s
	STOP_SPEED = 0.05, -- m/s
	MAX_SPEED = 9, -- m/s, past a hard fling: never a tunnel through a wall
	-- Share of the speed into a thing that comes back out of it.
	WALL_BOUNCE = 0.6,
	BODY_BOUNCE = 0.5,
	LEASH_BOUNCE = 0.3,
	-- A leash point this high above the ball's bottom passes over it.
	LEASH_OVER = 1.2, -- m
	-- Bark within KICK_REACH of the ball's edge kicks it KICK_SPEED along
	-- the dog's facing, once a KICK_COOLDOWN.
	KICK_REACH = 0.8, -- m
	KICK_SPEED = 3, -- m/s
	KICK_COOLDOWN = 1, -- s
}

function BallSim.new(at: vector): Ball
	return {
		position = at,
		velocity = vector.zero,
		last_touch = 0,
		kick_ready = {},
		clock = 0,
	}
end

-- Puts the ball still at at, as after a goal or at kick-off.
function BallSim.drop(ball: Ball, at: vector)
	ball.position = at
	ball.velocity = vector.zero
	ball.last_touch = 0
end

local function cap_speed(ball: Ball)
	local v = ball.velocity
	local s2 = v.x * v.x + v.z * v.z
	if s2 > BallSim.MAX_SPEED * BallSim.MAX_SPEED then
		ball.velocity = v * (BallSim.MAX_SPEED / math.sqrt(s2))
	end
end

-- Pushes the ball out of a circle of radius r at c (a body) moving at
-- body_v, with the share k of the impulse an object of the body's mass
-- gives. Returns whether they touched.
local function hit_circle(ball: Ball, c: vector, r: number, body_v: vector, k: number): boolean
	local dx = ball.position.x - c.x
	local dz = ball.position.z - c.z
	local reach = BallSim.RADIUS + r
	local d2 = dx * dx + dz * dz
	if d2 >= reach * reach then
		return false
	end
	local nx, nz = 1, 0
	local d = math.sqrt(d2)
	if d > 1e-6 then
		nx, nz = dx / d, dz / d
	end
	local push = reach - d
	ball.position += vector.create(nx * push, 0, nz * push)
	local rel = (ball.velocity.x - body_v.x) * nx + (ball.velocity.z - body_v.z) * nz
	if rel < 0 then
		local j = (1 + BallSim.BODY_BOUNCE) * rel * k
		ball.velocity -= vector.create(nx * j, 0, nz * j)
	end
	return true
end

-- The share of an impulse a body of mass m gives the ball.
local function share(m: number): number
	return m / (m + BallSim.MASS)
end

-- A leash segment a -> b, its points moving at va and vb, against the ball.
local function hit_segment(ball: Ball, a: vector, b: vector, va: vector, vb: vector): boolean
	local bottom = ball.position.y
	if a.y - bottom > BallSim.LEASH_OVER and b.y - bottom > BallSim.LEASH_OVER then
		return false
	end
	local px, pz = ball.position.x, ball.position.z
	local ex, ez = b.x - a.x, b.z - a.z
	local e2 = ex * ex + ez * ez
	local t = 0
	if e2 > 1e-9 then
		t = math.clamp(((px - a.x) * ex + (pz - a.z) * ez) / e2, 0, 1)
	end
	local cx, cz = a.x + ex * t, a.z + ez * t
	local dx, dz = px - cx, pz - cz
	local reach = BallSim.RADIUS + T.CLEARANCE
	local d2 = dx * dx + dz * dz
	if d2 >= reach * reach then
		return false
	end
	local d = math.sqrt(d2)
	local nx, nz
	if d > 1e-6 then
		nx, nz = dx / d, dz / d
	else
		-- Dead on the leash: out along its left.
		local e = math.sqrt(e2)
		nx, nz = if e > 1e-6 then -ez / e else 1, if e > 1e-6 then ex / e else 0
	end
	local push = reach - d
	ball.position += vector.create(nx * push, 0, nz * push)
	local v = va + (vb - va) * t
	local rel = (ball.velocity.x - v.x) * nx + (ball.velocity.z - v.z) * nz
	if rel < 0 then
		local j = (1 + BallSim.LEASH_BOUNCE) * rel
		ball.velocity -= vector.create(nx * j, 0, nz * j)
	end
	return true
end

local function hit_solids(ball: Ball, grid: SolidGrid.SolidGrid)
	local p = ball.position
	local fixed = Collide.push_out_near(grid, p, BallSim.RADIUS, 2 * BallSim.RADIUS)
	local push = vector.create(fixed.x - p.x, 0, fixed.z - p.z)
	if Vec.length_squared(push) > 0 then
		local n = Vec.normalized(push)
		local into = vector.dot(ball.velocity, n)
		if into < 0 then
			ball.velocity -= n * ((1 + BallSim.WALL_BOUNCE) * into)
		end
	end
	ball.position = vector.create(fixed.x, Collide.floor_near(grid, fixed, fixed.y), fixed.z)
end

-- One tick, after SimWorld.step(w).
function BallSim.step(ball: Ball, w: SimWorld.SimWorld, dt: number)
	ball.clock += dt
	ball.position += ball.velocity * dt
	ball.velocity *= SimMath.exp(-BallSim.DRAG * dt)
	local v = ball.velocity
	if v.x * v.x + v.z * v.z < BallSim.STOP_SPEED * BallSim.STOP_SPEED then
		ball.velocity = vector.zero
	end
	for i, dog in w.dogs do
		local dv = vector.create(dog.velocity.x, 0, dog.velocity.z)
		if hit_circle(ball, dog.position, DogSim.RADIUS, dv, share(BallSim.DOG_MASS)) then
			ball.last_touch = i
		end
	end
	for i, human in w.humans do
		local whirl = w.whirls[i]
		local hv = if whirl.state == WhirlSim.State.FLUNG then whirl.fling_vel else human.velocity
		hv = vector.create(hv.x, 0, hv.z)
		if hit_circle(ball, human.position, HumanSim.RADIUS, hv, share(BallSim.HUMAN_MASS)) then
			ball.last_touch = i
		end
	end
	local inv_dt = if dt > 0 then 1 / dt else 0
	for i, rope in w.ropes do
		local pts, prev = rope.points, rope.prev
		for k = 1, #pts - 1 do
			local a, b = pts[k], pts[k + 1]
			local va = (a - prev[k]) * inv_dt
			local vb = (b - prev[k + 1]) * inv_dt
			if hit_segment(ball, a, b, va, vb) then
				ball.last_touch = i
			end
		end
	end
	cap_speed(ball)
	hit_solids(ball, w.solid_grid)
end

-- A bark by pair i's dog: kicks the ball along her facing when she is near
-- it and her cooldown is over. Returns whether it kicked.
function BallSim.kick(ball: Ball, i: number, dog: DogSim.Dog): boolean
	if ball.clock < (ball.kick_ready[i] or 0) then
		return false
	end
	if Vec.flat_distance(dog.position, ball.position) > BallSim.RADIUS + BallSim.KICK_REACH then
		return false
	end
	local f = Vec.normalized(vector.create(dog.facing.x, 0, dog.facing.z))
	ball.velocity += f * BallSim.KICK_SPEED
	cap_speed(ball)
	ball.kick_ready[i] = ball.clock + BallSim.KICK_COOLDOWN
	ball.last_touch = i
	return true
end

-- The ball's state as bytes, for the snapshot: position, velocity and who
-- touched it last (kick cooldowns stay on the server).
function BallSim.state(ball: Ball): string
	local p, v = ball.position, ball.velocity
	return string.pack("<fffffB", p.x, p.y, p.z, v.x, v.z, ball.last_touch)
end

-- Reads BallSim.state back from s at pos; returns the position after it.
function BallSim.load(ball: Ball, s: string, pos: number): number
	local px, py, pz, vx, vz, touch, after = string.unpack("<fffffB", s, pos)
	ball.position = vector.create(px, py, pz)
	ball.velocity = vector.create(vx, 0, vz)
	ball.last_touch = touch
	return after
end

return BallSim
