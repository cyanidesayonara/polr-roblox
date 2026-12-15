--!strict
-- The leash in the network's form (SimWorld.state's wire, BACKLOG item 31),
-- about half the size: each point as a 16-bit offset from `anchor` (the
-- dog) and a 16-bit step since the tick before, touch and grounded only
-- where set. Loading it puts each point within AT / 2 of where it was on
-- each axis and each inner point's step within STEP / 2. The ends' prev,
-- set only at a reset, goes exactly. RopeSim.state adds the tail.
local T = require("./rope_tuning")
local Types = require("./rope_types")

type Rope = Types.Rope

local N = T.N

local RopeWire = {}

RopeWire.AT = 1 / 2048 -- m: offsets reach 16 m, past any leash
RopeWire.STEP = 1 / 32768 -- m: steps reach 1 m a tick

local function q16(x: number, unit: number): number
	return math.clamp(math.round(x / unit), -32768, 32767)
end

function RopeWire.pack(rope: Rope, anchor: vector): string
	local parts = table.create(N + 2)
	local marks = {}
	for i = 1, N do
		local p = rope.points[i]
		local o, d = p - anchor, p - rope.prev[i]
		local A, S = RopeWire.AT, RopeWire.STEP
		parts[i] = string.pack(
			"<i2i2i2i2i2i2",
			q16(o.x, A),
			q16(o.y, A),
			q16(o.z, A),
			q16(d.x, S),
			q16(d.y, S),
			q16(d.z, S)
		)
		local touch, grounded = rope.touch[i] or 0, rope.grounded[i] or 0
		if touch ~= 0 or grounded ~= 0 then
			table.insert(marks, string.pack("<Bi2B", i, touch, grounded))
		end
	end
	parts[N + 1] = string.pack("<B", #marks) .. table.concat(marks)
	-- The ends' prev is set only at a reset, so it lies far behind them;
	-- RopeCross reads it, so it goes as it is.
	local a, b = rope.prev[1], rope.prev[N]
	parts[N + 2] = string.pack("<ffffff", a.x, a.y, a.z, b.x, b.y, b.z)
	return table.concat(parts)
end

function RopeWire.unpack(rope: Rope, s: string, pos: number, anchor: vector): number
	local A, S = RopeWire.AT, RopeWire.STEP
	for i = 1, N do
		local ox, oy, oz, dx, dy, dz, after = string.unpack("<i2i2i2i2i2i2", s, pos)
		local p = anchor + vector.create(ox * A, oy * A, oz * A)
		rope.points[i] = p
		rope.prev[i] = p - vector.create(dx * S, dy * S, dz * S)
		rope.touch[i] = 0
		rope.grounded[i] = 0
		pos = after
	end
	local marks, at = string.unpack("<B", s, pos)
	pos = at
	for _ = 1, marks do
		local i, touch, grounded, after = string.unpack("<Bi2B", s, pos)
		rope.touch[i] = touch
		rope.grounded[i] = grounded
		pos = after
	end
	local ax, ay, az, bx, by, bz, after = string.unpack("<ffffff", s, pos)
	rope.prev[1] = vector.create(ax, ay, az)
	rope.prev[N] = vector.create(bx, by, bz)
	return after
end

return RopeWire
