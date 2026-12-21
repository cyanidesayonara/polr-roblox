--!strict
--!native
-- Writes 8-bit RGB PNG files: signature, IHDR, one zlib IDAT of unfiltered
-- scanlines (filter byte 0), IEND. Lune only (@lune/serde does the deflate).
local serde = require("@lune/serde")

local Png = {}

Png.SIGNATURE = "\137PNG\r\n\26\n"

local CRC_TABLE: { number } = {}
for n = 0, 255 do
	local c = n
	for _ = 1, 8 do
		if bit32.band(c, 1) ~= 0 then
			c = bit32.bxor(0xEDB88320, bit32.rshift(c, 1))
		else
			c = bit32.rshift(c, 1)
		end
	end
	CRC_TABLE[n + 1] = c
end

function Png.crc32(s: string): number
	local b = buffer.fromstring(s)
	local c = 0xFFFFFFFF
	for i = 0, buffer.len(b) - 1 do
		local index = bit32.band(bit32.bxor(c, buffer.readu8(b, i)), 0xFF)
		c = bit32.bxor(CRC_TABLE[index + 1], bit32.rshift(c, 8))
	end
	return bit32.bxor(c, 0xFFFFFFFF)
end

local function chunk(kind: string, data: string): string
	return string.pack(">I4", #data) .. kind .. data .. string.pack(">I4", Png.crc32(kind .. data))
end

-- rgb holds width * height * 3 bytes, rows top to bottom.
function Png.encode(width: number, height: number, rgb: buffer): string
	local stride = width * 3
	assert(buffer.len(rgb) >= stride * height, "png: pixel buffer too small")
	local raw = buffer.create((stride + 1) * height)
	for y = 0, height - 1 do
		-- The row's filter byte stays 0 (buffer.create zero-fills).
		buffer.copy(raw, y * (stride + 1) + 1, rgb, y * stride, stride)
	end
	local header = string.pack(">I4I4BBBBB", width, height, 8, 2, 0, 0, 0)
	local data = serde.compress("zlib", buffer.tostring(raw))
	return Png.SIGNATURE .. chunk("IHDR", header) .. chunk("IDAT", data) .. chunk("IEND", "")
end

return Png
