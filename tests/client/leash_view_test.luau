--!strict
-- The leash as drawn (src/client/leash_view.luau): one unbroken cord from
-- her collar to his hand, smooth round a pole and outside it, that comes
-- off one without a blink.
local Fake = require("../lib/fake_roblox") :: any
local City = require("../../src/client/city/city")
local Layout = require("../../src/sim/layout")
local Placa = require("../../src/sim/layouts/grey_placa")
local T = require("../lib/t")
local Types = require("../lib/fake_roblox_types") :: any

local FRAME = 1 / 60
local POINTS = 24
local WOUND = 0.155 -- m, where the sim's points lie round a lamppost
local WOUND_STEP = math.rad(85) -- and how far round each is from the last
local THIN = 0.03 -- m, half a leash and a bit
local COLOR = Types.Color3.fromHex("#e5487a")

local function leash_in(place: any): (any, any)
	local LeashView = Fake.load(place, "src/client/leash_view.luau")
	return LeashView, LeashView.new(COLOR)
end

-- The sim hands the view its own vectors; the ends come as Roblox's.
local function draw(place: any, LeashView: any, leash: any, points: { vector })
	local a, b = points[1], points[#points]
	LeashView.update(
		leash,
		points,
		place.vector3(a.x, a.y, a.z),
		place.vector3(b.x, b.y, b.z),
		FRAME
	)
end

local function along(from: vector, to: vector): { vector }
	local out = {}
	for i = 1, POINTS do
		out[i] = from + (to - from) * ((i - 1) / (POINTS - 1))
	end
	return out
end

local function wound(): { vector }
	local out = {}
	for i = 1, POINTS do
		local a = (i - 1) * WOUND_STEP
		out[i] = vector.create(math.cos(a) * WOUND, 0.04 + i * 0.03, math.sin(a) * WOUND)
	end
	return out
end

-- The two ends of link k, in the leash's direction.
local function ends(leash: any, k: number): (any, any)
	local p = leash.links[k]
	local half = p.CFrame.RightVector * (p.Size.X / 2)
	return p.CFrame.Position - half, p.CFrame.Position + half
end

T.test("the leash runs unbroken from her collar to his hand", function()
	local place = Fake.place({})
	local LeashView, leash = leash_in(place)
	for name, points in
		{
			short = along(vector.create(0, 0.5, 0), vector.create(0.7, 0.9, 0)),
			reel = along(vector.create(0, 0.5, 0), vector.create(5, 0.9, 0)),
			stretched = along(vector.create(0, 0.5, 0), vector.create(5.9, 0.9, 0)),
			wound = wound(),
		} :: { [string]: { vector } }
	do
		draw(place, LeashView, leash, points)
		draw(place, LeashView, leash, points)
		local a, b = points[1], points[POINTS]
		local first, last = leash.links[1], leash.links[leash.used]
		local reach = first.Size.X
		T.ok(
			(first.CFrame.Position - place.vector3(a.x, a.y, a.z)).Magnitude < reach,
			`{name}: starts at her collar`
		)
		T.ok(
			(last.CFrame.Position - place.vector3(b.x, b.y, b.z)).Magnitude < reach,
			`{name}: ends in his hand`
		)
		for k = 2, leash.used do
			local _, was = ends(leash, k - 1)
			local now = ends(leash, k)
			local way = leash.links[k].CFrame.RightVector
			T.ok((now - was):Dot(way) < 0.004, `{name}: no gap before link {k}`)
			T.ok((now - was).Magnitude < 0.09, `{name}: link {k} goes on from the last`)
		end
		for k = leash.used + 1, #leash.links do
			T.ok(leash.links[k].CFrame.Position.Y < -10, `{name}: link {k} is out of sight`)
		end
	end
end)

T.test("a leash wound round a pole is a smooth coil outside the iron", function()
	local place = Fake.place({})
	local LeashView, leash = leash_in(place)
	draw(place, LeashView, leash, wound())
	for k = 1, leash.used do
		local p = leash.links[k].CFrame.Position
		local r = math.sqrt(p.X * p.X + p.Z * p.Z)
		T.ok(r > 0.08 + THIN and r < WOUND + 0.02, `link {k} is {r} m from the middle`)
		if k > 1 then
			local turn =
				leash.links[k].CFrame.RightVector:Dot(leash.links[k - 1].CFrame.RightVector)
			T.ok(turn > math.cos(math.rad(45)), `no corner at link {k}`)
		end
	end
end)

T.test("a lamppost is slim enough for a leash round it to show", function()
	local solids = Layout.from_doc(Placa).solids
	local pieces = City.build(solids, false)
	local lamps = 0
	for _, s in solids do
		if s.kind.id == "lamppost" then
			lamps += 1
			for _, p in pieces do
				local x, z = p.at.x - s.center.x, p.at.z - s.center.z
				if p.shape == "cylinder" and p.at.y < 1.2 and math.sqrt(x * x + z * z) < 0.01 then
					T.ok(p.size.y / 2 + THIN < WOUND, `{p.name} leaves room for the leash`)
				end
			end
		end
	end
	T.ok(lamps == 4, "looked at the lampposts")
end)

T.test("a leash that slips off a pole is drawn in, not blinked in", function()
	local place = Fake.place({})
	local LeashView, leash = leash_in(place)
	-- Hooked round something 2.5 m off, then straight, from one frame to the next.
	local hooked, straight = {}, along(vector.create(0, 0.5, 0), vector.create(1, 0.5, 0))
	for i, p in straight do
		hooked[i] = p + vector.create(0, 0, 2.5 * (1 - math.abs(2 * p.x - 1)))
	end
	draw(place, LeashView, leash, hooked)
	draw(place, LeashView, leash, hooked)
	local mid = POINTS // 2
	local home = straight[mid]
	local was, fastest, frames = leash.at[mid], 0, 0
	repeat
		draw(place, LeashView, leash, straight)
		fastest = math.max(fastest, (leash.at[mid] - was).Magnitude / FRAME)
		was = leash.at[mid]
		frames += 1
	until (was - home).Magnitude < 0.1 or frames > 100
	T.ok(fastest < 40, `at most {fastest} m/s`)
	T.ok(frames >= 9 and frames <= 30, `home after {frames} frames`)
	-- A round putting the pair somewhere else is not a pull.
	draw(place, LeashView, leash, along(vector.create(20, 0.5, 0), vector.create(21, 0.5, 0)))
	T.ok(
		(leash.at[mid] - (home + vector.create(20, 0, 0))).Magnitude < 1e-6,
		"put elsewhere at once"
	)
end)

return T
