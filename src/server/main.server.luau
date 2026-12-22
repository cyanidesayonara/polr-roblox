--!strict
-- Server entry: carries PartyHost's messages (src/sim/party_host.luau) to
-- and from the players, over the scheme ReplicatedStorage.Net's Scheme
-- attribute names. Bot pairs top a round up to four (BACKLOG item 23);
-- set Net's Bots attribute to false to play without them, and its Round
-- attribute to "Tag", "Fetch", "Tangle", "Football", "Loop", "Wall" or
-- "Tio" to lock one round for testing. Its RoundsOff attribute (or the
-- RoundsOff Configs key, live) leaves rounds out: "Wall, Tio".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local PartyHost = require(Sim:WaitForChild("party_host"))
local SimClock = require(Sim:WaitForChild("sim_clock"))

local Net = ReplicatedStorage:WaitForChild("Net")
local Inputs = Net:WaitForChild("Inputs") :: RemoteEvent
local Snapshot = Net:WaitForChild("Snapshot") :: RemoteEvent
local Round = Net:WaitForChild("Round") :: RemoteEvent
local Device = Net:WaitForChild("Device") :: RemoteEvent
local GoalDone = Net:WaitForChild("GoalDone") :: RemoteEvent
local PickDog = Net:WaitForChild("PickDog") :: RemoteEvent
local Vote = Net:WaitForChild("Vote") :: RemoteEvent

local Analytics = require(script.Parent:WaitForChild("analytics"))
local CoPlay = require(script.Parent:WaitForChild("co_play"))
local GoalStore = require(script.Parent:WaitForChild("goal_store"))
local StatsStore = require(script.Parent:WaitForChild("stats_store"))
local Funnel = require(Sim:WaitForChild("funnel"))
local Goals = require(Sim:WaitForChild("goals"))
local RoundVote = require(Sim:WaitForChild("round_vote"))
local BotLevels = require(Sim:WaitForChild("bot_brain")).LEVEL_NAMES

local MAX_MESSAGE = 1024 -- bytes; a frame's inputs are a few dozen, a pose 347

local scheme: "A" | "B" = if Net:GetAttribute("Scheme") == "B" then "B" else "A"
print(`net: scheme {scheme}`)

local host = PartyHost.new(scheme, os.time(), {
	locked = Net:GetAttribute("Round") :: string?,
	bots = Net:GetAttribute("Bots") ~= false,
	rounds_off = Net:GetAttribute("RoundsOff") :: string?,
})
-- Net's AwaySeconds turns the away autopilot on for this place (the
-- Configs key of the same name overrides it live).
local away_set = Net:GetAttribute("AwaySeconds")
if typeof(away_set) == "number" then
	PartyHost.tune(host, { away_seconds = away_set })
	print(`net: away autopilot after {PartyHost.AWAY_AFTER} s`)
end
if #PartyHost.off_list(host) > 0 then
	print(`net: rounds off: {table.concat(PartyHost.off_list(host), ", ")}`)
end
local clock = SimClock.new()
local funnel = Funnel.new()
local level = host.level
local rounds_ended = 0
-- The scoreboard shows the bots' level (src/client/tag_view.luau).
Net:SetAttribute("BotLevel", BotLevels[level])
-- Configs wait on Roblox (and longer where there are none): never hold
-- the game up for them.
task.spawn(Analytics.watch_configs, host)

local function join(player: Player)
	-- The Friend coat waits on the data store: never hold the join up.
	task.spawn(CoPlay.join, player)
	task.spawn(GoalStore.join, player)
	task.spawn(StatsStore.join, player)
	if not PartyHost.join(host, player.UserId) then
		print("net: the plaça is full, a player watches until a seat is free")
		player:SetAttribute("Watching", true)
		return
	end
	Funnel.join(funnel, player.UserId, os.clock())
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	join(player)
end
Players.PlayerRemoving:Connect(function(player)
	local seated = PartyHost.leave(host, player.UserId)
	local next_up = if seated then Players:GetPlayerByUserId(seated) else nil
	if next_up then
		next_up:SetAttribute("Watching", false)
		Funnel.join(funnel, next_up.UserId, os.clock())
	end
	Analytics.flush(funnel)
	Funnel.leave(funnel, player.UserId)
	GoalStore.leave(player)
end)

Vote.OnServerEvent:Connect(function(player, k)
	PartyHost.vote(host, player.UserId, k)
end)

GoalDone.OnServerEvent:Connect(function(player, goal)
	if typeof(goal) == "string" and #goal <= Goals.ID_MAX then
		GoalStore.done(player, goal)
	end
end)

PickDog.OnServerEvent:Connect(function(player, name)
	GoalStore.pick(player, name)
end)

Device.OnServerEvent:Connect(function(player, said)
	Funnel.set_device(funnel, player.UserId, Funnel.device(said))
end)

Inputs.OnServerEvent:Connect(function(player, msg)
	if typeof(msg) == "buffer" and buffer.len(msg) <= MAX_MESSAGE then
		PartyHost.receive(host, player.UserId, buffer.tostring(msg))
	end
end)

RunService.Heartbeat:Connect(function(dt)
	for _ = 1, SimClock.advance(clock, dt) do
		local world, round = PartyHost.step(host)
		if world then
			Snapshot:FireAllClients(buffer.fromstring(world))
		end
		if round then
			Round:FireAllClients(buffer.fromstring(round))
			-- The funnel looks as often as the round is sent, 10 times a second.
			for _, id in host.people do
				local look = PartyHost.look(host, id)
				if look then
					Funnel.observe(funnel, id, look, os.clock())
				end
			end
			Analytics.flush(funnel)
			-- The scoreboard names the round after it (src/client/tag_view.luau).
			Net:SetAttribute("NextRound", PartyHost.next_mode(host))
			-- Who the away autopilot walks for (src/client/tag_view.luau).
			for _, id in host.people do
				local p = Players:GetPlayerByUserId(id)
				if p then
					p:SetAttribute("Away", PartyHost.away(host, id))
				end
			end
			-- The rounds it plays at all, for How to play (src/client/menu.luau).
			Net:SetAttribute("RoundsOn", table.concat(PartyHost.on_list(host), ","))
			-- And the vote for it, while one is open.
			Net:SetAttribute("Vote", RoundVote.describe(host.vote))
			if host.rounds_ended ~= rounds_ended then
				rounds_ended = host.rounds_ended
				if host.last_result then
					task.spawn(StatsStore.round_ended, host.last_result)
				end
				Net:SetAttribute("BotLevel", BotLevels[host.level])
				Net:SetAttribute("BotLevelMove", host.level_move)
			end
			if host.level ~= level then
				level = host.level
				Net:SetAttribute("BotLevel", BotLevels[level])
				print(`bots: {BotLevels[level]} from the next round`)
			end
		end
	end
end)
