--!strict
-- Plays every golden moment in tests/goldens/ and every replay regression
-- case in tests/replays/ against today's sim, and checks that a shifted pin
-- or broken expectation is caught.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Golden = require("../lib/golden")
local T = require("../lib/t")

local function json_files(dir: string): { string }
	if not fs.isDir(dir) then
		return {}
	end
	local out = {}
	for _, name in fs.readDir(dir) do
		if string.sub(name, -5) == ".json" then
			table.insert(out, `{dir}/{name}`)
		end
	end
	table.sort(out)
	return out
end

T.test("every golden moment holds its expectations and pin", function()
	local files = json_files("tests/goldens")
	T.ok(#files >= 3, `at least 3 goldens ({#files})`)
	for _, path in files do
		local doc = serde.decode("json", fs.readFile(path)) :: Golden.CaseDoc
		T.ok(doc.pin ~= nil, `{doc.name} has a pin`)
		local problems = Golden.verify(doc)
		T.eq(table.concat(problems, "\n"), "", doc.name)
	end
end)

T.test("every replay case holds soak invariants and expectations", function()
	local files = json_files("tests/replays")
	T.ok(#files >= 1, `at least 1 replay case ({#files})`)
	for _, path in files do
		local doc = serde.decode("json", fs.readFile(path)) :: Golden.CaseDoc
		T.eq(doc.pin, nil, `{doc.name} is a replay case, not a pinned golden`)
		local problems = Golden.verify(doc)
		T.eq(table.concat(problems, "\n"), "", doc.name)
	end
end)

T.test("goldens catch a moved pin and a broken expectation", function()
	local files = json_files("tests/goldens")
	local doc = serde.decode("json", fs.readFile(files[1])) :: Golden.CaseDoc
	-- Shift the final hash.
	local pin = doc.pin :: Golden.Pin
	pin.hashes[tostring(pin.ticks)] = "00000000"
	local problems = Golden.verify(doc)
	T.ok(#problems >= 1, "shifted hash caught")
	T.ok(string.find(problems[1], "state hash moved", 1, true) ~= nil, "reports state hash moved")

	-- Plant an impossible expectation.
	doc.pin = nil
	doc.expect = { "whirls >= 99" }
	problems = Golden.verify(doc)
	T.ok(#problems == 1, "broken expectation caught")
end)

return T
