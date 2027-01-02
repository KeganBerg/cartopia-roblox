--!strict
-- Under Velora: the secret sewer maze under Velora City's square (shared/Metro), on foot only.
--
-- A rusty drain on the square's lawn (press E) lets you climb down into an 11 x 11 maze of brick
-- tunnels 60 studs under the street: Old Brick by the way in, Pipe Works and the Cisterns further
-- on. Three valves at far dead ends drain Joe's Cistern, the round arena under the maze, and the
-- lift in the maze's heart takes you down to it. There your car comes down a cargo lift and you
-- fight Rat Joe (shared/RatJoe, client/RatJoe): drift through bombs to throw them at him. Beat
-- him and his vault opens: the chest at the end of the secret Side Quest "Down the Drain"
-- (shared/SideQuests: its steps are the drain, the three valves and the chest).
--
-- Everything is plain arithmetic, so the tests and preview tools can use it. Pieces come in world
-- space ({ n, s, x, y, z, w, h, d, ry, rz, c, m, ... }: client/Sewer turns each into a part at
-- CFrame.new(x, y, z) * CFrame.Angles(0, ry, 0) * CFrame.Angles(0, 0, rz)), built only near the
-- player. Shapes: "Block", "Cylinder" (axis along x), "Ball", "Egg" (a sphere mesh stretched to
-- the size), "Wedge".

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Metro = shared("Metro")
-- The modelled skull, bones and bone-end slabs (tools/models/props/bones.mjs; client/BoneMeshes).
local BoneShapes = shared("BoneShapes")
local CaveShapes = shared("CaveShapes")

local Sewer = {}

type Piece = { [string]: any }

Sewer.NAME = "UNDER VELORA"
Sewer.N = 11 -- cells each way
Sewer.CELL = 32 -- studs from one cell's middle to the next
Sewer.FLOOR = Metro.Y - 60 -- the tunnels' walkways
Sewer.HALF = 7 -- a tunnel's inside, middle to wall
Sewer.SPRING = 3 -- where the arched roof starts, over the walkway
Sewer.CROWN = Sewer.SPRING + Sewer.HALF -- the roof's top inside
Sewer.CHANNEL = 2.2 -- the water channel, middle to kerb
Sewer.ARENA_R = 110 -- Joe's Cistern's radius
Sewer.ARENA_Y = Sewer.FLOOR - 56 -- its floor (its ceiling stays under the maze's floors: they once met, and you fell through)
Sewer.ARENA_H = 46 -- its height
Sewer.HEART = { 4, 6 } -- the heart's cells (each way): the lift room

local HALF_PI = math.pi / 2
local YAW = Metro.YAW

-- The drain: on the lawn of the city's square (the first block right of the highway's end), between
-- the park's ring of trees and its hedge, off its paths. Cell (0, 0) lies right under it; the maze
-- runs from there in -u (i) and -v (j).
local SQUARE_U, SQUARE_V = Metro.STEP / 2, Metro.V0 + Metro.STEP / 2
Sewer.GRATE_U, Sewer.GRATE_V = SQUARE_U + 117, SQUARE_V + 94

-- City (u, v) of cell (i, j)'s middle (fractions allowed).
function Sewer.cellCity(i: number, j: number): (number, number)
	return Sewer.GRATE_U - Sewer.CELL * i, Sewer.GRATE_V - Sewer.CELL * j
end
function Sewer.cellWorld(i: number, j: number): (number, number)
	return Metro.toWorld(Sewer.cellCity(i, j))
end
-- And back: the (fractional) cell at world (x, z).
function Sewer.toCell(x: number, z: number): (number, number)
	local u, v = Metro.toCity(x, z)
	return (Sewer.GRATE_U - u) / Sewer.CELL, (Sewer.GRATE_V - v) / Sewer.CELL
end

-- The middle of the maze (under the heart) and of the arena under it.
Sewer.MID_I, Sewer.MID_J = 5, 5

-- ---- The maze -----------------------------------------------------------------------------------

local function inHeart(i: number, j: number): boolean
	return i >= Sewer.HEART[1] and i <= Sewer.HEART[2] and j >= Sewer.HEART[1] and j <= Sewer.HEART[2]
end
Sewer.inHeart = inHeart

local function key(a: number, b: number, c: number, d: number): string
	if a < c or (a == c and b < d) then
		return `{a},{b}|{c},{d}`
	end
	return `{c},{d}|{a},{b}`
end

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
Sewer.DIRS = DIRS

export type Maze = {
	open: { [string]: boolean },
	valves: { { number } }, -- { i, j } of each valve's dead end, in the order they're turned
	ladders: { { number } }, -- { i, j } of each way-out ladder's dead end
	dist: { [string]: number }, -- steps from the way in
}

local MAZE: Maze? = nil
-- The maze: a seeded depth-first maze over the cells (the heart left out), with nine extra
-- openings so it has loops, and one door into the heart from (5, 3).
function Sewer.maze(): Maze
	if MAZE then
		return MAZE
	end
	local N = Sewer.N
	local s = 7
	local function rnd(): number
		s = (s * 1664525 + 1013904223) % 4294967296
		return s / 4294967296
	end
	local open: { [string]: boolean } = {}
	local seen: { [string]: boolean } = { ["0,0"] = true }
	local stack = { { 0, 0 } }
	while #stack > 0 do
		local top = stack[#stack]
		local i, j = top[1], top[2]
		local nb = {}
		for _, d in DIRS do
			local a, b = i + d[1], j + d[2]
			if a >= 0 and b >= 0 and a < N and b < N and not inHeart(a, b) and not seen[`{a},{b}`] then
				table.insert(nb, { a, b })
			end
		end
		if #nb == 0 then
			table.remove(stack)
		else
			local pick = nb[math.floor(rnd() * #nb) + 1]
			open[key(i, j, pick[1], pick[2])] = true
			seen[`{pick[1]},{pick[2]}`] = true
			table.insert(stack, pick)
		end
	end
	local loops = 0
	while loops < 9 do
		local i, j = math.floor(rnd() * (N - 1)), math.floor(rnd() * N)
		if not inHeart(i, j) and not inHeart(i + 1, j) then
			local k = key(i, j, i + 1, j)
			if not open[k] then
				open[k] = true
				loops += 1
			end
		end
	end
	open[key(5, 3, 5, 4)] = true
	local function degree(i: number, j: number): number
		local n = 0
		for _, d in DIRS do
			if open[key(i, j, i + d[1], j + d[2])] then
				n += 1
			end
		end
		return n
	end
	-- Steps from the way in.
	local dist: { [string]: number } = { ["0,0"] = 0 }
	local queue = { { 0, 0 } }
	local head = 1
	while head <= #queue do
		local c = queue[head]
		head += 1
		for _, d in DIRS do
			local a, b = c[1] + d[1], c[2] + d[2]
			if open[key(c[1], c[2], a, b)] and dist[`{a},{b}`] == nil and not inHeart(a, b) then
				dist[`{a},{b}`] = dist[`{c[1]},{c[2]}`] + 1
				table.insert(queue, { a, b })
			end
		end
	end
	local ends = {}
	for i = 0, N - 1 do
		for j = 0, N - 1 do
			if not inHeart(i, j) and degree(i, j) == 1 and not (i == 0 and j == 0) then
				table.insert(ends, { i, j, dist[`{i},{j}`] or 0 })
			end
		end
	end
	table.sort(ends, function(a, b)
		if a[3] ~= b[3] then
			return a[3] > b[3]
		end
		return a[1] * 100 + a[2] < b[1] * 100 + b[2]
	end)
	-- Valves: the farthest dead ends, one in each of three different quarters, nearest first so
	-- the hunt goes out, across and back in.
	local valves, quarters, taken = {}, {}, {}
	for _, e in ends do
		local q = (if e[1] < 5 then 0 else 1) + (if e[2] < 5 then 0 else 2)
		if not quarters[q] and #valves < 3 then
			quarters[q] = true
			taken[e] = true
			table.insert(valves, e)
		end
	end
	table.sort(valves, function(a, b)
		return a[3] < b[3]
	end)
	local ladders = {}
	for _, e in ends do
		if not taken[e] and #ladders < 3 then
			table.insert(ladders, { e[1], e[2] })
		end
	end
	local vs = {}
	for _, v in valves do
		table.insert(vs, { v[1], v[2] })
	end
	local made: Maze = { open = open, valves = vs, ladders = ladders, dist = dist }
	MAZE = made
	return made
end

function Sewer.isOpen(i: number, j: number, di: number, dj: number): boolean
	return Sewer.maze().open[key(i, j, i + di, j + dj)] == true
end

-- Which of the three looks a cell has.
function Sewer.zone(i: number, j: number): string
	if i + j < 8 then
		return "brick"
	end
	return if i > j then "pipes" else "cistern"
end

-- The way to go from cell (i, j) towards cell (ti, tj) through the maze ({ di, dj }), or nil there.
function Sewer.toward(ti: number, tj: number): { [string]: { number } }
	local maze = Sewer.maze()
	local out: { [string]: { number } } = {}
	local seen = { [`{ti},{tj}`] = true }
	local queue = { { ti, tj } }
	local head = 1
	while head <= #queue do
		local c = queue[head]
		head += 1
		for _, d in DIRS do
			local a, b = c[1] + d[1], c[2] + d[2]
			if not seen[`{a},{b}`] and maze.open[key(c[1], c[2], a, b)] then
				seen[`{a},{b}`] = true
				out[`{a},{b}`] = { -d[1], -d[2] }
				table.insert(queue, { a, b })
			end
		end
	end
	return out
end

-- ---- Places -------------------------------------------------------------------------------------

local function world(u: number, v: number): (number, number)
	return Metro.toWorld(u, v)
end
Sewer.cityWorld = world

-- The sealed arch to the Catacombs (shared/Catacombs): cell (10, 10)'s +i wall, the maze's far
-- corner (no valve, ladder or Gus's things there), five cells from Joe's heart. Its end wall is an
-- old ossuary gate instead of brick (Sewer.cell).
Sewer.SEALED = { 10, 10, 1, 0 }
-- The vent to the Keeper's Pipes (shared/GusPipes, Kegan 2026-12-21): cell (0, 10)'s +j wall, the
-- maze's south corner, ten cells from the way in and ten from the sealed arch. Its end wall has the
-- vent's opening low in the middle (Sewer.cell); the duct and everything past it is GusPipes'.
Sewer.VENT = { 0, 10, 0, 1 }
Sewer.VENT_W, Sewer.VENT_H = 6, 7 -- the opening (shared/GusPipes.DUCT_W, DUCT_H)

-- The drain on the lawn (the grate's top) and where you land at the foot of its ladder.
Sewer.LAWN_Y = Metro.Y + 0.8 -- the square's lawn top (shared/Metro: its frame sits SINK 0.6 under the street, the lawn's top 1.4 over that)
Sewer.WALK_Y = Metro.Y + 0.4 -- the sidewalk's top (kerb, bricks and paving: 1.0 over the frame)
Sewer.GRATE = (function()
	local x, z = world(Sewer.GRATE_U, Sewer.GRATE_V)
	return { x = x, y = Sewer.LAWN_Y, z = z }
end)()

-- A cell's floor point, a little toward (da, db) in city studs.
local function cellPoint(i: number, j: number, du: number?, dv: number?, y: number?): { x: number, y: number, z: number }
	local u, v = Sewer.cellCity(i, j)
	local x, z = world(u + (du or 0), v + (dv or 0))
	return { x = x, y = Sewer.FLOOR + (y or 0), z = z }
end

-- The way in's ladder stands on cell (0, 0)'s +u wall (the maze's edge), you land beside it.
Sewer.ARRIVE = cellPoint(0, 0, 3, 0, 3)
Sewer.ARRIVE_LOOK = (function()
	local x, z = world(Sewer.GRATE_U - 10, Sewer.GRATE_V)
	return { x = x, z = z }
end)()

-- Dead ends: the wall facing the way in, and which way is "in" (city du, dv of the opening).
local function deadEnd(i: number, j: number): (number, number)
	for _, d in DIRS do
		if Sewer.isOpen(i, j, d[1], d[2]) then
			-- (grid +i is city -u, +j is city -v)
			return -d[1], -d[2]
		end
	end
	return 1, 0
end
Sewer.deadEnd = deadEnd

export type Valve = { i: number, j: number, x: number, y: number, z: number, wx: number, wz: number, ry: number }
-- The valves: the spot in the cell's middle (the quest step) and the wheel on the end wall.
function Sewer.valves(): { Valve }
	local out = {}
	for _, c in Sewer.maze().valves do
		local ou, ov = deadEnd(c[1], c[2])
		local mid = cellPoint(c[1], c[2])
		-- The end wall is opposite the opening.
		local wall = cellPoint(c[1], c[2], -ou * (Sewer.HALF - 0.6), -ov * (Sewer.HALF - 0.6), 3.4)
		table.insert(out, { i = c[1], j = c[2], x = mid.x, y = mid.y, z = mid.z, wx = wall.x, wz = wall.z, ry = math.atan2(ou, ov) + YAW })
	end
	return out
end

-- The quest state the server marks once a player has turned valve k (server/SewerValves).
function Sewer.valveKey(k: number): string
	return `sewer.valve{k}`
end
Sewer.VALVE_NEAR = 15 -- studs from a wheel to turn it (its prompt shows at 10; a little for lag)
function Sewer.atValve(k: number, x: number, y: number, z: number): boolean
	local v = Sewer.valves()[k]
	return v ~= nil and (x - v.wx) ^ 2 + (z - v.wz) ^ 2 <= Sewer.VALVE_NEAR ^ 2 and math.abs(y - Sewer.FLOOR - 3) <= 9
end

export type Exit = { i: number, j: number, x: number, y: number, z: number, ry: number, top: { x: number, y: number, z: number } }
-- The ladders out: the foot of each (on its dead end's end wall) and the manhole on the street
-- above it: on the nearest street's sidewalk (the city's side of an edge street), 24 studs out
-- from its middle (on the paving behind the street furniture: the brick strip by the kerb has the
-- parking bays, shared/Metro.bays), half way between two of its furniture spots.
function Sewer.exits(): { Exit }
	local out = {}
	for _, c in Sewer.maze().ladders do
		local ou, ov = deadEnd(c[1], c[2])
		local foot = cellPoint(c[1], c[2], -ou * (Sewer.HALF + 0.1), -ov * (Sewer.HALF + 0.1))
		local u, v = Sewer.cellCity(c[1], c[2])
		-- The nearest street line each way.
		local su = Metro.U0 + math.floor((u - Metro.U0) / Metro.STEP + 0.5) * Metro.STEP
		local sv = Metro.V0 + math.floor((v - Metro.V0) / Metro.STEP + 0.5) * Metro.STEP
		local tu, tv
		-- Along the street: half way between furniture spots (every 28 from -156 off a block's middle).
		local function along(x: number, lo: number): number
			local block = lo + Metro.STEP / 2
			local k = math.floor((x - block + 142) / 28 + 0.5)
			k = math.clamp(k, 0, 10)
			return block - 142 + 28 * k
		end
		if math.abs(su - u) < math.abs(sv - v) then
			local side = if su <= Metro.U0 then 1 elseif su >= Metro.U1 then -1 elseif u < su then -1 else 1
			tu = su + side * 24
			local lo = Metro.V0 + math.floor((v - Metro.V0) / Metro.STEP) * Metro.STEP
			tv = along(v, lo)
		else
			local side = if sv <= Metro.V0 then 1 elseif sv >= Metro.V1 then -1 elseif v < sv then -1 else 1
			tv = sv + side * 24
			local lo = Metro.U0 + math.floor((u - Metro.U0) / Metro.STEP) * Metro.STEP
			tu = along(u, lo)
		end
		local tx, tz = world(tu, tv)
		table.insert(out, { i = c[1], j = c[2], x = foot.x, y = foot.y, z = foot.z, ry = math.atan2(ou, ov) + YAW, top = { x = tx, y = Sewer.WALK_Y, z = tz } })
	end
	return out
end

-- The heart: a round lift room over the arena's middle.
Sewer.HEART_R = 1.5 * Sewer.CELL - 0.5
Sewer.LIFT = (function()
	local p = cellPoint(Sewer.MID_I, Sewer.MID_J)
	return p
end)()
-- The flood gate: in the doorway from cell (5, 3) into the heart.
Sewer.GATE = (function()
	local u, v = Sewer.cellCity(5, 3.5)
	local x, z = world(u, v)
	return { x = x, y = Sewer.FLOOR, z = z, ry = YAW }
end)()

-- The arena: under the heart. Where you land off the lift (by its wall), the bomb pads, Joe's heap
-- and the vault behind its gate.
local function arenaPoint(r: number, a: number, y: number?): { x: number, y: number, z: number }
	local u, v = Sewer.cellCity(Sewer.MID_I, Sewer.MID_J)
	local x, z = world(u + math.cos(a) * r, v + math.sin(a) * r)
	return { x = x, y = Sewer.ARENA_Y + (y or 0), z = z }
end
Sewer.arenaPoint = arenaPoint
Sewer.ARENA = arenaPoint(0, 0)
-- Angles round the arena (city frame, from +u toward +v): the lift at the -v side, the vault across.
Sewer.LIFT_A = -HALF_PI
Sewer.VAULT_A = HALF_PI
-- The cargo lift: a big deck by the wall that brings you (and the car you call) down.
Sewer.DECK = 26
Sewer.ARENA_LIFT = arenaPoint(Sewer.ARENA_R - Sewer.DECK / 2 - 3, Sewer.LIFT_A)
Sewer.RING = 60 -- the drift ring the bombs sit on
Sewer.HEAP = 18 -- Joe's junk heap's radius
function Sewer.pads(): { { x: number, y: number, z: number } }
	local out = {}
	for k = 0, 5 do
		table.insert(out, arenaPoint(Sewer.RING, Sewer.LIFT_A + math.pi / 6 + k * math.pi / 3))
	end
	return out
end
-- The vault: a room through the arena's wall behind a gate; the chest in its middle.
Sewer.VAULT_DEPTH = 34
Sewer.VAULT = arenaPoint(Sewer.ARENA_R + Sewer.VAULT_DEPTH / 2 + 2, Sewer.VAULT_A)
Sewer.VAULT_GATE = arenaPoint(Sewer.ARENA_R, Sewer.VAULT_A)

-- The King's Crown room (Kegan's approved plan, 2026-12-18): Joe's throne room, through a gated
-- doorway in his vault's back wall (client/RatJoe opens it once he's beaten in the rematch). Its
-- middle (the crown on its pedestal: the sewer quest's last step).
Sewer.CROWN_DEPTH = 28
-- The prize car's dais in the Crown room (client/RatJoe): how far in from its doorway, its radius
-- and the car's length on it (web units, ArcadeKit.car).
Sewer.CROWN_SHOW_Z = 12
Sewer.CROWN_SHOW_R = 7.5
Sewer.CROWN_SHOW_LEN = 1.3
Sewer.CROWN_ROOM = arenaPoint(Sewer.ARENA_R + 1 + Sewer.VAULT_DEPTH + 1.4 + Sewer.CROWN_DEPTH / 2, Sewer.VAULT_A)

-- Is (x, y, z) down in the sewer (the maze, the heart or the arena and vault)? margin: studs further.
function Sewer.inside(x: number, y: number, z: number, margin: number?): boolean
	local m = margin or 0
	if y > Metro.Y - 7 + m or y < Sewer.ARENA_Y - 30 - m then
		return false
	end
	-- The Keeper's Pipes, past the maze's south corner (shared/GusPipes: loaded here, not at the
	-- top, as it builds on this module).
	if shared("GusPipes").inside(x, y, z, m) then
		return true
	end
	local i, j = Sewer.toCell(x, z)
	local pad = 0.5 + m / Sewer.CELL
	if i >= -pad and j >= -pad and i <= Sewer.N - 1 + pad and j <= Sewer.N - 1 + pad then
		return true
	end
	-- The vault and the Crown room reach past the maze's edge.
	if y >= Sewer.FLOOR - 10 then
		return false
	end
	local c = Sewer.CROWN_ROOM
	return (x - Sewer.VAULT.x) ^ 2 + (z - Sewer.VAULT.z) ^ 2 < (Sewer.VAULT_DEPTH + m) ^ 2 or (x - c.x) ^ 2 + (z - c.z) ^ 2 < (Sewer.CROWN_DEPTH + m) ^ 2
end

-- Is (x, y, z) down in the arena (or its vault)?
function Sewer.inArena(x: number, y: number, z: number): boolean
	if y > Sewer.ARENA_Y + Sewer.ARENA_H or y < Sewer.ARENA_Y - 30 then
		return false
	end
	local a = Sewer.ARENA
	if (x - a.x) ^ 2 + (z - a.z) ^ 2 < (Sewer.ARENA_R + 4) ^ 2 then
		return true
	end
	local c = Sewer.CROWN_ROOM
	return (x - Sewer.VAULT.x) ^ 2 + (z - Sewer.VAULT.z) ^ 2 < Sewer.VAULT_DEPTH ^ 2 or (x - c.x) ^ 2 + (z - c.z) ^ 2 < Sewer.CROWN_DEPTH ^ 2
end

-- ---- Looks --------------------------------------------------------------------------------------

export type Look = {
	name: string, -- on the signs where one area meets the next
	plate: string, ink: string, -- those signs' enamel and letters
	wall: string, wallM: string, rib: string, walk: string, walkM: string, kerb: string, water: string,
	pipe: string, pipeM: string, small: string, side: string, -- the big pipe, the thin one, the one across the tunnel
	lamp: string, fill: number, -- fill: how bright a stretch with no lamp is
	band: { c: string, y: number, h: number }, -- the band along the foot of the walls
}
-- Three areas you can tell apart at a glance (Kegan, 2027-01-02: calmer than the orange, each its
-- own look). Roblox's CorrodedMetal is bright orange whatever its tint, and amber lamps on
-- red-brown brick drowned the rest: so painted or plain iron pipes, and near-white lamps.
Sewer.LOOKS = {
	-- The oldest tunnels, by the way in: soot-grey brick, black iron pipes, soft lamplight.
	brick = { name = "OLD BRICK", plate = "#8a4a36", ink = "#f0e2c4", wall = "#5b514a", wallM = "Brick", rib = "#3d3733", walk = "#474946", walkM = "Cobblestone", kerb = "#6a6a63", water = "#2b3b31", pipe = "#4b4d4c", pipeM = "Metal", small = "#4a5f52", side = "#43413d", lamp = "#ffdfb4", fill = 0.35, band = { c = "#322d29", y = 0.55, h = 1.1 } },
	-- Poured concrete, a painted foot to the walls, painted pipes, yellow kerbs, white work lamps.
	pipes = { name = "PIPE WORKS", plate = "#c9a23a", ink = "#1b1b1b", wall = "#6b6d69", wallM = "Concrete", rib = "#4a4e4d", walk = "#545856", walkM = "Concrete", kerb = "#a08a3c", water = "#2c3a33", pipe = "#3f6f63", pipeM = "Metal", small = "#b0913f", side = "#7f4136", lamp = "#f1f4ff", fill = 0.45, band = { c = "#3d5a57", y = 1.3, h = 2.6 } },
	-- Pale stone and round columns, teal water, mineral drips, a chalky tide line.
	cistern = { name = "THE CISTERNS", plate = "#1f5f66", ink = "#e6f5ef", wall = "#62777b", wallM = "Slate", rib = "#4a5f64", walk = "#566567", walkM = "Slate", kerb = "#87968f", water = "#2a9199", pipe = "#4f6b70", pipeM = "Metal", small = "#5f7478", side = "#4f6b70", lamp = "#c9f5ea", fill = 1.1, band = { c = "#93a69d", y = 1.5, h = 0.4 } },
} :: { [string]: Look }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Sewer.hash = hash

local function shade(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.clamp(math.floor(r * k), 0, 255), math.clamp(math.floor(g * k), 0, 255), math.clamp(math.floor(b * k), 0, 255))
end
Sewer.shade = shade

-- A writer of pieces in a frame: (cu, cv) the frame's middle in the city, turned `turn` (0: its a
-- runs along +u, its l along +v; HALF_PI: a along -v, l along +u), y over the sewer's floor.
local function frame(out: { Piece }, cu: number, cv: number, turn: number, base: number?)
	local ca, sa = math.cos(turn), math.sin(turn)
	local y0 = base or Sewer.FLOOR
	return function(p: Piece, a: number, y: number, l: number)
		-- local (a, l) -> city (u, v): the same turn as CFrame.Angles(0, turn, 0) on (x, z).
		local u = cu + a * ca + l * sa
		local v = cv - a * sa + l * ca
		p.x, p.z = Metro.toWorld(u, v)
		p.y = y0 + y
		p.ry = (p.ry or 0) + turn + YAW
		table.insert(out, p)
		return p
	end
end
Sewer.frame = frame

-- A stretch of tunnel `len` long round the frame's l = 0: arched brick roof, walls, walkways with
-- kerbs, the water channel, pipes along the walls.
-- Grime on a stretch of wall/walkway `len` long round l = 0: moss at the water line, dark drip
-- streaks down from the springing, puddles, litter. `n` is how much (a straight cell: 1).
-- A sculpted piece (shared/CaveShapes, drawn by client/BoneMeshes) through a frame writer: its
-- box's middle at (a, y, l), stretched to w by h by d.
local function sculpt(put: any, n: string, mesh: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, m: string, ry: number?, rz: number?): Piece
	return put({ n = n, s = "Mesh", mesh = mesh, w = w, h = h, d = d, c = c, m = m, ry = ry, rz = rz }, a, y, l)
end
Sewer.sculpt = sculpt
-- The same at its modelled size times `k`, standing on (a, y, l).
local function stand(put: any, n: string, mesh: string, a: number, y: number, l: number, k: number, c: string, m: string, ry: number?): Piece
	local sh = CaveShapes.SHAPES[mesh]
	local t = ry or 0
	local cx, cy, cz = sh.centre.x * k, sh.centre.y * k, sh.centre.z * k
	return sculpt(put, n, mesh, a + cx * math.cos(t) + cz * math.sin(t), y + cy, l - cx * math.sin(t) + cz * math.cos(t), sh.size.x * k, sh.size.y * k, sh.size.z * k, c, m, ry)
end

-- A brick rib under the roof's arch at l, standing on a pilaster either side.
local function archRib(put: any, look: Look, l: number)
	local k = Sewer.HALF + 0.05
	local stone = shade(look.rib, 1.75)
	sculpt(put, "Rib", "archring", 0, Sewer.SPRING + 0.5112 * k, l, 2.04 * k, 1.0126 * k, 1.2, stone, look.wallM)
	for _, side in { -1, 1 } do
		put({ n = "RibFoot", s = "Block", w = 0.56, h = Sewer.SPRING + 0.1, d = 1.3, c = shade(look.rib, 1.5), m = look.wallM }, side * (Sewer.HALF - 0.22), (Sewer.SPRING + 0.1) / 2, l)
	end
end

local DEBRIS = { "can", "bottle", "plank", "rubble", "can", "bottle" }
local function grime(put: any, look: Look, len: number, seed: number, n: number, walls: boolean)
	local H, S, C = Sewer.HALF, Sewer.SPRING, Sewer.CHANNEL
	local function along(k: number): number
		return (hash(seed, k) - 0.5) * (len - 3)
	end
	local function side(k: number): number
		return if hash(seed, k) < 0.5 then -1 else 1
	end
	-- Moss and slime where the water splashes.
	for k = 1, if walls then 2 * n else 0 do
		local sd = side(20 + k)
		local w = 2 + hash(seed, 30 + k) * 2.4
		-- (A ragged mat of it down the wall, over the walkway's edge.)
		sculpt(put, "Moss", if k == 1 then "mossA" else "mossB", sd * (H - 0.12), 0.85 + hash(seed, 40 + k) * 0.5, along(50 + k), w * 1.4, 1.7, 0.34, if k % 2 == 0 then "#3d5a30" else "#33502b", "Grass", sd * HALF_PI)
	end
	-- Streaks where water runs down the brick.
	for k = 1, if walls then 3 * n else 0 do
		local sd = side(60 + k)
		local h = 2.4 + hash(seed, 70 + k) * 2.2
		put({ n = "Streak", s = "Block", w = 0.06, h = h, d = 0.4 + hash(seed, 80 + k) * 0.6, c = if k == 2 then "#28331f" else shade(look.wall, 0.42), m = look.wallM }, sd * (H - 0.03), S + 0.4 - h / 2, along(90 + k))
	end
	-- Bricks working loose, and roots feeling their way down through the joints.
	if walls and look.wallM == "Brick" and hash(seed, 230) < 0.6 then
		local sd = side(231)
		sculpt(put, "LooseBricks", if hash(seed, 232) < 0.5 then "looseA" else "looseB", sd * (H - 0.06), 1.75, along(233) * 0.55, 4.2, 2.5, 0.62, shade(look.wall, 1.25), look.wallM, sd * HALF_PI)
	end
	if walls and hash(seed, 234) < 0.5 then
		local sd = side(235)
		sculpt(put, "Roots", if hash(seed, 236) < 0.5 then "rootsA" else "rootsB", sd * 3.4, S + 4.6, along(237) * 0.8, 2.2, 3.0, 1.7, "#4f3d29", "Wood", hash(seed, 238) * 6.28)
	end
	-- Puddles on the walkway: dark, a little shine.
	for k = 1, if hash(seed, 99) < 0.5 then n else n + 1 do
		local sd = side(100 + k)
		-- (Between the kerb, which ends 0.9 out from the channel, and the wall.)
		local r = 1.4 + hash(seed, 110 + k) * 1.2
		put({ n = "Puddle", s = "Cylinder", w = 0.05, h = r * 1.4, d = r, rz = HALF_PI, ry = hash(seed, 120 + k) * 3, c = "#141c18", m = "SmoothPlastic", t = 0.15 }, sd * (C + 0.7 + H) / 2, 0.02, along(130 + k))
	end
	-- Litter.
	for k = 1, 2 * n do
		local kind = DEBRIS[1 + math.floor(hash(seed, 140 + k) * #DEBRIS)]
		if kind == "plank" and not walls then
			kind = "rubble"
		end
		local sd = side(150 + k)
		local l = along(160 + k)
		local ry = hash(seed, 170 + k) * 6.28
		local a = sd * (H - 1.2 - hash(seed, 180 + k) * 2.0)
		if kind == "can" then
			put({ n = "Can", s = "Cylinder", w = 0.5, h = 0.34, d = 0.34, ry = ry, c = if k % 2 == 0 then "#8e2f24" else "#7d8488", m = "Metal" }, a, 0.17, l)
		elseif kind == "bottle" then
			put({ n = "Bottle", s = "Cylinder", w = 0.8, h = 0.32, d = 0.32, ry = ry, c = "#2e5a34", m = "Glass", t = 0.25 }, a, 0.16, l)
			put({ n = "Bottle", s = "Cylinder", w = 0.34, h = 0.14, d = 0.14, ry = ry, c = "#2e5a34", m = "Glass", t = 0.25 }, a + math.cos(ry) * 0.56, 0.16, l - math.sin(ry) * 0.56)
		elseif kind == "plank" then
			-- Leant on the wall.
			put({ n = "Plank", s = "Block", w = 3.2, h = 0.16, d = 0.6, rz = sd * 1.2, c = "#4a3a2b", m = "WoodPlanks" }, sd * (H - 0.9), 1.45, l)
		else
			-- A little heap of fallen bricks against the wall.
			stand(put, "Rubble", if k % 2 == 0 then "rubbleA" else "rubbleB", sd * (H - 1.0), 0, l, 0.5, shade(look.wall, 1.2), look.wallM, ry)
		end
	end
end
Sewer.grime = grime

-- A rusty valve on the big pipe at l: a body, a stem out over the walkway, a red wheel.
local function pipeValve(put: any, look: Look, l: number)
	local a = -(Sewer.HALF - 1.4)
	put({ n = "ValveBody", s = "Cylinder", w = 1.3, h = 2.1, d = 2.1, ry = HALF_PI, c = shade(look.pipe, 0.75), m = look.pipeM }, a, 5.2, l)
	for _, e in { -0.84, 0.84 } do
		sculpt(put, "Flange", "flange", a, 5.2, l + e, 0.5, 2.5, 2.5, shade(look.pipe, 0.9), look.pipeM, HALF_PI)
	end
	put({ n = "Stem", s = "Cylinder", w = 1.4, h = 0.34, d = 0.34, c = "#4a5053", m = "Metal" }, a + 1.2, 5.2, l)
	-- (The wheel faces out over the walkway.)
	sculpt(put, "Wheel", "wheel", a + 1.8, 5.2, l, 2.0, 2.0, 0.3, "#a5352a", "Metal", -HALF_PI)
end

-- A pipe (at a, y, size d) bending up into the roof at l: an elbow, a riser, a collar.
local function riser(put: any, colour: string, m: string, a: number, y: number, d: number, l: number, plain: boolean?)
	local H, S = Sewer.HALF, Sewer.SPRING
	local roof = S + math.sqrt(math.max(0, H * H - a * a)) + 0.6
	put({ n = "Elbow", s = "Ball", w = d * 1.05, h = d * 1.05, d = d * 1.05, c = colour, m = m }, a, y, l)
	put({ n = "Riser", s = "Cylinder", w = roof - y, h = d, d = d, rz = HALF_PI, c = colour, m = m }, a, (roof + y) / 2, l)
	if plain then
		return -- (the small pipes and cables: no collar, the sewer's part budget)
	end
	put({ n = "Flange", s = "Cylinder", w = 0.3, h = d + 0.4, d = d + 0.4, rz = HALF_PI, c = shade(colour, 0.7), m = m }, a, roof - 1.0, l)
end

-- A stretch of tunnel `len` long round the frame's l = 0: arched brick roof, walls, walkways with
-- kerbs, the water channel, pipes along the walls. `inner` (a chamber's half tunnel): the side
-- (+1 / -1 along l) its chamber is on, where the pipes bend up into the roof instead of ending in
-- the chamber's opening.
local function tunnel(put: any, look: Look, len: number, seed: number, pipes: string, inner: number?)
	local H, S, C = Sewer.HALF, Sewer.SPRING, Sewer.CHANNEL
	-- The roof: eight slats round a half circle, each a shade off the next.
	local R = H + 0.5
	local slat = 2 * R * math.sin(math.pi / 16) + 0.3
	for k = 0, 7 do
		local phi = (k + 0.5) * math.pi / 8
		local tone = 0.9 + 0.2 * hash(seed, k)
		-- (Every other slat a hair further into the chamber: ends in one plane would flicker.)
		local nose = if inner and k % 2 == 1 then 0.02 else 0
		put({ n = "Roof", s = "Block", w = slat, h = 1, d = len + nose, rz = phi - HALF_PI, c = shade(look.wall, tone), m = look.wallM, solid = true, wall = true }, R * math.cos(phi), S + R * math.sin(phi), (inner or 0) * nose / 2)
	end
	for _, side in { -1, 1 } do
		put({ n = "Wall", s = "Block", w = 1, h = S + 2.4, d = len, c = look.wall, m = look.wallM, solid = true, wall = true }, side * (H + 0.5), (S - 2.4) / 2, 0)
		-- The area's band low on the wall: damp, paint or a tide line.
		-- (Just proud of the wall, under the drips' streaks and the spray paint.)
		put({ n = "Damp", s = "Block", w = 0.1, h = look.band.h, d = len, c = look.band.c, m = look.wallM }, side * (H + 0.015), look.band.y, 0)
		put({ n = "Walkway", s = "Block", w = H - C - 0.2, h = 2.2, d = len, c = look.walk, m = look.walkM, solid = true }, side * (C + 0.2 + (H - C - 0.2) / 2), -1.1, 0)
		-- (The kerb's nose just over the walkway's edge: flush faces would flicker.)
		put({ n = "Kerb", s = "Block", w = 0.5, h = 0.5, d = len, c = look.kerb, m = "Concrete", solid = true }, side * (C + 0.4), 0.05, 0)
		if not inner then
			-- Slime along the channel's edge.
			put({ n = "Slime", s = "Block", w = 0.08, h = 0.9, d = len, c = "#2a3a24", m = "Slate" }, side * (C + 0.16), -0.75, 0)
		end
	end
	put({ n = "Bed", s = "Block", w = C * 2 + 0.4, h = 0.4, d = len, c = "#111a16", m = "Slate", solid = true }, 0, -2.4, 0)
	-- Murky water: dark, barely see-through. (No reflectance: down here it mirrored the sky's
	-- environment light and read as a bright beige slab in Studio, 2026-12-14.)
	-- (SmoothPlastic, darker: Glass mirrored the lamps' light and read as a pale flat sheet in
	-- Studio, 2026-12-21, as the Catacombs' water did.)
	put({ n = "Water", s = "Block", w = C * 2, h = 0.25, d = len, c = shade(look.water, 0.62), m = "SmoothPlastic" }, 0, -1.15, 0)
	-- Pipes run along the walls (cylinders: axis turned along the tunnel), joined with flanges;
	-- in a chamber's half tunnel they stop short and bend up into the roof.
	local runs: { { number } } = {}
	if pipes ~= "none" then
		table.insert(runs, { -(H - 1.4), 5.2, 1.6, 1 })
		table.insert(runs, { -(H - 2.8), 7.5, 0.7, 2 })
		if pipes == "more" then
			table.insert(runs, { H - 1.5, 4.6, 1.2, 3 })
		else
			table.insert(runs, { H - 1.1, 4.4, 0.45, 4 })
		end
	end
	local cut = if inner then 1.0 else 0
	for _, r in runs do
		local a, y, d, kind = r[1], r[2], r[3], r[4]
		local colour = if kind == 1 then look.pipe elseif kind == 2 then look.small elseif kind == 3 then look.side else "#222628"
		local m = if kind == 1 or kind == 3 then look.pipeM elseif kind == 2 then "Metal" else "Plastic"
		local name = if kind == 4 then "Cable" else "Pipe"
		local mid = if inner then -inner * cut / 2 else 0
		put({ n = name, s = "Cylinder", w = len - cut, h = d, d = d, ry = HALF_PI, c = colour, m = m }, a, y, mid)
		if kind == 1 or kind == 3 then
			-- A flange where one length meets the next (each cell puts the one at its +l end).
			if not inner then
				-- (Its face stops short of the pipe's end: flush, the two would flicker.)
				sculpt(put, "Flange", "flange", a, y, len / 2 - 0.22, 0.55, d + 0.6, d + 0.6, shade(colour, 0.8), m, HALF_PI)
			end
		end
		if kind == 1 and not inner then
			-- (And one in the lamplight.)
			sculpt(put, "Flange", "flange", a, y, 2, 0.55, d + 0.6, d + 0.6, shade(colour, 0.9), m, HALF_PI)
		end
		if inner then
			-- Every pipe and cable bends up into the roof here. (The smaller ones used to end in a
			-- cap, and read as pipes stopping in mid-air where the tunnels meet; Studio, 2026-12-21.)
			riser(put, colour, m, a, y, d, inner * (len / 2 - cut), kind ~= 1)
		end
	end
	if inner then
		return
	end
	-- (Straight runs only, from here.)
	if pipes ~= "none" then
		-- Wall brackets under the big pipe, and now and then a valve on it.
		for _, l in { -10, 13 } do
			put({ n = "Bracket", s = "Block", w = 1.4, h = 0.25, d = 0.35, c = "#2f3436", m = "Metal" }, -(H - 0.5), 4.3, l)
			put({ n = "Strap", s = "Block", w = 0.2, h = 1.9, d = 0.3, c = "#2f3436", m = "Metal" }, -(H - 1.4) - 0.85, 5.1, l)
		end
		if hash(seed, 12) < 0.3 then
			pipeValve(put, look, -3)
		end
	end
	-- (Clear of the drain at -7 and the spray paint round 5; lit by the lamp at 0.)
	for _, l in { -4.9, 10.9 } do
		archRib(put, look, l)
	end
	grime(put, look, len, seed, 1, true)
	-- Scum drifting on the water (client/Sewer floats it along; drift = how far before it loops).
	for k = 1, 2 do
		local r = 0.35 + hash(seed, 190 + k) * 0.5
		local l = (hash(seed, 200 + k) - 0.5) * len
		put({ n = "Scum", s = "Cylinder", w = 0.03, h = r * 1.5, d = r, rz = HALF_PI, ry = hash(seed, 210 + k) * 3, c = if k % 2 == 0 then "#4d5634" else "#5f5d44", m = "Fabric", drift = { len = len, l = l } }, (hash(seed, 220 + k) - 0.5) * (C * 1.4), -1.0, l)
	end
	if look.wallM == "Slate" then
		-- Mineral drips grown down from the roof (off the lamp's side and the middle, where you look).
		for k = 1, 5 do
			local a = (hash(seed, 240 + k) - 0.62) * 7
			local h = 0.9 + hash(seed, 250 + k) * 1.5
			sculpt(put, "Stalactite", if k % 2 == 0 then "icicleA" else "icicleB", a, S + math.sqrt(H * H - a * a) + 0.15 - h / 2, (k - 3) * len / 5.6 + (hash(seed, 260 + k) - 0.5) * 3, 0.3 + h * 0.2, h, 0.3 + h * 0.2, if k % 2 == 0 then "#9fb0a6" else "#869a94", "Limestone", hash(seed, 270 + k) * 6.28)
		end
	end
	-- Drips from the roof, and low mist over the water (client/Sewer: fx).
	put({ n = "Drips", s = "Block", w = 5, h = 0.2, d = len * 0.8, c = "#000000", t = 1, fx = "drip" }, 0, S + 5.6, 0)
	put({ n = "Mist", s = "Block", w = C * 2, h = 0.4, d = len, c = "#000000", t = 1, fx = "mist" }, 0, -0.6, 0)
end

-- Spandrels: fill the corners of a chamber's opening round a tunnel's arch, so you never see past
-- it: the arch's line in two straight runs each side (0 to 45 and 45 to 90 degrees), wedges under
-- each run and blocks over them, all in the chamber face's frame (`face`: the l of its middle).
local function spandrels(put: any, look: Look, face: number)
	local S, H = Sewer.SPRING, Sewer.HALF
	local top = Sewer.CROWN + 0.6
	local mx, my = H * math.cos(math.pi / 4), S + H * math.sin(math.pi / 4) -- the 45 degree point
	for _, side in { -1, 1 } do
		-- (Wedges: their slope runs along local z; turned so z points out along a, flipped so the
		-- right angle sits up at the top: the slope follows the arch.)
		put({ n = "Arch", s = "Wedge", w = 1, h = my - S, d = H - mx, ry = side * HALF_PI, rz = math.pi, c = look.wall, m = look.wallM, solid = true, wall = true }, side * (H + mx) / 2, (S + my) / 2, face)
		put({ n = "Arch", s = "Wedge", w = 1, h = Sewer.CROWN - my, d = mx, ry = side * HALF_PI, rz = math.pi, c = look.wall, m = look.wallM, solid = true, wall = true }, side * mx / 2, (my + Sewer.CROWN) / 2, face)
		put({ n = "Arch", s = "Block", w = H + 0.6 - mx, h = top - my, d = 1, c = look.wall, m = look.wallM, solid = true, wall = true }, side * (mx + H + 0.6) / 2, (my + top) / 2, face)
		put({ n = "Springer", s = "Block", w = 1.0, h = 0.6, d = 1.3, c = look.rib, m = look.wallM }, side * (H + 0.1), S + 0.1, face)
	end
	-- (No block over the crown or beside the springers: the chamber's ceiling and corner piers
	-- already fill those, and the parts went to the pipes' bends; sewer part budget.)
	-- A keystone at the crown.
	put({ n = "Keystone", s = "Block", w = 1.6, h = 1.2, d = 1.3, c = look.rib, m = look.wallM }, 0, Sewer.CROWN + 0.1, face)
end

-- A caged lamp hanging at (a, y, l): an old bulkhead pendant on its chain. A ceiling plate, the
-- chain, a hood, a frosted glass globe with a small bulb glowing inside, and an iron cage that
-- runs from the hood to a foot ring, every piece on the next (11 pieces: the maze's budget).
-- (Kegan, 2026-12-21: the bare neon ball blew out into a glaring disc behind loose bars, and
-- the bars hung from nothing at the bottom.)
local function lamp(put: any, look: Look, a: number, y: number, l: number, flicker: boolean, boss: boolean?)
	local iron = "#2b3033"
	-- The globe: frosted, faintly the lamp's colour; the bulb inside does the glowing.
	put({ n = "Globe", s = "Ball", w = 0.8, h = 0.8, d = 0.8, c = shade(look.lamp, 0.85), m = "Glass", t = 0.45 }, a, y, l)
	put({ n = "Bulb", s = "Ball", w = 0.36, h = 0.36, d = 0.36, c = look.lamp, m = "Neon", lamp = { colour = look.lamp, range = 22, brightness = 2.2, flicker = flicker } }, a, y + 0.05, l)
	-- The hood (a squat dome over the globe) and its collar.
	put({ n = "Hood", s = "Cylinder", w = 0.22, h = 1.5, d = 1.5, rz = HALF_PI, c = iron, m = "Metal" }, a, y + 0.66, l)
	put({ n = "Collar", s = "Cylinder", w = 0.5, h = 0.45, d = 0.45, rz = HALF_PI, c = "#3a4044", m = "Metal" }, a, y + 0.97, l)
	-- The cage: four bars from the hood's rim down to the foot ring.
	local R = 0.6
	for k = 0, 3 do
		local ang = k * HALF_PI + math.pi / 4
		put({ n = "Cage", s = "Block", w = 0.1, h = 1.22, d = 0.1, c = iron, m = "Metal" }, a + math.cos(ang) * R, y - 0.02, l + math.sin(ang) * R)
	end
	put({ n = "Foot", s = "Cylinder", w = 0.12, h = R * 2 + 0.12, d = R * 2 + 0.12, rz = HALF_PI, c = iron, m = "Metal" }, a, y - 0.66, l)
	-- The chain up to a plate on the crown.
	put({ n = "Chain", s = "Block", w = 0.12, h = Sewer.CROWN - y - 1.15, d = 0.12, c = iron, m = "Metal" }, a, (Sewer.CROWN + y + 1.15) / 2, l)
	if not boss then -- (a chamber's lamp hangs from its stone boss)
		put({ n = "CeilingPlate", s = "Cylinder", w = 0.12, h = 0.7, d = 0.7, rz = HALF_PI, c = iron, m = "Metal" }, a, Sewer.CROWN - 0.06, l)
	end
end

-- Lore (Kegan, 2026-12-15: "as detailed as possible for maximum engagement and community lore
-- building"): Gus, the old sewer keeper, fed a little rat called Joe, and Joe kept growing. Spray
-- paint on the tunnel walls, Gus's log pages by the three valves (nearest first, so they read in
-- order on the hunt), a MISSING poster for Gus where you climb down, brass Water Works plates in
-- the old brick, and the city's lost things in Joe's junk piles.
local GRAFFITI = {
	{ "JOE WAS HERE", "#e0463c" },
	{ "DON'T FEED THE RAT", "#f2d64b" },
	{ "TURN BACK", "#e0463c" },
	{ "GUS 4 EVER", "#7fe08a" },
	{ "THE RAT IS REAL", "#f2f2f2" },
	{ "SQUEAK", "#f29fd0" },
	{ "WHO ATE MY LUNCH?", "#f2d64b" },
	{ "IT'S BIGGER THAN A CAR", "#e0463c" },
	{ "KEEP LEFT", "#f2f2f2" },
	{ "J.", "#7fd4f2" },
}
Sewer.GRAFFITI = GRAFFITI
local LOG = {
	"GUS'S LOG. Day 1. Fed the little rat my sandwich. Calling him Joe.",
	"GUS'S LOG. Day 40. Joe ate my boots. Joe is the size of a dog now.",
	"GUS'S LOG. Day 200. Joe is the size of a CAR. Only a car could stop him now. Gus",
}
Sewer.LOG = LOG
-- Gus's lost log (the chapter after the vault): eight pages hidden round the maze.
Sewer.LOST = {
	"GUS'S LOG. Day 12. Joe learned to open my lunchbox. Clever little rat.",
	"GUS'S LOG. Day 63. Found Joe a top hat in the drains. He wears it ALL the time now.",
	"GUS'S LOG. Day 98. Joe's collecting. Coins, rings, car keys. He calls it his hoard.",
	"GUS'S LOG. Day 140. Joe dug a room behind his vault. Won't let me in. Says it's for the KING.",
	"GUS'S LOG. Day 171. I saw inside. A throne! And a crown of real gold. Joe thinks he's king down here.",
	"GUS'S LOG. Day 230. If Joe's ever beaten he'll come back to guard that crown. Twice as mad.",
	"GUS'S LOG. Day 251. When Joe's angry he opens the big pipes and the cistern floods. Be quick!",
	"GUS'S LOG. Last page. Beat him again and the King's Crown room is yours. Tell Joe I'm sorry. Gus",
}
Sewer.LOG_KEY = "sewer.logs" -- the quest state the server marks once all eight are found
Sewer.LOG_NEAR = 9 -- studs from a page's cell middle to take it

-- A page pinned to a wall (in a frame whose +l points out of the wall into the room): paper, a
-- pin, its text on the face toward the room.
local function page(put: any, a: number, y: number, l: number, text: string, w: number?, h: number?, colour: string?)
	local pw, ph = w or 2.6, h or 1.9
	put({ n = "Page", s = "Block", w = pw, h = ph, d = 0.05, rz = 0.04, c = colour or "#e6d8b4", m = "Fabric", text = text, textFace = "Back", tc = "#2a1d10", font = "hand" }, a, y, l)
	put({ n = "Pin", s = "Ball", w = 0.18, h = 0.18, d = 0.18, c = "#c0392b", m = "SmoothPlastic" }, a, y + ph / 2 - 0.15, l + 0.06)
end

-- The sealed arch to the Catacombs (Sewer.SEALED, shared/Catacombs): in an end wall's frame (its
-- a along the wall, l through it; `inn` the sign of l that points into the cell), a doorway cut
-- through the brick, older stone round it lined with bones and skulls, an iron ossuary gate
-- chained and padlocked, the old warning carved over it, steps going down into the dark behind,
-- candles someone still lights, and the red X from the map in the shack painted beside it.
local BONE, BONE_OLD = "#d9cfb2", "#b8ab88"
-- A modelled bone piece (shared/BoneShapes name) through a frame writer, its origin at (a, y, l),
-- scaled (sx, sy, sz), facing the frame's +l when `facing` is 1 and -l when -1, turned `yaw` more.
local function bonePiece(put: any, name: string, n: string, a: number, y: number, l: number, sx: number, sy: number, sz: number, c: string, facing: number, yaw: number?, roll: number?)
	local sh = BoneShapes.SHAPES[name]
	local ry = (if facing < 0 then math.pi else 0) + (yaw or 0)
	local cx, cy, cz = sh.centre.x * sx, sh.centre.y * sy, sh.centre.z * sz
	local cr, sr = math.cos(ry), math.sin(ry)
	return put({ n = n, s = "Mesh", mesh = name, w = sh.size.x * sx, h = sh.size.y * sy, d = sh.size.z * sz, c = c, m = "SmoothPlastic", ry = ry, rz = roll }, a + cx * cr + cz * sr, y + cy, l - cx * sr + cz * cr)
end
local function ossuaryGate(wput: any, look: Look, inn: number)
	local W = Sewer.HALF + 0.5
	local H = Sewer.CROWN + 3.4
	local DW, DH = 5.2, 7.2 -- the doorway (the tunnel's crown is 10 up: lintel and skulls fit under it)
	local y0 = (Sewer.CROWN + 1 - 2.4) / 2 - H / 2 -- the end wall's foot
	local side = (W * 2 - DW) / 2
	for _, e in { -1, 1 } do
		wput({ n = "EndWall", s = "Block", w = side, h = H, d = 1, c = look.wall, m = look.wallM, solid = true, wall = true }, e * (DW / 2 + side / 2), y0 + H / 2, 0)
	end
	wput({ n = "EndWall", s = "Block", w = DW, h = H - DH - (0 - y0), d = 1, c = look.wall, m = look.wallM, solid = true, wall = true }, 0, (DH + y0 + H) / 2, 0)
	-- The older stone surround: pale limestone jambs and a lintel standing proud of the brick.
	local stone = "#8f8571"
	for _, e in { -1, 1 } do
		wput({ n = "Jamb", s = "Block", w = 1.4, h = DH + 1.4, d = 1.6, c = stone, m = "Limestone", solid = true }, e * (DW / 2 + 0.7), (DH + 1.4) / 2, 0)
		-- Bones stacked up each jamb's face (the picture-less Pebble block behind, and modelled bone
		-- ends in front, shared/BoneShapes bankN), a column of skulls set in them.
		wput({ n = "BoneBank", s = "Block", w = 1.2, h = DH - 0.6, d = 0.5, c = "#5e533f", m = "Pebble" }, e * (DW / 2 + 0.7), (DH - 0.6) / 2 + 0.3, inn * 0.95)
		local N = BoneShapes.NARROW
		local nb = math.max(1, math.floor((DH - 0.6) / N.h + 0.5))
		local bh = (DH - 0.6) / nb
		for k = 0, nb - 1 do
			bonePiece(wput, "bankN", "BoneEnds", e * (DW / 2 + 0.7), 0.3 + (k + 0.5) * bh, inn * (0.95 + 0.25 - 0.1), 1.2 / N.w, bh / N.h, 1, shade(BONE_OLD, 0.92 + k * 0.05), inn)
		end
		for k = 0, 2 do
			local sy = 1.3 + k * 2.2
			bonePiece(wput, "skull", "Skull", e * (DW / 2 + 0.7), sy, inn * 1.35, 0.9, 0.9, 0.9, BONE, inn, (k - 1) * 0.2 * e)
		end
	end
	wput({ n = "Lintel", s = "Block", w = DW + 3.6, h = 1.6, d = 1.8, c = stone, m = "Limestone", solid = true }, 0, DH + 0.8, 0)
	-- A row of skulls along the lintel's top.
	for k = 0, 5 do
		local a = -DW / 2 - 0.9 + k * (DW + 1.8) / 5
		bonePiece(wput, "skull", "Skull", a, DH + 1.6 + 0.6 * 0.85, inn * 0.3, 0.85, 0.85, 0.85, if k % 2 == 0 then BONE else BONE_OLD, inn, (k - 2.5) * 0.12)
	end
	-- The name over the door (Kegan, 2026-12-21: just "Kingdom of the Dead", and a sign that
	-- belongs down here): a dark stone tablet set into the lintel, its letters inlaid in old bone
	-- in the Catacombs' carved serif, a raised limestone rim round it, and crossed thigh bones
	-- under a skull at each end.
	local TW, TH = DW + 0.9, 1.12
	local face = if inn > 0 then "Back" else "Front"
	wput({ n = "SignTablet", s = "Block", w = TW, h = TH, d = 0.12, c = "#3b342b", m = "Slate", text = "KINGDOM OF THE DEAD", textFace = face, tc = "#e3d8ba", font = "serif" }, 0, DH + 0.8, inn * 0.95)
	for _, e in { -1, 1 } do
		wput({ n = "SignRim", s = "Block", w = TW + 0.36, h = 0.16, d = 0.2, c = "#b3a88f", m = "Limestone" }, 0, DH + 0.8 + e * (TH / 2 + 0.08), inn * 0.97)
		wput({ n = "SignRim", s = "Block", w = 0.16, h = TH, d = 0.2, c = "#b3a88f", m = "Limestone" }, e * (TW / 2 + 0.08), DH + 0.8, inn * 0.97)
		-- Crossed thigh bones with a small skull on the cross, either end of the tablet.
		local ea = e * (TW / 2 + 0.16 + (DW + 3.6 - TW - 0.32) / 4)
		for _, r in { 0.62, -0.62 } do
			bonePiece(wput, "femur", "SignBone", ea, DH + 0.8, inn * 1.0, 0.44, 0.5, 0.5, BONE_OLD, inn, 0, r)
		end
		bonePiece(wput, "skull", "SignSkull", ea, DH + 0.8, inn * 1.2, 0.55, 0.55, 0.55, BONE, inn, e * -0.15)
	end
	-- The iron gate: bars, cross bars with rivets, spikes on top, a chain and a big padlock.
	for k = 0, 6 do
		wput({ n = "Bar", s = "Block", w = 0.28, h = DH - 0.2, d = 0.28, c = "#24211e", m = "Metal", solid = true }, -DW / 2 + 0.4 + k * (DW - 0.8) / 6, DH / 2, inn * 0.1)
		wput({ n = "Spike", s = "Wedge", w = 0.25, h = 0.5, d = 0.3, c = "#24211e", m = "Metal" }, -DW / 2 + 0.4 + k * (DW - 0.8) / 6, DH + 0.15 - 0.2, inn * 0.1)
	end
	for _, y in { 1.4, 4.3, 7.4 } do
		wput({ n = "CrossBar", s = "Block", w = DW - 0.2, h = 0.3, d = 0.4, c = "#2c2a28", m = "Metal" }, 0, y, inn * 0.1)
	end
	wput({ n = "Chain", s = "Block", w = 1.6, h = 0.2, d = 0.25, c = "#4a4440", m = "Metal", rz = 0.5 }, 0.2, 4.6, inn * 0.4)
	wput({ n = "Chain", s = "Block", w = 1.6, h = 0.2, d = 0.25, c = "#4a4440", m = "Metal", rz = -0.5 }, -0.2, 4.6, inn * 0.45)
	wput({ n = "Padlock", s = "Block", w = 0.9, h = 1.1, d = 0.45, c = "#6b5a2c", m = "CorrodedMetal" }, 0, 3.9, inn * 0.55)
	wput({ n = "Keyhole", s = "Block", w = 0.16, h = 0.4, d = 0.05, c = "#0d0b09", m = "SmoothPlastic" }, 0, 3.8, inn * 0.79)
	-- Behind it: steps going down into black.
	for k = 0, 5 do
		wput({ n = "Step", s = "Block", w = DW, h = 0.6, d = 1.6, c = "#3e3a33", m = "Slate" }, 0, -0.5 - k * 1.1, -inn * (1.2 + k * 1.6))
	end
	wput({ n = "Dark", s = "Block", w = DW + 2, h = DH + 8, d = 1, c = "#000000", m = "SmoothPlastic", solid = true, wall = true }, 0, DH / 2 - 3, -inn * 11)
	for _, e in { -1, 1 } do
		wput({ n = "DarkSide", s = "Block", w = 1, h = DH + 8, d = 10, c = "#0a0908", m = "Slate", solid = true, wall = true }, e * (DW / 2 + 0.5), DH / 2 - 3, -inn * 6)
	end
	wput({ n = "DarkTop", s = "Block", w = DW + 2, h = 1, d = 10, c = "#0a0908", m = "Slate", solid = true, wall = true }, 0, DH + 0.5, -inn * 6)
	wput({ n = "DarkFloor", s = "Block", w = DW + 2, h = 1, d = 11, c = "#0a0908", m = "Slate", solid = true }, 0, -7.6, -inn * 6)
	-- An iron candle stand either side (still burning: someone comes here), a soft warm glow.
	for _, e in { -1, 1 } do
		local ca = e * (DW / 2 + 2.6)
		wput({ n = "StandFoot", s = "Cylinder", w = 0.2, h = 1.2, d = 1.2, rz = HALF_PI, c = "#24211e", m = "Metal" }, ca, 0.1, inn * 1.6)
		wput({ n = "Stand", s = "Block", w = 0.18, h = 4.2, d = 0.18, c = "#24211e", m = "Metal" }, ca, 2.2, inn * 1.6)
		wput({ n = "StandArm", s = "Block", w = 1.6, h = 0.14, d = 0.14, c = "#24211e", m = "Metal" }, ca, 4.2, inn * 1.6)
		for _, q in { -0.7, 0, 0.7 } do
			local ch = if q == 0 then 0.9 else 0.6
			wput({ n = "Candle", s = "Cylinder", w = ch, h = 0.3, d = 0.3, rz = HALF_PI, c = "#efe4c4", m = "SmoothPlastic" }, ca + q, 4.3 + ch / 2, inn * 1.6)
			wput({ n = "Flame", s = "Egg", w = 0.2, h = 0.4, d = 0.2, c = "#ffb347", m = "Neon" }, ca + q, 4.3 + ch + 0.22, inn * 1.6)
		end
	end
	wput({ n = "GateGlow", s = "Block", w = 0.2, h = 0.2, d = 0.2, c = "#000000", t = 1, lamp = { colour = "#ffb357", range = 16, brightness = 0.9, flicker = true } }, 0, 6, inn * 2.5)
	-- The red X from Silas's map, sprayed on the flat brick between the jamb and the arch, over the
	-- candles, the paint run down in drips. (It hung off the arch's edge; Kegan, 2026-12-21.)
	local xa, xy = -(DW / 2 + 1.4 + 1.2), 6.1
	wput({ n = "MapX", s = "Block", w = 1.3, h = 1.3, d = 0.05, c = "#000000", t = 1, text = "X", textFace = if inn > 0 then "Back" else "Front", tc = "#b01818", font = "hand" }, xa, xy, inn * 0.53)
	for k, q in { { -0.38, 0.5 }, { 0.12, 0.32 }, { 0.42, 0.62 } } do
		wput({ n = "PaintDrip", s = "Block", w = 0.06, h = q[2], d = 0.02, c = "#9a1616", m = "SmoothPlastic" }, xa + q[1] * 0.7, xy - 0.22 - q[2] / 2 + k * 0.03, inn * 0.51)
	end
end

-- The end wall with the vent to the Keeper's Pipes (Sewer.VENT, shared/GusPipes) in an end wall's
-- frame (`inn` the sign of l into the cell): the brick round an opening low in its middle, an old
-- riveted iron frame round it (the grille itself is client/GusPipes': it pries open), soot
-- blown out round it, a draft-stirred cobweb and Gus's chalk "G" by it, faded.
local function ventWall(wput: any, look: Look, inn: number)
	local W = Sewer.HALF + 0.5
	local H = Sewer.CROWN + 3.4
	local VW, VH = Sewer.VENT_W, Sewer.VENT_H
	local y0 = (Sewer.CROWN + 1 - 2.4) / 2 - H / 2 -- the end wall's foot
	local side = (W * 2 - VW) / 2
	for _, e in { -1, 1 } do
		wput({ n = "EndWall", s = "Block", w = side, h = H, d = 1, c = look.wall, m = look.wallM, solid = true, wall = true }, e * (VW / 2 + side / 2), y0 + H / 2, 0)
		wput({ n = "Damp", s = "Block", w = side - 1.6 - 0.5, h = look.band.h, d = 0.1, c = look.band.c, m = look.wallM }, e * (VW / 2 + 0.5 + (side - 1.6 - 0.5) / 2 + 0.1), look.band.y, inn * 0.55)
	end
	wput({ n = "EndWall", s = "Block", w = VW, h = y0 + H - VH, d = 1, c = look.wall, m = look.wallM, solid = true, wall = true }, 0, (VH + y0 + H) / 2, 0)
	wput({ n = "EndWall", s = "Block", w = VW, h = 0 - y0, d = 1, c = look.wall, m = look.wallM, solid = true }, 0, y0 / 2, 0)
	-- The iron frame: posts and a lintel standing proud of the brick, a sill plate, rivets.
	local iron, dark = "#3b3f41", "#25292b"
	for _, e in { -1, 1 } do
		-- (A shade into the opening, and the lintel a shade under the wall over it: no shared faces.)
		wput({ n = "VentPost", s = "Block", w = 0.8, h = VH + 0.7, d = 1.4, c = iron, m = "CorrodedMetal" }, e * (VW / 2 + 0.3), (VH + 0.7) / 2, 0)
		for q = 0, 3 do
			wput({ n = "Rivet", s = "Ball", w = 0.22, h = 0.22, d = 0.22, c = dark, m = "Metal" }, e * (VW / 2 + 0.35), 0.9 + q * 1.9, inn * 0.72)
		end
	end
	wput({ n = "VentLintel", s = "Block", w = VW + 1.4, h = 0.8, d = 1.4, c = iron, m = "CorrodedMetal" }, 0, VH + 0.3, 0)
	wput({ n = "VentSill", s = "Block", w = VW, h = 0.16, d = 1.2, c = dark, m = "Metal" }, 0, 0.06, inn * 0.05)
	wput({ n = "VentPlate", s = "Block", w = 3.4, h = 0.6, d = 0.1, c = "#7a6034", m = "Metal", text = "W.W. AIR 7", textFace = if inn > 0 then "Back" else "Front", tc = "#2a1d10" }, 0, VH + 0.35, inn * 0.75)
	-- Soot blown out round the opening (the draft from the pipes), a cobweb in the top corner.
	-- (Two soft see-through layers, darkest by the opening: no hard black band.)
	wput({ n = "Soot", s = "Block", w = VW + 3.2, h = 1.4, d = 0.06, c = shade(look.wall, 0.6), m = look.wallM, t = 0.55 }, 0, VH + 1.55, inn * 0.53)
	wput({ n = "Soot", s = "Block", w = VW + 1.6, h = 0.8, d = 0.06, c = shade(look.wall, 0.55), m = look.wallM, t = 0.5 }, 0, VH + 1.2, inn * 0.55)
	wput({ n = "Cobweb", s = "Wedge", w = 0.04, h = 1.4, d = 1.4, ry = HALF_PI, c = "#c9c9c0", m = "Fabric", t = 0.6 }, VW / 2 + 1.1, VH + 1.6, inn * 0.56)
	-- Gus's chalk mark beside it, faded: a G in a circle.
	wput({ n = "Chalk", s = "Block", w = 1.4, h = 1.4, d = 0.05, c = "#000000", t = 1, text = "(G)", textFace = if inn > 0 then "Back" else "Front", tc = "#b9b5a6", font = "hand" }, -(VW / 2 + 1.6), 4.6, inn * 0.53)
end

-- The sign where one area meets the next: an enamel board on two rods under the crown, its name
-- for the area you're walking into on either side. `ahead` is toward -l, `behind` toward +l.
local function areaSign(put: any, ahead: Look, behind: Look)
	local y = 8.45
	put({ n = "AreaBoard", s = "Block", w = 5.3, h = 1.4, d = 0.2, c = "#262b2d", m = "Metal" }, 0, y, 0)
	for _, q in { { ahead, 1, "Back" }, { behind, -1, "Front" } } do
		local look = q[1] :: Look
		put({ n = "AreaSign", s = "Block", w = 5.0, h = 1.1, d = 0.08, c = look.plate, m = "SmoothPlastic", text = look.name, textFace = q[3], tc = look.ink }, 0, y, (q[2] :: number) * 0.12)
	end
	for _, e in { -2.1, 2.1 } do
		local roof = Sewer.SPRING + math.sqrt(Sewer.HALF ^ 2 - e * e)
		put({ n = "AreaRod", s = "Block", w = 0.14, h = roof - y - 0.6, d = 0.14, c = "#262b2d", m = "Metal" }, e, (roof + 0.1 + y + 0.7) / 2, 0)
	end
end

-- A cell's pieces (the heart's cells have none: client/Sewer builds the heart as one room).
function Sewer.cell(i: number, j: number): { Piece }
	local out: { Piece } = {}
	if inHeart(i, j) then
		return out
	end
	local look = Sewer.LOOKS[Sewer.zone(i, j)]
	local cu, cv = Sewer.cellCity(i, j)
	local seed = i * 31 + j * 7 + 3
	local opens = {}
	for _, d in DIRS do
		opens[`{d[1]},{d[2]}`] = Sewer.isOpen(i, j, d[1], d[2])
	end
	-- (grid +i is city -u: a tunnel toward (di, dj) runs along city (-di, -dj).)
	local pipes = if Sewer.zone(i, j) == "pipes" then "more" elseif Sewer.zone(i, j) == "cistern" and hash(seed, 9) < 0.5 then "none" else "some"
	for _, d in { { 1, 0 }, { 0, 1 } } do
		local ni, nj = i + d[1], j + d[2]
		if opens[`{d[1]},{d[2]}`] and not inHeart(ni, nj) and Sewer.zone(ni, nj) ~= Sewer.zone(i, j) then
			local u, v = Sewer.cellCity(i + d[1] / 2, j + d[2] / 2)
			areaSign(frame(out, u, v, if d[1] == 1 then HALF_PI else 0), Sewer.LOOKS[Sewer.zone(ni, nj)], look)
		end
	end
	local straightU = opens["1,0"] and opens["-1,0"] and not opens["0,1"] and not opens["0,-1"]
	local straightV = opens["0,1"] and opens["0,-1"] and not opens["1,0"] and not opens["-1,0"]
	if straightU or straightV then
		-- One tunnel straight through: along v (turn 0: l along +v) or along u (turn HALF_PI).
		local put = frame(out, cu, cv, if straightU then HALF_PI else 0)
		tunnel(put, look, Sewer.CELL, seed, pipes)
		-- A wall lamp on most straights (pools of light with dark between), sometimes a drain grate.
		if hash(seed, 1) < 0.65 then
			lamp(put, look, Sewer.HALF - 2.2, 7.2, 0, hash(seed, 2) < 0.4)
		else
			-- No lamp: a faint cold glow from nowhere in particular, so it's dark but never black.
			put({ n = "Fill", s = "Block", w = 0.2, h = 0.2, d = 0.2, c = "#000000", t = 1, lamp = { colour = if look.fill > 1 then "#8fd6d0" else "#8a9c96", range = 30, brightness = look.fill } }, 0, Sewer.CROWN - 1, 0)
		end
		-- Spray paint on about a third of the straights, on the wall away from the drain grate.
		if hash(seed, 30) < 0.36 then
			local g = GRAFFITI[1 + math.floor(hash(seed, 31) * #GRAFFITI) % #GRAFFITI]
			local side = if hash(seed, 3) < 0.5 and hash(seed, 4) >= 0.5 then -1 else 1
			put({ n = "Graffiti", s = "Block", w = 0.05, h = 2.2, d = 8, c = "#000000", t = 1, text = g[1], textFace = if side == 1 then "Left" else "Right", tc = g[2], font = "hand", textRot = (hash(seed, 32) - 0.5) * 8 }, side * (Sewer.HALF - 0.03), 1.7, 5)
		end
		if hash(seed, 3) < 0.5 then
			local side = if hash(seed, 4) < 0.5 then -1 else 1
			put({ n = "Drain", s = "Block", w = 0.3, h = 1.8, d = 2.4, c = "#101513", m = "Metal" }, side * (Sewer.HALF - 0.05), 0.9, -7)
			for k = -1, 1 do
				put({ n = "Bar", s = "Block", w = 0.35, h = 1.8, d = 0.16, c = "#3b4246", m = "Metal" }, side * (Sewer.HALF - 0.1), 0.9, -7 + k * 0.7)
			end
			-- Slime spilling out of it: in most, a sickly green glow.
			local glows = hash(seed, 5) < 0.65
			put({ n = "Slime", s = "Block", w = Sewer.HALF - Sewer.CHANNEL - 0.6, h = 0.06, d = 1.4, c = if glows then "#2f6b3f" else "#2a4029", m = "SmoothPlastic", t = 0.12 }, side * (Sewer.CHANNEL + (Sewer.HALF - Sewer.CHANNEL) / 2), 0.03, -7)
			if glows then
				put({ n = "Ooze", s = "Block", w = 0.08, h = 1.1, d = 0.8, c = "#4fe08a", m = "Neon", t = 0.35, lamp = { colour = "#59f59a", range = 13, brightness = 1.1 } }, side * (Sewer.HALF - 0.2), 0.55, -7)
			end
		end
		return out
	end
	-- A chamber in the middle, a half tunnel out to each opening.
	local W = Sewer.HALF + 0.5
	local put = frame(out, cu, cv, 0)
	-- (A hair under the walkways that come in, so their ends don't flicker on it.)
	put({ n = "Floor", s = "Block", w = W * 2, h = 2.4, d = W * 2, c = look.walk, m = look.walkM, solid = true }, 0, -1.22, 0)
	put({ n = "Ceiling", s = "Block", w = W * 2 + 1, h = 1, d = W * 2 + 1, c = shade(look.wall, 0.9), m = look.wallM, solid = true, wall = true }, 0, Sewer.CROWN + 0.5, 0)
	-- The water drops through an iron grate into a sump in the middle.
	put({ n = "Sump", s = "Cylinder", w = 0.2, h = 4.6, d = 4.6, rz = HALF_PI, c = "#0d1311", m = "Slate" }, 0, 0.02, 0)
	for k = -2, 2 do
		put({ n = "Grate", s = "Block", w = 0.3, h = 0.16, d = 4.2 - math.abs(k) * 0.9, c = "#3b4246", m = "Metal" }, k * 0.8, 0.12, 0)
	end
	put({ n = "Grate", s = "Block", w = 4.2, h = 0.16, d = 0.3, c = "#3b4246", m = "Metal" }, 0, 0.14, 0)
	-- Brick piers in the corners.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local round = look.wallM == "Slate" -- (the Cisterns' stand on round columns)
		local tall = Sewer.CROWN + 2.4
		put({ n = "Pier", s = if round then "Cylinder" else "Block", w = if round then tall else 1.4, h = if round then 1.9 else tall, d = if round then 1.9 else 1.4, rz = if round then HALF_PI else nil, c = look.rib, m = look.wallM, solid = true, wall = true }, c[1] * (W - 0.4), (Sewer.CROWN - 2.4) / 2, c[2] * (W - 0.4))
	end
	-- Two brick ribs crossing under the ceiling from pier to pier, a stone boss where they meet.
	local span = (W - 1.0) * math.sqrt(2)
	for k, turn in { math.pi / 4, -math.pi / 4 } do
		-- (One a hair under the other: no shared faces at the crossing.)
		sculpt(put, "Rib", "archring", 0, Sewer.SPRING + 3.44 - k * 0.06, 0, span * 2, 6.9, 1.2, shade(look.rib, 1.35), look.wallM, turn)
	end
	put({ n = "Boss", s = "Cylinder", w = 1.1, h = 2.2, d = 2.2, rz = HALF_PI, c = look.rib, m = look.wallM }, 0, Sewer.CROWN - 0.55, 0)
	put({ n = "SumpRim", s = "Cylinder", w = 0.16, h = 5.7, d = 5.7, rz = HALF_PI, c = look.kerb, m = "Concrete" }, 0, 0.0, 0)
	lamp(put, look, 0, 7.6, 0, hash(seed, 2) < 0.4, true)
	-- Some sumps glow green from below.
	if hash(seed, 6) < 0.45 then
		put({ n = "SumpGlow", s = "Cylinder", w = 0.04, h = 3.8, d = 3.8, rz = HALF_PI, c = "#3fd07e", m = "Neon", t = 0.45, lamp = { colour = "#59f59a", range = 14, brightness = 0.9 } }, 0, 0.14, 0)
	end
	-- Now and then something the city lost down its drains, in a corner by a pier: a traffic
	-- cone, a hubcap, or a gnawed bone and a wedge of cheese (Joe's).
	if hash(seed, 41) < 0.45 then
		local ca, cl = if hash(seed, 42) < 0.5 then -1 else 1, if hash(seed, 43) < 0.5 then -1 else 1
		local cp = frame(out, cu + ca * (W - 2.8), cv + cl * (W - 2.8), hash(seed, 44) * 6.28)
		local kind = math.floor(hash(seed, 45) * 5)
		if kind == 0 then
			stand(cp, "Cone", "cone", 0, 0, 0, 1.15, "#e8682c", "SmoothPlastic")
			stand(cp, "ConeBand", "coneband", 0, 0, 0, 1.15, "#f2f2f2", "SmoothPlastic")
		elseif kind == 1 then
			cp({ n = "Hubcap", s = "Cylinder", w = 0.15, h = 1.7, d = 1.7, rz = HALF_PI + 0.12, c = "#b8bec4", m = "Metal" }, 0, 0.12, 0)
			cp({ n = "Hub", s = "Cylinder", w = 0.12, h = 0.6, d = 0.6, rz = HALF_PI + 0.12, c = "#7d858c", m = "Metal" }, 0.02, 0.22, 0)
			stand(cp, "Tyre", "tyre", -0.5, 0, 0.9, 0.95, "#1d1d1e", "Rubber")
		elseif kind == 2 then
			-- Two dented oil drums, one on its side.
			stand(cp, "Barrel", "drum", -0.2, 0, -0.3, 1.1, "#3f6152", "Metal")
			sculpt(cp, "Barrel", "drum", 0.3, 1.1, 2.0, 2.2, 3.2, 2.2, "#7d4638", "Metal", 0.3, HALF_PI)
		elseif kind == 3 then
			-- Nailed crates off some long-gone boat, and a tyre.
			for k, q in { { 0, 0.95, 0, 2.2, 1.9, 0.3 }, { 0.15, 2.5, 0.1, 1.5, 1.2, -0.25 } } do
				cp({ n = "Crate", s = "Block", w = q[4], h = q[5], d = q[4], ry = q[6], c = if k == 1 then "#7a5a3a" else "#6d4f33", m = "WoodPlanks" }, q[1], q[2], q[3])
				for _, e in if k == 1 then { -1, 1 } else {} do
					cp({ n = "CrateBand", s = "Block", w = q[4] + 0.16, h = 0.3, d = q[4] + 0.16, ry = q[6], c = "#4c3722", m = "Wood" }, q[1], q[2] + e * (q[5] / 2 - 0.22), q[3])
				end
			end
			stand(cp, "Tyre", "tyre", 0.2, 0, 2.5, 0.85, "#1d1d1e", "Rubber")
		else
			bonePiece(cp, "femur", "Bone", 0, 0.28, 0, 1, 1.5, 1.5, "#d8d0b8", 1)
			cp({ n = "Cheese", s = "Wedge", w = 1.1, h = 0.65, d = 1.4, ry = 0.8, c = "#f2c94c", m = "SmoothPlastic" }, 0.4, 0.33, 1.2)
		end
	end
	-- Litter and puddles on the chamber's floor, drips over the sump.
	grime(put, look, W * 2 - 2, seed + 17, 1, false)
	put({ n = "Drips", s = "Block", w = 6, h = 0.2, d = 6, c = "#000000", t = 1, fx = "drip" }, 0, Sewer.CROWN - 0.6, 0)
	for _, d in DIRS do
		-- Side faces in the chamber's frame: city direction (-di, -dj) => (a, l) = (-di, -dj) at turn 0.
		local da, dl = -d[1], -d[2]
		local turn = if da ~= 0 then HALF_PI else 0
		-- A frame whose l axis points out of this face: turn 0 (l = +v) or HALF_PI (l = +u).
		local sign = if da ~= 0 then da else dl
		local fput = frame(out, cu + da * (W + (Sewer.CELL / 2 - W) / 2), cv + dl * (W + (Sewer.CELL / 2 - W) / 2), turn)
		if opens[`{d[1]},{d[2]}`] then
			tunnel(fput, look, Sewer.CELL / 2 - W, seed + d[1] * 3 + d[2] * 5, pipes, -sign)
			local face = frame(out, cu + da * W, cv + dl * W, turn)
			spandrels(face, look, sign * -0.5)
		elseif Sewer.SEALED[1] == i and Sewer.SEALED[2] == j and Sewer.SEALED[3] == d[1] and Sewer.SEALED[4] == d[2] then
			local wput = frame(out, cu + da * (W + 0.5), cv + dl * (W + 0.5), turn)
			ossuaryGate(wput, look, -sign)
		elseif Sewer.VENT[1] == i and Sewer.VENT[2] == j and Sewer.VENT[3] == d[1] and Sewer.VENT[4] == d[2] then
			local wput = frame(out, cu + da * (W + 0.5), cv + dl * (W + 0.5), turn)
			ventWall(wput, look, -sign)
		else
			local wput = frame(out, cu + da * (W + 0.5), cv + dl * (W + 0.5), turn)
			wput({ n = "EndWall", s = "Block", w = W * 2, h = Sewer.CROWN + 3.4, d = 1, c = look.wall, m = look.wallM, solid = true, wall = true }, 0, (Sewer.CROWN + 1 - 2.4) / 2, 0)
			wput({ n = "Damp", s = "Block", w = W * 2 - 2.8, h = look.band.h, d = 0.1, c = look.band.c, m = look.wallM }, 0, look.band.y, -sign * 0.535)
			if Sewer.zone(i, j) == "brick" and hash(seed + d[1] * 3 + d[2] * 5, 40) < 0.18 then
				-- A brass plate from when the tunnels were built.
				wput({ n = "Plate", s = "Block", w = 4.2, h = 1.5, d = 0.12, c = "#a27b3a", m = "Metal", text = "VELORA WATER WORKS 1911", textFace = if sign > 0 then "Front" else "Back", tc = "#3a2a10" }, 0, 5.2, -sign * 0.56)
				for _, e in { -1.9, 1.9 } do
					wput({ n = "Rivet", s = "Ball", w = 0.2, h = 0.2, d = 0.2, c = "#6e5224", m = "Metal" }, e, 5.2, -sign * 0.64)
				end
			end
		end
	end
	-- Dead ends that hold nothing get a junk pile and a rat hole.
	local maze = Sewer.maze()
	local special = (i == 0 and j == 0) or (i == Sewer.SEALED[1] and j == Sewer.SEALED[2])
	for _, c in maze.valves do
		special = special or (c[1] == i and c[2] == j)
	end
	for _, c in maze.ladders do
		special = special or (c[1] == i and c[2] == j)
	end
	local n = 0
	for _, o in opens do
		if o then
			n += 1
		end
	end
	-- Gus's log by each valve (to the right of the wheel), in the order the hunt finds them.
	for k, c in maze.valves do
		if c[1] == i and c[2] == j then
			local ou, ov = deadEnd(i, j)
			local back = frame(out, cu - ou * (W - 2.6), cv - ov * (W - 2.6), math.atan2(ou, ov))
			page(back, 3.9, 6, -2.52, LOG[k] or LOG[#LOG])
		end
	end
	-- Where you climb down: a MISSING poster for Gus, and his hard hat, lunchbox and lantern.
	if i == 0 and j == 0 then
		for _, d in DIRS do
			if not opens[`{d[1]},{d[2]}`] and not (d[1] == -1 and d[2] == 0) then
				local da, dl = -d[1], -d[2]
				local turn = math.atan2(da, dl)
				local wall = frame(out, cu + da * (W - 2.6), cv + dl * (W - 2.6), turn + math.pi)
				page(wall, -2.6, 4.4, -2.52, "MISSING: GUS, the sewer keeper. Last seen feeding a rat. Don't go down there.", 3, 2.4, "#efe6cf")
				wall({ n = "HardHat", s = "Ball", w = 1.3, h = 1.3, d = 1.3, c = "#f2b632", m = "SmoothPlastic" }, 2.4, 0.25, 0.4)
				wall({ n = "Brim", s = "Cylinder", w = 0.1, h = 1.8, d = 1.8, rz = HALF_PI, c = "#e0a422", m = "SmoothPlastic" }, 2.4, 0.3, 0.4)
				wall({ n = "Lunchbox", s = "Block", w = 1.4, h = 0.9, d = 0.8, ry = 0.3, c = "#2e6aa8", m = "Metal" }, 3.8, 0.45, -0.6)
				wall({ n = "Handle", s = "Block", w = 0.8, h = 0.12, d = 0.12, ry = 0.3, c = "#1b1b1b", m = "Metal" }, 3.8, 1.0, -0.6)
				wall({ n = "Crust", s = "Wedge", w = 0.6, h = 0.25, d = 0.9, ry = 1.1, c = "#d9a35b", m = "SmoothPlastic" }, 3.1, 0.12, 0.5)
				break
			end
		end
	end
	if n == 1 and not special then
		local ou, ov = deadEnd(i, j)
		local back = frame(out, cu - ou * (W - 2.6), cv - ov * (W - 2.6), math.atan2(ou, ov))
		-- Things the city lost down its drains: a traffic cone, a hubcap, a gnawed bone, cheese.
		stand(back, "Cone", "cone", -0.9, 0, 1.6, 1.15, "#e8682c", "SmoothPlastic")
		stand(back, "ConeBand", "coneband", -0.9, 0, 1.6, 1.15, "#f2f2f2", "SmoothPlastic")
		back({ n = "Hubcap", s = "Cylinder", w = 0.15, h = 1.7, d = 1.7, rz = 0.1, ry = 0.5, c = "#b8bec4", m = "Metal" }, 1.6, 0.1, 1.6)
		bonePiece(back, "femur", "Bone", 0.6, 0.3, 2.6, 2.6 / 2.5, 1.5, 1.5, "#d8d0b8", 1, 0.7)
		back({ n = "Cheese", s = "Wedge", w = 1.2, h = 0.7, d = 1.5, ry = -0.6, c = "#f2c94c", m = "SmoothPlastic" }, -2.3, 0.35, 2.4)
		-- Two dented oil drums, one on its side; nailed crates; a tyre leant on them.
		stand(back, "Barrel", "drum", -4.2, 0, -0.6, 1.2, "#3f6152", "Metal")
		sculpt(back, "Barrel", "drum", -2.9, 1.18, 1.3, 2.4, 3.5, 2.36, "#7d4638", "Metal", 0.5, HALF_PI)
		for k, q in { { 3.0, 1.1, -0.4, 2.5, 2.2, 0.3 }, { 3.3, 2.95, -0.2, 1.8, 1.5, -0.2 } } do
			back({ n = "Crate", s = "Block", w = q[4], h = q[5], d = q[4], ry = q[6], c = if k == 1 then "#7a5a3a" else "#6d4f33", m = "WoodPlanks" }, q[1], q[2], q[3])
			for _, e in { -1, 1 } do
				back({ n = "CrateBand", s = "Block", w = q[4] + 0.16, h = 0.34, d = q[4] + 0.16, ry = q[6], c = "#4c3722", m = "Wood" }, q[1], q[2] + e * (q[5] / 2 - 0.24), q[3])
			end
		end
		stand(back, "Tyre", "tyre", 0.9, 0, -0.7, 0.95, "#1d1d1e", "Rubber")
		stand(back, "Tyre", "tyre", 1.1, 0.72, -0.6, 0.95, "#242425", "Rubber", 0.8)
		-- Bricks clawed out round the hole Joe's family comes and goes by.
		stand(back, "Rubble", "rubbleA", -1.3, 0, -1.5, 0.6, shade(look.wall, 1.25), look.wallM, 0.9)
		back({ n = "RatHole", s = "Egg", w = 2.2, h = 1.6, d = 0.3, c = "#050707", m = "SmoothPlastic" }, 0.4, 0.8, -2.5)
		for _, e in { -0.35, 0.35 } do
			back({ n = "Eyes", s = "Ball", w = 0.18, h = 0.18, d = 0.18, c = "#ff3b30", m = "Neon" }, 0.4 + e, 0.9, -2.36)
		end
	end
	return out
end

-- The cells within `reach` studs of world (x, z), as { i, j } (the heart's left out).
function Sewer.cellsNear(x: number, z: number, reach: number): { { number } }
	local fi, fj = Sewer.toCell(x, z)
	local r = math.ceil(reach / Sewer.CELL) + 1
	local out = {}
	for i = math.max(0, math.floor(fi) - r), math.min(Sewer.N - 1, math.ceil(fi) + r) do
		for j = math.max(0, math.floor(fj) - r), math.min(Sewer.N - 1, math.ceil(fj) + r) do
			if not inHeart(i, j) and ((i - fi) ^ 2 + (j - fj) ^ 2) * Sewer.CELL * Sewer.CELL <= reach * reach then
				table.insert(out, { i, j })
			end
		end
	end
	return out
end

-- The dark rock round everything: a box round the maze and arena, so no light or sky ever gets in
-- and nothing past a wall shows through a gap. Its lid casts the sun's shadow.
function Sewer.shell(): { Piece }
	local out: { Piece } = {}
	local mu, mv = Sewer.cellCity((Sewer.N - 1) / 2, (Sewer.N - 1) / 2)
	local half = Sewer.CELL * Sewer.N / 2 + 26
	-- (The box in the city, grown round the Keeper's Pipes past the maze's south corner, with
	-- room to spare: shared/GusPipes.BOX, its frame's a along -u and l along -v.)
	local u0, u1, v0, v1 = mu - half, mu + half, mv - half, mv + half
	local G = shared("GusPipes")
	local B = G.BOX
	u0 = math.min(u0, G.CU - B.a1 - 8)
	u1 = math.max(u1, G.CU - B.a0 + 8)
	v0 = math.min(v0, G.CV - B.l1 - 8)
	v1 = math.max(v1, G.CV - B.l0 + 8)
	local cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
	local hu, hv = (u1 - u0) / 2, (v1 - v0) / 2
	local top = Metro.Y - 6
	local bottom = Sewer.ARENA_Y - 6
	local put = frame(out, cu, cv, 0, 0)
	local rock = "#0c100f"
	put({ n = "Rock", s = "Block", w = hu * 2, h = 4, d = hv * 2, c = rock, m = "Slate", solid = true, shadow = true }, 0, top - 2, 0)
	put({ n = "Rock", s = "Block", w = hu * 2, h = 4, d = hv * 2, c = rock, m = "Slate", solid = true }, 0, bottom - 2, 0)
	for _, s in { -1, 1 } do
		put({ n = "Rock", s = "Block", w = 4, h = top - bottom, d = hv * 2, c = rock, m = "Slate", solid = true, shadow = true }, s * hu, (top + bottom) / 2, 0)
		put({ n = "Rock", s = "Block", w = hu * 2, h = top - bottom, d = 4, c = rock, m = "Slate", solid = true, shadow = true }, 0, (top + bottom) / 2, s * hv)
	end
	return out
end

-- Gus's eight lost pages: each on a closed side wall of a tunnel cell that holds nothing else
-- (not the way in, the sealed arch, a valve, a ladder or the heart's door), picked spread out
-- round the maze, pinned like the valves' pages under the brass plates' height. Each: its cell,
-- its middle (the spot you take it from), the page's own piece (x, y, z, ry, w, h; its words on
-- its Back face) and the pin's.
export type LogPage = { i: number, j: number, x: number, y: number, z: number, page: Piece, pin: Piece, text: string }
local PAGES: { LogPage }? = nil
function Sewer.logPages(): { LogPage }
	if PAGES then
		return PAGES
	end
	local maze = Sewer.maze()
	local function used(i: number, j: number): boolean
		if (i == 0 and j == 0) or (i == Sewer.SEALED[1] and j == Sewer.SEALED[2]) or (i == 5 and j == 3) then
			return true
		end
		for _, list in { maze.valves, maze.ladders } do
			for _, c in list do
				if math.abs(c[1] - i) + math.abs(c[2] - j) <= 1 then
					return true
				end
			end
		end
		return false
	end
	local cells = {}
	for i = 0, Sewer.N - 1 do
		for j = 0, Sewer.N - 1 do
			if inHeart(i, j) or used(i, j) then
				continue
			end
			-- (A closed side with a flat end wall to pin it to: the first, in DIRS' order. A straight
			-- tunnel's sides are its arch.)
			local walls = nil
			for _, d in DIRS do
				if not Sewer.isOpen(i, j, d[1], d[2]) and not inHeart(i + d[1], j + d[2]) then
					walls = walls or Sewer.cell(i, j)
					local u, v = Sewer.cellCity(i, j)
					local wx, wz = world(u - d[1] * (Sewer.HALF + 1.2), v - d[2] * (Sewer.HALF + 1.2))
					local flat = false
					for _, q in walls do
						if q.n == "EndWall" and (q.x - wx) ^ 2 + (q.z - wz) ^ 2 < 1.5 ^ 2 then
							flat = true
							break
						end
					end
					if flat then
						table.insert(cells, { i, j, d })
						break
					end
				end
			end
		end
	end
	-- Spread out: each next the cell farthest from the way in and the ones picked.
	local picked = {}
	local taken = { { 0, 0 } }
	while #picked < #Sewer.LOST and #cells > 0 do
		local best, bestD = 1, -1
		for k, e in cells do
			local d = math.huge
			for _, t in taken do
				d = math.min(d, (e[1] - t[1]) ^ 2 + (e[2] - t[2]) ^ 2)
			end
			if d > bestD then
				best, bestD = k, d
			end
		end
		local e = table.remove(cells, best)
		table.insert(picked, e)
		table.insert(taken, e)
	end
	local W = Sewer.HALF + 0.5
	local out = {}
	for k, c in picked do
		local i, j, d = c[1], c[2], c[3]
		local cu, cv = Sewer.cellCity(i, j)
		-- (grid +i is city -u, +j is city -v: the wall's side in the city, and "into the cell" the other way.)
		local wu, wv = -d[1], -d[2]
		local pieces = {}
		local wall = frame(pieces, cu + wu * (W - 2.6), cv + wv * (W - 2.6), math.atan2(-wu, -wv))
		page(wall, 0, 3.1, -2.52, Sewer.LOST[k], 2.8, 2.1, "#efe2c0")
		local mid = cellPoint(i, j)
		table.insert(out, { i = i, j = j, x = mid.x, y = mid.y, z = mid.z, page = pieces[1], pin = pieces[2], text = Sewer.LOST[k] })
	end
	PAGES = out
	return out
end

return Sewer
