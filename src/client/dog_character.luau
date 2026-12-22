--!strict
-- What sets the dogs apart beside their looks (src/client/breeds.luau):
-- the pitch and the word of each one's bark, and a habit while she stands
-- still, PoLR 1's own for its seven dogs. A habit is a pose, on this screen
-- alone: she drops it the moment she moves, and the sim never knows. Pure
-- Luau; src/client/pair_view.luau puts the pose on her.
local DogCharacter = {}

export type Habit =
	"sniff"
	| "stretch"
	| "sit"
	| "lie"
	| "tremble"
	| "scrabble"
	| "listen"
	| "wiggle"
	| "tilt"

export type Character = {
	pitch: number, -- of the one bark every dog shares until they have their own
	word: string,
	habit: Habit,
}

DogCharacter.LIST = table.freeze({
	Millie = { pitch = 1, word = "Woof!", habit = "sniff" },
	Pipa = { pitch = 1.12, word = "Wuff!", habit = "stretch" },
	Mochi = { pitch = 0.8, word = "Boof!", habit = "sit" },
	Bruna = { pitch = 0.72, word = "Wowf!", habit = "lie" },
	Tito = { pitch = 1.6, word = "Yip!", habit = "tremble" },
	Perla = { pitch = 1.28, word = "Arf!", habit = "scrabble" },
	Duna = { pitch = 1.06, word = "Aroo!", habit = "listen" },
	Pep = { pitch = 0.92, word = "Borf!", habit = "wiggle" },
	Lola = { pitch = 1.4, word = "Yap!", habit = "tilt" },
} :: { [string]: Character })

function DogCharacter.of(breed: string): Character
	return DogCharacter.LIST[breed] or DogCharacter.LIST.Millie
end

DogCharacter.WAIT = 2.5 -- s she stands before the first
DogCharacter.HOLD = 3.2 -- s one lasts, easing in and out included
DogCharacter.EVERY = 8 -- s from one to the next
local EASE = 0.45 -- s in, and out

-- Angles in radians, lengths in meters; positive pitch lifts the front.
-- front, back: the body turns about her front or her back hips.
export type Pose = {
	pitch: number,
	about: "front" | "back",
	drop: number, -- the share of her legs' length the body sinks
	yaw: number,
	aside: number,
	head_pitch: number,
	head_yaw: number,
	head_roll: number,
	paws: number, -- how far her front paws swing, one against the other
	ears: number, -- pricked up, as a share
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- How far into her habit she is (0 to 1) after standing still seconds.
function DogCharacter.depth(still: number): number
	local t = still - DogCharacter.WAIT
	if t < 0 then
		return 0
	end
	t %= DogCharacter.EVERY
	return smooth(t / EASE) * smooth((DogCharacter.HOLD - t) / EASE)
end

-- The pose of a habit at depth w; clock runs its wiggles.
function DogCharacter.pose(habit: Habit, w: number, clock: number): Pose
	local p: Pose = {
		pitch = 0,
		about = "back",
		drop = 0,
		yaw = 0,
		aside = 0,
		head_pitch = 0,
		head_yaw = 0,
		head_roll = 0,
		paws = 0,
		ears = 0,
	}
	if habit == "sniff" then
		p.pitch = -0.1 * w
		p.head_pitch = -0.75 * w
		p.head_yaw = 0.45 * w * math.sin(clock * 3.2)
	elseif habit == "stretch" then
		p.pitch = -0.36 * w
		p.head_pitch = 0.5 * w
	elseif habit == "sit" then
		p.pitch = 0.45 * w
		p.about = "front"
		p.head_pitch = -0.3 * w
		p.head_yaw = 0.3 * w * math.sin(clock * 1.1)
	elseif habit == "lie" then
		p.drop = 0.66 * w
		p.head_yaw = 0.35 * w * math.sin(clock * 0.9)
	elseif habit == "tremble" then
		p.aside = 0.006 * w * math.sin(clock * 55)
		p.head_roll = 0.32 * w
		p.head_pitch = 0.15 * w
	elseif habit == "scrabble" then
		p.pitch = -0.16 * w
		p.head_pitch = -0.55 * w
		p.paws = 0.7 * w * math.sin(clock * 19)
	elseif habit == "listen" then
		p.head_pitch = 0.22 * w
		p.head_yaw = 0.7 * w * math.sin(clock * 1.7)
		p.ears = w
	elseif habit == "wiggle" then
		p.yaw = 0.17 * w * math.sin(clock * 11)
		p.head_yaw = -p.yaw
	elseif habit == "tilt" then
		-- One side, a pause, then the other.
		p.head_roll = 0.42 * w * math.clamp(2.5 * math.sin(clock * 2.1), -1, 1)
	end
	return p
end

-- How far a leg this long swings forward so its paw stays on the ground
-- with its hip high up.
function DogCharacter.reach(high: number, long: number): number
	return math.acos(math.clamp(high / long, 0.15, 1))
end

return DogCharacter
