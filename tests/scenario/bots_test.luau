--!strict
-- Bot pairs (BACKLOG item 23), through the server's own loop (PartyHost):
-- four bots play a whole round of Tag and of Fetch frenzy on their own
-- with every sim promise checked each tick, play to win, and give their
-- place up to people who join, and a person who hurries outscores them in
-- Fetch frenzy. They are the automated multiplayer test.
local BotBrain = require("../../src/sim/bot_brain")
local BotRoster = require("../../src/sim/bot_roster")
local FetchRound = require("../../src/sim/fetch_round")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local Soak = require("../lib/soak")
local T = require("../lib/t")
local TagRound = require("../../src/sim/tag_round")
local WhirlSim = require("../../src/sim/whirl_sim")

local SEED = 4242
-- Scheme A's snapshot for four pairs, at 20 a second, within 50 KB/s a
-- player (decision 14, BACKLOG item 31).
local SNAPSHOT_MAX = 50 * 1024 / 20 -- bytes

-- Plays the host until its round ends (its scoreboard shows), checking the
-- sim's promises on its world and the size of its snapshots every tick.
-- Returns the soak's run and how many times a human was flung.
local function play_round(
	h: PartyHost.PartyHost,
	round: TagRound.TagRound | FetchRound.FetchRound
): (Soak.Run, number)
	local world = (h.scheme.world :: () -> any)()
	local r = Soak.watch(world, "placa", SEED)
	local limit = (TagRound.LENGTH + 5) * SimClock.HZ
	local was: { number } = {}
	local flings = 0
	for _ = 1, limit do
		local snap = PartyHost.step(h)
		if snap then
			T.ok(#snap <= SNAPSHOT_MAX, `a snapshot of {#snap} bytes, over {SNAPSHOT_MAX}`)
		end
		Soak.check(r)
		for i, wh in world.whirls do
			if wh.state == WhirlSim.State.FLUNG and was[i] ~= WhirlSim.State.FLUNG then
				flings += 1
			end
			was[i] = wh.state
		end
		if round.over then
			break
		end
	end
	T.ok(round.over, "the round ends")
	return r, flings
end

T.test(
	"four bots play a whole round of Tag, tagging, whirling and keeping every promise",
	function()
		local h = PartyHost.new("A", SEED, { locked = "Tag", bots_alone = true })
		T.eq(#h.bots, BotRoster.FILL, "four bots seated")
		T.eq(#h.tag.ids, 4, "four pairs in Tag")
		local round = h.tag.round
		local r, flings = play_round(h, round)
		T.eq(table.concat(Soak.describe(r), "\n"), "", "promises kept")
		-- Item 33: a bot not it whirls round a pole now and then to get away.
		T.ok(flings >= 6, `bots whirl away from it ({flings} flings; none without whirls)`)
		T.ok(#round.tags >= 6, `bots tag each other ({#round.tags} tags)`)
		local tagged: { [number]: boolean } = {}
		for _, tag in round.tags do
			tagged[tag.to] = true
		end
		local it_once = 0
		for _ in tagged do
			it_once += 1
		end
		T.ok(it_once >= 3, `it passes round the plaça ({it_once} pairs were it)`)
		T.eq(h.tag.rest, 8, "the scoreboard shows")
	end
)

T.test("four bots play a whole round of Fetch frenzy, whirling round the poles", function()
	local h = PartyHost.new("A", SEED, { locked = "Fetch", bots_alone = true })
	T.eq(#h.fetch.ids, 4, "four pairs in Fetch")
	T.ok(#h.poles >= 4, `the bots know the plaça's poles ({#h.poles})`)
	local round = h.fetch.round
	local r, flings = play_round(h, round)
	T.eq(table.concat(Soak.describe(r), "\n"), "", "promises kept")
	-- Item 33: each bot whirls now and then on its way to far treasures.
	T.ok(flings >= 15, `bots whirl and fling ({flings} flings; 6 by accident without whirling)`)
	local total = 0
	for i, s in round.scores do
		T.ok(s >= 3, `bot {i} scores ({s} points)`)
		total += s
	end
	T.ok(total >= 20, `bots fetch plenty ({total} points)`)
end)

-- Santtu's playtests: 26 points to the top bot's 75 on PR 37 (too hard),
-- 49 to 25 on PR 41's first try (too easy), second place on its last
-- ("good and fair"). A person who hurries is stood in for by a sharp
-- brain (the bots' play without their Fetch handicaps, whirls included)
-- through the server's own input path. Over twelve seeds she must win at
-- least WINS rounds, and the best bots' points must add up to CLOSE of
-- hers: a race, not a walkover. One round may go either way (the sim is
-- chaotic: any physics change reshuffles them); twelve together may not.
-- Six seeds were too few: stopping a dog that runs against a wound leash
-- (BACKLOG item 30) took her from 4 wins of the first six to 3, while over
-- all twelve she won 7 both before and after, the bots at 93% of her.
local WINS = 6
local CLOSE = 0.76 -- share of her points: 93% now (12 seeds), 67% at the too-easy tuning

T.test("a player who hurries just outscores the bots in Fetch frenzy", function()
	local mine_all, best_all, wins = 0, 0, 0
	local rounds = {}
	for _, seed in { SEED, 7, 99, 1, 2, 3, 11, 12, 13, 14, 15, 16 } do
		local h = PartyHost.new("A", seed, { locked = "Fetch" })
		PartyHost.join(h, 1)
		T.eq(#h.bots, 3, "one person, three bots")
		local player = BotBrain.new(seed + 5, true)
		local feed = h.scheme.feed :: (id: number, f: any) -> ()
		local round = h.fetch.round
		for _ = 1, (FetchRound.LENGTH + 5) * SimClock.HZ do
			feed(1, BotBrain.fetch(player, h.fetch, 1, h.scheme.fetch_where, SimClock.DT, h.poles))
			PartyHost.step(h)
			if round.over then
				break
			end
		end
		T.ok(round.over, "the round ends")
		local mine = round.scores[table.find(h.fetch.ids, 1) :: number]
		local best = 0
		for i, id in h.fetch.ids do
			if id ~= 1 then
				best = math.max(best, round.scores[i])
			end
		end
		table.insert(rounds, `{mine}:{best}`)
		if mine > best then
			wins += 1
		end
		mine_all += mine
		best_all += best
	end
	local said = table.concat(rounds, " ")
	T.ok(wins >= WINS, `the player won {wins} of 12 rounds ({said}): the bots are too quick`)
	T.ok(
		best_all >= mine_all * CLOSE,
		`the best bots {best_all} points over twelve rounds, the player {mine_all} ({said}): a walkover`
	)
end)

T.test("bots give their place up to people and come back when they go", function()
	local h = PartyHost.new("A", SEED)
	T.eq(#h.bots, 0, "no bots on an empty server")
	PartyHost.join(h, 1001)
	T.eq(#h.bots, 3, "one person, three bots")
	T.eq(h.mode, "Fetch", "the first round is Fetch frenzy")
	-- Into a Tag round with a bot it.
	for _ = 1, (FetchRound.LENGTH + 9) * SimClock.HZ do
		PartyHost.step(h)
		if h.mode == "Tag" then
			break
		end
	end
	T.eq(h.mode, "Tag", "four pairs, so Tag comes next")
	for _ = 1, 10 * SimClock.HZ do
		PartyHost.step(h)
	end
	PartyHost.join(h, 1002)
	PartyHost.join(h, 1003)
	T.eq(#h.bots, 1, "three people, one bot")
	T.eq(#h.tag.ids, 4, "still four pairs in Tag")
	T.ok(h.tag.round.it >= 1 and h.tag.round.it <= 4, "somebody is it")
	PartyHost.join(h, 1004)
	T.eq(#h.bots, 0, "four people, no bots")
	T.eq(#h.tag.ids, 4, "four pairs")
	for _, id in h.tag.ids do
		T.ok(not BotRoster.is_bot(id), `{id} is a person`)
	end
	for _ = 1, 5 * SimClock.HZ do
		PartyHost.step(h)
	end
	PartyHost.leave(h, 1004)
	PartyHost.leave(h, 1003)
	T.eq(#h.bots, 2, "two bots fill in for them")
	T.eq(h.mode, "Tag", "Tag plays on")
	for _ = 1, 5 * SimClock.HZ do
		PartyHost.step(h)
	end
	PartyHost.leave(h, 1002)
	PartyHost.leave(h, 1001)
	T.eq(#h.bots, 0, "bots leave an empty server")
end)

T.test("scheme B seats no bots: its server steps no pair", function()
	local h = PartyHost.new("B", SEED)
	PartyHost.join(h, 1001)
	T.eq(#h.bots, 0, "no bots")
end)

T.test("bots can be switched off", function()
	local h = PartyHost.new("A", SEED, { bots = false })
	PartyHost.join(h, 1001)
	T.eq(#h.bots, 0, "no bots")
end)

return T
