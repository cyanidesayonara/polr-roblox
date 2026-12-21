--!nocheck
-- Signals and Instances for the fake Roblox (tests/lib/fake_roblox.luau):
-- Instances keep the properties set on them, their children, attributes
-- and signals; an unset property reads as a plain default; a method the
-- fake lacks is nil, so calling it fails loudly.
local Types = require("./fake_roblox_types")

local Fake = {}

local SCREEN = Types.v2(1280, 720)
Fake.SCREEN = SCREEN

-- Signals -------------------------------------------------------------------------

local SIGNAL = { __type = "RBXScriptSignal" }
SIGNAL.__index = SIGNAL
local function signal()
	return setmetatable({ handlers = {} }, SIGNAL)
end
function SIGNAL.Connect(s, fn)
	local entry = { fn = fn, on = true }
	table.insert(s.handlers, entry)
	return setmetatable({
		Connected = true,
		Disconnect = function(c)
			entry.on = false
			c.Connected = false
		end,
	}, { __type = "RBXScriptConnection" })
end
function SIGNAL.Once(s, fn)
	local c
	c = s:Connect(function(...)
		c:Disconnect()
		fn(...)
	end)
	return c
end
SIGNAL.ConnectParallel = SIGNAL.Connect
function SIGNAL.Wait(_s)
	error("fake Roblox: Signal:Wait() would block; fire it from the test instead")
end
function SIGNAL.Fire(s, ...)
	for _, entry in table.clone(s.handlers) do
		if entry.on then
			entry.fn(...)
		end
	end
end
Fake.signal = signal

-- Instances -----------------------------------------------------------------------

-- What each class also is (IsA).
local KINDS = {
	Part = { "BasePart", "PVInstance" },
	WedgePart = { "BasePart", "PVInstance" },
	CornerWedgePart = { "BasePart", "PVInstance" },
	MeshPart = { "BasePart", "PVInstance" },
	TrussPart = { "BasePart", "PVInstance" },
	Model = { "PVInstance" },
	Frame = { "GuiObject", "GuiBase2d" },
	TextLabel = { "GuiObject", "GuiBase2d" },
	TextButton = { "GuiObject", "GuiButton", "GuiBase2d" },
	TextBox = { "GuiObject", "GuiBase2d" },
	ImageLabel = { "GuiObject", "GuiBase2d" },
	ImageButton = { "GuiObject", "GuiButton", "GuiBase2d" },
	ScrollingFrame = { "GuiObject", "GuiBase2d" },
	CanvasGroup = { "GuiObject", "GuiBase2d" },
	ViewportFrame = { "GuiObject", "GuiBase2d" },
	ScreenGui = { "LayerCollector", "GuiBase2d" },
	BillboardGui = { "LayerCollector", "GuiBase2d" },
	SurfaceGui = { "LayerCollector", "GuiBase2d" },
	UIStroke = { "UIComponent" },
	UICorner = { "UIComponent" },
	UIPadding = { "UIComponent" },
	UIScale = { "UIComponent" },
	UIListLayout = { "UIComponent", "UIGridStyleLayout", "UILayout" },
	UIGridLayout = { "UIComponent", "UIGridStyleLayout", "UILayout" },
	UITextSizeConstraint = { "UIComponent", "UIConstraint" },
	UISizeConstraint = { "UIComponent", "UIConstraint" },
	UIAspectRatioConstraint = { "UIComponent", "UIConstraint" },
	UIGradient = { "UIComponent" },
	IntValue = { "ValueBase" },
	NumberValue = { "ValueBase" },
	StringValue = { "ValueBase" },
	BoolValue = { "ValueBase" },
	PointLight = { "Light" },
	SpotLight = { "Light" },
	SurfaceLight = { "Light" },
	Beam = {},
	Attachment = {},
	ParticleEmitter = {},
	Sound = {},
	Camera = { "PVInstance" },
	Player = {},
}

-- Plain defaults for properties nobody set.
local DEFAULTS = {
	Visible = true,
	Enabled = true,
	Transparency = 0,
	BackgroundTransparency = 0,
	TextTransparency = 0,
	ImageTransparency = 0,
	TextStrokeTransparency = 1,
	Text = "",
	TextSize = 14,
	TextScaled = false,
	TextWrapped = false,
	ZIndex = 1,
	LayoutOrder = 0,
	Rotation = 0,
	Rate = 0,
	Volume = 0.5,
	PlaybackSpeed = 1,
	Thickness = 1,
	Value = 0,
	Anchored = false,
	CanCollide = true,
	CanQuery = true,
	CanTouch = true,
	CastShadow = true,
	AlwaysOnTop = false,
	ResetOnSpawn = true,
	IgnoreGuiInset = false,
	Brightness = 1,
	Range = 8,
	FieldOfView = 70,
	ClockTime = 14,
	DisplayOrder = 0,
	TimePosition = 0,
	TimeLength = 0,
	IsPlaying = false,
	IsLoaded = true,
	Selectable = false,
	Active = false,
	AutoButtonColor = true,
	MaxTextSize = 100,
	MinTextSize = 1,
	Scale = 1,
	Padding = nil,
}

local EVENTS = {
	Activated = true,
	MouseButton1Click = true,
	MouseButton1Down = true,
	MouseButton1Up = true,
	MouseButton2Click = true,
	MouseEnter = true,
	MouseLeave = true,
	SelectionGained = true,
	SelectionLost = true,
	InputBegan = true,
	InputEnded = true,
	InputChanged = true,
	TouchTap = true,
	TouchStarted = true,
	TouchEnded = true,
	TouchMoved = true,
	TouchPinch = true,
	TouchSwipe = true,
	JumpRequest = true,
	LastInputTypeChanged = true,
	Changed = true,
	Touched = true,
	TouchEnded_ = true,
	ChildAdded = true,
	ChildRemoved = true,
	DescendantAdded = true,
	DescendantRemoving = true,
	AncestryChanged = true,
	Destroying = true,
	Completed = true,
	Ended = true,
	Played = true,
	Loaded = true,
	DidLoop = true,
	OnClientEvent = true,
	OnServerEvent = true,
	Event = true,
	PlayerAdded = true,
	PlayerRemoving = true,
	CharacterAdded = true,
	RenderStepped = true,
	Heartbeat = true,
	Stepped = true,
	PreRender = true,
	PreSimulation = true,
	PostSimulation = true,
	UpdateAvailable = true,
	FocusLost = true,
	Focused = true,
	MenuOpened = true,
	MenuClosed = true,
	GameInvitePromptClosed = true,
	PromptGamePassPurchaseFinished = true,
}

local INSTANCE = { __type = "Instance" }
local METHODS = {}
Fake.METHODS = METHODS -- tests may add one a module needs

local function new_instance(class: string, props: { [string]: any }?)
	local i = setmetatable({
		_class = class,
		_props = { Name = class },
		_children = {},
		_attrs = {},
		_signals = {},
		_prop_signals = {},
		_attr_signals = {},
		_parent = nil,
		_destroyed = false,
	}, INSTANCE)
	for k, v in props or {} do
		i[k] = v
	end
	return i
end
Fake.instance = new_instance

local function default_for(i, k)
	local class = rawget(i, "_class")
	local d = DEFAULTS[k]
	if d ~= nil then
		return d
	end
	local gui = class == "ScreenGui" or METHODS.IsA(i, "GuiObject") or class == "BillboardGui"
	if k == "AbsoluteSize" then
		if class == "ScreenGui" then
			return SCREEN
		end
		local size = rawget(i, "_props").Size
		if size and getmetatable(size) and getmetatable(size).__type == "UDim2" then
			local parent = rawget(i, "_parent")
			local base = if parent and parent ~= i then parent.AbsoluteSize else SCREEN
			if typeof(base) ~= "table" or base.X == nil then
				base = SCREEN
			end
			return Types.v2(
				size.X.Scale * base.X + size.X.Offset,
				size.Y.Scale * base.Y + size.Y.Offset
			)
		end
		return Types.v2(100, 100)
	elseif k == "AbsolutePosition" then
		return Types.v2(0, 0)
	elseif k == "AbsoluteRotation" then
		return 0
	elseif k == "TextBounds" then
		local text = rawget(i, "_props").Text or ""
		return Types.v2(#text * 8, 16)
	elseif k == "Size" then
		return if gui then Types.UDim2.new(0, 0, 0, 0) else Types.v3(4, 1, 2)
	elseif k == "Position" then
		return if gui then Types.UDim2.new(0, 0, 0, 0) else Types.v3(0, 0, 0)
	elseif k == "CFrame" then
		return Types.CFrame.new()
	elseif k == "AnchorPoint" then
		return Types.v2(0, 0)
	elseif k == "Color" or k == "BackgroundColor3" or k == "TextColor3" or k == "ImageColor3" then
		return Types.c3 and Types.c3(1, 1, 1) or Types.Color3.new(1, 1, 1)
	elseif k == "ViewportSize" then
		return SCREEN
	elseif k == "Parent" then
		return rawget(i, "_parent")
	elseif k == "ClassName" then
		return class
	end
	return nil
end

INSTANCE.__index = function(i, k)
	local props = rawget(i, "_props")
	local v = props[k]
	if v ~= nil then
		return v
	end
	if k == "Parent" then
		return rawget(i, "_parent")
	elseif k == "ClassName" then
		return rawget(i, "_class")
	end
	local m = METHODS[k]
	if m then
		return m
	end
	if EVENTS[k] then
		local s = rawget(i, "_signals")[k]
		if s == nil then
			s = signal()
			rawget(i, "_signals")[k] = s
		end
		return s
	end
	-- A child by name, as Roblox's dot access does.
	for _, c in rawget(i, "_children") do
		if c.Name == k then
			return c
		end
	end
	local d = default_for(i, k)
	if d ~= nil then
		return d
	end
	if string.match(k, "^%u") and type(k) == "string" then
		-- An unset property with no default reads as nil; a method the
		-- fake lacks is caught where it is called (nil is not callable).
		return nil
	end
	return nil
end

INSTANCE.__newindex = function(i, k, v)
	if rawget(i, "_destroyed") and k ~= "Parent" then
		error(`fake Roblox: setting {k} on destroyed {rawget(i, "_class")}`)
	end
	if k == "Parent" then
		local old = rawget(i, "_parent")
		if old == v then
			return
		end
		if v ~= nil and rawget(i, "_destroyed") then
			error(`fake Roblox: parenting destroyed {rawget(i, "_class")} {i.Name}`)
		end
		if old then
			local list = rawget(old, "_children")
			local at = table.find(list, i)
			if at then
				table.remove(list, at)
			end
			old.ChildRemoved:Fire(i)
		end
		rawset(i, "_parent", v)
		if v then
			assert(
				getmetatable(v) == INSTANCE,
				`fake Roblox: Parent must be an Instance, got {typeof(v)}`
			)
			table.insert(rawget(v, "_children"), i)
			v.ChildAdded:Fire(i)
		end
		return
	end
	if METHODS[k] or EVENTS[k] then
		error(`fake Roblox: cannot assign to {rawget(i, "_class")}.{k}`)
	end
	local props = rawget(i, "_props")
	local was = props[k]
	props[k] = v
	if was ~= v then
		local s = rawget(i, "_prop_signals")[k]
		if s then
			s:Fire()
		end
		local changed = rawget(i, "_signals").Changed
		if changed then
			changed:Fire(k)
		end
	end
end
INSTANCE.__tostring = function(i)
	return i.Name
end

function METHODS.IsA(i, name)
	local class = rawget(i, "_class")
	if class == name or name == "Instance" then
		return true
	end
	for _, k in KINDS[class] or {} do
		if k == name then
			return true
		end
	end
	return false
end
function METHODS.GetChildren(i)
	return table.clone(rawget(i, "_children"))
end
function METHODS.GetDescendants(i)
	local out = {}
	local function walk(n)
		for _, c in rawget(n, "_children") do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(i)
	return out
end
function METHODS.FindFirstChild(i, name, recursive)
	for _, c in rawget(i, "_children") do
		if c.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in rawget(i, "_children") do
			local f = c:FindFirstChild(name, true)
			if f then
				return f
			end
		end
	end
	return nil
end
function METHODS.FindFirstChildOfClass(i, class)
	for _, c in rawget(i, "_children") do
		if rawget(c, "_class") == class then
			return c
		end
	end
	return nil
end
function METHODS.FindFirstChildWhichIsA(i, class, recursive)
	for _, c in (if recursive then i:GetDescendants() else rawget(i, "_children")) do
		if c:IsA(class) then
			return c
		end
	end
	return nil
end
function METHODS.FindFirstAncestor(i, name)
	local p = rawget(i, "_parent")
	while p do
		if p.Name == name then
			return p
		end
		p = rawget(p, "_parent")
	end
	return nil
end
function METHODS.FindFirstAncestorOfClass(i, class)
	local p = rawget(i, "_parent")
	while p do
		if rawget(p, "_class") == class then
			return p
		end
		p = rawget(p, "_parent")
	end
	return nil
end
METHODS.FindFirstAncestorWhichIsA = function(i, class)
	local p = rawget(i, "_parent")
	while p do
		if p:IsA(class) then
			return p
		end
		p = rawget(p, "_parent")
	end
	return nil
end
function METHODS.WaitForChild(i, name)
	local c = i:FindFirstChild(name)
	if c == nil then
		error(`fake Roblox: {i:GetFullName()} has no child {name} to wait for`)
	end
	return c
end
function METHODS.IsDescendantOf(i, other)
	local p = rawget(i, "_parent")
	while p do
		if p == other then
			return true
		end
		p = rawget(p, "_parent")
	end
	return false
end
function METHODS.IsAncestorOf(i, other)
	return other:IsDescendantOf(i)
end
function METHODS.GetFullName(i)
	local names = { i.Name }
	local p = rawget(i, "_parent")
	while p do
		table.insert(names, 1, p.Name)
		p = rawget(p, "_parent")
	end
	return table.concat(names, ".")
end
function METHODS.Destroy(i)
	if rawget(i, "_destroyed") then
		return
	end
	local d = rawget(i, "_signals").Destroying
	if d then
		d:Fire()
	end
	for _, c in table.clone(rawget(i, "_children")) do
		c:Destroy()
	end
	i.Parent = nil
	rawset(i, "_destroyed", true)
end
function METHODS.ClearAllChildren(i)
	for _, c in table.clone(rawget(i, "_children")) do
		c:Destroy()
	end
end
function METHODS.Clone(i)
	local c = new_instance(rawget(i, "_class"))
	for k, v in rawget(i, "_props") do
		rawget(c, "_props")[k] = v
	end
	for k, v in rawget(i, "_attrs") do
		rawget(c, "_attrs")[k] = v
	end
	for _, child in rawget(i, "_children") do
		child:Clone().Parent = c
	end
	return c
end
function METHODS.GetAttribute(i, name)
	return rawget(i, "_attrs")[name]
end
function METHODS.GetAttributes(i)
	return table.clone(rawget(i, "_attrs"))
end
function METHODS.SetAttribute(i, name, value)
	local t = Types.typeof(value)
	assert(
		value == nil
			or t == "string"
			or t == "number"
			or t == "boolean"
			or t == "Vector3"
			or t == "Vector2"
			or t == "Color3"
			or t == "UDim2"
			or t == "CFrame",
		`fake Roblox: attribute {name} cannot hold a {t}`
	)
	local attrs = rawget(i, "_attrs")
	if attrs[name] ~= value then
		attrs[name] = value
		local s = rawget(i, "_attr_signals")[name]
		if s then
			s:Fire()
		end
	end
end
function METHODS.GetAttributeChangedSignal(i, name)
	local list = rawget(i, "_attr_signals")
	list[name] = list[name] or signal()
	return list[name]
end
function METHODS.GetPropertyChangedSignal(i, name)
	local list = rawget(i, "_prop_signals")
	list[name] = list[name] or signal()
	return list[name]
end
-- Particles, sounds and tweens: counted, never shown.
function METHODS.Emit(i, n)
	rawset(i, "_emitted", (rawget(i, "_emitted") or 0) + (n or 16))
end
function METHODS.Clear(_i) end
function METHODS.Play(i)
	rawset(i, "_played", (rawget(i, "_played") or 0) + 1)
	local goal = rawget(i, "_goal")
	if goal then
		for k, v in goal.props do
			goal.target[k] = v
		end
		i.Completed:Fire(Types.Enum.PlaybackState.Completed)
	end
end
function METHODS.Stop(_i) end
function METHODS.SetDistanceAttenuation(_i) end
function METHODS.UserOwnsGamePassAsync(_m)
	return false
end
function METHODS.PromptGamePassPurchase(_m) end
function METHODS.Pause(_i) end
function METHODS.Resume(_i) end
function METHODS.Cancel(_i) end
-- Remotes: what was sent is kept for the test to read.
local function remote_log(i)
	local log = rawget(i, "_sent")
	if log == nil then
		log = {}
		rawset(i, "_sent", log)
	end
	return log
end
-- One place holds the server and the one client, so a remote carries
-- straight across: FireServer reaches OnServerEvent with the local player.
function METHODS.FireServer(i, ...)
	table.insert(remote_log(i), table.pack(...))
	local player = rawget(i, "_player")
	i.OnServerEvent:Fire(player, ...)
end
function METHODS.FireClient(i, player, ...)
	table.insert(remote_log(i), table.pack(...))
	if player == rawget(i, "_player") then
		i.OnClientEvent:Fire(...)
	end
end
function METHODS.FireAllClients(i, ...)
	table.insert(remote_log(i), table.pack(...))
	i.OnClientEvent:Fire(...)
end
function METHODS.Fire(i, ...)
	i.Event:Fire(...)
end
function METHODS.PivotTo(i, cf)
	i.CFrame = cf
end
function METHODS.GetPivot(i)
	return i.CFrame
end
function METHODS.BulkMoveTo(_ws, parts, cframes)
	for k, p in parts do
		p.CFrame = cframes[k]
	end
end
function METHODS.WorldToViewportPoint(cam, p)
	local local_p = cam.CFrame:PointToObjectSpace(p)
	local depth = -local_p.Z
	local f = 1 / math.tan(math.rad(cam.FieldOfView) / 2)
	local vs = cam.ViewportSize
	local x = (local_p.X / math.max(depth, 1e-6)) * f * (vs.Y / 2) + vs.X / 2
	local y = -(local_p.Y / math.max(depth, 1e-6)) * f * (vs.Y / 2) + vs.Y / 2
	return Types.v3(x, y, depth), depth > 0 and x >= 0 and x <= vs.X and y >= 0 and y <= vs.Y
end
METHODS.WorldToScreenPoint = METHODS.WorldToViewportPoint
function METHODS.Raycast(_ws)
	return nil
end
function METHODS.GetPartBoundsInBox(_ws)
	return {}
end
function METHODS.GetPartsInPart(_ws)
	return {}
end

Fake.INSTANCE = INSTANCE

local Instance = {
	new = function(class, parent)
		local i = new_instance(class)
		if parent then
			i.Parent = parent
		end
		return i
	end,
}

Fake.Instance = Instance
Fake.METHODS = METHODS
return Fake
