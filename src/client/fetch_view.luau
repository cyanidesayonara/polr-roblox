--!strict
-- Fetch frenzy on the plaça: mounds with a treasure sticking out (saffron
-- when sniffed), and bones, balls and 1.5 m sticks (treasures.luau) that
-- bob over a bright disc until a dog takes one in her mouth. Plus a compact
-- dig progress bar on the HUD while holding Plant on a spot.
local PairView = require("./pair_view")
local Treasures = require("./treasures")

local FetchView = {}

local GLINT = Color3.fromHex(Treasures.GLINT)
local NAVY = Color3.fromHex("#14203d")
local SAFFRON = Color3.fromHex("#ffb020")
local INK = Color3.fromHex("#f4f1ea")

-- In the open: up and down this far (m) and round at these rates (rad/s).
local BOB, BOB_RATE = 0.07, 3.2
local SPIN = 0.9
local DISC_CLEAR = 0.4 -- how see-through the disc is
-- A buried one's end wriggles for WRIGGLE seconds of every WRIGGLE_EVERY.
local WRIGGLE, WRIGGLE_EVERY = 0.7, 2.8
local WRIGGLE_FAR = 0.22 -- rad
local HELD_Y = 0.58 -- m, for a dog not drawn yet

type Placed = { part: BasePart, offset: CFrame, color: Color3 }

type Item = {
	folder: Folder,
	look: Treasures.Look,
	kind: string,
	pieces: { Placed },
	peeks: { Placed }, -- a buried one's end
	disc: BasePart?,
	at: Vector3,
	carrier: number, -- the player whose dog has it, or 0
	glint: boolean,
}

export type FetchView = {
	folder: Folder,
	items: { [number]: Item },
	mouths: { [number]: CFrame }, -- by player id, as last drawn
	clock: number,
	bar_bg: Frame,
	bar_fill: Frame,
}

local moved: { BasePart } = {}
local frames: { CFrame } = {}

local function move(p: Placed, to: CFrame)
	table.insert(moved, p.part)
	table.insert(frames, to * p.offset)
end

local function build(parent: Instance, id: number, kind: string, look: Treasures.Look): Item
	local folder = Instance.new("Folder")
	folder.Name = `item_{id}`
	local item: Item = {
		folder = folder,
		look = look,
		kind = kind,
		pieces = {},
		peeks = {},
		disc = nil,
		at = Vector3.zero,
		carrier = 0,
		glint = false,
	}
	for _, w in Treasures.build(look) do
		local p = PairView.piece_on(folder, w)
		local made = { part = p.part, offset = p.offset, color = p.part.Color }
		table.insert(item.pieces, made)
		if w.name == "peek" then
			table.insert(item.peeks, made)
		end
	end
	local wide = (Treasures.DISC :: any)[look]
	if wide then
		local disc = Instance.new("Part")
		disc.Name = "disc"
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.03, wide, wide)
		disc.Color = SAFFRON
		disc.Material = Enum.Material.SmoothPlastic
		disc.Transparency = DISC_CLEAR
		disc.Anchored = true
		disc.CanCollide = false
		disc.CanQuery = false
		disc.CanTouch = false
		disc.CastShadow = false
		disc.Parent = folder
		item.disc = disc
	end
	folder.Parent = parent
	return item
end

local function set_glint(item: Item, on: boolean)
	if item.glint == on then
		return
	end
	item.glint = on
	for _, p in item.pieces do
		if p.part.Name == "peek" then
			continue -- what sticks out keeps its own color on the gold
		end
		p.part.Color = if on then GLINT else p.color
		p.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

function FetchView.new(workspace_parent: Instance, player_gui: Instance): FetchView
	local folder = Instance.new("Folder")
	folder.Name = "FetchItems"
	folder.Parent = workspace_parent

	local gui = Instance.new("ScreenGui")
	gui.Name = "FetchHud"
	gui.ResetOnSpawn = false
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromOffset(180, 18)
	bg.AnchorPoint = Vector2.new(0.5, 1)
	bg.Position = UDim2.new(0.5, 0, 1, -28)
	bg.BackgroundColor3 = NAVY
	bg.Visible = false
	local bg_corner = Instance.new("UICorner")
	bg_corner.CornerRadius = UDim.new(0, 9)
	bg_corner.Parent = bg
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = SAFFRON
	fill.BorderSizePixel = 0
	local fill_corner = Instance.new("UICorner")
	fill_corner.CornerRadius = UDim.new(0, 9)
	fill_corner.Parent = fill
	fill.Parent = bg
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = INK
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.Text = "Digging..."
	label.Parent = bg
	bg.Parent = gui
	gui.Parent = player_gui

	return {
		folder = folder,
		items = {},
		mouths = {},
		clock = 0,
		bar_bg = bg,
		bar_fill = fill,
	}
end

-- Where the middle of an unburied thing goes: in the mouth of the dog who
-- has it as drawn on this screen (the message only says where she was when
-- it was sent), or bobbing over its disc.
local function place(view: FetchView, id: number, item: Item): CFrame
	if item.carrier ~= 0 then
		local mouth = view.mouths[item.carrier]
		if mouth == nil then
			return CFrame.new(item.at.X, HELD_Y, item.at.Z)
		end
		local grip = (Treasures.GRIP :: any)[item.kind]
		return mouth * CFrame.new(grip.x, grip.y, grip.z)
	end
	local high = (Treasures.REST :: any)[item.kind] + BOB * math.sin(view.clock * BOB_RATE + id)
	return CFrame.new(item.at.X, high, item.at.Z) * CFrame.Angles(0, view.clock * SPIN + id, 0)
end

function FetchView.clear(view: FetchView)
	for id, item in view.items do
		item.folder:Destroy()
		view.items[id] = nil
	end
	table.clear(view.mouths)
	view.bar_bg.Visible = false
end

-- shown: FetchHost.read's table; own: LocalPlayer.UserId. Returns whether
-- a treasure glints for this player's sniff.
function FetchView.update(view: FetchView, shown: any, own: number): boolean
	local sniff_id = 0
	local dig_pct = 0
	for _, pl in shown.players do
		if pl.id == own then
			sniff_id = pl.sniff_id
			dig_pct = pl.dig_pct
		end
	end
	view.bar_bg.Visible = shown.phase == "playing" and dig_pct > 0.01
	view.bar_fill.Size = UDim2.fromScale(math.clamp(dig_pct, 0, 1), 1)

	local seen: { [number]: boolean } = {}
	for _, it in shown.items do
		seen[it.id] = true
		local look = Treasures.look(it.kind, it.buried)
		local item = view.items[it.id]
		if item and item.look ~= look then
			item.folder:Destroy()
			item = nil :: any
		end
		local fresh = item == nil
		if fresh then
			item = build(view.folder, it.id, it.kind, look)
			view.items[it.id] = item
		end
		item.at = Vector3.new(it.x, 0, it.z)
		item.carrier = it.carrier
		set_glint(item, it.buried and it.id == sniff_id)
		local disc = item.disc
		if disc then
			disc.Transparency = if it.carrier ~= 0 then 1 else DISC_CLEAR
			disc.CFrame = CFrame.new(it.x, 0.03, it.z) * CFrame.Angles(0, 0, math.pi / 2)
		end
		-- Now, not at the next frame: a new part starts at the world's corner.
		if fresh or disc then
			local to = if disc then place(view, it.id, item) else CFrame.new(item.at)
			for _, p in item.pieces do
				p.part.CFrame = to * p.offset
			end
		end
	end
	for id, item in view.items do
		if not seen[id] then
			item.folder:Destroy()
			view.items[id] = nil
		end
	end
	return sniff_id ~= 0
end

-- Where player id's dog has her mouth this frame (PairView.mouth).
function FetchView.hold(view: FetchView, id: number, mouth: CFrame)
	view.mouths[id] = mouth
end

-- Every frame, once each dog is drawn.
function FetchView.draw(view: FetchView, dt: number)
	view.clock += dt
	table.clear(moved)
	table.clear(frames)
	for id, item in view.items do
		if item.disc == nil then
			local t = (view.clock + id * 0.37) % WRIGGLE_EVERY
			if t < WRIGGLE + 0.1 then
				-- Past WRIGGLE it is still again.
				local k = math.clamp(t / WRIGGLE, 0, 1)
				local lean = math.sin(k * 6 * math.pi) * (1 - k) * WRIGGLE_FAR
				local to = CFrame.new(item.at) * CFrame.Angles(lean, 0, lean * 0.6)
				for _, p in item.peeks do
					move(p, to)
				end
			end
			continue
		end
		local to = place(view, id, item)
		for _, p in item.pieces do
			move(p, to)
		end
	end
	if #moved > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return FetchView
