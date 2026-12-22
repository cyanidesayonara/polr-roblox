--!strict
-- The away autopilot (BACKLOG item 53): off unless Configs' AwaySeconds
-- turns it on; then a person idle that long has their dog walked by an
-- easy bot, their first input takes the leash back with nothing lost, and
-- a round they were away for earns them no points or win.
local InputFrame = require("../../src/sim/input_frame")
local PartyHost = require("../../src/sim/party_host")
local SimClock = require("../../src/sim/sim_clock")
local Stats = require("../../src/sim/stats")
local T = require("../lib/t")

local SEED = 2026
local ME = 1001

local function restore()
	PartyHost.AWAY_AFTER = 0
	PartyHost.tune(PartyHost.new("A", SEED), { fetch_seconds = 180, scoreboard_seconds = 8 })
end

-- Inputs numbered from first, as a client sends them.
local function send(h: PartyHost.PartyHost, first: number, frames: { InputFrame.InputFrame })
	local parts = { string.pack("<I4B", first, #frames) }
	for _, f in frames do
		table.insert(parts, InputFrame.to_bytes(f))
	end
	PartyHost.receive(h, ME, table.concat(parts))
end

local function run(h: PartyHost.PartyHost, seconds: number)
	for _ = 1, math.round(seconds * SimClock.HZ) do
		PartyHost.step(h)
	end
end

local function dog(h: PartyHost.PartyHost): vector
	return (h.scheme.where(ME) :: any).dog
end

T.test("off unless turned on: an idle person's dog stays theirs", function()
	restore()
	local h = PartyHost.new("A", SEED)
	PartyHost.join(h, ME)
	run(h, 120)
	T.ok(not PartyHost.away(h, ME), "no autopilot")
	T.eq(next(h.pilots), nil, "no pilot brains")
end)

T.test("after AwaySeconds idle a bot walks the dog, and one input hands it back", function()
	local h = PartyHost.new("A", SEED)
	PartyHost.tune(h, { away_seconds = 30 })
	T.eq(PartyHost.AWAY_AFTER, 30, "set at once")
	PartyHost.join(h, ME)
	-- Idle inputs count as away as much as none at all.
	local seq = 0
	for _ = 1, 29 do
		local frames = {}
		for _ = 1, SimClock.HZ do
			table.insert(frames, InputFrame.IDLE)
		end
		for k = 1, #frames, 10 do
			local batch = table.move(frames, k, math.min(k + 9, #frames), 1, {})
			send(h, seq + 1, batch)
			seq += #batch
			run(h, #batch / SimClock.HZ)
		end
	end
	T.ok(not PartyHost.away(h, ME), "not yet at 29 s")
	local before = dog(h)
	run(h, 6)
	T.ok(PartyHost.away(h, ME), "away past 30 s")
	T.ok(vector.magnitude(dog(h) - before) > 1, "the bot walks the dog")
	T.ok(h.brains[ME] == nil, "never counted among the bots")
	-- One real input, numbered on from where the client left off.
	send(h, seq + 1, { InputFrame.make(1, 0) })
	run(h, 2 / SimClock.HZ)
	T.ok(not PartyHost.away(h, ME), "the leash is theirs again")
	local slot = h.scheme.index and (h.scheme :: any).index(ME)
	T.ok(slot ~= nil and slot > 0, "still seated")
	-- And their inputs keep counting: moving holds the autopilot off.
	for k = 1, 40 * SimClock.HZ, 10 do
		local batch = table.create(10, InputFrame.make(0, 1))
		send(h, seq + 1 + k, batch)
		run(h, 10 / SimClock.HZ)
	end
	T.ok(not PartyHost.away(h, ME), "a player who plays is never away")
	restore()
end)

T.test("a round spent away earns no points and no win", function()
	local h = PartyHost.new("A", SEED)
	PartyHost.tune(h, { away_seconds = 20, fetch_seconds = 60, scoreboard_seconds = 3 })
	PartyHost.join(h, ME)
	local ended = h.rounds_ended
	for _ = 1, 80 * SimClock.HZ do
		PartyHost.step(h)
		if h.rounds_ended ~= ended then
			break
		end
	end
	local r = h.last_result
	T.ok(r ~= nil, "a round ended")
	T.ok(table.find((r :: any).away, ME) ~= nil, "it names the away player")
	local points, winner = Stats.awards((r :: any).ids, (r :: any).scores, (r :: any).away)
	T.eq(points[ME], nil, "no points for the bot's play")
	T.ok(winner ~= ME, "and no win")
	T.ok(Stats.awards({ 1, 2 }, { 5, 3 }, nil) ~= nil, "nobody away")
	local p2, w2 = Stats.awards({ 1, 2 }, { 5, 3 }, { 1 })
	T.eq(w2, nil, "the top score was away: nobody wins")
	T.eq(p2[2], 3, "the other keeps their points")
	restore()
end)

T.test("Configs' AwaySeconds is held to range, and 0 turns it off", function()
	local h = PartyHost.new("A", SEED)
	PartyHost.tune(h, { away_seconds = 5 })
	T.eq(PartyHost.AWAY_AFTER, 20, "held to 20 s at least")
	PartyHost.tune(h, { away_seconds = 0 })
	T.eq(PartyHost.AWAY_AFTER, 0, "off")
	restore()
end)

return T
