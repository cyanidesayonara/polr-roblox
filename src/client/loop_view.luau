--!strict
-- The loop on screen: chevrons painted on the plaça's paving round the
-- course, pointing the way every human walks, and a stamp when a pair
-- comes in ("1ST!" for yours, "<name> IS IN" for another's).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local LoopRound = require(Sim:WaitForChild("loop_round"))

local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local LoopView = {}

local CHEVRON_EVERY = 3 -- m round the course
local CHEVRON_ARM = 0.7 -- m, each arm of the painted V
local CHEVRON_WIDTH = 0.16 -- m
local PAINT_LIFT = 0.04 -- m: over the plaça's own paint
local STAMP_SECONDS = 2.4
local PAINT = Color3.fromHex("#f4f1ea")

export type LoopView = {
	model: Model,
	parent: Instance,
	gui: ScreenGui,
	stamp: TextLabel,
	on: boolean,
}

local function ordinal(n: number): string
	local tail = if n % 100 >= 11 and n % 100 <= 13
		then "TH"
		elseif n % 10 == 1 then "ST"
		elseif n % 10 == 2 then "ND"
		elseif n % 10 == 3 then "RD"
		else "TH"
	return `{n}{tail}`
end
LoopView.ordinal = ordinal

local function paint(model: Model, at: Vector3, dir: Vector3)
	-- A V opening back down the course: two arms from the tip.
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for _, s in { 1, -1 } do
		local back = (-dir + side * s).Unit
		local mid = at + back * (CHEVRON_ARM / 2) + Vector3.new(0, if s == 1 then 0.002 else 0, 0)
		local arm = Instance.new("Part")
		arm.Name = "chevron"
		arm.Anchored = true
		arm.CanCollide = false
		arm.CanQuery = false
		arm.CanTouch = false
		arm.CastShadow = false
		arm.Material = Enum.Material.SmoothPlastic
		arm.Color = PAINT
		arm.Transparency = 0.25
		arm.Size = Vector3.new(CHEVRON_WIDTH, 0.02, CHEVRON_ARM)
		arm.CFrame = CFrame.lookAt(mid, mid + back)
		arm.Parent = model
	end
end

-- floor: the paving's height at the course.
function LoopView.new(world: Instance, player_gui: Instance, floor: number): LoopView
	local model = Instance.new("Model")
	model.Name = "Loop"
	local lap = LoopRound.lap()
	local s = CHEVRON_EVERY / 2
	while s < lap do
		local p, dir = LoopRound.point(s)
		paint(model, Vector3.new(p.x, floor + PAINT_LIFT, p.z), Vector3.new(dir.x, 0, dir.z))
		s += CHEVRON_EVERY
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Loop"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local stamp = UiKit.text(
		gui,
		"1ST!",
		UDim2.fromOffset(520, 140),
		UDim2.fromScale(0.5, 0.3),
		110,
		UiKit.HEAD,
		UiKit.CORAL
	)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(stamp, UiKit.NAVY, 6)
	stamp.Visible = false
	gui.Parent = player_gui
	local view: LoopView = {
		model = model,
		parent = world,
		gui = gui,
		stamp = stamp,
		on = false,
	}
	LoopView.show(view, false)
	return view
end

-- on: a race is being run (or its scoreboard shows).
function LoopView.show(view: LoopView, on: boolean)
	if on == view.on and (on or view.model.Parent == nil) then
		return
	end
	view.on = on
	view.model.Parent = if on then view.parent else nil
	if not on then
		view.stamp.Visible = false
	end
end

local function stamp(view: LoopView, text: string, color: Color3, size: number)
	local label = view.stamp
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.Visible = true
	label.Rotation = -10
	local s = label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = label
	s.Scale = 1.8
	UiKit.tween(s, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	UiKit.tween(label, 0.4, { Rotation = -3 }, Enum.EasingStyle.Back)
	task.delay(STAMP_SECONDS, function()
		if label.Text == text then
			label.Visible = false
		end
	end)
end

-- A message (LoopHost.read's table); own: this player's id; name: a
-- player's display name. Returns this player's finishing place when it
-- came in with this message, else 0.
function LoopView.receive(view: LoopView, s: any, own: number, name: (id: number) -> string): number
	local f = s.finish
	if not f then
		return 0
	end
	if f.id == own then
		stamp(view, `{ordinal(f.place)}!`, if f.place == 1 then UiKit.SAFFRON else UiKit.CORAL, 120)
		Sounds.play("big_pickup")
		return f.place
	end
	if f.place == 1 then
		stamp(view, `{string.upper(name(f.id))} IS IN`, UiKit.CREAM, 64)
		Sounds.play("pickup")
	end
	return 0
end

return LoopView
