--!strict
-- Square football (docs/rounds/square-football.md): teams split evenly, a
-- ball in a goal mouth scores for the other team and drops back after the
-- cheer, five goals or the clock ends it, the message carries it all, and
-- four bots play a whole round on the server, scoring goals, with every
-- sim promise kept.
local BallSim = require("../../src/sim/ball_sim")
local FakeNet = require("../lib/fake_net")
local FootballHost = require("../../src/sim/football_host")
local FootballRound = require("../../src/sim/football_round")
local InputFrame = require("../../src/sim/input_frame")
local PartyHost = require("../../src/sim/party_host")
local Layout = require("../../src/sim/layout")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local placa_doc = require("../../src/sim/layouts/grey_placa")
local Soak = require("../lib/soak")
local T = require("../lib/t")

local SEED = 5150
local MIDFIELD = FootballRound.KICKOFF

T.test("pairs split into even teams, a late joiner to the smaller", function()
	local r = FootballRound.new(4)
	T.eq(FootballRound.size(r, 1), 2, "two for SOL")
	T.eq(FootballRound.size(r, 2), 2, "two for MAR")
	T.eq(FootballRound.join(r), 1, "a fifth joins SOL on the tie")
	FootballRound.leave(r, 1)
	FootballRound.leave(r, 2)
	T.eq(FootballRound.join(r), 1, "after two SOL leave, the next joins SOL")
end)

T.test("the goal mouths: only the whole ball past the line, inside the mouth", function()
	local north = FootballRound.NORTH_WALL + FootballRound.BALL_RADIUS
	T.eq(FootballRound.goal_at(vector.create(20, 0, north)), 1, "against the north wall")
	T.eq(FootballRound.goal_at(vector.create(21.9, 0, north)), 1, "near a post")
	T.eq(FootballRound.goal_at(vector.create(22.5, 0, north)), 0, "wide of the post")
	local line = FootballRound.NORTH_WALL + FootballRound.LINE
	T.eq(
		FootballRound.goal_at(vector.create(20, 0, line - 0.5)),
		0,
		"across the line, not all of it"
	)
	T.eq(FootballRound.goal_at(vector.create(20, 0, line - 0.65)), 1, "all of it across")
	local south = FootballRound.SOUTH_WALL - FootballRound.BALL_RADIUS
	T.eq(FootballRound.goal_at(vector.create(19, 0, south)), 2, "against the south wall")
	T.eq(FootballRound.goal_at(MIDFIELD), 0, "kick-off is in neither")
	T.eq(FootballRound.target(1).z > 20, true, "SOL attacks south")
	T.eq(FootballRound.target(2).z < 20, true, "MAR attacks north")
end)

T.test(
	"a goal scores, cheers and drops the ball back; an own goal pays the toucher nothing",
	function()
		local r = FootballRound.new(2) -- pair 1 SOL, pair 2 MAR
		local in_south = vector.create(20, 0, FootballRound.SOUTH_WALL - 0.6)
		FootballRound.step(r, in_south, 1, SimClock.DT)
		T.eq(r.goals[1], 1, "SOL scores in MAR's goal")
		T.eq(
			FootballRound.points(r, 1),
			FootballRound.SCORER + FootballRound.TEAM_GOAL,
			"the scorer"
		)
		T.eq(FootballRound.points(r, 2), 0, "MAR nothing")
		FootballRound.step(r, in_south, 1, SimClock.DT)
		T.eq(r.goals[1], 1, "no second goal while the ball sits there in the cheer")
		local dropped = nil
		for _ = 1, (FootballRound.CHEER + 0.1) * SimClock.HZ do
			dropped = dropped or FootballRound.step(r, in_south, 1, SimClock.DT)
		end
		T.eq(dropped, "drop", "the ball drops back after the cheer")
		local in_north = vector.create(20, 0, FootballRound.NORTH_WALL + 0.6)
		FootballRound.step(r, in_north, 1, SimClock.DT)
		T.eq(r.goals[2], 1, "SOL's own goal counts for MAR")
		T.eq(
			FootballRound.points(r, 1),
			FootballRound.SCORER + FootballRound.TEAM_GOAL,
			"no pay for it"
		)
		T.eq(FootballRound.points(r, 2), FootballRound.TEAM_GOAL, "MAR's team point")
	end
)

T.test("five goals end the round, the winners get their bonus", function()
	local r = FootballRound.new(2)
	local in_north = vector.create(20, 0, FootballRound.NORTH_WALL + 0.6)
	for _ = 1, FootballRound.GOALS_TO_WIN do
		FootballRound.step(r, in_north, 2, SimClock.DT)
		for _ = 1, (FootballRound.CHEER + 0.1) * SimClock.HZ do
			FootballRound.step(r, MIDFIELD, 0, SimClock.DT)
		end
	end
	T.ok(r.over, "over at five")
	T.eq(FootballRound.winner(r), 2, "MAR wins")
	local per = FootballRound.SCORER + FootballRound.TEAM_GOAL
	T.eq(FootballRound.points(r, 2), 5 * per + FootballRound.WIN_BONUS, "scorer and bonus")
end)

T.test("the message carries goals, teams, points, the ball, a goal once and a kick", function()
	local h = FootballHost.new(1)
	FootballHost.join(h, 11)
	FootballHost.join(h, 22)
	h.round.goals[2] = 3
	h.round.scores[2] = 7
	BallSim.drop(h.ball, vector.create(12, 0, 30))
	h.ball.velocity = vector.create(2, 0, -1)
	table.insert(h.round.goal_events, { team = 2, by = 2, at = 1 })
	h.kicked = true
	local s = FootballHost.read(FootballHost.message(h))
	T.eq(s.phase, "playing", "playing with two")
	T.eq(s.goals[1], 0, "SOL none")
	T.eq(s.goals[2], 3, "MAR three")
	T.eq(s.players[2].id, 22, "second player")
	T.eq(s.players[2].team, 2, "on MAR")
	T.eq(s.players[2].points, 7, "with her points")
	T.eq(s.ball.x, 12, "ball x")
	T.eq(s.ball.z, 30, "ball z")
	T.eq(s.velocity.x, 2, "ball speed")
	T.eq(s.goal and s.goal.by, 22, "the goal and its scorer, by id")
	T.ok(s.kicked, "the kick")
	local again = FootballHost.read(FootballHost.message(h))
	T.eq(again.goal, nil, "a goal is sent once")
	T.ok(not again.kicked, "and a kick")
end)

T.test("humans walk the wide loop in Square football, then their own again", function()
	local w = SimWorld.new(4, Layout.from_doc(placa_doc), PartyHost.OPTIONS)
	local own = {}
	for i, h in w.humans do
		own[i] = h.route
	end
	SimWorld.walk(w, FootballRound.PITCH)
	for i, h in w.humans do
		T.eq(h.route, FootballRound.PITCH, `human {i} walks the wide loop`)
		T.ok(h.loop and not h.arrived, `human {i} walks it round`)
	end
	local nexts = {}
	for i, h in w.humans do
		nexts[i] = h.next
	end
	SimWorld.walk(w, FootballRound.PITCH)
	for i, h in w.humans do
		T.eq(h.next, nexts[i], `calling again leaves human {i} be`)
	end
	SimWorld.walk(w, nil)
	for i, h in w.humans do
		T.eq(h.route, own[i], `human {i} back on their own route`)
		T.eq(h.home, nil, `nothing kept for human {i}`)
	end
end)

T.test("a client walking the wide loop as the server does predicts its human", function()
	local function session(client_walks: boolean): number
		local s = FakeNet.new(Layout.from_doc(placa_doc), PartyHost.OPTIONS)
		local worst = 0
		FakeNet.add(s, 0.1, 0, function(c, t)
			-- Both sides switch, as PartyHost and main.client do.
			SimWorld.walk(s.server.world, FootballRound.PITCH)
			local w = c.world :: SimWorld.SimWorld
			if client_walks then
				SimWorld.walk(w, FootballRound.PITCH)
			end
			local i = c.slot
			if t > 2 then
				local e = c.human_err[i]
				worst = math.max(worst, if e then vector.magnitude(e) else 0)
			end
			local a = t * math.pi * 2 / 5
			local want = w.humans[i].position
				+ vector.create(math.cos(a) * 2.5, 0, math.sin(a) * 2.5)
			local x, z = Street.toward(w.dogs[i].position, want)
			return InputFrame.make(x, z, 0)
		end)
		FakeNet.run(s, 20, 2)
		T.eq(
			s.server.world.humans[1].route,
			FootballRound.PITCH,
			"the server's human walks the wide loop"
		)
		return worst
	end
	local walking = session(true)
	local not_walking = session(false)
	T.ok(walking < 0.001, `her human is corrected by {walking} m`)
	T.ok(not_walking > 0.05, `a client that does not switch is caught ({not_walking} m)`)
end)

T.test("four bots play a whole round of Square football, scoring, keeping every promise", function()
	local h = PartyHost.new("A", SEED, { locked = "Football", bots_alone = true })
	T.eq(h.mode, "Football", "locked to Square football")
	T.eq(#h.football.ids, 4, "four pairs")
	local world = (h.scheme.world :: () -> any)()
	local run = Soak.watch(world, "placa", SEED)
	local r = h.football.round
	local moved, last = 0, h.football.ball.position
	for t = 1, (FootballRound.LENGTH + 10) * SimClock.HZ do
		PartyHost.step(h)
		Soak.check(run)
		if r.over then
			break
		end
		if t % SimClock.HZ == 0 then
			local p = h.football.ball.position
			moved += math.sqrt((p.x - last.x) ^ 2 + (p.z - last.z) ^ 2)
			last = p
		end
	end
	T.ok(r.over, "the round ends")
	T.eq(table.concat(Soak.describe(run), "\n"), "", "promises kept")
	local p = h.football.ball.position
	T.ok(p.x > 4 and p.x < 36 and p.z > 4 and p.z < 36, "the ball stays inside the wall")
	print(
		`  football: goals {r.goals[1]}-{r.goals[2]}, ball rolled {math.floor(moved)} m in {math.floor(
			r.elapsed
		)} s`
	)
	T.ok(r.goals[1] + r.goals[2] >= 2, `bots score goals ({r.goals[1]}-{r.goals[2]})`)
	T.ok(moved >= 200, `the ball is played, not left ({math.floor(moved)} m)`)
	T.eq(h.football.rest, FootballHost.REST, "the scoreboard shows")
end)
return T
