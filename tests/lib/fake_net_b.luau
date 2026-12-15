--!strict
-- A whole scheme B session headless, as FakeNet runs scheme A: a relay
-- server and some clients at 60 frames a second, messages held back by a
-- one-way lag plus jitter and kept in order.
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local NetBClient = require("../../src/sim/net_b_client")
local NetBServer = require("../../src/sim/net_b_server")
local SimWorld = require("../../src/sim/sim_world")

local FakeNetB = {}

local FRAME = 1 / 60

type Line = { queue: { { at: number, body: string } }, last_at: number }

export type Player = {
	client: NetBClient.NetBClient,
	lag: number,
	jitter: number,
	up: Line,
	down: Line,
	steer: (c: NetBClient.NetBClient, t: number) -> InputFrame.InputFrame,
	-- Of the other pairs as drawn here: the most one moved in a frame, and
	-- the furthest it was drawn from where its owner had it.
	jump: number,
	behind: number,
	own_jump: number, -- the most this player's own dog moved in a frame
	own_last: vector?,
	last_drawn: { [number]: vector },
	bytes_down: number,
	joined: boolean,
}

export type Session = {
	server: NetBServer.NetBServer,
	layout: Layout.Layout,
	options: SimWorld.Options?,
	players: { Player },
	t: number,
	seed: number,
	joined: number,
}

function FakeNetB.new(layout: Layout.Layout, options: SimWorld.Options?): Session
	return {
		server = NetBServer.new(layout),
		layout = layout,
		options = options,
		players = {},
		t = 0,
		seed = 777,
		joined = 0,
	}
end

function FakeNetB.add(
	s: Session,
	lag: number,
	jitter: number,
	steer: (c: NetBClient.NetBClient, t: number) -> InputFrame.InputFrame
): Player
	s.joined += 1
	local p: Player = {
		client = NetBClient.new(-s.joined, s.layout, s.options),
		lag = lag,
		jitter = jitter,
		up = { queue = {}, last_at = 0 },
		down = { queue = {}, last_at = 0 },
		steer = steer,
		jump = 0,
		behind = 0,
		own_jump = 0,
		own_last = nil,
		last_drawn = {},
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

local function owner(s: Session, id: number): Player?
	for _, p in s.players do
		if p.client.id == id then
			return p
		end
	end
	return nil
end

function FakeNetB.run(s: Session, seconds: number, watch_from: number?)
	for _ = 1, math.round(seconds * 60) do
		s.t += FRAME
		local watching = s.t >= (watch_from or 0)
		for _, p in s.players do
			if not p.joined then
				p.joined = true
				NetBServer.join(s.server, p.client.id)
			end
			for _, body in due(s, p.up) do
				NetBServer.receive(s.server, p.client.id, body)
			end
		end
		for _ = 1, 2 do
			NetBServer.step(s.server)
			if s.server.tick % NetBServer.SEND_EVERY == 0 then
				local snap = NetBServer.snapshot(s.server)
				for _, p in s.players do
					send(s, p, p.down, snap)
				end
			end
		end
		for _, p in s.players do
			local c = p.client
			for _, body in due(s, p.down) do
				p.bytes_down += #body
				NetBClient.receive(c, body)
			end
			if c.world then
				for _ = 1, 2 do
					NetBClient.step(c, p.steer(c, s.t))
				end
				local out = NetBClient.outbox(c)
				if out then
					send(s, p, p.up, out)
				end
				local own = (c.world :: SimWorld.SimWorld).dogs[1].position
				if p.own_last and watching then
					p.own_jump = math.max(p.own_jump, vector.magnitude(own - p.own_last :: vector))
				end
				p.own_last = own
			end
			for _, o in c.others do
				local pose = NetBClient.pose_of(c, o)
				local them = owner(s, o.id)
				if pose and them and them.client.world then
					local was = p.last_drawn[o.id]
					if was and watching then
						p.jump = math.max(p.jump, vector.magnitude(pose.dog - was))
						local truth = (them.client.world :: SimWorld.SimWorld).dogs[1].position
						p.behind = math.max(p.behind, vector.magnitude(pose.dog - truth))
					end
					p.last_drawn[o.id] = pose.dog
				end
			end
		end
	end
end

function FakeNetB.leave(s: Session, p: Player)
	NetBServer.leave(s.server, p.client.id)
	local i = table.find(s.players, p)
	if i then
		table.remove(s.players, i)
	end
end

return FakeNetB
