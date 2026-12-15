--!strict
-- The HUD layout rules catch what playtests found by eye: the PR 29 Coat
-- button under Roblox's name badge, the clipped round banner and the two
-- overlapping controls hints (Studio check, 2026-12-14).
local Layout = require("../../tools/studio/layout_check")
local T = require("../lib/t")

local DESKTOP = { w = 1536, h = 1034, bar = 58, strip_x0 = 164, strip_x1 = 1536, touch = false }
local PHONE = { w = 705, h = 338, bar = 58, strip_x0 = 164, strip_x1 = 705, touch = true }

local function item(
	name: string,
	gui: string,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	extra: { [string]: any }?
)
	local i = {
		name = name,
		gui = gui,
		x0 = x0,
		y0 = y0,
		x1 = x1,
		y1 = y1,
		button = false,
		fits = true,
		text = "x",
	}
	for k, v in extra or {} do
		(i :: any)[k] = v
	end
	return i
end

local function has(issues: { string }, start: string): boolean
	for _, line in issues do
		if string.sub(line, 1, #start) == start then
			return true
		end
	end
	return false
end

T.test("the PR 29 Coat button below the top bar sits under the name badge", function()
	local coat = item("CoatPicker.TextButton", "CoatPicker", 1378, 72, 1522, 104, { button = true })
	T.ok(has(Layout.check(DESKTOP, { coat }), "under Roblox's name badge panel"), "flagged")
end)

T.test("the Coat button inside the top bar's free strip is clean on desktop", function()
	local coat = item("CoatPicker.TextButton", "CoatPicker", 1384, 13, 1528, 45, { button = true })
	T.eq(#Layout.check(DESKTOP, { coat }), 0, "clean")
end)

T.test("a button over Roblox's own top bar buttons is flagged", function()
	local b = item("X.Button", "X", 20, 10, 120, 50, { button = true })
	T.ok(has(Layout.check(DESKTOP, { b }), "under Roblox's top bar buttons"), "flagged")
end)

T.test("clipped text, overlap across guis and offscreen are flagged", function()
	local banner = item(
		"TagHud.TextLabel",
		"TagHud",
		608,
		70,
		928,
		118,
		{ fits = false, text = "Fetch frenzy: dig and bring!" }
	)
	local legend = item("TagHud.Legend", "TagHud", 14, 932, 484, 962)
	local hint = item("LeashHint.TextLabel", "LeashHint", 0, 948, 1536, 976)
	local off = item("Y.Label", "Y", 1500, 1000, 1600, 1040)
	local issues = Layout.check(DESKTOP, { banner, legend, hint, off })
	T.ok(has(issues, "text does not fit: TagHud.TextLabel"), "the banner")
	T.ok(has(issues, "overlap: TagHud.Legend"), "the two hints")
	T.ok(has(issues, "offscreen: Y.Label"), "offscreen")
end)

T.test("elements in one gui may overlap; small buttons fail only on touch", function()
	local back = item("Hud.Panel", "Hud", 10, 100, 200, 200)
	local inner = item("Hud.Panel.Text", "Hud", 20, 110, 190, 190)
	T.eq(#Layout.check(DESKTOP, { back, inner }), 0, "same gui")
	local small = item("Hud.Coat", "Hud", 300, 100, 444, 132, { button = true })
	T.eq(#Layout.check(DESKTOP, { small }), 0, "fine with a mouse")
	T.ok(has(Layout.check(PHONE, { small }), "touch target under 44 px"), "too small to tap")
end)

return T
