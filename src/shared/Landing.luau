--!strict
-- How a town building comes down when it's placed, moved or merged, comes up when it's upgraded, and goes
-- down into the ground when it's cleared away
-- (client/BuildLand moves it): how far off its place it is at each moment. Looks only.

local Landing = {}

-- drop: falls the last few studs and lands. set: a short one (turned, or a new look no taller).
-- grow: up out of the ground, from as tall as it was.
-- sink: down out of sight, and stays there for the server to take it away.
export type Kind = "drop" | "set" | "grow" | "sink"
-- What's known of a building: where its lot's middle is, its level, how many are merged in it, how tall.
export type Look = { x: number, z: number, turn: number, level: number, merged: number, tall: number }

-- (A new model takes a moment to be drawn: it waits that long where it starts.)
Landing.LEAD = 0.1
local TALLER = 1.5 -- studs: less than this much taller is no growing
local REBOUND = 0.15 -- seconds
local GONE = 2.5 -- seconds under the ground: still there after that, it wasn't taken away, and is back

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

-- Seconds it takes to sink. First a small hop, then down: quick, but easing off at the end (it stopped dead at
-- its fastest once, which read as a jerk; over a second of it was slow. Kegan, 2027-01-02).
local HOP = 0.13
function Landing.sinking(far: number): number
	return HOP + math.clamp(0.3 + far / 220, 0.36, 0.6)
end

-- When the last of it goes under, with a burst of dust.
function Landing.under(far: number): number
	return HOP + (Landing.sinking(far) - HOP) * 0.72
end

-- How far its paving has faded as it sinks (0 to 1).
function Landing.paving(far: number, t: number): number
	local u = math.clamp((t - Landing.under(far) + 0.04) / (Landing.sinking(far) - Landing.under(far)), 0, 1)
	return u * u * (3 - 2 * u)
end

-- Seconds until it touches down (grow, sink: until it starts).
function Landing.touch(kind: Kind, far: number): number
	if kind == "sink" then
		return 0
	end
	return Landing.LEAD + (if kind == "grow" then 0 else math.clamp(0.12 * math.sqrt(far), 0.13, 0.34))
end

-- Studs over its place `t` seconds in, or nil once it's done.
function Landing.at(kind: Kind, far: number, t: number): number?
	if kind == "sink" then
		local long = Landing.sinking(far)
		if t > long + GONE then
			return nil
		end
		local up = math.min(0.05 * far, 1.1)
		if t < HOP then
			local k = t / HOP
			return up * k * k * (3 - 2 * k)
		end
		local u = math.min((t - HOP) / (long - HOP), 1)
		return up - (far + up) * u * u * (3 - 2 * u)
	end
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
