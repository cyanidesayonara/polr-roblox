--!strict
-- The server's game, without the transport: seats players over either
-- networking scheme, rotates Fetch frenzy (1+ pairs), Tag (2+), Tangle
-- Square football, The loop, Pica paret and Tió de Nadal (2+, scheme A
-- only) or what the scoreboard's vote picks (item 46), and tops rounds up
-- with bot pairs (BACKLOG item 23) that give their place up to a joining
-- player. src/server/main.server.luau carries its messages;
-- the Lune scenarios play it whole, bots and all. Pure Luau.
--   A (BACKLOG item 8): the server steps the one true plaça at 120 Hz on
--     every player's inputs and sends the whole world to everyone 20 times
--     a second; each client predicts its own pair.
--   B (item 9): each client steps its own pair; the server checks the
--     poses it is sent and passes them to everyone 20 times a second. No
--     bots yet: a bot pair would need the server to step it.
local BotBrain = require("./bot_brain")
local BotFree = require("./bot_free")
local BotWhirl = require("./bot_whirl")
local BotRoster = require("./bot_roster")
local BotWalks = require("./bot_walks")
local FetchHost = require("./fetch_host")
local FetchRound = require("./fetch_round")
local FootballHost = require("./football_host")
local FootballRound = require("./football_round")
local Funnel = require("./funnel")
local LoopHost = require("./loop_host")
local LoopRound = require("./loop_round")
local PartySchemes = require("./party_schemes")
local RopeObstacles = require("./rope_obstacles")
local RoundVote = require("./round_vote")
local InputFrame = require("./input_frame")
local SimClock = require("./sim_clock")
local SimWorld = require("./sim_world")
local TagHost = require("./tag_host")
local TagRound = require("./tag_round")
local TangleHost = require("./tangle_host")
local TangleRound = require("./tangle_round")
local TioHost = require("./tio_host")
local TioRound = require("./tio_round")
local TugSim = require("./tug_sim")
local WallHost = require("./wall_host")
local WallRound = require("./wall_round")

local PartyHost = {
	ROUND_EVERY = 12, -- ticks: the round's state 10 times a second
	-- How the plaça's humans walk, on the server and every client: round
	-- the loop, every second seat the other way, so pairs meet (item 12).
	OPTIONS = table.freeze({ loop_route = true, alternate = true }) :: SimWorld.Options,
}

-- What each scheme does with players, messages and ticks
-- (src/sim/party_schemes.luau).
export type Scheme = PartySchemes.Scheme

export type Options = {
	-- Lock one round for testing: Net's Round attribute, "Tag", "Fetch",
	-- "Tangle", "Football", "Loop", "Wall" or "Tio".
	locked: string?,
	-- Bot pairs at all (default true): Net's Bots attribute.
	bots: boolean?,
	-- Rounds left out of the rotation and the vote, by name, commas
	-- between: Net's RoundsOff attribute (PartyHost.rounds_off).
	rounds_off: string?,
	-- Bots play with nobody on the server (the bots-only test round).
	bots_alone: boolean?,
}

-- Values a server may change while it runs (Roblox Configs, BACKLOG item
-- 27). They apply when the next round begins, never mid-round.
export type Knobs = {
	fetch_seconds: number?,
	tag_seconds: number?,
	tangle_seconds: number?,
	football_seconds: number?,
	loop_seconds: number?,
	wall_seconds: number?,
	tio_seconds: number?,
	scoreboard_seconds: number?,
	bots: boolean?,
	-- "easy", "normal" or "hard" pins the bots' level; "auto" lets it
	-- adapt after each round (BACKLOG item 34).
	bot_level: string?,
	-- Rounds left out (Configs' RoundsOff): unlike the other knobs it
	-- applies at once, as it only ever changes which round comes next.
	rounds_off: string?,
	-- Seconds idle before a bot walks a person's dog (Configs'
	-- AwaySeconds); 0 turns the autopilot off.
	away_seconds: number?,
}

-- The range each knob is held to, so a typo in Configs cannot break a round.
PartyHost.KNOB_RANGE = table.freeze({
	fetch_seconds = { 30, 600 },
	tag_seconds = { 30, 600 },
	tangle_seconds = { 30, 600 },
	football_seconds = { 30, 600 },
	loop_seconds = { 60, 600 },
	wall_seconds = { 30, 600 },
	tio_seconds = { 30, 600 },
	scoreboard_seconds = { 3, 30 },
	away_seconds = { 20, 900 },
})

-- The away autopilot (BACKLOG item 53): off (0) unless Configs' AwaySeconds
-- turns it on. A person idle that long has their dog walked by an easy
-- bot until they touch the stick or a button; a round they were away for
-- earns them no win or points (last_result's away).
PartyHost.AWAY_AFTER = 0 -- s
local PILOT_LEVEL = "easy"

export type Mode = "Tag" | "Fetch" | "Tangle" | "Football" | "Loop" | "Wall" | "Tio"

-- The rotation's order (BACKLOG item 50).
PartyHost.ORDER = table.freeze({ "Fetch", "Tag", "Tangle", "Football", "Loop", "Wall", "Tio" })

export type PartyHost = {
	scheme: Scheme,
	tag: TagHost.TagHost,
	fetch: FetchHost.FetchHost,
	tangle: TangleHost.TangleHost,
	football: FootballHost.FootballHost,
	loop: LoopHost.LoopHost,
	wall: WallHost.WallHost,
	tio: TioHost.TioHost,
	mode: Mode,
	locked: string?,
	-- Rounds left out of the rotation and the vote (never Fetch frenzy).
	off: { [string]: boolean },
	use_bots: boolean,
	bots_alone: boolean,
	people: { number }, -- ids of seated persons
	waiting: { number }, -- persons watching a full plaça, first come first
	bots: { number }, -- ids of seated bots
	brains: { [number]: BotBrain.Brain },
	-- The lampposts a bot can whirl round, from the world it steps.
	poles: { BotWhirl.Pole },
	seed: number,
	ticks: number,
	knobs: Knobs?, -- waiting for the next round
	-- The bots' level, an index into BotBrain.LEVEL_NAMES, and whether it
	-- is pinned or adapts after each round.
	level: number,
	level_pinned: boolean,
	-- How the level moved when the last round ended, for the scoreboard.
	level_move: "up" | "down" | "same",
	rounds_ended: number,
	-- The round that ended last: who played it and their scores, for the
	-- player list's leaderboard (src/server/stats_store.luau).
	last_result: { ids: { number }, scores: { number }, away: { number } }?,
	-- Persons whose dogs the autopilot walks now, its brains (apart from
	-- the bots', so nothing counts them as bots), and who it walked at any
	-- time this round.
	pilots: { [number]: BotBrain.Brain },
	away_round: { [number]: boolean },
	-- The scoreboard's vote for the next round (src/sim/round_vote.luau).
	vote: RoundVote.Vote,
}

local function poles_of(scheme: Scheme): { BotWhirl.Pole }
	local poles = {}
	local world = scheme.world
	if world == nil then
		return poles
	end
	local o = world().rope_obstacles
	for k = 1, RopeObstacles.size(o) do
		if RopeObstacles.is_pole(o, k) then
			local c = o.center[k]
			table.insert(poles, { center = vector.create(c.x, 0, c.y), radius = o.radius[k] })
		end
	end
	return poles
end

local function seat(h: PartyHost, id: number): boolean
	if not h.scheme.join(id) then
		return false
	end
	TagHost.join(h.tag, id)
	FetchHost.join(h.fetch, id)
	TangleHost.join(h.tangle, id)
	FootballHost.join(h.football, id)
	LoopHost.join(h.loop, id)
	WallHost.join(h.wall, id)
	TioHost.join(h.tio, id)
	return true
end

local function unseat(h: PartyHost, id: number)
	h.pilots[id] = nil
	h.scheme.leave(id)
	TagHost.leave(h.tag, id)
	FetchHost.leave(h.fetch, id)
	TangleHost.leave(h.tangle, id)
	FootballHost.leave(h.football, id)
	LoopHost.leave(h.loop, id)
	WallHost.leave(h.wall, id)
	TioHost.leave(h.tio, id)
	RoundVote.drop(h.vote, id)
	if #h.tag.ids < 2 and h.locked ~= h.mode then
		h.mode = "Fetch"
	end
end

-- Seats or unseats bots until the round holds as many as it wants.
local function fill(h: PartyHost)
	local wanted = BotRoster.wanted(#h.people, h.scheme.max_pairs, h.bots_alone)
	if h.scheme.feed == nil or not h.use_bots then
		wanted = 0
	end
	local add, drop = BotRoster.plan(h.bots, wanted)
	for _, id in drop do
		unseat(h, id)
		table.remove(h.bots, table.find(h.bots, id) :: number)
		h.brains[id] = nil
	end
	for _, id in add do
		if seat(h, id) then
			table.insert(h.bots, id)
			h.brains[id] = BotBrain.new(h.seed * 31 - id * 7919)
			BotBrain.set_level(h.brains[id], BotBrain.LEVEL_NAMES[h.level])
		end
	end
end

function PartyHost.new(scheme: "A" | "B", seed: number, options: Options?): PartyHost
	local o: Options = options or {}
	local s = if scheme == "B" then PartySchemes.b() else PartySchemes.a(PartyHost.OPTIONS)
	local h: PartyHost = {
		scheme = s,
		tag = TagHost.new(seed),
		fetch = FetchHost.new(seed + 17),
		tangle = TangleHost.new(seed + 29),
		football = FootballHost.new(seed + 41),
		loop = LoopHost.new(seed + 53),
		wall = WallHost.new(seed + 67),
		tio = TioHost.new(seed + 79),
		mode = if o.locked == "Tag"
				or (
					(
						o.locked == "Tangle"
						or o.locked == "Football"
						or o.locked == "Loop"
						or o.locked == "Wall"
						or o.locked == "Tio"
					) and s.tangle_where
				)
			then o.locked :: Mode
			else "Fetch",
		locked = o.locked,
		off = PartyHost.rounds_off(o.rounds_off),
		use_bots = o.bots ~= false,
		bots_alone = o.bots_alone == true,
		people = {},
		waiting = {},
		bots = {},
		brains = {},
		pilots = {},
		away_round = {},
		poles = poles_of(s),
		seed = seed,
		ticks = 0,
		knobs = nil,
		level = 2,
		level_pinned = false,
		level_move = "same",
		rounds_ended = 0,
		vote = RoundVote.new(seed + 97),
	}
	fill(h)
	return h
end

-- A person joins: a bot makes room first. False when the plaça is full.
function PartyHost.join(h: PartyHost, id: number): boolean
	if table.find(h.people, id) then
		return true
	end
	table.insert(h.people, id)
	fill(h)
	if seat(h, id) then
		return true
	end
	table.remove(h.people, table.find(h.people, id) :: number)
	fill(h)
	if not table.find(h.waiting, id) then
		table.insert(h.waiting, id)
	end
	return false
end

-- Takes a person out; whoever waited longest gets the seat, and their id
-- is returned.
function PartyHost.leave(h: PartyHost, id: number): number?
	local w = table.find(h.waiting, id)
	if w then
		table.remove(h.waiting, w)
	end
	local k = table.find(h.people, id)
	if not k then
		return nil
	end
	table.remove(h.people, k)
	unseat(h, id)
	local next_up = table.remove(h.waiting, 1)
	if next_up and PartyHost.join(h, next_up) then
		return next_up
	end
	fill(h)
	return nil
end

function PartyHost.receive(h: PartyHost, id: number, msg: string)
	if table.find(h.people, id) then
		h.scheme.receive(id, msg)
	end
end

-- What brain b would do for pair id in the round now playing; w is the
-- world and index a pair's place in it, nil where the scheme shows none.
local function decide(h: PartyHost, b: BotBrain.Brain, id: number, w: any, index: any)
	local dt = SimClock.DT
	return if h.mode == "Tio"
		then BotWalks.tio(b, h.tio, id, w, index)
		elseif h.mode == "Wall" then BotWalks.wall(b, h.wall, id, w, index, dt)
		elseif h.mode == "Loop" then BotWalks.loop(b, h.loop, id, w, index)
		elseif h.mode == "Football" then BotBrain.football(b, h.football, id, w, index, dt)
		elseif h.mode == "Tangle" then BotBrain.tangle(
			b,
			h.tangle,
			id,
			h.scheme.tangle_where :: any,
			dt
		)
		elseif h.mode == "Tag" then BotBrain.tag(
			b,
			h.tag,
			id,
			h.scheme.where,
			dt,
			h.poles,
			h.scheme.fetch_where
		)
		else BotBrain.fetch(b, h.fetch, id, h.scheme.fetch_where, dt, h.poles)
end

-- That, giving way when the leash will not let her (bot_free).
local function brain_input(h: PartyHost, b: BotBrain.Brain, id: number): InputFrame.InputFrame
	local w = if h.scheme.world then h.scheme.world() else nil
	local index = h.scheme.index
	local want = decide(h, b, id, w, index)
	if w and index and BotFree.ROUNDS[h.mode] then
		return BotFree.step(b.free, want, w, index(id))
	end
	return want
end

-- The away autopilot: a bot brain walks the dog of each person idle for
-- AWAY_AFTER, and hands the leash back at their first input.
local function pilot_inputs(h: PartyHost)
	local idle, steer = h.scheme.idle_seconds, h.scheme.steer
	if idle == nil or steer == nil then
		return
	end
	for _, id in h.people do
		local away = PartyHost.AWAY_AFTER > 0 and idle(id) >= PartyHost.AWAY_AFTER
		local b = h.pilots[id]
		if away then
			if b == nil then
				b = BotBrain.new(h.seed * 37 + id * 104729)
				BotBrain.set_level(b, PILOT_LEVEL)
				h.pilots[id] = b
			end
			h.away_round[id] = true
			steer(id, brain_input(h, b :: BotBrain.Brain, id))
		elseif b then
			h.pilots[id] = nil
			steer(id, nil)
		end
	end
end

-- Whether person id's dog is on the away autopilot now.
function PartyHost.away(h: PartyHost, id: number): boolean
	return h.pilots[id] ~= nil
end

local function bot_inputs(h: PartyHost)
	pilot_inputs(h)
	local feed = h.scheme.feed
	if feed == nil then
		return
	end
	for _, id in h.bots do
		feed(id, brain_input(h, h.brains[id], id))
	end
end

local function set_level(h: PartyHost, level: number)
	h.level = math.clamp(level, 1, #BotBrain.LEVEL_NAMES)
	for _, b in h.brains do
		BotBrain.set_level(b, BotBrain.LEVEL_NAMES[h.level])
	end
end

-- A round just ended: when people and bots played it, the bots step up a
-- level if a person scored most, down if a bot did, and stay on a tie, so
-- a server drifts to a close race for whoever plays (BACKLOG item 34).
local function adapt(h: PartyHost, ids: { number }, scores: { number })
	h.rounds_ended += 1
	h.level_move = "same"
	if h.level_pinned then
		return
	end
	local person, bot = -1, -1
	for i, id in ids do
		local s = scores[i] or 0
		if h.brains[id] then
			bot = math.max(bot, s)
		elseif table.find(h.people, id) then
			person = math.max(person, s)
		end
	end
	if person < 0 or bot < 0 or person == bot then
		return
	end
	local was = h.level
	set_level(h, h.level + if person > bot then 1 else -1)
	h.level_move = if h.level > was then "up" elseif h.level < was then "down" else "same"
end

local function clamp(name: string, v: number?): number?
	if typeof(v) ~= "number" or v ~= v then
		return nil
	end
	local r = PartyHost.KNOB_RANGE[name]
	return math.clamp(v, r[1], r[2])
end

-- Round lengths are the round modules' own constants: every round reads
-- them, and a round that has begun is never changed (step applies knobs
-- only as the next round begins).
local function apply(h: PartyHost, k: Knobs)
	FetchRound.LENGTH = clamp("fetch_seconds", k.fetch_seconds) or FetchRound.LENGTH
	TagRound.LENGTH = clamp("tag_seconds", k.tag_seconds) or TagRound.LENGTH
	TangleRound.LENGTH = clamp("tangle_seconds", k.tangle_seconds) or TangleRound.LENGTH
	FootballRound.LENGTH = clamp("football_seconds", k.football_seconds) or FootballRound.LENGTH
	LoopRound.LENGTH = clamp("loop_seconds", k.loop_seconds) or LoopRound.LENGTH
	WallRound.LENGTH = clamp("wall_seconds", k.wall_seconds) or WallRound.LENGTH
	TioRound.LENGTH = clamp("tio_seconds", k.tio_seconds) or TioRound.LENGTH
	local rest = clamp("scoreboard_seconds", k.scoreboard_seconds)
	if rest then
		FetchHost.REST = rest
		TagHost.REST = rest
		TangleHost.REST = rest
		FootballHost.REST = rest
		LoopHost.REST = rest
		WallHost.REST = rest
		TioHost.REST = rest
	end
	local named = if typeof(k.bot_level) == "string"
		then table.find(BotBrain.LEVEL_NAMES, k.bot_level :: string)
		else nil
	if named then
		h.level_pinned = true
		set_level(h, named)
	elseif k.bot_level == "auto" then
		h.level_pinned = false
	end
	if typeof(k.bots) == "boolean" and k.bots ~= h.use_bots then
		h.use_bots = k.bots
		fill(h)
	end
end

-- New values for the knobs. Before any round has run they apply at once,
-- else when the next round begins. Fields left nil keep their value.
function PartyHost.tune(h: PartyHost, k: Knobs)
	-- These two apply at once: neither changes a round in play.
	if k.rounds_off ~= nil or k.away_seconds ~= nil then
		if k.rounds_off ~= nil then
			h.off = PartyHost.rounds_off(k.rounds_off)
		end
		if typeof(k.away_seconds) == "number" then
			PartyHost.AWAY_AFTER = if (k.away_seconds :: number) <= 0
				then 0
				else clamp("away_seconds", k.away_seconds) :: number
		end
		local rest = table.clone(k :: any)
		rest.rounds_off = nil
		rest.away_seconds = nil
		k = rest
	end
	if h.ticks == 0 then
		apply(h, k)
	else
		local pending = h.knobs or {}
		for name, v in k :: any do
			(pending :: any)[name] = v
		end
		h.knobs = pending
	end
end

-- What the funnel (src/sim/funnel.luau) sees of a seated player this tick;
-- nil for anyone not seated.
function PartyHost.look(h: PartyHost, id: number): Funnel.Look?
	local tug = h.scheme.tug(id)
	if tug == nil then
		return nil
	end
	local host: any = PartyHost.playing(h)
	local i = table.find(host.ids, id)
	local need = if h.mode == "Fetch" then 1 else 2
	local phase: "waiting" | "playing" | "scores" = if host.rest > 0
		then "scores"
		elseif #host.ids < need then "waiting"
		else "playing"
	return {
		round = h.mode :: string,
		key = `{h.mode}{host.seed}`,
		phase = phase,
		score = if i then math.floor(host.round.scores[i] or 0) else 0,
		tugging = tug ~= TugSim.Conv.CALM,
	}
end

-- The host of the round being played.
function PartyHost.playing(
	h: PartyHost
): TagHost.TagHost | FetchHost.FetchHost | TangleHost.TangleHost | FootballHost.FootballHost | LoopHost.LoopHost | WallHost.WallHost | TioHost.TioHost
	return if h.mode == "Tag"
		then h.tag
		elseif h.mode == "Tangle" then h.tangle
		elseif h.mode == "Football" then h.football
		elseif h.mode == "Loop" then h.loop
		elseif h.mode == "Wall" then h.wall
		elseif h.mode == "Tio" then h.tio
		else h.fetch
end

-- The rounds playable now: Fetch frenzy, the rest at two pairs (past Tag,
-- only where the server steps the plaça), less the rounds turned off.
local function playable(h: PartyHost): { string }
	local list = { "Fetch" }
	if #h.tag.ids < 2 then
		return list
	end
	for i = 2, #PartyHost.ORDER do
		local name = PartyHost.ORDER[i]
		if not h.off[name] and (name == "Tag" or h.scheme.tangle_where ~= nil) then
			table.insert(list, name)
		end
	end
	return list
end

-- The rotation: Fetch frenzy, then Tag, Tangle, Square football, The
-- loop, Pica paret and Tió de Nadal once two pairs play, skipping any
-- round that cannot be played or is turned off.
local function rotation(h: PartyHost): Mode
	local can = playable(h)
	local at = table.find(PartyHost.ORDER, h.mode) or 1
	for step = 1, #PartyHost.ORDER - 1 do
		local name = PartyHost.ORDER[(at + step - 1) % #PartyHost.ORDER + 1]
		if name == "Fetch" or table.find(can, name) then
			return name :: Mode
		end
	end
	return "Fetch"
end

-- Reads a list of rounds to leave out: their names as in Net's Round
-- attribute, separated by commas or spaces, in any case ("tio, Wall").
-- Unknown names are ignored, and Fetch frenzy is always on: it is the
-- round a lone player plays.
function PartyHost.rounds_off(text: unknown): { [string]: boolean }
	local off = {}
	if typeof(text) ~= "string" then
		return off
	end
	for word in string.gmatch(string.lower(text :: string), "[%a]+") do
		for i = 2, #PartyHost.ORDER do
			local name = PartyHost.ORDER[i]
			if string.lower(name) == word then
				off[name] = true
			end
		end
	end
	return off
end

-- The rounds this server plays, in rotation order, for How to play: a
-- locked round alone, else every round not turned off (Tangle and after
-- only where the server steps the plaça).
function PartyHost.on_list(h: PartyHost): { string }
	if h.locked and table.find(PartyHost.ORDER, h.locked) then
		return { h.locked :: string }
	end
	local list = {}
	for _, name in PartyHost.ORDER do
		local stepped = name == "Fetch" or name == "Tag" or h.scheme.tangle_where ~= nil
		if stepped and not h.off[name] then
			table.insert(list, name)
		end
	end
	return list
end

-- The rounds left out, in rotation order, for the server's log.
function PartyHost.off_list(h: PartyHost): { string }
	local list = {}
	for _, name in PartyHost.ORDER do
		if h.off[name] then
			table.insert(list, name)
		end
	end
	return list
end

-- The round after this one: the open vote's pick, if it can be played,
-- else the rotation's; a locked round plays on.
function PartyHost.next_mode(h: PartyHost): Mode
	if h.locked == h.mode then
		return h.mode
	end
	local pick = RoundVote.winner(h.vote)
	if pick and table.find(playable(h), pick) then
		return pick :: Mode
	end
	return rotation(h)
end

-- Person id votes for the scoreboard's option k (1 or 2).
function PartyHost.vote(h: PartyHost, id: number, k: unknown)
	if table.find(h.people, id) then
		RoundVote.cast(h.vote, id, k)
	end
end

local function barks(h: PartyHost)
	for _, id in h.scheme.take_barks() do
		if h.mode == "Tag" then
			for _, victim in TagHost.bark(h.tag, id, h.scheme.where) do
				h.scheme.stop_human(victim, TagRound.BARK_STOP)
			end
		elseif h.mode == "Tangle" then
			TangleHost.bark(h.tangle, id)
		elseif h.mode == "Tio" then
			TioHost.bark(h.tio, id, (h.scheme.world :: any)(), h.scheme.index :: any)
		elseif h.mode == "Wall" then
			-- Her human looks up from his phone and stands.
			if WallHost.bark(h.wall, id) then
				h.scheme.stop_human(id, WallRound.BARK_STOP)
			end
		elseif h.mode == "Loop" then
			-- "Come on!": the human's hurry rides in every snapshot, so each
			-- client's prediction keeps step, as a bark's stop does.
			LoopHost.bark(h.loop, id, (h.scheme.world :: any)(), h.scheme.index :: any)
		elseif h.mode == "Football" then
			FootballHost.bark(h.football, id, (h.scheme.world :: any)(), h.scheme.index :: any)
		else
			FetchHost.bark(h.fetch, id, h.scheme.fetch_where)
		end
	end
end

-- Steps the round being played; true when its scoreboard finishes.
local function step_round(h: PartyHost): boolean
	if h.mode == "Tag" then
		return TagHost.step(h.tag, h.scheme.where, SimClock.DT)
	elseif h.mode == "Tangle" then
		return TangleHost.step(h.tangle, h.scheme.tangle_where :: any, SimClock.DT)
	elseif h.mode == "Tio" then
		return TioHost.step(h.tio, (h.scheme.world :: any)(), h.scheme.index :: any, SimClock.DT)
	elseif h.mode == "Wall" then
		return WallHost.step(h.wall, (h.scheme.world :: any)(), h.scheme.index :: any, SimClock.DT)
	elseif h.mode == "Loop" then
		return LoopHost.step(h.loop, (h.scheme.world :: any)(), h.scheme.index :: any, SimClock.DT)
	elseif h.mode == "Football" then
		return FootballHost.step(
			h.football,
			(h.scheme.world :: any)(),
			h.scheme.index :: any,
			SimClock.DT
		)
	end
	return FetchHost.step(h.fetch, h.scheme.fetch_where, SimClock.DT)
end

local function message(h: PartyHost): string
	if h.mode == "Tag" then
		return "T" .. TagHost.message(h.tag)
	elseif h.mode == "Tangle" then
		return "K" .. TangleHost.message(h.tangle)
	elseif h.mode == "Football" then
		return "B" .. FootballHost.message(h.football)
	elseif h.mode == "Loop" then
		return "L" .. LoopHost.message(h.loop)
	elseif h.mode == "Wall" then
		return "P" .. WallHost.message(h.wall)
	elseif h.mode == "Tio" then
		return "N" .. TioHost.message(h.tio)
	end
	return "F" .. FetchHost.message(h.fetch)
end

-- One tick at SimClock.HZ. Returns the world message and the round message
-- when either is due (nil when not).
function PartyHost.step(h: PartyHost): (string?, string?)
	local world = h.scheme.world
	if world then
		-- Square football has every human walk its wide loop, and The loop
		-- every human the same way round, hurrying for a pull while the
		-- race runs; each client does the same when its messages say so.
		local w = world()
		SimWorld.walk(
			w,
			if h.mode == "Football"
				then FootballRound.PITCH
				elseif h.mode == "Loop" then LoopRound.COURSE
				else nil
		)
		-- Pica paret has each human walk a lane of his own.
		SimWorld.lanes(w, if h.mode == "Wall" then WallRound.LANES else nil)
		w.eager = if h.mode == "Loop" and LoopHost.running(h.loop) then LoopRound.EAGER else 0
	end
	bot_inputs(h)
	local out = h.scheme.step()
	barks(h)
	local playing: any = PartyHost.playing(h)
	local was_resting = playing.rest > 0
	local next_mode: Mode = PartyHost.next_mode(h)
	local rotated = step_round(h)
	if not was_resting and playing.rest > 0 then
		adapt(h, playing.ids, playing.round.scores)
		local away = {}
		for id in h.away_round do
			table.insert(away, id)
		end
		h.last_result = {
			ids = table.clone(playing.ids),
			scores = table.clone(playing.round.scores),
			away = away,
		}
		if h.locked ~= h.mode then
			RoundVote.start(h.vote, rotation(h), playable(h), h.mode)
		end
	end
	if rotated then
		RoundVote.close(h.vote)
		-- A new round: only those away now start it away.
		h.away_round = {}
		for id in h.pilots do
			h.away_round[id] = true
		end
	end
	if rotated and next_mode ~= h.mode then
		h.mode = next_mode
		if next_mode == "Fetch" then
			FetchHost.reset(h.fetch)
		elseif next_mode == "Tangle" then
			TangleHost.reset(h.tangle)
		elseif next_mode == "Football" then
			FootballHost.reset(h.football)
		elseif next_mode == "Loop" then
			LoopHost.reset(h.loop)
		elseif next_mode == "Wall" then
			WallHost.reset(h.wall)
		elseif next_mode == "Tio" then
			TioHost.reset(h.tio)
		end
	end
	if rotated and h.knobs then
		apply(h, h.knobs)
		h.knobs = nil
	end
	h.ticks += 1
	local round: string? = nil
	if h.ticks % PartyHost.ROUND_EVERY == 0 then
		round = message(h)
	end
	return out, round
end

return PartyHost
