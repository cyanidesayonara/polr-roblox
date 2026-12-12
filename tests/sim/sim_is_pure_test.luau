--!strict
-- src/sim must run headless: no Roblox globals or services in it.
local fs = require("@lune/fs")
local T = require("../lib/t")

local BANNED = {
	"game",
	"workspace",
	"script",
	"Instance",
	"Vector3",
	"CFrame",
	"Enum",
	"task",
	"RaycastParams",
}

T.test("src/sim uses no Roblox globals", function()
	local hits = {}
	for _, name in fs.readDir("src/sim") do
		if string.sub(name, -5) == ".luau" then
			local source = fs.readFile(`src/sim/{name}`)
			-- Drop comments and strings so prose may name these words.
			source = string.gsub(source, "%-%-%[%[.-%]%]", "")
			source = string.gsub(source, "%-%-[^\n]*", "")
			source = string.gsub(source, '"[^"\n]*"', '""')
			source = string.gsub(source, "`[^`]*`", "``")
			for _, word in BANNED do
				-- A bare global: not a field (x.tick), a method (x:tick) or part of a name.
				local padded = " " .. source .. " "
				if string.find(padded, "[^%w_%.:]" .. word .. "[^%w_]") then
					table.insert(hits, `{name}: {word}`)
				end
			end
		end
	end
	T.ok(#hits == 0, `Roblox globals in src/sim: {table.concat(hits, ", ")}`)
end)

return T
