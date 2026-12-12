--!strict
-- The plaça's solids as Studio parts: grey-box shapes in each kind's color,
-- anchored and out of Roblox physics, which the sim does not use. A sim
-- meter is a stud.
local Sim = game:GetService("ReplicatedStorage"):WaitForChild("Sim")
local Solid = require(Sim:WaitForChild("solid"))

local PlacaView = {}

local LAMP_LIGHT = Color3.fromHex("#fff1d6")
local LEAF = Color3.fromHex("#8bcb3c")
local WATER = Color3.fromHex("#1fc9b7")

local function part(
	parent: Instance,
	name: string,
	color: Color3,
	size: Vector3,
	cf: CFrame,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function solid_part(parent: Instance, s: Solid.Solid)
	local k = s.kind
	local color = Color3.fromHex(k.color)
	local c = s.center
	local turned = CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, s.yaw, 0)
	if k.shape == "pole" then
		local r = Solid.radius(s)
		local h = s.half.y * 2
		-- A cylinder's axis is its x: stand it up.
		part(
			parent,
			s.id,
			color,
			Vector3.new(h, r * 2, r * 2),
			CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, 0, math.pi / 2),
			Enum.PartType.Cylinder
		)
		local top = Solid.top(s)
		if k.id == "lamppost" then
			part(
				parent,
				s.id .. "_light",
				LAMP_LIGHT,
				Vector3.new(0.45, 0.45, 0.45),
				CFrame.new(c.x, top, c.z),
				Enum.PartType.Ball
			)
		elseif k.id == "tree" then
			part(
				parent,
				s.id .. "_leaves",
				LEAF,
				Vector3.new(3.2, 2.6, 3.2),
				CFrame.new(c.x, top - 0.6, c.z),
				Enum.PartType.Ball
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
		part(parent, s.id, color, s.half * 2, turned)
		if k.id == "fountain" then
			local w = s.half * 2 - Vector3.new(0.5, 0, 0.5)
			part(
				parent,
				s.id .. "_water",
				WATER,
				Vector3.new(w.X, 0.05, w.Z),
				CFrame.new(c.x, Solid.top(s) + 0.01, c.z) * CFrame.Angles(0, s.yaw, 0)
			)
		end
	end
end

-- Builds every solid into a folder named Placa under parent.
function PlacaView.build(solids: { Solid.Solid }, parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Placa"
	for _, s in solids do
		solid_part(folder, s)
	end
	folder.Parent = parent
	return folder
end

return PlacaView
