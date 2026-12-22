--!strict
-- Runs The loop (LoopRound) for a server, by player id: a round waits for
-- a second pair, shows a scoreboard for REST seconds after it ends and
-- packs its state into one short message for every client. A race needs
-- every human on the one true plaça, so only a server that steps it
-- (networking scheme A) runs it. Pure Luau.
local HumanSim = require("./human_sim")
local LoopRound = require("./loop_round")
local SimWorld = require("./sim_world")

local LoopHost = {
	REST = 8, -- s of scoreboard between rounds
}

export type LoopHost = {
	round: LoopRound.LoopRound,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	last_finish: number, -- how many of round.finishes have been sent
	-- Ids of the pairs that have finished, in order: a pair that leaves
	-- moves the others' indices, not this.
	finish_ids: { number },
	hurried: { number }, -- ids whose "Come on!" worked since the last message
}

function LoopHost.new(seed: number): LoopHost
	return {
		round = LoopRound.new(0),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		last_finish = 0,
		finish_ids = {},
		hurried = {},
	}
end

local function fresh(h: LoopHost)
	h.seed += 1
	h.rounds += 1
	h.round = LoopRound.new(#h.ids)
	h.last_finish = 0
	h.finish_ids = {}
	h.hurried = {}
	h.rest = 0
end

-- A fresh round, for a server rotating to The loop.
function LoopHost.reset(h: LoopHost)
	fresh(h)
	h.rounds = 0
end

function LoopHost.join(h: LoopHost, id: number)
	if table.find(h.ids, id) then
		return
	end
	table.insert(h.ids, id)
	LoopRound.join(h.round)
	if #h.ids == 2 and h.rest <= 0 and h.round.elapsed == 0 then
		fresh(h)
		h.rounds = 0
	end
end

function LoopHost.leave(h: LoopHost, id: number)
	local i = table.find(h.ids, id)
	if i then
		table.remove(h.ids, i)
		LoopRound.leave(h.round, i)
	end
end

local function playing(h: LoopHost): boolean
	return h.rest <= 0 and #h.ids >= 2 and not h.round.over
end

-- Whether a race runs: then humans step out for a pull (SimWorld.eager).
-- A client knows it from the message's phase.
function LoopHost.running(h: LoopHost): boolean
	return playing(h)
end

-- Player id barks "Come on!": their human hurries, if the race runs and
-- their last was long enough ago.
function LoopHost.bark(h: LoopHost, id: number, w: SimWorld.SimWorld, index: (id: number) -> number)
	local i = table.find(h.ids, id)
	local human = w.humans[index(id)]
	if i and human and playing(h) and LoopRound.hurry(h.round, i) then
		HumanSim.hurry(human, LoopRound.HURRY)
		table.insert(h.hurried, id)
	end
end

-- One tick, after the world's. Returns true when a scoreboard finishes so
-- a server can rotate rounds.
function LoopHost.step(
	h: LoopHost,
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
	local at = {}
	for i, id in h.ids do
		local human = w.humans[index(id)]
		-- A pair the world does not hold yet stands still at its start.
		at[i] = if human then human.position else nil
	end
	local before = #h.round.finishes
	LoopRound.step(h.round, at :: { vector }, dt)
	for k = before + 1, #h.round.finishes do
		table.insert(h.finish_ids, h.ids[h.round.finishes[k].pair] or 0)
	end
	if h.round.over then
		h.rest = LoopHost.REST
	end
	return false
end

-- The meters pair id has walked, and its place in the race now (0 when
-- not racing).
function LoopHost.progress(h: LoopHost, id: number): (number, number)
	local i = table.find(h.ids, id)
	if not i then
		return 0, 0
	end
	return h.round.walked[i], LoopRound.standing(h.round, i)
end

export type Finish = { id: number, place: number }

-- What a client is told.
export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number, -- s of round, or of scoreboard
	-- Per player: meters walked of the race, place now (finished or not),
	-- finished place (0 while racing) and points.
	players: { { id: number, walked: number, standing: number, place: number, points: number } },
	finish: Finish?, -- the newest finish not yet sent
	hurried: { number }, -- ids whose "Come on!" worked since the last
}

-- "<BfB": phase, seconds left, players; per player "<dfBBI2" id, meters
-- walked, standing, place, points; "<B" 1 and "<dB" id and place for a
-- finish (else 0); "<B" and per id "<d" the hurried.
function LoopHost.message(h: LoopHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids < 2 then 1 else 2
	local left = if h.rest > 0 then h.rest else LoopRound.LENGTH - r.elapsed
	if phase == 2 and r.first_in then
		left = math.min(left, (r.first_in :: number) + LoopRound.CLOSE - r.elapsed)
	end
	local parts = { string.pack("<BfB", phase, math.max(0, left), #h.ids) }
	for i, id in h.ids do
		table.insert(
			parts,
			string.pack(
				"<dfBBI2",
				id,
				r.walked[i],
				LoopRound.standing(r, i),
				r.place[i],
				math.clamp(LoopRound.points(r, i), 0, 65535)
			)
		)
	end
	if #h.finish_ids > h.last_finish then
		h.last_finish = #h.finish_ids
		local f = r.finishes[h.last_finish]
		table.insert(
			parts,
			string.pack("<BdB", 1, h.finish_ids[h.last_finish], if f then f.place else 0)
		)
	else
		table.insert(parts, string.pack("<B", 0))
	end
	table.insert(parts, string.pack("<B", math.min(255, #h.hurried)))
	for k = 1, math.min(255, #h.hurried) do
		table.insert(parts, string.pack("<d", h.hurried[k]))
	end
	table.clear(h.hurried)
	return table.concat(parts)
end

local PHASES: { "waiting" | "playing" | "scores" } = { "waiting", "playing", "scores" }

function LoopHost.read(msg: string): Shown
	local phase, left, n, pos = string.unpack("<BfB", msg)
	local players = {}
	for _ = 1, n do
		local id, walked, standing, place, points, at = string.unpack("<dfBBI2", msg, pos)
		table.insert(
			players,
			{ id = id, walked = walked, standing = standing, place = place, points = points }
		)
		pos = at
	end
	local has, after = string.unpack("<B", msg, pos)
	local finish: Finish? = nil
	if has == 1 then
		local id, place, at = string.unpack("<dB", msg, after)
		finish = { id = id, place = place }
		after = at
	end
	local hurried = {}
	local count
	count, after = string.unpack("<B", msg, after)
	for _ = 1, count do
		local id, at = string.unpack("<d", msg, after)
		table.insert(hurried, id)
		after = at
	end
	return {
		phase = PHASES[phase] or "waiting",
		left = left,
		players = players,
		finish = finish,
		hurried = hurried,
	}
end

return LoopHost
