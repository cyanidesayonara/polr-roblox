--!strict
-- What a whole world costs: P full pairs (dog, human, leash, tug, whirl and
-- the stretch cap) in the grey-box plaça of bench_rope, each human walking
-- the ring and each dog running laps round her human, sprinting now and then,
-- stepped at 120 Hz. Prints milliseconds per 60 Hz server frame (two world
-- steps) for 4, 6, 8 and 12 pairs. Run from the repo root:
--   lune run tools/bench_world
local DogSim = require("../src/sim/dog_sim")
local HumanSim = require("../src/sim/human_sim")
local InputFrame = require("../src/sim/input_frame")
local Kind = require("../src/sim/kind")
local RopeSim = require("../src/sim/rope_sim")
local SimClock = require("../src/sim/sim_clock")
local SimWorld = require("../src/sim/sim_world")
local Solid = require("../src/sim/solid")
local TugSim = require("../src/sim/tug_sim")
local WhirlSim = require("../src/sim/whirl_sim")

local SECONDS = 10
local v = vector.create

-- A 30 m plaça: paving, a ring of lampposts, benches between them, a fountain.
local solids = {
	Solid.make("paving", Kind.new("paving", "ground", "none"), v(0, -0.1, 0), v(15, 0.1, 15)),
}
local lamp = Kind.new("lamp", "pole", "wrap")
local bench = Kind.new("bench", "box", "snag", "low")
for k = 0, 11 do
	local a = k / 12 * 2 * math.pi
	table.insert(
		solids,
		Solid.make(`lamp{k}`, lamp, v(math.cos(a) * 8, 2, math.sin(a) * 8), v(0.08, 2, 0.08))
	)
	local b = a + math.pi / 12
	table.insert(
		solids,
		Solid.make(
			`bench{k}`,
			bench,
			v(math.cos(b) * 10, 0.225, math.sin(b) * 10),
			v(0.9, 0.225, 0.3),
			-b
		)
	)
end
table.insert(
	solids,
	Solid.make("fountain", Kind.new("fountain", "box", "slip"), v(0, 0.4, 0), v(2, 0.4, 2))
)
local layout = { ground_y = 0, solids = solids, loose = {}, anchors = {} }

local function ring(r: number, from: number): { vector }
	local out = {}
	for k = 1, 96 do
		local a = from + k / 24 * 2 * math.pi
		table.insert(out, v(math.cos(a) * r, 0, math.sin(a) * r))
	end
	return out
end

-- Returns ms per frame, whirls and yanks.
local function run(pairs: number): (number, number, number)
	-- The plaça has no spawn anchors: the bench places its pairs itself.
	local w = SimWorld.new(0, layout :: any)
	for p = 1, pairs do
		local a = p / pairs * 2 * math.pi
		local h = HumanSim.new()
		HumanSim.start(h, v(math.cos(a) * 6, 0, math.sin(a) * 6), ring(6, a))
		w.humans[p] = h
		w.dogs[p] = DogSim.new(h.position + v(2, 0, 0))
		w.ropes[p] = RopeSim.new()
		RopeSim.reset(w.ropes[p], DogSim.collar(w.dogs[p]), HumanSim.hand(h))
		w.tugs[p] = TugSim.new()
		w.whirls[p] = WhirlSim.new()
	end
	local steps = SECONDS * SimClock.HZ
	local inputs = {}
	local whirls, yanks = 0, 0
	local t0 = os.clock()
	for s = 1, steps do
		for p = 1, pairs do
			-- Laps round her human 2.5 m out, either way, sprinting a third
			-- of the time.
			local d = w.dogs[p].position - w.humans[p].position
			local l = math.max(math.sqrt(d.x * d.x + d.z * d.z), 1e-3)
			local dir = if p % 2 == 0 then 1 else -1
			local g = (2.5 - l) * 2
			local sprint = if (s // 240 + p) % 3 == 0 then InputFrame.SPRINT else 0
			inputs[p] =
				InputFrame.make(-d.z / l * dir + d.x / l * g, d.x / l * dir + d.z / l * g, sprint)
		end
		SimWorld.step(w, inputs)
		for p = 1, pairs do
			if w.whirls[p].state == 1 then
				whirls += 1
			end
			if w.tugs[p].state == 3 then
				yanks += 1
			end
		end
	end
	local secs = os.clock() - t0
	return secs / steps * 1000 * 2, whirls * SimClock.DT, yanks * SimClock.DT
end

run(2) -- warm up
for _, pairs in { 4, 6, 8, 12 } do
	local best = math.huge
	local whirl_s, yank_s = 0, 0
	for _ = 1, 3 do
		local ms, ws, ys = run(pairs)
		best = math.min(best, ms)
		whirl_s, yank_s = ws, ys
	end
	print(
		string.format(
			"%2d pairs: %.3f ms per 60 Hz frame (%.1f%% of a frame); %.1f s whirling, %.1f s yanking in %d s",
			pairs,
			best,
			best / (1000 / 60) * 100,
			whirl_s,
			yank_s,
			SECONDS
		)
	)
end
