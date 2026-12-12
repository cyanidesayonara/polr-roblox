--!strict
-- Every WaitForChild in the client and server scripts names something that
-- is sure to arrive: an instance Rojo builds from this repo, or a child the
-- engine always gives a player. Waiting on anything else can hang Play for
-- good, as waiting on the default PlayerModule did in the plaça's first
-- Studio run (no character, no PlayerModule).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local T = require("../lib/t")

-- Children the engine adds to every Player.
local ENGINE = { PlayerScripts = true, PlayerGui = true, Backpack = true }

-- The names Rojo gives instances under a synced folder: files by their stem
-- (without .client or .server) and folders by name.
local function synced(dir: string, into: { [string]: boolean })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			into[name] = true
			synced(path, into)
		else
			local stem = string.match(name, "^(.-)%.server%.luau$")
				or string.match(name, "^(.-)%.client%.luau$")
				or string.match(name, "^(.-)%.luau$")
			if stem then
				into[stem] = true
			end
		end
	end
end

local function project_names(node: any, into: { [string]: boolean })
	for key, child in node do
		if string.sub(key, 1, 1) ~= "$" and type(child) == "table" then
			into[key] = true
			if child["$path"] then
				synced(child["$path"], into)
			end
			project_names(child, into)
		end
	end
end

local function sources(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			sources(path, out)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(out, path)
		end
	end
end

T.test("client and server scripts wait only for what is sure to arrive", function()
	local known: { [string]: boolean } = {}
	project_names(serde.decode("json", fs.readFile("default.project.json")).tree, known)
	for k in ENGINE do
		known[k] = true
	end
	local bad = {}
	local files = {}
	sources("src/client", files)
	sources("src/server", files)
	for _, path in files do
		for name in string.gmatch(fs.readFile(path), 'WaitForChild%(%s*"([^"]+)"') do
			if not known[name] then
				table.insert(bad, `{path} waits for {name}`)
			end
		end
	end
	T.ok(#bad == 0, table.concat(bad, "; "))
end)

return T
