--!strict
-- The scripted camera: high and three-quarter, looking north over the pair
-- from the south, never turning, so the stick's up is always north on the
-- screen. It eases toward a point between the dog and her human, nearer
-- the dog. A phone starts closer, so Millie reads on its small screen. The
-- wheel zooms, and so do two fingers put down together: a thumb on the
-- stick and one on a button is play, never a pinch.
local UserInputService = game:GetService("UserInputService")

local Controls = require("./controls")

local CameraRig = {}

local OFFSET = Vector3.new(0, 13, 10) -- studs from the focus: up and south
local FOV = 50
local EASE = 5 -- 1/s
local DOG_SHARE = 0.6
local ZOOM_MIN = 0.62
local ZOOM_MAX = 1.55
local ZOOM_STEP = 0.1
local ZOOM_EASE = 8 -- 1/s
local PHONE_ZOOM = 0.8 -- "Normal" on a phone, of the distance on a computer
local PHONE_HEIGHT = 500 -- px: a touch screen this short is a phone
local PINCH_TOGETHER = 0.25 -- s: two fingers down this close may pinch
local PINCH_MIN = 40 -- px apart, at least, so a pinch has a scale
-- Gentle pullback when the pair stretches past a full 5 m leash (e.g. a fling).
local SPREAD_START = 4.5 -- m
local SPREAD_GAIN = 0.04 -- extra zoom per meter past SPREAD_START
local SPREAD_MAX = 0.25

export type CameraRig = {
	camera: Camera,
	focus: Vector3,
	zoom: number,
	zoom_want: number,
	normal: number, -- the zoom the menu's "Normal" stands for here
}

local function flat(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function pinching(rig: CameraRig)
	local fingers: { InputObject } = {}
	local down_at = 0
	local apart, zoom = 0, 1 -- when the pinch began; apart 0 is no pinch
	UserInputService.TouchStarted:Connect(function(input, processed)
		-- Buttons and menus keep their fingers.
		if processed or #fingers >= 2 then
			return
		end
		table.insert(fingers, input)
		if #fingers == 2 and time() - down_at <= PINCH_TOGETHER then
			apart = math.max((flat(fingers[1]) - flat(fingers[2])).Magnitude, PINCH_MIN)
			zoom = rig.zoom_want
			Controls.hold_stick(true)
		end
		down_at = time()
	end)
	UserInputService.TouchMoved:Connect(function(input)
		if apart > 0 and table.find(fingers, input) then
			local now = math.max((flat(fingers[1]) - flat(fingers[2])).Magnitude, PINCH_MIN)
			rig.zoom_want = math.clamp(zoom * apart / now, ZOOM_MIN, ZOOM_MAX)
		end
	end)
	UserInputService.TouchEnded:Connect(function(input)
		local i = table.find(fingers, input)
		if i then
			table.remove(fingers, i)
			if apart > 0 then
				apart = 0
				Controls.hold_stick(false)
			end
		end
	end)
end

function CameraRig.new(camera: Camera, start: Vector3): CameraRig
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	local tall = camera.ViewportSize.Y
	local phone = UserInputService.TouchEnabled and tall > 1 and tall < PHONE_HEIGHT
	local normal = if phone then PHONE_ZOOM else 1
	local rig: CameraRig = {
		camera = camera,
		focus = start,
		zoom = normal,
		zoom_want = normal,
		normal = normal,
	}
	UserInputService.InputChanged:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
			rig.zoom_want =
				math.clamp(rig.zoom_want - input.Position.Z * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
		end
	end)
	pinching(rig)
	return rig
end

-- The menu's Camera choice: scale of this device's normal distance.
function CameraRig.set_zoom(rig: CameraRig, scale: number)
	rig.zoom_want = math.clamp(rig.normal * scale, ZOOM_MIN, ZOOM_MAX)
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
