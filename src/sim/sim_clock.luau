--!strict
--!native
-- The sim's own fixed step. The app feeds real frame time in; the clock says
-- how many 120 Hz steps to run and how far the view interpolates between the
-- last two states. Roblox's Heartbeat runs near 60 Hz, so a frame usually
-- runs two steps. Ported from PoLR 2 sim/sim_clock.gd.

local HZ = 120
local DT = 1 / HZ
-- A long hitch runs at most this many steps, then drops time, so a stall
-- never snowballs into a spiral of catch-up frames.
local MAX_STEPS = 12

export type SimClock = {
	tick: number,
	acc: number,
	-- Real seconds thrown away on hitches, so a report can tell a stall from
	-- a slow step rate.
	dropped: number,
}

local SimClock = {
	HZ = HZ,
	DT = DT,
	MAX_STEPS = MAX_STEPS,
}

function SimClock.new(): SimClock
	return { tick = 0, acc = 0, dropped = 0 }
end

-- Adds real time; returns the number of steps the caller must run now.
function SimClock.advance(clock: SimClock, real_dt: number): number
	clock.acc += math.max(real_dt, 0)
	local steps = math.floor(clock.acc / DT + 1e-9)
	if steps > MAX_STEPS then
		clock.dropped += clock.acc - MAX_STEPS * DT
		steps = MAX_STEPS
		clock.acc = 0
	else
		clock.acc = math.max(clock.acc - steps * DT, 0)
	end
	clock.tick += steps
	return steps
end

-- 0..1: where the present lies between the previous and the latest step.
function SimClock.alpha(clock: SimClock): number
	return math.clamp(clock.acc / DT, 0, 1)
end

return SimClock
