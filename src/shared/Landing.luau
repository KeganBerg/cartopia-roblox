--!strict
-- How a town building comes down when it's placed, moved or merged, and comes up when it's upgraded
-- (client/BuildLand moves it): how far off its place it is at each moment. Looks only.

local Landing = {}

-- drop: falls the last few studs and lands. set: a short one (turned, or a new look no taller).
-- grow: up out of the ground, from as tall as it was.
export type Kind = "drop" | "set" | "grow"
-- What's known of a building: where its lot's middle is, its level, how many are merged in it, how tall.
export type Look = { x: number, z: number, turn: number, level: number, merged: number, tall: number }

-- (A new model takes a moment to be drawn: it waits that long where it starts.)
Landing.LEAD = 0.1
local TALLER = 1.5 -- studs: less than this much taller is no growing
local REBOUND = 0.15 -- seconds

-- What to do with one that's just been drawn: `was` is how it looked before (nil: not there).
function Landing.kind(was: Look?, now: Look): (Kind?, number)
	local high = math.clamp(now.tall * 0.35, 2.5, 9)
	if not was or math.abs(was.x - now.x) + math.abs(was.z - now.z) > 0.5 or was.merged ~= now.merged then
		return "drop", high
	end
	if now.level > was.level then
		local d = now.tall - was.tall
		if d > TALLER then
			return "grow", math.min(d, now.tall * 0.6)
		end
		return "set", 1.6
	end
	if was.turn ~= now.turn then
		return "set", 1.2
	end
	-- (A new colour, or the same one come back into view.)
	return nil, 0
end

-- Seconds until it touches down (grow: until it starts).
function Landing.touch(kind: Kind, far: number): number
	return Landing.LEAD + (if kind == "grow" then 0 else math.clamp(0.12 * math.sqrt(far), 0.13, 0.34))
end

-- Studs over its place `t` seconds in, or nil once it's done.
function Landing.at(kind: Kind, far: number, t: number): number?
	t -= Landing.LEAD
	if kind == "grow" then
		local k = math.max(t, 0) / 0.6
		if k >= 1 then
			return nil
		end
		return -far * (1 - k) ^ 3
	end
	local fall = Landing.touch(kind, far) - Landing.LEAD
	if t < fall then
		return far * (1 - (math.max(t, 0) / fall) ^ 2)
	end
	local k = (t - fall) / REBOUND
	if k >= 1 then
		return nil
	end
	return math.min(0.05 * far, 0.35) * 4 * k * (1 - k)
end

return Landing
