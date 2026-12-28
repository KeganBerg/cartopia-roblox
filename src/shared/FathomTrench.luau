--!strict
-- The Trench (shared/Fathom): a maze of black rock under the sea floor, every player's their own.
-- Nothing's lit but the bubbles; sounding the horn (DRIFT) sends a ring of sound out that shows the
-- walls for a moment, and costs a little air. A tick quickens nearer the brass gear.
-- client/FathomTrench runs it. Town frame (a east, b south, y over the roads); plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local F = shared("FathomKit")
local Kit = shared("IslandKit")

local Trench = {}

type Out = { { [string]: any } }
local PI = math.pi
local box, rod, post, hash = Kit.box, Kit.rod, Kit.post, Kit.hash

-- ---- The maze -----------------------------------------------------------------------------------

Trench.N = 7 -- cells a side
Trench.CELL = 44 -- studs a cell
Trench.WALL = 7 -- how thick a wall is
Trench.HIGH = 22
Trench.A0, Trench.B0 = -460, 20 -- its north-west corner
local N, CELL = Trench.N, Trench.CELL
-- (Several floors deep, so two friends' own mazes seldom share a room.)
function Trench.floor(userId: number): number
	return -170 - (userId % 5) * 42
end

local STEP = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } } -- north, east, south, west
Trench.STEP = STEP
local function id(i: number, j: number): number
	return j * N + i + 1
end
function Trench.at(cell: number): (number, number)
	local i, j = (cell - 1) % N, math.floor((cell - 1) / N)
	return Trench.A0 + (i + 0.5) * CELL, Trench.B0 + (j + 0.5) * CELL
end
function Trench.cell(a: number, b: number): number?
	local i, j = math.floor((a - Trench.A0) / CELL), math.floor((b - Trench.B0) / CELL)
	return if i >= 0 and i < N and j >= 0 and j < N then id(i, j) else nil
end
-- The cell next to `cell` that way (1 to 4), if there is one.
local function beside(cell: number, way: number): number?
	local i, j = (cell - 1) % N + STEP[way][1], math.floor((cell - 1) / N) + STEP[way][2]
	return if i >= 0 and i < N and j >= 0 and j < N then id(i, j) else nil
end
Trench.beside = beside

export type Maze = {
	open: { { boolean } }, -- [cell][way]
	start: number,
	gear: number,
	air: { number }, -- two cells with bubbles
	far: { number }, -- each cell's steps from the gear
	way: { number }, -- the cells from the start to the gear
}
local function steps(open: { { boolean } }, from: number): { number }
	local far = table.create(N * N, -1)
	far[from] = 0
	local queue, k = { from }, 1
	while queue[k] do
		local c = queue[k]
		k += 1
		for w = 1, 4 do
			local n = beside(c, w)
			if n and open[c][w] and far[n] < 0 then
				far[n] = far[c] + 1
				table.insert(queue, n)
			end
		end
	end
	return far
end
Trench.LEAST, Trench.MOST = 13, 24 -- cells from the start to the gear
local function dig(seed: number): Maze
	local count = 0
	local function pick(n: number): number
		count += 1
		return 1 + math.floor(hash(seed, count) * n) % n
	end
	local open = {}
	for c = 1, N * N do
		open[c] = { false, false, false, false }
	end
	local function join(c: number, w: number)
		local n = beside(c, w) :: number
		open[c][w] = true
		open[n][(w + 1) % 4 + 1] = true
	end
	-- (In from the north-east corner, where the way down lands.)
	local start = id(N - 1, 0)
	local seen = { [start] = true }
	local stack = { start }
	while #stack > 0 do
		local c = stack[#stack]
		local ways = {}
		for w = 1, 4 do
			local n = beside(c, w)
			if n and not seen[n] then
				table.insert(ways, w)
			end
		end
		if #ways == 0 then
			table.remove(stack)
		else
			local w = ways[pick(#ways)]
			local n = beside(c, w) :: number
			join(c, w)
			seen[n] = true
			table.insert(stack, n)
		end
	end
	-- (A few ways round, so a wrong turn isn't always all the way back.)
	for _ = 1, 5 do
		local c = pick(N * N)
		local w = pick(4)
		if beside(c, w) then
			join(c, w)
		end
	end
	-- The gear: as deep in as it goes, to the MOST.
	local from = steps(open, start)
	local gear, best = start, -1
	for c = 1, N * N do
		if from[c] <= Trench.MOST and from[c] > best then
			gear, best = c, from[c]
		end
	end
	local far = steps(open, gear)
	local way = { start }
	while way[#way] ~= gear do
		local c = way[#way]
		for w = 1, 4 do
			local n = beside(c, w)
			if n and open[c][w] and far[n] == far[c] - 1 then
				table.insert(way, n)
				break
			end
		end
	end
	return { open = open, start = start, gear = gear, air = { way[math.floor(#way * 0.36) + 1], way[math.floor(#way * 0.7) + 1] }, far = far, way = way }
end
local kept: { [number]: Maze } = setmetatable({}, { __mode = "v" }) :: any
function Trench.maze(userId: number): Maze
	local had = kept[userId]
	if had then
		return had
	end
	local seed = userId % 99991
	local m = dig(seed)
	for try = 1, 40 do
		if #m.way > Trench.LEAST then
			break
		end
		m = dig(seed + try * 101)
	end
	kept[userId] = m
	return m
end
-- Which way to face in a cell: down its first open way (a car's yaw).
function Trench.facing(m: Maze, cell: number): number
	local best, way = math.huge, 3
	for w = 1, 4 do
		local n = beside(cell, w)
		if n and m.open[cell][w] and m.far[n] < best then
			best, way = m.far[n], w
		end
	end
	return math.atan2(-STEP[way][1], -STEP[way][2])
end
-- Where the gear's picked up (a, b), for the server.
function Trench.gearAt(userId: number): (number, number)
	return Trench.at(Trench.maze(userId).gear)
end

-- ---- Sound --------------------------------------------------------------------------------------

Trench.COST = 4 -- seconds of air a sounding of the horn takes
Trench.WAIT = 1.4 -- seconds between two
Trench.SOUND = 150 -- how fast the ring goes out, studs a second
Trench.REACH = 135 -- and how far
Trench.SHOW = 3 -- seconds what it's touched stays lit
-- How bright (0 to 1) something `d` from where the horn went, `t` seconds after, is.
function Trench.bright(d: number, t: number): number
	local since = t - d / Trench.SOUND
	if since < 0 or since > Trench.SHOW or d > Trench.REACH then
		return 0
	end
	return math.min(1, (Trench.SHOW - since) / 1.6) * (1 - 0.45 * d / Trench.REACH)
end
-- The tick, `n` steps from the gear: seconds between, how loud, its pitch.
function Trench.tick(n: number): (number, number, number)
	local k = math.clamp(1 - n / 14, 0, 1)
	return 1.7 - 1.25 * k, 0.05 + 0.28 * k, 0.8 + 0.35 * k
end

-- ---- What it's built from -----------------------------------------------------------------------

local DARKS = { "#33474f", "#3a5058", "#2f434b", "#40565f" }
Trench.LINE = "#5ff0dc"
-- Every wall: its middle (a, b), how long, whether it runs along b.
export type Wall = { a: number, b: number, long: number, turned: boolean }
function Trench.walls(m: Maze): { Wall }
	local out = {}
	for c = 1, N * N do
		local a, b = Trench.at(c)
		for w = 1, 4 do
			local n = beside(c, w)
			-- (Between two cells, from the one with the lower number.)
			if not m.open[c][w] and (not n or n > c) then
				table.insert(out, { a = a + STEP[w][1] * CELL / 2, b = b + STEP[w][2] * CELL / 2, long = CELL + Trench.WALL, turned = STEP[w][1] ~= 0 })
			end
		end
	end
	return out
end
-- One wall at its own middle, along u: rock, ledges, and the lines the horn lights (tag "line").
function Trench.wall(i: number): Out
	local out: Out = {}
	local L, T, H = CELL + Trench.WALL, Trench.WALL, Trench.HIGH
	-- (Neighbours a hair apart in size where they meet at a corner, or their faces would flicker.)
	local e = (i % 5) * 0.06
	box(out, "TrenchWall", "Block", 0, H / 2, 0, L - e, H + e, T - e, DARKS[i % 4 + 1], "Slate", { lod = "both", solid = true })
	for k = 0, 5 do
		local u = (hash(i, k) - 0.5) * (L - 14)
		local s = if hash(i, k + 5) < 0.5 then -1 else 1
		local p = box(out, "TrenchLedge", "Block", u, 1.5 + 3.3 * k + 2 * hash(i, k + 9), s * T / 2, 7 + 5 * hash(i, k + 12), 3.4, 1.8 + hash(i, k + 14), DARKS[(i + k) % 4 + 1], "Slate", { lod = "both" })
		p.rz = (hash(i, k + 17) - 0.5) * 0.5
	end
	for _, y in { 0.5, 8.6 } do
		box(out, "TrenchLine", "Block", 0, y, 0, L + 0.1, 0.4, T + 0.24, Trench.LINE, "Neon", { lod = "both", t = 0, tag = "line" })
	end
	-- (And a seam of crystal zigzagging up each face.)
	for s = -1, 1, 2 do
		local at = { (hash(i, 30 + s) - 0.5) * (L - 20), 0.8, s * (T / 2 + 0.06) }
		for k = 1, 4 do
			local to = { at[1] + (hash(i * 3 + s, k + 40) - 0.5) * 9, at[2] + 2.6 + 3.4 * hash(i * 5 + s, k + 50), at[3] }
			rod(out, "TrenchSeam", at, to, 0.34 - k * 0.05, "#a58bff", "Neon", { lod = "both", t = 0, tag = "line" })
			at = to
		end
	end
	return out
end
-- What lies in a dead end: the bones of something long, or a chimney of tubes and boulders.
function Trench.end_(i: number): Out
	local out: Out = {}
	if i % 2 == 0 then
		for k = 0, 5 do
			local r = 5 - math.abs(k - 2) * 0.8
			for s = -1, 1, 2 do
				rod(out, "Rib", { 0, r * 1.5, k * 3 - 7 }, { s * r, r, k * 3 - 7.6 }, 0.6, "#c9c7b4", "Slate", { lod = "both" })
				rod(out, "Rib", { s * r, r, k * 3 - 7.6 }, { s * r * 0.9, 0, k * 3 - 8.4 }, 0.5, "#c9c7b4", "Slate", { lod = "both" })
			end
		end
		rod(out, "Spine", { 0, 7, -8.6 }, { 0, 7.4, 9 }, 0.9, "#c9c7b4", "Slate", { lod = "both" })
		box(out, "Skull", "Egg", 0, 2.4, -13, 5.4, 4.4, 7, "#d5d2c0", "Slate", { lod = "both" })
		for s = -1, 1, 2 do
			box(out, "SkullEye", "Ball", s * 1.8, 3.2, -14.8, 1.5, 1.5, 1.5, "#0c1518", "SmoothPlastic", { lod = "near" })
		end
	else
		F.tubes(out, -3, 0, 2, 1800 + i, 2.4)
		F.tubes(out, 4, 0, -3, 1810 + i, 1.7)
		F.rock(out, 5, 0, 5, 1820 + i, 6, false)
		box(out, "DeepGlow", "Egg", -3, 0.3, 2, 5, 0.8, 5, "#7a4bd0", "Neon", { lod = "near", light = { range = 16, brightness = 0.7, colour = "#9b6bff" } })
	end
	return out
end
-- Where they come down: a lamp and a sign by the wall, clear of the way.
function Trench.landing(): Out
	local out: Out = {}
	F.vent(out, 0, 0, 0)
	F.lantern(out, 12, 0, -12, 0, true)
	return out
end
function Trench.gearStand(): Out
	local out: Out = {}
	post(out, "GearStep", 0, 0, 0, 0.7, 11, "#33474e", "Slate", { lod = "both", solid = true })
	post(out, "GearPlinth", 0, 0.7, 0, 1.6, 6, "#45595f", "Slate", { lod = "both", solid = true })
	for i = 0, 5 do
		local an = i * PI / 3
		rod(out, "GearClaw", { math.sin(an) * 2.6, 2.2, math.cos(an) * 2.6 }, { math.sin(an) * 3.6, 5, math.cos(an) * 3.6 }, 0.4, F.VERDIGRIS, "Metal", { lod = "near" })
	end
	return out
end
-- The dead ends with nothing else in them.
function Trench.ends(m: Maze): { { cell: number, way: number } }
	local out = {}
	for c = 1, N * N do
		local n, way = 0, 1
		for w = 1, 4 do
			if m.open[c][w] then
				n += 1
				way = w
			end
		end
		if n == 1 and c ~= m.start and c ~= m.gear and not table.find(m.air, c) then
			table.insert(out, { cell = c, way = way })
		end
	end
	return out
end

return Trench
