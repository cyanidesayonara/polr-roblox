--!strict
-- A new player's first minute, without a tutorial screen (docs/PLAN.md):
-- one short line at a time under the round's signs, run, plant and bark,
-- each gone once the player has done it. On a phone the thing to touch is
-- pointed out too (Controls.point): the stick is nowhere to be seen until
-- a thumb lands. Someone who has been here before sees none of it.
local Controls = require("./controls")
local UiKit = require("./ui_kit")
local UserInputService = game:GetService("UserInputService")

local FirstSteps = {}

local RUN_SECONDS = 1 -- s of running that show they know how
local PLANT_SECONDS = 0.4 -- and of planting
local REST = 0.7 -- s between one line and the next
local PRAISE_SECONDS = 4
-- Px from the top: under the round's banner, or on a phone just under the
-- top bar, clear of their own dog.
local TOP = 70
local SHORT_TOP = 6
local PRAISE = "Good dog! Finish goals to earn new dogs."

export type Step = "run" | "plant" | "bark"
local ORDER: { Step } = { "run", "plant", "bark" }
local WORDS: { [string]: { [Step]: string } } = {
	Touch = {
		run = "Slide your left thumb to run",
		plant = "Hold PLANT to plant your paws",
		bark = "Tap BARK",
	},
	Gamepad = {
		run = "Left stick to run",
		plant = "Hold R2 to plant your paws",
		bark = "Press X to bark",
	},
	KeyboardAndMouse = {
		run = "WASD to run",
		plant = "Hold Space to plant your paws",
		bark = "Press E to bark",
	},
}

export type FirstSteps = {
	gui: ScreenGui,
	label: TextLabel,
	ran: number,
	planted: number,
	did: { [Step]: boolean },
	rest: number,
	praise: number, -- s left of the last line
	over: boolean,
	shown: boolean, -- a line has been up: from then on they are new here
}

function FirstSteps.new(player_gui: Instance): FirstSteps
	local gui = Instance.new("ScreenGui")
	gui.Name = "FirstSteps"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	local label = UiKit.text(
		gui,
		"",
		UDim2.fromOffset(380, 36),
		UDim2.new(0.5, 0, 0, TOP),
		18,
		UiKit.BOLD,
		UiKit.NAVY
	)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.BackgroundColor3 = UiKit.CREAM
	label.BackgroundTransparency = 0.05
	label.Visible = false
	UiKit.corner(label, 18)
	gui.Parent = player_gui
	return {
		gui = gui,
		label = label,
		ran = 0,
		planted = 0,
		did = {},
		rest = REST,
		praise = PRAISE_SECONDS,
		over = false,
		shown = false,
	}
end

local function next_step(f: FirstSteps): Step?
	for _, step in ORDER do
		if not f.did[step] then
			return step
		end
	end
	return nil
end

-- Every frame. move: how hard they steer (0 to 1). room: the round is on
-- and nothing else wants the player's eyes. known: they have been here
-- before.
function FirstSteps.update(
	f: FirstSteps,
	dt: number,
	move: number,
	plant: boolean,
	bark: boolean,
	room: boolean,
	known: boolean
)
	if f.over then
		return
	end
	local before = next_step(f)
	f.ran += if move > 0.3 then dt else 0
	f.planted += if plant then dt else 0
	f.did.run = f.did.run or f.ran >= RUN_SECONDS
	f.did.plant = f.did.plant or f.planted >= PLANT_SECONDS
	f.did.bark = f.did.bark or bark
	local step = next_step(f)
	if step ~= before then
		f.rest = REST
	end
	-- Nobody is praised for lines they never saw.
	if (known or step == nil) and not f.shown or f.praise <= 0 then
		f.over = true
		f.label.Visible = false
		Controls.point(nil)
		return
	end
	f.rest = if room then f.rest - dt else REST
	local up = room and f.rest <= 0
	f.label.Visible = up
	Controls.point(if up then step else nil)
	if not up then
		return
	end
	f.shown = true
	f.label.Position = UDim2.new(0.5, 0, 0, if UiKit.is_short(f.gui) then SHORT_TOP else TOP)
	if step then
		local by = WORDS[UserInputService.PreferredInput.Name] or WORDS.KeyboardAndMouse
		f.label.Text = by[step]
	else
		f.label.Text = PRAISE
		f.praise -= dt
	end
end

return FirstSteps
