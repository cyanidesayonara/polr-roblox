--!strict
-- The dressed city (src/client/city/) is pure, so its every piece is checked
-- here before anyone plays: the plaça's dressing is honest about what the
-- leash meets, the camera always sees the pair, the world fits a phone and
-- stays in the series' palette.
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
-- Enum.Material names the city may use.
local MATERIALS = {
	SmoothPlastic = true,
	Pavement = true,
	Concrete = true,
	Limestone = true,
	Brick = true,
	Granite = true,
	Metal = true,
	DiamondPlate = true,
	CorrodedMetal = true,
	Wood = true,
	Grass = true,
	Glass = true,
	Fabric = true,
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

return T
