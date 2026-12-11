--!strict
-- When Rave Mode is on, worked out the way the web game does (game/techno.ts and the server's
-- rave_start() in supabase/migrations/0083_rave_button.sql), kept apart from Roblox services so
-- the tests can run it:
--   - the DJ's button (Kegan's account only) starts one in every town at once: a ten-second
--     build-up, the drop, and 68.2 seconds in all; pressing again while one is on changes nothing;
--   - every Friday at 10:00 pm on the player's own clock it drops for one minute, after a
--     build-up through the ten seconds before.
-- Times are milliseconds since the epoch.

local RaveTime = {}

-- rave_start(): now() to now() + 68.2 seconds.
RaveTime.BUTTON_MS = 68200

export type Window = { from: number, drop: number, to: number }

-- What a press of the button at `now` does: starts a rave, or leaves the one already on.
function RaveTime.press(now: number, current: Window?, buildMs: number): Window
	if current and current.from <= now and now < current.to then
		return current
	end
	return { from = now, drop = now + buildMs, to = now + RaveTime.BUTTON_MS }
end

-- techno.ts weeklyRave: the weekly rave around `now`, or nil outside it. `date` turns seconds into
-- the local calendar (os.date("*t")) and `time` back (os.time); `weekly` is techno.WEEKLY
-- ({ day = 5 (Friday, Sunday being 0), hour = 22, minutes = 1 }).
function RaveTime.weekly(now: number, weekly: { day: number, hour: number, minutes: number }, buildMs: number, date: ((number) -> any)?, time: ((any) -> number)?): Window?
	local toDate = date or function(s: number): any
		return os.date("*t", s)
	end
	local toTime = time or function(t: any): number
		return os.time(t)
	end
	local d = toDate(math.floor(now / 1000))
	-- os.date's wday counts Sunday as 1; JavaScript's getDay() counts it as 0.
	local day = d.wday - 1
	local drop = toTime({ year = d.year, month = d.month, day = d.day + (weekly.day - day), hour = weekly.hour, min = 0, sec = 0 }) * 1000
	local w = { from = drop - buildMs, drop = drop, to = drop + weekly.minutes * 60000 }
	if now >= w.from and now < w.to then
		return w
	end
	return nil
end

-- The recorded rave music (client/Sounds/Rave) against techno's beat grid. Kegan's drop loop
-- (audio/rave/drop-loop.mp3) runs at techno.TECHNO_BPM (150) for 24 bars, 38.4 s, the same shape
-- as techno.sectionOf (20 bars of kick, then a 4-bar break), but its first kick lands 0.3 s after
-- the loop starts (kick onsets measured at 0.30 + 0.4k s into the loop), so the lights' beat grid
-- starts there, not at the drop.
RaveTime.FIRST_BEAT_MS = 300

-- How far `pos` (where a sound is, s) is ahead of `want` (where it should be), the shorter way
-- round a loop `loop` s long.
function RaveTime.drift(pos: number, want: number, loop: number?): number
	local d = pos - want
	if loop then
		d = (d + loop / 2) % loop - loop / 2
	end
	return d
end

-- A colour change that lands on the beat without a hard cut: 0 at the beat, easing to 1 over
-- the next fadeMs (90 by default).
function RaveTime.slide(sinceMs: number, fadeMs: number?): number
	local f = math.clamp(sinceMs / (fadeMs or 90), 0, 1)
	return f * f * (3 - 2 * f)
end

-- The beat's hue (degrees), theme.css --tk-h: 67 more on each step `idx` (a beat, or a bar with
-- Reduce flashing), sliding over from the last step's in the first moments after it.
function RaveTime.hue(idx: number, sinceMs: number): number
	return (((idx - 1 + RaveTime.slide(sinceMs)) * 67) % 360 + 360) % 360
end

return RaveTime
