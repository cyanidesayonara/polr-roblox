--!strict
-- Worlds on PoLR 2's test layouts (tests/data: its test street, and its
-- plaza with every real name taken out), and the steering a scripted
-- dog uses: laps round a point, heading for a goal. Steering returns (x, z)
-- for InputFrame.make.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Layout = require("../../src/sim/layout")
local SimMath = require("../../src/sim/sim_math")
local SimWorld = require("../../src/sim/sim_world")
local Solid = require("../../src/sim/solid")

local Street = {
	STREET = "test_street",
	PLAZA = "grey_plaza",
	SIDEWALK_Y = 0.15,
}

local cache: { [string]: Layout.Layout } = {}

function Street.layout(name: string): Layout.Layout
	local lay = cache[name]
	if lay == nil then
		lay = Layout.from_doc(serde.decode("json", fs.readFile(`tests/data/{name}.json`)))
		cache[name] = lay
	end
	return lay :: Layout.Layout
end

function Street.world(players: number, name: string?): SimWorld.SimWorld
	return SimWorld.new(players, Street.layout(name or Street.STREET))
end

function Street.solid(w: SimWorld.SimWorld, id: string): Solid.Solid
	for _, s in w.solids do
		if s.id == id then
			return s
		end
	end
	error(`no solid {id}`)
end

-- A solid's center on the sidewalk.
function Street.post(w: SimWorld.SimWorld, id: string): vector
	local s = Street.solid(w, id)
	return vector.create(s.center.x, Street.SIDEWALK_Y, s.center.z)
end

local function limit(x: number, z: number, most: number): (number, number)
	local l = math.sqrt(x * x + z * z)
	if l > most then
		return x / l * most, z / l * most
	end
	return x, z
end

-- Steering round c at radius, counterclockwise for dir 1: the tangent plus
-- a pull back to the circle of gain times the error.
function Street.lap(
	p: vector,
	c: vector,
	radius: number,
	dir: number,
	gain: number?
): (number, number)
	local tx, tz = p.x - c.x, p.z - c.z
	local l = math.sqrt(tx * tx + tz * tz)
	if l < 1e-3 then
		return 1, 0
	end
	local g = (radius - l) * (gain or 2)
	return limit(-tz / l * dir + tx / l * g, tx / l * dir + tz / l * g, 1)
end

-- Steering toward goal: full speed until a meter off, then easing, then
-- still inside 0.15 m.
function Street.toward(p: vector, goal: vector): (number, number)
	local dx, dz = goal.x - p.x, goal.z - p.z
	local l = math.sqrt(dx * dx + dz * dz)
	if l < 0.15 then
		return 0, 0
	end
	if l < 1 then
		return dx, dz
	end
	return dx / l, dz / l
end

function Street.angle(p: vector, c: vector): number
	return SimMath.atan2(p.z - c.z, p.x - c.x)
end

-- Counts the angle swept round a center, step by step.
export type Sweep = { c: vector, last: number, swept: number }

function Street.sweep(p: vector, c: vector): Sweep
	return { c = c, last = Street.angle(p, c), swept = 0 }
end

-- Adds the move to p; returns the turns swept so far, unsigned.
function Street.laps(s: Sweep, p: vector): number
	local now = Street.angle(p, s.c)
	s.swept += SimMath.wrapf(now - s.last, -SimMath.PI, SimMath.PI)
	s.last = now
	return math.abs(s.swept) / SimMath.TAU
end

return Street
