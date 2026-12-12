--!strict
--!native
-- The solids the rope touches, flattened once per layout from their kind
-- records: poles it wraps, boxes it snags on or slides past, bars it drapes
-- over or hooks under, each with the height it stands to, and the ground
-- slabs that give the rope its floor. Obstacle ids are 1-based; 0 is none.
-- Footprints are 2D vectors (x, z) (geom2). Ported from PoLR 2
-- sim/rope_obstacles.gd.
local Geom2 = require("./geom2")
local SimMath = require("./sim_math")
local Solid = require("./solid")
local T = require("./rope_tuning")

local v2 = Geom2.v2
local INF = math.huge
local CAP_K = T.PUSH_CAP_K
local CAP_ADD = T.PUSH_CAP_ADD
-- Meters of slack on push_pole_segments' quick reject, far beyond rounding.
local NEAR_SLACK = 0.001

local Grip = table.freeze({ POLE = 1, SNAG = 2, SLIP = 3 })
local Shape = table.freeze({ POLE = 1, BOX = 2, BAR = 3 })

export type RopeObstacles = {
	grip: { number },
	shape: { number },
	center: { vector },
	-- Poles: the radius. Bars: their cross-section radius. Boxes: unused.
	radius: { number },
	-- Half extents along local x and z.
	half: { vector },
	cos_yaw: { number },
	sin_yaw: { number },
	-- Radius of a circle round the whole footprint.
	reach: { number },
	-- Half size of the footprint's axis-aligned bounding box, for the broadphase.
	extent: { vector },
	top: { number },
	bottom: { number },
	ground_center: { vector },
	ground_half: { vector },
	ground_cos: { number },
	ground_sin: { number },
	ground_top: { number },
	ground_extent: { vector },
}

local RopeObstacles = {
	Grip = Grip,
	Shape = Shape,
}

local function aabb(s: Solid.Solid, c: number, n: number): vector
	return v2(c * s.half.x + n * s.half.z, n * s.half.x + c * s.half.z)
end

function RopeObstacles.from_solids(solids: { Solid.Solid }): RopeObstacles
	local o: RopeObstacles = {
		grip = {},
		shape = {},
		center = {},
		radius = {},
		half = {},
		cos_yaw = {},
		sin_yaw = {},
		reach = {},
		extent = {},
		top = {},
		bottom = {},
		ground_center = {},
		ground_half = {},
		ground_cos = {},
		ground_sin = {},
		ground_top = {},
		ground_extent = {},
	}
	for _, s in solids do
		local k = s.kind
		if k.shape == "ground" then
			table.insert(o.ground_center, v2(s.center.x, s.center.z))
			table.insert(o.ground_half, v2(s.half.x, s.half.z))
			table.insert(o.ground_cos, s.cos_yaw)
			table.insert(o.ground_sin, s.sin_yaw)
			table.insert(o.ground_top, Solid.top(s))
			table.insert(o.ground_extent, aabb(s, math.abs(s.cos_yaw), math.abs(s.sin_yaw)))
			continue
		end
		local g = 0
		local sh = 0
		if k.shape == "pole" and k.rope == "wrap" then
			g, sh = Grip.POLE, Shape.POLE
		elseif k.shape == "box" and k.rope == "snag" then
			g, sh = Grip.SNAG, Shape.BOX
		elseif k.shape == "box" and k.rope == "slip" then
			g, sh = Grip.SLIP, Shape.BOX
		elseif k.shape == "bar" and k.rope ~= "none" then
			sh = Shape.BAR
			g = if k.rope == "wrap"
				then Grip.POLE
				elseif k.rope == "snag" then Grip.SNAG
				else Grip.SLIP
		end
		if g == 0 then
			continue
		end
		local r = Solid.radius(s)
		table.insert(o.grip, g)
		table.insert(o.shape, sh)
		table.insert(o.center, v2(s.center.x, s.center.z))
		table.insert(o.radius, r)
		table.insert(o.half, v2(s.half.x, s.half.z))
		table.insert(o.cos_yaw, s.cos_yaw)
		table.insert(o.sin_yaw, s.sin_yaw)
		table.insert(o.top, Solid.top(s))
		table.insert(o.bottom, Solid.bottom(s))
		if sh == Shape.POLE then
			table.insert(o.reach, r)
			table.insert(o.extent, v2(r, r))
		else
			if sh == Shape.BAR then
				table.insert(o.reach, s.half.x + r)
			else
				table.insert(o.reach, math.sqrt(s.half.x * s.half.x + s.half.z * s.half.z))
			end
			table.insert(o.extent, aabb(s, math.abs(s.cos_yaw), math.abs(s.sin_yaw)))
		end
	end
	return o
end

function RopeObstacles.size(o: RopeObstacles): number
	return #o.grip
end

function RopeObstacles.is_pole(o: RopeObstacles, i: number): boolean
	return o.shape[i] == Shape.POLE
end

function RopeObstacles.is_bar(o: RopeObstacles, i: number): boolean
	return o.shape[i] == Shape.BAR
end

-- p in obstacle i's frame: x along its yawed x axis, y along local z.
local function to_local(o: RopeObstacles, i: number, p: vector): vector
	local d = p - o.center[i]
	local c = o.cos_yaw[i]
	local s = o.sin_yaw[i]
	return v2(d.x * c - d.y * s, d.x * s + d.y * c)
end

local function to_world(o: RopeObstacles, i: number, l: vector): vector
	local c = o.cos_yaw[i]
	local s = o.sin_yaw[i]
	return o.center[i] + v2(l.x * c + l.y * s, -l.x * s + l.y * c)
end

-- Into out: the obstacles whose footprint comes within pad of the box lo-hi.
function RopeObstacles.near_into(
	o: RopeObstacles,
	lo: vector,
	hi: vector,
	pad: number,
	out: { number }
)
	table.clear(out)
	for i = 1, #o.grip do
		local c = o.center[i]
		local e = o.extent[i]
		if
			c.x + e.x + pad >= lo.x
			and c.x - e.x - pad <= hi.x
			and c.y + e.y + pad >= lo.y
			and c.y - e.y - pad <= hi.y
		then
			table.insert(out, i)
		end
	end
end

-- Into out: the ground slabs whose footprint comes within pad of lo-hi.
function RopeObstacles.near_ground_into(
	o: RopeObstacles,
	lo: vector,
	hi: vector,
	pad: number,
	out: { number }
)
	table.clear(out)
	for i = 1, #o.ground_top do
		local c = o.ground_center[i]
		local e = o.ground_extent[i]
		if
			c.x + e.x + pad >= lo.x
			and c.x - e.x - pad <= hi.x
			and c.y + e.y + pad >= lo.y
			and c.y - e.y - pad <= hi.y
		then
			table.insert(out, i)
		end
	end
end

-- The highest top of the given ground slabs under p, or FLOOR.
function RopeObstacles.floor_at(o: RopeObstacles, slabs: { number }, p: vector): number
	local best = -INF
	for _, i in slabs do
		local t = o.ground_top[i]
		if t <= best then
			continue
		end
		local d = p - o.ground_center[i]
		local c = o.ground_cos[i]
		local n = o.ground_sin[i]
		local h = o.ground_half[i]
		if math.abs(d.x * c - d.y * n) <= h.x and math.abs(d.x * n + d.y * c) <= h.y then
			best = t
		end
	end
	return if best > -INF then best else T.FLOOR
end

-- floor_at under each interior point, plus clear, into out.
function RopeObstacles.floors_into(
	o: RopeObstacles,
	slabs: { number },
	points: { vector },
	clear: number,
	out: { number }
)
	local n = #points
	if #slabs == 0 then
		for i = 2, n - 1 do
			out[i] = T.FLOOR + clear
		end
		return
	end
	for i = 2, n - 1 do
		local p = points[i]
		out[i] = RopeObstacles.floor_at(o, slabs, v2(p.x, p.z)) + clear
	end
end

-- Distance from p to the obstacle's surface on XZ; negative inside it.
function RopeObstacles.distance(o: RopeObstacles, i: number, p: vector): number
	if o.shape[i] == Shape.POLE then
		return vector.magnitude(p - o.center[i]) - o.radius[i]
	end
	local l = to_local(o, i, p)
	local h = o.half[i]
	if o.shape[i] == Shape.BAR then
		local cx = math.clamp(l.x, -h.x, h.x)
		return vector.magnitude(v2(l.x - cx, l.y)) - o.radius[i]
	end
	local qx = math.abs(l.x) - h.x
	local qy = math.abs(l.y) - h.y
	local outside = vector.magnitude(v2(math.max(qx, 0), math.max(qy, 0)))
	return outside + math.min(math.max(qx, qy), 0)
end

-- Distance from the segment a-b to the obstacle's surface on XZ (0 when cut).
function RopeObstacles.segment_distance(o: RopeObstacles, i: number, a: vector, b: vector): number
	local closest = Geom2.closest_on_segment
	if o.shape[i] == Shape.POLE then
		local c = o.center[i]
		local on = closest(c, a, b)
		return math.max(vector.magnitude(on - c) - o.radius[i], 0)
	end
	local la = to_local(o, i, a)
	local lb = to_local(o, i, b)
	local h = o.half[i]
	if o.shape[i] == Shape.BAR then
		local ea = v2(-h.x, 0)
		local eb = v2(h.x, 0)
		if Geom2.segments_cross(la, lb, ea, eb) then
			return 0
		end
		local best = math.min(
			vector.magnitude(la - closest(la, ea, eb)),
			vector.magnitude(lb - closest(lb, ea, eb))
		)
		best = math.min(best, vector.magnitude(ea - closest(ea, la, lb)))
		best = math.min(best, vector.magnitude(eb - closest(eb, la, lb)))
		return math.max(best - o.radius[i], 0)
	end
	local corners = { h, v2(-h.x, h.y), -h, v2(h.x, -h.y) }
	for k = 1, 4 do
		if Geom2.segments_cross(la, lb, corners[k], corners[k % 4 + 1]) then
			return 0
		end
	end
	local best = math.min(
		math.max(RopeObstacles.distance(o, i, a), 0),
		math.max(RopeObstacles.distance(o, i, b), 0)
	)
	for _, c in corners do
		best = math.min(best, vector.magnitude(c - closest(c, la, lb)))
	end
	return best
end

-- 3D point pushed out of horizontal bar i (a lying capsule along local x) to
-- radius + clear, or p unchanged if already clear.
function RopeObstacles.push_bar_point(o: RopeObstacles, i: number, p: vector, clear: number): vector
	local bar_y = (o.top[i] + o.bottom[i]) * 0.5
	local want = o.radius[i] + clear
	local dy = p.y - bar_y
	if math.abs(dy) >= want then
		return p
	end
	local l = to_local(o, i, v2(p.x, p.z))
	local hl = o.half[i].x
	if math.abs(l.x) >= hl + want or math.abs(l.y) >= want then
		return p
	end
	local clx = math.clamp(l.x, -hl, hl)
	local dx = l.x - clx
	local d2 = dx * dx + dy * dy + l.y * l.y
	if d2 >= want * want then
		return p
	end
	local span = math.sqrt(d2)
	local nlx = clx
	local ndy = want
	local nlz = 0
	if span > 1e-5 then
		local sc = want / span
		nlx = clx + dx * sc
		ndy = dy * sc
		nlz = l.y * sc
	end
	local w = to_world(o, i, v2(nlx, nlz))
	return vector.create(w.x, bar_y + ndy, w.y)
end

-- p moved out to r from a pole's axis at c when it lies inside it below its
-- top: a short segment's side push can shove an end into the pole it keeps
-- the segment off.
function RopeObstacles.outside_pole(p: vector, c: vector, r: number, top_y: number): vector
	if p.y >= top_y then
		return p
	end
	local d = v2(p.x - c.x, p.z - c.y)
	local span = vector.magnitude(d)
	if span >= r then
		return p
	end
	local out = c + (if span > 1e-5 then d / span else v2(1, 0)) * r
	return vector.create(out.x, p.y, out.y)
end

local outside_pole = RopeObstacles.outside_pole

-- Side memory for poles: each segment that crosses a near pole below its top
-- is pushed back to the side it was on last step (unless lock is off).
function RopeObstacles.push_pole_segments(
	_o: RopeObstacles,
	points: { vector },
	last: { vector },
	touch: { number },
	pole_ids: { number },
	pole_c: { vector },
	pole_r: { number },
	pole_top: { number },
	lock: boolean
)
	local n = #points
	local np = #pole_ids
	local b = points[1]
	for i = 1, n - 1 do
		local a = b
		b = points[i + 1]
		local ex = b.x - a.x
		local ez = b.z - a.z
		-- At least the segment's length, without its square root.
		local span_max = math.abs(ex) + math.abs(ez)
		for k = 1, np do
			local c = pole_c[k]
			local min_d = pole_r[k]
			local limit = min_d + 2 * span_max + NEAR_SLACK
			if math.abs(c.x - a.x) > limit or math.abs(c.y - a.z) > limit then
				continue
			end
			local span = math.sqrt(ex * ex + ez * ez)
			if span < 1e-5 then
				continue
			end
			local nx = -ez / span
			local nz = ex / span
			local rx = c.x - a.x
			local rz = c.y - a.z
			local t = (rx * ex + rz * ez) / (span * span)
			if t <= 0 or t >= 1 then
				continue
			end
			if a.y + (b.y - a.y) * t >= pole_top[k] then
				continue
			end
			local s = rx * nx + rz * nz
			if math.abs(s) > min_d + span then
				continue
			end
			local side = if s ~= 0 then math.sign(s) else 1
			local la = last[i]
			local lb = last[i + 1]
			local pex = lb.x - la.x
			local pez = lb.z - la.z
			local plen2 = pex * pex + pez * pez
			if lock and plen2 > 1e-10 then
				local prx = c.x - la.x
				local prz = c.y - la.z
				local pt = (prx * pex + prz * pez) / plen2
				local ps = (pex * prz - pez * prx) / math.sqrt(plen2)
				if
					pt > -0.25
					and pt < 1.25
					and math.abs(ps) > 1e-4
					and la.y + (lb.y - la.y) * math.clamp(pt, 0, 1) < pole_top[k]
				then
					side = math.sign(ps)
				end
			end
			if s * side >= min_d then
				continue
			end
			local delta = s - side * min_d
			local wa = if i == 1 then 0 else 1 - t
			local wb = if i + 1 == n then 0 else t
			local den = wa * (1 - t) + wb * t
			if den < 0.05 then
				continue
			end
			local push = math.sign(delta)
				* math.min(math.abs(delta / den), CAP_K * math.abs(delta) + CAP_ADD)
			local move = vector.create(nx * push, 0, nz * push)
			if wa > 0 then
				a = outside_pole(a + move * wa, c, min_d, pole_top[k])
				points[i] = a
				touch[i] = pole_ids[k]
			end
			if wb > 0 then
				b = outside_pole(b + move * wb, c, min_d, pole_top[k])
				points[i + 1] = b
				touch[i + 1] = pole_ids[k]
			end
		end
	end
end

-- Side-memory segment push in the 2D cross-section plane (local z, dy) of bar
-- i. Returns the move and t (the share of it for the segment's far end), or
-- nil when clear.
function RopeObstacles.bar_segment_push(
	o: RopeObstacles,
	i: number,
	a: vector,
	b: vector,
	la: vector,
	lb: vector,
	clear: number,
	lock: boolean,
	wa_zero: boolean,
	wb_zero: boolean
): (vector?, number)
	local bar_y = (o.top[i] + o.bottom[i]) * 0.5
	local min_d = o.radius[i] + clear
	local hl = o.half[i].x
	local l_a = to_local(o, i, v2(a.x, a.z))
	local l_b = to_local(o, i, v2(b.x, b.z))
	local u = v2(l_a.y, a.y - bar_y)
	local v = v2(l_b.y, b.y - bar_y)
	local e = v - u
	local span = vector.magnitude(e)
	if span < 1e-5 then
		return nil, 0
	end
	local t = vector.dot(-u, e) / (span * span)
	if t <= 0 or t >= 1 or math.abs(SimMath.lerpf(l_a.x, l_b.x, t)) > hl then
		return nil, 0
	end
	local nrm = v2(-e.y, e.x) / span
	local s = vector.dot(-u, nrm)
	if math.abs(s) > min_d + span then
		return nil, 0
	end
	local side = if s ~= 0 then math.sign(s) else 1
	if lock then
		local pl_a = to_local(o, i, v2(la.x, la.z))
		local pl_b = to_local(o, i, v2(lb.x, lb.z))
		local pu = v2(pl_a.y, la.y - bar_y)
		local pv = v2(pl_b.y, lb.y - bar_y)
		local pe = pv - pu
		local plen2 = vector.dot(pe, pe)
		if plen2 > 1e-10 then
			local pt = vector.dot(-pu, pe) / plen2
			local px = SimMath.lerpf(pl_a.x, pl_b.x, math.clamp(pt, 0, 1))
			local ps = Geom2.cross(pe, -pu) / math.sqrt(plen2)
			if pt > -0.25 and pt < 1.25 and math.abs(px) <= hl and math.abs(ps) > 1e-4 then
				side = math.sign(ps)
			end
		end
	end
	if s * side >= min_d then
		return nil, 0
	end
	local delta = s - side * min_d
	local wa = if wa_zero then 0 else 1 - t
	local wb = if wb_zero then 0 else t
	local den = wa * (1 - t) + wb * t
	if den < 0.05 then
		return nil, 0
	end
	local push = math.sign(delta)
		* math.min(math.abs(delta / den), CAP_K * math.abs(delta) + CAP_ADD)
	local nz = nrm.x * push
	local ny = nrm.y * push
	return vector.create(o.sin_yaw[i] * nz, ny, o.cos_yaw[i] * nz), t
end

-- Side memory for bars, as push_pole_segments, in each bar's cross-section.
function RopeObstacles.push_bar_segments(
	o: RopeObstacles,
	points: { vector },
	last: { vector },
	touch: { number },
	lifted: { number },
	grounded: { number },
	floor_y: { number },
	bar_ids: { number },
	clear: number,
	lock: boolean
)
	local n = #points
	for i = 1, n - 1 do
		local a = points[i]
		local b = points[i + 1]
		local la = last[i]
		local lb = last[i + 1]
		for _, id in bar_ids do
			local move, t =
				RopeObstacles.bar_segment_push(o, id, a, b, la, lb, clear, lock, i == 1, i + 1 == n)
			if move == nil then
				continue
			end
			if i > 1 then
				a += move * (1 - t)
				if a.y <= floor_y[i] then
					a = vector.create(a.x, floor_y[i], a.z)
					grounded[i] = 1
					lifted[i] = 1
				elseif move.y > 0 then
					lifted[i] = 1
				end
				points[i] = a
				touch[i] = id
			end
			if i + 1 < n then
				b += move * t
				if b.y <= floor_y[i + 1] then
					b = vector.create(b.x, floor_y[i + 1], b.z)
					grounded[i + 1] = 1
					lifted[i + 1] = 1
				elseif move.y > 0 then
					lifted[i + 1] = 1
				end
				points[i + 1] = b
				touch[i + 1] = id
			end
		end
	end
end

-- p moved out to clear beyond the obstacle's surface, or p if it is clear.
function RopeObstacles.push_out(o: RopeObstacles, i: number, p: vector, clear: number): vector
	if o.shape[i] == Shape.POLE then
		local d = p - o.center[i]
		local want = o.radius[i] + clear
		local span = vector.magnitude(d)
		if span >= want then
			return p
		end
		return o.center[i] + (if span > 1e-5 then d / span else v2(1, 0)) * want
	end
	local l = to_local(o, i, p)
	local hx = o.half[i].x + clear
	local hy = o.half[i].y + clear
	if math.abs(l.x) >= hx or math.abs(l.y) >= hy then
		return p
	end
	local fx, fy = l.x, l.y
	if hx - math.abs(l.x) < hy - math.abs(l.y) then
		fx = if l.x >= 0 then hx else -hx
	else
		fy = if l.y >= 0 then hy else -hy
	end
	return to_world(o, i, v2(fx, fy))
end

return RopeObstacles
