--!strict
--!native
-- Trigonometry and exp that give the same bits on every platform. The C
-- library's sin, cos, atan2 and exp round differently from machine to machine
-- in the last bit, so two clients' ropes would drift apart; these use only
-- + - * / and floor, which IEEE 754 makes exact everywhere. The polynomials
-- and constants are fdlibm's, in double precision. Everything under src/sim
-- calls these, never math.sin and friends. Ported from PoLR 2 sim/sim_math.gd.
--
-- Also the small Godot helpers the sim was written against (wrapf, lerpf,
-- smoothstep), so the port reads like its source.

local TWO_M28 = 1 / 268435456
local TWO_66 = 4294967296 * 4294967296 * 4
-- exp() clamps its argument here: past it the result over- or underflows.
local EXP_LIMIT = 700

local PI = 3.141592653589793
local TAU = 2 * PI

-- pi/2 in three parts (Cody-Waite): the first two have 33 bits, so n times
-- either is exact for any n under 2^20.
local PIO2_1 = 1686629713 / 2 ^ 30
local PIO2_2 = 2242054355 / 2 ^ 62 / 2 ^ 3
local PIO2_2T = 5376105825661043 / 2 ^ 62 / 2 ^ 59
local INV_PIO2 = 5734161139222659 / 2 ^ 53
local PI_LO = 4967757600021511 / 2 ^ 62 / 2 ^ 43

local S1 = -6004799503160649 / 2 ^ 55
local S2 = 2401919801261139 / 2 ^ 58
local S3 = -7320136532976085 / 2 ^ 62 / 2 ^ 3
local S4 = 6506786730409597 / 2 ^ 62 / 2 ^ 9
local S5 = -7571127717829867 / 2 ^ 62 / 2 ^ 16
local S6 = 1537454791456095 / 2 ^ 62 / 2 ^ 21

local C1 = 1501199875790163 / 2 ^ 55
local C2 = -6405119470031223 / 2 ^ 62
local C3 = 457508533350745 / 2 ^ 62 / 2 ^ 2
local C4 = -5205429506036397 / 2 ^ 62 / 2 ^ 12
local C5 = 1261860039765105 / 2 ^ 62 / 2 ^ 17
local C6 = -1757820317994549 / 2 ^ 62 / 2 ^ 25

local ATAN_HI = {
	8352332796509007 / 2 ^ 54,
	884279719003555 / 2 ^ 50,
	8852218891597467 / 2 ^ 53,
	884279719003555 / 2 ^ 49,
}
local ATAN_LO = {
	3683087214424817 / 2 ^ 62 / 2 ^ 45,
	4967757600021511 / 2 ^ 62 / 2 ^ 45,
	4511882386918333 / 2 ^ 62 / 2 ^ 46,
	4967757600021511 / 2 ^ 62 / 2 ^ 44,
}
local AT0 = 6004799503160589 / 2 ^ 54
local AT1 = -1801439850937073 / 2 ^ 53
local AT2 = 5146970997949439 / 2 ^ 55
local AT3 = -8006398829074033 / 2 ^ 56
local AT4 = 3275337272528951 / 2 ^ 55
local AT5 = -5542580929731181 / 2 ^ 56
local AT6 = 4799809039908177 / 2 ^ 56
local AT7 = -4203530284924621 / 2 ^ 56
local AT8 = 7172437082246635 / 2 ^ 57
local AT9 = -5264754476739631 / 2 ^ 57
local AT10 = 4694068057790993 / 2 ^ 58

local LN2_HI = 2977044471 / 2 ^ 32
local LN2_LO = 3691024475790907 / 2 ^ 62 / 2 ^ 22
local INV_LN2 = 3248660424278399 / 2 ^ 51
local P1 = 3002399751580319 / 2 ^ 54
local P2 = -6405119469862291 / 2 ^ 61
local P3 = 1220022702274443 / 2 ^ 62 / 2 ^ 2
local P4 = -7807914560613361 / 2 ^ 62 / 2 ^ 10
local P5 = 390835970239053 / 2 ^ 62 / 2 ^ 11

local SimMath = {
	PI = PI,
	TAU = TAU,
	INF = math.huge,
}

-- x - n * pi/2, for |x| up to about 1e6.
local function reduce(x: number, n: number): number
	return ((x - n * PIO2_1) - n * PIO2_2) - n * PIO2_2T
end

-- sin on [-pi/4, pi/4].
local function ksin(x: number): number
	local z = x * x
	local v = z * x
	local r = S2 + z * (S3 + z * (S4 + z * (S5 + z * S6)))
	return x + v * (S1 + z * r)
end

-- cos on [-pi/4, pi/4].
local function kcos(x: number): number
	local z = x * x
	local r = z * (C1 + z * (C2 + z * (C3 + z * (C4 + z * (C5 + z * C6)))))
	local hz = 0.5 * z
	local w = 1 - hz
	return w + (((1 - w) - hz) + z * r)
end

-- atan of a non-negative x.
local function katan(x: number): number
	if x >= TWO_66 then
		return ATAN_HI[4] + ATAN_LO[4]
	end
	local id = 0
	local t = x
	if x < 0.4375 then
		if x < TWO_M28 then
			return x
		end
	elseif x < 1.1875 then
		if x < 0.6875 then
			id = 1
			t = (2 * x - 1) / (2 + x)
		else
			id = 2
			t = (x - 1) / (x + 1)
		end
	elseif x < 2.4375 then
		id = 3
		t = (x - 1.5) / (1 + 1.5 * x)
	else
		id = 4
		t = -1 / x
	end
	local z = t * t
	local w = z * z
	local odd = z * (AT0 + w * (AT2 + w * (AT4 + w * (AT6 + w * (AT8 + w * AT10)))))
	local even = w * (AT1 + w * (AT3 + w * (AT5 + w * (AT7 + w * AT9))))
	if id == 0 then
		return t - t * (odd + even)
	end
	return ATAN_HI[id] - ((t * (odd + even) - ATAN_LO[id]) - t)
end

-- 2^k exactly, by doubling or halving.
local function pow2(k: number): number
	local out = 1
	local step = if k > 0 then 2 else 0.5
	for _ = 1, math.abs(k) do
		out *= step
	end
	return out
end

function SimMath.sin(x: number): number
	local n = math.floor(x * INV_PIO2 + 0.5)
	local r = reduce(x, n)
	local q = n % 4
	if q == 0 then
		return ksin(r)
	elseif q == 1 then
		return kcos(r)
	elseif q == 2 then
		return -ksin(r)
	end
	return -kcos(r)
end

function SimMath.cos(x: number): number
	local n = math.floor(x * INV_PIO2 + 0.5)
	local r = reduce(x, n)
	local q = n % 4
	if q == 0 then
		return kcos(r)
	elseif q == 1 then
		return -ksin(r)
	elseif q == 2 then
		return -kcos(r)
	end
	return ksin(r)
end

-- atan2(y, x) in [-PI, PI], as the C library, signed zeros included.
function SimMath.atan2(y: number, x: number): number
	if y == 0 then
		local x_neg = x < 0 or (x == 0 and 1 / x < 0)
		if not x_neg then
			return y
		end
		return if 1 / y < 0 then -PI else PI
	end
	if x == 0 then
		return if y > 0 then ATAN_HI[4] + ATAN_LO[4] else -(ATAN_HI[4] + ATAN_LO[4])
	end
	local z = katan(math.abs(y / x))
	if x > 0 then
		return if y > 0 then z else -z
	end
	if y > 0 then
		return PI - (z - PI_LO)
	end
	return (z - PI_LO) - PI
end

function SimMath.exp(x: number): number
	local v = math.clamp(x, -EXP_LIMIT, EXP_LIMIT)
	if math.abs(v) < TWO_M28 then
		return 1 + v
	end
	local k = math.floor(v * INV_LN2 + 0.5)
	local hi = v - k * LN2_HI
	local lo = k * LN2_LO
	local r = hi - lo
	local t = r * r
	local c = r - t * (P1 + t * (P2 + t * (P3 + t * (P4 + t * P5))))
	local y = 1 - ((lo - (r * c) / (2 - c)) - hi)
	return y * pow2(k)
end

-- The signed angle from (ax, ay) to (bx, by), in (-PI, PI].
function SimMath.turn(ax: number, ay: number, bx: number, by: number): number
	return SimMath.atan2(ax * by - ay * bx, ax * bx + ay * by)
end

-- Godot's wrapf: value wrapped into [lo, hi).
function SimMath.wrapf(value: number, lo: number, hi: number): number
	local range = hi - lo
	if range == 0 then
		return lo
	end
	return value - range * math.floor((value - lo) / range)
end

function SimMath.lerpf(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function SimMath.smoothstep(from: number, to: number, x: number): number
	if from == to then
		return if x < from then 0 else 1
	end
	local t = math.clamp((x - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

function SimMath.is_finite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

return SimMath
