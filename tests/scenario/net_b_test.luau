--!strict
-- Networking scheme B over a fake network: each client steps its own pair
-- and nobody else's, the server only seats players, checks poses and
-- passes them on. Other pairs are drawn smoothly a little in the past; the
-- server drops poses no real pair could have; a leash keeps clear of other
-- pairs' bodies.
local FakeNetB = require("../lib/fake_net_b")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local NetBClient = require("../../src/sim/net_b_client")
local NetBServer = require("../../src/sim/net_b_server")
local PairPose = require("../../src/sim/pair_pose")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local Vec = require("../../src/sim/vec")
local T = require("../lib/t")

local LAYOUT = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))
local OPTIONS = { loop_route = true }

local function restless(
	period: number
): (c: NetBClient.NetBClient, t: number) -> InputFrame.InputFrame
	return function(c, t)
		local w = c.world :: SimWorld.SimWorld
		local a = t * math.pi * 2 / period
		local want = w.humans[1].position + vector.create(math.cos(a) * 2.5, 0, math.sin(a) * 2.5)
		local x, z = Street.toward(w.dogs[1].position, want)
		return InputFrame.make(x, z, if (t // 2) % 4 == 3 then InputFrame.PLANT else 0)
	end
end

T.test("a pose crosses the wire exactly", function()
	local w = SimWorld.new(1, LAYOUT, OPTIONS)
	for _ = 1, 300 do
		SimWorld.step(w, { InputFrame.make(1, 0) })
	end
	local p = PairPose.of(w, 1)
	local msg = PairPose.pack(p)
	T.eq(#msg, PairPose.BYTES, "the size it says")
	local q, after = PairPose.unpack(msg)
	T.eq(after, #msg + 1, "every byte read")
	T.ok(PairPose.pack(q) == msg, "the same pose back")
	T.ok(PairPose.plausible(q), "a real pair is plausible")
end)

T.test("each player sits at a seat of her own, and keeps it", function()
	local s = FakeNetB.new(LAYOUT, OPTIONS)
	local a = FakeNetB.add(s, 0.05, 0, restless(4))
	local b = FakeNetB.add(s, 0.05, 0, restless(5))
	FakeNetB.run(s, 2)
	T.eq(a.client.seat, 1, "first player, seat 1")
	T.eq(b.client.seat, 2, "second player, seat 2")
	local route = Layout.route(LAYOUT, "route")
	T.ok(
		vector.magnitude((b.client.world :: SimWorld.SimWorld).humans[1].position - route[2]) < 4,
		"her human started at corner 2"
	)
	FakeNetB.leave(s, a)
	local c = FakeNetB.add(s, 0.05, 0, restless(6))
	FakeNetB.run(s, 2)
	T.eq(b.client.seat, 2, "seat 2 kept")
	T.eq(c.client.seat, 1, "the newcomer takes the free seat")
	T.eq(#b.client.others, 1, "one other pair")
end)

T.test("two players, 100 and 200 ms away, see each other smoothly", function()
	local s = FakeNetB.new(LAYOUT, OPTIONS)
	local near = FakeNetB.add(s, 0.05, 0.02, restless(4))
	local far = FakeNetB.add(s, 0.1, 0.04, restless(6))
	FakeNetB.run(s, 20, 2)
	for name, p in { near = near, far = far } do
		local fastest = math.max(near.own_jump, far.own_jump)
		T.ok(
			p.jump < fastest + 0.02,
			`{name}: the other dog moves no faster than she really does ({p.jump} m in a frame; at most {fastest})`
		)
		T.ok(p.behind < 2.5, `{name}: the other dog drawn at most {p.behind} m from where she is`)
	end
	for _, seat in s.server.seats do
		T.eq(seat.rejected, 0, `seat {seat.seat}: no honest pose dropped`)
	end
	print(`    other dog drawn behind: near {near.behind} m, far {far.behind} m`)
	print(
		`    up {math.round(far.client.sent_bytes / 20 / 1024 * 10) / 10} KB/s a player, down {math.round(
			far.bytes_down / 20 / 1024 * 10
		) / 10} KB/s for two pairs`
	)
end)

T.test("the server drops poses no real pair could have", function()
	local server = NetBServer.new()
	NetBServer.join(server, 1)
	local w = SimWorld.new(1, LAYOUT, OPTIONS)
	local function pose(tick: number, shift: vector): string
		local p = PairPose.of(w, 1)
		p.tick = tick
		p.dog += shift
		p.human += shift
		for k, q in p.rope do
			p.rope[k] = q + shift
		end
		return PairPose.pack(p)
	end
	NetBServer.receive(server, 1, pose(10, vector.zero))
	T.ok(server.seats[1].pose ~= nil, "an honest first pose is kept")
	for _ = 1, 6 do
		NetBServer.step(server)
	end
	NetBServer.receive(server, 1, pose(16, vector.create(0.3, 0, 0)))
	T.eq(server.seats[1].rejected, 0, "a walk is fine")
	NetBServer.receive(server, 1, pose(22, vector.create(10, 0, 0)))
	T.eq(server.seats[1].rejected, 1, "a teleport is dropped")
	NetBServer.receive(server, 1, pose(100000, vector.create(10, 0, 0)))
	T.eq(server.seats[1].rejected, 2, "claiming time passed does not help")
	local p = PairPose.of(w, 1)
	p.tick = 30
	p.dog += vector.create(20, 0, 0)
	NetBServer.receive(server, 1, PairPose.pack(p))
	T.eq(server.seats[1].rejected, 3, "a dog off her leash is dropped")
	NetBServer.receive(server, 1, "junk")
	T.eq(server.seats[1].rejected, 4, "junk is dropped")
	NetBServer.receive(server, 2, pose(40, vector.zero))
	T.eq(#server.seats, 1, "strangers change nothing")
end)

T.test("a leash keeps clear of another pair's bodies", function()
	-- The dog runs east round her human; a guest human stands in the leash's
	-- way. With the guest the leash clears his body.
	local function run(guest: boolean): number
		local w = SimWorld.new(1, LAYOUT, OPTIONS)
		local h = w.humans[1].position
		local stand = h + vector.create(1.2, 0, 0.3)
		local closest = math.huge
		for _ = 1, 240 do
			table.clear(w.guests)
			if guest then
				SimWorld.guest_bodies(stand + vector.create(0, 0, 5), stand, w.guests)
			end
			SimWorld.step(
				w,
				{ InputFrame.make(Street.toward(w.dogs[1].position, h + vector.create(3, 0, 1))) }
			)
			for _, q in w.ropes[1].points do
				closest = math.min(closest, Vec.flat_distance(q, stand))
			end
		end
		return closest
	end
	local without, with = run(false), run(true)
	T.ok(with > without, `clear of him with guests ({with} m) than without ({without} m)`)
end)

return T
