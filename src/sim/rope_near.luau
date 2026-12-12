--!strict
--!native
-- The obstacles near a rope this step, split by shape and flattened for
-- RopeSim's inner loops, and the box round them a point must be inside to
-- meet a pole or a box. Ported from PoLR 2 sim/rope_near.gd.
local Geom2 = require("./geom2")
local RopeObstacles = require("./rope_obstacles")
local T = require("./rope_tuning")

local REACH_SLACK = 0.001 -- m, far beyond rounding
local INF = math.huge
local CLEARANCE = T.CLEARANCE

export type RopeNear = {
	-- Poles with their centers and the distance the rope keeps from their axis.
	pole_ids: { number },
	pole_c: { vector },
	pole_r: { number },
	-- Heights a near pole or box acts below: its top plus the clearance.
	pole_top: { number },
	box_top: { number },
	box_bottom: { number },
	box_ids: { number },
	box_c: { vector },
	box_e: { vector },
	bar_ids: { number },
	-- Where a near pole, box or bar can push a point: min x, min z, max x,
	-- max z; everywhere when a bar is near, nowhere when nothing is.
	reach: { number },
}

local RopeNear = {}

function RopeNear.new(): RopeNear
	return {
		pole_ids = {},
		pole_c = {},
		pole_r = {},
		pole_top = {},
		box_top = {},
		box_bottom = {},
		box_ids = {},
		box_c = {},
		box_e = {},
		bar_ids = {},
		reach = { INF, INF, -INF, -INF },
	}
end

-- Splits the broadphase's near obstacles by shape.
function RopeNear.split(nb: RopeNear, obs: RopeObstacles.RopeObstacles, near: { number })
	table.clear(nb.pole_ids)
	table.clear(nb.pole_c)
	table.clear(nb.pole_r)
	table.clear(nb.pole_top)
	table.clear(nb.box_top)
	table.clear(nb.box_bottom)
	table.clear(nb.box_ids)
	table.clear(nb.box_c)
	table.clear(nb.box_e)
	table.clear(nb.bar_ids)
	for _, o in near do
		if RopeObstacles.is_pole(obs, o) then
			table.insert(nb.pole_ids, o)
			table.insert(nb.pole_c, obs.center[o])
			table.insert(nb.pole_r, obs.radius[o] + CLEARANCE)
			table.insert(nb.pole_top, obs.top[o] + CLEARANCE)
		elseif RopeObstacles.is_bar(obs, o) then
			table.insert(nb.bar_ids, o)
		else
			table.insert(nb.box_ids, o)
			table.insert(nb.box_top, obs.top[o] + CLEARANCE)
			table.insert(nb.box_bottom, obs.bottom[o] - CLEARANCE)
			table.insert(nb.box_c, obs.center[o])
			table.insert(nb.box_e, obs.extent[o])
		end
	end
	local x0, z0, x1, z1 = INF, INF, -INF, -INF
	for k, c in nb.pole_c do
		local r = nb.pole_r[k]
		x0 = math.min(x0, c.x - r)
		z0 = math.min(z0, c.y - r)
		x1 = math.max(x1, c.x + r)
		z1 = math.max(z1, c.y + r)
	end
	for k, c in nb.box_c do
		local e = nb.box_e[k]
		x0 = math.min(x0, c.x - (e.x + CLEARANCE))
		z0 = math.min(z0, c.y - (e.y + CLEARANCE))
		x1 = math.max(x1, c.x + (e.x + CLEARANCE))
		z1 = math.max(z1, c.y + (e.y + CLEARANCE))
	end
	if #nb.bar_ids > 0 then
		-- A bar's push is not bounded by a box here: every point may meet it.
		x0, z0, x1, z1 = -INF, -INF, INF, INF
	end
	nb.reach[1] = x0 - REACH_SLACK
	nb.reach[2] = z0 - REACH_SLACK
	nb.reach[3] = x1 + REACH_SLACK
	nb.reach[4] = z1 + REACH_SLACK
end

-- Whether p lies within pad of a near obstacle's surface.
function RopeNear.touches(
	nb: RopeNear,
	obs: RopeObstacles.RopeObstacles,
	p: vector,
	pad: number
): boolean
	local q = Geom2.v2(p.x, p.z)
	for k, c in nb.pole_c do
		local want = nb.pole_r[k] - CLEARANCE + pad
		local d = q - c
		if vector.dot(d, d) < want * want then
			return true
		end
	end
	for k, c in nb.box_c do
		local e = nb.box_e[k]
		if math.abs(q.x - c.x) >= e.x + pad or math.abs(q.y - c.y) >= e.y + pad then
			continue
		end
		if RopeObstacles.distance(obs, nb.box_ids[k], q) < pad then
			return true
		end
	end
	for _, id in nb.bar_ids do
		if RopeObstacles.distance(obs, id, q) < pad then
			return true
		end
	end
	return false
end

return RopeNear
