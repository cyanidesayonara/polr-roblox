--!strict
-- How a dog moves on screen: a trot that opens into a gallop, a lean into
-- turns, her nose down as she brakes, and a plant she throws herself into. A
-- pose on this screen alone, from what the sim says she does. Angles in
-- radians: a positive pitch lifts her front, a positive roll leans her left,
-- a positive leg swings forward.
local DogCharacter = require("./dog_character")
local Spring = require("./spring")

local DogMotion = {}

local TOP = 4.5 -- m/s, a full run
local GALLOP_FROM, GALLOP_AT = 0.55, 0.85 -- shares of it
local STOPS, STARTS = 26, 60 -- 1/s, how fast her stride dies away, and comes
local GALLOP_RATE = 6 -- 1/s, how fast she changes gait
local STRIDES, STRIDES_RUN = 4, 14 -- rad/s, and more at a full run
-- When each leg swings: front left, front right, back left, back right. A
-- trot moves them corner to corner, a gallop the front pair, then the back.
local TROT = { 0, math.pi, math.pi, 0 }
local GALLOP = { 0, 0.6, 2.9, 2.4 }
local SWING, SWING_GALLOP = math.rad(32), math.rad(46)
local ROCK = math.rad(6) -- her body's, in a gallop
local AIR = 0.05 -- m a gallop lifts her
local BANK, BANK_MOST = math.rad(1), math.rad(15) -- for each m/s times rad/s
local LEADS, LEADS_MOST = 0.06, math.rad(24) -- her head turns first
local SURGE, SURGE_MOST = math.rad(0.35), math.rad(7) -- for each m/s²
local LEAN_HZ, LEAN_DAMPING = 3, 0.7
-- The plant: a spring, so she digs in past it and settles.
local BRACE_HZ, BRACE_DAMPING = 5, 0.5
local BRACE_PITCH, BRACE_DROP = 0.2, 0.13
local WAG, WAG_RUN = 8, 16 -- rad/s
local WAG_FAR, WAG_LAG = math.rad(24), 0.75 -- each joint of her tail wags later
-- Ears and tail are loose: springs that trail what she does and swing on
-- past it when she stops.
local LOOSE_HZ, LOOSE_DAMPING = 3.4, 0.28
local EARS_BACK, EARS_OUT = math.rad(38), math.rad(34)
local EARS_SURGE = 2.2 -- times her lean, thrown forward as she brakes
local TAIL_ASIDE, TAIL_ASIDE_MOST = 0.07, math.rad(32) -- out of the bend
local TAIL_UP = math.rad(16) -- lower at a run
local HOP, HOP_RATE = 0.24, 7 -- m, rad/s: a winner jumps for joy
local WORK_RATE = 16 -- 1/s, into a dig or a sniff and out of it
local DIG_RATE, DIG_FAR = 21, 0.85 -- rad/s, and how far a paw reaches
DogMotion.SLIDES = 0.6 -- m/s at which a planted dog throws up dust

export type Motion = {
	phase: number,
	wag: number,
	gallop: number,
	speed: number, -- m/s, evened out
	run: number,
	bank: Spring.Spring,
	surge: Spring.Spring,
	brace: Spring.Spring,
	ears_back: Spring.Spring,
	ears_out: Spring.Spring,
	tail: Spring.Spring,
}

export type Pose = {
	run: number, -- 0 to 1
	lift: number, -- m, up from the ground
	pitch: number,
	roll: number,
	legs: { number },
	lead: number, -- her head's turn into the bend
	brace: number, -- how planted, over 1 as she digs in
	wag: number, -- how far through a wag
	ears_back: number, -- a hanging ear's tip, back in the wind
	ears_out: number, -- and out to its side
	tail_aside: number,
	tail_up: number,
}

function DogMotion.new(): Motion
	return {
		phase = 0,
		wag = 0,
		gallop = 0,
		speed = 0,
		run = 0,
		bank = Spring.new(),
		surge = Spring.new(),
		brace = Spring.new(),
		ears_back = Spring.new(),
		ears_out = Spring.new(),
		tail = Spring.new(),
	}
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- How high a glad figure is off the ground at clock, k glad (0 to 1); late
-- sets two of them apart.
function DogMotion.hop(clock: number, k: number, late: number): number
	return HOP * k * math.abs(math.sin(clock * HOP_RATE + late))
end

-- Her tail's joint k (0 is its root) at wag, how far through a wag she is.
function DogMotion.wag(wag: number, k: number): number
	return WAG_FAR * math.sin(wag - WAG_LAG * k)
end

-- turning: rad/s, positive to her left. hips: where her legs hang from.
function DogMotion.step(
	m: Motion,
	speed: number,
	turning: number,
	planted: boolean,
	hips: { Vector3 },
	dt: number
): Pose
	local was = m.speed
	m.speed += (speed - m.speed) * (1 - math.exp(-14 * dt))
	local wanted = if planted then 0 else math.clamp(m.speed / TOP, 0, 1)
	m.run += (wanted - m.run) * (1 - math.exp(-(if planted then STOPS else STARTS) * dt))
	local run = m.run
	m.phase += dt * (STRIDES + STRIDES_RUN * run)
	m.wag += dt * mix(WAG, WAG_RUN, math.min(1, 4 * run))
	local want = math.clamp((run - GALLOP_FROM) / (GALLOP_AT - GALLOP_FROM), 0, 1)
	m.gallop += (want - m.gallop) * (1 - math.exp(-GALLOP_RATE * dt))
	local gallop = m.gallop

	local surge = if dt > 1e-4 then (m.speed - was) / dt * SURGE else 0
	local pitch = Spring.step(
		m.surge,
		math.clamp(surge, -SURGE_MOST, SURGE_MOST),
		LEAN_HZ,
		LEAN_DAMPING,
		dt
	) + ROCK * gallop * run * math.sin(m.phase + 0.3)
	local bank = math.clamp(BANK * m.speed * turning, -BANK_MOST, BANK_MOST)
	local roll = Spring.step(m.bank, bank, LEAN_HZ, LEAN_DAMPING, dt)
	local brace =
		math.max(0, Spring.step(m.brace, if planted then 1 else 0, BRACE_HZ, BRACE_DAMPING, dt))

	local surged = math.clamp(surge, -SURGE_MOST, SURGE_MOST)
	local hop = math.max(0, math.sin(m.phase * 2))
	local ears_back =
		Spring.step(m.ears_back, EARS_BACK * run + EARS_SURGE * surged, LOOSE_HZ, LOOSE_DAMPING, dt)
	local ears_out = Spring.step(m.ears_out, EARS_OUT * run * hop, LOOSE_HZ, LOOSE_DAMPING, dt)
	local drag = math.clamp(TAIL_ASIDE * turning * run, -TAIL_ASIDE_MOST, TAIL_ASIDE_MOST)
	local tail = Spring.step(m.tail, drag, LOOSE_HZ, LOOSE_DAMPING, dt)

	-- Her body rides so that the lowest paw is on the ground, or just off it
	-- when a gallop has her in the air.
	local swing = mix(SWING, SWING_GALLOP, gallop) * run
	local legs = {}
	local low = math.huge
	for i, hip in hips do
		local a = swing * math.sin(m.phase + mix(TROT[i], GALLOP[i], gallop))
		legs[i] = a
		low = math.min(low, hip.Y - hip.Z * math.sin(pitch) - hip.Y * math.cos(a + pitch))
	end
	local air = AIR * gallop * run * (0.5 + 0.5 * math.sin(m.phase + 2))
	-- Leaning, she stands on her inside paws.
	local inside = math.abs(hips[1].X * math.sin(roll))
	return {
		run = run,
		lift = air - low + inside,
		pitch = pitch,
		roll = roll,
		legs = legs,
		lead = math.clamp(LEADS * turning * run, -LEADS_MOST, LEADS_MOST),
		brace = brace,
		wag = m.wag,
		ears_back = ears_back,
		ears_out = ears_out,
		tail_aside = tail,
		tail_up = TAIL_UP * run,
	}
end

-- Planted: chest up, haunches down, every paw dug in ahead of her. deep is
-- Pose.brace.
function DogMotion.braced(deep: number): DogCharacter.Pose
	return {
		pitch = BRACE_PITCH * deep,
		about = "front",
		drop = BRACE_DROP * deep,
		yaw = 0,
		aside = 0,
		head_pitch = -0.12 * deep,
		head_yaw = 0,
		head_roll = 0,
		paws = 0,
		ears = 0.6 * deep,
	}
end

-- Digging: chest down, both front paws going at the soil by turns. deep is 0
-- to 1, clock runs it.
function DogMotion.digging(deep: number, clock: number): DogCharacter.Pose
	local beat = clock * DIG_RATE
	return {
		pitch = (-0.3 + 0.05 * math.sin(beat * 2)) * deep,
		about = "back",
		drop = 0.06 * deep,
		yaw = 0.09 * deep * math.sin(beat),
		aside = 0,
		head_pitch = (-0.35 + 0.1 * math.sin(beat * 2 + 1)) * deep,
		head_yaw = 0.12 * deep * math.sin(beat),
		head_roll = 0,
		paws = DIG_FAR * deep * math.sin(beat),
		ears = 0,
	}
end

-- Sniffing: nose to the ground, sweeping.
function DogMotion.sniffing(deep: number, clock: number): DogCharacter.Pose
	return {
		pitch = -0.16 * deep,
		about = "back",
		drop = 0,
		yaw = 0,
		aside = 0,
		head_pitch = (-0.8 + 0.07 * math.sin(clock * 30)) * deep,
		head_yaw = 0.5 * deep * math.sin(clock * 9),
		head_roll = 0,
		paws = 0,
		ears = 0.5 * deep,
	}
end

export type Work = { dig: number, sniff: number } -- how deep in each, 0 to 1

-- Every frame: eases her into and out of a dig and a sniff, and adds what
-- she does with her paws and nose to poses. A dig takes over from bracing.
function DogMotion.work(
	poses: { DogCharacter.Pose },
	w: Work,
	brace: number,
	digs: boolean?,
	sniffs: boolean?,
	clock: number,
	dt: number
)
	local ease = 1 - math.exp(-WORK_RATE * dt)
	w.dig += ((if digs then 1 else 0) - w.dig) * ease
	w.sniff += ((if sniffs then 1 else 0) - w.sniff) * ease
	brace *= 1 - w.dig
	if brace > 0.01 then
		table.insert(poses, DogMotion.braced(brace))
	end
	if w.dig > 0.01 then
		table.insert(poses, DogMotion.digging(w.dig, clock))
	end
	if w.sniff > 0.01 then
		table.insert(poses, DogMotion.sniffing(w.sniff, clock))
	end
end

return DogMotion
