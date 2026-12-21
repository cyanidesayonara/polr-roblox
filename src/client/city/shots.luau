--!strict
-- Camera shots as pure functions of time: the title flyover that lands on
-- the play camera, and the slow orbit round a round's winner. Pure, so
-- tests/client/shots_test.luau flies them through the city's pieces.
local Shots = {}

Shots.INTRO_SECONDS = 6.5
Shots.SKIP_SECONDS = 0.7 -- a skipped flyover eases home this fast
Shots.WINNER_SECONDS = 3.2
local WINNER_RADIUS = 5.2 -- m from the winning dog
local WINNER_HEIGHT = 2.6
local WINNER_TURN = 0.32 -- rad/s
local WINNER_START = math.rad(25) -- from due south, toward the east

export type Pose = { eye: vector, look: vector }

-- The flyover's keyframes before it lands on the play camera: high over the
-- rooftops to the south east, down across the street, over the wall.
local KEYS: { { t: number, eye: vector, look: vector } } = {
	{ t = 0, eye = vector.create(70, 46, 104), look = vector.create(18, 6, 2) },
	{ t = 2.4, eye = vector.create(44, 27, 70), look = vector.create(19, 3, 12) },
	{ t = 4.4, eye = vector.create(26, 19, 48), look = vector.create(20, 1, 18) },
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function catmull(p0: vector, p1: vector, p2: vector, p3: vector, t: number): vector
	local t2, t3 = t * t, t * t * t
	return (
		p1 * 2
		+ (p2 - p0) * t
		+ (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2
		+ (p1 * 3 - p0 - p2 * 3 + p3) * t3
	) * 0.5
end

-- The flyover at t seconds, landing on home (the play camera's pose) at
-- INTRO_SECONDS and holding it after.
function Shots.intro(t: number, home: Pose): Pose
	local keys = table.clone(KEYS)
	table.insert(keys, { t = Shots.INTRO_SECONDS, eye = home.eye, look = home.look })
	if t >= Shots.INTRO_SECONDS then
		return { eye = home.eye, look = home.look }
	end
	-- Eased overall so it leaves and lands gently.
	local u = smooth(t / Shots.INTRO_SECONDS) * Shots.INTRO_SECONDS
	local i = 1
	while i < #keys - 1 and keys[i + 1].t <= u do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local k = (u - a.t) / (b.t - a.t)
	local prev = keys[math.max(1, i - 1)]
	local next_key = keys[math.min(#keys, i + 2)]
	return {
		eye = catmull(prev.eye, a.eye, b.eye, next_key.eye, k),
		look = catmull(prev.look, a.look, b.look, next_key.look, k),
	}
end

-- Blends from a pose toward home by t of SKIP_SECONDS, for a skipped
-- flyover.
function Shots.home_in(from: Pose, home: Pose, t: number): Pose
	local k = smooth(t / Shots.SKIP_SECONDS)
	return {
		eye = from.eye + (home.eye - from.eye) * k,
		look = from.look + (home.look - from.look) * k,
	}
end

-- A slow turn round the winning dog at t seconds into the scoreboard.
function Shots.winner(t: number, dog: vector): Pose
	local a = WINNER_START + t * WINNER_TURN
	local eye = dog
		+ vector.create(math.sin(a) * WINNER_RADIUS, WINNER_HEIGHT, math.cos(a) * WINNER_RADIUS)
	return { eye = eye, look = dog + vector.create(0, 0.5, 0) }
end

return Shots
