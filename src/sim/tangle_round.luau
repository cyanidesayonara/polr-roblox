--!strict
-- Embolic (Tangle) (docs/rounds/tangle.md): free-for-all knots in the plaça.
-- Every second scores 1 point for each other leash currently crossed with
-- yours; flinging a human into the fountain splash zone scores 10 points;
-- Bark shows your crossing count for 2 s; at round end the pair(s) at the
-- heart of the biggest knot earn a bonus. Pure Luau.
local RopeCross = require("./rope_cross")
local SimWorld = require("./sim_world")
local Vec = require("./vec")
local WhirlSim = require("./whirl_sim")

local TangleRound = {
	LENGTH = 180, -- s
	SPLASH_BONUS = 10, -- points for flinging a human into the fountain ring
	KNOT_BONUS = 5, -- bonus at round end for the biggest active knot
	SPLASH_COOLDOWN = 2.5, -- s before the same pair can score another splash
	KNOT_SHOW_TIME = 2.0, -- s Bark shows your crossing count over your head
	-- Plaça fountain center and splash zone outer radius (1.5 m ring round
	-- the 2 m fountain half-width).
	FOUNTAIN = vector.create(20, 0, 20),
	SPLASH_RADIUS = 3.5, -- m
}

export type View = {
	humans: { vector },
	flung: { boolean },
	-- Number of distinct other leashes currently crossed with pair i.
	crossings: { number },
}

export type SplashEvent = {
	by: number,
	at: number,
}

export type TangleRound = {
	elapsed: number,
	over: boolean,
	scores: { number },
	crossings: { number },
	splash_cd: { number }, -- s before pair i can trigger another splash bonus
	knot_show: { number }, -- s left showing "Knot!" count after Bark
	splashes: { SplashEvent },
	final_knots: number, -- total active crossings at round end
}

function TangleRound.view_of(w: SimWorld.SimWorld): View
	local n = #w.dogs
	local v: View = { humans = {}, flung = {}, crossings = table.create(n, 0) }
	for i = 1, n do
		v.humans[i] = w.humans[i].position
		v.flung[i] = w.whirls[i].state == WhirlSim.State.FLUNG
		if w.cross then
			v.crossings[i] = RopeCross.crossed_with(w.cross, n, i)
		end
	end
	return v
end

function TangleRound.new(pairs: number): TangleRound
	return {
		elapsed = 0,
		over = false,
		scores = table.create(pairs, 0),
		crossings = table.create(pairs, 0),
		splash_cd = table.create(pairs, 0),
		knot_show = table.create(pairs, 0),
		splashes = {},
		final_knots = 0,
	}
end

function TangleRound.join(r: TangleRound)
	table.insert(r.scores, 0)
	table.insert(r.crossings, 0)
	table.insert(r.splash_cd, 0)
	table.insert(r.knot_show, 0)
end

function TangleRound.leave(r: TangleRound, i: number)
	table.remove(r.scores, i)
	table.remove(r.crossings, i)
	table.remove(r.splash_cd, i)
	table.remove(r.knot_show, i)
end

-- Pair i barks: shows "Knot!" and its current crossing count for KNOT_SHOW_TIME.
function TangleRound.bark(r: TangleRound, i: number): number
	if r.over or i < 1 or i > #r.scores then
		return 0
	end
	r.knot_show[i] = TangleRound.KNOT_SHOW_TIME
	return r.crossings[i]
end

function TangleRound.step(r: TangleRound, view: View, dt: number)
	if r.over or #r.scores == 0 then
		return
	end
	r.elapsed += dt
	for i in r.scores do
		local c = view.crossings[i] or 0
		r.crossings[i] = c
		r.scores[i] += c * dt
		r.splash_cd[i] = math.max(0, r.splash_cd[i] - dt)
		r.knot_show[i] = math.max(0, r.knot_show[i] - dt)
		if
			view.flung[i]
			and r.splash_cd[i] <= 0
			and Vec.flat_distance(view.humans[i], TangleRound.FOUNTAIN)
				<= TangleRound.SPLASH_RADIUS
		then
			r.scores[i] += TangleRound.SPLASH_BONUS
			r.splash_cd[i] = TangleRound.SPLASH_COOLDOWN
			table.insert(r.splashes, { by = i, at = r.elapsed })
		end
	end
	if r.elapsed >= TangleRound.LENGTH then
		r.over = true
		local total = 0
		local best = 0
		for _, c in r.crossings do
			total += c
			if c > best then
				best = c
			end
		end
		-- Each crossing between two ropes is counted on both pairs.
		r.final_knots = total // 2
		if best > 0 then
			for i, c in r.crossings do
				if c == best then
					r.scores[i] += TangleRound.KNOT_BONUS
				end
			end
		end
	end
end

function TangleRound.points(r: TangleRound, i: number): number
	return math.floor(r.scores[i] + 1e-9)
end

return TangleRound
