--!strict
-- Un, dos, tres, pica paret (One, two, three, touch the wall; the Catalan
-- red light, green light; docs/rounds/pica-paret.md). La iaia stands at
-- the west wall with her back to the plaça and counts "Un, dos, tres..."
-- at a pace of her own, then "PICA PARET!" and turns round to look. Every
-- human walks a lane of his own (SimWorld.lanes) from the start line by
-- the east wall to the west wall and back, eyes on his phone. A pair
-- whose human or dog moves while she looks, on the way in, is caught: he
-- turns back for a while. A human who reaches the wall scores, then walks
-- back to the start for another go. Three minutes. Pure Luau,
-- deterministic for a given seed.
local WallRound = {
	LENGTH = 180, -- s
	-- The lanes run west along x, from START_X (west of the east tree and
	-- the lampposts) to WALL_X: a human's
	-- center there stands 1.4 m off the west wall's face.
	START_X = 27.0,
	WALL_X = 5.6,
	-- Each pair's lane, by pair index, clear of the fountain, benches,
	-- lampposts, bollards and the trees; past eight they share.
	LANE_Z = table.freeze({ 15.5, 24.5, 7.5, 32.5, 10.5, 29.8, 17.2, 22.8 }),
	-- Where la iaia stands, between the middle lanes, facing the wall.
	CALLER = vector.create(4.9, 0, 20),
	-- Her count lasts COUNT_MIN to COUNT_MAX s, its three words and the
	-- call spread evenly over it; then she looks for LOOK s. The first
	-- GRACE s of the look she is still turning round.
	COUNT_MIN = 2.4, -- s
	COUNT_MAX = 5.2, -- s
	LOOK = 2.2, -- s
	GRACE = 0.35, -- s
	-- Moving, to her: a human faster than HUMAN_STILL or a dog faster than
	-- DOG_STILL for MOVE_FOR s at a stretch. A leash settling is not moving.
	HUMAN_STILL = 0.3, -- m/s
	DOG_STILL = 0.9, -- m/s
	MOVE_FOR = 0.1, -- s
	-- Caught, a human turns back toward the start for TURN_BACK s.
	TURN_BACK = 4.0, -- s
	-- A bark makes your own human look up from his phone and stand still
	-- for BARK_STOP s, a second longer than she looks: bark too early and
	-- he walks on while she is still looking. BARK_COOL only stops a
	-- burst of barks.
	BARK_STOP = 3.2, -- s
	BARK_COOL = 1.0, -- s
	TOUCH = 5, -- points for touching the wall
	CLEAN = 2, -- more for a touch on a trip she never caught you on
}

-- Lane k from the start line to the wall: a human walks it there and back.
local function lane(z: number): { vector }
	return table.freeze({
		vector.create(WallRound.START_X, 0, z),
		vector.create(WallRound.WALL_X, 0, z),
	})
end
local lanes = {}
for _, z in WallRound.LANE_Z do
	table.insert(lanes, lane(z))
end
WallRound.LANES = table.freeze(lanes)

-- What the round needs to know of pair i this tick.
export type Seen = {
	inbound: boolean, -- heading for the wall
	touched: boolean, -- reached the wall since last tick
	human_speed: number, -- m/s
	dog_speed: number, -- m/s
}

export type WallRound = {
	elapsed: number,
	over: boolean,
	rng: number,
	looking: boolean,
	phase_t: number, -- s into the count or the look
	count_len: number, -- s the count in progress lasts
	scores: { number },
	touches: { number },
	moving_for: { number }, -- s pair i has been seen moving at a stretch
	back_for: { number }, -- s pair i's human has left turned back
	-- Set off for the wall while she looked (from the start line, or
	-- after being turned back): not judged until her next look.
	fresh: { boolean },
	clean: { boolean }, -- not caught since the last touch
	cleans: { number }, -- touches on a clean trip
	was_inbound: { boolean },
	bark_cool: { number },
	-- Since the host last took them: pairs caught and pairs that touched.
	caught: { number },
	touched: { number },
}

local function next_u(r: WallRound): number
	r.rng = (r.rng * 1664525 + 1013904223) % 4294967296
	return r.rng / 4294967296
end

local function new_count(r: WallRound)
	r.looking = false
	r.phase_t = 0
	r.count_len = WallRound.COUNT_MIN + (WallRound.COUNT_MAX - WallRound.COUNT_MIN) * next_u(r)
end

function WallRound.new(pairs: number, seed: number): WallRound
	local r: WallRound = {
		elapsed = 0,
		over = false,
		rng = math.abs(math.floor(seed)) % 4294967296,
		looking = false,
		phase_t = 0,
		count_len = WallRound.COUNT_MAX,
		scores = {},
		touches = {},
		moving_for = {},
		back_for = {},
		fresh = {},
		clean = {},
		cleans = {},
		was_inbound = {},
		bark_cool = {},
		caught = {},
		touched = {},
	}
	for _ = 1, pairs do
		WallRound.join(r)
	end
	new_count(r)
	return r
end

function WallRound.join(r: WallRound): number
	table.insert(r.scores, 0)
	table.insert(r.touches, 0)
	table.insert(r.moving_for, 0)
	table.insert(r.back_for, 0)
	table.insert(r.fresh, false)
	table.insert(r.clean, true)
	table.insert(r.cleans, 0)
	table.insert(r.was_inbound, false)
	table.insert(r.bark_cool, 0)
	return #r.scores
end

function WallRound.leave(r: WallRound, i: number)
	if i < 1 or i > #r.scores then
		return
	end
	for _, list in { r.scores, r.touches, r.moving_for, r.back_for, r.cleans, r.bark_cool } do
		table.remove(list, i)
	end
	for _, list in { r.fresh, r.clean, r.was_inbound } do
		table.remove(list, i)
	end
	table.clear(r.caught)
	table.clear(r.touched)
end

-- The lane pair i walks.
function WallRound.lane(i: number): { vector }
	return WallRound.LANES[(i - 1) % #WallRound.LANES + 1]
end

-- Which of her four words la iaia is on (1 "Un", 2 "dos", 3 "tres", 4
-- "PICA PARET!"), or 5 while she looks.
function WallRound.word(looking: boolean, phase_t: number, count_len: number): number
	if looking then
		return 5
	end
	return math.clamp(math.floor(phase_t / count_len * 4) + 1, 1, 4)
end

-- Whether she judges what she sees: looking, and turned round.
function WallRound.watching(r: WallRound): boolean
	return r.looking and r.phase_t >= WallRound.GRACE
end

-- Pair i barks: true when it makes its human stand (the host stops him).
function WallRound.bark(r: WallRound, i: number): boolean
	if r.over or not r.bark_cool[i] or r.bark_cool[i] > 0 then
		return false
	end
	r.bark_cool[i] = WallRound.BARK_COOL
	return true
end

-- One tick. seen[i] is what pair i did since the last one.
function WallRound.step(r: WallRound, seen: { Seen }, dt: number)
	if r.over then
		return
	end
	r.elapsed += dt
	r.phase_t += dt
	if r.looking and r.phase_t >= WallRound.LOOK then
		new_count(r)
		table.clear(r.fresh)
		for i in r.scores do
			r.fresh[i] = false
		end
	elseif not r.looking and r.phase_t >= r.count_len then
		r.looking = true
		r.phase_t = 0
	end
	local watching = WallRound.watching(r)
	for i, s in seen do
		r.bark_cool[i] = math.max(0, r.bark_cool[i] - dt)
		r.back_for[i] = math.max(0, r.back_for[i] - dt)
		if s.touched then
			r.touches[i] += 1
			r.scores[i] += WallRound.TOUCH
			if r.clean[i] then
				r.scores[i] += WallRound.CLEAN
				r.cleans[i] += 1
			end
			r.clean[i] = true
			table.insert(r.touched, i)
		end
		if s.inbound and not r.was_inbound[i] and r.looking then
			r.fresh[i] = true
		end
		r.was_inbound[i] = s.inbound
		local moving = s.human_speed > WallRound.HUMAN_STILL or s.dog_speed > WallRound.DOG_STILL
		r.moving_for[i] = if moving then r.moving_for[i] + dt else 0
		if
			watching
			and s.inbound
			and not r.fresh[i]
			and r.back_for[i] <= 0
			and r.moving_for[i] >= WallRound.MOVE_FOR
		then
			r.back_for[i] = WallRound.TURN_BACK
			r.clean[i] = false
			r.moving_for[i] = 0
			table.insert(r.caught, i)
		end
	end
	if r.elapsed >= WallRound.LENGTH then
		r.over = true
	end
end

return WallRound
