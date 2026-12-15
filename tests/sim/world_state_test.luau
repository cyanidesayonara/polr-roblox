--!strict
-- A world saved mid-session and loaded into another carries on exactly as
-- the first: what the network's corrections rely on.
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")

-- Two dogs lapping lampposts and the street's furniture, one planting now
-- and then: wraps, tugs, yanks and whirls along the way.
local function inputs(w: SimWorld.SimWorld, t: number): { InputFrame.InputFrame }
	local c = Street.post(w, "lamp_s1")
	local x, z = Street.lap(w.dogs[1].position, c, 1, 1)
	local a = t * 0.013
	local plant = if (t // 300) % 3 == 2 then InputFrame.PLANT else 0
	return { InputFrame.make(x, z), InputFrame.make(math.cos(a), math.sin(a), plant) }
end

T.test("a world loaded mid-session carries on exactly", function()
	for _, at in { 1, 450, 777, 1500 } do
		local a = Street.world(2)
		local b = Street.world(2)
		for t = 1, 2400 do
			if t == at then
				SimWorld.load(b, SimWorld.state(a))
			end
			local f = inputs(a, t)
			SimWorld.step(a, f)
			if t >= at then
				SimWorld.step(b, f)
			end
		end
		T.ok(
			SimWorld.state(a) == SimWorld.state(b),
			`loaded at tick {at}: the same world at the end`
		)
	end
end)

T.test("load reads exactly what state wrote", function()
	local a = Street.world(2)
	for t = 1, 3 * SimClock.HZ do
		SimWorld.step(a, inputs(a, t))
	end
	local s = SimWorld.state(a)
	local b = Street.world(2)
	T.eq(SimWorld.load(b, s), #s + 1, "every byte read")
	T.ok(SimWorld.state(b) == s, "the same bytes back")
end)

T.test("load refuses a world with other pairs", function()
	local ok = pcall(SimWorld.load, Street.world(1), SimWorld.state(Street.world(2)))
	T.ok(not ok, "refused")
end)

-- Found while weighing the networking schemes (BACKLOG item 25): the
-- leash-on-leash table went out dense, 529 bytes for every two pairs, so
-- scheme A's snapshot grew with the square of the pairs (23 KB at 8).
T.test("a world's state grows by the pair, not by pairs of pairs", function()
	local layout = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))
	local per_pair = 1050 -- bytes: dog, human, a 24-point leash, tug and whirl
	for _, n in { 2, 4, 8 } do
		local w = SimWorld.new(n, layout, { loop_route = true, alternate = true })
		local frames = table.create(n, InputFrame.IDLE)
		for _ = 1, 600 do
			SimWorld.step(w, frames)
		end
		local bytes = #SimWorld.state(w)
		T.ok(bytes <= per_pair * n, `{n} pairs: {bytes} bytes, over {per_pair * n}`)
	end
end)

return T
