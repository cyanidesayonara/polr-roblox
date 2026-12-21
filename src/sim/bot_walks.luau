--!strict
-- The bots of the walking rounds: The loop's dog who tows her human round
-- the course, Pica paret's who walks him in and barks him still before la
-- iaia turns round, and Tió de Nadal's who sings and carries presents home. Split from bot_brain, whose Brain they share.
-- Pure Luau, deterministic for a given seed.
local BotBrain = require("./bot_brain")
local InputFrame = require("./input_frame")
local LoopHost = require("./loop_host")
local LoopRound = require("./loop_round")
local SimWorld = require("./sim_world")
local TioHost = require("./tio_host")
local TioRound = require("./tio_round")
local TugSim = require("./tug_sim")
local Vec = require("./vec")
local WallHost = require("./wall_host")
local WallRound = require("./wall_round")

type Brain = BotBrain.Brain

local BotWalks = {
	-- The loop: a dog runs TOW m down the course ahead of her human, by
	-- level: the leash a little past its rest, a steady pull just short
	-- of trying his patience (LoopRound). Stopped for the conversation,
	-- she comes back EASE m to let him walk on.
	TOW = { easy = 5.9, normal = 6.15, hard = 6.4 },
	EASE = 3.5,
	-- Pica paret: a dog walks AHEAD m in front of her human along his
	-- lane, and barks REACT s before la iaia turns, drawn afresh each
	-- count from her level's range (below 0: after she turns, too late
	-- once she has turned round).
	AHEAD = 2.0, -- m
	-- Tió de Nadal: a present lying this near is worth going for.
	TIO_CHASE = 7.0, -- m
	REACT = {
		easy = { -0.8, 0.9 },
		normal = { -0.45, 0.9 },
		hard = { 0.3, 0.9 },
	},
}

-- m along her leash a dog aims for to unwind it.
local UNWIND = 1.0

local next_u = BotBrain.next_u
local toward = BotBrain.toward

local function level_name(b: Brain): string
	return if b.level == BotBrain.LEVELS.easy
		then "easy"
		elseif b.level == BotBrain.LEVELS.hard then "hard"
		else "normal"
end

-- The loop: the course TOW m on from her human; back to EASE while he
-- stops to have a word about the pulling.
local function loop_think(b: Brain, w: SimWorld.SimWorld, k: number): InputFrame.InputFrame
	local dog, human, tug = w.dogs[k], w.humans[k], w.tugs[k]
	if not dog or not human or not tug then
		return InputFrame.IDLE
	end
	local level = level_name(b)
	local ahead = if tug.state == TugSim.Conv.CALM or tug.state == TugSim.Conv.GRACE
		then BotWalks.TOW[level]
		else BotWalks.EASE
	local goal = LoopRound.point(LoopRound.at(human.position) + ahead)
	return toward(b, dog.position, goal)
end

-- Pica paret: walks her human in, barks him still just before la iaia
-- turns, stands still while she looks, and walks him back out.
local function wall_think(
	b: Brain,
	h: WallHost.WallHost,
	i: number,
	w: SimWorld.SimWorld,
	k: number
): InputFrame.InputFrame
	local dog, human = w.dogs[k], w.humans[k]
	if not dog or not human then
		return InputFrame.IDLE
	end
	local r = h.round
	if r.count_len ~= b.count_seen then
		b.count_seen = r.count_len
		local range = BotWalks.REACT[level_name(b)]
		b.react = range[1] + (range[2] - range[1]) * next_u(b)
	end
	local inbound = human.next == 2
	-- Ahead of him on the way in, a step behind on the way out: always on
	-- the wall's side, clear of what stands by the start line.
	local walk = toward(
		b,
		dog.position,
		human.position + vector.create(-(if inbound then BotWalks.AHEAD else 1.0), 0, 0)
	)
	-- Held up by the leash: back to him so he walks on, along the leash
	-- itself where it is wound round something (a tree, say), which
	-- unwinds it.
	local rope = w.ropes[k]
	local wound = rope ~= nil and rope.contacts > 0
	if (human.paused or wound) and human.stop_timer <= 0 then
		local goal = human.position
		if rope and wound then
			for _, p in rope.points do
				local dx, dz = p.x - dog.position.x, p.z - dog.position.z
				if dx * dx + dz * dz > UNWIND * UNWIND then
					goal = p
					break
				end
			end
		end
		return toward(b, dog.position, goal)
	end
	if not inbound or r.back_for[i] > 0 then
		return walk
	end
	local until_turn = if r.looking then -r.phase_t else r.count_len - r.phase_t
	if until_turn > b.react then
		return walk
	end
	-- Stood long enough to outlast her look? Else bark (or brace).
	local need = until_turn + WallRound.LOOK
	if human.stop_timer >= need then
		return InputFrame.IDLE
	end
	if r.bark_cool[i] <= 0 then
		return InputFrame.make(0, 0, InputFrame.BARK)
	end
	return InputFrame.make(0, 0, InputFrame.PLANT)
end

-- Bot id's input for this tick of Pica paret.
function BotWalks.wall(
	b: Brain,
	h: WallHost.WallHost,
	id: number,
	w: SimWorld.SimWorld,
	index: (id: number) -> number,
	dt: number
): InputFrame.InputFrame
	b.clock += dt
	local i = table.find(h.ids, id)
	if not i or not WallHost.running(h) then
		b.aim = 0
		local human = w.humans[index(id)]
		local dog = w.dogs[index(id)]
		if human and dog then
			return toward(b, dog.position, human.position + BotBrain.HEEL)
		end
		return InputFrame.IDLE
	end
	b.aim = 0
	return wall_think(b, h, i, w, index(id))
end

-- Bot id's input for this tick of The loop: she tows her human round.
function BotWalks.loop(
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
	-- leash, not a decision; and barks "Come on!" whenever it would work.
	b.aim = 0
	local f = loop_think(b, w, index(id))
	local i = table.find(h.ids, id) :: number
	local r = h.round
	local ready = LoopHost.running(h)
		and r.place[i] == 0
		and r.elapsed - r.last_hurry[i] >= LoopRound.HURRY_COOL
	if ready and f.buttons == 0 then
		return InputFrame.make(f.x, f.z, InputFrame.BARK)
	end
	return f
end

-- Tió de Nadal: a present carried goes home to her human; else she goes
-- for the nearest present lying within TIO_CHASE m of her; else she sings
-- to the tió from close by, barking as often as a bark counts.
function BotWalks.tio(
	b: Brain,
	h: TioHost.TioHost,
	id: number,
	w: SimWorld.SimWorld,
	index: (id: number) -> number
): InputFrame.InputFrame
	b.aim = 0
	local k = index(id)
	local dog, human = w.dogs[k], w.humans[k]
	local i = table.find(h.ids, id)
	if not dog or not human then
		return InputFrame.IDLE
	end
	if not i or not TioHost.running(h) then
		return toward(b, dog.position, human.position + BotBrain.HEEL)
	end
	local r = h.round
	if r.carrying[i] ~= 0 then
		return toward(b, dog.position, human.position)
	end
	local present = TioRound.nearest(r, dog.position)
	if present and Vec.flat_distance(present.position, dog.position) <= BotWalks.TIO_CHASE then
		return toward(b, dog.position, present.position)
	end
	local near = Vec.flat_distance(dog.position, TioRound.AT) <= TioRound.SING_REACH - 0.4
	local ready = r.sung[i] < TioRound.BARKS_MAX
		and r.elapsed - r.last_bark[i] >= TioRound.BARK_GAP + 0.05
	return toward(b, dog.position, TioRound.AT, if near and ready then InputFrame.BARK else nil)
end

return BotWalks
