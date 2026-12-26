--!strict
-- A dog and her human as a handful of Studio parts, posed each frame from
-- the sim. The dog is Millie (src/client/millie.luau) or another the player
-- earned (src/client/breeds.luau), her collar in the pair's color; she
-- looks about when she stands. The human is the series' default "him"
-- (brown hair, blue shirt, slate trousers, off-white sneakers), eyes on the
-- phone, the leash in his left hand. How they move is dog_motion.luau's and
-- human_motion.luau's.
-- Bubbles over their heads say what the leash conversation is doing.
local Breeds = require("./breeds")
local DogCharacter = require("./dog_character")
local DogMotion = require("./dog_motion")
local HumanMotion = require("./human_motion")
local Millie = require("./millie")
local CityPiece = require("./city/piece")
local LeashArm = require("./leash_arm")
local SoftShadow = require("./soft_shadow")
local WinterWear = require("./winter_wear")

local UiKit = require("./ui_kit")

local PairView = {}

local SAFFRON = Color3.fromHex("#ffb020")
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

-- Looking about (rad, and how fast) and the nod of a run.
local LOOK, LOOK_RATE = math.rad(16), 0.9
local NOD = math.rad(4)
-- The sim faces her along her velocity, which flips when she doubles
-- back; on screen she comes round at this rate (1/s).
local TURN_RATE = 14
local HUMAN_TURN, HUMAN_TURN_PER = 12, 6 -- 1/s his, and more for each m/s
local SHADOW_LEAST = 0.14 -- m along its longest side, for a part to cast one
local STILL = 0.05 -- the share of a run under which she stands
local HABIT_RATE = 12 -- 1/s, how fast she drops her habit to move
local HABIT_DROP = 40 -- and to plant

-- Their footing for the soft shadow: hers reaches this far past her hips,
-- side to side and end to end; his is the same for every human.
local PAST_HIPS = Vector3.new(0.3, 0, 0.45)
local HUMAN_FOOTING = Vector3.new(0.8, 0, 0.7)

type Piece = { part: BasePart, offset: CFrame }

export type PairView = {
	folder: Folder,
	breed: string, -- Goals.DOGS
	character: DogCharacter.Character,
	still: number, -- s she has stood, for her habit
	habit: number, -- how deep in it she is drawn, 0 to 1
	work: DogMotion.Work,
	neck: CFrame, -- her head turns about it
	mouth: CFrame, -- the tip of her mouth, from her neck
	head_at: CFrame, -- her neck as last drawn, her head turned
	tail_at: CFrame, -- the root of her tail, raised
	dog: { Piece },
	collar: { BasePart }, -- the collar's parts, in the pair's color
	-- Her head and all on it, and her ears, from her neck.
	dog_head: { Piece },
	dog_legs: { { part: Piece, toe: Piece, hip: CFrame } },
	hips: { Vector3 }, -- where those hang
	dog_ears: { { pieces: { Piece }, hinge: CFrame } },
	dog_tail: { { part: BasePart, long: number, curl: number } },
	human: { Piece },
	dog_shade: { SoftShadow.Layer },
	human_shade: { SoftShadow.Layer },
	casters: { BasePart }, -- the parts that cast the sun's shadow
	human_head: BasePart,
	human_legs: { { part: BasePart, shoe: BasePart, hip: Vector3 } },
	human_arm_l: BasePart,
	human_arm_r: BasePart,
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
	dog_yaw: number?, -- where she is drawn facing
	dog_motion: DogMotion.Motion,
	human_yaw: number?,
	human_motion: HumanMotion.Motion,
	arm_turn: number?, -- where round him his leash hand is drawn
	grip: Vector3, -- that hand, as last drawn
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

-- A ball stretched to its size: a Roblox Ball part is always round.
local function round(folder: Instance, name: string, color: Color3, size: Vector3): Part
	local p = part(folder, name, color, size)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Speech is as big as it fits, up to this: a two-letter word filled its
-- bubble at 40 px and hid the play.
local SPEECH_PX = 26
local NAME_PX, NAME_LEAST = 13, 10

local function speech_size(label: TextLabel, k: number)
	local room = Instance.new("UIPadding")
	room.PaddingLeft, room.PaddingRight = UDim.new(0, 7 * k), UDim.new(0, 7 * k)
	room.Parent = label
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
-- A pure piece (Millie, WinterWear) as a part and its place on the figure.
function PairView.piece_on(folder: Folder, w: CityPiece.Piece): Piece
	local size = Vector3.new(w.size.x, w.size.y, w.size.z)
	local color = Color3.fromHex(w.color)
	local p = if w.shape == "ball"
		then round(folder, w.name, color, size)
		elseif w.shape == "cylinder" then part(
			folder,
			w.name,
			color,
			size,
			Enum.PartType.Cylinder
		)
		else part(folder, w.name, color, size)
	-- An eye's or a nose's shadow is lost in the head's.
	p.CastShadow = math.max(w.size.x, w.size.y, w.size.z) >= SHADOW_LEAST
	if w.material then
		p.Material = (Enum.Material :: any)[w.material]
	end
	local rot = w.rot or vector.zero
	return {
		part = p,
		offset = CFrame.new(w.at.x, w.at.y, w.at.z)
			* CFrame.fromEulerAnglesYXZ(rot.x, rot.y, rot.z),
	}
end

local piece_on = PairView.piece_on

-- from: where the pieces are measured from, if not her feet.
local function wear_on(folder: Folder, list: { Piece }, pieces: { CityPiece.Piece }, from: CFrame?)
	for _, w in pieces do
		local p = piece_on(folder, w)
		if from then
			p.offset = from:Inverse() * p.offset
		end
		table.insert(list, p)
	end
end

local function at(v: vector): CFrame
	return CFrame.new(v.x, v.y, v.z)
end
-- The bandana hangs here from her neck.
local BANDANA = CFrame.new(0, -0.03, 0.03) * CFrame.Angles(-0.4, 0, 0)

-- wear: the pair's winter clothes while the Christmas lights are up.
-- breed: which dog (Goals.DOGS), Millie when nil.
function PairView.new(
	parent: Instance,
	collar: Color3?,
	display_name: string?,
	wear: WinterWear.Wear?,
	breed: string?
): PairView
	local folder = Instance.new("Folder")
	folder.Name = "Pair"
	local shape = Breeds.build(breed, nil)
	local neck = at(shape.neck)
	local dog: { Piece } = {}
	wear_on(folder, dog, shape.body)
	local dog_body = folder:FindFirstChild("dog_body") :: BasePart
	local collar_band = folder:FindFirstChild("dog_collar") :: BasePart
	if collar then
		collar_band.Color = collar
	end
	local dog_head: { Piece } = {}
	wear_on(folder, dog_head, shape.head, neck)
	local dog_ears = {}
	for _, ear in shape.ears do
		local pieces: { Piece } = {}
		wear_on(folder, pieces, ear.pieces, at(ear.hinge))
		table.insert(dog_ears, { pieces = pieces, hinge = neck:Inverse() * at(ear.hinge) })
	end
	local dog_legs, hips = {}, {}
	for _, hip in shape.hips do
		table.insert(hips, Vector3.new(hip.x, hip.y, hip.z))
		table.insert(dog_legs, {
			part = piece_on(folder, shape.leg),
			toe = piece_on(folder, shape.toe),
			hip = at(hip),
		})
	end
	local front, back = shape.hips[1], shape.hips[3]
	local dog_shade = SoftShadow.new(
		folder,
		"dog_shade",
		2 * math.max(math.abs(front.x), math.abs(back.x)) + PAST_HIPS.X,
		back.z - front.z + PAST_HIPS.Z,
		(front.z + back.z) / 2
	)
	local dog_tail = {}
	for _, t in shape.tail do
		table.insert(
			dog_tail,
			{ part = piece_on(folder, t.piece).part, long = t.long, curl = t.curl }
		)
	end
	local bandana = part(folder, "dog_bandana", MAGENTA, Vector3.new(0.22, 0.13, 0.22))
	bandana.Transparency = 1
	table.insert(dog, {
		part = bandana,
		offset = neck * BANDANA,
	})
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
	local human_arm_r = part(folder, "human_arm_r", SHIRT, Vector3.new(0.13, HumanMotion.ARM, 0.13))
	local shirt = { human_arm_l, human_torso, human_arm_r }
	local human = {
		{
			part = human_torso,
			offset = CFrame.new(0, 1.15, 0),
		},
		{ part = head, offset = CFrame.new(0, 1.62, 0) },
		-- Short brown hair: a cap over the crown and the back of the head.
		{
			part = part(folder, "human_hair", HAIR, Vector3.new(0.34, 0.12, 0.34)),
			offset = CFrame.new(0, 1.76, 0.01),
		},
		{
			part = part(folder, "human_hair_back", HAIR, Vector3.new(0.3, 0.12, 0.08)),
			offset = CFrame.new(0, 1.64, 0.14),
		},
	}
	local function human_leg(name: string, x: number)
		return {
			-- Ends inside the shoe: faces they shared would flicker.
			part = part(folder, name, TROUSERS, Vector3.new(0.15, 0.8, 0.18)),
			shoe = part(folder, name .. "_shoe", SNEAKERS, Vector3.new(0.17, 0.08, 0.27)),
			hip = Vector3.new(x, HumanMotion.LEG, 0),
		}
	end
	local human_legs = { human_leg("human_leg_l", -0.11), human_leg("human_leg_r", 0.11) }
	local human_shade = SoftShadow.new(folder, "human_shade", HUMAN_FOOTING.X, HUMAN_FOOTING.Z, 0)
	-- The leash's reel, in his left hand.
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
		-- Her hat is cut for Millie: moved to this dog's crown.
		local up = vector.create(0, shape.crown - Millie.CROWN, shape.head_z - Millie.HEAD_Z)
		wear_on(folder, dog_head, wear.dog, neck * at(-up))
		wear_on(folder, human, wear.human)
	end
	local human_bubble, name_label = human_overhead(head, display_name or "")
	local casters = {}
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			table.insert(casters, d)
		end
	end
	folder.Parent = parent
	return {
		folder = folder,
		breed = breed or "Millie",
		character = DogCharacter.of(breed or "Millie"),
		still = 0,
		habit = 0,
		work = { dig = 0, sniff = 0 },
		neck = neck,
		mouth = neck:Inverse() * at(Breeds.mouth(shape)),
		head_at = neck,
		tail_at = at(shape.tail_root) * CFrame.Angles(-shape.tail_lift, 0, 0),
		dog = dog,
		collar = { collar_band },
		dog_head = dog_head,
		dog_legs = dog_legs,
		hips = hips,
		dog_ears = dog_ears,
		dog_tail = dog_tail,
		human = human,
		dog_shade = dog_shade,
		human_shade = human_shade,
		casters = casters,
		human_head = head,
		human_legs = human_legs,
		human_arm_l = human_arm_l,
		human_arm_r = human_arm_r,
		human_phone = human_phone,
		hand = hand,
		dog_bubble = bubble(dog_head[1].part, 1.0),
		human_bubble = human_bubble,
		name_label = name_label,
		bark_left = 0,
		saying = "",
		bandana = bandana,
		shirt = shirt,
		glow = glow,
		clock = 0,
		dog_yaw = nil,
		dog_motion = DogMotion.new(),
		human_yaw = nil,
		human_motion = HumanMotion.new(),
		arm_turn = nil,
		grip = Vector3.zero,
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
	digs: boolean?,
	sniffs: boolean?,
	calls: boolean?, -- the human wants what she carries
}

local function flat_step(prev: Vector3?, now: Vector3, dt: number): number
	if prev == nil or dt <= 1e-4 then
		return 0
	end
	local d = now - prev
	return math.min(10, Vector3.new(d.X, 0, d.Z).Magnitude / dt)
end

-- Where she or he is drawn facing after dt, the short way round.
local function turn(from: number?, facing: Vector3, rate: number, dt: number): number
	local want = math.atan2(-facing.X, -facing.Z)
	if from == nil then
		return want
	end
	local gap = (want - from + math.pi) % (2 * math.pi) - math.pi
	return from + gap * (1 - math.exp(-rate * dt))
end

-- Where every part of a pair goes this frame, for one BulkMoveTo: a square
-- full of dogs is several hundred parts, and setting each on its own is what
-- a phone feels.
local moved: { BasePart } = {}
local frames: { CFrame } = {}

local function move(p: BasePart, to: CFrame)
	table.insert(moved, p)
	table.insert(frames, to)
end

function PairView.update(view: PairView, pose: Pose, dt: number)
	view.clock += dt
	table.clear(moved)
	table.clear(frames)
	local dog_speed = flat_step(view.last_dog, pose.dog_at, dt)
	local human_speed = flat_step(view.last_human, pose.human_at, dt)
	view.last_dog = pose.dog_at
	view.last_human = pose.human_at

	local yaw = turn(view.dog_yaw, pose.dog_facing, TURN_RATE, dt)
	local turning = (yaw - (view.dog_yaw or yaw)) / math.max(dt, 1e-3)
	view.dog_yaw = yaw
	local gait = DogMotion.step(view.dog_motion, dog_speed, turning, pose.planted, view.hips, dt)
	local dog_run = gait.run
	local dog_cf = CFrame.new(pose.dog_at)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.new(0, gait.lift, 0)
		* CFrame.Angles(gait.pitch, 0, gait.roll)
	-- Her habit, while she stands with nothing to do.
	local works = pose.planted or pose.sniffs or dog_run > STILL
	view.still = if works then 0 else view.still + dt
	local drop = if pose.planted then HABIT_DROP else HABIT_RATE
	view.habit += (DogCharacter.depth(view.still) - view.habit) * (1 - math.exp(-drop * dt))
	-- One over the other while she drops the habit to plant.
	local poses = {}
	DogMotion.work(poses, view.work, gait.brace, pose.digs, pose.sniffs, view.clock, dt)
	if view.habit > 0.01 then
		table.insert(poses, DogCharacter.pose(view.character.habit, view.habit, view.clock))
	end
	local ground = dog_cf
	local tipped, paws = 0, 0
	for _, habit in poses do
		tipped += habit.pitch
		paws += habit.paws
		local long = view.dog_legs[1].hip.Y
		local pivot = view.dog_legs[if habit.about == "front" then 1 else 3].hip.Z
		dog_cf *= CFrame.new(habit.aside, long * (1 - habit.drop), pivot) * CFrame.Angles(
			0,
			habit.yaw,
			0
		) * CFrame.Angles(habit.pitch, 0, 0) * CFrame.new(0, -long, -pivot)
	end
	for _, piece in view.dog do
		move(piece.part, dog_cf * piece.offset)
	end
	for i, leg in view.dog_legs do
		local swing = gait.legs[i]
		if #poses > 0 then
			-- Her paws stay on the ground, reaching forward under her.
			local high = (ground:Inverse() * dog_cf * leg.hip).Position.Y
			swing += DogCharacter.reach(high, leg.hip.Y) - tipped
			if i <= 2 then
				swing += if i == 1 then paws else -paws
			end
		end
		local hip = dog_cf * leg.hip * CFrame.Angles(swing, 0, 0)
		move(leg.part.part, hip * leg.part.offset)
		move(leg.toe.part, hip * leg.toe.offset)
	end
	-- She looks about when she stands and nods along as she runs.
	local idle = 1 - dog_run
	local look = math.sin(view.clock * LOOK_RATE) * LOOK * idle
	local nod = math.sin(view.dog_motion.phase * 2) * NOD * dog_run
	local head_cf = dog_cf * view.neck * CFrame.Angles(nod, look + gait.lead, 0)
	local pricked = 0
	for _, habit in poses do
		head_cf *= CFrame.Angles(0, habit.head_yaw, 0) * CFrame.Angles(
			habit.head_pitch,
			0,
			habit.head_roll
		)
		pricked += habit.ears
	end
	view.head_at = head_cf
	for _, piece in view.dog_head do
		move(piece.part, head_cf * piece.offset)
	end
	local ear_bounce = math.sin(view.dog_motion.phase * 2) * math.rad(16) * dog_run
	for k, ear in view.dog_ears do
		-- One lifts as the other falls.
		local flap = if k == 1 then ear_bounce else -ear_bounce
		local ear_cf = head_cf
			* ear.hinge
			* CFrame.Angles(ear_bounce * 0.5 + 0.25 * pricked, 0, flap)
		for _, piece in ear.pieces do
			move(piece.part, ear_cf * piece.offset)
		end
	end
	local wag = math.sin(gait.wag) * math.rad(24)
	local tail_cf = dog_cf * view.tail_at * CFrame.Angles(0, wag, 0)
	for _, t in view.dog_tail do
		-- The wag runs down the tail; its tip curls up.
		tail_cf *= CFrame.Angles(-t.curl, wag * 0.35, 0)
		move(t.part, tail_cf * CFrame.new(0, 0, t.long / 2))
		tail_cf *= CFrame.new(0, 0, t.long)
	end

	local dog_ground = SoftShadow.ground(pose.dog_at, yaw)
	for _, layer in view.dog_shade do
		move(layer.part, dog_ground * layer.offset)
	end

	local faces =
		turn(view.human_yaw, pose.human_facing, HUMAN_TURN + HUMAN_TURN_PER * human_speed, dt)
	local human_turning = (faces - (view.human_yaw or faces)) / math.max(dt, 1e-3)
	view.human_yaw = faces
	local walk = HumanMotion.step(
		view.human_motion,
		human_speed,
		human_turning,
		pose.flung,
		pose.stopped == true,
		dt
	)
	local stands = CFrame.new(pose.human_at) * CFrame.Angles(0, faces, 0)
	local human_cf = stands * walk.body
	for _, piece in view.human do
		move(piece.part, human_cf * piece.offset)
	end
	local human_ground = SoftShadow.ground(pose.human_at, faces)
	for _, layer in view.human_shade do
		move(layer.part, human_ground * layer.offset)
	end
	for i, leg in view.human_legs do
		local hip = stands * walk.root * CFrame.new(leg.hip) * CFrame.Angles(walk.legs[i], 0, 0)
		move(leg.part, hip * CFrame.new(0, -0.4, 0))
		move(
			leg.shoe,
			hip
				* CFrame.new(0, -0.8, 0)
				* CFrame.Angles(walk.ankles[i], 0, 0)
				* CFrame.new(0, 0, -0.035)
		)
	end
	local reel = stands:PointToObjectSpace(pose.hand)
	view.arm_turn = LeashArm.step(view.arm_turn, reel.X, reel.Z, dt)
	local arm, grip = LeashArm.pose(view.arm_turn :: number, walk.stride)
	view.grip = human_cf * grip
	move(view.human_arm_l, human_cf * arm)
	move(view.human_arm_r, human_cf * walk.arm)
	move(view.human_phone, human_cf * walk.phone)

	move(view.hand, CFrame.new(view.grip))
	workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- Tactile dust while sprinting, brake puff on plant, whoosh trail while flung.
	local slides = pose.planted and dog_speed > DogMotion.SLIDES
	view.dust.Rate = if slides then 26 elseif dog_run > 0.6 then 12 else 0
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
		elseif pose.calls then "Over here!"
		else nil
	view.human_bubble.Visible = says ~= nil
	view.human_bubble.Text = says or ""
end

function PairView.destroy(view: PairView)
	view.folder:Destroy()
end

function PairView.bark(view: PairView)
	PairView.say(view, view.character.word, 0.7)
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

-- Gold for whoever leads the round.
function PairView.set_lead(view: PairView, on: boolean)
	view.name_label.TextColor3 = if on then SAFFRON else INK
end

-- Hides the name and the speech (the title's flyover, where they covered the
-- wordmark), or shows them again.
function PairView.set_tags(view: PairView, on: boolean)
	for _, label in { view.name_label, view.dog_bubble } do
		local gui = label.Parent :: BillboardGui
		gui.Enabled = on
	end
end

-- Whether the pair casts the sun's shadows; the soft ones stay either way.
function PairView.set_sun_shadows(view: PairView, on: boolean)
	for _, p in view.casters do
		p.CastShadow = on
	end
end

-- Where the leash clips on: the back of her collar as last drawn.
function PairView.clip(view: PairView): Vector3
	local band = view.collar[1]
	return band.CFrame * Vector3.new(0, 0, band.Size.Z / 2)
end

-- Where your human holds the leash, as last drawn.
function PairView.grip(view: PairView): Vector3
	return view.grip
end

-- The tip of her mouth as last drawn, facing where she looks: what she
-- carries goes there.
function PairView.mouth(view: PairView): CFrame
	return view.head_at * view.mouth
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
