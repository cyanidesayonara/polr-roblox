--!nocheck
-- Looks for trouble in what a player sees, in the boxes fake_gui.luau lays
-- out: words that do not fit or are too small to read, boxes off the edge of
-- the screen, buttons too small for a thumb, outlines left behind by faded
-- words, and controls lying over each other.
local Gui = require("./fake_gui")

local GuiCheck = {}

local THUMB = 40 -- px, the least a button may measure on a touch screen
local READABLE = 10 -- px, the least a line of words may be tall
local EDGE = 1 -- px a box may pass the screen's edge
local FAINT = 0.95 -- transparency past which words are gone
local OVERLAP = 60 -- px^2 two controls may share

local function name(b): string
	local i = b.inst
	local text = if b.words then i.Text else ""
	return `{b.gui.Name}/{i.Name}{if text ~= "" then ` "{text}"` else ""}`
end

local function painted(b): boolean
	local i = b.inst
	return i.BackgroundTransparency < FAINT or (b.words ~= nil and i.TextTransparency < FAINT)
end

-- Every fault on the place's screen now, as lines of text.
function GuiCheck.faults(place): { string }
	local camera = place.workspace.CurrentCamera.ViewportSize
	local touch = place.services.UserInputService.TouchEnabled
	local out = {}
	local controls = {}
	local modal_order = -1
	local boxes = Gui.all(place)
	-- An open menu covers the rest: only what is at or over it counts.
	for _, b in boxes do
		if b.gui.Name == "Menu" then
			modal_order = b.gui.DisplayOrder
		end
	end
	for _, b in boxes do
		local i = b.inst
		if b.words and i.TextTransparency >= FAINT then
			local stroke = i:FindFirstChildOfClass("UIStroke")
			if stroke and stroke.Enabled and stroke.Transparency < FAINT then
				table.insert(out, `{name(b)}: its words are gone, its outline is not`)
			end
		end
		if not painted(b) or b.gui.DisplayOrder < modal_order then
			continue
		end
		if b.words then
			if not b.words.fits then
				table.insert(out, `{name(b)}: the words do not fit`)
			elseif b.words.size < READABLE - 0.01 then
				table.insert(out, `{name(b)}: words {string.format("%.1f", b.words.size)} px tall`)
			end
		end
		-- The menu's dim is meant to run past every edge.
		if
			i.Name ~= "Dim"
			and (
				b.x < -EDGE
				or b.y < -EDGE
				or b.x + b.w > camera.X + EDGE
				or b.y + b.h > camera.Y + EDGE
			)
		then
			table.insert(out, `{name(b)}: off the screen`)
		end
		if i:IsA("GuiButton") and touch and math.min(b.w, b.h) < THUMB then
			table.insert(out, `{name(b)}: {math.floor(b.w)} by {math.floor(b.h)} px to tap`)
		end
		-- What sits straight on a ScreenGui, and every button, is a control.
		if i.Parent == b.gui or i:IsA("GuiButton") then
			table.insert(controls, b)
		end
	end
	for k, a in controls do
		for n = k + 1, #controls do
			local b = controls[n]
			-- A round's card covers the touch buttons for a moment, and lets
			-- touches through.
			local card = b.gui.Name == "RoundCard" and a.gui.Name == "LeashControls"
			if b.inst:IsDescendantOf(a.inst) or a.inst.Name == "Dim" or card then
				continue
			end
			local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
			local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
			if w > 0 and h > 0 and w * h > OVERLAP then
				table.insert(out, `{name(a)} lies under {name(b)}`)
			end
		end
	end
	return out
end

return GuiCheck
