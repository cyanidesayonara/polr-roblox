--!strict
-- Millie's shape (src/client/millie.luau): she stands on the ground, keeps
-- a smooth head, shows what docs/SERIES.md says she is known by, and is
-- light enough for a full plaça.
local Fake = require("../lib/fake_roblox") :: any
local Millie = require("../../src/client/millie")
local T = require("../lib/t")

local MAX_PARTS = 60 -- a dog, of which eight may be on a phone at once

local function every(m: Millie.Millie): { any }
	local out: { any } = {}
	for _, list in { m.body, m.head, m.ears[1].pieces, m.ears[2].pieces } do
		for _, p in list do
			table.insert(out, p)
		end
	end
	for _, t in m.tail do
		table.insert(out, t.piece)
	end
	return out
end

T.test("Millie is light, and nothing but her ears and brows stands on her head", function()
	local m = Millie.build(nil)
	local n = #every(m) + 2 * #m.hips
	T.ok(n <= MAX_PARTS, `{n} parts`)
	local top = m.head[1].at.y + m.head[1].size.y / 2
	for _, p in m.head do
		local over = p.at.y + p.size.y / 2 - top
		T.ok(over < 0.025, `{p.name} is {over} m over her crown`)
	end
end)

T.test("Millie's toes are on the ground, and cover her leg's end", function()
	local m = Millie.build(nil)
	for _, hip in m.hips do
		local toe = hip.y + m.toe.at.y - m.toe.size.y / 2
		local leg = hip.y + m.leg.at.y - m.leg.size.y / 2
		T.ok(math.abs(toe) < 0.01, `toe at {toe}`)
		T.ok(leg > toe - 0.001, `leg ends at {leg}`)
	end
end)

T.test("Millie shows her signs: blaze, toes, eyes, beard, muzzle, collar and tag", function()
	local m = Millie.build(nil)
	local colors: { [string]: string } = {}
	for _, p in every(m) do
		colors[p.name] = p.color
	end
	T.eq(colors.dog_blaze, Millie.WHITE, "a white blaze")
	T.eq(m.toe.color, Millie.WHITE, "white toes")
	T.eq(colors.dog_eye, Millie.WHITE, "big white eyes")
	T.eq(colors.dog_iris, Millie.AMBER, "amber eyes")
	T.eq(colors.dog_beard, Millie.SAND, "a sandy beard")
	T.eq(colors.dog_muzzle, Millie.MUZZLE, "a light grey muzzle")
	T.eq(colors.dog_tag, Millie.TAG, "a yellow tag")
	T.eq(colors.dog_collar, Millie.COLLAR, "her red collar")
	T.ok(#m.ears == 2 and #m.ears[1].pieces > 0, "two ears")
end)

T.test(
	"Millie faces where she runs, and comes round over a few frames when she doubles back",
	function()
		local place = Fake.place({})
		local PairView = Fake.load(place, "src/client/pair_view.luau")
		local v3 = place.vector3
		local view = PairView.new(place.workspace, nil, nil, nil)
		local pose = {
			dog_at = v3(0, 0, 0),
			dog_facing = v3(1, 0, 0),
			planted = false,
			human_at = v3(3, 0, 0),
			human_facing = v3(1, 0, 0),
			hand = v3(3, 1, 0),
			tug_state = 0,
			flung = false,
		}
		local function faces(): number
			return view.dog[1].part.CFrame.LookVector.X
		end
		PairView.update(view, pose, 1 / 60)
		T.ok(faces() > 0.99, `east at once ({faces()})`)
		pose.dog_facing = v3(-1, 0, 0)
		PairView.update(view, pose, 1 / 60)
		T.ok(faces() > 0, `not round in one frame ({faces()})`)
		for _ = 1, 30 do
			PairView.update(view, pose, 1 / 60)
		end
		T.ok(faces() < -0.99, `west within half a second ({faces()})`)
	end
)

return T
