--!strict
-- Tió de Nadal (the Christmas log, docs/rounds/tio-de-nadal.md): the
-- Catalan Christmas log in his red barretina sits in the plaça's
-- north-east corner, off the humans' loop. Through each verse of his song
-- the dogs bark to him from close by; at the verse's end ("Tió!") he
-- drops presents round him, more the more dogs sang, and every dog
-- scrambles to carry one back to her human's feet. Three minutes. Pure
-- Luau, deterministic for a given seed.
local Vec = require("./vec")

local TioRound = {
	LENGTH = 180, -- s
	-- Where he sits: five meters off the loop's north-east corner, so a
	-- dog must tow her human over to sing to him.
	AT = vector.create(25.5, 0, 11),
	SING_REACH = 2.2, -- m from him a dog's bark counts
	VERSE = 8, -- s a verse lasts; presents drop at its end
	-- A dog's barks count at most BARKS_MAX a verse, BARK_GAP s apart.
	BARKS_MAX = 4,
	BARK_GAP = 0.5, -- s
	-- Presents a verse: BASE, and one more for every PER_PRESENT barks
	-- counted, up to VERSE_MAX; never more than GROUND_MAX lying about.
	BASE = 1,
	PER_PRESENT = 3,
	VERSE_MAX = 6,
	GROUND_MAX = 12,
	-- They land SCATTER_MIN to SCATTER_MAX m from him; one in BOX_SHARE
	-- is a gift box, the rest bars of torró.
	SCATTER_MIN = 1.6, -- m
	SCATTER_MAX = 4.5, -- m
	BOX_SHARE = 0.3,
	PICK_REACH = 0.85, -- m to pick a present up
	DROP_REACH = 1.5, -- m from your human's feet to give it to him
	POINTS_TORRO = 1,
	POINTS_BOX = 3,
}

export type Kind = "torro" | "box"

export type Present = {
	id: number,
	kind: Kind,
	position: vector,
	carrier: number, -- pair index, or 0 on the ground
}

export type Given = { by: number, kind: Kind, points: number }

export type TioRound = {
	elapsed: number,
	over: boolean,
	rng: number,
	verse_t: number, -- s into the verse
	verses: number,
	next_id: number,
	presents: { Present },
	scores: { number },
	carrying: { number }, -- present id carried by pair i, or 0
	sung: { number }, -- barks pair i counted this verse
	sung_total: { number },
	last_bark: { number }, -- elapsed at pair i's last counted bark
	-- Since the host last took them.
	given: { Given },
	dropped: number, -- presents dropped at the last verse's end
	sang: { number }, -- pairs whose bark just counted
}

local function next_u(r: TioRound): number
	r.rng = (r.rng * 1664525 + 1013904223) % 4294967296
	return r.rng / 4294967296
end

function TioRound.new(pairs: number, seed: number): TioRound
	local r: TioRound = {
		elapsed = 0,
		over = false,
		rng = math.abs(math.floor(seed)) % 4294967296,
		verse_t = 0,
		verses = 0,
		next_id = 1,
		presents = {},
		scores = {},
		carrying = {},
		sung = {},
		sung_total = {},
		last_bark = {},
		given = {},
		dropped = 0,
		sang = {},
	}
	for _ = 1, pairs do
		TioRound.join(r)
	end
	return r
end

function TioRound.join(r: TioRound): number
	table.insert(r.scores, 0)
	table.insert(r.carrying, 0)
	table.insert(r.sung, 0)
	table.insert(r.sung_total, 0)
	table.insert(r.last_bark, -math.huge)
	return #r.scores
end

local function find(r: TioRound, id: number): Present?
	for _, p in r.presents do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- Pair i leaves: what it carried drops where its dog stood (at), and the
-- pairs after it move up one.
function TioRound.leave(r: TioRound, i: number, at: vector?)
	if i < 1 or i > #r.scores then
		return
	end
	local p = find(r, r.carrying[i])
	if p then
		p.carrier = 0
		p.position = at or p.position
	end
	for _, q in r.presents do
		if q.carrier > i then
			q.carrier -= 1
		end
	end
	for _, list in { r.scores, r.carrying, r.sung, r.sung_total, r.last_bark } do
		table.remove(list, i)
	end
	table.clear(r.given)
	table.clear(r.sang)
end

-- Pair i barks with its dog at dog: true when it counts toward the verse.
function TioRound.bark(r: TioRound, i: number, dog: vector): boolean
	if r.over or not r.scores[i] then
		return false
	end
	if Vec.flat_distance(dog, TioRound.AT) > TioRound.SING_REACH then
		return false
	end
	if r.sung[i] >= TioRound.BARKS_MAX or r.elapsed - r.last_bark[i] < TioRound.BARK_GAP then
		return false
	end
	r.sung[i] += 1
	r.sung_total[i] += 1
	r.last_bark[i] = r.elapsed
	table.insert(r.sang, i)
	return true
end

-- How many presents the verse sung so far would drop.
function TioRound.due(r: TioRound): number
	local barks = 0
	for _, n in r.sung do
		barks += n
	end
	if barks == 0 then
		return 0
	end
	return math.min(TioRound.VERSE_MAX, TioRound.BASE + barks // TioRound.PER_PRESENT)
end

-- The verse ends: he drops what it earned round him. fit moves a spot
-- clear of anything solid (the host's world), or leaves it be.
local function drop(r: TioRound, fit: ((p: vector) -> vector)?)
	local n = math.min(TioRound.due(r), TioRound.GROUND_MAX - #r.presents)
	r.dropped = math.max(0, n)
	for _ = 1, n do
		local a = next_u(r) * math.pi * 2
		local d = TioRound.SCATTER_MIN + (TioRound.SCATTER_MAX - TioRound.SCATTER_MIN) * next_u(r)
		local p = TioRound.AT + vector.create(math.cos(a) * d, 0, math.sin(a) * d)
		p = vector.create(math.clamp(p.x, 5, 35), 0, math.clamp(p.z, 5, 35))
		if fit then
			p = fit(p)
		end
		table.insert(r.presents, {
			id = r.next_id,
			kind = if next_u(r) < TioRound.BOX_SHARE then "box" else "torro",
			position = p,
			carrier = 0,
		})
		r.next_id += 1
	end
	for i in r.sung do
		r.sung[i] = 0
	end
end

-- One tick: dogs[i] and humans[i] are pair i's. fit as for drop.
function TioRound.step(
	r: TioRound,
	dogs: { vector },
	humans: { vector },
	dt: number,
	fit: ((p: vector) -> vector)?
)
	if r.over then
		return
	end
	r.elapsed += dt
	r.verse_t += dt
	if r.verse_t >= TioRound.VERSE then
		r.verse_t -= TioRound.VERSE
		r.verses += 1
		drop(r, fit)
	end
	for i, dog in dogs do
		local carried = find(r, r.carrying[i])
		if carried then
			carried.position = dog
			if humans[i] and Vec.flat_distance(dog, humans[i]) <= TioRound.DROP_REACH then
				local points = if carried.kind == "box"
					then TioRound.POINTS_BOX
					else TioRound.POINTS_TORRO
				r.scores[i] += points
				table.insert(r.given, { by = i, kind = carried.kind, points = points })
				table.remove(r.presents, table.find(r.presents, carried) :: number)
				r.carrying[i] = 0
			end
		else
			r.carrying[i] = 0
			local best, best_d = nil, TioRound.PICK_REACH
			for _, p in r.presents do
				if p.carrier == 0 then
					local d = Vec.flat_distance(dog, p.position)
					if d <= best_d then
						best, best_d = p, d
					end
				end
			end
			if best then
				best.carrier = i
				r.carrying[i] = best.id
			end
		end
	end
	if r.elapsed >= TioRound.LENGTH then
		r.over = true
	end
end

-- The present on the ground nearest p, or nil.
function TioRound.nearest(r: TioRound, p: vector): Present?
	local best, best_d = nil, math.huge
	for _, q in r.presents do
		if q.carrier == 0 then
			local d = Vec.flat_distance(p, q.position)
			if d < best_d then
				best, best_d = q, d
			end
		end
	end
	return best
end

return TioRound
