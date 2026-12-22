--!strict
local fs = require("@lune/fs")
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

T.test("finished goals are saved as known ids and come back done", function()
	local s = Goals.new()
	Goals.note(s, "tag")
	Goals.note(s, "dig", 3)
	Goals.note(s, "sniff")
	T.eq(table.concat(Goals.saved(s), ","), "sniff,dig,tag", "in the list's order")
	local back = Goals.new()
	T.eq(Goals.restore(back, Goals.read({ done = Goals.saved(s) })), 3, "three restored")
	T.eq(Goals.done_count(back), 3, "done again")
	T.eq(Goals.progress(back, "dig"), 3, "counted full")
	T.eq(Goals.note(back, "dig"), nil, "never finished twice")
	T.eq(Goals.restore(back, { "tag" }), 0, "nothing new the second time")
	T.eq(table.concat(Goals.read("tag,dig"), ","), "tag,dig", "an attribute's comma list")
end)

T.test("a saved record is read warily", function()
	T.eq(#Goals.read(nil), 0, "no record")
	T.eq(#Goals.read(42), 0, "not a record")
	T.eq(#Goals.read({ done = "tag" }), 0, "not a list")
	T.eq(
		table.concat(Goals.read({ done = { "tag", "tag", "buy_a_hat", 7, "win" } }), ","),
		"tag,win",
		"known ids, once each"
	)
	T.eq(table.concat(Goals.read(",,tag,,"), ","), "tag", "empty entries skipped")
	local many = {}
	for _ = 1, 500 do
		table.insert(many, "tag")
	end
	T.eq(#Goals.read({ done = many }), 1, "a flood reads as one")
	T.ok(not Goals.known(string.rep("x", 400)), "a long id is not a goal")
	for _, g in Goals.LIST do
		T.ok(#g.id <= Goals.ID_MAX, `{g.id} fits ID_MAX`)
	end
	T.ok(#Goals.LIST <= Goals.SAVE_MAX, "every goal fits a record")
end)

T.test("collars come with goals done, cosmetic and reachable", function()
	T.eq(#Goals.earned(0), 0, "none at the start")
	T.eq(table.concat(Goals.earned(4), ","), "Terracotta", "the first at four")
	T.eq(#Goals.earned(#Goals.LIST), 3, "every collar with every goal")
	local r = Goals.next_reward(0)
	T.ok(r ~= nil and r.name == "Pipa", "Pipa is next")
	T.eq(Goals.next_reward(#Goals.LIST), nil, "nothing left")
	local coats = fs.readFile("src/client/coats.luau")
	local last = 0
	for _, w in Goals.REWARDS do
		T.ok(w.need > last and w.need <= #Goals.LIST, `{w.name} needs {w.need}, reachable`)
		last = w.need
		T.ok(
			w.kind == "dog"
				or string.find(coats, w.name .. ' = { name = "' .. w.name .. '"', 1, true)
					~= nil,
			`{w.name} has a color`
		)
	end
end)

T.test("every dog is earned but Millie, and a claim to another is refused", function()
	local dogs = 0
	for _, r in Goals.REWARDS do
		dogs += if r.kind == "dog" then 1 else 0
	end
	T.eq(dogs, #Goals.DOGS - 1, "one reward a dog")
	for _, d in Goals.DOGS do
		local need = Goals.dog_need(d.name)
		T.ok(need <= #Goals.LIST, `{d.name} can be earned`)
		T.eq(Goals.dog(d.name, need), d.name, `{d.name} at {need}`)
		if need > 0 then
			T.eq(Goals.dog(d.name, need - 1), nil, `{d.name} not before`)
		end
		T.eq(Goals.dog(d.name, 0, true), d.name, "all open for testing")
	end
	for _, bad in { "Tofu", "Terracotta", "", 7, {}, true } :: { any } do
		T.eq(Goals.dog(bad, 99, true), nil, `no dog called {bad}`)
	end
	T.eq(Goals.dog(nil, 99, true), nil, "nor nil")
end)

T.test("goals tied to a round name a real round and dim only while it is off", function()
	local order = { "Fetch", "Tag", "Tangle", "Football", "Loop", "Wall", "Tio" }
	for id, round in Goals.ROUND do
		T.ok(table.find(order, round) ~= nil, `{id} names {round}`)
		T.ok(Goals.reachable(id, nil), `{id} with every round`)
		T.ok(Goals.reachable(id, order), `{id} with all seven on`)
		T.ok(not Goals.reachable(id, { "Fetch" }), `{id} with only Fetch frenzy`)
	end
	T.ok(Goals.reachable("pigeons", { "Fetch" }), "a goal any round finishes")
	T.ok(not Goals.reachable("paret", { "Fetch", "Tag", "Tio" }), "Pica paret off")
end)

return T
