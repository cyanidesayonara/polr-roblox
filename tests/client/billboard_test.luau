--!strict
-- PR 18 playtest regression: two separate AlwaysOnTop BillboardGuis on the
-- same head overlap at high camera angles and Z-fight (flash). PairView must
-- stack the human's speech bubble and display name inside one BillboardGui.
local fs = require("@lune/fs")
local T = require("../lib/t")

T.test("human speech bubble and display name share one BillboardGui", function()
	local src = fs.readFile("src/client/pair_view.luau") .. fs.readFile("src/client/speech.luau")
	local count = 0
	for _ in string.gmatch(src, 'Instance%.new%(%s*"BillboardGui"%s*%)') do
		count += 1
	end
	-- One helper for the dog's bubble, one for the human's stacked overhead
	-- (or one shared helper), never two separate guis attached to human_head.
	local head_guis = 0
	for _ in string.gmatch(src, "Speech%.bubble%(head,") do
		head_guis += 1
	end
	for _ in string.gmatch(src, "Speech%.human%(head,") do
		head_guis += 1
	end
	T.ok(
		head_guis <= 1,
		`human head must not mount two separate BillboardGuis (found {head_guis}, total constructors {count})`
	)
	T.ok(
		string.find(src, "SizeOffset = Vector2.new(0, 0.5)", 1, true) ~= nil,
		"human overhead BillboardGui is bottom-anchored above the head"
	)
end)

return T
