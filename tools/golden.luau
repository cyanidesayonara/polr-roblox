--!strict
-- Manages golden moments under tests/goldens/ (BACKLOG item 13):
--   lune run tools/golden                             -- list goldens
--   lune run tools/golden check                       -- verify every golden
--   lune run tools/golden bless <name|--all> --reason "..."
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Golden = require("../tests/lib/golden")

local DIR = "tests/goldens"

local function list_files(): { string }
	if not fs.isDir(DIR) then
		return {}
	end
	local out = {}
	for _, name in fs.readDir(DIR) do
		if string.sub(name, -5) == ".json" then
			table.insert(out, name)
		end
	end
	table.sort(out)
	return out
end

local function load_doc(name: string): (Golden.CaseDoc, string)
	local path = `{DIR}/{name}`
	if string.sub(path, -5) ~= ".json" then
		path ..= ".json"
	end
	local doc = serde.decode("json", fs.readFile(path)) :: Golden.CaseDoc
	return doc, path
end

local cmd = process.args[1] or "list"

if cmd == "list" then
	for _, file in list_files() do
		local doc = load_doc(file)
		local n = if doc.blessings then #doc.blessings else 0
		print(`{doc.name}: {doc.moment} ({n} blessing(s))`)
	end
	process.exit(0)
elseif cmd == "check" then
	local failed = 0
	for _, file in list_files() do
		local doc = load_doc(file)
		local problems = Golden.verify(doc)
		if #problems > 0 then
			failed += 1
			for _, p in problems do
				print(`FAIL  {p}`)
			end
		else
			print(`ok    {doc.name}`)
		end
	end
	process.exit(if failed > 0 then 1 else 0)
elseif cmd == "bless" then
	local target = process.args[2]
	local reason: string? = nil
	for i = 3, #process.args do
		local a = process.args[i]
		if a == "--reason" then
			reason = process.args[i + 1]
		elseif string.sub(a, 1, 9) == "--reason=" then
			reason = string.sub(a, 10)
		end
	end
	if not target or not reason or #reason == 0 then
		print('usage: lune run tools/golden bless <name|--all> --reason "..."')
		process.exit(1)
	end
	local targets = if target == "--all" then list_files() else { target }
	for _, name in targets do
		local doc, path = load_doc(name)
		-- Refuse to bless if expectations themselves fail.
		local got, breaches = Golden.measure(doc)
		if #breaches > 0 then
			print(`FAIL  {doc.name}: soak breach: {breaches[1]}`)
			process.exit(1)
		end
		for _, expr in doc.expect do
			local err = Golden.check_expect(expr, got.summaries)
			if err then
				print(`FAIL  {doc.name}: {err}`)
				process.exit(1)
			end
		end
		doc.pin = got
		local blessings = doc.blessings or {}
		table.insert(blessings, {
			reason = reason :: string,
			final = got.hashes[tostring(got.ticks)],
		})
		doc.blessings = blessings
		fs.writeFile(path, serde.encode("json", doc, true) .. "\n")
		print(`blessed {doc.name} (final {got.hashes[tostring(got.ticks)]})`)
	end
	process.exit(0)
else
	print("usage: lune run tools/golden [list|check|bless]")
	process.exit(1)
end
