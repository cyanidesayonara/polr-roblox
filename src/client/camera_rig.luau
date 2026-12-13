--!strict
-- The scripted camera: high and three-quarter, looking north over the pair
-- from the south, never turning, so the stick's up is always north on the
-- screen. It eases toward a point between the dog and her human, nearer
-- the dog.
local UserInputService = game:GetService("UserInputService")

local CameraRig = {}

local OFFSET = Vector3.new(0, 13, 10) -- studs from the focus: up and south
local FOV = 50
local EASE = 5 -- 1/s
local DOG_SHARE = 0.6
local ZOOM_MIN = 0.72
local ZOOM_MAX = 1.55
local ZOOM_STEP = 0.1
local ZOOM_EASE = 8 -- 1/s
-- Gentle pullback when the pair stretches past a full 5 m leash (e.g. a fling).
local SPREAD_START = 4.5 -- m
local SPREAD_GAIN = 0.04 -- extra zoom per meter past SPREAD_START
local SPREAD_MAX = 0.25

export type CameraRig = {
	camera: Camera,
	focus: Vector3,
	zoom: number,
	zoom_want: number,
}

function CameraRig.new(camera: Camera, start: Vector3): CameraRig
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	local rig: CameraRig = {
		camera = camera,
		focus = start,
		zoom = 1,
		zoom_want = 1,
	}
	UserInputService.InputChanged:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
			rig.zoom_want =
				math.clamp(rig.zoom_want - input.Position.Z * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
		end
	end)
	return rig
end

function CameraRig.update(rig: CameraRig, dog: Vector3, human: Vector3, dt: number)
	local want = dog * DOG_SHARE + human * (1 - DOG_SHARE)
	want = Vector3.new(want.X, 0, want.Z)
	rig.focus = rig.focus:Lerp(want, 1 - math.exp(-EASE * dt))
	local spread = Vector3.new(dog.X - human.X, 0, dog.Z - human.Z).Magnitude
	local extra = math.clamp((spread - SPREAD_START) * SPREAD_GAIN, 0, SPREAD_MAX)
	local target_zoom = rig.zoom_want + extra
	rig.zoom += (target_zoom - rig.zoom) * (1 - math.exp(-ZOOM_EASE * dt))
	rig.camera.CameraType = Enum.CameraType.Scriptable
	rig.camera.CFrame = CFrame.lookAt(rig.focus + OFFSET * rig.zoom, rig.focus)
end

return CameraRig
