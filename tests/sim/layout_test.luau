--!strict
-- Layout: PoLR 2's test street builds the solids its scenarios name, with
-- the street's sidewalk at 0.15 m and its anchors and route.
local Collide = require("../../src/sim/collide")
local Layout = require("../../src/sim/layout")
local Street = require("../lib/street")
local T = require("../lib/t")

T.test("the test street builds its solids and anchors", function()
	local lay = Street.layout(Street.STREET)
	for _, id in { "lamp_s1", "bollard_1", "bench_plaza", "rail_plaza", "north_a" } do
		T.ok(Layout.solid(lay, id) ~= nil, `solid {id}`)
	end
	T.eq(#Layout.route(lay, "route"), 5, "route points")
	local spawn = Layout.anchor(lay, "spawn_human")
	T.near(Collide.floor_y(lay.solids, spawn, 0), 0.15, 1e-6, "the sidewalk under the spawn")
end)

T.test("the plaza builds, with its loose props kept apart", function()
	local lay = Street.layout(Street.PLAZA)
	T.ok(Layout.solid(lay, "chair_1b") ~= nil, "the terrace chair")
	for _, s in lay.solids do
		T.ok(not s.kind.loose, `{s.id} is not loose`)
	end
end)

return T
