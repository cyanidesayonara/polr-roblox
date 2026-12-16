--!strict
-- Co-play (BACKLOG item 28): when the invite card shows, and the Friend
-- Referral reward. Pure: the client asks Card when to show the card, and
-- src/server/co_play.luau keeps each player's Record in a data store.
--
-- The card is calm: it shows on the scoreboard only, once a session, after
-- a player's second round, and goes when the scoreboard does. It never
-- opens Roblox's invite prompt itself; the player presses Invite for that.
--
-- The reward is one cosmetic coat, once per player, whoever invites or is
-- invited and however many times: nothing to farm and no gameplay edge.
local CoPlay = {
	CARD_AFTER = 2, -- rounds a player sees end before the card shows
}

export type Card = {
	ended: number, -- scoreboards seen
	was_scores: boolean,
	shown: boolean, -- the card has shown this session
	showing: boolean,
}

function CoPlay.card(): Card
	return { ended = 0, was_scores = false, shown = false, showing = false }
end

-- One round message's phase; true while the card should show.
function CoPlay.see(c: Card, phase: string): boolean
	local scores = phase == "scores"
	if scores and not c.was_scores then
		c.ended += 1
		if not c.shown and c.ended >= CoPlay.CARD_AFTER then
			c.shown = true
			c.showing = true
		end
	elseif not scores then
		c.showing = false
	end
	c.was_scores = scores
	return c.showing
end

-- The player closed the card ("Not now", or after pressing Invite).
function CoPlay.close(c: Card)
	c.showing = false
end

-- What the data store keeps for one player.
export type Record = {
	friend_coat: boolean,
	-- How the coat came: "invited" (joined from a friend's invite) or
	-- "inviter" (a friend joined from theirs); kept for support questions.
	came: string?,
}

function CoPlay.record(saved: unknown): Record
	if typeof(saved) == "table" and (saved :: any).friend_coat == true then
		local came = (saved :: any).came
		return { friend_coat = true, came = if typeof(came) == "string" then came else nil }
	end
	return { friend_coat = false }
end

-- The referrer a join names, or nil: a real user id that is not the
-- player's own (GetJoinData's ReferredByPlayerId is 0 without an invite).
function CoPlay.referrer(me: number, referred_by: unknown): number?
	if typeof(referred_by) ~= "number" or referred_by <= 0 or referred_by == me then
		return nil
	end
	return referred_by
end

-- Grants the coat once: the record to save and whether this granted it.
-- A record that has the coat never changes again.
function CoPlay.grant(r: Record, came: "invited" | "inviter"): (Record, boolean)
	if r.friend_coat then
		return r, false
	end
	return { friend_coat = true, came = came }, true
end

return CoPlay
