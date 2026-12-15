--!strict
-- Fetch frenzy (docs/rounds/fetch-frenzy.md): dig up bones and lost balls
-- (1 point each) or grab big sticks in the open (3 points each) and bring
-- them back to your human's feet. Works for 1 to 8 pairs, solo or crowded.
--
-- Pure Luau, deterministic for a given seed, reading a View rather than a
-- world so either networking scheme's server can run it.
local SimWorld = require("./sim_world")
local Vec = require("./vec")
local WhirlSim = require("./whirl_sim")

local FetchRound = {
	LENGTH = 180, -- s
	DIG_SPOTS = 20, -- buried bones and balls on the plaça at once
	STICKS = 3, -- big sticks lying in the open
	POINTS_SMALL = 1, -- bone or ball
	POINTS_STICK = 3, -- big stick
	DIG_REACH = 1.0, -- m from a dig spot to dig
	DIG_TIME = 1.0, -- s holding Plant on a dig spot to unearth it
	PICK_REACH = 0.85, -- m to pick up an unburied item or stick
	DROP_REACH = 1.5, -- m from your human's feet to score what you carry
	STEAL_REACH = 1.2, -- m from a flung human to knock an item loose
	SNIFF_TIME = 2.0, -- s the nearest hidden treasure glints after Bark
	SNIFF_COOLDOWN = 6.0, -- s between sniffs per dog
	-- A late joiner's first moment (docs/rounds/fetch-frenzy.md): the
	-- nearest buried treasure glints this long, free of the sniff cooldown.
	WELCOME_GLINT = 6.0, -- s
	-- Plaça paving bounds for scattering spots (clear of the perimeter wall
	-- and the central fountain).
	SQUARE_MIN = 4.5, -- m
	SQUARE_MAX = 35.5, -- m
	FOUNTAIN = vector.create(20, 0, 20),
	FOUNTAIN_CLEAR = 4.0, -- m from the fountain's center
}

export type ItemKind = "bone" | "ball" | "stick"

export type Item = {
	id: number,
	kind: ItemKind,
	position: vector,
	buried: boolean,
	carrier: number, -- 1-based pair index, or 0 on the ground
}

export type View = {
	dogs: { vector },
	humans: { vector },
	planted: { boolean },
	flung: { boolean },
}

export type ScoreEvent = {
	by: number,
	kind: ItemKind,
	points: number,
	at: number,
}

export type FetchRound = {
	elapsed: number,
	over: boolean,
	rng: number,
	next_id: number,
	items: { Item },
	scores: { number },
	carrying: { number }, -- item id carried by pair i, or 0
	dig_target: { number }, -- item id pair i is digging, or 0
	dig_progress: { number }, -- seconds dug so far
	sniff_target: { number }, -- item id glinting for pair i, or 0
	sniff_timer: { number }, -- seconds of glint left
	sniff_cooldown: { number }, -- seconds until pair i can sniff again
	welcome: { boolean }, -- pair i joined late and has not been shown a treasure yet
	events: { ScoreEvent },
}

-- Deterministic LCG so item spawns match across platforms.
local function next_rand(r: FetchRound): number
	r.rng = (r.rng * 1664525 + 1013904223) % 4294967296
	return r.rng / 4294967296
end

local function pick_spot(r: FetchRound): vector
	local span = FetchRound.SQUARE_MAX - FetchRound.SQUARE_MIN
	for _ = 1, 20 do
		local x = FetchRound.SQUARE_MIN + next_rand(r) * span
		local z = FetchRound.SQUARE_MIN + next_rand(r) * span
		local p = vector.create(x, 0, z)
		if Vec.flat_distance(p, FetchRound.FOUNTAIN) >= FetchRound.FOUNTAIN_CLEAR then
			return p
		end
	end
	return vector.create(FetchRound.SQUARE_MIN, 0, FetchRound.SQUARE_MIN)
end

local function spawn_item(r: FetchRound, kind: ItemKind): Item
	local id = r.next_id
	r.next_id += 1
	local item: Item = {
		id = id,
		kind = kind,
		position = pick_spot(r),
		buried = kind ~= "stick",
		carrier = 0,
	}
	table.insert(r.items, item)
	return item
end

local function find_item(r: FetchRound, id: number): (Item?, number)
	if id == 0 then
		return nil, 0
	end
	for idx, item in r.items do
		if item.id == id then
			return item, idx
		end
	end
	return nil, 0
end

function FetchRound.view_of(w: SimWorld.SimWorld): View
	local v: View = { dogs = {}, humans = {}, planted = {}, flung = {} }
	for i, d in w.dogs do
		v.dogs[i] = d.position
		v.humans[i] = w.humans[i].position
		v.planted[i] = d.planted
		v.flung[i] = w.whirls[i].state == WhirlSim.State.FLUNG
	end
	return v
end

function FetchRound.new(pairs: number, seed: number): FetchRound
	local r: FetchRound = {
		elapsed = 0,
		over = false,
		rng = math.abs(math.floor(seed)) % 4294967296,
		next_id = 1,
		items = {},
		scores = table.create(pairs, 0),
		carrying = table.create(pairs, 0),
		dig_target = table.create(pairs, 0),
		dig_progress = table.create(pairs, 0),
		sniff_target = table.create(pairs, 0),
		sniff_timer = table.create(pairs, 0),
		sniff_cooldown = table.create(pairs, 0),
		welcome = table.create(pairs, false),
		events = {},
	}
	for k = 1, FetchRound.DIG_SPOTS do
		spawn_item(r, if k % 2 == 1 then "bone" else "ball")
	end
	for _ = 1, FetchRound.STICKS do
		spawn_item(r, "stick")
	end
	return r
end

function FetchRound.join(r: FetchRound)
	table.insert(r.scores, 0)
	table.insert(r.carrying, 0)
	table.insert(r.dig_target, 0)
	table.insert(r.dig_progress, 0)
	table.insert(r.sniff_target, 0)
	table.insert(r.sniff_timer, 0)
	table.insert(r.sniff_cooldown, 0)
	table.insert(r.welcome, r.elapsed > 0)
end

function FetchRound.leave(r: FetchRound, i: number)
	-- Drop whatever pair i carried and re-index carriers above i.
	local carried = find_item(r, r.carrying[i] or 0)
	if carried then
		carried.carrier = 0
	end
	for _, item in r.items do
		if item.carrier > i then
			item.carrier -= 1
		end
	end
	table.remove(r.scores, i)
	table.remove(r.carrying, i)
	table.remove(r.dig_target, i)
	table.remove(r.dig_progress, i)
	table.remove(r.sniff_target, i)
	table.remove(r.sniff_timer, i)
	table.remove(r.sniff_cooldown, i)
	table.remove(r.welcome, i)
end

local function deliver(r: FetchRound, i: number, item: Item, idx: number)
	local pts = if item.kind == "stick" then FetchRound.POINTS_STICK else FetchRound.POINTS_SMALL
	r.scores[i] += pts
	r.carrying[i] = 0
	table.insert(r.events, { by = i, kind = item.kind, points = pts, at = r.elapsed })
	local kind: ItemKind = item.kind
	table.remove(r.items, idx)
	spawn_item(r, kind)
end

-- The buried treasure nearest p, by id; 0 when none is left.
local function nearest_buried(r: FetchRound, p: vector): number
	local best_id, best_d = 0, math.huge
	for _, it in r.items do
		if it.buried and it.carrier == 0 then
			local d = Vec.flat_distance(p, it.position)
			if d < best_d then
				best_d = d
				best_id = it.id
			end
		end
	end
	return best_id
end

-- Pair i barks: if carrying an item at her human's feet, drops and scores it;
-- otherwise sniffs (glints the nearest buried treasure for SNIFF_TIME on a
-- SNIFF_COOLDOWN cooldown). Returns the glinting item id or 0.
function FetchRound.bark(r: FetchRound, view: View, i: number): number
	if r.over or i < 1 or i > #r.scores then
		return 0
	end
	local item, idx = find_item(r, r.carrying[i])
	if item and Vec.flat_distance(view.dogs[i], view.humans[i]) <= FetchRound.DROP_REACH then
		deliver(r, i, item, idx)
		return 0
	end
	if r.sniff_cooldown[i] > 0 then
		return 0
	end
	local best_id = nearest_buried(r, view.dogs[i])
	if best_id > 0 then
		r.sniff_target[i] = best_id
		r.sniff_timer[i] = FetchRound.SNIFF_TIME
		r.sniff_cooldown[i] = FetchRound.SNIFF_COOLDOWN
	end
	return best_id
end

function FetchRound.step(r: FetchRound, view: View, dt: number)
	if r.over or #r.scores == 0 then
		return
	end
	r.elapsed += dt

	for i in r.scores do
		-- A pair shows where it stands a tick or more after it joins.
		if r.welcome[i] and vector.magnitude(view.dogs[i]) < 1e5 then
			r.welcome[i] = false
			local best = nearest_buried(r, view.dogs[i])
			if best > 0 then
				r.sniff_target[i] = best
				r.sniff_timer[i] = FetchRound.WELCOME_GLINT
			end
		end
		r.sniff_cooldown[i] = math.max(0, r.sniff_cooldown[i] - dt)
		if r.sniff_timer[i] > 0 then
			r.sniff_timer[i] = math.max(0, r.sniff_timer[i] - dt)
			if r.sniff_timer[i] == 0 then
				r.sniff_target[i] = 0
			end
		end

		local dog = view.dogs[i]
		local carried, idx = find_item(r, r.carrying[i])

		if carried then
			carried.position = dog
			-- Whirl-to-steal: another flung human knocks the item loose.
			local knocked = false
			for j in r.scores do
				if
					j ~= i
					and view.flung[j]
					and Vec.flat_distance(dog, view.humans[j]) <= FetchRound.STEAL_REACH
				then
					carried.carrier = 0
					carried.buried = false
					r.carrying[i] = 0
					knocked = true
					break
				end
			end
			if not knocked and Vec.flat_distance(dog, view.humans[i]) <= FetchRound.DROP_REACH then
				deliver(r, i, carried, idx)
			end
			r.dig_target[i] = 0
			r.dig_progress[i] = 0
			continue
		end

		-- Not carrying: pick up any unburied item in reach.
		local picked = false
		for _, it in r.items do
			if
				not it.buried
				and it.carrier == 0
				and Vec.flat_distance(dog, it.position) <= FetchRound.PICK_REACH
			then
				it.carrier = i
				it.position = dog
				r.carrying[i] = it.id
				r.dig_target[i] = 0
				r.dig_progress[i] = 0
				picked = true
				break
			end
		end
		if picked then
			continue
		end

		-- Digging: hold Plant on a buried spot for DIG_TIME to unearth and pick up.
		if view.planted[i] then
			local near_item: Item? = nil
			local best_d = FetchRound.DIG_REACH
			for _, it in r.items do
				if it.buried and it.carrier == 0 then
					local d = Vec.flat_distance(dog, it.position)
					if d <= best_d then
						best_d = d
						near_item = it
					end
				end
			end
			if near_item then
				if r.dig_target[i] ~= near_item.id then
					r.dig_target[i] = near_item.id
					r.dig_progress[i] = 0
				end
				r.dig_progress[i] += dt
				if r.dig_progress[i] >= FetchRound.DIG_TIME then
					near_item.buried = false
					near_item.carrier = i
					near_item.position = dog
					r.carrying[i] = near_item.id
					r.dig_target[i] = 0
					r.dig_progress[i] = 0
				end
			else
				r.dig_target[i] = 0
				r.dig_progress[i] = 0
			end
		else
			r.dig_target[i] = 0
			r.dig_progress[i] = 0
		end
	end

	if r.elapsed >= FetchRound.LENGTH then
		r.over = true
	end
end

return FetchRound
