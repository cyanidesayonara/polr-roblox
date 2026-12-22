--!strict
-- The player list's leaderboard (BACKLOG item 48): Wins, the rounds a
-- player has won, kept between visits, and Points, every point scored
-- this visit. A round is won outright or not at all: the one top score
-- among two or more players, as the scoreboard's "wins!" reads it. Pure
-- Luau; src/server/stats_store.luau keeps the record.
local Stats = {}

-- The most wins a record keeps, so a broken record cannot grow without end.
Stats.WINS_MAX = 1000000

-- The id of the round's winner: the one top score among two or more; nil
-- on a tie or alone.
function Stats.winner(ids: { number }, scores: { number }): number?
	if #ids < 2 then
		return nil
	end
	local best, best_id, tied = -math.huge, nil, false
	for i, id in ids do
		local s = scores[i] or 0
		if s > best then
			best, best_id, tied = s, id, false
		elseif s == best then
			tied = true
		end
	end
	return if tied then nil else best_id
end

-- The whole points a score adds to the leaderboard.
function Stats.points(score: number?): number
	if typeof(score) ~= "number" or score ~= score or score <= 0 then
		return 0
	end
	return math.floor(score)
end

-- What a round's end adds to the leaderboard: whole points for each
-- player, and the winner, if any. A player whose dog the away autopilot
-- walked in that round (away) gets neither: the bot played, not them. If
-- they had the top score, nobody wins it.
function Stats.awards(
	ids: { number },
	scores: { number },
	away: { number }?
): ({ [number]: number }, number?)
	local points = {}
	for i, id in ids do
		if not (away and table.find(away, id)) then
			points[id] = Stats.points(scores[i])
		end
	end
	local winner = Stats.winner(ids, scores)
	if winner and away and table.find(away, winner) then
		winner = nil
	end
	return points, winner
end

export type Record = { wins: number }

-- A saved record read warily.
function Stats.read(saved: unknown): Record
	local wins = if typeof(saved) == "table" then (saved :: any).wins else nil
	if typeof(wins) ~= "number" or wins ~= wins or wins < 0 then
		return { wins = 0 }
	end
	return { wins = math.min(math.floor(wins), Stats.WINS_MAX) }
end

return Stats
