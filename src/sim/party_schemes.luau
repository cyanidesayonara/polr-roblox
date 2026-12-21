--!strict
-- The two networking schemes as PartyHost uses them (src/sim/party_host.luau):
-- what each does with players, messages and ticks, and where a player's
-- pair is for each round's host. Split from party_host, which had reached
-- its line limit. Pure Luau.
--   A (BACKLOG item 8): the server steps the one true plaça.
--   B (item 9): each client steps its own pair; the server checks poses.
local FetchHost = require("./fetch_host")
local InputFrame = require("./input_frame")
local Layout = require("./layout")
local NetBServer = require("./net_b_server")
local NetServer = require("./net_server")
local RopeCross = require("./rope_cross")
local SimWorld = require("./sim_world")
local TagHost = require("./tag_host")
local TangleHost = require("./tangle_host")
local WhirlSim = require("./whirl_sim")
local placa_doc = require("./layouts/grey_placa")

local PartySchemes = {}

-- What each scheme does with players, messages and ticks.
export type Scheme = {
	max_pairs: number,
	join: (id: number) -> boolean,
	leave: (id: number) -> (),
	receive: (id: number, msg: string) -> (),
	step: () -> string?, -- a message for everyone when one is due
	where: (id: number) -> TagHost.Where?, -- a player's pair, for Tag
	fetch_where: (id: number) -> FetchHost.Where?, -- a player's pair, for Fetch
	take_barks: () -> { number }, -- player ids who barked since the last tick
	stop_human: (id: number, seconds: number) -> (),
	tug: (id: number) -> number?, -- the pair's TugSim state, nil before it shows
	-- A player's pair for Tangle: only a scheme that steps the one true
	-- plaça knows whose leashes cross, so nil in scheme B.
	tangle_where: ((id: number) -> TangleHost.Where?)?,
	-- An input the server makes for a pair it steps; nil when it steps none.
	feed: ((id: number, f: InputFrame.InputFrame) -> ())?,
	world: (() -> SimWorld.SimWorld)?, -- the world it steps, if it steps one
	-- A player's pair in that world, 0 for none.
	index: ((id: number) -> number)?,
	-- Seconds a player's own inputs have been idle, and the server's
	-- steering of their pair in their place (nil hands it back): the away
	-- autopilot. Only where the server steps the pairs.
	idle_seconds: ((id: number) -> number)?,
	steer: ((id: number, f: InputFrame.InputFrame?) -> ())?,
}

function PartySchemes.a(options: SimWorld.Options): Scheme
	local server = NetServer.new(Layout.from_doc(placa_doc), options)
	local function index(id: number): number
		for i, slot in server.slots do
			if slot.id == id then
				return i
			end
		end
		return 0
	end
	return {
		max_pairs = NetServer.MAX_PAIRS,
		join = function(id)
			return NetServer.join(server, id)
		end,
		leave = function(id)
			NetServer.leave(server, id)
		end,
		receive = function(id, msg)
			NetServer.receive(server, id, msg)
		end,
		step = function()
			NetServer.step(server)
			if server.world.tick % NetServer.SNAPSHOT_EVERY == 0 then
				return NetServer.snapshot(server)
			end
			return nil
		end,
		where = function(id)
			local i = index(id)
			if i == 0 then
				return nil
			end
			local w = server.world
			return {
				dog = w.dogs[i].position,
				human = w.humans[i].position,
				rope = w.ropes[i].points,
			}
		end,
		fetch_where = function(id)
			local i = index(id)
			if i == 0 then
				return nil
			end
			local w = server.world
			return {
				dog = w.dogs[i].position,
				human = w.humans[i].position,
				planted = w.dogs[i].planted,
				whirling = w.whirls[i].state == WhirlSim.State.WHIRLING,
				flung = w.whirls[i].state == WhirlSim.State.FLUNG,
			}
		end,
		take_barks = function()
			return NetServer.take_barks(server)
		end,
		stop_human = function(id, seconds)
			NetServer.stop_human(server, id, seconds)
		end,
		tug = function(id)
			local i = index(id)
			return if i == 0 then nil else server.world.tugs[i].state
		end,
		tangle_where = function(id)
			local i = index(id)
			if i == 0 then
				return nil
			end
			local w = server.world
			return {
				dog = w.dogs[i].position,
				human = w.humans[i].position,
				rope = w.ropes[i].points,
				flung = w.whirls[i].state == WhirlSim.State.FLUNG,
				crossings = if w.cross then RopeCross.crossed_with(w.cross, #w.ropes, i) else 0,
			}
		end,
		feed = function(id, f)
			NetServer.feed(server, id, f)
		end,
		world = function()
			return server.world
		end,
		index = index,
		idle_seconds = function(id)
			return NetServer.idle_seconds(server, id)
		end,
		steer = function(id, f)
			NetServer.steer(server, id, f)
		end,
	}
end

function PartySchemes.b(): Scheme
	local server = NetBServer.new(Layout.from_doc(placa_doc))
	local function pose_of(id: number)
		for _, seat in server.seats do
			if seat.id == id then
				return seat.pose
			end
		end
		return nil
	end
	return {
		max_pairs = NetBServer.MAX_PAIRS,
		join = function(id)
			return NetBServer.join(server, id)
		end,
		leave = function(id)
			NetBServer.leave(server, id)
		end,
		receive = function(id, msg)
			NetBServer.receive(server, id, msg)
		end,
		step = function()
			NetBServer.step(server)
			if server.tick % NetBServer.SEND_EVERY == 0 then
				return NetBServer.snapshot(server)
			end
			return nil
		end,
		where = function(id)
			local pose = pose_of(id)
			if pose == nil then
				return nil
			end
			return { dog = pose.dog, human = pose.human, rope = pose.rope }
		end,
		fetch_where = function(id)
			local pose = pose_of(id)
			if pose == nil then
				return nil
			end
			return {
				dog = pose.dog,
				human = pose.human,
				planted = pose.planted,
				whirling = pose.whirl_state == WhirlSim.State.WHIRLING,
				flung = pose.whirl_state == WhirlSim.State.FLUNG,
			}
		end,
		take_barks = function()
			return NetBServer.take_barks(server)
		end,
		stop_human = function(_id, _seconds) end,
		tug = function(id)
			local pose = pose_of(id)
			return if pose then pose.tug_state else nil
		end,
	}
end

return PartySchemes
