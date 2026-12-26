--!strict
-- The performance soak's budget (BACKLOG item 26): it passes a steady
-- soak and names each budget a soak breaks.
local Perf = require("../../tools/studio/perf_soak")
local T = require("../lib/t")

local function soak(minutes: number, f: ((t: number) -> { [string]: number })?): { Perf.Sample }
	local samples = {}
	local t = 0
	while t < minutes * 60 do
		t += Perf.SAMPLE_EVERY
		local s: Perf.Sample = {
			t = t,
			draw_calls = 400,
			triangles = 200000,
			frame_ms = 9,
			fps = 60,
			memory_mb = 900,
			lua_mb = 40,
			pairs = 4,
			parts = 4 * 20,
			links = 4 * 66,
			emitters = 4 * 3,
			scene_parts = 120,
		}
		if f then
			for k, v in f(t) do
				(s :: any)[k] = v
			end
		end
		table.insert(samples, s)
	end
	return samples
end

local function issues(samples: { Perf.Sample }): string
	local _, found = Perf.judge(samples)
	return table.concat(found, "\n")
end

T.test("a steady soak is within budget", function()
	local summary, found = Perf.judge(soak(15))
	T.eq(table.concat(found, "\n"), "", "no issues")
	T.ok(string.find(summary[1], "15.0 min", 1, true) ~= nil, summary[1])
end)

T.test("each broken budget is named", function()
	T.ok(string.find(
		issues(soak(15, function()
			return { draw_calls = 1200 }
		end)),
		"draw calls reached 1200",
		1,
		true
	) ~= nil, "draw calls")
	T.ok(string.find(
		issues(soak(15, function()
			return { triangles = 1500000 }
		end)),
		"triangles reached",
		1,
		true
	) ~= nil, "triangles")
	T.ok(string.find(
		issues(soak(15, function(t)
			return { memory_mb = 900 + t / 10 }
		end)),
		"memory grew",
		1,
		true
	) ~= nil, "a leak: 6 MB a minute")
	T.ok(string.find(
		issues(soak(15, function()
			return { links = 4 * 80 }
		end)),
		"links a pair",
		1,
		true
	) ~= nil, "too many links a pair")
	T.ok(string.find(
		issues(soak(15, function()
			return { draw_calls = 600 }
		end)),
		"8 pairs would make about 1200 draw calls",
		1,
		true
	) ~= nil, "eight pairs over budget")
end)

T.test("memory that settles is not a leak, and frame time is only reported", function()
	local found = issues(soak(15, function(t)
		return {
			frame_ms = if t == 300 then 80 else 67,
			memory_mb = if t < 60 then 850 + t else 910,
		}
	end))
	T.eq(found, "", "within budget")
end)

T.test("a soak in the background judges memory and counts, not draw calls", function()
	local summary, found = Perf.judge(soak(15, function(t)
		return {
			fps = 15,
			frame_ms = 67,
			draw_calls = 5,
			memory_mb = 900 + t / 10,
		}
	end))
	T.ok(string.find(summary[3], "draw calls not measured", 1, true) ~= nil, summary[3])
	T.eq(table.concat(found, "\n"), "memory grew 84 MB, over 50: a leak?", "only the leak")
end)

T.test("an empty soak says so", function()
	T.eq(issues({}), "the soak took no samples", "no samples")
end)

return T
