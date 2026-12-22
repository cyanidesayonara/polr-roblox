--!strict
-- Who the bot pairs are (BACKLOG item 23): the server tops a round up to
-- FILL pairs with bots, and a bot gives its place up the moment a person
-- joins. Bots have negative ids, so no Roblox user id is ever one. Pure
-- Luau.
local BotRoster = {
	FILL = 4, -- pairs a round is topped up to
	-- A bot's name is its dog's; the scoreboard says it is a bot. The dogs
	-- (Goals.DOGS) are Path of Leash Resistance 2's four beside Millie, one
	-- for each bot there can be: a player who starts as Millie is the only
	-- one, and sees dogs to earn.
	BOTS = {
		{ name = "Pep", dog = "Corgi" },
		{ name = "Pipa", dog = "Pipa" },
		{ name = "Lola", dog = "Bichon" },
		{ name = "Duna", dog = "Duna" },
	},
}

function BotRoster.is_bot(id: number): boolean
	return id < 0
end

function BotRoster.name(id: number): string
	local bot = BotRoster.BOTS[-id]
	return `{if bot then bot.name else "Bot"} (bot)`
end

-- The dog a bot walks as (Goals.DOGS), nil for one past the list.
function BotRoster.dog(id: number): string?
	local bot = BotRoster.BOTS[-id]
	return if bot then bot.dog else nil
end

-- How many bots a server of people persons wants, with room for at most
-- room pairs. An empty server wants none unless alone says bots may play
-- by themselves (the bots-only test round).
function BotRoster.wanted(people: number, room: number, alone: boolean?): number
	if people == 0 and not alone then
		return 0
	end
	return math.clamp(BotRoster.FILL - people, 0, math.max(0, room - people))
end

-- Which bot ids to add and which to drop so bots holds wanted of them:
-- the newest leave first, and a new bot takes the lowest free id.
function BotRoster.plan(bots: { number }, wanted: number): ({ number }, { number })
	local add, drop = {}, {}
	local sorted = table.clone(bots)
	table.sort(sorted) -- most negative (newest) first
	for k = 1, #sorted - wanted do
		table.insert(drop, sorted[k])
	end
	local need = wanted - #bots
	local id = -1
	while need > 0 do
		if not table.find(bots, id) then
			table.insert(add, id)
			need -= 1
		end
		id -= 1
	end
	return add, drop
end

return BotRoster
