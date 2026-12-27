--!strict
-- The party's sound (BACKLOG items 37 and 80). Every clip comes from
-- Roblox's licensed library (Pro Sound Effects, APM Music and Roblox's own
-- interface set), free in any experience, so nothing is uploaded. Each
-- sound is one row of LIBRARY: swapping one, as Millie's own bark will be
-- once Santtu records it, is a one-line change.
--
-- The volumes even the clips out: measured in Studio above 400 Hz, which is
-- all a phone speaker plays, each comes out near 0.1 (the whistle half that).
--
-- What happens in the square is a recording of that thing: soil, water, a
-- ball. What the game tells you (a point, a win, a button) is a soft tone.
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
	| "snatch"
	| "dig"
	| "unearth"
	| "point"
	| "win"
	| "knot"
	| "splash"
	| "kick"
	| "caught"
	| "drop"
	| "whistle"
	| "scores"
	| "click"

type Row = {
	clips: { number }, -- Roblox library assets; each play takes another
	what: string, -- their name in the library
	speed: number, -- playback speed, which also sets the pitch
	volume: number, -- 0 to 10; the clips themselves differ tenfold
	length: number, -- seconds at speed 1, until the clip has loaded
	gap: number, -- least seconds between two plays from one source
	from: number?, -- seconds of silence to skip at the clip's start
	vary: number?, -- the pitch differs by up to this share each time
}

Sounds.LIBRARY = {
	-- Stand-ins until Millie's own bark: short gruff barks, pitched up. The
	-- library has no plain dog. They were recorded very quietly.
	bark = {
		clips = { 9113955372, 9113955728, 9113956187, 9113955093 },
		what = "Coyotes Gruff Barking 8, 11, 13, 6 (Pro Sound Effects)",
		speed = 1.25,
		volume = 5,
		length = 0.7,
		gap = 0.3,
		vary = 0.04,
	},
	-- A slap on the back.
	tag = {
		clips = { 9120200599, 9120200453 },
		what = "Towel Cracks Low Intensity 3, 1 (Pro Sound Effects)",
		speed = 1,
		volume = 1,
		length = 0.7,
		gap = 0.1,
		vary = 0.06,
	},
	-- The leash zips tight round someone's legs.
	wrap = {
		clips = { 9113215550 },
		what = "Auto Seatbelt Movement 4 (Pro Sound Effects)",
		speed = 1,
		volume = 2,
		length = 0.97,
		gap = 0.1,
		from = 0.08,
		vary = 0.05,
	},
	-- Her jaws close on a treasure.
	snatch = {
		clips = { 9119055727, 9119057147 },
		what = "Shark Bite Smaller Teeth Snaps 2, 18 (Pro Sound Effects)",
		speed = 1,
		volume = 0.4,
		length = 0.33,
		gap = 0.1,
		vary = 0.08,
	},
	-- Paws in soil, slowed until it is soil: a hard scrape and a soft one,
	-- a pair of strokes each (0.3 s, dog_motion.luau).
	dig = {
		clips = { 9119317644, 9119316977 },
		what = "Snow Scrape Multiple Short Slides 11, 3 (Pro Sound Effects)",
		speed = 0.75,
		volume = 0.9,
		length = 0.65,
		gap = 0.28,
		from = 0.08,
		vary = 0.12,
	},
	-- Soil flies as the treasure comes out.
	unearth = {
		clips = { 9114116826 },
		what = "Dirt Throw 2 (Pro Sound Effects)",
		speed = 0.8,
		volume = 0.4,
		length = 1.26,
		gap = 0.1,
		from = 0.08,
		vary = 0.08,
	},
	point = {
		clips = { 15675059323 },
		what = "Roblox_UI_Bright_Click (Roblox)",
		speed = 1,
		volume = 1.3,
		length = 0.37,
		gap = 0.1,
	},
	-- Yours only: a goal, a first place, a big stick, a present.
	win = {
		clips = { 1848317869 },
		what = "Helping Hands - Mnemonic1B (APM Music)",
		speed = 1,
		volume = 0.5,
		length = 5.08,
		gap = 2,
	},
	knot = {
		clips = { 9118717475 },
		what = "Rope Impacts 4 (Pro Sound Effects)",
		speed = 1,
		volume = 0.5,
		length = 2.04,
		gap = 0.2,
		from = 0.66,
		vary = 0.06,
	},
	splash = {
		clips = { 9119481909 },
		what = "Splash Thunking Impact 1 (Pro Sound Effects)",
		speed = 1,
		volume = 1.2,
		length = 2.3,
		gap = 0.5,
		from = 0.05,
		vary = 0.05,
	},
	-- The ball is a big soft one. Louder, its thump would crackle.
	kick = {
		clips = { 9113379681, 9113380306 },
		what = "Beach Ball 1, 13 (Pro Sound Effects)",
		speed = 1,
		volume = 0.9,
		length = 0.34,
		gap = 0.1,
		vary = 0.08,
	},
	caught = {
		clips = { 15675081158 },
		what = "Roblox_UI_Cute_Goodbye (Roblox)",
		speed = 1,
		volume = 1,
		length = 0.28,
		gap = 0.3,
	},
	-- The Tió lets its presents go.
	drop = {
		clips = { 9119668978 },
		what = "Suction Pop 3 (Pro Sound Effects)",
		speed = 0.8,
		volume = 0.9,
		length = 0.47,
		gap = 0.1,
	},
	-- Slowed and quiet: at full pitch all of a whistle sits where ears are
	-- most sensitive.
	whistle = {
		clips = { 9117265190 },
		what = "Pealess Whistle Referee Tornado 635 9 (Pro Sound Effects)",
		speed = 0.75,
		volume = 0.35,
		length = 0.48,
		gap = 1,
	},
	scores = {
		clips = { 9045119921 },
		what = "Mascot Party - Mnemonic1 (APM Music)",
		speed = 1,
		volume = 0.8,
		length = 3.87,
		gap = 1,
	},
	click = {
		clips = { 15675037413 },
		what = "Roblox_UI_Paper_Swipe (Roblox)",
		speed = 1,
		volume = 0.8,
		length = 0.62,
		gap = 0.05,
	},
} :: { [Name]: Row }

-- Loudness by distance from the camera, in studs: the camera sits about 16
-- from your own pair, the plaça is about 40 across.
local FALLOFF = { [0] = 1, [20] = 1, [45] = 0.45, [80] = 0 }

-- How loud what another pair does is beside the same from yours, where a
-- square full of digging bots would drown your own.
local OTHERS = 0.35

local CLIP_END = 60 -- s, past the end of every clip

local output: AudioDeviceOutput? = nil
local listener: AudioListener? = nil
local templates: { [Name]: { AudioPlayer } } = {}
local turns: { [Name]: number } = {} -- which clip played last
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

-- Makes the output, the camera's listener and one loaded player per clip.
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
		templates[name] = {}
		for _, id in row.clips do
			local p = Instance.new("AudioPlayer")
			p.Name = name
			p.Asset = `rbxassetid://{id}`
			p.PlaybackRegion = NumberRange.new(row.from or 0, CLIP_END)
			p.Parent = folder
			table.insert(templates[name], p)
			table.insert(list, p)
		end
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
	for name, clips in templates do
		out[name] = true
		for _, p in clips do
			out[name] = out[name] and p.IsReady
		end
	end
	return out
end

-- Plays name, from at when given (else flat). source keys the gap, so one
-- dog barking every tick still barks at most every row.gap seconds. pitch:
-- times the row's speed, for a dog's own bark. yours: false when another
-- pair did it, which is quieter.
function Sounds.play(
	name: Name,
	at: Vector3?,
	source: (string | number)?,
	pitch: number?,
	yours: boolean?
)
	local clips = templates[name]
	local out = output
	if clips == nil or out == nil or gain <= 0 then
		return
	end
	local row = Sounds.LIBRARY[name]
	local key = `{name}:{source or ""}`
	local now = os.clock()
	if now - (last_played[key] or -math.huge) < row.gap then
		return
	end
	last_played[key] = now
	local turn = (turns[name] or 0) % #clips + 1
	turns[name] = turn
	local template = clips[turn]
	local player = template:Clone()
	player.Volume = row.volume * gain * (if yours == false then OTHERS else 1)
	local vary = row.vary or 0
	local speed = row.speed * (pitch or 1) * (1 + vary * (2 * math.random() - 1))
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
