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
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Goals = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("goals"))
local Store = require(script.Parent:WaitForChild("store"))

local GoalStore = {}

local SHOW = RunService:IsStudio()
local store = Store.open("Goals1")
-- s between two changes of a player's dog: each has every other client
-- build her afresh, so nobody gets to flicker through them. The last one
-- asked for in the meantime is the one that comes.
local PICK_GAP = 1

-- By user id: what this server knows is done, loaded or not.
local known: { [number]: { string } } = {}
-- By user id: the dog they picked here (Goals.DOGS).
local picked: { [number]: string } = {}
-- By user id: something of theirs is not in the store yet.
local unsaved: { [number]: boolean } = {}
-- By user id: they changed dogs within PICK_GAP, and what they want next.
local resting: { [number]: boolean } = {}
local wanted: { [number]: string } = {}

-- Net's EveryDog opens every dog for a look at them, in Studio alone.
local Net = ReplicatedStorage:WaitForChild("Net")
if not SHOW then
	Net:SetAttribute("EveryDog", nil)
end

local function dog_for(ids: { string }, name: unknown): string?
	return Goals.dog(name, #ids, Net:GetAttribute("EveryDog") == true)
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
	local ok, saved = Store.get(store, id)
	if ok then
		ids = Goals.read(saved)
		dog = if typeof(saved) == "table" then (saved :: any).dog else nil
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

-- Adds what this server knows of id to their record. Yields.
local function save(id: number)
	local ids, dog = table.clone(known[id] or {}), picked[id]
	unsaved[id] = nil
	local ok = Store.update(store, id, function(saved)
		local merged = Goals.read(saved)
		local had = if typeof(saved) == "table" then (saved :: any).dog else nil
		local new = dog ~= nil and dog ~= had
		for _, g in ids do
			if not table.find(merged, g) then
				table.insert(merged, g)
				new = true
			end
		end
		-- nil: leave the record as it was.
		return if new then { done = merged, dog = dog or had } else nil
	end)
	if not ok and known[id] then
		unsaved[id] = true -- the next goal, or leaving, tries again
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
	task.spawn(save, id)
end

local function wear(player: Player, dog: string)
	local id = player.UserId
	if player:GetAttribute("Dog") == dog then
		return
	end
	player:SetAttribute("Dog", dog)
	picked[id] = dog
	unsaved[id] = true
	resting[id] = true
	task.delay(PICK_GAP, function()
		resting[id] = nil
		local next_dog = wanted[id]
		wanted[id] = nil
		if next_dog and player.Parent then
			wear(player, next_dog)
		end
	end)
end

-- The client asks for another dog: theirs if their goals have earned it.
function GoalStore.pick(player: Player, name: unknown)
	local id = player.UserId
	local dog = dog_for(known[id] or {}, name)
	if dog == nil then
		return
	elseif resting[id] then
		wanted[id] = dog
	else
		wear(player, dog)
	end
end

-- A player left: saves what is not saved yet. A pick waits until now, so
-- it is written once however often it changed.
function GoalStore.leave(player: Player)
	local id = player.UserId
	if wanted[id] then
		picked[id], unsaved[id] = wanted[id], true
	end
	if unsaved[id] then
		task.spawn(save, id)
	end
	known[id], picked[id], unsaved[id], wanted[id] = nil, nil, nil, nil
end

-- The last player out closes the server.
Store.closing(function()
	for id in table.clone(unsaved) do
		task.spawn(save, id)
	end
end)

return GoalStore
