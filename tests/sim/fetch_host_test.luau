--!strict
-- FetchHost: runs Fetch frenzy by player id (works solo from 1 player),
-- round-trips its compact wire message and signals when the scoreboard ends.
local FetchHost = require("../../src/sim/fetch_host")
local FetchRound = require("../../src/sim/fetch_round")
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")

local function nowhere(_id: number): FetchHost.Where
	return {
		dog = vector.create(0, 0, 0),
		human = vector.create(0, 0, 5),
		planted = false,
		whirling = false,
		flung = false,
	}
end

T.test("starts playing immediately with a single player", function()
	local h = FetchHost.new(1)
	T.eq(FetchHost.read(FetchHost.message(h)).phase, "waiting", "empty server waits")
	FetchHost.join(h, 42)
	FetchHost.step(h, nowhere, SimClock.DT)
	local shown = FetchHost.read(FetchHost.message(h))
	T.eq(shown.phase, "playing", "solo player starts immediately")
	T.eq(#shown.items, FetchRound.DIG_SPOTS + FetchRound.STICKS, "all items packed")
	T.eq(#shown.players, 1, "one player")
end)

T.test("digging, sniffing and scoring round-trip through FetchHost.message", function()
	local h = FetchHost.new(3)
	FetchHost.join(h, 99)
	-- Pick a big stick for an instant pickup and score event.
	local stick: FetchRound.Item? = nil
	for _, it in h.round.items do
		if it.kind == "stick" then
			stick = it
			break
		end
	end
	local st = stick :: FetchRound.Item

	local sniffed = FetchHost.bark(h, 99, nowhere)
	T.ok(sniffed > 0, "bark sniffs a buried spot")

	-- Touch the stick, then bring it to the human.
	FetchHost.step(h, function()
		return {
			dog = st.position,
			human = st.position + vector.create(5, 0, 0),
			planted = false,
			whirling = false,
			flung = false,
		}
	end, SimClock.DT)
	FetchHost.step(h, function()
		return {
			dog = st.position + vector.create(5, 0, 0),
			human = st.position + vector.create(5, 0, 0),
			planted = false,
			whirling = false,
			flung = false,
		}
	end, SimClock.DT)

	local shown = FetchHost.read(FetchHost.message(h))
	T.eq(shown.players[1].points, FetchRound.POINTS_STICK, "3 points on the wire")
	T.eq(shown.players[1].sniff_id, sniffed, "sniff target on the wire")
	T.ok(shown.event ~= nil, "score event sent once")
	local ev = shown.event :: any
	T.eq(ev.by, 99, "event names player id")
	T.eq(ev.kind, "stick", "event names stick")
	T.eq(ev.points, FetchRound.POINTS_STICK, "event carries points")
	T.eq(FetchHost.read(FetchHost.message(h)).event, nil, "event sent only once")
end)

T.test("the message names whose dog carries what", function()
	local h = FetchHost.new(3)
	local ids = { 11, -2, 33, 44, 55, 66, 77, 88 }
	for _, id in ids do
		FetchHost.join(h, id)
	end
	for _, it in FetchHost.read(FetchHost.message(h)).items do
		T.eq(it.carrier, 0, "on the ground")
	end
	for i in ids do
		local it = h.round.items[i]
		it.carrier = i
		it.buried = false
	end
	local shown = FetchHost.read(FetchHost.message(h)).items
	for i, id in ids do
		T.eq(shown[i].carrier, id, `item {i}`)
		T.eq(shown[i].kind, h.round.items[i].kind, "and still what it is")
		T.eq(shown[i].buried, false, "out of the ground")
	end
	T.eq(shown[9].carrier, 0, "the rest lie where they were")
	T.eq(shown[9].buried, h.round.items[9].buried, "buried or not")
end)

T.test("scoreboard runs for REST seconds and returns true when finished", function()
	local h = FetchHost.new(2)
	FetchHost.join(h, 7)
	FetchHost.step(h, nowhere, FetchRound.LENGTH)
	T.eq(FetchHost.read(FetchHost.message(h)).phase, "scores", "in scoreboard")
	local rotated = false
	for _ = 1, math.ceil((FetchHost.REST + 0.5) * SimClock.HZ) do
		if FetchHost.step(h, nowhere, SimClock.DT) then
			rotated = true
			break
		end
	end
	T.ok(rotated, "signals scoreboard end for round rotation")
	T.eq(FetchHost.read(FetchHost.message(h)).phase, "playing", "fresh round playing")
end)

return T
