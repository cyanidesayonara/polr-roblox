--!strict
-- One placed thing in the world: a kind record and where it stands. Every
-- shape is an oriented box in the ground plane, so the rope, bodies and the
-- builder share one geometry: a pole is a vertical cylinder in that box, a
-- bar a cylinder along its local x, a box and ground fill it.
local Kind = require("./kind")
local SimMath = require("./sim_math")

export type Solid = {
	id: string,
	kind: Kind.Kind,
	-- Center of the box in world meters.
	center: vector,
	-- Half extents along the local axes; local x is turned by yaw about +y.
	half: vector,
	yaw: number,
	cos_yaw: number,
	sin_yaw: number,
}

local Solid = {}

function Solid.make(id: string, kind: Kind.Kind, center: vector, half: vector, yaw: number?): Solid
	local a = yaw or 0
	return {
		id = id,
		kind = kind,
		center = center,
		half = half,
		yaw = a,
		cos_yaw = SimMath.cos(a),
		sin_yaw = SimMath.sin(a),
	}
end

-- A box or bar laid along a -> b on the ground plane, 2D vectors (x, z as
-- a vector's x and y), standing on base_y, with half height and half depth
-- the x and y of half_yz. Vector math, so single precision as in PoLR 2,
-- where these are Godot Vector2s: a layout built in double precision puts a
-- sidewalk's top an ulp off and a rope resting on it reads as not grounded.
function Solid.along(
	id: string,
	kind: Kind.Kind,
	a: vector,
	b: vector,
	base_y: number,
	half_yz: vector
): Solid
	local d = b - a
	local mid = (a + b) * 0.5
	local center = vector.create(mid.x, base_y + half_yz.x, mid.y)
	local half = vector.create(vector.magnitude(d) * 0.5, half_yz.x, half_yz.y)
	return Solid.make(id, kind, center, half, SimMath.atan2(-d.y, d.x))
end

function Solid.radius(s: Solid): number
	if s.kind.shape == "bar" then
		return s.half.y
	end
	return s.half.x
end

function Solid.top(s: Solid): number
	return s.center.y + s.half.y
end

function Solid.bottom(s: Solid): number
	return s.center.y - s.half.y
end

return Solid
