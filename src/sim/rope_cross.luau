--!strict
--!native
-- Leash on leash (BACKLOG item 6b, ported from PoLR 2 sim/rope_cross.gd):
-- every pair of ropes keeps their segments MIN_SEP apart so two leashes
-- catch, wind round each other and unwind without passing through. Each
-- segment pair within MEMORY_RADIUS remembers which side of the other it
-- lies on and is pushed back if a step carried it through. End points
-- belong to the dog and the hand and never move here.
local RopeSim = require("./rope_sim")
local T = require("./rope_tuning")
local Types = require("./rope_types")

type Rope = Types.Rope

local N = T.N
local SEGS = N - 1

local RopeCross = {
	MIN_SEP = 0.05, -- m between centerlines: two 18 mm tubes and a gap
	MEMORY_RADIUS = 0.15, -- m: closer than this, a segment pair keeps its side
	CATCH = 0.1, -- m: closer than this a leash counts as caught on the other
	ITERATIONS = 3,
	INTERIOR = 0.02, -- only crossings inside both segments have a meaningful side
	PARALLEL = 1e-6, -- below this two segments are near parallel
	SEGS = SEGS,
	TOUCH = 0.01, -- m: within this of MIN_SEP, two segments touch and grip
	GRIP_CAP = 0.02, -- m: max slide taken back per step
	MIN_DEN = 0.25, -- floor on sum of squared weights near a fixed end
	SPHERE_PAD = 1.0, -- m added to each rope's reach in quick apart test
	CHUNK = 4, -- segments per coarse box
}

export type RopeCross = {
	-- Per rope pair (1 <= i < j <= count, in order): side[key] is 0 none,
	-- 1 along cross normal, 2 against it.
	sides: { { number } },
	-- Segment pairs within CATCH of another leash at end of last step, per rope.
	held: { number },
	-- Segment pairs within CATCH per rope pair index k.
	pair_held: { number },
	-- Segment pairs that ended a step on the opposite side from remembered.
	slips: number,
	-- Stick-slip at a crossing; off only in tests measuring what it holds.
	grip: boolean,
	_live: { { number } },
	_alo: { vector },
	_ahi: { vector },
	_blo: { vector },
	_bhi: { vector },
	_aclo: { vector },
	_achi: { vector },
	_bclo: { vector },
	_bchi: { vector },
}

local function lerp3(a: vector, b: vector, t: number): vector
	return a + (b - a) * t
end

local function vmin(a: vector, b: vector): vector
	return vector.create(math.min(a.x, b.x), math.min(a.y, b.y), math.min(a.z, b.z))
end

local function vmax(a: vector, b: vector): vector
	return vector.create(math.max(a.x, b.x), math.max(a.y, b.y), math.max(a.z, b.z))
end

local function meet(alo: vector, ahi: vector, blo: vector, bhi: vector): boolean
	return not (
		ahi.x < blo.x
		or alo.x > bhi.x
		or ahi.z < blo.z
		or alo.z > bhi.z
		or ahi.y < blo.y
		or alo.y > bhi.y
	)
end

-- Parameters (u on a0-a1, v on b0-b1, each in [0, 1]) of the closest points
-- of two segments.
function RopeCross.closest(a0: vector, a1: vector, b0: vector, b1: vector): (number, number)
	local da = a1 - a0
	local db = b1 - b0
	local r = a0 - b0
	local aa = vector.dot(da, da)
	local bb = vector.dot(db, db)
	local f = vector.dot(db, r)
	if aa < 1e-12 and bb < 1e-12 then
		return 0, 0
	end
	if aa < 1e-12 then
		return 0, math.clamp(f / bb, 0, 1)
	end
	local c = vector.dot(da, r)
	if bb < 1e-12 then
		return math.clamp(-c / aa, 0, 1), 0
	end
	local ab = vector.dot(da, db)
	local den = aa * bb - ab * ab
	local u = if den > 1e-12 then math.clamp((ab * f - c * bb) / den, 0, 1) else 0
	local v = (ab * u + f) / bb
	if v < 0 then
		v = 0
		u = math.clamp(-c / aa, 0, 1)
	elseif v > 1 then
		v = 1
		u = math.clamp((ab - c) / aa, 0, 1)
	end
	return u, v
end

-- How much of a crossing's slide along both leashes it keeps: the tauter
-- leash rules, and a leash in free slip or a whirl does not grip.
function RopeCross.slip_of(stretch_a: number, stretch_b: number, free: boolean): number
	if free then
		return 1
	end
	return RopeSim.pole_slip(math.max(stretch_a, stretch_b))
end

local function push_points(
	pa: { vector },
	pb: { vector },
	s: number,
	t: number,
	u: number,
	v: number,
	move: vector
)
	local w_a0 = if s == 1 then 0 else 1 - u
	local w_a1 = if s + 1 == N then 0 else u
	local w_b0 = if t == 1 then 0 else 1 - v
	local w_b1 = if t + 1 == N then 0 else v
	local den = w_a0 * w_a0 + w_a1 * w_a1 + w_b0 * w_b0 + w_b1 * w_b1
	if den < 1e-9 then
		return
	end
	local l = move / math.max(den, RopeCross.MIN_DEN)
	pa[s] += l * w_a0
	pa[s + 1] += l * w_a1
	pb[t] -= l * w_b0
	pb[t + 1] -= l * w_b1
end

local function grip_pair(a: Rope, b: Rope, key: number, hold: number)
	local s = (key - 1) // SEGS + 1
	local t = (key - 1) % SEGS + 1
	local pa = a.points
	local pb = b.points
	local u, v = RopeCross.closest(pa[s], pa[s + 1], pb[t], pb[t + 1])
	local d = lerp3(pa[s], pa[s + 1], u) - lerp3(pb[t], pb[t + 1], v)
	local dist = vector.magnitude(d)
	if dist < 1e-9 then
		return
	end
	local n = d / dist
	local va = lerp3(pa[s] - a.prev[s], pa[s + 1] - a.prev[s + 1], u)
	local vb = lerp3(pb[t] - b.prev[t], pb[t + 1] - b.prev[t + 1], v)
	local rel = va - vb
	local move = -(rel - n * vector.dot(n, rel)) * hold
	local m2 = vector.dot(move, move)
	if m2 > RopeCross.GRIP_CAP * RopeCross.GRIP_CAP then
		move = move * (RopeCross.GRIP_CAP / math.sqrt(m2))
	end
	local w_a0 = if s == 1 or a.touch[s] > 0 then 0 else 1 - u
	local w_a1 = if s + 1 == N or a.touch[s + 1] > 0 then 0 else u
	local w_b0 = if t == 1 or b.touch[t] > 0 then 0 else 1 - v
	local w_b1 = if t + 1 == N or b.touch[t + 1] > 0 then 0 else v
	local den = w_a0 * w_a0 + w_a1 * w_a1 + w_b0 * w_b0 + w_b1 * w_b1
	if den < 1e-9 then
		return
	end
	local l = move / math.max(den, RopeCross.MIN_DEN)
	pa[s] += l * w_a0
	pa[s + 1] += l * w_a1
	pb[t] -= l * w_b0
	pb[t + 1] -= l * w_b1
end

local function apart(a: Rope, b: Rope): boolean
	local ca = (a.points[1] + a.points[N]) * 0.5
	local cb = (b.points[1] + b.points[N]) * 0.5
	local reach = (a.length + b.length) * 0.5 + RopeCross.SPHERE_PAD + RopeCross.MEMORY_RADIUS
	local d = ca - cb
	return vector.dot(d, d) > reach * reach
end

local function boxes(p: { vector }, lo: { vector }, hi: { vector }, pad: number, c: number)
	local grow = vector.create(pad, pad, pad)
	local first = (c - 1) * RopeCross.CHUNK + 1
	local last = math.min(c * RopeCross.CHUNK, SEGS)
	for t = first, last do
		lo[t] = vmin(p[t], p[t + 1]) - grow
		hi[t] = vmax(p[t], p[t + 1]) + grow
	end
end

local function chunk_boxes(p: { vector }, clo: { vector }, chi: { vector }, pad: number)
	local grow = vector.create(pad, pad, pad)
	for c = 1, #clo do
		local first = (c - 1) * RopeCross.CHUNK + 1
		local last = math.min(c * RopeCross.CHUNK, SEGS) + 1
		local l = p[first]
		local h = l
		for t = first + 1, last do
			l = vmin(l, p[t])
			h = vmax(h, p[t])
		end
		clo[c] = l - grow
		chi[c] = h + grow
	end
end

local function candidates(rc: RopeCross, pa: { vector }, pb: { vector }): { number }
	local out = {}
	chunk_boxes(pa, rc._aclo, rc._achi, RopeCross.MEMORY_RADIUS)
	chunk_boxes(pb, rc._bclo, rc._bchi, 0)
	local a_done = 0
	local b_done = 0
	for ca = 1, #rc._aclo do
		for cb = 1, #rc._bclo do
			if not meet(rc._aclo[ca], rc._achi[ca], rc._bclo[cb], rc._bchi[cb]) then
				continue
			end
			local ma = bit32.lshift(1, ca - 1)
			if bit32.band(a_done, ma) == 0 then
				boxes(pa, rc._alo, rc._ahi, RopeCross.MEMORY_RADIUS, ca)
				a_done = bit32.bor(a_done, ma)
			end
			local mb = bit32.lshift(1, cb - 1)
			if bit32.band(b_done, mb) == 0 then
				boxes(pb, rc._blo, rc._bhi, 0, cb)
				b_done = bit32.bor(b_done, mb)
			end
			local s_start = (ca - 1) * RopeCross.CHUNK + 1
			local s_end = math.min(ca * RopeCross.CHUNK, SEGS)
			local t_start = (cb - 1) * RopeCross.CHUNK + 1
			local t_end = math.min(cb * RopeCross.CHUNK, SEGS)
			for s = s_start, s_end do
				local lo = rc._alo[s]
				local hi = rc._ahi[s]
				local row = (s - 1) * SEGS
				for t = t_start, t_end do
					local blo = rc._blo[t]
					local bhi = rc._bhi[t]
					if
						hi.x >= blo.x
						and lo.x <= bhi.x
						and hi.z >= blo.z
						and lo.z <= bhi.z
						and hi.y >= blo.y
						and lo.y <= bhi.y
					then
						table.insert(out, row + t)
					end
				end
			end
		end
	end
	return out
end

local function hold_pair(
	rc: RopeCross,
	pa: { vector },
	pb: { vector },
	key: number,
	side: { number }
): number
	local s = (key - 1) // SEGS + 1
	local t = (key - 1) % SEGS + 1
	local a0, a1 = pa[s], pa[s + 1]
	local b0, b1 = pb[t], pb[t + 1]
	local u, v = RopeCross.closest(a0, a1, b0, b1)
	local p = lerp3(a0, a1, u)
	local q = lerp3(b0, b1, v)
	local d = p - q
	local dist = vector.magnitude(d)
	if dist >= RopeCross.MEMORY_RADIUS then
		side[key] = 0
		return 0
	end
	local n = vector.cross(a1 - a0, b1 - b0)
	local inside = u > RopeCross.INTERIOR
		and u < 1 - RopeCross.INTERIOR
		and v > RopeCross.INTERIOR
		and v < 1 - RopeCross.INTERIOR
	local n2 = vector.dot(n, n)
	local has_n = n2 > RopeCross.PARALLEL and inside
	local dir = vector.zero
	local gap = 0
	if has_n then
		n = n / math.sqrt(n2)
		local now = vector.dot(d, n)
		local was = side[key]
		if was ~= 0 then
			local want = if was == 1 then 1 else -1
			if now * want < RopeCross.MIN_SEP then
				dir = n * want
				gap = RopeCross.MIN_SEP - now * want
			end
		end
	end
	if gap <= 0 and dist < RopeCross.MIN_SEP then
		if dist > 1e-9 then
			dir = d / dist
		elseif has_n then
			dir = n
		else
			dir = vector.create(0, 1, 0)
		end
		gap = RopeCross.MIN_SEP - dist
	end
	if gap > 0 then
		push_points(pa, pb, s, t, u, v, dir * gap)
	end
	if has_n then
		local after = vector.dot(lerp3(pa[s], pa[s + 1], u) - lerp3(pb[t], pb[t + 1], v), n)
		local now_side = if after >= 0 then 1 else 2
		if side[key] ~= 0 and side[key] ~= now_side then
			rc.slips += 1
		end
		side[key] = now_side
	else
		side[key] = 0
	end
	if gap > 0 then
		return 3
	end
	if dist < RopeCross.MIN_SEP + RopeCross.TOUCH then
		return 2
	end
	return if dist < RopeCross.CATCH then 1 else 0
end

local function step_pair(rc: RopeCross, a: Rope, b: Rope, k: number, ia: number, ib: number)
	local pa = a.points
	local pb = b.points
	local side = rc.sides[k]
	local near: { number } = if apart(a, b) then {} else candidates(rc, pa, pb)
	local kept = table.create(#near, 0)
	for c = 1, #near do
		kept[c] = side[near[c]]
	end
	for _, key in rc._live[k] do
		side[key] = 0
	end
	for c = 1, #near do
		side[near[c]] = kept[c]
	end
	if #near == 0 then
		rc._live[k] = {}
		rc.pair_held[k] = 0
		return
	end
	local close = 0
	local touching: { number } = {}
	for _ = 1, RopeCross.ITERATIONS do
		local moved = false
		close = 0
		table.clear(touching)
		for _, key in near do
			local r = hold_pair(rc, pa, pb, key, side)
			close += math.min(r, 1)
			moved = moved or r == 3
			if r >= 2 then
				table.insert(touching, key)
			end
		end
		if not moved then
			break
		end
	end
	rc.pair_held[k] = close
	rc.held[ia] += close
	rc.held[ib] += close
	local free = a.whirl or b.whirl or a.free_slip > 0 or b.free_slip > 0
	local slip = if rc.grip then RopeCross.slip_of(a.stretch, b.stretch, free) else 1
	if slip < 1 then
		for _, key in touching do
			grip_pair(a, b, key, 1 - slip)
		end
	end
	local live = {}
	for _, key in near do
		if side[key] ~= 0 then
			table.insert(live, key)
		end
	end
	rc._live[k] = live
end

function RopeCross.new(ropes: number): RopeCross
	local pairs = ropes * (ropes - 1) // 2
	local sides: { { number } } = table.create(pairs)
	local live: { { number } } = table.create(pairs)
	for k = 1, pairs do
		sides[k] = table.create(SEGS * SEGS, 0)
		live[k] = {}
	end
	local chunks = (SEGS + RopeCross.CHUNK - 1) // RopeCross.CHUNK
	return {
		sides = sides,
		held = table.create(ropes, 0),
		pair_held = table.create(pairs, 0),
		slips = 0,
		grip = true,
		_live = live,
		_alo = table.create(SEGS, vector.zero),
		_ahi = table.create(SEGS, vector.zero),
		_blo = table.create(SEGS, vector.zero),
		_bhi = table.create(SEGS, vector.zero),
		_aclo = table.create(chunks, vector.zero),
		_achi = table.create(chunks, vector.zero),
		_bclo = table.create(chunks, vector.zero),
		_bchi = table.create(chunks, vector.zero),
	}
end

function RopeCross.step(rc: RopeCross, ropes: { Rope })
	for i = 1, #rc.held do
		rc.held[i] = 0
	end
	local k = 1
	for i = 1, #ropes do
		for j = i + 1, #ropes do
			step_pair(rc, ropes[i], ropes[j], k, i, j)
			k += 1
		end
	end
	for i = 1, #ropes do
		ropes[i].crossing = rc.held[i]
	end
end

-- Number of distinct other ropes currently crossed with rope i.
function RopeCross.crossed_with(rc: RopeCross, n_ropes: number, i: number): number
	local count = 0
	local k = 1
	for a = 1, n_ropes do
		for b = a + 1, n_ropes do
			if (a == i or b == i) and (rc.pair_held[k] or 0) > 0 then
				count += 1
			end
			k += 1
		end
	end
	return count
end

-- Sparse: per pair of ropes "<I2" how many segment pairs have a side, then
-- "<I2B" index and side for each, in index order. Nearly all are 0, and
-- the dense table cost 529 bytes per pair of ropes in every snapshot.
function RopeCross.state(rc: RopeCross): string
	local parts = {}
	for _, s in rc.sides do
		local row = {}
		for idx, v in s do
			if v ~= 0 then
				table.insert(row, string.pack("<I2B", idx, v))
			end
		end
		table.insert(parts, string.pack("<I2", #row))
		table.insert(parts, table.concat(row))
	end
	for _, h in rc.held do
		table.insert(parts, string.pack("<i4", h))
	end
	for _, ph in rc.pair_held do
		table.insert(parts, string.pack("<i4", ph))
	end
	return table.concat(parts)
end

function RopeCross.load(rc: RopeCross, data: string, pos: number): number
	for k, s in rc.sides do
		for idx in s do
			s[idx] = 0
		end
		local live = {}
		local n, at = string.unpack("<I2", data, pos)
		pos = at
		for _ = 1, n do
			local idx, v, after = string.unpack("<I2B", data, pos)
			pos = after
			s[idx] = v
			table.insert(live, idx)
		end
		rc._live[k] = live
	end
	for i = 1, #rc.held do
		local h, after = string.unpack("<i4", data, pos)
		rc.held[i] = h
		pos = after
	end
	for k = 1, #rc.pair_held do
		local ph, after = string.unpack("<i4", data, pos)
		rc.pair_held[k] = ph
		pos = after
	end
	return pos
end

return RopeCross
