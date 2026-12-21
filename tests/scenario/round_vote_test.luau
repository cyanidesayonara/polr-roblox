--!strict
-- The vote for the next round (src/sim/round_vote.luau): its two options,
-- the rotation winning a tie, people voting and bots not, a vote leaving
-- with its player, and a whole party where a vote picks the next round.
local PartyHost = require("../../src/sim/party_host")
local RoundVote = require("../../src/sim/round_vote")
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")

local SEED = 777
-- The lengths every other test expects, put back once a test is done
-- (the knobs are the round modules' own).
local BACK =
	{ fetch_seconds = 180, tag_seconds = 180, tangle_seconds = 180, scoreboard_seconds = 8 }
local ALL = { "Fetch", "Tag", "Tangle", "Football", "Loop", "Wall", "Tio" }

T.test("a vote offers the rotation's round and one other, never the round just played", function()
	for seed = 1, 40 do
		local v = RoundVote.new(seed)
		RoundVote.start(v, "Tangle", ALL, "Tag")
		T.ok(v.open, "open")
		T.eq(v.options[1], "Tangle", "the rotation's round first")
		local other = v.options[2]
		T.ok(other ~= "Tangle" and other ~= "Tag", `another round ({other})`)
		T.ok(table.find(ALL, other) ~= nil, "a round the plaça plays")
	end
	local v = RoundVote.new(SEED)
	RoundVote.start(v, "Fetch", { "Fetch" }, "Fetch")
	T.ok(not v.open, "no vote with nothing else to play")
	T.eq(RoundVote.describe(v), "", "and nothing to show")
end)

T.test("the rotation's round wins a tie; one more vote turns it", function()
	local v = RoundVote.new(SEED)
	RoundVote.start(v, "Loop", ALL, "Football")
	local other = v.options[2]
	T.eq(RoundVote.winner(v), "Loop", "nobody voted")
	RoundVote.cast(v, 1, 2)
	T.eq(RoundVote.winner(v), other, "one vote for the other")
	RoundVote.cast(v, 2, 1)
	T.eq(RoundVote.winner(v), "Loop", "a tie")
	RoundVote.cast(v, 1, 1)
	T.eq(RoundVote.winner(v), "Loop", "a vote changed")
	T.ok(not RoundVote.cast(v, 3, 7), "no option 7")
	T.ok(not RoundVote.cast(v, 3, "2"), "no option by name")
	RoundVote.cast(v, 3, 2)
	RoundVote.cast(v, 4, 2)
	T.eq(RoundVote.winner(v), "Loop", "two all")
	RoundVote.cast(v, 5, 2)
	T.eq(RoundVote.winner(v), other, "three to two")
	RoundVote.drop(v, 3)
	RoundVote.drop(v, 4)
	RoundVote.drop(v, 5)
	T.eq(RoundVote.winner(v), "Loop", "votes leave with their players")
	local shown = RoundVote.read(RoundVote.describe(v))
	T.ok(shown ~= nil, "read back")
	T.eq((shown :: any).options[2], other, "the options")
	T.eq((shown :: any).counts[1], 2, "the counts")
	T.eq(RoundVote.read(""), nil, "closed reads as none")
	T.eq(RoundVote.read("Loop,,1,"), nil, "garbage reads as none")
	RoundVote.close(v)
	T.eq(RoundVote.winner(v), nil, "closed")
	T.ok(not RoundVote.cast(v, 1, 1), "no voting on a closed vote")
end)

-- Steps h until its scoreboard is up; returns the playing host.
local function to_scores(h: PartyHost.PartyHost): any
	for _ = 1, 400 * SimClock.HZ do
		PartyHost.step(h)
		local playing: any = PartyHost.playing(h)
		if playing.rest > 0 then
			return playing
		end
	end
	error("no scoreboard")
end

local function to_next(h: PartyHost.PartyHost): string
	local was, seed = h.mode, (PartyHost.playing(h) :: any).seed
	for _ = 1, 60 * SimClock.HZ do
		PartyHost.step(h)
		if h.mode ~= was or (PartyHost.playing(h) :: any).seed ~= seed then
			break
		end
	end
	return h.mode
end

T.test("on the scoreboard people vote, bots do not, and the vote picks the round", function()
	local h = PartyHost.new("A", SEED)
	PartyHost.tune(h, { fetch_seconds = 30, tag_seconds = 30, scoreboard_seconds = 4 })
	PartyHost.join(h, 1001)
	PartyHost.join(h, 1002)
	T.eq(h.mode, "Fetch", "Fetch frenzy first")
	T.ok(not h.vote.open, "no vote while playing")
	to_scores(h)
	T.ok(h.vote.open, "a vote with the scoreboard")
	T.eq(h.vote.options[1], "Tag", "the rotation's Tag")
	local other = h.vote.options[2]
	T.ok(other ~= "Tag" and other ~= "Fetch", `and another ({other})`)
	T.eq(PartyHost.next_mode(h), "Tag", "Tag while nobody votes")
	PartyHost.vote(h, h.bots[1], 2)
	T.eq(PartyHost.next_mode(h), "Tag", "a bot's vote is not counted")
	PartyHost.vote(h, 1001, 2)
	T.eq(PartyHost.next_mode(h), other, "a person's is")
	T.eq(to_next(h), other, "the vote's round plays")
	T.ok(not h.vote.open, "the vote closes")
	PartyHost.tune(h, BACK)
	to_next(h)
end)

T.test("with nobody voting the rotation goes on as before", function()
	local h = PartyHost.new("A", SEED)
	PartyHost.tune(h, { fetch_seconds = 30, tag_seconds = 30, scoreboard_seconds = 3 })
	PartyHost.join(h, 1001)
	PartyHost.join(h, 1002)
	T.eq(to_next(h), "Tag", "Fetch frenzy, then Tag")
	T.eq(to_next(h), "Tangle", "then Tangle")
	PartyHost.tune(h, BACK)
	to_next(h)
end)

T.test("a locked round holds no vote", function()
	local h = PartyHost.new("A", SEED, { locked = "Tag" })
	PartyHost.tune(h, { tag_seconds = 30, scoreboard_seconds = 3 })
	PartyHost.join(h, 1001)
	PartyHost.join(h, 1002)
	to_scores(h)
	T.ok(not h.vote.open, "no vote")
	PartyHost.vote(h, 1001, 2)
	T.eq(PartyHost.next_mode(h), "Tag", "Tag plays on")
	PartyHost.tune(h, BACK)
	to_next(h)
end)

return T
