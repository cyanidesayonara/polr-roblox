--!strict
-- Roblox's own analytics and Configs for the server (BACKLOG item 27).
-- The funnel (src/sim/funnel.luau) decides what to log; this hands it to
-- AnalyticsService, which records only in a published game (Studio drops
-- every call) and keeps it inside Roblox. Configs' knobs go to PartyHost,
-- which applies them as the next round begins. Every call is guarded: a
-- failure here never stops a round.
local AnalyticsService = game:GetService("AnalyticsService")
local ConfigService = game:GetService("ConfigService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = ReplicatedStorage:WaitForChild("Net")
local Sim = ReplicatedStorage:WaitForChild("Sim")
local Funnel = require(Sim:WaitForChild("funnel"))
local PartyHost = require(Sim:WaitForChild("party_host"))

local Analytics = {
	-- Configs keys (Creator Hub, Configs) and the knob each sets.
	KEYS = table.freeze({
		FetchRoundSeconds = "fetch_seconds",
		TagRoundSeconds = "tag_seconds",
		TangleRoundSeconds = "tangle_seconds",
		FootballRoundSeconds = "football_seconds",
		LoopRoundSeconds = "loop_seconds",
		WallRoundSeconds = "wall_seconds",
		TioRoundSeconds = "tio_seconds",
		ScoreboardSeconds = "scoreboard_seconds",
		Bots = "bots",
		BotLevel = "bot_level", -- "easy", "normal", "hard" or "auto"
		RoundsOff = "rounds_off", -- rounds left out, "Wall, Tio"; "" for none
		AwaySeconds = "away_seconds", -- idle before a bot walks the dog; 0 off
	}),
}

local FIELD_KEYS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}

local function fields(list: { string }?): { [string]: string }?
	if list == nil then
		return nil
	end
	local out = {}
	for i, v in list do
		out[FIELD_KEYS[i]] = v
	end
	return out
end

-- Studio drops analytics calls, so there each event is printed instead,
-- for the agent-run Studio check (docs/TOOLING.md).
local SHOW = RunService:IsStudio()

local function log(e: Funnel.Event)
	local player = Players:GetPlayerByUserId(e.id)
	if player == nil then
		return
	end
	if SHOW then
		print(
			`analytics: {e.funnel or e.kind} {e.step or ""} {e.name} {e.value or ""} {table.concat(
				e.fields or {},
				", "
			)}`
		)
	end
	local ok, err = pcall(function()
		if e.kind == "onboarding" then
			AnalyticsService:LogOnboardingFunnelStepEvent(
				player,
				e.step :: number,
				e.name,
				fields(e.fields)
			)
		elseif e.kind == "funnel" then
			AnalyticsService:LogFunnelStepEvent(
				player,
				e.funnel :: string,
				e.session :: string,
				e.step :: number,
				e.name,
				fields(e.fields)
			)
		else
			AnalyticsService:LogCustomEvent(player, e.name, e.value, fields(e.fields))
		end
	end)
	if not ok then
		warn(`analytics: {e.name} not logged: {err}`)
	end
end

-- Hands every pending event to AnalyticsService.
function Analytics.flush(f: Funnel.Funnel)
	for _, e in Funnel.take(f) do
		log(e)
	end
end

local function knobs_of(snapshot: any): PartyHost.Knobs
	local k = {}
	for key, knob in Analytics.KEYS do
		local ok, v = pcall(function()
			return snapshot:GetValue(key)
		end)
		if ok and v ~= nil then
			(k :: any)[knob] = v
		end
	end
	return k :: PartyHost.Knobs
end

-- The FigureShadows key, true or false, goes to every client as Net's
-- attribute of the same name (src/client/main.client.luau): a way to try
-- the frame rate without the figures' sun shadows on a real phone, live.
local function share_look(snapshot: any)
	local ok, v = pcall(function()
		return snapshot:GetValue("FigureShadows")
	end)
	if ok and typeof(v) == "boolean" then
		Net:SetAttribute("FigureShadows", v)
	end
end

-- Reads Configs now and whenever they are published again; nothing set
-- keeps the game's own values. Without Configs (Studio, or an unpublished
-- place) it says so once and the game plays as written.
function Analytics.watch_configs(host: PartyHost.PartyHost)
	local ok, snapshot = pcall(function()
		return ConfigService:GetConfigAsync()
	end)
	if not ok then
		print(`analytics: no Configs, playing with the game's own values ({snapshot})`)
		return
	end
	PartyHost.tune(host, knobs_of(snapshot))
	share_look(snapshot)
	local function say_rounds_off()
		local off = table.concat(PartyHost.off_list(host), ", ")
		print(`analytics: rounds off: {if off == "" then "none" else off}`)
	end
	say_rounds_off()
	snapshot.UpdateAvailable:Connect(function()
		local refreshed = pcall(function()
			snapshot:Refresh()
		end)
		if refreshed then
			PartyHost.tune(host, knobs_of(snapshot))
			share_look(snapshot)
			say_rounds_off()
		end
	end)
end

return Analytics
