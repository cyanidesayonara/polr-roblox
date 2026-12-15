--!strict
-- What the server logs to Roblox's own analytics (BACKLOG item 27), worked
-- out from what PartyHost shows each tick; src/server/analytics.luau hands
-- the events to AnalyticsService, which records them only in a published
-- game and never leaves Roblox. Pure Luau.
--
-- A funnel counts a player at a step only if they reached every earlier
-- one, and Roblox marks the earlier steps done when a later one is logged.
-- So steps go out in order: a milestone reached early (a score before the
-- first tug) waits and goes out right after the step before it.
--
-- Onboarding, once a player: 1 Joined, 2 FirstTug (the dog pulls on the
-- leash until the human stops), 3 FirstScore, 4 FirstRoundEnd (seated when
-- a round ends), 5 SecondRoundEnd.
-- RoundFlow, once a round a player: 1 RoundStarted, 2 RoundEnded (still
-- there when it ended), 3 NextRound (played the next one too), with the
-- round and the device as fields on step 1, which the dashboard splits by.
-- Scoring is no step, as a round without points would then never end:
-- RoundPoints carries each ended round's points, with the same fields.
-- FirstRoundWait: seconds from joining to playing in a round, counted
-- from when the client is up (it says its device) or DEVICE_WAIT.
local Funnel = {
	ONBOARDING = { "Joined", "FirstTug", "FirstScore", "FirstRoundEnd", "SecondRoundEnd" },
	ROUND_FLOW = "RoundFlow",
	ROUND_STEPS = { "RoundStarted", "RoundEnded", "NextRound" },
	WAIT_EVENT = "FirstRoundWait",
	POINTS_EVENT = "RoundPoints",
	-- What a client may say it plays on: UserInputService.PreferredInput.
	DEVICES = table.freeze({
		Touch = "Device - Touch",
		KeyboardAndMouse = "Device - Keyboard",
		Gamepad = "Device - Gamepad",
	}),
	UNKNOWN_DEVICE = "Device - Unknown",
	-- s a player's rounds wait for their client to say its device: the
	-- server seats a player before their client has loaded (Studio,
	-- 2026-12-15), and the first round's fields are what the dashboard
	-- splits by. After this the device stays unknown.
	DEVICE_WAIT = 10,
}

-- What PartyHost shows of one seated player this tick (PartyHost.look).
export type Look = {
	round: string, -- "Tag" or "Fetch"
	key: string, -- one per round: a new key is a new round
	phase: "waiting" | "playing" | "scores",
	score: number, -- the player's points this round
	tugging: boolean, -- the dog pulls hard enough to stop the human
}

export type Event = {
	kind: "onboarding" | "funnel" | "custom",
	id: number,
	funnel: string?,
	session: string?,
	step: number?,
	name: string,
	value: number?,
	fields: { string }?, -- CustomField01 to 03, in order
}

type Flow = {
	key: string,
	reached: { boolean }, -- by step
	sent: number, -- steps logged
}

type Player = {
	joined_at: number,
	device: string,
	told: boolean, -- the client said its device
	reached: { boolean }, -- onboarding milestones by step
	sent: number,
	rounds_ended: number,
	waited: boolean,
	flow: Flow?, -- the round being played
	last: Flow?, -- the round before, waiting for NextRound
	ended_key: string?, -- the last round seen ending, counted once
}

export type Funnel = {
	players: { [number]: Player },
	out: { Event },
}

function Funnel.new(): Funnel
	return { players = {}, out = {} }
end

-- The device name a client sent, as a field value; anything else is unknown.
function Funnel.device(said: unknown): string
	if typeof(said) == "string" and Funnel.DEVICES[said] then
		return Funnel.DEVICES[said]
	end
	return Funnel.UNKNOWN_DEVICE
end

local function send_onboarding(f: Funnel, id: number, p: Player)
	while p.reached[p.sent + 1] do
		p.sent += 1
		table.insert(f.out, {
			kind = "onboarding",
			id = id,
			step = p.sent,
			name = Funnel.ONBOARDING[p.sent],
		})
	end
end

local function send_flow(f: Funnel, id: number, p: Player, flow: Flow, round: string)
	while flow.reached[flow.sent + 1] do
		flow.sent += 1
		table.insert(f.out, {
			kind = "funnel",
			id = id,
			funnel = Funnel.ROUND_FLOW,
			session = `{id}:{flow.key}`,
			step = flow.sent,
			name = Funnel.ROUND_STEPS[flow.sent],
			fields = if flow.sent == 1 then { `Round - {round}`, p.device } else nil,
		})
	end
end

function Funnel.join(f: Funnel, id: number, now: number)
	if f.players[id] then
		return
	end
	local p: Player = {
		joined_at = now,
		device = Funnel.UNKNOWN_DEVICE,
		told = false,
		reached = { true },
		sent = 0,
		rounds_ended = 0,
		waited = false,
		flow = nil,
		last = nil,
		ended_key = nil,
	}
	f.players[id] = p
	send_onboarding(f, id, p)
end

-- The device the player's client reported; a change counts from the next
-- round.
function Funnel.set_device(f: Funnel, id: number, device: string)
	local p = f.players[id]
	if p then
		p.device = device
		p.told = true
	end
end

function Funnel.leave(f: Funnel, id: number)
	f.players[id] = nil
end

-- One tick of one seated player. Events pile up in f.out; take them with
-- Funnel.take.
function Funnel.observe(f: Funnel, id: number, look: Look, now: number)
	local p = f.players[id]
	if p == nil or (not p.told and now - p.joined_at < Funnel.DEVICE_WAIT) then
		return
	end
	if look.tugging then
		p.reached[2] = true
	end
	if look.phase == "playing" then
		if not p.waited then
			p.waited = true
			table.insert(f.out, {
				kind = "custom",
				id = id,
				name = Funnel.WAIT_EVENT,
				value = math.round((now - p.joined_at) * 10) / 10,
				fields = { p.device },
			})
		end
		local flow = p.flow
		if flow == nil or flow.key ~= look.key then
			local before = p.flow or p.last
			if before and before.key ~= look.key and before.reached[2] then
				before.reached[3] = true
				send_flow(f, id, p, before, look.round)
			end
			flow = { key = look.key, reached = { true }, sent = 0 }
			p.flow = flow
			p.last = nil
		end
		if look.score > 0 then
			p.reached[3] = true
		end
		send_flow(f, id, p, flow :: Flow, look.round)
	elseif look.phase == "scores" then
		local flow = p.flow
		if flow and flow.key == look.key and p.ended_key ~= look.key then
			p.ended_key = look.key
			if look.score > 0 then
				p.reached[3] = true
			end
			flow.reached[2] = true
			send_flow(f, id, p, flow, look.round)
			table.insert(f.out, {
				kind = "custom",
				id = id,
				name = Funnel.POINTS_EVENT,
				value = look.score,
				fields = { `Round - {look.round}`, p.device },
			})
			p.rounds_ended += 1
			p.reached[4] = p.reached[4] or p.rounds_ended >= 1
			p.reached[5] = p.reached[5] or p.rounds_ended >= 2
			p.last = flow
			p.flow = nil
		end
	end
	send_onboarding(f, id, p)
end

-- The events since the last take.
function Funnel.take(f: Funnel): { Event }
	local out = f.out
	f.out = {}
	return out
end

return Funnel
