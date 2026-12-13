--!strict
-- Networking scheme B as the client entry plays it: this player's pair is
-- stepped here alone; every other pair is drawn from its owner's poses a
-- little in the past.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local InputFrame = require(Sim:WaitForChild("input_frame"))
local Layout = require(Sim:WaitForChild("layout"))
local NetBClient = require(Sim:WaitForChild("net_b_client"))
local PairPose = require(Sim:WaitForChild("pair_pose"))
local WhirlSim = require(Sim:WaitForChild("whirl_sim"))

local Scene = require("./scene")

local SchemeB = {}

local function drawn(p: PairPose.PairPose, id: number, seat: number, own: boolean): Scene.Drawn
	return {
		id = id,
		seat = seat,
		own = own,
		barked = false,
		pose = {
			dog_at = p.dog,
			dog_facing = p.dog_facing,
			planted = p.planted,
			human_at = p.human,
			human_facing = p.human_facing,
			hand = p.hand,
			tug_state = p.tug_state,
			flung = p.whirl_state == WhirlSim.State.FLUNG,
		},
		rope = p.rope,
	}
end

function SchemeB.new(id: number, layout: Layout.Layout, options: any): Scene.Scheme
	local net = NetBClient.new(id, layout, options)
	local scheme: Scene.Scheme = {
		step = function(frame: InputFrame.InputFrame)
			NetBClient.step(net, frame)
		end,
		outbox = function()
			return NetBClient.outbox(net)
		end,
		receive = function(msg: string)
			NetBClient.receive(net, msg)
		end,
		drawn = function(_dt: number): { Scene.Drawn }
			local out = {}
			local w = net.world
			if w then
				table.insert(out, drawn(PairPose.of(w, 1), id, net.seat, true))
			end
			for _, o in net.others do
				local p = NetBClient.pose_of(net, o)
				if p then
					table.insert(out, drawn(p, o.id, o.seat, false))
				end
			end
			return out
		end,
	}
	return scheme
end

return SchemeB
