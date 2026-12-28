--!strict
-- The Cartopia Dragway: a quarter-mile drag strip in the spare land off the hub's +x, -z corner
-- (grid cell 1, -1: shared/TownSquare.SPARE, free since servers hold 20 players, 2026-12-18).
--
-- The strip runs from its start line, just in off the ring road on the cell's hub-side (+z)
-- edge, toward -z for a quarter mile (1,000 studs: the drag race screen's own scale,
-- client/DragStrip), then a shutdown area, a turn-off onto the return road and a sand trap. Cars
-- come in off the ring road (z = -700) straight into the two staging lanes, burn out in the box and
-- roll up to the line; they come back up the return road on the strip's +x side and out onto the
-- ring road again. The main grandstand faces the strip from its -x side; the timing tower, the
-- best-times board and the fan zone sit past the return road.
--
-- Positions in the strip's own frame: u across (+u toward world -x: the driver's left looking up
-- the strip) and s along it (s = 0 the start line, s = LENGTH the
-- finish). toWorld turns them into world x, z. Plain numbers so plain Luau (tests) can read the
-- layout; colours and parts are made only in build.

-- (Roblox's `game`, looked up so plain Luau (the tests) can load this too.)
local FlatPaint = (function(): any
	local env = (getfenv(1) :: any)
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FlatPaint")) :: any
		else (require :: any)("./FlatPaint")
end)()

local Dragway = {}

Dragway.NAME = "Cartopia Dragway"
Dragway.SX = 1250 -- the strip's middle line, world x
Dragway.SZ = -860 -- the start line, world z (the strip runs toward -z)
Dragway.LENGTH = 1000 -- start line to finish line (a quarter mile at the race screen's scale)
Dragway.SHUTDOWN = 1150 -- where the shutdown area ends (the sand trap after it)
Dragway.END = 1180 -- the catch net
Dragway.TOP = -0.5 -- the strip's surface top (the world roads' top, server/World RoadTop)
Dragway.LANE = 7.5 -- each lane's middle, either side of the strip's middle (client/DragStrip LANE)
Dragway.HALF = 16 -- half the asphalt's width (client/DragStrip ROAD)
Dragway.WALL = 24 -- the guard walls' middles, either side
Dragway.PAD = 330 -- the concrete launch pad reaches this far past the line
Dragway.STAGE = { s0 = -125, s1 = -70 } -- the staging lanes, off the ring road's kerb (s -135)
Dragway.BURNOUT = { s0 = -70, s1 = -24 } -- the wet burnout box
-- Where a car stops to race: in its lane, nose just behind the line.
Dragway.BOX = { s0 = -22, s1 = 2, half = 6 } -- along s, and across each lane's middle
Dragway.RETURN = { u = -60, half = 12 } -- the return road's middle and half-width (u)
Dragway.TURNOFF = { s0 = 1040, s1 = 1110 } -- the gap in the +x wall onto the return road
Dragway.GRAND = { u0 = 32, u1 = 118, s0 = 30, s1 = 430, tiers = 10 } -- the main grandstand (-x side)
Dragway.FAN = { u0 = -80, u1 = -230, s0 = -20, s1 = 240 } -- the fan zone past the return road
Dragway.PARK = { u0 = 140, u1 = 330, s0 = -112, s1 = 330, entry = 235 } -- the car park (-x side)
Dragway.PADDOCK = { u0 = -250, u1 = -560, s0 = 300, s1 = 860, lane = 290 } -- the race teams' pits (+x side)
Dragway.ROAD_KERB = -725 -- the ring road's -z kerb (server/World: road middle -700, half 22, kerb 3)

-- Strip frame (u, s) -> world (x, z).
function Dragway.toWorld(u: number, s: number): (number, number)
	return Dragway.SX - u, Dragway.SZ - s
end
-- World (x, z) -> strip frame (u, s).
function Dragway.toLocal(x: number, z: number): (number, number)
	return Dragway.SX - x, Dragway.SZ - z
end

-- The rectangles (u0, u1, s0, s1) the dragway paves or builds on.
local function rects(): { { number } }
	local S = Dragway
	local kerbS = S.SZ - S.ROAD_KERB -- the ring road's kerb, in s (negative)
	return {
		-- (Each is paved edge to edge: the meadow is cut away under exactly these.)
		-- The strip, walls and shoulders from the ring road to the catch net.
		{ -S.WALL - 4, S.WALL + 4, kerbS, S.END + 8 },
		-- The return road, from the turn-off back to the ring road, and the turn-off.
		{ S.RETURN.u - S.RETURN.half - 2, S.RETURN.u + S.RETURN.half + 2, kerbS, S.TURNOFF.s1 + 6 },
		{ S.RETURN.u + S.RETURN.half + 2, -S.WALL - 4, S.TURNOFF.s0, S.TURNOFF.s1 },
		-- The grandstand and its walk.
		{ S.WALL + 4, S.GRAND.u1, S.GRAND.s0 - 20, S.GRAND.s1 + 10 },
		-- The fan zone, timing tower and best-times board.
		{ S.FAN.u1, S.FAN.u0, S.FAN.s0, S.FAN.s1 },
		-- The car park, from the ring road's kerb.
		{ S.PARK.u0, S.PARK.u1, kerbS, S.PARK.s1 },
		-- The paddock and the lane in from the return road.
		{ S.PADDOCK.u1, S.PADDOCK.u0, S.PADDOCK.s0, S.PADDOCK.s1 },
		{ S.PADDOCK.u0, S.RETURN.u - S.RETURN.half - 2, S.PADDOCK.lane - 12, S.PADDOCK.lane + 12 },
	}
end
Dragway.rects = rects

-- The same rectangles in world x0, x1, z0, z1 (for the meadow's holes, server/World).
function Dragway.holes(): { { number } }
	local out = {}
	for _, r in rects() do
		local xa, za = Dragway.toWorld(r[1], r[3])
		local xb, zb = Dragway.toWorld(r[2], r[4])
		table.insert(out, { math.min(xa, xb), math.max(xa, xb), math.min(za, zb), math.max(za, zb) })
	end
	return out
end

-- Whether world (x, z) is anywhere the dragway uses, or within margin studs of it: world scenery
-- (trees, lamps, meadow props and paths) keeps off.
function Dragway.covers(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	for _, h in Dragway.holes() do
		if x >= h[1] - m and x <= h[2] + m and z >= h[3] - m and z <= h[4] + m then
			return true
		end
	end
	return false
end

-- Which lane (1 = +u, the grandstand's side; 2 = -u) world (x, z) is in a stopping box of, or nil.
function Dragway.boxAt(x: number, z: number): number?
	local u, s = Dragway.toLocal(x, z)
	local B = Dragway.BOX
	if s < B.s0 or s > B.s1 then
		return nil
	end
	if math.abs(u - Dragway.LANE) <= B.half then
		return 1
	elseif math.abs(u + Dragway.LANE) <= B.half then
		return 2
	end
	return nil
end

-- Whether world (x, z) is on the strip itself (between the walls, line to catch net).
function Dragway.onStrip(x: number, z: number): boolean
	local u, s = Dragway.toLocal(x, z)
	return math.abs(u) < Dragway.WALL and s > Dragway.STAGE.s0 and s < Dragway.END
end

-- The openings the dragway needs in the ring road's -z kerb (z = -700), as server/World's road()
-- takes them along that line: { side, x0, x1 }. The drive in to the staging lanes and the return
-- road's way out.
function Dragway.kerbGaps(): { { number } }
	local S = Dragway
	local inX0, inX1 = S.SX - S.HALF - 2, S.SX + S.HALF + 2
	local rx = S.SX - S.RETURN.u
	local px = S.SX - S.PARK.entry
	return {
		{ -1, inX0, inX1 },
		{ -1, rx - S.RETURN.half - 2, rx + S.RETURN.half + 2 },
		{ -1, px - 14, px + 14 },
	}
end
Dragway.ROAD_LINE = -700 -- the ring road those openings are on (along x)

-- A car's place to start in lane (1 or 2): world CFrame-ish (x, z, heading yaw).
function Dragway.slot(lane: number): (number, number)
	local u = if lane == 1 then Dragway.LANE else -Dragway.LANE
	return Dragway.toWorld(u, -9)
end

-- The grandstand's tiers rise this much each (the seats' tops are a tier's top + 1.1).
Dragway.RISE = 2.6
Dragway.SEAT_UP = 1.1

-- Every grandstand seat a fan may sit on (client/DragwayLife seats its crowd), row by row along the
-- benches (the aisles kept clear): { x, y over TOP, z, face x, face z, tier }. The fans face the
-- strip (-u: world +x).
function Dragway.seats(every: number?): { { number } }
	local G = Dragway.GRAND
	local e = every or 2.6
	local depth = (G.u1 - G.u0 - 14) / G.tiers
	local len = G.s1 - G.s0
	local out = {}
	for t = 0, G.tiers - 1 do
		local u = G.u0 + t * depth + depth * 0.4
		local y = (t + 1) * Dragway.RISE + Dragway.SEAT_UP
		for a = 0, 3 do
			local s = G.s0 + a * len / 4 + 6
			local s1 = G.s0 + (a + 1) * len / 4 - 6
			while s <= s1 do
				local x, z = Dragway.toWorld(u, s)
				table.insert(out, { x, y, z, 1, 0, t })
				s += e
			end
		end
	end
	return out
end

-- The dragway's spare land: its cell (grid cell 1, -1) out to the roads' kerbs round it.
Dragway.CELL = { x0 = 725, x1 = 2075, z0 = -2075, z1 = -725 }
-- Whether world (x, z) is in the dragway's cell (within margin of it): its woods are the dragway's
-- own (Dragway.trees), so the roads' verge trees (client/WorldLife) keep out.
function Dragway.inCell(x: number, z: number, margin: number?): boolean
	local C, m = Dragway.CELL, margin or 0
	return x >= C.x0 - m and x <= C.x1 + m and z >= C.z0 - m and z <= C.z1 + m
end

-- Kept clear of trees besides the paved rectangles: the roadside pylon by the drive in.
local function pylonBox(): { number }
	local S = Dragway
	local xa, za = S.toWorld(S.WALL + 12, S.STAGE.s0 - 14)
	local xb, zb = S.toWorld(S.WALL + 28, S.STAGE.s0 + 30)
	return { math.min(xa, xb), math.max(xa, xb), math.min(za, zb), math.max(za, zb) }
end

-- Whether (x, z) is clear for a tree reaching r: inside the cell, off everything the dragway paves
-- or builds (with room round it) and its light towers.
function Dragway.treeClear(x: number, z: number, r: number): boolean
	local C = Dragway.CELL
	if x < C.x0 + r + 4 or x > C.x1 - r - 4 or z < C.z0 + r + 4 or z > C.z1 - r - 4 then
		return false
	end
	if Dragway.covers(x, z, r + 10) then
		return false
	end
	local b = pylonBox()
	if x > b[1] - r and x < b[2] + r and z > b[3] - r and z < b[4] + r then
		return false
	end
	return true
end

-- The trees round the dragway (client/DragwayLife plants them, the towns' own pine and oak): three
-- rows along the cell's edges (the back row tallest, so the land past the strip reads as woods, not
-- an empty field), clumps on the open land between the dragway's parts, and the fan zone's beds.
-- { x, z, kind ("pine" | "oak"), scale, y (the ground's top, or nil: the meadow's) }. Seeded: the
-- same every time.
local treeCache: { { any } }? = nil
function Dragway.trees(): { { any } }
	if treeCache then
		return treeCache
	end
	local out = {}
	local seed = 6011
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local C = Dragway.CELL
	local function add(x: number, z: number, lo: number, hi: number, pine: number)
		local sc = lo + rnd() * (hi - lo)
		if Dragway.treeClear(x, z, 6.6 * sc) then
			table.insert(out, { x, z, if rnd() < pine then "pine" else "oak", sc })
		end
	end
	-- The edge rows: small in front, the back row (by the kerbs) tall.
	for _, row in { { 22, 16, 2.3, 3.1, 0.85 }, { 42, 19, 1.7, 2.4, 0.75 }, { 62, 26, 1.2, 1.8, 0.6 } } do
		local inset, step, lo, hi, pine = row[1], row[2], row[3], row[4], row[5]
		for a = C.x0 + 16, C.x1 - 16, step do
			add(a + (rnd() - 0.5) * 8, C.z0 + inset + (rnd() - 0.5) * 6, lo, hi, pine)
			add(a + (rnd() - 0.5) * 8, C.z1 - inset + (rnd() - 0.5) * 6, lo, hi, pine)
		end
		for a = C.z0 + 16, C.z1 - 16, step do
			add(C.x0 + inset + (rnd() - 0.5) * 6, a + (rnd() - 0.5) * 8, lo, hi, pine)
			add(C.x1 - inset + (rnd() - 0.5) * 6, a + (rnd() - 0.5) * 8, lo, hi, pine)
		end
	end
	-- Clumps on the open land: a loose grid, each spot a group or none.
	for gx = C.x0 + 90, C.x1 - 90, 64 do
		for gz = C.z0 + 90, C.z1 - 90, 64 do
			if rnd() < 0.6 then
				local n = 3 + math.floor(rnd() * 4)
				for _ = 1, n do
					add(gx + (rnd() - 0.5) * 50, gz + (rnd() - 0.5) * 50, 1.0, 2.0, 0.7)
				end
			end
		end
	end
	-- The fan zone's bed: a row of oaks along it (on the bed's top).
	local F = Dragway.FAN
	local bu = F.u1 + 14
	for s = F.s0 + 24, F.s1 - 20, 34 do
		local x, z = Dragway.toWorld(bu, s)
		table.insert(out, { x, z, "oak", 0.9 + rnd() * 0.25, Dragway.TOP + 0.8 })
	end
	treeCache = out
	return out
end

-- The car park's bays (client/DragwayLife parks fans' cars in some): { x, z, yaw } with the car's
-- nose toward its aisle (the game's cars face +Z).
function Dragway.parkBays(): { { number } }
	local S = Dragway
	local K = S.PARK
	local kerbS = S.SZ - S.ROAD_KERB
	local out = {}
	for _, au in { K.u0 + 40, (K.u0 + K.u1) / 2, K.u1 - 40 } do
		for _, side in { -1, 1 } do
			local mu = au + side * 22 -- the bay's middle, 9 in from its 18-deep end
			for s0 = kerbS + 40, K.s1 - 29, 11 do
				local x, z = S.toWorld(mu, s0 + 5.5)
				-- Nose toward the aisle: toward -side in u, i.e. world +side in x.
				table.insert(out, { x, z, if side > 0 then math.pi / 2 else -math.pi / 2 })
			end
		end
	end
	return out
end

-- The race teams' transporters in the paddock (client/DragwayLife draws them as the Raceway's):
-- { x, z, yaw, row, s, team }: each at the back of its pit, its awning side (the truck's +X, its
-- nose at -Z) toward the paddock's middle lane, over the gap behind its canopy.
Dragway.TEAMS = {
	{ "NITRO BROS", "#e53935", "#ffffff" },
	{ "QUARTER KINGS", "#1e88e5", "#ffd54f" },
	{ "BURNOUT CREW", "#fb8c00", "#14213d" },
	{ "REDLINE RACING", "#c62828", "#ffffff" },
	{ "TURBO TORTOISE", "#43a047", "#ffeb3b" },
	{ "SPARK PLUG CO", "#fdd835", "#14213d" },
	{ "LUCKY LAUNCH", "#8e24aa", "#b2ff59" },
	{ "HOLESHOT HEROES", "#00acc1", "#ffffff" },
	{ "PISTON PALS", "#ff7043", "#14213d" },
	{ "DRAGON DRAGSTERS", "#5e35b1", "#ffc531" },
}
-- The fan zone's food trucks (along s, hatch on +u), picnic tables and merch tents (open toward
-- -u), in the strip's frame: shared/Dragway builds them, client/DragwayLife puts people round them.
function Dragway.fanTrucks(): { any }
	local u = Dragway.FAN.u1 + 25
	return {
		{ u = u, s = 46, name = "TURBO TACOS", colour = "#2e7d32", trim = "#ffeb3b" },
		{ u = u, s = 112, name = "NITRO NACHOS", colour = "#ff7043", trim = "#fff3c4" },
		{ u = u, s = 178, name = "PISTON PIZZA", colour = "#c62828", trim = "#ffffff" },
	}
end
function Dragway.fanTables(): { any }
	local out = {}
	for k = 0, 7 do
		table.insert(out, { u = Dragway.FAN.u1 + (if k % 2 == 0 then 70 else 86), s = 34 + k * 24 })
	end
	return out
end
function Dragway.fanTents(): { any }
	local u = Dragway.FAN.u0 - 28
	local out = {}
	for k, i in { 1, 3, 5, 8 } do
		local t = Dragway.TEAMS[i]
		table.insert(out, { u = u, s = 70 + (k - 1) * 44, name = t[1], colour = t[2], trim = t[3] })
	end
	return out
end
-- Where the fan zone's people are (client/DragwayLife): { x, y over TOP, z, face x, face z, kind }
-- (kind "stand" | "sit" | "phone" | "clap" | "point"): queues at the hatches, shoppers at the
-- tents, diners on the picnic benches, a few strolling between.
function Dragway.fanSpots(): { { any } }
	local out = {}
	local function add(u: number, y: number, s: number, fu: number, fs: number, kind: string)
		local x, z = Dragway.toWorld(u, s)
		-- (Frame to world: +u is world -x, +s world -z.)
		table.insert(out, { x, y, z, -fu, -fs, kind })
	end
	for _, t in Dragway.fanTrucks() do
		-- A queue of three out from the hatch, the first at the counter.
		for q = 0, 2 do
			add(t.u + 9 + q * 3, 0, t.s - 2 + (q % 2) * 1.2, -1, 0, if q == 0 then "point" elseif q == 1 then "phone" else "stand")
		end
	end
	for k, pt in Dragway.fanTables() do
		for _, d in { -4.4, 4.4 } do
			if (k + (if d > 0 then 1 else 0)) % 3 ~= 0 then
				add(pt.u + d, 2.3, pt.s - 2, if d > 0 then -1 else 1, 0, "sit")
			end
		end
	end
	for k, mt in Dragway.fanTents() do
		add(mt.u - 7 - 2.6, 0, mt.s - 2, 1, 0, if k % 2 == 0 then "point" else "stand")
		add(mt.u - 7 - 2.4, 0, mt.s + 2.4, 1, 0.2, "phone")
	end
	-- Strollers in the open between, facing every which way (seeded).
	local seed = 991
	for _ = 1, 10 do
		seed = (seed * 1103515245 + 12345) % 2147483648
		local a = seed / 2147483648
		seed = (seed * 1103515245 + 12345) % 2147483648
		local b = seed / 2147483648
		local ang = a * 6.283
		add(Dragway.FAN.u1 + 95 + b * 15, 0, 40 + a * 190, math.cos(ang), math.sin(ang), if b < 0.3 then "clap" else "stand")
	end
	return out
end

Dragway.TRUCK_U = 96 -- a transporter's middle, out from the paddock's middle lane
Dragway.CANOPY = { 26, 78 } -- a pit's canopy, out from the middle lane (the awning's past it)
function Dragway.pits(): { { any } }
	local D = Dragway.PADDOCK
	local mu = (D.u0 + D.u1) / 2
	local per = 5
	local gap = (D.s1 - D.s0 - 40) / per
	local out = {}
	for i, t in Dragway.TEAMS do
		local row = if i <= per then 1 else -1
		local k = (i - 1) % per
		local s = D.s0 + 20 + gap * (k + 0.5)
		local x, z = Dragway.toWorld(mu + row * Dragway.TRUCK_U, s)
		-- (Row +1's lane is toward world +x: the truck's +X there at yaw 0; row -1's the other way.)
		table.insert(out, { x = x, z = z, yaw = if row > 0 then 0 else math.pi, row = row, s = s, team = t })
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Building it (Roblox only).

function Dragway.build(parent: Instance): Model
	local S = Dragway
	local m = Instance.new("Model")
	m.Name = "Dragway"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m.Parent = parent
	-- The smaller dressing streams in and out like the rest of the world (the crowd, the car park,
	-- the paddock, the fan zone): only the strip, its walls, the stand and the signs stay loaded.
	local detail = Instance.new("Model")
	detail.Name = "DragwayDetail"
	detail.Parent = parent
	local M = Enum.Material
	local function hexc(h: string): Color3
		return Color3.fromHex(h)
	end
	local ASPHALT = hexc("#3a3d42")
	local CONCRETE = hexc("#c9c6bd")
	local CONCRETE_DARK = hexc("#a9a59b")
	local WET = hexc("#6f7378")
	local WHITE = hexc("#f4f4ef")
	local YELLOW = hexc("#f2c94c")
	local RED = hexc("#e53935")
	local NAVY = hexc("#13213d")
	local STEEL = hexc("#5d6670")
	local DARK = hexc("#22262b")
	local GOLD = hexc("#ffc531")
	local ORANGE = hexc("#ff7a1a")
	local SEAT_BLUE = hexc("#2f6fe4")
	local SEAT_RED = hexc("#e2453c")
	local SAND = hexc("#d8c08a")
	local GRASS = hexc("#7fae4e")
	local Y = S.TOP

	local function part(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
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
	-- The strip's frame: local +x = +u, local +z = +s, at the start line on the surface.
	local FRAME = CFrame.new(S.SX, Y, S.SZ) * CFrame.Angles(0, math.pi, 0)
	-- A CFrame at (u, y over the surface, s) in the strip's frame, turned by yaw about up.
	local function at(u: number, y: number, s: number, yaw: number?): CFrame
		return FRAME * CFrame.new(u, y, s) * CFrame.Angles(0, yaw or 0, 0)
	end
	-- A box from (u0, s0) to (u1, s1), y0 to y1 over the surface.
	local function slab(into: Instance, name: string, u0: number, u1: number, s0: number, s1: number, y0: number, y1: number, color: Color3, opts: { [string]: any }?): Part?
		if u1 - u0 < 0.05 or s1 - s0 < 0.05 or y1 - y0 < 0.01 then
			return nil
		end
		local made = part(into, name, Vector3.new(u1 - u0, y1 - y0, s1 - s0), at((u0 + u1) / 2, (y0 + y1) / 2, (s0 + s1) / 2), color, opts)
		-- (Paint: on the ground, a hair thick. Flush with it up close.)
		if y0 == 0 and y1 <= 0.13 and opts and opts.CanCollide == false then
			FlatPaint.mark(made, y1, y1 / 3)
		end
		return made
	end
	local function sign(board: BasePart, face: Enum.NormalId, text: string, canvas: Vector2, colour: Color3?, stroke: boolean?)
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = canvas
		gui.LightInfluence = 0
		gui.Parent = board
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.Size = UDim2.fromScale(0.92, 0.8)
		t.Position = UDim2.fromScale(0.04, 0.1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = colour or WHITE
		if stroke then
			t.TextStrokeTransparency = 0.2
			t.TextStrokeColor3 = DARK
		end
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(t, "LuckiestGuy")
		t.Parent = gui
		return gui
	end

	local strip = Instance.new("Model")
	strip.Name = "Strip"
	strip.Parent = m
	local kerbS = S.SZ - S.ROAD_KERB

	-- ── The surface: staging concrete, the wet burnout box, the launch pad, asphalt to the end ──
	local T = 1 -- surfaces are slabs a stud thick, their tops at the road's top
	local W = S.WALL + 4 -- the surface reaches past the walls (they stand on it)
	local IN = S.WALL - 1.2 -- the walls' inner faces
	slab(strip, "Staging", -W, W, kerbS, S.BURNOUT.s0, -T, 0, CONCRETE_DARK, { Material = M.Concrete })
	slab(strip, "Burnout", -W, W, S.BURNOUT.s0, S.BURNOUT.s1, -T, 0, WET, { Material = M.Slate, Reflectance = 0.08 })
	slab(strip, "LaunchPad", -W, W, S.BURNOUT.s1, S.PAD, -T, 0, CONCRETE, { Material = M.Concrete })
	-- The asphalt in pieces of at most 400, side by side.
	do
		local a = S.PAD
		while a < S.SHUTDOWN - 0.01 do
			local b = math.min(S.SHUTDOWN, a + 400)
			slab(strip, "Asphalt", -W, W, a, b, -T, 0, ASPHALT, { Material = M.Asphalt })
			a = b
		end
	end
	-- The sand trap and catch net past the shutdown area.
	slab(strip, "SandTrap", -W, W, S.SHUTDOWN, S.END + 8, -T, 0.4, SAND, { Material = M.Sand })
	for _, u in { -IN, -IN / 2, 0, IN / 2, IN } do
		part(strip, "NetPost", Vector3.new(1.4, 16, 1.4), at(u, 8, S.END + 2), STEEL, { Material = M.Metal })
	end
	part(strip, "CatchNet", Vector3.new(IN * 2, 14, 0.4), at(0, 8.5, S.END + 2), hexc("#ffb300"), { Material = M.ForceField, Transparency = 0.35 })
	part(strip, "NetTop", Vector3.new(IN * 2 + 2, 0.8, 0.8), at(0, 16, S.END + 2), STEEL, { Material = M.Metal })

	-- ── Paint (thin, raised a hair, never collides) ─────────────────────────────────────────────
	local P = 0.12
	local function paint(name: string, u0: number, u1: number, s0: number, s1: number, colour: Color3)
		slab(strip, name, u0, u1, s0, s1, 0, P, colour, { CanCollide = false, CanQuery = false })
	end
	-- The middle line and the lanes' outer lines, the full length (broken where the finish and
	-- shutdown lines cross them: two colours at one height flicker).
	local RED0, RED1 = S.TURNOFF.s1 + 4, S.TURNOFF.s1 + 5.5
	local function long(name: string, u: number, from: number)
		for _, run in { { from, S.LENGTH - 2 }, { S.LENGTH + 2, RED0 }, { RED1, S.SHUTDOWN } } do
			paint(name, u - 0.4, u + 0.4, run[1], run[2], WHITE)
		end
	end
	long("MiddleLine", 0, S.BURNOUT.s1)
	long("EdgeLine", -S.HALF, S.STAGE.s0 + 4)
	long("EdgeLine", S.HALF, S.STAGE.s0 + 4)
	-- The start line (white), the finish line (chequered) and the shutdown line (red).
	paint("StartLine", -S.HALF, S.HALF, -0.6, 0.6, WHITE)
	do
		local n, w = 16, S.HALF * 2 / 16
		for row = 0, 1 do
			for i = 0, n - 1 do
				paint("FinishCheck", -S.HALF + i * w, -S.HALF + (i + 1) * w, S.LENGTH - 2 + row * 2, S.LENGTH + row * 2, if (i + row) % 2 == 0 then WHITE else DARK)
			end
		end
	end
	paint("ShutdownLine", -S.HALF, S.HALF, RED0, RED1, RED)
	-- Each lane's stopping box: a yellow outline just behind the line.
	for _, lane in { 1, -1 } do
		local u = lane * S.LANE
		local B = S.BOX
		paint("BoxLine", u - B.half, u + B.half, B.s0, B.s0 + 0.8, YELLOW)
		paint("BoxLine", u - B.half, u - B.half + 0.8, B.s0, -1.2, YELLOW)
		paint("BoxLine", u + B.half - 0.8, u + B.half, B.s0, -1.2, YELLOW)
	end
	-- The tyre-rubber "grooves" down each lane over the launch pad: dark strips that fade out.
	for _, lane in { 1, -1 } do
		for _, k in { -1, 1 } do
			local u = lane * S.LANE + k * 2.3
			for i = 0, 5 do
				local s0, s1 = i * 50, i * 50 + 50
				slab(strip, "Rubber", u - 0.8, u + 0.8, s0, s1, 0, P * 0.6, hexc("#2b2d31"), { CanCollide = false, CanQuery = false, Transparency = 0.45 + i * 0.09 })
			end
		end
	end

	-- ── Guard walls: concrete barriers with a catch fence on top ───────────────────────────────
	local walls = Instance.new("Model")
	walls.Name = "Walls"
	walls.Parent = m
	local function barrier(u: number, s0: number, s1: number, stripes: boolean)
		if s1 - s0 < 1 then
			return
		end
		local mid, len = (s0 + s1) / 2, s1 - s0
		part(walls, "BarrierFoot", Vector3.new(2.8, 1.4, len), at(u, 0.7, mid), CONCRETE, { Material = M.Concrete })
		part(walls, "Barrier", Vector3.new(1.6, 2.6, len), at(u, 2.7, mid), CONCRETE, { Material = M.Concrete })
		part(walls, "BarrierCap", Vector3.new(1.9, 0.4, len), at(u, 4.2, mid), WHITE, { Material = M.Concrete })
		-- Red and white blocks along the first stretch past the line (where the crowd looks).
		if stripes then
			local n = math.floor(len / 8)
			for i = 0, n - 1 do
				if i % 2 == 0 then
					part(walls, "BarrierStripe", Vector3.new(1.7, 1.2, 7.8), at(u, 3.1, s0 + i * 8 + 4), RED, { Material = M.SmoothPlastic })
				end
			end
		end
		-- The catch fence: posts every 20 studs and a see-through mesh panel.
		local posts = math.max(1, math.floor(len / 20))
		for i = 0, posts do
			local s = s0 + len * i / posts
			part(walls, "FencePost", Vector3.new(0.6, 9, 0.6), at(u, 8.9, s), STEEL, { Material = M.Metal })
		end
		part(walls, "FenceMesh", Vector3.new(0.2, 8.2, len), at(u, 8.6, mid), hexc("#b0bec5"), { Material = M.ForceField, Transparency = 0.55, CanCollide = false })
		part(walls, "FenceRail", Vector3.new(0.5, 0.5, len), at(u, 12.8, mid), STEEL, { Material = M.Metal })
	end
	-- -u side (+x world, the return road's side): open at the turn-off.
	barrier(S.WALL, S.BURNOUT.s0, S.END + 4, true)
	barrier(-S.WALL, S.BURNOUT.s0, S.TURNOFF.s0, true)
	barrier(-S.WALL, S.TURNOFF.s1, S.END + 4, false)
	-- The far end, behind the catch net.
	part(walls, "EndWall", Vector3.new(S.WALL * 2 + 3, 4, 2.4), at(0, 2, S.END + 6), CONCRETE, { Material = M.Concrete })
	-- Tyre stacks at the walls' ends and round the turn-off.
	local function tyres(u: number, s: number)
		for k = 0, 2 do
			local t = part(walls, "Tyre", Vector3.new(1.4, 3.6, 3.6), at(u, 0.7 + k * 1.4, s) * CFrame.Angles(0, 0, math.pi / 2), DARK, { Shape = Enum.PartType.Cylinder, Material = M.Rubber })
			t.CastShadow = false
		end
	end
	for _, u in { S.WALL, -S.WALL } do
		tyres(u, S.BURNOUT.s0 - 2)
	end
	tyres(-S.WALL, S.TURNOFF.s0 - 2)
	tyres(-S.WALL, S.TURNOFF.s1 + 2)

	-- ── Distance boards past the walls, facing the cars coming down the strip ────────────────────
	for _, mark in { { 60, "60 FT" }, { 330, "330 FT" }, { 500, "1/8 MILE" }, { 750, "1000 FT" }, { S.LENGTH, "FINISH" } } do
		for _, side in { 1, -1 } do
			-- (The finish line's stand outside its gantry's legs.)
			local u = side * (S.WALL + (if mark[2] == "FINISH" then 13 else 5))
			for _, k in { -1, 1 } do
				part(walls, "MarkPost", Vector3.new(0.6, 12, 0.6), at(u + k * 3.4, 6, mark[1]), STEEL, { Material = M.Metal })
			end
			local board = part(walls, "MarkBoard", Vector3.new(8, 3.2, 0.5), at(u, 13.4, mark[1]), NAVY, { Material = M.SmoothPlastic })
			part(walls, "MarkFrame", Vector3.new(8.6, 3.8, 0.3), at(u, 13.4, mark[1] + 0.35), if mark[2] == "FINISH" then GOLD else WHITE, { Material = M.Metal })
			sign(board, Enum.NormalId.Front, mark[2], Vector2.new(300, 120), if mark[2] == "FINISH" then GOLD else WHITE)
		end
	end

	-- ── The Christmas tree: the start lights between the lanes, just past the line ─────────────
	-- (client/DragStrip lights Lamp1..3 for the countdown: here the three ambers, top to bottom.)
	local tree = Instance.new("Model")
	tree.Name = "StartLights"
	tree.Parent = m
	local TS = 7 -- the tree's place past the line
	part(tree, "TreeFoot", Vector3.new(3.2, 0.6, 3.2), at(0, 0.3, TS), STEEL, { Material = M.DiamondPlate })
	part(tree, "TreePole", Vector3.new(0.9, 9, 0.9), at(0, 4.5, TS), STEEL, { Material = M.Metal })
	local head = part(tree, "TreeHead", Vector3.new(2.6, 9.6, 1.6), at(0, 13.6, TS), DARK, { Material = M.Metal })
	head.CastShadow = true
	part(tree, "TreeVisor", Vector3.new(2.8, 0.3, 2.2), at(0, 18.5, TS - 0.2), DARK, { Material = M.Metal })
	-- Each side's bulbs face its own lane's driver (back toward the line, -s).
	local rows = {
		{ name = "Stage1", y = 17.4, colour = hexc("#fff8e1") },
		{ name = "Stage2", y = 16.4, colour = hexc("#fff8e1") },
		{ name = "Lamp1", y = 15.0, colour = ORANGE },
		{ name = "Lamp2", y = 13.6, colour = ORANGE },
		{ name = "Lamp3", y = 12.2, colour = ORANGE },
		{ name = "Go", y = 10.8, colour = hexc("#34e36a") },
		{ name = "Foul", y = 9.4, colour = RED },
	}
	for _, r in rows do
		for _, side in { -1, 1 } do
			local bulb = part(tree, if side > 0 then r.name else `{r.name}B`, Vector3.new(0.4, 1, 1), at(side * 0.65, r.y, TS - 0.85) * CFrame.Angles(0, math.pi / 2, 0), r.colour:Lerp(DARK, 0.6), { Shape = Enum.PartType.Cylinder, Material = M.SmoothPlastic, CanCollide = false })
			bulb:SetAttribute("On", r.colour:ToHex())
			bulb:SetAttribute("Off", r.colour:Lerp(DARK, 0.6):ToHex())
		end
	end
	-- The staging beam boxes at the line, either side of each lane.
	for _, lane in { 1, -1 } do
		for _, k in { -1, 1 } do
			part(tree, "BeamBox", Vector3.new(0.8, 1.2, 1.6), at(lane * S.LANE + k * 5.8, 0.6, 0.6), hexc("#ffd54f"), { Material = M.SmoothPlastic })
		end
	end

	-- ── The finish gantry: both lanes' time and speed boards ───────────────────────────────────
	local gantry = Instance.new("Model")
	gantry.Name = "FinishGantry"
	gantry.Parent = m
	local GH = 26
	for _, side in { 1, -1 } do
		local u = side * (S.WALL + 4)
		part(gantry, "GantryLeg", Vector3.new(2, GH, 2), at(u, GH / 2, S.LENGTH), STEEL, { Material = M.Metal, CastShadow = true })
		part(gantry, "GantryFoot", Vector3.new(3.4, 1, 3.4), at(u, 0.5, S.LENGTH), CONCRETE, { Material = M.Concrete })
	end
	part(gantry, "GantryBeam", Vector3.new((S.WALL + 4) * 2 + 2, 2.4, 2.4), at(0, GH, S.LENGTH), STEEL, { Material = M.Metal, CastShadow = true })
	local fin = part(gantry, "FinishBanner", Vector3.new((S.WALL + 4) * 2 - 6, 4.6, 0.6), at(0, GH - 4, S.LENGTH), NAVY)
	sign(fin, Enum.NormalId.Front, "FINISH", Vector2.new(640, 96), GOLD)
	sign(fin, Enum.NormalId.Back, "FINISH", Vector2.new(640, 96), GOLD)
	-- Each lane's board over its lane, facing back down the strip (toward the grandstand and the
	-- line): lane number, elapsed time and speed (server/DragLanes writes them).
	for i, lane in { 1, -1 } do
		local u = lane * S.LANE
		local board = part(gantry, `Board{i}`, Vector3.new(13, 7.4, 0.8), at(u, GH + 5, S.LENGTH), DARK, { Material = M.SmoothPlastic, CastShadow = true })
		part(gantry, "BoardFrame", Vector3.new(14, 8.4, 0.5), at(u, GH + 5, S.LENGTH + 0.5), GOLD, { Material = M.Metal })
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Times"
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(400, 228)
		gui.LightInfluence = 0
		gui.Parent = board
		local function lbl(name: string, text: string, y: number, h: number, colour: Color3)
			local t = Instance.new("TextLabel")
			t.Name = name
			t.Size = UDim2.new(0.9, 0, 0, h)
			t.Position = UDim2.new(0.05, 0, 0, y)
			t.BackgroundTransparency = 1
			t.Text = text
			t.TextScaled = true
			t.Font = Enum.Font.LuckiestGuy
			t.TextColor3 = colour
			local SignText = require(script.Parent:WaitForChild("SignText")) :: any
			SignText.mark(t, "LuckiestGuy")
			t.Parent = gui
		end
		lbl("Lane", `LANE {i}`, 8, 44, if i == 1 then SEAT_BLUE:Lerp(WHITE, 0.3) else ORANGE)
		lbl("Time", "0.000", 60, 96, hexc("#ffe066"))
		lbl("Speed", "--- KM/H", 166, 50, WHITE)
	end

	-- ── Staging: the drive in, lane signs and the burnout box's water ──────────────────────────
	local stage = Instance.new("Model")
	stage.Name = "Staging"
	stage.Parent = m
	-- The entrance arch over the drive in.
	local AH = 24
	for _, side in { 1, -1 } do
		local u = side * (S.WALL + 3)
		part(stage, "ArchLeg", Vector3.new(3, AH, 3), at(u, AH / 2, S.STAGE.s0 + 14), NAVY, { Material = M.Metal, CastShadow = true })
		part(stage, "ArchLegTrim", Vector3.new(3.6, 1, 3.6), at(u, 1, S.STAGE.s0 + 14), GOLD, { Material = M.Metal })
		part(stage, "ArchLegTrim", Vector3.new(3.6, 1, 3.6), at(u, AH - 1, S.STAGE.s0 + 14), GOLD, { Material = M.Metal })
	end
	local arch = part(stage, "ArchSign", Vector3.new((S.WALL + 3) * 2 + 4, 7, 2), at(0, AH + 2.5, S.STAGE.s0 + 14), NAVY, { CastShadow = true })
	part(stage, "ArchTrim", Vector3.new((S.WALL + 3) * 2 + 5, 0.8, 2.4), at(0, AH + 6.4, S.STAGE.s0 + 14), GOLD, { Material = M.Metal })
	part(stage, "ArchTrim", Vector3.new((S.WALL + 3) * 2 + 5, 0.8, 2.4), at(0, AH - 1.4, S.STAGE.s0 + 14), GOLD, { Material = M.Metal })
	sign(arch, Enum.NormalId.Front, "CARTOPIA DRAGWAY", Vector2.new(720, 92), WHITE)
	sign(arch, Enum.NormalId.Back, "CARTOPIA DRAGWAY", Vector2.new(720, 92), WHITE)
	-- A tall roadside sign beside the drive in, facing both ways along the ring road, so drivers
	-- going round the hub see where the strip is before they reach it.
	do
		local pu, ps0, ps1 = S.WALL + 20, S.STAGE.s0 - 6, S.STAGE.s0 + 22
		local pm = (ps0 + ps1) / 2
		for _, ps in { ps0 + 3, ps1 - 3 } do
			part(stage, "PylonLeg", Vector3.new(1.6, 30, 1.6), at(pu, 15, ps), STEEL, { Material = M.Metal, CastShadow = true })
			part(stage, "PylonFoot", Vector3.new(3, 0.8, 3), at(pu, 0.4, ps), CONCRETE, { Material = M.Concrete })
		end
		local top = part(stage, "PylonSign", Vector3.new(1.2, 9, ps1 - ps0), at(pu, 25, pm), NAVY, { CastShadow = true })
		part(stage, "PylonTrim", Vector3.new(1.9, 0.8, ps1 - ps0 + 1), at(pu, 29.9, pm), GOLD, { Material = M.Metal })
		part(stage, "PylonTrim", Vector3.new(1.9, 0.8, ps1 - ps0 + 1), at(pu, 20.1, pm), GOLD, { Material = M.Metal })
		local low = part(stage, "PylonSub", Vector3.new(1.2, 4.4, ps1 - ps0 - 4), at(pu, 17, pm), ORANGE)
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			sign(top, face, "CARTOPIA DRAGWAY", Vector2.new(560, 180), WHITE)
			sign(low, face, "DRAG RACING", Vector2.new(480, 92), WHITE, true)
		end
		for k = -3, 3 do
			part(stage, "PylonBulb", Vector3.new(0.8, 0.8, 0.8), at(pu, 30.8, pm + k * 3.6), hexc("#fff3c4"), { Shape = Enum.PartType.Ball, Material = M.Neon, CanCollide = false })
		end
	end
	-- Lights strung under the arch.
	for k = -6, 6 do
		part(stage, "ArchBulb", Vector3.new(0.9, 0.9, 0.9), at(k * 4.2, AH - 2.4, S.STAGE.s0 + 14), hexc("#fff3c4"), { Shape = Enum.PartType.Ball, Material = M.Neon, CanCollide = false })
	end
	-- A lane sign hanging over each staging lane.
	for i, lane in { 1, -1 } do
		local u = lane * S.LANE
		local s = S.BURNOUT.s0 - 6
		for _, k in { -1, 1 } do
			part(stage, "LanePost", Vector3.new(0.7, 16, 0.7), at(u + k * 6.6, 8, s), STEEL, { Material = M.Metal })
		end
		local b = part(stage, `LaneSign{i}`, Vector3.new(12.6, 3.8, 0.6), at(u, 14.4, s), if i == 1 then SEAT_BLUE else ORANGE)
		sign(b, Enum.NormalId.Front, `LANE {i}`, Vector2.new(300, 90), WHITE, true)
		sign(b, Enum.NormalId.Back, `LANE {i}`, Vector2.new(300, 90), WHITE, true)
	end
	-- Water hoses by the burnout box.
	for _, side in { 1, -1 } do
		local u = side * (S.WALL - 3.2)
		part(stage, "HoseReel", Vector3.new(1.2, 3.2, 3.2), at(u, 2.2, S.BURNOUT.s0 + 6) * CFrame.Angles(0, 0, math.pi / 2), hexc("#d32f2f"), { Shape = Enum.PartType.Cylinder, Material = M.Metal })
		part(stage, "HoseStand", Vector3.new(0.6, 2, 0.6), at(u, 1, S.BURNOUT.s0 + 6), STEEL, { Material = M.Metal })
	end
	-- "STOP IN THE BOX TO RACE": a board past each wall by the burnout box, facing the cars rolling
	-- up (-s). (Until 2026-12-23 it stood side-on by the box, and from the box it hid the fan
	-- zone's best-times board behind it.)
	for _, side in { 1, -1 } do
		local u = side * (S.WALL + 9)
		for _, k in { -1, 1 } do
			part(stage, "HowPost", Vector3.new(0.7, 9, 0.7), at(u + k * 5, 4.5, -46), STEEL, { Material = M.Metal })
		end
		local b = part(stage, "HowSign", Vector3.new(13, 4.4, 0.6), at(u, 10.6, -46), YELLOW)
		part(stage, "HowFrame", Vector3.new(13.6, 5, 0.3), at(u, 10.6, -45.55), DARK, { Material = M.Metal })
		sign(b, Enum.NormalId.Front, "STOP IN THE BOX TO RACE", Vector2.new(440, 150), DARK)
		-- (Its back, seen from the boxes: the dragway's name, not a blank board.)
		local back = part(stage, "HowBack", Vector3.new(13, 4.4, 0.2), at(u, 10.6, -45.3), NAVY)
		sign(back, Enum.NormalId.Back, "CARTOPIA DRAGWAY", Vector2.new(440, 110), GOLD)
	end

	-- ── The return road: from the turn-off back up beside the strip to the ring road ───────────
	local ret = Instance.new("Model")
	ret.Name = "ReturnRoad"
	ret.Parent = m
	local ru, rh = S.RETURN.u, S.RETURN.half
	-- The road itself, in pieces, with white edge lines; the turn-off joins it at the far end.
	do
		local a = kerbS
		local stop = S.TURNOFF.s1 + 6
		while a < stop - 0.01 do
			local b = math.min(stop, a + 400)
			slab(ret, "ReturnAsphalt", ru - rh - 2, ru + rh + 2, a, b, -T, 0, ASPHALT, { Material = M.Asphalt })
			a = b
		end
		slab(ret, "TurnOff", ru + rh + 2, -W, S.TURNOFF.s0, S.TURNOFF.s1, -T, 0, ASPHALT, { Material = M.Asphalt })
		for _, k in { -1, 1 } do
			slab(ret, "ReturnLine", ru + k * (rh - 1.6) - 0.35, ru + k * (rh - 1.6) + 0.35, kerbS + 6, S.TURNOFF.s0 - 2, 0, P, WHITE, { CanCollide = false, CanQuery = false })
		end
		-- Arrows pointing back to the ring road, every 160 studs.
		for s = 120, S.TURNOFF.s0 - 80, 160 do
			slab(ret, "ReturnArrow", ru - 0.6, ru + 0.6, s, s + 12, 0, P, WHITE, { CanCollide = false, CanQuery = false })
			for _, k in { -1, 1 } do
				FlatPaint.mark(part(ret, "ReturnArrowHead", Vector3.new(0.9, P, 6), at(ru + k * 1.8, P / 2, s + 1.6, k * 0.65), WHITE, { CanCollide = false, CanQuery = false }), P, P / 3)
			end
		end
		-- A low kerb between the return road and the fan zone.
		-- (Open where the paddock's lane comes in.)
		slab(ret, "ReturnKerb", ru - rh - 1.6, ru - rh, kerbS + 4, S.PADDOCK.lane - 12, 0, 0.6, CONCRETE, { Material = M.Concrete })
		slab(ret, "ReturnKerb", ru - rh - 1.6, ru - rh, S.PADDOCK.lane + 12, S.TURNOFF.s1 + 6, 0, 0.6, CONCRETE, { Material = M.Concrete })
	end

	-- ── The grandstand on the -x side (+u) ──────────────────────────────────────────────────────
	local stand = Instance.new("Model")
	stand.Name = "Grandstand"
	stand.Parent = m
	local G = S.GRAND
	local tiers = G.tiers
	local depth = (G.u1 - G.u0 - 14) / tiers -- each tier's depth (the back walk takes 14)
	local rise = S.RISE
	local len = G.s1 - G.s0
	local mid = (G.s0 + G.s1) / 2
	-- Paving under it all, and the walk out front between the strip's edge and the first tier.
	slab(stand, "StandPaving", S.WALL + 4, G.u1, G.s0 - 20, G.s1 + 10, -T, 0, CONCRETE_DARK, { Material = M.Concrete })
	for t = 0, tiers - 1 do
		local u0 = G.u0 + t * depth
		local y = (t + 1) * rise
		slab(stand, "Tier", u0, u0 + depth, G.s0, G.s1, 0, y, CONCRETE, { Material = M.Concrete })
		-- Seat rows: a coloured bench along the tier, broken by the aisles.
		for a = 0, 3 do
			local s0 = G.s0 + a * len / 4 + 4
			local s1 = G.s0 + (a + 1) * len / 4 - 4
			local colour = if (t + a) % 2 == 0 then SEAT_BLUE else SEAT_RED
			slab(stand, "Bench", u0 + depth * 0.25, u0 + depth * 0.55, s0, s1, y, y + 1.1, colour, { Material = M.SmoothPlastic })
			slab(stand, "BenchBack", u0 + depth * 0.55, u0 + depth * 0.62, s0, s1, y, y + 2.4, colour:Lerp(DARK, 0.15), { Material = M.SmoothPlastic })
		end
	end
	-- The aisle stairs (light steps up each aisle) and handrails.
	for a = 1, 3 do
		local s = G.s0 + a * len / 4
		for t = 0, tiers - 1 do
			local u0 = G.u0 + t * depth
			slab(stand, "Step", u0, u0 + depth / 2, s - 3.2, s + 3.2, (t + 1) * rise - 0.01, (t + 1) * rise + rise / 2, CONCRETE_DARK, { Material = M.Concrete })
		end
		local top = tiers * rise
		local h = math.sqrt((tiers * depth) ^ 2 + top ^ 2)
		local ang = math.atan2(top, tiers * depth)
		part(stand, "Handrail", Vector3.new(h, 0.35, 0.35), at(G.u0 + tiers * depth / 2, top / 2 + 3.4, s + 3.6) * CFrame.Angles(0, 0, ang), STEEL, { Material = M.Metal })
	end
	-- The back wall, the roof on its columns, sponsor banners along the roof's front.
	local backU = G.u0 + tiers * depth
	local topY = tiers * rise
	slab(stand, "BackWalk", backU, G.u1, G.s0, G.s1, 0, topY, CONCRETE, { Material = M.Concrete })
	slab(stand, "BackWall", G.u1 - 1.6, G.u1, G.s0, G.s1, topY, topY + 6, CONCRETE_DARK, { Material = M.Concrete })
	-- Its outside, toward the car park (bare concrete, 400 studs of it, until 2026-12-28).
	do
		local StandBack = require(script.Parent:WaitForChild("StandBack")) :: any
		StandBack.dress(detail, at(G.u1, 0, mid) * CFrame.Angles(0, math.pi / 2, 0), len, topY + 6, {
			colour = NAVY,
			trim = GOLD,
			wall = CONCRETE,
			names = { { a = -len / 4, w = 74, text = "CARTOPIA DRAGWAY" }, { a = len / 4, w = 74, text = "CARTOPIA DRAGWAY" } },
		})
	end
	slab(stand, "FrontRail", G.u0 - 0.4, G.u0 + 0.4, G.s0, G.s1, 0, 3.4, STEEL, { Material = M.Metal })
	local roofY = topY + 22
	for k = 0, 8 do
		local s = G.s0 + k * len / 8
		part(stand, "RoofColumn", Vector3.new(1.4, roofY, 1.4), at(G.u1 - 3, roofY / 2, s), STEEL, { Material = M.Metal, CastShadow = true })
		-- The roof's cantilevers out over the seats.
		part(stand, "RoofBeam", Vector3.new(G.u1 - G.u0 + 8, 1.4, 1.2), at((G.u0 + G.u1) / 2 - 4, roofY, s), STEEL, { Material = M.Metal })
	end
	slab(stand, "Roof", G.u0 - 8, G.u1, G.s0 - 2, G.s1 + 2, roofY + 0.7, roofY + 1.9, WHITE, { Material = M.Metal, CastShadow = true })
	slab(stand, "RoofEdge", G.u0 - 9, G.u0 - 7, G.s0 - 2.2, G.s1 + 2.2, roofY - 4, roofY + 2, NAVY, { Material = M.Metal })
	for k = 0, 3 do
		local s0 = G.s0 + k * len / 4 + 6
		local b = part(stand, "RoofBanner", Vector3.new(0.4, 4.2, len / 4 - 12), at(G.u0 - 9.3, roofY - 1, s0 + (len / 4 - 12) / 2), NAVY)
		local words = { "CARTOPIA DRAGWAY", "QUARTER MILE", "FASTEST TIME WINS", "CARTOPIA DRAGWAY" }
		sign(b, Enum.NormalId.Left, words[k + 1], Vector2.new(620, 72), GOLD)
	end
	-- (The crowd on the benches is the game's own townspeople, seated by client/DragwayLife.)

	-- ── Light towers along both sides ──────────────────────────────────────────────────────────
	local lights = Instance.new("Model")
	lights.Name = "LightTowers"
	lights.Parent = m
	for s = 120, S.SHUTDOWN, 260 do
		for _, side in { 1, -1 } do
			local u = side * (S.WALL + 6)
			if side > 0 and s >= G.s0 and s <= G.s1 then
				continue -- (the grandstand roof carries its own)
			end
			local H = 44
			part(lights, "TowerFoot", Vector3.new(3, 1.2, 3), at(u, 0.6, s), CONCRETE, { Material = M.Concrete })
			part(lights, "TowerPole", Vector3.new(1.4, H, 1.4), at(u, H / 2, s), STEEL, { Material = M.Metal, CastShadow = true })
			part(lights, "TowerHead", Vector3.new(1.2, 4.2, 9), at(u, H + 1.6, s), DARK, { Material = M.Metal, CastShadow = true })
			for k = -1, 1 do
				for r = 0, 1 do
					part(lights, "Lamp", Vector3.new(0.3, 1.4, 2.4), at(u - side * 0.7, H + 0.6 + r * 1.9, s + k * 2.8), hexc("#fffbe6"), { Material = M.Neon, CanCollide = false })
				end
			end
		end
	end

	-- ── The fan zone past the return road: timing tower, best-times board, food truck, benches ──
	local fan = Instance.new("Model")
	fan.Name = "FanZone"
	fan.Parent = detail
	local F = S.FAN
	-- Paved in big squares of two tones (one flat sheet read as bare sand from the strip).
	do
		local nu, ns = 4, 7
		local du, ds = (F.u0 - F.u1) / nu, (F.s1 - F.s0) / ns
		for a = 0, nu - 1 do
			for b = 0, ns - 1 do
				slab(m, "FanPaving", F.u1 + a * du, F.u1 + (a + 1) * du, F.s0 + b * ds, F.s0 + (b + 1) * ds, -T, 0, if (a + b) % 2 == 0 then hexc("#d8c7a6") else hexc("#c7b08a"), { Material = M.Pavement })
			end
		end
	end
	-- A grass bed along the edge (its trees: client/DragwayLife).
	for _, b in { { F.u1 + 6, F.u1 + 22, F.s0 + 10, F.s1 - 10 } } do
		slab(fan, "Bed", b[1], b[2], b[3], b[4], 0, 0.8, GRASS, { Material = M.Grass })
		slab(fan, "BedEdge", b[1] - 0.8, b[1], b[3], b[4], 0, 1.2, CONCRETE, { Material = M.Concrete })
		slab(fan, "BedEdge", b[2], b[2] + 0.8, b[3], b[4], 0, 1.2, CONCRETE, { Material = M.Concrete })
		-- (Its oaks are the towns' own, planted by client/DragwayLife: Dragway.trees.)
	end
	-- The timing tower: a glass-fronted booth on legs, looking over the line.
	do
		local tu, ts = F.u0 - 26, 12
		local H = 30
		for _, k in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			part(fan, "TowerLeg", Vector3.new(1.6, H, 1.6), at(tu + k[1] * 9, H / 2, ts + k[2] * 9), STEEL, { Material = M.Metal, CastShadow = true })
		end
		slab(fan, "TowerFloor", tu - 11, tu + 11, ts - 11, ts + 11, H, H + 1.2, CONCRETE, { Material = M.Concrete })
		slab(fan, "TowerBack", tu - 11, tu - 10, ts - 11, ts + 11, H + 1.2, H + 12, NAVY)
		slab(fan, "TowerGlass", tu + 10.4, tu + 11, ts - 10, ts + 10, H + 1.2, H + 11, hexc("#9fd8ff"), { Material = M.Glass, Transparency = 0.45 })
		slab(fan, "TowerSideL", tu - 11, tu + 11, ts - 11, ts - 10, H + 1.2, H + 12, NAVY)
		slab(fan, "TowerSideR", tu - 11, tu + 11, ts + 10, ts + 11, H + 1.2, H + 12, NAVY)
		slab(fan, "TowerRoof", tu - 12.5, tu + 12.5, ts - 12.5, ts + 12.5, H + 12, H + 13.4, WHITE, { Material = M.Metal, CastShadow = true })
		local nameBoard = part(fan, "TowerName", Vector3.new(0.6, 4, 22), at(tu + 11.3, H + 15.4, ts), NAVY)
		sign(nameBoard, Enum.NormalId.Right, "TIMING", Vector2.new(400, 72), GOLD)
		-- A stair up the back.
		for k = 0, 11 do
			slab(fan, "TowerStep", tu - 14, tu - 11, ts - 11 + k * 1.7, ts - 11 + k * 1.7 + 1.7, k * 2.5, k * 2.5 + 0.6, STEEL, { Material = M.DiamondPlate })
			-- Each tread on its own post (a steel stair, open underneath).
			if k > 0 then
				slab(fan, "TowerStepPost", tu - 12.8, tu - 12.2, ts - 10.6 + k * 1.7, ts - 10 + k * 1.7, 0, k * 2.5, STEEL, { Material = M.Metal })
			end
		end
	end
	-- The best-times board: this week's quickest runs (server/Dragway writes the rows).
	do
		local bu, bs = F.u0 - 8, -6
		for _, k in { -1, 1 } do
			part(fan, "BestLeg", Vector3.new(1.4, 24, 1.4), at(bu, 12, bs + k * 13), STEEL, { Material = M.Metal })
		end
		local board = part(fan, "BestBoard", Vector3.new(0.8, 18, 26), at(bu, 16, bs), DARK, { CastShadow = true })
		part(fan, "BestFrame", Vector3.new(0.5, 19.2, 27.2), at(bu - 0.6, 16, bs), GOLD, { Material = M.Metal })
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Best"
		gui.Face = Enum.NormalId.Right -- (facing -u... the cars in the staging lanes: see below)
		gui.CanvasSize = Vector2.new(520, 360)
		gui.LightInfluence = 0
		gui.Parent = board
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.new(0.92, 0, 0, 52)
		title.Position = UDim2.new(0.04, 0, 0, 8)
		title.BackgroundTransparency = 1
		title.Text = "THIS WEEK'S FASTEST"
		title.TextScaled = true
		title.Font = Enum.Font.LuckiestGuy
		title.TextColor3 = GOLD
		local SignText = require(script.Parent:WaitForChild("SignText")) :: any
		SignText.mark(title, "LuckiestGuy")
		title.Parent = gui
		for r = 1, 5 do
			local row = Instance.new("TextLabel")
			row.Name = `Row{r}`
			row.Size = UDim2.new(0.92, 0, 0, 52)
			row.Position = UDim2.new(0.04, 0, 0, 66 + (r - 1) * 58)
			row.BackgroundTransparency = 1
			row.Text = if r == 1 then "RACE TO GET ON THE BOARD" else ""
			row.TextScaled = true
			row.Font = Enum.Font.LuckiestGuy
			row.TextColor3 = WHITE
			SignText.mark(row, "LuckiestGuy")
			row.Parent = gui
		end
	end
	-- Food trucks along the far side (hatches toward the middle), picnic tables under parasols in
	-- the middle, the teams' merch tents along the return road side (client/DragwayLife puts the
	-- queues, shoppers and diners round them: Dragway.fanSpots).
	local function foodTruck(tu: number, ts: number, name: string, colour: Color3, trim: Color3)
		-- Along s, its cab at +s, the hatch on its +u side.
		local B0, B1, CAB = ts - 12, ts + 9, ts + 17
		slab(fan, "TruckBody", tu - 5, tu + 5, B0, B1, 2.6, 12.4, colour, { CastShadow = true })
		slab(fan, "TruckRoof", tu - 5.3, tu + 5.3, B0 - 0.3, B1 + 0.3, 12.4, 13.1, WHITE, { Material = M.Metal })
		slab(fan, "TruckStripe", tu - 5.06, tu + 5.06, B0 - 0.05, B1 + 0.05, 3.4, 4.6, trim)
		slab(fan, "TruckSkirt", tu - 4.6, tu + 4.6, B0 + 0.5, CAB - 0.5, 1.2, 2.6, DARK)
		-- The cab: lower than the box, its windscreen sloped back, side windows, lamps, a bumper.
		slab(fan, "TruckCab", tu - 5, tu + 5, B1, CAB - 2, 2.6, 10.2, colour, { CastShadow = true })
		slab(fan, "TruckBonnet", tu - 5, tu + 5, CAB - 2, CAB, 2.6, 6.4, colour)
		local ws = part(fan, "TruckScreen", Vector3.new(9, 3.6, 0.3), at(tu, 8.2, CAB - 2.3) * CFrame.Angles(math.rad(-20), 0, 0), hexc("#9fd8ff"), { Material = M.Glass, Transparency = 0.25 })
		ws.CastShadow = false
		for _, k in { -1, 1 } do
			slab(fan, "TruckSideGlass", tu + k * 5 - 0.1, tu + k * 5 + 0.1, B1 + 1, CAB - 3, 6.6, 9.2, hexc("#9fd8ff"), { Material = M.Glass, Transparency = 0.25 })
			slab(fan, "TruckLamp", tu + k * 3.4 - 0.9, tu + k * 3.4 + 0.9, CAB - 0.05, CAB + 0.1, 4.6, 5.6, hexc("#fffbe6"), { Material = M.Neon })
			slab(fan, "TruckTail", tu + k * 4.2 - 0.5, tu + k * 4.2 + 0.5, B0 - 0.1, B0 + 0.05, 4, 5.4, RED, { Material = M.Neon })
			for _, w in { B0 + 4, CAB - 4 } do
				part(fan, "TruckWheel", Vector3.new(1.4, 4.2, 4.2), at(tu + k * 4.6, 2.1, w) * CFrame.Angles(0, 0, math.pi / 2), DARK, { Shape = Enum.PartType.Cylinder, Material = M.Rubber })
				part(fan, "TruckHub", Vector3.new(0.3, 2.2, 2.2), at(tu + k * 5.35, 2.1, w) * CFrame.Angles(0, 0, math.pi / 2), hexc("#cfd8dc"), { Shape = Enum.PartType.Cylinder, Material = M.Metal })
				slab(fan, "TruckArch", tu + k * 5 - 0.1, tu + k * 5 + 0.1, w - 2.6, w + 2.6, 4.2, 4.8, DARK)
			end
		end
		slab(fan, "TruckBumper", tu - 5.2, tu + 5.2, CAB, CAB + 0.8, 1.6, 2.8, hexc("#cfd8dc"), { Material = M.Metal })
		-- The hatch: an open window (warm inside), the counter, the propped awning, the menu board.
		slab(fan, "TruckHatch", tu + 4.95, tu + 5.15, B0 + 3, B1 - 3, 5.8, 10.6, hexc("#ffcc80"), { Material = M.Neon, Transparency = 0.15 })
		slab(fan, "TruckCounter", tu + 5, tu + 6.6, B0 + 2.6, B1 - 2.6, 5.4, 5.9, hexc("#eceff1"), { Material = M.Metal })
		local aw = part(fan, "TruckAwning", Vector3.new(4.4, 0.3, B1 - B0 - 4), at(tu + 7, 11.2, (B0 + B1) / 2) * CFrame.Angles(0, 0, math.rad(-14)), trim, { Material = M.Fabric })
		aw.CastShadow = true
		for _, e in { B0 + 2.4, B1 - 2.4 } do
			part(fan, "TruckStrut", Vector3.new(0.25, 4.6, 0.25), at(tu + 7.5, 8.6, e) * CFrame.Angles(0, 0, math.rad(-36)), STEEL, { Material = M.Metal })
		end
		local menu = part(fan, "TruckMenu", Vector3.new(0.3, 3.2, 4.4), at(tu + 5.2, 7.6, B1 - 1.4), DARK)
		sign(menu, Enum.NormalId.Right, "MENU", Vector2.new(120, 90), GOLD)
		-- Its name on a board over the box, both sides and the hatch side.
		local tb = part(fan, "TruckSign", Vector3.new(10.4, 2.6, B1 - B0 - 2), at(tu, 14.6, (B0 + B1) / 2), DARK)
		sign(tb, Enum.NormalId.Right, name, Vector2.new(520, 80), GOLD)
		sign(tb, Enum.NormalId.Left, name, Vector2.new(520, 80), GOLD)
		local side = part(fan, "TruckSide", Vector3.new(0.2, 3.6, B1 - B0 - 6), at(tu - 5.1, 8.4, (B0 + B1) / 2), colour)
		sign(side, Enum.NormalId.Left, name, Vector2.new(520, 90), WHITE, true)
		-- A generator box behind it and a bin by the hatch.
		slab(fan, "Generator", tu - 3, tu + 3, B0 - 7, B0 - 3, 0, 3.6, hexc("#455a64"), { Material = M.Metal })
		part(fan, "Bin", Vector3.new(3.6, 2.2, 2.2), at(tu + 9, 1.8, B0 - 2) * CFrame.Angles(0, 0, math.pi / 2), hexc("#2e7d32"), { Shape = Enum.PartType.Cylinder, Material = M.Metal })
	end
	for _, t in S.fanTrucks() do
		foodTruck(t.u, t.s, t.name, hexc(t.colour), hexc(t.trim))
	end
	-- Picnic tables under parasols down the middle.
	for k, pt in S.fanTables() do
		local bu, bs = pt.u, pt.s
		slab(fan, "PicnicTop", bu - 3, bu + 3, bs - 5, bs + 5, 3, 3.6, hexc("#a1887f"), { Material = M.Wood })
		for _, d in { -4.4, 4.4 } do
			slab(fan, "PicnicSeat", bu + d - 1, bu + d + 1, bs - 5, bs + 5, 1.8, 2.3, hexc("#8d6e63"), { Material = M.Wood })
			for _, e in { -3.5, 3.5 } do
				slab(fan, "PicnicSeatLeg", bu + d - 0.3, bu + d + 0.3, bs + e - 0.3, bs + e + 0.3, 0, 1.8, STEEL, { Material = M.Metal })
			end
		end
		slab(fan, "PicnicLeg", bu - 0.4, bu + 0.4, bs - 0.4, bs + 0.4, 0, 3, STEEL, { Material = M.Metal })
		local um = part(fan, "Parasol", Vector3.new(0.6, 9, 9), at(bu, 8, bs) * CFrame.Angles(0, 0, math.pi / 2), if k % 3 == 0 then RED elseif k % 3 == 1 then SEAT_BLUE else GOLD, { Shape = Enum.PartType.Cylinder, Material = M.Fabric, CanCollide = false })
		um.CastShadow = true
		part(fan, "ParasolTip", Vector3.new(0.8, 0.8, 0.8), at(bu, 8.6, bs), WHITE, { Shape = Enum.PartType.Ball, CanCollide = false })
		slab(fan, "ParasolPole", bu - 0.2, bu + 0.2, bs - 0.2, bs + 0.2, 3.6, 8.3, STEEL, { Material = M.Metal })
	end
	-- The teams' merch tents: a peaked canopy on four legs, the team's banner at the back, a
	-- counter of caps and a rail of shirts in its colours, open toward the fan zone's middle (-u).
	for _, mt in S.fanTents() do
		local tu, ts = mt.u, mt.s
		local col, col2 = hexc(mt.colour), hexc(mt.trim)
		local H, HW, HD = 8, 7, 7 -- legs' height, half width (along s), half depth (along u)
		for _, a in { -1, 1 } do
			for _, b2 in { -1, 1 } do
				part(fan, "TentLeg", Vector3.new(0.4, H, 0.4), at(tu + a * HD, H / 2, ts + b2 * HW), WHITE, { Material = M.Metal })
			end
		end
		-- The peaked roof: two slopes meeting along s, a valance round its edge.
		for _, a in { -1, 1 } do
			local slope = part(fan, "TentRoof", Vector3.new(HD + 0.6, 0.3, HW * 2 + 1), at(tu + a * (HD / 2), H + 1.4, ts) * CFrame.Angles(0, 0, a * math.rad(-22)), if a > 0 then col else col:Lerp(WHITE, 0.15), { Material = M.Fabric })
			slope.CastShadow = true
		end
		slab(fan, "TentValance", tu - HD - 0.55, tu - HD - 0.25, ts - HW - 0.4, ts + HW + 0.4, H - 1.2, H, col2, { Material = M.Fabric })
		local banner = part(fan, "TentBanner", Vector3.new(0.3, 4.4, HW * 2 - 1), at(tu + HD - 0.3, 4.8, ts), col)
		sign(banner, Enum.NormalId.Left, mt.name, Vector2.new(420, 120), col2, true)
		-- The counter with caps on it, the shirt rail behind.
		slab(fan, "TentCounter", tu - HD + 1, tu - HD + 3.4, ts - HW + 1, ts + HW - 1, 0, 3.4, WHITE)
		slab(fan, "TentCounterFront", tu - HD + 0.9, tu - HD + 1, ts - HW + 1, ts + HW - 1, 0.4, 3, col)
		for k = 0, 3 do
			local cs = ts - HW + 2.6 + k * 2.9
			part(fan, "Cap", Vector3.new(1.1, 0.7, 1.1), at(tu - HD + 2.2, 3.75, cs), if k % 2 == 0 then col else col2, { Shape = Enum.PartType.Ball })
		end
		slab(fan, "ShirtRail", tu + 2.4, tu + 2.6, ts - HW + 1.5, ts + HW - 1.5, 6, 6.2, STEEL, { Material = M.Metal })
		for _, e in { ts - HW + 1.5, ts + HW - 1.7 } do
			slab(fan, "ShirtRailPost", tu + 2.4, tu + 2.6, e, e + 0.2, 0, 6, STEEL, { Material = M.Metal })
		end
		for k = 0, 5 do
			local cs = ts - HW + 2.4 + k * 1.9
			slab(fan, "Shirt", tu + 2.2, tu + 2.8, cs - 0.7, cs + 0.7, 3.4, 5.9, if k % 2 == 0 then col else col2, { Material = M.Fabric })
		end
	end
	-- Chequered flags along the fan zone's edge by the return road.
	-- (None in front of the best-times board, seen from the boxes past them.)
	for s = F.s0 + 56, F.s1 - 10, 30 do
		local u = S.RETURN.u - S.RETURN.half - 6
		part(fan, "FlagPole", Vector3.new(0.5, 18, 0.5), at(u, 9, s), STEEL, { Material = M.Metal })
		-- Chequered: a white flag with its black squares (4 along by 3 down) on both faces.
		local fs = s + 3
		-- (The white a little bigger than the squares, so no edge of theirs lies in its faces.)
		part(fan, "Flag", Vector3.new(0.2, 4.3, 6.3), at(u, 15.6, fs), WHITE, { Material = M.Fabric, CanCollide = false })
		for i = 0, 3 do
			for j = 0, 2 do
				if (i + j) % 2 == 0 then
					part(fan, "FlagCheck", Vector3.new(0.4, 4 / 3, 1.5), at(u, 15.6 + (j - 1) * 4 / 3, fs + (i - 1.5) * 1.5), hexc("#16181c"), { Material = M.Fabric, CanCollide = false, CanQuery = false })
				end
			end
		end
	end

	-- ── The car park on the -x side, off the ring road ─────────────────────────────────────────
	local park = Instance.new("Model")
	park.Name = "CarPark"
	park.Parent = detail
	do
		local K = S.PARK
		slab(m, "ParkAsphalt", K.u0, K.u1, kerbS, K.s1, -T, 0, ASPHALT, { Material = M.Asphalt })
		-- Rows of bays across, either side of three aisles running along s.
		local aisles = { K.u0 + 40, (K.u0 + K.u1) / 2, K.u1 - 40 }
		for _, au in aisles do
			for _, side in { -1, 1 } do
				local edge = au + side * 13 -- the aisle's edge; bays reach 18 past it
				for s0 = kerbS + 40, K.s1 - 18, 11 do
					slab(park, "BayLine", math.min(edge, edge + side * 18), math.max(edge, edge + side * 18), s0 - 0.3, s0 + 0.3, 0, P, WHITE, { CanCollide = false, CanQuery = false })
				end
				for s0 = kerbS + 45.5, K.s1 - 24, 33 do
					-- A wheel stop in every third bay's end, for texture.
					slab(park, "WheelStop", math.min(edge + side * 14.5, edge + side * 15.5), math.max(edge + side * 14.5, edge + side * 15.5), s0 - 2.4, s0 + 2.4, 0, 0.5, YELLOW, { Material = M.Concrete })
				end
			end
			-- Arrows down each aisle.
			for s = kerbS + 60, K.s1 - 40, 120 do
				slab(park, "ParkArrow", au - 0.5, au + 0.5, s, s + 9, 0, P, WHITE, { CanCollide = false, CanQuery = false })
			end
		end
		-- Lamp posts on the islands between the bay rows.
		for _, lu in { K.u0 + 71.5, K.u1 - 71.5 } do
			slab(park, "Island", lu - 2.5, lu + 2.5, kerbS + 40, K.s1 - 18, 0, 0.6, CONCRETE, { Material = M.Concrete })
			for s = kerbS + 70, K.s1 - 30, 90 do
				part(park, "ParkLampPole", Vector3.new(0.8, 22, 0.8), at(lu, 11, s), STEEL, { Material = M.Metal })
				for _, k in { -1, 1 } do
					part(park, "ParkLampArm", Vector3.new(5, 0.5, 0.5), at(lu + k * 2.5, 22, s), STEEL, { Material = M.Metal })
					part(park, "ParkLamp", Vector3.new(2.2, 0.6, 1.4), at(lu + k * 4.6, 21.6, s), hexc("#fffbe6"), { Material = M.Neon, CanCollide = false })
				end
			end
		end
		-- A sign at the way in.
		local pu = K.entry
		for _, k in { -1, 1 } do
			part(park, "ParkSignPost", Vector3.new(0.8, 13.6, 0.8), at(pu + 24 + k * 5.5, 6.8, kerbS + 8), STEEL, { Material = M.Metal })
		end
		local b = part(park, "ParkSign", Vector3.new(14, 4, 0.6), at(pu + 24, 12, kerbS + 8), SEAT_BLUE)
		sign(b, Enum.NormalId.Back, "PARKING", Vector2.new(300, 86), WHITE, true)
		sign(b, Enum.NormalId.Front, "PARKING", Vector2.new(300, 86), WHITE, true)
		-- A low hedge round the lot's sides.
		for _, hu in { K.u0 - 1.5, K.u1 + 1.5 } do
			slab(park, "Hedge", hu - 1.5, hu + 1.5, kerbS + 30, K.s1, 0, 3.4, hexc("#3f7f35"), { Material = M.Grass })
		end
		slab(park, "Hedge", K.u0, K.u1, K.s1, K.s1 + 3, 0, 3.4, hexc("#3f7f35"), { Material = M.Grass })
	end

	-- ── The paddock: the race teams' pits, off the return road ─────────────────────────────────
	local pits = Instance.new("Model")
	pits.Name = "Paddock"
	pits.Parent = detail
	do
		local D = S.PADDOCK
		local mu = (D.u0 + D.u1) / 2 -- the paddock's middle lane
		slab(m, "PaddockPaving", D.u1, D.u0, D.s0, D.s1, -T, 0, hexc("#7b7f86"), { Material = M.Concrete })
		slab(m, "PaddockLane", D.u0, S.RETURN.u - S.RETURN.half - 2, D.lane - 12, D.lane + 12, -T, 0, ASPHALT, { Material = M.Asphalt })
		slab(pits, "PaddockLaneLine", D.u0, S.RETURN.u - S.RETURN.half - 2, D.lane - 0.3, D.lane + 0.3, 0, P, YELLOW, { CanCollide = false, CanQuery = false })
		slab(pits, "MiddleLine", mu - 0.3, mu + 0.3, D.s0 + 6, D.s1 - 6, 0, P, YELLOW, { CanCollide = false, CanQuery = false })
		local per = 5
		local gap = (D.s1 - D.s0 - 40) / per
		for i, t in S.TEAMS do
			local row = if i <= per then 1 else -1 -- which side of the middle lane
			local k = (i - 1) % per
			local s = D.s0 + 20 + gap * (k + 0.5)
			local colour = hexc(t[2])
			-- (Its transporter at the back of the pit is the Raceway's, its car and crew under the
			-- canopy the game's own: client/DragwayLife.)
			-- The pit's painted outline and its number at the lane end.
			do
				local pa, pb = mu + row * 20, mu + row * 104
				local ua, ub = math.min(pa, pb), math.max(pa, pb)
				slab(pits, "PitLine", ua, ub, s - 27, s - 26.4, 0, P, WHITE, { CanCollide = false, CanQuery = false })
				slab(pits, "PitLine", ua, ub, s + 26.4, s + 27, 0, P, WHITE, { CanCollide = false, CanQuery = false })
				local ue = if row > 0 then ua else ub - 0.6
				slab(pits, "PitLine", ue, ue + 0.6, s - 26.4, s + 26.4, 0, P, colour, { CanCollide = false, CanQuery = false })
			end
			-- The canopy over the pit, between the transporter and the lane.
			local cu0, cu1 = mu + row * S.CANOPY[1], mu + row * S.CANOPY[2]
			local ca, cb = math.min(cu0, cu1), math.max(cu0, cu1)
			for _, pu in { ca + 1, cb - 1 } do
				for _, ps in { s - 22, s + 22 } do
					part(pits, "CanopyLeg", Vector3.new(0.6, 12, 0.6), at(pu, 6, ps), STEEL, { Material = M.Metal })
				end
			end
			slab(pits, "Canopy", ca, cb, s - 23, s + 23, 12, 12.8, colour, { Material = M.Fabric, CastShadow = true })
			slab(pits, "CanopyFlap", (if row > 0 then ca else cb - 0.4), (if row > 0 then ca + 0.4 else cb), s - 23, s + 23, 10.4, 12, colour:Lerp(WHITE, 0.25), { Material = M.Fabric })
			-- What's under it: a red tool chest, a tyre stack, a jack and a cone.
			local inner = mu + row * 64
			slab(pits, "ToolChest", inner - 2, inner + 2, s - 18, s - 12, 0, 4.4, hexc("#d32f2f"), { Material = M.Metal })
			for d = 0, 3 do
				slab(pits, "ToolDrawer", inner - row * 2 - 0.1, inner - row * 2 + 0.1, s - 17.6, s - 12.4, 0.6 + d * 0.95, 1.2 + d * 0.95, hexc("#bdbdbd"), { Material = M.Metal })
			end
			for h = 0, 3 do
				part(pits, "Tyre", Vector3.new(1.4, 3.4, 3.4), at(inner, 0.7 + h * 1.4, s + 14) * CFrame.Angles(0, 0, math.pi / 2), DARK, { Shape = Enum.PartType.Cylinder, Material = M.Rubber })
			end
			slab(pits, "Jack", inner - row * 14 - 1, inner - row * 14 + 1, s - 3, s + 3, 0, 0.8, hexc("#ffb300"), { Material = M.Metal })
			-- A traffic cone: its square foot, then a tapering stack with a white band.
			do
				local cu = mu + row * 22
				slab(pits, "ConeFoot", cu - 1.1, cu + 1.1, s - 21.1, s - 18.9, 0, 0.3, ORANGE)
				for k, c in { { 1.4, 0.3, 0.9, ORANGE }, { 1.05, 0.9, 1.5, WHITE }, { 0.75, 1.5, 2.3, ORANGE } } do
					local d, y0, y1 = c[1], c[2], c[3]
					part(pits, "Cone", Vector3.new(y1 - y0, d, d), at(cu, (y0 + y1) / 2, s - 20) * CFrame.Angles(0, 0, math.pi / 2), c[4], { Shape = Enum.PartType.Cylinder })
					local _ = k
				end
			end
		end
		-- A paddock sign at the lane in.
		local pu = S.RETURN.u - S.RETURN.half - 8
		for _, k in { -1, 1 } do
			part(pits, "PaddockSignPost", Vector3.new(0.8, 14, 0.8), at(pu, 7, D.lane + k * 13), STEEL, { Material = M.Metal })
		end
		local b = part(pits, "PaddockSign", Vector3.new(0.6, 4, 30), at(pu, 13, D.lane), NAVY)
		sign(b, Enum.NormalId.Right, "PADDOCK", Vector2.new(400, 60), GOLD)
	end

	-- The season on the grass beds, trees and hedges (snow in winter, turned leaves in the fall), in
	-- the strip and in its streamed dressing (the fan zone and car park are in DragwayDetail).
	local SeasonDress = require(script.Parent:WaitForChild("SeasonDress")) :: any
	local Catalog = require(script.Parent:WaitForChild("Models"):WaitForChild("Catalog")) :: any
	SeasonDress.apply(m, Catalog.SEASON)
	SeasonDress.apply(detail, Catalog.SEASON)

	return m
end

return Dragway
