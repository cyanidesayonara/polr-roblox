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
	dog_fur: { BasePart },
	dog_head: BasePart,
	dog_legs: { { part: BasePart, hip: Vector3, phase: number } },
	dog_ears: { { part: BasePart, offset: CFrame } },
	dog_tail: BasePart,
	human: { Piece },
	human_head: BasePart,
	human_legs: { { part: BasePart, hip: Vector3, sign: number } },
	human_arm_l: BasePart,
	human_phone: BasePart,
	hand: BasePart,
	dog_bubble: TextLabel,
	human_bubble: TextLabel,
	name_label: TextLabel,
	bark_left: number,
	saying: string,
	bandana: BasePart, -- shows on the dog who is it
	glow: BasePart, -- shows round a pair that cannot be tagged
	clock: number,
	dog_phase: number,
	human_phase: number,
	last_dog: Vector3?,
	last_human: Vector3?,
	was_planted: boolean,
	dust: ParticleEmitter,
	burst_fx: ParticleEmitter,
	whoosh: ParticleEmitter,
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

local function emitter(
	parent: Instance,
	name: string,
	color: Color3,
	size_start: number,
	speed: NumberRange,
	lifetime: NumberRange
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size_start),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Speed = speed
	e.Lifetime = lifetime
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = parent
	return e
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
	local dog_ear_l = part(folder, "dog_ear_l", NAVY, Vector3.new(0.07, 0.16, 0.1))
	local dog_ear_r = part(folder, "dog_ear_r", NAVY, Vector3.new(0.07, 0.16, 0.1))
	local dog_tail = part(folder, "dog_tail", fur, Vector3.new(0.06, 0.06, 0.26))
	local dog_body = part(folder, "dog_body", fur, Vector3.new(0.36, 0.3, 0.62))
	local dog = {
		{
			part = dog_body,
			offset = CFrame.new(0, 0.32, 0),
		},
		{ part = dog_head, offset = CFrame.new(0, 0.5, -0.36) },
		{
			part = part(folder, "dog_nose", NAVY, Vector3.new(0.1, 0.08, 0.06)),
			offset = CFrame.new(0, 0.48, -0.53),
		},
	}
	local dog_ears = {
		{ part = dog_ear_l, offset = CFrame.new(-0.13, 0.66, -0.34) },
		{ part = dog_ear_r, offset = CFrame.new(0.13, 0.66, -0.34) },
	}
	-- Four separate legs with diagonal trot phases (FL/BR together, FR/BL opposite).
	local dog_legs = {
		{
			part = part(folder, "dog_leg_fl", DEEP, Vector3.new(0.09, 0.22, 0.09)),
			hip = Vector3.new(-0.12, 0.22, -0.2),
			phase = 0,
		},
		{
			part = part(folder, "dog_leg_fr", DEEP, Vector3.new(0.09, 0.22, 0.09)),
			hip = Vector3.new(0.12, 0.22, -0.2),
			phase = math.pi,
		},
		{
			part = part(folder, "dog_leg_bl", DEEP, Vector3.new(0.09, 0.22, 0.09)),
			hip = Vector3.new(-0.12, 0.22, 0.2),
			phase = math.pi,
		},
		{
			part = part(folder, "dog_leg_br", DEEP, Vector3.new(0.09, 0.22, 0.09)),
			hip = Vector3.new(0.12, 0.22, 0.2),
			phase = 0,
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
	local human_phone = part(folder, "human_phone", NAVY, Vector3.new(0.1, 0.16, 0.03))
	local human_arm_l = part(folder, "human_arm_l", TURQUOISE, Vector3.new(0.13, 0.52, 0.13))
	local human_torso = part(folder, "human_torso", TURQUOISE, Vector3.new(0.48, 0.6, 0.28))
	local human = {
		{
			part = human_torso,
			offset = CFrame.new(0, 1.15, 0),
		},
		{
			part = part(folder, "human_arm_r", TURQUOISE, Vector3.new(0.13, 0.46, 0.13)),
			offset = CFrame.new(0.28, 1.24, -0.14) * CFrame.Angles(math.rad(45), 0, 0),
		},
		{ part = head, offset = CFrame.new(0, 1.62, 0) },
	}
	local human_legs = {
		{
			part = part(folder, "human_leg_l", DEEP, Vector3.new(0.15, 0.84, 0.18)),
			hip = Vector3.new(-0.11, 0.84, 0),
			sign = 1,
		},
		{
			part = part(folder, "human_leg_r", DEEP, Vector3.new(0.15, 0.84, 0.18)),
			hip = Vector3.new(0.11, 0.84, 0),
			sign = -1,
		},
	}
	local hand =
		part(folder, "human_hand", CREAM, Vector3.new(0.12, 0.12, 0.12), Enum.PartType.Ball)
	local dust = emitter(
		dog_body,
		"dust",
		CREAM,
		0.22,
		NumberRange.new(0.6, 1.6),
		NumberRange.new(0.25, 0.45)
	)
	local burst_fx = emitter(
		dog_body,
		"burst",
		SAFFRON,
		0.32,
		NumberRange.new(2.5, 5.5),
		NumberRange.new(0.35, 0.6)
	)
	local whoosh = emitter(
		human_torso,
		"whoosh",
		TURQUOISE,
		0.28,
		NumberRange.new(1.0, 2.5),
		NumberRange.new(0.25, 0.45)
	)
	local human_bubble, name_label = human_overhead(head, display_name or "")
	folder.Parent = parent
	return {
		folder = folder,
		dog = dog,
		dog_fur = { dog_body, dog_head, dog_tail },
		dog_head = dog_head,
		dog_legs = dog_legs,
		dog_ears = dog_ears,
		dog_tail = dog_tail,
		human = human,
		human_head = head,
		human_legs = human_legs,
		human_arm_l = human_arm_l,
		human_phone = human_phone,
		hand = hand,
		dog_bubble = bubble(dog_head, 1.0),
		human_bubble = human_bubble,
		name_label = name_label,
		bark_left = 0,
		saying = "",
		bandana = bandana,
		glow = glow,
		clock = 0,
		dog_phase = 0,
		human_phase = 0,
		last_dog = nil,
		last_human = nil,
		was_planted = false,
		dust = dust,
		burst_fx = burst_fx,
		whoosh = whoosh,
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

local function flat_step(prev: Vector3?, now: Vector3, dt: number): number
	if prev == nil or dt <= 1e-4 then
		return 0
	end
	local d = now - prev
	return math.min(10, Vector3.new(d.X, 0, d.Z).Magnitude / dt)
end

function PairView.update(view: PairView, pose: Pose, dt: number)
	view.clock += dt
	local dog_speed = flat_step(view.last_dog, pose.dog_at, dt)
	local human_speed = flat_step(view.last_human, pose.human_at, dt)
	view.last_dog = pose.dog_at
	view.last_human = pose.human_at

	local dog_run = if pose.planted then 0 else math.clamp(dog_speed / 4.5, 0, 1)
	view.dog_phase += dt * (4 + 14 * dog_run)
	local dog_bob = math.abs(math.sin(view.dog_phase)) * 0.035 * dog_run

	local dog_cf = frame(pose.dog_at, pose.dog_facing) * CFrame.new(0, dog_bob, 0)
	if pose.planted then
		-- Squat: rear down, chest up, braced.
		dog_cf *= CFrame.new(0, -0.08, 0) * CFrame.Angles(math.rad(14), 0, 0)
	end
	for _, piece in view.dog do
		piece.part.CFrame = dog_cf * piece.offset
	end
	for _, leg in view.dog_legs do
		local swing = math.sin(view.dog_phase + leg.phase) * math.rad(34) * dog_run
		leg.part.CFrame = dog_cf
			* CFrame.new(leg.hip)
			* CFrame.Angles(swing, 0, 0)
			* CFrame.new(0, -0.11, 0)
	end
	local ear_bounce = math.sin(view.dog_phase * 2) * math.rad(12) * dog_run
	for _, ear in view.dog_ears do
		ear.part.CFrame = dog_cf * ear.offset * CFrame.Angles(ear_bounce, 0, 0)
	end
	local wag_speed = if dog_run > 0.1 then 16 else 8
	local wag = math.sin(view.clock * wag_speed) * math.rad(24)
	view.dog_tail.CFrame = dog_cf
		* CFrame.new(0, 0.45, 0.33)
		* CFrame.Angles(math.rad(35), wag, 0)
		* CFrame.new(0, 0, 0.08)

	local human_walk = if pose.flung or pose.stopped then 0 else math.clamp(human_speed / 1.4, 0, 1)
	view.human_phase += dt * (3 + 7 * human_walk)
	local human_bob = math.abs(math.sin(view.human_phase)) * 0.025 * human_walk
	local human_cf = frame(pose.human_at, pose.human_facing) * CFrame.new(0, human_bob, 0)
	if pose.flung then
		human_cf *= CFrame.Angles(math.rad(-14), 0, 0)
	end
	for _, piece in view.human do
		piece.part.CFrame = human_cf * piece.offset
	end
	for _, leg in view.human_legs do
		local swing = math.sin(view.human_phase) * leg.sign * math.rad(24) * human_walk
		leg.part.CFrame = human_cf
			* CFrame.new(leg.hip)
			* CFrame.Angles(swing, 0, 0)
			* CFrame.new(0, -0.42, 0)
	end
	local arm_swing = -math.sin(view.human_phase) * math.rad(20) * human_walk
	view.human_arm_l.CFrame = human_cf
		* CFrame.new(-0.3, 1.38, 0)
		* CFrame.Angles(arm_swing, 0, 0)
		* CFrame.new(0, -0.24, 0)
	local phone_pitch = if pose.stopped or pose.flung then math.rad(-5) else math.rad(-30)
	view.human_phone.CFrame = human_cf
		* CFrame.new(0.18, 1.4, -0.28)
		* CFrame.Angles(phone_pitch, 0, 0)

	view.hand.CFrame = CFrame.new(pose.hand)
	-- Tactile dust while sprinting, brake puff on plant, whoosh trail while flung.
	view.dust.Rate = if dog_run > 0.6 then 12 else 0
	if pose.planted and not view.was_planted then
		view.dust:Emit(6)
	end
	view.was_planted = pose.planted
	view.whoosh.Rate = if pose.flung then 18 else 0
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
	PairView.burst(view, CREAM, 6)
end

-- Emits a short particle burst on the dog in color (tags, fetch scores, barks).
function PairView.burst(view: PairView, color: Color3, count: number)
	view.burst_fx.Color = ColorSequence.new(color)
	view.burst_fx:Emit(count)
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

function PairView.set_coat(view: PairView, color: Color3)
	for _, p in view.dog_fur do
		p.Color = color
	end
end

-- Tag's marks: the bandana on the dog who is it, a glow under a pair that
-- cannot be tagged.
function PairView.mark(view: PairView, it: boolean, safe: boolean)
	view.bandana.Transparency = if it then 0 else 1
	view.glow.Transparency = if safe then 0.55 else 1
end

return PairView
