--!strict
-- Playing within 10 seconds (BACKLOG item 24), through the server's own
-- loop (PartyHost): a person who joins at any moment (early in a round,
-- in its last seconds, during a scoreboard, in Fetch frenzy, Tag or Tangle)
-- controls a dog on a leash at the next snapshot, is in a running round
-- within 10 s and scores within 60. The joiner plays like a bot, sending
-- inputs over the network message as a player's client does.
local BotBrain = require("../../src/sim/bot_brain")
local FetchHost = require("../../src/sim/fetch_host")
local FetchRound = require("../../src/sim/fetch_round")
local InputFrame = require("../../src/sim/input_frame")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")
local TagHost = require("../../src/sim/tag_host")
local TangleHost = require("../../src/sim/tangle_host")

local CONTROL = 10 -- s from joining to a dog on a leash, in a running round
local SCORE = 60 -- s from joining to a first point

local FIRST, JOINER = 1001, 1002 -- joiners take 1002 on

type Person = { id: number, brain: BotBrain.Brain, seq: number }

-- A person's next input, as their client would send it.
local function send(h: PartyHost.PartyHost, p: Person)
	local f = if h.mode == "Tangle"
		then BotBrain.tangle(p.brain, h.tangle, p.id, h.scheme.tangle_where :: any, SimClock.DT)
		elseif h.mode == "Tag" then BotBrain.tag(
			p.brain,
			h.tag,
			p.id,
			h.scheme.where,
			SimClock.DT
		)
		else BotBrain.fetch(p.brain, h.fetch, p.id, h.scheme.fetch_where, SimClock.DT)
	p.seq += 1
	PartyHost.receive(h, p.id, string.pack("<I4B", p.seq, 1) .. InputFrame.to_bytes(f))
end

local function in_snapshot(msg: string, id: number): boolean
	local n, pos = string.unpack("<B", msg)
	for _ = 1, n do
		local pid, _ack, at = string.unpack("<dI4", msg, pos)
		if pid == id then
			return true
		end
		pos = at + InputFrame.BYTES + 2
	end
	return false
end

-- Whether id is playing a round that is running now, and their points.
local function playing(h: PartyHost.PartyHost, id: number): (boolean, number)
	if h.mode == "Tangle" then
		local s = TangleHost.read(TangleHost.message(h.tangle))
		for _, p in s.players do
			if p.id == id then
				return s.phase == "playing", p.points
			end
		end
	elseif h.mode == "Tag" then
		local s = TagHost.read(TagHost.message(h.tag))
		for _, p in s.players do
			if p.id == id then
				return s.phase == "playing", p.points
			end
		end
	else
		local s = FetchHost.read(FetchHost.message(h.fetch))
		for _, p in s.players do
			if p.id == id then
				return s.phase == "playing", p.points
			end
		end
	end
	return false, 0
end

type Timings = { control: number, round: number, score: number, mode: string, at: number }

-- One server: a person from the start, bots, and a joiner at each moment
-- (seconds in). Plays until every joiner has scored; returns, per moment,
-- the seconds from joining to each milestone.
local function join_at(moments: { number }, seed: number, bots: boolean?): { Timings }
	local h = PartyHost.new("A", seed, { bots = bots })
	local people: { Person } = { { id = FIRST, brain = BotBrain.new(seed), seq = 0 } }
	PartyHost.join(h, FIRST)
	local out: { Timings } = {}
	local last = moments[#moments] + SCORE + 10
	local tick = 0
	local next_join = 1
	while tick < last * SimClock.HZ do
		local s = tick * SimClock.DT
		if moments[next_join] and s >= moments[next_join] then
			local id = JOINER + next_join - 1
			table.insert(people, { id = id, brain = BotBrain.new(seed + id), seq = 0 })
			PartyHost.join(h, id)
			out[next_join] = {
				control = math.huge,
				round = math.huge,
				score = math.huge,
				mode = h.mode,
				at = s,
			}
			next_join += 1
		end
		for _, p in people do
			send(h, p)
		end
		local snap = PartyHost.step(h)
		tick += 1
		local now = tick * SimClock.DT
		local done = next_join > #moments
		for k, t in out do
			local id = JOINER + k - 1
			if snap and t.control == math.huge and in_snapshot(snap, id) then
				t.control = now - t.at
			end
			if t.score == math.huge then
				local running, points = playing(h, id)
				if running and t.round == math.huge then
					t.round = now - t.at
				end
				if points > 0 then
					t.score = now - t.at
				end
			end
			done = done and t.score < math.huge
		end
		if done then
			break
		end
	end
	return out
end

local FETCH, REST = FetchRound.LENGTH, FetchHost.REST

-- Fetch frenzy runs from 0, its scoreboard from FETCH, Tag from FETCH + REST.
-- Later joiners find a fuller server: bots give way as people come.
local MOMENTS = {
	{ "early in Fetch frenzy", 5 },
	{ "mid Fetch frenzy", 90 },
	{ "in Fetch frenzy's last seconds", FETCH - 1 },
	{ "during Fetch frenzy's scoreboard", FETCH + 2 },
	{ "early in Tag", FETCH + REST + 5 },
	{ "in Tag's last seconds", FETCH + REST + 179 },
	{ "during Tag's scoreboard", FETCH + REST + 182 },
}

T.test("a joiner plays within 10 s and scores within 60, whenever they join", function()
	local at = {}
	for k, m in MOMENTS do
		at[k] = m[2]
	end
	local times = join_at(at, 500)
	for k, m in MOMENTS do
		local t = times[k]
		local what = `joining {m[1]} ({t.mode})`
		T.ok(t.control <= 0.1, `{what}: a dog on a leash after {t.control} s`)
		T.ok(t.round <= CONTROL, `{what}: in a running round after {t.round} s`)
		T.ok(t.score <= SCORE, `{what}: a first point after {t.score} s`)
		print(
			string.format(
				"        %s: control %.2f s, in a round %.2f s, first point %.1f s",
				what,
				t.control,
				t.round,
				t.score
			)
		)
	end
end)

T.test("without bots a second person still never waits out a round", function()
	local t = join_at({ 90 }, 7, false)[1]
	T.eq(t.mode, "Fetch", "a solo person plays Fetch frenzy")
	T.ok(t.round <= CONTROL, `in a running round after {t.round} s`)
	T.ok(t.score <= SCORE, `a first point after {t.score} s`)
end)

return T
