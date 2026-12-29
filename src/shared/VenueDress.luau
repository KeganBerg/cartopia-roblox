--!strict
-- Where the race venues' Roblox-only dressing stands (client/VenueDress builds it), in the drag
-- strip's own frame: x across the street (0 = the middle line), z along it (0 = the start line,
-- len = the finish), studs. Plain arithmetic, so tests and preview tools can use it.
--
-- The crowd: the web game's 90 fans (RaceScene.tsx Spectators), in the same spots, bunched at the
-- start and the finish. The conversion leaves the web's own fans out (tools/models/export.test.tsx):
-- frozen mid-hop they came out as peg figures with floating heads.

local VenueDress = {}

VenueDress.S = 10 -- studs per web unit (client/DragStrip S)
local S = VenueDress.S
local ROAD = 1.6 -- the street's half width, web units (RaceVenues ROAD)
VenueDress.SIDEWALK_Y = 0.8 -- the sidewalk's top, studs
VenueDress.FAN_SCALE = 1.45 -- the fans' size against a townsperson (the web's fans stand ~8 studs)

-- What each fan does (client/Raceway folk kinds), in turn.
VenueDress.KINDS = { "cheer", "fist", "wave", "cheer", "stand", "phone", "cheer", "point" }
VenueDress.SHIRTS = { "#e53935", "#1e88e5", "#43a047", "#fdd835", "#8e24aa", "#fb8c00", "#00acc1", "#f5f5f5", "#ec407a", "#3949ab" }

export type Fan = { x: number, z: number, face: number, kind: string, shirt: string, i: number }

-- The fans by a strip `len` studs long. `every`: keep 1 fan in every `every` (2 on a phone).
function VenueDress.fans(len: number, every: number?): { Fan }
	local n = every or 1
	local lenW = len / S
	local out = {}
	for i = 0, 89 do
		-- (By pairs, one fan each side, so both sides keep a crowd.)
		if (i // 2) % n ~= 0 then
			continue
		end
		local side = if i % 2 == 1 then 1 else -1
		local z = if i < 60 then -3 + (i / 60) * 18 else lenW - 8 + ((i - 60) / 30) * 12
		-- Clear of the photo-finish camera on the line.
		if side > 0 and z > lenW - 1.5 and z < lenW + 3.5 then
			z -= 5
		end
		z += ((i * 13) % 5) / 5
		local x = side * (ROAD + 0.3 + ((i * 37) % 7) / 10)
		-- Facing the street, give or take a little (radians about +Y; 0 looks down -z).
		local face = (if side > 0 then math.pi / 2 else -math.pi / 2) + (((i * 29) % 7) - 3) * 0.08
		local kind = if (i * 7) % 3 ~= 0 then VenueDress.KINDS[(i % #VenueDress.KINDS) + 1] else "stand"
		local shirt = VenueDress.SHIRTS[((i * 2654435761) // 64) % #VenueDress.SHIRTS + 1]
		table.insert(out, { x = x * S, z = z * S, face = face, kind = kind, shirt = shirt, i = i })
	end
	return out
end

-- Little knots of fans down the middle of the strip, between the start's crowd and the finish's
-- (the web leaves those sidewalks empty, so the street went bare once the start was behind):
-- a few fans every so often, the sides taking turns. `every`: keep 1 knot in every `every`.
function VenueDress.midFans(len: number, every: number?): { Fan }
	local lenW = len / S
	-- (The half mile and the mile keep about the quarter mile's number of knots, spread out.)
	local n = (every or 1) * math.max(1, math.floor(lenW / 100))
	local out = {}
	local k, knots = 0, 0
	local z = 21
	while z < lenW - 14 do
		if k % n == 0 then
			knots += 1
			local side = if knots % 2 == 0 then -1 else 1
			local count = 3 + (k * 7) % 3
			for j = 0, count - 1 do
				local i = 100 + k * 8 + j
				local x = side * (ROAD + 0.35 + ((i * 37) % 6) / 10)
				local face = (if side > 0 then math.pi / 2 else -math.pi / 2) + (((i * 29) % 7) - 3) * 0.1
				local kind = VenueDress.KINDS[(i % #VenueDress.KINDS) + 1]
				local shirt = VenueDress.SHIRTS[((i * 2654435761) // 64) % #VenueDress.SHIRTS + 1]
				table.insert(out, { x = x * S, z = (z + j * 0.75 + ((i * 13) % 5) / 10) * S, face = face, kind = kind, shirt = shirt, i = i })
			end
		end
		k += 1
		z += 6 + (k * 5) % 4
	end
	return out
end

-- Where along the strip a sign by the fans at `z` stands (studs), at the back of the sidewalk on
-- `side`: a good stretch past the last of the bunting's poles (RaceScene StreetDressing: every 22
-- from 12) and of that side's street lamps (every 18, from -6 on the -x side and 3 on the other),
-- so coming down the street none of them stands in front of it. (One `g` studs before the sign
-- crosses it until a car is about 3 g away.)
function VenueDress.signZ(z: number, side: number): number
	-- How far past the last of a row of posts `at` is, and how far to the next.
	local function past(at: number, from: number, every: number): (number, number)
		local d = (at - from * S) % (every * S)
		return d, every * S - d
	end
	local best, score = z, -math.huge
	for by = -100, 100, 4 do
		local at = z + by
		local a, a2 = past(at, 12, 22)
		local b, b2 = past(at, if side > 0 then 3 else -6, 18)
		if math.min(a2, b2) >= 10 then
			-- (A lamp's shade hangs right across a sign; the bunting's pole is only thin.)
			local r = math.min(a * 1.5, b, 160) - math.abs(by) * 0.05
			if r > score then
				best, score = at, r
			end
		end
	end
	return best
end

-- The web game's venue random numbers (RaceVenues.tsx rand): the same seed gives the same spots.
function VenueDress.rand(seed: number): () -> number
	local s = seed
	return function()
		s = (s * 16807) % 2147483647
		return (s - 1) / 2147483646
	end
end

-- How far past the finish line the venue's scenery runs, web units (RaceScene DRESS): the web game
-- dresses each venue `len + DRESS` long, so the spots here are worked out over that length too.
VenueDress.DRESS = 150
local EDGE = ROAD + 1.0 -- the street's edge past the shoulder (RaceVenues EDGE), web units
VenueDress.EDGE = EDGE * S
VenueDress.RAIL_X = 88 -- Dusty Mesa's railway line, between the roadside stop and the mesas
VenueDress.SHORE = -(EDGE + 5.5) * S -- Sunset Boardwalk's waterline (RaceVenues SHORE)
VenueDress.WET_TOP = 0.545 -- the wet sand's top there, studs (the sea's is 0.625)

export type Umbrella = { x: number, z: number, c: number }
export type Palm = { x: number, z: number, h: number, lean: number }

-- Sunset Boardwalk's umbrellas on the sand (the sea's side, x < 0) and palms along the boardwalk
-- (x > 0), where the web game's Beach puts them (same random numbers, in the same order). The
-- conversion leaves the web's own umbrellas and palms out; client/VenueDress draws detailed ones.
function VenueDress.beach(len: number): { umbrellas: { Umbrella }, palms: { Palm } }
	local lenW = len / S + VenueDress.DRESS
	local r = VenueDress.rand(5)
	local umbrellas = {}
	local z = -10
	while z < lenW + 40 do
		local x = -(EDGE + 0.9 + r() * 3.4)
		local c = math.floor(r() * 4)
		table.insert(umbrellas, { x = x * S, z = z * S, c = c })
		z += 2.6 + r() * 2.5
	end
	-- (The huts and boats take their numbers next.)
	z = -12
	while z < lenW + 40 do
		r()
		r()
		z += 3.2 + r() * 1.4
	end
	for _ = 1, 7 do
		r()
		r()
	end
	local shops = { lenW * 0.2, lenW * 0.5, lenW * 0.78 }
	local palms = {}
	for i = 0, math.ceil((lenW + 50) / 4.2) - 1 do
		local pz = i * 4.2 - 9 + r() * 1.2
		local h = 1.9 + r() * 0.8
		local lean = (r() - 0.3) * 0.5
		local clear = true
		for _, sz in shops do
			if math.abs(pz - sz) <= 1.9 then
				clear = false
			end
		end
		if clear then
			table.insert(palms, { x = (EDGE + 1.4) * S, z = pz * S, h = h * S, lean = lean })
		end
	end
	return { umbrellas = umbrellas, palms = palms }
end

export type Saguaro = { x: number, z: number, h: number, arm: number, ry: number }

-- The web game's along(): spots down both sides of the street, a random step apart, from `from`
-- to `to` (web units); then `each` takes more numbers per spot, in order, from the same stream.
local function along<T>(to: number, step: (r: () -> number) -> number, seed: number, each: (z: number, side: number, r: () -> number) -> T): { T }
	local r = VenueDress.rand(seed)
	local spots = {}
	for _, side in { -1, 1 } do
		local z = -14 + (if side > 0 then 1.3 else 0)
		while z < to do
			table.insert(spots, { z = z, side = side })
			z += step(r)
		end
	end
	local out = {}
	for _, sp in spots do
		table.insert(out, each(sp.z, sp.side, r))
	end
	return out
end

-- Dusty Mesa's saguaros along the shoulders (RaceVenues Desert: along(len, 3 + r * 4, 9), same
-- numbers in the same order). The conversion leaves the web's own (smooth tubes) out; client/
-- VenueDress draws the towns' ribbed saguaros in their spots.
function VenueDress.desert(len: number): { saguaros: { Saguaro } }
	local lenW = len / S + VenueDress.DRESS
	local saguaros = along(lenW + 45, function(r)
		return 3 + r() * 4
	end, 9, function(z, side, r)
		local x = side * (EDGE + 2.4 + r() * 6)
		local h = 1.3 + r() * 1.1
		local arm = r()
		local ry = r() * 6
		return { x = x * S, z = z * S, h = h * S, arm = arm, ry = ry }
	end)
	return { saguaros = saguaros }
end

return VenueDress
