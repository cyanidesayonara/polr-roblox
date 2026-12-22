--!strict
-- Renders the dressed world to a PNG without Studio, through the headless
-- renderer in tools/lib/raster.luau. Run from the repo root:
--   lune run tools/render                      -- the city, game camera at 20,20
--   lune run tools/render --demo               -- a hand-made test scene
--   lune run tools/render --focus=20,6 --zoom=1.3
--   lune run tools/render --eye=-10,38,62 --look=20,0,18 --fov=45
--   lune run tools/render --sheet              -- six standard views in one PNG
--   lune run tools/render --festive            -- with the Christmas lights up
-- Flags: --width= --height= (default 1280x720; a sheet tile defaults to half
-- that), --ss (2x2 supersampling), --no-shadows, --out=path.png (default
-- out/render/city.png, or out/render/sheet.png with --sheet).
local fs = require("@lune/fs")
local process = require("@lune/process")
local Piece = require("../src/client/city/piece")
local Raster = require("./lib/raster")

local DEFAULT_FOCUS = vector.create(20, 0, 20)
local SHEET_COLS = 3
-- The sheet's views: game camera focus points (x, z), then a high overview.
local SHEET_FOCI = {
	{ 20, 20 }, -- center
	{ 20, 6 }, -- north wall
	{ 20, 34 }, -- south wall
	{ 6, 20 }, -- west wall
	{ 34, 20 }, -- east wall
}
local OVERVIEW: Raster.Camera = {
	eye = vector.create(-8, 36, 58),
	look = vector.create(20, 0, 18),
	fov = 50,
}

local flags: { [string]: string } = {}
for _, arg in process.args do
	local key, value = string.match(arg, "^%-%-([%w%-]+)=(.*)$")
	if key and value then
		flags[key] = value
	elseif string.sub(arg, 1, 2) == "--" then
		flags[string.sub(arg, 3)] = "true"
	else
		print(`unknown argument: {arg}`)
		process.exit(2)
	end
end

local function numbers(text: string, count: number, what: string): { number }
	local out = {}
	for part in string.gmatch(text, "[^,]+") do
		local n = tonumber(part)
		if n == nil then
			break
		end
		table.insert(out, n)
	end
	if #out ~= count then
		print(`--{what} wants {count} comma-separated numbers, got "{text}"`)
		process.exit(2)
	end
	return out
end

local function point(text: string, what: string): vector
	local n = numbers(text, 3, what)
	return vector.create(n[1], n[2], n[3])
end

-- A small scene that exercises every shape, material and orientation:
-- the tall brick block is north (away), the red cube east (screen right).
local function demo(): { Piece.Piece }
	local list: { Piece.Piece } = {}
	Piece.box(list, "ground", 20, -1, 20, 80, 1, 80, "#c9b79a", "Pavement")
	Piece.box(list, "street", 20, -0.95, 20, 6, 1, 40, "#9a948a", "Cobblestone")
	Piece.box(list, "north_house", 20, 0, 8, 14, 9, 5, "#c8734f", "Brick")
	Piece.box(list, "north_roof_ledge", 20, 9, 8, 14.6, 0.4, 5.6, "#efe6d6", "Concrete")
	Piece.box(list, "east_cube", 30, 0, 20, 3, 3, 3, "#d6402f")
	Piece.box(list, "west_wall", 9, 0, 20, 1, 2, 10, "#e8dcc3", "Slate")
	Piece.box(list, "bench_seat", 16, 0.4, 24, 2.2, 0.15, 0.6, "#8a5a33", "Wood")
	Piece.post(list, "lamp_post", 23, 0, 23, 0.12, 4, "#2c3442", "Metal")
	local lamp = Piece.make(
		list,
		"lamp_globe",
		"ball",
		vector.create(0.6, 0.6, 0.6),
		vector.create(23, 4.2, 23),
		"#ffd27a",
		"Neon"
	)
	lamp.glow = true
	Piece.make(
		list,
		"beach_ball",
		"ball",
		vector.create(1.6, 1.6, 1.6),
		vector.create(19, 0.8, 25),
		"#3d8fd6"
	)
	-- A wedge turned 35 degrees about y: its high back faces south-east.
	Piece.make(
		list,
		"ramp",
		"wedge",
		vector.create(3, 1.5, 4),
		vector.create(26, 0.75, 14),
		"#7fae5a",
		"Grass",
		vector.create(0, math.rad(35), 0)
	)
	-- A lying log: a cylinder along x.
	Piece.make(
		list,
		"log",
		"cylinder",
		vector.create(3, 0.6, 0.6),
		vector.create(14, 0.3, 17),
		"#6b4a2b",
		"Wood"
	)
	local glass = Piece.box(list, "glass_case", 24, 0, 27, 1.5, 2, 1.5, "#a9d8f0")
	glass.alpha = 0.5
	return list
end

local function load_city(): { Piece.Piece }?
	local ok, result = pcall(function()
		local City = (require :: any)("../src/client/city/city")
		local Layout = require("../src/sim/layout")
		local doc = require("../src/sim/layouts/grey_placa")
		return City.build(Layout.from_doc(doc).solids, flags.festive == "true")
	end)
	if not ok then
		print(`could not build the city (src/client/city/city.luau): {result}`)
		print("try --demo for the test scene")
		return nil
	end
	return result
end

local pieces: { Piece.Piece }?
if flags.demo then
	pieces = demo()
else
	pieces = load_city()
end
if pieces == nil then
	process.exit(1)
	return
end

local sheet = flags.sheet ~= nil
local width = tonumber(flags.width) or (if sheet then 640 else 1280)
local height = tonumber(flags.height) or (if sheet then 360 else 720)
local function options(camera: Raster.Camera): Raster.Options
	return {
		camera = camera,
		width = width,
		height = height,
		supersample = flags.ss ~= nil,
		shadows = flags["no-shadows"] == nil,
	}
end

local cameras: { Raster.Camera } = {}
if sheet then
	for _, f in SHEET_FOCI do
		table.insert(cameras, Raster.game_camera(vector.create(f[1], 0, f[2])))
	end
	table.insert(cameras, OVERVIEW)
elseif flags.eye then
	local eye = point(flags.eye, "eye")
	local look = if flags.look then point(flags.look, "look") else DEFAULT_FOCUS
	table.insert(cameras, { eye = eye, look = look, fov = tonumber(flags.fov) or 50 })
else
	local focus = DEFAULT_FOCUS
	if flags.focus then
		local f = numbers(flags.focus, 2, "focus")
		focus = vector.create(f[1], 0, f[2])
	end
	local camera = Raster.game_camera(focus, tonumber(flags.zoom) or 1)
	if flags.fov then
		camera.fov = tonumber(flags.fov) or camera.fov
	end
	table.insert(cameras, camera)
end

local images: { Raster.Image } = {}
for i, camera in cameras do
	local img, stats = Raster.render(pieces, options(camera))
	table.insert(images, img)
	print(
		string.format(
			"view %d: %d pieces, %d triangles, %dx%d%s: mesh %.2f s, view %.2f s, shadow %.2f s, shade %.2f s, total %.2f s",
			i,
			#pieces,
			stats.triangles,
			width,
			height,
			if flags.ss then " (2x2 ss)" else "",
			stats.mesh_s,
			stats.view_s,
			stats.shadow_s,
			stats.shade_s,
			stats.total_s
		)
	)
end

local image = if sheet then Raster.sheet(images, SHEET_COLS) else images[1]
local out = flags.out or (if sheet then "out/render/sheet.png" else "out/render/city.png")
local dir = string.match(out, "^(.*)/[^/]*$")
if dir and dir ~= "" and not fs.isDir(dir) then
	fs.writeDir(dir)
end
fs.writeFile(out, Raster.png(image))
print(`wrote {out} ({image.width}x{image.height})`)
