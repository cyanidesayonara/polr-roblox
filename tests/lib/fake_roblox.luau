--!nocheck
-- A fake Roblox for running the client's own modules under Lune
-- (BACKLOG item 54). It loads a module from src/ with an environment that
-- has Roblox's globals (game, workspace, Instance, the value types in
-- fake_roblox_types.luau, Enum, task) and a require that takes both the
-- client's relative paths and `require(Sim:WaitForChild("goals"))`, so
-- the files run exactly as they are shipped. Instances keep the
-- properties set on them, their children and attributes; reading a
-- property nobody set gives a plain default, and calling a method the
-- fake lacks fails loudly, so a gap shows as a test error, never as a
-- silent pass. Members and types are held to Roblox's own
-- (fake_roblox_check.luau), and the interface lays out on a named device
-- (fake_gui.luau). Not a Roblox match: physics does not run.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Types = require("./fake_roblox_types")

local Fake = {}

local Gui = require("./fake_gui")
local Inst = require("./fake_roblox_instance")
require("./fake_roblox_services")

local signal = Inst.signal
local new_instance = Inst.instance
local INSTANCE = Inst.INSTANCE
local Instance = Inst.Instance
Fake.signal = signal
Fake.instance = new_instance
Fake.METHODS = Inst.METHODS
Fake.INSTANCE = INSTANCE

-- Services and the place -------------------------------------------------------------

local function service(name, props)
	local s = new_instance(name, props)
	return s
end

-- Builds a fresh game: the services, the local player and ReplicatedStorage
-- with Sim (every src/sim module, as ModuleScripts) and Net (the remotes
-- of default.project.json).
-- device names a screen in Gui.DEVICES; touch alone picks a phone.
function Fake.place(options: {
	user_id: number?,
	name: string?,
	touch: boolean?,
	device: string?,
}?)
	local o = options or {}
	local device = Gui.DEVICES[o.device or (if o.touch then "iphone" else "desktop")]
	assert(device, `no device {o.device} in fake_gui.luau`)
	local touch = device.touch
	local game = new_instance("DataModel", { Name = "Game" })
	local services = {}
	local function add(name, props)
		local s = service(name, props)
		s.Parent = game
		services[name] = s
		return s
	end
	local workspace = add("Workspace")
	local camera = new_instance("Camera", {
		Name = "Camera",
		FieldOfView = 70,
		ViewportSize = Types.v2(device.w, device.h),
	})
	camera.Parent = workspace
	new_instance("Terrain", { Name = "Terrain" }).Parent = workspace
	workspace.CurrentCamera = camera
	workspace.Gravity = 196.2
	local players = add("Players")
	local player = new_instance("Player", {
		Name = o.name or "Tester",
		DisplayName = o.name or "Tester",
		UserId = o.user_id or 1001,
	})
	player.Parent = players
	Inst.fill(players, { LocalPlayer = player, MaxPlayers = 8 })
	local gui = new_instance("PlayerGui", { Name = "PlayerGui" })
	rawset(gui, "_device", device)
	gui.Parent = player
	new_instance("PlayerScripts", { Name = "PlayerScripts" }).Parent = player
	local rs = add("ReplicatedStorage")
	local sim = new_instance("Folder", { Name = "Sim" })
	sim.Parent = rs
	local function mount(folder, dir)
		for _, name in fs.readDir(dir) do
			local path = `{dir}/{name}`
			if fs.isDir(path) then
				local sub = new_instance("Folder", { Name = name })
				sub.Parent = folder
				mount(sub, path)
			elseif string.match(name, "%.luau$") then
				local m =
					new_instance("ModuleScript", { Name = (string.gsub(name, "%.luau$", "")) })
				rawset(m, "_path", path)
				m.Parent = folder
			end
		end
	end
	mount(sim, "src/sim")
	local net = new_instance("Folder", { Name = "Net" })
	net.Parent = rs
	for _, remote in { "Inputs", "Snapshot", "Round", "Device", "GoalDone", "PickDog", "Vote" } do
		local r = new_instance("RemoteEvent", { Name = remote })
		rawset(r, "_player", player)
		r.Parent = net
	end
	local server = new_instance("Folder", { Name = "ServerScriptService" })
	server.Parent = game
	mount(server, "src/server")
	add("UserInputService", {
		TouchEnabled = touch,
		KeyboardEnabled = not touch,
		MouseEnabled = not touch,
		GamepadEnabled = false,
		PreferredInput = if touch
			then Types.Enum.PreferredInput.Touch
			else Types.Enum.PreferredInput.KeyboardAndMouse,
		MouseBehavior = Types.Enum.MouseBehavior.Default,
	})
	add("RunService")
	add("TweenService")
	add("Lighting")
	add("SoundService")
	add("GuiService", {
		TopbarInset = Types.Rect.new(device.bar_left, 0, device.w - device.side, device.top),
	})
	add("SocialService")
	add("TextService")
	add("StarterGui")
	add("ContentProvider")
	add("Debris")
	add("HttpService")
	add("AnalyticsService")
	add("TextChatService")
	add("MarketplaceService")
	add("ContextActionService")
	add("HapticService")
	add("VRService", { VREnabled = false })
	add("DataStoreService")
	add("ConfigService")
	local place = {
		game = game,
		workspace = workspace,
		services = services,
		player = player,
		player_gui = gui,
		net = net,
		sim = sim,
		vector3 = Types.v3,
		modules = {},
		warnings = {},
		delayed = {}, -- { at: number, fn, args }
		clock = 0,
		now = 1782907200, -- 2026-07-01 12:00 UTC
		-- Data stores by name, each { [key]: value }; hand one place's to
		-- the next to test a later visit.
		stores = {},
		-- Configs keys for ConfigService, or nil for none (as in Studio).
		configs = nil,
	}
	rawset(services.DataStoreService, "_place", place)
	rawset(services.ConfigService, "_place", place)
	return place
end

-- The loader ---------------------------------------------------------------------------

local function resolve(from_dir: string, rel: string): string
	local path = from_dir .. "/" .. rel
	-- Fold "./" and "../".
	local out = {}
	for part in string.gmatch(path, "[^/]+") do
		if part == ".." then
			table.remove(out)
		elseif part ~= "." then
			table.insert(out, part)
		end
	end
	local base = table.concat(out, "/")
	if fs.isFile(base .. ".luau") then
		return base .. ".luau"
	elseif fs.isFile(base .. "/init.luau") then
		return base .. "/init.luau"
	elseif fs.isFile(base) then
		return base
	end
	error(`fake Roblox: cannot find module {rel} from {from_dir}`)
end

-- Runs the module at path (relative to the repo root) in place's world and
-- returns what it returns; each module loads once per place.
function Fake.load(place, path: string, script_props: any?): any
	local cached = place.modules[path]
	if cached ~= nil then
		return cached.value
	end
	place.modules[path] = { value = nil, loading = true }
	local dir = string.match(path, "^(.*)/[^/]*$") or "."
	local script
	if getmetatable(script_props) == INSTANCE then
		script = script_props
	else
		script = new_instance("ModuleScript", script_props or { Name = path })
		script.Parent = place.game
	end
	local env
	env = {
		game = place.game,
		workspace = place.workspace,
		script = script,
		Instance = Instance,
		Vector3 = Types.Vector3,
		Vector2 = Types.Vector2,
		CFrame = Types.CFrame,
		Color3 = Types.Color3,
		UDim = Types.UDim,
		UDim2 = Types.UDim2,
		Rect = Types.Rect,
		NumberRange = Types.NumberRange,
		NumberSequence = Types.NumberSequence,
		NumberSequenceKeypoint = Types.NumberSequenceKeypoint,
		ColorSequence = Types.ColorSequence,
		ColorSequenceKeypoint = Types.ColorSequenceKeypoint,
		TweenInfo = Types.TweenInfo,
		Font = Types.Font,
		RaycastParams = Types.RaycastParams,
		OverlapParams = Types.OverlapParams,
		BrickColor = Types.BrickColor,
		Enum = Types.Enum,
		typeof = Types.typeof,
		warn = function(...)
			table.insert(place.warnings, table.concat(table.pack(...) :: any, " "))
		end,
		print = function() end,
		tick = function()
			return place.clock
		end,
		-- A fixed day, so a game plays the same every run (the server seeds
		-- its bots from os.time) and the Christmas lights stay down unless a
		-- test puts them up.
		os = {
			time = function(t)
				return if t then os.time(t) else place.now
			end,
			date = function(fmt, t)
				return os.date(fmt, t or place.now)
			end,
			clock = function()
				return place.clock
			end,
			difftime = os.difftime,
		},
		time = function()
			return place.clock
		end,
		task = {
			spawn = function(fn, ...)
				local co = if type(fn) == "thread" then fn else coroutine.create(fn)
				local ok, err = coroutine.resume(co, ...)
				if not ok then
					error(err, 0)
				end
				return co
			end,
			defer = function(fn, ...)
				table.insert(place.delayed, { at = place.clock, fn = fn, args = table.pack(...) })
			end,
			delay = function(seconds, fn, ...)
				table.insert(
					place.delayed,
					{ at = place.clock + (seconds or 0), fn = fn, args = table.pack(...) }
				)
			end,
			wait = function(seconds)
				return seconds or 0
			end,
			cancel = function() end,
		},
		require = function(target)
			if type(target) == "string" then
				if string.sub(target, 1, 1) == "@" then
					return require(target)
				end
				return Fake.load(place, resolve(dir, target))
			end
			local p = rawget(target, "_path")
			assert(p, `fake Roblox: require of {target:GetFullName()}, which is no module`)
			return Fake.load(place, p, target)
		end,
	}
	local source = fs.readFile(path)
	local chunk = luau.load(source, { debugName = path, environment = env })
	local ok, value = pcall(chunk)
	if not ok then
		place.modules[path] = nil
		error(value, 0)
	end
	place.modules[path] = { value = value }
	return value
end

-- Runs task.delay and task.defer work that is due, after moving the
-- place's clock on by dt.
function Fake.advance(place, dt: number)
	place.clock += dt
	local due = {}
	local keep = {}
	for _, d in place.delayed do
		if d.at <= place.clock then
			table.insert(due, d)
		else
			table.insert(keep, d)
		end
	end
	place.delayed = keep
	for _, d in due do
		d.fn(table.unpack(d.args, 1, d.args.n))
	end
end

-- Every TextLabel or TextButton under root, with its text.
function Fake.texts(root): { string }
	local out = {}
	for _, d in root:GetDescendants() do
		local c = rawget(d, "_class")
		if c == "TextLabel" or c == "TextButton" or c == "TextBox" then
			table.insert(out, d.Text)
		end
	end
	return out
end

-- Whether the visible text under root includes needle.
function Fake.shows(root, needle: string): boolean
	for _, d in root:GetDescendants() do
		local c = rawget(d, "_class")
		if (c == "TextLabel" or c == "TextButton") and string.find(d.Text, needle, 1, true) then
			-- Visible all the way up.
			local n = d
			local seen = true
			while n and n ~= root do
				if
					(n:IsA("GuiObject") and not n.Visible)
					or (n:IsA("LayerCollector") and not n.Enabled)
				then
					seen = false
					break
				end
				n = rawget(n, "_parent")
			end
			if seen then
				return true
			end
		end
	end
	return false
end

-- The whole game in one place: src/server/main.server.luau as the server
-- and src/client/main.client.luau as the one player's client, wired
-- through the remotes. net_attributes are set on Net before either starts
-- (Round, RoundsOff, Festive and the like).
function Fake.game(options: {
	user_id: number?,
	touch: boolean?,
	device: string?,
	net_attributes: { [string]: any }?,
	configs: { [string]: any }?,
	stores: { [string]: any }?,
	can_invite: boolean?,
}?)
	local o = options or {}
	local place = Fake.place({ user_id = o.user_id, touch = o.touch, device = o.device })
	place.configs = o.configs
	rawset(place.services.SocialService, "_can_invite", o.can_invite == true)
	if o.stores then
		place.stores = o.stores
	end
	for k, v in o.net_attributes or {} do
		place.net:SetAttribute(k, v)
	end
	Fake.start_server(place)
	Fake.start_client(place)
	return place
end

function Fake.start_server(place)
	local script = place.game.ServerScriptService:FindFirstChild("main.server")
	Fake.load(place, "src/server/main.server.luau", script)
end

function Fake.start_client(place)
	local script = new_instance("LocalScript", { Name = "main" })
	script.Parent = place.player.PlayerScripts
	Fake.load(place, "src/client/main.client.luau", script)
end

-- Shuts the server down, as Roblox does when the last player has left.
function Fake.close(place)
	for _, fn in rawget(place.game, "_closing") or {} do
		fn()
	end
end

-- One frame of dt seconds: the client's render step, then the server's
-- heartbeat, then any task.delay work that came due.
function Fake.frame(place, dt: number)
	local rs = place.services.RunService
	rs.RenderStepped:Fire(dt)
	for _, fn in rawget(rs, "_render") or {} do
		fn(dt)
	end
	rs.Heartbeat:Fire(dt)
	Fake.advance(place, dt)
end

-- Runs seconds of play at fps frames a second (60 unless given);
-- on_frame, if given, runs after each frame.
function Fake.run(place, seconds: number, on_frame: (() -> ())?, fps: number?)
	local rate = fps or 60
	for _ = 1, math.round(seconds * rate) do
		Fake.frame(place, 1 / rate)
		if on_frame then
			on_frame()
		end
	end
end

-- A key pressed or let go, as UserInputService reports it.
function Fake.key(place, code: string, down: boolean)
	local uis = place.services.UserInputService
	local input = {
		KeyCode = Types.Enum.KeyCode[code],
		UserInputType = Types.Enum.UserInputType.Keyboard,
		UserInputState = if down
			then Types.Enum.UserInputState.Begin
			else Types.Enum.UserInputState.End,
		Position = Types.v3(0, 0, 0),
		Delta = Types.v3(0, 0, 0),
	}
	local held = rawget(uis, "_held") or {}
	held[code] = down or nil
	rawset(uis, "_held", held)
	if down then
		uis.InputBegan:Fire(input, false)
	else
		uis.InputEnded:Fire(input, false)
	end
end

Fake.Types = Types
return Fake
