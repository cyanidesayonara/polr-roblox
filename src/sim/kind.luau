--!strict
-- One kind of placed thing and what every system needs to know about it:
-- what the rope does on contact, what bodies do, its shape. Physics, the
-- rope and drawing all read this record and nothing else. The words match
-- PoLR 2's data/registry.json, so its records copy over unchanged.

export type Shape = "pole" | "bar" | "box" | "ground"
-- What the rope does on contact: wraps round it, snags on it (grips until
-- hauled), slips along it, or passes through.
export type Rope = "wrap" | "snag" | "slip" | "none"
-- What bodies do on contact. "low" blocks bodies but a dog can be flung over.
export type Body = "solid" | "low" | "walk_through"

export type Kind = {
	id: string,
	shape: Shape,
	rope: Rope,
	body: Body,
	-- Default dimensions for props: pole and bar radius, height, box size.
	radius: number,
	height: number,
	size: vector,
	-- Wall thickness for kinds laid along a barrier polyline.
	thickness: number,
	color: string,
	-- A loose thing knocked about by presentation only: walk-through and
	-- rope none, so the sim never sees it.
	loose: boolean,
	mass: number, -- kg, loose kinds only
}

local Kind = {}

function Kind.new(id: string, shape: Shape, rope: Rope, body: Body?): Kind
	return {
		id = id,
		shape = shape,
		rope = rope,
		body = body or "solid",
		radius = 0,
		height = 0,
		size = vector.zero,
		thickness = 0,
		color = "#888888",
		loose = false,
		mass = 0,
	}
end

-- Blocks bodies, and so has a collider.
function Kind.is_solid(k: Kind): boolean
	return k.shape == "ground" or k.body ~= "walk_through"
end

return Kind
