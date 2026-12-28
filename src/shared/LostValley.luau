--!strict
--!native
-- The Lost Valley (2026-12-27, Kegan: a lost jungle temple with traps, moving walls and a puzzle in
-- every room): a warm green bowl hidden behind the cliffs of the world's -x/+z corner, the one corner
-- with nothing marked in it. The way in is the Vine Gate, a curtain of vines at the cliffs' foot off
-- the Farm Loop's south-west bend: the vines part, and a mossy tunnel winds through the rock to a
-- ledge high over the valley. No sign, pin or road leads to it.
--
-- Everything here is in the world's own (x, z). In the valley: the track down from the ledge to
-- Pilar's Camp; the river's gorge from the Twin Falls round to the hole in the far wall it pours
-- into; the giant fallen tree over it; the Temple of the Stone Serpent on its level plaza, its front
-- toward the camp; the pebble beach down in the gorge; the landing glade. A ring of cliffs stands
-- round it all, joining the world's own rim on the corner's side.
--
-- Plain arithmetic, so the tests and preview tools can use it:
--   Valley.OPEN                 whether it's in the game at all (see below)
--   Valley.near(x, z, margin)   the valley or its ring of cliffs is here
--   Valley.sample(x, z)         the ground's height (and facts for its material)
--   Valley.bore(x, z)           in the tunnel's columns: its floor and its roof
--   Valley.water(x, z, h)       the river's level where it covers ground h high
--   Valley.material(...)        what the ground's top is made of
--   Valley.reachable(x, z)      where players can be (the tunnel, the valley inside its wall)
--   Valley.fallen(x, y, z)      for client/LandCatch: well under the ground
--   Valley.walls()              the invisible walls, as segments (server/Landscape builds them)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local fbm: (number, number, number, number) -> number = Landscape.fbm

local Valley = {}

type P2 = { number }

-- Closed until the whole temple is finished (Kegan's rule: nothing half-baked): while false the
-- cliffs stand as they always have, and nothing of the valley is built, named or hinted at.
Valley.OPEN = true

Valley.X, Valley.Z = -6720, 6730 -- its middle
Valley.R = 730 -- the cliffs' foot is about this far from it
Valley.FLOOR_Y = 44
Valley.LEDGE_Y = 104 -- the first-look ledge, over the treetops
Valley.GATE_Y = 52 -- the terrace at the cliffs' foot where the Vine Gate is
Valley.RIVER_Y = 10 -- the water's top, down in its gorge
Valley.BED_Y = -4
Valley.OUT = 570 -- the ring of cliffs reaches this far out from their foot
Valley.WALL_IN = 14 -- the invisible wall stands this far in from the cliffs' foot
-- The valley's own colours for the Terrain's materials while you're in it (client/LostValley draws them
-- on, tools/landfar bakes them into the far copy): green and warm whatever the season outside.
Valley.GROUND = { Grass = "#64a83c", LeafyGrass = "#4b8f33", Sand = "#cdbd95", Ground = "#7d5f41", Rock = "#847d6e", Mud = "#56603c" }
Valley.WATER = { color = "#1c9a86", transparency = 0.4, reflectance = 0.35 }
Valley.BACK_Y = -22 -- the ground past the ring, just over the far land

-- The temple: its middle, half its foot's width, half its plaza's, and the way it faces (yaw: its own
-- +v runs out of the front door, toward the camp).
Valley.TEMPLE = { x = -6840, z = 6790, half = 160, plaza = 222, yaw = math.atan2(1, -1) }
Valley.CAMP = { x = -6258, z = 6662, r = 84 }
Valley.GLADE = { x = -6435, z = 7110, r = 88 }
Valley.LEDGE = { x = -6160, z = 6170, r = 46 }
Valley.BEACH = { x = -6538, z = 6716, rx = 26, rz = 40 }
Valley.MOUTH = { x = -6574, z = 6902, y = 22 } -- the stone serpent's mouth, in the gorge's side
Valley.POOL = { x = -7196, z = 6226, r = 74 } -- under the Twin Falls
Valley.SPRINGS = { x = -6100, z = 6925, r = 62, y = 58 }
Valley.RUINS = { x = -7214, z = 6706, r = 78, y = 50 }

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- ---- Lines: the river, the track, the paths, the tunnel ------------------------------------------

export type Line = { x: { number }, z: { number }, s: { number }, len: number, x0: number, x1: number, z0: number, z1: number }

-- A smooth line through points (Catmull-Rom), as points about every `step` studs.
local function line(pts: { P2 }, step: number): Line
	local xs: { number }, zs: { number }, ss: { number } = {}, {}, {}
	local n = #pts
	local total = 0
	local function add(x: number, z: number)
		local k = #xs
		if k > 0 then
			total += math.sqrt((x - xs[k]) ^ 2 + (z - zs[k]) ^ 2)
		end
		table.insert(xs, x)
		table.insert(zs, z)
		table.insert(ss, total)
	end
	for i = 1, n - 1 do
		local a, b, c, d = pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)]
		local cuts = math.max(2, math.ceil(math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2) / step))
		for k = 0, cuts - 1 do
			local t = k / cuts
			local function f(q: number): number
				local pa, pb, pc, pd = a[q], b[q], c[q], d[q]
				return 0.5 * (2 * pb + (pc - pa) * t + (2 * pa - 5 * pb + 4 * pc - pd) * t * t + (3 * pb - pa - 3 * pc + pd) * t * t * t)
			end
			add(f(1), f(2))
		end
	end
	add(pts[n][1], pts[n][2])
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for k = 1, #xs do
		x0, x1, z0, z1 = math.min(x0, xs[k]), math.max(x1, xs[k]), math.min(z0, zs[k]), math.max(z1, zs[k])
	end
	return { x = xs, z = zs, s = ss, len = total, x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
end

-- How far (x, z) is from a line, how far along it the nearest point is, and which side it's on (+1
-- to the right going along it, seen from above with +x right and +z down). Past `reach`: math.huge.
local function off(l: Line, x: number, z: number, reach: number): (number, number, number)
	if x < l.x0 - reach or x > l.x1 + reach or z < l.z0 - reach or z > l.z1 + reach then
		return math.huge, 0, 1
	end
	local best, along, side = math.huge, 0, 1
	local X, Z, S = l.x, l.z, l.s
	for k = 1, #X - 1 do
		local ax, az = X[k], Z[k]
		local dx, dz = X[k + 1] - ax, Z[k + 1] - az
		local len2 = dx * dx + dz * dz
		local t = math.clamp(((x - ax) * dx + (z - az) * dz) / len2, 0, 1)
		local ox, oz = x - ax - dx * t, z - az - dz * t
		local d2 = ox * ox + oz * oz
		if d2 < best then
			best, along = d2, S[k] + (S[k + 1] - S[k]) * t
			side = if dx * oz - dz * ox >= 0 then 1 else -1
		end
	end
	return math.sqrt(best), along, side
end
Valley.off, Valley.line = off, line

-- The point s along a line, and the unit way it runs there.
function Valley.at(l: Line, s: number): (number, number, number, number)
	local k = 1
	while k < #l.s - 1 and l.s[k + 1] < s do
		k += 1
	end
	local dx, dz = l.x[k + 1] - l.x[k], l.z[k + 1] - l.z[k]
	local len = math.sqrt(dx * dx + dz * dz)
	local t = math.clamp((s - l.s[k]) / len, 0, 1)
	return l.x[k] + dx * t, l.z[k] + dz * t, dx / len, dz / len
end

Valley.RIVER = line({ { -7196, 6226 }, { -7100, 6310 }, { -6980, 6372 }, { -6800, 6400 }, { -6625, 6475 }, { -6532, 6620 }, { -6515, 6790 }, { -6565, 6970 }, { -6660, 7130 }, { -6730, 7280 }, { -6760, 7410 }, { -6765, 7500 } }, 14)
Valley.TRACK = line({ { -6160, 6170 }, { -6238, 6255 }, { -6215, 6385 }, { -6125, 6480 }, { -6150, 6595 }, { -6250, 6640 } }, 12)
Valley.GLADE_TRACK = line({ { -6250, 6670 }, { -6225, 6790 }, { -6235, 6920 }, { -6290, 7040 }, { -6360, 7105 } }, 12)
-- The footpaths: camp to the fallen tree and over the river; on to the temple's front; to the old
-- ruins, the Twin Falls and the lookout tree; to the warm springs; up from the pebble beach.
Valley.PATHS = {
	line({ { -6310, 6605 }, { -6405, 6525 }, { -6498, 6488 }, { -6560, 6365 }, { -6660, 6295 }, { -6752, 6296 } }, 12),
	line({ { -6812, 6500 }, { -6765, 6570 }, { -6700, 6620 } }, 12),
	line({ { -7050, 6790 }, { -7135, 6740 }, { -7205, 6700 } }, 12),
	line({ { -7205, 6700 }, { -7240, 6550 }, { -7222, 6400 }, { -7224, 6312 } }, 12),
	line({ { -6990, 6950 }, { -7010, 7080 }, { -7038, 7200 } }, 12),
	line({ { -6225, 6790 }, { -6160, 6850 }, { -6115, 6890 } }, 12),
}
-- (Climbing the gorge's side, so it's levelled in, unlike the others: its heights at each end.)
Valley.CLIMB = line({ { -6552, 6700 }, { -6590, 6655 }, { -6640, 6625 }, { -6700, 6640 } }, 10)
Valley.CLIMB_Y = { 14, Valley.FLOOR_Y }
Valley.TRACK_HALF = 9
Valley.PATH_HALF = 4.5

-- The tunnel from the Vine Gate to the ledge: bends enough that daylight never shows through.
Valley.TUNNEL = line({ { -5690, 5690 }, { -5762, 5764 }, { -5812, 5872 }, { -5945, 5935 }, { -6015, 6070 }, { -6105, 6118 }, { -6160, 6170 } }, 10)
Valley.TUNNEL_HALF = 16
Valley.TUNNEL_HIGH = 26 -- its roof over its floor, along the middle
Valley.TUNNEL_IN = 60 -- how far along it the gate's rock face is
Valley.TUNNEL_SKIN = 8 -- no roof where the rock over it would be thinner than this

-- ---- The cliffs round it --------------------------------------------------------------------------

-- How far (x, z) is inside the cliffs' foot (negative outside: in the rock).
function Valley.inward(x: number, z: number): number
	local dx, dz = x - Valley.X, z - Valley.Z
	local d = math.sqrt(dx * dx + dz * dz)
	local a = math.atan2(dz, dx)
	local r = Valley.R + 42 * math.sin(a * 5 + 0.6) + 26 * math.sin(a * 3 + 2.1) + 34 * (fbm(x / 130, z / 130, 701, 3) - 0.5)
	local din = r - d
	-- (The ledge under the tunnel's end stands in a bay of its own.)
	local L = Valley.LEDGE
	local bay = L.r + 20 - math.sqrt((x - L.x) ^ 2 + (z - L.z) ^ 2)
	-- (And the cliffs draw back either side of it, so the first look takes in the whole valley.)
	local open = 150 - math.sqrt((x + 6262) ^ 2 + (z - 6272) ^ 2)
	return math.max(din, bay, open)
end

function Valley.near(x: number, z: number, margin: number?): boolean
	local m = Valley.R + 110 + Valley.OUT + (margin or 0)
	return (x - Valley.X) ^ 2 + (z - Valley.Z) ^ 2 < m * m
end

local function ridge(x: number, z: number, seed: number): number
	return 1 - math.abs(fbm(x, z, seed, 4) * 2 - 1)
end

-- The cliffs' height over the valley's floor, din in from their foot.
local function cliffs(x: number, z: number, din: number): number
	if din >= 30 then
		return 0
	end
	-- Sheer from the foot, in a few broken courses, the tops leaning back to rough peaks.
	local t = smooth(30, -95, din) ^ 0.8
	local courses = 0.8 * t + 0.2 * math.floor(t * 5 + 0.5) / 5
	local face = (185 + 70 * fbm(x / 210, z / 210, 702, 3)) * courses
	local peaks = 95 * ridge(x / 260, z / 260, 703) * smooth(-70, -260, din)
	return face + peaks
end

-- ---- The ground -----------------------------------------------------------------------------------

-- The temple's own (u, v) of (x, z): v out of its front, u to the right of someone facing it.
local TY = Valley.TEMPLE.yaw
local TS, TC = math.sin(TY), math.cos(TY)
function Valley.temple(x: number, z: number): (number, number)
	local dx, dz = x - Valley.TEMPLE.x, z - Valley.TEMPLE.z
	return dx * TC - dz * TS, dx * TS + dz * TC
end
function Valley.fromTemple(u: number, v: number): (number, number)
	return Valley.TEMPLE.x + u * TC + v * TS, Valley.TEMPLE.z - u * TS + v * TC
end

-- h levelled to y within a round pad, eased out over `ease`.
local function pad(h: number, x: number, z: number, p: { [string]: number }, y: number, ease: number): number
	local d = math.sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2) - p.r
	return if d < ease then lerp(y, h, smooth(0, ease, d)) else h
end

export type Ground = { h: number, road: number, lake: number, yard: number?, river: number, path: number }

-- The valley's floor before its cliffs: rolls and knolls, the pads, the gorge, the track.
local function floorAt(x: number, z: number, din: number): (number, number, number)
	local F = Valley.FLOOR_Y
	local h = F + 15 * (fbm(x / 170, z / 170, 704, 3) - 0.5) + 2.5 * (fbm(x / 34, z / 34, 705, 2) - 0.5)
	h += 26 * smooth(230, 40, din) * fbm(x / 120, z / 120, 706, 2)
	h = pad(h, x, z, Valley.CAMP, F, 50)
	h = pad(h, x, z, Valley.GLADE, F, 50)
	h = pad(h, x, z, Valley.SPRINGS, Valley.SPRINGS.y, 60)
	h = pad(h, x, z, Valley.RUINS, Valley.RUINS.y, 50)
	local tu, tv = Valley.temple(x, z)
	local P = Valley.TEMPLE.plaza
	local ou, ov = math.max(0, math.abs(tu) - P), math.max(0, math.abs(tv) - P)
	local od = math.sqrt(ou * ou + ov * ov)
	if od < 40 then
		h = lerp(F, h, smooth(4, 40, od))
	end
	-- The track down from the ledge, and on to the glade.
	local path = math.huge
	local td, ts = off(Valley.TRACK, x, z, 120)
	if td < 120 then
		local y = lerp(Valley.LEDGE_Y, F, smooth(30, Valley.TRACK.len - 40, ts) * 0.5 + 0.5 * math.clamp((ts - 30) / (Valley.TRACK.len - 70), 0, 1))
		h = lerp(y, h, smooth(Valley.TRACK_HALF + 2, Valley.TRACK_HALF + 8 + math.min(90, math.abs(y - h) * 1.1), td))
		path = td - Valley.TRACK_HALF
	end
	h = pad(h, x, z, Valley.LEDGE, Valley.LEDGE_Y, 26)
	local gd = off(Valley.GLADE_TRACK, x, z, 60)
	if gd < 60 then
		h = lerp(math.min(h, F + 1), h, smooth(Valley.TRACK_HALF, 60, gd))
		path = math.min(path, gd - Valley.TRACK_HALF)
	end
	for _, p in Valley.PATHS do
		local pd = off(p, x, z, 12)
		path = math.min(path, pd - Valley.PATH_HALF)
	end
	-- The gorge: a flat bed, sheer sides; wide at the pool under the falls.
	local rd = off(Valley.RIVER, x, z, 60)
	local pool = math.sqrt((x - Valley.POOL.x) ^ 2 + (z - Valley.POOL.z) ^ 2) - Valley.POOL.r + 24
	rd = math.min(rd, math.max(0, pool)) + 7 * (fbm(x / 40, z / 40, 707, 2) - 0.5)
	if rd < 44 then
		h = lerp(Valley.BED_Y, h, smooth(19, 40, rd) ^ 0.8)
	end
	-- The pebble beach on its near side, shelving into the water.
	local B = Valley.BEACH
	local bd = math.sqrt(((x - B.x) / B.rx) ^ 2 + ((z - B.z) / B.rz) ^ 2)
	if bd < 1.5 then
		local y = lerp(7, 15, smooth(8, 40, rd))
		h = lerp(math.min(y, math.max(h, y)), h, smooth(0.95, 1.4, bd))
	end
	-- The serpent's mouth's own ledge.
	local M = Valley.MOUTH
	local md = math.sqrt((x - M.x) ^ 2 + (z - M.z) ^ 2)
	if md < 26 and h > M.y then
		h = lerp(M.y, h, smooth(15, 25, md))
	end
	-- The climb up from the beach.
	local cd, cs = off(Valley.CLIMB, x, z, 40)
	if cd < 40 then
		local y = lerp(Valley.CLIMB_Y[1], Valley.CLIMB_Y[2], cs / Valley.CLIMB.len)
		if h > y - 6 then
			h = lerp(y, h, smooth(Valley.PATH_HALF + 1, Valley.PATH_HALF + 5 + math.abs(h - y) * 0.7, cd))
		end
		path = math.min(path, cd - Valley.PATH_HALF)
	end
	return h, rd, path
end

-- The ground's height at (x, z), with Landscape.Sample's shape (road, lake: there are none here).
-- river: how far the river's middle is; path: how far off the track or a path (negative on it).
function Valley.sample(x: number, z: number): Ground
	local din = Valley.inward(x, z)
	local floor, rd, path = floorAt(x, z, din)
	local lift = cliffs(x, z, din)
	-- (The river runs out under the far wall: no rock across it, out to its end.)
	if lift > 0 and rd < 70 then
		lift *= smooth(22, 60, rd)
	end
	if lift > 0 then
		-- (The track's bench along the foot of the cliffs.)
		lift *= smooth(4, 34, path)
	end
	local h = floor + lift
	-- The ring's far side, falling to the far land.
	if din < -Valley.OUT + 230 then
		h = lerp(Valley.BACK_Y, h, smooth(-Valley.OUT, -Valley.OUT + 230, din))
	end
	-- On the world's side it runs into the rim that's there: whichever stands higher.
	local R = Landscape.REACH
	if din < 0 and x > -R - 200 and z < R + 200 then
		local over = math.max(-R - x, z - R, 0)
		local land = Landscape.sample(math.max(x, -R), math.min(z, R)).h
		local w = (1 - smooth(0, 200, over)) * smooth(-20, -90, din)
		h = math.max(h, lerp(h, land, w))
		if din < -Valley.OUT + 60 then
			h = lerp(land, h, 1 - w * (1 - smooth(-Valley.OUT, -Valley.OUT + 60, din)))
		end
	end
	return { h = h, road = 9999, lake = 9, yard = nil, river = rd, path = path }
end

-- In the tunnel's columns: its floor's height and its roof's (nil outside it). The roof is an arch,
-- a little rough.
function Valley.bore(x: number, z: number): (number?, number?)
	local d, s = off(Valley.TUNNEL, x, z, 24)
	local W = Valley.TUNNEL_HALF + 3 * (fbm(x / 26, z / 26, 708, 2) - 0.5)
	if d > W then
		return nil, nil
	end
	local len = Valley.TUNNEL.len
	local y = lerp(Valley.GATE_Y, Valley.LEDGE_Y, smooth(Valley.TUNNEL_IN, len - 40, s))
	local arch = math.sqrt(math.max(0, 1 - (d / (W + 1)) ^ 2))
	local high = 9 + (Valley.TUNNEL_HIGH - 9) * arch + 4 * (fbm(x / 30, z / 30, 709, 2) - 0.5)
	return y, y + high
end

-- Whether the tunnel comes within r of (x, z).
function Valley.nearTunnel(x: number, z: number, r: number): boolean
	return (off(Valley.TUNNEL, x, z, r)) < r
end

-- Round the Vine Gate the ground stays warm: grass there whatever the season (nil past its frayed edge).
function Valley.thaw(x: number, z: number): string?
	local gx, gz = Valley.at(Valley.TUNNEL, Valley.TUNNEL_IN + 4)
	local r = math.sqrt((x - gx) ^ 2 + (z - gz) ^ 2)
	if r > 50 then
		return nil
	end
	r += 22 * (fbm(x / 22, z / 22, 713, 3) - 0.5)
	return if r < 20 then "LeafyGrass" elseif r < 33 then "Grass" else nil
end

-- What the tunnel's floor is made of: worn earth down the middle, moss at its sides.
-- (Outside the gate it's the ground as it is, no track: nothing to say there's a way in.)
function Valley.tunnelFloor(x: number, z: number, season: string?): string
	local d, s = off(Valley.TUNNEL, x, z, 30)
	if s < Valley.TUNNEL_IN + 12 then
		return Valley.thaw(x, z) or (if season == "winter" then "Snow" else "Grass")
	end
	return if d < 8 + 5 * (fbm(x / 18, z / 18, 712, 2) - 0.5) then "Ground" else "Grass"
end

-- How high the river stands where it covers ground h high (nil: dry).
function Valley.water(x: number, z: number, h: number): number?
	if h >= Valley.RIVER_Y or Valley.inward(x, z) < -130 then
		return nil
	end
	local rd = off(Valley.RIVER, x, z, 60)
	if rd < 60 or (x - Valley.POOL.x) ^ 2 + (z - Valley.POOL.z) ^ 2 < (Valley.POOL.r + 30) ^ 2 then
		return Valley.RIVER_Y
	end
	return nil
end

-- What the ground's top at (x, z) is made of (s from Valley.sample). Inside, green whatever the
-- season; over the cliffs' tops, the world's own season.
function Valley.material(x: number, z: number, s: any, slope: number, season: string?): string
	local din = Valley.inward(x, z)
	local fray = 10 * (fbm(x / 30, z / 30, 710, 2) - 0.5)
	if din < -120 + fray * 4 then
		local warm = if slope < 1 then Valley.thaw(x, z) else nil
		if warm then
			return warm
		end
		return if season == "winter" then "Snow" elseif slope > 1 then "Rock" else "Grass"
	end
	if slope > 1.15 + fray * 0.05 then
		return "Rock"
	end
	if s.river and s.river < 60 and s.h < Valley.RIVER_Y + 7 then
		return if s.h > Valley.RIVER_Y - 4 then "Sand" else "Mud"
	end
	if s.path and s.path < fray * 0.25 then
		return "Ground"
	end
	return if fbm(x / 70, z / 70, 711, 3) > 0.52 then "LeafyGrass" else "Grass"
end

-- ---- Where players can be --------------------------------------------------------------------------

-- Whether (x, y, z) is in the tunnel (margin studs over).
function Valley.inTunnel(x: number, y: number, z: number, margin: number?): boolean
	local m = margin or 0
	local floor, roof = Valley.bore(x, z)
	return floor ~= nil and roof ~= nil and y > floor - 6 - m and y < roof + m
end

function Valley.reachable(x: number, z: number): boolean
	return Valley.near(x, z) and Valley.inward(x, z) > Valley.WALL_IN - 6
end

-- Well under the ground (fell through, or the Terrain isn't in yet): true, and the height to stand at.
function Valley.fallen(x: number, y: number, z: number): (boolean, number?)
	if y < -60 then
		return false, nil
	end
	if Valley.reachable(x, z) then
		local g = Valley.sample(x, z).h
		if y < g - 8 then
			return true, g
		end
		return false, nil
	end
	local floor = Valley.bore(x, z)
	if floor then
		return y < floor - 8, floor
	end
	-- (On the world's own side, in front of the gate.)
	if Valley.near(x, z) and x > -Landscape.REACH and z < Landscape.REACH then
		local g = Valley.sample(x, z).h
		return y < g - 8, g
	end
	return false, nil
end

-- The invisible walls round the valley at its cliffs' foot, as segments { x0, z0, x1, z1 }; open where
-- the tunnel comes in.
function Valley.walls(): { { number } }
	local out: { { number } } = {}
	local pts: { P2 } = {}
	local N = 180
	for k = 0, N - 1 do
		local a = k / N * math.pi * 2
		local cx, cz = math.cos(a), math.sin(a)
		local r = Valley.R + 160
		while Valley.inward(Valley.X + cx * r, Valley.Z + cz * r) < Valley.WALL_IN do
			r -= 2
		end
		table.insert(pts, { Valley.X + cx * r, Valley.Z + cz * r })
	end
	for k = 1, N do
		local a, b = pts[k], pts[k % N + 1]
		local cuts = math.max(1, math.ceil(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 6))
		local from: number? = nil
		for q = 0, cuts do
			local t = (q + 0.5) / cuts
			local shut = q < cuts and Valley.bore(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t) == nil
			if shut and not from then
				from = q / cuts
			elseif not shut and from then
				local f, g = from, q / cuts
				table.insert(out, { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[1] + (b[1] - a[1]) * g, a[2] + (b[2] - a[2]) * g })
				from = nil
			end
		end
	end
	return out
end

-- The world's rim wall (shared/Landscape.rimWall) less the Vine Gate's opening: one of its segments,
-- cut into what's left of it.
function Valley.opened(w: { number }): { { number } }
	local mx, mz = (w[1] + w[3]) / 2, (w[2] + w[4]) / 2
	if (mx + 5745) ^ 2 + (mz - 5745) ^ 2 > 200 ^ 2 then
		return { w }
	end
	local out: { { number } } = {}
	local dx, dz = w[3] - w[1], w[4] - w[2]
	local cuts = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / 2))
	local from: number? = nil
	for q = 0, cuts do
		local t = (q + 0.5) / cuts
		local shut = q < cuts and off(Valley.TUNNEL, w[1] + dx * t, w[2] + dz * t, 40) > Valley.TUNNEL_HALF + 4
		if shut and not from then
			from = q / cuts
		elseif not shut and from then
			table.insert(out, { w[1] + dx * from, w[2] + dz * from, w[1] + dx * q / cuts, w[2] + dz * q / cuts })
			from = nil
		end
	end
	return out
end

return Valley
