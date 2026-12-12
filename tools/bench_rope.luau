--!strict
-- What the rope costs: P ropes in a grey-box plaça, each dog circling her own
-- human past lampposts, benches and each other, stepped at 120 Hz. Prints
-- milliseconds per 60 Hz server frame (two rope steps) for 4, 6, 8 and 12
-- pairs. Run from the repo root: lune run tools/bench_rope
local Kind = require("../src/sim/kind")
local RopeObstacles = require("../src/sim/rope_obstacles")
local RopePoints = require("../src/sim/rope_points")
local RopeSim = require("../src/sim/rope_sim")
local SimClock = require("../src/sim/sim_clock")
local Solid = require("../src/sim/solid")

local SECONDS = 10
local v = vector.create

-- A 30 m plaça: a ring of lampposts, benches between them, a fountain box.
local solids = {}
local lamp = Kind.new("lamp", "pole", "wrap")
local bench = Kind.new("bench", "box", "snag")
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
local obs = RopeObstacles.from_solids(solids)

-- Returns ms per frame and the share of rope steps touching an obstacle.
local function run(pairs: number): (number, number)
	local ropes = {}
	local humans = {}
	for p = 1, pairs do
		local a = p / pairs * 2 * math.pi
		humans[p] = v(math.cos(a) * 6, 0, math.sin(a) * 6)
		ropes[p] = RopeSim.new()
		RopeSim.reset(ropes[p], humans[p] + v(3, 0.35, 0), humans[p] + v(0, 0.9, 0))
	end
	local steps = SECONDS * SimClock.HZ
	local bodies: { RopePoints.Body } = {}
	local touching = 0
	local t0 = os.clock()
	for s = 1, steps do
		local t = s * SimClock.DT
		table.clear(bodies)
		local dogs = {}
		for p = 1, pairs do
			-- Each human walks the ring; each dog circles her human 3 m out.
			local a = p / pairs * 2 * math.pi + t * 0.15
			humans[p] = v(math.cos(a) * 6, 0, math.sin(a) * 6)
			local d = t * (1 + p * 0.1)
			dogs[p] = humans[p] + v(math.cos(d) * 3.5, 0, math.sin(d) * 3.5)
			table.insert(bodies, { x = dogs[p].x, y = 0.55, z = dogs[p].z, w = 0.22 })
			table.insert(bodies, { x = humans[p].x, y = 1.75, z = humans[p].z, w = 0.28 })
		end
		for p = 1, pairs do
			RopeSim.step(
				ropes[p],
				dogs[p] + v(0, 0.35, 0),
				humans[p] + v(0, 0.9, 0),
				obs,
				bodies,
				2 * p - 1,
				2 * p
			)
			if ropes[p].contacts > 0 then
				touching += 1
			end
		end
	end
	local secs = os.clock() - t0
	return secs / steps * 1000 * 2, touching / (steps * pairs)
end

run(2) -- warm up
for _, pairs in { 4, 6, 8, 12 } do
	local best = math.huge
	local share = 0
	for _ = 1, 3 do
		local ms, touching = run(pairs)
		best = math.min(best, ms)
		share = touching
	end
	print(
		string.format(
			"%2d pairs: %.3f ms per 60 Hz frame (%.1f%% of a frame), %d%% of rope steps touching something",
			pairs,
			best,
			best / (1000 / 60) * 100,
			share * 100
		)
	)
end
