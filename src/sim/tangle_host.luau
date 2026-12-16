--!strict
-- Runs Embolic (Tangle) (TangleRound) for a server, by player id: a round
-- waits for a second pair, shows a scoreboard for REST seconds after it
-- ends and packs its state into one short message for every client. Only
-- a server that steps the one true plaça (networking scheme A) knows whose
-- leashes cross, so only it plays Tangle. Pure Luau.
local TangleRound = require("./tangle_round")

local TangleHost = {
	REST = 8, -- s of scoreboard between rounds
	NOWHERE = vector.create(1e6, 0, 1e6),
}

export type Where = {
	dog: vector,
	human: vector,
	rope: { vector },
	flung: boolean,
	crossings: number, -- other leashes crossed with this pair's now
}

export type Bark = { by: number, count: number }

export type TangleHost = {
	round: TangleRound.TangleRound,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	last_splash: number, -- how many of round.splashes have been sent
	bark: Bark?, -- the newest bark not yet sent
}

function TangleHost.new(seed: number): TangleHost
	return {
		round = TangleRound.new(0),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		last_splash = 0,
		bark = nil,
	}
end

local function fresh(h: TangleHost)
	h.seed += 1
	h.rounds += 1
	h.round = TangleRound.new(#h.ids)
	h.last_splash = 0
	h.bark = nil
	h.rest = 0
end

-- A fresh round, for a server rotating to Tangle.
function TangleHost.reset(h: TangleHost)
	fresh(h)
	h.rounds = 0
end

function TangleHost.join(h: TangleHost, id: number)
	if table.find(h.ids, id) then
		return
	end
	table.insert(h.ids, id)
	TangleRound.join(h.round)
	if #h.ids == 2 and h.rest <= 0 and h.round.elapsed == 0 then
		fresh(h)
		h.rounds = 0
	end
end

function TangleHost.leave(h: TangleHost, id: number)
	local i = table.find(h.ids, id)
	if i then
		table.remove(h.ids, i)
		TangleRound.leave(h.round, i)
	end
end

local function build_view(h: TangleHost, where: (id: number) -> Where?): TangleRound.View
	local view: TangleRound.View = { humans = {}, flung = {}, crossings = {} }
	for i, id in h.ids do
		local at = where(id)
		view.humans[i] = if at then at.human else TangleHost.NOWHERE
		view.flung[i] = if at then at.flung else false
		view.crossings[i] = if at then at.crossings else 0
	end
	return view
end

-- Player id barks: "Knot!" and its crossing count over its head.
function TangleHost.bark(h: TangleHost, id: number)
	if h.rest > 0 or #h.ids < 2 then
		return
	end
	local by = table.find(h.ids, id)
	if by then
		h.bark = { by = id, count = TangleRound.bark(h.round, by) }
	end
end

-- One tick. A round runs only with two pairs or more. Returns true when a
-- scoreboard finishes so a server can rotate rounds.
function TangleHost.step(h: TangleHost, where: (id: number) -> Where?, dt: number): boolean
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
	TangleRound.step(h.round, build_view(h, where), dt)
	if h.round.over then
		h.rest = TangleHost.REST
	end
	return false
end

-- What a client is told.
export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number, -- s of round, or of scoreboard
	knots: number, -- crossings on the plaça when the round ended
	players: { { id: number, points: number, crossings: number } },
	bark: Bark?, -- the newest bark not yet sent
	splash: number, -- player id of the newest splash not yet sent; 0 none
}

-- "<BfBB": phase, seconds left, final knots, players; per player "<dI2B"
-- id, points, crossings; then "<B" 1 and "<dB" id, count for a bark (else
-- 0), and "<d" the id of a splash (0 for none).
function TangleHost.message(h: TangleHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids < 2 then 1 else 2
	local left = if h.rest > 0 then h.rest else TangleRound.LENGTH - r.elapsed
	local parts = {
		string.pack("<BfBB", phase, math.max(0, left), math.min(255, r.final_knots), #h.ids),
	}
	for i, id in h.ids do
		local points = math.clamp(TangleRound.points(r, i), 0, 65535)
		table.insert(parts, string.pack("<dI2B", id, points, math.min(255, r.crossings[i])))
	end
	local bark = h.bark
	if bark then
		h.bark = nil
		table.insert(parts, string.pack("<BdB", 1, bark.by, math.min(255, bark.count)))
	else
		table.insert(parts, string.pack("<B", 0))
	end
	local splash = r.splashes[#r.splashes]
	local by = 0
	if #r.splashes > h.last_splash and splash then
		h.last_splash = #r.splashes
		by = h.ids[splash.by] or 0
	end
	table.insert(parts, string.pack("<d", by))
	return table.concat(parts)
end

local PHASES: { "waiting" | "playing" | "scores" } = { "waiting", "playing", "scores" }

function TangleHost.read(msg: string): Shown
	local phase, left, knots, n, pos = string.unpack("<BfBB", msg)
	local players = {}
	for _ = 1, n do
		local id, points, crossings, at = string.unpack("<dI2B", msg, pos)
		table.insert(players, { id = id, points = points, crossings = crossings })
		pos = at
	end
	local has, at = string.unpack("<B", msg, pos)
	local bark: Bark? = nil
	if has == 1 then
		local by, count, after = string.unpack("<dB", msg, at)
		bark = { by = by, count = count }
		at = after
	end
	local splash = string.unpack("<d", msg, at)
	return {
		phase = PHASES[phase] or "waiting",
		left = left,
		knots = knots,
		players = players,
		bark = bark,
		splash = splash,
	}
end

return TangleHost
