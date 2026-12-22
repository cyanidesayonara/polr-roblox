--!nocheck
-- Lays out a fake Roblox place's interface as Roblox would: every visible
-- box in pixels on a given device, with its words fitted line by line. The
-- headless game (tests/lib/fake_roblox.luau) reads AbsoluteSize from here,
-- tests/lib/gui_check.luau looks for trouble in it, and tools/photo.luau
-- draws it. Covers what src/client uses: anchors, scale and offset, UIScale,
-- UIPadding, UIListLayout, UIGridLayout, rotation, ZIndex, TextScaled with
-- its size limits. Words are measured by font_widths.luau.
local Inst = require("./fake_roblox_instance")
local Types = require("./fake_roblox_types")
local Widths = require("./font_widths")

local Gui = {}

local MAX_SCALED = 100 -- px, as big as TextScaled gets

export type Device = {
	name: string,
	w: number,
	h: number,
	touch: boolean,
	top: number, -- px, Roblox's top bar
	bar_left: number, -- where the top bar's free strip starts
	side: number, -- px, the notch's safe margin at each side
	bottom: number, -- px, the home bar's
}

-- Screens to lay out on, in Roblox's pixels. The A06 is the size Studio's
-- simulator gave (src/client/invite_card.luau); the others are the devices'
-- own points, with the top bar and safe margins as near as is published.
Gui.DEVICES = {
	desktop = {
		name = "desktop",
		w = 1280,
		h = 720,
		touch = false,
		top = 58,
		bar_left = 164,
		side = 0,
		bottom = 0,
	},
	a06 = {
		name = "a06",
		w = 705,
		h = 338,
		touch = true,
		top = 58,
		bar_left = 164,
		side = 0,
		bottom = 0,
	},
	iphone_se = {
		name = "iphone_se",
		w = 667,
		h = 375,
		touch = true,
		top = 58,
		bar_left = 164,
		side = 0,
		bottom = 0,
	},
	iphone = {
		name = "iphone",
		w = 844,
		h = 390,
		touch = true,
		top = 58,
		bar_left = 211,
		side = 47,
		bottom = 21,
	},
	ipad = {
		name = "ipad",
		w = 1024,
		h = 768,
		touch = true,
		top = 58,
		bar_left = 164,
		side = 0,
		bottom = 0,
	},
} :: { [string]: Device }

export type Words = {
	lines: { string },
	size: number, -- px, the line's height
	weight: number,
	fits: boolean,
	x: number, -- the room they have, padding taken off
	y: number,
	w: number,
	h: number,
}

export type Box = {
	inst: any,
	gui: any, -- its ScreenGui or BillboardGui
	x: number, -- before its rotation
	y: number,
	w: number,
	h: number,
	rot: number, -- degrees, its parents' included
	scale: number, -- the UIScales over it, multiplied
	corner: number,
	words: Words?,
	clip: { x: number, y: number, w: number, h: number }?,
}

local function child_of(i, class: string)
	for _, c in rawget(i, "_children") do
		if rawget(c, "_class") == class then
			return c
		end
	end
	return nil
end

local WEIGHTS = { GothamBlack = 900, GothamBold = 700, GothamMedium = 500 }

local function wrap(
	text: string,
	size: number,
	weight: number,
	width: number
): ({ string }, boolean)
	local lines = {}
	local fits = true
	for _, paragraph in string.split(text, "\n") do
		local line = ""
		for _, word in string.split(paragraph, " ") do
			local longer = if line == "" then word else line .. " " .. word
			if line ~= "" and Widths.measure(longer, size, weight) > width then
				table.insert(lines, line)
				line = word
			else
				line = longer
			end
			if Widths.measure(word, size, weight) > width then
				fits = false
			end
		end
		table.insert(lines, line)
	end
	return lines, fits
end

-- The words of a TextLabel or TextButton in the room they have.
local function words_in(i, x: number, y: number, w: number, h: number, s: number): Words?
	local text = tostring(i.Text)
	if text == "" then
		return nil
	end
	local weight = WEIGHTS[i.Font.Name] or 500
	local function try(size: number, wrapped: boolean): ({ string }, boolean)
		local lines, fits
		if wrapped then
			lines, fits = wrap(text, size, weight, w)
		else
			lines, fits = string.split(text, "\n"), true
			for _, line in lines do
				fits = fits and Widths.measure(line, size, weight) <= w
			end
		end
		return lines, fits and #lines * size <= h + 0.5
	end
	local size, lines, fits
	if i.TextScaled then
		local limit = child_of(i, "UITextSizeConstraint")
		local most = if limit then math.min(limit.MaxTextSize, MAX_SCALED) else MAX_SCALED
		local least = if limit then limit.MinTextSize else 1
		size = math.floor(most * s)
		least = math.max(1, math.floor(least * s))
		lines, fits = try(size, true)
		while not fits and size > least do
			size -= 1
			lines, fits = try(size, true)
		end
	else
		size = i.TextSize * s
		lines, fits = try(size, i.TextWrapped)
	end
	return { lines = lines, size = size, weight = weight, fits = fits, x = x, y = y, w = w, h = h }
end

-- A UDim2's pixels in a parent of the given size, offsets scaled by s.
local function pixels(u, w: number, h: number, s: number): (number, number)
	return u.X.Scale * w + u.X.Offset * s, u.Y.Scale * h + u.Y.Offset * s
end

type Frame = { x: number, y: number, w: number, h: number, s: number, rot: number, clip: any }

local function turn(dx: number, dy: number, degrees: number): (number, number)
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	return dx * c - dy * s, dx * s + dy * c
end

local place_children

-- Lays out object i whose size and top left are settled, then its children.
-- at.x, at.y is where it sits before any rotation of its own.
local function put(out, gui, i, x, y, w, h, s, rot, clip)
	local own = rot + i.Rotation
	local pad = child_of(i, "UIPadding")
	local ix, iy, iw, ih = x, y, w, h
	if pad then
		local l = pad.PaddingLeft.Scale * w + pad.PaddingLeft.Offset * s
		local r = pad.PaddingRight.Scale * w + pad.PaddingRight.Offset * s
		local t = pad.PaddingTop.Scale * h + pad.PaddingTop.Offset * s
		local b = pad.PaddingBottom.Scale * h + pad.PaddingBottom.Offset * s
		ix, iy, iw, ih = x + l, y + t, math.max(0, w - l - r), math.max(0, h - t - b)
	end
	local corner = child_of(i, "UICorner")
	local radius = 0
	if corner then
		local c = corner.CornerRadius
		radius = math.min(c.Scale * math.min(w, h) + c.Offset * s, math.min(w, h) / 2)
	end
	local box: Box = {
		inst = i,
		gui = gui,
		x = x,
		y = y,
		w = w,
		h = h,
		rot = own,
		scale = s,
		corner = radius,
		clip = clip,
		z = i.ZIndex,
	}
	if i:IsA("TextLabel") or i:IsA("TextButton") then
		box.words = words_in(i, ix, iy, iw, ih, s)
	end
	table.insert(out, box)
	if i.ClipsDescendants then
		clip = { x = x, y = y, w = w, h = h }
	end
	place_children(out, gui, i, {
		x = ix,
		y = iy,
		w = iw,
		h = ih,
		s = s,
		rot = own,
		clip = clip,
		-- What the children turn round with it: this box's middle.
		mx = x + w / 2,
		my = y + h / 2,
	})
end

place_children = function(out, gui, parent, f)
	local kids = {}
	for order, c in rawget(parent, "_children") do
		if c:IsA("GuiObject") and c.Visible then
			local scale = child_of(c, "UIScale")
			local s = f.s * (if scale then scale.Scale else 1)
			local w, h = pixels(c.Size, f.w, f.h, f.s)
			local grow = s / f.s
			table.insert(kids, {
				i = c,
				order = order,
				w = w * grow,
				h = h * grow,
				s = s,
			})
		end
	end
	local list, grid = child_of(parent, "UIListLayout"), child_of(parent, "UIGridLayout")
	if list or grid then
		table.sort(kids, function(a, b)
			local la, lb = a.i.LayoutOrder, b.i.LayoutOrder
			return if la ~= lb then la < lb else a.order < b.order
		end)
	end
	if list then
		local gap = list.Padding.Scale * f.h + list.Padding.Offset * f.s
		local total = math.max(0, #kids - 1) * gap
		for _, k in kids do
			total += k.h
		end
		local way = { Left = 0, Top = 0, Center = 0.5, Right = 1, Bottom = 1 }
		local y = f.y + (f.h - total) * way[list.VerticalAlignment.Name]
		for _, k in kids do
			k.x = f.x + (f.w - k.w) * way[list.HorizontalAlignment.Name]
			k.y = y
			y += k.h + gap
		end
	elseif grid then
		local cw, ch = pixels(grid.CellSize, f.w, f.h, f.s)
		local gx, gy = pixels(grid.CellPadding, f.w, f.h, f.s)
		local across = math.max(1, math.floor((f.w + gx + 0.01) / (cw + gx)))
		for n, k in kids do
			k.w, k.h = cw, ch
			k.x = f.x + ((n - 1) % across) * (cw + gx)
			k.y = f.y + ((n - 1) // across) * (ch + gy)
		end
	else
		for _, k in kids do
			local px, py = pixels(k.i.Position, f.w, f.h, f.s)
			k.x = f.x + px - k.i.AnchorPoint.X * k.w
			k.y = f.y + py - k.i.AnchorPoint.Y * k.h
		end
	end
	-- Under a turned parent, a child's middle swings round the parent's.
	if f.rot ~= 0 then
		for _, k in kids do
			local dx, dy = turn(k.x + k.w / 2 - f.mx, k.y + k.h / 2 - f.my, f.rot)
			k.dx = f.mx + dx - k.w / 2 - k.x
			k.dy = f.my + dy - k.h / 2 - k.y
		end
	end
	table.sort(kids, function(a, b)
		local za, zb = a.i.ZIndex, b.i.ZIndex
		return if za ~= zb then za < zb else a.order < b.order
	end)
	for _, k in kids do
		put(out, gui, k.i, k.x + (k.dx or 0), k.y + (k.dy or 0), k.w, k.h, k.s, f.rot, f.clip)
	end
end

local function finish(out, gui)
	if gui.ZIndexBehavior.Name == "Global" then
		for n, b in out do
			b.n = n
		end
		table.sort(out, function(a, b)
			return if a.z ~= b.z then a.z < b.z else a.n < b.n
		end)
	end
	return out
end

local function device_of(gui): Device
	local p = rawget(gui, "_parent")
	while p do
		local d = rawget(p, "_device")
		if d then
			return d
		end
		p = rawget(p, "_parent")
	end
	return Gui.DEVICES.desktop
end

-- The area a ScreenGui lays out in: x, y, w, h.
function Gui.area(gui): (number, number, number, number)
	local d = device_of(gui)
	local insets = gui.ScreenInsets.Name
	if gui.IgnoreGuiInset or insets == "DeviceSafeInsets" then
		return d.side, 0, d.w - 2 * d.side, d.h - d.bottom
	elseif insets == "None" then
		return 0, 0, d.w, d.h
	elseif insets == "TopbarSafeInsets" then
		return d.bar_left, 0, d.w - d.side - d.bar_left, d.top
	end
	return d.side, d.top, d.w - 2 * d.side, d.h - d.top - d.bottom
end

-- The visible boxes of one ScreenGui, back to front.
function Gui.screen(gui): { Box }
	local out = {}
	if not gui.Enabled then
		return out
	end
	local x, y, w, h = Gui.area(gui)
	place_children(out, gui, gui, {
		x = x,
		y = y,
		w = w,
		h = h,
		s = 1,
		rot = 0,
		clip = nil,
		mx = 0,
		my = 0,
	})
	return finish(out, gui)
end

-- Every visible ScreenGui box in the place, back to front.
function Gui.all(place): { Box }
	local guis = {}
	for n, g in place.player_gui:GetChildren() do
		if g.ClassName == "ScreenGui" then
			table.insert(guis, { g = g, n = n })
		end
	end
	table.sort(guis, function(a, b)
		local da, db = a.g.DisplayOrder, b.g.DisplayOrder
		return if da ~= db then da < db else a.n < b.n
	end)
	local out = {}
	for _, g in guis do
		for _, b in Gui.screen(g.g) do
			table.insert(out, b)
		end
	end
	return out
end

-- Every billboard in front of the camera (name tags, bubbles), far to near.
function Gui.billboards(place): { Box }
	local camera = place.workspace.CurrentCamera
	local view = camera.ViewportSize
	local found = {}
	for _, root in { place.workspace, place.player_gui } do
		for _, g in root:GetDescendants() do
			if rawget(g, "_class") == "BillboardGui" and g.Enabled then
				local on = g.Adornee or g.Parent
				if on and on:IsA("BasePart") then
					local cam = camera.CFrame
					local at = on.CFrame.Position
						+ cam:VectorToWorldSpace(g.StudsOffset)
						+ g.StudsOffsetWorldSpace
					local p, seen = camera:WorldToViewportPoint(at)
					if seen then
						table.insert(found, { g = g, p = p })
					end
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.p.Z > b.p.Z
	end)
	local out = {}
	for _, f in found do
		-- Its Scale is in studs, its Offset in pixels.
		local stud = view.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2) / f.p.Z
		local size = f.g.Size
		local w = size.X.Scale * stud + size.X.Offset
		local h = size.Y.Scale * stud + size.Y.Offset
		local list = {}
		place_children(list, f.g, f.g, {
			x = f.p.X - w / 2 + f.g.SizeOffset.X * w,
			y = f.p.Y - h / 2 - f.g.SizeOffset.Y * h,
			w = w,
			h = h,
			s = 1,
			rot = 0,
			clip = nil,
			mx = 0,
			my = 0,
		})
		for _, b in finish(list, f.g) do
			table.insert(out, b)
		end
	end
	return out
end

-- AbsolutePosition and AbsoluteSize. A hidden object still has both in
-- Roblox; here it reads as if shown.
Inst.measure = function(i)
	if i.ClassName == "ScreenGui" then
		local x, y, w, h = Gui.area(i)
		return Types.v2(x, y), Types.v2(w, h)
	end
	local top = i
	while top and top.ClassName ~= "ScreenGui" do
		top = rawget(top, "_parent")
	end
	if top then
		local shown = {}
		local n = i
		while n ~= top do
			shown[n] = n.Visible
			rawget(n, "_props").Visible = true
			n = rawget(n, "_parent")
		end
		local boxes = Gui.screen(top)
		for o, v in shown do
			rawget(o, "_props").Visible = v
		end
		for _, b in boxes do
			if b.inst == i then
				return Types.v2(b.x, b.y), Types.v2(b.w, b.h)
			end
		end
	end
	return Types.v2(0, 0), Types.v2(0, 0)
end

return Gui
