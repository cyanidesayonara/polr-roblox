--!strict
-- A dig, shown: soil flying out behind the dog who digs, and over the mound
-- your own dog has reached a sign that says which button digs, then fills
-- as she does. fetch_view.luau says who digs where.
local UserInputService = game:GetService("UserInputService")

local Treasures = require("./treasures")
local UiKit = require("./ui_kit")

local DigView = {}

local CLODS = 14 -- a dog's, thrown again and again
local RATE = 26 -- a second
local POP = 9 -- at once, as the treasure comes out
local FALL = 13 -- m/s^2
local OUT_MIN, OUT_MAX = 1.6, 3.4 -- m/s, away behind her
local UP_MIN, UP_MAX = 2.2, 3.8 -- m/s
local ASIDE = 1.1 -- m/s
local SIZE_MIN, SIZE_MAX = 0.09, 0.2 -- m
local AWAY = CFrame.new(0, -60, 0)
local HOLD: { [string]: string } = {
	Touch = "Hold PLANT",
	Gamepad = "Hold R2",
	KeyboardAndMouse = "Hold Space",
}
local SIGN_HIGH = 1.15 -- m over the mound
local WIDE, HIGH = 124, 28 -- px

export type Sign = { part: BasePart, gui: BillboardGui, fill: Frame, label: TextLabel }
type Clod = { part: BasePart, at: Vector3, speed: Vector3, flies: boolean }
type Soil = { clods: { Clod }, next: number, due: number }
export type DigView = {
	parent: Instance,
	soil: { [number]: Soil }, -- by player id
	sign: Sign,
}

local function unseen(parent: Instance, name: string): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.1, 0.1, 0.1)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function new_sign(parent: Instance): Sign
	local k = UiKit.tag_scale()
	local part = unseen(parent, "dig_sign")
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(WIDE * k, HIGH * k)
	gui.StudsOffsetWorldSpace = Vector3.new(0, SIGN_HIGH, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = part
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = UiKit.NAVY
	back.BorderSizePixel = 0
	UiKit.corner(back, 9)
	UiKit.stroke(back, UiKit.SAFFRON, 2, true)
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = UiKit.SAFFRON
	fill.BorderSizePixel = 0
	UiKit.corner(fill, 9)
	fill.Parent = back
	local label =
		UiKit.text(back, "", UDim2.fromScale(1, 0.76), UDim2.fromScale(0, 0.12), 17, UiKit.BOLD)
	label.ZIndex = 2
	gui.Parent = part
	return { part = part, gui = gui, fill = fill, label = label }
end

function DigView.new(parent: Instance): DigView
	return { parent = parent, soil = {}, sign = new_sign(parent) }
end

local function soil_of(view: DigView, id: number): Soil
	local s = view.soil[id]
	if s then
		return s
	end
	local clods = {}
	for i = 1, CLODS do
		local size = SIZE_MIN + (SIZE_MAX - SIZE_MIN) * (i - 1) / (CLODS - 1)
		local part = unseen(view.parent, "dig_clod") :: Part
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(size, size, size)
		part.Color = Color3.fromHex(if i % 2 == 0 then Treasures.SOIL else Treasures.CLOD)
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 0
		part.CFrame = AWAY
		table.insert(
			clods,
			{ part = part, at = AWAY.Position, speed = Vector3.zero, flies = false }
		)
	end
	s = { clods = clods, next = 1, due = 0 }
	view.soil[id] = s
	return s
end

local function between(a: number, b: number): number
	return a + (b - a) * math.random()
end

-- Throws the clod whose turn it is out of the ground at from.
local function throw(s: Soil, from: Vector3, back: Vector3)
	-- Five steps on, so big and small ones mix.
	s.next = (s.next + 4) % CLODS + 1
	local clod = s.clods[s.next]
	local aside = Vector3.new(-back.Z, 0, back.X) * between(-ASIDE, ASIDE)
	clod.at = from + Vector3.new(0, 0.1, 0)
	clod.speed = back * between(OUT_MIN, OUT_MAX)
		+ aside
		+ Vector3.new(0, between(UP_MIN, UP_MAX), 0)
	clod.flies = true
end

-- Every frame for each dog: mound is what she digs at, or nil; back the way
-- the soil flies, level.
function DigView.dig(view: DigView, id: number, mound: Vector3?, back: Vector3, dt: number)
	local s = view.soil[id]
	if mound then
		s = soil_of(view, id)
		s.due += RATE * dt
		while s.due >= 1 do
			s.due -= 1
			throw(s, mound + back * 0.3, back)
		end
	end
	if s == nil then
		return
	end
	for _, clod in s.clods do
		if not clod.flies then
			continue
		end
		clod.speed -= Vector3.new(0, FALL * dt, 0)
		clod.at += clod.speed * dt
		clod.flies = clod.at.Y > 0
		clod.part.CFrame = if clod.flies then CFrame.new(clod.at) else AWAY
	end
end

-- The treasure comes out of mound.
function DigView.pop(view: DigView, id: number, mound: Vector3)
	local s = soil_of(view, id)
	for i = 1, POP do
		local turn = 2 * math.pi * i / POP
		throw(s, mound, Vector3.new(math.cos(turn), 0, math.sin(turn)) * 0.6)
	end
end

function DigView.gone(view: DigView, id: number)
	local s = view.soil[id]
	if s then
		for _, clod in s.clods do
			clod.part:Destroy()
		end
		view.soil[id] = nil
	end
end

-- Your own dog's sign: over mound, or down when nil; done from 0 to 1 while
-- she digs, nil while she only stands there.
function DigView.say(view: DigView, mound: Vector3?, done: number?)
	local sign = view.sign
	sign.gui.Enabled = mound ~= nil
	if mound == nil then
		return
	end
	sign.part.CFrame = CFrame.new(mound)
	sign.fill.Size = UDim2.fromScale(done or 0, 1)
	sign.fill.Visible = (done or 0) > 0.08 -- under its corners it is a blot
	sign.label.Text = if done
		then "Digging!"
		else HOLD[UserInputService.PreferredInput.Name] or HOLD.KeyboardAndMouse
	sign.label.TextColor3 = if done and done > 0.5 then UiKit.NAVY else UiKit.CREAM
end

return DigView
