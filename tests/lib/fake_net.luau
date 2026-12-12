--!strict
-- A whole scheme A session headless: one server and some clients, run at
-- 60 frames a second, with messages held back by a one-way lag plus jitter
-- and kept in order, as Roblox's reliable remotes keep them.
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local NetClient = require("../../src/sim/net_client")
local NetServer = require("../../src/sim/net_server")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")

local FakeNet = {}

local FRAME = 1 / 60

type Message = { at: number, body: string }
type Line = { queue: { Message }, last_at: number }

export type Player = {
	client: NetClient.NetClient,
	lag: number, -- one way, s
	jitter: number, -- s, at most
	up: Line,
	down: Line,
	-- This player's stick and buttons for the next tick, from its own world.
	steer: (c: NetClient.NetClient, t: number) -> InputFrame.InputFrame,
	-- The most the drawn dog moved in one frame (m), the most it was
	-- corrected at a snapshot, and the snapshots seen.
	jump: number,
	worst_correction: number,
	worst_others: number,
	most_replayed: number,
	snapshots: number,
	last_drawn: vector?,
	bytes_down: number,
	joined: boolean,
}

export type Session = {
	server: NetServer.NetServer,
	players: { Player },
	t: number,
	seed: number,
}

function FakeNet.new(layout: Layout.Layout, options: SimWorld.Options?): Session
	return { server = NetServer.new(layout, options), players = {}, t = 0, seed = 12345 }
end

function FakeNet.add(
	s: Session,
	lag: number,
	jitter: number,
	steer: (c: NetClient.NetClient, t: number) -> InputFrame.InputFrame
): Player
	local id = -(#s.players + 1)
	local p: Player = {
		client = NetClient.new(id, s.server.layout, s.server.options),
		lag = lag,
		jitter = jitter,
		up = { queue = {}, last_at = 0 },
		down = { queue = {}, last_at = 0 },
		steer = steer,
		jump = 0,
		worst_correction = 0,
		worst_others = 0,
		most_replayed = 0,
		snapshots = 0,
		last_drawn = nil,
		bytes_down = 0,
		joined = false,
	}
	table.insert(s.players, p)
	return p
end

local function random(s: Session): number
	s.seed = (s.seed * 1103515245 + 12345) % 2147483648
	return s.seed / 2147483648
end

local function send(s: Session, p: Player, line: Line, body: string)
	local at = math.max(line.last_at, s.t + p.lag + random(s) * p.jitter)
	line.last_at = at
	table.insert(line.queue, { at = at, body = body })
end

local function due(s: Session, line: Line): { string }
	local out = {}
	while line.queue[1] and line.queue[1].at <= s.t do
		table.insert(out, table.remove(line.queue, 1).body)
	end
	return out
end

-- Runs the session for seconds; players join on their first frame, and
-- a player is skipped while joined is false.
function FakeNet.run(s: Session, seconds: number, watch_from: number?)
	for _ = 1, math.round(seconds * 60) do
		s.t += FRAME
		local watching = s.t >= (watch_from or 0)
		for _, p in s.players do
			if not p.joined then
				p.joined = true
				NetServer.join(s.server, p.client.id)
			end
			for _, body in due(s, p.up) do
				NetServer.receive(s.server, p.client.id, body)
			end
		end
		for _ = 1, 2 do
			NetServer.step(s.server)
			if s.server.world.tick % NetServer.SNAPSHOT_EVERY == 0 then
				local snap = NetServer.snapshot(s.server)
				for _, p in s.players do
					send(s, p, p.down, snap)
				end
			end
		end
		for _, p in s.players do
			local c = p.client
			for _, body in due(s, p.down) do
				p.bytes_down += #body
				NetClient.receive(c, body)
				p.snapshots += 1
				if watching then
					p.worst_correction = math.max(p.worst_correction, c.correction)
					p.worst_others = math.max(p.worst_others, c.others_correction)
					p.most_replayed = math.max(p.most_replayed, c.replayed)
				end
			end
			if c.slot > 0 then
				for _ = 1, 2 do
					NetClient.step(c, p.steer(c, s.t))
				end
			end
			local out = NetClient.outbox(c)
			if out then
				send(s, p, p.up, out)
			end
			NetClient.smooth(c, FRAME)
			if c.slot > 0 then
				local drawn = NetClient.dog_at(c, c.slot)
				if p.last_drawn and watching then
					p.jump = math.max(p.jump, vector.magnitude(drawn - p.last_drawn :: vector))
				end
				p.last_drawn = drawn
			end
		end
	end
end

function FakeNet.leave(s: Session, p: Player)
	NetServer.leave(s.server, p.client.id)
	local i = table.find(s.players, p)
	if i then
		table.remove(s.players, i)
	end
end

FakeNet.SimClock = SimClock

return FakeNet
