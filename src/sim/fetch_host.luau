--!strict
-- Runs Fetch frenzy (FetchRound) for a server, by player id: works solo from
-- 1 player up to 8, shows a scoreboard for REST seconds between rounds and
-- packs its state into one compact message for every client. Pure Luau.
local FetchRound = require("./fetch_round")

local FetchHost = {
	REST = 8, -- s of scoreboard between rounds
	NOWHERE = vector.create(1e6, 0, 1e6),
}

export type Where = {
	dog: vector,
	human: vector,
	planted: boolean,
	whirling: boolean,
	flung: boolean,
}

export type FetchHost = {
	round: FetchRound.FetchRound,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	last_event: number, -- how many of round.events have been sent
}

function FetchHost.new(seed: number): FetchHost
	return {
		round = FetchRound.new(0, seed),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		last_event = 0,
	}
end

local function fresh(h: FetchHost)
	h.seed += 1
	h.rounds += 1
	h.round = FetchRound.new(#h.ids, h.seed)
	h.last_event = 0
	h.rest = 0
end

function FetchHost.reset(h: FetchHost)
	fresh(h)
	h.rounds = 0
end

function FetchHost.join(h: FetchHost, id: number)
	if table.find(h.ids, id) then
		return
	end
	table.insert(h.ids, id)
	FetchRound.join(h.round)
	if #h.ids == 1 and h.rest <= 0 and h.round.elapsed == 0 then
		fresh(h)
		h.rounds = 0
	end
end

function FetchHost.leave(h: FetchHost, id: number)
	local i = table.find(h.ids, id)
	if i then
		table.remove(h.ids, i)
		FetchRound.leave(h.round, i)
	end
end

local function build_view(h: FetchHost, where: (id: number) -> Where?): FetchRound.View
	local view: FetchRound.View = { dogs = {}, humans = {}, planted = {}, flung = {} }
	for i, id in h.ids do
		local at = where(id)
		if at then
			view.dogs[i] = at.dog
			view.humans[i] = at.human
			view.planted[i] = at.planted
			view.flung[i] = at.flung
		else
			view.dogs[i] = FetchHost.NOWHERE
			view.humans[i] = FetchHost.NOWHERE
			view.planted[i] = false
			view.flung[i] = false
		end
	end
	return view
end

-- Player id barks (sniff or drop at human's feet). Returns glinting item id.
function FetchHost.bark(h: FetchHost, id: number, where: (id: number) -> Where?): number
	if h.rest > 0 or #h.ids == 0 then
		return 0
	end
	local by = table.find(h.ids, id)
	if not by then
		return 0
	end
	return FetchRound.bark(h.round, build_view(h, where), by)
end

-- Returns true on the tick a scoreboard finishes (so a server can rotate rounds).
function FetchHost.step(h: FetchHost, where: (id: number) -> Where?, dt: number): boolean
	if h.rest > 0 then
		h.rest -= dt
		if h.rest <= 0 then
			fresh(h)
			return true
		end
		return false
	end
	if #h.ids == 0 then
		return false
	end
	FetchRound.step(h.round, build_view(h, where), dt)
	if h.round.over then
		h.rest = FetchHost.REST
	end
	return false
end

export type ShownItem = {
	id: number,
	kind: FetchRound.ItemKind,
	buried: boolean,
	carrier: number, -- the player whose dog has it in her mouth, or 0
	x: number,
	z: number,
}

export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number,
	players: { { id: number, points: number, dig_pct: number, sniff_id: number } },
	items: { ShownItem },
	event: { kind: FetchRound.ItemKind, by: number, points: number }?,
}

local KIND_TO_NUM: { [FetchRound.ItemKind]: number } = { bone = 1, ball = 2, stick = 3 }
local NUM_TO_KIND: { FetchRound.ItemKind } = { "bone", "ball", "stick" }
-- An item's byte: its kind, whether it is buried, and who carries it, as a
-- place in the message's players (1 to 15, or 0).
local BURIED, CARRIER = 4, 16
local PHASES: { "waiting" | "playing" | "scores" } = { "waiting", "playing", "scores" }

function FetchHost.message(h: FetchHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids == 0 then 1 else 2
	local left = if h.rest > 0 then h.rest else FetchRound.LENGTH - r.elapsed
	local parts = {
		string.pack("<BfBB", phase, math.max(0, left), #h.ids, #r.items),
	}
	for i, id in h.ids do
		local pct = math.clamp(math.floor(r.dig_progress[i] / FetchRound.DIG_TIME * 255), 0, 255)
		table.insert(parts, string.pack("<dI2BI2", id, r.scores[i], pct, r.sniff_target[i]))
	end
	for _, it in r.items do
		local kind_n = KIND_TO_NUM[it.kind] or 1
		local flags = kind_n + (if it.buried then BURIED else 0) + it.carrier * CARRIER
		table.insert(parts, string.pack("<I2Bff", it.id, flags, it.position.x, it.position.z))
	end
	local ev = r.events[#r.events]
	if #r.events > h.last_event and ev and h.ids[ev.by] then
		h.last_event = #r.events
		table.insert(parts, string.pack("<BdB", KIND_TO_NUM[ev.kind] or 1, h.ids[ev.by], ev.points))
	else
		table.insert(parts, string.pack("<B", 0))
	end
	return table.concat(parts)
end

function FetchHost.read(msg: string): Shown
	local phase, left, np, ni, pos = string.unpack("<BfBB", msg)
	local players = {}
	for _ = 1, np do
		local id, points, pct, sniff_id, at = string.unpack("<dI2BI2", msg, pos)
		table.insert(players, {
			id = id,
			points = points,
			dig_pct = pct / 255,
			sniff_id = sniff_id,
		})
		pos = at
	end
	local items: { ShownItem } = {}
	for _ = 1, ni do
		local id, flags, x, z, at = string.unpack("<I2Bff", msg, pos)
		local kind_n = bit32.band(flags, 3)
		local by = players[flags // CARRIER]
		table.insert(items, {
			id = id,
			kind = NUM_TO_KIND[kind_n] or "bone",
			buried = bit32.band(flags, BURIED) ~= 0,
			carrier = if by then by.id else 0,
			x = x,
			z = z,
		})
		pos = at
	end
	local ev_kind, at = string.unpack("<B", msg, pos)
	local event: { kind: FetchRound.ItemKind, by: number, points: number }? = nil
	if ev_kind > 0 then
		local by: number, pts: number = string.unpack("<dB", msg, at)
		event = { kind = NUM_TO_KIND[ev_kind] or "bone", by = by, points = pts }
	end
	return {
		phase = PHASES[phase] or "waiting",
		left = left,
		players = players,
		items = items,
		event = event,
	}
end

return FetchHost
