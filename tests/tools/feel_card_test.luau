--!strict
-- The playtest walker reads feel cards as pull requests write them and
-- writes back what was found.
local FeelCard = require("../../tools/lib/feel_card")
local T = require("../lib/t")

local BODY = [[
Backlog item 12.

- Some change.

## Feel card

In the Test tab, set Clients to 2 and press Start.

1. Do: start with one client. Expect: "Waiting for another dog".
2. Do: as it, run into the other dog. Expect: "Got you!" over yours.
3. Just look around.

## Notes

4. Do: not an item. Expect: ignored.
]]

T.test("a card reads as setup and items, and stops at the next heading", function()
	local card = FeelCard.parse(BODY)
	T.ok(card ~= nil, "found")
	local c = card :: FeelCard.Card
	T.eq(#c.setup, 1, "one setup line")
	T.eq(c.setup[1], "In the Test tab, set Clients to 2 and press Start.", "the setup")
	T.eq(#c.items, 3, "three items")
	T.eq(c.items[2].act, "as it, run into the other dog.", "what to do")
	T.eq(c.items[2].expect, '"Got you!" over yours.', "what to expect")
	T.eq(c.items[3].act, "Just look around.", "an item without Do and Expect is all action")
end)

T.test("a body without a card has none", function()
	T.eq(FeelCard.parse("## Summary\n\n1. Do: x. Expect: y.\n"), nil, "no card")
	local card = FeelCard.parse("## feel card\r\n1. Do: a. Expect: b.\r\n") :: FeelCard.Card
	T.eq(#card.items, 1, "any case, Windows line ends")
	T.eq(card.items[1].expect, "b.", "no stray carriage return")
end)

local function played(results: { FeelCard.Result }): FeelCard.Playtest
	local card = FeelCard.parse(BODY) :: FeelCard.Card
	local t: FeelCard.Playtest = {
		pr = 9,
		commit = "394eb47abcdef",
		date = "2026-12-13",
		played = {},
		unplayed = {},
		fun = "",
	}
	for i, r in results do
		table.insert(t.played, {
			item = card.items[i],
			result = r,
			note = if r == "fail" then "the bandana stayed" else "",
		})
	end
	return t
end

T.test("the verdict follows the results", function()
	T.eq(FeelCard.verdict(played({ "pass", "pass", "skip" })), "playtested", "passes and a skip")
	T.eq(FeelCard.verdict(played({ "pass", "fail", "pass" })), "needs-work", "one fail")
	T.eq(FeelCard.verdict(played({ "skip", "skip" })), nil, "all skipped is not played")
	T.eq(FeelCard.verdict(played({})), nil, "nothing")
end)

T.test("the comment says what was played and found", function()
	local t = played({ "pass", "fail" })
	t.fun = "4, the wrap tag is great"
	local c = FeelCard.comment(t)
	T.ok(string.find(c, "Played 2026-12-13 at 394eb47.", 1, true) ~= nil, "date and commit")
	T.ok(string.find(c, "2. **Fail.** Do: as it", 1, true) ~= nil, "the failed item")
	T.ok(string.find(c, "Note: the bandana stayed", 1, true) ~= nil, "its note")
	T.ok(string.find(c, "Fun: 4, the wrap tag is great", 1, true) ~= nil, "the fun")
	T.ok(string.find(c, "Verdict: needs-work.", 1, true) ~= nil, "the verdict")
	T.eq(string.find(c, "Not played", 1, true), nil, "every item played")
	t.unplayed = { 3 }
	T.ok(
		string.find(FeelCard.comment(t), "Not played: 3.", 1, true) ~= nil,
		"an item stopped before"
	)
end)

-- PR 28 and 32 playtests: items like "run `lune run tests/run --only=x`"
-- cost Santtu play time on what a command checks. tools/play runs them.
T.test("a run-a-command item is recognized and split, anything else needs a person", function()
	local function item(act: string): FeelCard.Item
		return { n = 1, text = act, act = act, expect = "" }
	end
	local cmd = FeelCard.command(item("run `lune run tests/run --only=tangle_test`."))
	T.ok(cmd ~= nil, "a lune command")
	local c = cmd :: { string }
	T.eq(#c, 4, "four words")
	T.eq(c[1], "lune", "the program")
	T.eq(c[4], "--only=tangle_test", "its last argument")
	T.ok(FeelCard.command(item("Run `stylua --check src`")) ~= nil, "capital Run")
	T.eq(FeelCard.command(item("whirl your human round a lamppost")), nil, "a play item")
	T.eq(FeelCard.command(item("run `rm -rf src`")), nil, "a program not on the list")
	T.eq(FeelCard.command(item("run `lune run x | tee y`")), nil, "a pipe")
	T.eq(FeelCard.command(item('run `lune run "x"`')), nil, "quotes")
	T.eq(FeelCard.command(item("review `src/sim/x.luau`")), nil, "not a run item")
end)

return T
