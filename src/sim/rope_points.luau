--!strict
--!native
-- Pushes on the rope's points that need no obstacle geometry: off the
-- character bodies near it and onto the floor (RopeSim's inner loops).
-- Ported from PoLR 2 sim/rope_points.gd.
local T = require("./rope_tuning")

-- A character body for the rope: an upright cylinder at (x, z) with its top
-- at y and radius w, as PoLR 2's Vector4(x, top_y, z, radius).
export type Body = { x: number, y: number, z: number, w: number }

-- Flattened near bodies, for scalar inner-loop checks.
export type Bodies = {
	x: { number },
	top: { number },
	z: { number },
	r: { number },
}

local RopePoints = {}

function RopePoints.new_bodies(): Bodies
	return { x = {}, top = {}, z = {}, r = {} }
end

-- Filters bodies to those near the rope's XZ box lo-hi (2D vectors) into out;
-- returns own_dog's index in out (or 0).
function RopePoints.filter_bodies(
	bodies: { Body },
	own_dog: number,
	lo: vector,
	hi: vector,
	pad: number,
	clear: number,
	out: Bodies
): number
	table.clear(out.x)
	table.clear(out.top)
	table.clear(out.z)
	table.clear(out.r)
	local own = 0
	for k, b in bodies do
		local want = b.w + clear
		if
			b.x + want < lo.x - pad
			or b.x - want > hi.x + pad
			or b.z + want < lo.y - pad
			or b.z - want > hi.y + pad
		then
			continue
		end
		table.insert(out.x, b.x)
		table.insert(out.top, b.y + clear)
		table.insert(out.z, b.z)
		table.insert(out.r, want)
		if k == own_dog then
			own = #out.x
		end
	end
	return own
end

-- Slip-only, non-contact push out of nearby upright character bodies. A body
-- taller than LEG_ROOM_FROM above a point's floor (a person, not the dog)
-- leaves the bottom FEET_GAP of it free: a leash on the pavement slides under
-- a person's shoes instead of ringing their feet.
function RopePoints.push_bodies(
	points: { vector },
	lifted: { number },
	floors: { number },
	b: Bodies,
	own_dog: number
)
	local n = #points
	for k = 1, #b.x do
		local cx = b.x[k]
		local top_y = b.top[k]
		local cz = b.z[k]
		local want = b.r[k]
		local want2 = want * want
		-- The leash leaves her own collar cleanly: point 2 skips her body.
		local first = if k == own_dog then 3 else 2
		for i = first, n - 1 do
			local p = points[i]
			local dx = p.x - cx
			if math.abs(dx) >= want then
				continue
			end
			local dz = p.z - cz
			if math.abs(dz) >= want then
				continue
			end
			if p.y >= top_y then
				continue
			end
			local f = floors[i]
			if f ~= nil and top_y - f > T.LEG_ROOM_FROM and p.y - f < T.FEET_GAP then
				continue
			end
			local d2 = dx * dx + dz * dz
			if d2 < want2 then
				local span = math.sqrt(d2)
				if top_y - p.y < want - span then
					points[i] = vector.create(p.x, top_y, p.z)
					lifted[i] = 1
				elseif span > 1e-5 then
					local sc = want / span
					points[i] = vector.create(cx + dx * sc, p.y, cz + dz * sc)
				else
					points[i] = vector.create(cx + want, p.y, cz)
				end
			end
		end
	end
end

-- RopeSim's point push with nothing near but the floor, the common case.
function RopePoints.push_onto_floors(
	points: { vector },
	floors: { number },
	grounded: { number },
	lifted: { number },
	on_top: { number }
)
	local n = #points
	for i = 1, n do
		on_top[i] = 0
		grounded[i] = 0
	end
	for i = 2, n - 1 do
		local p = points[i]
		local f = floors[i]
		if p.y <= f then
			grounded[i] = 1
			lifted[i] = 1
			if f ~= p.y then
				points[i] = vector.create(p.x, f, p.z)
			end
		end
	end
end

return RopePoints
