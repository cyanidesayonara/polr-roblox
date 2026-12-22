--!strict
-- The menu's Dogs page: every dog (Goals.DOGS) on a card with her picture
-- and breed. One you have earned is yours with a tap; the others say how
-- many goals they take. src/client/menu.luau lays the cards out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DogPortrait = require("./dog_portrait")
local Goals = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("goals"))
local UiKit = require("./ui_kit")

local DogsPage = {}

local WORDS = 33 -- px under the picture: her name and a line

-- Fills cells, which a grid lays out: a card a dog, from order 1.
-- done: how many goals this player has finished; every: all are open.
function DogsPage.fill(
	cells: Instance,
	done: number,
	every: boolean,
	picked: string,
	pick: (string) -> ()
)
	for i, dog in Goals.DOGS do
		local need = Goals.dog_need(dog.name)
		local open = every or done >= need
		local mine = open and dog.name == picked
		local card = UiKit.button(cells, "", UDim2.new(), UDim2.new(), "plain", function()
			if open and not mine then
				pick(dog.name)
			end
		end)
		card.Name = dog.name
		card.LayoutOrder = i
		card.BackgroundColor3 = if mine then UiKit.SAFFRON else UiKit.RAISED
		if not open then
			card.BackgroundTransparency = 0.5
		end
		local picture = DogPortrait.new(card, dog.name, open)
		picture.Size = UDim2.new(1, -6, 1, -WORDS)
		picture.Position = UDim2.fromOffset(3, 2)
		local function line(text: string, y: number, high: number, font: Enum.Font, color: Color3)
			UiKit.text(
				card,
				text,
				UDim2.new(1, -8, 0, high),
				UDim2.new(0, 4, 1, y),
				if high > 15 then 15 else 12,
				font,
				color
			)
		end
		local ink = if mine then UiKit.NAVY else UiKit.CREAM
		line(dog.name, -WORDS, 17, UiKit.HEAD, ink)
		local under = if open then dog.breed else `{need} goals`
		line(under, -16, 14, UiKit.BOLD, if open then ink else UiKit.SAFFRON)
	end
end

return DogsPage
