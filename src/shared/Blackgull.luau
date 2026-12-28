--!strict
--!native
-- Blackgull (2026-12-27, Kegan: an old prison island: break in, follow an inmate's escape route and
-- find what they hid): a rock out in the sea behind the world's northern cliffs, always in fog. The way
-- in is an old road tunnel at the cliffs' foot, in the gap between two farms west of the ranger
-- station, behind a rusty prison bus. It comes out at the sea, on a landing where a stone road runs out
-- to the island: up for three minutes in every eight, under the water the rest. No sign, pin or road
-- leads to it.
--
-- World frame: x east, z south, heights are world y. The island's own frame (Blackgull.toIsland) is
-- the same way round, less its middle: the road comes in from +z. The prison stands on its flat top
-- inside a walled square (Blackgull.PRISON); shared/PrisonPlaces builds what stands on it all.
--
-- The sea is parts drawn by client/Blackgull (no Terrain water: Terrain can't rise and fall), its top
-- at Blackgull.tide(now) for everyone at once.
--
-- Plain arithmetic, so the tests and preview tools can use it:
--   Blackgull.OPEN                whether it's in the game at all (see below)
--   Blackgull.near(x, z, m)       its ground is here (the tunnel through the rim, the road, the island)
--   Blackgull.sample(x, z)        the ground's height (and facts for its material)
--   Blackgull.bore(x, z)          in the tunnel's columns: its floor and its roof
--   Blackgull.material(...)       what the ground's top is made of
--   Blackgull.tide(now)           the sea's top, whether the road is up, and seconds until that changes
--   Blackgull.reachable(x, z)     where players can be past the cliffs
--   Blackgull.fallen(x, y, z)     for client/LandCatch: well under the ground
--   Blackgull.walls()             the invisible walls, as segments (server/Landscape builds them)
--   Blackgull.opened(w)           a segment of the world's own rim wall, less the tunnel's opening

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local Valley = shared("LostValley")
local fbm: (number, number, number, number) -> number = Landscape.fbm

local Blackgull = {}

type P3 = { number }

-- Closed until the whole prison is finished (Kegan's rule: nothing half-baked): while false the cliffs
-- stand as they always have, and nothing of it is built, named or hinted at.
Blackgull.OPEN = false

Blackgull.X, Blackgull.Z = -920, -9900 -- the island's middle
Blackgull.TOP = 40 -- the island's flat top
Blackgull.BED = -26 -- the sea's floor, where it's drawn at all
Blackgull.ROAD_Y = 5 -- the low tide road's top
Blackgull.ROAD_HALF = 12
Blackgull.LAND_Y = 15 -- the landing the tunnel comes out on, over every tide
Blackgull.REACH = 470 -- the island and its rocks are within this of its middle
-- The prison's wall: a square about the island's middle (its own frame), the gate in its +z side.
Blackgull.PRISON = { x0 = -232, x1 = 232, z0 = -192, z1 = 212, gate = 0 }
-- The landing outside the tunnel's seaward end.
Blackgull.LANDING = { x = -920, z = -6296, r = 52 }
-- The gull rocks off the west shore (the island's own frame), and the spit out to them that dries at
-- low tide.
Blackgull.GULLS = { x = -438, z = -118, r = 34, y = 13 }
Blackgull.SPIT_Y = 4
-- The Terrain materials' colours while you're there (client/Blackgull), and in the far copy.
Blackgull.GROUND = { Grass = "#4f6b4a", LeafyGrass = "#5d7850", Ground = "#6b665c", Rock = "#555d66", Basalt = "#3a434c", Sand = "#7d766a", Pavement = "#747a80", Cobblestone = "#59616a", Asphalt = "#4a5058" }
Blackgull.SEA = "#1d4a63"

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function Blackgull.toIsland(x: number, z: number): (number, number)
	return x - Blackgull.X, z - Blackgull.Z
end
function Blackgull.fromIsland(u: number, v: number): (number, number)
	return Blackgull.X + u, Blackgull.Z + v
end

-- ---- The tide ---------------------------------------------------------------------------------------

Blackgull.TIDE = { cycle = 480, up = 180, turn = 30, low = 0, high = 11 }

-- At a time (seconds, the server's clock): the sea's top, whether the road's up, and how long until it
-- goes under (or comes back up). The sea turns in `turn` seconds; the road counts as gone as soon as
-- the sea starts to rise, so there's always a little longer than the tide clock says.
function Blackgull.tide(now: number): (number, boolean, number)
	local T = Blackgull.TIDE
	local t = now % T.cycle
	if t < T.up then
		return T.low, true, T.up - t
	end
	local level = T.high
	if t < T.up + T.turn then
		level = lerp(T.low, T.high, smooth(0, 1, (t - T.up) / T.turn))
	elseif t > T.cycle - T.turn then
		level = lerp(T.high, T.low, smooth(0, 1, (t - T.cycle + T.turn) / T.turn))
	end
	return level, false, T.cycle - t
end

-- How deep the sea may stand over the road before it takes you.
Blackgull.CAUGHT = 2.2

-- ---- The tunnel ---------------------------------------------------------------------------------------

Blackgull.TUNNEL_HALF = 17
Blackgull.TUNNEL_HIGH = 27
Blackgull.TUNNEL_SKIN = 8 -- no roof where the rock over it would be thinner than this
Blackgull.TUNNEL_IN = 96 -- how far along it the gate's rock face is
Blackgull.GATE_Y = 44
Blackgull.TUNNEL = Valley.line({ { -920, -5810 }, { -920, -5870 }, { -912, -5950 }, { -868, -6030 }, { -884, -6110 }, { -942, -6180 }, { -924, -6250 }, { -920, -6296 } }, 10)

local off = Valley.off
Blackgull.off = off
Blackgull.at = Valley.at

-- The floor's height s along it.
local function tunnelY(s: number): number
	if s < 80 then
		-- (Outside, the ground as it lies, easing to the gate's sill.)
		local x, z = Valley.at(Blackgull.TUNNEL, s)
		return lerp(Landscape.sample(x, z).h, Blackgull.GATE_Y, smooth(20, 80, s))
	end
	return lerp(Blackgull.GATE_Y, Blackgull.LAND_Y, smooth(Blackgull.TUNNEL_IN - 10, Blackgull.TUNNEL.len - 60, s) * 0.4 + 0.6 * math.clamp((s - Blackgull.TUNNEL_IN + 10) / (Blackgull.TUNNEL.len - 50 - Blackgull.TUNNEL_IN), 0, 1))
end

-- In the tunnel's columns: its floor's height and its roof's (nil outside it).
function Blackgull.bore(x: number, z: number): (number?, number?)
	local d, s = off(Blackgull.TUNNEL, x, z, 26)
	local W = Blackgull.TUNNEL_HALF + 2.4 * (fbm(x / 26, z / 26, 808, 2) - 0.5)
	if d > W or z < Blackgull.LANDING.z + 6 then
		return nil, nil
	end
	local y = tunnelY(s)
	local arch = math.sqrt(math.max(0, 1 - (d / (W + 1)) ^ 2))
	return y, y + 10 + (Blackgull.TUNNEL_HIGH - 10) * arch + 3 * (fbm(x / 30, z / 30, 809, 2) - 0.5)
end

function Blackgull.nearTunnel(x: number, z: number, r: number): boolean
	return (off(Blackgull.TUNNEL, x, z, r)) < r
end

function Blackgull.inTunnel(x: number, y: number, z: number, margin: number?): boolean
	local m = margin or 0
	local floor, roof = Blackgull.bore(x, z)
	return floor ~= nil and roof ~= nil and y > floor - 6 - m and y < roof + m
end

-- What its floor is made of: old tarmac, broken up with dirt at its sides.
function Blackgull.tunnelFloor(x: number, z: number, season: string?): string
	local d, s = off(Blackgull.TUNNEL, x, z, 30)
	if s < Blackgull.TUNNEL_IN - 6 then
		-- (Outside the gate the farms' ground as it is: nothing to say there's a way in.)
		return if season == "winter" then "Snow" else "Grass"
	end
	return if d < 11 + 4 * (fbm(x / 18, z / 18, 812, 2) - 0.5) then "Asphalt" else "Ground"
end

-- ---- The road ------------------------------------------------------------------------------------------

-- The low tide road, landing to gatehouse: { x, y, z } along it, world frame. Over the sea it wanders a
-- little and lies level; on the island it climbs the rock in one bend past the car park.
local function roadPoints(): { P3 }
	local pts: { P3 } = {}
	local L = Blackgull.LANDING
	table.insert(pts, { L.x, Blackgull.LAND_Y, L.z + 10 })
	table.insert(pts, { L.x, Blackgull.LAND_Y, L.z - 40 })
	table.insert(pts, { L.x + 3, 10, L.z - 90 })
	local far = Blackgull.Z + 470
	local from = L.z - 150
	local n = 24
	for k = 0, n do
		local t = k / n
		local z = lerp(from, far, t)
		table.insert(pts, { L.x + math.sin(t * 9.4) * 20 * math.sin(t * math.pi), Blackgull.ROAD_Y, z })
	end
	for _, p in { { 8, 6, 412 }, { -6, 11, 372 }, { -46, 20, 340 }, { -100, 31, 322 }, { -128, 37, 296 }, { -118, 40, 266 }, { -86, 40, 250 }, { -46, 40, 249 }, { -14, 40, 242 }, { 0, 40, 222 }, { 0, 40, 196 } } do
		table.insert(pts, { Blackgull.X + p[1], p[2], Blackgull.Z + p[3] })
	end
	return pts
end

-- (Its line, and its height at each of the line's points.)
local ROAD_PTS = roadPoints()
do
	local flat = {}
	for _, p in ROAD_PTS do
		table.insert(flat, { p[1], p[3] })
	end
	Blackgull.ROAD = Valley.line(flat, 12)
end
local roadS: { number } = {}
do
	for i, p in ROAD_PTS do
		local _, s = off(Blackgull.ROAD, p[1], p[3], 40)
		roadS[i] = if i == 1 then 0 else s
	end
end
function Blackgull.roadY(s: number): number
	local n = #roadS
	for i = 1, n - 1 do
		if s <= roadS[i + 1] or i == n - 1 then
			local t = math.clamp((s - roadS[i]) / math.max(1, roadS[i + 1] - roadS[i]), 0, 1)
			return lerp(ROAD_PTS[i][2], ROAD_PTS[i + 1][2], t * t * (3 - 2 * t) * 0.5 + t * 0.5)
		end
	end
	return Blackgull.TOP
end
-- How far along the road the island begins (the last of it that goes under).
Blackgull.ASHORE = select(2, off(Blackgull.ROAD, Blackgull.X + 2, Blackgull.Z + 392, 60))
Blackgull.AFLOAT = select(2, off(Blackgull.ROAD, Blackgull.LANDING.x + 3, Blackgull.LANDING.z - 110, 60))

-- ---- The island ----------------------------------------------------------------------------------------

-- The shore's distance from the island's middle, at angle a (its own frame).
function Blackgull.shore(a: number): number
	local c, q = math.cos(a), math.sin(a)
	return 1 / math.sqrt((c / 405) ^ 2 + (q / 372) ^ 2) * (1 + 0.05 * math.sin(3 * a + 0.6) + 0.035 * math.sin(5 * a + 2) + 0.02 * math.sin(9 * a))
end

-- Stacks of rock standing in the sea round it: { u, v, how wide at the waterline, how tall }.
Blackgull.STACKS = { { -396, -262, 20, 58 }, { -452, -214, 15, 40 }, { -420, -316, 12, 27 }, { 458, 176, 18, 50 }, { 474, 104, 11, 22 }, { 312, -396, 19, 46 }, { 356, -372, 11, 24 }, { 250, 420, 14, 30 } }
local LEVEL = { { -110, -30, 258, 304 }, { 252, 332, -104, -10 }, { 260, 326, 46, 94 }, { -44, 4, -312, -274 } }
local function islandGround(u: number, v: number): number
	local d = math.sqrt(u * u + v * v) / Blackgull.shore(math.atan2(v, u))
	local TOP, BED = Blackgull.TOP, Blackgull.BED
	local h: number
	if d < 0.84 then
		h = TOP + smooth(0.66, 0.82, d) * 5 * (fbm(u / 46, v / 46, 801, 2) - 0.5)
	elseif d < 1.02 then
		-- Broken ledges down to the water.
		local t = (d - 0.84) / 0.18
		local fall = t ^ 1.15
		fall = 0.7 * fall + 0.3 * math.floor(fall * 4 + 0.5) / 4
		h = TOP * (1 - fall) + 13 * (fbm(u / 34, v / 34, 802, 3) - 0.5) * math.min(1, t * 4)
	else
		h = math.max(BED, -2 - (d - 1.02) * 210)
	end
	-- Level ground under what's built outside the wall: the car park, the garden, the warden's house.
	for _, q in LEVEL do
		local out = math.max(q[1] - u, u - q[2], q[3] - v, v - q[4])
		if out < 20 then
			h = lerp(TOP, h, smooth(0, 20, out))
		end
	end
	for i, q in Blackgull.STACKS do
		local e = math.sqrt((u - q[1]) ^ 2 + (v - q[2]) ^ 2) + 7 * (fbm(u / 15, v / 15, 814 + i, 2) - 0.5)
		if e < q[3] * 2.4 then
			-- (Sheer sided with a ragged top, a skirt of fallen rock at the foot.)
			local top = q[4] + 9 * (fbm(u / 11, v / 11, 830 + i, 2) - 0.5)
			h = math.max(h, if e < q[3] * 0.62 then top else lerp(top, -6, smooth(q[3] * 0.55, q[3] * 1.15, e)))
		end
	end
	-- The gull rocks and the spit out to them.
	local G = Blackgull.GULLS
	local gx, gz = u - G.x, v - G.z
	local gd = math.sqrt(gx * gx + gz * gz)
	if gd < 130 then
		h = math.max(h, lerp(G.y + 7 * (fbm(u / 17, v / 17, 803, 2) - 0.4), BED, smooth(G.r * 0.7, G.r * 1.9, gd)))
	end
	if u < -300 and u > G.x - 10 and math.abs(gz) < 60 then
		local wide = math.abs(gz - 8 * math.sin(u / 22))
		h = math.max(h, lerp(Blackgull.SPIT_Y + 1.6 * (fbm(u / 20, v / 20, 804, 2) - 0.5), BED, smooth(9, 44, wide)))
	end
	return h
end

export type Ground = { h: number, road: number, lake: number, yard: number?, river: number, path: number }

function Blackgull.onIsland(x: number, z: number, margin: number?): boolean
	local r = Blackgull.REACH + 70 + (margin or 0)
	return (x - Blackgull.X) ^ 2 + (z - Blackgull.Z) ^ 2 < r * r
end

-- Its ground is here: the rim round the tunnel, the landing, a strip along the road, the island.
function Blackgull.near(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	if z > -Landscape.REACH then
		return z < -5780 + m and math.abs(x + 915) < 120 + m
	end
	return Blackgull.onIsland(x, z, m) or (z > Blackgull.Z and math.abs(x - Blackgull.X) < 96 + m)
end

-- The ground's height at (x, z), with Landscape.Sample's shape. river: how far off the landing's side
-- it is (unused past it: 200); path: how far off the road (negative on it).
function Blackgull.sample(x: number, z: number): Ground
	local h: number
	local R = Landscape.REACH
	local L = Blackgull.LANDING
	if z > -R then
		h = Landscape.sample(x, z).h
		-- The rim's seaward foot runs on down into the water.
		h = lerp(h, math.min(h, h - 10), smooth(-R + 40, -R, z))
	elseif Blackgull.onIsland(x, z) then
		h = islandGround(Blackgull.toIsland(x, z))
	else
		h = lerp(-13, Blackgull.BED, smooth(-R, -R - 60, z))
	end
	-- The landing: a level shelf in front of the tunnel, broken rock round it.
	local ld = math.sqrt((x - L.x) ^ 2 + (z - L.z) ^ 2) - L.r + 9 * (fbm(x / 28, z / 28, 805, 2) - 0.5)
	if ld < 60 and z < L.z + 30 then
		local w = smooth(-2, 46, ld)
		h = math.max(h, lerp(Blackgull.LAND_Y, Blackgull.BED, w))
		if ld < 0 then
			h = lerp(Blackgull.LAND_Y, h, smooth(-8, 0, ld) * 0.4)
		end
	end
	-- The road, on its bank of stones.
	local path = math.huge
	local rd, rs = off(Blackgull.ROAD, x, z, 70)
	if rd < 70 then
		local y = Blackgull.roadY(rs)
		path = rd - Blackgull.ROAD_HALF
		local half = Blackgull.ROAD_HALF + 4
		if rd < half then
			h = y
		else
			local e = smooth(0, 1, (rd - half) / 30)
			local rough = 5 * (fbm(x / 19, z / 19, 806, 2) - 0.5) * math.min(1, (rd - half) / 8)
			h = lerp(y, h, e) + (if h < y then rough * (1 - e) else 0)
		end
	end
	return { h = h, road = 9999, lake = 9, yard = nil, river = 200, path = math.min(path, 200) }
end

-- The prison's yard: how far inside its wall (negative outside), the island's own frame.
function Blackgull.inPrison(u: number, v: number): number
	local P = Blackgull.PRISON
	return math.min(u - P.x0, P.x1 - u, v - P.z0, P.z1 - v)
end

-- What the ground's top at (x, z) is made of (s from Blackgull.sample).
function Blackgull.material(x: number, z: number, s: any, slope: number, season: string?): string
	if z > -Landscape.REACH + 60 then
		return Landscape.material(x, z, Landscape.sample(x, z), slope, season)
	end
	local fray = 10 * (fbm(x / 24, z / 24, 810, 2) - 0.5)
	if s.path and s.path < 0.5 + fray * 0.12 then
		return if s.h > 18 then "Asphalt" else "Cobblestone"
	end
	local u, v = Blackgull.toIsland(x, z)
	if Blackgull.onIsland(x, z) then
		local deep = Blackgull.inPrison(u, v)
		if deep > -3 then
			-- (Old paving, worn through to dirt here and there.)
			return if fbm(x / 44, z / 44, 811, 3) > 0.56 then "Ground" else "Pavement"
		end
		if s.h > 3 and s.h < 6.5 and u < -330 and slope < 0.5 then
			return "Sand"
		end
	end
	if s.h < Blackgull.TIDE.high + 3 + fray * 0.4 then
		return "Basalt" -- (dark and wet, up to where the sea reaches)
	end
	if slope > 0.6 + fray * 0.03 or s.h < 28 + fray then
		return "Rock"
	end
	return if fbm(x / 60, z / 60, 813, 3) > 0.53 then "LeafyGrass" else "Grass"
end

-- ---- Where players can be ------------------------------------------------------------------------------

Blackgull.ROAD_WALL = 30 -- the invisible wall stands this far off the road's middle, out at sea

-- How far inside each of the three shapes that make up the place (x, z) is (negative: outside): the
-- landing, the road, the island with its spit and rocks.
local function insideLanding(x: number, z: number): number
	local L = Blackgull.LANDING
	return L.r + 2 - math.sqrt((x - L.x) ^ 2 + (z - L.z) ^ 2)
end
local function insideRoad(x: number, z: number): number
	if z > Blackgull.LANDING.z or z < Blackgull.Z + 330 then
		return -99
	end
	return Blackgull.ROAD_WALL - (off(Blackgull.ROAD, x, z, 90))
end
local function insideIsland(x: number, z: number): number
	local u, v = Blackgull.toIsland(x, z)
	local d = math.sqrt(u * u + v * v)
	if d > 700 then
		return -99
	end
	local G = Blackgull.GULLS
	local isle = Blackgull.shore(math.atan2(v, u)) * 1.0 - d
	local rocks = G.r + 14 - math.sqrt((u - G.x) ^ 2 + (v - G.z) ^ 2)
	local spit = if u < -300 and u > G.x then 26 - math.abs(v - G.z) else -99
	return math.max(isle, rocks, spit)
end
local function inward(x: number, z: number): number
	return math.max(insideLanding(x, z), insideRoad(x, z), insideIsland(x, z))
end
Blackgull.inward = inward

function Blackgull.reachable(x: number, z: number): boolean
	return z < -Landscape.REACH + 90 and Blackgull.near(x, z) and inward(x, z) > -4
end

-- Well under the ground (fell through, or the Terrain isn't in yet): true, and the height to stand at.
function Blackgull.fallen(x: number, y: number, z: number): (boolean, number?)
	local floor = Blackgull.bore(x, z)
	if floor and y < Landscape.sample(x, math.max(z, -Landscape.REACH)).h - 6 then
		return y < floor - 8, floor
	end
	if y < -80 then
		return false, nil -- (down in rooms of its own)
	end
	if Blackgull.reachable(x, z) or (z > -Landscape.REACH and Blackgull.near(x, z)) then
		local g = Blackgull.sample(x, z).h
		return y < g - 8, g
	end
	return false, nil
end

-- The invisible walls: the outline of the three shapes together, as segments { x0, z0, x1, z1 }, open
-- where the tunnel comes in.
function Blackgull.walls(): { { number } }
	local out: { { number } } = {}
	local function keep(a: { number }, b: { number })
		local cuts = math.max(1, math.ceil(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 4))
		local from: number? = nil
		for q = 0, cuts do
			local t = (q + 0.5) / cuts
			local x, z = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
			local shut = q < cuts and inward(x, z) < 1.5 and Blackgull.bore(x, z) == nil
			if shut and not from then
				from = q / cuts
			elseif not shut and from then
				local f, g = from, q / cuts
				table.insert(out, { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[1] + (b[1] - a[1]) * g, a[2] + (b[2] - a[2]) * g })
				from = nil
			end
		end
	end
	local function ring(pts: { { number } }, closed: boolean)
		for k = 1, if closed then #pts else #pts - 1 do
			keep(pts[k], pts[k % #pts + 1])
		end
	end
	-- (Each traced outward from inside it until it's just out.)
	local function around(cx: number, cz: number, n: number, far: number, inside: (number, number) -> number)
		local pts = {}
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			local r = far
			while r > 4 and inside(cx + math.cos(a) * r, cz + math.sin(a) * r) < 0 do
				r -= 1
			end
			table.insert(pts, { cx + math.cos(a) * r, cz + math.sin(a) * r })
		end
		ring(pts, true)
	end
	local L, G = Blackgull.LANDING, Blackgull.GULLS
	around(L.x, L.z, 40, L.r + 4, insideLanding)
	around(Blackgull.X, Blackgull.Z, 240, 560, insideIsland)
	-- (The spit and the rocks are narrower than the rays from the middle can trace: their own outline.)
	local gx, gz = Blackgull.fromIsland(G.x, G.z)
	around(gx, gz, 32, G.r + 16, function(x: number, z: number): number
		return G.r + 14 - math.sqrt((x - gx) ^ 2 + (z - gz) ^ 2)
	end)
	for _, side in { -1, 1 } do
		local pts = {}
		for s = 0, Blackgull.ROAD.len, 16 do
			local x, z, tx, tz = Valley.at(Blackgull.ROAD, s)
			if z < L.z and z > Blackgull.Z + 330 then
				table.insert(pts, { x - tz * side * Blackgull.ROAD_WALL, z + tx * side * Blackgull.ROAD_WALL })
			end
		end
		ring(pts, false)
	end
	return out
end

-- The world's rim wall (shared/Landscape.rimWall) less the tunnel's opening: one of its segments, cut
-- into what's left of it.
function Blackgull.opened(w: { number }): { { number } }
	local mx, mz = (w[1] + w[3]) / 2, (w[2] + w[4]) / 2
	if (mx + 920) ^ 2 + (mz + 5900) ^ 2 > 260 ^ 2 then
		return { w }
	end
	local out: { { number } } = {}
	local dx, dz = w[3] - w[1], w[4] - w[2]
	local cuts = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / 2))
	local from: number? = nil
	for q = 0, cuts do
		local t = (q + 0.5) / cuts
		local shut = q < cuts and off(Blackgull.TUNNEL, w[1] + dx * t, w[2] + dz * t, 40) > Blackgull.TUNNEL_HALF + 4
		if shut and not from then
			from = q / cuts
		elseif not shut and from then
			table.insert(out, { w[1] + dx * from, w[2] + dz * from, w[1] + dx * q / cuts, w[2] + dz * q / cuts })
			from = nil
		end
	end
	return out
end

return Blackgull
