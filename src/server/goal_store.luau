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
local Players = game:GetService("Players")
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
	if store then
		local ok, saved = pcall(function()
			return (store :: DataStore):GetAsync(key(id))
		end)
		if ok then
			ids = Goals.read(saved)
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
				return { done = merged }
			end)
		end)
	end
end

function GoalStore.leave(player: Player)
	known[player.UserId] = nil
end

return GoalStore
