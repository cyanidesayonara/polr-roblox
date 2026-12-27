--!strict
-- Faces, hands and tongues (src/client/face.luau): what he feels shows, they
-- blink, and her tongue hangs out after a run but never round a bone.
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

local FRAME = 1 / 60

local function pair(breed: string?): (any, any, any)
	local place = Fake.place({})
	local PairView = Fake.load(place, "src/client/pair_view.luau")
	return PairView.new(place.workspace, nil, nil, nil, breed), PairView, place.vector3
end

-- Plays seconds of it, at a run or standing, and calls look each frame.
local function play(
	view: any,
	PairView: any,
	v3: any,
	seconds: number,
	speed: number,
	more: { [string]: any }?,
	look: (() -> ())?
)
	for i = 1, math.round(seconds / FRAME) do
		local z = -i * FRAME * speed
		local pose: { [string]: any } = {
			dog_at = v3(0, 0, z - 1),
			dog_facing = v3(0, 0, -1),
			planted = false,
			human_at = v3(0, 0, z),
			human_facing = v3(0, 0, -1),
			hand = v3(-0.4, 1, z),
			tug_state = 0,
			flung = false,
		}
		for k, value in more or {} do
			pose[k] = value
		end
		PairView.update(view, pose, FRAME)
		if look then
			look()
		end
	end
end

local function named(view: any, name: string): { any }
	local out = {}
	for _, d in view.folder:GetDescendants() do
		if d.Name == name then
			table.insert(out, d)
		end
	end
	return out
end

-- How far in front of his head's middle a part of his face is.
local function ahead(view: any, p: any): number
	return (p.CFrame.Position - view.human_head.CFrame.Position).Magnitude
end

T.test("his eyes and mouth open wide when he is thrown, and he grins at a win", function()
	local view, PairView, v3 = pair()
	play(view, PairView, v3, 0.5, 0)
	local eye, mouth = named(view, "human_eye")[1], named(view, "human_mouth")[1]
	local small, closed = eye.Size.Y, mouth.Size.Y
	play(view, PairView, v3, 0.5, 4, { flung = true })
	T.ok(eye.Size.Y > small, "wide eyes")
	T.ok(mouth.Size.Y > 4 * closed, "an open mouth")
	PairView.cheer(view, 1)
	play(view, PairView, v3, 0.3, 0)
	T.ok(mouth.Size.X > 1.5 * mouth.Size.Y, "a grin is wider than high")
	play(view, PairView, v3, 2, 0)
	T.eq(eye.Size.Y, small, "and back to his phone")
	T.eq(mouth.Size.Y, closed, "with his mouth shut")
end)

T.test("he blinks, shortly, and his eyes are on his face the rest of the time", function()
	local view, PairView, v3 = pair()
	local eye = named(view, "human_eye")[1]
	local shut, frames = 0, 0
	play(view, PairView, v3, 12, 0, nil, function()
		frames += 1
		if ahead(view, eye) < 0.12 then
			shut += 1
		else
			T.ok(math.abs(ahead(view, eye) - 0.16) < 0.01, "on the front of his head")
		end
	end)
	T.ok(shut > 10 and shut < 0.1 * frames, `shut for {shut} of {frames} frames`)
end)

T.test("every dog blinks and has a tongue out after a run, not round a bone", function()
	for _, dog in Goals.DOGS do
		local view, PairView, v3 = pair(dog.name)
		local tongue = named(view, "dog_tongue")[1]
		T.eq(#named(view, "dog_tongue"), 1, `{dog.name} has a tongue`)
		local eyes = 0
		for _ in view.muzzle.blinks do
			eyes += 1
		end
		T.eq(eyes, 6, `{dog.name}'s eyes shut whole`)
		-- How far past the tip of her mouth it reaches.
		local function out(): number
			local tip = PairView.mouth(view):PointToObjectSpace(tongue.CFrame.Position)
			return -tip.Z
		end
		play(view, PairView, v3, 1, 0)
		T.ok(out() < 0, `{dog.name} keeps it in at rest`)
		play(view, PairView, v3, 2.5, 5)
		T.ok(out() > 0, `{dog.name} pants after a run ({out()})`)
		play(view, PairView, v3, 1, 5, { carries = true })
		T.ok(out() < 0, `{dog.name} holds the bone with her mouth`)
	end
end)

T.test("his hands are at the ends of his arms, his phone lit in one", function()
	local view, PairView, v3 = pair()
	play(view, PairView, v3, 2, 3)
	local function to_end(arm: any, hand: any): number
		local tip = arm.CFrame * v3(0, -arm.Size.Y / 2, 0)
		return (tip - hand.CFrame.Position).Magnitude
	end
	T.ok(to_end(view.human_arm_l, view.human_hands[1]) < 0.06, "the leash hand")
	T.ok(to_end(view.human_arm_r, view.human_hands[2]) < 0.06, "the phone hand")
	local reel = (view.human_hands[1].CFrame.Position - view.hand.CFrame.Position).Magnitude
	T.ok(reel < 0.1, "the leash is in it")
	local screen = view.human_phone.CFrame:PointToObjectSpace(view.human_screen.CFrame.Position)
	T.ok(screen.Z > 0.01, "the screen faces him")
end)

return T
