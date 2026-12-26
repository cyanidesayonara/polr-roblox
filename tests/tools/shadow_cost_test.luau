--!strict
-- What tools/studio/shadow_cost.luau makes of its samples.
local Cost = require("../../tools/studio/shadow_cost")
local T = require("../lib/t")

local function samples(
	gpu: { [string]: number },
	calls: number,
	fps: number?,
	shadow_calls: number?
): { Cost.Sample }
	local out = {}
	for round = 1, Cost.ROUNDS do
		for _, look in Cost.LOOKS do
			table.insert(out, {
				look = look,
				fps = fps or 60,
				-- One bad moment does not carry the verdict.
				gpu_ms = gpu[look] + (if round == 2 then 30 else 0),
				cpu_ms = 2,
				draw_calls = calls,
				shadow_calls = shadow_calls or 20,
			})
		end
	end
	return out
end

T.test("each kind of shadow is told by what leaving it out saves", function()
	local gpu = { ["as built"] = 4.5, ["no sun shadows"] = 3.0, ["no ovals"] = 4.4 }
	local said = table.concat(Cost.judge(samples(gpu, 200)), "\n")
	T.ok(string.find(said, "sun shadows cost 1.50 ms", 1, true), said)
	T.ok(string.find(said, "the ovals cost too little to tell", 1, true), said)
	gpu["no ovals"] = 5.2 -- slower without them can only be noise
	said = table.concat(Cost.judge(samples(gpu, 200)), "\n")
	T.ok(string.find(said, "the ovals cost too little to tell", 1, true), said)
end)

T.test("a Studio in the background, or a run cut short, gives no verdict", function()
	local gpu = { ["as built"] = 4.5, ["no sun shadows"] = 3.0, ["no ovals"] = 4.4 }
	local said = table.concat(Cost.judge(samples(gpu, 10)), "\n")
	T.ok(string.find(said, "not measured", 1, true), said)
	T.ok(not string.find(said, "ms a frame", 1, true), said)
	said = table.concat(Cost.judge({ samples(gpu, 200)[1] }), "\n")
	T.ok(string.find(said, "not finished", 1, true), said)
end)

T.test("a Studio slowed down by a hot laptop gives no verdict", function()
	local gpu = { ["as built"] = 1.1, ["no sun shadows"] = 1.1, ["no ovals"] = 1.1 }
	local said = table.concat(Cost.judge(samples(gpu, 100, 5)), "\n")
	T.ok(string.find(said, "not measured: 5 frames a second", 1, true), said)
	T.ok(not string.find(said, "too little to tell", 1, true), said)
end)

T.test("a graphics quality still climbing gives no verdict", function()
	local gpu = { ["as built"] = 4.5, ["no sun shadows"] = 3.0, ["no ovals"] = 4.4 }
	local run = samples(gpu, 200, 60, 105)
	for i = 1, #Cost.LOOKS do
		run[i].shadow_calls = 0
	end
	local said = table.concat(Cost.judge(run), "\n")
	T.ok(string.find(said, "quality was still moving (0 to 105", 1, true), said)
	T.ok(not string.find(said, "ms a frame", 1, true), said)
end)

T.test("it says when no sun shadow was drawn to measure", function()
	local gpu = { ["as built"] = 4.5, ["no sun shadows"] = 4.5, ["no ovals"] = 4.4 }
	local said = table.concat(Cost.judge(samples(gpu, 200, 60, 0)), "\n")
	T.ok(string.find(said, "no shadow draw calls", 1, true), said)
	said = table.concat(Cost.judge(samples(gpu, 200)), "\n")
	T.ok(not string.find(said, "no shadow draw calls", 1, true), said)
end)

return T
