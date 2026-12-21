--!strict
-- Un, dos, tres, pica paret (docs/rounds/pica-paret.md): clear lanes,
-- la iaia's count and look, who she catches and who she does not, the
-- wall touch and the clean run, the bark, the message, each human on a
-- lane of his own on server and client alike, and four bots playing a
-- whole round with every sim promise kept.
local Collide = require("../../src/sim/collide")
local FakeNet = require("../lib/fake_net")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Soak = require("../lib/soak")
local Street = require("../lib/street")
local WallHost = require("../../src/sim/wall_host")
local WallRound = require("../../src/sim/wall_round")
local placa_doc = require("../../src/sim/layouts/grey_placa")
local T = require("../lib/t")

local SEED = 5150
local DT = SimClock.DT

local STILL: WallRound.Seen = { inbound = true, touched = false, human_speed = 0, dog_speed = 0 }
local WALKING: WallRound.Seen =
	{ inbound = true, touched = false, human_speed = 1.35, dog_speed = 1.3 }

-- Steps r until she has turned round and is judging (or until max s).
local function until_watching(r: WallRound.WallRound, seen: { WallRound.Seen })
	for _ = 1, 20 * SimClock.HZ do
		if WallRound.watching(r) then
			return
		end
		WallRound.step(r, seen, DT)
	end
end

T.test("eight lanes from the start line to the wall, a meter clear of everything", function()
	local layout = Layout.from_doc(placa_doc)
	local w = SimWorld.new(0, layout)
	T.eq(#WallRound.LANES, 8, "eight lanes")
	for k, lane in WallRound.LANES do
		T.ok(math.abs(lane[1].x - WallRound.START_X) < 1e-4, `lane {k} starts on the start line`)
		T.ok(math.abs(lane[2].x - WallRound.WALL_X) < 1e-4, `lane {k} ends at the wall`)
		for s = 0, 1, 0.02 do
			local p = lane[1] + (lane[2] - lane[1]) * s
			local out =
				Collide.push_out_near(w.solid_grid, p, HumanSim.RADIUS + 0.5, HumanSim.HEIGHT)
			T.ok(
				math.abs(out.x - p.x) + math.abs(out.z - p.z) < 1e-6,
				`lane {k} clear at x {math.floor(p.x * 10) / 10}`
			)
		end
	end
	T.eq(WallRound.lane(9), WallRound.LANES[1], "a ninth pair shares the first lane")
end)

T.test("la iaia counts four words over her count, then looks; each count its own length", function()
	T.eq(WallRound.word(false, 0, 4), 1, "Un")
	T.eq(WallRound.word(false, 1.1, 4), 2, "dos")
	T.eq(WallRound.word(false, 2.1, 4), 3, "tres")
	T.eq(WallRound.word(false, 3.9, 4), 4, "PICA PARET!")
	T.eq(WallRound.word(true, 0.5, 4), 5, "looking")
	local r = WallRound.new(1, SEED)
	local lengths, looks, was = {}, 0, false
	for _ = 1, 60 * SimClock.HZ do
		if not r.looking and r.phase_t == 0 then
			table.insert(lengths, r.count_len)
		end
		WallRound.step(
			r,
			{ { inbound = false, touched = false, human_speed = 0, dog_speed = 0 } },
			DT
		)
		if r.looking and not was then
			looks += 1
		end
		was = r.looking
	end
	T.ok(looks >= 8, `she looks round often ({looks} times a minute)`)
	local lo, hi = math.huge, 0
	for _, l in lengths do
		lo, hi = math.min(lo, l), math.max(hi, l)
		T.ok(l >= WallRound.COUNT_MIN and l <= WallRound.COUNT_MAX, `a count of {l} s in range`)
	end
	T.ok(hi - lo > 1, "her pace varies")
	local again = WallRound.new(1, SEED)
	T.eq(again.count_len, WallRound.new(1, SEED).count_len, "the same seed, the same count")
end)

T.test("she catches a pair moving in while she watches, not while she turns", function()
	local r = WallRound.new(2, SEED)
	-- Both walk in through the count; pair 1 freezes as she calls.
	for _ = 1, 20 * SimClock.HZ do
		if r.looking then
			break
		end
		WallRound.step(r, { WALKING, WALKING }, DT)
	end
	WallRound.step(r, { STILL, WALKING }, DT)
	T.eq(#r.caught, 0, "nobody while she turns round")
	until_watching(r, { STILL, WALKING })
	for _ = 1, 0.2 * SimClock.HZ do
		WallRound.step(r, { STILL, WALKING }, DT)
	end
	T.eq(#r.caught, 1, "one caught")
	T.eq(r.caught[1], 2, "the one still walking")
	T.eq(r.back_for[2] > 0, true, "turned back")
	T.ok(not r.clean[2], "her trip is no longer clean")
	T.ok(r.clean[1], "the frozen pair's is")
end)

T.test("a dog that only sways, a human on the way out, or one just set off are let be", function()
	local r = WallRound.new(3, SEED)
	local sway: WallRound.Seen =
		{ inbound = true, touched = false, human_speed = 0.1, dog_speed = 0.5 }
	local out: WallRound.Seen =
		{ inbound = false, touched = false, human_speed = 1.35, dog_speed = 1.3 }
	until_watching(r, { sway, out, out })
	-- Pair 3 turns at the start line and sets off while she looks.
	for _ = 1, 1 * SimClock.HZ do
		WallRound.step(r, { sway, out, WALKING }, DT)
	end
	T.eq(#r.caught, 0, "nobody caught")
	-- Next look, pair 3 is judged again.
	for _ = 1, 20 * SimClock.HZ do
		if not r.looking then
			break
		end
		WallRound.step(r, { sway, out, STILL }, DT)
	end
	until_watching(r, { sway, out, STILL })
	for _ = 1, 0.3 * SimClock.HZ do
		WallRound.step(r, { sway, out, WALKING }, DT)
	end
	T.eq(r.caught[1], 3, "set off last look, judged this one")
end)

T.test("a touch scores, more on a clean trip; a bark stands him, not in bursts", function()
	local r = WallRound.new(2, SEED)
	local touch: WallRound.Seen = { inbound = true, touched = true, human_speed = 0, dog_speed = 0 }
	r.clean[2] = false
	WallRound.step(r, { touch, touch }, DT)
	T.eq(r.scores[1], WallRound.TOUCH + WallRound.CLEAN, "clean: touch and bonus")
	T.eq(r.scores[2], WallRound.TOUCH, "caught on the way: the touch alone")
	T.ok(r.clean[2], "a fresh trip is clean again")
	T.eq(r.touches[1], 1, "one touch")
	T.ok(WallRound.bark(r, 1), "a bark stands her human")
	T.ok(not WallRound.bark(r, 1), "not a second at once")
	for _ = 1, (WallRound.BARK_COOL + 0.05) * SimClock.HZ do
		WallRound.step(r, { STILL, STILL }, DT)
	end
	T.ok(WallRound.bark(r, 1), "again after the cooldown")
end)

T.test("the message carries her count, points, touches and each catch and touch once", function()
	local h = WallHost.new(1)
	WallHost.join(h, 11)
	WallHost.join(h, 22)
	h.round.looking = true
	h.round.phase_t = 0.75
	h.round.scores[2] = 12
	h.round.touches[2] = 2
	h.caught[11] = true
	h.touched[22] = true
	local s = WallHost.read(WallHost.message(h))
	T.eq(s.phase, "playing", "playing with two")
	T.ok(s.looking, "she looks")
	T.eq(s.phase_t, 0.75, "how long")
	T.ok(math.abs(s.count_len - h.round.count_len) < 1e-5, "the count's length")
	T.eq(s.players[2].points, 12, "points")
	T.eq(s.players[2].touches, 2, "touches")
	T.ok(s.players[1].caught and not s.players[1].touched, "11 caught")
	T.ok(s.players[2].touched and not s.players[2].caught, "22 touched")
	local again = WallHost.read(WallHost.message(h))
	T.ok(not again.players[1].caught and not again.players[2].touched, "each sent once")
end)

T.test(
	"each human walks a lane of his own from the start line, then his own route again",
	function()
		local w = SimWorld.new(4, Layout.from_doc(placa_doc), PartyHost.OPTIONS)
		local own = {}
		for i, hu in w.humans do
			own[i] = hu.route
		end
		SimWorld.lanes(w, WallRound.LANES)
		for i, hu in w.humans do
			T.eq(hu.route, WallRound.LANES[i], `human {i} on lane {i}`)
			T.eq(hu.next, 1, `human {i} heads for the start line`)
		end
		SimWorld.lanes(w, WallRound.LANES)
		T.eq(w.humans[1].route, WallRound.LANES[1], "calling again leaves them be")
		SimWorld.lanes(w, nil)
		for i, hu in w.humans do
			T.eq(hu.route, own[i], `human {i} back on his own route`)
		end
	end
)

T.test("a client walking the lanes as the server does predicts its human", function()
	local function session(client_lanes: boolean): number
		local s = FakeNet.new(Layout.from_doc(placa_doc), PartyHost.OPTIONS)
		local worst = 0
		FakeNet.add(s, 0.1, 0, function(c, t)
			SimWorld.lanes(s.server.world, WallRound.LANES)
			local w = c.world :: SimWorld.SimWorld
			if client_lanes then
				SimWorld.lanes(w, WallRound.LANES)
			end
			local i = c.slot
			if t > 2 then
				local e = c.human_err[i]
				worst = math.max(worst, if e then vector.magnitude(e) else 0)
			end
			local x, z =
				Street.toward(w.dogs[i].position, w.humans[i].position + vector.create(-2, 0, 0))
			return InputFrame.make(x, z, 0)
		end)
		FakeNet.run(s, 20, 2)
		return worst
	end
	local laned = session(true)
	local not_laned = session(false)
	T.ok(laned < 0.001, `her human is corrected by {laned} m`)
	T.ok(not_laned > 0.05, `a client that does not switch is caught ({not_laned} m)`)
end)

T.test(
	"four bots play a whole round of Pica paret, touching the wall, keeping every promise",
	function()
		local h = PartyHost.new("A", SEED, { locked = "Wall", bots_alone = true })
		T.eq(h.mode, "Wall", "locked to Pica paret")
		T.eq(#h.wall.ids, 4, "four pairs")
		local world = (h.scheme.world :: () -> any)()
		local run = Soak.watch(world, "placa", SEED)
		local r = h.wall.round
		local caught = 0
		local was_turned: { [number]: boolean } = {}
		for _ = 1, (WallRound.LENGTH + 10) * SimClock.HZ do
			PartyHost.step(h)
			Soak.check(run)
			for _, id in h.wall.ids do
				local turned = h.wall.turned[id] == true
				if turned and not was_turned[id] then
					caught += 1
				end
				was_turned[id] = turned
			end
			if r.over then
				break
			end
		end
		T.ok(r.over, "the round ends")
		T.eq(table.concat(Soak.describe(run), "\n"), "", "promises kept")
		local total = 0
		for i in h.wall.ids do
			T.ok(r.touches[i] >= 1, `bot {i} touches the wall ({r.touches[i]})`)
			total += r.touches[i]
		end
		print(`  pica paret: four bots touched the wall {total} times, caught {caught} times`)
		T.ok(total >= 8, "the wall is reached again and again")
		T.eq(h.wall.rest, WallHost.REST, "the scoreboard shows")
		PartyHost.step(h)
		T.eq(world.lanes, WallRound.LANES, "lanes held through the scoreboard")
	end
)

return T
