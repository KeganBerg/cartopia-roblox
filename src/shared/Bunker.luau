--!strict
-- Bunker 9 (Kegan's approved plan, 2026-12-18: "secrets galore", every secret's prize unique and
-- OP): a Cold War civil defence bunker under Gull Island, out in the countryside lake.
--
-- The chain (shared/SideQuests "bunker"; a rumour in the Warp menu is the only hint, Places):
--   1. Gull Island's old boathouse: a steel hatch in its floor, STATION 9, three code dials. A
--      note by it: the masts on the hills still broadcast.
--   2-4. Three old radio masts on the hills each read out a three-figure code, at its own hour
--      only (dawn, dusk, midnight: Bunker.MASTS, server/Bunker listens for you there).
--   5. The codes open the hatch; a ladder down into the dark (client/Bunker).
--   6. Level 1, no power: two fuel cans (the stores, the bunk room) into the generator, then pull
--      its starter. The lights come on, the stair door unlocks.
--   7. Level 2: the power to Level 3 is cut. Fix the wiring in the junction room (a board of
--      cable tiles to turn: Bunker.WIRE, client/Popups/Bunker) and its floor hatch opens.
--   8. Level 3: the command room's door takes a four-figure code; the four watch officers each
--      left one figure on a note somewhere on Level 2 (Bunker.NOTES).
--   9. The command room: two launch keys, too far apart for one person... unless you're quick
--      (both within KEY_WINDOW seconds). The silo door rolls open.
--   10. The missile silo: down its stairs, the Iron Curtain where a missile stood. The prize
--      (Kegan's: the Iron Curtain (137 PI), the Static aura (x1.8), 600,000 coins, 6,000 gems,
--      the Code Breaker title).
--
-- The island (shared/Landscape.ISLAND) is out in the water: swim, or drive the ice in winter.
-- The bunker lies deep under it (Y1..Y3 and the silo), below the terrain's shell, so the hatch
-- and its ladder take you down and up (a fade, client/Bunker), not a shaft through the ground.
--
-- Frame: the bunker's and the island's pieces are in world-aligned space round the island's
-- middle (u = x - ISLAND.x, v = z - ISLAND.z, y the world's). Each mast's in its own frame (u
-- across, v out of the hut's door, y over its ground).
--
-- Plain arithmetic: shared/SideQuests, server/Bunker, client/Bunker, client/Popups/Bunker, the
-- tests and the preview tools share it. Pieces are QuestProps-style (n, s, u, y, v, w, h, d, c,
-- m, rx/ry/rz, t, solid, text, light, tier ("far" | "near" | "fine"), tag).

local env = (getfenv(1) :: any)
local function shared(name: string): any
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Landscape = shared("Landscape")
local CampQuests = shared("CampQuests")
local Baked = shared("Baked")

local Bunker = {}

export type Piece = { [string]: any }

Bunker.NAME = "Bunker 9"
Bunker.CAR = "ironcurtain"
Bunker.CAR_NAME = "Iron Curtain"
Bunker.ISLAND = Landscape.ISLAND
local IX, IZ = Landscape.ISLAND.x, Landscape.ISLAND.z
Bunker.WATER = Landscape.WATER

-- The levels' floors (world y) and their rooms' height.
Bunker.Y1, Bunker.Y2, Bunker.Y3 = -100, -122, -144
Bunker.ROOM_H = 10
Bunker.SILO = { u = 46, v = 62, r = 13, floor = -172, top = -128 }
Bunker.REACH = 7 -- studs (3D) from a thing to use it (the server checks)
Bunker.NEAR = 420 -- the island and the bunker are built within this (flat) of the island
Bunker.FINE = 140 -- the island's and the bunker's small things within this
Bunker.MAST_NEAR = 700 -- a mast's whole lattice within this
Bunker.MAST_FAR = 2600 -- its plain shape within this
Bunker.LISTEN = 40 -- studs (flat) from a mast's hut you hear its broadcast
Bunker.KEY_WINDOW = 5 -- seconds between the two launch keys

-- The quest's state keys (server/SideQuests mark; a key > 0 is a flag of its name).
Bunker.HEARD = { "BunkerA", "BunkerB", "BunkerC" }
Bunker.HATCH_KEY = "BunkerHatch"
Bunker.CAN_KEYS = { "bunker.can1", "bunker.can2" }
Bunker.FUEL_KEY = "bunker.fuel"
Bunker.POWER_KEY = "BunkerPower"
Bunker.WIRED_KEY = "BunkerWired"
Bunker.CMD_KEY = "BunkerCmd"
Bunker.SILO_KEY = "BunkerSilo"
-- Their letters in the player's Bunker attribute (server/Bunker), for the client.
Bunker.LETTERS = ({
	BunkerA = "a",
	BunkerB = "b",
	BunkerC = "c",
	BunkerHatch = "h",
	["bunker.can1"] = "1",
	["bunker.can2"] = "2",
	["bunker.fuel"] = "f",
	BunkerPower = "p",
	BunkerWired = "w",
	BunkerCmd = "d",
	BunkerSilo = "s",
} :: { [string]: string })
function Bunker.encode(state: { [string]: number }?): string
	local out = {}
	for key, letter in Bunker.LETTERS do
		if state and (state[key] or 0) > 0 then
			table.insert(out, letter)
		end
	end
	table.sort(out)
	return table.concat(out)
end
function Bunker.has(attr: any, key: string): boolean
	return type(attr) == "string" and string.find(attr, Bunker.LETTERS[key], 1, true) ~= nil
end

local HALF_PI = math.pi / 2

-- ---------------------------------------------------------------------------------------------
-- The masts: on three hills round the countryside, each reading out its code over its hut's
-- loudspeaker at its own hour (a window of the day's phase: shared/Game/clock.dayPhase, 0 noon,
-- 0.25 dusk, 0.5 midnight, 0.75 dawn; a day is 20 minutes).

export type Mast = { id: string, letter: string, name: string, at: { number }, hour: string, from: number, to: number, code: { number }, words: string }
Bunker.MASTS = {
	{ id = "ridge", letter = "A", name = "Ridge Mast", at = { 1940, -3900 }, hour = "dawn", from = 0.72, to = 0.8, code = { 4, 7, 2 }, words = "FOUR... SEVEN... TWO" },
	{ id = "crow", letter = "B", name = "Crow Hill Mast", at = { -4180, 140 }, hour = "dusk", from = 0.22, to = 0.3, code = { 9, 1, 6 }, words = "NINE... ONE... SIX" },
	{ id = "south", letter = "C", name = "Southwood Mast", at = { -780, 4180 }, hour = "midnight", from = 0.46, to = 0.54, code = { 3, 8, 5 }, words = "THREE... EIGHT... FIVE" },
} :: { Mast }

-- Whether mast k is on the air at day phase p.
function Bunker.onAir(k: number, p: number): boolean
	local m = Bunker.MASTS[k]
	local f = p % 1
	return f >= m.from and f < m.to
end
-- Minutes until mast k next goes on the air at day phase p (0 while on it).
function Bunker.minutesUntil(k: number, p: number): number
	if Bunker.onAir(k, p) then
		return 0
	end
	local m = Bunker.MASTS[k]
	return ((m.from - p) % 1) * 20
end
function Bunker.codeText(k: number): string
	local c = Bunker.MASTS[k].code
	return `{c[1]}{c[2]}{c[3]}`
end

-- Each mast's spot (its hut's door, on the ground, facing out of it toward the world's middle,
-- where the roads are): the nearest clear ground to its hill top.
local mastSpots: { any }? = nil
function Bunker.mastSpots(): { any }
	if mastSpots then
		return mastSpots
	end
	-- (Worked out once at publish: shared/Baked.)
	local out = Baked.get("bunkermasts", function(): { any }
		local spots = {}
		for _, m in Bunker.MASTS do
			local x, z = m.at[1], m.at[2]
			local yaw = math.atan2(-x, -z)
			table.insert(spots, CampQuests.wild(x, z, 16, yaw))
		end
		return spots
	end)
	mastSpots = out
	return out
end

-- ---------------------------------------------------------------------------------------------
-- The island and the bunker: world-aligned round the island's middle.

function Bunker.toWorld(u: number, v: number): (number, number)
	return IX + u, IZ + v
end
function Bunker.toLocal(x: number, z: number): (number, number)
	return x - IX, z - IZ
end
function Bunker.groundAt(u: number, v: number): number
	return Landscape.sample(IX + u, IZ + v).h
end

-- The boathouse on the island's west shore (toward the bridge), its deck at BOAT_Y: the land end
-- at u = -6 (its door, facing the island's middle), the water end at -30 (open over the slip).
Bunker.BOAT = { u0 = -30, u1 = -6, v0 = -7, v1 = 7, y = 2.4 }
Bunker.HATCH = { u = -11, v = 2.6 } -- on the deck
Bunker.PANEL = { u = -11, v = 5.6 } -- the code dials, on a post by the hatch

-- Where the ladder comes down on Level 1, and where it puts you back up (by the hatch).
Bunker.DOWN = { u = 0, v = -1.5, y = Bunker.Y1 }
Bunker.UP = { u = -8.5, v = 2.6, y = Bunker.BOAT.y }

-- ---- Rooms ----------------------------------------------------------------------------------

export type Room = { id: string, name: string, f: number, u0: number, u1: number, v0: number, v1: number }
Bunker.ROOMS = {
	-- Level 1.
	{ id = "ladder", name = "", f = 1, u0 = -6, u1 = 6, v0 = -6, v1 = 6 },
	{ id = "hall1", name = "", f = 1, u0 = -4, u1 = 4, v0 = 6, v1 = 46 },
	{ id = "stores", name = "STORES", f = 1, u0 = -22, u1 = -4, v0 = 14, v1 = 30 },
	{ id = "bunks", name = "QUARTERS", f = 1, u0 = 4, u1 = 24, v0 = 14, v1 = 32 },
	{ id = "gen", name = "GENERATOR", f = 1, u0 = -14, u1 = 14, v0 = 46, v1 = 70 },
	{ id = "stair1", name = "STAIRS", f = 1, u0 = 14, u1 = 24, v0 = 56, v1 = 70 },
	-- Level 2.
	{ id = "stair2", name = "", f = 2, u0 = 14, u1 = 24, v0 = 56, v1 = 70 },
	{ id = "hall2", name = "", f = 2, u0 = -30, u1 = 14, v0 = 58, v1 = 66 },
	{ id = "radio", name = "RADIO", f = 2, u0 = -30, u1 = -8, v0 = 66, v1 = 84 },
	{ id = "mess", name = "MESS", f = 2, u0 = -8, u1 = 14, v0 = 66, v1 = 84 },
	{ id = "maps", name = "MAP ROOM", f = 2, u0 = -30, u1 = -8, v0 = 40, v1 = 58 },
	{ id = "wash", name = "WASHROOM", f = 2, u0 = -8, u1 = 14, v0 = 44, v1 = 58 },
	{ id = "junction", name = "JUNCTION", f = 2, u0 = -46, u1 = -30, v0 = 50, v1 = 74 },
	-- Level 3.
	{ id = "stair3", name = "", f = 3, u0 = -46, u1 = -30, v0 = 50, v1 = 74 },
	{ id = "hall3", name = "", f = 3, u0 = -30, u1 = 0, v0 = 58, v1 = 66 },
	{ id = "command", name = "COMMAND", f = 3, u0 = 0, u1 = 30, v0 = 48, v1 = 76 },
	{ id = "passage", name = "", f = 3, u0 = 30, u1 = 33.4, v0 = 59, v1 = 65 },
} :: { Room }
Bunker.roomById = {} :: { [string]: Room }
for _, r in Bunker.ROOMS do
	Bunker.roomById[r.id] = r
end
function Bunker.floorY(f: number): number
	return if f == 1 then Bunker.Y1 elseif f == 2 then Bunker.Y2 else Bunker.Y3
end

-- The doorways: a gap in the wall line at u (axis "u") or v (axis "v") on floor f, from..to along
-- it. A door (tag) closes some: the stair door (opens with the power), the command door (its code),
-- the silo door (the launch keys).
export type Way = { f: number, axis: string, at: number, from: number, to: number, door: string? }
Bunker.WAYS = {
	{ f = 1, axis = "v", at = 6, from = -2, to = 2 },
	{ f = 1, axis = "u", at = -4, from = 20, to = 24 },
	{ f = 1, axis = "u", at = 4, from = 20, to = 24 },
	{ f = 1, axis = "v", at = 46, from = -2, to = 2 },
	{ f = 1, axis = "u", at = 14, from = 60, to = 64, door = "stair" },
	{ f = 2, axis = "u", at = 14, from = 60, to = 64 },
	{ f = 2, axis = "v", at = 66, from = -21, to = -17 },
	{ f = 2, axis = "v", at = 66, from = 1, to = 5 },
	{ f = 2, axis = "v", at = 58, from = -21, to = -17 },
	{ f = 2, axis = "v", at = 58, from = 1, to = 5 },
	{ f = 2, axis = "u", at = -30, from = 60, to = 64 },
	{ f = 3, axis = "u", at = -30, from = 60, to = 64 },
	{ f = 3, axis = "u", at = 0, from = 59.5, to = 64.5, door = "cmd" },
	{ f = 3, axis = "u", at = 30, from = 59.5, to = 64.5, door = "silo" },
	{ f = 3, axis = "u", at = 33.4, from = 59, to = 65 },
} :: { Way }
Bunker.DOOR_H = 8

-- The holes between the levels (a ladder down each): Level 1's stairs to Level 2, the junction's
-- floor hatch (opens once the wiring's fixed) to Level 3.
Bunker.SHAFTS = {
	{ from = 1, u = 19, v = 66, w = 4 },
	{ from = 2, u = -38, v = 69, w = 4, hatch = true },
}

-- Things to use (the server checks you're within REACH of each, in 3D).
Bunker.CANS = { { u = -18.5, v = 27.4, y = Bunker.Y1 }, { u = 20.5, v = 29.6, y = Bunker.Y1 } }
Bunker.GEN = { u = 0, v = 61, y = Bunker.Y1 } -- its control panel, in front of it
Bunker.WIRE_AT = { u = -44.6, v = 62, y = Bunker.Y2 } -- the junction board, on the west wall
Bunker.KEYPAD = { u = -2.5, v = 65.4, y = Bunker.Y3 } -- the command door's keypad, in the corridor
Bunker.KEYS = { { u = 5, v = 51, y = Bunker.Y3 }, { u = 25, v = 51, y = Bunker.Y3 } }
Bunker.CAR_AT = { u = Bunker.SILO.u, v = Bunker.SILO.v, y = Bunker.SILO.floor }

-- The command door's code, and the four officers' notes (one figure each) round Level 2.
Bunker.CMD_CODE = { 1, 9, 6, 2 }
Bunker.NOTES = {
	{ room = "radio", who = "Sgt. Abernathy", nth = "FIRST", u = -27, v = 79, y = Bunker.Y2 + 3.2, face = "u+" },
	{ room = "mess", who = "Cpl. Duda", nth = "SECOND", u = 10.67, v = 81.8, y = Bunker.Y2 + 4.6, face = "u-" },
	{ room = "maps", who = "Lt. Marsh", nth = "THIRD", u = -12, v = 40.54, y = Bunker.Y2 + 5, face = "v+" },
	{ room = "wash", who = "Pvt. Okafor", nth = "FOURTH", u = 3, v = 44.6, y = Bunker.Y2 + 5.2, face = "v+" },
}

-- Whether a point (world) is in the bunker: under the island, from Level 1's ceiling down to the
-- silo's floor.
function Bunker.inside(x: number, y: number, z: number): boolean
	local u, v = x - IX, z - IZ
	return y < Bunker.Y1 + Bunker.ROOM_H + 4 and y > Bunker.SILO.floor - 8 and u > -50 and u < 62 and v > -10 and v < 90
end
-- Which level a point's on (1, 2, 3, 4 the silo below Level 3) or nil.
function Bunker.levelAt(x: number, y: number, z: number): number?
	if not Bunker.inside(x, y, z) then
		return nil
	end
	if y > Bunker.Y1 - 6 then
		return 1
	elseif y > Bunker.Y2 - 6 then
		return 2
	elseif y > Bunker.Y3 - 6 then
		return 3
	end
	return 4
end

-- ---------------------------------------------------------------------------------------------
-- The wiring board: COLS x ROWS cable tiles, each with ends out of some of its sides (N, E, S, W
-- = 1, 2, 4, 8 at no turn), turned a quarter at a time (clockwise). Power comes in on the west of
-- row IN and must reach the east of row OUT. The board starts as START; any turns that join them
-- do.

Bunker.WIRE = {
	cols = 5,
	rows = 4,
	inRow = 2,
	outRow = 3,
	-- Each tile's ends (at turn 0), row by row (top first).
	tiles = {
		{ 2 + 4, 4 + 2, 2 + 8, 8 + 4, 1 + 4 },
		{ 2 + 8, 1 + 8, 2 + 4 + 8, 1 + 4, 8 + 4 },
		{ 1 + 2, 2 + 8, 1 + 2 + 4, 1 + 2, 2 + 8 },
		{ 1 + 4, 8 + 1, 2 + 8, 1 + 2 + 4 + 8, 4 + 8 },
	},
	-- How many quarter turns each starts at.
	start = {
		{ 1, 0, 2, 3, 0 },
		{ 1, 3, 2, 0, 1 },
		{ 0, 2, 1, 3, 3 },
		{ 2, 1, 0, 0, 1 },
	},
}
local DIRS = { { 1, -1, 0 }, { 2, 0, 1 }, { 4, 1, 0 }, { 8, 0, -1 } } -- bit, row step, col step
local OPP = { [1] = 4, [2] = 8, [4] = 1, [8] = 2 }
-- A tile's ends after t quarter turns clockwise.
function Bunker.ends(mask: number, t: number): number
	local m = mask
	for _ = 1, t % 4 do
		local w = bit32.band(m, 8) ~= 0
		m = bit32.band(bit32.lshift(m, 1), 15)
		if w then
			m = bit32.bor(m, 1)
		end
	end
	return m
end
-- Which tiles the power reaches with turns `turns` (rows of quarter turns), and whether it gets
-- out on the east of OUT.
function Bunker.powered(turns: { { number } }): ({ { boolean } }, boolean)
	local W = Bunker.WIRE
	local lit: { { boolean } } = {}
	for r = 1, W.rows do
		lit[r] = table.create(W.cols, false)
	end
	local function endsAt(r: number, c: number): number
		local t = turns[r] and turns[r][c]
		return Bunker.ends(W.tiles[r][c], if type(t) == "number" then math.floor(t) else 0)
	end
	if bit32.band(endsAt(W.inRow, 1), 8) == 0 then
		return lit, false
	end
	local queue = { { W.inRow, 1 } }
	lit[W.inRow][1] = true
	local out = false
	while #queue > 0 do
		local at = table.remove(queue) :: { number }
		local r, c = at[1], at[2]
		local e = endsAt(r, c)
		if r == W.outRow and c == W.cols and bit32.band(e, 2) ~= 0 then
			out = true
		end
		for _, d in DIRS do
			if bit32.band(e, d[1]) ~= 0 then
				local nr, nc = r + d[2], c + d[3]
				if nr >= 1 and nr <= W.rows and nc >= 1 and nc <= W.cols and not lit[nr][nc] then
					if bit32.band(endsAt(nr, nc), OPP[d[1]]) ~= 0 then
						lit[nr][nc] = true
						table.insert(queue, { nr, nc })
					end
				end
			end
		end
	end
	return lit, out
end

-- The way through (row, col, the ends it must join), and the turns that make it: the board as
-- it looks once fixed (drawn on the junction board in the world after the wiring's done).
Bunker.WIRE.path = { { 2, 1, 2 + 8 }, { 2, 2, 8 + 1 }, { 1, 2, 4 + 2 }, { 1, 3, 8 + 2 }, { 1, 4, 8 + 4 }, { 2, 4, 1 + 4 }, { 3, 4, 1 + 2 }, { 3, 5, 8 + 2 } }
do
	local W = Bunker.WIRE
	local solved = {}
	for r = 1, W.rows do
		solved[r] = table.clone(W.start[r])
	end
	for _, p in W.path do
		for t = 0, 3 do
			if bit32.band(Bunker.ends(W.tiles[p[1]][p[2]], t), p[3]) == p[3] then
				solved[p[1]][p[2]] = t
				break
			end
		end
	end
	W.solved = solved
end

-- ---------------------------------------------------------------------------------------------
-- The quest's spots (shared/SideQuests "bunker"): { x, y, z }.

function Bunker.spots(): { [string]: any }
	local function at(u: number, v: number, y: number): any
		local x, z = Bunker.toWorld(u, v)
		return { x = x, y = y, z = z }
	end
	local out: { [string]: any } = {
		hatch = at(Bunker.HATCH.u, Bunker.HATCH.v, Bunker.BOAT.y),
		gen = at(Bunker.GEN.u, Bunker.GEN.v - 4, Bunker.Y1),
		wire = at(Bunker.WIRE_AT.u + 4, Bunker.WIRE_AT.v, Bunker.Y2),
		cmd = at(-6, 62, Bunker.Y3),
		keys = at(15, 53, Bunker.Y3),
		car = at(Bunker.CAR_AT.u, Bunker.CAR_AT.v, Bunker.CAR_AT.y),
	}
	out.masts = Bunker.mastSpots()
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Pieces.

local CONCRETE = "#8a8c86"
local FLOOR = "#6f726c"
local CEIL = "#9b9c95"
local DADO = "#56684f" -- the walls' lower half: military green
local UPPER = "#d9d3bf" -- and upper: cream
local STRIPE = "#9b2f22"
local STEEL = "#5d6670"
local DARK = "#2c3136"
local RUST = "#7a4b2a"
local YELLOW = "#f2c230"
local WOOD = "#6b4f36"
local OLD_WOOD = "#7d6b56"
local CEILING_DARK = "#6c6d67" -- inside the shafts between the levels

-- A piece list with helpers: add(...) and beam(p0, p1, ...) (a block from one point to another).
local function list(): ({ Piece }, (n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?) -> Piece)
	local out: { Piece } = {}
	local function add(n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?): Piece
		local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, tier = "near" }
		for k, x in (o or {}) :: { [string]: any } do
			p[k] = x
		end
		table.insert(out, p)
		return p
	end
	return out, add
end
-- A beam from (u0, y0, v0) to (u1, y1, v1), t thick: a block along its own y, turned to the line.
local function beamOf(add: any, n: string, u0: number, y0: number, v0: number, u1: number, y1: number, v1: number, t: number, c: string, o: { [string]: any }?): Piece
	local du, dy, dv = u1 - u0, y1 - y0, v1 - v0
	local len = math.sqrt(du * du + dy * dy + dv * dv)
	local rz = math.acos(math.clamp(dy / len, -1, 1))
	local ry = math.atan2(dv, -du)
	local p = add(n, "Block", (u0 + u1) / 2, (y0 + y1) / 2, (v0 + v1) / 2, t, len, t, c, o)
	p.ry, p.rz = ry, rz
	return p
end
Bunker._beam = beamOf
-- The turn (ry) that faces a part's front (its lettering) along +u, -u, +v or -v.
local FACE = { ["u+"] = -HALF_PI, ["u-"] = HALF_PI, ["v+"] = math.pi, ["v-"] = 0 }
Bunker.FACE = FACE

-- ---- The island ------------------------------------------------------------------------------

function Bunker.islandPieces(): { Piece }
	local out, add = list()
	local B = Bunker.BOAT
	local Y = B.y
	local mid = (B.v0 + B.v1) / 2
	local len, wid = B.u1 - B.u0, B.v1 - B.v0
	local cu = (B.u0 + B.u1) / 2
	-- Stilts down into the ground and the lake bed, under the deck's edges and middle.
	for k = 0, 6 do
		local u = B.u0 + 1 + k * (len - 2) / 6
		for _, v in { B.v0 + 0.6, B.v1 - 0.6 } do
			local g = math.min(Bunker.groundAt(u, v), Bunker.WATER - 1)
			local bottom = g - 3
			add("Stilt", "Cylinder", u, (Y - 0.4 + bottom) / 2, v, Y - 0.4 - bottom, 0.9, 0.9, OLD_WOOD, { m = "Wood", rz = HALF_PI, solid = true, tier = "far" })
		end
	end
	-- The deck: planks on the land half, and walkways down both sides of the slip.
	local SLIP = 3 -- the slip's half width
	local landEnd = -17
	add("Deck", "Block", (landEnd + B.u1) / 2, Y - 0.3, mid, B.u1 - landEnd, 0.6, wid, OLD_WOOD, { m = "WoodPlanks", solid = true, tier = "far" })
	for _, side in { -1, 1 } do
		local w = wid / 2 - SLIP
		add("Walkway", "Block", (B.u0 + landEnd) / 2, Y - 0.3, mid + side * (SLIP + w / 2), landEnd - B.u0, 0.6, w, OLD_WOOD, { m = "WoodPlanks", solid = true, tier = "far" })
	end
	-- The concrete pad round the hatch (newer than the boathouse: someone poured it).
	add("Pad", "Block", Bunker.HATCH.u, Y + 0.05, Bunker.HATCH.v - 0.4, 7, 0.1, 6.4, "#8d8f8a", { m = "Concrete", solid = true })
	-- The hatch: a round steel lid on a collar, a wheel on top, STATION 9 stencilled by it.
	local hu, hv = Bunker.HATCH.u, Bunker.HATCH.v
	add("HatchCollar", "Cylinder", hu, Y + 0.25, hv, 0.4, 3.8, 3.8, STEEL, { m = "DiamondPlate", rz = HALF_PI, solid = true })
	add("HatchLid", "Cylinder", hu, Y + 0.55, hv, 0.25, 3.3, 3.3, "#6d7780", { m = "Metal", rz = HALF_PI, solid = true, tag = "hatch" })
	add("HatchWheel", "Cylinder", hu, Y + 0.85, hv, 0.18, 1.6, 1.6, "#a83224", { m = "Metal", rz = HALF_PI, tag = "hatch" })
	add("HatchHub", "Cylinder", hu, Y + 0.92, hv, 0.2, 0.5, 0.5, DARK, { m = "Metal", rz = HALF_PI, tag = "hatch" })
	for k = 0, 2 do
		local a = k / 3 * math.pi
		add("Spoke", "Block", hu, Y + 0.85 + 0.12, hv, 1.5, 0.12, 0.14, "#a83224", { m = "Metal", ry = a, tag = "hatch", tier = "fine" })
	end
	add("Stencil", "Block", hu, Y + 0.11, hv - 2.6, 3.4, 0.9, 0.02, "#8d8f8a", { rx = HALF_PI, text = "STATION 9", tc = "#e0c341", ts = "none", font = "Oswald", pad = 0.04 })
	-- The dark shaft under the lid once it's open (a black disc just under it).
	add("Shaft", "Cylinder", hu, Y + 0.12, hv, 0.05, 3.0, 3.0, "#050607", { rz = HALF_PI, tag = "shaft", t = 1 })
	-- The code dials on their post: a steel box, three windows, a cage lamp over it.
	local pu, pv = Bunker.PANEL.u, Bunker.PANEL.v
	add("PanelPost", "Block", pu, Y + 1.6, pv + 0.5, 0.4, 3.2, 0.4, STEEL, { m = "Metal", solid = true })
	add("PanelBox", "Block", pu, Y + 3.2, pv + 0.25, 1.8, 1.4, 0.5, "#4b5a48", { m = "Metal", solid = true })
	for k = 1, 3 do
		add("DialWindow", "Block", pu - 0.9 + k * 0.45, Y + 3.25, pv, 0.34, 0.5, 0.04, "#151a16", { m = "Glass" })
	end
	add("PanelLabel", "Block", pu, Y + 2.7, pv - 0.01, 1.6, 0.3, 0.02, "#4b5a48", { text = "A   B   C", tc = "#e8e2c6", ts = "none", font = "Oswald", pad = 0.02, tier = "fine" })
	add("Note", "Block", pu, Y + 1.9, pv + 0.3 - 0.02, 0.9, 1.1, 0.02, "#efe9d4", { ry = 0.08, text = "THE MASTS\nSTILL TALK", tc = "#2a2a2a", ts = "none", font = "PermanentMarker", pad = 0.06 })

	-- The boathouse: plank walls on three sides (the water end open), a gabled tin roof.
	local WALL_H = 9
	local function wallU(u: number, v0: number, v1: number, gap: { number }?)
		-- A wall across u (along v) from v0 to v1, with a door gap.
		local segs = { { v0, v1 } }
		if gap then
			segs = { { v0, gap[1] }, { gap[2], v1 } }
			add("Lintel", "Block", u, Y + 7.5, (gap[1] + gap[2]) / 2, 0.4, 3, gap[2] - gap[1], OLD_WOOD, { m = "WoodPlanks", solid = true, tier = "far" })
		end
		for _, s in segs do
			add("Wall", "Block", u, Y + WALL_H / 2, (s[1] + s[2]) / 2, 0.4, WALL_H, s[2] - s[1], OLD_WOOD, { m = "WoodPlanks", solid = true, tier = "far" })
		end
	end
	local function wallV(v: number, u0: number, u1: number)
		add("Wall", "Block", (u0 + u1) / 2, Y + WALL_H / 2, v, u1 - u0, WALL_H, 0.4, OLD_WOOD, { m = "WoodPlanks", solid = true, tier = "far" })
		-- Battens up its outside every 2 studs.
		for u = u0 + 1, u1 - 1, 2 do
			add("Batten", "Block", u, Y + WALL_H / 2, v + (if v > 0 then 0.25 else -0.25), 0.3, WALL_H, 0.12, "#5e4f40", { m = "Wood", tier = "fine" })
		end
	end
	wallU(B.u1, B.v0, B.v1, { -2, 2 })
	wallV(B.v0 + 0.2, B.u0, B.u1)
	wallV(B.v1 - 0.2, B.u0, B.u1)
	-- The door hangs open off one hinge.
	add("Door", "Block", B.u1 + 1.8, Y + 3.6, 2.4, 0.25, 7, 3.8, "#5a4836", { m = "WoodPlanks", ry = 1.1, solid = true })
	-- The gables: steps of planks up to the ridge at both ends.
	for _, u in { B.u0, B.u1 } do
		for k = 0, 4 do
			local h = 0.8
			local half = wid / 2 * (1 - k / 5)
			add("Gable", "Block", u, Y + WALL_H + h / 2 + k * h, mid, 0.4, h, half * 2, OLD_WOOD, { m = "WoodPlanks", solid = true, tier = "far" })
		end
	end
	-- The roof: two corrugated slopes, rusted, a ridge cap, a few panels missing over the slip.
	local rise = 4
	local slope = math.atan2(rise, wid / 2)
	local run = math.sqrt(rise * rise + (wid / 2) ^ 2) + 0.8
	for _, side in { -1, 1 } do
		add("Roof", "Block", cu + 0.5, Y + WALL_H + rise / 2 + 0.1, mid + side * wid / 4, len + 3, 0.25, run, "#8a5a3a", { m = "CorrodedMetal", rx = side * slope, solid = true, tier = "far" })
	end
	add("Ridge", "Block", cu + 0.5, Y + WALL_H + rise + 0.15, mid, len + 3.2, 0.3, 0.9, "#6b4a33", { m = "CorrodedMetal", tier = "far" })
	-- A rowboat in the slip, low in the water (or frozen in).
	add("Boat", "Block", -24, Bunker.WATER + 0.3, mid, 7, 1, 2.4, "#3f6b7a", { m = "Wood" })
	add("BoatBow", "Wedge", -28.3, Bunker.WATER + 0.3, mid, 2.4, 1, 1.6, "#3f6b7a", { m = "Wood", ry = HALF_PI })
	add("BoatSeat", "Block", -24, Bunker.WATER + 0.75, mid, 0.6, 0.15, 2.2, "#8b6b4a", { m = "Wood" })
	add("Oar", "Block", -23, Bunker.WATER + 0.95, mid + 0.6, 5, 0.12, 0.3, "#b38b5d", { m = "Wood", ry = 0.15, tier = "fine" })
	-- Inside: a workbench, an oil drum, coiled rope, a life ring on the wall, a cage lamp.
	add("Bench", "Block", -9, Y + 1.6, B.v0 + 1.4, 5, 0.3, 2, WOOD, { m = "Wood", solid = true })
	for _, du in { -2.2, 2.2 } do
		add("BenchLeg", "Block", -9 + du, Y + 0.75, B.v0 + 1.4, 0.3, 1.5, 1.8, WOOD, { m = "Wood" })
	end
	add("Vice", "Block", -10.8, Y + 2, B.v0 + 1.2, 0.8, 0.6, 0.6, "#3f5a7a", { m = "Metal", tier = "fine" })
	add("Toolbox", "Block", -7.8, Y + 2.05, B.v0 + 1.5, 1.4, 0.6, 0.7, "#c0392b", { m = "Metal", tier = "fine" })
	add("Drum", "Cylinder", -14.5, Y + 1.5, B.v0 + 1.4, 3, 2, 2, "#3e5a3a", { m = "Metal", rz = HALF_PI, solid = true })
	add("DrumRim", "Cylinder", -14.5, Y + 3.0, B.v0 + 1.4, 0.1, 2.05, 2.05, "#2e4230", { m = "Metal", rz = HALF_PI, tier = "fine" })
	for k = 0, 2 do
		add("Rope", "Cylinder", -8, Y + 0.12 + k * 0.22, B.v1 - 1.6, 0.22, 1.8 - k * 0.3, 1.8 - k * 0.3, "#b99b6b", { m = "Fabric", rz = HALF_PI, tier = "fine" })
	end
	add("LifeRing", "Cylinder", -15, Y + 4.5, B.v1 - 0.45, 0.3, 2, 2, "#e8542f", { m = "SmoothPlastic", ry = HALF_PI, tier = "fine" })
	add("LifeHole", "Cylinder", -15, Y + 4.5, B.v1 - 0.4, 0.32, 1.1, 1.1, OLD_WOOD, { m = "WoodPlanks", ry = HALF_PI, tier = "fine" })
	-- (Hung from a tie beam across the walls' tops.)
	add("TieBeam", "Block", -11, Y + WALL_H + 0.2, mid, 0.4, 0.4, wid, OLD_WOOD, { m = "Wood" })
	add("LampRod", "Block", -11, Y + WALL_H - 0.15, mid, 0.08, 0.4, 0.08, DARK, { m = "Metal" })
	add("Lamp", "Ball", -11, Y + WALL_H - 0.75, mid, 0.7, 0.7, 0.7, "#ffd27a", { m = "Neon", light = { colour = "#ffcf85", range = 14, brightness = 0.7 } })
	add("LampCage", "Cylinder", -11, Y + WALL_H - 0.35, mid, 0.3, 0.9, 0.9, DARK, { m = "Metal", rz = HALF_PI })

	-- Round the island: a MoD sign, two vent stacks (the bunker breathing), rocks, a flagpole.
	local g = function(u: number, v: number): number
		return Bunker.groundAt(u, v)
	end
	local su, sv = -3, -14
	for _, dv in { -1.6, 1.6 } do
		add("SignPost", "Block", su, g(su, sv + dv) + 1.8, sv + dv, 0.3, 4, 0.3, OLD_WOOD, { m = "Wood" })
	end
	add("Sign", "Block", su - 0.2, g(su, sv) + 3.2, sv, 4.4, 2, 0.15, "#e9e4d4", { ry = FACE["u-"], text = "MINISTRY OF DEFENCE\nNO LANDING", tc = "#a3241b", ts = "none", font = "Oswald", pad = 0.12 })
	for k, at in { { 8, 3 }, { 12, -4 } } do
		local u, v = at[1], at[2]
		local gy = g(u, v)
		add("Vent", "Cylinder", u, gy + 1.4, v, 2.8, 1.4, 1.4, "#7f8780", { m = "Metal", rz = HALF_PI, solid = true })
		add("VentCap", "Cylinder", u, gy + 3.0, v, 0.5, 2.6, 2.6, "#6f7770", { m = "Metal", rz = HALF_PI })
		add("VentGrille", "Cylinder", u, gy + 2.6, v, 0.4, 1.5, 1.5, "#1d2124", { m = "Metal", rz = HALF_PI, tier = "fine" })
		add("VentBase", "Block", u, gy + 0.1, v, 2.4, 0.4, 2.4, "#8d8f8a", { m = "Concrete" })
		if k == 1 then
			add("VentRust", "Cylinder", u, gy + 0.6, v, 0.6, 1.45, 1.45, RUST, { m = "CorrodedMetal", rz = HALF_PI, tier = "fine" })
		end
	end
	for k, at in { { 18, 14, 2.4 }, { 22, -10, 1.8 }, { -2, 20, 2 }, { 24, 4, 1.4 }, { 6, -22, 2.2 } } do
		local u, v, r = at[1], at[2], at[3]
		add("Rock", "Ball", u, g(u, v) + r * 0.25, v, r * 1.3, r * 0.8, r, if k % 2 == 0 then "#8d8a84" else "#a19d96", { m = "Slate", solid = true, ry = k })
	end
	local fu, fv = 4, 8
	add("Flagpole", "Cylinder", fu, g(fu, fv) + 7, fv, 14, 0.35, 0.35, "#c9ccc8", { m = "Metal", rz = HALF_PI, tier = "far" })
	add("Flag", "Block", fu + 1.6, g(fu, fv) + 12.6, fv, 3, 1.8, 0.06, "#5b6b52", { m = "Fabric", ry = 0.2 })
	add("FlagTear", "Wedge", fu + 3.4, g(fu, fv) + 12.9, fv, 0.06, 1.2, 0.8, "#5b6b52", { m = "Fabric", rx = math.pi, ry = 0.2, tier = "fine" })
	-- Pines (the towns' own: client/TownTrees), on the island's crown.
	for _, at in { { 10, 11, 1.1 }, { 15, -6, 0.9 }, { -1, 15, 1.0 }, { 4, -15, 1.15 }, { 18, 4, 0.8 } } do
		local u, v = at[1], at[2]
		add("Pine", "Model", u, g(u, v), v, 1, 1, 1, "#2e5a35", { tree = "pine", sc = at[3], ry = u + v })
	end
	return out
end

-- ---- A mast ----------------------------------------------------------------------------------

-- Its tower over the hut's back, the hut, the loudspeaker, the board saying when it's on the air.
-- (Mast frame: u across, v out of the hut's door, y over the ground at the spot.)
Bunker.MAST_H = 46
Bunker.HUT = { u = 0, v = -4, w = 9, d = 7, h = 6 } -- the hut's middle and size
Bunker.HORN = { u = 4.8, v = 1.2, y = 7.4 } -- the loudspeaker's mouth
function Bunker.mastPieces(k: number, ground: ((u: number, v: number) -> number)?): { Piece }
	local m = Bunker.MASTS[k]
	local out, add = list()
	local gy = function(u: number, v: number): number
		return if ground then ground(u, v) else 0
	end
	local H = Bunker.MAST_H
	local tu, tv = 0, -16 -- the tower's middle, behind the hut
	local B0, B1 = 3.2, 0.9 -- its half width at the foot and the top
	local BANDS = 8
	local function corner(su: number, sv: number, y: number): (number, number, number)
		local b = B0 + (B1 - B0) * y / H
		return tu + su * b, y, tv + sv * b
	end
	local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	-- Its footings.
	for _, c in CORNERS do
		local u, _, v = corner(c[1], c[2], 0)
		add("Footing", "Block", u, gy(u, v) + 0.2, v, 1.6, 1.6, 1.6, "#8d8f8a", { m = "Concrete", solid = true, tier = "far" })
	end
	-- The legs, in red and white bands (the far shape: one beam each).
	for _, c in CORNERS do
		local u0, _, v0 = corner(c[1], c[2], 0)
		local u1, _, v1 = corner(c[1], c[2], H)
		beamOf(add, "LegFar", u0, 0, v0, u1, H, v1, 0.5, "#d9d9d4", { m = "Metal", tier = "faronly" })
		for b = 0, BANDS - 1 do
			local ya, yb = b * H / BANDS, (b + 1) * H / BANDS
			local ua, _, va = corner(c[1], c[2], ya)
			local ub, _, vb = corner(c[1], c[2], yb)
			beamOf(add, "Leg", ua, ya, va, ub, yb, vb, 0.42, if b % 2 == 0 then "#c8342b" else "#eeeeea", { m = "Metal", solid = b == 0 })
		end
	end
	-- Each face's lattice: a rung at every band, a diagonal across it (alternating ways).
	for f = 1, 4 do
		local a, b = CORNERS[f], CORNERS[f % 4 + 1]
		for band = 1, BANDS do
			local y = band * H / BANDS
			local ua, _, va = corner(a[1], a[2], y)
			local ub, _, vb = corner(b[1], b[2], y)
			beamOf(add, "Rung", ua, y, va, ub, y, vb, 0.16, "#bcbcb6", { m = "Metal" })
			local y0 = (band - 1) * H / BANDS
			local flip = (band + f) % 2 == 0
			local pa = { corner(a[1], a[2], if flip then y0 else y) }
			local pb = { corner(b[1], b[2], if flip then y else y0) }
			beamOf(add, "Brace", pa[1], pa[2], pa[3], pb[1], pb[2], pb[3], 0.12, "#a9a9a3", { m = "Metal", tier = "fine" })
		end
	end
	-- The top: a platform, the aerials (dipoles across), the red warning lamp.
	add("Platform", "Block", tu, H + 0.15, tv, B1 * 2 + 1.2, 0.3, B1 * 2 + 1.2, "#7d858c", { m = "DiamondPlate", tier = "far" })
	add("Mast", "Cylinder", tu, H + 4, tv, 8, 0.3, 0.3, "#d9d9d4", { m = "Metal", rz = HALF_PI, tier = "far" })
	for d = 0, 2 do
		local y = H + 2 + d * 2.4
		-- (A cross of two rods through the mast.)
		add("Dipole", "Block", tu, y, tv, 5 - d * 1.2, 0.12, 0.12, "#e2e2dc", { m = "Metal", tier = "fine" })
		add("Dipole", "Block", tu, y + 0.13, tv, 0.12, 0.12, 5 - d * 1.2, "#e2e2dc", { m = "Metal", tier = "fine" })
	end
	add("WarnLamp", "Ball", tu, H + 8.3, tv, 0.9, 0.9, 0.9, "#ff2a1a", { m = "Neon", tag = "blink", tier = "far" })
	add("Dish", "Cylinder", tu + B1 + 0.4, H * 0.7, tv, 0.3, 2.6, 2.6, "#d0d3d6", { m = "Metal", ry = -HALF_PI, rz = HALF_PI + 0.4, tier = "fine" })
	-- Guy wires out to three anchors.
	for g = 0, 2 do
		local a = g / 3 * math.pi * 2 + 0.4
		local au, av = tu + math.sin(a) * 26, tv + math.cos(a) * 26
		local fy = gy(au, av)
		beamOf(add, "Guy", tu, H * 0.66, tv, au, fy + 0.6, av, 0.12, "#3a3f44", { m = "Metal", tier = "far" })
		add("Anchor", "Block", au, fy + 0.3, av, 1.4, 0.8, 1.4, "#8d8f8a", { m = "Concrete", solid = true })
	end
	-- The hut: concrete, a flat roof, an open door (dark inside), a window, the radio inside.
	local hut = Bunker.HUT
	local hy = gy(hut.u, hut.v)
	local hw, hd, hh = hut.w, hut.d, hut.h
	add("HutFloor", "Block", hut.u, hy + 0.2, hut.v, hw - 0.1, 0.8, hd - 0.1, "#8d8f8a", { m = "Concrete", solid = true, tier = "far" })
	add("HutBack", "Block", hut.u, hy + hh / 2, hut.v - hd / 2 + 0.3, hw, hh, 0.6, "#a4a196", { m = "Concrete", solid = true, tier = "far" })
	for _, side in { -1, 1 } do
		add("HutSide", "Block", hut.u + side * (hw / 2 - 0.3), hy + hh / 2, hut.v, 0.6, hh, hd, "#a4a196", { m = "Concrete", solid = true, tier = "far" })
	end
	-- The front wall: the door (left), a window (right).
	local fv = hut.v + hd / 2 - 0.3
	add("HutFront", "Block", hut.u - 3.85, hy + hh / 2, fv, 1.3, hh, 0.6, "#a4a196", { m = "Concrete", solid = true, tier = "far" })
	add("HutFront", "Block", hut.u + 1.6, hy + hh / 2, fv, 5.8, hh, 0.6, "#a4a196", { m = "Concrete", solid = true, tier = "far" })
	add("HutOver", "Block", hut.u - 2.0, hy + hh - 0.6, fv, 2.4, 1.2, 0.6, "#a4a196", { m = "Concrete", solid = true, tier = "far" })
	add("HutDark", "Block", hut.u - 2.0, hy + 2.6, fv - 0.32, 2.4, 4.6, 0.05, "#0f1112", { tier = "far" })
	add("HutWindow", "Block", hut.u + 2.2, hy + 3.4, fv + 0.31, 2.4, 1.6, 0.05, "#1d2a33", { m = "Glass", t = 0.2 })
	add("HutSill", "Block", hut.u + 2.2, hy + 2.5, fv + 0.45, 2.8, 0.2, 0.4, "#8d8f8a", { m = "Concrete" })
	add("HutRoof", "Block", hut.u, hy + hh + 0.25, hut.v, hw + 0.8, 0.5, hd + 0.8, "#6f716b", { m = "Concrete", solid = true, tier = "far" })
	add("Stain", "Block", hut.u + 3.8, hy + hh - 1.4, fv + 0.31, 0.6, 2.6, 0.02, "#6f6a5c", { m = "Concrete", tier = "fine" })
	-- The board on its front: which mast, when it broadcasts.
	add("Board", "Block", hut.u + 1.6, hy + 5.15, fv + 0.32, 5.2, 1.3, 0.06, "#2f3b2c", { m = "Metal", ry = math.pi, text = `{string.upper(m.name)}\nON AIR AT {string.upper(m.hour)}`, tc = "#f2e9c8", ts = "none", font = "Oswald", pad = 0.06 })
	add("Letter", "Block", hut.u - 3.85, hy + 4.6, fv + 0.32, 1.1, 1.1, 0.06, YELLOW, { m = "SmoothPlastic", ry = math.pi, text = m.letter, tc = "#1a1a1a", ts = "none", font = "Oswald", pad = 0.08 })
	-- The radio set inside, its dial glowing, on a desk.
	add("Desk", "Block", hut.u - 1, hy + 1.6, hut.v - 1.8, 4, 0.3, 1.8, WOOD, { m = "Wood", solid = true })
	add("Radio", "Block", hut.u - 1, hy + 2.6, hut.v - 2.1, 3, 1.7, 1.1, "#4b5a48", { m = "Metal" })
	add("RadioDial", "Block", hut.u - 1.6, hy + 2.8, hut.v - 1.53, 1.1, 0.5, 0.04, "#ffcf6b", { m = "Neon", tier = "fine" })
	add("RadioGrille", "Block", hut.u - 0.2, hy + 2.5, hut.v - 1.53, 0.9, 0.9, 0.04, "#1a1d1a", { m = "Fabric", tier = "fine" })
	-- The loudspeaker on its pole by the door, pointing out.
	local horn = Bunker.HORN
	add("HornPole", "Cylinder", horn.u, gy(horn.u, horn.v) + horn.y / 2 + 0.6, horn.v - 1.2, horn.y + 1.4, 0.3, 0.3, STEEL, { m = "Metal", rz = HALF_PI })
	add("Horn", "Cylinder", horn.u, gy(horn.u, horn.v) + horn.y, horn.v - 0.6, 1.4, 0.7, 0.7, "#8b938b", { m = "Metal", ry = HALF_PI })
	add("HornMouth", "Cylinder", horn.u, gy(horn.u, horn.v) + horn.y, horn.v + 0.25, 0.3, 1.6, 1.6, "#8b938b", { m = "Metal", ry = HALF_PI, tag = "horn" })
	add("HornIn", "Cylinder", horn.u, gy(horn.u, horn.v) + horn.y, horn.v + 0.3, 0.3, 1.2, 1.2, "#1a1d1a", { m = "Metal", ry = HALF_PI, tier = "fine" })
	-- A fence round it all, half fallen.
	for k = 0, 13 do
		local a = k / 14 * math.pi * 2
		local r = 21
		local u, v = math.sin(a) * r, -10 + math.cos(a) * r
		if math.abs(u) > 4 or v < 0 then
			local lean = if k % 5 == 2 then 0.5 else 0
			add("FencePost", "Block", u, gy(u, v) + 1.8, v, 0.3, 3.6, 0.3, "#6f6a60", { m = "Metal", rz = lean })
			if k % 5 ~= 2 then
				local a2 = (k + 1) / 14 * math.pi * 2
				local u2, v2 = math.sin(a2) * r, -10 + math.cos(a2) * r
				if math.abs(u2) > 4 or v2 < 0 then
					beamOf(add, "FenceWire", u, gy(u, v) + 3.2, v, u2, gy(u2, v2) + 3.2, v2, 0.08, "#8a8a84", { m = "Metal", tier = "fine" })
					beamOf(add, "FenceWire", u, gy(u, v) + 1.8, v, u2, gy(u2, v2) + 1.8, v2, 0.08, "#8a8a84", { m = "Metal", tier = "fine" })
				end
			end
		end
	end
	return out
end

-- ---- The bunker ------------------------------------------------------------------------------

-- A room's walls (each room draws its own, inside its box, half a stud thick: neighbours' walls
-- meet face to face), floor, ceiling, door frames, its name stencilled by its doorways.
local function roomShell(add: any, r: Room)
	local Y = Bunker.floorY(r.f)
	local H = Bunker.ROOM_H
	local T = 0.5
	local cu, cv = (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
	local W, D = r.u1 - r.u0, r.v1 - r.v0
	-- Floor and ceiling, each split round a shaft's hole: the floor round a shaft down from this
	-- level, the ceiling round one coming down into it from the level above.
	local function slab(name: string, y: number, from: number, colour: string)
		local hole = nil
		for _, s in Bunker.SHAFTS do
			if s.from == from and s.u > r.u0 and s.u < r.u1 and s.v > r.v0 and s.v < r.v1 then
				hole = s
			end
		end
		if not hole then
			add(name, "Block", cu, y, cv, W, 1, D, colour, { m = "Concrete", solid = true })
			return
		end
		local s = hole
		local h = s.w / 2
		-- (Four slabs round the hole.)
		add(name, "Block", (r.u0 + s.u - h) / 2, y, cv, s.u - h - r.u0, 1, D, colour, { m = "Concrete", solid = true })
		add(name, "Block", (s.u + h + r.u1) / 2, y, cv, r.u1 - s.u - h, 1, D, colour, { m = "Concrete", solid = true })
		add(name, "Block", s.u, y, (r.v0 + s.v - h) / 2, s.w, 1, s.v - h - r.v0, colour, { m = "Concrete", solid = true })
		add(name, "Block", s.u, y, (s.v + h + r.v1) / 2, s.w, 1, r.v1 - s.v - h, colour, { m = "Concrete", solid = true })
	end
	slab("Floor", Y - 0.5, r.f, FLOOR)
	slab("Ceiling", Y + H + 0.5, r.f - 1, CEIL)
	-- The shaft's walls, from this room's ceiling up to the floor above: a closed concrete tube
	-- round the ladder (nobody steps off it into the gap between the levels).
	for _, s in Bunker.SHAFTS do
		if s.from == r.f - 1 and s.u > r.u0 and s.u < r.u1 and s.v > r.v0 and s.v < r.v1 then
			local y0, y1 = Y + H + 1, Bunker.floorY(s.from) - 1
			local h, t = s.w / 2, 0.4
			local ym, hh = (y0 + y1) / 2, y1 - y0
			add("ShaftWall", "Block", s.u - h - t / 2, ym, s.v, t, hh, s.w + t * 2, CEILING_DARK, { m = "Concrete", solid = true })
			add("ShaftWall", "Block", s.u + h + t / 2, ym, s.v, t, hh, s.w + t * 2, CEILING_DARK, { m = "Concrete", solid = true })
			add("ShaftWall", "Block", s.u, ym, s.v - h - t / 2, s.w, hh, t, CEILING_DARK, { m = "Concrete", solid = true })
			add("ShaftWall", "Block", s.u, ym, s.v + h + t / 2, s.w, hh, t, CEILING_DARK, { m = "Concrete", solid = true })
		end
	end
	-- Walls: along each side, split round doorways.
	local function side(axis: string, at: number, a0: number, a1: number, inward: number)
		local gaps = {}
		for _, w in Bunker.WAYS do
			if w.f == r.f and w.axis == axis and math.abs(w.at - at) < 0.01 and w.to > a0 and w.from < a1 then
				table.insert(gaps, w)
			end
		end
		table.sort(gaps, function(a, b)
			return a.from < b.from
		end)
		local segs = {}
		local p = a0
		for _, g in gaps do
			if g.from > p then
				table.insert(segs, { p, g.from })
			end
			p = g.to
		end
		if p < a1 then
			table.insert(segs, { p, a1 })
		end
		local wc = at + inward * T / 2 -- the wall's middle line
		local function block(n: string, a: number, b: number, y0: number, y1: number, c: string, m: string, o: { [string]: any }?, proud: number?)
			local mid, len = (a + b) / 2, b - a
			local opts: { [string]: any } = { m = m, solid = true }
			for k, x in (o or {}) :: { [string]: any } do
				opts[k] = x
			end
			-- (proud: how far it stands out of the wall's room side, as a skirting board.)
			-- (Its back kept a hair in front of the wall's, so the two never share a face.)
			local t = if proud then T + proud - 0.04 else T
			local at2 = if proud then at + inward * (0.04 + t / 2) else wc
			if axis == "u" then
				add(n, "Block", at2, Y + (y0 + y1) / 2, mid, t, y1 - y0, len, c, opts)
			else
				add(n, "Block", mid, Y + (y0 + y1) / 2, at2, len, y1 - y0, t, c, opts)
			end
		end
		for _, s in segs do
			-- (A sliver no longer than the wall is thick is the corner of the wall it meets.)
			if s[2] - s[1] <= T + 0.01 then
				continue
			end
			block("Dado", s[1], s[2], 0, 4, DADO, "SmoothPlastic")
			block("Stripe", s[1], s[2], 4, 4.3, STRIPE, "SmoothPlastic", { solid = false })
			block("WallUp", s[1], s[2], 4.3, H, UPPER, "SmoothPlastic")
			-- (A skirting line at the foot, darker.)
			block("Skirt", s[1] + 0.03, s[2] - 0.03, 0, 0.4, "#3c4838", "SmoothPlastic", { solid = false, tier = "fine" }, 0.12)
		end
		for _, g in gaps do
			-- Over the doorway, and its steel frame (on this side).
			block("Lintel", g.from, g.to, Bunker.DOOR_H, H, UPPER, "SmoothPlastic")
			local fc = at + inward * (T + 0.1)
			for _, e in { g.from, g.to } do
				if axis == "u" then
					add("Jamb", "Block", fc, Y + Bunker.DOOR_H / 2, e, 0.3, Bunker.DOOR_H, 0.5, STEEL, { m = "Metal" })
				else
					add("Jamb", "Block", e, Y + Bunker.DOOR_H / 2, fc, 0.5, Bunker.DOOR_H, 0.3, STEEL, { m = "Metal" })
				end
			end
			if axis == "u" then
				add("Head", "Block", fc, Y + Bunker.DOOR_H + 0.25, (g.from + g.to) / 2, 0.3, 0.5, g.to - g.from + 0.5, STEEL, { m = "Metal" })
			else
				add("Head", "Block", (g.from + g.to) / 2, Y + Bunker.DOOR_H + 0.25, fc, g.to - g.from + 0.5, 0.5, 0.3, STEEL, { m = "Metal" })
			end
			-- Hazard stripes on the floor across the doorway (this room's half).
			for k = 0, 3 do
				local a = g.from + (k + 0.5) * (g.to - g.from) / 4
				local fu, fv
				if axis == "u" then
					fu, fv = at + inward * 0.6, a
				else
					fu, fv = a, at + inward * 0.6
				end
				add("Hazard", "Block", fu, Y + 0.02, fv, if axis == "u" then 1.2 else 0.5, 0.04, if axis == "u" then 0.5 else 1.2, if k % 2 == 0 then YELLOW else "#1b1b1b", { m = "SmoothPlastic", ry = 0.6, tier = "fine" })
			end
		end
	end
	side("u", r.u0, r.v0, r.v1, 1)
	side("u", r.u1, r.v0, r.v1, -1)
	side("v", r.v0, r.u0, r.u1, 1)
	side("v", r.v1, r.u0, r.u1, -1)
	-- Pipes and a cable tray along the ceiling, the long way.
	local long = if W > D then "u" else "v"
	local inset = 1.3
	if long == "u" then
		add("Pipe", "Cylinder", cu, Y + H - 0.6, r.v0 + inset, W - 0.2, 0.5, 0.5, "#7c8a92", { m = "Metal" })
		add("Pipe", "Cylinder", cu, Y + H - 0.6, r.v0 + inset + 0.8, W - 0.2, 0.35, 0.35, "#a0522d", { m = "Metal", tier = "fine" })
		add("Tray", "Block", cu, Y + H - 0.4, r.v1 - inset, W - 0.2, 0.2, 1, "#5b636a", { m = "DiamondPlate", tier = "fine" })
	else
		add("Pipe", "Cylinder", r.u0 + inset, Y + H - 0.6, cv, D - 0.2, 0.5, 0.5, "#7c8a92", { m = "Metal", ry = HALF_PI })
		add("Pipe", "Cylinder", r.u0 + inset + 0.8, Y + H - 0.6, cv, D - 0.2, 0.35, 0.35, "#a0522d", { m = "Metal", ry = HALF_PI, tier = "fine" })
		add("Tray", "Block", r.u1 - inset, Y + H - 0.4, cv, 1, 0.2, D - 0.2, "#5b636a", { m = "DiamondPlate", tier = "fine" })
	end
	-- Ceiling lamps: a strip light every so often along the long way (white with the power on),
	-- and one red emergency lamp over the way in (lit while the power's off).
	local n = math.max(1, math.floor((if long == "u" then W else D) / 14 + 0.5))
	for k = 1, n do
		local t = (k - 0.5) / n
		local lu = if long == "u" then r.u0 + t * W else cu
		local lv = if long == "v" then r.v0 + t * D else cv
		add("LampHousing", "Block", lu, Y + H - 0.12, lv, if long == "u" then 4.4 else 1.1, 0.25, if long == "u" then 1.1 else 4.4, "#cfd2cf", { m = "Metal" })
		add("Lamp", "Block", lu, Y + H - 0.3, lv, if long == "u" then 4 else 0.6, 0.12, if long == "u" then 0.6 else 4, "#3a3d40", { m = "SmoothPlastic", tag = `lamp:{r.f}`, light = { colour = "#eef4ff", range = 26, brightness = 0.9 } })
	end
	add("RedLamp", "Ball", r.u0 + 1.2, Y + H - 0.8, r.v0 + 1.2, 0.7, 0.7, 0.7, "#5a1010", { m = "SmoothPlastic", tag = `red:{r.f}`, light = { colour = "#ff3b2a", range = 22, brightness = 1.1 } })
	add("RedCage", "Cylinder", r.u0 + 1.2, Y + H - 0.35, r.v0 + 1.2, 0.3, 1, 1, DARK, { m = "Metal", rz = HALF_PI })
end

-- A sign on a wall, facing into the room (face: "u+" faces +u ...), its words in stencil.
local function sign(add: any, u: number, y: number, v: number, w: number, h: number, face: string, text: string, bg: string?, tc: string?, o: { [string]: any }?): Piece
	local opts: { [string]: any } = { ry = FACE[face], text = text, tc = tc or "#1b1b1b", ts = "none", font = "Oswald", pad = 0.06 }
	for k, x in (o or {}) :: { [string]: any } do
		opts[k] = x
	end
	return add("Sign", "Block", u, y, v, w, h, 0.06, bg or YELLOW, opts)
end

-- A ladder from y0 up to y1 at (u, v), its rungs across u or v (across), a climbable truss
-- (unseen) behind the drawn one.
local function ladder(add: any, u: number, v: number, y0: number, y1: number, across: string)
	local len = y1 - y0
	for _, side in { -0.75, 0.75 } do
		add("LadderRail", "Block", if across == "u" then u + side else u, y0 + len / 2, if across == "v" then v + side else v, 0.18, len, 0.18, "#8b949b", { m = "Metal" })
	end
	for y = y0 + 0.8, y1 - 0.2, 1 do
		-- (None inside a floor or ceiling slab it passes.)
		local inSlab = false
		for f = 1, 3 do
			local fy = Bunker.floorY(f)
			if (y > fy - 1.1 and y < fy + 0.1) or (y > fy + Bunker.ROOM_H - 0.1 and y < fy + Bunker.ROOM_H + 1.1) then
				inSlab = true
			end
		end
		if inSlab then
			continue
		end
		add("Rung", "Block", u, y, v, if across == "u" then 1.5 else 0.12, 0.12, if across == "v" then 1.5 else 0.12, "#a7b0b6", { m = "Metal", tier = "fine" })
	end
	add("Truss", "Truss", u, y0 + len / 2, v, 2, len, 2, "#8b949b", { solid = true, t = 1 })
end

-- Shelving: a steel rack (four posts, three shelves) with things on it.
local function rack(add: any, u: number, Y: number, v: number, along: string, len: number, seed: number)
	local w, d = if along == "u" then len else 1.6, if along == "v" then len else 1.6
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			add("RackPost", "Block", u + a * (w / 2 - 0.1), Y + 3.2, v + b * (d / 2 - 0.1), 0.2, 6.4, 0.2, "#56606a", { m = "Metal" })
		end
	end
	for s = 0, 2 do
		local sy = Y + 0.6 + s * 2.2
		add("Shelf", "Block", u, sy, v, w, 0.12, d, "#6a737c", { m = "Metal", solid = true })
		-- Tins and boxes along it.
		local n = math.floor(len / 1.2)
		for k = 1, n do
			local t = (k - 0.5) / n - 0.5
			local pu = if along == "u" then u + t * len else u
			local pv = if along == "v" then v + t * len else v
			local kind = (seed + k * 7 + s * 3) % 5
			if kind == 0 or kind == 3 then
				add("Tin", "Cylinder", pu, sy + 0.5, pv, 0.9, 0.7, 0.7, if kind == 0 then "#9aa3a8" else "#b4483a", { m = "Metal", rz = HALF_PI, tier = "fine" })
			elseif kind == 1 then
				add("Box", "Block", pu, sy + 0.55, pv, 0.95, 0.95, 0.95, "#9c7b52", { m = "Cardboard", tier = "fine" })
			elseif kind == 2 then
				add("Crate", "Block", pu, sy + 0.45, pv, 1, 0.8, 1.1, "#4d5d40", { m = "Wood", tier = "fine" })
			end
		end
	end
end

-- A fuel can (jerry can): red, a handle and a spout.
local function jerry(add: any, u: number, y: number, v: number, tag: string, ry: number?)
	add("Jerry", "Block", u, y + 0.9, v, 1.2, 1.8, 0.6, "#b3261e", { m = "Metal", tag = tag, ry = ry })
	add("JerryRib", "Block", u, y + 0.9, v, 1.25, 0.25, 0.65, "#8e1d17", { m = "Metal", tag = tag, ry = ry, tier = "fine" })
	add("JerryHandle", "Block", u, y + 1.95, v, 0.9, 0.25, 0.25, "#8e1d17", { m = "Metal", tag = tag, ry = ry })
	add("JerryCap", "Cylinder", u + 0.4, y + 1.95, v, 0.3, 0.3, 0.3, "#2a2a2a", { m = "Metal", tag = tag, ry = ry, rz = HALF_PI, tier = "fine" })
end

-- A console desk: a sloped panel of lights and switches on a steel body.
local function console(add: any, u: number, Y: number, v: number, face: string, w: number, seed: number)
	local ry = FACE[face]
	local fu, fv = 0, 0
	if face == "u+" then
		fu = 1
	elseif face == "u-" then
		fu = -1
	elseif face == "v+" then
		fv = 1
	else
		fv = -1
	end
	local along = if fu ~= 0 then "v" else "u"
	local bw, bd = if along == "u" then w else 2.2, if along == "v" then w else 2.2
	add("Console", "Block", u, Y + 1.5, v, bw, 3, bd, "#5f6b5c", { m = "Metal", solid = true })
	-- (The sloped top in its own frame: across it local x, tipped back so its front edge, toward
	-- the operator, is the low one; its lights sit on it, turned with it.)
	local TILT = -0.45
	local tu, tY, tv = u + fu * 0.2, Y + 3.25, v + fv * 0.2
	local function onTop(x: number, y: number, z: number): (number, number, number)
		local c, s = math.cos(TILT), math.sin(TILT)
		local y1, z1 = y * c - z * s, y * s + z * c
		local cr, sr = math.cos(ry), math.sin(ry)
		return tu + x * cr + z1 * sr, tY + y1, tv - x * sr + z1 * cr
	end
	add("ConsoleTop", "Block", tu, tY, tv, w + 0.1, 0.5, 1.8, "#4c5649", { m = "Metal", ry = ry, rx = TILT })
	local n = math.floor(w / 0.8)
	for k = 1, n do
		local t = (k - 0.5) / n - 0.5
		local lu, ly, lv = onTop(t * w, 0.25 + 0.07, 0.35)
		local col = ({ "#ff5a3c", "#ffd24a", "#7dff8a", "#6fd3ff", "#ffffff" })[(seed + k) % 5 + 1]
		add("Light", "Block", lu, ly, lv, 0.22, 0.22, 0.22, col, { m = "Neon", ry = ry, rx = TILT, tier = "fine", tag = "blinky" })
	end
	add("Screen", "Block", u - fu * 0.6, Y + 4.4, v - fv * 0.6, if along == "u" then math.min(w - 0.6, 2.6) else 0.2, 1.6, if along == "v" then math.min(w - 0.6, 2.6) else 0.2, "#0d2a1a", { m = "Glass" })
	add("ScreenGlow", "Block", u - fu * 0.48, Y + 4.4, v - fv * 0.48, if along == "u" then math.min(w - 1, 2.2) else 0.04, 1.2, if along == "v" then math.min(w - 1, 2.2) else 0.04, "#3ddc84", { m = "Neon", t = 0.35, tier = "fine" })
end

-- A wall clock, frozen.
local function wallClock(add: any, u: number, y: number, v: number, face: string)
	add("Clock", "Cylinder", u, y, v, 0.2, 1.8, 1.8, "#f2efe6", { m = "SmoothPlastic", ry = FACE[face] + HALF_PI })
	add("ClockRim", "Cylinder", u, y, v, 0.15, 2, 2, DARK, { m = "Metal", ry = FACE[face] + HALF_PI })
	-- (The hands on the face, in front of it.)
	local du = if face == "u+" then 0.14 elseif face == "u-" then -0.14 else 0
	local dv = if face == "v+" then 0.14 elseif face == "v-" then -0.14 else 0
	add("Hand", "Block", u + du, y + 0.3, v + dv, 0.08, 0.6, 0.08, DARK, { ry = FACE[face], tier = "fine" })
	add("Hand", "Block", u + du, y - 0.15, v + dv, 0.08, 0.36, 0.08, DARK, { ry = FACE[face], rz = 1.1, tier = "fine" })
end

-- The furnishings, room by room.
-- What a swivel chair's seat (its underside at Y + 1.45) stands on: a steel post on a cross foot.
local function chairFoot(add: any, u: number, Y: number, v: number)
	add("ChairPost", "Cylinder", u, Y + 0.8, v, 1.4, 0.3, 0.3, STEEL, { m = "Metal", rz = HALF_PI })
	add("ChairFoot", "Block", u, Y + 0.1, v, 1.6, 0.2, 0.3, DARK, { m = "Metal" })
	add("ChairFoot", "Block", u, Y + 0.09, v, 0.3, 0.18, 1.6, DARK, { m = "Metal" })
end

local function furnish(add: any)
	local Y1, Y2, Y3 = Bunker.Y1, Bunker.Y2, Bunker.Y3
	local H = Bunker.ROOM_H
	-- ---- Level 1 ----
	-- The ladder room: the ladder up into its shaft (a dark square in the ceiling), a sign.
	ladder(add, Bunker.DOWN.u, -4.8, Y1, Y1 + H + 4, "u")
	add("ShaftDark", "Block", 0, Y1 + H - 0.03, -4.4, 3, 0.04, 3, "#050607", { tier = "near" })
	-- (Over the doorway's head, not across the way through.)
	sign(add, 0, Y1 + 9.2, 5.45, 7, 1.1, "v-", "CIVIL DEFENCE STATION 9", "#e8e2c6", "#9b2f22")
	sign(add, -5.45, Y1 + 5.4, 2.9, 3.6, 1.6, "u+", "LEVEL 1", "#e8e2c6", "#1b1b1b")
	add("Extinguisher", "Cylinder", 5.3, Y1 + 1.4, 3, 2.2, 0.8, 0.8, "#c0392b", { m = "Metal", rz = HALF_PI })
	add("Hooks", "Block", -5.38, Y1 + 5.8, -2.5, 0.2, 0.3, 3, STEEL, { m = "Metal" })
	for k = 0, 2 do
		add("Coat", "Block", -5.3, Y1 + 4.4, -3.6 + k * 1.1, 0.5, 2.6, 0.9, ({ "#4f5a3f", "#5a5040", "#3f4a5a" })[k + 1], { m = "Fabric", tier = "fine" })
	end
	add("GasMask", "Ball", -5.25, Y1 + 5.4, 0.2, 0.8, 0.9, 0.6, "#2f3a2c", { m = "Rubber", tier = "fine" })
	-- The corridor: a blast door swung open, a decontamination shower, pipes, signs.
	add("BlastFrame", "Block", -3.4, Y1 + 4.5, 10, 0.8, 9, 0.8, STEEL, { m = "Metal", solid = true })
	add("BlastFrame", "Block", 3.4, Y1 + 4.5, 10, 0.8, 9, 0.8, STEEL, { m = "Metal", solid = true })
	add("BlastDoor", "Block", -3.3, Y1 + 4, 13.4, 0.9, 8, 6.4, "#55605a", { m = "DiamondPlate", solid = true })
	add("BlastWheel", "Cylinder", -2.7, Y1 + 4, 13.4, 0.3, 2, 2, "#a83224", { m = "Metal" })
	add("Shower", "Cylinder", 0, Y1 + H - 1.4, 18, 0.3, 1.4, 1.4, "#c0c6ca", { m = "Metal", rz = HALF_PI })
	add("ShowerPipe", "Cylinder", 0, Y1 + H - 0.65, 18, 1.4, 0.3, 0.3, "#c0c6ca", { m = "Metal", rz = HALF_PI })
	add("Drain", "Cylinder", 0, Y1 + 0.03, 18, 0.06, 2, 2, "#2a2d30", { m = "DiamondPlate", rz = HALF_PI, tier = "fine" })
	sign(add, 3.45, Y1 + 6, 18, 3.4, 1.2, "u-", "DECONTAMINATION", YELLOW, "#1b1b1b")
	sign(add, -3.45, Y1 + 6, 36, 3.4, 1.6, "u+", "GENERATOR\nAHEAD", "#e8e2c6", "#1b1b1b")
	sign(add, -3.45, Y1 + 6, 25.8, 2.6, 0.9, "u+", "STORES", "#e8e2c6", "#1b1b1b")
	sign(add, 3.45, Y1 + 6, 25.8, 2.6, 0.9, "u-", "QUARTERS", "#e8e2c6", "#1b1b1b")
	add("Poster", "Block", 3.45, Y1 + 5.4, 38, 2.2, 3.2, 0.05, "#e9d9a8", { ry = FACE["u-"], text = "DUCK\nAND\nCOVER", tc = "#9b2f22", ts = "none", font = "Oswald", pad = 0.2 })
	add("Bench", "Block", -3, Y1 + 1, 30, 1.4, 0.3, 5, WOOD, { m = "Wood", solid = true })
	-- The stores: racks of tins, sacks, the first fuel can tucked at the end of a rack.
	rack(add, -20.8, Y1, 22, "v", 12, 1)
	rack(add, -13, Y1, 15.2, "u", 10, 4)
	rack(add, -13, Y1, 28.8, "u", 10, 9)
	for k = 0, 3 do
		add("Sack", "Block", -8 + (k % 2) * 1.4, Y1 + 0.6 + math.floor(k / 2) * 1.1, 19 + k * 0.3, 1.3, 1.1, 2, "#b9a27a", { m = "Fabric", ry = k * 0.2 })
	end
	jerry(add, Bunker.CANS[1].u, Y1, Bunker.CANS[1].v, "can:1", 0.3)
	-- The quarters: three bunk beds, lockers, a table with a card game left mid-hand.
	for k = 0, 2 do
		local bv = 16.5 + k * 5.4
		for _, by in { 0.9, 4.6 } do
			add("Bed", "Block", 20.5, Y1 + by, bv, 6, 0.3, 2.6, "#56606a", { m = "Metal", solid = true })
			add("Mattress", "Block", 20.5, Y1 + by + 0.35, bv, 5.8, 0.4, 2.4, "#c9c2a6", { m = "Fabric" })
			add("Blanket", "Block", 21.4, Y1 + by + 0.6, bv, 3.8, 0.15, 2.5, "#4e5c3f", { m = "Fabric" })
			add("Pillow", "Block", 18.1, Y1 + by + 0.65, bv, 1, 0.3, 1.8, "#efece0", { m = "Fabric", tier = "fine" })
		end
		for _, du in { -2.9, 2.9 } do
			add("BedPost", "Block", 20.5 + du, Y1 + 3.2, bv + 1.2, 0.2, 6.4, 0.2, "#56606a", { m = "Metal" })
		end
	end
	jerry(add, Bunker.CANS[2].u, Y1, Bunker.CANS[2].v, "can:2", -0.2)
	for k = 0, 3 do
		add("Locker", "Block", 6.8 + k * 2, Y1 + 3.2, 31.2, 1.9, 6.4, 1.4, "#6b7a63", { m = "Metal", solid = true })
		add("LockerVent", "Block", 6.8 + k * 2, Y1 + 5.4, 30.48, 1.2, 0.6, 0.04, "#3c4838", { m = "Metal", tier = "fine" })
	end
	add("Table", "Block", 9, Y1 + 2.4, 20, 4, 0.25, 3, WOOD, { m = "Wood", solid = true })
	add("TableLeg", "Block", 9, Y1 + 1.2, 20, 0.4, 2.4, 0.4, WOOD, { m = "Wood" })
	for k = 0, 4 do
		add("Card", "Block", 8 + k * 0.5, Y1 + 2.56, 19.6 + (k % 2) * 0.6, 0.5, 0.03, 0.7, "#f8f6ef", { ry = k * 0.4, tier = "fine" })
	end
	add("Mug", "Cylinder", 10.4, Y1 + 2.85, 20.8, 0.7, 0.5, 0.5, "#e8e2c6", { m = "SmoothPlastic", rz = HALF_PI, tier = "fine" })
	add("Radio", "Block", 7.6, Y1 + 2.9, 21, 1.4, 0.8, 0.6, "#7a5a3a", { m = "Wood", tier = "fine" })
	-- The generator hall: the big diesel, its fuel tank and control panel, cable to the walls.
	local gu, gv = Bunker.GEN.u, Bunker.GEN.v
	add("GenPlinth", "Block", gu, Y1 + 0.4, gv + 3, 16, 0.8, 8, "#7d7f7a", { m = "Concrete", solid = true })
	add("GenBlock", "Block", gu - 1, Y1 + 3.3, gv + 3, 9, 5, 5, "#3f5a46", { m = "Metal", solid = true })
	add("GenHead", "Block", gu - 1, Y1 + 6.2, gv + 3, 8, 0.9, 4.2, "#2f4436", { m = "Metal" })
	for k = 0, 5 do
		add("Cylinder", "Cylinder", gu - 4.4 + k * 1.4, Y1 + 6.9, gv + 3, 0.6, 1.1, 1.1, "#6b7a70", { m = "Metal", rz = HALF_PI, tier = "fine" })
	end
	add("Flywheel", "Cylinder", gu + 4.6, Y1 + 3.4, gv + 3, 0.8, 5.2, 5.2, "#2c3136", { m = "Metal", tag = "flywheel" })
	add("FlywheelHub", "Cylinder", gu + 5.05, Y1 + 3.4, gv + 3, 0.4, 1.2, 1.2, "#b9a24a", { m = "Metal", tag = "flywheel", tier = "fine" })
	add("Alternator", "Cylinder", gu + 6.4, Y1 + 3.2, gv + 3, 2.6, 3.4, 3.4, "#55605a", { m = "Metal", solid = true })
	add("Radiator", "Block", gu - 6.6, Y1 + 3.4, gv + 3, 1.4, 5.6, 4.6, "#4a524c", { m = "Metal", solid = true })
	add("RadGrille", "Block", gu - 7.33, Y1 + 3.4, gv + 3, 0.05, 4.8, 4, "#22272a", { m = "DiamondPlate", tier = "fine" })
	add("Exhaust", "Cylinder", gu - 2, Y1 + 8.4, gv + 5, 3.8, 0.9, 0.9, "#4b4440", { m = "CorrodedMetal", rz = HALF_PI })
	add("Smoke", "Ball", gu - 2, Y1 + 7.6, gv + 5, 0.1, 0.1, 0.1, "#ffffff", { t = 1, tag = "smoke" })
	add("FuelTank", "Cylinder", gu + 9.6, Y1 + 2.4, gv + 6.5, 6, 3.6, 3.6, "#7a5a28", { m = "Metal", ry = HALF_PI, rz = HALF_PI, solid = true })
	add("FuelGauge", "Block", gu + 9.6, Y1 + 3.4, gv + 4.68, 1.2, 0.8, 0.05, "#f2efe6", { m = "SmoothPlastic", text = "FUEL", tc = "#1b1b1b", ts = "none", font = "Oswald", pad = 0.08 })
	add("FuelNeedle", "Block", gu + 9.6, Y1 + 3.25, gv + 4.64, 0.06, 0.5, 0.03, "#c0392b", { tag = "needle" })
	add("Funnel", "Cylinder", gu + 8, Y1 + 4.4, gv + 6.5, 0.8, 1.2, 1.2, "#8a8f93", { m = "Metal", rz = HALF_PI, tier = "fine" })
	-- The control panel facing the way in: gauges, a big red starter handle.
	add("Panel", "Block", gu, Y1 + 2.6, gv - 0.6, 5, 5.2, 1, "#5d6b58", { m = "Metal", solid = true })
	for k = 0, 2 do
		add("Gauge", "Cylinder", gu - 1.6 + k * 1.6, Y1 + 4, gv - 1.12, 0.06, 1.1, 1.1, "#f2efe6", { m = "SmoothPlastic", ry = HALF_PI })
		add("GaugeNeedle", "Block", gu - 1.6 + k * 1.6, Y1 + 4.1, gv - 1.16, 0.06, 0.4, 0.03, "#c0392b", { tag = "gauge", tier = "fine" })
	end
	add("Starter", "Block", gu + 1.6, Y1 + 2.4, gv - 1.3, 0.3, 1.6, 0.3, "#b3261e", { m = "Metal", tag = "starter" })
	add("StarterKnob", "Ball", gu + 1.6, Y1 + 3.3, gv - 1.3, 0.6, 0.6, 0.6, "#2a2a2a", { m = "SmoothPlastic", tag = "starter" })
	add("PanelLight", "Ball", gu - 1.6, Y1 + 2.4, gv - 1.15, 0.4, 0.4, 0.4, "#5a1010", { m = "SmoothPlastic", tag = "genlight" })
	sign(add, gu, Y1 + 5.6, gv - 1.13, 4.4, 0.7, "v-", "PULL TO START", YELLOW, "#1b1b1b", { tier = "fine" })
	sign(add, -13.45, Y1 + 6, 58, 3.6, 1.6, "u+", "DANGER\nHIGH VOLTAGE", YELLOW, "#9b2f22")
	for _, at in { { -13, 52 }, { -13, 66 } } do
		add("Cable", "Cylinder", gu - 6, Y1 + 0.3, at[2], 14, 0.4, 0.4, "#1b1b1b", { m = "Rubber", tier = "fine" })
	end
	add("Breaker", "Block", 13.4, Y1 + 4, 50, 0.8, 3, 2.4, "#6b7a63", { m = "Metal" })
	-- The stair door into the stair room (opens with the power), a red light over it.
	add("StairDoor", "Block", 14, Y1 + Bunker.DOOR_H / 2, 62, 0.6, Bunker.DOOR_H, 4, "#6a5a44", { m = "DiamondPlate", solid = true, tag = "door:stair" })
	add("DoorLight", "Ball", 13.6, Y1 + Bunker.DOOR_H + 0.9, 62, 0.5, 0.5, 0.5, "#ff3b2a", { m = "Neon", tag = "doorlight:stair" })
	sign(add, 13.45, Y1 + 5.4, 58.6, 2.4, 0.9, "u-", "STAIRS", "#e8e2c6", "#1b1b1b")
	-- The stair room: the hole down to Level 2, railings round it.
	local s1 = Bunker.SHAFTS[1]
	ladder(add, s1.u, s1.v + s1.w / 2 - 0.25, Bunker.Y2, Y1 + 3.5, "u")
	for _, rail in { { s1.u - s1.w / 2 - 0.15, s1.v, 0.15, s1.w }, { s1.u + s1.w / 2 + 0.15, s1.v, 0.15, s1.w }, { s1.u, s1.v - s1.w / 2 - 0.15, s1.w, 0.15 } } do
		add("Rail", "Block", rail[1], Y1 + 3.2, rail[2], rail[3], 0.15, rail[4], YELLOW, { m = "Metal", solid = true })
		add("RailPost", "Block", rail[1], Y1 + 1.6, rail[2], 0.15, 3.2, 0.15, YELLOW, { m = "Metal" })
	end
	sign(add, 23.45, Y1 + 5.4, 63, 3.4, 1.4, "u-", "LEVEL 2 ↓", "#e8e2c6", "#1b1b1b")

	-- ---- Level 2 ----
	sign(add, 16.8, Y2 + 5.6, 56.55, 3.6, 1.4, "v+", "LEVEL 2", "#e8e2c6", "#1b1b1b")
	-- The radio room: tall cabinets of sets along the walls, a desk with the microphone.
	for k = 0, 5 do
		local cu = -28.4 + k * 3.4
		if k ~= 3 then
			add("Cabinet", "Block", cu, Y2 + 3.5, 83, 3.2, 7, 1.6, "#55615a", { m = "Metal", solid = true })
			for d = 0, 2 do
				add("Dial", "Cylinder", cu - 0.9 + d * 0.9, Y2 + 4.6, 82.16, 0.08, 0.6, 0.6, "#e8e2c6", { m = "SmoothPlastic", ry = HALF_PI, tier = "fine" })
			end
			add("Valve", "Block", cu, Y2 + 2.6, 82.16, 2.4, 0.6, 0.06, "#ffb24a", { m = "Neon", t = 0.3, tier = "fine", tag = "blinky" })
			add("Reels", "Cylinder", cu - 0.7, Y2 + 6, 82.16, 0.1, 1, 1, "#2a2d30", { ry = HALF_PI, tier = "fine" })
			add("Reels", "Cylinder", cu + 0.7, Y2 + 6, 82.16, 0.1, 1, 1, "#2a2d30", { ry = HALF_PI, tier = "fine" })
		end
	end
	add("RadioDesk", "Block", -26, Y2 + 2.4, 76, 3, 0.3, 8, WOOD, { m = "Wood", solid = true })
	add("DeskBody", "Block", -26, Y2 + 1.2, 76, 2.8, 2.4, 1, WOOD, { m = "Wood" })
	add("Set", "Block", -26.6, Y2 + 3.4, 76, 1.6, 1.8, 3.4, "#4b5a48", { m = "Metal" })
	add("SetDial", "Block", -25.78, Y2 + 3.6, 76, 0.04, 0.6, 2.4, "#ffcf6b", { m = "Neon", tier = "fine" })
	add("Mic", "Cylinder", -25.4, Y2 + 3, 73.6, 0.9, 0.25, 0.25, DARK, { m = "Metal", rz = HALF_PI, tier = "fine" })
	add("Headset", "Block", -25.4, Y2 + 2.65, 78.8, 0.9, 0.2, 1.1, DARK, { m = "Rubber", tier = "fine" })
	add("Chair", "Block", -23.6, Y2 + 1.6, 76, 1.6, 0.3, 1.6, "#3f4a3a", { m = "Fabric", solid = true })
	add("ChairBack", "Block", -22.9, Y2 + 2.8, 76, 0.25, 2.2, 1.6, "#3f4a3a", { m = "Fabric" })
	chairFoot(add, -23.6, Y2, 76)
	wallClock(add, -29.45, Y2 + 7, 72, "u+")
	add("Map", "Block", -29.44, Y2 + 5.4, 77, 4.4, 3, 0.05, "#d9cfa6", { ry = FACE["u+"], m = "SmoothPlastic", text = "FREQUENCIES\n91.3  103.7\n87.9", tc = "#3a3a3a", ts = "none", font = "Oswald", pad = 0.3 })
	-- The mess: a long table, benches, a counter with a kettle, the fridge.
	add("MessTable", "Block", 2, Y2 + 2.4, 74, 12, 0.3, 3, WOOD, { m = "Wood", solid = true })
	for _, du in { -5, 5 } do
		add("TableLeg", "Block", 2 + du, Y2 + 1.2, 74, 0.4, 2.4, 2.6, WOOD, { m = "Wood" })
	end
	for _, dv in { -2.4, 2.4 } do
		add("Bench", "Block", 2, Y2 + 1.3, 74 + dv, 11, 0.3, 1, WOOD, { m = "Wood", solid = true })
		-- (On plank ends, a stretcher between them.)
		for _, du in { -4.6, 4.6 } do
			add("BenchLeg", "Block", 2 + du, Y2 + 0.6, 74 + dv, 0.3, 1.2, 0.9, WOOD, { m = "Wood" })
		end
		add("BenchRail", "Block", 2, Y2 + 0.7, 74 + dv, 9.2, 0.3, 0.15, WOOD, { m = "Wood", tier = "fine" })
	end
	for k = 0, 5 do
		add("Plate", "Cylinder", -2 + k * 1.6, Y2 + 2.6, 73.4 + (k % 2) * 1.2, 0.08, 0.9, 0.9, "#f2efe6", { m = "SmoothPlastic", rz = HALF_PI, tier = "fine" })
	end
	add("Counter", "Block", 2, Y2 + 1.8, 82.6, 10, 3.6, 2, "#9aa3a8", { m = "Metal", solid = true })
	add("Kettle", "Cylinder", -0.6, Y2 + 4.1, 82.6, 1, 0.9, 0.9, "#c9ccc8", { m = "Metal", rz = HALF_PI, tier = "fine" })
	add("Stove", "Block", 4, Y2 + 3.65, 82.6, 2.4, 0.1, 1.6, "#2a2d30", { m = "Metal" })
	add("Fridge", "Block", 12, Y2 + 3.4, 81.6, 2.6, 6.8, 2.6, "#e8e5da", { m = "SmoothPlastic", solid = true })
	add("FridgeHandle", "Block", 10.66, Y2 + 4.2, 80.6, 0.15, 1.6, 0.15, "#8a8f93", { m = "Metal", tier = "fine" })
	add("Poster", "Block", -7.45, Y2 + 5.6, 75, 2.4, 3.2, 0.05, "#e9d9a8", { ry = FACE["u+"], text = "LOOSE\nTALK\nCOSTS\nLIVES", tc = "#1b3a5a", ts = "none", font = "Oswald", pad = 0.2 })
	-- The map room: the big table with the region on it, the wall map, pins.
	add("MapTable", "Block", -19, Y2 + 2.6, 49, 10, 0.4, 7, "#4b3a2a", { m = "Wood", solid = true })
	add("MapTop", "Block", -19, Y2 + 2.82, 49, 9.4, 0.04, 6.4, "#cfd8b8", { m = "SmoothPlastic" })
	add("Lake", "Cylinder", -16, Y2 + 2.86, 48, 0.02, 2.2, 3.4, "#6a9cc0", { rz = HALF_PI, tier = "fine" })
	add("Island", "Cylinder", -15.6, Y2 + 2.9, 47.4, 0.03, 0.5, 0.5, "#6c7a4a", { rz = HALF_PI, tier = "fine" })
	for k = 0, 2 do
		local m = ({ { -22.5, 46.4 }, { -23, 51.5 }, { -18.8, 51.6 } })[k + 1]
		add("Pin", "Ball", m[1], Y2 + 3.2, m[2], 0.4, 0.4, 0.4, "#d7322a", { m = "SmoothPlastic", tier = "fine" })
		add("PinStem", "Block", m[1], Y2 + 3, m[2], 0.06, 0.4, 0.06, "#cfcfcf", { tier = "fine" })
	end
	add("MapTableLeg", "Block", -19, Y2 + 1.2, 49, 8, 2.4, 5, "#3e3022", { m = "Wood" })
	-- (On the west wall: the north one has the door to the hall.)
	add("WallMap", "Block", -29.44, Y2 + 5.6, 49, 12, 6, 0.05, "#d9cfa6", { ry = FACE["u+"], text = "OPERATION IRON CURTAIN", tc = "#9b2f22", ts = "none", font = "Oswald", pad = 2.4 })
	for k = 0, 3 do
		add("Flag", "Block", -29.38, Y2 + 5 + (k % 2) * 1.6, 45 + k * 2.8, 0.5, 0.35, 0.03, ({ "#d7322a", "#2a5bd7" })[k % 2 + 1], { ry = FACE["u+"], tier = "fine" })
	end
	add("Lamp", "Cylinder", -19, Y2 + 8.2, 49, 0.6, 2.2, 2.2, "#2f3b2c", { m = "Metal", rz = HALF_PI, tier = "fine" })
	-- (Its rod up to a rose on the ceiling.)
	add("LampRod", "Cylinder", -19, Y2 + (8.5 + H) / 2, 49, H - 8.5, 0.14, 0.14, DARK, { m = "Metal", rz = HALF_PI, tier = "fine" })
	add("LampRose", "Cylinder", -19, Y2 + H - 0.08, 49, 0.16, 0.8, 0.8, "#2f3b2c", { m = "Metal", rz = HALF_PI, tier = "fine" })
	-- The washroom: sinks under mirrors, two stalls.
	for k = 0, 2 do
		local wu = -5 + k * 3
		add("Sink", "Block", wu, Y2 + 3, 45.2, 2, 0.6, 1.4, "#e8e5da", { m = "SmoothPlastic", solid = true })
		add("Tap", "Block", wu, Y2 + 3.6, 44.9, 0.2, 0.6, 0.2, "#c0c6ca", { m = "Metal", tier = "fine" })
		add("Mirror", "Block", wu, Y2 + 5.6, 44.53, 1.8, 2.2, 0.05, "#b9c8cc", { m = "Glass", t = 0.1, ry = math.pi })
	end
	for k = 0, 1 do
		add("Stall", "Block", 7 + k * 3.4, Y2 + 3.5, 51, 0.2, 7, 6, "#7b8a73", { m = "Metal", solid = true })
	end
	-- (Hung on the far stall's end, ajar.)
	add("StallDoor", "Block", 9.08, Y2 + 3.5, 54.7, 3, 6, 0.2, "#7b8a73", { m = "Metal", ry = 0.5 })
	-- The junction room: breaker boxes, bundles of cable, the wiring board, the floor hatch.
	local wa = Bunker.WIRE_AT
	add("Board", "Block", wa.u - 0.6, Y2 + 4.2, wa.v, 0.6, 5, 7, "#3c4838", { m = "Metal", solid = true })
	add("BoardFace", "Block", wa.u - 0.28, Y2 + 4.2, wa.v, 0.05, 4.4, 6.4, "#1d2620", { m = "SmoothPlastic", tag = "board" })
	-- The tiles, as on the card (column 1 on the left as you face the board, which is +v here), each
	-- with its cables drawn twice: as the board starts (tag cable0) and as it is once fixed (cable1,
	-- shown glowing after the wiring's done).
	local W = Bunker.WIRE
	local inPath = {}
	for _, p in W.path do
		inPath[p[1] * 10 + p[2]] = true
	end
	for r = 1, W.rows do
		for c = 1, W.cols do
			local ty, tv = Y2 + 6 - (r - 1) * 1.1, wa.v + 2.4 - (c - 1) * 1.2
			add("Tile", "Block", wa.u - 0.24, ty, tv, 0.04, 0.9, 0.9, "#4a5a50", { m = "SmoothPlastic", tag = "tile", tier = "fine" })
			for set, turns in { W.start, W.solved } do
				local e = Bunker.ends(W.tiles[r][c], turns[r][c])
				local tag = `cable{set - 1}`
				local col = if set == 2 and inPath[r * 10 + c] then "#5dff9a" else "#a9b0a6"
				local o = { m = if set == 2 and inPath[r * 10 + c] then "Neon" else "SmoothPlastic", tag = tag, tier = "fine", t = if set == 2 then 1 else nil }
				add("CableHub", "Block", wa.u - 0.19, ty, tv, 0.06, 0.2, 0.2, col, o)
				-- (N up, E to the viewer's right = -v, S down, W = +v.)
				for _, arm in { { 1, 0.24, 0 }, { 2, 0, -0.24 }, { 4, -0.24, 0 }, { 8, 0, 0.24 } } do
					if bit32.band(e, arm[1]) ~= 0 then
						add("Cable", "Block", wa.u - 0.2, ty + arm[2], tv + arm[3], 0.04, if arm[2] ~= 0 then 0.42 else 0.12, if arm[3] ~= 0 then 0.42 else 0.12, col, o)
					end
				end
			end
		end
	end
	-- Where the power comes in and the lamp it must light.
	add("FeedIn", "Block", wa.u - 0.235, Y2 + 6 - (W.inRow - 1) * 1.1, wa.v + 3.05, 0.04, 0.12, 0.4, "#ffd24a", { m = "Neon", tier = "fine" })
	add("OutLamp", "Ball", wa.u - 0.1, Y2 + 6 - (W.outRow - 1) * 1.1, wa.v - 3.1, 0.4, 0.4, 0.4, "#3a4a3a", { m = "SmoothPlastic", tag = "outlamp", tier = "fine" })
	sign(add, wa.u - 0.24, Y2 + 7.5, wa.v, 4.4, 0.7, "u+", "LEVEL 3 POWER", YELLOW, "#1b1b1b")
	for _, dv in { -1.7, 1.7 } do
		add("SignStrap", "Block", wa.u - 0.33, Y2 + 7.15, wa.v + dv, 0.12, 1.4, 0.3, DARK, { m = "Metal" })
	end
	for k = 0, 3 do
		add("Breaker", "Block", -45.4, Y2 + 4, 52.5 + k * 1.9, 0.8, 3.4, 1.6, "#6b7a63", { m = "Metal" })
	end
	for k = 0, 3 do
		add("Bundle", "Cylinder", -38, Y2 + H - 1 - k * 0.3, 62, 16, 0.35, 0.35, ({ "#1b1b1b", "#8e1d17", "#2a5bd7", "#c9a227" })[k + 1], { m = "Rubber", ry = HALF_PI, tier = "fine" })
	end
	-- (The brackets that hold them up to the ceiling.)
	for k = -1, 1 do
		add("BundleClamp", "Block", -38, Y2 + H - 1.05, 62 + k * 6, 0.45, 2.1, 0.14, STEEL, { m = "Metal", tier = "fine" })
	end
	local s2 = Bunker.SHAFTS[2]
	add("HatchFrame", "Block", s2.u, Y2 + 0.05, s2.v, s2.w + 1, 0.1, s2.w + 1, YELLOW, { m = "Metal" })
	add("FloorHatch", "Block", s2.u, Y2 - 0.1, s2.v, s2.w, 0.3, s2.w, "#55605a", { m = "DiamondPlate", solid = true, tag = "hatch:3" })
	sign(add, -30.6, Y2 + 5.4, 72, 3.4, 1.4, "u-", "LEVEL 3 ↓", "#e8e2c6", "#1b1b1b")
	ladder(add, s2.u, s2.v + s2.w / 2 - 0.25, Bunker.Y3, Y2 + 3.5, "u")

	-- ---- Level 3 ----
	sign(add, -45.45, Y3 + 5.6, 62, 3.6, 1.4, "u+", "LEVEL 3", "#e8e2c6", "#9b2f22")
	add("Crate", "Block", -42, Y3 + 1.2, 53, 3, 2.4, 3, "#4d5d40", { m = "Wood", solid = true })
	add("CrateStencil", "Block", -42, Y3 + 1.4, 54.52, 2.4, 0.9, 0.04, "#4d5d40", { ry = FACE["v+"], text = "AMMO", tc = "#e8e2c6", ts = "none", font = "Oswald", pad = 0.08, tier = "fine" })
	-- The corridor to the command room: its door (a code on the keypad by it).
	add("CmdDoor", "Block", 0.25, Y3 + Bunker.DOOR_H / 2, 62, 0.6, Bunker.DOOR_H, 5, "#5a6168", { m = "DiamondPlate", solid = true, tag = "door:cmd" })
	add("DoorLight", "Ball", -0.3, Y3 + Bunker.DOOR_H + 0.9, 62, 0.5, 0.5, 0.5, "#ff3b2a", { m = "Neon", tag = "doorlight:cmd" })
	local kp = Bunker.KEYPAD
	add("Keypad", "Block", kp.u, Y3 + 4.2, kp.v, 1.2, 1.6, 0.3, "#3a4048", { m = "Metal" })
	for k = 0, 8 do
		add("Key", "Block", kp.u - 0.35 + (k % 3) * 0.35, Y3 + 4.5 - math.floor(k / 3) * 0.32, kp.v - 0.17, 0.25, 0.22, 0.04, "#c9ccc8", { tier = "fine" })
	end
	add("KeypadLed", "Block", kp.u, Y3 + 4.92, kp.v - 0.17, 0.8, 0.12, 0.04, "#ff3b2a", { m = "Neon", tag = "keyled" })
	sign(add, -6, Y3 + 6.6, 65.45, 5, 1.2, "v-", "COMMAND  AUTHORISED ONLY", "#e8e2c6", "#9b2f22")
	-- The command room: banks of consoles, the big map screen, the two launch keys.
	for k = 0, 2 do
		console(add, 6 + k * 8, Y3, 74, "v-", 6, k * 3)
	end
	console(add, 28, Y3, 66, "u-", 6, 7)
	add("BigScreen", "Block", 15, Y3 + 6.2, 75.42, 18, 6, 0.1, "#0a1a14", { m = "Glass", ry = math.pi })
	add("ScreenMap", "Block", 15, Y3 + 6.2, 75.35, 16.4, 5.2, 0.05, "#1a5a3a", { m = "Neon", t = 0.45, ry = FACE["v-"], text = "DEFCON 1", tc = "#7dffb0", ts = "none", font = "Oswald", pad = 1.6, tag = "bigscreen" })
	for _, k in { 1, 2 } do
		local kk = Bunker.KEYS[k]
		add("KeyDesk", "Block", kk.u, Y3 + 1.6, kk.v - 1.2, 3.6, 3.2, 2, "#5f6b5c", { m = "Metal", solid = true })
		add("KeyHazard", "Block", kk.u, Y3 + 3.25, kk.v - 1.2, 3.6, 0.1, 2, YELLOW, { m = "SmoothPlastic" })
		add("KeyPlate", "Cylinder", kk.u, Y3 + 3.34, kk.v - 0.9, 0.08, 1.2, 1.2, "#2a2d30", { m = "Metal", rz = HALF_PI })
		add("Key", "Block", kk.u, Y3 + 3.6, kk.v - 0.9, 0.2, 0.6, 0.5, "#c9a227", { m = "Metal", tag = `key:{k}` })
		add("KeyLed", "Ball", kk.u + 1.1, Y3 + 3.45, kk.v - 0.6, 0.35, 0.35, 0.35, "#5a1010", { m = "SmoothPlastic", tag = `keyled:{k}` })
		sign(add, kk.u, Y3 + 3.72, kk.v - 2.05, 3, 0.8, "v+", if k == 1 then "KEY ONE" else "KEY TWO", YELLOW, "#1b1b1b", { tier = "fine" })
	end
	sign(add, 15, Y3 + 7.4, 48.55, 9, 1.4, "v+", "TURN BOTH KEYS TOGETHER", "#9b2f22", "#f2e9c8")
	add("RedPhone", "Block", 14.2, Y3 + 3.4, 73.4, 1, 0.5, 0.8, "#b3261e", { m = "SmoothPlastic", tier = "fine" })
	wallClock(add, 0.55, Y3 + 7, 54, "u+")
	for k = 0, 2 do
		add("Chair", "Block", 6 + k * 8, Y3 + 1.6, 71.4, 1.6, 0.3, 1.6, "#3f4a3a", { m = "Fabric", solid = true })
		add("ChairBack", "Block", 6 + k * 8, Y3 + 2.8, 70.7, 1.6, 2.2, 0.25, "#3f4a3a", { m = "Fabric" })
		chairFoot(add, 6 + k * 8, Y3, 71.4)
	end
	-- The silo door, at the end of the room (rolls open with the keys), a window beside it.
	add("SiloDoor", "Block", 29.75, Y3 + Bunker.DOOR_H / 2, 62, 0.8, Bunker.DOOR_H, 5.2, "#4f5a52", { m = "DiamondPlate", solid = true, tag = "door:silo" })
	for k = 0, 3 do
		add("SiloStripe", "Block", 29.3, Y3 + 1 + k * 2, 62, 0.05, 0.6, 5, if k % 2 == 0 then YELLOW else "#1b1b1b", { m = "SmoothPlastic", tag = "door:silo", tier = "fine" })
	end
	add("DoorLight", "Ball", 29.4, Y3 + Bunker.DOOR_H + 1.1, 65, 0.5, 0.5, 0.5, "#ff3b2a", { m = "Neon", tag = "doorlight:silo" })
	sign(add, 29.45, Y3 + 9.1, 62, 4.6, 0.9, "u-", "SILO", "#e8e2c6", "#9b2f22")
end

-- The silo: a tall drum of concrete panels, a landing where the passage comes in, a stair round
-- the wall down to its floor, the car on its launch pad, lamps, pipes, a red beacon.
Bunker.STAIR = { n = 44, r0 = 9.7, r1 = 13.2, a0 = math.pi + 0.5, turn = 0.86 }
function Bunker.stairStep(k: number): (number, number, number)
	-- Step k's middle (u, v) and its top (y).
	local S, st = Bunker.SILO, Bunker.STAIR
	local a = st.a0 + (k - 0.5) / st.n * st.turn * math.pi * 2
	local r = (st.r0 + st.r1) / 2
	-- (The last step a rise above the floor: no step lies level with it.)
	local top = Bunker.Y3 - (k / (st.n + 1)) * (Bunker.Y3 - S.floor)
	return S.u + math.cos(a) * r, S.v + math.sin(a) * r, top
end
local function silo(add: any)
	local S = Bunker.SILO
	local Y3 = Bunker.Y3
	local N = 28
	local H = S.top - S.floor
	local gapA = math.pi -- where the passage comes in (toward -u)
	for k = 0, N - 1 do
		local a = (k + 0.5) / N * math.pi * 2
		local da = math.abs(((a - gapA + math.pi) % (2 * math.pi)) - math.pi)
		local r = S.r + 0.6
		local u, v = S.u + math.cos(a) * r, S.v + math.sin(a) * r
		local w = 2 * math.pi * r / N + 0.25
		if da < 0.2 then
			-- (Over and under the passage's opening.)
			add("SiloWall", "Block", u, (Y3 + Bunker.DOOR_H + S.top) / 2, v, 1.2, S.top - Y3 - Bunker.DOOR_H, w, CONCRETE, { m = "Concrete", ry = -a, solid = true })
			-- (Its top under the passage's floor slab, not level with the floor.)
			add("SiloWall", "Block", u, (S.floor + Y3 - 1) / 2, v, 1.2, Y3 - 1 - S.floor, w, CONCRETE, { m = "Concrete", ry = -a, solid = true })
		else
			add("SiloWall", "Block", u, S.floor + H / 2, v, 1.2, H, w, if k % 2 == 0 then CONCRETE else "#83857f", { m = "Concrete", ry = -a, solid = true })
		end
		-- Ribs every other panel, and a pipe up every fourth.
		if k % 2 == 0 then
			local ru, rv = S.u + math.cos(a) * (S.r - 0.05), S.v + math.sin(a) * (S.r - 0.05)
			add("Rib", "Block", ru, S.floor + H / 2, rv, 0.4, H, 0.6, "#6f716b", { m = "Concrete", ry = -a, tier = "fine" })
		end
		if k % 4 == 1 then
			local pu, pv = S.u + math.cos(a) * (S.r - 0.7), S.v + math.sin(a) * (S.r - 0.7)
			add("SiloPipe", "Cylinder", pu, S.floor + H / 2, pv, H, 0.5, 0.5, "#7c8a92", { m = "Metal", rz = HALF_PI, tier = "fine" })
		end
	end
	-- The cap overhead: a ring and two great doors (shut), hazard-striped.
	add("Cap", "Cylinder", S.u, S.top + 0.6, S.v, 1.2, S.r * 2 + 2.4, S.r * 2 + 2.4, "#6f716b", { m = "Concrete", rz = HALF_PI, solid = true })
	for _, side in { -1, 1 } do
		add("CapDoor", "Block", S.u, S.top - 0.2, S.v + side * S.r / 2, S.r * 2 - 2, 0.5, S.r - 0.2, "#4f5a52", { m = "DiamondPlate" })
	end
	-- The floor: concrete, a hazard ring round the pad, the flame trench grates.
	add("SiloFloor", "Cylinder", S.u, S.floor - 0.5, S.v, 1, S.r * 2 + 2.4, S.r * 2 + 2.4, "#6a6c66", { m = "Concrete", rz = HALF_PI, solid = true })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		local u, v = S.u + math.cos(a) * 7.2, S.v + math.sin(a) * 7.2
		add("PadRing", "Block", u, S.floor + 0.03, v, 2.9, 0.06, 1, if k % 2 == 0 then YELLOW else "#1b1b1b", { m = "SmoothPlastic", ry = -a + HALF_PI })
	end
	add("Pad", "Cylinder", S.u, S.floor + 0.25, S.v, 0.5, 11, 11, "#5d6670", { m = "DiamondPlate", rz = HALF_PI, solid = true })
	add("PadRim", "Cylinder", S.u, S.floor + 0.3, S.v, 0.5, 11.6, 11.6, "#3a4048", { m = "Metal", rz = HALF_PI })
	for _, side in { -1, 1 } do
		add("Grate", "Block", S.u + side * 9.6, S.floor + 0.04, S.v, 2.4, 0.08, 8, "#2a2d30", { m = "DiamondPlate", tier = "fine" })
	end
	-- The launch rails up the wall either side of where the missile stood.
	for _, side in { -1, 1 } do
		add("LaunchRail", "Block", S.u + side * 6.2, S.floor + 14, S.v + 9.6, 0.6, 28, 0.6, "#8b949b", { m = "Metal" })
	end
	-- The silo's name stencilled high on the wall across from the landing, over the ribs.
	add("SiloSign", "Block", S.u + S.r - 0.32, S.floor + 19, S.v, 9, 2.6, 0.06, "#e8e2c6", { ry = FACE["u-"], text = "SILO 9", tc = "#9b2f22", ts = "none", font = "Oswald", pad = 0.3 })
	add("SiloSignStripe", "Block", S.u + S.r - 0.32, S.floor + 17.2, S.v, 9, 0.5, 0.06, YELLOW, { ry = FACE["u-"], tier = "fine" })
	-- The umbilical arm that fed the missile: out from the wall, its hose hanging to the pad.
	local au, av = S.u, S.v + S.r - 4.5 -- (out past the stair, its hose over the pad's edge)
	add("ArmBeam", "Block", au, S.floor + 18, av, 1.2, 1.2, 9.2, "#8b949b", { m = "Metal", solid = true })
	add("ArmStripe", "Block", au, S.floor + 18, av - 4.2, 1.26, 1.26, 0.6, YELLOW, { m = "SmoothPlastic", tier = "fine" })
	add("ArmBrace", "Wedge", au, S.floor + 16.6, S.v + S.r - 1.1, 0.8, 1.6, 2.2, "#7c858c", { m = "Metal", ry = math.pi })
	add("Hose", "Cylinder", au, S.floor + 13, av - 4.1, 9.4, 0.5, 0.5, "#1b1b1b", { m = "Rubber", rz = HALF_PI })
	add("HoseEnd", "Cylinder", au, S.floor + 8.1, av - 4.1, 0.6, 0.8, 0.8, "#c0392b", { m = "Metal", rz = HALF_PI, tier = "fine" })
	-- Floodlights low on the wall, pointing at the pad (on once the silo's open), and a red
	-- beacon turning up by the landing.
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + math.pi / 4
		local u, v = S.u + math.cos(a) * (S.r - 0.58), S.v + math.sin(a) * (S.r - 0.58)
		add("Flood", "Block", u, S.floor + 6, v, 1.2, 0.9, 1.2, "#3a3d40", { m = "SmoothPlastic", ry = -a, tag = "flood", light = { colour = "#fff2d6", range = 22, brightness = 1.4 } })
	end
	add("Beacon", "Cylinder", S.u - S.r + 1.2, Y3 + 9, S.v + 4, 0.9, 0.8, 0.8, "#5a1010", { m = "SmoothPlastic", rz = HALF_PI, tag = "beacon", light = { colour = "#ff3020", range = 30, brightness = 1.4 } })
	add("BeaconBase", "Block", S.u - S.r + 1.2, Y3 + 8.4, S.v + 4, 0.9, 0.4, 0.9, DARK, { m = "Metal" })
	-- The landing where the passage comes in: a steel deck, railings on its open sides.
	local st = Bunker.STAIR
	local la0, la1 = math.pi - 0.5, math.pi + 0.5
	for k = 0, 5 do
		local a = la0 + (k + 0.5) / 6 * (la1 - la0)
		local r = (st.r0 + S.r) / 2
		local u, v = S.u + math.cos(a) * r, S.v + math.sin(a) * r
		local w = (la1 - la0) / 6 * r + 0.3
		add("Landing", "Block", u, Y3 - 0.23, v, S.r - st.r0 + 0.6, 0.5, w, "#5d6670", { m = "DiamondPlate", ry = -a, solid = true })
		local iu, iv = S.u + math.cos(a) * (st.r0 + 0.1), S.v + math.sin(a) * (st.r0 + 0.1)
		add("Rail", "Block", iu, Y3 + 3.1, iv, 0.15, 0.15, w, YELLOW, { m = "Metal", ry = -a, solid = true })
		add("RailPost", "Block", iu, Y3 + 1.55, iv, 0.15, 3.1, 0.15, YELLOW, { m = "Metal" })
	end
	-- The stair down round the wall.
	local span = st.turn * math.pi * 2 / st.n
	for k = 1, st.n do
		local u, v, top = Bunker.stairStep(k)
		local a = st.a0 + (k - 0.5) / st.n * st.turn * math.pi * 2
		local r = (st.r0 + st.r1) / 2
		add("Step", "Block", u, top - 0.4, v, st.r1 - st.r0, 0.8, span * r + 0.35, "#5d6670", { m = "DiamondPlate", ry = -a, solid = true })
		if k % 3 == 0 then
			local iu, iv = S.u + math.cos(a) * (st.r0 + 0.1), S.v + math.sin(a) * (st.r0 + 0.1)
			add("StairPost", "Block", iu, top + 1.55, iv, 0.15, 3.1, 0.15, YELLOW, { m = "Metal" })
			-- (The handrail from this post to the next one's top.)
			local na = st.a0 + (k + 2.5) / st.n * st.turn * math.pi * 2
			local _, _, ntop = Bunker.stairStep(math.min(k + 3, st.n))
			local nu, nv = S.u + math.cos(na) * (st.r0 + 0.1), S.v + math.sin(na) * (st.r0 + 0.1)
			if k + 3 <= st.n then
				beamOf(add, "StairRail", iu, top + 3.1, iv, nu, ntop + 3.1, nv, 0.14, YELLOW, { m = "Metal", tier = "fine" })
			end
		end
	end
	-- A last plaque by the pad.
	add("Plaque", "Block", S.u, S.floor + 1.2, S.v - 6.4, 3.6, 1.2, 0.1, "#2f3a44", { m = "Metal", text = "PAYLOAD: IRON CURTAIN", tc = "#e8edf2", ts = "none", font = "Oswald", pad = 0.08 })
	add("PlaquePost", "Block", S.u, S.floor + 0.5, S.v - 6.35, 0.3, 1, 0.3, DARK, { m = "Metal" })
end

-- ---------------------------------------------------------------------------------------------
-- What the station's people left on its walls and in its corners (the rooms stood bare between
-- the things you use). Each piece is put on one wall: `face` is the way the wall looks (as a
-- sign's), `at` its line (the room's edge); along it the world's own u or v, up from the floor Y,
-- `out` from the wall's face.
type OnWall = (n: string, shape: string, along: number, up: number, out: number, w: number, h: number, d: number, c: string, o: { [string]: any }?) -> ()
local function wallOf(add: any, Y: number, face: string, at: number): OnWall
	local onU = string.sub(face, 1, 1) == "u"
	local dir = if string.sub(face, 2, 2) == "+" then 1 else -1
	return function(n, shape, along, up, out, w, h, d, c, o)
		local q: { [string]: any } = {}
		for k, x in (o or {}) :: { [string]: any } do
			q[k] = x
		end
		local n0 = at + dir * (0.5 + out)
		local u, v = if onU then n0 else along, if onU then along else n0
		if shape == "Cylinder" then
			-- (axis: "out" of the wall, "up", or along it; w is its length, h its width.)
			local axis = q.axis
			q.axis = nil
			if axis == "up" then
				q.rz = HALF_PI
			elseif (axis == "out") ~= onU then
				q.ry = HALF_PI
			end
			add(n, shape, u, Y + up, v, w, h, h, c, q)
		elseif q.text or q.lean then
			q.ry = FACE[face]
			q.rz = q.lean or q.rz
			q.lean = nil
			add(n, shape, u, Y + up, v, w, h, d, c, q)
		else
			add(n, shape, u, Y + up, v, if onU then d else w, h, if onU then w else d, c, q)
		end
	end
end

-- Steel filing cabinets, n side by side from `along`: four drawers each, one left open.
local function filing(p: OnWall, along: number, n: number, open: number?)
	for k = 0, n - 1 do
		local a = along + k * 1.75
		p("Cabinet", "Block", a, 2.4, 0.95, 1.7, 4.8, 1.8, "#66715f", { m = "Metal", solid = true })
		for j = 0, 3 do
			local pull = if open == k and j == 2 then 0.9 else 0
			local y = 0.75 + j * 1.13
			if pull > 0 then
				p("DrawerBox", "Block", a, y, 2.3, 1.4, 0.85, 0.9, "#4b5446", { m = "Metal", tier = "fine" })
				p("DrawerFiles", "Block", a, y + 0.46, 2.3, 1.2, 0.2, 0.75, "#e3d9b8", { m = "Cardboard", tier = "fine" })
			end
			p("Drawer", "Block", a, y, 1.9 + pull, 1.5, 1.02, 0.1, "#77836f", { m = "Metal", tier = "fine" })
			p("DrawerPull", "Block", a, y + 0.12, 1.99 + pull, 0.5, 0.12, 0.12, "#c9ccc4", { m = "Metal", tier = "fine" })
		end
	end
end

-- A cork notice board of pinned papers.
local function noticeBoard(p: OnWall, along: number, w: number, seed: number)
	p("NoticeFrame", "Block", along, 5.9, 0.08, w + 0.3, 2.9, 0.16, WOOD, { m = "Wood" })
	p("NoticeCork", "Block", along, 5.9, 0.13, w, 2.6, 0.16, "#b08a5a", { m = "Cardboard" })
	local n = math.floor(w / 0.95)
	for k = 0, n * 2 - 1 do
		local a = along - w / 2 + (math.floor(k / 2) + 0.5) * w / n
		local lean = (((seed + k * 5) % 7) - 3) * 0.035
		local paper = ({ "#f3eedd", "#f7e6a8", "#dbe6ea", "#f3eedd", "#eccfc0" })[(seed + k * 3) % 5 + 1]
		local y = if k % 2 == 0 then 6.5 else 5.3
		p("Paper", "Block", a, y, 0.23, 0.7, 0.92, 0.03, paper, { lean = lean })
		p("PaperPin", "Ball", a, y + 0.38, 0.26, 0.1, 0.1, 0.1, "#c0392b", { tier = "fine" })
		for j = 0, 2 do
			p("PaperLine", "Block", a, y + 0.16 - j * 0.2, 0.25, 0.46, 0.05, 0.02, "#6f6a5c", { lean = lean, tier = "fine" })
		end
	end
end

-- A cast-iron radiator under its shelf, with its pipe up from the floor.
local function radiator(p: OnWall, along: number, w: number)
	local n = math.floor(w / 0.42)
	for k = 0, n - 1 do
		p("RadFin", "Block", along - w / 2 + (k + 0.5) * w / n, 1.6, 0.42, 0.28, 2.2, 0.55, "#b9b6a4", { m = "Metal" })
	end
	for _, y in { 0.75, 2.45 } do
		p("RadRail", "Cylinder", along, y, 0.42, w, 0.3, 0.3, "#a7a493", { m = "Metal" })
	end
	p("RadPipe", "Cylinder", along + w / 2 + 0.25, 0.4, 0.42, 0.8, 0.22, 0.22, "#a0522d", { m = "Metal", axis = "up" })
	p("RadValve", "Cylinder", along + w / 2 + 0.25, 0.9, 0.42, 0.2, 0.5, 0.5, "#9b2f22", { m = "Metal", axis = "up" })
end

-- A pipe down the wall from the ceiling to the floor, clipped, with a red valve wheel.
local function riser(p: OnWall, along: number, c: string)
	p("Riser", "Cylinder", along, 4.7, 0.35, 9.4, 0.45, 0.45, c, { m = "Metal", axis = "up" })
	for _, y in { 1.2, 7.4 } do
		p("RiserClip", "Block", along, y, 0.3, 0.75, 0.25, 0.6, STEEL, { m = "Metal" })
	end
	p("RiserStem", "Cylinder", along, 4.6, 0.75, 0.6, 0.2, 0.2, STEEL, { m = "Metal", axis = "out" })
	p("RiserWheel", "Cylinder", along, 4.6, 1.02, 0.12, 1.1, 1.1, "#9b2f22", { m = "Metal", axis = "out" })
	p("RiserHub", "Cylinder", along, 4.6, 1.08, 0.12, 0.4, 0.4, "#c9ccc4", { m = "Metal", axis = "out", tier = "fine" })
end

-- A bookcase of manuals and box files.
local function manuals(p: OnWall, along: number, w: number, seed: number)
	for _, e in { -1, 1 } do
		p("CaseSide", "Block", along + e * (w / 2 - 0.08), 3.1, 0.7, 0.16, 6.2, 1.3, OLD_WOOD, { m = "Wood", solid = true })
	end
	p("CaseBack", "Block", along, 3.1, 0.08, w - 0.34, 6.1, 0.1, "#5c4c3a", { m = "Wood" })
	for j = 0, 4 do
		p("CaseShelf", "Block", along, 0.15 + j * 1.48, 0.7, w - 0.33, 0.14, 1.25, OLD_WOOD, { m = "Wood" })
		if j < 4 then
			local a = along - w / 2 + 0.35
			local k = 0
			while a < along + w / 2 - 0.75 do
				local r = (seed + j * 11 + k * 7) % 9
				local thick, tall = 0.24 + (r % 3) * 0.1, 0.85 + (r % 4) * 0.1
				if r ~= 4 then
					p("Manual", "Block", a + thick / 2, 0.22 + j * 1.48 + tall / 2, 0.68, thick, tall, 0.85, ({ "#5b2e2a", "#2f4a3a", "#7a6a3f", "#33435c", "#8a8471" })[(r + k) % 5 + 1], { m = "Fabric", tier = "fine" })
				end
				a += thick + 0.05
				k += 1
			end
		end
	end
end

-- A framed poster in the station's hand: a drawing over two words.
local function poster(p: OnWall, along: number, up: number, kind: string, words: string, bg: string)
	p("PosterFrame", "Block", along, up, 0.06, 2.9, 3.9, 0.12, DARK, { m = "Metal" })
	p("Poster", "Block", along, up, 0.1, 2.6, 3.6, 0.12, bg, {})
	p("PosterWords", "Block", along, up - 1.3, 0.17, 2.5, 0.85, 0.04, bg, { text = words, tc = "#f2e9c8", ts = "none", font = "Oswald", pad = 0.04 })
	if kind == "lamp" then
		-- A light switched off: its shade, its bulb, a bar through it.
		p("Art", "Block", along, up + 1.35, 0.17, 0.1, 0.7, 0.04, "#f2e9c8")
		p("Art", "Block", along, up + 0.85, 0.18, 1.5, 0.45, 0.04, "#f2e9c8")
		p("Art", "Ball", along, up + 0.42, 0.18, 0.6, 0.6, 0.08, YELLOW, { s = "Egg" })
		p("Art", "Block", along, up + 0.6, 0.23, 2, 0.16, 0.03, "#9b2f22", { lean = 0.7 })
	else
		-- An ear and the waves it hears.
		p("Art", "Ball", along - 0.5, up + 0.5, 0.17, 0.85, 1.35, 0.08, "#e6b896", { s = "Egg" })
		p("Art", "Ball", along - 0.45, up + 0.55, 0.21, 0.42, 0.8, 0.06, "#b98a68", { s = "Egg" })
		for k = 0, 2 do
			p("Art", "Block", along + 0.25 + k * 0.32, up + 0.5, 0.18, 0.12, 0.6 + k * 0.4, 0.04, "#f2e9c8")
		end
	end
end

-- An oil drum: two rolled ribs, a cap.
local function drum(add: any, u: number, Y: number, v: number, c: string)
	add("Drum", "Cylinder", u, Y + 1.6, v, 3.2, 2.1, 2.1, c, { m = "Metal", rz = HALF_PI, solid = true })
	for _, y in { 0.12, 1.1, 2.1, 3.12 } do
		add("DrumRib", "Cylinder", u, Y + y, v, 0.14, 2.22, 2.22, c, { m = "Metal", rz = HALF_PI })
	end
	add("DrumCap", "Cylinder", u + 0.55, Y + 3.26, v, 0.16, 0.36, 0.36, DARK, { m = "Metal", rz = HALF_PI, tier = "fine" })
end

-- A wooden reel of cable standing on its rims (its axle along u).
local function reel(add: any, u: number, Y: number, v: number, r: number, c: string)
	for _, e in { -1, 1 } do
		add("ReelRim", "Cylinder", u + e * 0.85, Y + r, v, 0.2, r * 2, r * 2, "#a58357", { m = "WoodPlanks", solid = true })
		add("ReelHub", "Cylinder", u + e * 0.98, Y + r, v, 0.1, 0.6, 0.6, STEEL, { m = "Metal", tier = "fine" })
	end
	for k = 0, 4 do
		add("ReelCable", "Cylinder", u - 0.6 + k * 0.3, Y + r, v, 0.29, r * 1.5 + (k % 2) * 0.08, r * 1.5 + (k % 2) * 0.08, c, { m = "Rubber" })
	end
end

-- An ammunition-style crate: planks, two battens, rope handles, a stencil.
local function crate(add: any, u: number, y: number, v: number, w: number, h: number, d: number, words: string, face: string)
	add("StoreCrate", "Block", u, y + h / 2, v, w, h, d, "#5d6b48", { m = "WoodPlanks", solid = true })
	for _, e in { -1, 1 } do
		add("CrateBatten", "Block", u + e * (w / 2 - 0.3), y + h / 2, v, 0.3, h + 0.06, d + 0.12, "#4a5639", { m = "Wood" })
	end
	add("CrateWords", "Block", u, y + h / 2, v + (if face == "v+" then d / 2 + 0.03 else -d / 2 - 0.03), w - 1, h * 0.45, 0.04, "#5d6b48", { ry = FACE[face], text = words, tc = "#e8e2c6", ts = "none", font = "Oswald", pad = 0.04 })
end

local function dressing(add: any)
	local Y1, Y2, Y3 = Bunker.Y1, Bunker.Y2, Bunker.Y3
	local function wall(Y: number, face: string, at: number): OnWall
		return wallOf(add, Y, face, at)
	end
	-- A worn yellow guide line down each corridor's floor.
	add("GuideLine", "Block", 0, Y1 + 0.015, 32, 0.3, 0.03, 26, "#c9a63a", { m = "SmoothPlastic" })
	add("GuideLine", "Block", -8, Y2 + 0.015, 62, 40, 0.03, 0.3, "#c9a63a", { m = "SmoothPlastic" })
	add("GuideLine", "Block", -15, Y3 + 0.015, 62, 27, 0.03, 0.3, "#c9a63a", { m = "SmoothPlastic" })
	-- ---- Level 1 ----
	noticeBoard(wall(Y1, "u-", 6), -2.4, 3.8, 2)
	noticeBoard(wall(Y1, "u-", 4), 31, 3.8, 4)
	riser(wall(Y1, "u-", 4), 44, "#7c8a92")
	riser(wall(Y1, "u+", -4), 41, "#a0522d")
	radiator(wall(Y1, "u-", 4), 28.6, 2.6)
	-- The generator hall: a tool board over a workbench, drums of oil, a riser.
	local g = wall(Y1, "v+", 46)
	g("BenchTop", "Block", -8.6, 3, 1.2, 7, 0.3, 2.3, OLD_WOOD, { m = "WoodPlanks", solid = true })
	for _, e in { -3.2, 3.2 } do
		g("BenchLeg", "Block", -8.6 + e, 1.43, 1.2, 0.35, 2.86, 1.9, STEEL, { m = "Metal" })
	end
	g("BenchShelf", "Block", -8.6, 0.9, 1.2, 6, 0.15, 1.8, STEEL, { m = "Metal" })
	g("ToolChest", "Block", -10.4, 3.55, 1.2, 1.8, 0.8, 0.9, "#9b2f22", { m = "Metal" })
	g("ToolChestLid", "Block", -10.4, 4, 1.2, 1.86, 0.12, 0.96, "#7c241a", { m = "Metal" })
	g("Vice", "Block", -6.6, 3.5, 1.7, 0.6, 0.7, 1, "#3d4a5a", { m = "Metal" })
	g("ViceBar", "Cylinder", -6.6, 3.4, 2.4, 1.1, 0.14, 0.14, "#c9ccc4", { m = "Metal" })
	g("ToolBoard", "Block", -8.6, 6, 0.1, 6.4, 3, 0.2, "#7d6b56", { m = "Wood" })
	for k, t in { { -11, 1.7, 0.22 }, { -10.2, 1.4, 0.28 }, { -9.4, 1.1, 0.2 }, { -8.6, 1.9, 0.26 }, { -7.8, 1.5, 0.2 }, { -7, 1.2, 0.24 }, { -6.2, 1.8, 0.2 } } do
		g("ToolShaft", "Block", t[1], 6.9 - t[2] / 2, 0.26, t[3], t[2], 0.12, if k % 2 == 0 then "#b3262e" else "#c9ccc4", { m = "Metal" })
		g("ToolHead", "Block", t[1], 6.95, 0.28, t[3] * (if k % 3 == 0 then 3.4 else 2.1), 0.34, 0.16, "#9aa3a8", { m = "Metal" })
	end
	drum(add, -12, Y1, 68, "#33526b")
	drum(add, -9.7, Y1, 68.2, "#33526b")
	drum(add, -12.1, Y1, 65.6, "#8a4a2a")
	riser(wall(Y1, "u+", -14), 53, "#7c8a92")
	-- The quarters: a rug, foot lockers at the bunks' ends, a poster.
	add("Rug", "Block", 12.4, Y1 + 0.03, 21, 8.4, 0.06, 6, "#6b2f2a", { m = "Fabric" })
	add("RugBand", "Block", 12.4, Y1 + 0.05, 21, 7.6, 0.06, 5.2, "#b59a5e", { m = "Fabric" })
	add("RugField", "Block", 12.4, Y1 + 0.07, 21, 7.2, 0.06, 4.8, "#7c3a33", { m = "Fabric" })
	poster(wall(Y1, "v+", 14), 9, 6, "lamp", "LIGHTS OUT", "#33435c")
	noticeBoard(wall(Y1, "v+", 14), 13.4, 3.8, 1)
	-- ---- Level 2 ----
	-- The long corridor: filing cabinets, boards, radiators, posters between the doors.
	filing(wall(Y2, "v+", 58), -12.6, 4, 2)
	noticeBoard(wall(Y2, "v-", 66), -9, 4.8, 3)
	radiator(wall(Y2, "v-", 66), -9, 3.4)
	poster(wall(Y2, "v-", 66), -25.4, 6, "ear", "KEEP LISTENING", "#7c3a33")
	poster(wall(Y2, "v+", 58), -25.4, 6, "lamp", "SAVE POWER", "#2f4a3a")
	radiator(wall(Y2, "v+", 58), -25.4, 3)
	riser(wall(Y2, "v-", 66), 9, "#a0522d")
	riser(wall(Y2, "v+", 58), 10, "#7c8a92")
	-- The radio room: manuals, a listening poster.
	manuals(wall(Y2, "u-", -8), 74, 6, 3)
	poster(wall(Y2, "u-", -8), 80, 6, "ear", "EVERY WORD COUNTS", "#33435c")
	-- The map room: filing, manuals, a chalkboard of the station's plan.
	filing(wall(Y2, "v+", 40), -28.2, 4, 1)
	manuals(wall(Y2, "u-", -8), 52.6, 6, 6)
	local ch = wall(Y2, "u-", -8)
	ch("ChalkFrame", "Block", 45.4, 5.9, 0.08, 7, 4.1, 0.16, WOOD, { m = "Wood" })
	ch("Chalkboard", "Block", 45.4, 5.9, 0.13, 6.6, 3.7, 0.16, "#25382f", { m = "Slate" })
	ch("ChalkRail", "Block", 45.4, 3.85, 0.3, 6.6, 0.14, 0.5, WOOD, { m = "Wood" })
	for k, b in { { 47.4, 6.9, 1.5, 0.9 }, { 45.2, 6.9, 1.5, 0.9 }, { 43.2, 6.9, 1.1, 0.9 }, { 46.3, 4.9, 2.2, 0.9 }, { 43.6, 4.9, 1.7, 0.9 } } do
		-- (Rooms, each a chalk outline, a line from one to the next.)
		for _, e in { -1, 1 } do
			ch("Chalk", "Block", b[1], b[2] + e * b[4] / 2, 0.22, b[3], 0.05, 0.02, "#dfe5dc")
			ch("Chalk", "Block", b[1] + e * b[3] / 2, b[2], 0.22, 0.05, b[4], 0.02, "#dfe5dc")
		end
		if k <= 2 then
			ch("Chalk", "Block", b[1] - 1.1, b[2], 0.22, 0.65, 0.05, 0.02, "#f2c230")
		end
	end
	ch("Chalk", "Block", 45.2, 5.9, 0.22, 0.05, 1.1, 0.02, "#f2c230")
	-- The mess: a poster and a radiator.
	radiator(wall(Y2, "u+", -8), 80, 3)
	-- The washroom: tiles round the sinks' wall side, a radiator.
	radiator(wall(Y2, "u+", -8), 53, 3)
	-- The junction room: reels of spare cable, crates.
	reel(add, -32.2, Y2, 52.4, 1.5, "#2a2a2a")
	reel(add, -35, Y2, 52.2, 1.2, "#9b2f22")
	-- ---- Level 3 ----
	crate(add, -36.6, Y3, 52.4, 4, 1.8, 2.4, "RATIONS", "v+")
	crate(add, -36.4, Y3 + 1.8, 52.3, 3.4, 1.6, 2.2, "BATTERIES", "v+")
	crate(add, -32.4, Y3, 52.6, 3, 1.8, 2.4, "CABLE", "v+")
	drum(add, -44, Y3, 57.2, "#4d5d40")
	poster(wall(Y3, "v+", 58), -22, 6, "ear", "WHO GOES THERE?", "#7c3a33")
	radiator(wall(Y3, "v+", 58), -14, 3.4)
	riser(wall(Y3, "v-", 66), -20, "#a0522d")
	riser(wall(Y3, "v+", 58), -6, "#7c8a92")
	-- The command room: the station's badge painted on the floor, files and manuals, risers.
	for k, r in { { 9, "#9b2f22" }, { 8.4, "#e0d9c0" }, { 7.6, "#3c4a5a" } } do
		add("FloorBadge", "Cylinder", 15, Y3 + 0.01 + k * 0.012, 61.5, 0.02, r[1] :: number, r[1] :: number, r[2] :: string, { m = "SmoothPlastic", rz = HALF_PI })
	end
	add("FloorBadgeNo", "Block", 15, Y3 + 0.065, 61.5, 3.6, 5, 0.02, "#3c4a5a", { text = "9", tc = "#f2e9c8", ts = "none", font = "Oswald", pad = 0.02, ry = HALF_PI, rx = HALF_PI, t = 1 })
	filing(wall(Y3, "u+", 0), 50, 4, 3)
	manuals(wall(Y3, "u-", 30), 53, 6, 2)
	riser(wall(Y3, "u-", 30), 70, "#7c8a92")
	riser(wall(Y3, "u+", 0), 67.6, "#a0522d")
end

-- Everything in the bunker (world-aligned frame round the island's middle).
function Bunker.pieces(): { Piece }
	local out, add = list()
	for _, r in Bunker.ROOMS do
		roomShell(add, r)
	end
	furnish(add)
	dressing(add)
	silo(add)
	-- The officers' notes, on Level 2.
	for k, n in Bunker.NOTES do
		local digit = Bunker.CMD_CODE[k]
		local ry = FACE[n.face]
		add("Note", "Block", n.u, n.y, n.v, 1.3, 1.3, 0.03, "#fff3a8", { ry = ry, text = `{n.who}:\nThe {n.nth}\nfigure is {digit}`, tc = "#2a2a2a", ts = "none", font = "PermanentMarker", pad = 0.08 })
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- The Warp menu's spot by the boathouse (on foot, facing its door).
function Bunker.warpSpot(): { [string]: number }
	local u, v = 2, 0
	local x, z = Bunker.toWorld(u, v)
	local lx, lz = Bunker.toWorld(Bunker.BOAT.u1, 0)
	return { x = x, y = Bunker.groundAt(u, v), z = z, lx = lx, lz = lz }
end


return Bunker
