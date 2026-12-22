--!nocheck
-- The fake Roblox's service methods (tests/lib/fake_roblox.luau): what the
-- client and server scripts call on Players, UserInputService, RunService,
-- TweenService, the data stores, Configs and the rest, kept as plain as
-- the tests need.
local Check = require("./fake_roblox_check")
local Inst = require("./fake_roblox_instance")
local Types = require("./fake_roblox_types")

local METHODS = Inst.METHODS
local new_instance = Inst.instance

-- Service methods the client calls.
function METHODS.GetService(game, name)
	local s = game:FindFirstChild(name)
	if s == nil then
		error(`fake Roblox: no service {name}`)
	end
	return s
end
-- The functions to call when the server closes (Fake.close).
function METHODS.BindToClose(game, fn)
	local bound = rawget(game, "_closing") or {}
	table.insert(bound, fn)
	rawset(game, "_closing", bound)
end
function METHODS.IsStudio(_rs)
	return true
end
function METHODS.IsClient(_rs)
	return true
end
function METHODS.IsServer(_rs)
	return false
end
function METHODS.IsRunning(_rs)
	return true
end
function METHODS.BindToRenderStep(rs, name, _priority, fn)
	local list = rawget(rs, "_render") or {}
	list[name] = fn
	rawset(rs, "_render", list)
end
function METHODS.UnbindFromRenderStep(rs, name)
	local list = rawget(rs, "_render")
	if list then
		list[name] = nil
	end
end
function METHODS.Create(_tweens, target, info, props)
	assert(Types.typeof(info) == "TweenInfo", "TweenService:Create wants a TweenInfo")
	for k, v in props do
		Check.set(target.ClassName, k, v)
	end
	local t = new_instance("Tween")
	rawset(t, "_goal", { target = target, props = props })
	return t
end
function METHODS.GetLastInputType(_uis)
	return Types.Enum.UserInputType.Keyboard
end
function METHODS.IsKeyDown(uis, key)
	local held = rawget(uis, "_held")
	return held ~= nil and held[key.Name] == true
end
function METHODS.IsGamepadButtonDown(_uis)
	return false
end
function METHODS.GetGamepadConnected(_uis)
	return false
end
function METHODS.GetNavigationGamepads(_uis)
	return {}
end
function METHODS.GetConnectedGamepads(_uis)
	return {}
end
function METHODS.GetGamepadState(_uis)
	return {}
end
function METHODS.GetMouseLocation(_uis)
	return Types.v2(640, 360)
end
function METHODS.GetStringForKeyCode(_uis, key)
	return key.Name
end
function METHODS.CanSendGameInviteAsync(s)
	return rawget(s, "_can_invite") == true
end
function METHODS.PromptGameInvite(_s) end
function METHODS.GetTextSize(_ts, text, size)
	return Types.v2(#text * size * 0.55, size)
end
function METHODS.SetCore(_sg) end
function METHODS.SetCoreGuiEnabled(_sg) end
function METHODS.GetCore(_sg)
	return nil
end
function METHODS.PreloadAsync(_cp) end
function METHODS.AddItem(_d) end
function METHODS.GetPlayerByUserId(players, id)
	for _, p in rawget(players, "_children") do
		if rawget(p, "_class") == "Player" and p.UserId == id then
			return p
		end
	end
	return nil
end
function METHODS.GetPlayers(players)
	local out = {}
	for _, p in rawget(players, "_children") do
		if rawget(p, "_class") == "Player" then
			table.insert(out, p)
		end
	end
	return out
end
function METHODS.GetJoinData(_p)
	return {}
end
function METHODS.GetDataStore(dss, name)
	local place = rawget(dss, "_place")
	place.stores[name] = place.stores[name] or {}
	local store = new_instance("DataStore", { Name = name })
	rawset(store, "_data", place.stores[name])
	rawset(store, "_place", place)
	return store
end
-- place.store_failures: how many of the next calls fail, and with what
-- (place.store_error).
local function hiccup(store)
	local place = rawget(store, "_place")
	place.store_calls = (place.store_calls or 0) + 1
	if (place.store_failures or 0) > 0 then
		place.store_failures -= 1
		error(place.store_error or "502: API Services rejected request", 0)
	end
end
function METHODS.GetAsync(store, key)
	hiccup(store)
	return rawget(store, "_data")[key]
end
function METHODS.SetAsync(store, key, value)
	rawget(store, "_data")[key] = value
end
function METHODS.UpdateAsync(store, key, fn)
	hiccup(store)
	local data = rawget(store, "_data")
	local new = fn(data[key])
	if new ~= nil then
		data[key] = new
	end
	return new
end
function METHODS.RemoveAsync(store, key)
	rawget(store, "_data")[key] = nil
end
function METHODS.GetConfigAsync(cs)
	local place = rawget(cs, "_place")
	if place.configs == nil then
		error("fake Roblox: no Configs in this place")
	end
	local snap = new_instance("ConfigSnapshot")
	rawset(snap, "_configs", place.configs)
	place.config_snapshot = snap
	return snap
end
function METHODS.GetValue(snap, key)
	return rawget(snap, "_configs")[key]
end
function METHODS.Refresh(_snap) end
function METHODS.LogCustomEvent(_a) end
function METHODS.LogOnboardingFunnelStepEvent(_a) end
function METHODS.LogFunnelStepEvent(_a) end
function METHODS.GetGuiObjectsAtPosition(_pg)
	return {}
end

return METHODS
