--!strict
-- One player's intent for one sim tick: the only thing that crosses from
-- devices into the sim. move is a world-space (x, z) direction (the client
-- turns stick and camera into it), quantized to 1/127 so it crosses the
-- network in three bytes and replays bit-identical. Ported from PoLR 2
-- sim/input_frame.gd.

local QUANT = 127

export type InputFrame = {
	-- x and z of the wanted direction, each in [-1, 1], length at most 1.
	x: number,
	z: number,
	buttons: number,
}

local InputFrame = {
	SPRINT = 1,
	PLANT = 2,
	-- The emote; rounds give it their own uses. The sim ignores it for now.
	BARK = 4,
	BYTES = 3,
}

function InputFrame.make(x: number, z: number, buttons: number?): InputFrame
	local len = math.sqrt(x * x + z * z)
	if len > 1 then
		x /= len
		z /= len
	end
	-- + 0 turns -0 into 0: the bytes carry no sign on zero, and atan2 tells
	-- them apart.
	return table.freeze({
		x = math.round(x * QUANT) / QUANT + 0,
		z = math.round(z * QUANT) / QUANT + 0,
		buttons = buttons or 0,
	})
end

InputFrame.IDLE = InputFrame.make(0, 0)

function InputFrame.held(f: InputFrame, act: number): boolean
	return bit32.band(f.buttons, act) ~= 0
end

function InputFrame.length(f: InputFrame): number
	return math.sqrt(f.x * f.x + f.z * f.z)
end

-- Three bytes: x and z as signed bytes, then the button bits.
function InputFrame.to_bytes(f: InputFrame): string
	return string.pack("<i1i1B", math.round(f.x * QUANT), math.round(f.z * QUANT), f.buttons)
end

function InputFrame.from_bytes(s: string, offset: number?): InputFrame
	local x, z, b = string.unpack("<i1i1B", s, offset or 1)
	return table.freeze({ x = x / QUANT, z = z / QUANT, buttons = b })
end

return InputFrame
