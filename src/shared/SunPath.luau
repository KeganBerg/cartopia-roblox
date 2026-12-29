--!strict
-- Where the town's light comes from through the day (the web game's look.ts lightDir), and the two
-- Lighting settings that stand Roblox's sun there (client/DayNight). Plain numbers, so it can be
-- tested outside Studio (tests/sunpath.luau).

local SunPath = {}

-- The web's noon sun and its fixed spot for the moon.
local NOON = { x = 25, z = 15 }
local MOON = { x = -10, y = 40, z = 25 }
do
	local l = math.sqrt(MOON.x ^ 2 + MOON.y ^ 2 + MOON.z ^ 2)
	MOON = { x = MOON.x / l, y = MOON.y / l, z = MOON.z / l }
end

-- Towards the light at `phase` of the day (0 noon, 0.5 midnight), `night` 0..1 of the way to the
-- moon: the sun stands from 22 to 65 degrees up, low in the morning and evening.
function SunPath.towards(phase: number, night: number): (number, number, number)
	local d = math.abs(phase - 0.5)
	local t = math.clamp((d - 0.2) / 0.3, 0, 1)
	local high = t * t * (3 - 2 * t)
	local el = math.rad(22 + 43 * high)
	local az = math.atan2(NOON.x, NOON.z) + (1 - high) * 1.1 * (if phase < 0.5 then -1 else 1)
	local x, y, z = math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el)
	x, y, z = x + (MOON.x - x) * night, y + (MOON.y - y) * night, z + (MOON.z - z) * night
	local l = math.sqrt(x * x + y * y + z * z)
	return x / l, y / l, z / l
end

-- The same direction stood at least `floor` degrees up, `k` (0..1) of the way there.
function SunPath.raised(x: number, y: number, z: number, floor: number, k: number): (number, number, number)
	local el = math.asin(math.clamp(y, -1, 1))
	local up = el + (math.max(el, math.rad(floor)) - el) * k
	local flat = math.sqrt(x * x + z * z)
	if up <= el or flat < 1e-6 then
		return x, y, z
	end
	local s = math.cos(up) / flat
	return x * s, math.sin(up), z * s
end

-- Roblox's sun goes round from +X (6 o'clock) over the top (12) to -X, and leans towards +Z by
-- GeographicLatitude less the earth's tilt: at latitude 0 it leans 23.5 degrees the other way.
SunPath.TILT = 23.5

-- The ClockTime and GeographicLatitude that put Roblox's sun in the direction x, y, z (a unit
-- vector above the horizon). Both move smoothly as the light does.
function SunPath.settings(x: number, y: number, z: number): (number, number)
	return 12 - math.deg(math.atan2(x, y)) / 15, math.deg(math.asin(math.clamp(z, -1, 1))) + SunPath.TILT
end

-- The other way: where Roblox draws the sun for those settings (Lighting:GetSunDirection()).
function SunPath.drawn(clockTime: number, latitude: number): (number, number, number)
	local lean = math.rad(latitude - SunPath.TILT)
	local turn = math.rad((12 - clockTime) * 15)
	return math.sin(turn) * math.cos(lean), math.cos(turn) * math.cos(lean), math.sin(lean)
end

return SunPath
