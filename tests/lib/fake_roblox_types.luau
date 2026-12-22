--!nocheck
-- Roblox's value types for the fake Roblox (tests/lib/fake_roblox.luau):
-- Vector3, Vector2, CFrame, Color3, UDim, UDim2, Rect, the sequences and
-- ranges, TweenInfo and Enum. Real math where client code leans on it
-- (CFrame composition, lookAt, Euler angles, colors from hex), plain
-- records elsewhere. Not a Roblox match: enough to run the client's views
-- under Lune and check what they build.
local Api = require("./roblox_api")

local Types = {}

local function typed(name: string, mt: any)
	mt.__type = name
	return mt
end

-- Vector3 -------------------------------------------------------------------

local V3 = typed("Vector3", {})
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
-- Native vectors (the sim's) mix freely with Vector3, as they are one
-- type in Roblox.
local function parts(a)
	if type(a) == "vector" then
		return a.x, a.y, a.z
	end
	return a.X, a.Y, a.Z
end
V3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return if m > 0 then v3(v.X / m, v.Y / m, v.Z / m) else v3(0, 0, 0)
	elseif k == "x" then
		return v.X
	elseif k == "y" then
		return v.Y
	elseif k == "z" then
		return v.Z
	end
	return V3[k]
end
function V3.Dot(a, b)
	local ax, ay, az = parts(a)
	local bx, by, bz = parts(b)
	return ax * bx + ay * by + az * bz
end
function V3.Cross(a, b)
	local ax, ay, az = parts(a)
	local bx, by, bz = parts(b)
	return v3(ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx)
end
function V3.Lerp(a, b, t)
	local ax, ay, az = parts(a)
	local bx, by, bz = parts(b)
	return v3(ax + (bx - ax) * t, ay + (by - ay) * t, az + (bz - az) * t)
end
function V3.Abs(a)
	return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
end
function V3.Max(a, b)
	return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end
function V3.Min(a, b)
	return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
end
function V3.FuzzyEq(a, b, eps)
	return (a - b).Magnitude <= (eps or 1e-5)
end
V3.__add = function(a, b)
	local ax, ay, az = parts(a)
	local bx, by, bz = parts(b)
	return v3(ax + bx, ay + by, az + bz)
end
V3.__sub = function(a, b)
	local ax, ay, az = parts(a)
	local bx, by, bz = parts(b)
	return v3(ax - bx, ay - by, az - bz)
end
V3.__mul = function(a, b)
	if type(a) == "number" then
		return v3(b.X * a, b.Y * a, b.Z * a)
	elseif type(b) == "number" then
		return v3(a.X * b, a.Y * b, a.Z * b)
	end
	local ax, ay, az = parts(a)
	local bx, by, bz = parts(b)
	return v3(ax * bx, ay * by, az * bz)
end
V3.__div = function(a, b)
	if type(b) == "number" then
		return v3(a.X / b, a.Y / b, a.Z / b)
	end
	local ax, ay, az = parts(a)
	local bx, by, bz = parts(b)
	return v3(ax / bx, ay / by, az / bz)
end
V3.__unm = function(a)
	return v3(-a.X, -a.Y, -a.Z)
end
V3.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V3.__tostring = function(a)
	return `{a.X}, {a.Y}, {a.Z}`
end
Types.Vector3 = {
	new = v3,
	zero = v3(0, 0, 0),
	one = v3(1, 1, 1),
	xAxis = v3(1, 0, 0),
	yAxis = v3(0, 1, 0),
	zAxis = v3(0, 0, 1),
}
Types.v3 = v3
Types.parts = parts

-- Vector2 -------------------------------------------------------------------

local V2 = typed("Vector2", {})
local function v2(x, y)
	return setmetatable({ X = x or 0, Y = y or 0 }, V2)
end
V2.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y)
		return if m > 0 then v2(v.X / m, v.Y / m) else v2(0, 0)
	end
	return V2[k]
end
function V2.Dot(a, b)
	return a.X * b.X + a.Y * b.Y
end
function V2.Lerp(a, b, t)
	return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t)
end
V2.__add = function(a, b)
	return v2(a.X + b.X, a.Y + b.Y)
end
V2.__sub = function(a, b)
	return v2(a.X - b.X, a.Y - b.Y)
end
V2.__mul = function(a, b)
	if type(a) == "number" then
		return v2(b.X * a, b.Y * a)
	elseif type(b) == "number" then
		return v2(a.X * b, a.Y * b)
	end
	return v2(a.X * b.X, a.Y * b.Y)
end
V2.__div = function(a, b)
	if type(b) == "number" then
		return v2(a.X / b, a.Y / b)
	end
	return v2(a.X / b.X, a.Y / b.Y)
end
V2.__unm = function(a)
	return v2(-a.X, -a.Y)
end
V2.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y
end
Types.Vector2 = { new = v2, zero = v2(0, 0), one = v2(1, 1) }
Types.v2 = v2

-- CFrame: a position and a 3x3 rotation, rows r00..r22 ------------------------

local CF = typed("CFrame", {})
local function cf(px, py, pz, r)
	return setmetatable({
		px = px,
		py = py,
		pz = pz,
		r = r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 },
	}, CF)
end
local function mul_r(a, b)
	local o = {}
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1]
				+ a[i * 3 + 2] * b[3 + j + 1]
				+ a[i * 3 + 3] * b[6 + j + 1]
		end
	end
	return o
end
local function rot_x(a)
	local c, s = math.cos(a), math.sin(a)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function rot_y(a)
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rot_z(a)
	local c, s = math.cos(a), math.sin(a)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local function apply(r, x, y, z)
	return r[1] * x + r[2] * y + r[3] * z,
		r[4] * x + r[5] * y + r[6] * z,
		r[7] * x + r[8] * y + r[9] * z
end
local function transpose(r)
	return { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] }
end
CF.__index = function(c, k)
	if k == "Position" or k == "p" then
		return v3(c.px, c.py, c.pz)
	elseif k == "X" then
		return c.px
	elseif k == "Y" then
		return c.py
	elseif k == "Z" then
		return c.pz
	elseif k == "LookVector" then
		return v3(-c.r[3], -c.r[6], -c.r[9])
	elseif k == "RightVector" then
		return v3(c.r[1], c.r[4], c.r[7])
	elseif k == "UpVector" then
		return v3(c.r[2], c.r[5], c.r[8])
	elseif k == "XVector" then
		return v3(c.r[1], c.r[4], c.r[7])
	elseif k == "YVector" then
		return v3(c.r[2], c.r[5], c.r[8])
	elseif k == "ZVector" then
		return v3(c.r[3], c.r[6], c.r[9])
	elseif k == "Rotation" then
		return cf(0, 0, 0, c.r)
	end
	return CF[k]
end
CF.__mul = function(a, b)
	if getmetatable(b) == CF then
		local x, y, z = apply(a.r, b.px, b.py, b.pz)
		return cf(a.px + x, a.py + y, a.pz + z, mul_r(a.r, b.r))
	end
	local bx, by, bz = parts(b)
	local x, y, z = apply(a.r, bx, by, bz)
	return v3(a.px + x, a.py + y, a.pz + z)
end
CF.__add = function(a, b)
	local bx, by, bz = parts(b)
	return cf(a.px + bx, a.py + by, a.pz + bz, a.r)
end
CF.__sub = function(a, b)
	local bx, by, bz = parts(b)
	return cf(a.px - bx, a.py - by, a.pz - bz, a.r)
end
CF.__eq = function(a, b)
	if a.px ~= b.px or a.py ~= b.py or a.pz ~= b.pz then
		return false
	end
	for i = 1, 9 do
		if a.r[i] ~= b.r[i] then
			return false
		end
	end
	return true
end
function CF.Inverse(c)
	local t = transpose(c.r)
	local x, y, z = apply(t, -c.px, -c.py, -c.pz)
	return cf(x, y, z, t)
end
function CF.ToWorldSpace(a, b)
	return a * b
end
function CF.ToObjectSpace(a, b)
	return a:Inverse() * b
end
function CF.PointToWorldSpace(a, p)
	return a * p
end
function CF.PointToObjectSpace(a, p)
	return a:Inverse() * p
end
function CF.VectorToWorldSpace(a, v)
	local x, y, z = apply(a.r, parts(v))
	return v3(x, y, z)
end
function CF.VectorToObjectSpace(a, v)
	local x, y, z = apply(transpose(a.r), parts(v))
	return v3(x, y, z)
end
function CF.Lerp(a, b, t)
	-- Positions lerp; rotations lerp component-wise and are taken as they
	-- come (good enough for a test's camera).
	local r = {}
	for i = 1, 9 do
		r[i] = a.r[i] + (b.r[i] - a.r[i]) * t
	end
	return cf(a.px + (b.px - a.px) * t, a.py + (b.py - a.py) * t, a.pz + (b.pz - a.pz) * t, r)
end
function CF.GetComponents(c)
	local r = c.r
	return c.px, c.py, c.pz, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]
end
CF.components = CF.GetComponents
function CF.ToEulerAnglesYXZ(c)
	local r = c.r
	local x = math.asin(-math.clamp(r[6], -1, 1))
	if math.abs(r[6]) > 0.999999 then
		-- Straight up or down: yaw and roll turn alike, so all of it is yaw.
		return x, math.atan2(-r[7], r[1]), 0
	end
	local y = math.atan2(r[3], r[9])
	local z = math.atan2(r[4], r[5])
	return x, y, z
end
function CF.ToOrientation(c)
	return CF.ToEulerAnglesYXZ(c)
end
local function look_at(at, target, up)
	local ax, ay, az = parts(at)
	local tx, ty, tz = parts(target)
	local lx, ly, lz = tx - ax, ty - ay, tz - az
	local m = math.sqrt(lx * lx + ly * ly + lz * lz)
	if m < 1e-9 then
		return cf(ax, ay, az)
	end
	lx, ly, lz = lx / m, ly / m, lz / m
	local ux, uy, uz = 0, 1, 0
	if up then
		ux, uy, uz = parts(up)
	end
	-- right = look x up
	local rx, ry, rz = ly * uz - lz * uy, lz * ux - lx * uz, lx * uy - ly * ux
	local rm = math.sqrt(rx * rx + ry * ry + rz * rz)
	if rm < 1e-9 then
		rx, ry, rz = 1, 0, 0
	else
		rx, ry, rz = rx / rm, ry / rm, rz / rm
	end
	-- up2 = right x look
	local vx, vy, vz = ry * lz - rz * ly, rz * lx - rx * lz, rx * ly - ry * lx
	return cf(ax, ay, az, { rx, vx, -lx, ry, vy, -ly, rz, vz, -lz })
end
Types.CFrame = {
	new = function(a, b, c, ...)
		local extra = { ... }
		if a == nil then
			return cf(0, 0, 0)
		elseif type(a) == "number" then
			if #extra == 9 then
				return cf(a, b, c, extra)
			end
			return cf(a, b, c)
		end
		local x, y, z = parts(a)
		if b ~= nil then
			return look_at(a, b)
		end
		return cf(x, y, z)
	end,
	lookAt = look_at,
	Angles = function(x, y, z)
		return cf(0, 0, 0, mul_r(mul_r(rot_x(x or 0), rot_y(y or 0)), rot_z(z or 0)))
	end,
	fromEulerAnglesXYZ = function(x, y, z)
		return cf(0, 0, 0, mul_r(mul_r(rot_x(x or 0), rot_y(y or 0)), rot_z(z or 0)))
	end,
	fromEulerAnglesYXZ = function(x, y, z)
		return cf(0, 0, 0, mul_r(mul_r(rot_y(y or 0), rot_x(x or 0)), rot_z(z or 0)))
	end,
	fromOrientation = function(x, y, z)
		return cf(0, 0, 0, mul_r(mul_r(rot_y(y or 0), rot_x(x or 0)), rot_z(z or 0)))
	end,
	fromAxisAngle = function(axis, a)
		local x, y, z = parts(axis)
		local m = math.sqrt(x * x + y * y + z * z)
		x, y, z = x / m, y / m, z / m
		local c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
		return cf(0, 0, 0, {
			t * x * x + c,
			t * x * y - s * z,
			t * x * z + s * y,
			t * x * y + s * z,
			t * y * y + c,
			t * y * z - s * x,
			t * x * z - s * y,
			t * y * z + s * x,
			t * z * z + c,
		})
	end,
	fromMatrix = function(pos, vx, vy, vz)
		local x, y, z = parts(pos)
		local ax, ay, az = parts(vx)
		local bx, by, bz = parts(vy)
		local cx, cy, cz
		if vz then
			cx, cy, cz = parts(vz)
		else
			cx, cy, cz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
		end
		return cf(x, y, z, { ax, bx, cx, ay, by, cy, az, bz, cz })
	end,
	identity = cf(0, 0, 0),
}

-- Color3 --------------------------------------------------------------------

local C3 = typed("Color3", {})
local function c3(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3)
end
C3.__index = C3
C3.__eq = function(a, b)
	return a.R == b.R and a.G == b.G and a.B == b.B
end
C3.__tostring = function(a)
	return `{a.R}, {a.G}, {a.B}`
end
function C3.Lerp(a, b, t)
	return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end
function C3.ToHex(a)
	return string.format(
		"%02x%02x%02x",
		math.round(a.R * 255),
		math.round(a.G * 255),
		math.round(a.B * 255)
	)
end
function C3.ToHSV(a)
	local r, g, b = a.R, a.G, a.B
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then
			h = ((g - b) / d) % 6
		elseif mx == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h /= 6
	end
	return h, if mx > 0 then d / mx else 0, mx
end
Types.Color3 = {
	new = c3,
	fromRGB = function(r, g, b)
		return c3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
	end,
	fromHex = function(hex: string)
		local h = string.gsub(hex, "#", "")
		assert(#h == 6, `Color3.fromHex: bad hex {hex}`)
		return c3(
			tonumber(string.sub(h, 1, 2), 16) / 255,
			tonumber(string.sub(h, 3, 4), 16) / 255,
			tonumber(string.sub(h, 5, 6), 16) / 255
		)
	end,
	fromHSV = function(h, s, v)
		local i = math.floor(h * 6)
		local f = h * 6 - i
		local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
		local m = i % 6
		if m == 0 then
			return c3(v, t, p)
		elseif m == 1 then
			return c3(q, v, p)
		elseif m == 2 then
			return c3(p, v, t)
		elseif m == 3 then
			return c3(p, q, v)
		elseif m == 4 then
			return c3(t, p, v)
		end
		return c3(v, p, q)
	end,
}

-- UDim, UDim2, Rect ------------------------------------------------------------

local UD = typed("UDim", {})
UD.__index = UD
local function udim(s, o)
	return setmetatable({ Scale = s or 0, Offset = o or 0 }, UD)
end
UD.__add = function(a, b)
	return udim(a.Scale + b.Scale, a.Offset + b.Offset)
end
UD.__sub = function(a, b)
	return udim(a.Scale - b.Scale, a.Offset - b.Offset)
end
UD.__eq = function(a, b)
	return a.Scale == b.Scale and a.Offset == b.Offset
end
Types.UDim = { new = udim }

local UD2 = typed("UDim2", {})
UD2.__index = function(u, k)
	if k == "Width" then
		return u.X
	elseif k == "Height" then
		return u.Y
	end
	return UD2[k]
end
local function udim2(xs, xo, ys, yo)
	if type(xs) == "table" then
		return setmetatable({ X = xs, Y = xo }, UD2)
	end
	return setmetatable({ X = udim(xs, xo), Y = udim(ys, yo) }, UD2)
end
UD2.__add = function(a, b)
	return udim2(a.X + b.X, a.Y + b.Y)
end
UD2.__sub = function(a, b)
	return udim2(a.X - b.X, a.Y - b.Y)
end
UD2.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y
end
function UD2.Lerp(a, b, t)
	return udim2(
		a.X.Scale + (b.X.Scale - a.X.Scale) * t,
		a.X.Offset + (b.X.Offset - a.X.Offset) * t,
		a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t,
		a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t
	)
end
Types.UDim2 = {
	new = udim2,
	fromScale = function(x, y)
		return udim2(x, 0, y, 0)
	end,
	fromOffset = function(x, y)
		return udim2(0, x, 0, y)
	end,
}

local RECT = typed("Rect", {})
RECT.__index = function(r, k)
	if k == "Width" then
		return r.Max.X - r.Min.X
	elseif k == "Height" then
		return r.Max.Y - r.Min.Y
	end
	return nil
end
Types.Rect = {
	new = function(a, b, c, d)
		if type(a) == "number" then
			return setmetatable({ Min = v2(a, b), Max = v2(c, d) }, RECT)
		end
		return setmetatable({ Min = a or v2(), Max = b or v2() }, RECT)
	end,
}

-- Sequences, ranges and tween settings: plain records ----------------------------

local function record(name)
	local mt = typed(name, {})
	mt.__index = mt
	return mt
end
local NR = record("NumberRange")
Types.NumberRange = {
	new = function(a, b)
		return setmetatable({ Min = a, Max = b or a }, NR)
	end,
}
local NSK = record("NumberSequenceKeypoint")
Types.NumberSequenceKeypoint = {
	new = function(t, v, e)
		return setmetatable({ Time = t, Value = v, Envelope = e or 0 }, NSK)
	end,
}
local NS = record("NumberSequence")
Types.NumberSequence = {
	new = function(a, b)
		if type(a) == "number" then
			return setmetatable({
				Keypoints = {
					Types.NumberSequenceKeypoint.new(0, a),
					Types.NumberSequenceKeypoint.new(1, b or a),
				},
			}, NS)
		end
		assert(type(a) == "table" and #a >= 2, "NumberSequence needs two keypoints or more")
		assert(a[1].Time == 0 and a[#a].Time == 1, "NumberSequence must run from time 0 to 1")
		return setmetatable({ Keypoints = a }, NS)
	end,
}
local CSK = record("ColorSequenceKeypoint")
Types.ColorSequenceKeypoint = {
	new = function(t, c)
		return setmetatable({ Time = t, Value = c }, CSK)
	end,
}
local CS = record("ColorSequence")
Types.ColorSequence = {
	new = function(a, b)
		if getmetatable(a) == C3 then
			return setmetatable({
				Keypoints = {
					Types.ColorSequenceKeypoint.new(0, a),
					Types.ColorSequenceKeypoint.new(1, b or a),
				},
			}, CS)
		end
		assert(type(a) == "table" and #a >= 2, "ColorSequence needs two keypoints or more")
		return setmetatable({ Keypoints = a }, CS)
	end,
}
local TI = record("TweenInfo")
Types.TweenInfo = {
	new = function(time, style, dir, repeats, reverses, delay)
		return setmetatable({
			Time = time or 1,
			EasingStyle = style,
			EasingDirection = dir,
			RepeatCount = repeats or 0,
			Reverses = reverses or false,
			DelayTime = delay or 0,
		}, TI)
	end,
}
local FONT = record("Font")
Types.Font = {
	new = function(family, weight, style)
		return setmetatable({ Family = family, Weight = weight, Style = style }, FONT)
	end,
	fromEnum = function(e)
		return setmetatable({ Family = tostring(e) }, FONT)
	end,
	fromName = function(n, weight, style)
		return setmetatable({ Family = n, Weight = weight, Style = style }, FONT)
	end,
}
local RP = record("RaycastParams")
Types.RaycastParams = {
	new = function()
		return setmetatable({ FilterDescendantsInstances = {}, IgnoreWater = false }, RP)
	end,
}
local OP = record("OverlapParams")
Types.OverlapParams = {
	new = function()
		return setmetatable({ FilterDescendantsInstances = {} }, OP)
	end,
}
local BC = record("BrickColor")
Types.BrickColor = {
	new = function(name)
		return setmetatable({ Name = name, Color = c3(0.5, 0.5, 0.5) }, BC)
	end,
}

-- Enum: the types and items Roblox has, with their values (roblox_api.luau) --------

local ITEM = typed("EnumItem", {})
ITEM.__index = ITEM
ITEM.__tostring = function(e)
	return `Enum.{e.EnumType.Name}.{e.Name}`
end
function ITEM.IsA(e, name)
	return e.EnumType.Name == name
end
local ENUM = typed("Enum", {})
ENUM.__index = function(t, k)
	local items = rawget(t, "_items")
	if k == "GetEnumItems" then
		return function()
			return table.clone(rawget(t, "_list"))
		end
	elseif k == "FromName" then
		return function(_self, n)
			return items[n]
		end
	elseif k == "FromValue" then
		return function(_self, v)
			for _, item in items do
				if item.Value == v then
					return item
				end
			end
			return nil
		end
	end
	return items[k] or error(`{k} is not a valid member of "Enum.{rawget(t, "Name")}"`, 2)
end
local enums = {}
for name, text in Api.enums do
	local e = setmetatable({ Name = name, _items = {}, _list = {} }, ENUM)
	for k, v in string.gmatch(text, "([%w_]+)=(%-?%d+)") do
		local item = setmetatable({ Name = k, Value = tonumber(v), EnumType = e }, ITEM)
		rawget(e, "_items")[k] = item
		table.insert(rawget(e, "_list"), item)
	end
	enums[name] = e
end
Types.Enum = setmetatable({}, {
	__type = "Enums",
	__index = function(_, k)
		return enums[k]
			or error(`Enum.{k} is not in tests/lib/roblox_api.luau (see tools/roblox_api.py)`, 2)
	end,
})

function Types.typeof(v: any): string
	local mt = getmetatable(v)
	if type(mt) == "table" and rawget(mt, "__type") then
		return rawget(mt, "__type")
	end
	if type(v) == "vector" then
		return "Vector3"
	end
	return typeof(v)
end

return Types
