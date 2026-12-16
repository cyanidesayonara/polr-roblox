--!strict
-- Tag on screen: a banner saying who is it, the time left and your points,
-- and the scoreboard between rounds. Names are players' display names and
-- bots' dog names.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BotRoster = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("bot_roster"))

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
	legend: TextLabel,
	legend_hidden: boolean,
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
	-- Round names differ in length: shrink to fit, never clip
	-- ("Fetch frenzy: dig and bring!" clipped at a fixed 28).
	l.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = text_size
	fit.MinTextSize = 12
	fit.Parent = l
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = l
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
	-- Wraps rather than runs past the board: "Bots next round: Easy, a step
	-- down" is wider than its 328 px (BACKLOG item 34).
	board_text.TextWrapped = true
	board_text.Parent = board
	board.Parent = gui

	local legend = Instance.new("TextLabel")
	legend.Size = UDim2.fromOffset(470, 30)
	legend.AnchorPoint = Vector2.new(0, 1)
	legend.Position = UDim2.new(0, 14, 1, -14)
	legend.BackgroundColor3 = NAVY
	legend.BackgroundTransparency = 0.2
	legend.TextColor3 = INK
	legend.Font = Enum.Font.GothamMedium
	legend.TextSize = 13
	legend.Text = "WASD: Move   Space/Shift: Plant   E: Bark   H: Hide"
	legend.Visible = not UserInputService.TouchEnabled
	local legend_corner = Instance.new("UICorner")
	legend_corner.CornerRadius = UDim.new(0, 8)
	legend_corner.Parent = legend
	legend.Parent = gui

	gui.Parent = player_gui
	local view: TagView = {
		own = own,
		banner = banner,
		clock = clock,
		points = points,
		board = board,
		board_text = board_text,
		legend = legend,
		legend_hidden = UserInputService.TouchEnabled,
	}
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.H then
			view.legend_hidden = not view.legend_hidden
			view.legend.Visible = not view.legend_hidden
		end
	end)
	return view
end

function TagView.name(id: number): string
	if BotRoster.is_bot(id) then
		return BotRoster.name(id)
	end
	local p = Players:GetPlayerByUserId(id)
	return if p then p.DisplayName else "A dog"
end

-- The scoreboard's line on the bots' level for the next round, which the
-- server keeps in Net's BotLevel and BotLevelMove attributes (BACKLOG item
-- 34); nil when no bot played this round.
local function bots_line(players: { any }): string?
	local level = ReplicatedStorage:WaitForChild("Net"):GetAttribute("BotLevel")
	local any_bot = false
	for _, p in players do
		any_bot = any_bot or BotRoster.is_bot(p.id)
	end
	if typeof(level) ~= "string" or not any_bot then
		return nil
	end
	local move = ReplicatedStorage.Net:GetAttribute("BotLevelMove")
	local named = string.upper(string.sub(level, 1, 1)) .. string.sub(level, 2)
	return if move == "up" or move == "down"
		then `Bots next round: {named}, a step {move}`
		else `Bots next round: {named}`
end

-- The round after this scoreboard, as the server keeps it in Net's
-- NextRound attribute; fallback when it has not said.
local function next_name(fallback: string): string
	local next_round = ReplicatedStorage:WaitForChild("Net"):GetAttribute("NextRound")
	return if next_round == "Fetch"
		then "Fetch frenzy"
		elseif next_round == "Tag" or next_round == "Tangle" then next_round
		elseif next_round == "Football" then "Square football"
		else fallback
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
	view.legend.Text = "WASD: Move   Space/Shift: Plant   E: Bark (stop human when it)   H: Hide"
	view.legend.Visible = not view.legend_hidden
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
		local heading = if #order >= 2 and order[1].points > order[2].points
			then `{TagView.name(order[1].id)} wins!`
			else "Good dogs, all of you."
		local lines = { heading, "" }
		for k, p in order do
			table.insert(lines, `{k}. {TagView.name(p.id)}   {p.points}`)
		end
		table.insert(lines, "")
		table.insert(lines, `Next: {next_name("Fetch frenzy")} in {math.ceil(shown.left)}`)
		local bots = bots_line(order)
		if bots then
			table.insert(lines, bots)
		end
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
	view.legend.Text = "WASD: Move   Space/Shift: Plant / Dig   E: Bark (sniff)   H: Hide"
	view.legend.Visible = not view.legend_hidden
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
		local heading = if #order >= 2 and order[1].points > order[2].points
			then `{TagView.name(order[1].id)} wins!`
			else "Good dog! Pocket count:"
		local lines = { heading, "" }
		for k, p in order do
			table.insert(lines, `{k}. {TagView.name(p.id)}   {p.points}`)
		end
		table.insert(lines, "")
		local fallback = if #order >= 2 then "Tag" else "Fetch frenzy"
		table.insert(lines, `Next: {next_name(fallback)} in {math.ceil(shown.left)}`)
		local bots = bots_line(order)
		if bots then
			table.insert(lines, bots)
		end
		view.board_text.Text = table.concat(lines, "\n")
	end
end

-- shown: FootballHost.read's table; names and colors: the teams'.
function TagView.update_football(view: TagView, shown: any, names: { string }, colors: { Color3 })
	local mine, team = 0, 0
	for _, p in shown.players do
		if p.id == view.own then
			mine, team = p.points, p.team
		end
	end
	view.points.Text = `{mine} points`
	view.board.Visible = shown.phase == "scores"
	-- The banner keeps to the score, on your team's color; which goal to
	-- score in goes on the controls line, so neither wraps.
	local aim = if team > 0 then `Score in the {string.lower(names[3 - team])} goal   ` else ""
	view.legend.Text = `{aim}WASD: Move   Space/Shift: Plant   E: Kick   H: Hide`
	view.legend.Visible = not view.legend_hidden
	local score = `{names[1]} {shown.goals[1]} - {shown.goals[2]} {names[2]}`
	if shown.phase == "waiting" then
		view.banner.Text = "Square football: waiting for another dog"
		view.banner.BackgroundColor3 = NAVY
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		view.banner.Text = if shown.cheer then `Goal!   {score}` else score
		view.banner.BackgroundColor3 = if team > 0 then colors[team] else NAVY
		view.clock.Text = mmss(shown.left)
	else
		view.banner.Text = score
		view.banner.BackgroundColor3 = SAFFRON
		view.clock.Text = "0:00"
		local g1, g2 = shown.goals[1], shown.goals[2]
		local heading = if g1 == g2
			then "A draw. Good dogs, all of you."
			else `{names[if g1 > g2 then 1 else 2]} wins!`
		local order = table.clone(shown.players)
		table.sort(order, function(a, b)
			return a.points > b.points
		end)
		local lines = { heading, "" }
		for k, p in order do
			table.insert(lines, `{k}. {TagView.name(p.id)} ({names[p.team] or "?"})   {p.points}`)
		end
		table.insert(lines, "")
		table.insert(lines, `Next: {next_name("Fetch frenzy")} in {math.ceil(shown.left)}`)
		local bots = bots_line(order)
		if bots then
			table.insert(lines, bots)
		end
		view.board_text.Text = table.concat(lines, "\n")
	end
end

-- shown: TangleHost.read's table.
function TagView.update_tangle(view: TagView, shown: any)
	local mine, crossed = 0, 0
	for _, p in shown.players do
		if p.id == view.own then
			mine, crossed = p.points, p.crossings
		end
	end
	view.points.Text = `{mine} points`
	view.board.Visible = shown.phase == "scores"
	view.legend.Text = "WASD: Move   Space/Shift: Plant (hold the knot)   E: Bark (Knot!)   H: Hide"
	view.legend.Visible = not view.legend_hidden
	if shown.phase == "waiting" then
		view.banner.Text = "Tangle: waiting for another dog"
		view.banner.BackgroundColor3 = NAVY
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		view.banner.Text = if crossed == 0
			then "Tangle: cross their leashes!"
			elseif crossed == 1 then "Crossed 1 leash: +1 a second"
			else `Crossed {crossed} leashes: +{crossed} a second`
		view.banner.BackgroundColor3 = if crossed > 0 then MAGENTA else NAVY
		view.clock.Text = mmss(shown.left)
	else
		view.banner.Text = "Knot!"
		view.banner.BackgroundColor3 = SAFFRON
		view.clock.Text = "0:00"
		local order = table.clone(shown.players)
		table.sort(order, function(a, b)
			return a.points > b.points
		end)
		local heading = if #order >= 2 and order[1].points > order[2].points
			then `{TagView.name(order[1].id)} wins!`
			else "What a knot."
		local knots = if shown.knots == 1
			then "1 crossing left on the plaça"
			else `{shown.knots} crossings left on the plaça`
		local lines = { heading, knots, "" }
		for k, p in order do
			table.insert(lines, `{k}. {TagView.name(p.id)}   {p.points}`)
		end
		table.insert(lines, "")
		table.insert(lines, `Next: {next_name("Fetch frenzy")} in {math.ceil(shown.left)}`)
		local bots = bots_line(order)
		if bots then
			table.insert(lines, bots)
		end
		view.board_text.Text = table.concat(lines, "\n")
	end
end

return TagView
