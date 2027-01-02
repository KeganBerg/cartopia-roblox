--!strict
-- The light ground fog's sums (client/GroundFog draws it): how much there is at a time of day and in
-- a kind of weather, and where it lies. Plain arithmetic (no Roblox calls), so the tests can check it.
--
-- Kegan, 2026-12-26: "dynamic light fog to create a more atmospheric effect". Light is the rule:
-- a veil you see through, thickest round sunrise and sunset, thinner at night, barely there at noon,
-- never the grey wash that hid the towns before (client/TownWeather's own fog days aside).

local FogLook = {}

FogLook.NOON, FogLook.NIGHT, FogLook.DUSK = 0.28, 0.55, 0.6 -- (Studio, 2027-01-02: 0.75 at night hid Velora down its own streets, 0.85 at sunset washed its towers out)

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

-- Whether one of the game's days (20 minutes, noon to noon, so an evening, its night and the morning after go
-- together) is a properly foggy one: one in every four, never the same one each time. Most evenings are clear,
-- so a foggy one is worth stopping for (Kegan, 2027-01-02). The same for everyone: it's worked out, not sent.
FogLook.EVERY = 4
function FogLook.foggy(day: number): boolean
	local block = math.floor(day / FogLook.EVERY)
	return day - block * FogLook.EVERY == math.floor(hash(block % 997, 11) * FogLook.EVERY)
end

-- How much fog a day has, against a full one's: a foggy day nearly all of it, the others a wisp or two.
function FogLook.dayRoll(day: number): number
	local h = hash(day % 997, 5)
	return if FogLook.foggy(day) then 0.95 + 0.15 * h else 0.08 + 0.17 * h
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

-- How thick the fog is at (x, z), 0..1: the same drifting patches as `lies`, but with soft edges, so
-- a lamp's light swells as a bank rolls through it and thins as the bank goes by.
function FogLook.thickness(x: number, z: number, t: number, k: number): number
	local edge = 0.68 - 0.4 * smooth(0, 1, k)
	return smooth(edge - 0.22, edge + 0.22, noise((x - t * 2) / 210, (z - t * 0.9) / 210))
end

-- How brightly fog shines towards you, 0..1, for `cos` the cosine between where you look and where
-- the light is: water drops throw light onwards, so fog glows round a low sun and is plain with the
-- sun at your back (the Henyey-Greenstein curve film and game fog use, stood between 0 and 1).
FogLook.FORWARD = 0.55
function FogLook.scatter(cos: number): number
	local g = FogLook.FORWARD
	local function hg(c: number): number
		return (1 - g * g) / (1 + g * g - 2 * g * c) ^ 1.5
	end
	local low, high = hg(-1), hg(1)
	return math.clamp((hg(math.clamp(cos, -1, 1)) - low) / (high - low), 0, 1)
end

-- How much a car stirs the fog it drives through, 0..1, for its speed (studs a second, either way): nothing
-- at a crawl, and no more past a good cruising speed.
FogLook.STIR_FROM, FogLook.STIR_FULL = 24, 85
function FogLook.stir(speed: number): number
	return smooth(FogLook.STIR_FROM, FogLook.STIR_FULL, math.abs(speed))
end

-- How strongly a lamp lights the fog under it, 0..1, for how much fog there is.
function FogLook.lampLit(k: number): number
	return smooth(0, 0.6, k)
end

-- The lit fog under a lamp, seen from `flat` studs off along the ground and `up` studs above the lamp: gone
-- before you walk into it (nothing ever fills the screen), full from 48 studs, gone again by `reach`;
-- and gone from overhead, where the lamp itself is over it.
function FogLook.coneSeen(flat: number, up: number, reach: number): number
	local d = math.sqrt(flat * flat + up * up)
	return smooth(9, 48, d) * (1 - smooth(reach * 0.75, reach, d)) * (1 - smooth(0.45, 0.85, math.max(up, 0) / math.max(d, 1)))
end

return FogLook
