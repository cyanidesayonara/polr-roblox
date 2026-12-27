--!strict
-- One drawn part of the dressed world, as plain data. Pure Luau (no Roblox
-- globals), so the city can be built, checked and rendered under Lune; the
-- client's builder turns each piece into a Part. Meters (a sim meter is a
-- stud); x east, y up, z south.
local Piece = {}

-- block, cylinder (its axis is x, as Roblox's), ball, or wedge (Roblox's
-- WedgePart: full height at its back, +z, sloping down to its front, -z).
export type Shape = "block" | "cylinder" | "ball" | "wedge"

export type Light = { range: number, brightness: number, color: string }

export type Piece = {
	name: string,
	shape: Shape,
	size: vector,
	at: vector, -- center
	-- Euler angles in radians, applied as CFrame.fromEulerAnglesYXZ(x, y, z):
	-- yaw about y first, then pitch about x, then roll about z.
	rot: vector?,
	color: string, -- "#rrggbb"
	material: string?, -- an Enum.Material name; SmoothPlastic when nil
	glow: boolean?, -- Neon
	alpha: number?, -- transparency, 0 to 1
	light: Light?,
	-- Ambient pieces the client may move (water, laundry, awnings): the
	-- builder tags them with this so the ambient animator can find them.
	sway: string?,
	-- Fades out while it hides this player's pair from the camera (tree
	-- canopies over the plaça).
	fade: boolean?,
	-- Strung over the plaça: thins out near the line from the camera to this
	-- player's pair, so lights and pennants never hide the play.
	airy: boolean?,
	-- Words painted on the piece's front face (local -z), for shop signs.
	sign: { text: string, color: string }?,
}

function Piece.make(
	list: { Piece },
	name: string,
	shape: Shape,
	size: vector,
	at: vector,
	color: string,
	material: string?,
	rot: vector?
): Piece
	local p: Piece = {
		name = name,
		shape = shape,
		size = size,
		at = at,
		rot = rot,
		color = color,
		material = material,
	}
	table.insert(list, p)
	return p
end

-- A block standing on the ground at (x, z) with its base at y0.
function Piece.box(
	list: { Piece },
	name: string,
	x: number,
	y0: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
	material: string?
): Piece
	return Piece.make(
		list,
		name,
		"block",
		vector.create(sx, sy, sz),
		vector.create(x, y0 + sy / 2, z),
		color,
		material
	)
end

-- An upright cylinder of radius r and height h with its base at y0.
function Piece.post(
	list: { Piece },
	name: string,
	x: number,
	y0: number,
	z: number,
	r: number,
	h: number,
	color: string,
	material: string?
): Piece
	return Piece.make(
		list,
		name,
		"cylinder",
		vector.create(h, r * 2, r * 2),
		vector.create(x, y0 + h / 2, z),
		color,
		material,
		vector.create(0, 0, math.pi / 2)
	)
end

-- Rotates offset by the piece's Euler angles (YXZ order), for tests and the
-- preview renderer, which must agree with CFrame.fromEulerAnglesYXZ.
function Piece.turn(rot: vector?, v: vector): vector
	if rot == nil then
		return v
	end
	local cx, sx = math.cos(rot.x), math.sin(rot.x)
	local cy, sy = math.cos(rot.y), math.sin(rot.y)
	local cz, sz = math.cos(rot.z), math.sin(rot.z)
	-- Rz first
	local x1 = v.x * cz - v.y * sz
	local y1 = v.x * sz + v.y * cz
	local z1 = v.z
	-- then Rx
	local y2 = y1 * cx - z1 * sx
	local z2 = y1 * sx + z1 * cx
	-- then Ry
	local x3 = x1 * cy + z2 * sy
	local z3 = -x1 * sy + z2 * cy
	return vector.create(x3, y2, z3)
end

-- The inverse of turn: a world offset in the piece's own axes.
function Piece.unturn(rot: vector?, v: vector): vector
	if rot == nil then
		return v
	end
	local cx, sx = math.cos(rot.x), math.sin(rot.x)
	local cy, sy = math.cos(rot.y), math.sin(rot.y)
	local cz, sz = math.cos(rot.z), math.sin(rot.z)
	-- Ry inverse
	local x1 = v.x * cy - v.z * sy
	local z1 = v.x * sy + v.z * cy
	local y1 = v.y
	-- Rx inverse
	local y2 = y1 * cx + z1 * sx
	local z2 = -y1 * sx + z1 * cx
	-- Rz inverse
	local x3 = x1 * cz + y2 * sz
	local y3 = -x1 * sz + y2 * cz
	return vector.create(x3, y3, z2)
end

-- Whether the segment from a to b passes through the piece's box (a ball's
-- and a cylinder's box too: errs toward hitting).
function Piece.hits_segment(p: Piece, a: vector, b: vector): boolean
	local la = Piece.unturn(p.rot, a - p.at)
	local d = Piece.unturn(p.rot, b - p.at) - la
	local h = p.size / 2
	local t0, t1 = 0, 1
	for _, axis in { "x", "y", "z" } do
		local o = (la :: any)[axis]
		local dd = (d :: any)[axis]
		local e = (h :: any)[axis]
		if math.abs(dd) < 1e-9 then
			if o < -e or o > e then
				return false
			end
		else
			local u0 = (-e - o) / dd
			local u1 = (e - o) / dd
			if u0 > u1 then
				u0, u1 = u1, u0
			end
			t0 = math.max(t0, u0)
			t1 = math.min(t1, u1)
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end

-- The piece's eight box corners in world space (a ball's and a cylinder's
-- bounding box).
function Piece.corners(p: Piece): { vector }
	local h = p.size / 2
	local out = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local local_v = vector.create(sx * h.x, sy * h.y, sz * h.z)
				table.insert(out, p.at + Piece.turn(p.rot, local_v))
			end
		end
	end
	return out
end

-- Whether the piece casts a shadow: thin strings, flat inlays, see-through
-- glass and glowing lamps do not, which keeps stray lines off the paving and
-- saves the phone the work.
function Piece.casts_shadow(p: Piece): boolean
	local s = p.size
	if math.min(s.x, s.y, s.z) < 0.05 and p.shape ~= "wedge" then
		return false
	end
	if p.shape == "block" and s.y < 0.03 then
		return false
	end
	return not p.glow and (p.alpha or 0) < 0.3
end

-- A thin bar from a to b.
function Piece.bar(
	list: { Piece },
	name: string,
	a: vector,
	b: vector,
	thick: number,
	color: string
): Piece
	local d = b - a
	local flat = math.sqrt(d.x * d.x + d.z * d.z)
	return Piece.make(
		list,
		name,
		"block",
		vector.create(vector.magnitude(d), thick, thick),
		(a + b) / 2,
		color,
		"SmoothPlastic",
		vector.create(0, math.atan2(-d.z, d.x), math.atan2(d.y, flat))
	)
end

-- The point t (0 to 1) along a string hung from a to b, sagging sag.
function Piece.hang(a: vector, b: vector, t: number, sag: number): vector
	return a + (b - a) * t - vector.create(0, sag * 4 * t * (1 - t), 0)
end

-- World-space axis-aligned bounds of the piece: min and max.
function Piece.bounds(p: Piece): (vector, vector)
	local lo = vector.create(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, c in Piece.corners(p) do
		lo = vector.min(lo, c)
		hi = vector.max(hi, c)
	end
	return lo, hi
end

return Piece
