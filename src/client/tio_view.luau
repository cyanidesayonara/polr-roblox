--!strict
-- Tió de Nadal on screen: the tió himself (a log with a painted face, a
-- red barretina and a blanket, on two stick legs) by the north-east
-- corner; his song a line at a time over his head, with how many presents
-- the verse has earned; presents round him, gift boxes with a ribbon and
-- bars of torró in gold paper, bobbing on a dog's back when she carries
-- one; a stamp when yours reaches your human.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local TioRound = require(Sim:WaitForChild("tio_round"))

local SoftShadow = require("./soft_shadow")
local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local TioView = {}

-- His song, a line every quarter of the verse; the last is the call.
local LINES = { "Log, log...", "drop some treats...", "gifts and sweets...", "PRESENTS!" }
local STAMP_SECONDS = 1.6
local CARRY_Y = 0.62 -- m: on a dog's back
local BOB = 0.04 -- m

local LOG = Color3.fromHex("#8a5a35")
local LOG_END = Color3.fromHex("#d9b07c")
local FACE = Color3.fromHex("#2a1c14")
local CHEEK = Color3.fromHex("#e5487a")
local HAT = Color3.fromHex("#c8202f")
local BLANKET = Color3.fromHex("#2f6b3f")
local BLANKET_EDGE = Color3.fromHex("#f4f1ea")
local GOLD = Color3.fromHex("#e0b23a")
local TORRO = Color3.fromHex("#f1e2c0")
local BOX_COLORS = {
	Color3.fromHex("#e5487a"),
	Color3.fromHex("#1fc9b7"),
	Color3.fromHex("#ffb020"),
	Color3.fromHex("#8bcb3c"),
}

type Gift = { body: BasePart, ribbon: BasePart, kind: string }

export type TioView = {
	model: Model,
	parent: Instance,
	head: BasePart,
	line: TextLabel,
	due: TextLabel,
	gui: ScreenGui,
	stamp: TextLabel,
	gifts: { [number]: Gift }, -- on the ground, by present id
	carried: { [number]: Gift }, -- on a dog's back, by player id
	carrying: { [number]: number }, -- player id: 0, 1 torró, 2 box
	on: boolean,
	running: boolean,
	verse_t: number,
	since: number,
	shown_line: number,
	clock: number,
}

local function part(
	parent: Instance,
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
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Parent = parent
	return p
end

-- Roblox's Ball part is always a sphere of min(X, Y, Z); ellipsoids use a
-- Block with a sphere SpecialMesh, as city_view.luau and pair_view.luau do.
local function ellipsoid(
	parent: Instance,
	name: string,
	color: Color3,
	size: Vector3,
	material: Enum.Material?
): Part
	local p = part(parent, name, color, size, Enum.PartType.Block, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- The tió, facing south-west, toward the plaça.
local function build(model: Model): BasePart
	local at = TioRound.AT
	local root = CFrame.new(at.x, 0, at.z) * CFrame.Angles(0, math.rad(225), 0)
	local function put(p: BasePart, c: CFrame)
		p.CFrame = root * c
	end
	for _, layer in SoftShadow.new(model, "tio_shade", 0.85, 1.4, 0) do
		put(layer.part, layer.offset)
	end
	-- The log lies along local z, his face at -z.
	put(
		part(
			model,
			"tio_log",
			LOG,
			Vector3.new(1.3, 0.62, 0.62),
			Enum.PartType.Cylinder,
			Enum.Material.Wood
		),
		CFrame.new(0, 0.55, 0) * CFrame.Angles(0, math.pi / 2, 0)
	)
	local face = part(
		model,
		"tio_face",
		LOG_END,
		Vector3.new(0.03, 0.58, 0.58),
		Enum.PartType.Cylinder,
		Enum.Material.Wood
	)
	put(face, CFrame.new(0, 0.55, -0.66) * CFrame.Angles(0, math.pi / 2, 0))
	for _, side in { -1, 1 } do
		put(
			ellipsoid(model, "tio_eye", FACE, Vector3.new(0.08, 0.1, 0.03)),
			CFrame.new(side * 0.12, 0.65, -0.68)
		)
		put(
			ellipsoid(model, "tio_cheek", CHEEK, Vector3.new(0.09, 0.06, 0.02)),
			CFrame.new(side * 0.19, 0.53, -0.68)
		)
	end
	put(part(model, "tio_smile", FACE, Vector3.new(0.18, 0.04, 0.02)), CFrame.new(0, 0.46, -0.68))
	put(
		part(model, "tio_nose", LOG, Vector3.new(0.07, 0.07, 0.07), Enum.PartType.Ball),
		CFrame.new(0, 0.56, -0.7)
	)
	-- The barretina: a red cap flopping forward, over the face end.
	put(
		ellipsoid(model, "tio_hat", HAT, Vector3.new(0.5, 0.2, 0.5), Enum.Material.Fabric),
		CFrame.new(0, 0.86, -0.46)
	)
	put(
		part(model, "tio_hat_tip", HAT, Vector3.new(0.2, 0.32, 0.2), nil, Enum.Material.Fabric),
		CFrame.new(0, 0.98, -0.3) * CFrame.Angles(math.rad(55), 0, 0)
	)
	-- The blanket over his back half.
	put(
		part(model, "tio_blanket", BLANKET, Vector3.new(0.72, 0.5, 0.7), nil, Enum.Material.Fabric),
		CFrame.new(0, 0.62, 0.3)
	)
	put(
		part(
			model,
			"tio_blanket_edge",
			BLANKET_EDGE,
			Vector3.new(0.74, 0.06, 0.72),
			nil,
			Enum.Material.Fabric
		),
		CFrame.new(0, 0.38, 0.3)
	)
	-- Two stick legs at the front (Cylinder length is local X).
	for _, side in { -1, 1 } do
		put(
			part(
				model,
				"tio_leg",
				LOG,
				Vector3.new(0.42, 0.07, 0.07),
				Enum.PartType.Cylinder,
				Enum.Material.Wood
			),
			CFrame.new(side * 0.2, 0.2, -0.4) * CFrame.Angles(0, 0, math.pi / 2)
		)
	end
	return face
end

local function gift(parent: Instance, kind: string, id: number): Gift
	if kind == "box" then
		local body = part(
			parent,
			"present_box",
			BOX_COLORS[id % #BOX_COLORS + 1],
			Vector3.new(0.34, 0.3, 0.34)
		)
		local ribbon = part(parent, "present_ribbon", GOLD, Vector3.new(0.36, 0.32, 0.08))
		return { body = body, ribbon = ribbon, kind = kind }
	end
	local body = part(parent, "present_torro", TORRO, Vector3.new(0.4, 0.1, 0.16))
	local ribbon = part(
		parent,
		"present_torro_paper",
		GOLD,
		Vector3.new(0.18, 0.11, 0.17),
		nil,
		Enum.Material.Foil
	)
	return { body = body, ribbon = ribbon, kind = kind }
end

local function place(g: Gift, at: Vector3, yaw: number)
	local c = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	g.body.CFrame = c
	g.ribbon.CFrame = c
end

local function destroy(g: Gift)
	g.body:Destroy()
	g.ribbon:Destroy()
end

function TioView.new(world: Instance, player_gui: Instance): TioView
	local model = Instance.new("Model")
	model.Name = "Tio"
	local head = build(model)
	local k = UiKit.tag_scale()
	local bubble = Instance.new("BillboardGui")
	bubble.Size = UDim2.fromOffset(250 * k, 92 * k)
	bubble.StudsOffset = Vector3.new(0, 1.4, 0)
	bubble.AlwaysOnTop = true
	bubble.Adornee = head
	local line = UiKit.text(
		bubble,
		"",
		UDim2.new(1, 0, 0, 58 * k),
		UDim2.new(),
		28 * k,
		UiKit.HEAD,
		UiKit.NAVY
	)
	line.BackgroundTransparency = 0
	line.BackgroundColor3 = UiKit.CREAM
	line.TextScaled = true
	UiKit.corner(line, 18)
	local due = UiKit.text(
		bubble,
		"",
		UDim2.new(1, 0, 0, 30 * k),
		UDim2.fromOffset(0, 62 * k),
		22 * k,
		UiKit.BOLD,
		UiKit.SAFFRON
	)
	UiKit.stroke(due, UiKit.NAVY, 3)
	bubble.Parent = head
	local gui = Instance.new("ScreenGui")
	gui.Name = "Tio"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local stamp = UiKit.text(
		gui,
		"",
		UDim2.fromOffset(520, 120),
		UDim2.fromScale(0.5, 0.3),
		84,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(stamp, UiKit.NAVY, 6)
	stamp.Visible = false
	gui.Parent = player_gui
	local view: TioView = {
		model = model,
		parent = world,
		head = head,
		line = line,
		due = due,
		gui = gui,
		stamp = stamp,
		gifts = {},
		carried = {},
		carrying = {},
		on = false,
		running = false,
		verse_t = 0,
		since = os.clock(),
		shown_line = 0,
		clock = 0,
	}
	TioView.show(view, false)
	return view
end

local function clear(view: TioView)
	for id, g in view.gifts do
		destroy(g)
		view.gifts[id] = nil
	end
	for id, g in view.carried do
		destroy(g)
		view.carried[id] = nil
	end
	table.clear(view.carrying)
end

-- on: Tió de Nadal is being played (or its scoreboard shows).
function TioView.show(view: TioView, on: boolean)
	if on == view.on and (on or view.model.Parent == nil) then
		return
	end
	view.on = on
	view.model.Parent = if on then view.parent else nil
	if not on then
		clear(view)
		view.stamp.Visible = false
	end
end

local function stamp(view: TioView, text: string)
	local label = view.stamp
	label.Text = text
	label.Visible = true
	label.Rotation = -8
	local s = label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = label
	s.Scale = 1.7
	UiKit.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	UiKit.tween(label, 0.35, { Rotation = -3 }, Enum.EasingStyle.Back)
	task.delay(STAMP_SECONDS, function()
		if label.Text == text then
			label.Visible = false
		end
	end)
end

-- A message (TioHost.read's table); own: this player's id. Returns the
-- points this player's dog just gave her human (0 if none).
function TioView.receive(view: TioView, s: any, own: number): number
	view.running = s.phase == "playing"
	view.verse_t = s.verse_t
	view.since = os.clock()
	view.due.Text = if s.due == 1 then "1 present" elseif s.due > 1 then `{s.due} presents` else ""
	local seen: { [number]: boolean } = {}
	for _, p in s.presents do
		seen[p.id] = true
		local g = view.gifts[p.id]
		if g == nil or g.kind ~= p.kind then
			if g then
				destroy(g)
			end
			g = gift(view.model, p.kind, p.id)
			view.gifts[p.id] = g
		end
		local h = if p.kind == "box" then 0.15 else 0.05
		place(g, Vector3.new(p.x, h, p.z), (p.id % 7) * 0.5)
	end
	for id, g in view.gifts do
		if not seen[id] then
			destroy(g)
			view.gifts[id] = nil
		end
	end
	for _, pl in s.players do
		view.carrying[pl.id] = pl.carrying
	end
	if s.dropped > 0 then
		Sounds.play("splash", Vector3.new(TioRound.AT.x, 0.5, TioRound.AT.z))
	end
	local gave = 0
	for _, g in s.given do
		if g.id == own then
			gave = if g.kind == "box" then TioRound.POINTS_BOX else TioRound.POINTS_TORRO
			stamp(view, if g.kind == "box" then "A PRESENT! +3" else "TREAT! +1")
			Sounds.play("big_pickup")
		end
	end
	return gave
end

-- Draws what player id's dog carries on her back, where she is drawn.
function TioView.carry(view: TioView, id: number, dog_at: Vector3)
	local kind = view.carrying[id] or 0
	local g = view.carried[id]
	local want = if kind == 2 then "box" elseif kind == 1 then "torro" else nil
	if g and g.kind ~= want then
		destroy(g)
		view.carried[id] = nil
		g = nil
	end
	if want == nil or not view.on then
		return
	end
	if g == nil then
		g = gift(view.model, want, id)
		view.carried[id] = g
	end
	local bob = math.sin(view.clock * 9 + id) * BOB
	place(g :: Gift, Vector3.new(dog_at.X, CARRY_Y + bob, dog_at.Z), view.clock * 0.6)
end

function TioView.update(view: TioView, dt: number)
	if not view.on then
		return
	end
	view.clock += dt
	local t = (view.verse_t + os.clock() - view.since) % TioRound.VERSE
	local n = if view.running then math.clamp(math.floor(t / TioRound.VERSE * 4) + 1, 1, 4) else 0
	view.line.Visible = n > 0
	if n ~= view.shown_line then
		view.shown_line = n
		if n > 0 then
			view.line.Text = LINES[n]
			view.line.TextColor3 = if n == 4 then UiKit.MAGENTA else UiKit.NAVY
		end
	end
end

return TioView
