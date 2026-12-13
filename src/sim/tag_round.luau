--!strict
-- Tag (docs/rounds/tag.md): one pair is it; it passes on when its dog
-- touches another dog or its leash goes all the way round another human.
-- Every second not it scores a point, a wrap tag 5 more. The pair that
-- just tagged cannot be tagged back for NO_TAG_BACK seconds, and a pair
-- joining late is safe as long.
--
-- It reads a View, not a world, so either networking scheme can run it:
-- scheme A's server from its world, scheme B's from the poses it passes
-- on. Pure Luau, and deterministic for a given seed.
local DogSim = require("./dog_sim")
local RopeTuning = require("./rope_tuning")
local RopeWrap = require("./rope_wrap")
local SimWorld = require("./sim_world")
local Vec = require("./vec")

local TagRound = {
	LENGTH = 180, -- s
	NO_TAG_BACK = 3, -- s
	WRAP_BONUS = 5, -- points
	-- Collars this close touch: two body radii and a whisker.
	TOUCH = 2 * DogSim.RADIUS + 0.05, -- m
	-- A wrap: the leash sweeps this many turns round the other human, along
	-- points within WRAP_REACH of him and above his feet.
	WRAP_TURNS = 0.9,
	WRAP_REACH = 1.0, -- m
	-- Bark when it: every other human within BARK_REACH stops for BARK_STOP.
	BARK_REACH = 3.0, -- m
	BARK_STOP = 1.0, -- s
	BARK_COOLDOWN = 5.0, -- s
}

-- Where everything is, pair by pair.
export type View = {
	dogs: { vector },
	humans: { vector },
	ropes: { { vector } },
}

export type Kind = "touch" | "wrap"

export type Tag = {
	kind: Kind,
	from: number, -- the pair that tagged
	to: number, -- the pair now it
	at: number, -- seconds into the round
}

export type TagRound = {
	it: number,
	elapsed: number,
	over: boolean,
	scores: { number },
	safe: { number }, -- seconds each pair stays untaggable
	stopped: { number }, -- seconds each pair's human is stopped by a bark
	bark_cooldown: number, -- seconds until "it" can stop humans with Bark again
	tags: { Tag },
}

function TagRound.view_of(w: SimWorld.SimWorld): View
	local v: View = { dogs = {}, humans = {}, ropes = {} }
	for i, d in w.dogs do
		v.dogs[i] = d.position
		v.humans[i] = w.humans[i].position
		v.ropes[i] = w.ropes[i].points
	end
	return v
end

function TagRound.new(pairs: number, seed: number): TagRound
	local r: TagRound = {
		it = if pairs > 0 then seed % pairs + 1 else 0,
		elapsed = 0,
		over = false,
		scores = table.create(pairs, 0),
		safe = table.create(pairs, 0),
		stopped = table.create(pairs, 0),
		bark_cooldown = 0,
		tags = {},
	}
	return r
end

-- A pair joining after the start: last in line, safe for a moment.
function TagRound.join(r: TagRound)
	table.insert(r.scores, 0)
	table.insert(r.safe, TagRound.NO_TAG_BACK)
	table.insert(r.stopped, 0)
	if r.it == 0 then
		r.it = #r.scores
	end
end

-- Pair i leaves; the pairs after it move up one. If it was it, the next
-- pair in line is.
function TagRound.leave(r: TagRound, i: number)
	table.remove(r.scores, i)
	table.remove(r.safe, i)
	table.remove(r.stopped, i)
	local n = #r.scores
	if n == 0 then
		r.it = 0
	elseif r.it == i then
		r.it = (i - 1) % n + 1
	elseif r.it > i then
		r.it -= 1
	end
end

-- How pair `by` tags pair j now, if it does.
function TagRound.tagging(view: View, by: number, j: number): Kind?
	if Vec.flat_distance(view.dogs[by], view.dogs[j]) <= TagRound.TOUCH then
		return "touch"
	end
	local h = view.humans[j]
	local feet = h.y + RopeTuning.CLEARANCE + RopeTuning.FEET_GAP
	local turns = RopeWrap.about(view.ropes[by], h.x, h.z, TagRound.WRAP_REACH, feet)
	if math.abs(turns) >= TagRound.WRAP_TURNS then
		return "wrap"
	end
	return nil
end

-- Pair `by` barks: if it is it and off cooldown, every other human within
-- BARK_REACH stops for BARK_STOP seconds. Returns the pair indices stopped.
function TagRound.bark(r: TagRound, view: View, by: number): { number }
	if r.over or by ~= r.it or r.bark_cooldown > 0 then
		return {}
	end
	r.bark_cooldown = TagRound.BARK_COOLDOWN
	local hit = {}
	local dog = view.dogs[by]
	for j in r.scores do
		if j ~= by and Vec.flat_distance(dog, view.humans[j]) <= TagRound.BARK_REACH then
			r.stopped[j] = math.max(r.stopped[j], TagRound.BARK_STOP)
			table.insert(hit, j)
		end
	end
	return hit
end

function TagRound.step(r: TagRound, view: View, dt: number)
	if r.over or r.it == 0 then
		return
	end
	r.elapsed += dt
	r.bark_cooldown = math.max(0, r.bark_cooldown - dt)
	for i in r.scores do
		if i ~= r.it then
			r.scores[i] += dt
		end
		r.safe[i] = math.max(0, r.safe[i] - dt)
		r.stopped[i] = math.max(0, r.stopped[i] - dt)
	end
	local by = r.it
	for j in r.scores do
		if j ~= by and r.safe[j] <= 0 then
			local kind = TagRound.tagging(view, by, j)
			if kind then
				if kind == "wrap" then
					r.scores[by] += TagRound.WRAP_BONUS
				end
				r.it = j
				r.safe[by] = TagRound.NO_TAG_BACK
				r.bark_cooldown = 0
				local tag: Tag = { kind = kind :: Kind, from = by, to = j, at = r.elapsed }
				table.insert(r.tags, tag)
				break
			end
		end
	end
	if r.elapsed >= TagRound.LENGTH then
		r.over = true
	end
end

-- Whole points for the scoreboard.
function TagRound.points(r: TagRound, i: number): number
	return math.floor(r.scores[i] + 1e-9)
end

return TagRound
