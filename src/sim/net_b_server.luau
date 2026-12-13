--!strict
-- Networking scheme B, the server's half (BACKLOG item 9): each client owns
-- and steps its own pair; the server seats players, checks each pose it is
-- sent against the one before (no dog or human faster than MAX_SPEED, the
-- dog within a leash of her human) and passes the latest good pose of every
-- pair to everyone 20 times a second. Pairs touch only through their
-- bodies, which each client keeps its own leash clear of; contacts the
-- server must settle arrive with leash on leash (item 6b). Pure Luau.
local PairPose = require("./pair_pose")

local NetBServer = {
	MAX_PAIRS = 8,
	SEND_EVERY = 6, -- ticks: 20 a second
	-- m/s: a flung human is the fastest thing on the plaça.
	MAX_SPEED = 12,
	-- m: what any one pose may move past MAX_SPEED (a held-up message).
	SLACK = 0.5,
}

export type Seat = {
	id: number,
	seat: number,
	pose: PairPose.PairPose?,
	bytes: string?,
	at: number, -- the server's tick when the pose came
	barked: boolean, -- since the last take_barks
	rejected: number,
}

export type NetBServer = { tick: number, seats: { Seat } }

function NetBServer.new(): NetBServer
	return { tick = 0, seats = {} }
end

local function find(s: NetBServer, id: number): Seat?
	for _, seat in s.seats do
		if seat.id == id then
			return seat
		end
	end
	return nil
end

-- Seats a player at the lowest free seat; false when the plaça is full.
function NetBServer.join(s: NetBServer, id: number): boolean
	if find(s, id) then
		return true
	end
	if #s.seats >= NetBServer.MAX_PAIRS then
		return false
	end
	local taken = {}
	for _, seat in s.seats do
		taken[seat.seat] = true
	end
	local free = 1
	while taken[free] do
		free += 1
	end
	table.insert(
		s.seats,
		{ id = id, seat = free, pose = nil, bytes = nil, at = 0, barked = false, rejected = 0 }
	)
	table.sort(s.seats, function(a, b)
		return a.seat < b.seat
	end)
	return true
end

function NetBServer.leave(s: NetBServer, id: number)
	for i, seat in s.seats do
		if seat.id == id then
			table.remove(s.seats, i)
			return
		end
	end
end

-- Ticks the owner may claim passed: what passed here, give or take a
-- held-up message.
local TICK_SLACK = 24

local function believable(s: NetBServer, seat: Seat, now: PairPose.PairPose): boolean
	local was = seat.pose
	if not PairPose.plausible(now) then
		return false
	end
	if was == nil then
		return true
	end
	local ticks = math.min(now.tick - was.tick, s.tick - seat.at + TICK_SLACK)
	if ticks <= 0 then
		return false
	end
	local reach = NetBServer.MAX_SPEED * ticks / 120 + NetBServer.SLACK
	return vector.magnitude(now.dog - was.dog) <= reach
		and vector.magnitude(now.human - was.human) <= reach
end

-- A pose from player id (PairPose.pack). Kept when believable; counted
-- and dropped when not; stale or broken ones are ignored.
function NetBServer.receive(s: NetBServer, id: number, msg: string)
	local seat = find(s, id)
	if seat == nil then
		return
	end
	local pose: PairPose.PairPose
	local ok = #msg == PairPose.BYTES and pcall(function()
		pose = PairPose.unpack(msg)
	end)
	if not ok then
		seat.rejected += 1
		return
	end
	if seat.pose and pose.tick <= (seat.pose :: PairPose.PairPose).tick then
		return
	end
	if believable(s, seat, pose) then
		seat.pose = pose
		seat.bytes = msg
		seat.at = s.tick
		if pose.barked then
			seat.barked = true
		end
	else
		seat.rejected += 1
	end
end

-- Returns player ids who barked since the last call, and clears the flags.
function NetBServer.take_barks(s: NetBServer): { number }
	local out = {}
	for _, seat in s.seats do
		if seat.barked then
			seat.barked = false
			table.insert(out, seat.id)
		end
	end
	return out
end

function NetBServer.step(s: NetBServer)
	s.tick += 1
end

-- What everyone gets: "<B" seats; per seat "<dBB" (player id, seat, has a
-- pose), then the pose (PairPose.pack) when it has one.
function NetBServer.snapshot(s: NetBServer): string
	local parts = { string.pack("<B", #s.seats) }
	for _, seat in s.seats do
		table.insert(parts, string.pack("<dBB", seat.id, seat.seat, if seat.bytes then 1 else 0))
		if seat.bytes then
			table.insert(parts, seat.bytes)
		end
	end
	return table.concat(parts)
end

return NetBServer
