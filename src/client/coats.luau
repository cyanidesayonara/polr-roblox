--!strict
-- The pair's color, for Millie's collar and the leash that shares it
-- (docs/SERIES.md: every player's dog is Millie, told apart by collar and
-- leash). Five free colors, her own red first (cycle with C or the top bar
-- Collar button), plus a kid-safe fixed-price cosmetic pass hook (PASS_ID =
-- 0 until Santtu creates a pass on Roblox; never prompts during play, no
-- gameplay edge), and the Friend collar, the one-time Friend Referral
-- reward (BACKLOG item 28), once the server sets the player's FriendCoat
-- attribute, and the collars finished goals earn (Goals.REWARDS, BACKLOG
-- item 45) as the server's Goals attribute shows them. The module, its
-- types and that attribute keep the name "coat" from before decision 15,
-- so saved rewards stay valid.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Goals = require(ReplicatedStorage:WaitForChild("Sim"):WaitForChild("goals"))
local UiKit = require("./ui_kit")

local Coats = {
	-- Set to the Roblox Game Pass ID once created; 0 keeps pass coats off.
	PASS_ID = 0,
}

export type Coat = { name: string, color: Color3, pass: boolean }

Coats.FREE = table.freeze({
	{ name = "Red", color = Color3.fromHex("#b82924"), pass = false },
	{ name = "Saffron", color = Color3.fromHex("#ffb020"), pass = false },
	{ name = "Turquoise", color = Color3.fromHex("#1fc9b7"), pass = false },
	{ name = "Leaf", color = Color3.fromHex("#8bcb3c"), pass = false },
	{ name = "Cream", color = Color3.fromHex("#fff1d6"), pass = false },
} :: { Coat })
local FREE_COATS = Coats.FREE

local PASS_COATS: { Coat } = {
	{ name = "Magenta", color = Color3.fromHex("#e5487a"), pass = true },
	{ name = "Midnight", color = Color3.fromHex("#1d2c52"), pass = true },
}

-- Sky blue, beside the trencadís palette: a collar no one else can pick,
-- so a friend pair stands out together.
local FRIEND_COAT: Coat = { name = "Friend", color = Color3.fromHex("#5aa9e6"), pass = false }

-- Collars earned by finishing goals (Goals.REWARDS), by name.
local EARNED_COATS: { [string]: Coat } = {
	Terracotta = { name = "Terracotta", color = Color3.fromHex("#c96a4b"), pass = false },
	Sea = { name = "Sea", color = Color3.fromHex("#3f8fb0"), pass = false },
	Gold = { name = "Gold", color = Color3.fromHex("#e0b23a"), pass = false },
}
Coats.EARNED = EARNED_COATS

local NAVY = Color3.fromHex("#14203d")
local INK = Color3.fromHex("#f4f1ea")

export type Picker = {
	list: { Coat },
	index: number,
	button: TextButton,
	swatch: Frame,
	on_change: (color: Color3) -> (),
}

local function owns_pass(user_id: number): boolean
	if Coats.PASS_ID <= 0 then
		return false
	end
	local ok, owned = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(user_id, Coats.PASS_ID)
	end)
	return ok and owned == true
end

function Coats.new(
	player_gui: Instance,
	user_id: number,
	start_index: number,
	on_change: (color: Color3) -> ()
): Picker
	local list = table.clone(FREE_COATS)
	if owns_pass(user_id) then
		for _, c in PASS_COATS do
			table.insert(list, c)
		end
	end
	local index = (start_index - 1) % #list + 1

	-- Inside the top bar, right of Roblox's controls: below the top bar the
	-- right corner belongs to Roblox's name badge panel, which covered the
	-- button in the PR 29 playtest. TopbarSafeInsets spans the free strip
	-- between the core controls and the right safe edge (Creator Docs,
	-- ScreenInsets and GuiService.TopbarInset, checked 2026-12-14).
	local gui = Instance.new("ScreenGui")
	gui.Name = "CoatPicker"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets

	local btn = Instance.new("TextButton")
	-- 44 px tall like Roblox's own top bar buttons: a fair touch target.
	btn.Size = UDim2.fromOffset(152, 44)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -8, 0.5, 0)
	btn.BackgroundColor3 = NAVY
	btn.BackgroundTransparency = 0.18
	btn.TextColor3 = INK
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 15
	btn.TextXAlignment = Enum.TextXAlignment.Left
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 32)
	pad.Parent = btn
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = btn

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.fromOffset(20, 20)
	swatch.AnchorPoint = Vector2.new(0, 0.5)
	swatch.Position = UDim2.new(0, -22, 0.5, 0)
	swatch.BorderSizePixel = 0
	local sw_corner = Instance.new("UICorner")
	sw_corner.CornerRadius = UDim.new(1, 0)
	sw_corner.Parent = swatch
	swatch.Parent = btn

	btn.Parent = gui
	gui.Parent = player_gui

	local picker: Picker = {
		list = list,
		index = index,
		button = btn,
		swatch = swatch,
		on_change = on_change,
	}

	-- A phone has room for the color alone.
	local function fit()
		local short = workspace.CurrentCamera.ViewportSize.Y < UiKit.SHORT
		btn.Size = UDim2.fromOffset(if short then UiKit.TOUCH else 152, UiKit.TOUCH)
		swatch.Position = UDim2.new(0, if short then -20 else -22, 0.5, 0)
		btn.Text = if short then "" else `Collar: {list[picker.index].name}`
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	local function refresh()
		local c = picker.list[picker.index]
		fit()
		picker.swatch.BackgroundColor3 = c.color
		picker.on_change(c.color)
	end

	local function cycle()
		picker.index = picker.index % #picker.list + 1
		refresh()
	end

	-- The Friend coat joins the list when it is granted, mid-game too.
	local function friend_coat()
		local me = Players.LocalPlayer
		if
			me
			and me:GetAttribute("FriendCoat") == true
			and not table.find(picker.list, FRIEND_COAT)
		then
			table.insert(picker.list, FRIEND_COAT)
		end
	end
	if Players.LocalPlayer then
		Players.LocalPlayer:GetAttributeChangedSignal("FriendCoat"):Connect(friend_coat)
	end
	friend_coat()

	-- Collars earned by goals join the list as the server shows them.
	local function earned_coats()
		local me = Players.LocalPlayer
		if me == nil then
			return
		end
		local done = #Goals.read(me:GetAttribute("Goals"))
		for _, name in Goals.earned(done) do
			local c = EARNED_COATS[name]
			if c and not table.find(picker.list, c) then
				table.insert(picker.list, c)
			end
		end
	end
	if Players.LocalPlayer then
		Players.LocalPlayer:GetAttributeChangedSignal("Goals"):Connect(earned_coats)
	end
	earned_coats()

	btn.Activated:Connect(cycle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.C then
			cycle()
		end
	end)

	refresh()
	return picker
end

function Coats.current(picker: Picker): Color3
	return picker.list[picker.index].color
end

return Coats
