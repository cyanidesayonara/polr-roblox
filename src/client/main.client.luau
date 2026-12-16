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
local InputFrame = require(Sim:WaitForChild("input_frame"))
local Layout = require(Sim:WaitForChild("layout"))
local SimClock = require(Sim:WaitForChild("sim_clock"))
local TagHost = require(Sim:WaitForChild("tag_host"))
local TagRound = require(Sim:WaitForChild("tag_round"))
local TangleHost = require(Sim:WaitForChild("tangle_host"))
local placa_doc = require(Sim:WaitForChild("layouts"):WaitForChild("grey_placa"))

local Net = ReplicatedStorage:WaitForChild("Net")
local Inputs = Net:WaitForChild("Inputs") :: RemoteEvent
local Snapshot = Net:WaitForChild("Snapshot") :: RemoteEvent
local Round = Net:WaitForChild("Round") :: RemoteEvent
local Device = Net:WaitForChild("Device") :: RemoteEvent

local CameraRig = require("./camera_rig")
local Coats = require("./coats")
local InviteCard = require("./invite_card")
local Controls = require("./controls")
local FetchView = require("./fetch_view")
local LeashView = require("./leash_view")
local PairView = require("./pair_view")
local PlacaView = require("./placa_view")
local Scene = require("./scene")
local SchemeA = require("./scheme_a")
local SchemeB = require("./scheme_b")
local TagView = require("./tag_view")
local TangleView = require("./tangle_view")

local OWN_LEASH = Color3.fromHex("#e5487a")
local OTHER_LEASH = Color3.fromHex("#f4f1ea")
local COATS = {
	Color3.fromHex("#ffb020"),
	Color3.fromHex("#8bcb3c"),
	Color3.fromHex("#1fc9b7"),
	Color3.fromHex("#fff1d6"),
}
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

PlacaView.build(layout.solids, workspace)
local rig = CameraRig.new(workspace.CurrentCamera, PLACA_MIDDLE)
local player_gui = player:WaitForChild("PlayerGui")
Controls.init(player_gui)
local hud = TagView.new(player_gui, player.UserId)
local fetch_view = FetchView.new(workspace, player_gui)
local invite_card = InviteCard.new(player_gui)
local tangle_view = TangleView.new(workspace)

Snapshot.OnClientEvent:Connect(function(msg)
	if typeof(msg) == "buffer" then
		scheme.receive(buffer.tostring(msg))
	end
end)

-- Round state from the server ("T" for Tag, "F" for Fetch frenzy, "K"
-- for Tangle).
local shown: TagHost.Shown? = nil
local fresh_tag: any = nil
local fresh_fetch: any = nil
local fresh_knot: any = nil -- { bark: Bark?, splash: number } from Tangle
local was_stopped = false
Round.OnClientEvent:Connect(function(msg)
	if typeof(msg) ~= "buffer" then
		return
	end
	local raw = buffer.tostring(msg)
	local kind = string.sub(raw, 1, 1)
	local body = string.sub(raw, 2)
	TangleView.show(tangle_view, kind == "K")
	if kind == "K" then
		local ok, s = pcall(TangleHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			FetchView.clear(fetch_view)
			fresh_knot = { bark = s.bark, splash = s.splash }
			TagView.update_tangle(hud, s)
			InviteCard.update(invite_card, s.phase)
			Controls.set_scoreboard(s.phase == "scores")
		end
	elseif kind == "F" then
		local ok, s = pcall(FetchHost.read, body)
		if ok then
			shown = nil
			was_stopped = false
			fresh_fetch = s.event
			TagView.update_fetch(hud, s)
			InviteCard.update(invite_card, s.phase)
			Controls.set_scoreboard(s.phase == "scores")
			FetchView.update(fetch_view, s, player.UserId)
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
			TagView.update(hud, s)
			InviteCard.update(invite_card, s.phase)
			Controls.set_scoreboard(s.phase == "scores")
		end
	end
end)

-- One view per player's pair, made when it first shows and dropped when it
-- goes.
type Views = { pair: PairView.PairView, leash: LeashView.LeashView }
local views: { [number]: Views } = {}
local bark_pending = false
local own_coat: Color3 = COATS[1]
local coat_picker = Coats.new(player_gui, player.UserId, 1, function(color: Color3)
	own_coat = color
	local mine = views[player.UserId]
	if mine then
		PairView.set_coat(mine.pair, color)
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

RunService:BindToRenderStep("LeashParty", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local x, z, plant, bark = Controls.read()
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
	for _, d in scheme.drawn(dt) do
		seen[d.id] = true
		local v = views[d.id]
		if v == nil then
			local coat = if d.own then own_coat else COATS[(d.seat - 1) % #COATS + 1]
			v = {
				pair = PairView.new(workspace, coat, display_name(d.id)),
				leash = LeashView.new(#d.rope, if d.own then OWN_LEASH else OTHER_LEASH),
			}
			views[d.id] = v
		elseif #v.pair.name_label.Text == 0 then
			PairView.set_name(v.pair, display_name(d.id))
		end
		if d.barked or (d.own and bark) then
			PairView.bark(v.pair)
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
				PairView.burst(v.pair, OWN_LEASH, 14)
			elseif tag and tag.from == d.id then
				PairView.say(v.pair, if tag.kind == "wrap" then "Wrapped! +5" else "Got you!", 1.2)
				PairView.burst(v.pair, COATS[1], if tag.kind == "wrap" then 24 else 14)
			end
		else
			d.pose.stopped = false
			PairView.mark(v.pair, false, false)
			local knot = fresh_knot
			if knot and knot.bark and knot.bark.by == d.id then
				PairView.say(v.pair, `Knot! {knot.bark.count}`, 2)
			end
			if knot and knot.splash == d.id then
				PairView.say(v.pair, "Splash! +10", 1.5)
				PairView.burst(v.pair, COATS[3], 26)
			end
			local ev = fresh_fetch
			if ev and ev.by == d.id then
				local word = if ev.kind == "stick"
					then "Big stick! +3"
					elseif ev.kind == "ball" then "Ball! +1"
					else "Bone! +1"
				PairView.say(v.pair, word, 1.2)
				PairView.burst(v.pair, COATS[1], if ev.kind == "stick" then 26 else 16)
			end
		end
		PairView.update(v.pair, d.pose, dt)
		LeashView.update(v.leash, d.rope)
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
			views[pid] = nil
		end
	end
	fresh_tag = nil
	fresh_fetch = nil
	fresh_knot = nil
	CameraRig.update(rig, focus_dog, focus_human, dt)
end)

-- What this player mainly plays with, for the server's analytics (BACKLOG
-- item 27): Touch, KeyboardAndMouse or Gamepad, again when it changes.
local function report_device()
	Device:FireServer(UserInputService.PreferredInput.Name)
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(report_device)
report_device()
