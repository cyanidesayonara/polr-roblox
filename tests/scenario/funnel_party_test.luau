--!strict
-- The analytics funnel through the server's own loop (BACKLOG item 27): a
-- person joins a party of bots, plays two rounds as a bot would, and the
-- server's funnel records their journey; Configs knobs wait for the next
-- round and stay in range.
local BotBrain = require("../../src/sim/bot_brain")
local FetchHost = require("../../src/sim/fetch_host")
local FetchRound = require("../../src/sim/fetch_round")
local Funnel = require("../../src/sim/funnel")
local InputFrame = require("../../src/sim/input_frame")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")
local TagHost = require("../../src/sim/tag_host")
local TagRound = require("../../src/sim/tag_round")

local ME = 1001

-- The constants knobs change, put back after each test.
local function restore()
	FetchRound.LENGTH, TagRound.LENGTH = 180, 180
	FetchHost.REST, TagHost.REST = 8, 8
end

local function names(events: { Funnel.Event }, kind: string): string
	local out = {}
	for _, e in events do
		if e.kind == kind then
			table.insert(out, `{e.step}{e.name}`)
		end
	end
	return table.concat(out, " ")
end

T.test("a person's first two rounds of Fetch frenzy walk the onboarding funnel", function()
	local h = PartyHost.new("A", 4242, { locked = "Fetch" })
	PartyHost.tune(h, { fetch_seconds = 45, scoreboard_seconds = 4 })
	local f = Funnel.new()
	local brain = BotBrain.new(9, true)
	PartyHost.join(h, ME)
	Funnel.join(f, ME, 0)
	Funnel.set_device(f, ME, Funnel.device("Touch"))
	local events = {}
	local seq = 0
	local ticks = math.ceil((45 * 2 + 4 * 2 + 3) * SimClock.HZ)
	for t = 1, ticks do
		seq += 1
		local frame = BotBrain.fetch(brain, h.fetch, ME, h.scheme.fetch_where, SimClock.DT, h.poles)
		PartyHost.receive(h, ME, string.pack("<I4B", seq, 1) .. InputFrame.to_bytes(frame))
		PartyHost.step(h)
		local look = PartyHost.look(h, ME)
		if look then
			Funnel.observe(f, ME, look, t * SimClock.DT)
		end
		for _, e in Funnel.take(f) do
			table.insert(events, e)
		end
	end
	restore()
	T.eq(
		names(events, "onboarding"),
		"1Joined 2FirstTug 3FirstScore 4FirstRoundEnd 5SecondRoundEnd",
		"the whole onboarding funnel"
	)
	T.eq(
		names(events, "funnel"),
		"1RoundStarted 2RoundEnded 3NextRound 1RoundStarted 2RoundEnded 3NextRound 1RoundStarted",
		"three rounds' flow"
	)
	local wait = 0
	for _, e in events do
		if e.name == "FirstRoundWait" then
			wait = e.value :: number
		end
		if e.name == "RoundPoints" then
			T.ok((e.value :: number) > 0, `the sharp player scored ({e.value})`)
		end
		if e.kind == "funnel" and e.step == 1 then
			T.eq(
				table.concat(e.fields :: { string }, ", "),
				"Round - Fetch, Device - Touch",
				"fields on step 1"
			)
		end
	end
	T.ok(wait < 1, `played within a second of joining ({wait} s)`)
end)

T.test("knobs set mid-round wait for the next round and stay in range", function()
	local h = PartyHost.new("A", 7, { locked = "Fetch" })
	PartyHost.join(h, ME)
	for _ = 1, SimClock.HZ do
		PartyHost.step(h)
	end
	PartyHost.tune(h, { fetch_seconds = 5, scoreboard_seconds = 1000, bots = false })
	T.eq(FetchRound.LENGTH, 180, "the running round keeps its length")
	T.ok(#h.bots > 0, "bots stay for this round")
	local rotated = false
	for _ = 1, (180 + 9) * SimClock.HZ do
		PartyHost.step(h)
		if FetchRound.LENGTH ~= 180 then
			rotated = true
			break
		end
	end
	local length, rest, bots = FetchRound.LENGTH, FetchHost.REST, #h.bots
	restore()
	T.ok(rotated, "applied as the next round began")
	T.eq(length, 30, "5 s held to the 30 s floor")
	T.eq(rest, 30, "1000 s held to the 30 s ceiling")
	T.eq(bots, 0, "the bots left")
end)

T.test("knobs set before any round apply at once, and junk is ignored", function()
	local h = PartyHost.new("A", 7)
	PartyHost.tune(h, { tag_seconds = 0 / 0, fetch_seconds = "lots" :: any })
	T.eq(TagRound.LENGTH, 180, "NaN ignored")
	T.eq(FetchRound.LENGTH, 180, "a string ignored")
	PartyHost.tune(h, { tag_seconds = 90 })
	local length = TagRound.LENGTH
	restore()
	T.eq(length, 90, "applied at once")
end)

return T
