--!strict
-- The Phantom of the Highway (Kegan's approved plan, 2026-12-18: "secrets galore", every secret's
-- prize unique and OP).
--
-- Highvale's old story: Danny Vale, the fastest driver the town ever had, raced every midnight on
-- the new highway to the city, until the night in 1987 he didn't come home. His pale car still
-- races anyone who flashes their lights at it at midnight.
--
-- The chain (shared/SideQuests "phantom"; a rumour in the Warp menu is the only hint, Places):
--   1. Drive the highway at night: a glowing car tears past you (client/Phantom) and vanishes.
--   2-4. Three roadside memorials to the drivers who raced it (Rosa in Highvale, Ray on the Farm
--        Loop's west side, Lucy on its south side), each a chapter of the story.
--   5. Danny's own memorial, on the highway by the city: come back at midnight.
--   6-8. At midnight his car waits by his memorial. Stop in the box beside it and flash your
--        lights: race it, three nights, three routes, each longer and harder (server/Phantom keeps
--        the clock; one win a night). Lose and you can flash again till dawn.
--   9. After the third win it leaves its car by Danny's memorial. The prize (Kegan's: the Highway
--      Phantom, the Spectre aura, 550,000 coins, 5,500 gems, the Ghost Racer title).
--
-- The Phantom drives each route as a perfect driver in a car of PACE[k] PI, boosting all the way
-- (Phantom.profile: the same top speed, pull and turning as shared/CarFeel gives a player's car),
-- so a quick car driven well beats it, and a slow one never will.
--
-- Plain arithmetic: shared/SideQuests, shared/QuestProps, server/Phantom, client/Phantom, the
-- tests and the preview tools share it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Metro = shared("Metro")
local Landscape = shared("Landscape")
local CarFeel = shared("CarFeel")
local CampQuests = shared("CampQuests")

local Phantom = {}

export type Piece = { [string]: any }
export type Point = { number } -- { x, y, z, dx, dz }: a checkpoint, as server/Trials sends them
export type Route = {
	id: number,
	name: string,
	blurb: string,
	pace: number, -- the Phantom's car, as a PI
	path: { { number } }, -- { x, z, y } every few studs, as driven (corners rounded)
	cps: { Point },
	length: number,
	-- The Phantom's run: distance and time at each path point.
	s: { number },
	t: { number },
	time: number,
}

Phantom.NAME = "The Phantom of the Highway"
Phantom.CAR = "hwyphantom" -- tools/rollcars (Funland's Midway Phantom owns "phantom")
Phantom.CAR_NAME = "Highway Phantom"
Phantom.DRIVER = "Danny Vale"
Phantom.COLOR = "#9fe8ff" -- its glow, rings and cards
Phantom.KEYS = { "phantom.r1", "phantom.r2", "phantom.r3" } -- a race won (server/SideQuests state)
Phantom.NIGHT_KEY = "phantom.night" -- the night of the last win (one a night)
Phantom.RADIUS = 34 -- how close (across the ground) a car must pass a checkpoint's middle
Phantom.BOX = 30 -- the start box's reach round its middle
Phantom.STOP = 10 -- slower than this (studs a second) in the box is stopped
Phantom.COUNT = 3 -- seconds from the flash to GO
Phantom.LOST = 45 -- seconds without the next checkpoint: the race is off
Phantom.JUMP = 400 -- studs in one look: a warp, not driving
Phantom.CHECK_EVERY = 280 -- the longest gap between checkpoints
-- The Phantom's car on each route, as a PI (driven perfectly, boosting). Harder each night.
Phantom.PACE = { 55, 66, 78 }

local HALF_PI = math.pi / 2

-- ---- The highway and the start ------------------------------------------------------------------

-- The highway runs from Highvale's outer corner (Metro.HIGHWAY_FROM) to the city (Metro.V0) along
-- the city's u = 0. The races start near its city end, heading for Highvale (-v).
Phantom.START_V = Metro.V0 - 150
Phantom.MEMORIAL_V = Phantom.START_V - 46 -- Danny's memorial, just ahead of the box
Phantom.LANE = 9 -- each lane's middle from the highway's middle (u)
Phantom.MID_V = (Metro.HIGHWAY_FROM + Metro.V0) / 2 -- where the first sighting counts

local function hw(v: number, u: number?): (number, number, number)
	local x, z = Metro.toWorld(u or 0, v)
	return x, Metro.highwayY(v), z
end
Phantom.hw = hw

-- The way along the highway toward Highvale (world), and across it to the driver's right.
local HX, HZ = (function()
	local x0, z0 = Metro.toWorld(0, 1000)
	local x1, z1 = Metro.toWorld(0, 999)
	return x1 - x0, z1 - z0
end)()
Phantom.AHEAD = { HX, HZ }

-- The start box's middle (the player's lane: u < 0 drives toward Highvale on the right, as the
-- traffic does), and where the Phantom waits beside it (the other lane).
function Phantom.box(): (number, number, number)
	return hw(Phantom.START_V, -Phantom.LANE)
end
function Phantom.waitAt(): (number, number, number)
	return hw(Phantom.START_V, Phantom.LANE)
end

-- Whether world (x, z) is in the start box.
function Phantom.inBox(x: number, z: number): boolean
	local bx, _, bz = Phantom.box()
	return (x - bx) ^ 2 + (z - bz) ^ 2 < Phantom.BOX * Phantom.BOX
end

-- Whether world (x, z) is on (or just by) the highway: where the Phantom shows itself at night.
function Phantom.nearHighway(x: number, z: number, margin: number?): boolean
	local u, v = Metro.toCity(x, z)
	local m = margin or 0
	return math.abs(u) <= Metro.HIGHWAY_HALF + m and v >= Metro.HIGHWAY_FROM - 40 - m and v <= Metro.V0 + m
end

-- ---- The routes ---------------------------------------------------------------------------------

local CY = Landscape.CITY_Y -- Highvale's streets' top
local LINES = Landscape.CITY_LINES -- Highvale's streets, inner (-5370) to outer (-6190)
local ROADS = Landscape.ROADS
local LOOP = ROADS[Landscape.FARM_ROAD]

-- A road's points (Landscape.ROADS[i]) as { x, z, y }, from point a to point b (either way).
local function road(i: number, a: number?, b: number?): { { number } }
	local r = ROADS[i]
	local from, to = a or 1, b or #r
	local out = {}
	local step = if to >= from then 1 else -1
	for k = from, to, step do
		local p = r[(k - 1) % #r + 1]
		table.insert(out, { p[1], p[2], p[3] })
	end
	return out
end

-- The Farm Loop's index nearest world (x, z).
local function loopAt(x: number, z: number): number
	local bi, bd = 1, math.huge
	for i, p in LOOP do
		local d = (p[1] - x) ^ 2 + (p[2] - z) ^ 2
		if d < bd then
			bi, bd = i, d
		end
	end
	return bi
end
local AVE_W = ROADS[21] -- Highvale's avenue up the Farm Loop's west side (to -z... +z)
local AVE_S = ROADS[22] -- and along its south side
local J_W = loopAt(AVE_W[#AVE_W][1], AVE_W[#AVE_W][2])
local J_S = loopAt(AVE_S[#AVE_S][1], AVE_S[#AVE_S][2])

-- The highway from the start to Highvale's outer corner: { x, z, y } every ~10 studs.
local function highway(): { { number } }
	local out = {}
	local from, to = Phantom.START_V, Metro.HIGHWAY_FROM
	local n = math.ceil((from - to) / 10)
	for k = 0, n do
		local v = from + (to - from) * k / n
		-- (Off the Phantom's own lane, where it waits, onto the middle within the first 120 studs.)
		local u = Phantom.LANE * math.max(0, 1 - (from - v) / 120)
		local x, y, z = hw(v, u)
		table.insert(out, { x, z, y })
	end
	local c = LINES[#LINES]
	table.insert(out, { c, c, CY })
	return out
end

-- Through Highvale's grid from its outer corner to its inner one, a street at a time (x first or
-- z first), each corner a right-angle turn.
local function staircase(xFirst: boolean): { { number } }
	local out = {}
	for k = #LINES, 1, -1 do
		local a, b = LINES[k], LINES[k - 1]
		if k == #LINES then
			table.insert(out, { a, a, CY })
		end
		if b then
			if xFirst then
				table.insert(out, { b, a, CY })
			else
				table.insert(out, { a, b, CY })
			end
			table.insert(out, { b, b, CY })
		end
	end
	return out
end

local function join(...: { { number } }): { { number } }
	local out = {}
	for _, list in { ... } do
		for _, p in list do
			local last = out[#out]
			if not last or (last[1] - p[1]) ^ 2 + (last[2] - p[2]) ^ 2 > 0.25 then
				table.insert(out, p)
			end
		end
	end
	return out
end

-- Fills a corner list in every `step` studs (y straight between).
local function dense(list: { { number } }, step: number): { { number } }
	local out = { list[1] }
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local n = math.max(1, math.ceil(len / step))
		for k = 1, n do
			local f = k / n
			table.insert(out, { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f })
		end
	end
	return out
end

Phantom.dense = dense

-- Rounds the corners the way a car takes them: each point the average of those within `w` either
-- side, twice (a square street corner becomes a bend of about 20 studs' radius). The ends stay.
local function smooth(pts: { { number } }, w: number): { { number } }
	local cur = pts
	for _ = 1, 2 do
		local nxt = {}
		for i = 1, #cur do
			local k = math.min(w, i - 1, #cur - i)
			local x, z, y = 0, 0, 0
			for j = i - k, i + k do
				x += cur[j][1]
				z += cur[j][2]
				y += cur[j][3]
			end
			local n = 2 * k + 1
			nxt[i] = { x / n, z / n, y / n }
		end
		cur = nxt
	end
	return cur
end

-- The checkpoints along a route's corner-list line: at each turn of more than 30 degrees (since
-- the last one), at most CHECK_EVERY apart, and the finish.
local function checkpoints(line: { { number } }): { Point }
	local out: { Point } = {}
	local since, turned = 0, 0
	local function dir(i: number): (number, number)
		local a, b = line[i], line[math.min(i + 1, #line)]
		if i >= #line then
			a, b = line[#line - 1], line[#line]
		end
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local l = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
		return dx / l, dz / l
	end
	for i = 2, #line do
		local a, b = line[i - 1], line[i]
		since += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local ax, az = dir(i - 1)
		local bx, bz = dir(i)
		turned += math.abs(math.atan2(ax * bz - az * bx, ax * bx + az * bz))
		local last = i == #line
		-- (A sharp turn: the checkpoint just past the corner, facing the new way.)
		if last or turned > math.rad(30) or since >= Phantom.CHECK_EVERY then
			if not last and since < 60 and #out > 0 then
				-- (Too close to the last: let it be.)
				continue
			end
			local dx, dz = dir(i)
			table.insert(out, { b[1], b[3], b[2], dx, dz })
			since, turned = 0, 0
		end
	end
	return out
end

Phantom.checkpoints = checkpoints

-- The fastest a car can take a bend of radius r (studs) without running wide: shared/CarFeel's
-- turning (radians a second at a speed) takes it round r at speed / turnRate(speed).
local function bendSpeed(r: number): number
	local lo, hi = 5, 260
	for _ = 1, 30 do
		local mid = (lo + hi) / 2
		if mid / CarFeel.turnRate(mid) <= r then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end
Phantom.bendSpeed = bendSpeed

-- How long a perfect driver takes round a path in a car of this PI, boosting all the way: the
-- bends' limits, then flat out between (pulling up as CarFeel pulls, braking ahead of the bends).
-- Returns the distance and time at each point, the total, and how fast each point's bend can be taken.
local BRAKE = 60 -- a little under CarFeel.BRAKE: a real driver's braking
Phantom.BRAKE = BRAKE
function Phantom.profile(path: { { number } }, pi: number): ({ number }, { number }, number, { number })
	local tune = CarFeel.tune(pi)
	local top, pull = tune.top * CarFeel.BOOST, tune.accel * CarFeel.BOOST_ACCEL
	local n = #path
	local s = { 0 }
	for i = 2, n do
		s[i] = s[i - 1] + math.sqrt((path[i][1] - path[i - 1][1]) ^ 2 + (path[i][2] - path[i - 1][2]) ^ 2)
	end
	-- The bends' limits: each point's radius from the points 3 either side.
	local lim = {}
	for i = 1, n do
		local a, b, c = path[math.max(1, i - 3)], path[i], path[math.min(n, i + 3)]
		local ab = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local bc = math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2)
		local ca = math.sqrt((a[1] - c[1]) ^ 2 + (a[2] - c[2]) ^ 2)
		local cross = math.abs((b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]))
		local r = if cross < 1e-6 then math.huge else ab * bc * ca / (2 * cross)
		lim[i] = math.min(top, bendSpeed(r) * 0.95)
	end
	-- Flat out from a standstill, pulling as CarFeel pulls...
	local v = { 0 }
	for i = 2, n do
		local ds = s[i] - s[i - 1]
		local u = v[i - 1]
		-- (v dv/ds = pull * room: in small steps.)
		local steps = math.max(1, math.ceil(ds / 2))
		for _ = 1, steps do
			local room = math.max(1 - (u / top) ^ 2, 0.08)
			u = math.min(top, math.sqrt(u * u + 2 * pull * room * ds / steps))
		end
		v[i] = math.min(u, lim[i])
	end
	-- ...braking ahead of the bends.
	for i = n - 1, 1, -1 do
		local ds = s[i + 1] - s[i]
		v[i] = math.min(v[i], math.sqrt(v[i + 1] ^ 2 + 2 * BRAKE * ds))
	end
	local t = { 0 }
	for i = 2, n do
		local avg = math.max(1, (v[i] + v[i - 1]) / 2)
		t[i] = t[i - 1] + (s[i] - s[i - 1]) / avg
	end
	return s, t, t[n], lim
end

local function route(id: number, name: string, blurb: string, line: { { number } }): Route
	local d = dense(line, 4)
	local path = smooth(d, 5)
	local s, t, time = Phantom.profile(path, Phantom.PACE[id])
	return {
		id = id,
		name = name,
		blurb = blurb,
		pace = Phantom.PACE[id],
		path = path,
		cps = checkpoints(dense(line, 10)),
		length = s[#s],
		s = s,
		t = t,
		time = time,
	}
end

-- Invented names.
Phantom.ROUTES = {
	-- 1. Down the highway, round Highvale's outer streets and out its avenue to the Farm Loop.
	route(1, "The Highvale Run", "Down the highway and round Highvale's edge to the Farm Loop.", join(highway(), {
		{ LINES[#LINES], LINES[1], CY },
		{ LINES[1], LINES[1], CY },
	}, road(21), road(Landscape.FARM_ROAD, J_W, J_W - 30))),
	-- 2. Zig-zag through Highvale's grid, then up the Farm Loop's west side.
	route(2, "The Staircase", "Zig-zag through Highvale's streets, then up the Farm Loop's west side.", join(highway(), staircase(false), road(21), road(Landscape.FARM_ROAD, J_W, J_W - 200))),
	-- 3. Zig-zag the other way, then the whole of the Farm Loop's south side.
	route(3, "The Last Ride", "Zig-zag Highvale the other way, then the Farm Loop's long south side.", join(highway(), staircase(true), road(22), road(Landscape.FARM_ROAD, J_S, J_S + 360))),
} :: { Route }

-- Where the Phantom is t seconds after GO on route k: x, y (the road's top), z, and the way it
-- faces (dx, dz). Past the finish it stays there.
function Phantom.at(k: number, t: number): (number, number, number, number, number)
	local r = Phantom.ROUTES[k]
	local n = #r.path
	local i
	if t <= 0 then
		i = 1
	elseif t >= r.time then
		i = n - 1
	else
		local lo, hi = 1, n
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if r.t[mid] <= t then
				lo = mid
			else
				hi = mid
			end
		end
		i = lo
	end
	local a, b = r.path[i], r.path[math.min(n, i + 1)]
	local f = 0
	if t >= r.time then
		f = 1
	elseif t > 0 and r.t[i + 1] and r.t[i + 1] > r.t[i] then
		f = (t - r.t[i]) / (r.t[i + 1] - r.t[i])
	end
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
	return a[1] + dx * f, a[3] + (b[3] - a[3]) * f, a[2] + dz * f, dx / l, dz / l
end

-- Which race a player's quest step is on (the quest's steps 6, 7, 8), or nil.
Phantom.RACE_STEP = 6
function Phantom.raceFor(step: number): number?
	local k = step - Phantom.RACE_STEP + 1
	return if k >= 1 and k <= 3 then k else nil
end

-- ---- The memorials ------------------------------------------------------------------------------

-- The three who raced it, and Danny. Invented names.
Phantom.MEMORIALS = {
	{ id = "rosa", name = "ROSA BELL", years = "1961 - 1979", line = "She raced the pale car\nthrough these streets", flowers = { "#e53935", "#fdd835", "#fafafa" } },
	{ id = "ray", name = "RAY OKORO", years = "1957 - 1983", line = "He chased it home\nand never caught it", flowers = { "#8e24aa", "#fafafa", "#ffb300" } },
	{ id = "lucy", name = "LUCY HART", years = "1964 - 1985", line = "She flashed her lights\nand it raced her", flowers = { "#f06292", "#fafafa", "#ef5350" } },
	{ id = "danny", name = "DANNY VALE", years = "1958 - 1987", line = "Fastest in Highvale\nStill racing", flowers = { "#fafafa", "#90caf9", "#fafafa" } },
}

export type Spot = { x: number, y: number, z: number, yaw: number }

-- Where each stands, its front (-v of its frame, the plaque's face) toward the road.
local function facing(x: number, z: number, tx: number, tz: number): number
	-- The yaw that turns the frame's -v toward (tx, tz) (QuestProps' frame: +v = (sin yaw, cos yaw)).
	return math.atan2(x - tx, z - tz)
end

-- Off a road's verge: the nearest clear spot (CampQuests.wild) `off` studs out from road point
-- (px, pz), on whichever side has one nearer, facing the road.
local function verge(px: number, pz: number, dx: number, dz: number, off: number): Spot
	local l = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
	local nx, nz = -dz / l, dx / l
	local best: any, bd = nil, math.huge
	for _, sd in { 1, -1 } do
		local ok, s = pcall(CampQuests.wild, px + nx * off * sd, pz + nz * off * sd, 4, 0)
		if ok then
			local d = (s.x - px) ^ 2 + (s.z - pz) ^ 2
			if d < bd then
				best, bd = s, d
			end
		end
	end
	assert(best, `no clear verge by {px}, {pz}`)
	return { x = best.x, y = best.y, z = best.z, yaw = facing(best.x, best.z, px, pz) }
end

local spots: { [string]: Spot }? = nil
function Phantom.spots(): { [string]: Spot }
	if spots then
		return spots
	end
	local out: { [string]: Spot } = {}
	-- Rosa: on Highvale's sidewalk, at the corner both zig-zags turn (the second street in from
	-- the outer corner), on the block's corner.
	do
		local c = LINES[#LINES - 1]
		local x, z = c + 19.5, c - 19.5
		out.rosa = { x = x, y = CY, z = z, yaw = facing(x, z, c, c) }
	end
	-- Ray: on the Farm Loop's west side, where the Staircase runs.
	do
		local i = J_W - 130
		local p, q = LOOP[i], LOOP[i + 1]
		out.ray = verge(p[1], p[2], q[1] - p[1], q[2] - p[2], 34)
	end
	-- Lucy: on the Farm Loop's south side, along the Last Ride.
	do
		local i = J_S + 190
		local p, q = LOOP[i], LOOP[i + 1]
		out.lucy = verge(p[1], p[2], q[1] - p[1], q[2] - p[2], 34)
	end
	-- Danny: on the highway by the city, against the barrier on the start box's side, ahead of it.
	do
		local x, y, z = hw(Phantom.MEMORIAL_V, -(Metro.HIGHWAY_HALF - 2.4))
		local cx, _, cz = hw(Phantom.MEMORIAL_V, 0)
		out.danny = { x = x, y = y, z = z, yaw = facing(x, z, cx, cz) }
	end
	spots = out
	return out
end

-- Where Danny's car waits once it's yours to take (the start box's other lane, by his memorial).
function Phantom.carAt(): Spot
	local x, y, z = hw(Phantom.MEMORIAL_V - 8, Phantom.LANE)
	return { x = x, y = y, z = z, yaw = math.atan2(HX, HZ) }
end

-- A memorial's pieces (QuestProps' frame: u across, y up from the ground, v ahead; its front, the
-- plaque's face, toward -v), each piece's tier in lod ("near" | "fine").
function Phantom.memorial(m: { [string]: any }, onDeck: boolean): { Piece }
	local out: { Piece } = {}
	local function add(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?): Piece
		local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = "near" }
		for k, x in (o or {}) :: { [string]: any } do
			p[k] = x
		end
		table.insert(out, p)
		return p
	end
	local wood = "#f4f1ea"
	if onDeck then
		-- Against the highway's barrier: a white cross zip-tied to it, a wreath, the plaque on the
		-- barrier's face, flowers and candles along its foot (all within a stud and a half of it).
		add("CrossPost", "Block", 0, 3.4, 0.6, 0.45, 5.2, 0.45, wood, { m = "Wood" })
		add("CrossArm", "Block", 0, 4.6, 0.6, 2.6, 0.45, 0.45, wood, { m = "Wood" })
		add("Tie", "Block", 0, 2.2, 0.35, 0.5, 0.12, 0.08, "#222222", { lod = "fine" })
		add("Tie", "Block", 0, 1.5, 0.35, 0.5, 0.12, 0.08, "#222222", { lod = "fine" })
	else
		-- A white wooden cross on a cairn of stones.
		add("CrossPost", "Block", 0, 3.2, 0.6, 0.5, 5.6, 0.5, wood, { m = "Wood" })
		add("CrossArm", "Block", 0, 4.5, 0.6, 2.8, 0.5, 0.5, wood, { m = "Wood" })
		for k, st in { { -0.85, 0.3, 1.2 }, { 0.8, 0.25, 1.1 }, { 0, 0.75, 1.3 } } do
			add("Stone", "Ball", st[1], 0.35 + (k % 2) * 0.1, st[2], st[3], st[3] * 0.7, st[3], if k % 2 == 0 then "#8d8a84" else "#a19d96", { m = "Slate" })
		end
	end
	-- The cross's little name board.
	add("NameBoard", "Block", 0, 4.5, 0.32, 1.9, 0.42, 0.06, "#3b3b3b", { m = "SmoothPlastic", text = m.name, tc = "#f5f5f5", ts = "none", font = "Oswald", pad = 0.03, lod = "fine" })
	-- The wreath, hung on the cross: a ring of leaves, a red bow.
	for k = 0, 8 do
		local a = k / 9 * math.pi * 2
		add("Leaf", "Ball", math.cos(a) * 0.95, 3.1 + math.sin(a) * 0.95, 0.22, 0.68, 0.68, 0.42, if k % 3 == 0 then "#1b5e20" else "#2e7d32", { m = "Grass", lod = "fine" })
	end
	add("Bow", "Block", 0, 2.2, 0.08, 0.7, 0.35, 0.12, "#c62828", { m = "Fabric", lod = "fine" })
	for _, sd in { -1, 1 } do
		add("BowTail", "Block", sd * 0.22, 1.85, 0.08, 0.16, 0.6, 0.08, "#c62828", { m = "Fabric", rz = sd * 0.35, lod = "fine" })
	end
	-- A photo in a frame, leaned at the cross's foot: an old car on it.
	local fy = if onDeck then 0.85 else 1.25
	add("PhotoFrame", "Block", -1.25, fy, -0.15, 1.3, 1.0, 0.1, "#6d4c33", { m = "Wood", rx = -0.25 })
	add("Photo", "Block", -1.25, fy, -0.21, 1.05, 0.78, 0.04, "#d9cfb8", { m = "SmoothPlastic", rx = -0.25 })
	add("PhotoCar", "Block", -1.25, fy - 0.06, -0.24, 0.6, 0.26, 0.03, "#5b6a7a", { rx = -0.25, lod = "fine" })
	-- The plaque: name, years and a line of the story.
	if onDeck then
		add("Plaque", "Block", 1.45, 1.6, 0.28, 2.6, 1.7, 0.06, "#2f3a44", { m = "Metal", text = `{m.name}\n{m.years}\n{m.line}`, tc = "#e8edf2", ts = "none", font = "Oswald", pad = 0.08 })
	else
		add("PlaqueStone", "Block", 1.5, 1.2, 0.12, 2.9, 2.4, 0.5, "#7d7a74", { m = "Slate", rx = -0.3 })
		add("Plaque", "Block", 1.5, 1.4, -0.22, 2.6, 1.7, 0.04, "#2f3a44", { m = "Metal", rx = -0.3, text = `{m.name}\n{m.years}\n{m.line}`, tc = "#e8edf2", ts = "none", font = "Oswald", pad = 0.08 })
	end
	-- Three bunches of flowers in paper, along the front.
	local fl = m.flowers
	for b, at in { { -0.45, -0.85 }, { -1.35, -0.95 }, { -2.25, -0.5 } } do
		local bu, bv = at[1], at[2]
		-- (A paper wrap, the blooms bunched at its top.)
		add("Paper", "Cylinder", bu, 0.5, bv, 1.0, 0.42, 0.42, "#efe6d6", { m = "SmoothPlastic", rz = HALF_PI })
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + b
			local r = if k == 0 then 0 else 0.2
			add("Bloom", "Ball", bu + math.cos(a) * r, 1.06 + (k % 2) * 0.1, bv + math.sin(a) * r, 0.3, 0.26, 0.3, fl[(k % #fl) + 1], { m = "Fabric" })
		end
	end
	-- Candles in tinted glass jars, lit (their flames glow; one throws a little light).
	for k, at in { { 0.6, -1.25 }, { 2.4, -1.05 }, { -0.9, -1.6 } } do
		local cu, cv = at[1], at[2]
		add("Jar", "Cylinder", cu, 0.3, cv, 0.6, 0.42, 0.42, "#e8f1f5", { m = "Glass", t = 0.25, rz = HALF_PI, c = if k == 2 then "#e57373" else "#f3f6f8" })
		local flame = add("Flame", "Ball", cu, 0.62, cv, 0.12, 0.2, 0.12, "#ffb74d", { m = "Neon" })
		if k == 1 then
			flame.light = { colour = "#ffb062", range = 10, brightness = 0.6 }
		end
	end
	return out
end

return Phantom
