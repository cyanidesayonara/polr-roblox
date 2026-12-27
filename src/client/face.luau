--!strict
-- Faces. Your human's is a few plain features on a round head: dots for eyes
-- on his phone, up and wide when he is thrown, a grin when you win. He and
-- his dog blink, and she lets her tongue hang out when she has run. Drawn
-- only, in as few parts as will read: a blink is the eye drawn back into the
-- head. Measured from his feet, -Z ahead, as his head's other parts are.
local Figure = require("./figure")
local HumanLook = require("./human_look")

local Face = {}

local INK = Color3.fromHex("#241a1c")
local MOUTH = Color3.fromHex("#6e2b2e")
local TONGUE = Color3.fromHex("#e8798c")

local HEAD, RADIUS = Vector3.new(0, 1.62, 0), 0.16 -- m
local EYE = Vector3.new(0.042, 0.056, 0.03) -- m
local EYE_WIDE = Vector3.new(0.056, 0.074, 0.03)
local EYE_X, EYE_Y = 0.062, 0.012 -- m, from his head's middle
local BROW = Vector3.new(0.06, 0.018, 0.024)
local BROW_X, BROW_Y = 0.064, 0.062
local NOSE = 0.05
local NOSE_Y = -0.022
local MOUTH_Y = -0.078

export type Mood = "phone" | "looks" | "whoa" | "glad"

-- What each mood does: how far his eyes look down, his brows go up and tilt,
-- and his mouth's size.
local MOODS: { [Mood]: { down: number, up: number, tilt: number, wide: boolean, mouth: Vector3 } } =
	{
		phone = {
			down = 0.014,
			up = 0.003,
			tilt = 0.1,
			wide = false,
			mouth = Vector3.new(0.055, 0.014, 0.02),
		},
		looks = {
			down = 0,
			up = 0.008,
			tilt = -0.12,
			wide = false,
			mouth = Vector3.new(0.05, 0.026, 0.02),
		},
		whoa = {
			down = 0,
			up = 0.022,
			tilt = 0.3,
			wide = true,
			mouth = Vector3.new(0.066, 0.078, 0.03),
		},
		glad = {
			down = 0,
			up = 0.016,
			tilt = 0.1,
			wide = false,
			mouth = Vector3.new(0.1, 0.05, 0.03),
		},
	}
local EASE = 16 -- 1/s

-- Blinks: one so often, and now and then two. Each figure starts elsewhere.
local BLINK_EVERY, BLINK, BLINK_AGAIN = 3.7, 0.12, 0.3 -- s
local BLINK_IN = 0.07 -- m, back into the head

export type Face = {
	eyes: { Figure.Piece },
	brows: { Figure.Piece },
	mouth: Figure.Piece,
	all: { Figure.Piece },
	mood: Mood?,
	down: number,
	up: number,
	tilt: number,
	clock: number,
}

export type Muzzle = {
	blinks: { [BasePart]: boolean },
	shut: CFrame, -- where her eyes are drawn from their places
	tongue: BasePart,
	mouth: CFrame,
	tongue_at: CFrame,
	out: number, -- how far it hangs, 0 to 1
	ran: number, -- how much she has run, 0 to 1
	clock: number,
}

-- A point on the front of his head, x aside and y up from its middle, out by
-- so much.
local function on_head(x: number, y: number, out: number): CFrame
	local r = RADIUS + out
	return CFrame.new(HEAD + Vector3.new(x, y, -math.sqrt(math.max(0, r * r - x * x - y * y))))
end

local starts = 0

local function start(): number
	starts += 1
	return starts * 1.31 % BLINK_EVERY
end

local function shut(clock: number): boolean
	local t = clock % BLINK_EVERY
	local again = math.floor(clock / BLINK_EVERY) % 3 == 1
	return t < BLINK or again and t > BLINK_AGAIN and t < BLINK_AGAIN + BLINK
end

function Face.new(folder: Folder, look: HumanLook.Look): Face
	local function small(name: string, color: Color3, size: Vector3, block: boolean?): Figure.Piece
		local p = if block
			then Figure.part(folder, name, color, size)
			else Figure.round(folder, name, color, size)
		p.CastShadow = false
		return { part = p, offset = CFrame.new(HEAD) }
	end
	local skin, hair = Color3.fromHex(look.skin), Color3.fromHex(look.hair)
	local eyes = { small("human_eye", INK, EYE), small("human_eye", INK, EYE) }
	local brows = { small("human_brow", hair, BROW, true), small("human_brow", hair, BROW, true) }
	local nose = small("human_nose", skin, Vector3.new(NOSE, NOSE, NOSE))
	nose.offset = on_head(0, NOSE_Y, 0.004)
	local mouth = small("human_mouth", MOUTH, MOODS.phone.mouth)
	mouth.offset = on_head(0, MOUTH_Y, -0.004)
	return {
		eyes = eyes,
		brows = brows,
		mouth = mouth,
		all = { eyes[1], eyes[2], brows[1], brows[2], nose, mouth },
		mood = nil,
		down = 0,
		up = 0,
		tilt = 0,
		clock = start(),
	}
end

-- His face's pieces, each with its place on his head now.
function Face.step(face: Face, mood: Mood, dt: number): { Figure.Piece }
	face.clock += dt
	local m = MOODS[mood]
	if mood ~= face.mood then
		face.mood = mood
		face.mouth.part.Size = m.mouth
		for _, eye in face.eyes do
			eye.part.Size = if m.wide then EYE_WIDE else EYE
		end
	end
	local k = 1 - math.exp(-EASE * dt)
	face.down += (m.down - face.down) * k
	face.up += (m.up - face.up) * k
	face.tilt += (m.tilt - face.tilt) * k
	local back = if not m.wide and shut(face.clock) then BLINK_IN else 0
	for i, side in { -1, 1 } do
		face.eyes[i].offset = on_head(side * EYE_X, EYE_Y - face.down, 0) * CFrame.new(0, 0, back)
		face.brows[i].offset = on_head(side * BROW_X, BROW_Y + face.up, -0.004)
			* CFrame.Angles(0, 0, -side * face.tilt)
	end
	return face.all
end

-- Her tongue: in her mouth until she has run a while, then out for a bit.
local TONGUE_SIZE = Vector3.new(0.05, 0.014, 0.1) -- m
local RUNS, RESTS = 1.2, 0.35 -- 1/s, how fast she tires and gets over it
local OUT_FROM = 0.45 -- so tired it comes out
local OUT_RATE = 9 -- 1/s
local HANGS, FLAPS = math.rad(38), math.rad(16)
local EYES = { dog_eye = true, dog_iris = true, dog_pupil = true }

-- head: the pieces of her head; mouth: the tip of her mouth, from her neck.
function Face.muzzle(folder: Folder, head: { Figure.Piece }, mouth: CFrame): Muzzle
	local tongue = Figure.part(folder, "dog_tongue", TONGUE, TONGUE_SIZE)
	tongue.CastShadow = false
	local blinks: { [BasePart]: boolean } = {}
	for _, piece in head do
		if (EYES :: any)[piece.part.Name] then
			blinks[piece.part] = true
		end
	end
	return {
		blinks = blinks,
		shut = CFrame.new(),
		tongue = tongue,
		mouth = mouth,
		tongue_at = mouth,
		out = 0,
		ran = 0,
		clock = start(),
	}
end

-- run: how hard she runs, 0 to 1; busy: her mouth is full, or her nose at
-- work; phase: her stride's.
function Face.step_muzzle(m: Muzzle, run: number, busy: boolean, phase: number, dt: number)
	m.clock += dt
	m.shut = CFrame.new(0, 0, if shut(m.clock) then BLINK_IN else 0)
	m.ran = math.clamp(m.ran + (if run > 0.5 then RUNS * run else -RESTS) * dt, 0, 1)
	local want = if m.ran > OUT_FROM and not busy then 1 else 0
	m.out += (want - m.out) * (1 - math.exp(-OUT_RATE * dt))
	local flap = FLAPS * m.out * math.sin(phase * 2 + m.clock * 9)
	m.tongue_at = m.mouth
		* CFrame.new(0, 0.016, 0.03 + 0.09 * (1 - m.out))
		* CFrame.Angles(-HANGS * m.out + flap, 0, 0)
		* CFrame.new(0, 0, -TONGUE_SIZE.Z / 2)
end

-- What a blink does to a piece of her head.
function Face.blink(m: Muzzle, p: BasePart): CFrame
	return if m.blinks[p] then m.shut else CFrame.new()
end

return Face
