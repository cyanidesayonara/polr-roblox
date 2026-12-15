--!strict
-- A pull request's feel card, read from its body, and what a playtest of
-- it found, written back as a comment (tools/play.luau).
--
-- The card is the "## Feel card" section: setup lines first, then one item
-- a line, "<n>. Do: <what to try>. Expect: <what should happen>." It ends
-- at the next "## " heading.
local FeelCard = {}

export type Item = { n: number, text: string, act: string, expect: string }
export type Card = { setup: { string }, items: { Item } }

export type Result = "pass" | "fail" | "skip"
export type Played = { item: Item, result: Result, note: string }
export type Playtest = {
	pr: number,
	commit: string,
	date: string,
	played: { Played },
	unplayed: { number }, -- items stopped before
	fun: string, -- "4, it made me laugh" or ""
}

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

function FeelCard.parse(body: string): Card?
	local card: Card = { setup = {}, items = {} }
	local inside = false
	local found = false
	for line in string.gmatch(string.gsub(body, "\r", "") .. "\n", "([^\n]*)\n") do
		if string.match(line, "^##%s") then
			if inside then
				break
			end
			inside = string.lower(trim(string.sub(line, 3))) == "feel card"
			found = found or inside
		elseif inside then
			local n, text = string.match(line, "^%s*(%d+)%.%s+(.+)$")
			if n and text then
				local act, expect = string.match(text, "^Do:%s*(.-)%s*Expect:%s*(.-)%s*$")
				table.insert(card.items, {
					n = tonumber(n) :: number,
					text = trim(text),
					act = if act then act else trim(text),
					expect = if expect then expect else "",
				})
			elseif #card.items == 0 and trim(line) ~= "" then
				table.insert(card.setup, trim(line))
			end
		end
	end
	return if found then card else nil
end

-- Programs an item may name for tools/play to run by itself. Anything a
-- command can check is never worth Santtu's play time (AGENTS.md).
local COMMANDS: { [string]: boolean } = { lune = true, stylua = true, selene = true, rojo = true }

-- The command a "Do: run `<command>`" item names, split into program and
-- arguments; nil when the item needs a person. Only plain words: no
-- quotes, pipes or redirects, so nothing reaches a shell.
function FeelCard.command(item: Item): { string }?
	local line = string.match(item.act, "^[Rr]un%s+`([^`]+)`")
	if line == nil or string.find(line, "[\"'|&;<>$]") then
		return nil
	end
	local words = {}
	for word in string.gmatch(line, "%S+") do
		table.insert(words, word)
	end
	if #words == 0 or not COMMANDS[words[1]] then
		return nil
	end
	return words
end

-- playtested when every item passed or was skipped and one passed;
-- needs-work when any failed; nil when nothing was played.
function FeelCard.verdict(t: Playtest): string?
	local passed = 0
	for _, p in t.played do
		if p.result == "fail" then
			return "needs-work"
		elseif p.result == "pass" then
			passed += 1
		end
	end
	return if passed > 0 then "playtested" else nil
end

local WORD = { pass = "Pass", fail = "Fail", skip = "Skipped" }

function FeelCard.comment(t: Playtest): string
	local lines = {
		"## Playtest",
		"",
		`Played {t.date} at {string.sub(t.commit, 1, 7)}.`,
		"",
	}
	for _, p in t.played do
		local line = `{p.item.n}. **{WORD[p.result]}.** {p.item.text}`
		if p.note ~= "" then
			line ..= `\n   Note: {p.note}`
		end
		table.insert(lines, line)
	end
	if #t.unplayed > 0 then
		local ns = {}
		for _, n in t.unplayed do
			table.insert(ns, tostring(n))
		end
		table.insert(lines, "")
		table.insert(lines, `Not played: {table.concat(ns, ", ")}.`)
	end
	if t.fun ~= "" then
		table.insert(lines, "")
		table.insert(lines, `Fun: {t.fun}`)
	end
	local verdict = FeelCard.verdict(t)
	table.insert(lines, "")
	table.insert(lines, `Verdict: {verdict or "not played"}.`)
	return table.concat(lines, "\n") .. "\n"
end

return FeelCard
