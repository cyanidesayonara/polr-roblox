--!strict
-- Every kind of placed thing, by id: what the rope does on contact, what
-- bodies do, and default sizes for props. Copied from PoLR 2's
-- data/registry.json (version 1); a layout may only place kinds listed here.
-- Loose kinds are drawn and knocked about by presentation only; the sim
-- never sees them.
local Kind = require("./kind")

type Entry = {
	id: string,
	shape: Kind.Shape,
	rope: Kind.Rope,
	body: Kind.Body,
	color: string,
	radius: number?,
	height: number?,
	thickness: number?,
	mass: number?,
	size: { number }?,
	loose: boolean?,
}

local ENTRIES: { Entry } = {
	{ id = "ground", shape = "ground", rope = "none", body = "walk_through", color = "#c9b99a" },
	{ id = "road", shape = "ground", rope = "none", body = "walk_through", color = "#5a5652" },
	{ id = "sidewalk", shape = "ground", rope = "none", body = "walk_through", color = "#b8aa94" },
	{ id = "building", shape = "box", rope = "slip", body = "solid", color = "#d9b48f" },
	{
		id = "perimeter",
		shape = "box",
		rope = "slip",
		body = "solid",
		color = "#8c7b6b",
		thickness = 0.4,
	},
	{
		id = "rail_fence",
		shape = "box",
		rope = "snag",
		body = "solid",
		color = "#3d4a3f",
		thickness = 0.08,
	},
	{
		id = "guardrail",
		shape = "box",
		rope = "slip",
		body = "solid",
		color = "#9aa0a4",
		thickness = 0.1,
	},
	{
		id = "retaining_wall",
		shape = "box",
		rope = "slip",
		body = "solid",
		color = "#a89276",
		thickness = 0.5,
	},
	{
		id = "canal_wall",
		shape = "box",
		rope = "slip",
		body = "solid",
		color = "#a89276",
		thickness = 0.5,
	},
	{
		id = "lamppost",
		shape = "pole",
		rope = "wrap",
		body = "solid",
		color = "#2f3b36",
		radius = 0.08,
		height = 4.5,
	},
	{
		id = "tree",
		shape = "pole",
		rope = "wrap",
		body = "solid",
		color = "#6b4f3a",
		radius = 0.18,
		height = 6.0,
	},
	{
		id = "bollard",
		shape = "pole",
		rope = "wrap",
		body = "solid",
		color = "#3a3a3a",
		radius = 0.1,
		height = 0.9,
	},
	{
		id = "hydrant",
		shape = "pole",
		rope = "wrap",
		body = "solid",
		color = "#b8352c",
		radius = 0.14,
		height = 0.7,
	},
	{
		id = "handrail",
		shape = "bar",
		rope = "slip",
		body = "low",
		color = "#4a4f52",
		radius = 0.04,
		height = 0.9,
	},
	{
		id = "bench",
		shape = "box",
		rope = "snag",
		body = "low",
		color = "#7a5a3c",
		size = { 1.8, 0.85, 0.6 },
	},
	{
		id = "bin",
		shape = "box",
		rope = "slip",
		body = "solid",
		color = "#4f6b3e",
		size = { 0.6, 1.0, 0.6 },
	},
	{
		id = "cafe_chair",
		shape = "box",
		rope = "snag",
		body = "low",
		color = "#c08a4a",
		size = { 0.45, 0.85, 0.45 },
	},
	{
		id = "flower_bed",
		shape = "box",
		rope = "none",
		body = "walk_through",
		color = "#5e8a4a",
		size = { 2.0, 0.25, 1.0 },
	},
	{
		id = "cafe_table",
		shape = "box",
		rope = "snag",
		body = "low",
		color = "#9a9a92",
		size = { 0.7, 0.75, 0.7 },
	},
	-- Not in PoLR 2's registry: the grey-box plaça's fountain, a basin the
	-- rope slides round and bodies stop at.
	{
		id = "fountain",
		shape = "box",
		rope = "slip",
		body = "solid",
		color = "#9fb4bd",
		size = { 3.0, 0.8, 3.0 },
	},
	{
		id = "kiosk",
		shape = "box",
		rope = "slip",
		body = "solid",
		color = "#5c6e7a",
		size = { 2.4, 2.6, 1.6 },
	},
	{
		id = "cup",
		shape = "pole",
		rope = "none",
		body = "walk_through",
		color = "#efe9dc",
		radius = 0.04,
		height = 0.1,
		mass = 0.15,
		loose = true,
	},
	{
		id = "bottle",
		shape = "pole",
		rope = "none",
		body = "walk_through",
		color = "#3f6b4a",
		radius = 0.035,
		height = 0.28,
		mass = 0.4,
		loose = true,
	},
	{
		id = "flower_pot",
		shape = "pole",
		rope = "none",
		body = "walk_through",
		color = "#b5643c",
		radius = 0.18,
		height = 0.4,
		mass = 4.0,
		loose = true,
	},
	{
		id = "traffic_cone",
		shape = "pole",
		rope = "none",
		body = "walk_through",
		color = "#e0662a",
		radius = 0.13,
		height = 0.5,
		mass = 1.0,
		loose = true,
	},
	{
		id = "cardboard_box",
		shape = "box",
		rope = "none",
		body = "walk_through",
		color = "#b08a5a",
		mass = 1.5,
		size = { 0.5, 0.4, 0.4 },
		loose = true,
	},
}

local Kinds: { [string]: Kind.Kind } = {}
for _, e in ENTRIES do
	local k = Kind.new(e.id, e.shape, e.rope, e.body)
	k.color = e.color
	k.radius = e.radius or 0
	k.height = e.height or 0
	k.thickness = e.thickness or 0
	k.mass = e.mass or 0
	k.loose = e.loose == true
	if e.size then
		k.size = vector.create(e.size[1], e.size[2], e.size[3])
	end
	Kinds[e.id] = table.freeze(k)
end

return table.freeze(Kinds)
