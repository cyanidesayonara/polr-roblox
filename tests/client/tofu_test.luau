--!strict
-- Tofu the cat (src/client/city/tofu.luau) sits on real things, darts
-- through nothing, moves on for dogs only, and gets home.
local City = require("../../src/client/city/city")
local Layout = require("../../src/sim/layout")
local Piece = require("../../src/client/city/piece")
local Tofu = require("../../src/client/city/tofu")
local placa_doc = require("../../src/sim/layouts/grey_placa")
local T = require("../lib/t")

local pieces = City.build(Layout.from_doc(placa_doc).solids, true)
local DT = 1 / 60
local ROOM = 0.1 -- m either side of her
local TALL = 0.35 -- m

-- The highest top under p that she could be standing on.
local function under(p: vector): number
	local top = 0
	for _, q in pieces do
		local lo, hi = Piece.bounds(q)
		if p.x > lo.x and p.x < hi.x and p.z > lo.z and p.z < hi.z and hi.y < p.y + 0.1 then
			top = math.max(top, hi.y)
		end
	end
	return top
end

local function blocked(p: vector): string?
	for _, q in pieces do
		local lo, hi = Piece.bounds(q)
		if
			p.x + ROOM > lo.x
			and p.x - ROOM < hi.x
			and p.z + ROOM > lo.z
			and p.z - ROOM < hi.z
			and p.y + TALL > lo.y
			and p.y + 0.08 < hi.y
		then
			return q.name
		end
	end
	return nil
end

T.test("every perch is something to sit on, with room for a cat", function()
	for _, p in Tofu.ROUTE do
		local gap = p.at.y - under(p.at)
		T.ok(math.abs(gap) < 0.05, `{p.name}: {gap} m off what is under her`)
		T.eq(blocked(p.at), nil, `in the way at {p.name}`)
	end
end)

T.test("she darts from perch to perch through nothing", function()
	for i, a in Tofu.ROUTE do
		local b = Tofu.ROUTE[i % #Tofu.ROUTE + 1]
		local t, there = 0, false
		local at
		while not there do
			t += DT
			at, _, there = Tofu.dart(a, b, t)
			local hit = blocked(at)
			T.ok(hit == nil, `{a.name} to {b.name}: {hit} at {at.x}, {at.y}, {at.z}`)
			T.ok(t < 6, `{a.name} to {b.name} takes over 6 s`)
		end
		T.eq(at, b.at, `arrives at {b.name}`)
	end
end)

T.test("left alone she stays; a dog herds her home, and she gets out again", function()
	local c = Tofu.new()
	for _ = 1, 60 * 60 do
		T.eq(Tofu.step(c, DT, { vector.create(20, 0, 10) }), nil, "nobody near")
	end
	T.eq(c.perch, 1, "still on her wall")
	-- The second dog follows her about.
	local sent, home, seconds = 0, false, 0
	while not home and seconds < 60 do
		local by
		by, home = Tofu.step(c, DT, { vector.create(20, 0, 60), Tofu.ROUTE[c.perch].foot })
		if by then
			T.eq(by, 2, "the dog that did it")
			sent += 1
		end
		seconds += DT
	end
	T.ok(home, "home")
	T.eq(sent, #Tofu.ROUTE - 1, "once a perch")
	T.eq(c.mode, "nap", "asleep")
	for _ = 1, 60 * 60 do
		Tofu.step(c, DT, {})
	end
	T.eq(c.perch, 1, "out again")
	T.eq(c.mode, "sit", "on her wall")
end)

return T
