--!strict
-- Bot levels (BACKLOG item 34): Easy, Normal (PR 41's tuning, which Santtu
-- found good and fair) and Hard, measured the way item 23 was, against a
-- sharp player who hurries; and a server that steps the level after each
-- round toward a close race, unless Configs pin it.
local BotBrain = require("../../src/sim/bot_brain")
local FetchHost = require("../../src/sim/fetch_host")
local FetchRound = require("../../src/sim/fetch_round")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")
local TagHost = require("../../src/sim/tag_host")
local TagRound = require("../../src/sim/tag_round")

local ME = 1

local function restore()
	FetchRound.LENGTH, TagRound.LENGTH = 180, 180
	FetchHost.REST, TagHost.REST = 8, 8
end

-- One Fetch frenzy round at a pinned level: the player's points and the
-- best bot's.
local function race(seed: number, level: string): (number, number)
	local h = PartyHost.new("A", seed, { locked = "Fetch" })
	PartyHost.tune(h, { bot_level = level })
	PartyHost.join(h, ME)
	local me = BotBrain.new(seed + 5, true)
	local round = h.fetch.round
	local feed = h.scheme.feed :: any
	for _ = 1, (FetchRound.LENGTH + 2) * SimClock.HZ do
		feed(ME, BotBrain.fetch(me, h.fetch, ME, h.scheme.fetch_where, SimClock.DT, h.poles))
		PartyHost.step(h)
		if round.over then
			break
		end
	end
	local i = table.find(h.fetch.ids, ME) :: number
	local top = 0
	for j, s in round.scores do
		if j ~= i then
			top = math.max(top, s)
		end
	end
	return round.scores[i], top
end

-- The best bots' share of the player's points over four rounds; 8 rounds
-- (2026-12-15): Easy 67% (she wins 7), Normal 84% (6), Hard 109% (4).
local SEEDS = { 4242, 7, 99, 1 }

T.test("each level is a closer race than the one below it", function()
	local share = {}
	local lines = {}
	for _, level in BotBrain.LEVEL_NAMES do
		local p, b = 0, 0
		for _, seed in SEEDS do
			local mine, top = race(seed, level)
			p += mine
			b += top
		end
		share[level] = b / p
		table.insert(lines, string.format("%s %d%%", level, b / p * 100))
	end
	local said = table.concat(lines, ", ")
	T.ok(share.easy < share.normal and share.normal < share.hard, `in order: {said}`)
	T.ok(share.easy <= 0.75, `Easy leaves her well ahead: {said}`)
	T.ok(share.hard >= 0.95, `Hard runs her close or beats her: {said}`)
end)

-- Plays rounds with a sharp player, or one who stands idle; the level
-- after each and how it moved, which the scoreboard shows, like "3 up".
-- free: the level adapts after starting from a pinned one.
local function levels_after(
	knobs: PartyHost.Knobs,
	rounds: number,
	idle: boolean?,
	free: boolean?
): { string }
	local h = PartyHost.new("A", 4242, { locked = "Fetch" })
	PartyHost.tune(h, knobs)
	if free then
		PartyHost.tune(h, { bot_level = "auto" })
	end
	PartyHost.join(h, ME)
	local me = BotBrain.new(9, true)
	local feed = h.scheme.feed :: any
	local out = {}
	local seen = 0
	while #out < rounds do
		if not idle then
			feed(ME, BotBrain.fetch(me, h.fetch, ME, h.scheme.fetch_where, SimClock.DT, h.poles))
		end
		PartyHost.step(h)
		if h.fetch.rest > 0 and seen ~= h.fetch.rounds + 1 then
			seen = h.fetch.rounds + 1
			table.insert(out, `{h.level} {h.level_move}`)
		end
	end
	return out
end

T.test("a server steps its bots up after a person wins, down after a bot does", function()
	-- From Easy, where she wins 7 rounds in 8: a race at Normal is close
	-- enough that any change to the rope's path can flip one seed's.
	local won = levels_after({ bot_level = "easy" }, 1, false, true)
	local idle = levels_after({ fetch_seconds = 60, scoreboard_seconds = 3 }, 2, true)
	restore()
	T.eq(won[1], "2 up", "the sharp player won a round at Easy: Normal next")
	T.eq(
		table.concat(idle, ","),
		"1 down,1 same",
		"a player who stands idle loses: Easy, and no lower"
	)
end)

T.test("Configs can pin a level, and auto lets it adapt again", function()
	local pinned =
		levels_after({ fetch_seconds = 60, scoreboard_seconds = 3, bot_level = "easy" }, 2)
	restore()
	T.eq(table.concat(pinned, ","), "1 same,1 same", "pinned at Easy")
	local h = PartyHost.new("A", 7)
	PartyHost.tune(h, { bot_level = "hard" })
	T.eq(h.level, 3, "pinned at Hard")
	PartyHost.tune(h, { bot_level = "auto" })
	T.eq(h.level_pinned, false, "auto")
	PartyHost.tune(h, { bot_level = "impossible" })
	T.eq(h.level, 3, "an unknown name changes nothing")
	restore()
end)

T.test("bots joining later play at the server's level", function()
	local h = PartyHost.new("A", 7)
	PartyHost.tune(h, { bot_level = "easy" })
	PartyHost.join(h, ME)
	PartyHost.leave(h, ME)
	for _, b in h.brains do
		T.eq(BotBrain.level_of(b).choices, BotBrain.LEVELS.easy.choices, "easy")
	end
	restore()
end)

return T
