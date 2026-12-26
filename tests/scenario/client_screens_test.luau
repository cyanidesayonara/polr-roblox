--!strict
-- What a player sees, on a desktop, two phones and a tablet: the real client
-- headless, laid out by tests/lib/fake_gui.luau and looked over by
-- tests/lib/gui_check.luau at the title, in play, on the scoreboard and on
-- every menu page. tools/photo.luau draws the same screens.
local Check = require("../lib/gui_check") :: any
local Fake = require("../lib/fake_roblox") :: any
local T = require("../lib/t")

local DEVICES = { "desktop", "a06", "iphone_se", "iphone", "ipad" }
local QUICK = { FetchRoundSeconds = 30, ScoreboardSeconds = 15 }

local function clean(place: any, moment: string)
	local faults = Check.faults(place)
	T.eq(#faults, 0, `{moment}: {table.concat(faults, "; ")}; faults`)
end

local function press(place: any, text: string)
	for _, d in place.player_gui:GetDescendants() do
		if d.ClassName == "TextButton" and string.find(d.Text, text, 1, true) == 1 then
			d.Activated:Fire()
			Fake.run(place, 0.5)
			return
		end
	end
	error(`no button starts with {text}`)
end

for _, device in DEVICES do
	T.test(`{device}: the title, play and the scoreboard`, function()
		local place = Fake.game({ device = device, configs = QUICK, can_invite = true })
		Fake.run(place, 2)
		clean(place, "the title")
		Fake.run(place, 5.5)
		clean(place, "the first round's card")
		Fake.run(place, 4)
		clean(place, "in play")
		place.player:SetAttribute("Watching", true)
		Fake.run(place, 0.2)
		clean(place, "watching a full square")
		place.player:SetAttribute("Watching", false)
		place.player:SetAttribute("Away", true)
		Fake.run(place, 0.2)
		clean(place, "away")
		place.player:SetAttribute("Away", false)
		place.net.GoalDone:FireServer("tio")
		while (place.net:GetAttribute("Vote") or "") == "" do
			Fake.run(place, 0.25)
		end
		Fake.run(place, 1)
		clean(place, "the winner's moment")
		Fake.run(place, 5)
		clean(place, "the scoreboard")
		Fake.run(place, 7)
		clean(place, "the countdown")
		Fake.run(place, 3.5)
		clean(place, "the next round's card")
	end)

	T.test(`{device}: every menu page`, function()
		local place = Fake.game({ device = device })
		Fake.run(place, 8)
		Fake.key(place, "M", true)
		Fake.key(place, "M", false)
		Fake.run(place, 0.5)
		clean(place, "the menu")
		for _, page in { "How to play", "Dog: ", "Goals  ", "Settings", "About" } do
			press(place, page)
			clean(place, page)
			press(place, "Back")
		end
	end)
end

-- The first minute's line, and what a phone's screen points at.
local function first_steps(place: any): (any, any, any)
	local controls = place.player_gui:FindFirstChild("LeashControls")
	local plant
	for _, b in controls and controls:GetChildren() or {} do
		if b.ClassName == "TextButton" and b.Text == "PLANT" then
			plant = b
		end
	end
	return place.player_gui:FindFirstChild("FirstSteps"):FindFirstChildOfClass("TextLabel"),
		controls and controls:FindFirstChild("Ghost"),
		plant
end

T.test("a new player on a phone is shown the stick, then Plant", function()
	local place = Fake.game({ device = "a06" })
	local label, ghost, plant = first_steps(place)
	Fake.run(place, 7.5)
	T.eq(label.Visible, false, "the round's card first")
	Fake.run(place, 4)
	T.eq(label.Text, "Slide your left thumb to run")
	T.eq(label.Position.Y.Offset, 6, "just under the top bar, off their dog")
	T.eq(ghost.Visible, true, "the stick shows itself")
	clean(place, "the first line")
	Fake.key(place, "W", true) -- the fake has no thumbs
	Fake.run(place, 1.2)
	Fake.key(place, "W", false)
	Fake.run(place, 1)
	T.eq(label.Text, "Hold PLANT to plant your paws")
	T.eq(ghost.Visible, false)
	T.eq(plant:FindFirstChildOfClass("UIStroke").Enabled, true, "Plant has a rim")
	clean(place, "the second line")
end)

T.test("someone with goals done before is shown nothing", function()
	local place = Fake.game({ device = "a06" })
	place.player:SetAttribute("Goals", "tag")
	local label, ghost = first_steps(place)
	local seen = false
	Fake.run(place, 14, function()
		seen = seen or label.Visible or ghost.Visible
	end)
	T.eq(seen, false)
end)

T.test("on a phone the invite takes a strip and the scoreboard makes room", function()
	local place = Fake.game({
		device = "a06",
		can_invite = true,
		configs = { ScoreboardSeconds = 15, FetchRoundSeconds = 30, TagRoundSeconds = 30 },
	})
	local card = place.player_gui:FindFirstChild("InviteCard"):FindFirstChild("Card")
	for _ = 1, 100 do
		if card.Visible then
			break
		end
		Fake.run(place, 1, nil, 30)
	end
	T.ok(card.Visible, "the invite came up after the second round")
	Fake.run(place, 5)
	clean(place, "the scoreboard")
end)

T.test("a phone's round sits in the top bar, and the big banner only for big news", function()
	for _, device in { "a06", "desktop" } do
		local phone = device == "a06"
		local place = Fake.game({ device = device, net_attributes = { Round = "Tag" } })
		local gui = place.player_gui
		local hud, bar = gui:FindFirstChild("TagHud"), gui:FindFirstChild("PhoneBar")
		local big = hud:FindFirstChildOfClass("TextLabel")
		local chip = gui:FindFirstChild("Goals"):FindFirstChildOfClass("TextButton")
		Fake.run(place, 9)
		local quiet = 0
		Fake.run(place, 40, function()
			quiet += if big.Visible then 0 else 1
		end)
		T.eq(bar.Enabled, phone, `{device}: the bar`)
		T.eq(chip.Visible, not phone, `{device}: the goals chip`)
		if phone then
			T.ok(quiet > 40 * 60 / 2, `the big banner is down most of the time ({quiet} frames)`)
		else
			T.eq(quiet, 0, "a computer keeps its banner")
		end
	end
end)

-- A full server: eight long names, more than the bots here can fill.
for _, device in DEVICES do
	T.test(`{device}: eight on the scoreboard`, function()
		local place = Fake.place({ device = device })
		local Scoreboard = Fake.load(place, "src/client/scoreboard.luau")
		local gui = Fake.instance("ScreenGui", { Name = "TagHud", Parent = nil })
		gui.ZIndexBehavior = Fake.Types.Enum.ZIndexBehavior.Sibling
		gui.Parent = place.player_gui
		local board = Scoreboard.new(gui)
		local rows = {}
		for i = 1, 8 do
			table.insert(rows, { name = `PlayerNumber{i}LongName`, points = 40 - i, own = i == 5 })
		end
		Scoreboard.show(board, {
			title = "SQUARE FOOTBALL",
			heading = "PlayerNumber1LongName wins!",
			sub = "Sol 3 - 2 Mar",
			rows = rows,
			footer = { "Next: Square football in 12", "Bots next round: Medium, a step down" },
			vote = { names = { "Square football", "Fetch frenzy" }, counts = { 5, 3 }, mine = 1 },
		})
		Scoreboard.set_visible(board, true)
		clean(place, "eight rows")
	end)
end

return T
