--!strict
-- La volta (The loop, docs/rounds/the-loop.md): every human walks the
-- plaça's loop the same way round, unaware it is a race, and the dogs tow
-- them. A human answers a steady pull by stepping out (SimWorld.eager);
-- pulled too hard for too long, he stops for the leash conversation and
-- loses the time. Three laps from wherever each pair stands when the
-- round starts (a staggered start, as on a running track), or four
-- minutes. Scored by finishing place, plus a point a quarter lap. Pure Luau.
local LoopRound = {
	LENGTH = 240, -- s
	-- After the winner is in, the rest get this long to finish.
	CLOSE = 30, -- s
	LAPS = 3,
	-- The loop every human walks (SimWorld.walk): the plaça's usual one,
	-- round the fountain, the same way round for every seat. A lap is 36 m.
	COURSE = table.freeze({
		vector.create(15, 0, 16),
		vector.create(25, 0, 16),
		vector.create(25, 0, 24),
		vector.create(15, 0, 24),
	}),
	-- Most a human steps out for a pull: at the edge of his patience he
	-- walks this much faster than at heel (SimWorld.pace).
	EAGER = 0.75,
	-- Progress counts at most this far a tick: a human flung across the
	-- loop's middle by a whirl lands nearer another side, and the nearest
	-- point of the loop would jump with him.
	MOST_A_TICK = 0.5, -- m
	-- Points: by finishing place, then one for each quarter lap walked.
	PLACES = table.freeze({ 10, 7, 5, 3, 2, 1 }),
	QUARTER = 9, -- m
	-- "Come on!": a bark hurries your human for HURRY s (HumanSim.hurry),
	-- once every HURRY_COOL s.
	HURRY = 1.6, -- s
	HURRY_COOL = 5.0, -- s
}

export type Finish = { pair: number, place: number, at: number }

export type LoopRound = {
	elapsed: number,
	over: boolean,
	-- Per pair: meters walked round the loop since the round began (or
	-- since the pair joined), where on the loop they were last tick, and
	-- the place they finished in (0 while racing).
	walked: { number },
	last_at: { number },
	place: { number },
	-- Every finish in order, for the message (pair as it was then).
	finishes: { Finish },
	finished: number,
	-- When the winner came in, or nil.
	first_in: number?,
	-- Each pair's points (LoopRound.points), kept up each tick: the party
	-- reads every round's scores alike.
	scores: { number },
	last_hurry: { number }, -- elapsed at pair i's last "Come on!"
}

-- The loop's total length, m.
function LoopRound.lap(): number
	local c = LoopRound.COURSE
	local total = 0
	for k = 1, #c do
		local a, b = c[k], c[k % #c + 1]
		total += math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
	end
	return total
end

local LAP = LoopRound.lap()

-- How far round the loop from its first corner the point of the loop
-- nearest p is, in [0, lap).
function LoopRound.at(p: vector): number
	local c = LoopRound.COURSE
	local best, where, run = math.huge, 0, 0
	for k = 1, #c do
		local a, b = c[k], c[k % #c + 1]
		local dx, dz = b.x - a.x, b.z - a.z
		local len = math.sqrt(dx * dx + dz * dz)
		local t = math.clamp(((p.x - a.x) * dx + (p.z - a.z) * dz) / (len * len), 0, 1)
		local qx, qz = a.x + dx * t - p.x, a.z + dz * t - p.z
		local d = qx * qx + qz * qz
		if d < best then
			best, where = d, run + len * t
		end
		run += len
	end
	return where % LAP
end

-- The point of the loop s m round from its first corner, and the way the
-- loop runs there.
function LoopRound.point(s: number): (vector, vector)
	local c = LoopRound.COURSE
	s %= LAP
	for k = 1, #c do
		local a, b = c[k], c[k % #c + 1]
		local d = b - a
		local len = vector.magnitude(d)
		if s <= len or k == #c then
			local dir = d / len
			return a + dir * math.min(s, len), dir
		end
		s -= len
	end
	return c[1], vector.create(1, 0, 0)
end

-- Meters the race is long.
function LoopRound.distance(): number
	return LAP * LoopRound.LAPS
end

function LoopRound.new(pairs: number): LoopRound
	local r: LoopRound = {
		elapsed = 0,
		over = false,
		walked = {},
		last_at = {},
		place = {},
		finishes = {},
		finished = 0,
		first_in = nil,
		scores = {},
		last_hurry = {},
	}
	for _ = 1, pairs do
		LoopRound.join(r)
	end
	return r
end

-- A new pair, at the end; it starts from wherever its human first stands.
function LoopRound.join(r: LoopRound): number
	table.insert(r.walked, 0)
	table.insert(r.last_at, -1)
	table.insert(r.place, 0)
	table.insert(r.scores, 0)
	table.insert(r.last_hurry, -math.huge)
	return #r.walked
end

-- Pair i leaves; the pairs after it move up one. Places already given
-- stand.
function LoopRound.leave(r: LoopRound, i: number)
	if i < 1 or i > #r.walked then
		return
	end
	table.remove(r.walked, i)
	table.remove(r.last_at, i)
	table.remove(r.place, i)
	table.remove(r.scores, i)
	table.remove(r.last_hurry, i)
end

-- Pair i barks "Come on!": true when it hurries the human (racing, and
-- HURRY_COOL s since the last).
function LoopRound.hurry(r: LoopRound, i: number): boolean
	if r.over or r.place[i] ~= 0 or r.elapsed - r.last_hurry[i] < LoopRound.HURRY_COOL then
		return false
	end
	r.last_hurry[i] = r.elapsed
	return true
end

-- One tick: humans[i] is pair i's human position. Counts the meters each
-- walked round the loop, forward or back, and finishes them in order.
function LoopRound.step(r: LoopRound, humans: { vector }, dt: number)
	if r.over then
		return
	end
	r.elapsed += dt
	local goal = LoopRound.distance()
	local racing = 0
	for i, p in humans do
		if r.place[i] == 0 then
			local now = LoopRound.at(p)
			if r.last_at[i] >= 0 then
				local d = now - r.last_at[i]
				-- The short way round: past the first corner wraps.
				if d > LAP / 2 then
					d -= LAP
				elseif d < -LAP / 2 then
					d += LAP
				end
				r.walked[i] += math.clamp(d, -LoopRound.MOST_A_TICK, LoopRound.MOST_A_TICK)
			end
			r.last_at[i] = now
			if r.walked[i] >= goal then
				r.walked[i] = goal
				r.finished += 1
				r.place[i] = r.finished
				r.first_in = r.first_in or r.elapsed
				table.insert(r.finishes, { pair = i, place = r.finished, at = r.elapsed })
			else
				racing += 1
			end
		end
	end
	for i in r.walked do
		r.scores[i] = LoopRound.points(r, i)
	end
	local closed = r.first_in ~= nil and r.elapsed >= (r.first_in :: number) + LoopRound.CLOSE
	if r.elapsed >= LoopRound.LENGTH or closed or (racing == 0 and r.finished > 0) then
		r.over = true
	end
end

-- Pair i's place in the race now: finished pairs by place, then the rest
-- by meters walked, most first.
function LoopRound.standing(r: LoopRound, i: number): number
	local function ahead(j: number): boolean
		local pj, pi = r.place[j], r.place[i]
		if pj > 0 or pi > 0 then
			return pj > 0 and (pi == 0 or pj < pi)
		end
		return r.walked[j] > r.walked[i] or (r.walked[j] == r.walked[i] and j < i)
	end
	local n = 1
	for j = 1, #r.walked do
		if j ~= i and ahead(j) then
			n += 1
		end
	end
	return n
end

function LoopRound.points(r: LoopRound, i: number): number
	local quarters = math.floor(math.max(0, r.walked[i]) / LoopRound.QUARTER)
	local place = r.place[i]
	local bonus = if place > 0 then LoopRound.PLACES[place] or 0 else 0
	return quarters + bonus
end

-- The pair in first place, or 0 with no one in the race.
function LoopRound.leader(r: LoopRound): number
	for i = 1, #r.walked do
		if LoopRound.standing(r, i) == 1 then
			return i
		end
	end
	return 0
end

return LoopRound
