--!strict
-- What floats over a pair: the dog's bubble, and her human's over his name.
local UiKit = require("./ui_kit")

local Speech = {}

local NAVY = Color3.fromHex("#14203d")
local DEEP = Color3.fromHex("#0b1430")
local INK = Color3.fromHex("#f4f1ea")

-- Speech is as big as it fits, up to this: a two-letter word filled its
-- bubble at 40 px and hid the play.
local SPEECH_PX = 26
local NAME_PX, NAME_LEAST = 13, 10

local function speech_size(label: TextLabel, k: number)
	local room = Instance.new("UIPadding")
	room.PaddingLeft, room.PaddingRight = UDim.new(0, 7 * k), UDim.new(0, 7 * k)
	room.Parent = label
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = math.floor(SPEECH_PX * k)
	fit.Parent = label
end

-- A bubble height over head.
function Speech.bubble(head: BasePart, height: number): TextLabel
	local k = UiKit.tag_scale()
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110 * k, 36 * k)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = INK
	label.TextColor3 = NAVY
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	speech_size(label, k)
	label.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = label
	label.Parent = gui
	gui.Parent = head
	return label
end

-- Single BillboardGui over the human's head stacking the speech bubble above
-- the display name so they never overlap or Z-fight at high camera angles.
function Speech.human(head: BasePart, text: string): (TextLabel, TextLabel)
	local k = UiKit.tag_scale()
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120 * k, 64 * k)
	-- Bottom-anchor the billboard above the head so the name tag clears the
	-- skull cleanly at every camera distance.
	gui.StudsOffset = Vector3.new(0, 0.55, 0)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.AlwaysOnTop = true
	gui.Adornee = head

	local speech = Instance.new("TextLabel")
	speech.Size = UDim2.fromOffset(110 * k, 36 * k)
	speech.Position = UDim2.fromOffset(5 * k, 0)
	speech.ZIndex = 2
	speech.BackgroundColor3 = INK
	speech.TextColor3 = NAVY
	speech.Font = Enum.Font.GothamBold
	speech.TextScaled = true
	speech_size(speech, k)
	speech.Visible = false
	local speech_corner = Instance.new("UICorner")
	speech_corner.CornerRadius = UDim.new(0.4, 0)
	speech_corner.Parent = speech
	speech.Parent = gui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(120 * k, 22 * k)
	label.Position = UDim2.fromOffset(0, 40 * k)
	label.ZIndex = 1
	label.BackgroundColor3 = DEEP
	label.BackgroundTransparency = 0.45
	label.TextColor3 = INK
	label.Font = Enum.Font.GothamMedium
	label.TextSize = math.max(NAME_LEAST, math.floor(NAME_PX * k))
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = text
	label.Visible = #text > 0
	local name_corner = Instance.new("UICorner")
	name_corner.CornerRadius = UDim.new(0.4, 0)
	name_corner.Parent = label
	label.Parent = gui

	gui.Parent = head
	return speech, label
end

return Speech
