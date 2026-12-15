--!strict
-- Who owns the physics (BACKLOG item 25). Scheme B's server trusts no pose
-- it is sent: honest play from the soak (every pair, every layout) is
-- never dropped, and a speed hack, a body in a wall or off the plaça and a
-- leash that is no leash are. Scheme A's server steps every body itself
-- from inputs it makes safe, so a hostile client's dog is no faster than
-- anyone's.
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local NetBServer = require("../../src/sim/net_b_server")
local NetServer = require("../../src/sim/net_server")
local PairPose = require("../../src/sim/pair_pose")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Soak = require("../lib/soak")
local T = require("../lib/t")
local Vec = require("../../src/sim/vec")

local PLACA = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))
local OPTIONS = { loop_route = true, alternate = true }

-- A server for a soak's world: the same solids it plays in.
local function server_for(w: SimWorld.SimWorld): NetBServer.NetBServer
	local lay = { ground_y = 0, solids = w.solids, loose = {}, anchors = {} } :: Layout.Layout
	return NetBServer.new(lay)
end

T.test("honest play is never dropped, on any layout", function()
	for _, run in { { "street", 2, 1 }, { "plaza", 2, 2 }, { "placa", 4, 3 }, { "placa", 4, 4 } } do
		local r = Soak.new(run[1], run[2], run[3], 30, true)
		local w = r.world
		local server = server_for(w)
		for i = 1, run[2] do
			NetBServer.join(server, i)
		end
		for _ = 1, 30 * SimClock.HZ do
			Soak.step(r)
			NetBServer.step(server)
			if w.tick % NetBServer.SEND_EVERY == 0 then
				for i = 1, run[2] do
					NetBServer.receive(server, i, PairPose.pack(PairPose.of(w, i)))
				end
			end
		end
		T.eq(
			table.concat(Soak.describe(r), "\n"),
			"",
			`{run[1]}, seed {run[3]}: the soak's promises`
		)
		for _, seat in server.seats do
			T.eq(
				seat.rejected,
				0,
				`{run[1]}, seed {run[3]}, seat {seat.seat}: honest poses dropped`
			)
		end
	end
end)

-- An honest pose of a pair on the plaça, shifted along the ground.
local function walker(): (number, vector) -> string
	local w = SimWorld.new(1, PLACA, OPTIONS)
	SimWorld.step(w, { InputFrame.IDLE })
	local base = PairPose.of(w, 1)
	return function(tick: number, shift: vector): string
		local p = table.clone(base)
		p.tick = tick
		p.dog += shift
		p.human += shift
		p.hand += shift
		p.rope = table.clone(base.rope)
		for k, q in p.rope do
			p.rope[k] = q + shift
		end
		return PairPose.pack(p)
	end
end

T.test("a speed hack is caught within two seconds, a dog at full walk never", function()
	-- Each pose moves well within the single pose's check: only the windows
	-- can tell these apart.
	local server = NetBServer.new(PLACA)
	NetBServer.join(server, 1)
	local pose = walker()
	local function go(speed: number, seconds: number): number?
		local tick = server.tick
		local start = tick
		local x = 0
		while tick - start < seconds * SimClock.HZ do
			for _ = 1, NetBServer.SEND_EVERY do
				NetBServer.step(server)
			end
			tick = server.tick
			x += speed * NetBServer.SEND_EVERY / SimClock.HZ
			NetBServer.receive(server, 1, pose(tick, vector.create(x, 0, 0)))
			if server.seats[1].rejected > 0 then
				return (tick - start) / SimClock.HZ
			end
		end
		return nil
	end
	T.eq(go(4.85, 3), nil, "a dog at full walk")
	local fresh = NetBServer.new(PLACA)
	NetBServer.join(fresh, 1)
	server = fresh
	local caught = go(4.85 * 1.5, 3)
	T.ok(caught ~= nil and caught <= 2, `a dog at 1.5 times her walk caught after {caught} s`)
end)

T.test("a body in a solid or off the plaça and a leash that is no leash are dropped", function()
	local w = SimWorld.new(1, PLACA, OPTIONS)
	SimWorld.step(w, { InputFrame.IDLE })
	local function try(edit: (p: PairPose.PairPose) -> ()): number
		local server = NetBServer.new(PLACA)
		NetBServer.join(server, 1)
		local p = PairPose.of(w, 1)
		edit(p)
		NetBServer.receive(server, 1, PairPose.pack(p))
		return server.seats[1].rejected
	end
	T.eq(try(function() end), 0, "an honest pose")
	local fountain = Layout.solid(PLACA, "fountain")
	T.ok(fountain ~= nil, "the plaça has a fountain")
	local f = (fountain :: any).center
	T.eq(
		try(function(p)
			local shift = vector.create(f.x, 0, f.z) - vector.create(p.dog.x, 0, p.dog.z)
			p.dog += shift
			p.human += shift
			p.hand += shift
			for k, q in p.rope do
				p.rope[k] = q + shift
			end
		end),
		1,
		"a pair standing in the fountain"
	)
	T.eq(
		try(function(p)
			local shift = vector.create(-30, 0, 0)
			p.dog += shift
			p.human += shift
			p.hand += shift
			for k, q in p.rope do
				p.rope[k] = q + shift
			end
		end),
		1,
		"a pair off the plaça"
	)
	T.eq(
		try(function(p)
			for k, q in p.rope do
				p.rope[k] = q + vector.create(0, 0, 1)
			end
		end),
		1,
		"a leash unclipped from both ends"
	)
	T.eq(
		try(function(p)
			p.hand = p.human + vector.create(2, 0.9, 0)
		end),
		1,
		"a hand two meters from its human"
	)
	T.eq(
		try(function(p)
			p.rope[12] += vector.create(0, 0, 3)
		end),
		1,
		"a leash with a link three meters long"
	)
end)

T.test("scheme A: a hostile client's dog is no faster than anyone's", function()
	local function run(msg: (seq: number) -> string): number
		local server = NetServer.new(PLACA, OPTIONS)
		NetServer.join(server, 1)
		local start = server.world.dogs[1].position
		local farthest = 0
		for seq = 1, 3 * SimClock.HZ do
			NetServer.receive(server, 1, msg(seq))
			NetServer.step(server)
			farthest = math.max(farthest, Vec.flat_distance(server.world.dogs[1].position, start))
		end
		return farthest
	end
	local honest = run(function(seq)
		return string.pack("<I4B", seq, 1) .. InputFrame.to_bytes(InputFrame.make(1, 0))
	end)
	-- A stick past full, every button bit (sprint among them).
	local hostile = run(function(seq)
		return string.pack("<I4Bi1i1B", seq, 1, 127, 0, 255)
	end)
	local diagonal = run(function(seq)
		return string.pack("<I4Bi1i1B", seq, 1, 127, 127, 255)
	end)
	T.ok(hostile <= honest + 0.05, `every button: {hostile} m against {honest} m`)
	T.ok(diagonal <= honest + 0.05, `a stick past full: {diagonal} m against {honest} m`)
end)

return T
