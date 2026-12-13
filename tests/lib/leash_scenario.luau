--!strict
-- Scripted leash play on PoLR 2's test street and plaza: each scenario sets
-- up one or two pairs and steers the dogs tick by tick from the world's
-- state, the way a player would, while a LeashProbe per pair measures what
-- the leash does. The matrix test asserts on the numbers. Ported from PoLR 2
-- tests/lib/leash_scenario.gd.
local DogSim = require("../../src/sim/dog_sim")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local LeashProbe = require("./leash_probe")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("./street")
local Tuning = require("../../src/sim/rope_tuning")
local WhirlSim = require("../../src/sim/whirl_sim")

local v = vector.create
local LAP_RADIUS = 1.0 -- m round a post
local ORBIT = 1.6 -- m round a person
local HEEL = v(-1.2, 0, 0.8) -- m from the human, behind and to the right
-- The gap between table_1 and chair_1b, from the chair's center: 0.175 m
-- between their faces, narrower than the dog.
local TERRACE_GAP = v(-0.3125, 0, 0)
-- Open paving 55 m out on the plaza, where single precision is coarse.
local OPEN_PLAZA = v(57.5, 0.15, 13.0)

local LeashScenario = {
	-- Every scenario, in report order.
	ALL = {
		"heel",
		"circle_human",
		"circle_human_still",
		"lamp_pass",
		"whirl_ccw",
		"whirl_cw",
		"whirl_then_play",
		"whirl_twice",
		"bollard_weave",
		"snub_lamp",
		"pair_cross",
		"terrace_snag",
		"pull_far",
	},
}

local ON_PLAZA = { terrace_snag = true, pull_far = true }

export type Scenario = {
	name: string,
	seconds: number,
	world: SimWorld.SimWorld,
	layout: Layout.Layout,
	probes: { LeashProbe.Probe },
	-- Seconds into the run when pair 1's rope first rode over a snag box, or -1.
	lifted_at: number,
	phase: number,
	center: vector,
	sweep: { c: vector, last: number, swept: number },
	clock: number,
}

local function move(x: number, z: number): InputFrame.InputFrame
	return InputFrame.make(x, z)
end

local function post(s: Scenario, id: string): vector
	local solid = Layout.solid(s.layout, id) :: any
	return v(solid.center.x, Street.SIDEWALK_Y, solid.center.z)
end

local function place(s: Scenario, i: number, human_at: vector, route: { vector }, dog_at: vector)
	local w = s.world
	HumanSim.start(w.humans[i], human_at, route)
	w.dogs[i].position = dog_at
	RopeSim.reset(w.ropes[i], DogSim.collar(w.dogs[i]), HumanSim.hand(w.humans[i]))
end

local function flat_len(a: vector, b: vector): number
	return math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
end

-- Lays pair i's rope from the collar through via (ground points) to the
-- hand, evenly by length, its height running from one end's to the other's.
local function thread(s: Scenario, i: number, via: { vector })
	local w = s.world
	local rope = w.ropes[i]
	local a = DogSim.collar(w.dogs[i])
	local b = HumanSim.hand(w.humans[i])
	local line = { a }
	for _, p in via do
		table.insert(line, v(p.x, 0, p.z))
	end
	table.insert(line, b)
	local total = 0
	for k = 1, #line - 1 do
		total += flat_len(line[k], line[k + 1])
	end
	local n = Tuning.N
	for j = 0, n - 1 do
		local want = total * j / (n - 1)
		local k = 1
		local seg = flat_len(line[1], line[2])
		while k < #line - 1 and want > seg do
			want -= seg
			k += 1
			seg = flat_len(line[k], line[k + 1])
		end
		local f = math.clamp(want / math.max(seg, 1e-6), 0, 1)
		local at = line[k] + (line[k + 1] - line[k]) * f
		rope.points[j + 1] = v(at.x, a.y + (b.y - a.y) * (j / (n - 1)), at.z)
	end
	rope.points[1] = a
	rope.points[n] = b
	for j = 1, n do
		rope.prev[j] = rope.points[j]
	end
end

local function laps(s: Scenario, dog: DogSim.Dog): number
	return Street.laps(s.sweep, dog.position)
end

local function restart_sweep(s: Scenario, dog: DogSim.Dog)
	s.sweep = Street.sweep(dog.position, s.center)
end

local function setup(s: Scenario)
	local spawn = Layout.anchor(s.layout, "spawn_human")
	local walk = { spawn + v(30, 0, 0) }
	local name = s.name
	if name == "heel" then
		s.seconds = 12
		place(s, 1, spawn, walk, spawn + HEEL)
	elseif name == "circle_human" then
		s.seconds = 12
		place(s, 1, spawn, walk, spawn + v(0, 0, ORBIT))
	elseif name == "circle_human_still" then
		s.seconds = 10
		place(s, 1, spawn, {}, spawn + v(0, 0, ORBIT))
	elseif name == "lamp_pass" or name == "snub_lamp" then
		s.seconds = 10
		s.center = post(s, "lamp_s1")
		place(
			s,
			1,
			s.center + v(-3, 0, 1),
			{ s.center + v(20, 0, 1) },
			s.center + v(0, 0, LAP_RADIUS)
		)
	elseif string.sub(name, 1, 5) == "whirl" then
		s.seconds = if name == "whirl_twice" then 16 else 10
		s.center = post(s, "lamp_s1")
		place(s, 1, s.center + v(-3, 0, 1), {}, s.center + v(0, 0, LAP_RADIUS))
	elseif name == "bollard_weave" then
		s.seconds = 14
		place(s, 1, spawn, walk, spawn + HEEL)
	elseif name == "pair_cross" then
		s.seconds = 12
		place(s, 1, spawn, walk, spawn + HEEL)
		local other = spawn + v(2.5, 0, 0)
		place(s, 2, other, { walk[1] + v(2.5, 0, 0) }, other + v(0, 0, -ORBIT))
	elseif name == "terrace_snag" then
		-- PoLR 2's PR 24 playtest trap: the dog north of the chair, the leash
		-- down the gap between the chair and its table and under the chair to
		-- the human, east, who walks on east while the dog strains north-east:
		-- both ends pull it round the chair one way.
		s.seconds = 8
		local chair = post(s, "chair_1b")
		local gap = chair + TERRACE_GAP
		local human_at = chair + v(4.1, 0, -2)
		place(s, 1, human_at, { human_at + v(10, 0, 0) }, chair + v(-0.15, 0, 0.52))
		thread(s, 1, { gap + v(0, 0, 0.3), gap + v(0, 0, -0.26), chair + v(0, 0, -0.3) })
	elseif name == "pull_far" then
		-- A dog dragging her standing human north-west across open paving, far
		-- enough out that a cap move of a micrometer rounds away.
		s.seconds = 4
		place(s, 1, OPEN_PLAZA, {}, OPEN_PLAZA + v(-1, 0, 1))
	else
		error(`no leash scenario {name}`)
	end
	restart_sweep(s, s.world.dogs[1])
end

-- Laps the post 1.5 times, then pulls east: what arms a whirl.
local function whirl_input(s: Scenario, dog: DogSim.Dog, dir: number): (number, number)
	if s.phase == 0 and laps(s, dog) < 1.5 then
		return Street.lap(dog.position, s.center, LAP_RADIUS, dir)
	end
	s.phase = math.max(s.phase, 1)
	return 1, 0
end

-- A whirl, then back to the post for a second one once the cooldown ends.
local function twice(s: Scenario, dog: DogSim.Dog): (number, number)
	local st = s.world.whirls[1].state
	if s.phase == 0 then
		local x, z = whirl_input(s, dog, 1)
		s.phase = if laps(s, dog) < 1.5 then 0 else 1
		return x, z
	elseif s.phase == 1 then
		if st == WhirlSim.State.COOLDOWN then
			s.phase = 2
		end
		return 1, 0
	elseif s.phase == 2 then
		if st == WhirlSim.State.IDLE then
			s.phase = 3
			restart_sweep(s, dog)
		end
		return 1, 0
	elseif s.phase == 3 then
		if flat_len(dog.position, s.center) > LAP_RADIUS + 0.4 then
			s.sweep.last = Street.angle(dog.position, s.center)
			return Street.toward(dog.position, s.center + v(0, 0, LAP_RADIUS))
		end
		if laps(s, dog) < 1.5 then
			return Street.lap(dog.position, s.center, LAP_RADIUS, 1)
		end
		s.phase = 4
	end
	return 1, 0
end

-- Weaves round the three bollards, then heels.
local function weave(s: Scenario, dog: DogSim.Dog, human: HumanSim.Human): (number, number)
	local marks = {}
	local off = 0.6
	for _, id in { "bollard_1", "bollard_2", "bollard_3" } do
		table.insert(marks, post(s, id) + v(0, 0, off))
		off = -off
	end
	if s.phase < #marks then
		local goal = marks[s.phase + 1]
		if flat_len(dog.position, goal) < 0.3 then
			s.phase += 1
		end
		return Street.toward(dog.position, goal)
	end
	return Street.toward(dog.position, human.position + HEEL)
end

local function inputs(s: Scenario): { InputFrame.InputFrame }
	local w = s.world
	local out = {}
	for _ = 1, #w.dogs do
		table.insert(out, InputFrame.IDLE)
	end
	local dog = w.dogs[1]
	local human = w.humans[1]
	local name = s.name
	local x, z = 0, 0
	if name == "heel" or name == "pair_cross" then
		x, z = Street.toward(dog.position, human.position + HEEL)
		-- Dog 1 runs two laps round the other pair's human, then heels.
		if name == "pair_cross" and s.clock >= 1 and s.clock <= 7 then
			x, z = Street.lap(dog.position, w.humans[2].position, ORBIT * 0.8, 1)
		end
	elseif name == "circle_human" or name == "circle_human_still" then
		if s.clock < 7 then
			x, z = Street.lap(dog.position, human.position, ORBIT, 1)
		else
			x, z = Street.toward(dog.position, human.position + HEEL)
		end
	elseif name == "lamp_pass" then
		if laps(s, dog) < 1.5 then
			x, z = Street.lap(dog.position, s.center, LAP_RADIUS, 1)
		else
			x, z = Street.toward(dog.position, human.position + HEEL)
		end
	elseif name == "snub_lamp" then
		if laps(s, dog) < 1 then
			x, z = Street.lap(dog.position, s.center, LAP_RADIUS, 1)
		else
			out[1] = InputFrame.make(0, 0, InputFrame.PLANT)
			return out
		end
	elseif name == "whirl_ccw" or name == "whirl_cw" then
		x, z = whirl_input(s, dog, if name == "whirl_ccw" then 1 else -1)
	elseif name == "whirl_then_play" then
		if s.phase < 2 then
			x, z = whirl_input(s, dog, 1)
			if w.whirls[1].state == WhirlSim.State.COOLDOWN then
				s.phase = 2
			end
		else
			x, z = Street.lap(dog.position, human.position, ORBIT, -1)
		end
	elseif name == "whirl_twice" then
		x, z = twice(s, dog)
	elseif name == "bollard_weave" then
		x, z = weave(s, dog, human)
	elseif name == "terrace_snag" then
		x, z = 0.7, 0.7
	elseif name == "pull_far" then
		x, z = -0.7, 0.7
	end
	out[1] = move(x, z)
	return out
end

function LeashScenario.new(name: string): Scenario
	local lay = Street.layout(if ON_PLAZA[name] then Street.PLAZA else Street.STREET)
	local pairs = if name == "pair_cross" then 2 else 1
	local s: Scenario = {
		name = name,
		seconds = 10,
		world = SimWorld.new(pairs, lay),
		layout = lay,
		probes = {},
		lifted_at = -1,
		phase = 0,
		center = vector.zero,
		sweep = { c = vector.zero, last = 0, swept = 0 },
		clock = 0,
	}
	for i = 1, pairs do
		table.insert(s.probes, LeashProbe.new(i))
	end
	setup(s)
	for _, p in s.probes do
		LeashProbe.start(p, s.world)
	end
	return s
end

function LeashScenario.run(s: Scenario, on_tick: ((w: SimWorld.SimWorld) -> ())?)
	for _ = 1, math.round(s.seconds * SimClock.HZ) do
		local frame = inputs(s)
		SimWorld.step(s.world, frame)
		s.clock += SimClock.DT
		for i, p in s.probes do
			LeashProbe.sample(p, s.world, frame[i])
		end
		if s.lifted_at < 0 and s.world.ropes[1].lift > 0 then
			s.lifted_at = s.clock
		end
		if on_tick then
			on_tick(s.world)
		end
	end
end

return LeashScenario
