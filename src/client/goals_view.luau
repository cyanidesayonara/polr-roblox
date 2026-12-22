--!strict
-- Goals on screen: a small chip under the top bar with how many are done
-- (it opens the menu's Goals page), and a toast that slides in under it when one is
-- met, or a collar is earned. The rules are src/sim/goals.luau; finished
-- goals are saved by the server (src/server/goal_store.luau), which this
-- view tells through on_done.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("goals"))
local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local GoalsView = {}

local TOAST_SECONDS = 2.6
-- On a phone the collar's button is its color alone.
local WEAR = if game:GetService("UserInputService").TouchEnabled
	then "Tap the collar dot"
	else "Press C to wear it"
-- Under the chip, on the left: on a computer Roblox's leaderboard has the
-- right. Away, it waits past the edge, and hidden: a notched phone's safe
-- margin would show its end.
local TOAST_IN = UDim2.fromOffset(14, 118)
local TOAST_OUT = UDim2.fromOffset(-420, 118)

export type GoalsView = {
	gui: ScreenGui,
	state: Goals.State,
	chip: TextButton,
	toast: Frame,
	toast_text: TextLabel,
	toast_head: TextLabel,
	queue: { { head: string, text: string } },
	on_done: (id: string) -> (),
	busy: boolean,
}

function GoalsView.new(
	player_gui: Instance,
	state: Goals.State,
	on_chip: () -> (),
	on_done: ((id: string) -> ())?
): GoalsView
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
	local toast = UiKit.panel(gui, "Toast", UDim2.fromOffset(330, 64), TOAST_OUT, Vector2.new(0, 0))
	toast.Visible = false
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
	local view: GoalsView = {
		gui = gui,
		state = state,
		chip = chip,
		toast = toast,
		toast_text = text,
		toast_head = small,
		queue = {},
		busy = false,
		on_done = on_done or function(_id: string) end,
	}
	GoalsView.refresh(view)
	return view
end

function GoalsView.refresh(view: GoalsView)
	view.chip.Text = `Goals {Goals.done_count(view.state)}/{#Goals.LIST}`
end

-- A phone keeps the goals in the menu; the toasts still come.
function GoalsView.fit(view: GoalsView)
	view.chip.Visible = not UiKit.is_short(view.gui)
end

local function next_toast(view: GoalsView)
	local item = table.remove(view.queue, 1)
	if item == nil then
		view.busy = false
		view.toast.Visible = false
		return
	end
	view.busy = true
	view.toast.Visible = true
	view.toast_head.Text = item.head
	view.toast_text.Text = item.text
	Sounds.play("big_pickup")
	UiKit.tween(view.toast, 0.4, { Position = TOAST_IN }, Enum.EasingStyle.Back)
	task.delay(TOAST_SECONDS, function()
		UiKit.tween(view.toast, 0.3, { Position = TOAST_OUT }, Enum.EasingStyle.Quad)
		task.delay(0.35, function()
			next_toast(view)
		end)
	end)
end

-- Marks goals saved on an earlier visit done, quietly.
function GoalsView.restore(view: GoalsView, ids: { string })
	if Goals.restore(view.state, ids) > 0 then
		GoalsView.refresh(view)
	end
end

-- Counts toward goal id; toasts it when that finished it.
function GoalsView.note(view: GoalsView, id: string, amount: number?)
	local before = Goals.done_count(view.state)
	local done = Goals.note(view.state, id, amount)
	if done == nil then
		return
	end
	view.on_done(done.id)
	GoalsView.refresh(view)
	table.insert(view.queue, { head = "GOAL DONE", text = done.text })
	local now = Goals.done_count(view.state)
	for _, r in Goals.REWARDS do
		if before < r.need and now >= r.need then
			table.insert(
				view.queue,
				if r.kind == "dog"
					then { head = "NEW DOG", text = `{r.name}! Menu, then Dog` }
					else { head = "NEW COLLAR", text = `{r.name}. {WEAR}` }
			)
		end
	end
	if now == #Goals.LIST then
		table.insert(view.queue, { head = "GOAL DONE", text = "Every goal done. Good dog." })
	end
	if not view.busy then
		next_toast(view)
	end
end

return GoalsView
