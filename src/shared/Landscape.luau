--!strict
--!native
-- The countryside round the shared world (server/World): a band of land past the last ring road,
-- out to the world's edge, with something different on each side and a road looping through it.
--
--   north  a mountain pass: snowy peaks behind, high hills in front, the road climbing between
--   east   a lake, crossed by a long bridge, with lower mountains behind it
--   south  a pine forest on rolling hills
--   west   rolling hills dotted with trees
--
-- The Country Loop runs right round the band (a rounded square, wiggling gently), and four
-- straight roads join it to the ring road, each carrying on one of the grid's road lines.
--
-- Past the mountains lies farmland (FARMLAND wide), out to the world's edge: low rolling fields in
-- a patchwork (pasture, crops, ploughed rows; snow in winter), the Farm Loop round it, and the four
-- roads in carrying on out through gorges cut in the mountains to meet it. Farmsteads stand along
-- the Farm Loop on level yards (Landscape.farms; client/Farmland draws them).
--
-- Everything here is plain arithmetic (no Roblox calls), so the tests and the preview tools can
-- use it: the ground's height and what it's made of at any (x, z), where the roads, the bridge and
-- the trees are. server/Landscape turns it into Roblox Terrain and parts.
--
-- Rules it keeps:
-- - The ring road and everything inside it stay as they are: the land starts flat beside the
--   ring road's kerb (just under it) and only rises past a verge.
-- - It sinks back to the ground's level at the world's edge, where the far land (client/Horizon)
-- 	 carries on from the same level.
-- - The road's grades are gentle (under 6 degrees), so cars driven as walking avatars (server/Drive)
--   climb them easily.

local Landscape = {}


-- Kept in step with server/World (tests/landscape checks): the plots' pitch, rings, road width
-- and kerb, and how far the ground reaches past the last ring road's middle.
Landscape.PITCH = 1400
Landscape.RINGS = 2
Landscape.OUTSKIRTS = 1200
Landscape.FARMLAND = 1600
local RING = (Landscape.RINGS + 0.5) * Landscape.PITCH -- the last ring road's middle line
Landscape.INNER = RING + 22 + 3 -- its outer kerb: the band starts here
Landscape.COUNTRY = RING + Landscape.OUTSKIRTS -- the mountains' outer foot: farmland past it
Landscape.REACH = Landscape.COUNTRY + Landscape.FARMLAND -- the world's edge
Landscape.BASE_STRIP = 70 -- the world's base parts reach 60 studs past the kerb (server/World), and a little more
local BAND = Landscape.COUNTRY - Landscape.INNER
local FARM_W = Landscape.FARMLAND

Landscape.WATER = -2 -- the lake's surface
Landscape.ROAD_HALF = 14 -- the loop is 28 studs across (asphalt)
Landscape.SHOULDER = 17.5 -- with a pale verge to here
-- Out in the country the asphalt itself is laid to here: Terrain's 4-stud voxels end it in a ragged
-- edge that bites a few studs in, which left the white edge lines (12.6 out) lying on the snow in
-- places (Studio, 2026-12-26). Past ROAD_HALF it's only a strip outside the lines.
Landscape.PAVED = 17
local BED = 20 -- land this close to a road lies at the road's level
local ROAD0 = -0.6 -- the roads' top where they leave the ring road (its top is -0.5)
local GROUND0 = -1.2 -- the land beside the ring road, just under its kerb (top -0.8)
local EDGE_Y = -3 -- the land at the world's edge, a little under the far land's first ring

-- The loop: a square of half-side LOOP with corners rounded to CORNER.
local LOOP = Landscape.INNER + 435
local CORNER = 560
local WIGGLE = 70

-- The lake, on the east side, and the bridge across it along the loop (x = LOOP).
local LAKE_X, LAKE_Z, LAKE_A, LAKE_B = LOOP + 120, -650, 360, 600
Landscape.LAKE = { x = LAKE_X, z = LAKE_Z, a = LAKE_A, b = LAKE_B }
-- Gull Island, out in the lake east of the bridge (Bunker 9's boathouse: shared/Bunker): a low
-- grassy top r across, its sandy shore sloping down into the lake bed by out.
Landscape.ISLAND = { x = LAKE_X + 90, z = LAKE_Z - 230, r = 26, out = 58, top = -2 + 2.8 }
-- The shipwreck cove's beach on its east shore (Landscape.coveCut).
local COVE_X, COVE_Z = LOOP + 510, -650
Landscape.DECK = 9 -- the bridge's road top over the roads' start level
Landscape.BRIDGE = { x = LOOP, z0 = LAKE_Z - 640, z1 = LAKE_Z + 640 }
local RAMP = 170

-- The Farm Loop: a rounded square through the middle of the farmland.
local FARM_LOOP = Landscape.COUNTRY + 780
local FARM_CORNER = 900
local FARM_WIGGLE = 90
Landscape.FARM_LOOP = FARM_LOOP
-- Farmsteads: a level yard YARD_W along the road by YARD_D deep, its near side YARD_GAP from the
-- road's middle, one every FARM_EVERY studs along the Farm Loop (some spots left empty).
Landscape.YARD_W, Landscape.YARD_D, Landscape.YARD_GAP = 150, 120, 40
local FARM_EVERY = 560

-- Downtown Highvale: a few city blocks in the farmland's -x/-z corner, outside the Farm Loop and in
-- front of the far land's skyline. Streets on a grid (CITY_LINES each way, both x and z), two
-- avenues in from the Farm Loop's corner, the ground level at CITY_Y (the Farm Loop's top where the
-- avenues meet it). shared/Downtown puts the buildings on the blocks.
local CITY_LINES = { -5370, -5575, -5780, -5985, -6190 }
Landscape.CITY_LINES = CITY_LINES
Landscape.CITY_LO, Landscape.CITY_HI = -6190 - 40, -5370 + 40 -- the district's square, each way
local CITY_BLEND = 90

-- ---------------------------------------------------------------------------------------------
-- Noise (our own, so plain Luau and Roblox give the same land)

local function hash(ix: number, iz: number, seed: number): number
	local n = bit32.bxor(ix * 73856093 % 4294967296, iz * 19349663 % 4294967296, seed * 83492791 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Landscape.hash = hash

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Smooth value noise, 0..1.
local function vnoise(x: number, z: number, seed: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	local ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	local a, b = hash(ix, iz, seed), hash(ix + 1, iz, seed)
	local c, d = hash(ix, iz + 1, seed), hash(ix + 1, iz + 1, seed)
	return lerp(lerp(a, b, ux), lerp(c, d, ux), uz)
end

-- Layers of it, finer and fainter each time, 0..1.
local function fbm(x: number, z: number, seed: number, octaves: number): number
	local sum, amp, norm = 0, 0.5, 0
	for o = 1, octaves do
		sum += vnoise(x, z, seed + o * 17) * amp
		norm += amp
		amp *= 0.5
		x, z = x * 2.03 + 11.7, z * 2.03 - 5.3
	end
	return sum / norm
end

Landscape.fbm = fbm

-- Sharp ridges (mountains), 0..1.
local function ridge(x: number, z: number, seed: number, octaves: number): number
	local sum, amp, norm, weight = 0, 0.5, 0, 1
	for o = 1, octaves do
		local n = 1 - math.abs(vnoise(x, z, seed + o * 31) * 2 - 1)
		n = n * n * weight
		weight = math.clamp(n * 1.6, 0, 1)
		sum += n * amp
		norm += amp
		amp *= 0.5
		x, z = x * 2.11 - 7.1, z * 2.11 + 3.9
	end
	return sum / norm
end

-- ---------------------------------------------------------------------------------------------
-- Sides: how much of each side's look a point has (they blend round the corners).

local function sides(x: number, z: number): (number, number, number, number)
	local r = math.max(1, math.sqrt(x * x + z * z))
	local cx, cz = x / r, z / r
	local n, s = math.max(0, -cz), math.max(0, cz)
	local e, w = math.max(0, cx), math.max(0, -cx)
	n, s, e, w = n * n, s * s, e * e, w * w
	local sum = n + s + e + w
	return n / sum, e / sum, s / sum, w / sum
end

-- How far into the lake (x, z) is: under 1 is water, 1..1.6 its shore.
local function lakeQ(x: number, z: number): number
	local dx, dz = (x - LAKE_X) / LAKE_A, (z - LAKE_Z) / LAKE_B
	local q = dx * dx + dz * dz
	if q > 4 then
		return q
	end
	return q * (1 + 0.3 * (fbm(x / 220, z / 220, 40, 3) - 0.5))
end
Landscape.lakeQ = lakeQ

-- ---------------------------------------------------------------------------------------------
-- The roads: polylines of points { x, z, top } (top: the road's top there).

-- The loop's own height over ROAD0 at (x, z) on it.
local function loopRise(x: number, z: number): number
	local r = math.max(1, math.sqrt(x * x + z * z))
	local north, south = smooth(0.5, 0.8, -z / r), smooth(0.5, 0.8, z / r)
	local east, west = smooth(0.5, 0.8, x / r), smooth(0.5, 0.8, -x / r)
	local rise = 0
	-- The pass: one long climb to 95 studs and down again, centred west of the north road.
	local u = (x + 900) / 1700
	if math.abs(u) < 1 then
		rise += 95 * 0.5 * (1 + math.cos(math.pi * u)) * north
	end
	-- Up and down the forest's hills.
	rise += 14 * (1 + math.sin(x * 2 * math.pi / 1400)) * south
	rise += 10 * (1 + math.sin(z * 2 * math.pi / 1100 + 1)) * west
	-- Up onto the bridge.
	local off = math.abs(z - LAKE_Z) - (Landscape.BRIDGE.z1 - LAKE_Z)
	rise += Landscape.DECK * (1 - smooth(0, RAMP, off)) * east
	return rise
end

-- How far the loop wiggles out from its square at (x, z): not at all along the bridge.
local function wiggleAt(s: number, x: number, z: number): number
	local nearLake = 1 - smooth(Landscape.BRIDGE.z1 - LAKE_Z + RAMP, Landscape.BRIDGE.z1 - LAKE_Z + RAMP + 300, math.abs(z - LAKE_Z))
	local east = smooth(0.5, 0.8, x / math.max(1, math.sqrt(x * x + z * z)))
	return WIGGLE * math.sin(s * 2 * math.pi / 1650 + 0.7) * (1 - nearLake * east)
end

-- The farmland's big rolling hills (0..HILL tall), that the Farm Loop rides over; smaller rolls
-- on top of them are levelled under the road.
local HILL = 22
local function farmHills(x: number, z: number): number
	return HILL * smooth(0.22, 0.85, fbm(x / 1300, z / 1300, 95, 2))
end
local function farmRise(x: number, z: number): number
	return 2 + farmHills(x, z)
end
-- (A whole number of waves round the loop, so it meets itself where it starts.)
local FARM_PERIOD = (8 * (FARM_LOOP - FARM_CORNER) + 2 * math.pi * FARM_CORNER) / 16
local function farmWiggle(s: number, _x: number, _z: number): number
	return FARM_WIGGLE * math.sin(s * 2 * math.pi / FARM_PERIOD + 2.1)
end

local STEP = 10
local function buildLoop(LOOP: number, CORNER: number, wiggleAt: (number, number, number) -> number, rise: (number, number) -> number, base: number): { { number } }
	-- Walk the rounded square anticlockwise (seen from above with z down) from the middle of the
	-- east side, a point every STEP studs, then push each out by the wiggle.
	local pts: { { number } } = {}
	local straight = LOOP - CORNER
	local s = 0
	local function add(x: number, z: number, nx: number, nz: number)
		local w = wiggleAt(s, x, z)
		local px, pz = x + nx * w, z + nz * w
		table.insert(pts, { px, pz, base + rise(px, pz) })
	end
	-- Four sides, each a straight and then a quarter round the next corner.
	local dirs = { { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 0 } } -- along: +z, -x, -z, +x
	local outs = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } } -- the side's outward normal
	for k = 1, 4 do
		local d, o = dirs[k], outs[k]
		-- The straight: from -straight to +straight along d, at LOOP along o.
		local from = if k == 1 then 0 else -straight
		local to = straight
		local t = from
		while t < to do
			add(o[1] * LOOP + d[1] * t, o[2] * LOOP + d[2] * t, o[1], o[2])
			t += STEP
			s += STEP
		end
		-- The corner: round from normal o to the next side's normal.
		local o2 = outs[k % 4 + 1]
		local cx, cz = (o[1] + o2[1]) * straight, (o[2] + o2[2]) * straight
		local a0 = math.atan2(o[2], o[1])
		local a1 = math.atan2(o2[2], o2[1])
		if a1 < a0 then
			a1 += 2 * math.pi
		end
		local arc = (a1 - a0) * CORNER
		local steps = math.ceil(arc / STEP)
		for q = 0, steps - 1 do
			local a = a0 + (a1 - a0) * q / steps
			add(cx + math.cos(a) * CORNER, cz + math.sin(a) * CORNER, math.cos(a), math.sin(a))
			s += arc / steps
		end
		if k == 4 then
			-- Back along the east side's first half.
			local tt = -straight
			while tt < 0 do
				add(o2[1] * LOOP + dirs[1][1] * tt, o2[2] * LOOP + dirs[1][2] * tt, o2[1], o2[2])
				tt += STEP
				s += STEP
			end
		end
	end
	table.insert(pts, pts[1])
	return pts
end

-- The four roads in from the ring road: along the grid lines x = 2100 (north), z = 2100 (east),
-- x = -2100 (south), z = -2100 (west), from the ring road's kerb to the loop.
local JOINS: { { any } } = { { 2100, -1, "x" }, { 2100, 1, "z" }, { -2100, 1, "x" }, { -2100, -1, "z" } }

local function buildRoads(): ({ { { number } } }, { { number } })
	local loop = buildLoop(LOOP, CORNER, wiggleAt, loopRise, ROAD0)
	local farmLoop = buildLoop(FARM_LOOP, FARM_CORNER, farmWiggle, farmRise, 0)
	local roads = { loop }
	local gorges: { { { number } } } = {}
	for _, j in JOINS do
		local line, sign, axis = j[1], j[2], j[3]
		-- Where the loop crosses the line: the loop point closest to it on that side.
		local best, bestD = nil, math.huge
		for _, p in loop do
			local along, across = if axis == "x" then p[1] else p[2], if axis == "x" then p[2] else p[1]
			if across * sign > 0 then
				local d = math.abs(along - line)
				if d < bestD then
					best, bestD = p, d
				end
			end
		end
		assert(best, "the loop never crosses a join")
		local endAcross = if axis == "x" then best[2] else best[1]
		local startAcross = sign * (Landscape.INNER - 4)
		local length = math.abs(endAcross - startAcross)
		local n = math.ceil(length / STEP)
		local pts = {}
		for q = 0, n do
			local f = q / n
			local across = lerp(startAcross, endAcross, f)
			-- Level for a verge first, then an even climb to meet the loop.
			local top = lerp(ROAD0, best[3], smooth(0.12, 1, f))
			if axis == "x" then
				table.insert(pts, { line, across, top })
			else
				table.insert(pts, { across, line, top })
			end
		end
		-- Onto the loop's own middle.
		pts[#pts] = { best[1], best[2], best[3] }
		table.insert(roads, pts)
		-- And on out the far side, through a gorge in the mountains, to the Farm Loop: from the
		-- loop's middle, level a while, then easing down to the Farm Loop where it crosses the line.
		local far, farD = nil, math.huge
		for _, p in farmLoop do
			local along, across = if axis == "x" then p[1] else p[2], if axis == "x" then p[2] else p[1]
			if across * sign > 0 then
				local d = math.abs(along - line)
				if d < farD then
					far, farD = p, d
				end
			end
		end
		assert(far, "the Farm Loop never crosses a join")
		local farAcross = if axis == "x" then far[2] else far[1]
		local gl = math.abs(farAcross - endAcross)
		local gn = math.ceil(gl / STEP)
		local g = {}
		for q = 0, gn do
			local f = q / gn
			local across = lerp(endAcross, farAcross, f)
			local top = lerp(best[3], far[3], smooth(0.08, 0.95, f))
			-- Bend smoothly from the loop's point onto the line, and from the line onto the Farm
			-- Loop's point (both lie a wiggle off it).
			local off = lerp(if axis == "x" then best[1] else best[2], line, smooth(0, 0.15, f))
			off = lerp(off, if axis == "x" then far[1] else far[2], smooth(0.85, 1, f))
			if axis == "x" then
				table.insert(g, { off, across, top })
			else
				table.insert(g, { across, off, top })
			end
		end
		g[1] = { best[1], best[2], best[3] }
		g[#g] = { far[1], far[2], far[3] }
		table.insert(gorges, g)
	end
	table.insert(roads, farmLoop)
	for _, g in gorges do
		table.insert(roads, g)
	end
	return roads, farmLoop
end

local ROADS = buildRoads()
Landscape.ROADS = ROADS
-- Landscape.ROADS[2..5] are the roads in from the ring road; [6] the Farm Loop; [7..10] the gorges.
Landscape.FARM_ROAD = 6

-- ---------------------------------------------------------------------------------------------
-- Farmsteads along the Farm Loop: { x, z (the yard's middle), y (its level: the road's top), ax,
-- az (along the road), ox, oz (away from it), kind, seed }. The yard and a drive to it are levelled
-- into the fields; client/Farmland builds the farm on it (shared/FarmProps).

export type Farm = { x: number, z: number, y: number, ax: number, az: number, ox: number, oz: number, kind: string, seed: number }
local KINDS = { "barn", "dairy", "windmill", "orchard", "hay", "barn", "dairy", "hay" }

local function buildFarms(): { Farm }
	local road = ROADS[Landscape.FARM_ROAD]
	local farms: { Farm } = {}
	local gorgeEnds: { { number } } = {}
	for r = Landscape.FARM_ROAD + 1, #ROADS do
		local g = ROADS[r]
		table.insert(gorgeEnds, g[#g])
	end
	local s, nextAt, k = 0, FARM_EVERY / 2, 0
	for i = 2, #road - 1 do
		local a, b = road[i - 1], road[i + 1]
		s += math.sqrt((road[i][1] - a[1]) ^ 2 + (road[i][2] - a[2]) ^ 2)
		if s < nextAt then
			continue
		end
		nextAt += FARM_EVERY
		k += 1
		local p = road[i]
		local tx, tz = b[1] - a[1], b[2] - a[2]
		local tl = math.sqrt(tx * tx + tz * tz)
		tx, tz = tx / tl, tz / tl
		local nx, nz = tz, -tx
		if nx * p[1] + nz * p[2] < 0 then
			nx, nz = -nx, -nz
		end
		-- Clear of the gorge roads where they meet the loop, and some spots left as open fields.
		local near = false
		for _, e in gorgeEnds do
			if (e[1] - p[1]) ^ 2 + (e[2] - p[2]) ^ 2 < 320 * 320 then
				near = true
			end
		end
		-- And off downtown's corner.
		if p[1] < Landscape.CITY_HI + 400 and p[2] < Landscape.CITY_HI + 400 then
			near = true
		end
		if near or hash(k, 3, 81) < 0.12 then
			continue
		end
		local side = if hash(k, 4, 82) < 0.5 then 1 else -1
		local ox, oz = nx * side, nz * side
		-- Along the road, turned so (along, up, away) is a right-handed frame (a CFrame's X, Y, Z).
		local ax, az = oz, -ox
		local back = Landscape.YARD_GAP + Landscape.YARD_D / 2
		local kind = KINDS[1 + math.floor(hash(k, 5, 83) * #KINDS) % #KINDS]
		table.insert(farms, {
			x = p[1] + ox * back,
			z = p[2] + oz * back,
			y = p[3],
			ax = ax,
			az = az,
			ox = ox,
			oz = oz,
			kind = kind,
			seed = k,
		})
		-- Level the road past the farm's gate to the yard: flat RUN either way, easing back over EASE.
		local RUN, EASE = 130, 120
		-- (Round the loop's start: its last point is its first.)
		local n = #road - 1
		for dj = -(RUN + EASE) // STEP, (RUN + EASE) // STEP do
			local q = road[(i - 1 + dj) % n + 1]
			local w = 1 - smooth(RUN, RUN + EASE, math.abs(dj) * STEP)
			q[3] = lerp(q[3], p[3], w)
		end
	end
	return farms
end
local FARMS = buildFarms()
Landscape.FARMS = FARMS

-- Downtown's streets: the grid, at CITY_Y, then an avenue from each of the two inner lines out to
-- the Farm Loop, easing from its top there down to CITY_Y.
local CITY_Y = 0
do
	local loop = ROADS[Landscape.FARM_ROAD]
	local inner = CITY_LINES[1]
	local function meet(axis: string): { number }
		-- Where the loop crosses the line (x or z = inner) on the city's side.
		local best, bestD = loop[1], math.huge
		for _, q in loop do
			local along, across = if axis == "x" then q[1] else q[2], if axis == "x" then q[2] else q[1]
			if across < 0 and math.abs(along - inner) < bestD then
				best, bestD = q, math.abs(along - inner)
			end
		end
		return best
	end
	local mx, mz = meet("x"), meet("z")
	CITY_Y = (mx[3] + mz[3]) / 2
	Landscape.CITY_Y = CITY_Y
	local lo, hi = CITY_LINES[#CITY_LINES], CITY_LINES[1]
	Landscape.CITY_STREET = #ROADS + 1
	for _, line in CITY_LINES do
		local a, b = {}, {}
		local s = lo
		while s <= hi + 0.01 do
			table.insert(a, { line, s, CITY_Y })
			table.insert(b, { s, line, CITY_Y })
			s += STEP * 2
		end
		table.insert(ROADS, a)
		table.insert(ROADS, b)
	end
	-- The avenues: along x = inner from the grid's edge up to the loop, and along z = inner.
	for _, axis in { "x", "z" } do
		local q = if axis == "x" then mx else mz
		local from = hi
		local to = if axis == "x" then q[2] else q[1]
		local n = math.ceil(math.abs(to - from) / STEP)
		local pts = {}
		for k = 0, n do
			local f = k / n
			local s = lerp(from, to, f)
			local top = lerp(CITY_Y, q[3], smooth(0.1, 1, f))
			local off = lerp(inner, if axis == "x" then q[1] else q[2], smooth(0.8, 1, f))
			if axis == "x" then
				table.insert(pts, { off, s, top })
			else
				table.insert(pts, { s, off, top })
			end
		end
		pts[#pts] = { q[1], q[2], q[3] }
		table.insert(ROADS, pts)
	end
end
-- Landscape.ROADS[CITY_STREET ..] are downtown's streets (x and z lines in turn), then its two avenues.

-- ---------------------------------------------------------------------------------------------
-- The Old Velora Road (Kegan, 2026-12-18: "a secret road to meridian at the corner facing the
-- city", for players who drive toward the towers): a forgotten road out of the ring road's -x/-z
-- corner, straight on from the crossroads there, across the Country Loop, up into the mountains
-- and through them in the Hollow Peak Tunnel, then down across the fields to the Farm Loop's corner
-- in front of Downtown Highvale (the highway to Velora starts there). No sign or map pin: only a
-- rumour (shared/Places.RUMOURS), its knocked-over barriers and the notch it cuts in the hills.
-- shared/OldRoad dresses it (portals, the tunnel's lining and lamps, barriers, poles, rails);
-- server/Landscape builds those and carves the tunnel's bore out of the mountain's Terrain.
--
-- It isn't one of ROADS (nothing else drives or signs it), but it is one of the roads the land is
-- levelled to and kept clear round (Landscape.road gives kind OLD for it): through the tunnel's
-- stretch the mountain stands as it is, and close to each portal its cutting is a steep rock cut.
Landscape.OLD = 1 -- Landscape.road's kind for the Old Velora Road (0: every other road)
Landscape.OLD_HALF = 10.5 -- its asphalt's half width (crumbling at the edges), then gravel
Landscape.OLD_GRAVEL = 15
local R2 = math.sqrt(0.5)
-- The tunnel: straight along the -x/-z diagonal from the west portal (on the ring road's side) to
-- the east one, its road top falling gently from TOP0 to TOP1. In its frame, s runs along it from
-- the west portal's face, c across it (+c to the right looking along it: the world's (-1, 0, 1)
-- diagonal), so a point is (x, z) = W + s * (-R2, -R2) + c * (-R2, R2).
local TUN_W, TUN_E = 4165, 4568 -- the portals' faces, as a distance m out along the diagonal
Landscape.TUNNEL = {
	x0 = -TUN_W, z0 = -TUN_W, -- the west portal's face, middle of the road
	x1 = -TUN_E, z1 = -TUN_E,
	ax = -R2, az = -R2, -- along it
	cx = -R2, cz = R2, -- across it (to the right, going along)
	len = (TUN_E - TUN_W) * math.sqrt(2),
	top0 = 28, top1 = 24, -- its road's top at each portal
	HALF = 15, -- from its middle to the lining's walls (road 12 a side, walkways 3)
	ROAD = 12, -- the road (deck) a side
	WALL = 13, -- the walls' height over the road, where the arch's haunches start
	CROWN = 20, -- the crown's underside over the road
	BORE = 19, -- how far the Terrain is carved away each side of its middle
	ROOF = 24, -- ... and up to this far over the road
}
local TUN = Landscape.TUNNEL
-- (s, c) of (x, z) in the tunnel's frame.
function Landscape.tunnelFrame(x: number, z: number): (number, number)
	local dx, dz = x - TUN.x0, z - TUN.z0
	return dx * TUN.ax + dz * TUN.az, dx * TUN.cx + dz * TUN.cz
end
-- The world (x, z) of (s, c).
function Landscape.tunnelPoint(s: number, c: number): (number, number)
	return TUN.x0 + s * TUN.ax + c * TUN.cx, TUN.z0 + s * TUN.az + c * TUN.cz
end
-- The tunnel road's top at s along it.
function Landscape.tunnelTop(s: number): number
	return lerp(TUN.top0, TUN.top1, math.clamp(s / TUN.len, 0, 1))
end
-- Where the Terrain is carved for the tunnel at (x, z): the road's top there (the bore's floor) and
-- the bore's roof, or nil outside it.
function Landscape.bore(x: number, z: number): (number?, number?)
	local s, c = Landscape.tunnelFrame(x, z)
	if s < -1 or s > TUN.len + 1 or math.abs(c) > TUN.BORE then
		return nil, nil
	end
	local top = Landscape.tunnelTop(s)
	return top, top + TUN.ROOF
end
-- Whether (x, y, z) is inside the tunnel (y: feet or a car's middle, anywhere from under its road
-- to its roof), margin studs further along at each end.
function Landscape.inTunnel(x: number, y: number, z: number, margin: number?): boolean
	local s, c = Landscape.tunnelFrame(x, z)
	local m = margin or 0
	if s < -m or s > TUN.len + m or math.abs(c) > TUN.BORE then
		return false
	end
	local top = Landscape.tunnelTop(s)
	return y > top - 8 and y < top + TUN.ROOF + 2
end
-- Whether (x, z) is over the tunnel's stretch of mountain (from PORTAL_IN inside each portal's face,
-- and well to either side): the land there isn't levelled to the road running under it. (The
-- portals' headwalls reach further in than PORTAL_IN, hiding the rock's raw edge: shared/OldRoad.)
local CORRIDOR = 320
Landscape.PORTAL_IN = 3
local function overTunnel(x: number, z: number): boolean
	local s, c = Landscape.tunnelFrame(x, z)
	return s > Landscape.PORTAL_IN and s < TUN.len - Landscape.PORTAL_IN and math.abs(c) < CORRIDOR
end
Landscape.overTunnel = overTunnel
-- How far (x, z) is from the nearer portal, out along the road (0 at or past a face).
local function fromPortal(x: number, z: number): number
	local s = Landscape.tunnelFrame(x, z)
	return if s < 0 then -s elseif s > TUN.len then s - TUN.len else 0
end

-- The road itself: { x, z, top } every STEP studs or so, from the ring road's crossroads to the Farm
-- Loop's corner (the tunnel's stretch included, its top the tunnel's road).
do
	-- The way it goes: control points for a Catmull-Rom curve. Straight on (-z) out of the
	-- crossroads at (-3500, -3500), easing round onto the diagonal, across the Country Loop, straight
	-- into the west portal; out of the east one, a lazy S across the fields onto the Farm Loop's
	-- corner, square to it.
	local farmLoop = ROADS[Landscape.FARM_ROAD]
	local fend, fendD = farmLoop[1], math.huge
	for _, q in farmLoop do
		local d = math.abs(q[1] - q[2]) + math.abs(q[1] + 5271)
		if q[1] < 0 and q[2] < 0 and d < fendD then
			fend, fendD = q, d
		end
	end
	local START = Landscape.INNER - 4
	local CTRL = {
		{ -3500, -START + 60 },
		{ -3500, -START },
		{ -3500, -3600 },
		{ -3528, -3690 },
		{ -3610, -3790 },
		{ -3760, -3880 },
		{ -3920, -3965 },
		{ -4040, -4040 },
		{ -TUN_W, -TUN_W },
		{ -TUN_E, -TUN_E },
		{ -4690, -4690 },
		{ -4830, -4800 },
		{ -4990, -4975 },
		{ -5140, -5140 },
		{ fend[1], fend[2] },
		{ fend[1] - 60, fend[2] - 60 },
	}
	local pts: { { number } } = {}
	for i = 2, #CTRL - 2 do
		local p0, p1, p2, p3 = CTRL[i - 1], CTRL[i], CTRL[i + 1], CTRL[i + 2]
		local seg = math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
		local n = math.max(1, math.ceil(seg / STEP))
		-- (The tunnel's stretch is straight: no curve to it.)
		local straight = p1[1] == -TUN_W and p2[1] == -TUN_E
		for k = 0, n - 1 do
			local t = k / n
			local x, z
			if straight then
				x, z = lerp(p1[1], p2[1], t), lerp(p1[2], p2[2], t)
			else
				local t2, t3 = t * t, t * t * t
				local function cr(a: number, b: number, c: number, d: number): number
					return 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
				end
				x, z = cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2])
			end
			table.insert(pts, { x, z, 0 })
		end
	end
	table.insert(pts, { fend[1], fend[2], fend[3] })
	-- Its length so far at each point, and where it crosses the Country Loop.
	local along = { 0 }
	for i = 2, #pts do
		along[i] = along[i - 1] + math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
	end
	local cross, crossTop, crossD = 0, ROAD0, math.huge
	for i, p in pts do
		for _, q in ROADS[1] do
			local d = (q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2
			if d < crossD then
				cross, crossTop, crossD = along[i], q[3], d
			end
		end
	end
	local sW, sE = 0, 0
	for i, p in pts do
		if math.abs(p[1] + TUN_W) < 0.01 and math.abs(p[2] + TUN_W) < 0.01 then
			sW = along[i]
		end
		if math.abs(p[1] + TUN_E) < 0.01 and math.abs(p[2] + TUN_E) < 0.01 then
			sE = along[i]
		end
	end
	-- Its top: level out of the crossroads to the Country Loop, an even climb to the west portal,
	-- the tunnel's own fall through the mountain, then easing down to the Farm Loop's top.
	local STATIONS = { { 0, ROAD0 }, { cross, crossTop }, { sW, TUN.top0 }, { sE, TUN.top1 }, { along[#along], fend[3] } }
	for i, p in pts do
		local s = along[i]
		for k = 1, #STATIONS - 1 do
			local a, b = STATIONS[k], STATIONS[k + 1]
			if s >= a[1] - 1e-6 and s <= b[1] + 1e-6 then
				local f = if b[1] > a[1] then (s - a[1]) / (b[1] - a[1]) else 0
				-- (Straight through the tunnel; elsewhere eased, so it's level at each station.)
				f = if k == 3 then f else (1 - math.cos(math.pi * f)) / 2
				p[3] = lerp(a[2], b[2], f)
				break
			end
		end
	end
	Landscape.OLD_ROAD = pts
	Landscape.OLD_CROSS = cross -- how far along it crosses the Country Loop
end

-- The Sundown Gap (2026-12-25, Kegan: the desert "beyond the farms opposite to meridian"): a road
-- out of the Farm Loop's +x/+z corner, straight on along the diagonal, through a canyon it cuts in
-- the rim (the rim stands back from every road, Landscape.sample: wider here, a canyon), out past
-- the world's corner into the Sundown Badlands (shared/Desert), and on to Cactus Junction. Through
-- the rim it swings in a lazy S, so the desert opens up only at the canyon's mouth. Past the world's
-- edge shared/Desert levels its own ground to it (Landscape.road finds it out there too).
Landscape.SUNDOWN = 2 -- Landscape.road's kind for the Sundown Gap road
Landscape.SUNDOWN_CANYON = 42 -- the canyon's floor reaches this far each side of the road's middle
local SUNDOWN_TOP = 5 -- the road's top out in the desert (shared/Desert.JUNCTION_Y)
Landscape.SUNDOWN_END = 9700 -- it ends this far out along the diagonal (v, shared/Desert's frame)
do
	local farmLoop = ROADS[Landscape.FARM_ROAD]
	local fend, fendD = farmLoop[1], math.huge
	for _, q in farmLoop do
		local d = math.abs(q[1] - q[2]) + math.abs(q[1] - 5271)
		if q[1] > 0 and q[2] > 0 and d < fendD then
			fend, fendD = q, d
		end
	end
	-- m: how far out along the diagonal (x = z = m on it); c: across it, toward +x/-z.
	local m0 = fend[1]
	local m1 = Landscape.SUNDOWN_END * R2
	local S0, S1 = 5560, Landscape.REACH -- the S: one full swing, back on the diagonal at the corner
	local pts: { { number } } = {}
	local n = math.ceil((m1 - m0) * math.sqrt(2) / STEP)
	for k = 0, n do
		local m = lerp(m0, m1, k / n)
		local c = 0
		if m > S0 and m < S1 then
			local t = (m - S0) / (S1 - S0)
			-- (Eased in and out, so it leaves and rejoins the diagonal without a kink.)
			c = 58 * math.sin(2 * math.pi * t) * math.sin(math.pi * t)
		end
		table.insert(pts, { m + c * R2, m - c * R2, 0 })
	end
	pts[1] = { fend[1], fend[2], fend[3] }
	-- Its top: the Farm Loop's, easing down to the desert's level by the canyon's mouth.
	local mA, mB = 5700, 6450
	for _, p in pts do
		local m = (p[1] + p[2]) / 2
		local f = math.clamp((m - mA) / (mB - mA), 0, 1)
		local lead = lerp(fend[3], 12, math.clamp((m - m0) / (mA - m0), 0, 1))
		p[3] = lerp(lead, SUNDOWN_TOP, (1 - math.cos(math.pi * f)) / 2)
	end
	Landscape.SUNDOWN_ROAD = pts
end
-- The Sundown Badlands' own roads (shared/Desert; desert step 2), out of Cactus Junction across the
-- open desert, in the desert's frame (u across the +x/+z diagonal, v out along it; driving out, -u
-- is on your right). Each a Catmull-Rom curve through its points (the first and last only steer
-- it), a point every STEP studs, its top level with the town's.
Landscape.DESERT = 3 -- Landscape.road's kind for them
local DESERT_TOP = SUNDOWN_TOP
Landscape.DESERT_WAYS = {
	-- The Gulch Road: on south out of town, past the fork, west by Gulch City to Rattlesnake Canyon.
	gulch = { { 0, 9600 }, { 0, 9700 }, { 0, 9900 }, { 40, 10100 }, { 240, 10330 }, { 460, 10500 }, { 700, 10580 }, { 1000, 10610 }, { 1400, 10620 }, { 1560, 10600 }, { 1660, 10590 } },
	-- The Hoodoo Road: off the Gulch Road at the fork, south over the Coyote gorge to Hoodoo Valley.
	hoodoo = { { 200, 10250 }, { 240, 10330 }, { 230, 10600 }, { 150, 10850 }, { 90, 11000 }, { 80, 11150 }, { 140, 11290 }, { 160, 11370 } },
	-- The Salt Road: east out of town, along the Bonewhite Salt Flats' edge, on to Bone Ridge.
	salt = { { 40, 9890 }, { 0, 9890 }, { -200, 9875 }, { -440, 9930 }, { -560, 10080 }, { -580, 10230 }, { -560, 10500 }, { -600, 10750 }, { -800, 10930 }, { -1050, 11070 }, { -1240, 11180 }, { -1300, 11220 } },
	-- The Mesa Road: west out of town toward the Redrock Mesas (Rally HQ at its end, step 3).
	mesa = { { -40, 9890 }, { 0, 9890 }, { 200, 9900 }, { 420, 9930 }, { 540, 9990 }, { 600, 10030 } },
}
Landscape.DESERT_ROADS = {} :: { [string]: { { number } } }
for name, ctrl in Landscape.DESERT_WAYS do
	local pts: { { number } } = {}
	for i = 2, #ctrl - 2 do
		local p0, p1, p2, p3 = ctrl[i - 1], ctrl[i], ctrl[i + 1], ctrl[i + 2]
		local seg = math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
		local n = math.max(1, math.ceil(seg / STEP))
		for k = 0, (if i == #ctrl - 2 then n else n - 1) do
			local t = k / n
			local t2, t3 = t * t, t * t * t
			local function cr(a: number, b: number, c: number, d: number): number
				return 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
			end
			local u, v = cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2])
			table.insert(pts, { (v + u) * R2, (v - u) * R2, DESERT_TOP })
		end
	end
	Landscape.DESERT_ROADS[name] = pts
end
-- Whitepine Pass (2026-12-26, Kegan: a snowy mountain resort): a road out of the Farm Loop's +x/-z
-- corner, out along that diagonal through a gorge it cuts in the rim (as the Sundown Gap does by the
-- other corner, a lazy S through the cliffs), past the world's corner into Snowcrest Peaks
-- (shared/Snowcrest), then climbing in hairpins to Alpenglow Village. Its frame is shared/Snowcrest's:
-- v out along the diagonal, u across it (toward +x/+z):
--   v = (x - z) / sqrt 2,  u = (x + z) / sqrt 2.
Landscape.WHITEPINE = 4 -- Landscape.road's kind for Whitepine Pass
Landscape.SNOWCREST = 5 -- ... and for Snowcrest Peaks' own roads (the village road down to the lake)
Landscape.WHITEPINE_GORGE = 42 -- the gorge's floor reaches this far each side of the road's middle
Landscape.SNOW_Y = 70 -- Alpenglow Village's level (shared/Snowcrest.VILLAGE.y): the road's top there
-- Where it ends: the village's crossroads (by the welcome arch), in the resort's frame.
Landscape.WHITEPINE_END = { u = -200, v = 9890 }
local function snowWorld(u: number, v: number): (number, number)
	return (v + u) * R2, (u - v) * R2
end
Landscape.snowWorld = snowWorld
-- A Catmull-Rom curve through ctrl ({ u, v } in the resort's frame; the first and last only steer
-- it), a point every STEP studs, as world { x, z, 0 }.
local function snowCurve(ctrl: { { number } }): { { number } }
	local pts: { { number } } = {}
	for i = 2, #ctrl - 2 do
		local p0, p1, p2, p3 = ctrl[i - 1], ctrl[i], ctrl[i + 1], ctrl[i + 2]
		local seg = math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
		local n = math.max(1, math.ceil(seg / STEP))
		for k = 0, (if i == #ctrl - 2 then n else n - 1) do
			local t = k / n
			local t2, t3 = t * t, t * t * t
			local function cr(a: number, b: number, c: number, d: number): number
				return 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
			end
			local x, z = snowWorld(cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2]))
			table.insert(pts, { x, z, 0 })
		end
	end
	return pts
end
-- Its tops along pts by distance: level at each station { along, top }, eased between.
local function stationTops(pts: { { number } }, stations: { { number } })
	local along = 0
	for i, p in pts do
		if i > 1 then
			along += math.sqrt((p[1] - pts[i - 1][1]) ^ 2 + (p[2] - pts[i - 1][2]) ^ 2)
		end
		for k = 1, #stations - 1 do
			local a, b = stations[k], stations[k + 1]
			if along <= b[1] or k == #stations - 1 then
				local f = math.clamp((along - a[1]) / (b[1] - a[1]), 0, 1)
				p[3] = lerp(a[2], b[2], (1 - math.cos(math.pi * f)) / 2)
				break
			end
		end
	end
	return along
end
do
	local farmLoop = ROADS[Landscape.FARM_ROAD]
	local fend, fendD = farmLoop[1], math.huge
	for _, q in farmLoop do
		local d = math.abs(q[1] + q[2]) + math.abs(q[1] - 5271)
		if q[1] > 0 and q[2] < 0 and d < fendD then
			fend, fendD = q, d
		end
	end
	-- Through the rim: out along the diagonal (v), swinging across it (u) in one S.
	local v0 = (fend[1] - fend[2]) * R2
	local CORNER_V = Landscape.REACH / R2
	local S0 = 5560 / R2
	local pts: { { number } } = {}
	local n = math.ceil((CORNER_V - v0) / STEP)
	for k = 0, n - 1 do
		local v = lerp(v0, CORNER_V, k / n)
		local u = 0
		if v > S0 then
			local t = (v - S0) / (CORNER_V - S0)
			u = -58 * math.sin(2 * math.pi * t) * math.sin(math.pi * t)
		end
		local x, z = snowWorld(u, v)
		table.insert(pts, { x, z, 0 })
	end
	pts[1] = { fend[1], fend[2], fend[3] }
	-- Past the world's corner: on through the neck between the peaks, then up the hairpins out of
	-- the lower valley to the village's crossroads.
	local E = Landscape.WHITEPINE_END
	local onward = snowCurve({
		{ 0, CORNER_V - 110 },
		{ 0, CORNER_V },
		{ 0, 9060 },
		{ 0, 9200 },
		{ -40, 9320 },
		{ -190, 9380 },
		{ -350, 9410 },
		{ -430, 9470 },
		{ -360, 9540 },
		{ -150, 9570 },
		{ 10, 9620 },
		{ 25, 9705 },
		{ -80, 9775 },
		{ -185, 9830 },
		{ E.u, E.v },
		{ E.u, E.v + 100 },
	})
	local gorgeLen = 0
	for i = 2, #pts do
		gorgeLen += math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
	end
	for _, p in onward do
		table.insert(pts, p)
	end
	gorgeLen += math.sqrt((onward[1][1] - pts[#pts - #onward][1]) ^ 2 + (onward[1][2] - pts[#pts - #onward][2]) ^ 2)
	-- Its top: level off the Farm Loop, a steady climb through the gorge, then on up the hairpins.
	local total = 0
	for i = 2, #pts do
		total += math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
	end
	stationTops(pts, { { 0, fend[3] }, { 120, fend[3] }, { gorgeLen, 34 }, { total - 150, Landscape.SNOW_Y }, { total + 1, Landscape.SNOW_Y } })
	Landscape.WHITEPINE_ROAD = pts
end
-- Snowcrest Peaks' own roads, in the resort's frame (first and last points only steer): the village
-- road east past the plaza, the car park and Peak Fuel, down to Lake Glassmere's shore.
Landscape.SNOW_WAYS = {
	lake = { { -260, 9850 }, { -200, 9890 }, { -120, 9940 }, { 0, 9952 }, { 240, 9950 }, { 430, 9930 }, { 590, 9905 }, { 680, 9890 } },
	-- The Lodge Road, from the crossroads up past the village's west side to Hollowmere Lodge.
	lodge = { { -190, 9790 }, { -215, 9885 }, { -290, 9950 }, { -385, 10080 }, { -375, 10230 }, { -420, 10400 }, { -520, 10530 }, { -505, 10660 }, { -460, 10755 }, { -460, 10850 }, { -460, 10950 } },
	-- The Steamvale Road, off the pass's first hairpin west to the hot springs.
	steamvale = { { -330, 9390 }, { -428, 9462 }, { -560, 9540 }, { -720, 9630 }, { -900, 9700 }, { -1040, 9745 }, { -1120, 9762 }, { -1185, 9766 }, { -1290, 9770 } },
}
-- ... and their tops: { share of the way along, height }, eased between. (The lake road's are set
-- below, level through the village.)
local SNOW_TOPS: { [string]: { { number } } } = {
	lodge = { { 0, Landscape.SNOW_Y }, { 0.4, Landscape.SNOW_Y }, { 0.88, 150.4 }, { 1, 150.4 } },
	steamvale = { { 0, 53.4 }, { 0.12, 56 }, { 0.92, 94.4 }, { 1, 94.4 } },
}
Landscape.SNOW_LAKE_Y = 66 -- Lake Glassmere's ice (shared/Snowcrest.LAKE.y)
Landscape.SNOW_ROADS = {} :: { [string]: { { number } } }
for name, ctrl in Landscape.SNOW_WAYS :: { [string]: { { number } } } do
	local pts = snowCurve(ctrl)
	local len = 0
	for i = 2, #pts do
		len += math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
	end
	-- (Level through the village, easing down to the ice at the shore.)
	if SNOW_TOPS[name] then
		local st = {}
		for _, s in SNOW_TOPS[name] do
			table.insert(st, { s[1] * len, s[2] })
		end
		stationTops(pts, st)
	else
		stationTops(pts, { { 0, Landscape.SNOW_Y }, { 560, Landscape.SNOW_Y }, { len, Landscape.SNOW_LAKE_Y + 0.4 }, { len + 1, Landscape.SNOW_LAKE_Y + 0.4 } })
	end
	Landscape.SNOW_ROADS[name] = pts
end
-- How far along the edges (x, z) is from the +x/-z corner.
function Landscape.whitepineAlong(x: number, z: number): number
	return math.max(Landscape.REACH - x, Landscape.REACH + z)
end
-- How far along the edges (x, z) is from the +x/+z corner (as cornerAlong, from the other corner).
function Landscape.sundownAlong(x: number, z: number): number
	return math.max(Landscape.REACH - x, Landscape.REACH - z)
end

-- How far (x, z) is outside downtown's square (0 inside).
function Landscape.cityDistance(x: number, z: number): number
	local dx = math.max(0, Landscape.CITY_LO - x, x - Landscape.CITY_HI)
	local dz = math.max(0, Landscape.CITY_LO - z, z - Landscape.CITY_HI)
	return math.sqrt(dx * dx + dz * dz)
end


-- Segments bucketed by 100-stud cell, so the nearest road is found quickly.
local CELL = 100
local buckets: { [number]: { { number } } } = {}
local function key(cx: number, cz: number): number
	return (cx + 1000) * 4096 + (cz + 1000)
end
local mixed: { [number]: boolean } = {} -- the cells that more than one road reaches
local roadCount = 0
local function bucket(road: { { number } }, kind: number)
	roadCount += 1
	for i = 1, #road - 1 do
		local a, b = road[i], road[i + 1]
		local seg = { a[1], a[2], a[3], b[1], b[2], b[3], kind, roadCount }
		local reachOut = BED + 260 -- the widest a road's embankment blends out
		local x0, x1 = math.floor((math.min(a[1], b[1]) - reachOut) / CELL), math.floor((math.max(a[1], b[1]) + reachOut) / CELL)
		local z0, z1 = math.floor((math.min(a[2], b[2]) - reachOut) / CELL), math.floor((math.max(a[2], b[2]) + reachOut) / CELL)
		for cx = x0, x1 do
			for cz = z0, z1 do
				local k = key(cx, cz)
				local list = buckets[k]
				if not list then
					list = {}
					buckets[k] = list
				elseif list[1][8] ~= roadCount then
					mixed[k] = true
				end
				table.insert(list, seg)
			end
		end
	end
end
for _, road in ROADS do
	bucket(road, 0)
end
bucket(Landscape.OLD_ROAD, Landscape.OLD)
bucket(Landscape.SUNDOWN_ROAD, Landscape.SUNDOWN)
for _, road in Landscape.DESERT_ROADS do
	bucket(road, Landscape.DESERT)
end
bucket(Landscape.WHITEPINE_ROAD, Landscape.WHITEPINE)
for _, road in Landscape.SNOW_ROADS do
	bucket(road, Landscape.SNOWCREST)
end

-- The nearest road to (x, z): how far its middle is, its top there (or huge, nil far away), and
-- which kind of road (Landscape.OLD for the Old Velora Road, Landscape.SUNDOWN for the Sundown
-- Gap road, else 0).
-- Where two roads meet, each has its own slope, so a few studs off the junction their tops differ:
-- taking just the nearest one's left a ledge up to 1.7 studs high right across the asphalt (Kegan,
-- 2026-12-28: "Polish cross POI roads ... for blockages or bugs"). There the top eases from the one
-- road's to the other's over JOIN_EASE studs instead.
local JOIN_EASE = 26
local JOIN_NEAR = BED + 40 -- (the easing fades out from BED + 8 to here: past it there's no road bed to ease)
local joinD: { [number]: number } = {} -- (each other road's distance and top, kept between calls)
local joinTop: { [number]: number } = {}
function Landscape.road(x: number, z: number): (number, number?, number)
	local cell = key(math.floor(x / CELL), math.floor(z / CELL))
	local list = buckets[cell]
	if not list then
		return math.huge, nil, 0
	end
	local bestD, bestTop, bestKind, bestRoad = math.huge, nil :: number?, 0, 0
	-- (Over the Hollow Peak Tunnel its road is under the mountain, not on it.)
	local over: boolean? = nil
	for _, s in list do
		if s[7] == Landscape.OLD then
			if over == nil then
				over = overTunnel(x, z)
			end
			if over then
				continue
			end
		end
		local dx, dz = s[4] - s[1], s[5] - s[2]
		local len2 = dx * dx + dz * dz
		local t = if len2 > 0 then math.clamp(((x - s[1]) * dx + (z - s[2]) * dz) / len2, 0, 1) else 0
		local px, pz = s[1] + dx * t - x, s[2] + dz * t - z
		local d = math.sqrt(px * px + pz * pz)
		if d < bestD then
			bestD, bestTop, bestKind, bestRoad = d, s[3] + (s[6] - s[3]) * t, s[7], s[8]
		end
	end
	if mixed[cell] and bestTop and bestD < JOIN_NEAR then
		table.clear(joinD)
		local reach = bestD + JOIN_EASE
		for _, s in list do
			local id = s[8]
			if id == bestRoad or (s[7] == Landscape.OLD and over) then
				continue
			end
			local dx, dz = s[4] - s[1], s[5] - s[2]
			local len2 = dx * dx + dz * dz
			local t = if len2 > 0 then math.clamp(((x - s[1]) * dx + (z - s[2]) * dz) / len2, 0, 1) else 0
			local px, pz = s[1] + dx * t - x, s[2] + dz * t - z
			local d = math.sqrt(px * px + pz * pz)
			if d < reach and d < (joinD[id] or math.huge) then
				joinD[id], joinTop[id] = d, s[3] + (s[6] - s[3]) * t
			end
		end
		local sum, weight = bestTop, 1
		local fade = 1 - smooth(BED + 8, JOIN_NEAR, bestD)
		for id, d in joinD do
			local w = (1 - (d - bestD) / JOIN_EASE) ^ 2 * fade
			sum += joinTop[id] * w
			weight += w
		end
		bestTop = sum / weight
	end
	return bestD, bestTop, bestKind
end

-- Whether (x, z) is under the bridge (the loop's stretch over the lake, and the land just round
-- it), where the ground isn't levelled to the road.
function Landscape.underBridge(x: number, z: number): boolean
	local b = Landscape.BRIDGE
	return math.abs(x - b.x) < BED + 30 and z > b.z0 and z < b.z1
end

-- ---------------------------------------------------------------------------------------------
-- The ground

-- Whether (x, z) is in the band at all (past the ring road's kerb, inside the world's edge).
-- Whether feet at (x, y, z) in the shared world have dropped through its ground (client/LandCatch
-- stands them back up): out in the land, more than 6 studs under the ground here (the lake's ground
-- is its bed; under the bridge is left alone); inside the ring road, well under the world's base
-- parts (top -6). Far off (race venues, the arcade, shop scenes) never. Also gives the ground's
-- height out in the land.
function Landscape.fallen(x: number, y: number, z: number): (boolean, number?)
	local m = math.max(math.abs(x), math.abs(z))
	if m > Landscape.REACH + 200 then
		return false, nil
	end
	if m >= Landscape.INNER and m <= Landscape.REACH then
		if Landscape.underBridge(x, z) or Landscape.inTunnel(x, y, z, 2) then
			return false, nil
		end
		local g = Landscape.sample(x, z).h
		-- Next to the ring road the world's base (top -6, server/World) reaches 60 studs under the
		-- land: a car that drops through land that hasn't loaded lands on it, under the ground but
		-- not 6 studs under, and would drive about under the world. Nothing to drive on lies that
		-- deep there (the verge is level with the kerb), so 3.5 under is a fall.
		local deep = if m < Landscape.INNER + Landscape.BASE_STRIP then 3.5 else 6
		return y < g - deep, g
	end
	return m < Landscape.INNER and y < -22 and y > -400, nil
end

function Landscape.inside(x: number, z: number): boolean
	local m = math.max(math.abs(x), math.abs(z))
	return m >= Landscape.INNER and m <= Landscape.REACH
end

-- The land's own shape at (x, z), before the roads level it.
-- The farmland's bigger hills: knolls and long rises between the roads, never on one (the roads
-- ride only the gentle farmHills), 0..1 (times KNOLL studs). Woods and rocks gather
-- on them (shared/FarmProps).
local KNOLL = 62
-- (road: how far (x, z) is from the nearest road's middle, if already known.)
function Landscape.knoll(x: number, z: number, road: number?): number
	local m = math.max(math.abs(x), math.abs(z))
	local tf = m - Landscape.COUNTRY
	if tf <= 0 or tf >= FARM_W then
		return 0
	end
	local bump = smooth(0.38, 0.85, fbm(x / 520, z / 520, 97, 3))
	if bump <= 0 then
		return 0
	end
	-- Off every road (the Farm Loop, the gorge roads, downtown's avenues), and off downtown.
	local away = smooth(60, 240, Landscape.cityDistance(x, z))
	if away <= 0 then
		return 0
	end
	away *= smooth(60, 260, road or (Landscape.road(x, z)))
	return away * bump * (0.75 + 0.25 * fbm(x / 140, z / 140, 98, 2))
end
Landscape.KNOLL = KNOLL


-- ---------------------------------------------------------------------------------------------
-- The Rim: a wall of mountains right round the world's edge, the natural end of the world. Past
-- a scree slope rises a sheer cliff (CLIFF_RUN studs from foot to top: far too steep to climb or
-- drive), and behind it a massif of peaks; behind those it falls back to the edge, where the far
-- land carries on. A hidden wall stands at the cliff's foot (Landscape.rimWall), so the climb
-- ends where the rock turns sheer whatever anyone tries.
--
-- By the -x/-z corner (Downtown Highvale and the highway out to Velora City) the rim narrows to
-- a cliff hugging the edge behind Highvale's outer street, and stops beside the highway's corridor;
-- there Velora's outskirts (shared/MetroEdge) rise into cliffs of their own just past the edge,
-- meeting the rim's height at the edge, so the two read as one range.

Landscape.RIM = 650 -- the farthest in from the edge the rim's foot reaches
Landscape.CLIFF_RUN = 42 -- the cliff's run, foot to top
local RIM_ROUND = 900 -- its corners are rounded this much
-- Along the two edges that meet at the -x/-z corner, from the corner: no rim by the highway
-- (RIM_FROM .. RIM_IN it rises), narrow behind Highvale, full from RIM_WIDE on. Velora's
-- outskirts lie past the edge up to about LOBE_END from the corner.
local RIM_FROM, RIM_IN = 330, 480
local RIM_NARROW, RIM_WIDE = 1000, 2100
local LOBE_FROM, LOBE_END = 1040, 1240
Landscape.LOBE_END = LOBE_END
-- Along the two edges that meet at the +x/+z corner, from the corner: the Sundown Badlands' high
-- ground lies past the rim up to about DESERT_END (shared/Desert), and its rock is red sandstone
-- out to DESERT_RED.
local DESERT_FROM, DESERT_END = 2700, 3100
Landscape.DESERT_END = DESERT_END
local DESERT_RED = 3300

-- How far (x, z) lies in from the world's edge, with the corners rounded.
function Landscape.rimDepth(x: number, z: number): number
	local ax, az = math.abs(x), math.abs(z)
	local inner = Landscape.REACH - RIM_ROUND
	local dx, dz = ax - inner, az - inner
	if dx > 0 and dz > 0 then
		return Landscape.REACH - (inner + math.sqrt(dx * dx + dz * dz))
	end
	return Landscape.REACH - math.max(ax, az)
end

-- How far along the edges (x, z) is from the -x/-z corner (Chebyshev: on the -x edge it's z's
-- distance from the corner, on the -z edge x's; anywhere else it's big).
local function cornerAlong(x: number, z: number): number
	return math.max(x + Landscape.REACH, z + Landscape.REACH)
end
Landscape.cornerAlong = cornerAlong

-- The rim's shape round (x, z): whether it's there at all (0..1), how wide (its depths scale),
-- and how much it falls back to the edge behind its peaks (none where the outskirts lie past it).
local function rimShape(x: number, z: number): (number, number, number)
	local s = cornerAlong(x, z)
	-- (Nor by the +x/+z corner, where the Sundown Badlands' high ground lies past it, shared/Desert.)
	local desert = smooth(DESERT_FROM, DESERT_END, Landscape.sundownAlong(x, z))
	-- (Nor by the +x/-z corner, where Snowcrest Peaks' mountains lie past it, shared/Snowcrest.)
	local snow = smooth(DESERT_FROM, DESERT_END, Landscape.whitepineAlong(x, z))
	return smooth(RIM_FROM, RIM_IN, s), lerp(0.11, 1, smooth(RIM_NARROW, RIM_WIDE, s)), smooth(LOBE_FROM, LOBE_END, s) * desert * snow
end
-- How red the rim's rock is at (x, z): 1 by the +x/+z corner (the desert's sandstone), 0 from
-- DESERT_RED along the edges on.
function Landscape.rimRed(x: number, z: number): number
	return 1 - smooth(DESERT_RED - 1700, DESERT_RED, Landscape.sundownAlong(x, z) + 160 * (fbm(x / 260, z / 260, 420, 2) - 0.5))
end

-- How snowy the rim is at (x, z) whatever the season: 1 by the +x/-z corner (Snowcrest Peaks'
-- mountains), 0 from SNOW_RIM along the edges on.
local SNOW_RIM = 2600
function Landscape.rimSnow(x: number, z: number): number
	return 1 - smooth(SNOW_RIM - 1500, SNOW_RIM, Landscape.whitepineAlong(x, z) + 160 * (fbm(x / 260, z / 260, 424, 2) - 0.5))
end

-- How far in from the edge the cliff's foot is at (x, z) (0 where there's no rim).
function Landscape.rimCliff(x: number, z: number): number
	local on, scale = rimShape(x, z)
	if on <= 0 then
		return 0
	end
	-- (Wandering in and out, with buttresses and gullies in its face.)
	return (410 + 190 * (fbm(x / 700, z / 700, 401, 3) - 0.5) + 70 * (fbm(x / 150, z / 150, 408, 2) - 0.5)) * scale
end

-- Whether (x, z) is in the rim's rock: past its cliff's foot (less margin), where no one can go
-- and nothing small is placed (ground cover, the fields' life). The scree in front is fine.
function Landscape.inRock(x: number, z: number, margin: number?): boolean
	if Landscape.rimDepth(x, z) > Landscape.RIM then
		return false
	end
	local c = Landscape.rimCliff(x, z)
	return c > 0 and Landscape.rimDepth(x, z) < c + (margin or 0)
end

-- The rim's height over the land's edge level at (x, z) (0 clear of it).
function Landscape.rim(x: number, z: number): number
	local on, scale, falls = rimShape(x, z)
	if on <= 0 then
		return 0
	end
	local t = Landscape.rimDepth(x, z)
	local c = Landscape.rimCliff(x, z)
	local apron = math.max(170 * scale, 14)
	if t > c + apron then
		return 0
	end
	-- The scree: a bumpy apron rising to the cliff's foot.
	local foot = 30 * (1 - smooth(c, c + apron, t)) * (0.7 + 0.6 * fbm(x / 90, z / 90, 402, 2))
	-- The cliff: sheer, with a few ledges (strata) in its face.
	local k = smooth(c, c - Landscape.CLIFF_RUN, t) ^ 0.6
	k = 0.85 * k + 0.15 * math.floor(k * 4 + 0.5) / 4
	local cliff = (120 + 190 * fbm(x / 300, z / 300, 403, 3)) * k
	-- The peaks behind it.
	local peaks = 270 * ridge(x / 520, z / 520, 404, 5) ^ 1.2 * smooth(c - 30, c - 220 * scale, t)
	-- Back down to the edge, where the far land carries on (except by Velora's outskirts).
	local fall = lerp(1, smooth(4, 170 * scale, t), falls)
	-- (Never over Highvale's own ground, which its narrow stretch runs beside.)
	local clear = smooth(2, 12, Landscape.cityDistance(x, z))
	return (foot + cliff + peaks) * fall * on * clear
end

-- The ground's top at the world's edge nearest (x, z), from inside: where Velora's outskirts
-- meet it (shared/MetroEdge).
function Landscape.edgeY(x: number, z: number): number
	local R = Landscape.REACH
	local cx, cz = math.clamp(x, -R, R), math.clamp(z, -R, R)
	return EDGE_Y + Landscape.rim(cx, cz)
end

-- The hidden wall just inside the cliff's face, as segments { x0, z0, x1, z1 } (server/Landscape
-- builds them). Only where the rim is wide; where it narrows by the -x/-z corner its cliff stands
-- right at the edge, in front of the world's own edge walls (server/World).
function Landscape.rimWall(): { { number } }
	local out: { { number } } = {}
	local R = Landscape.REACH
	local inner = R - RIM_ROUND
	local SEG = 60
	-- Walk the rounded square's outline, then step in to the cliff at each point.
	local pts: { { number } } = {}
	local function at(x: number, z: number, nx: number, nz: number)
		local d = Landscape.rimCliff(x, z)
		local _, scale = rimShape(x, z)
		if d <= 0 or scale < 0.35 then
			table.insert(pts, { 0, 0, 0 })
			return
		end
		-- (Twice: the cliff's depth where the wall stands, not at the edge.)
		for _ = 1, 2 do
			d = Landscape.rimCliff(x - nx * d, z - nz * d)
		end
		local w = d - 1 -- at the face's foot, where it turns sheer
		table.insert(pts, { x - nx * w, z - nz * w, 1 })
	end
	for side = 0, 3 do
		-- Each side: its straight from one corner's round to the next's, then the round.
		local ang = side * math.pi / 2
		local nx, nz = math.cos(ang), math.sin(ang)
		local tx, tz = -nz, nx
		local t = -inner
		while t < inner do
			at(nx * R + tx * t, nz * R + tz * t, nx, nz)
			t += SEG
		end
		local cx, cz = (nx + tx) * inner, (nz + tz) * inner
		local steps = math.ceil(RIM_ROUND * math.pi / 2 / SEG)
		for q = 0, steps - 1 do
			local a = ang + (math.pi / 2) * q / steps
			local ox, oz = math.cos(a), math.sin(a)
			at(cx + ox * RIM_ROUND, cz + oz * RIM_ROUND, ox, oz)
		end
	end
	table.insert(pts, pts[1])
	-- (Open across the Sundown Gap's canyon floor and Whitepine Pass's gorge: Landscape.sundownWalls
	-- and whitepineWalls run on along their sides.)
	local function open(x: number, z: number): boolean
		local d, _, kind = Landscape.road(x, z)
		return (kind == Landscape.SUNDOWN and d < Landscape.SUNDOWN_CANYON) or (kind == Landscape.WHITEPINE and d < Landscape.WHITEPINE_GORGE)
	end
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		if a[3] == 1 and b[3] == 1 then
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local near, _, kind = Landscape.road(a[1], a[2])
			if (kind ~= Landscape.SUNDOWN and kind ~= Landscape.WHITEPINE) or near > SEG * 3 then
				table.insert(out, { a[1], a[2], b[1], b[2] })
				continue
			end
			-- Near it: in short steps, leaving out those over the canyon's floor.
			local steps = math.ceil(math.sqrt(dx * dx + dz * dz) / 2)
			local from: number? = nil
			for q = 0, steps do
				local t0, t1 = q / steps, math.min(1, (q + 1) / steps)
				local shut = q < steps and not open(a[1] + dx * (t0 + t1) / 2, a[2] + dz * (t0 + t1) / 2)
				if shut and not from then
					from = t0
				elseif not shut and from then
					table.insert(out, { a[1] + dx * from, a[2] + dz * from, a[1] + dx * t0, a[2] + dz * t0 })
					from = nil
				end
			end
		end
	end
	return out
end

-- The hidden walls along the Sundown Gap's canyon, as segments { x0, z0, x1, z1 } (server/Landscape
-- builds them): each side of the road, Landscape.SUNDOWN_CANYON out from its middle, from where the
-- rim's rock starts (the rim's wall, Landscape.rimWall, meets them there) to toV out along the
-- diagonal (shared/Desert's frame), where the desert's own wall takes over.
function Landscape.sundownWalls(toV: number): { { number } }
	local out: { { number } } = {}
	local pts = Landscape.SUNDOWN_ROAD
	local W = Landscape.SUNDOWN_CANYON
	for _, side in { -1, 1 } do
		local last: { number }? = nil
		for i = 1, #pts - 1, 3 do
			local a, b = pts[i], pts[math.min(i + 3, #pts)]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local nx, nz = -dz / len * side, dx / len * side
			local x, z = a[1] + nx * W, a[2] + nz * W
			local v = (x + z) * R2
			-- (From the rim's cliff on: where its rock is, before the cut.)
			local inRim = math.max(x, z) > Landscape.REACH - Landscape.RIM and Landscape.rimDepth(x, z) < Landscape.rimCliff(x, z) + 2
			if v > toV then
				break
			end
			if (inRim or math.max(x, z) > Landscape.REACH - 300) then
				if last then
					table.insert(out, { last[1], last[2], x, z })
				end
				last = { x, z }
			end
		end
	end
	return out
end

-- The hidden walls along Whitepine Pass's gorge (as sundownWalls): each side of the road,
-- Landscape.WHITEPINE_GORGE out from its middle, from the rim's rock to toV out along the +x/-z
-- diagonal (shared/Snowcrest's frame), where the resort's own wall takes over.
function Landscape.whitepineWalls(toV: number): { { number } }
	local out: { { number } } = {}
	local pts = Landscape.WHITEPINE_ROAD
	local W = Landscape.WHITEPINE_GORGE
	for _, side in { -1, 1 } do
		local last: { number }? = nil
		for i = 1, #pts - 1, 3 do
			local a, b = pts[i], pts[math.min(i + 3, #pts)]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dx * dx + dz * dz)
			local nx, nz = -dz / len * side, dx / len * side
			local x, z = a[1] + nx * W, a[2] + nz * W
			local v = (x - z) * R2
			local inRim = math.max(x, -z) > Landscape.REACH - Landscape.RIM and Landscape.rimDepth(x, z) < Landscape.rimCliff(x, z) + 2
			if v > toV then
				break
			end
			if inRim or math.max(x, -z) > Landscape.REACH - 300 then
				if last then
					table.insert(out, { last[1], last[2], x, z })
				end
				last = { x, z }
			end
		end
	end
	return out
end

local function natural(x: number, z: number, road: number?): number
	local m = math.max(math.abs(x), math.abs(z))
	if m >= Landscape.COUNTRY then
		-- The farmland: low rolling fields, rising from the mountains' foot and back down at the
		-- world's edge, where the far land carries on.
		local tf = m - Landscape.COUNTRY
		local rolls = 2 + farmHills(x, z) + 14 * fbm(x / 380, z / 380, 90, 3) + KNOLL * Landscape.knoll(x, z, road)
		local h = EDGE_Y + rolls * smooth(0, 240, tf) * (1 - smooth(FARM_W - 280, FARM_W - 6, tf))
		-- Downtown lies level, and the land eases into it.
		return lerp(CITY_Y, h, smooth(0, CITY_BLEND, Landscape.cityDistance(x, z)))
	end
	local t = m - Landscape.INNER
	local n, e, s, w = sides(x, z)
	local rise = smooth(40, 280, t) -- a level verge beside the ring road first
	local fall = 1 - smooth(BAND - 300, BAND - 6, t) -- and down to the edge
	local behind = smooth(470, 760, t) -- past the loop
	-- Rolling hills everywhere, higher in the west and south.
	local hills = 48 * fbm(x / 400, z / 400, 1, 4) * (0.5 * n + 0.6 * e + 1.2 * s + 1.5 * w)
	-- The pass's high hills, in front of the road in the north.
	local front = 150 * n * n * ridge(x / 520, z / 520, 3, 4) * smooth(60, 300, t)
	-- Mountains behind the loop: tallest and snowiest in the north.
	local peaks = ridge(x / 760, z / 760, 2, 5)
	local mountains = (430 * n + 270 * e + 220 * s + 260 * w) * peaks ^ 1.15
	local h = GROUND0 + rise * hills + rise * front + behind * mountains
	h = lerp(EDGE_Y, h, fall)
	-- The lake: a bowl, with a sandy shore round it.
	local q = lakeQ(x, z)
	if q < 1 then
		-- (No deeper than -18.5: client/Horizon's apron lies at -24 under the world's edge.)
		h = Landscape.WATER - 2.5 - 14 * (1 - q)
	elseif q < 1.7 then
		h = lerp(Landscape.WATER + 0.8, h, smooth(1, 1.7, q))
	end
	-- Gull Island: its low top, a little crowned, and its shore down to the bed.
	local isl = Landscape.ISLAND
	local di = math.sqrt((x - isl.x) ^ 2 + (z - isl.z) ^ 2)
	if di < isl.out then
		local top = isl.top + 1.4 * math.max(0, 1 - (di / isl.r) ^ 2)
		h = lerp(top, h, smooth(isl.r, isl.out, di))
	end
	return h
end

-- Yards bucketed by 200-stud cell.
local YCELL = 200
local yards: { [number]: { Farm } } = {}
for _, f in FARMS do
	local r = Landscape.YARD_W / 2 + Landscape.YARD_D + 120
	for cx = math.floor((f.x - r) / YCELL), math.floor((f.x + r) / YCELL) do
		for cz = math.floor((f.z - r) / YCELL), math.floor((f.z + r) / YCELL) do
			local kk = key(cx, cz)
			local list = yards[kk]
			if not list then
				list = {}
				yards[kk] = list
			end
			table.insert(list, f)
		end
	end
end

-- The farm whose yard (or drive) is nearest (x, z): how far outside it the point is (0 inside;
-- the drive counts as yard), and the farm. huge, nil far from any.
function Landscape.yard(x: number, z: number): (number, Farm?, boolean)
	local list = yards[key(math.floor(x / YCELL), math.floor(z / YCELL))]
	if not list then
		return math.huge, nil, false
	end
	local best, bestF, drive = math.huge, nil, false
	for _, f in list do
		local dx, dz = x - f.x, z - f.z
		local u = dx * f.ax + dz * f.az
		local v = dx * f.ox + dz * f.oz
		-- The yard: YARD_W by YARD_D round its middle.
		local du = math.max(0, math.abs(u) - Landscape.YARD_W / 2)
		local dv = math.max(0, math.abs(v) - Landscape.YARD_D / 2)
		local d = math.sqrt(du * du + dv * dv)
		local isDrive = false
		-- The drive: 14 wide, from the road's middle to the yard.
		local back = Landscape.YARD_GAP + Landscape.YARD_D / 2
		local du2 = math.max(0, math.abs(u) - 7)
		local dv2 = math.max(0, -back - v, v + Landscape.YARD_D / 2)
		local d2 = math.sqrt(du2 * du2 + dv2 * dv2)
		if d2 < d then
			d, isDrive = d2, d2 == 0
		end
		if d < best then
			best, bestF, drive = d, f, isDrive
		end
	end
	return best, bestF, drive
end

-- What the ground at a point is: its height, and facts for its material.
export type Sample = {
	h: number, -- the ground's top
	road: number, -- how far it is from the nearest road's middle
	lake: number, -- lakeQ: under 1 is water
	yard: number?, -- how far outside a farmstead's yard or drive (0 in it)
}

local CAMP_EASE = 40 -- how far a camp's pad eases into the land round it

-- Hollow Pines Funland, the abandoned theme park (shared/ThemePark builds it): a round level pad
-- r studs across at y in a hidden valley behind the southern forest's hills, easing into the
-- slopes round it over `ease` studs, and an overgrown dirt track up to its gate from the Country
-- Loop (track: { x0, z0 (on the road), x1, z1 (the gate) }), kept clear like a clearing.
local PARK = { x = 120, z = 4330, y = 36, r = 178, ease = 60, track = { 120, 4000, 120, 4158 } }
Landscape.PARK = PARK
do
	-- (The track starts at the loop's middle line, found by walking north from the gate.)
	local z = PARK.track[4]
	while z > 3700 and (Landscape.road(PARK.x, z)) > 1 do
		z -= 1
	end
	PARK.track[2] = z
end
Landscape.PARK_TRACK_HALF = 6
local PARK_TRACK_BED = 9 -- level this far each side of its middle
local PARK_TRACK_FROM = 20.6 -- the Country Loop's height where it leaves

-- Grimsworth Manor, the haunted mansion (shared/Mansion builds it): a level pad cut into the top
-- of the big hill in the west hills, a rounded square half studs across each way (its corners
-- rounded to corner) at y, easing into the slopes round it over `ease`; and a winding gravel
-- carriage drive up the hill's east face from the Country Loop to its gate, in hairpins so it
-- never climbs steeper than about 1 in 8 (cars driven as avatars climb it: server/Drive).
local MANOR = { x = -4290, z = 2420, y = 150, half = 112, corner = 34, ease = 70 }
Landscape.MANOR = MANOR
Landscape.DRIVE_HALF = 7 -- the drive is 14 studs across (gravel), with a 3-stud grass verge
local DRIVE_BED = 10 -- land this close to the drive's middle lies at its level
do
	-- (It leaves the loop's middle line, found by walking east from the first bend.)
	local sx = -4000
	while sx < -3800 and (Landscape.road(sx, 2560)) > 1 do
		sx += 1
	end
	local gate = MANOR.x + MANOR.half -- the pad's east edge (the gate stands just inside it)
	-- Straight lines between hairpins (each a half circle round the middle of its two ends).
	-- (The first hairpin stands 70 studs clear of the loop, which bends in below the hill: the
	-- drive once ran down onto the loop there and came off it at a 45-stud wall.)
	local legs: { { number } } = {
		{ sx, 2560 },
		{ -3975, 2560 },
		{ -3990, 2545 },
		{ -4034, 2350 },
		"turn" :: any,
		{ -4088, 2350 },
		{ -4070, 2690 },
		"turn" :: any,
		{ -4150, 2690 },
		{ -4150, 2440 },
		{ -4170, 2420 },
		{ gate, 2420 },
	}
	local pts: { { number } } = {}
	for i, p in legs do
		if p == ("turn" :: any) then
			-- A hairpin from the point before to the point after (both on the circle).
			local a, b = legs[i - 1] :: any, legs[i + 1] :: any
			local cx, cz = (a[1] + b[1]) / 2, a[2]
			local turn = math.abs(a[1] - b[1]) / 2
			local dir = if a[2] < 2400 then -1 else 1 -- round the bottom (south) or the top (north)
			for k = 1, 11 do
				local t = math.pi * k / 12
				table.insert(pts, { cx + (a[1] - cx) * math.cos(t), cz + dir * turn * math.sin(t) })
			end
		else
			table.insert(pts, { p[1], p[2] })
		end
	end
	-- Its top: level off the loop, an even climb, level again by the gate.
	local along = { 0 }
	for i = 2, #pts do
		along[i] = along[i - 1] + math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
	end
	local len = along[#along]
	local _, top0 = Landscape.road(sx, 2560)
	local y0 = top0 or ROAD0
	for i, p in pts do
		-- (Level for its first and last stretch; an even climb between, about 1 in 8.)
		local f = math.clamp((along[i] - 25) / (len - 60), 0, 1)
		p[3] = y0 + (MANOR.y - y0) * f
	end
	MANOR.drive = pts
	MANOR.driveLen = len
	MANOR.gate = { x = gate, z = 2420 }
end

-- How far (x, z) is outside the manor's pad (0 on it; huge well away).
function Landscape.manorPad(x: number, z: number): number
	local M = MANOR
	local dx, dz = math.abs(x - M.x), math.abs(z - M.z)
	local reach = M.half + M.ease + 40
	if dx > reach or dz > reach then
		return math.huge
	end
	local inner = M.half - M.corner
	local qx, qz = math.max(0, dx - inner), math.max(0, dz - inner)
	return math.max(0, math.sqrt(qx * qx + qz * qz) - M.corner)
end

-- The manor's drive near (x, z): how far its middle is (huge far away) and its top there, the
-- tops of the stretches round it blended by nearness (so the bank between two hairpin legs runs
-- smoothly from one's level to the other's, not in a step).
function Landscape.manorDrive(x: number, z: number): (number, number?)
	if x > -3740 or x < -4350 or z < 1990 or z > 2900 then
		return math.huge, nil
	end
	local pts = MANOR.drive
	-- (Every stretch counts, by nearness and length: picking out the nearest two left cliffs across
	-- the banks wherever the pick changed.)
	local best = math.huge
	local sum, weight = 0, 0
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len2 = dx * dx + dz * dz
		local t = if len2 > 0 then math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / len2, 0, 1) else 0
		local px, pz = a[1] + dx * t - x, a[2] + dz * t - z
		local d = math.sqrt(px * px + pz * pz)
		best = math.min(best, d)
		local e = math.max(d, 1)
		local w = math.min(math.sqrt(len2), e) / e ^ 3
		sum += (a[3] + (b[3] - a[3]) * t) * w
		weight += w
	end
	if best > 140 then
		return best, nil
	end
	return best, sum / weight
end

-- The dirt track that leaves the Farm Loop's south side and runs straight into the rim's cliff, and
-- the mouth hidden there (shared/CliffLab builds what's inside; client/CliffLab its rock door). The
-- track winds a little, levelled over the hill in the way. LAB.face: where the rock stands sheer;
-- the Terrain is carved away behind it, back to LAB.back, HALF each side and up to ROOF over the
-- floor. The first SKIN studs are left solid: that's the hidden door, natural rock that
-- client/CliffLab clears for whoever has opened it. (Further in, the rim is a shell of rock with
-- nothing in it.)
local LAB = { x = -3850, z0 = 5400, face = 5906, back = 5976, floor = 44, HALF = 19, ROOF = 34, SKIN = 10 }
Landscape.LAB = LAB
local LAB_BED = 9
-- The track's middle at z.
function Landscape.labTrackX(z: number): number
	local t = math.clamp((z - LAB.z0) / (LAB.face - LAB.z0), 0, 1)
	-- (Straight as it meets the road and the rock.)
	return LAB.x + 16 * math.sin(2 * math.pi * t) * math.sin(math.pi * t)
end
-- How far (x, z) is from the track (huge far away) and the track's top there.
function Landscape.labTrack(x: number, z: number): (number, number?)
	if x < -4000 or x > -3700 or z < LAB.z0 or z > LAB.face then
		return math.huge, nil
	end
	local t = z - LAB.z0
	-- Off the road's shoulder, up over the hill's shoulder, down to the rock, level at its foot.
	local top = if t < 270 then lerp(20.5, 60, smooth(20, 270, t)) else lerp(60, LAB.floor, smooth(270, 470, t))
	return math.abs(x - Landscape.labTrackX(z)), top
end
-- Where the Terrain is carved for the lab's way in: its floor and roof at (x, z), or nil.
function Landscape.labBore(x: number, z: number): (number?, number?)
	if math.abs(x - LAB.x) > LAB.HALF or z < LAB.face + LAB.SKIN or z > LAB.back then
		return nil, nil
	end
	-- (Just under the tunnel's own concrete, so none of it lies on top.)
	return LAB.floor - 1, LAB.floor + LAB.ROOF
end
-- Whether the rock at (x, z) is the hidden door itself.
function Landscape.labSkin(x: number, z: number): boolean
	return math.abs(x - LAB.x) <= LAB.HALF and z >= LAB.face and z < LAB.face + LAB.SKIN
end
-- One stretch of the rim's hidden wall (Landscape.rimWall), less the way in: what's left of it.
-- (The rock there stops everyone it hasn't opened for.)
function Landscape.labOpened(w: { number }): { { number } }
	local x0, x1 = w[1], w[3]
	local lo, hi = LAB.x - LAB.HALF - 4, LAB.x + LAB.HALF + 4
	if math.min(w[2], w[4]) < LAB.z0 or math.max(x0, x1) <= lo or math.min(x0, x1) >= hi then
		return { w }
	end
	local out: { { number } } = {}
	local function at(x: number): (number, number)
		local t = (x - x0) / (x1 - x0)
		return x, w[2] + (w[4] - w[2]) * t
	end
	local west, east = math.min(x0, x1), math.max(x0, x1)
	if west < lo then
		local ax, az = at(west)
		local bx, bz = at(lo)
		table.insert(out, { ax, az, bx, bz })
	end
	if east > hi then
		local ax, az = at(hi)
		local bx, bz = at(east)
		table.insert(out, { ax, az, bx, bz })
	end
	return out
end

-- The Storm Center (storm chasing, 2026-12-25: shared/Storms, shared/StormCenter builds it): a level
-- lot beside the Farm Loop's east side, just south of where the east gorge road meets it, at the
-- road's own height so its drive runs straight off the verge. A frame like a farm's: (ax, az) along
-- the road (heading +z), (ox, oz) away from it into the country; w along, d deep, its middle gap
-- studs from the road's middle. The land eases into it over STORM_EASE (never into the road).
local STORM_EASE = 24
local STORM = { w = 84, d = 60, gap = 50, x = 0, z = 0, y = 0, ax = 0, az = 1, ox = -1, oz = 0, roadX = 0, roadZ = 0 }
Landscape.STORM = STORM
do
	local loop = Landscape.ROADS[6]
	local want = 1955 -- where along the loop's east side
	local best, bi = math.huge, 1
	for k, p in loop do
		if p[1] > 4000 and math.abs(p[2] - want) < best then
			best, bi = math.abs(p[2] - want), k
		end
	end
	local a, b = loop[math.max(1, bi - 3)], loop[math.min(#loop, bi + 3)]
	local tx, tz = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(tx * tx + tz * tz)
	tx, tz = tx / len, tz / len
	if tz < 0 then
		tx, tz = -tx, -tz
	end
	local p = loop[bi]
	STORM.ax, STORM.az = tx, tz
	-- (Right-handed like a farm's frame: CFrame.fromMatrix(at, (ax, 0, az), up) has its +Z along
	-- (-az, ax): away from the road, here.)
	STORM.ox, STORM.oz = -tz, tx
	STORM.x, STORM.z = p[1] + STORM.ox * STORM.gap, p[2] + STORM.oz * STORM.gap
	STORM.roadX, STORM.roadZ = p[1], p[2]
	local _, top = Landscape.road(p[1], p[2])
	STORM.y = top or natural(p[1], p[2])
end
-- How far (x, z) is outside the Storm Center's lot (0 inside; huge well away).
function Landscape.stormLot(x: number, z: number): number
	local dx, dz = x - STORM.x, z - STORM.z
	if math.abs(dx) > 120 or math.abs(dz) > 120 then
		return math.huge
	end
	local du = math.max(0, math.abs(dx * STORM.ax + dz * STORM.az) - STORM.w / 2)
	local dv = math.max(0, math.abs(dx * STORM.ox + dz * STORM.oz) - STORM.d / 2)
	return math.sqrt(du * du + dv * dv)
end
-- The Coast to Coast race's two pit stops in the country (shared/CoastRace.PITS, off the road's left;
-- tests/coastrace checks they match): x, z their middles, the way the road goes by them, and its top there.
-- Each stands on level ground, PIT_L along the road by PIT_W, easing into the land over PIT_EASE.
Landscape.PITS = {
	{ x = -1832.02, z = -5381.72, y = 13.2, dx = -0.99152, dz = -0.12994 },
	{ x = 5365.38, z = 2071.5, y = 16.24, dx = 1, dz = 0.00029 },
}
local PIT_L, PIT_W, PIT_EASE = 100, 30, 26
-- How far (x, z) is outside the nearest pit's ground (0 on it; huge well away), and its level.
function Landscape.coastPit(x: number, z: number): (number, number)
	for _, p in Landscape.PITS do
		local dx, dz = x - p.x, z - p.z
		if math.abs(dx) < 120 and math.abs(dz) < 120 then
			local du = math.max(0, math.abs(dx * p.dx + dz * p.dz) - PIT_L / 2)
			local dv = math.max(0, math.abs(dz * p.dx - dx * p.dz) - PIT_W / 2)
			return math.sqrt(du * du + dv * dv), p.y
		end
	end
	return math.huge, 0
end
-- How far (x, z) is from the middle of the park's track (huge far from it).
function Landscape.parkTrack(x: number, z: number): number
	local t = PARK.track
	if x < t[1] - 40 or x > t[3] + 40 or z < t[2] - 40 or z > t[4] + 40 then
		return math.huge
	end
	local dx, dz = t[3] - t[1], t[4] - t[2]
	local len2 = dx * dx + dz * dz
	local k = math.clamp(((x - t[1]) * dx + (z - t[2]) * dz) / len2, 0, 1)
	return math.sqrt((t[1] + dx * k - x) ^ 2 + (t[2] + dz * k - z) ^ 2)
end

-- The dirt track from the Country Loop to the Catacombs' shack in the south-east woods
-- (shared/Catacombs lines it with skull lanterns): { x, z }, the road end first. It goes round the
-- steep bank by the road and between the pines, over the land as it lies. (Kegan, 2026-12-28: the
-- shack stood 500 studs from any road behind a hill, "to difficult to see from road".)
Landscape.SHACK_TRACK = { { 3437, 3905 }, { 3468, 3942 }, { 3535, 3984 }, { 3562, 4034 }, { 3602, 4112 }, { 3645, 4200 }, { 3682, 4285 }, { 3688, 4340 }, { 3691, 4375 }, { 3696.5, 4390 } }
Landscape.SHACK_TRACK_HALF = 4.5
-- How far (x, z) is from the middle of the shack's track (huge far from it).
function Landscape.shackTrack(x: number, z: number): number
	if x < 3400 or x > 3735 or z < 3865 or z > 4425 then
		return math.huge
	end
	local best = math.huge
	local pts = Landscape.SHACK_TRACK
	for k = 2, #pts do
		local a, b = pts[k - 1], pts[k]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		best = math.min(best, (a[1] + dx * t - x) ^ 2 + (a[2] + dz * t - z) ^ 2)
	end
	return math.sqrt(best)
end

-- The ground's top at (x, z), with the roads levelled into it: flat across each road and its
-- verges, then blending into the land (cuttings into hills, embankments over dips).
-- The avalanche gallery on Whitepine Pass (shared/SnowTown draws it): where along the pass it stands,
-- in the resort's v. The snow banked behind it up to its roof is parts too, never Terrain: Roblox
-- draws Terrain at a coarse level of detail at times, and a 17-stud bank 5 studs off the road
-- was smeared right across it, over the cars on it (Kegan, 2026-12-28).
Landscape.SNOW_GALLERY = { v0 = 8690, v1 = 8820 }
local galleryLine: { number }? = nil
-- The gallery's line: its two ends { x0, z0, x1, z1, y } (y its lower end's road), first to last.
function Landscape.snowGallery(): { number }
	local g = galleryLine
	if not g then
		local G = Landscape.SNOW_GALLERY
		local a, b
		for _, p in Landscape.WHITEPINE_ROAD do
			local v = (p[1] - p[2]) * R2
			if not a and v >= G.v0 then
				a = p
			end
			if v <= G.v1 then
				b = p
			end
		end
		g = { a[1], a[2], b[1], b[2], math.min(a[3], b[3]) }
		galleryLine = g
	end
	return g :: { number }
end
function Landscape.sample(x: number, z: number): Sample
	local d, top, kind = Landscape.road(x, z)
	local h = natural(x, z, d)
	-- Farm yards first, so the road's levelling beside them wins.
	local yd, farm = Landscape.yard(x, z)
	if farm and yd < 60 then
		h = lerp(farm.y, h, smooth(0, 60, yd))
	end
	if top and not Landscape.underBridge(x, z) then
		-- The road's bed is a little under its top, so the asphalt's voxels reach it.
		local bed = top
		local diff = math.abs(h - bed)
		local blend = math.min(40 + diff * 1.3, 260)
		if kind == Landscape.OLD and h > bed then
			-- Coming up to a portal, its cutting steepens into a rock cut (the mountain's face
			-- stands over the portal, not a gentle slope).
			blend = lerp(math.min(10 + diff * 0.55, 260), blend, smooth(20, 160, fromPortal(x, z)))
		end
		h = lerp(bed, h, smooth(BED, BED + blend, d))
	end
	-- The Storm Center's level lot (Landscape.STORM), easing into the land round it (the road and
	-- its verge left as they are).
	local sl = Landscape.stormLot(x, z)
	if sl < STORM_EASE then
		h = lerp(h, STORM.y, (1 - smooth(0, STORM_EASE, sl)) * smooth(Landscape.SHOULDER, Landscape.SHOULDER + 2, d))
	end
	-- The Coast to Coast's pit stops, the same.
	local pit, pitY = Landscape.coastPit(x, z)
	if pit < PIT_EASE then
		h = lerp(h, pitY, (1 - smooth(0, PIT_EASE, pit)) * smooth(Landscape.SHOULDER - 2, Landscape.SHOULDER + 2, d))
	end
	-- And the rim rises over it all at the world's edge, its scree merging into the fields (kept
	-- off the roads' verges and the farms' yards; its cliffs stand far from both).
	local r = if math.max(math.abs(x), math.abs(z)) > Landscape.REACH - Landscape.RIM then Landscape.rim(x, z) else 0
	if r > 0 then
		-- (The Sundown Gap road's a canyon, Whitepine Pass a gorge: a wider floor, its walls rising
		-- further out.)
		local canyon = kind == Landscape.SUNDOWN or kind == Landscape.WHITEPINE
		local c0 = if canyon then Landscape.SUNDOWN_CANYON - 12 else Landscape.SHOULDER + 6
		local c1 = if canyon then Landscape.SUNDOWN_CANYON + 110 else Landscape.SHOULDER + 80
		r *= smooth(c0, c1, d) * smooth(8, 60, yd)
		local top = EDGE_Y + r
		-- (A soft maximum, so the scree's foot runs into the rolls without a crease.)
		local k = 6
		local soft = if math.abs(top - h) > 4 * k then math.max(top, h) else (top + h + math.sqrt((top - h) ^ 2 + k * k)) / 2
		h = lerp(h, soft, smooth(0, 6, r))
	end
	-- The camps at the rim's foot (Landscape.CAMPS) on their level pads, easing into the scree
	-- (never cut into the cliff behind).
	local cd, camp = Landscape.camp(x, z)
	if camp and cd < CAMP_EASE then
		if Landscape.rimDepth(x, z) < Landscape.rimCliff(x, z) then
			-- (In the cliff: only a dip under the pad's level is filled, the rock stands as it is.)
			h = math.max(h, camp.y)
		else
			h = lerp(camp.y, h, smooth(0, CAMP_EASE, cd))
		end
	end
	-- The quarry's cut: benches stepping back up into the cliff (Landscape.quarryCut).
	if camp and camp.kind == "quarry" then
		h = Landscape.quarryCut(camp, x, z, h)
	end
	-- The abandoned theme park's level ground in its hidden valley (Landscape.PARK).
	local pk = PARK
	local pdx, pdz = x - pk.x, z - pk.z
	if math.abs(pdx) < pk.r + pk.ease and math.abs(pdz) < pk.r + pk.ease then
		local pd = math.sqrt(pdx * pdx + pdz * pdz) - pk.r
		if pd < pk.ease then
			h = lerp(pk.y, h, smooth(0, pk.ease, pd))
		end
	end
	-- Its track, an even climb from the Country Loop to the gate (the hidden valley's floor dips on
	-- the way, and rose to the park's level in one steep bank a car had to scramble up).
	local td = Landscape.parkTrack(x, z)
	if td < 80 and z < pk.track[4] then
		local t0, t1 = pk.track[2], pk.track[4]
		local ttop = lerp(PARK_TRACK_FROM, pk.y, smooth(BED, t1 - t0 - 20, z - t0))
		local blend = 14 + math.abs(h - ttop) * 1.6
		if td < PARK_TRACK_BED + blend then
			local keep = if top then smooth(BED, BED + 30, d) else 1
			h = lerp(h, lerp(ttop, h, smooth(PARK_TRACK_BED, PARK_TRACK_BED + blend, td)), keep)
		end
	end
	-- Grimsworth Manor's level pad on its hilltop, and its carriage drive up the hill (cut into the
	-- slope, banked between the hairpins).
	local mp = Landscape.manorPad(x, z)
	if mp < MANOR.ease then
		h = lerp(MANOR.y, h, smooth(0, MANOR.ease, mp))
	end
	local md, mtop = Landscape.manorDrive(x, z)
	if mtop then
		local blend = math.min(30 + math.abs(h - mtop) * 1.2, 125)
		if md < DRIVE_BED + blend then
			-- (Never lifting or cutting a world road's bed: by the Country Loop the drive's bank
			-- gives way to the loop's own.)
			local keep = if top then smooth(BED, BED + 50, d) else 1
			-- (Nor the manor's pad, which stays level to its edge.)
			keep *= smooth(0, 16, mp)
			h = lerp(h, lerp(mtop, h, smooth(DRIVE_BED, DRIVE_BED + blend, md)), keep)
		end
	end
	local ld, ltop = Landscape.labTrack(x, z)
	if ltop then
		local blend = 16 + math.abs(h - ltop) * 1.4
		if ld < LAB_BED + blend then
			local keep = if top then smooth(BED, BED + 30, d) else 1
			h = lerp(h, lerp(ltop, h, smooth(LAB_BED, LAB_BED + blend, ld)), keep)
		end
	end
	-- The shipwreck cove on the lake's east shore (Landscape.coveCut): a sandy beach under a cliff.
	if x > COVE_X - 70 and x < COVE_X + 160 and math.abs(z - COVE_Z) < 170 then
		h = Landscape.coveCut(x, z, h)
	end
	return { h = h, road = d, lake = lakeQ(x, z), yard = yd }
end

-- ---------------------------------------------------------------------------------------------
-- Camps at the foot of the rim's cliffs, one on each side: landmarks at the world's edge for
-- players to find and missions to use (shared/FarmProps.camp builds them). Each is a level pad
-- CAMP_W along the cliff by CAMP_D, its back at the cliff's foot (CAMP_BACK from its middle),
-- in a frame like a farm's: (ax, az) along, (ox, oz) toward the cliff, right-handed.
-- A dirt track runs to each from the Farm Loop (track: { x0, z0, x1, z1 }, road end first), a
-- signpost where it leaves the road (post: { x, z, y, dx, dz }: dx, dz along the track).
export type Camp = { kind: string, name: string, x: number, z: number, y: number, ax: number, az: number, ox: number, oz: number, seed: number, track: { number }?, post: { [string]: number }? }
local CAMPS: { Camp } = {}
Landscape.CAMPS = CAMPS
Landscape.CAMP_W, Landscape.CAMP_D, Landscape.CAMP_BACK = 100, 110, 60
local CAMP_YARD_GAP = 16 -- a camp's track keeps this far from a farm's yard (its fences stand on the edge)
-- The camp whose pad is nearest (x, z): how far outside its pad (0 on it), and the camp; huge,
-- nil far from all.
function Landscape.camp(x: number, z: number): (number, Camp?)
	local best, bestC = math.huge, nil
	for _, c in CAMPS do
		local dx, dz = x - c.x, z - c.z
		if math.abs(dx) < 260 and math.abs(dz) < 260 then
			local du = math.max(0, math.abs(dx * c.ax + dz * c.az) - Landscape.CAMP_W / 2)
			local dv = math.max(0, math.abs(dx * c.ox + dz * c.oz) - Landscape.CAMP_D / 2)
			local d = math.sqrt(du * du + dv * dv)
			if d < best then
				best, bestC = d, c
			end
		end
	end
	return best, bestC
end

-- Whether a camp's track straight from (x0, z0) to (x1, z1) keeps out of every farm's yard.
local function clearOfYards(x0: number, z0: number, x1: number, z1: number): boolean
	local n = math.ceil(math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 8)
	for k = 0, n do
		if Landscape.yard(x0 + (x1 - x0) * k / n, z0 + (z1 - z0) * k / n) < CAMP_YARD_GAP then
			return false
		end
	end
	return true
end

do
	-- { kind, name, outward x, z, along }: along the side's own straight (anticlockwise from above).
	local LIST = {
		{ "ranger", "IRONCRAG RANGER STATION", 0, -1, 1500 },
		{ "lookout", "EAGLE ROCK LOOKOUT", 1, 0, 2700 },
		{ "stargazer", "STARGAZER POINT", 0, 1, 900 },
		{ "quarry", "OLD GRANITE QUARRY", -1, 0, 1400 },
	}
	for i, c in LIST do
		local ox, oz = c[3], c[4]
		local tx, tz = -oz, ox
		local ex, ez = ox * Landscape.REACH + tx * c[5], oz * Landscape.REACH + tz * c[5]
		-- The cliff's foot there, then the pad's middle CAMP_BACK in front of it.
		local depth = Landscape.rimCliff(ex, ez)
		for _ = 1, 2 do
			depth = Landscape.rimCliff(ex - ox * depth, ez - oz * depth)
		end
		local back = depth + Landscape.CAMP_BACK
		local x, z = ex - ox * back, ez - oz * back
		local y = Landscape.sample(x, z).h
		local camp: Camp = { kind = c[1], name = c[2], x = x, z = z, y = y, ax = oz, az = -ox, ox = ox, oz = oz, seed = 700 + i }
		-- The track: from the nearest point of the Farm Loop to the pad's front whose way there keeps
		-- out of every farm's yard.
		local fx, fz = x - ox * Landscape.CAMP_D / 2, z - oz * Landscape.CAMP_D / 2
		local best, bestD = nil, math.huge
		for _, q in ROADS[Landscape.FARM_ROAD] do
			local d = (q[1] - fx) ^ 2 + (q[2] - fz) ^ 2
			if d < bestD and clearOfYards(q[1], q[2], fx, fz) then
				best, bestD = q, d
			end
		end
		if best then
			camp.track = { best[1], best[2], fx, fz }
			local len = math.sqrt(bestD)
			local dx, dz = (fx - best[1]) / len, (fz - best[2]) / len
			-- The post beside the track, just off the road's verge.
			local px, pz = best[1] + dx * 24 + dz * 9, best[2] + dz * 24 - dx * 9
			camp.post = { x = px, z = pz, y = 0, dx = dx, dz = dz }
		end
		table.insert(CAMPS, camp)
	end
	-- (The posts' ground, once every camp is in.)
	for _, camp in CAMPS do
		if camp.post then
			camp.post.y = Landscape.sample(camp.post.x, camp.post.z).h
		end
	end
end

-- The Old Granite Quarry's cut into the cliff behind its camp (Kegan, 2026-12-18: the quarry
-- must read as a real quarry, in the cliff's own rock): in the camp's frame (u along the cliff, v
-- in toward it), bench k runs from v = QUARRY_FRONT + k * QUARRY_STEP back, its floor QUARRY_RISE
-- higher than the one before and narrower by 3 a side; the bottom bench is built up to its height
-- in front of the cliff's foot (the mine's mouth goes into its face: a slot down to the pad, roofed
-- by FarmProps.quarry's rock), the rest cut down into the cliff wherever it stands higher. Its
-- sides ease back into the cliff over QUARRY_EDGE.
Landscape.QUARRY_FRONT, Landscape.QUARRY_STEP, Landscape.QUARRY_RISE, Landscape.QUARRY_HALF = 57, 12, 24, 48
Landscape.QUARRY_MOUTH = 6.4 -- the mine's slot's half width (its timber frame's outer edge)
Landscape.QUARRY_SLOT = 11 -- how far the mine's slot runs into the bottom bench
Landscape.QUARRY_BLOCK = 6
local QUARRY_EDGE = 10
-- How far face k (k >= 1: the face rising to bench k; 0: the bottom bench's own front) stands
-- forward of its line at u: 0 to 3 studs, block by block. The bottom bench's front stays true
-- by the mine and its ladder (|u| < 26) and keeps off the pad (1.5 at most).
function Landscape.quarryJag(u: number, k: number): number
	if k <= 0 and math.abs(u) < 26 then
		return 0
	end
	local b = math.floor(u / Landscape.QUARRY_BLOCK)
	return (if k <= 0 then -1.5 else -3) * hash(b, k, 431)
end

-- Is (x, z) in or round the quarry's cut (the cliff it is cut into included)? Its rock shows
-- its strata there (Landscape.quarryStrata), the cut's faces and the cliff round them alike.
function Landscape.inQuarry(x: number, z: number): boolean
	for _, c in CAMPS do
		if c.kind == "quarry" then
			local dx, dz = x - c.x, z - c.z
			local u = dx * c.ax + dz * c.az
			local v = dx * c.ox + dz * c.oz
			local reach = 90 + 30 * fbm(u / 40, v / 40, 432, 2)
			return v > Landscape.QUARRY_FRONT - 6 and v < 320 and math.abs(u) < reach
		end
	end
	return false
end

-- The quarry's rock at height y: courses of grey granite and darker slate, a few studs each,
-- like the lifts it was cut in.
function Landscape.quarryStrata(x: number, y: number, z: number): string
	local course = math.floor((y + 3 * fbm(x / 60, z / 60, 433, 2)) / 5)
	return if hash(course, 0, 434) < 0.45 then "Slate" else "Rock"
end
-- The mine's mouth and the ground right in front of it: narrower than the samples the Terrain is
-- filled in from (server/Landscape), the slot vanished between them and the snow stood up behind the
-- mine's boards (Studio, 2026-12-28). Columns there take the cut's own height. Gives the pad's level,
-- whether it's in the slot itself, and past the tunnel's dark end the height the rock closes over it
-- again: Roblox draws rock half a voxel out of its columns, so rock right behind the dark end stood in
-- front of it, a pale wall in the open tunnel (Studio, 2026-12-28).
Landscape.QUARRY_BEHIND = 4 -- how much further in than the slot it's clear
Landscape.QUARRY_ROOF = 16
function Landscape.quarryMouth(x: number, z: number): (number?, boolean, number?)
	for _, c in CAMPS do
		if c.kind == "quarry" then
			local dx, dz = x - c.x, z - c.z
			local u = math.abs(dx * c.ax + dz * c.az)
			local v = dx * c.ox + dz * c.oz
			local back = Landscape.QUARRY_FRONT + Landscape.QUARRY_SLOT
			if u < 14 and v > Landscape.QUARRY_FRONT - 12 and v < back + Landscape.QUARRY_BEHIND + 4 then
				local slot = u < Landscape.QUARRY_MOUTH and v > Landscape.QUARRY_FRONT - 1 and v < back + Landscape.QUARRY_BEHIND
				return c.y, slot, if slot and v >= back then c.y + Landscape.QUARRY_ROOF else nil
			end
		end
	end
	return nil, false, nil
end

function Landscape.quarryCut(camp: Camp, x: number, z: number, h: number): number
	local dx, dz = x - camp.x, z - camp.z
	local u = dx * camp.ax + dz * camp.az
	local v = dx * camp.ox + dz * camp.oz
	if v < Landscape.QUARRY_FRONT - 3 then
		return h
	end
	-- Each face is cut in blocks QUARRY_BLOCK wide, every block's face standing a little
	-- forward of its line (Landscape.quarryJag), so no face is one flat sheet: the bench is the
	-- last face at or in front of v.
	local function face(i: number): number
		return Landscape.QUARRY_FRONT + i * Landscape.QUARRY_STEP + Landscape.quarryJag(u, i)
	end
	local k = math.floor((v - Landscape.QUARRY_FRONT) / Landscape.QUARRY_STEP)
	if v >= face(k + 1) then
		k += 1
	elseif v < face(k) then
		k -= 1
	end
	if k < 0 then
		return h
	end
	local half = Landscape.QUARRY_HALF - 3 * k
	if half <= 6 then
		return h
	end
	local out = math.abs(u) - half
	if out >= QUARRY_EDGE then
		return h
	end
	local floor = camp.y + Landscape.QUARRY_RISE * (k + 1)
	local want: number
	if k == 0 then
		-- The bottom bench, the mine's slot through its face.
		want = if math.abs(u) < Landscape.QUARRY_MOUTH and v < Landscape.QUARRY_FRONT + Landscape.QUARRY_SLOT then camp.y else floor
	else
		want = math.min(h, floor)
	end
	return if out <= 0 then want else lerp(want, h, smooth(0, QUARRY_EDGE, out))
end

-- How far (x, z) is from the middle of a camp's track (huge far from all).
function Landscape.campTrack(x: number, z: number): number
	local best = math.huge
	for _, c in CAMPS do
		local t = c.track
		if t and x > math.min(t[1], t[3]) - 40 and x < math.max(t[1], t[3]) + 40 and z > math.min(t[2], t[4]) - 40 and z < math.max(t[2], t[4]) + 40 then
			local dx, dz = t[3] - t[1], t[4] - t[2]
			local len2 = dx * dx + dz * dz
			local k = math.clamp(((x - t[1]) * dx + (z - t[2]) * dz) / len2, 0, 1)
			best = math.min(best, math.sqrt((t[1] + dx * k - x) ^ 2 + (t[2] + dz * k - z) ^ 2))
		end
	end
	return best
end
Landscape.TRACK_HALF = 5 -- a camp track's width each side of its middle



-- The shipwreck cove (shared/Cove; Kegan, 2026-12-18): a crescent of sand on the lake's east shore
-- under a sheer cliff, the wreck aground on it, a waterfall spilling over the cliff into a pool at
-- its foot (the sea cave lies behind it, deep under the ridge). In the cove's frame u = x - COVE_X
-- (east, into the land), v = z - COVE_Z (along the shore): the cliff's foot curves round the beach
-- (Landscape.coveFoot), its top at COVE_TOP, the falls' notch at v = COVE_FALLS_V with a stream bed
-- running back east from it, and the pool under the falls. It eases back into the land past
-- |v| 115..165.
Landscape.COVE = { x = COVE_X, z = COVE_Z, top = 46, notch = 41, fallsV = 45, poolR = 9 }
function Landscape.coveFoot(v: number): number
	return 38 - 0.0045 * v * v
end
-- The beach's top at u (the same all along it): from just under the water at the lake's edge up to
-- the cliff's foot.
function Landscape.coveBeach(u: number): number
	return -2.6 + (u + 32) * 0.062
end
function Landscape.coveCut(x: number, z: number, h: number): number
	local c = Landscape.COVE
	local u, v = x - c.x, z - c.z
	local av = math.abs(v)
	if av >= 165 or u < -62 or u > 150 then
		return h
	end
	local foot = Landscape.coveFoot(v)
	local beach = Landscape.coveBeach(math.min(u, foot))
	local notch = math.abs(v - c.fallsV) < 8
	local top = (if notch then c.notch + math.max(0, u - foot) * 0.04 else c.top + 2.5 * math.sin(v / 23 + 0.6) + 1.5 * math.sin(v / 9))
	local want: number
	if u < foot then
		-- The beach, sinking into the lake's bed past its edge; the pool under the falls.
		want = lerp(h, beach, smooth(-62, -30, u))
		local pu, pv = u - (Landscape.coveFoot(c.fallsV) - 7), v - c.fallsV
		local pd = math.sqrt(pu * pu + pv * pv)
		if pd < c.poolR + 3 then
			want -= 1.8 * (1 - smooth(c.poolR - 3, c.poolR + 3, pd))
		end
	else
		-- The cliff: a sheer face, then its top easing back into the ridge behind.
		local face = lerp(beach, top, smooth(foot, foot + 7, u))
		want = lerp(face, math.max(h, beach), smooth(foot + 25, foot + 100, u))
	end
	return lerp(h, want, 1 - smooth(115, 165, av))
end
-- Whether (x, z) is the cove's sand (the beach, out to the water) or its cliff.
function Landscape.inCove(x: number, z: number): (boolean, boolean)
	local c = Landscape.COVE
	local u, v = x - c.x, z - c.z
	if math.abs(v) > 140 or u < -40 or u > 140 then
		return false, false
	end
	local foot = Landscape.coveFoot(v)
	return u < foot + 1, u >= foot + 1 and u < foot + 30
end

-- Winter: the lake's ice reaches up its shores to the ground's height iceLine(x, z), a ragged
-- line from the water's own line down to 2.2 studs under it (so it wanders a few dozen studs up and
-- down the cove's gentle beach, never a straight edge; Kegan, 2026-12-21: "no hard lines"), and
-- never up onto dry ground (the pool under the cove's falls stays as it is).
-- server/Landscape lays the ice flush with the ground there and lets it rise to the lake's level
-- over the next ICE_RISE studs of depth, so it meets sand and banks without a ledge.
function Landscape.iceLine(x: number, z: number): number
	return Landscape.WATER - 2.2 * smooth(0.28, 0.72, fbm(x / 22, z / 22, 471, 3))
end

-- The snow line: higher outside the winter.
function Landscape.snowLine(season: string?): number
	return if season == "winter" then 190 else 255
end

-- The farmland's patchwork: fields FIELD_X by FIELD_Z (each row slid along a little), parted by
-- grass margins, each a crop (LeafyGrass, the season's crop colour), pasture (Grass), ploughed
-- rows (Mud and Ground) or a crop in rows. In winter they lie under snow (the ploughed rows too:
-- Landscape.material).
local FIELD_X, FIELD_Z, MARGIN = 240, 180, 5
-- Which field (x, z) is in: "margin" (the grass between fields), "pasture", "crop", "plough" or
-- "rows"; and the field's cell.
function Landscape.fieldKind(x: number, z: number): (string, number, number)
	local iz = math.floor(z / FIELD_Z)
	local slide = hash(iz, 0, 92) * FIELD_X
	local ix = math.floor((x + slide) / FIELD_X)
	local fx, fz = (x + slide) - ix * FIELD_X, z - iz * FIELD_Z
	if fx < MARGIN or fz < MARGIN then
		return "margin", ix, iz
	end
	local kind = hash(ix, iz, 91)
	return if kind < 0.3 then "pasture" elseif kind < 0.55 then "crop" elseif kind < 0.8 then "plough" else "rows", ix, iz
end
Landscape.FIELD_X, Landscape.FIELD_Z, Landscape.FIELD_MARGIN = FIELD_X, FIELD_Z, MARGIN
-- A ploughed or row-crop field's stripes are STRIPE wide; they run along z (stripes follow on
-- from each other along x) where rowsAcross says so, else along x. On a "rows" field the even
-- stripes are the crop (LeafyGrass), the odd ones bare soil between.
Landscape.STRIPE = 8
function Landscape.rowsAcross(ix: number, iz: number): boolean
	return hash(ix, iz, 93) < 0.5
end
function Landscape.fieldSlide(iz: number): number
	return hash(iz, 0, 92) * FIELD_X
end

function Landscape.field(x: number, z: number, season: string?): string
	local iz = math.floor(z / FIELD_Z)
	local slide = hash(iz, 0, 92) * FIELD_X
	local ix = math.floor((x + slide) / FIELD_X)
	local fx, fz = (x + slide) - ix * FIELD_X, z - iz * FIELD_Z
	if fx < MARGIN or fz < MARGIN then
		return "Grass"
	end
	local kind = hash(ix, iz, 91)
	local across = hash(ix, iz, 93) < 0.5
	local stripe = math.floor((if across then x else z) / Landscape.STRIPE) % 2 == 0
	local winter = season == "winter"
	if kind < 0.3 then
		return if winter then "Snow" else "Grass"
	elseif kind < 0.55 then
		return if winter then "Snow" else "LeafyGrass"
	elseif kind < 0.8 then
		return if winter then "Snow" else "Ground"
	end
	return if winter then "Snow" elseif stripe then "LeafyGrass" else "Ground"
end

-- Red rock (the Sundown Badlands' cliffs, and the rim by the +x/+z corner) at height y, with the
-- ground's slope there: Sandstone, whose own texture is laid in strata, Sand on the gentle slopes
-- and scree. (No bands of Limestone: it draws golden yellow in ruled lines, Studio 2026-12-26.
-- shared/Desert uses it for its own cliffs.)
function Landscape.redRock(x: number, y: number, z: number, slope: number): string
	if slope > 0.55 then
		return "Sandstone"
	end
	return if fbm(x / 50, z / 50, 422, 2) > 0.62 then "Sandstone" else "Sand"
end

-- The grey stone of the rim's cliffs: in winter under snow all over, their own folds shading it
-- (bare stone in bands read as a row of dark trees along the foot, and in patches as stains or
-- camouflage, Studio 2026-12-26); the rest of the year plain Slate, which draws smooth and soft.
-- (Bands of Slate and Rock drew as black stripes across a heap of brown leaves, the same day: Rock
-- draws in blocky facets and repeats like carpet, so no big face is made of it.)
-- server/Landscape asks per voxel.
function Landscape.cliffRock(_x: number, _y: number, _z: number, season: string?): string
	return if season == "winter" then "Snow" else "Slate"
end

-- What the top of the ground at a point is made of: "Asphalt", "Pavement", "Sand", "Snow",
-- "Rock", "Slate" (the rim's strata and scree), "Ground" (forest floor, farm yards), "Grass", or in the farmland's fields also
-- "LeafyGrass" (crops) and "Mud" (ploughed rows). slope: rise over run there.
local function baseMaterial(x: number, z: number, s: Sample, slope: number, season: string?): string
	if s.road < Landscape.OLD_GRAVEL + 3 then
		local _, _, kind = Landscape.road(x, z)
		if kind == Landscape.OLD and not overTunnel(x, z) then
			-- The Old Velora Road: worn asphalt crumbling at its edges, a few patched potholes, a
			-- gravel verge (kept clear in winter too: it shows the way).
			local edge = Landscape.OLD_HALF + 1.6 * (fbm(x / 16, z / 16, 410, 2) - 0.5) * 2
			if s.road < edge then
				-- (The potholes are filled with grey stone: Ground, the meadow's earth, read as a patch
				-- of grass in the road, Studio 2026-12-21.)
				return if s.road < edge - 2 and fbm(x / 7, z / 7, 411, 2) > 0.74 then "Slate" else "Asphalt"
			end
			if s.road < Landscape.OLD_GRAVEL then
				return "Ground"
			end
		end
	end
	if s.road < Landscape.ROAD_HALF and not Landscape.underBridge(x, z) then
		return "Asphalt"
	end
	if s.road < Landscape.PAVED and Landscape.cityDistance(x, z) > 20 and not Landscape.underBridge(x, z) then
		return "Asphalt"
	end
	if s.road < Landscape.SHOULDER and not Landscape.underBridge(x, z) then
		-- (The Sundown Gap's verge is the desert's pale gravel, shared/Desert.material.)
		local _, _, kind = Landscape.road(x, z)
		if kind == Landscape.SUNDOWN then
			return "Limestone"
		end
		-- (Whitepine Pass's verge is ploughed snow, as up in Snowcrest: no paving showing through. In
		-- winter it lies right up to every country road's asphalt: Pavement draws as paving brick,
		-- which showed in broken bits through the snow all along it, Studio 2026-12-26.)
		local snowed = kind == Landscape.WHITEPINE or (season == "winter" and Landscape.cityDistance(x, z) > 20)
		if snowed then
			return "Snow"
		end
		return if Landscape.cityDistance(x, z) > 20 then "Ground" else "Pavement"
	end
	if s.yard and s.yard < 3 then
		return "Ground"
	end
	if math.max(math.abs(x), math.abs(z)) > Landscape.COUNTRY then
		if Landscape.campTrack(x, z) < Landscape.TRACK_HALF then
			-- (A dirt track, kept clear in winter too: it shows the way.)
			return "Ground"
		end
		if math.max(math.abs(x), math.abs(z)) > Landscape.REACH - Landscape.RIM then
			local off, c = Landscape.camp(x, z)
			if off < 1 and c then
				if season == "winter" then
					-- (The pad lies under snow, but the track runs on over it to the camp itself: it
					-- stopped short at the pad's edge.)
					local dx, dz = x - c.x, z - c.z
					local u, v = dx * c.ax + dz * c.az, dx * c.ox + dz * c.oz
					local half = Landscape.TRACK_HALF + 1.5 + 3 * (fbm(x / 14, z / 14, 450, 2) - 0.5)
					return if v < 3 and math.abs(u) < half then "Ground" else "Snow"
				end
				return "Ground"
			end
		end
	end
	if Landscape.parkTrack(x, z) < Landscape.PARK_TRACK_HALF - 1.5 then
		-- (The theme park's old track: bare earth, grass creeping in at its edges.)
		return "Ground"
	end
	if Landscape.shackTrack(x, z) < Landscape.SHACK_TRACK_HALF + 2.5 * (fbm(x / 14, z / 14, 733, 2) - 0.5) then
		-- (The track to the shack in the woods: earth, kept clear in winter: it shows the way.)
		return "Ground"
	end
	if (Landscape.manorDrive(x, z)) < Landscape.DRIVE_HALF then
		-- (Grimsworth Manor's gravel drive, kept clear in winter: it shows the way up.)
		return "Slate"
	end
	-- (Not on the rock itself: a brown patch up its face over the track gave the door away.)
	if z < LAB.face - 1 and (Landscape.labTrack(x, z)) < Landscape.TRACK_HALF + 1 + 3 * (fbm(x / 14, z / 14, 611, 2) - 0.5) then
		-- (The track into the south cliffs: earth, worn through the snow by something heavy.)
		return "Ground"
	end
	if Landscape.cityDistance(x, z) <= 0 then
		return "Pavement"
	end
	-- The rim (Landscape.rim): scree at its foot, bare rock and darker slate in the cliff's
	-- strata, snow on the gentler tops.
	local rim = if math.max(math.abs(x), math.abs(z)) > Landscape.REACH - Landscape.RIM then Landscape.rim(x, z) else 0
	if rim > 1.5 then
		local winter = season == "winter"
		local lift = s.h - EDGE_Y
		-- (Where the grey rock gives way to it, the two mix in patches and bands over hundreds of
		-- studs: no seam down the cliffs.)
		local red = Landscape.rimRed(x, z)
		if red >= 1 or (red > 0 and fbm(x / 60 + s.h / 45, z / 60, 423, 3) < red * 1.1 - 0.05) then
			-- By the +x/+z corner, the desert's rock (shared/Desert.rock): red sandstone in bands, pale
			-- sand on its scree, no snow.
			return Landscape.redRock(x, s.h, z, slope)
		end
		-- By the +x/-z corner, Snowcrest Peaks' mountains: snow, in every season (patchy where it gives way to the rim's own look).
		local snowy0 = Landscape.rimSnow(x, z)
		if snowy0 > 0 and fbm(x / 70 + s.h / 50, z / 70, 425, 3) < snowy0 * 1.1 - 0.05 then
			return "Snow"
		end
		if slope > 1.1 then
			return Landscape.cliffRock(x, s.h, z, season)
		end
		local snowy = (if winter then 120 else 230) + 50 * (fbm(x / 200, z / 200, 406, 2) - 0.5)
		if lift > snowy or (winter and slope < 0.5) then
			return "Snow"
		end
		if winter then
			-- (The slopes between, as the cliffs.)
			return Landscape.cliffRock(x, s.h, z, season)
		end
		if slope > 0.6 or lift > 60 then
			return "Slate"
		end
		-- The scree: loose stone and earth, tufts of grass where it's flattest.
		local mix = fbm(x / 40, z / 40, 407, 2)
		return if mix > 0.58 then "Slate" elseif mix > 0.42 or slope > 0.3 then "Ground" else "Grass"
	end
	if math.max(math.abs(x), math.abs(z)) > Landscape.COUNTRY + 60 and slope < 0.35 then
		return Landscape.field(x, z, season)
	end
	-- The shipwreck cove: sand to the cliff's foot, then bare rock in bands up its face.
	local sand, cliff = Landscape.inCove(x, z)
	if sand then
		return "Sand"
	elseif cliff and slope > 0.9 then
		local band = math.floor((s.h + 3 * math.sin(z / 17)) / 7) % 3
		return if band == 1 then "Slate" else "Rock"
	end
	if s.lake < 1.25 and s.h < Landscape.WATER + 2 then
		return "Sand"
	end
	local snowy = Landscape.snowLine(season) + 40 * (fbm(x / 160, z / 160, 50, 2) - 0.5)
	if s.h > snowy and slope < 1.3 then
		return "Snow"
	end
	if slope > 0.85 or (slope > 0.55 and s.h > 110) then
		-- (The mountains' stone: Slate, as the rim's. In winter snow lies on all but the sheerest: all
		-- bare, they stood near black against the white land, seen from every town, Studio 2026-12-26.)
		return if season == "winter" and slope < 1.5 then "Snow" else "Slate"
	end
	if season == "winter" then
		-- Snow lies over the countryside, as on its trees and the farmland's fields, on the steeper
		-- banks too (frosted grass showing through there drew as lone olive blots, Studio 2026-12-26).
		return "Snow"
	end
	local _, _, south = sides(x, z)
	if south > 0.45 and fbm(x / 300, z / 300, 60, 3) > 0.48 then
		return "Ground"
	end
	return "Grass"
end

-- Ground blending (Kegan, 2026-12-25: "texture splatting"). baseMaterial's ground types meet in
-- hard lines (the verge's edge, a yard's edge, a field's edge); here they fray into each other
-- over a few studs. Terrain voxels are 4 studs and Roblox blends the textures of neighbouring
-- voxels, so a noisy edge a couple of voxels wide reads as one ground wearing into the next. Only
-- the soft ground (grass, snow, crops) is worn: rock, sand, water, roads keep theirs.
-- The far copy (tools/landfar/dump.luau) averages these same materials, so it matches.
local SOFT = { Grass = true, Snow = true, LeafyGrass = true }
Landscape.WORN = 9 -- a road's worn verge reaches at most this far past its shoulder
-- t from 0 (the edge, worn) to 1 (the band's far side, untouched): worn here?
local function frayed(x: number, z: number, t: number, seed: number): boolean
	if t <= 0 then
		return true
	elseif t >= 1 then
		return false
	end
	-- Patches about two voxels across, thinning out across the band.
	return fbm(x / 9, z / 9, seed, 2) > 0.3 + 0.45 * t
end

function Landscape.material(x: number, z: number, s: Sample, slope: number, season: string?): string
	local m = baseMaterial(x, z, s, slope, season)
	local winter = season == "winter"
	if winter and m == "Mud" and not (s.yard and s.yard < 3) then
		-- A ploughed field's furrows in winter lie under the snow: they ran as hard brown stripes
		-- ruled across it (Kegan, 2026-12-26: seamless).
		if math.max(math.abs(x), math.abs(z)) > Landscape.COUNTRY + 60 and Landscape.fieldKind(x, z) == "plough" then
			return "Snow"
		end
	end
	if m == "Ground" then
		-- The farmyards' and camp tracks' bare earth: churned to mud in patches.
		if (s.yard and s.yard < 3) or (math.max(math.abs(x), math.abs(z)) > Landscape.COUNTRY and Landscape.campTrack(x, z) < Landscape.TRACK_HALF) then
			if winter and s.yard and s.yard < 3 then
				-- (In winter a yard lies under the snow like the fields round it: part bare, its earth
				-- drew as olive and straw-yellow blots, Studio 2026-12-26.)
				return "Snow"
			end
			return "Ground"
		end
		return m
	end
	if not SOFT[m] or slope > 0.6 then
		return m
	end
	-- 1. A road's verge: worn earth past its pale shoulder, out to WORN (wider and narrower along it).
	local past = s.road - Landscape.SHOULDER
	if past >= 0 and past < Landscape.WORN and not winter and not Landscape.underBridge(x, z) and Landscape.cityDistance(x, z) > 0 then
		local width = 4 + 6 * fbm(x / 70, z / 70, 432, 2)
		if frayed(x, z, past / width, 433) then
			local _, _, kind = Landscape.road(x, z)
			-- (Whitepine Pass through its gorge: ploughed snow right up to the road, as in Snowcrest.)
			local snowed = kind == Landscape.WHITEPINE and Landscape.rimSnow(x, z) > 0.4
			if kind ~= Landscape.OLD and not snowed then
				return if kind == Landscape.SUNDOWN then "Sand" else "Ground"
			end
		end
	end
	-- 2. A farmyard's edge: its earth trodden out into the grass round it (not out
	-- into the winter's snow: it drew the yard's outline).
	if s.yard and s.yard < 3 + 7 and not winter and frayed(x, z, (s.yard - 3) / 7, 435) then
		return "Ground"
	end
	local m2 = math.max(math.abs(x), math.abs(z))
	if m2 > Landscape.COUNTRY then
		-- 3. A camp's dirt track: its edges frayed into the ground beside it.
		local track = Landscape.campTrack(x, z)
		if track < Landscape.TRACK_HALF + 5 and frayed(x, z, (track - Landscape.TRACK_HALF) / 5, 437) then
			return "Ground"
		end
		if winter and m == "Grass" and Landscape.fieldKind(x, z) == "margin" then
			-- (In winter the grass strips between the fields lie under the snow too: they ruled thin
			-- green lines, or dashes, across the snowfields, Kegan 2026-12-26: seamless.)
			return "Snow"
		end
		if m2 > Landscape.COUNTRY + 60 and m2 < Landscape.REACH - Landscape.RIM and slope < 0.35 then
			-- 4. The fields: a tractor track worn down some of the grass strips between them (muddy
			-- earth; snowed over in winter), and every field's edge ragged.
			local iz = math.floor(z / FIELD_Z)
			local ix = math.floor((x + Landscape.fieldSlide(iz)) / FIELD_X)
			local fx = (x + Landscape.fieldSlide(iz)) - ix * FIELD_X
			local fz = z - iz * FIELD_Z
			-- How far from the middle line of the nearest strip along x and along z (each field's
			-- strips are its low-x and low-z sides; the next field's lie past its far sides), and
			-- whether a track runs down it.
			local half = MARGIN / 2
			local dx, ox = math.abs(fx - half), ix
			if FIELD_X + half - fx < dx then
				dx, ox = FIELD_X + half - fx, ix + 1
			end
			local dz, oz = math.abs(fz - half), iz
			if FIELD_Z + half - fz < dz then
				dz, oz = FIELD_Z + half - fz, iz + 1
			end
			local alongX = dx <= dz
			local d = math.min(dx, dz) - half -- < 0 in the strip
			local track = if alongX then hash(ox, iz, 95) < 0.4 else hash(math.floor(x / FIELD_X), oz, 96) < 0.4
			if track and not winter and d < 4 and frayed(x, z, d / 4, 439) then
				return "Ground"
			end
			if winter then
				return m -- (the strips: below)
			end
			-- (The strip keeps its width; only its grass reaches out into the field, raggedly.)
			if d >= 0 and d < 3 * fbm(x / 7, z / 7, 438, 2) - 0.6 then
				return if track then "Ground" else "Grass"
			end
		end
	end
	return m
end

-- ---------------------------------------------------------------------------------------------
-- Clearings: spots in the woods kept free of trees, bushes, rocks and grass, for something built
-- there. The Catacombs' hidden shack (shared/Catacombs.SHACK): every scatterer asks clearing().

-- Where the Star Circle's falling star lands (shared/StarCircle: the secret's last step), in the
-- south woods' hills.
Landscape.STAR_CRATER = { x = 1800, z = 4180, r = 26 }
Landscape.CLEARINGS = {
	{ x = 3700, z = 4400, r = 30 }, -- the Catacombs' shack in the south-east woods
	{ x = PARK.x, z = PARK.z, r = PARK.r }, -- Hollow Pines Funland (shared/ThemePark), and its track
	{ x = COVE_X - 5, z = COVE_Z, r = 100 }, -- the shipwreck cove's beach (shared/Cove)
	Landscape.STAR_CRATER, -- the falling star's crater
	{ x = 5670, z = -81, r = 36 }, -- the lost Line Zero carriage (shared/LostCarriage.SITE)
}
-- The barn finds' hidden old sheds in the woods (shared/BarnSheds, shared/BarnShed): their ground.
do
	local env = (getfenv(1) :: any)
	local sheds = if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BarnSheds")) :: any
		else (require :: any)("./BarnSheds")
	for _, s in sheds do
		table.insert(Landscape.CLEARINGS, { x = s.x, z = s.z, r = 24 })
	end
end
-- Whether (x, z) is in a clearing, or within margin studs of one.
function Landscape.clearing(x: number, z: number, margin: number?): boolean
	if Landscape.parkTrack(x, z) < Landscape.PARK_TRACK_HALF + (margin or 0) then
		return true
	end
	-- (Grimsworth Manor's pad and its drive, verges and all.)
	if Landscape.manorPad(x, z) < 4 + (margin or 0) or (Landscape.manorDrive(x, z)) < Landscape.DRIVE_HALF + 4 + (margin or 0) then
		return true
	end
	-- (The shack's track and the lantern posts beside it.)
	if Landscape.shackTrack(x, z) < Landscape.SHACK_TRACK_HALF + 5 + (margin or 0) then
		return true
	end
	if (Landscape.labTrack(x, z)) < LAB_BED + 2 + (margin or 0) then
		return true
	end
	if (Landscape.coastPit(x, z)) < 2 + (margin or 0) then
		return true
	end
	for _, c in Landscape.CLEARINGS do
		local r = c.r + (margin or 0)
		if (x - c.x) ^ 2 + (z - c.z) ^ 2 < r * r then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------------------------------------
-- Trees: { x, z, y (ground), kind ("pine" | "oak"), scale, turn }

Landscape.CROWN = 6.6 -- how far a tree's crown reaches from its trunk, at scale 1

function Landscape.trees(season: string?): { { any } }
	local out: { { any } } = {}
	local CELL_T = 85
	local lo = math.floor(-Landscape.COUNTRY / CELL_T)
	local hi = math.ceil(Landscape.COUNTRY / CELL_T)
	for ix = lo, hi do
		for iz = lo, hi do
			local x = (ix + 0.15 + 0.7 * hash(ix, iz, 7)) * CELL_T
			local z = (iz + 0.15 + 0.7 * hash(ix, iz, 8)) * CELL_T
			local m = math.max(math.abs(x), math.abs(z))
			local t = m - Landscape.INNER
			if t < 90 or t > BAND - 40 then
				continue
			end
			local n, e, s, w = sides(x, z)
			-- Forests come in clumps.
			local clump = smooth(0.42, 0.62, fbm(x / 650, z / 650, 70, 3))
			local density = (0.44 * s + 0.4 * w + 0.3 * e + 0.3 * n) * (0.25 + 0.75 * clump)
			if hash(ix, iz, 9) > density then
				continue
			end
			local here = Landscape.sample(x, z)
			local scale = 3.6 + 3 * hash(ix, iz, 11)
			-- Its whole crown (the towns' oak and pine reach about 6.6 studs round at scale 1) kept
			-- off the road and its shoulders (shared/RoadClear's rule for everything that grows).
			if here.road < Landscape.SHOULDER + Landscape.CROWN * scale + 2 or here.lake < 1.35 or here.h > Landscape.snowLine(season) - 30 then
				continue
			end
			if Landscape.underBridge(x, z) or Landscape.clearing(x, z, Landscape.CROWN * scale) then
				continue
			end
			local dx = Landscape.sample(x + 6, z).h - Landscape.sample(x - 6, z).h
			local dz = Landscape.sample(x, z + 6).h - Landscape.sample(x, z - 6).h
			local slope = math.sqrt(dx * dx + dz * dz) / 12
			if slope > 0.6 then
				continue
			end
			local kind = if w > 0.5 and hash(ix, iz, 10) < 0.55 then "oak" else "pine"
			local tree: { any } = { x, z, here.h, kind, scale, hash(ix, iz, 12) * 2 * math.pi }
			table.insert(out, tree)
		end
	end
	-- Thick woods round the old fairground, so it's found, not seen from the loop road
	-- (only the Big Wheel's top shows over the pines).
	local pk = PARK
	local CELL_P = 30
	local nearby = {}
	for _, t in out do
		if math.abs(t[1] - pk.x) < pk.r + 220 and math.abs(t[2] - pk.z) < pk.r + 220 then
			table.insert(nearby, t)
		end
	end
	for ix = -12, 12 do
		for iz = -12, 12 do
			local x = pk.x + (ix + 0.1 + 0.8 * hash(ix, iz, 31)) * CELL_P
			local z = pk.z + (iz + 0.1 + 0.8 * hash(ix, iz, 32)) * CELL_P
			local d = math.sqrt((x - pk.x) ^ 2 + (z - pk.z) ^ 2)
			if d < pk.r + 14 or d > pk.r + 170 or hash(ix, iz, 33) > 0.85 - (d - pk.r) / 400 then
				continue
			end
			local scale = 3.4 + 2.4 * hash(ix, iz, 34)
			local here = Landscape.sample(x, z)
			if here.road < Landscape.SHOULDER + Landscape.CROWN * scale + 2 or here.lake < 1.35 or here.h > Landscape.snowLine(season) - 30 then
				continue
			end
			if Landscape.underBridge(x, z) or Landscape.clearing(x, z, Landscape.CROWN * scale) or Landscape.inRock(x, z, 4) then
				continue
			end
			local dx = Landscape.sample(x + 6, z).h - Landscape.sample(x - 6, z).h
			local dz = Landscape.sample(x, z + 6).h - Landscape.sample(x, z - 6).h
			if math.sqrt(dx * dx + dz * dz) / 12 > 0.6 then
				continue
			end
			local crowded = false
			for _, t in nearby do
				if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < 16 * 16 then
					crowded = true
					break
				end
			end
			if crowded then
				continue
			end
			table.insert(out, { x, z, here.h, if hash(ix, iz, 35) < 0.3 then "oak" else "pine", scale, hash(ix, iz, 36) * 2 * math.pi })
		end
	end
	return out
end

return Landscape
