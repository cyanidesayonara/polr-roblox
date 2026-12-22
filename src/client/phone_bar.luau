--!strict
-- The round on a phone held sideways: the time, what to do and your points
-- in the free strip of the top bar, between the Menu button and the collar,
-- so nothing of the plaça lies under them. tag_view.luau fills it.
local UiKit = require("./ui_kit")

local PhoneBar = {}

local LEFT = 112 -- px: past the Menu button
local RIGHT = 60 -- px: short of the collar's
local HIGH = 34 -- px
local CLOCK, POINTS, GAP = 62, 76, 6 -- px wide

export type PhoneBar = {
	gui: ScreenGui,
	clock: TextLabel,
	banner: TextLabel,
	points: TextLabel,
}

local function cell(parent: Instance, name: string, size: UDim2, pos: UDim2, px: number): TextLabel
	local l = UiKit.text(parent, "", size, pos, px, UiKit.HEAD, UiKit.CREAM)
	l.Name = name
	l.BackgroundColor3 = UiKit.NAVY
	l.BackgroundTransparency = 0.15
	UiKit.corner(l, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 7)
	pad.PaddingRight = UDim.new(0, 7)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = l
	return l
end

function PhoneBar.new(player_gui: Instance): PhoneBar
	local gui = Instance.new("ScreenGui")
	gui.Name = "PhoneBar"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	gui.Enabled = false
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.AnchorPoint = Vector2.new(0, 0.5)
	strip.Position = UDim2.new(0, LEFT, 0.5, 0)
	strip.Size = UDim2.new(1, -LEFT - RIGHT, 0, HIGH)
	strip.Parent = gui
	local clock = cell(strip, "Clock", UDim2.new(0, CLOCK, 1, 0), UDim2.new(), 18)
	local banner = cell(
		strip,
		"Banner",
		UDim2.new(1, -CLOCK - POINTS - 2 * GAP, 1, 0),
		UDim2.fromOffset(CLOCK + GAP, 0),
		18
	)
	local points =
		cell(strip, "Points", UDim2.new(0, POINTS, 1, 0), UDim2.new(1, -POINTS, 0, 0), 17)
	points.TextColor3 = UiKit.SAFFRON
	gui.Parent = player_gui
	return { gui = gui, clock = clock, banner = banner, points = points }
end

local function copy(to: TextLabel, from: TextLabel)
	to.Text = from.Text
	to.TextColor3 = from.TextColor3
	to.Rotation = from.Rotation
end

-- Shows what the big chips say; big: the big banner is up, so this one
-- keeps quiet.
function PhoneBar.show(
	bar: PhoneBar,
	clock: TextLabel,
	banner: TextLabel,
	points: TextLabel,
	big: boolean
)
	copy(bar.clock, clock)
	copy(bar.banner, banner)
	copy(bar.points, points)
	bar.banner.BackgroundColor3 = banner.BackgroundColor3
	bar.banner.Visible = not big
end

return PhoneBar
