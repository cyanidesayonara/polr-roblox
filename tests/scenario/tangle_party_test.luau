--!strict
-- Embolic (Tangle) on the server (docs/rounds/tangle.md): it joins the
-- rotation after Tag where the server steps the plaça (scheme A), four
-- bots knot their leashes through a whole round with every sim promise
-- kept, and its message carries scores, crossings, a bark and a splash.
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local Soak = require("../lib/soak")
local T = require("../lib/t")
local TangleHost = require("../../src/sim/tangle_host")
local TangleRound = require("../../src/sim/tangle_round")

local SEED = 4242

T.test("four bots knot their leashes through a whole round, keeping every promise", function()
	local h = PartyHost.new("A", SEED, { locked = "Tangle", bots_alone = true })
	T.eq(h.mode, "Tangle", "locked to Tangle")
	T.eq(#h.tangle.ids, 4, "four pairs in Tangle")
	local world = (h.scheme.world :: () -> any)()
	local run = Soak.watch(world, "placa", SEED)
	local r = h.tangle.round
	local knotted, seconds = 0, 0
	for t = 1, (TangleRound.LENGTH + 5) * SimClock.HZ do
		PartyHost.step(h)
		Soak.check(run)
		if r.over then
			break
		end
		if t % SimClock.HZ == 0 then
			seconds += 1
			local ends = 0
			for _, c in r.crossings do
				ends += c
			end
			knotted += if ends > 0 then 1 else 0
		end
	end
	T.ok(r.over, "the round ends")
	T.eq(table.concat(Soak.describe(run), "\n"), "", "promises kept")
	-- Without aiming for leashes, four bots cross one for about 1 s in 20.
	T.ok(knotted >= seconds * 0.6, `a knot most of the round ({knotted} of {seconds} s)`)
	for i in r.scores do
		T.ok(TangleRound.points(r, i) >= 30, `pair {i} scores ({TangleRound.points(r, i)})`)
	end
	T.eq(h.tangle.rest, TangleHost.REST, "the scoreboard shows")
end)

-- Steps h until its mode changes; returns the new mode.
local function next_round(h: PartyHost.PartyHost): string
	local was = h.mode
	for _ = 1, 400 * SimClock.HZ do
		PartyHost.step(h)
		if h.mode ~= was then
			break
		end
	end
	return h.mode
end

T.test(
	"Fetch frenzy, Tag, Tangle, Square football, The loop, Pica paret and Tió de Nadal take turns with two pairs or more",
	function()
		local h = PartyHost.new("A", SEED)
		PartyHost.tune(h, {
			fetch_seconds = 30,
			tag_seconds = 30,
			tangle_seconds = 30,
			football_seconds = 30,
			loop_seconds = 60,
			scoreboard_seconds = 3,
		})
		PartyHost.join(h, 1001)
		T.eq(h.mode, "Fetch", "the first round is Fetch frenzy")
		T.eq(PartyHost.next_mode(h), "Tag", "Tag is next")
		T.eq(next_round(h), "Tag", "then Tag")
		T.eq(PartyHost.next_mode(h), "Tangle", "Tangle is next")
		T.eq(next_round(h), "Tangle", "then Tangle")
		T.eq(h.tangle.round.elapsed, 0, "a fresh Tangle round")
		T.eq(#h.tangle.ids, 4, "every pair plays it")
		T.eq(next_round(h), "Football", "then Square football")
		T.eq(h.football.round.elapsed, 0, "a fresh Square football round")
		T.eq(next_round(h), "Loop", "then The loop")
		T.eq(h.loop.round.elapsed, 0, "a fresh race")
		T.eq(#h.loop.ids, 4, "every pair races")
		T.eq(next_round(h), "Wall", "then Pica paret")
		T.eq(h.wall.round.elapsed, 0, "a fresh Pica paret round")
		T.eq(next_round(h), "Tio", "then Tió de Nadal")
		T.eq(h.tio.round.elapsed, 0, "a fresh Tió de Nadal round")
		T.eq(#h.tio.ids, 4, "every pair plays it")
		T.eq(next_round(h), "Fetch", "then Fetch frenzy again")
		T.eq(h.fetch.round.elapsed, 0, "a fresh Fetch round")
		PartyHost.tune(h, {
			fetch_seconds = 180,
			tag_seconds = 180,
			tangle_seconds = 180,
			football_seconds = 240,
			loop_seconds = 240,
			wall_seconds = 180,
			tio_seconds = 180,
		})
		PartyHost.tune(h, { scoreboard_seconds = 8 })
		next_round(h)
		T.eq(TangleRound.LENGTH, 180, "lengths back")
		T.eq(TangleHost.REST, 8, "scoreboard back")
	end
)

T.test("scheme B never plays Tangle: its server cannot see leashes cross", function()
	local h = PartyHost.new("B", SEED, { locked = "Tangle" })
	T.eq(h.mode, "Fetch", "a Tangle lock falls back to Fetch frenzy")
	PartyHost.join(h, 1001)
	PartyHost.join(h, 1002)
	h.mode = "Tag"
	T.eq(PartyHost.next_mode(h), "Fetch", "after Tag comes Fetch frenzy")
end)

T.test("a person leaving a locked Tangle round leaves it waiting", function()
	local h = PartyHost.new("A", SEED, { locked = "Tangle", bots = false })
	PartyHost.join(h, 1001)
	PartyHost.join(h, 1002)
	T.eq(h.mode, "Tangle", "Tangle with two")
	PartyHost.leave(h, 1002)
	T.eq(h.mode, "Tangle", "still locked")
	local _, msg = nil, nil
	for _ = 1, PartyHost.ROUND_EVERY do
		local _, m = PartyHost.step(h)
		msg = m or msg
	end
	T.eq(string.sub(msg :: string, 1, 1), "K", "a Tangle message")
	T.eq(TangleHost.read(string.sub(msg :: string, 2)).phase, "waiting", "waiting for a pair")
end)

T.test("the Tangle message carries points, crossings, a bark and a splash once", function()
	local h = TangleHost.new(1)
	TangleHost.join(h, 11)
	TangleHost.join(h, 22)
	local at: { [number]: TangleHost.Where } = {
		[11] = {
			dog = vector.zero,
			human = TangleRound.FOUNTAIN + vector.create(2, 0, 0),
			rope = { vector.zero },
			flung = true,
			crossings = 1,
		},
		[22] = {
			dog = vector.zero,
			human = vector.zero,
			rope = { vector.zero },
			flung = false,
			crossings = 1,
		},
	}
	local function where(id: number): TangleHost.Where?
		return at[id]
	end
	for _ = 1, 2 * SimClock.HZ do
		TangleHost.step(h, where, SimClock.DT)
	end
	TangleHost.bark(h, 22)
	local s = TangleHost.read(TangleHost.message(h))
	T.eq(s.phase, "playing", "playing")
	T.eq(s.players[1].id, 11, "first player")
	T.eq(s.players[1].points, 2 + TangleRound.SPLASH_BONUS, "2 s crossed and a splash")
	T.eq(s.players[2].crossings, 1, "crossed with one leash")
	T.eq(s.bark and s.bark.by, 22, "the bark")
	T.eq(s.bark and s.bark.count, 1, "one crossing over its head")
	T.eq(s.splash, 11, "the splash")
	local again = TangleHost.read(TangleHost.message(h))
	T.eq(again.bark, nil, "a bark is sent once")
	T.eq(again.splash, 0, "a splash is sent once")
end)

return T
