--!strict
-- The game's look on screen, in one place: the trencadís palette
-- (docs/SERIES.md), fonts, panels, buttons that press and lift and the
-- LEASH FIESTA wordmark built from text: LEASH in the leash red, FIESTA in
-- the ink, every letter rimmed in cream over a warm brown drop, tilted
-- slightly up toward the leash's pull.
local TweenService = game:GetService("TweenService")

local UiKit = {}

-- How far a panel's drop shows under its face, in pixels.
local PANEL_DROP = 6

UiKit.NAVY = Color3.fromHex("#14203d")
UiKit.DEEP = Color3.fromHex("#0b1430")
UiKit.RAISED = Color3.fromHex("#1d2c52")
UiKit.CREAM = Color3.fromHex("#f4f1ea")
UiKit.SAFFRON = Color3.fromHex("#ffb020")
UiKit.TURQUOISE = Color3.fromHex("#1fc9b7")
UiKit.MAGENTA = Color3.fromHex("#e5487a")
UiKit.LEAF = Color3.fromHex("#8bcb3c")
UiKit.CORAL = Color3.fromHex("#ff6b5a")
-- The wordmark's own (docs/SERIES.md, The name and the logo).
UiKit.LOGO_RED = Color3.fromHex("#bd4733")
UiKit.LOGO_INK = Color3.fromHex("#452617")
UiKit.LOGO_RIM = Color3.fromHex("#fff7e0")
UiKit.LOGO_DROP = Color3.fromHex("#734024")

UiKit.HEAD = Enum.Font.GothamBlack
UiKit.BODY = Enum.Font.GothamMedium
UiKit.BOLD = Enum.Font.GothamBold
UiKit.TOUCH = 44 -- px, the smallest touch target
-- px: a screen lower than this is a phone held sideways, where the menu,
-- the scoreboard and the invite lay out wide instead of tall.
UiKit.SHORT = 490
-- Name tags and speech bubbles keep their size in pixels, so on a small
-- screen they shrink: full size from this height up, never under the least.
local TAG_FULL = 620
local TAG_LEAST = 0.68

function UiKit.tween(
	obj: Instance,
	seconds: number,
	props: { [string]: any },
	style: Enum.EasingStyle?
)
	local t = TweenService:Create(
		obj,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end

function UiKit.corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

function UiKit.stroke(parent: Instance, color: Color3, px: number, contextual: boolean?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = px
	s.LineJoinMode = Enum.LineJoinMode.Round
	if contextual then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	s.Parent = parent
	return s
end

function UiKit.pad(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.Parent = parent
end

-- A navy card with a soft drop under it.
function UiKit.panel(
	parent: Instance,
	name: string,
	size: UDim2,
	pos: UDim2,
	anchor: Vector2?
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
	-- The frame itself is the drop: a child always draws over its parent,
	-- so the navy face is a child that stops DROP px short of the bottom,
	-- leaving the drop showing as a band under it. Content parented to the
	-- panel keeps the default ZIndex 1 and draws over the face's 0.
	f.BackgroundColor3 = UiKit.DEEP
	f.BackgroundTransparency = 0.45
	f.BorderSizePixel = 0
	UiKit.corner(f, 18)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, -PANEL_DROP)
	face.BackgroundColor3 = UiKit.NAVY
	face.BackgroundTransparency = 0.04
	face.BorderSizePixel = 0
	face.ZIndex = 0
	UiKit.corner(face, 18)
	UiKit.stroke(face, UiKit.RAISED, 2, true)
	face.Parent = f
	f.Parent = parent
	return f
end

function UiKit.text(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	px: number,
	font: Enum.Font?,
	color: Color3?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = font or UiKit.BODY
	l.Text = text
	l.TextColor3 = color or UiKit.CREAM
	l.TextScaled = true
	l.TextWrapped = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = px
	fit.MinTextSize = math.min(px, 11)
	fit.Parent = l
	l.Parent = parent
	return l
end

-- The size a ScreenGui lays out in, after Roblox's top bar and the notch
-- are taken out; the camera's viewport until the gui has been laid out.
function UiKit.view_size(gui: ScreenGui): Vector2
	local size = gui.AbsoluteSize
	if size.X > 1 and size.Y > 1 then
		return size
	end
	return workspace.CurrentCamera.ViewportSize
end

function UiKit.is_short(gui: ScreenGui): boolean
	return UiKit.view_size(gui).Y < UiKit.SHORT
end

function UiKit.tag_scale(): number
	return math.clamp(workspace.CurrentCamera.ViewportSize.Y / TAG_FULL, TAG_LEAST, 1)
end

-- Fades a label's words and their outline together: an outline has a
-- transparency of its own and stays behind if only the words fade.
function UiKit.fade_words(label: TextLabel, seconds: number, transparency: number)
	UiKit.tween(label, seconds, { TextTransparency = transparency })
	local outline = label:FindFirstChildOfClass("UIStroke")
	if outline then
		UiKit.tween(outline, seconds, { Transparency = transparency })
	end
end

-- A rounded button that dips when pressed and lifts on hover. kind picks
-- its color: "primary" saffron (what to do next), "plain" raised navy.
function UiKit.button(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	kind: string?,
	on_click: () -> ()
): TextButton
	local primary = kind == "primary"
	local b = Instance.new("TextButton")
	b.Name = text
	b.AutoButtonColor = false
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = if primary then UiKit.SAFFRON else UiKit.RAISED
	b.TextColor3 = if primary then UiKit.NAVY else UiKit.CREAM
	b.Font = UiKit.BOLD
	b.TextSize = 18
	b.Text = text
	b.BorderSizePixel = 0
	UiKit.corner(b, 12)
	local rim = UiKit.stroke(b, if primary then UiKit.LOGO_RIM else UiKit.NAVY, 2, true)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	local function rest()
		UiKit.tween(scale, 0.12, { Scale = 1 })
		rim.Color = if primary then UiKit.LOGO_RIM else UiKit.NAVY
	end
	b.MouseEnter:Connect(function()
		UiKit.tween(scale, 0.12, { Scale = 1.04 })
		rim.Color = UiKit.SAFFRON
	end)
	b.MouseLeave:Connect(rest)
	-- A tap fires MouseEnter but often no MouseLeave: let go, and rest.
	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			rest()
		end
	end)
	b.MouseButton1Down:Connect(function()
		UiKit.tween(scale, 0.06, { Scale = 0.95 })
	end)
	b.MouseButton1Up:Connect(function()
		UiKit.tween(scale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	b.Activated:Connect(on_click)
	b.Parent = parent
	return b
end

-- One word of the wordmark: the drop, then the rimmed face over it.
local function logo_word(parent: Instance, word: string, color: Color3, y: number, h: number)
	local drop = UiKit.text(
		parent,
		word,
		UDim2.fromScale(1, h),
		UDim2.new(0, 5, y, 6),
		200,
		UiKit.HEAD,
		UiKit.LOGO_DROP
	)
	drop.Name = word .. "_drop"
	UiKit.stroke(drop, UiKit.LOGO_DROP, 5)
	local face = UiKit.text(
		parent,
		word,
		UDim2.fromScale(1, h),
		UDim2.fromScale(0, y),
		200,
		UiKit.HEAD,
		color
	)
	face.Name = word
	face.ZIndex = 2
	UiKit.stroke(face, UiKit.LOGO_RIM, 4)
end

-- The LEASH FIESTA wordmark, about width px wide, with the series line
-- above it (docs/SERIES.md).
function UiKit.logo(parent: Instance, width: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Logo"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(width, width * 0.62)
	f.Rotation = -4
	local line = UiKit.text(
		f,
		"A Path of Leash Resistance game",
		UDim2.fromScale(1, 0.13),
		UDim2.fromScale(0, 0),
		28,
		UiKit.BOLD,
		UiKit.LOGO_INK
	)
	line.Name = "Series"
	UiKit.stroke(line, UiKit.LOGO_RIM, 2.5)
	logo_word(f, "LEASH", UiKit.LOGO_RED, 0.13, 0.5)
	logo_word(f, "FIESTA", UiKit.LOGO_INK, 0.6, 0.38)
	f.Parent = parent
	return f
end

return UiKit
