--!strict
-- What the dogs and humans are put together from: plain parts nothing can
-- bump into, balls stretched to a size, the puffs they give off, and a pure
-- piece (src/client/city/piece.luau) as a part with its place on the figure.
local CityPiece = require("./city/piece")

local Figure = {}

local SHADOW_LEAST = 0.14 -- m along its longest side, for a part to cast one

export type Pure = CityPiece.Piece
export type Piece = {
	part: BasePart,
	offset: CFrame,
	turns: boolean?, -- with his head
}

function Figure.part(
	folder: Instance,
	name: string,
	color: Color3,
	size: Vector3,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Parent = folder
	return p
end

-- A ball stretched to its size: a Roblox Ball part is always round.
function Figure.round(folder: Instance, name: string, color: Color3, size: Vector3): Part
	local p = Figure.part(folder, name, color, size)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

function Figure.emitter(
	parent: Instance,
	name: string,
	color: Color3,
	size_start: number,
	speed: NumberRange,
	lifetime: NumberRange
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size_start),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Speed = speed
	e.Lifetime = lifetime
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = parent
	return e
end

-- A pure piece (Millie, WinterWear) as a part and its place on the figure.
function Figure.piece_on(folder: Folder, w: CityPiece.Piece): Piece
	local size = Vector3.new(w.size.x, w.size.y, w.size.z)
	local color = Color3.fromHex(w.color)
	local p = if w.shape == "ball"
		then Figure.round(folder, w.name, color, size)
		elseif w.shape == "cylinder" then Figure.part(
			folder,
			w.name,
			color,
			size,
			Enum.PartType.Cylinder
		)
		else Figure.part(folder, w.name, color, size)
	-- An eye's or a nose's shadow is lost in the head's.
	p.CastShadow = math.max(w.size.x, w.size.y, w.size.z) >= SHADOW_LEAST
	if w.material then
		p.Material = (Enum.Material :: any)[w.material]
	end
	local rot = w.rot or vector.zero
	return {
		part = p,
		offset = CFrame.new(w.at.x, w.at.y, w.at.z)
			* CFrame.fromEulerAnglesYXZ(rot.x, rot.y, rot.z),
	}
end

return Figure
