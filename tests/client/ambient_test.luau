--!strict
-- What the city does by itself (src/client/ambient.luau).
local Fake = require("../lib/fake_roblox") :: any
local Inst = require("../lib/fake_roblox_instance") :: any
local T = require("../lib/t")
local Types = require("../lib/fake_roblox_types") :: any

local FRAME = 1 / 60

T.test("lights over the pair thin out, those elsewhere stay, and all come back", function()
	local place = Fake.place({})
	local Ambient = Fake.load(place, "src/client/ambient.luau")
	local v3 = place.vector3
	local function bulb(x: number, y: number, z: number): any
		local p = Inst.Instance.new("Part")
		p.CFrame = Types.CFrame.new(x, y, z)
		p.Parent = place.workspace
		return p
	end
	local pair, camera = v3(20, 0, 20), v3(20, 13, 30)
	local over, far = bulb(20, 6.5, 25), bulb(8, 5, 8)
	local folder = Inst.Instance.new("Folder")
	folder.Parent = place.workspace
	local built = { folder = folder, fades = {}, airy = { over, far }, sways = {}, rest = {} }
	local a = Ambient.new(built, {})
	for _ = 1, 120 do
		Ambient.update(a, FRAME, camera, {}, { pair })
	end
	T.ok(over.LocalTransparencyModifier > 0.85, `over them: {over.LocalTransparencyModifier}`)
	T.ok(far.LocalTransparencyModifier == 0, "far from them")
	for _ = 1, 120 do
		Ambient.update(a, FRAME, camera + v3(0, 0, 60), {}, { pair + v3(0, 0, 60) })
	end
	T.ok(over.LocalTransparencyModifier < 0.02, "back once they have gone")
end)

return T
