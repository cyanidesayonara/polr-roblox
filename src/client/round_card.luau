--!strict
-- What a round is, said before it starts: in the scoreboard's last seconds
-- a countdown under the next round's name, then as play begins a card with
-- the round's name, its goal and three two-word chips for readers of any
-- age, and a GO stamp. Words only, from the dog's side.
local UiKit = require("./ui_kit")

local RoundCard = {}

local COUNT_FROM = 3 -- s left on the scoreboard when the countdown shows
local COUNT_ROW = 72 -- px tall, the countdown strip under the board
local CARD_SECONDS = 2.8
-- Of the screen: over your pair, who are in its middle; on a phone, clear of
-- the banner.
local CARD_Y, SHORT_CARD_Y = 0.27, 0.63
local CARD_MOST = 0.95 -- times its size, on the biggest screens
local GO_DELAY = 0.3 -- s after the card lands

type Info = { name: string, goal: string, chips: { { string } }, color: Color3 }

-- By round kind, as the Round remote names them.
local ROUNDS: { [string]: Info } = {
	F = {
		name = "FETCH FRENZY",
		goal = "Dig up treasure. Grab the big sticks.",
		chips = { { "PLANT", "to dig" }, { "BARK", "to sniff" }, { "STICK", "is 3 pts" } },
		color = UiKit.TURQUOISE,
	},
	T = {
		name = "TAG",
		goal = "Bump collars to pass it on. Don't be it at the end.",
		chips = { { "BUMP", "to tag" }, { "WRAP", "is +5" }, { "BARK", "stops humans" } },
		color = UiKit.MAGENTA,
	},
	K = {
		name = "TANGLE",
		goal = "Cross their leashes and hold the knot.",
		chips = { { "CROSS", "a leash" }, { "PLANT", "to hold" }, { "SPLASH", "is +10" } },
		color = UiKit.SAFFRON,
	},
	B = {
		name = "SQUARE FOOTBALL",
		goal = "SOL against MAR. Push the ball into their goal.",
		chips = { { "BUMP", "to push" }, { "BARK", "to kick" }, { "WHIRL", "power shot" } },
		color = UiKit.LEAF,
	},
	L = {
		name = "THE LOOP",
		goal = "Tow your human round the square. Three laps wins.",
		chips = { { "PULL", "steady" }, { "TOO HARD", "he stops" }, { "BARK", "come on!" } },
		color = UiKit.CORAL,
	},
	P = {
		name = "RED LIGHT, GREEN LIGHT",
		goal = "Walk your human to the wall. Freeze when Grandma turns.",
		chips = { { "BARK", "he stops" }, { "PLANT", "to brace" }, { "MOVE", "and back you go" } },
		color = UiKit.MAGENTA,
	},
	N = {
		name = "CHRISTMAS LOG",
		goal = "Bark by the log so it drops gifts. Carry them home.",
		chips = { { "BARK", "by the log" }, { "GRAB", "a gift" }, { "BOX", "is 3 pts" } },
		color = UiKit.LEAF,
	},
}

export type Card = {
	gui: ScreenGui,
	card: Frame,
	name: TextLabel,
	goal: TextLabel,
	chips: { { word: TextLabel, sub: TextLabel, box: Frame } },
	big: TextLabel, -- the countdown
	go: TextLabel, -- stamped on the card's corner
	next_line: TextLabel,
	scale: UIScale,
	kind: string,
	phase: string,
	shown_count: number,
	shown_id: number, -- which showing of the card is current
}

function RoundCard.new(player_gui: Instance): Card
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "RoundCard"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	local card = UiKit.panel(gui, "Card", UDim2.fromOffset(460, 230), UDim2.fromScale(0.5, CARD_Y))
	card.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local name = UiKit.text(
		card,
		"",
		UDim2.new(1, -40, 0, 54),
		UDim2.fromOffset(20, 16),
		46,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	UiKit.stroke(name, UiKit.DEEP, 3)
	local goal = UiKit.text(
		card,
		"",
		UDim2.new(1, -40, 0, 46),
		UDim2.fromOffset(20, 72),
		20,
		UiKit.BOLD,
		UiKit.CREAM
	)
	local chips = {}
	for i = 1, 3 do
		local box = Instance.new("Frame")
		box.Size = UDim2.new(1 / 3, -14, 0, 76)
		box.Position = UDim2.new((i - 1) / 3, 10, 0, 134)
		box.BackgroundColor3 = UiKit.RAISED
		box.BorderSizePixel = 0
		UiKit.corner(box, 12)
		box.Parent = card
		local word = UiKit.text(
			box,
			"",
			UDim2.new(1, -12, 0, 34),
			UDim2.fromOffset(6, 8),
			28,
			UiKit.HEAD,
			UiKit.CREAM
		)
		local sub = UiKit.text(
			box,
			"",
			UDim2.new(1, -12, 0, 24),
			UDim2.fromOffset(6, 44),
			17,
			UiKit.BOLD,
			UiKit.CREAM
		)
		table.insert(chips, { word = word, sub = sub, box = box })
	end
	local go = UiKit.text(
		card,
		"GO!",
		UDim2.fromOffset(150, 76),
		UDim2.new(1, 24, 0, -34),
		70,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	go.AnchorPoint = Vector2.new(1, 0)
	go.ZIndex = 5
	go.Visible = false
	UiKit.stroke(go, UiKit.NAVY, 5)
	-- The countdown sits in a strip under the scoreboard, not over it:
	-- "Next: TAG" to the left of the middle, the number to its right.
	local big = UiKit.text(
		gui,
		"",
		UDim2.fromOffset(110, COUNT_ROW),
		UDim2.new(0.5, 8, 1, -COUNT_ROW / 2 - 12),
		COUNT_ROW,
		UiKit.HEAD,
		UiKit.SAFFRON
	)
	big.AnchorPoint = Vector2.new(0, 0.5)
	big.TextXAlignment = Enum.TextXAlignment.Left
	UiKit.stroke(big, UiKit.NAVY, 5)
	big.Visible = false
	local next_line = UiKit.text(
		gui,
		"",
		UDim2.fromOffset(300, COUNT_ROW * 0.5),
		UDim2.new(0.5, -8, 1, -COUNT_ROW / 2 - 12),
		30,
		UiKit.HEAD,
		UiKit.CREAM
	)
	next_line.AnchorPoint = Vector2.new(1, 0.5)
	next_line.TextXAlignment = Enum.TextXAlignment.Right
	UiKit.stroke(next_line, UiKit.NAVY, 3)
	next_line.Visible = false
	gui.Parent = player_gui
	return {
		gui = gui,
		card = card,
		name = name,
		goal = goal,
		chips = chips,
		big = big,
		go = go,
		next_line = next_line,
		scale = scale,
		kind = "",
		phase = "",
		shown_count = 0,
		shown_id = 0,
	}
end

-- Slams label in: big and tilted, settling to size.
local function slam(label: TextLabel, rest_rotation: number)
	label.Visible = true
	label.TextTransparency = 0
	label.Rotation = rest_rotation - 10
	local s = label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = label
	s.Scale = 1.8
	UiKit.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	UiKit.tween(label, 0.35, { Rotation = rest_rotation }, Enum.EasingStyle.Back)
end

local function stamp(c: Card, text: string, color: Color3)
	c.big.Text = text
	c.big.TextColor3 = color
	slam(c.big, 0)
end

local function show_card(c: Card, info: Info)
	c.name.Text = info.name
	c.name.TextColor3 = info.color
	c.goal.Text = info.goal
	for i, chip in c.chips do
		chip.word.Text = info.chips[i][1]
		chip.sub.Text = info.chips[i][2]
		chip.word.TextColor3 = info.color
	end
	local view = UiKit.view_size(c.gui)
	local fit = math.clamp(math.min(view.X * 0.92 / 460, view.Y * 0.6 / 230), 0.5, CARD_MOST)
	c.go.Visible = false
	c.card.Visible = true
	c.card.Position = UDim2.fromScale(0.5, if UiKit.is_short(c.gui) then SHORT_CARD_Y else CARD_Y)
	c.scale.Scale = fit * 0.7
	UiKit.tween(c.scale, 0.4, { Scale = fit }, Enum.EasingStyle.Back)
	c.shown_id += 1
	local id = c.shown_id
	task.delay(CARD_SECONDS, function()
		if c.card.Visible and c.shown_id == id then
			UiKit.tween(
				c.card,
				0.35,
				{ Position = UDim2.fromScale(0.5, -0.4) },
				Enum.EasingStyle.Quad
			)
			task.delay(0.4, function()
				if c.shown_id == id then
					c.card.Visible = false
				end
			end)
		end
	end)
end

-- Call with every Round message: kind ("F", "T", "K", "B", "L", "P" or "N"), its phase and
-- seconds left; next_kind names the round after a scoreboard.
function RoundCard.update(c: Card, kind: string, phase: string, left: number, next_name: string)
	local was_kind, was_phase = c.kind, c.phase
	c.kind, c.phase = kind, phase
	if phase == "scores" and left <= COUNT_FROM then
		local n = math.clamp(math.ceil(left - 1e-3), 1, COUNT_FROM)
		if n ~= c.shown_count then
			c.shown_count = n
			-- On a phone the board fills the screen and says it itself.
			if not UiKit.is_short(c.gui) then
				stamp(c, tostring(n), UiKit.CREAM)
				c.next_line.Text = `Next: {string.upper(next_name)}`
				c.next_line.Visible = true
			end
		end
		return
	end
	if phase == "playing" and (was_phase ~= "playing" or was_kind ~= kind) and was_phase ~= "" then
		c.shown_count = 0
		c.next_line.Visible = false
		local info = ROUNDS[kind]
		if info then
			show_card(c, info)
		end
		c.big.Visible = false
		task.delay(GO_DELAY, function()
			slam(c.go, 10)
		end)
		return
	end
	if phase ~= "scores" then
		c.big.Visible = false
		c.next_line.Visible = false
		c.shown_count = 0
	end
end

-- Shows the card for the round being played, for a player who joined into
-- it: they saw the title when it started.
function RoundCard.greet(c: Card)
	local info = ROUNDS[c.kind]
	if info and c.phase == "playing" then
		show_card(c, info)
	end
end

-- The words for a round kind, on demand (the menu's How to play).
function RoundCard.info(kind: string): Info?
	return ROUNDS[kind]
end

return RoundCard
