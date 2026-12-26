--!strict
-- Square football on screen (docs/rounds/square-football.md): the ball,
-- which the server owns and sends ten times a second, rolled on between
-- messages the way BallSim slows it and eased onto each new message; the
-- teams' colors; a GOL! stamp, a burst and a cheer for every goal, a thud
-- for a kick.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local BallSim = require(Sim:WaitForChild("ball_sim"))
local FootballRound = require(Sim:WaitForChild("football_round"))

local SoftShadow = require("./soft_shadow")
local Sounds = require("./sounds")
local UiKit = require("./ui_kit")

local FootballView = {}

local SETTLE = 10 -- 1/s: how fast a correction fades
local SNAP = 3 -- m: a correction this big is jumped (a drop at kick-off)
local GOL_SECONDS = 2.2
local FOOTING = 1.1 -- m across, for its soft shadow
local BALL_CREAM = Color3.fromHex("#f4f1ea")
local STRIPES = { Color3.fromHex("#e5487a"), Color3.fromHex("#1fc9b7") }

export type FootballView = {
	model: Model,
	parent: Instance,
	ball: BasePart,
	stripes: { BasePart },
	shade: { SoftShadow.Layer },
	gui: ScreenGui,
	gol: TextLabel,
	on: boolean,
	-- The newest message: where the ball was, how fast, and when.
	at: Vector3,
	velocity: Vector3,
	since: number,
	err: Vector3, -- what is drawn minus what is predicted, fading
	drawn: Vector3,
	spin: CFrame,
	teams: { [number]: number }, -- player id: team
}

local function part(parent: Instance, name: string, color: Color3, shape: Enum.PartType): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

function FootballView.new(world: Instance, player_gui: Instance): FootballView
	local model = Instance.new("Model")
	model.Name = "Football"
	local d = BallSim.RADIUS * 2
	local ball = part(model, "ball", BALL_CREAM, Enum.PartType.Ball)
	ball.Size = Vector3.new(d, d, d)
	-- Two painted bands, crossed, so the roll shows.
	local stripes = {}
	for i, c in STRIPES do
		local s = part(model, `stripe_{i}`, c, Enum.PartType.Cylinder)
		local sd = d + 0.02 + (i - 1) * 0.01
		s.Size = Vector3.new(0.16, sd, sd)
		table.insert(stripes, s)
	end
	local shade = SoftShadow.new(model, "ball_shade", FOOTING, FOOTING, 0)
	model.Parent = world
	local gui = Instance.new("ScreenGui")
	gui.Name = "Football"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local gol = UiKit.text(
		gui,
		"GOAL!",
		UDim2.fromOffset(420, 140),
		UDim2.fromScale(0.5, 0.3),
		120,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	gol.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.stroke(gol, UiKit.NAVY, 6)
	gol.Visible = false
	gui.Parent = player_gui
	local view: FootballView = {
		model = model,
		parent = world,
		ball = ball,
		stripes = stripes,
		shade = shade,
		gui = gui,
		gol = gol,
		on = false,
		at = Vector3.new(FootballRound.KICKOFF.x, 0, FootballRound.KICKOFF.z),
		velocity = Vector3.zero,
		since = os.clock(),
		err = Vector3.zero,
		drawn = Vector3.new(FootballRound.KICKOFF.x, 0, FootballRound.KICKOFF.z),
		spin = CFrame.identity,
		teams = {},
	}
	FootballView.show(view, false)
	return view
end

-- on: a Square football round is being played (or its scoreboard shows).
function FootballView.show(view: FootballView, on: boolean)
	view.on = on
	view.model.Parent = if on then view.parent else nil
	if not on then
		table.clear(view.teams)
		view.gol.Visible = false
	end
end

-- Where the ball rolls to t seconds after a message, as BallSim slows it.
local function predicted(view: FootballView, t: number): Vector3
	local k = BallSim.DRAG
	local travel = (1 - math.exp(-k * t)) / k
	local p = view.at + view.velocity * travel
	local lo = FootballRound.NORTH_WALL + BallSim.RADIUS
	local hi = FootballRound.SOUTH_WALL - BallSim.RADIUS
	return Vector3.new(math.clamp(p.X, lo, hi), p.Y, math.clamp(p.Z, lo, hi))
end

local function stamp(view: FootballView, team: number, own: boolean)
	local label = view.gol
	label.Text = if own then "GOAL! YOURS!" else `GOAL! {FootballRound.NAMES[team] or ""}`
	label.TextColor3 = if team == 2 then UiKit.TURQUOISE else UiKit.SAFFRON
	label.Visible = true
	label.Rotation = -12
	local s = label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = label
	s.Scale = 1.9
	UiKit.tween(s, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	UiKit.tween(label, 0.4, { Rotation = -4 }, Enum.EasingStyle.Back)
	local shown = label.Text
	task.delay(GOL_SECONDS, function()
		if label.Text == shown then
			label.Visible = false
		end
	end)
end

-- A message (FootballHost.read's table); own: this player's id. Returns
-- the team that just scored and whether this player scored it.
function FootballView.receive(view: FootballView, s: any, own: number): (number, boolean)
	for _, p in s.players do
		view.teams[p.id] = p.team
	end
	local was = predicted(view, os.clock() - view.since) + view.err
	view.at = Vector3.new(s.ball.x, s.ball.y, s.ball.z)
	view.velocity = Vector3.new(s.velocity.x, 0, s.velocity.z)
	view.since = os.clock()
	local jump = was - view.at
	view.err = if jump.Magnitude < SNAP then jump else Vector3.zero
	if s.kicked then
		Sounds.play("pickup", view.at)
	end
	local goal = s.goal
	if goal then
		local mine = goal.by == own and own ~= 0
		stamp(view, goal.team, mine)
		Sounds.play("big_pickup")
		return goal.team, mine
	end
	return 0, false
end

-- The color of player id's team, nil when not playing.
function FootballView.team_color(view: FootballView, id: number, colors: { Color3 }): Color3?
	if not view.on then
		return nil
	end
	local t = view.teams[id]
	return if t then colors[t] else nil
end

-- Where the ball is drawn now.
function FootballView.ball_at(view: FootballView): Vector3
	return view.drawn
end

function FootballView.update(view: FootballView, dt: number)
	if not view.on then
		return
	end
	view.err *= math.exp(-SETTLE * dt)
	local p = predicted(view, os.clock() - view.since) + view.err
	local moved = Vector3.new(p.X - view.drawn.X, 0, p.Z - view.drawn.Z)
	view.drawn = p
	local l = moved.Magnitude
	if l > 1e-4 then
		-- Rolling: about the axis across its travel (up crossed with the
		-- travel), by the arc it covered.
		local axis = Vector3.new(moved.Z / l, 0, -moved.X / l)
		view.spin = CFrame.fromAxisAngle(axis, l / BallSim.RADIUS) * view.spin
	end
	local at = CFrame.new(p + Vector3.new(0, BallSim.RADIUS, 0)) * view.spin
	local ground = SoftShadow.ground(p, 0)
	local cfs = {
		at,
		at * CFrame.Angles(0, 0, math.pi / 2),
		at * CFrame.Angles(0, math.pi / 2, math.pi / 2),
		ground * view.shade[1].offset,
		ground * view.shade[2].offset,
	}
	workspace:BulkMoveTo(
		{ view.ball, view.stripes[1], view.stripes[2], view.shade[1].part, view.shade[2].part },
		cfs,
		Enum.BulkMoveMode.FireCFrameChanged
	)
end

return FootballView
