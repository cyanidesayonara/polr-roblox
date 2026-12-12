--!strict
--!native
-- 2D helpers on the ground plane. A 2D point is a vector whose x is world x
-- and whose y is world z (z unused), as PoLR 2's Vector2(x, z). Ports of the
-- Godot Geometry2D calls the rope makes.

local CMP_EPSILON = 0.00001

local Geom2 = {}

function Geom2.v2(x: number, y: number): vector
	return vector.create(x, y, 0)
end

-- A 3D point's footprint.
function Geom2.flat(p: vector): vector
	return vector.create(p.x, p.z, 0)
end

function Geom2.cross(a: vector, b: vector): number
	return a.x * b.y - a.y * b.x
end

function Geom2.closest_on_segment(p: vector, a: vector, b: vector): vector
	local e = b - a
	local len2 = vector.dot(e, e)
	if len2 == 0 then
		return a
	end
	local t = vector.dot(p - a, e) / len2
	if t <= 0 then
		return a
	elseif t >= 1 then
		return b
	end
	return a + e * t
end

local function approx(a: number, b: number): boolean
	if a == b then
		return true
	end
	local tolerance = math.max(CMP_EPSILON * math.abs(a), CMP_EPSILON)
	return math.abs(a - b) < tolerance
end

-- Whether segments a1-a2 and b1-b2 cross, as Godot's
-- Geometry2D.segment_intersects_segment (parallel segments never do).
function Geom2.segments_cross(a1: vector, a2: vector, b1: vector, b2: vector): boolean
	local B = a2 - a1
	local ab_len = vector.dot(B, B)
	if ab_len <= 0 then
		return false
	end
	local bnx = B.x / ab_len
	local bny = B.y / ab_len
	local c = b1 - a1
	local d = b2 - a1
	local cx = c.x * bnx + c.y * bny
	local cy = c.y * bnx - c.x * bny
	local dx = d.x * bnx + d.y * bny
	local dy = d.y * bnx - d.x * bny
	if (cy < -CMP_EPSILON and dy < -CMP_EPSILON) or (cy > CMP_EPSILON and dy > CMP_EPSILON) then
		return false
	end
	if approx(cy, dy) then
		return false
	end
	local ab_pos = dx + (cx - dx) * dy / (dy - cy)
	return ab_pos >= 0 and ab_pos <= 1
end

return Geom2
