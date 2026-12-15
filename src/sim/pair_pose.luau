--!strict
-- What another player needs to draw a pair and to keep their own leash
-- clear of it (networking scheme B): where the dog, her human, his hand
-- and the leash are, which way they face, and what the pair is doing. Not
-- enough to step the pair: in scheme B only its owner does that.
local DogSim = require("./dog_sim")
local HumanSim = require("./human_sim")
local RopeTuning = require("./rope_tuning")
local SimWorld = require("./sim_world")

local N = RopeTuning.N

export type PairPose = {
	tick: number, -- the owner's tick
	dog: vector,
	dog_facing: vector,
	planted: boolean,
	barked: boolean,
	human: vector,
	human_facing: vector,
	hand: vector,
	tug_state: number,
	whirl_state: number,
	rope: { vector },
}

local PairPose = {}

local HEAD = "<I4fffffBffffffffBB"
local POINT = "<fff"

function PairPose.of(w: SimWorld.SimWorld, i: number): PairPose
	local dog, human = w.dogs[i], w.humans[i]
	return {
		tick = w.tick,
		dog = dog.position,
		dog_facing = vector.create(dog.facing.x, 0, dog.facing.z),
		planted = dog.planted,
		barked = false,
		human = human.position,
		human_facing = vector.create(human.facing.x, 0, human.facing.z),
		hand = HumanSim.hand(human),
		tug_state = w.tugs[i].state,
		whirl_state = w.whirls[i].state,
		rope = table.clone(w.ropes[i].points),
	}
end

function PairPose.pack(p: PairPose): string
	local parts = {
		string.pack(
			HEAD,
			p.tick,
			p.dog.x,
			p.dog.y,
			p.dog.z,
			p.dog_facing.x,
			p.dog_facing.z,
			(if p.planted then 1 else 0) + (if p.barked then 2 else 0),
			p.human.x,
			p.human.y,
			p.human.z,
			p.human_facing.x,
			p.human_facing.z,
			p.hand.x,
			p.hand.y,
			p.hand.z,
			p.tug_state,
			p.whirl_state
		),
	}
	for _, q in p.rope do
		table.insert(parts, string.pack(POINT, q.x, q.y, q.z))
	end
	return table.concat(parts)
end

PairPose.BYTES = string.packsize(HEAD) + N * string.packsize(POINT)

-- Reads PairPose.pack from s at pos; returns the pose and the position
-- after it. Errors on a short or broken message.
function PairPose.unpack(s: string, pos: number?): (PairPose, number)
	local tick, dx, dy, dz, dfx, dfz, flags, hx, hy, hz, hfx, hfz, ax, ay, az, tug, whirl, at =
		string.unpack(HEAD, s, pos or 1)
	local rope = table.create(N)
	for k = 1, N do
		local x, y, z, after = string.unpack(POINT, s, at)
		rope[k] = vector.create(x, y, z)
		at = after
	end
	return {
		tick = tick,
		dog = vector.create(dx, dy, dz),
		dog_facing = vector.create(dfx, 0, dfz),
		planted = bit32.band(flags, 1) ~= 0,
		barked = bit32.band(flags, 2) ~= 0,
		human = vector.create(hx, hy, hz),
		human_facing = vector.create(hfx, 0, hfz),
		hand = vector.create(ax, ay, az),
		tug_state = tug,
		whirl_state = whirl,
		rope = rope,
	},
		at
end

local function lerp(a: vector, b: vector, t: number): vector
	return a + (b - a) * t
end

-- The pose a fraction t of the way from a to b; states and flags from the
-- nearer one.
function PairPose.lerp(a: PairPose, b: PairPose, t: number): PairPose
	local near = if t < 0.5 then a else b
	local rope = table.create(N)
	for k = 1, N do
		rope[k] = lerp(a.rope[k], b.rope[k], t)
	end
	return {
		tick = a.tick + (b.tick - a.tick) * t,
		dog = lerp(a.dog, b.dog, t),
		dog_facing = lerp(a.dog_facing, b.dog_facing, t),
		planted = near.planted,
		barked = a.barked or b.barked,
		human = lerp(a.human, b.human, t),
		human_facing = lerp(a.human_facing, b.human_facing, t),
		hand = lerp(a.hand, b.hand, t),
		tug_state = near.tug_state,
		whirl_state = near.whirl_state,
		rope = rope,
	}
end

-- Whether a pose could be a real pair at all: finite, the dog within a
-- leash of her human, and the leash a leash: clipped to her collar and his
-- hand, his hand at his side, no link longer and the whole no longer than
-- the sim ever makes them. Speed is the server's to judge against the
-- poses before. Limits sit above the soak's honest extremes (BACKLOG item
-- 25, measured 2026-12-15 over street, plaza and plaça runs: collar gap
-- 0.24 m, hand gap 0.33 m, hand 1.01 m from the human's feet, link
-- 0.63 m, leash 6.11 m; 6.75 m with sprint, which players do not have).
PairPose.REACH = 9 -- m: a leash stretched hard (a pull-out reads 6.2) and then some
PairPose.COLLAR_GAP = 0.5 -- m from the collar to the leash's first point
PairPose.HAND_GAP = 0.6 -- m from the hand to its last point
PairPose.HAND_REACH = 1.3 -- m from the human's feet to his hand
PairPose.LINK_MAX = 0.9 -- m between neighboring points
PairPose.LEASH_MAX = 7.5 -- m along the whole leash

function PairPose.plausible(p: PairPose): boolean
	local function ok(v: vector): boolean
		return v == v and vector.magnitude(v) < 1e5
	end
	if not (ok(p.dog) and ok(p.human) and ok(p.hand)) then
		return false
	end
	if vector.magnitude(p.dog - p.human) > PairPose.REACH then
		return false
	end
	if vector.magnitude(p.hand - p.human) > PairPose.HAND_REACH then
		return false
	end
	local rope = p.rope
	if #rope ~= N then
		return false
	end
	for _, q in rope do
		if not ok(q) then
			return false
		end
	end
	if vector.magnitude(rope[1] - DogSim.collar_at(p.dog)) > PairPose.COLLAR_GAP then
		return false
	end
	if vector.magnitude(rope[N] - p.hand) > PairPose.HAND_GAP then
		return false
	end
	local length = 0
	for k = 2, N do
		local link = vector.magnitude(rope[k] - rope[k - 1])
		if link > PairPose.LINK_MAX then
			return false
		end
		length += link
	end
	return length <= PairPose.LEASH_MAX
end

return PairPose
