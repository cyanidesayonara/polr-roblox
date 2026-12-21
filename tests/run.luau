--!strict
-- Runs *_test.luau under tests/, with optional tier and filter flags:
--   lune run tests/run                 -- all tests (default)
--   lune run tests/run --fast          -- unit, client and tool tests (< 1 s)
--   lune run tests/run --tier=scenario -- scenario tests without the soak
--   lune run tests/run --tier=soak     -- soak regression tests only
--   lune run tests/run --only=tag_test -- matching test files only
local fs = require("@lune/fs")
local process = require("@lune/process")

local tier = "all"
local only: string? = nil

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
for _, path in files do
	print(path)
	-- Requires resolve relative to this file, so strip the "tests/".
	-- A file that fails to load (a syntax error, a bad require) is a failure,
	-- not a silent skip.
	local ok, T = pcall(require :: any, "./" .. string.sub(path, 7, -6))
	if ok and type(T) == "table" and type(T.run) == "function" then
		failed += T.run()
	else
		print(`  FAIL  could not load {path}: {T}`)
		failed += 1
	end
end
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
