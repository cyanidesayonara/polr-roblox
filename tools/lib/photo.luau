--!nocheck
-- What the headless game's camera sees (tests/lib/fake_roblox.luau): the
-- parts and leashes in its workspace as pieces for the raster renderer, and
-- its interface, laid out by tests/lib/fake_gui.luau, as an HTML page over
-- that picture. tools/photo.luau is the command.
local Gui = require("../../tests/lib/fake_gui")
local Piece = require("../../src/client/city/piece")
local Raster = require("./raster")
local Widths = require("../../tests/lib/font_widths")

local Photo = {}

local UNSEEN = 0.98 -- transparency at which a part is skipped
local SIGN_REACH = 90 -- m, past which shop signs are not lettered

local function vec(v: any): vector
	return if type(v) == "vector" then v else vector.create(v.X, v.Y, v.Z)
end

local function hex(c: any): string
	return "#" .. c:ToHex()
end

local function in_world(a: any): vector
	local p = a.Parent
	return vec(if p and p:IsA("BasePart") then p.CFrame * a.Position else a.Position)
end

local function piece_of(part: any): Piece.Piece?
	local alpha = 1 - (1 - part.Transparency) * (1 - part.LocalTransparencyModifier)
	if alpha >= UNSEEN then
		return nil
	end
	local shape = "block"
	if part.ClassName == "WedgePart" then
		shape = "wedge"
	elseif part.ClassName == "Part" and part.Shape.Name ~= "Block" then
		shape = string.lower(part.Shape.Name)
	end
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.MeshType.Name == "Sphere" then
		shape = "ball"
	end
	local x, y, z = part.CFrame:ToEulerAnglesYXZ()
	return {
		name = part.Name,
		shape = shape,
		size = vec(part.Size),
		at = vec(part.CFrame.Position),
		rot = vector.create(x, y, z),
		color = hex(part.Color),
		material = part.Material.Name,
		glow = part.Material.Name == "Neon",
		alpha = alpha,
	}
end

-- A beam between two attachments, as a thin cylinder.
local function strand(beam: any): Piece.Piece?
	local a, b = in_world(beam.Attachment0), in_world(beam.Attachment1)
	local d = b - a
	local long = vector.magnitude(d)
	if long < 1e-4 then
		return nil
	end
	d /= long
	return {
		name = "strand",
		shape = "cylinder",
		size = vector.create(long, beam.Width0, beam.Width0),
		at = (a + b) / 2,
		rot = vector.create(0, math.atan2(-d.z, d.x), math.asin(math.clamp(d.y, -1, 1))),
		color = hex(beam.Color.Keypoints[1].Value),
		alpha = beam.Transparency.Keypoints[1].Value,
	}
end

-- Everything the workspace shows, as pieces.
function Photo.pieces(place: any): { Piece.Piece }
	local out = {}
	for _, d in place.workspace:GetDescendants() do
		local p
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			p = piece_of(d)
		elseif d.ClassName == "Beam" and d.Enabled and d.Attachment0 and d.Attachment1 then
			p = strand(d)
		end
		if p then
			table.insert(out, p)
		end
	end
	return out
end

-- The world through the place's camera, as PNG bytes.
function Photo.world(place: any, pieces: { Piece.Piece }, sharp: boolean): string
	local camera = place.workspace.CurrentCamera
	local eye = vec(camera.CFrame.Position)
	local image = Raster.render(pieces, {
		camera = { eye = eye, look = eye + vec(camera.CFrame.LookVector), fov = camera.FieldOfView },
		width = camera.ViewportSize.X,
		height = camera.ViewportSize.Y,
		supersample = sharp,
	})
	return Raster.png(image)
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function base64(bytes: string): string
	local out = {}
	for i = 1, #bytes, 3 do
		local a, b, c = string.byte(bytes, i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		for k = 3, 0, -1 do
			local d = n // 64 ^ k % 64 + 1
			local pad = (k == 1 and b == nil) or (k == 0 and c == nil)
			table.insert(out, if pad then "=" else string.sub(B64, d, d))
		end
	end
	return table.concat(out)
end

-- What a ViewportFrame's own camera sees of its own parts, as an image. The
-- raster has one sun and a sky of its own, so this is near, not exact.
local function portrait_html(b: any): string
	local camera = b.inst.CurrentCamera
	if camera == nil then
		return ""
	end
	local pieces = {}
	for _, d in b.inst:GetDescendants() do
		local p = if d:IsA("BasePart") then piece_of(d) else nil
		if p then
			local c, by = d.Color, b.inst.ImageColor3
			p.color = string.format(
				"#%02x%02x%02x",
				math.round(c.R * by.R * 255),
				math.round(c.G * by.G * 255),
				math.round(c.B * by.B * 255)
			)
			table.insert(pieces, p)
		end
	end
	local eye = vec(camera.CFrame.Position)
	local image = Raster.render(pieces, {
		camera = { eye = eye, look = eye + vec(camera.CFrame.LookVector), fov = camera.FieldOfView },
		width = math.round(b.w * 2),
		height = math.round(b.h * 2),
		backdrop = hex(b.inst.Parent.BackgroundColor3),
	})
	local css = "position:absolute;inset:0;width:100%;height:100%;border-radius:8px"
	return `<img style="{css}" src="data:image/png;base64,{base64(Raster.png(image))}">`
end

local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }
local function escape(text: string): string
	return (string.gsub(text, '[&<>"]', ESCAPES))
end

local function rgba(c: any, transparency: number): string
	return string.format(
		"rgba(%d,%d,%d,%.3f)",
		math.round(c.R * 255),
		math.round(c.G * 255),
		math.round(c.B * 255),
		1 - math.clamp(transparency, 0, 1)
	)
end

local FLEX = { Left = "flex-start", Center = "center", Right = "flex-end" }
local FLEX_Y = { Top = "flex-start", Center = "center", Bottom = "flex-end" }
local ALIGN = { Left = "left", Center = "center", Right = "right" }

local function words_html(b: any, stroke: any?): string
	local w = b.words
	local i = b.inst
	local css = string.format(
		"left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;justify-content:%s;align-items:%s;text-align:%s;font-size:%.2fpx;line-height:%.2fpx;font-weight:%d;color:%s",
		w.x - b.x,
		w.y - b.y,
		w.w,
		w.h,
		FLEX[i.TextXAlignment.Name],
		FLEX_Y[i.TextYAlignment.Name],
		ALIGN[i.TextXAlignment.Name],
		w.size * Widths.EM_SHARE,
		w.size,
		w.weight,
		rgba(i.TextColor3, i.TextTransparency)
	)
	if stroke then
		css ..= string.format(
			";-webkit-text-stroke:%.2fpx %s",
			stroke.Thickness * 2,
			rgba(stroke.Color, stroke.Transparency)
		)
	end
	return `<div class="t" style="{css}"><span>{escape(table.concat(w.lines, "\n"))}</span></div>`
end

local function box_html(b: any): string
	local i = b.inst
	local border, letters
	for _, c in i:GetChildren() do
		if c.ClassName == "UIStroke" and c.Enabled then
			if
				i:IsA("GuiObject")
				and c.ApplyStrokeMode.Name == "Contextual"
				and i.ClassName ~= "Frame"
			then
				letters = c
			else
				border = c
			end
		end
	end
	local css = string.format(
		"left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;border-radius:%.2fpx;background:%s",
		b.x,
		b.y,
		b.w,
		b.h,
		b.corner,
		rgba(i.BackgroundColor3, i.BackgroundTransparency)
	)
	if b.rot ~= 0 then
		css ..= string.format(";transform:rotate(%.2fdeg)", b.rot)
	end
	if border then
		css ..= string.format(
			";box-shadow:0 0 0 %.2fpx %s",
			border.Thickness * b.scale,
			rgba(border.Color, border.Transparency)
		)
	elseif b.corner == 0 and i.BorderSizePixel > 0 and i.BackgroundTransparency < 1 then
		css ..= `;box-shadow:0 0 0 {i.BorderSizePixel}px {rgba(i.BorderColor3, 0)}`
	end
	return `<div class="b" style="{css}">{if b.words
		then words_html(b, letters)
		elseif i.ClassName == "ViewportFrame" then portrait_html(b)
		else ""}</div>`
end

-- The CSS matrix3d that takes a w by h box onto four screen points: top
-- left, top right, bottom left, bottom right.
local function onto(w: number, h: number, p: { any }): string
	local a, b, c, d = p[1], p[2], p[3], p[4]
	local sx, sy = a.X - b.X - c.X + d.X, a.Y - b.Y - c.Y + d.Y
	local dx1, dy1, dx2, dy2 = b.X - d.X, b.Y - d.Y, c.X - d.X, c.Y - d.Y
	local den = dx1 * dy2 - dx2 * dy1
	local g = (sx * dy2 - dx2 * sy) / den
	local k = (dx1 * sy - sx * dy1) / den
	return string.format(
		"matrix3d(%.6f,%.6f,0,%.8f,%.6f,%.6f,0,%.8f,0,0,1,0,%.3f,%.3f,0,1)",
		(b.X - a.X + g * b.X) / w,
		(b.Y - a.Y + g * b.Y) / w,
		g / w,
		(c.X - a.X + k * c.X) / h,
		(c.Y - a.Y + k * c.Y) / h,
		k / h,
		a.X,
		a.Y
	)
end

-- The shop signs' lettering, where nothing stands in front of the sign.
local function signs_html(place: any, pieces: { Piece.Piece }): string
	local camera = place.workspace.CurrentCamera
	local eye = vec(camera.CFrame.Position)
	local out = {}
	for _, gui in place.workspace:GetDescendants() do
		if gui.ClassName ~= "SurfaceGui" then
			continue
		end
		local part = gui.Parent
		local label = gui:FindFirstChildOfClass("TextLabel")
		local facing = vector.dot(vec(part.CFrame.LookVector), eye - vec(part.CFrame.Position))
		if label == nil or facing <= 0 or facing > SIGN_REACH then
			continue
		end
		-- The front face, -z, seen from outside: its left is the part's +x.
		local half = part.Size / 2
		local corners, clear = {}, true
		for _, xy in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
			local at = part.CFrame * place.vector3(xy[1] * half.X, xy[2] * half.Y, -half.Z - 0.02)
			local p, on = camera:WorldToViewportPoint(at)
			table.insert(corners, p)
			clear = clear and on
			for _, piece in if clear then pieces else {} do
				if piece.name ~= part.Name and Piece.hits_segment(piece, eye, vec(at)) then
					clear = false
					break
				end
			end
		end
		if not clear then
			continue
		end
		local px = gui.PixelsPerStud
		local w, h = part.Size.X * px, part.Size.Y * px
		local size = h * 0.76
		local wide = Widths.measure(label.Text, size, 900)
		size *= math.min(1, w * 0.92 / wide)
		table.insert(
			out,
			string.format(
				'<div class="s" style="width:%.1fpx;height:%.1fpx;line-height:%.1fpx;font-size:%.1fpx;color:%s;transform:%s">%s</div>',
				w,
				h,
				h,
				size * Widths.EM_SHARE,
				hex(label.TextColor3),
				onto(w, h, corners),
				escape(label.Text)
			)
		)
	end
	return table.concat(out, "\n")
end

local PAGE = [[<!doctype html><meta charset="utf-8"><title>%s</title><style>
html,body{margin:0;background:#0b1430}
#v{position:relative;width:%dpx;height:%dpx;overflow:hidden;font-family:Montserrat,Gotham,Arial,sans-serif}
#v img{position:absolute;inset:0;width:100%%;height:100%%}
.b,.t,.s,.r{position:absolute;box-sizing:border-box}
.t{display:flex;white-space:pre}.t span{paint-order:stroke fill;-webkit-text-stroke-linejoin:round}
.s{left:0;top:0;transform-origin:0 0;text-align:center;white-space:pre;font-weight:900}
.r{background:rgba(18,18,21,.55);border-radius:50%%}
</style><div id="v"><img src="%s">
%s
</div>
]]

-- The page: the world picture at src, then signs, billboards, the
-- interface and, as plain discs, where Roblox's own top bar buttons sit.
function Photo.html(place: any, pieces: { Piece.Piece }, title: string, src: string): string
	local view = place.workspace.CurrentCamera.ViewportSize
	local body = { signs_html(place, pieces) }
	for _, b in Gui.billboards(place) do
		table.insert(body, box_html(b))
	end
	for _, b in Gui.all(place) do
		table.insert(body, box_html(b))
	end
	local bar = place.services.GuiService.TopbarInset.Min.X
	for k = 1, 3 do
		table.insert(
			body,
			`<div class="r" style="left:{bar - 52 * k}px;top:7px;width:44px;height:44px"></div>`
		)
	end
	return string.format(PAGE, escape(title), view.X, view.Y, src, table.concat(body, "\n"))
end

return Photo
