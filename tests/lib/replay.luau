--!strict
-- A recorded session: every tick's inputs as InputFrame bytes and the
-- world's state every CHECKPOINT ticks. Replayed into a fresh world it must
-- match at every checkpoint: the determinism the network schemes rely on.
local InputFrame = require("../../src/sim/input_frame")
local SimWorld = require("../../src/sim/sim_world")

local CHECKPOINT = 60

export type Replay = { players: number, ticks: { string }, checks: { [number]: string } }

local Replay = {}

function Replay.new(players: number): Replay
	return { players = players, ticks = {}, checks = {} }
end

-- Records the tick's inputs, steps the world and checkpoints it.
function Replay.step(r: Replay, w: SimWorld.SimWorld, inputs: { InputFrame.InputFrame })
	local bytes = {}
	for _, f in inputs do
		table.insert(bytes, InputFrame.to_bytes(f))
	end
	table.insert(r.ticks, table.concat(bytes))
	SimWorld.step(w, inputs)
	if w.tick % CHECKPOINT == 0 then
		r.checks[w.tick] = SimWorld.state(w)
	end
end

-- Plays the recording into w from its start: the first tick whose
-- checkpoint differs, or -1.
function Replay.verify(r: Replay, w: SimWorld.SimWorld): number
	for _, bytes in r.ticks do
		local inputs = {}
		for i = 1, r.players do
			table.insert(inputs, InputFrame.from_bytes(bytes, (i - 1) * InputFrame.BYTES + 1))
		end
		SimWorld.step(w, inputs)
		local want = r.checks[w.tick]
		if want and want ~= SimWorld.state(w) then
			return w.tick
		end
	end
	return -1
end

return Replay
