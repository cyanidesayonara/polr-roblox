-- What the figures' shadows cost to draw (docs/TOOLING.md, Agent-run
-- Studio checks; BACKLOG item 71): the game as built, without the dogs' and
-- humans' own sun shadows, and without the ovals painted under them.
--
-- In Studio, during a playtest with the game view in front, an agent runs
-- this file through the MCP server's execute_luau with datamodel_type
-- "Client", first with `return Cost.start()` appended (about a minute, in
-- the background), then with `return Cost.report()`. Under Lune, `game` is
-- nil and requiring this file returns the rules for
-- tests/tools/shadow_cost_test.luau.
local Cost = {}

-- In turn, over and over, so a laptop that warms up or a round that gets
-- busy weighs on all three alike.
Cost.LOOKS = { "as built", "no sun shadows", "no ovals" }
Cost.ROUNDS = 4
Cost.SETTLE = 1 -- s after a change before it counts
Cost.MEASURE = 4 -- s
-- In the background Studio draws almost nothing (tools/studio/perf_soak.luau).
Cost.DRAWN_MIN = 60
-- Below this Studio is held back, by a hot laptop for one (2026-12-26: 5
-- frames a second with the graphics chip slowed down), and its times say
-- nothing of the shadows.
Cost.FPS_MIN = 30
-- Studio's automatic graphics quality climbs for half a minute or so after
-- Play (2026-12-26: from 0 to 105 shadow draw calls), and samples from both
-- sides of a step do not compare. This far apart, the run is not settled.
Cost.DRIFT = 1.5
-- Below this a difference in the graphics chip's time is noise.
Cost.GPU_NOISE_MS = 0.2

export type Sample = {
	look: string,
	fps: number,
	gpu_ms: number,
	cpu_ms: number,
	draw_calls: number, -- the scene's
	shadow_calls: number,
}

local function median(xs: { number }): number
	local s = table.clone(xs)
	table.sort(s)
	local mid = #s // 2
	return if #s % 2 == 1 then s[mid + 1] else (s[mid] + s[mid + 1]) / 2
end

-- One line for each look, the middle of its samples, then what each kind of
-- shadow costs.
function Cost.judge(samples: { Sample }): { string }
	local lines = {}
	local of: { [string]: any } = {}
	local most = 0
	for _, look in Cost.LOOKS do
		local mid = {}
		for _, key in { "fps", "gpu_ms", "cpu_ms", "draw_calls", "shadow_calls" } do
			local xs = {}
			for _, s in samples do
				if s.look == look then
					table.insert(xs, (s :: any)[key])
				end
			end
			if #xs == 0 then
				return { `no samples of "{look}": not finished` }
			end
			mid[key] = median(xs)
		end
		of[look] = mid
		most = math.max(most, mid.draw_calls + mid.shadow_calls)
		table.insert(
			lines,
			string.format(
				"%s: %.0f frames a second, graphics chip %.2f ms, render %.2f ms, %.0f scene and %.0f shadow draw calls",
				look,
				mid.fps,
				mid.gpu_ms,
				mid.cpu_ms,
				mid.draw_calls,
				mid.shadow_calls
			)
		)
	end
	if most < Cost.DRAWN_MIN then
		table.insert(lines, "not measured: Studio stayed in the background")
		return lines
	end
	local slow = math.huge
	for _, look in Cost.LOOKS do
		slow = math.min(slow, of[look].fps)
	end
	if slow < Cost.FPS_MIN then
		table.insert(
			lines,
			string.format("not measured: %.0f frames a second, is the laptop hot?", slow)
		)
		return lines
	end
	local least, highest = math.huge, 0
	for _, s in samples do
		if s.look == "as built" then
			least = math.min(least, s.shadow_calls)
			highest = math.max(highest, s.shadow_calls)
		end
	end
	if highest > math.max(least, 1) * Cost.DRIFT then
		table.insert(
			lines,
			string.format(
				"not measured: Studio's graphics quality was still moving (%.0f to %.0f shadow draw calls), run it again",
				least,
				highest
			)
		)
		return lines
	end
	if of["as built"].shadow_calls < 1 then
		table.insert(
			lines,
			"Studio counted no shadow draw calls: its graphics quality may leave sun shadows out"
		)
	end
	for _, pick in { { "no sun shadows", "the figures' sun shadows" }, { "no ovals", "the ovals" } } do
		local ms = of["as built"].gpu_ms - of[pick[1]].gpu_ms
		table.insert(
			lines,
			if ms < Cost.GPU_NOISE_MS -- quicker with it on is noise too
				then `{pick[2]} cost too little to tell`
				else string.format("%s cost %.2f ms a frame", pick[2], ms)
		)
	end
	return lines
end

if game == nil then
	return Cost
end

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local function store(): StringValue
	local player = Players.LocalPlayer
	local v = player:FindFirstChild("ShadowCost") :: StringValue?
	if v == nil then
		local made = Instance.new("StringValue")
		made.Name = "ShadowCost"
		made.Parent = player
		v = made
	end
	return v :: StringValue
end

-- The ovals and how see-through each was: every one is under a figure,
-- named "..._shade" (src/client/soft_shadow.luau).
local function ovals(): { [BasePart]: number }
	local found = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, "_shade$") then
			found[d] = d.Transparency
		end
	end
	return found
end

local function measure(look: string): Sample
	local sum = { gpu_ms = 0, cpu_ms = 0, draw_calls = 0, shadow_calls = 0 }
	local n, t0 = 0, os.clock()
	while os.clock() - t0 < Cost.MEASURE do
		RunService.RenderStepped:Wait()
		n += 1
		sum.gpu_ms += Stats.RenderGPUFrameTime * 1000
		sum.cpu_ms += Stats.RenderCPUFrameTime * 1000
		sum.draw_calls += Stats.SceneDrawcallCount
		sum.shadow_calls += Stats.ShadowsDrawcallCount
	end
	return {
		look = look,
		fps = n / (os.clock() - t0),
		gpu_ms = sum.gpu_ms / n,
		cpu_ms = sum.cpu_ms / n,
		draw_calls = sum.draw_calls / n,
		shadow_calls = sum.shadow_calls / n,
	}
end

function Cost.start(): string
	local v = store()
	v.Value = "[]"
	local net = ReplicatedStorage:WaitForChild("Net")
	local was = net:GetAttribute("FigureShadows")
	task.spawn(function()
		local samples = {}
		for _ = 1, Cost.ROUNDS do
			for _, look in Cost.LOOKS do
				local hidden = if look == "no ovals" then ovals() else {}
				for p in hidden do
					p.Transparency = 1
				end
				net:SetAttribute("FigureShadows", look ~= "no sun shadows")
				task.wait(Cost.SETTLE)
				table.insert(samples, measure(look))
				for p, clear in hidden do
					p.Transparency = clear
				end
				v.Value = HttpService:JSONEncode(samples)
			end
		end
		net:SetAttribute("FigureShadows", was)
	end)
	local s = Cost.ROUNDS * #Cost.LOOKS * (Cost.SETTLE + Cost.MEASURE)
	return `measuring for {s} s: keep the game view in front`
end

function Cost.report(): string
	return table.concat(Cost.judge(HttpService:JSONDecode(store().Value)), "\n")
end

return Cost
