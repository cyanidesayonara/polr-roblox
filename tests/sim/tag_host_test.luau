--!strict
-- The Tag host: by player id, waiting for a second player, a scoreboard
-- between rounds, and a message that reads back as sent.
local SimClock = require("../../src/sim/sim_clock")
local T = require("../lib/t")
local TagHost = require("../../src/sim/tag_host")
local TagRound = require("../../src/sim/tag_round")

local function apart(id: number): TagHost.Where
	local at = vector.create(id * 20, 0, 0)
	return {
		dog = at,
		human = at + vector.create(0, 0, 3),
		rope = { at, at + vector.create(0, 0, 3) },
	}
end

local function run(h: TagHost.TagHost, seconds: number, where: (id: number) -> TagHost.Where?)
	for _ = 1, math.round(seconds * SimClock.HZ) do
		TagHost.step(h, where, SimClock.DT)
	end
end

T.test("a round waits for a second player", function()
	local h = TagHost.new(0)
	TagHost.join(h, 11)
	run(h, 5, apart)
	T.eq(TagHost.read(TagHost.message(h)).phase, "waiting", "waiting")
	T.eq(h.round.elapsed, 0, "the clock has not started")
	TagHost.join(h, 22)
	run(h, 5, apart)
	local shown = TagHost.read(TagHost.message(h))
	T.eq(shown.phase, "playing", "playing")
	T.near(shown.left, TagRound.LENGTH - 5, 0.01, "5 s gone")
end)

T.test("a scoreboard shows between rounds, then a new round starts", function()
	local h = TagHost.new(0)
	TagHost.join(h, 11)
	TagHost.join(h, 22)
	run(h, TagRound.LENGTH + 1, apart)
	local shown = TagHost.read(TagHost.message(h))
	T.eq(shown.phase, "scores", "the scoreboard")
	local leader = if shown.players[1].points > shown.players[2].points
		then shown.players[1]
		else shown.players[2]
	T.eq(leader.points, TagRound.LENGTH, "the one never it scored the whole round")
	-- The scoreboard started a second ago, as the round ended.
	run(h, TagHost.REST - 1 + 0.05, apart)
	shown = TagHost.read(TagHost.message(h))
	T.eq(shown.phase, "playing", "a new round")
	T.eq(h.rounds, 1, "one round restarted")
	T.eq(shown.players[1].points + shown.players[2].points, 0, "scores reset")
end)

T.test("a tag is told once, by player id", function()
	local h = TagHost.new(0)
	TagHost.join(h, 11)
	TagHost.join(h, 22)
	local hunter = h.ids[h.round.it]
	local quarry = if hunter == 11 then 22 else 11
	run(h, 1, function(id)
		local w = apart(id)
		if id == hunter then
			w.dog = apart(quarry).dog
		end
		return w
	end)
	local shown = TagHost.read(TagHost.message(h))
	T.ok(shown.tag ~= nil, "a tag")
	local tag = shown.tag :: any
	T.eq(tag.kind, "touch", "by touch")
	T.eq(tag.from, hunter, "from the hunter")
	T.eq(tag.to, quarry, "to the quarry")
	T.eq(shown.it, quarry, "who is it now")
	T.eq(TagHost.read(TagHost.message(h)).tag, nil, "told once")
end)

T.test("players come and go by id", function()
	local h = TagHost.new(3)
	for _, id in { 5, 6, 7 } do
		TagHost.join(h, id)
	end
	TagHost.join(h, 6)
	T.eq(#h.ids, 3, "joining twice changes nothing")
	TagHost.leave(h, 6)
	T.eq(#h.ids, 2, "two left")
	TagHost.leave(h, 99)
	T.eq(#h.ids, 2, "a stranger leaving changes nothing")
	run(h, 1, function(id)
		return if id == 7 then nil else apart(id)
	end)
	local shown = TagHost.read(TagHost.message(h))
	T.eq(#shown.players, 2, "both shown, one not yet placed")
end)

T.test("a bark from it stops a nearby human and shows in the round state", function()
	local h = TagHost.new(0)
	TagHost.join(h, 11)
	TagHost.join(h, 22)
	local hunter = h.ids[h.round.it]
	local quarry = if hunter == 11 then 22 else 11
	local function close(id: number): TagHost.Where
		local w = apart(id)
		if id == hunter then
			w.dog = apart(quarry).human + vector.create(1, 0, 0)
		end
		return w
	end
	local stopped = TagHost.bark(h, hunter, close)
	T.eq(#stopped, 1, "one victim")
	T.eq(stopped[1], quarry, "the quarry's human")
	local shown = TagHost.read(TagHost.message(h))
	local seen_stopped = false
	for _, p in shown.players do
		if p.id == quarry then
			seen_stopped = p.stopped
		else
			T.ok(not p.stopped, "the hunter is not stopped")
		end
	end
	T.ok(seen_stopped, "stopped crosses the wire")
end)

return T
