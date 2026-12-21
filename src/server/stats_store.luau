--!strict
-- The player list's leaderboard on the server (BACKLOG item 48): a
-- leaderstats folder for each player with Wins (kept between visits in
-- the Stats1 data store, under "user_<id>", inside Roblox like every
-- other record) and Points (this visit). Bots are not players, so they
-- never show. Studio without API access has no data stores: there Wins
-- start at 0 each session, and every call is guarded so a failure never
-- stops a round.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stats = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("stats"))

local StatsStore = {}

local STORE_NAME = "Stats1"

local store: DataStore? = nil
do
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = s
	end
end

local function key(id: number): string
	return `user_{id}`
end

local function value(player: Player, name: string): IntValue?
	local folder = player:FindFirstChild("leaderstats")
	local v = if folder then folder:FindFirstChild(name) else nil
	return if v and v:IsA("IntValue") then v else nil
end

-- A player joined: their leaderboard row, then their saved wins. Yields;
-- spawn it.
function StatsStore.join(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, name in { "Wins", "Points" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = folder
	end
	folder.Parent = player
	if store == nil then
		return
	end
	local ok, saved = pcall(function()
		return (store :: DataStore):GetAsync(key(player.UserId))
	end)
	local wins = value(player, "Wins")
	if ok and wins then
		-- Wins won while the store answered stay counted.
		wins.Value += Stats.read(saved).wins
	end
end

-- A round ended: points to everyone who played it, a win to its winner.
function StatsStore.round_ended(result: { ids: { number }, scores: { number }, away: { number }? })
	local awarded, winner = Stats.awards(result.ids, result.scores, result.away)
	for id, n in awarded do
		local player = Players:GetPlayerByUserId(id)
		local points = if player then value(player, "Points") else nil
		if points then
			points.Value += n
		end
	end
	local player = if winner then Players:GetPlayerByUserId(winner) else nil
	local wins = if player then value(player, "Wins") else nil
	if player == nil or wins == nil then
		return
	end
	wins.Value += 1
	if store then
		pcall(function()
			(store :: DataStore):UpdateAsync(key(player.UserId), function(saved)
				return { wins = math.min(Stats.read(saved).wins + 1, Stats.WINS_MAX) }
			end)
		end)
	end
end

return StatsStore
