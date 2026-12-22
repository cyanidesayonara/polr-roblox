--!strict
-- Finished goals kept between visits (BACKLOG item 45). The client counts
-- goals as it plays (src/sim/goals.luau) and tells the server when one is
-- done over Net's GoalDone; the server keeps the ids in a Roblox data
-- store keyed by user id ("user_<id>"), so they stay inside Roblox and a
-- right-to-be-forgotten request finds them, and shows them back as the
-- player's Goals attribute (a comma list), which the client restores and
-- the collar picker reads. A goal earns only cosmetic collars, so a
-- client's word is enough; the server still takes known ids only, once
-- each. Studio without API access has no data stores: there a record
-- lasts the session, and every call is guarded so a failure never stops a
-- round.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Goals = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("goals"))

local GoalStore = {}

local SHOW = RunService:IsStudio()
local STORE_NAME = "Goals1"

local store: DataStore? = nil
do
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = s
	end
end
-- By user id: what this server knows is done, loaded or not.
local known: { [number]: { string } } = {}
-- By user id: the dog they picked here (Goals.DOGS), not yet in the store.
local picked: { [number]: string } = {}

-- Net's EveryDog opens every dog for a look at them, in Studio alone.
local Net = ReplicatedStorage:WaitForChild("Net")
if not SHOW then
	Net:SetAttribute("EveryDog", nil)
end

local function dog_for(ids: { string }, name: unknown): string?
	return Goals.dog(name, #ids, Net:GetAttribute("EveryDog") == true)
end

local function key(id: number): string
	return `user_{id}`
end

local function show(player: Player, ids: { string })
	player:SetAttribute("Goals", table.concat(ids, ","))
end

-- A player joined: loads their finished goals and shows them. Yields;
-- spawn it.
function GoalStore.join(player: Player)
	local id = player.UserId
	local ids: { string } = {}
	local dog: unknown = nil
	if store then
		local ok, saved = pcall(function()
			return (store :: DataStore):GetAsync(key(id))
		end)
		if ok then
			ids = Goals.read(saved)
			dog = if typeof(saved) == "table" then saved.dog else nil
		end
	end
	-- Anything reported while the store answered is kept too.
	for _, g in known[id] or {} do
		if not table.find(ids, g) then
			table.insert(ids, g)
		end
	end
	if player.Parent == nil then
		return -- gone while the store answered
	end
	known[id] = ids
	show(player, ids)
	local mine = dog_for(ids, dog)
	if mine and picked[id] == nil then
		player:SetAttribute("Dog", mine)
	end
	if SHOW then
		print(`goals: {#ids} saved for {id}`)
	end
end

-- The client says goal id is done.
function GoalStore.done(player: Player, goal: unknown)
	local id = player.UserId
	local ids = known[id] or {}
	known[id] = ids
	if not Goals.known(goal) or table.find(ids, goal :: string) or #ids >= Goals.SAVE_MAX then
		return
	end
	table.insert(ids, goal :: string)
	show(player, ids)
	if store then
		pcall(function()
			(store :: DataStore):UpdateAsync(key(id), function(saved)
				local merged = Goals.read(saved)
				if table.find(merged, goal :: string) then
					return nil -- nil: leave the record as it was
				end
				table.insert(merged, goal :: string)
				local dog = if typeof(saved) == "table" then saved.dog else nil
				return { done = merged, dog = dog }
			end)
		end)
	end
end

-- The client asks for another dog: theirs if their goals have earned it.
function GoalStore.pick(player: Player, name: unknown)
	local dog = dog_for(known[player.UserId] or {}, name)
	if dog and player:GetAttribute("Dog") ~= dog then
		player:SetAttribute("Dog", dog)
		picked[player.UserId] = dog
	end
end

-- Writes id's pick, once, however often it changed. Yields.
local saving = 0
local function save_pick(id: number)
	local dog = picked[id]
	picked[id] = nil
	if store == nil or dog == nil then
		return
	end
	saving += 1
	pcall(function()
		(store :: DataStore):UpdateAsync(key(id), function(saved)
			return { done = Goals.read(saved), dog = dog }
		end)
	end)
	saving -= 1
end

-- A player left. Yields; call it last.
function GoalStore.leave(player: Player)
	known[player.UserId] = nil
	save_pick(player.UserId)
end

-- The last player out closes the server: it waits for their pick.
game:BindToClose(function()
	for id in table.clone(picked) do
		task.spawn(save_pick, id)
	end
	while saving > 0 do
		task.wait()
	end
end)

return GoalStore
