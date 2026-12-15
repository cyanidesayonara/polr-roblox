--!strict
-- Playtest a pull request in one command (docs/TOOLING.md, Playtesting):
-- switch to its branch, start `rojo serve`, walk its feel card item by
-- item while you play in Studio, then put the results on the pull request
-- as a comment and a `playtested` or `needs-work` label. Run from the repo
-- root:
--
--   lune run tools/play          the queue: open pull requests, unplayed first
--   lune run tools/play 9        pull request 9
--   lune run tools/play --list   the queue, and nothing else
--   lune run tools/play 9 --dry  play 9 but post nothing
--
-- Nothing goes on GitHub until you say yes at the end. Results also stay
-- in out/playtest/. Needs gh, git and rojo on the PATH.
local DateTime = require("@lune/datetime")
local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")
local task = require("@lune/task")

local FeelCard = require("./lib/feel_card")

local LABELS = {
	playtested = { color = "1fc9b7", text = "Every feel card item passed" },
	["needs-work"] = { color = "e5487a", text = "A feel card item failed" },
}

local function run(program: string, args: { string }): string
	local r = process.exec(program, args)
	if not r.ok then
		error(`{program} {table.concat(args, " ")} failed: {r.stderr}`, 0)
	end
	return r.stdout
end

local function say(text: string)
	stdio.write(text .. "\n")
end

-- A line of answer, trimmed; nil when input has ended. Plain lines rather
-- than Lune's prompts, which abort the whole run when input is not a
-- terminal and so would strand the checkout on the pull request's branch.
local function answer(question: string): string?
	stdio.write(question .. " > ")
	local line = stdio.readLine()
	if line == nil then
		return nil
	end
	return (string.gsub(line, "^%s*(.-)%s*$", "%1"))
end

-- One of options by number; nil when input has ended or nothing fits.
local function choose(question: string, options: { string }): number?
	say(question)
	for i, o in options do
		say(`  {i}. {o}`)
	end
	local a = answer("Number (Enter for 1)")
	if a == nil then
		return nil
	end
	if a == "" then
		return 1
	end
	local n = tonumber(a)
	return if n and options[n] then n else nil
end

local function bold(text: string): string
	return stdio.style("bold") .. text .. stdio.style("reset")
end

type Pr = {
	number: number,
	title: string,
	headRefName: string,
	baseRefName: string,
	labels: { { name: string } },
}

local function label_of(pr: Pr): string?
	for _, l in pr.labels do
		if LABELS[l.name] then
			return l.name
		end
	end
	return nil
end

local function queue(): { Pr }
	local prs: { Pr } = serde.decode(
		"json",
		run("gh", {
			"pr",
			"list",
			"--state",
			"open",
			"--limit",
			"50",
			"--json",
			"number,title,headRefName,baseRefName,labels",
		})
	)
	table.sort(prs, function(a, b)
		local pa, pb = label_of(a) == "playtested", label_of(b) == "playtested"
		if pa ~= pb then
			return pb
		end
		return a.number < b.number
	end)
	return prs
end

local function describe(pr: Pr, prs: { Pr }): string
	local on = ""
	for _, other in prs do
		if other.headRefName == pr.baseRefName then
			on = ` (on #{other.number})`
		end
	end
	return `#{pr.number} {pr.title}{on}  [{label_of(pr) or "unplayed"}]`
end

local function ensure_labels()
	local have = {}
	for _, l in
		serde.decode("json", run("gh", { "label", "list", "--limit", "200", "--json", "name" }))
	do
		have[l.name] = true
	end
	for name, l in LABELS do
		if not have[name] then
			run("gh", { "label", "create", name, "--color", l.color, "--description", l.text })
		end
	end
end

local function post(t: FeelCard.Playtest, verdict: string, file: string)
	ensure_labels()
	run("gh", { "pr", "comment", tostring(t.pr), "--body-file", file })
	local other = if verdict == "playtested" then "needs-work" else "playtested"
	run("gh", { "pr", "edit", tostring(t.pr), "--add-label", verdict, "--remove-label", other })
end

-- Runs a command item instead of asking: its exit code is the result.
local function auto(item: FeelCard.Item, words: { string }, of: number): FeelCard.Played
	local line = table.concat(words, " ")
	say("")
	say(bold(`{item.n}/{of}  Running by itself: {line}`))
	local ok, r = pcall(process.exec, words[1], table.move(words, 2, #words, 1, {}))
	if ok and r.ok then
		say("      passed")
		return { item = item, result = "pass", note = `checked automatically: {line}` }
	end
	local why = if ok then `exit code {r.code}` else tostring(r)
	say(`      failed ({why})`)
	return { item = item, result = "fail", note = `checked automatically: {line} failed, {why}` }
end

-- Asks about one item; nil when the player wants to stop.
local function ask(item: FeelCard.Item, of: number): FeelCard.Played?
	local words = FeelCard.command(item)
	if words then
		return auto(item, words, of)
	end
	say("")
	say(bold(`{item.n}/{of}  Do: {item.act}`))
	if item.expect ~= "" then
		say(`      Expect: {item.expect}`)
	end
	local said = answer("Enter: pass   f: fail   s: skip   q: stop   or type a note")
	if said == nil then
		return nil
	end
	local lower = string.lower(said)
	if lower == "" then
		return { item = item, result = "pass", note = "" }
	elseif lower == "q" then
		return nil
	elseif lower == "s" then
		return { item = item, result = "skip", note = "" }
	elseif lower == "f" then
		return { item = item, result = "fail", note = answer("What happened instead?") or "" }
	end
	local pick = choose("Pass, fail or skip?", { "pass", "fail", "skip" }) or 1
	local results: { FeelCard.Result } = { "pass", "fail", "skip" }
	return { item = item, result = results[pick], note = said }
end

local function serving(): boolean
	local ok, r = pcall(net.request, "http://localhost:34872/api/rojo")
	return ok and r.ok
end

local function walk(n: number, dry: boolean)
	local pr = serde.decode(
		"json",
		run(
			"gh",
			{ "pr", "view", tostring(n), "--json", "number,title,body,headRefName,headRefOid" }
		)
	)
	local card = FeelCard.parse(pr.body)
	if card == nil or #card.items == 0 then
		say(`#{n} has no feel card to play.`)
		return
	end
	if run("git", { "status", "--porcelain", "--untracked-files=no" }) ~= "" then
		say("This checkout has uncommitted changes. Commit or stash them, then play again.")
		return
	end
	local home = string.gsub(run("git", { "branch", "--show-current" }), "%s+$", "")
	say(
		`Switching to #{n}'s branch ({pr.headRefName}). If you stop with Ctrl+C, go back with: git checkout {home}`
	)
	run("gh", { "pr", "checkout", tostring(n) })

	-- Our own `rojo serve`, unless one already serves.
	local rojo = nil
	if not serving() then
		local started, child = pcall(process.create, "rojo", { "serve" })
		if started then
			rojo = child
		end
		for _ = 1, 20 do
			if serving() then
				break
			end
			task.wait(0.25)
		end
	end
	if not serving() then
		say("Rojo is not serving; start `rojo serve` in another terminal.")
	end

	local ok, err = pcall(function()
		say("")
		say(bold(`#{n} {pr.title}`))
		for _, line in card.setup do
			say(line)
		end
		local needs_person = false
		for _, item in card.items do
			needs_person = needs_person or FeelCard.command(item) == nil
		end
		if
			needs_person
			and answer("Connect Rojo in Studio, set things up as above, then press Enter")
				== nil
		then
			return
		end
		local t: FeelCard.Playtest = {
			pr = n,
			commit = pr.headRefOid,
			date = DateTime.now():formatLocalTime("%Y-%m-%d"),
			played = {},
			unplayed = {},
			fun = "",
		}
		for _, item in card.items do
			local p = if #t.unplayed == 0 then ask(item, #card.items) else nil
			if p then
				table.insert(t.played, p)
			else
				table.insert(t.unplayed, item.n)
			end
		end
		t.fun = answer("Fun 1-5, and why (Enter to leave out)") or ""
		local comment = FeelCard.comment(t)
		fs.writeDir("out/playtest")
		local file = `out/playtest/pr-{n}-{DateTime.now():formatLocalTime("%Y%m%d-%H%M%S")}.md`
		fs.writeFile(file, comment)
		say("")
		say(comment)
		say(`Saved to {file}.`)
		local verdict = FeelCard.verdict(t)
		if dry then
			say("A dry run: nothing posted.")
		elseif verdict then
			local reply = answer(`Post this on #{n} and label it {verdict}? Y/n`)
			if reply ~= nil and (reply == "" or string.lower(reply) == "y") then
				post(t, verdict, file)
				say(`Posted on #{n}.`)
			end
		end
	end)
	if rojo then
		rojo:kill()
	end
	run("git", { "checkout", home })
	say(`Back on {home}.`)
	if not ok then
		say(`Stopped: {err}`)
	end
end

local args = process.args
if args[1] == "--list" then
	local prs = queue()
	for _, pr in prs do
		say(describe(pr, prs))
	end
	if #prs == 0 then
		say("Nothing waiting.")
	end
elseif args[1] and tonumber(args[1]) then
	walk(tonumber(args[1]) :: number, args[2] == "--dry")
elseif args[1] == nil then
	while true do
		local prs = queue()
		if #prs == 0 then
			say("Nothing waiting.")
			break
		end
		local names = {}
		for _, pr in prs do
			table.insert(names, describe(pr, prs))
		end
		table.insert(names, "Done for today")
		local pick = choose("Which pull request?", names)
		if pick == nil or pick > #prs then
			break
		end
		walk(prs[pick].number, false)
	end
else
	say("Usage: lune run tools/play [<pull request> | --list]")
	process.exit(1)
end
