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
local TagHost = require(Sim:WaitForChild("tag_host"))
local TagRound = require(Sim:WaitForChild("tag_round"))
local placa_doc = require(Sim:WaitForChild("layouts"):WaitForChild("grey_placa"))

local Net = ReplicatedStorage:WaitForChild("Net")
local Inputs = Net:WaitForChild("Inputs") :: RemoteEvent
local Snapshot = Net:WaitForChild("Snapshot") :: RemoteEvent
local Round = Net:WaitForChild("Round") :: RemoteEvent

local ROUND_EVERY = 12 -- ticks: the round's state 10 times a second

local MAX_MESSAGE = 1024 -- bytes; a frame's inputs are a few dozen, a pose 347

local clock = SimClock.new()

-- What each scheme does with players, messages and ticks.
type Scheme = {
	join: (id: number) -> boolean,
	leave: (id: number) -> (),
	receive: (id: number, msg: string) -> (),
	step: () -> string?, -- a message for everyone when one is due
	where: (id: number) -> TagHost.Where?, -- a player's pair, for the round
	take_barks: () -> { number }, -- player ids who barked since the last tick
	stop_human: (id: number, seconds: number) -> (),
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
		where = function(id)
			for i, slot in server.slots do
				if slot.id == id then
					local w = server.world
					return {
						dog = w.dogs[i].position,
						human = w.humans[i].position,
						rope = w.ropes[i].points,
					}
				end
			end
			return nil
		end,
		take_barks = function()
			return NetServer.take_barks(server)
		end,
		stop_human = function(id, seconds)
			NetServer.stop_human(server, id, seconds)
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
		where = function(id)
			for _, seat in server.seats do
				local pose = seat.pose
				if seat.id == id and pose then
					return { dog = pose.dog, human = pose.human, rope = pose.rope }
				end
			end
			return nil
		end,
		take_barks = function()
			return NetBServer.take_barks(server)
		end,
		stop_human = function(_id, _seconds) end,
	}
end

local scheme = if Net:GetAttribute("Scheme") == "B" then scheme_b() else scheme_a()
print(`net: scheme {if Net:GetAttribute("Scheme") == "B" then "B" else "A"}`)

-- Tag runs over whichever scheme is playing (docs/rounds/tag.md).
local tag = TagHost.new(os.time())
local ticks = 0

local function join(player: Player)
	if scheme.join(player.UserId) then
		TagHost.join(tag, player.UserId)
	else
		warn(`net: the plaça is full, {player.Name} watches`)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	join(player)
end
Players.PlayerRemoving:Connect(function(player)
	scheme.leave(player.UserId)
	TagHost.leave(tag, player.UserId)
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
		for _, id in scheme.take_barks() do
			for _, victim in TagHost.bark(tag, id, scheme.where) do
				scheme.stop_human(victim, TagRound.BARK_STOP)
			end
		end
		TagHost.step(tag, scheme.where, SimClock.DT)
		ticks += 1
		if ticks % ROUND_EVERY == 0 then
			Round:FireAllClients(buffer.fromstring(TagHost.message(tag)))
		end
	end
end)
