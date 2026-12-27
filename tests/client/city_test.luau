--!strict
-- The dressed city (src/client/city/) is pure, so its every piece is checked
-- here before anyone plays: the plaça's dressing is honest about what the
-- leash meets, the camera always sees the pair, the world fits a phone and
-- stays in the series' palette.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Layout = require("../../src/sim/layout")
local City = require("../../src/client/city/city")
local Festive = require("../../src/client/city/festive")
local FootballRound = require("../../src/sim/football_round")
local Placa = require("../../src/client/city/placa")
local Palette = require("../../src/client/city/palette")
local Piece = require("../../src/client/city/piece")
local placa_doc = require("../../src/sim/layouts/grey_placa")
local T = require("../lib/t")

local solids = Layout.from_doc(placa_doc).solids
-- Checked with the Christmas lights up, the most the city ever draws.
local pieces = City.build(solids, true)

-- The game camera (src/client/camera_rig.luau): OFFSET times a zoom from
-- ZOOM_MIN to ZOOM_MAX plus the spread pullback's SPREAD_MAX.
local CAMERA_OFFSET = vector.create(0, 13, 10)
local ZOOMS = { 0.62, 0.8, 1, 1.3, 1.55, 1.8 }
-- What a part may add to a sim solid's footprint and height before the
-- leash would seem to pass through it.
local SLACK = 0.12
local TOP_SLACK = 0.4
-- Below this height inside the wall, a piece must stand on a sim solid;
-- above it nothing a pair does reaches (the leash lifts to about 1.6 m).
local CLEAR_Y = 2.3
-- Most parts a phone is asked to carry for the world (BACKLOG item 39; the
-- Studio perf soak's budget is draw calls, which this keeps far under).
-- The camera's focus is checked on a grid this many steps across the
-- plaça, edges included.
local FOCUS_STEPS = 10
local MAX_PIECES = 4200
local MAX_SHADOW_CASTERS = 3200
-- Enum.Material names the city may use. Not Pavement, Grass or Fabric: their
-- bold textures drew the eye off the dogs (Studio, 2026-12-26).
local MATERIALS = {
	SmoothPlastic = true,
	Concrete = true,
	Limestone = true,
	Brick = true,
	Granite = true,
	Metal = true,
	DiamondPlate = true,
	CorrodedMetal = true,
	Wood = true,
	Glass = true,
	Plaster = true,
	Asphalt = true,
	Rubber = true,
	Leather = true,
}

local function inside_wall(lo: vector, hi: vector): boolean
	return hi.x > 3.8 and lo.x < 36.2 and hi.z > 3.8 and lo.z < 36.2
end

local function solid_box(s: any): (vector, vector)
	return Piece.bounds({
		name = s.id,
		shape = "block",
		size = s.half * 2,
		at = s.center,
		rot = vector.create(0, s.yaw, 0),
		color = "#000000",
	})
end

T.test("the city builds the same every time", function()
	local again = City.build(solids, true)
	T.eq(#again, #pieces, "piece count")
	for i = 1, #pieces, 37 do
		T.ok(pieces[i].name == again[i].name and pieces[i].at == again[i].at, `piece {i} moved`)
	end
end)

T.test("every piece is in the palette and a real material", function()
	for _, p in pieces do
		T.ok(Palette.has(p.color), `{p.name} uses {p.color}, not in the palette`)
		T.ok(
			p.material == nil or MATERIALS[p.material] == true,
			`{p.name} uses material {p.material}`
		)
		T.ok(p.size.x > 0 and p.size.y > 0 and p.size.z > 0, `{p.name} has no size`)
	end
end)

T.test("the world fits the phone budget", function()
	local casters = 0
	for _, p in pieces do
		if Piece.casts_shadow(p) then
			casters += 1
		end
	end
	print(`  {#pieces} pieces, {casters} cast shadows`)
	T.ok(#pieces <= MAX_PIECES, `{#pieces} pieces, over {MAX_PIECES}`)
	T.ok(casters <= MAX_SHADOW_CASTERS, `{casters} shadow casters, over {MAX_SHADOW_CASTERS}`)
end)

-- How many pieces stand inside the wall below CLEAR_Y on no sim solid.
local function dishonest(list: { Piece.Piece }, report: boolean): number
	local boxes = {}
	for _, s in solids do
		if s.kind.shape ~= "ground" then
			local lo, hi = solid_box(s)
			table.insert(boxes, { lo = lo, hi = hi, id = s.id })
		end
	end
	local bad = 0
	for _, p in list do
		local lo, hi = Piece.bounds(p)
		if not inside_wall(lo, hi) or lo.y >= CLEAR_Y or hi.y <= 0.03 then
			continue
		end
		local ok = false
		for _, b in boxes do
			local within = lo.x >= b.lo.x - SLACK
				and hi.x <= b.hi.x + SLACK
				and lo.z >= b.lo.z - SLACK
				and hi.z <= b.hi.z + SLACK
			-- The fountain's middle column stands where the leash rides over
			-- the basin, not its spout.
			local low = hi.y <= b.hi.y + TOP_SLACK or string.sub(p.name, 1, 14) == "fountain_spout"
			if within and low then
				ok = true
				break
			end
		end
		if not ok then
			bad += 1
			if report and bad <= 8 then
				T.ok(
					false,
					string.format(
						"%s stands at %.2f,%.2f (up to %.2f m) on no sim solid",
						p.name,
						p.at.x,
						p.at.z,
						hi.y
					)
				)
			end
		end
	end
	return bad
end

T.test("inside the wall nothing stands where the sim has no solid", function()
	T.eq(dishonest(pieces, true), 0, "pieces standing on nothing")
end)

T.test("the honesty check catches a planter on open paving and a tall lamp", function()
	local planted: { Piece.Piece } = {}
	Piece.box(planted, "planter", 16, 0, 22, 1, 0.6, 1, Palette.terracotta)
	-- Twice a bollard's height on a bollard.
	Piece.post(planted, "tall_bollard", 18, 0, 12, 0.1, 1.8, Palette.iron)
	-- Flat inlays and things overhead are fine.
	Piece.box(planted, "inlay", 16, 0, 22, 1, 0.01, 1, Palette.grout)
	Piece.box(planted, "overhead", 16, 3, 22, 1, 0.3, 1, Palette.cream)
	T.eq(dishonest(planted, false), 2, "planted pieces caught")
end)

-- How many camera sight lines to the pair some piece blocks.
local function sight_blocked(list: { Piece.Piece }, report: boolean): number
	-- Pieces a pair can hide behind for real (sim solids inside the wall),
	-- small ones and ones that fade are left out.
	local blockers = {}
	for _, p in list do
		local lo, hi = Piece.bounds(p)
		-- Big enough to hide a dog: its two larger sides at least 0.5 m (a
		-- lamp's arm or a garland string is not).
		local sides = { p.size.x, p.size.y, p.size.z }
		table.sort(sides)
		local big = sides[2] >= 0.5
		local real = inside_wall(lo, hi) and lo.y < CLEAR_Y
		if big and not real and not p.fade and (p.alpha or 0) < 0.5 and p.name ~= "asphalt" then
			table.insert(blockers, p)
		end
	end
	local boxes = {}
	for _, p in blockers do
		local bl, bh = Piece.bounds(p)
		boxes[p] = { bl, bh }
	end
	local blocked = 0
	-- Integer steps, so float rounding never skips the far edge.
	for i = 0, FOCUS_STEPS do
		for j = 0, FOCUS_STEPS do
			local fx = 4.5 + 31 * i / FOCUS_STEPS
			local fz = 4.5 + 31 * j / FOCUS_STEPS
			local focus = vector.create(fx, 0, fz)
			for _, zoom in ZOOMS do
				local eye = focus + CAMERA_OFFSET * zoom
				for _, dx in { -2.5, 0, 2.5 } do
					for _, dz in { -2.5, 0, 2.5 } do
						-- Where a body of the pair can be: inside the wall.
						local target = vector.create(
							math.clamp(fx + dx, 4.3, 35.7),
							0.5,
							math.clamp(fz + dz, 4.3, 35.7)
						)
						local lo, hi = vector.min(eye, target), vector.max(eye, target)
						for _, p in blockers do
							local bl, bh = boxes[p][1], boxes[p][2]
							if
								bh.x < lo.x
								or bl.x > hi.x
								or bh.z < lo.z
								or bl.z > hi.z
								or bh.y < lo.y
							then
								continue
							end
							if Piece.hits_segment(p, eye, target) then
								blocked += 1
								if report and blocked <= 6 then
									T.ok(
										false,
										string.format(
											"%s at %.1f,%.1f,%.1f hides %.1f,%.1f from zoom %.2f",
											p.name,
											p.at.x,
											p.at.y,
											p.at.z,
											target.x,
											target.z,
											zoom
										)
									)
								end
								break
							end
						end
					end
				end
			end
		end
	end
	return blocked
end

T.test("the camera always sees the pair", function()
	T.eq(sight_blocked(pieces, true), 0, "sight lines blocked")
end)

T.test("the sight check catches a tall building south of the plaça", function()
	local planted: { Piece.Piece } = {}
	Piece.box(planted, "tower", 20, 0, 50, 30, 18, 6, Palette.ochre)
	T.ok(sight_blocked(planted, false) > 0, "a tower south of the plaça hides the pair")
end)

T.test("shop signs are short capitals", function()
	local signs = 0
	for _, p in pieces do
		local s = p.sign
		if s then
			signs += 1
			T.ok(string.match(s.text, "^[A-Z ]+$") ~= nil, `sign "{s.text}" is not plain capitals`)
			T.ok(#s.text <= 20, `sign "{s.text}" is too long`)
		end
	end
	T.ok(signs >= 8, `only {signs} signs`)
end)

T.test("the painted pitch is where Square football's goals are", function()
	local P = Placa.PITCH
	T.eq(P.middle_x, FootballRound.MIDDLE_X, "goal middle")
	T.eq(P.mouth, FootballRound.MOUTH, "mouth half width")
	T.eq(P.north, FootballRound.NORTH_WALL, "north wall face")
	T.eq(P.south, FootballRound.SOUTH_WALL, "south wall face")
	T.eq(P.line, FootballRound.LINE, "goal line")
	T.eq(P.kickoff, FootballRound.KICKOFF, "kick-off spot")
	local goals = 0
	for _, p in City.build(solids) do
		if p.name == "goal_crossbar" then
			goals += 1
		end
	end
	T.eq(goals, 2, "two goals painted")
end)

T.test("the Christmas lights go up for December and come down after Reis", function()
	T.ok(not Festive.in_season(11, 30), "not in November")
	T.ok(Festive.in_season(12, 1), "the first of December")
	T.ok(Festive.in_season(12, 25), "Christmas")
	T.ok(Festive.in_season(1, 6), "Reis")
	T.ok(not Festive.in_season(1, 7), "down the day after")
	local plain = City.build(solids)
	local lit = 0
	for _, p in pieces do
		if string.sub(p.name, 1, 5) == "xmas_" then
			lit += 1
		end
	end
	for _, p in plain do
		T.ok(string.sub(p.name, 1, 5) ~= "xmas_", `{p.name} out of season`)
	end
	T.eq(#plain + lit, #pieces, "the lights only add")
	print(`  {lit} festive pieces`)
end)

T.test(
	"the lights hang from the plaça's four lamps to the star, and on every street lamp",
	function()
		local count: { [string]: number } = {}
		for _, p in pieces do
			count[p.name] = (count[p.name] or 0) + 1
			if string.sub(p.name, 1, 5) == "xmas_" then
				local lo, hi = Piece.bounds(p)
				local inside = hi.x > 3.8 and lo.x < 36.2 and hi.z > 3.8 and lo.z < 36.2
				if inside then
					T.ok(
						lo.y >= 2.3,
						`{p.name} at {p.at} is over the plaça's paving, out of reach`
					)
				end
			end
		end
		local fanals = count["fanal_head"] or 0
		T.ok(fanals >= 8, `street lamps ({fanals})`)
		T.eq(count["xmas_fanal_star"], fanals * 5, "a star of five strokes on each")
		T.eq(count["xmas_star"], 5, "the star over the fountain")
		T.ok((count["xmas_bulb"] or 0) >= 4 * 12 + 4 * 10, `bulbs ({count["xmas_bulb"]})`)
		T.eq(count["xmas_wreath"], 4 * 8, "a wreath on each lamp")
		T.eq(count["xmas_tree"], 4, "a tree of four tiers")
	end
)

T.test("whatever is strung over the plaça thins out over the play", function()
	for _, p in pieces do
		local strung = p.name == "xmas_bulb" or p.name == "xmas_wire" or p.name == "xmas_star"
		strung = strung or p.name == "pennant" or p.name == "garland_string"
		local over = p.at.x > 4 and p.at.x < 36 and p.at.z > 4 and p.at.z < 36
		if strung and over then
			T.ok(p.airy, `{p.name} at {p.at} hides the play`)
		end
	end
end)

T.test("every pennant hangs from its string", function()
	for _, p in pieces do
		if p.name == "pennant" then
			local top = p.at + vector.create(0, p.size.y / 2, 0)
			local gap = math.huge
			for _, s in pieces do
				if s.name == "garland_string" then
					local along = Piece.turn(s.rot, vector.create(1, 0, 0))
					local t = math.clamp(vector.dot(top - s.at, along), -s.size.x / 2, s.size.x / 2)
					gap = math.min(gap, vector.magnitude(s.at + along * t - top))
				end
			end
			T.ok(gap < 0.04, `a pennant hangs {gap} m off its string`)
		end
	end
end)

-- Exposed coplanar face overlaps (z-fighting): two pieces whose faces share
-- the same outward normal and plane within COPLANAR_GAP and overlap in area,
-- with part of the overlap visible outside other opaque blocks.
local COPLANAR_GAP = 0.002
local COPLANAR_AREA = 1e-4

type Face = {
	piece_idx: number,
	name: string,
	normal: vector,
	d: number,
	verts: { vector },
	lo: vector,
	hi: vector,
}

local function add_face(
	out: { Face },
	idx: number,
	p: Piece.Piece,
	local_n: vector,
	local_verts: { vector }
)
	local n = vector.normalize(Piece.turn(p.rot, local_n))
	local verts = {}
	local lo = vector.create(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, lv in local_verts do
		local wv = p.at + Piece.turn(p.rot, lv)
		table.insert(verts, wv)
		lo = vector.min(lo, wv)
		hi = vector.max(hi, wv)
	end
	table.insert(out, {
		piece_idx = idx,
		name = p.name,
		normal = n,
		d = vector.dot(n, verts[1]),
		verts = verts,
		lo = lo,
		hi = hi,
	})
end

local function piece_faces(list: { Piece.Piece }): { Face }
	local out: { Face } = {}
	for idx, p in list do
		local h = p.size / 2
		if p.shape == "block" then
			add_face(out, idx, p, vector.create(0, 1, 0), {
				vector.create(-h.x, h.y, -h.z),
				vector.create(h.x, h.y, -h.z),
				vector.create(h.x, h.y, h.z),
				vector.create(-h.x, h.y, h.z),
			})
			add_face(out, idx, p, vector.create(0, -1, 0), {
				vector.create(-h.x, -h.y, -h.z),
				vector.create(-h.x, -h.y, h.z),
				vector.create(h.x, -h.y, h.z),
				vector.create(h.x, -h.y, -h.z),
			})
			add_face(out, idx, p, vector.create(1, 0, 0), {
				vector.create(h.x, -h.y, -h.z),
				vector.create(h.x, -h.y, h.z),
				vector.create(h.x, h.y, h.z),
				vector.create(h.x, h.y, -h.z),
			})
			add_face(out, idx, p, vector.create(-1, 0, 0), {
				vector.create(-h.x, -h.y, -h.z),
				vector.create(-h.x, h.y, -h.z),
				vector.create(-h.x, h.y, h.z),
				vector.create(-h.x, -h.y, h.z),
			})
			add_face(out, idx, p, vector.create(0, 0, 1), {
				vector.create(-h.x, -h.y, h.z),
				vector.create(-h.x, h.y, h.z),
				vector.create(h.x, h.y, h.z),
				vector.create(h.x, -h.y, h.z),
			})
			add_face(out, idx, p, vector.create(0, 0, -1), {
				vector.create(-h.x, -h.y, -h.z),
				vector.create(h.x, -h.y, -h.z),
				vector.create(h.x, h.y, -h.z),
				vector.create(-h.x, h.y, -h.z),
			})
		elseif p.shape == "wedge" then
			add_face(out, idx, p, vector.create(0, -1, 0), {
				vector.create(-h.x, -h.y, -h.z),
				vector.create(-h.x, -h.y, h.z),
				vector.create(h.x, -h.y, h.z),
				vector.create(h.x, -h.y, -h.z),
			})
			add_face(out, idx, p, vector.create(0, 0, 1), {
				vector.create(-h.x, -h.y, h.z),
				vector.create(-h.x, h.y, h.z),
				vector.create(h.x, h.y, h.z),
				vector.create(h.x, -h.y, h.z),
			})
			add_face(out, idx, p, vector.create(1, 0, 0), {
				vector.create(h.x, -h.y, -h.z),
				vector.create(h.x, -h.y, h.z),
				vector.create(h.x, h.y, h.z),
			})
			add_face(out, idx, p, vector.create(-1, 0, 0), {
				vector.create(-h.x, -h.y, -h.z),
				vector.create(-h.x, h.y, h.z),
				vector.create(-h.x, -h.y, h.z),
			})
			add_face(out, idx, p, vector.create(0, p.size.z, -p.size.y), {
				vector.create(-h.x, -h.y, -h.z),
				vector.create(h.x, -h.y, -h.z),
				vector.create(h.x, h.y, h.z),
				vector.create(-h.x, h.y, h.z),
			})
		end
	end
	return out
end

local function poly_area(pts: { { number } }): number
	local n = #pts
	if n < 3 then
		return 0
	end
	local a = 0
	for i = 1, n do
		local j = i % n + 1
		a += pts[i][1] * pts[j][2] - pts[j][1] * pts[i][2]
	end
	return a * 0.5
end

local function ccw(pts: { { number } }): { { number } }
	if poly_area(pts) >= 0 then
		return pts
	end
	local rev = {}
	for i = #pts, 1, -1 do
		table.insert(rev, pts[i])
	end
	return rev
end

local function clip_poly(subject: { { number } }, clip: { { number } }): { { number } }
	local out = subject
	local cn = #clip
	for i = 1, cn do
		local a, b = clip[i], clip[i % cn + 1]
		local ex, ey = b[1] - a[1], b[2] - a[2]
		local inp = out
		out = {}
		if #inp == 0 then
			break
		end
		local s = inp[#inp]
		local s_in = ex * (s[2] - a[2]) - ey * (s[1] - a[1]) >= -1e-7
		for _, e in inp do
			local e_in = ex * (e[2] - a[2]) - ey * (e[1] - a[1]) >= -1e-7
			if e_in then
				if not s_in then
					local ds = ex * (s[2] - a[2]) - ey * (s[1] - a[1])
					local de = ex * (e[2] - a[2]) - ey * (e[1] - a[1])
					local t = ds / (ds - de)
					table.insert(out, { s[1] + (e[1] - s[1]) * t, s[2] + (e[2] - s[2]) * t })
				end
				table.insert(out, e)
			elseif s_in then
				local ds = ex * (s[2] - a[2]) - ey * (s[1] - a[1])
				local de = ex * (e[2] - a[2]) - ey * (e[1] - a[1])
				local t = ds / (ds - de)
				table.insert(out, { s[1] + (e[1] - s[1]) * t, s[2] + (e[2] - s[2]) * t })
			end
			s = e
			s_in = e_in
		end
	end
	return out
end

local function overlap_samples(fa: Face, fb: Face): (number, { vector })
	local ref = if math.abs(fa.normal.y) < 0.9
		then vector.create(0, 1, 0)
		else vector.create(1, 0, 0)
	local u = vector.normalize(vector.cross(ref, fa.normal))
	local v = vector.cross(fa.normal, u)
	local pa, pb = {}, {}
	for _, p in fa.verts do
		table.insert(pa, { vector.dot(p, u), vector.dot(p, v) })
	end
	for _, p in fb.verts do
		table.insert(pb, { vector.dot(p, u), vector.dot(p, v) })
	end
	local inter = clip_poly(ccw(pa), ccw(pb))
	local area = math.abs(poly_area(inter))
	if area <= COPLANAR_AREA then
		return 0, {}
	end
	local min_u, max_u, min_v, max_v = math.huge, -math.huge, math.huge, -math.huge
	local cu, cv = 0, 0
	for _, pt in inter do
		min_u = math.min(min_u, pt[1])
		max_u = math.max(max_u, pt[1])
		min_v = math.min(min_v, pt[2])
		max_v = math.max(max_v, pt[2])
		cu += pt[1]
		cv += pt[2]
	end
	if max_u - min_u <= 0.001 or max_v - min_v <= 0.001 then
		return 0, {}
	end
	cu /= #inter
	cv /= #inter
	local base = fa.normal * fa.d
	local samples = { base + u * cu + v * cv }
	for _, pt in inter do
		local su = cu + (pt[1] - cu) * 0.85
		local sv = cv + (pt[2] - cv) * 0.85
		table.insert(samples, base + u * su + v * sv)
	end
	return area, samples
end

local function coplanar_overlaps(list: { Piece.Piece }, report: boolean): number
	local pbounds = {}
	for i, p in list do
		local lo, hi = Piece.bounds(p)
		pbounds[i] = { lo = lo, hi = hi }
	end
	local function buried(pt: vector, skip_a: number, skip_b: number): boolean
		for idx, p in list do
			if idx == skip_a or idx == skip_b or p.shape ~= "block" or (p.alpha or 0) > 0 then
				continue
			end
			local b = pbounds[idx]
			if
				pt.x < b.lo.x
				or pt.x > b.hi.x
				or pt.y < b.lo.y
				or pt.y > b.hi.y
				or pt.z < b.lo.z
				or pt.z > b.hi.z
			then
				continue
			end
			local lp = Piece.unturn(p.rot, pt - p.at)
			local h = p.size / 2
			if
				math.abs(lp.x) < h.x - 1e-4
				and math.abs(lp.y) < h.y - 1e-4
				and math.abs(lp.z) < h.z - 1e-4
			then
				return true
			end
		end
		return false
	end
	local buckets: { [string]: { Face } } = {}
	for _, f in piece_faces(list) do
		-- Ground undersides cannot be seen from above.
		if f.normal.y < -0.9 and f.d >= -0.002 then
			continue
		end
		local nx = if math.abs(f.normal.x) < 1e-3 then 0 else f.normal.x
		local ny = if math.abs(f.normal.y) < 1e-3 then 0 else f.normal.y
		local nz = if math.abs(f.normal.z) < 1e-3 then 0 else f.normal.z
		local key = string.format("%.2f,%.2f,%.2f", nx, ny, nz)
		local b = buckets[key]
		if not b then
			b = {}
			buckets[key] = b
		end
		table.insert(b, f)
	end
	local bad = 0
	for _, b in buckets do
		table.sort(b, function(a, c)
			return a.d < c.d
		end)
		for i = 1, #b do
			local fa = b[i]
			for j = i + 1, #b do
				local fb = b[j]
				if fb.d - fa.d > COPLANAR_GAP then
					break
				end
				if fa.piece_idx == fb.piece_idx or vector.dot(fa.normal, fb.normal) < 0.999 then
					continue
				end
				if
					fa.hi.x + COPLANAR_GAP < fb.lo.x
					or fb.hi.x + COPLANAR_GAP < fa.lo.x
					or fa.hi.y + COPLANAR_GAP < fb.lo.y
					or fb.hi.y + COPLANAR_GAP < fa.lo.y
					or fa.hi.z + COPLANAR_GAP < fb.lo.z
					or fb.hi.z + COPLANAR_GAP < fa.lo.z
				then
					continue
				end
				local area, samples = overlap_samples(fa, fb)
				if area > COPLANAR_AREA then
					local visible = false
					for _, pt in samples do
						if not buried(pt + fa.normal * 0.02, fa.piece_idx, fb.piece_idx) then
							visible = true
							break
						end
					end
					if visible then
						bad += 1
						if report and bad <= 10 then
							local c = samples[1]
							T.ok(
								false,
								string.format(
									"%s and %s share a face at %.1f,%.1f,%.1f (%.3f m2)",
									fa.name,
									fb.name,
									c.x,
									c.y,
									c.z,
									area
								)
							)
						end
					end
				end
			end
		end
	end
	return bad
end

T.test("no exposed faces overlap on the same plane", function()
	T.eq(coplanar_overlaps(pieces, true), 0, "coplanar overlapping faces")
end)

T.test("the coplanar check catches overlapping roofs and flush coping", function()
	local planted: { Piece.Piece } = {}
	-- Two roofs at the same height overlapping: caught.
	Piece.box(planted, "roof_a", 0, 0, 0, 4, 8, 4, Palette.ochre)
	Piece.box(planted, "roof_b", 2, 0, 1, 4, 8, 4, Palette.rose)
	T.ok(coplanar_overlaps(planted, false) > 0, "overlapping roofs caught")
	-- Two blocks sitting side by side without overlapping: clean.
	local clean: { Piece.Piece } = {}
	Piece.box(clean, "left", 0, 0, 0, 4, 8, 4, Palette.ochre)
	Piece.box(clean, "right", 4, 0, 0, 4, 8, 4, Palette.rose)
	Piece.box(clean, "on_top", 0, 8, 0, 4, 0.2, 4, Palette.terracotta)
	T.eq(coplanar_overlaps(clean, false), 0, "abutting and stacked blocks clean")
end)

-- Left out, a build falls back to Roblox's removed legacy look: glaring
-- colors and no sun shadows. Studio's own templates hide that.
T.test("the built place asks for modern lighting", function()
	local project = serde.decode("json", fs.readFile("default.project.json"))
	local light = project.tree.Lighting["$properties"]
	T.eq(light.Technology, "Future")
	T.eq(light.LightingStyle, "Realistic")
	T.eq(light.PrioritizeLightingQuality, true)
end)

return T
