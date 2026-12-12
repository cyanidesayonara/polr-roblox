--!strict
-- The leash's promises, held across every scripted scenario in
-- LeashScenario: the leash never ties up the human holding it, never drags
-- the dog back except in a yank, never coils round someone else, and the
-- whirl stays a move the dog makes, not one made to her. Ported from PoLR 2
-- tests/scenario/test_leash_matrix.gd.
local Layout = require("../../src/sim/layout")
local LeashProbe = require("../lib/leash_probe")
local LeashScenario = require("../lib/leash_scenario")
local RopeLift = require("../../src/sim/rope_lift")
local T = require("../lib/t")

-- Each scenario runs once; its pairs' probes by label, the first pair under
-- the scenario's name and the rest as name/i.
local runs: { [string]: LeashProbe.Probe } = {}
local labels: { string } = {}
local scenarios: { [string]: LeashScenario.Scenario } = {}

local function run(name: string): LeashProbe.Probe
	if runs[name] == nil then
		local s = LeashScenario.new(name)
		LeashScenario.run(s)
		scenarios[name] = s
		for i, p in s.probes do
			local label = if i == 1 then name else `{name}/{i}`
			runs[label] = p
			table.insert(labels, label)
		end
	end
	return runs[name]
end

local function all(): { string }
	for _, name in LeashScenario.ALL do
		run(name)
	end
	return labels
end

T.test("the leash keeps its promises in every scenario", function()
	local broken = {}
	for _, label in all() do
		for _, line in LeashProbe.broken(runs[label], label) do
			table.insert(broken, line)
		end
	end
	T.ok(#broken == 0, table.concat(broken, "; "))
end)

T.test("a dog at heel costs nothing", function()
	local r = run("heel")
	T.ok(r.dog_held < 0.05, `heel: dog held back {r.dog_held} m`)
	T.ok(r.reach_lost_max <= 0, `heel: {r.reach_lost_max} m of leash lost to wraps`)
end)

T.test("whirls happen when asked and only then", function()
	local want = {
		lamp_pass = 0,
		snub_lamp = 0,
		bollard_weave = 0,
		circle_human = 0,
		whirl_ccw = 1,
		whirl_cw = 1,
		whirl_then_play = 1,
		whirl_twice = 2,
	}
	for name, n in want do
		T.eq(run(name).whirls, n, `{name}: whirls`)
	end
end)

T.test("a snub round a post holds the human without moving the dog", function()
	local r = run("snub_lamp")
	T.ok(r.dog_dragged < 0.1, `snub: planted dog moved {r.dog_dragged} m`)
end)

-- PoLR 2's PR 24 playtest trap: the leash down the gap between a chair and
-- its table, pulled round the chair from both ends.
T.test("a leash a chair holds lets go to a determined pull", function()
	run("terrace_snag")
	local s = scenarios.terrace_snag
	local due = RopeLift.HEAVE_TIME + 0.7
	T.ok(s.lifted_at > 0, "the leash rode over the chair")
	T.ok(s.lifted_at <= due, `within {due} s of straining ({s.lifted_at} s)`)
	local chair = Layout.solid(s.layout, "chair_1b") :: any
	local walked = s.world.humans[1].position.x - chair.center.x
	T.ok(walked >= 6, `the human walked on east, not back to the chair ({walked} m)`)
end)

return T
