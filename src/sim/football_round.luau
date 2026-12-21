--!strict
-- Futbol a la plaça (Square football, docs/rounds/square-football.md): two
-- teams push one big soft ball (BallSim) into the other team's goal mouth,
-- against the north and south walls. Team SOL (sun) defends the north
-- goal and MAR (sea) the south one. A goal is the whole ball past the
-- goal line inside the mouth; a cheer follows, then the ball drops back
-- at the kick-off spot beside the fountain. Four minutes, or the first
-- team to five. Pure Luau.
local FootballRound = {
	LENGTH = 240, -- s
	GOALS_TO_WIN = 5,
	CHEER = 3, -- s after a goal before the ball drops back
	-- The goal mouths: MOUTH m either side of the plaça's middle, against
	-- the wall's inner faces. A goal is the whole ball on the wall's side
	-- of the goal line, LINE m out from the wall.
	MIDDLE_X = 20,
	MOUTH = 2, -- m: 4 m wide
	NORTH_WALL = 4.2, -- the wall's inner face, z
	SOUTH_WALL = 35.8,
	LINE = 2.0, -- m from the wall: the ball is in with 0.8 m to spare
	BALL_RADIUS = 0.6, -- BallSim.RADIUS; kept here so the round stays pure
	-- Where the ball drops at kick-off and after a goal: on the halfway
	-- line, east of the fountain, clear of it and of the tree.
	KICKOFF = vector.create(24, 0, 20),
	-- Points, per pair: the scorer, each of her team (her too), and each of
	-- the winning team at the end. An own goal gives the toucher nothing.
	SCORER = 3,
	TEAM_GOAL = 1,
	WIN_BONUS = 2,
	NAMES = { "SOL", "MAR" },
	-- A ball that has not gone STALE_MOVE m in STALE s is out of play (most
	-- often by a wall, past every leash) and drops back at kick-off.
	STALE = 8, -- s
	STALE_MOVE = 0.5, -- m
	-- The loop every human walks in this round (SimWorld.walk): the usual
	-- loop round the fountain, out to each goal mouth and each side wall on
	-- the way, so over a lap a dog on the leash reaches all of the plaça,
	-- and her human strolls across the goal mouth like a keeper who does
	-- not know there is a match. A meter or more clear of every prop.
	PITCH = table.freeze({
		vector.create(15, 0, 16),
		vector.create(16, 0, 9),
		vector.create(24, 0, 9),
		vector.create(25, 0, 16),
		vector.create(31, 0, 15),
		vector.create(31, 0, 25),
		vector.create(25, 0, 24),
		vector.create(24, 0, 31),
		vector.create(16, 0, 31),
		vector.create(15, 0, 24),
		vector.create(9.5, 0, 25),
		vector.create(9.5, 0, 15),
	}),
}

export type GoalEvent = { team: number, by: number, at: number }

export type FootballRound = {
	elapsed: number,
	over: boolean,
	teams: { number }, -- by pair: 1 (SOL, defends north) or 2 (MAR)
	goals: { number }, -- by team
	scores: { number }, -- by pair
	cheer: number, -- s left of the cheer after a goal; 0 in play
	goal_events: { GoalEvent },
	-- Where the ball was when it last went STALE_MOVE, and how long since.
	still_at: vector,
	still_for: number,
	drops: number, -- stale balls dropped back, for the tests
}

function FootballRound.new(pairs: number): FootballRound
	local r: FootballRound = {
		elapsed = 0,
		over = false,
		teams = {},
		goals = { 0, 0 },
		scores = {},
		cheer = 0,
		goal_events = {},
		still_at = FootballRound.KICKOFF,
		still_for = 0,
		drops = 0,
	}
	for _ = 1, pairs do
		FootballRound.join(r)
	end
	return r
end

-- How many pairs play for team t.
function FootballRound.size(r: FootballRound, t: number): number
	local n = 0
	for _, team in r.teams do
		if team == t then
			n += 1
		end
	end
	return n
end

-- A pair joins the smaller team (SOL on a tie). Returns its team.
function FootballRound.join(r: FootballRound): number
	local t = if FootballRound.size(r, 2) < FootballRound.size(r, 1) then 2 else 1
	table.insert(r.teams, t)
	table.insert(r.scores, 0)
	return t
end

function FootballRound.leave(r: FootballRound, i: number)
	table.remove(r.teams, i)
	table.remove(r.scores, i)
end

-- The team whose goal a ball at p is in: 1 for the north (SOL's), 2 for
-- the south (MAR's), 0 for neither.
function FootballRound.goal_at(p: vector): number
	if math.abs(p.x - FootballRound.MIDDLE_X) > FootballRound.MOUTH then
		return 0
	end
	local reach = FootballRound.LINE - FootballRound.BALL_RADIUS
	if p.z < FootballRound.NORTH_WALL + reach then
		return 1
	elseif p.z > FootballRound.SOUTH_WALL - reach then
		return 2
	end
	return 0
end

-- The goal team t attacks: the middle of its mouth on the goal line.
function FootballRound.target(t: number): vector
	local z = if t == 1
		then FootballRound.SOUTH_WALL - FootballRound.LINE
		else FootballRound.NORTH_WALL + FootballRound.LINE
	return vector.create(FootballRound.MIDDLE_X, 0, z)
end

-- The goal team t defends.
function FootballRound.own_goal(t: number): vector
	return FootballRound.target(3 - t)
end

-- One tick. ball: where the ball is; touch: the pair (index in the round)
-- that last moved it, 0 for none. Returns "drop" when the ball must go
-- back to KICKOFF (the cheer is over, or it went stale), else nil.
function FootballRound.step(r: FootballRound, ball: vector, touch: number, dt: number): "drop"?
	if r.over or #r.teams == 0 then
		return nil
	end
	r.elapsed += dt
	if r.cheer > 0 then
		r.cheer -= dt
		if r.cheer <= 0 then
			r.cheer = 0
			if r.elapsed >= FootballRound.LENGTH then
				FootballRound.finish(r)
			end
			r.still_at, r.still_for = FootballRound.KICKOFF, 0
			return "drop"
		end
		return nil
	end
	local in_goal = FootballRound.goal_at(ball)
	if in_goal ~= 0 then
		local scoring = 3 - in_goal
		r.goals[scoring] += 1
		for i, t in r.teams do
			if t == scoring then
				r.scores[i] += FootballRound.TEAM_GOAL
			end
		end
		local by = if r.teams[touch] == scoring then touch else 0
		if by ~= 0 then
			r.scores[by] += FootballRound.SCORER
		end
		table.insert(r.goal_events, { team = scoring, by = by, at = r.elapsed })
		r.cheer = FootballRound.CHEER
		if r.goals[scoring] >= FootballRound.GOALS_TO_WIN then
			FootballRound.finish(r)
		end
		return nil
	end
	if r.elapsed >= FootballRound.LENGTH then
		FootballRound.finish(r)
		return nil
	end
	local dx, dz = ball.x - r.still_at.x, ball.z - r.still_at.z
	if dx * dx + dz * dz > FootballRound.STALE_MOVE * FootballRound.STALE_MOVE then
		r.still_at, r.still_for = ball, 0
	else
		r.still_for += dt
		if r.still_for >= FootballRound.STALE then
			r.still_at, r.still_for = FootballRound.KICKOFF, 0
			r.drops += 1
			return "drop"
		end
	end
	return nil
end

-- The winning team, 0 on a draw.
function FootballRound.winner(r: FootballRound): number
	if r.goals[1] > r.goals[2] then
		return 1
	elseif r.goals[2] > r.goals[1] then
		return 2
	end
	return 0
end

function FootballRound.finish(r: FootballRound)
	if r.over then
		return
	end
	r.over = true
	local w = FootballRound.winner(r)
	for i, t in r.teams do
		if t == w then
			r.scores[i] += FootballRound.WIN_BONUS
		end
	end
end

function FootballRound.points(r: FootballRound, i: number): number
	return math.floor((r.scores[i] or 0) + 1e-9)
end

return FootballRound
