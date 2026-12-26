--!strict
-- What a pigeon looks like (src/client/city/pigeons.luau says where it is
-- and what it does): a plump grey body on pink legs, a green neck, a small
-- head with a beak, a fanned tail and two barred wings that lie along its
-- sides on the ground and open out to fly. A third over life size, or from
-- the play camera it is a speck. Every part of the flock moves in one call.
local Pigeons = require("./city/pigeons")

local PigeonView = {}

local SCALE = 1.35
local STAND = 0.2 -- m, the middle of its body over its feet
local LEG = 0.12 -- m
-- Body, wings, their bars and tail tip, neck: most are blue-grey, one is
-- white and one is brown, as in any flock.
local FEATHERS = {
	{ "#8f9aa8", "#aab4c0", "#39424e", "#3f7d6b" },
	{ "#6f7b8a", "#8b97a5", "#2b333d", "#5c4f86" },
	{ "#8f9aa8", "#aab4c0", "#39424e", "#5c4f86" },
	{ "#efece4", "#ffffff", "#b9b4a8", "#d9d2c4" },
	{ "#97684a", "#b98a68", "#5b3a27", "#7b4f3a" },
}
local BEAK, FEET, EYE = "#4a4038", "#e07a6a", "#e8762c"

local OPEN_RATE, TURN_RATE, NOD_RATE = 14, 9, 12 -- 1/s
local FLAP = math.rad(52)
local CLIMB = math.rad(26) -- nose up as it takes off, down as it lands
local PECK = math.rad(105) -- how far its neck tips to reach the ground
local PECK_BEAT = 7 -- rad/s

type Place = { part: BasePart, on: "body" | "neck" | "left" | "right" | "legs", at: CFrame }

export type Bird = {
	places: { Place },
	open: number, -- wings: 0 folded, 1 spread
	nod: number, -- neck: 0 up, 1 at the ground
	yaw: number?,
}

export type PigeonView = { birds: { Bird }, clock: number }

local function bit(
	parent: Instance,
	name: string,
	hex: string,
	size: Vector3,
	round: boolean
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = name == "pigeon_body"
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromHex(hex)
	p.Size = size * SCALE
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = parent
	return p
end

local function build(folder: Instance, i: number): Bird
	local f = FEATHERS[(i - 1) % #FEATHERS + 1]
	local places: { Place } = {}
	local function add(name: string, on: any, hex: string, size: Vector3, at: CFrame, box: boolean?)
		at = CFrame.new(at.Position * SCALE) * at.Rotation
		table.insert(places, { part = bit(folder, name, hex, size, not box), on = on, at = at })
	end
	local v, cf = Vector3.new, CFrame.new
	-- It faces -z.
	add("pigeon_body", "body", f[1], v(0.17, 0.17, 0.32), cf(0, 0, 0.01) * CFrame.Angles(0.2, 0, 0))
	local tail = cf(0, -0.02, 0.2) * CFrame.Angles(0.12, 0, 0)
	add("pigeon_tail", "body", f[3], v(0.1, 0.025, 0.16), tail, true)
	add("pigeon_neck", "neck", f[4], v(0.1, 0.17, 0.1), cf(0, 0.05, -0.02))
	add("pigeon_head", "neck", f[1], v(0.1, 0.1, 0.115), cf(0, 0.14, -0.035))
	add("pigeon_beak", "neck", BEAK, v(0.03, 0.025, 0.07), cf(0, 0.13, -0.11), true)
	add("pigeon_eyes", "neck", EYE, v(0.108, 0.028, 0.028), cf(0, 0.15, -0.055), true)
	-- A wing's span runs along x, out from its shoulder.
	for _, side in { "left", "right" } do
		local out = if side == "left" then -1 else 1
		add("pigeon_wing", side, f[2], v(0.3, 0.035, 0.17), cf(0.14 * out, 0, 0.03))
		add("pigeon_bar", side, f[3], v(0.045, 0.042, 0.13), cf(0.19 * out, 0, 0.04), true)
	end
	add("pigeon_legs", "legs", FEET, v(0.022, LEG, 0.022), cf(-0.04, LEG / 2, 0), true)
	add("pigeon_legs", "legs", FEET, v(0.022, LEG, 0.022), cf(0.04, LEG / 2, 0), true)
	return { places = places, open = 0, nod = 0, yaw = nil }
end

function PigeonView.new(parent: Instance, count: number): PigeonView
	local folder = Instance.new("Folder")
	folder.Name = "Pigeons"
	folder.Parent = parent
	local birds = {}
	for i = 1, count do
		table.insert(birds, build(folder, i))
	end
	return { birds = birds, clock = 0 }
end

local moved: { BasePart } = {}
local frames: { CFrame } = {}

function PigeonView.update(view: PigeonView, flock: { Pigeons.Bird }, dt: number)
	view.clock += dt
	table.clear(moved)
	table.clear(frames)
	for i, b in flock do
		local bird = view.birds[i]
		local flying = b.mode == "fly"
		bird.open += ((if flying then 1 else 0) - bird.open) * (1 - math.exp(-OPEN_RATE * dt))
		local open = bird.open
		-- The flock's heading 0 faces +x; the figure faces -z.
		local want = -b.heading - math.pi / 2
		local yaw = bird.yaw or want
		local gap = (want - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += gap * (1 - math.exp(-TURN_RATE * dt))
		bird.yaw = yaw

		local beat = math.sin(view.clock * PECK_BEAT + i * 1.7)
		local nod = if b.mode == "peck" then math.clamp(beat * 1.6, 0, 1) else 0
		bird.nod += (nod - bird.nod) * (1 - math.exp(-NOD_RATE * dt))
		local climb = if flying then CLIMB * math.cos(b.fly_t * math.pi) else 0

		local ground = CFrame.new(b.at.x, b.at.y, b.at.z) * CFrame.Angles(0, yaw, 0)
		local dip = bird.nod
		local body = ground
			* CFrame.new(0, STAND * SCALE, 0)
			* CFrame.Angles(climb - 0.3 * dip, 0, 0)
		-- Walking, its head goes forward a beat at a time.
		local jerk = if b.mode == "walk" then 0.03 * math.sin(view.clock * 14 + i) else 0
		local neck = body
			* CFrame.new(0, 0.04 * SCALE, (-0.1 - jerk) * SCALE)
			* CFrame.Angles(-PECK * dip - 0.5 * open, 0, 0)
		local flap = FLAP * math.sin(b.flap) * open
		for _, p in bird.places do
			local on = body
			if p.on == "neck" then
				on = neck
			elseif p.on == "legs" then
				-- Tucked up under it in the air.
				on = body
					* CFrame.new(0, (-STAND + 0.09 * open) * SCALE, 0.05 * open)
					* CFrame.Angles(1.2 * open + 0.3 * dip, 0, 0)
			elseif p.on ~= "body" then
				local out = if p.on == "left" then -1 else 1
				local shut = 1 - open
				-- Folded: swung back along its side, and stood on edge.
				on = body
					* CFrame.new(0.075 * out * SCALE, (0.045 + 0.02 * open) * SCALE, -0.09 * SCALE)
					* CFrame.Angles(0, -1.45 * out * shut, 0)
					* CFrame.Angles(-1.15 * shut, 0, flap * out)
			end
			table.insert(moved, p.part)
			table.insert(frames, on * p.at)
		end
	end
	workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return PigeonView
