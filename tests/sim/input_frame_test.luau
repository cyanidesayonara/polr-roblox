--!strict
-- InputFrame: quantized to 1/127, three bytes on the wire, and the same
-- frame back from them.
local InputFrame = require("../../src/sim/input_frame")
local T = require("../lib/t")

T.test("a frame is quantized and never longer than one", function()
	local f = InputFrame.make(3, 4)
	T.near(f.x, math.round(0.6 * 127) / 127, 1e-12, "x")
	T.near(f.z, math.round(0.8 * 127) / 127, 1e-12, "z")
	T.ok(InputFrame.length(f) <= 1 + 1 / 127, "length at most one")
end)

T.test("three bytes carry a frame exactly", function()
	for _, case in { { 0, 0, 0 }, { 1, 0, 1 }, { -0.7, 0.7, 3 }, { 0.123, -0.456, 2 } } do
		local f = InputFrame.make(case[1], case[2], case[3])
		local s = InputFrame.to_bytes(f)
		T.eq(#s, InputFrame.BYTES, "bytes")
		local g = InputFrame.from_bytes("xx" .. s, 3)
		T.ok(g.x == f.x and g.z == f.z and g.buttons == f.buttons, "the same frame back")
	end
end)

-- Found by the first long soak: a stick a hair left of center made -0,
-- which the bytes carry as 0, and atan2 tells them apart by a whole turn,
-- so a replay (or a server) stepped differently from the frame it was sent.
T.test("a frame's zeros come back with the same sign", function()
	for _, case in { { -0.001, 0.5 }, { 0.5, -0.001 }, { -0.003, -0.003 } } do
		local f = InputFrame.make(case[1], case[2])
		local g = InputFrame.from_bytes(InputFrame.to_bytes(f))
		T.eq(1 / f.x, 1 / g.x, `x of {case[1]}, {case[2]}`)
		T.eq(1 / f.z, 1 / g.z, `z of {case[1]}, {case[2]}`)
	end
end)

T.test("held reads the button bits", function()
	local f = InputFrame.make(0, 0, InputFrame.PLANT)
	T.ok(InputFrame.held(f, InputFrame.PLANT), "plant")
	T.ok(not InputFrame.held(f, InputFrame.SPRINT), "not sprint")
end)

return T
