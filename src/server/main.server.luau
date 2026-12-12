--!strict
-- Server entry: networking scheme A (BACKLOG item 8). The server steps the
-- one true plaça at 120 Hz on every player's inputs and sends the whole
-- world to everyone 20 times a second; each client predicts its own pair
-- (src/sim/net_server.luau, net_client.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local Layout = require(Sim:WaitForChild("layout"))
local NetServer = require(Sim:WaitForChild("net_server"))
local SimClock = require(Sim:WaitForChild("sim_clock"))
local placa_doc = require(Sim:WaitForChild("layouts"):WaitForChild("grey_placa"))

local Net = ReplicatedStorage:WaitForChild("Net")
local Inputs = Net:WaitForChild("Inputs") :: RemoteEvent
local Snapshot = Net:WaitForChild("Snapshot") :: RemoteEvent

local MAX_MESSAGE = 1024 -- bytes; a frame's inputs are a few dozen

local server = NetServer.new(Layout.from_doc(placa_doc), { loop_route = true })
local clock = SimClock.new()

local function join(player: Player)
	if not NetServer.join(server, player.UserId) then
		warn(`net: the plaça is full, {player.Name} watches`)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	join(player)
end
Players.PlayerRemoving:Connect(function(player)
	NetServer.leave(server, player.UserId)
end)

Inputs.OnServerEvent:Connect(function(player, msg)
	if typeof(msg) == "buffer" and buffer.len(msg) <= MAX_MESSAGE then
		NetServer.receive(server, player.UserId, buffer.tostring(msg))
	end
end)

RunService.Heartbeat:Connect(function(dt)
	for _ = 1, SimClock.advance(clock, dt) do
		NetServer.step(server)
		if server.world.tick % NetServer.SNAPSHOT_EVERY == 0 then
			Snapshot:FireAllClients(buffer.fromstring(NetServer.snapshot(server)))
		end
	end
end)
