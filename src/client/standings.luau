--!strict
-- Who is ahead while a round runs: a small list on the left, best first,
-- each player a row that slides to its new place when the order changes.
-- Yours is always on it, the light one. Whoever leads alone has a gold disc,
-- as their name tag is gold. A phone has room for four.
local UiKit = require("./ui_kit")

local Standings = {}

local WIDE, ROW = 210, 26 -- px
local PHONE_WIDE, PHONE_ROW, PHONE_MOST = 146, 20, 4
local MOST = 8
local PAD = 4 -- px, over the first row and under the last
local LEFT = 14 -- px
-- Px from the top: under the goals' toast, or on a phone just under the bar.
local TOP, PHONE_TOP = 190, 6
-- On a phone narrower than this the first minute's hint reaches the list,
-- which goes under it.
local NARROW, NARROW_TOP = 700, 48
local NAME_PX, PHONE_NAME_PX = 14, 13
local SLIDE = 0.3 -- s

export type Player = {
	id: number,
	points: number, -- what they are ranked by
	name: string,
	value: string?, -- what the row says, their points when nil
	color: Color3?, -- their team's
}

export type Line = { place: number, player: Player }

type Row = {
	frame: Frame,
	disc: Frame, -- behind the leader's place
	team: Frame, -- a bar in their team's color
	place: TextLabel,
	name: TextLabel,
	value: TextLabel,
	points: number,
}

export type Standings = {
	panel: Frame,
	gui: ScreenGui,
	own: number,
	rows: { [number]: Row },
	leader: number?, -- alone in the lead, or nil
}

-- Best first, at most `most` of them and always own, in the last row if
-- need be. Players level on points share a place and keep the order given.
function Standings.order(players: { Player }, own: number, most: number): { Line }
	local seat: { [number]: number } = {}
	for i, p in players do
		seat[p.id] = i
	end
	local sorted = table.clone(players)
	table.sort(sorted, function(a, b)
		if a.points ~= b.points then
			return a.points > b.points
		end
		return seat[a.id] < seat[b.id]
	end)
	local lines: { Line } = {}
	for i, p in sorted do
		local above = lines[i - 1]
		local place = if above and above.player.points == p.points then above.place else i
		table.insert(lines, { place = place, player = p })
	end
	local out: { Line } = {}
	for i, line in lines do
		if i <= most then
			table.insert(out, line)
		elseif line.player.id == own then
			out[most] = line
		end
	end
	return out
end

function Standings.new(gui: ScreenGui, own: number): Standings
	local panel = Instance.new("Frame")
	panel.Name = "Standings"
	panel.BackgroundColor3 = UiKit.NAVY
	panel.BackgroundTransparency = 0.25
	panel.BorderSizePixel = 0
	panel.Visible = false
	UiKit.corner(panel, 10)
	panel.Parent = gui
	return { panel = panel, gui = gui, own = own, rows = {}, leader = nil }
end

local function new_row(view: Standings, id: number): Row
	local mine = id == view.own
	local frame = Instance.new("Frame")
	frame.Name = "Row"
	frame.BackgroundColor3 = UiKit.CREAM
	frame.BackgroundTransparency = if mine then 0.05 else 1
	frame.BorderSizePixel = 0
	UiKit.corner(frame, 7)
	local color = if mine then UiKit.NAVY else UiKit.CREAM
	local disc = Instance.new("Frame")
	disc.Name = "Leader"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.new(0, 17, 0.5, 0)
	disc.Size = UDim2.fromOffset(18, 18)
	disc.BackgroundColor3 = UiKit.SAFFRON
	disc.BorderSizePixel = 0
	UiKit.corner(disc, 9)
	disc.Parent = frame
	local team = Instance.new("Frame")
	team.Name = "Team"
	team.Position = UDim2.new(0, 1, 0.5, -7)
	team.Size = UDim2.fromOffset(4, 14)
	team.BorderSizePixel = 0
	UiKit.corner(team, 2)
	team.Parent = frame
	local function label(size: UDim2, at: UDim2, align: Enum.TextXAlignment): TextLabel
		local l = UiKit.text(frame, "", size, at, 15, UiKit.BOLD, color)
		l.TextXAlignment = align
		return l
	end
	local place = label(UDim2.new(0, 20, 1, 0), UDim2.fromOffset(7, 0), Enum.TextXAlignment.Center)
	local name = label(UDim2.new(1, -75, 1, 0), UDim2.fromOffset(31, 0), Enum.TextXAlignment.Left)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextScaled = false
	local value = label(UDim2.new(0, 40, 1, 0), UDim2.new(1, -45, 0, 0), Enum.TextXAlignment.Right)
	frame.Parent = view.panel
	return {
		frame = frame,
		disc = disc,
		team = team,
		place = place,
		name = name,
		value = value,
		points = 0,
	}
end

function Standings.update(view: Standings, players: { Player })
	local short = UiKit.is_short(view.gui)
	local high = if short then PHONE_ROW else ROW
	local lines = Standings.order(players, view.own, if short then PHONE_MOST else MOST)
	local first, second = lines[1], lines[2]
	view.leader = if first
			and first.player.points > 0
			and not (second and second.place == 1)
		then first.player.id
		else nil
	local seen: { [number]: boolean } = {}
	for i, line in lines do
		local p = line.player
		seen[p.id] = true
		local at = UDim2.fromOffset(3, PAD + (i - 1) * high)
		local row = view.rows[p.id]
		if row == nil then
			row = new_row(view, p.id)
			view.rows[p.id] = row
			row.frame.Position = at
			row.points = p.points
		elseif row.frame:GetAttribute("At") ~= i then
			UiKit.tween(row.frame, SLIDE, { Position = at })
		end
		row.frame:SetAttribute("At", i)
		row.frame.Size = UDim2.new(1, -6, 0, high - 1)
		-- Nobody has a place before the first point.
		row.place.Text = if first.player.points > 0 then tostring(line.place) else "-"
		local leads = p.id == view.leader
		row.disc.Visible = leads
		row.place.TextColor3 = if leads then UiKit.NAVY else row.name.TextColor3
		row.team.Visible = p.color ~= nil
		row.team.BackgroundColor3 = p.color or UiKit.CREAM
		row.name.Text = p.name
		row.name.TextSize = if short then PHONE_NAME_PX else NAME_PX
		row.value.Text = p.value or tostring(p.points)
		if p.points > row.points then
			-- A flash as the points come in.
			row.value.TextColor3 = UiKit.LEAF
			UiKit.tween(row.value, 0.9, { TextColor3 = row.name.TextColor3 })
		end
		row.points = p.points
	end
	for id, row in view.rows do
		if not seen[id] then
			row.frame:Destroy()
			view.rows[id] = nil
		end
	end
	local wide = if short then PHONE_WIDE else WIDE
	view.panel.Size = UDim2.fromOffset(wide, 2 * PAD + #lines * high)
	local narrow = UiKit.view_size(view.gui).X < NARROW
	local top = if not short then TOP elseif narrow then NARROW_TOP else PHONE_TOP
	view.panel.Position = UDim2.fromOffset(LEFT, top)
end

-- Every frame: on, when a round runs and nothing covers the left side. One
-- dog alone has nobody to be ahead of.
function Standings.fit(view: Standings, on: boolean)
	view.panel.Visible = on and next(view.rows, (next(view.rows))) ~= nil
end

return Standings
