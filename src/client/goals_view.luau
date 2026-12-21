--!strict
-- Goals on screen: a small chip under the top bar with how many are done
-- (it opens the menu's Goals page), and a toast that slides in when one is
-- met. The rules are src/sim/goals.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("goals"))
local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local GoalsView = {}

local TOAST_SECONDS = 2.6

export type GoalsView = {
	state: Goals.State,
	chip: TextButton,
	toast: Frame,
	toast_text: TextLabel,
	queue: { string },
	busy: boolean,
}

function GoalsView.new(player_gui: Instance, state: Goals.State, on_chip: () -> ()): GoalsView
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "Goals"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	local chip = UiKit.button(
		gui,
		"",
		UDim2.fromOffset(128, UiKit.TOUCH),
		UDim2.fromOffset(14, 66),
		"plain",
		on_chip
	)
	chip.BackgroundColor3 = UiKit.NAVY
	chip.BackgroundTransparency = 0.15
	chip.TextSize = 15
	local toast = UiKit.panel(
		gui,
		"Toast",
		UDim2.fromOffset(330, 64),
		UDim2.new(1, 360, 0, 70),
		Vector2.new(1, 0)
	)
	local tick = Instance.new("TextLabel")
	tick.Size = UDim2.fromOffset(40, 40)
	tick.Position = UDim2.new(0, 12, 0.5, -20)
	tick.BackgroundColor3 = UiKit.LEAF
	tick.Font = UiKit.HEAD
	tick.TextSize = 24
	tick.TextColor3 = UiKit.NAVY
	tick.Text = "+"
	tick.BorderSizePixel = 0
	UiKit.corner(tick, 20)
	tick.Parent = toast
	local small = UiKit.text(
		toast,
		"GOAL DONE",
		UDim2.new(1, -72, 0, 18),
		UDim2.fromOffset(62, 8),
		14,
		UiKit.HEAD,
		UiKit.LEAF
	)
	small.TextXAlignment = Enum.TextXAlignment.Left
	local text = UiKit.text(
		toast,
		"",
		UDim2.new(1, -72, 0, 28),
		UDim2.fromOffset(62, 27),
		20,
		UiKit.BOLD,
		UiKit.CREAM
	)
	text.TextXAlignment = Enum.TextXAlignment.Left
	gui.Parent = player_gui
	local view: GoalsView =
		{ state = state, chip = chip, toast = toast, toast_text = text, queue = {}, busy = false }
	GoalsView.refresh(view)
	return view
end

function GoalsView.refresh(view: GoalsView)
	view.chip.Text = `Goals {Goals.done_count(view.state)}/{#Goals.LIST}`
end

local function next_toast(view: GoalsView)
	local text = table.remove(view.queue, 1)
	if text == nil then
		view.busy = false
		return
	end
	view.busy = true
	view.toast_text.Text = text
	Sounds.play("big_pickup")
	UiKit.tween(view.toast, 0.4, { Position = UDim2.new(1, -14, 0, 70) }, Enum.EasingStyle.Back)
	task.delay(TOAST_SECONDS, function()
		UiKit.tween(view.toast, 0.3, { Position = UDim2.new(1, 360, 0, 70) }, Enum.EasingStyle.Quad)
		task.delay(0.35, function()
			next_toast(view)
		end)
	end)
end

-- Counts toward goal id; toasts it when that finished it.
function GoalsView.note(view: GoalsView, id: string, amount: number?)
	local done = Goals.note(view.state, id, amount)
	if done == nil then
		return
	end
	GoalsView.refresh(view)
	table.insert(view.queue, done.text)
	if Goals.done_count(view.state) == #Goals.LIST then
		table.insert(view.queue, "Every goal done. Good dog.")
	end
	if not view.busy then
		next_toast(view)
	end
end

return GoalsView
