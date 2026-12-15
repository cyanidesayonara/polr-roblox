--!strict
-- Whirl and fling round a pole (PoLR 2 docs/specs/whirl.md): the other way a
-- coil comes off a lamppost. A planar orbit on the ground plane. Ported from
-- PoLR 2 sim/whirl_sim.gd.
local DogSim = require("./dog_sim")
local HumanSim = require("./human_sim")
local InputFrame = require("./input_frame")
local RopeObstacles = require("./rope_obstacles")
local RopeSim = require("./rope_sim")
local SimMath = require("./sim_math")
local SolidGrid = require("./solid_grid")
local TugSim = require("./tug_sim")
local Vec = require("./vec")

type Obs = RopeObstacles.RopeObstacles

local State = table.freeze({ IDLE = 0, WHIRLING = 1, FLUNG = 2, COOLDOWN = 3 })
local TAU = SimMath.TAU

export type Whirl = {
	state: number,
	arm_timer: number,
	timer: number,
	pole_id: number, -- 0 for none
	-- The pole's center on the ground plane, (x, z) as a vector's x and y.
	pole_center: vector,
	orbit_r: number,
	angle: number,
	spin_dir: number,
	omega: number,
	turn_budget: number,
	turns_done: number,
	fling_vel: vector,
}

local WhirlSim = {
	State = State,
	-- Arming is deliberate (a loop past a post whirled by accident in PoLR 2's
	-- playtest): a wrap, a hard pull and the dog herself straining, held.
	ARM_TIME = 0.6, -- s
	ARM_TURNS = 0.75, -- measured turns; about a lap and a quarter round the post
	ARM_TENSION = 18.0, -- m/s^2 to start arming, of TugSim.TENSION_CAP 23.5
	ARM_TENSION_HOLD = 15.0, -- m/s^2 to keep arming once started
	STRAIN_INPUT = 0.6, -- move magnitude that counts as pulling
	STRAIN_DOT = 0.5, -- cos of the widest angle between move and away-from-rope
	STRAIN_REACH = 0.3, -- m from the collar to the rope point that gives the pull
	REARM_TIME = 0.9, -- s
	ORBIT_RADIUS = 0.56, -- m (PoLR 1 38 px at 68 px = 1 m)
	ORBIT_PAD = 0.15, -- m beyond pole radius and HumanSim.RADIUS
	OMEGA_START = 5.0, -- rad/s
	OMEGA_ACCEL = 10.0, -- rad/s^2
	OMEGA_MAX = 12.0, -- rad/s
	FLING_MIN = 2.5, -- m/s
	FLING_MAX = 7.0, -- m/s
	-- The fling leaves the orbit this far outward of its tangent, so the
	-- human clears the post instead of skimming round it.
	FLING_OUT = 35 * (SimMath.PI / 180), -- Godot deg_to_rad
	TURN_BUDGET_MIN = 0.6, -- turns
	TURN_BUDGET_MAX = 2.5, -- turns
	TURN_BUDGET_SCALE = 1.4,
	WHIRL_TIMEOUT = 3.5, -- s
	FREE_SLIP_TIME = 1.2, -- s, a slower fling needs longer to slide the coil off
	FLING_DAMP = 3.5, -- 1/s
	FLING_STOP_SPEED = 0.5, -- m/s
	FLING_MAX_TIME = 2.0, -- s
	ORBIT_PULL_SPEED = 12.0, -- m/s cap on the pull into orbit
}

function WhirlSim.new(): Whirl
	local w = {} :: Whirl
	WhirlSim.reset(w)
	return w
end

function WhirlSim.reset(w: Whirl)
	w.state = State.IDLE
	w.arm_timer = 0
	w.timer = 0
	w.pole_id = 0
	w.pole_center = vector.zero
	w.orbit_r = WhirlSim.ORBIT_RADIUS
	w.angle = 0
	w.spin_dir = 1
	w.omega = 0
	w.turn_budget = WhirlSim.TURN_BUDGET_MIN
	w.turns_done = 0
	w.fling_vel = vector.zero
end

function WhirlSim.is_active(w: Whirl): boolean
	return w.state == State.WHIRLING or w.state == State.FLUNG
end

-- True while the dog pulls against the leash herself: moving away from
-- where the rope leaves her collar. A human walking off with a coiled
-- leash is not a whirl, and neither is a planted dog: she holds, the human
-- pulls.
function WhirlSim.dog_strains(
	dog: DogSim.Dog,
	intent: InputFrame.InputFrame,
	rope: RopeSim.Rope
): boolean
	if dog.planted then
		return false
	end
	local pts = rope.points
	if InputFrame.length(intent) < WhirlSim.STRAIN_INPUT or #pts < 2 then
		return false
	end
	local collar = pts[1]
	local px, pz = 0, 0
	for k = 2, #pts do
		local d = pts[k] - collar
		px, pz = d.x, d.z
		if math.sqrt(px * px + pz * pz) >= WhirlSim.STRAIN_REACH then
			break
		end
	end
	local pl = math.sqrt(px * px + pz * pz)
	if pl * pl < 1e-6 then
		return false
	end
	local ml = InputFrame.length(intent)
	return (intent.x / ml) * (-px / pl) + (intent.z / ml) * (-pz / pl) >= WhirlSim.STRAIN_DOT
end

local function along(w: Whirl): (number, number)
	return -SimMath.sin(w.angle) * w.spin_dir, SimMath.cos(w.angle) * w.spin_dir
end

local function step_idle(
	w: Whirl,
	human: HumanSim.Human,
	rope: RopeSim.Rope,
	tug: TugSim.Tug,
	strain: boolean,
	obs: Obs,
	dt: number
)
	local turns = math.max(math.abs(rope.nearest_pole_coil) / TAU, math.abs(rope.static_winding))
	local np = rope.nearest_pole
	local ready = np > 0
		and np <= RopeObstacles.size(obs)
		and RopeObstacles.is_pole(obs, np)
		and turns >= WhirlSim.ARM_TURNS
		and tug.tension >= (if w.arm_timer <= 0
			then WhirlSim.ARM_TENSION
			else WhirlSim.ARM_TENSION_HOLD)
		and strain
	if not ready then
		w.arm_timer = math.max(0, w.arm_timer - dt)
		return
	end
	w.arm_timer += dt
	if w.arm_timer < WhirlSim.ARM_TIME then
		return
	end
	w.pole_id = np
	w.pole_center = obs.center[np]
	w.orbit_r =
		math.max(WhirlSim.ORBIT_RADIUS, obs.radius[np] + HumanSim.RADIUS + WhirlSim.ORBIT_PAD)
	w.angle = SimMath.atan2(human.position.z - w.pole_center.y, human.position.x - w.pole_center.x)
	-- Unwind direction: opposite whichever measure carried the larger coil.
	local coil = if math.abs(rope.nearest_pole_coil) / TAU >= math.abs(rope.static_winding)
		then rope.nearest_pole_coil
		else rope.static_winding
	w.spin_dir = if coil >= 0 then -1 else 1
	w.turn_budget = math.clamp(
		turns * WhirlSim.TURN_BUDGET_SCALE,
		WhirlSim.TURN_BUDGET_MIN,
		WhirlSim.TURN_BUDGET_MAX
	)
	w.turns_done = 0
	w.omega = WhirlSim.OMEGA_START
	w.timer = 0
	w.arm_timer = 0
	local ax, az = along(w)
	human.facing = vector.create(ax, 0, az)
	w.state = State.WHIRLING
	rope.whirl = true
	human.paused = true
	human.velocity = vector.zero
	-- A whirl can start mid-yank: the yank eases rope.rest in and keeps the
	-- full reel in base_rest, so the reel comes back before the tug forgets.
	rope.rest = tug.base_rest
	TugSim.reset(tug, tug.base_rest)
end

local function step_whirling(
	w: Whirl,
	human: HumanSim.Human,
	rope: RopeSim.Rope,
	grid: SolidGrid.SolidGrid,
	dt: number
)
	rope.whirl = true
	human.paused = true
	w.omega = math.min(WhirlSim.OMEGA_MAX, w.omega + WhirlSim.OMEGA_ACCEL * dt)
	local d_ang = w.omega * dt
	w.angle += w.spin_dir * d_ang
	w.turns_done += d_ang / TAU
	w.timer += dt
	local target = vector.create(
		w.pole_center.x + SimMath.cos(w.angle) * w.orbit_r,
		human.position.y,
		w.pole_center.y + SimMath.sin(w.angle) * w.orbit_r
	)
	human.position = Vec.move_toward(human.position, target, WhirlSim.ORBIT_PULL_SPEED * dt)
	-- Facing runs along the orbit; the hand follows the leash, not the facing.
	local ax, az = along(w)
	human.facing = vector.create(ax, 0, az)
	HumanSim.collide(human, grid)
	if w.turns_done >= w.turn_budget or w.timer >= WhirlSim.WHIRL_TIMEOUT then
		local frac = math.clamp(
			(w.omega - WhirlSim.OMEGA_START) / (WhirlSim.OMEGA_MAX - WhirlSim.OMEGA_START),
			0,
			1
		)
		local ox, oz = SimMath.cos(w.angle), SimMath.sin(w.angle)
		local co, so = SimMath.cos(WhirlSim.FLING_OUT), SimMath.sin(WhirlSim.FLING_OUT)
		local heading = Vec.normalized(vector.create(ax * co + ox * so, 0, az * co + oz * so))
		w.fling_vel = heading * SimMath.lerpf(WhirlSim.FLING_MIN, WhirlSim.FLING_MAX, frac)
		human.facing = heading
		rope.whirl = false
		rope.free_slip = WhirlSim.FREE_SLIP_TIME
		w.state = State.FLUNG
		w.timer = 0
	end
end

local function step_flung(w: Whirl, human: HumanSim.Human, grid: SolidGrid.SolidGrid, dt: number)
	human.paused = true
	local want = human.position + w.fling_vel * dt
	human.position = want
	HumanSim.collide(human, grid)
	local px, pz = human.position.x - want.x, human.position.z - want.z
	if px * px + pz * pz > 1e-6 then
		local pl = math.sqrt(px * px + pz * pz)
		local nx, nz = px / pl, pz / pl
		local vx, vz = w.fling_vel.x, w.fling_vel.z
		local into = vx * nx + vz * nz
		if into < 0 then
			vx -= nx * into
			vz -= nz * into
		end
		w.fling_vel = vector.create(vx * 0.5, 0, vz * 0.5)
	end
	if Vec.length_squared(w.fling_vel) > 1e-6 then
		human.facing = Vec.normalized(w.fling_vel)
	end
	w.fling_vel *= SimMath.exp(-WhirlSim.FLING_DAMP * dt)
	w.timer += dt
	if
		vector.magnitude(w.fling_vel) < WhirlSim.FLING_STOP_SPEED
		or w.timer >= WhirlSim.FLING_MAX_TIME
	then
		w.fling_vel = vector.zero
		human.paused = false
		w.state = State.COOLDOWN
		w.timer = 0
	end
end

function WhirlSim.step(
	w: Whirl,
	human: HumanSim.Human,
	rope: RopeSim.Rope,
	tug: TugSim.Tug,
	strain: boolean,
	obs: Obs,
	grid: SolidGrid.SolidGrid,
	dt: number
)
	local s = w.state
	if s == State.IDLE then
		step_idle(w, human, rope, tug, strain, obs, dt)
	elseif s == State.WHIRLING then
		step_whirling(w, human, rope, grid, dt)
	elseif s == State.FLUNG then
		step_flung(w, human, grid, dt)
	elseif s == State.COOLDOWN then
		w.timer += dt
		if w.timer >= WhirlSim.REARM_TIME then
			w.state = State.IDLE
			w.timer = 0
			w.arm_timer = 0
		end
	end
end

local FORMAT = "<Bddi4ffddddddfff"
-- The network's: single precision (SimWorld.state's wire).
local WIRE = (string.gsub(FORMAT, "d", "f"))

function WhirlSim.state(w: Whirl, wire: boolean?): string
	return string.pack(
		if wire then WIRE else FORMAT,
		w.state,
		w.arm_timer,
		w.timer,
		w.pole_id,
		w.pole_center.x,
		w.pole_center.y,
		w.orbit_r,
		w.angle,
		w.spin_dir,
		w.omega,
		w.turn_budget,
		w.turns_done,
		w.fling_vel.x,
		w.fling_vel.y,
		w.fling_vel.z
	)
end

-- Reads WhirlSim.state back from s at pos; returns the position after it.
function WhirlSim.load(w: Whirl, s: string, pos: number, wire: boolean?): number
	local st, arm, timer, pole, cx, cy, orbit, angle, spin, omega, budget, done, fx, fy, fz, after =
		string.unpack(if wire then WIRE else FORMAT, s, pos)
	w.state = st
	w.arm_timer = arm
	w.timer = timer
	w.pole_id = pole
	w.pole_center = vector.create(cx, cy, 0)
	w.orbit_r = orbit
	w.angle = angle
	w.spin_dir = spin
	w.omega = omega
	w.turn_budget = budget
	w.turns_done = done
	w.fling_vel = vector.create(fx, fy, fz)
	return after
end

return WhirlSim
