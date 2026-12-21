--!strict
-- Runs Square football (FootballRound) for a server, by player id, and
-- owns its ball (BallSim): a round waits for a second pair, shows a
-- scoreboard for REST seconds after it ends and packs its state, the
-- ball's included, into one short message for every client. The ball
-- touches every pair, so only a server that steps the one true plaça
-- (networking scheme A) plays it. Pure Luau.
local BallSim = require("./ball_sim")
local FootballRound = require("./football_round")
local SimWorld = require("./sim_world")

local FootballHost = {
	REST = 8, -- s of scoreboard between rounds
}

export type FootballHost = {
	round: FootballRound.FootballRound,
	ball: BallSim.Ball,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	last_goal: number, -- how many of round.goal_events have been sent
	kicked: boolean, -- a kick not yet sent
}

function FootballHost.new(seed: number): FootballHost
	return {
		round = FootballRound.new(0),
		ball = BallSim.new(FootballRound.KICKOFF),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		last_goal = 0,
		kicked = false,
	}
end

local function fresh(h: FootballHost)
	h.seed += 1
	h.rounds += 1
	h.round = FootballRound.new(#h.ids)
	BallSim.drop(h.ball, FootballRound.KICKOFF)
	h.last_goal = 0
	h.kicked = false
	h.rest = 0
end

-- A fresh round, for a server rotating to Square football.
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

-- The team player id plays for, 0 when not playing.
function FootballHost.team(h: FootballHost, id: number): number
	local i = table.find(h.ids, id)
	return if i then h.round.teams[i] else 0
end

-- The round's pair index of the world's pair k.
local function pair_of(h: FootballHost, k: number, index: (id: number) -> number): number
	if k == 0 then
		return 0
	end
	for i, id in h.ids do
		if index(id) == k then
			return i
		end
	end
	return 0
end

local function playing(h: FootballHost): boolean
	return h.rest <= 0 and #h.ids >= 2 and not h.round.over
end

-- Player id barks: a kick when her dog is beside the ball. index gives a
-- player's pair in w.
function FootballHost.bark(
	h: FootballHost,
	id: number,
	w: SimWorld.SimWorld,
	index: (id: number) -> number
)
	if not playing(h) or h.round.cheer > 0 then
		return
	end
	local k = index(id)
	local dog = w.dogs[k]
	if dog and BallSim.kick(h.ball, k, dog) then
		h.kicked = true
	end
end

-- One tick, after the world's. A round runs only with two pairs or more.
-- Returns true when a scoreboard finishes so a server can rotate rounds.
function FootballHost.step(
	h: FootballHost,
	w: SimWorld.SimWorld,
	index: (id: number) -> number,
	dt: number
): boolean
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
	BallSim.step(h.ball, w, dt)
	local touch = pair_of(h, h.ball.last_touch, index)
	if FootballRound.step(h.round, h.ball.position, touch, dt) == "drop" then
		BallSim.drop(h.ball, FootballRound.KICKOFF)
	end
	if h.round.over then
		h.rest = FootballHost.REST
	end
	return false
end

export type Goal = { team: number, by: number } -- by: a player id, 0 own goal

-- What a client is told.
export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number, -- s of round, or of scoreboard
	goals: { number }, -- by team
	players: { { id: number, points: number, team: number } },
	ball: vector,
	velocity: vector,
	goal: Goal?, -- the newest goal not yet sent
	kicked: boolean, -- a kick since the last message
}

-- "<BfBBB": phase, seconds left, goals of SOL and MAR, players; per player
-- "<dI2B" id, points, team; "<fffff" the ball's x, y, z and its x and z
-- speed; "<B" 1 and "<Bd" team and scorer id for a goal (else 0); "<B"
-- 1 for a kick.
function FootballHost.message(h: FootballHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids < 2 then 1 else 2
	local left = if h.rest > 0 then h.rest else FootballRound.LENGTH - r.elapsed
	local parts = {
		string.pack(
			"<BfBBB",
			phase,
			math.max(0, left),
			math.min(255, r.goals[1]),
			math.min(255, r.goals[2]),
			#h.ids
		),
	}
	for i, id in h.ids do
		local points = math.clamp(FootballRound.points(r, i), 0, 65535)
		table.insert(parts, string.pack("<dI2B", id, points, r.teams[i]))
	end
	local p, v = h.ball.position, h.ball.velocity
	table.insert(parts, string.pack("<fffff", p.x, p.y, p.z, v.x, v.z))
	local event = r.goal_events[#r.goal_events]
	if #r.goal_events > h.last_goal and event then
		h.last_goal = #r.goal_events
		local by = if event.by ~= 0 then h.ids[event.by] or 0 else 0
		table.insert(parts, string.pack("<BBd", 1, event.team, by))
	else
		table.insert(parts, string.pack("<B", 0))
	end
	table.insert(parts, string.pack("<B", if h.kicked then 1 else 0))
	h.kicked = false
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
	local x, y, z, vx, vz, at = string.unpack("<fffff", msg, pos)
	local has, after = string.unpack("<B", msg, at)
	local goal: Goal? = nil
	if has == 1 then
		local team, by, rest = string.unpack("<Bd", msg, after)
		goal = { team = team, by = by }
		after = rest
	end
	local kicked = string.unpack("<B", msg, after)
	return {
		phase = PHASES[phase] or "waiting",
		left = left,
		goals = { g1, g2 },
		players = players,
		ball = vector.create(x, y, z),
		velocity = vector.create(vx, 0, vz),
		goal = goal,
		kicked = kicked == 1,
	}
end

return FootballHost
