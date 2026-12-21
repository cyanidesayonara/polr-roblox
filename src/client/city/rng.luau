--!strict
-- A small seeded random source, so the city is the same on every client
-- and in every test (Roblox's Random is not available under Lune).
local Rng = {}

export type Rng = { state: number }

function Rng.new(seed: number): Rng
	return { state = (seed % 2147483646) + 1 }
end

-- 0 <= x < 1.
function Rng.next(r: Rng): number
	r.state = (r.state * 48271) % 2147483647
	return (r.state - 1) / 2147483646
end

function Rng.range(r: Rng, lo: number, hi: number): number
	return lo + (hi - lo) * Rng.next(r)
end

-- An integer from lo to hi inclusive.
function Rng.int(r: Rng, lo: number, hi: number): number
	return math.min(hi, lo + math.floor((hi - lo + 1) * Rng.next(r)))
end

function Rng.pick<T>(r: Rng, list: { T }): T
	return list[Rng.int(r, 1, #list)]
end

function Rng.chance(r: Rng, p: number): boolean
	return Rng.next(r) < p
end

return Rng
