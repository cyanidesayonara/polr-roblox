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

-- A box or bar laid along a -> b on the ground plane ((x, z) as a vector's x
-- and y), standing on base_y, with half height and half depth half_yz.
function Solid.along(
	id: string,
	kind: Kind.Kind,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	base_y: number,
	half_y: number,
	half_z: number
): Solid
	local dx = bx - ax
	local dz = bz - az
	local center = vector.create((ax + bx) * 0.5, base_y + half_y, (az + bz) * 0.5)
	local half = vector.create(math.sqrt(dx * dx + dz * dz) * 0.5, half_y, half_z)
	return Solid.make(id, kind, center, half, SimMath.atan2(-dz, dx))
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
