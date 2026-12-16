--!strict
-- Square football's ball (BACKLOG item 38): it rolls and stops, bounces
-- off walls, runs ahead of a dog that pushes it, stops dead on a standing
-- human, is swept by a leash, flies off a flung human, kicks on a bark and
-- keeps its promises through a minute of four bots.
local BallSim = require("../../src/sim/ball_sim")
local Collide = require("../../src/sim/collide")
local DogSim = require("../../src/sim/dog_sim")
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local PartyHost = require("../../src/sim/party_host")
local RopeSim = require("../../src/sim/rope_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local T = require("../lib/t")
local WhirlSim = require("../../src/sim/whirl_sim")

local PLACA = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))
local DT = SimClock.DT
local FAR = vector.create(32, 0, 32) -- the plaça's open south-east corner

-- One pair on the plaça, dog and human placed, leash laid straight.
local function world(dog_at: vector?, human_at: vector?): SimWorld.SimWorld
	local w = SimWorld.new(1, PLACA)
	local h = w.humans[1]
	HumanSim.start(h, human_at or FAR + vector.create(0, 0, -1.5), {})
	local dog = w.dogs[1]
	dog.position = dog_at or FAR
	RopeSim.reset(w.ropes[1], DogSim.collar(dog), HumanSim.hand(h))
	return w
end

local function roll(ball: BallSim.Ball, w: SimWorld.SimWorld, seconds: number)
	for _ = 1, seconds * SimClock.HZ do
		BallSim.step(ball, w, DT)
	end
end

T.test("a rolling ball slows and stops after about four meters", function()
	local w = world()
	local ball = BallSim.new(vector.create(13, 0, 7))
	ball.velocity = vector.create(5, 0, 0)
	roll(ball, w, 6)
	local went = ball.position.x - 13
	T.ok(ball.velocity == vector.zero, "it stopped")
	T.ok(went > 3.5 and went < 4.5, `it rolled {went} m`)
	T.ok(math.abs(ball.position.z - 7) < 1e-4, "straight")
end)

T.test("a ball bounces off a wall slower and never ends inside it", function()
	local w = world()
	local ball = BallSim.new(vector.create(20, 0, 6))
	ball.velocity = vector.create(0, 0, -5)
	local inner = 4.2 + BallSim.RADIUS -- the north wall's face, plus the ball
	local least = math.huge
	local back = 0
	for _ = 1, SimClock.HZ do
		BallSim.step(ball, w, DT)
		least = math.min(least, ball.position.z)
		if ball.velocity.z > 0 and back == 0 then
			back = ball.velocity.z
		end
	end
	T.ok(least >= inner - 1e-4, `the ball reached z {least}, the wall's face is {inner}`)
	T.ok(back > 0, "it came back")
	T.ok(back < 5 * (BallSim.WALL_BOUNCE + 0.05), `it came back at {back} m/s`)
end)

T.test("a dog running into the ball pushes it ahead of her", function()
	local w = world(vector.create(13, 0, 8), vector.create(10, 0, 8))
	local ball = BallSim.new(vector.create(15, 0, 8))
	for _ = 1, SimClock.HZ do
		SimWorld.step(w, { InputFrame.make(1, 0) })
		BallSim.step(ball, w, DT)
	end
	local dog = w.dogs[1]
	T.ok(
		ball.position.x > dog.position.x + 0.5,
		`ball at {ball.position.x}, dog at {dog.position.x}`
	)
	T.ok(ball.position.x > 17, `the ball went to x {ball.position.x}`)
	T.eq(ball.last_touch, 1, "she touched it last")
end)

T.test("a standing human stops the ball dead and does not move", function()
	local human_at = vector.create(20, 0, 8)
	local w = world(vector.create(20, 0, 9), human_at)
	local ball = BallSim.new(vector.create(16, 0, 8))
	ball.velocity = vector.create(6, 0, 0)
	local back = false
	for _ = 1, 2 * SimClock.HZ do
		SimWorld.step(w, { InputFrame.IDLE })
		BallSim.step(ball, w, DT)
		if ball.velocity.x < 0 then
			back = true
		end
	end
	T.ok(back, "the ball came back off him")
	T.ok(
		ball.position.x < 20 - HumanSim.RADIUS - BallSim.RADIUS + 1e-3,
		`the ball got to x {ball.position.x}`
	)
	local moved = vector.magnitude(w.humans[1].position - human_at)
	T.ok(moved < 0.05, `he moved {moved} m`)
end)

T.test("a taut leash swept sideways moves the ball", function()
	-- Human north, dog south, nearly the reel apart; the ball just east of
	-- the leash. The dog runs east and the leash sweeps it.
	local w = world(vector.create(16, 0, 10.4), vector.create(16, 0, 6))
	local ball = BallSim.new(vector.create(17.1, 0, 8.2))
	local touched_at = -1
	for t = 1, SimClock.HZ do
		SimWorld.step(w, { InputFrame.make(1, 0) })
		BallSim.step(ball, w, DT)
		if ball.last_touch == 1 and touched_at < 0 then
			touched_at = t
		end
	end
	local dog = w.dogs[1]
	T.ok(touched_at > 0, "the leash touched it")
	T.ok(ball.position.x > 18, `the ball went to x {ball.position.x}`)
	T.ok(
		vector.magnitude(
			vector.create(ball.position.x - dog.position.x, 0, ball.position.z - dog.position.z)
		) > DogSim.RADIUS + BallSim.RADIUS + 0.3,
		"the dog never reached it: the leash did"
	)
end)

T.test("a flung human hits the ball about twice as hard as a running dog", function()
	local w = world(vector.create(25, 0, 7), vector.create(25, 0, 9))
	local ball = BallSim.new(vector.create(25.85, 0, 7))
	w.dogs[1].velocity = vector.create(DogSim.SPEED, 0, 0)
	BallSim.step(ball, w, DT)
	local from_dog = ball.velocity.x
	local w2 = world(vector.create(32, 0, 32), vector.create(25, 0, 9))
	local whirl = w2.whirls[1]
	whirl.state = WhirlSim.State.FLUNG
	whirl.fling_vel = vector.create(WhirlSim.FLING_MAX, 0, 0)
	local ball2 = BallSim.new(vector.create(25.85, 0, 9))
	BallSim.step(ball2, w2, DT)
	local from_human = ball2.velocity.x
	T.ok(from_dog > 3, `a dog sent it at {from_dog} m/s`)
	T.ok(from_human > 1.7 * from_dog, `a flung human sent it at {from_human} m/s`)
	T.ok(from_human <= BallSim.MAX_SPEED, "within the speed cap")
end)

T.test("a bark near the ball kicks it along her facing, once a second", function()
	local w = world(vector.create(20, 0, 8))
	local dog = w.dogs[1]
	dog.facing = vector.create(1, 0, 0)
	local ball = BallSim.new(vector.create(21.2, 0, 8))
	T.ok(BallSim.kick(ball, 1, dog), "kicked")
	T.ok(math.abs(ball.velocity.x - BallSim.KICK_SPEED) < 1e-4, `at {ball.velocity.x} m/s`)
	T.ok(not BallSim.kick(ball, 1, dog), "not again at once")
	ball.velocity = vector.zero
	roll(ball, w, BallSim.KICK_COOLDOWN + DT)
	T.ok(BallSim.kick(ball, 1, dog), "again after the cooldown")
	local far = BallSim.new(vector.create(23, 0, 8))
	T.ok(not BallSim.kick(far, 1, dog), "out of reach")
end)

T.test("the ball's state reads back exactly", function()
	local ball = BallSim.new(vector.create(12.25, 0, 7.5))
	ball.velocity = vector.create(1.5, 0, -2.25)
	ball.last_touch = 3
	local s = BallSim.state(ball)
	local copy = BallSim.new(vector.zero)
	T.eq(BallSim.load(copy, s, 1), #s + 1, "reads it all")
	T.ok(copy.position == ball.position and copy.velocity == ball.velocity, "same motion")
	T.eq(copy.last_touch, 3, "same last touch")
end)

T.test("a minute of four bots kicking and pushing the ball keeps it sane", function()
	local h = PartyHost.new("A", 4242, { locked = "Fetch", bots_alone = true })
	local w = (h.scheme.world :: any)() :: SimWorld.SimWorld
	local ball = BallSim.new(vector.create(20, 0, 8))
	local touches, kicks, fastest = 0, 0, 0
	local last = 0
	for t = 1, 60 * SimClock.HZ do
		PartyHost.step(h)
		-- Every 3 s a still ball lands just ahead of the next dog, so it
		-- meets bots that are busy with treasure.
		if t % (3 * SimClock.HZ) == 0 and ball.velocity == vector.zero then
			local dog = w.dogs[(t // (3 * SimClock.HZ)) % #w.dogs + 1]
			BallSim.drop(ball, dog.position + dog.facing * 1.2)
		end
		for i, dog in w.dogs do
			if BallSim.kick(ball, i, dog) then
				kicks += 1
			end
		end
		BallSim.step(ball, w, DT)
		local p = ball.position
		T.ok(p.x == p.x and p.z == p.z, "finite")
		local fixed = Collide.push_out_near(w.solid_grid, p, BallSim.RADIUS, 2 * BallSim.RADIUS)
		T.ok(vector.magnitude(fixed - p) < 1e-3, `inside a solid at {p}`)
		T.ok(p.x > 4 and p.x < 36 and p.z > 4 and p.z < 36, `off the plaça at {p}`)
		local v = ball.velocity
		fastest = math.max(fastest, math.sqrt(v.x * v.x + v.z * v.z))
		if ball.last_touch ~= last and ball.last_touch ~= 0 then
			touches += 1
		end
		last = ball.last_touch
	end
	T.ok(fastest <= BallSim.MAX_SPEED + 1e-3, `it reached {fastest} m/s`)
	T.ok(kicks >= 5 and touches >= 5, `the bots barely met it: {kicks} kicks, {touches} touches`)
	print(`        {kicks} kicks, {touches} touches, fastest {string.format("%.1f", fastest)} m/s`)
end)

return T
