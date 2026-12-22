--!strict
-- Tofu the cat, who has got out again, as in the first Path of Leash
-- Resistance. She sits on something with a view, and when a dog comes near
-- she jumps down, darts to the next perch and looks back; pressed along
-- perch by perch she is home, naps, and gets out again. Presentation only,
-- like the pigeons: the sim never sees her. Pure, so
-- tests/client/tofu_test.luau walks her route through the dressed city.
-- src/client/tofu_view.luau draws her.
local Piece = require("./piece")

local Tofu = {}

local SCARE = 2.6 -- m, flat: a dog this near sends her on
local SETTLE = 1.2 -- s on a perch before she can be sent on
local NAP = 40 -- s at home before she gets out again
local RUN_SPEED = 7.5 -- m/s
local JUMP_SECONDS = 0.34
local JUMP_ARC = 0.35 -- m over the higher end

-- at: where she sits; foot: the paving she jumps from and to.
export type Perch = { name: string, at: vector, foot: vector, facing: vector }

local SOUTH = vector.create(0, 0, 1)
Tofu.ROUTE = table.freeze({
	{
		name = "the east wall",
		at = vector.create(36, 1.2, 26),
		foot = vector.create(34.9, 0, 26),
		facing = vector.create(-1, 0, 0),
	},
	{
		name = "the south bench",
		at = vector.create(20.5, 0.85, 28.26),
		foot = vector.create(20.5, 0, 27.4),
		facing = SOUTH,
	},
	{
		name = "the fountain",
		at = vector.create(20.9, 0.83, 21.4),
		foot = vector.create(20.9, 0, 22.4),
		facing = SOUTH,
	},
	{
		name = "the west bench",
		at = vector.create(10.76, 0.85, 20.4),
		foot = vector.create(12, 0, 20.4),
		facing = vector.create(1, 0, 0),
	},
	{
		name = "the kiosk roof",
		at = vector.create(14.35, 2.48, 2.7),
		foot = vector.create(14.35, 0, 5.2),
		facing = SOUTH,
	},
	-- Home: her basket on the north wall, by the flower stall.
	{
		name = "home",
		at = vector.create(25.5, 1.24, 4),
		foot = vector.create(25.5, 0, 5.2),
		facing = vector.normalize(vector.create(1, 0, 0.5)),
	},
} :: { Perch })

export type Mode = "sit" | "dart" | "nap"

export type Tofu = {
	perch: number, -- where she is, or is going
	mode: Mode,
	at: vector, -- her feet
	facing: vector,
	timer: number, -- s in this mode
	from: number, -- the perch she left
	up: boolean, -- off the paving, mid jump
	stride: number, -- m run, for her legs
}

function Tofu.new(): Tofu
	local first = Tofu.ROUTE[1]
	return {
		perch = 1,
		mode = "sit",
		at = first.at,
		facing = first.facing,
		timer = 0,
		from = 1,
		up = false,
		stride = 0,
	}
end

local function flat(d: vector): vector
	return vector.create(d.x, 0, d.z)
end

-- Where she is t seconds after leaving perch a for b, whether she is mid
-- jump, and whether she has arrived.
function Tofu.dart(a: Perch, b: Perch, t: number): (vector, boolean, boolean)
	local run = vector.magnitude(b.foot - a.foot) / RUN_SPEED
	local function jump(p: vector, q: vector, u: number): vector
		local rise = math.max(p.y, q.y) + JUMP_ARC
		-- Through p, over rise and down to q.
		local y = if u < 0.5
			then p.y + (rise - p.y) * math.sin(u * math.pi)
			else q.y + (rise - q.y) * math.sin(u * math.pi)
		local g = p + (q - p) * u
		return vector.create(g.x, y, g.z)
	end
	if t < JUMP_SECONDS then
		return jump(a.at, a.foot, t / JUMP_SECONDS), true, false
	elseif t < JUMP_SECONDS + run then
		return a.foot + (b.foot - a.foot) * ((t - JUMP_SECONDS) / run), false, false
	elseif t < 2 * JUMP_SECONDS + run then
		return jump(b.foot, b.at, (t - JUMP_SECONDS - run) / JUMP_SECONDS), true, false
	end
	return b.at, false, true
end

local function leave(c: Tofu)
	c.from = c.perch
	c.perch = c.perch % #Tofu.ROUTE + 1
	c.mode = "dart"
	c.timer = 0
end

-- One frame. dogs: every dog's place. Returns the index of the dog that
-- sent her on this frame, if one did, and whether she just got home.
function Tofu.step(c: Tofu, dt: number, dogs: { vector }): (number?, boolean)
	c.timer += dt
	local here = Tofu.ROUTE[c.perch]
	if c.mode == "dart" then
		local at, up, there = Tofu.dart(Tofu.ROUTE[c.from], here, c.timer)
		local way = flat(at - c.at)
		if vector.magnitude(way) > 1e-3 then
			c.facing = vector.normalize(way)
			c.stride += vector.magnitude(way)
		end
		c.at, c.up = at, up
		if there then
			c.mode = if c.perch == #Tofu.ROUTE then "nap" else "sit"
			c.timer = 0
			c.facing = here.facing
			return nil, c.mode == "nap"
		end
		return nil, false
	elseif c.mode == "nap" then
		if c.timer >= NAP then
			leave(c)
		end
		return nil, false
	end
	local by: number?, near = nil, SCARE
	local closest, toward = math.huge, here.facing
	for i, d in dogs do
		local off = flat(d - c.at)
		local far = vector.magnitude(off)
		if far < near then
			by, near = i, far
		end
		if far < closest and far > 1e-3 then
			closest, toward = far, off / far
		end
	end
	-- She keeps an eye on the nearest dog.
	c.facing = toward
	if by and c.timer >= SETTLE then
		leave(c)
		return by, false
	end
	return nil, false
end

-- How she is drawn (PoLR 2's character sheet, in blocks): a calico, white
-- below, tan and grey above, pink ears and nose, yellow-green eyes, a pink
-- harness and a ringed tail. Placed standing, -z forward, from her feet.
Tofu.WHITE = "#f4f1ea"
Tofu.TAN = "#c9945e"
Tofu.GREY = "#77706c"
Tofu.PINK = "#e8a5a0"
Tofu.EYE = "#b9c24a"
Tofu.DARK = "#1b191d"
Tofu.HARNESS = "#d6408f"
Tofu.CUSHION = "#c8291f"
Tofu.WICKER = "#a9793f"

Tofu.HIP = vector.create(0, 0.13, 0.13) -- her body tips up about it to sit
Tofu.NECK = vector.create(0, 0.3, -0.2)
Tofu.TAIL_ROOT = vector.create(0, 0.27, 0.19)
Tofu.TAIL_LONG = 0.085 -- m, each ring
Tofu.LEGS = table.freeze({
	vector.create(-0.052, 0.23, -0.14),
	vector.create(0.052, 0.23, -0.14),
	vector.create(-0.052, 0.23, 0.14),
	vector.create(0.052, 0.23, 0.14),
})

export type Body = {
	body: { Piece.Piece },
	head: { Piece.Piece }, -- about NECK
	eyes: { Piece.Piece }, -- about NECK; shut while she naps
	leg: Piece.Piece, -- from its hip
	tail: { Piece.Piece }, -- each from its own root, -z back to the last
	basket: { Piece.Piece }, -- at home, from the wall's top
}

function Tofu.build(): Body
	local v = vector.create
	local function set(rows: { any }): { Piece.Piece }
		local list: { Piece.Piece } = {}
		for _, r in rows do
			Piece.make(list, r[1], r[5] or "block", r[3], r[4], r[2])
		end
		return list
	end
	local tail = {}
	for i = 1, 5 do
		local wide = if i == 5 then 0.05 else 0.058
		local color = if i % 2 == 0 then Tofu.GREY else Tofu.TAN
		tail[i] = { `cat_tail_{i}`, color, v(wide, wide, Tofu.TAIL_LONG + 0.01), v(0, 0, 0.043) }
	end
	local ears = {}
	for _, side in { -1, 1 } do
		table.insert(ears, { "cat_ear", Tofu.TAN, v(0.065, 0.08, 0.03), v(side * 0.065, 0.2, 0) })
		table.insert(
			ears,
			{ "cat_ear_in", Tofu.PINK, v(0.035, 0.05, 0.01), v(side * 0.065, 0.195, -0.018) }
		)
		table.insert(
			ears,
			{ "cat_cheek", Tofu.TAN, v(0.06, 0.07, 0.172), v(side * 0.076, 0.115, 0) }
		)
	end
	local head = {
		{ "cat_head", Tofu.WHITE, v(0.2, 0.16, 0.165), v(0, 0.08, 0) },
		{ "cat_crown", Tofu.GREY, v(0.08, 0.02, 0.13), v(0, 0.162, 0.02) },
		{ "cat_nape", Tofu.TAN, v(0.19, 0.13, 0.02), v(0, 0.09, 0.08) },
		{ "cat_muzzle", Tofu.WHITE, v(0.09, 0.05, 0.04), v(0, 0.04, -0.095) },
		{ "cat_nose", Tofu.PINK, v(0.03, 0.02, 0.012), v(0, 0.065, -0.118) },
	}
	table.move(ears, 1, #ears, #head + 1, head)
	local eyes = {}
	for _, side in { -1, 1 } do
		table.insert(
			eyes,
			{ "cat_eye", Tofu.EYE, v(0.046, 0.046, 0.012), v(side * 0.05, 0.095, -0.085) }
		)
		table.insert(
			eyes,
			{ "cat_pupil", Tofu.DARK, v(0.016, 0.04, 0.012), v(side * 0.048, 0.095, -0.09) }
		)
	end
	return {
		body = set({
			{ "cat_body", Tofu.WHITE, v(0.16, 0.15, 0.36), v(0, 0.215, 0) },
			{ "cat_saddle", Tofu.TAN, v(0.17, 0.09, 0.17), v(0, 0.252, 0.105) },
			{ "cat_patch", Tofu.GREY, v(0.175, 0.06, 0.07), v(0, 0.24, 0.12) },
			{ "cat_harness", Tofu.HARNESS, v(0.172, 0.162, 0.13), v(0, 0.215, -0.075) },
		}),
		head = set(head),
		eyes = set(eyes),
		leg = set({ { "cat_leg", Tofu.WHITE, v(0.05, 0.23, 0.055), v(0, -0.115, 0) } })[1],
		tail = set(tail),
		basket = set({
			{ "cat_basket", Tofu.WICKER, v(0.62, 0.1, 0.46), v(0, 0.05, 0) },
			{ "cat_cushion", Tofu.CUSHION, v(0.52, 0.03, 0.36), v(0, 0.1, 0) },
		}),
	}
end

return Tofu
