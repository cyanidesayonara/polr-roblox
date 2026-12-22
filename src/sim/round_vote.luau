--!strict
-- The vote for the next round (BACKLOG item 46), on the scoreboard: the
-- round the rotation would play next against one other the plaça can play
-- now, picked at random. Each person has one vote and may change it; bots
-- do not vote. The rotation's round wins a tie, so a scoreboard nobody
-- votes on goes on exactly as the rotation would. Pure Luau, deterministic
-- for a given seed.
local RoundVote = {}

export type Vote = {
	open: boolean,
	options: { string }, -- 1: the rotation's next round, 2: the other
	votes: { [number]: number }, -- by player id: 1 or 2
	rng: number,
}

function RoundVote.new(seed: number): Vote
	return { open = false, options = {}, votes = {}, rng = math.abs(math.floor(seed)) % 4294967296 }
end

local function next_u(v: Vote): number
	v.rng = (v.rng * 1664525 + 1013904223) % 4294967296
	return v.rng / 4294967296
end

-- Opens a vote between first and one of choices, never current or first.
-- Opens nothing when there is no other choice.
function RoundVote.start(v: Vote, first: string, choices: { string }, current: string)
	local others = {}
	for _, c in choices do
		if c ~= first and c ~= current then
			table.insert(others, c)
		end
	end
	table.clear(v.votes)
	if #others == 0 then
		v.open = false
		v.options = {}
		return
	end
	v.open = true
	v.options = { first, others[math.floor(next_u(v) * #others) + 1] }
end

-- Player id votes for option k (1 or 2); false when it does not count.
function RoundVote.cast(v: Vote, id: number, k: unknown): boolean
	if not v.open or (k ~= 1 and k ~= 2) then
		return false
	end
	v.votes[id] = k :: number
	return true
end

-- A player left: their vote goes with them.
function RoundVote.drop(v: Vote, id: number)
	v.votes[id] = nil
end

function RoundVote.counts(v: Vote): (number, number)
	local a, b = 0, 0
	for _, k in v.votes do
		if k == 1 then
			a += 1
		else
			b += 1
		end
	end
	return a, b
end

-- The round the vote picks as it stands; nil while none is open.
function RoundVote.winner(v: Vote): string?
	if not v.open then
		return nil
	end
	local a, b = RoundVote.counts(v)
	return if b > a then v.options[2] else v.options[1]
end

function RoundVote.close(v: Vote)
	v.open = false
	v.options = {}
	table.clear(v.votes)
end

-- "first,second,votes for first,votes for second", or "" while closed:
-- Net's Vote attribute, which the scoreboard reads.
function RoundVote.describe(v: Vote): string
	if not v.open then
		return ""
	end
	local a, b = RoundVote.counts(v)
	return `{v.options[1]},{v.options[2]},{a},{b}`
end

export type Shown = { options: { string }, counts: { number } }

-- Net's Vote attribute read back; nil while no vote is open.
function RoundVote.read(s: unknown): Shown?
	if typeof(s) ~= "string" then
		return nil
	end
	local a, b, x, y = string.match(s, "^(%a+),(%a+),(%d+),(%d+)$")
	if a == nil or b == nil then
		return nil
	end
	return { options = { a, b }, counts = { tonumber(x) or 0, tonumber(y) or 0 } }
end

return RoundVote
