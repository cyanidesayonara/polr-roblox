--!nocheck
-- A whole party of machines under Lune (BACKLOG item 56): one place runs
-- src/server/main.server.luau, and every guest is a place of their own
-- running src/client/main.client.luau, with their own screen, clock,
-- frame rate and connection. Between them go only the things Roblox
-- carries: remotes, Net's and the players' attributes, the player list
-- and leaderstats. Remotes are reliable and in order, as RemoteEvents
-- are, so a bad connection means late, never lost. What it cannot show:
-- Roblox's own bandwidth limits and throttling.
local Fake = require("./fake_roblox")

local Party = {}

local SERVER_RATE = 60 -- Hz, Roblox's heartbeat
local LOAD_SECONDS = 1.5 -- between a player joining and their client running

local function copy(value)
	if type(value) == "buffer" then
		local b = buffer.create(buffer.len(value))
		buffer.copy(b, 0, value)
		return b
	end
	return value
end

-- options: net_attributes, configs and stores, as Fake.game takes them.
function Party.new(options: any?)
	local o = options or {}
	local server = Fake.place({ name = "Server" })
	server.configs = o.configs
	server.stores = o.stores or {}
	-- The server is nobody's machine.
	server.player.Parent = nil
	for k, v in o.net_attributes or {} do
		server.net:SetAttribute(k, v)
	end
	local party = {
		server = server,
		guests = {}, -- in the order they came
		t = 0,
		next_server = 0,
		seed = 1,
		bytes_down = 0, -- to every guest, all told
		messages_down = 0,
	}
	for _, remote in server.net:GetChildren() do
		rawset(remote, "_link", function(to, args)
			for _, g in party.guests do
				if to == nil or to == g.on_server then
					for k = 1, args.n do
						if type(args[k]) == "buffer" then
							party.bytes_down += buffer.len(args[k])
						end
					end
					party.messages_down += 1
					Party.send(party, g, "down", function()
						local at = g.place.net:FindFirstChild(remote.Name)
						local out = {}
						for k = 1, args.n do
							out[k] = copy(args[k])
						end
						at.OnClientEvent:Fire(table.unpack(out, 1, args.n))
					end)
				end
			end
		end)
	end
	Fake.start_server(server)
	return party
end

local function noise(party): number
	party.seed = (party.seed * 1103515245 + 12345) % 2147483648
	return party.seed / 2147483648
end

-- Puts fn on guest g's wire; it lands after half their round trip plus
-- jitter, never before what was sent earlier.
function Party.send(party, g, way: "up" | "down", fn)
	local wire = g[way]
	local late = g.ping / 2 + noise(party) * g.jitter
	-- A stall holds everything sent during it, then lets it all go at once.
	if party.t < g.stalled_until then
		late += g.stalled_until - party.t
	end
	local at = math.max(party.t + late, wire.last)
	wire.last = at
	table.insert(wire.queue, { at = at, fn = fn })
end

local function deliver(party, g, way: "up" | "down")
	local wire = g[way]
	while wire.queue[1] and wire.queue[1].at <= party.t do
		table.remove(wire.queue, 1).fn()
	end
end

-- A player as another machine sees them.
local function mirror(place, id: number, name: string)
	local p = Fake.instance("Player", { Name = name, DisplayName = name, UserId = id })
	p.Parent = place.services.Players
	place.services.Players.PlayerAdded:Fire(p)
	return p
end

-- A guest joins: name, id, device (a name in Gui.DEVICES), ping (s, round
-- trip), jitter (s), fps, load (s until their client runs).
function Party.join(party, o: any)
	local place = Fake.place({ user_id = o.id, name = o.name, device = o.device })
	place.now = party.server.now
	local g = {
		name = o.name,
		id = o.id,
		place = place,
		ping = o.ping or 0.08,
		jitter = o.jitter or 0.01,
		fps = o.fps or 60,
		stalled_until = 0,
		up = { queue = {}, last = 0 },
		down = { queue = {}, last = 0 },
		starts = party.t + (o.load or LOAD_SECONDS),
		next = party.t + (o.load or LOAD_SECONDS),
		running = false,
		sees = { [o.id] = place.player }, -- player instances here, by id
		told = {}, -- attributes already sent to this guest
	}
	for _, remote in place.net:GetChildren() do
		rawset(remote, "_link", function(_, args)
			Party.send(party, g, "up", function()
				if g.on_server.Parent then
					local at = party.server.net:FindFirstChild(remote.Name)
					at.OnServerEvent:Fire(g.on_server, table.unpack(args, 1, args.n))
				end
			end)
		end)
	end
	table.insert(party.guests, g)
	g.on_server = mirror(party.server, o.id, o.name)
	return g
end

function Party.leave(party, g)
	table.remove(party.guests, table.find(party.guests, g))
	party.server.services.Players.PlayerRemoving:Fire(g.on_server)
	g.on_server.Parent = nil
end

-- What the server changed since this guest was last told: attributes, the
-- player list and the leaderboard.
local function replicate(party, g)
	local function tell(key: string, value: any, apply)
		if g.told[key] ~= value then
			g.told[key] = value
			Party.send(party, g, "down", apply)
		end
	end
	for name, value in party.server.net:GetAttributes() do
		tell(`net.{name}`, value, function()
			g.place.net:SetAttribute(name, value)
		end)
	end
	local here = {}
	for _, other in party.guests do
		here[other.id] = true
		tell(`player.{other.id}`, true, function()
			if g.sees[other.id] == nil then
				g.sees[other.id] = mirror(g.place, other.id, other.name)
			end
		end)
		for name, value in other.on_server:GetAttributes() do
			tell(`{other.id}.{name}`, value, function()
				if g.sees[other.id] then
					g.sees[other.id]:SetAttribute(name, value)
				end
			end)
		end
	end
	for key in g.told do
		local id = tonumber(string.match(key, "^player%.(.+)$"))
		if id and not here[id] and g.told[key] then
			tell(key, false, function()
				local p = g.sees[id]
				if p then
					g.place.services.Players.PlayerRemoving:Fire(p)
					p.Parent = nil
					g.sees[id] = nil
				end
			end)
		end
	end
end

-- Runs every machine for seconds, each at its own frame rate; on_frame(g)
-- runs after each guest's frame, on_frame(nil) after each of the server's.
function Party.run(party, seconds: number, on_frame: ((any) -> ())?)
	local stop = party.t + seconds
	while true do
		local at, who = party.next_server, nil
		for _, g in party.guests do
			if g.next < at then
				at, who = g.next, g
			end
		end
		if at > stop then
			party.t = stop
			return
		end
		party.t = at
		if who == nil then
			for _, g in party.guests do
				deliver(party, g, "up")
			end
			Fake.frame(party.server, 1 / SERVER_RATE)
			for _, g in party.guests do
				replicate(party, g)
			end
			party.next_server += 1 / SERVER_RATE
		else
			if not who.running then
				-- What replicated while loading is there before scripts run;
				-- remotes wait for someone to listen, as on Roblox.
				who.running = true
				for name, value in party.server.net:GetAttributes() do
					who.place.net:SetAttribute(name, value)
				end
				for name, value in who.on_server:GetAttributes() do
					who.place.player:SetAttribute(name, value)
				end
				for _, other in party.guests do
					if who.sees[other.id] == nil then
						who.sees[other.id] = mirror(who.place, other.id, other.name)
					end
				end
				Fake.start_client(who.place)
			end
			deliver(party, who, "down")
			Fake.frame(who.place, 1 / who.fps)
			who.next += 1 / who.fps
		end
		if on_frame then
			on_frame(who)
		end
	end
end

function Party.key(g, code: string, down: boolean)
	Fake.key(g.place, code, down)
end

-- The pair named name as guest g sees it, or nil.
function Party.pair(g, name: string)
	for _, f in g.place.workspace:GetChildren() do
		if f.Name == "Pair" then
			for _, d in f:GetDescendants() do
				if d.ClassName == "TextLabel" and d.Text == name then
					return f
				end
			end
		end
	end
	return nil
end

function Party.pairs(g): { any }
	local out = {}
	for _, f in g.place.workspace:GetChildren() do
		if f.Name == "Pair" then
			table.insert(out, f)
		end
	end
	return out
end

return Party
