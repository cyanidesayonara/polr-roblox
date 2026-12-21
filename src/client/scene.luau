--!strict
-- What the client entry asks of a networking scheme (scheme_a, scheme_b):
-- take this player's ticks, say what to send and take what comes, and say
-- where each pair is to be drawn this frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sim = ReplicatedStorage:WaitForChild("Sim")
local InputFrame = require(Sim:WaitForChild("input_frame"))

local PairView = require("./pair_view")

export type Drawn = {
	id: number, -- the player's
	seat: number, -- picks the coat
	own: boolean,
	barked: boolean,
	pose: PairView.Pose,
	rope: { vector },
}

export type Scheme = {
	step: (frame: InputFrame.InputFrame) -> (),
	outbox: () -> string?,
	receive: (msg: string) -> (),
	drawn: (dt: number) -> { Drawn },
	stop_human: (seconds: number) -> (),
	-- Has every human walk a round's own loop (SimWorld.walk), nil their
	-- own; nil where this client's world does not step every human.
	walk: ((points: { vector }?) -> ())?,
	-- How much every human steps out for a pull (SimWorld.eager); nil
	-- where this client's world does not step every human.
	eager: ((amount: number) -> ())?,
	-- Has each human walk a lane of his own (SimWorld.lanes), nil his own
	-- route; nil where this client's world does not step every human.
	lanes: ((lanes: { { vector } }?) -> ())?,
}

return {}
