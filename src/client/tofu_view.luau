--!strict
-- Draws Tofu the cat (src/client/city/tofu.luau): sitting tall with her
-- tail flicking, stretched out in a dart, or napping in her basket.
local Piece = require("./city/piece")
local SoftShadow = require("./soft_shadow")
local Tofu = require("./city/tofu")

local TofuView = {}

local SIT = math.rad(32) -- how far her body tips up
local SIT_DROP = 0.07 -- m her haunches come down
local GALLOP = 9 -- rad of leg swing per m run
local SWING = 0.9 -- rad
local SCALE = 1.25 -- a little over life, to read from the play camera
local EASE = 14 -- 1/s between poses
local BLINK_EVERY, BLINK = 3.7, 0.14 -- s

type Held = { part: BasePart, offset: CFrame }

export type TofuView = {
	cat: Tofu.Tofu,
	body: { Held },
	head: { Held },
	eyes: { Held },
	legs: { Held },
	tail: { Held },
	shade: { SoftShadow.Layer },
	clock: number,
	sit: number, -- 0 standing to 1 sitting
	nap: number, -- 0 to 1
	yaw: number,
}

local function v3(v: vector): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

local function held(folder: Instance, p: Piece.Piece, from: vector?): Held
	local part = Instance.new("Part")
	part.Name = p.name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromHex(p.color)
	part.Size = v3(p.size * SCALE)
	part.Parent = folder
	return { part = part, offset = CFrame.new(v3((p.at - (from or vector.zero)) * SCALE)) }
end

function TofuView.new(parent: Instance): TofuView
	local folder = Instance.new("Folder")
	folder.Name = "Tofu"
	folder.Parent = parent
	local b = Tofu.build()
	local function all(list: { Piece.Piece }, from: vector?): { Held }
		local out = {}
		for i, p in list do
			out[i] = held(folder, p, from)
		end
		return out
	end
	local home = Tofu.ROUTE[#Tofu.ROUTE]
	for _, h in all(b.basket) do
		h.part.CFrame = CFrame.new(home.at.x, home.at.y - 0.04, home.at.z) * h.offset
	end
	local legs = {}
	for i = 1, #Tofu.LEGS do
		legs[i] = held(folder, b.leg)
	end
	return {
		cat = Tofu.new(),
		body = all(b.body, Tofu.HIP),
		head = all(b.head),
		eyes = all(b.eyes),
		legs = legs,
		tail = all(b.tail),
		shade = SoftShadow.new(folder, "cat_shade", 0.28, 0.6, 0),
		clock = 0,
		sit = 1,
		nap = 0,
		yaw = 0,
	}
end

-- Where her parts go this frame, for one BulkMoveTo.
local moved: { BasePart } = {}
local frames: { CFrame } = {}

local function move(p: BasePart, to: CFrame)
	table.insert(moved, p)
	table.insert(frames, to)
end

local function put(list: { Held }, at: CFrame)
	for _, h in list do
		move(h.part, at * h.offset)
	end
end

-- One frame; returns what Tofu.step does.
function TofuView.update(view: TofuView, dt: number, dogs: { vector }): (number?, boolean)
	local cat = view.cat
	local by, home = Tofu.step(cat, dt, dogs)
	view.clock += dt
	local t = view.clock
	local k = 1 - math.exp(-EASE * dt)
	table.clear(moved)
	table.clear(frames)
	view.sit += ((if cat.mode == "sit" then 1 else 0) - view.sit) * k
	view.nap += ((if cat.mode == "nap" then 1 else 0) - view.nap) * k
	local want = math.atan2(-cat.facing.x, -cat.facing.z)
	view.yaw += ((want - view.yaw + math.pi) % (2 * math.pi) - math.pi) * k

	local running = cat.mode == "dart"
	local breath = math.sin(t * 1.6) * 0.006
	-- Napping, her legs fold under her and she settles.
	local base = CFrame.new(v3(cat.at))
		* CFrame.Angles(0, view.yaw, 0)
		* CFrame.new(0, -0.1 * SCALE * view.nap + breath, 0)
	local hip = base
		* CFrame.new(0, (Tofu.HIP.y - SIT_DROP * view.sit) * SCALE, Tofu.HIP.z * SCALE)
		* CFrame.Angles(SIT * view.sit + (if cat.up then 0.25 else 0), 0, 0)
	put(view.body, hip)
	-- Down on the paving, even when she is up: most perches are narrower
	-- than it, and from there they hide it.
	put(view.shade, SoftShadow.ground(v3(cat.at), view.yaw))
	for i, h in view.legs do
		local at = Tofu.LEGS[i]
		local front = i <= 2
		local swing = if running
			then math.sin(cat.stride * GALLOP + (if front then 0 else 2.4) + i * 0.4) * SWING
			else 0
		-- Sitting, the front legs stand under her chest and the back ones
		-- lie along the seat.
		local root = CFrame.new(v3(at * SCALE))
		if front then
			root = root:Lerp(CFrame.new(at.x * SCALE, 0.23 * SCALE, -0.1 * SCALE), view.sit)
		else
			root = root:Lerp(
				CFrame.new(at.x * 1.5 * SCALE, 0.03 * SCALE, 0.13 * SCALE)
					* CFrame.Angles(math.rad(88), 0, 0),
				view.sit
			)
		end
		move(h.part, base * root * CFrame.Angles(swing, 0, 0) * h.offset)
	end

	local neck = (hip * CFrame.new(v3((Tofu.NECK - Tofu.HIP) * SCALE))).Position
	-- Now and then she tips her head; asleep, it rests on her paws.
	local tip = if math.sin(t * 0.7) > 0.8 then 0.22 else 0
	local head = CFrame.new(neck)
		* CFrame.Angles(0, view.yaw, 0)
		* CFrame.new(0, -0.11 * SCALE * view.nap, 0)
		* CFrame.Angles(-0.2 * view.nap, 0, tip * view.sit)
	put(view.head, head)
	local shut = view.nap > 0.5 or t % BLINK_EVERY < BLINK
	for _, h in view.eyes do
		local to = head * h.offset
		if h.part.Name == "cat_eye" then
			h.part.Transparency = if shut then 1 else 0
		elseif shut then
			-- A shut eye is her pupil laid flat, a dash.
			to *= CFrame.Angles(0, 0, math.pi / 2)
		end
		move(h.part, to)
	end

	-- The tail streams out behind her, flicks beside her when she sits and
	-- wraps round her asleep.
	local root = hip * CFrame.new(v3((Tofu.TAIL_ROOT - Tofu.HIP) * SCALE))
	local at = base * CFrame.new(0, 0.05 * SCALE, 0.2 * SCALE)
	at = root:Lerp(at, view.sit)
	at = CFrame.new(at.Position) * CFrame.Angles(0, view.yaw, 0)
	local flick = math.sin(t * 2.2) * 0.16
	for i, h in view.tail do
		local curl = if running then 0.05 else 0.1 * view.sit
		local side = flick * view.sit
			+ 0.55 * view.nap
			+ (if i > 1 then 0.2 * view.sit else 0.5 * view.sit)
		at *= CFrame.Angles(curl, side, 0)
		move(h.part, at * h.offset)
		at *= CFrame.new(0, 0, Tofu.TAIL_LONG * SCALE)
	end
	workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	return by, home
end

return TofuView
