--!strict
-- Tió de Nadal (docs/rounds/tio-de-nadal.md): where he sits, which barks
-- count, how many presents a verse earns, where they land, picking one up
-- and giving it to your human, a pair leaving with one in its mouth, the
-- message, and four bots playing a whole round with every sim promise
-- kept.
local Collide = require("../../src/sim/collide")
local DogSim = require("../../src/sim/dog_sim")
local Layout = require("../../src/sim/layout")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Soak = require("../lib/soak")
local TioHost = require("../../src/sim/tio_host")
local TioRound = require("../../src/sim/tio_round")
local Vec = require("../../src/sim/vec")
local placa_doc = require("../../src/sim/layouts/grey_placa")
local T = require("../lib/t")

local SEED = 2412
local DT = SimClock.DT
local AT = TioRound.AT
local FAR = vector.create(15, 0, 24) -- a loop corner, far from him

-- Steps r to the end of the verse it is in, nobody near a present.
local function end_verse(r: TioRound.TioRound, dogs: { vector })
	local verses = r.verses
	while r.verses == verses do
		TioRound.step(r, dogs, dogs, DT)
	end
end

T.test("he sits off the loop, clear of everything, a dog's reach round him free", function()
	local w = SimWorld.new(0, Layout.from_doc(placa_doc))
	for a = 0, 330, 30 do
		local p = AT
			+ vector.create(math.cos(math.rad(a)), 0, math.sin(math.rad(a)))
				* TioRound.SING_REACH
		local out = Collide.push_out_near(w.solid_grid, p, DogSim.RADIUS, 1)
		T.ok(Vec.flat_distance(out, p) < 1e-6, `a dog can stand {a} degrees round him`)
	end
	-- Off the humans' loop: no human walks past him on his own.
	for _, corner in { vector.create(15, 0, 16), vector.create(25, 0, 16) } do
		T.ok(Vec.flat_distance(corner, AT) > 4, "a dog must tow her human over")
	end
end)

T.test("a bark counts only near him, BARK_GAP apart, BARKS_MAX a verse", function()
	local r = TioRound.new(2, SEED)
	T.ok(not TioRound.bark(r, 1, FAR), "too far to be heard")
	local near = AT + vector.create(1, 0, 0)
	T.ok(TioRound.bark(r, 1, near), "heard")
	T.ok(not TioRound.bark(r, 1, near), "not twice at once")
	local counted = 1
	for _ = 1, 10 * SimClock.HZ do
		TioRound.step(r, { FAR, FAR }, { FAR, FAR }, DT)
		if r.verses > 0 then
			break
		end
		if TioRound.bark(r, 1, near) then
			counted += 1
		end
	end
	T.eq(counted, TioRound.BARKS_MAX, "BARKS_MAX counted in a verse")
	T.eq(r.sung[1], 0, "a fresh verse starts at nothing")
	T.eq(r.sung_total[1], TioRound.BARKS_MAX, "the round keeps the total")
	T.ok(not TioRound.bark(r, 3, near), "a pair not in the round is not heard")
end)

T.test(
	"a silent verse drops nothing; a sung one drops BASE and one for every PER_PRESENT barks",
	function()
		local r = TioRound.new(4, SEED)
		T.eq(TioRound.due(r), 0, "nothing due")
		end_verse(r, { FAR, FAR, FAR, FAR })
		T.eq(#r.presents, 0, "a silent verse drops nothing")
		r.sung = { 4, 4, 1, 0 }
		T.eq(TioRound.due(r), TioRound.BASE + 9 // TioRound.PER_PRESENT, "nine barks")
		r.sung = { 4, 4, 4, 4 }
		T.eq(TioRound.due(r), math.min(TioRound.VERSE_MAX, TioRound.BASE + 16 // 3), "capped")
		end_verse(r, { FAR, FAR, FAR, FAR })
		T.eq(#r.presents, TioRound.VERSE_MAX, "the verse drops what it earned")
		T.eq(r.dropped, TioRound.VERSE_MAX, "and says so")
		for _, p in r.presents do
			local d = Vec.flat_distance(p.position, AT)
			T.ok(
				d >= TioRound.SCATTER_MIN - 1e-4 and d <= TioRound.SCATTER_MAX + 1e-4,
				`present {p.id} {d} m off`
			)
		end
		-- The ground fills up no further than GROUND_MAX.
		for _ = 1, 4 do
			r.sung = { 4, 4, 4, 4 }
			end_verse(r, { FAR, FAR, FAR, FAR })
		end
		T.eq(#r.presents, TioRound.GROUND_MAX, "GROUND_MAX lying about at most")
	end
)

T.test("the same seed drops the same presents in the same places", function()
	local function drops(seed: number): string
		local r = TioRound.new(2, seed)
		r.sung = { 4, 4 }
		end_verse(r, { FAR, FAR })
		local out = {}
		for _, p in r.presents do
			table.insert(out, `{p.kind} {p.position.x} {p.position.z}`)
		end
		return table.concat(out, ";")
	end
	T.eq(drops(SEED), drops(SEED), "deterministic")
	T.ok(drops(SEED) ~= drops(SEED + 1), "another seed, other places")
end)

T.test("a dog picks up the present she stands on and gives it at her human's feet", function()
	local r = TioRound.new(2, SEED)
	local spot = AT + vector.create(3, 0, 0)
	table.insert(r.presents, { id = 50, kind = "box", position = spot, carrier = 0 })
	table.insert(r.presents, { id = 51, kind = "torro", position = spot, carrier = 0 })
	TioRound.step(r, { spot, FAR }, { FAR, FAR }, DT)
	T.ok(r.carrying[1] == 50 or r.carrying[1] == 51, "she has one in her mouth")
	local held = r.carrying[1]
	TioRound.step(r, { spot, FAR }, { FAR, FAR }, DT)
	T.eq(r.carrying[1], held, "one at a time")
	local home = FAR + vector.create(1, 0, 0)
	TioRound.step(r, { home, FAR }, { FAR, FAR }, DT)
	T.eq(r.carrying[1], 0, "given")
	T.eq(#r.given, 1, "a gift")
	local points = if r.given[1].kind == "box" then TioRound.POINTS_BOX else TioRound.POINTS_TORRO
	T.eq(r.scores[1], points, "points for it")
	T.eq(#r.presents, 1, "gone from the plaça")
	-- Another pair's human is no use.
	TioRound.step(r, { spot, FAR }, { FAR, FAR }, DT)
	TioRound.step(r, { AT + vector.create(0, 0, 3), FAR }, { FAR, AT + vector.create(0, 0, 3) }, DT)
	T.ok(r.carrying[1] ~= 0, "not given to someone else's human")
end)

T.test("a pair leaving drops what it carried; the pairs after it move up", function()
	local r = TioRound.new(3, SEED)
	local spot = AT + vector.create(3, 0, 0)
	local other = AT + vector.create(-3, 0, 0)
	table.insert(r.presents, { id = 7, kind = "torro", position = spot, carrier = 0 })
	table.insert(r.presents, { id = 8, kind = "box", position = other, carrier = 0 })
	TioRound.step(r, { spot, FAR, other }, { FAR, FAR, FAR }, DT)
	T.eq(r.carrying[1], 7, "pair 1 has the torró")
	T.eq(r.carrying[3], 8, "pair 3 the box")
	local gone_at = vector.create(30, 0, 12)
	TioRound.leave(r, 1, gone_at)
	T.eq(#r.scores, 2, "two pairs left")
	T.eq(r.presents[1].carrier, 0, "the torró is down")
	T.ok(Vec.flat_distance(r.presents[1].position, gone_at) < 1e-4, "where its dog stood")
	T.eq(r.presents[2].carrier, 2, "the box's dog is pair 2 now")
	T.eq(r.carrying[2], 8, "and still has it")
end)

T.test("the message carries players, presents and what just happened", function()
	local h = TioHost.new(SEED)
	TioHost.join(h, 11)
	TioHost.join(h, 22)
	local r = h.round
	r.elapsed = 30
	r.verse_t = 5.5
	r.sung = { 3, 1 }
	r.scores = { 4, 7 }
	table.insert(
		r.presents,
		{ id = 3, kind = "box", position = vector.create(27, 0, 13), carrier = 0 }
	)
	table.insert(
		r.presents,
		{ id = 4, kind = "torro", position = vector.create(1, 0, 1), carrier = 2 }
	)
	r.carrying[2] = 4
	h.sang = { 11 }
	h.given = { { id = 22, kind = "box" } }
	h.dropped = 2
	local s = TioHost.read(TioHost.message(h))
	T.eq(s.phase, "playing", "playing")
	T.ok(math.abs(s.left - (TioRound.LENGTH - 30)) < 1e-3, "time left")
	T.ok(math.abs(s.verse_t - 5.5) < 1e-3, "into the verse")
	T.eq(s.due, TioRound.BASE + 1, "four barks: one more")
	T.eq(s.players[1].id, 11, "first id")
	T.eq(s.players[1].points, 4, "points")
	T.eq(s.players[1].sung, 3, "barks this verse")
	T.eq(s.players[1].carrying, 0, "empty mouth")
	T.eq(s.players[2].carrying, 1, "a torró")
	T.eq(#s.presents, 1, "the carried one is not on the ground")
	T.eq(s.presents[1].kind, "box", "a box")
	T.ok(math.abs(s.presents[1].x - 27) < 1e-4 and math.abs(s.presents[1].z - 13) < 1e-4, "where")
	T.eq(s.dropped, 2, "dropped")
	T.eq(s.sang[1], 11, "who sang")
	T.eq(s.given[1].id, 22, "who gave")
	T.eq(s.given[1].kind, "box", "what")
	local again = TioHost.read(TioHost.message(h))
	T.eq(#again.sang + #again.given + again.dropped, 0, "said once")
end)

T.test(
	"four bots play a whole round of Tió de Nadal, singing and giving, keeping every promise",
	function()
		local h = PartyHost.new("A", SEED, { locked = "Tio", bots_alone = true })
		T.eq(h.mode, "Tio", "locked to Tió de Nadal")
		T.eq(#h.tio.ids, 4, "four pairs")
		local world = (h.scheme.world :: () -> any)()
		local run = Soak.watch(world, "placa", SEED)
		local r = h.tio.round
		local dropped = 0
		for _ = 1, (TioRound.LENGTH + 10) * SimClock.HZ do
			local v = r.verses
			PartyHost.step(h)
			Soak.check(run)
			if r.verses > v then
				dropped += r.dropped
			end
			if r.over then
				break
			end
		end
		T.ok(r.over, "the round ends")
		T.eq(table.concat(Soak.describe(run), "\n"), "", "promises kept")
		local total = 0
		for i in h.tio.ids do
			T.ok(r.sung_total[i] >= 8, `bot {i} sings ({r.sung_total[i]})`)
			T.ok(r.scores[i] >= 5, `bot {i} gives presents ({r.scores[i]} points)`)
			total += r.scores[i]
		end
		print(
			`  tió de nadal: four bots scored {total} from {dropped} presents in {r.verses} verses`
		)
		T.ok(dropped >= 30, "he drops plenty")
		T.eq(h.tio.rest, TioHost.REST, "the scoreboard shows")
	end
)

return T
