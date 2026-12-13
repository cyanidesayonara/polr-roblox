--!strict
-- The grey-box plaça: it builds, its human walks the loop for good, a dog
-- at heel for a whole lap costs nothing, and a wrap and a pull at a corner
-- lamp whirls once and comes clear, keeping the leash's promises.
local Collide = require("../../src/sim/collide")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local LeashProbe = require("../lib/leash_probe")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")
local WhirlSim = require("../../src/sim/whirl_sim")

local LAYOUT = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))
local HEEL = vector.create(-1.2, 0, 0.8)

local function world(): SimWorld.SimWorld
	return SimWorld.new(1, LAYOUT, { loop_route = true })
end

-- Runs seconds of play from steer, sampling a probe; returns it.
local function play(w: SimWorld.SimWorld, seconds: number, steer: () -> InputFrame.InputFrame)
	local probe = LeashProbe.new(1)
	LeashProbe.start(probe, w)
	for _ = 1, seconds * SimClock.HZ do
		local f = steer()
		SimWorld.step(w, { f })
		LeashProbe.sample(probe, w, f)
	end
	return probe
end

T.test("the plaça builds with the pair on its paving", function()
	for _, id in { "fountain", "lamp_nw", "bench_s", "bench_w", "bollard_2", "wall/3" } do
		T.ok(Layout.solid(LAYOUT, id) ~= nil, `solid {id}`)
	end
	local w = world()
	T.near(Collide.floor_y(w.solids, w.humans[1].position, -1), 0, 1e-6, "paving under the human")
	T.eq(#w.humans[1].route, 4, "a four-corner loop")
end)

T.test("the human walks the loop for good", function()
	local w = world()
	local h = w.humans[1]
	local start = h.position
	local corners = 0
	local last = h.next
	-- Two laps: 36 m a lap at 1.35 m/s is about 27 s.
	play(w, 60, function()
		if h.next ~= last then
			corners += 1
			last = h.next
		end
		return InputFrame.make(Street.toward(w.dogs[1].position, h.position + HEEL))
	end)
	T.ok(not h.arrived, "never arrives")
	T.ok(corners >= 8, `turned {corners} corners in 60 s`)
	T.ok(vector.magnitude(h.position - start) < 20, "still on the loop")
end)

T.test("a dog at heel for a lap costs nothing", function()
	local w = world()
	local h = w.humans[1]
	local p = play(w, 30, function()
		return InputFrame.make(Street.toward(w.dogs[1].position, h.position + HEEL))
	end)
	T.eq(#LeashProbe.broken(p, "heel"), 0, table.concat(LeashProbe.broken(p, "heel"), "; "))
	T.ok(p.dog_held < 0.05, `held back {p.dog_held} m`)
	T.eq(p.whirls, 0, "no whirl")
end)

-- The human turns the north-east corner by lamp_ne: the dog heels until
-- they are near it, runs a lap and a half round it, pulls out from it
-- until her human is flung, and heels again.
T.test("a wrap and a pull at a corner lamp whirls once and comes clear", function()
	local w = world()
	local dog = w.dogs[1]
	local h = w.humans[1]
	local c = Street.post(w, "lamp_ne")
	local sweep: Street.Sweep? = nil
	local laps = 0
	local pulled = false
	local p = play(w, 16, function()
		local near = vector.magnitude(vector.create(h.position.x - c.x, 0, h.position.z - c.z))
		if sweep == nil then
			if near > 4.5 then
				return InputFrame.make(Street.toward(dog.position, h.position + HEEL))
			end
			sweep = Street.sweep(dog.position, c)
		end
		pulled = pulled or w.whirls[1].state ~= WhirlSim.State.IDLE
		if laps < 1.5 and not pulled then
			local x, z = Street.lap(dog.position, c, 1, 1)
			laps = Street.laps(sweep :: Street.Sweep, dog.position)
			return InputFrame.make(x, z)
		end
		-- Pull out from the lamp until the fling, then heel again.
		if
			w.whirls[1].state == WhirlSim.State.IDLE
			or w.whirls[1].state == WhirlSim.State.WHIRLING
		then
			if not (pulled and w.whirls[1].state == WhirlSim.State.IDLE) then
				local out = vector.create(dog.position.x - c.x, 0, dog.position.z - c.z)
				return InputFrame.make(out.x, out.z)
			end
		end
		return InputFrame.make(Street.toward(dog.position, h.position + HEEL))
	end)
	T.eq(p.whirls, 1, "one whirl")
	local broken = LeashProbe.broken(p, "whirl")
	T.eq(#broken, 0, table.concat(broken, "; "))
	T.ok(w.whirls[1].state ~= WhirlSim.State.WHIRLING, "the whirl ended")
end)

T.test("four pairs sit one to a corner and walk the loop at heel", function()
	local w = SimWorld.new(4, LAYOUT, { loop_route = true })
	local route = Layout.route(LAYOUT, "route")
	for i = 1, 4 do
		T.near(
			vector.magnitude(w.humans[i].position - route[i]),
			0,
			1e-5,
			`human {i} at corner {i}`
		)
	end
	local probes = {}
	for i = 1, 4 do
		probes[i] = LeashProbe.new(i)
		LeashProbe.start(probes[i], w)
	end
	for _ = 1, 30 * SimClock.HZ do
		local frames = {}
		for i = 1, 4 do
			frames[i] =
				InputFrame.make(Street.toward(w.dogs[i].position, w.humans[i].position + HEEL))
		end
		SimWorld.step(w, frames)
		for i = 1, 4 do
			LeashProbe.sample(probes[i], w, frames[i])
		end
	end
	for i = 1, 4 do
		local broken = LeashProbe.broken(probes[i], `pair {i}`)
		T.eq(#broken, 0, table.concat(broken, "; "))
		T.eq(probes[i].whirls, 0, `pair {i}: no whirl`)
		T.ok(not w.humans[i].arrived, `human {i} still walking`)
	end
end)

return T
