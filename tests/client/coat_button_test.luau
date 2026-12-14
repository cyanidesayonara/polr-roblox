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

return T
