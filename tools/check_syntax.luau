--!strict
-- Compiles every Luau file Lune cannot run (src/client, src/server), so a
-- syntax error fails CI rather than Studio. Run from the repo root:
--   lune run tools/check_syntax
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local bad = 0

local function walk(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path)
		elseif string.sub(name, -5) == ".luau" then
			local ok, err = pcall(luau.compile, fs.readFile(path))
			if not ok then
				bad += 1
				print(`FAIL {path}\n     {err}`)
			end
		end
	end
end

for _, dir in { "src/client", "src/server" } do
	walk(dir)
end
print(if bad == 0 then "every client and server script compiles" else `{bad} failed`)
process.exit(if bad > 0 then 1 else 0)
