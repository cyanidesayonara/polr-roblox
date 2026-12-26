--!strict
-- Your human's leash arm (src/client/leash_arm.luau): his hand is on the end
-- of his arm, the leash ends in his hand, and the hand never goes into him.
local Fake = require("../lib/fake_roblox") :: any
local T = require("../lib/t")

local HAND_HEIGHT, HAND_OUT = 0.9, 0.45 -- m, HumanSim's
local TURNS = 24
local FRAME = 1 / 60
local HAND_FAST = 8 -- m/s, about as quick as an arm looks right

local function stand(): (any, any, any, any)
	local place = Fake.place({})
	local PairView = Fake.load(place, "src/client/pair_view.luau")
	local v3 = place.vector3
	return place,
		PairView,
		PairView.new(place.workspace),
		{
			dog_at = v3(5, 0, 5),
			dog_facing = v3(1, 0, 0),
			planted = false,
			human_at = v3(2, 0, 4),
			human_facing = v3(0, 0, -1),
			hand = v3(2, HAND_HEIGHT, 4),
			tug_state = 0,
			flung = false,
		}
end

-- The leash held a radians round him from ahead.
local function hold(place: any, pose: any, a: number)
	pose.hand = pose.human_at
		+ place.vector3(math.sin(a) * HAND_OUT, HAND_HEIGHT, -math.cos(a) * HAND_OUT)
end

local function check(place: any, view: any, what: string)
	local arm, reel = view.human_arm_l, view.hand.CFrame.Position
	local wrist = arm.CFrame * place.vector3(0, -arm.Size.Y / 2, 0)
	local other = arm.CFrame * place.vector3(0, arm.Size.Y / 2, 0)
	local near = math.min((wrist - reel).Magnitude, (other - reel).Magnitude)
	T.ok(near < 0.05, `{what}: his hand is on his arm ({near} m)`)
	for _, piece in view.human do
		if piece.part.Name == "human_torso" then
			local p = piece.part.CFrame:Inverse() * reel
			local half = piece.part.Size / 2
			T.ok(
				math.abs(p.X) > half.X or math.abs(p.Y) > half.Y or math.abs(p.Z) > half.Z,
				`{what}: his hand is out of his body ({p.X}, {p.Y}, {p.Z})`
			)
		end
	end
end

T.test("his hand is on his arm wherever the leash goes, walking or thrown", function()
	local place, PairView, view, pose = stand()
	for _, flung in { false, true } do
		pose.flung = flung
		for k = 0, TURNS do
			hold(place, pose, 2 * math.pi * k / TURNS)
			for _ = 1, 10 do
				pose.human_at += place.vector3(0, 0, -1.35 * FRAME)
				pose.hand += place.vector3(0, 0, -1.35 * FRAME)
				PairView.update(view, pose, FRAME)
				check(place, view, `{if flung then "thrown" else "walking"}, {k} of {TURNS}`)
			end
		end
	end
end)

T.test("his hand is on the leash's side of him", function()
	local place, PairView, view, pose = stand()
	for name, a in { ahead = -0.4, left = -math.pi / 2, behind = -2.6 } do
		hold(place, pose, a)
		for _ = 1, 60 do
			PairView.update(view, pose, FRAME)
		end
		local want = pose.hand - pose.human_at
		local got = PairView.grip(view) - pose.human_at
		T.ok(want.X * got.X + want.Z * got.Z > 0, `the leash is {name}`)
	end
end)

T.test("his hand does not jump as the leash sweeps right round him", function()
	local place, PairView, view, pose = stand()
	hold(place, pose, 0)
	PairView.update(view, pose, FRAME)
	local was = PairView.grip(view)
	local top = 0
	for k = 1, 240 do
		hold(place, pose, 4 * math.pi * k / 240)
		PairView.update(view, pose, FRAME)
		local now = PairView.grip(view)
		top = math.max(top, (now - was).Magnitude / FRAME)
		was = now
	end
	T.ok(top < HAND_FAST, `at most {top} m/s`)
end)

T.test("the leash is drawn from her collar to his hand, its middle as the sim has it", function()
	local place, PairView, view, pose = stand()
	local LeashView = Fake.load(place, "src/client/leash_view.luau")
	local v3 = place.vector3
	hold(place, pose, 1.2)
	PairView.update(view, pose, FRAME)
	local n = 24
	local points = {}
	for i = 1, n do
		points[i] = v3(5, 0.5, 5):Lerp(pose.hand, (i - 1) / (n - 1))
	end
	local leash = LeashView.new(n, view.collar[1].Color)
	LeashView.update(leash, points, PairView.clip(view), PairView.grip(view))
	local a = leash.attachments
	T.ok((a[1].Position - PairView.clip(view)).Magnitude < 1e-3, "starts at her collar")
	T.ok((a[n].Position - PairView.grip(view)).Magnitude < 1e-3, "ends in his hand")
	T.ok((a[n // 2].Position - points[n // 2]).Magnitude < 1e-6, "the middle is left alone")
end)

return T
