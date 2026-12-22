--!strict
-- The party's Roblox data stores, for goal_store, stats_store and co_play:
-- records under "user_<id>" so they stay inside Roblox and a
-- right-to-be-forgotten request finds them. A call that fails is tried
-- again, as Roblox's stores do hiccup, and a closing server waits for the
-- writes under way. Studio without API access has no stores: every call
-- then says it failed, at once.
local DataStoreService = game:GetService("DataStoreService")

local Store = {}

local WAITS = { 1, 3 } -- s before the second try and the third
local NO_ACCESS = "StudioAccess" -- in Studio's error; no use trying again

export type Store = DataStore?

function Store.open(name: string): Store
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore(name)
	end)
	return if ok then s else nil
end

local function key(id: number): string
	return `user_{id}`
end

local function try(call: () -> unknown): (boolean, unknown)
	local ok, got = pcall(call)
	for _, seconds in WAITS do
		if ok or string.find(tostring(got), NO_ACCESS, 1, true) then
			break
		end
		task.wait(seconds)
		ok, got = pcall(call)
	end
	return ok, got
end

-- User id's record; false when the store never answered. Yields.
function Store.get(store: Store, id: number): (boolean, unknown)
	if store == nil then
		return false, nil
	end
	local ok, got = try(function()
		return store:GetAsync(key(id))
	end)
	return ok, if ok then got else nil
end

local writing = 0

-- Puts change(the record) in its place, or leaves it when that is nil;
-- true once the store has it. change may run more than once. Yields.
function Store.update(store: Store, id: number, change: (unknown) -> any): boolean
	if store == nil then
		return false
	end
	writing += 1
	local ok = try(function()
		return store:UpdateAsync(key(id), change)
	end)
	writing -= 1
	return ok
end

local closing: { () -> () } = {}

-- write: starts what is still to be saved when the server closes.
function Store.closing(write: () -> ())
	table.insert(closing, write)
end

game:BindToClose(function()
	for _, write in closing do
		task.spawn(write)
	end
	while writing > 0 do
		task.wait()
	end
end)

return Store
