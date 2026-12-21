--!nocheck
-- The fake Roblox refuses what Roblox would (tests/lib/fake_roblox_check.luau):
-- if one of these slips through, the headless game proves less than it says.
local Check = require("../lib/fake_roblox_check")
local Fake = require("../lib/fake_roblox")
local Inst = require("../lib/fake_roblox_instance")
local T = require("../lib/t")

local Types = Fake.Types
local new = Inst.Instance.new

local function refuses(what: string, needle: string, fn: () -> ())
	T.test(`refuses {what}`, function()
		local ok, err = pcall(fn)
		T.ok(not ok, "it went through")
		T.ok(string.find(tostring(err), needle, 1, true) ~= nil, `why: {err}`)
	end)
end

refuses("a misspelled property", "not a valid member of Frame", function()
	new("Frame").BackgroundTransparancy = 1
end)
refuses("reading a property of another class", "not a valid member of Frame", function()
	return new("Frame").Text
end)
refuses("a value of the wrong type", "UDim2 expected, got Vector2", function()
	new("Frame").Size = Types.v2(1, 1)
end)
refuses("an item of another enum", "Enum.Font expected", function()
	new("TextLabel").Font = Types.Enum.Material.Wood
end)
refuses("an enum item that does not exist", "GothamHeavy is not a valid member", function()
	return Types.Enum.Font.GothamHeavy
end)
refuses("NaN", "NaN", function()
	new("Part").CFrame = Types.CFrame.new(0 / 0, 0, 0)
end)
refuses("an abstract class", "Unable to create an Instance", function()
	new("BasePart")
end)
refuses("writing what may only be read", "read only", function()
	new("TextLabel").TextBounds = Types.v2(1, 1)
end)
refuses("a method of another class", "not a valid member of Part", function()
	new("Part"):Emit(3)
end)
refuses("a parent that is no Instance", "Instance", function()
	new("Part").Parent = 3
end)

T.test("takes what Roblox takes", function()
	local label = new("TextLabel")
	label.Text = 5 -- Roblox turns a number into text
	label.Font = "GothamBold" -- and a string into an enum item
	label.Parent = new("Frame")
	T.ok(label:IsA("GuiObject") and label:IsA("Instance"), "IsA by the real tree")
	T.ok(not label:IsA("GuiButton"), "a label is no button")
	T.eq(Types.Enum.EasingStyle.Quad.Value, 3, "the real enum values")
end)

T.test("a deprecated member is noted", function()
	new("Frame").Draggable = true
	T.eq(Check.deprecated["GuiObject.Draggable"] or Check.deprecated["Frame.Draggable"], true)
	table.clear(Check.deprecated)
end)

return T
