--!strict
-- Client entry: the plaça over the network, by scheme A (BACKLOG item 8:
-- the server decides, this client predicts) or B (item 9: this client owns
-- its pair, the server passes poses on), as ReplicatedStorage.Net's Scheme
-- attribute says. Either way this player's pair answers the stick at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local BotRoster = require(Sim:WaitForChild("bot_roster"))
local PartyHost = require(Sim:WaitForChild("party_host"))
local FetchHost = require(Sim:WaitForChild("fetch_host"))
local FootballHost = require(Sim:WaitForChild("football_host"))
local FootballRound = require(Sim:WaitForChild("football_round"))
local InputFrame = require(Sim:WaitForChild("input_frame"))
local Layout = require(Sim:WaitForChild("layout"))
local LoopHost = require(Sim:WaitForChild("loop_host"))
local LoopRound = require(Sim:WaitForChild("loop_round"))
local SimClock = require(Sim:WaitForChild("sim_clock"))
local TagHost = require(Sim:WaitForChild("tag_host"))
local TagRound = require(Sim:WaitForChild("tag_round"))
local TangleHost = require(Sim:WaitForChild("tangle_host"))
local WallHost = require(Sim:WaitForChild("wall_host"))
local WallRound = require(Sim:WaitForChild("wall_round"))
local placa_doc = require(Sim:WaitForChild("layouts"):WaitForChild("grey_placa"))

local Net = ReplicatedStorage:WaitForChild("Net")
local Inputs = Net:WaitForChild("Inputs") :: RemoteEvent
local Snapshot = Net:WaitForChild("Snapshot") :: RemoteEvent
local Round = Net:WaitForChild("Round") :: RemoteEvent
local Device = Net:WaitForChild("Device") :: RemoteEvent

local Ambient = require("./ambient")
local CameraRig = require("./camera_rig")
local CityView = require("./city_view")
local Coats = require("./coats")
local HumanLook = require("./human_look")
local InviteCard = require("./invite_card")
local Confetti = require("./confetti")
local Controls = require("./controls")
local FestiveCity = require("./city/festive")
local WinterWear = require("./winter_wear")
local FetchView = require("./fetch_view")
local FirstSteps = require("./first_steps")
local FootballView = require("./football_view")
local Goals = require(Sim:WaitForChild("goals"))
local GoalsView = require("./goals_view")
local Intro = require("./intro")
local LeashView = require("./leash_view")
local LoopView = require("./loop_view")
local Menu = require("./menu")
local PairView = require("./pair_view")
local RoundCard = require("./round_card")
local Scene = require("./scene")
local Sounds = require("./sounds")
local SchemeA = require("./scheme_a")
local SchemeB = require("./scheme_b")
local Shots = require("./city/shots")
local TagView = require("./tag_view")
local TangleView = require("./tangle_view")
local TioHost = require(Sim:WaitForChild("tio_host"))
local TioView = require("./tio_view")
local WallView = require("./wall_view")

-- A pair's collar and leash share its color, whichever dog she is. This player picks theirs (Coats); everyone else's comes from
-- their seat, from the free colors this player has not picked.
local MAGENTA = Color3.fromHex("#e5487a")
local SAFFRON = Color3.fromHex("#ffb020")
local TURQUOISE = Color3.fromHex("#1fc9b7")
local LEAF = Color3.fromHex("#8bcb3c")
-- The winner's moment eases in and out over this long (s).
local WINNER_BLEND = 0.5
local CONFETTI_FROM = Vector3.new(0, 0.6, 0) -- m, over the winner
local PLACA_MIDDLE = Vector3.new(20, 0, 20)

local player = Players.LocalPlayer

-- No Roblox character in this game: the default controls (and their touch
-- stick) and the Baseplate template's floor and spawn would only get in the
-- way. Without a character the engine may never add the default
-- PlayerModule, so it is turned off if and when it arrives, never waited for.
local function quiet_default_controls(child: Instance)
	if child.Name == "PlayerModule" and child:IsA("ModuleScript") then
		pcall(function()
			(require(child) :: any):GetControls():Disable()
		end)
	end
end
local player_scripts = player:WaitForChild("PlayerScripts")
player_scripts.ChildAdded:Connect(quiet_default_controls)
for _, child in player_scripts:GetChildren() do
	quiet_default_controls(child)
end
for _, name in { "Baseplate", "SpawnLocation" } do
	local template = workspace:FindFirstChild(name)
	if template then
		template:Destroy()
	end
end

local layout = Layout.from_doc(placa_doc)
local options = PartyHost.OPTIONS
local scheme: Scene.Scheme = if Net:GetAttribute("Scheme") == "B"
	then SchemeB.new(player.UserId, layout, options)
	else SchemeA.new(player.UserId, layout, options)
local clock = SimClock.new()

-- The Christmas lights are up from December to Reis; Net's Festive
-- attribute, when set, says yes or no whatever the date.
local festive_set = Net:GetAttribute("Festive")
local today = os.date("*t")
local festive = if typeof(festive_set) == "boolean"
	then festive_set
	else FestiveCity.in_season(today.month, today.day)
local city = CityView.build(layout.solids, workspace, festive)
-- and every pair dresses for it.
local confetti = Confetti.new(workspace)
local winter_wear = if festive then WinterWear.build() else nil
local ambient = Ambient.new(city, layout.solids)
local rig = CameraRig.new(workspace.CurrentCamera, PLACA_MIDDLE)
local player_gui = player:WaitForChild("PlayerGui")
-- The dog a pair walks as (Goals.DOGS): what the server says the player
-- picked, or the bot's own.
local function dog_of(uid: number): string
	if BotRoster.is_bot(uid) then
		return BotRoster.dog(uid) or Goals.FIRST_DOG
	end
	local who = Players:GetPlayerByUserId(uid)
	local name = if who then who:GetAttribute("Dog") else nil
	return if typeof(name) == "string" then name else Goals.FIRST_DOG
end

local intro = Intro.new(player_gui)
Controls.init(player_gui)
local hud = TagView.new(player_gui, player.UserId)
local round_card = RoundCard.new(player_gui)
local first_steps = FirstSteps.new(player_gui)
local goals = Goals.new()
local menu: Menu.Menu
local GoalDone = Net:WaitForChild("GoalDone") :: RemoteEvent
local PickDog = Net:WaitForChild("PickDog") :: RemoteEvent
local goals_view = GoalsView.new(player_gui, goals, function()
	Menu.open_goals(menu)
end, function(id: string)
	GoalDone:FireServer(id)
end)
-- Goals finished on earlier visits, as the server loads them.
local goals_saved: { string } = {}
local function restore_goals()
	goals_saved = Goals.read(player:GetAttribute("Goals"))
	GoalsView.restore(goals_view, goals_saved)
end
player:GetAttributeChangedSignal("Goals"):Connect(restore_goals)
local function say_away()
	TagView.set_away(
		hud,
		player:GetAttribute("Away") == true,
		player:GetAttribute("Watching") == true
	)
end
player:GetAttributeChangedSignal("Away"):Connect(say_away)
player:GetAttributeChangedSignal("Watching"):Connect(say_away)
say_away()
restore_goals()
menu = Menu.new(player_gui, {
	replay_intro = function()
		Intro.replay(intro)
	end,
	set_zoom = function(z: number)
		CameraRig.set_zoom(rig, z)
	end,
	show_legend = function(on: boolean)
		TagView.show_legend(hud, on)
	end,
	legend_shown = function(): boolean
		return not hud.legend_hidden
	end,
	goals = goals,
	dog = function(): string
		return dog_of(player.UserId)
	end,
	pick_dog = function(name: string)
		PickDog:FireServer(name)
	end,
	every_dog = function(): boolean
		return Net:GetAttribute("EveryDog") == true
	end,
	rounds_on = function(): { string }?
		local on = Net:GetAttribute("RoundsOn")
		return if typeof(on) == "string" and on ~= "" then string.split(on, ",") else nil
	end,
})
Sounds.start()
local fetch_view = FetchView.new(workspace, player.UserId)
local invite_card = InviteCard.new(player_gui)
local tangle_view = TangleView.new(workspace)
local football_view = FootballView.new(workspace, player_gui)
local loop_view = LoopView.new(workspace, player_gui, 0)
local wall_view = WallView.new(workspace, player_gui)
local tio_view = TioView.new(workspace, player_gui)

Snapshot.OnClientEvent:Connect(function(msg)
	if typeof(msg) == "buffer" then
		scheme.receive(buffer.tostring(msg))
	end
end)

-- Round state from the server ("T" for Tag, "F" for Fetch frenzy, "K"
-- for Tangle, "B" for Square football, "L" for The loop, "P" for Pica
-- paret, "N" for Tió de Nadal).
local shown: TagHost.Shown? = nil
local fresh_tag: any = nil
local fresh_fetch: any = nil
local fresh_knot: any = nil -- { bark: Bark?, splash: number } from Tangle
local fresh_goal: any = nil -- { team: number, by: number } from Square football
local fresh_finish: any = nil -- { id: number, place: number } from The loop
local fresh_hurry: { [number]: boolean } = {} -- ids whose "Come on!" worked
local fresh_wall: { [number]: string } = {} -- id: "caught" or "touched", Pica paret
local fresh_gift: { [number]: string } = {} -- id: "box" or "torro", Tió de Nadal
local fresh_sang: { [number]: boolean } = {} -- ids whose bark the tió heard
local was_stopped = false
local last_phase: string? = nil

-- A whistle when a round starts and a sting when its scores show; not on
-- joining mid-round.
local function phase_sound(phase: string)
	if last_phase ~= nil and phase ~= last_phase then
		if phase == "playing" then
			Sounds.play("whistle")
		elseif phase == "scores" then
			Sounds.play("scores")
		end
	end
	last_phase = phase
end
-- What only the time between rounds shows or hides.
local function between_rounds(phase: string)
	InviteCard.update(invite_card, phase)
	TagView.keep_clear(hud, InviteCard.room(invite_card))
	Controls.set_scoreboard(phase == "scores")
end
Round.OnClientEvent:Connect(function(msg)
	if typeof(msg) ~= "buffer" then
		return
	end
	local raw = buffer.tostring(msg)
	local kind = string.sub(raw, 1, 1)
	local body = string.sub(raw, 2)
	TangleView.show(tangle_view, kind == "K")
	FootballView.show(football_view, kind == "B")
	LoopView.show(loop_view, kind == "L")
	WallView.show(wall_view, kind == "P")
	TioView.show(tio_view, kind == "N")
	if scheme.lanes then
		scheme.lanes(if kind == "P" then WallRound.LANES else nil)
	end
	-- Square football walks every human round its wide loop and The loop
	-- round its course, here as on the server, so this client's prediction
	-- keeps step.
	if scheme.walk then
		scheme.walk(
			if kind == "B" then FootballRound.PITCH elseif kind == "L" then LoopRound.COURSE else nil
		)
	end
	if kind ~= "L" and scheme.eager then
		scheme.eager(0)
	end
	if kind == "N" then
		local ok, s = pcall(TioHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			FetchView.clear(fetch_view)
			if TioView.receive(tio_view, s, player.UserId) > 0 then
				GoalsView.note(goals_view, "tio")
			end
			for _, g in s.given do
				fresh_gift[g.id] = g.kind
			end
			for _, id in s.sang do
				fresh_sang[id] = true
			end
			phase_sound(s.phase)
			TagView.update_tio(hud, s)
			RoundCard.update(round_card, "N", s.phase, s.left, TagView.next_name("Fetch frenzy"))
			between_rounds(s.phase)
		end
	elseif kind == "P" then
		local ok, s = pcall(WallHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			FetchView.clear(fetch_view)
			if WallView.receive(wall_view, s, player.UserId) then
				GoalsView.note(goals_view, "paret")
			end
			for _, p in s.players do
				if p.caught then
					fresh_wall[p.id] = "caught"
				elseif p.touched then
					fresh_wall[p.id] = "touched"
				end
			end
			phase_sound(s.phase)
			TagView.update_wall(hud, s)
			RoundCard.update(round_card, "P", s.phase, s.left, TagView.next_name("Fetch frenzy"))
			between_rounds(s.phase)
		end
	elseif kind == "L" then
		local ok, s = pcall(LoopHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			FetchView.clear(fetch_view)
			-- Humans step out for a pull only while the race runs, as on the
			-- server (PartyHost.step).
			if scheme.eager then
				scheme.eager(if s.phase == "playing" then LoopRound.EAGER else 0)
			end
			fresh_finish = s.finish
			for _, id in s.hurried do
				fresh_hurry[id] = true
			end
			if LoopView.receive(loop_view, s, player.UserId, TagView.name) == 1 then
				GoalsView.note(goals_view, "race")
			end
			phase_sound(s.phase)
			TagView.update_loop(hud, s)
			RoundCard.update(round_card, "L", s.phase, s.left, TagView.next_name("Fetch frenzy"))
			between_rounds(s.phase)
		end
	elseif kind == "B" then
		local ok, s = pcall(FootballHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			FetchView.clear(fetch_view)
			FootballView.receive(football_view, s, player.UserId)
			fresh_goal = s.goal
			phase_sound(s.phase)
			TagView.update_football(hud, s)
			for _, p in s.players do
				local other = 3 - p.team
				if
					p.id == player.UserId
					and s.phase == "scores"
					and s.goals[p.team] > s.goals[other]
				then
					GoalsView.note(goals_view, "match")
				end
			end
			RoundCard.update(round_card, "B", s.phase, s.left, TagView.next_name("Fetch frenzy"))
			between_rounds(s.phase)
		end
	elseif kind == "K" then
		local ok, s = pcall(TangleHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			FetchView.clear(fetch_view)
			fresh_knot = { bark = s.bark, splash = s.splash }
			phase_sound(s.phase)
			TagView.update_tangle(hud, s)
			RoundCard.update(round_card, "K", s.phase, s.left, TagView.next_name("Fetch frenzy"))
			for _, p in s.players do
				if p.id == player.UserId and p.crossings >= 2 and s.phase == "playing" then
					GoalsView.note(goals_view, "knot")
				end
			end
			between_rounds(s.phase)
		end
	elseif kind == "F" then
		local ok, s = pcall(FetchHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			fresh_fetch = s.event
			phase_sound(s.phase)
			TagView.update_fetch(hud, s)
			RoundCard.update(round_card, "F", s.phase, s.left, TagView.next_name("Tag"))
			between_rounds(s.phase)
			if FetchView.update(fetch_view, s) and s.phase == "playing" then
				GoalsView.note(goals_view, "sniff")
			end
		end
	elseif kind == "T" then
		local ok, s = pcall(TagHost.read, body)
		if ok then
			FetchView.clear(fetch_view)
			shown = s
			fresh_tag = s.tag
			local now_stopped = false
			for _, p in s.players do
				if p.id == player.UserId then
					now_stopped = p.stopped
				end
			end
			if now_stopped and not was_stopped then
				scheme.stop_human(TagRound.BARK_STOP)
			end
			was_stopped = now_stopped
			phase_sound(s.phase)
			TagView.update(hud, s)
			RoundCard.update(round_card, "T", s.phase, s.left, TagView.next_name("Fetch frenzy"))
			between_rounds(s.phase)
		end
	end
end)

-- One view per player's pair, made when it first shows and dropped when it
-- goes.
type Views = { pair: PairView.PairView, leash: LeashView.LeashView, seat: number }
local views: { [number]: Views } = {}
local bark_pending = false
local own_coat: Color3 = Coats.FREE[1].color

-- The color of the pair in seat for this player, who picked own_coat.
local function seat_color(seat: number): Color3
	local left = {}
	for _, c in Coats.FREE do
		if c.color ~= own_coat then
			table.insert(left, c.color)
		end
	end
	return left[(seat - 1) % #left + 1]
end

local coat_picker = Coats.new(player_gui, player.UserId, 1, function(color: Color3)
	own_coat = color
	for id, v in views do
		local c = if id == player.UserId then color else seat_color(v.seat)
		PairView.set_collar(v.pair, c)
		LeashView.set_color(v.leash, c)
	end
end)
own_coat = Coats.current(coat_picker)

local function display_name(uid: number): string
	if BotRoster.is_bot(uid) then
		return BotRoster.name(uid)
	end
	local who = Players:GetPlayerByUserId(uid)
	if who then
		return who.DisplayName
	end
	return ""
end

-- Net's FigureShadows attribute, when false, spares the dogs and humans
-- their sun shadows (src/server/analytics.luau sets it live from Configs).
local function sun_shadows(): boolean
	return Net:GetAttribute("FigureShadows") ~= false
end

local function new_pair(uid: number, own: boolean, seat: number): PairView.PairView
	local color = if own then own_coat else seat_color(seat)
	local look = HumanLook.of(own, seat)
	local pair = PairView.new(workspace, color, display_name(uid), winter_wear, dog_of(uid), look)
	PairView.set_sun_shadows(pair, sun_shadows())
	return pair
end

Net:GetAttributeChangedSignal("FigureShadows"):Connect(function()
	for _, v in views do
		PairView.set_sun_shadows(v.pair, sun_shadows())
	end
end)

-- Where every dog was last drawn, by player id, for the winner's moment.
local dog_at: { [number]: Vector3 } = {}
local was_flung = false
local won_at = -1
local cheered_at = -1

-- While the title has the screen the round's signs, the goals, the touch
-- buttons and every name tag wait; when the flyover lands, the round being
-- played says what it is.
local titled = false
local greeted = false
local function title_screen()
	if intro.running then
		greeted = false
	elseif not greeted then
		greeted = true
		RoundCard.greet(round_card)
	end
	local on = Intro.showing(intro)
	if on then
		for _, v in views do
			PairView.set_tags(v.pair, false)
		end
	end
	if on == titled then
		return
	end
	titled = on
	hud.gui.Enabled = not on
	goals_view.gui.Enabled = not on
	Controls.set_title(on)
	if not on then
		for _, v in views do
			PairView.set_tags(v.pair, true)
		end
	end
end
title_screen()

-- As the scores come up, once: whoever had the most points jumps for joy,
-- with confetti for a winner alone.
local function cheer()
	if hud.phase ~= "scores" or hud.scores_since == cheered_at then
		return
	end
	cheered_at = hud.scores_since
	for _, id in hud.leaders do
		local v, at = views[id], dog_at[id]
		if v and at then
			PairView.say(v.pair, "Good dog!", Shots.WINNER_SECONDS)
			PairView.cheer(v.pair, Shots.WINNER_SECONDS)
			if id == hud.winner then
				Confetti.throw(confetti, at + CONFETTI_FROM)
			end
		end
	end
end

-- After the play camera has moved: the title's flyover, or the turn round
-- a round's winner, take the camera over while they last.
local function camera_shots(dt: number)
	local camera = workspace.CurrentCamera
	local home: Shots.Pose = { eye = camera.CFrame.Position, look = rig.focus }
	local pose = Intro.camera(intro, dt, home)
	if pose == nil then
		local winner, t = TagView.winner_moment(hud)
		local at = if winner then dog_at[winner] else nil
		if winner and at then
			local orbit = Shots.winner(t, at)
			local k = math.min(t / WINNER_BLEND, (Shots.WINNER_SECONDS - t) / WINNER_BLEND, 1)
			k = k * k * (3 - 2 * k)
			pose = {
				eye = home.eye + (orbit.eye - home.eye) * k,
				look = home.look + (orbit.look - home.look) * k,
			}
		end
	end
	if pose then
		camera.CFrame = CFrame.lookAt(pose.eye, pose.look)
	end
end

RunService:BindToRenderStep("LeashFiesta", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local x, z, plant, bark = Controls.read()
	FirstSteps.update(
		first_steps,
		dt,
		math.sqrt(x * x + z * z),
		plant,
		bark,
		hud.gui.Enabled and TagView.calm(hud) and not round_card.card.Visible and not menu.open,
		#goals_saved > 0
	)
	if bark then
		bark_pending = true
	end
	for _ = 1, SimClock.advance(clock, dt) do
		local buttons = (if plant then InputFrame.PLANT else 0)
			+ (if bark_pending then InputFrame.BARK else 0)
		bark_pending = false
		scheme.step(InputFrame.make(x, z, buttons))
	end
	local out = scheme.outbox()
	if out then
		Inputs:FireServer(buffer.fromstring(out))
	end
	local seen: { [number]: boolean } = {}
	local focus_dog, focus_human = PLACA_MIDDLE, PLACA_MIDDLE
	local dogs: { Vector3 } = {}
	local own_dog_index = 0
	for _, d in scheme.drawn(dt) do
		seen[d.id] = true
		local v = views[d.id]
		if v == nil then
			local color = if d.own then own_coat else seat_color(d.seat)
			v = {
				pair = new_pair(d.id, d.own, d.seat),
				leash = LeashView.new(color),
				seat = d.seat,
			}
			views[d.id] = v
		elseif v.pair.breed ~= dog_of(d.id) then
			PairView.destroy(v.pair)
			v.pair = new_pair(d.id, d.own, d.seat)
			PairView.burst(v.pair, SAFFRON, 14)
		elseif #v.pair.name_label.Text == 0 then
			PairView.set_name(v.pair, display_name(d.id))
		end
		if d.barked or (d.own and bark) then
			PairView.bark(v.pair)
			Sounds.play("bark", d.pose.dog_at, d.id, v.pair.character.pitch)
		end
		local sniff = if d.own and bark then FetchView.bark(fetch_view) else nil
		if sniff then
			PairView.say(v.pair, sniff, 1.2)
		end
		table.insert(dogs, d.pose.dog_at)
		dog_at[d.id] = d.pose.dog_at
		if d.own then
			own_dog_index = #dogs
			if d.pose.flung and not was_flung then
				GoalsView.note(goals_view, "fling")
			end
			was_flung = d.pose.flung
		end
		local round = shown
		if round then
			local safe = false
			local stopped = false
			for _, p in round.players do
				if p.id == d.id then
					safe = p.safe
					stopped = p.stopped
				end
			end
			d.pose.stopped = round.phase == "playing" and stopped
			PairView.mark(
				v.pair,
				round.phase == "playing" and round.it == d.id,
				round.phase == "playing" and safe
			)
			local tag = fresh_tag
			if tag and tag.to == d.id then
				PairView.say(v.pair, "Tagged!", 1.2)
				Sounds.play(if tag.kind == "wrap" then "wrap" else "tag", d.pose.dog_at)
				PairView.burst(v.pair, MAGENTA, 14)
			elseif tag and tag.from == d.id then
				if d.own then
					GoalsView.note(goals_view, if tag.kind == "wrap" then "wrap" else "tag")
					if tag.kind == "wrap" then
						GoalsView.note(goals_view, "tag")
					end
				end
				PairView.say(v.pair, if tag.kind == "wrap" then "Wrapped! +5" else "Got you!", 1.2)
				PairView.burst(v.pair, SAFFRON, if tag.kind == "wrap" then 24 else 14)
			end
		else
			d.pose.stopped = false
			PairView.mark(
				v.pair,
				false,
				false,
				FootballView.team_color(football_view, d.id, TagView.TEAM_COLORS)
			)
			local goal = fresh_goal
			if goal and goal.by == d.id then
				if d.own then
					GoalsView.note(goals_view, "goal")
				end
				PairView.say(v.pair, "GOAL!", 1.8)
				PairView.burst(v.pair, TagView.TEAM_COLORS[goal.team] or SAFFRON, 30)
			end
			local said = fresh_wall[d.id]
			if said == "caught" then
				PairView.say(v.pair, "Caught!", 1.6)
				PairView.burst(v.pair, MAGENTA, 18)
			elseif said == "touched" then
				PairView.say(v.pair, "Safe!", 1.4)
				PairView.burst(v.pair, SAFFRON, 20)
			end
			local gift = fresh_gift[d.id]
			if gift then
				PairView.say(v.pair, if gift == "box" then "A present! +3" else "Treat! +1", 1.6)
				PairView.burst(
					v.pair,
					if gift == "box" then MAGENTA else SAFFRON,
					if gift == "box" then 26 else 16
				)
			elseif fresh_sang[d.id] then
				PairView.say(v.pair, "Gifts!", 0.8)
			end
			TioView.carry(tio_view, d.id, d.pose.dog_at)
			if fresh_hurry[d.id] then
				PairView.say(v.pair, "Come on!", 1.2)
				PairView.burst(v.pair, LEAF, 10)
			end
			local finish = fresh_finish
			if finish and finish.id == d.id then
				PairView.say(v.pair, `{LoopView.ordinal(finish.place)}!`, 2)
				PairView.burst(v.pair, if finish.place == 1 then SAFFRON else LEAF, 24)
			end
			local knot = fresh_knot
			if knot and knot.bark and knot.bark.by == d.id then
				PairView.say(v.pair, `Knot! {knot.bark.count}`, 2)
				if knot.bark.count > 0 then
					Sounds.play("knot", d.pose.dog_at, d.id)
				end
			end
			if knot and knot.splash == d.id then
				if d.own then
					GoalsView.note(goals_view, "splash")
				end
				PairView.say(v.pair, "Splash! +10", 1.5)
				Sounds.play("splash", d.pose.human_at)
				PairView.burst(v.pair, TURQUOISE, 26)
			end
			local took = fetch_view.took[d.id]
			if took then
				PairView.say(v.pair, `Got a {took.kind}!`, 1.2)
				local sound: Sounds.Name = if took.dug then "unearth" else "snatch"
				Sounds.play(sound, d.pose.dog_at, d.id, nil, d.own)
			end
			local ev = fresh_fetch
			if ev and ev.by == d.id then
				if d.own then
					GoalsView.note(goals_view, if ev.kind == "stick" then "stick" else "dig")
				end
				local word = if ev.kind == "stick"
					then "Big stick! +3"
					elseif ev.kind == "ball" then "Ball! +1"
					else "Bone! +1"
				PairView.say(v.pair, word, 1.2)
				local sound: Sounds.Name = if ev.kind == "stick" and d.own then "win" else "point"
				Sounds.play(sound, d.pose.dog_at, d.id, nil, d.own)
				PairView.burst(v.pair, SAFFRON, if ev.kind == "stick" then 26 else 16)
			end
		end
		FetchView.pose(fetch_view, d.id, d.pose, dt)
		PairView.set_lead(v.pair, TagView.leader(hud) == d.id)
		PairView.update(v.pair, d.pose, dt)
		FetchView.hold(fetch_view, d.id, PairView.mouth(v.pair))
		LeashView.update(v.leash, d.rope, PairView.clip(v.pair), PairView.grip(v.pair), dt)
		if d.own then
			focus_dog, focus_human = d.pose.dog_at, d.pose.human_at
			-- Seconds from this client starting to its own pair on screen
			-- (BACKLOG item 24: under 10). Read by the agent-run Studio check.
			if player:GetAttribute("JoinToControl") == nil then
				player:SetAttribute("JoinToControl", time())
			end
		end
	end
	for pid, v in views do
		if not seen[pid] then
			PairView.destroy(v.pair)
			LeashView.destroy(v.leash)
			FetchView.gone(fetch_view, pid)
			views[pid] = nil
		end
	end
	fresh_tag = nil
	fresh_fetch = nil
	table.clear(fetch_view.took)
	fresh_knot = nil
	fresh_goal = nil
	fresh_finish = nil
	table.clear(fresh_wall)
	table.clear(fresh_hurry)
	table.clear(fresh_gift)
	table.clear(fresh_sang)
	FetchView.draw(fetch_view, dt)
	WallView.update(wall_view, dt)
	TioView.update(tio_view, dt)
	FootballView.update(football_view, dt)
	CameraRig.update(rig, focus_dog, focus_human, dt)
	cheer()
	camera_shots(dt)
	local winner = if hud.winner then dog_at[hud.winner] else nil
	Confetti.update(confetti, dt, if winner then winner + CONFETTI_FROM else nil)
	title_screen()
	TagView.fit(hud, round_card.card.Visible)
	GoalsView.fit(goals_view)
	local cam = workspace.CurrentCamera.CFrame.Position
	local scared, herder = Ambient.update(ambient, dt, cam, dogs, { focus_dog, focus_human })
	if own_dog_index > 0 and (scared[own_dog_index] or 0) > 0 then
		GoalsView.note(goals_view, "pigeons")
	end
	if own_dog_index > 0 and herder == own_dog_index then
		GoalsView.note(goals_view, "tofu")
	end
	if hud.phase == "scores" and hud.winner == player.UserId and hud.scores_since ~= won_at then
		won_at = hud.scores_since
		GoalsView.note(goals_view, "win")
	end
end)

-- What this player mainly plays with, for the server's analytics (BACKLOG
-- item 27): Touch, KeyboardAndMouse or Gamepad, again when it changes.
local function report_device()
	Device:FireServer(UserInputService.PreferredInput.Name)
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(report_device)
report_device()
