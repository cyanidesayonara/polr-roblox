--!strict
--!native
-- Bodies against the layout's solids, on the ground plane. A body is an
-- upright capsule reduced to a circle at its feet plus a height. Solids
-- whose record blocks bodies push it out; ground solids give it its floor.
-- Our own code, not engine physics, so it is part of the deterministic sim.
-- Ported from PoLR 2 sim/collide.gd.
local Kind = require("./kind")
local Solid = require("./solid")
local SolidGrid = require("./solid_grid")

-- Anything whose top is at most this far above the feet is stepped onto.
local STEP_UP = 0.2 -- m
local ITERATIONS = 3
-- How far push_out_near's pushes may carry a body before it falls back to
-- every solid: its query covers this much round the body's start.
local NEAR_MARGIN = 1.0 -- m

local Collide = {
	STEP_UP = STEP_UP,
}

-- Scratch for the grid's answers; the sim runs on one thread.
local near: { number } = {}

-- p in the solid's local frame: x along its yawed x axis, then local z.
local function to_local(s: Solid.Solid, p: vector): (number, number)
	local dx = p.x - s.center.x
	local dz = p.z - s.center.z
	local c = s.cos_yaw
	local n = s.sin_yaw
	return dx * c - dz * n, dx * n + dz * c
end

local function sign(x: number): number
	return if x > 0 then 1 elseif x < 0 then -1 else 0
end

local function push_one(s: Solid.Solid, p: vector, radius: number): vector
	local lx, lz = to_local(s, p)
	local px, pz = 0, 0
	if s.kind.shape == "pole" then
		local reach = Solid.radius(s) + radius
		local l2 = lx * lx + lz * lz
		if l2 >= reach * reach then
			return p
		end
		local dx, dz = 1, 0
		if l2 > 1e-12 then
			local l = math.sqrt(l2)
			dx, dz = lx / l, lz / l
		end
		px = dx * reach - lx
		pz = dz * reach - lz
	else
		-- Box and bar footprints are both rectangles of half.x by half.z.
		local hx = s.half.x
		local hz = s.half.z
		if math.abs(lx) < hx and math.abs(lz) < hz then
			local dx = hx - math.abs(lx) + radius
			local dz = hz - math.abs(lz) + radius
			if dx < dz then
				px = if lx ~= 0 then sign(lx) * dx else dx
			else
				pz = if lz ~= 0 then sign(lz) * dz else dz
			end
		else
			local nx = math.clamp(lx, -hx, hx)
			local nz = math.clamp(lz, -hz, hz)
			local dx = lx - nx
			local dz = lz - nz
			local d2 = dx * dx + dz * dz
			if d2 >= radius * radius then
				return p
			end
			local d = math.sqrt(d2)
			px = dx / d * radius - dx
			pz = dz / d * radius - dz
		end
	end
	local c = s.cos_yaw
	local n = s.sin_yaw
	return vector.create(p.x + px * c + pz * n, p.y, p.z + -px * n + pz * c)
end

-- The top of the highest ground solid under p that the feet can reach.
function Collide.floor_y(solids: { Solid.Solid }, p: vector, fallback: number): number
	local best = -math.huge
	for _, s in solids do
		if s.kind.shape ~= "ground" then
			continue
		end
		local top = Solid.top(s)
		if top > p.y + STEP_UP or top <= best then
			continue
		end
		local lx, lz = to_local(s, p)
		if math.abs(lx) <= s.half.x and math.abs(lz) <= s.half.z then
			best = top
		end
	end
	return if best > -math.huge then best else fallback
end

-- p pushed out of every blocking solid that its height overlaps.
function Collide.push_out(
	solids: { Solid.Solid },
	p: vector,
	radius: number,
	height: number
): vector
	local out = p
	for _ = 1, ITERATIONS do
		local moved = false
		for _, s in solids do
			if s.kind.shape == "ground" or not Kind.is_solid(s.kind) then
				continue
			end
			if Solid.top(s) <= out.y + STEP_UP or Solid.bottom(s) >= out.y + height then
				continue
			end
			local fixed = push_one(s, out, radius)
			if fixed ~= out then
				out = fixed
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	return out
end

-- floor_y over the grid's solids near p.
function Collide.floor_near(grid: SolidGrid.SolidGrid, p: vector, fallback: number): number
	SolidGrid.near(grid, p.x, p.z, 0, 0, near)
	local best = -math.huge
	for _, i in near do
		if not grid.ground[i] then
			continue
		end
		local t = grid.top[i]
		if t > p.y + STEP_UP or t <= best then
			continue
		end
		local s = grid.solids[i]
		local lx, lz = to_local(s, p)
		if math.abs(lx) <= s.half.x and math.abs(lz) <= s.half.z then
			best = t
		end
	end
	return if best > -math.huge then best else fallback
end

-- push_out over the grid's solids near p: the same answer, as the solids it
-- leaves out could never move the body. A push that carries the body past
-- NEAR_MARGIN starts again over every solid.
function Collide.push_out_near(
	grid: SolidGrid.SolidGrid,
	p: vector,
	radius: number,
	height: number
): vector
	SolidGrid.near(grid, p.x, p.z, NEAR_MARGIN, radius, near)
	local out = p
	for _ = 1, ITERATIONS do
		local moved = false
		for _, i in near do
			if not grid.blocker[i] then
				continue
			end
			if grid.top[i] <= out.y + STEP_UP or grid.bottom[i] >= out.y + height then
				continue
			end
			local fixed = push_one(grid.solids[i], out, radius)
			if fixed ~= out then
				out = fixed
				moved = true
				if math.abs(out.x - p.x) > NEAR_MARGIN or math.abs(out.z - p.z) > NEAR_MARGIN then
					return Collide.push_out(grid.solids, p, radius, height)
				end
			end
		end
		if not moved then
			break
		end
	end
	return out
end

return Collide
