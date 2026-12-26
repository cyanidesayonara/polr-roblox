--!strict
-- A damped spring, for a pose that leans in, overshoots and settles. Steps
-- itself finely, so one slow frame does not throw it.
local Spring = {}

export type Spring = { at: number, speed: number }

local FINE = 1 / 120 -- s
local MOST = 12 -- steps in a frame: a longer one is cut short

function Spring.new(at: number?): Spring
	return { at = at or 0, speed = 0 }
end

-- hertz: how fast it swings; damping: 1 settles without a swing, less rocks.
function Spring.step(s: Spring, want: number, hertz: number, damping: number, dt: number): number
	local w = 2 * math.pi * hertz
	local n = math.clamp(math.ceil(dt / FINE), 1, MOST)
	local h = math.min(dt / n, FINE)
	for _ = 1, n do
		s.speed += (w * w * (want - s.at) - 2 * damping * w * s.speed) * h
		s.at += s.speed * h
	end
	return s.at
end

return Spring
