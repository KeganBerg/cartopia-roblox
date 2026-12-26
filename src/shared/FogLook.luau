--!strict
-- The light ground fog's sums (client/GroundFog draws it): how much there is at a time of day and in
-- a kind of weather, and where it lies. Plain arithmetic (no Roblox calls), so the tests can check it.
--
-- Kegan, 2026-12-26: "dynamic light fog to create a more atmospheric effect". Light is the rule:
-- a veil you see through, thickest round sunrise and sunset, thinner at night, barely there at noon,
-- never the grey wash that hid the towns before (client/TownWeather's own fog days aside).

local FogLook = {}

FogLook.NOON, FogLook.NIGHT, FogLook.DUSK = 0.28, 0.6, 1

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function hash(a: number, b: number): number
	local n = math.sin(a * 127.1 + b * 311.7) * 43758.5453
	return n - math.floor(n)
end

-- Smooth value noise, 0..1, cells one unit across.
local function noise(x: number, z: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	local ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	return lerp(lerp(hash(ix, iz), hash(ix + 1, iz), ux), lerp(hash(ix, iz + 1), hash(ix + 1, iz + 1), ux), uz)
end

-- How foggy one of the game's days is, against the usual: no two mornings the same.
function FogLook.dayRoll(day: number): number
	return 0.75 + 0.45 * hash(day % 997, 5)
end

-- How much fog there is, 0..1. night, dusk: 0..1 (game/clock); w: the weather's wind, rain and snow
-- (0..1); banks: a fog or mist spell's own (TownWeather.skyFx); day: the day's number; t: seconds.
function FogLook.amount(night: number, dusk: number, w: { wind: number, rain: number, snow: number }, banks: number, day: number, t: number): number
	local k = lerp(lerp(FogLook.NOON, FogLook.NIGHT, night), FogLook.DUSK, dusk) * FogLook.dayRoll(day)
	-- It swells and thins over a minute or two.
	k *= 0.86 + 0.09 * math.sin(t / 17) + 0.05 * math.sin(t / 41 + 2)
	-- Wind blows it away; falling rain or snow is haze enough of its own.
	k *= (1 - 0.8 * math.clamp(w.wind, 0, 1)) * (1 - 0.5 * math.clamp(math.max(w.rain, w.snow), 0, 1))
	return math.clamp(math.max(k, banks), 0, 1)
end

-- Whether fog lies at (x, z) at time t: broad patches with clear ground between them, drifting with
-- the air. More of the ground is covered the more fog there is.
function FogLook.lies(x: number, z: number, t: number, k: number): boolean
	return noise((x - t * 2) / 210, (z - t * 0.9) / 210) > 0.68 - 0.4 * smooth(0, 1, k)
end

return FogLook
