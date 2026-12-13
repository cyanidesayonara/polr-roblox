--!strict
-- Client entry: networking scheme A (BACKLOG item 8). This player's pair
-- answers the stick at once; the server's world arrives 20 times a second
-- and NetClient plays this player's untaken inputs again on top of it.
-- Everyone is drawn where the client's world has them, corrections faded
-- in rather than jumped.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local HumanSim = require(Sim:WaitForChild("human_sim"))
local InputFrame = require(Sim:WaitForChild("input_frame"))
local Layout = require(Sim:WaitForChild("layout"))
local NetClient = require(Sim:WaitForChild("net_client"))
local SimClock = require(Sim:WaitForChild("sim_clock"))
local WhirlSim = require(Sim:WaitForChild("whirl_sim"))
local placa_doc = require(Sim:WaitForChild("layouts"):WaitForChild("grey_placa"))

local Net = ReplicatedStorage:WaitForChild("Net")
local Inputs = Net:WaitForChild("Inputs") :: RemoteEvent
local Snapshot = Net:WaitForChild("Snapshot") :: RemoteEvent

local CameraRig = require("./camera_rig")
local Controls = require("./controls")
local LeashView = require("./leash_view")
local PairView = require("./pair_view")
local PlacaView = require("./placa_view")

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
local net = NetClient.new(player.UserId, layout, { loop_route = true })
local clock = SimClock.new()

PlacaView.build(layout.solids, workspace)
local rig = CameraRig.new(workspace.CurrentCamera, PLACA_MIDDLE)
Controls.init(player:WaitForChild("PlayerGui"))

Snapshot.OnClientEvent:Connect(function(msg)
	if typeof(msg) == "buffer" then
		NetClient.receive(net, buffer.tostring(msg))
	end
end)

-- One view per pair, rebuilt when the roster changes.
type Views = { pair: PairView.PairView, leash: LeashView.LeashView }
local views: { Views } = {}
local view_ids: { number } = {}
local view_slot = 0
local rope_buf: { vector } = {}

local function sync_views()
	local same = #view_ids == #net.ids and view_slot == net.slot
	for i, id in net.ids do
		same = same and view_ids[i] == id
	end
	if same then
		return
	end
	for _, v in views do
		PairView.destroy(v.pair)
		LeashView.destroy(v.leash)
	end
	table.clear(views)
	local w = net.world :: any
	for i in net.ids do
		views[i] = {
			pair = PairView.new(workspace, COATS[(i - 1) % #COATS + 1]),
			leash = LeashView.new(
				#w.ropes[i].points,
				if i == net.slot then OWN_LEASH else OTHER_LEASH
			),
		}
	end
	view_ids = table.clone(net.ids)
	view_slot = net.slot
end

local bark_pending = false

RunService:BindToRenderStep("LeashParty", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local x, z, plant, bark = Controls.read()
	if bark then
		bark_pending = true
		local own = views[net.slot]
		if own then
			PairView.bark(own.pair)
		end
	end
	for _ = 1, SimClock.advance(clock, dt) do
		local buttons = (if plant then InputFrame.PLANT else 0)
			+ (if bark_pending then InputFrame.BARK else 0)
		bark_pending = false
		NetClient.step(net, InputFrame.make(x, z, buttons))
	end
	local out = NetClient.outbox(net)
	if out then
		Inputs:FireServer(buffer.fromstring(out))
	end
	NetClient.smooth(net, dt)
	local w = net.world
	if w == nil then
		CameraRig.update(rig, PLACA_MIDDLE, PLACA_MIDDLE, dt)
		return
	end
	sync_views()
	for i, v in views do
		if net.barks[i] and i ~= net.slot then
			PairView.bark(v.pair)
		end
		net.barks[i] = false
		local human = w.humans[i]
		local human_at = NetClient.human_at(net, i)
		PairView.update(v.pair, {
			dog_at = NetClient.dog_at(net, i),
			dog_facing = w.dogs[i].facing,
			planted = w.dogs[i].planted,
			human_at = human_at,
			human_facing = human.facing,
			hand = HumanSim.hand(human) + (human_at - human.position),
			tug_state = w.tugs[i].state,
			flung = w.whirls[i].state == WhirlSim.State.FLUNG,
		}, dt)
		LeashView.update(v.leash, NetClient.rope_at(net, i, rope_buf))
	end
	if net.slot > 0 then
		CameraRig.update(
			rig,
			NetClient.dog_at(net, net.slot),
			NetClient.human_at(net, net.slot),
			dt
		)
	else
		CameraRig.update(rig, PLACA_MIDDLE, PLACA_MIDDLE, dt)
	end
end)
