--!strict
-- The headless renderer (tools/lib/raster.luau): color, depth order,
-- orientation and PNG output on tiny images.
local Piece = require("../../src/client/city/piece")
local Raster = require("../../tools/lib/raster")
local T = require("../lib/t")

local W, H = 64, 48
local v = vector.create

-- Looking north along -z from 10 m south of the origin, eye 2 m up.
local FRONT: Raster.Camera = { eye = v(0, 2, 10), look = v(0, 2, 0), fov = 50 }

local function render(pieces: { Piece.Piece }, camera: Raster.Camera?): Raster.Image
	return (Raster.render(pieces, { camera = camera or FRONT, width = W, height = H }))
end

local function block(list: { Piece.Piece }, at: vector, size: vector, color: string)
	Piece.make(list, "block", "block", size, at, color)
end

-- Pixel bounds where img differs from the empty-scene render.
local function covered(img: Raster.Image, empty: Raster.Image): (number, number, number, number)
	local x0, y0, x1, y1 = math.huge, math.huge, -1, -1
	for y = 0, img.height - 1 do
		for x = 0, img.width - 1 do
			local r, g, b = Raster.pixel(img, x, y)
			local r0, g0, b0 = Raster.pixel(empty, x, y)
			if math.abs(r - r0) + math.abs(g - g0) + math.abs(b - b0) > 12 then
				x0, y0 = math.min(x0, x), math.min(y0, y)
				x1, y1 = math.max(x1, x), math.max(y1, y)
			end
		end
	end
	return x0, y0, x1, y1
end

T.test("a red block ahead makes the center pixel red", function()
	local list = {}
	block(list, v(0, 2, 0), v(2, 2, 2), "#e02020")
	local r, g, b = Raster.pixel(render(list), W // 2, H // 2)
	T.ok(r > 100 and r > g * 2 and r > b * 2, `center is red (got {r}, {g}, {b})`)
end)

T.test("a near blue block hides a far red one", function()
	local list = {}
	block(list, v(0, 2, 0), v(4, 4, 1), "#e02020")
	block(list, v(0, 2, 4), v(1, 1, 1), "#2040e0")
	local r, g, b = Raster.pixel(render(list), W // 2, H // 2)
	T.ok(b > r and b > g, `center is blue (got {r}, {g}, {b})`)
end)

T.test("an upright post projects taller than wide", function()
	local list = {}
	Piece.post(list, "post", 0, 0, 0, 0.2, 4, "#202020")
	local x0, y0, x1, y1 = covered(render(list), render({}))
	T.ok(x1 >= x0, "the post is drawn")
	T.ok(y1 - y0 > 3 * (x1 - x0), `taller than wide ({x1 - x0 + 1} x {y1 - y0 + 1} px)`)
end)

T.test("the game camera shows east on the right and north up the screen", function()
	local camera = Raster.game_camera(v(0, 0, 0))
	local empty = render({}, camera)
	local east = {}
	block(east, v(4, 0.5, 0), v(1, 1, 1), "#e02020")
	local ex0, _, ex1, _ = covered(render(east, camera), empty)
	T.ok(ex0 > W / 2, `east block right of center (x {ex0} to {ex1})`)
	local north = {}
	block(north, v(0, 0.5, -4), v(1, 1, 1), "#e02020")
	local _, ny0, _, ny1 = covered(render(north, camera), empty)
	T.ok(ny1 < H / 2, `north block above center (y {ny0} to {ny1})`)
end)

T.test("a block casts a shadow away from the sun", function()
	-- Seen from straight above so the shadow is not hidden by the block.
	local camera: Raster.Camera = { eye = v(0, 30, 0.01), look = v(0, 0, 0), fov = 40 }
	local list = {}
	block(list, v(0, -0.5, 0), v(30, 1, 30), "#c0c0c0")
	local lit = render(list, camera)
	block(list, v(0, 1, 0), v(1, 2, 1), "#c0c0c0")
	local img = render(list, camera)
	-- A ground point 2.5 m down-sun of the block, and one 2.5 m toward it.
	local px_per_m = (H / 2) / (30 * math.tan(math.rad(20)))
	local function at(p: vector): (number, number)
		return math.floor(W / 2 + p.x * px_per_m), math.floor(H / 2 + p.z * px_per_m)
	end
	local sun = vector.normalize(v(Raster.SUN.x, 0, Raster.SUN.z))
	local away = -sun * 2.5
	local toward = sun * 2.5
	local ax, ay = at(away)
	local tx, ty = at(toward)
	local r_lit = Raster.pixel(lit, ax, ay)
	local r_away = Raster.pixel(img, ax, ay)
	local r_toward = Raster.pixel(img, tx, ty)
	T.ok(r_away < r_lit * 0.8, `down-sun ground is shaded ({r_away} vs {r_lit})`)
	T.ok(r_toward > r_lit * 0.9, `up-sun ground stays lit ({r_toward} vs {r_lit})`)
end)

T.test("png output starts with the PNG signature and IHDR", function()
	local png = Raster.png(render({}))
	T.eq(string.sub(png, 1, 8), "\137PNG\r\n\26\n", "signature")
	T.eq(string.sub(png, 13, 16), "IHDR", "first chunk")
	local width, height = string.unpack(">I4I4", png, 17)
	T.eq(width, W, "width")
	T.eq(height, H, "height")
	T.eq(string.sub(png, -8, -5), "IEND", "last chunk")
end)

return T
