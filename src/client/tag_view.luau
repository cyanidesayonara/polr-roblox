--!strict
-- Tag on screen: a banner saying who is it, the time left and your points,
-- and the scoreboard between rounds. Names are players' display names.
local Players = game:GetService("Players")

local TagView = {}

local NAVY = Color3.fromHex("#14203d")
local INK = Color3.fromHex("#f4f1ea")
local MAGENTA = Color3.fromHex("#e5487a")
local SAFFRON = Color3.fromHex("#ffb020")
local TURQUOISE = Color3.fromHex("#1fc9b7")
local CREAM = Color3.fromHex("#fff1d6")

export type TagView = {
	own: number,
	banner: TextLabel,
	clock: TextLabel,
	points: TextLabel,
	board: Frame,
	board_text: TextLabel,
}

local function label(parent: Instance, size: UDim2, pos: UDim2, text_size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = pos
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.BackgroundColor3 = NAVY
	l.BackgroundTransparency = 0.15
	l.TextColor3 = INK
	l.Font = Enum.Font.GothamBold
	l.TextSize = text_size
	l.Text = ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = l
	l.Parent = parent
	return l
end

function TagView.new(player_gui: Instance, own: number): TagView
	local gui = Instance.new("ScreenGui")
	gui.Name = "TagHud"
	gui.ResetOnSpawn = false
	local banner = label(gui, UDim2.fromOffset(320, 48), UDim2.new(0.5, 0, 0, 12), 28)
	local clock = label(gui, UDim2.fromOffset(90, 34), UDim2.new(0.5, -215, 0, 19), 22)
	local points = label(gui, UDim2.fromOffset(120, 34), UDim2.new(0.5, 230, 0, 19), 20)
	local board = Instance.new("Frame")
	board.Size = UDim2.fromOffset(360, 300)
	board.AnchorPoint = Vector2.new(0.5, 0.5)
	board.Position = UDim2.fromScale(0.5, 0.5)
	board.BackgroundColor3 = NAVY
	board.BackgroundTransparency = 0.05
	board.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = board
	local board_text = Instance.new("TextLabel")
	board_text.Size = UDim2.new(1, -32, 1, -32)
	board_text.Position = UDim2.fromOffset(16, 16)
	board_text.BackgroundTransparency = 1
	board_text.TextColor3 = CREAM
	board_text.Font = Enum.Font.GothamBold
	board_text.TextSize = 22
	board_text.TextYAlignment = Enum.TextYAlignment.Top
	board_text.Parent = board
	board.Parent = gui
	gui.Parent = player_gui
	return {
		own = own,
		banner = banner,
		clock = clock,
		points = points,
		board = board,
		board_text = board_text,
	}
end

function TagView.name(id: number): string
	local p = Players:GetPlayerByUserId(id)
	return if p then p.DisplayName else "A dog"
end

local function mmss(s: number): string
	local whole = math.max(0, math.ceil(s))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- shown: TagHost.read's table.
function TagView.update(view: TagView, shown: any)
	local mine = 0
	for _, p in shown.players do
		if p.id == view.own then
			mine = p.points
		end
	end
	view.points.Text = `{mine} points`
	view.board.Visible = shown.phase == "scores"
	if shown.phase == "waiting" then
		view.banner.Text = "Waiting for another dog"
		view.banner.BackgroundColor3 = NAVY
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		local it = shown.it == view.own
		view.banner.Text = if it then "You're it!" else `{TagView.name(shown.it)} is it. Run!`
		view.banner.BackgroundColor3 = if it then MAGENTA else NAVY
		view.clock.Text = mmss(shown.left)
	else
		view.banner.Text = "Round over"
		view.banner.BackgroundColor3 = SAFFRON
		view.clock.Text = "0:00"
		local order = table.clone(shown.players)
		table.sort(order, function(a, b)
			return a.points > b.points
		end)
		local lines = { "Good dogs, all of you.", "" }
		for k, p in order do
			table.insert(lines, `{k}. {TagView.name(p.id)}   {p.points}`)
		end
		table.insert(lines, "")
		table.insert(lines, `Next round in {math.ceil(shown.left)}`)
		view.board_text.Text = table.concat(lines, "\n")
	end
end

-- shown: FetchHost.read's table.
function TagView.update_fetch(view: TagView, shown: any)
	local mine = 0
	for _, p in shown.players do
		if p.id == view.own then
			mine = p.points
		end
	end
	view.points.Text = `{mine} points`
	view.board.Visible = shown.phase == "scores"
	if shown.phase == "waiting" then
		view.banner.Text = "Fetch frenzy"
		view.banner.BackgroundColor3 = NAVY
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		view.banner.Text = "Fetch frenzy: dig and bring!"
		view.banner.BackgroundColor3 = TURQUOISE
		view.clock.Text = mmss(shown.left)
	else
		view.banner.Text = "Round over"
		view.banner.BackgroundColor3 = SAFFRON
		view.clock.Text = "0:00"
		local order = table.clone(shown.players)
		table.sort(order, function(a, b)
			return a.points > b.points
		end)
		local lines = { "Good dog! Pocket count:", "" }
		for k, p in order do
			table.insert(lines, `{k}. {TagView.name(p.id)}   {p.points}`)
		end
		table.insert(lines, "")
		table.insert(lines, `Next round in {math.ceil(shown.left)}`)
		view.board_text.Text = table.concat(lines, "\n")
	end
end

return TagView
