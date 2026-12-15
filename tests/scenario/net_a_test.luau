--!strict
-- Networking scheme A over a fake network: the server's world is the true
-- one, each client predicts its own pair and replays what the server has
-- not taken yet. A lone player's guesses come true exactly; with jitter
-- and with two players the corrections stay small and are drawn away,
-- not jumped; players come and go without disturbing the others. Snapshots
-- round the leash a little, so "exactly" means to within a millimeter.
local FakeNet = require("../lib/fake_net")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local NetClient = require("../../src/sim/net_client")
local NetServer = require("../../src/sim/net_server")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")

local LAYOUT = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))
local OPTIONS = { loop_route = true }
-- A dog at full speed covers 4.85 / 60 m a frame; drawn corrections may
-- add a little to that, never a jump.
local SMOOTH_JUMP = 0.12
-- Snapshots round the leash (SimWorld.state's wire), so a guess that comes
-- true comes true to within this: far below anything drawn.
local ROUNDED = 0.001 -- m

-- Restless play: circles round her human at a period of her own, planting
-- now and then, barking now and then.
local function restless(
	period: number
): (c: NetClient.NetClient, t: number) -> InputFrame.InputFrame
	return function(c, t)
		local w = c.world :: SimWorld.SimWorld
		local i = c.slot
		local a = t * math.pi * 2 / period
		local want = w.humans[i].position + vector.create(math.cos(a) * 2.5, 0, math.sin(a) * 2.5)
		local x, z = Street.toward(w.dogs[i].position, want)
		local buttons = (if (t // 2) % 4 == 3 then InputFrame.PLANT else 0)
			+ (if (t * 60) // 1 % 97 == 0 then InputFrame.BARK else 0)
		return InputFrame.make(x, z, buttons)
	end
end

T.test("a lone player's guesses come true to within a millimeter", function()
	local s = FakeNet.new(LAYOUT, OPTIONS)
	local p = FakeNet.add(s, 0.1, 0, restless(5))
	FakeNet.run(s, 20, 2)
	T.ok(p.snapshots > 350, `{p.snapshots} snapshots`)
	T.ok(p.worst_correction < ROUNDED, `corrected by {p.worst_correction} m after the first 2 s`)
	T.ok(p.most_replayed >= 24, `replays {p.most_replayed} ticks (200 ms round trip)`)
	T.ok(p.jump < SMOOTH_JUMP, `the drawn dog never jumps ({p.jump} m in a frame)`)
end)

T.test("with jitter the corrections stay small and are drawn away", function()
	local s = FakeNet.new(LAYOUT, OPTIONS)
	local p = FakeNet.add(s, 0.1, 0.05, restless(5))
	FakeNet.run(s, 20, 2)
	T.ok(p.worst_correction < 0.25, `worst correction {p.worst_correction} m`)
	T.ok(p.jump < SMOOTH_JUMP, `the drawn dog never jumps ({p.jump} m in a frame)`)
	local slot = s.server.slots[1]
	T.ok(slot.dropped == 0, `dropped {slot.dropped} inputs`)
end)

T.test("two players, 100 and 200 ms away, each play smoothly", function()
	local s = FakeNet.new(LAYOUT, OPTIONS)
	local near = FakeNet.add(s, 0.05, 0.02, restless(4))
	local far = FakeNet.add(s, 0.1, 0.04, restless(6))
	FakeNet.run(s, 20, 2)
	for name, p in { near = near, far = far } do
		T.ok(
			p.worst_correction < 0.25,
			`{name}: worst correction of her own dog {p.worst_correction} m`
		)
		T.ok(p.jump < SMOOTH_JUMP, `{name}: the drawn dog never jumps ({p.jump} m in a frame)`)
	end
	print(
		`    near: own {near.worst_correction} m, other dog {near.worst_others} m; far: own {far.worst_correction} m, other dog {far.worst_others} m`
	)
	print(
		`    snapshots: {math.round(far.bytes_down / 20 / 1024 * 10) / 10} KB/s down for two pairs`
	)
end)

T.test("once nobody touches the stick the clients see the server's world", function()
	local s = FakeNet.new(LAYOUT, OPTIONS)
	local a = FakeNet.add(s, 0.05, 0.02, restless(4))
	local b = FakeNet.add(s, 0.1, 0.04, restless(6))
	FakeNet.run(s, 8)
	-- Steady inputs are the only ones a client can guess for another.
	a.steer = function()
		return InputFrame.IDLE
	end
	b.steer = a.steer
	FakeNet.run(s, 3)
	for _, p in { a, b } do
		p.worst_correction = 0
		p.worst_others = 0
	end
	FakeNet.run(s, 4, 0)
	for name, p in { a = a, b = b } do
		T.ok(p.worst_correction < ROUNDED, `{name}: own dog corrected by {p.worst_correction} m`)
		T.ok(p.worst_others < ROUNDED, `{name}: other dog corrected by {p.worst_others} m`)
	end
end)

T.test("players come and go without disturbing the others", function()
	local s = FakeNet.new(LAYOUT, OPTIONS)
	local stays = FakeNet.add(s, 0.05, 0, restless(5))
	FakeNet.run(s, 4)
	local joins = FakeNet.add(s, 0.05, 0, restless(3))
	FakeNet.run(s, 4)
	T.eq(#s.server.world.dogs, 2, "two pairs")
	T.ok(joins.client.slot == 2, "the newcomer has pair 2")
	FakeNet.leave(s, joins)
	stays.jump = 0
	FakeNet.run(s, 4, 0)
	T.eq(#s.server.world.dogs, 1, "one pair again")
	T.eq(#stays.client.world.dogs, 1, "and on the client")
	T.ok(stays.jump < SMOOTH_JUMP, `the staying dog never jumps ({stays.jump} m in a frame)`)
end)

T.test("the server keeps inputs in order and within bounds", function()
	local server = NetServer.new(LAYOUT, OPTIONS)
	NetServer.join(server, 7)
	local fast = string.pack("<i1i1B", 127, 127, 255)
	NetServer.receive(server, 7, string.pack("<I4B", 2, 1) .. fast) -- a gap: waits
	T.eq(#server.slots[1].queue, 0, "a gap waits")
	NetServer.receive(server, 7, string.pack("<I4B", 1, 2) .. fast .. fast)
	T.eq(#server.slots[1].queue, 2, "filled in order")
	local f = server.slots[1].queue[1]
	T.ok(InputFrame.length(f) <= 1.01, "no faster than a full stick")
	T.eq(f.buttons, NetServer.BUTTONS, "only the game's buttons")
	NetServer.receive(server, 7, "junk")
	NetServer.receive(server, 8, string.pack("<I4B", 1, 1) .. fast)
	T.eq(#server.slots, 1, "strangers and junk change nothing")
end)

-- Found by the bot pairs (BACKLOG item 23): a bot leaving to make room
-- moved the pairs after it up one, and clients rebuilt each pair's route
-- from its new place while the server kept the old one, so a player's
-- own human walked one way on her screen and another on the server.
T.test("a pair moved up by a leave keeps its route on every client", function()
	local server = NetServer.new(LAYOUT, { loop_route = true, alternate = true })
	for _, id in { 11, 22, 33 } do
		NetServer.join(server, id)
	end
	for _ = 1, 120 do
		NetServer.step(server)
	end
	NetServer.leave(server, 11)
	NetServer.join(server, 44)
	local c = NetClient.new(33, LAYOUT, { loop_route = true, alternate = true })
	NetClient.receive(c, NetServer.snapshot(server))
	local w = c.world :: SimWorld.SimWorld
	for i, slot in server.slots do
		local mine, theirs = w.humans[i].route, server.world.humans[i].route
		T.eq(#mine, #theirs, `player {slot.id}'s route length`)
		for k, p in theirs do
			T.ok(vector.magnitude(mine[k] - p) < 1e-4, `player {slot.id}'s route corner {k}`)
		end
	end
end)

return T
