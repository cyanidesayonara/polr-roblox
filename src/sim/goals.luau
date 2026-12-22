--!strict
-- Light goals for a play session (docs/kickoff.md's goal examples): short
-- instructions to the dog, met by playing, never by chatting or buying.
-- Each is counted from things that happen in the rounds; the client shows
-- the list and a toast when one is done. A finished goal is kept in a
-- Roblox data store (src/server/goal_store.luau), so it stays done next
-- visit, and finished goals earn dogs and collars (REWARDS): cosmetic,
-- never bought, no gameplay edge.
local Goals = {}

export type Goal = { id: string, text: string, need: number }

local LIST: { Goal } = {
	{ id = "sniff", text = "Sniff out a treasure", need = 1 },
	{ id = "dig", text = "Dig up 3 treasures", need = 3 },
	{ id = "stick", text = "Grab a big stick", need = 1 },
	{ id = "tag", text = "Tag another dog", need = 1 },
	{ id = "wrap", text = "Wrap a human for a tag", need = 1 },
	{ id = "fling", text = "Fling your human", need = 1 },
	{ id = "knot", text = "Cross two leashes at once", need = 1 },
	{ id = "splash", text = "Splash a human in the fountain", need = 1 },
	{ id = "pigeons", text = "Send the pigeons flying", need = 1 },
	{ id = "tofu", text = "Herd Tofu the cat home", need = 1 },
	{ id = "goal", text = "Score a goal in Square football", need = 1 },
	{ id = "match", text = "Win a Square football match", need = 1 },
	{ id = "race", text = "Win a race in The loop", need = 1 },
	{ id = "paret", text = "Touch the wall in Pica paret", need = 1 },
	{ id = "tio", text = "Give your human a tió present", need = 1 },
	{ id = "win", text = "Win a round", need = 1 },
}
Goals.LIST = LIST

-- The goals only one round can finish, by the round's name (PartyHost's
-- ORDER): the Goals page marks them while that round is off.
Goals.ROUND = table.freeze({
	tag = "Tag",
	wrap = "Tag",
	knot = "Tangle",
	goal = "Football",
	match = "Football",
	race = "Loop",
	paret = "Wall",
	tio = "Tio",
} :: { [string]: string })

-- Whether goal id can be finished on a server that plays the rounds in
-- on (nil: every round).
function Goals.reachable(id: string, on: { string }?): boolean
	local round = Goals.ROUND[id]
	return on == nil or round == nil or table.find(on, round) ~= nil
end

export type State = { counts: { [string]: number }, done: { [string]: boolean } }

-- Dogs and collars earned by goals done (any goals, saved ones included):
-- something for every goal from the second to the twelfth, so all of them
-- can be had with a round or three left out. Collars' colors live in
-- src/client/coats.luau and dogs' shapes in src/client/breeds.luau, by name.
export type Reward = { need: number, kind: "coat" | "dog", name: string }
Goals.REWARDS = table.freeze({
	{ need = 2, kind = "dog", name = "Pipa" },
	{ need = 3, kind = "dog", name = "Mochi" },
	{ need = 4, kind = "coat", name = "Terracotta" },
	{ need = 5, kind = "dog", name = "Bruna" },
	{ need = 6, kind = "dog", name = "Tito" },
	{ need = 7, kind = "dog", name = "Perla" },
	{ need = 8, kind = "coat", name = "Sea" },
	{ need = 9, kind = "dog", name = "Duna" },
	{ need = 10, kind = "dog", name = "Corgi" },
	{ need = 11, kind = "dog", name = "Bichon" },
	{ need = 12, kind = "coat", name = "Gold" },
} :: { Reward })

-- The dogs, in the order they are earned; Millie is everyone's from the
-- start. The names and breeds are the series' (docs/SERIES.md).
Goals.DOGS = table.freeze({
	{ name = "Millie", breed = "Mutt" },
	{ name = "Pipa", breed = "Galgo" },
	{ name = "Mochi", breed = "French bulldog" },
	{ name = "Bruna", breed = "Gos d'atura" },
	{ name = "Tito", breed = "Chihuahua" },
	{ name = "Perla", breed = "Ratonero" },
	{ name = "Duna", breed = "Podenco" },
	{ name = "Corgi", breed = "Low and long" },
	{ name = "Bichon", breed = "All fluff" },
} :: { { name: string, breed: string } })
Goals.FIRST_DOG = "Millie"

-- The most goal ids a saved record holds, and the longest id.
Goals.SAVE_MAX = 64
Goals.ID_MAX = 16

function Goals.new(): State
	return { counts = {}, done = {} }
end

local BY_ID: { [string]: Goal } = {}
for _, g in Goals.LIST do
	BY_ID[g.id] = g
end

-- Counts amount (1 when nil) toward goal id. Returns the goal when this
-- finished it, else nil. Unknown ids are ignored.
function Goals.note(s: State, id: string, amount: number?): Goal?
	local g = BY_ID[id]
	if g == nil or s.done[id] then
		return nil
	end
	local n = (s.counts[id] or 0) + (amount or 1)
	s.counts[id] = n
	if n >= g.need then
		s.done[id] = true
		return g
	end
	return nil
end

function Goals.progress(s: State, id: string): number
	local g = BY_ID[id]
	return math.min(s.counts[id] or 0, if g then g.need else 0)
end

function Goals.done_count(s: State): number
	local n = 0
	for _, g in Goals.LIST do
		if s.done[g.id] then
			n += 1
		end
	end
	return n
end

function Goals.known(id: unknown): boolean
	return typeof(id) == "string" and BY_ID[id] ~= nil
end

-- The ids of finished goals, in the list's order, for the data store.
function Goals.saved(s: State): { string }
	local out = {}
	for _, g in Goals.LIST do
		if s.done[g.id] then
			table.insert(out, g.id)
		end
	end
	return out
end

-- Finished goal ids read back from anything (a data store record, an
-- attribute's comma list): known ids only, each once, at most SAVE_MAX.
function Goals.read(saved: unknown): { string }
	local list: { unknown } = {}
	if typeof(saved) == "string" then
		for id in string.gmatch(saved, "[^,]+") do
			table.insert(list, id)
		end
	elseif typeof(saved) == "table" then
		local ids = (saved :: any).done
		if typeof(ids) == "table" then
			list = ids
		end
	end
	local out, seen = {}, {}
	for _, id in list do
		if #out >= Goals.SAVE_MAX then
			break
		end
		if Goals.known(id) and not seen[id :: string] then
			seen[id :: string] = true
			table.insert(out, id :: string)
		end
	end
	return out
end

-- Marks saved goals done (a returning player's); returns how many were new
-- to this state.
function Goals.restore(s: State, ids: { string }): number
	local n = 0
	for _, id in ids do
		local g = BY_ID[id]
		if g and not s.done[id] then
			s.done[id] = true
			s.counts[id] = math.max(s.counts[id] or 0, g.need)
			n += 1
		end
	end
	return n
end

-- The goals a dog takes: 0 for Millie, more than there are for a name no
-- dog has.
function Goals.dog_need(name: unknown): number
	if name == Goals.FIRST_DOG then
		return 0
	end
	for _, r in Goals.REWARDS do
		if r.kind == "dog" and r.name == name then
			return r.need
		end
	end
	return math.huge
end

-- The dog this is, if done goals have earned it (every: all are open, for
-- testing), else nil. Takes anything: a client's word, a saved record.
function Goals.dog(name: unknown, done: number, every: boolean?): string?
	local need = Goals.dog_need(name)
	if need < math.huge and (every or done >= need) then
		return name :: string
	end
	return nil
end

-- The collars done goals have earned.
function Goals.earned(done: number): { string }
	local out = {}
	for _, r in Goals.REWARDS do
		if r.kind == "coat" and done >= r.need then
			table.insert(out, r.name)
		end
	end
	return out
end

-- The next dog or collar to earn and the goals it needs, or nil when all are.
function Goals.next_reward(done: number): Reward?
	for _, r in Goals.REWARDS do
		if done < r.need then
			return r
		end
	end
	return nil
end

return Goals
