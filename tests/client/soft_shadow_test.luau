--!strict
-- The soft shadow under each dog, human and other figure, and the football:
-- under its feet, over the paint, flat whatever it does, and cheap.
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

-- What lies under model's shade parts called name: that they are flat on the
-- stones, over the paint and under at.
local function under(model: any, name: string, at: any, reach: number)
	local found = 0
	for _, d in model:GetDescendants() do
		if d.Name == name then
			found += 1
			local p = d.CFrame.Position
			T.ok(d.CFrame.UpVector.Y > 0.99999, `{name} lies flat`)
			T.ok(p.Y - d.Size.Y / 2 > PAINT_TOP and p.Y < 0.07, `{name} is on the stones ({p.Y})`)
			local x, z = p.X - at.X, p.Z - at.Z
			T.ok(math.sqrt(x * x + z * z) < reach, `{name} is under it ({x}, {z})`)
			T.eq(d.CastShadow, false)
		end
	end
	T.eq(found, LAYERS, name)
end

T.test("The rolling football keeps its shadow under it", function()
	local place = Fake.place({})
	local FootballView = Fake.load(place, "src/client/football_view.luau")
	local view = FootballView.new(place.workspace, place.player_gui)
	FootballView.show(view, true)
	view.velocity = place.vector3(3, 0, 1)
	for _ = 1, 30 do
		view.since -= 1 / 60
		FootballView.update(view, 1 / 60)
		under(view.model, "ball_shade", view.ball.CFrame.Position, 0.01)
	end
	T.ok(math.abs(view.ball.CFrame.UpVector.Y) < 0.99, "it has rolled")
end)

T.test("Grandma and the Christmas log stand on their shadows", function()
	local place = Fake.place({})
	local WallView = Fake.load(place, "src/client/wall_view.luau")
	local wall = WallView.new(place.workspace, place.player_gui)
	under(wall.model, "iaia_shade", wall.head.CFrame.Position, 0.2)
	local TioView = Fake.load(place, "src/client/tio_view.luau")
	local tio = TioView.new(place.workspace, place.player_gui)
	under(tio.model, "tio_shade", tio.model:FindFirstChild("tio_log").CFrame.Position, 0.01)
end)

T.test("Tofu's shadow stays on the paving, on a perch, in a jump and in a dart", function()
	local place = Fake.place({})
	local TofuView = Fake.load(place, "src/client/tofu_view.luau")
	local view = TofuView.new(place.workspace)
	local seen = { sit = 0, dart = 0 }
	for _ = 1, 240 do
		local at = view.cat.at
		TofuView.update(view, 1 / 60, { vector.create(at.x + 0.5, 0, at.z) })
		seen[view.cat.mode] += 1
		at = view.cat.at
		under(place.workspace, "cat_shade", place.vector3(at.x, at.y, at.z), 0.01)
	end
	T.ok(seen.sit > 0 and seen.dart > 0, "she sat and she ran")
end)

return T
