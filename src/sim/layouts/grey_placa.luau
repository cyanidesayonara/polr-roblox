--!strict
-- The grey-box plaça (BACKLOG item 7): a walled square of paving with a
-- fountain in the middle, a lamppost at each corner of the human's loop,
-- a row of bollards, two benches, two trees, a bin and a hydrant. The human
-- walks a rectangle round the fountain; everything worth wrapping stands
-- within a leash of it. A TownMapV2 document as a table, for
-- Layout.from_doc. Meters; x east, z south.

return {
	manifest = {
		version = 2,
		units = "meters",
		worldBounds = { x0 = 0, x1 = 40, z0 = 0, z1 = 40 },
		seaLevel = -2,
		groundY = 0,
	},
	districts = {
		{
			id = "grey_placa",
			bounds = { x0 = 0, x1 = 40, z0 = 0, z1 = 40 },
			surfaces = {
				{ id = "paving", kind = "paving", x0 = 4, x1 = 36, z0 = 4, z1 = 36, elevation = 0 },
			},
			barriers = {
				{
					id = "wall",
					kind = "perimeter",
					points = { { 4, 4 }, { 36, 4 }, { 36, 36 }, { 4, 36 }, { 4, 4 } },
					height = 1.2,
				},
			},
			props = {
				{ id = "fountain", kind = "fountain", x = 20, z = 20 },
				{ id = "lamp_nw", kind = "lamppost", x = 12, z = 13 },
				{ id = "lamp_ne", kind = "lamppost", x = 28, z = 13 },
				{ id = "lamp_se", kind = "lamppost", x = 28, z = 27 },
				{ id = "lamp_sw", kind = "lamppost", x = 12, z = 27 },
				{ id = "bollard_1", kind = "bollard", x = 18, z = 12 },
				{ id = "bollard_2", kind = "bollard", x = 20, z = 12 },
				{ id = "bollard_3", kind = "bollard", x = 22, z = 12 },
				{ id = "bench_s", kind = "bench", x = 20, z = 28.5 },
				{ id = "bench_w", kind = "bench", x = 11, z = 20, yaw = 90 },
				{ id = "tree_e", kind = "tree", x = 29, z = 20 },
				{ id = "tree_sw", kind = "tree", x = 9, z = 31 },
				{ id = "bin_1", kind = "bin", x = 30.5, z = 9.5 },
				{ id = "hydrant_1", kind = "hydrant", x = 9.5, z = 9.5 },
			},
			anchors = {
				{ id = "spawn_human", kind = "spawn", x = 15, z = 16 },
				{ id = "spawn_dog", kind = "spawn", x = 16.5, z = 17.2 },
				{ id = "route_0", kind = "poi", x = 15, z = 16 },
				{ id = "route_1", kind = "poi", x = 25, z = 16 },
				{ id = "route_2", kind = "poi", x = 25, z = 24 },
				{ id = "route_3", kind = "poi", x = 15, z = 24 },
			},
		},
	},
}
