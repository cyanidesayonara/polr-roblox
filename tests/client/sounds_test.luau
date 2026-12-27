--!strict
-- The party's sound: every sound the client asks for is in the library and
-- the other way round, no two share a clip, and barks take turns.
local fs = require("@lune/fs")

local Fake = require("../lib/fake_roblox") :: any
local T = require("../lib/t")

local CLIENT = "src/client"

local function load(): (any, any)
	local place = Fake.place({})
	local Sounds = Fake.load(place, "src/client/sounds.luau")
	Sounds.start()
	return Sounds, place
end

-- The AudioPlayers that have played, oldest first.
local function played(place: any): { any }
	local out = {}
	for _, root in { place.workspace, place.game:GetService("SoundService") } do
		for _, d in root:GetDescendants() do
			if d.ClassName == "AudioPlayer" and rawget(d, "_played") then
				table.insert(out, d)
			end
		end
	end
	return out
end

T.test("every sound asked for is in the library, and none lies unused", function()
	local Sounds = load()
	local asked: { [string]: boolean } = {}
	for _, name in fs.readDir(CLIENT) do
		if name == "sounds.luau" or string.match(name, "%.luau$") == nil then
			continue
		end
		local text = fs.readFile(`{CLIENT}/{name}`)
		-- A name picked on the line before the call.
		for line in string.gmatch(text, "Sounds%.Name = if [^\n]- then ([^\n]+)") do
			for sound in string.gmatch(line, '"([%w_]+)"') do
				T.ok(Sounds.LIBRARY[sound] ~= nil, `{name} plays {sound}, which is no sound`)
				asked[sound] = true
			end
		end
		for call in string.gmatch(text, "Sounds%.play(%b())") do
			-- The first argument: a name, or a choice between two.
			local first = string.match(call, "^%((if .- then .- else [^,)]+)")
				or string.match(call, "^%(([^,)]+)")
			first = string.gsub(first or "", "^if .- then", "")
			for sound in string.gmatch(first or "", '"([%w_]+)"') do
				T.ok(Sounds.LIBRARY[sound] ~= nil, `{name} plays {sound}, which is no sound`)
				asked[sound] = true
			end
		end
	end
	for name in Sounds.LIBRARY do
		T.ok(asked[name], `{name} is never played`)
	end
end)

T.test("no two sounds share a clip", function()
	local Sounds = load()
	local whose: { [number]: string } = {}
	for name, row in Sounds.LIBRARY do
		T.ok(#row.clips > 0, `{name} has no clip`)
		T.ok(row.volume > 0 and row.volume <= 10, `{name}: volume out of range`)
		for _, id in row.clips do
			T.ok(whose[id] == nil, `{name} is the same clip as {whose[id]}`)
			whose[id] = name
		end
	end
end)

T.test("barks take turns, and one dog's come no faster than the gap", function()
	local Sounds, place = load()
	local at = place.vector3(1, 0, 2)
	local n = #Sounds.LIBRARY.bark.clips
	T.ok(n > 1, "one bark only")
	for id = 1, n do
		Sounds.play("bark", at, id)
		Sounds.play("bark", at, id)
	end
	local seen = {}
	local list = played(place)
	T.ok(#list == n, `{#list} barks from {n} dogs`)
	for _, p in list do
		T.ok(not seen[p.Asset], "the same bark twice running")
		seen[p.Asset] = true
	end
end)

T.test("what another pair does is quieter than the same from yours", function()
	local Sounds, place = load()
	local at = place.vector3(1, 0, 2)
	Sounds.play("point", at, 1, nil, true)
	Sounds.play("point", at, 2, nil, false)
	local list = played(place)
	T.eq(#list, 2, "points heard")
	T.ok(list[2].Volume < 0.5 * list[1].Volume, "another pair's point is as loud as yours")
end)

T.test("sound off is silent", function()
	local Sounds, place = load()
	Sounds.set_gain(0)
	Sounds.play("win")
	T.ok(#played(place) == 0, "played with the sound off")
end)

return T
