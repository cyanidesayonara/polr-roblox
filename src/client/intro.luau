--!strict
-- The title: the LEASH FIESTA wordmark over a flyover of the neighborhood
-- that lands on this player's pair. The dog answers the stick from the
-- first frame (BACKLOG item 24: playing within 10 seconds), and any press
-- or touch skips the flyover home at once. The menu can play it again.
local UserInputService = game:GetService("UserInputService")

local Shots = require("./city/shots")
local UiKit = require("./ui_kit")

local Intro = {}

local LOGO_OUT = 4.3 -- s
local BLOCK_W, BLOCK_H = 420, 310 -- px before scaling
local STICK_SKIP = 0.5 -- how far a gamepad stick must push to skip
local SCREEN_SHARE = 0.5 -- of the screen's height the title may take
local SHORT_SHARE = 0.68 -- and on a phone held sideways
local HINT_UP, SHORT_HINT_UP = 110, 52 -- px from the bottom to the hint's top
local TAGLINE = "Your human is on the phone. The leash is yours."

export type Intro = {
	gui: ScreenGui,
	logo: Frame,
	tagline: TextLabel,
	hint: TextLabel,
	clock: number,
	running: boolean,
	skipped_at: number?, -- clock when skipped
	skip_from: Shots.Pose?,
	last: Shots.Pose?,
	hidden: boolean,
}

local function hide(intro: Intro)
	if intro.hidden then
		return
	end
	intro.hidden = true
	UiKit.tween(intro.logo, 0.5, { Position = UDim2.fromOffset(0, -40) })
	for _, d in intro.logo:GetDescendants() do
		if d:IsA("TextLabel") then
			UiKit.fade_words(d, 0.4, 1)
		end
	end
	UiKit.fade_words(intro.tagline, 0.4, 1)
	UiKit.tween(intro.hint, 0.3, { TextTransparency = 1, BackgroundTransparency = 1 })
end

function Intro.new(player_gui: Instance): Intro
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "Title"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	-- Logo and tagline in one block, scaled to the screen: on a phone in
	-- landscape it must leave the pair in view.
	local block = Instance.new("Frame")
	block.Name = "Block"
	block.BackgroundTransparency = 1
	block.AnchorPoint = Vector2.new(0.5, 0)
	block.Size = UDim2.fromOffset(BLOCK_W, BLOCK_H)
	block.Position = UDim2.fromScale(0.5, 0.06)
	local logo = UiKit.logo(block, BLOCK_W)
	local tagline = UiKit.text(
		block,
		TAGLINE,
		UDim2.new(1.3, 0, 0, 30),
		UDim2.new(-0.15, 0, 0, BLOCK_W * 0.66),
		22,
		UiKit.BOLD,
		UiKit.CREAM
	)
	tagline.TextTransparency = 1
	UiKit.stroke(tagline, UiKit.NAVY, 2).Transparency = 1
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = block
	block.Parent = gui
	local hint = UiKit.text(
		gui,
		if UserInputService.TouchEnabled then "Touch to play" else "Move to play",
		UDim2.fromOffset(200, 40),
		UDim2.new(0.5, 0, 1, -HINT_UP),
		20,
		UiKit.BOLD,
		UiKit.NAVY
	)
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.BackgroundColor3 = UiKit.SAFFRON
	hint.BackgroundTransparency = 0
	UiKit.corner(hint, 20)
	gui.Parent = player_gui
	local intro: Intro = {
		gui = gui,
		logo = logo,
		tagline = tagline,
		hint = hint,
		clock = 0,
		running = true,
		hidden = false,
	}
	-- Sized once the gui is laid out: the viewport can still be 1 by 1
	-- this early in a join.
	local short = UiKit.is_short(gui)
	hint.Position = UDim2.new(0.5, 0, 1, -(if short then SHORT_HINT_UP else HINT_UP))
	local share = if short then SHORT_SHARE else SCREEN_SHARE
	local fit = math.clamp(UiKit.view_size(gui).Y * share / BLOCK_H, 0.45, 1.15)
	scale.Scale = fit * 0.6
	UiKit.tween(scale, 0.7, { Scale = fit }, Enum.EasingStyle.Back)
	task.delay(0.9, function()
		if not intro.hidden then
			UiKit.fade_words(tagline, 0.5, 0)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		local t = input.UserInputType
		local presses = t == Enum.UserInputType.Keyboard
			or t == Enum.UserInputType.Touch
			or t == Enum.UserInputType.MouseButton1
			or t == Enum.UserInputType.Gamepad1
		if presses then
			Intro.skip(intro)
		end
	end)
	-- A stick pushed is a change, not a press: it skips too ("Move to play").
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 and input.Position.Magnitude > STICK_SKIP then
			Intro.skip(intro)
		end
	end)
	return intro
end

function Intro.skip(intro: Intro)
	if intro.running and intro.skipped_at == nil and intro.last then
		intro.skipped_at = intro.clock
		intro.skip_from = intro.last
		hide(intro)
	end
end

-- Whether the title has the screen: the round's own signs wait under it.
function Intro.showing(intro: Intro): boolean
	return intro.running and not intro.hidden
end

-- Plays the flyover again from the start (the menu's Replay).
function Intro.replay(intro: Intro)
	intro.clock = 0
	intro.running = true
	intro.skipped_at = nil
	intro.skip_from = nil
	intro.hidden = false
	intro.logo.Position = UDim2.fromOffset(0, 0)
	for _, d in intro.gui:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextTransparency = 0
		elseif d:IsA("UIStroke") then
			d.Transparency = 0
		end
	end
	intro.hint.BackgroundTransparency = 0
end

-- The camera's pose while the title plays, given the play camera's (home);
-- nil once it has landed.
function Intro.camera(intro: Intro, dt: number, home: Shots.Pose): Shots.Pose?
	if not intro.running then
		return nil
	end
	intro.clock += dt
	if intro.clock > LOGO_OUT then
		hide(intro)
	end
	local pose: Shots.Pose
	local skipped = intro.skipped_at
	if skipped and intro.skip_from then
		local t = intro.clock - skipped
		if t >= Shots.SKIP_SECONDS then
			intro.running = false
			return nil
		end
		pose = Shots.home_in(intro.skip_from, home, t)
	else
		if intro.clock >= Shots.INTRO_SECONDS then
			intro.running = false
			hide(intro)
			return nil
		end
		pose = Shots.intro(intro.clock, home)
	end
	intro.last = pose
	return pose
end

return Intro
