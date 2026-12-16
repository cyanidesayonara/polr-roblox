--!strict
-- Embolic (Tangle) on the plaça (docs/rounds/tangle.md): the splash ring
-- round the fountain, where a flung human scores 10, shown only while a
-- Tangle round is on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TangleRound = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("tangle_round"))

local TangleView = {}

local TURQUOISE = Color3.fromHex("#1fc9b7")
local RING_HEIGHT = 0.04 -- m: a painted ring, flush with the stones

export type TangleView = { ring: Part }

function TangleView.new(parent: Instance): TangleView
	local ring = Instance.new("Part")
	ring.Name = "SplashRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = TURQUOISE
	ring.Transparency = 1
	local d = TangleRound.SPLASH_RADIUS * 2
	ring.Size = Vector3.new(RING_HEIGHT, d, d)
	local c = TangleRound.FOUNTAIN
	ring.CFrame = CFrame.new(c.x, RING_HEIGHT / 2 + 0.01, c.z) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = parent
	return { ring = ring }
end

-- on: a Tangle round is being played (or its scoreboard shows).
function TangleView.show(view: TangleView, on: boolean)
	view.ring.Transparency = if on then 0.55 else 1
end

return TangleView
