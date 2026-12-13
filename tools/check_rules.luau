--!strict
-- Runs every static rule check from AGENTS.md (BACKLOG item 13):
--   lune run tools/check_rules           -- all checks
--   lune run tools/check_rules no_emoji  -- one check by name
local fs = require("@lune/fs")
local process = require("@lune/process")

local Rules = require("./lib/rules")

local ROOTS = { "src", "tests", "tools", "docs", ".github" }
local EXTRA = { "AGENTS.md", "default.project.json", "rokit.toml" }
local SUFFIXES: { [string]: boolean } = {
	[".luau"] = true,
	[".md"] = true,
	[".json"] = true,
	[".toml"] = true,
	[".yml"] = true,
}

local function wanted(name: string): boolean
	for suf in SUFFIXES do
		if string.sub(name, -#suf) == suf then
			return true
		end
	end
	return false
end

local files: Rules.Files = {}

local function walk(dir: string)
	if not fs.isDir(dir) then
		return
	end
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path)
		elseif wanted(name) then
			files[path] = fs.readFile(path)
		end
	end
end

for _, dir in ROOTS do
	walk(dir)
end
for _, path in EXTRA do
	if fs.isFile(path) then
		files[path] = fs.readFile(path)
	end
end

local only = process.args[1]
local problems = Rules.run(files, only)
if #problems > 0 then
	for _, p in problems do
		print(p)
	end
	process.exit(1)
end
print(`rules clean ({if only then only else "all"})`)
