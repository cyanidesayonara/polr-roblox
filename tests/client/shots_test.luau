--!strict
-- The flyover and the winner's orbit (src/client/city/shots.luau) never put
-- the camera inside a building or behind one, and the flyover lands exactly
-- on the play camera, so the hand-off to play is seamless.
local City = require("../../src/client/city/city")
local Layout = require("../../src/sim/layout")
local Piece = require("../../src/client/city/piece")
local Shots = require("../../src/client/city/shots")
local placa_doc = require("../../src/sim/layouts/grey_placa")
local T = require("../lib/t")

local pieces = City.build(Layout.from_doc(placa_doc).solids)
-- The play camera's pose for a pair near the middle (camera_rig.luau).
local OFFSET = vector.create(0, 13, 10)

local function home(focus: vector): Shots.Pose
	return { eye = focus + OFFSET, look = focus }
end

-- Pieces big enough to matter to a camera.
local big = {}
for _, p in pieces do
	local sides = { p.size.x, p.size.y, p.size.z }
	table.sort(sides)
	if
		sides[2] >= 0.5
		and not p.fade
		and p.name ~= "asphalt"
		and p.name ~= "sea"
		and p.name ~= "hill"
	then
		table.insert(big, p)
	end
end
local BOUNDS = {}
for _, p in big do
	local lo, hi = Piece.bounds(p)
	BOUNDS[p] = { lo, hi }
end

-- Whether segment a..b can touch p's bounds at all (cheap first check).
local function near(p: Piece.Piece, a: vector, b: vector): boolean
	local lo, hi = BOUNDS[p][1], BOUNDS[p][2]
	local slo, shi = vector.min(a, b), vector.max(a, b)
	return not (
		hi.x < slo.x - 0.3
		or lo.x > shi.x + 0.3
		or hi.z < slo.z - 0.3
		or lo.z > shi.z + 0.3
		or hi.y < slo.y - 0.3
		or lo.y > shi.y + 0.3
	)
end

local function inside(p: Piece.Piece, at: vector): boolean
	local l = Piece.unturn(p.rot, at - p.at)
	local h = p.size / 2 + vector.create(0.2, 0.2, 0.2)
	return math.abs(l.x) <= h.x and math.abs(l.y) <= h.y and math.abs(l.z) <= h.z
end

T.test("the flyover lands exactly on the play camera", function()
	for _, f in { vector.create(20, 0, 20), vector.create(8, 0, 30), vector.create(33, 0, 6) } do
		local h = home(f)
		local at = Shots.intro(Shots.INTRO_SECONDS, h)
		T.ok(at.eye == h.eye and at.look == h.look, "lands on the play camera")
		local before = Shots.intro(Shots.INTRO_SECONDS - 0.05, h)
		T.ok(vector.magnitude(before.eye - h.eye) < 0.05, "arrives slowly, no jump")
	end
end)

T.test("the flyover never enters or looks through a building", function()
	for _, f in { vector.create(20, 0, 20), vector.create(6, 0, 34), vector.create(34, 0, 6) } do
		local h = home(f)
		for i = 0, 60 do
			local t = i / 60 * Shots.INTRO_SECONDS
			local pose = Shots.intro(t, h)
			for _, p in big do
				if not near(p, pose.eye, pose.look) then
					continue
				end
				T.ok(not inside(p, pose.eye), string.format("eye inside %s at %.2f s", p.name, t))
				-- From halfway the plaça's middle must be in sight.
				local lo, hi = BOUNDS[p][1], BOUNDS[p][2]
				local plaza_thing = lo.x < 36.2
					and hi.x > 3.8
					and lo.z < 36.2
					and hi.z > 3.8
					and lo.y < 2.3
				if t > Shots.INTRO_SECONDS * 0.4 and not plaza_thing then
					T.ok(
						not Piece.hits_segment(p, pose.eye, pose.look),
						string.format("%s hides the plaça at %.2f s", p.name, t)
					)
				end
			end
		end
	end
end)

T.test("the winner's orbit stays clear wherever the winner stands", function()
	for x = 5, 35, 5 do
		for z = 5, 35, 5 do
			local dog = vector.create(x, 0, z)
			for i = 0, 16 do
				local pose = Shots.winner(i / 16 * Shots.WINNER_SECONDS, dog)
				for _, p in big do
					if not near(p, pose.eye, pose.look) then
						continue
					end
					local lo, hi = BOUNDS[p][1], BOUNDS[p][2]
					-- Sim solids inside the wall may stand in front for a moment;
					-- buildings and street things may not.
					local outside = lo.x > 36.2
						or hi.x < 3.8
						or lo.z > 36.2
						or hi.z < 3.8
						or lo.y > 2.3
					if outside then
						T.ok(
							not inside(p, pose.eye),
							string.format("winner camera inside %s at %d,%d", p.name, x, z)
						)
						T.ok(
							not Piece.hits_segment(p, pose.eye, pose.look),
							string.format("%s hides a winner at %d,%d", p.name, x, z)
						)
					end
				end
			end
		end
	end
end)

return T
