--!strict
-- Runs Tag (TagRound) for a server, by player id rather than pair index:
-- players come and go, a round waits for a second player, and after a
-- round ends a scoreboard shows for REST seconds before the next starts.
-- Its state goes to every client as one short message. Pure Luau.
local TagRound = require("./tag_round")

local TagHost = {
	REST = 8, -- s of scoreboard between rounds
	-- Where a pair with nothing to show yet stands: far off, tagging nobody.
	NOWHERE = vector.create(1e6, 0, 1e6),
}

export type Where = { dog: vector, human: vector, rope: { vector } }

export type TagHost = {
	round: TagRound.TagRound,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	last_tag: number, -- how many of round.tags have been sent
}

function TagHost.new(seed: number): TagHost
	return {
		round = TagRound.new(0, seed),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		last_tag = 0,
	}
end

local function fresh(h: TagHost)
	h.seed += 1
	h.rounds += 1
	h.round = TagRound.new(#h.ids, h.seed)
	h.last_tag = 0
	h.rest = 0
end

-- A player joins: mid-round, safe for a moment; as the second player,
-- the round starts fresh.
function TagHost.join(h: TagHost, id: number)
	if table.find(h.ids, id) then
		return
	end
	table.insert(h.ids, id)
	TagRound.join(h.round)
	if #h.ids == 2 and h.rest <= 0 and h.round.elapsed == 0 then
		fresh(h)
		h.rounds = 0
	end
end

function TagHost.leave(h: TagHost, id: number)
	local i = table.find(h.ids, id)
	if i then
		table.remove(h.ids, i)
		TagRound.leave(h.round, i)
	end
end

local function build_view(h: TagHost, where: (id: number) -> Where?): TagRound.View
	local view: TagRound.View = { dogs = {}, humans = {}, ropes = {} }
	for i, id in h.ids do
		local at = where(id)
		if at then
			view.dogs[i] = at.dog
			view.humans[i] = at.human
			view.ropes[i] = at.rope
		else
			view.dogs[i] = TagHost.NOWHERE
			view.humans[i] = TagHost.NOWHERE
			view.ropes[i] = { TagHost.NOWHERE }
		end
	end
	return view
end

-- Player id barks; returns the player ids whose humans were stopped.
function TagHost.bark(h: TagHost, id: number, where: (id: number) -> Where?): { number }
	if h.rest > 0 or #h.ids < 2 then
		return {}
	end
	local by = table.find(h.ids, id)
	if not by then
		return {}
	end
	local hit = TagRound.bark(h.round, build_view(h, where), by)
	local out = {}
	for _, j in hit do
		local pid = h.ids[j]
		if pid then
			table.insert(out, pid)
		end
	end
	return out
end

-- One tick: where says where each player's pair is (nil before it shows).
-- A round runs only with two pairs or more. Returns true when a scoreboard
-- finishes so a server can rotate rounds.
function TagHost.step(h: TagHost, where: (id: number) -> Where?, dt: number): boolean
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
	TagRound.step(h.round, build_view(h, where), dt)
	if h.round.over then
		h.rest = TagHost.REST
	end
	return false
end

-- What a client is told.
export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number, -- s of round, or of scoreboard
	it: number, -- player id; 0 for none
	players: { { id: number, points: number, safe: boolean, stopped: boolean } },
	-- The newest tag not yet sent, if any.
	tag: { kind: TagRound.Kind, from: number, to: number }?,
}

local KINDS = { touch = 1, wrap = 2 }

-- "<BfdB": phase, seconds left, it, players; per player "<dI2B" id,
-- points, safe; then "<B" a tag (0 none, 1 touch, 2 wrap) and "<dd" from,
-- to when there is one.
function TagHost.message(h: TagHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids < 2 then 1 else 2
	local left = if h.rest > 0 then h.rest else TagRound.LENGTH - r.elapsed
	local parts = {
		string.pack(
			"<BfdB",
			phase,
			math.max(0, left),
			if r.it > 0 then h.ids[r.it] or 0 else 0,
			#h.ids
		),
	}
	for i, id in h.ids do
		local flags = (if r.safe[i] > 0 then 1 else 0) + (if r.stopped[i] > 0 then 2 else 0)
		table.insert(parts, string.pack("<dI2B", id, TagRound.points(r, i), flags))
	end
	local tag = r.tags[#r.tags]
	if #r.tags > h.last_tag and tag and h.ids[tag.from] and h.ids[tag.to] then
		h.last_tag = #r.tags
		table.insert(parts, string.pack("<Bdd", KINDS[tag.kind], h.ids[tag.from], h.ids[tag.to]))
	else
		table.insert(parts, string.pack("<B", 0))
	end
	return table.concat(parts)
end

local PHASES: { "waiting" | "playing" | "scores" } = { "waiting", "playing", "scores" }

function TagHost.read(msg: string): Shown
	local phase, left, it, n, pos = string.unpack("<BfdB", msg)
	local players = {}
	for _ = 1, n do
		local id, points, flags, at = string.unpack("<dI2B", msg, pos)
		table.insert(players, {
			id = id,
			points = points,
			safe = bit32.band(flags, 1) ~= 0,
			stopped = bit32.band(flags, 2) ~= 0,
		})
		pos = at
	end
	local kind, at = string.unpack("<B", msg, pos)
	local tag: { kind: TagRound.Kind, from: number, to: number }? = nil
	if kind > 0 then
		local from: number, to: number = string.unpack("<dd", msg, at)
		local k: TagRound.Kind = if kind == 2 then "wrap" else "touch"
		tag = { kind = k, from = from, to = to }
	end
	return { phase = PHASES[phase], left = left, it = it, players = players, tag = tag }
end

return TagHost
