--!strict
-- The dog's body on the ground plane: intent in, motion out. Constants are
-- PoLR 1's settled feel, converted at 68 px = 1 m. Ported from PoLR 2
-- sim/dog_sim.gd.
local Collide = require("./collide")
local InputFrame = require("./input_frame")
local SolidGrid = require("./solid_grid")
local Vec = require("./vec")

export type Dog = {
	position: vector,
	velocity: vector,
	facing: vector,
	planted: boolean,
}

local DogSim = {
	SPEED = 4.85, -- m/s (330 px/s)
	ACCEL = 35.3, -- m/s^2 (2400 px/s^2)
	TURBO_MULT = 1.7,
	TURBO_ACCEL = 47.1, -- m/s^2 (3200 px/s^2)
	RADIUS = 0.3, -- m, the body's collision circle
	HEIGHT = 0.55, -- m, for which solids the body overlaps
	COLLAR_HEIGHT = 0.35, -- m above the feet, where the leash clips on
}

function DogSim.new(at: vector?): Dog
	return {
		position = at or vector.zero,
		velocity = vector.zero,
		facing = vector.create(0, 0, -1),
		planted = false,
	}
end

function DogSim.step(dog: Dog, intent: InputFrame.InputFrame, dt: number)
	dog.planted = InputFrame.held(intent, InputFrame.PLANT)
	if dog.planted then
		dog.velocity = vector.zero
		return
	end
	local sprint = InputFrame.held(intent, InputFrame.SPRINT)
	local top = DogSim.SPEED * (if sprint then DogSim.TURBO_MULT else 1)
	local accel = if sprint then DogSim.TURBO_ACCEL else DogSim.ACCEL
	local want = vector.create(intent.x, 0, intent.z) * top
	dog.velocity = Vec.move_toward(dog.velocity, want, accel * dt)
	dog.position += dog.velocity * dt
	if Vec.length_squared(dog.velocity) > 0.01 then
		dog.facing = Vec.normalized(dog.velocity)
	end
end

-- Where the leash clips on: above her center.
function DogSim.collar(dog: Dog): vector
	return dog.position + vector.create(0, DogSim.COLLAR_HEIGHT, 0)
end

-- Where the collar of a dog standing at p is.
function DogSim.collar_at(p: vector): vector
	return p + vector.create(0, DogSim.COLLAR_HEIGHT, 0)
end

-- Pushes the body out of blocking solids, stands it on the floor, and drops
-- the part of its velocity that ran into a wall.
function DogSim.collide(dog: Dog, grid: SolidGrid.SolidGrid)
	local fixed = Collide.push_out_near(grid, dog.position, DogSim.RADIUS, DogSim.HEIGHT)
	local push = fixed - dog.position
	if Vec.length_squared(push) > 0 then
		local n = Vec.normalized(push)
		local into = vector.dot(dog.velocity, n)
		if into < 0 then
			dog.velocity -= n * into
		end
	end
	dog.position = vector.create(fixed.x, Collide.floor_near(grid, fixed, fixed.y), fixed.z)
end

-- The dog's whole state as bytes. Vectors go as 4-byte floats, which is
-- exact: they are single precision.
function DogSim.state(dog: Dog): string
	local p, v, f = dog.position, dog.velocity, dog.facing
	return string.pack(
		"<fffffffffB",
		p.x,
		p.y,
		p.z,
		v.x,
		v.y,
		v.z,
		f.x,
		f.y,
		f.z,
		if dog.planted then 1 else 0
	)
end

-- Reads DogSim.state back from s at pos; returns the position after it.
function DogSim.load(dog: Dog, s: string, pos: number): number
	local px, py, pz, vx, vy, vz, fx, fy, fz, planted, after = string.unpack("<fffffffffB", s, pos)
	dog.position = vector.create(px, py, pz)
	dog.velocity = vector.create(vx, vy, vz)
	dog.facing = vector.create(fx, fy, fz)
	dog.planted = planted == 1
	return after
end

return DogSim
