--!strict
-- Runs *_test.luau under tests/, with optional tier and filter flags:
--   lune run tests/run                 -- all tests (default)
--   lune run tests/run --fast          -- unit, client and tool tests (< 1 s)
--   lune run tests/run --tier=scenario -- scenario tests without the soak
--   lune run tests/run --tier=soak     -- soak regression tests only
--   lune run tests/run --only=tag_test -- matching test files only
--   lune run tests/run --jobs=4        -- on four processes at once
--   lune run tests/run --shard=2/4     -- every fourth case of each file
local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")

-- With --jobs, a scenario file is cut into this many shards, so one long
-- file does not hold up the rest.
local SCENARIO_SHARDS = 4

local tier = "all"
local only: string? = nil
local jobs = 1
local shard, shards = 1, 1

for _, arg in process.args do
	if arg == "--fast" then
		tier = "fast"
	elseif arg == "--scenario" then
		tier = "scenario"
	elseif arg == "--soak" then
		tier = "soak"
	elseif string.sub(arg, 1, 7) == "--tier=" then
		tier = string.sub(arg, 8)
	elseif string.sub(arg, 1, 7) == "--only=" then
		only = string.sub(arg, 8)
	elseif string.sub(arg, 1, 7) == "--jobs=" then
		jobs = assert(tonumber(string.sub(arg, 8)), "--jobs wants a number")
	elseif string.sub(arg, 1, 8) == "--shard=" then
		local i, n = string.match(arg, "=(%d+)/(%d+)$")
		shard = assert(tonumber(i), "--shard wants i/n")
		shards = assert(tonumber(n), "--shard wants i/n")
	end
end

local function in_tier(path: string): boolean
	local is_soak = string.find(path, "soak_test.luau", 1, true) ~= nil
	local is_scenario = string.sub(path, 1, 15) == "tests/scenario/"
	if tier == "all" then
		return true
	elseif tier == "fast" then
		return not is_scenario
	elseif tier == "scenario" then
		return is_scenario and not is_soak
	elseif tier == "soak" then
		return is_soak
	end
	error(`unknown test tier: {tier}`)
end

local files: { string } = {}

local function walk(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path)
		elseif string.sub(name, -10) == "_test.luau" then
			if in_tier(path) and (only == nil or string.find(path, only, 1, true) ~= nil) then
				table.insert(files, path)
			end
		end
	end
end

walk("tests")
table.sort(files)

local failed = 0
local t0 = os.clock()

local function summary()
	print(
		string.format(
			"\n%d file(s), %d failed in %.2f s (tier: %s)",
			#files,
			failed,
			os.clock() - t0,
			tier
		)
	)
	process.exit(if failed > 0 then 1 else 0)
end

-- Each file or shard in a process of its own, jobs at a time, long ones
-- (the scenarios) first.
local function run_parallel()
	local units: { { path: string, args: { string } } } = {}
	for _, path in files do
		local n = if string.sub(path, 1, 15) == "tests/scenario/" then SCENARIO_SHARDS else 1
		for i = 1, n do
			local at = if n > 1 then 1 else #units + 1
			table.insert(units, at, {
				path = path,
				args = { "run", "tests/run", `--only={path}`, `--shard={i}/{n}` },
			})
		end
	end
	local passed, next_unit, working = 0, 1, jobs
	for _ = 1, jobs do
		task.spawn(function()
			while next_unit <= #units do
				local unit = units[next_unit]
				next_unit += 1
				local out = process.exec("lune", unit.args)
				local bad = tonumber(string.match(out.stdout, "(%d+) failed in"))
				passed += tonumber(string.match(out.stdout, "(%d+) passed")) or 0
				if bad == nil then
					bad = 1
					print(`{unit.path}\n  FAIL  the process died\n{out.stdout}{out.stderr}`)
				elseif bad > 0 then
					print(out.stdout)
				end
				failed += bad :: number
			end
			working -= 1
		end)
	end
	while working > 0 do
		task.wait(0.05)
	end
	print(`{passed} passed, {failed} failed on {jobs} processes`)
end

if jobs > 1 then
	run_parallel()
	summary()
end

for _, path in files do
	print(path)
	-- Requires resolve relative to this file, so strip the "tests/".
	-- A file that fails to load (a syntax error, a bad require) is a failure,
	-- not a silent skip.
	local ok, T = pcall(require :: any, "./" .. string.sub(path, 7, -6))
	if ok and type(T) == "table" and type(T.run) == "function" then
		failed += T.run(shard, shards)
	else
		print(`  FAIL  could not load {path}: {T}`)
		failed += 1
	end
end
summary()
