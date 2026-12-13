--!strict
-- Measures how a leash behaves, tick by tick, for one pair in any scripted
-- world: what the leash does to the dog against her will, what it winds
-- on, what it costs her in reach, and how the whirl and the tug go. sample
-- after every world step; summary for the numbers a report shows. With a
-- trace, every tick is also kept as a CSV row (the leash lab writes them).
-- Ported from PoLR 2 tests/lib/leash_probe.gd.
local HumanSim = require("../../src/sim/human_sim")
local InputFrame = require("../../src/sim/input_frame")
local RopeSim = require("../../src/sim/rope_sim")
local RopeWrap = require("../../src/sim/rope_wrap")
local DogSim = require("../../src/sim/dog_sim")
local SimClock = require("../../src/sim/sim_clock")
local SimWorld = require("../../src/sim/sim_world")
local Tuning = require("../../src/sim/rope_tuning")
local TugSim = require("../../src/sim/tug_sim")
local WhirlSim = require("../../src/sim/whirl_sim")

local LeashProbe = {
	-- m round the human's axis the leash is followed from the hand: the body
	-- and a little.
	WRAP_REACH = 0.45,
	-- Turns of leash round a person's body that read as a tangle.
	TANGLE = 0.3,
	-- Input at least this long counts as the dog going somewhere.
	INTENT = 0.5,
	-- m from the post's axis a flung human stands once clear of it.
	CLEAR_OF_POST = 1.0,
	-- Tension (m/s^2) at which the leash is pulling, not lying slack.
	TAUT = 2.0,
	-- Reach lost below this (m) is the leash's own sag, not a wrap.
	REACH_SLACK = 0.25,
	-- The leash's promises as limits on the summary:
	-- s a run may show the leash round its own human: a tick or so while
	-- the hand catches up with a dog cutting behind.
	OWN_WRAP_TIME = 0.1,
	-- m a run may pull the dog backwards against her input outside a yank.
	PULL_BACK = 0.15,
	-- Turns round anyone else's body: under one, so it always slides off.
	OTHER_WRAP = 1.0,
	-- s after a fling until the human is clear of leash, coil and post.
	UNTANGLE = 0.5,
}

export type Probe = {
	pair: number,
	ticks: number,
	dog_dragged: number,
	dog_held: number,
	dog_pulled_back: number,
	dog_yanked: number,
	own_wrap_time: number,
	own_wrap_max: number,
	other_wrap_max: number,
	reach_lost_max: number,
	tension_max: number,
	coil_max: number,
	whirls: number,
	flings: number,
	yanks: number,
	untangle_worst: number,
	tension_sum: number,
	hard_ticks: number, -- ticks at TugSim.PATIENCE_HARD or over
	trace: { string }?, -- CSV rows, TRACE_HEADER first
	dog_last: vector,
	whirl_last: number,
	tug_last: number,
	since_fling: number,
	post: vector,
}

function LeashProbe.new(pair: number): Probe
	return {
		pair = pair,
		ticks = 0,
		dog_dragged = 0,
		dog_held = 0,
		dog_pulled_back = 0,
		dog_yanked = 0,
		own_wrap_time = 0,
		own_wrap_max = 0,
		other_wrap_max = 0,
		reach_lost_max = 0,
		tension_max = 0,
		coil_max = 0,
		whirls = 0,
		flings = 0,
		yanks = 0,
		untangle_worst = 0,
		tension_sum = 0,
		hard_ticks = 0,
		trace = nil,
		dog_last = vector.zero,
		whirl_last = WhirlSim.State.IDLE,
		tug_last = TugSim.Conv.CALM,
		since_fling = -1,
		post = vector.zero,
	}
end

function LeashProbe.start(p: Probe, w: SimWorld.SimWorld)
	p.dog_last = w.dogs[p.pair].position
	p.whirl_last = w.whirls[p.pair].state
	p.tug_last = w.tugs[p.pair].state
end

-- Turns the leash sweeps round its own human from the hand, above the feet
-- (on the pavement it passes under the shoes), up to where it rests on a
-- post (a coil round a post the human stands by is the post's).
function LeashProbe.body_wrap(rope: RopeSim.Rope, human: HumanSim.Human): number
	local feet = human.position.y + Tuning.CLEARANCE + Tuning.FEET_GAP
	return RopeWrap.from_end(
		rope.points,
		human.position.x,
		human.position.z,
		LeashProbe.WRAP_REACH,
		feet,
		rope.touch
	)
end

local function round(rope: RopeSim.Rope, at: vector, radius: number, gap: number): number
	local reach = radius + Tuning.CLEARANCE + 0.15
	local above = at.y + Tuning.CLEARANCE + gap
	return math.abs(RopeWrap.about(rope.points, at.x, at.z, reach, above))
end

-- The most turns this pair's leash makes round any body but its own human's
-- (and its own dog's, which the collar leaves from).
local function other_wrap(p: Probe, w: SimWorld.SimWorld): number
	local rope = w.ropes[p.pair]
	local most = 0
	for k, d in w.dogs do
		if k ~= p.pair then
			most = math.max(most, round(rope, d.position, Tuning.DOG_BODY_RADIUS, 0))
		end
	end
	for k, h in w.humans do
		if k ~= p.pair then
			most =
				math.max(most, round(rope, h.position, Tuning.HUMAN_BODY_RADIUS, Tuning.FEET_GAP))
		end
	end
	return most
end

-- Call once after each world step with the input the dog had for it.
function LeashProbe.sample(p: Probe, w: SimWorld.SimWorld, intent: InputFrame.InputFrame)
	local dt = SimClock.DT
	local dog = w.dogs[p.pair]
	local human = w.humans[p.pair]
	local rope = w.ropes[p.pair]
	local tug = w.tugs[p.pair]
	local whirl = w.whirls[p.pair]
	p.ticks += 1
	-- The dog's step moves her by her velocity; anything past it is the
	-- leash (and a wall, which is small and pushes her out, never along).
	local mx, mz = dog.position.x - p.dog_last.x, dog.position.z - p.dog_last.z
	local dx, dz = 0, 0
	if not dog.planted then
		dx, dz = mx - dog.velocity.x * dt, mz - dog.velocity.z * dt
	end
	local against, back = 0, 0
	local il = InputFrame.length(intent)
	if il >= LeashProbe.INTENT and not dog.planted then
		local wx, wz = intent.x / il, intent.z / il
		against = math.max(0, -(dx * wx + dz * wz))
		-- Only the part of going backwards the leash accounts for: a dog
		-- turning round carries on backwards a third of a meter by herself.
		back = math.min(math.max(0, -(mx * wx + mz * wz)), against)
	end
	p.dog_dragged += math.sqrt(dx * dx + dz * dz)
	p.dog_held += against
	if tug.state == TugSim.Conv.YANK then
		p.dog_yanked += back
	else
		p.dog_pulled_back += back
	end
	p.dog_last = dog.position
	local own = math.abs(LeashProbe.body_wrap(rope, human))
	p.own_wrap_max = math.max(p.own_wrap_max, own)
	if own >= LeashProbe.TANGLE then
		p.own_wrap_time += dt
	end
	p.other_wrap_max = math.max(p.other_wrap_max, other_wrap(p, w))
	if tug.tension >= LeashProbe.TAUT then
		local chord = vector.magnitude(DogSim.collar(dog) - HumanSim.hand(human))
		p.reach_lost_max = math.max(p.reach_lost_max, rope.rest - chord - LeashProbe.REACH_SLACK)
	end
	p.tension_max = math.max(p.tension_max, tug.tension)
	p.tension_sum += tug.tension
	if tug.tension >= TugSim.PATIENCE_HARD then
		p.hard_ticks += 1
	end
	p.coil_max = math.max(p.coil_max, math.abs(rope.static_winding))
	local st = whirl.state
	if st ~= p.whirl_last then
		if st == WhirlSim.State.WHIRLING then
			p.whirls += 1
		elseif st == WhirlSim.State.FLUNG then
			p.flings += 1
		elseif p.whirl_last == WhirlSim.State.FLUNG then
			p.since_fling = 0
			p.post = whirl.pole_center
		end
	end
	p.whirl_last = st
	if tug.state ~= p.tug_last and tug.state == TugSim.Conv.YANK then
		p.yanks += 1
	end
	p.tug_last = tug.state
	if p.since_fling >= 0 then
		local from_post =
			math.sqrt((human.position.x - p.post.x) ^ 2 + (human.position.z - p.post.y) ^ 2)
		if
			own < LeashProbe.TANGLE
			and math.abs(rope.static_winding) < 0.25
			and from_post >= LeashProbe.CLEAR_OF_POST
		then
			p.untangle_worst = math.max(p.untangle_worst, p.since_fling)
			p.since_fling = -1
		else
			p.since_fling += dt
			-- Still tangled at the end of the run counts as the whole wait.
			p.untangle_worst = math.max(p.untangle_worst, p.since_fling)
		end
	end
	local trace = p.trace
	if trace then
		local d, h = dog.position, human.position
		table.insert(
			trace,
			string.format(
				"%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f,%.4f,%.4f,%.4f,%d,%d,%d,%d",
				p.ticks,
				d.x,
				d.z,
				h.x,
				h.z,
				rope.length,
				rope.stretch,
				tug.tension,
				tug.patience,
				rope.static_winding,
				own,
				tug.state,
				whirl.state,
				if dog.planted then 1 else 0,
				rope.contacts
			)
		)
	end
end

LeashProbe.TRACE_HEADER =
	"tick,dog_x,dog_z,human_x,human_z,length,stretch,tension,patience,coil,own_wrap,tug_state,whirl_state,planted,contacts"

-- Keep every tick from now on as a CSV row.
function LeashProbe.trace(p: Probe)
	p.trace = { LeashProbe.TRACE_HEADER }
end

-- The report's numbers, in its column order.
LeashProbe.COLUMNS = {
	"dog_dragged",
	"dog_held",
	"dog_pulled_back",
	"dog_yanked",
	"own_wrap_max",
	"own_wrap_time",
	"other_wrap_max",
	"reach_lost_max",
	"tension_mean",
	"tension_max",
	"hard_share",
	"coil_max",
	"whirls",
	"flings",
	"yanks",
	"untangle_worst",
}

function LeashProbe.summary(p: Probe): { [string]: number }
	local n = math.max(p.ticks, 1)
	return {
		dog_dragged = p.dog_dragged,
		dog_held = p.dog_held,
		dog_pulled_back = p.dog_pulled_back,
		dog_yanked = p.dog_yanked,
		own_wrap_max = p.own_wrap_max,
		own_wrap_time = p.own_wrap_time,
		other_wrap_max = p.other_wrap_max,
		reach_lost_max = p.reach_lost_max,
		tension_mean = p.tension_sum / n,
		tension_max = p.tension_max,
		hard_share = p.hard_ticks / n,
		coil_max = p.coil_max,
		whirls = p.whirls,
		flings = p.flings,
		yanks = p.yanks,
		untangle_worst = p.untangle_worst,
	}
end

-- The promises a run breaks, as lines; empty when it keeps them all.
function LeashProbe.broken(p: Probe, label: string): { string }
	local out = {}
	if p.own_wrap_time > LeashProbe.OWN_WRAP_TIME then
		table.insert(out, `{label}: {p.own_wrap_time} s wound round its own human`)
	end
	if p.dog_pulled_back > LeashProbe.PULL_BACK then
		table.insert(out, `{label}: dog pulled back {p.dog_pulled_back} m outside a yank`)
	end
	if p.other_wrap_max >= LeashProbe.OTHER_WRAP then
		table.insert(out, `{label}: {p.other_wrap_max} turns round another body`)
	end
	if p.untangle_worst > LeashProbe.UNTANGLE then
		table.insert(out, `{label}: {p.untangle_worst} s to come clear after a fling`)
	end
	return out
end

return LeashProbe
