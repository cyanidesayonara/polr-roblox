--!strict
-- Fetch frenzy on the plaça: mounds with a treasure sticking out (saffron
-- when sniffed), and bones, balls and 1.5 m sticks (treasures.luau) that
-- bob over a bright disc until a dog takes one in her mouth. Also what the
-- dogs do about them: a dog who digs turns to her mound, which shakes as the
-- treasure comes up (dig_view.luau), and one who sniffs puts her nose down
-- and, for this player, gets a trail to follow (scent.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FetchRound = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("fetch_round"))
local DigView = require("./dig_view")
local PairView = require("./pair_view")
local Scent = require("./scent")
local Sounds = require("./sounds")
local Treasures = require("./treasures")

local FetchView = {}

local GLINT = Color3.fromHex(Treasures.GLINT)
local SAFFRON = Color3.fromHex("#ffb020")

-- In the open: up and down this far (m) and round at these rates (rad/s).
local BOB, BOB_RATE = 0.07, 3.2
local SPIN = 0.9
local DISC_CLEAR = 0.4 -- how see-through the disc is
-- A buried one's end wriggles for WRIGGLE seconds of every WRIGGLE_EVERY.
local WRIGGLE, WRIGGLE_EVERY = 0.7, 2.8
local WRIGGLE_FAR = 0.22 -- rad
local HELD_Y = 0.58 -- m, for a dog not drawn yet
-- A dug mound shakes this far (m), sinks, and its treasure comes up.
local SHAKE, SHAKE_RATE = 0.03, 46
local SINKS, COMES_UP = 0.12, 0.2
-- She is drawn this far from the middle of the mound she digs, moved at
-- most so far from where she stands.
local DIG_FROM, DIG_MOVE = 0.62, 0.4 -- m
local MOVE_RATE = 14 -- 1/s
-- Her dig is shown at once, before the server's word on it comes back, but
-- the sign runs no further ahead of the server than this.
local AHEAD = 0.4
local SNIFFS = 1.1 -- s her nose is down
local ANSWER = 1 -- s within which a glint answers a bark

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
	dug: number, -- how far dug up, 0 to 1
	stirred: boolean, -- drawn off its rest
}

type Dog = { item: number, dug: number, sniffs: number, off: Vector3 }

export type FetchView = {
	folder: Folder,
	items: { [number]: Item },
	mouths: { [number]: CFrame }, -- by player id, as last drawn
	clock: number,
	own: number,
	playing: boolean,
	dogs: { [number]: Dog },
	told: { [number]: { dug: number, sniff: number, carries: boolean } }, -- by the server
	-- What a dog has just taken in her mouth, until main has shown it.
	took: { [number]: { kind: string, dug: boolean } },
	digs: DigView.DigView,
	scent: Scent.Scent,
	barked_at: number, -- on clock
	sniffed_at: number,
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
		dug = 0,
		stirred = false,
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

function FetchView.new(workspace_parent: Instance, own: number): FetchView
	local folder = Instance.new("Folder")
	folder.Name = "FetchItems"
	folder.Parent = workspace_parent

	return {
		folder = folder,
		items = {},
		mouths = {},
		clock = 0,
		own = own,
		playing = false,
		dogs = {},
		told = {},
		took = {},
		digs = DigView.new(folder),
		scent = Scent.new(folder),
		barked_at = -math.huge,
		sniffed_at = -math.huge,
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
	table.clear(view.told)
	table.clear(view.took)
	view.playing = false
end

-- shown: FetchHost.read's table. Returns whether a treasure glints for this
-- player's sniff.
function FetchView.update(view: FetchView, shown: any): boolean
	view.playing = shown.phase == "playing"
	local sniff_id = 0
	local told = {}
	for _, pl in shown.players do
		told[pl.id] = { dug = pl.dig_pct, sniff = pl.sniff_id, carries = false }
		local before = view.told[pl.id]
		local fresh = pl.sniff_id ~= 0 and before ~= nil and before.sniff ~= pl.sniff_id
		if pl.id == view.own then
			sniff_id = pl.sniff_id
			if fresh and view.clock - view.barked_at < ANSWER then
				view.sniffed_at = view.clock
			end
		elseif fresh and view.dogs[pl.id] then
			view.dogs[pl.id].sniffs = SNIFFS
		end
	end
	for _, it in shown.items do
		if told[it.carrier] then
			told[it.carrier].carries = true
		end
	end
	view.told = told

	local seen: { [number]: boolean } = {}
	for _, it in shown.items do
		seen[it.id] = true
		local look = Treasures.look(it.kind, it.buried)
		local item = view.items[it.id]
		if item and item.carrier == 0 and it.carrier ~= 0 then
			local dug = item.disc == nil
			view.took[it.carrier] = { kind = it.kind, dug = dug }
			if dug then
				DigView.pop(view.digs, it.carrier, item.at)
			end
		end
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

-- This player's dog barks. Returns what she says to it, if anything.
function FetchView.bark(view: FetchView): string?
	local told, dog = view.told[view.own], view.dogs[view.own]
	if not view.playing or told == nil or dog == nil or told.carries then
		return nil
	end
	view.barked_at = view.clock
	local wait = view.sniffed_at + FetchRound.SNIFF_COOLDOWN - view.clock
	if wait > 0 then
		return `Sniff in {math.ceil(wait)} s`
	end
	dog.sniffs = SNIFFS
	return "Sniff, sniff!"
end

-- The mound a dog at p can dig, as the server picks it (FetchRound.step).
local function mound_by(view: FetchView, p: Vector3): (number, Item?)
	local best, id, found = FetchRound.DIG_REACH, 0, nil
	for k, item in view.items do
		if item.disc == nil then
			local d = Vector3.new(item.at.X - p.X, 0, item.at.Z - p.Z).Magnitude
			if d <= best then
				best, id, found = d, k, item
			end
		end
	end
	return id, found
end

-- Every frame, before player id's pair is drawn: what she does here goes
-- into her pose.
function FetchView.pose(view: FetchView, id: number, pose: PairView.Pose, dt: number)
	local dog = view.dogs[id]
	if dog == nil then
		dog = { item = 0, dug = 0, sniffs = 0, off = Vector3.zero }
		view.dogs[id] = dog
	end
	local told = view.told[id]
	local near_id, near = 0, nil :: Item?
	if view.playing and told and not told.carries then
		near_id, near = mound_by(view, pose.dog_at)
	end
	local digs = near ~= nil and pose.planted
	local off = Vector3.zero
	if near and digs then
		dog.dug = if dog.item == near_id then dog.dug + dt / FetchRound.DIG_TIME else 0
		local done = math.clamp(dog.dug, 0, 0.97)
		near.dug = math.max(near.dug, done)
		local to = Vector3.new(near.at.X - pose.dog_at.X, 0, near.at.Z - pose.dog_at.Z)
		local far = to.Magnitude
		local ahead = if far > 0.2 then to / far else pose.dog_facing
		off = ahead * math.clamp(far - DIG_FROM, -DIG_MOVE, DIG_MOVE)
		pose.dog_facing = ahead
		DigView.dig(view.digs, id, near.at, -ahead, dt)
		Sounds.play("dig", near.at, id, nil, id == view.own)
	else
		dog.dug = 0
		DigView.dig(view.digs, id, nil, Vector3.zero, dt)
	end
	dog.item = if digs then near_id else 0
	dog.off = dog.off:Lerp(off, 1 - math.exp(-MOVE_RATE * dt))
	pose.dog_at += dog.off
	dog.sniffs = math.max(0, dog.sniffs - dt)
	pose.digs = digs
	pose.sniffs = dog.sniffs > 0 and not digs
	pose.carries = view.playing and told ~= nil and told.carries
	if id == view.own then
		pose.calls = pose.carries
		local done = if digs and told then math.min(dog.dug, told.dug + AHEAD, 0.97) else nil
		DigView.say(view.digs, if near then near.at else nil, done)
	end
end

-- Player id has gone.
function FetchView.gone(view: FetchView, id: number)
	view.dogs[id] = nil
	view.mouths[id] = nil
	DigView.gone(view.digs, id)
end

-- Every frame, once each dog is drawn.
function FetchView.draw(view: FetchView, dt: number)
	view.clock += dt
	table.clear(moved)
	table.clear(frames)
	for id, item in view.items do
		if item.disc == nil and (item.dug > 0 or item.stirred) then
			local dug = item.dug
			local shake = SHAKE * math.min(1, 4 * dug)
			local to = CFrame.new(
				item.at.X + shake * math.sin(view.clock * SHAKE_RATE),
				-SINKS * dug,
				item.at.Z + shake * math.cos(view.clock * SHAKE_RATE * 1.3)
			)
			for _, p in item.pieces do
				local up = if p.part.Name == "peek" then (SINKS + COMES_UP) * dug else 0
				move(p, to * CFrame.new(0, up, 0))
			end
			item.stirred = dug > 0
			item.dug = 0 -- the dogs say so again each frame
			continue
		end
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
	local told = view.told[view.own]
	local scented = if view.playing and told then view.items[told.sniff] else nil
	local mouth = view.mouths[view.own]
	Scent.update(
		view.scent,
		if mouth then mouth.Position else nil,
		if scented then scented.at else nil,
		dt
	)
	if #moved > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return FetchView
