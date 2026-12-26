--!strict
-- The Endless Depths: a dungeon under the Catacombs whose floors are built fresh every run (Kegan's
-- pick, 2026-12-23: "Build as proposed"; plan https://claude.ai/artifact/5T7wutu6YYbA8d1v2xSvJq).
--
-- The way in is a cracked seal in the Hell Gate's vault, beside the Hellhound (shared/Catacombs
-- level 4), open to anyone who has conquered the Catacombs (shared/SideQuests cata4). Each run has
-- a seed (the server picks it) and a lane (its own space far under the Catacombs, so players in
-- other runs never walk through your rooms). Depths.floor(seed, n, lane) lays out floor n of that
-- run the same way on the server (which checks where players are) and on every client (which
-- builds it): rooms on a grid joined by halls that wind and part, from the stair you come down to
-- the stair down to the next floor (the plan: shared/DepthsMaze, wave function collapse).
--
--   - the main path from the start room to the exit: trap rooms (spikes, blades, fire jets,
--     falling rocks, a crumbling bridge, rising water, a guard to sneak past), puzzle rooms (a gate
--     on the way out until it's solved: levers in order, a memory floor, braziers, statues, a
--     block to push), and on every 10th floor a guardian escape down a long hall;
--   - side rooms and dead ends off it with a chest (bronze, silver, gold, crystal or abyss, better
--     the deeper you are) and urns; every 5th floor ends in a camp (a flame back, a save point, a way up);
--   - from floor 6, each floor may roll a twist: Darkness, Quake, Haunted or Speedrun.
--
-- The looks: floors 1-5 the Bone Halls, 6-10 the Drowned Crypts, 11-15 the Dungeons, 16-20 the
-- Inferno (the Catacombs' own detailed kit), then round again with harder traps until the new
-- worlds of part 3 take their places. Traps get faster and tighter with every floor.
--
-- Nothing here touches Roblox: plain Luau, so tests/depths can walk every floor.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Cata = shared("Catacombs")
local Maze = shared("DepthsMaze")
local put, frame, hash, shade = Cata.put, Cata.frame, Cata.hash, Cata.shade

local Depths = {}

export type Piece = { [string]: any }
type Frame = { x: number, y: number, z: number, yaw: number }
export type Spot = { x: number, y: number, z: number, yaw: number? }

local HALF_PI = math.pi / 2

Depths.NAME = "THE ENDLESS DEPTHS"

-- ---------------------------------------------------------------------------------------------
-- Kegan's numbers (approved 2026-12-23 with the plan).

Depths.FLAMES = 3 -- lantern flames a run starts with (a trap or a fall costs one)
Depths.CAMP_EVERY = 5 -- a camp ends every 5th floor
Depths.PARTY = 4 -- friends who go down together
Depths.FULL_RUNS = 5 -- floor pay is full for this many runs a day (UTC), then half

-- Coins for clearing floor n (500 + 150 a floor; half after FULL_RUNS runs today).
function Depths.floorPay(n: number, runsToday: number): number
	local full = 500 + 150 * math.max(1, math.floor(n))
	return if runsToday > Depths.FULL_RUNS then math.floor(full / 2) else full
end

-- One-time prizes for clearing a floor for the first time (server/Depths pays them, Popups/
-- DepthsCards shows them). Cars: tools/rollcars; auras: RollOdds.SECRET_AURAS; trophies:
-- EventDefs.SPECIAL.
Depths.MILESTONES = {
	{ floor = 10, title = "Delver", coins = 25000, gems = 250 },
	{ floor = 25, car = "gravewalker", aura = "deepglow", coins = 250000, gems = 2500 },
	{ floor = 50, car = "abysswraith", title = "Lord of the Depths", trophy = "abyss", coins = 500000, gems = 5000 },
	{ floor = 100, car = "endless", aura = "eventhorizon", title = "Bottomless", trophy = "endless", coins = 1000000, gems = 10000 },
} :: { { floor: number, title: string?, car: string?, aura: string?, trophy: string?, coins: number, gems: number } }
-- The next one for a player whose best floor is `best` (nil: they have them all).
function Depths.nextMilestone(best: number): any?
	for _, m in Depths.MILESTONES do
		if best < m.floor then
			return m
		end
	end
	return nil
end
-- The Deepest Floor board's weekly prizes: gems by place, and the title for each of them.
Depths.WEEK_GEMS = { 1500, 1000, 500 }
Depths.WEEK_TITLE = "Deepest Diver"

-- An urn's coins (a little something in every loot room).
function Depths.urnPay(n: number): number
	return 100 + 20 * math.max(1, math.floor(n))
end

-- The chests: from which floor each shows up, its weight in the draw, its look and what it holds
-- (the server rolls the contents: server/Depths; Depths.loot).
Depths.TIERS = {
	{ id = "bronze", name = "Bronze Chest", from = 1, colour = "#b07a45", trim = "#6e4a2a", glow = "#ffb46a" },
	{ id = "silver", name = "Silver Chest", from = 5, colour = "#c9ced6", trim = "#6c737d", glow = "#dfe8ff" },
	{ id = "gold", name = "Gold Chest", from = 10, colour = "#e2b33c", trim = "#8a6418", glow = "#ffd66a" },
	{ id = "crystal", name = "Crystal Chest", from = 20, colour = "#7fd8ff", trim = "#2f6f9a", glow = "#9fe6ff" },
	{ id = "abyss", name = "Abyss Chest", from = 30, colour = "#5a2a8a", trim = "#1c0c2e", glow = "#c47bff" },
}
Depths.TIER = {} :: { [string]: any }
for i, t in Depths.TIERS do
	t.rank = i
	Depths.TIER[t.id] = t
end
-- The draw's weights on floor n (only the tiers already showing up).
function Depths.tierWeights(n: number): { [string]: number }
	return {
		bronze = math.max(15, 60 - n),
		silver = if n >= 5 then 30 else 0,
		gold = if n >= 10 then 18 else 0,
		crystal = if n >= 20 then 8 else 0,
		abyss = if n >= 30 then 2 else 0,
	}
end

-- The Abyss Chest's very rare aura (RollOdds.SECRET_AURAS "abyssal"), only from here.
Depths.AURA = "abyssal"

-- What a chest of `tier` holds, drawn with rand() (0..1): one prize, the exact item shown on its
-- card. { coins? } | { gems? } | { skin, skinTier } | { potion } | { aura }. skins: the Lucky Roll's
-- paints by tier (RollOdds.SKIN_TIERS), passed in so this stays free of Roblox.
function Depths.loot(tier: string, rand: () -> number, skins: { [string]: { string } }): { [string]: any }
	local function between(a: number, b: number): number
		return a + math.floor(rand() * (b - a + 1))
	end
	local function paint(t: string): { [string]: any }?
		local list = skins[t]
		if not list or #list == 0 then
			return nil
		end
		return { skin = list[math.floor(rand() * #list) + 1], skinTier = t }
	end
	local r = rand()
	if tier == "bronze" then
		return { coins = between(1000, 3000) }
	elseif tier == "silver" then
		if r < 0.6 then
			return { gems = between(5, 15) }
		end
		return paint("rare") or { gems = between(5, 15) }
	elseif tier == "gold" then
		if r < 0.5 then
			return { gems = between(20, 50) }
		elseif r < 0.8 then
			return { potion = if rand() < 0.7 then "lucky" else "super" }
		end
		return paint("epic") or { gems = between(20, 50) }
	elseif tier == "crystal" then
		if r < 0.5 then
			return { gems = between(75, 150) }
		elseif r < 0.8 then
			return { potion = "mega" }
		end
		return paint("legendary") or { gems = between(75, 150) }
	elseif tier == "abyss" then
		if r < 0.15 then
			return { aura = Depths.AURA }
		end
		return { gems = 250 }
	end
	return { coins = 1000 }
end

-- ---------------------------------------------------------------------------------------------
-- Where it is: lanes far under the Catacombs.

Depths.Y = -440 -- every floor's walking height (the Catacombs' lowest reaches -389; Roblox
-- destroys anything that falls past -500)
Depths.P = 48 -- a grid cell (studs)
Depths.S = 36 -- a room's inside (studs square)
Depths.H = 16 -- a room's height
Depths.G = 6 -- cells across a floor's grid
Depths.DOOR_W, Depths.DOOR_H = 8, 10
Depths.REACH = 9 -- studs from a stair, chest or camp that count as at it
Depths.LANES = 20
local LANE_GAP = 360
local P, S, H, G = Depths.P, Depths.S, Depths.H, Depths.G
local DOOR_W, DOOR_H = Depths.DOOR_W, Depths.DOOR_H
local Y = Depths.Y

-- A lane's corner (cell 0, 0's outer corner): five across, four down, under the Catacombs.
function Depths.lane(k: number): (number, number)
	local i = (k - 1) % 5
	local j = math.floor((k - 1) / 5) % 4
	local O = Cata.ORIGIN
	return O.x - 720 + i * LANE_GAP, O.z - 540 + j * LANE_GAP
end

-- Whether (x, y, z) is down in the Depths (any lane, any floor: the box round them all).
function Depths.inside(x: number, y: number, z: number): boolean
	if y > Y + H + 12 or y < Y - 60 then
		return false
	end
	local x0, z0 = Depths.lane(1)
	local x1, z1 = Depths.lane(Depths.LANES)
	return x > x0 - 40 and x < x1 + G * P + 40 and z > z0 - 40 and z < z1 + G * P + 40
end

-- Which lane (x, z) is in, or nil.
function Depths.laneAt(x: number, z: number): number?
	for k = 1, Depths.LANES do
		local lx, lz = Depths.lane(k)
		if x > lx - 30 and x < lx + G * P + 30 and z > lz - 30 and z < lz + G * P + 30 then
			return k
		end
	end
	return nil
end

-- The seal in the Hell Gate's vault (Catacombs level 4, the vault x 316..350, z 132..168, its
-- floor 12 up): in the corner across from the Hellhound, clear of its nose and of the chest. And where you come back up.
do
	local x, y, z = Cata.W(4, 322.5, 12, 138.5)
	Depths.SEAL = { x = x, y = y, z = z }
	local bx, by, bz = Cata.W(4, 326.5, 12, 145)
	Depths.VAULT_BACK = { x = bx, y = by + 3, z = bz, yaw = math.atan2(-(x - bx), -(z - bz)) + math.pi }
	-- The Deepest Floor board: on the wall behind the seal, facing into the vault.
	-- (x 317: the gate's own rock stands a stud into the room there.)
	local wx, wy, wz = Cata.W(4, 317, 12, 138.5)
	Depths.BOARD = { x = wx, y = wy, z = wz, yaw = HALF_PI }
end
Depths.SEAL_R = 3.4

-- ---------------------------------------------------------------------------------------------
-- A small seeded generator (mulberry32), the same numbers everywhere (plain Luau has no Random).

local function imul(a: number, b: number): number
	local al, ah = a % 65536, math.floor(a / 65536) % 65536
	local bl, bh = b % 65536, math.floor(b / 65536) % 65536
	return ((ah * bl + al * bh) % 65536 * 65536 + al * bl) % 4294967296
end
local function seeded(seed: number): () -> number
	local a = math.floor(seed) % 4294967296
	return function(): number
		a = (a + 0x6D2B79F5) % 4294967296
		local t = a
		t = bit32.bxor(t, bit32.rshift(t, 15))
		t = imul(t, bit32.bor(t, 1))
		local u = bit32.bxor(t, bit32.rshift(t, 7))
		t = bit32.bxor(t, (t + imul(u, bit32.bor(t, 61))) % 4294967296)
		t = bit32.bxor(t, bit32.rshift(t, 14))
		return t / 4294967296
	end
end
Depths.seeded = seeded

-- ---------------------------------------------------------------------------------------------
-- The worlds.

export type Theme = { id: number, key: string, name: string, floor: string, floorM: string, wall: string, wallM: string, ceil: string, trim: string, pit: string, torch: string, fill: string }
Depths.THEMES = {
	{ id = 1, key = "bone", name = "Bone Halls", floor = "#7d7462", floorM = "Limestone", wall = "#8f8571", wallM = "Limestone", ceil = "#4c463b", trim = "#6e6553", pit = "bones", torch = "#ffb347", fill = "#d8b884" },
	{ id = 2, key = "crypt", name = "Drowned Crypts", floor = "#5a5448", floorM = "Slate", wall = "#4d4a40", wallM = "Limestone", ceil = "#2e2c26", trim = "#3f3c34", pit = "water", torch = "#9fe0d0", fill = "#7fa89f" },
	{ id = 3, key = "dungeon", name = "The Dungeons", floor = "#4a4640", floorM = "Pavement", wall = "#55504a", wallM = "Brick", ceil = "#26231f", trim = "#46423c", pit = "spikes", torch = "#ff9a3c", fill = "#b09070" },
	{ id = 4, key = "inferno", name = "Inferno", floor = "#33261f", floorM = "Rock", wall = "#2a1e1b", wallM = "Rock", ceil = "#1b1312", trim = "#3a2a24", pit = "lava", torch = "#ff7a2a", fill = "#d07050" },
	-- (From here on the Depths' own worlds: shared/DepthsWorlds dresses them.)
	{ id = 5, key = "crystal", name = "Crystal Hollows", floor = "#5b5769", floorM = "Slate", wall = "#514d63", wallM = "Slate", ceil = "#2c2840", trim = "#585369", pit = "crystals", torch = "#9fd8ff", fill = "#a79ce0" },
	{ id = 6, key = "fungal", name = "Fungal Deep", floor = "#5d5a45", floorM = "Ground", wall = "#5a5040", wallM = "Ground", ceil = "#2f2a20", trim = "#665a46", pit = "mire", torch = "#a8ffe4", fill = "#a6cfa8" },
	{ id = 7, key = "clockwork", name = "Clockwork Vaults", floor = "#746a5e", floorM = "Pavement", wall = "#7a6350", wallM = "Brick", ceil = "#27201a", trim = "#5f564b", pit = "gears", torch = "#ffd08a", fill = "#d9b27c" },
	{ id = 8, key = "temple", name = "Sunken Temple", floor = "#84704e", floorM = "Limestone", wall = "#7a6649", wallM = "Limestone", ceil = "#2f3d38", trim = "#bba574", pit = "pool", torch = "#ffeec2", fill = "#ead9b8" },
	{ id = 9, key = "void", name = "The Void", floor = "#544e6c", floorM = "Slate", wall = "#514a70", wallM = "Slate", ceil = "#1a1630", trim = "#756d98", pit = "stars", torch = "#ffe6a8", fill = "#cfc4e8" },
} :: { Theme }

-- The world floor n is in: a new one every five floors, then round again (without the Bone Halls:
-- their carved walls on a deep floor's twelve rooms are more than a phone should draw).
function Depths.themeOf(n: number): Theme
	local band = math.floor((math.max(1, n) - 1) / 5)
	local count = #Depths.THEMES
	return Depths.THEMES[if band < count then band + 1 else (band - count) % (count - 1) + 2]
end

-- ---------------------------------------------------------------------------------------------
-- The traps' clock (seconds on the server's clock, so everyone in a run sees them alike). Faster
-- the deeper you are: each floor's numbers are on its layout.

local function spikeUp(fl: any, sp: any, t: number): boolean
	return (t + sp.phase) % fl.spikeCycle < fl.spikeUp
end
Depths.spikeUp = spikeUp
-- How far up a plate's spikes are (0..1), easing in and out (client/Depths draws it).
function Depths.spikeLift(fl: any, sp: any, t: number): number
	local c = (t + sp.phase) % fl.spikeCycle
	local up = fl.spikeUp
	if c < 0.12 then
		return c / 0.12
	elseif c < up then
		return 1
	elseif c < up + 0.4 then
		return 1 - (c - up) / 0.4
	end
	-- (A rattle in the half second before they come up.)
	if c > fl.spikeCycle - 0.45 then
		return 0.08
	end
	return 0
end
local function jetOn(fl: any, j: any, t: number): boolean
	return (t + j.phase) % fl.jetCycle < fl.jetOn
end
Depths.jetOn = jetOn
function Depths.jetSize(fl: any, j: any, t: number): number
	local c = (t + j.phase) % fl.jetCycle
	local on = fl.jetOn
	if c < on then
		return math.min(1, c / 0.15)
	elseif c < on + 0.25 then
		return 1 - (c - on) / 0.25
	end
	if c > fl.jetCycle - 0.5 then
		return 0.12
	end
	return 0
end
-- A blade's swing (radians about its pivot's axis) and where its edge's middle is.
function Depths.swingAngle(b: any, t: number): number
	return b.amp * math.sin(2 * math.pi * t / b.period + b.phase)
end
function Depths.bladeAt(b: any, t: number): (number, number, number)
	local a = Depths.swingAngle(b, t)
	local r = b.len - 0.4
	-- (Turned about z for a blade swinging along x, about x for one swinging along z: as the
	-- client turns its parts, CFrame.Angles(0, 0, a) or CFrame.Angles(a, 0, 0) about the pivot.)
	local off, y = r * math.sin(a), b.y - r * math.cos(a)
	if b.axis == "x" then
		return b.x + off, y, b.z
	end
	return b.x, y, b.z - off
end
local DROP_CYCLE = 4.4
Depths.DROP_R = 2.6
function Depths.dropAt(fl: any, d: any, t: number): number
	return ((t / (fl.dropCycle or DROP_CYCLE)) + d.phase) % 1
end
function Depths.dropHeight(fl: any, d: any, t: number): number?
	local u = Depths.dropAt(fl, d, t)
	if u < 0.7 then
		return nil
	elseif u < 0.8 then
		local q = (0.8 - u) / 0.1
		return 40 * q * q
	elseif u < 0.95 then
		return 0
	end
	return nil
end
local function dropHits(fl: any, d: any, t: number): boolean
	local u = Depths.dropAt(fl, d, t)
	return u >= 0.76 and u < 0.83
end
-- A guard on his round: where he is and which way he looks (Roblox yaw: 0 looks along -z).
function Depths.guardAt(g: any, t: number): (number, number, number)
	local path = g.path
	local total = 0
	local legs = {}
	for k = 1, #path do
		local a, b = path[k], path[k % #path + 1]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		legs[k] = len
		total += len
	end
	local s = (t * g.speed + g.phase) % total
	for k = 1, #path do
		if s <= legs[k] then
			local a, b = path[k], path[k % #path + 1]
			local q = s / legs[k]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			return a[1] + dx * q, a[2] + dz * q, math.atan2(-dx, -dz)
		end
		s -= legs[k]
	end
	return path[1][1], path[1][2], 0
end
-- Rising water: how high it is (world y), t seconds into the room's flood (nil: not started).
function Depths.waterLevel(fd: any, since: number?): number
	if not since then
		return fd.y0
	end
	return fd.y0 + (fd.y1 - fd.y0) * math.clamp(since / fd.rise, 0, 1)
end
-- The guardian's front, t seconds after it started (nil: still waiting).
function Depths.chaseFront(ch: any, since: number?): number?
	if not since or since < ch.delay then
		return nil
	end
	return ch.from + ch.dir * (since - ch.delay) * ch.speed
end

-- ---------------------------------------------------------------------------------------------
-- The layout.

local SIDES, STEP, OPP = Maze.SIDES, Maze.STEP, Maze.OPP
Depths.STEP, Depths.OPP = STEP, OPP

local TRAPS = {
	{ id = "spikes", from = 1 },
	{ id = "blades", from = 1 },
	{ id = "jets", from = 3 },
	{ id = "crumble", from = 3 },
	{ id = "rocks", from = 5 },
	{ id = "guard", from = 7 },
	{ id = "flood", from = 7 },
}
local PUZZLES = {
	{ id = "levers", from = 1 },
	{ id = "tiles", from = 2 },
	{ id = "braziers", from = 4 },
	{ id = "statues", from = 6 },
	{ id = "block", from = 8 },
}
Depths.TWISTS = {
	darkness = { name = "Darkness", say = "Only your lantern lights the way" },
	quake = { name = "Quake", say = "The ground shakes: watch for falling rocks" },
	haunted = { name = "Haunted", say = "A restless guard walks the treasure rooms" },
	speedrun = { name = "Speedrun", say = "Beat the clock for a bonus chest" },
}
-- What to do in a puzzle room, said once as you walk in (%n: how many levers).
Depths.HINTS = {
	levers = "%n levers on the walls. The stone tablet shows the order",
	tiles = "Stand on the plate, watch the tiles light up, then walk them in the same order",
	braziers = "Light the braziers to match the tablet",
	statues = "Turn every statue to look at the marked door",
	block = "Walk into the block to push it onto the glowing plate",
}
local TWIST_ORDER = { "darkness", "quake", "haunted", "speedrun" }

-- A room's middle and inside box (world).
local function cellBox(lx: number, lz: number, i: number, j: number): (number, number, number, number, number, number)
	local cx, cz = lx + i * P + P / 2, lz + j * P + P / 2
	return cx, cz, cx - S / 2, cx + S / 2, cz - S / 2, cz + S / 2
end

-- A door's middle (world, on the room's inside face) on a side of room rm.
local function doorAt(rm: any, side: string): (number, number)
	if side == "x0" then
		return rm.x0, rm.cz
	elseif side == "x1" then
		return rm.x1, rm.cz
	elseif side == "z0" then
		return rm.cx, rm.z0
	end
	return rm.cx, rm.z1
end
Depths.doorAt = doorAt

-- The way a side faces into the room (unit x, z).
local function inward(side: string): (number, number)
	local s = STEP[side]
	return -s[1], -s[2]
end

export type Floor = { [string]: any }

-- Floor n of run `seed` in lane `lane`: its rooms, traps, puzzles, chests and spots (all world).
-- The same every time for the same seed, n and lane.
function Depths.floor(seed: number, n: number, lane: number): Floor
	local rng = seeded(seed * 7919 + n * 104729 + 17)
	local function pick<T>(list: { T }): T
		return list[math.floor(rng() * #list) + 1]
	end
	local lx, lz = Depths.lane(lane)
	local theme = Depths.themeOf(n)
	local guardian = n % 10 == 0
	local camp = n % Depths.CAMP_EVERY == 0
	local N = math.clamp(5 + math.floor((n - 1) * 7 / 29), 5, 12)
	local B = math.max(1, math.floor(N / 4))
	local M = N - B + (if guardian then 2 else 0) -- (the guardian's hall takes three cells)

	-- The plan: the way through (M cells of rooms and some of winding hall: on a guardian floor its
	-- hall's three cells and the exit in a straight line), and the ways off it, one ending at each
	-- chest (with more than one, always one of them hidden down a dead end) and a few at nothing
	-- but urns.
	local turns = (if n < 8 or guardian or n >= 29 then 1 else 2) + math.floor(rng() * 2)
	local nooks = if n < 3 then 0 elseif n < 12 then math.floor(rng() * 2) else 1
	local plan = Maze.plan(rng, G, function(): any
		local long = M + turns
		local path = Maze.walk(rng, G, long, if guardian then 4 else 0)
		if not path then
			return nil
		end
		local fixed, closed = { [1] = true, [long] = true }, { [long] = true }
		if guardian then
			for q = long - 3, long do
				fixed[q], closed[q] = true, true
			end
		end
		return { path = path, fixed = fixed, closed = closed, rooms = M, ends = B + nooks, loot = math.max(1, B - 1), side = if n < 21 then 2 else 1 }
	end)
	assert(plan, "Depths: no plan for the floor")

	local cellRoom: { [number]: any } = {}
	local rooms, passages = {}, {}
	local function boxOf(cells: { { number } }, kind: string, main: boolean): any
		local i0, j0, i1, j1 = math.huge, math.huge, -math.huge, -math.huge
		for _, c in cells do
			i0, j0, i1, j1 = math.min(i0, c[1]), math.min(j0, c[2]), math.max(i1, c[1]), math.max(j1, c[2])
		end
		local ax, az = cellBox(lx, lz, i0, j0)
		local bx, bz = cellBox(lx, lz, i1, j1)
		return {
			id = 0,
			kind = kind,
			main = main,
			cells = cells,
			doors = {} :: { [string]: any },
			x0 = ax - S / 2,
			x1 = bx + S / 2,
			z0 = az - S / 2,
			z1 = bz + S / 2,
			cx = (ax + bx) / 2,
			cz = (az + bz) / 2,
		}
	end
	-- What's in a cell: a room (cellRoom, which the traps go by) or a hall.
	local cellAt: { [number]: any } = {}
	local function addRoom(cells: { { number } }, kind: string, main: boolean): any
		local rm = boxOf(cells, kind, main)
		table.insert(rooms, rm)
		for _, c in cells do
			cellRoom[c[1] * 100 + c[2]] = rm
			cellAt[c[1] * 100 + c[2]] = rm
		end
		return rm
	end
	-- A hall (kind "hall", or "nook" for a dead end): its open squares, `open` of them, each 12 studs.
	local function addHall(c: { number }, tile: any, main: boolean): any
		local hl = boxOf({ c }, tile.kind, main)
		hl.shape, hl.open, hl.long = tile.id, tile.open, tile.long
		table.insert(passages, hl)
		cellAt[c[1] * 100 + c[2]] = hl
		return hl
	end
	-- The way through (the guardian's three cells one long hall), then the ways off it.
	local mainRooms, way = {}, {}
	local k = 1
	while k <= #plan.path do
		local c = plan.path[k]
		local tile = plan.tiles[c[1] * 100 + c[2]]
		if guardian and k == #plan.path - 3 then
			table.insert(mainRooms, addRoom({ c, plan.path[k + 1], plan.path[k + 2] }, "guardian", true))
			table.insert(way, mainRooms[#mainRooms])
			k += 3
			continue
		elseif tile.kind == "hall" then
			table.insert(way, addHall(c, tile, true))
		else
			table.insert(mainRooms, addRoom({ c }, if k == 1 then "start" elseif k == #plan.path then (if camp then "camp" else "exit") else "middle", true))
			table.insert(way, mainRooms[#mainRooms])
		end
		k += 1
	end
	local loots, deadEnds = {}, {}
	for i = 0, G - 1 do
		for j = 0, G - 1 do
			local key = i * 100 + j
			local tile = plan.tiles[key]
			if tile and not cellAt[key] then
				if tile.kind == "loot" then
					table.insert(loots, addRoom({ { i, j } }, "loot", false))
				else
					local hl = addHall({ i, j }, tile, false)
					if tile.kind == "nook" then
						table.insert(deadEnds, hl)
					end
				end
			end
		end
	end
	for q, rm in rooms do
		rm.id = q
	end
	for q, hl in passages do
		hl.id = #rooms + q
	end
	-- Doors between neighbours (from the cells: a long room's sits on the cell that touches).
	local function link(a: any, b: any): string
		for _, ca in a.cells do
			for _, sd in SIDES do
				local s = STEP[sd]
				if cellAt[(ca[1] + s[1]) * 100 + ca[2] + s[2]] == b then
					local mx, mz = cellBox(lx, lz, ca[1], ca[2])
					a.doors[sd] = { to = b.id, at = if sd == "x0" or sd == "x1" then mz else mx }
					b.doors[OPP[sd]] = { to = a.id, at = if sd == "x0" or sd == "x1" then mz else mx }
					return sd
				end
			end
		end
		error("Depths: rooms don't touch")
	end
	for r = 1, #way - 1 do
		local sd = link(way[r], way[r + 1])
		way[r].outSide = sd
		way[r + 1].inSide = OPP[sd]
	end
	-- (Outward from the way through, so each way off knows which side it's come at from.)
	local queue = table.clone(way)
	local head = 1
	while head <= #queue do
		local a = queue[head]
		head += 1
		if #a.cells == 1 then
			local c = a.cells[1]
			local tile = plan.tiles[c[1] * 100 + c[2]]
			for _, sd in SIDES do
				if tile.doors[sd] and not a.doors[sd] then
					local s = STEP[sd]
					local b = cellAt[(c[1] + s[1]) * 100 + c[2] + s[2]]
					link(a, b)
					b.inSide = OPP[sd]
					table.insert(queue, b)
				end
			end
		end
	end
	-- Which dead ends hide the chests the treasure rooms leave over (the rest only urns).
	for q = #deadEnds, 2, -1 do
		local r = math.floor(rng() * q) + 1
		deadEnds[q], deadEnds[r] = deadEnds[r], deadEnds[q]
	end
	for q, hl in deadEnds do
		hl.chest = q <= B - #loots
	end

	-- What each room on the path is: traps and puzzles between the start and the exit.
	local middles = {}
	for _, rm in mainRooms do
		if rm.kind == "middle" then
			table.insert(middles, rm)
		end
	end
	local nPuzzles = math.max(1, math.floor(#middles / 3 + 0.5))
	if #middles == 1 then
		nPuzzles = if n == 1 then 0 else 1
	end
	local isPuzzle: { [number]: boolean } = {}
	if n == 1 then
		-- (The first floor: a trap, then a puzzle. Gentle.)
		isPuzzle[#middles] = #middles > 1
	else
		local order = {}
		for q = 1, #middles do
			table.insert(order, q)
		end
		for q = #order, 2, -1 do
			local r = math.floor(rng() * q) + 1
			order[q], order[r] = order[r], order[q]
		end
		for q = 1, nPuzzles do
			isPuzzle[order[q]] = true
		end
	end
	local trapOpts, puzzleOpts = {}, {}
	for _, t in TRAPS do
		if n >= t.from then
			table.insert(trapOpts, t.id)
		end
	end
	for _, t in PUZZLES do
		if n >= t.from then
			table.insert(puzzleOpts, t.id)
		end
	end
	local lastTrap, lastPuzzle = "", ""
	for q, rm in middles do
		if isPuzzle[q] then
			rm.kind = "puzzle"
			local sub = pick(puzzleOpts)
			if sub == lastPuzzle and #puzzleOpts > 1 then
				sub = pick(puzzleOpts)
			end
			rm.sub, lastPuzzle = sub, sub
		else
			rm.kind = "trap"
			local sub = if n == 1 then "spikes" else pick(trapOpts)
			for _ = 1, 3 do
				if sub ~= lastTrap or #trapOpts == 1 then
					break
				end
				sub = pick(trapOpts)
			end
			rm.sub, lastTrap = sub, sub
		end
	end

	local fl: Floor = {
		seed = seed,
		n = n,
		lane = lane,
		lx = lx,
		lz = lz,
		theme = theme,
		guardian = guardian,
		camp = camp,
		rooms = rooms,
		main = mainRooms,
		cellRoom = cellRoom,
		-- The halls (each fills a cell: see addHall), and the way through, rooms and halls in turn.
		passages = passages,
		way = way,
		-- The traps' clock, tightening with depth.
		spikeCycle = math.max(2.3, 3.4 - n * 0.03),
		spikeUp = math.min(0.55, 0.36 + n * 0.006),
		jetCycle = math.max(2.8, 4 - n * 0.03),
		jetOn = 1.5,
		dropCycle = math.max(3.2, DROP_CYCLE - n * 0.03),
		bladePeriod = math.max(1.5, 2.5 - n * 0.025),
		spikes = {},
		blades = {},
		jets = {},
		drops = {},
		guards = {},
		hops = {},
		floods = {},
		puzzles = {},
		chests = {},
		urns = {},
		gates = {},
		pits = {},
		walks = {},
	}
	if n >= 6 and rng() < 0.5 then
		fl.twist = TWIST_ORDER[math.floor(rng() * #TWIST_ORDER) + 1]
	end
	fl.mainLen = (#plan.path - 1) * P
	for _, hl in way do
		fl.mainLen += (hl.long or 0) * Depths.SQ
	end

	-- (Three to five urns come with each chest: the bare dead ends take theirs from those.)
	fl.urnsFor = {}
	do
		local spots = table.clone(loots)
		for _, hl in deadEnds do
			if hl.chest then
				table.insert(spots, hl)
			end
		end
		for _, at in spots do
			fl.urnsFor[at.id] = 3 + math.floor(rng() * 3)
		end
		for _, hl in deadEnds do
			if not hl.chest then
				local most = spots[1]
				for _, at in spots do
					if fl.urnsFor[at.id] > fl.urnsFor[most.id] then
						most = at
					end
				end
				fl.urnsFor[most.id] -= 2
				fl.urnsFor[hl.id] = 2
			end
		end
	end
	for _, rm in rooms do
		Depths._fill(fl, rm, rng)
	end
	for _, hl in deadEnds do
		Depths._nook(fl, hl, rng)
	end
	-- (Haunted: a restless guard in every treasure room.)
	if fl.twist == "haunted" then
		for _, rm in loots do
			Depths._guard(fl, rm, rng, true)
		end
	end
	-- (Speedrun: beat the clock to the stair and a bonus chest waits by it.)
	local puzzles, traps = 0, 0
	for _, rm in mainRooms do
		if rm.kind == "puzzle" then
			puzzles += 1
		elseif rm.kind == "trap" or rm.kind == "guardian" then
			traps += 1
		end
	end
	fl.par = math.floor(fl.mainLen / 16 * 2 + puzzles * 30 + traps * 8 + 10)
	-- (The fastest anyone could clear it: the server won't count a quicker floor.)
	fl.minTime = fl.mainLen / 16 * 0.6
	return fl
end

-- The room a point is in (by grid cell), or nil (in a hall between rooms, or outside).
function Depths.roomAt(fl: Floor, x: number, z: number): any?
	local i, j = math.floor((x - fl.lx) / P), math.floor((z - fl.lz) / P)
	local rm = fl.cellRoom[i * 100 + j]
	if rm and x >= rm.x0 - 0.5 and x <= rm.x1 + 0.5 and z >= rm.z0 - 0.5 and z <= rm.z1 + 0.5 then
		return rm
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- What's in each room (its traps, puzzle, chest...): data the server, the client and the tests
-- share. The pieces come after (Depths.pieces).

-- A walkway through a room over its pit: from the in door to the middle to the out door (a
-- polyline of world points), and the landings by each door.
local WALK_W = 6
Depths.WALK_W = WALK_W
local LAND = 6 -- a landing's depth from the wall
local function walkway(rm: any): { { number } }
	local ax, az = doorAt(rm, rm.inSide)
	local bx, bz = doorAt(rm, rm.outSide)
	local ix, iz = inward(rm.inSide)
	local ox, oz = inward(rm.outSide)
	local a = { ax + ix * LAND, az + iz * LAND }
	local b = { bx + ox * LAND, bz + oz * LAND }
	if OPP[rm.inSide] == rm.outSide then
		return { a, b }
	end
	-- (A turn: along the in door's line to where it meets the out door's.)
	local cx = if rm.inSide == "x0" or rm.inSide == "x1" then bx else ax
	local cz = if rm.inSide == "x0" or rm.inSide == "x1" then az else bz
	return { a, { cx, cz }, b }
end
Depths.walkway = walkway

-- Points every `gap` studs along a polyline (skipping `skip` at each end), each with its
-- direction (unit dx, dz).
local function along(line: { { number } }, gap: number, skip: number): { { number } }
	local out = {}
	local total = 0
	local segs = {}
	for q = 1, #line - 1 do
		local a, b = line[q], line[q + 1]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		table.insert(segs, { a, b, len })
		total += len
	end
	local s = skip
	while s <= total - skip + 0.01 do
		local rest = s
		for _, sg in segs do
			if rest <= sg[3] + 1e-6 then
				local q = rest / sg[3]
				local dx, dz = (sg[2][1] - sg[1][1]) / sg[3], (sg[2][2] - sg[1][2]) / sg[3]
				table.insert(out, { sg[1][1] + (sg[2][1] - sg[1][1]) * q, sg[1][2] + (sg[2][2] - sg[1][2]) * q, dx, dz })
				break
			end
			rest -= sg[3]
		end
		s += gap
	end
	return out
end
Depths.along = along

-- A guard walking a loop round a room (or its edge, on a Haunted floor's treasure rooms).
function Depths._guard(fl: Floor, rm: any, rng: () -> number, edge: boolean)
	local m = if edge then 4.5 else 9
	local path = {
		{ rm.x0 + m, rm.z0 + m },
		{ rm.x1 - m, rm.z0 + m },
		{ rm.x1 - m, rm.z1 - m },
		{ rm.x0 + m, rm.z1 - m },
	}
	if rng() < 0.5 then
		path = { path[1], path[4], path[3], path[2] }
	end
	local n = fl.n
	table.insert(fl.guards, {
		id = `g{rm.id}`,
		room = rm.id,
		path = path,
		y = Y,
		speed = math.min(7, 4.6 + n * 0.05),
		see = math.min(12, 8.5 + n * 0.06),
		cone = 0.9,
		phase = rng() * 100,
		ghost = edge,
	})
end

local function addPit(fl: Floor, rm: any, kind: string)
	-- (Below this (feet, world y) over the room's pit: caught.)
	local depth = if kind == "water" then -1.5 elseif kind == "lava" then -2.5 else -3
	table.insert(fl.pits, { room = rm.id, x0 = rm.x0, x1 = rm.x1, z0 = rm.z0, z1 = rm.z1, y = Y + depth, kind = kind })
end

-- The pit's catch name by the world's look.
local PIT_CATCH = { bones = "fell", water = "water", spikes = "spikes", lava = "lava", crystals = "crystals", mire = "mire", gears = "gears", pool = "water", stars = "stars" }

function Depths._fill(fl: Floor, rm: any, rng: () -> number)
	local n = fl.n
	local kind, sub = rm.kind, rm.sub
	if kind == "trap" and sub ~= "guard" then
		local line = walkway(rm)
		rm.walk = line
		table.insert(fl.walks, { room = rm.id, line = line })
		if sub ~= "flood" then
			addPit(fl, rm, PIT_CATCH[fl.theme.pit])
		end
		-- (A side door to a treasure room: a plain bridge from it to the middle, where the way
		-- across always passes.)
		rm.branches = {}
		for _, sd in SIDES do
			if rm.doors[sd] and sd ~= rm.inSide and sd ~= rm.outSide then
				local bx, bz = doorAt(rm, sd)
				local ix, iz = inward(sd)
				local br = { { bx + ix * LAND, bz + iz * LAND }, { rm.cx, rm.cz } }
				table.insert(rm.branches, br)
				table.insert(fl.walks, { room = rm.id, line = br, branch = true })
			end
		end
		if sub == "spikes" then
			-- Plates of spikes along the walkway, in pairs with a plain stone between each pair to
			-- wait on. Each plate on its own beat, a wave running along.
			local pts = along(line, 4, 3)
			local wave = (0.25 + rng() * 0.35) * (if rng() < 0.5 then -1 else 1)
			local k = 0
			for q, pt in pts do
				if q % 3 == 0 then
					continue -- (a stone to stand on)
				end
				k += 1
				table.insert(fl.spikes, { id = `s{rm.id}_{q}`, room = rm.id, x = pt[1], z = pt[2], dx = pt[3], dz = pt[4], len = 4, w = WALK_W, phase = k * wave + rng() * 0.2 })
			end
		elseif sub == "blades" then
			-- Blades swinging across the walkway, each on its own beat.
			for q, pt in along(line, 6.5, 6) do
				local axis = if math.abs(pt[3]) > 0.5 then "z" else "x"
				table.insert(fl.blades, { id = `b{rm.id}_{q}`, room = rm.id, x = pt[1], y = Y + 10.8, z = pt[2], axis = axis, len = 8.6, amp = 0.85, period = fl.bladePeriod * (0.9 + rng() * 0.25), phase = rng() * math.pi * 2 })
			end
		elseif sub == "jets" then
			for q, pt in along(line, 6, 5) do
				table.insert(fl.jets, { id = `j{rm.id}_{q}`, room = rm.id, x = pt[1], z = pt[2], dx = pt[3], dz = pt[4], phase = q * (0.55 + rng() * 0.4) })
			end
		elseif sub == "rocks" then
			for q, pt in along(line, 5.5, 5) do
				table.insert(fl.drops, { id = `r{rm.id}_{q}`, room = rm.id, x = pt[1], y = Y, z = pt[2], phase = q * 0.23 + rng() * 0.1 })
			end
		elseif sub == "crumble" then
			-- No walkway: stones across the pit that crack and fall a moment after you land.
			local gap = math.min(4.4, 4.2 + n * 0.01)
			for q, pt in along(line, gap, 3.6) do
				local side = (rng() - 0.5) * math.min(1.6, n * 0.06)
				table.insert(fl.hops, { id = `h{rm.id}_{q}`, room = rm.id, x = pt[1] - pt[4] * side, z = pt[2] + pt[3] * side, w = 3.2, y = Y, crumble = true })
			end
		elseif sub == "flood" then
			-- A sunken room: stones across dark water that rises once you step in. Outrun it.
			local stones = {}
			for q, pt in along(line, 4.4, 3.6) do
				local side = (if q % 2 == 0 then 1 else -1) * (0.8 + rng() * 0.8)
				table.insert(stones, { id = `f{rm.id}_{q}`, x = pt[1] - pt[4] * side, z = pt[2] + pt[3] * side, w = 3.4 })
			end
			for _, st in stones do
				table.insert(fl.hops, { id = st.id, room = rm.id, x = st.x, z = st.z, w = st.w, y = Y, crumble = false })
			end
			local rise = math.max(6, #stones * 0.75 + 7 - n * 0.04)
			table.insert(fl.floods, { id = `w{rm.id}`, room = rm.id, x0 = rm.x0, x1 = rm.x1, z0 = rm.z0, z1 = rm.z1, y0 = Y - 4, y1 = Y + 1.2, rise = rise, landIn = rm.inSide })
			table.insert(fl.pits, { room = rm.id, x0 = rm.x0, x1 = rm.x1, z0 = rm.z0, z1 = rm.z1, y = Y - 1.5, kind = "water" })
		end
		-- (Quake: a rock or two more onto every walkway.)
		if fl.twist == "quake" and sub ~= "rocks" and sub ~= "crumble" and sub ~= "flood" then
			local pts = along(line, 9, 9)
			for q, pt in pts do
				if q % 2 == 1 then
					table.insert(fl.drops, { id = `q{rm.id}_{q}`, room = rm.id, x = pt[1] + pt[4] * 1.5, y = Y, z = pt[2] - pt[3] * 1.5, phase = rng() })
				end
			end
		end
	elseif kind == "trap" and sub == "guard" then
		-- Pillars to hide behind, the guard on his round outside them (his path's corners
		-- are 9 out: he never walks through one).
		rm.pillars = {}
		for _, c in { { -4.8, -4.8 }, { 4.8, -4.8 }, { 4.8, 4.8 }, { -4.8, 4.8 } } do
			table.insert(rm.pillars, { rm.cx + c[1], rm.cz + c[2] })
		end
		Depths._guard(fl, rm, rng, false)
	elseif kind == "guardian" then
		Depths._guardian(fl, rm, rng)
	elseif kind == "puzzle" then
		Depths._puzzle(fl, rm, rng)
	elseif kind == "loot" then
		-- The chest against the far wall, urns round the walls.
		local tier = Depths._tier(n, rng)
		local back = OPP[rm.inSide]
		local bx, bz = doorAt(rm, back)
		local ix, iz = inward(back)
		local cx, cz = bx + ix * 5, bz + iz * 5
		table.insert(fl.chests, { id = `c{rm.id}`, room = rm.id, x = cx, y = Y, z = cz, yaw = math.atan2(ix, iz), tier = tier })
		local nu = fl.urnsFor[rm.id]
		local spots = { { -13, -13 }, { 13, -13 }, { 13, 13 }, { -13, 13 }, { -13, 0 }, { 13, 0 }, { 0, -13 }, { 0, 13 } }
		local made = 0
		for q, sp in spots do
			if made >= nu then
				break
			end
			local ux, uz = rm.cx + sp[1], rm.cz + sp[2]
			-- (Not in a doorway, nor at the chest.)
			local okSpot = (ux - cx) ^ 2 + (uz - cz) ^ 2 > 25
			for sd in rm.doors do
				local dx, dz = doorAt(rm, sd)
				if (ux - dx) ^ 2 + (uz - dz) ^ 2 < 90 then
					okSpot = false
				end
			end
			if okSpot then
				made += 1
				table.insert(fl.urns, { id = `u{rm.id}_{q}`, room = rm.id, x = ux, y = Y, z = uz })
			end
		end
	elseif kind == "start" then
		-- Coming down a stair out of a bare wall (the one facing the way on, if it's free), facing
		-- the way on.
		local ox = if rm.outSide then rm.outSide else "x1"
		local back = "x0"
		for _, sd in { OPP[ox], "x0", "x1", "z0", "z1" } do
			if not rm.doors[sd] and sd ~= ox then
				back = sd
				break
			end
		end
		rm.stairSide = back
		local wx, wz = doorAt(rm, back)
		local ix, iz = inward(back)
		local dx, dz = doorAt(rm, ox)
		local sx, sz = wx + ix * 7, wz + iz * 7
		fl.spawn = { x = sx, y = Y + 3, z = sz, yaw = math.atan2(-(dx - sx), -(dz - sz)) }
		fl.startRoom = rm.id
	elseif kind == "exit" or kind == "camp" then
		-- The stair down: an arch in a wall with no door, a stair going down behind it.
		local wallSide: string? = nil
		for _, sd in { OPP[rm.inSide], "x0", "x1", "z0", "z1" } do
			if not rm.doors[sd] then
				wallSide = sd
				break
			end
		end
		rm.stairSide = wallSide
		local wx, wz = doorAt(rm, wallSide :: string)
		local ix, iz = inward(wallSide :: string)
		fl.exitSpot = { x = wx + ix * 2.5, y = Y, z = wz + iz * 2.5, yaw = math.atan2(-ix, -iz) }
		fl.exitRoom = rm.id
		if kind == "camp" then
			fl.campSpot = { x = rm.cx - ix * 2, y = Y, z = rm.cz - iz * 2 }
			-- The way back up: a chain hanging down a shaft, by a wall beside the stair.
			local sx, sz = inward(rm.inSide)
			fl.leaveSpot = { x = rm.cx + sz * 12, y = Y, z = rm.cz - sx * 12 }
			if not Depths.roomAt(fl, fl.leaveSpot.x, fl.leaveSpot.z) or (fl.leaveSpot.x - fl.exitSpot.x) ^ 2 + (fl.leaveSpot.z - fl.exitSpot.z) ^ 2 < 64 then
				fl.leaveSpot = { x = rm.cx - sz * 12, y = Y, z = rm.cz + sx * 12 }
			end
		end
		-- (Speedrun: the bonus chest by the stair.)
		if fl.twist == "speedrun" then
			local px, pz = -iz, ix
			table.insert(fl.chests, { id = "bonus", room = rm.id, x = wx + ix * 5 + px * 8, y = Y, z = wz + iz * 5 + pz * 8, yaw = math.atan2(ix, iz), tier = if fl.n >= 20 then "crystal" elseif fl.n >= 10 then "gold" else "silver", bonus = true })
		end
	end
end

-- The draw of a chest's tier on floor n.
function Depths._tier(n: number, rng: () -> number): string
	local w = Depths.tierWeights(n)
	local total = 0
	for _, t in Depths.TIERS do
		total += w[t.id]
	end
	local r = rng() * total
	for _, t in Depths.TIERS do
		r -= w[t.id]
		if r < 0 then
			return t.id
		end
	end
	return "bronze"
end

-- A hall's square's middle (world).
local SQ = S / 3
Depths.SQ = SQ
function Depths.square(hl: any, i: number, j: number): (number, number)
	return hl.x0 + (i + 0.5) * SQ, hl.z0 + (j + 0.5) * SQ
end

-- A dead end: its chest against the last square's end wall, looking back the way you come, and urns
-- close in to the walls (the middle left clear to walk).
function Depths._nook(fl: Floor, hl: any, rng: () -> number)
	local last, before = hl.open[#hl.open], hl.open[#hl.open - 1]
	local ex, ez = Depths.square(hl, last[1], last[2])
	local dx, dz = last[1] - before[1], last[2] - before[2]
	local cx, cz = ex + dx * 2.6, ez + dz * 2.6
	if hl.chest then
		table.insert(fl.chests, { id = `c{hl.id}`, room = hl.id, x = cx, y = Y, z = cz, yaw = math.atan2(-dx, -dz), tier = Depths._tier(fl.n, rng) })
	end
	-- (By the walls down the last squares, the nearest to the end first.)
	local made = 0
	for q = #hl.open, 2, -1 do
		local sx, sz = Depths.square(hl, hl.open[q][1], hl.open[q][2])
		for _, o in { { 4.2, 4.2 }, { -4.2, -4.2 }, { 4.2, -4.2 }, { -4.2, 4.2 } } do
			local ux, uz = sx + o[1], sz + o[2]
			if made >= fl.urnsFor[hl.id] then
				return
			end
			if (hl.chest and (ux - cx) ^ 2 + (uz - cz) ^ 2 < 25) or (q < #hl.open and made % 2 == 1 and o[1] * dx + o[2] * dz > 0) then
				continue
			end
			made += 1
			table.insert(fl.urns, { id = `u{hl.id}_{made}`, room = hl.id, x = ux, y = Y, z = uz })
		end
	end
end

-- The guardian's escape: the long hall, low walls to jump and gaps to clear, and the thing
-- that comes after you (a bone colossus, then a flood, then a lava surge, by tens).
local GUARDIANS = { "colossus", "flood", "lava" }
Depths.GUARDIANS = {
	colossus = { name = "The Bone Colossus", say = "Something huge is waking up. RUN!", catch = "colossus" },
	flood = { name = "The Flood", say = "The walls are cracking. Water's coming. RUN!", catch = "flood" },
	lava = { name = "The Lava Surge", say = "The floor glows. The lava's rising. RUN!", catch = "surge" },
}
function Depths._guardian(fl: Floor, rm: any, rng: () -> number)
	local who = GUARDIANS[(math.floor(fl.n / 10) - 1) % #GUARDIANS + 1]
	local alongX = (rm.x1 - rm.x0) > (rm.z1 - rm.z0)
	-- Which end you come in at: the in door's end.
	local ix, iz = doorAt(rm, rm.inSide)
	local from, to
	if alongX then
		from, to = (if math.abs(ix - rm.x0) < math.abs(ix - rm.x1) then rm.x0 else rm.x1), nil
		to = if from == rm.x0 then rm.x1 else rm.x0
	else
		from = if math.abs(iz - rm.z0) < math.abs(iz - rm.z1) then rm.z0 else rm.z1
		to = if from == rm.z0 then rm.z1 else rm.z0
	end
	local dir = if to > from then 1 else -1
	local len = math.abs(to - from)
	-- Obstacles every ~14 studs from 16 in: a low wall to jump or a gap to clear, by turns.
	rm.obstacles = {}
	local s = 16
	local q = 0
	while s < len - 16 do
		q += 1
		local at = from + dir * s
		local kind = if q % 2 == 1 then "wall" else "gap"
		table.insert(rm.obstacles, { kind = kind, at = at, w = if kind == "gap" then 3 else 1.6 })
		if kind == "gap" then
			table.insert(fl.pits, {
				room = rm.id,
				x0 = if alongX then at - 1.5 else rm.x0,
				x1 = if alongX then at + 1.5 else rm.x1,
				z0 = if alongX then rm.z0 else at - 1.5,
				z1 = if alongX then rm.z1 else at + 1.5,
				y = Y - 3,
				kind = "fell",
			})
		end
		s += 13 + rng() * 3
	end
	rm.alongX = alongX
	fl.chase = {
		room = rm.id,
		who = who,
		alongX = alongX,
		from = from - dir * 2,
		to = to,
		dir = dir,
		-- (Walking pace is 16: it comes at 9 on floor 10, a little faster each time.)
		speed = math.min(12.5, 8.6 + fl.n * 0.04),
		delay = 2.5,
	}
end

-- The puzzles. Each has a gate on the room's way out until it's solved (Depths.solved).
local GEMS = { { "red", "#ff3b3b" }, { "blue", "#3b7bff" }, { "green", "#3bdc6a" }, { "gold", "#ffcc33" }, { "violet", "#b45bff" } }
Depths.GEMS = GEMS
function Depths._puzzle(fl: Floor, rm: any, rng: () -> number)
	local n, sub = fl.n, rm.sub
	local gx, gz = doorAt(rm, rm.outSide)
	table.insert(fl.gates, { id = `gate{rm.id}`, room = rm.id, side = rm.outSide, x = gx, z = gz })
	local pz: { [string]: any } = { id = `p{rm.id}`, room = rm.id, kind = sub }
	rm.puzzle = pz
	table.insert(fl.puzzles, pz)
	local ix, iz = inward(rm.inSide)
	-- (A tablet with the clue just inside the door you came in by, on your right, turned to face
	-- the way in.)
	local ex, ez = doorAt(rm, rm.inSide)
	local rx, rz = -iz, ix
	pz.tablet = { x = ex + ix * 4 + rx * 9.5, y = Y, z = ez + iz * 4 + rz * 9.5, yaw = math.atan2(-rx, -rz) }
	-- (The block's floor reaches the walls: there the clue is carved in the wall itself.)
	if sub == "block" then
		pz.tablet = { x = ex + rx * 9.5, y = Y, z = ez + rz * 9.5, yaw = math.atan2(ix, iz), wall = true }
	end
	if sub == "levers" then
		local count = if n < 6 then 3 elseif n < 12 then 4 else 5
		-- Levers on the walls (never by a door): spots along the walls, shuffled.
		local spots = {}
		for _, sd in SIDES do
			if rm.doors[sd] then
				continue
			end
			local wx, wz = doorAt(rm, sd)
			local wi, wk = inward(sd)
			for _, o in { -10, 10 } do
				table.insert(spots, { x = wx + wi * 1.2 + wk * o, z = wz + wk * 1.2 - wi * o, yaw = math.atan2(wi, wk) })
			end
		end
		-- (A room with doors all round: beside the doors too, well clear of them, never on the wall
		-- you come in by, where the clue stands.)
		if #spots < count then
			for _, sd in SIDES do
				if not rm.doors[sd] or sd == rm.inSide then
					continue
				end
				local wx, wz = doorAt(rm, sd)
				local wi, wk = inward(sd)
				for _, o in { -13, 13 } do
					table.insert(spots, { x = wx + wi * 1.2 + wk * o, z = wz + wk * 1.2 - wi * o, yaw = math.atan2(wi, wk) })
				end
			end
		end
		for q = #spots, 2, -1 do
			local r = math.floor(rng() * q) + 1
			spots[q], spots[r] = spots[r], spots[q]
		end
		count = math.min(count, #spots)
		pz.levers = {}
		for q = 1, count do
			local sp = spots[q]
			table.insert(pz.levers, { id = q, x = sp.x, y = Y, z = sp.z, yaw = sp.yaw, gem = q })
		end
		local order = {}
		for q = 1, count do
			table.insert(order, q)
		end
		for q = #order, 2, -1 do
			local r = math.floor(rng() * q) + 1
			order[q], order[r] = order[r], order[q]
		end
		pz.order = order
	elseif sub == "tiles" then
		local g = if n < 12 then 3 else 4
		pz.grid = g
		pz.tile = 4.2
		local span = g * 4.8
		pz.tiles = {}
		for a = 0, g - 1 do
			for b = 0, g - 1 do
				table.insert(pz.tiles, { x = rm.cx - span / 2 + (a + 0.5) * 4.8, z = rm.cz - span / 2 + (b + 0.5) * 4.8 })
			end
		end
		local len = math.clamp(3 + math.floor(n / 6), 3, 7)
		pz.seq = {}
		local last = 0
		for _ = 1, len do
			local t = math.floor(rng() * #pz.tiles) + 1
			if t == last then
				t = t % #pz.tiles + 1
			end
			table.insert(pz.seq, t)
			last = t
		end
		-- The plate that plays the sequence, between the door and the tiles.
		pz.plate = { x = ex + ix * 5, z = ez + iz * 5 }
	elseif sub == "braziers" then
		pz.linked = n >= 11
		pz.braziers = {}
		local px, pzz = -iz, ix
		for q = 1, 4 do
			local o = (q - 2.5) * 6.5
			table.insert(pz.braziers, { x = rm.cx + px * o, z = rm.cz + pzz * o })
		end
		pz.target, pz.start = {}, {}
		repeat
			for q = 1, 4 do
				pz.target[q] = rng() < 0.5
				pz.start[q] = rng() < 0.5
			end
			local same = true
			local lit = 0
			for q = 1, 4 do
				if pz.target[q] ~= pz.start[q] then
					same = false
				end
				if pz.target[q] then
					lit += 1
				end
			end
		until not same and lit > 0
	elseif sub == "statues" then
		local count = if n < 14 then 3 else 4
		pz.linked = n >= 11
		pz.statues = {}
		local px, pzz = -iz, ix
		for q = 1, count do
			local o = (q - (count + 1) / 2) * 7
			table.insert(pz.statues, { x = rm.cx + px * o + ix * 2, z = rm.cz + pzz * o + iz * 2 })
		end
		-- Each must look at the marked door (the way out): the nearest of its four ways.
		pz.target = {}
		for q, st in pz.statues do
			local dx, dz = gx - st.x, gz - st.z
			-- Facing f: 0 = -z, 1 = +x, 2 = +z, 3 = -x.
			local f = if math.abs(dx) > math.abs(dz) then (if dx > 0 then 1 else 3) else (if dz > 0 then 2 else 0)
			pz.target[q] = f
		end
		repeat
			pz.start = {}
			for q = 1, count do
				pz.start[q] = math.floor(rng() * 4)
			end
		until (Depths.statueMoves(pz) or 0) >= 2
	elseif sub == "block" then
		pz.size = 5
		pz.tile = 5
		pz.ox, pz.oz = rm.cx - 2 * 5, rm.cz - 2 * 5 -- tile (1, 1)'s middle
		for _ = 1, 400 do
			local used = {}
			local function free(): { number }
				while true do
					local c = { math.floor(rng() * 5) + 1, math.floor(rng() * 5) + 1 }
					local key = c[1] * 10 + c[2]
					if not used[key] then
						used[key] = true
						return c
					end
				end
			end
			pz.pillars = {}
			for _ = 1, 2 + math.floor(rng() * 3) do
				table.insert(pz.pillars, free())
			end
			pz.block = free()
			pz.plate = free()
			local moves = Depths.blockMoves(pz)
			if moves and moves >= 3 then
				break
			end
		end
	end
end

-- The fewest turns that solve the statues from their start (nil if none: never, as made).
function Depths.statueMoves(pz: any): number?
	local count = #pz.statues
	local function key(st: { number }): number
		local k = 0
		for q = 1, count do
			k = k * 4 + st[q]
		end
		return k
	end
	local goal = key(pz.target)
	local seen = { [key(pz.start)] = 0 }
	local queue = { table.clone(pz.start) }
	local head = 1
	while head <= #queue do
		local st = queue[head]
		head += 1
		local d = seen[key(st)]
		if key(st) == goal then
			return d
		end
		for q = 1, count do
			local nx = Depths.turnStatue(pz, st, q)
			local k = key(nx)
			if seen[k] == nil then
				seen[k] = d + 1
				table.insert(queue, nx)
			end
		end
	end
	return nil
end
-- Turning statue q a quarter turn (on deeper floors its neighbour turns with it).
function Depths.turnStatue(pz: any, st: { number }, q: number): { number }
	local nx = table.clone(st)
	nx[q] = (nx[q] + 1) % 4
	if pz.linked and q < #nx then
		nx[q + 1] = (nx[q + 1] + 1) % 4
	end
	return nx
end
-- Lighting brazier q (on deeper floors its neighbours flip too).
function Depths.flipBrazier(pz: any, lit: { boolean }, q: number): { boolean }
	local nx = table.clone(lit)
	nx[q] = not nx[q]
	if pz.linked then
		if q > 1 then
			nx[q - 1] = not nx[q - 1]
		end
		if q < #nx then
			nx[q + 1] = not nx[q + 1]
		end
	end
	return nx
end
-- The fewest pushes that get the block onto its plate (nil if it can't be done). You walk round
-- the 5 x 5 floor freely (and the ring round it); a push moves the block a tile away from you.
function Depths.blockMoves(pz: any): number?
	local N = pz.size
	local pillar = {}
	for _, c in pz.pillars do
		pillar[c[1] * 10 + c[2]] = true
	end
	local function inGrid(i: number, j: number): boolean
		return i >= 1 and j >= 1 and i <= N and j <= N
	end
	-- Can you walk from (ai, aj) to (bi, bj) with the block at (ki, kj)? (The ring round the grid
	-- is open floor.)
	local function reach(ai: number, aj: number, bi: number, bj: number, ki: number, kj: number): boolean
		local seen = { [ai * 10 + aj] = true }
		local queue = { { ai, aj } }
		local head = 1
		while head <= #queue do
			local c = queue[head]
			head += 1
			if c[1] == bi and c[2] == bj then
				return true
			end
			for _, s in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local ni, nj = c[1] + s[1], c[2] + s[2]
				if ni >= 0 and nj >= 0 and ni <= N + 1 and nj <= N + 1 and not seen[ni * 10 + nj] and not pillar[ni * 10 + nj] and not (ni == ki and nj == kj) then
					seen[ni * 10 + nj] = true
					table.insert(queue, { ni, nj })
				end
			end
		end
		return false
	end
	local start = pz.block
	if start[1] == pz.plate[1] and start[2] == pz.plate[2] then
		return 0
	end
	-- States: the block's tile and the tile you stand on after the push (behind it).
	local seen: { [number]: number } = {}
	local queue = {}
	-- (You start anywhere in the ring: (0, 0).)
	table.insert(queue, { start[1], start[2], 0, 0, 0 })
	seen[start[1] * 1000 + start[2] * 100] = 0
	local head = 1
	while head <= #queue do
		local st = queue[head]
		head += 1
		local ki, kj, pi, pj, d = st[1], st[2], st[3], st[4], st[5]
		for _, s in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local behindI, behindJ = ki - s[1], kj - s[2]
			local toI, toJ = ki + s[1], kj + s[2]
			if inGrid(toI, toJ) and not pillar[toI * 10 + toJ] and behindI >= 0 and behindJ >= 0 and behindI <= N + 1 and behindJ <= N + 1 and not pillar[behindI * 10 + behindJ] and reach(pi, pj, behindI, behindJ, ki, kj) then
				if toI == pz.plate[1] and toJ == pz.plate[2] then
					return d + 1
				end
				local key = toI * 1000 + toJ * 100 + ki * 10 + kj
				if seen[key] == nil then
					seen[key] = d + 1
					table.insert(queue, { toI, toJ, ki, kj, d + 1 })
				end
			end
		end
	end
	return nil
end
-- A block tile's middle (world).
function Depths.blockTile(pz: any, i: number, j: number): (number, number)
	return pz.ox + (i - 1) * pz.tile, pz.oz + (j - 1) * pz.tile
end

-- Whether a puzzle's state solves it. state: levers { pulled order }, tiles { stepped order },
-- braziers { lit }, statues { facing }, block { i, j }.
function Depths.solved(pz: any, state: any): boolean
	if pz.kind == "levers" then
		if #state ~= #pz.order then
			return false
		end
		for q = 1, #pz.order do
			if state[q] ~= pz.order[q] then
				return false
			end
		end
		return true
	elseif pz.kind == "tiles" then
		if #state ~= #pz.seq then
			return false
		end
		for q = 1, #pz.seq do
			if state[q] ~= pz.seq[q] then
				return false
			end
		end
		return true
	elseif pz.kind == "braziers" then
		for q = 1, #pz.target do
			if state[q] ~= pz.target[q] then
				return false
			end
		end
		return true
	elseif pz.kind == "statues" then
		for q = 1, #pz.target do
			if state[q] ~= pz.target[q] then
				return false
			end
		end
		return true
	elseif pz.kind == "block" then
		return state[1] == pz.plate[1] and state[2] == pz.plate[2]
	end
	return false
end

-- ---------------------------------------------------------------------------------------------
-- Getting caught. state: what the client knows of its own run ({ flood = { [room id] = t0 },
-- chase = t0, open = { [gate id] = true } }). Returns why (Depths.CAUGHT) or nil.

local function onSeg(px: number, pz: number, x: number, z: number, dx: number, dz: number, len: number, w: number): boolean
	-- (A plate len along (dx, dz) and w across, its middle at (x, z).)
	local ax, az = px - x, pz - z
	local u = ax * dx + az * dz
	local v = -ax * dz + az * dx
	return math.abs(u) < len / 2 and math.abs(v) < w / 2 + 0.3
end

function Depths.caught(fl: Floor, x: number, y: number, z: number, t: number, state: any?): string?
	local rm = Depths.roomAt(fl, x, z)
	if not rm then
		return if y < Y - 4 then "fell" else nil
	end
	local st = state or {}
	-- (Up on a low wall in the guardian's hall: fine. Feet height over the floor.)
	local up = y - Y
	for _, fd in fl.floods do
		if fd.room == rm.id then
			local since = st.flood and st.flood[rm.id]
			local level = Depths.waterLevel(fd, if since then t - since else nil)
			if since and y < level - 0.2 then
				return "water"
			end
		end
	end
	for _, pit in fl.pits do
		if pit.room == rm.id and x > pit.x0 and x < pit.x1 and z > pit.z0 and z < pit.z1 and y < pit.y then
			return pit.kind
		end
	end
	if up > 6 then
		return nil
	end
	for _, sp in fl.spikes do
		if sp.room == rm.id and up < 2.5 and onSeg(x, z, sp.x, sp.z, sp.dx, sp.dz, sp.len, sp.w) and spikeUp(fl, sp, t) then
			return "spikes"
		end
	end
	for _, b in fl.blades do
		if b.room == rm.id then
			local bx, by, bz = Depths.bladeAt(b, t)
			local du, dv
			if b.axis == "x" then
				du, dv = math.abs(z - bz), math.abs(x - bx)
			else
				du, dv = math.abs(x - bx), math.abs(z - bz)
			end
			if du < 1.6 and dv < 3.2 and math.abs(y + 2.5 - by) < 3.2 then
				return "blade"
			end
		end
	end
	for _, j in fl.jets do
		if j.room == rm.id and up < 9 and onSeg(x, z, j.x, j.z, j.dx, j.dz, 3, WALK_W) and jetOn(fl, j, t) then
			return "fire"
		end
	end
	for _, d in fl.drops do
		if d.room == rm.id and (x - d.x) ^ 2 + (z - d.z) ^ 2 < Depths.DROP_R ^ 2 and up < 6 and dropHits(fl, d, t) then
			return "rock"
		end
	end
	for _, g in fl.guards do
		if g.room == rm.id then
			local gx, gz, gyaw = Depths.guardAt(g, t)
			local dx, dz = x - gx, z - gz
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 2.5 then
				return "guard"
			end
			if d < g.see then
				local fx, fz = -math.sin(gyaw), -math.cos(gyaw)
				if (dx * fx + dz * fz) / d > math.cos(g.cone) then
					-- (Not when a pillar stands between you.)
					local hidden = false
					for _, pl in rm.pillars or {} do
						-- Distance from the pillar's middle to the line of sight.
						local lx, lz = x - gx, z - gz
						local q = math.clamp(((pl[1] - gx) * lx + (pl[2] - gz) * lz) / (d * d), 0, 1)
						local cx, cz = gx + lx * q, gz + lz * q
						if (cx - pl[1]) ^ 2 + (cz - pl[2]) ^ 2 < 2.6 * 2.6 then
							hidden = true
						end
					end
					if not hidden then
						return "guard"
					end
				end
			end
		end
	end
	local ch = fl.chase
	if ch and ch.room == rm.id and st.chase then
		local front = Depths.chaseFront(ch, t - st.chase)
		if front then
			local at = if ch.alongX then x else z
			if (at - front) * ch.dir < 1 then
				return Depths.GUARDIANS[ch.who].catch
			end
		end
	end
	return nil
end

Depths.CAUGHT = {
	fell = "You fell into the dark!",
	water = "The water dragged you under!",
	spikes = "Spikes!",
	fire = "Burnt!",
	guard = "The guard caught you!",
	lava = "Into the lava!",
	crystals = "You fell onto the crystals!",
	mire = "The mire swallowed you!",
	gears = "You fell into the gears!",
	stars = "You fell into the stars!",
	blade = "Cut down by a swinging blade!",
	rock = "Crushed by a falling rock!",
	colossus = "The Bone Colossus caught you!",
	flood = "The flood swept you away!",
	surge = "The lava surge caught you!",
}

return Depths
