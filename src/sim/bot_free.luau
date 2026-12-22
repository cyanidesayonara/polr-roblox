--!strict
-- A bot who pulls at a taut leash and gets nowhere gives way, as a person
-- would: her human stands still for as long as she strains, so she steps
-- back along the leash a moment (which also unwinds it from a pole) and he
-- walks on. Laid over the bots' own steering in the rounds that need it.
-- Pure Luau, deterministic.
local InputFrame = require("./input_frame")
local SimClock = require("./sim_clock")
local SimWorld = require("./sim_world")
local Vec = require("./vec")

local BotFree = {
	PUSH = 0.5, -- a stick past this is trying to get somewhere
	MOVED = 0.3, -- m: she or her human got somewhere
	PATIENCE = 0.9, -- s of getting nowhere before she gives way
	GIVE = 0.7, -- s she steps back for
	ALONG = 1.0, -- m along her leash she steps back toward
	ROUNDS = { Football = true, Tag = true, Tangle = true } :: { [string]: boolean },
}

export type Free = {
	dog: vector, -- where they were when one last got somewhere
	human: vector,
	still: number, -- s since
	give: number, -- s left of stepping back
}

function BotFree.new(): Free
	return { dog = vector.zero, human = vector.zero, still = 0, give = 0 }
end

-- What pair k's bot does this tick, given want, what she would do.
function BotFree.step(
	s: Free,
	want: InputFrame.InputFrame,
	w: SimWorld.SimWorld,
	k: number
): InputFrame.InputFrame
	local dog, human = w.dogs[k], w.humans[k]
	if not dog or not human then
		return want
	end
	if s.give > 0 then
		s.give -= SimClock.DT
		local goal = human.position
		local rope = w.ropes[k]
		if rope then
			for _, p in rope.points do
				if Vec.flat_distance(p, dog.position) > BotFree.ALONG then
					goal = p
					break
				end
			end
		end
		local way = Vec.normalized(Vec.flat(goal - dog.position))
		return InputFrame.make(way.x, way.z, want.buttons)
	end
	local pushing = want.x * want.x + want.z * want.z > BotFree.PUSH * BotFree.PUSH
		and not InputFrame.held(want, InputFrame.PLANT)
	if
		not pushing
		or Vec.flat_distance(dog.position, s.dog) > BotFree.MOVED
		or Vec.flat_distance(human.position, s.human) > BotFree.MOVED
	then
		s.dog, s.human, s.still = dog.position, human.position, 0
		return want
	end
	s.still += SimClock.DT
	if s.still > BotFree.PATIENCE then
		s.still, s.give = 0, BotFree.GIVE
	end
	return want
end

return BotFree
