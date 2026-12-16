--!strict
-- Runs Square football (FootballRound) for a server, by player id: a round
-- waits for a second pair, steps the ball with the world while it is in
-- play, kicks it on a bark, shows a scoreboard for REST seconds after the
-- round ends and packs its state, the ball's included, into one short
-- message for every client. The ball touches every pair, so only a server
-- that steps the one true plaça (networking scheme A) plays football.
-- Pure Luau.
local BallSim = require("./ball_sim")
local FootballRound = require("./football_round")
local SimWorld = require("./sim_world")

local FootballHost = {
	REST = 8, -- s of scoreboard between rounds
}

-- The plaça the server steps: its world, and the world's pair index for a
-- player id (0 for none).
export type Pitch = {
	world: () -> SimWorld.SimWorld,
	index: (id: number) -> number,
}

export type FootballHost = {
	round: FootballRound.FootballRound,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	last_goal: number, -- how many of round.log have been sent
	kick: number, -- the id of the newest kick not yet sent, 0 none
}

function FootballHost.new(seed: number): FootballHost
	return {
		round = FootballRound.new(0),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		last_goal = 0,
		kick = 0,
	}
end

local function fresh(h: FootballHost)
	h.seed += 1
	h.rounds += 1
	h.round = FootballRound.new(0)
	for _ = 1, #h.ids do
		FootballRound.join(h.round)
	end
	h.last_goal = 0
	h.kick = 0
	h.rest = 0
end

-- A fresh round, for a server rotating to football.
function FootballHost.reset(h: FootballHost)
	fresh(h)
	h.rounds = 0
end

function FootballHost.join(h: FootballHost, id: number)
	if table.find(h.ids, id) then
		return
	end
	table.insert(h.ids, id)
	FootballRound.join(h.round)
	if #h.ids == 2 and h.rest <= 0 and h.round.elapsed == 0 then
		fresh(h)
		h.rounds = 0
	end
end

function FootballHost.leave(h: FootballHost, id: number)
	local i = table.find(h.ids, id)
	if i then
		table.remove(h.ids, i)
		FootballRound.leave(h.round, i)
	end
end

-- Player id's team, 0 when not playing.
function FootballHost.team_of(h: FootballHost, id: number): number
	local i = table.find(h.ids, id)
	return if i then h.round.team[i] else 0
end

-- Player id barks: a kick when her dog is near the ball.
function FootballHost.bark(h: FootballHost, id: number, pitch: Pitch)
	if h.rest > 0 or #h.ids < 2 or not FootballRound.live(h.round) then
		return
	end
	local i = pitch.index(id)
	if i == 0 or not table.find(h.ids, id) then
		return
	end
	if BallSim.kick(h.round.ball, i, pitch.world().dogs[i]) then
		h.kick = id
	end
end

-- One tick. A round runs only with two pairs or more. Returns true when a
-- scoreboard finishes so a server can rotate rounds.
function FootballHost.step(h: FootballHost, pitch: Pitch, dt: number): boolean
	if h.rest > 0 then
		h.rest -= dt
		if h.rest <= 0 then
			fresh(h)
			return true
		end
		return false
	end
	if #h.ids < 2 then
		return false
	end
	local r = h.round
	local toucher = 0
	if FootballRound.live(r) then
		BallSim.step(r.ball, pitch.world(), dt)
		local touch = r.ball.last_touch
		if touch > 0 then
			for i, id in h.ids do
				if pitch.index(id) == touch then
					toucher = i
				end
			end
		end
	end
	FootballRound.step(r, toucher, dt)
	if r.over then
		h.rest = FootballHost.REST
	end
	return false
end

-- What a client is told.
export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number, -- s of round, or of scoreboard
	goals: { number }, -- by team
	players: { { id: number, points: number, team: number } },
	ball: vector, -- on the floor
	ball_v: vector,
	cheer: boolean, -- the ball rests after a goal
	goal: { team: number, by: number }?, -- the newest goal not yet sent; by is an id or 0
	kick: number, -- the id of the newest kick not yet sent, 0 none
}

-- "<BfBBB": phase, seconds left, goals of team 1 and 2, players; per
-- player "<dI2B" id, points, team; "<ffffB" the ball's x, z, its velocity's
-- x, z and 1 while it rests; "<Bd" the team and scorer id of a goal (team
-- 0 for none); "<d" the id of a kick (0 for none).
function FootballHost.message(h: FootballHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids < 2 then 1 else 2
	local left = if h.rest > 0 then h.rest else FootballRound.LENGTH - r.elapsed
	local parts = {
		string.pack("<BfBBB", phase, math.max(0, left), r.goals[1], r.goals[2], #h.ids),
	}
	for i, id in h.ids do
		local points = math.clamp(math.floor(FootballRound.points(r, i)), 0, 65535)
		table.insert(parts, string.pack("<dI2B", id, points, r.team[i]))
	end
	local b = r.ball
	table.insert(
		parts,
		string.pack(
			"<ffffB",
			b.position.x,
			b.position.z,
			b.velocity.x,
			b.velocity.z,
			if r.cheer > 0 then 1 else 0
		)
	)
	local goal = r.log[#r.log]
	if #r.log > h.last_goal and goal then
		h.last_goal = #r.log
		table.insert(
			parts,
			string.pack("<Bd", goal.team, if goal.by > 0 then h.ids[goal.by] or 0 else 0)
		)
	else
		table.insert(parts, string.pack("<Bd", 0, 0))
	end
	table.insert(parts, string.pack("<d", h.kick))
	h.kick = 0
	return table.concat(parts)
end

local PHASES: { "waiting" | "playing" | "scores" } = { "waiting", "playing", "scores" }

function FootballHost.read(msg: string): Shown
	local phase, left, g1, g2, n, pos = string.unpack("<BfBBB", msg)
	local players = {}
	for _ = 1, n do
		local id, points, team, at = string.unpack("<dI2B", msg, pos)
		table.insert(players, { id = id, points = points, team = team })
		pos = at
	end
	local bx, bz, vx, vz, cheer, at = string.unpack("<ffffB", msg, pos)
	local team, by, after = string.unpack("<Bd", msg, at)
	local kick = string.unpack("<d", msg, after)
	return {
		phase = PHASES[phase] or "waiting",
		left = left,
		goals = { g1, g2 },
		players = players,
		ball = vector.create(bx, 0, bz),
		ball_v = vector.create(vx, 0, vz),
		cheer = cheer == 1,
		goal = if team > 0 then { team = team, by = by } else nil,
		kick = kick,
	}
end

return FootballHost
