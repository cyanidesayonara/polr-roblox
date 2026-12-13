--!strict
-- Golden moments and replay regression cases (BACKLOG item 13, after PoLR 2's
-- tests/lib/golden.gd and tests/lib/replay_case.gd).
--
-- A golden pins state hashes every CHECKPOINT ticks and at the final tick,
-- plus each pair's LeashProbe summary, so tuning or refactors cannot quietly
-- drift a great moment. A replay case holds expectations and soak invariants
-- without pinning hashes, so a bug fix can change the sim while keeping the
-- regression fixed.
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local LeashProbe = require("./leash_probe")
local LeashScenario = require("./leash_scenario")
local SimWorld = require("../../src/sim/sim_world")
local Soak = require("./soak")
local Street = require("./street")

local Golden = {
	CHECKPOINT = 600, -- ticks (5 s at 120 Hz)
	NUM_TOL = 1e-4, -- tolerance for comparing rounded JSON summary numbers
}

export type Pin = {
	ticks: number,
	hashes: { [string]: string }, -- tostring(tick) -> 8-hex FNV-1a digest
	summaries: { { [string]: number } },
}

export type Blessing = {
	reason: string,
	final: string,
}

export type CaseDoc = {
	name: string,
	moment: string,
	scenario: string?, -- LeashScenario name, OR:
	layout: string?, -- "street" | "plaza" | "placa"
	players: number?,
	frames_hex: string?, -- hex-encoded InputFrame bytes (3 bytes * players * ticks)
	expect: { string },
	pin: Pin?, -- present on goldens, nil on replay cases
	blessings: { Blessing }?,
}

-- Deterministic 32-bit FNV-1a digest as 8 lowercase hex characters.
function Golden.hash(bytes: string): string
	local h = 2166136261
	for i = 1, #bytes do
		h = bit32.bxor(h, string.byte(bytes, i))
		-- Multiply by 16777619 modulo 2^32 using 16-bit halves so double
		-- precision never loses low bits.
		local lo = bit32.band(h, 0xFFFF)
		local hi = bit32.rshift(h, 16)
		local p_lo = lo * 16777619
		local p_hi = hi * 16777619 + bit32.rshift(p_lo, 16)
		h = bit32.bor(bit32.band(p_lo, 0xFFFF), bit32.lshift(bit32.band(p_hi, 0xFFFF), 16))
	end
	return string.format("%08x", h)
end

local function from_hex(hex: string): string
	local out = table.create(math.floor(#hex / 2))
	for i = 1, #hex - 1, 2 do
		local b = tonumber(string.sub(hex, i, i + 1), 16) or 0
		table.insert(out, string.char(b))
	end
	return table.concat(out)
end

function Golden.to_hex(bytes: string): string
	local out = table.create(#bytes)
	for i = 1, #bytes do
		table.insert(out, string.format("%02x", string.byte(bytes, i)))
	end
	return table.concat(out)
end

-- Checks one expectation ("metric op number" or "metric/pair op number")
-- against pair summaries; returns a problem string or nil.
function Golden.check_expect(expr: string, summaries: { { [string]: number } }): string?
	local lhs, op, rhs_s = string.match(expr, "^%s*([%w_/]+)%s*([<>=!]+)%s*([%-%.%d]+)%s*$")
	local rhs = if rhs_s then tonumber(rhs_s) else nil
	if
		not lhs
		or not rhs
		or (op ~= "<=" and op ~= "<" and op ~= ">=" and op ~= ">" and op ~= "==")
	then
		return `bad expectation syntax: "{expr}"`
	end
	local metric, pair_s = string.match(lhs, "^([%w_]+)/(%d+)$")
	local pairs_to_check = {}
	if metric and pair_s then
		local idx = tonumber(pair_s) :: number
		if idx < 1 or idx > #summaries then
			return `expectation "{expr}" names pair {idx}, run has {#summaries}`
		end
		table.insert(pairs_to_check, idx)
	else
		metric = lhs
		for i = 1, #summaries do
			table.insert(pairs_to_check, i)
		end
	end
	for _, i in pairs_to_check do
		local val = summaries[i][metric :: string]
		if val == nil then
			return `unknown metric "{metric}" in "{expr}"`
		end
		local ok = if op == "<="
			then val <= rhs
			elseif op == "<" then val < rhs
			elseif op == ">=" then val >= rhs
			elseif op == ">" then val > rhs
			elseif op == "==" then math.abs(val - rhs) <= Golden.NUM_TOL
			else false
		if not ok then
			return `pair {i}: {expr} failed (got {string.format("%.4f", val)})`
		end
	end
	return nil
end

local function layout_by_name(name: string): (Layout.Layout, SimWorld.Options?)
	if name == "street" then
		return Street.layout(Street.STREET), nil
	elseif name == "plaza" then
		return Street.layout(Street.PLAZA), nil
	elseif name == "placa" then
		return Layout.from_doc(require("../../src/sim/layouts/grey_placa")), { loop_route = true }
	end
	error(`unknown layout: {name}`)
end

-- Runs a CaseDoc (either a named LeashScenario or a recorded frame stream)
-- and returns its measured Pin plus any soak breaches (for recorded runs).
function Golden.measure(doc: CaseDoc): (Pin, { string })
	local hashes: { [string]: string } = {}
	local summaries: { { [string]: number } } = {}
	local breaches: { string } = {}
	local total_ticks = 0

	if doc.scenario then
		local s = LeashScenario.new(doc.scenario)
		LeashScenario.run(s, function(w)
			total_ticks = w.tick
			if w.tick % Golden.CHECKPOINT == 0 then
				hashes[tostring(w.tick)] = Golden.hash(SimWorld.state(w))
			end
		end)
		hashes[tostring(total_ticks)] = Golden.hash(SimWorld.state(s.world))
		for _, p in s.probes do
			table.insert(summaries, LeashProbe.summary(p))
		end
	else
		local lay_name = doc.layout or error(`case {doc.name} needs scenario or layout`)
		local players = doc.players or 1
		local raw = from_hex(doc.frames_hex or "")
		local stride = players * InputFrame.BYTES
		if stride <= 0 or #raw == 0 or #raw % stride ~= 0 then
			error(`case {doc.name} has malformed frames_hex`)
		end
		local lay, opts = layout_by_name(lay_name)
		local w = SimWorld.new(players, lay, opts)
		local probes: { LeashProbe.Probe } = {}
		for i = 1, players do
			local p = LeashProbe.new(i)
			LeashProbe.start(p, w)
			table.insert(probes, p)
		end
		-- Use Soak's invariant checker directly on the world.
		local soak_run = Soak.new(lay_name, players, 1, 1)
		soak_run.world = w
		local ticks = math.floor(#raw / stride)
		for t = 1, ticks do
			local base = (t - 1) * stride
			local frames = table.create(players)
			for i = 1, players do
				frames[i] = InputFrame.from_bytes(raw, base + (i - 1) * InputFrame.BYTES + 1)
			end
			SimWorld.step(w, frames)
			Soak.check(soak_run)
			for i, p in probes do
				LeashProbe.sample(p, w, frames[i])
			end
			total_ticks = w.tick
			if w.tick % Golden.CHECKPOINT == 0 then
				hashes[tostring(w.tick)] = Golden.hash(SimWorld.state(w))
			end
		end
		hashes[tostring(total_ticks)] = Golden.hash(SimWorld.state(w))
		for _, p in probes do
			table.insert(summaries, LeashProbe.summary(p))
		end
		breaches = Soak.describe(soak_run)
	end

	return { ticks = total_ticks, hashes = hashes, summaries = summaries }, breaches
end

-- Verifies a golden or replay case against today's sim. Returns problem lines.
function Golden.verify(doc: CaseDoc): ({ string }, Pin)
	local problems: { string } = {}
	if #doc.expect == 0 then
		table.insert(problems, `{doc.name}: case has no expectations`)
	end
	local got, breaches = Golden.measure(doc)
	for _, b in breaches do
		table.insert(problems, `{doc.name}: soak breach: {b}`)
	end
	for _, expr in doc.expect do
		local err = Golden.check_expect(expr, got.summaries)
		if err then
			table.insert(problems, `{doc.name}: {err}`)
		end
	end
	local pin = doc.pin
	if pin then
		if pin.ticks ~= got.ticks then
			table.insert(problems, `{doc.name}: ticks moved ({got.ticks}, pinned {pin.ticks})`)
		end
		local keys = {}
		for k in pin.hashes do
			table.insert(keys, tonumber(k) or 0)
		end
		table.sort(keys)
		for _, t in keys do
			local k = tostring(t)
			if got.hashes[k] ~= pin.hashes[k] then
				table.insert(
					problems,
					`{doc.name}: state hash moved at tick {k} (got {got.hashes[k]}, pinned {pin.hashes[k]})`
				)
				break
			end
		end
		for i, pinned_s in pin.summaries do
			local cur_s = got.summaries[i]
			if cur_s == nil then
				table.insert(problems, `{doc.name}: missing pair {i}`)
				continue
			end
			for metric, want in pinned_s do
				local cur = cur_s[metric]
				if cur == nil or math.abs(cur - want) > Golden.NUM_TOL then
					table.insert(
						problems,
						`{doc.name}: pair {i} {metric} moved ({cur}, pinned {want})`
					)
				end
			end
		end
	end
	return problems, got
end

return Golden
