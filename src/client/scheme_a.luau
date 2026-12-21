--!strict
-- Networking scheme A as the client entry plays it: NetClient predicts
-- this player's pair; everyone is drawn where the client's world has them,
-- with corrections faded in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local HumanSim = require(Sim:WaitForChild("human_sim"))
local InputFrame = require(Sim:WaitForChild("input_frame"))
local Layout = require(Sim:WaitForChild("layout"))
local NetClient = require(Sim:WaitForChild("net_client"))
local SimWorld = require(Sim:WaitForChild("sim_world"))
local WhirlSim = require(Sim:WaitForChild("whirl_sim"))

local Scene = require("./scene")

local SchemeA = {}

function SchemeA.new(id: number, layout: Layout.Layout, options: any): Scene.Scheme
	local net = NetClient.new(id, layout, options)
	local walk: { vector }? = nil
	local eager = 0
	local lanes: { { vector } }? = nil
	-- A snapshot can bring a fresh world (a reseat): walk it too.
	local function walked()
		if net.world then
			SimWorld.walk(net.world, walk)
			SimWorld.lanes(net.world, lanes)
			net.world.eager = eager
		end
	end
	local scheme: Scene.Scheme = {
		step = function(frame: InputFrame.InputFrame)
			walked()
			NetClient.step(net, frame)
		end,
		outbox = function()
			return NetClient.outbox(net)
		end,
		receive = function(msg: string)
			NetClient.receive(net, msg)
			walked()
		end,
		drawn = function(dt: number): { Scene.Drawn }
			NetClient.smooth(net, dt)
			local w = net.world
			local out = {}
			if w == nil then
				return out
			end
			for i, pid in net.ids do
				local human = w.humans[i]
				local human_at = NetClient.human_at(net, i)
				table.insert(out, {
					id = pid,
					seat = i,
					own = i == net.slot,
					barked = net.barks[i] == true and i ~= net.slot,
					pose = {
						dog_at = NetClient.dog_at(net, i),
						dog_facing = w.dogs[i].facing,
						planted = w.dogs[i].planted,
						human_at = human_at,
						human_facing = human.facing,
						hand = HumanSim.hand(human) + (human_at - human.position),
						tug_state = w.tugs[i].state,
						flung = w.whirls[i].state == WhirlSim.State.FLUNG,
					},
					rope = NetClient.rope_at(net, i, {}),
				})
				net.barks[i] = false
			end
			return out
		end,
		stop_human = function(_seconds: number) end,
		walk = function(points: { vector }?)
			walk = points
			walked()
		end,
		lanes = function(list: { { vector } }?)
			lanes = list
			walked()
		end,
		eager = function(amount: number)
			eager = amount
			walked()
		end,
	}
	return scheme
end

return SchemeA
