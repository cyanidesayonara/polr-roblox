--!strict
--!native
-- Triangulates pieces (src/client/city/piece.luau) into world-space
-- triangles for the preview renderer. Struct of arrays, one entry per
-- triangle, each wound so its normal points out of its convex shape.
local Piece = require("../../src/client/city/piece")

local Mesh = {}

local CYLINDER_SIDES = 14
local BALL_RINGS = 8
local BALL_SEGMENTS = 12
local MIN_CROSS = 1e-10 -- twice the area, m^2; smaller triangles are dropped

-- Normal kinds: flat face, sphere (normal from center), cylinder side
-- (normal from axis).
Mesh.FLAT = 0
Mesh.SPHERE = 1
Mesh.TUBE = 2

-- Enum.Material names with a cheap procedural texture in the renderer.
Mesh.MATERIALS = {
	Brick = 1,
	Cobblestone = 2,
	Pavement = 3,
	Concrete = 4,
	Wood = 5,
	WoodPlanks = 5,
	Slate = 6,
	Grass = 7,
	Sand = 4,
	Granite = 4,
	Limestone = 4,
	Sandstone = 4,
}

export type Mesh = {
	count: number,
	a: { vector },
	b: { vector },
	c: { vector },
	n: { vector },
	color: { vector },
	glow: { boolean },
	alpha: { number },
	casts: { boolean },
	mat: { number },
	kind: { number },
	center: { vector },
	axis: { vector },
}

type Style = {
	color: vector,
	glow: boolean,
	alpha: number,
	casts: boolean,
	mat: number,
}

local ZERO = vector.create(0, 0, 0)

-- "#rrggbb" to a 0..1 RGB vector; magenta when malformed, so it shows.
function Mesh.color(hex: string): vector
	local r = tonumber(string.sub(hex, 2, 3), 16)
	local g = tonumber(string.sub(hex, 4, 5), 16)
	local b = tonumber(string.sub(hex, 6, 7), 16)
	if r == nil or g == nil or b == nil then
		return vector.create(1, 0, 1)
	end
	return vector.create(r / 255, g / 255, b / 255)
end

function Mesh.new(): Mesh
	return {
		count = 0,
		a = {},
		b = {},
		c = {},
		n = {},
		color = {},
		glow = {},
		alpha = {},
		casts = {},
		mat = {},
		kind = {},
		center = {},
		axis = {},
	}
end

-- Adds triangle a b c, flipped if needed so its normal points away from
-- inside (a point inside the convex shape).
local function add(
	m: Mesh,
	style: Style,
	inside: vector,
	a: vector,
	b: vector,
	c: vector,
	kind: number,
	center: vector,
	axis: vector
)
	local n = vector.cross(b - a, c - a)
	local len = vector.magnitude(n)
	if len < MIN_CROSS then
		return
	end
	n /= len
	if vector.dot(n, a - inside) < 0 then
		b, c = c, b
		n = -n
	end
	local i = m.count + 1
	m.count = i
	m.a[i] = a
	m.b[i] = b
	m.c[i] = c
	m.n[i] = n
	m.color[i] = style.color
	m.glow[i] = style.glow
	m.alpha[i] = style.alpha
	m.casts[i] = style.casts
	m.mat[i] = style.mat
	m.kind[i] = kind
	m.center[i] = center
	m.axis[i] = axis
end

local function quad(m: Mesh, s: Style, inside: vector, a: vector, b: vector, c: vector, d: vector)
	add(m, s, inside, a, b, c, Mesh.FLAT, ZERO, ZERO)
	add(m, s, inside, a, c, d, Mesh.FLAT, ZERO, ZERO)
end

local function block(m: Mesh, p: Piece.Piece, s: Style)
	local h = p.size / 2
	local function at(x: number, y: number, z: number): vector
		return p.at + Piece.turn(p.rot, vector.create(x * h.x, y * h.y, z * h.z))
	end
	local c = p.at
	quad(m, s, c, at(1, -1, -1), at(1, 1, -1), at(1, 1, 1), at(1, -1, 1))
	quad(m, s, c, at(-1, -1, -1), at(-1, 1, -1), at(-1, 1, 1), at(-1, -1, 1))
	quad(m, s, c, at(-1, 1, -1), at(1, 1, -1), at(1, 1, 1), at(-1, 1, 1))
	quad(m, s, c, at(-1, -1, -1), at(1, -1, -1), at(1, -1, 1), at(-1, -1, 1))
	quad(m, s, c, at(-1, -1, 1), at(1, -1, 1), at(1, 1, 1), at(-1, 1, 1))
	quad(m, s, c, at(-1, -1, -1), at(1, -1, -1), at(1, 1, -1), at(-1, 1, -1))
end

-- Roblox WedgePart: full height at local +z, sloping down to local -z.
local function wedge(m: Mesh, p: Piece.Piece, s: Style)
	local h = p.size / 2
	local function at(x: number, y: number, z: number): vector
		return p.at + Piece.turn(p.rot, vector.create(x * h.x, y * h.y, z * h.z))
	end
	-- The box center sits on the slope, so use the solid's centroid.
	local inside = at(0, -1 / 3, 1 / 3)
	local a, b = at(-1, -1, -1), at(1, -1, -1)
	local c, d = at(-1, -1, 1), at(1, -1, 1)
	local e, f = at(-1, 1, 1), at(1, 1, 1)
	quad(m, s, inside, a, b, d, c)
	quad(m, s, inside, c, d, f, e)
	quad(m, s, inside, a, b, f, e)
	add(m, s, inside, a, c, e, Mesh.FLAT, ZERO, ZERO)
	add(m, s, inside, b, d, f, Mesh.FLAT, ZERO, ZERO)
end

-- Roblox cylinder: axis along local x, radius from the smaller of y and z.
local function cylinder(m: Mesh, p: Piece.Piece, s: Style)
	local hx = p.size.x / 2
	local r = math.min(p.size.y, p.size.z) / 2
	local function at(x: number, y: number, z: number): vector
		return p.at + Piece.turn(p.rot, vector.create(x, y, z))
	end
	local axis = Piece.turn(p.rot, vector.create(1, 0, 0))
	local c = p.at
	local cap0, cap1 = at(-hx, 0, 0), at(hx, 0, 0)
	local prev0, prev1 = at(-hx, r, 0), at(hx, r, 0)
	for k = 1, CYLINDER_SIDES do
		local ang = k / CYLINDER_SIDES * 2 * math.pi
		local y, z = r * math.cos(ang), r * math.sin(ang)
		local v0, v1 = at(-hx, y, z), at(hx, y, z)
		add(m, s, c, prev0, prev1, v1, Mesh.TUBE, c, axis)
		add(m, s, c, prev0, v1, v0, Mesh.TUBE, c, axis)
		add(m, s, c, cap0, prev0, v0, Mesh.FLAT, ZERO, ZERO)
		add(m, s, c, cap1, prev1, v1, Mesh.FLAT, ZERO, ZERO)
		prev0, prev1 = v0, v1
	end
end

-- A ball piece is an ellipsoid filling its size: the game builds it as a
-- block with a sphere SpecialMesh, since a Roblox Ball part is always round.
local function ball(m: Mesh, p: Piece.Piece, s: Style)
	local h = p.size / 2
	local c = p.at
	local function at(i: number, j: number): vector
		local phi = i / BALL_RINGS * math.pi
		local theta = j / BALL_SEGMENTS * 2 * math.pi
		local ring = math.sin(phi)
		local v = vector.create(
			ring * math.cos(theta) * h.x,
			math.cos(phi) * h.y,
			ring * math.sin(theta) * h.z
		)
		return c + Piece.turn(p.rot, v)
	end
	for i = 0, BALL_RINGS - 1 do
		for j = 0, BALL_SEGMENTS - 1 do
			local a, b = at(i, j), at(i, j + 1)
			local d, e = at(i + 1, j), at(i + 1, j + 1)
			add(m, s, c, a, b, e, Mesh.SPHERE, c, ZERO)
			add(m, s, c, a, e, d, Mesh.SPHERE, c, ZERO)
		end
	end
end

-- Appends one piece's triangles to m.
function Mesh.add_piece(m: Mesh, p: Piece.Piece)
	local style: Style = {
		color = Mesh.color(p.color),
		glow = p.glow == true,
		alpha = p.alpha or 0,
		casts = Piece.casts_shadow(p),
		mat = if p.material then Mesh.MATERIALS[p.material] or 0 else 0,
	}
	if p.shape == "block" then
		block(m, p, style)
	elseif p.shape == "wedge" then
		wedge(m, p, style)
	elseif p.shape == "cylinder" then
		cylinder(m, p, style)
	elseif p.shape == "ball" then
		ball(m, p, style)
	else
		error(`raster_mesh: unknown shape "{p.shape}" on piece "{p.name}"`)
	end
end

function Mesh.build(pieces: { Piece.Piece }): Mesh
	local m = Mesh.new()
	for _, p in pieces do
		Mesh.add_piece(m, p)
	end
	return m
end

return Mesh
