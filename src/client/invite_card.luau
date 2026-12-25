--!strict
-- The calm invite card (BACKLOG item 28): under the scoreboard, once a
-- session after a player's second round (src/sim/co_play.luau decides),
-- gone when the next round starts. Invite opens Roblox's own invite prompt;
-- Not now closes the card for the session. It shows only where Roblox lets
-- the player invite (CanSendGameInviteAsync).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local CoPlay = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("co_play"))

local UiKit = require("./ui_kit")

local InviteCard = {}

local NAVY = Color3.fromHex("#14203d")
local CREAM = Color3.fromHex("#fff1d6")
local SAFFRON = Color3.fromHex("#ffb020")
local SKY = Color3.fromHex("#5aa9e6")

export type InviteCard = {
	card: CoPlay.Card,
	frame: Frame,
	can_invite: boolean?, -- nil until asked
}

-- Below the scoreboard where the screen is tall enough; on phones held
-- sideways a strip along the bottom, which the scoreboard leaves free
-- (InviteCard.room).
local STRIP_H = 52
local STRIP_W = 660
local STRIP_BUTTON = 104

local function button(parent: Instance, text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.TextColor3 = NAVY
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = b
	b.Parent = parent
	return b
end

-- Asks Roblox once whether this player may invite; yields, so spawn it.
local function ask(view: InviteCard)
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(Players.LocalPlayer)
	end)
	view.can_invite = ok and can == true
end

function InviteCard.new(player_gui: Instance): InviteCard
	local gui = Instance.new("ScreenGui")
	gui.Name = "InviteCard"
	gui.ResetOnSpawn = false
	-- Above the touch controls' movement area, so its buttons take the tap.
	gui.DisplayOrder = 5

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.BackgroundColor3 = NAVY
	frame.BackgroundTransparency = 0.05
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = frame

	local text = Instance.new("TextLabel")
	text.Position = UDim2.fromOffset(12, 6)
	text.BackgroundTransparency = 1
	text.TextColor3 = CREAM
	text.Font = Enum.Font.GothamMedium
	text.TextSize = 17
	text.TextWrapped = true
	text.Text = "Tangle with a friend? You both get the Friend collar."
	text.Parent = frame

	local invite = button(frame, "Invite", SKY)
	local later = button(frame, "Not now", SAFFRON)

	-- Buttons are 44 px tall like Roblox's own: a fair touch target.
	local function place()
		if not UiKit.is_short(gui) then
			frame.Size = UDim2.fromOffset(360, 112)
			frame.AnchorPoint = Vector2.new(0.5, 0)
			frame.Position = UDim2.new(0.5, 0, 0.5, 162)
			text.Size = UDim2.new(1, -24, 0, 44)
			text.Position = UDim2.fromOffset(12, 6)
			text.TextSize = 17
			for k, b in { invite, later } do
				b.Size = UDim2.fromOffset(150, 44)
				b.AnchorPoint = Vector2.new(0.5, 1)
				b.Position = UDim2.new(0.5, if k == 1 then -84 else 84, 1, -12)
			end
		else
			frame.Size = UDim2.fromOffset(math.min(UiKit.view_size(gui).X - 16, STRIP_W), STRIP_H)
			frame.AnchorPoint = Vector2.new(0.5, 1)
			frame.Position = UDim2.new(0.5, 0, 1, -2)
			text.Size = UDim2.new(1, -2 * STRIP_BUTTON - 36, 1, -8)
			text.Position = UDim2.fromOffset(12, 4)
			text.TextSize = 15
			for k, b in { invite, later } do
				b.Size = UDim2.fromOffset(STRIP_BUTTON, 44)
				b.AnchorPoint = Vector2.new(1, 0.5)
				b.Position = UDim2.new(1, if k == 1 then -STRIP_BUTTON - 12 else -4, 0.5, 0)
			end
		end
	end
	frame.Parent = gui
	gui.Parent = player_gui
	place()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end

	local view: InviteCard = { card = CoPlay.card(), frame = frame, can_invite = nil }
	invite.Activated:Connect(function()
		CoPlay.close(view.card)
		frame.Visible = false
		local options = Instance.new("ExperienceInviteOptions")
		options.PromptMessage = "Bring a dog to the square"
		pcall(function()
			SocialService:PromptGameInvite(Players.LocalPlayer, options)
		end)
	end)
	later.Activated:Connect(function()
		CoPlay.close(view.card)
		frame.Visible = false
	end)
	task.spawn(ask, view)
	return view
end

-- Each round message's phase ("waiting", "playing" or "scores").
function InviteCard.update(view: InviteCard, phase: string)
	view.frame.Visible = CoPlay.see(view.card, phase) and view.can_invite == true
end

-- The px at the bottom of the screen it wants kept clear of the scoreboard.
function InviteCard.room(view: InviteCard): number
	local gui = view.frame.Parent :: ScreenGui
	return if view.frame.Visible and UiKit.is_short(gui) then STRIP_H + 4 else 0
end

return InviteCard
