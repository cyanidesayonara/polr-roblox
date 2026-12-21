--!strict
-- Runs Un, dos, tres, pica paret (WallRound) for a server, by player id:
-- watches each pair in the one true plaça, turns a caught human back,
-- waits for a second pair, shows a scoreboard for REST seconds after the
-- round and packs its state into one short message for every client.
-- Scheme A only, like Square football. Pure Luau.
local SimWorld = require("./sim_world")
local WallRound = require("./wall_round")

local WallHost = {
	REST = 8, -- s of scoreboard between rounds
}

export type WallHost = {
	round: WallRound.WallRound,
	ids: { number }, -- by pair index in the round
	seed: number,
	rest: number, -- s of scoreboard left; 0 while a round runs
	rounds: number,
	-- By player id: where the human and dog were last tick, the route
	-- point the human headed for, and whether he is turned back.
	last_human: { [number]: vector },
	last_dog: { [number]: vector },
	last_next: { [number]: number },
	turned: { [number]: boolean },
	-- Ids caught and ids that touched the wall since the last message.
	caught: { [number]: boolean },
	touched: { [number]: boolean },
}

function WallHost.new(seed: number): WallHost
	return {
		round = WallRound.new(0, seed),
		ids = {},
		seed = seed,
		rest = 0,
		rounds = 0,
		last_human = {},
		last_dog = {},
		last_next = {},
		turned = {},
		caught = {},
		touched = {},
	}
end

local function fresh(h: WallHost)
	h.seed += 1
	h.rounds += 1
	h.round = WallRound.new(#h.ids, h.seed)
	h.rest = 0
	table.clear(h.last_human)
	table.clear(h.last_dog)
	table.clear(h.last_next)
	table.clear(h.turned)
	table.clear(h.caught)
	table.clear(h.touched)
end

-- A fresh round, for a server rotating to Pica paret.
function WallHost.reset(h: WallHost)
	fresh(h)
	h.rounds = 0
end

function WallHost.join(h: WallHost, id: number)
	if table.find(h.ids, id) then
		return
	end
	table.insert(h.ids, id)
	WallRound.join(h.round)
	if #h.ids == 2 and h.rest <= 0 and h.round.elapsed == 0 then
		fresh(h)
		h.rounds = 0
	end
end

function WallHost.leave(h: WallHost, id: number)
	local i = table.find(h.ids, id)
	if i then
		table.remove(h.ids, i)
		WallRound.leave(h.round, i)
	end
	h.last_human[id] = nil
	h.last_dog[id] = nil
	h.last_next[id] = nil
	h.turned[id] = nil
end

function WallHost.running(h: WallHost): boolean
	return h.rest <= 0 and #h.ids >= 2 and not h.round.over
end

-- Player id barks: true when her human should stand (the server stops
-- him for WallRound.BARK_STOP).
function WallHost.bark(h: WallHost, id: number): boolean
	local i = table.find(h.ids, id)
	return i ~= nil and WallHost.running(h) and WallRound.bark(h.round, i)
end

local INBOUND = 2 -- a lane's second point is the wall

-- One tick, after the world's. Returns true when a scoreboard finishes so
-- a server can rotate rounds.
function WallHost.step(
	h: WallHost,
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
	local seen: { WallRound.Seen } = {}
	for i, id in h.ids do
		local k = index(id)
		local human, dog = w.humans[k], w.dogs[k]
		if human and dog then
			local hp, dp = human.position, dog.position
			local was_h, was_d = h.last_human[id] or hp, h.last_dog[id] or dp
			local before = h.last_next[id] or human.next
			seen[i] = {
				inbound = human.next == INBOUND,
				touched = before == INBOUND and human.next ~= INBOUND,
				human_speed = vector.magnitude(vector.create(hp.x - was_h.x, 0, hp.z - was_h.z))
					/ dt,
				dog_speed = vector.magnitude(vector.create(dp.x - was_d.x, 0, dp.z - was_d.z)) / dt,
			}
			h.last_human[id] = hp
			h.last_dog[id] = dp
		else
			seen[i] = { inbound = false, touched = false, human_speed = 0, dog_speed = 0 }
		end
	end
	WallRound.step(r, seen, dt)
	for _, i in r.touched do
		h.touched[h.ids[i]] = true
	end
	table.clear(r.touched)
	for _, i in r.caught do
		local id = h.ids[i]
		h.caught[id] = true
		local human = w.humans[index(id)]
		if human then
			-- Back toward the start line (the lane's first point).
			human.next = 1
			h.turned[id] = true
		end
	end
	table.clear(r.caught)
	for i, id in h.ids do
		local human = w.humans[index(id)]
		if human then
			if h.turned[id] and (r.back_for[i] <= 0 or human.next == INBOUND) then
				-- Turned back long enough (or back at the start): in again.
				human.next = INBOUND
				h.turned[id] = nil
			end
			h.last_next[id] = human.next
		end
	end
	if r.over then
		h.rest = WallHost.REST
	end
	return false
end

export type Shown = {
	phase: "waiting" | "playing" | "scores",
	left: number, -- s of round, or of scoreboard
	looking: boolean,
	phase_t: number, -- s into her count or her look
	count_len: number, -- s her count lasts
	players: { { id: number, points: number, touches: number, caught: boolean, touched: boolean } },
}

-- "<BfBffB": phase, seconds left, looking, seconds into the count or look,
-- the count's length, players; per player "<dI2BB" id, points, touches,
-- and 1 caught plus 2 touched since the last message.
function WallHost.message(h: WallHost): string
	local r = h.round
	local phase = if h.rest > 0 then 3 elseif #h.ids < 2 then 1 else 2
	local left = if h.rest > 0 then h.rest else WallRound.LENGTH - r.elapsed
	local parts = {
		string.pack(
			"<BfBffB",
			phase,
			math.max(0, left),
			if r.looking then 1 else 0,
			r.phase_t,
			r.count_len,
			#h.ids
		),
	}
	for i, id in h.ids do
		local flags = (if h.caught[id] then 1 else 0) + (if h.touched[id] then 2 else 0)
		table.insert(
			parts,
			string.pack(
				"<dI2BB",
				id,
				math.clamp(r.scores[i], 0, 65535),
				math.min(255, r.touches[i]),
				flags
			)
		)
	end
	table.clear(h.caught)
	table.clear(h.touched)
	return table.concat(parts)
end

local PHASES: { "waiting" | "playing" | "scores" } = { "waiting", "playing", "scores" }

function WallHost.read(msg: string): Shown
	local phase, left, looking, phase_t, count_len, n, pos = string.unpack("<BfBffB", msg)
	local players = {}
	for _ = 1, n do
		local id, points, touches, flags, at = string.unpack("<dI2BB", msg, pos)
		table.insert(players, {
			id = id,
			points = points,
			touches = touches,
			caught = bit32.band(flags, 1) ~= 0,
			touched = bit32.band(flags, 2) ~= 0,
		})
		pos = at
	end
	return {
		phase = PHASES[phase] or "waiting",
		left = left,
		looking = looking == 1,
		phase_t = phase_t,
		count_len = count_len,
		players = players,
	}
end

return WallHost
