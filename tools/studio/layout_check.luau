-- The HUD layout check (docs/TOOLING.md, Agent-run Studio checks).
--
-- In Studio, an agent pastes this whole file into the MCP server's
-- execute_luau with datamodel_type "Client" during a playtest: it reads
-- every shown button and text in PlayerGui and returns one line per
-- problem, or "layout clean". Under Lune, `game` is nil and requiring
-- this file returns the rules for tests/tools/layout_check_test.luau.
--
-- Screen coordinates: AbsolutePosition counts from below Roblox's top bar
-- for every ScreenGui, so screen y = AbsolutePosition.Y + GetGuiInset().Y
-- (checked in Studio 2026-12-14: the Coat button read -45 and sat at 13).
local Layout = {}

-- Touch targets below this many pixels on a side are hard for kids'
-- fingers (Roblox's own top bar buttons are 44).
Layout.MIN_TARGET = 44
-- Roblox's name badge panel opens under the top bar at the right edge
-- (the PR 29 playtest). Its size is not documented; this is the area it
-- covered at 1536 px wide, with a margin.
Layout.BADGE_W = 260
Layout.BADGE_H = 90
-- Roblox's own guis in PlayerGui, not ours.
Layout.SKIP = { Chat = true, BubbleChat = true, Freecam = true, TouchGui = true }

export type Screen = {
	w: number,
	h: number,
	bar: number, -- top bar height
	strip_x0: number, -- the top bar's free strip (GuiService.TopbarInset)
	strip_x1: number,
	touch: boolean,
}

export type Item = {
	name: string,
	gui: string,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	button: boolean,
	fits: boolean,
	text: string,
}

local function overlap(a: Item, b: Item): boolean
	return a.x0 < b.x1 - 1 and b.x0 < a.x1 - 1 and a.y0 < b.y1 - 1 and b.y0 < a.y1 - 1
end

local function rect(i: Item): string
	return string.format("(%d,%d)-(%d,%d)", i.x0, i.y0, i.x1, i.y1)
end

-- Every problem, one line each, sorted; empty when the layout is clean.
function Layout.check(s: Screen, items: { Item }): { string }
	local issues = {}
	local function add(line: string)
		table.insert(issues, line)
	end
	local badge = {
		name = "",
		gui = "",
		x0 = s.w - Layout.BADGE_W,
		y0 = s.bar,
		x1 = s.w,
		y1 = s.bar + Layout.BADGE_H,
		button = false,
		fits = true,
		text = "",
	}
	for _, i in items do
		if i.x0 < -1 or i.y0 < -1 or i.x1 > s.w + 1 or i.y1 > s.h + 1 then
			add(`offscreen: {i.name} {rect(i)} on a {s.w}x{s.h} screen`)
		end
		if not i.fits then
			add(`text does not fit: {i.name} "{i.text}"`)
		end
		if i.button then
			if i.y0 < s.bar and (i.x0 < s.strip_x0 or i.x1 > s.strip_x1) then
				add(`under Roblox's top bar buttons: {i.name} {rect(i)}`)
			end
			if overlap(i, badge) then
				add(`under Roblox's name badge panel: {i.name} {rect(i)}`)
			end
			if s.touch and math.min(i.x1 - i.x0, i.y1 - i.y0) < Layout.MIN_TARGET then
				add(`touch target under {Layout.MIN_TARGET} px: {i.name} {rect(i)}`)
			end
		end
	end
	for a = 1, #items do
		for b = a + 1, #items do
			local i, j = items[a], items[b]
			if i.gui ~= j.gui and overlap(i, j) then
				add(`overlap: {i.name} {rect(i)} and {j.name} {rect(j)}`)
			end
		end
	end
	table.sort(issues)
	return issues
end

-- Studio only: what the local player sees now.
function Layout.collect(): (Screen, { Item })
	local GuiService = game:GetService("GuiService")
	local UserInputService = game:GetService("UserInputService")
	local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local inset = GuiService:GetGuiInset()
	local vp = workspace.CurrentCamera.ViewportSize
	local strip = GuiService.TopbarInset
	local s: Screen = {
		w = vp.X,
		h = vp.Y,
		bar = inset.Y,
		strip_x0 = strip.Min.X,
		strip_x1 = strip.Max.X,
		touch = UserInputService.TouchEnabled,
	}
	local items = {}
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and not Layout.SKIP[g.Name] then
			for _, d in g:GetDescendants() do
				local shown = d:IsA("GuiObject")
				local up = d
				while shown and up ~= g do
					shown = up:IsA("GuiObject") and up.Visible
					up = up.Parent
				end
				local texty = d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")
				local text = if texty then d.Text else ""
				if shown and (d:IsA("GuiButton") or text ~= "") then
					local p, z = d.AbsolutePosition, d.AbsoluteSize
					if z.X > 0 and z.Y > 0 then
						table.insert(items, {
							name = g.Name .. string.sub(d:GetFullName(), #g:GetFullName() + 1),
							gui = g.Name,
							x0 = p.X,
							y0 = p.Y + inset.Y,
							x1 = p.X + z.X,
							y1 = p.Y + inset.Y + z.Y,
							button = d:IsA("GuiButton"),
							fits = if texty then d.TextFits else true,
							text = text,
						})
					end
				end
			end
		end
	end
	return s, items
end

function Layout.run(): string
	local s, items = Layout.collect()
	local issues = Layout.check(s, items)
	local head = string.format(
		"%dx%d, top bar %d, touch %s, %d items",
		s.w,
		s.h,
		s.bar,
		tostring(s.touch),
		#items
	)
	if #issues == 0 then
		return head .. ": layout clean"
	end
	return head .. "\n" .. table.concat(issues, "\n")
end

if game ~= nil then
	task.wait(4) -- let the HUD build after Play starts
	return Layout.run()
end
return Layout
