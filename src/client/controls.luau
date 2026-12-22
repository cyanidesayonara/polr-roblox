--!strict
-- What the player asks for, from whatever they hold: a move on the ground
-- plane and two buttons, Plant (hold) and Bark (press), as docs/PLAN.md
-- asks (phones first). The camera never turns, so screen up is north (-z).
--   Keyboard: WASD or arrows; Space plants; E barks.
--   Gamepad: left stick; R2 or B plants; A or X barks.
--   Touch: a stick wherever the left thumb lands; Plant and Bark buttons
--   on the right.
local UserInputService = game:GetService("UserInputService")

local Controls = {}

local DEADZONE = 0.15
local STICK_RADIUS = 60 -- px of thumb travel for a full push
local NAVY = Color3.fromHex("#14203d")
local INK = Color3.fromHex("#f4f1ea")
local SAFFRON = Color3.fromHex("#ffb020")
local MAGENTA = Color3.fromHex("#e5487a")

local touch_move = Vector2.zero
local stick_input: InputObject? = nil
local stick_origin = Vector2.zero
local stick_held = false -- a pinch has the fingers
local hide_stick: (() -> ())? = nil
local plant_touches: { [InputObject]: boolean } = {}
local barked = false
local buttons: { TextButton } = {}
-- What a new player is shown (Controls.point): a stick working by itself,
-- and a rim that pulses round a button.
local ghost: Frame? = nil
local ghost_knob: Frame? = nil
local rims: { [string]: UIStroke } = {}
local scoreboard_up, title_up = false, false

local function round(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function button(
	gui: ScreenGui,
	text: string,
	color: Color3,
	size: number,
	pos: UDim2
): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(size, size)
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = pos
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.15
	b.Text = text
	b.TextColor3 = NAVY
	b.Font = Enum.Font.GothamBold
	b.TextSize = math.floor(size / 5)
	b.AutoButtonColor = true
	round(b)
	b.Parent = gui
	return b
end

local function pressing(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function build_touch(parent: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "LeashControls"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- The left half takes the stick, wherever the thumb lands.
	local zone = Instance.new("Frame")
	zone.Size = UDim2.fromScale(0.5, 1)
	zone.BackgroundTransparency = 1
	zone.Parent = gui
	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromOffset(STICK_RADIUS * 2, STICK_RADIUS * 2)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundColor3 = INK
	ring.BackgroundTransparency = 0.6
	ring.Visible = false
	round(ring)
	ring.Parent = gui
	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(56, 56)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = INK
	knob.BackgroundTransparency = 0.2
	knob.Visible = false
	round(knob)
	knob.Parent = gui
	hide_stick = function()
		stick_input = nil
		touch_move = Vector2.zero
		ring.Visible = false
		knob.Visible = false
	end
	zone.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or stick_input or stick_held then
			return
		end
		stick_input = input
		stick_origin = Vector2.new(input.Position.X, input.Position.Y)
		ring.Position = UDim2.fromOffset(stick_origin.X, stick_origin.Y)
		knob.Position = ring.Position
		ring.Visible = true
		knob.Visible = true
	end)
	UserInputService.TouchMoved:Connect(function(input)
		if input ~= stick_input then
			return
		end
		local d = Vector2.new(input.Position.X, input.Position.Y) - stick_origin
		if d.Magnitude > STICK_RADIUS then
			d = d.Unit * STICK_RADIUS
		end
		touch_move = d / STICK_RADIUS
		knob.Position = UDim2.fromOffset(stick_origin.X + d.X, stick_origin.Y + d.Y)
	end)
	UserInputService.TouchEnded:Connect(function(input)
		if input == stick_input then
			(hide_stick :: () -> ())()
		end
		plant_touches[input] = nil
	end)
	local plant = button(gui, "PLANT", SAFFRON, 130, UDim2.new(1, -28, 1, -36))
	plant.InputBegan:Connect(function(input)
		if pressing(input) then
			plant_touches[input] = true
		end
	end)
	plant.InputEnded:Connect(function(input)
		plant_touches[input] = nil
	end)
	local bark = button(gui, "BARK", MAGENTA, 86, UDim2.new(1, -176, 1, -40))
	buttons = { plant, bark }
	bark.InputBegan:Connect(function(input)
		if pressing(input) then
			barked = true
		end
	end)
	for name, b in { plant = plant, bark = bark } do
		local rim = Instance.new("UIStroke")
		rim.Color = INK
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rim.Enabled = false
		rim.Parent = b
		rims[name] = rim
	end
	local base = ring:Clone()
	base.Name = "Ghost"
	base.AnchorPoint = Vector2.new(0, 1)
	base.Position = UDim2.new(0, 60, 1, -36)
	base.Parent = gui
	local thumb = knob:Clone()
	thumb.Visible = true
	thumb.Parent = base
	ghost, ghost_knob = base, thumb
	gui.Parent = parent
end

-- Points at the stick ("run"), a button ("plant", "bark") or nothing, on a
-- touch screen. Call every frame while it should.
function Controls.point(at: string?)
	local t = os.clock()
	if ghost and ghost_knob then
		ghost.Visible = at == "run" and stick_input == nil
		ghost_knob.Position = UDim2.fromScale(0.5 + 0.35 * math.sin(t * 3), 0.5)
	end
	for name, rim in rims do
		rim.Enabled = name == at
		rim.Thickness = 5 + 2 * math.sin(t * 6)
	end
end

-- Keyboard and gamepad hints live in the round HUD's legend
-- (tag_view.luau), one per round; a second hint here overlapped it.
function Controls.init(player_gui: Instance)
	if UserInputService.TouchEnabled then
		build_touch(player_gui)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local k = input.KeyCode
		if k == Enum.KeyCode.E or k == Enum.KeyCode.ButtonA or k == Enum.KeyCode.ButtonX then
			barked = true
		end
	end)
end

-- While two fingers pinch (camera_rig.luau), neither steers.
function Controls.hold_stick(on: boolean)
	stick_held = on
	if on and hide_stick then
		hide_stick()
	end
end

local function show_buttons()
	for _, b in buttons do
		b.Visible = not scoreboard_up and not title_up
	end
end

-- The touch buttons hide while the scoreboard is up: neither does anything
-- for the round between rounds, and on phones in landscape the board needs
-- the room. The stick stays.
function Controls.set_scoreboard(up: boolean)
	scoreboard_up = up
	show_buttons()
end

-- And while the title plays, whose hint they would lie under.
function Controls.set_title(up: boolean)
	title_up = up
	show_buttons()
end

local function key(...: Enum.KeyCode): boolean
	for _, k in { ... } do
		if UserInputService:IsKeyDown(k) then
			return true
		end
	end
	return false
end

local function gamepad_stick(): Vector2
	if not UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1) then
		return Vector2.zero
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			-- Stick up is +y; north on the screen is -z.
			local v = Vector2.new(input.Position.X, -input.Position.Y)
			if v.Magnitude < DEADZONE then
				return Vector2.zero
			end
			return v.Unit * math.min((v.Magnitude - DEADZONE) / (1 - DEADZONE), 1)
		end
	end
	return Vector2.zero
end

local function gamepad_down(...: Enum.KeyCode): boolean
	if not UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1) then
		return false
	end
	for _, k in { ... } do
		if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, k) then
			return true
		end
	end
	return false
end

-- This frame's move (x east, z south; length at most 1), whether Plant is
-- held, and whether Bark was pressed since the last read.
function Controls.read(): (number, number, boolean, boolean)
	local m = Vector2.zero
	if key(Enum.KeyCode.W, Enum.KeyCode.Up) then
		m += Vector2.new(0, -1)
	end
	if key(Enum.KeyCode.S, Enum.KeyCode.Down) then
		m += Vector2.new(0, 1)
	end
	if key(Enum.KeyCode.A, Enum.KeyCode.Left) then
		m += Vector2.new(-1, 0)
	end
	if key(Enum.KeyCode.D, Enum.KeyCode.Right) then
		m += Vector2.new(1, 0)
	end
	if m.Magnitude > 0 then
		m = m.Unit
	else
		m = gamepad_stick()
		if m.Magnitude == 0 then
			m = touch_move
		end
	end
	local plant = key(Enum.KeyCode.Space)
		or gamepad_down(Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonB)
	plant = plant or next(plant_touches) ~= nil
	local bark = barked
	barked = false
	return m.X, m.Y, plant, bark
end

return Controls
