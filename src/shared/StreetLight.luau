--!strict
-- How Velora's streets are lit after dark, after real ones (Kegan, 2027-01-01: "research real city
-- lighting ... feel like they are driving through real lighting").
--   - Real lamps stand 75-115 feet apart along a kerb, and their pools all but meet: the road between
--     two lamps is dimmer, a quarter to a sixth as bright as under one, but never black.
--   - The colour says where you are: old sodium lamps (about 2,100 K, deep amber) still hang in old
--     streets, new LEDs are warm white (3,000 K), and business districts' are near neutral (4,000 K).
--   - The sidewalk is lit by the shops as much as by the lamps, each in its own white.
--   - Down the street it goes on: lamp after lamp and window after window, until they run together.
-- Plain sums only (tests/streetlight.luau); client/Reflections and client/StreetGlow draw with them.

local StreetLight = {}

-- The lamps' lit glass, by part of town (shared/StreetKit's looks, client/CityProps' street lamp).
StreetLight.SODIUM = "#ffb55e"
StreetLight.WARM = "#ffd39a"
StreetLight.NEUTRAL = "#fff0dc"
StreetLight.LAMP = {
	old = "#ffb55e",
	market = "#ffc279",
	chinatown = "#ffb766",
	seaport = "#ffc684",
	highvale = "#ffc279",
	downtown = "#ffd39a",
	financial = "#fff0dc",
} :: { [string]: string }

-- A lamp's colour: its part of town's, and in the mixed blocks the old sodium or the new warm white, a
-- whole block at a time (`seed`), as a city changes them over street by street.
function StreetLight.lamp(district: string?, seed: number): string
	local own = district and StreetLight.LAMP[district]
	if own then
		return own
	end
	return if seed % 5 < 2 then StreetLight.SODIUM else StreetLight.WARM
end

-- A shop's own white, by trade: amber where people eat and read, cool where things are looked at
-- closely, warm white everywhere else.
local AMBER, WHITE, COOL = "#ffd5a0", "#ffe7c2", "#eef3ff"
local TRADE: { [string]: string } = {}
for _, k in { "ramen", "bagels", "sushi", "bistro", "tea", "burgers", "books", "hotel", "dimsum", "chowder", "diner", "bakery", "inn", "fondue", "vinyl" } do
	TRADE[k] = AMBER
end
for _, k in { "optics", "pharmacy", "gym", "games", "jeweler", "fish", "post", "juice" } do
	TRADE[k] = COOL
end
function StreetLight.shop(kind: string): string
	return TRADE[kind] or WHITE
end

-- How far off a lamp counts as, for choosing which few shine for real (client/Reflections): a street
-- lamp goes before a small lamp by a door that's a bit nearer, and both reach the limit together.
function StreetLight.far(d: number, reach: number, street: boolean): number
	return if street then d * (0.6 + 0.4 * math.clamp(d / reach, 0, 1)) else d
end

-- A pool of light drawn on the ground under a lamp too far off to shine for real: how solid, `d` studs
-- from the camera when its real light shows `real` (0..1). The two cross over, so a lamp you drive up
-- to never changes at once; far off it sinks into the night.
-- (Studio 2027-01-02: at 0.42, and none where the real light shone, they hardly showed on the road: now `keep`
-- of one stays under a lamp that shines for real.)
StreetLight.POOL = { reach = 480, peak = 0.56, keep = 0.35 }
function StreetLight.pool(d: number, real: number): number
	local P = StreetLight.POOL
	local out = math.clamp((P.reach - d) / (P.reach * 0.6), 0, 1)
	return P.peak * (1 - (1 - P.keep) * math.clamp(real, 0, 1)) * out * out * (3 - 2 * out)
end

-- How strongly a street lamp shines on a car's paint, `along` studs ahead of it or behind and `across` to the
-- side: full as it goes by, next to nothing half way to the next one, so light after light slides over the
-- car. (How far across counts half: on a wide avenue the lamps still slide by.)
StreetLight.SWEEP = 48
function StreetLight.sweep(along: number, across: number): number
	local k = math.clamp(1 - math.sqrt(along * along + across * across / 4) / StreetLight.SWEEP, 0, 1)
	return k * k * (3 - 2 * k)
end

-- How much of a traffic light's face you see from `to` (flat, from the lamp to you) when it shines along
-- `out`: nothing from behind or edge on, all of it from anywhere in front.
function StreetLight.facing(out: Vector3, to: Vector3): number
	local d = math.sqrt(to.X * to.X + to.Z * to.Z)
	return if d < 0.1 then 0 else math.clamp((out.X * to.X + out.Z * to.Z) / d * 1.6 - 0.2, 0, 1)
end

-- The light a lamp `up` studs over the road gives the ground `side` studs from its foot (Roblox's falls
-- off with the square of what's left of its range), in the lamp's own brightness.
function StreetLight.ground(up: number, side: number, range: number): number
	local d = math.sqrt(up * up + side * side)
	local k = math.max(0, 1 - d / range)
	return k * k * up / math.max(d, 1e-3)
end

return StreetLight
