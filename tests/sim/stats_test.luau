--!strict
-- The player list's leaderboard (src/sim/stats.luau): a round is won
-- outright or not at all, points are whole and never negative, a saved
-- record is read warily, and the party keeps the last round's result.
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local Stats = require("../../src/sim/stats")
local T = require("../lib/t")

T.test("the one top score wins; a tie or a lone player wins nothing", function()
	T.eq(Stats.winner({ 1, 2, 3 }, { 4, 9, 2 }), 2, "the top score")
	T.eq(Stats.winner({ 1, 2, 3 }, { 9, 9, 2 }), nil, "a tie at the top")
	T.eq(Stats.winner({ 1, 2, 3 }, { 9, 3, 3 }), 1, "a tie lower down does not matter")
	T.eq(Stats.winner({ 1 }, { 50 }), nil, "alone")
	T.eq(Stats.winner({ 1, 2 }, { 0, 0 }), nil, "nobody scored")
	T.eq(Stats.winner({ 1, 2 }, { 1 }), 1, "a missing score counts as none")
end)

T.test("points are whole and never negative; a record is read warily", function()
	T.eq(Stats.points(12.7), 12, "whole")
	T.eq(Stats.points(-3), 0, "never negative")
	T.eq(Stats.points(0 / 0), 0, "not a number")
	T.eq(Stats.points(nil), 0, "none")
	T.eq(Stats.read({ wins = 7 }).wins, 7, "a record")
	T.eq(Stats.read(nil).wins, 0, "no record")
	T.eq(Stats.read({ wins = "7" }).wins, 0, "not a number")
	T.eq(Stats.read({ wins = -2 }).wins, 0, "negative")
	T.eq(Stats.read({ wins = 3.9 }).wins, 3, "whole")
	T.eq(Stats.read({ wins = math.huge }).wins, Stats.WINS_MAX, "capped")
end)

T.test("the party keeps who played the last round and their scores", function()
	local h = PartyHost.new("A", 31337)
	PartyHost.tune(h, { fetch_seconds = 30, scoreboard_seconds = 3 })
	PartyHost.join(h, 1001)
	T.eq(h.last_result, nil, "no round has ended")
	for _ = 1, 40 * SimClock.HZ do
		PartyHost.step(h)
		if h.rounds_ended > 0 then
			break
		end
	end
	local r = h.last_result
	T.ok(r ~= nil, "a result when the round ends")
	local result = r :: { ids: { number }, scores: { number } }
	T.ok(table.find(result.ids, 1001) ~= nil, "the person played")
	T.eq(#result.scores, #result.ids, "a score each")
	PartyHost.tune(h, { fetch_seconds = 180, scoreboard_seconds = 8 })
	for _ = 1, 10 * SimClock.HZ do
		PartyHost.step(h)
	end
end)

return T
