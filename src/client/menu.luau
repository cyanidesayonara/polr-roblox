--!strict
-- The menu: a button in the top bar (left of the Collar button's corner,
-- inside Roblox's own bar, as coats.luau learned in PR 29), M on a
-- keyboard or Select on a gamepad (Escape and Start are Roblox's own menu).
-- Pages: How to play, Goals, Settings and About. Play goes on while it is open; the
-- party never pauses for one player.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Goals = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("goals"))
local DogsPage = require("./dogs_page")
local RoundCard = require("./round_card")
local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local Menu = {}

local W, H = 480, 480
-- On a phone held sideways every page lays out wide, at full size: squeezed
-- into the tall panel its buttons were half a thumb and its words 7 px.
local WIDE_W, WIDE_H = 644, 272
local DIM_PAST = 400 -- px the dim runs past the safe area, under the top bar and a notch

export type Hooks = {
	replay_intro: () -> (),
	set_zoom: (number) -> (),
	show_legend: (boolean) -> (),
	legend_shown: () -> boolean, -- H can change it outside the menu
	-- The rounds this server plays, by name ("Fetch", "Tag", ...), or nil
	-- before the server has said: How to play lists only these.
	rounds_on: () -> { string }?,
	goals: Goals.State,
	dog: () -> string, -- the dog this player walks as (Goals.DOGS)
	pick_dog: (string) -> (),
	every_dog: () -> boolean, -- all are open, for testing
}

export type Menu = {
	gui: ScreenGui,
	dim: Frame,
	panel: Frame,
	body: Frame,
	scale: UIScale,
	hooks: Hooks,
	open: boolean,
	wide: boolean,
	page: string,
	settings: { sound: number, camera: number },
}

local SOUND = { { "On", 1 }, { "Quiet", 0.4 }, { "Off", 0 } }
local CAMERA = { { "Normal", 1 }, { "Close", 0.8 }, { "Far", 1.35 } }

local function clear(m: Menu)
	for _, c in m.body:GetChildren() do
		c:Destroy()
	end
end

local function list_layout(parent: Instance, gap: number, middle: boolean?)
	local l = Instance.new("UIListLayout")
	if middle then
		l.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	l.Padding = UDim.new(0, gap)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
end

local function grid(
	parent: Instance,
	order: number,
	across: number,
	cell_h: number,
	rows: number
): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, rows * cell_h + (rows - 1) * 5)
	f.LayoutOrder = order
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(1 / across, -5, 0, cell_h)
	layout.CellPadding = UDim2.fromOffset(5, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = f
	f.Parent = parent
	return f
end

-- The wide panel's two halves: the wordmark on the left, a list on the right.
local function halves(m: Menu, gap: number): Frame
	local left = Instance.new("Frame")
	left.BackgroundTransparency = 1
	left.Size = UDim2.fromScale(0.46, 1)
	left.Parent = m.body
	list_layout(left, 0, true)
	UiKit.logo(left, 250)
	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromScale(0.48, 0)
	right.Size = UDim2.fromScale(0.52, 1)
	right.Parent = m.body
	list_layout(right, gap, true)
	return right
end

-- A gamepad moves through the menu by GUI selection: start it on the
-- page's first button.
local function select_first(m: Menu)
	if not UserInputService.GamepadEnabled then
		return
	end
	local best: GuiObject? = nil
	local best_y = math.huge
	for _, d in m.body:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible and d.AbsolutePosition.Y < best_y then
			best, best_y = d, d.AbsolutePosition.Y
		end
	end
	GuiService.SelectedObject = best
end

local show: (Menu, string) -> ()

local function back(m: Menu, order: number, parent: Instance?)
	local b = UiKit.button(
		parent or m.body,
		"Back",
		UDim2.new(0.5, 0, 0, UiKit.TOUCH),
		UDim2.new(),
		"plain",
		function()
			show(m, "main")
		end
	)
	b.LayoutOrder = order
end

local function main_page(m: Menu)
	local column: Frame = m.body
	if m.wide then
		column = halves(m, 5)
	else
		list_layout(m.body, 10)
		UiKit.logo(m.body, 230).LayoutOrder = 0
	end
	local items = {
		{
			"Play",
			"primary",
			function()
				Menu.set_open(m, false)
			end,
		},
		{
			`Dog: {m.hooks.dog()}`,
			"plain",
			function()
				show(m, "dogs")
			end,
		},
		{
			`Goals  {Goals.done_count(m.hooks.goals)}/{#Goals.LIST}`,
			"plain",
			function()
				show(m, "goals")
			end,
		},
		{
			"How to play",
			"plain",
			function()
				show(m, "how")
			end,
		},
	}
	local width = if m.wide then 0.9 else 0.62
	for i, it in items do
		local b = UiKit.button(
			column,
			it[1],
			UDim2.new(width, 0, 0, UiKit.TOUCH),
			UDim2.new(),
			it[2],
			it[3]
		)
		b.LayoutOrder = i
	end
	-- The two least pressed share a line.
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(width, 0, 0, UiKit.TOUCH)
	row.LayoutOrder = #items + 1
	row.Parent = column
	for i, it in { { "Settings", "settings" }, { "About", "about" } } do
		UiKit.button(
			row,
			it[1],
			UDim2.new(0.5, -4, 1, 0),
			UDim2.new(0.5 * (i - 1), 4 * (i - 1), 0, 0),
			"plain",
			function()
				show(m, it[2])
			end
		)
	end
end

-- A round's letter (the Round message's) and its name (Net's Round
-- attribute and PartyHost.ORDER).
local ROUND_NAMES = {
	F = "Fetch",
	T = "Tag",
	K = "Tangle",
	B = "Football",
	L = "Loop",
	P = "Wall",
	N = "Tio",
}

local function how_page(m: Menu)
	list_layout(m.body, 4)
	local intro = UiKit.text(
		m.body,
		"Your human walks a loop and never looks up. You do the rest.",
		UDim2.new(1, 0, 0, if m.wide then 20 else 34),
		UDim2.new(),
		16,
		UiKit.BOLD
	)
	intro.LayoutOrder = 0
	local on = m.hooks.rounds_on()
	local list: Instance = m.body
	if m.wide then
		-- Seven rounds and Back, two across.
		list = grid(m.body, 1, 2, 44, 4)
	end
	for i, kind in { "F", "T", "K", "B", "L", "P", "N" } do
		local info = RoundCard.info(kind)
		if info == nil or (on and not table.find(on, ROUND_NAMES[kind])) then
			continue
		end
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 38)
		row.BackgroundColor3 = UiKit.RAISED
		row.BorderSizePixel = 0
		UiKit.corner(row, 12)
		row.Parent = list
		local name = UiKit.text(
			row,
			info.name,
			UDim2.new(1, -20, 0, 18),
			UDim2.fromOffset(10, 1),
			17,
			UiKit.HEAD,
			info.color
		)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local goal = UiKit.text(
			row,
			info.goal,
			UDim2.new(1, -20, 0, if m.wide then 23 else 16),
			UDim2.fromOffset(10, if m.wide then 19 else 20),
			if m.wide then 11 else 13,
			UiKit.BODY
		)
		goal.TextXAlignment = Enum.TextXAlignment.Left
	end
	local keys = if UserInputService.TouchEnabled
		then "Left thumb: move. Plant: hold to dig or brace. Bark: the round's trick."
		elseif
			UserInputService.GamepadEnabled
		then "Stick: move. R2 or B: plant. A or X: bark. Wrap poles, then run to whirl."
		else "WASD: move. Space: plant. E: bark. Wrap poles, then run to whirl."
	local controls = UiKit.text(
		m.body,
		keys,
		UDim2.new(1, 0, 0, if m.wide then 20 else 44),
		UDim2.new(),
		15,
		UiKit.BODY,
		UiKit.TURQUOISE
	)
	controls.LayoutOrder = 10
	back(m, 11, list)
end

local function goals_page(m: Menu)
	list_layout(m.body, if m.wide then 3 else 6)
	local done_count = Goals.done_count(m.hooks.goals)
	local head = UiKit.text(
		m.body,
		`Goals: {done_count} of {#Goals.LIST}`,
		UDim2.new(1, 0, 0, if m.wide then 20 else 28),
		UDim2.new(),
		20,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	head.LayoutOrder = 0
	-- What finished goals earn: the next dog or collar, or that all are won.
	local reward = Goals.next_reward(done_count)
	local collars = UiKit.text(
		m.body,
		if reward
			then `{reward.need - done_count} more for {if reward.kind == "dog"
				then reward.name .. " the dog"
				else `the {reward.name} collar`}. Goals stay done next visit.`
			else "Every dog and every collar earned.",
		UDim2.new(1, 0, 0, if m.wide then 16 else 20),
		UDim2.new(),
		15,
		UiKit.BOLD,
		UiKit.TURQUOISE
	)
	collars.LayoutOrder = 1
	-- Wide, Back takes the cell after the last goal.
	local cells = if m.wide
		then grid(m.body, 2, 5, 48, math.ceil((#Goals.LIST + 1) / 5))
		else grid(m.body, 2, 2, 35, math.ceil(#Goals.LIST / 2))
	local on = m.hooks.rounds_on()
	for i, g in Goals.LIST do
		local done = m.hooks.goals.done[g.id] == true
		-- A goal whose round this server leaves out shows dimmed.
		local off = not done and not Goals.reachable(g.id, on)
		local cell = Instance.new("Frame")
		cell.LayoutOrder = i
		cell.BackgroundColor3 = if done then UiKit.LEAF else UiKit.RAISED
		cell.BorderSizePixel = 0
		UiKit.corner(cell, 10)
		cell.Parent = cells
		local text = if off
			then `{g.text} (round off)`
			elseif
				g.need > 1 and not done
			then `{g.text} ({Goals.progress(m.hooks.goals, g.id)}/{g.need})`
			else g.text
		local label = UiKit.text(
			cell,
			text,
			UDim2.new(1, -14, 1, -6),
			UDim2.fromOffset(7, 3),
			if m.wide then 12 else 14,
			UiKit.BOLD,
			if done then UiKit.NAVY else UiKit.CREAM
		)
		label.TextXAlignment = Enum.TextXAlignment.Left
		if off then
			cell.BackgroundTransparency = 0.6
			label.TextTransparency = 0.45
		end
	end
	if m.wide then
		back(m, #Goals.LIST + 1, cells)
	else
		back(m, 3)
	end
end

local function dogs_page(m: Menu)
	list_layout(m.body, if m.wide then 4 else 8)
	local head = UiKit.text(
		m.body,
		"Finish goals to earn dogs. They look different and play the same.",
		UDim2.new(1, 0, 0, if m.wide then 18 else 24),
		UDim2.new(),
		15,
		UiKit.BOLD,
		UiKit.TURQUOISE
	)
	head.LayoutOrder = 0
	-- Wide, Back takes the cell after the last dog.
	local cells = if m.wide then grid(m.body, 1, 5, 110, 2) else grid(m.body, 1, 3, 114, 3)
	DogsPage.fill(
		cells,
		Goals.done_count(m.hooks.goals),
		m.hooks.every_dog(),
		m.hooks.dog(),
		function(name: string)
			m.hooks.pick_dog(name)
			Sounds.play("pickup")
			Menu.set_open(m, false)
		end
	)
	back(m, #Goals.DOGS + 1, if m.wide then cells else m.body)
end

local function cycle_button(
	parent: Instance,
	order: number,
	label: string,
	options: { { any } },
	index: number,
	apply: (number) -> ()
)
	local b: TextButton
	b = UiKit.button(
		parent,
		`{label}: {options[index][1]}`,
		UDim2.new(0.7, 0, 0, UiKit.TOUCH),
		UDim2.new(),
		"plain",
		function()
			index = index % #options + 1
			b.Text = `{label}: {options[index][1]}`
			apply(index)
		end
	)
	b.LayoutOrder = order
end

local function settings_page(m: Menu)
	list_layout(m.body, 10, m.wide)
	local list: Instance = m.body
	if m.wide then
		list = grid(m.body, 1, 2, 48, 3)
	end
	local s = m.settings
	cycle_button(list, 1, "Sound", SOUND, s.sound, function(i)
		s.sound = i
		Sounds.set_gain(SOUND[i][2])
		Sounds.play("pickup")
	end)
	cycle_button(list, 2, "Camera", CAMERA, s.camera, function(i)
		s.camera = i
		m.hooks.set_zoom(CAMERA[i][2])
	end)
	if not UserInputService.TouchEnabled then
		cycle_button(
			list,
			3,
			"Controls hint",
			{ { "Shown" }, { "Hidden" } },
			if m.hooks.legend_shown() then 1 else 2,
			function(i)
				m.hooks.show_legend(i == 1)
			end
		)
	end
	local replay = UiKit.button(
		list,
		"Watch the title again",
		UDim2.new(0.7, 0, 0, UiKit.TOUCH),
		UDim2.new(),
		"plain",
		function()
			Menu.set_open(m, false)
			m.hooks.replay_intro()
		end
	)
	replay.LayoutOrder = 4
	back(m, 5, list)
end

local function about_page(m: Menu)
	local column: Frame = m.body
	if m.wide then
		column = halves(m, 8)
	else
		list_layout(m.body, 10)
		UiKit.logo(m.body, 220).LayoutOrder = 0
	end
	local lines = {
		"A party in one plaça (square) of Barcelona, on a leash.",
		"Millie plays herself. Your human plays your human.",
		"Sounds from Roblox's licensed library. Every shop is made up.",
	}
	for i, line in lines do
		local l = UiKit.text(column, line, UDim2.new(1, 0, 0, 40), UDim2.new(), 16, UiKit.BODY)
		l.LayoutOrder = i
	end
	back(m, 10, column)
end

show = function(m: Menu, page: string)
	clear(m)
	m.page = page
	local pages = {
		main = main_page,
		how = how_page,
		dogs = dogs_page,
		goals = goals_page,
		settings = settings_page,
		about = about_page,
	}
	pages[page](m)
	-- After the list layout has placed the new page's buttons.
	task.defer(function()
		if m.open and m.page == page then
			select_first(m)
		end
	end)
end

function Menu.new(player_gui: Instance, hooks: Hooks): Menu
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "Menu"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.new(1, 2 * DIM_PAST, 1, 2 * DIM_PAST)
	dim.Position = UDim2.fromOffset(-DIM_PAST, -DIM_PAST)
	dim.BackgroundColor3 = UiKit.DEEP
	dim.BackgroundTransparency = 1
	dim.Visible = false
	-- Active, so a touch on the dim or the panel stops here and never
	-- reaches the move stick under it.
	dim.Active = true
	dim.Parent = gui
	local panel = UiKit.panel(gui, "Panel", UDim2.fromOffset(W, H), UDim2.fromScale(0.5, 0.5))
	panel.Visible = false
	panel.Active = true
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -40, 1, -36)
	body.Position = UDim2.fromOffset(20, 18)
	body.Parent = panel
	gui.Parent = player_gui

	-- The opener, in the top bar.
	local bar = Instance.new("ScreenGui")
	bar.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bar.Name = "MenuButton"
	bar.DisplayOrder = gui.DisplayOrder + 1 -- over the dim, so it closes the menu too
	bar.ResetOnSpawn = false
	bar.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	local m: Menu = {
		gui = gui,
		dim = dim,
		panel = panel,
		body = body,
		scale = scale,
		hooks = hooks,
		open = false,
		wide = false,
		page = "main",
		settings = { sound = 1, camera = 1 },
	}
	local opener = UiKit.button(
		bar,
		"Menu",
		UDim2.fromOffset(96, UiKit.TOUCH),
		UDim2.new(0, 8, 0.5, 0),
		"plain",
		function()
			Menu.set_open(m, not m.open)
		end
	)
	opener.AnchorPoint = Vector2.new(0, 0.5)
	opener.BackgroundColor3 = UiKit.NAVY
	opener.BackgroundTransparency = 0.18
	opener.TextSize = 16
	bar.Parent = player_gui
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect then
			Menu.set_open(m, not m.open)
		end
	end)
	return m
end

function Menu.set_open(m: Menu, open: boolean)
	if open == m.open then
		return
	end
	m.open = open
	if open then
		local view = UiKit.view_size(m.gui)
		m.wide = UiKit.is_short(m.gui)
		local w = if m.wide then WIDE_W else W
		local h = if m.wide then WIDE_H else H
		local share = if m.wide then 0.98 else 0.9
		m.panel.Size = UDim2.fromOffset(w, h)
		m.body.Size = if m.wide then UDim2.new(1, -28, 1, -20) else UDim2.new(1, -40, 1, -36)
		m.body.Position = if m.wide then UDim2.fromOffset(14, 8) else UDim2.fromOffset(20, 18)
		show(m, "main")
		local fit = math.clamp(math.min(view.X * 0.97 / w, view.Y * share / h), 0.5, 1.1)
		m.panel.Visible = true
		m.dim.Visible = true
		m.scale.Scale = fit * 0.85
		UiKit.tween(m.scale, 0.3, { Scale = fit }, Enum.EasingStyle.Back)
		UiKit.tween(m.dim, 0.25, { BackgroundTransparency = 0.45 })
	else
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(m.gui) then
			GuiService.SelectedObject = nil
		end
		m.panel.Visible = false
		UiKit.tween(m.dim, 0.2, { BackgroundTransparency = 1 })
		task.delay(0.2, function()
			if not m.open then
				m.dim.Visible = false
			end
		end)
	end
end

-- Opens straight onto the goals (the goals chip).
function Menu.open_goals(m: Menu)
	Menu.set_open(m, true)
	show(m, "goals")
end

return Menu
