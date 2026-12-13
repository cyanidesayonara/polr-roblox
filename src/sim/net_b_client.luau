--!strict
-- Networking scheme B, a client's half (BACKLOG item 9): this player's
-- pair is stepped here and nowhere else, so it is never corrected. Every
-- other pair is drawn from the poses its owner sent, DELAY behind the
-- newest, sliding between two of them; their bodies are guests in this
-- world, so this leash keeps clear of them. Pure Luau.
local HumanSim = require("./human_sim")
local InputFrame = require("./input_frame")
local Layout = require("./layout")
local PairPose = require("./pair_pose")
local SimWorld = require("./sim_world")

local NetBClient = {
	SEND_EVERY = 6, -- ticks: 20 poses a second
	-- Ticks behind the newest pose another pair is drawn at: three poses,
	-- since a pose may wait up to one at the server on top of the jitter
	-- of two trips.
	DELAY = 18,
	KEEP = 16, -- poses kept per other pair
	-- Ticks a pair's clock offset falls back by each tick, so a pair whose
	-- poses come later than they did is not drawn stalled for good.
	DRIFT = 0.01,
}

type Other = {
	id: number,
	seat: number,
	poses: { PairPose.PairPose }, -- oldest first
	offset: number?, -- the owner's tick minus ours, at its earliest seen
}

export type NetBClient = {
	id: number,
	layout: Layout.Layout,
	options: SimWorld.Options?,
	world: SimWorld.SimWorld?,
	seat: number,
	tick: number,
	last_sent: number,
	bark_pending: boolean,
	others: { Other },
	sent_bytes: number,
}

function NetBClient.new(id: number, layout: Layout.Layout, options: SimWorld.Options?): NetBClient
	return {
		id = id,
		layout = layout,
		options = options,
		world = nil,
		seat = 0,
		tick = 0,
		last_sent = -math.huge,
		bark_pending = false,
		others = {},
		sent_bytes = 0,
	}
end

local function other(c: NetBClient, id: number, seat: number): Other
	for _, o in c.others do
		if o.id == id then
			o.seat = seat
			return o
		end
	end
	local o = { id = id, seat = seat, poses = {}, offset = nil }
	table.insert(c.others, o)
	return o
end

-- Takes a snapshot from the server (NetBServer.snapshot).
function NetBClient.receive(c: NetBClient, msg: string)
	local n, pos = string.unpack("<B", msg)
	local present: { [number]: boolean } = {}
	for _ = 1, n do
		local id, seat, has, at = string.unpack("<dBB", msg, pos)
		pos = at
		local pose: PairPose.PairPose? = nil
		if has == 1 then
			pose, pos = PairPose.unpack(msg, pos)
		end
		present[id] = true
		if id == c.id then
			if c.world == nil or c.seat ~= seat then
				local options = table.clone(c.options or {})
				options.seat = seat
				c.world = SimWorld.new(1, c.layout, options)
				c.seat = seat
				c.last_sent = -math.huge
			end
		else
			local o = other(c, id, seat)
			local newest = o.poses[#o.poses]
			if pose and (newest == nil or pose.tick > newest.tick) then
				table.insert(o.poses, pose)
				if #o.poses > NetBClient.KEEP then
					table.remove(o.poses, 1)
				end
				local offset = pose.tick - c.tick
				if o.offset == nil or offset > (o.offset :: number) then
					o.offset = offset
				end
			end
		end
	end
	for i = #c.others, 1, -1 do
		if not present[c.others[i].id] then
			table.remove(c.others, i)
		end
	end
end

-- Where another pair is drawn now, or nil before its first pose.
function NetBClient.pose_of(c: NetBClient, o: Other): PairPose.PairPose?
	local poses = o.poses
	if #poses == 0 or o.offset == nil then
		return nil
	end
	local at = c.tick + (o.offset :: number) - NetBClient.DELAY
	if at <= poses[1].tick then
		return poses[1]
	end
	for k = #poses, 2, -1 do
		local a, b = poses[k - 1], poses[k]
		if at >= a.tick then
			if at >= b.tick then
				return b -- out of poses: hold the newest
			end
			return PairPose.lerp(a, b, (at - a.tick) / (b.tick - a.tick))
		end
	end
	return poses[#poses]
end

-- One tick of this player's input. Does nothing until seated.
function NetBClient.step(c: NetBClient, frame: InputFrame.InputFrame)
	local w = c.world
	if w == nil then
		return
	end
	table.clear(w.guests)
	for _, o in c.others do
		local p = NetBClient.pose_of(c, o)
		if p then
			SimWorld.guest_bodies(p.dog, p.human, w.guests)
		end
		if o.offset then
			o.offset -= NetBClient.DRIFT
		end
	end
	if InputFrame.held(frame, InputFrame.BARK) then
		c.bark_pending = true
	end
	SimWorld.step(w, { frame })
	c.tick += 1
end

-- Stops this client's human in place (e.g. a nearby bark in Tag).
function NetBClient.stop_human(c: NetBClient, seconds: number)
	if c.world and c.world.humans[1] then
		HumanSim.stop(c.world.humans[1], seconds)
	end
end

-- This pair's pose for the server when one is due, else nil. The pose's
-- tick is this client's own count.
function NetBClient.outbox(c: NetBClient): string?
	local w = c.world
	if w == nil or c.tick - c.last_sent < NetBClient.SEND_EVERY then
		return nil
	end
	c.last_sent = c.tick
	local pose = PairPose.of(w, 1)
	pose.tick = c.tick
	pose.barked = c.bark_pending
	c.bark_pending = false
	local msg = PairPose.pack(pose)
	c.sent_bytes += #msg
	return msg
end

return NetBClient
