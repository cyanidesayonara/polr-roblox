--!strict
-- The plaça's pigeons: a small flock that pecks about on open paving and
-- takes off when a dog comes near, landing somewhere calmer. Presentation
-- only (a loose kind, src/sim/kinds.luau): the sim never sees them and
-- nothing a pair does is changed by them. Pure, so the flock is tested
-- under Lune (tests/client/pigeons_test.luau).
local Rng = require("./rng")

local Pigeons = {}

local COUNT = 9
local SCARE = 2.6 -- m: a dog this near sends a pigeon up
local CALM = 4.5 -- m: a landing spot this far from every dog
local FLY_SPEED = 6.5 -- m/s
local FLY_ARC = 2.2 -- m at the top of a hop
local WALK_SPEED = 0.35 -- m/s
local KEEP_OFF = 0.35 -- m round a solid's footprint
local TRIES = 24 -- landing spots tried before settling for the calmest

export type Box = { x0: number, x1: number, z0: number, z1: number }

export type Bird = {
	at: vector, -- feet, y is height above the paving
	heading: number, -- radians, 0 faces +x
	mode: "peck" | "walk" | "fly",
	timer: number,
	from: vector,
	to: vector,
	fly_t: number, -- 0 to 1 along a hop
	fly_len: number, -- seconds
	flap: number, -- wing phase
}

export type Flock = {
	birds: { Bird },
	rng: Rng.Rng,
	area: Box, -- where they may land
	solids: { Box },
}

local function free(f: Flock, x: number, z: number): boolean
	if x < f.area.x0 or x > f.area.x1 or z < f.area.z0 or z > f.area.z1 then
		return false
	end
	for _, b in f.solids do
		if
			x > b.x0 - KEEP_OFF
			and x < b.x1 + KEEP_OFF
			and z > b.z0 - KEEP_OFF
			and z < b.z1 + KEEP_OFF
		then
			return false
		end
	end
	return true
end

local function nearest(threats: { vector }, p: vector): number
	local best = math.huge
	for _, t in threats do
		local dx, dz = t.x - p.x, t.z - p.z
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	return best
end

local function random_spot(f: Flock): vector
	for _ = 1, 200 do
		local x = Rng.range(f.rng, f.area.x0, f.area.x1)
		local z = Rng.range(f.rng, f.area.z0, f.area.z1)
		if free(f, x, z) then
			return vector.create(x, 0, z)
		end
	end
	return vector.create((f.area.x0 + f.area.x1) / 2, 0, f.area.z0 + 1)
end

-- area: the open paving; solids: footprints to keep off (sim solids).
function Pigeons.new(seed: number, area: Box, solids: { Box }, count: number?): Flock
	local f: Flock = { birds = {}, rng = Rng.new(seed), area = area, solids = solids }
	-- They start in two little groups.
	local centers = { random_spot(f), random_spot(f) }
	for i = 1, count or COUNT do
		local c = centers[i % 2 + 1]
		local at = c
		for _ = 1, 20 do
			local x, z = c.x + Rng.range(f.rng, -1.5, 1.5), c.z + Rng.range(f.rng, -1.5, 1.5)
			if free(f, x, z) then
				at = vector.create(x, 0, z)
				break
			end
		end
		table.insert(f.birds, {
			at = at,
			heading = Rng.range(f.rng, 0, math.pi * 2),
			mode = "peck",
			timer = Rng.range(f.rng, 0.5, 3),
			from = at,
			to = at,
			fly_t = 0,
			fly_len = 1,
			flap = 0,
		})
	end
	return f
end

local function take_off(f: Flock, b: Bird, threats: { vector })
	local best, best_calm = b.at, -1
	for _ = 1, TRIES do
		local spot = random_spot(f)
		local calm = nearest(threats, spot)
		local hop = vector.magnitude(spot - b.at)
		if hop > 3 and hop < 16 and calm > best_calm then
			best, best_calm = spot, calm
			if calm >= CALM then
				break
			end
		end
	end
	b.mode = "fly"
	b.from = b.at
	b.to = best
	b.fly_t = 0
	b.fly_len = math.max(0.6, vector.magnitude(best - b.at) / FLY_SPEED)
	b.heading = math.atan2(best.z - b.at.z, best.x - b.at.x)
end

-- The index in threats of the nearest one to p.
local function nearest_index(threats: { vector }, p: vector): number
	local best, at = math.huge, 0
	for i, t in threats do
		local dx, dz = t.x - p.x, t.z - p.z
		local d = dx * dx + dz * dz
		if d < best then
			best, at = d, i
		end
	end
	return at
end

-- Steps the flock; threats are the dogs (and anything else that scares).
-- Returns how many pigeons each threat sent up this step, by index.
function Pigeons.step(f: Flock, dt: number, threats: { vector }): { [number]: number }
	local scared: { [number]: number } = {}
	for _, b in f.birds do
		if b.mode == "fly" then
			b.fly_t = math.min(1, b.fly_t + dt / b.fly_len)
			local t = b.fly_t
			local flat = b.from + (b.to - b.from) * t
			b.at = vector.create(flat.x, FLY_ARC * 4 * t * (1 - t), flat.z)
			b.flap += dt * 22
			if t >= 1 then
				b.at = b.to
				-- Landing where a dog has since come is no landing.
				if nearest(threats, b.at) < SCARE then
					take_off(f, b, threats)
				else
					b.mode = "peck"
					b.timer = Rng.range(f.rng, 0.6, 2.5)
				end
			end
		elseif nearest(threats, b.at) < SCARE then
			local who = nearest_index(threats, b.at)
			scared[who] = (scared[who] or 0) + 1
			take_off(f, b, threats)
		else
			b.timer -= dt
			if b.mode == "walk" then
				local step = vector.create(math.cos(b.heading), 0, math.sin(b.heading))
					* WALK_SPEED
					* dt
				local next_at = b.at + step
				if free(f, next_at.x, next_at.z) then
					b.at = next_at
				else
					b.heading += math.pi * 0.7
				end
			end
			if b.timer <= 0 then
				if b.mode == "peck" then
					b.mode = "walk"
					b.heading += Rng.range(f.rng, -1.2, 1.2)
					b.timer = Rng.range(f.rng, 0.4, 1.4)
				else
					b.mode = "peck"
					b.timer = Rng.range(f.rng, 0.8, 3)
				end
			end
		end
	end
	return scared
end

Pigeons.SCARE = SCARE

return Pigeons
