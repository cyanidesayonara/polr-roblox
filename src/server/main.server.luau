--!strict
-- Server entry: the plaça over the network, by the scheme
-- ReplicatedStorage.Net's Scheme attribute names.
--   A (BACKLOG item 8): the server steps the one true plaça at 120 Hz on
--     every player's inputs and sends the whole world to everyone 20 times
--     a second; each client predicts its own pair.
--   B (item 9): each client steps its own pair; the server checks the
--     poses it is sent and passes them to everyone 20 times a second.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local Layout = require(Sim:WaitForChild("layout"))
local NetBServer = require(Sim:WaitForChild("net_b_server"))
local NetServer = require(Sim:WaitForChild("net_server"))
local SimClock = require(Sim:WaitForChild("sim_clock"))
local placa_doc = require(Sim:WaitForChild("layouts"):WaitForChild("grey_placa"))

local Net = ReplicatedStorage:WaitForChild("Net")
local Inputs = Net:WaitForChild("Inputs") :: RemoteEvent
local Snapshot = Net:WaitForChild("Snapshot") :: RemoteEvent

local MAX_MESSAGE = 1024 -- bytes; a frame's inputs are a few dozen, a pose 347

local clock = SimClock.new()

-- What each scheme does with players, messages and ticks.
type Scheme = {
	join: (id: number) -> boolean,
	leave: (id: number) -> (),
	receive: (id: number, msg: string) -> (),
	step: () -> string?, -- a message for everyone when one is due
}

local function scheme_a(): Scheme
	local server = NetServer.new(Layout.from_doc(placa_doc), { loop_route = true })
	return {
		join = function(id)
			return NetServer.join(server, id)
		end,
		leave = function(id)
			NetServer.leave(server, id)
		end,
		receive = function(id, msg)
			NetServer.receive(server, id, msg)
		end,
		step = function()
			NetServer.step(server)
			if server.world.tick % NetServer.SNAPSHOT_EVERY == 0 then
				return NetServer.snapshot(server)
			end
			return nil
		end,
	}
end

local function scheme_b(): Scheme
	local server = NetBServer.new()
	return {
		join = function(id)
			return NetBServer.join(server, id)
		end,
		leave = function(id)
			NetBServer.leave(server, id)
		end,
		receive = function(id, msg)
			NetBServer.receive(server, id, msg)
		end,
		step = function()
			NetBServer.step(server)
			if server.tick % NetBServer.SEND_EVERY == 0 then
				return NetBServer.snapshot(server)
			end
			return nil
		end,
	}
end

local scheme = if Net:GetAttribute("Scheme") == "B" then scheme_b() else scheme_a()
print(`net: scheme {if Net:GetAttribute("Scheme") == "B" then "B" else "A"}`)

local function join(player: Player)
	if not scheme.join(player.UserId) then
		warn(`net: the plaça is full, {player.Name} watches`)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	join(player)
end
Players.PlayerRemoving:Connect(function(player)
	scheme.leave(player.UserId)
end)

Inputs.OnServerEvent:Connect(function(player, msg)
	if typeof(msg) == "buffer" and buffer.len(msg) <= MAX_MESSAGE then
		scheme.receive(player.UserId, buffer.tostring(msg))
	end
end)

RunService.Heartbeat:Connect(function(dt)
	for _ = 1, SimClock.advance(clock, dt) do
		local out = scheme.step()
		if out then
			Snapshot:FireAllClients(buffer.fromstring(out))
		end
	end
end)
