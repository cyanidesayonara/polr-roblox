--!strict
-- How a bot dog whirls her human round a pole (BACKLOG item 33), as players
-- do to fling across the plaça: lap the pole, then strain away from it
-- until the whirl arms (WhirlSim). A whirl moves her human 5 to 8 m in
-- about 2 s against 0.62 m/s walking, but lapping and arming take 4 to
-- 6 s and want a pole close by, so a bot tries one only now and then, for
-- a treasure far from where her human is headed, or in Tag to get away
-- from whoever is it. Pure Luau.
local InputFrame = require("./input_frame")

local BotWhirl = {
	SEEK = 5.0, -- m from the dog to a pole worth lapping
	FAR = 8.0, -- m from where her human is headed to the treasure
	CHANCE = 0.5, -- of trying, when a whirl would pay
	EVERY = 6.0, -- s before she weighs another whirl
	PAD = 0.9, -- m beyond the pole's radius she laps at
	LAPS = 1.5, -- turns round the pole before she strains
	GIVE_UP = 7.0, -- s a whirl may take to arm
}

export type Pole = { center: vector, radius: number }

-- What a bot sees of her own pair while whirling.
export type Sight = { dog: vector, human: vector, whirling: boolean, flung: boolean }

export type Plan = {
	pole: Pole?, -- the pole being lapped; nil when no whirl is under way
	spin: number, -- 1 or -1: which way round
	swept: number, -- rad lapped so far
	last: number, -- rad: her angle round the pole at the last tick
	ends: number, -- clock past which the whirl is given up
	next: number, -- clock before which no whirl is weighed
}

function BotWhirl.new(): Plan
	return { pole = nil, spin = 1, swept = 0, last = 0, ends = 0, next = 0 }
end

local function angle(p: vector, c: vector): number
	return math.atan2(p.z - c.z, p.x - c.x)
end

local function flat(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- The pole nearest p within SEEK, or nil.
function BotWhirl.nearest(poles: { Pole }, p: vector): Pole?
	local best, best_d = nil, BotWhirl.SEEK
	for _, pole in poles do
		local d = flat(p, pole.center) - pole.radius
		if d < best_d then
			best, best_d = pole, d
		end
	end
	return best
end

-- Starts a whirl round the pole nearest the dog, if one is near, CHANCE
-- of the time; either way she weighs no other for EVERY seconds. u1 and u2
-- are fresh draws in [0, 1). Returns whether a whirl started. Tag's bots
-- call it to get away from whoever is it.
function BotWhirl.start(
	p: Plan,
	poles: { Pole },
	dog: vector,
	clock: number,
	u1: number,
	u2: number
): boolean
	if p.pole ~= nil or clock < p.next then
		return false
	end
	local pole = BotWhirl.nearest(poles, dog)
	if pole == nil then
		return false
	end
	p.next = clock + BotWhirl.EVERY
	if u1 >= BotWhirl.CHANCE then
		return false
	end
	p.pole = pole
	p.spin = if u2 < 0.5 then 1 else -1
	p.swept = 0
	p.last = angle(dog, pole.center)
	p.ends = clock + BotWhirl.GIVE_UP
	return true
end

-- Ends a whirl under way, as if it were over.
function BotWhirl.stop(p: Plan, clock: number)
	if p.pole ~= nil then
		p.pole = nil
		p.next = clock + BotWhirl.EVERY
	end
end

-- Starts a whirl when one would pay: the treasure lies FAR from where her
-- human is headed and a pole is near her (BotWhirl.start).
function BotWhirl.consider(
	p: Plan,
	poles: { Pole },
	dog: vector,
	headed: vector,
	goal: vector,
	clock: number,
	u1: number,
	u2: number
): boolean
	if flat(headed, goal) < BotWhirl.FAR then
		return false
	end
	return BotWhirl.start(p, poles, dog, clock, u1, u2)
end

-- This tick's input while a whirl is under way, or nil once it is over:
-- her human whirls or flies, or it took too long.
function BotWhirl.step(p: Plan, me: Sight, clock: number): InputFrame.InputFrame?
	local pole = p.pole
	if pole == nil then
		return nil
	end
	if me.whirling or me.flung or clock > p.ends then
		BotWhirl.stop(p, clock)
		return nil
	end
	local c = pole.center
	local dx, dz = me.dog.x - c.x, me.dog.z - c.z
	local l = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
	local rx, rz = dx / l, dz / l
	if p.swept >= BotWhirl.LAPS * 2 * math.pi then
		-- Strain straight away from the pole: what arms the whirl.
		return InputFrame.make(rx, rz)
	end
	local r = pole.radius + BotWhirl.PAD
	local a = angle(me.dog, c)
	if l <= r + 0.4 then
		local da = (a - p.last + math.pi) % (2 * math.pi) - math.pi
		p.swept += math.abs(da)
	end
	p.last = a
	if l > r + 0.4 then
		return InputFrame.make(-rx, -rz)
	end
	local pull = math.clamp((r - l) * 2, -1, 1)
	local x, z = -rz * p.spin + rx * pull, rx * p.spin + rz * pull
	local m = math.max(math.sqrt(x * x + z * z), 1e-3)
	return InputFrame.make(x / m, z / m)
end

return BotWhirl
