--!strict
-- What a sniff finds, shown: gold puffs that run along the ground from your
-- dog's nose toward the treasure, and a column of light over it that can be
-- seen across the plaça. On this player's screen only.
local Scent = {}

local GOLD = Color3.fromHex("#ffb020")
local PUFFS = 12
local GAP = 0.75 -- m from one to the next
local FLOW = 5 -- m/s, how fast they run
local HIGH = 0.3 -- m over the paving
local WIDE = 0.2 -- m
local BEAM_HIGH, BEAM_WIDE = 6, 0.55 -- m
local EASE = 9 -- 1/s
local AWAY = CFrame.new(0, -60, 0)

export type Scent = {
	puffs: { BasePart },
	beam: BasePart,
	strength: number, -- 0 gone, 1 full
	at: Vector3, -- the treasure
	clock: number,
}

local function glow(parent: Instance, name: string, shape: Enum.PartType, size: Vector3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = GOLD
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.CFrame = AWAY
	p.Parent = parent
	return p
end

function Scent.new(parent: Instance): Scent
	local puffs = {}
	for _ = 1, PUFFS do
		table.insert(
			puffs,
			glow(parent, "scent", Enum.PartType.Ball, Vector3.new(WIDE, WIDE, WIDE))
		)
	end
	local tall = Vector3.new(BEAM_HIGH, BEAM_WIDE, BEAM_WIDE)
	return {
		puffs = puffs,
		beam = glow(parent, "scent_beam", Enum.PartType.Cylinder, tall),
		strength = 0,
		at = Vector3.zero,
		clock = 0,
	}
end

-- Every frame. nose: where the dog's mouth is; to: the treasure she smells,
-- or nil.
function Scent.update(s: Scent, nose: Vector3?, to: Vector3?, dt: number)
	s.clock += dt
	local on = nose ~= nil and to ~= nil
	if not on and s.strength == 0 then
		return
	end
	s.at = to or s.at
	s.strength += ((if on then 1 else 0) - s.strength) * (1 - math.exp(-EASE * dt))
	if not on and s.strength < 0.02 then
		s.strength = 0
		for _, p in s.puffs do
			p.Transparency = 1
			p.CFrame = AWAY
		end
		s.beam.Transparency = 1
		s.beam.CFrame = AWAY
		return
	end
	s.beam.Transparency = 1 - s.strength * (0.42 + 0.1 * math.sin(s.clock * 8))
	s.beam.CFrame = CFrame.new(s.at + Vector3.new(0, BEAM_HIGH / 2, 0))
		* CFrame.Angles(0, 0, math.pi / 2)
	if nose == nil then
		return
	end
	local from = Vector3.new(nose.X, 0, nose.Z)
	local way = Vector3.new(s.at.X, 0, s.at.Z) - from
	local far = way.Magnitude
	local dir = if far > 1e-3 then way / far else Vector3.zero
	local run = math.min(far, PUFFS * GAP)
	for i, p in s.puffs do
		local along = ((i - 1) * GAP + s.clock * FLOW) % (PUFFS * GAP)
		-- They come up out of the ground at her nose and thin out ahead.
		local fade = math.clamp(along / GAP, 0, 1) * (1 - along / (PUFFS * GAP))
		local side = 0.12 * math.sin(along * 3)
		p.Transparency = if along > run then 1 else 1 - s.strength * math.min(1, 1.6 * fade)
		p.CFrame = CFrame.new(
			from
				+ dir * along
				+ Vector3.new(-dir.Z * side, HIGH + 0.05 * math.sin(along * 5), dir.X * side)
		)
	end
end

return Scent
