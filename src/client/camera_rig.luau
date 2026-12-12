--!strict
-- The scripted camera: high and three-quarter, looking north over the pair
-- from the south, never turning, so the stick's up is always north on the
-- screen. It eases toward a point between the dog and her human, nearer
-- the dog.
local CameraRig = {}

local OFFSET = Vector3.new(0, 13, 10) -- studs from the focus: up and south
local FOV = 50
local EASE = 5 -- 1/s
local DOG_SHARE = 0.6

export type CameraRig = { camera: Camera, focus: Vector3 }

function CameraRig.new(camera: Camera, start: Vector3): CameraRig
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	return { camera = camera, focus = start }
end

function CameraRig.update(rig: CameraRig, dog: Vector3, human: Vector3, dt: number)
	local want = dog * DOG_SHARE + human * (1 - DOG_SHARE)
	want = Vector3.new(want.X, 0, want.Z)
	rig.focus = rig.focus:Lerp(want, 1 - math.exp(-EASE * dt))
	rig.camera.CameraType = Enum.CameraType.Scriptable
	rig.camera.CFrame = CFrame.lookAt(rig.focus + OFFSET, rig.focus)
end

return CameraRig
