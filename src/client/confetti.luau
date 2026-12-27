--!strict
-- Paper confetti for a round's winner: thrown up, fluttering down and left
-- lying a moment. Flat parts moved in one engine call; none are there
-- between throws.
local Confetti = {}

local PAPERS = 16 -- a wave
local WAVES, WAVE_EVERY = 3, 0.7 -- s: a winner on the run gets some too
local PAPER = Vector3.new(0.12, 0.012, 0.08) -- m
local SECONDS = 5
local THROW, THROW_VARY = 3.2, 2.4 -- m/s up
local OUT = 1.9 -- m/s, the most, outward
local DRAG = 1.7 -- 1/s: paper soon slows
local FALL = 1.15 -- m/s, as it flutters down
local LIES = 0.07 -- m, over the paint and the soft shadows
local COLORS = {
	Color3.fromHex("#ffb020"),
	Color3.fromHex("#1fc9b7"),
	Color3.fromHex("#e5487a"),
	Color3.fromHex("#8bcb3c"),
	Color3.fromHex("#ff6b5a"),
}

export type Confetti = {
	parent: Instance,
	papers: { BasePart },
	from: { { at: Vector3, born: number } }, -- each paper's throw
	waves: number, -- thrown so far
	age: number,
}

function Confetti.new(parent: Instance): Confetti
	return { parent = parent, papers = {}, from = {}, waves = 0, age = 0 }
end

local function clear(c: Confetti)
	for _, p in c.papers do
		p:Destroy()
	end
	table.clear(c.papers)
	table.clear(c.from)
end

-- A number from 0 to 1 for paper i, scattered: k picks which of its own.
local function chance(i: number, k: number): number
	return (math.sin(i * 12.9898 + k * 78.233) * 43758.5453) % 1
end

-- Where paper i is, age seconds after it was thrown from at.
function Confetti.place(at: Vector3, i: number, age: number): CFrame
	local share = chance(i, 1)
	local slowed = (1 - math.exp(-DRAG * age)) / DRAG
	local up = (THROW + THROW_VARY * share) * slowed - FALL * math.max(0, age - 1 / DRAG)
	local y = math.max(LIES + i * 0.0004, at.Y + up)
	local out = OUT * math.sqrt(chance(i, 2)) * slowed
	local way = 2 * math.pi * chance(i, 3)
	local spot = Vector3.new(at.X + out * math.cos(way), y, at.Z + out * math.sin(way))
	if y <= LIES + i * 0.0004 then
		return CFrame.new(spot) * CFrame.Angles(0, way, 0)
	end
	local turn = age * (4 + 5 * share)
	return CFrame.new(spot) * CFrame.Angles(turn, way, turn * 0.7)
end

local function wave(c: Confetti, at: Vector3)
	c.waves += 1
	for _ = 1, PAPERS do
		local i = #c.papers + 1
		local p = Instance.new("Part")
		p.Name = "confetti"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = COLORS[i % #COLORS + 1]
		p.Size = PAPER
		p.CFrame = Confetti.place(at, i, 0)
		p.Parent = c.parent
		table.insert(c.papers, p)
		table.insert(c.from, { at = at, born = c.age })
	end
end

function Confetti.throw(c: Confetti, at: Vector3)
	clear(c)
	c.age, c.waves = 0, 0
	wave(c, at)
end

-- at: where the winner is now, for the waves still to come.
function Confetti.update(c: Confetti, dt: number, at: Vector3?)
	if #c.papers == 0 then
		return
	end
	c.age += dt
	if c.age >= SECONDS then
		clear(c)
		return
	end
	if at and c.waves < WAVES and c.age >= c.waves * WAVE_EVERY then
		wave(c, at)
	end
	local frames = {}
	for i, f in c.from do
		table.insert(frames, Confetti.place(f.at, i, c.age - f.born))
	end
	workspace:BulkMoveTo(c.papers, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Confetti
