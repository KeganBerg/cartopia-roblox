--!strict
-- The Meridian Museum and its secret, the Midnight Museum heist (Kegan's approved plan,
-- 2026-12-18: "secrets galore", every secret's prize unique and OP).
--
-- By day the museum is a walk-in like any: a columned front on its own plaza in the old town, an
-- entrance hall, the Grand Hall under a glass dome, paintings and statues. In the Grand Hall, its
-- most famous painting, The Midnight Garden, is missing from its frame.
--
-- The chain (shared/SideQuests "museum"; a rumour in the Warp menu is the only hint, Places):
--   1. The empty frame in the Grand Hall: a card says the thief tore it up and scattered it.
--   2-6. Five torn pieces round the city (shared/CityQuests-style picks, Museum.pieces), each
--        with a symbol and a number on its back: the plates' order in the vault's anteroom.
--   7. After dark, Old Mo the night guard on the front steps tells you a riddle.
--   8. After dark, the side door the riddle means (by the west lion, which looks away from the
--      street) opens for you: into the heist wing (the other two side doors never open).
--   9. The Laser Hall: low beams to jump, beams sweeping across to slip past.
--   10. The Sleeping Guard's gallery: creaky boards (warped, darker) wake him.
--   11. The Spinning Floor: stepping stones over a dark drop, laser arms turning over them.
--   12. The plates: step on the five in the pieces' order (the server checks: shared/Museum.PLATES,
--       server/Museum); the vault door rolls open.
--   13. The vault: the Nightglass on its turning stand. The prize (Kegan's: the Nightglass, the
--       Moonlight aura, 650,000 coins, 6,500 gems, the Master Thief title).
--   Caught (a laser, a creaky board, a fall, a wrong plate) and the screen fades: back to the start
--   of that room (client/Museum).
--
-- Block space: a across the block (the city's u), l along it (the city's v), y over the street's
-- top (shared/Metro.Y); the block's middle at a = l = 0. The museum faces +l (its plaza and steps
-- on the street at v = 9,800).
--
-- Plain arithmetic: shared/Metro (the block it takes), shared/SideQuests, the tests and the preview
-- tools use it; client/Museum builds it from Museum.pieces() (QuestProps-style pieces: n, s, u (a),
-- y, v (l), w, h, d, c, m, rx/ry/rz, t, solid, text, light, tier ("far" | "near" | "fine"),
-- tag ("laser:<k>", "door:<id>", "board:<k>", "plate:<k>", "arm:<k>", "stand", "vaultdoor")).


local Museum = {}

export type Piece = { [string]: any }

Museum.NAME = "Meridian Museum"
Museum.PAINTING = "The Midnight Garden"
Museum.I, Museum.J = 6, 1
Museum.KEY = "-1520,1" -- shared/Metro.LANDMARKS' key ("<u line>,<j>")
Museum.BU, Museum.BV = -1330, 9610 -- the block's middle (city u, v)
Museum.YAW = -3 * math.pi / 4 -- shared/Metro.YAW
Museum.STREET_Y = 21 -- shared/Metro.Y
Museum.PLAZA = 0.4 -- the plaza's top over the street (the sidewalks' height)
Museum.P = 4 -- the podium's top: every floor inside
Museum.LOT = 166 -- the block's edge (inside the sidewalks)
-- The building's walls (outer faces), and the heist wing behind the public halls.
Museum.A0, Museum.A1 = -100, 100
Museum.L0, Museum.L1 = -130, 60
Museum.WALL_H = 34 -- the walls' top over the podium
Museum.WING = -42 -- the heist wing's front wall (its middle), from the Grand Hall
Museum.NEAR = 700 -- the whole museum within this (everything but the fine detail)
Museum.FINE = 160 -- the fine detail within this
Museum.REACH = 6 -- studs (3D) from a prompt or checkpoint that count as at it

local HALF_PI = math.pi / 2
local P = Museum.P
local A0, A1, L0, L1 = Museum.A0, Museum.A1, Museum.L0, Museum.L1
local H = Museum.WALL_H

local COS, SIN = math.cos(Museum.YAW), math.sin(Museum.YAW)
-- Block (a, l) to the world (x, z), and back; a height y over the street to the world's.
function Museum.toWorld(a: number, l: number): (number, number)
	local u, v = Museum.BU + a, Museum.BV + l
	return u * COS + v * SIN, -u * SIN + v * COS
end
function Museum.toBlock(x: number, z: number): (number, number)
	local u, v = x * COS - z * SIN, x * SIN + z * COS
	return u - Museum.BU, v - Museum.BV
end
function Museum.worldY(y: number): number
	return Museum.STREET_Y + y
end
-- A spot in the world: { x, y (its floor), z, yaw (the way a person there faces) } from block
-- (a, l), standing at height y, facing (da, dl).
function Museum.spot(a: number, l: number, y: number, da: number?, dl: number?): { [string]: number }
	local x, z = Museum.toWorld(a, l)
	local fa, fl = da or 0, dl or 1
	local fx, fz = Museum.toWorld(fa, fl)
	local ox, oz = Museum.toWorld(0, 0)
	return { x = x, y = Museum.worldY(y), z = z, yaw = math.atan2(fx - ox, fz - oz), a = a, l = l }
end

local function hash(a: number, b: number, c: number?): number
	local n = bit32.bxor((a * 73856093) % 4294967296, (b * 19349663) % 4294967296, ((c or 0) * 83492791) % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	return (n % 100000) / 100000
end

-- ---------------------------------------------------------------------------------------------
-- The heist wing's rooms (block a, l; floor P), in order. Each: its box, where you start it (and
-- come back to, caught), where it ends (the quest's step), its way in and out.
-- (Walls 2 thick on the lines between them.)
export type Room = { name: string, a0: number, a1: number, l0: number, l1: number, start: { number }, finish: { number } }
Museum.ROOMS = {
	-- 1. The Laser Hall: a long corridor up the west side, from the side door north.
	{ name = "The Laser Hall", a0 = -98, a1 = -71, l0 = -128, l1 = -44, start = { -86, -120 }, finish = { -84, -52 } },
	-- 2. The Sleeping Guard's gallery: east from the hall's end.
	{ name = "The Sleeping Guard", a0 = -69, a1 = -11, l0 = -78, l1 = -44, start = { -64, -50 }, finish = { -16, -56 } },
	-- 3. The Spinning Floor: on east over the drop.
	{ name = "The Spinning Floor", a0 = -9, a1 = 49, l0 = -78, l1 = -44, start = { -4, -52 }, finish = { 44, -52 } },
	-- 4. The plates: down the east side, south, to the vault's door.
	{ name = "The Plates", a0 = 51, a1 = 98, l0 = -128, l1 = -44, start = { 74, -52 }, finish = { 74, -120 } },
	-- 5. The vault: west of the plates, behind its round door.
	{ name = "The Vault", a0 = -69, a1 = 49, l0 = -128, l1 = -80, start = { 40, -118 }, finish = { -10, -104 } },
} :: { Room }
-- The doorways (a gap in a wall line): { along a or l, the line, from, to }.
Museum.WAYS = {
	{ wall = "a", at = -70, from = -58, to = -46 }, -- hall -> gallery
	{ wall = "a", at = -10, from = -58, to = -46 }, -- gallery -> spinning floor
	{ wall = "a", at = 50, from = -58, to = -46 }, -- spinning floor -> plates
	{ wall = "a", at = 50, from = -126, to = -112, vault = true }, -- plates -> vault (the round door)
}
-- The side doors in the building's walls (only "west" opens: the riddle's).
Museum.DOORS = {
	west = { a = A0, l = -120, side = -1 },
	east = { a = A1, l = -120, side = 1 },
	back = { a = 0, l = L0, side = 0 },
}
Museum.DOOR_W, Museum.DOOR_H = 6, 10

-- The Laser Hall's beams: low ones across it to jump (y over the floor), and sweeping ones that
-- slide across it and back (a period, a phase).
Museum.LOW_BEAMS = { { l = -108, y = 1.4 }, { l = -88, y = 1.6 }, { l = -68, y = 1.4 } }
Museum.SWEEPS = { { l = -98, period = 4.4, phase = 0 }, { l = -78, period = 3.6, phase = 0.5 }, { l = -60, period = 3.0, phase = 0.25 } }
Museum.HALL_W = 27
-- Where a sweeping beam is across the hall (its a) at server time t.
function Museum.sweepA(k: number, t: number): number
	local s = Museum.SWEEPS[k]
	local r = Museum.ROOMS[1]
	local f = ((t / s.period + s.phase) % 1)
	-- (There and back: a triangle wave, eased at the ends.)
	local x = if f < 0.5 then f * 2 else 2 - f * 2
	x = x * x * (3 - 2 * x)
	return r.a0 + 1.5 + x * (r.a1 - r.a0 - 3)
end

-- The gallery's boards: a grid of 6 across (a) by 4 along (l), 9.6 by 8.5 each; the creaky ones
-- (warped, darker) wake the guard. A safe way winds through.
Museum.BOARD_A, Museum.BOARD_L = 9.6, 8.5
Museum.CREAKY = {
	-- (Row by row from the gallery's north side (l = -44) south; columns west to east. The safe
	-- way: in at row 1 column 1, down the west side to row 3, east along it, up column 3 to row 1,
	-- east to column 5, down to row 2 and out at column 6.)
	{ false, true, false, false, false, true },
	{ false, true, false, true, false, false },
	{ false, false, false, true, true, true },
	{ true, true, true, true, true, true },
}
function Museum.boardAt(a: number, l: number): (number?, number?)
	local r = Museum.ROOMS[2]
	local i = math.floor((a - r.a0 - 0.2) / Museum.BOARD_A) + 1
	local j = math.floor((r.l1 - l - 0.2) / Museum.BOARD_L) + 1
	if i < 1 or i > 6 or j < 1 or j > 4 then
		return nil
	end
	return i, j
end
function Museum.creaky(a: number, l: number): boolean
	local i, j = Museum.boardAt(a, l)
	return i ~= nil and Museum.CREAKY[j :: number][i :: number]
end
Museum.GUARD = { a = -40, l = -74 } -- asleep in his chair against the gallery's south wall

-- The Spinning Floor: the drop (its floor far below), stepping stones (round, their tops at P),
-- and the laser arms turning over some of them (a hub, a length, a speed in turns a second).
Museum.DROP = -14 -- the drop's floor (fall below P - 4 and you're caught)
Museum.STONES = {
	{ a = 2, l = -52, r = 4.5 },
	{ a = 12, l = -60, r = 4 },
	{ a = 21, l = -52, r = 5 },
	{ a = 30, l = -64, r = 4 },
	{ a = 37, l = -54, r = 4.5 },
}
Museum.ARMS = {
	{ stone = 3, len = 4.6, speed = 0.3, y = 1.2 },
	{ stone = 5, len = 4.2, speed = -0.36, y = 1.2 },
}
-- An arm's angle at server time t.
function Museum.armAngle(k: number, t: number): number
	local arm = Museum.ARMS[k]
	return (t * arm.speed % 1) * math.pi * 2 + k
end

-- The plates: five in the floor down the plates hall, each with its symbol; the pieces' numbers
-- give the order to step on them (Museum.ORDER: plate indices, first to last).
Museum.SYMBOLS = { "Moon", "Star", "Sun", "Comet", "Eye" }
Museum.PLATES = {
	{ a = 62, l = -70 },
	{ a = 86, l = -82 },
	{ a = 64, l = -94 },
	{ a = 87, l = -102 },
	{ a = 70, l = -110 },
}
Museum.PLATE_R = 3.2
Museum.ORDER = { 2, 5, 1, 4, 3 } -- Star, Eye, Moon, Comet, Sun
Museum.PLATES_KEY = "museum.plates" -- server/Museum marks it once they're stepped in order
-- What stepping on a plate does, with `pressed` already lit in order (server/Museum): "lit" (the
-- next in the order), "wrong" (they all go out), or nil (one already lit: nothing).
function Museum.decide(pressed: number, plate: number): string?
	for k = 1, pressed do
		if Museum.ORDER[k] == plate then
			return nil
		end
	end
	if Museum.ORDER[pressed + 1] == plate then
		return "lit"
	end
	return "wrong"
end
function Museum.plateAt(a: number, l: number): number?
	for k, p in Museum.PLATES do
		if (a - p.a) ^ 2 + (l - p.l) ^ 2 < Museum.PLATE_R ^ 2 then
			return k
		end
	end
	return nil
end

-- The vault's stand and chest.
Museum.STAND = { a = -10, l = -104, r = 11 }

-- Which room (block a, l at floor height y over the street) a player's in, or nil.
function Museum.roomAt(a: number, l: number, y: number): number?
	if y < P - 30 or y > P + 30 then
		return nil
	end
	for k, r in Museum.ROOMS do
		if a >= r.a0 and a <= r.a1 and l >= r.l0 and l <= r.l1 then
			return k
		end
	end
	return nil
end
-- Whether a world point is inside the heist wing.
function Museum.inWing(x: number, y: number, z: number): boolean
	local a, l = Museum.toBlock(x, z)
	return Museum.roomAt(a, l, y - Museum.STREET_Y) ~= nil
end
-- Whether a world point is inside the museum's walls (the public halls or the wing).
function Museum.inside(x: number, z: number, margin: number?): boolean
	local a, l = Museum.toBlock(x, z)
	local m = margin or 0
	return a > A0 - m and a < A1 + m and l > L0 - m and l < L1 + m
end
-- Whether a world point is on the museum's block (its plaza).
function Museum.onBlock(x: number, z: number): boolean
	local a, l = Museum.toBlock(x, z)
	return math.abs(a) < Museum.LOT and math.abs(l) < Museum.LOT
end

-- The quest's spots in the museum (world spots), for shared/SideQuests and shared/QuestProps.
function Museum.spots(): { [string]: any }
	local out: { [string]: any } = {}
	out.frame = Museum.spot(0, -29, P, 0, -1) -- before the empty frame (the Grand Hall's back wall)
	out.guard = Museum.spot(-30, 104, Museum.PLAZA, 0, 1) -- Old Mo at the steps' foot
	local d = Museum.DOORS.west
	out.door = Museum.spot(d.a - 3, d.l, P, 1, 0) -- (on the podium's edge, at the door)
	for k, r in Museum.ROOMS do
		out[`room{k}`] = Museum.spot(r.finish[1], r.finish[2], P)
		out[`start{k}`] = Museum.spot(r.start[1], r.start[2], P)
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- The building.

local STONE = "#e8e1d2"
local STONE_D = "#cfc6b2"
local STONE_DD = "#b5ab95"
local MARBLE = "#f4f1ea"
local MARBLE_V = "#d9d3c7"
local BRONZE = "#8a6a3a"
local RED = "#8e1b1b"
local DARK = "#2b2b33"
local WOOD = "#6d4c33"
local GOLD = "#d4af37"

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
Museum.add = add

-- A wall along a (from a0 to a1 at l) or along l (from l0 to l1 at a), 2 thick, from y0 to y1,
-- with gaps: { from, to, top? } (a doorway: open from y0 up to top, the wall over it).
local function wallA(out: { Piece }, l: number, a0: number, a1: number, y0: number, y1: number, c: string, gaps: { { number } }?, o: { [string]: any }?)
	local cuts: { { number } } = gaps or {}
	table.sort(cuts, function(x: { number }, y: { number }): boolean
		return x[1] < y[1]
	end)
	local at = a0
	for _, g in cuts do
		if g[1] > at then
			add(out, "Wall", "Block", (at + g[1]) / 2, (y0 + y1) / 2, l, g[1] - at, y1 - y0, 2, c, o)
		end
		local top = g[3] or y1
		if top < y1 then
			add(out, "Lintel", "Block", (g[1] + g[2]) / 2, (top + y1) / 2, l, g[2] - g[1], y1 - top, 2, c, o)
		end
		at = g[2]
	end
	if a1 > at then
		add(out, "Wall", "Block", (at + a1) / 2, (y0 + y1) / 2, l, a1 - at, y1 - y0, 2, c, o)
	end
end
local function wallL(out: { Piece }, a: number, l0: number, l1: number, y0: number, y1: number, c: string, gaps: { { number } }?, o: { [string]: any }?)
	local cuts: { { number } } = gaps or {}
	table.sort(cuts, function(x: { number }, y: { number }): boolean
		return x[1] < y[1]
	end)
	local at = l0
	for _, g in cuts do
		if g[1] > at then
			add(out, "Wall", "Block", a, (y0 + y1) / 2, (at + g[1]) / 2, 2, y1 - y0, g[1] - at, c, o)
		end
		local top = g[3] or y1
		if top < y1 then
			add(out, "Lintel", "Block", a, (top + y1) / 2, (g[1] + g[2]) / 2, 2, y1 - top, g[2] - g[1], c, o)
		end
		at = g[2]
	end
	if l1 > at then
		add(out, "Wall", "Block", a, (y0 + y1) / 2, (at + l1) / 2, 2, y1 - y0, l1 - at, c, o)
	end
end
Museum.wallA, Museum.wallL = wallA, wallL

-- A fluted column: base, shaft (in 8 flutes round), capital, from y0 up h.
local function column(out: { Piece }, a: number, l: number, y0: number, h: number, r: number, tier: string?)
	local t = tier or "near"
	add(out, "ColumnBase", "Block", a, y0 + 0.5, l, r * 2.8, 1, r * 2.8, STONE_D, { m = "Limestone", solid = true, tier = t })
	add(out, "ColumnTorus", "Cylinder", a, y0 + 1.4, l, 0.8, r * 2.4, r * 2.4, STONE, { m = "Limestone", rz = HALF_PI, tier = t })
	add(out, "Column", "Cylinder", a, y0 + h / 2, l, h - 3.6, r * 2, r * 2, STONE, { m = "Limestone", rz = HALF_PI, solid = true, tier = t, shadow = true })
	if t ~= "far" then
		for k = 0, 7 do
			local ang = k / 8 * math.pi * 2
			add(out, "Flute", "Block", a + math.cos(ang) * (r + 0.02), y0 + h / 2, l + math.sin(ang) * (r + 0.02), 0.25, h - 5, 0.25, STONE_D, { m = "Limestone", tier = "fine" })
		end
	end
	add(out, "Capital", "Cylinder", a, y0 + h - 1.7, l, 1.2, r * 2.5, r * 2.5, STONE, { m = "Limestone", rz = HALF_PI, tier = t })
	add(out, "Abacus", "Block", a, y0 + h - 0.5, l, r * 3, 1, r * 3, STONE_D, { m = "Limestone", tier = t })
end

-- A framed painting on a wall facing (fa, fl) (one of them 0), its middle at (a, y, l).
local CANVAS = {
	{ "#1d3557", "#457b9d", "#f1faee" },
	{ "#6b4226", "#d4a373", "#faedcd" },
	{ "#264653", "#2a9d8f", "#e9c46a" },
	{ "#5f0f40", "#9a031e", "#fb8b24" },
	{ "#22223b", "#4a4e69", "#c9ada7" },
	{ "#386641", "#6a994e", "#f2e8cf" },
}
local function painting(out: { Piece }, a: number, y: number, l: number, fa: number, fl: number, w: number, h: number, seed: number, empty: boolean?)
	local along = fa == 0 -- the wall runs along a
	local ry = if along then (if fl > 0 then 0 else math.pi) else (if fa > 0 then HALF_PI else -HALF_PI)
	local function at(du: number, dy: number, dn: number, pw: number, ph: number, pd: number, c: string, n: string, o: { [string]: any }?)
		-- (du along the wall, dn out from it: the frame's back flat on the wall, 0.2 behind (a, l).)
		dn -= 0.2
		local pa = if along then a + du else a + fa * dn
		local pl = if along then l + fl * dn else l + du
		local q = { m = "SmoothPlastic", ry = ry, tier = "near" }
		for k, x in (o or {}) :: { [string]: any } do
			(q :: any)[k] = x
		end
		add(out, n, "Block", pa, y + dy, pl, pw, ph, pd, c, q)
	end
	-- The gilt frame.
	at(0, h / 2 + 0.4, 0.3, w + 1.6, 0.8, 0.6, GOLD, "Frame", { m = "Metal" })
	at(0, -h / 2 - 0.4, 0.3, w + 1.6, 0.8, 0.6, GOLD, "Frame", { m = "Metal" })
	at(-w / 2 - 0.4, 0, 0.3, 0.8, h, 0.6, GOLD, "Frame", { m = "Metal" })
	at(w / 2 + 0.4, 0, 0.3, 0.8, h, 0.6, GOLD, "Frame", { m = "Metal" })
	if empty then
		-- Only the bare backing board, torn tacks round its edge.
		at(0, 0, 0.12, w, h, 0.1, "#3e3a36", "Backing", { m = "Wood" })
		for k = 0, 5 do
			at(-w / 2 + 0.6 + k * (w - 1.2) / 5, h / 2 - 0.5, 0.2, 0.5, 0.4, 0.1, "#efe6cf", "Scrap", { rz = (hash(seed, k) - 0.5), tier = "fine" })
		end
		return
	end
	local pal = CANVAS[(seed % #CANVAS) + 1]
	at(0, 0, 0.12, w, h, 0.1, pal[1], "Canvas")
	-- A simple landscape: a hill, a band of light, a sun or a moon.
	-- (On phones too: without the paint the canvases were blank colour; Studio walk 2026-12-21.)
	at(0, -h * 0.25, 0.16, w, h * 0.5, 0.06, pal[2], "Paint", {})
	at((hash(seed, 1) - 0.5) * w * 0.5, h * 0.2, 0.18, w * 0.18, w * 0.18, 0.05, pal[3], "Paint", {})
	at((hash(seed, 2) - 0.5) * w * 0.6, -h * 0.05, 0.19, w * 0.3, h * 0.12, 0.05, pal[3], "Paint", { rz = 0.2 })
	-- Far hills, a dark tree, and the brush's sheen.
	at((hash(seed, 3) - 0.5) * w * 0.4, -h * 0.02, 0.17, w * 0.55, h * 0.16, 0.05, pal[2], "Paint", { rz = -0.12, tier = "fine" })
	at((hash(seed, 4) - 0.5) * w * 0.7, -h * 0.12, 0.2, w * 0.05, h * 0.3, 0.05, "#2b2a24", "Paint", {})
	at(0, 0, 0.21, w, h, 0.02, "#fffaf0", "Varnish", { m = "Glass", t = 0.85, tier = "fine" })
end
Museum.painting = painting

-- A lion on a plinth, looking along (fa, fl) (Kegan's riddle: the west one looks away).
local function lion(out: { Piece }, a: number, y: number, l: number, turn: number)
	local o: { Piece } = {}
	local function put(n: string, s: string, u: number, py: number, v: number, w: number, h: number, d: number, c: string, opt: { [string]: any }?)
		local c_, s_ = math.cos(turn), math.sin(turn)
		local q: Piece = { n = n, s = s, u = a + u * c_ + v * s_, y = y + py, v = l - u * s_ + v * c_, w = w, h = h, d = d, c = c, ry = turn + ((opt and opt.ry) or 0), tier = "near", m = "Limestone" }
		for k, x in (opt or {}) :: { [string]: any } do
			if k ~= "ry" then
				q[k] = x
			end
		end
		table.insert(o, q)
	end
	put("Plinth", "Block", 0, 2.5, 0, 6, 5, 11, STONE_D, { solid = true })
	put("PlinthCap", "Block", 0, 5.2, 0, 6.6, 0.5, 11.6, STONE)
	-- Lying: the body, its haunch, the paws out front, the maned head up.
	put("LionBody", "Ball", 0, 7.2, -1, 3.6, 3.2, 7.5, STONE_DD, { s = "Egg" })
	put("LionHaunch", "Ball", 0, 7.4, -3.5, 3.8, 3.6, 3.8, STONE_DD, { s = "Egg" })
	for _, e in { -1, 1 } do
		put("LionPaw", "Ball", e * 1.1, 6, 3.4, 1.1, 0.9, 2.6, STONE_DD, { s = "Egg" })
	end
	put("LionMane", "Ball", 0, 9.4, 2.2, 3.6, 3.8, 3, STONE_D, { s = "Egg" })
	put("LionHead", "Ball", 0, 9.4, 3.2, 2.2, 2.4, 2.4, STONE_DD, { s = "Egg" })
	put("LionNose", "Ball", 0, 9.1, 4.4, 0.9, 0.7, 0.6, STONE_D, { s = "Egg" })
	put("LionTail", "Block", 1.6, 5.8, -5, 0.4, 0.4, 3, STONE_DD, { rx = 0.4 })
	for _, q in o do
		table.insert(out, q)
	end
end

-- The banner hung on the front between the columns.
local function banner(out: { Piece }, a: number, l: number, text: string, c: string)
	add(out, "BannerRod", "Cylinder", a, P + 27, l, 8, 0.3, 0.3, BRONZE, { m = "Metal" })
	-- (Two hangers down from the architrave's underside to the rod, each on a plate.)
	for _, e in { -3.4, 3.4 } do
		add(out, "BannerBracket", "Block", a + e, P + 27.5, l, 0.25, 1.0, 0.25, BRONZE, { m = "Metal" })
		add(out, "BannerPlate", "Block", a + e, P + 27.94, l, 0.7, 0.12, 0.7, BRONZE, { m = "Metal" })
	end
	add(out, "Banner", "Block", a, P + 19, l, 6.5, 16, 0.2, c, { m = "Fabric", text = text, tc = "#fff7e0", font = "LuckiestGuy", both = true, pad = 0.12 })
end

-- The Spinning Floor's drop goes down through the podium and the plaza under it: (a0, a1, l0, l1)
-- of the hole (the room and its drop walls).
Museum.HOLE = { -10, 50, -79, -43 }
-- A slab from a0 to a1 across and l0 to l1 along, its middle at y, h thick: in up to four pieces
-- round the hole where it overlaps it.
local function holed(out: { Piece }, n: string, a0: number, a1: number, y: number, l0: number, l1: number, h: number, c: string, o: { [string]: any }?)
	local ha0, ha1, hl0, hl1 = Museum.HOLE[1], Museum.HOLE[2], Museum.HOLE[3], Museum.HOLE[4]
	local function box(b0: number, b1: number, c0: number, c1: number)
		if b1 - b0 > 0.01 and c1 - c0 > 0.01 then
			add(out, n, "Block", (b0 + b1) / 2, y, (c0 + c1) / 2, b1 - b0, h, c1 - c0, c, o)
		end
	end
	if ha0 >= a1 or ha1 <= a0 or hl0 >= l1 or hl1 <= l0 then
		box(a0, a1, l0, l1)
		return
	end
	box(a0, a1, l0, math.max(l0, hl0)) -- south of it
	box(a0, a1, math.min(l1, hl1), l1) -- north of it
	box(a0, math.max(a0, ha0), math.max(l0, hl0), math.min(l1, hl1)) -- west
	box(math.min(a1, ha1), a1, math.max(l0, hl0), math.min(l1, hl1)) -- east
end

local function outside(out: { Piece })
	local LOT = Museum.LOT
	-- The plaza: pale stone setts over the whole block, a darker border.
	-- (Both with a hole through them for the Spinning Floor's drop, Museum.HOLE.)
	holed(out, "Plaza", -LOT, LOT, Museum.PLAZA / 2 - 0.5, -LOT, LOT, Museum.PLAZA + 1, "#d6cfc0", { m = "Pavement", solid = true, tier = "far" })
	holed(out, "PlazaBorder", -LOT + 4, LOT - 4, Museum.PLAZA + 0.02, -LOT + 4, LOT - 4, 0.04, "#c4bba8", { m = "Pavement" })
	holed(out, "PlazaInner", -LOT + 6, LOT - 6, Museum.PLAZA + 0.04, -LOT + 6, LOT - 6, 0.04, "#ddd6c7", { m = "Pavement" })
	-- The podium the whole museum stands on, its front run out under the portico.
	holed(out, "Podium", A0 - 4, A1 + 4, P / 2, L0 - 4, 82, P, STONE_D, { m = "Limestone", solid = true, tier = "far" })
	holed(out, "PodiumLip", A0 - 4.5, A1 + 4.5, P - 0.15, L0 - 4.5, 82.5, 0.3, STONE, { m = "Limestone" })
	-- The front steps, down from the portico to the plaza: the middle flight, then cheeks.
	local STEPS = 8
	for k = 1, STEPS do
		local top = P - (k - 1) * (P - Museum.PLAZA) / STEPS
		local lk = 82 + (k - 0.5) * 2.2
		add(out, "Step", "Block", 0, (top + Museum.PLAZA) / 2 - 0.25, lk, 104, top - Museum.PLAZA + 0.5, 2.2, if k % 2 == 0 then STONE else MARBLE, { m = "Limestone", solid = true })
	end
	for _, e in { -1, 1 } do
		add(out, "StepCheek", "Block", e * 54, P / 2 + 0.6, 91, 6, P + 1.2, 18, STONE_D, { m = "Limestone", solid = true })
		lion(out, e * 54, P + 1.2, 91, if e < 0 then math.pi else 0) -- (the west lion looks back, in)
		add(out, "Lamp", "Cylinder", e * 64, Museum.PLAZA + 6, 100, 12, 0.6, 0.6, DARK, { m = "Metal", rz = HALF_PI })
		add(out, "LampGlobe", "Ball", e * 64, Museum.PLAZA + 12.6, 100, 1.8, 1.8, 1.8, "#fff1c9", { m = "Glass", lamp = "#ffd27a" })
	end
	-- The portico: columns on the podium's front, the entablature, the pediment over them.
	-- (Six across the front, the doors between the middle two.)
	for k = -2.5, 2.5 do
		column(out, k * 15, 76, P, 28, 1.7)
	end
	for _, e in { -1, 1 } do
		column(out, e * 45, 64, P, 28, 1.7)
	end
	add(out, "Architrave", "Block", 0, P + 29.2, 72, 100, 2.4, 14, STONE, { m = "Limestone", solid = true, tier = "far" })
	add(out, "Frieze", "Block", 0, P + 31.6, 72, 100, 2.4, 13.6, STONE_D, { m = "Limestone" })
	add(out, "FriezeName", "Block", 0, P + 31.6, 78.9, 64, 2.2, 0.2, STONE_D, { m = "Limestone", text = "MERIDIAN MUSEUM", tc = "#5a4a2e", ts = "none", font = "Garamond", pad = 0.04, ry = math.pi })
	add(out, "Cornice", "Block", 0, P + 33.2, 72.5, 104, 0.8, 15, STONE, { m = "Limestone" })
	-- The pediment: a low gable, its tympanum, a gilt clock-like medallion.
	for _, e in { -1, 1 } do
		-- (A wedge's upright face is its +z: turned so each half's is at the middle.)
		add(out, "Pediment", "Wedge", e * 25, P + 37.6, 72, 14, 7.5, 50, STONE, { m = "Limestone", ry = if e > 0 then -HALF_PI else HALF_PI, tier = "far" })
	end
	add(out, "Medallion", "Cylinder", 0, P + 36.4, 79.2, 0.4, 4.2, 4.2, GOLD, { m = "Metal", ry = HALF_PI })
	add(out, "MedallionMoon", "Cylinder", 0.6, P + 36.6, 79.4, 0.3, 2.6, 2.6, "#f6f0dc", { ry = HALF_PI, tier = "fine" })
	-- Banners between the front columns.
	banner(out, -15, 78, "OLD\nMASTERS", RED)
	banner(out, 15, 78, "FREE\nENTRY", "#1f3a68")
	-- Planters and benches round the plaza.
	for _, at in { { -110, 110 }, { 110, 110 }, { -110, -150 }, { 110, -150 }, { -135, 20 }, { 135, 20 } } do
		add(out, "Planter", "Block", at[1], Museum.PLAZA + 1.2, at[2], 8, 2.4, 8, STONE_D, { m = "Limestone", solid = true })
		add(out, "PlanterSoil", "Block", at[1], Museum.PLAZA + 2.3, at[2], 7, 0.3, 7, "#4e3b2a", { m = "Ground" })
		add(out, "Topiary", "Ball", at[1], Museum.PLAZA + 4.85, at[2], 5, 6, 5, "#3e6b35", { s = "Egg", m = "Grass" })
	end
	for _, e in { -1, 1 } do
		for k = 0, 1 do
			local bl = 118 + k * 22
			add(out, "Bench", "Block", e * 80, Museum.PLAZA + 1.6, bl, 2, 0.4, 7, WOOD, { m = "WoodPlanks", solid = true })
			add(out, "BenchBack", "Block", e * 81, Museum.PLAZA + 2.6, bl, 0.3, 1.6, 7, WOOD, { m = "WoodPlanks" })
			for _, s in { -2.8, 2.8 } do
				add(out, "BenchLeg", "Block", e * 80, Museum.PLAZA + 0.7, bl + s, 1.8, 1.4, 0.3, DARK, { m = "Metal" })
			end
		end
	end
	-- A fountain in the plaza's middle, in front of the steps.
	add(out, "FountainBasin", "Cylinder", 0, Museum.PLAZA + 0.9, 132, 1.8, 26, 26, STONE_D, { m = "Limestone", rz = HALF_PI, solid = true })
	add(out, "FountainWater", "Cylinder", 0, Museum.PLAZA + 1.86, 132, 0.2, 23.5, 23.5, "#5fa8c9", { m = "Glass", t = 0.25, rz = HALF_PI })
	add(out, "FountainColumn", "Cylinder", 0, Museum.PLAZA + 4, 132, 6, 2.4, 2.4, STONE, { m = "Limestone", rz = HALF_PI, solid = true })
	add(out, "FountainBowl", "Cylinder", 0, Museum.PLAZA + 7.2, 132, 0.8, 8, 8, STONE, { m = "Limestone", rz = HALF_PI })
	add(out, "FountainJet", "Block", 0, Museum.PLAZA + 7.8, 132, 0.6, 0.6, 0.6, "#bfe7f7", { t = 0.6, spray = { rate = 26, speed = 16, life = 1.2, size = 0.5, spread = 12 } })
	-- The sign at the plaza's front corner.
	add(out, "SignPost", "Block", -42, Museum.PLAZA + 3, 150, 0.6, 6, 0.6, DARK, { m = "Metal" })
	add(out, "SignPost", "Block", -30, Museum.PLAZA + 3, 150, 0.6, 6, 0.6, DARK, { m = "Metal" })
	add(out, "Sign", "Block", -36, Museum.PLAZA + 5.2, 150, 13, 3.4, 0.4, "#1f3a68", { text = "MERIDIAN MUSEUM", font = "LuckiestGuy", both = true, pad = 0.1 })
	add(out, "SignHours", "Block", -36, Museum.PLAZA + 3, 150, 10, 1, 0.45, "#1f3a68", { text = "OPEN EVERY DAY", font = "LuckiestGuy", tc = "#ffd27a", both = true, pad = 0.12 })
end

local function shell(out: { Piece })
	-- The outer walls (with their doorways), round the whole building, to the cornice.
	local front = { { -8, 8, P + 16 } }
	wallA(out, L1, A0, A1, P, P + H, STONE, front, { m = "Limestone", solid = true, tier = "far" })
	local wd = Museum.DOORS
	local hw = Museum.DOOR_W / 2
	wallA(out, L0, A0, A1, P, P + H, STONE, { { wd.back.a - hw, wd.back.a + hw, P + Museum.DOOR_H } }, { m = "Limestone", solid = true, tier = "far" })
	wallL(out, A0, L0, L1, P, P + H, STONE, { { wd.west.l - hw, wd.west.l + hw, P + Museum.DOOR_H } }, { m = "Limestone", solid = true, tier = "far" })
	wallL(out, A1, L0, L1, P, P + H, STONE, { { wd.east.l - hw, wd.east.l + hw, P + Museum.DOOR_H } }, { m = "Limestone", solid = true, tier = "far" })
	-- The side doors themselves (shut: client/Museum opens the west one for the quest).
	for id, d: any in wd do
		local along = d.side == 0
		local tag = `door:{id}`
		local da = if along then d.a else d.a + d.side * 0.4
		local dl = if along then d.l - 0.4 else d.l
		add(out, "SideDoor", "Block", da, P + Museum.DOOR_H / 2, dl, if along then Museum.DOOR_W else 0.6, Museum.DOOR_H, if along then 0.6 else Museum.DOOR_W, "#3b2e25", { m = "Wood", solid = true, tag = tag })
		add(out, "DoorPlate", "Block", da + (if along then 0 else d.side * 0.35), P + 5, dl + (if along then -0.35 else 0), if along then 1.4 else 0.1, 1.8, if along then 0.1 else 1.4, BRONZE, { m = "Metal", tag = tag })
		local lx = if along then d.a else d.a + d.side * 1.6
		local ll = if along then d.l - 1.6 else d.l
		add(out, "DoorLamp", "Block", lx + (if along then 4.5 else 0), P + Museum.DOOR_H + 1.5, ll + (if along then 0 else 4.5), 1, 1.4, 1, "#fff1c9", { m = "Neon", lamp = "#ffd27a" })
		add(out, "DoorSign", "Block", if along then lx else lx - d.side * 0.5, P + Museum.DOOR_H + 1.6, if along then ll + 0.5 else ll, 5, 1.2, 0.2, "#2b2b33", { text = "STAFF ONLY", tc = "#f6e7c1", font = "LuckiestGuy", pad = 0.12, ry = if along then 0 else (if d.side < 0 then HALF_PI else -HALF_PI) })
		-- A short flight of steps down from the podium's edge to the plaza, under each door.
		local STEPS = 4
		for k = 1, STEPS do
			local top = P - k * (P - Museum.PLAZA) / (STEPS + 1)
			local out_ = 4 + (k - 0.5) * 1.6
			local sa = if along then d.a else d.a + d.side * out_
			local sl = if along then d.l - out_ else d.l
			add(out, "SideStep", "Block", sa, (top + Museum.PLAZA) / 2 - 0.25, sl, if along then 10 else 1.6, top - Museum.PLAZA + 0.5, if along then 1.6 else 10, STONE, { m = "Limestone", solid = true })
		end
	end
	-- Pilasters and tall windows down the sides, the back and the front's wings; a cornice round the top; the roof.
	for _, side in { -1, 1 } do
		local a = if side < 0 then A0 else A1
		for k = 0, 7 do
			-- (The first at the corner, clear of the staff door and its sign.)
			local l = if k == 0 then L0 + 1.5 else L0 + 12 + k * 24
			add(out, "Pilaster", "Block", a + side * 0.9, P + H / 2, l, 1, H, 3, STONE_D, { m = "Limestone" })
			if k > 0 and k < 7 and math.abs(l - Museum.DOORS.west.l) > 8 then
				add(out, "Window", "Block", a + side * 1.05, P + 18, l + 12, 0.2, 12, 6, "#2e3f56", { m = "Glass", t = 0.1 })
				add(out, "WindowHood", "Block", a + side * 1.4, P + 24.6, l + 12, 0.8, 0.8, 8, STONE_D, { m = "Limestone" })
				add(out, "WindowSill", "Block", a + side * 1.4, P + 11.6, l + 12, 0.8, 0.6, 7.4, STONE_D, { m = "Limestone" })
			end
		end
	end
	local WING0 = 53 -- where the front's wings start, clear of the portico
	-- The back wall and the front's wings either side of the portico, dressed to match the sides:
	-- pilasters, tall windows between them, and a smaller window over the staff door.
	local function tall(a: number, l: number, dir: number, y: number, h: number)
		add(out, "Window", "Block", a, y, l + dir * 1.05, 6, h, 0.2, "#2e3f56", { m = "Glass", t = 0.1 })
		add(out, "WindowHood", "Block", a, y + h / 2 + 0.6, l + dir * 1.4, 8, 0.8, 0.8, STONE_D, { m = "Limestone" })
		add(out, "WindowSill", "Block", a, y - h / 2 - 0.4, l + dir * 1.4, 7.4, 0.6, 0.8, STONE_D, { m = "Limestone" })
	end
	for _, e in { -1, 1 } do
		for k = 0, 3 do
			add(out, "Pilaster", "Block", e * (12 + k * 24), P + H / 2, L0 - 0.9, 3, H, 1, STONE_D, { m = "Limestone" })
			if k > 0 then
				tall(e * k * 24, L0, -1, P + 18, 12)
			end
		end
		for k = 0, 1 do
			add(out, "Pilaster", "Block", e * (WING0 + k * 23), P + H / 2, L1 + 0.9, 3, H, 1, STONE_D, { m = "Limestone" })
			tall(e * (WING0 + 11.5 + k * 23), L1, 1, P + 18, 12)
		end
	end
	tall(0, L0, -1, P + 22, 6)
	add(out, "Cornice", "Block", 0, P + H + 0.6, (L0 + L1) / 2, A1 - A0 + 4, 1.2, L1 - L0 + 4, STONE_D, { m = "Limestone", tier = "far" })
	add(out, "Roof", "Block", 0, P + H + 1.4, (L0 + L1) / 2, A1 - A0, 0.6, L1 - L0, "#9aa1a6", { m = "Slate", solid = true, tier = "far" })
	add(out, "Parapet", "Block", 0, P + H + 2.2, L0 + 1, A1 - A0 + 4, 1.4, 2, STONE, { m = "Limestone" })
	-- The dome over the Grand Hall: a drum with windows, the dome, its lantern.
	add(out, "Drum", "Cylinder", 0, P + H + 5, -4, 8, 44, 44, STONE, { m = "Limestone", rz = HALF_PI, tier = "far" })
	for k = 0, 11 do
		local ang = k / 12 * math.pi * 2
		add(out, "DrumWindow", "Block", math.cos(ang) * 22.12, P + H + 5, -4 + math.sin(ang) * 22.12, 0.3, 4.4, 3.2, "#2e3f56", { m = "Glass", ry = -ang, t = 0.1 })
	end
	-- (Its middle 3 over the drum and its foot on the roof: centred on the drum's top, the lower
	-- half came down through the Grand Hall's skylight as a ball; Studio walk, 2026-12-21.)
	add(out, "Dome", "Ball", 0, P + H + 12, -4, 42, 21, 42, "#7fa79a", { s = "Egg", m = "Metal", tier = "far", shadow = true })
	add(out, "DomeRib", "Ball", 0, P + H + 12.05, -4, 42.4, 21.2, 3, "#6b9083", { s = "Egg", m = "Metal" })
	add(out, "DomeRib", "Ball", 0, P + H + 12.05, -4, 3, 21.2, 42.4, "#6b9083", { s = "Egg", m = "Metal" })
	add(out, "Lantern", "Cylinder", 0, P + H + 24.5, -4, 5, 5, 5, STONE, { m = "Limestone", rz = HALF_PI, tier = "far" })
	add(out, "LanternCap", "Ball", 0, P + H + 27.8, -4, 5.4, 3, 5.4, "#7fa79a", { s = "Egg", m = "Metal" })
	add(out, "Finial", "Cylinder", 0, P + H + 30.3, -4, 3, 0.4, 0.4, GOLD, { m = "Metal", rz = HALF_PI })
end

-- The public halls: the entrance hall (l 30..58), the Grand Hall under the dome (l -40..30), the
-- east and west galleries either side; their floors, walls, the art in them.
local function halls(out: { Piece })
	local FLOOR_Y = P + 0.05
	-- Marble floors: the halls' checks.
	add(out, "Floor", "Block", 0, P + 0.02, (Museum.WING + L1) / 2, A1 - A0 - 4, 0.04, L1 - Museum.WING - 4, MARBLE, { m = "Marble" })
	for i = -5, 5 do
		for j = -4, 4 do
			if (i + j) % 2 == 0 then
				add(out, "FloorCheck", "Block", i * 9, FLOOR_Y, 8 + j * 9, 9, 0.04, 9, MARBLE_V, { m = "Marble", tier = "fine" })
			end
		end
	end
	-- The Grand Hall's walls: east and west, with archways into the side galleries.
	for _, e in { -1, 1 } do
		wallL(out, e * 50, Museum.WING, 30, P, P + H, MARBLE, { { -24, -8, P + 16 }, { 8, 24, P + 16 } }, { m = "Marble", solid = true })
	end
	-- The entrance hall's back wall: a wide arch into the Grand Hall.
	wallA(out, 30, A0 + 1, A1 - 1, P, P + H, MARBLE, { { -18, 18, P + 22 } }, { m = "Marble", solid = true })
	-- The heist wing's front wall: shut all along (no way in from the halls).
	wallA(out, Museum.WING, A0 + 1, A1 - 1, P, P + H, MARBLE, nil, { m = "Marble", solid = true })
	-- The ceiling over the halls (the dome's well open in the Grand Hall's middle).
	add(out, "Ceiling", "Block", 0, P + H - 0.5, 45, A1 - A0 - 4, 1, 30, "#efe9dc", { m = "Plaster", solid = true })
	for _, e in { -1, 1 } do
		add(out, "Ceiling", "Block", e * 75, P + H - 0.5, -6, 46, 1, 72, "#efe9dc", { m = "Plaster", solid = true })
		add(out, "Ceiling", "Block", e * 37, P + H - 0.5, -6, 26, 1, 72, "#efe9dc", { m = "Plaster", solid = true })
	end
	add(out, "Ceiling", "Block", 0, P + H - 0.5, 23, 48, 1, 14, "#efe9dc", { m = "Plaster", solid = true })
	add(out, "Ceiling", "Block", 0, P + H - 0.5, -35, 48, 1, 14, "#efe9dc", { m = "Plaster", solid = true })
	add(out, "Oculus", "Cylinder", 0, P + H - 0.2, -4, 0.6, 48, 48, GOLD, { m = "Metal", rz = HALF_PI })
	-- (Just under the gold oculus, so the hall below sees a glass disc ringed in gold.)
	-- The dome's ceiling seen from the hall: a pale painted sky, gold ribs out from a sunburst.
	-- (A see-through glass disc showed the dark roof over it: a black pit hanging over the hall;
	-- Studio walk 2026-12-21.)
	add(out, "Skylight", "Cylinder", 0, P + H - 0.56, -4, 0.3, 40, 40, "#dbe8ee", { m = "Plaster", rz = HALF_PI })
	add(out, "SkyGlow", "Cylinder", 0, P + H - 0.74, -4, 0.06, 26, 26, "#eef4f6", { m = "Plaster", rz = HALF_PI })
	add(out, "Sunburst", "Cylinder", 0, P + H - 0.8, -4, 0.08, 6, 6, GOLD, { m = "Metal", rz = HALF_PI })
	for k = 0, 7 do
		local ang = k / 8 * math.pi
		add(out, "SkyRib", "Block", 0, P + H - 0.78, -4, 39, 0.06, 0.5, GOLD, { m = "Metal", ry = ang })
	end
	add(out, "SkyLight", "Block", 0, P + H - 2, -4, 0.2, 0.2, 0.2, "#000000", { t = 1, light = { colour = "#fff4e0", range = 40, brightness = 0.8 } })
	-- The entrance hall: the ticket desk, ropes, a floor plan board, the ceiling lamps.
	add(out, "Desk", "Block", 30, P + 2, 44, 18, 4, 4, WOOD, { m = "Wood", solid = true })
	add(out, "DeskTop", "Block", 30, P + 4.1, 44, 18.6, 0.3, 4.6, "#3b2e25", { m = "Wood" })
	add(out, "DeskSign", "Block", 30, P + 6.2, 41.9, 10, 1.8, 0.2, "#1f3a68", { text = "TICKETS   FREE TODAY", font = "LuckiestGuy", tc = "#ffd27a", pad = 0.12, ry = math.pi })
	for _, e in { -4, 4 } do
		add(out, "SignPost", "Cylinder", 30 + e, P + 4.9, 42.15, 1.5, 0.3, 0.3, BRONZE, { m = "Metal", rz = HALF_PI })
	end
	add(out, "PlanBoard", "Block", -34, P + 6, 56.8, 14, 8, 0.3, "#1f3a68", { text = "GRAND HALL   OLD MASTERS   SCULPTURE", font = "LuckiestGuy", pad = 0.1 })
	-- (Stood on two bronze posts with weighted feet, a rail along its top.)
	for _, e in { -5.6, 5.6 } do
		add(out, "PlanPost", "Block", -34 + e, P + 5.1, 57.15, 0.5, 10.2, 0.4, BRONZE, { m = "Metal" })
		add(out, "PlanFoot", "Block", -34 + e, P + 0.2, 57.15, 0.9, 0.4, 3, BRONZE, { m = "Metal" })
	end
	add(out, "PlanRail", "Block", -34, P + 10.15, 56.95, 14.4, 0.3, 0.7, BRONZE, { m = "Metal" })
	for k = -2, 2 do
		add(out, "RopePost", "Cylinder", k * 6, P + 1.6, 36, 3.2, 0.5, 0.5, GOLD, { m = "Metal", rz = HALF_PI })
		if k < 2 then
			add(out, "Rope", "Cylinder", k * 6 + 3, P + 2.6, 36, 5.4, 0.3, 0.3, RED, { m = "Fabric" })
		end
	end
	for k = -1, 1 do
		add(out, "Chandelier", "Ball", k * 34, P + H - 6, 45, 4, 3, 4, "#fff1c9", { m = "Neon", t = 0.2, light = { colour = "#ffe2a8", range = 30, brightness = 1 } })
		add(out, "ChandelierChain", "Block", k * 34, P + H - 3, 45, 0.2, 5, 0.2, GOLD, { m = "Metal" })
	end
	-- The Grand Hall: the empty frame on its back wall (the heist wing's), paintings round the
	-- walls, statues on plinths, benches, red runners, a guard rope before the frame.
	painting(out, 0, P + 14, Museum.WING + 1.2, 0, 1, 18, 12, 0, true)
	add(out, "FrameCard", "Block", 14.5, P + 7, Museum.WING + 1.06, 6, 3, 0.12, "#f6f0dc", { text = "THE MIDNIGHT GARDEN\nSTOLEN!", font = "LuckiestGuy", tc = "#8e1b1b", ts = "none", pad = 0.1, ry = math.pi })
	add(out, "Tape", "Block", 0, P + 3, Museum.WING + 6, 24, 0.5, 0.1, "#ffd23f", { text = "POLICE LINE  DO NOT CROSS", tc = "#1b1b1b", ts = "none", font = "LuckiestGuy", both = true, pad = 0.02 })
	for _, e in { -1, 1 } do
		add(out, "TapePost", "Cylinder", e * 12, P + 1.6, Museum.WING + 6, 3.2, 0.5, 0.5, "#ffd23f", { rz = HALF_PI })
	end
	local seed = 1
	for _, e in { -1, 1 } do
		for _, l in { -30, 0, 22 } do
			painting(out, e * 48.8, P + 13, l, -e, 0, 11, 8, seed)
			seed += 1
		end
	end
	for _, e in { -1, 1 } do
		for _, a in { -38, 38 } do
			if a * e > 0 then
				painting(out, a, P + 13, 28.8, 0, -1, 12, 8, seed)
				seed += 1
			end
		end
	end
	-- Marble busts on fluted pedestals down the hall's middle, either side of the dome's well,
	-- each looking in across the hall.
	for k, at in { { -22, 12 }, { 22, 12 }, { -22, -22 }, { 22, -22 } } do
		local a, l = at[1], at[2]
		local f = if a < 0 then 1 else -1 -- (the way it looks: in, across the hall)
		add(out, "PedestalFoot", "Block", a, P + 0.4, l, 3.6, 0.8, 3.6, MARBLE_V, { m = "Marble", solid = true })
		add(out, "Pedestal", "Cylinder", a, P + 3.4, l, 5.2, 2.4, 2.4, MARBLE, { m = "Marble", rz = HALF_PI, solid = true })
		for j = 0, 5 do
			local ang = j / 6 * math.pi * 2
			add(out, "Flute", "Block", a + math.cos(ang) * 1.22, P + 3.4, l + math.sin(ang) * 1.22, 0.18, 4.6, 0.18, MARBLE_V, { m = "Marble", tier = "fine" })
		end
		add(out, "PedestalCap", "Block", a, P + 6.2, l, 3, 0.4, 3, MARBLE_V, { m = "Marble" })
		local tone = if k % 2 == 0 then "#f2efe8" else "#e9e4da"
		add(out, "BustBase", "Cylinder", a, P + 6.7, l, 0.6, 1.4, 1.4, tone, { m = "Marble", rz = HALF_PI })
		add(out, "BustChest", "Ball", a, P + 7.9, l, 1.6, 1.8, 3.4, tone, { s = "Egg", m = "Marble", ry = 0 })
		add(out, "BustNeck", "Cylinder", a, P + 9, l, 0.8, 0.8, 0.8, tone, { m = "Marble", rz = HALF_PI })
		add(out, "BustHead", "Ball", a + f * 0.1, P + 9.9, l, 1.5, 1.8, 1.4, tone, { s = "Egg", m = "Marble" })
		add(out, "BustHair", "Ball", a - f * 0.15, P + 10.4, l, 1.4, 1.2, 1.5, if k <= 2 then MARBLE_V else tone, { s = "Egg", m = "Marble" })
		-- The face: brow, nose, the eyes set in under the brow, lips. (On phones too: without them
		-- the busts read as stacked balls; Studio walk, 2026-12-21.)
		add(out, "BustBrow", "Block", a + f * 0.8, P + 10.25, l, 0.24, 0.22, 0.95, tone, { m = "Marble" })
		add(out, "BustNose", "Block", a + f * 0.9, P + 9.85, l, 0.26, 0.5, 0.26, tone, { m = "Marble" })
		for _, e in { -1, 1 } do
			add(out, "BustEye", "Ball", a + f * 0.76, P + 10.05, l + e * 0.3, 0.12, 0.16, 0.24, "#cfc8ba", { s = "Egg", m = "Marble" })
		end
		add(out, "BustLips", "Block", a + f * 0.78, P + 9.45, l, 0.1, 0.12, 0.42, "#d8d0c2", { m = "Marble" })
		add(out, "BustPlaque", "Block", a + f * 1.25, P + 5.6, l, 0.08, 0.5, 1.6, GOLD, { m = "Metal", tier = "fine" })
	end
	-- The centrepiece under the dome: a tall bronze urn on a round plinth.
	add(out, "CentrePlinth", "Cylinder", 0, P + 1.5, -4, 3, 12, 12, MARBLE_V, { m = "Marble", rz = HALF_PI, solid = true })
	add(out, "CentrePlinthLip", "Cylinder", 0, P + 3.1, -4, 0.2, 12.6, 12.6, MARBLE, { m = "Marble", rz = HALF_PI })
	add(out, "UrnFoot", "Cylinder", 0, P + 3.6, -4, 1, 3.6, 3.6, BRONZE, { m = "Metal", rz = HALF_PI })
	add(out, "UrnStem", "Cylinder", 0, P + 4.6, -4, 1.2, 1.8, 1.8, BRONZE, { m = "Metal", rz = HALF_PI })
	add(out, "UrnBody", "Ball", 0, P + 7.4, -4, 5.4, 4.6, 5.4, BRONZE, { s = "Egg", m = "Metal" })
	add(out, "UrnBand", "Cylinder", 0, P + 7.6, -4, 0.5, 5.5, 5.5, GOLD, { m = "Metal", rz = HALF_PI })
	add(out, "UrnNeck", "Cylinder", 0, P + 10.2, -4, 1.4, 2.6, 2.6, BRONZE, { m = "Metal", rz = HALF_PI })
	add(out, "UrnLip", "Cylinder", 0, P + 11, -4, 0.4, 3.6, 3.6, GOLD, { m = "Metal", rz = HALF_PI })
	for _, e in { -1, 1 } do
		-- A loop handle: an arm out from the neck, then down to the shoulder.
		add(out, "UrnHandle", "Block", e * 2.05, P + 10.35, -4, 1.8, 0.35, 0.45, GOLD, { m = "Metal" })
		add(out, "UrnHandle", "Block", e * 2.75, P + 9.2, -4, 0.38, 2.6, 0.45, GOLD, { m = "Metal", rz = e * -0.12 })
	end
	for _, e in { -1, 1 } do
		for _, l in { -26, 18 } do
			add(out, "Bench", "Block", e * 32, P + 1.6, l, 8, 0.4, 2.4, "#3b2e25", { m = "Leather", solid = true })
			add(out, "BenchFoot", "Block", e * 32, P + 0.7, l, 7, 1.4, 1.6, DARK, { m = "Metal" })
		end
	end
	add(out, "Runner", "Block", 0, P + 0.1, 30, 12, 0.04, 56, RED, { m = "Fabric" })
	-- The side galleries (a 50..100 either side): more paintings, a long bench, display cases.
	for _, e in { -1, 1 } do
		local mid = e * 75
		for k, l in { -32, -8, 16, 44 } do
			painting(out, e * 98.8, P + 12, l, -e, 0, 13, 9, 10 + k + (if e > 0 then 10 else 0))
		end
		for k, l in { -24, 0, 24 } do
			add(out, "Case", "Block", mid, P + 2, l, 6, 4, 4, "#3b2e25", { m = "Wood", solid = true })
			add(out, "CaseGlass", "Block", mid, P + 5.4, l, 5.6, 2.8, 3.6, "#d7ecf5", { m = "Glass", t = 0.6 })
			add(out, "CaseThing", "Ball", mid, P + 4.8, l, 1.4, 1.6, 1.4, if k == 2 then GOLD else "#7a5b3c", { s = "Egg", m = if k == 2 then "Metal" else "Wood", tier = "fine" })
		end
		add(out, "GalleryName", "Block", e * 50 - e * 1.2, P + 20, -16, 12, 2.2, 0.2, "#1f3a68", { text = if e < 0 then "OLD MASTERS" else "SCULPTURE", font = "LuckiestGuy", pad = 0.1, ry = if e < 0 then -HALF_PI else HALF_PI })
		add(out, "Chandelier", "Ball", mid, P + H - 6, 0, 4, 3, 4, "#fff1c9", { m = "Neon", t = 0.2, light = { colour = "#ffe2a8", range = 30, brightness = 1 } })
		-- (A bronze ring round it on six arms with a candle bulb each, on a stem from a ceiling rose.)
		add(out, "ChandelierRose", "Cylinder", mid, P + H - 1.15, 0, 0.3, 2.4, 2.4, BRONZE, { m = "Metal", rz = HALF_PI })
		add(out, "ChandelierStem", "Cylinder", mid, P + H - 2.9, 0, 3.8, 0.35, 0.35, BRONZE, { m = "Metal", rz = HALF_PI })
		add(out, "ChandelierCap", "Cylinder", mid, P + H - 4.6, 0, 0.5, 1.8, 1.8, BRONZE, { m = "Metal", rz = HALF_PI })
		for k = 0, 2 do
			add(out, "ChandelierArm", "Block", mid, P + H - 6, 0, 7.6, 0.25, 0.25, BRONZE, { m = "Metal", ry = k * math.pi / 3 })
		end
		for k = 0, 5 do
			local ang = k * math.pi / 3
			local ca, cl = mid + math.cos(ang) * 3.7, math.sin(ang) * 3.7
			add(out, "ChandelierBulb", "Ball", ca, P + H - 5.5, cl, 0.6, 0.9, 0.6, "#fff1c9", { s = "Egg", m = "Neon", tier = "fine" })
		end
	end
end

-- The heist wing: its room walls, floors, the lasers, the gallery's boards and its guard, the
-- drop and its stones and arms, the plates, the vault.
local function wing(out: { Piece })
	local R = Museum.ROOMS
	local DIM = "#3a3f4a"
	local W_C = "#5b6170"
	-- The walls between the rooms (with the ways through).
	wallL(out, -70, -128, -42, P, P + H, W_C, { { -58, -46, P + 10 } }, { m = "Concrete", solid = true })
	wallL(out, -10, -78, -42, P, P + H, W_C, { { -58, -46, P + 10 } }, { m = "Concrete", solid = true })
	wallL(out, 50, -128, -42, P, P + H, W_C, { { -58, -46, P + 10 }, { -126, -112, P + 12 } }, { m = "Concrete", solid = true })
	wallA(out, -79, -70, 50, P, P + H, W_C, nil, { m = "Concrete", solid = true })
	-- Floors: the hall's dark tiles, the gallery's boards (Museum.CREAKY), the plates hall's
	-- marble, the vault's steel. (The Spinning Floor's is the drop: no floor at P.)
	add(out, "WingFloor", "Block", (R[1].a0 + R[1].a1) / 2, P - 0.45, (R[1].l0 + R[1].l1) / 2, R[1].a1 - R[1].a0 + 2, 1, R[1].l1 - R[1].l0 + 2, "#2a2d34", { m = "Slate", solid = true })
	add(out, "WingFloor", "Block", (R[4].a0 + R[4].a1) / 2, P - 0.45, (R[4].l0 + R[4].l1) / 2, R[4].a1 - R[4].a0 + 2, 1, R[4].l1 - R[4].l0 + 2, "#e9e4da", { m = "Marble", solid = true })
	add(out, "WingFloor", "Block", (R[5].a0 + R[5].a1) / 2, P - 0.45, (R[5].l0 + R[5].l1) / 2, R[5].a1 - R[5].a0 + 2, 1, R[5].l1 - R[5].l0 + 2, "#4d535c", { m = "DiamondPlate", solid = true })
	add(out, "WingCeiling", "Block", 0, P + H - 0.5, (L0 + Museum.WING) / 2, A1 - A0 - 4, 1, Museum.WING - L0 - 2, "#22252b", { m = "Concrete", solid = true })
	-- Dim blue night lamps along the rooms.
	for k, r in R do
		local ca, cl = (r.a0 + r.a1) / 2, (r.l0 + r.l1) / 2
		add(out, "NightLamp", "Block", ca, P + 20, cl, 2, 0.4, 2, "#9fc4ff", { m = "Neon", light = { colour = "#8fb6ff", range = 40, brightness = 0.8 } })
		-- (In a steel shade on a drop rod from the ceiling.)
		add(out, "NightShade", "Block", ca, P + 20.35, cl, 2.6, 0.4, 2.6, DARK, { m = "Metal" })
		add(out, "NightRod", "Cylinder", ca, P + (20.5 + H - 1) / 2, cl, H - 21.5, 0.25, 0.25, DARK, { m = "Metal", rz = HALF_PI })
	end
	-- Each room's name on a board hung just inside its way in, facing you as you come in.
	for k, sg in { { -90, -112, 0 }, { -62, -52, HALF_PI }, { -2, -52, HALF_PI }, { 58, -52, HALF_PI }, { 42, -119, -HALF_PI } } do
		local along = sg[3] == 0
		add(out, "RoomSign", "Block", sg[1], P + 11, sg[2], 9, 1.8, 0.25, DIM, { text = string.upper(R[k].name), font = "LuckiestGuy", tc = "#ffd27a", pad = 0.1, ry = sg[3] })
		for _, e in { -3.6, 3.6 } do
			add(out, "SignWire", "Block", sg[1] + (if along then e else 0), P + 11.9 + (H - 12.4) / 2, sg[2] + (if along then 0 else e), 0.08, H - 12.4, 0.08, DARK, { m = "Metal" })
		end
	end
	-- 1. The Laser Hall: security cameras, the low beams (fixed), the sweeping ones (movers).
	local r1 = R[1]
	for k, b in Museum.LOW_BEAMS do
		add(out, "Laser", "Block", (r1.a0 + r1.a1) / 2, P + b.y, b.l, r1.a1 - r1.a0, 0.22, 0.22, "#ff2a2a", { m = "Neon", tag = `laser:low{k}`, light = { colour = "#ff3030", range = 8, brightness = 1 } })
		for _, e in { r1.a0 + 0.2, r1.a1 - 0.2 } do
			add(out, "LaserBox", "Block", e, P + b.y, b.l, 0.6, 1, 1, DARK, { m = "Metal" })
		end
	end
	for k, s in Museum.SWEEPS do
		add(out, "LaserRail", "Block", (r1.a0 + r1.a1) / 2, P + H - 4, s.l, r1.a1 - r1.a0, 0.4, 0.6, DARK, { m = "Metal" })
		add(out, "Sweep", "Block", Museum.sweepA(k, 0), P + 7, s.l, 0.22, 14, 0.22, "#ff2a2a", { m = "Neon", tag = `laser:sweep{k}`, light = { colour = "#ff3030", range = 10, brightness = 1 } })
	end
	for _, l in { -118, -84, -50 } do
		add(out, "Camera", "Block", r1.a1 - 1.2, P + 16, l, 1.2, 1, 2.2, "#d0d4da", { m = "Metal", ry = -0.5 })
		add(out, "CameraMount", "Block", r1.a1 - 0.4, P + 16.2, l, 1.2, 0.4, 0.4, DARK, { m = "Metal" })
		add(out, "CameraEye", "Block", r1.a1 - 1.73, P + 15.9, l + 0.97, 0.3, 0.3, 0.2, "#ff2a2a", { m = "Neon", ry = -0.5, tier = "fine" })
	end
	-- 2. The Sleeping Guard: the boards, paintings, the guard's chair and desk lamp.
	local r2 = R[2]
	for j = 1, 4 do
		for i = 1, 6 do
			local cr = Museum.CREAKY[j][i]
			local ba = r2.a0 + (i - 0.5) * Museum.BOARD_A + 0.2
			local bl = r2.l1 - (j - 0.5) * Museum.BOARD_L - 0.2
			add(out, "Board", "Block", ba, P - 0.35, bl, Museum.BOARD_A - 0.3, 0.8 + (if cr then 0.1 else 0), Museum.BOARD_L - 0.3, if cr then "#5a3a22" else "#9a7048", { m = "WoodPlanks", solid = true, tag = `board:{i},{j}`, rz = if cr then (hash(i, j) - 0.5) * 0.04 else nil })
			if cr then
				-- (Warped: a lifted plank end and a split.)
				add(out, "Warp", "Block", ba + 2, P + 0.12, bl - 2.4, 3.6, 0.25, 1, "#4a2e1a", { m = "WoodPlanks", rz = 0.08 })
				add(out, "Split", "Block", ba - 1.5, P + 0.12, bl + 1, 0.2, 0.05, 5, "#2a1a10", { tier = "fine" })
			end
		end
	end
	-- (Dark under the boards, in the cracks between them.)
	add(out, "BoardBed", "Block", (r2.a0 + r2.a1) / 2, P + 0.02, (r2.l0 + r2.l1) / 2, r2.a1 - r2.a0 + 2, 0.03, r2.l1 - r2.l0 + 2, "#1a120c", { m = "Wood" })
	-- (The strip south of the boards to the wall: floor too, safe.)
	add(out, "WingFloor", "Block", (r2.a0 + r2.a1) / 2, P - 0.45, r2.l0 + 0.5, r2.a1 - r2.a0, 1, 1, "#9a7048", { m = "WoodPlanks", solid = true })
	local g = Museum.GUARD
	add(out, "GuardChair", "Block", g.a, P + 1.6, g.l + 1.5, 3, 0.4, 3, "#3b2e25", { m = "Wood", solid = true })
	add(out, "GuardChairBack", "Block", g.a, P + 3.6, g.l, 3, 4, 0.4, "#3b2e25", { m = "Wood" })
	for _, e in { { -1.25, 0.25 }, { 1.25, 0.25 }, { -1.25, 2.75 }, { 1.25, 2.75 } } do
		add(out, "GuardChairLeg", "Block", g.a + e[1], P + 0.7, g.l + e[2], 0.35, 1.45, 0.35, "#3b2e25", { m = "Wood" })
	end
	add(out, "GuardDesk", "Block", g.a + 4.5, P + 1.4, g.l + 2, 4, 2.8, 3, WOOD, { m = "Wood", solid = true })
	add(out, "GuardLamp", "Block", g.a + 5, P + 3.4, g.l + 2, 0.8, 1.2, 0.8, "#ffd27a", { m = "Neon", light = { colour = "#ffcf7a", range = 14, brightness = 0.7 } })
	add(out, "GuardMug", "Cylinder", g.a + 3.6, P + 3.2, g.l + 2.2, 0.8, 0.6, 0.6, "#eeeeee", { rz = HALF_PI, tier = "fine" })
	add(out, "Zzz", "Block", g.a, P + 8.5, g.l + 2, 3, 1.8, 0.1, "#ffffff", { text = "Zzz", font = "LuckiestGuy", both = true, ts = "#1f3a68", t = 1, tag = "zzz" })
	for k, a in { -60, -40, -20 } do
		painting(out, a, P + 12, r2.l1 + 0.8, 0, -1, 10, 7, 30 + k)
	end
	-- 3. The Spinning Floor: the drop's walls and floor, the stones, the arms' hubs and beams.
	local r3 = R[3]
	add(out, "DropFloor", "Block", (r3.a0 + r3.a1) / 2, Museum.DROP - 0.5, (r3.l0 + r3.l1) / 2, r3.a1 - r3.a0 + 2, 1, r3.l1 - r3.l0 + 2, "#0d0f14", { m = "Slate", solid = true })
	for _, e in { r3.l0 - 0.5, r3.l1 + 0.5 } do
		add(out, "DropWall", "Block", (r3.a0 + r3.a1) / 2, (Museum.DROP + P) / 2, e, r3.a1 - r3.a0 + 2, P - Museum.DROP, 1, "#15181f", { m = "Concrete", solid = true })
	end
	for _, e in { r3.a0 - 0.5, r3.a1 + 0.5 } do
		add(out, "DropWall", "Block", e, (Museum.DROP + P) / 2, (r3.l0 + r3.l1) / 2, 1, P - Museum.DROP, r3.l1 - r3.l0, "#15181f", { m = "Concrete", solid = true })
	end
	-- (Ledges at its two ends, by the ways in and out.)
	add(out, "Ledge", "Block", r3.a0 + 3, P - 0.45, -52, 6, 1, 12, "#2a2d34", { m = "Slate", solid = true })
	add(out, "Ledge", "Block", r3.a1 - 3, P - 0.45, -52, 6, 1, 12, "#2a2d34", { m = "Slate", solid = true })
	for k, s in Museum.STONES do
		add(out, "Stone", "Cylinder", s.a, (Museum.DROP + P) / 2, s.l, P - Museum.DROP, s.r * 2, s.r * 2, "#3a3f4a", { m = "Slate", rz = HALF_PI, solid = true })
		add(out, "StoneTop", "Cylinder", s.a, P + 0.05, s.l, 0.1, s.r * 2 - 0.6, s.r * 2 - 0.6, "#c9b27a", { m = "Marble", rz = HALF_PI })
		add(out, "StoneGlow", "Cylinder", s.a, P + 0.05, s.l, 0.06, s.r * 2 + 0.2, s.r * 2 + 0.2, "#7fb2ff", { m = "Neon", rz = HALF_PI, t = 0.5, tier = "fine" })
	end
	for k, arm in Museum.ARMS do
		local s = Museum.STONES[arm.stone]
		add(out, "ArmHub", "Cylinder", s.a, P + 0.9, s.l, 1.8, 1.2, 1.2, DARK, { m = "Metal", rz = HALF_PI, solid = true })
		add(out, "Arm", "Block", s.a + arm.len / 2, P + arm.y, s.l, arm.len, 0.25, 0.25, "#ff2a2a", { m = "Neon", tag = `arm:{k}`, light = { colour = "#ff3030", range = 8, brightness = 1 } })
	end
	-- 4. The plates: each a round bronze plate with its symbol, a light that comes on stepped.
	for k, p in Museum.PLATES do
		add(out, "Plate", "Cylinder", p.a, P + 0.12, p.l, 0.24, Museum.PLATE_R * 2, Museum.PLATE_R * 2, BRONZE, { m = "Metal", rz = HALF_PI, tag = `plate:{k}` })
		add(out, "PlateSymbol", "Block", p.a, P + 0.26, p.l, 4, 4, 0.04, BRONZE, { m = "Metal", text = string.upper(Museum.SYMBOLS[k]), tc = "#f6e7c1", font = "LuckiestGuy", pad = 0.1, ry = math.pi, rx = HALF_PI, tag = `plate:{k}` })
		add(out, "PlateLamp", "Cylinder", p.a, P + 0.2, p.l, 0.1, Museum.PLATE_R * 2 + 0.6, Museum.PLATE_R * 2 + 0.6, "#ffd27a", { m = "Neon", rz = HALF_PI, t = 0.85, tag = `plate:{k}` })
	end
	add(out, "PlatesBoard", "Block", 98.9, P + 9, -60, 14, 5, 0.2, DIM, { text = "IN THE PAINTING'S ORDER", font = "LuckiestGuy", tc = "#ffd27a", pad = 0.1, ry = HALF_PI })
	-- 5. The vault: the round door (rolls aside once the plates are done), the stand, gold.
	local vd = Museum.WAYS[4]
	add(out, "VaultDoor", "Cylinder", 50, P + 6.5, (vd.from + vd.to) / 2, 2.4, 13, 13, "#9aa3ad", { m = "DiamondPlate", solid = true, tag = "vaultdoor" })
	add(out, "VaultWheel", "Cylinder", 51.6, P + 6.5, (vd.from + vd.to) / 2, 0.6, 5, 5, "#d4af37", { m = "Metal", tag = "vaultdoor" })
	for k = 0, 3 do
		add(out, "VaultSpoke", "Block", 52, P + 6.5, (vd.from + vd.to) / 2, 0.3, 6, 0.4, "#d4af37", { m = "Metal", rx = k * math.pi / 4, tag = "vaultdoor" })
	end
	local st = Museum.STAND
	add(out, "Stand", "Cylinder", st.a, P + 0.6, st.l, 1.2, st.r * 2, st.r * 2, "#1b1d24", { m = "Marble", rz = HALF_PI, solid = true, tag = "stand" })
	add(out, "StandRing", "Cylinder", st.a, P + 1.25, st.l, 0.1, st.r * 2 + 0.4, st.r * 2 + 0.4, "#b7c9ff", { m = "Neon", rz = HALF_PI })
	add(out, "StandLight", "Block", st.a, P + H - 3, st.l, 3, 0.4, 3, "#dfe8ff", { m = "Neon", light = { colour = "#cfdcff", range = 40, brightness = 1.6 } })
	add(out, "StandLightHood", "Block", st.a, P + H - 2.65, st.l, 3.6, 0.4, 3.6, DARK, { m = "Metal" })
	for _, e in { -1.2, 1.2 } do
		add(out, "StandLightRod", "Cylinder", st.a + e, P + H - 1.7, st.l, 1.6, 0.25, 0.25, DARK, { m = "Metal", rz = HALF_PI })
	end
	for k = 1, 8 do
		local ga, gl = -60 + k * 6, -124 + hash(k, 3) * 3
		add(out, "GoldBars", "Block", ga, P + 0.8, gl, 4, 1.6, 2.4, GOLD, { m = "Metal" })
		add(out, "GoldBars", "Block", ga, P + 2, gl, 3, 0.8, 1.8, GOLD, { m = "Metal", tier = "fine" })
	end
	-- The south wall: a wall of safe deposit boxes, floor to well over your head, brass handles.
	-- (In a steel rack against the wall.)
	add(out, "DepositRack", "Block", -38, P + 7.9, -128, 56.4, 15.8, 0.8, "#5c636b", { m = "Metal" })
	for i = 0, 13 do
		for j = 0, 5 do
			local ba, by = -64 + i * 4, P + 1.4 + j * 2.6
			add(out, "Deposit", "Block", ba, by, -127.6, 3.8, 2.4, 0.6, "#8d949c", { m = "Metal" })
			add(out, "DepositHandle", "Block", ba + 1.2, by, -127.2, 0.5, 0.25, 0.2, GOLD, { m = "Metal", tier = "fine" })
		end
	end
	-- Gold piled on low carts either side of the stand, spotlights over it, a velvet rope ring.
	for _, cart in { { -40, -100 }, { 22, -108 } } do
		add(out, "Cart", "Block", cart[1], P + 1.2, cart[2], 8, 0.4, 5, "#3a3f4a", { m = "Metal", solid = true })
		for _, w in { { -3.2, -2 }, { 3.2, -2 }, { -3.2, 2 }, { 3.2, 2 } } do
			add(out, "CartWheel", "Cylinder", cart[1] + w[1], P + 0.5, cart[2] + w[2], 0.4, 1, 1, DARK, { m = "Rubber" })
		end
		for k = 0, 5 do
			local ga, gl = cart[1] - 2.4 + (k % 3) * 2.4, cart[2] - 1 + math.floor(k / 3) * 2
			add(out, "GoldBar", "Block", ga, P + 1.8, gl, 2, 0.8, 1.2, GOLD, { m = "Metal" })
		end
		for k = 0, 2 do
			add(out, "GoldBar", "Block", cart[1] - 1.2 + k * 1.2, P + 2.6, cart[2], 1.1, 0.8, 2, GOLD, { m = "Metal", tier = "fine" })
		end
	end
	for k = 0, 7 do
		local ang = k / 8 * math.pi * 2
		add(out, "StandPost", "Cylinder", st.a + math.cos(ang) * (st.r + 3), P + 1.6, st.l + math.sin(ang) * (st.r + 3), 3.2, 0.5, 0.5, GOLD, { m = "Metal", rz = HALF_PI })
		local nang = (k + 0.5) / 8 * math.pi * 2
		-- (A gap in the rope at the stand's front, toward the way in.)
		if k ~= 0 then
			local len = 2 * (st.r + 3) * math.sin(math.pi / 8)
			add(out, "StandRope", "Block", st.a + math.cos(nang) * (st.r + 3) * math.cos(math.pi / 8), P + 2.5, st.l + math.sin(nang) * (st.r + 3) * math.cos(math.pi / 8), len, 0.3, 0.3, RED, { m = "Fabric", ry = -(nang + HALF_PI) })
		end
	end
	for _, e in { -1, 1 } do
		add(out, "Spot", "Cylinder", st.a + e * 12, P + H - 3, st.l, 2.4, 1.6, 1.6, DARK, { m = "Metal", rz = HALF_PI + e * 0.5 })
		add(out, "SpotStem", "Block", st.a + e * 12, P + H - 1.8, st.l, 0.35, 1.8, 0.35, DARK, { m = "Metal" })
		add(out, "SpotLens", "Cylinder", st.a + e * 11.3, P + H - 4.1, st.l, 0.2, 1.4, 1.4, "#dfe8ff", { m = "Neon", rz = HALF_PI + e * 0.5 })
	end
	for _, a in { -50, 30 } do
		add(out, "Safe", "Block", a, P + 4, -84, 8, 8, 3, "#6f7781", { m = "DiamondPlate", solid = true })
		add(out, "SafeDial", "Cylinder", a, P + 4.5, -85.6, 0.3, 1.6, 1.6, "#2b2b33", { m = "Metal", ry = HALF_PI })
	end
end

local cache: { Piece }? = nil
function Museum.pieces(): { Piece }
	if cache then
		return cache
	end
	local out: { Piece } = {}
	outside(out)
	shell(out)
	halls(out)
	wing(out)
	cache = out
	return out
end

return Museum
