--!strict
-- The whole game headless (BACKLOG item 54): the real server and client
-- scripts, src/server/main.server.luau and src/client/main.client.luau,
-- in one fake Roblox place (tests/lib/fake_roblox.luau), the server's bots
-- playing and this player pressing keys. Nothing renders: the tests read
-- what the scripts build (parts, labels, attributes, data stores), so a
-- client error, a missing view or a broken wire between server and client
-- fails here instead of in Studio.
local Fake = require("../lib/fake_roblox")
local T = require("../lib/t")

local TITLE_OVER = 7 -- s: the flyover has landed
local ROUND_SECONDS = 30 -- Configs' round lengths for the quick tests
local FAST = {
	FetchRoundSeconds = ROUND_SECONDS,
	TagRoundSeconds = ROUND_SECONDS,
	TangleRoundSeconds = ROUND_SECONDS,
	FootballRoundSeconds = ROUND_SECONDS,
	LoopRoundSeconds = 60,
	WallRoundSeconds = ROUND_SECONDS,
	TioRoundSeconds = ROUND_SECONDS,
	ScoreboardSeconds = 5,
}

-- This player's pair: the folder whose name tag is the player's.
local function own_pair(place: any): any
	for _, f in place.workspace:GetChildren() do
		if f.Name == "Pair" then
			for _, d in f:GetDescendants() do
				if d.ClassName == "TextLabel" and d.Text == place.player.DisplayName then
					return f
				end
			end
		end
	end
	return nil
end

local function pairs_in(place: any): number
	local n = 0
	for _, f in place.workspace:GetChildren() do
		if f.Name == "Pair" then
			n += 1
		end
	end
	return n
end

local function part(pair: any, name: string): any
	return pair:FindFirstChild(name)
end

local function button(place: any, text: string): any
	for _, d in place.player_gui:GetDescendants() do
		if d.ClassName == "TextButton" and d.Text == text then
			return d
		end
	end
	return nil
end

T.test("a first visit: the title, a dog on a leash, Fetch frenzy and the leaderboard", function()
	local place = Fake.game()
	Fake.run(place, 1)
	T.ok(Fake.shows(place.player_gui, "LEASH"), "the wordmark")
	T.ok(not Fake.shows(place.player_gui, "Fetch frenzy"), "the round's signs wait for the title")
	T.eq(pairs_in(place), 4, "this player and three bots")
	local mine = own_pair(place)
	T.ok(mine ~= nil, "this player's pair, by name")
	local stats = place.player:FindFirstChild("leaderstats")
	T.ok(stats ~= nil, "the leaderboard")
	T.eq(stats:FindFirstChild("Wins").Value, 0, "no wins yet")
	T.eq(stats:FindFirstChild("Points").Value, 0, "no points yet")
	Fake.run(place, TITLE_OVER - 1)
	T.ok(Fake.shows(place.player_gui, "Fetch frenzy"), "then the round's banner")
	T.ok(Fake.shows(place.player_gui, "FETCH FRENZY"), "and its card, for the first round too")
	T.eq(#place.warnings, 0, `no warnings ({place.warnings[1]})`)
end)

T.test("a key skips the title and brings the round's signs at once", function()
	local place = Fake.game()
	Fake.run(place, 0.5)
	Fake.key(place, "W", true)
	Fake.run(place, 0.2)
	T.ok(Fake.shows(place.player_gui, "Fetch frenzy"), "the banner")
end)

T.test("holding W runs this player's dog; let go, she only goes where her human walks", function()
	local place = Fake.game()
	Fake.run(place, 1)
	local dog = part(own_pair(place), "dog_body")
	local function speed(seconds: number): number
		local from = dog.CFrame.Position
		Fake.run(place, seconds)
		local d = dog.CFrame.Position - from
		return Fake.Types.v3(d.X, 0, d.Z).Magnitude / seconds
	end
	Fake.key(place, "W", true)
	Fake.run(place, 0.5)
	local running = speed(1)
	Fake.key(place, "W", false)
	Fake.run(place, 1.5)
	local idle = speed(1)
	T.ok(running > 3, `she runs ({running} m/s)`)
	T.ok(idle < 2, `let go, she ambles at her human's pace ({idle} m/s)`)
end)

T.test("on a phone: Plant and Bark buttons, and no keyboard legend", function()
	local place = Fake.game({ touch = true })
	Fake.run(place, TITLE_OVER)
	local touch = place.player_gui:FindFirstChild("LeashControls")
	T.ok(touch ~= nil, "the touch controls")
	T.ok(Fake.shows(touch, "PLANT") and Fake.shows(touch, "BARK"), "both buttons")
	T.ok(not Fake.shows(place.player_gui, "WASD"), "no keyboard legend on a phone")
end)

-- Every round, locked, played by bots for a while on this client.
local ROUNDS = {
	{ "Fetch", "Fetch frenzy" },
	{ "Tag", "" },
	{ "Tangle", "" }, -- its banner turns to "Crossed 1 leash" in play
	{ "Football", "" },
	{ "Loop", "" },
	{ "Wall", "" },
	{ "Tio", "" },
}
for _, r in ROUNDS do
	T.test(`{r[1]} plays on this client without an error`, function()
		local place = Fake.game({ net_attributes = { Round = r[1] } })
		Fake.run(place, 12)
		local banner = place.player_gui:FindFirstChild("TagHud")
		T.ok(banner ~= nil, "the round's HUD")
		local texts = Fake.texts(banner)
		T.ok(#texts[1] > 0, `a banner ({texts[1]})`)
		if r[2] ~= "" then
			T.ok(Fake.shows(banner, r[2]), `it names the round ({texts[1]})`)
		end
		T.ok(
			not string.find(texts[1], "Waiting", 1, true),
			`bots made it a real round ({texts[1]})`
		)
		T.eq(#place.warnings, 0, `no warnings ({place.warnings[1]})`)
	end)
end

T.test("a dog carries things in her mouth, not behind her", function()
	local MOUTH = 0.35 -- m from her nose to the middle of what she holds
	local place = Fake.game({ net_attributes = { Round = "Fetch" } })
	Fake.run(place, 6)
	local checked, moving, furthest = 0, 0, 0
	local was: { [any]: any } = {}
	for _ = 1, 12 * 20 do
		Fake.run(place, 1 / 20)
		local noses = {}
		for _, f in place.workspace:GetChildren() do
			if f.Name == "Pair" then
				local at = f:FindFirstChild("dog_nose").CFrame.Position
				local before = was[f]
				table.insert(
					noses,
					{ at = at, ran = before ~= nil and (at - before).Magnitude > 0.1 }
				)
				was[f] = at
			end
		end
		for _, item in place.workspace:FindFirstChild("FetchItems"):GetChildren() do
			local disc = item:FindFirstChild("disc")
			if disc and disc.Transparency == 1 then
				local near, ran = math.huge, false
				local held = item:FindFirstChild("stick") or item:GetChildren()[1]
				for _, n in noses do
					-- The stick's first length lies to one side of its middle.
					local off = if held.Name == "stick" then 0.27 else 0
					local d = (n.at - held.CFrame * Fake.Types.v3(off, 0, 0)).Magnitude
					if d < near then
						near, ran = d, n.ran
					end
				end
				checked += 1
				moving += if ran then 1 else 0
				furthest = math.max(furthest, near)
			end
		end
	end
	T.ok(checked > 50 and moving > 25, `the bots carried things ({checked}, {moving} on the run)`)
	T.ok(furthest < MOUTH, `at most {furthest} m from her nose`)
end)

T.test("a round ends on the scoreboard with a vote, and a vote reaches the server", function()
	local place = Fake.game({ configs = FAST })
	Fake.run(place, ROUND_SECONDS + 2)
	T.ok(place.net:GetAttribute("Vote") ~= "", "a vote is open")
	local before = place.net:GetAttribute("NextRound")
	Fake.key(place, "Two", true)
	Fake.key(place, "Two", false)
	Fake.run(place, 0.5)
	local vote = tostring(place.net:GetAttribute("Vote"))
	T.ok(string.find(vote, ",0,1$") ~= nil, `the server counts it ({vote})`)
	local after = place.net:GetAttribute("NextRound")
	T.ok(after ~= before, `the vote picks the next round ({before} to {after})`)
	Fake.run(place, 6)
	T.eq(place.net:GetAttribute("Vote"), "", "the vote closes as the round starts")
end)

T.test("rounds turned off in Configs leave How to play", function()
	local place = Fake.game({ configs = { RoundsOff = "Tag, Wall" } })
	Fake.run(place, 1)
	Fake.key(place, "M", true)
	Fake.key(place, "M", false)
	local how = button(place, "How to play")
	T.ok(how ~= nil, "the menu opened")
	how.Activated:Fire()
	T.ok(Fake.shows(place.player_gui, "FETCH FRENZY"), "Fetch frenzy is listed")
	T.ok(Fake.shows(place.player_gui, "CHRISTMAS LOG"), "Christmas log is listed")
	T.ok(
		not Fake.shows(place.player_gui, "RED LIGHT, GREEN LIGHT"),
		"Red light, green light is off"
	)
	T.ok(Fake.shows(place.player_gui, "SQUARE FOOTBALL"), "Square football is on")
end)

T.test("dressed for Christmas only while the lights are up", function()
	local on = Fake.game({ net_attributes = { Festive = true } })
	Fake.run(on, 0.5)
	T.ok(part(own_pair(on), "hat_trim") ~= nil, "Millie's hat")
	T.ok(part(own_pair(on), "scarf") ~= nil, "his scarf")
	local off = Fake.game({ net_attributes = { Festive = false } })
	Fake.run(off, 0.5)
	T.eq(part(own_pair(off), "hat_trim"), nil, "no hat in summer")
end)

T.test("FigureShadows in Configs takes the figures' sun shadows off and back, live", function()
	local configs: { [string]: any } = { FigureShadows = false }
	local place = Fake.game({ configs = configs })
	local function casting(): (number, number)
		local n, ovals = 0, 0
		for _, f in place.workspace:GetChildren() do
			if f.Name == "Pair" then
				for _, d in f:GetDescendants() do
					if d:IsA("BasePart") then
						n += if d.CastShadow then 1 else 0
						ovals += if string.match(d.Name, "_shade$") then 1 else 0
					end
				end
			end
		end
		return n, ovals
	end
	Fake.run(place, 2)
	T.eq(pairs_in(place), 4, "four pairs")
	local n, ovals = casting()
	T.eq(n, 0, "no figure casts one")
	T.eq(ovals, 16, "the soft ones stay")
	configs.FigureShadows = true
	place.config_snapshot.UpdateAvailable:Fire()
	Fake.run(place, 0.1)
	n = casting()
	T.ok(n > 60, `they are back ({n} parts)`)
	T.ok(n < 4 * 40, `and only the parts that had one ({n})`)

	local plain = Fake.game({})
	Fake.run(plain, 0.5)
	T.eq(plain.net:GetAttribute("FigureShadows"), nil, "unset, nothing changes")
end)

T.test("idle past AwaySeconds a bot walks the dog; a key takes her back", function()
	local place = Fake.game({ net_attributes = { AwaySeconds = 20 } })
	Fake.run(place, 22)
	T.eq(place.player:GetAttribute("Away"), true, "away")
	T.ok(Fake.shows(place.player_gui, "A bot is walking your dog"), "and told so")
	Fake.key(place, "W", true)
	Fake.run(place, 0.5)
	Fake.key(place, "W", false)
	T.eq(place.player:GetAttribute("Away"), false, "back")
	T.ok(not Fake.shows(place.player_gui, "A bot is walking your dog"), "the line goes")
end)

T.test("barking in Fetch frenzy sniffs out a treasure: a goal done, sent and saved", function()
	local place = Fake.game()
	Fake.run(place, 2)
	for _ = 1, 6 do
		Fake.key(place, "E", true)
		Fake.run(place, 0.1)
		Fake.key(place, "E", false)
		Fake.run(place, 2)
	end
	T.ok(Fake.shows(place.player_gui, "Goals 1/16"), "the chip counts it")
	local saved = place.stores.Goals1 and place.stores.Goals1.user_1001
	T.ok(saved ~= nil, "saved in the Goals1 store")
	T.ok(
		string.find(tostring(place.player:GetAttribute("Goals")), "sniff", 1, true) ~= nil,
		"on the player"
	)
end)

T.test("a finished goal is saved and stays done next visit", function()
	local first = Fake.game()
	Fake.run(first, 0.5)
	first.net.GoalDone:FireServer("tio")
	Fake.run(first, 0.5)
	local second = Fake.game({ stores = first.stores })
	Fake.run(second, TITLE_OVER)
	local saved = tostring(second.player:GetAttribute("Goals"))
	T.ok(string.find(saved, "tio", 1, true) ~= nil, `restored ({saved})`)
	T.ok(Fake.shows(second.player_gui, "Goals 1/16"), "the chip counts it")
end)

T.test("a dog is earned with goals, worn at once, and kept for the next visit", function()
	local first = Fake.game()
	Fake.run(first, 1)
	local function breed_parts(place: any): boolean
		return place.workspace:FindFirstChild("dog_stripe", true) ~= nil
	end
	first.net.PickDog:FireServer("Pipa")
	Fake.run(first, 0.5)
	T.eq(first.player:GetAttribute("Dog"), nil, "not before her goals")
	first.net.GoalDone:FireServer("tio")
	first.net.GoalDone:FireServer("race")
	first.net.PickDog:FireServer("Pipa")
	first.net.PickDog:FireServer("Mochi")
	Fake.run(first, 0.5)
	T.eq(first.player:GetAttribute("Dog"), "Pipa", "two goals earn Pipa, not Mochi")
	T.ok(breed_parts(first), "she is on the leash")
	first.services.Players.PlayerRemoving:Fire(first.player)
	T.eq(first.stores.Goals1.user_1001.dog, "Pipa", "saved")
	T.eq(#first.stores.Goals1.user_1001.done, 2, "with the goals")
	local second = Fake.game({ stores = first.stores })
	Fake.run(second, 1)
	T.eq(second.player:GetAttribute("Dog"), "Pipa", "still hers next visit")
	T.ok(breed_parts(second), "and drawn")
	second.net.GoalDone:FireServer("tag")
	Fake.run(second, 0.5)
	T.eq(second.stores.Goals1.user_1001.dog, "Pipa", "a new goal keeps the dog")
end)

T.test("a whole rotation of seven rounds on one client, each view handing on", function()
	local place = Fake.game({ configs = FAST })
	local MODELS = { "Football", "Loop", "PicaParet", "Tio" }
	local next_seen: { [string]: boolean } = {}
	local models_seen: { [string]: boolean } = {}
	local checked_models: { [string]: boolean } = {}
	local most = 0
	Fake.run(place, 300, function()
		next_seen[tostring(place.net:GetAttribute("NextRound"))] = true
		local up = 0
		for _, name in MODELS do
			local model = place.workspace:FindFirstChild(name)
			if model then
				up += 1
				models_seen[name] = true
				if not checked_models[name] then
					checked_models[name] = true
					for _, d in model:GetDescendants() do
						if d.ClassName == "Part" then
							local s = d.Size
							local shape = d.Shape and d.Shape.Name
							if shape == "Ball" then
								T.ok(
									math.abs(s.X - s.Y) < 1e-4 and math.abs(s.Y - s.Z) < 1e-4,
									`{name}/{d.Name}: Ball must be uniform ({s.X},{s.Y},{s.Z})`
								)
							elseif shape == "Cylinder" then
								T.ok(
									math.abs(s.Y - s.Z) < 1e-4,
									`{name}/{d.Name}: Cylinder must have Y == Z ({s.X},{s.Y},{s.Z})`
								)
							end
						end
					end
				end
			end
		end
		most = math.max(most, up)
	end, 30)
	T.eq(#place.warnings, 0, `no warnings ({place.warnings[1]})`)
	for _, name in { "Tag", "Tangle", "Football", "Loop", "Wall", "Tio", "Fetch" } do
		T.ok(next_seen[name], `{name} came up next`)
	end
	for _, name in MODELS do
		T.ok(models_seen[name], `{name}'s set went up`)
	end
	T.eq(most, 1, "never two rounds' sets in the plaça at once")
end)

return T
