--!strict
-- Tug of war, plant grip, pole shield and pulley, the magnetic-owner guard,
-- and the leash conversation with its eased yank (PoLR 2 docs/specs/tug.md).
-- One per pair. Ported from PoLR 2 sim/tug_sim.gd.
local DogSim = require("./dog_sim")
local HumanSim = require("./human_sim")
local InputFrame = require("./input_frame")
local RopeObstacles = require("./rope_obstacles")
local RopeSim = require("./rope_sim")
local SimMath = require("./sim_math")
local SolidGrid = require("./solid_grid")
local T = require("./rope_tuning")
local Vec = require("./vec")

type Obs = RopeObstacles.RopeObstacles

-- The leash conversation: calm, the human waits, warns, yanks, then lets
-- it go for a while.
local Conv = table.freeze({ CALM = 0, WAIT = 1, WARN = 2, YANK = 3, GRACE = 4 })

export type Tug = {
	state: number,
	patience: number,
	state_timer: number,
	tension: number,
	base_rest: number,
	dog_mass: number,
	human_mass: number,
	dog_pull_vel: vector,
}

local TugSim = {
	Conv = Conv,
	LEASH_K = 32.0, -- 1/s^2 on overshoot (length - rest)
	TENSION_CAP = 23.5, -- m/s^2 (PoLR 1 1600 px/s^2 at 68 px = 1 m)
	DOG_MASS = 1.0,
	DOG_PULL_MULT = 2.0, -- the dog resists harder while holding move input
	PLANT_GRIP = 14.0, -- mass multiplier while holding Plant
	HUMAN_MASS = 4.0,
	YANK_HUMAN_MASS = 12.0, -- braced mass during a yank
	SHIELD_PER_CONTACT = 0.3,
	PULLEY_PER_TURN = 0.4,
	PULLEY_MAX_TURNS = 3.0,
	DOG_PULL_DAMP = 6.0, -- 1/s, damping on leash-induced dog drag
	HUMAN_PULL_DAMP = 12.0, -- 1/s
	PATIENCE_HARD = 13.2, -- m/s^2 (900 px/s^2)
	PATIENCE_DRAIN = 0.14, -- 1/s
	PATIENCE_REFILL = 0.18, -- 1/s
	WAIT_PATIENCE = 0.95,
	WARN_PATIENCE = 0.45,
	WAIT_MAX = 4.0, -- s
	CORRECT_WARN = 0.8, -- s
	YANK_TIME = 0.4, -- s
	YANK_SHORTEN = 0.65, -- reel multiplier at the yank's peak
	CORRECT_GRACE = 8.0, -- s
	POLE_AVOID_PAD = 0.35, -- m beyond pole and human radii
	POLE_INTO_DOT = 0.35,
	WAIT_RELEASE_MULT = 0.85, -- hysteresis leaving WAIT
}

function TugSim.new(): Tug
	local t = {} :: Tug
	TugSim.reset(t)
	return t
end

function TugSim.reset(t: Tug, rest: number?)
	t.state = Conv.CALM
	t.patience = 1
	t.state_timer = 0
	t.tension = 0
	t.base_rest = rest or T.REST
	t.dog_mass = TugSim.DOG_MASS
	t.human_mass = TugSim.HUMAN_MASS
	t.dog_pull_vel = vector.zero
end

function TugSim.pole_shield(contacts: number): number
	return 1 / (1 + TugSim.SHIELD_PER_CONTACT * math.max(contacts, 0))
end

function TugSim.pulley_mult(static_winding: number): number
	return 1 + TugSim.PULLEY_PER_TURN * math.min(math.abs(static_winding), TugSim.PULLEY_MAX_TURNS)
end

-- The magnetic-owner guard: when a pull directs the human straight into a
-- pole they are coiled round, the pull turns tangential in the unwinding
-- direction, so they step round the pole instead of sticking to its back.
function TugSim.round_pole_dir(
	dir: vector,
	human_pos: vector,
	obs: Obs,
	pole_id: number,
	coil: number
): vector
	if
		pole_id < 1
		or pole_id > RopeObstacles.size(obs)
		or not RopeObstacles.is_pole(obs, pole_id)
	then
		return dir
	end
	local fx, fz = dir.x, dir.z
	local fl = math.sqrt(fx * fx + fz * fz)
	if fl * fl < 1e-8 then
		return dir
	end
	fx, fz = fx / fl, fz / fl
	local c = obs.center[pole_id]
	local tx, tz = c.x - human_pos.x, c.y - human_pos.z
	local dist = math.sqrt(tx * tx + tz * tz)
	local reach = obs.radius[pole_id] + HumanSim.RADIUS + TugSim.POLE_AVOID_PAD
	if dist < 1e-4 or dist > reach then
		return dir
	end
	local nx, nz = tx / dist, tz / dist
	if fx * nx + fz * nz <= TugSim.POLE_INTO_DOT then
		return dir
	end
	local ux, uz = -nz, nx
	if math.abs(coil) < 1e-4 then
		if ux * fx + uz * fz < 0 then
			ux, uz = -ux, -uz
		end
	elseif coil < 0 then
		ux, uz = -ux, -uz
	end
	return vector.create(ux, 0, uz)
end

local function step_conversation(
	t: Tug,
	dog: DogSim.Dog,
	human: HumanSim.Human,
	rope: RopeSim.Rope,
	dt: number
)
	local hard = t.tension >= TugSim.PATIENCE_HARD
	local s = t.state
	if s == Conv.CALM then
		human.paused = false
		if hard then
			t.patience = math.max(0, t.patience - TugSim.PATIENCE_DRAIN * dt)
			if t.patience < TugSim.WAIT_PATIENCE then
				t.state = Conv.WAIT
				t.state_timer = 0
			end
		else
			t.patience = math.min(1, t.patience + TugSim.PATIENCE_REFILL * dt)
		end
	elseif s == Conv.WAIT then
		human.paused = true
		local holding = dog.planted or t.tension >= TugSim.PATIENCE_HARD * TugSim.WAIT_RELEASE_MULT
		if not holding or rope.stretch <= 1 then
			t.state = Conv.CALM
			t.state_timer = 0
			human.paused = false
		else
			t.state_timer += dt
			t.patience = math.max(0, t.patience - TugSim.PATIENCE_DRAIN * dt)
			if t.patience <= TugSim.WARN_PATIENCE or t.state_timer >= TugSim.WAIT_MAX then
				t.state = Conv.WARN
				t.state_timer = 0
			end
		end
	elseif s == Conv.WARN then
		human.paused = true
		local holding = dog.planted or t.tension >= TugSim.PATIENCE_HARD * 0.5
		if not holding or rope.stretch <= 1 then
			t.state = Conv.CALM
			t.state_timer = 0
			human.paused = false
		else
			t.state_timer += dt
			if t.state_timer >= TugSim.CORRECT_WARN then
				t.state = Conv.YANK
				t.state_timer = 0
			end
		end
	elseif s == Conv.YANK then
		human.paused = true
		t.state_timer += dt
		local u = math.clamp(t.state_timer / TugSim.YANK_TIME, 0, 1)
		rope.rest = t.base_rest * (1 - (1 - TugSim.YANK_SHORTEN) * SimMath.sin(SimMath.PI * u))
		if t.state_timer >= TugSim.YANK_TIME then
			rope.rest = t.base_rest
			t.patience = 1
			t.state = Conv.GRACE
			t.state_timer = 0
			human.paused = false
		end
	elseif s == Conv.GRACE then
		human.paused = false
		t.patience = 1
		t.state_timer += dt
		if t.state_timer >= TugSim.CORRECT_GRACE then
			t.state = Conv.CALM
			t.state_timer = 0
		end
	end
end

local function flat_dir(v: vector): vector
	local d = vector.create(v.x, 0, v.z)
	if vector.dot(d, d) > 1e-8 then
		return Vec.normalized(d)
	end
	return d
end

function TugSim.step(
	t: Tug,
	dog: DogSim.Dog,
	human: HumanSim.Human,
	rope: RopeSim.Rope,
	intent: InputFrame.InputFrame,
	obs: Obs,
	grid: SolidGrid.SolidGrid,
	dt: number
)
	if t.state ~= Conv.YANK then
		t.base_rest = rope.rest
	end
	local over = math.max(0, rope.length - rope.rest)
	t.tension = math.min(over * TugSim.LEASH_K, TugSim.TENSION_CAP)
	step_conversation(t, dog, human, rope, dt)
	if t.state == Conv.YANK then
		over = math.max(0, rope.length - rope.rest)
		t.tension = math.min(over * TugSim.LEASH_K, TugSim.TENSION_CAP)
	end
	local moving = intent.x * intent.x + intent.z * intent.z > 0.01
	t.dog_mass = TugSim.DOG_MASS
		* (if dog.planted then TugSim.PLANT_GRIP elseif moving then TugSim.DOG_PULL_MULT else 1)
	t.human_mass = if t.state == Conv.YANK then TugSim.YANK_HUMAN_MASS else TugSim.HUMAN_MASS
	if t.tension > 0 then
		local inv_d = 1 / t.dog_mass
		local inv_h = 1 / t.human_mass
		local dog_share = inv_d / (inv_d + inv_h)
		local human_share = 1 - dog_share
		local e0, e1 = RopeSim.ends(rope)
		local dog_dir = flat_dir(e0)
		local human_dir = flat_dir(e1)
		if rope.nearest_pole > 0 then
			human_dir = TugSim.round_pole_dir(
				human_dir,
				human.position,
				obs,
				rope.nearest_pole,
				rope.nearest_pole_coil
			)
		end
		if dog.planted then
			t.dog_pull_vel = vector.zero
		else
			t.dog_pull_vel += dog_dir * (t.tension * dog_share * dt)
		end
		local pull_h = t.tension
			* human_share
			* TugSim.pole_shield(rope.contacts)
			* TugSim.pulley_mult(rope.static_winding)
		human.velocity += human_dir * (pull_h * dt)
	end
	-- A planted dog, or one the leash leaves alone, keeps no leash drag.
	if not dog.planted and (t.tension > 0 or Vec.length_squared(t.dog_pull_vel) > 1e-6) then
		t.dog_pull_vel *= SimMath.exp(-TugSim.DOG_PULL_DAMP * dt)
		dog.position += t.dog_pull_vel * dt
		DogSim.collide(dog, grid)
	else
		t.dog_pull_vel = vector.zero
	end
	if t.tension > 0 or Vec.length_squared(human.velocity) > 1e-6 then
		human.velocity *= SimMath.exp(-TugSim.HUMAN_PULL_DAMP * dt)
		human.position += human.velocity * dt
		HumanSim.collide(human, grid)
	else
		human.velocity = vector.zero
	end
end

local FORMAT = "<Bdddddddff"
-- The network's: single precision (SimWorld.state's wire).
local WIRE = (string.gsub(FORMAT, "d", "f"))

function TugSim.state(t: Tug, wire: boolean?): string
	return string.pack(
		if wire then WIRE else FORMAT,
		t.state,
		t.patience,
		t.state_timer,
		t.tension,
		t.base_rest,
		t.dog_mass,
		t.human_mass,
		t.dog_pull_vel.x,
		t.dog_pull_vel.y,
		t.dog_pull_vel.z
	)
end

-- Reads TugSim.state back from s at pos; returns the position after it.
function TugSim.load(t: Tug, s: string, pos: number, wire: boolean?): number
	local st, patience, timer, tension, base_rest, dog_mass, human_mass, vx, vy, vz, after =
		string.unpack(if wire then WIRE else FORMAT, s, pos)
	t.state = st
	t.patience = patience
	t.state_timer = timer
	t.tension = tension
	t.base_rest = base_rest
	t.dog_mass = dog_mass
	t.human_mass = human_mass
	t.dog_pull_vel = vector.create(vx, vy, vz)
	return after
end

return TugSim
