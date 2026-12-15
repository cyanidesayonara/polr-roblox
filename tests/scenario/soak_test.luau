--!strict
-- The short soak (docs/TOOLING.md, The soak): a few seeded runs of random
-- play on each layout, every promise checked every tick, and proof that
-- the runs did the things that break leashes. The long soak is
-- `lune run tools/soak`.
local Soak = require("../lib/soak")
local T = require("../lib/t")

-- Layout, pairs, seed: 15 s each.
local RUNS = {
	{ "street", 1, 1 },
	{ "street", 1, 2 },
	{ "street", 2, 3 },
	{ "plaza", 1, 4 },
	{ "placa", 2, 5 },
	{ "placa", 4, 6 },
}

T.test("random play keeps every promise and covers wraps, whirls, flings and yanks", function()
	local covered: { [string]: number } = {}
	for _, k in Soak.COVERAGE do
		covered[k] = 0
	end
	for _, run in RUNS do
		local r = Soak.new(run[1], run[2], run[3], 15)
		Soak.run(r)
		T.eq(table.concat(Soak.describe(r), "\n"), "", `{run[1]}, seed {run[3]}`)
		for _, k in Soak.COVERAGE do
			covered[k] += r.coverage[k]
		end
	end
	for _, k in Soak.COVERAGE do
		T.ok(covered[k] > 0, `some ticks with a {k}`)
	end
end)

-- Found by the first long soak: whirled round a lamp, the human could not
-- take the stretch of a dog running off, and the cap held her as the
-- anchor, so the leash stayed at 1.3 times its reel and the human shook.
T.test("a dog running off from a whirl meets the cap", function()
	local r = Soak.new("street", 1, 8, 25)
	Soak.run(r)
	T.eq(table.concat(Soak.describe(r), "\n"), "", "street, seed 8")
end)

-- Found by the second long soak: a flung human (street, seed 10) and a
-- leash riding over a box (plaza, seed 6) make the dog the anchor, and a
-- solid stopped the human, so neither end took the stretch and the dog ran
-- on past her leash. Seed 7 on plaza flung the human into a solid he
-- bounced off from tick to tick, so he never read as stopped while the
-- leash ran past its cap.
T.test("a pinned human leaves the cap to the dog", function()
	for _, run in { { "street", 1, 10, 110 }, { "plaza", 2, 6, 108 }, { "plaza", 2, 7, 65 } } do
		local r = Soak.new(run[1], run[2], run[3], run[4])
		Soak.run(r)
		T.eq(table.concat(Soak.describe(r), "\n"), "", `{run[1]}, seed {run[3]}`)
	end
end)

T.test("the checks catch what they look for", function()
	local function invariants(r: Soak.Run): string
		local seen = {}
		for _, b in r.breaches do
			table.insert(seen, b.invariant)
		end
		table.sort(seen)
		return table.concat(seen, ", ")
	end
	local r = Soak.new("street", 1, 1, 1)
	Soak.check(r)
	T.eq(invariants(r), "", "a fresh world keeps them all")

	local w = r.world
	-- A rope point inside the first pole, half a meter up.
	local o = w.rope_obstacles
	local pole = 0
	for j = 1, #o.center do
		if o.shape[j] == 1 then
			pole = j
			break
		end
	end
	T.ok(pole > 0, "the street has a pole")
	w.ropes[1].points[5] = vector.create(o.center[pole].x, 0.5, o.center[pole].y)
	-- A rope point a meter under the pavement, for two ticks.
	w.ropes[1].points[8] = vector.create(w.dogs[1].position.x, -1, w.dogs[1].position.z)
	-- The dog inside the same pole, a teleport: a pop.
	w.dogs[1].position = vector.create(o.center[pole].x, 0, o.center[pole].y)
	-- The leash at twice its reel, past the ticks it may spend over.
	w.ropes[1].length = w.ropes[1].rest * 2
	for _ = 1, Soak.OVERSTRETCH_TICKS + 1 do
		Soak.check(r)
	end
	T.eq(
		invariants(r),
		"bodies outside solids, no pops, rope above its floor, rope outside solids, the leash holds",
		"each caught"
	)
	T.eq(#Soak.describe(r), 5, "once each, however many ticks")

	w.humans[1].position = vector.create(0 / 0, 0, 0)
	Soak.check(r)
	T.ok(string.find(invariants(r), "finite", 1, true) ~= nil, "a NaN caught")
end)

return T
