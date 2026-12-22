--!nocheck
-- Real people together (BACKLOG item 56): the server as shipped and a
-- machine for every guest (tests/lib/fake_party.luau), each with a
-- screen, frame rate and connection of their own.
local Fake = require("../lib/fake_roblox")
local GuiCheck = require("../lib/gui_check")
local Party = require("../lib/fake_party")
local T = require("../lib/t")

local TITLE_OVER = 7 -- s, with the time a client takes to load
-- Under the middle of her: her body turns about it.
local FEET = "dog_glow"
local KEYS = { "W", "D", "S", "A" }
-- What one player may be sent. Roblox names no limit; 50 KB/s is the
-- usual guide and what docs/DECISIONS.md 14 set.
local BUDGET = 52 -- KB/s, all remotes

local function dog(g, name: string)
	local pair = Party.pair(g, name)
	return if pair then pair:FindFirstChild(FEET).CFrame.Position else nil
end

local function no_warnings(party)
	for _, g in party.guests do
		T.eq(#g.place.warnings, 0, `{g.name}: no warnings ({g.place.warnings[1]})`)
	end
	T.eq(#party.server.warnings, 0, `server: no warnings ({party.server.warnings[1]})`)
end

-- Every guest runs about, turning every half second, each their own way.
local function run_about(party, seconds: number, on_frame)
	for k = 1, seconds * 2 do
		for i, g in party.guests do
			for _, key in KEYS do
				Party.key(g, key, false)
			end
			Party.key(g, KEYS[(k // (1 + i % 3) + i) % #KEYS + 1], true)
		end
		Party.run(party, 0.5, on_frame)
	end
	for _, g in party.guests do
		for _, key in KEYS do
			Party.key(g, key, false)
		end
	end
end

T.test("two people on unlike machines share one plaça, and agree on where everyone is", function()
	local party = Party.new({ net_attributes = { Round = "Tag" } })
	local anna = Party.join(party, { name = "Anna", id = 1, ping = 0.06 })
	local biel = Party.join(
		party,
		{ name = "Biel", id = 2, ping = 0.25, jitter = 0.04, fps = 30, device = "a06" }
	)
	Party.run(party, TITLE_OVER)
	for _, g in { anna, biel } do
		T.eq(#Party.pairs(g), 4, `{g.name} sees two people and two bots`)
		T.ok(dog(g, "Anna") and dog(g, "Biel"), `{g.name} sees both by name`)
	end
	local from = dog(anna, "Biel")
	run_about(party, 3)
	T.ok((dog(anna, "Biel") - from).Magnitude > 0.5, "Anna sees Biel's dog run")
	Party.run(party, 1.5)
	for _, name in { "Anna", "Biel" } do
		local gap = (dog(anna, name) - dog(biel, name)).Magnitude
		T.ok(gap < 1, `both screens have {name}'s dog in one place ({gap} m apart)`)
	end
	no_warnings(party)
end)

T.test("a friend joins mid-round and takes a bot's place; the last to leave empties it", function()
	local party = Party.new({ net_attributes = { Round = "Fetch" } })
	local anna = Party.join(party, { name = "Anna", id = 1 })
	Party.run(party, 4)
	T.eq(#Party.pairs(anna), 4, "Anna and three bots")
	local biel = Party.join(party, { name = "Biel", id = 2 })
	Party.run(party, 3)
	T.eq(#Party.pairs(anna), 4, "still four")
	T.ok(dog(anna, "Biel"), "Biel in, by name")
	T.ok(dog(biel, "Anna"), "and he sees Anna")
	Party.leave(party, anna)
	Party.run(party, 1)
	T.eq(dog(biel, "Anna"), nil, "Anna gone")
	T.eq(#Party.pairs(biel), 4, "a bot in her place")
	Party.leave(party, biel)
	Party.run(party, 1)
	local carla = Party.join(party, { name = "Carla", id = 3 })
	Party.run(party, 3)
	T.ok(dog(carla, "Carla"), "an empty server still takes the next player")
	no_warnings(party)
end)

T.test("a full plaça: eight people, no bots, your own dog smooth, 50 KB/s each", function()
	local party = Party.new({ net_attributes = { Round = "Tag" } })
	for i = 1, 8 do
		-- One machine is watched at 60 frames a second; the rest need not.
		local fps = if i == 1 then 60 else 15
		Party.join(party, { name = `P{i}`, id = i, ping = 0.03 * i, fps = fps, load = 0.3 })
	end
	Party.run(party, 1.5)
	local me = party.guests[1]
	T.eq(#Party.pairs(me), 8, "eight pairs")
	for i = 1, 8 do
		T.ok(dog(me, `P{i}`), `P{i} by name: no bots`)
	end
	local bytes, from = party.bytes_down, party.t
	local body = Party.pair(me, "P1"):FindFirstChild(FEET)
	local last, step, jolt = nil, nil, 0
	run_about(party, 3, function(g)
		if g ~= me then
			return
		end
		local at = body.CFrame.Position
		if last then
			local now = at - last
			if step then
				jolt = math.max(jolt, (now - step).Magnitude)
			end
			step = now
		end
		last = at
	end)
	T.ok(jolt < 0.12, `P1's own dog never jumps ({jolt} m in a frame)`)
	local rate = (party.bytes_down - bytes) / 8 / (party.t - from) / 1024
	T.ok(rate < BUDGET, `{rate} KB/s to each player`)
	no_warnings(party)
end)

T.test("a ninth person watches, is told why, and gets the next free seat", function()
	local party = Party.new({ net_attributes = { Round = "Tag" } })
	for i = 1, 8 do
		Party.join(party, { name = `P{i}`, id = i, fps = 5, load = 0.2 })
	end
	Party.run(party, 0.5)
	local late = Party.join(party, { name = "Late", id = 9, fps = 20, load = 0.2, device = "a06" })
	Party.run(party, TITLE_OVER)
	T.eq(#Party.pairs(late), 8, "eight pairs to watch")
	T.ok(Fake.shows(late.place.player_gui, "The square is full"), "the screen says why")
	Party.run(party, 5) -- the round's card goes first
	local faults = GuiCheck.faults(late.place)
	T.eq(#faults, 0, `the line fits a phone ({faults[1]})`)
	Party.leave(party, party.guests[3])
	Party.run(party, 1)
	T.ok(dog(late, "Late"), "a dog of their own once someone leaves")
	T.ok(not Fake.shows(late.place.player_gui, "The square is full"), "and the line is gone")
	no_warnings(party)
end)

T.test("a two-second stall: your dog keeps running and settles where the server has her", function()
	local party = Party.new({ net_attributes = { Round = "Tag" } })
	local anna = Party.join(party, { name = "Anna", id = 1, load = 0.3 })
	local biel = Party.join(party, { name = "Biel", id = 2, load = 0.3 })
	Party.run(party, 1)
	biel.stalled_until = party.t + 2
	local from = dog(biel, "Biel")
	local ran = 0
	run_about(party, 2, function(g)
		if g == biel then
			ran = math.max(ran, (dog(biel, "Biel") - from).Magnitude)
		end
	end)
	T.ok(ran > 1, "she ran on his screen the whole time")
	Party.run(party, 2)
	local gap = (dog(biel, "Biel") - dog(anna, "Biel")).Magnitude
	T.ok(gap < 1, `and both screens agree after it ({gap} m)`)
	no_warnings(party)
end)

T.test("two people see the same scores, vote together and play what they picked", function()
	local party = Party.new({ configs = { FetchRoundSeconds = 30, ScoreboardSeconds = 6 } })
	local anna = Party.join(party, { name = "Anna", id = 1, fps = 30, load = 0.3 })
	local biel =
		Party.join(party, { name = "Biel", id = 2, fps = 30, load = 0.3, device = "iphone" })
	while (anna.place.net:GetAttribute("Vote") or "") == "" do
		Party.run(party, 0.5)
		assert(party.t < 45, "the round never ended")
	end
	Party.run(party, 1)
	local function board(g): string
		local b = g.place.player_gui:FindFirstChild("Scoreboard", true)
		return if b then table.concat(Fake.texts(b), " / ") else ""
	end
	T.ok(string.find(board(anna), "Anna", 1, true), "Anna's row on her board")
	T.eq(board(anna), board(biel), "the same names, points and heading on both")
	for _, g in { anna, biel } do
		Party.key(g, "Two", true)
		Party.run(party, 0.1)
		Party.key(g, "Two", false)
	end
	Party.run(party, 0.5)
	for _, g in { anna, biel } do
		T.ok(Fake.shows(g.place.player_gui, "2 votes"), `{g.name} sees both votes`)
	end
	Party.run(party, 6)
	T.ok(
		Fake.shows(anna.place.player_gui, "SQUARE FOOTBALL"),
		"the second round offered plays next"
	)
	T.ok(Fake.shows(biel.place.player_gui, "SQUARE FOOTBALL"), "for both")
	no_warnings(party)
end)

return T
