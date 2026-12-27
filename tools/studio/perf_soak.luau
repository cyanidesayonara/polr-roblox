-- The performance soak (docs/TOOLING.md, Agent-run Studio checks; BACKLOG
-- item 26).
--
-- In Studio, during a playtest, an agent runs this file through the MCP
-- server's execute_luau with datamodel_type "Client", first with
-- `return Perf.start(15)` appended (it samples every SAMPLE_EVERY seconds
-- for 15 minutes in the background and returns at once), then after the
-- soak with `return Perf.report()`. Under Lune, `game` is nil and
-- requiring this file returns the rules for tests/tools/perf_soak_test.luau.
--
-- Budgets (Roblox's Design for performance and Test on hardware pages,
-- checked 2026-12-15): under 1,000 draw calls and 1,000,000 triangles on
-- the baseline device, a 10 to 15 minute session to catch a steady
-- decline. Studio's memory is client and server together and not a
-- phone's, so memory is judged by its growth over the soak, not its size.
local Perf = {}

Perf.SAMPLE_EVERY = 5 -- s
Perf.BUDGET = {
	draw_calls = 1000, -- scene, shadows and UI together
	triangles = 1000000,
	-- MB the client's memory may grow from the soak's first minute to its
	-- last: more is a leak.
	growth_mb = 50,
	-- What each pair draws. Parts in its Pair folder: 65 to 77 by breed, 77
	-- to 89 in winter clothes (2026-12-27, tests/client/pair_parts_test.luau;
	-- faces and hands added ten small ones without shadows).
	-- Leash links (in its Leash folder) 66, though a short leash shows few of
	-- them (src/client/leash_view.luau). Particle emitters 3, measured at
	-- four pairs in Studio (2026-12-15).
	parts_per_pair = 90,
	links_per_pair = 70,
	emitters_per_pair = 4,
}
Perf.MAX_PAIRS = 8
-- In the background Studio draws almost nothing (2026-12-15: 5 to 25 draw
-- calls, under 300 triangles; in front 110 to 139 and up to 9,200), so a
-- soak's draw calls and triangles are its highest sample, and a soak that
-- never reached DRAWN_MIN draw calls did not measure them. Memory and
-- counts hold either way.
Perf.DRAWN_MIN = 60
-- Studio held 15 frames a second in front and behind on the laptop that
-- set these budgets, so frame time is reported, not judged: real frame
-- rate is the baseline phone's 15 minutes (BACKLOG item 26).

export type Sample = {
	t: number, -- s since the soak began
	draw_calls: number,
	triangles: number,
	frame_ms: number, -- the slowest frame since the last sample
	fps: number, -- frames a second since the last sample
	memory_mb: number,
	lua_mb: number,
	pairs: number,
	parts: number,
	links: number,
	emitters: number,
	scene_parts: number, -- parts outside the pairs: the map and the treasures
}

local function percentile(xs: { number }, p: number): number
	if #xs == 0 then
		return 0
	end
	local s = table.clone(xs)
	table.sort(s)
	return s[math.clamp(math.ceil(#s * p), 1, #s)]
end

local function mean_over(samples: { Sample }, from: number, to: number, key: string): number?
	local sum, n = 0, 0
	for _, s in samples do
		if s.t >= from and s.t <= to then
			sum += (s :: any)[key]
			n += 1
		end
	end
	return if n > 0 then sum / n else nil
end

-- The soak's figures and every budget it breaks. Returns summary lines and
-- issue lines (empty when within budget).
function Perf.judge(samples: { Sample }, budget: typeof(Perf.BUDGET)?): ({ string }, { string })
	local b = budget or Perf.BUDGET
	local summary, issues = {}, {}
	if #samples == 0 then
		return { "no samples" }, { "the soak took no samples" }
	end
	local last = samples[#samples]
	local most = { draw_calls = 0, triangles = 0, pairs = 0, scene_parts = 0 }
	local frames = {}
	local per = { parts = 0, links = 0, emitters = 0 }
	for _, s in samples do
		most.pairs = math.max(most.pairs, s.pairs)
		most.scene_parts = math.max(most.scene_parts, s.scene_parts)
		most.draw_calls = math.max(most.draw_calls, s.draw_calls)
		most.triangles = math.max(most.triangles, s.triangles)
		table.insert(frames, s.frame_ms)
		if s.pairs > 0 then
			for k in per do
				per[k] = math.max(per[k], (s :: any)[k] / s.pairs)
			end
		end
	end
	local p95 = percentile(frames, 0.95)
	local drawn = most.draw_calls >= Perf.DRAWN_MIN
	local first = mean_over(samples, 0, 60, "memory_mb") or samples[1].memory_mb
	local final = mean_over(samples, last.t - 60, last.t, "memory_mb") or last.memory_mb
	local growth = final - first
	table.insert(
		summary,
		string.format(
			"%.1f min, %d samples, up to %d pairs and %d other parts; memory %.0f MB, then %.0f MB (%+.0f MB); Lua heap %.0f MB at the end",
			last.t / 60,
			#samples,
			most.pairs,
			most.scene_parts,
			first,
			final,
			growth,
			last.lua_mb
		)
	)
	table.insert(
		summary,
		string.format(
			"per pair: %.1f parts, %.1f links, %.1f emitters",
			per.parts,
			per.links,
			per.emitters
		)
	)
	if drawn then
		table.insert(
			summary,
			string.format(
				"draw calls up to %d, triangles up to %d",
				most.draw_calls,
				most.triangles
			)
		)
	else
		table.insert(summary, "draw calls not measured: Studio stayed in the background")
	end
	table.insert(
		summary,
		string.format(
			"%.0f frames a second, slowest frame %.1f ms (95th percentile of samples; Studio's, not a phone's)",
			mean_over(samples, 0, last.t, "fps") or 0,
			p95
		)
	)
	if most.draw_calls > b.draw_calls then
		table.insert(issues, `draw calls reached {most.draw_calls}, over {b.draw_calls}`)
	end
	if most.triangles > b.triangles then
		table.insert(issues, `triangles reached {most.triangles}, over {b.triangles}`)
	end
	if growth > b.growth_mb then
		table.insert(
			issues,
			string.format("memory grew %.0f MB, over %d: a leak?", growth, b.growth_mb)
		)
	end
	for _, k in { "parts", "links", "emitters" } do
		local cap = (b :: any)[`{k}_per_pair`]
		if per[k] > cap then
			table.insert(issues, string.format("%.1f %s a pair, over %d", per[k], k, cap))
		end
	end
	-- Eight pairs must fit the draw call budget. Scaling the whole count by
	-- pairs scales the map too, so this errs high.
	if drawn and most.pairs > 0 then
		local at_max = most.draw_calls / most.pairs * Perf.MAX_PAIRS
		table.insert(
			summary,
			string.format("at %d pairs: at most about %d draw calls", Perf.MAX_PAIRS, at_max)
		)
		if at_max > b.draw_calls then
			table.insert(
				issues,
				string.format(
					"%d pairs would make about %d draw calls, over %d",
					Perf.MAX_PAIRS,
					at_max,
					b.draw_calls
				)
			)
		end
	end
	return summary, issues
end

if game == nil then
	return Perf
end

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Stats = game:GetService("Stats")
local RunService = game:GetService("RunService")

local function store(): StringValue
	local player = Players.LocalPlayer
	local v = player:FindFirstChild("PerfSoak") :: StringValue?
	if v == nil then
		local made = Instance.new("StringValue")
		made.Name = "PerfSoak"
		made.Parent = player
		v = made
	end
	return v :: StringValue
end

local function count(): (number, number, number, number, number)
	local parts, links, emitters, scene_parts = 0, 0, 0, 0
	local pairs_drawn = 0
	-- PairView puts each pair's folder, named Pair, in the workspace, and
	-- LeashView its links in one named Leash.
	for _, c in workspace:GetChildren() do
		local mine = c:IsA("Folder") and c.Name == "Pair"
		local leash = c:IsA("Folder") and c.Name == "Leash"
		if mine then
			pairs_drawn += 1
		end
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then
				if mine then
					parts += 1
				elseif leash then
					links += 1
				else
					scene_parts += 1
				end
			elseif d:IsA("ParticleEmitter") and mine then
				emitters += 1
			end
		end
	end
	return parts, links, emitters, scene_parts, pairs_drawn
end

local function sample(t0: number, frame_ms: number, fps: number): Sample
	local parts, links, emitters, scene_parts, pairs_drawn = count()
	return {
		t = os.clock() - t0,
		draw_calls = Stats.SceneDrawcallCount
			+ Stats.ShadowsDrawcallCount
			+ Stats.UI2DDrawcallCount
			+ Stats.UI3DDrawcallCount,
		triangles = Stats.SceneTriangleCount
			+ Stats.ShadowsTriangleCount
			+ Stats.UI2DTriangleCount
			+ Stats.UI3DTriangleCount,
		frame_ms = frame_ms,
		fps = fps,
		memory_mb = Stats:GetTotalMemoryUsageMb(),
		lua_mb = Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.LuaHeap),
		pairs = pairs_drawn,
		parts = parts,
		links = links,
		emitters = emitters,
		scene_parts = scene_parts,
	}
end

-- Starts a soak of `minutes` in the background; its samples go to the
-- player's PerfSoak value as JSON, so a later execute_luau can read them.
function Perf.start(minutes: number): string
	local v = store()
	v.Value = "[]"
	local t0 = os.clock()
	task.spawn(function()
		local samples = {}
		local worst, frames = 0, 0
		local conn = RunService.RenderStepped:Connect(function(dt)
			worst = math.max(worst, dt * 1000)
			frames += 1
		end)
		while os.clock() - t0 < minutes * 60 do
			task.wait(Perf.SAMPLE_EVERY)
			-- The slowest frame of the last interval: a stutter shows.
			table.insert(samples, sample(t0, worst, frames / Perf.SAMPLE_EVERY))
			worst, frames = 0, 0
			v.Value = HttpService:JSONEncode(samples)
		end
		conn:Disconnect()
	end)
	return `perf soak started: {minutes} min, a sample every {Perf.SAMPLE_EVERY} s`
end

-- The soak so far, judged against the budget.
function Perf.report(): string
	local samples = HttpService:JSONDecode(store().Value)
	local summary, issues = Perf.judge(samples)
	local verdict = if #issues == 0 then "within budget" else table.concat(issues, "\n")
	return table.concat(summary, "\n") .. "\n" .. verdict
end

return Perf
