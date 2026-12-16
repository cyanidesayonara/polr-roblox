--!strict
-- Square football on the plaça (docs/rounds/square-football.md): the ball
-- and the two goals, shown only while a football round is on. Team 1 (Red)
-- defends the north goal, team 2 (Blue) the south one; each goal wears its
-- defenders' color. The server sends the ball 10 times a second with its
-- velocity; between messages it rolls on from there and eases onto each new
-- one, turning as it rolls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local BallSim = require(Sim:WaitForChild("ball_sim"))
local FootballRound = require(Sim:WaitForChild("football_round"))

local FootballView = {
	TEAM_NAMES = { "Red", "Blue" },
	TEAM_COLORS = { Color3.fromHex("#d63a2f"), Color3.fromHex("#2f6fd6") },
}

local BALL_WHITE = Color3.fromHex("#f4f1ea")
local POST = 0.12 -- m, a post's thickness
local BAR = 1.4 -- m, the crossbar's height
local LINE = 0.04 -- m, a painted line's height
local EASE = 15 -- 1/s onto the server's ball
local AHEAD_MAX = 0.25 -- s a message's ball is rolled on, at most

export type FootballView = {
	ball: Part,
	band: Part,
	goals: { Model },
	on: boolean,
	shown_at: vector, -- the ball the server last sent
	shown_v: vector,
	age: number, -- s since that message
	at: Vector3, -- the drawn ball's middle
	turn: CFrame, -- how far it has rolled
}

local function part(parent: Instance, name: string, size: Vector3, color: Color3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- A goal mouth for team t's defenders: two posts and a bar on the goal
-- line, and the box painted back to the wall.
local function goal(parent: Instance, t: number): Model
	local m = Instance.new("Model")
	m.Name = `Goal{FootballView.TEAM_NAMES[t]}`
	local color = FootballView.TEAM_COLORS[t]
	local line = if t == 1 then FootballRound.NORTH_LINE else FootballRound.SOUTH_LINE
	local wall = if t == 1 then 4.2 else 35.8
	local x0 = FootballRound.MOUTH_X
	local half = FootballRound.MOUTH_HALF
	for _, side in { -1, 1 } do
		part(
			m,
			"Post",
			Vector3.new(POST, BAR, POST),
			color,
			CFrame.new(x0 + side * half, BAR / 2, line)
		)
		local depth = math.abs(line - wall)
		part(
			m,
			"SideLine",
			Vector3.new(0.1, LINE, depth),
			color,
			CFrame.new(x0 + side * half, LINE / 2 + 0.01, (line + wall) / 2)
		)
	end
	part(m, "Bar", Vector3.new(half * 2 + POST, POST, POST), color, CFrame.new(x0, BAR, line))
	part(
		m,
		"GoalLine",
		Vector3.new(half * 2, LINE, 0.1),
		color,
		CFrame.new(x0, LINE / 2 + 0.01, line)
	)
	m.Parent = parent
	return m
end

function FootballView.new(parent: Instance): FootballView
	local ball = part(
		parent,
		"Football",
		Vector3.one * (BallSim.RADIUS * 2),
		BALL_WHITE,
		CFrame.new(FootballRound.KICKOFF.x, BallSim.RADIUS, FootballRound.KICKOFF.z)
	)
	ball.Shape = Enum.PartType.Ball
	-- A band round it, so its roll shows.
	local band = part(
		ball,
		"Band",
		Vector3.new(0.14, BallSim.RADIUS * 2.02, BallSim.RADIUS * 2.02),
		FootballView.TEAM_COLORS[1]:Lerp(FootballView.TEAM_COLORS[2], 0.5),
		ball.CFrame
	)
	band.Shape = Enum.PartType.Cylinder
	local view: FootballView = {
		ball = ball,
		band = band,
		goals = { goal(parent, 1), goal(parent, 2) },
		on = true,
		shown_at = FootballRound.KICKOFF,
		shown_v = vector.zero,
		age = 0,
		at = Vector3.new(FootballRound.KICKOFF.x, BallSim.RADIUS, FootballRound.KICKOFF.z),
		turn = CFrame.identity,
	}
	FootballView.show(view, false)
	return view
end

local function set_visible(inst: Instance, on: boolean)
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = if on then 0 else 1
		end
	end
	if inst:IsA("BasePart") then
		inst.Transparency = if on then 0 else 1
	end
end

-- on: a football round is being played (or its scoreboard shows).
function FootballView.show(view: FootballView, on: boolean)
	if view.on == on then
		return
	end
	view.on = on
	set_visible(view.ball, on)
	for _, g in view.goals do
		set_visible(g, on)
	end
end

-- shown: FootballHost.read's table.
function FootballView.update(view: FootballView, shown: any)
	view.shown_at = shown.ball
	view.shown_v = shown.ball_v
	view.age = 0
end

-- Every frame: the ball rolls on from the last message and eases onto it.
function FootballView.render(view: FootballView, dt: number)
	if not view.on then
		return
	end
	view.age += dt
	local ahead = math.min(view.age, AHEAD_MAX)
	local p = view.shown_at + view.shown_v * ahead
	local want = Vector3.new(p.x, BallSim.RADIUS, p.z)
	local was = view.at
	view.at = was:Lerp(want, 1 - math.exp(-EASE * dt))
	local step = view.at - was
	local flat = Vector3.new(step.X, 0, step.Z)
	local d = flat.Magnitude
	if d > 1e-4 then
		local axis = Vector3.new(0, 1, 0):Cross(flat.Unit)
		view.turn = CFrame.fromAxisAngle(axis, d / BallSim.RADIUS) * view.turn
	end
	view.ball.CFrame = CFrame.new(view.at) * view.turn
	view.band.CFrame = view.ball.CFrame
end

return FootballView
