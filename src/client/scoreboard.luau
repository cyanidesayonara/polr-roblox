--!strict
-- The scoreboard between rounds: the round's name, who won, a row a dog
-- with a medal for the first three and this player's row picked out, what
-- comes next and how the bots will play, and the vote for the next round
-- (two buttons; 1 and 2 on a keyboard). A phone held sideways gets a wide board, the
-- rows on the left and the rest beside them, so it stays readable and the
-- vote stays big enough for a thumb.
local UiKit = require("./ui_kit")

local Scoreboard = {}

local WIDTH = 380
local ROW_H = 36
local TOP_H = 104
local MAX_ROWS = 8
-- Of the screen's height the board may take, and where its middle sits:
-- high enough to leave the round card's countdown strip free under it.
local SCREEN_SHARE = 0.66
local CENTER_Y = 0.42
local MEDALS = { UiKit.SAFFRON, UiKit.CREAM, UiKit.LOGO_RED }
-- The wide board, in px.
local WIDE = {
	width = 620,
	height = 264,
	share = 0.97, -- of the screen it may take
	row_h = 26,
	top = 42, -- under the strip
	split = 338, -- where the right column starts
	choice_h = 52,
	choice_gap = 6,
}
local VOTE_H = 52 -- px: the vote's buttons and the gap above them

export type Row = { name: string, points: number, own: boolean }

-- The vote for the next round: the two rounds' names, their votes and
-- which this player picked (0 for neither).
export type VoteData = { names: { string }, counts: { number }, mine: number }

export type Data = {
	title: string, -- the round, in capitals
	heading: string, -- who won
	sub: string?, -- a line under it
	rows: { Row },
	footer: { string }, -- what is next, the bots
	vote: VoteData?,
}

export type Board = {
	gui: ScreenGui,
	frame: Frame,
	title: TextLabel,
	heading: TextLabel,
	sub: TextLabel,
	rows: Frame,
	footer: TextLabel,
	vote: Frame,
	choices: { TextButton },
	strokes: { UIStroke },
	on_vote: (k: number) -> (),
	scale: UIScale,
	shown: boolean,
	keep_clear: number, -- px at the bottom of the screen to leave free
	fit: number, -- the scale that fits this screen
	drawn: string, -- what the rows show, so they rebuild only on change
}

function Scoreboard.new(gui: ScreenGui): Board
	local frame =
		UiKit.panel(gui, "Scoreboard", UDim2.fromOffset(WIDTH, 300), UDim2.fromScale(0.5, CENTER_Y))
	frame.Visible = false
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.BackgroundColor3 = UiKit.SAFFRON
	strip.BorderSizePixel = 0
	strip.Size = UDim2.new(1, 0, 0, 34)
	UiKit.corner(strip, 18)
	strip.Parent = frame
	local title = UiKit.text(
		strip,
		"",
		UDim2.new(1, -24, 1, -6),
		UDim2.fromOffset(12, 3),
		22,
		UiKit.HEAD,
		UiKit.NAVY
	)
	local heading = UiKit.text(
		frame,
		"",
		UDim2.new(1, -32, 0, 34),
		UDim2.fromOffset(16, 40),
		28,
		UiKit.HEAD,
		UiKit.CREAM
	)
	local sub = UiKit.text(
		frame,
		"",
		UDim2.new(1, -32, 0, 22),
		UDim2.fromOffset(16, 74),
		16,
		UiKit.BODY,
		UiKit.TURQUOISE
	)
	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromOffset(16, TOP_H)
	rows.Size = UDim2.new(1, -32, 0, ROW_H * MAX_ROWS)
	rows.Parent = frame
	local footer = UiKit.text(
		frame,
		"",
		UDim2.new(1, -32, 0, 44),
		UDim2.fromOffset(16, 0),
		16,
		UiKit.BOLD,
		UiKit.CREAM
	)
	footer.TextYAlignment = Enum.TextYAlignment.Top
	local vote = Instance.new("Frame")
	vote.Name = "Vote"
	vote.BackgroundTransparency = 1
	vote.Size = UDim2.new(1, -32, 0, UiKit.TOUCH)
	vote.Visible = false
	vote.Parent = frame
	local choices: { TextButton } = {}
	local strokes: { UIStroke } = {}
	local b: Board
	for k = 1, 2 do
		local button = Instance.new("TextButton")
		button.Name = `Choice{k}`
		button.Size = UDim2.new(0.5, -5, 1, 0)
		button.Position = UDim2.new(if k == 1 then 0 else 0.5, if k == 1 then 0 else 5, 0, 0)
		button.BackgroundColor3 = UiKit.RAISED
		button.AutoButtonColor = true
		button.Font = UiKit.BOLD
		button.TextColor3 = UiKit.CREAM
		button.TextScaled = true
		button.TextWrapped = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = 16
		fit.Parent = button
		UiKit.pad(button, 6)
		UiKit.corner(button, 12)
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = UiKit.SAFFRON
		stroke.Thickness = 3
		stroke.Enabled = false
		stroke.Parent = button
		button.Activated:Connect(function()
			b.on_vote(k)
		end)
		button.Parent = vote
		table.insert(choices, button)
		table.insert(strokes, stroke)
	end
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	b = {
		gui = gui,
		frame = frame,
		title = title,
		heading = heading,
		sub = sub,
		rows = rows,
		footer = footer,
		vote = vote,
		choices = choices,
		strokes = strokes,
		on_vote = function(_k: number) end,
		scale = scale,
		shown = false,
		keep_clear = 0,
		fit = 1,
		drawn = "",
	}
	return b
end

local function row(parent: Frame, i: number, r: Row, row_h: number)
	local f = Instance.new("Frame")
	f.Name = `Row{i}`
	f.Size = UDim2.new(1, 0, 0, row_h - 4)
	f.Position = UDim2.fromOffset(0, (i - 1) * row_h)
	f.BackgroundColor3 = if r.own then UiKit.RAISED else UiKit.DEEP
	f.BackgroundTransparency = if r.own then 0 else 0.4
	f.BorderSizePixel = 0
	UiKit.corner(f, 10)
	if r.own then
		UiKit.stroke(f, UiKit.SAFFRON, 2, true)
	end
	local medal = Instance.new("TextLabel")
	local medal_px = math.min(24, row_h - 6)
	medal.Size = UDim2.fromOffset(medal_px, medal_px)
	medal.Position = UDim2.new(0, 6, 0.5, -medal_px / 2)
	medal.BackgroundColor3 = MEDALS[i] or UiKit.RAISED
	medal.BorderSizePixel = 0
	medal.Font = UiKit.HEAD
	medal.TextSize = 14
	medal.TextColor3 = if MEDALS[i] then UiKit.NAVY else UiKit.CREAM
	medal.Text = tostring(i)
	UiKit.corner(medal, 12)
	medal.Parent = f
	local inset = if row_h < ROW_H then 2 else 8
	local name = UiKit.text(
		f,
		r.name,
		UDim2.new(1, -110, 1, -inset),
		UDim2.fromOffset(40, inset / 2),
		18,
		if r.own then UiKit.BOLD else UiKit.BODY
	)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local points = UiKit.text(
		f,
		tostring(r.points),
		UDim2.new(0, 60, 1, -inset),
		UDim2.new(1, -68, 0, inset / 2),
		20,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	points.TextXAlignment = Enum.TextXAlignment.Right
	f.Parent = parent
end

-- The tall board: heading, rows, footer and vote, one under the other.
local function lay_tall(b: Board, n: number, footer_lines: number, vote: boolean)
	b.heading.Position = UDim2.fromOffset(16, 40)
	b.heading.Size = UDim2.new(1, -32, 0, 34)
	b.sub.Position = UDim2.fromOffset(16, 74)
	b.sub.Size = UDim2.new(1, -32, 0, 22)
	b.rows.Position = UDim2.fromOffset(16, TOP_H)
	b.rows.Size = UDim2.new(1, -32, 0, ROW_H * MAX_ROWS)
	local footer_y = TOP_H + n * ROW_H + 8
	b.footer.Position = UDim2.fromOffset(16, footer_y)
	b.footer.Size = UDim2.new(1, -32, 0, 44)
	local h = footer_y + 22 * math.max(1, footer_lines) + 16
	b.vote.Size = UDim2.new(1, -32, 0, UiKit.TOUCH)
	for k, button in b.choices do
		button.Size = UDim2.new(0.5, -5, 1, 0)
		button.Position = UDim2.new(if k == 1 then 0 else 0.5, if k == 1 then 0 else 5, 0, 0)
	end
	if vote then
		b.vote.Position = UDim2.fromOffset(16, h - 8)
		h += VOTE_H
	end
	b.frame.Size = UDim2.fromOffset(WIDTH, h)
	b.frame.Position = UDim2.fromScale(0.5, CENTER_Y)
	local view = UiKit.view_size(b.gui)
	b.fit = math.clamp(math.min(view.Y * SCREEN_SHARE / h, view.X * 0.9 / WIDTH), 0.5, 1.1)
end

-- The wide board: rows on the left, everything else on the right.
local function lay_wide(b: Board)
	local right = UDim2.new(1, -WIDE.split - 14, 0, 0)
	local function beside(o: GuiObject, y: number, h: number)
		o.Position = UDim2.fromOffset(WIDE.split, y)
		o.Size = right + UDim2.fromOffset(0, h)
	end
	b.rows.Position = UDim2.fromOffset(14, WIDE.top)
	b.rows.Size = UDim2.fromOffset(WIDE.split - 28, WIDE.row_h * MAX_ROWS)
	beside(b.heading, WIDE.top - 4, 30)
	beside(b.sub, WIDE.top + 26, 18)
	beside(b.footer, WIDE.top + 48, 40)
	beside(b.vote, WIDE.top + 94, 2 * WIDE.choice_h + WIDE.choice_gap)
	for k, button in b.choices do
		button.Size = UDim2.new(1, 0, 0, WIDE.choice_h)
		button.Position = UDim2.fromOffset(0, (k - 1) * (WIDE.choice_h + WIDE.choice_gap))
	end
	b.frame.Size = UDim2.fromOffset(WIDE.width, WIDE.height)
	b.frame.Position = UDim2.new(0.5, 0, 0.5, -b.keep_clear / 2)
	local view = UiKit.view_size(b.gui)
	local room = (view.Y - b.keep_clear) * WIDE.share
	b.fit = math.clamp(math.min(room / WIDE.height, view.X * WIDE.share / WIDE.width), 0.5, 1.1)
end

function Scoreboard.show(b: Board, d: Data)
	b.title.Text = d.title
	b.heading.Text = d.heading
	b.sub.Text = d.sub or ""
	b.footer.Text = table.concat(d.footer, "\n")
	local v = d.vote
	b.vote.Visible = v ~= nil
	if v then
		for k = 1, 2 do
			local word = if v.counts[k] == 1 then "vote" else "votes"
			b.choices[k].Text = `{k}  {v.names[k]}\n{v.counts[k]} {word}`
			b.strokes[k].Enabled = v.mine == k
			b.choices[k].BackgroundColor3 = if v.mine == k then UiKit.NAVY else UiKit.RAISED
		end
	end
	local n = math.min(#d.rows, MAX_ROWS)
	local wide = UiKit.is_short(b.gui)
	local key = { tostring(#d.footer), tostring(v ~= nil), tostring(wide), tostring(b.keep_clear) }
	for i = 1, n do
		local r = d.rows[i]
		table.insert(key, `{r.name}:{r.points}:{r.own}`)
	end
	local drawn = table.concat(key, "|")
	if drawn == b.drawn then
		return
	end
	b.drawn = drawn
	for _, c in b.rows:GetChildren() do
		c:Destroy()
	end
	for i = 1, n do
		row(b.rows, i, d.rows[i], if wide then WIDE.row_h else ROW_H)
	end
	if wide then
		lay_wide(b)
	else
		lay_tall(b, n, #d.footer, v ~= nil)
	end
	if b.shown then
		b.scale.Scale = b.fit
	end
end

-- Shows or hides the board with a pop.
function Scoreboard.set_visible(b: Board, on: boolean)
	if on == b.shown then
		return
	end
	b.shown = on
	b.frame.Visible = on
	if on then
		b.scale.Scale = b.fit * 0.8
		UiKit.tween(b.scale, 0.35, { Scale = b.fit }, Enum.EasingStyle.Back)
	end
end

return Scoreboard
