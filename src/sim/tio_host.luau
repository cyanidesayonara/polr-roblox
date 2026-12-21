--!strict
-- Runs Tió de Nadal (TioRound) for a server, by player id: counts barks
-- near the tió, drops his presents clear of anything solid in the one
-- true plaça, waits for a second pair, shows a scoreboard for REST seconds
-- after the round and packs its state into one short message for every
-- client. Scheme A only, like Square football. Pure Luau.
local Collide = require("./collide")
local DogSim = require("./dog_sim")
local SimWorld = require("./sim_world")
local TioRound = require("./tio_round")

local TioHost = {
	REST = 8, -- s of scoreboard between rounds
}

export type TioHost = {
	round: TioRound.TioRound,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	-- Since the last message: ids whose bark counted, ids that gave a
	-- present (and its kind) and presents dropped.
	sang: { number },
	given: { { id: number, kind: TioRound.Kind } },
	dropped: number,
}

function TioHost.new(seed: number): TioHost
	return {
		round = TioRound.new(0, seed),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		sang = {},
		given = {},
		dropped = 0,
	}
end

local function fresh(h: TioHost)
	h.seed += 1
	h.rounds += 1
	h.round = TioRound.new(#h.ids, h.seed)
	h.rest = 0
	table.clear(h.sang)
	table.clear(h.given)
	h.dropped = 0
end

-- A fresh round, for a server rotating to Tió de Nadal.
function TioHost.reset(h: TioHost)
	fresh(h)
	h.rounds = 0
end

function TioHost.join(h: TioHost, id: number)
	if table.find(h.ids, id) then
		return
	end
	table.insert(h.ids, id)
	TioRound.join(h.round)
	if #h.ids == 2 and h.rest <= 0 and h.round.elapsed == 0 then
		fresh(h)
		h.rounds = 0
	end
end

function TioHost.leave(h: TioHost, id: number, dog_at: vector?)
	local i = table.find(h.ids, id)
	if i then
		table.remove(h.ids, i)
		TioRound.leave(h.round, i, dog_at)
	end
end

function TioHost.running(h: TioHost): boolean
	return h.rest <= 0 and #h.ids >= 2 and not h.round.over
end

-- Player id barks; index gives her pair in w.
function TioHost.bark(h: TioHost, id: number, w: SimWorld.SimWorld, index: (id: number) -> number)
	local i = table.find(h.ids, id)
	local dog = w.dogs[index(id)]
	if i and dog and TioHost.running(h) then
		TioRound.bark(h.round, i, dog.position)
	end
end

-- One tick, after the world's. Returns true when a scoreboard finishes so
-- a server can rotate rounds.
function TioHost.step(
	h: TioHost,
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
	local r = h.round
	local dogs, humans = {}, {}
	for i, id in h.ids do
		local k = index(id)
		local dog, human = w.dogs[k], w.humans[k]
		-- A pair the world does not hold yet stands far off.
		dogs[i] = if dog then dog.position else vector.create(-100, 0, -100)
		humans[i] = if human then human.position else vector.create(-100, 0, -100)
	end
	local verses = r.verses
	TioRound.step(r, dogs, humans, dt, function(p: vector): vector
		local out = Collide.push_out_near(w.solid_grid, p, DogSim.RADIUS + 0.3, 1)
		return vector.create(out.x, 0, out.z)
	end)
	if r.verses > verses then
		h.dropped += r.dropped
	end
	for _, i in r.sang do
		table.insert(h.sang, h.ids[i])
	end
	table.clear(r.sang)
	for _, g in r.given do
		table.insert(h.given, { id = h.ids[g.by], kind = g.kind })
	end
	table.clear(r.given)
	if r.over then
		h.rest = TioHost.REST
	end
	return false
end

export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number, -- s of round, or of scoreboard
	verse_t: number, -- s into the verse
	due: number, -- presents the verse would drop now
	players: { { id: number, points: number, sung: number, carrying: number } },
	presents: { { id: number, kind: TioRound.Kind, x: number, z: number } },
	dropped: number,
	sang: { number },
	given: { { id: number, kind: TioRound.Kind } },
}

local function kind_of(code: number): TioRound.Kind
	return if code == 2 then "box" else "torro"
end

local function kind_code(k: TioRound.Kind): number
	return if k == "box" then 2 else 1
end

-- "<BffBB": phase, seconds left, seconds into the verse, presents due,
-- players; per player "<dI2BB" id, points, barks counted this verse and
-- what its dog carries (0, 1 torró, 2 box); "<B" presents on the ground
-- and per present "<I2Bff" id, kind, x and z; "<B" presents dropped;
-- "<B" and per id "<d" barks counted; "<B" and per gift "<dB" id, kind.
function TioHost.message(h: TioHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids < 2 then 1 else 2
	local left = if h.rest > 0 then h.rest else TioRound.LENGTH - r.elapsed
	local parts = {
		string.pack("<BffBB", phase, math.max(0, left), r.verse_t, TioRound.due(r), #h.ids),
	}
	for i, id in h.ids do
		local carrying = 0
		for _, p in r.presents do
			if p.id == r.carrying[i] then
				carrying = kind_code(p.kind)
			end
		end
		table.insert(
			parts,
			string.pack("<dI2BB", id, math.clamp(r.scores[i], 0, 65535), r.sung[i], carrying)
		)
	end
	local ground = {}
	for _, p in r.presents do
		if p.carrier == 0 then
			table.insert(ground, p)
		end
	end
	table.insert(parts, string.pack("<B", #ground))
	for _, p in ground do
		table.insert(
			parts,
			string.pack("<I2Bff", p.id % 65536, kind_code(p.kind), p.position.x, p.position.z)
		)
	end
	table.insert(parts, string.pack("<B", math.min(255, h.dropped)))
	table.insert(parts, string.pack("<B", math.min(255, #h.sang)))
	for k = 1, math.min(255, #h.sang) do
		table.insert(parts, string.pack("<d", h.sang[k]))
	end
	table.insert(parts, string.pack("<B", math.min(255, #h.given)))
	for k = 1, math.min(255, #h.given) do
		local g = h.given[k]
		table.insert(parts, string.pack("<dB", g.id, kind_code(g.kind)))
	end
	table.clear(h.sang)
	table.clear(h.given)
	h.dropped = 0
	return table.concat(parts)
end

local PHASES: { "waiting" | "playing" | "scores" } = { "waiting", "playing", "scores" }

function TioHost.read(msg: string): Shown
	local phase, left, verse_t, due, n, pos = string.unpack("<BffBB", msg)
	local players = {}
	for _ = 1, n do
		local id, points, sung, carrying, at = string.unpack("<dI2BB", msg, pos)
		table.insert(players, { id = id, points = points, sung = sung, carrying = carrying })
		pos = at
	end
	local count
	count, pos = string.unpack("<B", msg, pos)
	local presents = {}
	for _ = 1, count do
		local id, kind, x, z, at = string.unpack("<I2Bff", msg, pos)
		table.insert(presents, { id = id, kind = kind_of(kind), x = x, z = z })
		pos = at
	end
	local dropped
	dropped, pos = string.unpack("<B", msg, pos)
	local sang = {}
	count, pos = string.unpack("<B", msg, pos)
	for _ = 1, count do
		local id, at = string.unpack("<d", msg, pos)
		table.insert(sang, id)
		pos = at
	end
	local given = {}
	count, pos = string.unpack("<B", msg, pos)
	for _ = 1, count do
		local id, kind, at = string.unpack("<dB", msg, pos)
		table.insert(given, { id = id, kind = kind_of(kind) })
		pos = at
	end
	return {
		phase = PHASES[phase] or "waiting",
		left = left,
		verse_t = verse_t,
		due = due,
		players = players,
		presents = presents,
		dropped = dropped,
		sang = sang,
		given = given,
	}
end

return TioHost
