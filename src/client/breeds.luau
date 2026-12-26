--!strict
-- The dogs a player can walk as: Millie, and eight more earned by finishing
-- goals (Goals.REWARDS). Six are Path of Leash Resistance's own, with their
-- names and coats (docs/SERIES.md): Pipa the galgo (a Spanish greyhound),
-- Mochi the French bulldog, Bruna the gos d'atura (a Catalan sheepdog),
-- Tito the chihuahua, Perla the ratonero (an Andalusian ratter) and Duna
-- the podenco (an island hound). Pep the corgi and Lola the bichon
-- come from the sequel's character sheet. Looks alone: all run, plant and bark the same,
-- for the sim knows only one dog. Each is a Millie.Millie, so
-- src/client/pair_view.luau poses them all, and they share her eyes and
-- her blocks. Pure Luau: pieces placed from her feet, -z forward.
local Millie = require("./millie")
local Piece = require("./city/piece")

local Breeds = {}

local PINK = "#e8b7a4" -- inside an upright ear
local GOLD_TAG = Millie.TAG

Breeds.MOCHI = { fur = "#5f3d2b", dark = "#3a241a", white = "#f4f1ea" }
Breeds.BRUNA = { fur = "#66707f", dark = "#434b59", pale = "#a9b0bc", white = "#f4f1ea" }
Breeds.TITO = { fur = "#dcb96f", pale = "#f0dcae", white = "#f4f1ea" }
Breeds.PERLA = { white = "#f4f1ea", black = "#2a282d", tan = "#c27a3c" }
Breeds.PEP = { fur = "#d9742b", white = "#f5ebd8" }
Breeds.PIPA = { fur = "#c8ad84", stripe = "#7d684a", pale = "#dcc7a2", ear = "#8a734f" }
Breeds.LOLA = { fur = "#f4f1ea", shade = "#d9d3c7", ear = "#e4dfd5" }
Breeds.DUNA = { fur = "#b8542e", white = "#f4f1ea" }

local function v(x: number, y: number, z: number): vector
	return vector.create(x, y, z)
end

type List = { Piece.Piece }

local function block(
	list: List,
	name: string,
	color: string,
	size: vector,
	at: vector,
	rot: vector?
)
	Piece.make(list, name, "block", size, at, color, nil, rot)
end

-- The series' eyes, as wide apart as x, on a face whose front is at z.
local function eyes(head: List, x: number, y: number, z: number, brow: string)
	for _, side in { -1, 1 } do
		local function ball(name: string, color: string, wide: number, at: vector)
			Piece.make(head, name, "ball", v(wide, wide, wide), at, color)
		end
		ball("dog_eye", Millie.WHITE, 0.081, v(side * x, y, z + 0.009))
		ball("dog_iris", Millie.AMBER, 0.06, v(side * (x - 0.001), y - 0.002, z - 0.012))
		ball("dog_pupil", Millie.DARK, 0.038, v(side * (x - 0.002), y - 0.002, z - 0.028))
		block(
			head,
			"dog_brow",
			brow,
			v(0.068, 0.016, 0.032),
			v(side * (x + 0.002), y + 0.047, z + 0.012),
			v(0, 0, side * -0.18)
		)
	end
end

-- Collar, lining and tag round a neck of this width, tipped forward.
local function collar(body: List, tint: string?, wide: number, y: number, z: number, lean: number)
	local rot = v(-lean, 0, 0)
	block(body, "dog_collar", tint or Millie.COLLAR, v(wide, 0.066, wide), v(0, y, z), rot)
	block(
		body,
		"dog_lining",
		Millie.LINING,
		v(wide - 0.013, 0.022, wide - 0.013),
		v(0, y - 0.04, z + 0.014),
		rot
	)
	block(body, "dog_tag", GOLD_TAG, v(0.05, 0.062, 0.014), v(0, y - 0.066, z - wide / 2 + 0.024))
end

-- An ear standing up in three steps to its point, pink in front.
local function upright(name: string, color: string, x: number, y: number, z: number, tall: number)
	local ears = {}
	for _, side in { 1, -1 } do
		local list: List = {}
		local tip = v(0, 0, side * -0.12)
		local steps = { { 0.1, 0.42, 0.21 }, { 0.074, 0.34, 0.57 }, { 0.042, 0.28, 0.86 } }
		for i, s in steps do
			local out = side * (x + 0.12 * tall * s[3])
			local at = v(out, y + tall * s[3], z)
			block(list, `{name}_{i}`, color, v(s[1], tall * s[2], 0.036), at, tip)
			if i < 3 then
				block(
					list,
					"dog_ear_in",
					PINK,
					v(s[1] * 0.56, tall * s[2], 0.01),
					at - v(0, 0, 0.019),
					tip
				)
			end
		end
		table.insert(ears, { pieces = list, hinge = v(side * x, y, z) })
	end
	return ears
end

-- A leg this long and thick from its hip, and the toe it stands on.
local function leg(fur: string, toe: string, long: number, wide: number, sock: number)
	local list: List = {}
	block(
		list,
		"dog_leg",
		fur,
		v(wide, long - sock * 0.5, wide * 1.18),
		v(0, -long / 2 + sock / 4, 0)
	)
	block(
		list,
		"dog_toe",
		toe,
		v(wide * 1.16, sock, wide * 1.7),
		v(0, -long + sock / 2, -wide * 0.2)
	)
	return list[1], list[2]
end

local function hips(x: number, y: number, front: number, back: number): { vector }
	return { v(-x, y, front), v(x, y, front), v(-x, y, back), v(x, y, back) }
end

-- segments: { long, thick, curl, color }, root to tip.
local function tail(segments: { { any } })
	local out = {}
	for i, t in segments do
		local list: List = {}
		block(list, `dog_tail_{i}`, t[4], v(t[2], t[2], t[1] + 0.018), v(0, 0, t[1] / 2))
		out[i] = { piece = list[1], long = t[1], curl = t[3] }
	end
	return out
end

local function pep(tint: string?): Millie.Millie
	local fur, white = Breeds.PEP.fur, Breeds.PEP.white
	local body: List = {}
	block(body, "dog_body", fur, v(0.26, 0.23, 0.3), v(0, 0.3, -0.13))
	block(body, "dog_waist", fur, v(0.235, 0.205, 0.26), v(0, 0.305, 0.12))
	block(body, "dog_rump", fur, v(0.26, 0.225, 0.18), v(0, 0.305, 0.28))
	block(body, "dog_belly", white, v(0.2, 0.03, 0.46), v(0, 0.19, 0.04))
	block(body, "dog_blaze", white, v(0.17, 0.2, 0.03), v(0, 0.3, -0.285))
	block(body, "dog_neck", fur, v(0.16, 0.24, 0.16), v(0, 0.45, -0.25), v(-0.3, 0, 0))
	block(body, "dog_bib", white, v(0.12, 0.2, 0.02), v(0, 0.43, -0.328), v(-0.3, 0, 0))
	collar(body, tint, 0.205, 0.45, -0.25, 0.3)
	local head: List = {}
	block(head, "dog_head", fur, v(0.24, 0.2, 0.17), v(0, 0.61, -0.31))
	block(head, "dog_face", fur, v(0.246, 0.19, 0.07), v(0, 0.606, -0.4))
	block(head, "dog_stripe", white, v(0.06, 0.12, 0.012), v(0, 0.645, -0.439))
	block(head, "dog_cheeks", white, v(0.2, 0.08, 0.05), v(0, 0.555, -0.425))
	block(head, "dog_muzzle", white, v(0.14, 0.105, 0.12), v(0, 0.569, -0.49))
	block(head, "dog_snout", white, v(0.1, 0.078, 0.09), v(0, 0.565, -0.585))
	block(head, "dog_nose", Millie.DARK, v(0.063, 0.045, 0.036), v(0, 0.595, -0.63))
	eyes(head, 0.07, 0.65, -0.436, white)
	local one, toe = leg(fur, white, 0.2, 0.076, 0.07)
	return {
		body = body,
		head = head,
		ears = upright("dog_ear", fur, 0.075, 0.7, -0.31, 0.2),
		leg = one,
		toe = toe,
		hips = hips(0.085, 0.2, -0.2, 0.28),
		tail = tail({ { 0.05, 0.07, 0, fur }, { 0.035, 0.05, 0.1, white } }),
		neck = v(0, 0.47, -0.26),
		tail_root = v(0, 0.38, 0.36),
		tail_lift = 0.6,
		crown = 0.71,
		head_z = -0.32,
	}
end

local function pipa(tint: string?): Millie.Millie
	local c = Breeds.PIPA
	local body: List = {}
	-- A deep chest, a waist tucked high, and stripes over her back.
	block(body, "dog_body", c.fur, v(0.18, 0.25, 0.27), v(0, 0.52, -0.13))
	block(body, "dog_waist", c.fur, v(0.13, 0.14, 0.28), v(0, 0.57, 0.12))
	block(body, "dog_rump", c.fur, v(0.17, 0.19, 0.17), v(0, 0.55, 0.28))
	block(body, "dog_blaze", c.pale, v(0.104, 0.16, 0.02), v(0, 0.48, -0.268))
	for _, s in
		{
			{ 0.186, 0.17, 0.563, -0.2 },
			{ 0.186, 0.2, 0.548, -0.12 },
			{ 0.186, 0.15, 0.573, -0.04 },
			{ 0.136, 0.1, 0.593, 0.05 },
			{ 0.136, 0.12, 0.583, 0.13 },
			{ 0.176, 0.13, 0.583, 0.23 },
			{ 0.176, 0.1, 0.598, 0.31 },
		}
	do
		block(body, "dog_stripe", c.stripe, v(s[1], s[2], 0.03), v(0, s[3], s[4]))
	end
	block(body, "dog_neck", c.fur, v(0.1, 0.3, 0.11), v(0, 0.69, -0.28), v(-0.45, 0, 0))
	collar(body, tint, 0.15, 0.68, -0.275, 0.45)
	local head: List = {}
	block(head, "dog_head", c.fur, v(0.17, 0.155, 0.17), v(0, 0.845, -0.35))
	block(head, "dog_face", c.pale, v(0.174, 0.145, 0.06), v(0, 0.843, -0.44))
	block(head, "dog_muzzle", c.pale, v(0.105, 0.085, 0.14), v(0, 0.816, -0.535))
	block(head, "dog_snout", c.pale, v(0.078, 0.064, 0.13), v(0, 0.803, -0.665))
	block(head, "dog_nose", Millie.DARK, v(0.054, 0.04, 0.034), v(0, 0.825, -0.735))
	eyes(head, 0.056, 0.875, -0.472, c.pale)
	-- Soft ears folded back along her neck.
	local ears = {}
	for _, side in { 1, -1 } do
		local list: List = {}
		block(
			list,
			"dog_ear",
			c.ear,
			v(0.03, 0.08, 0.11),
			v(side * 0.095, 0.865, -0.33),
			v(0, 0, side * 0.15)
		)
		block(
			list,
			"dog_ear_tip",
			c.ear,
			v(0.026, 0.11, 0.075),
			v(side * 0.105, 0.79, -0.3),
			v(0.35, 0, side * 0.1)
		)
		table.insert(ears, { pieces = list, hinge = v(side * 0.085, 0.9, -0.33) })
	end
	local one, toe = leg(c.fur, Millie.WHITE, 0.46, 0.056, 0.04)
	return {
		body = body,
		head = head,
		ears = ears,
		leg = one,
		toe = toe,
		hips = hips(0.062, 0.46, -0.19, 0.29),
		tail = tail({
			{ 0.15, 0.044, 0, c.fur },
			{ 0.14, 0.036, 0.15, c.fur },
			{ 0.12, 0.028, 0.3, c.pale },
		}),
		neck = v(0, 0.7, -0.29),
		tail_root = v(0, 0.6, 0.35),
		tail_lift = 0.45,
		crown = 0.9225,
		head_z = -0.36,
	}
end

local function lola(tint: string?): Millie.Millie
	local c = Breeds.LOLA
	local body: List = {}
	-- All puff: a round body on short thick legs, a big square head.
	block(body, "dog_body", c.fur, v(0.29, 0.26, 0.28), v(0, 0.36, -0.12))
	block(body, "dog_waist", c.fur, v(0.265, 0.235, 0.2), v(0, 0.365, 0.08))
	block(body, "dog_rump", c.fur, v(0.29, 0.26, 0.18), v(0, 0.365, 0.21))
	block(body, "dog_belly", c.shade, v(0.22, 0.03, 0.4), v(0, 0.23, 0.04))
	block(body, "dog_neck", c.fur, v(0.18, 0.22, 0.17), v(0, 0.51, -0.24), v(-0.3, 0, 0))
	collar(body, tint, 0.23, 0.51, -0.24, 0.3)
	local head: List = {}
	block(head, "dog_head", c.fur, v(0.31, 0.25, 0.23), v(0, 0.68, -0.31))
	block(head, "dog_topknot", c.fur, v(0.24, 0.05, 0.18), v(0, 0.822, -0.31))
	block(head, "dog_face", c.fur, v(0.25, 0.2, 0.05), v(0, 0.685, -0.44))
	block(head, "dog_muzzle", c.ear, v(0.2, 0.11, 0.09), v(0, 0.625, -0.5))
	block(head, "dog_beard", c.shade, v(0.17, 0.05, 0.075), v(0, 0.55, -0.49))
	block(head, "dog_nose", Millie.DARK, v(0.075, 0.055, 0.036), v(0, 0.665, -0.55))
	eyes(head, 0.072, 0.735, -0.466, c.fur)
	local ears = {}
	for _, side in { 1, -1 } do
		local list: List = {}
		block(
			list,
			"dog_ear",
			c.ear,
			v(0.05, 0.2, 0.15),
			v(side * 0.178, 0.67, -0.3),
			v(0, 0, side * 0.12)
		)
		table.insert(ears, { pieces = list, hinge = v(side * 0.155, 0.765, -0.3) })
	end
	local one, toe = leg(c.fur, c.ear, 0.26, 0.098, 0.06)
	return {
		body = body,
		head = head,
		ears = ears,
		leg = one,
		toe = toe,
		hips = hips(0.088, 0.26, -0.17, 0.21),
		tail = tail({
			{ 0.08, 0.08, 0, c.fur },
			{ 0.11, 0.125, 0.45, c.fur },
			{ 0.08, 0.09, 0.45, c.ear },
		}),
		neck = v(0, 0.52, -0.25),
		tail_root = v(0, 0.46, 0.28),
		tail_lift = 0.75,
		crown = 0.847,
		head_z = -0.31,
	}
end

local function duna(tint: string?): Millie.Millie
	local c = Breeds.DUNA
	local body: List = {}
	block(body, "dog_body", c.fur, v(0.19, 0.23, 0.27), v(0, 0.47, -0.13))
	block(body, "dog_waist", c.fur, v(0.15, 0.145, 0.28), v(0, 0.505, 0.12))
	block(body, "dog_rump", c.fur, v(0.18, 0.19, 0.17), v(0, 0.49, 0.28))
	-- White from her chin to her chest, along her belly and over her hips.
	block(body, "dog_blaze", c.white, v(0.13, 0.19, 0.025), v(0, 0.46, -0.27))
	block(body, "dog_belly", c.white, v(0.14, 0.025, 0.25), v(0, 0.35, -0.13))
	block(body, "dog_patch", c.white, v(0.186, 0.07, 0.09), v(0, 0.553, 0.27))
	block(body, "dog_patch", c.white, v(0.1, 0.012, 0.1), v(0, 0.582, 0.05))
	block(body, "dog_neck", c.fur, v(0.115, 0.28, 0.12), v(0, 0.63, -0.27), v(-0.4, 0, 0))
	block(body, "dog_bib", c.white, v(0.085, 0.24, 0.02), v(0, 0.61, -0.338), v(-0.4, 0, 0))
	collar(body, tint, 0.165, 0.62, -0.265, 0.4)
	local head: List = {}
	block(head, "dog_head", c.fur, v(0.185, 0.17, 0.16), v(0, 0.785, -0.33))
	block(head, "dog_face", c.fur, v(0.19, 0.16, 0.065), v(0, 0.783, -0.42))
	block(head, "dog_stripe", c.white, v(0.045, 0.11, 0.012), v(0, 0.81, -0.455))
	block(head, "dog_muzzle", c.white, v(0.12, 0.095, 0.13), v(0, 0.745, -0.51))
	block(head, "dog_snout", c.white, v(0.088, 0.07, 0.12), v(0, 0.74, -0.63))
	block(head, "dog_nose", Millie.DARK, v(0.058, 0.043, 0.036), v(0, 0.765, -0.695))
	eyes(head, 0.06, 0.82, -0.453, c.white)
	local one, toe = leg(c.fur, c.white, 0.4, 0.06, 0.1)
	return {
		body = body,
		head = head,
		ears = upright("dog_ear", c.fur, 0.058, 0.86, -0.33, 0.24),
		leg = one,
		toe = toe,
		hips = hips(0.065, 0.4, -0.19, 0.29),
		tail = tail({
			{ 0.14, 0.05, 0, c.fur },
			{ 0.13, 0.044, 0.15, c.fur },
			{ 0.08, 0.036, 0.25, c.white },
		}),
		neck = v(0, 0.64, -0.28),
		tail_root = v(0, 0.55, 0.35),
		tail_lift = 0.7,
		crown = 0.87,
		head_z = -0.34,
	}
end

local function mochi(tint: string?): Millie.Millie
	local c = Breeds.MOCHI
	local body: List = {}
	-- A small tank: all chest, a head as wide as she is, a stub of a tail.
	block(body, "dog_body", c.fur, v(0.3, 0.25, 0.26), v(0, 0.35, -0.11))
	block(body, "dog_waist", c.fur, v(0.24, 0.2, 0.2), v(0, 0.365, 0.08))
	block(body, "dog_rump", c.fur, v(0.255, 0.215, 0.16), v(0, 0.36, 0.2))
	block(body, "dog_belly", c.dark, v(0.2, 0.02, 0.36), v(0, 0.232, 0.02))
	block(body, "dog_blaze", c.white, v(0.15, 0.17, 0.02), v(0, 0.35, -0.245))
	block(body, "dog_neck", c.fur, v(0.19, 0.18, 0.17), v(0, 0.49, -0.2), v(-0.25, 0, 0))
	collar(body, tint, 0.24, 0.485, -0.2, 0.25)
	local head: List = {}
	block(head, "dog_head", c.fur, v(0.28, 0.22, 0.19), v(0, 0.65, -0.26))
	block(head, "dog_face", c.fur, v(0.27, 0.19, 0.05), v(0, 0.645, -0.365))
	block(head, "dog_muzzle", c.dark, v(0.17, 0.1, 0.07), v(0, 0.61, -0.415))
	block(head, "dog_jowls", c.dark, v(0.215, 0.07, 0.055), v(0, 0.58, -0.405))
	block(head, "dog_nose", Millie.DARK, v(0.075, 0.045, 0.03), v(0, 0.65, -0.455))
	eyes(head, 0.085, 0.7, -0.393, c.dark)
	-- Bat ears: tall and round-topped, not pointed.
	local ears = {}
	for _, side in { 1, -1 } do
		local list: List = {}
		local tip = v(0, 0, side * -0.1)
		local x = side * 0.088
		block(list, "dog_ear", c.fur, v(0.095, 0.12, 0.036), v(x, 0.81, -0.26), tip)
		block(list, "dog_ear_in", PINK, v(0.05, 0.1, 0.01), v(x, 0.81, -0.279), tip)
		block(
			list,
			"dog_ear_tip",
			c.fur,
			v(0.065, 0.04, 0.036),
			v(x + side * 0.01, 0.885, -0.26),
			tip
		)
		table.insert(ears, { pieces = list, hinge = v(x, 0.755, -0.26) })
	end
	local one, toe = leg(c.fur, c.white, 0.24, 0.08, 0.05)
	return {
		body = body,
		head = head,
		ears = ears,
		leg = one,
		toe = toe,
		hips = hips(0.095, 0.24, -0.16, 0.2),
		tail = tail({ { 0.045, 0.06, 0, c.fur } }),
		neck = v(0, 0.51, -0.21),
		tail_root = v(0, 0.42, 0.275),
		tail_lift = 0.5,
		crown = 0.76,
		head_z = -0.26,
	}
end

local function bruna(tint: string?): Millie.Millie
	local c = Breeds.BRUNA
	local body: List = {}
	-- A long coat to her elbows, a mop over her brows and a pale beard.
	block(body, "dog_body", c.fur, v(0.28, 0.27, 0.28), v(0, 0.43, -0.13))
	block(body, "dog_waist", c.fur, v(0.25, 0.24, 0.28), v(0, 0.435, 0.12))
	block(body, "dog_rump", c.fur, v(0.28, 0.265, 0.19), v(0, 0.435, 0.27))
	block(body, "dog_belly", c.dark, v(0.23, 0.06, 0.5), v(0, 0.29, 0.06))
	block(body, "dog_saddle", c.dark, v(0.2, 0.014, 0.4), v(0, 0.565, 0.08))
	block(body, "dog_blaze", c.pale, v(0.15, 0.2, 0.03), v(0, 0.42, -0.275))
	block(body, "dog_neck", c.fur, v(0.18, 0.27, 0.17), v(0, 0.6, -0.27), v(-0.35, 0, 0))
	collar(body, tint, 0.23, 0.6, -0.27, 0.35)
	local head: List = {}
	block(head, "dog_head", c.fur, v(0.27, 0.22, 0.19), v(0, 0.76, -0.33))
	block(head, "dog_face", c.fur, v(0.25, 0.18, 0.06), v(0, 0.75, -0.44))
	block(head, "dog_fringe", c.pale, v(0.19, 0.035, 0.1), v(0, 0.862, -0.43))
	block(head, "dog_muzzle", c.pale, v(0.18, 0.12, 0.12), v(0, 0.7, -0.52))
	block(head, "dog_snout", c.pale, v(0.14, 0.09, 0.07), v(0, 0.7, -0.605))
	block(head, "dog_beard", c.pale, v(0.15, 0.07, 0.13), v(0, 0.61, -0.54))
	block(head, "dog_nose", Millie.DARK, v(0.072, 0.052, 0.036), v(0, 0.735, -0.64))
	eyes(head, 0.074, 0.79, -0.468, c.pale)
	local ears = {}
	for _, side in { 1, -1 } do
		local list: List = {}
		block(
			list,
			"dog_ear",
			c.dark,
			v(0.045, 0.19, 0.12),
			v(side * 0.155, 0.75, -0.32),
			v(0, 0, side * 0.14)
		)
		table.insert(ears, { pieces = list, hinge = v(side * 0.135, 0.84, -0.32) })
	end
	local one, toe = leg(c.fur, c.white, 0.31, 0.09, 0.055)
	return {
		body = body,
		head = head,
		ears = ears,
		leg = one,
		toe = toe,
		hips = hips(0.088, 0.31, -0.18, 0.27),
		tail = tail({
			{ 0.12, 0.07, 0, c.fur },
			{ 0.13, 0.095, 0.15, c.fur },
			{ 0.09, 0.06, 0.25, c.pale },
		}),
		neck = v(0, 0.61, -0.28),
		tail_root = v(0, 0.52, 0.34),
		tail_lift = 0.55,
		crown = 0.875,
		head_z = -0.33,
	}
end

local function tito(tint: string?): Millie.Millie
	local c = Breeds.TITO
	local body: List = {}
	-- Tiny: mostly head, eyes and ears, on legs like matches.
	block(body, "dog_body", c.fur, v(0.17, 0.17, 0.2), v(0, 0.32, -0.08))
	block(body, "dog_waist", c.fur, v(0.13, 0.12, 0.18), v(0, 0.335, 0.08))
	block(body, "dog_rump", c.fur, v(0.15, 0.145, 0.12), v(0, 0.33, 0.18))
	block(body, "dog_blaze", c.white, v(0.09, 0.11, 0.02), v(0, 0.31, -0.185))
	block(body, "dog_neck", c.fur, v(0.11, 0.18, 0.11), v(0, 0.43, -0.16), v(-0.3, 0, 0))
	collar(body, tint, 0.155, 0.42, -0.157, 0.3)
	local head: List = {}
	block(head, "dog_head", c.fur, v(0.21, 0.175, 0.16), v(0, 0.57, -0.2))
	block(head, "dog_face", c.fur, v(0.2, 0.14, 0.04), v(0, 0.56, -0.29))
	block(head, "dog_muzzle", c.pale, v(0.095, 0.07, 0.075), v(0, 0.528, -0.335))
	block(head, "dog_nose", Millie.DARK, v(0.045, 0.035, 0.028), v(0, 0.55, -0.375))
	eyes(head, 0.062, 0.6, -0.312, c.pale)
	local one, toe = leg(c.fur, c.white, 0.26, 0.046, 0.04)
	return {
		body = body,
		head = head,
		ears = upright("dog_ear", c.fur, 0.07, 0.645, -0.2, 0.2),
		leg = one,
		toe = toe,
		hips = hips(0.055, 0.26, -0.13, 0.19),
		tail = tail({
			{ 0.08, 0.036, 0, c.fur },
			{ 0.08, 0.03, 0.4, c.fur },
			{ 0.05, 0.026, 0.5, c.pale },
		}),
		neck = v(0, 0.44, -0.17),
		tail_root = v(0, 0.38, 0.23),
		tail_lift = 0.8,
		crown = 0.6575,
		head_z = -0.2,
	}
end

local function perla(tint: string?): Millie.Millie
	local c = Breeds.PERLA
	local body: List = {}
	-- Small, square and white, a black saddle, a black and tan head.
	block(body, "dog_body", c.white, v(0.21, 0.21, 0.24), v(0, 0.39, -0.11))
	block(body, "dog_waist", c.white, v(0.17, 0.165, 0.22), v(0, 0.405, 0.09))
	block(body, "dog_rump", c.white, v(0.195, 0.19, 0.15), v(0, 0.4, 0.21))
	block(body, "dog_saddle", c.black, v(0.216, 0.1, 0.13), v(0, 0.451, -0.07))
	block(body, "dog_saddle", c.black, v(0.176, 0.09, 0.225), v(0, 0.4475, 0.09))
	block(body, "dog_neck", c.black, v(0.135, 0.24, 0.13), v(0, 0.54, -0.23), v(-0.35, 0, 0))
	block(body, "dog_bib", c.white, v(0.1, 0.2, 0.02), v(0, 0.51, -0.293), v(-0.35, 0, 0))
	collar(body, tint, 0.185, 0.53, -0.227, 0.35)
	local head: List = {}
	block(head, "dog_head", c.black, v(0.205, 0.175, 0.16), v(0, 0.68, -0.29))
	block(head, "dog_face", c.black, v(0.2, 0.15, 0.055), v(0, 0.675, -0.38))
	block(head, "dog_cheeks", c.tan, v(0.21, 0.07, 0.05), v(0, 0.633, -0.39))
	block(head, "dog_stripe", c.white, v(0.045, 0.11, 0.012), v(0, 0.7, -0.414))
	block(head, "dog_muzzle", c.tan, v(0.125, 0.09, 0.11), v(0, 0.64, -0.46))
	block(head, "dog_snout", c.white, v(0.095, 0.07, 0.07), v(0, 0.637, -0.545))
	block(head, "dog_nose", Millie.DARK, v(0.058, 0.043, 0.034), v(0, 0.665, -0.583))
	eyes(head, 0.063, 0.71, -0.408, c.tan)
	-- Set high, and folded forward at the tip.
	local ears = {}
	for _, side in { 1, -1 } do
		local list: List = {}
		local x = side * 0.078
		block(list, "dog_ear", c.black, v(0.07, 0.075, 0.04), v(x, 0.795, -0.29))
		block(
			list,
			"dog_ear_tip",
			c.black,
			v(0.076, 0.03, 0.095),
			v(x, 0.818, -0.335),
			v(-0.5, 0, 0)
		)
		table.insert(ears, { pieces = list, hinge = v(x, 0.765, -0.29) })
	end
	local one, toe = leg(c.white, c.white, 0.31, 0.058, 0.045)
	return {
		body = body,
		head = head,
		ears = ears,
		leg = one,
		toe = toe,
		hips = hips(0.068, 0.31, -0.16, 0.22),
		tail = tail({ { 0.09, 0.042, 0, c.black }, { 0.07, 0.034, 0.2, c.white } }),
		neck = v(0, 0.55, -0.24),
		tail_root = v(0, 0.47, 0.275),
		tail_lift = 0.9,
		crown = 0.7675,
		head_z = -0.29,
	}
end

local BUILD: { [string]: (string?) -> Millie.Millie } = {
	Millie = Millie.build,
	Pipa = pipa,
	Mochi = mochi,
	Bruna = bruna,
	Tito = tito,
	Perla = perla,
	Duna = duna,
	Pep = pep,
	Lola = lola,
}

-- The dog of this name (Goals.DOGS), Millie for one it does not know, with
-- a collar in tint.
function Breeds.build(name: string?, tint: string?): Millie.Millie
	return (BUILD[name or "Millie"] or Millie.build)(tint)
end

-- The tip of a dog's mouth: under the front of her muzzle. What she
-- carries goes there.
function Breeds.mouth(m: Millie.Millie): vector
	local tip = m.neck
	for _, p in m.head do
		if p.name == "dog_muzzle" or p.name == "dog_snout" then
			local front = p.at.z - p.size.z / 2
			if front < tip.z then
				tip = vector.create(0, p.at.y - p.size.y / 2, front)
			end
		end
	end
	return tip
end

return Breeds
