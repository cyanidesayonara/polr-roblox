--!nocheck
-- Holds the fake Roblox to the real one: what each class has, and what its
-- properties take, by the generated table in roblox_api.luau. A misspelled
-- property, a member of another class, a value of the wrong type, a NaN or
-- a class Instance.new refuses all fail here as they would in Studio.
local Api = require("./roblox_api")
local Types = require("./fake_roblox_types")

local Check = {}

-- Deprecated members the scripts used, as "Class.Member", for a test to read.
Check.deprecated = {} :: { [string]: boolean }

type Member = { kind: string, type: string? }

-- Every member of each class, its ancestors' included; filled on first use.
local members: { [string]: { [string]: Member } } = {}
local bases: { [string]: { [string]: boolean } } = {}

local function build(class: string)
	local c = Api.classes[class]
	if c == nil then
		error(`fake Roblox: class {class} is not in roblox_api.luau (see tools/roblox_api.py)`)
	end
	local all: { [string]: Member } = {}
	local is = { [class] = true }
	if c.base then
		build(c.base)
		all = table.clone(members[c.base])
		for b in bases[c.base] do
			is[b] = true
		end
	end
	for list, kind in { props = "prop", ro = "ro" } do
		for name, t in string.gmatch(c[list] or "", "([%w_]+):(%S+)") do
			all[name] = { kind = kind, type = t }
		end
	end
	for list, kind in { methods = "method", events = "event" } do
		for name in string.gmatch(c[list] or "", "%S+") do
			all[name] = { kind = kind }
		end
	end
	for name in string.gmatch(c.old or "", "%S+") do
		if all[name] then
			all[name] = { kind = all[name].kind, type = all[name].type, old = true }
		end
	end
	members[class] = all
	bases[class] = is
end

local function of(class: string): { [string]: Member }
	if members[class] == nil then
		build(class)
	end
	return members[class]
end

local function note(class: string, name: string, m: any)
	if m.old then
		Check.deprecated[`{class}.{name}`] = true
	end
end

-- "prop", "ro", "method" or "event" and its type, or nil if class has no
-- such member.
function Check.member(class: string, name: string): (string?, string?)
	local m = of(class)[name]
	if m == nil then
		return nil, nil
	end
	note(class, name, m)
	return m.kind, m.type
end

function Check.is_a(class: string, name: string): boolean
	of(class)
	return bases[class][name] == true
end

function Check.may_be_nil(t: string?): boolean
	return t == nil or t == "any" or string.sub(t, -1) == "?"
end

function Check.creatable(class: string)
	local c = Api.classes[class]
	if c == nil or not c.new then
		error(`Unable to create an Instance of type "{class}"`, 3)
	end
end

local function finite(v: any, t: string): boolean
	if t == "number" then
		return v == v
	elseif t == "Vector3" then
		local x = if type(v) == "vector" then v else vector.create(v.X, v.Y, v.Z)
		return x == x
	elseif t == "CFrame" then
		return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.LookVector.X == v.LookVector.X
	elseif t == "UDim2" then
		return v.X.Scale + v.X.Offset + v.Y.Scale + v.Y.Offset
			== v.X.Scale + v.X.Offset + v.Y.Scale + v.Y.Offset
	end
	return true
end

local function fits(want: string, v: any, got: string): boolean
	if want == "any" or want == got then
		return true
	end
	if string.sub(want, -1) == "?" then
		if v == nil then
			return true
		end
		want = string.sub(want, 1, -2)
	end
	if string.sub(want, 1, 5) == "Enum." then
		local name = string.sub(want, 6)
		if got == "EnumItem" then
			return v.EnumType.Name == name
		end
		return got == "string" and Types.Enum[name]:FromName(v) ~= nil
	end
	if want == "string" then
		return got == "number" -- Roblox turns it into text
	end
	return got == "Instance" and Check.is_a(v.ClassName, want)
end

-- Fails unless class.name may be set to v.
function Check.set(class: string, name: string, v: any)
	local m = of(class)[name]
	if m == nil then
		error(`{name} is not a valid member of {class}`, 3)
	elseif m.kind ~= "prop" then
		error(`Unable to assign property {name} of {class}. It is read only`, 3)
	end
	note(class, name, m)
	local got = Types.typeof(v)
	if not fits(m.type, v, got) then
		local shown = if got == "EnumItem" then tostring(v) else got
		error(`Unable to assign property {name} of {class}. {m.type} expected, got {shown}`, 3)
	end
	if not finite(v, got) then
		error(`fake Roblox: {class}.{name} set to NaN`, 3)
	end
end

return Check
