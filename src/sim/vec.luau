--!strict
--!native
-- Small vector helpers the sim shares, ports of the Godot calls it was
-- written against: normalized (zero stays zero), move_toward, on the ground
-- plane.

local Vec = {}

function Vec.normalized(v: vector): vector
	local len = vector.magnitude(v)
	if len == 0 then
		return vector.zero
	end
	return v / len
end

function Vec.length_squared(v: vector): number
	return vector.dot(v, v)
end

-- Godot's Vector3.move_toward: v moved toward to by at most delta.
function Vec.move_toward(v: vector, to: vector, delta: number): vector
	local d = to - v
	local len = vector.magnitude(d)
	if len <= delta or len < 1e-5 then
		return to
	end
	return v + d / len * delta
end

-- v with its y dropped.
function Vec.flat(v: vector): vector
	return vector.create(v.x, 0, v.z)
end

-- Distance on the ground plane.
function Vec.flat_distance(a: vector, b: vector): number
	local dx = a.x - b.x
	local dz = a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

return Vec
