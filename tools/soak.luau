--!strict
-- The long soak (docs/TOOLING.md, The soak): seeded random play on every
-- layout with the sim's promises checked every tick, many seeds, long
-- runs. Prints each breach with the command that plays its run again and
-- writes out/soak/report.md. Run from the repo root:
--   lune run tools/soak                    50 seeds, 120 s, every layout
--   lune run tools/soak --seeds=10 --seconds=60
--   lune run tools/soak --layout=placa --players=4 --seed=17 --seconds=120
-- A given --seed plays that one run (for a breach the soak printed).
-- Exits 1 when anything breached.
local fs = require("@lune/fs")
local process = require("@lune/process")

local Soak = require("../tests/lib/soak")

local seeds, seconds = 50, 120
local only_layout: string? = nil
local only_players: number? = nil
local one_seed: number? = nil
for _, arg in process.args do
	local k, v = string.match(arg, "^%-%-(%w+)=(.+)$")
	if k == "seeds" then
		seeds = tonumber(v) :: number
	elseif k == "seconds" then
		seconds = tonumber(v) :: number
	elseif k == "layout" then
		only_layout = v
	elseif k == "players" then
		only_players = tonumber(v)
	elseif k == "seed" then
		one_seed = tonumber(v)
	else
		print(`unknown argument {arg}`)
		process.exit(1)
	end
end

-- Pairs a layout is soaked with: the plaça is where full servers play.
local PLAYERS = { street = { 1, 2 }, plaza = { 1, 2 }, placa = { 1, 2, 4 } }

local lines = {}
local runs, breached = 0, 0
local coverage: { [string]: number } = {}
for _, k in Soak.COVERAGE do
	coverage[k] = 0
end
local started = os.clock()
for _, layout in Soak.LAYOUTS do
	if only_layout and layout ~= only_layout then
		continue
	end
	for _, players in PLAYERS[layout] do
		if only_players and players ~= only_players then
			continue
		end
		local first, last = 1, seeds
		if one_seed then
			first, last = one_seed, one_seed
		end
		for seed = first, last do
			local r = Soak.new(layout, players, seed, seconds)
			Soak.run(r)
			runs += 1
			for _, k in Soak.COVERAGE do
				coverage[k] += r.coverage[k]
			end
			if #r.breaches > 0 then
				breached += 1
				for _, l in Soak.describe(r) do
					print(l)
					table.insert(lines, `- {l}`)
				end
			end
		end
		print(`{layout}, {players} pair(s): done`)
	end
end
local cov = {}
for _, k in Soak.COVERAGE do
	table.insert(cov, `{k} {coverage[k]}`)
end
local summary = `{runs} runs of {seconds} s, {breached} with a breach, in {string.format(
	"%.0f",
	os.clock() - started
)} s.`
print(summary)
print(`Ticks with: {table.concat(cov, ", ")}.`)
fs.writeDir("out/soak")
fs.writeFile(
	"out/soak/report.md",
	table.concat({
		"# Soak",
		"",
		summary,
		"",
		`Ticks with: {table.concat(cov, ", ")}.`,
		"",
		if #lines > 0 then table.concat(lines, "\n") else "No breaches.",
		"",
	}, "\n")
)
process.exit(if breached > 0 then 1 else 0)
