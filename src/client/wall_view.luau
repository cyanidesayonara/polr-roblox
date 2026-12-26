--!strict
-- Pica paret on screen: la iaia by the west wall, in her cardigan and
-- shawl, leaning on her cane, her back to the plaça while she counts "Un,
-- dos, tres..." in a bubble over her head, then "PICA PARET!" as she turns
-- round to look; a dashed start line and a wall line across every lane;
-- "CAUGHT!" when she sees your pair move, and "PICA!" when your human
-- touches the wall. Her count runs on between messages, so the words land
-- on time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local WallRound = require(Sim:WaitForChild("wall_round"))

local SoftShadow = require("./soft_shadow")
local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local WallView = {}

local TURN = 0.3 -- s she takes to turn round (WallRound.GRACE is 0.35)
local STAMP_SECONDS = 1.8
local CALL_HOLD = 0.8 -- s her call stays up once she looks
local LINE_DASH = 0.6 -- m
local LINE_GAP = 0.4 -- m
local LINE_HALF = 1.1 -- m either side of a lane
local PAINT_Y = 0.04 -- m: over the plaça's own paint

local WORDS = { "One...", "two...", "three...", "FREEZE!" }

local SKIN = Color3.fromHex("#e8b996")
local CARDIGAN = Color3.fromHex("#7a4a6e")
local SHAWL = Color3.fromHex("#c9b28a")
local SKIRT = Color3.fromHex("#3b3550")
local SILVER = Color3.fromHex("#d6d3cf")
local CANE = Color3.fromHex("#5a3b24")
local SHOE = Color3.fromHex("#22201f")
local PAINT = Color3.fromHex("#f4f1ea")

export type WallView = {
	model: Model,
	parent: Instance,
	-- Her parts and where each sits from her feet, facing +x (the plaça).
	parts: { { part: BasePart, at: CFrame } },
	head: BasePart,
	word: TextLabel,
	gui: ScreenGui,
	stamp: TextLabel,
	on: boolean,
	-- Her count as last told, and when.
	looking: boolean,
	phase_t: number,
	count_len: number,
	since: number,
	running: boolean,
	yaw: number, -- rad she faces now: 0 the plaça, pi the wall
	shown_word: number,
}

local function part(
	model: Model,
	name: string,
	color: Color3,
	size: Vector3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Parent = model
	return p
end

-- Her figure, a head shorter than a human, a little stooped.
local function build(view: WallView)
	local m = view.model
	local function add(p: BasePart, at: CFrame)
		table.insert(view.parts, { part = p, at = at })
	end
	for _, layer in SoftShadow.new(m, "iaia_shade", 0.7, 0.7, 0) do
		add(layer.part, layer.offset)
	end
	for _, side in { -1, 1 } do
		add(
			part(m, "iaia_shoe", SHOE, Vector3.new(0.2, 0.08, 0.12)),
			CFrame.new(0.03, 0.04, side * 0.09)
		)
		add(
			part(m, "iaia_leg", SKIN, Vector3.new(0.09, 0.3, 0.09)),
			CFrame.new(0, 0.23, side * 0.09)
		)
	end
	add(
		part(
			m,
			"iaia_skirt",
			SKIRT,
			Vector3.new(0.6, 0.42, 0.42),
			Enum.PartType.Cylinder,
			Enum.Material.Fabric
		),
		CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	add(
		part(m, "iaia_body", CARDIGAN, Vector3.new(0.3, 0.5, 0.4), nil, Enum.Material.Fabric),
		CFrame.new(0.03, 1.0, 0) * CFrame.Angles(0, 0, -0.12)
	)
	add(
		part(m, "iaia_shawl", SHAWL, Vector3.new(0.34, 0.14, 0.46), nil, Enum.Material.Fabric),
		CFrame.new(0.06, 1.2, 0) * CFrame.Angles(0, 0, -0.12)
	)
	for _, side in { -1, 1 } do
		add(
			part(m, "iaia_arm", CARDIGAN, Vector3.new(0.11, 0.42, 0.11), nil, Enum.Material.Fabric),
			CFrame.new(0.1, 0.98, side * 0.25) * CFrame.Angles(0, 0, -0.35)
		)
	end
	local head = part(m, "iaia_head", SKIN, Vector3.new(0.27, 0.27, 0.27), Enum.PartType.Ball)
	add(head, CFrame.new(0.1, 1.42, 0))
	view.head = head
	-- Roblox's Ball part is always round; the hair cap is an ellipsoid.
	local hair = part(m, "iaia_hair", SILVER, Vector3.new(0.28, 0.12, 0.28))
	local hair_mesh = Instance.new("SpecialMesh")
	hair_mesh.MeshType = Enum.MeshType.Sphere
	hair_mesh.Parent = hair
	add(hair, CFrame.new(0.07, 1.52, 0))
	add(
		part(m, "iaia_bun", SILVER, Vector3.new(0.15, 0.15, 0.15), Enum.PartType.Ball),
		CFrame.new(-0.06, 1.58, 0)
	)
	for _, side in { -1, 1 } do
		add(
			part(m, "iaia_glasses", SHOE, Vector3.new(0.02, 0.06, 0.08)),
			CFrame.new(0.235, 1.44, side * 0.055)
		)
	end
	-- The cane, in her right hand, down to the paving ahead of her (Cylinder
	-- length is local X).
	add(
		part(
			m,
			"iaia_cane",
			CANE,
			Vector3.new(0.86, 0.05, 0.05),
			Enum.PartType.Cylinder,
			Enum.Material.Wood
		),
		CFrame.new(0.28, 0.45, 0.3) * CFrame.Angles(0, 0, math.pi / 2 - 0.12)
	)
	add(
		part(m, "iaia_cane_top", CANE, Vector3.new(0.07, 0.07, 0.16), nil, Enum.Material.Wood),
		CFrame.new(0.24, 0.89, 0.3)
	)
end

local function place(view: WallView)
	local c = WallRound.CALLER
	local root = CFrame.new(c.x, 0, c.z) * CFrame.Angles(0, view.yaw, 0)
	for _, it in view.parts do
		it.part.CFrame = root * it.at
	end
end

-- The dashed lines across each lane at the start and at the wall.
local function lines(model: Model)
	for _, lane in WallRound.LANES do
		for _, p in lane do
			local z = -LINE_HALF
			while z < LINE_HALF do
				local len = math.min(LINE_DASH, LINE_HALF - z)
				local dash = part(model, "lane_line", PAINT, Vector3.new(0.12, 0.02, len))
				dash.CastShadow = false
				dash.Transparency = 0.2
				dash.CFrame = CFrame.new(p.x, PAINT_Y, p.z + z + len / 2)
				z += LINE_DASH + LINE_GAP
			end
		end
	end
end

function WallView.new(world: Instance, player_gui: Instance): WallView
	local model = Instance.new("Model")
	model.Name = "PicaParet"
	local gui = Instance.new("ScreenGui")
	gui.Name = "PicaParet"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local stamp = UiKit.text(
		gui,
		"CAUGHT!",
		UDim2.fromOffset(560, 130),
		UDim2.fromScale(0.5, 0.3),
		96,
		UiKit.HEAD,
		UiKit.MAGENTA
	)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(stamp, UiKit.NAVY, 6)
	stamp.Visible = false
	gui.Parent = player_gui
	local view: WallView = {
		model = model,
		parent = world,
		parts = {},
		head = nil :: any,
		word = nil :: any,
		gui = gui,
		stamp = stamp,
		on = false,
		looking = false,
		phase_t = 0,
		count_len = WallRound.COUNT_MAX,
		since = os.clock(),
		running = false,
		yaw = math.pi,
		shown_word = 0,
	}
	build(view)
	lines(model)
	local bubble = Instance.new("BillboardGui")
	bubble.Size = UDim2.fromOffset(240, 64)
	bubble.StudsOffset = Vector3.new(0, 1.0, 0)
	bubble.AlwaysOnTop = true
	bubble.Adornee = view.head
	local word =
		UiKit.text(bubble, "", UDim2.fromScale(1, 1), UDim2.new(), 40, UiKit.HEAD, UiKit.NAVY)
	word.BackgroundTransparency = 0
	word.BackgroundColor3 = UiKit.CREAM
	word.TextScaled = true
	UiKit.corner(word, 18)
	word.Visible = false
	bubble.Parent = view.head
	view.word = word
	place(view)
	WallView.show(view, false)
	return view
end

-- on: Pica paret is being played (or its scoreboard shows).
function WallView.show(view: WallView, on: boolean)
	if on == view.on and (on or view.model.Parent == nil) then
		return
	end
	view.on = on
	view.model.Parent = if on then view.parent else nil
	if not on then
		view.stamp.Visible = false
		view.word.Visible = false
	end
end

local function stamp(view: WallView, text: string, color: Color3)
	local label = view.stamp
	label.Text = text
	label.TextColor3 = color
	label.Visible = true
	label.Rotation = -8
	local s = label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = label
	s.Scale = 1.8
	UiKit.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	UiKit.tween(label, 0.35, { Rotation = -3 }, Enum.EasingStyle.Back)
	task.delay(STAMP_SECONDS, function()
		if label.Text == text then
			label.Visible = false
		end
	end)
end

-- A message (WallHost.read's table); own: this player's id. Returns
-- whether this player's human touched the wall with it.
function WallView.receive(view: WallView, s: any, own: number): boolean
	view.looking = s.looking
	view.phase_t = s.phase_t
	view.count_len = s.count_len
	view.since = os.clock()
	view.running = s.phase == "playing"
	local touched = false
	for _, p in s.players do
		if p.id == own then
			if p.caught then
				stamp(view, "CAUGHT! BACK YOU GO", UiKit.MAGENTA)
				Sounds.play("knot")
			elseif p.touched then
				stamp(view, "SAFE!", UiKit.SAFFRON)
				Sounds.play("big_pickup")
				touched = true
			end
		end
	end
	return touched
end

-- Her count now, carried on from the last message: looking, seconds in.
function WallView.count(view: WallView): (boolean, number)
	local t = view.phase_t + (os.clock() - view.since)
	if view.looking then
		return true, t
	end
	if t >= view.count_len then
		-- The turn this client has not yet been told of.
		return true, t - view.count_len
	end
	return false, t
end

function WallView.update(view: WallView, dt: number)
	if not view.on then
		return
	end
	local looking, t = WallView.count(view)
	local w = if view.running then WallRound.word(looking, t, view.count_len) else 0
	-- The call stays up a moment after she has turned.
	if w == 5 and t < CALL_HOLD then
		w = 4
	end
	view.word.Visible = w > 0 and w <= 4
	if w ~= view.shown_word then
		view.shown_word = w
		if w >= 1 and w <= 4 then
			view.word.Text = WORDS[w]
			view.word.TextColor3 = if w == 4 then UiKit.MAGENTA else UiKit.NAVY
			if w == 4 and not looking then
				Sounds.play("whistle")
			end
		end
	end
	-- Facing the wall (pi) while she counts, the plaça (0) while she looks.
	local want = if looking or not view.running then 0 else math.pi
	local step = math.pi / TURN * dt
	view.yaw += math.clamp(want - view.yaw, -step, step)
	place(view)
end

return WallView
