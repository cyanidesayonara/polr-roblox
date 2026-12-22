--!strict
-- A small picture of a dog (src/client/breeds.luau) for the menu: her own
-- parts, standing, in a ViewportFrame, turned three quarters to the front.
-- One not yet earned shows dimmed.
local Breeds = require("./breeds")
local PairView = require("./pair_view")

local DogPortrait = {}

-- Where the camera stands, looks and how wide, so the tallest dog's ears
-- and the lowest dog's toes are both in the picture.
local EYE = Vector3.new(-1.5, 0.85, -2.3)
local LOOK = Vector3.new(0, 0.57, -0.1)
local FOV = 26
local DIM = Color3.fromHex("#59607a") -- over one not yet earned
local LIGHT = Vector3.new(0.5, -0.8, 0.6)
local WAG = 0.35 -- rad, how far to the side her tail stands

function DogPortrait.new(parent: Instance, breed: string, known: boolean): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "Portrait"
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromHex("#b9b6c4")
	view.LightColor = Color3.fromHex("#fff1d6")
	view.LightDirection = LIGHT
	if not known then
		view.ImageColor3 = DIM
	end
	local folder = Instance.new("Folder")
	folder.Parent = view
	local dog = Breeds.build(breed, nil)
	local lists = { dog.body, dog.head }
	for _, ear in dog.ears do
		table.insert(lists, ear.pieces)
	end
	for _, list in lists do
		for _, p in list do
			local on = PairView.piece_on(folder, p)
			on.part.CFrame = on.offset
		end
	end
	for _, hip in dog.hips do
		for _, p in { dog.leg, dog.toe } do
			local on = PairView.piece_on(folder, p)
			on.part.CFrame = CFrame.new(hip.x, hip.y, hip.z) * on.offset
		end
	end
	local at = CFrame.new(dog.tail_root.x, dog.tail_root.y, dog.tail_root.z)
		* CFrame.Angles(-dog.tail_lift, WAG, 0)
	for _, t in dog.tail do
		at *= CFrame.Angles(-t.curl, 0, 0)
		PairView.piece_on(folder, t.piece).part.CFrame = at * CFrame.new(0, 0, t.long / 2)
		at *= CFrame.new(0, 0, t.long)
	end
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.lookAt(EYE, LOOK)
	camera.FieldOfView = FOV
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

return DogPortrait
