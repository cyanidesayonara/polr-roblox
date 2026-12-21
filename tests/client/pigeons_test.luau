--!strict
-- The plaça's pigeons (src/client/city/pigeons.luau) get out of a dog's way
-- and only ever land on open paving inside the wall.
local Pigeons = require("../../src/client/city/pigeons")
local T = require("../lib/t")

local AREA = { x0 = 4.6, x1 = 35.4, z0 = 4.6, z1 = 35.4 }
local SOLIDS = {
	{ x0 = 18.5, x1 = 21.5, z0 = 18.5, z1 = 21.5 }, -- the fountain
	{ x0 = 19.1, x1 = 20.9, z0 = 28.2, z1 = 28.8 }, -- a bench
}
local DT = 1 / 30

local function inside(b: Pigeons.Box, x: number, z: number): boolean
	return x > b.x0 and x < b.x1 and z > b.z0 and z < b.z1
end

T.test("a dog running through the flock never stands among grounded pigeons", function()
	for seed = 1, 6 do
		local f = Pigeons.new(seed, AREA, SOLIDS)
		local close_for = {}
		-- A dog runs a slow figure round the plaça for a minute.
		for tick = 1, 60 * 30 do
			local t = tick * DT
			local dog = vector.create(20 + math.cos(t * 0.4) * 11, 0, 20 + math.sin(t * 0.8) * 11)
			Pigeons.step(f, DT, { dog })
			for i, b in f.birds do
				local d = vector.magnitude(vector.create(b.at.x - dog.x, 0, b.at.z - dog.z))
				if b.mode ~= "fly" and d < 1.2 then
					close_for[i] = (close_for[i] or 0) + DT
				else
					close_for[i] = 0
				end
				T.ok((close_for[i] or 0) < 0.2, `seed {seed}: pigeon {i} sat under a dog`)
			end
		end
	end
end)

T.test("pigeons land only on open paving inside the wall", function()
	local f = Pigeons.new(3, AREA, SOLIDS)
	local landings = 0
	for tick = 1, 90 * 30 do
		local t = tick * DT
		-- Two dogs zig-zag to keep them moving.
		local a = vector.create(20 + math.sin(t * 0.9) * 13, 0, 8 + (t * 0.5) % 24)
		local b = vector.create(8 + (t * 0.7) % 24, 0, 20 + math.cos(t * 1.1) * 13)
		local was = {}
		for i, bird in f.birds do
			was[i] = bird.mode
		end
		Pigeons.step(f, DT, { a, b })
		for i, bird in f.birds do
			if was[i] == "fly" and bird.mode ~= "fly" then
				landings += 1
			end
			if bird.mode ~= "fly" then
				T.ok(inside(AREA, bird.at.x, bird.at.z), `pigeon {i} left the plaça`)
				for _, s in SOLIDS do
					T.ok(not inside(s, bird.at.x, bird.at.z), `pigeon {i} stands in a solid`)
				end
			end
		end
	end
	T.ok(landings >= 10, `only {landings} landings`)
end)

T.test("a calm flock pecks and walks without flying", function()
	local f = Pigeons.new(9, AREA, SOLIDS)
	local walked = false
	for _ = 1, 20 * 30 do
		Pigeons.step(f, DT, {})
		for _, b in f.birds do
			T.ok(b.mode ~= "fly", "a pigeon flew with no dog about")
			walked = walked or b.mode == "walk"
		end
	end
	T.ok(walked, "nobody walked")
end)

return T
