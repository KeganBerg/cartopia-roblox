--!strict
-- Mango Key (Kegan's pick, 2026-12-23): a sunny island out at sea past Velora City, reached by the
-- ferry from the Seaport. This is its shape, as plain arithmetic, so the server (server/Island
-- writes its ground as Terrain), the client (client/Island, client/Farmland) and the tests share it.
--
--   - the island: a rounded shore (Island.shore) with Port Sol's bay facing Velora, white beaches,
--     green land rising inland and Mount Ember, the volcano, in its middle (Island.sample)
--   - the sea round it: shallow turquoise water over sand out to the reef, then deep blue
--   - the Coast Road: one loop all the way round (Island.ROAD, a polyline at 8 studs), laid as parts
--     by client/Farmland (the road's spots), its ground levelled under it
--   - Port Sol: the harbour town on the bay, levelled into a pad (shared/IslandTown builds it)
--
-- World frame: x, z as everywhere; heights are world y (the sea's top is Island.WATER, 0). An angle
-- round the island is th = atan2(z - Z, x - X).

local Island = {}

Island.NAME = "MANGO KEY"
Island.X, Island.Z = -17200, -12300 -- the island's middle, about 8,000 studs out past Velora's back corner
Island.WATER = 0 -- the sea's top
Island.A, Island.B = 900, 760 -- the shore's half widths along x and z (before its bays and headlands)
-- Toward the Seaport's harbour (shared/Harbour's block, x -11,229, z -6,661): Port Sol and its bay face
-- that way, so the ferry comes in from Velora.
Island.PORT = math.atan2(-6661 - Island.Z, -11229 - Island.X)
Island.BEACH = 64 -- the sand's width, in from the water's edge
Island.ROAD_IN = 160 -- the Coast Road's middle line, this far in from the shore (bays aside)
Island.ROAD_HALF = 14 -- the road's half width: two lanes and a strip each side
Island.SLAB = 1.2 -- its parts' thickness (their top is the road's top)
Island.DEEP = -42 -- the sea floor out past the reef
-- The ground is written as Terrain inside this box (server/Island); out past it the sea is parts
-- (client/Island), its open water from here to the horizon.
Island.BOX = { x0 = Island.X - 1300, x1 = Island.X + 1300, z0 = Island.Z - 1150, z1 = Island.Z + 1150 }
Island.CHUNK = 128 -- studs across a chunk of it, on a grid from the world's middle (server/Island)
-- The sea's sheets (Island.seaSheets): under the Terrain's own water, and out past it.
Island.SEA_BED = -14 -- the sheet's top under the Terrain's water
Island.SEA_TOP = -1.6 -- the open sea's top: under the Terrain's water (drawn at 0, sloping down at its edge), or its side showed as a dark line
Island.SEA_BLEND = { x0 = 256, x1 = 136, z0 = 224, z1 = 176, steps = 20, top = 0.15, thick = 0.05 } -- the open sea fading in over the Terrain's outer water: how far in from each edge, in how many strips (paper thin, or each one's side showed as a dark line)
Island.LAGOON = -8 -- the lagoon's sand, past the slope off the beach
Island.SEA_UNDER = -4 -- the far slabs' top, under the open sea's tiles where they overlap
Island.SEA_NEAR = 10240 -- the open sea is in plain tiles this far from the island's middle
Island.SEA_FAR = 60000 -- and in four stretched slabs from there to the horizon
-- Mount Ember (its slopes, crater and lava are dressed in step 2): a cone over the land, its rim
-- round a crater.
Island.VOLCANO = { x = Island.X - 40, z = Island.Z - 60, r = 470, h = 300, crater = 80, deep = 55 }
-- Port Sol, the town on the bay: its stretch of the Coast Road (arc length from the port's middle,
-- studs), how far its pad reaches inland, and its level ground (the road's top there too).
Island.TOWN = { half = 175, inland = 74, y = 4.6 }
Island.BERTH_DEEP = -16 -- the dredged berth off Port Sol's pier
Island.PIER_N = 146 -- Port Sol's pier starts at the promenade's seawall, this far out from the road's middle
Island.PIER_HEAD = 200 -- ... and its T-head's sea side is this far out along it (shared/IslandTown)
-- How deep and wide the bay is (its middle at Island.PORT).
local BAY_DEEP, BAY_WIDE = 70, 0.32

local HALF_PI = math.pi / 2
local TAU = 2 * math.pi

-- ---- Noise (as shared/Landscape's: plain Luau and Roblox give the same ground) ------------------

local function hash(ix: number, iz: number, seed: number): number
	local n = bit32.bxor(ix * 73856093 % 4294967296, iz * 19349663 % 4294967296, seed * 83492791 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Island.hash = hash

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
Island.smooth = smooth

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function vnoise(x: number, z: number, seed: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	local ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	local a, b = hash(ix, iz, seed), hash(ix + 1, iz, seed)
	local c, d = hash(ix, iz + 1, seed), hash(ix + 1, iz + 1, seed)
	return lerp(lerp(a, b, ux), lerp(c, d, ux), uz)
end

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
Island.fbm = fbm

-- a - b as an angle, in -pi..pi.
local function turn(a: number, b: number): number
	local d = (a - b) % TAU
	if d > math.pi then
		d -= TAU
	end
	return d
end
Island.turn = turn

-- ---- The shore ------------------------------------------------------------------------------------

local function ellipse(th: number): number
	local c, s = math.cos(th), math.sin(th)
	return Island.A * Island.B / math.sqrt((Island.B * c) ^ 2 + (Island.A * s) ^ 2)
end

-- Headlands and coves round the shore: a few slow waves on its radius.
local function wobble(th: number): number
	return 0.05 * math.sin(3 * th + 0.7) + 0.035 * math.sin(5 * th + 2.1) + 0.018 * math.sin(8 * th + 4.0)
end

-- How far Port Sol's bay pulls the shore in at angle th.
local function bay(th: number): number
	local d = turn(th, Island.PORT) / BAY_WIDE
	if math.abs(d) >= 1 then
		return 0
	end
	return BAY_DEEP * 0.5 * (1 + math.cos(math.pi * d))
end

-- The water's edge: its distance from the island's middle at angle th.
function Island.shore(th: number): number
	return ellipse(th) * (1 + wobble(th)) - bay(th)
end

-- The Coast Road's middle line, from the island's middle at angle th: in from the shore, but not
-- round the bay (it runs on behind Port Sol, which fills the land between it and the bay).
local TOWN_PUSH, TOWN_WIDE = 120, 0.6
local function roadRadius(th: number): number
	-- (Further in behind the bay, so Port Sol has room for its square between the road and the
	-- beach: a wide, gentle bend.)
	local d = turn(th, Island.PORT) / TOWN_WIDE
	local push = if math.abs(d) < 1 then TOWN_PUSH * 0.5 * (1 + math.cos(math.pi * d)) else 0
	return ellipse(th) * (1 + wobble(th)) - Island.ROAD_IN - push
end

-- ---- The ground before the road and the town are levelled into it ------------------------------

-- Mount Ember's rise over the land at (x, z) (0 off its slopes).
local function volcano(x: number, z: number): number
	local V = Island.VOLCANO
	local dx, dz = x - V.x, z - V.z
	local r = math.sqrt(dx * dx + dz * dz)
	if r >= V.r then
		return 0
	end
	-- Ridges and gullies down its sides.
	local a = math.atan2(dz, dx)
	local rib = 1 + 0.07 * math.sin(a * 9 + 1.3) + 0.04 * math.sin(a * 17 + 0.4)
	local rim = V.h * (1 - V.crater / V.r) ^ 1.5
	if r < V.crater then
		-- The crater: down from the rim to its floor.
		local f = r / V.crater
		return rim - V.deep * (1 - f * f) ^ 0.7
	end
	local cone = V.h * (1 - r / V.r) ^ 1.5
	-- (The foot eases into the land, the ribs fade out there; they fade toward the rim too, so its
	-- edge runs round smooth, not in spikes.)
	local foot = smooth(0, 0.25, 1 - r / V.r) * smooth(V.crater, V.crater + 120, r)
	return cone * lerp(1, rib, foot)
end
Island.volcanoRise = volcano

-- The ground's height at (x, z), before the Coast Road and Port Sol are levelled into it, and how far
-- in from the water's edge it is (negative: out at sea).
function Island.natural(x: number, z: number): (number, number)
	local dx, dz = x - Island.X, z - Island.Z
	local r = math.sqrt(dx * dx + dz * dz)
	local th = math.atan2(dz, dx)
	local s = Island.shore(th) - r
	local h
	if s < 0 then
		-- The sea floor: a gentle slope off the beach, the lagoon's shallow sand out to the reef
		-- (rippled), then down to the deep.
		local t = -s
		if t < 210 then
			h = lerp(-t * 0.055, Island.LAGOON - math.max(t - 26, 0) * 0.008 - fbm(x / 40, z / 40, 51, 2) * 1.2 * smooth(26, 80, t), smooth(14, 80, t))
		else
			local reefEdge = Island.LAGOON - 184 * 0.008 - 0.6
			h = lerp(reefEdge, Island.DEEP, smooth(210, 300, t))
		end
	elseif s < Island.BEACH then
		-- The beach: rising off the water to a soft berm.
		h = s * 0.05
	else
		local inland = s - Island.BEACH
		local hills = (fbm(x / 240, z / 240, 7, 4) - 0.38) * 26 * smooth(60, 340, inland)
		h = 3.2 + 6 * smooth(0, 140, inland) + math.max(hills, -3)
	end
	if s > 0 then
		h += volcano(x, z)
	end
	return h, s
end

-- ---- The Coast Road -----------------------------------------------------------------------------

export type RoadPoint = { x: number, z: number, y: number, s: number, tx: number, tz: number, nx: number, nz: number }

local STEP = 8 -- studs between the road's points
local PORT_I = 1 -- the point at Port Sol's middle (worked out below)

local function buildRoad(): ({ RoadPoint }, number)
	-- Fine first (by angle), then evened out along its length.
	local N = 2880
	local fine = {}
	for i = 0, N - 1 do
		local th = Island.PORT + i / N * TAU
		local r = roadRadius(th)
		table.insert(fine, { x = Island.X + math.cos(th) * r, z = Island.Z + math.sin(th) * r })
	end
	local cum = { 0 }
	for i = 2, N + 1 do
		local a, b = fine[i - 1], fine[(i - 1) % N + 1]
		cum[i] = cum[i - 1] + math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
	end
	local total = cum[N + 1]
	local n = math.floor(total / STEP + 0.5)
	local step = total / n
	local pts: { RoadPoint } = {}
	local j = 1
	for k = 0, n - 1 do
		local want = k * step
		while cum[j + 1] < want do
			j += 1
		end
		local a, b = fine[j], fine[j % N + 1]
		local f = (want - cum[j]) / (cum[j + 1] - cum[j])
		table.insert(pts, { x = lerp(a.x, b.x, f), z = lerp(a.z, b.z, f), y = 0, s = want, tx = 0, tz = 0, nx = 0, nz = 0 })
	end
	-- Along and out (away from the island's middle).
	for k, p in pts do
		local a, b = pts[(k - 2) % n + 1], pts[k % n + 1]
		local tx, tz = b.x - a.x, b.z - a.z
		local m = math.sqrt(tx * tx + tz * tz)
		tx, tz = tx / m, tz / m
		local nx, nz = tz, -tx
		if nx * (p.x - Island.X) + nz * (p.z - Island.Z) < 0 then
			nx, nz = -nx, -nz
		end
		p.tx, p.tz, p.nx, p.nz = tx, tz, nx, nz
	end
	-- Its top: the ground's under it, smoothed along it (no bumps), never down at the beach's
	-- level, and Port Sol's level through the town (eased in either side).
	local raw = {}
	for k, p in pts do
		raw[k] = math.max(Island.natural(p.x, p.z), 4.4)
	end
	local W = 14 -- points each side (112 studs)
	for k, p in pts do
		local sum, wt = 0, 0
		for d = -W, W do
			local w = 1 - math.abs(d) / (W + 1)
			sum += raw[(k - 1 + d) % n + 1] * w
			wt += w
		end
		local y = sum / wt
		local along = math.min(p.s, total - p.s) -- (point 1 is the port's middle)
		local town = smooth(Island.TOWN.half + 200, Island.TOWN.half + 20, along)
		p.y = lerp(y, Island.TOWN.y, town)
	end
	return pts, total
end

Island.ROAD, Island.ROAD_LENGTH = buildRoad()
Island.ROAD_STEP = Island.ROAD_LENGTH / #Island.ROAD
PORT_I = 1

-- The road's points in buckets (64 studs square) for Island.road.
local CELL = 64
local buckets: { [number]: { number } } = {}
local function bkey(ix: number, iz: number): number
	return (ix + 2000) * 8192 + (iz + 2000)
end
for k, p in Island.ROAD do
	local key = bkey(math.floor(p.x / CELL), math.floor(p.z / CELL))
	local b = buckets[key]
	if not b then
		b = {}
		buckets[key] = b
	end
	table.insert(b, k)
end

-- The nearest point of the road's middle line to (x, z) within `reach` (up to 120): how far,
-- across it (+ out from the island, - in), which point, and the road's top there. nil if none.
function Island.road(x: number, z: number, reach: number?): (number?, number, number, number)
	local R = math.min(reach or 120, 120)
	local best, bk = math.huge, 0
	local ix0, ix1 = math.floor((x - R) / CELL), math.floor((x + R) / CELL)
	local iz0, iz1 = math.floor((z - R) / CELL), math.floor((z + R) / CELL)
	for ix = ix0, ix1 do
		for iz = iz0, iz1 do
			local b = buckets[bkey(ix, iz)]
			if b then
				for _, k in b do
					local p = Island.ROAD[k]
					local d = (p.x - x) ^ 2 + (p.z - z) ^ 2
					if d < best then
						best, bk = d, k
					end
				end
			end
		end
	end
	if bk == 0 or best > R * R then
		return nil, 0, 0, 0
	end
	-- Onto the segment either side of that point, for the true distance and the top between points.
	local n = #Island.ROAD
	local p = Island.ROAD[bk]
	local q = Island.ROAD[bk % n + 1]
	local o = Island.ROAD[(bk - 2) % n + 1]
	local function onto(a: RoadPoint, b: RoadPoint): (number, number, number)
		local ex, ez = b.x - a.x, b.z - a.z
		local len2 = ex * ex + ez * ez
		local f = math.clamp(((x - a.x) * ex + (z - a.z) * ez) / len2, 0, 1)
		local px, pz = a.x + ex * f, a.z + ez * f
		return math.sqrt((x - px) ^ 2 + (z - pz) ^ 2), lerp(a.y, b.y, f), f
	end
	local d1, y1 = onto(p, q)
	local d2, y2 = onto(o, p)
	local d, y = d1, y1
	if d2 < d1 then
		d, y = d2, y2
	end
	local across = (x - p.x) * p.nx + (z - p.z) * p.nz
	return d, if across < 0 then -1 else 1, bk, y
end

-- A point along the road from Port Sol's middle (arc length s, either way round), and `n` studs out
-- from its middle line (negative: inland): world x, z, the road's top there, and its along / out
-- directions.
function Island.alongRoad(s: number, n: number): (number, number, number, number, number, number, number)
	local pts = Island.ROAD
	local count = #pts
	local f = (s / Island.ROAD_STEP) % count
	local i = math.floor(f)
	local t = f - i
	local a, b = pts[i % count + 1], pts[(i + 1) % count + 1]
	local x, z = lerp(a.x, b.x, t), lerp(a.z, b.z, t)
	local tx, tz = lerp(a.tx, b.tx, t), lerp(a.tz, b.tz, t)
	local m = math.sqrt(tx * tx + tz * tz)
	tx, tz = tx / m, tz / m
	local nx, nz = lerp(a.nx, b.nx, t), lerp(a.nz, b.nz, t)
	m = math.sqrt(nx * nx + nz * nz)
	nx, nz = nx / m, nz / m
	return x + nx * n, z + nz * n, lerp(a.y, b.y, t), tx, tz, nx, nz
end

-- ---- Places off the Coast Road (step 2c: shared/IslandSites) -------------------------------------

-- A frame on the Coast Road `f` of the way round (as shared/IslandSpots' f): its middle line's point,
-- t along the road, n out toward the sea. u along t and v along n from there.
export type RoadFrame = { x: number, z: number, y: number, tx: number, tz: number, nx: number, nz: number }
function Island.roadFrame(f: number): RoadFrame
	local x, z, y, tx, tz, nx, nz = Island.alongRoad(f * Island.ROAD_LENGTH, 0)
	return { x = x, z = z, y = y, tx = tx, tz = tz, nx = nx, nz = nz }
end
function Island.frameLocal(F: RoadFrame, x: number, z: number): (number, number)
	local dx, dz = x - F.x, z - F.z
	return dx * F.tx + dz * F.tz, dx * F.nx + dz * F.nz
end
function Island.frameWorld(F: RoadFrame, u: number, v: number): (number, number)
	return F.x + F.tx * u + F.nx * v, F.z + F.tz * u + F.nz * v
end

-- The airstrip: a mown grass runway inland of the north coast, parallel to the road (len along u,
-- wide across), its turf at y; the hangar's apron on its volcano side, a dirt lane to the road.
Island.AIRSTRIP = { f = 0.61, v = -96, len = 360, wide = 36, y = 11.6, apron = { u = -110, v = -148, w = 92, d = 44 }, lane = 0 }
Island.AIRSTRIP_FRAME = Island.roadFrame(Island.AIRSTRIP.f)
-- (How far (x, z) is outside the runway, the apron and the lane: negative inside; and which.)
function Island.airstrip(x: number, z: number): (number, string?)
	local A = Island.AIRSTRIP
	local u, v = Island.frameLocal(Island.AIRSTRIP_FRAME, x, z)
	local run = math.max(math.abs(u) - A.len / 2, math.abs(v - A.v) - A.wide / 2)
	local P = A.apron
	local apron = math.max(math.abs(u - P.u) - P.w / 2, math.abs(v - P.v) - P.d / 2)
	local lane = math.max(math.abs(u - A.lane) - 5, math.max(v - -30, (A.v + A.wide / 2) - v))
	local best, what = run, "runway"
	if apron < best then
		best, what = apron, "apron"
	end
	if lane < best then
		best, what = lane, "lane"
	end
	return best, what
end

-- The coconut plantation inland of the east coast: rows of palms on a flat field (each row on a
-- strip of bare earth), a dirt yard in front with the farmhouse, drying shed and pickup, a lane to
-- the road. Frame as the airstrip's: u along the road, v out to sea (negative inland).
Island.PLANTATION = { f = 0.84, y = 10.2, field = { u = 0, v = -190, w = 230, d = 100 }, yard = { u = 0, v = -118, w = 150, d = 44 }, lane = 0, rows = { -155, -178, -201, -224 } }
Island.PLANTATION_FRAME = Island.roadFrame(Island.PLANTATION.f)
-- (How far (x, z) is outside the field, the yard and the lane: negative inside; and which.)
function Island.plantation(x: number, z: number): (number, string?)
	local P = Island.PLANTATION
	local u, v = Island.frameLocal(Island.PLANTATION_FRAME, x, z)
	local F, Y = P.field, P.yard
	local field = math.max(math.abs(u - F.u) - F.w / 2, math.abs(v - F.v) - F.d / 2)
	local yard = math.max(math.abs(u - Y.u) - Y.w / 2, math.abs(v - Y.v) - Y.d / 2)
	local lane = math.max(math.abs(u - P.lane) - 5, math.max(v - -24, (Y.v + Y.d / 2) - v))
	local best, what = field, "field"
	if yard < best then
		best, what = yard, "yard"
	end
	if lane < best then
		best, what = lane, "lane"
	end
	return best, what
end

-- Buggy Dunes: big sand dunes built out over the north coast's shallows, seaward of the road
-- between the Sunset Lookout and the seaplane jetty. A loop of smoother sand winds round inside
-- them for the buggies (an ellipse: middle at u 0, v loop.v, radii ru, rv, half its width), with
-- three kicker jumps on it; the dunes rise tallest away from the loop and the road.
Island.DUNES = { f = 0.553, u0 = -165, u1 = 165, v0 = 34, v1 = 215, y = 4.2, loop = { v = 126, ru = 128, rv = 56, half = 11 }, jumps = { 0.35, 2.4, 4.3 }, jump = { len = 16, h = 5 } }
Island.DUNES_FRAME = Island.roadFrame(Island.DUNES.f)
-- (Where (u, v) is round the loop: how far from its middle line, + outside; its angle.)
function Island.duneLoop(u: number, v: number): (number, number)
	local L = Island.DUNES.loop
	local a = math.atan2((v - L.v) / L.rv, u / L.ru)
	local px, pv = L.ru * math.cos(a), L.v + L.rv * math.sin(a)
	local d = math.sqrt((u - px) ^ 2 + (v - pv) ^ 2)
	local q = (u / L.ru) ^ 2 + ((v - L.v) / L.rv) ^ 2
	return if q < 1 then -d else d, a
end
-- A point on the loop's middle line at angle a, and its heading (the way the buggies go round).
function Island.duneLoopAt(a: number): (number, number, number, number)
	local L = Island.DUNES.loop
	local tu, tv = -L.ru * math.sin(a), L.rv * math.cos(a)
	local m = math.sqrt(tu * tu + tv * tv)
	return L.ru * math.cos(a), L.v + L.rv * math.sin(a), tu / m, tv / m
end
-- The sand's height at frame (u, v), and how far into the dunes (0 out of them, 1 well in).
function Island.duneHeight(u: number, v: number): (number, number)
	local D = Island.DUNES
	local L = D.loop
	local w = smooth(D.u0 - 30, D.u0 + 15, u) * smooth(D.u1 + 30, D.u1 - 15, u) * smooth(D.v0 - 22, D.v0 + 8, v)
	if w <= 0 then
		return 0, 0
	end
	-- The plateau of sand, sloping down into the sea past its seaward edge.
	local base = D.y - smooth(D.v1 - 30, D.v1 + 45, v) * 9.5
	local dl = Island.duneLoop(u, v)
	local track = smooth(L.half + 12, L.half, math.abs(dl))
	-- (The lane in from the gate is smooth too.)
	track = math.max(track, smooth(17, 9, math.abs(u - (D.gate or 0))) * smooth(L.v - L.rv + 4, L.v - L.rv - 4, v))
	-- The dunes: rounded crests in broad drifts, a ripple of wind marks; low by the road and the sea.
	local drift = math.clamp((fbm(u / 46, v / 46, 401, 3) - 0.32) / 0.5, 0, 1)
	local crest = drift ^ 1.3 * (0.75 + 0.25 * math.sin(u / 17 + v / 29 + fbm(u / 60, v / 60, 402, 2) * 4))
	local fade = smooth(D.v0, D.v0 + 34, v) * smooth(D.v1 + 5, D.v1 - 40, v)
	local h = base + (1 - track) * (crest * 20 * fade + 0.4 * math.sin((u + v * 0.45) / 7))
	-- On the loop: gentle rolls, and the kickers (a ramp up to a lip, then the drop).
	h += track * 1.3 * math.sin(Island.duneLoopArc(u, v) / 13)
	for _, ja in D.jumps do
		local ju, jv, tu, tv = Island.duneLoopAt(ja)
		local along = (u - ju) * tu + (v - jv) * tv
		local across = math.abs(-(u - ju) * tv + (v - jv) * tu)
		if across < L.half + 2 and along > -D.jump.len and along < 1.5 then
			local k = smooth(-D.jump.len, 0, along) * smooth(L.half + 2, L.half - 2, across)
			h = math.max(h, base + D.jump.h * k * (if along > 0 then 1 - along / 1.5 else 1))
		end
	end
	return h, w
end
-- (The loop's distance round from angle 0, roughly: for the rolls along it.)
function Island.duneLoopArc(u: number, v: number): number
	local L = Island.DUNES.loop
	local _, a = Island.duneLoop(u, v)
	return a * (L.ru + L.rv) / 2
end
-- The way in from the road: a gap in the sea wall at u = DUNES.gate, a sandy lane down to the loop.
Island.DUNES.gate = 0
function Island.duneGate(x: number, z: number, m: number?): boolean
	local u, v = Island.frameLocal(Island.DUNES_FRAME, x, z)
	return math.abs(u - Island.DUNES.gate) < 9 + (m or 0) and v > 0 and v < Island.DUNES.loop.v
end
-- Whether (x, z) is in the dunes (margin m studs round them).
function Island.inDunes(x: number, z: number, m: number?): boolean
	local D = Island.DUNES
	local u, v = Island.frameLocal(Island.DUNES_FRAME, x, z)
	local e = m or 0
	return u > D.u0 - e and u < D.u1 + e and v > D.v0 - e and v < D.v1 + 30 + e
end

-- The mangroves on the north-east shore: the beach gives way to mud flats under shallow water with
-- low muddy banks breaking the surface, the trees standing on their roots in it, a boardwalk
-- winding out over it from the sand (shared/IslandSites). Frame as the airstrip's; walk = the
-- boardwalk's points (u, v), its deck at deck.
Island.MANGROVE = { f = 0.685, u0 = -120, u1 = 80, v0 = 112, v1 = 250, floor = -1.7, deck = 2.6, walk = { { -20, 100 }, { -20, 132 }, { 12, 156 }, { -34, 186 }, { -12, 214 } }, platform = { u = -12, v = 224, w = 16, d = 12 } }
Island.MANGROVE_FRAME = Island.roadFrame(Island.MANGROVE.f)
-- How far (u, v) is from the boardwalk's middle line (and its platform), in the frame.
function Island.mangroveWalk(u: number, v: number): number
	local M = Island.MANGROVE
	local best = math.huge
	for i = 1, #M.walk - 1 do
		local a, b = M.walk[i], M.walk[i + 1]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((u - a[1]) * du + (v - a[2]) * dv) / (du * du + dv * dv), 0, 1)
		best = math.min(best, math.sqrt((u - a[1] - du * t) ^ 2 + (v - a[2] - dv * t) ^ 2))
	end
	local P = M.platform
	local pd = math.max(math.abs(u - P.u) - P.w / 2, math.abs(v - P.v) - P.d / 2, 0)
	return math.min(best, pd)
end
-- Whether (x, z) is in the mangroves (margin m round them).
function Island.inMangroves(x: number, z: number, m: number?): boolean
	local M = Island.MANGROVE
	local u, v = Island.frameLocal(Island.MANGROVE_FRAME, x, z)
	local e = m or 0
	return u > M.u0 - e and u < M.u1 + e and v > M.v0 - 20 - e and v < M.v1 + e
end
-- The flats' height at frame (u, v) and how far into them (0 out, 1 in).
function Island.mangroveFloor(u: number, v: number): (number, number)
	local M = Island.MANGROVE
	local w = smooth(M.u0 - 20, M.u0 + 20, u) * smooth(M.u1 + 20, M.u1 - 20, u) * smooth(M.v0 - 26, M.v0 + 6, v) * smooth(M.v1 + 20, M.v1 - 25, v)
	if w <= 0 then
		return 0, 0
	end
	local bank = math.max(0, fbm(u / 24, v / 24, 517, 3) - 0.5) * 10
	return M.floor + bank + (fbm(u / 9, v / 9, 518, 2) - 0.5) * 0.5, w
end

-- The coral reef at the lagoon's edge off the north-east shore: the sandy floor rises into knolls
-- of reef rock a couple of studs under the clear water, the old wreck run aground on it
-- (shared/IslandSites), a line of buoys guiding swimmers out from the mangroves' platform.
Island.REEF = { f = 0.655, u0 = -140, u1 = 140, v0 = 288, v1 = 372, top = -5.4, wreck = { u = 30, v = 330, yaw = 0.55, pitch = 0.2, y = 0.4 } }
Island.REEF_FRAME = Island.roadFrame(Island.REEF.f)
-- The reef's floor at frame (u, v) and how far into it (0 out, 1 in).
function Island.reefFloor(u: number, v: number): (number, number)
	local R = Island.REEF
	local w = smooth(R.u0 - 30, R.u0 + 20, u) * smooth(R.u1 + 30, R.u1 - 20, u) * smooth(R.v0 - 30, R.v0 + 15, v) * smooth(R.v1 + 25, R.v1 - 15, v)
	if w <= 0 then
		return 0, 0
	end
	local knoll = math.max(0, fbm(u / 18, v / 18, 611, 3) - 0.42) * 4
	return math.min(R.top + knoll + (fbm(u / 6, v / 6, 612, 2) - 0.5) * 0.6, Island.WATER - 3.6), w
end
-- Whether (x, z) is over the reef (margin m round it).
function Island.onReef(x: number, z: number, m: number?): boolean
	local R = Island.REEF
	local u, v = Island.frameLocal(Island.REEF_FRAME, x, z)
	local e = m or 0
	return u > R.u0 - e and u < R.u1 + e and v > R.v0 - e and v < R.v1 + e
end

-- ---- Mount Ember's road -------------------------------------------------------------------------

-- A two-lane road from the Coast Road up the volcano's side to a car park under the crater rim: a
-- spur straight in, then seven legs across the slope joined by six hairpins (each leg a little
-- further up), climbing at one even grade all the way. The ground is cut and filled to it
-- (Island.sample). a0: the bearing (from the volcano's middle) its legs sweep either side of.
Island.EMBER = { a0 = Island.PORT + 0.55, legs = 7, R = 18, r0 = 380, r1 = 104, half = 11, fillet = 30 }

export type EmberPoint = { x: number, z: number, y: number, s: number, tx: number, tz: number, nx: number, nz: number, leg: number, out: number }

local EMBER_STEP = 6
-- Its straight for the Lava Run's start (shared/Eruption.slot), studs down from its top; eased into over
-- `ease` studs below it, and set `within` studs nearer the crater so it's no further off the old bend at
-- its ends than in its middle. Its last `keep` are as they were, so the car park hasn't moved.
Island.EMBER_START = { top = 36, foot = 109, ease = 50, within = 4, keep = 7 }
local function buildEmber(): ({ EmberPoint }, number)
	local E, V = Island.EMBER, Island.VOLCANO
	local function polar(r: number, a: number): (number, number)
		return V.x + math.cos(a) * r, V.z + math.sin(a) * r
	end
	local function wOf(r: number): number
		return math.min(1.15, 140 / r)
	end
	-- Rough points (x, z, leg), close together.
	local rough: { { number } } = {}
	local function add(x: number, z: number, leg: number)
		table.insert(rough, { x, z, leg })
	end
	-- The spur: from the Coast Road's inside edge straight in along leg 1's starting bearing.
	local a1 = E.a0 + wOf(E.r0)
	local rc, best = E.r0 + 100, math.huge
	for r = E.r0 + 60, 900, 2 do
		local x, z = polar(r, a1)
		local d = Island.road(x, z, 30)
		if d and d < best then
			best, rc = d, r
		end
	end
	local rStart = rc - Island.ROAD_HALF
	local f = E.fillet
	for r = rStart, E.r0 + f, -2 do
		add(polar(r, a1))
		rough[#rough][3] = 0
	end
	-- The bend into leg 1 (a quarter circle of radius `fillet`).
	do
		local px, pz = polar(E.r0, a1)
		local rx, rz = math.cos(a1), math.sin(a1) -- out from the volcano
		local tx, tz = math.sin(a1), -math.cos(a1) -- along leg 1 (the bearing falling)
		local cx, cz = px + (rx + tx) * f, pz + (rz + tz) * f
		for k = 1, 11 do
			local t = k / 12 * HALF_PI
			add(cx - tx * f * math.cos(t) - rx * f * math.sin(t) + rx * f * 0, cz - tz * f * math.cos(t) - rz * f * math.sin(t), 0)
		end
	end
	-- The legs and hairpins.
	local delta = (E.r0 - E.r1 - (E.legs - 1) * 2 * E.R) / E.legs
	local r = E.r0
	local dir = -1 -- leg 1 runs with the bearing falling
	local aFrom = a1 + dir * f / E.r0
	for leg = 1, E.legs do
		local aTo = E.a0 + dir * wOf(r)
		local rEnd = r - delta
		local len = math.abs(aTo - aFrom) * r
		local n = math.max(2, math.ceil(len / 3))
		for k = 0, n do
			local t = k / n
			add(polar(lerp(r, rEnd, t), lerp(aFrom, aTo, t)))
			rough[#rough][3] = leg
		end
		if leg < E.legs then
			-- A hairpin round the end, out past the sector's edge, to the next leg 2R further up.
			local cx, cz = polar(rEnd - E.R, aTo)
			local ox, oz = math.cos(aTo), math.sin(aTo)
			local gx, gz = -math.sin(aTo) * dir, math.cos(aTo) * dir -- on along the travel
			for k = 1, 19 do
				local phi = k / 20 * math.pi
				add(cx + E.R * (math.cos(phi) * ox + math.sin(phi) * gx), cz + E.R * (math.cos(phi) * oz + math.sin(phi) * gz))
				rough[#rough][3] = leg + 0.5
			end
			r = rEnd - 2 * E.R
			dir = -dir
			aFrom = aTo -- (the next leg starts where the hairpin comes round)
		end
	end
	local cum: { number } = {}
	local function measure()
		cum = { 0 }
		for i = 2, #rough do
			local a, b = rough[i - 1], rough[i]
			cum[i] = cum[i - 1] + math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		end
	end
	measure()
	-- The Lava Run's start: dead straight where its cars wait (round a bend they'd all point their own
	-- way), the top leg easing in and out of it. by: studs down from the road's top.
	do
		local top = cum[#rough]
		local function at(by: number): (number, number, number, number)
			for i = #rough - 1, 1, -1 do
				if top - cum[i] >= by then
					local a, b = rough[i], rough[i + 1]
					local m = cum[i + 1] - cum[i]
					local t = (top - by - cum[i]) / m
					return lerp(a[1], b[1], t), lerp(a[2], b[2], t), (b[1] - a[1]) / m, (b[2] - a[2]) / m
				end
			end
			return rough[1][1], rough[1][2], 1, 0
		end
		local S = Island.EMBER_START
		local mid, reach = (S.top + S.foot) / 2, (S.foot - S.top) / 2
		local mx, mz, tx, tz = at(mid)
		local ix, iz = V.x - mx, V.z - mz
		local im = math.sqrt(ix * ix + iz * iz)
		mx, mz = mx + ix / im * S.within, mz + iz / im * S.within
		local lowX, lowZ = mx - tx * reach, mz - tz * reach
		local highX, highZ = mx + tx * reach, mz + tz * reach
		local from = top - S.foot - S.ease
		local S0, S1 = { at(S.foot + S.ease) }, { at(S.keep) }
		local kept = {}
		for i, p in rough do
			if top - cum[i] < S.keep then
				table.insert(kept, p)
			end
		end
		while cum[#rough] > from do
			table.remove(rough)
			table.remove(cum)
		end
		local function ease(x0: number, z0: number, ax: number, az: number, x1: number, z1: number, bx: number, bz: number)
			local m = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
			for k = 0, 15 do
				local t = k / 16
				local h1, h2, h3, h4 = 2 * t ^ 3 - 3 * t ^ 2 + 1, t ^ 3 - 2 * t ^ 2 + t, -2 * t ^ 3 + 3 * t ^ 2, t ^ 3 - t ^ 2
				add(x0 * h1 + ax * m * h2 + x1 * h3 + bx * m * h4, z0 * h1 + az * m * h2 + z1 * h3 + bz * m * h4, E.legs)
			end
		end
		ease(S0[1], S0[2], S0[3], S0[4], lowX, lowZ, tx, tz)
		ease(lowX, lowZ, tx, tz, highX, highZ, tx, tz)
		ease(highX, highZ, tx, tz, S1[1], S1[2], S1[3], S1[4])
		add(S1[1], S1[2], E.legs)
		for _, p in kept do
			table.insert(rough, p)
		end
		measure()
	end
	-- Even it out along its length, EMBER_STEP apart.
	local total = cum[#rough]
	local n = math.floor(total / EMBER_STEP + 0.5)
	local step = total / n
	local pts: { EmberPoint } = {}
	local j = 1
	for k = 0, n do
		local want = math.min(k * step, total)
		while j < #rough - 1 and cum[j + 1] < want do
			j += 1
		end
		local a, b = rough[j], rough[j + 1]
		local t = math.clamp((want - cum[j]) / math.max(1e-6, cum[j + 1] - cum[j]), 0, 1)
		table.insert(pts, { x = lerp(a[1], b[1], t), z = lerp(a[2], b[2], t), y = 0, s = want, tx = 0, tz = 0, nx = 0, nz = 0, leg = if t < 0.5 then a[3] else b[3], out = 0 })
	end
	-- Directions: along, and across pointing downhill (away from the volcano's middle).
	for k, p in pts do
		local a, b = pts[math.max(1, k - 1)], pts[math.min(#pts, k + 1)]
		local tx, tz = b.x - a.x, b.z - a.z
		local m = math.sqrt(tx * tx + tz * tz)
		tx, tz = tx / m, tz / m
		local nx, nz = tz, -tx
		if nx * (p.x - V.x) + nz * (p.z - V.z) < 0 then
			nx, nz = -nx, -nz
		end
		p.tx, p.tz, p.nx, p.nz = tx, tz, nx, nz
	end
	-- Its top: from the Coast Road's to the car park's at one grade, the first stretch easing off
	-- the Coast Road's level.
	local _, _, _, y0 = Island.road(pts[1].x, pts[1].z, 40)
	local last = pts[#pts]
	local y1 = Island.natural(last.x + last.tx * 31, last.z + last.tz * 31) -- (the car park's middle)
	for _, p in pts do
		p.y = lerp(y0, y1, p.s / total)
	end
	return pts, total
end

Island.EMBER_ROAD, Island.EMBER_LENGTH = buildEmber()

-- The car park at the road's top: a flat pad straight on from its last point (x, z its middle, yaw
-- its +z along the road's last direction, len along by wide across, y its top = the road's).
do
	local pts = Island.EMBER_ROAD
	local last = pts[#pts]
	local len, wide = 64, 40
	Island.EMBER_PARK = {
		x = last.x + last.tx * (len / 2 - 1),
		z = last.z + last.tz * (len / 2 - 1),
		y = last.y,
		yaw = math.atan2(last.tx, last.tz),
		len = len,
		wide = wide,
	}
end

-- How wide Mount Ember's road is at its point k, from its middle to its edge: wider at the top, where
-- the Lava Run's cars wait two abreast (shared/Eruption.BOX), easing in again past the start gate.
Island.EMBER_LINE = 98 -- studs from the road's top to that line
Island.EMBER_WIDER = 3.6 -- studs more on each side there
function Island.emberHalf(k: number): number
	local pts = Island.EMBER_ROAD
	local d = pts[#pts].s - pts[k].s - Island.EMBER_LINE
	local t = math.clamp((30 - d) / 18, 0, 1)
	return Island.EMBER.half + Island.EMBER_WIDER * t * t * (3 - 2 * t)
end

-- A ground column's top h at (x, z) kept under Mount Ember's road: flat under it, then a bank no
-- steeper than 1 in 1 from just past its edge. server/Island fills the ground in between samples
-- 8 studs apart, which would otherwise lift columns through the road where the slope beside it
-- climbs fast (its hairpins); tests/island checks the surface Roblox draws from them stays under.
function Island.underEmber(x: number, z: number, h: number): number
	local em = Island.ember(x, z, Island.EMBER.half + 10.4)
	local half = if #em > 0 then Island.emberHalf(em[1].k) else 0
	if #em > 0 and em[1].d < half + 6.6 then
		-- (Deeper under its middle: Roblox draws far ground coarsely, and specks of it came up through the
		-- asphalt on the hairpins. Its edges keep their bank, started a little further out.)
		local d = em[1].d
		local dip = 2.2 * math.clamp((half - 1.5 - d) / 4, 0, 1)
		return math.min(h, em[1].y - Island.SLAB + 0.3 - dip + math.max(0, d - half - 2.6))
	end
	return h
end

-- The ground's top at (x, z) as Roblox draws it: server/Island works the shape out every 8 studs,
-- fills 4-stud columns in between (kept under Mount Ember's road: Island.underEmber), and Roblox
-- draws the surface between the columns' middles. On a steep or curved slope that can sit a stud
-- or more off Island.sample: anything small laid on the ground there (stones) uses this instead.
function Island.drawnHeight(x: number, z: number): number
	local function S(ix: number, iz: number): number
		return Island.sample(ix * 8, iz * 8).h
	end
	local cache: { [number]: number } = {}
	local function column(i: number, j: number): number
		local key = i * 100003 + j
		local got = cache[key]
		if got then
			return got
		end
		local cx, cz = i * 4 + 2, j * 4 + 2
		local fx, fz = cx / 8, cz / 8
		local ix, iz = math.floor(fx), math.floor(fz)
		local tx, tz = fx - ix, fz - iz
		local a, b, c, d = S(ix, iz), S(ix + 1, iz), S(ix, iz + 1), S(ix + 1, iz + 1)
		local h = Island.underEmber(cx, cz, a + (b - a) * tx + ((c + (d - c) * tx) - (a + (b - a) * tx)) * tz)
		cache[key] = h
		return h
	end
	local fx, fz = (x - 2) / 4, (z - 2) / 4
	local ix, iz = math.floor(fx), math.floor(fz)
	local tx, tz = fx - ix, fz - iz
	local a, b, c, d = column(ix, iz), column(ix + 1, iz), column(ix, iz + 1), column(ix + 1, iz + 1)
	return a + (b - a) * tx + ((c + (d - c) * tx) - (a + (b - a) * tx)) * tz
end

-- (x, z) in the car park's frame: u across (+ downhill... its own +x), v along from its middle.
function Island.parkLocal(x: number, z: number): (number, number)
	local P = Island.EMBER_PARK
	local c, sn = math.cos(P.yaw), math.sin(P.yaw)
	local dx, dz = x - P.x, z - P.z
	return dx * c - dz * sn, dx * sn + dz * c
end

-- The gap in the crater's far rim the jump lands through (shared/CraterJump): from (x0, z0) to (x1, z1) out
-- from the crater's middle, its floor under the track from y0 down to y1. Here so the ground can be cut.
Island.JUMP_TOP = 221
Island.JUMP_GAP = { x0 = -40, z0 = 36, x1 = -74, z1 = 82, y0 = 221, y1 = 197, half = 10.5 }

-- The Temple of the Sun's door (shared/IslandTemple): a shrine in the crater's slope 50 studs out
-- from its middle, toward the Sun Altar on the rim (the car park's u 31, v -27), steps climbing
-- from it to the terrace. Its way: (dx, dz) out from the crater's middle. (Here so the ground can
-- cut the stairway's trench: sample.)
do
	local P = Island.EMBER_PARK
	local V = Island.VOLCANO
	local c, sn = math.cos(P.yaw), math.sin(P.yaw)
	local ax, az = P.x + 31 * c + -27 * sn, P.z - 31 * sn + -27 * c
	local dx, dz = ax - V.x, az - V.z
	local m = math.sqrt(dx * dx + dz * dz)
	Island.TEMPLE_DOOR = { ax = ax, az = az, dx = dx / m, dz = dz / m, r = 50, front = 54.5, top = 214.2 }
end
-- The stairway's line: its floor height r studs out (nil until first asked: the slope uncut).
local templeLine: { y0: number, k: number, r1: number }? = nil
local templeBusy = false

local emberBuckets: { [number]: { number } } = {}
for k, p in Island.EMBER_ROAD do
	local key = bkey(math.floor(p.x / CELL), math.floor(p.z / CELL))
	local b = emberBuckets[key]
	if not b then
		b = {}
		emberBuckets[key] = b
	end
	table.insert(b, k)
end

-- Mount Ember's road near (x, z), within `reach` (up to 60): for each stretch of it close by (a leg,
-- a hairpin, the spur), how far from its middle line and its top there; nearest first. Empty if none.
function Island.ember(x: number, z: number, reach: number?): { { d: number, y: number, k: number } }
	local R = math.min(reach or 60, 60)
	local pts = Island.EMBER_ROAD
	local bestOf: { [number]: { d: number, y: number, k: number } } = {}
	for ix = math.floor((x - R) / CELL), math.floor((x + R) / CELL) do
		for iz = math.floor((z - R) / CELL), math.floor((z + R) / CELL) do
			local b = emberBuckets[bkey(ix, iz)]
			if b then
				for _, k in b do
					-- Onto the segment from this point to the next.
					local a = pts[k]
					local c = pts[math.min(#pts, k + 1)]
					local ex, ez = c.x - a.x, c.z - a.z
					local len2 = math.max(1e-6, ex * ex + ez * ez)
					local t = math.clamp(((x - a.x) * ex + (z - a.z) * ez) / len2, 0, 1)
					local d = math.sqrt((x - a.x - ex * t) ^ 2 + (z - a.z - ez * t) ^ 2)
					if d <= R then
						local id = math.floor(a.leg * 2)
						local o = bestOf[id]
						if not o or d < o.d then
							bestOf[id] = { d = d, y = lerp(a.y, c.y, t), k = k }
						end
					end
				end
			end
		end
	end
	local list = {}
	for _, o in bestOf do
		table.insert(list, o)
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	return list
end

-- ---- The west waterfall and the jungle trail ------------------------------------------------------

-- The waterfall: a horseshoe of cliffs cut into Mount Ember's west slope, a stream coming down the
-- slope to the back wall's lip, and a round pool at the wall's foot; the bowl opens out to the jungle
-- downhill. Its frame: origin the bowl's middle, a along the back wall, b out away from the volcano.
-- R the bowl's radius (its walls), land its floor, lip the back wall's top (where the stream goes
-- over), pool its middle's b and radius, water its surface.
do
	local V = Island.VOLCANO
	local th, r = 3.1, 405
	local ox, oz = math.cos(th), math.sin(th)
	local x, z = V.x + ox * r, V.z + oz * r
	local land = 13
	local R = 46
	local lip = Island.natural(V.x + ox * (r - R), V.z + oz * (r - R)) - 2
	Island.FALLS = { x = x, z = z, ox = ox, oz = oz, R = R, land = land, lip = lip, poolB = -18, poolR = 24, water = land + 0.8, stream = 130 }
end

function Island.fallsLocal(x: number, z: number): (number, number)
	local W = Island.FALLS
	local dx, dz = x - W.x, z - W.z
	-- a along the cliff (the out direction turned a quarter), b out.
	return dx * -W.oz + dz * W.ox, dx * W.ox + dz * W.oz
end

function Island.fallsWorld(a: number, b: number): (number, number)
	local W = Island.FALLS
	return W.x - W.oz * a + W.ox * b, W.z + W.ox * a + W.oz * b
end

-- The jungle trail: a narrow dirt track for buggies off the Coast Road, through the jungle past the
-- ruins and the waterfall's pool to the treehouse, and back out to the Coast Road. Its points like
-- the road's (y its top: the ground's, smoothed), half its half width; GULLIES where it crosses a
-- ravine on a rope bridge (index into its points, the ravine's half width).
Island.TRAIL_HALF = 5
local TRAIL_STEP = 4
local function buildTrail(): ({ EmberPoint }, number)
	-- Waypoints (bearing from the island's middle, distance from it), smoothed into a curve.
	local W = Island.FALLS
	local function at(th: number, r: number): { number }
		return { Island.X + math.cos(th) * r, Island.Z + math.sin(th) * r }
	end
	local wps: { { number } } = {}
	-- In from the Coast Road (at its inside edge) ...
	local function roadIn(th: number): { number }
		for r = 520, 900, 2 do
			local x, z = Island.X + math.cos(th) * r, Island.Z + math.sin(th) * r
			local d = Island.road(x, z, 16)
			if d and d < 1.5 then
				return at(th, r - Island.ROAD_HALF)
			end
		end
		return at(th, 640)
	end
	table.insert(wps, roadIn(2.52))
	table.insert(wps, at(2.55, 620))
	table.insert(wps, at(2.66, 560)) -- the ruins
	table.insert(wps, at(2.82, 545))
	-- ... round in front of the pool ...
	do
		local ax, az = Island.fallsWorld(-58, W.R + 26)
		table.insert(wps, { ax, az })
		local bx, bz = Island.fallsWorld(0, W.R + 36)
		table.insert(wps, { bx, bz })
		local cx, cz = Island.fallsWorld(58, W.R + 26)
		table.insert(wps, { cx, cz })
	end
	table.insert(wps, at(3.41, 556))
	table.insert(wps, at(3.47, 604)) -- the treehouse
	table.insert(wps, roadIn(3.54))
	-- Catmull-Rom through the waypoints, fine.
	local fine: { { number } } = {}
	local n = #wps
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = wps[math.max(1, i - 1)], wps[i], wps[i + 1], wps[math.min(n, i + 2)]
		for k = 0, 23 do
			local t = k / 24
			local t2, t3 = t * t, t * t * t
			local function cr(a: number, b: number, c: number, d: number): number
				return 0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
			end
			table.insert(fine, { cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2]) })
		end
	end
	table.insert(fine, wps[n])
	local cum = { 0 }
	for i = 2, #fine do
		cum[i] = cum[i - 1] + math.sqrt((fine[i][1] - fine[i - 1][1]) ^ 2 + (fine[i][2] - fine[i - 1][2]) ^ 2)
	end
	local total = cum[#fine]
	local count = math.floor(total / TRAIL_STEP + 0.5)
	local step = total / count
	local pts: { EmberPoint } = {}
	local j = 1
	for k = 0, count do
		local want = math.min(k * step, total)
		while j < #fine - 1 and cum[j + 1] < want do
			j += 1
		end
		local a, b = fine[j], fine[j + 1]
		local t = math.clamp((want - cum[j]) / math.max(1e-6, cum[j + 1] - cum[j]), 0, 1)
		table.insert(pts, { x = lerp(a[1], b[1], t), z = lerp(a[2], b[2], t), y = 0, s = want, tx = 0, tz = 0, nx = 0, nz = 0, leg = 0, out = 0 })
	end
	for k, p in pts do
		local a, b = pts[math.max(1, k - 1)], pts[math.min(#pts, k + 1)]
		local tx, tz = b.x - a.x, b.z - a.z
		local mm = math.sqrt(tx * tx + tz * tz)
		tx, tz = tx / mm, tz / mm
		local nx, nz = tz, -tx
		if nx * (p.x - Island.X) + nz * (p.z - Island.Z) < 0 then
			nx, nz = -nx, -nz
		end
		p.tx, p.tz, p.nx, p.nz = tx, tz, nx, nz
	end
	-- Its top: the natural ground, smoothed along it, meeting the Coast Road's level at each end.
	local raw = {}
	for k, p in pts do
		raw[k] = Island.natural(p.x, p.z)
	end
	local WW = 6
	for k, p in pts do
		local sum, wt = 0, 0
		for d = -WW, WW do
			local q = raw[math.clamp(k + d, 1, #pts)]
			local w = 1 - math.abs(d) / (WW + 1)
			sum += q * w
			wt += w
		end
		p.y = sum / wt
	end
	for _, e in { 1, #pts } do
		local _, _, _, ry = Island.road(pts[e].x, pts[e].z, 30)
		for k = 0, 10 do
			local i = if e == 1 then 1 + k else #pts - k
			pts[i].y = lerp(ry, pts[i].y, k / 10)
		end
	end
	return pts, total
end
Island.TRAIL, Island.TRAIL_LENGTH = buildTrail()

-- The two ravines the trail crosses on rope bridges: at a fraction of its length, the ravine's half
-- width across the trail and how far down it goes.
Island.GULLIES = { { f = 0.16, half = 9, deep = 9, len = 70 }, { f = 0.83, half = 8, deep = 8, len = 60 } }
for _, g in Island.GULLIES do
	local k = math.floor(g.f * (#Island.TRAIL - 1)) + 1
	g.k = k
	local p = Island.TRAIL[k]
	g.x, g.z, g.y, g.tx, g.tz = p.x, p.z, p.y, p.tx, p.tz
end

local trailBuckets: { [number]: { number } } = {}
for k, p in Island.TRAIL do
	local key = bkey(math.floor(p.x / CELL), math.floor(p.z / CELL))
	local b = trailBuckets[key]
	if not b then
		b = {}
		trailBuckets[key] = b
	end
	table.insert(b, k)
end

-- The jungle trail near (x, z) within `reach` (up to 40): how far from its middle line, its top there,
-- which point. nil if none.
function Island.trail(x: number, z: number, reach: number?): (number?, number, number)
	local R = math.min(reach or 30, 40)
	local pts = Island.TRAIL
	local best, by, bk = math.huge, 0, 0
	for ix = math.floor((x - R) / CELL), math.floor((x + R) / CELL) do
		for iz = math.floor((z - R) / CELL), math.floor((z + R) / CELL) do
			local b = trailBuckets[bkey(ix, iz)]
			if b then
				for _, k in b do
					local a = pts[k]
					local c = pts[math.min(#pts, k + 1)]
					local ex, ez = c.x - a.x, c.z - a.z
					local len2 = math.max(1e-6, ex * ex + ez * ez)
					local t = math.clamp(((x - a.x) * ex + (z - a.z) * ez) / len2, 0, 1)
					local d = math.sqrt((x - a.x - ex * t) ^ 2 + (z - a.z - ez * t) ^ 2)
					if d < best then
						best, by, bk = d, lerp(a.y, c.y, t), k
					end
				end
			end
		end
	end
	if bk == 0 or best > R then
		return nil, 0, 0
	end
	return best, by, bk
end

-- A ravine's depth below the ground at (x, z), floor height there (0 off it): a dry rocky gully
-- crossing the trail square to it, its line winding gently, V-shaped, fading out at its ends.
local function gullyCut(x: number, z: number): number
	local cut = 0
	for _, g in Island.GULLIES do
		local dx, dz = x - g.x, z - g.z
		local side = dx * -g.tz + dz * g.tx -- along the ravine
		local along = dx * g.tx + dz * g.tz - math.sin(side / 23) * 6 -- across it
		if math.abs(along) < g.half + 8 and math.abs(side) < g.len then
			local wAcross = 1 - smooth(g.half * 0.3, g.half + 8, math.abs(along))
			local wAlong = 1 - smooth(g.len * 0.55, g.len, math.abs(side))
			cut = math.max(cut, g.deep * wAcross * wAlong)
		end
	end
	return cut
end
Island.gullyCut = gullyCut

-- How much (x, z) is jungle (0 to 1): the west of the island between the Coast Road and Mount
-- Ember's bare slopes, fading out at its ends (shared/IslandJungle plants it; the countryside's
-- palms stay out of it).
Island.JUNGLE = { th0 = 2.42, th1 = 3.62, fade = 0.12 }
function Island.jungleWeight(x: number, z: number): number
	local J = Island.JUNGLE
	local th = math.atan2(z - Island.Z, x - Island.X) % (2 * math.pi)
	local w = smooth(J.th0, J.th0 + J.fade, th) * (1 - smooth(J.th1 - J.fade, J.th1, th))
	if w <= 0 then
		return 0
	end
	return w * (1 - smooth(18, 34, Island.volcanoRise(x, z)))
end

-- Port Sol's pier's frame (shared/IslandTown.pierFrame): its foot at the seawall, its yaw (its +z
-- out along it), cos and sin of that.
local pierCache: { x: number, z: number, yaw: number, c: number, s: number }? = nil
local function pierFrame(): { x: number, z: number, yaw: number, c: number, s: number }
	if pierCache then
		return pierCache
	end
	local x, z, _, _, _, nx, nz = Island.alongRoad(0, Island.PIER_N)
	local yaw = math.atan2(nx, nz)
	pierCache = { x = x, z = z, yaw = yaw, c = math.cos(yaw), s = math.sin(yaw) }
	return pierCache :: any
end

-- ---- Port Sol's pad -----------------------------------------------------------------------------

-- Where (x, z) is in Port Sol's frame: arc length along the road from the port's middle, and out
-- from the road's middle line (negative inland), or nil when it's nowhere near the town.
function Island.townFrame(x: number, z: number): (number?, number)
	local px, pz = Island.ROAD[PORT_I].x, Island.ROAD[PORT_I].z
	if (x - px) ^ 2 + (z - pz) ^ 2 > 520 * 520 then
		return nil, 0
	end
	-- Search along the road near the port for the nearest point (the bay side reaches 230 out).
	local best, bs, bn = math.huge, 0, 0
	local n = #Island.ROAD
	local span = math.ceil((Island.TOWN.half + 160) / Island.ROAD_STEP)
	for d = -span, span do
		local p = Island.ROAD[(PORT_I - 1 + d) % n + 1]
		local dd = (p.x - x) ^ 2 + (p.z - z) ^ 2
		if dd < best then
			best = dd
			bs = d * Island.ROAD_STEP
			bn = (x - p.x) * p.nx + (z - p.z) * p.nz
		end
	end
	-- (Between points: along by the tangent.)
	local p = Island.ROAD[(PORT_I - 1 + math.floor(bs / Island.ROAD_STEP + 0.5)) % n + 1]
	bs += (x - p.x) * p.tx + (z - p.z) * p.tz
	return bs, bn
end

-- How much of Port Sol's levelling applies at (x, z): 1 on its pad, easing to 0 round it.
local function townWeight(x: number, z: number): number
	local s, n = Island.townFrame(x, z)
	if not s then
		return 0
	end
	local T = Island.TOWN
	local along = smooth(T.half + 40, T.half, math.abs(s))
	local inland = smooth(-T.inland - 30, -T.inland, n)
	return along * inland
end
Island.townWeight = townWeight

-- ---- The ground ---------------------------------------------------------------------------------

export type Sample = { h: number, mat: string, shore: number, road: number?, town: number, water: number? }

-- The ground at (x, z): its height, its Terrain material (a name of Enum.Material), how far in from
-- the water's edge, how far from the road's middle line (nil: far off) and how much it's Port Sol's.
function Island.sample(x: number, z: number): Sample
	local h, s = Island.natural(x, z)
	-- (The sand's top edge ragged, the grass running down onto it in tongues and sandy bays left in
	-- it, not one even line round the island.)
	local mat = if s < Island.BEACH + 6 + (fbm(x / 26, z / 26, 241, 2) - 0.5) * 12 then "Sand" else "Grass"
	-- Port Sol: its pad at the town's level, out to the bay's beach, where the promenade's wall drops
	-- to the sand (shared/IslandTown).
	local tw = townWeight(x, z)
	if tw > 0 and s > Island.BEACH - 2 then
		h = lerp(h, Island.TOWN.y - 0.2, tw)
		if tw > 0.5 then
			mat = "Grass"
		end
	end
	-- The ferry's berth off Port Sol's pier and the lane it comes in along, past the T-head's front
	-- (shared/Ferry): the sea floor dredged down so the Sunbird floats clear. In the pier's frame
	-- (u across, v out from the promenade's seawall: shared/IslandTown).
	if s < 0 then
		local P = pierFrame()
		local dx, dz = x - P.x, z - P.z
		local u, v = dx * P.c - dz * P.s, dx * P.s + dz * P.c
		local w = smooth(Island.PIER_HEAD - 14, Island.PIER_HEAD, v) * smooth(Island.PIER_HEAD + 130, Island.PIER_HEAD + 100, v) * smooth(-460, -420, u) * smooth(150, 120, u)
		if w > 0 then
			h = math.min(h, lerp(h, Island.BERTH_DEEP, w))
		end
	end
	-- The airstrip (shared/IslandSites): runway, apron and lane flat at its turf's height, the slope
	-- eased round them; the runway mown in light and dark stripes across it.
	local strip = false
	do
		local out, what = Island.airstrip(x, z)
		if out < 40 then
			local A = Island.AIRSTRIP
			if out < 0 then
				h = A.y
				strip = true
				if what == "runway" then
					local u = Island.frameLocal(Island.AIRSTRIP_FRAME, x, z)
					mat = if math.floor((u + A.len / 2) / 20) % 2 == 0 then "Grass" else "LeafyGrass"
				else
					mat = "Ground"
				end
			else
				h = lerp(A.y, h, smooth(0, 40, out))
			end
		end
	end
	-- The plantation: field, yard and lane flat, eased round; a strip of bare earth under each row.
	do
		local out, what = Island.plantation(x, z)
		if out < 36 then
			local P = Island.PLANTATION
			if out < 0 then
				h = P.y
				strip = true
				mat = "Ground"
				if what == "field" then
					local _, v = Island.frameLocal(Island.PLANTATION_FRAME, x, z)
					local near = math.huge
					for _, rv in P.rows do
						near = math.min(near, math.abs(v - rv))
					end
					mat = if near < 3.5 + (fbm(x / 9, z / 9, 313, 2) - 0.5) * 2 then "Ground" else "Grass"
				end
			else
				h = lerp(P.y, h, smooth(0, 36, out))
			end
		end
	end
	-- The reef: knolls of reef rock rising from the lagoon's sandy floor, still under the water.
	if Island.onReef(x, z, 40) then
		local u, v = Island.frameLocal(Island.REEF_FRAME, x, z)
		local rh, w = Island.reefFloor(u, v)
		if w > 0 then
			h = math.max(h, lerp(h, rh, w))
			if w > 0.4 and h > Island.REEF.top + 0.6 then
				mat = "Rock"
			end
		end
	end
	-- The mangroves: the beach and the shallows become mud flats (the banks just over the water).
	if Island.inMangroves(x, z, 30) then
		local u, v = Island.frameLocal(Island.MANGROVE_FRAME, x, z)
		local mh, w = Island.mangroveFloor(u, v)
		if w > 0 then
			h = lerp(h, mh, w)
			if w > 0.3 and h < 2 then
				mat = "Mud"
				strip = true
			end
		end
	end
	-- Buggy Dunes: the sand built up over the beach and the shallows, all of it sand.
	if Island.inDunes(x, z, 40) then
		local u, v = Island.frameLocal(Island.DUNES_FRAME, x, z)
		local dh, w = Island.duneHeight(u, v)
		if w > 0 then
			h = lerp(h, dh, w)
			if w > 0.25 then
				mat = "Sand"
				strip = true
			end
		end
	end
	-- The road: its slab sits in the ground, shoulders easing it out to the land either side.
	local rd, _, _, ry = Island.road(x, z, 60)
	if rd then
		local half = Island.ROAD_HALF
		local flat
		if rd < half - 1.5 then
			-- (Well under the slab: Roblox draws a voxel column's top a little bumpy, and the bumps
			-- mustn't show through the asphalt.)
			flat = ry - Island.SLAB - 0.4
		elseif rd < half + 1 then
			flat = lerp(ry - Island.SLAB - 0.4, ry - Island.SLAB + 0.3, (rd - half + 1.5) / 2.5)
		elseif rd < half + 3 then
			flat = lerp(ry - Island.SLAB + 0.3, ry - 0.15, (rd - half - 1) / 2)
		else
			flat = ry - 0.15
		end
		local w = 1 - smooth(half + 3, half + 34, rd)
		h = lerp(h, flat, w)
		if rd < half + 1 then
			mat = "Asphalt" -- (where any of it peeps through, it's the road's colour)
		elseif rd < half + 9 and tw < 0.5 then
			mat = "Sand"
		end
	end
	-- Mount Ember's road: cut and filled to its top, the slopes between its legs eased from one to
	-- the next (each stretch close by pulls the ground toward its own level).
	local em = Island.ember(x, z, 40)
	if #em > 0 and not (rd and rd < Island.ROAD_HALF + 3) then
		local function flatOf(o: { d: number, y: number, k: number }): number
			local half = Island.emberHalf(o.k)
			if o.d < half - 1.5 then
				return o.y - Island.SLAB - 0.4
			elseif o.d < half + 1 then
				return lerp(o.y - Island.SLAB - 0.4, o.y - Island.SLAB + 0.3, (o.d - half + 1.5) / 2.5)
			elseif o.d < half + 3 then
				return lerp(o.y - Island.SLAB + 0.3, o.y - 0.15, (o.d - half - 1) / 2)
			end
			return o.y - 0.15
		end
		local half = Island.emberHalf(em[1].k)
		if em[1].d < half + 3 then
			h = flatOf(em[1])
			mat = if em[1].d < half + 1 then "Asphalt" else "Rock"
		else
			local sw, sh = 0, 0
			for _, o in em do
				local w = 1 - smooth(half + 3, half + 30, o.d)
				sw += w
				sh += w * flatOf(o)
			end
			local rest = math.max(0, 1 - sw)
			h = (sh + rest * h) / (sw + rest)
		end
	end
	-- The gap the crater jump lands through: a floor under its track, its sides climbing back to the rim.
	do
		local V = Island.VOLCANO
		local G = Island.JUMP_GAP
		local gx, gz = G.x1 - G.x0, G.z1 - G.z0
		local m = math.sqrt(gx * gx + gz * gz)
		local px, pz = x - V.x - G.x0, z - V.z - G.z0
		local t, off = (px * gx + pz * gz) / m, math.abs(px * gz - pz * gx) / m
		if t > -14 and t < m and off < 40 then
			local floor = lerp(G.y0, G.y1, math.clamp(t / m, 0, 1)) - 2.5
			h = math.min(h, floor + math.max(0, off - G.half) * 1.1)
		end
	end
	-- The car park's pad, and the slope eased round it.
	do
		local P = Island.EMBER_PARK
		local u, v = Island.parkLocal(x, z)
		local out = math.max(math.abs(u) - P.wide / 2, math.abs(v) - P.len / 2, 0)
		if out < 30 then
			local flat = P.y - Island.SLAB + 0.3
			if out < 2 then
				h = flat
				mat = "Ground"
			else
				h = lerp(flat, h, smooth(2, 30, out))
			end
		end
		-- A notch through the crater rim from the car park's crater side (the viewing platform looks
		-- down it at the lava), its floor a little under the pad, its sides easing up into the rim.
		if u > P.wide / 2 + 2 then
			local V = Island.VOLCANO
			local rv = math.sqrt((x - V.x) ^ 2 + (z - V.z) ^ 2)
			if rv > V.crater * 0.45 and rv < V.crater + 80 and math.abs(v) < 40 then
				local cut = lerp(P.y - 3, h, smooth(22, 40, math.abs(v)))
				if cut < h - 0.01 then
					h = cut
					mat = "Rock"
				end
			end
		end
	end
	-- The Sun Door's stairway (shared/IslandTemple): a shallow trench up the slope from the shrine's
	-- door to the terrace, so its stone steps stand clear of the ground.
	if not templeBusy then
		local T = Island.TEMPLE_DOOR
		local V = Island.VOLCANO
		local ox, oz = x - V.x, z - V.z
		local r = ox * T.dx + oz * T.dz
		local across = math.abs(ox * T.dz - oz * T.dx)
		if r > T.front - 2 and r < T.front + 18 and across < 16 then
			if not templeLine then
				templeBusy = true
				local fx, fz = V.x + T.dx * T.front, V.z + T.dz * T.front
				local y0 = Island.sample(fx, fz).h
				templeBusy = false
				local k = 0.85
				templeLine = { y0 = y0, k = k, r1 = T.front + (T.top - y0) / k }
			end
			local L = templeLine :: any
			if r < L.r1 + 1 then
				local floor = L.y0 + math.max(0, r - T.front) * L.k - 1.6
				local w = 1 - smooth(8, 14, across) -- (wide enough for the side walls and the guardians by the door)
				w *= smooth(T.front - 2, T.front - 0.5, r) * (1 - smooth(L.r1 - 1, L.r1 + 1, r))
				if floor < h and w > 0 then
					h = lerp(h, floor, w)
					if w > 0.5 then
						mat = "Rock"
					end
				end
			end
		end
	end
	-- The waterfall: the bowl, its walls, the pool, the stream's bed down the slope above the lip.
	local water: number? = nil
	do
		local W = Island.FALLS
		local a, b = Island.fallsLocal(x, z)
		if math.abs(a) < W.R + 40 and b > -W.R - W.stream - 20 and b < W.R + 50 then
			local bd = math.sqrt(a * a + b * b)
			-- The bowl: its floor at land, walls steep over the last few studs, its open side easing
			-- down to the floor.
			if bd < W.R + 30 then
				local wall = smooth(W.R - 5, W.R + 1, bd)
				local inside = lerp(W.land, h, wall)
				local open = smooth(0, W.R, b) -- (out over the open side the walls fade to the slope)
				local t = (1 - open) + open * (1 - smooth(W.R - 10, W.R + 30, bd))
				if h > W.land then
					h = lerp(h, inside, t)
				end
				if wall > 0.15 and wall < 0.95 and open < 0.6 then
					mat = "Rock"
				elseif bd < W.R - 3 then
					mat = "Grass"
				end
			end
			-- The pool: a bowl under the water, its edge sand, rocks round it.
			local pd = math.sqrt(a * a + (b - W.poolB) ^ 2)
			if pd < W.poolR + 3 then
				h = lerp(W.land - 6, W.land, smooth(W.poolR - 12, W.poolR + 1, pd))
				if pd < W.poolR then
					water = W.water
				end
				mat = if pd > W.poolR - 5 then "Sand" else "Rock"
			end
			-- The stream's bed: a channel down the slope to the lip, its floor never under the lip.
			if b < -W.R + 4 and b > -W.R - W.stream and math.abs(a) < 12 then
				local wAcross = 1 - smooth(3.5, 12, math.abs(a))
				local wEnd = smooth(-W.R - W.stream, -W.R - W.stream + 25, b)
				local bed = math.max(W.lip, h - 3.5)
				h = lerp(h, bed, wAcross * wEnd)
				if math.abs(a) < 6 then
					mat = "Rock"
				end
			end
		end
	end
	-- The jungle trail: its dirt track pressed into the ground, the ravines it bridges.
	do
		local td, ty = Island.trail(x, z, 24)
		if td then
			local half = Island.TRAIL_HALF
			local w = 1 - smooth(half + 1, half + 16, td)
			if rd then
				w *= smooth(Island.ROAD_HALF + 1, Island.ROAD_HALF + 4, rd) -- (the Coast Road's own slab bed wins)
			end
			h = lerp(h, ty - 0.2, w)
			if td < half + 0.8 and not (rd and rd < Island.ROAD_HALF + 1) then
				mat = "Ground"
			end
		end
		local cut = gullyCut(x, z)
		if cut > 0 then
			h = math.max(math.min(h, Island.WATER + 2.5), h - cut)
			if cut > 2 then
				mat = "Rock"
			end
		end
	end
	-- The open grass in patches, so it isn't one flat green: lush deep-green meadow (LeafyGrass) in
	-- broad drifts, more of it in the jungle, and now and then a bare earthy patch (Ground), most
	-- under the jungle's trees. (Not in Port Sol, nor beside the roads, whose verges stay plain.)
	if mat == "Grass" and not strip and tw < 0.05 and not (rd and rd < Island.ROAD_HALF + 3) then
		local jw = Island.jungleWeight(x, z)
		local lush = fbm(x / 70, z / 70, 211, 3) + jw * 0.25
		local bare = fbm(x / 21, z / 21, 233, 2) + jw * 0.12
		if bare > 0.73 and s > Island.BEACH + 20 then
			mat = "Ground"
		elseif lush > 0.54 then
			mat = "LeafyGrass"
		end
	end
	-- Steep ground is rock; Mount Ember's upper slopes bare.
	local rise = volcano(x, z)
	if rise > 120 then
		mat = "Basalt"
	elseif rise > 55 then
		mat = if fbm(x / 30, z / 30, 91, 2) > 0.5 then "Ground" else "Rock"
	end
	if rise > 0 then
		local V = Island.VOLCANO
		local r = math.sqrt((x - V.x) ^ 2 + (z - V.z) ^ 2)
		if r < V.crater * 0.62 then
			mat = "CrackedLava"
		end
	end
	return { h = h, mat = mat, shore = s, road = rd, town = tw, water = water }
end

-- Is (x, z) out over the sea (past the water's edge)?
function Island.atSea(x: number, z: number): boolean
	local dx, dz = x - Island.X, z - Island.Z
	return math.sqrt(dx * dx + dz * dz) > Island.shore(math.atan2(dz, dx))
end

-- Is (x, z) near enough the island to count as being there (its sea included): the client puts on
-- the island's sunny look, the world past it is hidden and the sea is drawn to the horizon.
function Island.near(x: number, z: number, margin: number?): boolean
	local dx, dz = x - Island.X, z - Island.Z
	local r = (margin or 0) + 2600
	return dx * dx + dz * dz < r * r
end

-- Is (x, z) within the box the island's Terrain is written in?
function Island.inBox(x: number, z: number, margin: number?): boolean
	local B, m = Island.BOX, margin or 0
	return x >= B.x0 - m and x <= B.x1 + m and z >= B.z0 - m and z <= B.z1 + m
end

-- Where the island's Terrain really ends: its box out to whole chunks.
function Island.terrainEdge(): { x0: number, x1: number, z0: number, z1: number }
	local B, S = Island.BOX, Island.CHUNK
	return { x0 = math.floor(B.x0 / S) * S, x1 = math.ceil(B.x1 / S) * S, z0 = math.floor(B.z0 / S) * S, z1 = math.ceil(B.z1 / S) * S }
end

-- The sea as flat sheets (client/Island lays them while you're there), each { x, z (its middle),
-- w, d (along x and z), top }:
--   - under the Terrain's water, so the deep looks deep. It lies at SEA_BED: well under the
--     lagoon's sand: when it lay at 6 studs, so did the sand, and they
--     flickered through each other in patches (Kegan, 2026-12-28);
--   - from the Terrain's edge out, right up at the water's top, to the horizon: when it stopped 4,000
--     studs off, a black gap showed between the sea and the sky;
--   - over the Terrain's outermost water, thin strips of the open sea fading in toward the edge, so
--     the rippled water and the plain sea past it run into each other with no line.
-- far: wider than a part can be, so it's drawn stretched.
export type Sheet = { x: number, z: number, w: number, d: number, top: number, far: boolean?, fade: number? }
local MAX_PART = 2048
local function cuts(a: number, b: number): { number }
	local n = math.ceil((b - a) / MAX_PART)
	local out = {}
	for i = 0, n do
		out[i + 1] = a + (b - a) * i / n
	end
	return out
end
function Island.seaSheets(): { Sheet }
	local out: { Sheet } = {}
	local function sheet(x0: number, x1: number, z0: number, z1: number, top: number, far: boolean?, fade: number?)
		table.insert(out, { x = (x0 + x1) / 2, z = (z0 + z1) / 2, w = x1 - x0, d = z1 - z0, top = top, far = far, fade = fade })
	end
	local function tiles(x0: number, x1: number, z0: number, z1: number, top: number, fade: number?)
		local xs, zs = cuts(x0, x1), cuts(z0, z1)
		for i = 1, #xs - 1 do
			for j = 1, #zs - 1 do
				sheet(xs[i], xs[i + 1], zs[j], zs[j + 1], top, nil, fade)
			end
		end
	end
	-- Four strips round a hole: (x0..x1, z0..z1) is the hole, R the outside from the island's middle.
	local function ring(lay: (number, number, number, number, number) -> (), x0: number, x1: number, z0: number, z1: number, R: number, top: number)
		lay(Island.X - R, x0, Island.Z - R, Island.Z + R, top)
		lay(x1, Island.X + R, Island.Z - R, Island.Z + R, top)
		lay(x0, x1, Island.Z - R, z0, top)
		lay(x0, x1, z1, Island.Z + R, top)
	end
	local E = Island.terrainEdge()
	local LAP = 64 -- (it runs on a little under the open sea, so no gap shows at the step)
	tiles(E.x0 - LAP, E.x1 + LAP, E.z0 - LAP, E.z1 + LAP, Island.SEA_BED)
	ring(tiles, E.x0, E.x1, E.z0, E.z1, Island.SEA_NEAR, Island.SEA_TOP)
	-- (Frames inside one another, the outermost nearly solid.)
	local B = Island.SEA_BLEND
	local function inset(k: number): (number, number, number, number)
		local f = k / B.steps
		return E.x0 + B.x0 * f, E.x1 - B.x1 * f, E.z0 + B.z0 * f, E.z1 - B.z1 * f
	end
	for k = 1, B.steps do
		local ax0, ax1, az0, az1 = inset(k - 1)
		local bx0, bx1, bz0, bz1 = inset(k)
		local fade = smooth(0, B.steps + 1, k)
		tiles(ax0, bx0, az0, az1, B.top, fade)
		tiles(bx1, ax1, az0, az1, B.top, fade)
		tiles(bx0, bx1, az0, bz0, B.top, fade)
		tiles(bx0, bx1, bz1, az1, B.top, fade)
	end
	local N = Island.SEA_NEAR - 512
	ring(function(x0, x1, z0, z1, top)
		sheet(x0, x1, z0, z1, top, true)
	end, Island.X - N, Island.X + N, Island.Z - N, Island.Z + N, Island.SEA_FAR, Island.SEA_UNDER)
	return out
end

-- ---- The road's parts ----------------------------------------------------------------------------

-- The road as spots for client/Farmland, about every 160 studs of it: the asphalt slab in 8-stud
-- pieces (each a touch longer than its step so the outside of a bend shows no gap), white edge lines
-- and a dashed yellow middle line. Through Port Sol, kerbs and no edge lines (shared/IslandTown lays
-- its sidewalks).
local SPOT_EVERY = 20
local ASPHALT = "#4a4d52"
function Island.roadSpots(): { { [string]: any } }
	local out = {}
	local pts = Island.ROAD
	local n = #pts
	local half = Island.ROAD_HALF
	for k0 = 1, n, SPOT_EVERY do
		local mid = pts[math.min(n, k0 + SPOT_EVERY // 2)]
		local pieces = {}
		local sy = mid.y
		for k = k0, math.min(n, k0 + SPOT_EVERY - 1) do
			local a, b = pts[k], pts[k % n + 1]
			local cx, cz, cy = (a.x + b.x) / 2, (a.z + b.z) / 2, (a.y + b.y) / 2
			local ex, ey, ez = b.x - a.x, b.y - a.y, b.z - a.z
			local flat = math.sqrt(ex * ex + ez * ez)
			local ry = math.atan2(ex, ez)
			local rx = -math.atan2(ey, flat)
			local len = math.sqrt(flat * flat + ey * ey)
			local u, v = cx - mid.x, cz - mid.z
			local yTop = cy - sy
			-- (Pieces sit SINK under the frame's top: spots carry y = the road's top + SINK.)
			table.insert(pieces, { n = "Asphalt", s = "Block", u = u, y = yTop - Island.SLAB / 2, v = v, w = half * 2, h = Island.SLAB, d = len + 0.7, ry = ry, rx = rx, c = ASPHALT, m = "Asphalt", solid = true, road = true, lod = "both" })
			local along = math.min(a.s, Island.ROAD_LENGTH - a.s)
			local inTown = along < Island.TOWN.half + 10
			-- Edge lines (white), just in from each edge; the middle line dashed (yellow).
			local nx, nz = (a.nx + b.nx) / 2, (a.nz + b.nz) / 2
			if not inTown then
				for _, side in { -1, 1 } do
					local o = side * (half - 1.4)
					table.insert(pieces, { n = "EdgeLine", s = "Block", u = u + nx * o, y = yTop + 0.03, v = v + nz * o, w = 0.5, h = 0.06, d = len + 0.7, ry = ry, rx = rx, c = "#f2f2ee", m = "SmoothPlastic", lod = "both" })
				end
			end
			if k % 2 == 0 then
				table.insert(pieces, { n = "MiddleLine", s = "Block", u = u, y = yTop + 0.03, v = v, w = 0.45, h = 0.06, d = len * 0.6, ry = ry, rx = rx, c = "#f2c230", m = "SmoothPlastic", lod = "both" })
			end
		end
		table.insert(out, { x = mid.x, y = sy + 0.6, z = mid.z, yaw = 0, pieces = pieces, road = true })
	end
	return out
end

return Island
