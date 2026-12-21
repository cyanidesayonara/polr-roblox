--!strict
-- The whole simulation: pure data stepped at a fixed rate. Every pair, the
-- layout's solids and what the rope sees of them. Presentation reads it;
-- nothing writes to it but step with the tick's inputs. Ported from PoLR 2
-- sim/sim_world.gd at its leash-on-leash-free commit, without pigeons or
-- the crowd RNG, which nothing here uses yet. Pair i is 1-based.
local DogSim = require("./dog_sim")
local HumanSim = require("./human_sim")
local InputFrame = require("./input_frame")
local Layout = require("./layout")
local RopeCross = require("./rope_cross")
local RopeEnds = require("./rope_ends")
local RopeLift = require("./rope_lift")
local RopeObstacles = require("./rope_obstacles")
local RopePoints = require("./rope_points")
local RopeSim = require("./rope_sim")
local SimClock = require("./sim_clock")
local Solid = require("./solid")
local SolidGrid = require("./solid_grid")
local T = require("./rope_tuning")
local TugSim = require("./tug_sim")
local Vec = require("./vec")
local WhirlSim = require("./whirl_sim")

export type SimWorld = {
	tick: number,
	dogs: { DogSim.Dog },
	humans: { HumanSim.Human },
	-- One per human: ropes[i] joins dogs[i] to humans[i].
	ropes: { RopeSim.Rope },
	cross: RopeCross.RopeCross?,
	tugs: { TugSim.Tug },
	whirls: { WhirlSim.Whirl },
	solids: { Solid.Solid },
	rope_obstacles: RopeObstacles.RopeObstacles,
	solid_grid: SolidGrid.SolidGrid,
	-- Upright body cylinders for rope clearance: dogs first, then humans,
	-- then guests.
	bodies: { RopePoints.Body },
	-- Bodies of pairs this world does not step (another player's pair in
	-- networking scheme B), set from outside before each step.
	guests: { RopePoints.Body },
	-- A loop every human walks in place of their own (SimWorld.walk), or
	-- nil while they walk their seat's.
	walk: { vector }?,
	-- A lane each (SimWorld.lanes), or nil.
	lanes: { { vector } }?,
	-- How much faster a human steps out for a leash pulling him on, at
	-- most (SimWorld.pace); 0 outside The loop. Set on server and client
	-- alike, as walk is.
	eager: number,
}

local SimWorld = {
	-- Each pair after the first starts this far from the layout's spawns.
	PAIR_OFFSET = vector.create(1.5, 0, 0),
	-- A dog whose cap move a solid takes back past this share loses her
	-- speed: circling the bollard her leash winds on, she would wind it past
	-- its cap.
	CAP_HOLD_KEPT = 0.5,
	-- A cap move shorter than this can say nothing of a solid: 50 m out a
	-- single-precision position keeps about 4 micrometers, so a move of one
	-- rounds away and reads as taken back whole.
	CAP_HOLD_MIN = 0.001, -- m
	-- The most the stretch cap moves one body in a tick (24 m/s) while the
	-- leash touches a solid, and the dog while she whirls: what is left
	-- waits for the next tick. On a leash wound on a solid the cap asked
	-- for up to 0.8 m a tick, the solid pushed the body back, and it shook;
	-- a whirling dog took up to 0.32 m (BACKLOG item 30). At 0.12 m the
	-- leash ran past its cap longer than the soak allows; a free leash and
	-- a whirling human keep the whole move, as the goldens rest on it.
	CAP_STEP = 0.2, -- m
	-- m the cap moves a whirling human a tick while her leash is held by a
	-- solid or another leash: unlimited, it swung her 0.76 m round a bench
	-- in one tick (BACKLOG item 30). The orbit makes up the rest next tick.
	WHIRL_HELD_STEP = 0.35,
	-- A human steps out all he will (eager) at this share of the tension
	-- that tries his patience (SimWorld.pace).
	EAGER_FULL = 0.5,
}

export type Options = {
	-- Humans walk the route round and round instead of stopping at its end.
	loop_route: boolean?,
	-- On a looping route, every second seat walks it the other way, so the
	-- pairs meet twice a lap instead of following each other round.
	alternate: boolean?,
	-- The seat of the first pair (default 1): a world of one pair can sit
	-- where that player's pair sits in everyone else's.
	seat: number?,
	-- Each pair's seat, when pairs are not seated in order: a server whose
	-- pairs come and go keeps each pair's seat, and so its route.
	seats: { number }?,
}

-- Without a layout the dogs stand at the origin on an empty plane and there
-- are no humans. With one, each pair starts at the spawn_dog and
-- spawn_human anchors and the human wants the route_* anchors. On a looping
-- route the pairs are seated round it instead: pair i starts at corner i
-- (the dog where spawn_dog sits from spawn_human) and walks on from there
-- (back the other way at even seats, with alternate); past one pair a
-- corner, PAIR_OFFSET apart.
function SimWorld.new(players: number, layout: Layout.Layout?, options: Options?): SimWorld
	local w: SimWorld = {
		tick = 0,
		dogs = {},
		humans = {},
		ropes = {},
		cross = nil,
		tugs = {},
		whirls = {},
		solids = {},
		rope_obstacles = RopeObstacles.from_solids({}),
		solid_grid = SolidGrid.new({}),
		bodies = {},
		guests = {},
		walk = nil,
		lanes = nil,
		eager = 0,
	}
	for _ = 1, players do
		table.insert(w.dogs, DogSim.new())
	end
	if layout == nil then
		return w
	end
	w.solids = layout.solids
	w.rope_obstacles = RopeObstacles.from_solids(w.solids)
	w.solid_grid = SolidGrid.new(w.solids)
	local route = Layout.route(layout, "route")
	local spawn_human = Layout.anchor(layout, "spawn_human")
	local heel = Layout.anchor(layout, "spawn_dog") - spawn_human
	local loop = options ~= nil and options.loop_route == true and #route > 0
	local seat0 = (options and options.seat or 1) - 1
	for i = 1, players do
		local h = HumanSim.new()
		local seat = if options
				and options.seats
				and options.seats[i]
			then options.seats[i]
			else seat0 + i
		local at = spawn_human + SimWorld.PAIR_OFFSET * (seat - 1)
		local first = 1
		if loop then
			first = (seat - 1) % #route + 1
			at = route[first] + SimWorld.PAIR_OFFSET * ((seat - 1) // #route)
		end
		local off = at - (if loop then route[first] else spawn_human)
		local wanted = {}
		local dir = if loop and options and options.alternate and seat % 2 == 0 then -1 else 1
		for k = 0, #route - 1 do
			table.insert(wanted, route[(first - 1 + dir * k) % #route + 1] + off)
		end
		w.dogs[i].position = at + heel
		HumanSim.start(h, at, wanted, loop)
		table.insert(w.humans, h)
		HumanSim.fit_hand(h, w.rope_obstacles)
		local rope = RopeSim.new()
		RopeSim.reset(rope, DogSim.collar(w.dogs[i]), HumanSim.hand(h))
		table.insert(w.ropes, rope)
		table.insert(w.tugs, TugSim.new())
		table.insert(w.whirls, WhirlSim.new())
	end
	if #w.ropes >= 2 then
		w.cross = RopeCross.new(#w.ropes)
	end
	return w
end

-- Sends each human on route_of(i), or back to their own route where
-- route_of is nil or gives nil; heading for the start of it with
-- from_start, else for its corner nearest them.
local function send(w: SimWorld, route_of: ((i: number) -> { vector }?)?, from_start: boolean)
	for i, h in w.humans do
		local route = if route_of then route_of(i) else nil
		if route then
			h.home = h.home or h.route
			h.route = route
		elseif h.home then
			h.route = h.home :: { vector }
			h.home = nil
		end
		local best, nearest = math.huge, 1
		for k, p in h.route do
			local d = Vec.flat_distance(h.position, p)
			if d < best then
				best, nearest = d, k
			end
		end
		h.next = if from_start and route then 1 else nearest
		h.loop = true
		h.arrived = #h.route == 0
	end
end

-- Every human walks the loop points round instead of their seat's own
-- route, from its corner nearest them; nil sends each back to their own,
-- likewise. The server and each client call it when a round wants it, so
-- the route never travels: a snapshot names only the corner a human heads
-- for, an index into the same list on both. Calling it again with the
-- same list does nothing.
function SimWorld.walk(w: SimWorld, points: { vector }?)
	if w.walk == points then
		return
	end
	w.walk = points
	send(
		w,
		if points
			then function()
				return points
			end
			else nil,
		false
	)
end

-- Like walk, but pair i walks lanes[(i - 1) % #lanes + 1] back and forth
-- from its first point: a lane of its own. A round uses walk or lanes,
-- never both at once.
function SimWorld.lanes(w: SimWorld, lanes: { { vector } }?)
	if w.lanes == lanes then
		return
	end
	w.lanes = lanes
	send(
		w,
		if lanes
			then function(i: number)
				return lanes[(i - 1) % #lanes + 1]
			end
			else nil,
		true
	)
end

local function fill_bodies(w: SimWorld)
	table.clear(w.bodies)
	for _, d in w.dogs do
		local p = d.position
		table.insert(w.bodies, { x = p.x, y = p.y + DogSim.HEIGHT, z = p.z, w = T.DOG_BODY_RADIUS })
	end
	for _, h in w.humans do
		local p = h.position
		table.insert(
			w.bodies,
			{ x = p.x, y = p.y + HumanSim.HEIGHT, z = p.z, w = T.HUMAN_BODY_RADIUS }
		)
	end
	for _, g in w.guests do
		table.insert(w.bodies, g)
	end
end

-- The bodies of a dog and a human at these feet, as guests take them.
function SimWorld.guest_bodies(dog_at: vector, human_at: vector, into: { RopePoints.Body })
	table.insert(
		into,
		{ x = dog_at.x, y = dog_at.y + DogSim.HEIGHT, z = dog_at.z, w = T.DOG_BODY_RADIUS }
	)
	table.insert(into, {
		x = human_at.x,
		y = human_at.y + HumanSim.HEIGHT,
		z = human_at.z,
		w = T.HUMAN_BODY_RADIUS,
	})
end

-- Moves one body (the dog or the human) by move, at most step long (no
-- limit by default), collides it, and returns how much of by the move
-- still takes off the rope after the collision, and how long the move was.
function SimWorld.cap_body(
	w: SimWorld,
	dog: DogSim.Dog?,
	human: HumanSim.Human?,
	move: vector,
	by: number,
	step: number?
): (number, number)
	local most = step or math.huge
	local m2 = vector.dot(move, move)
	if m2 < 1e-12 or most <= 0 then
		return 0, 0
	end
	local clipped = m2 > most * most
	if clipped then
		local scale = most / math.sqrt(m2)
		move *= scale
		by *= scale
		m2 = most * most
	end
	local before: vector, after: vector
	if dog then
		before = dog.position
		dog.position = before + move
		DogSim.collide(dog, w.solid_grid)
		after = dog.position
	else
		local h = human :: HumanSim.Human
		before = h.position
		h.position = before + move
		HumanSim.collide(h, w.solid_grid)
		after = h.position
	end
	local moved = vector.create(after.x - before.x, 0, after.z - before.z)
	local kept = math.clamp(vector.dot(moved, move) / m2, 0, 1)
	if
		dog
		and kept < SimWorld.CAP_HOLD_KEPT
		and m2 >= SimWorld.CAP_HOLD_MIN * SimWorld.CAP_HOLD_MIN
	then
		-- Pinned by the leash against what it winds on, she goes no further.
		dog.velocity = vector.zero
	elseif dog and clipped then
		-- The cap pulls her back no faster than its step, so she stops
		-- running against the leash too: wound round a bollard after a
		-- whirl, she ran on at the step's own speed and the leash stayed
		-- past its cap (BACKLOG item 30, street seed 8).
		local dir = move / math.sqrt(m2)
		local against = vector.dot(dog.velocity, dir)
		if against < 0 then
			dog.velocity -= dir * against
		end
	end
	return by * kept, math.sqrt(m2)
end

-- The stretch cap holds both ends within reach using effective masses, on
-- the ground plane. Each end takes at most its reach, and a body its move
-- pushes into a solid takes less: what one end cannot take goes to the
-- other, so the cap holds unless both ends are pinned. Whirling or flung,
-- or riding over a snag box, the human takes it all first: the dog is the
-- anchor the human swings from. Whirling, a dog running off still takes
-- what the orbiting human cannot (found by the soak: otherwise the leash
-- stays past its cap and the human shakes between orbit and cap).
local function hold_cap(
	w: SimWorld,
	dog: DogSim.Dog,
	human: HumanSim.Human,
	rope: RopeSim.Rope,
	tug: TugSim.Tug,
	whirl: WhirlSim.Whirl
)
	local over = RopeEnds.over_cap(rope)
	if over <= 0 then
		return
	end
	local first_human = WhirlSim.is_active(whirl) or rope.lift > 0
	local spinning = WhirlSim.is_active(whirl)
	-- A leash held by a solid or by another leash (a Tangle knot that lets
	-- go at once) moves its ends at most CAP_STEP a tick.
	local held = rope.contacts > 0 or rope.crossing > 0
	local limit = if held and not spinning then SimWorld.CAP_STEP else math.huge
	-- Whirling, the dog moves at most CAP_STEP too; the human, whom the
	-- orbit pulls round, keeps the whole move.
	local limit_d = if spinning then SimWorld.CAP_STEP else limit
	local limit_h = if spinning and held then SimWorld.WHIRL_HELD_STEP else limit
	local share = if first_human then 0 else RopeEnds.cap_share(tug.dog_mass, tug.human_mass)
	local reach_d = RopeEnds.reach(rope, 1)
	local want_d = math.min(over * share, reach_d)
	local got_d, used_d =
		SimWorld.cap_body(w, dog, nil, RopeEnds.cap_end(rope, 1, want_d), want_d, limit_d)
	local want_h = math.min(over - got_d, RopeEnds.reach(rope, 2))
	local got_h =
		SimWorld.cap_body(w, nil, human, RopeEnds.cap_end(rope, 2, want_h), want_h, limit_h)
	-- An anchor stays put: what a lifted rope cannot take, the rope slides
	-- off (let_go), never the dog. But a human a solid stops (kept under
	-- CAP_HOLD_KEPT of his move) is no end to slide to: then the dog meets
	-- the cap, or she runs on past the leash (found by the soak).
	-- Whirling or flung, the human still takes it all first (share = 0),
	-- and the dog takes only what the human could not: a free fling meets
	-- the cap on the human alone, while a human bouncing off a solid leaves
	-- the rest to the dog instead of stretching the leash past its cap.
	local pinned = want_h > 0 and got_h < want_h * SimWorld.CAP_HOLD_KEPT
	local anchor = rope.lift > 0 and not pinned
	local more = if anchor then 0 else math.min(over - got_d - got_h, reach_d - want_d)
	if more > 0 then
		got_d += SimWorld.cap_body(
			w,
			dog,
			nil,
			RopeEnds.cap_end(rope, 1, more),
			more,
			limit_d - used_d
		)
	end
	-- What neither end could take is stretch the grips hold between them:
	-- the tension is past what friction holds, so next step the rope slides.
	rope.let_go = over - got_d - got_h > T.LET_GO_OVER
end

-- The rope follows both ends, the whirl or the tug runs, then the stretch
-- cap holds both ends within reach.
local function step_rope(w: SimWorld, i: number, intent: InputFrame.InputFrame)
	local dog = w.dogs[i]
	local human = w.humans[i]
	local rope = w.ropes[i]
	local tug = w.tugs[i]
	local whirl = w.whirls[i]
	local obs = w.rope_obstacles
	HumanSim.follow_leash(human, rope.points, SimClock.DT)
	HumanSim.fit_hand(human, obs)
	RopeSim.step(rope, DogSim.collar(dog), HumanSim.hand(human), obs, w.bodies, i, #w.dogs + i)
	local strain = WhirlSim.dog_strains(dog, intent, rope)
	WhirlSim.step(whirl, human, rope, tug, strain, obs, w.solid_grid, SimClock.DT)
	if not WhirlSim.is_active(whirl) then
		TugSim.step(tug, dog, human, rope, intent, obs, w.solid_grid, SimClock.DT)
	end
	hold_cap(w, dog, human, rope, tug, whirl)
	local pulling = strain and not WhirlSim.is_active(whirl) and tug.tension >= TugSim.PATIENCE_HARD
	RopeLift.step(rope, obs, pulling)
end

-- How fast human i walks this tick, as a share of his own pace. With
-- eager set, a leash pulling him the way he walks hurries him on: last
-- tick's tension along his facing, up to the point he loses patience
-- (TugSim.PATIENCE_HARD), adds up to eager. A pull past it hurries him no
-- more and wears his patience out, so the skill is a steady pull, not a
-- hard one. Tension is in every snapshot, so a client agrees.
function SimWorld.pace(w: SimWorld, i: number): number
	if w.eager <= 0 then
		return 1
	end
	local h = w.humans[i]
	local to = w.dogs[i].position - h.position
	local flat = vector.create(to.x, 0, to.z)
	local d = vector.magnitude(flat)
	if d < 1e-4 then
		return 1
	end
	local along = math.max(0, vector.dot(flat / d, h.facing))
	local pull = w.tugs[i].tension * along / (TugSim.PATIENCE_HARD * SimWorld.EAGER_FULL)
	return 1 + w.eager * math.clamp(pull, 0, 1)
end

-- One fixed step. inputs[i] is player i's intent for this tick.
function SimWorld.step(w: SimWorld, inputs: { InputFrame.InputFrame })
	for i, dog in w.dogs do
		DogSim.step(dog, inputs[i] or InputFrame.IDLE, SimClock.DT)
		DogSim.collide(dog, w.solid_grid)
	end
	for i, h in w.humans do
		HumanSim.step(h, SimClock.DT, w.solid_grid, SimWorld.pace(w, i))
	end
	fill_bodies(w)
	for i = 1, #w.ropes do
		step_rope(w, i, inputs[i] or InputFrame.IDLE)
	end
	if w.cross then
		RopeCross.step(w.cross, w.ropes)
		for _, rope in w.ropes do
			if rope.crossing > 0 then
				RopeSim.settle(rope)
			end
		end
	end
	w.tick += 1
end

-- Lays pair i's leash straight from collar to hand on its full reel, the
-- hand turned towards the dog so the leash does not start through the
-- human, and calms its tug and whirl: after a teleport. A yank's eased reel
-- and a whirl's free rope would otherwise outlive the moment that set them.
function SimWorld.reset_leash(w: SimWorld, i: number)
	local rope = w.ropes[i]
	local tug = w.tugs[i]
	if tug.state == TugSim.Conv.YANK then
		rope.rest = tug.base_rest
	end
	rope.whirl = false
	rope.free_slip = 0
	rope.let_go = false
	rope.heave = 0
	rope.lift = 0
	HumanSim.aim_hand(w.humans[i], w.dogs[i].position)
	HumanSim.fit_hand(w.humans[i], w.rope_obstacles)
	RopeSim.reset(rope, DogSim.collar(w.dogs[i]), HumanSim.hand(w.humans[i]))
	TugSim.reset(tug, rope.rest)
	WhirlSim.reset(w.whirls[i])
end

-- Every piece of state in a fixed order, as bytes. Equal states mean equal
-- worlds: the basis of replays and determinism tests. load reads it back
-- into a world with the same pairs, exactly. With wire, the network's form
-- (scheme A's snapshots): about 60% of the size, leash points and doubles
-- rounded (RopeWire), so a loaded world is a hair off.
function SimWorld.state(w: SimWorld, wire: boolean?): string
	local parts = { string.pack("<i8i2", w.tick, #w.dogs) }
	for _, d in w.dogs do
		table.insert(parts, DogSim.state(d))
	end
	for _, h in w.humans do
		table.insert(parts, HumanSim.state(h))
	end
	for i, r in w.ropes do
		table.insert(parts, RopeSim.state(r, if wire then w.dogs[i].position else nil))
	end
	for _, t in w.tugs do
		table.insert(parts, TugSim.state(t, wire))
	end
	for _, wh in w.whirls do
		table.insert(parts, WhirlSim.state(wh, wire))
	end
	if w.cross then
		table.insert(parts, RopeCross.state(w.cross))
	end
	return table.concat(parts)
end

-- Reads SimWorld.state (with the same wire) from s at pos (default 1) into
-- w, which must hold the same pairs; returns the position after it.
function SimWorld.load(w: SimWorld, s: string, pos: number?, wire: boolean?): number
	local tick, pairs, at = string.unpack("<i8i2", s, pos or 1)
	if pairs ~= #w.dogs then
		error(`state has {pairs} pairs, the world {#w.dogs}`)
	end
	w.tick = tick
	for _, d in w.dogs do
		at = DogSim.load(d, s, at)
	end
	for _, h in w.humans do
		at = HumanSim.load(h, s, at)
	end
	for i, r in w.ropes do
		at = RopeSim.load(r, s, at, if wire then w.dogs[i].position else nil)
	end
	for _, t in w.tugs do
		at = TugSim.load(t, s, at, wire)
	end
	for _, wh in w.whirls do
		at = WhirlSim.load(wh, s, at, wire)
	end
	if w.cross then
		at = RopeCross.load(w.cross, s, at)
	end
	return at
end

return SimWorld
