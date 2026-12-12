--!strict
-- How far a rope winds round an upright axis: a person's body, a dog's, a
-- post. Measures for tests and the leash promises; the sim's own winding
-- measures are rope_sim's. Ported from PoLR 2 sim/rope_wrap.gd.
local SimMath = require("./sim_math")

local RopeWrap = {}

-- Turns the rope sweeps round an upright axis at (cx, cz): the largest run of
-- consecutive points within reach of the axis and at or above y_min, signed,
-- counterclockwise on (x, z) positive.
function RopeWrap.about(
	pts: { vector },
	cx: number,
	cz: number,
	reach: number,
	y_min: number
): number
	local best = 0
	local sweep = 0
	local have = false
	local lx, lz = 0, 0
	for _, q in pts do
		local px = q.x - cx
		local pz = q.z - cz
		if math.sqrt(px * px + pz * pz) > reach or q.y < y_min then
			have = false
			sweep = 0
			continue
		end
		if have then
			sweep += SimMath.turn(lx, lz, px, pz)
			if math.abs(sweep) > math.abs(best) then
				best = sweep
			end
		end
		lx, lz = px, pz
		have = true
	end
	return best / SimMath.TAU
end

-- Turns the rope sweeps round an upright axis at (cx, cz) from its last point
-- (the hand) along the points that stay within reach of the axis and at or
-- above y_min. A point resting on an obstacle (touch[k] > 0) is wound round
-- that, not the axis, and ends the sweep.
function RopeWrap.from_end(
	pts: { vector },
	cx: number,
	cz: number,
	reach: number,
	y_min: number,
	touch: { number }?
): number
	local k = #pts
	if k < 2 then
		return 0
	end
	local sweep = 0
	local lx = pts[k].x - cx
	local lz = pts[k].z - cz
	while k > 1 do
		k -= 1
		local px = pts[k].x - cx
		local pz = pts[k].z - cz
		if math.sqrt(px * px + pz * pz) > reach or pts[k].y < y_min then
			break
		end
		if touch and (touch[k] or 0) > 0 then
			break
		end
		sweep += SimMath.turn(lx, lz, px, pz)
		lx, lz = px, pz
	end
	return sweep / SimMath.TAU
end

return RopeWrap
