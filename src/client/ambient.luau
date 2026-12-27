--!strict
-- The city's small life, on this client only: pigeons that scatter from
-- dogs, Tofu the cat out for a walk, laundry and pennants in the breeze, the fountain's jet and tree
-- canopies, strings of lights and pennants that fade while they hide this player's pair. Nothing here
-- touches the sim.
local CityView = require("./city_view")
local PigeonView = require("./pigeon_view")
local Pigeons = require("./city/pigeons")
local TofuView = require("./tofu_view")

local Ambient = {}

local SWAY_EVERY = 1 / 30 -- s between sway updates
local SWAY_NEAR = 70 -- m from the camera: further parts keep still
local FADE_TO = 0.72 -- a canopy's transparency while it hides the pair
local FADE_EASE = 8 -- 1/s
local FADE_RADIUS = 2.6 -- m round a canopy's middle that counts as hiding
-- Lights and pennants thin out from this far (m) to this near the line of
-- sight, and by this much.
local AIRY_FAR, AIRY_NEAR, AIRY_TO = 5, 2, 0.92
-- A drop from the spout: how long it flies (s), how far out it lands and how
-- high it rises (m), and how far under the spout the water is.
local DROP_TIME, DROP_OUT, DROP_UP, DROP_DOWN = 0.9, 0.95, 0.55, 0.7
local GOLDEN = math.rad(137.5) -- so no two in a row go the same way
local RIPPLE_EVERY, RIPPLE_WIDE = 2.4, 2.4 -- s, m across when it is gone
export type Ambient = {
	built: CityView.Built,
	flock: Pigeons.Flock,
	birds: PigeonView.PigeonView,
	tofu: TofuView.TofuView,
	tofu_by: number?, -- the dog that last sent her on
	clock: number,
	sway_left: number,
	fade: { [BasePart]: number },
}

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
	return {
		built = built,
		flock = flock,
		birds = PigeonView.new(built.folder, #flock.birds),
		tofu = TofuView.new(built.folder),
		tofu_by = nil,
		clock = 0,
		sway_left = 0,
		fade = {},
	}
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
			elseif kind == "drop" then
				local flown = t / DROP_TIME + i / #list
				local s = flown % 1
				local way = (math.floor(flown) * #list + i) * GOLDEN
				local out = DROP_OUT * s * (0.75 + 0.25 * math.sin(i * 2.3))
				-- Up and over: 0 at the spout, -DROP_DOWN at the water.
				local up = 4 * DROP_UP * s * (1 - s) - DROP_DOWN * s
				wobble = CFrame.new(out * math.cos(way), up, out * math.sin(way))
			elseif kind == "ripple" then
				-- Spreads from the spout and fades out.
				local grown = (t / RIPPLE_EVERY + i / #list) % 1
				local wide = 0.4 + (RIPPLE_WIDE - 0.4) * grown
				part.Size = Vector3.new(part.Size.X, wide, wide)
				part.Transparency = 0.6 + 0.4 * grown
				continue
			elseif kind == "jet" then
				local s = 1 + math.sin(t * 6) * 0.12
				part.Size = Vector3.new(0.16, 0.5 * s, 0.16)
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

local function ease(a: Ambient, part: BasePart, want: number, k: number)
	local now = a.fade[part] or 0
	if math.abs(want - now) > 0.005 then
		now += (want - now) * k
		a.fade[part] = now
		part.LocalTransparencyModifier = now
	end
end

-- What hangs overhead, thinned near the lines of sight to own.
local function thin_out(a: Ambient, camera: Vector3, own: { Vector3 })
	local k = 1 - math.exp(-FADE_EASE * SWAY_EVERY)
	for _, part in a.built.airy do
		local near, at = math.huge, part.CFrame.Position
		for _, p in own do
			near = math.min(near, to_segment(at, camera, p))
		end
		local thin = math.clamp((AIRY_FAR - near) / (AIRY_FAR - AIRY_NEAR), 0, 1)
		ease(a, part, AIRY_TO * thin, k)
	end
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
		ease(a, part, if hides then FADE_TO else 0, k)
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
	PigeonView.update(a.birds, a.flock.birds, dt)
	local by, home = TofuView.update(a.tofu, dt, threats)
	a.tofu_by = by or a.tofu_by
	a.sway_left -= dt
	if a.sway_left <= 0 then
		a.sway_left = SWAY_EVERY
		sway(a, camera)
		thin_out(a, camera, own)
	end
	fade(a, dt, camera, own)
	return scared, if home then a.tofu_by else nil
end

return Ambient
