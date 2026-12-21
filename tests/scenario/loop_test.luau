--!strict
-- La volta (docs/rounds/the-loop.md): the course and the meters walked
-- round it, finishing places and points, the message, a human who steps
-- out for a steady pull (and loses the time to a hard one), a client that
-- predicts its human only when it hurries him as the server does, and four
-- bots racing a whole round with every sim promise kept.
local FakeNet = require("../lib/fake_net")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local LoopHost = require("../../src/sim/loop_host")
local LoopRound = require("../../src/sim/loop_round")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Soak = require("../lib/soak")
local Street = require("../lib/street")
local TugSim = require("../../src/sim/tug_sim")
local placa_doc = require("../../src/sim/layouts/grey_placa")
local T = require("../lib/t")

local SEED = 5150
local DT = SimClock.DT

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

T.test("the course is the plaça's 36 m loop, measured from its first corner", function()
	T.eq(LoopRound.lap(), 36, "a lap")
	T.eq(LoopRound.distance(), 108, "three laps")
	T.ok(near(LoopRound.at(vector.create(20, 0, 16)), 5), "halfway along the north side")
	T.ok(near(LoopRound.at(vector.create(25, 0, 20)), 14), "halfway down the east side")
	T.ok(near(LoopRound.at(vector.create(20, 0, 15)), 5), "a meter off the loop reads the same")
	for _, s in { 0, 3.5, 10, 17.25, 30, 35.9 } do
		local p = LoopRound.point(s)
		T.ok(near(LoopRound.at(p), s, 1e-4), `point and at agree at {s} m`)
	end
	local _, dir = LoopRound.point(12)
	T.ok(near(dir.z, 1), "the east side runs south")
	T.ok(near(LoopRound.at(LoopRound.point(37)), 1, 1e-4), "past a lap wraps")
end)

T.test("meters walked: forward counts, back takes off, a jump counts little", function()
	local r = LoopRound.new(2)
	-- Pair 1 walks a lap and a bit from the second corner; pair 2 walks
	-- back a meter from the first, over the wrap.
	local function step(a: vector, b: vector)
		LoopRound.step(r, { a, b }, DT)
	end
	local steps = 400
	for k = 0, steps do
		step(LoopRound.point(10 + 37 * k / steps), LoopRound.point(-k / steps))
	end
	T.ok(near(r.walked[1], 37, 1e-3), `a lap and a meter ({r.walked[1]})`)
	T.ok(near(r.walked[2], -1, 1e-3), `a meter back ({r.walked[2]})`)
	-- Flung across the loop's middle, a human lands 18 m round from where
	-- he was: he gets MOST_A_TICK of it.
	local before = r.walked[1]
	step(LoopRound.point(47 + 18), LoopRound.point(-1))
	T.ok(r.walked[1] - before <= LoopRound.MOST_A_TICK + 1e-9, "the jump is capped")
	T.eq(LoopRound.standing(r, 1), 1, "pair 1 leads")
	T.eq(LoopRound.standing(r, 2), 2, "pair 2 trails")
end)

T.test("pairs finish in order, score places and quarters, and the rest get CLOSE", function()
	local r = LoopRound.new(3)
	r.walked = { 107.99, 50, 107.9 }
	r.last_at = { 0, 0, 0 }
	local still = LoopRound.point(0)
	local a = LoopRound.point(0.05)
	LoopRound.step(r, { a, still, still }, DT)
	T.eq(r.place[1], 1, "pair 1 is in first")
	T.eq(r.place[3], 0, "pair 3 not yet")
	local b = LoopRound.point(0.2)
	LoopRound.step(r, { a, still, b }, DT)
	T.eq(r.place[3], 2, "pair 3 second")
	T.eq(#r.finishes, 2, "two finishes")
	T.eq(LoopRound.points(r, 1), 12 + LoopRound.PLACES[1], "quarters and first place")
	T.eq(LoopRound.points(r, 2), 5, "five quarters, no place")
	T.eq(r.scores[3], 12 + LoopRound.PLACES[2], "scores kept up")
	T.ok(not r.over, "the last pair still races")
	for _ = 1, (LoopRound.CLOSE + 0.1) * SimClock.HZ do
		LoopRound.step(r, { a, still, b }, DT)
	end
	T.ok(r.over, "over CLOSE s after the winner")
	T.eq(LoopRound.leader(r), 1, "the winner leads")
	LoopRound.leave(r, 1)
	T.eq(r.place[2], 2, "a leaver's place goes, the others' stand")
end)

T.test("the message carries meters, standings, places, points and a finish once", function()
	local h = LoopHost.new(1)
	LoopHost.join(h, 11)
	LoopHost.join(h, 22)
	h.round.walked = { 40, 108 }
	h.round.place = { 0, 1 }
	h.round.finished = 1
	table.insert(h.round.finishes, { pair = 2, place = 1, at = 70 })
	table.insert(h.finish_ids, 22)
	local s = LoopHost.read(LoopHost.message(h))
	T.eq(s.phase, "playing", "playing with two")
	T.eq(#s.players, 2, "two players")
	T.eq(s.players[1].walked, 40, "meters")
	T.eq(s.players[1].standing, 2, "second")
	T.eq(s.players[2].place, 1, "in first")
	T.eq(s.players[2].points, LoopRound.points(h.round, 2), "points")
	T.eq(s.finish and s.finish.id, 22, "the finish, by id")
	T.eq(s.finish and s.finish.place, 1, "and its place")
	T.eq(LoopHost.read(LoopHost.message(h)).finish, nil, "a finish is sent once")
end)

-- One pair on the plaça walks three laps of the course; dog: how she tows
-- him (nil for at heel). Returns seconds a lap and yanks.
local function laps(
	eager: number,
	dog: ((w: SimWorld.SimWorld) -> InputFrame.InputFrame)?
): (number, number)
	local w = SimWorld.new(1, Layout.from_doc(placa_doc), PartyHost.OPTIONS)
	SimWorld.walk(w, LoopRound.COURSE)
	w.eager = eager
	local r = LoopRound.new(1)
	local yanks, was = 0, TugSim.Conv.CALM
	for t = 1, 200 * SimClock.HZ do
		SimWorld.step(w, { if dog then dog(w) else InputFrame.IDLE })
		local s = w.tugs[1].state
		if s ~= was and s == TugSim.Conv.YANK then
			yanks += 1
		end
		was = s
		LoopRound.step(r, { w.humans[1].position }, DT)
		if r.place[1] > 0 then
			return t / SimClock.HZ / LoopRound.LAPS, yanks
		end
	end
	return math.huge, yanks
end

-- A dog runs on down the course while the leash's tension is under share
-- of what tries her human's patience, and stands while it is over.
local function towing(share: number): (w: SimWorld.SimWorld) -> InputFrame.InputFrame
	return function(w)
		local d, h = w.dogs[1].position, w.humans[1].position
		if w.tugs[1].tension > share * TugSim.PATIENCE_HARD then
			return InputFrame.IDLE
		end
		local x, z = Street.toward(d, LoopRound.point(LoopRound.at(h) + 7))
		return InputFrame.make(x, z, 0)
	end
end

T.test(
	'"Come on!" hurries a racing human, once every HURRY_COOL s, and rides in the state',
	function()
		local h = LoopHost.new(1)
		LoopHost.join(h, 11)
		LoopHost.join(h, 22)
		local w = SimWorld.new(2, Layout.from_doc(placa_doc), PartyHost.OPTIONS)
		SimWorld.walk(w, LoopRound.COURSE)
		local function index(id: number): number
			return if id == 11 then 1 elseif id == 22 then 2 else 0
		end
		LoopHost.bark(h, 11, w, index)
		T.ok(near(w.humans[1].hurry_timer, LoopRound.HURRY), "he hurries")
		T.eq(w.humans[2].hurry_timer, 0, "the other human does not")
		w.humans[1].hurry_timer = 0
		LoopHost.bark(h, 11, w, index)
		T.eq(w.humans[1].hurry_timer, 0, "not again so soon")
		h.round.elapsed += LoopRound.HURRY_COOL
		LoopHost.bark(h, 11, w, index)
		T.ok(w.humans[1].hurry_timer > 0, "again after HURRY_COOL")
		local s = LoopHost.read(LoopHost.message(h))
		T.eq(table.concat(s.hurried, ","), "11,11", "the message says who")
		T.eq(#LoopHost.read(LoopHost.message(h)).hurried, 0, "once")
		h.round.place[2] = 1
		h.round.elapsed += LoopRound.HURRY_COOL
		LoopHost.bark(h, 22, w, index)
		T.eq(w.humans[2].hurry_timer, 0, "a finished pair is done hurrying")
		-- The hurry is part of the world's state, so a client's copy has it.
		local copy = SimWorld.new(2, Layout.from_doc(placa_doc), PartyHost.OPTIONS)
		SimWorld.walk(copy, LoopRound.COURSE)
		SimWorld.load(copy, SimWorld.state(w))
		T.ok(
			near(copy.humans[1].hurry_timer, w.humans[1].hurry_timer, 0.006),
			"the hurry travels, to a hundredth"
		)
		-- And a hurried human walks HURRY_BOOST faster while it lasts.
		local function walked(hurry: number): number
			local x = SimWorld.new(1, Layout.from_doc(placa_doc), PartyHost.OPTIONS)
			SimWorld.walk(x, LoopRound.COURSE)
			x.humans[1].hurry_timer = hurry
			local from = LoopRound.at(x.humans[1].position)
			for _ = 1, SimClock.HZ do
				SimWorld.step(x, { InputFrame.IDLE })
			end
			return LoopRound.at(x.humans[1].position) - from
		end
		local plain, quick = walked(0), walked(5)
		T.ok(
			quick > plain * (1 + HumanSim.HURRY_BOOST * 0.8),
			`hurried {quick} m against {plain} m`
		)
	end
)

T.test("a human steps out for a steady pull, and a hard one loses the time", function()
	local heel = laps(LoopRound.EAGER)
	local steady, steady_yanks = laps(LoopRound.EAGER, towing(0.9))
	local hard, hard_yanks = laps(LoopRound.EAGER, towing(1.3))
	local unanswered = laps(0, towing(0.9))
	print(
		string.format(
			"  loop: a lap at heel %.1f s, steady pull %.1f s, hard pull %.1f s (%d yanks), steady without eager %.1f s",
			heel,
			steady,
			hard,
			hard_yanks,
			unanswered
		)
	)
	T.eq(steady_yanks, 0, "a steady pull never tries his patience to a yank")
	T.ok(
		steady < heel * 0.84,
		`a steady pull wins by a fifth or more ({steady} s against {heel} s)`
	)
	T.ok(hard > steady * 1.2, `a hard pull is slower than a steady one ({hard} s)`)
	T.ok(hard_yanks >= 3, `a hard pull is yanked back ({hard_yanks})`)
	T.ok(steady < unanswered * 0.9, "the eager human is what makes the pull pay")
end)

T.test("with eager off a human walks exactly as before, whatever the leash", function()
	local w = SimWorld.new(1, Layout.from_doc(placa_doc), PartyHost.OPTIONS)
	local tow = towing(0.9)
	for _ = 1, 10 * SimClock.HZ do
		SimWorld.step(w, { tow(w) })
		T.eq(SimWorld.pace(w, 1), 1, "pace stays 1")
	end
end)

T.test("a client hurrying its human as the server does predicts him", function()
	local function session(client_hurries: boolean): number
		local s = FakeNet.new(Layout.from_doc(placa_doc), PartyHost.OPTIONS)
		local worst = 0
		FakeNet.add(s, 0.1, 0, function(c, t)
			local sw = s.server.world
			SimWorld.walk(sw, LoopRound.COURSE)
			sw.eager = LoopRound.EAGER
			local w = c.world :: SimWorld.SimWorld
			SimWorld.walk(w, LoopRound.COURSE)
			w.eager = if client_hurries then LoopRound.EAGER else 0
			local i = c.slot
			if t > 2 then
				local e = c.human_err[i]
				worst = math.max(worst, if e then vector.magnitude(e) else 0)
			end
			local h = w.humans[i].position
			local x, z = Street.toward(w.dogs[i].position, LoopRound.point(LoopRound.at(h) + 6.2))
			return InputFrame.make(x, z, 0)
		end)
		FakeNet.run(s, 20, 2)
		return worst
	end
	local hurrying = session(true)
	local not_hurrying = session(false)
	T.ok(hurrying < 0.001, `her human is corrected by {hurrying} m`)
	T.ok(not_hurrying > 0.02, `a client that does not hurry him is caught ({not_hurrying} m)`)
end)

T.test("four bots race a whole round of The loop, finishing, keeping every promise", function()
	local h = PartyHost.new("A", SEED, { locked = "Loop", bots_alone = true })
	T.eq(h.mode, "Loop", "locked to The loop")
	T.eq(#h.loop.ids, 4, "four pairs")
	local world = (h.scheme.world :: () -> any)()
	local run = Soak.watch(world, "placa", SEED)
	local r = h.loop.round
	for _ = 1, (LoopRound.LENGTH + 10) * SimClock.HZ do
		PartyHost.step(h)
		Soak.check(run)
		if r.over then
			break
		end
	end
	T.ok(r.over, "the race ends")
	T.eq(table.concat(Soak.describe(run), "\n"), "", "promises kept")
	T.eq(r.finished, 4, "every bot finishes")
	local first = r.finishes[1]
	print(
		string.format(
			"  loop: four bots, the winner in %.1f s (%.1f s a lap)",
			first.at,
			first.at / 3
		)
	)
	T.ok(first.at < 26.7 * LoopRound.LAPS * 0.9, "bots tow their humans faster than heel")
	for k, f in r.finishes do
		T.eq(f.place, k, `finish {k} in order`)
	end
	T.eq(h.loop.rest, LoopHost.REST, "the scoreboard shows")
	PartyHost.step(h)
	T.eq(world.eager, 0, "humans walk at their own pace on the scoreboard")
end)

return T
