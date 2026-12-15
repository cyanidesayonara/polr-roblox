--!strict
-- The analytics funnel's rules (BACKLOG item 27): steps go out once, in
-- order, a milestone reached early waits for the step before it, and each
-- round is its own RoundFlow session.
local Funnel = require("../../src/sim/funnel")
local T = require("../lib/t")

local function look(
	key: string,
	phase: "waiting" | "playing" | "scores",
	score: number?,
	tugging: boolean?
): Funnel.Look
	return {
		round = "Fetch",
		key = key,
		phase = phase,
		score = score or 0,
		tugging = tugging == true,
	}
end

local function names(events: { Funnel.Event }, kind: string): string
	local out = {}
	for _, e in events do
		if e.kind == kind then
			table.insert(out, `{e.step or ""}{e.name}`)
		end
	end
	return table.concat(out, " ")
end

T.test("a player's first two rounds walk the whole onboarding funnel once", function()
	local f = Funnel.new()
	Funnel.join(f, 7, 0)
	Funnel.set_device(f, 7, Funnel.device("Touch"))
	Funnel.observe(f, 7, look("F1", "waiting"), 1)
	Funnel.observe(f, 7, look("F1", "playing", 0, true), 3.25)
	Funnel.observe(f, 7, look("F1", "playing", 2), 4)
	Funnel.observe(f, 7, look("F1", "playing", 2), 5)
	Funnel.observe(f, 7, look("F1", "scores", 2), 6)
	Funnel.observe(f, 7, look("F1", "scores", 2), 7)
	Funnel.observe(f, 7, look("F2", "playing"), 8)
	Funnel.observe(f, 7, look("F2", "scores"), 9)
	Funnel.observe(f, 7, look("F3", "playing"), 10)
	local out = Funnel.take(f)
	T.eq(
		names(out, "onboarding"),
		"1Joined 2FirstTug 3FirstScore 4FirstRoundEnd 5SecondRoundEnd",
		"onboarding"
	)
	T.eq(
		names(out, "funnel"),
		"1RoundStarted 2RoundEnded 3NextRound 1RoundStarted 2RoundEnded 3NextRound 1RoundStarted",
		"round flow"
	)
	T.eq(
		names(out, "custom"),
		"FirstRoundWait RoundPoints RoundPoints",
		"one wait, points each round"
	)
	for _, e in out do
		if e.name == "RoundPoints" then
			T.ok(e.value == 2 or e.value == 0, `points {e.value}`)
		end
		if e.name == "FirstRoundWait" then
			T.eq(e.value, 3.3, "waited from join to playing, to a tenth")
			T.eq((e.fields :: { string })[1], "Device - Touch", "device field")
		end
	end
	T.eq(#Funnel.take(f), 0, "taken")
end)

T.test("round flow sessions are per player and round, with the fields on step 1", function()
	local f = Funnel.new()
	Funnel.join(f, 7, 0)
	Funnel.observe(f, 7, look("Tag3", "playing"), 1)
	T.eq(#Funnel.take(f), 1, "only Joined while the client has not said its device")
	Funnel.observe(f, 7, look("Tag3", "playing"), Funnel.DEVICE_WAIT)
	local first: Funnel.Event? = nil
	for _, e in Funnel.take(f) do
		if e.kind == "funnel" then
			first = e
		end
	end
	local e = first :: Funnel.Event
	T.eq(e.session, "7:Tag3", "session")
	T.eq((e.fields :: { string })[1], "Round - Fetch", "round field")
	T.eq((e.fields :: { string })[2], "Device - Unknown", "no device said in time")
end)

T.test("a score before the first tug waits for it, so no step is marked done unearned", function()
	local f = Funnel.new()
	Funnel.join(f, 1, 0)
	Funnel.set_device(f, 1, Funnel.device("Gamepad"))
	Funnel.observe(f, 1, look("F1", "playing", 3), 1)
	T.eq(names(Funnel.take(f), "onboarding"), "1Joined", "the score waits")
	Funnel.observe(f, 1, look("F1", "scores", 3), 2)
	T.eq(names(Funnel.take(f), "onboarding"), "", "the round end waits too")
	Funnel.observe(f, 1, look("F2", "playing", 0, true), 3)
	T.eq(
		names(Funnel.take(f), "onboarding"),
		"2FirstTug 3FirstScore 4FirstRoundEnd",
		"all out in order"
	)
end)

T.test("a round joined at its scoreboard is not counted as ended", function()
	local f = Funnel.new()
	Funnel.join(f, 1, 0)
	Funnel.set_device(f, 1, Funnel.device("Gamepad"))
	Funnel.observe(f, 1, look("F1", "scores"), 1)
	Funnel.observe(f, 1, look("F2", "playing"), 2)
	local out = Funnel.take(f)
	T.eq(names(out, "funnel"), "1RoundStarted", "only the round played")
end)

T.test("a client's device is one of three, or unknown", function()
	T.eq(Funnel.device("KeyboardAndMouse"), "Device - Keyboard", "keyboard")
	T.eq(Funnel.device("Gamepad"), "Device - Gamepad", "gamepad")
	T.eq(Funnel.device("Phone; drop table"), "Device - Unknown", "made up")
	T.eq(Funnel.device(42), "Device - Unknown", "not a string")
end)

T.test("a player who leaves and rejoins starts the funnel state afresh", function()
	local f = Funnel.new()
	Funnel.join(f, 1, 0)
	Funnel.set_device(f, 1, Funnel.device("Gamepad"))
	Funnel.leave(f, 1)
	Funnel.observe(f, 1, look("F1", "playing"), 1)
	T.eq(#Funnel.take(f), 1, "only the first Joined")
end)

return T
