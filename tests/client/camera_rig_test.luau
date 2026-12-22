--!strict
-- The camera on phones (src/client/camera_rig.luau): it starts closer, two
-- fingers put down together zoom it, and playing with two thumbs does not.
local Fake = require("../lib/fake_roblox") :: any
local T = require("../lib/t")

local function start(device: string): (any, any, any)
	local place = Fake.place({ device = device })
	local CameraRig = Fake.load(place, "src/client/camera_rig.luau")
	local Controls = Fake.load(place, "src/client/controls.luau")
	Controls.init(place.player_gui)
	local rig = CameraRig.new(place.workspace.CurrentCamera, place.vector3(20, 0, 20))
	return place, rig, CameraRig
end

local function finger(place: any, x: number, y: number): any
	return {
		UserInputType = Fake.Types.Enum.UserInputType.Touch,
		Position = place.vector3(x, y, 0),
	}
end

T.test("a phone's camera starts closer than a tablet's or a computer's", function()
	local _, phone, CameraRig = start("a06")
	T.near(phone.zoom_want, 0.8, 1e-6, "phone")
	for _, device in { "ipad", "desktop" } do
		local _, rig = start(device)
		T.near(rig.zoom_want, 1, 1e-6, device)
	end
	CameraRig.set_zoom(phone, 1.35)
	T.near(phone.zoom_want, 1.08, 1e-6, "Far, of the phone's own normal")
end)

T.test("two fingers together pinch; buttons and late fingers do not", function()
	local place, rig = start("a06")
	local uis = place.services.UserInputService
	local function pinch(wait: number, processed: boolean): number
		local before = rig.zoom_want
		local a, b = finger(place, 200, 150), finger(place, 300, 150)
		uis.TouchStarted:Fire(a, false)
		if wait > 0 then
			Fake.run(place, wait)
		end
		uis.TouchStarted:Fire(b, processed)
		b.Position = place.vector3(325, 150, 0)
		uis.TouchMoved:Fire(b, processed)
		uis.TouchEnded:Fire(a, false)
		uis.TouchEnded:Fire(b, processed)
		return rig.zoom_want / before
	end
	T.near(pinch(0.05, false), 0.8, 1e-3, "fingers a quarter further apart")
	T.near(pinch(0.05, true), 1, 1e-6, "the second on a button")
	T.near(pinch(1, false), 1, 1e-6, "a thumb steering, another tapping later")
	for _ = 1, 9 do
		pinch(0, false)
	end
	T.near(rig.zoom_want, 0.62, 1e-6, "no closer than the closest")
end)

return T
