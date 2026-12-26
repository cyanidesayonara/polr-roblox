--!strict
-- A leash as a round cord: a smooth curve through the rope's points, laid
-- with short links of one size, so none is ever resized and one BulkMoveTo
-- moves them all. Beams did not do: Roblox turns each flat strip to the
-- camera by itself, which notched the bends and frayed the coils.
local LeashView = {}

local LINK = 0.11 -- m, a link's length
local LAP = 0.015 -- m a link runs into the next, at least
local LINKS = 66 -- enough for a leash at its stretch cap, bends and all
local THICK = 0.055 -- m
-- The sim clips the leash inside the dog, at one height for all of them.
-- Drawn, it ends at her own collar, and this many points ease up to it; so
-- does its other end to your human's hand (leash_arm.luau).
local EASED = 6
-- The curve's handles are this much of the way to the next point: near a
-- circle's own round a pole, where the points lie up to a quarter turn apart.
local HANDLE = 0.36
-- Off a pole, the sim reels a slack leash in at up to 50 m/s. Drawn, what a
-- point moves past FASTEST it catches up with at CATCH_UP.
local FASTEST = 14 -- m/s, over a sprint and a throw
local CATCH_UP = 9 -- 1/s
local JUMP = 4 -- m in a frame: put somewhere else, not pulled there
local PARKED = CFrame.new(0, -60, 0) -- where links a short leash spares wait

export type LeashView = {
	folder: Folder,
	links: { BasePart },
	frames: { CFrame },
	was: { Vector3 }, -- the sim's points a frame ago
	behind: { Vector3 }, -- how far each is drawn from where the sim has it
	at: { Vector3 }, -- where each is drawn
	ways: { Vector3 }, -- which way the leash runs there
	longs: { number }, -- m of leash from each to the next
	used: number, -- links it takes now
}

function LeashView.new(color: Color3): LeashView
	local folder = Instance.new("Folder")
	folder.Name = "Leash"
	local view: LeashView = {
		folder = folder,
		links = {},
		frames = {},
		was = {},
		behind = {},
		at = {},
		ways = {},
		longs = {},
		used = 0,
	}
	for i = 1, LINKS do
		local p = Instance.new("Part")
		p.Name = "leash_link"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(LINK, THICK, THICK)
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = PARKED
		p.Parent = folder
		view.links[i] = p
		view.frames[i] = PARKED
	end
	folder.Parent = workspace
	return view
end

-- The pair's color, which her collar shares (docs/SERIES.md, The leash).
function LeashView.set_color(view: LeashView, color: Color3)
	for _, p in view.links do
		p.Color = color
	end
end

-- How far behind the sim to draw point i, now at p.
local function lag(view: LeashView, i: number, p: Vector3, dt: number): Vector3
	local was = view.was[i]
	view.was[i] = p
	if was == nil then
		return Vector3.zero
	end
	local by = p - was
	local far = vector.magnitude(by :: any)
	if far > JUMP then
		return Vector3.zero
	end
	local behind = view.behind[i] * math.exp(-CATCH_UP * dt)
	local most = FASTEST * dt
	if far > most then
		behind -= by * ((far - most) / far)
	end
	return behind
end

-- Where the leash is t of the way, 0 to 1, from point i to the next.
local function on_curve(view: LeashView, i: number, t: number): Vector3
	local a, d = view.at[i], view.at[i + 1]
	local reach = (d - a).Magnitude * HANDLE
	local b, c = a + view.ways[i] * reach, d - view.ways[i + 1] * reach
	local s = 1 - t
	return a * (s * s * s) + b * (3 * s * s * t) + c * (3 * s * t * t) + d * (t * t * t)
end

-- A link from a to b, a cylinder's length being its X.
local function link(a: Vector3, b: Vector3): CFrame
	local d = b - a
	if d.Magnitude < 1e-4 then
		return CFrame.new(a)
	end
	d = d.Unit
	local side = d:Cross(if math.abs(d.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
	return CFrame.fromMatrix((a + b) / 2, d, side:Cross(d), side)
end

-- Lays the links along the drawn points, evenly.
local function lay(view: LeashView)
	local at, ways, longs = view.at, view.ways, view.longs
	local last = #at
	local way = Vector3.xAxis
	for i = 1, last do
		local d = at[math.min(i + 1, last)] - at[math.max(i - 1, 1)]
		if d.Magnitude > 1e-3 then
			way = d.Unit
		end
		ways[i] = way
	end
	local total = 0
	for i = 1, last - 1 do
		local d = at[i + 1] - at[i]
		local far = d.Magnitude
		local reach = far * HANDLE
		-- A curve's length is about midway between its chord and its handles.
		local round = 2 * reach + (d - (ways[i] + ways[i + 1]) * reach).Magnitude
		longs[i] = (far + round) / 2
		total += longs[i]
	end
	local used = math.clamp(math.ceil(total / (LINK - LAP)), 1, LINKS)
	local frames = view.frames
	local from, i, gone = at[1], 1, 0
	for k = 1, used do
		local to = at[last]
		if k < used then
			local along = total * k / used
			while i < last - 1 and gone + longs[i] < along do
				gone += longs[i]
				i += 1
			end
			to = on_curve(view, i, math.clamp((along - gone) / math.max(longs[i], 1e-6), 0, 1))
		end
		frames[k] = link(from, to)
		from = to
	end
	for k = used + 1, view.used do
		frames[k] = PARKED
	end
	view.used = used
	workspace:BulkMoveTo(view.links, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- clip: where it clips to her collar, on screen, and grip: the hand that
-- holds it; points are left alone. dt: since the last frame.
function LeashView.update(
	view: LeashView,
	points: { Vector3 },
	clip: Vector3,
	grip: Vector3,
	dt: number
)
	local last = #points
	local off, held = clip - points[1], grip - points[last]
	for i = 1, last do
		local behind = lag(view, i, points[i], dt)
		view.behind[i] = behind
		local p = points[i]
		if i <= EASED then
			local t = 1 - (i - 1) / EASED
			p += off * (t * t * (3 - 2 * t))
		end
		if last - i < EASED then
			local t = 1 - (last - i) / EASED
			p += held * (t * t * (3 - 2 * t))
		end
		view.at[i] = if i > 1 and i < last then p + behind else p
	end
	lay(view)
end

function LeashView.destroy(view: LeashView)
	view.folder:Destroy()
end

return LeashView
