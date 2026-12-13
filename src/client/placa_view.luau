--!strict
-- The plaça (square) dressed in the POLR trencadís (broken-tile mosaic)
-- palette: warm panot-style paving, mosaic fountain, terracotta wall coping,
-- glowing lampposts, layered trees and festive Barcelona garland pennants
-- strung high between the four corner lampposts. Purely visual, anchored and
-- out of Roblox physics, which the sim does not use. A sim meter is a stud.
local Lighting = game:GetService("Lighting")
local Sim = game:GetService("ReplicatedStorage"):WaitForChild("Sim")
local Solid = require(Sim:WaitForChild("solid"))

local PlacaView = {}

local NAVY = Color3.fromHex("#14203d")
local DEEP = Color3.fromHex("#0b1430")
local SAFFRON = Color3.fromHex("#ffb020")
local TURQUOISE = Color3.fromHex("#1fc9b7")
local MAGENTA = Color3.fromHex("#e5487a")
local LEAF = Color3.fromHex("#8bcb3c")
local LEAF_DARK = Color3.fromHex("#69a62d")
local CREAM = Color3.fromHex("#fff1d6")
local STONE = Color3.fromHex("#e6dcc6")
local STONE_TRIM = Color3.fromHex("#d4c5a8")
local TERRACOTTA = Color3.fromHex("#c96a4b")
local WOOD = Color3.fromHex("#a66e3f")
local MOSAIC = { SAFFRON, TURQUOISE, MAGENTA, LEAF, CREAM }

local function part(
	parent: Instance,
	name: string,
	color: Color3,
	size: Vector3,
	cf: CFrame,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function dress_fountain(parent: Instance, s: Solid.Solid)
	local c = s.center
	local top = Solid.top(s)
	local turned = CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, s.yaw, 0)
	part(parent, s.id, NAVY, s.half * 2, turned)
	-- Water pool on top.
	local w = s.half * 2 - Vector3.new(0.5, 0, 0.5)
	part(
		parent,
		s.id .. "_water",
		TURQUOISE,
		Vector3.new(w.X, 0.06, w.Z),
		CFrame.new(c.x, top + 0.01, c.z) * CFrame.Angles(0, s.yaw, 0),
		Enum.PartType.Block,
		Enum.Material.Glass
	)
	-- Central stone spout and splash cap.
	part(
		parent,
		s.id .. "_spout",
		CREAM,
		Vector3.new(0.9, 0.5, 0.5),
		CFrame.new(c.x, top + 0.45, c.z) * CFrame.Angles(0, 0, math.pi / 2),
		Enum.PartType.Cylinder
	)
	part(
		parent,
		s.id .. "_jet",
		TURQUOISE,
		Vector3.new(0.32, 0.32, 0.32),
		CFrame.new(c.x, top + 0.98, c.z),
		Enum.PartType.Ball,
		Enum.Material.Neon
	)
	-- Trencadís mosaic rim tiles around the four edges.
	local hx, hz = s.half.x, s.half.z
	local step = 0.65
	local idx = 1
	for x = -hx + 0.3, hx - 0.3, step do
		for _, side in { -1, 1 } do
			part(
				parent,
				`{s.id}_tile_{idx}`,
				MOSAIC[(idx - 1) % #MOSAIC + 1],
				Vector3.new(0.45, 0.08, 0.22),
				CFrame.new(c.x + x, top + 0.03, c.z + side * (hz - 0.12))
			)
			idx += 1
		end
	end
	for z = -hz + 0.6, hz - 0.6, step do
		for _, side in { -1, 1 } do
			part(
				parent,
				`{s.id}_tile_{idx}`,
				MOSAIC[(idx - 1) % #MOSAIC + 1],
				Vector3.new(0.22, 0.08, 0.45),
				CFrame.new(c.x + side * (hx - 0.12), top + 0.03, c.z + z)
			)
			idx += 1
		end
	end
	-- Subtle panot stone apron framing the fountain.
	part(
		parent,
		s.id .. "_apron",
		STONE_TRIM,
		Vector3.new(s.half.x * 2 + 2.4, 0.03, s.half.z * 2 + 2.4),
		CFrame.new(c.x, 0.015, c.z)
	)
end

local function solid_part(parent: Instance, s: Solid.Solid, lamps: { Vector3 })
	local k = s.kind
	local color = Color3.fromHex(k.color)
	local c = s.center
	local turned = CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, s.yaw, 0)
	if k.id == "fountain" then
		dress_fountain(parent, s)
		return
	end
	if k.shape == "pole" then
		local r = Solid.radius(s)
		local h = s.half.y * 2
		local pole_color = if k.id == "lamppost" then NAVY else color
		-- A cylinder's axis is its x: stand it up.
		part(
			parent,
			s.id,
			pole_color,
			Vector3.new(h, r * 2, r * 2),
			CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, 0, math.pi / 2),
			Enum.PartType.Cylinder
		)
		local top = Solid.top(s)
		if k.id == "lamppost" then
			local globe = part(
				parent,
				s.id .. "_light",
				CREAM,
				Vector3.new(0.5, 0.5, 0.5),
				CFrame.new(c.x, top + 0.1, c.z),
				Enum.PartType.Ball,
				Enum.Material.Neon
			)
			local light = Instance.new("PointLight")
			light.Color = SAFFRON
			light.Brightness = 0.8
			light.Range = 14
			light.Parent = globe
			table.insert(lamps, Vector3.new(c.x, top - 0.15, c.z))
		elseif k.id == "tree" then
			-- Terracotta planter collar and layered canopy.
			part(
				parent,
				s.id .. "_planter",
				TERRACOTTA,
				Vector3.new(0.45, r * 2 + 0.5, r * 2 + 0.5),
				CFrame.new(c.x, 0.225, c.z) * CFrame.Angles(0, 0, math.pi / 2),
				Enum.PartType.Cylinder
			)
			part(
				parent,
				s.id .. "_leaves_a",
				LEAF,
				Vector3.new(3.4, 2.4, 3.4),
				CFrame.new(c.x, top - 0.5, c.z),
				Enum.PartType.Ball
			)
			part(
				parent,
				s.id .. "_leaves_b",
				LEAF_DARK,
				Vector3.new(2.4, 1.9, 2.4),
				CFrame.new(c.x + 0.7, top + 0.2, c.z - 0.5),
				Enum.PartType.Ball
			)
		elseif k.id == "bollard" then
			part(
				parent,
				s.id .. "_cap",
				SAFFRON,
				Vector3.new(0.08, r * 2 + 0.04, r * 2 + 0.04),
				CFrame.new(c.x, top + 0.02, c.z) * CFrame.Angles(0, 0, math.pi / 2),
				Enum.PartType.Cylinder
			)
		end
	elseif k.shape == "bar" then
		part(
			parent,
			s.id,
			color,
			Vector3.new(s.half.x * 2, s.half.y * 2, s.half.z * 2),
			turned,
			Enum.PartType.Cylinder
		)
	else
		local mat = Enum.Material.SmoothPlastic
		if k.id == "paving" or k.id == "ground" then
			color = STONE
			mat = Enum.Material.Concrete
		elseif k.id == "wall" then
			color = CREAM
		elseif k.id == "bench" then
			color = WOOD
			mat = Enum.Material.Wood
		end
		part(parent, s.id, color, s.half * 2, turned, Enum.PartType.Block, mat)
		if k.id == "wall" then
			-- Terracotta coping along the top of the perimeter wall.
			part(
				parent,
				s.id .. "_coping",
				TERRACOTTA,
				Vector3.new(s.half.x * 2 + 0.1, 0.18, s.half.z * 2 + 0.1),
				CFrame.new(c.x, Solid.top(s) + 0.09, c.z) * CFrame.Angles(0, s.yaw, 0)
			)
		elseif k.id == "bench" then
			-- Trencadís mosaic end caps on each bench.
			local hx = s.half.x
			for _, side in { -1, 1 } do
				part(
					parent,
					`{s.id}_trim_{side}`,
					if side < 0 then TURQUOISE else SAFFRON,
					Vector3.new(0.14, s.half.y * 2 + 0.04, s.half.z * 2 + 0.04),
					turned * CFrame.new(side * (hx - 0.06), 0, 0)
				)
			end
		end
	end
end

-- Festive Barcelona Festa Major garland pennants strung high between adjacent
-- corner lampposts (purely visual, well above leash height).
local function add_garlands(parent: Instance, lamps: { Vector3 })
	if #lamps < 2 then
		return
	end
	-- Order lamps around their centroid so strings frame the square cleanly.
	local cx, cz = 0, 0
	for _, p in lamps do
		cx += p.X
		cz += p.Z
	end
	cx /= #lamps
	cz /= #lamps
	table.sort(lamps, function(a, b)
		return math.atan2(a.Z - cz, a.X - cx) < math.atan2(b.Z - cz, b.X - cx)
	end)
	local folder = Instance.new("Folder")
	folder.Name = "Garlands"
	local flag_idx = 1
	for i = 1, #lamps do
		local a = lamps[i]
		local b = lamps[i % #lamps + 1]
		local count = 11
		for k = 1, count do
			local t = k / (count + 1)
			local sag = 0.65 * 4 * t * (1 - t)
			local pos = a:Lerp(b, t) - Vector3.new(0, sag, 0)
			local cf = CFrame.lookAt(pos, b) * CFrame.Angles(0, 0, math.pi / 4)
			part(
				folder,
				`pennant_{flag_idx}`,
				MOSAIC[(flag_idx - 1) % #MOSAIC + 1],
				Vector3.new(0.06, 0.34, 0.34),
				cf
			)
			flag_idx += 1
		end
	end
	folder.Parent = parent
end

local function set_mediterranean_light()
	Lighting.ClockTime = 16.5
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromHex("#7c879e")
	Lighting.OutdoorAmbient = Color3.fromHex("#9aa4b8")
	Lighting.ColorShift_Top = CREAM
end

-- Builds every solid into a folder named Placa under parent.
function PlacaView.build(solids: { Solid.Solid }, parent: Instance): Folder
	set_mediterranean_light()
	local folder = Instance.new("Folder")
	folder.Name = "Placa"
	local lamps: { Vector3 } = {}
	for _, s in solids do
		solid_part(folder, s, lamps)
	end
	add_garlands(folder, lamps)
	-- Subtle perimeter shadow strip around the paving for diorama grounding.
	part(folder, "plinth", DEEP, Vector3.new(44, 0.6, 44), CFrame.new(20, -0.5, 20))
	folder.Parent = parent
	return folder
end

return PlacaView
