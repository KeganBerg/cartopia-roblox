--!strict
--!native
-- The Sundown Badlands (2026-12-25, Kegan: a desert "beyond the farms opposite to meridian"): a
-- desert past the world's +x/+z corner, reached by the Sundown Gap road (shared/Landscape.SUNDOWN_ROAD)
-- from the Farm Loop's corner through a canyon in the rim. Meridian City lies past the opposite
-- corner.
--
-- Its frame: u across the diagonal (toward +x/-z), v out along it from the world's middle, so the
-- world's corner is at (0, CORNER_V) and the world's two edges there run off at 45 degrees:
--   u = (x - z) / sqrt 2,  v = (x + z) / sqrt 2.
-- The open desert is a rounded oblong (|u| < U_HALF, V_TOP < v < V_END) walled all round by sheer red
-- cliffs; behind them high ground (a plateau of crags), falling away at its far sides (OUT past the
-- cliffs) to where the far land carries on, pressed down under it all (tools/models). Toward the
-- world's corner the high ground runs on up to the world's edge and meets the rim there, so the rim
-- and the desert's cliffs read as one range, cut only by the Sundown Gap's canyon. An invisible wall
-- stands at the cliffs' foot and along the canyon's sides (Desert.walls).
--
-- Plain arithmetic, so the tests and preview tools can use it:
--   Desert.inside(x, z)      the Terrain's ground here is this module's (server/Landscape)
--   Desert.sample(x, z)      the ground's height (and facts for its material)
--   Desert.material(...)     what the ground's top is made of
--   Desert.reachable(x, z)   where players can be (the canyon past the world's edge, the open desert)
--   Desert.fallen(x, y, z)   for client/LandCatch: well under the desert's ground
--   Desert.walls()           the invisible walls, as segments (server/Landscape builds them)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")

local Desert = {}

local R2 = math.sqrt(0.5)
Desert.CORNER_V = Landscape.REACH / R2 -- the world's corner, out along the diagonal
Desert.U_HALF = 1900 -- the open desert reaches this far each side of the diagonal
Desert.V_TOP = 9060 -- ... from here (its near cliffs, the Sundown Gap's canyon mouth)
Desert.V_END = 12600 -- ... to here
Desert.ROUND = 700 -- its corners are rounded this much
Desert.OUT = 340 -- the high ground reaches this far past the cliffs before falling to the far land
Desert.FLOOR_Y = 4 -- the desert floor's level
Desert.RIM_Y = -22 -- the ground at the high ground's far side, just over the far land pressed under it
Desert.CLIFF_RUN = 46 -- the cliffs' run, top to foot (in from the outline)
Desert.APRON = 90 -- their scree reaches this far out in front of their foot
Desert.WALL_IN = Desert.CLIFF_RUN - 3 -- the invisible wall stands this far in from the outline
-- Cactus Junction: the town where the Sundown Gap road comes in (step 1b dresses it), on a level
-- pad either side of the road.
Desert.JUNCTION = { u = 0, v = 9640, hu = 300, hv = 270, y = 5, ease = 70 }
-- Its Terrain colours (global: these materials are only used here and on the rim by the +x/+z
-- corner; server/Landscape sets them).
Desert.COLOURS = { Sandstone = "#b25d3a", Limestone = "#d6a874", Salt = "#efe9dc" }
-- The box the Terrain is written over: past the world's edge only (Desert.inside).
Desert.BOX = {
	u0 = -Desert.U_HALF - Desert.OUT,
	u1 = Desert.U_HALF + Desert.OUT,
	v0 = Desert.CORNER_V - Desert.U_HALF - Desert.OUT,
	v1 = Desert.V_END + Desert.OUT,
}

local BED = 20 -- the land this close to a road lies at its level (shared/Landscape's)
local hash = Landscape.hash

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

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
Desert.fbm = fbm

-- Sharp ridges (craggy tops), 0..1.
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

-- (u, v) of (x, z), and back.
function Desert.frame(x: number, z: number): (number, number)
	return (x - z) * R2, (x + z) * R2
end
function Desert.toWorld(u: number, v: number): (number, number)
	return (v + u) * R2, (v - u) * R2
end

-- How far (u, v) is inside a rounded oblong (negative outside).
local function oblong(u: number, v: number, v0: number, v1: number): number
	local R = Desert.ROUND
	local qu = math.abs(u) - (Desert.U_HALF - R)
	local qv = math.abs(v - (v0 + v1) / 2) - ((v1 - v0) / 2 - R)
	local ou, ov = math.max(qu, 0), math.max(qv, 0)
	return -(math.sqrt(ou * ou + ov * ov) + math.min(math.max(qu, qv), 0) - R)
end

-- How the cliffs' line wanders in and out (buttresses and bays), studs.
local function wander(x: number, z: number): number
	return 70 * (fbm(x / 520, z / 520, 501, 3) - 0.5) + 26 * (fbm(x / 130, z / 130, 502, 2) - 0.5)
end

-- How far (x, z) is inside the open desert's outline (negative outside: in the high ground).
function Desert.inward(x: number, z: number): number
	local u, v = Desert.frame(x, z)
	return oblong(u, v, Desert.V_TOP, Desert.V_END) + wander(x, z)
end

-- How far (x, z) is inside the high ground's far sides (the outline, OUT further out, and carried
-- on toward the world, so beside the world's edge it never falls away).
local function backward(u: number, v: number): number
	return oblong(u, v, Desert.CORNER_V - 3000, Desert.V_END) + Desert.OUT
end

-- Whether (x, z) is past the world's edge by its +x/+z corner.
local function past(x: number, z: number): number
	return math.max(x, z) - Landscape.REACH
end

function Desert.inside(x: number, z: number): boolean
	if past(x, z) <= 0 then
		return false
	end
	local u, v = Desert.frame(x, z)
	local B = Desert.BOX
	return u > B.u0 and u < B.u1 and v < B.v1 and v > B.v0
end

-- Within margin of the desert's box, past the world's edge (server/Landscape's sampling reaches a
-- little over).
function Desert.near(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	if past(x, z) <= -m then
		return false
	end
	local u, v = Desert.frame(x, z)
	local B = Desert.BOX
	return u > B.u0 - m and u < B.u1 + m and v < B.v1 + m and v > B.v0 - m
end

-- How far (x, z) is outside Cactus Junction's pad (0 inside).
function Desert.junction(x: number, z: number): number
	local u, v = Desert.frame(x, z)
	local J = Desert.JUNCTION
	local du = math.max(0, math.abs(u - J.u) - J.hu)
	local dv = math.max(0, math.abs(v - J.v) - J.hv)
	return math.sqrt(du * du + dv * dv)
end

-- ---- The open desert's landforms (desert step 2) ------------------------------------------------
-- All in the desert's frame (u, v). Off the roads (Landscape.DESERT_WAYS), which level through.

-- The Redrock Mesas west of town (+u): flat-topped red buttes, sheer sides with ledges, scree at
-- their feet. Eagle Mesa, the biggest, has the lookout on top (step 2b).
Desert.MESAS = {
	{ name = "eagle", u = 1300, v = 9890, r = 230, h = 130 },
	{ u = 760, v = 9800, r = 100, h = 70 },
	{ u = 920, v = 10080, r = 120, h = 85 },
	{ u = 1500, v = 10250, r = 95, h = 60 },
	{ u = 1140, v = 10340, r = 85, h = 55 },
	-- (The hill the Lucky Strike Mine is dug into, its face toward the railway: shared/DesertSites.)
	{ name = "mine", u = 1600, v = 11440, r = 170, h = 62 },
	-- (Bone Ridge, the low red ridge behind the dig site: shared/DesertPlaces.)
	{ name = "bone", u = -1360, v = 11360, r = 75, h = 20 },
}
-- Level pads the places stand on (shared/DesertPlaces, DesertSites): flat at PAD_Y out to r, easing
-- back into the floor over ease.
Desert.PAD_Y = Desert.FLOOR_Y + 1
Desert.PADS = {
	dial = { u = 150, v = 11352, r = 44, ease = 40 },
	dig = { u = -1228, v = 11232, r = 34, ease = 40 },
	hq = { u = 572, v = 10110, r = 44, ease = 26 }, -- (Rally HQ by the first stage's start, shared/DesertHQ)
	gulch = { u = 720, v = 10560, r = 120, ease = 50 },
	church = { u = 640, v = 10440, r = 26, ease = 48, lift = 7 }, -- (up on a rise behind the town)
	mine = { u = 1405, v = 11388, r = 30, ease = 25 },
}
-- The Bonewhite Salt Flats east of town (-u): a dead-flat white pan, a stud under the floor.
Desert.SALT = { u = -960, v = 10490, ru = 490, rv = 290, y = 3 }
-- Rattlesnake Canyon in the west (+u): a winding slot cut into the floor, ramped in at each end
-- (the rally's second stage runs down it, step 3).
Desert.RATTLESNAKE = { { 1720, 10590 }, { 1380, 10790 }, { 1300, 11110 }, { 780, 11150 } }
Desert.CANYON_FLOOR = 34 -- its floor reaches this far each side of its middle
Desert.CANYON_WALL = 16 -- its walls' run, top to foot
Desert.CANYON_DEPTH = 42
Desert.CANYON_RAMP = 170 -- the ramps in at its ends, along it
-- The Dune Sea along the desert's far end: rolling crests of sand, steeper on their lee side.
Desert.DUNES_V = 11560

local MESA_MAX = 0
for _, m in Desert.MESAS do
	MESA_MAX = math.max(MESA_MAX, m.r * 1.12 + 80)
end

-- How tall the mesas stand at (u, v) (0 off them), and whether that's one of their sides.
function Desert.mesa(x: number, z: number, u: number, v: number): number
	local best = 0
	for _, m in Desert.MESAS do
		local du, dv = u - m.u, v - m.v
		if math.abs(du) < MESA_MAX and math.abs(dv) < MESA_MAX then
			local d = math.sqrt(du * du + dv * dv)
			local r = m.r * (1 + 0.24 * (fbm(x / 110, z / 110, 521, 3) - 0.5))
			if d < r + 80 then
				local k = smooth(r + 16, r - 8, d)
				-- (Ledges: the side climbs in steps, the strata.)
				k = 0.75 * k + 0.25 * math.floor(k * 4 + 0.5) / 4
				local top = m.h + 5 * (fbm(x / 40, z / 40, 522, 2) - 0.5)
				local scree = 12 * smooth(r + 80, r + 6, d) * (0.6 + 0.8 * fbm(x / 30, z / 30, 523, 2))
				best = math.max(best, top * k + scree * (1 - k))
			end
		end
	end
	return best
end

-- How far (u, v) is inside the salt pan's edge (1 in the middle, 0 at its edge, negative outside).
function Desert.salt(x: number, z: number, u: number, v: number): number
	local S = Desert.SALT
	local e = ((u - S.u) / S.ru) ^ 2 + ((v - S.v) / S.rv) ^ 2
	return 1 - math.sqrt(e) + 0.08 * (fbm(x / 140, z / 140, 524, 2) - 0.5)
end

-- Rattlesnake Canyon at (u, v): how far its middle is, and how deep it cuts there (ramped at the ends).
local CANYON_LEN = 0
do
	local c = Desert.RATTLESNAKE
	for i = 1, #c - 1 do
		CANYON_LEN += math.sqrt((c[i + 1][1] - c[i][1]) ^ 2 + (c[i + 1][2] - c[i][2]) ^ 2)
	end
end
Desert.CANYON_LEN = CANYON_LEN
function Desert.canyon(u: number, v: number): (number, number, number)
	local c = Desert.RATTLESNAKE
	local best, along, run = math.huge, 0, 0
	for i = 1, #c - 1 do
		local a, b = c[i], c[i + 1]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(du * du + dv * dv)
		local t = math.clamp(((u - a[1]) * du + (v - a[2]) * dv) / (len * len), 0, 1)
		local pu, pv = a[1] + du * t - u, a[2] + dv * t - v
		local d = math.sqrt(pu * pu + pv * pv)
		if d < best then
			best, along = d, run + t * len
		end
		run += len
	end
	local R = Desert.CANYON_RAMP
	local depth = Desert.CANYON_DEPTH * smooth(0, R, along) * smooth(CANYON_LEN, CANYON_LEN - R, along)
	return best, depth, along
end

-- The Coyote gorge across the middle of the desert: a narrow dry gorge, sheer and deep, open at its
-- ends into the floor. The Hoodoo Road crosses it on a bridge, the old railway on the Coyote
-- Trestle (shared/DesertSites).
Desert.COYOTE = { { 700, 10945 }, { 300, 10985 }, { 85, 11030 }, { -360, 11090 } }
Desert.GORGE_FLOOR = 20
Desert.GORGE_WALL = 9
Desert.GORGE_DEPTH = 46
Desert.GORGE_END = 130 -- it shallows out over this far at each end

local function along(c: { { number } }, u: number, v: number): (number, number, number)
	local best, at, run = math.huge, 0, 0
	for i = 1, #c - 1 do
		local a, b = c[i], c[i + 1]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(du * du + dv * dv)
		local t = math.clamp(((u - a[1]) * du + (v - a[2]) * dv) / (len * len), 0, 1)
		local pu, pv = a[1] + du * t - u, a[2] + dv * t - v
		local d = math.sqrt(pu * pu + pv * pv)
		if d < best then
			best, at = d, run + t * len
		end
		run += len
	end
	return best, at, run
end
Desert.alongLine = along

-- The gorge at (u, v): how far its middle is, how deep it cuts there.
function Desert.gorge(u: number, v: number): (number, number)
	local d, at, len = along(Desert.COYOTE, u, v)
	local E = Desert.GORGE_END
	return d, Desert.GORGE_DEPTH * smooth(0, E, at) * smooth(len, len - E, at)
end

-- The Dune Sea's sand at (u, v) over the floor (0 short of it).
function Desert.dune(x: number, z: number, u: number, v: number): number
	local w = smooth(Desert.DUNES_V - 60, Desert.DUNES_V + 220, v)
	if w <= 0 then
		return 0
	end
	local a = v / 170 + 1.1 * math.sin(u / 270 + v / 900) + 1.8 * fbm(x / 600, z / 600, 525, 2)
	local f = a - math.floor(a)
	-- (A long gentle windward back, a short steep lee face, the crest rounded.)
	local shape = if f < 0.72 then f / 0.72 else (1 - f) / 0.28
	shape = shape * shape * (3 - 2 * shape)
	-- (Crests rise and fall along their length, here and there broken into separate dunes.)
	local tall = smooth(0.25, 0.75, fbm(x / 240, z / 240, 526, 3))
	return w * (5 + 26 * tall) * shape
end

-- ---- The canyon rally's dirt track (desert step 3) -------------------------------------------------
-- One winding dirt track, run in three stages (shared/DesertRally): on from the Mesa Road's end by
-- Rally HQ, round Eagle Mesa and back between the Redrock Mesas (Mesa Sprint); on past Gulch City's
-- back, round a hairpin and down Rattlesnake Canyon (Rattlesnake Run); through the spires of Hoodoo
-- Valley and over the Dune Sea's crests to Bone Ridge (Hoodoo Havoc). The Championship runs the lot.
-- A Catmull-Rom curve through these (u, v) points (the first and last only steer it); its bed is the
-- ground under it, smoothed and held near it, with kickers (JUMPS) to fly off; packed brown dirt.
Desert.RALLY = {
	{ 470, 9945 }, { 548, 9996 }, { 650, 10052 }, { 770, 10010 }, { 870, 9900 }, { 940, 9760 }, { 1080, 9600 }, { 1340, 9530 }, { 1590, 9620 },
	{ 1710, 9860 }, { 1700, 10110 }, { 1640, 10320 }, { 1500, 10430 }, { 1340, 10340 }, { 1240, 10200 }, { 1070, 10200 }, { 960, 10290 },
	{ 1010, 10420 }, { 1150, 10470 }, { 1350, 10480 }, { 1520, 10480 }, { 1650, 10495 }, { 1706, 10504 }, { 1742, 10545 }, { 1706, 10587 },
	{ 1650, 10631 }, { 1500, 10719 }, { 1380, 10790 }, { 1340, 10950 }, { 1300, 11110 }, { 1040, 11130 }, { 780, 11150 }, { 690, 11195 }, { 630, 11265 }, { 530, 11305 },
	{ 400, 11330 }, { 300, 11420 }, { 190, 11470 }, { 80, 11450 }, { 0, 11380 }, { -80, 11440 }, { -160, 11540 }, { -300, 11650 }, { -480, 11610 },
	{ -700, 11720 }, { -950, 11790 }, { -1150, 11680 }, { -1210, 11490 }, { -1170, 11330 }, { -1160, 11290 },
}
Desert.TRACK_HALF = 12 -- the dirt's half width
Desert.TRACK_BED = 30 -- the ground eases from the bed back to its own shape out to here
Desert.TRACK_STEP = 8 -- a point every this far along
Desert.TRACK_HOLD = 7 -- the bed never strays further than this from the ground under it
-- The kickers, by where along the track (studs) their lip is: a ramp up over KICK_RUN to KICK_H,
-- then a short drop back to the bed. (Placed on straights, tests/desertrally.)
Desert.JUMPS = { 900, 1900, 3420, 3650, 6290, 7000 }
Desert.KICK_H = 7
Desert.KICK_RUN = 30
Desert.KICK_DROP = 12

-- Built the first time it's asked for: { u, v, y, s, tu, tv } every TRACK_STEP studs (y its bed's
-- top, s how far along, (tu, tv) its way), and its segments bucketed by cell for Desert.track.
type TrackPt = { number }
local trackPts: { TrackPt }? = nil
local trackLen = 0
local trackCells: { [number]: { number } } = {}
local building = false
local TCELL = 64
local function tkey(cu: number, cv: number): number
	return (cu + 200) * 8192 + (cv + 200)
end

local function kick(s: number): number
	local h = 0
	for _, lip in Desert.JUMPS do
		if s > lip - Desert.KICK_RUN and s < lip + Desert.KICK_DROP then
			if s <= lip then
				local t = (s - (lip - Desert.KICK_RUN)) / Desert.KICK_RUN
				h = math.max(h, Desert.KICK_H * t ^ 1.5)
			else
				h = math.max(h, Desert.KICK_H * (1 - smooth(lip, lip + Desert.KICK_DROP, s)))
			end
		end
	end
	return h
end
Desert.kick = kick

local function buildTrack(): { TrackPt }
	building = true
	local ctrl = Desert.RALLY
	local pts: { TrackPt } = {}
	for i = 2, #ctrl - 2 do
		local p0, p1, p2, p3 = ctrl[i - 1], ctrl[i], ctrl[i + 1], ctrl[i + 2]
		local seg = math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
		local n = math.max(1, math.ceil(seg / 2))
		for k = 0, (if i == #ctrl - 2 then n else n - 1) do
			local t = k / n
			local t2, t3 = t * t, t * t * t
			local function cr(a: number, b: number, c: number, d: number): number
				return 0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
			end
			table.insert(pts, { cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2]) })
		end
	end
	-- (Fine first, then a point every TRACK_STEP studs along it, so they're evenly spaced.)
	local even: { TrackPt } = { { pts[1][1], pts[1][2], 0, 0 } }
	local run, want = 0, Desert.TRACK_STEP
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local l = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		while run + l >= want do
			local f = (want - run) / l
			table.insert(even, { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, 0, want })
			want += Desert.TRACK_STEP
		end
		run += l
	end
	local last = pts[#pts]
	if even[#even][4] < run - 1 then
		table.insert(even, { last[1], last[2], 0, run })
	end
	trackLen = run
	-- The ground under it (without the track), its way, then the bed: smoothed, held near the ground.
	local raw = {}
	for i, p in even do
		local x, z = Desert.toWorld(p[1], p[2])
		raw[i] = Desert.sample(x, z).h
		local a, b = even[math.max(1, i - 1)], even[math.min(#even, i + 1)]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local l = math.sqrt(du * du + dv * dv)
		p[5], p[6] = du / l, dv / l
	end
	local function blur(src: { number }, w: number): { number }
		local out = {}
		for i = 1, #src do
			local sum, n = 0, 0
			for j = math.max(1, i - w), math.min(#src, i + w) do
				sum += src[j]
				n += 1
			end
			out[i] = sum / n
		end
		return out
	end
	local bed = blur(raw, 6)
	for i = 1, #bed do
		bed[i] = math.clamp(bed[i], raw[i] - Desert.TRACK_HOLD, raw[i] + Desert.TRACK_HOLD)
	end
	bed = blur(bed, 2)
	for i, p in even do
		p[3] = bed[i] + kick(p[4])
	end
	-- Bucketed: each segment in every cell it (and its bed's reach) touches.
	local reach = Desert.TRACK_BED + 4
	for i = 1, #even - 1 do
		local a, b = even[i], even[i + 1]
		local c0u, c1u = math.floor((math.min(a[1], b[1]) - reach) / TCELL), math.floor((math.max(a[1], b[1]) + reach) / TCELL)
		local c0v, c1v = math.floor((math.min(a[2], b[2]) - reach) / TCELL), math.floor((math.max(a[2], b[2]) + reach) / TCELL)
		for cu = c0u, c1u do
			for cv = c0v, c1v do
				local k = tkey(cu, cv)
				local list = trackCells[k]
				if not list then
					list = {}
					trackCells[k] = list
				end
				table.insert(list, i)
			end
		end
	end
	trackPts = even
	building = false
	return even
end

-- The track's points ({ u, v, y, s, tu, tv }, every TRACK_STEP studs) and its length.
function Desert.trackPoints(): ({ TrackPt }, number)
	local p = trackPts or buildTrack()
	return p, trackLen
end

-- The track at (u, v): how far its middle is (huge when nowhere near), its bed's top there, and how
-- far along it that is.
function Desert.track(u: number, v: number): (number, number, number)
	if building then
		return math.huge, 0, 0
	end
	local pts = trackPts or buildTrack()
	local list = trackCells[tkey(math.floor(u / TCELL), math.floor(v / TCELL))]
	if not list then
		return math.huge, 0, 0
	end
	local best, y, s = math.huge, 0, 0
	for _, i in list do
		local a, b = pts[i], pts[i + 1]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local l2 = du * du + dv * dv
		local t = math.clamp(((u - a[1]) * du + (v - a[2]) * dv) / l2, 0, 1)
		local pu, pv = a[1] + du * t - u, a[2] + dv * t - v
		local d = pu * pu + pv * pv
		if d < best then
			best, y, s = d, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
		end
	end
	return math.sqrt(best), y, s
end

-- The ground's height at (x, z) (Landscape.Sample's shape: road is how far the nearest road's
-- middle is; lake and yard don't apply).
function Desert.sample(x: number, z: number, whole: boolean?): { h: number, road: number, lake: number, yard: number? }
	local u, v = Desert.frame(x, z)
	-- The floor: a gentle roll.
	local floor = Desert.FLOOR_Y + 6 * (fbm(x / 260, z / 260, 503, 3) - 0.5) + 2 * (fbm(x / 60, z / 60, 504, 2) - 0.5)
	-- The landforms: the salt pan, the dunes, the mesas, the canyon.
	local sl = Desert.salt(x, z, u, v)
	if sl > -0.15 then
		floor = lerp(floor, Desert.SALT.y, smooth(-0.15, 0.04, sl))
	end
	floor += Desert.dune(x, z, u, v) + Desert.mesa(x, z, u, v)
	for _, pad in Desert.PADS do
		local du, dv = u - pad.u, v - pad.v
		if math.abs(du) < pad.r + pad.ease and math.abs(dv) < pad.r + pad.ease then
			floor = lerp(Desert.PAD_Y, floor, smooth(pad.r, pad.r + pad.ease, math.sqrt(du * du + dv * dv)))
		end
	end
	-- (A pad on a rise: lifted, its slopes easing down into the ground round it.)
	for _, pad in Desert.PADS do
		if pad.lift then
			local du, dv = u - pad.u, v - pad.v
			local dd = math.sqrt(du * du + dv * dv)
			if dd < pad.r + pad.ease then
				floor += pad.lift * smooth(pad.r + pad.ease, pad.r, dd)
			end
		end
	end
	local cd, cdepth = Desert.canyon(u, v)
	if cdepth > 0 and cd < Desert.CANYON_FLOOR + Desert.CANYON_WALL + 4 then
		local k = smooth(Desert.CANYON_FLOOR + Desert.CANYON_WALL, Desert.CANYON_FLOOR, cd)
		k = 0.8 * k + 0.2 * math.floor(k * 4 + 0.5) / 4
		floor = lerp(floor, Desert.FLOOR_Y - cdepth + 2 * (fbm(x / 50, z / 50, 527, 2) - 0.5), k)
	end
	-- Cactus Junction's pad, easing into it.
	local jd = Desert.junction(x, z)
	local J = Desert.JUNCTION
	if jd < J.ease then
		floor = lerp(J.y, floor, smooth(0, J.ease, jd))
	end
	-- The roads, levelled into it.
	local d, top, kind = Landscape.road(x, z)
	if top then
		local diff = math.abs(floor - top)
		floor = lerp(top, floor, smooth(BED, BED + math.min(40 + diff * 1.3, 260), d))
	end
	-- The rally's dirt track, its bed levelled through (after the canyon it runs down and the roads'
	-- embankments, which it never crosses: by the Gulch Road's end they'd lift the canyon's ramp).
	local td, ty = Desert.track(u, v)
	if td < Desert.TRACK_BED then
		floor = lerp(ty, floor, smooth(Desert.TRACK_HALF + 2, Desert.TRACK_BED, td))
	end
	-- The Coyote gorge, cut after the roads: under the Hoodoo Road's bridge it stays open.
	local gd, gdepth = Desert.gorge(u, v)
	if gdepth > 0 and gd < Desert.GORGE_FLOOR + Desert.GORGE_WALL + 4 then
		local k = smooth(Desert.GORGE_FLOOR + Desert.GORGE_WALL, Desert.GORGE_FLOOR, gd)
		k = 0.8 * k + 0.2 * math.floor(k * 5 + 0.5) / 5
		floor = lerp(floor, Desert.FLOOR_Y - gdepth + 1.5 * (fbm(x / 40, z / 40, 528, 2) - 0.5), k)
	end
	-- The cliffs round it, and the high ground behind them.
	local din = Desert.inward(x, z)
	local foot = Desert.CLIFF_RUN
	local lift = 0
	if din < foot + Desert.APRON then
		-- The scree: a bumpy apron rising to the cliff's foot.
		local scree = 24 * (1 - smooth(foot, foot + Desert.APRON, din)) * (0.6 + 0.8 * fbm(x / 70, z / 70, 505, 2))
		-- The cliff: sheer, with ledges (strata) in its face, its top a plateau of crags.
		local k = smooth(foot, 0, din) ^ 0.6
		k = 0.8 * k + 0.2 * math.floor(k * 5 + 0.5) / 5
		local cliff = (150 + 110 * fbm(x / 520, z / 520, 506, 3)) * k
		local crags = 150 * ridge(x / 430, z / 430, 507, 5) ^ 1.3 * smooth(-10, -260, din)
		lift = scree + cliff + crags
		-- Down at the high ground's far sides, to just over the far land.
		local back = backward(u, v)
		if back < 320 then
			local f = smooth(0, 300, back)
			lift = lerp(Desert.RIM_Y - floor, lift, f)
		end
	end
	-- (The Sundown Gap's canyon runs on through the high ground to the desert.)
	if kind == Landscape.SUNDOWN and lift > 0 then
		lift *= smooth(Landscape.SUNDOWN_CANYON - 12, Landscape.SUNDOWN_CANYON + 110, d)
	end
	local h = floor + lift
	-- At the world's edge, its ground there (the rim's, the canyon's): the two run on into each other.
	local p = past(x, z)
	if p < 200 then
		local R = Landscape.REACH
		h = lerp(Landscape.sample(math.min(x, R), math.min(z, R)).h, h, smooth(0, 200, p))
	end
	-- The Lucky Strike Mine's tunnel, cut into its hill behind the portal (shared/DesertSites).
	-- (whole: the hill as it is over the tunnel, uncut.)
	local cut = if whole then nil else Desert.mineCut()
	if cut then
		local du, dv = u - cut[1], v - cut[2]
		local along_, side = du * cut[3] + dv * cut[4], -du * cut[4] + dv * cut[3]
		if along_ > -2 and along_ < Desert.MINE_TUNNEL and math.abs(side) < 6.4 then
			h = math.min(h, Desert.PAD_Y)
		end
	end
	return { h = h, road = d, lake = 9, yard = nil }
end

-- Whether (x, z) is on Gulch City's old dirt street (the road through the ghost town's pad, its
-- ends ragged where the asphalt starts).
function Desert.dirtStreet(x: number, z: number): boolean
	local P = Desert.PADS.gulch
	local u, v = Desert.frame(x, z)
	local du, dv = u - P.u, v - P.v
	local r = P.r + 14 + 16 * (fbm(x / 30, z / 30, 529, 2) - 0.5)
	return du * du + dv * dv < r * r
end

-- The mine's portal: walking from its yard toward its hill, where the ground starts to climb ({ u,
-- v, du, dv }: the hill's face, the way in). Found once, the first time it's asked for.
Desert.MINE_TUNNEL = 18 -- how far the tunnel's cut runs in past the portal
Desert.MINE_ROOF = 12 -- the hill closes over it again this far over its floor (its timbers' roof is under that)
local mineCutAt: { number }? = nil
local findingCut = false
function Desert.mineCut(): { number }?
	if mineCutAt or findingCut then
		return mineCutAt
	end
	findingCut = true
	local P = Desert.PADS.mine
	local hill
	for _, m in Desert.MESAS do
		if m.name == "mine" then
			hill = m
		end
	end
	local du, dv = hill.u - P.u, hill.v - P.v
	local l = math.sqrt(du * du + dv * dv)
	du, dv = du / l, dv / l
	local d = 0
	while d < 200 do
		local x, z = Desert.toWorld(P.u + du * d, P.v + dv * d)
		if Desert.sample(x, z).h > Desert.PAD_Y + 2.5 then
			break
		end
		d += 1
	end
	mineCutAt = { P.u + du * d, P.v + dv * d, du, dv }
	findingCut = false
	return mineCutAt
end

-- What the ground's top at (x, z) is made of (s from Desert.sample, slope rise over run): the roads'
-- asphalt and verges, sand with patches of pale hardpan on the floor, red rock in the cliffs.
function Desert.material(x: number, z: number, s: { h: number, road: number }, slope: number, season: string?): string
	-- (Down in the gorge under the bridge: its own rock and sand, not the road's.)
	if s.h < Desert.FLOOR_Y - 4 and s.road < Landscape.SHOULDER then
		return if slope > 0.4 then Landscape.redRock(x, s.h, z, slope) else "Sand"
	end
	-- (Through Gulch City the road is the ghost town's old dirt street: packed ochre dirt, no
	-- asphalt or paint, Studio 2026-12-26.)
	if s.road < Landscape.SHOULDER + 2 and Desert.dirtStreet(x, z) then
		return "Limestone"
	end
	if s.road < Landscape.ROAD_HALF then
		return "Asphalt"
	end
	if s.road < Landscape.SHOULDER then
		-- (A pale gravel verge: the farms' Pavement drew as herringbone brick out here, Studio.)
		return "Limestone"
	end
	local u, v = Desert.frame(x, z)
	-- (The rally's track: packed brown dirt, its edges ragged into the sand.)
	if Desert.track(u, v) < Desert.TRACK_HALF + 3 * (fbm(x / 14, z / 14, 531, 2) - 0.5) then
		return "Mud"
	end
	-- (The dunes are sand all over, steep lee faces too; the pan is salt to its edge.)
	if Desert.dune(x, z, u, v) > 1 and Desert.inward(x, z) > Desert.CLIFF_RUN + Desert.APRON then
		return "Sand"
	end
	if Desert.salt(x, z, u, v) > 0.02 then
		return "Salt"
	end
	if slope > 0.4 or s.h > Desert.FLOOR_Y + 30 then
		return Landscape.redRock(x, s.h, z, slope)
	end
	-- (Hardpan: cracked pale earth in broad patches, never right by the road.)
	if fbm(x / 180, z / 180, 508, 3) > 0.6 and s.road > Landscape.SHOULDER + 12 then
		return "Limestone"
	end
	return "Sand"
end

-- Where players can be: in the canyon past the world's edge, or in the open desert (inside the
-- cliffs' wall).
function Desert.reachable(x: number, z: number): boolean
	if past(x, z) <= 0 or not Desert.inside(x, z) then
		return false
	end
	local d, _, kind = Landscape.road(x, z)
	if kind == Landscape.SUNDOWN and d < Landscape.SUNDOWN_CANYON then
		return true
	end
	return Desert.inward(x, z) > Desert.WALL_IN
end

-- Well under the desert's ground (fell through, or the Terrain hasn't streamed in yet): true, with
-- where to stand (the ground's height, here).
function Desert.fallen(x: number, y: number, z: number): (boolean, number?)
	if y < -400 or not Desert.reachable(x, z) then
		return false, nil
	end
	local g = Desert.sample(x, z).h
	if y < g - 8 then
		return true, g
	end
	return false, nil
end

-- The invisible walls, as segments { x0, z0, x1, z1 }: round the open desert at the cliffs' foot
-- (open where the canyon comes in), and along the canyon's sides back to the rim's own wall
-- (shared/Landscape.sundownWalls).
function Desert.walls(): { { number } }
	local out: { { number } } = {}
	local L = Desert.WALL_IN
	local R = Desert.ROUND
	local vc = (Desert.V_TOP + Desert.V_END) / 2
	local hu, hv = Desert.U_HALF - R, (Desert.V_END - Desert.V_TOP) / 2 - R
	-- Round the oblong's outline (straights and quarter rounds), stepping in to the wall's line.
	local pts: { { number } } = {}
	local SEG = 30
	local function at(u: number, v: number, nu: number, nv: number)
		-- (nu, nv: outward.) The point inward from it where Desert.inward is L.
		local x, z = Desert.toWorld(u, v)
		local inset = L
		for _ = 1, 3 do
			local wx, wz = Desert.toWorld(u - nu * inset, v - nv * inset)
			inset = L - wander(wx, wz)
			x, z = wx, wz
		end
		table.insert(pts, { x, z })
	end
	local corners = { { hu, hv }, { -hu, hv }, { -hu, -hv }, { hu, -hv } }
	for side = 0, 3 do
		local ang = side * math.pi / 2
		local nu, nv = math.cos(ang), math.sin(ang)
		local tu, tv = -nv, nu
		local span = if side % 2 == 0 then hv else hu
		local t = -span
		local cu = if side % 2 == 0 then (hu + R) * nu else 0
		local cv = if side % 2 == 1 then (hv + R) * nv else 0
		while t < span do
			at(cu + tu * t, vc + cv + tv * t, nu, nv)
			t += SEG
		end
		local c = corners[side + 1]
		local steps = math.ceil(R * math.pi / 2 / SEG)
		for q = 0, steps - 1 do
			local a = ang + (math.pi / 2) * q / steps
			local ou, ov = math.cos(a), math.sin(a)
			at(c[1] + ou * R, vc + c[2] + ov * R, ou, ov)
		end
	end
	table.insert(pts, pts[1])
	-- (Open across the canyon's floor, where it comes in: its own walls carry on from there.)
	local function open(x: number, z: number): boolean
		local d, _, kind = Landscape.road(x, z)
		return kind == Landscape.SUNDOWN and d < Landscape.SUNDOWN_CANYON
	end
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local near, _, kind = Landscape.road(a[1], a[2])
		if kind ~= Landscape.SUNDOWN or near > SEG * 3 then
			table.insert(out, { a[1], a[2], b[1], b[2] })
			continue
		end
		-- Near it: in short steps, leaving out those over the canyon's floor.
		local dx, dz = b[1] - a[1], b[2] - a[2]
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
	-- The canyon's sides, from the rim's wall to the desert's.
	for _, w in Landscape.sundownWalls(Desert.V_TOP + L + 40) do
		table.insert(out, w)
	end
	return out
end

return Desert
