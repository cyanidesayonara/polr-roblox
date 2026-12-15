--!strict
-- Server entry: carries PartyHost's messages (src/sim/party_host.luau) to
-- and from the players, over the scheme ReplicatedStorage.Net's Scheme
-- attribute names. Bot pairs top a round up to four (BACKLOG item 23);
-- set Net's Bots attribute to false to play without them, and its Round
-- attribute to "Tag" or "Fetch" to lock one round for testing.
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

local MAX_MESSAGE = 1024 -- bytes; a frame's inputs are a few dozen, a pose 347

local scheme: "A" | "B" = if Net:GetAttribute("Scheme") == "B" then "B" else "A"
print(`net: scheme {scheme}`)

local host = PartyHost.new(scheme, os.time(), {
	locked = Net:GetAttribute("Round") :: string?,
	bots = Net:GetAttribute("Bots") ~= false,
})
local clock = SimClock.new()

local function join(player: Player)
	if not PartyHost.join(host, player.UserId) then
		warn(`net: the plaça is full, {player.Name} watches`)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	join(player)
end
Players.PlayerRemoving:Connect(function(player)
	PartyHost.leave(host, player.UserId)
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
		end
	end
end)
