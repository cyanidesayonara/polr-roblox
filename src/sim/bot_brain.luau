--!strict
-- A bot dog (BACKLOG item 23): plays Tag and Fetch frenzy to win, from what
-- every player is shown (where the pairs are, who is it, where the
-- treasure lies). It sends the same inputs a player can (no sprint) and
-- thinks a few times a second, a little off aim, so a person can outplay
-- it; in Fetch frenzy it also dawdles after scoring and takes either of
-- the two best treasures, so a person who hurries just wins. It judges
-- what the leash lets it reach from where its human is headed, and gives
-- up a treasure it makes no headway toward. Built from the soak's monkeys (tests/lib/soak.luau). Pure Luau,
-- deterministic for a given seed.
local BotWhirl = require("./bot_whirl")
local DogSim = require("./dog_sim")
local FetchHost = require("./fetch_host")
local FetchRound = require("./fetch_round")
local FootballHost = require("./football_host")
local FootballRound = require("./football_round")
local InputFrame = require("./input_frame")
local LoopHost = require("./loop_host")
local LoopRound = require("./loop_round")
local SimWorld = require("./sim_world")
local TagHost = require("./tag_host")
local TagRound = require("./tag_round")
local TangleHost = require("./tangle_host")
local TugSim = require("./tug_sim")
local Vec = require("./vec")

local BotBrain = {
	THINK_MIN = 0.2, -- s between decisions
	THINK_MAX = 0.4,
	AIM_ERROR = 0.35, -- rad either side a decision may be off
	FLEE = 5.0, -- m: a dog not it runs from it this near
	-- m: a dog not it, with it this near but beyond FLEE, may whirl round a
	-- pole to fling away (BACKLOG item 33); it closing inside FLEE ends
	-- the whirl and she runs. Over four bots-only rounds, 8 m gave 38
	-- flings and 33 tags (36 without whirls); 12 m gave 47 and 29.
	WARY = 8.0,
	-- s ahead a dog who is it aims, at most: where her quarry is going.
	LEAD_MAX = 1.0,
	CHASE_AIM = 0.4, -- share of AIM_ERROR left when chasing
	-- Where a dog with nothing to do walks, beside her human.
	HEEL = vector.create(-1.2, 0, 0.8),
	-- m past which a buried treasure is a worse bet than a nearer one: the
	-- leash keeps a dog near her human.
	LEASH_REACH = 4.5,
	-- m of walk each meter past LEASH_REACH costs: past it the leash runs
	-- taut and her human stops or hauls her back.
	REACH_COST = 3.0,
	-- s ahead reach is judged from: her human walks on meanwhile.
	HUMAN_AHEAD = 2.0,
	STICK_PULL = 4.0, -- m of extra walk a 3-point stick is worth
	-- m from a buried treasure to plant and dig: just inside
	-- FetchRound.DIG_REACH, as a taut leash may not let her closer.
	DIG_AT = 0.9,
	BARK_AT = 0.9, -- share of TagRound.BARK_REACH to bark from
	-- Fetch frenzy handicaps, so a person who hurries just outscores a bot
	-- (Santtu's playtests: 26 to the top bot's 75 on PR 37, 49 to 25 with
	-- these at 1.5 to 3.5 s and 3 on PR 41). After scoring a bot trots at
	-- heel for a moment, and it takes either of the two best treasures.
	FETCH_PAUSE_MIN = 0.5, -- s
	FETCH_PAUSE_MAX = 1.5,
	FETCH_CHOICES = 2,
	-- A dog straining at the leash for a treasure her human walks away
	-- from gives it up when she has not come STUCK_GAIN m closer in
	-- STUCK_TIME, and leaves it be for SHUN_TIME.
	STUCK_TIME = 1.5, -- s
	STUCK_GAIN = 0.5, -- m
	SHUN_TIME = 5.0, -- s
	-- Tangle: a dog crosses another pair's leash by running CUT m past its
	-- middle, away from her own human, and gives up a leash she has not
	-- crossed in CUT_TIME for another.
	CUT = 1.5, -- m
	CUT_TIME = 6.0, -- s
	-- Leashes a bot weaves through before she holds her knot, by level.
	WEAVE = { easy = 1, normal = 2, hard = 3 },
	-- Square football: the dog of a team nearest the ball goes for it; she
	-- lines up BEHIND m past the ball's far side from the goal she attacks,
	-- comes round it SIDE m wide when she is on the wrong side, and runs
	-- through it; lined up within LINED of the goal's bearing (a cosine),
	-- she barks to kick. The others keep GUARD of the way from their own
	-- goal to the ball.
	BEHIND = 0.5, -- m
	SIDE = 1.6, -- m
	LINED = 0.8,
	GUARD = 0.35,
	-- The loop: a dog runs TOW m down the course ahead of her human, by
	-- level: the leash a little past its rest, a steady pull just short
	-- of trying his patience (LoopRound). Stopped for the conversation,
	-- she comes back EASE m to let him walk on.
	TOW = { easy = 5.9, normal = 6.15, hard = 6.4 },
	EASE = 3.5,
}

-- How hard a bot plays (BACKLOG item 34): its handicaps. "normal" is the
-- module's own values above, as Santtu approved them on PR 41.
export type Level = {
	think_min: number, -- s between decisions
	think_max: number,
	aim_error: number, -- rad
	chase_aim: number, -- share of aim_error left when chasing
	pause_min: number, -- s at heel after scoring in Fetch frenzy
	pause_max: number,
	choices: number, -- of the best treasures, the one it takes
}

export type Brain = {
	rng: number,
	left: number, -- s until the next decision
	frame: InputFrame.InputFrame,
	aim: number, -- rad this decision is off by
	target: number, -- the treasure being fetched, or 0
	-- Where each pair's dog was at the last decision, by player id, and
	-- when: how fast she is going.
	seen: { [number]: vector },
	seen_at: number,
	clock: number, -- s this brain has run
	-- No Fetch handicaps: the tests' stand-in for a person who hurries.
	sharp: boolean,
	level: Level?, -- nil plays at the module's own values, "normal"
	carried: boolean, -- carrying a treasure at the last Fetch decision
	idle_until: number, -- clock at which a pause after scoring ends
	-- The target's distance and the clock at the last real progress.
	best_d: number,
	best_at: number,
	shun: { [number]: number }, -- treasure id: clock until it is left be
	-- Her human at the last Fetch decision, and the clock then.
	human_was: vector?,
	human_at: number,
	human_v: vector, -- m/s her human was walking at
	whirl: BotWhirl.Plan, -- a whirl round a pole under way (BotWhirl)
	-- Tangle: the player whose leash she is crossing, since when, and how
	-- many leashes she had crossed then.
	mark: number,
	mark_at: number,
	crossed: number,
}

export type At = { dog: vector, human: vector }

function BotBrain.new(seed: number, sharp: boolean?): Brain
	return {
		rng = math.abs(math.floor(seed)) % 4294967296,
		left = 0,
		frame = InputFrame.IDLE,
		aim = 0,
		target = 0,
		seen = {},
		seen_at = 0,
		clock = 0,
		sharp = sharp == true,
		level = nil,
		carried = false,
		idle_until = 0,
		best_d = math.huge,
		best_at = 0,
		shun = {},
		human_was = nil,
		human_at = 0,
		human_v = vector.zero,
		whirl = BotWhirl.new(),
		mark = 0,
		mark_at = 0,
		crossed = 0,
	}
end

-- The soak's 32-bit generator.
local function next_u(b: Brain): number
	b.rng = (b.rng * 1664525 + 1013904223) % 4294967296
	return b.rng / 4294967296
end

-- Toward goal from p, turned by the decision's aim error; slows inside a
-- meter so the dog does not overshoot.
local function toward(b: Brain, p: vector, goal: vector, buttons: number?): InputFrame.InputFrame
	local dx, dz = goal.x - p.x, goal.z - p.z
	local l = math.sqrt(dx * dx + dz * dz)
	if l < 0.15 then
		return InputFrame.make(0, 0, buttons)
	end
	local s = math.min(1, l) / l
	local c, n = math.cos(b.aim), math.sin(b.aim)
	return InputFrame.make((dx * c - dz * n) * s, (dx * n + dz * c) * s, buttons)
end

local function heel(b: Brain, me: At): InputFrame.InputFrame
	return toward(b, me.dog, me.human + BotBrain.HEEL)
end

-- The levels a server steps its bots through, easiest first.
BotBrain.LEVEL_NAMES = { "easy", "normal", "hard" }
BotBrain.LEVELS = {
	-- PR 41's first tuning, which Santtu found too easy, and slower and
	-- wider of the mark.
	easy = {
		think_min = 0.3,
		think_max = 0.6,
		aim_error = 0.5,
		chase_aim = 0.6,
		pause_min = 1.5,
		pause_max = 3.5,
		choices = 3,
	} :: Level,
	hard = {
		think_min = 0.15,
		think_max = 0.3,
		aim_error = 0.25,
		chase_aim = 0.3,
		pause_min = 0.2,
		pause_max = 0.8,
		choices = 1,
	} :: Level,
}

-- The handicaps brain b plays with now.
function BotBrain.level_of(b: Brain): Level
	return b.level
		or {
			think_min = BotBrain.THINK_MIN,
			think_max = BotBrain.THINK_MAX,
			aim_error = BotBrain.AIM_ERROR,
			chase_aim = BotBrain.CHASE_AIM,
			pause_min = BotBrain.FETCH_PAUSE_MIN,
			pause_max = BotBrain.FETCH_PAUSE_MAX,
			choices = BotBrain.FETCH_CHOICES,
		}
end

-- Sets brain b's level by name; "normal" or an unknown name plays at the
-- module's own values.
function BotBrain.set_level(b: Brain, name: string)
	b.level = BotBrain.LEVELS[name]
end

-- Whether a new decision is due this tick; counts the clock down.
local function due(b: Brain, dt: number): boolean
	b.clock += dt
	b.left -= dt
	if b.left > 0 then
		return false
	end
	local l = BotBrain.level_of(b)
	b.left = l.think_min + (l.think_max - l.think_min) * next_u(b)
	b.aim = (next_u(b) * 2 - 1) * l.aim_error
	return true
end

-- A bark lasts one tick: the frame held between decisions never barks.
local function hold(b: Brain, f: InputFrame.InputFrame): InputFrame.InputFrame
	b.frame = InputFrame.make(f.x, f.z, bit32.band(f.buttons, bit32.bnot(InputFrame.BARK)))
	return f
end

-- Where pair j's dog is headed LEAD seconds on, from how she moved since
-- the last decision.
local function lead(b: Brain, id: number, now: vector, d: number): vector
	local was: vector? = b.seen[id]
	local span = b.clock - b.seen_at
	if was == nil or span <= 0 then
		return now
	end
	local v = (now - was) / span
	local t = math.min(BotBrain.LEAD_MAX, d / DogSim.SPEED)
	return now + Vec.flat(v) * t
end

local function remember(b: Brain, ids: { number }, at: { At })
	table.clear(b.seen)
	for j, id in ids do
		b.seen[id] = at[j].dog
	end
	b.seen_at = b.clock
end

local function tag_think(
	b: Brain,
	h: TagHost.TagHost,
	i: number,
	at: { At },
	poles: { BotWhirl.Pole }
): InputFrame.InputFrame
	local r = h.round
	local me = at[i]
	if h.rest > 0 or #h.ids < 2 or r.it == 0 then
		return heel(b, me)
	end
	if r.it == i then
		local best, best_d = 0, math.huge
		for j, o in at do
			if j ~= i and r.safe[j] <= 0 then
				local d = Vec.flat_distance(me.dog, o.dog)
				if d < best_d then
					best, best_d = j, d
				end
			end
		end
		if best == 0 then
			return heel(b, me)
		end
		local bark = 0
		if r.bark_cooldown <= 0 then
			for j, o in at do
				local reach = TagRound.BARK_REACH * BotBrain.BARK_AT
				if j ~= i and Vec.flat_distance(me.dog, o.human) <= reach then
					bark = InputFrame.BARK
					break
				end
			end
		end
		b.aim *= BotBrain.level_of(b).chase_aim
		return toward(b, me.dog, lead(b, h.ids[best], at[best].dog, best_d), bark)
	end
	local it = at[r.it]
	local d = if it then Vec.flat_distance(me.dog, it.dog) else math.huge
	if d < BotBrain.FLEE then
		return toward(b, me.dog, me.dog + (me.dog - (it :: At).dog))
	end
	if
		d < BotBrain.WARY and BotWhirl.start(b.whirl, poles, me.dog, b.clock, next_u(b), next_u(b))
	then
		local f = BotWhirl.step(
			b.whirl,
			{ dog = me.dog, human = me.human, whirling = false, flung = false },
			b.clock
		)
		if f then
			return f
		end
	end
	return heel(b, me)
end

local function find_item(r: FetchRound.FetchRound, id: number): FetchRound.Item?
	for _, it in r.items do
		if it.id == id then
			return it
		end
	end
	return nil
end

-- What a dog with her mouth empty goes for: near her, near her human,
-- sticks first when they are not much farther.
-- One of the `choices` cheapest free treasures to fetch, at random, or 0.
local function pick(b: Brain, r: FetchRound.FetchRound, me: At, choices: number): number
	local costs = {}
	local human = me.human + b.human_v * BotBrain.HUMAN_AHEAD
	for _, it in r.items do
		if it.carrier == 0 and (b.shun[it.id] or 0) <= b.clock then
			local cost = Vec.flat_distance(me.dog, it.position)
				+ math.max(0, Vec.flat_distance(human, it.position) - BotBrain.LEASH_REACH)
					* BotBrain.REACH_COST
			if it.kind == "stick" then
				cost -= BotBrain.STICK_PULL
			end
			table.insert(costs, { id = it.id, cost = cost })
		end
	end
	if #costs == 0 then
		return 0
	end
	table.sort(costs, function(x, y)
		return x.cost < y.cost or (x.cost == y.cost and x.id < y.id)
	end)
	local n = math.min(choices, #costs)
	return costs[math.min(n, 1 + math.floor(next_u(b) * n))].id
end

local function fetch_think(
	b: Brain,
	h: FetchHost.FetchHost,
	i: number,
	at: { At },
	poles: { BotWhirl.Pole }
): InputFrame.InputFrame
	local r = h.round
	local me = at[i]
	local was = b.human_was
	if was ~= nil and b.clock - b.human_at >= 0.1 then
		b.human_v = (me.human - was) / (b.clock - b.human_at)
		b.human_v = vector.create(b.human_v.x, 0, b.human_v.z)
	end
	if was == nil or b.clock - b.human_at >= 0.1 then
		b.human_was, b.human_at = me.human, b.clock
	end
	if h.rest > 0 or r.over then
		b.target = 0
		return heel(b, me)
	end
	if (r.carrying[i] or 0) ~= 0 then
		b.target = 0
		b.carried = true
		return toward(b, me.dog, me.human)
	end
	if b.carried and not b.sharp then
		local l = BotBrain.level_of(b)
		b.idle_until = b.clock + l.pause_min + (l.pause_max - l.pause_min) * next_u(b)
	end
	b.carried = false
	if b.clock < b.idle_until then
		return heel(b, me)
	end
	local target = find_item(r, b.target)
	if target ~= nil and target.carrier == 0 then
		local d = Vec.flat_distance(me.dog, target.position)
		if d < b.best_d - BotBrain.STUCK_GAIN then
			b.best_d, b.best_at = d, b.clock
		elseif d > BotBrain.DIG_AT and b.clock - b.best_at > BotBrain.STUCK_TIME then
			b.shun[target.id] = b.clock + BotBrain.SHUN_TIME
			target = nil
		end
	end
	if target == nil or target.carrier ~= 0 then
		b.target = pick(b, r, me, if b.sharp then 1 else BotBrain.level_of(b).choices)
		target = find_item(r, b.target)
		b.best_d, b.best_at = math.huge, b.clock
	end
	if target == nil then
		return heel(b, me)
	end
	if target.buried and Vec.flat_distance(me.dog, target.position) <= BotBrain.DIG_AT then
		return InputFrame.make(0, 0, InputFrame.PLANT)
	end
	local headed = me.human + b.human_v * BotBrain.HUMAN_AHEAD
	if
		BotWhirl.consider(
			b.whirl,
			poles,
			me.dog,
			headed,
			target.position,
			b.clock,
			next_u(b),
			next_u(b)
		)
	then
		b.best_d, b.best_at = math.huge, b.clock + BotWhirl.GIVE_UP
		local f = BotWhirl.step(
			b.whirl,
			{ dog = me.dog, human = me.human, whirling = false, flung = false },
			b.clock
		)
		if f then
			return f
		end
	end
	return toward(b, me.dog, target.position)
end

-- Where every pair of the host is, by its index there; nil when a pair has
-- not shown yet (it then stands nowhere, as the hosts do).
local function sight(ids: { number }, where: (id: number) -> At?): { At }
	local at = {}
	for j, id in ids do
		at[j] = where(id) or { dog = TagHost.NOWHERE, human = TagHost.NOWHERE }
	end
	return at
end

-- Bot id's input for this tick of Tag. A whirl steers round its pole every
-- tick, and ends when the round does, she becomes it, or it closes inside
-- FLEE; own, her pair's whirl state, and poles let her whirl.
function BotBrain.tag(
	b: Brain,
	h: TagHost.TagHost,
	id: number,
	where: (id: number) -> At?,
	dt: number,
	poles: { BotWhirl.Pole }?,
	own: ((id: number) -> BotWhirl.Sight?)?
): InputFrame.InputFrame
	local i = table.find(h.ids, id)
	if not i then
		return b.frame
	end
	local think = due(b, dt)
	if b.whirl.pole ~= nil then
		local r = h.round
		local mine, its = where(id), if r.it ~= 0 then where(h.ids[r.it]) else nil
		local close = mine == nil
			or its == nil
			or Vec.flat_distance(mine.dog, its.dog) < BotBrain.FLEE
		local me = if own then own(id) else nil
		if h.rest > 0 or r.it == i or close or me == nil then
			BotWhirl.stop(b.whirl, b.clock)
		else
			local f = BotWhirl.step(b.whirl, me, b.clock)
			if f then
				return hold(b, f)
			end
		end
		think = true
	end
	if not think then
		return b.frame
	end
	local at = sight(h.ids, where)
	local f = tag_think(b, h, i, at, if own then poles or {} else {})
	remember(b, h.ids, at)
	return hold(b, f)
end

-- Bot id's input for this tick of Fetch frenzy. A dig holds Plant every
-- tick, and a whirl steers round its pole every tick, so both are decided
-- every tick; moving waits for the next decision. poles, the plaça's
-- lampposts, lets her whirl.
function BotBrain.fetch(
	b: Brain,
	h: FetchHost.FetchHost,
	id: number,
	where: (id: number) -> FetchHost.Where?,
	dt: number,
	poles: { BotWhirl.Pole }?
): InputFrame.InputFrame
	local i = table.find(h.ids, id)
	if not i then
		return b.frame
	end
	local think = due(b, dt)
	if b.whirl.pole ~= nil then
		local me = where(id)
		local f = if me then BotWhirl.step(b.whirl, me, b.clock) else nil
		if f then
			return hold(b, f)
		end
		think = true
	end
	if not think and not InputFrame.held(b.frame, InputFrame.PLANT) then
		return b.frame
	end
	return hold(b, fetch_think(b, h, i, sight(h.ids, where), poles or {}))
end

-- The middle of a leash.
local function middle(rope: { vector }): vector
	return rope[(#rope + 1) // 2] or rope[1]
end

-- Tangle: weave through the nearest leash not yet crossed, then the next,
-- up to her level's WEAVE; there she holds her knot, planted.
local function tangle_think(
	b: Brain,
	h: TangleHost.TangleHost,
	id: number,
	where: (id: number) -> TangleHost.Where?
): InputFrame.InputFrame
	local me = where(id)
	if me == nil then
		return b.frame
	end
	if h.rest > 0 or #h.ids < 2 or h.round.over then
		b.mark = 0
		return heel(b, me)
	end
	local level = if b.level == BotBrain.LEVELS.easy
		then "easy"
		elseif b.level == BotBrain.LEVELS.hard then "hard"
		else "normal"
	if me.crossings >= BotBrain.WEAVE[level] then
		b.mark, b.crossed = 0, me.crossings
		return InputFrame.make(0, 0, InputFrame.PLANT)
	end
	if me.crossings > b.crossed or b.clock - b.mark_at > BotBrain.CUT_TIME then
		-- Crossed the mark (or gave it up): on to another leash.
		local was = b.mark
		b.mark = 0
		local best = math.huge
		for _, other in h.ids do
			local o = if other ~= id and other ~= was then where(other) else nil
			if o then
				local d = Vec.flat_distance(me.human, middle(o.rope))
				if d < best then
					b.mark, best = other, d
				end
			end
		end
		b.mark_at = b.clock
	end
	b.crossed = me.crossings
	local o = if b.mark ~= 0 then where(b.mark) else nil
	if o == nil then
		return heel(b, me)
	end
	local m = middle(o.rope)
	local away = Vec.flat(m - me.human)
	local l = vector.magnitude(away)
	local goal = if l > 0.01 then m + away / l * BotBrain.CUT else m
	return toward(b, me.dog, goal)
end

-- Square football: the nearest of her team goes round behind the ball and
-- drives it at the other goal, kicking when lined up; the rest guard.
local function football_think(
	b: Brain,
	h: FootballHost.FootballHost,
	id: number,
	w: SimWorld.SimWorld,
	index: (id: number) -> number
): InputFrame.InputFrame
	local k = index(id)
	local dog, human = w.dogs[k], w.humans[k]
	if dog == nil or human == nil then
		return b.frame
	end
	local me: At = { dog = dog.position, human = human.position }
	local r = h.round
	if h.rest > 0 or #h.ids < 2 or r.over or r.cheer > 0 then
		return heel(b, me)
	end
	local team = FootballHost.team(h, id)
	local ball = h.ball.position
	-- Whether a teammate's dog is nearer the ball: then she guards.
	local mine = Vec.flat_distance(me.dog, ball)
	for i, other in h.ids do
		if other ~= id and r.teams[i] == team then
			local o = w.dogs[index(other)]
			if o and Vec.flat_distance(o.position, ball) < mine then
				local own = FootballRound.own_goal(team)
				return toward(b, me.dog, own + (Vec.flat(ball - own)) * BotBrain.GUARD)
			end
		end
	end
	local to_goal = Vec.flat(FootballRound.target(team) - ball)
	local l = vector.magnitude(to_goal)
	local dir = if l > 0.01 then to_goal / l else vector.create(0, 0, if team == 1 then 1 else -1)
	local off = Vec.flat(me.dog - ball)
	local reach = FootballRound.BALL_RADIUS + DogSim.RADIUS
	if vector.dot(off, dir) > -reach * 0.5 then
		-- On the goal's side of the ball: round it, on the side she is on.
		local side = vector.create(-dir.z, 0, dir.x)
		if vector.dot(off, side) < 0 then
			side = -side
		end
		return toward(b, me.dog, ball + side * BotBrain.SIDE - dir * BotBrain.BEHIND)
	end
	local spot = ball - dir * (reach + BotBrain.BEHIND)
	local lined = vector.dot(Vec.normalized(Vec.flat(ball - me.dog)), dir)
	if Vec.flat_distance(me.dog, spot) > BotBrain.BEHIND * 2 and lined < BotBrain.LINED then
		return toward(b, me.dog, spot)
	end
	local facing = Vec.flat(dog.facing)
	local kick = mine < reach + 0.8
		and vector.magnitude(facing) > 0
		and vector.dot(Vec.normalized(facing), dir) > BotBrain.LINED
	return toward(b, me.dog, ball + dir * 2, if kick then InputFrame.BARK else nil)
end

-- Bot id's input for this tick of Square football: w is the world the
-- server steps, index a player's pair in it.
function BotBrain.football(
	b: Brain,
	h: FootballHost.FootballHost,
	id: number,
	w: SimWorld.SimWorld,
	index: (id: number) -> number,
	dt: number
): InputFrame.InputFrame
	if not table.find(h.ids, id) or not due(b, dt) then
		return b.frame
	end
	return hold(b, football_think(b, h, id, w, index))
end

-- The loop: the course TOW m on from her human; back to EASE while he
-- stops to have a word about the pulling.
local function loop_think(b: Brain, w: SimWorld.SimWorld, k: number): InputFrame.InputFrame
	local dog, human, tug = w.dogs[k], w.humans[k], w.tugs[k]
	if not dog or not human or not tug then
		return InputFrame.IDLE
	end
	local level = if b.level == BotBrain.LEVELS.easy
		then "easy"
		elseif b.level == BotBrain.LEVELS.hard then "hard"
		else "normal"
	local ahead = if tug.state == TugSim.Conv.CALM or tug.state == TugSim.Conv.GRACE
		then BotBrain.TOW[level]
		else BotBrain.EASE
	local goal = LoopRound.point(LoopRound.at(human.position) + ahead)
	return toward(b, dog.position, goal)
end

-- Bot id's input for this tick of The loop: she tows her human round.
function BotBrain.loop(
	b: Brain,
	h: LoopHost.LoopHost,
	id: number,
	w: SimWorld.SimWorld,
	index: (id: number) -> number
): InputFrame.InputFrame
	if not table.find(h.ids, id) then
		return InputFrame.IDLE
	end
	-- She steers every tick, unaimed: holding a pull is a feel for the
	-- leash, not a decision.
	b.aim = 0
	return loop_think(b, w, index(id))
end

-- Bot id's input for this tick of Tangle; where, the server's tangle_where.
function BotBrain.tangle(
	b: Brain,
	h: TangleHost.TangleHost,
	id: number,
	where: (id: number) -> TangleHost.Where?,
	dt: number
): InputFrame.InputFrame
	if not table.find(h.ids, id) or not due(b, dt) then
		return b.frame
	end
	return hold(b, tangle_think(b, h, id, where))
end

return BotBrain
