--!strict
-- Futbol a la plaça (Square football) (docs/rounds/square-football.md,
-- BACKLOG item 39): two teams, one ball (BallSim), a goal mouth in the
-- middle of the north and south walls. Team 1 defends the north goal and
-- attacks the south one, team 2 the other way. A goal is the whole ball
-- past the goal line inside the mouth: 3 points to everyone on the team
-- that scored and 2 more to whoever touched it last, if on that team. After
-- a goal the ball rests for a 3-second cheer, then drops at the kick-off
-- spot beside the fountain. The round ends at LENGTH or at GOALS_TO_WIN.
-- Pure Luau; the host steps the ball with the world while the round is live.
local BallSim = require("./ball_sim")

local FootballRound = {
	LENGTH = 240, -- s
	GOALS_TO_WIN = 5,
	CHEER = 3, -- s the ball rests after a goal
	GOAL_POINTS = 3, -- to every pair on the team that scored
	SCORER_POINTS = 2, -- more to the pair that touched it last
	-- The plaça's goal mouths: 4 m wide round x = 20, 1.5 m deep from the
	-- walls' faces (z 4.2 and 35.8). Team 1 defends the north goal.
	MOUTH_X = 20,
	MOUTH_HALF = 2, -- m
	NORTH_LINE = 5.7, -- z: past it toward the wall is in the north goal
	SOUTH_LINE = 34.3,
	-- Beside the fountain (its box ends at x 21.5), as far from both goals.
	KICKOFF = vector.create(23, 0, 20),
}

export type Goal = {
	team: number, -- the team that scored
	by: number, -- the scoring pair's index then, 0 for none (an own goal)
	at: number, -- s into the round
}

export type FootballRound = {
	elapsed: number,
	over: boolean,
	scores: { number }, -- by pair
	team: { number }, -- by pair: 1 or 2
	goals: { number }, -- by team
	ball: BallSim.Ball,
	cheer: number, -- s of cheer left, 0 while the ball is live
	toucher: number, -- the pair that touched the ball last, 0 none
	log: { Goal },
}

function FootballRound.new(pairs: number): FootballRound
	local r: FootballRound = {
		elapsed = 0,
		over = false,
		scores = {},
		team = {},
		goals = { 0, 0 },
		ball = BallSim.new(FootballRound.KICKOFF),
		cheer = 0,
		toucher = 0,
		log = {},
	}
	for i = 1, pairs do
		r.scores[i] = 0
		r.team[i] = if i % 2 == 1 then 1 else 2
	end
	return r
end

-- How many pairs team t holds.
function FootballRound.size(r: FootballRound, t: number): number
	local n = 0
	for _, team in r.team do
		if team == t then
			n += 1
		end
	end
	return n
end

-- A pair joins the smaller team (team 1 on a tie).
function FootballRound.join(r: FootballRound)
	local t = if FootballRound.size(r, 2) < FootballRound.size(r, 1) then 2 else 1
	table.insert(r.scores, 0)
	table.insert(r.team, t)
end

-- A pair leaves; when that leaves one team two or more bigger, its newest
-- pair moves to the other.
function FootballRound.leave(r: FootballRound, i: number)
	table.remove(r.scores, i)
	table.remove(r.team, i)
	local one, two = FootballRound.size(r, 1), FootballRound.size(r, 2)
	if math.abs(one - two) >= 2 then
		local big = if one > two then 1 else 2
		for k = #r.team, 1, -1 do
			if r.team[k] == big then
				r.team[k] = 3 - big
				break
			end
		end
	end
	if r.toucher == i then
		r.toucher = 0
	elseif r.toucher > i then
		r.toucher -= 1
	end
end

-- Whether the ball is in play: the host steps it with the world only then.
function FootballRound.live(r: FootballRound): boolean
	return not r.over and r.cheer <= 0
end

-- Which team's goal the ball is in now: 1 the north goal, 2 the south one,
-- 0 neither. The whole ball past the line, its middle inside the mouth.
function FootballRound.in_goal(p: vector): number
	if math.abs(p.x - FootballRound.MOUTH_X) > FootballRound.MOUTH_HALF then
		return 0
	end
	local r = BallSim.RADIUS
	if p.z + r < FootballRound.NORTH_LINE then
		return 1
	elseif p.z - r > FootballRound.SOUTH_LINE then
		return 2
	end
	return 0
end

-- The goal team t attacks: the middle of its line.
function FootballRound.target(t: number): vector
	local z = if t == 1 then FootballRound.SOUTH_LINE else FootballRound.NORTH_LINE
	return vector.create(FootballRound.MOUTH_X, 0, z)
end

-- One tick, after the host stepped the ball (when live). toucher is the
-- pair that touched it last, by index, 0 for none.
function FootballRound.step(r: FootballRound, toucher: number, dt: number)
	if r.over or #r.scores == 0 then
		return
	end
	r.elapsed += dt
	if r.cheer > 0 then
		r.cheer -= dt
		if r.cheer <= 0 then
			r.cheer = 0
			r.toucher = 0
			BallSim.drop(r.ball, FootballRound.KICKOFF)
		end
	else
		if toucher > 0 then
			r.toucher = toucher
		end
		local defended = FootballRound.in_goal(r.ball.position)
		if defended > 0 then
			local scored = 3 - defended
			r.goals[scored] += 1
			local by = if r.toucher > 0 and r.team[r.toucher] == scored then r.toucher else 0
			for i, t in r.team do
				if t == scored then
					r.scores[i] += FootballRound.GOAL_POINTS
				end
			end
			if by > 0 then
				r.scores[by] += FootballRound.SCORER_POINTS
			end
			table.insert(r.log, { team = scored, by = by, at = r.elapsed })
			r.ball.velocity = vector.zero
			r.cheer = FootballRound.CHEER
			if r.goals[scored] >= FootballRound.GOALS_TO_WIN then
				r.over = true
				return
			end
		end
	end
	if r.elapsed >= FootballRound.LENGTH then
		r.over = true
	end
end

function FootballRound.points(r: FootballRound, i: number): number
	return r.scores[i]
end

return FootballRound
