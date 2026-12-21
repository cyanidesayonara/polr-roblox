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
local RoundCard = require("./round_card")
local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local Menu = {}

local W, H = 480, 480

export type Hooks = {
	replay_intro: () -> (),
	set_zoom: (number) -> (),
	show_legend: (boolean) -> (),
	legend_shown: () -> boolean, -- H can change it outside the menu
	-- The rounds this server plays, by name ("Fetch", "Tag", ...), or nil
	-- before the server has said: How to play lists only these.
	rounds_on: () -> { string }?,
	goals: Goals.State,
}

export type Menu = {
	gui: ScreenGui,
	dim: Frame,
	panel: Frame,
	body: Frame,
	scale: UIScale,
	hooks: Hooks,
	open: boolean,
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

local function list_layout(parent: Instance, gap: number)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, gap)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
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

local function back(m: Menu, order: number)
	local b = UiKit.button(
		m.body,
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
	list_layout(m.body, 10)
	local logo = UiKit.logo(m.body, 230)
	logo.LayoutOrder = 0
	local items = {
		{
			"Play",
			"primary",
			function()
				Menu.set_open(m, false)
			end,
		},
		{
			"How to play",
			"plain",
			function()
				show(m, "how")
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
			"Settings",
			"plain",
			function()
				show(m, "settings")
			end,
		},
		{
			"About",
			"plain",
			function()
				show(m, "about")
			end,
		},
	}
	for i, it in items do
		local b = UiKit.button(
			m.body,
			it[1],
			UDim2.new(0.62, 0, 0, UiKit.TOUCH),
			UDim2.new(),
			it[2],
			it[3]
		)
		b.LayoutOrder = i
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
		UDim2.new(1, 0, 0, 34),
		UDim2.new(),
		16,
		UiKit.BOLD
	)
	intro.LayoutOrder = 0
	local on = m.hooks.rounds_on()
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
		row.Parent = m.body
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
			UDim2.new(1, -20, 0, 16),
			UDim2.fromOffset(10, 20),
			13,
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
		UDim2.new(1, 0, 0, 44),
		UDim2.new(),
		15,
		UiKit.BODY,
		UiKit.TURQUOISE
	)
	controls.LayoutOrder = 10
	back(m, 11)
end

local function goals_page(m: Menu)
	list_layout(m.body, 6)
	local done_count = Goals.done_count(m.hooks.goals)
	local head = UiKit.text(
		m.body,
		`Goals: {done_count} of {#Goals.LIST}`,
		UDim2.new(1, 0, 0, 28),
		UDim2.new(),
		20,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	head.LayoutOrder = 0
	-- What finished goals earn: the next collar, or that every one is won.
	local reward = Goals.next_reward(done_count)
	local collars = UiKit.text(
		m.body,
		if reward
			then `{reward.need - done_count} more for the {reward.coat} collar. Goals stay done next visit.`
			else "Every collar earned. Press C to change yours.",
		UDim2.new(1, 0, 0, 20),
		UDim2.new(),
		15,
		UiKit.BOLD,
		UiKit.TURQUOISE
	)
	collars.LayoutOrder = 1
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, math.ceil(#Goals.LIST / 2) * 40)
	grid.LayoutOrder = 2
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -5, 0, 35)
	layout.CellPadding = UDim2.fromOffset(8, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	grid.Parent = m.body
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
		cell.Parent = grid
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
			14,
			UiKit.BOLD,
			if done then UiKit.NAVY else UiKit.CREAM
		)
		label.TextXAlignment = Enum.TextXAlignment.Left
		if off then
			cell.BackgroundTransparency = 0.6
			label.TextTransparency = 0.45
		end
	end
	back(m, 3)
end

local function cycle_button(
	m: Menu,
	order: number,
	label: string,
	options: { { any } },
	index: number,
	apply: (number) -> ()
)
	local b: TextButton
	b = UiKit.button(
		m.body,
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
	list_layout(m.body, 10)
	local s = m.settings
	cycle_button(m, 1, "Sound", SOUND, s.sound, function(i)
		s.sound = i
		Sounds.set_gain(SOUND[i][2])
		Sounds.play("pickup")
	end)
	cycle_button(m, 2, "Camera", CAMERA, s.camera, function(i)
		s.camera = i
		m.hooks.set_zoom(CAMERA[i][2])
	end)
	if not UserInputService.TouchEnabled then
		cycle_button(
			m,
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
		m.body,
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
	back(m, 5)
end

local function about_page(m: Menu)
	list_layout(m.body, 10)
	local logo = UiKit.logo(m.body, 220)
	logo.LayoutOrder = 0
	local lines = {
		"A party in one plaça (square) of Barcelona, on a leash.",
		"Millie plays herself. Your human plays your human.",
		"Sounds from Roblox's licensed library. Every shop is made up.",
	}
	for i, line in lines do
		local l = UiKit.text(m.body, line, UDim2.new(1, 0, 0, 40), UDim2.new(), 16, UiKit.BODY)
		l.LayoutOrder = i
	end
	back(m, 10)
end

show = function(m: Menu, page: string)
	clear(m)
	m.page = page
	local pages = {
		main = main_page,
		how = how_page,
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
	dim.Size = UDim2.fromScale(1, 1)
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
		show(m, "main")
		local view = UiKit.view_size(m.gui)
		local fit = math.clamp(math.min(view.X * 0.94 / W, view.Y * 0.9 / H), 0.5, 1.1)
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
