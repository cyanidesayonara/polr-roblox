--!strict
-- Machine-checkable rules from AGENTS.md (BACKLOG item 13):
--   file_lines : every .luau file under src/, tests/ and tools/ is <= MAX_LINES
--   no_emoji   : no emoji characters in repo source or docs
--   layers     : src/sim/ requires only sibling "./..." modules; client and
--                server never require each other
--   sim_pure   : src/sim/ and src/client/city/ never use Roblox globals
--                outside comments/strings (both run headless under Lune)
--   no_lead    : player-facing strings in src/client/ say "leash", never "lead"
--
-- Each check is a pure function on a { [path]: content } map returning a list
-- of "path:line: message" problems, so tests can plant violations directly.
local Rules = {
	MAX_LINES = 800,
}

export type Files = { [string]: string }

local ROBLOX_GLOBALS: { [string]: boolean } = {
	game = true,
	workspace = true,
	Instance = true,
	Vector3 = true,
	CFrame = true,
	Color3 = true,
	UDim = true,
	UDim2 = true,
	Enum = true,
	task = true,
	wait = true,
	script = true,
}

local function sorted_paths(files: Files): { string }
	local out = {}
	for path in files do
		table.insert(out, path)
	end
	table.sort(out)
	return out
end

local function split_lines(text: string): { string }
	local lines = {}
	local start = 1
	while true do
		local nl = string.find(text, "\n", start, true)
		if nl then
			local line = string.sub(text, start, nl - 1)
			if string.sub(line, -1) == "\r" then
				line = string.sub(line, 1, -2)
			end
			table.insert(lines, line)
			start = nl + 1
		else
			local tail = string.sub(text, start)
			if #tail > 0 or #lines == 0 then
				table.insert(lines, tail)
			end
			break
		end
	end
	return lines
end

-- Blanks double-quoted strings, backtick strings and single-line comments so
-- code checks never trip on prose.
local function strip_prose(line: string): string
	local out = string.gsub(line, "%-%-.*$", "")
	out = string.gsub(out, '"[^"]*"', '""')
	out = string.gsub(out, "`[^`]*`", "``")
	return out
end

local function is_luau(path: string): boolean
	return string.sub(path, -5) == ".luau"
end

local function has_prefix(path: string, prefix: string): boolean
	return string.sub(path, 1, #prefix) == prefix
end

function Rules.file_lines(files: Files): { string }
	local problems = {}
	for _, path in sorted_paths(files) do
		if is_luau(path) then
			local n = #split_lines(files[path])
			if n > Rules.MAX_LINES then
				table.insert(
					problems,
					`{path}:{n}: {n} lines exceeds the {Rules.MAX_LINES}-line limit`
				)
			end
		end
	end
	return problems
end

function Rules.no_emoji(files: Files): { string }
	local problems = {}
	for _, path in sorted_paths(files) do
		for i, line in split_lines(files[path]) do
			for _, cp in utf8.codes(line) do
				if (cp >= 0x1F000 and cp <= 0x1FAFF) or (cp >= 0x2600 and cp <= 0x27BF) then
					table.insert(
						problems,
						`{path}:{i}: emoji character U+{string.format("%X", cp)}`
					)
					break
				end
			end
		end
	end
	return problems
end

function Rules.layers(files: Files): { string }
	local problems = {}
	for _, path in sorted_paths(files) do
		if not is_luau(path) then
			continue
		end
		local in_sim = has_prefix(path, "src/sim/")
		local in_client = has_prefix(path, "src/client/")
		local in_server = has_prefix(path, "src/server/")
		if not (in_sim or in_client or in_server) then
			continue
		end
		for i, line in split_lines(files[path]) do
			local code = string.gsub(line, "%-%-.*$", "")
			for target in string.gmatch(code, 'require%(%s*"([^"]+)"%s*%)') do
				if in_sim and not has_prefix(target, "./") then
					table.insert(
						problems,
						`{path}:{i}: src/sim may only require sibling "./" modules (got "{target}")`
					)
				elseif in_client and string.find(target, "server", 1, true) then
					table.insert(
						problems,
						`{path}:{i}: src/client may not require server module "{target}"`
					)
				elseif in_server and string.find(target, "client", 1, true) then
					table.insert(
						problems,
						`{path}:{i}: src/server may not require client module "{target}"`
					)
				end
			end
		end
	end
	return problems
end

function Rules.sim_pure(files: Files): { string }
	local problems = {}
	for _, path in sorted_paths(files) do
		local pure = has_prefix(path, "src/sim/") or has_prefix(path, "src/client/city/")
		if not (is_luau(path) and pure) then
			continue
		end
		local where = if has_prefix(path, "src/sim/") then "src/sim" else "src/client/city"
		for i, line in split_lines(files[path]) do
			local code = strip_prose(line)
			local pos = 1
			while true do
				local s, e, word = string.find(code, "([%a_][%w_]*)", pos)
				if not s or not e or not word then
					break
				end
				pos = e + 1
				if ROBLOX_GLOBALS[word] then
					local prev = if s > 1 then string.sub(code, s - 1, s - 1) else ""
					local is_key = string.match(string.sub(code, e + 1), "^%s*=") ~= nil
					-- Skip field accesses (a.game) and table keys (wait = 0).
					if prev ~= "." and prev ~= ":" and not is_key then
						table.insert(problems, `{path}:{i}: Roblox global "{word}" in {where}`)
					end
				end
			end
		end
	end
	return problems
end

function Rules.no_lead(files: Files): { string }
	local problems = {}
	for _, path in sorted_paths(files) do
		if not (is_luau(path) and has_prefix(path, "src/client/")) then
			continue
		end
		for i, line in split_lines(files[path]) do
			local code = string.gsub(line, "%-%-.*$", "")
			for lit in string.gmatch(code, '"([^"]*)"') do
				local low = string.lower(lit)
				if string.match(low, "%f[%a]lead%f[%A]") then
					table.insert(
						problems,
						`{path}:{i}: player-facing string says "lead"; use "leash"`
					)
				end
			end
		end
	end
	return problems
end

Rules.ALL = {
	{ name = "file_lines", fn = Rules.file_lines },
	{ name = "no_emoji", fn = Rules.no_emoji },
	{ name = "layers", fn = Rules.layers },
	{ name = "sim_pure", fn = Rules.sim_pure },
	{ name = "no_lead", fn = Rules.no_lead },
}

function Rules.run(files: Files, only: string?): { string }
	local problems = {}
	local matched = false
	for _, check in Rules.ALL do
		if only == nil or check.name == only then
			matched = true
			for _, p in check.fn(files) do
				table.insert(problems, `[{check.name}] {p}`)
			end
		end
	end
	if only ~= nil and not matched then
		error(`unknown rule check: {only}`)
	end
	return problems
end

return Rules
