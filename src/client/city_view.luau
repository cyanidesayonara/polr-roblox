--!strict
-- Builds the dressed city (src/client/city/, pure pieces) out of anchored
-- parts, sets the light, and hands back what the ambient script moves. The
-- plaça and its streets are built at once, the buildings a slice a frame,
-- so joining never hitches for long. A ball piece is an ellipsoid: a block
-- with a sphere SpecialMesh, since a Ball part is always round.
local Lighting = game:GetService("Lighting")

local City = require("./city/city")
local Piece = require("./city/piece")

local CityView = {}

local BUILD_FIRST = 900 -- pieces built at once: the plaça and its streets
local BUILD_SLICE = 450 -- pieces a frame after that
local SIGN_PIXELS = 40 -- per stud on shop signs
local CLOCK_TIME = 14.5 -- south-southwest sun, as tools/lib/raster.luau draws it

export type Built = {
	folder: Folder,
	fades: { BasePart }, -- canopies that fade when they hide the pair
	airy: { BasePart }, -- strung overhead: thin out over the pair
	sways: { [string]: { BasePart } }, -- by Piece.sway
	rest: { [BasePart]: CFrame }, -- each swaying part's own pose
}

local function rotation(rot: vector?): CFrame
	if rot == nil then
		return CFrame.identity
	end
	return CFrame.fromEulerAnglesYXZ(rot.x, rot.y, rot.z)
end

local function sign_gui(part: BasePart, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SIGN_PIXELS
	gui.LightInfluence = 0.6
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = label
	label.Parent = gui
	gui.Parent = part
end

local function make(p: Piece.Piece, parent: Instance): BasePart
	local part: BasePart
	if p.shape == "wedge" then
		part = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		if p.shape == "cylinder" then
			block.Shape = Enum.PartType.Cylinder
		end
		part = block
	end
	part.Name = p.name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = Piece.casts_shadow(p)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = Vector3.new(p.size.x, p.size.y, p.size.z)
	part.CFrame = CFrame.new(p.at.x, p.at.y, p.at.z) * rotation(p.rot)
	part.Color = Color3.fromHex(p.color)
	if p.glow then
		part.Material = Enum.Material.Neon
	elseif p.material then
		part.Material = (Enum.Material :: any)[p.material]
	else
		part.Material = Enum.Material.SmoothPlastic
	end
	part.Transparency = p.alpha or 0
	if p.shape == "ball" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	if p.light then
		local light = Instance.new("PointLight")
		light.Range = p.light.range
		light.Brightness = p.light.brightness
		light.Color = Color3.fromHex(p.light.color)
		light.Parent = part
	end
	if p.sign then
		sign_gui(part, p.sign.text, Color3.fromHex(p.sign.color))
	end
	part.Parent = parent
	return part
end

-- Lighting children of these classes are cleared before the city's own.
local REPLACED_EFFECTS = {
	"Atmosphere",
	"BloomEffect",
	"BlurEffect",
	"ColorCorrectionEffect",
	"DepthOfFieldEffect",
	"SunRaysEffect",
}

-- Afternoon in Barcelona: a high warm sun, navy-tinted shade, a little haze
-- and soft clouds. All built in, no assets.
function CityView.light()
	Lighting.ClockTime = CLOCK_TIME
	Lighting.GeographicLatitude = 41.4
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromHex("#4a5470")
	Lighting.OutdoorAmbient = Color3.fromHex("#8f99b4")
	Lighting.ColorShift_Top = Color3.fromHex("#fff1d6")
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.25
	Lighting.ShadowSoftness = 0.35
	Lighting.GlobalShadows = true
	-- The place template ships its own haze and post effects; two
	-- Atmospheres leave the engine to pick one and two Blooms stack, so
	-- everything of these classes goes before the city's own are made.
	for _, child in Lighting:GetChildren() do
		for _, class in REPLACED_EFFECTS do
			if child:IsA(class) then
				child:Destroy()
				break
			end
		end
	end
	local function effect<T>(class: string, name: string): T
		local e = Instance.new(class :: any)
		e.Name = name
		e.Parent = Lighting
		return e :: any
	end
	local atmosphere = effect("Atmosphere", "PlacaAtmosphere") :: Atmosphere
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromHex("#f2e2c4")
	atmosphere.Decay = Color3.fromHex("#9cb3c9")
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.4
	local grade = effect("ColorCorrectionEffect", "PlacaGrade") :: ColorCorrectionEffect
	-- Mild, and a touch down: on the lower graphics qualities nothing softens
	-- the highlights, and a stronger grade washes out the pale paving and the
	-- white dogs on it.
	grade.Saturation = 0.06
	grade.Contrast = 0.05
	grade.Brightness = -0.02
	grade.TintColor = Color3.fromHex("#fff6ea")
	local bloom = effect("BloomEffect", "PlacaBloom") :: BloomEffect
	bloom.Intensity = 0.35
	bloom.Size = 20
	bloom.Threshold = 1.6
	local rays = effect("SunRaysEffect", "PlacaRays") :: SunRaysEffect
	rays.Intensity = 0.04
	rays.Spread = 0.6
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.42
		clouds.Density = 0.55
		clouds.Color = Color3.fromHex("#fff7ea")
		clouds.Parent = terrain
	end
end

-- Builds the city round the layout's solids under parent, with the
-- Christmas lights up when festive. The plaça and
-- streets are there when this returns; the buildings follow over a few
-- frames (Built's lists fill as they come).
function CityView.build(solids: { any }, parent: Instance, festive: boolean?): Built
	CityView.light()
	local folder = Instance.new("Folder")
	folder.Name = "City"
	folder.Parent = parent
	local built: Built = { folder = folder, fades = {}, airy = {}, sways = {}, rest = {} }
	local pieces = City.build(solids, festive)
	local function one(p: Piece.Piece)
		local part = make(p, folder)
		if p.fade then
			table.insert(built.fades, part)
		end
		if p.airy then
			table.insert(built.airy, part)
		end
		if p.sway then
			local list = built.sways[p.sway]
			if list == nil then
				list = {}
				built.sways[p.sway] = list
			end
			table.insert(list, part)
			built.rest[part] = part.CFrame
		end
	end
	for i = 1, math.min(BUILD_FIRST, #pieces) do
		one(pieces[i])
	end
	task.spawn(function()
		local i = BUILD_FIRST + 1
		while i <= #pieces do
			task.wait()
			for k = i, math.min(i + BUILD_SLICE - 1, #pieces) do
				one(pieces[k])
			end
			i += BUILD_SLICE
		end
		folder:SetAttribute("Parts", #pieces)
	end)
	return built
end

return CityView
