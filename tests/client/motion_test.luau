--!strict
-- How the figures move (src/client/human_motion.luau, dog_motion.luau): feet
-- stay on the ground, nothing snaps, and every pose finds its way back.
local Fake = require("../lib/fake_roblox") :: any
local Goals = require("../../src/sim/goals")
local T = require("../lib/t")

local FRAME = 1 / 60

type Walk = {
	speed: number, -- m/s, both of them along x
	flung: boolean?,
	planted: boolean?,
	stopped: boolean?,
	turning: number?, -- rad/s, to the left
}

-- A pair to walk about: go(how, seconds, each) plays it, calling each after
-- every frame.
local function pair(breed: string?): (any, (Walk, number, ((number) -> ())?, number?) -> ())
	local place = Fake.place({})
	local PairView = Fake.load(place, "src/client/pair_view.luau")
	local v3 = place.vector3
	local view = PairView.new(place.workspace, nil, nil, nil, breed)
	local x, z, heading = 5, 5, 0
	local function go(how: Walk, seconds: number, each: ((number) -> ())?, frame: number?)
		local dt = frame or FRAME
		for i = 1, math.round(seconds / dt) do
			heading += (how.turning or 0) * dt
			local fx, fz = math.cos(heading), -math.sin(heading)
			x += fx * how.speed * dt
			z += fz * how.speed * dt
			PairView.update(view, {
				dog_at = v3(x, 0, z),
				dog_facing = v3(fx, 0, fz),
				planted = how.planted == true,
				human_at = v3(x, 0, z + 3),
				human_facing = v3(fx, 0, fz),
				hand = v3(x - 0.45 * fx, 0.9, z + 3 - 0.45 * fz),
				tug_state = 0,
				flung = how.flung == true,
				stopped = how.stopped,
			}, dt)
			if each then
				each(i)
			end
		end
	end
	return view, go
end

-- The lowest corner of a part.
local function low(p: any): number
	local h, cf = p.Size / 2, p.CFrame
	return cf.Position.Y
		- math.abs(cf.RightVector.Y) * h.X
		- math.abs(cf.UpVector.Y) * h.Y
		- math.abs(cf.LookVector.Y) * h.Z
end

local function soles(view: any): number
	return math.min(low(view.human_legs[1].shoe), low(view.human_legs[2].shoe))
end

local function paws(view: any): number
	local least = math.huge
	for _, leg in view.dog_legs do
		least = math.min(least, low(leg.toe.part))
	end
	return least
end

T.test("your human's feet stay on the ground, walking, dragged and thrown", function()
	for _, how in
		{
			{ speed = 1.35 },
			{ speed = 4 },
			{ speed = 7, flung = true },
			{ speed = 0.5, flung = true },
			{ speed = 3, turning = 3 },
		} :: { Walk }
	do
		local view, go = pair()
		go(how, 0.6)
		go(how, 1.2, function(i)
			local y = soles(view)
			T.ok(y > -0.05 and y < 0.05, `{how.speed} m/s, frame {i}: his lowest shoe is at {y}`)
		end)
	end
end)

T.test("his knees bend as he goes, never backward, and hold his legs together", function()
	for _, how in
		{ { speed = 0 }, { speed = 1.35 }, { speed = 4 }, { speed = 7, flung = true } } :: { Walk }
	do
		local view, go = pair()
		local most = 0
		go(how, 2, function()
			for _, leg in view.human_legs do
				local thigh, shin = leg.part, leg.shin
				local a = thigh.CFrame.Position - thigh.CFrame.UpVector * (thigh.Size.Y / 2)
				local b = shin.CFrame.Position + shin.CFrame.UpVector * (shin.Size.Y / 2)
				T.ok(
					(a - b).Magnitude < 0.08,
					`{how.speed} m/s: the knee is {(a - b).Magnitude} apart`
				)
				-- The foot folds up behind him: the shin's top leans ahead.
				local bend = thigh.CFrame:VectorToObjectSpace(shin.CFrame.UpVector)
				T.ok(bend.Z < 0.01, `{how.speed} m/s: it bends the wrong way, {bend.Z}`)
				most = math.max(most, -bend.Z)
			end
		end)
		if how.speed == 0 then
			T.ok(most < 0.05, "straight as he stands")
		else
			T.ok(most > 0.3, `{how.speed} m/s: bent {most}`)
		end
	end
end)

T.test("he minds his phone, and looks round at his dog when she stops him", function()
	local view, go = pair()
	go({ speed = 0 }, 2)
	local head, body = view.human_head, view.human[1].part
	local down = head.CFrame.LookVector
	T.ok(down.Y < -0.2, `down at his phone ({down.Y})`)
	-- She is to his left (pair() stands her at z, him at z + 3, both facing x).
	go({ speed = 0, stopped = true }, 1.5)
	local at = body.CFrame:VectorToObjectSpace(head.CFrame.LookVector)
	T.ok(at.X < -0.6, `round to her ({at.X})`)
	T.ok(at.Y > down.Y + 0.05, "and up from the phone")
end)

T.test("her ears and tail trail a stop, and settle", function()
	for _, breed in Goals.DOGS do
		local view, go = pair(breed)
		local function ear(): number
			return view.dog_motion.ears_back.at
		end
		go({ speed = 6 }, 1.5)
		local blown = ear()
		T.ok(blown > 0.3, `{breed}: her ears are back at a run ({blown})`)
		local least = math.huge
		go({ speed = 0 }, 3, function()
			least = math.min(least, ear())
		end)
		T.ok(least < -0.05, `{breed}: they swing on past ({least})`)
		T.ok(math.abs(ear()) < 0.02, `{breed}: and hang still ({ear()})`)
	end
end)

T.test("he takes steps as long as the ground he covers", function()
	local view, go = pair()
	go({ speed = 1.35 }, 1)
	local from = view.human_motion.phase
	go({ speed = 1.35 }, 2)
	local steps = (view.human_motion.phase - from) / math.pi
	T.ok(steps > 2.8 and steps < 4.5, `{steps} steps in 2.7 m`)
end)

T.test("his phone is in his hand, and only jumps when he is thrown", function()
	local view, go = pair()
	local function gap(): number
		local arm = view.human_arm_r
		local a = arm.CFrame.Position + arm.CFrame.UpVector * (arm.Size.Y / 2)
		local b = arm.CFrame.Position - arm.CFrame.UpVector * (arm.Size.Y / 2)
		local at = view.human_phone.CFrame.Position
		return math.min((a - at).Magnitude, (b - at).Magnitude)
	end
	go({ speed = 1.35 }, 1.5, function()
		T.ok(gap() < 0.09, `{gap()} m from his hand as he walks`)
	end)
	local most = 0
	go({ speed = 6, flung = true }, 0.8, function()
		most = math.max(most, gap())
	end)
	T.ok(most > 0.12 and most < 0.24, `{most} m at most as he is thrown`)
	go({ speed = 0 }, 1.5)
	T.ok(gap() < 0.09, `{gap()} m from his hand after`)
end)

T.test("thrown, he tips forward, rocks back once he stops and stands up straight", function()
	local view, go = pair()
	local function lean(): number
		return math.deg(view.human_motion.pitch.at)
	end
	go({ speed = 1.35 }, 0.5)
	go({ speed = 7, flung = true }, 0.4)
	T.ok(lean() < -24, `tipped {lean()} degrees`)
	local back = -math.huge
	go({ speed = 0 }, 0.8, function()
		back = math.max(back, lean())
	end)
	T.ok(back > 3 and back < 16, `rocks back {back} degrees`)
	go({ speed = 0 }, 1.2)
	T.ok(math.abs(lean()) < 1, `ends {lean()} degrees off upright`)
end)

T.test("she digs in when she plants: quickly, not in one frame, and a bit too far", function()
	local view, go = pair()
	go({ speed = 4.5 }, 1)
	local deep = {}
	go({ speed = 0, planted = true }, 0.6, function()
		table.insert(deep, view.dog_motion.brace.at)
	end)
	T.ok(deep[1] < 0.3, `{deep[1]} after a frame`)
	T.ok(deep[8] > 0.75, `{deep[8]} after 8 frames`)
	T.ok(math.max(table.unpack(deep)) > 1.05, "digs in past it")
	T.near(deep[#deep], 1, 0.03, "and settles")
	go({ speed = 0 }, 0.6)
	T.near(view.dog_motion.brace.at, 0, 0.03, "and stands up again")
end)

T.test("every dog's paws stay on the ground, or just off it in a gallop", function()
	for _, dog in Goals.DOGS do
		local view, go = pair(dog.name)
		go({ speed = 0 }, 0.3)
		local rest = paws(view)
		for _, how in
			{
				{ speed = 1.4 },
				{ speed = 4.85 },
				{ speed = 0, planted = true },
				{ speed = 1.5, planted = true },
			} :: { Walk }
		do
			go(how, 0.8)
			go(how, 0.6, function(i)
				local y = paws(view) - rest
				T.ok(
					y > -0.07 and y < 0.1,
					`{dog.name} at {how.speed} m/s, frame {i}: her lowest paw is at {y}`
				)
			end)
		end
	end
end)

T.test("they lean into a turn, and her head turns first", function()
	local view, go = pair()
	go({ speed = 4.5, turning = 2.5 }, 1)
	T.ok(view.dog_motion.bank.at > math.rad(5), "she leans left in a left turn")
	T.ok(view.human_motion.roll.at > math.rad(2), "so does he")
	go({ speed = 4.5, turning = -2.5 }, 1)
	T.ok(view.dog_motion.bank.at < -math.rad(5), "and right in a right turn")
end)

T.test("no part of them jumps between frames, whatever they are at", function()
	local view, go = pair()
	local was: { [any]: any } = {}
	local function check(limit: number, what: string)
		return function()
			local dog, his = view.last_dog, view.last_human
			for _, d in view.folder:GetDescendants() do
				if d:IsA("BasePart") then
					local base = if string.sub(d.Name, 1, 5) == "human" then his else dog
					local at = d.CFrame.Position - base
					if was[d] then
						local by = (at - was[d]).Magnitude / FRAME
						T.ok(by < limit, `{what}: {d.Name} at {by} m/s about them`)
					end
					was[d] = at
				end
			end
		end
	end
	go({ speed = 0 }, 0.2, check(3, "standing"))
	go({ speed = 1.35 }, 1, check(6, "walking"))
	go({ speed = 4.85 }, 1, check(16, "running"))
	go({ speed = 0, planted = true }, 0.6, check(16, "planting"))
	go({ speed = 7, flung = true }, 0.7, check(16, "thrown"))
	go({ speed = 0 }, 1, check(16, "getting up"))
	go({ speed = 0 }, 2.6, check(6, "at her habit"))
	go({ speed = 0, planted = true }, 0.4, check(16, "from her habit to a plant"))
end)

T.test("a slow frame does not throw them about", function()
	local view, go = pair()
	go({ speed = 6, flung = true, turning = 4 }, 2, nil, 0.1)
	go({ speed = 0, planted = true }, 1, nil, 0.25)
	for _, s in
		{
			view.human_motion.pitch,
			view.human_motion.roll,
			view.dog_motion.bank,
			view.dog_motion.surge,
		}
	do
		T.ok(math.abs(s.at) < math.rad(45), `{math.deg(s.at)} degrees`)
	end
	T.ok(view.dog_motion.brace.at < 1.7, "her plant")
end)

return T
