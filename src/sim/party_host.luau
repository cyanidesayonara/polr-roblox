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
local BotWhirl = require("./bot_whirl")
local BotRoster = require("./bot_roster")
local BotWalks = require("./bot_walks")
local FetchHost = require("./fetch_host")
local FetchRound = require("./fetch_round")
local FootballHost = require("./football_host")
local FootballRound = require("./football_round")
local Funnel = require("./funnel")
local InputFrame = require("./input_frame")
local Layout = require("./layout")
local LoopHost = require("./loop_host")
local LoopRound = require("./loop_round")
local NetBServer = require("./net_b_server")
local NetServer = require("./net_server")
local RopeCross = require("./rope_cross")
local RopeObstacles = require("./rope_obstacles")
local RoundVote = require("./round_vote")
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
local WhirlSim = require("./whirl_sim")
local placa_doc = require("./layouts/grey_placa")

local PartyHost = {
	ROUND_EVERY = 12, -- ticks: the round's state 10 times a second
	-- How the plaça's humans walk, on the server and every client: round
	-- the loop, every second seat the other way, so pairs meet (item 12).
	OPTIONS = table.freeze({ loop_route = true, alternate = true }) :: SimWorld.Options,
}

-- What each scheme does with players, messages and ticks.
export type Scheme = {
	max_pairs: number,
	join: (id: number) -> boolean,
	leave: (id: number) -> (),
	receive: (id: number, msg: string) -> (),
	step: () -> string?, -- a message for everyone when one is due
	where: (id: number) -> TagHost.Where?, -- a player's pair, for Tag
	fetch_where: (id: number) -> FetchHost.Where?, -- a player's pair, for Fetch
	take_barks: () -> { number }, -- player ids who barked since the last tick
	stop_human: (id: number, seconds: number) -> (),
	tug: (id: number) -> number?, -- the pair's TugSim state, nil before it shows
	-- A player's pair for Tangle: only a scheme that steps the one true
	-- plaça knows whose leashes cross, so nil in scheme B.
	tangle_where: ((id: number) -> TangleHost.Where?)?,
	-- An input the server makes for a pair it steps; nil when it steps none.
	feed: ((id: number, f: InputFrame.InputFrame) -> ())?,
	world: (() -> SimWorld.SimWorld)?, -- the world it steps, if it steps one
	-- A player's pair in that world, 0 for none.
	index: ((id: number) -> number)?,
}

local function scheme_a(): Scheme
	local server = NetServer.new(Layout.from_doc(placa_doc), PartyHost.OPTIONS)
	local function index(id: number): number
		for i, slot in server.slots do
			if slot.id == id then
				return i
			end
		end
		return 0
	end
	return {
		max_pairs = NetServer.MAX_PAIRS,
		join = function(id)
			return NetServer.join(server, id)
		end,
		leave = function(id)
			NetServer.leave(server, id)
		end,
		receive = function(id, msg)
			NetServer.receive(server, id, msg)
		end,
		step = function()
			NetServer.step(server)
			if server.world.tick % NetServer.SNAPSHOT_EVERY == 0 then
				return NetServer.snapshot(server)
			end
			return nil
		end,
		where = function(id)
			local i = index(id)
			if i == 0 then
				return nil
			end
			local w = server.world
			return {
				dog = w.dogs[i].position,
				human = w.humans[i].position,
				rope = w.ropes[i].points,
			}
		end,
		fetch_where = function(id)
			local i = index(id)
			if i == 0 then
				return nil
			end
			local w = server.world
			return {
				dog = w.dogs[i].position,
				human = w.humans[i].position,
				planted = w.dogs[i].planted,
				whirling = w.whirls[i].state == WhirlSim.State.WHIRLING,
				flung = w.whirls[i].state == WhirlSim.State.FLUNG,
			}
		end,
		take_barks = function()
			return NetServer.take_barks(server)
		end,
		stop_human = function(id, seconds)
			NetServer.stop_human(server, id, seconds)
		end,
		tug = function(id)
			local i = index(id)
			return if i == 0 then nil else server.world.tugs[i].state
		end,
		tangle_where = function(id)
			local i = index(id)
			if i == 0 then
				return nil
			end
			local w = server.world
			return {
				dog = w.dogs[i].position,
				human = w.humans[i].position,
				rope = w.ropes[i].points,
				flung = w.whirls[i].state == WhirlSim.State.FLUNG,
				crossings = if w.cross then RopeCross.crossed_with(w.cross, #w.ropes, i) else 0,
			}
		end,
		feed = function(id, f)
			NetServer.feed(server, id, f)
		end,
		world = function()
			return server.world
		end,
		index = index,
	}
end

local function scheme_b(): Scheme
	local server = NetBServer.new(Layout.from_doc(placa_doc))
	local function pose_of(id: number)
		for _, seat in server.seats do
			if seat.id == id then
				return seat.pose
			end
		end
		return nil
	end
	return {
		max_pairs = NetBServer.MAX_PAIRS,
		join = function(id)
			return NetBServer.join(server, id)
		end,
		leave = function(id)
			NetBServer.leave(server, id)
		end,
		receive = function(id, msg)
			NetBServer.receive(server, id, msg)
		end,
		step = function()
			NetBServer.step(server)
			if server.tick % NetBServer.SEND_EVERY == 0 then
				return NetBServer.snapshot(server)
			end
			return nil
		end,
		where = function(id)
			local pose = pose_of(id)
			if pose == nil then
				return nil
			end
			return { dog = pose.dog, human = pose.human, rope = pose.rope }
		end,
		fetch_where = function(id)
			local pose = pose_of(id)
			if pose == nil then
				return nil
			end
			return {
				dog = pose.dog,
				human = pose.human,
				planted = pose.planted,
				whirling = pose.whirl_state == WhirlSim.State.WHIRLING,
				flung = pose.whirl_state == WhirlSim.State.FLUNG,
			}
		end,
		take_barks = function()
			return NetBServer.take_barks(server)
		end,
		stop_human = function(_id, _seconds) end,
		tug = function(id)
			local pose = pose_of(id)
			return if pose then pose.tug_state else nil
		end,
	}
end

export type Options = {
	-- Lock one round for testing: Net's Round attribute, "Tag", "Fetch",
	-- "Tangle", "Football", "Loop", "Wall" or "Tio".
	locked: string?,
	-- Bot pairs at all (default true): Net's Bots attribute.
	bots: boolean?,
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
})

export type Mode = "Tag" | "Fetch" | "Tangle" | "Football" | "Loop" | "Wall" | "Tio"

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
	use_bots: boolean,
	bots_alone: boolean,
	people: { number }, -- ids of seated persons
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
	local s = if scheme == "B" then scheme_b() else scheme_a()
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
		use_bots = o.bots ~= false,
		bots_alone = o.bots_alone == true,
		people = {},
		bots = {},
		brains = {},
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
	return false
end

function PartyHost.leave(h: PartyHost, id: number)
	local k = table.find(h.people, id)
	if not k then
		return
	end
	table.remove(h.people, k)
	unseat(h, id)
	fill(h)
end

function PartyHost.receive(h: PartyHost, id: number, msg: string)
	if table.find(h.people, id) then
		h.scheme.receive(id, msg)
	end
end

local function bot_inputs(h: PartyHost)
	local feed = h.scheme.feed
	if feed == nil then
		return
	end
	for _, id in h.bots do
		local b = h.brains[id]
		local f = if h.mode == "Tio"
			then BotWalks.tio(b, h.tio, id, (h.scheme.world :: any)(), h.scheme.index :: any)
			elseif h.mode == "Wall" then BotWalks.wall(
				b,
				h.wall,
				id,
				(h.scheme.world :: any)(),
				h.scheme.index :: any,
				SimClock.DT
			)
			elseif h.mode == "Loop" then BotWalks.loop(
				b,
				h.loop,
				id,
				(h.scheme.world :: any)(),
				h.scheme.index :: any
			)
			elseif h.mode == "Football" then BotBrain.football(
				b,
				h.football,
				id,
				(h.scheme.world :: any)(),
				h.scheme.index :: any,
				SimClock.DT
			)
			elseif h.mode == "Tangle" then BotBrain.tangle(
				b,
				h.tangle,
				id,
				h.scheme.tangle_where :: any,
				SimClock.DT
			)
			elseif h.mode == "Tag" then BotBrain.tag(
				b,
				h.tag,
				id,
				h.scheme.where,
				SimClock.DT,
				h.poles,
				h.scheme.fetch_where
			)
			else BotBrain.fetch(b, h.fetch, id, h.scheme.fetch_where, SimClock.DT, h.poles)
		feed(id, f)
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
-- only where the server steps the plaça).
local function playable(h: PartyHost): { string }
	if #h.tag.ids < 2 then
		return { "Fetch" }
	elseif h.scheme.tangle_where == nil then
		return { "Fetch", "Tag" }
	end
	return { "Fetch", "Tag", "Tangle", "Football", "Loop", "Wall", "Tio" }
end

-- The rotation: Fetch frenzy, then Tag, Tangle, Square football, The
-- loop, Pica paret and Tió de Nadal once two pairs play.
local function rotation(h: PartyHost): Mode
	local two = #h.tag.ids >= 2
	if h.mode == "Fetch" and two then
		return "Tag"
	elseif h.mode == "Tag" and two and h.scheme.tangle_where then
		return "Tangle"
	elseif h.mode == "Tangle" and two then
		return "Football"
	elseif h.mode == "Football" and two then
		return "Loop"
	elseif h.mode == "Loop" and two then
		return "Wall"
	elseif h.mode == "Wall" and two then
		return "Tio"
	end
	return "Fetch"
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
			-- "Come on!" needs the bark to reach the sim on both sides; for
			-- now a bark in The loop is only a bark.
			continue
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
		if h.locked ~= h.mode then
			RoundVote.start(h.vote, rotation(h), playable(h), h.mode)
		end
	end
	if rotated then
		RoundVote.close(h.vote)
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
