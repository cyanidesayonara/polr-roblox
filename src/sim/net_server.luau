--!strict
-- Networking scheme A, the server's half (BACKLOG item 8): the one true
-- world. Each player's inputs arrive numbered; every tick takes the next
-- one from each queue (or repeats the last when a queue runs dry), and
-- every SNAPSHOT_EVERY ticks the whole world goes out with, per player,
-- the last input number taken and the input itself, so each client can
-- replay its own inputs on top and guess everyone else's. Pure Luau; the
-- transport lives in src/server.
local HumanSim = require("./human_sim")
local InputFrame = require("./input_frame")
local Layout = require("./layout")
local SimClock = require("./sim_clock")
local SimWorld = require("./sim_world")

local NetServer = {
	MAX_PAIRS = 8,
	-- Inputs a player may have waiting (100 ms) before the oldest are dropped.
	MAX_QUEUE = 12,
	SNAPSHOT_EVERY = 6, -- ticks: 20 a second
	FULL_RATE_PAIRS = 4, -- past these, snapshots go out less often
	-- Buttons a player may send; sprint is not in the two-button game.
	BUTTONS = bit32.bor(InputFrame.PLANT, InputFrame.BARK),
}

export type Slot = {
	id: number,
	seat: number, -- where on the loop its pair was seated; kept while it stays
	queue: { InputFrame.InputFrame },
	received: number, -- the last input number queued
	ack: number, -- the last input number taken (or dropped)
	last: InputFrame.InputFrame,
	barked: boolean, -- since the last snapshot
	bark_event: boolean, -- since the last take_barks
	starved: number, -- ticks with nothing queued
	dropped: number,
	-- Ticks in a row the player's own inputs have been idle (no stick, no
	-- button) or missing: how long they have been away from the game.
	idle: number,
	-- An input the server steps the pair with instead of the player's
	-- (the away autopilot, PartyHost); nil steps the player's own. Their
	-- inputs are still taken and acknowledged, so nothing is lost.
	override: InputFrame.InputFrame?,
}

export type NetServer = {
	world: SimWorld.SimWorld,
	slots: { Slot },
	layout: Layout.Layout,
	options: SimWorld.Options?,
	joined: boolean, -- since the last snapshot
}

function NetServer.new(layout: Layout.Layout, options: SimWorld.Options?): NetServer
	return {
		world = SimWorld.new(0, layout, options),
		slots = {},
		layout = layout,
		options = options,
		joined = false,
	}
end

local function find(s: NetServer, id: number): number
	for i, slot in s.slots do
		if slot.id == id then
			return i
		end
	end
	return 0
end

-- A new world for the new roster that keeps every staying pair as it is;
-- keep lists the old pair for each new one (0: seat a fresh pair).
local function reseat(s: NetServer, keep: { number })
	local old = s.world
	local options: SimWorld.Options = table.clone(s.options or {})
	local seats = {}
	for i, slot in s.slots do
		seats[i] = slot.seat
	end
	options.seats = seats
	local w = SimWorld.new(#s.slots, s.layout, options)
	for i, from in keep do
		if from > 0 then
			w.dogs[i] = old.dogs[from]
			w.humans[i] = old.humans[from]
			w.ropes[i] = old.ropes[from]
			w.tugs[i] = old.tugs[from]
			w.whirls[i] = old.whirls[from]
		end
	end
	w.tick = old.tick
	s.world = w
end

-- Seats a player; false when the plaça is full. Everyone else plays on.
function NetServer.join(s: NetServer, id: number): boolean
	if find(s, id) > 0 then
		return true
	end
	if #s.slots >= NetServer.MAX_PAIRS then
		return false
	end
	local keep = {}
	local taken = {}
	for i, slot in s.slots do
		keep[i] = i
		taken[slot.seat] = true
	end
	local seat = 1
	while taken[seat] do
		seat += 1
	end
	table.insert(s.slots, {
		id = id,
		seat = seat,
		queue = {},
		received = 0,
		ack = 0,
		last = InputFrame.IDLE,
		barked = false,
		bark_event = false,
		starved = 0,
		dropped = 0,
		idle = 0,
		override = nil,
	})
	keep[#s.slots] = 0
	reseat(s, keep)
	s.joined = true
	return true
end

function NetServer.leave(s: NetServer, id: number)
	local gone = find(s, id)
	if gone == 0 then
		return
	end
	table.remove(s.slots, gone)
	local keep = {}
	for i = 1, #s.slots do
		keep[i] = if i < gone then i else i + 1
	end
	reseat(s, keep)
end

-- What a player can send, made safe: no faster than a full stick, only
-- the game's buttons.
local function sanitize(f: InputFrame.InputFrame): InputFrame.InputFrame
	local buttons = bit32.band(f.buttons, NetServer.BUTTONS)
	if InputFrame.length(f) > 1.01 or buttons ~= f.buttons then
		return InputFrame.make(f.x, f.z, buttons)
	end
	return f
end

-- An input message from player id: "<I4B" (first number, count), then
-- count inputs of InputFrame.BYTES. Malformed or repeated inputs are
-- ignored; a gap waits for the inputs that fill it.
function NetServer.receive(s: NetServer, id: number, msg: string)
	local slot = s.slots[find(s, id)]
	if slot == nil then
		return
	end
	pcall(function()
		local first, count, pos = string.unpack("<I4B", msg)
		for k = 0, count - 1 do
			if first + k == slot.received + 1 then
				table.insert(
					slot.queue,
					sanitize(InputFrame.from_bytes(msg, pos + k * InputFrame.BYTES))
				)
				slot.received += 1
			end
		end
	end)
	while #slot.queue > NetServer.MAX_QUEUE do
		table.remove(slot.queue, 1)
		slot.ack += 1
		slot.dropped += 1
	end
end

-- One input from the server itself for player id (a bot pair), made as
-- safe as a player's.
function NetServer.feed(s: NetServer, id: number, f: InputFrame.InputFrame)
	local slot = s.slots[find(s, id)]
	if slot == nil then
		return
	end
	table.insert(slot.queue, sanitize(f))
	slot.received += 1
end

function NetServer.step(s: NetServer)
	local frames = table.create(#s.slots)
	for i, slot in s.slots do
		local f = table.remove(slot.queue, 1)
		if f then
			slot.ack += 1
			slot.last = f
			slot.idle = if f.buttons == 0 and InputFrame.length(f) == 0 then slot.idle + 1 else 0
		else
			slot.starved += 1
			slot.idle += 1
		end
		local use = slot.override or f
		if use and InputFrame.held(use, InputFrame.BARK) then
			slot.barked = true
			slot.bark_event = true
		end
		frames[i] = slot.override or slot.last
	end
	SimWorld.step(s.world, frames)
end

-- Seconds player id's own inputs have been idle or missing; 0 if unseated.
function NetServer.idle_seconds(s: NetServer, id: number): number
	local slot = s.slots[find(s, id)]
	return if slot then slot.idle / SimClock.HZ else 0
end

-- Steps player id's pair with f instead of their own inputs; nil hands
-- it back.
function NetServer.steer(s: NetServer, id: number, f: InputFrame.InputFrame?)
	local slot = s.slots[find(s, id)]
	if slot then
		slot.override = if f then sanitize(f) else nil
	end
end

-- Returns player ids who barked since the last call, and clears the flags.
function NetServer.take_barks(s: NetServer): { number }
	local out = {}
	for _, slot in s.slots do
		if slot.bark_event then
			slot.bark_event = false
			table.insert(out, slot.id)
		end
	end
	return out
end

-- Stops player id's human in place (e.g. a nearby bark in Tag).
function NetServer.stop_human(s: NetServer, id: number, seconds: number)
	local i = find(s, id)
	if i > 0 and s.world.humans[i] then
		HumanSim.stop(s.world.humans[i], seconds)
	end
end

-- Ticks between snapshots with this many pairs. A snapshot grows with
-- every pair, so past FULL_RATE_PAIRS they thin out to keep what a phone
-- downloads level (about 48 KB/s; BACKLOG item 56).
function NetServer.snapshot_every(n: number): number
	return math.ceil(NetServer.SNAPSHOT_EVERY * math.max(1, n / NetServer.FULL_RATE_PAIRS))
end

-- Whether a snapshot goes out this tick: in its turn, or at once for
-- someone who just joined.
function NetServer.snapshot_due(s: NetServer): boolean
	return s.joined or s.world.tick % NetServer.snapshot_every(#s.slots) == 0
end

-- The snapshot every client gets: "<B" pairs; per pair "<dI4" (player id,
-- last input taken), that input, "<BB" barked and seat; then
-- SimWorld.state.
function NetServer.snapshot(s: NetServer): string
	s.joined = false
	local parts = { string.pack("<B", #s.slots) }
	for _, slot in s.slots do
		table.insert(parts, string.pack("<dI4", slot.id, slot.ack))
		table.insert(parts, InputFrame.to_bytes(slot.last))
		table.insert(parts, string.pack("<BB", if slot.barked then 1 else 0, slot.seat))
		slot.barked = false
	end
	table.insert(parts, SimWorld.state(s.world, true))
	return table.concat(parts)
end

return NetServer
