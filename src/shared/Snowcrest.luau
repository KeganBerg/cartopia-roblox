--!strict
--!native
-- Snowcrest Peaks (2026-12-26, Kegan: a snowy mountain resort with ice racing, a ski lift and a
-- lodge with its own secret): a high snowy valley past the world's +x/-z corner, behind the northern
-- peaks, reached by Whitepine Pass (shared/Landscape.WHITEPINE_ROAD) from the Farm Loop's corner
-- through a gorge in the rim. The Sundown Badlands lie past the +x/+z corner, Meridian City past
-- the -x/-z one.
--
-- Its frame: v out along the diagonal from the world's middle, u across it (toward +x/+z), so the
-- world's corner is at (0, CORNER_V):
--   v = (x - z) / sqrt 2,  u = (x + z) / sqrt 2.
-- The valley is a rounded oblong (|u| < U_HALF, V_TOP < v < V_END) ringed by steep snowy mountains;
-- behind them their peaks, falling away at their far sides (OUT past the valley's outline) to where
-- the far land carries on, pressed down under it all (tools/models). Toward the world's corner the
-- mountains run on up to the world's edge and meet the rim there, cut only by the pass's gorge. An
-- invisible wall stands on the mountains' lower slopes and along the gorge's sides (Snowcrest.walls).
--
-- In the valley: the lower valley by the gorge's mouth, where the pass climbs in hairpins; Alpenglow
-- Village on its level pad above them (shared/SnowTown); Lake Glassmere, frozen hard; Mount Halvard
-- rising at the back; foothills between.
--
-- Plain arithmetic, so the tests and preview tools can use it:
--   Snowcrest.inside(x, z)      the Terrain's ground here is this module's (server/Landscape)
--   Snowcrest.sample(x, z)      the ground's height (and facts for its material)
--   Snowcrest.material(...)     what the ground's top is made of
--   Snowcrest.reachable(x, z)   where players can be (the gorge past the world's edge, the valley)
--   Snowcrest.fallen(x, y, z)   for client/LandCatch: well under the valley's ground
--   Snowcrest.walls()           the invisible walls, as segments (server/Landscape builds them)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local SnowRuns = shared("SnowRuns")
local SnowTrack = shared("SnowTrack")
local SnowLeap = shared("SnowLeap")
local Ice = shared("Ice")

local Snow = {}

local R2 = math.sqrt(0.5)
Snow.CORNER_V = Landscape.REACH / R2 -- the world's corner, out along the diagonal
Snow.U_HALF = 1900 -- the valley reaches this far each side of the diagonal
Snow.V_TOP = 9150 -- ... from here (the gorge's mouth)
Snow.V_END = 11750 -- ... to here
Snow.ROUND = 700 -- its corners are rounded this much
Snow.OUT = 900 -- the mountains reach this far past the valley's outline before falling to the far land
Snow.FLOOR_Y = Landscape.SNOW_Y -- the valley's level by the village
Snow.MOUTH_Y = 40 -- ... and down by the gorge's mouth, the lower valley
Snow.RIM_Y = -22 -- the ground at the mountains' far side, just over the far land pressed under it
Snow.FOOT = 150 -- the mountains' foot, in from the outline (their slopes start here)
Snow.WALL_IN = 110 -- the invisible wall stands this far in from the outline, on their lower slope
-- Alpenglow Village's level pad (shared/SnowTown dresses it), the pass's crossroads at its corner.
Snow.VILLAGE = { u = -60, v = 10040, hu = 300, hv = 250, y = Landscape.SNOW_Y, ease = 80 }
-- Lake Glassmere, frozen: a flat sheet of ice (ice races, step 4), its shore easing up to the floor.
Snow.LAKE = { u = 1000, v = 9700, ru = 470, rv = 290, y = Landscape.SNOW_LAKE_Y, shore = 0.22 }
-- The level pads the resort's other places stand on (shared/SnowPlaces dresses them): half sizes hu
-- by hv, their edges eased into the ground over `ease` studs.
Snow.PADS = {
	lodge = { u = -460, v = 10880, hu = 135, hv = 105, y = 150, ease = 80 },
	steamvale = { u = -1235, v = 9775, hu = 115, hv = 95, y = 94, ease = 60 },
	hut = { u = 1490, v = 10810, hu = 34, hv = 30, y = 219, ease = 50 },
	oldline = { u = -1155, v = 11082, hu = 34, hv = 30, y = 229, ease = 100 },
	glassmere = { u = 900, v = 10014, hu = 38, hv = 32, y = 69, ease = 45 },
	depot = { u = 470, v = 10010, hu = 72, hv = 48, y = Landscape.SNOW_Y, ease = 60 },
	-- Eagle Leap's car lift, beside its run-out (shared/SnowLeapSite).
	leap = { u = -1122, v = 10219, hu = 16, hv = 22, y = 84.5, ease = 20 },
	-- The chairlift's top (Edelweiss Glide starts there) and the gondola's, on Mount Halvard's.
	halfway = { u = 372, v = 10884, hu = 62, hv = 40, y = 286, ease = 26 },
	summit = { u = 682, v = 11150, hu = 70, hv = 32, y = 738, ease = 26 },
} :: { [string]: { [string]: number } }
-- The marked trails up to the places no road reaches, gentle enough to walk or drive
-- (shared/SnowPlaces stands their flagged poles): { u, v } points.
Snow.TRAILS = {
	hut = { { 850, 9982 }, { 785, 10045 }, { 765, 10090 }, { 850, 10148 }, { 1000, 10157 }, { 1180, 10172 }, { 1270, 10242 }, { 1405, 10335 }, { 1470, 10412 }, { 1505, 10478 }, { 1515, 10570 }, { 1515, 10690 }, { 1492, 10772 } },
	oldline = { { -604, 10890 }, { -715, 10920 }, { -830, 10876 }, { -925, 10889 }, { -1040, 10970 }, { -1120, 11035 } },
	leap = { { -1059, 9788 }, { -1068, 9830 }, { -1090, 9920 }, { -1112, 10030 }, { -1124, 10110 }, { -1124, 10184 } },
} :: { [string]: { { number } } }
-- The broken cable car's line down from its station (shared/SnowPlaces' pylons and cable).
Snow.OLD_LINE = { u = -1155, v0 = 10660, v1 = 11082 }
-- The two lifts' lines, bottom wheel to top wheel (shared/SnowLifts): { u, v } each.
Snow.LIFTS = {
	chair = { { -40, 10215 }, { 395, 10866 } },
	gondola = { { 100, 10215 }, { 640, 11150 } },
} :: { [string]: { { number } } }
-- Mount Halvard at the back of the valley (the gondola's summit, step 3).
Snow.HALVARD = { u = 700, v = 11230, r = 700, h = 620 }
-- Its Terrain colours (the Glacier's blue ice and the lake's: server/Landscape sets them).
Snow.COLOURS = { Ice = "#8fc8e8", Glacier = "#b9e1f5" }
-- The box the Terrain is written over: past the world's edge only (Snowcrest.inside).
Snow.BOX = {
	u0 = -Snow.U_HALF - Snow.OUT,
	u1 = Snow.U_HALF + Snow.OUT,
	v0 = Snow.CORNER_V - Snow.U_HALF - Snow.OUT,
	v1 = Snow.V_END + Snow.OUT,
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
Snow.fbm = fbm

-- Sharp ridges (the peaks' aretes), 0..1.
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
function Snow.frame(x: number, z: number): (number, number)
	return (x + z) * R2, (x - z) * R2
end
function Snow.toWorld(u: number, v: number): (number, number)
	return (v + u) * R2, (u - v) * R2
end
-- The yaw of a frame whose +z points along (du, dv) in the resort's frame.
function Snow.yawOf(du: number, dv: number): number
	-- (+u is the world's (1, 1) diagonal, +v its (1, -1).)
	local dx, dz = (du + dv) * R2, (du - dv) * R2
	return math.atan2(dx, dz)
end

-- How far (u, v) is inside a rounded oblong (negative outside).
local function oblong(u: number, v: number, v0: number, v1: number): number
	local R = Snow.ROUND
	local qu = math.abs(u) - (Snow.U_HALF - R)
	local qv = math.abs(v - (v0 + v1) / 2) - ((v1 - v0) / 2 - R)
	local ou, ov = math.max(qu, 0), math.max(qv, 0)
	return -(math.sqrt(ou * ou + ov * ov) + math.min(math.max(qu, qv), 0) - R)
end

-- How the mountains' foot wanders in and out (spurs and bays), studs.
local function wander(x: number, z: number): number
	return 90 * (fbm(x / 600, z / 600, 601, 3) - 0.5) + 30 * (fbm(x / 150, z / 150, 602, 2) - 0.5)
end
Snow.wander = wander

-- How far (x, z) is inside the valley's outline (negative outside: in the mountains).
function Snow.inward(x: number, z: number): number
	local u, v = Snow.frame(x, z)
	return oblong(u, v, Snow.V_TOP, Snow.V_END) + wander(x, z)
end

-- How far (x, z) is inside the mountains' far sides (the outline, OUT further out, and carried on
-- toward the world, so beside the world's edge they never fall away).
local function backward(u: number, v: number): number
	return oblong(u, v, Snow.CORNER_V - 3000, Snow.V_END) + Snow.OUT
end

-- Whether (x, z) is past the world's edge by its +x/-z corner.
local function past(x: number, z: number): number
	return math.max(x, -z) - Landscape.REACH
end

function Snow.inside(x: number, z: number): boolean
	if past(x, z) <= 0 then
		return false
	end
	local u, v = Snow.frame(x, z)
	local B = Snow.BOX
	return u > B.u0 and u < B.u1 and v < B.v1 and v > B.v0
end

-- Within margin of the resort's box, past the world's edge (server/Landscape's sampling reaches a
-- little over).
function Snow.near(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	if past(x, z) <= -m then
		return false
	end
	local u, v = Snow.frame(x, z)
	local B = Snow.BOX
	return u > B.u0 - m and u < B.u1 + m and v < B.v1 + m and v > B.v0 - m
end

-- How far (x, z) is outside Alpenglow Village's pad (0 inside).
function Snow.village(x: number, z: number): number
	local u, v = Snow.frame(x, z)
	local P = Snow.VILLAGE
	local du = math.max(0, math.abs(u - P.u) - P.hu)
	local dv = math.max(0, math.abs(v - P.v) - P.hv)
	return math.sqrt(du * du + dv * dv)
end

-- How far into Lake Glassmere (u, v) is: 1 at its middle, 0 at the ice's edge, negative outside.
function Snow.lake(x: number, z: number, u: number, v: number): number
	local L = Snow.LAKE
	local e = ((u - L.u) / L.ru) ^ 2 + ((v - L.v) / L.rv) ^ 2
	return 1 - math.sqrt(e) + 0.05 * (fbm(x / 160, z / 160, 603, 2) - 0.5)
end

-- How tall Mount Halvard stands over the floor at (u, v).
function Snow.halvard(x: number, z: number, u: number, v: number): number
	local H = Snow.HALVARD
	local du, dv = u - H.u, v - H.v
	local d = math.sqrt(du * du + dv * dv)
	local r = H.r * (1 + 0.18 * (fbm(x / 260, z / 260, 604, 2) - 0.5))
	if d >= r then
		return 0
	end
	local k = 1 - d / r
	-- (A broad skirt, steepening to a sharp summit, aretes down its flanks.)
	local body = H.h * k ^ 1.55
	local aretes = 60 * ridge(x / 300, z / 300, 605, 4) * smooth(0.05, 0.5, k) * (1 - smooth(0.8, 1, k))
	-- (The horn over the summit station: broken ridges climbing to an uneven crest.)
	local horn = 0
	if k > 0.7 then
		horn = 150 * smooth(0.7, 1.02, k) * (0.25 + 0.95 * ridge(x / 150, z / 150, 615, 4))
	end
	return body + aretes + horn
end

-- The valley's floor at (x, z) before the roads level it: the lower valley by the gorge's mouth
-- rising to the village's level, gentle rolls, the foothills toward the back, Mount Halvard, the
-- frozen lake, the village's pad.
function Snow.floor(x: number, z: number, u: number, v: number): number
	local base = lerp(Snow.MOUTH_Y, Snow.FLOOR_Y, smooth(Snow.V_TOP - 60, 9820, v))
	local floor = base + 16 * (fbm(x / 520, z / 520, 606, 3) - 0.5) + 2 * (fbm(x / 60, z / 60, 607, 2) - 0.5)
	-- The foothills: long rises toward the mountains at the back and sides, knolls between.
	local hills = smooth(10150, 11300, v) * (70 + 110 * fbm(x / 420, z / 420, 608, 2))
	hills += smooth(800, 1650, math.abs(u)) * smooth(9400, 10100, v) * (30 + 70 * fbm(x / 380, z / 380, 609, 2))
	hills += 46 * smooth(0.45, 0.85, fbm(x / 340, z / 340, 614, 2)) * smooth(9500, 9900, v)
	floor += hills + Snow.halvard(x, z, u, v)
	-- Lake Glassmere: dead flat ice, its shore easing up to the floor.
	local lk = Snow.lake(x, z, u, v)
	local L = Snow.LAKE
	if lk > -L.shore then
		floor = lerp(floor, L.y, smooth(-L.shore, 0.01, lk))
	end
	-- The ski runs, groomed into the mountain (the pads below stand over their ends).
	local rd, rh = SnowRuns.near(u, v)
	if rd then
		floor = lerp(rh, floor, smooth(0, math.min(SnowRuns.EASE, 34 + math.abs(rh - floor) * 0.9), rd))
	end
	-- The Glacier Rally's track, its bed levelled through.
	local td, ty = SnowTrack.near(u, v)
	if td < SnowTrack.REACH then
		floor = lerp(ty, floor, smooth(SnowTrack.HALF + 2, SnowTrack.edge(ty - floor), td))
	end
	-- Eagle Leap, its in-run, landing hill and run-out.
	local ed, ey = SnowLeap.near(u, v)
	if ed then
		floor = lerp(ey, floor, smooth(1, SnowLeap.edge(ey - floor), ed))
	end
	-- Alpenglow Village's pad.
	local vd = Snow.village(x, z)
	local P = Snow.VILLAGE
	if vd < P.ease then
		floor = lerp(P.y, floor, smooth(0, P.ease, vd))
	end
	-- The other places' pads.
	for _, q in Snow.PADS do
		local du = math.abs(u - q.u) - q.hu
		local dv = math.abs(v - q.v) - q.hv
		if du < q.ease and dv < q.ease then
			local d = math.sqrt(math.max(0, du) ^ 2 + math.max(0, dv) ^ 2)
			floor = lerp(q.y, floor, smooth(0, q.ease, d))
		end
	end
	return floor
end

SnowTrack.ground = function(u: number, v: number): number
	local x, z = Snow.toWorld(u, v)
	return Snow.sample(x, z).h
end

-- Where a car's tyres are at (x, z): 1 a road or snow's own grip, less on Lake Glassmere's ice and on
-- the Glacier Rally's track (shared/Ice).
function Snow.grip(x: number, z: number): number
	if not Snow.inside(x, z) then
		return 1
	end
	local u, v = Snow.frame(x, z)
	if Snow.lake(x, z, u, v) > 0.012 then
		return Ice.ICE
	end
	return if SnowTrack.near(u, v) < SnowTrack.HALF then Ice.TRACK else 1
end

-- The ground's height at (x, z) (Landscape.Sample's shape: road is how far the nearest road's
-- middle is; lake and yard don't apply).
function Snow.sample(x: number, z: number): { h: number, road: number, lake: number, yard: number? }
	local u, v = Snow.frame(x, z)
	local floor = Snow.floor(x, z, u, v)
	-- The roads, levelled into it.
	local d, top, kind = Landscape.road(x, z)
	if top then
		local diff = math.abs(floor - top)
		floor = lerp(top, floor, smooth(BED, BED + math.min(40 + diff * 1.3, 260), d))
	end
	-- The mountains round it.
	local din = Snow.inward(x, z)
	local foot = Snow.FOOT
	local lift = 0
	if din < foot then
		-- Their slopes: steepening up from the foot (a few ledges of rock), the peaks over them.
		local t = smooth(foot, -460, din)
		local k = t ^ 1.3
		k = 0.88 * k + 0.12 * math.floor(k * 6 + 0.5) / 6
		local slope = (560 + 260 * fbm(x / 700, z / 700, 610, 3)) * k
		local peaks = 520 * ridge(x / 560, z / 560, 611, 5) ^ 1.1 * smooth(0, -520, din)
		lift = slope + peaks
		-- Down at the mountains' far sides, to just over the far land.
		local back = backward(u, v)
		if back < 760 then
			lift = lerp(Snow.RIM_Y - floor, lift, smooth(0, 740, back) ^ 0.8)
		end
	end
	-- (Whitepine Pass's gorge runs on through the mountains to the valley.)
	if kind == Landscape.WHITEPINE and lift > 0 then
		lift *= smooth(Landscape.WHITEPINE_GORGE - 12, Landscape.WHITEPINE_GORGE + 110, d)
	end
	local h = floor + lift
	-- At the world's edge, its ground there (the rim's, the gorge's): the two run on into each other.
	local p = past(x, z)
	if p < 200 then
		local R = Landscape.REACH
		h = lerp(Landscape.sample(math.min(x, R), math.max(z, -R)).h, h, smooth(0, 200, p))
	end
	return { h = h, road = d, lake = 9, yard = nil }
end

-- What the ground's top at (x, z) is made of (s from Snowcrest.sample, slope rise over run): the
-- roads' asphalt and their ploughed verges, the lake's ice, bare rock in bands on the sheer faces,
-- snow everywhere else, whatever the season.
function Snow.material(x: number, z: number, s: { h: number, road: number }, slope: number, _season: string?): string
	if s.road < Landscape.ROAD_HALF then
		return "Asphalt"
	end
	-- (Its verges are ploughed snow, not the farm roads' pale paving: Studio 2026-12-26.)
	local u, v = Snow.frame(x, z)
	if Snow.lake(x, z, u, v) > 0.012 and math.abs(s.h - Snow.LAKE.y) < 0.6 then
		return "Ice"
	end
	-- (The Glacier Rally's track: hard blue ice, its edges ragged into the snow.)
	if SnowTrack.near(u, v) < SnowTrack.HALF + 3 * (fbm(x / 14, z / 14, 617, 2) - 0.5) then
		return "Glacier"
	end
	if slope > 1.05 then
		-- (Mount Halvard keeps its snow in streaks down all but its sheerest rock.)
		if slope < 2.4 and s.h > 200 and fbm(x / 26, z / 26 + s.h / 90, 616, 3) > 0.42 + slope * 0.05 and Snow.halvard(x, z, u, v) > 40 then
			return "Snow"
		end
		-- Bands of slate in the rock, a little wavy.
		local band = math.floor((s.h + 14 * fbm(x / 120, z / 120, 612, 2)) / 24) % 3
		return if band == 0 then "Slate" else "Rock"
	end
	if slope > 0.8 and fbm(x / 50, z / 50, 613, 2) > 0.6 then
		return "Rock"
	end
	return "Snow"
end

-- Where players can be: in the gorge past the world's edge, or in the valley (inside the mountains'
-- wall).
function Snow.reachable(x: number, z: number): boolean
	if past(x, z) <= 0 or not Snow.inside(x, z) then
		return false
	end
	local d, _, kind = Landscape.road(x, z)
	if kind == Landscape.WHITEPINE and d < Landscape.WHITEPINE_GORGE then
		return true
	end
	return Snow.inward(x, z) > Snow.WALL_IN
end

-- Well under the valley's ground (fell through, or the Terrain hasn't streamed in yet): true, with
-- where to stand (the ground's height, here).
function Snow.fallen(x: number, y: number, z: number): (boolean, number?)
	if y < -400 or not Snow.reachable(x, z) then
		return false, nil
	end
	local g = Snow.sample(x, z).h
	if y < g - 8 then
		return true, g
	end
	return false, nil
end

-- The invisible walls, as segments { x0, z0, x1, z1 }: round the valley on the mountains' lower
-- slopes (open where the gorge comes in), and along the gorge's sides back to the rim's own wall
-- (shared/Landscape.whitepineWalls).
function Snow.walls(): { { number } }
	local out: { { number } } = {}
	local L = Snow.WALL_IN
	local R = Snow.ROUND
	local vc = (Snow.V_TOP + Snow.V_END) / 2
	local hu, hv = Snow.U_HALF - R, (Snow.V_END - Snow.V_TOP) / 2 - R
	-- Round the oblong's outline (straights and quarter rounds), stepping in to the wall's line.
	local pts: { { number } } = {}
	local SEG = 30
	local function at(u: number, v: number, nu: number, nv: number)
		-- (nu, nv: outward.) The point inward from it where Snowcrest.inward is L.
		local x, z = Snow.toWorld(u, v)
		local inset = L
		for _ = 1, 3 do
			local wx, wz = Snow.toWorld(u - nu * inset, v - nv * inset)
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
	-- (Open across the gorge's floor, where it comes in: its own walls carry on from there.)
	local function open(x: number, z: number): boolean
		local d, _, kind = Landscape.road(x, z)
		return kind == Landscape.WHITEPINE and d < Landscape.WHITEPINE_GORGE
	end
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local near, _, kind = Landscape.road(a[1], a[2])
		if kind ~= Landscape.WHITEPINE or near > SEG * 3 then
			table.insert(out, { a[1], a[2], b[1], b[2] })
			continue
		end
		-- Near it: in short steps, leaving out those over the gorge's floor.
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
	-- The gorge's sides, from the rim's wall to the valley's.
	for _, w in Landscape.whitepineWalls(Snow.V_TOP + L + 80) do
		table.insert(out, w)
	end
	return out
end

return Snow
