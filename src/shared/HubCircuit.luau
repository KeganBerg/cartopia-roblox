--!strict
-- The Hub Circuit: a racing circuit in the spare land off the hub's -x, +z corner (grid cell -1, 1:
-- shared/TownSquare.SPARE, free since servers hold 20 players, 2026-12-18). The Grand Prix's second
-- venue (Kegan, 2026-12-18: "Grand Prix now has two options to choose from"): each hour both grids
-- open and a player picks the Cartopia Raceway or here. Any time, it's a place to drive laps in
-- your own car.
--
--   - The lap (4,400 studs): the main straight along the cell's hub-side (south) edge heading -x,
--     a fast right onto the west straight, a twisting run of bends up the west side, the top
--     straight along the north edge, a hairpin and esses back down through the middle, and the
--     long east straight down into turn 1. 40 studs of asphalt, white edge lines, red and white
--     kerbs on every corner, gravel traps outside them, tyre walls past those and armco elsewhere.
--   - The pit lane on the main straight's infield side, with ten garages, the control tower and
--     the paddock (team transporters, the podium) behind them.
--   - The main grandstand along the main straight, two corner stands (west, north), marshal posts,
--     braking boards, sponsor boards and floodlights round the lap.
--   - The way in off the hub's ring road (z = 700) under the entrance arch, onto the main straight
--     just behind the grid.
--
-- World coordinates throughout (the track lies square to the world: the main straight runs along
-- -x). Plain numbers so plain Luau (tests, previews) can read the layout; parts are made only in
-- build. server/HubEvents runs its Grand Prix grid; client/HubCircuit seats its crowd.

local TrackPath = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackPath"))
	else (require :: any)("./TrackPath")) :: any
local Lab = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TrackLab"))
	else (require :: any)("./TrackLab")) :: any

local HubCircuit = {}

HubCircuit.NAME = "Hub Circuit"
HubCircuit.TOP = -0.5 -- the asphalt's top (the world roads' top, server/World RoadTop)
HubCircuit.LAWN_TOP = -0.9 -- the lawn's top (server/World GROUND_TOP: the towns' meadow level)
HubCircuit.KERB_TOP = -0.35 -- kerbs stand a little proud
HubCircuit.GRAVEL_TOP = -0.6 -- gravel lies a little low
HubCircuit.HALF = 20 -- half the asphalt's width
HubCircuit.LINE = 1.2 -- the white edge lines, just outside the asphalt
HubCircuit.EDGE = HubCircuit.HALF + HubCircuit.LINE
HubCircuit.KERB = 3.5
HubCircuit.GRAVEL = 46 -- gravel traps reach this far from the middle, outside the corners
HubCircuit.BARRIER = 52 -- tyre walls this far out past a corner's gravel
HubCircuit.BARRIER_STRAIGHT = 32 -- armco this far out elsewhere
HubCircuit.LAPS = 3 -- a Grand Prix's laps
HubCircuit.RADIUS = 34 -- a checkpoint's reach (wider than the asphalt's half)
HubCircuit.FASTEST = 115 * 1.5 -- studs a second: no car goes faster (shared/Raceway's; at 110 the quickest cars' real laps were thrown out)

-- The cell, out to its roads' kerbs (server/World: roads at x -2100 / -700, z 700 / 2100, half 22,
-- kerb 3).
HubCircuit.CELL = { x0 = -2075, x1 = -725, z0 = 725, z1 = 2075 }
HubCircuit.ROAD_LINE = 700 -- the ring road the way in comes off (along x, its +z kerb)

-- The lap's corners (world x, z, radius), in the way cars go: the main straight first (heading -x).
HubCircuit.CORNERS = {
	{ -860, 900, 90 },
	{ -1900, 900, 90 },
	{ -1950, 1350, 80 },
	{ -1700, 1500, 70 },
	{ -1880, 1750, 90 },
	{ -1800, 1960, 70 },
	{ -1300, 1950, 120 },
	{ -1150, 1650, 70 },
	{ -1450, 1500, 60 },
	{ -1200, 1300, 80 },
	{ -860, 1500, 90 },
}
HubCircuit.START = { x = -1150, z = 900 } -- the start line, on the main straight
HubCircuit.MAIN_Z = 900 -- the main straight's middle line

local lap = TrackPath.new(HubCircuit.CORNERS, HubCircuit.START.x, HubCircuit.START.z)
HubCircuit.lap = lap
HubCircuit.LENGTH = lap.length :: number
HubCircuit.PIECES = lap.pieces

-- The pit lane and garages, on the main straight's infield (+z) side.
HubCircuit.PIT = {
	x0 = -1480, -- the lane's ends
	x1 = -1020,
	wall = 931, -- the pit wall's middle (2 thick)
	lane0 = 932, -- the lane's asphalt
	lane1 = 962,
	fast = 948, -- the line between the fast lane and the working lane
	apron = 60, -- the asphalt joining each end of the lane to the track
	gx0 = -1440, -- the garages
	gx1 = -1060,
	gz0 = 962,
	gz1 = 1004,
}
HubCircuit.TOWER = { x = -1150, z = 1030, w = 40, d = 30 } -- the control tower, behind the garages over the line
HubCircuit.PADDOCK = { x0 = -1480, x1 = -1020, z0 = 1004, z1 = 1150 }
HubCircuit.PODIUM = { x = -1300, z = 1050 } -- facing -z (toward the garages' backs)
HubCircuit.WAY = { x = -980, half = 12 } -- the way in from the ring road, up to the main straight
HubCircuit.ARCH_Z = 770 -- the entrance arch over it

-- The stands: front middle (x, z), the way they face (fx, fz: toward the track), width, rows.
HubCircuit.STANDS = {
	{ name = "Main", x = -1300, z = 864, fx = 0, fz = 1, w = 480, rows = 12 },
	{ name = "West", x = -2010, z = 1210, fx = 1, fz = 0, w = 150, rows = 8 },
	{ name = "North", x = -1540, z = 2012, fx = 0, fz = -1, w = 260, rows = 7 },
}
HubCircuit.ROW_DEPTH = 5
HubCircuit.ROW_RISE = 2.4

-- The grid: twelve slots, two by two behind the line (toward +x), staggered.
HubCircuit.GRID = {}
for row = 0, 5 do
	for col = 0, 1 do
		local back = 14 + row * 18 + col * 9
		local side = if col == 0 then -1 else 1
		table.insert(HubCircuit.GRID, { x = HubCircuit.START.x + back, z = HubCircuit.MAIN_Z + side * 9, dx = -1, dz = 0 })
	end
end
HubCircuit.GRID_BOX = { x0 = HubCircuit.START.x + 2, x1 = HubCircuit.START.x + 14 + 5 * 18 + 9 + 12, z0 = HubCircuit.MAIN_Z - HubCircuit.HALF, z1 = HubCircuit.MAIN_Z + HubCircuit.HALF }
-- Where a car arrives any time (the Warp menu, GO when the grid's full): the pit lane's working
-- lane, nose toward the exit.
HubCircuit.ARRIVE = {}
for i = 0, 7 do
	table.insert(HubCircuit.ARRIVE, { x = HubCircuit.PIT.x1 - 30 - i * 34, z = (HubCircuit.PIT.fast + HubCircuit.PIT.lane1) / 2, dx = -1, dz = 0 })
end

-- ---------------------------------------------------------------------------------------------
-- Questions about places

local function inBox(x: number, z: number, b: { [string]: number }, m: number): boolean
	return x >= b.x0 - m and x <= b.x1 + m and z >= b.z0 - m and z <= b.z1 + m
end

-- Whether world (x, z) is in the circuit's cell (within margin of it): it's all the circuit's, so
-- world scenery (trees, lamps, meadow props and paths) keeps off.
function HubCircuit.covers(x: number, z: number, margin: number?): boolean
	return inBox(x, z, HubCircuit.CELL, margin or 0)
end

-- Whether a street lamp of the roads round the cell (client/WorldLife, just in off their kerbs) at
-- (x, z) would stand in the way in or against a stand's back.
function HubCircuit.lampBlocked(x: number, z: number): boolean
	local W = HubCircuit.WAY
	if math.abs(x - W.x) < W.half + 16 and z < HubCircuit.MAIN_Z and z > HubCircuit.CELL.z0 - 30 then
		return true
	end
	for _, st in HubCircuit.STANDS do
		local b = HubCircuit.standBox(st)
		if x >= b[1] - 8 and x <= b[2] + 8 and z >= b[3] - 8 and z <= b[4] + 8 then
			return true
		end
	end
	return false
end

-- Whether world (x, z) is on the grid (a car stopped here joins a Grand Prix while one's open).
function HubCircuit.onGrid(x: number, z: number): boolean
	return inBox(x, z, HubCircuit.GRID_BOX, 0)
end

-- How far world (x, z) is from the grid's box (0 on it).
function HubCircuit.gridDistance(x: number, z: number): number
	local g = HubCircuit.GRID_BOX
	local dx = math.max(g.x0 - x, 0, x - g.x1)
	local dz = math.max(g.z0 - z, 0, z - g.z1)
	return math.sqrt(dx * dx + dz * dz)
end

-- The nearest point of the lap's middle to (x, z): how far, how far round from the line, the side.
function HubCircuit.nearest(x: number, z: number): (number, number?, number)
	return lap:nearest(x, z)
end

-- The point s studs round from the line: x, z, dx, dz.
function HubCircuit.at(s: number): (number, number, number, number)
	return lap:at(s)
end

-- The bend's radius s studs round from the line (huge on a straight), for the lap races' AI
-- drivers (shared/LapRace).
function HubCircuit.radiusAt(s: number): number
	local p = lap:pieceAt(s)
	return if p.kind == "arc" then p.r else math.huge
end

-- A Grand Prix's checkpoints (laps of them; the last is the line).
function HubCircuit.checkpoints(laps: number?): { any }
	return lap:checkpoints(120, laps)
end

-- Every `every`th point of the lap's middle line, { x, z } (the route map's outline).
function HubCircuit.outline(every: number?): { { number } }
	local out = {}
	for i = 1, #lap.path, every or 1 do
		table.insert(out, { lap.path[i][1], lap.path[i][2] })
	end
	return out
end

-- The quickest real lap (s).
function HubCircuit.minLap(): number
	return HubCircuit.LENGTH / HubCircuit.FASTEST
end

-- The rectangles (x0, x1, z0, z1) the paved areas off the track take (the pits, the paddock, the
-- way in): kept clear of the barriers and the dressing.
function HubCircuit.paved(): { { number } }
	local P, W, D = HubCircuit.PIT, HubCircuit.WAY, HubCircuit.PADDOCK
	local edge = HubCircuit.MAIN_Z + HubCircuit.EDGE
	return {
		{ P.x0, P.x1, P.lane0, P.lane1 },
		{ P.x1, P.x1 + P.apron, edge, P.lane1 },
		{ P.x0 - P.apron, P.x0, edge, P.lane1 },
		{ D.x0, D.x1, D.z0, D.z1 },
		{ P.x0, P.gx0, P.lane1, D.z0 },
		{ P.gx1, P.x1, P.lane1, D.z0 },
		{ W.x - W.half, W.x + W.half, HubCircuit.CELL.z0, HubCircuit.MAIN_Z - HubCircuit.EDGE },
	}
end

-- A stand's footprint (x0, x1, z0, z1), front walk to back wall.
function HubCircuit.standBox(st: any): { number }
	local depth = st.rows * HubCircuit.ROW_DEPTH + 14
	local hw = st.w / 2 + 4
	if st.fz ~= 0 then
		local z0, z1 = st.z, st.z - st.fz * depth
		return { st.x - hw, st.x + hw, math.min(z0, z1) - 2, math.max(z0, z1) + 2 }
	end
	local x0, x1 = st.x, st.x - st.fx * depth
	return { math.min(x0, x1) - 2, math.max(x0, x1) + 2, st.z - hw, st.z + hw }
end

-- The openings the way in needs in the ring road's +z kerb (z = 700), as server/World's road()
-- takes them: { side, x0, x1 }.
function HubCircuit.kerbGaps(): { { number } }
	local W = HubCircuit.WAY
	return { { 1, W.x - W.half - 2, W.x + W.half + 2 } }
end

-- Whether the lap's barrier runs `side` (+1 right of the way cars go, -1 left) at (x, z): not
-- across the pits, the way in or a stand's front (it has its own wall).
function HubCircuit.barrierGap(x: number, z: number, side: number): boolean
	local P, W = HubCircuit.PIT, HubCircuit.WAY
	local onMain = math.abs(z - HubCircuit.MAIN_Z) < HubCircuit.BARRIER + 8 and x > -1830 and x < -940
	if onMain and z > HubCircuit.MAIN_Z and x > P.x0 - P.apron - 6 and x < P.x1 + P.apron + 6 then
		return true
	end
	if onMain and z < HubCircuit.MAIN_Z and math.abs(x - W.x) < W.half + 6 then
		return true
	end
	for _, st in HubCircuit.STANDS do
		local b = HubCircuit.standBox(st)
		if x >= b[1] - 10 and x <= b[2] + 10 and z >= b[3] - 10 and z <= b[4] + 10 then
			return true
		end
	end
	return false
end

-- Whether a gravel trap is beside the lap at s on `side`: round the outside of every corner, and
-- 60 on past it / 20 before it along the straights.
function HubCircuit.trap(s: number, side: number): boolean
	local L = HubCircuit.LENGTH
	local r = (lap.startS + s) % L
	for i, p in lap.pieces do
		if p.kind == "arc" then
			local out = HubCircuit.outsideOf(p)
			if out == side then
				local a, b = p.s0 - 20, p.s0 + p.len + 60
				if (r >= a and r <= b) or (r + L >= a and r + L <= b) or (r - L >= a and r - L <= b) then
					return true
				end
			end
		end
		local _ = i
	end
	return false
end

-- Where a bend's braking boards stand (50, 100 and 150 short of it, on its outside): behind the
-- armco, or behind the tyre wall where the corner before's gravel is still beside them. They're
-- solid, and one stood in the gravel stopped cars dead (2026-12-28).
function HubCircuit.brakeSpots(p: any): { { x: number, z: number, dx: number, dz: number, side: number } }
	local out = {}
	local side = HubCircuit.outsideOf(p)
	for _, back in { 50, 100, 150 } do
		local s = (p.s0 - lap.startS - back) % HubCircuit.LENGTH
		local x, z, dx, dz = HubCircuit.at(s)
		local off = if HubCircuit.trap(s, side) then HubCircuit.BARRIER + 7 else HubCircuit.BARRIER_STRAIGHT + 5
		table.insert(out, { x = x + -dz * side * off, z = z + dx * side * off, dx = dx, dz = dz, side = side })
	end
	return out
end

-- Which side (+1 right of the way cars go, -1 left) a bend's outside is.
function HubCircuit.outsideOf(p: any): number
	-- At its middle: the heading and the way out from its middle.
	local a = p.a0 + p.da / 2
	local sgn = if p.da >= 0 then 1 else -1
	local ox, oz = math.cos(a), math.sin(a)
	local dx, dz = -math.sin(a) * sgn, math.cos(a) * sgn
	local rx, rz = -dz, dx
	return if ox * rx + oz * rz > 0 then 1 else -1
end

-- The seats' spots in a stand (for client/HubCircuit's crowd): { x, y, z, fx, fz, row } where y
-- is the seat's top over the lawn.
function HubCircuit.seats(st: any, every: number?): { { number } }
	local out = {}
	local e = every or 2.6
	local rx, rz = -st.fz, st.fx -- along the stand (its right, looking at the track)
	local aisles = math.max(2, math.floor(st.w / 80))
	local seg = st.w / aisles
	for row = 0, st.rows - 1 do
		local back = 6 + row * HubCircuit.ROW_DEPTH + HubCircuit.ROW_DEPTH * 0.4
		local y = (row + 1) * HubCircuit.ROW_RISE + 1.1
		local a = -st.w / 2 + 2
		while a < st.w / 2 - 2 do
			local into = (a + st.w / 2) % seg
			if into > 4 and into < seg - 4 then
				table.insert(out, { st.x - st.fx * back + rx * a, y, st.z - st.fz * back + rz * a, st.fx, st.fz, row })
			end
			a += e
		end
	end
	return out
end

-- Whether (x, z) is clear for a tree (`r` its reach): off the lap and its gravel and barriers, the
-- paving, the stands, the tower, the podium and the way in, inside the cell.
local function treeClear(x: number, z: number, r: number): boolean
	if not inBox(x, z, HubCircuit.CELL, -(r + 4)) then
		return false
	end
	if lap:nearest(x, z) < HubCircuit.BARRIER + 30 + r then
		return false
	end
	local P = HubCircuit.PIT
	local boxes = HubCircuit.paved()
	table.insert(boxes, { P.gx0, P.gx1, P.gz0, P.gz1 })
	for _, b in boxes do
		if x > b[1] - r - 6 and x < b[2] + r + 6 and z > b[3] - r - 6 and z < b[4] + r + 6 then
			return false
		end
	end
	for _, st in HubCircuit.STANDS do
		local b = HubCircuit.standBox(st)
		if x > b[1] - r - 8 and x < b[2] + r + 8 and z > b[3] - r - 8 and z < b[4] + r + 30 then
			return false
		end
	end
	local W = HubCircuit.WAY
	if math.abs(x - W.x) < W.half + 20 + r and z < HubCircuit.MAIN_Z then
		return false
	end
	-- The Track Lab workshop and its forecourt (shared/TrackLab) sit in the infield.
	if Lab.inside(x, z, r + 8) then
		return false
	end
	return true
end
HubCircuit.treeClear = treeClear

-- The trees (client/HubCircuit plants them): a belt round the cell's edge, clumps on the infield
-- and in the corners' run-off land. { x, z, kind ("pine" | "oak"), scale }. Seeded: the same
-- every time.
local treeCache: { { any } }? = nil
function HubCircuit.trees(): { { any } }
	if treeCache then
		return treeCache
	end
	local out = {}
	local seed = 4417
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local C = HubCircuit.CELL
	local function add(x: number, z: number, big: boolean, lo: number?, hi: number?)
		local sc = if lo and hi then lo + rnd() * (hi - lo) elseif big then 1.3 + rnd() * 0.6 else 0.9 + rnd() * 0.5
		local r = 6.6 * sc
		if treeClear(x, z, r) then
			-- (The tall back row mostly pine: winter's bare oaks see through.)
			table.insert(out, { x, z, if rnd() < (if lo and lo >= 2 then 0.8 else 0.55) then "pine" else "oak", sc })
		end
	end
	-- The belt: three staggered rows just in from the kerbs, the back row tallest (so the land past
	-- the lap reads as woods, filling the view, not open field: Kegan's audit, 2026-12-23).
	for _, row in { { 22, 18, 2.2, 3.0 }, { 40, 22, 1.5, 2.2 }, { 58, 30, 1.2, 1.7 } } do
		local inset, stepAlong, lo, hi = row[1], row[2], row[3], row[4]
		for a = C.x0 + 20, C.x1 - 20, stepAlong do
			add(a + (rnd() - 0.5) * 8, C.z0 + inset + (rnd() - 0.5) * 6, true, lo, hi)
			add(a + (rnd() - 0.5) * 8, C.z1 - inset + (rnd() - 0.5) * 6, true, lo, hi)
		end
		for a = C.z0 + 20, C.z1 - 20, stepAlong do
			add(C.x0 + inset + (rnd() - 0.5) * 6, a + (rnd() - 0.5) * 8, true, lo, hi)
			add(C.x1 - inset + (rnd() - 0.5) * 6, a + (rnd() - 0.5) * 8, true, lo, hi)
		end
	end
	-- Clumps everywhere else that's clear: a loose grid, each spot a small group or none.
	for gx = C.x0 + 40, C.x1 - 40, 70 do
		for gz = C.z0 + 40, C.z1 - 40, 70 do
			if rnd() < 0.55 then
				local n = 2 + math.floor(rnd() * 4)
				for _ = 1, n do
					add(gx + (rnd() - 0.5) * 46, gz + (rnd() - 0.5) * 46, rnd() < 0.4)
				end
			end
		end
	end
	treeCache = out
	return out
end

-- The ten teams: name, colour, second colour (the garages, the transporters, the pit wall).
HubCircuit.TEAMS = {
	{ "BOLT RACING", "#ffd400", "#14213d" },
	{ "REDLINE ROCKETS", "#e53935", "#ffffff" },
	{ "COMET MOTORSPORT", "#1e88e5", "#ffffff" },
	{ "PISTON PIZZA GP", "#43a047", "#ff5252" },
	{ "APEX FOXES", "#ff6d00", "#14213d" },
	{ "SKIDDY SODA SPEED", "#3949ab", "#ffeb3b" },
	{ "NITRO NOODLES", "#fdd835", "#c62828" },
	{ "BLUE FLAME", "#00acc1", "#ffffff" },
	{ "GEARHEAD GP", "#8e24aa", "#b2ff59" },
	{ "VOLT RACING", "#212121", "#00e676" },
}

-- The team transporters in the paddock (client/HubCircuit draws them as the Raceway's detailed
-- trucks): { x, z, yaw, team }, noses toward the garages (-z), awnings on their +x side.
function HubCircuit.trucks(): { any }
	local D = HubCircuit.PADDOCK
	local out = {}
	for i = 1, 8 do
		local x = D.x0 + 30 + (i - 1) * 54
		if x > D.x1 - 24 then
			break
		end
		table.insert(out, { x = x, z = D.z1 - 35, yaw = 0, team = HubCircuit.TEAMS[i] })
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Building it (Roblox only).

function HubCircuit.build(parent: Instance, season: string?): Model
	local S = HubCircuit
	local M = Enum.Material
	local function hexc(h: string): Color3
		return Color3.fromHex(h)
	end
	local winter = season == "winter"
	local ASPHALT = hexc("#43474e")
	local PIT_ASPHALT = hexc("#52575f")
	local WHITE = hexc("#f4f4ef")
	local RED = hexc("#e0262f")
	local BLACK = hexc("#16181c")
	local CONCRETE = hexc("#d3cfc6")
	local CONCRETE_DARK = hexc("#a9a59b")
	local STEEL = hexc("#8e98a3")
	local STEEL_DARK = hexc("#4b555f")
	local NAVY = hexc("#13213d")
	local GOLD = hexc("#ffc531")
	local ORANGE = hexc("#ff8a00")
	local GLASS = hexc("#9fd3ff")
	local TYRE = hexc("#1c1c1c")
	local SEAT_A = hexc("#1e63c6")
	local SEAT_B = hexc("#e2453c")
	-- (Mown turf, a little greener than the meadow round it: the world's own sage, deepened.)
	-- (Winter's frosted a little paler, so the infield doesn't stop hard against the snow round it.)
	local LAWN = if winter then hexc("#bcc7ad") else hexc("#86a660")
	local LAWN2 = if winter then hexc("#c5cfb8") else hexc("#90af6a")
	local GRAVEL = if winter then hexc("#d8d2c4") else hexc("#d8c48e")
	local PAVING = hexc("#c6c1b8")
	local TEAMS = HubCircuit.TEAMS
	local SPONSORS = { "TURBO TACOS", "CARTOPIA", "VROOM COLA", "HUB CIRCUIT", "ZOOM OIL", "SPARKY PLUGS", "GRIP TIRES", "NITRO NOODLES" }

	local root = Instance.new("Model")
	root.Name = "HubCircuit"
	root.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- (The track, the stands' shells, the tower and the gantry stay loaded: seen from all over the
	-- hub. The dressing streams in and out with the rest of the world.)
	local detail = Instance.new("Model")
	detail.Name = "HubCircuitDetail"

	local function part(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = M.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if opts then
			for k, v in opts do
				(p :: any)[k] = v
			end
		end
		p.Parent = into
		return p
	end
	local function model(name: string, into: Instance): Model
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = into
		return m
	end
	local function yaw(dx: number, dz: number): number
		return math.atan2(dx, dz)
	end
	-- A flat piece: middle (x, z), running (dx, dz), len along, wid across, top at `top`.
	local function flat(into: Instance, name: string, x: number, z: number, dx: number, dz: number, len: number, wid: number, top: number, color: Color3, mat: Enum.Material?, collide: boolean?): BasePart?
		if len < 0.05 or wid < 0.05 then
			return nil
		end
		return part(into, name, Vector3.new(wid, 1, len), CFrame.new(x, top - 0.5, z) * CFrame.Angles(0, yaw(dx, dz), 0), color, { Material = mat or M.SmoothPlastic, CanCollide = collide ~= false })
	end
	-- A box between world x0..x1, z0..z1, y0..y1.
	local function box(into: Instance, name: string, x0: number, x1: number, z0: number, z1: number, y0: number, y1: number, color: Color3, opts: { [string]: any }?): BasePart?
		if x1 - x0 < 0.05 or z1 - z0 < 0.05 or y1 - y0 < 0.01 then
			return nil
		end
		return part(into, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, opts)
	end
	-- A flat right-angled triangle: the right angle at (px, pz), legs l1 along (ux, uz), l2 along
	-- (vx, vz), top at `top`.
	local function corner(into: Instance, name: string, px: number, pz: number, ux: number, uz: number, l1: number, vx: number, vz: number, l2: number, top: number, color: Color3, mat: Enum.Material?)
		if l1 < 0.05 or l2 < 0.05 then
			return
		end
		local u = Vector3.new(ux, 0, uz)
		local v = Vector3.new(vx, 0, vz)
		local xAxis = u:Cross(v).Unit
		local centre = Vector3.new(px, top - 0.5, pz) + v * (l2 / 2) + u * (l1 / 2)
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Anchored = true
		w.CanTouch = false
		w.CastShadow = false
		w.TopSurface = Enum.SurfaceType.Smooth
		w.BottomSurface = Enum.SurfaceType.Smooth
		w.Material = mat or M.SmoothPlastic
		w.Color = color
		w.Size = Vector3.new(1, l2, l1)
		w.CFrame = CFrame.fromMatrix(centre, xAxis, v, -u)
		w.Parent = into
	end
	-- A ring's piece between angles a and b round (cx, cz), radius r0 to r1: the block between the
	-- chords and (full) a triangle at each end so neighbours meet without gaps or overlaps.
	local function band(into: Instance, name: string, cx: number, cz: number, a: number, b: number, r0: number, r1: number, top: number, color: Color3, full: boolean, mat: Enum.Material?)
		local h = math.abs(b - a) / 2
		local m = (a + b) / 2
		local mx, mz = math.cos(m), math.sin(m)
		local sgn = if b >= a then 1 else -1
		local tx, tz = -mz * sgn, mx * sgn
		local cosH, sinH = math.cos(h), math.sin(h)
		local d0, d1 = r0 * cosH, r1 * cosH
		local inner = 2 * r0 * sinH
		local mid = (d0 + d1) / 2
		flat(into, name, cx + mx * mid, cz + mz * mid, tx, tz, inner, d1 - d0, top, color, mat)
		if full then
			local wide = (r1 - r0) * sinH
			for _, e in { -1, 1 } do
				local px, pz = cx + mx * d1 + tx * e * r0 * sinH, cz + mz * d1 + tz * e * r0 * sinH
				corner(into, name, px, pz, tx * e, tz * e, wide, -mx, -mz, d1 - d0, top, color, mat)
			end
		end
	end
	local SignText = require(script.Parent:WaitForChild("SignText")) :: any
	local StandBack = require(script.Parent:WaitForChild("StandBack")) :: any
	-- Lettering faces for the signs (Kegan, 2026-12-20: "font styles etc they look so bland"): each
	-- team and sponsor in its own face, all of them ones shared/SignText has measured.
	local function face(name: string, weight: Enum.FontWeight?): Font
		return Font.new(`rbxasset://fonts/families/{name}.json`, weight or Enum.FontWeight.Regular)
	end
	local FONT = {
		lucky = face("LuckiestGuy"),
		bangers = face("Bangers"),
		denk = face("DenkOne"),
		fredoka = face("FredokaOne"),
		marker = face("PermanentMarker"),
		michroma = face("Michroma"),
		oswald = face("Oswald", Enum.FontWeight.Bold),
		kalam = face("Kalam", Enum.FontWeight.Bold),
	}
	type Style = { font: Font?, grad: { Color3 }?, shadow: Color3? }
	-- Each team's and sponsor's lettering face.
	local LETTERS: { [string]: Font } = {
		["BOLT RACING"] = FONT.bangers,
		["REDLINE ROCKETS"] = FONT.michroma,
		["COMET MOTORSPORT"] = FONT.oswald,
		["PISTON PIZZA GP"] = FONT.fredoka,
		["APEX FOXES"] = FONT.denk,
		["SKIDDY SODA SPEED"] = FONT.lucky,
		["NITRO NOODLES"] = FONT.marker,
		["BLUE FLAME"] = FONT.bangers,
		["GEARHEAD GP"] = FONT.michroma,
		["VOLT RACING"] = FONT.oswald,
		["TURBO TACOS"] = FONT.bangers,
		["CARTOPIA"] = FONT.lucky,
		["VROOM COLA"] = FONT.kalam,
		["HUB CIRCUIT"] = FONT.lucky,
		["ZOOM OIL"] = FONT.michroma,
		["SPARKY PLUGS"] = FONT.fredoka,
		["GRIP TIRES"] = FONT.oswald,
	}
	-- A brand's look on a sign: its face, its colour shading lighter at the top, a dark drop shadow.
	-- (Dark lettering keeps its own colour, no shading: a gradient only greys it.)
	local function dark(c: Color3): boolean
		return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B < 0.35
	end
	local function brand(name: string, colour: Color3, shadow: Color3?): Style
		if dark(colour) then
			return { font = LETTERS[name] or FONT.lucky, shadow = shadow or BLACK }
		end
		return { font = LETTERS[name] or FONT.lucky, grad = { colour:Lerp(WHITE, 0.3), colour:Lerp(BLACK, 0.12) }, shadow = shadow or BLACK }
	end
	-- The circuit's own gold lettering.
	local GOLD_LOOK: Style = { font = FONT.lucky, grad = { hexc("#fff4b0"), hexc("#ffae00") }, shadow = hexc("#140d00") }
	-- Words on a sign's face (Kegan, 2026-12-20: "Signage detail pass"): kept clear of the edges
	-- by SignText.inset, centred (SignText.mark), and with `stroke` a real dark outline (UIStroke,
	-- thinner on small signs) rather than Roblox's one-pixel text stroke. style (optional): font
	-- (a FONT face; Luckiest Guy if none), grad (the letters' fill from top colour to bottom
	-- colour), shadow (a drop shadow of the letters in that colour, down and to the right).
	local function sign(board: BasePart, face: Enum.NormalId, text: string, canvas: Vector2, colour: Color3?, stroke: boolean?, maxDistance: number?, outline: Color3?, style: Style?): SurfaceGui
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = canvas
		gui.LightInfluence = 0
		if maxDistance then
			gui.MaxDistance = maxDistance
		end
		gui.Parent = board
		local font = (style and style.font) or FONT.lucky
		local line = if stroke then SignText.outline(canvas.Y, 5) else 0
		local drop = if style and style.shadow then math.max(2, math.floor(canvas.Y * 0.05 + 0.5)) else 0
		local px, py = SignText.inset(canvas.X, canvas.Y, nil, line + drop)
		local function label(name: string, dx: number, dy: number, fill: Color3, edge: Color3?, z: number): TextLabel
			local t = Instance.new("TextLabel")
			t.Name = name
			t.Size = UDim2.new(1, -px * 2, 1, -py * 2)
			t.Position = UDim2.fromOffset(px + dx, py + dy)
			t.BackgroundTransparency = 1
			t.Text = text
			t.TextScaled = true
			t.FontFace = font
			t.TextColor3 = fill
			t.ZIndex = z
			if edge and line > 0 then
				local u = Instance.new("UIStroke")
				u.Color = edge
				u.Thickness = line
				u.LineJoinMode = Enum.LineJoinMode.Round
				u.Parent = t
			end
			SignText.mark(t, font)
			return t
		end
		-- (The words first, so they're the SurfaceGui's first label; the shadow under them.)
		local t = label("Text", 0, 0, colour or WHITE, if stroke then outline or BLACK else nil, 2)
		if style and style.grad then
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, style.grad[1]), ColorSequenceKeypoint.new(1, style.grad[2]) })
			g.Rotation = 90
			g.Parent = t
			t.TextColor3 = WHITE -- (the gradient tints white to its own colours)
		end
		t.Parent = gui
		if style and style.shadow then
			label("Shadow", drop, drop, style.shadow, if stroke then style.shadow else nil, 1).Parent = gui
		end
		return gui
	end
	-- A sign box (the garages' team boards, the trackside boards, the lap record): a body `depth`
	-- deep, its face panel in `back` a little proud of it, a trim frame round the face in `trim`, and
	-- (glow) a lit strip under it. cf: the face's middle, its front looking down cf's -z. Returns the
	-- face panel (the words go on its Front) and the body.
	local function signBox(into: Instance, name: string, cf: CFrame, w: number, h: number, depth: number, body: Color3, back: Color3, trim: Color3, glow: Color3?): (BasePart, BasePart)
		local T = math.clamp(math.min(w, h) * 0.07, 0.2, 0.6) -- the trim's width
		local b = part(into, name .. "Body", Vector3.new(w, h, depth), cf * CFrame.new(0, 0, depth / 2), body, { Material = M.Metal, CanCollide = false })
		local f = part(into, name, Vector3.new(w - T * 2, h - T * 2, 0.2), cf * CFrame.new(0, 0, -0.1), back, { CanCollide = false })
		-- (The trim: along the top and bottom full width, the sides between them; just proud of the
		-- face so its edge reads as a frame.)
		for _, e in { -1, 1 } do
			part(into, name .. "Trim", Vector3.new(w, T, 0.35), cf * CFrame.new(0, e * (h - T) / 2, -0.175), trim, { Material = M.Metal, CanCollide = false })
			part(into, name .. "Trim", Vector3.new(T, h - T * 2, 0.35), cf * CFrame.new(e * (w - T) / 2, 0, -0.175), trim, { Material = M.Metal, CanCollide = false })
		end
		if glow then
			part(into, name .. "Glow", Vector3.new(w * 0.9, math.max(0.18, T * 0.6), 0.25), cf * CFrame.new(0, -h / 2 - math.max(0.18, T * 0.6) / 2, depth * 0.3), glow, { Material = M.Neon, CanCollide = false })
		end
		return f, b
	end
	-- A line of text on a board's SurfaceGui (the Best Lap board's rows: server/Raceway.showBoard
	-- writes Name1.., Time1.., Empty and the record's Value).
	local function line(into: Instance, name: string, text: string, pos: UDim2, size: UDim2, colour: Color3, align: Enum.TextXAlignment?): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = pos
		t.Size = size
		t.Text = text
		t.TextScaled = true
		t.FontFace = FONT.lucky
		t.TextColor3 = colour
		t.TextStrokeColor3 = NAVY
		t.TextStrokeTransparency = 0
		t.TextXAlignment = align or Enum.TextXAlignment.Center
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(t)
		t.Parent = into
		return t
	end
	local function board(p: BasePart, face: Enum.NormalId, ppu: number): SurfaceGui
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = ppu
		g.LightInfluence = 0
		g.MaxDistance = 1200
		g.Parent = p
		return g
	end

	local TOP = S.TOP
	local LAWN_TOP = S.LAWN_TOP
	local C = S.CELL

	-- ── The lawn: the whole cell mown in stripes (no meadow here, server/World) ──────────────────
	local lawn = model("Lawn", root)
	do
		local W = 54
		local n = math.ceil((C.x1 - C.x0) / W)
		local step = (C.x1 - C.x0) / n
		for k = 0, n - 1 do
			local x0 = C.x0 + k * step
			box(lawn, "Lawn", x0, x0 + step, C.z0, C.z1, LAWN_TOP - 1, LAWN_TOP, if k % 2 == 0 then LAWN else LAWN2, { Material = M.Grass })
		end
	end

	-- ── The track: asphalt, edge lines, kerbs, gravel, the start line ─────────────────────────────
	local track = model("Track", root)
	local kerbs = model("Kerbs", detail)
	local HALF, EDGE, KERB = S.HALF, S.EDGE, S.KERB
	for idx, p in S.PIECES do
		if p.kind == "arc" then
			local out = S.outsideOf(p)
			-- (out: +1 right of the way cars go. Outside of a bend is away from its middle.)
			local _ = out
			local n = math.max(2, math.ceil(math.abs(p.da) * (p.r + HALF) / 12))
			for k = 0, n - 1 do
				local a = p.a0 + p.da * k / n
				local b = p.a0 + p.da * (k + 1) / n
				band(track, "Asphalt", p.cx, p.cz, a, b, p.r - HALF, p.r + HALF, TOP, ASPHALT, true, M.Asphalt)
				band(track, "EdgeLine", p.cx, p.cz, a, b, p.r - EDGE, p.r - HALF, TOP, WHITE, false)
				band(track, "EdgeLine", p.cx, p.cz, a, b, p.r + HALF, p.r + EDGE, TOP, WHITE, false)
			end
			-- Kerbs both sides, in 4-stud blocks of red and white.
			local ro = p.r + EDGE + KERB
			local kn = math.max(2, math.ceil(math.abs(p.da) * ro / 4))
			for k = 0, kn - 1 do
				local a = p.a0 + p.da * k / kn
				local b = p.a0 + p.da * (k + 1) / kn
				local c = if k % 2 == 0 then RED else WHITE
				band(kerbs, "Kerb", p.cx, p.cz, a, b, p.r - EDGE - KERB, p.r - EDGE, S.KERB_TOP, c, false)
				band(kerbs, "Kerb", p.cx, p.cz, a, b, p.r + EDGE, p.r + EDGE + KERB, S.KERB_TOP, c, false)
			end
			-- The gravel trap round the outside (the outer radii), out to GRAVEL.
			local gn = math.max(2, math.ceil(math.abs(p.da) * (p.r + S.GRAVEL) / 20))
			for k = 0, gn - 1 do
				local a = p.a0 + p.da * k / gn
				local b = p.a0 + p.da * (k + 1) / gn
				band(track, "Gravel", p.cx, p.cz, a, b, p.r + EDGE + KERB, p.r + S.GRAVEL, S.GRAVEL_TOP, GRAVEL, true, M.Sand)
			end
		else
			local dx, dz = p.bx - p.ax, p.bz - p.az
			local len = math.sqrt(dx * dx + dz * dz)
			dx, dz = dx / len, dz / len
			local rx, rz = -dz, dx
			-- The main straight is cut at the start line (the chequers); pieces of at most 180.
			local cuts = { 0, len }
			if idx == 2 then
				local s = (S.START.x - p.ax) * dx + (S.START.z - p.az) * dz
				cuts = { 0, s - 2, s + 2, len }
			end
			for ci = 1, #cuts - 1 do
				local from, to = cuts[ci], cuts[ci + 1]
				local chequer = idx == 2 and ci == 2
				local pieces = math.max(1, math.ceil((to - from) / 180))
				for q = 0, pieces - 1 do
					local s0 = from + (to - from) * q / pieces
					local s1 = from + (to - from) * (q + 1) / pieces
					local sm = (s0 + s1) / 2
					local x, z = p.ax + dx * sm, p.az + dz * sm
					if chequer then
						for row = 0, 1 do
							for col = 0, 19 do
								local off = -HALF + 1 + col * 2
								local along = s0 + 1 + row * 2
								local white = (row + col) % 2 == 0
								flat(track, "StartLine", p.ax + dx * along + rx * off, p.az + dz * along + rz * off, dx, dz, 2, 2, TOP, if white then WHITE else BLACK)
							end
						end
					else
						flat(track, "Asphalt", x, z, dx, dz, s1 - s0, HALF * 2, TOP, ASPHALT, M.Asphalt)
					end
					for _, side in { -1, 1 } do
						local o = side * (HALF + S.LINE / 2)
						flat(track, "EdgeLine", x + rx * o, z + rz * o, dx, dz, s1 - s0, S.LINE, TOP, WHITE)
					end
				end
			end
			-- Kerbs running on 12 studs past the bends either end (not on the pit side of the main
			-- straight, where the pit lane's apron meets it).
			local prev = S.PIECES[(idx - 2) % #S.PIECES + 1]
			local nextP = S.PIECES[idx % #S.PIECES + 1]
			for _, e in { { 0, 12 }, { len - 12, len } } do
				for k = 0, 2 do
					local s0 = e[1] + (e[2] - e[1]) * k / 3
					local s1 = e[1] + (e[2] - e[1]) * (k + 1) / 3
					local sm = (s0 + s1) / 2
					local c = if k % 2 == 0 then WHITE else RED
					for _, side in { -1, 1 } do
						local o = side * (EDGE + KERB / 2)
						flat(kerbs, "Kerb", p.ax + dx * sm + rx * o, p.az + dz * sm + rz * o, dx, dz, s1 - s0, KERB, S.KERB_TOP, c)
					end
				end
			end
			-- The gravel carried on along the straight past a bend (60 after, 20 before), on the
			-- side the bend's outside is; after the kerb's 12 studs it starts at the line.
			for _, run in { { 0, math.min(60, len), S.outsideOf(prev) }, { math.max(0, len - 20), len, S.outsideOf(nextP) } } do
				local s0, s1, side = run[1], run[2], run[3]
				if s1 - s0 > 1 then
					local k0 = if s0 < 12 then 12 else s0
					local k1 = if s1 > len - 12 then len - 12 else s1
					-- Beside the kerbs: from the kerb out; past them: from the line out.
					local function gravel(a: number, b: number, inner: number)
						if b - a < 0.5 then
							return
						end
						local off = side * (inner + (S.GRAVEL - inner) / 2)
						local sm = (a + b) / 2
						flat(track, "Gravel", p.ax + dx * sm + rx * off, p.az + dz * sm + rz * off, dx, dz, b - a, S.GRAVEL - inner, S.GRAVEL_TOP, GRAVEL, M.Sand)
					end
					gravel(s0, math.min(s1, 12), EDGE + KERB)
					gravel(k0, k1, EDGE)
					gravel(math.max(s0, len - 12), s1, EDGE + KERB)
				end
			end
		end
	end
	-- The grid's slots: an open white box for each car, its number beside it.
	for i, g in S.GRID do
		local y = TOP + 0.06
		local d, w, t = 16, 12, 0.6
		-- (The box's front bar across, its sides back toward +x.)
		box(track, "GridBar", g.x - d / 2 - t / 2, g.x - d / 2 + t / 2, g.z - w / 2, g.z + w / 2, TOP - 0.2, y, WHITE, { CanCollide = false })
		for _, k in { -1, 1 } do
			box(track, "GridSide", g.x - d / 2 + t / 2, g.x - d / 2 + d * 0.6, g.z + k * (w / 2 - t / 2) - t / 2, g.z + k * (w / 2 - t / 2) + t / 2, TOP - 0.2, y, WHITE, { CanCollide = false })
		end
		local numZ = if g.z < S.MAIN_Z then g.z - 9.5 else g.z + 9.5
		local num = box(track, "GridNumber", g.x - d / 2 + 0.5, g.x - d / 2 + 5.5, numZ - 2.5, numZ + 2.5, TOP - 0.2, y, WHITE, { CanCollide = false, Transparency = 1 }) :: BasePart
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.CanvasSize = Vector2.new(120, 120)
		gui.LightInfluence = 1
		gui.MaxDistance = 220
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Text = tostring(i)
		l.TextScaled = true
		l.TextColor3 = WHITE
		l.Font = Enum.Font.LuckiestGuy
		l.Rotation = 90
		SignText.mark(l, "LuckiestGuy")
		l.Parent = gui
		gui.Parent = num
	end

	-- ── The pit lane, its wall, aprons and garages ───────────────────────────────────────────────
	local pits = model("Pits", root)
	local P = S.PIT
	local mainEdge = S.MAIN_Z + EDGE
	box(pits, "PitLane", P.x0, P.x1, P.lane0, P.lane1, TOP - 1, TOP, PIT_ASPHALT, { Material = M.Asphalt })
	-- The aprons: from the track's edge line to the lane, either end (asphalt, chevrons painted).
	box(pits, "PitApron", P.x1, P.x1 + P.apron, mainEdge, P.lane1, TOP - 1, TOP, PIT_ASPHALT, { Material = M.Asphalt })
	box(pits, "PitApron", P.x0 - P.apron, P.x0, mainEdge, P.lane1, TOP - 1, TOP, PIT_ASPHALT, { Material = M.Asphalt })
	-- The pit wall between the lane and the track, the aprons' strips under it.
	box(pits, "PitWallBase", P.x0, P.x1, mainEdge, P.lane0, TOP - 1, TOP, CONCRETE_DARK, { Material = M.Concrete })
	box(pits, "PitWall", P.x0 + 2, P.x1 - 2, P.wall - 1, P.wall + 1, TOP, TOP + 4.2, CONCRETE, { Material = M.Concrete, CanCollide = true })
	box(pits, "PitWallCap", P.x0 + 2, P.x1 - 2, P.wall - 1.2, P.wall + 1.2, TOP + 4.2, TOP + 4.6, WHITE, { Material = M.Concrete })
	-- Red and white blocks along the wall's track face; its catch fence on top.
	do
		local n = math.floor((P.x1 - P.x0 - 4) / 10)
		for k = 0, n - 1 do
			local x0 = P.x0 + 2 + k * 10
			box(pits, "PitWallStripe", x0, x0 + 10, P.wall - 1.1, P.wall - 1, TOP + 1, TOP + 3.6, if k % 2 == 0 then RED else WHITE, { CanCollide = false })
		end
		local fence = model("PitFence", detail)
		local h = 9
		for k = 0, math.floor((P.x1 - P.x0 - 4) / 12) do
			local x = P.x0 + 2 + k * 12
			part(fence, "FencePost", Vector3.new(0.6, h, 0.6), CFrame.new(x, TOP + 4.6 + h / 2, P.wall), STEEL_DARK, { Material = M.Metal })
		end
		part(fence, "FenceMesh", Vector3.new(P.x1 - P.x0 - 4, h - 1, 0.12), CFrame.new((P.x0 + P.x1) / 2, TOP + 4.6 + h / 2 + 0.3, P.wall), STEEL, { Material = M.DiamondPlate, Transparency = 0.7, CanCollide = false })
		part(fence, "FenceRail", Vector3.new(P.x1 - P.x0 - 4, 0.3, 0.3), CFrame.new((P.x0 + P.x1) / 2, TOP + 4.6 + h - 0.2, P.wall), STEEL_DARK, { Material = M.Metal })
	end
	-- Lane paint: the fast lane's line, each team's box in front of its garage, the speed limit.
	local paint = model("PitPaint", root)
	local LP = 0.06
	box(paint, "PitLine", P.x0, P.x1, P.fast - 0.4, P.fast + 0.4, TOP - 0.2, TOP + LP, WHITE, { CanCollide = false })
	local gw = (P.gx1 - P.gx0) / 10
	for i = 1, 10 do
		local t = TEAMS[i]
		local gx0 = P.gx0 + (i - 1) * gw
		local col = hexc(t[2])
		-- The box: a coloured outline in the working lane.
		box(paint, "PitBox", gx0 + 4, gx0 + gw - 4, P.lane1 - 1, P.lane1 - 0.2, TOP - 0.2, TOP + LP, col, { CanCollide = false })
		box(paint, "PitBox", gx0 + 4, gx0 + 4.8, P.fast + 1.5, P.lane1 - 1, TOP - 0.2, TOP + LP, col, { CanCollide = false })
		box(paint, "PitBox", gx0 + gw - 4.8, gx0 + gw - 4, P.fast + 1.5, P.lane1 - 1, TOP - 0.2, TOP + LP, col, { CanCollide = false })
	end
	for _, x in { P.x1 - 12, P.x0 + 12 } do
		local limit = box(paint, "PitLimit", x - 6, x + 6, P.lane0 + 2, P.fast - 2, TOP - 0.2, TOP + LP, WHITE, { CanCollide = false, Transparency = 1 }) :: BasePart
		local g = sign(limit, Enum.NormalId.Top, "PIT 50", Vector2.new(200, 200), WHITE) -- (square, as the paint is: turned on its side, a wider canvas cut both ends off)
		;(g:FindFirstChild("Text") :: TextLabel).Rotation = 90
	end
	-- The garages: one building, ten bays open onto the lane, each team's colours and name.
	local garages = model("Garages", root)
	local GH = 16
	box(garages, "GarageFloor", P.gx0, P.gx1, P.gz0, P.gz1, TOP - 1, TOP + 0.2, CONCRETE, { Material = M.Concrete })
	box(garages, "GarageBack", P.gx0, P.gx1, P.gz1 - 1.6, P.gz1, TOP + 0.2, TOP + GH, CONCRETE_DARK, { Material = M.Concrete })
	box(garages, "GarageRoof", P.gx0 - 1, P.gx1 + 1, P.gz0 - 3, P.gz1 + 0.5, TOP + GH, TOP + GH + 1.6, WHITE, { Material = M.Concrete, CastShadow = true })
	-- On the roof: a parapet round it, seams along it, the teams' air-con units over their bays.
	do
		local RY = TOP + GH + 1.6
		box(garages, "RoofParapet", P.gx0 - 1, P.gx1 + 1, P.gz1 - 0.5, P.gz1 + 0.5, RY, RY + 1.4, CONCRETE_DARK, { Material = M.Concrete })
		for _, e in { P.gx0 - 1, P.gx1 } do
			box(garages, "RoofParapet", e, e + 1, P.gz0 - 3, P.gz1 - 0.5, RY, RY + 1.4, CONCRETE_DARK, { Material = M.Concrete })
		end
		local x = P.gx0 + 6
		while x < P.gx1 - 4 do
			box(garages, "RoofSeam", x - 0.2, x + 0.2, P.gz0 - 2.6, P.gz1 - 0.5, RY, RY + 0.3, CONCRETE_DARK, { Material = M.Metal, CanCollide = false })
			x += 8
		end
		local gw = (P.gx1 - P.gx0) / 10
		for i = 0, 9 do
			local cx = P.gx0 + (i + 0.5) * gw
			local cz = P.gz1 - 9
			box(garages, "AirCon", cx - 3, cx + 3, cz - 2.5, cz + 2.5, RY, RY + 3, hexc("#cfd4d8"), { Material = M.Metal })
			box(garages, "AirConGrille", cx - 2.6, cx + 2.6, cz - 2.55, cz - 2.5, RY + 0.4, RY + 2.6, STEEL_DARK, { Material = M.Metal, CanCollide = false })
			part(garages, "AirConFan", Vector3.new(0.3, 3.6, 3.6), CFrame.new(cx, RY + 3.15, cz) * CFrame.Angles(0, 0, math.pi / 2), STEEL_DARK, { Shape = Enum.PartType.Cylinder, Material = M.Metal, CanCollide = false })
		end
	end
	box(garages, "GarageFascia", P.gx0 - 1, P.gx1 + 1, P.gz0 - 3.4, P.gz0 - 3, TOP + GH - 2.4, TOP + GH + 1.6, NAVY, { CanCollide = false })
	local gDetail = model("GarageDetail", detail)
	for i = 0, 10 do
		local x = P.gx0 + i * gw
		box(garages, "GarageWall", x - 0.8, x + 0.8, P.gz0, P.gz1 - 1.6, TOP + 0.2, TOP + GH, CONCRETE, { Material = M.Concrete, CanCollide = true })
	end
	for i = 1, 10 do
		local t = TEAMS[i]
		local col, col2 = hexc(t[2]), hexc(t[3])
		local gx0 = P.gx0 + (i - 1) * gw
		local mx = gx0 + gw / 2
		-- The back wall in the team's colours, their name over the door, a roller door rolled up.
		box(gDetail, "TeamWall", gx0 + 0.8, gx0 + gw - 0.8, P.gz1 - 1.8, P.gz1 - 1.6, TOP + 2, TOP + GH - 2, col, { CanCollide = false })
		box(gDetail, "TeamStripe", gx0 + 0.8, gx0 + gw - 0.8, P.gz1 - 1.9, P.gz1 - 1.8, TOP + 6, TOP + 7.2, col2, { CanCollide = false })
		-- The team's board on the fascia: a sign box in their colours, white trim, a lit strip in
		-- their second colour under it.
		local nameFace = signBox(gDetail, "TeamName", CFrame.lookAt(Vector3.new(mx, TOP + GH - 0.4, P.gz0 - 4.6), Vector3.new(mx, TOP + GH - 0.4, P.gz0 - 10)), gw - 5, 4.4, 1.2, NAVY, col, WHITE, col2)
		sign(nameFace, Enum.NormalId.Front, t[1], Vector2.new(648, 76), col2, true, 400, if dark(col2) then WHITE else col:Lerp(BLACK, 0.7), brand(t[1], col2, col:Lerp(BLACK, 0.75)))
		box(gDetail, "DoorRoll", gx0 + 0.8, gx0 + gw - 0.8, P.gz0 + 0.2, P.gz0 + 2.2, TOP + GH - 2.4, TOP + GH, STEEL, { Material = M.Metal, CanCollide = false })
		box(gDetail, "DoorStripe", gx0 + 1.6, gx0 + gw - 1.6, P.gz0 + 0.05, P.gz0 + 0.2, TOP + GH - 2, TOP + GH - 0.8, col, { CanCollide = false })
		-- Inside: tool chests along the side wall, tyre stacks, a car lift with a spare wing on it,
		-- a monitor gantry, team flag.
		box(gDetail, "ToolChest", gx0 + 1.6, gx0 + 4.4, P.gz0 + 10, P.gz0 + 22, TOP + 0.2, TOP + 4.6, col, { Material = M.Metal })
		box(gDetail, "ToolTop", gx0 + 1.5, gx0 + 4.5, P.gz0 + 9.9, P.gz0 + 22.1, TOP + 4.6, TOP + 4.9, STEEL, { Material = M.Metal })
		for d = 0, 3 do
			box(gDetail, "Drawer", gx0 + 4.4, gx0 + 4.5, P.gz0 + 10.5, P.gz0 + 21.5, TOP + 0.8 + d * 1, TOP + 1.5 + d * 1, col:Lerp(BLACK, 0.25), { CanCollide = false })
		end
		for s = 0, 1 do
			for k = 0, 3 do
				part(gDetail, "Tyre", Vector3.new(1.6, 3.2, 3.2), CFrame.new(gx0 + gw - 3.4 - s * 3.6, TOP + 1 + k * 1.6, P.gz1 - 6) * CFrame.Angles(0, 0, math.pi / 2), TYRE, { Shape = Enum.PartType.Cylinder, Material = M.Rubber })
			end
			part(gDetail, "TyreBlanket", Vector3.new(0.2, 3.4, 3.4), CFrame.new(gx0 + gw - 3.4 - s * 3.6, TOP + 1 + 3 * 1.6 + 0.9, P.gz1 - 6) * CFrame.Angles(0, 0, math.pi / 2), col, { Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
		box(gDetail, "Lift", mx - 4, mx + 4, P.gz0 + 12, P.gz0 + 28, TOP + 0.2, TOP + 0.8, STEEL_DARK, { Material = M.DiamondPlate })
		box(gDetail, "LiftArm", mx - 4.4, mx - 3.6, P.gz0 + 14, P.gz0 + 26, TOP + 0.8, TOP + 1.6, hexc("#ffd400"), { Material = M.Metal })
		box(gDetail, "LiftArm", mx + 3.6, mx + 4.4, P.gz0 + 14, P.gz0 + 26, TOP + 0.8, TOP + 1.6, hexc("#ffd400"), { Material = M.Metal })
		box(gDetail, "SpareWing", mx - 5, mx + 5, P.gz0 + 30, P.gz0 + 33, TOP + 2.6, TOP + 3.2, col, {})
		for _, k in { -1, 1 } do
			box(gDetail, "WingStand", mx + k * 4 - 0.3, mx + k * 4 + 0.3, P.gz0 + 31.2, P.gz0 + 31.8, TOP + 0.2, TOP + 2.6, STEEL_DARK, { Material = M.Metal })
		end
		box(gDetail, "MonitorPole", mx + 6, mx + 6.6, P.gz0 + 2, P.gz0 + 2.6, TOP + 0.2, TOP + 8, STEEL_DARK, { Material = M.Metal })
		box(gDetail, "Monitor", mx + 4.6, mx + 8, P.gz0 + 2.6, P.gz0 + 2.9, TOP + 6, TOP + 8.2, BLACK, { CanCollide = false })
		box(gDetail, "MonitorScreen", mx + 4.8, mx + 7.8, P.gz0 + 2.5, P.gz0 + 2.6, TOP + 6.2, TOP + 8, hexc("#3ea0ff"), { Material = M.Neon, CanCollide = false })
	end

	-- ── The Best Lap board on the garages' roof, facing the main straight and the grandstand ──────
	-- (server/Raceway.showBoard writes it: BestLaps and its Rows, straight under the root.)
	do
		local roofTop = TOP + GH + 1.6
		local bx, bz = -1300, 990
		local by = roofTop + 8 + 10 -- the screen's middle
		local hy0, hy1 = by - 11.5, by + 16.5 -- the housing's bottom and top
		local hz0, hz1 = bz + 0.8, bz + 3.8 -- its front (the screen's back) and back
		local GOLDT = hexc("#ffc531")
		-- The housing: a deep dark cabinet, red trim round its front, a lit corner at each corner.
		box(garages, "BestLapsHousing", bx - 28, bx + 28, hz0, hz1, hy0, hy1, hexc("#1b2233"), { Material = M.Metal, CanCollide = false, CastShadow = true })
		for _, e in { -1, 1 } do
			box(garages, "BestLapsTrim", bx - 28, bx + 28, hz0 - 0.4, hz0, if e < 0 then hy0 else hy1 - 0.8, if e < 0 then hy0 + 0.8 else hy1, RED, { Material = M.Metal, CanCollide = false })
			box(garages, "BestLapsTrim", bx + e * 27.6 - 0.4, bx + e * 27.6 + 0.4, hz0 - 0.4, hz0, hy0 + 0.8, hy1 - 0.8, RED, { Material = M.Metal, CanCollide = false })
			for _, f in { -1, 1 } do
				local cy = if f < 0 then hy0 + 0.4 else hy1 - 0.4
				box(garages, "BestLapsCorner", bx + e * 27.6 - 0.5, bx + e * 27.6 + 0.5, hz0 - 0.7, hz0 - 0.4, cy - 0.5, cy + 0.5, hexc("#ffe27a"), { Material = M.Neon, CanCollide = false })
			end
		end
		-- The screen (its rows: server/Raceway.showBoard), a gold bezel round it.
		local screen = part(root, "BestLaps", Vector3.new(50, 20, 1.6), CFrame.lookAt(Vector3.new(bx, by, bz), Vector3.new(bx, by, bz - 1)), hexc("#0b1226"), { CanCollide = false })
		for _, e in { -1, 1 } do
			box(garages, "BestLapsBezel", bx - 25.4, bx + 25.4, bz - 0.9, bz + 0.8, by + e * 10.2 - 0.2, by + e * 10.2 + 0.2, GOLDT, { Material = M.Metal, CanCollide = false })
			box(garages, "BestLapsBezel", bx + e * 25.2 - 0.2, bx + e * 25.2 + 0.2, bz - 0.9, bz + 0.8, by - 10, by + 10, GOLDT, { Material = M.Metal, CanCollide = false })
		end
		-- The header bar over the screen: the board's name, white on red.
		local header = box(garages, "BestLapsHeader", bx - 25, bx + 25, hz0 - 0.6, hz0, by + 11.2, by + 15.4, RED, { CanCollide = false }) :: BasePart
		sign(header, Enum.NormalId.Front, "🏁 BEST LAPS 🏁", Vector2.new(1000, 84), WHITE, true, 1500, hexc("#4a0610"), { font = FONT.lucky, grad = { WHITE, hexc("#ffd2d2") }, shadow = hexc("#2a0306") })
		box(garages, "BestLapsHeaderGlow", bx - 23, bx + 23, hz0 - 0.5, hz0, by + 10.5, by + 10.8, hexc("#ff6b75"), { Material = M.Neon, CanCollide = false })
		-- Two lamps on arms over the top, lighting the screen.
		for _, e in { -1, 1 } do
			local x = bx + e * 16
			box(garages, "BestLapsLampArm", x - 0.3, x + 0.3, hz0 - 3.5, hz0 + 1, hy1, hy1 + 0.6, STEEL_DARK, { Material = M.Metal, CanCollide = false })
			box(garages, "BestLapsLamp", x - 1.4, x + 1.4, hz0 - 4.5, hz0 - 2.5, hy1 - 0.4, hy1 + 1, STEEL_DARK, { Material = M.Metal, CanCollide = false })
			box(garages, "BestLapsLampLens", x - 1.2, x + 1.2, hz0 - 4.3, hz0 - 2.7, hy1 - 0.5, hy1 - 0.4, hexc("#fff6d8"), { Material = M.Neon, CanCollide = false })
		end
		-- The stand: two steel legs on base plates on the roof, braced, under the housing.
		for _, e in { -1, 1 } do
			local x = bx + e * 20
			box(garages, "BestLapsLeg", x - 0.8, x + 0.8, bz + 1.5, bz + 3.1, roofTop, hy0, STEEL_DARK, { Material = M.Metal })
			box(garages, "BestLapsFoot", x - 1.6, x + 1.6, bz + 0.7, bz + 3.9, roofTop, roofTop + 0.4, STEEL, { Material = M.Metal })
		end
		do
			local h = hy0 - roofTop - 1.2
			local len = math.sqrt(38.4 ^ 2 + h ^ 2)
			local ang = math.atan2(h, 38.4)
			for k, e in { 1, -1 } do
				local z = bz + 2.3 + (k - 1.5) * 0.9
				part(garages, "BestLapsBrace", Vector3.new(len, 0.5, 0.5), CFrame.new(bx, roofTop + 0.6 + h / 2, z) * CFrame.Angles(0, 0, e * ang), STEEL, { Material = M.Metal, CanCollide = false })
			end
		end
		-- A catwalk along the bottom of the screen, with its rail.
		box(garages, "BestLapsCatwalk", bx - 27, bx + 27, bz - 2.2, hz0, hy0 - 0.4, hy0, STEEL, { Material = M.DiamondPlate, CanCollide = false })
		box(garages, "BestLapsRail", bx - 27, bx + 27, bz - 2.2, bz - 1.9, hy0 + 2.8, hy0 + 3.1, STEEL_DARK, { Material = M.Metal, CanCollide = false })
		for k = 0, 6 do
			local x = bx - 27 + 0.15 + k * (54 - 0.3) / 6
			box(garages, "BestLapsRailPost", x - 0.15, x + 0.15, bz - 2.2, bz - 1.9, hy0, hy0 + 2.8, STEEL_DARK, { Material = M.Metal, CanCollide = false })
		end
		local bg = board(screen, Enum.NormalId.Front, 12)
		bg.MaxDistance = 1500
		local rows = Instance.new("Frame")
		rows.Name = "Rows"
		rows.BackgroundTransparency = 1
		rows.Position = UDim2.fromScale(0.05, 0.07)
		rows.Size = UDim2.fromScale(0.9, 0.86)
		rows.Parent = bg
		local TOPN = 8
		for i = 1, TOPN do
			local y = (i - 1) / TOPN
			line(rows, `Name{i}`, "", UDim2.fromScale(0, y), UDim2.fromScale(0.7, 1 / TOPN * 0.9), WHITE, Enum.TextXAlignment.Left)
			line(rows, `Time{i}`, "", UDim2.fromScale(0.7, y), UDim2.fromScale(0.3, 1 / TOPN * 0.9), WHITE, Enum.TextXAlignment.Right)
		end
		line(rows, "Empty", "No laps yet: be the first!", UDim2.fromScale(0, 0.4), UDim2.fromScale(1, 0.2), hexc("#c6d7ee"))
	end

	-- ── The start gantry over the line (server/HubEvents lights it: Light1..5 face the grid) ──────
	do
		local g = model("Gantry", root)
		local x = S.START.x
		local zS = S.MAIN_Z - S.EDGE - 6.5 -- the grandstand side (between the edge line and its wall)
		local zN = P.wall -- on the pit wall
		local H = 26
		for _, z in { zS, zN } do
			part(g, "Tower", Vector3.new(3.8, H + 6, 3.8), CFrame.new(x, TOP + (H + 6) / 2, z), STEEL_DARK, { Material = M.Metal, CanCollide = true, CastShadow = true })
			part(g, "Cap", Vector3.new(4.4, 1, 4.4), CFrame.new(x, TOP + H + 6.5, z), RED)
			part(g, "Foot", Vector3.new(5.4, 1, 5.4), CFrame.new(x, TOP + 0.5, z), CONCRETE, { Material = M.Concrete })
		end
		local span = zN - zS
		local mid = (zS + zN) / 2
		local beam = part(g, "Beam", Vector3.new(3, 7, span + 4), CFrame.new(x, TOP + H, mid), RED, { CastShadow = true })
		-- The grid's side (+x) reads the circuit's name, the far side FINISH.
		sign(beam, Enum.NormalId.Right, "HUB CIRCUIT", Vector2.new(720, 84), WHITE, true, nil, hexc("#5a0a10"), { font = FONT.lucky, grad = { WHITE, hexc("#ffd2d2") }, shadow = hexc("#3a0508") })
		sign(beam, Enum.NormalId.Left, "🏁 FINISH 🏁", Vector2.new(720, 84), WHITE, true, nil, hexc("#5a0a10"), { font = FONT.lucky, grad = { WHITE, hexc("#ffd2d2") }, shadow = hexc("#3a0508") })
		part(g, "LightBar", Vector3.new(3.4, 5, 30), CFrame.new(x, TOP + H - 6, mid), NAVY, { Material = M.Metal })
		for i = 1, 5 do
			for _, side in { 1, -1 } do
				local name = if side > 0 then `Light{i}` else `LightB{i}`
				for row = 0, 1 do
					-- (Unlit: the colour server/HubEvents uses for off.)
					part(g, name, Vector3.new(0.6, 2, 2), CFrame.new(x + side * 1.9, TOP + H - 6 + (row - 0.5) * 2.4, mid - (i - 3) * 5.6), hexc("#3a0d12"), { Shape = Enum.PartType.Cylinder, Material = M.Neon, CanCollide = false })
				end
			end
		end
		-- The lap record on a board off the pit-wall tower, over the pit lane, facing the grid (+x).
		-- (A sign box: navy face, gold trim, a red lit strip under it; two arms off the tower.)
		local at = Vector3.new(x + 0.6, TOP + 20, zN + 9.5)
		local rec = signBox(g, "Record", CFrame.lookAt(at, at + Vector3.new(1, 0, 0)), 14, 6.4, 1.2, STEEL_DARK, NAVY, GOLD, RED)
		for _, dy in { -1.8, 1.8 } do
			part(g, "RecordArm", Vector3.new(0.5, 0.5, 2), CFrame.new(x, TOP + 20 + dy, zN + 2.4), STEEL_DARK, { Material = M.Metal, CanCollide = false })
		end
		local rg = board(rec, Enum.NormalId.Front, 20)
		line(rg, "Title", "LAP RECORD", UDim2.fromScale(0.06, 0.08), UDim2.fromScale(0.88, 0.34), GOLD)
		line(rg, "Value", "SET IT!", UDim2.fromScale(0.06, 0.48), UDim2.fromScale(0.88, 0.42), WHITE)
	end

	-- ── The control tower behind the garages, over the line ──────────────────────────────────────
	do
		local T = S.TOWER
		local tw = model("ControlTower", root)
		local x0, x1, z0, z1 = T.x - T.w / 2, T.x + T.w / 2, T.z - T.d / 2, T.z + T.d / 2
		local floors = 4
		local FH = 11
		for f = 0, floors - 1 do
			local y0 = TOP + f * FH
			box(tw, "Floor", x0, x1, z0, z1, y0, y0 + 1, CONCRETE, { Material = M.Concrete })
			box(tw, "Glass", x0 + 0.6, x1 - 0.6, z0 + 0.6, z1 - 0.6, y0 + 1, y0 + FH, GLASS, { Material = M.Glass, Transparency = 0.6, Reflectance = 0.08 })
			for _, x in { x0, x1 } do
				box(tw, "Pillar", x - 0.8, x + 0.8, z0 - 0.8, z0 + 0.8, y0, y0 + FH, WHITE, { Material = M.Concrete })
				box(tw, "Pillar", x - 0.8, x + 0.8, z1 - 0.8, z1 + 0.8, y0, y0 + FH, WHITE, { Material = M.Concrete })
			end
			-- A balcony on the track side of each upper floor.
			if f > 0 then
				box(tw, "Balcony", x0 - 1, x1 + 1, z0 - 4, z0, y0, y0 + 0.8, WHITE, { Material = M.Concrete })
				box(tw, "BalconyRail", x0 - 1, x1 + 1, z0 - 4, z0 - 3.6, y0 + 0.8, y0 + 4, STEEL, { Material = M.Metal, Transparency = 0.2 })
			end
		end
		-- What's inside, through the glass: a core of lifts at the back of each floor, ceiling lights,
		-- and what the floor is for: the pit office, timing, race control and the commentators, each
		-- desk along the track side. (Streams with the dressing: too small to see from the hub.)
		local rooms = model("TowerRooms", detail)
		local cx = (x0 + x1) / 2
		local INSIDE = { CanCollide = false, CanQuery = false }
		local function thing(name: string, size: Vector3, x: number, y: number, z: number, c: Color3, mat: Enum.Material?)
			part(rooms, name, size, CFrame.new(x, y, z), c, { CanCollide = false, CanQuery = false, Material = mat or M.SmoothPlastic })
		end
		local WALLS = { hexc("#d9cfbc"), hexc("#c3d0d8"), hexc("#b9c4d2"), hexc("#e0cdb4") }
		local FLOORING = { hexc("#8a6a4a"), hexc("#59606a"), hexc("#3f4c5c"), hexc("#7a3e3a") }
		for f = 0, floors - 1 do
			local y = TOP + f * FH + 1 -- its floor
			local zb = z1 - 9 -- the core's face
			box(rooms, "TowerCarpet", x0 + 1, x1 - 1, z0 + 1, z1 - 1, y, y + 0.08, FLOORING[f + 1], { CanCollide = false, CanQuery = false, Material = M.Fabric })
			box(rooms, "TowerCore", x0 + 7, x1 - 7, zb, z1 - 1.2, y, y + FH - 1.1, WALLS[f + 1], INSIDE)
			for _, dx in { -3, 3 } do
				thing("LiftDoor", Vector3.new(4.2, 7.2, 0.15), cx + dx, y + 3.6, zb - 0.06, STEEL, M.Metal)
				thing("LiftSeam", Vector3.new(0.12, 7.2, 0.18), cx + dx, y + 3.6, zb - 0.07, STEEL_DARK)
			end
			for _, dx in { -9.5, 9.5 } do
				-- (Named so client/Reflections doesn't take them for street lamps.)
				thing("CeilingPanel", Vector3.new(8, 0.15, 3), cx + dx, y + FH - 1.2, z0 + 9, hexc("#e9dfc4"), M.Neon)
				thing("Planter", Vector3.new(1.6, 1.6, 1.6), cx + dx * 1.6, y + 0.85, zb - 2, WHITE)
				part(rooms, "PlanterLeaves", Vector3.new(3, 3, 3), CFrame.new(cx + dx * 1.6, y + 2.9, zb - 2), hexc("#3f6b3a"), { Shape = Enum.PartType.Ball, CanCollide = false, CanQuery = false, Material = M.Grass })
			end
			-- (A soft light of its own, so the floor reads through the glass at night.)
			local lit = part(rooms, "CeilingPanel", Vector3.new(3, 0.15, 3), CFrame.new(cx, y + FH - 1.2, z0 + 9), hexc("#e9dfc4"), { CanCollide = false, CanQuery = false, Material = M.Neon })
			local glowLight = Instance.new("PointLight")
			glowLight.Range, glowLight.Brightness, glowLight.Color, glowLight.Shadows = 18, 0.8, hexc("#ffe2b0"), false
			glowLight.Parent = lit
			if f == 0 then
				-- The pit office: a reception counter, two sofas, a table between them.
				thing("Counter", Vector3.new(12, 3.4, 2), cx, y + 1.7, zb - 6, hexc("#8a5a35"), M.Wood)
				thing("CounterTop", Vector3.new(12.6, 0.25, 2.6), cx, y + 3.5, zb - 6, NAVY)
				for _, sx in { -1, 1 } do
					thing("Sofa", Vector3.new(3, 1.5, 8), cx + sx * 14, y + 0.8, z0 + 9, hexc("#c23b36"), M.Fabric)
					thing("SofaBack", Vector3.new(1, 3.2, 8), cx + sx * 15.4, y + 1.6, z0 + 9, hexc("#c23b36"), M.Fabric)
					for _, az in { -1, 1 } do
						thing("SofaArm", Vector3.new(3.2, 2.3, 0.9), cx + sx * 14, y + 1.2, z0 + 9 + az * 4.3, hexc("#a8322e"), M.Fabric)
						thing("SofaCushion", Vector3.new(2.4, 0.5, 3.7), cx + sx * 13.6, y + 1.75, z0 + 9 + az * 1.9, hexc("#d2524c"), M.Fabric)
					end
					-- The low table: a top on four legs, a shelf under it, magazines on it.
					local tx, tz = cx + sx * 10.4, z0 + 9
					thing("SofaTable", Vector3.new(2.4, 0.22, 4), tx, y + 1.3, tz, hexc("#8a5a35"), M.Wood)
					thing("SofaTableShelf", Vector3.new(2, 0.14, 3.6), tx, y + 0.5, tz, hexc("#6e4628"), M.Wood)
					for _, lx in { -1, 1 } do
						for _, lz in { -1, 1 } do
							thing("SofaTableLeg", Vector3.new(0.22, 1.12, 0.22), tx + lx * 1, y + 0.63, tz + lz * 1.8, hexc("#6e4628"), M.Wood)
						end
					end
					thing("Magazine", Vector3.new(0.9, 0.08, 1.2), tx - 0.3, y + 1.45, tz - 0.8, WHITE)
					thing("Magazine", Vector3.new(0.9, 0.08, 1.2), tx + 0.3, y + 1.45, tz + 0.9, NAVY)
				end
			else
				-- A long desk facing the track, its screens and chairs.
				local n = if f == 3 then 3 else 5
				thing("TowerDesk", Vector3.new(32, 0.35, 3), cx, y + 2.9, z0 + 4, hexc("#c9b592"), M.Wood)
				thing("TowerDeskFront", Vector3.new(31.4, 2.7, 0.2), cx, y + 1.4, z0 + 2.9, STEEL_DARK)
				for k = 1, n do
					local x = cx - 15 + (k - 0.5) * 30 / n
					if f == 3 then
						-- The commentators: a microphone on its stalk each.
						thing("MicStalk", Vector3.new(0.18, 1.5, 0.18), x, y + 3.8, z0 + 4.2, STEEL_DARK, M.Metal)
						part(rooms, "Mic", Vector3.new(0.7, 0.7, 0.7), CFrame.new(x, y + 4.8, z0 + 4.2), hexc("#d8382f"), { Shape = Enum.PartType.Ball, CanCollide = false, CanQuery = false })
					else
						thing("MonitorStand", Vector3.new(0.4, 0.6, 0.2), x, y + 3.3, z0 + 3.6, STEEL_DARK, M.Metal)
						thing("MonitorFoot", Vector3.new(1.4, 0.1, 0.9), x, y + 3.12, z0 + 3.7, STEEL_DARK, M.Metal)
						thing("Monitor", Vector3.new(3.6, 2.1, 0.3), x, y + 4.4, z0 + 3.6, STEEL_DARK)
						thing("MonitorPicture", Vector3.new(3.3, 1.8, 0.1), x, y + 4.4, z0 + 3.8, if (k + f) % 2 == 0 then hexc("#4f8fc0") else hexc("#4fa07a"))
					end
					thing("Chair", Vector3.new(2, 0.4, 2), x, y + 1.9, z0 + 7, NAVY, M.Fabric)
					thing("ChairBack", Vector3.new(2, 2.4, 0.35), x, y + 3.2, z0 + 8, NAVY, M.Fabric)
					thing("ChairStem", Vector3.new(0.35, 1.7, 0.35), x, y + 0.9, z0 + 7, STEEL_DARK, M.Metal)
				end
				-- Timing's and race control's big wall screens beside the lifts; the commentators' shelf of cups.
				for _, sx in { -1, 1 } do
					if f == 3 then
						thing("CupShelf", Vector3.new(4.6, 0.3, 1.2), cx + sx * 9.6, y + 4.4, zb - 0.6, hexc("#8a5a35"), M.Wood)
						for q = -1, 1 do
							local qx = cx + sx * 9.6 + q * 1.4
							thing("CupPlinth", Vector3.new(0.6, 0.3, 0.6), qx, y + 4.7, zb - 0.6, STEEL_DARK)
							thing("CupStem", Vector3.new(0.18, 0.5, 0.18), qx, y + 5.1, zb - 0.6, GOLD, M.Metal)
							part(rooms, "CupBowl", Vector3.new(0.7, 0.75, 0.75), CFrame.new(qx, y + 5.65, zb - 0.6) * CFrame.Angles(0, 0, math.pi / 2), GOLD, { Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false, Material = M.Metal })
							thing("CupHandles", Vector3.new(1.1, 0.4, 0.12), qx, y + 5.7, zb - 0.6, GOLD, M.Metal)
						end
					else
						thing("WallScreen", Vector3.new(5, 3.4, 0.25), cx + sx * 9.6, y + 5.6, zb - 0.12, STEEL_DARK)
						thing("WallPicture", Vector3.new(4.6, 3, 0.1), cx + sx * 9.6, y + 5.6, zb - 0.28, if f == 1 then hexc("#3f7fae") else hexc("#b5863a"))
					end
				end
			end
		end
		local topY = TOP + floors * FH
		box(tw, "Roof", x0 - 2, x1 + 2, z0 - 2, z1 + 2, topY, topY + 1.6, WHITE, { Material = M.Concrete, CastShadow = true })
		-- A rail round the roof and a plant room with an aerial on it.
		for _, e in { { x0 - 2, x1 + 2, z1 + 1.6, z1 + 2 }, { x0 - 2, x0 - 1.6, z0 - 2, z1 + 2 }, { x1 + 1.6, x1 + 2, z0 - 2, z1 + 2 } } do
			box(tw, "RoofRail", e[1], e[2], e[3], e[4], topY + 1.6, topY + 4.6, STEEL, { Material = M.Metal, Transparency = 0.2, CanCollide = false })
		end
		local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2 + 4
		box(tw, "PlantRoom", mx - 6, mx + 6, mz - 4, mz + 4, topY + 1.6, topY + 7.6, CONCRETE_DARK, { Material = M.Concrete })
		part(tw, "Aerial", Vector3.new(0.5, 14, 0.5), CFrame.new(mx + 3, topY + 14.6, mz), STEEL_DARK, { Material = M.Metal, CanCollide = false })
		part(tw, "AerialLamp", Vector3.new(1, 1, 1), CFrame.new(mx + 3, topY + 22, mz), RED, { Shape = Enum.PartType.Ball, Material = M.Neon, CanCollide = false })
		local sb = box(tw, "TowerSign", x0 - 2, x1 + 2, z0 - 2.6, z0 - 2, topY + 1.6, topY + 9.6, NAVY, {}) :: BasePart
		sign(sb, Enum.NormalId.Front, "HUB CIRCUIT", Vector2.new(560, 112), GOLD, true, nil, BLACK, GOLD_LOOK)
		-- (Gold trim round the sign's face, a lit red strip along its foot, lamps over it.)
		for _, e in { -1, 1 } do
			box(tw, "TowerSignTrim", x0 - 2.2, x1 + 2.2, z0 - 3, z0 - 2.6, if e < 0 then topY + 1.6 else topY + 9.2, if e < 0 then topY + 2 else topY + 9.8, GOLD, { Material = M.Metal })
			box(tw, "TowerSignTrim", if e < 0 then x0 - 2.2 else x1 + 1.8, if e < 0 then x0 - 1.8 else x1 + 2.2, z0 - 3, z0 - 2.6, topY + 2, topY + 9.2, GOLD, { Material = M.Metal })
		end
		box(tw, "TowerSignGlow", x0, x1, z0 - 2.9, z0 - 2.6, topY + 2.1, topY + 2.4, hexc("#ff4b55"), { Material = M.Neon, CanCollide = false })
		box(tw, "SignBack", x0 - 2, x1 + 2, z0 - 2, z1 + 2, topY + 1.6, topY + 2.4, STEEL_DARK, { Material = M.Metal })
		part(tw, "Mast", Vector3.new(0.6, 14, 0.6), CFrame.new(x1 - 4, topY + 8.6, z1 - 4), STEEL, { Material = M.Metal })
		part(tw, "MastLamp", Vector3.new(1, 1, 1), CFrame.new(x1 - 4, topY + 16, z1 - 4), RED, { Material = M.Neon, Shape = Enum.PartType.Ball, CanCollide = false })
		-- Stairs up the back (a flight to each floor).
		for f = 0, floors - 1 do
			local y0 = TOP + f * FH
			for k = 0, 9 do
				box(tw, "Stair", x1, x1 + 5, z0 + 4 + k * 2, z0 + 6 + k * 2, y0 + k * 1.1, y0 + (k + 1) * 1.1, CONCRETE_DARK, { Material = M.Concrete })
			end
		end
	end

	-- ── The paddock: paving, the team transporters, the podium ───────────────────────────────────
	local paddock = model("Paddock", root)
	local D = S.PADDOCK
	box(paddock, "PaddockPaving", D.x0, D.x1, D.z0, D.z1, TOP - 1, TOP - 0.05, PAVING, { Material = M.Concrete })
	-- The drives from the pit lane's ends into the paddock, round the garages.
	box(paddock, "PaddockDrive", P.x0, P.gx0, P.lane1, D.z0, TOP - 1, TOP, PIT_ASPHALT, { Material = M.Asphalt })
	box(paddock, "PaddockDrive", P.gx1, P.x1, P.lane1, D.z0, TOP - 1, TOP, PIT_ASPHALT, { Material = M.Asphalt })
	-- (The team transporters on it are the Raceway's detailed trucks: client/HubCircuit, HubCircuit.trucks.)
	-- The podium: three steps (2 / 1 / 3 along x), a backdrop with the circuit's name, flags. The
	-- names plates are the server's (server/Raceway.showPodium writes Podium1..3).
	do
		local Pd = S.PODIUM
		local pod = model("Podium", root)
		box(pod, "PodiumBase", Pd.x - 26, Pd.x + 26, Pd.z - 12, Pd.z + 10, TOP - 0.05, TOP + 1, CONCRETE, { Material = M.Concrete })
		for _, st in { { 2, -14, 8, hexc("#c0c6cf") }, { 1, 0, 12, GOLD }, { 3, 14, 5, hexc("#cd7f32") } } do
			local x = Pd.x + st[2]
			box(pod, "Step", x - 6.5, x + 6.5, Pd.z - 6, Pd.z + 6, TOP + 1, TOP + 1 + st[3], WHITE, { Material = M.SmoothPlastic, CanCollide = true })
			local face = box(pod, "StepFace", x - 6, x + 6, Pd.z - 6.1, Pd.z - 6, TOP + 1.5, TOP + st[3] + 0.5, st[4], { CanCollide = false }) :: BasePart
			sign(face, Enum.NormalId.Front, tostring(st[1]), Vector2.new(120, 120), NAVY)
			-- (On the backdrop over the step, clear of whoever stands on it.)
			local at = Vector3.new(x, TOP + 1 + st[3] + 9, Pd.z + 7.85)
			local plate = part(root, `Podium{st[1]}`, Vector3.new(13, 3, 0.3), CFrame.lookAt(at, at - Vector3.new(0, 0, 1)), NAVY, { CanCollide = false })
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Front
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 20
			g.LightInfluence = 0
			g.Parent = plate
			local l = Instance.new("TextLabel")
			l.Name = "Name"
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(0.03, 0.08)
			l.Size = UDim2.fromScale(0.94, 0.84)
			l.Text = ""
			l.TextScaled = true
			l.Font = Enum.Font.LuckiestGuy
			l.TextColor3 = if st[1] == 1 then hexc("#ffd23f") else WHITE
			SignText.mark(l, "LuckiestGuy")
			l.Parent = g
		end
		local back = box(pod, "Backdrop", Pd.x - 24, Pd.x + 24, Pd.z + 8, Pd.z + 9, TOP + 1, TOP + 24, NAVY, { CanCollide = true }) :: BasePart
		local _ = back
		box(pod, "BackdropTrim", Pd.x - 24.5, Pd.x + 24.5, Pd.z + 7.6, Pd.z + 9.4, TOP + 24, TOP + 25, GOLD, { Material = M.Metal })
		-- The circuit's name on a header over the backdrop, clear of the name plates over the steps
		-- (and between the two flags).
		local header = box(pod, "BackdropHeader", Pd.x - 22.5, Pd.x + 22.5, Pd.z + 8, Pd.z + 9, TOP + 25, TOP + 31, NAVY, { CanCollide = false }) :: BasePart
		sign(header, Enum.NormalId.Front, "HUB CIRCUIT", Vector2.new(450, 60), GOLD, true, nil, BLACK, GOLD_LOOK)
		box(pod, "BackdropTrim", Pd.x - 23, Pd.x + 23, Pd.z + 7.6, Pd.z + 9.4, TOP + 31, TOP + 31.6, GOLD, { Material = M.Metal })
		for k, x in { Pd.x - 30, Pd.x + 30 } do
			part(pod, "FlagPole", Vector3.new(0.5, 30, 0.5), CFrame.new(x, TOP + 15, Pd.z + 6), STEEL, { Material = M.Metal })
			part(pod, "Flag", Vector3.new(6, 4, 0.12), CFrame.new(x + (if k == 1 then 3.2 else -3.2), TOP + 27.5, Pd.z + 6), if k == 1 then BLACK else WHITE, { Material = M.Fabric, CanCollide = false })
			-- (A chequered flag: squares over the black one.)
			if k == 1 then
				for a = 0, 2 do
					for b = 0, 1 do
						if (a + b) % 2 == 0 then
							part(pod, "FlagCheck", Vector3.new(1.9, 1.9, 0.18), CFrame.new(x + 1.2 + a * 2, TOP + 26.5 + b * 2, Pd.z + 6), WHITE, { Material = M.Fabric, CanCollide = false })
						end
					end
				end
			end
		end
	end

	-- ── Stands ──────────────────────────────────────────────────────────────────────────────────
	for si, st in S.STANDS do
		local m = model(`{st.name}Stand`, root)
		local rx, rz = -st.fz, st.fx -- along the stand, to its right looking at the track
		-- (Local frame: X along (right), Y up, Z back away from the track; origin the front middle.)
		local frame = CFrame.fromMatrix(Vector3.new(st.x, TOP, st.z), Vector3.new(rx, 0, rz), Vector3.new(0, 1, 0), Vector3.new(-st.fx, 0, -st.fz))
		local function at(a: number, y: number, b: number): CFrame
			return frame * CFrame.new(a, y, b)
		end
		local function slab(into: Instance, name: string, a0: number, a1: number, b0: number, b1: number, y0: number, y1: number, color: Color3, opts: { [string]: any }?): BasePart?
			if a1 - a0 < 0.05 or b1 - b0 < 0.05 or y1 - y0 < 0.01 then
				return nil
			end
			return part(into, name, Vector3.new(a1 - a0, y1 - y0, b1 - b0), at((a0 + a1) / 2, (y0 + y1) / 2, (b0 + b1) / 2), color, opts)
		end
		local W, rows, depth, rise = st.w, st.rows, S.ROW_DEPTH, S.ROW_RISE
		local hw = W / 2
		local front = 6 -- the walk in front of the first row
		local backB = front + rows * depth
		local topY = rows * rise
		local aisles = math.max(2, math.floor(W / 80))
		local seg = W / aisles
		slab(m, "StandPaving", -hw - 4, hw + 4, -0.4, backB + 8, -1, 0.02, CONCRETE_DARK, { Material = M.Concrete })
		-- The front wall with its catch fence (the stand's barrier: the lap's has a gap here).
		slab(m, "FrontWall", -hw - 4, hw + 4, -2, -0.4, -0.6, 4.4, CONCRETE, { Material = M.Concrete, CanCollide = true })
		slab(m, "FrontWallCap", -hw - 4, hw + 4, -2.2, -0.2, 4.4, 4.8, WHITE, { Material = M.Concrete })
		do
			local n = math.floor((W + 8) / 12)
			for k = 0, n - 1 do
				local a0 = -hw - 4 + k * 12
				slab(m, "WallStripe", a0, a0 + 12, -2.3, -2.2, 1.2, 3.8, if k % 2 == 0 then RED else WHITE, { CanCollide = false })
			end
		end
		local fence = model("Fence", detail)
		for k = 0, math.floor((W + 8) / 12) do
			local a = -hw - 4 + k * 12
			part(fence, "FencePost", Vector3.new(0.6, 10, 0.6), at(a, 9.8, -1.2), STEEL_DARK, { Material = M.Metal })
		end
		part(fence, "FenceMesh", Vector3.new(W + 8, 9, 0.12), at(0, 9.8, -1.2), STEEL, { Material = M.DiamondPlate, Transparency = 0.72, CanCollide = false })
		part(fence, "FenceRail", Vector3.new(W + 8, 0.3, 0.3), at(0, 14.6, -1.2), STEEL_DARK, { Material = M.Metal })
		-- The tiers and their seats (a bench and backrest per row, broken by the aisles).
		for r = 0, rows - 1 do
			local b0 = front + r * depth
			local y = (r + 1) * rise
			slab(m, "Tier", -hw, hw, b0, b0 + depth, 0, y, CONCRETE, { Material = M.Concrete, CanCollide = true })
			for a = 0, aisles - 1 do
				local a0 = -hw + a * seg + 3.4
				local a1 = -hw + (a + 1) * seg - 3.4
				local colour = if (r + a + si) % 2 == 0 then SEAT_A else SEAT_B
				slab(m, "Bench", a0, a1, b0 + depth * 0.25, b0 + depth * 0.55, y, y + 1.1, colour, {})
				slab(m, "BenchBack", a0, a1, b0 + depth * 0.55, b0 + depth * 0.64, y, y + 2.6, colour:Lerp(BLACK, 0.15), {})
			end
		end
		-- The aisles' steps.
		for a = 1, aisles - 1 do
			local ac = -hw + a * seg
			for r = 0, rows - 1 do
				local b0 = front + r * depth
				slab(m, "Step", ac - 3, ac + 3, b0, b0 + depth / 2, (r + 1) * rise - 0.01, (r + 1) * rise + rise / 2, CONCRETE_DARK, { Material = M.Concrete })
			end
		end
		-- The back walk, back wall, the roof on its columns, sponsor boards along its front edge.
		slab(m, "BackWalk", -hw, hw, backB, backB + 6, 0, topY, CONCRETE, { Material = M.Concrete, CanCollide = true })
		-- (Open where the stairs come up behind it.)
		slab(m, "BackWall", -hw, hw - 8, backB + 6, backB + 7.6, 0, topY + 6, CONCRETE_DARK, { Material = M.Concrete })
		slab(m, "BackWall", hw - 1, hw, backB + 6, backB + 7.6, 0, topY + 6, CONCRETE_DARK, { Material = M.Concrete })
		slab(m, "BackWall", hw - 8, hw - 1, backB + 6, backB + 7.6, 0, topY, CONCRETE_DARK, { Material = M.Concrete, CanCollide = true })
		local flight = math.ceil(topY / 1.1) -- the steps up to the opening
		-- Its outside, toward the roads (the stairs up to the walk run along one end).
		local names = { { a = 0, w = 54, text = "HUB CIRCUIT" } }
		if W > 400 then
			names = { { a = -W / 4, w = 54, text = "HUB CIRCUIT" }, { a = W / 4, w = 54, text = "HUB CIRCUIT" } }
		end
		StandBack.dress(detail, at(0, 0, backB + 7.6), W, topY + 6, {
			colour = NAVY,
			trim = GOLD,
			wall = CONCRETE,
			names = names,
			skip = { { hw - 9 - (flight - 1) * 1.6, hw } },
		})
		-- (Its cornice goes on over the stairs, to just short of their opening's edge.)
		do
			local a0, top = hw - 9 - (flight - 1) * 1.6, topY + 6
			slab(detail, "Cornice", a0, hw - 8.3, backB + 7.4, backB + 8.35, top - 1.3, top + 0.2, NAVY, { CanCollide = false })
			slab(detail, "CorniceLine", a0, hw - 8.3, backB + 7.4, backB + 8.1, top - 1.65, top - 1.3, GOLD, { CanCollide = false })
		end
		for _, e in { -1, 1 } do
			slab(m, "SideWall", if e < 0 then -hw - 1.6 else hw, if e < 0 then -hw else hw + 1.6, front, backB + 7.6, 0, topY + 3, CONCRETE_DARK, { Material = M.Concrete })
		end
		local roofY = topY + 20
		local cols = math.max(2, math.floor(W / 40))
		for k = 0, cols do
			local a = -hw + k * W / cols
			part(m, "RoofColumn", Vector3.new(1.4, roofY, 1.4), at(a, roofY / 2, backB + 4), STEEL, { Material = M.Metal, CastShadow = true })
			part(m, "RoofBeam", Vector3.new(1.2, 1.4, backB + 4), at(a, roofY, (backB + 4) / 2 + 0.6), STEEL, { Material = M.Metal })
		end
		slab(m, "Roof", -hw - 2, hw + 2, 1, backB + 8, roofY + 0.7, roofY + 1.9, WHITE, { Material = M.Metal, CastShadow = true })
		-- Standing seams across the roof every 8 studs and a gutter along its back (a flat white
		-- slab from above until 2026-12-23).
		do
			local a = -hw + 4
			while a < hw - 2 do
				slab(m, "RoofSeam", a - 0.2, a + 0.2, 1.4, backB + 7.6, roofY + 1.9, roofY + 2.2, STEEL, { Material = M.Metal, CanCollide = false })
				a += 8
			end
			slab(m, "RoofGutter", -hw - 1.6, hw + 1.6, backB + 7.2, backB + 8.4, roofY + 1.5, roofY + 2.5, STEEL_DARK, { Material = M.Metal, CanCollide = false })
		end
		slab(m, "RoofEdge", -hw - 2.2, hw + 2.2, 0, 1.4, roofY - 3.4, roofY + 2, NAVY, { Material = M.Metal })
		local boards = math.max(1, math.floor(W / 120))
		for k = 0, boards - 1 do
			local a0 = -hw + k * W / boards + 6
			local a1 = -hw + (k + 1) * W / boards - 6
			local b = slab(m, "RoofBoard", a0, a1, -0.2, 0, roofY - 3, roofY + 1.6, NAVY, { CanCollide = false }) :: BasePart
			local word = if k % 2 == 0 then "HUB CIRCUIT" else SPONSORS[(si * 3 + k) % #SPONSORS + 1]
			sign(b, Enum.NormalId.Front, word, Vector2.new(math.floor((a1 - a0) * 12), 55), GOLD, true, nil, BLACK, if word == "HUB CIRCUIT" then GOLD_LOOK else brand(word, GOLD))
			-- (Gold trim along its top and foot.)
			slab(m, "RoofBoardTrim", a0 - 0.3, a1 + 0.3, -0.5, 0, roofY - 3.35, roofY - 3, GOLD, { Material = M.Metal, CanCollide = false })
			slab(m, "RoofBoardTrim", a0 - 0.3, a1 + 0.3, -0.5, 0, roofY + 1.6, roofY + 1.95, GOLD, { Material = M.Metal, CanCollide = false })
		end
		-- Floodlights on the roof's front edge.
		for k = 0, cols - 1 do
			local a = -hw + (k + 0.5) * W / cols
			part(m, "RoofLamp", Vector3.new(4.4, 1.2, 0.5), at(a, roofY - 0.2, 1.6) * CFrame.Angles(math.rad(-30), 0, 0), hexc("#fff6d8"), { Material = M.Neon, CanCollide = false })
		end
		-- The stairs up the back to the walk: along the wall to a landing at its opening, not straight
		-- out behind (the West and North stands' came down on the world roads there).
		slab(m, "BackStair", hw - 8, hw - 1, backB + 7.6, backB + 14.6, 0, topY, CONCRETE_DARK, { Material = M.Concrete, CanCollide = true })
		for k = 0, flight - 2 do
			local a = hw - 8 - (flight - 1 - k) * 1.6
			slab(m, "BackStair", a, a + 1.6, backB + 7.6, backB + 14.6, 0, (k + 1) * 1.1, CONCRETE_DARK, { Material = M.Concrete, CanCollide = true })
		end
	end

	-- ── Round the lap: armco or tyre walls each side, sponsor boards, marshal posts, braking
	-- boards, floodlights ──────────────────────────────────────────────────────────────────────
	local walls = model("Barriers", detail)
	local dress = model("LapDressing", detail)
	local function railRun(a: Vector3, b: Vector3, k: number)
		local len = (b - a).Magnitude
		if len < 1 then
			return
		end
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, mid + (b - a))
		local e = if k % 2 == 0 then 0.06 else 0
		part(walls, "Armco", Vector3.new(0.5 + e, 1.6 + e, len + 0.6), cf * CFrame.new(0, 2.1, 0), STEEL, { Material = M.Metal, CanCollide = true })
		part(walls, "ArmcoLow", Vector3.new(0.5 + e, 1.2 + e, len + 0.6), cf * CFrame.new(0, 0.9, 0), STEEL, { Material = M.Metal, CanCollide = true })
		part(walls, "ArmcoPost", Vector3.new(0.6, 3.2, 0.6), cf * CFrame.new(0.5, 1.6, 0), STEEL_DARK, { Material = M.Metal })
	end
	local function tyreRun(a: Vector3, b: Vector3, k: number)
		local len = (b - a).Magnitude
		if len < 1 then
			return
		end
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, mid + (b - a))
		-- (Each run a hair bigger or smaller than the next: where neighbours overlap at a bend
		-- their faces never share a plane.)
		local e = if k % 2 == 0 then 0.06 else 0
		part(walls, "TyreBelt", Vector3.new(0.5 + e, 3.8 + e, len + 0.4), cf * CFrame.new(0, 1.9 + e / 2, 0), if k % 2 == 0 then RED else WHITE, { CanCollide = true })
		part(walls, "TyreStack", Vector3.new(3.6 + e, 3.4 + e, len + 0.4), cf * CFrame.new(2.05, 1.7 + e / 2, 0), TYRE, { CanCollide = true, Material = M.Rubber })
		local tyres = math.max(1, math.floor(len / 3.6))
		for q = 0, tyres - 1 do
			local f = (q + 0.5) / tyres - 0.5
			part(dress, "Tyre", Vector3.new(1.4, 3.4, 3.4), cf * CFrame.new(2, 4.1, f * len) * CFrame.Angles(0, 0, math.pi / 2), hexc("#222222"), { Shape = Enum.PartType.Cylinder, Material = M.Rubber, CanCollide = false })
		end
	end
	local L = S.LENGTH
	local STEP = 12
	local n = math.ceil(L / STEP)
	local ground = TOP - 0.2
	for _, side in { -1, 1 } do
		local prevKind = ""
		for i = 0, n - 1 do
			local s0, s1 = L * i / n, L * (i + 1) / n
			local trap = S.trap((s0 + s1) / 2, side)
			local off = if trap then S.BARRIER else S.BARRIER_STRAIGHT
			local x0, z0, dx0, dz0 = S.at(s0)
			local x1, z1, dx1, dz1 = S.at(s1)
			local ax, az = x0 + -dz0 * side * off, z0 + dx0 * side * off
			local bx, bz = x1 + -dz1 * side * off, z1 + dx1 * side * off
			local mx, mz = (ax + bx) / 2, (az + bz) / 2
			local kind = if trap then "tyre" else "rail"
			-- (Not across the pits, the way in or a stand's front; never onto another part of the lap.)
			local near = S.nearest(mx, mz)
			if S.barrierGap(mx, mz, side) or near < off - 3 then
				kind = "gap"
			end
			if kind == "tyre" then
				tyreRun(Vector3.new(ax, ground, az), Vector3.new(bx, ground, bz), i)
			elseif kind == "rail" then
				railRun(Vector3.new(ax, ground, az), Vector3.new(bx, ground, bz), i)
			end
			-- A stack of tyres where a run changes kind (or a gap starts).
			if kind ~= prevKind and prevKind ~= "" then
				local c = Vector3.new(ax, ground, az)
				for k = 0, 2 do
					part(walls, "EndTyre", Vector3.new(1.4, 3.6, 3.6), CFrame.new(c + Vector3.new(0, 0.7 + k * 1.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), if side > 0 then RED else WHITE, { Shape = Enum.PartType.Cylinder, Material = M.Rubber, CanCollide = true })
				end
			end
			prevKind = kind
		end
	end
	-- Where dressing stands (boards, posts): nothing else within 14 of one.
	local spots: { Vector3 } = {}
	local function free(x: number, z: number): boolean
		for _, q in spots do
			if (q.X - x) ^ 2 + (q.Z - z) ^ 2 < 14 * 14 then
				return false
			end
		end
		table.insert(spots, Vector3.new(x, 0, z))
		return true
	end
	-- Sponsor boards behind the barriers every ~150, turned to the cars coming.
	do
		local s = 60
		local k = 0
		while s < L - 20 do
			local x, z, dx, dz = S.at(s)
			for _, side in { -1, 1 } do
				local trap = S.trap(s, side)
				local off = (if trap then S.BARRIER else S.BARRIER_STRAIGHT) + 9
				local bx, bz = x + -dz * side * off, z + dx * side * off
				if S.nearest(bx, bz) > off - 4 and not S.barrierGap(bx, bz, side) and S.covers(bx, bz, -12) and free(bx, bz) then
					k += 1
					local fx, fz = -dx * 0.7 + dz * side * 0.7, -dz * 0.7 - dx * side * 0.7
					local cf = CFrame.lookAt(Vector3.new(bx, ground, bz), Vector3.new(bx + fx, ground, bz + fz))
					-- (A sign box on two legs: the sponsor's colours, a white or gold trim.)
					local back = if k % 3 == 0 then RED elseif k % 3 == 1 then NAVY else WHITE
					for _, e in { -1, 1 } do
						part(dress, "BoardLeg", Vector3.new(0.5, 3.6, 0.5), cf * CFrame.new(e * 6, 1.8, 0.4), STEEL_DARK, { Material = M.Metal })
					end
					local b = signBox(dress, "Board", cf * CFrame.new(0, 5.4, 0), 16, 3.6, 0.8, STEEL_DARK, back, if k % 3 == 2 then NAVY else GOLD)
					local word = SPONSORS[k % #SPONSORS + 1]
					local ink = if k % 3 == 2 then NAVY else WHITE
					sign(b, Enum.NormalId.Front, word, Vector2.new(480, 98), ink, true, 500, if k % 3 == 2 then WHITE else NAVY, brand(word, ink, if k % 3 == 2 then hexc("#c3cad6") else BLACK))
				end
			end
			s += 150
		end
	end
	-- Marshal posts out past each bend's tyre wall, its number on a board; braking boards before
	-- the tighter bends.
	local post = 0
	for _, p in S.PIECES do
		if p.kind ~= "arc" then
			continue
		end
		post += 1
		local out = S.outsideOf(p)
		local _ = out
		local a = p.a0 + p.da * 0.5
		local r = p.r + S.BARRIER + 12
		local x, z = p.cx + math.cos(a) * r, p.cz + math.sin(a) * r
		if S.nearest(x, z) > S.BARRIER + 6 and S.covers(x, z, -10) and not S.barrierGap(x, z, 1) and free(x, z) then
			local cf = CFrame.lookAt(Vector3.new(x, ground, z), Vector3.new(x - math.cos(a), ground, z - math.sin(a)))
			part(dress, "PostBase", Vector3.new(8, 1, 7), cf * CFrame.new(0, 0.5, 0), CONCRETE, { Material = M.Concrete, CanCollide = true })
			part(dress, "PostHut", Vector3.new(7, 6, 6), cf * CFrame.new(0, 4, 0.5), ORANGE, { CanCollide = true })
			part(dress, "PostWindow", Vector3.new(5.6, 2.4, 0.3), cf * CFrame.new(0, 5, -2.6), GLASS, { Material = M.Glass, Transparency = 0.3 })
			part(dress, "PostRoof", Vector3.new(8.4, 0.6, 7.4), cf * CFrame.new(0, 7.3, 0.3), WHITE, {})
			part(dress, "PostPole", Vector3.new(0.3, 11, 0.3), cf * CFrame.new(4.8, 5.5, -2.5), STEEL_DARK, { Material = M.Metal })
			part(dress, "PostFlag", Vector3.new(0.1, 2, 3), cf * CFrame.new(4.8, 9.8, -1), hexc("#ffd400"), { Material = M.Fabric, CanCollide = false })
			local board = part(dress, "PostNumber", Vector3.new(4.4, 4.4, 0.4), cf * CFrame.new(-5.6, 9.4, -2.5), NAVY, {})
			sign(board, Enum.NormalId.Front, `T{post}`, Vector2.new(120, 120), WHITE, false, 600)
			part(dress, "PostNumberPole", Vector3.new(0.5, 7.2, 0.5), cf * CFrame.new(-5.6, 3.6, -2.4), STEEL_DARK, { Material = M.Metal })
		end
		if p.r <= 80 then
			for k, b in S.brakeSpots(p) do
				local px, pz, bdx, bdz, side = b.x, b.z, b.dx, b.dz, b.side
				if S.nearest(px, pz) > S.BARRIER_STRAIGHT and S.covers(px, pz, -6) and not S.barrierGap(px, pz, side) and free(px, pz) then
					local cf = CFrame.lookAt(Vector3.new(px, ground, pz), Vector3.new(px - bdx, ground, pz - bdz))
					for _, e in { -1, 1 } do
						part(dress, "BrakeLeg", Vector3.new(0.5, 7, 0.5), cf * CFrame.new(e * 2.2, 3.5, 0.3), STEEL_DARK, { Material = M.Metal })
					end
					part(dress, "BrakeBoard", Vector3.new(6, 6, 0.4), cf * CFrame.new(0, 7, 0), WHITE, {})
					for q = 1, k do
						part(dress, "BrakeStripe", Vector3.new(5.2, 0.8, 0.2), cf * CFrame.new(0, 4.8 + q * 1.3, -0.25), hexc("#1e63c6"), { CanCollide = false })
					end
				end
			end
		end
	end
	-- Floodlight masts round the outside every ~300.
	local masts = model("Masts", detail)
	do
		local fs = 140
		local k = 0
		while fs < L do
			local x, z, dx, dz = S.at(fs)
			for _, side in { -1, 1 } do
				local trap = S.trap(fs, side)
				local off = (if trap then S.BARRIER else S.BARRIER_STRAIGHT) + 22
				local fx, fz = x + -dz * side * off, z + dx * side * off
				k += 1
				if k % 2 == 0 and S.nearest(fx, fz) > off - 6 and S.covers(fx, fz, -14) and not S.barrierGap(fx, fz, side) then
					local H = 56
					local cf = CFrame.lookAt(Vector3.new(fx, ground, fz), Vector3.new(fx + dz * side, ground, fz - dx * side))
					part(masts, "MastFoot", Vector3.new(5.6, 1.2, 5.6), cf * CFrame.new(0, 0.6, 0), CONCRETE, { Material = M.Concrete, CanCollide = true })
					for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
						local a = (cf * CFrame.new(c[1] * 1.6, 1.2, c[2] * 1.6)).Position
						local b = (cf * CFrame.new(c[1] * 0.8, H, c[2] * 0.8)).Position
						local mid = (a + b) / 2
						part(masts, "MastLeg", Vector3.new(0.5, 0.5, (b - a).Magnitude), CFrame.lookAt(mid, b), STEEL, { Material = M.Metal, CanCollide = true })
					end
					for q = 0, 9 do
						local y = 4 + q * 5.2
						local w = 3.2 - (3.2 - 1.6) * (y / H)
						part(dress, "MastBrace", Vector3.new(w, 0.22, 0.22), cf * CFrame.new(0, y, w / 2), STEEL, { Material = M.Metal })
						part(dress, "MastBrace", Vector3.new(w, 0.22, 0.22), cf * CFrame.new(0, y, -w / 2), STEEL, { Material = M.Metal })
					end
					part(masts, "MastPlatform", Vector3.new(10, 0.5, 4.6), cf * CFrame.new(0, H, 0.6), STEEL_DARK, { Material = M.DiamondPlate })
					local bank = cf * CFrame.new(0, H + 5.2, -0.6) * CFrame.Angles(math.rad(-18), 0, 0)
					part(masts, "LampBank", Vector3.new(14, 7.2, 0.8), bank, STEEL_DARK, { Material = M.Metal })
					-- (The bank on two posts up from the platform.)
					for _, e in { -4.5, 4.5 } do
						part(masts, "BankPost", Vector3.new(0.6, 3.4, 0.6), cf * CFrame.new(e, H + 1.9, -0.2), STEEL_DARK, { Material = M.Metal })
					end
					for row = 0, 1 do
						for q = -2, 2 do
							part(masts, "Lamp", Vector3.new(2.2, 2.2, 0.5), bank * CFrame.new(q * 2.6, (row - 0.5) * 3.2, -0.6), hexc("#fff6d8"), { Material = M.Neon, CanCollide = false })
						end
					end
				end
			end
			fs += 300
		end
	end

	-- ── The way in: the drive off the ring road, the entrance arch, a pylon by the road ──────────
	do
		local Wy = S.WAY
		local way = model("WayIn", root)
		box(way, "WayRoad", Wy.x - Wy.half, Wy.x + Wy.half, C.z0 - 0.3, S.MAIN_Z - EDGE, TOP - 1, TOP, ASPHALT, { Material = M.Asphalt })
		box(way, "WayLine", Wy.x - 0.4, Wy.x + 0.4, C.z0 + 4, S.MAIN_Z - EDGE - 30, TOP - 0.2, TOP + 0.06, WHITE, { CanCollide = false })
		for _, e in { -1, 1 } do
			box(way, "WayKerb", Wy.x + e * (Wy.half + 1.5) - 1.5, Wy.x + e * (Wy.half + 1.5) + 1.5, C.z0 - 0.3, S.MAIN_Z - S.BARRIER_STRAIGHT - 2, TOP - 1, TOP + 0.3, hexc("#d6d2c8"), { Material = M.Concrete })
		end
		-- The arch: two towers in the circuit's colours, a beam with its name, chequers.
		local AH = 26
		local z = S.ARCH_Z
		for _, e in { -1, 1 } do
			local x = Wy.x + e * (Wy.half + 6)
			box(way, "ArchTower", x - 2.5, x + 2.5, z - 2.5, z + 2.5, TOP, TOP + AH, NAVY, { Material = M.Metal, CanCollide = true, CastShadow = true })
			box(way, "ArchTrim", x - 3, x + 3, z - 3, z + 3, TOP, TOP + 1.2, GOLD, { Material = M.Metal })
			box(way, "ArchTrim", x - 3, x + 3, z - 3, z + 3, TOP + AH - 1.2, TOP + AH - 0.1, GOLD, { Material = M.Metal })
		end
		local beam = box(way, "ArchSign", Wy.x - Wy.half - 9, Wy.x + Wy.half + 9, z - 1.2, z + 1.2, TOP + AH, TOP + AH + 8, NAVY, { CastShadow = true }) :: BasePart
		sign(beam, Enum.NormalId.Front, "🏁 HUB CIRCUIT 🏁", Vector2.new(560, 90), GOLD, true, nil, BLACK, GOLD_LOOK)
		sign(beam, Enum.NormalId.Back, "🏁 HUB CIRCUIT 🏁", Vector2.new(560, 90), GOLD, true, nil, BLACK, GOLD_LOOK)
		box(way, "ArchTop", Wy.x - Wy.half - 9.5, Wy.x + Wy.half + 9.5, z - 1.6, z + 1.6, TOP + AH + 8, TOP + AH + 8.8, GOLD, { Material = M.Metal })
		-- (Chequers under the beam between the towers' trims.)
		local cw = (Wy.half * 2 + 5.9) / 14
		for q = 0, 13 do
			local x0 = Wy.x - Wy.half - 2.95 + q * cw
			box(way, "ArchCheck", x0, x0 + cw, z - 1.3, z + 1.3, TOP + AH - 1.6, TOP + AH, if q % 2 == 0 then BLACK else WHITE, {})
		end
	end

	detail.Parent = parent
	root.Parent = parent
	return root
end

return HubCircuit
