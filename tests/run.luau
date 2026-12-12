--!strict
-- Runs every *_test.luau under tests/. Run from the repo root:
--   lune run tests/run
local fs = require("@lune/fs")
local process = require("@lune/process")

local failed = 0

local function walk(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path)
		elseif string.sub(name, -10) == "_test.luau" then
			print(path)
			-- Requires resolve relative to this file, so strip the "tests/".
			local T = (require :: any)("./" .. string.sub(path, 7, -6))
			failed += T.run()
		end
	end
end

walk("tests")
process.exit(if failed > 0 then 1 else 0)
