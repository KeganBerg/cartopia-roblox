--!strict
-- The Cartopia Raceway: a walled racing circuit in downtown Meridian City (shared/Metro), on the
-- twelve blocks right of the main avenue behind the city square, the tallest towers rising over
-- its far end. The Hub Grand Prix is held here, and anyone can drive free laps at any time.
--
--   - The lap: a long main straight (the infield on its right), a fast sweeping first corner, a
--     tight left over the top, esses through the middle, a back straight and a hairpin onto the
--     bottom straight. 40 studs of asphalt, white edge lines, red and white kerbs on every
--     corner, gravel traps outside them.
--   - The pit lane, on the main straight's infield side, with ten garages and the control tower
--     behind it; the main grandstand across the track, its back on the main avenue; smaller
--     stands round the corners; the paddock (team transporters, the podium) in the infield.
--   - A stadium wall all round on the city's sidewalks, with the way in off the street at the
--     far end, onto the bottom straight.
--
-- The layout is worked out in the raceway's own flat frame ("track space": x across, z along the
-- main straight, as it was first drawn), and placed in the city by FRAME: turned to the city's
-- grid and lifted to its streets. Everything that meets the world (cars, the camera, the grid and
-- the travel spots) goes through toWorld / toLocal.
--
-- Plain arithmetic (no Roblox calls), so shared/Metro (the blocks it takes), the tests and the
-- preview tools can use it; client/Raceway draws it and server/Raceway runs its laps.

local Raceway = {}

Raceway.NAME = "Cartopia Raceway"
Raceway.GROUND = 1 -- the arena's floor (track space), where cars drive
Raceway.TOP = Raceway.GROUND + 0.2 -- the painted surface's top (asphalt, lines, kerbs: parts)
Raceway.HALF = 20 -- half the asphalt's width
Raceway.LINE = 1.2 -- the white edge lines, just outside the asphalt
Raceway.KERB = 3.5 -- red and white kerbs outside the lines, round the corners
Raceway.EDGE = Raceway.HALF + Raceway.LINE -- the painted track's edge
Raceway.GRAVEL = 46 -- gravel traps reach this far from the middle, outside the corners
Raceway.BARRIER = 52 -- tyre walls and barriers stand this far from the middle at corners
Raceway.BARRIER_STRAIGHT = 32 -- ... and along the straights
Raceway.LAPS = 3 -- a Grand Prix's laps

-- ---------------------------------------------------------------------------------------------
-- Where it stands: in Meridian City (shared/Metro), on blocks I0..I1 across (between its street
-- lines U_LINES[I0] and U_LINES[I1 + 1]) by J0..J1 along. Metro gives these blocks up (no
-- buildings, the streets between them closed) and checks that ARENA agrees with its grid.
Raceway.CITY = {
	yaw = -3 * math.pi / 4, -- Metro.YAW
	y = 21, -- Metro.Y: the streets' top
	I0 = 10,
	I1 = 12,
	J0 = 2,
	J1 = 5,
}
-- The arena in the city's own (u, v), from street middle to street middle.
Raceway.ARENA = { u0 = 0, u1 = 1140, v0 = 9800, v1 = 11320 }
Raceway.SIDEWALK = 27 -- the street middle to the arena's wall (the city's sidewalk: kerb, bricks, paving)
Raceway.WALL = 2.4 -- the stadium wall's thickness, inside that

-- Track space to city: turned half round about this point of the layout, which lands on the
-- arena's middle (so the main straight runs toward the city square and the grandstand's back is
-- on the main avenue).
local ORIGIN = { x = 5772, z = 5512 }
Raceway.ORIGIN = ORIGIN
local MID_U = (Raceway.ARENA.u0 + Raceway.ARENA.u1) / 2
local MID_V = (Raceway.ARENA.v0 + Raceway.ARENA.v1) / 2
local CY, SY = math.cos(Raceway.CITY.yaw), math.sin(Raceway.CITY.yaw)

-- City (u, v) from track space, and back.
function Raceway.toCity(x: number, z: number): (number, number)
	return MID_U - (x - ORIGIN.x), MID_V - (z - ORIGIN.z)
end
function Raceway.fromCity(u: number, v: number): (number, number)
	return ORIGIN.x + (MID_U - u), ORIGIN.z + (MID_V - v)
end
-- World (x, z) from track space, and back (Metro.toWorld / toCity with the half turn).
function Raceway.toWorld(x: number, z: number): (number, number)
	local u, v = Raceway.toCity(x, z)
	return u * CY + v * SY, -u * SY + v * CY
end
function Raceway.toLocal(x: number, z: number): (number, number)
	local u, v = x * CY - z * SY, x * SY + z * CY
	return Raceway.fromCity(u, v)
end
-- A heading (dx, dz) in track space as a world heading.
function Raceway.turnToWorld(dx: number, dz: number): (number, number)
	local u, v = -dx, -dz
	return u * CY + v * SY, -u * SY + v * CY
end
-- The turn about the vertical that takes track space into the world (as CFrame.Angles' y):
-- the city's yaw and a half turn.
Raceway.YAW = Raceway.CITY.yaw + math.pi
-- Track space's y = 0 in the world: its floor (GROUND) lies 0.2 over the city's streets, so the
-- painted track (TOP) is 0.2 over that, as it is over any ground.
Raceway.LIFT = Raceway.CITY.y + 0.2 - Raceway.GROUND
-- The world height of a height in track space.
function Raceway.worldY(y: number): number
	return y + Raceway.LIFT
end
Raceway.FLOOR_Y = Raceway.worldY(Raceway.GROUND) -- where the cars drive, in the world
-- The pieces client/Raceway and server/Raceway build in track space go into the world through
-- this placement (a CFrame's parts: position, then the turn): world = place * local.
Raceway.PLACE = (function()
	local ox, oz = Raceway.toWorld(0, 0)
	return { x = ox, y = Raceway.LIFT, z = oz, yaw = Raceway.YAW }
end)()

-- The lap's corners, in driving order: (x, z, radius of the bend there).
Raceway.CORNERS = {
	{ 6110, 4900, 70 }, -- the last corner, onto the main straight
	{ 6110, 6110, 150 }, -- turn 1: fast and sweeping
	{ 5600, 6140, 90 }, -- turn 2
	{ 5520, 5850, 70 }, -- turn 3
	{ 5800, 5720, 80 }, -- the esses
	{ 5620, 5500, 70 },
	{ 5780, 5330, 110 }, -- onto the back straight
	{ 5760, 4900, 60 }, -- the hairpin
}

export type Piece = {
	kind: string, -- "line" | "arc"
	s0: number, -- distance round the lap where it starts (from the first corner's exit)
	len: number,
	-- line
	ax: number,
	az: number,
	bx: number,
	bz: number,
	-- arc: centre, radius, start angle, swept angle (signed), turn (+1 right, -1 left)
	cx: number,
	cz: number,
	r: number,
	a0: number,
	da: number,
	turn: number,
	corner: number, -- which CORNERS entry
}

local function unit(x: number, z: number): (number, number)
	local m = math.sqrt(x * x + z * z)
	if m < 1e-9 then
		return 0, 1
	end
	return x / m, z / m
end

-- The lap as straights and arcs (each corner rounded to its radius).
local function buildPieces(): ({ Piece }, number)
	local C = Raceway.CORNERS
	local n = #C
	type Fillet = { p1x: number, p1z: number, p2x: number, p2z: number, cx: number, cz: number, r: number, a0: number, da: number, turn: number }
	local fillets: { Fillet } = {}
	for i = 1, n do
		local a, b, c = C[(i - 2) % n + 1], C[i], C[i % n + 1]
		local r = b[3]
		local u1x, u1z = unit(a[1] - b[1], a[2] - b[2])
		local u2x, u2z = unit(c[1] - b[1], c[2] - b[2])
		local ang = math.acos(math.clamp(u1x * u2x + u1z * u2z, -1, 1))
		local t = r / math.tan(ang / 2)
		local bx, bz = unit(u1x + u2x, u1z + u2z)
		local d = r / math.sin(ang / 2)
		local cx, cz = b[1] + bx * d, b[2] + bz * d
		local p1x, p1z = b[1] + u1x * t, b[2] + u1z * t
		local p2x, p2z = b[1] + u2x * t, b[2] + u2z * t
		local a0 = math.atan2(p1z - cz, p1x - cx)
		local a1 = math.atan2(p2z - cz, p2x - cx)
		local da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
		-- Heading in (from a to b) crossed with heading out: which way it turns. Right of a
		-- heading (dx, dz) is (-dz, dx); a turn to the right swings the heading toward it.
		local hx, hz = -u1x, -u1z
		local cross = hx * u2z - hz * u2x
		local turn = if cross > 0 then 1 else -1
		fillets[i] = { p1x = p1x, p1z = p1z, p2x = p2x, p2z = p2z, cx = cx, cz = cz, r = r, a0 = a0, da = da, turn = turn }
	end
	local pieces: { Piece } = {}
	local s = 0
	for i = 1, n do
		local f = fillets[i]
		local g = fillets[i % n + 1]
		local alen = math.abs(f.da) * f.r
		table.insert(pieces, { kind = "arc", s0 = s, len = alen, cx = f.cx, cz = f.cz, r = f.r, a0 = f.a0, da = f.da, turn = f.turn, corner = i, ax = 0, az = 0, bx = 0, bz = 0 })
		s += alen
		local llen = math.sqrt((g.p1x - f.p2x) ^ 2 + (g.p1z - f.p2z) ^ 2)
		table.insert(pieces, { kind = "line", s0 = s, len = llen, ax = f.p2x, az = f.p2z, bx = g.p1x, bz = g.p1z, cx = 0, cz = 0, r = 0, a0 = 0, da = 0, turn = 0, corner = 0 })
		s += llen
	end
	return pieces, s
end

local PIECES, LENGTH = buildPieces()
Raceway.PIECES = PIECES
Raceway.LENGTH = LENGTH

-- The point s round the lap (wrapping), and the heading there: x, z, dx, dz.
local function atRaw(s: number): (number, number, number, number)
	s = s % LENGTH
	for _, p in PIECES do
		if s <= p.s0 + p.len + 1e-6 then
			local f = math.clamp((s - p.s0) / math.max(p.len, 1e-6), 0, 1)
			if p.kind == "line" then
				local dx, dz = unit(p.bx - p.ax, p.bz - p.az)
				return p.ax + (p.bx - p.ax) * f, p.az + (p.bz - p.az) * f, dx, dz
			end
			local a = p.a0 + p.da * f
			local x, z = p.cx + p.r * math.cos(a), p.cz + p.r * math.sin(a)
			-- Along the arc the way it sweeps.
			local sgn = if p.da >= 0 then 1 else -1
			return x, z, -math.sin(a) * sgn, math.cos(a) * sgn
		end
	end
	local p = PIECES[1]
	return atRaw(p.s0)
end

-- The start/finish line, on the main straight (the piece after the first corner).
Raceway.START = { x = 6110, z = 5420 }
local START_S = (function(): number
	local p = PIECES[2]
	return p.s0 + (Raceway.START.z - p.az)
end)()
Raceway.START_S = START_S

-- The point s studs on from the start line (wrapping): x, z, dx, dz.
function Raceway.at(s: number): (number, number, number, number)
	return atRaw(START_S + s)
end

-- The bend's radius s studs on from the start line (huge on a straight), for the lap races' AI
-- drivers (shared/LapRace).
function Raceway.radiusAt(s: number): number
	local raw = (START_S + s) % LENGTH
	for _, p in PIECES do
		if raw <= p.s0 + p.len + 1e-6 then
			return if p.kind == "arc" then p.r else math.huge
		end
	end
	return math.huge
end

-- The centre line sampled every STEP studs from the start line: { x, z, s, dx, dz }.
Raceway.STEP = 8
local PATH: { { number } } = {}
do
	local k = math.ceil(LENGTH / Raceway.STEP)
	for i = 0, k - 1 do
		local s = i * LENGTH / k
		local x, z, dx, dz = Raceway.at(s)
		table.insert(PATH, { x, z, s, dx, dz })
	end
end
Raceway.PATH = PATH

-- Path segments bucketed by 100-stud cell, so the nearest point of the lap is found quickly.
local CELL = 100
local REACH = 260 -- the farthest anything asks about
local buckets: { [number]: { number } } = {}
local function key(cx: number, cz: number): number
	return (cx + 1000) * 4096 + (cz + 1000)
end
for i = 1, #PATH do
	local a, b = PATH[i], PATH[i % #PATH + 1]
	for cx = math.floor((math.min(a[1], b[1]) - REACH) / CELL), math.floor((math.max(a[1], b[1]) + REACH) / CELL) do
		for cz = math.floor((math.min(a[2], b[2]) - REACH) / CELL), math.floor((math.max(a[2], b[2]) + REACH) / CELL) do
			local kk = key(cx, cz)
			local list = buckets[kk]
			if not list then
				list = {}
				buckets[kk] = list
			end
			table.insert(list, i)
		end
	end
end

-- The lap's box (with REACH round it): anything outside it is nowhere near.
local BOX = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
for _, p in PATH do
	BOX.x0, BOX.x1 = math.min(BOX.x0, p[1]), math.max(BOX.x1, p[1])
	BOX.z0, BOX.z1 = math.min(BOX.z0, p[2]), math.max(BOX.z1, p[2])
end
Raceway.BOX = BOX

-- The nearest point of the lap's middle line to (x, z): how far it is, the distance round the
-- lap there (from the start line), and which side (x, z) is on (+1 right of the way cars go, -1
-- left). huge, nil, 0 when it's farther than REACH.
function Raceway.nearest(x: number, z: number): (number, number?, number)
	local list = buckets[key(math.floor(x / CELL), math.floor(z / CELL))]
	if not list then
		return math.huge, nil, 0
	end
	local best, bestS, bestSide = math.huge, nil, 0
	for _, i in list do
		local a, b = PATH[i], PATH[i % #PATH + 1]
		local vx, vz = b[1] - a[1], b[2] - a[2]
		local len2 = vx * vx + vz * vz
		local t = if len2 > 0 then math.clamp(((x - a[1]) * vx + (z - a[2]) * vz) / len2, 0, 1) else 0
		local px, pz = a[1] + vx * t, a[2] + vz * t
		local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		if d < best then
			best = d
			local sb = if i == #PATH then LENGTH else b[3]
			bestS = a[3] + (sb - a[3]) * t
			-- Right of heading (dx, dz) is (-dz, dx).
			local side = (x - px) * -vz + (z - pz) * vx
			bestSide = if side >= 0 then 1 else -1
		end
	end
	if best > REACH then
		return math.huge, nil, 0
	end
	return best, bestS, bestSide
end

-- Whether a point inside the lap's loop (the infield). Ray cast along +x.
local function insideLoop(x: number, z: number): boolean
	local inside = false
	local n = #PATH
	for i = 1, n do
		local a, b = PATH[i], PATH[i % n + 1]
		if (a[2] > z) ~= (b[2] > z) then
			local xi = a[1] + (z - a[2]) / (b[2] - a[2]) * (b[1] - a[1])
			if xi > x then
				inside = not inside
			end
		end
	end
	return inside
end
Raceway.insideLoop = insideLoop

-- ---------------------------------------------------------------------------------------------
-- The buildings and areas round the lap (rectangles: x0, x1, z0, z1)

local X = Raceway.START.x
-- The pit lane: beside the main straight on the infield side, its wall between them along the
-- garages, open at both ends (paint only) so cars come and go.
Raceway.PIT = {
	x1 = X - Raceway.EDGE, -- against the track's edge line
	wall = 4, -- the pit wall's width, then the lane
	lane = 18,
	z0 = 5000, -- the lane's ends
	z1 = 5880,
	wz0 = 5100, -- the wall's ends
	wz1 = 5800,
}
local PIT = Raceway.PIT
PIT.laneX1 = PIT.x1 - PIT.wall -- the lane's track-side edge
PIT.laneX0 = PIT.laneX1 - PIT.lane -- its garage-side edge
-- The garages: ten in a row facing the lane, the control tower in the middle.
Raceway.GARAGE = { depth = 34, width = 50, gap = 2, count = 10, tower = 60 }
do
	local G = Raceway.GARAGE
	local total = G.count * G.width + G.count * G.gap + G.tower
	G.z0 = (PIT.wz0 + PIT.wz1) / 2 - total / 2
	G.x1 = PIT.laneX0
	G.x0 = G.x1 - G.depth
end
-- Garage i's middle along z, and the tower's.
function Raceway.garageZ(i: number): number
	local G = Raceway.GARAGE
	local half = G.count // 2
	local z = G.z0 + (i - 1) * (G.width + G.gap) + G.width / 2
	if i > half then
		z += G.tower + G.gap
	end
	return z
end
function Raceway.towerZ(): number
	local G = Raceway.GARAGE
	local half = G.count // 2
	return G.z0 + half * (G.width + G.gap) + G.tower / 2
end

-- The paddock behind the garages (team trucks, the podium), out to the back straight's barrier.
Raceway.PADDOCK = { x0 = 5830, x1 = Raceway.GARAGE.x0, z0 = 5040, z1 = 5300 }
-- The podium, in the paddock, facing the garages' back.
Raceway.PODIUM = { x = 5900, z = 5170 }

-- The main grandstand: across the track from the garages, between the barrier and the world's
-- edge, facing -x.
Raceway.GRANDSTAND = { x0 = X + 40, x1 = X + 118, z0 = 5100, z1 = 5760 }

-- Smaller stands: middle of the front edge, facing direction (toward the track), width.
Raceway.STANDS = {
	{ x = 6180, z = 6000, fx = -1, fz = 0, w = 90 }, -- outside turn 1, by the grandstand
	{ x = 5920, z = 6195, fx = 0, fz = -1, w = 110 }, -- outside turn 1's exit
	{ x = 5435, z = 5900, fx = 1, fz = 0, w = 90 }, -- outside turn 3
	{ x = 5690, z = 5840, fx = 0, fz = -1, w = 70 }, -- in the esses
	{ x = 5672, z = 4835, fx = 0.7071, fz = 0.7071, w = 70 }, -- outside the hairpin
	{ x = 5728, z = 5120, fx = 1, fz = 0, w = 200, rows = 6 }, -- the west stand, along the straight before the hairpin
}

-- The fan zone in the arena's west end (track space box): a paved plaza with the Cartopia Eye
-- (a big wheel), the big screen, food trucks, team merch tents and picnic tables.
Raceway.FANZONE = { x0 = 5262, x1 = 5600, z0 = 4812, z1 = 5330 }
-- The fans' car parks (track space boxes): rows of parked cars, lamps between.
Raceway.PARKS = {
	{ x0 = 5262, x1 = 5500, z0 = 5440, z1 = 5800 },
	{ x0 = 5262, x1 = 5400, z0 = 5990, z1 = 6215 },
}

-- The way in from the city: a gate in the stadium wall at the far end, off the street there
-- (Metro's V_LINES[J1 + 1]), a lane across the run-off onto the bottom straight at x.
Raceway.GATE = { x = 5940, w = 26 }

-- The bridge over the back straight (a sponsor's footbridge): across at this distance round.
Raceway.BRIDGE_S = 0 -- set below

-- ---------------------------------------------------------------------------------------------
-- Racing

-- The grid: twelve slots behind the start line, two by two, staggered. Each { x, z, dx, dz }
-- (dx, dz the way the car faces).
Raceway.GRID = {}
for row = 0, 5 do
	for col = 0, 1 do
		local back = 14 + row * 18 + col * 9
		local side = if col == 0 then -1 else 1
		-- Right of +z is -x: the pole slot is on the infield (right) side.
		table.insert(Raceway.GRID, { x = X + side * 9, z = Raceway.START.z - back, dx = 0, dz = 1 })
	end
end
Raceway.GRID_BOX = { x0 = X - Raceway.HALF, x1 = X + Raceway.HALF, z0 = Raceway.START.z - 14 - 5 * 18 - 9 - 12, z1 = Raceway.START.z - 2 }

-- Whether track-space (x, z) is on the grid (a car stopped here joins a Grand Prix while one's
-- open).
function Raceway.onGridLocal(x: number, z: number): boolean
	local g = Raceway.GRID_BOX
	return x >= g.x0 and x <= g.x1 and z >= g.z0 and z <= g.z1
end

-- Where a car arriving at the raceway (the Race menu's travel button, the Hub's gate) is put:
-- spots in the pit lane in front of the garages, facing the way out. { x, z, dx, dz }
Raceway.ARRIVE = {}
for i = 1, Raceway.GARAGE.count do
	table.insert(Raceway.ARRIVE, { x = (PIT.laneX0 + PIT.laneX1) / 2, z = Raceway.garageZ(i), dx = 0, dz = 1 })
end

-- Checkpoints round the lap: about every CP studs, each facing the way cars go; the last is the
-- start line. `laps` laps of them in a row (a Grand Prix). { x, z, dx, dz, corner }, in track
-- space (Raceway.checkpointsWorld has them in the world).
Raceway.CP = 300
Raceway.RADIUS = 42 -- how close a car must pass a checkpoint's middle (the asphalt is 40 across)
function Raceway.checkpoints(laps: number?): { any }
	local per = math.max(4, math.floor(LENGTH / Raceway.CP + 0.5))
	local out = {}
	for _ = 1, laps or 1 do
		for i = 1, per do
			local x, z, dx, dz = Raceway.at(LENGTH * i / per)
			table.insert(out, { x = x, z = z, dx = dx, dz = dz, corner = false })
		end
	end
	return out
end

-- The quickest a lap can be driven (s): a car flat out the whole way, boosting. Times quicker
-- than this don't count.
Raceway.FASTEST = 115 * 1.5
function Raceway.minLap(): number
	return LENGTH / Raceway.FASTEST
end

-- ---------------------------------------------------------------------------------------------
-- The arena

-- The arena inside its wall, in track space: { x0, x1, z0, z1 } (the half turn swaps the ends).
Raceway.INSIDE = (function()
	local A = Raceway.ARENA
	local inset = Raceway.SIDEWALK + Raceway.WALL
	local xa, za = Raceway.fromCity(A.u0 + inset, A.v0 + inset)
	local xb, zb = Raceway.fromCity(A.u1 - inset, A.v1 - inset)
	return { x0 = math.min(xa, xb), x1 = math.max(xa, xb), z0 = math.min(za, zb), z1 = math.max(za, zb) }
end)()

-- The stands' and buildings' footprints (track space, { x0, x1, z0, z1 }): nothing else is put
-- on them (trees, lights, boards).
local AREAS = {
	{ Raceway.GRANDSTAND.x0 - 10, Raceway.GRANDSTAND.x1 + 6, Raceway.GRANDSTAND.z0 - 16, Raceway.GRANDSTAND.z1 + 16 },
}
for _, s in Raceway.STANDS do
	-- (Its width runs across the way it faces; rows go back behind its front.)
	local deep = 6 * (s.rows or 3) + 6
	local bx, bz = s.x - s.fx * deep, s.z - s.fz * deep
	if math.abs(s.fx) > 0.9 then
		-- (Room behind for its canopy, which reaches back over the top row.)
		local bx2 = bx - s.fx * 14
		table.insert(AREAS, { math.min(s.x, bx2) - 6, math.max(s.x, bx2) + 6, s.z - s.w / 2 - 12, s.z + s.w / 2 + 12 })
	elseif math.abs(s.fz) > 0.9 then
		local bz2 = bz - s.fz * 14
		table.insert(AREAS, { s.x - s.w / 2 - 12, s.x + s.w / 2 + 12, math.min(s.z, bz2) - 6, math.max(s.z, bz2) + 6 })
	else
		-- (A stand set at an angle: a box round all of it.)
		local r = s.w / 2 + 6
		local I = Raceway.INSIDE
		table.insert(AREAS, {
			math.max(I.x0, math.min(s.x, bx) - r),
			math.min(I.x1, math.max(s.x, bx) + r),
			math.max(I.z0, math.min(s.z, bz) - r),
			math.min(I.z1, math.max(s.z, bz) + r),
		})
	end
end
do
	local Z = Raceway.FANZONE
	table.insert(AREAS, { Z.x0, Z.x1, Z.z0, Z.z1 })
	for _, b in Raceway.PARKS do
		table.insert(AREAS, { b.x0, b.x1, b.z0, b.z1 })
	end
end
Raceway.AREAS = AREAS

-- Whether track-space (x, z) is inside the arena's wall (with `margin` to spare).
function Raceway.inArena(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local I = Raceway.INSIDE
	return x >= I.x0 + m and x <= I.x1 - m and z >= I.z0 + m and z <= I.z1 - m
end

-- Whether world (x, z) is in the arena (inside its wall, or `margin` past it): the city keeps its
-- traffic, people and props out, the land catch knows its floor.
function Raceway.inArenaWorld(x: number, z: number, margin: number?): boolean
	local lx, lz = Raceway.toLocal(x, z)
	return Raceway.inArena(lx, lz, -(margin or 0))
end

-- How far track-space (x, z) is from the raceway's own ground (the lap with its run-off, the
-- infield, the stands): 0 on it.
Raceway.APRON = 90 -- this far either side of the lap's middle
local function boxDistance(x: number, z: number, b: { number }): number
	local dx = math.max(0, b[1] - x, x - b[2])
	local dz = math.max(0, b[3] - z, z - b[4])
	return math.sqrt(dx * dx + dz * dz)
end
Raceway.boxDistance = boxDistance

function Raceway.distance(x: number, z: number): number
	if x < BOX.x0 - REACH or x > BOX.x1 + REACH or z < BOX.z0 - REACH or z > BOX.z1 + REACH then
		return math.max(BOX.x0 - x, x - BOX.x1, BOX.z0 - z, z - BOX.z1) - Raceway.APRON
	end
	local d = Raceway.nearest(x, z)
	local out = math.max(0, d - Raceway.APRON)
	if out > 0 and insideLoop(x, z) then
		out = 0
	end
	for _, b in AREAS do
		out = math.min(out, boxDistance(x, z, b))
	end
	return out
end

-- What covers the floor at track-space (x, z) (nil outside the arena): "Asphalt" on the lap and
-- the pit lane, "Sand" in the gravel traps outside the corners, "Pavement" under the garages,
-- stands and paddock, "Grass" (mown) everywhere else.
function Raceway.material(x: number, z: number): string?
	if not Raceway.inArena(x, z) then
		return nil
	end
	local d, s, side = Raceway.nearest(x, z)
	if d <= Raceway.HALF + 2 then
		return "Asphalt"
	end
	local G = Raceway.GARAGE
	if x >= PIT.laneX0 and x <= PIT.x1 and z >= PIT.z0 and z <= PIT.z1 then
		return "Asphalt"
	end
	local P = Raceway.PADDOCK
	if (x >= G.x0 and x <= G.x1 and z >= G.z0 - 10 and z <= Raceway.garageZ(G.count) + G.width / 2 + 10)
		or (x >= P.x0 and x <= P.x1 and z >= P.z0 and z <= P.z1)
	then
		return "Pavement"
	end
	for _, b in AREAS do
		if boxDistance(x, z, b) <= 0 then
			return "Pavement"
		end
	end
	if s and d <= Raceway.GRAVEL and d > Raceway.EDGE + Raceway.KERB then
		if Raceway.trap(s, side) then
			return "Sand"
		end
	end
	return "Grass"
end

-- Whether the side `side` of the lap at s (from the start line) is the outside of a corner, where
-- a gravel trap lies (from a little before the bend to a good way past it, where cars run wide).
function Raceway.trap(s: number, side: number): boolean
	local raw = (START_S + s) % LENGTH
	for _, p in PIECES do
		if p.kind == "arc" then
			-- Outside of a right-hand bend is the left (-1).
			if side == -p.turn then
				local from, to = p.s0 - 20, p.s0 + p.len + 60
				local r = raw
				if r < from then
					r += LENGTH
				end
				if r >= from and r <= to then
					return true
				end
			end
		end
	end
	return false
end

-- Whether the lap at s (from the start line) is in a bend (with a little either side): kerbs.
function Raceway.bend(s: number): Piece?
	local raw = (START_S + s) % LENGTH
	for _, p in PIECES do
		if p.kind == "arc" then
			local from, to = p.s0 - 12, p.s0 + p.len + 12
			local r = raw
			if r < from then
				r += LENGTH
			end
			if r >= from and r <= to then
				return p
			end
		end
	end
	return nil
end

-- The footbridge: over the back straight, its middle at this point of the lap.
do
	local p = PIECES[14] -- the back straight (corner 7's exit to the hairpin)
	local mid = p.s0 + p.len * 0.5
	Raceway.BRIDGE_S = (mid - START_S) % LENGTH
end

-- ---------------------------------------------------------------------------------------------
-- In the world

-- A spot ({ x, z, dx, dz } in track space) in the world.
function Raceway.spotToWorld(g: { [string]: number }): { [string]: number }
	local x, z = Raceway.toWorld(g.x, g.z)
	local dx, dz = Raceway.turnToWorld(g.dx, g.dz)
	return { x = x, z = z, dx = dx, dz = dz }
end
-- The grid's slots and the pit lane's arrival spots, in the world (same order as GRID, ARRIVE).
Raceway.WORLD_GRID = {}
for _, g in Raceway.GRID do
	table.insert(Raceway.WORLD_GRID, Raceway.spotToWorld(g))
end
Raceway.WORLD_ARRIVE = {}
for _, g in Raceway.ARRIVE do
	table.insert(Raceway.WORLD_ARRIVE, Raceway.spotToWorld(g))
end
Raceway.WORLD_START = (function()
	local x, z = Raceway.toWorld(Raceway.START.x, Raceway.START.z)
	return { x = x, z = z }
end)()

-- The checkpoints (Raceway.checkpoints) in the world, for the Grand Prix (shared/HubEvents).
function Raceway.checkpointsWorld(laps: number?): { any }
	local out = {}
	for _, c in Raceway.checkpoints(laps) do
		local x, z = Raceway.toWorld(c.x, c.z)
		local dx, dz = Raceway.turnToWorld(c.dx, c.dz)
		table.insert(out, { x = x, z = z, dx = dx, dz = dz, corner = c.corner })
	end
	return out
end

-- Whether world (x, z) is on the grid.
function Raceway.onGrid(x: number, z: number): boolean
	local lx, lz = Raceway.toLocal(x, z)
	return Raceway.onGridLocal(lx, lz)
end

-- How far world (x, z) is from the grid's box (0 on it).
function Raceway.gridDistance(x: number, z: number): number
	local lx, lz = Raceway.toLocal(x, z)
	local g = Raceway.GRID_BOX
	return boxDistance(lx, lz, { g.x0, g.x1, g.z0, g.z1 })
end

-- The lap's middle line in the world, every `every`th point of PATH ({ x, z } each).
function Raceway.outline(every: number?): { { number } }
	local out = {}
	for i = 1, #PATH, every or 1 do
		local x, z = Raceway.toWorld(PATH[i][1], PATH[i][2])
		table.insert(out, { x, z })
	end
	return out
end

return Raceway
