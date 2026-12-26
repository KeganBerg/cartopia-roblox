--!strict
-- The Meridian Reserve: the Financial District's landmark bank (Kegan's approved heist plan,
-- 2026-12-24), and the Hideout, the crews' garage at the back of its block where every heist is
-- planned (shared/Heists, server/Heists, client/Heist).
--
-- By day the Reserve is a walk-in bank: a granite forecourt with flags and a fountain, a portico of
-- eight columns under a pediment with a gold clock, bronze doors, a banking hall under coffered
-- ceilings and chandeliers, a teller line behind glass, back offices, a security room full of
-- camera screens and, at the back, the vault behind its huge round door. Round the back: the
-- loading dock (its roll-up door, the alarm panel beside it, the getaway van backed up to it), and
-- across the yard, the Hideout.
--
-- Block space: a across the block, l along it, y over the street's top (shared/Metro.Y); the
-- block's middle at a = l = 0. The Reserve faces +l: Park Street (the city's -v), whose boulevard
-- stands the block's front 12 further back (shared/Metro.inset). Behind it (-l) is Hill Street.
--
-- Plain arithmetic: shared/Metro (the block it takes), shared/Heists (the heist's spots), the tests
-- and the preview tools use it; client/Reserve builds it from Reserve.pieces() (QuestProps-style
-- pieces: n, s, u (a), y, v (l), w, h, d, c, m, rx/ry/rz, t, solid, text, light, tier ("far" |
-- "near" | "fine"), tag ("vault" the round door, "rollup" the dock's door, "siren" the alarm lamps)).

local Reserve = {}

export type Piece = { [string]: any }

Reserve.NAME = "The Meridian Reserve"
Reserve.HIDEOUT = "The Hideout"
Reserve.I, Reserve.J = 11, 7
Reserve.KEY = "380,7" -- shared/Metro.LANDMARKS' key ("<u line>,<j>")
Reserve.BU, Reserve.BV = 570, 11890 -- the block's middle (city u, v)
Reserve.CITY_YAW = -3 * math.pi / 4 -- shared/Metro.YAW
Reserve.YAW = Reserve.CITY_YAW + math.pi -- the block frame's turn (its +l is the city's -v)
Reserve.STREET_Y = 21 -- shared/Metro.Y
Reserve.PLAZA = 0.4 -- the forecourt's top over the street (the sidewalks' height)
Reserve.P = 4 -- the podium's top: every floor inside the bank
Reserve.LOT = 163 -- the block's edge (inside the sidewalks: shared/Metro.LOTS)
Reserve.FRONT = 151 -- ...and on Park Street's side, the boulevard's 12 further back
-- The bank's outer walls (their middles), and its halls' height.
Reserve.A0, Reserve.A1 = -72, 72
Reserve.L0, Reserve.L1 = -44, 84
Reserve.H = 40
Reserve.NEAR = 760 -- the whole Reserve within this (everything but the fine detail)
Reserve.FINE = 190 -- the fine detail within this
Reserve.G = 0.6 -- the Hideout's and the yard's floor (a slab on the forecourt's paving)

local HALF_PI = math.pi / 2
local P = Reserve.P
local A0, A1, L0, L1 = Reserve.A0, Reserve.A1, Reserve.L0, Reserve.L1
local H = Reserve.H
local PLAZA = Reserve.PLAZA
local G = Reserve.G

local COS, SIN = math.cos(Reserve.CITY_YAW), math.sin(Reserve.CITY_YAW)
-- Block (a, l) to the world (x, z), and back; a height over the street to the world's.
function Reserve.toWorld(a: number, l: number): (number, number)
	local u, v = Reserve.BU - a, Reserve.BV - l
	return u * COS + v * SIN, -u * SIN + v * COS
end
function Reserve.toBlock(x: number, z: number): (number, number)
	local u, v = x * COS - z * SIN, x * SIN + z * COS
	return Reserve.BU - u, Reserve.BV - v
end
function Reserve.worldY(y: number): number
	return Reserve.STREET_Y + y
end
-- A spot in the world: { x, y (its floor), z, yaw (the way a person there faces) } from block
-- (a, l), standing at height y, facing (da, dl).
function Reserve.spot(a: number, l: number, y: number, da: number?, dl: number?): { [string]: number }
	local x, z = Reserve.toWorld(a, l)
	local fa, fl = da or 0, dl or 1
	local x2, z2 = Reserve.toWorld(a + fa, l + fl)
	return { x = x, y = Reserve.worldY(y), z = z, yaw = math.atan2(-(x2 - x), -(z2 - z)) }
end
-- On the Reserve's block (its whole lot).
function Reserve.onBlock(x: number, z: number, margin: number?): boolean
	local a, l = Reserve.toBlock(x, z)
	local m = margin or 0
	return math.abs(a) <= Reserve.LOT + m and l >= -Reserve.LOT - m and l <= Reserve.FRONT + m
end

-- ---------------------------------------------------------------------------------------------
-- The rooms and the heist's spots (block a, l).

-- The vault: behind the round door in the back offices' back wall.
Reserve.VAULT = { a0 = -71, a1 = 11, l0 = -43, l1 = -8 }
Reserve.VAULT_DOOR = { a = -16, l = -7, r = 7, y = 7.2, hinge = -23.6 } -- its middle, radius, hinge's a
-- The security room (back right) and the loading bay (between it and the vault).
Reserve.SECURITY = { a0 = 41, a1 = 71, l0 = -43, l1 = -8 }
Reserve.BAY = { a0 = 13, a1 = 39, l0 = -43, l1 = -8 }
Reserve.ROLLUP = { a0 = 16, a1 = 36, h = 13 } -- the dock's roll-up door in the back wall (l = L0)
-- The loading dock: its raised platform behind the bay, the van backed up to it.
Reserve.DOCK = { a0 = 8, a1 = 46, l0 = -58, l1 = -45 }
Reserve.VAN = { a = 26, l = -71 } -- the parked getaway van's middle (its back to the dock)
-- The Hideout's garage, across the yard at the block's back corner, its door onto Hill Street.
Reserve.GARAGE = { a0 = -152, a1 = -98, l0 = -150, l1 = -104 }
Reserve.GARAGE_DOOR = { a0 = -138, a1 = -112 }
Reserve.TABLE = { a = -125, l = -124 } -- the planning table's middle
Reserve.TELLER_WALL = 18 -- the wall behind the teller line (the back offices behind it)

-- Where things happen in a heist at the Reserve (shared/Heists reads these): each a spot.
function Reserve.spots(): { [string]: any }
	local out: { [string]: any } = {}
	out.table = Reserve.spot(Reserve.TABLE.a, Reserve.TABLE.l - 6, G, 0, 1) -- before the planning table
	out.start = Reserve.spot(38, -51, P, 0, 1) -- the crew on the dock, facing its door
	out.panel = Reserve.spot(42, -47.5, P, 0, 1) -- the alarm panel by the roll-up door
	out.drill = Reserve.spot(Reserve.VAULT_DOOR.a, -2.5, P, 0, -1) -- before the vault door
	out.loot = Reserve.spot(-16, -24, P, 0, -1) -- in the vault, among the gold
	out.load = Reserve.spot(26, -54, P, 0, -1) -- the dock's edge, the van's open back doors
	out.monitors = Reserve.spot(56, -36, P, 0, -1) -- the security room's screens
	out.van = Reserve.spot(Reserve.VAN.a, -96, PLAZA, 0, -1) -- the getaway van, out in the yard
	out.lobby = Reserve.spot(0, 70, P, 0, -1) -- inside the front doors
	return out
end

-- Inside the bank (its rooms and halls), at feet height y over the street.
function Reserve.inBank(x: number, y: number, z: number): boolean
	local a, l = Reserve.toBlock(x, z)
	return a > A0 and a < A1 and l > L0 and l < L1 and y > P - 3 and y < P + H
end
function Reserve.inVault(x: number, z: number): boolean
	local a, l = Reserve.toBlock(x, z)
	local v = Reserve.VAULT
	return a > v.a0 and a < v.a1 and l > v.l0 and l < v.l1
end

-- ---------------------------------------------------------------------------------------------
-- The building.

local GRANITE = "#d9d4ca"
local GRANITE_D = "#bfb8aa"
local GRANITE_DD = "#9e9686"
local DARKSTONE = "#2f3236"
local MARBLE = "#f3efe6"
local MARBLE_V = "#d8cfbf"
local MARBLE_G = "#3d5a4c" -- green marble inlays
local BRONZE = "#8a6a3a"
local BRONZE_L = "#b08a4a"
local GOLD = "#d4af37"
local STEEL = "#8e989f"
local STEEL_D = "#5b646b"
local STEEL_L = "#c7ced3"
local WOOD = "#5b3a24"
local WOOD_L = "#8a5a3a"
local GREEN = "#14452f"
local NAVY = "#14253f"
local CONCRETE = "#a7a49e"
local ASPHALT = "#3a3b3d"
local BRICK = "#7b3f2e"
local PLASTER = "#efe9dc"
local CARPET = "#6b1f2a"

local function add(out: { Piece }, n: string, s: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, o: { [string]: any }?): Piece
	local p: Piece = { n = n, s = s, u = a, y = y, v = l, w = w, h = h, d = d, c = c, tier = "near" }
	if o then
		for k, x in o do
			p[k] = x
		end
	end
	table.insert(out, p)
	return p
end
Reserve.add = add

-- A wall along a (from a0 to a1 at l) or along l (from l0 to l1 at a), `t` thick (2), from y0 to
-- y1, with gaps: { from, to, top? } (a doorway: open from y0 up to top, the wall over it).
local function wallA(out: { Piece }, l: number, a0: number, a1: number, y0: number, y1: number, c: string, gaps: { { number } }?, o: { [string]: any }?, t: number?)
	local th = t or 2
	local cuts: { { number } } = table.clone(gaps or {})
	table.sort(cuts, function(x: { number }, y: { number }): boolean
		return x[1] < y[1]
	end)
	local at = a0
	for _, g in cuts do
		if g[1] > at then
			add(out, "Wall", "Block", (at + g[1]) / 2, (y0 + y1) / 2, l, g[1] - at, y1 - y0, th, c, o)
		end
		local top = g[3] or y1
		if top < y1 then
			add(out, "Lintel", "Block", (g[1] + g[2]) / 2, (top + y1) / 2, l, g[2] - g[1], y1 - top, th, c, o)
		end
		at = g[2]
	end
	if a1 > at then
		add(out, "Wall", "Block", (at + a1) / 2, (y0 + y1) / 2, l, a1 - at, y1 - y0, th, c, o)
	end
end
local function wallL(out: { Piece }, a: number, l0: number, l1: number, y0: number, y1: number, c: string, gaps: { { number } }?, o: { [string]: any }?, t: number?)
	local th = t or 2
	local cuts: { { number } } = table.clone(gaps or {})
	table.sort(cuts, function(x: { number }, y: { number }): boolean
		return x[1] < y[1]
	end)
	local at = l0
	for _, g in cuts do
		if g[1] > at then
			add(out, "Wall", "Block", a, (y0 + y1) / 2, (at + g[1]) / 2, th, y1 - y0, g[1] - at, c, o)
		end
		local top = g[3] or y1
		if top < y1 then
			add(out, "Lintel", "Block", a, (top + y1) / 2, (g[1] + g[2]) / 2, th, y1 - top, g[2] - g[1], c, o)
		end
		at = g[2]
	end
	if l1 > at then
		add(out, "Wall", "Block", a, (y0 + y1) / 2, (at + l1) / 2, th, y1 - y0, l1 - at, c, o)
	end
end
Reserve.wallA, Reserve.wallL = wallA, wallL

-- Panels lining a room's inside wall: boards with dark seams between them, a kick board along the
-- floor and a trim band under the ceiling, broken round openings. f: axis "a" (the wall runs along
-- a, at l = at) or "l" (runs along l, at a = at); dir is the way into the room (+1/-1); s0..s1 the
-- stretch along the wall; y0/y1 floor and ceiling; gaps {s0, s1, top} (top = the opening's head).
-- look: c (boards), kick, trim colours, m (material), w (board width), dado (y of a rail, or nil),
-- low (boards' colour under the rail).
export type Lining = { axis: string, at: number, dir: number, s0: number, s1: number, y0: number, y1: number, gaps: { { number } }? }
function Reserve.lining(out: { Piece }, f: Lining, look: { [string]: any })
	local T = 0.2
	local function put(n: string, s: number, ds: number, y: number, h: number, t: number, c: string, o: { [string]: any })
		local off = f.at + f.dir * t / 2
		if f.axis == "a" then
			add(out, n, "Block", s, y, off, ds, h, t, c, o)
		else
			add(out, n, "Block", off, y, s, t, h, ds, c, o)
		end
	end
	local m = look.m or "Metal"
	local kickH, trimH = 0.8, 0.6
	local function boards(a0: number, a1: number, b0: number, b1: number)
		-- one run of boards from a0 to a1 along the wall, b0..b1 high
		local len = a1 - a0
		if len < 0.6 or b1 - b0 < 0.4 then
			return
		end
		local n = math.max(1, math.round(len / (look.w or 5)))
		local step = len / n
		for k = 0, n - 1 do
			local s = a0 + (k + 0.5) * step
			local function band(lo: number, hi: number, c: string)
				put("WallPanel", s, step - 0.24, (lo + hi) / 2, hi - lo, T, c, { m = m })
			end
			if look.dado and look.dado > b0 + 0.4 and look.dado < b1 - 0.4 then
				band(b0, look.dado - 0.12, look.low or look.c)
				band(look.dado + 0.12, b1, look.c)
			else
				band(b0, b1, look.c)
			end
		end
		if look.dado and look.dado > b0 + 0.4 and look.dado < b1 - 0.4 then
			put("DadoRail", (a0 + a1) / 2, len, look.dado, 0.3, T + 0.12, look.trim, { m = "Metal", tier = "fine" })
		end
	end
	local yb, yt = f.y0 + kickH, f.y1 - trimH
	local cuts: { { number } } = table.clone(f.gaps or {})
	table.sort(cuts, function(x: { number }, y: { number }): boolean
		return x[1] < y[1]
	end)
	local at = f.s0
	local function run(a0: number, a1: number)
		if a1 - a0 < 0.3 then
			return
		end
		put("KickBoard", (a0 + a1) / 2, a1 - a0, f.y0 + kickH / 2, kickH, T + 0.15, look.kick, { m = m, solid = true })
		boards(a0, a1, yb, yt)
	end
	for _, g in cuts do
		run(at, g[1])
		local top = g[3] or f.y1
		if top < yt then
			boards(g[1], g[2], top + 0.3, yt)
		end
		at = g[2]
	end
	run(at, f.s1)
	put("TrimBand", (f.s0 + f.s1) / 2, f.s1 - f.s0, f.y1 - trimH / 2, trimH, T + 0.15, look.trim, { m = "Metal" })
end

-- A grand room's wall dressed (the Reserve's hall, the Exchange's showroom): pilasters with a base
-- and a cap, and a framed panel in each bay between them, run s0..s1 along the wall in `bays` bays.
-- rows are the panels' heights { bottom, top }; look: panel, frame, pilaster, cap colours, and
-- sconce (a lamp's height on every pilaster).
export type Panels = { axis: string, at: number, dir: number, s0: number, s1: number, y0: number, y1: number, bays: number, rows: { { number } }, pilasters: boolean? }
function Reserve.panels(out: { Piece }, f: Panels, look: { [string]: any })
	-- One block on the wall: s along it, y up, ds long, h high, from `back` to `back + t` off it.
	local function put(n: string, s: number, y: number, ds: number, h: number, back: number, t: number, c: string, o: { [string]: any })
		local off = f.at + f.dir * (back + t / 2)
		if f.axis == "a" then
			add(out, n, "Block", s, y, off, ds, h, t, c, o)
		else
			add(out, n, "Block", off, y, s, t, h, ds, c, o)
		end
	end
	local PW = 1.8
	local step = (f.s1 - f.s0 - PW) / f.bays
	if f.pilasters ~= false then
		for k = 0, f.bays do
			local s = f.s0 + PW / 2 + k * step
			put("HallPilaster", s, (f.y0 + f.y1) / 2, PW, f.y1 - f.y0 - 0.4, 0.04, 0.3, look.pilaster, { m = "Marble" })
			put("PilasterBase", s, f.y0 + 0.5, PW + 0.5, 1, 0, 0.5, look.cap, { m = "Metal" })
			put("PilasterCap", s, f.y1 - 0.5, PW + 0.6, 1, 0, 0.55, look.cap, { m = "Metal" })
			if look.sconce then
				put("SconcePlate", s, look.sconce - 0.8, 0.6, 1.5, 0.34, 0.14, look.cap, { m = "Metal", tier = "fine" })
				put("SconceGlass", s, look.sconce + 0.5, 0.7, 1.4, 0.5, 0.6, "#fff1cf", { m = "Neon", tier = "fine" })
			end
		end
	end
	for k = 1, f.bays do
		local s = f.s0 + PW / 2 + (k - 0.5) * step
		local w = step - PW - 1.8
		for _, row in f.rows do
			local y, h = (row[1] + row[2]) / 2, row[2] - row[1]
			put("HallPanel", s, y, w, h - 0.2, 0, 0.12, look.panel, { m = look.m or "Marble" })
			for _, e in { -1, 1 } do
				put("PanelFrame", s, y + e * (h / 2 - 0.12), w + 0.3, 0.24, 0, 0.22, look.frame, { m = "Metal", tier = "fine" })
				put("PanelFrame", s + e * (w / 2), y, 0.24, h - 0.48, 0, 0.22, look.frame, { m = "Metal", tier = "fine" })
			end
		end
	end
end

-- A fluted column: plinth, base ring, shaft (fluted), capital with its volutes, abacus.
local function column(out: { Piece }, a: number, l: number, y0: number, h: number, r: number)
	add(out, "ColumnPlinth", "Block", a, y0 + 0.6, l, r * 2.9, 1.2, r * 2.9, GRANITE_D, { m = "Limestone", solid = true })
	add(out, "ColumnTorus", "Cylinder", a, y0 + 1.6, l, 0.8, r * 2.5, r * 2.5, GRANITE, { m = "Limestone", rz = HALF_PI })
	add(out, "Column", "Cylinder", a, y0 + h / 2, l, h - 4, r * 2, r * 2, GRANITE, { m = "Limestone", rz = HALF_PI, solid = true, shadow = true })
	for k = 0, 9 do
		local ang = k / 10 * math.pi * 2
		add(out, "Flute", "Block", a + math.cos(ang) * (r + 0.02), y0 + h / 2, l + math.sin(ang) * (r + 0.02), 0.25, h - 6, 0.25, GRANITE_D, { m = "Limestone", tier = "fine" })
	end
	add(out, "Capital", "Cylinder", a, y0 + h - 1.9, l, 1.4, r * 2.5, r * 2.5, GRANITE, { m = "Limestone", rz = HALF_PI })
	for _, e in { -1, 1 } do
		add(out, "Volute", "Cylinder", a + e * r * 1.25, y0 + h - 1.6, l, r * 2.2, 1.1, 1.1, GRANITE_D, { m = "Limestone", ry = HALF_PI, tier = "fine" })
	end
	add(out, "Abacus", "Block", a, y0 + h - 0.6, l, r * 3, 1.2, r * 3, GRANITE_D, { m = "Limestone" })
end

-- A flag on a pole, its fabric hung out along +a.
local function flag(out: { Piece }, a: number, l: number, colours: { string })
	add(out, "FlagBase", "Cylinder", a, PLAZA + 0.5, l, 1, 2.4, 2.4, DARKSTONE, { m = "Granite", rz = HALF_PI, solid = true })
	add(out, "FlagPole", "Cylinder", a, PLAZA + 15, l, 28, 0.5, 0.5, STEEL_L, { m = "Metal", rz = HALF_PI })
	add(out, "FlagFinial", "Ball", a, PLAZA + 29.2, l, 0.9, 0.9, 0.9, GOLD, { m = "Metal" })
	for k, c in colours do
		add(out, "Flag", "Block", a + 3.2, PLAZA + 27.2 - (k - 1) * 1.4, l, 6, 1.4, 0.12, c, { m = "Fabric" })
	end
end

-- A planter box with a clipped tree in it.
local function planter(out: { Piece }, a: number, l: number, y: number)
	add(out, "Planter", "Block", a, y + 1.3, l, 8, 2.6, 8, DARKSTONE, { m = "Granite", solid = true })
	add(out, "PlanterSoil", "Block", a, y + 2.66, l, 7.2, 0.12, 7.2, "#4a3727", { m = "Ground" })
	add(out, "TreeTrunk", "Cylinder", a, y + 5, l, 5, 0.8, 0.8, "#5a4330", { m = "Wood", rz = HALF_PI })
	add(out, "TreeTop", "Ball", a, y + 9.4, l, 6.4, 6, 6.4, "#3c6b35", { s = "Egg", m = "Grass" })
	add(out, "TreeTop", "Ball", a + 0.8, y + 11.3, l - 0.6, 4.4, 4, 4.4, "#477a3d", { s = "Egg", m = "Grass", tier = "fine" })
end

-- A street lamp: a dark post, a bronze lantern on top.
local function lamp(out: { Piece }, a: number, l: number, y: number)
	add(out, "LampFoot", "Cylinder", a, y + 0.5, l, 1, 1.8, 1.8, DARKSTONE, { m = "Metal", rz = HALF_PI })
	add(out, "LampPost", "Cylinder", a, y + 6, l, 11, 0.55, 0.55, DARKSTONE, { m = "Metal", rz = HALF_PI })
	add(out, "LampSeat", "Block", a, y + 11.55, l, 1.9, 0.2, 1.9, BRONZE, { m = "Metal" })
	add(out, "LampGlass", "Block", a, y + 12.65, l, 1.5, 2, 1.5, "#fff1c9", { m = "Glass", lamp = "#ffd27a" })
	for _, ea in { -1, 1 } do
		for _, el in { -1, 1 } do
			add(out, "LampCage", "Block", a + ea * 0.82, y + 12.65, l + el * 0.82, 0.2, 2.1, 0.2, BRONZE, { m = "Metal" })
		end
	end
	add(out, "LampCap", "Block", a, y + 13.85, l, 2.2, 0.4, 2.2, DARKSTONE, { m = "Metal" })
end

-- A bench: two stone feet, wooden slats, facing +l (turn 0) or -l (turn = pi).
local function bench(out: { Piece }, a: number, l: number, y: number, back: number)
	for _, e in { -2.6, 2.6 } do
		add(out, "BenchFoot", "Block", a + e, y + 0.75, l, 0.8, 1.5, 2, GRANITE_D, { m = "Limestone", solid = true })
	end
	for k = 0, 2 do
		add(out, "BenchSlat", "Block", a, y + 1.6, l - 0.65 + k * 0.65, 6.8, 0.2, 0.5, WOOD_L, { m = "WoodPlanks", solid = k == 1 })
	end
	add(out, "BenchBack", "Block", a, y + 2.6, l + back * 1.05, 6.8, 1.6, 0.2, WOOD_L, { m = "WoodPlanks" })
	for _, e in { -2.6, 2.6 } do
		add(out, "BenchArm", "Block", a + e, y + 2.6, l + back * 1.05, 0.3, 1.6, 0.3, DARKSTONE, { m = "Metal" })
	end
end

-- A wooden crate with corner posts and braces (shared/PropDetail's measure, the game's crates).
local function crate(out: { Piece }, a: number, y: number, l: number, s: number, c: string?)
	local wood = c or "#a0784a"
	add(out, "Crate", "Block", a, y + s / 2, l, s, s, s, wood, { m = "WoodPlanks", solid = true })
	local t = math.max(0.18, s * 0.08)
	for _, ea in { -1, 1 } do
		for _, el in { -1, 1 } do
			add(out, "CratePost", "Block", a + ea * (s / 2 - t / 2 + 0.02), y + s / 2, l + el * (s / 2 - t / 2 + 0.02), t, s + 0.02, t, "#6e5030", { m = "Wood" })
		end
	end
	for _, el in { -1, 1 } do
		add(out, "CrateBrace", "Block", a, y + s / 2, l + el * (s / 2 + 0.03), s * 1.25, t, 0.06, "#6e5030", { m = "Wood", rz = 0.785 })
	end
	add(out, "CrateStencil", "Block", a + s / 2 + 0.03, y + s / 2, l, 0.04, s * 0.3, s * 0.5, "#2b2b2b", { m = "SmoothPlastic", tier = "fine" })
end

-- An office desk: a wooden top on a modesty panel and pedestal drawers, a monitor, keyboard, a
-- swivel chair behind it. Faces +l (the chair's side is -l) or turned a half (face = -1).
Reserve.lamp, Reserve.planter, Reserve.bench, Reserve.flag, Reserve.crate = lamp, planter, bench, flag, crate

local function desk(out: { Piece }, a: number, l: number, face: number)
	local f = face
	add(out, "Desk", "Block", a, P + 2.9, l, 7, 0.3, 3.4, WOOD_L, { m = "Wood", solid = true })
	add(out, "DeskPanel", "Block", a, P + 1.45, l + f * 1.5, 6.6, 2.6, 0.2, WOOD, { m = "Wood" })
	add(out, "DeskDrawers", "Block", a + 2.4, P + 1.4, l, 1.8, 2.8, 3, WOOD, { m = "Wood", solid = true })
	for k = 0, 2 do
		add(out, "DrawerPull", "Block", a + 2.4, P + 0.6 + k * 0.9, l - f * 1.53, 0.8, 0.12, 0.08, BRONZE_L, { m = "Metal", tier = "fine" })
	end
	add(out, "MonitorFoot", "Block", a - 0.8, P + 3.1, l + f * 0.7, 1.2, 0.1, 0.8, "#222222", { m = "Metal" })
	add(out, "MonitorNeck", "Block", a - 0.8, P + 3.6, l + f * 0.85, 0.2, 1, 0.2, "#222222", { m = "Metal" })
	add(out, "Monitor", "Block", a - 0.8, P + 4.6, l + f * 0.8, 2.6, 1.6, 0.15, "#1a1a1a", { m = "Metal" })
	add(out, "Screen", "Block", a - 0.8, P + 4.6, l + f * 0.72, 2.3, 1.3, 0.02, "#3d7cc9", { m = "Neon", t = 0.1 })
	add(out, "Keyboard", "Block", a - 0.8, P + 3.08, l - f * 0.4, 2, 0.06, 0.7, "#2b2b2b", { m = "SmoothPlastic" })
	add(out, "Mouse", "Block", a + 0.8, P + 3.08, l - f * 0.4, 0.3, 0.08, 0.45, "#2b2b2b", { m = "SmoothPlastic", tier = "fine" })
	add(out, "Paper", "Block", a + 1.6, P + 3.07, l + f * 0.4, 1.2, 0.04, 1.6, "#fafafa", { m = "SmoothPlastic", tier = "fine" })
	-- The chair: a seat on a column over five feet, its back.
	local cl = l - f * 2.6
	add(out, "ChairSeat", "Block", a, P + 2.1, cl, 2, 0.4, 2, "#262a30", { m = "Fabric", solid = true })
	add(out, "ChairBack", "Block", a, P + 3.4, cl - f * 0.95, 2, 2.2, 0.3, "#262a30", { m = "Fabric" })
	add(out, "ChairColumn", "Cylinder", a, P + 1.07, cl, 1.66, 0.3, 0.3, STEEL_D, { m = "Metal", rz = HALF_PI })
	for k = 0, 4 do
		local ang = k / 5 * math.pi * 2
		add(out, "ChairFoot", "Block", a + math.cos(ang) * 0.6, P + 0.14, cl + math.sin(ang) * 0.6, 1.2, 0.2, 0.2, STEEL_D, { m = "Metal", ry = -ang })
	end
end

-- A filing cabinet against a wall, its drawers facing (fa, fl) (one of them 0).
local function cabinet(out: { Piece }, a: number, l: number, fa: number, fl: number)
	local alongA = fl ~= 0 -- its front runs along a
	add(out, "Cabinet", "Block", a, P + 2.6, l, if alongA then 2.2 else 2.4, 5.2, if alongA then 2.4 else 2.2, "#7d868c", { m = "Metal", solid = true })
	for k = 0, 3 do
		add(out, "CabinetDrawer", "Block", a + fa * 1.22, P + 0.75 + k * 1.25, l + fl * 1.22, if alongA then 2 else 0.06, 1.1, if alongA then 0.06 else 2, "#8f989e", { m = "Metal" })
		add(out, "CabinetPull", "Block", a + fa * 1.27, P + 1 + k * 1.25, l + fl * 1.27, if alongA then 0.8 else 0.08, 0.12, if alongA then 0.08 else 0.8, STEEL_L, { m = "Metal", tier = "fine" })
	end
end

-- A ring of `n` short segments round (a, y) in the a-y plane, at l (a disc's rim, a wheel).
local function ring(out: { Piece }, name: string, a: number, y: number, l: number, r: number, thick: number, depth: number, c: string, o: { [string]: any }, n: number)
	local seg = 2 * math.pi * r / n * 1.08
	for k = 0, n - 1 do
		local ang = (k + 0.5) / n * math.pi * 2
		local q = table.clone(o)
		q.rz = ang + HALF_PI
		add(out, name, "Block", a + math.cos(ang) * r, y + math.sin(ang) * r, l, seg, thick, depth, c, q)
	end
end

local function outside(out: { Piece })
	local LOT, FRONT = Reserve.LOT, Reserve.FRONT
	-- The forecourt: pale granite setts over the whole block, a darker border, banded paving.
	add(out, "Forecourt", "Block", 0, PLAZA / 2 - 0.5, (FRONT - LOT) / 2, 2 * LOT, PLAZA + 1, FRONT + LOT, "#cfc9bd", { m = "Pavement", solid = true, tier = "far" })
	add(out, "ForecourtBorder", "Block", 0, PLAZA + 0.02, 112 + (FRONT - 4 - 112) / 2, 2 * LOT - 8, 0.04, FRONT - 4 - 112, "#b9b2a4", { m = "Pavement" })
	for k = -3, 3 do
		add(out, "PavingBand", "Block", k * 22, PLAZA + 0.04, 133, 3, 0.04, 34, "#a99f8f", { m = "Pavement" })
	end
	-- The podium under the whole bank, its front run out under the portico.
	-- (Its back flush with the bank's back wall: the loading dock's own platform is behind it.)
	add(out, "Podium", "Block", 0, P / 2, (L0 - 1 + 98) / 2, A1 - A0 + 8, P, 98 - (L0 - 1), GRANITE_D, { m = "Limestone", solid = true, tier = "far" })
	add(out, "PodiumLip", "Block", 0, P - 0.2, (L0 - 0.5 + 98.5) / 2, A1 - A0 + 9, 0.3, 98.5 - (L0 - 0.5), GRANITE, { m = "Limestone" })
	-- The front steps, down from the portico to the forecourt, cheeks either side with lamps.
	local STEPS = 8
	for k = 1, STEPS do
		local top = P - (k - 1) * (P - PLAZA) / STEPS
		local lk = 98 + (k - 0.5) * 2.2
		add(out, "Step", "Block", 0, (top + PLAZA) / 2 - 0.25, lk, 116, top - PLAZA + 0.5, 2.2, if k % 2 == 0 then GRANITE else MARBLE, { m = "Limestone", solid = true })
	end
	for _, e in { -1, 1 } do
		add(out, "StepCheek", "Block", e * 61, P / 2 + 0.6, 107, 6, P + 1.2, 18, GRANITE_DD, { m = "Limestone", solid = true })
		add(out, "CheekCap", "Block", e * 61, P + 1.3, 107, 6.6, 0.2, 18.6, GRANITE, { m = "Limestone" })
		lamp(out, e * 61, 105, P + 1.4)
		lamp(out, e * 61, 111, P + 1.4)
	end
	-- The portico: eight columns, the entablature with the bank's name, the pediment and clock.
	for k = -3.5, 3.5 do
		column(out, k * 15, 92, P, 32, 1.8)
	end
	-- (Their backs stop inside the front wall, 83 to 85: 2.5 studs deeper, they hung in the hall.)
	add(out, "Architrave", "Block", 0, P + 33.3, 89.75, 118, 2.6, 11.5, GRANITE, { m = "Limestone", solid = true, tier = "far" })
	add(out, "Frieze", "Block", 0, P + 36, 89.65, 118, 2.8, 11.3, GRANITE_D, { m = "Limestone" })
	add(out, "FriezeName", "Block", 0, P + 36, 95.35, 76, 2.5, 0.1, GRANITE_D, { m = "Limestone", text = "THE MERIDIAN RESERVE", tc = GOLD, ts = "#5a4a2e", font = "Garamond", pad = 0.04, ry = math.pi, glow = true })
	add(out, "Cornice", "Block", 0, P + 37.8, 90.25, 122, 0.9, 12.5, GRANITE, { m = "Limestone" })
	for k = -14, 14 do
		add(out, "Dentil", "Block", k * 4, P + 37.1, 96.3, 1.2, 0.6, 0.6, GRANITE_D, { m = "Limestone", tier = "fine" })
	end
	for _, e in { -1, 1 } do
		add(out, "Pediment", "Wedge", e * 29.5, P + 42.25, 89.75, 11.5, 8.5, 59, GRANITE, { m = "Limestone", ry = if e > 0 then -HALF_PI else HALF_PI, tier = "far" })
	end
	-- The clock in the pediment: a gold ring, a cream face, its hands and twelve marks.
	add(out, "ClockRing", "Cylinder", 0, P + 41.2, 95.6, 0.5, 6.6, 6.6, GOLD, { m = "Metal", ry = HALF_PI })
	add(out, "ClockFace", "Cylinder", 0, P + 41.2, 95.9, 0.2, 5.6, 5.6, "#f7f0dc", { m = "SmoothPlastic", ry = HALF_PI })
	for k = 0, 11 do
		local ang = k / 12 * math.pi * 2
		add(out, "ClockMark", "Block", math.sin(ang) * 2.3, P + 41.2 + math.cos(ang) * 2.3, 96.03, 0.22, 0.6, 0.06, "#2b2b2b", { rz = -ang, tier = "fine" })
	end
	add(out, "ClockHand", "Block", 0.5, P + 41.6, 96.03, 0.25, 1.9, 0.06, "#1b1b1b", { rz = -0.9 })
	add(out, "ClockHand", "Block", -0.2, P + 42.1, 96.05, 0.2, 2.2, 0.06, "#1b1b1b", { rz = 0.2 })
	-- The bronze front doors: three tall doorways between the middle columns, each with a bronze
	-- frame, a transom bar and its pair of doors standing open, swung in against the jambs.
	for k = -1, 1 do
		local a = k * 15
		for _, e in { -1, 1 } do
			add(out, "DoorJamb", "Block", a + e * 4.3, P + 9, L1 + 1.25, 0.6, 18, 0.5, BRONZE, { m = "Metal" })
			local da = a + e * 3.85
			add(out, "FrontDoor", "Block", da, P + 8.35, L1 - 2.95, 0.3, 16.6, 3.9, "#6e5228", { m = "Metal", solid = true })
			add(out, "DoorGlass", "Block", da - e * 0.17, P + 10, L1 - 2.95, 0.06, 10, 2.6, "#2c3d4f", { m = "Glass", t = 0.2 })
			add(out, "DoorBar", "Block", da - e * 0.25, P + 8, L1 - 4.4, 0.2, 4, 0.3, BRONZE_L, { m = "Metal", tier = "fine" })
		end
		add(out, "DoorHead", "Block", a, P + 17.6, L1 + 1.2, 9.2, 0.8, 0.5, BRONZE, { m = "Metal" })
		add(out, "Transom", "Block", a, P + 16.8, L1 + 1.05, 8, 0.8, 0.2, BRONZE_L, { m = "Metal" })
	end
	-- The flags along the forecourt's front; planters, benches, lamps; the fountain.
	flag(out, -36, 138, { "#14253f", "#f5f5f5", "#b0262c" })
	flag(out, 0, 140, { GOLD, "#14253f", GOLD })
	flag(out, 36, 138, { "#1d5e3a", "#f5f5f5", "#1d5e3a" })
	for _, at in { { -96, 124 }, { 96, 124 }, { -96, 70 }, { 96, 70 }, { -96, 16 }, { 96, 16 } } do
		planter(out, at[1], at[2], PLAZA)
	end
	for _, e in { -1, 1 } do
		bench(out, e * 80, 97, PLAZA, -1)
		bench(out, e * 80, 43, PLAZA, -1)
		-- (Beside the monument sign, not in front of its name.)
		lamp(out, e * 100, 140, PLAZA)
		lamp(out, e * 120, 60, PLAZA)
	end
	add(out, "FountainBasin", "Cylinder", 0, PLAZA + 1, 128, 2, 22, 22, GRANITE_D, { m = "Limestone", rz = HALF_PI, solid = true })
	add(out, "FountainWater", "Cylinder", 0, PLAZA + 2.06, 128, 0.2, 19.8, 19.8, "#5fa8c9", { m = "Glass", t = 0.25, rz = HALF_PI })
	add(out, "FountainColumn", "Cylinder", 0, PLAZA + 4.4, 128, 6.8, 2.2, 2.2, GRANITE, { m = "Limestone", rz = HALF_PI, solid = true })
	add(out, "FountainBowl", "Cylinder", 0, PLAZA + 8.1, 128, 0.7, 7.4, 7.4, GRANITE, { m = "Limestone", rz = HALF_PI })
	add(out, "FountainCoin", "Cylinder", 0, PLAZA + 9.4, 128, 0.4, 2.6, 2.6, GOLD, { m = "Metal", ry = HALF_PI })
	add(out, "FountainJet", "Block", 0, PLAZA + 8.6, 128, 0.6, 0.6, 0.6, "#bfe7f7", { t = 0.6, spray = { rate = 24, speed = 15, life = 1.2, size = 0.5, spread = 12 } })
	-- The monument sign on the forecourt's corner.
	add(out, "MonumentBase", "Block", -118, PLAZA + 1, 132, 26, 2, 5, DARKSTONE, { m = "Granite", solid = true })
	add(out, "Monument", "Block", -118, PLAZA + 4.5, 132, 24, 5, 3, "#1f2226", { m = "Granite", solid = true })
	add(out, "MonumentName", "Block", -118, PLAZA + 5, 133.56, 21, 2.4, 0.1, "#1f2226", { text = "THE MERIDIAN RESERVE", tc = GOLD, ts = "none", font = "Garamond", pad = 0.06, ry = math.pi, glow = true })
	add(out, "MonumentLine", "Block", -118, PLAZA + 3.3, 133.56, 14, 0.15, 0.1, GOLD, { m = "Metal" })
	add(out, "MonumentEst", "Block", -118, PLAZA + 2.7, 133.56, 9, 0.9, 0.1, "#1f2226", { text = "EST. 1888", tc = "#d8c9a0", ts = "none", font = "Garamond", pad = 0.08, ry = math.pi })
	-- Bollards in a line across the forecourt's front corners (a car can't drive up the steps).
	for k = 0, 7 do
		for _, e in { -1, 1 } do
			local a = e * (72 + k * 10)
			add(out, "Bollard", "Cylinder", a, PLAZA + 1.5, 146, 3, 1.2, 1.2, DARKSTONE, { m = "Metal", rz = HALF_PI, solid = true })
			add(out, "BollardBand", "Cylinder", a, PLAZA + 2.6, 146, 0.3, 1.26, 1.26, BRONZE_L, { m = "Metal", rz = HALF_PI, tier = "fine" })
		end
	end
	-- The sides: a lawn strip each side of the bank with a row of clipped trees.
	for _, e in { -1, 1 } do
		add(out, "Lawn", "Block", e * 118, PLAZA + 0.1, -10, 36, 0.2, 60, "#5f8a4a", { m = "Grass" })
		for k = 0, 2 do
			planter(out, e * 118, -30 + k * 20, PLAZA + 0.2)
		end
	end
	-- The back yard: asphalt from Hill Street's sidewalk to the dock and the Hideout, bay lines,
	-- light poles, a dumpster, a fence between the bank's yard and the Hideout's.
	add(out, "Yard", "Block", 0, G / 2 + PLAZA / 2, (-LOT - 50) / 2, 2 * LOT, G - PLAZA, LOT - 50, ASPHALT, { m = "Asphalt", solid = true, tier = "far" })
	for k = 0, 5 do
		add(out, "BayLine", "Block", 60 + k * 14, G + 0.02, -118, 0.4, 0.04, 22, "#f2f2f2", { m = "SmoothPlastic" })
	end
	add(out, "DriveArrow", "Block", Reserve.VAN.a, G + 0.02, -122, 1.2, 0.04, 10, "#f2f2f2", { m = "SmoothPlastic" })
	for _, e in { -1, 1 } do
		add(out, "DriveArrow", "Block", Reserve.VAN.a + e * 1.1, G + 0.02, -128, 0.9, 0.04, 3.6, "#f2f2f2", { m = "SmoothPlastic", ry = e * 0.6 })
	end
	for _, at in { { 0, -100 }, { 60, -100 }, { 120, -100 }, { -60, -60 } } do
		add(out, "YardPole", "Cylinder", at[1], G + 10, at[2], 20, 0.7, 0.7, STEEL_D, { m = "Metal", rz = HALF_PI })
		add(out, "YardPoleFoot", "Cylinder", at[1], G + 0.6, at[2], 1.2, 2, 2, CONCRETE, { m = "Concrete", rz = HALF_PI })
		add(out, "YardLamp", "Block", at[1], G + 20.3, at[2], 3, 0.6, 1.4, "#2b2b2b", { m = "Metal" })
		add(out, "YardLampGlass", "Block", at[1], G + 19.95, at[2], 2.6, 0.1, 1.1, "#fff6d8", { m = "Glass", lamp = "#ffe2a8" })
	end
	-- The dumpster by the dock: its bin, two lids, wheels and a side bar.
	add(out, "Dumpster", "Block", 56, G + 2.6, -62, 10, 4.4, 5.4, "#2f5d3a", { m = "Metal", solid = true })
	add(out, "DumpsterLid", "Block", 53.5, G + 4.95, -62, 4.9, 0.3, 5.6, "#262626", { m = "Plastic" })
	add(out, "DumpsterLid", "Block", 58.5, G + 4.95, -62, 4.9, 0.3, 5.6, "#262626", { m = "Plastic" })
	add(out, "DumpsterBar", "Block", 56, G + 3.4, -64.85, 10.4, 0.3, 0.3, STEEL, { m = "Metal" })
	for _, e in { -1, 1 } do
		for _, f in { -1, 1 } do
			add(out, "DumpsterWheel", "Cylinder", 56 + e * 4.2, G + 0.2, -62 + f * 2, 0.4, 0.8, 0.8, "#1b1b1b", { m = "Rubber", ry = HALF_PI })
		end
	end
	add(out, "DumpsterStencil", "Block", 56, G + 2.6, -64.75, 4, 1, 0.04, "#f5f5f5", { text = "RESERVE", tc = "#2f5d3a", ts = "none", font = "LuckiestGuy", pad = 0.08, tier = "fine" })
	-- The chain-link fence between the yards: posts, top rail, the mesh.
	for k = 0, 7 do
		local l = -160 + k * 8
		add(out, "FencePost", "Cylinder", -84, G + 4, l, 8, 0.35, 0.35, STEEL, { m = "Metal", rz = HALF_PI })
	end
	add(out, "FenceRail", "Cylinder", -84, G + 7.9, -132, 56, 0.25, 0.25, STEEL, { m = "Metal", ry = HALF_PI })
	add(out, "FenceMesh", "Block", -84, G + 3.95, -132, 0.08, 7.9, 56, "#9aa3a8", { m = "DiamondPlate", t = 0.55 })
	add(out, "FenceSign", "Block", -83.9, G + 5, -150, 3.2, 1.6, 0.06, "#c62828", { text = "PRIVATE", tc = "#ffffff", ts = "none", font = "LuckiestGuy", ry = -HALF_PI, pad = 0.1, tier = "fine" })
end

-- The bank's outer walls, windows, roof and its rooms' walls.
local function shell(out: { Piece })
	local front = { { -19, -11, P + 18 }, { -4, 4, P + 18 }, { 11, 19, P + 18 } }
	wallA(out, L1, A0, A1, P, P + H, GRANITE, front, { m = "Limestone", solid = true, tier = "far" })
	-- The back wall: the dock's roll-up door, a steel back door to the bay.
	local R = Reserve.ROLLUP
	wallA(out, L0, A0, A1, P, P + H, GRANITE, { { R.a0, R.a1, P + R.h } }, { m = "Limestone", solid = true, tier = "far" })
	wallL(out, A0, L0, L1, P, P + H, GRANITE, nil, { m = "Limestone", solid = true, tier = "far" })
	wallL(out, A1, L0, L1, P, P + H, GRANITE, nil, { m = "Limestone", solid = true, tier = "far" })
	-- A rusticated base course, pilasters and tall arched windows down the sides.
	for _, side in { -1, 1 } do
		local a = if side < 0 then A0 else A1
		add(out, "BaseCourse", "Block", a + side * 1.2, P + 3, (L0 + L1) / 2, 0.4, 6, L1 - L0, GRANITE_DD, { m = "Limestone" })
		for k = 0, 8 do
			local l = L0 + 6 + k * 14.5
			add(out, "Pilaster", "Block", a + side * 1.2, P + H / 2 + 3, l, 0.4, H - 6, 2.6, GRANITE_D, { m = "Limestone" })
			if k < 8 then
				local wl = l + 7.25
				if wl > -6 then
					add(out, "Window", "Block", a + side * 1.05, P + 21, wl, 0.2, 18, 6.4, "#2c3d4f", { m = "Glass", t = 0.1 })
					add(out, "WindowArch", "Cylinder", a + side * 1.05, P + 30, wl, 0.2, 6.4, 6.4, "#2c3d4f", { m = "Glass", t = 0.1, ry = 0, rz = 0, tier = "near" })
					add(out, "WindowBars", "Block", a + side * 1.25, P + 21, wl, 0.2, 18, 0.3, BRONZE, { m = "Metal", tier = "fine" })
					add(out, "WindowSill", "Block", a + side * 1.5, P + 11.7, wl, 1, 0.6, 7.6, GRANITE_D, { m = "Limestone" })
				end
			end
		end
	end
	add(out, "Cornice", "Block", 0, P + H + 0.7, (L0 + L1) / 2, A1 - A0 + 5, 1.4, L1 - L0 + 5, GRANITE_D, { m = "Limestone", tier = "far" })
	add(out, "Roof", "Block", 0, P + H + 1.6, (L0 + L1) / 2, A1 - A0, 0.6, L1 - L0, "#8e959a", { m = "Slate", solid = true, tier = "far" })
	add(out, "Attic", "Block", 0, P + H + 4, 30, A1 - A0 - 20, 4.2, 70, GRANITE, { m = "Limestone", tier = "far" })
	add(out, "AtticCap", "Block", 0, P + H + 6.3, 30, A1 - A0 - 18, 0.5, 72, GRANITE_D, { m = "Limestone" })
	-- Rooftop plant: two units and a vent.
	for _, a in { -40, 40 } do
		add(out, "RoofUnit", "Block", a, P + H + 4, -20, 12, 4.2, 8, "#9ea5aa", { m = "Metal" })
		add(out, "RoofFan", "Cylinder", a, P + H + 6.2, -20, 0.3, 5, 5, "#5b646b", { m = "Metal", rz = HALF_PI, tier = "fine" })
	end
	-- The dock's roll-up door (tag rollup: client/Reserve rolls it up into its housing).
	local mid, w = (R.a0 + R.a1) / 2, R.a1 - R.a0
	for k = 0, 12 do
		add(out, "Rollup", "Block", mid, P + 0.5 + k, L0 - 0.4, w - 0.2, 0.96, 0.4, if k % 2 == 0 then "#9aa3a8" else "#8e979c", { m = "Metal", solid = true, tag = "rollup" })
	end
	add(out, "RollupHousing", "Block", mid, P + R.h + 1, L0 - 1.8, w + 1, 2, 1.6, STEEL_D, { m = "Metal" })
	for _, e in { -1, 1 } do
		add(out, "RollupGuide", "Block", mid + e * (w / 2 + 0.3), P + R.h / 2, L0 - 1.1, 0.6, R.h, 0.6, STEEL_D, { m = "Metal" })
		-- Yellow-and-black bump posts either side of the door.
		add(out, "BumpPost", "Cylinder", mid + e * (w / 2 + 2), P + 2, L0 - 2.4, 4, 1, 1, "#f2c200", { m = "Metal", rz = HALF_PI, solid = true })
		add(out, "BumpBand", "Cylinder", mid + e * (w / 2 + 2), P + 2.4, L0 - 2.4, 0.6, 1.04, 1.04, "#1b1b1b", { m = "Metal", rz = HALF_PI, tier = "fine" })
	end
	-- The alarm's beacons (tag siren: client/Reserve flashes them red while a heist's alarm rings),
	-- one each side of the door high on the back wall.
	for _, e in { -1, 1 } do
		add(out, "SirenBase", "Block", mid + e * (w / 2 + 9), P + R.h + 3.4, L0 - 1.3, 1.6, 0.6, 0.6, "#2b2b2b", { m = "Metal" })
		add(out, "Siren", "Cylinder", mid + e * (w / 2 + 9), P + R.h + 4.4, L0 - 1.3, 1.4, 1.1, 1.1, "#7a1712", { m = "Glass", rz = HALF_PI, tag = "siren" })
	end
	add(out, "DockLight", "Block", mid, P + R.h + 3, L0 - 1.2, 2.4, 1, 1, "#2b2b2b", { m = "Metal" })
	add(out, "DockLightGlass", "Block", mid, P + R.h + 2.45, L0 - 1.2, 2, 0.1, 0.8, "#fff6d8", { m = "Glass", lamp = "#ffe2a8" })
	add(out, "DockSign", "Block", mid, P + R.h + 5.4, L0 - 1.05, 12, 2, 0.1, NAVY, { text = "DELIVERIES", tc = "#ffffff", ts = "none", font = "LuckiestGuy", pad = 0.1 })
	-- The alarm panel beside the roll-up door: a grey box with a keypad, its red light.
	local pa = 42
	add(out, "AlarmPanel", "Block", pa, P + 5, L0 - 1.3, 2.4, 3, 0.6, "#d7dbde", { m = "Metal" })
	add(out, "AlarmKeypad", "Block", pa, P + 4.6, L0 - 1.63, 1.4, 1.4, 0.06, "#2b2b2b", { m = "SmoothPlastic" })
	add(out, "AlarmScreen", "Block", pa, P + 5.9, L0 - 1.63, 1.6, 0.6, 0.06, "#7ee07e", { m = "Neon" })
	add(out, "AlarmLight", "Ball", pa + 0.9, P + 6.3, L0 - 1.65, 0.3, 0.3, 0.3, "#ff3b30", { m = "Neon" })
	add(out, "AlarmConduit", "Block", pa, P + 10.5, L0 - 1.1, 0.3, 8, 0.3, STEEL, { m = "Metal" })
	add(out, "AlarmBell", "Cylinder", pa, P + 15, L0 - 1.4, 0.8, 2.2, 2.2, "#c62828", { m = "Metal", ry = HALF_PI })
	-- The loading dock: a raised concrete platform, its rubber bumpers, steps down at the side, a
	-- steel edge plate.
	local D = Reserve.DOCK
	add(out, "Dock", "Block", (D.a0 + D.a1) / 2, (P + PLAZA) / 2, (D.l0 + D.l1) / 2, D.a1 - D.a0, P - PLAZA, D.l1 - D.l0, CONCRETE, { m = "Concrete", solid = true, tier = "far" })
	add(out, "DockEdge", "Block", (D.a0 + D.a1) / 2, P + 0.02, D.l0 + 0.6, D.a1 - D.a0, 0.04, 1.2, "#f2c200", { m = "DiamondPlate" })
	for _, a in { 18, 34 } do
		add(out, "DockBumper", "Block", a, P - 1.6, D.l0 - 0.3, 2.4, 2, 0.6, "#1b1b1b", { m = "Rubber" })
	end
	for k = 1, 4 do
		local top = P - k * (P - G) / 5
		add(out, "DockStep", "Block", D.a1 + (k - 0.5) * 1.4, (top + G) / 2, (D.l0 + D.l1) / 2 + 3, 1.4, top - G + 0.2, 6, CONCRETE, { m = "Concrete", solid = true })
	end
	add(out, "DockRail", "Block", D.a1 - 0.3, P + 1.8, (D.l0 + D.l1) / 2 - 3, 0.3, 0.2, 6, "#f2c200", { m = "Metal" })
	for _, l in { D.l0 + 1, D.l0 + 6.5 } do
		add(out, "DockRailPost", "Block", D.a1 - 0.3, P + 0.9, l, 0.3, 1.8, 0.3, "#f2c200", { m = "Metal" })
	end
	-- Pallets and crates on the dock.
	crate(out, 12, P, -50, 3.2)
	crate(out, 12, P + 3.2, -50, 2.4, "#b58955")
	add(out, "Pallet", "Block", 43, P + 0.3, -55, 4, 0.6, 3.4, "#a0784a", { m = "WoodPlanks", solid = true })
	add(out, "PalletWrap", "Block", 43, P + 2.1, -55, 3.6, 3, 3, "#e3f2fd", { m = "Glass", t = 0.35 })
	add(out, "PalletBox", "Block", 43, P + 2.1, -55, 3.2, 2.8, 2.6, "#b58955", { m = "Cardboard" })
end

-- The banking hall: marble floor, the teller line, ropes, benches, chandeliers, coffered ceiling.
local function hall(out: { Piece })
	local FL = 25 -- the teller line's front (the public side runs from here to the front wall)
	local TW = Reserve.TELLER_WALL -- the wall behind the tellers (the back offices behind it)
	add(out, "Floor", "Block", 0, P + 0.02, (TW + L1) / 2, A1 - A0 - 2, 0.04, L1 - TW - 2, MARBLE, { m = "Marble" })
	for i = -6, 6 do
		for j = 0, 5 do
			if (i + j) % 2 == 0 then
				add(out, "FloorCheck", "Block", i * 10, P + 0.05, FL + 6 + j * 10, 10, 0.04, 10, MARBLE_V, { m = "Marble", tier = "fine" })
			end
		end
	end
	-- The seal in the floor: a green marble disc, a gold ring and star.
	add(out, "FloorSeal", "Cylinder", 0, P + 0.08, 60, 0.04, 18, 18, MARBLE_G, { m = "Marble", rz = HALF_PI })
	add(out, "FloorSealRing", "Cylinder", 0, P + 0.1, 60, 0.04, 14, 14, GOLD, { m = "Metal", rz = HALF_PI })
	add(out, "FloorSealInner", "Cylinder", 0, P + 0.12, 60, 0.04, 12.6, 12.6, MARBLE_G, { m = "Marble", rz = HALF_PI })
	for k = 0, 3 do
		add(out, "FloorStar", "Block", 0, P + 0.14, 60, 11, 0.04, 1.2, GOLD, { m = "Metal", ry = k * math.pi / 4 })
	end
	-- The teller line: a marble-topped wooden counter across the hall, glass screens with bronze
	-- frames over it, a gate at its +a end; the windows' numbered signs and lamps.
	local cl = FL + 2
	local function counter(a0: number, a1: number)
		add(out, "TellerCounter", "Block", (a0 + a1) / 2, P + 2.1, cl, a1 - a0, 4.2, 3, WOOD, { m = "Wood", solid = true })
		add(out, "TellerTop", "Block", (a0 + a1) / 2, P + 4.35, cl, a1 - a0 + 0.4, 0.3, 3.6, MARBLE, { m = "Marble" })
		add(out, "TellerKick", "Block", (a0 + a1) / 2, P + 0.3, cl + 1.55, a1 - a0, 0.6, 0.1, "#2b1b10", { m = "Wood" })
		add(out, "TellerScreen", "Block", (a0 + a1) / 2, P + 7.8, cl, a1 - a0, 6.6, 0.2, "#e3f2fd", { m = "Glass", t = 0.6, solid = true })
		add(out, "ScreenRail", "Block", (a0 + a1) / 2, P + 11.2, cl, a1 - a0 + 0.2, 0.3, 0.4, BRONZE_L, { m = "Metal" })
	end
	counter(A0 + 1, 50)
	counter(58, A1 - 1)
	-- (The gate stands open, swung back into the tellers' aisle.)
	add(out, "TellerGate", "Block", 50.45, P + 1.85, cl - 3.4, 0.3, 3.6, 3.8, WOOD_L, { m = "Wood" })
	add(out, "GateTop", "Block", 50.45, P + 3.8, cl - 3.4, 0.6, 0.3, 4, BRONZE_L, { m = "Metal" })
	for a = -60, 44, 13 do
		add(out, "WindowFrame", "Block", a, P + 7.8, cl + 0.15, 0.4, 6.6, 0.4, BRONZE, { m = "Metal" })
	end
	local n = 1
	for a = -60, 31, 13 do
		add(out, "WindowSlot", "Block", a + 6.5, P + 4.65, cl + 0.15, 3, 0.3, 0.4, BRONZE_L, { m = "Metal", tier = "fine" })
		add(out, "WindowNumber", "Block", a + 6.5, P + 12.4, cl + 0.3, 2.6, 1.6, 0.1, NAVY, { text = tostring(n), tc = GOLD, ts = "none", font = "LuckiestGuy", pad = 0.14, ry = math.pi })
		add(out, "TellerLamp", "Block", a + 6.5, P + 4.65, cl - 0.6, 0.8, 0.3, 0.8, GREEN, { m = "Glass", tier = "fine" })
		n += 1
	end
	-- Queue ropes on brass posts, from the doors to the counter.
	for k = 0, 5 do
		for _, a in { -6, 6 } do
			local l = 36 + k * 6
			add(out, "RopePost", "Cylinder", a, P + 1.7, l, 3.4, 0.5, 0.5, GOLD, { m = "Metal", rz = HALF_PI })
			add(out, "RopeFoot", "Cylinder", a, P + 0.15, l, 0.3, 1.4, 1.4, GOLD, { m = "Metal", rz = HALF_PI })
			if k < 5 then
				add(out, "Rope", "Cylinder", a, P + 2.9, l + 3, 5.4, 0.3, 0.3, CARPET, { m = "Fabric", ry = HALF_PI })
			end
		end
	end
	-- A red runner from the doors to the queue.
	add(out, "Runner", "Block", 0, P + 0.09, 75, 10, 0.04, 16, CARPET, { m = "Fabric" })
	-- Writing desks for customers: a marble top on a bronze stand, pens on chains, slips.
	for _, a in { -40, 40 } do
		add(out, "WritingStand", "Cylinder", a, P + 2, 52, 4, 1.4, 1.4, BRONZE, { m = "Metal", rz = HALF_PI })
		add(out, "WritingTop", "Block", a, P + 4.2, 52, 10, 0.4, 3.6, MARBLE, { m = "Marble", solid = true })
		add(out, "WritingFoot", "Block", a, P + 0.2, 52, 4, 0.4, 3, BRONZE, { m = "Metal" })
		for _, e in { -3, 0, 3 } do
			add(out, "Slips", "Block", a + e, P + 4.45, 51.5, 1.4, 0.1, 1.8, "#f5f1e6", { m = "SmoothPlastic", tier = "fine" })
			add(out, "Pen", "Block", a + e + 0.9, P + 4.47, 52.8, 0.12, 0.12, 1, "#1b1b1b", { m = "SmoothPlastic", tier = "fine" })
		end
	end
	-- Benches along the side walls, a clock and a portrait over each.
	for _, side in { -1, 1 } do
		local a = side * (A1 - 4)
		for _, l in { 44, 64 } do
			add(out, "HallBench", "Block", a, P + 1.8, l, 3, 0.5, 10, WOOD_L, { m = "WoodPlanks", solid = true })
			add(out, "HallBenchBack", "Block", a + side * 1.3, P + 3.4, l, 0.4, 2.8, 10, WOOD_L, { m = "WoodPlanks" })
			for _, e in { -4.3, 4.3 } do
				add(out, "HallBenchLeg", "Block", a, P + 0.8, l + e, 2.6, 1.6, 0.6, WOOD, { m = "Wood" })
			end
		end
		-- A portrait of the founder in a gilt frame.
		local fa = side * (A1 - 1.15)
		add(out, "PortraitFrame", "Block", fa, P + 16, 54, 0.4, 10, 8, GOLD, { m = "Metal" })
		add(out, "Portrait", "Block", fa - side * 0.22, P + 16, 54, 0.06, 8.6, 6.6, "#3a2a20", { m = "SmoothPlastic" })
		add(out, "PortraitFace", "Ball", fa - side * 0.26, P + 17.2, 54, 0.06, 2.2, 1.8, "#d6b08c", { s = "Egg", tier = "near" })
		add(out, "PortraitCoat", "Block", fa - side * 0.26, P + 14.4, 54, 0.06, 3.4, 4.4, "#1b1b1b", { m = "SmoothPlastic" })
		add(out, "PortraitPlate", "Block", fa - side * 0.22, P + 11.35, 54, 0.06, 0.6, 3.4, GOLD, { m = "Metal", tier = "fine" })
	end
	-- The walls: marble panels in bronze frames between pilasters, a green marble band round the
	-- hall over them (bare limestone, 40 studs high, before).
	do
		local low, high = { P + 3, P + 23.5 }, { P + 28, P + 36.5 }
		local look = { panel = MARBLE, frame = BRONZE_L, pilaster = GRANITE_D, cap = BRONZE_L, sconce = P + 13 }
		local inA, inL = A1 - 1, L1 - 1
		for _, side in { -1, 1 } do
			Reserve.panels(out, { axis = "l", at = side * inA, dir = -side, s0 = 29, s1 = 79, y0 = P, y1 = P + 38.4, bays = 3, rows = { low, high } }, look)
			Reserve.panels(out, { axis = "a", at = inL, dir = -1, s0 = if side < 0 then -69 else 21, s1 = if side < 0 then -21 else 69, y0 = P, y1 = P + 38.4, bays = 3, rows = { low, high } }, look)
			add(out, "HallBand", "Block", side * (inA - 0.1), P + 25.8, (TW + 1 + inL) / 2, 0.2, 2, inL - TW - 1, MARBLE_G, { m = "Marble" })
		end
		Reserve.panels(out, { axis = "a", at = inL, dir = -1, s0 = -21, s1 = 21, y0 = P + 28, y1 = P + 38.4, bays = 3, rows = { high }, pilasters = false }, look)
		Reserve.panels(out, { axis = "a", at = TW + 1, dir = 1, s0 = -69, s1 = 69, y0 = P + 28, y1 = P + 38.4, bays = 8, rows = { high }, pilasters = false }, { panel = MARBLE_V, frame = BRONZE_L })
		add(out, "HallBand", "Block", 0, P + 25.8, inL - 0.1, inA * 2 - 0.4, 2, 0.2, MARBLE_G, { m = "Marble" })
		add(out, "HallBand", "Block", 0, P + 25.8, TW + 1.1, inA * 2 - 0.4, 2, 0.2, MARBLE_G, { m = "Marble" })
	end
	-- The big clock over the teller line.
	add(out, "HallClock", "Cylinder", 30, P + 22, TW + 1.3, 0.6, 6, 6, GOLD, { m = "Metal", ry = HALF_PI })
	add(out, "HallClockFace", "Cylinder", 30, P + 22, TW + 1.65, 0.2, 5.2, 5.2, "#f7f0dc", { ry = HALF_PI })
	add(out, "HallClockHand", "Block", 30.4, P + 22.5, TW + 1.78, 0.22, 1.8, 0.06, "#1b1b1b", { rz = -0.6, tier = "fine" })
	add(out, "HallClockHand", "Block", 29.8, P + 22.7, TW + 1.8, 0.2, 2.2, 0.06, "#1b1b1b", { rz = 0.3, tier = "fine" })
	-- Palms in brass pots in the corners.
	for _, at in { { A0 + 6, L1 - 6 }, { A1 - 6, L1 - 6 } } do
		add(out, "Pot", "Cylinder", at[1], P + 1.6, at[2], 3.2, 3.4, 3.4, BRONZE_L, { m = "Metal", rz = HALF_PI, solid = true })
		add(out, "PotSoil", "Cylinder", at[1], P + 3.25, at[2], 0.1, 3, 3, "#4a3727", { m = "Ground", rz = HALF_PI })
		add(out, "PalmTrunk", "Cylinder", at[1], P + 6, at[2], 5.6, 0.6, 0.6, "#7a5a3a", { m = "Wood", rz = HALF_PI })
		for k = 0, 5 do
			local ang = k / 6 * math.pi * 2
			add(out, "PalmLeaf", "Block", at[1] + math.cos(ang) * 1.6, P + 8.6, at[2] + math.sin(ang) * 1.6, 3.6, 0.1, 1.1, "#3f7a3a", { m = "Grass", ry = -ang, rz = -0.35 })
		end
	end
	-- The coffered ceiling: the plaster lid, a grid of gold-ribbed coffers, three chandeliers.
	add(out, "Ceiling", "Block", 0, P + H - 0.5, (TW + L1) / 2, A1 - A0 - 2, 1, L1 - TW - 2, PLASTER, { m = "Plaster", solid = true })
	for i = -6, 6 do
		add(out, "CofferRib", "Block", i * 10, P + H - 1.2, (TW + L1) / 2, 0.6, 0.4, L1 - TW - 2, GOLD, { m = "Metal" })
	end
	for j = 0, 5 do
		add(out, "CofferRib", "Block", 0, P + H - 1.25, FL + 4 + j * 10, A1 - A0 - 2, 0.3, 0.6, GOLD, { m = "Metal" })
	end
	for k = -1, 1 do
		local a, l = k * 36, 56
		add(out, "ChandelierChain", "Block", a, P + H - 4, l, 0.25, 6, 0.25, GOLD, { m = "Metal" })
		add(out, "ChandelierRing", "Cylinder", a, P + H - 7.2, l, 0.4, 7, 7, GOLD, { m = "Metal", rz = HALF_PI })
		add(out, "Chandelier", "Ball", a, P + H - 8, l, 3.2, 3.6, 3.2, "#fff1c9", { m = "Neon", t = 0.25, light = { colour = "#ffe2a8", range = 34, brightness = 1.1 } })
		for c = 0, 7 do
			local ang = c / 8 * math.pi * 2
			add(out, "Candle", "Cylinder", a + math.cos(ang) * 3.2, P + H - 6.6, l + math.sin(ang) * 3.2, 1, 0.3, 0.3, "#fff6d8", { m = "Neon", rz = HALF_PI, tier = "fine" })
		end
	end
	-- The wall behind the teller line (the back offices behind it), its doorway and the sign.
	wallA(out, TW, A0 + 1, A1 - 1, P, P + H, MARBLE, { { 48, 60, P + 11 } }, { m = "Marble", solid = true })
	add(out, "BackSignFrame", "Block", -20, P + 18, TW + 1.02, 31, 4, 0.04, BRONZE, { m = "Metal" })
	add(out, "BackSign", "Block", -20, P + 18, TW + 1.07, 30, 3.2, 0.06, NAVY, { text = "THE MERIDIAN RESERVE", tc = GOLD, ts = "none", font = "Garamond", pad = 0.08, ry = math.pi, glow = true })
	for _, e in { -1, 1 } do
		add(out, "StaffJamb", "Block", 54 + e * 6.2, P + 5.5, TW + 1.15, 0.4, 11, 0.3, BRONZE, { m = "Metal" })
	end
	add(out, "StaffSign", "Block", 54, P + 12.4, TW + 1.05, 6, 1.2, 0.1, NAVY, { text = "STAFF ONLY", tc = "#ffffff", ts = "none", font = "LuckiestGuy", pad = 0.12, ry = math.pi })
end

-- The back offices, the security room, the loading bay and the vault.
local function back(out: { Piece })
	local FL = Reserve.TELLER_WALL - 1 -- the teller wall's back face
	local V = Reserve.VAULT
	-- Floors: carpet tiles in the offices, concrete in the bay, steel plate in the vault.
	add(out, "OfficeFloor", "Block", 0, P + 0.02, (-5.8 + FL) / 2, A1 - A0 - 2, 0.04, FL + 5.8, "#4a4f57", { m = "Carpet" })
	add(out, "BayFloor", "Block", 26, P + 0.02, -25.5, 24, 0.04, 33, "#8a8780", { m = "Concrete" })
	add(out, "VaultFloor", "Block", (V.a0 + V.a1) / 2, P + 0.02, (V.l0 + V.l1) / 2, V.a1 - V.a0 - 1, 0.04, V.l1 - V.l0 - 1, "#6e7378", { m = "DiamondPlate" })
	add(out, "SecurityFloor", "Block", 56, P + 0.02, -25.5, 28, 0.04, 33, "#3d4148", { m = "Carpet" })
	-- The ceiling over the back (lower than the hall's), strip lights.
	add(out, "BackCeiling", "Block", 0, P + 15.5, (L0 + 1 + FL) / 2, A1 - A0 - 2, 1, FL - L0 - 1, PLASTER, { m = "Plaster", solid = true })
	for _, at in { { -40, 8 }, { 0, 8 }, { 40, 8 }, { 26, -25 }, { 56, -25 }, { -16, -26 } } do
		add(out, "StripLight", "Block", at[1], P + 14.9, at[2], 8, 0.2, 1.2, "#fbfbf2", { m = "Neon", light = { colour = "#f4f8ff", range = 24, brightness = 0.9 } })
	end
	-- The vault's front wall (its round door's hole), and its side wall; the bay and security
	-- room's walls (the bay is open to the offices, the security room has a door).
	local VD = Reserve.VAULT_DOOR
	wallA(out, -7, A0 + 1, 12, P, P + 15, STEEL_D, { { VD.a - 6.5, VD.a + 6.5, P + 13 } }, { m = "Metal", solid = true }, 2.4)
	wallL(out, 12, L0 + 1, -8.2, P, P + 15, STEEL_D, nil, { m = "Metal", solid = true }, 2)
	wallL(out, 40, L0 + 1, -8.2, P, P + 15, "#d8d2c6", nil, { m = "Plaster", solid = true })
	wallA(out, -7, 41, A1 - 1, P, P + 15, "#d8d2c6", { { 47, 54, P + 10 } }, { m = "Plaster", solid = true })
	add(out, "SecuritySign", "Block", 50.5, P + 11.4, -5.95, 6, 1.2, 0.1, "#b71c1c", { text = "SECURITY", tc = "#ffffff", ts = "none", font = "LuckiestGuy", pad = 0.12, ry = math.pi })
	-- The round vault door (tag vault: client/Reserve swings it open on its hinge): a thick steel
	-- disc, its rim, a wheel with spokes, bolts round it, the hinge's knuckles.
	local dl = VD.l + 1.6
	local dy = P + VD.y
	add(out, "VaultDoor", "Cylinder", VD.a, dy, dl, 2.4, VD.r * 2, VD.r * 2, STEEL, { m = "DiamondPlate", ry = HALF_PI, solid = true, tag = "vault" })
	ring(out, "VaultRim", VD.a, dy, dl + 1.3, VD.r - 0.5, 0.7, 0.3, STEEL_L, { m = "Metal", tag = "vault" }, 20)
	add(out, "VaultFace", "Cylinder", VD.a, dy, dl + 1.25, 0.1, VD.r * 2 - 2.6, VD.r * 2 - 2.6, "#a5aeb4", { m = "Metal", ry = HALF_PI, tag = "vault" })
	add(out, "VaultHub", "Cylinder", VD.a, dy, dl + 1.9, 1.4, 2, 2, STEEL_L, { m = "Metal", ry = HALF_PI, tag = "vault" })
	for k = 0, 2 do
		add(out, "VaultSpoke", "Block", VD.a, dy, dl + 2.4, 0.4, 6.4, 0.4, STEEL_L, { m = "Metal", rz = k * math.pi / 3, tag = "vault" })
	end
	ring(out, "VaultWheel", VD.a, dy, dl + 2.4, 3.2, 0.45, 0.45, STEEL_L, { m = "Metal", tag = "vault" }, 16)
	for k = 0, 11 do
		local ang = k / 12 * math.pi * 2
		add(out, "VaultBolt", "Cylinder", VD.a + math.cos(ang) * (VD.r - 1.6), dy + math.sin(ang) * (VD.r - 1.6), dl + 1.4, 0.5, 0.7, 0.7, GOLD, { m = "Metal", ry = HALF_PI, tag = "vault" })
	end
	add(out, "VaultDial", "Cylinder", VD.a + 4.6, dy + 2.4, dl + 1.45, 0.5, 1.3, 1.3, "#2b2b2b", { m = "Metal", ry = HALF_PI, tag = "vault" })
	-- Its back (seen once it swings open): a plate, the gearbox in the middle and the four locking
	-- bars out from it to the edge, their ends brass.
	add(out, "VaultBack", "Cylinder", VD.a, dy, dl - 1.3, 0.2, VD.r * 2 - 2.4, VD.r * 2 - 2.4, STEEL_L, { m = "Metal", ry = HALF_PI, tag = "vault" })
	add(out, "VaultBack", "Cylinder", VD.a, dy, dl - 1.8, 0.8, 3.2, 3.2, STEEL_D, { m = "Metal", ry = HALF_PI, tag = "vault" })
	add(out, "VaultBack", "Cylinder", VD.a, dy, dl - 2.25, 0.1, 1.6, 1.6, GOLD, { m = "Metal", ry = HALF_PI, tag = "vault", tier = "fine" })
	for k = 0, 3 do
		local ang = k * HALF_PI
		local len = VD.r - 1.4 - 1.6
		local mid = 1.6 + len / 2
		add(out, "VaultBack", "Block", VD.a + math.cos(ang) * mid, dy + math.sin(ang) * mid, dl - 1.6, 0.7, len, 0.4, STEEL_D, { m = "Metal", rz = ang + HALF_PI, tag = "vault" })
		add(out, "VaultBack", "Block", VD.a + math.cos(ang) * (VD.r - 1.2), dy + math.sin(ang) * (VD.r - 1.2), dl - 1.6, 0.9, 0.5, 0.42, GOLD, { m = "Metal", rz = ang + HALF_PI, tag = "vault", tier = "fine" })
	end
	for _, y in { 2.2, 11.6 } do
		add(out, "VaultHinge", "Cylinder", VD.hinge + 0.6, P + y, dl + 0.2, 2, 1.2, 1.2, STEEL_D, { m = "Metal", rz = HALF_PI })
	end
	-- The frame round the doorway on the wall's face, and the nameplate beside it.
	ring(out, "VaultFrame", VD.a, dy, VD.l + 1.35, VD.r + 0.7, 1.2, 0.3, "#4b545a", { m = "Metal" }, 24)
	add(out, "VaultNameplate", "Block", VD.a + 15, P + 10, VD.l + 1.25, 8, 1.4, 0.1, NAVY, { text = "VAULT 1", tc = GOLD, ts = "none", font = "Garamond", pad = 0.08, ry = math.pi })
	-- Inside the vault: gold bar racks down both side walls, deposit box walls at the back, cash
	-- on pallets, a barred inner gate.
	for _, side in { -1, 1 } do
		local a = if side < 0 then V.a0 + 3 else V.a1 - 3
		for k = 0, 3 do
			local l = -38 + k * 7.5
			add(out, "GoldRack", "Block", a, P + 4, l, 4, 0.3, 6.4, STEEL, { m = "Metal" })
			add(out, "GoldRack", "Block", a, P + 7.5, l, 4, 0.3, 6.4, STEEL, { m = "Metal" })
			for _, e in { -3, 3 } do
				add(out, "RackPost", "Block", a - side * 1.8, P + 5, l + e, 0.3, 10, 0.3, STEEL_D, { m = "Metal" })
				add(out, "RackPost", "Block", a + side * 1.8, P + 5, l + e, 0.3, 10, 0.3, STEEL_D, { m = "Metal" })
			end
			for _, shelf in { 4, 7.5 } do
				for g = 0, 4 do
					add(out, "GoldBar", "Block", a, P + shelf + 0.45, l - 2.4 + g * 1.2, 2.6, 0.6, 1, GOLD, { m = "Metal", tier = if g % 2 == 0 then "near" else "fine" })
				end
				add(out, "GoldBar", "Block", a, P + shelf + 1.05, l - 1.2, 2.6, 0.6, 1, GOLD, { m = "Metal", tier = "fine" })
				add(out, "GoldBar", "Block", a, P + shelf + 1.05, l + 1.2, 2.6, 0.6, 1, GOLD, { m = "Metal", tier = "fine" })
			end
		end
	end
	-- The back wall's deposit boxes: steel panels in a grid, a keyhole each.
	for i = 0, 7 do
		for j = 0, 4 do
			local a = V.a0 + 8 + i * 5
			add(out, "DepositBox", "Block", a, P + 2 + j * 2.4, V.l0 + 0.2, 4.6, 2.2, 0.4, if (i + j) % 3 == 0 then "#b7bec3" else "#a8b0b5", { m = "Metal" })
			add(out, "DepositKey", "Cylinder", a + 1.6, P + 2 + j * 2.4, V.l0 + 0.45, 0.1, 0.4, 0.4, GOLD, { m = "Metal", ry = HALF_PI, tier = "fine" })
		end
	end
	-- Cash on pallets in the middle: shrink-wrapped stacks of notes.
	for _, at in { { -26, -27 }, { -6, -27 } } do
		add(out, "CashPallet", "Block", at[1], P + 0.3, at[2], 5, 0.6, 4, "#a0784a", { m = "WoodPlanks", solid = true })
		for i = 0, 2 do
			for j = 0, 1 do
				add(out, "CashStack", "Block", at[1] - 1.6 + i * 1.6, P + 1.3, at[2] - 0.9 + j * 1.8, 1.4, 1.4, 1.6, "#4f7f4a", { m = "SmoothPlastic" })
				add(out, "CashBand", "Block", at[1] - 1.6 + i * 1.6, P + 1.3, at[2] - 0.9 + j * 1.8, 1.44, 0.3, 1.64, "#e8d9a8", { m = "SmoothPlastic", tier = "fine" })
			end
		end
	end
	add(out, "VaultLamp", "Block", -16, P + 14.9, -24, 0.2, 0.2, 0.2, "#000000", { t = 1, light = { colour = "#ffe9b0", range = 26, brightness = 1 } })
	-- Alarm beacons in the vault and over the offices (tag siren).
	for _, at in { { -40, -26 }, { 0, 6 }, { 56, -26 } } do
		add(out, "SirenBase", "Cylinder", at[1], P + 14.8, at[2], 0.4, 1.6, 1.6, "#2b2b2b", { m = "Metal", rz = HALF_PI })
		add(out, "Siren", "Cylinder", at[1], P + 14, at[2], 1.2, 1, 1, "#7a1712", { m = "Glass", rz = HALF_PI, tag = "siren" })
	end
	-- The back offices: desks in two rows, filing cabinets, a water cooler, a copier.
	-- (Clear of the vault door's swing: it opens out into the offices on its -a hinge.)
	for _, a in { -60, -46 } do
		desk(out, a, 12, 1)
		desk(out, a, 1, 1)
	end
	for _, a in { 22, 34 } do
		desk(out, a, 10, 1)
	end
	for k = 0, 3 do
		cabinet(out, -69.6, -1 + k * 3, 1, 0)
	end
	for k = 0, 2 do
		cabinet(out, 66 - k * 2.6, FL - 1.2, 0, -1)
	end
	add(out, "Cooler", "Block", 46, P + 2, FL - 1.1, 2.2, 4, 2.2, "#e8eaec", { m = "Plastic", solid = true })
	add(out, "CoolerJug", "Cylinder", 46, P + 5.2, FL - 1.1, 2.4, 1.8, 1.8, "#7fb8e0", { m = "Glass", t = 0.3, rz = HALF_PI })
	add(out, "CoolerTap", "Block", 46, P + 3, FL - 2.3, 0.3, 0.3, 0.3, "#3b82c4", { m = "Plastic", tier = "fine" })
	add(out, "Copier", "Block", 4, P + 2.4, FL - 1.5, 5, 4.8, 3, "#d7dbde", { m = "Plastic", solid = true })
	add(out, "CopierLid", "Block", 4, P + 4.95, FL - 1.5, 4.6, 0.3, 2.6, "#5b646b", { m = "Plastic" })
	add(out, "CopierTray", "Block", 6.8, P + 3, FL - 1.5, 1, 0.2, 2, "#f5f5f5", { m = "Plastic", tier = "fine" })
	-- The security room: a wall of camera screens over a long desk, two chairs, lockers.
	local SR = Reserve.SECURITY
	add(out, "MonitorWall", "Block", 56, P + 8.5, SR.l0 + 0.3, 24, 9, 0.6, "#1b1d21", { m = "Metal" })
	for i = 0, 3 do
		for j = 0, 2 do
			add(out, "CameraScreen", "Block", 46 + i * 6.6, P + 5.6 + j * 2.9, SR.l0 + 0.63, 6, 2.6, 0.06, if (i + j) % 2 == 0 then "#2d5a7a" else "#355f4a", { m = "Neon", t = 0.15 })
			add(out, "ScreenLabel", "Block", 46 + i * 6.6 - 2.3, P + 6.6 + j * 2.9, SR.l0 + 0.67, 1.2, 0.4, 0.04, "#e53935", { m = "Neon", tier = "fine" })
		end
	end
	add(out, "SecurityDesk", "Block", 56, P + 2.9, SR.l0 + 4, 24, 0.4, 4, "#2b2f35", { m = "Metal", solid = true })
	add(out, "SecurityDeskFront", "Block", 56, P + 1.4, SR.l0 + 5.8, 24, 2.8, 0.3, "#3a3f46", { m = "Metal" })
	for _, a in { 50, 62 } do
		add(out, "DeskConsole", "Block", a, P + 3.3, SR.l0 + 3.6, 5, 0.4, 2, "#1b1d21", { m = "SmoothPlastic" })
		for b = 0, 5 do
			add(out, "ConsoleButton", "Block", a - 2 + b * 0.8, P + 3.55, SR.l0 + 3.4, 0.4, 0.1, 0.4, if b % 2 == 0 then "#e53935" else "#43a047", { m = "Neon", tier = "fine" })
		end
		add(out, "GuardChairSeat", "Block", a, P + 2.1, SR.l0 + 8.5, 2.2, 0.4, 2.2, "#262a30", { m = "Fabric", solid = true })
		add(out, "GuardChairBack", "Block", a, P + 3.5, SR.l0 + 9.55, 2.2, 2.4, 0.3, "#262a30", { m = "Fabric" })
		add(out, "GuardChairColumn", "Cylinder", a, P + 1.1, SR.l0 + 8.5, 1.6, 0.3, 0.3, STEEL_D, { m = "Metal", rz = HALF_PI })
		add(out, "GuardChairFoot", "Cylinder", a, P + 0.19, SR.l0 + 8.5, 0.3, 2, 2, STEEL_D, { m = "Metal", rz = HALF_PI })
	end
	for k = 0, 3 do
		local l = -26 + k * 3.2
		add(out, "Locker", "Block", SR.a1 - 1.6, P + 3.6, l, 2.4, 7.2, 3, "#5d6d7e", { m = "Metal", solid = true })
		add(out, "LockerVents", "Block", SR.a1 - 2.82, P + 6, l, 0.06, 1, 2, "#4b5a68", { m = "Metal", tier = "fine" })
		add(out, "LockerHandle", "Block", SR.a1 - 2.84, P + 3.8, l + 1, 0.1, 0.8, 0.2, STEEL_L, { m = "Metal" })
	end
	add(out, "CoffeeMug", "Cylinder", 60, P + 3.4, SR.l0 + 5, 0.6, 0.5, 0.5, "#c62828", { m = "Plastic", rz = HALF_PI, tier = "fine" })
	-- The loading bay: pallet racks, a pallet jack, a cage of mail sacks, crates.
	for k = 0, 1 do
		local l = -36 + k * 14
		add(out, "BayRack", "Block", 14.5, P + 4, l, 3, 0.3, 10, "#e65100", { m = "Metal" })
		add(out, "BayRack", "Block", 14.5, P + 8, l, 3, 0.3, 10, "#e65100", { m = "Metal" })
		for _, e in { -4.8, 4.8 } do
			add(out, "BayRackPost", "Block", 14.5, P + 5.5, l + e, 3, 11, 0.3, "#1565c0", { m = "Metal" })
		end
		crate(out, 14.5, P + 4.15, l - 2, 2.4)
		crate(out, 14.5, P + 8.15, l + 2, 2.4, "#b58955")
	end
	add(out, "PalletJack", "Block", 22, P + 0.29, -14, 2.6, 0.5, 5, "#e53935", { m = "Metal", solid = true })
	add(out, "JackHandle", "Block", 22, P + 2.4, -11.6, 0.3, 4, 0.3, "#212121", { m = "Metal", rx = 0.3 })
	add(out, "JackGrip", "Block", 22, P + 4.31, -11, 1.6, 0.3, 0.3, "#212121", { m = "Rubber", tier = "fine" })
	-- A mail cart against the security room's wall: its deck on wheels, sacks on it, a push bar.
	add(out, "MailCart", "Block", 36.4, P + 1.1, -30, 4.4, 0.3, 3.6, STEEL_D, { m = "Metal", solid = true })
	for _, ea in { -1, 1 } do
		for _, el in { -1, 1 } do
			add(out, "CartWheel", "Cylinder", 36.4 + ea * 1.8, P + 0.5, -30 + el * 1.4, 0.4, 0.9, 0.9, "#1b1b1b", { m = "Rubber" })
		end
	end
	add(out, "CartBar", "Block", 38.5, P + 2.6, -30, 0.3, 3, 3.4, STEEL, { m = "Metal" })
	for k = 0, 2 do
		add(out, "MailSack", "Ball", 35.2 + k * 1.2, P + 2.2 + (k % 2) * 0.9, -30 + (k - 1) * 0.6, 2, 2.2, 1.8, "#9c7a4a", { s = "Egg", m = "Fabric" })
	end
	-- The back rooms' walls lined (they were bare): brushed steel with a gold rail in the vault,
	-- two-tone panels in the security room, painted block with a yellow kick in the bay; vents.
	local y0, y1 = P + 0.04, P + 15
	local R = Reserve.ROLLUP
	local VD2 = Reserve.VAULT_DOOR
	local vault = { c = "#8a929a", low = "#6c747c", dado = P + 3.4, kick = "#3f454c", trim = GOLD, m = "Metal", w = 4.6 }
	local sec = { c = "#bfc4ca", low = "#4d5661", dado = P + 3.6, kick = "#2b2f35", trim = "#7a838c", m = "Metal", w = 4 }
	local bay = { c = "#a3a7ab", low = "#5b6168", dado = P + 4, kick = "#e0b000", trim = "#6b7178", m = "Metal", w = 5 }
	local lining = Reserve.lining
	lining(out, { axis = "a", at = V.l0, dir = 1, s0 = V.a0, s1 = V.a1, y0 = y0, y1 = y1, gaps = { { -65.6, -25.4, P + 12.8 } } }, vault)
	lining(out, { axis = "a", at = -8.2, dir = -1, s0 = V.a0, s1 = V.a1, y0 = y0, y1 = y1, gaps = { { VD2.a - 7.2, VD2.a + 7.2, P + 13.6 } } }, vault)
	lining(out, { axis = "l", at = V.a0, dir = 1, s0 = V.l0 + 0.2, s1 = -8.4, y0 = y0, y1 = y1 }, vault)
	lining(out, { axis = "l", at = V.a1, dir = -1, s0 = V.l0 + 0.2, s1 = -8.4, y0 = y0, y1 = y1 }, vault)
	lining(out, { axis = "a", at = SR.l0, dir = 1, s0 = SR.a0, s1 = SR.a1, y0 = y0, y1 = y1, gaps = { { 43.8, 68.2, P + 13.2 } } }, sec)
	lining(out, { axis = "a", at = -8, dir = -1, s0 = SR.a0, s1 = SR.a1, y0 = y0, y1 = y1, gaps = { { 47, 54, P + 10 } } }, sec)
	lining(out, { axis = "l", at = SR.a0, dir = 1, s0 = SR.l0 + 0.2, s1 = -8.2, y0 = y0, y1 = y1 }, sec)
	lining(out, { axis = "l", at = SR.a1, dir = -1, s0 = SR.l0 + 0.2, s1 = -8.2, y0 = y0, y1 = y1 }, sec)
	local B = Reserve.BAY
	lining(out, { axis = "a", at = B.l0, dir = 1, s0 = B.a0, s1 = B.a1, y0 = y0, y1 = y1, gaps = { { R.a0 - 0.6, R.a1 + 0.6, P + R.h } } }, bay)
	lining(out, { axis = "l", at = B.a0, dir = 1, s0 = B.l0 + 0.2, s1 = -8.2, y0 = y0, y1 = y1, gaps = { { -41.2, -16.8, P + 11.2 } } }, bay)
	lining(out, { axis = "l", at = B.a1, dir = -1, s0 = B.l0 + 0.2, s1 = -8.2, y0 = y0, y1 = y1 }, bay)
	for _, v in { { -56, -18 }, { -30, -36 }, { 2, -16 }, { 30, -38 }, { 48, -14 }, { 66, -36 } } do
		add(out, "VentFrame", "Block", v[1], P + 14.93, v[2], 3.2, 0.14, 3.2, "#e4e6e8", { m = "Metal" })
		for k = -2, 2 do
			add(out, "VentSlat", "Block", v[1], P + 14.8, v[2] + k * 0.55, 2.8, 0.12, 0.2, "#5b646b", { m = "Metal", tier = "fine" })
		end
	end
end

-- The Hideout: the crews' garage across the yard. Brick walls, a roll-up door (up) onto Hill
-- Street's sidewalk, a planning table under a hanging lamp, the cork board, a workbench and tool
-- wall, a beaten sofa and TV, oil drums and crates.
local function hideout(out: { Piece })
	local Gr = Reserve.GARAGE
	local GD = Reserve.GARAGE_DOOR
	local WH = 18
	local ma, ml = (Gr.a0 + Gr.a1) / 2, (Gr.l0 + Gr.l1) / 2
	add(out, "GarageFloor", "Block", ma, G + 0.02, ml, Gr.a1 - Gr.a0 - 2, 0.04, Gr.l1 - Gr.l0 - 2, "#7d7a74", { m = "Concrete" })
	add(out, "OilStain", "Cylinder", ma + 6, G + 0.05, ml - 6, 0.04, 6, 4.4, "#4b4943", { m = "Concrete", rz = HALF_PI, tier = "fine" })
	wallA(out, Gr.l0, Gr.a0, Gr.a1, G, G + WH, BRICK, { { GD.a0, GD.a1, G + 13 } }, { m = "Brick", solid = true, tier = "far" })
	wallA(out, Gr.l1, Gr.a0, Gr.a1, G, G + WH, BRICK, nil, { m = "Brick", solid = true, tier = "far" })
	wallL(out, Gr.a0, Gr.l0, Gr.l1, G, G + WH, BRICK, nil, { m = "Brick", solid = true, tier = "far" })
	-- (A side door into the yard, so a crew can walk across to the dock.)
	wallL(out, Gr.a1, Gr.l0, Gr.l1, G, G + WH, BRICK, { { -128, -120, G + 9 } }, { m = "Brick", solid = true, tier = "far" })
	add(out, "SideDoorFrame", "Block", Gr.a1 + 1.1, G + 9.25, -124, 0.3, 0.6, 9, "#3a3a3a", { m = "Metal" })
	add(out, "GarageRoof", "Block", ma, G + WH + 0.5, ml, Gr.a1 - Gr.a0 + 2, 1, Gr.l1 - Gr.l0 + 2, "#4a4a4a", { m = "Slate", solid = true, tier = "far" })
	add(out, "RoofEdge", "Block", ma, G + WH + 1.2, Gr.l0 - 0.8, Gr.a1 - Gr.a0 + 2.4, 0.4, 0.6, "#2b2b2b", { m = "Metal" })
	-- The roll-up door, up in its housing; a sign over it.
	local dm, dw = (GD.a0 + GD.a1) / 2, GD.a1 - GD.a0
	add(out, "GarageDoorRoll", "Cylinder", dm, G + 14.4, Gr.l0 + 2.2, dw, 2.2, 2.2, "#7d868c", { m = "Metal", ry = 0 })
	add(out, "GarageDoorHood", "Block", dm, G + 14.2, Gr.l0 - 1.1, dw + 1, 2.3, 1.2, "#3a3f46", { m = "Metal" })
	add(out, "GarageSign", "Block", dm, G + 16.6, Gr.l0 - 1.76, 18, 2.4, 0.1, "#1b1b1b", { text = "THE HIDEOUT", tc = "#ffca28", ts = "#3e2723", font = "LuckiestGuy", pad = 0.08, glow = true })
	for _, e in { -1, 1 } do
		add(out, "GarageLamp", "Block", dm + e * (dw / 2 + 2.4), G + 12, Gr.l0 - 1.1, 1, 1.6, 0.8, "#2b2b2b", { m = "Metal" })
		add(out, "GarageLampGlass", "Block", dm + e * (dw / 2 + 2.4), G + 11.6, Gr.l0 - 1.55, 0.7, 0.9, 0.1, "#ffe0a0", { m = "Glass", lamp = "#ffcf7a" })
	end
	-- Graffiti-style tags on the outside wall.
	add(out, "Graffiti", "Block", Gr.a0 + 8, G + 6, Gr.l0 - 1.02, 10, 4, 0.04, "#6a1b9a", { m = "SmoothPlastic", text = "CREW", tc = "#00e5ff", ts = "#1a0033", font = "PermanentMarker", pad = 0.06, tier = "fine" })
	-- The planning table: a heavy wooden top on trestles, the bank's blueprint, a map, photos,
	-- coffee cups, a lamp hanging over it.
	local T = Reserve.TABLE
	add(out, "PlanTable", "Block", T.a, G + 3.1, T.l, 12, 0.4, 7, WOOD, { m = "Wood", solid = true })
	for _, e in { -1, 1 } do
		add(out, "Trestle", "Block", T.a + e * 4.8, G + 1.45, T.l, 0.5, 2.9, 5.6, "#3e2a1a", { m = "Wood" })
		add(out, "TrestleFoot", "Block", T.a + e * 4.8, G + 0.15, T.l, 1.2, 0.3, 6.2, "#3e2a1a", { m = "Wood" })
	end
	add(out, "TrestleBar", "Block", T.a, G + 0.9, T.l, 9.6, 0.4, 0.4, "#3e2a1a", { m = "Wood" })
	add(out, "Blueprint", "Block", T.a - 1.5, G + 3.32, T.l, 6, 4.2, 0.04, "#1d4f91", { m = "SmoothPlastic", text = "RESERVE", tc = "#dfeaff", ts = "none", font = "Arcade", pad = 0.1, rx = HALF_PI })
	for k = 0, 4 do
		add(out, "BlueprintLine", "Block", T.a - 3.8 + k * 1.15, G + 3.35, T.l, 0.06, 0.02, 3.6, "#cfe0ff", { m = "SmoothPlastic", tier = "fine" })
	end
	add(out, "CityMap", "Block", T.a + 3.6, G + 3.32, T.l - 1, 3.4, 0.04, 2.6, "#e9e1c8", { m = "SmoothPlastic" })
	add(out, "MapRoute", "Block", T.a + 3.6, G + 3.35, T.l - 1, 2.8, 0.02, 0.15, "#d32f2f", { m = "SmoothPlastic", ry = 0.5, tier = "fine" })
	add(out, "Photo", "Block", T.a + 3.2, G + 3.32, T.l + 1.8, 1.2, 0.04, 0.9, "#f5f5f5", { m = "SmoothPlastic", ry = 0.2 })
	add(out, "Photo", "Block", T.a + 4.6, G + 3.32, T.l + 1.6, 1.2, 0.04, 0.9, "#f5f5f5", { m = "SmoothPlastic", ry = -0.3 })
	add(out, "Cup", "Cylinder", T.a + 5.2, G + 3.75, T.l - 2.6, 0.9, 0.6, 0.6, "#fafafa", { m = "Plastic", rz = HALF_PI })
	add(out, "Cup", "Cylinder", T.a - 5.2, G + 3.75, T.l + 2.4, 0.9, 0.6, 0.6, "#d84315", { m = "Plastic", rz = HALF_PI })
	add(out, "LampCord", "Block", T.a, G + 13.6, T.l, 0.12, 8.8, 0.12, "#1b1b1b", { m = "Rubber" })
	add(out, "LampShade", "Cylinder", T.a, G + 8.8, T.l, 1.2, 3, 3, "#2e7d32", { m = "Metal", rz = HALF_PI })
	add(out, "LampBulb", "Ball", T.a, G + 8.1, T.l, 0.8, 0.8, 0.8, "#fff3c4", { m = "Neon", light = { colour = "#ffe0a0", range = 22, brightness = 1.2 } })
	-- Stools round the table.
	for _, at in { { -6.6, 0 }, { 6.6, 0 }, { 0, 4.6 }, { 0, -4.6 } } do
		add(out, "StoolSeat", "Cylinder", T.a + at[1], G + 2.3, T.l + at[2], 0.3, 1.8, 1.8, "#3e2723", { m = "Leather", rz = HALF_PI })
		add(out, "StoolLeg", "Cylinder", T.a + at[1], G + 1.1, T.l + at[2], 2.2, 0.3, 0.3, STEEL_D, { m = "Metal", rz = HALF_PI })
		add(out, "StoolFoot", "Cylinder", T.a + at[1], G + 0.1, T.l + at[2], 0.2, 1.4, 1.4, STEEL_D, { m = "Metal", rz = HALF_PI })
	end
	-- The cork board on the back wall: photos of the bank, a floor plan, red string between pins.
	local bl = Gr.l1 - 1.15
	add(out, "CorkBoard", "Block", T.a, G + 8, bl, 14, 7, 0.3, "#b58a5a", { m = "Fabric" })
	add(out, "CorkFrame", "Block", T.a, G + 8, bl + 0.1, 14.6, 7.6, 0.2, "#5d4037", { m = "Wood" })
	local pins = { { -5, 2 }, { -1.5, 2.4 }, { 3, 1.6 }, { 5.2, -1.4 }, { -4, -1.8 }, { 0.6, -1 } }
	for k, pn in pins do
		add(out, "BoardPhoto", "Block", T.a + pn[1], G + 8 + pn[2], bl - 0.17, 2.2, 1.6, 0.04, if k % 2 == 0 then "#e0e0e0" else "#cfd8dc", { m = "SmoothPlastic", rz = (k % 3 - 1) * 0.08 })
		add(out, "Pin", "Ball", T.a + pn[1], G + 8.7 + pn[2], bl - 0.25, 0.25, 0.25, 0.25, "#d32f2f", { m = "Plastic", tier = "fine" })
	end
	for k = 1, #pins - 1 do
		local p, q = pins[k], pins[k + 1]
		local dx, dy = q[1] - p[1], q[2] - p[2]
		local len = math.sqrt(dx * dx + dy * dy)
		add(out, "RedString", "Block", T.a + (p[1] + q[1]) / 2, G + 8.7 + (p[2] + q[2]) / 2, bl - 0.22, len, 0.08, 0.02, "#e53935", { m = "Fabric", rz = math.atan2(dy, dx) })
	end
	add(out, "BoardTitle", "Block", T.a, G + 12.7, bl + 0.13, 8, 1.2, 0.04, "#f5f1e6", { text = "THE BIG SCORE", tc = "#b71c1c", ts = "none", font = "PermanentMarker", pad = 0.08 })
	-- The workbench and tool wall along the -a wall.
	local wa = Gr.a0 + 2.6
	add(out, "Workbench", "Block", wa, G + 3.4, -126, 3.6, 0.4, 14, "#6d4c33", { m = "WoodPlanks", solid = true })
	add(out, "WorkbenchShelf", "Block", wa, G + 1, -126, 3.4, 0.3, 13.6, "#6d4c33", { m = "WoodPlanks" })
	for _, e in { -6.6, 6.6 } do
		add(out, "WorkbenchLeg", "Block", wa, G + 1.7, -126 + e, 3.4, 3.4, 0.4, "#3e2a1a", { m = "Wood" })
	end
	add(out, "Vice", "Block", wa, G + 4, -120.5, 1.4, 0.8, 1.2, "#1565c0", { m = "Metal" })
	add(out, "Toolbox", "Block", wa, G + 4.2, -129, 2.6, 1.2, 1.4, "#c62828", { m = "Metal" })
	add(out, "ToolboxHandle", "Block", wa, G + 4.95, -129, 0.2, 0.3, 1, "#212121", { m = "Metal", tier = "fine" })
	add(out, "Pegboard", "Block", Gr.a0 + 1.1, G + 8.2, -126, 0.2, 6, 14, "#c7b08a", { m = "Wood" })
	for k = 0, 5 do
		add(out, "WallTool", "Block", Gr.a0 + 1.3, G + 7.4 + (k % 2) * 1.8, -132 + k * 2.4, 0.2, 2.2, 0.35, if k % 3 == 0 then "#c62828" elseif k % 3 == 1 then "#9e9e9e" else "#1565c0", { m = "Metal" })
	end
	-- A beaten sofa and a TV on crates in the corner by the side door.
	local sa, sl = Gr.a1 - 7, Gr.l1 - 6
	add(out, "Sofa", "Block", sa - 4, G + 1.4, sl, 9, 1.6, 3.6, "#5d4037", { m = "Leather", solid = true })
	add(out, "SofaBack", "Block", sa - 4, G + 3, sl + 1.6, 9, 3, 0.8, "#4e342e", { m = "Leather" })
	for _, e in { -1, 1 } do
		add(out, "SofaArm", "Block", sa - 4 + e * 4.3, G + 2.2, sl, 0.8, 2.2, 3.8, "#4e342e", { m = "Leather" })
	end
	add(out, "SofaCushion", "Block", sa - 6, G + 2.35, sl - 0.2, 3.6, 0.4, 2.8, "#6d4c41", { m = "Fabric" })
	add(out, "SofaFeet", "Block", sa - 4, G + 0.3, sl, 8.4, 0.6, 3, "#212121", { m = "Wood" })
	crate(out, sa - 4, G, sl - 9, 2.4)
	add(out, "TV", "Block", sa - 4, G + 3.6, sl - 9, 4, 2.4, 0.4, "#1b1b1b", { m = "Plastic" })
	add(out, "TVScreen", "Block", sa - 4, G + 3.6, sl - 8.78, 3.6, 2, 0.04, "#3949ab", { m = "Neon", t = 0.2 })
	add(out, "TVStand", "Block", sa - 4, G + 2.5, sl - 9, 1, 0.2, 0.8, "#1b1b1b", { m = "Metal" })
	-- Oil drums and crates by the door.
	for k, at in { { -146, -140 }, { -143, -143 }, { -147, -136 } } do
		add(out, "OilDrum", "Cylinder", at[1], G + 1.9, at[2], 3.8, 2.4, 2.4, if k == 2 then "#1565c0" else "#c62828", { m = "Metal", rz = HALF_PI, solid = true })
		add(out, "DrumRing", "Cylinder", at[1], G + 1.3, at[2], 0.15, 2.46, 2.46, "#1b1b1b", { m = "Metal", rz = HALF_PI, tier = "fine" })
		add(out, "DrumRing", "Cylinder", at[1], G + 2.6, at[2], 0.15, 2.46, 2.46, "#1b1b1b", { m = "Metal", rz = HALF_PI, tier = "fine" })
	end
	crate(out, -104, G, -144, 3)
	crate(out, -104, G + 3, -144, 2.2, "#b58955")
	-- A ceiling strip light and a hanging work light over the bench.
	add(out, "GarageLight", "Block", ma, G + WH - 0.15, ml + 8, 8, 0.3, 1, "#fbfbf2", { m = "Neon", light = { colour = "#f4f8ff", range = 26, brightness = 0.8 } })
end

-- The Hideout's detail pass (Kegan, 2026-12-24: "Detail pass"): the street front's brick piers,
-- base course, parapet, a barred window, downpipes and the door's guide rails; inside, steel roof
-- beams, a shelving rack of supplies, a rolling tool chest, the crew's covered getaway car,
-- duffel bags, a fire extinguisher, a whiteboard, a wall fan and a work light over the bench.
local function hideoutDetail(out: { Piece })
	local Gr = Reserve.GARAGE
	local GD = Reserve.GARAGE_DOOR
	local WH = 18
	local fl = Gr.l0 - 1 -- the street front's face
	local BRICK_D = "#5e2f22"
	-- Brick piers at the corners and either side of the door, a concrete base course, a parapet
	-- band with its coping along the top.
	for _, a in { Gr.a0 + 0.8, GD.a0 - 0.9, GD.a1 + 0.9, Gr.a1 - 0.8 } do
		add(out, "BrickPier", "Block", a, G + WH / 2, fl - 0.25, 1.8, WH, 0.7, BRICK_D, { m = "Brick", tier = "far" })
	end
	for _, seg in { { Gr.a0 + 1.7, GD.a0 - 1.8 }, { GD.a1 + 1.8, Gr.a1 - 1.7 } } do
		add(out, "BaseCourse", "Block", (seg[1] + seg[2]) / 2, G + 0.9, fl - 0.2, seg[2] - seg[1], 1.8, 0.6, "#8d8a83", { m = "Concrete" })
	end
	add(out, "ParapetBand", "Block", (Gr.a0 + Gr.a1) / 2, G + WH - 0.9, fl - 0.45, Gr.a1 - Gr.a0 - 3.6, 1.2, 0.5, BRICK_D, { m = "Brick", tier = "far" })
	-- A barred window right of the door: a steel frame, dark wired glass, four bars, a sill.
	local wa, wy = (GD.a1 + 1.8 + Gr.a1 - 1.7) / 2, G + 8.5
	add(out, "WinFrame", "Block", wa, wy, fl - 0.12, 6.6, 4.6, 0.3, "#2f3336", { m = "Metal" })
	add(out, "WinGlass", "Block", wa, wy, fl - 0.3, 5.8, 3.8, 0.06, "#1d2a33", { m = "Glass", t = 0.15 })
	add(out, "WinMullion", "Block", wa, wy, fl - 0.36, 0.2, 3.8, 0.06, "#2f3336", { m = "Metal" })
	for k = 0, 3 do
		add(out, "WinBar", "Cylinder", wa - 2.1 + k * 1.4, wy, fl - 0.62, 4.4, 0.22, 0.22, "#202325", { m = "Metal", rz = HALF_PI })
	end
	add(out, "WinBarRail", "Block", wa, wy + 2.1, fl - 0.62, 6, 0.3, 0.25, "#202325", { m = "Metal" })
	add(out, "WinBarRail", "Block", wa, wy - 2.1, fl - 0.62, 6, 0.3, 0.25, "#202325", { m = "Metal" })
	add(out, "WinSill", "Block", wa, wy - 2.55, fl - 0.45, 7.2, 0.4, 1, "#8d8a83", { m = "Concrete" })
	-- Downpipes from the roof's gutter at both corners, shoes at the bottom.
	add(out, "Gutter", "Block", (Gr.a0 + Gr.a1) / 2, G + WH + 0.35, fl - 0.95, Gr.a1 - Gr.a0, 0.6, 0.7, "#3b3f42", { m = "Metal" })
	for _, a in { Gr.a0 + 2.4, Gr.a1 - 2.4 } do
		add(out, "Downpipe", "Cylinder", a, G + WH / 2 + 0.2, fl - 0.95, WH - 0.4, 0.5, 0.5, "#3b3f42", { m = "Metal", rz = HALF_PI })
		add(out, "PipeShoe", "Block", a, G + 0.45, fl - 1.25, 0.6, 0.5, 1, "#3b3f42", { m = "Metal" })
		for k = 1, 3 do
			add(out, "PipeClip", "Block", a, G + k * 4.6, fl - 0.7, 0.8, 0.25, 0.55, "#26292b", { m = "Metal", tier = "fine" })
		end
	end
	-- The roll-up door's guide rails down both sides of the opening, a hazard strip on the floor.
	for _, a in { GD.a0 + 0.35, GD.a1 - 0.35 } do
		add(out, "DoorRail", "Block", a, G + 6.5, Gr.l0 + 0.6, 0.7, 13, 0.8, "#5f676d", { m = "Metal" })
	end
	add(out, "HazardStrip", "Block", (GD.a0 + GD.a1) / 2, G + 0.055, Gr.l0 + 2, GD.a1 - GD.a0 - 1.6, 0.04, 1.2, "#f2c12e", { m = "SmoothPlastic" })
	for k = 0, 10 do
		add(out, "HazardStripe", "Block", GD.a0 + 2 + k * 2.2, G + 0.08, Gr.l0 + 2, 0.5, 0.02, 1.3, "#1b1b1b", { m = "SmoothPlastic", ry = 0.6, tier = "fine" })
	end
	-- Steel I-beams across the ceiling (under the roof's deck).
	for _, l in { -141, -128, -113 } do
		add(out, "BeamWeb", "Block", (Gr.a0 + Gr.a1) / 2, G + WH - 0.5, l, Gr.a1 - Gr.a0 - 1.8, 1, 0.2, "#4a5257", { m = "Metal" })
		add(out, "BeamFlange", "Block", (Gr.a0 + Gr.a1) / 2, G + WH - 1.05, l, Gr.a1 - Gr.a0 - 1.8, 0.15, 0.9, "#4a5257", { m = "Metal" })
	end
	-- A steel shelving rack against the back wall, left of the cork board: uprights, three shelves,
	-- boxes, paint cans and a coil of rope.
	local ra, rl = -142, Gr.l1 - 2.2
	for _, ea in { -1, 1 } do
		for _, el in { -1, 1 } do
			add(out, "RackPost", "Block", ra + ea * 4.8, G + 4, rl + el * 0.9, 0.3, 8, 0.3, "#37474f", { m = "Metal" })
		end
	end
	for k, y in { 0.6, 3.4, 6.2 } do
		add(out, "RackShelf", "Block", ra, G + y, rl, 9.9, 0.18, 2, "#78909c", { m = "DiamondPlate" })
		if k == 1 then
			add(out, "SupplyBox", "Block", ra - 2.8, G + y + 0.84, rl, 2.6, 1.5, 1.6, "#8d6e4f", { m = "Cardboard" })
			add(out, "SupplyBox", "Block", ra + 0.4, G + y + 0.69, rl, 2.4, 1.2, 1.6, "#a1835f", { m = "Cardboard" })
			add(out, "JerryCan", "Block", ra + 3.4, G + y + 0.99, rl, 1.4, 1.8, 1, "#c62828", { m = "Plastic" })
		elseif k == 2 then
			for j = 0, 3 do
				add(out, "PaintCan", "Cylinder", ra - 3.6 + j * 1.3, G + y + 0.59, rl, 1, 1, 1, if j % 2 == 0 then "#b0bec5" else "#1565c0", { m = "Metal", rz = HALF_PI })
			end
			add(out, "RopeCoil", "Cylinder", ra + 2.6, G + y + 0.34, rl, 0.5, 1.9, 1.9, "#c9a46a", { m = "Fabric", rz = HALF_PI })
		else
			add(out, "SupplyBox", "Block", ra - 2, G + y + 0.79, rl, 3.2, 1.4, 1.6, "#8d6e4f", { m = "Cardboard" })
			add(out, "Helmet", "Ball", ra + 1.8, G + y + 0.65, rl, 1.2, 1, 1.2, "#212121", { m = "Plastic" })
		end
	end
	-- A rolling red tool chest beside the workbench: drawers with handles, castors.
	local ta, tl = Gr.a0 + 2.4, -115
	add(out, "ToolChest", "Block", ta, G + 2.6, tl, 2.4, 4, 4, "#c62828", { m = "Metal", solid = true })
	add(out, "ToolChestTop", "Block", ta, G + 4.65, tl, 2.5, 0.1, 4.1, "#212121", { m = "Rubber" })
	for k = 0, 4 do
		add(out, "ChestDrawer", "Block", ta + 1.22, G + 1.2 + k * 0.72, tl, 0.06, 0.06, 3.6, "#7f1414", { m = "Metal", tier = "fine" })
		add(out, "ChestHandle", "Block", ta + 1.3, G + 1.5 + k * 0.72, tl, 0.12, 0.12, 2, "#cfd8dc", { m = "Metal", tier = "fine" })
	end
	for _, el in { -1.6, 1.6 } do
		add(out, "Castor", "Cylinder", ta, G + 0.3, tl + el, 0.4, 0.6, 0.6, "#212121", { m = "Rubber" })
	end
	-- The crew's getaway car under a grey cover, right of the door: the cover's body, its rounded
	-- cabin, the bumpers' bulges, tyres peeking out under the hem.
	local ca, cl = -110, -140
	add(out, "CarCover", "Block", ca, G + 2.1, cl, 6, 2.4, 12, "#6f7479", { m = "Fabric", solid = true })
	add(out, "CarCoverCabin", "Block", ca, G + 4.1, cl + 0.6, 5.2, 1.8, 6, "#6f7479", { m = "Fabric" })
	add(out, "CarCoverHood", "Wedge", ca, G + 4.1, cl - 3.3, 5.2, 1.8, 1.8, "#6f7479", { m = "Fabric", ry = math.pi })
	add(out, "CarCoverBoot", "Wedge", ca, G + 4.1, cl + 4.5, 5.2, 1.8, 1.8, "#6f7479", { m = "Fabric" })
	add(out, "CarCoverHem", "Block", ca, G + 0.95, cl, 6.2, 0.3, 12.2, "#5d6166", { m = "Fabric" })
	for _, ea in { -1, 1 } do
		for _, el in { -1, 1 } do
			add(out, "CarTyre", "Cylinder", ca + ea * 2.6, G + 0.75, cl + el * 4, 0.9, 1.5, 1.5, "#1b1b1b", { m = "Rubber" })
		end
	end
	-- Duffel bags by the table, one unzipped with cash peeking out.
	for k, at in { { -116, -129.5 }, { -114.4, -127.6 } } do
		add(out, "Duffel", "Cylinder", at[1], G + 0.75, at[2], 3, 1.5, 1.5, "#1f2326", { m = "Fabric", ry = 0.3 * k })
		add(out, "DuffelStrap", "Block", at[1], G + 1.52, at[2], 0.2, 0.12, 1.6, "#3a4045", { m = "Fabric", ry = 0.3 * k, tier = "fine" })
	end
	add(out, "CashPeek", "Block", -114.4, G + 1.5, -127.6, 1.2, 0.12, 0.8, "#5f9e5a", { m = "SmoothPlastic", ry = 0.6, tier = "fine" })
	-- A fire extinguisher by the side door, on its bracket.
	add(out, "Extinguisher", "Cylinder", Gr.a1 - 1.6, G + 3.2, -129.5, 2.4, 0.8, 0.8, "#d32f2f", { m = "Metal", rz = HALF_PI })
	add(out, "ExtinguisherHead", "Block", Gr.a1 - 1.6, G + 4.6, -129.5, 0.4, 0.5, 0.4, "#212121", { m = "Metal" })
	add(out, "ExtinguisherBracket", "Block", Gr.a1 - 1.08, G + 3.2, -129.5, 0.16, 1.4, 0.5, "#212121", { m = "Metal" })
	-- A whiteboard on the -a wall over the tool chest: the heist's timeline in marker.
	add(out, "Whiteboard", "Block", Gr.a0 + 1.12, G + 8.4, -113, 6.4, 4, 0.2, "#f7f7f2", { m = "SmoothPlastic", text = "3:00", tc = "#1565c0", ts = "none", font = "PermanentMarker", pad = 0.15, ry = -HALF_PI })
	add(out, "WhiteboardFrame", "Block", Gr.a0 + 1.05, G + 8.4, -113, 6.8, 4.4, 0.12, "#9e9e9e", { m = "Metal", ry = -HALF_PI })
	add(out, "MarkerTray", "Block", Gr.a0 + 1.4, G + 6.3, -113, 0.5, 0.15, 4, "#9e9e9e", { m = "Metal" })
	-- A wall fan high on the back wall, its cage and blades.
	add(out, "FanCage", "Cylinder", -102, G + 13, Gr.l1 - 1.6, 0.8, 3.2, 3.2, "#9e9e9e", { m = "Metal", ry = HALF_PI })
	add(out, "FanHub", "Cylinder", -102, G + 13, Gr.l1 - 2.05, 0.3, 0.8, 0.8, "#424242", { m = "Metal", ry = HALF_PI })
	add(out, "FanMount", "Block", -102, G + 13, Gr.l1 - 1.12, 1, 1, 0.24, "#424242", { m = "Metal" })
	-- A work light hanging over the bench.
	add(out, "WorkLightCord", "Block", Gr.a0 + 3, G + 14.5, -126, 0.1, 6.8, 0.1, "#1b1b1b", { m = "Rubber" })
	add(out, "WorkLight", "Block", Gr.a0 + 3, G + 10.8, -126, 1.6, 0.6, 5, "#424242", { m = "Metal" })
	add(out, "WorkLightTube", "Block", Gr.a0 + 3, G + 10.45, -126, 1, 0.12, 4.4, "#fffbe6", { m = "Neon", light = { colour = "#fff4d6", range = 16, brightness = 0.7 } })
end

-- The bank's detail pass: a frieze band under the cornice down the sides, keystones over the
-- arched windows, a balustraded parapet round the roof, a skylight on the attic and security
-- cameras on the corners (they watch the yard and the forecourt).
local function bankDetail(out: { Piece })
	for _, side in { -1, 1 } do
		local a = if side < 0 then A0 else A1
		add(out, "Frieze", "Block", a + side * 1.3, P + H - 1.4, (L0 + L1) / 2, 0.6, 2.2, L1 - L0 - 2, GRANITE_DD, { m = "Limestone" })
		for k = 0, 7 do
			local wl = L0 + 6 + k * 14.5 + 7.25
			add(out, "FriezeDisc", "Cylinder", a + side * 1.65, P + H - 1.4, wl, 0.2, 1.5, 1.5, GOLD, { m = "Metal", tier = "fine" })
			if wl > -6 then
				add(out, "Keystone", "Block", a + side * 1.35, P + 33.5, wl, 0.7, 2.2, 1.4, GRANITE_D, { m = "Limestone" })
			else
				-- (Over the back offices: blind arches, the windows' frames round a sunk stone panel.)
				for _, e in { -1, 1 } do
					add(out, "BlindFrame", "Block", a + side * 1.3, P + 22, wl + e * 3.4, 0.6, 20, 1, GRANITE_D, { m = "Limestone" })
				end
				add(out, "BlindFrame", "Block", a + side * 1.3, P + 32.5, wl, 0.6, 1, 7.8, GRANITE_D, { m = "Limestone" })
				add(out, "BlindPanel", "Block", a + side * 1.15, P + 21.5, wl, 0.3, 19, 5.8, GRANITE_DD, { m = "Limestone" })
				add(out, "BlindSill", "Block", a + side * 1.6, P + 11.7, wl, 1, 0.6, 7.6, GRANITE_D, { m = "Limestone" })
				add(out, "Keystone", "Block", a + side * 1.45, P + 33.5, wl, 0.7, 2.2, 1.4, GRANITE_D, { m = "Limestone" })
			end
		end
	end
	-- The parapet: a low wall on the cornice's edge all round, its coping, balusters in the front.
	local ca0, ca1 = A0 - 2.5, A1 + 2.5
	local cl0, cl1 = L0 - 2.5, L1 + 2.5
	local top = P + H + 1.3
	for _, e in { { (ca0 + ca1) / 2, cl0 + 0.8, ca1 - ca0 - 0.6, 1 }, { (ca0 + ca1) / 2, cl1 - 0.8, ca1 - ca0 - 0.6, 1 } } do
		add(out, "Parapet", "Block", e[1], top + 1.2, e[2], e[3], 2.4, e[4], GRANITE, { m = "Limestone", tier = "far" })
		add(out, "ParapetCap", "Block", e[1], top + 2.55, e[2], e[3] + 0.4, 0.3, e[4] + 0.4, GRANITE_D, { m = "Limestone" })
	end
	for _, a in { ca0 + 0.8, ca1 - 0.8 } do
		add(out, "Parapet", "Block", a, top + 1.2, (cl0 + cl1) / 2, 1, 2.4, cl1 - cl0 - 2.6, GRANITE, { m = "Limestone", tier = "far" })
		add(out, "ParapetCap", "Block", a, top + 2.55, (cl0 + cl1) / 2, 1.4, 0.3, cl1 - cl0 - 2.6, GRANITE_D, { m = "Limestone" })
	end
	-- The skylight over the banking hall: a glass lid on the attic's cap, steel ribs across it.
	add(out, "Skylight", "Block", 0, P + H + 6.75, 30, 36, 0.4, 44, "#9fc3d6", { m = "Glass", t = 0.25 })
	for k = 0, 6 do
		add(out, "SkylightRib", "Block", -18 + k * 6, P + H + 7.05, 30, 0.4, 0.3, 44.4, STEEL_D, { m = "Metal" })
	end
	add(out, "SkylightFrame", "Block", 0, P + H + 7.05, 30 - 22.2, 36.8, 0.3, 0.4, STEEL_D, { m = "Metal" })
	add(out, "SkylightFrame", "Block", 0, P + H + 7.05, 30 + 22.2, 36.8, 0.3, 0.4, STEEL_D, { m = "Metal" })
	-- Security cameras high on the sides near the corners, each on a wall arm, looking out along
	-- the wall toward the front or the back.
	for _, c in { { A0, L0 + 3, -1, -1 }, { A1, L0 + 3, 1, -1 }, { A0, L1 - 3, -1, 1 }, { A1, L1 - 3, 1, 1 } } do
		local face = c[1] + c[3] * 1 -- the side wall's outer face
		local y = P + H - 4.6
		add(out, "CamArm", "Block", face + c[3] * 0.85, y, c[2], 1.8, 0.3, 0.3, STEEL_D, { m = "Metal" })
		add(out, "CamMount", "Block", face + c[3] * 0.1, y, c[2], 0.3, 1, 1, STEEL_D, { m = "Metal" })
		add(out, "CamBody", "Block", face + c[3] * 1.9, y - 0.45, c[2] + c[4] * 0.4, 0.9, 0.8, 1.9, "#eceff1", { m = "Plastic", rx = c[4] * 0.3 })
		add(out, "CamHood", "Block", face + c[3] * 1.9, y - 0.02, c[2] + c[4] * 0.55, 1.1, 0.12, 2.1, "#cfd8dc", { m = "Plastic", rx = c[4] * 0.3 })
		add(out, "CamLens", "Cylinder", face + c[3] * 1.9, y - 0.75, c[2] + c[4] * 1.36, 0.2, 0.55, 0.55, "#1b1b1b", { m = "Glass", ry = HALF_PI, tier = "fine" })
	end
end

local cache: { Piece }? = nil
Reserve.ring = ring

function Reserve.pieces(): { Piece }
	if cache then
		return cache
	end
	local out: { Piece } = {}
	outside(out)
	shell(out)
	hall(out)
	back(out)
	hideout(out)
	hideoutDetail(out)
	bankDetail(out)
	cache = out
	return out
end

return Reserve
