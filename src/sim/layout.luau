--!strict
-- A playable area built from a TownMapV2 document (PoLR 2
-- docs/specs/layout.md), as a decoded table: every placed thing as a Solid
-- with its kind record, and the named anchors gameplay binds to. Ported from
-- PoLR 2 sim/layout/layout.gd, building only; PoLR 2 validates its files, so
-- here a malformed document is an error.
local Kind = require("./kind")
local Kinds = require("./kinds")
local SimMath = require("./sim_math")
local Solid = require("./solid")

local FLOOR_HEIGHT = 3.2 -- m per storey
local SLAB = 0.2 -- m, thickness of ground, road and sidewalk slabs

export type Layout = {
	ground_y: number,
	solids: { Solid.Solid },
	-- Loose props: drawn and knocked about by presentation, never the sim.
	loose: { Solid.Solid },
	anchors: { [string]: vector },
}

local Layout = {}

local function kind_of(id: string): Kind.Kind
	local k = Kinds[id]
	if k == nil then
		error(`kind {id} is not in the registry`)
	end
	return k
end

local function add(lay: Layout, s: Solid.Solid)
	if s.kind.loose then
		table.insert(lay.loose, s)
	else
		table.insert(lay.solids, s)
	end
end

-- A point or pair from the document as a 2D vector: single precision, as
-- PoLR 2's Godot Vector2s are, so the solids come out bit for bit the same.
local function v2(x: number, y: number): vector
	return vector.create(x, y, 0)
end

local function pt(p: { number }): vector
	return v2(p[1], p[2])
end

-- TownMapV2 bounds {x0, x1, z0, z1} as a Godot Rect2: its position and
-- size, and its center, position + size * 0.5 in single precision.
local function rect(d: any): (vector, vector)
	local pos = v2(d.x0, d.z0)
	local size = v2(d.x1 - d.x0, d.z1 - d.z0)
	return pos + size * 0.5, size
end

local function surface(lay: Layout, s: any)
	local top = s.elevation or lay.ground_y
	if s.grade then
		top = (s.grade.at0 + s.grade.at1) * 0.5
	end
	local mid, size = rect(s)
	local c = vector.create(mid.x, top - SLAB * 0.5, mid.y)
	local h = vector.create(size.x * 0.5, SLAB * 0.5, size.y * 0.5)
	add(lay, Solid.make(s.id, kind_of("ground"), c, h))
end

local function road(lay: Layout, r: any)
	local cw = r.carriagewayWidth
	local left = r.sidewalkLeft
	local right = r.sidewalkRight
	local base = lay.ground_y - SLAB
	local road_half = v2(SLAB, cw) * 0.5
	local raised = v2(SLAB + r.curbHeight, 0) * 0.5
	for i = 1, #r.points - 1 do
		local a = pt(r.points[i])
		local e = pt(r.points[i + 1])
		local seg = `{r.id}/{i - 1}`
		add(lay, Solid.along(seg, kind_of("road"), a, e, base, road_half))
		-- Left is the side a walker facing from a to b has on their left:
		-- Godot's orthogonal(), (y, -x), normalized.
		local d = e - a
		local n = v2(d.y, -d.x)
		n /= vector.magnitude(n)
		if left > 0 then
			local o = n * (cw + left) * 0.5
			local hl = raised + v2(0, left * 0.5)
			add(lay, Solid.along(seg .. "/left", kind_of("sidewalk"), a + o, e + o, base, hl))
		end
		if right > 0 then
			local o = -n * (cw + right) * 0.5
			local hr = raised + v2(0, right * 0.5)
			add(lay, Solid.along(seg .. "/right", kind_of("sidewalk"), a + o, e + o, base, hr))
		end
	end
end

local function parcel(lay: Layout, p: any)
	local base = p.baseY or lay.ground_y
	local h = p.floors * FLOOR_HEIGHT
	local mid, size = rect(p)
	local c = vector.create(mid.x, base + h * 0.5, mid.y)
	local half = vector.create(size.x * 0.5, h * 0.5, size.y * 0.5)
	add(lay, Solid.make(p.id, kind_of("building"), c, half))
end

local function barrier(lay: Layout, b: any)
	local kind = kind_of(b.kind)
	local base = b.baseY or lay.ground_y
	local t = if kind.thickness > 0 then kind.thickness else 0.2
	local half = v2(b.height, t) * 0.5
	for i = 1, #b.points - 1 do
		local seg = `{b.id}/{i - 1}`
		add(lay, Solid.along(seg, kind, pt(b.points[i]), pt(b.points[i + 1]), base, half))
	end
end

local function prop(lay: Layout, p: any)
	local kind = kind_of(p.kind)
	local at = v2(p.x, p.z)
	local base = p.y or lay.ground_y
	local yaw = (p.yaw or 0) * (SimMath.PI / 180)
	if kind.shape == "pole" then
		local h = p.height or kind.height
		local c = vector.create(at.x, base + h * 0.5, at.y)
		add(lay, Solid.make(p.id, kind, c, vector.create(kind.radius, h * 0.5, kind.radius)))
	elseif kind.shape == "bar" then
		if p.to == nil then
			error(`prop {p.id}: a bar needs to: [x, z]`)
		end
		local y = p.height or kind.height
		local half = v2(kind.radius, kind.radius)
		add(lay, Solid.along(p.id, kind, at, pt(p.to), base + y - 2 * kind.radius, half))
	elseif kind.shape == "box" then
		local s = kind.size
		local c = vector.create(at.x, base + s.y * 0.5, at.y)
		add(lay, Solid.make(p.id, kind, c, s * 0.5, yaw))
	else
		error(`prop {p.id}: ground kinds are placed as surfaces, not props`)
	end
end

-- Builds a layout from a decoded TownMapV2 document.
function Layout.from_doc(doc: any): Layout
	local m = doc.manifest
	if m.version ~= 2 or m.units ~= "meters" then
		error("layout: manifest must be version 2 in meters")
	end
	local lay: Layout = { ground_y = m.groundY, solids = {}, loose = {}, anchors = {} }
	for _, d in doc.districts do
		for _, s in d.surfaces or {} do
			surface(lay, s)
		end
		for _, r in d.roads or {} do
			road(lay, r)
		end
		for _, p in d.parcels or {} do
			parcel(lay, p)
		end
		for _, b in d.barriers or {} do
			barrier(lay, b)
		end
		for _, p in d.props or {} do
			prop(lay, p)
		end
		for _, a in d.anchors or {} do
			local at = v2(a.x, a.z)
			lay.anchors[a.id] = vector.create(at.x, a.y or lay.ground_y, at.y)
		end
	end
	return lay
end

function Layout.solid(lay: Layout, id: string): Solid.Solid?
	for _, s in lay.solids do
		if s.id == id then
			return s
		end
	end
	return nil
end

function Layout.anchor(lay: Layout, id: string): vector
	local a: vector? = lay.anchors[id]
	if not a then
		error(`no anchor {id}`)
	end
	return a
end

-- The anchors prefix_0, prefix_1, ... in order, up to the first gap.
function Layout.route(lay: Layout, prefix: string): { vector }
	local out = {}
	while lay.anchors[`{prefix}_{#out}`] do
		table.insert(out, lay.anchors[`{prefix}_{#out}`])
	end
	return out
end

return Layout
