--!strict
-- The launch-day switch (BACKLOG item 50): rounds left out by Net's
-- RoundsOff attribute or the RoundsOff Configs key never come up, in the
-- rotation or the vote, and Fetch frenzy can never be turned off.
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")

local SEED = 4242
-- The lengths every other test expects. Knobs wait for a host's next
-- round once it has stepped, so they go back through a fresh host, which
-- applies them at once (the round modules' constants are shared).
local function restore()
	PartyHost.tune(PartyHost.new("A", SEED), {
		fetch_seconds = 180,
		tag_seconds = 180,
		tangle_seconds = 180,
		loop_seconds = 240,
		tio_seconds = 180,
		scoreboard_seconds = 8,
	})
end

local function two(options: any?): PartyHost.PartyHost
	local h = PartyHost.new("A", SEED, options)
	PartyHost.join(h, 1001)
	PartyHost.join(h, 1002)
	return h
end

-- The round after each one, from every round, with nobody voting.
local function after(h: PartyHost.PartyHost): { [string]: string }
	local was = h.mode
	local out = {}
	for _, name in PartyHost.ORDER do
		h.mode = name :: any
		out[name] = PartyHost.next_mode(h)
	end
	h.mode = was
	return out
end

T.test(
	"names are read in any case, with commas or spaces; unknown ones and Fetch are ignored",
	function()
		local off = PartyHost.rounds_off("tio, Wall  FOOTBALL,Fetch,Snowball")
		T.ok(off.Tio and off.Wall and off.Football, "three off")
		T.ok(not off.Fetch, "Fetch frenzy stays on")
		T.ok(not off.Snowball, "no such round")
		T.eq(next(PartyHost.rounds_off(nil)), nil, "nothing set")
		T.eq(next(PartyHost.rounds_off(12)), nil, "not a string")
		T.eq(next(PartyHost.rounds_off("")), nil, "empty")
	end
)

T.test("with nothing off the rotation is as before", function()
	local a = after(two())
	T.eq(a.Fetch, "Tag")
	T.eq(a.Tag, "Tangle")
	T.eq(a.Tangle, "Football")
	T.eq(a.Football, "Loop")
	T.eq(a.Loop, "Wall")
	T.eq(a.Wall, "Tio")
	T.eq(a.Tio, "Fetch")
	local alone = PartyHost.new("A", SEED, { bots = false })
	PartyHost.join(alone, 1001)
	T.eq(after(alone).Fetch, "Fetch", "one pair with no bots plays Fetch frenzy")
	local b = PartyHost.new("B", SEED)
	PartyHost.join(b, 1001)
	PartyHost.join(b, 1002)
	T.eq(after(b).Tag, "Fetch", "scheme B goes from Tag back to Fetch frenzy")
end)

T.test("a round turned off is skipped, wherever it falls", function()
	local a = after(two({ rounds_off = "Tangle, Wall" }))
	T.eq(a.Tag, "Football", "past Tangle")
	T.eq(a.Loop, "Tio", "past Pica paret")
	T.eq(a.Tangle, "Football", "a round already playing when it went off hands on")
	local only_fetch = after(two({ rounds_off = "Tag Tangle Football Loop Wall Tio" }))
	for name, nxt in only_fetch do
		T.eq(nxt, "Fetch", `{name} hands on to Fetch frenzy`)
	end
	local last_off = after(two({ rounds_off = "Tio" }))
	T.eq(last_off.Wall, "Fetch", "the last round off wraps to Fetch frenzy")
end)

T.test("the Configs key turns rounds off and on again at once, mid-round", function()
	local h = two()
	PartyHost.step(h)
	PartyHost.tune(h, { rounds_off = "tag" })
	T.eq(PartyHost.next_mode(h), "Tangle", "off before the round ends")
	T.eq(table.concat(PartyHost.off_list(h), ","), "Tag", "the log's list")
	PartyHost.tune(h, { fetch_seconds = 60 })
	T.eq(PartyHost.next_mode(h), "Tangle", "other knobs leave it alone")
	PartyHost.tune(h, { rounds_off = "" })
	T.eq(PartyHost.next_mode(h), "Tag", "empty turns everything back on")
end)

T.test("a whole party never plays or offers a round that is off", function()
	local h = two({ rounds_off = "Tag, Football, Wall" })
	PartyHost.tune(h, {
		fetch_seconds = 30,
		tangle_seconds = 30,
		loop_seconds = 60,
		tio_seconds = 30,
		scoreboard_seconds = 3,
	})
	local played = { h.mode }
	for _ = 1, 600 * SimClock.HZ do
		local was = h.mode
		PartyHost.step(h)
		if h.vote.open then
			for _, option in h.vote.options do
				T.ok(not h.off[option], `the vote offered {option}`)
			end
		end
		if h.mode ~= was then
			table.insert(played, h.mode)
			if #played >= 5 then
				break
			end
		end
	end
	for _, name in played do
		T.ok(name ~= "Tag" and name ~= "Football" and name ~= "Wall", `{name} played`)
	end
	T.ok(#played >= 5, `five rounds played ({table.concat(played, ", ")})`)
	restore()
end)

T.test("How to play lists the rounds the server plays", function()
	local function on(h: PartyHost.PartyHost): string
		return table.concat(PartyHost.on_list(h), ",")
	end
	T.eq(on(two()), "Fetch,Tag,Tangle,Football,Loop,Wall,Tio", "all seven")
	T.eq(on(two({ rounds_off = "Wall, Tio" })), "Fetch,Tag,Tangle,Football,Loop", "two off")
	local h = two()
	PartyHost.tune(h, { rounds_off = "loop" })
	T.eq(on(h), "Fetch,Tag,Tangle,Football,Wall,Tio", "off live from Configs")
	T.eq(on(two({ locked = "Wall" })), "Wall", "a locked round alone")
	local b = PartyHost.new("B", SEED)
	T.eq(on(b), "Fetch,Tag", "scheme B plays two")
end)

T.test("a locked round plays even if it is off", function()
	local h = two({ locked = "Wall", rounds_off = "Wall" })
	T.eq(h.mode, "Wall", "locked")
	T.eq(PartyHost.next_mode(h), "Wall", "and plays on")
end)

return T
