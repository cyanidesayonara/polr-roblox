--!strict
-- Rule checks (tools/lib/rules.luau): plant one violation per check and
-- verify each is caught, and that clean files pass.
local Rules = require("../../tools/lib/rules")
local T = require("../lib/t")

T.test("file_lines catches files over 800 lines", function()
	local short = string.rep("-- line\n", 10)
	local long = string.rep("-- line\n", Rules.MAX_LINES + 1)
	T.eq(#Rules.file_lines({ ["src/sim/a.luau"] = short }), 0, "short file passes")
	local bad = Rules.file_lines({ ["src/sim/big.luau"] = long })
	T.eq(#bad, 1, "over-limit file caught")
	T.ok(string.find(bad[1], "src/sim/big.luau", 1, true) ~= nil, "names the file")
end)

T.test("no_emoji catches emoji characters", function()
	T.eq(#Rules.no_emoji({ ["docs/a.md"] = "Plain American English." }), 0, "plain text passes")
	local dog_emoji = utf8.char(0x1F436)
	local bad = Rules.no_emoji({ ["docs/a.md"] = `Good boy {dog_emoji}` })
	T.eq(#bad, 1, "emoji caught")
end)

T.test("layers catches cross-layer requires", function()
	local clean = {
		["src/sim/a.luau"] = 'local B = require("./b")\nreturn B',
		["src/client/c.luau"] = 'local S = require("./scene")\nreturn S',
	}
	T.eq(#Rules.layers(clean), 0, "valid requires pass")
	local bad = Rules.layers({
		["src/sim/a.luau"] = 'local fs = require("@lune/fs")',
		["src/client/c.luau"] = 'local srv = require("../server/main")',
		["src/server/s.luau"] = 'local cli = require("../client/scene")',
	})
	T.eq(#bad, 3, "all three cross-layer requires caught")
end)

T.test("sim_pure also holds the client's pure city", function()
	local bad = Rules.sim_pure({
		["src/client/city/x.luau"] = 'local p = Instance.new("Part")\n',
		["src/client/ui.luau"] = 'local p = Instance.new("Part")\n',
	})
	T.eq(#bad, 1, "only the city file is held to it")
end)

T.test("sim_pure catches Roblox globals in src/sim", function()
	local clean = {
		["src/sim/a.luau"] = '-- game and workspace in a comment\nlocal s = "Instance"\nlocal t = { wait = 1 }\nreturn t.wait',
	}
	T.eq(#Rules.sim_pure(clean), 0, "comments, strings and field keys pass")
	local bad = Rules.sim_pure({
		["src/sim/a.luau"] = "local p = workspace.CurrentCamera\nlocal v = Vector3.new(1, 0, 0)",
	})
	T.eq(#bad, 2, "workspace and Vector3 caught")
end)

T.test("no_lead catches lead in client strings", function()
	T.eq(
		#Rules.no_lead({ ["src/client/a.luau"] = 'local s = "Pull the leash"' }),
		0,
		"leash passes"
	)
	T.eq(
		#Rules.no_lead({ ["src/client/a.luau"] = 'local s = "Leaderboard"' }),
		0,
		"substring inside another word passes"
	)
	local bad = Rules.no_lead({ ["src/client/a.luau"] = 'local s = "Grab the lead!"' })
	T.eq(#bad, 1, "lead caught")
end)

return T
