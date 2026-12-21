--!strict
-- Fetch frenzy on the plaça: soil mounds for buried treasures (glinting
-- saffron when sniffed), unburied bones, magenta balls and 1.5 m big sticks,
-- plus a compact dig progress bar on the HUD while holding Plant on a spot.
local FetchView = {}

local MOUND = Color3.fromHex("#8b6343")
local GLINT = Color3.fromHex("#ffb020")
local BONE = Color3.fromHex("#fff1d6")
local BALL = Color3.fromHex("#e5487a")
local STICK = Color3.fromHex("#a8743c")
local NAVY = Color3.fromHex("#14203d")
local SAFFRON = Color3.fromHex("#ffb020")
local INK = Color3.fromHex("#f4f1ea")

export type FetchView = {
	folder: Folder,
	parts: { [number]: Part },
	bar_bg: Frame,
	bar_fill: Frame,
}

local function make_part(parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function FetchView.new(workspace_parent: Instance, player_gui: Instance): FetchView
	local folder = Instance.new("Folder")
	folder.Name = "FetchItems"
	folder.Parent = workspace_parent

	local gui = Instance.new("ScreenGui")
	gui.Name = "FetchHud"
	gui.ResetOnSpawn = false
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromOffset(180, 18)
	bg.AnchorPoint = Vector2.new(0.5, 1)
	bg.Position = UDim2.new(0.5, 0, 1, -28)
	bg.BackgroundColor3 = NAVY
	bg.Visible = false
	local bg_corner = Instance.new("UICorner")
	bg_corner.CornerRadius = UDim.new(0, 9)
	bg_corner.Parent = bg
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = SAFFRON
	fill.BorderSizePixel = 0
	local fill_corner = Instance.new("UICorner")
	fill_corner.CornerRadius = UDim.new(0, 9)
	fill_corner.Parent = fill
	fill.Parent = bg
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = INK
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.Text = "Digging..."
	label.Parent = bg
	bg.Parent = gui
	gui.Parent = player_gui

	return {
		folder = folder,
		parts = {},
		bar_bg = bg,
		bar_fill = fill,
	}
end

function FetchView.clear(view: FetchView)
	for id, p in view.parts do
		p:Destroy()
		view.parts[id] = nil
	end
	view.bar_bg.Visible = false
end

-- shown: FetchHost.read's table; own: LocalPlayer.UserId. Returns whether
-- a treasure glints for this player's sniff.
function FetchView.update(view: FetchView, shown: any, own: number): boolean
	local sniff_id = 0
	local dig_pct = 0
	for _, pl in shown.players do
		if pl.id == own then
			sniff_id = pl.sniff_id
			dig_pct = pl.dig_pct
		end
	end
	view.bar_bg.Visible = shown.phase == "playing" and dig_pct > 0.01
	view.bar_fill.Size = UDim2.fromScale(math.clamp(dig_pct, 0, 1), 1)

	local seen: { [number]: boolean } = {}
	for _, it in shown.items do
		seen[it.id] = true
		local p = view.parts[it.id]
		if p == nil then
			p = make_part(view.folder)
			p.Name = `item_{it.id}`
			view.parts[it.id] = p
		end
		local y = if it.carried then 0.58 else 0.14
		if it.buried then
			local glinting = it.id == sniff_id
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(0.18, 0.9, 0.9)
			p.Color = if glinting then GLINT else MOUND
			p.Material = if glinting then Enum.Material.Neon else Enum.Material.SmoothPlastic
			p.CFrame = CFrame.new(it.x, 0.09, it.z) * CFrame.Angles(0, 0, math.pi / 2)
		elseif it.kind == "stick" then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(1.5, 0.14, 0.14)
			p.Color = STICK
			p.Material = Enum.Material.Wood
			p.CFrame = CFrame.new(it.x, y, it.z) * CFrame.Angles(0, (it.id % 7) * 0.4, 0)
		elseif it.kind == "ball" then
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(0.32, 0.32, 0.32)
			p.Color = BALL
			p.Material = Enum.Material.SmoothPlastic
			p.CFrame = CFrame.new(it.x, y + 0.05, it.z)
		else
			p.Shape = Enum.PartType.Block
			p.Size = Vector3.new(0.42, 0.14, 0.18)
			p.Color = BONE
			p.Material = Enum.Material.SmoothPlastic
			p.CFrame = CFrame.new(it.x, y, it.z) * CFrame.Angles(0, (it.id % 5) * 0.6, 0)
		end
	end
	for id, p in view.parts do
		if not seen[id] then
			p:Destroy()
			view.parts[id] = nil
		end
	end
	return sniff_id ~= 0
end

return FetchView
