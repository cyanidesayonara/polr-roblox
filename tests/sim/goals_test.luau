--!strict
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

T.test("a goal finishes once, at its count", function()
	local s = Goals.new()
	T.eq(Goals.note(s, "dig"), nil, "1 of 3")
	T.eq(Goals.note(s, "dig"), nil, "2 of 3")
	local done = Goals.note(s, "dig")
	T.ok(done ~= nil and done.id == "dig", "3 of 3 finishes it")
	T.eq(Goals.note(s, "dig"), nil, "never twice")
	T.eq(Goals.progress(s, "dig"), 3, "progress stops at the count")
	T.eq(Goals.done_count(s), 1, "one done")
end)

T.test("unknown goals are ignored", function()
	local s = Goals.new()
	T.eq(Goals.note(s, "buy_a_hat"), nil, "no such goal")
	T.eq(Goals.done_count(s), 0, "nothing done")
end)

T.test("goals read as instructions to the dog", function()
	local seen = {}
	for _, g in Goals.LIST do
		T.ok(not seen[g.id], `{g.id} listed twice`)
		seen[g.id] = true
		T.ok(string.match(g.text, "^%u") ~= nil, `"{g.text}" starts with a capital`)
		T.ok(string.sub(g.text, -1) ~= ".", `"{g.text}" has no full stop`)
		T.ok(#g.text <= 32, `"{g.text}" fits a phone row`)
		T.ok(string.find(string.lower(g.text), "lead", 1, true) == nil, "leash, never lead")
		T.ok(g.need >= 1, "needs something")
	end
end)

return T
