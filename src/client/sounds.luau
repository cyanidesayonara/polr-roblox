--!strict
-- The party's sound (BACKLOG item 37). Every sound comes from Roblox's
-- licensed library (Pro Sound Effects and APM Music), free in any
-- experience, so nothing is uploaded. Each is one row of LIBRARY: swapping
-- one, as Millie's own bark will be once Santtu records it, is a one-line
-- change.
--
-- Built on the audio API (AudioPlayer, Wire, AudioEmitter, AudioListener):
-- a sound with a place plays from there and is heard from the camera, so a
-- bark across the plaça is quieter than your own; one without plays flat.
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local Sounds = {}

export type Name =
	"bark"
	| "tag"
	| "wrap"
	| "pickup"
	| "big_pickup"
	| "unearth"
	| "knot"
	| "splash"
	| "whistle"
	| "scores"

type Row = {
	id: number, -- a Roblox library asset
	what: string, -- its name in the library
	speed: number, -- playback speed, which also sets the pitch
	volume: number,
	length: number, -- seconds at speed 1, until the clip has loaded
	gap: number, -- least seconds between two plays from one source
}

Sounds.LIBRARY = {
	-- A stand-in until Millie's own bark: a short gruff bark, pitched up.
	bark = {
		id = 9113955372,
		what = "Coyotes Gruff Barking 8 (Pro Sound Effects)",
		speed = 1.25,
		volume = 1.5, -- 0.7 was too quiet (PR 56 playtest)
		length = 0.65,
		gap = 0.3,
	},
	tag = {
		id = 9119668978,
		what = "Suction Pop 3 (Pro Sound Effects)",
		speed = 1,
		volume = 1,
		length = 0.46,
		gap = 0.1,
	},
	wrap = {
		id = 9119668978,
		what = "Suction Pop 3 (Pro Sound Effects)",
		speed = 0.7,
		volume = 1.2,
		length = 0.46,
		gap = 0.1,
	},
	pickup = {
		id = 9119668978,
		what = "Suction Pop 3 (Pro Sound Effects)",
		speed = 1.45,
		volume = 0.9,
		length = 0.46,
		gap = 0.1,
	},
	big_pickup = {
		id = 9040476898,
		what = "Early Bird - Hit1 (APM Music)",
		speed = 1,
		volume = 0.8,
		length = 2.63,
		gap = 0.5,
	},
	unearth = {
		id = 9119668978,
		what = "Suction Pop 3 (Pro Sound Effects)",
		speed = 0.85,
		volume = 1.1,
		length = 0.46,
		gap = 0.1,
	},
	knot = {
		id = 9119668978,
		what = "Suction Pop 3 (Pro Sound Effects)",
		speed = 1.2,
		volume = 0.9,
		length = 0.46,
		gap = 0.2,
	},
	splash = {
		id = 9125703162,
		what = "Mud Puddle Splash Shallow Water Impacts Hits 19 (Pro Sound Effects)",
		speed = 1,
		volume = 1,
		length = 0.81,
		gap = 0.5,
	},
	whistle = {
		id = 9117261163,
		what = "Pealess Whistle Referee Fox 40 4 (Pro Sound Effects)",
		speed = 1,
		volume = 0.6,
		length = 0.62,
		gap = 1,
	},
	scores = {
		id = 9045111746,
		what = "Funky Escapade - Tag5 (APM Music)",
		speed = 1,
		volume = 0.6,
		length = 3.55,
		gap = 1,
	},
} :: { [Name]: Row }

-- Loudness by distance from the camera, in studs: the camera sits about 16
-- from your own pair, the plaça is about 40 across.
local FALLOFF = { [0] = 1, [20] = 1, [45] = 0.45, [80] = 0 }

local output: AudioDeviceOutput? = nil
local listener: AudioListener? = nil
local templates: { [Name]: AudioPlayer } = {}
local last_played: { [string]: number } = {}
-- The menu's sound setting: 1 on, 0.4 quiet, 0 off.
local gain = 1

function Sounds.set_gain(g: number)
	gain = math.clamp(g, 0, 1)
end

local function wire(from: Instance, to: Instance, parent: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = parent
end

-- Makes the output, the camera's listener and one loaded player per sound.
-- Call once on the client.
function Sounds.start()
	local out = Instance.new("AudioDeviceOutput")
	out.Name = "PartyOutput"
	out.Parent = SoundService
	output = out
	local ear = Instance.new("AudioListener")
	ear.Name = "PartyListener"
	ear.Parent = Workspace.CurrentCamera
	wire(ear, out, ear)
	listener = ear
	local folder = Instance.new("Folder")
	folder.Name = "PartySounds"
	folder.Parent = SoundService
	local list: { Instance } = {}
	for name, row in Sounds.LIBRARY do
		local p = Instance.new("AudioPlayer")
		p.Name = name
		p.Asset = `rbxassetid://{row.id}`
		p.PlaybackSpeed = row.speed
		p.Volume = row.volume
		p.Parent = folder
		templates[name] = p
		table.insert(list, p)
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
end

-- Which sounds have loaded, for the agent-run Studio check.
function Sounds.ready(): { [string]: boolean }
	local out = {}
	for name, p in templates do
		out[name] = p.IsReady
	end
	return out
end

-- Plays name, from at when given (else flat). source keys the gap, so one
-- dog barking every tick still barks at most every row.gap seconds. pitch:
-- times the row's speed, for a dog's own bark.
function Sounds.play(name: Name, at: Vector3?, source: (string | number)?, pitch: number?)
	local template = templates[name]
	local out = output
	if template == nil or out == nil or gain <= 0 then
		return
	end
	local row = Sounds.LIBRARY[name]
	local key = `{name}:{source or ""}`
	local now = os.clock()
	if now - (last_played[key] or -math.huge) < row.gap then
		return
	end
	last_played[key] = now
	local player = template:Clone()
	player.Volume = row.volume * gain
	local speed = row.speed * (pitch or 1)
	player.PlaybackSpeed = speed
	local holder: Instance
	if at and listener then
		local spot = Instance.new("Attachment")
		spot.Name = `Sound_{name}`
		spot.Position = at -- Terrain sits at the origin
		spot.Parent = Workspace.Terrain
		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation(FALLOFF)
		emitter.Parent = spot
		player.Parent = spot
		wire(player, emitter, spot)
		holder = spot
	else
		player.Parent = SoundService
		wire(player, out, player)
		holder = player
	end
	player:Play()
	local length = if template.TimeLength > 0 then template.TimeLength else row.length
	task.delay(length / speed + 0.5, function()
		holder:Destroy()
	end)
end

return Sounds
