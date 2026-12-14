--!strict
-- The city's service vehicles in its traffic (client/WorldLife): which drive Meridian City and
-- Downtown Highvale, how many, how fast, and where each emergency vehicle's light bar sits so the
-- traffic can flash it when it's out on a call. Models are tools/servicecars' "svc:<id>" drawings
-- (in their own livery) and the Fire engine is the game's Fireline (painted red).

local ServiceFleet = {}

-- Model units (the web's) to studs, as traffic draws cars: Catalog.SCALE 10 x WorldLife's 0.8.
ServiceFleet.UNIT = 8

export type Bar = { y: number, z: number, w: number, d: number, left: string, right: string }
export type Kind = { model: string, count: number, phone: number, cruise: { number }, color: string?, winter: boolean?, summer: boolean?, bar: Bar?, siren: boolean? }

local RED, BLUE, WHITE = "#ff2b2b", "#2f6bff", "#fff4d6"

local KINDS: { Kind } = {
	{ model = "svc:bus", count = 3, phone = 2, cruise = { 42, 52 } },
	{ model = "svc:boxtruck", count = 3, phone = 1, cruise = { 45, 58 } },
	{ model = "svc:police", count = 2, phone = 1, cruise = { 55, 70 }, bar = { y = 0.721, z = -0.06, w = 0.5, d = 0.08, left = RED, right = BLUE }, siren = true },
	{ model = "svc:ambulance", count = 1, phone = 1, cruise = { 50, 62 }, bar = { y = 0.977, z = 0.27, w = 0.6, d = 0.07, left = RED, right = WHITE }, siren = true },
	{ model = "fireline", count = 1, phone = 1, cruise = { 48, 58 }, color = "#d32f2f", bar = { y = 0.749, z = 0.5, w = 0.55, d = 0.06, left = RED, right = WHITE }, siren = true },
	-- The garbage truck does its rounds, except in winter when the snowplow's out instead.
	{ model = "svc:garbage", count = 1, phone = 1, cruise = { 38, 46 }, summer = true },
	{ model = "svc:snowplow", count = 2, phone = 1, cruise = { 36, 44 }, winter = true },
}
ServiceFleet.KINDS = KINDS

-- How often an emergency vehicle goes out on a call, and for how long (seconds).
ServiceFleet.CALL_EVERY = { 50, 120 }
ServiceFleet.CALL_FOR = { 35, 60 }
-- On a call: this much faster than its cruise, its lane this far nearer the middle line, and the
-- cars ahead of it in its lane, within YIELD studs, slow down and pull this far over to let it by.
ServiceFleet.RUSH = 1.35
ServiceFleet.CENTRE = 2.2
ServiceFleet.YIELD = 110
ServiceFleet.PULL = 2.6
ServiceFleet.SIREN_RANGE = 320

-- The kinds in the city this season (Catalog.SEASON).
function ServiceFleet.kinds(season: string?, phone: boolean): { { kind: Kind, n: number } }
	local out = {}
	for _, k in ServiceFleet.KINDS do
		if (k.winter and season ~= "winter") or (k.summer and season == "winter") then
			continue
		end
		table.insert(out, { kind = k, n = if phone then k.phone else k.count })
	end
	return out
end

return ServiceFleet
