--!strict
-- Square football (BACKLOG item 39): teams split evenly, a goal scores and
-- cheers before kick-off, the first team to five ends it, the message
-- reads back, scheme B never plays it, and four bots play a whole round,
-- scoring and keeping every promise.
local BallSim = require("../../src/sim/ball_sim")
local Collide = require("../../src/sim/collide")
local FootballHost = require("../../src/sim/football_host")
local FootballRound = require("../../src/sim/football_round")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local Soak = require("../lib/soak")
local T = require("../lib/t")

local DT = SimClock.DT
local SEED = 1 -- a bots-only round with goals for both teams

T.test("teams split evenly and a late joiner goes to the smaller team", function()
	local r = FootballRound.new(3)
	T.eq(table.concat(r.team, ","), "1,2,1", "alternating seats")
	FootballRound.join(r)
	T.eq(r.team[4], 2, "the fourth joins the smaller team")
	FootballRound.leave(r, 2)
	FootballRound.leave(r, 3)
	T.eq(table.concat(r.team, ","), "1,2", "two left, one a side")
	FootballRound.leave(r, 2)
	FootballRound.join(r)
	T.eq(r.team[2], 2, "a joiner to the empty team")
end)

T.test("a goal scores for the attackers, cheers, then drops the ball at kick-off", function()
	local r = FootballRound.new(2)
	-- Team 1 attacks the south goal: pair 1 last touched the ball there.
	BallSim.drop(r.ball, vector.create(20, 0, 35.1))
	FootballRound.step(r, 1, DT)
	T.eq(r.goals[1], 1, "team 1 scored")
	T.eq(r.scores[1], FootballRound.GOAL_POINTS + FootballRound.SCORER_POINTS, "scorer's points")
	T.eq(r.scores[2], 0, "nothing for the defenders")
	T.ok(not FootballRound.live(r), "the ball rests for the cheer")
	for _ = 1, FootballRound.CHEER * SimClock.HZ + 1 do
		FootballRound.step(r, 0, DT)
	end
	T.ok(FootballRound.live(r), "in play again")
	T.ok(r.ball.position == FootballRound.KICKOFF, "at the kick-off spot")
	-- Pair 2 (team 2) knocks it into its own south goal: team 1 scores,
	-- without a scorer.
	BallSim.drop(r.ball, vector.create(19, 0, 35.1))
	FootballRound.step(r, 2, DT)
	T.eq(r.goals[1], 2, "an own goal counts for team 1")
	T.eq(
		r.scores[1],
		2 * FootballRound.GOAL_POINTS + FootballRound.SCORER_POINTS,
		"no scorer this time"
	)
	T.eq(r.log[2].by, 0, "logged without a scorer")
	-- Outside the mouth is no goal.
	local wide = FootballRound.new(2)
	BallSim.drop(wide.ball, vector.create(23, 0, 35.1))
	FootballRound.step(wide, 1, DT)
	T.eq(wide.goals[1], 0, "wide of the post")
end)

T.test("the first team to five goals ends the round", function()
	local r = FootballRound.new(2)
	for k = 1, FootballRound.GOALS_TO_WIN do
		BallSim.drop(r.ball, vector.create(20, 0, 4.9))
		FootballRound.step(r, 2, DT)
		T.eq(r.goals[2], k, `goal {k}`)
		while not FootballRound.live(r) and not r.over do
			FootballRound.step(r, 0, DT)
		end
	end
	T.ok(r.over, "over at five")
	T.ok(r.elapsed < FootballRound.LENGTH, "before time")
end)

T.test("the message reads back, a goal and a kick once each", function()
	local h = FootballHost.new(SEED)
	FootballHost.join(h, 11)
	FootballHost.join(h, 22)
	FootballHost.join(h, 33)
	local r = h.round
	r.goals = { 2, 1 }
	r.scores[3] = 7
	r.ball.position = vector.create(12.5, 0, 30.25)
	r.ball.velocity = vector.create(1.5, 0, -2)
	table.insert(r.log, { team = 1, by = 3, at = 10 })
	r.cheer = 2
	h.kick = 22
	local s = FootballHost.read(FootballHost.message(h))
	T.eq(s.phase, "playing", "playing")
	T.eq(s.goals[1] * 10 + s.goals[2], 21, "the score")
	T.eq(#s.players, 3, "three players")
	T.eq(s.players[3].id, 33, "ids")
	T.eq(s.players[3].points, 7, "points")
	T.eq(s.players[2].team, 2, "teams")
	T.ok(s.ball == vector.create(12.5, 0, 30.25), "the ball")
	T.ok(s.ball_v == vector.create(1.5, 0, -2), "its velocity")
	T.ok(s.cheer, "resting")
	T.ok(s.goal ~= nil and s.goal.team == 1 and s.goal.by == 33, "the goal and its scorer")
	T.eq(s.kick, 22, "the kick")
	local again = FootballHost.read(FootballHost.message(h))
	T.ok(again.goal == nil and again.kick == 0, "each sent once")
end)

T.test("scheme B never plays football: its server steps no ball", function()
	local h = PartyHost.new("B", SEED, { locked = "Football" })
	T.eq(h.mode, "Fetch", "a football lock falls back to Fetch frenzy")
	T.ok(h.pitch == nil, "no pitch")
	PartyHost.join(h, 1001)
	PartyHost.join(h, 1002)
	h.mode = "Tangle"
	T.eq(PartyHost.next_mode(h), "Fetch", "after Tangle comes Fetch frenzy")
end)

T.test("four bots play a whole round of football, scoring and keeping every promise", function()
	local h = PartyHost.new("A", SEED, { locked = "Football", bots_alone = true })
	local w = (h.scheme.world :: any)()
	local run = Soak.watch(w, "placa", SEED)
	local r = h.football.round
	T.eq(FootballRound.size(r, 1) * 10 + FootballRound.size(r, 2), 22, "two a side")
	for _ = 1, (FootballRound.LENGTH + 2) * SimClock.HZ do
		PartyHost.step(h)
		Soak.check(run)
		local p = r.ball.position
		local fixed = Collide.push_out_near(w.solid_grid, p, BallSim.RADIUS, 2 * BallSim.RADIUS)
		T.ok(vector.magnitude(fixed - p) < 1e-3, `the ball inside a solid at {p}`)
		if r.over then
			break
		end
	end
	local said = Soak.describe(run)
	T.ok(#said == 0, said[1] or "")
	T.ok(r.over, "the round ends")
	T.ok(r.goals[1] > 0 and r.goals[2] > 0, `both teams score: {r.goals[1]}-{r.goals[2]}`)
	local kicked = 0
	for _ in r.ball.kick_ready do
		kicked += 1
	end
	T.ok(kicked >= 2, `{kicked} dogs kicked`)
end)

return T
