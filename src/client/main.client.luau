--!strict
-- Client entry: the grey-box plaça, offline (BACKLOG item 7). One pair, the
-- whole sim stepped here at 120 Hz from this player's controls, drawn with
-- Studio parts and Beams under a scripted camera. Networking is items 8
-- and 9; until then nothing here talks to the server.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Sim = game:GetService("ReplicatedStorage"):WaitForChild("Sim")
local DogSim = require(Sim:WaitForChild("dog_sim"))
local HumanSim = require(Sim:WaitForChild("human_sim"))
local InputFrame = require(Sim:WaitForChild("input_frame"))
local Layout = require(Sim:WaitForChild("layout"))
local SimClock = require(Sim:WaitForChild("sim_clock"))
local SimWorld = require(Sim:WaitForChild("sim_world"))
local WhirlSim = require(Sim:WaitForChild("whirl_sim"))
local placa_doc = require(Sim:WaitForChild("layouts"):WaitForChild("grey_placa"))

local CameraRig = require("./camera_rig")
local Controls = require("./controls")
local LeashView = require("./leash_view")
local PairView = require("./pair_view")
local PlacaView = require("./placa_view")

local LEASH_COLOR = Color3.fromHex("#e5487a")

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
local world = SimWorld.new(1, layout, { loop_route = true })
local clock = SimClock.new()

PlacaView.build(world.solids, workspace)
local pair = PairView.new(workspace)
local leash = LeashView.new(#world.ropes[1].points, LEASH_COLOR)
local camera = workspace.CurrentCamera
local rig = CameraRig.new(camera, world.dogs[1].position)
Controls.init(player:WaitForChild("PlayerGui"))

local bark_pending = false

RunService:BindToRenderStep("LeashParty", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local x, z, plant, bark = Controls.read()
	if bark then
		bark_pending = true
		PairView.bark(pair)
	end
	for _ = 1, SimClock.advance(clock, dt) do
		local buttons = (if plant then InputFrame.PLANT else 0)
			+ (if bark_pending then InputFrame.BARK else 0)
		bark_pending = false
		SimWorld.step(world, { InputFrame.make(x, z, buttons) })
	end
	local dog = world.dogs[1]
	local human = world.humans[1]
	PairView.update(pair, {
		dog_at = dog.position,
		dog_facing = dog.facing,
		planted = dog.planted,
		human_at = human.position,
		human_facing = human.facing,
		hand = HumanSim.hand(human),
		tug_state = world.tugs[1].state,
		flung = world.whirls[1].state == WhirlSim.State.FLUNG,
	}, dt)
	LeashView.update(leash, world.ropes[1].points)
	CameraRig.update(rig, DogSim.collar(dog), human.position, dt)
end)
