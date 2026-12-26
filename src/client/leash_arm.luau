--!strict
-- Your human's leash arm. The sim holds the leash at a point that circles
-- him (HumanSim.hand), past where an arm can go. Drawn, his left arm reaches
-- round to the leash's side, as far as across his belly or his back, and the
-- leash ends in that hand (LeashView eases it there).
local LeashArm = {}

local SHOULDER = Vector3.new(-0.3, 1.38, 0) -- m, from his feet; -Z is ahead
LeashArm.LENGTH = 0.5 -- m, shoulder to hand
-- Where the hand goes round him: this far out to his side, and ahead or behind.
local SIDE, AHEAD = 0.42, 0.3 -- m
local MOST = math.rad(80) -- how far round from his side it reaches, either way
-- A leash this far round is nearly on his other side: the hand stays in
-- front or behind, whichever it was, rather than swapping back and forth.
local KEEP = math.rad(155)
local RATE = 16 -- 1/s, how fast the arm comes round
local FASTEST = 12 -- rad/s, when the leash crosses to his other side
local SWING = math.rad(9) -- its swing as he walks

-- Where round him the hand should be for a leash held toward x, z from his
-- feet (0 is his left side, ahead of him is over 0), being at was.
function LeashArm.want(x: number, z: number, was: number): number
	if x * x + z * z < 1e-6 then
		return was
	end
	local turn = math.atan2(-z, -x)
	if math.abs(turn) > KEEP and was ~= 0 then
		turn = math.abs(turn) * math.sign(was)
	end
	return math.clamp(turn, -MOST, MOST)
end

-- Where it is dt later.
function LeashArm.step(was: number?, x: number, z: number, dt: number): number
	local want = LeashArm.want(x, z, was or 0)
	if was == nil then
		return want
	end
	local by = (want - was) * (1 - math.exp(-RATE * dt))
	return was + math.clamp(by, -FASTEST * dt, FASTEST * dt)
end

-- The arm's middle, its length along Y, and the hand, both from his feet.
-- stride: from -1 to 1 as he walks.
function LeashArm.pose(turn: number, stride: number): (CFrame, Vector3)
	local a = turn + SWING * stride
	local x, z = -SIDE * math.cos(a), -AHEAD * math.sin(a)
	local out = Vector3.new(x - SHOULDER.X, 0, z - SHOULDER.Z)
	local drop = math.sqrt(math.max(0, LeashArm.LENGTH ^ 2 - out.Magnitude ^ 2))
	local hand = SHOULDER + out - Vector3.new(0, drop, 0)
	local along = CFrame.lookAt(SHOULDER, hand)
	return along * CFrame.new(0, 0, -LeashArm.LENGTH / 2) * CFrame.Angles(math.pi / 2, 0, 0), hand
end

return LeashArm
