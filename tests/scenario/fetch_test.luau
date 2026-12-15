--!strict
-- Fetch frenzy (docs/rounds/fetch-frenzy.md): solo dig-carry-score, 3-point
-- sticks in the open, Bark sniffing on a cooldown, whirl-to-steal dropping
-- items, late joiners and round end.
local FetchRound = require("../../src/sim/fetch_round")
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")

local function empty_view(n: number): FetchRound.View
	local v: FetchRound.View = { dogs = {}, humans = {}, planted = {}, flung = {} }
	for i = 1, n do
		v.dogs[i] = vector.create(i * 10, 0, 10)
		v.humans[i] = vector.create(i * 10, 0, 15)
		v.planted[i] = false
		v.flung[i] = false
	end
	return v
end

T.test("a solo dog digs up a treasure, carries it to her human and scores", function()
	local r = FetchRound.new(1, 7)
	T.eq(#r.items, FetchRound.DIG_SPOTS + FetchRound.STICKS, "20 dig spots + 3 sticks")

	-- Find the first buried treasure.
	local target: FetchRound.Item? = nil
	for _, it in r.items do
		if it.buried then
			target = it
			break
		end
	end
	T.ok(target ~= nil, "has a buried treasure")
	local item = target :: FetchRound.Item

	local v = empty_view(1)
	v.dogs[1] = item.position
	v.humans[1] = item.position + vector.create(6, 0, 0)
	v.planted[1] = true

	-- Halfway through digging, still buried.
	for _ = 1, math.floor(FetchRound.DIG_TIME * 0.5 * SimClock.HZ) do
		FetchRound.step(r, v, SimClock.DT)
	end
	T.eq(r.carrying[1], 0, "not unearthed yet")

	-- Finish digging.
	for _ = 1, math.ceil(FetchRound.DIG_TIME * 0.6 * SimClock.HZ) do
		FetchRound.step(r, v, SimClock.DT)
	end
	T.eq(r.carrying[1], item.id, "unearthed and carrying")
	T.ok(not item.buried, "no longer buried")

	-- Run back to her human's feet.
	v.planted[1] = false
	v.dogs[1] = v.humans[1]
	FetchRound.step(r, v, SimClock.DT)
	T.eq(r.carrying[1], 0, "delivered")
	T.eq(r.scores[1], FetchRound.POINTS_SMALL, "1 point scored")
	T.eq(#r.items, FetchRound.DIG_SPOTS + FetchRound.STICKS, "a fresh treasure respawned")
end)

T.test("a big stick is picked up without digging and scores 3 points", function()
	local r = FetchRound.new(1, 3)
	local stick: FetchRound.Item? = nil
	for _, it in r.items do
		if it.kind == "stick" then
			stick = it
			break
		end
	end
	T.ok(stick ~= nil, "has a big stick")
	local st = stick :: FetchRound.Item
	T.ok(not st.buried, "sticks lie in the open")

	local v = empty_view(1)
	v.dogs[1] = st.position
	v.humans[1] = st.position + vector.create(5, 0, 0)
	FetchRound.step(r, v, SimClock.DT)
	T.eq(r.carrying[1], st.id, "picked up on touch")

	v.dogs[1] = v.humans[1]
	FetchRound.step(r, v, SimClock.DT)
	T.eq(r.scores[1], FetchRound.POINTS_STICK, "3 points for a big stick")
end)

T.test("bark sniffs the nearest buried treasure on a cooldown", function()
	local r = FetchRound.new(1, 11)
	local v = empty_view(1)
	local id = FetchRound.bark(r, v, 1)
	T.ok(id > 0, "found a buried treasure")
	T.eq(r.sniff_target[1], id, "glinting target set")
	T.eq(r.sniff_timer[1], FetchRound.SNIFF_TIME, "glint lasts 2 s")
	T.eq(FetchRound.bark(r, v, 1), 0, "cooldown blocks immediate second sniff")

	FetchRound.step(r, v, FetchRound.SNIFF_TIME + 0.1)
	T.eq(r.sniff_target[1], 0, "glint clears after 2 s")
	FetchRound.step(r, v, FetchRound.SNIFF_COOLDOWN)
	T.ok(FetchRound.bark(r, v, 1) > 0, "can sniff again off cooldown")
end)

T.test("a flung human knocks a carried treasure loose", function()
	local r = FetchRound.new(2, 5)
	local stick: FetchRound.Item? = nil
	for _, it in r.items do
		if it.kind == "stick" then
			stick = it
			break
		end
	end
	local st = stick :: FetchRound.Item

	local v = empty_view(2)
	v.dogs[1] = st.position
	v.humans[1] = st.position + vector.create(5, 0, 0)
	FetchRound.step(r, v, SimClock.DT)
	T.eq(r.carrying[1], st.id, "pair 1 carries the stick")

	-- Pair 2's flung human flies through pair 1's dog.
	v.humans[2] = v.dogs[1] + vector.create(0.5, 0, 0)
	v.flung[2] = true
	FetchRound.step(r, v, SimClock.DT)
	T.eq(r.carrying[1], 0, "pair 1 dropped the stick")
	T.eq(st.carrier, 0, "stick is free on the ground")
end)

T.test("pairs join and leave cleanly, and the round ends at LENGTH", function()
	local r = FetchRound.new(1, 1)
	FetchRound.join(r)
	T.eq(#r.scores, 2, "two pairs")
	FetchRound.leave(r, 1)
	T.eq(#r.scores, 1, "one pair left")

	local v = empty_view(1)
	FetchRound.step(r, v, FetchRound.LENGTH)
	T.ok(r.over, "round ends at 3 minutes")
end)

T.test("a late joiner is shown the nearest treasure at once, free of the sniff cooldown", function()
	local r = FetchRound.new(1, 7)
	local v = empty_view(1)
	FetchRound.step(r, v, 1)
	FetchRound.join(r)
	T.eq(r.welcome[2], true, "joined late")
	-- Before her pair shows it stands nowhere: no glint yet.
	v.dogs[2] = vector.create(1e6, 0, 1e6)
	v.humans[2] = vector.create(1e6, 0, 1e6)
	v.planted[2] = false
	v.flung[2] = false
	FetchRound.step(r, v, SimClock.DT)
	T.eq(r.sniff_target[2], 0, "no glint for a pair nowhere")
	v.dogs[2] = vector.create(20, 0, 30)
	v.humans[2] = vector.create(21, 0, 31)
	FetchRound.step(r, v, SimClock.DT)
	local best, best_d = 0, math.huge
	for _, it in r.items do
		local d = math.sqrt((it.position.x - 20) ^ 2 + (it.position.z - 30) ^ 2)
		if it.buried and d < best_d then
			best, best_d = it.id, d
		end
	end
	T.eq(r.sniff_target[2], best, "the nearest buried treasure glints")
	T.near(
		r.sniff_timer[2],
		FetchRound.WELCOME_GLINT - SimClock.DT,
		1e-6,
		"for the welcome's length"
	)
	T.eq(r.sniff_cooldown[2], 0, "and she can still sniff")
	T.eq(r.welcome[2], false, "once")
	T.eq(r.welcome[1], false, "a pair there from the start gets no welcome")
end)

return T
