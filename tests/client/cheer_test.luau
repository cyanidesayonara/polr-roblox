--!strict
-- The winner's moment and who is who (src/client/confetti.luau,
-- human_look.luau, PairView.cheer).
local Fake = require("../lib/fake_roblox") :: any
local HumanLook = require("../../src/client/human_look")
local T = require("../lib/t")

local FRAME = 1 / 60

local function count(root: any, name: string): number
	local n = 0
	for _, d in root:GetDescendants() do
		n += if d.Name == name then 1 else 0
	end
	return n
end

T.test("the others in a full square are all somebody else, none in your blue", function()
	local seen = {}
	for seat = 1, 7 do
		local look = HumanLook.of(false, seat)
		T.ok(not seen[look.shirt], `seat {seat}'s shirt is another's too`)
		T.ok(look.shirt ~= HumanLook.YOURS.shirt, `seat {seat} wears your shirt`)
		seen[look.shirt] = true
	end
	T.eq(HumanLook.of(true, 3), HumanLook.YOURS, "yours is always him")
end)

T.test("his hat takes the pair's color, and his shirt a team's and back", function()
	local place = Fake.place({})
	local PairView = Fake.load(place, "src/client/pair_view.luau")
	local wear = Fake.load(place, "src/client/winter_wear.luau").build()
	local Color3 = require("../lib/fake_roblox_types").Color3
	local red, teal = Color3.fromHex("#e03030"), Color3.fromHex("#1fc9b7")
	local look = HumanLook.of(false, 1)
	local view = PairView.new(place.workspace, red, nil, wear, nil, look)
	local hat = view.folder:FindFirstChild("beanie")
	T.eq(hat.Color, red, "red as the leash")
	PairView.set_collar(view, teal)
	T.eq(hat.Color, teal, "and teal with it")
	local torso = view.folder:FindFirstChild("human_torso")
	PairView.mark(view, false, false, red)
	T.eq(torso.Color, red, "the team's shirt")
	PairView.mark(view, false, false, nil)
	T.eq(torso.Color, Color3.fromHex(look.shirt), "his own again")
end)

T.test("winners jump, and land again", function()
	local place = Fake.place({})
	local PairView = Fake.load(place, "src/client/pair_view.luau")
	local v3 = place.vector3
	local view = PairView.new(place.workspace)
	local pose = {
		dog_at = v3(5, 0, 5),
		dog_facing = v3(1, 0, 0),
		planted = false,
		human_at = v3(3, 0, 5),
		human_facing = v3(1, 0, 0),
		hand = v3(3, 1, 5),
		tug_state = 0,
		flung = false,
	}
	local head = view.human_head
	for _ = 1, 60 do
		PairView.update(view, pose, FRAME)
	end
	local stood = head.CFrame.Position.Y
	PairView.cheer(view, 2)
	local top = 0
	for _ = 1, 120 do
		PairView.update(view, pose, FRAME)
		top = math.max(top, head.CFrame.Position.Y - stood)
		local arm = view.human_arm_r
		local hand = arm.CFrame * v3(0, arm.Size.Y / 2, 0)
		local other = arm.CFrame * v3(0, -arm.Size.Y / 2, 0)
		local phone = view.human_phone.CFrame.Position
		local gap = math.min((hand - phone).Magnitude, (other - phone).Magnitude)
		T.ok(gap < 0.15, `his phone is {gap} m from his hand`)
	end
	T.ok(top > 0.08 and top < 0.4, `he jumps {top} m`)
	for _ = 1, 90 do
		PairView.update(view, pose, FRAME)
	end
	T.ok(math.abs(head.CFrame.Position.Y - stood) < 0.03, "and stands as before")
end)

T.test("confetti goes up, comes down, never under the paving, and is cleared", function()
	local place = Fake.place({})
	local Confetti = Fake.load(place, "src/client/confetti.luau")
	local c = Confetti.new(place.workspace)
	Confetti.throw(c, place.vector3(10, 0.6, 10))
	local papers = count(place.workspace, "confetti")
	Confetti.throw(c, place.vector3(10, 0.6, 10))
	T.eq(count(place.workspace, "confetti"), papers, "those of the last throw only")
	local top, down = 0, 0
	for _ = 1, math.round(4.8 / FRAME) do
		Confetti.update(c, FRAME, place.vector3(20, 0.6, 10))
		down = 0
		for _, p in c.papers do
			local y = p.CFrame.Position.Y
			T.ok(y > 0.06, `a paper at {y}`)
			top = math.max(top, y)
			down += if y < 0.1 then 1 else 0
		end
	end
	papers = #c.papers
	T.ok(papers > 30 and papers < 70, `{papers} papers in all`)
	T.ok(c.papers[papers].CFrame.Position.X > 17, "the last wave is where the winner has got to")
	T.ok(top > 1.5, `up to {top} m`)
	T.ok(down > papers / 2, `{down} of {papers} lie on the paving`)
	for _ = 1, 60 do
		Confetti.update(c, FRAME)
	end
	T.eq(count(place.workspace, "confetti"), 0, "cleared away")
end)

return T
