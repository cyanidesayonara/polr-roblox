--!strict
-- How your human moves on screen: his stride keeps up with the ground, he
-- leans into turns, and thrown, he stumbles after his own feet with one arm
-- in the air and his phone nearly out of his hand, then rocks back upright.
-- A pose on this screen alone, from what the sim says he does. Angles in
-- radians: a positive pitch leans back, a positive roll to his left, a
-- positive leg swings forward.
local Spring = require("./spring")

local HumanMotion = {}

HumanMotion.LEG = 0.84 -- m, hip to sole
HumanMotion.ARM = 0.46 -- m, shoulder to the hand with the phone
local SHOULDER = Vector3.new(0.28, 1.38, 0) -- m, from his feet; -Z is ahead

local EVEN = 14 -- 1/s, how fast his speed is taken up, past a bumpy network
local WALK, RUN = 1.35, 5 -- m/s
local STEP_WALK, STEP_RUN = math.rad(26), math.rad(42) -- how far a leg swings
local STEPS = 16 -- 1/s, how fast his stride opens and closes
local ANKLE = 0.75 -- how far his shoes stay level, as a share
local LEAN_WALK = math.rad(2)
local LEAN_HURRY = math.rad(14) -- dragged along at a run
local THROWN, THROWN_PER = math.rad(8), math.rad(3.4) -- and more for each m/s
local THROWN_MOST = math.rad(34)
local LOOKS_UP = math.rad(4) -- back, when the leash stops him
local BANK, BANK_MOST = math.rad(0.9), math.rad(14) -- for each m/s times rad/s
local WOBBLE, WOBBLE_RATE = math.rad(7), 9
local ROCK, ROCK_DAMPING = 2.4, 0.38 -- Hz: he rocks back once, and settles
-- Wild is how far he has lost himself, 0 to 1: quick to come, slow to go.
local WILD_IN, WILD_OUT = 18, 4.5 -- 1/s
local DRAGGED = 0.55 -- how wild being dragged at a run makes him
-- The arm with the phone: how far up from level and out to his side.
local HOLD_UP, HOLD_OUT = math.rad(-20), math.rad(-14)
local WILD_UP, WILD_OUT_TO = math.rad(55), math.rad(38)
local FLAIL, FLAIL_RATE = math.rad(32), 13
local TOSS, TOSS_RATE = 0.13, 6.5 -- m the phone jumps in his hand
local PHONE_UP = 0.06 -- m, its middle over his hand
-- How much of a lean his whole body takes; the rest is from the hips up.
local WHOLE = 0.3

export type Motion = {
	speed: number,
	phase: number,
	step: number, -- how far his legs swing now
	wild: number,
	clock: number,
	pitch: Spring.Spring,
	roll: Spring.Spring,
}

export type Pose = {
	root: CFrame, -- his hips and legs, from where he stands
	body: CFrame, -- everything from the hips up, from where he stands
	legs: { number }, -- left and right
	ankles: { number }, -- his shoes, from his legs
	stride: number, -- -1 to 1, for the leash arm's swing
	arm: CFrame, -- the phone arm's middle, its length along Y, on the body
	phone: CFrame, -- on the body
}

function HumanMotion.new(): Motion
	return {
		speed = 0,
		phase = 0,
		step = 0,
		wild = 0,
		clock = 0,
		pitch = Spring.new(),
		roll = Spring.new(),
	}
end

local function share(x: number, from: number, to: number): number
	return math.clamp((x - from) / (to - from), 0, 1)
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- turning: rad/s, positive to his left.
function HumanMotion.step(
	m: Motion,
	speed: number,
	turning: number,
	flung: boolean,
	stopped: boolean,
	dt: number
): Pose
	m.clock += dt
	m.speed += (speed - m.speed) * (1 - math.exp(-EVEN * dt))
	local v = m.speed
	local hurry = share(v, 2.2, RUN)
	local want_wild = if flung then 1 else DRAGGED * hurry
	local rate = if want_wild > m.wild then WILD_IN else WILD_OUT
	m.wild += (want_wild - m.wild) * (1 - math.exp(-rate * dt))
	local wild = m.wild

	-- A stride as long as the ground he covers, so his feet do not skate.
	local step = mix(STEP_WALK, STEP_RUN, share(v, WALK, RUN)) * share(v, 0, 1)
	if v > 0.05 then
		m.phase += dt * math.pi * v / (2 * HumanMotion.LEG * math.sin(math.max(step, 0.02)))
	end
	local stride = math.sin(m.phase)
	m.step += (step - m.step) * (1 - math.exp(-STEPS * dt))
	local swing = m.step * stride

	local lean = if flung
		then -math.min(THROWN_MOST, THROWN + THROWN_PER * v)
		elseif stopped then LOOKS_UP
		else -(LEAN_WALK * share(v, 0, WALK) + LEAN_HURRY * hurry)
	local pitch = Spring.step(m.pitch, lean, ROCK, ROCK_DAMPING, dt)
	local bank = math.clamp(BANK * v * turning, -BANK_MOST, BANK_MOST)
		+ WOBBLE * wild * math.sin(m.clock * WOBBLE_RATE)
	local roll = Spring.step(m.roll, bank, ROCK, 0.8, dt)

	-- His hips sink until his feet are on the ground.
	local whole = pitch * WHOLE
	local left, right = swing - whole, -swing - whole
	local leg = HumanMotion.LEG
	local root = CFrame.Angles(whole, 0, roll * WHOLE)
	root = CFrame.new(0, leg * (math.cos(swing) - math.cos(whole)), 0) * root
	local bend = CFrame.new(0, leg, 0)
		* CFrame.Angles(pitch - whole, 0, roll * (1 - WHOLE))
		* CFrame.new(0, -leg, 0)

	local up = mix(HOLD_UP, WILD_UP, wild) + FLAIL * wild * math.sin(m.clock * FLAIL_RATE)
	local out = mix(HOLD_OUT, WILD_OUT_TO, wild)
	local way =
		Vector3.new(math.cos(up) * math.sin(out), math.sin(up), -math.cos(up) * math.cos(out))
	local hand = SHOULDER + way * HumanMotion.ARM
	local toss = math.sin(m.clock * TOSS_RATE)
	local tilt = if stopped or flung then math.rad(-5) else math.rad(-30)
	return {
		root = root,
		body = root * bend,
		legs = { left, right },
		ankles = { -ANKLE * swing, ANKLE * swing },
		stride = stride * share(v, 0, 1),
		arm = CFrame.lookAt(SHOULDER, hand)
			* CFrame.new(0, 0, -HumanMotion.ARM / 2)
			* CFrame.Angles(math.pi / 2, 0, 0),
		phone = CFrame.new(hand + Vector3.new(0, PHONE_UP + TOSS * wild * math.abs(toss), 0))
			* CFrame.Angles(tilt + 1.2 * wild * toss, 0, 0),
	}
end

return HumanMotion
