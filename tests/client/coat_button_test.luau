--!strict
-- PR 29 playtest regression: the top-right Coat button sat in a default
-- (CoreUISafeInsets) ScreenGui, 14 px below the top bar, where Roblox's own
-- name badge panel covers it. It must live inside the top bar instead, in a
-- ScreenGui using TopbarSafeInsets, which only Roblox's top bar controls
-- border and no core panel opens over.
local fs = require("@lune/fs")
local T = require("../lib/t")

T.test("coat button lives in the top bar safe area", function()
	local src = fs.readFile("src/client/coats.luau")
	T.ok(
		string.find(src, "ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets", 1, true) ~= nil,
		"CoatPicker ScreenGui must use ScreenInsets.TopbarSafeInsets"
	)
	T.ok(
		string.find(src, "IgnoreGuiInset = true", 1, true) == nil,
		"CoatPicker must not ignore the GUI inset"
	)
	T.ok(
		string.find(src, "UDim2.new(1, -14, 0, 14)", 1, true) == nil,
		"Coat button must not sit at the old below-top-bar corner offset"
	)
end)

-- Studio layout check, 2026-12-14: at 32 px tall the Coat button was under
-- the 44 px touch target on phones.
T.test("coat button is at least a 44 px touch target", function()
	local src = fs.readFile("src/client/coats.luau")
	local w, h = string.match(src, "btn%.Size = UDim2%.fromOffset%((%d+), (%d+)%)")
	T.ok(w ~= nil, "found the button size")
	T.ok(tonumber(h) :: number >= 44, `button is {h} px tall`)
	T.ok(tonumber(w) :: number >= 44, `button is {w} px wide`)
end)

return T
