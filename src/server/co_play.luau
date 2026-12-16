--!strict
-- The Friend Referral reward on the server (BACKLOG item 28). A player who
-- joins from a friend's invite gets the Friend coat, and so does the friend
-- who invited them, once each: src/sim/co_play.luau holds the rules. The
-- coat shows as the player's FriendCoat attribute, which the coat picker
-- (src/client/coats.luau) reads.
--
-- Records live in a Roblox data store keyed by user id ("user_<id>"), so
-- they stay inside Roblox and a right-to-be-forgotten request finds them.
-- Studio without API access has no data stores: there a record lasts the
-- session, and every call is guarded so a failure never stops a round.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CoPlay = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("co_play"))

local Server = {}

local SHOW = RunService:IsStudio()
local STORE_NAME = "CoPlay1"

local store: DataStore? = nil
do
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = s
	end
end
local session: { [number]: CoPlay.Record } = {} -- when the store fails

local function key(id: number): string
	return `user_{id}`
end

-- Grants the coat to a user, online or not; true when this granted it.
local function grant(id: number, came: "invited" | "inviter"): boolean
	local granted = false
	local ok = store ~= nil
		and pcall(function()
			(store :: DataStore):UpdateAsync(key(id), function(saved)
				local r, now = CoPlay.grant(CoPlay.record(saved), came)
				granted = now
				return if now then r else nil -- nil: leave the record as it was
			end)
		end)
	if not ok then
		local r, now = CoPlay.grant(session[id] or CoPlay.record(nil), came)
		session[id] = r
		granted = now
	end
	local p = Players:GetPlayerByUserId(id)
	if p then
		p:SetAttribute("FriendCoat", true)
	end
	if SHOW and granted then
		print(`co-play: Friend collar for {id} ({came})`)
	end
	return granted
end

local function load(id: number): CoPlay.Record
	if store then
		local ok, saved = pcall(function()
			return (store :: DataStore):GetAsync(key(id))
		end)
		if ok then
			return CoPlay.record(saved)
		end
	end
	return session[id] or CoPlay.record(nil)
end

-- A player joined: shows a coat they already have, and rewards them and
-- their referrer when they came from an invite. Yields; spawn it.
function Server.join(player: Player)
	local id = player.UserId
	if load(id).friend_coat then
		player:SetAttribute("FriendCoat", true)
	end
	local ok, data = pcall(function()
		return player:GetJoinData()
	end)
	local referrer = if ok then CoPlay.referrer(id, (data :: any).ReferredByPlayerId) else nil
	if referrer == nil then
		return
	end
	grant(id, "invited")
	grant(referrer, "inviter")
end

-- For the agent-run Studio check: grants as if id joined from
-- referrer's invite (Studio joins never carry one).
function Server.pretend_invite(id: number, referrer: number)
	if CoPlay.referrer(id, referrer) then
		grant(id, "invited")
		grant(referrer, "inviter")
	end
end

return Server
