--!strict
-- What a player is told while they play: that their dog digs and sniffs
-- (fetch_view, dig_view, scent), who leads (standings), and pigeons that
-- look like pigeons (pigeon_view).
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

local DT = 1 / 60
local OWN, OTHER = 1, 2
local BONE, BALL = 5, 9 -- item ids

-- Fetch frenzy with one dog standing by a buried bone, a ball further off.
local function fetch(dog: string?, player: number?): any
	local place = Fake.place({})
	local FetchView = Fake.load(place, "src/client/fetch_view.luau")
	local PairView = Fake.load(place, "src/client/pair_view.luau")
	local v3 = place.vector3
	local s = {
		place = place,
		FetchView = FetchView,
		view = FetchView.new(place.workspace, OWN),
		pair = PairView.new(place.workspace, nil, nil, nil, dog),
		dug = 0,
		sniff = 0,
		buried = true,
		carrier = 0,
		planted = false,
		at = v3(-0.4, 0, 0.1),
	} :: any
	local id = player or OWN
	function s.say()
		local item = { id = BONE, kind = "bone", buried = s.buried, carrier = s.carrier }
		local far = { id = BALL, kind = "ball", buried = true, carrier = 0, x = 6, z = -3 }
		local bone = table.clone(item) :: any
		bone.x, bone.z = 0.5, 0
		FetchView.update(s.view, {
			phase = "playing",
			players = { { id = id, points = 0, dig_pct = s.dug, sniff_id = s.sniff } },
			items = { bone, far },
		})
	end
	function s.run(seconds: number, each: ((any) -> ())?)
		for _ = 1, math.round(seconds / DT) do
			local pose = {
				dog_at = s.at,
				dog_facing = v3(0, 0, 1),
				planted = s.planted,
				human_at = v3(-2.4, 0, 1),
				human_facing = v3(1, 0, 0),
				hand = v3(-2, 0.9, 1),
				tug_state = 0,
				flung = false,
			} :: any
			FetchView.pose(s.view, id, pose, DT)
			PairView.update(s.pair, pose, DT)
			FetchView.hold(s.view, id, PairView.mouth(s.pair))
			FetchView.draw(s.view, DT)
			if each then
				each(pose)
			end
		end
	end
	s.say()
	return s
end

-- How many clods are in the air.
local function spraying(s: any): number
	local n = 0
	for _, d in s.place.workspace:GetDescendants() do
		if d.Name == "dig_clod" and d.CFrame.Position.Y > 0 then
			n += 1
		end
	end
	return n
end

local function sign(s: any): (boolean, string)
	local gui = s.view.digs.sign.gui
	return gui.Enabled, s.view.digs.sign.label.Text
end

T.test("beside a mound your dog is told how to dig, and digging shows at once", function()
	local s = fetch()
	s.run(0.2)
	local up, words = sign(s)
	T.ok(up, "the sign is over the mound")
	T.ok(string.find(words, "Hold", 1, true) ~= nil, `it says what to press ({words})`)
	T.eq(spraying(s), 0, "no soil flies yet")
	s.planted = true
	-- No word from the server yet.
	s.run(0.1, function(pose)
		T.eq(pose.digs, true)
	end)
	local _, digging = sign(s)
	T.eq(digging, "Digging!")
	T.ok(spraying(s) > 0, "soil flies")
	T.ok(s.pair.work.dig > 0.5, "she is down in it")
	s.planted = false
	s.run(0.8)
	T.eq(spraying(s), 0, "let go, the last lands")
	T.ok(s.pair.work.dig < 0.05, "and she is up again")
end)

T.test("away from every mound, planting is only planting", function()
	local s = fetch()
	s.at = s.place.vector3(-9, 0, 9)
	s.planted = true
	s.run(0.3, function(pose)
		T.eq(pose.digs, false)
	end)
	T.eq((sign(s)), false, "no sign")
	T.eq(spraying(s), 0)
end)

T.test("she stays near where she really is, and gets back there smoothly", function()
	local s = fetch()
	local last: any = nil
	local function near(pose: any)
		T.ok((pose.dog_at - s.at).Magnitude <= 0.41, "drawn within 40 cm")
		if last then
			T.ok((pose.dog_at - last).Magnitude < 0.12, "no jump")
		end
		last = pose.dog_at
	end
	s.planted = true
	s.run(0.6, near)
	s.planted = false
	s.run(1, near)
	T.ok((last - s.at).Magnitude < 0.01, "back")
end)

T.test("a dug-up treasure is hers, called out, and her human wants it", function()
	local s = fetch()
	s.planted = true
	s.run(0.5)
	s.buried, s.carrier = false, OWN
	s.say()
	T.eq(s.view.took[OWN].dug, true, "it came out of the ground")
	s.run(0.1, function(pose)
		T.eq(pose.calls, true, "her human calls her")
		T.eq(pose.digs, false, "no digging with a full mouth")
	end)
	T.eq((sign(s)), false)
end)

T.test("a bark sniffs, a second one too soon says how long to wait", function()
	local s = fetch()
	s.run(0.1)
	T.eq(s.FetchView.bark(s.view), "Sniff, sniff!")
	s.run(0.1, function(pose)
		T.eq(pose.sniffs, true, "her nose goes down at once")
	end)
	s.sniff = BALL
	s.say()
	s.run(0.5)
	T.ok(s.view.scent.strength > 0.9, "the trail is up")
	T.ok((s.view.scent.at - s.place.vector3(6, 0, -3)).Magnitude < 1, "it leads to the ball")
	T.eq(s.FetchView.bark(s.view), "Sniff in 6 s")
	s.sniff = 0
	s.say()
	s.run(1.6)
	T.eq(s.view.scent.strength, 0, "the trail is gone with the glint")
	T.eq(s.FetchView.bark(s.view), "Sniff in 4 s")
	s.run(4)
	T.eq(s.FetchView.bark(s.view), "Sniff, sniff!")
end)

T.test("other dogs dig and sniff too, without a sign or a trail for you", function()
	local s = fetch(nil, OTHER)
	s.run(0.1)
	s.sniff = BALL
	s.say()
	s.run(0.1, function(pose)
		T.eq(pose.sniffs, true)
	end)
	T.eq(s.view.scent.strength, 0, "their find is theirs")
	s.planted = true
	s.run(0.3)
	T.ok(spraying(s) > 0, "their soil flies")
	T.eq((sign(s)), false)
end)

for _, dog in Goals.DOGS do
	T.test(`{dog.name} digs and sniffs with nothing under the paving`, function()
		local s = fetch(dog.name)
		local low = math.huge
		local function look()
			for _, d in s.pair.folder:GetDescendants() do
				if d:IsA("BasePart") and string.find(d.Name, "paw", 1, true) then
					low = math.min(low, d.CFrame.Position.Y)
				end
			end
		end
		s.planted = true
		s.run(0.8, look)
		s.planted = false
		s.at = s.place.vector3(-6, 0, 4)
		s.run(0.6)
		s.FetchView.bark(s.view)
		s.run(1, look)
		T.ok(low > -0.02, `her lowest paw is at {low} m`)
	end)
end

local function flock(mode: string, count: number): any
	local place = Fake.place({})
	local PigeonView = Fake.load(place, "src/client/pigeon_view.luau")
	local view = PigeonView.new(place.workspace, count)
	local birds = {}
	for i = 1, count do
		table.insert(birds, {
			at = vector.create(i, if mode == "fly" then 1 else 0, 0),
			heading = 0,
			mode = mode,
			fly_t = 0.5,
			flap = 0,
		})
	end
	local calls = 0
	local real = place.workspace.BulkMoveTo
	rawset(place.workspace, "BulkMoveTo", function(ws: any, ...: any)
		calls += 1
		return real(ws, ...)
	end)
	for _ = 1, 60 do
		PigeonView.update(view, birds, DT)
	end
	T.eq(calls, 60, "the flock moves in one call a frame")
	local by_name: { [string]: { any } } = {}
	local all = 0
	for _, d in place.workspace:GetDescendants() do
		if d:IsA("BasePart") then
			by_name[d.Name] = by_name[d.Name] or {}
			table.insert(by_name[d.Name], d)
			all += 1
		end
	end
	return by_name, all
end

-- How far a part reaches from its middle along z, the bird's side when it
-- heads along +x, and along x, its length.
local function reach(part: any): (number, number)
	local r, u, l = part.CFrame.RightVector, part.CFrame.UpVector, part.CFrame.LookVector
	local s = part.Size
	return (math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z) / 2,
		(math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z) / 2
end

T.test("a pigeon on the ground has its wings folded, its head in front and feet down", function()
	local parts = flock("walk", 1)
	local body = parts.pigeon_body[1]
	for _, wing in parts.pigeon_wing do
		local side, long = reach(wing)
		T.ok(long > 1.5 * side, `a wing lies along the body ({long} by {side})`)
		T.ok(math.abs(wing.CFrame.Position.Z) < 0.25, "close to it")
	end
	T.ok(parts.pigeon_head[1].CFrame.Position.X > body.CFrame.Position.X + 0.1, "head first")
	T.ok(parts.pigeon_beak[1].CFrame.Position.X > parts.pigeon_head[1].CFrame.Position.X)
	T.ok(parts.pigeon_tail[1].CFrame.Position.X < body.CFrame.Position.X - 0.1, "tail last")
	for _, leg in parts.pigeon_legs do
		local foot = leg.CFrame.Position.Y - leg.Size.Y / 2
		T.ok(math.abs(foot) < 0.03, `it stands on the paving ({foot} m)`)
	end
end)

T.test("in the air its wings are out", function()
	local parts = flock("fly", 1)
	for _, wing in parts.pigeon_wing do
		local side, long = reach(wing)
		T.ok(side > 1.4 * long, `out to the side ({side} by {long})`)
	end
end)

T.test("a flock is light", function()
	local _, all = flock("walk", 9)
	T.ok(all <= 126, `{all} parts`)
end)

local function standings(device: string): (any, any, any)
	local place = Fake.place({ device = device })
	local Standings = Fake.load(place, "src/client/standings.luau")
	local gui = Fake.instance("ScreenGui", { Name = "TagHud", Parent = nil })
	gui.Parent = place.player_gui
	return Standings, Standings.new(gui, OWN), place
end

local function players(points: { number }): { any }
	local list = {}
	for id, p in points do
		table.insert(list, { id = id, points = p, name = `P{id}` })
	end
	return list
end

T.test("the standings rank by points, level players share a place", function()
	local Standings = standings("desktop")
	local lines = Standings.order(players({ 3, 7, 3, 0 }), OWN, 8)
	local got = {}
	for _, l in lines do
		table.insert(got, `{l.place}:{l.player.id}`)
	end
	T.eq(table.concat(got, " "), "1:2 2:1 2:3 4:4")
end)

T.test("yours is always on the list, however short", function()
	local Standings = standings("a06")
	local lines = Standings.order(players({ 0, 7, 6, 5, 4, 3 }), OWN, 4)
	T.eq(#lines, 4)
	T.eq(lines[4].player.id, OWN)
	T.eq(lines[4].place, 6, "with its true place")
end)

T.test("one leader alone is marked; nobody is before the first point or when level", function()
	local Standings, view = standings("desktop")
	Standings.update(view, players({ 0, 0, 0 }))
	T.eq(view.leader, nil)
	T.eq(view.rows[OWN].place.Text, "-", "no places yet")
	Standings.update(view, players({ 2, 5, 0 }))
	T.eq(view.leader, 2)
	T.eq(view.rows[2].disc.Visible, true)
	T.eq(view.rows[OWN].disc.Visible, false)
	T.eq(view.rows[OWN].place.Text, "2")
	Standings.update(view, players({ 5, 5, 0 }))
	T.eq(view.leader, nil)
	Standings.update(view, players({ 6, 5 }))
	T.eq(view.leader, OWN)
	T.eq(view.rows[3], nil, "who left is off the list")
	Standings.fit(view, true)
	T.eq(view.panel.Visible, true)
	Standings.update(view, players({ 6 }))
	Standings.fit(view, true)
	T.eq(view.panel.Visible, false, "one dog alone leads nobody")
end)

T.test("a dig is heard at the mound, and standing by it is not", function()
	local s = fetch()
	local Sounds = Fake.load(s.place, "src/client/sounds.luau")
	Sounds.start()
	local function heard(): number
		local n = 0
		for _, d in s.place.workspace:GetDescendants() do
			if d.Name == "Sound_dig" then
				n += 1
			end
		end
		return n
	end
	s.say()
	s.run(0.5)
	T.eq(heard(), 0, "scratches while she only stands there")
	s.planted = true
	s.run(0.5)
	T.ok(heard() > 0, "she digs without a sound")
end)

return T
