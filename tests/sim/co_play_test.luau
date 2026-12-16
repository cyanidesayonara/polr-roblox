--!strict
-- Co-play's rules (BACKLOG item 28): the invite card shows once a session,
-- on a player's second scoreboard, and goes with it; the Friend coat is
-- granted once and never again, and only a real referrer counts.
local CoPlay = require("../../src/sim/co_play")
local T = require("../lib/t")

-- The card's state over a run of round phases, one letter each:
-- w waiting, p playing, s scores; "C" where the card shows.
local function run(phases: string, close_at: number?): string
	local c = CoPlay.card()
	local out = {}
	local names = { w = "waiting", p = "playing", s = "scores" }
	for i = 1, #phases do
		if i == close_at then
			CoPlay.close(c)
		end
		table.insert(out, if CoPlay.see(c, names[string.sub(phases, i, i)]) then "C" else ".")
	end
	return table.concat(out)
end

T.test("the card shows on the second scoreboard, once, and goes with it", function()
	T.eq(run("wppsspppssspppss"), "........CCC.....", "second scoreboard only")
	T.eq(run("ppss"), "....", "never after one round")
	T.eq(run("psspssss"), "....CCCC", "one long scoreboard keeps it up")
end)

T.test("closing the card keeps it closed for the session", function()
	T.eq(run("psspssspss", 6), "....C.....", "Not now")
end)

T.test("only a real referrer counts", function()
	T.eq(CoPlay.referrer(10, 0), nil, "no invite")
	T.eq(CoPlay.referrer(10, 10), nil, "not yourself")
	T.eq(CoPlay.referrer(10, "11"), nil, "not a string")
	T.eq(CoPlay.referrer(10, nil), nil, "nothing")
	T.eq(CoPlay.referrer(10, 11), 11, "a friend")
end)

T.test("the Friend coat is granted once, whoever invites", function()
	local r = CoPlay.record(nil)
	T.eq(r.friend_coat, false, "starts without")
	local r2, granted = CoPlay.grant(r, "invited")
	T.eq(granted, true, "joined from an invite")
	local r3, again = CoPlay.grant(r2, "inviter")
	T.eq(again, false, "inviting later grants nothing more")
	T.eq(r3.came, "invited", "the record keeps how it came")
	local saved = CoPlay.record({ friend_coat = true, came = "inviter", junk = 5 })
	T.eq(saved.friend_coat, true, "a saved record loads")
	T.eq(CoPlay.record({ friend_coat = "yes" }).friend_coat, false, "a bad record is empty")
end)

return T
