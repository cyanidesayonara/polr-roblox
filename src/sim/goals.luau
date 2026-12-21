--!strict
-- Light goals for a play session (docs/kickoff.md's goal examples): short
-- instructions to the dog, met by playing, never by chatting or buying.
-- Each is counted from things that happen in the rounds; the client shows
-- the list and a toast when one is done. For a session only: nothing is
-- saved yet.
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
	{ id = "goal", text = "Score a goal in Square football", need = 1 },
	{ id = "match", text = "Win a Square football match", need = 1 },
	{ id = "race", text = "Win a race in The loop", need = 1 },
	{ id = "paret", text = "Touch the wall in Pica paret", need = 1 },
	{ id = "tio", text = "Give your human a tió present", need = 1 },
	{ id = "win", text = "Win a round", need = 1 },
}
Goals.LIST = LIST

export type State = { counts: { [string]: number }, done: { [string]: boolean } }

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

return Goals
