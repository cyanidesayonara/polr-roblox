--!strict
-- The rope's tuning (PoLR 2 docs/specs/rope.md), in meters and seconds at the
-- 120 Hz step. Kept apart from rope_sim so its helpers can read them without a
-- require cycle. Values are PoLR 2's unchanged; retune by playing.

return table.freeze({
	N = 24, -- points, ends included
	REST = 5.0, -- m, the reel
	ITERATIONS = 11,
	DAMPING = 0.94, -- velocity kept per step
	CLEARANCE = 0.035, -- m the rope keeps off a surface
	-- A rope obstacle this close to the dog-hand line (beyond its surface)
	-- gives the rope its whole reel to wrap with; farther, slack becomes sag.
	POLE_CLEARANCE = 0.8, -- m
	BEND_MIN = 1.55, -- segments between points two apart
	BEND_K = 0.6,
	BEND_NEAR = 1.0, -- m: no bending this close to an obstacle
	K_STRETCHED = 0.9,
	K_COMPRESSED = 0.05,
	-- Above this stretch a segment may cross a pole (coils slip off).
	SIDE_LOCK_STRETCH = 1.35,
	PUSH_CAP_K = 3.0,
	PUSH_CAP_ADD = 0.05, -- m
	POLE_SLIP_MIN = 0.15,
	POLE_SLIP_RAMP = 0.8,
	SNAG_SLIP_MIN = 0.35,
	STRETCH_CAP = 1.15,
	TAUT_START = 1.0,
	TAUT_END = 1.05,
	TAUT_DAMP = 0.1,
	CONTACT_FRICTION = 0.5,
	END_SEGMENTS = 8, -- human_end_winding's reach
	COIL_NEAR = 0.3, -- m: a point this close to a contact's obstacle continues its coil
	POLE_WINDING_REACH = 0.65, -- m beyond a pole's radius
	POLE_WINDING_MIN = 0.05, -- rad
	BROADPHASE_PAD = 1.0, -- m
	GRAVITY = 9.81, -- m/s^2
	-- Vertical velocity kept per step: a falling rope, not a feather.
	DAMPING_Y = 0.98,
	-- Free chord mode rests the rope at this much more than the chord: its sag.
	FREE_SLACK = 1.04,
	-- Horizontal velocity a point resting on the floor loses per step.
	GROUND_FRICTION = 0.3,
	-- An obstacle whose top is this far below the rope's lower end is not near
	-- its line: free chord mode keeps the sag over it.
	NEAR_DROP = 0.5, -- m
	-- Overshoot (m) the stretch cap could not take that makes the grips let
	-- go for a step.
	LET_GO_OVER = 0.05,
	-- Body cylinder radii for rope clearance.
	HUMAN_BODY_RADIUS = 0.28, -- m
	DOG_BODY_RADIUS = 0.22, -- m
	-- A body this tall above a point's floor is a person, with feet a leash
	-- slides under.
	LEG_ROOM_FROM = 1.0, -- m
	FEET_GAP = 0.25, -- m above a point's floor a person's body leaves free
	-- The floor where no ground slab lies.
	FLOOR = 0.0, -- m
})
