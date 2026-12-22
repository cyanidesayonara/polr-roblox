--!strict
-- Millie (docs/SERIES.md) in blocks, after Path of Leash Resistance 2's
-- character sheet: a lean black dog on long legs, her neck up and her red
-- collar showing (grey lining, yellow tag), a grey face running down a
-- long muzzle to a sandy beard, amber eyes, black ears set high (one tip
-- folds forward, one flops out), a white blaze and toes. Her head stays
-- smooth: bumps for fur read as anything but. Pure Luau, like the city:
-- pieces placed from her feet, -z forward. src/client/pair_view.luau
-- poses her.
local Piece = require("./city/piece")

local Millie = {}

-- She is drawn a little over size below; everything is brought to this.
local SCALE = 0.9

Millie.FUR = "#2a282d"
Millie.UNDER = "#1b191d"
Millie.EAR = "#161418"
Millie.FACE = "#7d7b7c"
Millie.MUZZLE = "#9a9797"
Millie.SAND = "#b8916c" -- the beard
Millie.WHITE = "#f4f1ea"
Millie.AMBER = "#b8661f"
Millie.DARK = "#0f0d10"
Millie.TAG = "#f2c230"
Millie.COLLAR = "#c8291f"
Millie.LINING = "#9ea3ad"

-- Her neck: the head turns about it.
Millie.NECK = vector.create(0, 0.6, -0.3) * SCALE
Millie.TAIL_ROOT = vector.create(0, 0.51, 0.33) * SCALE
Millie.TAIL_LIFT = 0.65 -- rad, how high she carries it
-- The top of her head and its middle, for a hat (winter_wear.luau).
Millie.CROWN = 0.845 * SCALE
Millie.HEAD_Z = -0.38 * SCALE

export type Ear = { pieces: { Piece.Piece }, hinge: vector }

export type Millie = {
	body: { Piece.Piece },
	head: { Piece.Piece },
	ears: { Ear },
	-- One leg from its hip, drawn four times; the toe under it.
	leg: Piece.Piece,
	toe: Piece.Piece,
	hips: { vector }, -- front left, front right, back left, back right
	-- Root to tip, each at the end of the one before, bent by curl (rad).
	tail: { { piece: Piece.Piece, long: number, curl: number } },
	neck: vector, -- the head turns about it
	tail_root: vector,
	tail_lift: number, -- rad, how high she carries it
	-- The top of her head and its middle, for a hat (winter_wear.luau).
	crown: number,
	head_z: number,
}

local function v(x: number, y: number, z: number): vector
	return vector.create(x, y, z)
end

local function block(
	list: { Piece.Piece },
	name: string,
	color: string,
	size: vector,
	at: vector,
	rot: vector?
)
	Piece.make(list, name, "block", size * SCALE, at * SCALE, color, nil, rot)
end

local function ball(list: { Piece.Piece }, name: string, color: string, wide: number, at: vector)
	Piece.make(list, name, "ball", v(wide, wide, wide) * SCALE, at * SCALE, color)
end

-- tint: the pair's color, on her collar.
function Millie.build(tint: string?): Millie
	local body: { Piece.Piece } = {}
	-- Deep-chested and tucked at the waist, not one long box.
	block(body, "dog_body", Millie.FUR, v(0.24, 0.25, 0.28), v(0, 0.43, -0.13))
	block(body, "dog_waist", Millie.FUR, v(0.19, 0.17, 0.28), v(0, 0.46, 0.12))
	block(body, "dog_rump", Millie.FUR, v(0.22, 0.22, 0.18), v(0, 0.44, 0.26))
	block(body, "dog_belly", Millie.UNDER, v(0.18, 0.02, 0.24), v(0, 0.3, -0.13))
	block(body, "dog_blaze", Millie.WHITE, v(0.11, 0.16, 0.02), v(0, 0.42, -0.275))
	-- Her neck leans forward; the band stands clear of it all round.
	local lean = v(-0.4, 0, 0)
	block(body, "dog_neck", Millie.FUR, v(0.15, 0.28, 0.15), v(0, 0.59, -0.28), lean)
	block(
		body,
		"dog_collar",
		tint or Millie.COLLAR,
		v(0.205, 0.075, 0.205),
		v(0, 0.585, -0.278),
		lean
	)
	block(body, "dog_lining", Millie.LINING, v(0.19, 0.025, 0.19), v(0, 0.54, -0.259), lean)
	block(body, "dog_tag", Millie.TAG, v(0.055, 0.07, 0.015), v(0, 0.51, -0.365))

	local head: { Piece.Piece } = {}
	block(head, "dog_head", Millie.FUR, v(0.23, 0.2, 0.17), v(0, 0.74, -0.35))
	block(head, "dog_face", Millie.FACE, v(0.235, 0.21, 0.09), v(0, 0.74, -0.45))
	block(head, "dog_muzzle", Millie.MUZZLE, v(0.155, 0.12, 0.13), v(0, 0.7, -0.555))
	block(head, "dog_snout", Millie.MUZZLE, v(0.115, 0.09, 0.11), v(0, 0.7, -0.67))
	block(head, "dog_nose", Millie.DARK, v(0.07, 0.05, 0.04), v(0, 0.735, -0.72))
	block(head, "dog_beard", Millie.SAND, v(0.165, 0.05, 0.13), v(0, 0.63, -0.56))
	block(head, "dog_beard_tip", Millie.SAND, v(0.11, 0.065, 0.1), v(0, 0.63, -0.655))
	for _, side in { -1, 1 } do
		ball(head, "dog_eye", Millie.WHITE, 0.09, v(side * 0.07, 0.79, -0.485))
		ball(head, "dog_iris", Millie.AMBER, 0.066, v(side * 0.069, 0.788, -0.508))
		ball(head, "dog_pupil", Millie.DARK, 0.042, v(side * 0.068, 0.788, -0.526))
		block(
			head,
			"dog_brow",
			Millie.WHITE,
			v(0.075, 0.018, 0.035),
			v(side * 0.072, 0.842, -0.482),
			v(0, 0, side * -0.18)
		)
	end

	-- Set high: one tip folds forward, the other flops out.
	local over: { Piece.Piece } = {}
	block(over, "dog_ear", Millie.EAR, v(0.075, 0.1, 0.045), v(-0.085, 0.875, -0.34))
	block(
		over,
		"dog_ear_tip",
		Millie.EAR,
		v(0.085, 0.035, 0.13),
		v(-0.09, 0.9, -0.4),
		v(-0.55, 0, 0)
	)
	local out: { Piece.Piece } = {}
	block(out, "dog_ear", Millie.EAR, v(0.05, 0.1, 0.08), v(0.09, 0.875, -0.34))
	block(
		out,
		"dog_ear_tip",
		Millie.EAR,
		v(0.14, 0.035, 0.095),
		v(0.155, 0.9, -0.35),
		v(0, 0, -0.5)
	)

	local one: { Piece.Piece } = {}
	block(one, "dog_leg", Millie.FUR, v(0.068, 0.32, 0.08), v(0, -0.14, 0))
	block(one, "dog_toe", Millie.WHITE, v(0.078, 0.05, 0.115), v(0, -0.315, -0.015))

	local tail = {}
	for i, t in
		{ -- { long, thick, curl }: scruffiest in the middle
			{ 0.13, 0.05, 0 },
			{ 0.13, 0.072, 0.15 },
			{ 0.11, 0.045, 0.25 },
		}
	do
		local list: { Piece.Piece } = {}
		block(list, `dog_tail_{i}`, Millie.FUR, v(t[2], t[2], t[1] + 0.02), v(0, 0, t[1] / 2))
		tail[i] = { piece = list[1], long = t[1] * SCALE, curl = t[3] }
	end
	return {
		body = body,
		head = head,
		ears = {
			{ pieces = out, hinge = v(0.09, 0.84, -0.34) * SCALE },
			{ pieces = over, hinge = v(-0.085, 0.84, -0.34) * SCALE },
		},
		leg = one[1],
		toe = one[2],
		hips = {
			v(-0.08, 0.34, -0.2) * SCALE,
			v(0.08, 0.34, -0.2) * SCALE,
			v(-0.078, 0.34, 0.27) * SCALE,
			v(0.078, 0.34, 0.27) * SCALE,
		},
		tail = tail,
		neck = Millie.NECK,
		tail_root = Millie.TAIL_ROOT,
		tail_lift = Millie.TAIL_LIFT,
		crown = Millie.CROWN,
		head_z = Millie.HEAD_Z,
	}
end

return Millie
