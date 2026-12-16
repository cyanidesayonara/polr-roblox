--!strict
-- A soak run (docs/TOOLING.md, The soak): seeded random play for thousands
-- of ticks, with the sim's promises checked after every tick. It finds what
-- a person would find by fooling around, before Santtu fools around. The
-- same seed gives the same run, so a breach is reproduced by its seed.
-- After PoLR 2 tests/lib/soak.gd; its camera check has no sim here.
local Collide = require("../../src/sim/collide")
local DogSim = require("../../src/sim/dog_sim")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local RopeObstacles = require("../../src/sim/rope_obstacles")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("./street")
local T = require("../../src/sim/rope_tuning")
local TugSim = require("../../src/sim/tug_sim")
local WhirlSim = require("../../src/sim/whirl_sim")
local Replay = require("./replay")

local PLACA = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))

local v2 = vector.create

local Soak = {
	FLOOR_TOL = 0.05, -- m a rope point may sit under its floor
	-- Ticks in a row a point may sit under it: the rope finds its floors
	-- once a step, so a point crossing a kerb mid-step is a tick late.
	FLOOR_TICKS = 2,
	SOLID_TOL = 0.05, -- m a rope point may sit inside a solid
	BODY_TOL = 0.02, -- m push_out may move a body that should be clear
	STRETCH_TOL = 0.05, -- share of the reel past STRETCH_CAP
	-- Ticks in a row over it: the cap runs after stretch is measured.
	OVERSTRETCH_TICKS = 12,
	-- m a body may move on the ground in one tick (30 m/s): a fling
	-- reaches 0.06, and on a leash on a solid the stretch cap adds at most
	-- SimWorld.CAP_STEP. Past it a body pops (BACKLOG item 30); measured up
	-- to 0.23 over 40 soak runs, 0.81 before the cap's step limit.
	TICK_MOVE = 0.25,
	-- m a whirling or flung human may: the orbit or the fling carries her
	-- while the cap pulls her toward the dog, and limiting the cap there
	-- leaves the dog pulled back past the leash (the leash matrix). Only
	-- while the leash is held is her cap move limited
	-- (SimWorld.WHIRL_HELD_STEP): it swung her 0.70 m round a bench.
	-- Measured up to 0.45 whirling and 0.36 flung over 104 runs, while she
	-- spins at 12 rad/s or flies.
	WHIRL_TICK_MOVE = 0.5,
	SWITCH_MIN = 0.3, -- s the monkey keeps one behavior
	SWITCH_MAX = 3.0,
	POLE_SEEK = 8.0, -- m: circle only a pole this near
	CIRCLE_MIN = 0.6, -- m beyond the pole's radius
	CIRCLE_MAX = 1.6,
	-- What a soak must have done, over all its runs, to prove anything.
	COVERAGE = { "contact", "wrap", "whirl", "fling", "yank" },
	-- The layouts a soak plays, and how their humans walk.
	LAYOUTS = { "street", "plaza", "placa" },
}

export type Breach = { invariant: string, tick: number, detail: string }

export type Run = {
	layout: string,
	players: number,
	seed: number,
	seconds: number,
	world: SimWorld.SimWorld,
	replay: Replay.Replay,
	breaches: { Breach },
	seen: { [string]: boolean },
	coverage: { [string]: number },
	-- Per pair: ticks in a row a rope point was under its floor, over the cap.
	under: { number },
	over: { number },
	whirling: { number },
	-- Each body's place at the last check: dogs, then humans.
	was: { vector },
	monkeys: { Monkey },
	slabs: { number },
	determinism: number, -- first differing tick when replayed, or -1
}

type Monkey = {
	rng: number,
	walk_only: boolean, -- never sprints: players have no sprint button
	mode: string,
	left: number, -- s until the next switch
	dir: vector,
	sprint: boolean,
	plant_at: number, -- s left when tug starts planting, -1 never
	pole: number,
	radius: number,
	spin: number,
}

-- A 32-bit linear congruential generator: exact in doubles, the same
-- everywhere.
local function next_u(m: Monkey): number
	m.rng = (m.rng * 1664525 + 1013904223) % 4294967296
	return m.rng / 4294967296
end

local function between(m: Monkey, a: number, b: number): number
	return a + (b - a) * next_u(m)
end

local function nearest_pole(w: SimWorld.SimWorld, p: vector): number
	local o = w.rope_obstacles
	local best, best_d = 0, Soak.POLE_SEEK
	for i = 1, RopeObstacles.size(o) do
		if RopeObstacles.is_pole(o, i) then
			local d = vector.magnitude(v2(p.x, p.z, 0) - o.center[i])
			if d < best_d then
				best, best_d = i, d
			end
		end
	end
	return best
end

local WHIRL_NAMES = {
	[WhirlSim.State.IDLE] = "no whirl",
	[WhirlSim.State.WHIRLING] = "whirling",
	[WhirlSim.State.FLUNG] = "flung",
	[WhirlSim.State.COOLDOWN] = "whirl cooling down",
}

local MODES = { "wander", "circle", "tug", "sit" }

local function switch(m: Monkey, w: SimWorld.SimWorld, i: number)
	m.mode = MODES[math.floor(next_u(m) * #MODES) + 1]
	m.left = between(m, Soak.SWITCH_MIN, Soak.SWITCH_MAX)
	local a = next_u(m) * 2 * math.pi
	m.dir = v2(math.cos(a), 0, math.sin(a))
	m.sprint = next_u(m) < 0.3 and not m.walk_only
	m.plant_at = if next_u(m) < 0.5 then m.left * between(m, 0.2, 0.8) else -1
	m.spin = if next_u(m) < 0.5 then 1 else -1
	m.pole = 0
	if m.mode == "circle" then
		m.pole = nearest_pole(w, w.dogs[i].position)
		if m.pole == 0 then
			m.mode = "wander"
		else
			m.radius = w.rope_obstacles.radius[m.pole]
				+ between(m, Soak.CIRCLE_MIN, Soak.CIRCLE_MAX)
			m.left = math.max(m.left, 1.5) -- long enough to get round
		end
	end
end

local function drive(m: Monkey, w: SimWorld.SimWorld, i: number): InputFrame.InputFrame
	m.left -= SimClock.DT
	if m.left <= 0 then
		switch(m, w, i)
	end
	local sprint = if m.sprint then InputFrame.SPRINT else 0
	local dog = w.dogs[i]
	if m.mode == "wander" then
		return InputFrame.make(m.dir.x, m.dir.z, sprint)
	elseif m.mode == "circle" then
		local c = w.rope_obstacles.center[m.pole]
		local dx, dz = dog.position.x - c.x, dog.position.z - c.y
		local d = math.max(math.sqrt(dx * dx + dz * dz), 0.01)
		local rx, rz = dx / d, dz / d
		local pull = math.clamp((m.radius - d) * 2, -1, 1)
		return InputFrame.make(-rz * m.spin + rx * pull, rx * m.spin + rz * pull, sprint)
	elseif m.mode == "tug" then
		local h = w.humans[i].position
		local dx, dz = dog.position.x - h.x, dog.position.z - h.z
		local d = math.max(math.sqrt(dx * dx + dz * dz), 0.01)
		local plant = if m.plant_at >= 0 and m.left <= m.plant_at then InputFrame.PLANT else 0
		return InputFrame.make(dx / d, dz / d, plant)
	end
	return InputFrame.make(0, 0, if m.plant_at >= 0 then InputFrame.PLANT else 0)
end

local function world_for(layout: string, players: number): SimWorld.SimWorld
	if layout == "placa" then
		return SimWorld.new(players, PLACA, { loop_route = true, alternate = true })
	end
	return Street.world(players, if layout == "plaza" then Street.PLAZA else Street.STREET)
end

-- A run that checks a world something else steps (a PartyHost's, with
-- bots): Soak.check after every tick, no monkeys and no replay.
function Soak.watch(w: SimWorld.SimWorld, layout: string, seed: number): Run
	local players = #w.dogs
	local r: Run = {
		layout = layout,
		players = players,
		seed = seed,
		seconds = 0,
		world = w,
		replay = Replay.new(players),
		breaches = {},
		seen = {},
		coverage = {},
		under = {},
		over = {},
		whirling = {},
		was = {},
		monkeys = {},
		slabs = {},
		determinism = -1,
	}
	for _, k in Soak.COVERAGE do
		r.coverage[k] = 0
	end
	for i = 1, #w.rope_obstacles.ground_top do
		table.insert(r.slabs, i)
	end
	for _ = 1, players do
		table.insert(r.under, 0)
		table.insert(r.over, 0)
		table.insert(r.whirling, 0)
	end
	return r
end

-- walk_only: monkeys that never sprint, as players cannot (the same draws,
-- so a seed's run differs only where it sprinted).
function Soak.new(
	layout: string,
	players: number,
	seed: number,
	seconds: number,
	walk_only: boolean?
): Run
	local r = Soak.watch(world_for(layout, players), layout, seed)
	r.seconds = seconds
	for i = 1, players do
		local m: Monkey = {
			rng = (seed * 7919 + i * 104729) % 4294967296,
			walk_only = walk_only == true,
			mode = "sit",
			left = 0,
			dir = vector.zero,
			sprint = false,
			plant_at = -1,
			pole = 0,
			radius = 0,
			spin = 1,
		}
		table.insert(r.monkeys, m)
	end
	return r
end

local function breach(r: Run, invariant: string, detail: string)
	if r.seen[invariant] then
		return
	end
	r.seen[invariant] = true
	table.insert(r.breaches, { invariant = invariant, tick = r.world.tick, detail = detail })
end

local function finite(x: number): boolean
	return x == x and math.abs(x) < 1e6
end

local function finite_v(p: vector): boolean
	return finite(p.x) and finite(p.y) and finite(p.z)
end

local function fmt(p: vector): string
	return string.format("(%.2f, %.2f, %.2f)", p.x, p.y, p.z)
end

local function check_body(r: Run, what: string, p: vector, radius: number, height: number)
	local fixed = Collide.push_out(r.world.solids, p, radius, height)
	local d = vector.magnitude(fixed - p)
	if d > Soak.BODY_TOL then
		breach(
			r,
			"bodies outside solids",
			string.format("%s at %s is %.3f m inside a solid", what, fmt(p), d)
		)
	end
end

local function check_rope(r: Run, i: number)
	local w = r.world
	local rope = w.ropes[i]
	local o = w.rope_obstacles
	local pts = rope.points
	for k, p in pts do
		if not finite_v(p) then
			breach(r, "finite", `pair {i} rope point {k} is {fmt(p)}`)
			return
		end
	end
	if not (finite(rope.length) and finite(rope.stretch)) then
		breach(r, "finite", `pair {i} rope length {rope.length}, stretch {rope.stretch}`)
		return
	end
	local under = false
	for k = 2, #pts - 1 do
		local p = pts[k]
		local floor = RopeObstacles.floor_at(o, r.slabs, v2(p.x, p.z, 0))
		if p.y < floor - Soak.FLOOR_TOL then
			under = true
			if r.under[i] + 1 >= Soak.FLOOR_TICKS then
				breach(
					r,
					"rope above its floor",
					string.format(
						"pair %d point %d at %s is %.3f m under its floor",
						i,
						k,
						fmt(p),
						floor - p.y
					)
				)
			end
		end
		local flat = v2(p.x, p.z, 0)
		for j = 1, RopeObstacles.size(o) do
			if p.y >= o.top[j] or p.y <= o.bottom[j] then
				continue
			end
			if vector.magnitude(flat - o.center[j]) > o.reach[j] then
				continue
			end
			local d = RopeObstacles.distance(o, j, flat)
			if d < -Soak.SOLID_TOL then
				breach(
					r,
					"rope outside solids",
					string.format(
						"pair %d point %d at %s is %.3f m inside obstacle %d",
						i,
						k,
						fmt(p),
						-d,
						j
					)
				)
			end
		end
	end
	r.under[i] = if under then r.under[i] + 1 else 0
	local tug = w.tugs[i]
	local reel = if tug.state == TugSim.Conv.YANK then tug.base_rest else rope.rest
	local cap = reel * (T.STRETCH_CAP + Soak.STRETCH_TOL)
	if rope.length > cap then
		r.over[i] += 1
		if r.over[i] > Soak.OVERSTRETCH_TICKS then
			breach(
				r,
				"the leash holds",
				string.format(
					"pair %d leash %.2f m on a %.2f m reel for %d ticks (%s, coiled %.1f turns, %d contacts)",
					i,
					rope.length,
					reel,
					r.over[i],
					WHIRL_NAMES[w.whirls[i].state] or "?",
					rope.static_winding,
					rope.contacts
				)
			)
		end
	else
		r.over[i] = 0
	end
	if rope.contacts > 0 then
		r.coverage.contact += 1
	end
	if math.abs(rope.static_winding) >= 1 then
		r.coverage.wrap += 1
	end
end

-- Every promise, once per invariant per run.
function Soak.check(r: Run)
	local w = r.world
	for i = 1, r.players do
		local dog, human = w.dogs[i], w.humans[i]
		if not (finite_v(dog.position) and finite_v(dog.velocity)) then
			breach(r, "finite", `dog {i} at {fmt(dog.position)} moving {fmt(dog.velocity)}`)
		end
		if not (finite_v(human.position) and finite_v(human.velocity)) then
			breach(r, "finite", `human {i} at {fmt(human.position)} moving {fmt(human.velocity)}`)
		end
		if not finite(w.tugs[i].tension) then
			breach(r, "finite", `pair {i} tension {w.tugs[i].tension}`)
		end
		for k, body in { dog.position, human.position } do
			local j = if k == 1 then i else r.players + i
			local q = r.was[j]
			if q ~= nil then
				local d = vector.magnitude(vector.create(body.x - q.x, 0, body.z - q.z))
				local spun = k == 2 and WhirlSim.is_active(w.whirls[i])
				if d > (if spun then Soak.WHIRL_TICK_MOVE else Soak.TICK_MOVE) then
					local what = if k == 1 then "dog" else "human"
					breach(r, "no pops", string.format("%s %d moved %.3f m in a tick", what, i, d))
				end
			end
			r.was[j] = body
		end
		check_body(r, `dog {i}`, dog.position, DogSim.RADIUS, DogSim.HEIGHT)
		check_body(r, `human {i}`, human.position, HumanSim.RADIUS, HumanSim.HEIGHT)
		check_rope(r, i)
		local whirl = w.whirls[i]
		if whirl.state == WhirlSim.State.WHIRLING then
			r.whirling[i] += 1
			r.coverage.whirl += 1
			if r.whirling[i] * SimClock.DT > WhirlSim.WHIRL_TIMEOUT + 2 * SimClock.DT then
				breach(
					r,
					"whirls end",
					string.format("pair %d whirling for %.2f s", i, r.whirling[i] * SimClock.DT)
				)
			end
		else
			r.whirling[i] = 0
		end
		if whirl.state == WhirlSim.State.FLUNG then
			r.coverage.fling += 1
		end
		if w.tugs[i].state == TugSim.Conv.YANK then
			r.coverage.yank += 1
		end
	end
end

-- One tick: the monkeys choose, the world steps, every promise is checked.
function Soak.step(r: Run)
	local frame = {}
	for i, m in r.monkeys do
		frame[i] = drive(m, r.world, i)
	end
	Replay.step(r.replay, r.world, frame)
	Soak.check(r)
end

-- Plays the run, checking every tick, then replays its inputs into a
-- fresh world: it must match at every checkpoint.
function Soak.run(r: Run)
	for _ = 1, math.round(r.seconds * SimClock.HZ) do
		Soak.step(r)
	end
	r.determinism = Replay.verify(r.replay, world_for(r.layout, r.players))
	if r.determinism >= 0 then
		breach(r, "determinism", `the replay first differs at tick {r.determinism}`)
	end
end

-- One line a breach, with the command that plays the run again.
function Soak.describe(r: Run): { string }
	local out = {}
	for _, b in r.breaches do
		table.insert(
			out,
			`{r.layout}, {r.players} pair(s), seed {r.seed}, tick {b.tick}: {b.invariant}: {b.detail}`
				.. ` (lune run tools/soak --layout={r.layout} --players={r.players} --seed={r.seed} --seconds={r.seconds})`
		)
	end
	return out
end

return Soak
