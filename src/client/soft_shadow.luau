--!strict
-- The soft dark spot under a figure or the football. Roblox's own sun shadows are
-- faint smudges at this scale and a figure without one seems to float, so
-- each stands on two see-through ovals, the darker inside the wider.
-- Each view moves its own with everything else it draws.
local SoftShadow = {}

local COLOR = Color3.fromHex("#14203d") -- the palette's navy: shade is never grey
-- From the outside in: how big against the figure's footing, how
-- see-through, and how high its middle lies. All over the paint each round
-- puts on the stones, whose highest tops out at 0.052 m (loop_view.luau).
local LAYERS = {
	{ scale = 1.25, clear = 0.78, y = 0.056 },
	{ scale = 0.8, clear = 0.66, y = 0.062 },
}
local THICK = 0.004 -- m

export type Layer = { part: BasePart, offset: CFrame }

-- An oval wide (x) by long (z) meters, its middle z ahead of or behind the
-- figure's feet. Each layer goes at SoftShadow.ground(...) * offset.
function SoftShadow.new(
	folder: Instance,
	name: string,
	wide: number,
	long: number,
	z: number
): { Layer }
	local layers: { Layer } = {}
	for _, l in LAYERS do
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = COLOR
		p.Transparency = l.clear
		p.Size = Vector3.new(wide * l.scale, THICK, long * l.scale)
		-- A Cylinder part is always round; a sphere mesh takes any shape.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Parent = folder
		table.insert(layers, { part = p, offset = CFrame.new(0, l.y, z) })
	end
	return layers
end

-- Under a figure at `at` turned to yaw: flat on the stones, however it
-- bobs, leans or flies.
function SoftShadow.ground(at: Vector3, yaw: number): CFrame
	return CFrame.new(at.X, 0, at.Z) * CFrame.Angles(0, yaw, 0)
end

return SoftShadow
