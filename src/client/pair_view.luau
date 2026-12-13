--!strict
-- A dog and her human as a handful of Studio parts, posed each frame from
-- the sim: the dog low and saffron, squatting when she plants; the human
-- tall, eyes on the phone, the leash hand where the sim holds it. Bubbles
-- over their heads say what the leash conversation is doing.
local PairView = {}

local SAFFRON = Color3.fromHex("#ffb020")
local NAVY = Color3.fromHex("#14203d")
local DEEP = Color3.fromHex("#0b1430")
local TURQUOISE = Color3.fromHex("#1fc9b7")
local CREAM = Color3.fromHex("#fff1d6")
local INK = Color3.fromHex("#f4f1ea")
local MAGENTA = Color3.fromHex("#e5487a")

type Piece = { part: BasePart, offset: CFrame }

export type PairView = {
	folder: Folder,
	dog: { Piece },
	dog_head: BasePart,
	human: { Piece },
	human_head: BasePart,
	hand: BasePart,
	dog_bubble: TextLabel,
	human_bubble: TextLabel,
	name_label: TextLabel,
	bark_left: number,
	saying: string,
	bandana: BasePart, -- shows on the dog who is it
	glow: BasePart, -- shows round a pair that cannot be tagged
}

local function part(
	folder: Instance,
	name: string,
	color: Color3,
	size: Vector3,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Parent = folder
	return p
end

local function bubble(head: BasePart, height: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110, 44)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = INK
	label.TextColor3 = NAVY
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = label
	label.Parent = gui
	gui.Parent = head
	return label
end

-- Single BillboardGui over the human's head stacking the speech bubble above
-- the display name so they never overlap or Z-fight at high camera angles.
local function human_overhead(head: BasePart, text: string): (TextLabel, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 70)
	-- Bottom-anchor the billboard above the head so the name tag clears the
	-- skull cleanly at every camera distance.
	gui.StudsOffset = Vector3.new(0, 0.55, 0)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.Adornee = head

	local speech = Instance.new("TextLabel")
	speech.Size = UDim2.fromOffset(110, 40)
	speech.Position = UDim2.fromOffset(5, 0)
	speech.ZIndex = 2
	speech.BackgroundColor3 = INK
	speech.TextColor3 = NAVY
	speech.Font = Enum.Font.GothamBold
	speech.TextScaled = true
	speech.Visible = false
	local speech_corner = Instance.new("UICorner")
	speech_corner.CornerRadius = UDim.new(0.4, 0)
	speech_corner.Parent = speech
	speech.Parent = gui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(120, 22)
	label.Position = UDim2.fromOffset(0, 46)
	label.ZIndex = 1
	label.BackgroundColor3 = DEEP
	label.BackgroundTransparency = 0.45
	label.TextColor3 = INK
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 13
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = text
	label.Visible = #text > 0
	local name_corner = Instance.new("UICorner")
	name_corner.CornerRadius = UDim.new(0.4, 0)
	name_corner.Parent = label
	label.Parent = gui

	gui.Parent = head
	return speech, label
end

-- A pose: the frame at the feet, facing along facing on the ground plane.
local function frame(at: Vector3, facing: Vector3): CFrame
	local f = Vector3.new(facing.X, 0, facing.Z)
	if f.Magnitude < 1e-4 then
		return CFrame.new(at)
	end
	return CFrame.lookAt(at, at + f)
end

function PairView.new(parent: Instance, coat: Color3?, display_name: string?): PairView
	local folder = Instance.new("Folder")
	folder.Name = "Pair"
	-- Offsets from the feet; -z is forward (CFrame.lookAt's look vector).
	local fur = coat or SAFFRON
	local dog_head = part(folder, "dog_head", fur, Vector3.new(0.3, 0.28, 0.3))
	local dog = {
		{
			part = part(folder, "dog_body", fur, Vector3.new(0.36, 0.3, 0.62)),
			offset = CFrame.new(0, 0.32, 0),
		},
		{ part = dog_head, offset = CFrame.new(0, 0.5, -0.36) },
		{
			part = part(folder, "dog_nose", NAVY, Vector3.new(0.1, 0.08, 0.06)),
			offset = CFrame.new(0, 0.48, -0.53),
		},
		{
			part = part(folder, "dog_ear_l", NAVY, Vector3.new(0.07, 0.16, 0.1)),
			offset = CFrame.new(-0.13, 0.66, -0.34),
		},
		{
			part = part(folder, "dog_ear_r", NAVY, Vector3.new(0.07, 0.16, 0.1)),
			offset = CFrame.new(0.13, 0.66, -0.34),
		},
		{
			part = part(folder, "dog_tail", fur, Vector3.new(0.06, 0.06, 0.26)),
			offset = CFrame.new(0, 0.45, 0.38) * CFrame.Angles(math.rad(35), 0, 0),
		},
		{
			part = part(folder, "dog_legs", DEEP, Vector3.new(0.3, 0.18, 0.5)),
			offset = CFrame.new(0, 0.09, 0),
		},
	}
	local bandana = part(folder, "dog_bandana", MAGENTA, Vector3.new(0.4, 0.1, 0.22))
	bandana.Transparency = 1
	table.insert(dog, { part = bandana, offset = CFrame.new(0, 0.46, -0.2) })
	local glow =
		part(folder, "dog_glow", CREAM, Vector3.new(0.04, 1.2, 1.2), Enum.PartType.Cylinder)
	glow.Material = Enum.Material.Neon
	glow.Transparency = 1
	table.insert(
		dog,
		{ part = glow, offset = CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.pi / 2) }
	)
	local head =
		part(folder, "human_head", CREAM, Vector3.new(0.32, 0.32, 0.32), Enum.PartType.Ball)
	local human = {
		{
			part = part(folder, "human_legs", DEEP, Vector3.new(0.36, 0.85, 0.24)),
			offset = CFrame.new(0, 0.425, 0),
		},
		{
			part = part(folder, "human_torso", TURQUOISE, Vector3.new(0.48, 0.6, 0.28)),
			offset = CFrame.new(0, 1.15, 0),
		},
		{ part = head, offset = CFrame.new(0, 1.62, 0) },
		-- Eyes on the phone.
		{
			part = part(folder, "human_phone", NAVY, Vector3.new(0.1, 0.16, 0.03)),
			offset = CFrame.new(0.06, 1.42, -0.26) * CFrame.Angles(math.rad(-30), 0, 0),
		},
	}
	local hand =
		part(folder, "human_hand", CREAM, Vector3.new(0.12, 0.12, 0.12), Enum.PartType.Ball)
	local human_bubble, name_label = human_overhead(head, display_name or "")
	folder.Parent = parent
	return {
		folder = folder,
		dog = dog,
		dog_head = dog_head,
		human = human,
		human_head = head,
		hand = hand,
		dog_bubble = bubble(dog_head, 1.0),
		human_bubble = human_bubble,
		name_label = name_label,
		bark_left = 0,
		saying = "",
		bandana = bandana,
		glow = glow,
	}
end

-- What the human says while the leash conversation runs (TugSim.Conv) and
-- when flung (WhirlSim.State.FLUNG).
local SAYS = { [1] = "Hm?", [2] = "Hey!", [3] = "Heel!" }

export type Pose = {
	dog_at: Vector3,
	dog_facing: Vector3,
	planted: boolean,
	human_at: Vector3,
	human_facing: Vector3,
	hand: Vector3,
	tug_state: number,
	flung: boolean,
	stopped: boolean?,
}

function PairView.update(view: PairView, pose: Pose, dt: number)
	local dog_cf = frame(pose.dog_at, pose.dog_facing)
	if pose.planted then
		-- Squat: rear down, chest up, braced.
		dog_cf *= CFrame.new(0, -0.08, 0) * CFrame.Angles(math.rad(14), 0, 0)
	end
	for _, piece in view.dog do
		piece.part.CFrame = dog_cf * piece.offset
	end
	local human_cf = frame(pose.human_at, pose.human_facing)
	for _, piece in view.human do
		piece.part.CFrame = human_cf * piece.offset
	end
	view.hand.CFrame = CFrame.new(pose.hand)
	view.bark_left = math.max(0, view.bark_left - dt)
	view.dog_bubble.Text = view.saying
	view.dog_bubble.Visible = view.bark_left > 0
	local says = if pose.flung
		then "Whoa!"
		elseif SAYS[pose.tug_state] then SAYS[pose.tug_state]
		elseif pose.stopped then "Huh?"
		else nil
	view.human_bubble.Visible = says ~= nil
	view.human_bubble.Text = says or ""
end

function PairView.destroy(view: PairView)
	view.folder:Destroy()
end

function PairView.bark(view: PairView)
	PairView.say(view, "Woof!", 0.7)
end

-- A few words over the dog for a moment.
function PairView.say(view: PairView, text: string, seconds: number)
	view.saying = text
	view.bark_left = seconds
end

function PairView.set_name(view: PairView, text: string)
	view.name_label.Text = text
	view.name_label.Visible = #text > 0
end

-- Tag's marks: the bandana on the dog who is it, a glow under a pair that
-- cannot be tagged.
function PairView.mark(view: PairView, it: boolean, safe: boolean)
	view.bandana.Transparency = if it then 0 else 1
	view.glow.Transparency = if safe then 0.55 else 1
end

return PairView
