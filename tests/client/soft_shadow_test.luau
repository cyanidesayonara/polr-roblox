--!strict
-- The soft shadow under each dog and human: under her feet, over the
-- paint, flat whatever she does, and cheap.
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

local PAINT_TOP = 0.052 -- m: the highest paint on the stones, loop_view.luau's chevrons
local LAYERS = 2

local function stand(place: any, breed: string): (any, any, any)
	local PairView = Fake.load(place, "src/client/pair_view.luau")
	local v3 = place.vector3
	return PairView,
		PairView.new(place.workspace, nil, nil, nil, breed),
		{
			dog_at = v3(5, 0, 5),
			dog_facing = v3(1, 0, 0),
			planted = false,
			human_at = v3(2, 0, 4),
			human_facing = v3(0, 0, 1),
			hand = v3(2, 1, 4),
			tug_state = 0,
			flung = false,
		}
end

for _, dog in Goals.DOGS do
	T.test(`{dog.name} and her human stand on their shadows`, function()
		local PairView, view, pose = stand(Fake.place({}), dog.name)
		PairView.update(view, pose, 1 / 60)
		T.eq(#view.dog_shade, LAYERS)
		T.eq(#view.human_shade, LAYERS)
		local function on(shade: any, foot: any, who: string)
			local wide = shade.CFrame:Inverse() * foot.CFrame.Position
			local x, z = wide.X / (shade.Size.X / 2), wide.Z / (shade.Size.Z / 2)
			T.ok(x * x + z * z < 1, `{who} is on it ({x}, {z})`)
		end
		for _, leg in view.dog_legs do
			on(view.dog_shade[1].part, leg.toe.part, "a paw")
		end
		for _, leg in view.human_legs do
			on(view.human_shade[1].part, leg.shoe, "a shoe")
		end
	end)
end

T.test("The shadows stay flat over the paint, whatever the pair does", function()
	local place = Fake.place({})
	local PairView, view, pose = stand(place, "Millie")
	local v3 = place.vector3
	local function check(what: string)
		for _, who in { "dog", "human" } do
			local at = pose[who .. "_at"]
			for _, layer in view[who .. "_shade"] do
				local p = layer.part
				local up = p.CFrame.UpVector.Y
				T.ok(up > 0.99999, `{what}: the {who}'s lies flat ({up})`)
				T.ok(p.CFrame.Position.Y - p.Size.Y / 2 > PAINT_TOP, `{what}: over the paint`)
				T.ok(p.CFrame.Position.Y + p.Size.Y / 2 < 0.07, `{what}: down on the stones`)
				local off = v3(p.CFrame.Position.X - at.X, 0, p.CFrame.Position.Z - at.Z).Magnitude
				T.ok(off < 0.15, `{what}: under the {who} ({off} m off)`)
			end
		end
	end
	for i = 1, 60 do
		pose.dog_at = v3(5 + i * 0.07, 0, 5)
		pose.human_at = v3(2 + i * 0.02, 0, 4)
		PairView.update(view, pose, 1 / 60)
		check("running")
	end
	pose.planted = true
	PairView.update(view, pose, 1 / 60)
	check("planted")
	pose.planted = false
	pose.flung = true
	pose.human_at = v3(3, 0.8, 4)
	PairView.update(view, pose, 1 / 60)
	check("flung")
	pose.flung = false
	for _ = 1, 300 do
		PairView.update(view, pose, 1 / 60)
	end
	T.ok(view.habit > 0.5, "she is at her habit")
	check("at her habit")
end)

T.test("The shadows cast none, block nothing and lie on planes of their own", function()
	local PairView, view, pose = stand(Fake.place({}), "Bruna")
	PairView.update(view, pose, 1 / 60)
	for _, list in { view.dog_shade, view.human_shade } do
		for _, layer in list do
			local p = layer.part
			T.eq(p.CastShadow, false)
			T.eq(p.CanCollide, false)
			T.eq(p.CanQuery, false)
			T.ok(p.Transparency > 0.4 and p.Transparency < 0.9, "see-through")
		end
		local low, high = list[1].part, list[2].part
		T.ok(high.Size.X < low.Size.X and high.Size.Z < low.Size.Z, "the darker one inside")
		local gap = (high.CFrame.Position.Y - high.Size.Y / 2)
			- (low.CFrame.Position.Y + low.Size.Y / 2)
		T.ok(gap > 0.001, `apart, so they cannot flicker ({gap})`)
	end
end)

return T
