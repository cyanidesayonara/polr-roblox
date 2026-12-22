--!strict
-- The city's small life, on this client only: pigeons that scatter from
-- dogs, Tofu the cat out for a walk, laundry and pennants in the breeze, the fountain's jet and tree
-- canopies that fade while they hide this player's pair. Nothing here
-- touches the sim.
local CityView = require("./city_view")
local Pigeons = require("./city/pigeons")
local TofuView = require("./tofu_view")

local Ambient = {}

local SWAY_EVERY = 1 / 30 -- s between sway updates
local SWAY_NEAR = 70 -- m from the camera: further parts keep still
local FADE_TO = 0.72 -- a canopy's transparency while it hides the pair
local FADE_EASE = 8 -- 1/s
local FADE_RADIUS = 2.6 -- m round a canopy's middle that counts as hiding
local GREY = Color3.fromHex("#8a8f8c")
local GREY_DARK = Color3.fromHex("#2e3438")
local NECK = Color3.fromHex("#5e8a6a")

type BirdView = { body: BasePart, head: BasePart, wings: { BasePart } }

export type Ambient = {
	built: CityView.Built,
	flock: Pigeons.Flock,
	birds: { BirdView },
	tofu: TofuView.TofuView,
	tofu_by: number?, -- the dog that last sent her on
	clock: number,
	sway_left: number,
	fade: { [BasePart]: number },
}

local function bit(
	parent: Instance,
	name: string,
	color: Color3,
	size: Vector3,
	round: boolean
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = parent
	return p
end

-- solids: the layout's sim solids, which the pigeons keep off.
function Ambient.new(built: CityView.Built, solids: { any }): Ambient
	local boxes = {}
	for _, s in solids do
		if s.kind.shape ~= "ground" and s.kind.id ~= "perimeter" then
			-- A solid turned by a quarter swaps its extents.
			local sideways = math.abs(math.sin(s.yaw)) > 0.5
			local hx = if sideways then s.half.z else s.half.x
			local hz = if sideways then s.half.x else s.half.z
			table.insert(boxes, {
				x0 = s.center.x - hx,
				x1 = s.center.x + hx,
				z0 = s.center.z - hz,
				z1 = s.center.z + hz,
			})
		end
	end
	local flock = Pigeons.new(42, { x0 = 4.8, x1 = 35.2, z0 = 4.8, z1 = 35.2 }, boxes)
	local folder = Instance.new("Folder")
	folder.Name = "Pigeons"
	folder.Parent = built.folder
	local birds = {}
	for i = 1, #flock.birds do
		local body = bit(folder, `pigeon_{i}`, GREY, Vector3.new(0.34, 0.2, 0.2), true)
		local head = bit(folder, "head", NECK, Vector3.new(0.12, 0.12, 0.12), true)
		local wings = {
			bit(folder, "wing", GREY_DARK, Vector3.new(0.22, 0.03, 0.3), false),
			bit(folder, "wing", GREY_DARK, Vector3.new(0.22, 0.03, 0.3), false),
		}
		table.insert(birds, { body = body, head = head, wings = wings })
	end
	return {
		built = built,
		flock = flock,
		birds = birds,
		tofu = TofuView.new(built.folder),
		tofu_by = nil,
		clock = 0,
		sway_left = 0,
		fade = {},
	}
end

local function draw_birds(a: Ambient)
	for i, b in a.flock.birds do
		local v = a.birds[i]
		local peck = if b.mode == "peck" then math.max(0, math.sin(a.clock * 9 + i)) * 0.07 else 0
		local base = CFrame.new(b.at.x, b.at.y + 0.13, b.at.z) * CFrame.Angles(0, -b.heading, 0)
		v.body.CFrame = base
		v.head.CFrame = base * CFrame.new(0.17, 0.1 - peck, 0)
		local open = if b.mode == "fly" then math.sin(b.flap) * 0.9 else 0
		local fold = if b.mode == "fly" then 0 else 0.02
		v.wings[1].CFrame = base
			* CFrame.new(-0.02, 0.07, 0.1 + fold)
			* CFrame.Angles(open, 0, 0)
			* CFrame.new(0, 0, 0.12)
		v.wings[2].CFrame = base
			* CFrame.new(-0.02, 0.07, -0.1 - fold)
			* CFrame.Angles(-open, 0, 0)
			* CFrame.new(0, 0, -0.12)
	end
end

local function sway(a: Ambient, camera: Vector3)
	local parts, frames = {}, {}
	local t = a.clock
	for kind, list in a.built.sways do
		for i, part in list do
			local rest = a.built.rest[part]
			if (rest.Position - camera).Magnitude > SWAY_NEAR then
				continue
			end
			local wobble
			if kind == "laundry" then
				wobble = CFrame.Angles(
					math.sin(t * 2.1 + i) * 0.18,
					0,
					math.sin(t * 1.3 + i * 0.7) * 0.05
				)
			elseif kind == "pennant" then
				wobble = CFrame.Angles(math.sin(t * 3 + i * 0.5) * 0.25, 0, 0)
			elseif kind == "leaves" then
				wobble = CFrame.new(0, math.sin(t * 0.8 + i) * 0.04, 0)
			elseif kind == "jet" then
				local s = 1 + math.sin(t * 6) * 0.12
				part.Size = Vector3.new(0.3, 0.55 * s, 0.3)
				wobble = CFrame.new(0, (s - 1) * 0.25, 0)
			else
				continue
			end
			table.insert(parts, part)
			table.insert(frames, rest * wobble)
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Distance from p to the segment a..b.
local function to_segment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (a + ab * t - p).Magnitude
end

local function fade(a: Ambient, dt: number, camera: Vector3, own: { Vector3 })
	local k = 1 - math.exp(-FADE_EASE * dt)
	for _, part in a.built.fades do
		local hides = false
		for _, p in own do
			if to_segment(part.Position, camera, p) < FADE_RADIUS then
				hides = true
				break
			end
		end
		local now = a.fade[part] or 0
		local want = if hides then FADE_TO else 0
		if math.abs(want - now) > 0.005 then
			now += (want - now) * k
			a.fade[part] = now
			part.LocalTransparencyModifier = now
		end
	end
end

-- dogs: every dog's place (the pigeons fear them all); own: this player's
-- dog and human, for the canopies. Returns how many pigeons each dog sent
-- up, by its index in dogs, and the dog that just saw Tofu home.
function Ambient.update(
	a: Ambient,
	dt: number,
	camera: Vector3,
	dogs: { Vector3 },
	own: { Vector3 }
): ({ [number]: number }, number?)
	a.clock += dt
	local threats = {}
	for _, d in dogs do
		table.insert(threats, vector.create(d.X, 0, d.Z))
	end
	local scared = Pigeons.step(a.flock, dt, threats)
	draw_birds(a)
	local by, home = TofuView.update(a.tofu, dt, threats)
	a.tofu_by = by or a.tofu_by
	a.sway_left -= dt
	if a.sway_left <= 0 then
		a.sway_left = SWAY_EVERY
		sway(a, camera)
	end
	fade(a, dt, camera, own)
	return scared, if home then a.tofu_by else nil
end

return Ambient
