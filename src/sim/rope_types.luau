--!strict
-- The rope's record, shared by rope_sim and its helpers (rope_ends,
-- rope_lift) without a require cycle. Arrays are 1-based: point 1 is the
-- dog's collar, point N the human's hand. Obstacle ids are 1-based; 0 is none.
local RopeNear = require("./rope_near")
local RopeObstacles = require("./rope_obstacles")
local RopePoints = require("./rope_points")

export type Rope = {
	points: { vector },
	-- Each point's position a step ago (its velocity).
	prev: { vector },
	-- The obstacle each point touches this step, or 0.
	touch: { number },
	-- 1 where a point rests on the floor this step (never an obstacle contact).
	grounded: { number },
	rest: number,
	-- Seconds left in which nothing grips the rope (after a fling).
	free_slip: number,
	-- Set while the human whirls round a pole.
	whirl: boolean,
	-- Set by the world for one step when the stretch cap could not bring both
	-- ends in: nothing grips, so the rope slides round what it is wound on.
	let_go: boolean,
	-- Seconds of determined pull against a low snag box so far (rope_lift).
	heave: number,
	-- Seconds left in which the rope rides over low snag boxes.
	lift: number,
	length: number,
	stretch: number,
	taut: number,
	winding: number, -- turns, signed
	human_end_winding: number, -- rad over the last END_SEGMENTS
	contacts: number, -- distinct obstacles touched
	crossing: number, -- segment pairs within CATCH of another leash (rope_cross)
	static_winding: number, -- turns round touched obstacles
	nearest_pole: number, -- the contact nearest the hand, if a pole, else 0
	nearest_pole_coil: number, -- rad wound round it
	-- The hand's own body this step, w < 0 without one: the hand end's
	-- direction looks past it (rope_ends).
	hand_body: RopePoints.Body,

	-- Working state, kept between steps so a step allocates nothing.
	last: { vector },
	obs: RopeObstacles.RopeObstacles?,
	near: { number },
	nb: RopeNear.RopeNear,
	ground: { number },
	floor: { number },
	lifted: { number },
	on_top: { number },
	lift_top: number,
	bodies: RopePoints.Bodies,
	body_own: number,
}

return nil
