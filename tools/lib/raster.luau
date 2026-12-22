--!strict
--!native
-- A headless software renderer for the dressed world, so the city can be
-- looked at without Studio. Pieces in, an RGB image out: perspective
-- z-buffer, flat or smooth shading under a late-afternoon sun, an
-- orthographic shadow map, a sky gradient and distance haze.
--
-- Conventions match Roblox: x east, y up, z south; the game camera sits
-- up and south of its focus looking north, so east is screen right and
-- north is up the screen. Not a Roblox lighting match: a judging aid only.
local Mesh = require("./raster_mesh")
local Png = require("./png")

local Raster = {}

-- Camera, as src/client/camera_rig.luau.
local CAMERA_OFFSET = vector.create(0, 13, 10) -- m from the focus: up and south
local CAMERA_FOV = 50 -- degrees, vertical
local NEAR = 0.05 -- m
local DEFAULT_WIDTH = 1280
local DEFAULT_HEIGHT = 720

-- Sun: late afternoon, low from the west-southwest, warm.
-- Roughly Roblox's sun at the plaça's Lighting.ClockTime (14.5, latitude
-- 41.7): south-southwest and fairly high.
local SUN_HEADING = vector.create(-0.55, 0, 0.83) -- horizontal, toward the sun
local SUN_ELEVATION = 42 -- degrees
local SUN_COLOR = Mesh.color("#fff1d6")
local SUN_STRENGTH = 1.55
-- Ambient sky light; shade tints toward navy, never grey.
local SKY_LIGHT = Mesh.color("#6680bf")
local SKY_STRENGTH = 1
-- Share of the sky light a fully sunlit face loses, so sun stays warm.
local SKY_LIT_DROP = 0.6
local SKY_UP_SHARE = 0.3 -- extra ambient on up-facing faces
local SHADE_TINT = Mesh.color("#14203d")
local SHADE_TINT_AMOUNT = 0.18
local SHADE_FULL_SUN = 0.5 -- sun term at which a face counts fully lit
local GLOW_BOOST = 1.15
-- Highlights roll off above this instead of clipping.
local TONE_KNEE = 0.8

-- Shadow map.
local SHADOW_MAP_SIZE = 2048 -- texels a side
local SHADOW_MARGIN = 3 -- m around what the camera sees
local SHADOW_MAX_SPAN = 180 -- m; a wider view gets no shadows past this
local SHADOW_BIAS = 0.03 -- m
local SHADOW_NORMAL_OFFSET = 1.5 -- texels
local SHADOW_FIT_STEP = 4 -- px between samples when fitting the map

-- Sky and air.
local SKY_TOP = Mesh.color("#5d97d3")
local SKY_HORIZON = Mesh.color("#f2dcc2")
local SKY_CURVE = 0.6 -- elevation (sine) where the sky reaches SKY_TOP
local HAZE_COLOR = Mesh.color("#e6dccd")
local HAZE_DENSITY = 0.004 -- per m

-- Transparency.
local ALPHA_OPAQUE = 0.02 -- at or below: drawn opaque
local ALPHA_SKIP = 0.8 -- above: not drawn

-- Procedural material texture.
local TEXTURE_FADE = 45 -- m; texture fades out by this distance

export type Camera = { eye: vector, look: vector, fov: number }
export type Image = { width: number, height: number, data: buffer }
export type Options = {
	camera: Camera?,
	width: number?,
	height: number?,
	supersample: boolean?,
	shadows: boolean?,
	backdrop: string?, -- a plain color instead of the sky
}
export type Stats = {
	triangles: number,
	mesh_s: number,
	view_s: number,
	shadow_s: number,
	shade_s: number,
	total_s: number,
}

local UP = vector.create(0, 1, 0)
local SUN = vector.normalize(
	vector.normalize(SUN_HEADING) * math.cos(math.rad(SUN_ELEVATION))
		+ UP * math.sin(math.rad(SUN_ELEVATION))
)

Raster.SUN = SUN

-- The game camera for a focus point and zoom.
function Raster.game_camera(focus: vector, zoom: number?): Camera
	return { eye = focus + CAMERA_OFFSET * (zoom or 1), look = focus, fov = CAMERA_FOV }
end

-- Triangle setup shared by the fills, kept in module locals so the inner
-- loops allocate nothing. key(x, y) = kb + kx * x + ky * y.
local tx0, ty0, tx1, ty1, tx2, ty2 = 0, 0, 0, 0, 0, 0
local kx, ky, kb = 0, 0, 0
local ymin, ymax, xmin, xmax = 0, 0, 0, 0

local function setup(
	x0: number,
	y0: number,
	k0: number,
	x1: number,
	y1: number,
	k1: number,
	x2: number,
	y2: number,
	k2: number,
	w: number,
	h: number
): boolean
	local area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
	if area == 0 or area ~= area then
		return false
	end
	if area < 0 then
		x1, y1, k1, x2, y2, k2 = x2, y2, k2, x1, y1, k1
		area = -area
	end
	ymin = math.max(0, math.ceil(math.min(y0, y1, y2) - 0.5))
	ymax = math.min(h - 1, math.floor(math.max(y0, y1, y2) - 0.5))
	xmin = math.max(0, math.ceil(math.min(x0, x1, x2) - 0.5))
	xmax = math.min(w - 1, math.floor(math.max(x0, x1, x2) - 0.5))
	if ymin > ymax or xmin > xmax then
		return false
	end
	local d1, d2 = k1 - k0, k2 - k0
	kx = (d1 * (y2 - y0) - d2 * (y1 - y0)) / area
	ky = (d2 * (x1 - x0) - d1 * (x2 - x0)) / area
	kb = k0 - kx * x0 - ky * y0
	tx0, ty0, tx1, ty1, tx2, ty2 = x0, y0, x1, y1, x2, y2
	return true
end

-- Narrows [lo, hi] to where edge p -> q has the inside on its left.
local function edge(
	lo: number,
	hi: number,
	px: number,
	py: number,
	qx: number,
	qy: number,
	y: number
): (number, number)
	local a = py - qy
	local b = (qx - px) * (y - py) + (qy - py) * px
	if a > 0 then
		return math.max(lo, -b / a), hi
	elseif a < 0 then
		return lo, math.min(hi, -b / a)
	elseif b < 0 then
		return 1, 0
	end
	return lo, hi
end

-- First and last pixel column covered on the row whose centers sit at y.
local function span(y: number): (number, number)
	local lo, hi = -math.huge, math.huge
	lo, hi = edge(lo, hi, tx0, ty0, tx1, ty1, y)
	lo, hi = edge(lo, hi, tx1, ty1, tx2, ty2, y)
	lo, hi = edge(lo, hi, tx2, ty2, tx0, ty0, y)
	if lo > hi then
		return 1, 0
	end
	return math.max(xmin, math.ceil(lo - 0.5)), math.min(xmax, math.floor(hi - 0.5))
end

-- Writes the set-up triangle into a depth buffer (larger key is nearer),
-- and its id into ids when given.
local function fill(depth: buffer, ids: buffer?, id: number, w: number)
	for py = ymin, ymax do
		local y = py + 0.5
		local x0, x1 = span(y)
		local row = py * w
		local kr = kb + ky * y
		if ids then
			for px = x0, x1 do
				local k = kr + kx * (px + 0.5)
				local o = (row + px) * 4
				if k > buffer.readf32(depth, o) then
					buffer.writef32(depth, o, k)
					buffer.writeu32(ids, o, id)
				end
			end
		else
			for px = x0, x1 do
				local k = kr + kx * (px + 0.5)
				local o = (row + px) * 4
				if k > buffer.readf32(depth, o) then
					buffer.writef32(depth, o, k)
				end
			end
		end
	end
end

-- View basis, set per render.
local eye = vector.create(0, 0, 0)
local fwd, right, up = vector.create(0, 0, -1), vector.create(1, 0, 0), UP
local cx, cy, focal = 0, 0, 1

-- Screen triangles from the last project(): x, y, 1/z for each corner.
local screen: { number } = table.create(18, 0)

local function put(i: number, v: vector)
	screen[i] = cx + v.x / v.z * focal
	screen[i + 1] = cy - v.y / v.z * focal
	screen[i + 2] = 1 / v.z
end

-- Projects a world triangle, clipped to the near plane; returns how many
-- screen triangles (0 to 2) it left in screen.
local function project(a: vector, b: vector, c: vector): number
	local da, db, dc = a - eye, b - eye, c - eye
	local va = vector.create(vector.dot(da, right), vector.dot(da, up), vector.dot(da, fwd))
	local vb = vector.create(vector.dot(db, right), vector.dot(db, up), vector.dot(db, fwd))
	local vc = vector.create(vector.dot(dc, right), vector.dot(dc, up), vector.dot(dc, fwd))
	local ina, inb, inc = va.z >= NEAR, vb.z >= NEAR, vc.z >= NEAR
	if ina and inb and inc then
		put(1, va)
		put(4, vb)
		put(7, vc)
		return 1
	elseif not (ina or inb or inc) then
		return 0
	end
	local poly = {}
	local verts = { va, vb, vc }
	for i = 1, 3 do
		local p, q = verts[i], verts[i % 3 + 1]
		local pin, qin = p.z >= NEAR, q.z >= NEAR
		if pin then
			table.insert(poly, p)
		end
		if pin ~= qin then
			table.insert(poly, p + (q - p) * ((NEAR - p.z) / (q.z - p.z)))
		end
	end
	put(1, poly[1])
	put(4, poly[2])
	put(7, poly[3])
	if #poly == 4 then
		put(10, poly[1])
		put(13, poly[3])
		put(16, poly[4])
		return 2
	end
	return 1
end

local function hash2(a: number, b: number): number
	local s = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return s - math.floor(s)
end

-- A brightness multiplier for material mat at world point p on a face
-- with normal n, seen from dist meters.
local function texture(mat: number, p: vector, n: vector, dist: number): number
	if mat == 0 or dist >= TEXTURE_FADE then
		return 1
	end
	local ax, ay, az = math.abs(n.x), math.abs(n.y), math.abs(n.z)
	local s, t
	if ay >= ax and ay >= az then
		s, t = p.x, p.z
	elseif ax >= az then
		s, t = p.z, p.y
	else
		s, t = p.x, p.y
	end
	local m = 1
	if mat == 1 or mat == 6 then -- brick, slate: staggered courses
		local course = if mat == 1 then 0.3 else 0.22
		local len = if mat == 1 then 0.7 else 0.4
		local row = math.floor(t / course)
		local ss = s + (row % 2) * len * 0.5
		local col = math.floor(ss / len)
		if t / course - row < 0.12 or ss / len - col < 0.05 then
			m = 0.8
		else
			m = 0.92 + 0.14 * hash2(row, col)
		end
	elseif mat == 2 then -- cobblestone
		local row = math.floor(t / 0.4)
		local ss = s + hash2(row, 7) * 0.4
		local col = math.floor(ss / 0.4)
		local ft, fs = t / 0.4 - row, ss / 0.4 - col
		if ft < 0.14 or fs < 0.14 then
			m = 0.76
		else
			m = 0.88 + 0.2 * hash2(row, col)
		end
	elseif mat == 3 then -- pavement: square slabs
		local fs, ft = s - math.floor(s), t - math.floor(t)
		if fs < 0.03 or ft < 0.03 then
			m = 0.86
		else
			m = 0.96 + 0.06 * hash2(math.floor(s), math.floor(t))
		end
	elseif mat == 4 then -- concrete, stone: speckle
		m = 0.97 + 0.06 * hash2(math.floor(s * 5), math.floor(t * 5))
	elseif mat == 5 then -- wood: planks along s
		local plank = math.floor(t / 0.2)
		if t / 0.2 - plank < 0.07 then
			m = 0.8
		else
			m = 0.9 + 0.15 * hash2(plank, math.floor(s / 1.6 + plank * 0.37))
		end
	elseif mat == 7 then -- grass
		m = 0.88 + 0.22 * hash2(math.floor(s * 3), math.floor(t * 3))
	end
	return 1 + (m - 1) * (1 - dist / TEXTURE_FADE)
end

local function sky(dir: vector): vector
	local e = math.clamp(dir.y / SKY_CURVE, 0, 1)
	return SKY_HORIZON + (SKY_TOP - SKY_HORIZON) * (e ^ 0.7)
end

local function clamp_byte(v: number): number
	if v > TONE_KNEE then
		local over = v - TONE_KNEE
		v = TONE_KNEE + over / (1 + over / (1 - TONE_KNEE))
	end
	return math.clamp(math.floor(v * 255 + 0.5), 0, 255)
end

-- Renders pieces; returns the image and timings.
function Raster.render(pieces: { any }, options: Options?): (Image, Stats)
	local opts: Options = options or {}
	local t_start = os.clock()
	local out_w = opts.width or DEFAULT_WIDTH
	local out_h = opts.height or DEFAULT_HEIGHT
	local ss = if opts.supersample then 2 else 1
	local w, h = out_w * ss, out_h * ss
	local cam = opts.camera or Raster.game_camera(vector.create(20, 0, 20))

	local mesh = Mesh.build(pieces)
	local t_mesh = os.clock()
	local A, B, C, N = mesh.a, mesh.b, mesh.c, mesh.n
	local COLOR, GLOW, ALPHA, MAT = mesh.color, mesh.glow, mesh.alpha, mesh.mat
	local KIND, CENTER, AXIS = mesh.kind, mesh.center, mesh.axis

	eye = cam.eye
	fwd = vector.normalize(cam.look - cam.eye)
	right = vector.cross(fwd, UP)
	if vector.magnitude(right) < 1e-6 then
		right = vector.create(1, 0, 0)
	end
	right = vector.normalize(right)
	up = vector.cross(right, fwd)
	cx, cy = w / 2, h / 2
	focal = (h / 2) / math.tan(math.rad(cam.fov) / 2)

	-- Visibility: nearest 1/z and triangle id per pixel (0 is sky).
	local depth = buffer.create(w * h * 4)
	local ids = buffer.create(w * h * 4)
	local glass: { number } = {}
	for t = 1, mesh.count do
		local alpha = ALPHA[t]
		if alpha > ALPHA_SKIP then
			continue
		end
		if alpha > ALPHA_OPAQUE then
			table.insert(glass, t)
			continue
		end
		local a = A[t]
		if vector.dot(N[t], a - eye) >= 0 then
			continue
		end
		local count = project(a, B[t], C[t])
		for k = 0, count - 1 do
			local o = k * 9
			if
				setup(
					screen[o + 1],
					screen[o + 2],
					screen[o + 3],
					screen[o + 4],
					screen[o + 5],
					screen[o + 6],
					screen[o + 7],
					screen[o + 8],
					screen[o + 9],
					w,
					h
				)
			then
				fill(depth, ids, t, w)
			end
		end
	end
	local t_view = os.clock()

	local function ray(px: number, py: number): vector
		return right * ((px + 0.5 - cx) / focal) - up * ((py + 0.5 - cy) / focal) + fwd
	end

	-- Shadow map, fitted to what the camera sees.
	local lf = -SUN
	local lr = vector.normalize(vector.cross(lf, UP))
	local lu = vector.cross(lr, lf)
	local smap: buffer? = nil
	local umin, vmin, texu, texv = 0, 0, 1, 1
	if opts.shadows ~= false then
		local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
		for py = 0, h - 1, SHADOW_FIT_STEP do
			for px = 0, w - 1, SHADOW_FIT_STEP do
				local o = (py * w + px) * 4
				if buffer.readu32(ids, o) ~= 0 then
					local p = eye + ray(px, py) / buffer.readf32(depth, o)
					local u, v = vector.dot(p, lr), vector.dot(p, lu)
					u0, u1 = math.min(u0, u), math.max(u1, u)
					v0, v1 = math.min(v0, v), math.max(v1, v)
				end
			end
		end
		if u0 <= u1 then
			local mu, mv = vector.dot(cam.look, lr), vector.dot(cam.look, lu)
			local half = SHADOW_MAX_SPAN / 2
			u0 = math.max(u0 - SHADOW_MARGIN, mu - half)
			u1 = math.min(u1 + SHADOW_MARGIN, mu + half)
			v0 = math.max(v0 - SHADOW_MARGIN, mv - half)
			v1 = math.min(v1 + SHADOW_MARGIN, mv + half)
		end
		if u0 < u1 and v0 < v1 then
			local size = SHADOW_MAP_SIZE
			umin, vmin = u0, v0
			texu, texv = (u1 - u0) / size, (v1 - v0) / size
			local map = buffer.create(size * size * 4)
			for i = 0, size * size - 1 do
				buffer.writef32(map, i * 4, -1e30)
			end
			for t = 1, mesh.count do
				if not mesh.casts[t] then
					continue
				end
				local a, b, c = A[t], B[t], C[t]
				if
					setup(
						(vector.dot(a, lr) - umin) / texu,
						(vector.dot(a, lu) - vmin) / texv,
						vector.dot(a, SUN),
						(vector.dot(b, lr) - umin) / texu,
						(vector.dot(b, lu) - vmin) / texv,
						vector.dot(b, SUN),
						(vector.dot(c, lr) - umin) / texu,
						(vector.dot(c, lu) - vmin) / texv,
						vector.dot(c, SUN),
						size,
						size
					)
				then
					fill(map, nil, 0, size)
				end
			end
			smap = map
		end
	end
	local t_shadow = os.clock()

	-- Fraction of sunlight reaching p (0 to 1), with 2x2 filtering.
	local texel = math.max(texu, texv)
	local function sunlight(p: vector, n: vector): number
		local map = smap
		if map == nil then
			return 1
		end
		local q = p + n * (texel * SHADOW_NORMAL_OFFSET)
		local fu = (vector.dot(q, lr) - umin) / texu - 0.5
		local fv = (vector.dot(q, lu) - vmin) / texv - 0.5
		local iu, iv = math.floor(fu), math.floor(fv)
		local size = SHADOW_MAP_SIZE
		if iu < 0 or iv < 0 or iu >= size - 1 or iv >= size - 1 then
			return 1
		end
		local key = vector.dot(q, SUN) + SHADOW_BIAS
		local o = (iv * size + iu) * 4
		local s00 = if buffer.readf32(map, o) > key then 0 else 1
		local s10 = if buffer.readf32(map, o + 4) > key then 0 else 1
		local s01 = if buffer.readf32(map, o + size * 4) > key then 0 else 1
		local s11 = if buffer.readf32(map, o + size * 4 + 4) > key then 0 else 1
		local au, av = fu - iu, fv - iv
		return (s00 * (1 - au) + s10 * au) * (1 - av) + (s01 * (1 - au) + s11 * au) * av
	end

	local function shade(t: number, p: vector, dist: number): vector
		local col = COLOR[t]
		local res
		if GLOW[t] then
			res = col * GLOW_BOOST
		else
			local kind = KIND[t]
			local n = N[t]
			if kind == Mesh.SPHERE then
				n = vector.normalize(p - CENTER[t])
			elseif kind == Mesh.TUBE then
				local d = p - CENTER[t]
				local ax = AXIS[t]
				n = vector.normalize(d - ax * vector.dot(d, ax))
			end
			local ndl = vector.dot(n, SUN)
			local sun = 0
			if ndl > 0 then
				sun = ndl * sunlight(p, N[t])
			end
			local lit = math.min(1, sun / SHADE_FULL_SUN)
			local sky_share = (1 - SKY_UP_SHARE + SKY_UP_SHARE * n.y) * (1 - SKY_LIT_DROP * lit)
			local light = SUN_COLOR * (sun * SUN_STRENGTH) + SKY_LIGHT * (SKY_STRENGTH * sky_share)
			res = col * light * texture(MAT[t], p, n, dist)
			res += (SHADE_TINT - res) * (SHADE_TINT_AMOUNT * (1 - lit))
		end
		return res + (HAZE_COLOR - res) * (1 - math.exp(-dist * HAZE_DENSITY))
	end

	-- Shade every pixel into a float color buffer.
	local color = buffer.create(w * h * 12)
	local plain = if options and options.backdrop then Mesh.color(options.backdrop) else nil
	for py = 0, h - 1 do
		for px = 0, w - 1 do
			local i = py * w + px
			local id = buffer.readu32(ids, i * 4)
			local dir = ray(px, py)
			local res
			if id == 0 then
				res = plain or sky(vector.normalize(dir))
			else
				local z = 1 / buffer.readf32(depth, i * 4)
				res = shade(id, eye + dir * z, z * vector.magnitude(dir))
			end
			buffer.writef32(color, i * 12, res.x)
			buffer.writef32(color, i * 12 + 4, res.y)
			buffer.writef32(color, i * 12 + 8, res.z)
		end
	end

	-- Translucent triangles, far to near, blended over the opaque image.
	local far: { [number]: number } = {}
	for _, t in glass do
		far[t] = vector.dot((A[t] + B[t] + C[t]) / 3 - eye, fwd)
	end
	table.sort(glass, function(x, y)
		return far[x] > far[y]
	end)
	for _, t in glass do
		local a = A[t]
		if vector.dot(N[t], a - eye) >= 0 then
			continue
		end
		local keep = 1 - ALPHA[t]
		local count = project(a, B[t], C[t])
		for k = 0, count - 1 do
			local o = k * 9
			if
				not setup(
					screen[o + 1],
					screen[o + 2],
					screen[o + 3],
					screen[o + 4],
					screen[o + 5],
					screen[o + 6],
					screen[o + 7],
					screen[o + 8],
					screen[o + 9],
					w,
					h
				)
			then
				continue
			end
			for py = ymin, ymax do
				local y = py + 0.5
				local x0, x1 = span(y)
				for px = x0, x1 do
					local key = kb + ky * y + kx * (px + 0.5)
					local i = py * w + px
					if key > buffer.readf32(depth, i * 4) then
						local dir = ray(px, py)
						local res = shade(t, eye + dir / key, vector.magnitude(dir) / key)
						local ci = i * 12
						local r0 = buffer.readf32(color, ci)
						local g0 = buffer.readf32(color, ci + 4)
						local b0 = buffer.readf32(color, ci + 8)
						buffer.writef32(color, ci, r0 + (res.x - r0) * keep)
						buffer.writef32(color, ci + 4, g0 + (res.y - g0) * keep)
						buffer.writef32(color, ci + 8, b0 + (res.z - b0) * keep)
					end
				end
			end
		end
	end

	-- Box-filter down to the output size.
	local data = buffer.create(out_w * out_h * 3)
	local inv = 1 / (ss * ss)
	for oy = 0, out_h - 1 do
		for ox = 0, out_w - 1 do
			local r, g, b = 0, 0, 0
			for sy = 0, ss - 1 do
				for sx = 0, ss - 1 do
					local ci = ((oy * ss + sy) * w + ox * ss + sx) * 12
					r += buffer.readf32(color, ci)
					g += buffer.readf32(color, ci + 4)
					b += buffer.readf32(color, ci + 8)
				end
			end
			local o = (oy * out_w + ox) * 3
			buffer.writeu8(data, o, clamp_byte(r * inv))
			buffer.writeu8(data, o + 1, clamp_byte(g * inv))
			buffer.writeu8(data, o + 2, clamp_byte(b * inv))
		end
	end
	local t_end = os.clock()

	local stats: Stats = {
		triangles = mesh.count,
		mesh_s = t_mesh - t_start,
		view_s = t_view - t_mesh,
		shadow_s = t_shadow - t_view,
		shade_s = t_end - t_shadow,
		total_s = t_end - t_start,
	}
	return { width = out_w, height = out_h, data = data }, stats
end

-- The 0..255 RGB of pixel (x, y), counted from the top left.
function Raster.pixel(img: Image, x: number, y: number): (number, number, number)
	local o = (y * img.width + x) * 3
	return buffer.readu8(img.data, o),
		buffer.readu8(img.data, o + 1),
		buffer.readu8(img.data, o + 2)
end

-- Tiles same-sized images into a grid, cols wide, row by row.
function Raster.sheet(images: { Image }, cols: number): Image
	local tw, th = images[1].width, images[1].height
	local rows = math.ceil(#images / cols)
	local width, height = tw * cols, th * rows
	local data = buffer.create(width * height * 3)
	for i, img in images do
		local gx, gy = (i - 1) % cols, (i - 1) // cols
		for y = 0, th - 1 do
			buffer.copy(data, ((gy * th + y) * width + gx * tw) * 3, img.data, y * tw * 3, tw * 3)
		end
	end
	return { width = width, height = height, data = data }
end

function Raster.png(img: Image): string
	return Png.encode(img.width, img.height, img.data)
end

return Raster
