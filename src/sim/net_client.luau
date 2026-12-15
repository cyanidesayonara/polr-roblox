--!strict
-- Networking scheme A, a client's half (BACKLOG item 8). The client runs
-- the whole world ahead of the server: its own pair on its own inputs at
-- once, everyone else on the last input the server saw from them. Each
-- snapshot replaces the world with the server's, and the inputs the server
-- has not taken yet are played again on top. Where that lands somewhere
-- else than the guess did, the difference is drawn away over a moment
-- rather than jumped (render offsets that fade). Pure Luau; the transport
-- lives in src/client.
local InputFrame = require("./input_frame")
local Layout = require("./layout")
local SimWorld = require("./sim_world")

local NetClient = {
	-- Inputs kept for replay at most (2 s); past it the oldest go unplayed.
	MAX_PENDING = 240,
	SMOOTH_RATE = 12, -- 1/s: how fast a drawn correction fades
	-- A correction longer than this is jumped, not drawn (a reseat).
	SNAP = 3, -- m
}

type Pending = { seq: number, frame: InputFrame.InputFrame }

-- Where each piece was drawn, by player id, to fade corrections from.
type Pose = { dog: vector, human: vector, rope: { vector } }
type Seen = { dog: vector, human: vector, rope: { vector }, err: Pose? }

export type NetClient = {
	id: number,
	layout: Layout.Layout,
	options: SimWorld.Options?,
	world: SimWorld.SimWorld?,
	ids: { number },
	seats: { number }, -- each pair's seat, which says its route
	slot: number, -- this player's pair; 0 until seated
	seq: number, -- the last input made
	sent: number, -- the last input sent
	pending: { Pending },
	others: { InputFrame.InputFrame }, -- each pair's last input at the server
	barks: { boolean }, -- pairs that barked since the last snapshot
	-- Render offsets per pair, fading to zero.
	dog_err: { vector },
	human_err: { vector },
	rope_err: { { vector } },
	-- How far this player's dog moved at the last snapshot (m), and the most
	-- any other dog did; how many inputs were played again.
	correction: number,
	others_correction: number,
	replayed: number,
}

function NetClient.new(id: number, layout: Layout.Layout, options: SimWorld.Options?): NetClient
	return {
		id = id,
		layout = layout,
		options = options,
		world = nil,
		ids = {},
		seats = {},
		slot = 0,
		seq = 0,
		sent = 0,
		pending = {},
		others = {},
		barks = {},
		dog_err = {},
		human_err = {},
		rope_err = {},
		correction = 0,
		others_correction = 0,
		replayed = 0,
	}
end

local function frames_with(c: NetClient, own: InputFrame.InputFrame): { InputFrame.InputFrame }
	local frames = table.clone(c.others)
	frames[c.slot] = own
	return frames
end

-- One tick of this player's input, played at once. Does nothing until the
-- server has seated the player.
function NetClient.step(c: NetClient, frame: InputFrame.InputFrame)
	local w = c.world
	if w == nil or c.slot == 0 then
		return
	end
	c.seq += 1
	table.insert(c.pending, { seq = c.seq, frame = frame })
	if #c.pending > NetClient.MAX_PENDING then
		table.remove(c.pending, 1)
	end
	SimWorld.step(w, frames_with(c, frame))
end

-- The inputs made since the last call, as one message for the server, or
-- nil when there are none.
function NetClient.outbox(c: NetClient): string?
	if c.sent >= c.seq then
		return nil
	end
	local first = math.max(c.sent + 1, c.seq - 254)
	local parts = { string.pack("<I4B", first, c.seq - first + 1) }
	for _, p in c.pending do
		if p.seq >= first then
			table.insert(parts, InputFrame.to_bytes(p.frame))
		end
	end
	c.sent = c.seq
	return table.concat(parts)
end

-- Each pair's dog, human and leash where the sim has them, plus its render
-- offsets, by player id.
local function pose(c: NetClient, w: SimWorld.SimWorld, ids: { number }): { [number]: Seen }
	local out: { [number]: Seen } = {}
	for i, id in ids do
		local err: Pose? = nil
		if c.dog_err[i] then
			err = { dog = c.dog_err[i], human = c.human_err[i], rope = c.rope_err[i] }
		end
		out[id] = {
			dog = w.dogs[i].position,
			human = w.humans[i].position,
			rope = table.clone(w.ropes[i].points),
			err = err,
		}
	end
	return out
end

-- Takes a snapshot from the server (NetServer.snapshot).
function NetClient.receive(c: NetClient, msg: string)
	local n, pos = string.unpack("<B", msg)
	local ids, acks, lasts, barks, seats = {}, {}, {}, {}, {}
	local reseated = c.world == nil or #c.seats ~= n
	for i = 1, n do
		local id, ack, at = string.unpack("<dI4", msg, pos)
		ids[i] = id
		acks[i] = ack
		lasts[i] = InputFrame.from_bytes(msg, at)
		barks[i] = string.byte(msg, at + InputFrame.BYTES) == 1
		seats[i] = string.byte(msg, at + InputFrame.BYTES + 1)
		reseated = reseated or seats[i] ~= c.seats[i]
		pos = at + InputFrame.BYTES + 2
	end
	local before = if c.world then pose(c, c.world, c.ids) else {}
	if reseated then
		local options: SimWorld.Options = table.clone(c.options or {})
		options.seats = seats
		c.world = SimWorld.new(n, c.layout, options)
		c.seats = seats
	end
	local w = c.world :: SimWorld.SimWorld
	SimWorld.load(w, msg, pos, true)
	c.ids = ids
	c.others = lasts
	c.barks = barks
	c.slot = table.find(ids, c.id) or 0
	c.replayed = 0
	if c.slot > 0 then
		local ack = acks[c.slot]
		while c.pending[1] and c.pending[1].seq <= ack do
			table.remove(c.pending, 1)
		end
		for _, p in c.pending do
			SimWorld.step(w, frames_with(c, p.frame))
		end
		c.replayed = #c.pending
	else
		table.clear(c.pending)
	end
	-- Draw from where things were drawn: the jump becomes an offset to fade.
	c.correction = 0
	c.others_correction = 0
	for i, id in ids do
		local was = before[id]
		local dog, human, rope = w.dogs[i].position, w.humans[i].position, w.ropes[i].points
		local moved = if was then vector.magnitude(was.dog - dog) else math.huge
		if was and moved < NetClient.SNAP then
			if i == c.slot then
				c.correction = moved
			else
				c.others_correction = math.max(c.others_correction, moved)
			end
			local e = was.err
			c.dog_err[i] = was.dog - dog + (if e then e.dog else vector.zero)
			c.human_err[i] = was.human - human + (if e then e.human else vector.zero)
			local offsets = table.create(#rope)
			for k, p in rope do
				offsets[k] = was.rope[k] - p + (if e then e.rope[k] else vector.zero)
			end
			c.rope_err[i] = offsets
		else
			c.dog_err[i] = vector.zero
			c.human_err[i] = vector.zero
			c.rope_err[i] = table.create(#rope, vector.zero)
		end
	end
	for i = n + 1, #c.dog_err do
		c.dog_err[i] = nil
		c.human_err[i] = nil
		c.rope_err[i] = nil
	end
end

-- Fades the render offsets by dt seconds.
function NetClient.smooth(c: NetClient, dt: number)
	local keep = math.exp(-NetClient.SMOOTH_RATE * dt)
	for i in c.dog_err do
		c.dog_err[i] *= keep
		c.human_err[i] *= keep
		for k, e in c.rope_err[i] do
			c.rope_err[i][k] = e * keep
		end
	end
end

-- Where to draw pair i's dog, human and leash points.
function NetClient.dog_at(c: NetClient, i: number): vector
	local w = c.world :: SimWorld.SimWorld
	return w.dogs[i].position + (c.dog_err[i] or vector.zero)
end

function NetClient.human_at(c: NetClient, i: number): vector
	local w = c.world :: SimWorld.SimWorld
	return w.humans[i].position + (c.human_err[i] or vector.zero)
end

function NetClient.rope_at(c: NetClient, i: number, out: { vector }): { vector }
	local w = c.world :: SimWorld.SimWorld
	local err = c.rope_err[i]
	for k, p in w.ropes[i].points do
		out[k] = p + (if err then err[k] else vector.zero)
	end
	return out
end

return NetClient
