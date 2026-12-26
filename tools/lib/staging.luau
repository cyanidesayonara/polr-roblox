--!strict
-- What a posed picture needs (tools/icon.luau, tools/thumbnails.luau): the
-- game's own figures settled into a pose, and a leash through points.
local City = require("../../src/client/city/city")
local Fake = require("../../tests/lib/fake_roblox") :: any
local Layout = require("../../src/sim/layout")
local Photo = require("./photo") :: any
local Piece = require("../../src/client/city/piece")

local Types = require("../../tests/lib/fake_roblox_types") :: any

local Staging = {}

local LEASH_LINKS = 28 -- a stretch
local LEASH_THICK = 0.045 -- m, thicker than in play so it reads small
local STEP = 1 / 60

export type Look = {
	breed: string?,
	collar: string, -- hex
	dog_at: vector,
	facing: vector,
	run: number?, -- m/s she runs, and her human after her
	planted: boolean?,
	human_at: vector,
	human_facing: vector,
	hand: vector?, -- where the reel is, by the free hand unless given
	flung: boolean?,
	seconds: number?, -- how long they have been at it: picks the stride
}

export type Stage = { place: any, PairView: any, wear: any, pieces: { Piece.Piece } }

function Staging.new(festive: boolean): Stage
	local place = Fake.place({})
	local doc = require("../../src/sim/layouts/grey_placa")
	return {
		place = place,
		PairView = Fake.load(place, "src/client/pair_view.luau"),
		wear = if festive then Fake.load(place, "src/client/winter_wear.luau").build() else nil,
		pieces = City.build(Layout.from_doc(doc).solids, festive),
	}
end

-- Puts a pair on the stage as they are after seconds of it, and says where
-- the leash clips to her collar and where he holds it.
function Staging.pair(stage: Stage, look: Look): (vector, vector)
	local place, PairView = stage.place, stage.PairView
	local v3 = place.vector3
	local color = Types.Color3.fromHex(look.collar)
	local view = PairView.new(place.workspace, color, nil, stage.wear, look.breed)
	local seconds = look.seconds or 1
	local facing = vector.normalize(look.facing)
	local steps = math.round(seconds / STEP)
	local gaze = vector.normalize(look.human_facing)
	local hand = look.hand
		or look.human_at
			+ vector.create(gaze.z, 0, -gaze.x) * 0.4
			+ gaze * 0.15
			+ vector.create(0, 0.95, 0)
	for i = 1, steps do
		local back = facing * ((look.run or 0) * (steps - i) * STEP)
		local d, h, g = look.dog_at - back, look.human_at - back, hand - back
		PairView.update(view, {
			dog_at = v3(d.x, d.y, d.z),
			dog_facing = v3(facing.x, 0, facing.z),
			planted = look.planted == true,
			human_at = v3(h.x, h.y, h.z),
			human_facing = v3(look.human_facing.x, 0, look.human_facing.z),
			hand = v3(g.x, g.y, g.z),
			tug_state = 0,
			flung = look.flung == true,
		}, STEP)
	end
	local clip = PairView.clip(view)
	local grip = PairView.grip(view)
	return vector.create(clip.X, clip.Y, clip.Z), vector.create(grip.X, grip.Y, grip.Z)
end

-- A leash through points, hanging sag meters at the middle of each stretch.
function Staging.leash(stage: Stage, points: { vector }, sag: number, color: string)
	for k = 1, #points - 1 do
		local a, b = points[k], points[k + 1]
		local prev = a
		for i = 1, LEASH_LINKS do
			local t = i / LEASH_LINKS
			local p = a + (b - a) * t - vector.create(0, sag * 4 * t * (1 - t), 0)
			local d = p - prev
			local len = vector.magnitude(d)
			local yaw = math.atan2(-d.x, -d.z)
			local pitch = math.atan2(d.y, math.sqrt(d.x * d.x + d.z * d.z))
			Piece.make(
				stage.pieces,
				"leash",
				"block",
				vector.create(LEASH_THICK, LEASH_THICK, len + LEASH_THICK * 0.6),
				(p + prev) / 2,
				color,
				"SmoothPlastic",
				vector.create(pitch, yaw, 0)
			)
			prev = p
		end
	end
end

-- Everything on the stage, for Raster.render.
function Staging.all(stage: Stage): { Piece.Piece }
	local pieces = table.clone(stage.pieces)
	for _, p in Photo.pieces(stage.place) do
		table.insert(pieces, p)
	end
	return pieces
end

return Staging
