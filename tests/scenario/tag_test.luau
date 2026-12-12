--!strict
-- Tag in the plaça: alternating loops bring the pairs together, a dog
-- tags by touch or by winding her leash round another human, nobody is
-- tagged straight back, points come from time not it, and pairs come and
-- go mid-round.
local InputFrame = require("../../src/sim/input_frame")
local Layout = require("../../src/sim/layout")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Street = require("../lib/street")
local T = require("../lib/t")
local TagRound = require("../../src/sim/tag_round")
local Vec = require("../../src/sim/vec")

local LAYOUT = Layout.from_doc(require("../../src/sim/layouts/grey_placa"))
local OPTIONS = { loop_route = true, alternate = true }
local HEEL = vector.create(-1.2, 0, 0.8)

local function heel(w: SimWorld.SimWorld, i: number): InputFrame.InputFrame
	return InputFrame.make(Street.toward(w.dogs[i].position, w.humans[i].position + HEEL))
end

-- Plays a round of Tag for seconds from steer (pair -> input); returns the
-- round. Stops early when stop says so.
local function play(
	w: SimWorld.SimWorld,
	r: TagRound.TagRound,
	seconds: number,
	steer: (i: number) -> InputFrame.InputFrame,
	stop: (() -> boolean)?
)
	for _ = 1, seconds * SimClock.HZ do
		local frames = {}
		for i in w.dogs do
			frames[i] = steer(i)
		end
		SimWorld.step(w, frames)
		TagRound.step(r, TagRound.view_of(w), SimClock.DT)
		if stop and stop() then
			return
		end
	end
end

T.test("alternating loops bring the pairs together", function()
	local w = SimWorld.new(4, LAYOUT, OPTIONS)
	local closest = math.huge
	for _ = 1, 15 * SimClock.HZ do
		local frames = {}
		for i in w.dogs do
			frames[i] = heel(w, i)
		end
		SimWorld.step(w, frames)
		closest = math.min(closest, Vec.flat_distance(w.humans[1].position, w.humans[2].position))
	end
	T.ok(closest < 3, `the humans of seats 1 and 2 pass within {closest} m`)
	T.ok(w.humans[2].route[2].x < w.humans[2].position.x + 20, "seat 2 still on the loop")
end)

T.test("a dog who catches another dog tags her", function()
	local w = SimWorld.new(2, LAYOUT, OPTIONS)
	local r = TagRound.new(2, 0)
	T.eq(r.it, 1, "seed 0: pair 1 is it")
	play(w, r, 20, function(i)
		if i == 1 then
			return InputFrame.make(Street.toward(w.dogs[1].position, w.dogs[2].position))
		end
		return heel(w, 2)
	end, function()
		return #r.tags > 0
	end)
	T.eq(#r.tags, 1, "one tag")
	T.eq(r.tags[1].kind, "touch", "by touch")
	T.eq(r.it, 2, "pair 2 is it")
	T.eq(r.safe[1], TagRound.NO_TAG_BACK, "the tagger is safe for a moment")
end)

T.test("nobody is tagged straight back", function()
	local w = SimWorld.new(2, LAYOUT, OPTIONS)
	local r = TagRound.new(2, 0)
	-- Both dogs run at each other the whole time.
	play(w, r, 12, function(i)
		local other = 3 - i
		return InputFrame.make(Street.toward(w.dogs[i].position, w.dogs[other].position))
	end)
	T.ok(#r.tags >= 2, `{#r.tags} tags in 12 s`)
	for k = 2, #r.tags do
		T.ok(
			r.tags[k].at - r.tags[k - 1].at >= TagRound.NO_TAG_BACK - 1e-6,
			`tag {k} came {r.tags[k].at - r.tags[k - 1].at} s after the one before`
		)
	end
end)

T.test("a leash wound round another human tags him, with a bonus", function()
	local w = SimWorld.new(2, LAYOUT, OPTIONS)
	local r = TagRound.new(2, 0)
	play(w, r, 40, function(i)
		if i == 1 then
			local h2 = w.humans[2].position
			if Vec.flat_distance(w.humans[1].position, h2) < 7 then
				return InputFrame.make(Street.lap(w.dogs[1].position, h2, 1.0, 1))
			end
			return heel(w, 1)
		end
		-- Pair 2's dog keeps her distance from the hunter.
		local away = w.dogs[2].position * 2 - w.dogs[1].position
		return InputFrame.make(Street.toward(w.dogs[2].position, away))
	end, function()
		return #r.tags > 0
	end)
	T.eq(#r.tags, 1, "one tag")
	T.eq(r.tags[1].kind, "wrap", "by wrap")
	T.ok(r.scores[1] >= TagRound.WRAP_BONUS, `the tagger has the bonus ({r.scores[1]})`)
end)

-- A view with every pair far apart, nothing wound round anyone.
local function apart(n: number): TagRound.View
	local v: TagRound.View = { dogs = {}, humans = {}, ropes = {} }
	for i = 1, n do
		local at = vector.create(i * 20, 0, 0)
		v.dogs[i] = at
		v.humans[i] = at + vector.create(0, 0, 3)
		v.ropes[i] = { at, at + vector.create(0, 0, 3) }
	end
	return v
end

T.test("time not it scores, and the round ends", function()
	local r = TagRound.new(3, 4)
	T.eq(r.it, 2, "seed 4 of 3 pairs: pair 2")
	local v = apart(3)
	for _ = 1, 10 * SimClock.HZ do
		TagRound.step(r, v, SimClock.DT)
	end
	T.eq(TagRound.points(r, 1), 10, "10 s not it, 10 points")
	T.eq(TagRound.points(r, 2), 0, "it scores nothing")
	for _ = 1, TagRound.LENGTH * SimClock.HZ do
		TagRound.step(r, v, SimClock.DT)
	end
	T.ok(r.over, "over")
	T.eq(TagRound.points(r, 3), TagRound.LENGTH, "points stop at the end")
end)

T.test("pairs come and go mid-round", function()
	local r = TagRound.new(2, 1)
	T.eq(r.it, 2, "pair 2 is it")
	TagRound.join(r)
	T.eq(#r.scores, 3, "three pairs")
	T.eq(r.safe[3], TagRound.NO_TAG_BACK, "the newcomer is safe for a moment")
	local v = apart(3)
	v.dogs[3] = v.dogs[2] -- the newcomer stands right on the hunter
	TagRound.step(r, v, 0.5)
	T.eq(r.it, 2, "and is not tagged")
	TagRound.leave(r, 2)
	T.eq(r.it, 2, "it passes to the next in line, now pair 2")
	TagRound.leave(r, 1)
	T.eq(r.it, 1, "and moves up with it")
	TagRound.leave(r, 1)
	T.eq(r.it, 0, "nobody left")
	TagRound.step(r, apart(0), 1)
	T.ok(not r.over, "an empty round waits")
end)

return T
