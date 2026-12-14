--!strict
-- The Cartopia Raceway: a real racing circuit in the farmland's +x/+z corner, outside the Farm
-- Loop (downtown Highvale has the opposite corner). The Hub Grand Prix is held here, and anyone
-- can drive free laps at any time.
--
--   - The lap: a long main straight (driven +z along x = 6110, the infield on its right), a
--     fast sweeping first corner, a tight left over the top, esses through the middle, a back
--     straight and a hairpin onto the bottom straight. 40 studs of asphalt, white edge lines,
--     red and white kerbs on every corner, gravel traps outside them.
--   - The pit lane, on the main straight's infield side, with ten garages and the control tower
--     behind it; the main grandstand across the track, smaller stands round the corners.
--   - The car park and the way in, off the Farm Loop on the south side.
--
-- Plain arithmetic (no Roblox calls), so shared/Landscape (the level ground under it), the tests
-- and the preview tools can use it; client/Raceway draws it and server/Raceway runs its laps.

local Raceway = {}

Raceway.NAME = "Cartopia Raceway"
Raceway.GROUND = 1 -- the levelled ground's top (Terrain), where cars drive
Raceway.TOP = Raceway.GROUND + 0.2 -- the painted surface's top (asphalt, lines, kerbs: parts)
Raceway.HALF = 20 -- half the asphalt's width
Raceway.LINE = 1.2 -- the white edge lines, just outside the asphalt
Raceway.KERB = 3.5 -- red and white kerbs outside the lines, round the corners
Raceway.EDGE = Raceway.HALF + Raceway.LINE -- the painted track's edge
Raceway.GRAVEL = 46 -- gravel traps reach this far from the middle, outside the corners
Raceway.BARRIER = 52 -- tyre walls and barriers stand this far from the middle at corners
Raceway.BARRIER_STRAIGHT = 32 -- ... and along the straights
Raceway.LAPS = 3 -- a Grand Prix's laps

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
	{ x = 5920, z = 6235, fx = 0, fz = -1, w = 110 }, -- outside turn 1's exit
	{ x = 5435, z = 5900, fx = 1, fz = 0, w = 90 }, -- outside turn 3
	{ x = 5690, z = 5840, fx = 0, fz = -1, w = 70 }, -- in the esses
	{ x = 5672, z = 4835, fx = 0.7071, fz = 0.7071, w = 70 }, -- outside the hairpin
}

-- The car park and the way in: off the Farm Loop's straight on the +x side, past the hairpin.
Raceway.CARPARK = { x0 = 5780, x1 = 6200, z0 = 4700, z1 = 4835 }
-- Where cars go through from the car park onto the bottom straight (a gap in the barrier).
Raceway.GATE = { x = 5940, w = 24 }
-- The road in, from the Farm Loop to the car park (shared/Landscape adds it to its roads).
Raceway.ROAD_IN = { { 5524, 4760 }, { 5600, 4765 }, { Raceway.CARPARK.x0 + 10, 4767 } }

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

-- Whether (x, z) is on the grid (a car stopped here joins a Grand Prix while one's open).
function Raceway.onGrid(x: number, z: number): boolean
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
-- start line. `laps` laps of them in a row (a Grand Prix). { x, z, dx, dz, corner }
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
-- The ground

-- How far (x, z) is outside the raceway's ground (0 on it): the lap with its run-off, the
-- infield, the stands, the car park and the road in. The land is levelled across it and eases
-- back into the fields over Raceway.BLEND.
Raceway.BLEND = 140
Raceway.APRON = 90 -- level ground this far either side of the lap's middle
local AREAS = {
	{ Raceway.GRANDSTAND.x0 - 10, Raceway.GRANDSTAND.x1 + 20, Raceway.GRANDSTAND.z0 - 30, Raceway.GRANDSTAND.z1 + 30 },
	{ Raceway.CARPARK.x0 - 20, Raceway.CARPARK.x1 + 20, Raceway.CARPARK.z0 - 20, Raceway.CARPARK.z1 + 20 },
}
for _, s in Raceway.STANDS do
	table.insert(AREAS, { s.x - s.w / 2 - 30, s.x + s.w / 2 + 30, s.z - 50, s.z + 50 })
end
Raceway.AREAS = AREAS

local function boxDistance(x: number, z: number, b: { number }): number
	local dx = math.max(0, b[1] - x, x - b[2])
	local dz = math.max(0, b[3] - z, z - b[4])
	return math.sqrt(dx * dx + dz * dz)
end

function Raceway.distance(x: number, z: number): number
	if x < BOX.x0 - REACH or x > BOX.x1 + REACH or z < BOX.z0 - REACH or z > BOX.z1 + REACH then
		-- (Rough, but only ever compared with BLEND and less.)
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
	-- The road in, with its verges.
	local r = Raceway.ROAD_IN
	for i = 1, #r - 1 do
		local a, b = r[i], r[i + 1]
		local vx, vz = b[1] - a[1], b[2] - a[2]
		local len2 = vx * vx + vz * vz
		local t = math.clamp(((x - a[1]) * vx + (z - a[2]) * vz) / len2, 0, 1)
		local dd = math.sqrt((x - a[1] - vx * t) ^ 2 + (z - a[2] - vz * t) ^ 2)
		out = math.min(out, math.max(0, dd - 30))
	end
	return out
end

-- What the ground at (x, z) is made of, on the raceway (nil off it): "Asphalt" under the lap,
-- the pit lane and the car park, "Sand" in the gravel traps outside the corners, "Pavement"
-- under the garages, stands and paddock, "Grass" (mown) everywhere else on it.
function Raceway.material(x: number, z: number): string?
	if Raceway.distance(x, z) > 0 then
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
	local C = Raceway.CARPARK
	if x >= C.x0 and x <= C.x1 and z >= C.z0 and z <= C.z1 then
		return "Asphalt"
	end
	local P = Raceway.PADDOCK
	if (x >= G.x0 and x <= G.x1 and z >= G.z0 - 10 and z <= Raceway.garageZ(G.count) + G.width / 2 + 10)
		or (x >= P.x0 and x <= P.x1 and z >= P.z0 and z <= P.z1)
		or boxDistance(x, z, AREAS[1]) <= 0
	then
		return "Pavement"
	end
	for i = 3, #AREAS do
		if boxDistance(x, z, AREAS[i]) <= 0 then
			return "Pavement"
		end
	end
	if s and d <= Raceway.GRAVEL then
		local trap = Raceway.trap(s, side)
		if trap then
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

return Raceway
