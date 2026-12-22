--!strict
-- The first minute's lines (src/client/first_steps.luau): one at a time,
-- each gone once done, on a new player's screen alone.
local Fake = require("../lib/fake_roblox") :: any
local T = require("../lib/t")

local STEP = 1 / 60

local function screen()
	local place = Fake.place({})
	local FirstSteps = Fake.load(place, "src/client/first_steps.luau")
	local gui = place.services.Players.LocalPlayer.PlayerGui
	local f = FirstSteps.new(gui)
	local function run(seconds: number, did: any)
		for _ = 1, math.round(seconds / STEP) do
			FirstSteps.update(
				f,
				STEP,
				did.move or 0,
				did.plant == true,
				did.bark == true,
				did.room ~= false,
				did.known == true
			)
		end
	end
	return f, run
end

T.test("run, plant and bark come one at a time, then a well done", function()
	local f, run = screen()
	T.eq(f.label.Visible, false, "nothing at once")
	run(1, {})
	T.eq(f.label.Visible, true, "up")
	T.eq(f.label.Text, "WASD to run")
	run(10, {})
	T.eq(f.label.Text, "WASD to run", "it waits for the player")
	run(1.1, { move = 1 })
	T.eq(f.label.Visible, false, "done: a pause")
	run(1, {})
	T.eq(f.label.Text, "Hold Space to plant your paws")
	run(0.5, { plant = true })
	run(1, {})
	T.eq(f.label.Text, "Press E to bark")
	run(STEP, { bark = true })
	run(1, {})
	T.eq(string.sub(f.label.Text, 1, 9), "Good dog!")
	run(5, {})
	T.eq(f.label.Visible, false, "and that is all")
	T.eq(f.over, true)
end)

T.test("what they do unasked is never asked", function()
	local f, run = screen()
	run(STEP, { bark = true })
	run(1.1, { move = 1 })
	run(1, {})
	T.eq(f.label.Text, "Hold Space to plant your paws")
end)

T.test("someone who knows it all, or has been here before, sees nothing", function()
	local f, run = screen()
	run(1.1, { move = 1, plant = true, bark = true, room = false })
	T.eq(f.over, true, "did it all before a line came up")
	f, run = screen()
	run(3, { known = true })
	T.eq(f.over, true, "been here before")
	T.eq(f.shown, false)
end)

T.test("a line steps aside for the round card, the scores and the menu", function()
	local f, run = screen()
	run(1, {})
	run(STEP, { room = false })
	T.eq(f.label.Visible, false)
	run(1, {})
	T.eq(f.label.Visible, true, "and comes back")
end)

return T
