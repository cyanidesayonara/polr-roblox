--!strict
-- What Fetch frenzy's things look like: a bone, a ball and a big stick, and
-- the mound a buried one sticks out of. Pure Luau; meters.
--
-- A bone, a ball or a stick is built round where a dog bites it, lying
-- along x: crosswise in her mouth. A mound is built from the ground up.
local Piece = require("./city/piece")

type Piece = Piece.Piece

local Treasures = {}

export type Look = "bone" | "ball" | "stick" | "buried_bone" | "buried_ball"

Treasures.SOIL = "#6e4526"
Treasures.CLOD = "#8b5a34"
Treasures.BONE = "#fff1d6"
Treasures.BALL = "#e5487a"
Treasures.BARK = "#7a4a26"
Treasures.CUT = "#f0cf96" -- where the stick broke
Treasures.LEAF = "#6fb52c"
Treasures.GLINT = "#ffb020"

Treasures.BALL_WIDE = 0.34
-- Its middle this high over the paving, lying there.
Treasures.REST = { bone = 0.2, ball = 0.26, stick = 0.24 }
-- From the tip of her mouth, front down -z, to its middle.
Treasures.GRIP = {
	bone = vector.create(0, 0, 0),
	ball = vector.create(0, 0.02, -0.08),
	stick = vector.create(0, 0, 0.02),
}
-- The bright disc under one lying in the open.
Treasures.DISC = { bone = 0.9, ball = 0.8, stick = 1.7 }

local v = vector.create

local function bone(list: { Piece }, name: string, at: vector, rot: vector?)
	local function on(p: vector): vector
		return at + Piece.turn(rot, p)
	end
	Piece.make(list, name, "cylinder", v(0.42, 0.11, 0.11), at, Treasures.BONE, nil, rot)
	for _, x in { -0.22, 0.22 } do
		for _, z in { -0.065, 0.065 } do
			local knob = v(0.17, 0.17, 0.17)
			Piece.make(list, name, "ball", knob, on(v(x, 0, z)), Treasures.BONE)
		end
	end
end

local function ball(list: { Piece }, name: string, at: vector, rot: vector?)
	local d = Treasures.BALL_WIDE
	Piece.make(list, name, "ball", v(d, d, d), at, Treasures.BALL)
	Piece.make(list, name, "cylinder", v(0.07, d + 0.012, d + 0.012), at, Treasures.BONE, nil, rot)
end

-- 1.5 m of branch, bent past the middle, with a twig still in leaf.
local function stick(list: { Piece })
	local bend = v(0, 0, 0.14)
	local bark, cut = Treasures.BARK, Treasures.CUT
	Piece.make(list, "stick", "cylinder", v(0.95, 0.13, 0.13), v(-0.27, 0, 0), bark)
	Piece.make(list, "stick", "cylinder", v(0.58, 0.105, 0.105), v(0.47, 0.04, 0), bark, nil, bend)
	Piece.make(list, "stick_cut", "cylinder", v(0.03, 0.105, 0.105), v(-0.75, 0, 0), cut)
	Piece.make(
		list,
		"stick_cut",
		"cylinder",
		v(0.03, 0.08, 0.08),
		v(0.762, 0.081, 0),
		cut,
		nil,
		bend
	)
	local twig = v(0, -0.5, 0.75)
	local foot = v(0.24, 0.02, 0)
	local function up(p: vector): vector
		return foot + Piece.turn(twig, p)
	end
	Piece.make(list, "twig", "cylinder", v(0.32, 0.055, 0.055), up(v(0.16, 0, 0)), bark, nil, twig)
	for _, side in { -1, 1 } do
		Piece.make(
			list,
			"leaf",
			"ball",
			v(0.22, 0.05, 0.13),
			up(v(0.32, 0, 0.09 * side)),
			Treasures.LEAF,
			nil,
			v(0, -0.5 - 0.6 * side, 0.5)
		)
	end
end

-- Dug-up soil, higher in the middle, with a few clods thrown about it.
local function mound(list: { Piece })
	Piece.make(list, "soil", "ball", v(0.96, 0.36, 0.96), v(0, 0, 0), Treasures.SOIL)
	for i, at in { v(0.42, 0.03, 0.16), v(-0.36, 0.03, 0.3), v(-0.12, 0.03, -0.46) } do
		local d = 0.24 - 0.03 * i
		Piece.make(list, "clod", "ball", v(d, d * 0.7, d), at, Treasures.CLOD)
	end
end

function Treasures.look(kind: string, buried: boolean): Look
	if buried then
		return if kind == "ball" then "buried_ball" else "buried_bone"
	end
	return kind :: Look
end

-- The pieces called "peek" are the end of the treasure that shows.
function Treasures.build(look: Look): { Piece }
	local list: { Piece } = {}
	if look == "bone" then
		bone(list, "bone", v(0, 0, 0))
	elseif look == "ball" then
		ball(list, "ball", v(0, 0, 0), v(0, 0.5, 0.3))
	elseif look == "stick" then
		stick(list)
	else
		mound(list)
		if look == "buried_ball" then
			ball(list, "peek", v(0, 0.2, 0), v(0, 0.5, 0.3))
		else
			bone(list, "peek", v(0.02, 0.24, 0), v(0, 0.4, 1.15))
		end
	end
	return list
end

return Treasures
