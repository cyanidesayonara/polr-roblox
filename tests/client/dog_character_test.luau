--!strict
-- The dogs' barks and habits (src/client/dog_character.luau): every dog has
-- her own, a habit waits until she stands and goes when she moves, and it
-- never lifts a paw off the paving or puts her through it.
local DogCharacter = require("../../src/client/dog_character")
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

local STEP = 1 / 60

T.test("every dog has a voice, a word and a habit no other has", function()
	local seen: { [any]: string } = {}
	for _, dog in Goals.DOGS do
		local c = DogCharacter.LIST[dog.name]
		T.ok(c ~= nil, `{dog.name} has a character`)
		for _, own in { c.pitch, c.word, c.habit } :: { any } do
			T.eq(seen[own], nil, `{dog.name}'s {own}`)
			seen[own] = dog.name
		end
		T.ok(c.pitch >= 0.6 and c.pitch <= 1.8, `{dog.name}'s pitch is still a bark`)
	end
end)

T.test("a habit waits, holds, and comes round again", function()
	T.eq(DogCharacter.depth(0), 0, "not at once")
	T.eq(DogCharacter.depth(DogCharacter.WAIT), 0, "from the end of the wait")
	T.eq(DogCharacter.depth(DogCharacter.WAIT + DogCharacter.HOLD / 2), 1, "full in the middle")
	T.eq(DogCharacter.depth(DogCharacter.WAIT + DogCharacter.HOLD + 1), 0, "over")
	T.eq(
		DogCharacter.depth(DogCharacter.WAIT + DogCharacter.EVERY + DogCharacter.HOLD / 2),
		1,
		"and again"
	)
end)

for _, dog in Goals.DOGS do
	T.test(`{dog.name}'s habit keeps her paws on the paving, and ends when she runs`, function()
		local place = Fake.place({})
		local PairView = Fake.load(place, "src/client/pair_view.luau")
		local v3 = place.vector3
		local view = PairView.new(place.workspace, nil, nil, nil, dog.name)
		local pose = {
			dog_at = v3(0, 0, 0),
			dog_facing = v3(0, 0, -1),
			planted = false,
			human_at = v3(3, 0, 0),
			human_facing = v3(1, 0, 0),
			hand = v3(3, 1, 0),
			tug_state = 0,
			flung = false,
		}
		local paws = DogCharacter.LIST[dog.name].habit == "scrabble"
		local function low(part: any): number
			local cf, s = part.CFrame, part.Size
			return cf.Position.Y
				- math.abs(cf.RightVector.Y) * s.X / 2
				- math.abs(cf.UpVector.Y) * s.Y / 2
				- math.abs(cf.LookVector.Y) * s.Z / 2
		end
		local deepest, lowest, highest = 0, math.huge, -math.huge
		for _ = 1, 6 / STEP do
			PairView.update(view, pose, STEP)
			deepest = math.max(deepest, view.habit)
			for _, piece in view.dog do
				if piece.part.Transparency < 1 then
					lowest = math.min(lowest, low(piece.part))
				end
			end
			for _, piece in view.dog_head do
				lowest = math.min(lowest, low(piece.part))
			end
			for i, leg in view.dog_legs do
				local paw = low(leg.toe.part)
				lowest = math.min(lowest, paw + 0.05)
				if not (paws and i <= 2) then
					highest = math.max(highest, paw)
				end
			end
		end
		T.ok(deepest > 0.95, `she does it ({deepest})`)
		T.ok(lowest > -0.02, `nothing of her goes under the paving ({lowest})`)
		T.ok(highest < 0.07, `her paws stay down ({highest})`)
		for _ = 1, 4 / STEP do -- into the next one
			PairView.update(view, pose, STEP)
		end
		for i = 1, 30 do
			pose.dog_at = v3(0, 0, -i * 0.07)
			PairView.update(view, pose, STEP)
		end
		T.ok(view.habit < 0.01, `gone half a second into a run ({view.habit})`)
	end)
end

return T
