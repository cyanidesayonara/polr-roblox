--!strict
-- Networking scheme B, the server's half (BACKLOG item 9): each client owns
-- and steps its own pair; the server seats players, checks each pose it is
-- sent and passes the latest good pose of every pair to everyone 20 times
-- a second. A pose is dropped, and the pair stays where it was, when it
-- is no pair at all (PairPose.plausible), moved faster than MAX_SPEED
-- since the pose before, outran WINDOWS over the last seconds, or stands
-- inside a solid or outside the layout (BACKLOG item 25). Pairs touch only through their
-- bodies, which each client keeps its own leash clear of; contacts the
-- server must settle arrive with leash on leash (item 6b). Pure Luau.
local Collide = require("./collide")
local DogSim = require("./dog_sim")
local HumanSim = require("./human_sim")
local Layout = require("./layout")
local PairPose = require("./pair_pose")
local Solid = require("./solid")
local Vec = require("./vec")

local NetBServer = {
	MAX_PAIRS = 8,
	SEND_EVERY = 6, -- ticks: 20 a second
	-- m/s: a flung human is the fastest thing on the plaça.
	MAX_SPEED = 12,
	-- m: what any one pose may move past MAX_SPEED (a held-up message).
	SLACK = 0.5,
	-- Flat speed over the last seconds: a speed hack outruns these where a
	-- single pose's check cannot. Honest extremes from the soak without
	-- sprint (2026-12-15): over 1 s a dog 5.3 m/s and a human 5.9; over
	-- 2 s 5.0 and 3.9. A dog walks at 4.85.
	WINDOWS = {
		{ ticks = 120, dog = 6.5, human = 8.0 },
		{ ticks = 240, dog = 6.0, human = 5.5 },
	},
	-- m a body may sit inside a solid (the soak allows 0.02 at the source;
	-- a pose crosses the wire in single precision).
	BODY_TOL = 0.15,
	-- m past the layout's outermost solids a body may stand.
	OUTSIDE_TOL = 0.5,
}

type Seen = { tick: number, at: number, dog: vector, human: vector }

export type Seat = {
	id: number,
	seat: number,
	pose: PairPose.PairPose?,
	bytes: string?,
	at: number, -- the server's tick when the pose came
	barked: boolean, -- since the last take_barks
	rejected: number,
	-- Kept poses of the last few seconds, oldest first: the speed windows.
	seen: { Seen },
}

export type NetBServer = {
	tick: number,
	seats: { Seat },
	solids: { Solid.Solid },
	-- The layout's footprint on the ground: min x, min z, max x, max z.
	box: { number }?,
}

local function footprint(solids: { Solid.Solid }): { number }?
	if #solids == 0 then
		return nil
	end
	local box = { math.huge, math.huge, -math.huge, -math.huge }
	for _, s in solids do
		local r = math.sqrt(s.half.x * s.half.x + s.half.z * s.half.z)
		box[1] = math.min(box[1], s.center.x - r)
		box[2] = math.min(box[2], s.center.z - r)
		box[3] = math.max(box[3], s.center.x + r)
		box[4] = math.max(box[4], s.center.z + r)
	end
	return box
end

-- Without a layout only speeds and the pose itself are checked.
function NetBServer.new(layout: Layout.Layout?): NetBServer
	local solids = if layout then layout.solids else {}
	return { tick = 0, seats = {}, solids = solids, box = footprint(solids) }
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
	table.insert(s.seats, {
		id = id,
		seat = free,
		pose = nil,
		bytes = nil,
		at = 0,
		barked = false,
		rejected = 0,
		seen = {},
	})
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

-- Owner ticks between two poses, as far as the server believes them.
local function span(s: NetBServer, owner_ticks: number, at: number): number
	return math.min(owner_ticks, s.tick - at + TICK_SLACK)
end

local function standing(s: NetBServer, p: vector, radius: number, height: number): boolean
	local box = s.box
	if box then
		local tol = NetBServer.OUTSIDE_TOL
		if p.x < box[1] - tol or p.z < box[2] - tol or p.x > box[3] + tol or p.z > box[4] + tol then
			return false
		end
	end
	local out = Collide.push_out(s.solids, p, radius, height)
	return Vec.flat_distance(out, p) <= NetBServer.BODY_TOL
end

local function believable(s: NetBServer, seat: Seat, now: PairPose.PairPose): boolean
	if not PairPose.plausible(now) then
		return false
	end
	if not standing(s, now.dog, DogSim.RADIUS, DogSim.HEIGHT) then
		return false
	end
	if not standing(s, now.human, HumanSim.RADIUS, HumanSim.HEIGHT) then
		return false
	end
	local was = seat.pose
	if was == nil then
		return true
	end
	local ticks = span(s, now.tick - was.tick, seat.at)
	if ticks <= 0 then
		return false
	end
	local reach = NetBServer.MAX_SPEED * ticks / 120 + NetBServer.SLACK
	if
		vector.magnitude(now.dog - was.dog) > reach
		or vector.magnitude(now.human - was.human) > reach
	then
		return false
	end
	for _, win in NetBServer.WINDOWS do
		-- The newest kept pose at least a window old.
		local old: Seen? = nil
		for _, e in seat.seen do
			if now.tick - e.tick >= win.ticks then
				old = e
			end
		end
		if old then
			local secs = span(s, now.tick - old.tick, old.at) / 120
			if secs <= 0 then
				return false
			end
			if
				Vec.flat_distance(now.dog, old.dog) > win.dog * secs + NetBServer.SLACK
				or Vec.flat_distance(now.human, old.human) > win.human * secs + NetBServer.SLACK
			then
				return false
			end
		end
	end
	return true
end

local function remember(s: NetBServer, seat: Seat, p: PairPose.PairPose)
	table.insert(seat.seen, { tick = p.tick, at = s.tick, dog = p.dog, human = p.human })
	local longest = NetBServer.WINDOWS[#NetBServer.WINDOWS].ticks
	while #seat.seen > 1 and p.tick - seat.seen[2].tick >= longest do
		table.remove(seat.seen, 1)
	end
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
		remember(s, seat, pose)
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
