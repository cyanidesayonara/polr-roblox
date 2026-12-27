--!strict
-- The round on screen for every round kind: a banner saying what to do, the
-- time left and your points, the controls strip, and between rounds the
-- winner's moment (the camera turns round them, main.client.luau) then the
-- scoreboard. On a phone the banner, time and points sit in the top bar
-- (phone_bar.luau), and the big banner comes up only when the news is big.
-- Names are players' display names and bots' dog names.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BotRoster = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("bot_roster"))
local LoopRound = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("loop_round"))
local RoundVote = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("round_vote"))
local PhoneBar = require("./phone_bar")
local Scoreboard = require("./scoreboard")
local Shots = require("./city/shots")
local Standings = require("./standings")
local UiKit = require("./ui_kit")

local TagView = {}

-- s the big banner stays on a phone after it changes color: a new round, a
-- turn at being it, la iaia looking.
local BIG_SECONDS = 2.2

export type TagView = {
	own: number,
	gui: ScreenGui,
	banner: TextLabel,
	clock: TextLabel,
	points: TextLabel,
	board: Scoreboard.Board,
	standings: Standings.Standings,
	legend: TextLabel,
	legend_hidden: boolean,
	phase: string,
	scores_since: number, -- os.clock() when the scoreboard phase began
	winner: number?, -- who won the round just ended, nil on a tie
	leaders: { number }, -- who had the most points in it, if any: the winner, or those who tied
	shown_points: number,
	my_vote: number, -- this player's pick on the scoreboard's vote, or 0
	away: TextLabel, -- shows while you do not walk your dog, and why
	bar: PhoneBar.PhoneBar,
	chips: boolean, -- the banner, clock and points are wanted
	news: Color3?, -- the banner color last announced on a phone, and when
	news_at: number,
}

local function chip(parent: Instance, size: UDim2, pos: UDim2, px: number): TextLabel
	local l = UiKit.text(parent, "", size, pos, px, UiKit.HEAD, UiKit.CREAM)
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.BackgroundColor3 = UiKit.NAVY
	l.BackgroundTransparency = 0.1
	UiKit.corner(l, 14)
	UiKit.stroke(l, UiKit.RAISED, 2, true)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = l
	return l
end

function TagView.new(player_gui: Instance, own: number): TagView
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "TagHud"
	gui.ResetOnSpawn = false
	-- Round names differ in length: the chips shrink text to fit, never clip.
	local banner = chip(gui, UDim2.fromOffset(340, 50), UDim2.new(0.5, 0, 0, 12), 28)
	local clock = chip(gui, UDim2.fromOffset(92, 38), UDim2.new(0.5, -230, 0, 18), 24)
	local points = chip(gui, UDim2.fromOffset(124, 38), UDim2.new(0.5, 246, 0, 18), 22)
	points.TextColor3 = UiKit.SAFFRON
	local board = Scoreboard.new(gui)
	local away = chip(gui, UDim2.fromOffset(420, 40), UDim2.new(0.5, 0, 0, 70), 20)
	away.TextColor3 = UiKit.SAFFRON
	away.Visible = false

	local legend = UiKit.text(
		gui,
		"",
		UDim2.fromOffset(500, 30),
		UDim2.new(0, 14, 1, -14),
		14,
		UiKit.BODY,
		UiKit.CREAM
	)
	legend.AnchorPoint = Vector2.new(0, 1)
	legend.BackgroundColor3 = UiKit.NAVY
	legend.BackgroundTransparency = 0.2
	legend.Visible = not UserInputService.TouchEnabled
	UiKit.corner(legend, 8)

	gui.Parent = player_gui
	local view: TagView = {
		own = own,
		gui = gui,
		banner = banner,
		clock = clock,
		points = points,
		board = board,
		standings = Standings.new(gui, own),
		legend = legend,
		legend_hidden = UserInputService.TouchEnabled,
		phase = "",
		scores_since = 0,
		winner = nil,
		leaders = {},
		shown_points = 0,
		my_vote = 0,
		away = away,
		bar = PhoneBar.new(player_gui),
		chips = true,
		news = nil,
		news_at = 0,
	}
	local net = ReplicatedStorage:WaitForChild("Net")
	local remote = net:WaitForChild("Vote") :: RemoteEvent
	local function vote(k: number)
		if view.phase == "scores" and RoundVote.read(net:GetAttribute("Vote")) then
			view.my_vote = k
			remote:FireServer(k)
		end
	end
	board.on_vote = vote
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.H then
			TagView.show_legend(view, view.legend_hidden)
		elseif key == Enum.KeyCode.One or key == Enum.KeyCode.DPadLeft then
			vote(1)
		elseif key == Enum.KeyCode.Two or key == Enum.KeyCode.DPadRight then
			vote(2)
		end
	end)
	return view
end

-- The player's Away attribute (the server's away autopilot, PartyHost) and
-- their Watching attribute (every seat in the plaça is taken).
function TagView.set_away(view: TagView, away: boolean, watching: boolean)
	view.away.Text = if watching
		then "The square is full. You play when someone leaves."
		else "A bot is walking your dog. Move to take the leash back."
	view.away.Visible = away or watching
end

-- A round is on and the line under the banner is free (first_steps.luau).
function TagView.calm(view: TagView): boolean
	return view.phase == "playing" and view.chips and not view.away.Visible
end

function TagView.show_legend(view: TagView, on: boolean)
	view.legend_hidden = not on
	view.legend.Visible = on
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

-- A round's name for players, from the server's name for it; nil for
-- none.
function TagView.round_name(next_round: unknown): string?
	return if next_round == "Fetch"
		then "Fetch frenzy"
		elseif next_round == "Tag" or next_round == "Tangle" then next_round :: string
		elseif next_round == "Football" then "Square football"
		elseif next_round == "Loop" then "The loop"
		elseif next_round == "Wall" then "Red light, green light"
		elseif next_round == "Tio" then "Christmas log"
		else nil
end

-- The round after this scoreboard, as the server keeps it in Net's
-- NextRound attribute (the vote's pick while one is open); fallback when
-- it has not said.
function TagView.next_name(fallback: string): string
	return TagView.round_name(ReplicatedStorage:WaitForChild("Net"):GetAttribute("NextRound"))
		or fallback
end

local function mmss(s: number): string
	local whole = math.max(0, math.ceil(s))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Your points, with a pop when they go up.
local function set_points(view: TagView, mine: number)
	view.points.Text = if mine == 1 then "1 pt" else `{mine} pts`
	if mine > view.shown_points then
		view.points.Rotation = -6
		UiKit.tween(view.points, 0.35, { Rotation = 0 }, Enum.EasingStyle.Back)
	end
	view.shown_points = mine
end

local function set_banner(view: TagView, text: string, color: Color3)
	if view.banner.Text ~= text then
		view.banner.Text = text
		view.banner.BackgroundColor3 = color
		view.banner.TextColor3 = if color == UiKit.SAFFRON or color == UiKit.TURQUOISE
			then UiKit.NAVY
			else UiKit.CREAM
	end
end

local function set_chips(view: TagView, on: boolean)
	view.chips = on
end

-- Every frame, after the round's update: the chips where this screen has
-- room for them.
-- covered: a round's card is up.
function TagView.fit(view: TagView, covered: boolean?)
	local on, short = view.chips, UiKit.is_short(view.gui)
	Standings.fit(view.standings, view.phase == "playing" and not covered)
	local big = on
	if short and on then
		if view.news ~= view.banner.BackgroundColor3 then
			view.news, view.news_at = view.banner.BackgroundColor3, os.clock()
		end
		big = os.clock() - view.news_at < BIG_SECONDS
	end
	view.banner.Visible = big
	view.banner.Position = UDim2.new(0.5, 0, 0, if short then 6 else 12)
	view.away.Position = UDim2.new(0.5, 0, 0, if short then 62 else 70)
	-- As wide as the banner on a phone, clear of the standings.
	view.away.Size = UDim2.fromOffset(if short then 340 else 420, 40)
	view.clock.Visible = on and not short
	view.points.Visible = on and not short
	view.bar.gui.Enabled = on and short and view.gui.Enabled
	if view.bar.gui.Enabled then
		PhoneBar.show(view.bar, view.clock, view.banner, view.points, big)
	end
end

-- Keeps px at the bottom of the screen clear of the scoreboard (the invite
-- card's strip on a phone).
function TagView.keep_clear(view: TagView, px: number)
	view.board.keep_clear = px
end

-- Who leads the round being played, if one dog does.
function TagView.leader(view: TagView): number?
	return if view.phase == "playing" then view.standings.leader else nil
end

-- What a player's row in the standings says and is ranked by. The loop is
-- ranked by where they are on the course.
local function standing(p: any): Standings.Player
	local lap = if p.walked
		then math.clamp(math.floor(p.walked / LoopRound.lap()) + 1, 1, LoopRound.LAPS)
		else 0
	return {
		id = p.id,
		name = TagView.name(p.id),
		points = if p.standing then 100 - p.standing else p.points,
		value = if lap == 0 then nil elseif p.place > 0 then "In!" else `Lap {lap}`,
		color = if p.team then TagView.TEAM_COLORS[p.team] else nil,
	}
end

-- Common to every round kind: phase changes, the clock, the winner's
-- moment and the scoreboard. board_extra: a line under the winner.
local function common(
	view: TagView,
	shown: any,
	title: string,
	fallback: string,
	tie_line: string,
	board_extra: string?
)
	local mine = 0
	for _, p in shown.players do
		if p.id == view.own then
			mine = p.points
		end
	end
	set_points(view, mine)
	local players = {}
	for _, p in shown.players do
		table.insert(players, standing(p))
	end
	Standings.update(view.standings, players)
	if shown.phase ~= view.phase then
		if shown.phase == "scores" then
			view.scores_since = os.clock()
			local order = table.clone(shown.players)
			table.sort(order, function(a, b)
				return a.points > b.points
			end)
			view.winner = if #order >= 2 and order[1].points > order[2].points
				then order[1].id
				else nil
			view.leaders = {}
			for _, p in order do
				if p.points > 0 and p.points == order[1].points then
					table.insert(view.leaders, p.id)
				end
			end
		else
			view.shown_points = mine
		end
		view.my_vote = 0
		view.phase = shown.phase
	end
	-- The countdown to the next round needs the legend's corner.
	view.legend.Visible = not view.legend_hidden and shown.phase ~= "scores"
	if shown.phase ~= "scores" then
		Scoreboard.set_visible(view.board, false)
		set_chips(view, true)
		return
	end
	view.clock.Text = "0:00"
	local order = table.clone(shown.players)
	table.sort(order, function(a, b)
		return a.points > b.points
	end)
	local heading = if view.winner then `{TagView.name(view.winner :: number)} wins!` else tie_line
	-- The winner's moment first, then the board.
	local holding = os.clock() - view.scores_since < Shots.WINNER_SECONDS and view.winner ~= nil
	set_banner(view, if view.winner == view.own then "YOU WIN!" else heading, UiKit.SAFFRON)
	local rows = {}
	for _, p in order do
		table.insert(rows, { name = TagView.name(p.id), points = p.points, own = p.id == view.own })
	end
	local footer = { `Next: {TagView.next_name(fallback)} in {math.ceil(shown.left)}` }
	local bots = bots_line(order)
	if bots then
		table.insert(footer, bots)
	end
	-- The vote for the next round, while the server holds one.
	local open = RoundVote.read(ReplicatedStorage:WaitForChild("Net"):GetAttribute("Vote"))
	local vote: Scoreboard.VoteData? = nil
	if open then
		vote = {
			names = {
				TagView.round_name(open.options[1]) or open.options[1],
				TagView.round_name(open.options[2]) or open.options[2],
			},
			counts = open.counts,
			mine = view.my_vote,
		}
	end
	Scoreboard.show(view.board, {
		title = title,
		heading = heading,
		sub = board_extra,
		rows = rows,
		footer = footer,
		vote = vote,
	})
	Scoreboard.set_visible(view.board, not holding)
	-- On a phone the board needs their room, and says all they do.
	set_chips(view, holding or not UiKit.is_short(view.gui))
end

-- The id of the dog the camera should turn round, while the winner's
-- moment lasts; and how far into it this is.
function TagView.winner_moment(view: TagView): (number?, number)
	local t = os.clock() - view.scores_since
	if view.phase == "scores" and view.winner and t < Shots.WINNER_SECONDS then
		return view.winner, t
	end
	return nil, t
end

-- shown: TagHost.read's table.
function TagView.update(view: TagView, shown: any)
	view.legend.Text = "WASD: Move   Space: Plant   E: Bark (stop human when it)   H: Hide"
	common(view, shown, "TAG", "Fetch frenzy", "Good dogs, all of you.")
	if shown.phase == "waiting" then
		set_banner(view, "Waiting for another dog", UiKit.NAVY)
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		local it = shown.it == view.own
		set_banner(
			view,
			if it then "YOU'RE IT!" else `{TagView.name(shown.it)} is it. Run!`,
			if it then UiKit.MAGENTA else UiKit.NAVY
		)
		view.clock.Text = mmss(shown.left)
	end
end

-- shown: FetchHost.read's table.
function TagView.update_fetch(view: TagView, shown: any)
	view.legend.Text = "WASD: Move   Space: Plant / Dig   E: Bark (sniff)   H: Hide"
	local fallback = if #shown.players >= 2 then "Tag" else "Fetch frenzy"
	common(view, shown, "FETCH FRENZY", fallback, "Good dog! Pocket count:")
	if shown.phase == "waiting" then
		set_banner(view, "Fetch frenzy", UiKit.NAVY)
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		local carries = false
		for _, it in shown.items do
			carries = carries or it.carrier == view.own
		end
		if carries then
			set_banner(view, "Bring it to your human!", UiKit.LEAF)
		else
			set_banner(view, "Fetch frenzy: dig and bring!", UiKit.TURQUOISE)
		end
		view.clock.Text = mmss(shown.left)
	end
end

-- shown: TangleHost.read's table.
function TagView.update_tangle(view: TagView, shown: any)
	local crossed = 0
	for _, p in shown.players do
		if p.id == view.own then
			crossed = p.crossings
		end
	end
	view.legend.Text = "WASD: Move   Space: Plant (hold the knot)   E: Bark (Knot!)   H: Hide"
	local knots = if shown.knots == 1
		then "1 crossing left on the plaça"
		else `{shown.knots} crossings left on the plaça`
	common(
		view,
		shown,
		"TANGLE",
		"Fetch frenzy",
		"What a knot.",
		if shown.phase == "scores" then knots else nil
	)
	if shown.phase == "waiting" then
		set_banner(view, "Tangle: waiting for another dog", UiKit.NAVY)
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		set_banner(
			view,
			if crossed == 0
				then "Tangle: cross their leashes!"
				elseif crossed == 1 then "Crossed 1 leash: +1 a second"
				else `Crossed {crossed} leashes: +{crossed} a second`,
			if crossed > 0 then UiKit.MAGENTA else UiKit.NAVY
		)
		view.clock.Text = mmss(shown.left)
	end
end

-- The two teams' colors, SOL then MAR (FootballRound.NAMES).
TagView.TEAM_COLORS = { UiKit.SAFFRON, UiKit.TURQUOISE }

-- shown: FootballHost.read's table.
function TagView.update_football(view: TagView, shown: any)
	local team = 0
	for _, p in shown.players do
		if p.id == view.own then
			team = p.team
		end
	end
	view.legend.Text = "WASD: Move   Space: Plant   E: Kick (by the ball)   H: Hide"
	local score = `SOL {shown.goals[1]} - {shown.goals[2]} MAR`
	local result = if shown.goals[1] == shown.goals[2]
		then `A draw, {score}`
		elseif
			(shown.goals[1] > shown.goals[2]) == (team == 1) and team ~= 0
		then `Your team won, {score}`
		else score
	common(
		view,
		shown,
		"SQUARE FOOTBALL",
		"Fetch frenzy",
		"Everyone played.",
		if shown.phase == "scores" then result else nil
	)
	if shown.phase == "waiting" then
		set_banner(view, "Square football: waiting for another dog", UiKit.NAVY)
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		local you = if team ~= 0 then `   You: {if team == 1 then "SOL" else "MAR"}` else ""
		set_banner(view, `{score}{you}`, TagView.TEAM_COLORS[team] or UiKit.NAVY)
		view.clock.Text = mmss(shown.left)
	end
end

local function ordinal(n: number): string
	local tail = if n % 100 >= 11 and n % 100 <= 13
		then "th"
		elseif n % 10 == 1 then "st"
		elseif n % 10 == 2 then "nd"
		elseif n % 10 == 3 then "rd"
		else "th"
	return `{n}{tail}`
end

-- shown: LoopHost.read's table. The banner keeps your lap and your place.
function TagView.update_loop(view: TagView, shown: any)
	local me = nil
	for _, p in shown.players do
		if p.id == view.own then
			me = p
		end
	end
	view.legend.Text = "WASD: Move   E: Come on! (he hurries)   Pull steady, not hard   H: Hide"
	local result = if me and me.place > 0
		then `You came in {ordinal(me.place)}`
		elseif me then "You did not finish"
		else nil
	common(
		view,
		shown,
		"THE LOOP",
		"Fetch frenzy",
		"A dead heat.",
		if shown.phase == "scores" then result else nil
	)
	if shown.phase == "waiting" then
		set_banner(view, "The loop: waiting for another dog", UiKit.NAVY)
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		if me and me.place > 0 then
			set_banner(view, `In! {ordinal(me.place)} place`, UiKit.SAFFRON)
		elseif me then
			local lap = math.clamp(math.floor(me.walked / LoopRound.lap()) + 1, 1, LoopRound.LAPS)
			set_banner(
				view,
				`Lap {lap}/{LoopRound.LAPS}   {ordinal(me.standing)} of {#shown.players}`,
				if me.standing == 1 then UiKit.SAFFRON else UiKit.CORAL
			)
		else
			set_banner(view, "The loop", UiKit.CORAL)
		end
		view.clock.Text = mmss(shown.left)
	end
end

-- shown: WallHost.read's table. The banner says whether she is looking.
function TagView.update_wall(view: TagView, shown: any)
	local me = nil
	for _, p in shown.players do
		if p.id == view.own then
			me = p
		end
	end
	view.legend.Text = "WASD: Move   E: Bark (he stops)   Space: Plant   H: Hide"
	common(
		view,
		shown,
		"RED LIGHT, GREEN LIGHT",
		"Fetch frenzy",
		"Everyone touched alike.",
		if shown.phase == "scores" and me then `You touched the wall {me.touches} times` else nil
	)
	if shown.phase == "waiting" then
		set_banner(view, "Red light, green light: waiting for another dog", UiKit.NAVY)
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		local touches = if me then `   Touches: {me.touches}` else ""
		if shown.looking then
			set_banner(view, `SHE'S LOOKING! Freeze!{touches}`, UiKit.MAGENTA)
		else
			set_banner(view, `Walk on...{touches}`, UiKit.LEAF)
		end
		view.clock.Text = mmss(shown.left)
	end
end

function TagView.update_tio(view: TagView, shown: any)
	local me = nil
	for _, p in shown.players do
		if p.id == view.own then
			me = p
		end
	end
	view.legend.Text = "WASD: Move   E: Bark (by the log)   H: Hide"
	common(
		view,
		shown,
		"CHRISTMAS LOG",
		"Fetch frenzy",
		"Everyone gave alike.",
		if shown.phase == "scores" and me then `You barked {me.sung} times at the log` else nil
	)
	if shown.phase == "waiting" then
		set_banner(view, "Christmas log: waiting for another dog", UiKit.NAVY)
		view.clock.Text = "-:--"
	elseif shown.phase == "playing" then
		if me and me.carrying > 0 then
			set_banner(view, "Take it to your human!", UiKit.LEAF)
		elseif #shown.presents > 0 then
			set_banner(view, "Presents! Grab one", UiKit.MAGENTA)
		else
			set_banner(view, "Bark by the Christmas log!", UiKit.SAFFRON)
		end
		view.clock.Text = mmss(shown.left)
	end
end

return TagView
