--!strict
-- A dog and her human as a handful of Studio parts, posed each frame from
-- the sim. The dog is Millie (docs/SERIES.md): black, ears set high and
-- folded forward, a grey muzzle and grizzled crown, a white blaze and white
-- toes, and her collar with its yellow tag, in the pair's color; she
-- squats when she plants. The human is the series' default "him" (brown
-- hair, blue shirt, slate trousers, off-white sneakers), eyes on the
-- phone, the leash reel where the sim holds it. Bubbles over their heads
-- say what the leash conversation is doing.
local WinterWear = require("./winter_wear")

local UiKit = require("./ui_kit")

local PairView = {}

local SAFFRON = Color3.fromHex("#ffb020")
-- Millie (docs/SERIES.md).
local FUR = Color3.fromHex("#242124")
local UNDER = Color3.fromHex("#171517")
local MUZZLE = Color3.fromHex("#9e9994")
local GRIZZLE = Color3.fromHex("#bdb8b1")
local FACE = Color3.fromHex("#6e665e") -- grey-brown
local WHITE = Color3.fromHex("#f4f1ea")
local EYE = Color3.fromHex("#120f10")
local TAG = Color3.fromHex("#f2c230")
-- Her collar's own red, the default for a pair's collar and leash.
local COLLAR = Color3.fromHex("#b82924")
-- Your human, the default him.
local SKIN = Color3.fromHex("#e9bf98")
local HAIR = Color3.fromHex("#6b4026")
local SHIRT = Color3.fromHex("#3d73c7")
local TROUSERS = Color3.fromHex("#40455c")
local SNEAKERS = Color3.fromHex("#f2ede0")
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
	collar: { BasePart }, -- the collar's parts, in the pair's color
	dog_head: BasePart,
	dog_legs: { { part: BasePart, toe: BasePart, hip: Vector3, phase: number } },
	dog_ears: { { part: BasePart, offset: CFrame } },
	dog_tail: BasePart,
	human: { Piece },
	human_head: BasePart,
	human_legs: { { part: BasePart, shoe: BasePart, hip: Vector3, sign: number } },
	human_arm_l: BasePart,
	human_phone: BasePart,
	hand: BasePart,
	dog_bubble: TextLabel,
	human_bubble: TextLabel,
	name_label: TextLabel,
	bark_left: number,
	saying: string,
	bandana: BasePart, -- shows on the dog who is it, and in a team's color
	shirt: { BasePart }, -- the human's shirt, in a team's color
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

-- Speech is as big as it fits, up to this: a two-letter word filled its
-- bubble at 40 px and hid the play.
local SPEECH_PX = 26
local NAME_PX, NAME_LEAST = 13, 10

local function speech_size(label: TextLabel, k: number)
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = math.floor(SPEECH_PX * k)
	fit.Parent = label
end

local function bubble(head: BasePart, height: number): TextLabel
	local k = UiKit.tag_scale()
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110 * k, 36 * k)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = INK
	label.TextColor3 = NAVY
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	speech_size(label, k)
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
	local k = UiKit.tag_scale()
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120 * k, 64 * k)
	-- Bottom-anchor the billboard above the head so the name tag clears the
	-- skull cleanly at every camera distance.
	gui.StudsOffset = Vector3.new(0, 0.55, 0)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.Adornee = head

	local speech = Instance.new("TextLabel")
	speech.Size = UDim2.fromOffset(110 * k, 36 * k)
	speech.Position = UDim2.fromOffset(5 * k, 0)
	speech.ZIndex = 2
	speech.BackgroundColor3 = INK
	speech.TextColor3 = NAVY
	speech.Font = Enum.Font.GothamBold
	speech.TextScaled = true
	speech_size(speech, k)
	speech.Visible = false
	local speech_corner = Instance.new("UICorner")
	speech_corner.CornerRadius = UDim.new(0.4, 0)
	speech_corner.Parent = speech
	speech.Parent = gui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(120 * k, 22 * k)
	label.Position = UDim2.fromOffset(0, 40 * k)
	label.ZIndex = 1
	label.BackgroundColor3 = DEEP
	label.BackgroundTransparency = 0.45
	label.TextColor3 = INK
	label.Font = Enum.Font.GothamMedium
	label.TextSize = math.max(NAME_LEAST, math.floor(NAME_PX * k))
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

-- Pure pieces (WinterWear) as parts posed with the figure they belong to.
local function wear_on(folder: Folder, list: { Piece }, pieces: { any })
	for _, w in pieces do
		local p = part(
			folder,
			w.name,
			Color3.fromHex(w.color),
			Vector3.new(w.size.x, w.size.y, w.size.z),
			if w.shape == "ball" then Enum.PartType.Ball else Enum.PartType.Block
		)
		if w.material then
			p.Material = (Enum.Material :: any)[w.material]
		end
		local rot = w.rot or vector.zero
		table.insert(list, {
			part = p,
			offset = CFrame.new(w.at.x, w.at.y, w.at.z)
				* CFrame.fromEulerAnglesYXZ(rot.x, rot.y, rot.z),
		})
	end
end

-- wear: the pair's winter clothes while the Christmas lights are up.
function PairView.new(
	parent: Instance,
	collar: Color3?,
	display_name: string?,
	wear: WinterWear.Wear?
): PairView
	local folder = Instance.new("Folder")
	folder.Name = "Pair"
	local tint = collar or COLLAR
	-- Offsets from the feet; -z is forward (CFrame.lookAt's look vector).
	local dog_head = part(folder, "dog_head", FUR, Vector3.new(0.26, 0.26, 0.3))
	local dog_tail = part(folder, "dog_tail", FUR, Vector3.new(0.06, 0.06, 0.26))
	local dog_body = part(folder, "dog_body", FUR, Vector3.new(0.34, 0.28, 0.62))
	-- Wider than her body, so it shows round her neck from every side.
	local collar_band = part(folder, "dog_collar", tint, Vector3.new(0.37, 0.08, 0.12))
	local dog = {
		{ part = dog_body, offset = CFrame.new(0, 0.34, 0) },
		{
			part = part(folder, "dog_belly", UNDER, Vector3.new(0.28, 0.04, 0.5)),
			offset = CFrame.new(0, 0.2, 0),
		},
		{
			part = part(folder, "dog_blaze", WHITE, Vector3.new(0.14, 0.14, 0.03)),
			offset = CFrame.new(0, 0.3, -0.31),
		},
		{ part = dog_head, offset = CFrame.new(0, 0.52, -0.36) },
		{
			part = part(folder, "dog_face", FACE, Vector3.new(0.22, 0.1, 0.04)),
			offset = CFrame.new(0, 0.5, -0.5),
		},
		{
			part = part(folder, "dog_crown", GRIZZLE, Vector3.new(0.2, 0.03, 0.2)),
			offset = CFrame.new(0, 0.66, -0.37),
		},
		{
			part = part(folder, "dog_muzzle", MUZZLE, Vector3.new(0.15, 0.13, 0.16)),
			offset = CFrame.new(0, 0.46, -0.57),
		},
		{
			part = part(folder, "dog_beard", MUZZLE, Vector3.new(0.12, 0.06, 0.1)),
			offset = CFrame.new(0, 0.38, -0.58),
		},
		{
			part = part(folder, "dog_nose", EYE, Vector3.new(0.08, 0.06, 0.04)),
			offset = CFrame.new(0, 0.5, -0.66),
		},
		{ part = collar_band, offset = CFrame.new(0, 0.47, -0.25) },
		{
			part = part(folder, "dog_tag", TAG, Vector3.new(0.07, 0.07, 0.07), Enum.PartType.Ball),
			offset = CFrame.new(0, 0.42, -0.34),
		},
	}
	-- Big round eyes with a catchlight, from above and from behind too.
	for _, side in { -1, 1 } do
		table.insert(dog, {
			part = part(folder, "dog_eye", EYE, Vector3.new(0.07, 0.07, 0.07), Enum.PartType.Ball),
			offset = CFrame.new(side * 0.075, 0.56, -0.5),
		})
		table.insert(dog, {
			part = part(
				folder,
				"dog_catchlight",
				WHITE,
				Vector3.new(0.025, 0.025, 0.025),
				Enum.PartType.Ball
			),
			offset = CFrame.new(side * 0.085, 0.575, -0.53),
		})
	end
	-- Ears set high and folded over, the tips falling forward.
	local dog_ears = {}
	for _, side in { -1, 1 } do
		table.insert(dog_ears, {
			part = part(folder, "dog_ear", FUR, Vector3.new(0.07, 0.09, 0.07)),
			offset = CFrame.new(side * 0.1, 0.69, -0.34),
		})
		table.insert(dog_ears, {
			part = part(folder, "dog_ear_tip", FUR, Vector3.new(0.08, 0.03, 0.12)),
			offset = CFrame.new(side * 0.1, 0.71, -0.42) * CFrame.Angles(math.rad(-40), 0, 0),
		})
	end
	-- Four long legs with diagonal trot phases (FL/BR together, FR/BL
	-- opposite), dark with white toes.
	local function leg(name: string, x: number, z: number, phase: number)
		return {
			part = part(folder, name, FUR, Vector3.new(0.08, 0.24, 0.08)),
			toe = part(folder, name .. "_toe", WHITE, Vector3.new(0.085, 0.03, 0.1)),
			hip = Vector3.new(x, 0.24, z),
			phase = phase,
		}
	end
	local dog_legs = {
		leg("dog_leg_fl", -0.11, -0.2, 0),
		leg("dog_leg_fr", 0.11, -0.2, math.pi),
		leg("dog_leg_bl", -0.11, 0.2, math.pi),
		leg("dog_leg_br", 0.11, 0.2, 0),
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
	local head = part(folder, "human_head", SKIN, Vector3.new(0.32, 0.32, 0.32), Enum.PartType.Ball)
	local human_phone = part(folder, "human_phone", NAVY, Vector3.new(0.1, 0.16, 0.03))
	local human_arm_l = part(folder, "human_arm_l", SHIRT, Vector3.new(0.13, 0.52, 0.13))
	local human_torso = part(folder, "human_torso", SHIRT, Vector3.new(0.48, 0.6, 0.28))
	local human_arm_r = part(folder, "human_arm_r", SHIRT, Vector3.new(0.13, 0.46, 0.13))
	local shirt = { human_arm_l, human_torso, human_arm_r }
	local human = {
		{
			part = human_torso,
			offset = CFrame.new(0, 1.15, 0),
		},
		{
			part = human_arm_r,
			offset = CFrame.new(0.28, 1.24, -0.14) * CFrame.Angles(math.rad(45), 0, 0),
		},
		{ part = head, offset = CFrame.new(0, 1.62, 0) },
		-- Short brown hair: a cap over the crown and the back of the head.
		{
			part = part(folder, "human_hair", HAIR, Vector3.new(0.34, 0.12, 0.34)),
			offset = CFrame.new(0, 1.76, 0.01),
		},
		{
			part = part(folder, "human_hair_back", HAIR, Vector3.new(0.3, 0.16, 0.08)),
			offset = CFrame.new(0, 1.66, 0.14),
		},
	}
	local function human_leg(name: string, x: number, sign: number)
		return {
			part = part(folder, name, TROUSERS, Vector3.new(0.15, 0.84, 0.18)),
			shoe = part(folder, name .. "_shoe", SNEAKERS, Vector3.new(0.16, 0.08, 0.26)),
			hip = Vector3.new(x, 0.84, 0),
			sign = sign,
		}
	end
	local human_legs = { human_leg("human_leg_l", -0.11, 1), human_leg("human_leg_r", 0.11, -1) }
	-- The leash's reel, where the sim holds the leash.
	local hand = part(folder, "human_reel", NAVY, Vector3.new(0.14, 0.14, 0.14), Enum.PartType.Ball)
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
	if wear then
		wear_on(folder, dog, wear.dog)
		wear_on(folder, human, wear.human)
	end
	local human_bubble, name_label = human_overhead(head, display_name or "")
	folder.Parent = parent
	return {
		folder = folder,
		dog = dog,
		collar = { collar_band },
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
		shirt = shirt,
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
		local hip = dog_cf * CFrame.new(leg.hip) * CFrame.Angles(swing, 0, 0)
		leg.part.CFrame = hip * CFrame.new(0, -0.12, 0)
		leg.toe.CFrame = hip * CFrame.new(0, -0.225, -0.01)
	end
	local ear_bounce = math.sin(view.dog_phase * 2) * math.rad(12) * dog_run
	for _, ear in view.dog_ears do
		ear.part.CFrame = dog_cf * ear.offset * CFrame.Angles(ear_bounce, 0, 0)
	end
	local wag_speed = if dog_run > 0.1 then 16 else 8
	local wag = math.sin(view.clock * wag_speed) * math.rad(24)
	view.dog_tail.CFrame = dog_cf
		* CFrame.new(0, 0.46, 0.33)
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
		local hip = human_cf * CFrame.new(leg.hip) * CFrame.Angles(swing, 0, 0)
		leg.part.CFrame = hip * CFrame.new(0, -0.42, 0)
		leg.shoe.CFrame = hip * CFrame.new(0, -0.8, -0.04)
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

-- Hides the name and the speech (the title's flyover, where they covered the
-- wordmark), or shows them again.
function PairView.set_tags(view: PairView, on: boolean)
	for _, label in { view.name_label, view.dog_bubble } do
		local gui = label.Parent :: BillboardGui
		gui.Enabled = on
	end
end

-- The pair's color: her collar (and, in main, the leash).
function PairView.set_collar(view: PairView, color: Color3)
	for _, p in view.collar do
		p.Color = color
	end
end

-- Tag's marks: the bandana on the dog who is it, a glow under a pair that
-- cannot be tagged. team: Square football's team color for the bandana
-- and her human's shirt, nil outside it.
function PairView.mark(view: PairView, it: boolean, safe: boolean, team: Color3?)
	view.bandana.Transparency = if it or team then 0 else 1
	view.bandana.Color = if it then MAGENTA else team or MAGENTA
	view.glow.Transparency = if safe then 0.55 else 1
	local shirt = team or SHIRT
	for _, p in view.shirt do
		p.Color = shirt
	end
end

return PairView
