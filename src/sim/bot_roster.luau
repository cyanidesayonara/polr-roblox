--!strict
-- Who the bot pairs are (BACKLOG item 23): the server tops a round up to
-- FILL pairs with bots, and a bot gives its place up the moment a person
-- joins. Bots have negative ids, so no Roblox user id is ever one. Pure
-- Luau.
local BotRoster = {
	FILL = 4, -- pairs a round is topped up to
	-- A bot's name is its dog's; the scoreboard says it is a bot.
	NAMES = { "Pep", "Lola", "Nuc", "Bruna", "Fideu", "Mira", "Tano", "Coca" },
}

function BotRoster.is_bot(id: number): boolean
	return id < 0
end

function BotRoster.name(id: number): string
	local name = BotRoster.NAMES[-id] or "Bot"
	return `{name} (bot)`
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
