--!strict
-- Sandglass City, under the Dune Sea (shared/Sandglass has the way there): the city the sand
-- swallowed in one night. One long level, room after room, each with its own checkpoint:
--
--   street  the sunken high street: domed houses up to their sills in sand, the broken hourglass
--   hall    the Hall of Falling Sand: floor stones that sink under you, quicker the further you get
--   court   the Mirror Court: sixteen turning mirrors bounce one sunbeam down its four floors
--   rings   the Ring Gallery: three great stone rings, turned to the signs carved earlier in the city
--   vault   the Hourglass Vault: the Dune Wraith, and the hourglass that flips when you take it
--   run     the way out: 90 seconds, the sand coming up behind you
--
-- Built only while a player's in it (client/SandglassCity), let go when they leave. Everything here
-- is plain arithmetic: the pieces (shared/IslandKit's shape, in the city's own frame: +v on into the
-- city, u across, y 0 its floors) and the rules server/Sandglass checks.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Sand = shared("Sandglass")
local Kit = shared("IslandKit")

local City = {}

type Piece = { [string]: any }
type Out = { Piece }

local HALF_PI = math.pi / 2
local box, post, span, rod, h = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.hash
local C = Sand.C
local S, D, E, P, G, GD, T, TD, SAND, SAND2 = C.stone, C.stoneDark, C.stoneDeep, C.pale, C.gold, C.goldDark, C.teal, C.tealDark, C.sand, C.sandDark
local ROCK, ROCK2 = "#6b4a34", "#59402f"

-- Where it lies: right under its gate, far below the desert's ground.
City.AT = { x = Sand.GATE.x, y = -300, z = Sand.GATE.z }
function City.world(u: number, y: number, v: number): (number, number, number)
	return City.AT.x + u, City.AT.y + y, City.AT.z + v
end
function City.toLocal(x: number, y: number, z: number): (number, number, number)
	return x - City.AT.x, y - City.AT.y, z - City.AT.z
end
local function at(u: number, y: number, v: number, yaw: number?): any
	local x, yy, z = City.world(u, y, v)
	return { x = x, y = yy, z = z, yaw = yaw or 0 }
end

-- The rooms: their boxes (the inside), which are near enough to show together, and their light.
City.ROOMS = {
	{ id = "street", name = "Sunken Street", u0 = -46, u1 = 46, v0 = 0, v1 = 150, y0 = -4, y1 = 60 },
	{ id = "hall", name = "Hall of Falling Sand", u0 = -22, u1 = 22, v0 = 150, v1 = 294, y0 = -24, y1 = 36 },
	{ id = "court", name = "The Mirror Court", u0 = -42, u1 = 42, v0 = 294, v1 = 382, y0 = -2, y1 = 64 },
	{ id = "rings", name = "The Ring Gallery", u0 = -32, u1 = 32, v0 = 382, v1 = 456, y0 = -2, y1 = 46 },
	{ id = "vault", name = "The Hourglass Vault", u0 = -40, u1 = 40, v0 = 456, v1 = 540, y0 = -2, y1 = 58 },
	{ id = "run", name = "The Way Out", u0 = 46, u1 = 90, v0 = 0, v1 = 540, y0 = -30, y1 = 90 },
}
City.ROOM = {} :: { [string]: any }
for i, r in City.ROOMS do
	r.i = i
	City.ROOM[r.id] = r
end
function City.inside(x: number, y: number, z: number): boolean
	local u, yy, v = City.toLocal(x, y, z)
	return u > -70 and u < 110 and v > -40 and v < 570 and yy > -60 and yy < 110
end
function City.roomAt(x: number, y: number, z: number): string?
	local u, yy, v = City.toLocal(x, y, z)
	for _, r in City.ROOMS do
		if u >= r.u0 - 3 and u < r.u1 + 3 and v >= r.v0 and v < r.v1 and yy > r.y0 - 20 and yy < r.y1 + 6 then
			return r.id
		end
	end
	return nil
end
-- The rooms to have built when you're in one: it, and those either side.
function City.shown(id: string): { string }
	local i = City.ROOM[id].i
	local out = { id }
	if id == "run" then
		return { "run", "vault" }
	end
	for _, j in { i - 1, i + 1 } do
		local r = City.ROOMS[j]
		if r then
			table.insert(out, r.id)
		end
	end
	return out
end

-- Where you stand coming into each room (its checkpoint), facing on in.
City.START = {
	street = at(0, 0.4, 14, math.pi),
	hall = at(0, 0.4, 156, math.pi),
	court = at(0, 0.4, 301, math.pi),
	rings = at(0, 0.4, 390, math.pi),
	vault = at(0, 0.4, 464, math.pi),
}
City.LEAVE = at(0, 2, 4) -- the foot of the stair up, back out

-- How far a player's got (their flags): the furthest room open to them.
function City.reached(have: { [string]: boolean }): string
	return if have.rings then "vault" elseif have.court then "rings" elseif have.hall then "court" elseif have.gate then "street" else "street"
end

-- ---- The Hall of Falling Sand: rules -------------------------------------------------------------------

-- Its floor stones: { u, v, w, d, hold (seconds it bears you) }, 0 when you've solid floor. They sink
-- once stood on and come back up a while after.
City.TILES = {} :: { any }
City.SAND_Y = -14 -- the falling sand's level, down in the pit
City.SINK, City.BACK = 1.4, 4
City.ISLES = { { v0 = 150, v1 = 163 }, { v0 = 206, v1 = 213 }, { v0 = 250, v1 = 257 }, { v0 = 283, v1 = 294 } }
do
	-- (Rows of three, some stones long gone.)
	local rows = {
		{ v = 167.4, on = { 1, 1, 1 } }, { v = 175.6, on = { 1, 1, 0 } }, { v = 183.8, on = { 0, 1, 1 } }, { v = 192, on = { 1, 0, 1 } }, { v = 200.2, on = { 1, 1, 0 } },
		{ v = 217.4, on = { 0, 1, 1 } }, { v = 225.6, on = { 1, 1, 0 } }, { v = 233.8, on = { 1, 0, 0 } }, { v = 242, on = { 1, 1, 0 } },
		{ v = 261.4, on = { 0, 1, 0 } }, { v = 269.6, on = { 1, 0, 1 } }, { v = 277.8, on = { 0, 1, 0 } },
	} :: { any }
	for r, row in rows do
		for q = 1, 3 do
			if row.on[q] == 1 then
				table.insert(City.TILES, { u = (q - 2) * 9.6, v = row.v, w = 7.6, d = 6.6, hold = if r <= 5 then 1.3 elseif r <= 9 then 1.1 else 0.95, row = r })
			end
		end
	end
end
City.HALL_END = at(0, 0.4, 288)

-- ---- The Mirror Court: rules -----------------------------------------------------------------------------

-- Four floors, FLOOR_H apart, each a gallery round the open court: nine places in a 3 x 3 (col, row
-- -1..1, SPACE apart), the middle one the open air. A turning mirror sends the beam one of four
-- ways: 1 = +v (on into the city), 2 = +u, 3 = -v, 4 = -u. The beam drops in at the top floor's
-- `from`, runs from mirror to mirror, and at a floor's eye drops through to the next. blocks: fallen
-- stone the beam can't pass (between two places). The last eye is the inner gate's.
City.FLOOR_H = 15
City.SPACE = 28
City.COURT_V = 338
City.DIRS = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
City.FLOORS = {
	-- (Bottom floor first: the gate's eye is at (0, 1).)
	{ from = { 0, -1 }, eye = { 0, 1 }, mirrors = { { 0, -1, 1 }, { -1, -1, 3 }, { -1, 1, 1 }, { 1, -1, 2 }, { 1, 1, 3 } }, blocks = { { 0, -1, 0, 1 }, { 1, -1, 1, 1 } } },
	{ from = { -1, 0 }, eye = { 0, -1 }, mirrors = { { -1, 0, 4 }, { -1, 1, 1 }, { 1, 1, 2 }, { 1, -1, 3 } }, blocks = {} },
	{ from = { 0, 1 }, eye = { -1, 0 }, mirrors = { { 0, 1, 1 }, { 0, -1, 2 }, { -1, -1, 4 }, { 1, -1, 1 } }, blocks = {} },
	{ from = { -1, -1 }, eye = { 0, 1 }, mirrors = { { -1, -1, 4 }, { 1, -1, 2 }, { 1, 1, 1 } }, blocks = {} },
} :: { any }
-- Every mirror in one list (the states a player sends are in this order): { floor, col, row, start }.
City.MIRRORS = {} :: { any }
for f, fl in City.FLOORS do
	for _, m in fl.mirrors do
		table.insert(City.MIRRORS, { floor = f, col = m[1], row = m[2], start = m[3], k = #City.MIRRORS + 1 })
	end
end
function City.node(floor: number, col: number, row: number): (number, number, number)
	return col * City.SPACE, (floor - 1) * City.FLOOR_H + 4.2, City.COURT_V + row * City.SPACE
end
local function blocked(fl: any, c0: number, r0: number, c1: number, r1: number): boolean
	for _, b in fl.blocks do
		-- (A block between two places in line: the beam passing any part of the way between stops.)
		local onCol = b[1] == b[3] and c0 == b[1] and c1 == b[1]
		local onRow = b[2] == b[4] and r0 == b[2] and r1 == b[2]
		if onCol and math.max(r0, r1) > math.min(b[2], b[4]) and math.min(r0, r1) < math.max(b[2], b[4]) then
			return true
		elseif onRow and math.max(c0, c1) > math.min(b[1], b[3]) and math.min(c0, c1) < math.max(b[1], b[3]) then
			return true
		end
	end
	return false
end
-- The beam's way with the mirrors in `states`: its stretches ({ u, y, v } to { u, y, v }) and whether
-- it reaches the inner gate.
function City.trace(states: { number }): ({ { any } }, boolean)
	local segs = {}
	local mirror: { [string]: number } = {}
	for k, m in City.MIRRORS do
		mirror[`{m.floor}:{m.col}:{m.row}`] = states[k] or m.start
	end
	local function p(f: number, c: number, r: number): { number }
		local u, y, v = City.node(f, c, r)
		return { u, y, v }
	end
	for f = #City.FLOORS, 1, -1 do
		local fl = City.FLOORS[f]
		local c, r = fl.from[1], fl.from[2]
		local top = p(f, c, r)
		table.insert(segs, { { top[1], if f == #City.FLOORS then 66 else top[2] + City.FLOOR_H, top[3] }, top })
		local seen: { [string]: boolean } = {}
		local through = false
		while true do
			local key = `{f}:{c}:{r}`
			local dir = mirror[key]
			if not dir or seen[key] then
				break
			end
			seen[key] = true
			local d = City.DIRS[dir]
			local from = p(f, c, r)
			-- On to the next mirror or the eye in line, or out against the wall.
			local nc, nr = c, r
			local stop = false
			local hit: string? = nil
			while not stop do
				local tc, tr = nc + d[1], nr + d[2]
				if math.abs(tc) > 1 or math.abs(tr) > 1 then
					-- (Into the wall behind.)
					local e = p(f, nc, nr)
					table.insert(segs, { from, { e[1] + d[1] * 13, e[2], e[3] + d[2] * 13 } })
					stop = true
				elseif blocked(fl, nc, nr, tc, tr) then
					local e = p(f, nc, nr)
					table.insert(segs, { from, { e[1] + d[1] * 12, e[2], e[3] + d[2] * 12 } })
					stop = true
				else
					nc, nr = tc, tr
					if nc == fl.eye[1] and nr == fl.eye[2] then
						table.insert(segs, { from, p(f, nc, nr) })
						hit, stop = "eye", true
					elseif mirror[`{f}:{nc}:{nr}`] then
						table.insert(segs, { from, p(f, nc, nr) })
						hit, stop = "mirror", true
					end
				end
			end
			if hit == "eye" then
				through = true
				break
			elseif hit == nil then
				break
			end
			c, r = nc, nr
		end
		if not through then
			return segs, false
		end
	end
	return segs, true
end
function City.startStates(): { number }
	local out = {}
	for k, m in City.MIRRORS do
		out[k] = m.start
	end
	return out
end
-- "1342..." <-> states (nil if it isn't one).
function City.packStates(s: { number }): string
	return table.concat(s, "")
end
function City.readStates(text: string): { number }?
	if #text ~= #City.MIRRORS then
		return nil
	end
	local out = {}
	for ch in string.gmatch(text, "%d") do
		local n = tonumber(ch) :: number
		if n < 1 or n > 4 then
			return nil
		end
		table.insert(out, n)
	end
	return if #out == #City.MIRRORS then out else nil
end
-- One way they all stand once it's done (drawn when you come back).
City.SOLVED = "4124412343414214"
City.COURT_SWITCH = at(0, 0.4, 366) -- by the inner gate

-- ---- The Ring Gallery: rules -------------------------------------------------------------------------------

City.SIGNS = { "☀️", "🌙", "⭐", "🐍", "🦂", "🦅", "🏺", "🔥" }
City.SIGN_NAMES = { "Sun", "Moon", "Star", "Snake", "Scorpion", "Eagle", "Jar", "Fire" }
-- Each player's own answer (so nobody can just be told it): the sign each ring must show at the top,
-- outer, middle, inner. Never the one it starts on (the first).
function City.answer(userId: number): { number }
	local out = {}
	local n = math.abs(userId) % 1000003
	for k = 1, 3 do
		out[k] = 2 + math.floor(h(n + k * 977, k * 31 + 5) * 7) % 7
	end
	return out
end
function City.ringsRight(userId: number, text: string): boolean
	return text == table.concat(City.answer(userId), "")
end
-- Where the three carvings are (each shows one ring's sign): the broken hourglass in the street, the
-- second island in the hall, the Mirror Court's top floor.
City.CARVINGS = {
	{ room = "street", ring = "OUTER", u = -11.3, y = 5, v = 84, ry = HALF_PI },
	{ room = "hall", ring = "MIDDLE", u = 21.3, y = 7, v = 253.5, ry = HALF_PI },
	{ room = "court", ring = "INNER", u = 0, y = 53, v = 297.2, ry = math.pi },
}

-- ---- The vault and the way out: rules -------------------------------------------------------------------------

City.ESCAPE = 90 -- seconds
City.PRIZE = at(0, 0.4, 500)
-- The way out: a passage from the vault's side door back under the street and up, in legs. path: its
-- middle line, { u, y, v }, its floor at y.
City.PATH = {
	{ 40, 0, 522 }, { 56, 0, 522 }, { 56, 0, 440 }, { 56, 8, 400 }, { 56, 8, 300 }, { 56, 0, 262 }, { 56, 0, 170 }, { 56, 14, 112 }, { 56, 14, 26 },
	{ 80, 14, 26 }, { 80, 14, 96 }, { 80, 28, 150 }, { 80, 28, 250 }, { 80, 40, 300 }, { 80, 40, 392 }, { 80, 58, 452 }, { 80, 58, 506 },
}
City.PATH_LEN = 0
City.AT_S = {} :: { number } -- each path point's distance along
for i, q in City.PATH do
	if i > 1 then
		local a = City.PATH[i - 1]
		City.PATH_LEN += math.sqrt((q[1] - a[1]) ^ 2 + (q[2] - a[2]) ^ 2 + (q[3] - a[3]) ^ 2)
	end
	City.AT_S[i] = City.PATH_LEN
end
-- How far along the way out (u, y, v) is, and how far off its middle.
function City.along(u: number, y: number, v: number): (number, number)
	local best, bs = math.huge, 0
	for i = 1, #City.PATH - 1 do
		local a, b = City.PATH[i], City.PATH[i + 1]
		local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local l2 = dx * dx + dy * dy + dz * dz
		local t = math.clamp(((u - a[1]) * dx + (y - a[2]) * dy + (v - a[3]) * dz) / l2, 0, 1)
		local px, py, pz = a[1] + dx * t - u, a[2] + dy * t - y, a[3] + dz * t - v
		local d = math.sqrt(px * px + py * py + pz * pz)
		if d < best then
			best, bs = d, City.AT_S[i] + math.sqrt(l2) * t
		end
	end
	return bs, best
end
function City.pointAt(s: number): (number, number, number, number)
	for i = 1, #City.PATH - 1 do
		if s <= City.AT_S[i + 1] or i == #City.PATH - 1 then
			local a, b = City.PATH[i], City.PATH[i + 1]
			local t = math.clamp((s - City.AT_S[i]) / (City.AT_S[i + 1] - City.AT_S[i]), 0, 1)
			return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, math.atan2(b[1] - a[1], b[3] - a[3])
		end
	end
	return 0, 0, 0, 0
end
-- The sand's front, that far along the way at t seconds: nothing for a breath, then steadily after
-- you, reaching the end as the time runs out.
function City.front(t: number): number
	local k = math.clamp((t - 9) / (City.ESCAPE - 9), 0, 1)
	return City.PATH_LEN * k
end
-- Gaps in the floor to jump ({ s, length }), and stones shaken from the roof ({ s, off, every, at }).
-- (All jumped at a walk: a jump carries you 8.2 studs, 13 at a sprint.)
City.GAPS = { { s = 140, len = 6.5 }, { s = 236, len = 7 }, { s = 330, len = 7 }, { s = 470, len = 7.5 }, { s = 690, len = 7 }, { s = 742, len = 8 }, { s = 890, len = 7.5 }, { s = 950, len = 8 } }
City.FALLS = {} :: { any }
for k = 1, 14 do
	table.insert(City.FALLS, { s = 66 + k * 66, off = (k % 3 - 1) * 4.2, every = 3.2, at = (k * 0.73) % 3.2 })
end
City.WAY_W = 14
City.OUT = at(80, 58.4, 503)
-- Whether an escape that began at `from` is good at `now` (seconds): in time, and not a jump there.
function City.escaped(from: number, now: number): boolean
	local t = now - from
	return from > 0 and t >= City.PATH_LEN / 60 and t <= City.ESCAPE + 4
end

-- ---- What it's built of -----------------------------------------------------------------------------------------

local INKSTONE = "#2c1b0f" -- dark stone behind words
local ENAMEL = "#2b6a70" -- the blue-green disc behind each sign: every picture stands out on it
-- A heap of sand.
local function drift(out: Out, u: number, y: number, v: number, w: number, t: number, d: number, k: number?)
	box(out, "Drift", "Egg", u, y, v, w, t, d, if (k or 0) % 2 == 0 then SAND else SAND2, "Sand")
end
-- A column: stepped foot, banded shaft, a flared head. broken: only so much of it left standing.
local function column(out: Out, u: number, y: number, v: number, tall: number, w: number, broken: boolean?)
	box(out, "ColumnFoot", "Block", u, y + 0.5, v, w + 1.6, 1, w + 1.6, D, "Sandstone", { solid = true })
	box(out, "ColumnFoot", "Block", u, y + 1.3, v, w + 0.8, 0.7, w + 0.8, S, "Sandstone", { lod = "fine" })
	post(out, "ColumnShaft", u, y + 1, v, tall - 3, w, P, "Sandstone", { solid = true })
	box(out, "ColumnBand", "Cylinder", u, y + 2.6, v, 0.5, w + 0.25, w + 0.25, G, "Metal", { rz = HALF_PI })
	if broken then
		box(out, "ColumnBreak", "Block", u + w * 0.15, y + tall - 2, v, w * 0.7, 1, w * 0.6, S, "Sandstone", { rz = 0.3, ry = 0.4 })
		return
	end
	box(out, "ColumnBand", "Cylinder", u, y + tall - 3.4, v, 0.6, w + 0.25, w + 0.25, T, "SmoothPlastic", { rz = HALF_PI })
	post(out, "ColumnHead", u, y + tall - 2.6, v, 1.2, w + 0.9, S, "Sandstone")
	box(out, "ColumnCap", "Block", u, y + tall - 0.7, v, w + 2, 1.4, w + 2, D, "Sandstone")
end
-- A hanging lamp: an hourglass of amber glass in a gold frame, on a chain from y1.
local function lamp(out: Out, u: number, y: number, v: number, y1: number, k: number?, dim: boolean?)
	local s = k or 1
	span(out, "LampChain", "Block", { u, y + 1.6 * s, v }, { u, y1, v }, 0.12, 0.12, GD, "Metal", { lod = "fine" })
	for _, sy in { -1, 1 } do
		box(out, "LampPlate", "Cylinder", u, y + sy * 1.4 * s, v, 0.25 * s, 1.7 * s, 1.7 * s, G, "Metal", { rz = HALF_PI })
		box(out, "LampGlass", "Ball", u, y + sy * 0.62 * s, v, 1.2 * s, 1.2 * s, 1.2 * s, C.glow, "Neon", if sy == 1 and not dim then { light = { range = 34 * s, brightness = 1.7, colour = C.glow } } else nil)
	end
	for q = 0, 2 do
		local a = q * math.pi * 2 / 3
		post(out, "LampBar", u + math.sin(a) * 0.72 * s, y - 1.4 * s, v + math.cos(a) * 0.72 * s, 2.8 * s, 0.14 * s, G, "Metal", { lod = "fine" })
	end
end
-- A standing brazier.
local function brazier(out: Out, u: number, y: number, v: number)
	post(out, "BrazierStem", u, y, v, 3, 0.7, GD, "Metal", { solid = true })
	box(out, "BrazierFoot", "Cylinder", u, y + 0.2, v, 0.4, 2.2, 2.2, D, "Sandstone", { rz = HALF_PI })
	box(out, "BrazierBowl", "Cylinder", u, y + 3.3, v, 0.9, 2.6, 2.6, G, "Metal", { rz = HALF_PI })
	box(out, "BrazierFire", "Cylinder", u, y + 3.75, v, 0.2, 2, 2, C.sun, "Neon", { rz = HALF_PI, fire = true, light = { range = 30, brightness = 1.8, colour = C.sun } })
end
-- A band of carved signs along a wall face: from (u, y, v) running `len` along +v (along = 1) or +u.
local function frieze(out: Out, u: number, y: number, v: number, len: number, acrossU: boolean, face: number, seed: number)
	local w = if acrossU then len else 0.3
	local d = if acrossU then 0.3 else len
	box(out, "FriezeBand", "Block", u, y, v, w, 3.2, d, D, "Sandstone")
	for _, sy in { -1, 1 } do
		box(out, "FriezeEdge", "Block", u, y + sy * 1.75, v, if acrossU then len else 0.5, 0.35, if acrossU then 0.5 else len, G, "Metal")
	end
	local n = math.floor(len / 3.2)
	for k = 0, n - 1 do
		local t = -len / 2 + (k + 0.5) * len / n
		local cu = if acrossU then u + t else u + face * 0.22
		local cv = if acrossU then v + face * 0.22 else v + t
		local kind = math.floor(h(seed, k) * 5)
		local c = if kind % 2 == 0 then G else T
		local m = if kind % 2 == 0 then "Metal" else "SmoothPlastic"
		local function chip(a: number, b: number, ww: number, hh: number, turn: number)
			-- (a along the wall, b up; turned in the wall's own plane.)
			local p = box(out, "FriezeSign", "Block", if acrossU then cu + a else cu, y + b, if acrossU then cv else cv + a, if acrossU then ww else 0.16, hh, if acrossU then 0.16 else ww, c, m, { lod = "fine" })
			if acrossU then
				p.rz = turn
			else
				p.rx = -turn
			end
		end
		if kind == 0 then
			-- An hourglass.
			chip(0, 0.85, 1.5, 0.26, 0)
			chip(0, -0.85, 1.5, 0.26, 0)
			chip(0, 0, 0.24, 1.9, 0.62)
			chip(0, 0, 0.24, 1.9, -0.62)
		elseif kind == 1 then
			-- Water.
			for q = -1, 1 do
				chip(q * 0.55, 0.45 - (q % 2) * 0.2, 0.7, 0.22, 0.6 * (if q % 2 == 0 then 1 else -1))
				chip(q * 0.55, -0.45 - (q % 2) * 0.2, 0.7, 0.22, 0.6 * (if q % 2 == 0 then 1 else -1))
			end
		elseif kind == 2 then
			-- The sun over the dunes.
			chip(0, 0.45, 0.9, 0.9, math.pi / 4)
			chip(0, 0.45, 0.9, 0.9, 0)
			chip(0, -0.75, 1.9, 0.26, 0)
		elseif kind == 3 then
			-- An eye.
			chip(0, 0.35, 1.7, 0.2, 0.16)
			chip(0, -0.35, 1.7, 0.2, -0.16)
			chip(0, 0, 0.5, 0.5, math.pi / 4)
		else
			-- A stepped tower.
			chip(0, -0.75, 1.8, 0.5, 0)
			chip(0, -0.2, 1.2, 0.5, 0)
			chip(0, 0.4, 0.6, 0.7, 0)
		end
	end
end
-- A wall of dressed blocks: courses with a few stones standing proud, from v0 to v1 at u (face: which
-- way its inside looks), y0 to y1.
local function sideWall(out: Out, u: number, face: number, v0: number, v1: number, y0: number, y1: number, seed: number)
	local len, tall = v1 - v0, y1 - y0
	box(out, "Wall", "Block", u - face * 1.5, (y0 + y1) / 2, (v0 + v1) / 2, 3, tall, len, S, "Sandstone", { solid = true })
	box(out, "WallFoot", "Block", u + face * 0.3, y0 + 1.1, (v0 + v1) / 2, 0.8, 2.2, len, E, "Sandstone")
	for k = 0, math.floor(tall / 7) - 1 do
		box(out, "WallCourse", "Block", u + face * 0.06, y0 + 6 + k * 7, (v0 + v1) / 2, 0.16, 0.24, len, D, "Sandstone", { lod = "fine" })
	end
	for k = 0, math.floor(len / 9) do
		local v = v0 + 3 + h(seed, k) * (len - 6)
		local y = y0 + 3.8 + h(seed, k + 50) * (tall - 9)
		box(out, "WallStone", "Block", u + face * 0.12, y, v, 0.3, 2 + h(seed, k + 90) * 1.4, 3.4 + h(seed, k + 120) * 2, if k % 2 == 0 then P else D, "Sandstone", { lod = "fine" })
	end
end
local function endWall(out: Out, v: number, face: number, u0: number, u1: number, y0: number, y1: number, doorU: number?, doorW: number?, doorH: number?)
	-- (A wall across, with a doorway in it when it has one.)
	if not doorW then
		box(out, "Wall", "Block", (u0 + u1) / 2, (y0 + y1) / 2, v - face * 1.5, u1 - u0, y1 - y0, 3, S, "Sandstone", { solid = true })
		return
	end
	local du, dw, dh = doorU or 0, doorW :: number, doorH :: number
	for _, q in { { u0, du - dw / 2 }, { du + dw / 2, u1 } } do
		box(out, "Wall", "Block", (q[1] + q[2]) / 2, (y0 + y1) / 2, v - face * 1.5, q[2] - q[1], y1 - y0, 3, S, "Sandstone", { solid = true })
	end
	box(out, "WallOver", "Block", du, (dh + y1) / 2, v - face * 1.5, dw, y1 - dh, 3, S, "Sandstone", { solid = true })
end
-- A carved doorway's dressing on an end wall: jambs, a lintel, a sun disc over it.
local function doorway(out: Out, u: number, v: number, face: number, w: number, tall: number)
	for _, sx in { -1, 1 } do
		box(out, "DoorJamb", "Block", u + sx * (w / 2 + 1.1), tall / 2, v + face * 0.5, 2.2, tall, 1.6, P, "Sandstone", { solid = true })
		for k = 0, 3 do
			box(out, "JambMark", "Block", u + sx * (w / 2 + 1.1), 2.4 + k * (tall - 4) / 3, v + face * 1.36, 1, 1.4, 0.16, if k % 2 == 0 then T else G, if k % 2 == 0 then "SmoothPlastic" else "Metal", { lod = "fine", rz = if k % 2 == 0 then 0 else math.pi / 4 })
		end
	end
	box(out, "DoorLintel", "Block", u, tall + 1.1, v + face * 0.7, w + 5.6, 2.2, 2, D, "Sandstone")
	box(out, "DoorCap", "Block", u, tall + 2.6, v + face * 0.8, w + 7, 0.8, 2.6, P, "Sandstone")
	box(out, "DoorSun", "Cylinder", u, tall + 1.2, v + face * 1.7, 0.5, 2.8, 2.8, G, "Metal", { ry = HALF_PI })
	box(out, "DoorSunEye", "Cylinder", u, tall + 1.2, v + face * 1.95, 0.3, 1.2, 1.2, C.sun, "Neon", { ry = HALF_PI })
	for _, sx in { -1, 1 } do
		for q = 0, 2 do
			box(out, "DoorWing", "Block", u + sx * (2.6 + q * 0.9), tall + 1.3 + q * 0.12, v + face * 1.65, 1.6 - q * 0.2, 0.5, 0.3, if q % 2 == 0 then T else G, if q % 2 == 0 then "SmoothPlastic" else "Metal", { lod = "fine", rz = sx * 0.12 })
		end
	end
end
-- A stream of sand falling from y1 to y0 (tag "fall": client/SandglassCity makes it move).
local function fall(out: Out, u: number, v: number, y0: number, y1: number, w: number)
	box(out, "SandFall", "Cylinder", u, (y0 + y1) / 2, v, y1 - y0, w, w, "#e8c890", "Sand", { rz = HALF_PI, t = 0.12, tag = "fall" })
	drift(out, u, y0 + w * 0.3, v, w * 5, w * 2.4, w * 5)
end
-- One carving: a slab with a ring drawn on it (which of the three) and its sign's place in the middle.
function City.carvingPieces(k: number, sign: string): Out
	local out: Out = {}
	box(out, "CarvingSlab", "Block", 0, 0, 0, 7.4, 7.4, 0.6, D, "Sandstone")
	box(out, "CarvingEdge", "Block", 0, 0, 0.08, 8, 8, 0.5, G, "Metal")
	box(out, "CarvingFace", "Block", 0, 0, -0.1, 6.8, 6.8, 0.6, "#4a3423", "Sandstone")
	for r = 1, 3 do
		local R = 3.05 - (r - 1) * 0.62
		for q = 0, 15 do
			local a, b = q * math.pi / 8, (q + 1) * math.pi / 8
			span(out, "CarvingRing", "Block", { math.sin(a) * R, math.cos(a) * R, -0.45 }, { math.sin(b) * R, math.cos(b) * R, -0.45 }, 0.2, if r == k then 0.34 else 0.14, if r == k then C.sun else GD, if r == k then "Neon" else "Metal")
		end
	end
	box(out, "CarvingMedal", "Cylinder", 0, 0, -0.38, 0.1, 3, 3, ENAMEL, "SmoothPlastic", { ry = HALF_PI })
	box(out, "CarvingSign", "Block", 0, 0, -0.46, 2.5, 2.5, 0.05, "#4a3423", "SmoothPlastic", { t = 1, text = sign, tc = "#ffffff", ts = "none", noFrame = true })
	return out
end

-- ---- The Sunken Street --------------------------------------------------------------------------------------------

-- A house of the old city, its front's middle at (u, 0, v), facing the way `face` along u: storeys
-- stepping back, a dome or a stepped crown, lit windows, a door half drowned in sand.
local function house(out: Out, u: number, v: number, face: number, w: number, storeys: number, seed: number)
	local depth = 15
	local y = -1.5 - h(seed, 1) * 2.4 -- (sunk)
	local wall = ({ S, P, "#cfa06a", "#e0bd8a" })[seed % 4 + 1]
	local mid = u - face * depth / 2
	for st = 0, storeys - 1 do
		local inset = st * 1.7
		local ww, dd = w - inset * 2, depth - inset
		local cu = mid - face * inset / 2
		local fu = cu + face * dd / 2
		box(out, "HouseWall", "Block", cu, y + 5 + st * 10, v, dd, 10, ww, if st % 2 == 0 then wall else P, "Sandstone", { solid = st == 0 })
		box(out, "HouseCornice", "Block", cu, y + 10 + st * 10, v, dd + 1.2, 0.8, ww + 1.2, D, "Sandstone")
		for k = 0, math.floor(ww / 2.2) do
			box(out, "HouseMerlon", "Block", fu + face * 0.2, y + 10.9 + st * 10, v - ww / 2 + 0.6 + k * (ww - 1.2) / math.floor(ww / 2.2), 0.7, 1, 1, wall, "Sandstone", { lod = "fine" })
		end
		-- Its windows: arched, latticed, most still lit.
		local n = if ww > 16 then 3 else 2
		for k = 0, n - 1 do
			local wv = v + (k - (n - 1) / 2) * (ww / n)
			if st > 0 or not (n == 3 and k == 1) then
				local lit = h(seed, 10 + st * 5 + k) > 0.3
				local wy = y + 6 + st * 10
				box(out, "HouseWindow", "Block", fu + face * 0.06, wy, wv, 0.16, 3.8, 2.4, if lit then "#ffbe62" else "#3b2a1f", if lit then "Neon" else "SmoothPlastic")
				box(out, "WindowArch", "Cylinder", fu + face * 0.06, wy + 1.9, wv, 0.16, 2.4, 2.4, if lit then "#ffbe62" else "#3b2a1f", if lit then "Neon" else "SmoothPlastic")
				for q = -1, 1 do
					box(out, "WindowLattice", "Block", fu + face * 0.2, wy + 0.4, wv + q * 0.7, 0.16, 4.8, 0.16, E, "Wood", { lod = "fine" })
					box(out, "WindowLattice", "Block", fu + face * 0.2, wy - 0.2 + q * 1.2, wv, 0.16, 0.16, 2.4, E, "Wood", { lod = "fine" })
				end
				box(out, "WindowSill", "Block", fu + face * 0.4, wy - 2.1, wv, 0.9, 0.4, 3.2, D, "Sandstone")
				if st == 0 or h(seed, 40 + k + st) > 0.5 then
					-- A faded awning.
					local c = ({ TD, "#8e3b2c", "#c98a2e" })[(seed + k + st) % 3 + 1]
					for q = 0, 2 do
						box(out, "Awning", "Block", fu + face * 1.3, wy + 3.6, wv + (q - 1) * 1.1, 2.6, 0.16, 1.1, if q % 2 == 0 then c else P, "Fabric", { rz = -face * 0.42, lod = "fine" })
					end
				end
			end
		end
	end
	-- Its sides: a window each a storey, beam ends poking out.
	for st = 0, storeys - 1 do
		local inset = st * 1.7
		local ww, cu = w - inset * 2, mid - face * inset / 2
		for _, sz in { -1, 1 } do
			local lit = h(seed, 70 + st * 3 + sz) > 0.45
			local wy = y + 6 + st * 10
			box(out, "HouseWindow", "Block", cu, wy, v + sz * (ww / 2 + 0.06), 2.4, 3.6, 0.16, if lit then "#ffbe62" else "#3b2a1f", if lit then "Neon" else "SmoothPlastic")
			for q = -1, 1 do
				box(out, "WindowLattice", "Block", cu + q * 0.7, wy, v + sz * (ww / 2 + 0.2), 0.16, 3.6, 0.16, E, "Wood", { lod = "fine" })
			end
			box(out, "WindowSill", "Block", cu, wy - 2, v + sz * (ww / 2 + 0.4), 3.2, 0.4, 0.9, D, "Sandstone")
			for q = 0, 3 do
				box(out, "BeamEnd", "Block", cu - 4.8 + q * 3.2, y + 8.9 + st * 10, v + sz * (ww / 2 + 0.5), 0.6, 0.6, 1, E, "Wood", { lod = "fine" })
			end
		end
	end
	-- The door, drifted to its waist.
	local fu = u
	box(out, "HouseDoor", "Block", fu + face * 0.1, y + 4.4, v, 0.3, 7.6, 3.8, "#4a3020", "WoodPlanks")
	box(out, "HouseDoorArch", "Cylinder", fu + face * 0.1, y + 8.2, v, 0.3, 3.8, 3.8, "#4a3020", "WoodPlanks")
	for _, sz in { -1, 1 } do
		box(out, "HouseDoorPost", "Block", fu + face * 0.3, y + 4.4, v + sz * 2.3, 0.8, 8.6, 0.8, D, "Sandstone")
	end
	box(out, "HouseDoorBand", "Block", fu + face * 0.32, y + 5.6, v, 0.14, 0.4, 3.6, G, "Metal", { lod = "fine" })
	drift(out, fu + face * 2, -0.9, v + (h(seed, 3) - 0.5) * 6, 9, 5, 11 + h(seed, 4) * 5, seed)
	-- Its crown.
	local ty = y + storeys * 10
	local cu = mid - face * (storeys - 1) * 0.85
	if seed % 3 == 0 then
		for k = 0, 2 do
			box(out, "HouseStep", "Block", cu, ty + 1 + k * 2, v, 9 - k * 2.6, 2, 9 - k * 2.6, if k % 2 == 0 then P else S, "Sandstone")
		end
		box(out, "HouseGem", "Block", cu, ty + 7.4, v, 1.4, 1.4, 1.4, T, "Neon", { ry = math.pi / 4, rz = math.pi / 4 })
	else
		box(out, "DomeDrum", "Cylinder", cu, ty + 1, v, 2, 9.6, 9.6, P, "Sandstone", { rz = HALF_PI })
		box(out, "DomeBand", "Cylinder", cu, ty + 2, v, 0.5, 10, 10, G, "Metal", { rz = HALF_PI })
		box(out, "Dome", "Ball", cu, ty + 2.4, v, 9.2, 9.2, 9.2, if seed % 3 == 1 then T else GD, if seed % 3 == 1 then "SmoothPlastic" else "Metal")
		for k = 0, 7 do
			local a = k * math.pi / 4
			span(out, "DomeRib", "Block", { cu + math.sin(a) * 4.5, ty + 3.4, v + math.cos(a) * 4.5 }, { cu + math.sin(a) * 3.1, ty + 6, v + math.cos(a) * 3.1 }, 0.3, 0.3, G, "Metal", { lod = "fine" })
		end
		post(out, "DomeSpike", cu, ty + 6.8, v, 3, 0.4, G, "Metal")
		box(out, "DomeBall", "Ball", cu, ty + 8.2, v, 1, 1, 1, G, "Metal")
	end
end

-- The broken hourglass, twice a house's height, in the middle of the square.
local function monument(out: Out, u: number, v: number)
	box(out, "MonumentStep", "Cylinder", u, 0.4, v, 1.2, 26, 26, D, "Sandstone", { rz = HALF_PI, solid = true })
	box(out, "MonumentStep", "Cylinder", u, 1.2, v, 1.2, 22.4, 22.4, S, "Sandstone", { rz = HALF_PI, solid = true })
	box(out, "MonumentBase", "Block", u, 3.6, v, 14, 4.4, 14, P, "Sandstone", { solid = true })
	box(out, "MonumentBand", "Block", u, 5.9, v, 14.8, 0.7, 14.8, G, "Metal")
	-- Its lower bulb still holds sand; the upper one's cracked open, its sand gone down the street.
	box(out, "MonumentPlate", "Cylinder", u, 6.8, v, 1.2, 12, 12, GD, "Metal", { rz = HALF_PI })
	box(out, "MonumentGlass", "Ball", u, 12, v, 10, 10, 10, "#ffe2ad", "Glass", { t = 0.6 })
	box(out, "MonumentSand", "Egg", u, 9.6, v, 8.6, 5.4, 8.6, SAND, "Sand")
	post(out, "MonumentNeck", u, 16, v, 3, 2, "#ffe2ad", "Glass", { t = 0.45 })
	box(out, "MonumentNeckBand", "Cylinder", u, 17.4, v, 0.8, 3, 3, G, "Metal", { rz = HALF_PI })
	for k = 0, 8 do
		-- (Shards of the upper bulb, standing round like a crown.)
		local a = k * math.pi * 2 / 9
		local tall = 4 + h(k, 5) * 5
		box(out, "BrokenGlass", "Block", u + math.sin(a) * 3.8, 19 + tall / 2, v + math.cos(a) * 3.8, 2.4, tall, 0.3, "#ffe2ad", "Glass", { t = 0.45, ry = a, rx = 0.32 })
	end
	for k = 0, 3 do
		local a = math.pi / 4 + k * HALF_PI
		post(out, "MonumentRod", u + math.sin(a) * 5.4, 7.4, v + math.cos(a) * 5.4, if k == 2 then 9 else 22, 1, G, "Metal")
		if k ~= 2 then
			box(out, "MonumentKnob", "Ball", u + math.sin(a) * 5.4, 29.6, v + math.cos(a) * 5.4, 1.8, 1.8, 1.8, G, "Metal")
		end
	end
	-- Its fallen top plate, leaning on the steps.
	box(out, "FallenPlate", "Cylinder", u + 11, 3.4, v - 5, 1.2, 12, 12, GD, "Metal", { rz = HALF_PI + 0.95, ry = 0.4, solid = true })
	drift(out, u - 6, 1, v + 12, 16, 5, 13)
	drift(out, u + 9, 0.6, v + 9, 13, 4.4, 14, 1)
end

function City.streetPieces(): Out
	local out: Out = {}
	-- The ground: the road's flags down the middle, sand either side.
	box(out, "StreetBed", "Block", 0, -2, 75, 96, 4, 156, SAND, "Sand", { solid = true })
	for k = 0, 24 do
		for q = -1, 1 do
			box(out, "Flagstone", "Block", q * 4.7 + (h(k, q + 3) - 0.5) * 0.3, 0.02 + h(k, q + 9) * 0.08, 3 + k * 6, 4.5, 0.3, 5.8, if (k + q) % 2 == 0 then S else P, "Sandstone", { ry = (h(k, q + 17) - 0.5) * 0.05 })
		end
	end
	-- The cavern: rock walls behind the houses, a rough roof with the sand's weight showing through.
	for k = 0, 7 do
		local v = 9 + k * 19
		for _, sx in { -1, 1 } do
			box(out, "CityRock", "Block", sx * (52 + h(k, sx + 2) * 3), 28, v, 12, 68, 20, if k % 2 == 0 then ROCK else ROCK2, "Slate", { solid = true, ry = sx * (h(k, 3) - 0.5) * 0.2 })
			box(out, "CityRockLedge", "Block", sx * 45, 34 + h(k, sx + 5) * 10, v + 4, 6, 6, 13, ROCK2, "Slate", { ry = (h(k, 4) - 0.5) * 0.5 })
		end
		box(out, "CityRoof", "Block", 0, 60 + h(k, 6) * 2.4, v, 112, 7, 20.4, if k % 2 == 0 then ROCK2 else ROCK, "Slate")
		for q = 0, 3 do
			local l = 3 + h(k, q + 20) * 8
			local a = (h(k, q + 30) - 0.5) * 80
			box(out, "RoofRock", "Block", a, 57 - l / 2, v + (h(k, q + 40) - 0.5) * 14, 5 + h(k, q) * 4, l, 5 + h(k, q + 1) * 4, if q % 2 == 0 then ROCK else ROCK2, "Slate", { ry = h(k, q + 50) * 3 })
			box(out, "RoofRock", "Block", a, 56 - l, v + (h(k, q + 40) - 0.5) * 14, 2.6, l * 0.8, 2.6, ROCK2, "Slate", { ry = h(k, q + 51) * 3, lod = "fine" })
		end
	end
	-- The stair you came down by, and the wall behind it.
	for k = 0, 9 do
		box(out, "ArriveStep", "Block", 0, 0.2 + k * 1.3, 3.6 - k * 1.5, 14, 1.6, 1.7, if k % 2 == 0 then S else P, "Sandstone", { solid = true })
	end
	for _, sx in { -1, 1 } do
		span(out, "ArriveRail", "Block", { sx * 7.6, 2, 5 }, { sx * 7.6, 15.6, -10.6 }, 1.4, 3, D, "Sandstone", { solid = true })
		brazier(out, sx * 9.6, 0, 9)
		box(out, "ArriveWall", "Block", sx * 28, 28, -2, 42, 64, 4, ROCK, "Slate", { solid = true })
	end
	box(out, "ArriveOver", "Block", 0, 42, -2, 16, 38, 4, ROCK2, "Slate")
	box(out, "ArriveLight", "Block", 0, 19, -11, 12, 9, 0.3, "#fff0cf", "Neon", { light = { range = 40, brightness = 1.6, colour = "#ffe7bd" } })
	box(out, "ArriveBack", "Block", 0, 12, -12.4, 16, 24, 1, ROCK2, "Slate", { solid = true })
	-- The houses, four a side.
	local hs = {
		{ 1, 24, 17, 2, 4 }, { 1, 47, 19, 3, 9 }, { 1, 118, 18, 2, 7 }, { 1, 139, 14, 3, 11 },
		{ -1, 26, 18, 3, 6 }, { -1, 49, 16, 2, 5 }, { -1, 116, 19, 3, 10 }, { -1, 138, 15, 2, 8 },
	}
	for _, q in hs do
		house(out, q[1] * 23, q[2], -q[1], q[3], q[4], q[5])
	end
	-- The square in the middle, and what stood round it: stalls, jars, a boat nobody needs now.
	monument(out, 0, 84)
	for k, q in { { 27, 74 }, { 28, 92 }, { -28, 76 }, { -27, 95 } } do
		local u, v = q[1], q[2]
		local c = ({ "#8e3b2c", TD, "#c98a2e", "#5c4a8a" })[k]
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				post(out, "StallPost", u + a * 3, -0.4, v + b * 3.4, 7.4, 0.4, "#5a3f28", "Wood")
			end
		end
		box(out, "StallCounter", "Block", u - math.sign(u) * 2.4, 1.7, v, 1.6, 3.4, 7, "#7a5230", "WoodPlanks", { solid = true })
		for s = 0, 4 do
			box(out, "StallCloth", "Block", u, 7.4 + (if s == 2 then -0.25 elseif s == 1 or s == 3 then -0.12 else 0), v - 3.2 + s * 1.6, 7.4, 0.18, 1.6, if s % 2 == 0 then c else P, "Fabric", { rz = math.sign(u) * 0.13 })
		end
		for s = 0, 2 do
			local jv = v - 2.2 + s * 2.1
			box(out, "Jar", "Egg", u - math.sign(u) * 2.4, 4.3, jv, 1.4, 1.9, 1.4, ({ "#a2583a", "#c98a5a", TD })[(s + k) % 3 + 1], "SmoothPlastic", { lod = "fine" })
			post(out, "JarNeck", u - math.sign(u) * 2.4, 5, jv, 0.6, 0.7, "#8a4a30", "SmoothPlastic", { lod = "fine" })
		end
		lamp(out, u, 5.2, v, 7.2, 0.5, k % 2 == 0)
	end
	-- Lamps on poles down the street.
	for k = 0, 5 do
		local v = 20 + k * 23
		local sx = if k % 2 == 0 then 1 else -1
		if math.abs(v - 84) > 12 then
			post(out, "StreetPole", sx * 10, -0.5, v, 14, 0.8, E, "Wood", { solid = true })
			box(out, "StreetArm", "Block", sx * 8.6, 13, v, 3.4, 0.4, 0.4, E, "Wood")
			lamp(out, sx * 7.4, 10.4, v, 13, 1)
		end
	end
	-- Strings of old flags over the road.
	for k = 0, 3 do
		local v = 33 + k * 31 + (if k > 1 then 8 else 0)
		local prev: { number }? = nil
		for q = 0, 10 do
			local t = q / 10
			local p = { -22 + 44 * t, 20 - 4 * 4 * t * (1 - t), v + math.sin(t * 9) * 0.6 }
			if prev then
				span(out, "FlagRope", "Block", prev, p, 0.12, 0.12, "#5a3f28", "Fabric", { lod = "fine" })
			end
			if q > 0 and q < 10 then
				box(out, "Flag", "Wedge", p[1], p[2] - 1, p[3], 0.1, 1.8, 1.7, ({ "#8e3b2c", TD, "#c98a2e", P })[(q + k) % 4 + 1], "Fabric", { lod = "fine", rx = math.pi, ry = HALF_PI })
			end
			prev = p
		end
	end
	-- Sand coming down through the roof.
	fall(out, -33, 62, 0, 58, 2.2)
	fall(out, 32, 104, 0, 58, 2.8)
	fall(out, 17, 60, 0, 58, 1.2)
	for k = 0, 9 do
		local sx = if k % 2 == 0 then 1 else -1
		drift(out, sx * (15 + h(k, 60) * 5), -0.7, 12 + k * 14, 13 + h(k, 61) * 6, 3.6 + h(k, 62) * 2, 12 + h(k, 63) * 6, k)
	end
	-- The temple front at the end of the street: six columns, a pediment, the way into the hall.
	endWall(out, 150, -1, -46, 46, -2, 58, 0, 12, 15)
	doorway(out, 0, 150, -1, 12, 15)
	for k = 0, 2 do
		box(out, "TempleStep", "Block", 0, 0.05 - k * 0.02 + (2 - k) * 0.24, 146.6 - k * 0.2 + (2 - k) * 0.5, 46 - k * 1.4 + (k - 2) * 2, 0.5, 6, if k % 2 == 0 then D else S, "Sandstone", { solid = true })
	end
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			column(out, sx * (10.5 + k * 6), 0, 145, 25, 3)
		end
		brazier(out, sx * 7.6, 0.5, 141)
		drift(out, sx * 25, 0, 143, 14, 6, 11)
	end
	box(out, "TempleBeam", "Block", 0, 26.4, 145, 50, 3, 5.4, S, "Sandstone")
	frieze(out, 0, 26.4, 142.2, 48, true, -1, 77)
	for k = 0, 4 do
		box(out, "TempleGable", "Block", 0, 28.8 + k * 1.7, 145.4, 46 - k * 9.2, 1.8, 4.4, if k % 2 == 0 then P else S, "Sandstone")
		box(out, "TempleGableEdge", "Block", 0, 29.6 + k * 1.7, 143.1, 46.4 - k * 9.2, 0.3, 0.3, G, "Metal", { lod = "fine" })
	end
	box(out, "TempleSun", "Cylinder", 0, 32.6, 142.8, 0.8, 5, 5, G, "Metal", { ry = HALF_PI })
	box(out, "TempleSunEye", "Cylinder", 0, 32.6, 142.4, 0.4, 2.4, 2.4, C.sun, "Neon", { ry = HALF_PI, light = { range = 34, brightness = 1.6, colour = C.sun } })
	return out
end

-- ---- The Hall of Falling Sand ----------------------------------------------------------------------------------------

function City.hallPieces(): Out
	local out: Out = {}
	for _, sx in { -1, 1 } do
		sideWall(out, sx * 22, -sx, 153, 294, -22, 34, 100 + sx)
		frieze(out, sx * 21.7, 14, 223.5, 140, false, -sx, 130 + sx)
		for k = 0, 6 do
			local v = 160 + k * 20.5
			-- Half columns up the walls, lamps between them, sand pouring from spouts.
			box(out, "Pilaster", "Block", sx * 21.2, 5, v, 2.2, 54, 3.4, P, "Sandstone")
			box(out, "PilasterBand", "Block", sx * 21, 9.6, v, 2.4, 0.6, 3.8, G, "Metal")
			box(out, "PilasterBand", "Block", sx * 21, 18.4, v, 2.4, 0.6, 3.8, T, "SmoothPlastic")
			box(out, "PilasterHead", "Block", sx * 20.6, 30.4, v, 3.4, 2, 5, D, "Sandstone")
			if k < 6 then
				lamp(out, sx * 17.6, 8.6, v + 10, 32, 1.1, (k + sx) % 2 == 0)
				box(out, "SpoutHead", "Block", sx * 20.6, 23, v + 10.2, 3, 3, 3.6, D, "Sandstone")
				box(out, "SpoutJaw", "Block", sx * 18.9, 22.2, v + 10.2, 1.4, 0.9, 2.6, GD, "Metal")
				box(out, "SpoutEye", "Block", sx * 19.4, 23.8, v + 9.2, 0.4, 0.5, 0.5, C.sun, "Neon")
				box(out, "SpoutEye", "Block", sx * 19.4, 23.8, v + 11.2, 0.4, 0.5, 0.5, C.sun, "Neon")
				box(out, "SandFall", "Block", sx * 18.4, 4, v + 10.2, 0.9, 36, 2, "#e8c890", "Sand", { t = 0.12, tag = "fall" })
				drift(out, sx * 18.4, -14, v + 10.2, 8, 5, 10, k)
			end
		end
	end
	-- The pit of sand under the stones.
	box(out, "PitSand", "Block", 0, City.SAND_Y - 1, 223, 44, 2, 142, SAND, "Sand", { solid = true })
	for k = 0, 11 do
		drift(out, (h(k, 70) - 0.5) * 30, City.SAND_Y, 168 + k * 10, 12 + h(k, 71) * 6, 2.4, 10 + h(k, 72) * 6, k)
	end
	-- The solid floors: the way in, two islands to breathe on, the far side.
	for i, q in City.ISLES do
		local v, d = (q.v0 + q.v1) / 2, q.v1 - q.v0
		local w = if i == 1 or i == 4 then 44 else 20
		box(out, "HallFloor", "Block", 0, -1, v, w, 2, d, S, "Sandstone", { solid = true })
		box(out, "HallFloorIn", "Block", 0, 0.03, v, w - 3, 0.1, d - 2, P, "Sandstone")
		box(out, "HallFloorEdge", "Block", 0, -0.3, q.v0 + 0.1, w + 0.3, 1.2, 0.5, G, "Metal")
		box(out, "HallFloorEdge", "Block", 0, -0.3, q.v1 - 0.1, w + 0.3, 1.2, 0.5, G, "Metal")
		box(out, "HallPier", "Block", 0, -12, v, w - 4, 20, d - 2, D, "Sandstone", { solid = true })
		if i == 2 or i == 3 then
			for _, sx in { -1, 1 } do
				brazier(out, sx * 8.4, 0, v)
			end
			box(out, "IsleSun", "Cylinder", 0, 0.12, v, 0.1, 4, 4, G, "Metal", { rz = HALF_PI })
			box(out, "IsleSun", "Cylinder", 0, 0.14, v, 0.12, 2, 2, C.sun, "Neon", { rz = HALF_PI })
		end
	end
	-- (A bracket of floor under the hall's carving.)
	box(out, "CarvingShelf", "Block", 15.5, -1, 253.5, 12, 2, 7, S, "Sandstone", { solid = true })
	box(out, "CarvingShelfIn", "Block", 15.5, 0.03, 253.5, 11, 0.1, 5.4, P, "Sandstone")
	-- The roof: beams, and the sand's weight sagging between.
	box(out, "HallRoof", "Block", 0, 35, 222, 48, 3, 148, E, "Sandstone")
	for k = 0, 13 do
		box(out, "HallBeam", "Block", 0, 32.6, 155 + k * 10.3, 44, 2, 2.2, D, "Sandstone")
		box(out, "HallBeamEdge", "Block", 0, 31.5, 155 + k * 10.3, 42, 0.3, 1.2, G, "Metal", { lod = "fine" })
	end
	-- A word of warning by the way in.
	box(out, "WarnSlab", "Block", -16, 2.9, 161, 7, 5, 0.8, INKSTONE, "Sandstone", { ry = -0.4, solid = true, text = "STAND STILL\nAND SINK", tc = C.glow, ts = "none", font = "LuckiestGuy", noFrame = true })
	-- The way on.
	endWall(out, 294, -1, -42, 42, -22, 62, 0, 12, 15)
	doorway(out, 0, 294, -1, 12, 15)
	return out
end
-- One floor stone (y 0 its top).
function City.tilePieces(t: any): Out
	local out: Out = {}
	box(out, "Tile", "Block", 0, -0.5, 0, t.w, 1, t.d, if t.row % 2 == 0 then S else P, "Sandstone", { solid = true })
	box(out, "TileUnder", "Block", 0, -1.4, 0, t.w - 1.2, 0.9, t.d - 1.2, D, "Sandstone")
	local c = if t.hold > 1.2 then T elseif t.hold > 1 then G else "#c8503a"
	for _, sx in { -1, 1 } do
		box(out, "TileEdge", "Block", sx * (t.w / 2 - 0.6), 0.02, 0, 0.3, 0.08, t.d - 1, c, "SmoothPlastic")
	end
	for _, sz in { -1, 1 } do
		box(out, "TileEdge", "Block", 0, 0.02, sz * (t.d / 2 - 0.5), t.w - 0.9, 0.08, 0.3, c, "SmoothPlastic")
	end
	box(out, "TileMark", "Block", 0, 0.03, 0, 1.3, 0.08, 1.3, c, "SmoothPlastic", { ry = math.pi / 4 })
	return out
end

-- ---- The Mirror Court ---------------------------------------------------------------------------------------------------

-- The stairs between floors: { from floor, side of the court (u sign) }, up the outer wall.
City.STAIRS = { { 1, 1 }, { 2, -1 }, { 3, 1 } }
function City.courtPieces(): Out
	local out: Out = {}
	local V, H = City.COURT_V, City.FLOOR_H
	local IN, OUT_U = 19, 42 -- the opening's half width, the walls
	for _, sx in { -1, 1 } do
		sideWall(out, sx * OUT_U, -sx, 294, 382, -2, 62, 200 + sx)
	end
	for f = 1, 4 do
		local y = (f - 1) * H
		-- Its floor: four strips round the opening (a whole floor at the bottom), the stairwell left out.
		local down = City.STAIRS[f - 1] -- the stairs that come up through this floor
		if f == 1 then
			box(out, "CourtFloor", "Block", 0, -1, V, 84, 2, 88, S, "Sandstone", { solid = true })
			for k = 0, 5 do
				box(out, "CourtInlay", "Cylinder", 0, 0.02 + k * 0.012, V, 0.06, 36 - k * 5.6, 36 - k * 5.6, if k % 2 == 0 then D else P, "Sandstone", { rz = HALF_PI })
			end
		else
			for _, sz in { -1, 1 } do
				box(out, "GalleryFloor", "Block", 0, y - 0.7, V + sz * (IN + (44 - IN) / 2), 84, 1.4, 44 - IN, S, "Sandstone", { solid = true })
			end
			for _, sx in { -1, 1 } do
				local wide = if down and down[2] == sx then 33.4 - IN else OUT_U - IN
				box(out, "GalleryFloor", "Block", sx * (IN + wide / 2), y - 0.7, V, wide, 1.4, IN * 2, S, "Sandstone", { solid = true })
			end
			-- Its edge round the opening: a gold line, a low balustrade (gaps where the beam crosses).
			for _, s in { -1, 1 } do
				box(out, "GalleryEdge", "Block", 0, y - 0.7, V + s * IN, IN * 2 + 0.6, 1.8, 0.6, G, "Metal")
				box(out, "GalleryEdge", "Block", s * IN, y - 0.7, V, 0.6, 1.8, IN * 2 + 0.6, G, "Metal")
				for _, q in { -1, 1 } do
					box(out, "Balustrade", "Block", q * 11, y + 2.7, V + s * (IN + 0.8), 15, 0.5, 0.9, P, "Sandstone", { solid = true })
					box(out, "Balustrade", "Block", s * (IN + 0.8), y + 2.7, V + q * 11, 0.9, 0.5, 15, P, "Sandstone", { solid = true })
					for k = 0, 5 do
						post(out, "Baluster", q * (4.4 + k * 2.7), y, V + s * (IN + 0.8), 2.5, 0.6, D, "Sandstone", { lod = "fine" })
						post(out, "Baluster", s * (IN + 0.8), y, V + q * (4.4 + k * 2.7), 2.5, 0.6, D, "Sandstone", { lod = "fine" })
					end
				end
			end
		end
		-- Paving on it, light and dark (left out on phones).
		for a = -3, 3 do
			for b = -3, 3 do
				local tu, tv = a * 11.4, b * 11.4
				local well = down and a == down[2] * 3 and math.abs(b) < 2
				if (math.abs(a) >= 2 and math.abs(b) <= 3 or math.abs(b) >= 2) and not well and (a + b) % 2 == 0 then
					box(out, "CourtTile", "Block", tu, y + 0.03, V + tv, 7.6, 0.1, 7.6, P, "Sandstone", { ry = math.pi / 4, lod = "fine" })
				end
			end
		end
		-- Columns at the opening's corners, arches of beam between, lamps in the corners.
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				column(out, sx * (IN + 1), y, V + sz * (IN + 1), H - 1.4, 2.2)
				lamp(out, sx * 37.5, y + 8.4, V + sz * 36.6, y + H - 1.4, 0.9, (f + sx + sz) % 2 == 1)
				box(out, "CourtBeam", "Block", sx * 31, y + H - 2, V + sz * (IN + 1), 22, 1.2, 1.4, D, "Sandstone")
				box(out, "CourtBeam", "Block", sx * (IN + 1), y + H - 2, V + sz * 31, 1.4, 1.2, 22, D, "Sandstone")
			end
		end
		-- Niches along the walls with jars and little statues, a frieze over them.
		frieze(out, 41.7, y + 10.4, V, 86, false, -1, 230 + f)
		frieze(out, -41.7, y + 10.4, V, 86, false, 1, 240 + f)
	end
	-- The stairs, up the outer walls.
	for _, q in City.STAIRS do
		local f, sx = q[1], q[2]
		local y = (f - 1) * H
		local n = 15
		for k = 0, n - 1 do
			box(out, "CourtStep", "Block", sx * 37.6, y + 0.5 + k * (H / n), V - 17.4 + k * 2.35, 8, 1, 2.6, if k % 2 == 0 then S else P, "Sandstone", { solid = true })
			box(out, "StepNose", "Block", sx * 37.6, y + 1.02 + k * (H / n), V - 18.5 + k * 2.35, 8, 0.08, 0.3, G, "Metal", { lod = "fine" })
		end
		-- (A solid slope under them, so feet run up smoothly.)
		span(out, "CourtStairRail", "Block", { sx * 33.4, y + 2.4, V - 18 }, { sx * 33.4, y + H + 2.4, V + 16 }, 0.7, 0.5, G, "Metal")
		for k = 0, 5 do
			post(out, "StairPost", sx * 33.4, y + k * 2.55, V - 17 + k * 6.2, 2.9, 0.4, GD, "Metal", { lod = "fine" })
		end
	end
	-- (Rails round the stairwells on the floors above.)
	for _, q in City.STAIRS do
		local f, sx = q[1] + 1, q[2]
		local y = (f - 1) * H
		box(out, "WellRail", "Block", sx * 33.2, y + 2.7, V - 3, 0.6, 0.4, 32, P, "Sandstone", { solid = true })
		box(out, "WellRail", "Block", sx * 37.6, y + 2.7, V - 19.2, 8.4, 0.4, 0.6, P, "Sandstone", { solid = true })
		for k = 0, 6 do
			post(out, "Baluster", sx * 33.2, y, V - 18 + k * 5, 2.6, 0.5, D, "Sandstone", { lod = "fine" })
		end
	end
	-- The roof, with the round eye the sun comes in by.
	for _, sz in { -1, 1 } do
		box(out, "CourtRoof", "Block", 0, 62, V + sz * 41, 88, 3, 12, E, "Sandstone")
	end
	box(out, "CourtRoof", "Block", 0, 62, V, 88, 3, 72, E, "Sandstone")
	do
		local u, _, v = City.node(4, -1, -1)
		box(out, "RoofEye", "Cylinder", u, 60.4, v, 0.6, 7, 7, G, "Metal", { rz = HALF_PI })
		box(out, "RoofEyeLight", "Cylinder", u, 60, v, 0.4, 5, 5, "#fff4d0", "Neon", { rz = HALF_PI, light = { range = 26, brightness = 1.8, colour = "#fff0c0" } })
	end
	-- The floors' eyes: a ringed lens that takes the beam down to the next.
	for f = 2, 4 do
		local fl = City.FLOORS[f]
		local u, y, v = City.node(f, fl.eye[1], fl.eye[2])
		post(out, "LensStand", u, y - 4.2, v, 2.4, 1.6, D, "Sandstone", { solid = true })
		box(out, "LensFoot", "Cylinder", u, y - 4, v, 0.5, 4.4, 4.4, G, "Metal", { rz = HALF_PI })
		box(out, "Lens", "Ball", u, y, v, 3, 3, 3, "#ffe9b8", "Glass", { t = 0.35 })
		for k = 0, 2 do
			box(out, "LensRing", "Cylinder", u, y, v, 0.25, 3.7 - k * 0.1, 3.7 - k * 0.1, G, "Metal", { ry = k * math.pi / 3, t = 0.15 })
		end
		-- (Its hole in the floor, and the ring it comes out of below.)
		box(out, "LensHole", "Cylinder", u, y - 5.7, v, 0.4, 3.6, 3.6, "#ffdf9c", "Neon", { rz = HALF_PI })
		box(out, "LensHoleRing", "Cylinder", u, y - 5.62, v, 0.36, 4.6, 4.6, G, "Metal", { rz = HALF_PI })
	end
	-- What blocks the beam on the ground floor: the sun's statue in the court, a fallen column.
	box(out, "StatueBase", "Cylinder", 0, 0.9, V, 1.8, 11, 11, D, "Sandstone", { rz = HALF_PI, solid = true })
	box(out, "StatueBase", "Cylinder", 0, 2.2, V, 1.2, 8.6, 8.6, P, "Sandstone", { rz = HALF_PI, solid = true })
	box(out, "StatueRobe", "Block", 0, 6, V, 4.4, 7, 3.4, S, "Sandstone", { solid = true })
	box(out, "StatueSkirt", "Block", 0, 4, V, 5.4, 3, 4.4, P, "Sandstone")
	box(out, "StatueBelt", "Block", 0, 7.4, V, 4.7, 0.7, 3.7, G, "Metal")
	box(out, "StatueChest", "Block", 0, 10.4, V, 5.4, 3.4, 3.2, S, "Sandstone")
	box(out, "StatueCollar", "Block", 0, 11.9, V - 0.1, 4.8, 0.9, 3.5, T, "SmoothPlastic")
	for _, sx in { -1, 1 } do
		span(out, "StatueArm", "Block", { sx * 3, 11.4, V }, { sx * 4.6, 16.6, V }, 1.2, 1.2, P, "Sandstone")
		box(out, "StatueCuff", "Block", sx * 4.1, 15, V, 1.6, 0.7, 1.6, G, "Metal", { rz = -sx * 0.3 })
	end
	box(out, "StatueHead", "Block", 0, 13.7, V, 2.4, 2.8, 2.4, P, "Sandstone")
	box(out, "StatueHood", "Block", 0, 13.9, V + 0.5, 3.4, 3.4, 2, T, "SmoothPlastic")
	for _, sx in { -1, 1 } do
		box(out, "StatueEye", "Block", sx * 0.55, 13.9, V - 1.22, 0.5, 0.26, 0.1, C.sun, "Neon")
	end
	box(out, "StatueSun", "Cylinder", 0, 18.4, V, 0.9, 7.4, 7.4, G, "Metal", { ry = HALF_PI })
	box(out, "StatueSunIn", "Cylinder", 0, 18.4, V, 1.1, 5, 5, C.sun, "Neon", { ry = HALF_PI, light = { range = 40, brightness = 1.4, colour = C.sun } })
	for k = 0, 11 do
		local a = k * math.pi / 6
		box(out, "StatueRay", "Block", math.sin(a) * 4.5, 18.4 + math.cos(a) * 4.5, V, 0.6, 1.6, 0.6, G, "Metal", { rz = -a })
	end
	rod(out, "FallenColumn", { 25, 1.8, V + 5 }, { 40, 5.4, V + 3 }, 3.2, P, "Sandstone", { solid = true })
	box(out, "FallenDrum", "Cylinder", 28, 1.6, V + 8.6, 3, 3.2, 3.2, S, "Sandstone", { ry = 0.7, solid = true })
	box(out, "FallenDrum", "Cylinder", 24.6, 1.4, V + 1, 2.4, 3, 3, P, "Sandstone", { ry = 1.9, solid = true })
	box(out, "FallenHead", "Block", 32, 6.2, V + 4.4, 4.6, 3.4, 4.6, D, "Sandstone", { rz = 0.3, ry = 0.3 })
	drift(out, 30, 0.4, V + 5, 14, 5, 10)
	-- The inner gate's wall and eye.
	endWall(out, 382, -1, -42, 42, -2, 62, 0, 12, 15)
	doorway(out, 0, 382, -1, 12, 15)
	do
		local u, y, v = City.node(1, 0, 1)
		post(out, "GateEyeStand", u, 0, v, y - 1.4, 1.6, D, "Sandstone", { solid = true })
		box(out, "GateEyeRing", "Cylinder", u, y, v, 0.8, 4, 4, G, "Metal", { ry = HALF_PI })
		box(out, "GateEye", "Cylinder", u, y, v - 0.1, 0.9, 2.8, 2.8, "#5a4630", "Glass", { ry = HALF_PI, tag = "eye" })
	end
	return out
end
-- The inner gate's two leaves (tag "gate": they sink away once the beam's on its eye).
function City.gateLeaves(v: number): Out
	local out: Out = {}
	for _, sx in { -1, 1 } do
		box(out, "InnerGate", "Block", sx * 3, 7.5, v + 1.4, 6, 15, 1, GD, "Metal", { solid = true, tag = "gate" })
		for k = 0, 3 do
			box(out, "GatePanel", "Block", sx * 3, 2.4 + k * 3.4, v + 0.8, 4.6, 2.7, 0.3, if k % 2 == 0 then G else T, if k % 2 == 0 then "Metal" else "SmoothPlastic", { tag = "gate" })
			box(out, "GateStud", "Block", sx * 3, 2.4 + k * 3.4, v + 0.6, 1.2, 1.2, 0.3, D, "Metal", { tag = "gate", rz = math.pi / 4 })
		end
	end
	return out
end
-- A turning mirror (y 0 its floor; it sends the beam along its own +v): its stand stays, the disc and
-- its yoke turn (tag "turn").
function City.mirrorPieces(): Out
	local out: Out = {}
	box(out, "MirrorFoot", "Cylinder", 0, 0.3, 0, 0.6, 4.6, 4.6, D, "Sandstone", { rz = HALF_PI, solid = true })
	box(out, "MirrorFoot", "Cylinder", 0, 0.8, 0, 0.5, 3.4, 3.4, G, "Metal", { rz = HALF_PI })
	post(out, "MirrorStem", 0, 1, 0, 1, 1.1, GD, "Metal", { solid = true })
	box(out, "MirrorArrow", "Block", 0, 1.12, 1.9, 0.5, 0.14, 1.4, C.sun, "Neon", { tag = "turn" })
	box(out, "MirrorArrow", "Block", 0, 1.12, 2.6, 0.8, 0.14, 0.8, C.sun, "Neon", { ry = math.pi / 4, tag = "turn" })
	box(out, "MirrorYoke", "Block", 0, 2, 0, 4.6, 0.4, 0.7, G, "Metal", { tag = "turn" })
	for _, sx in { -1, 1 } do
		box(out, "MirrorYoke", "Block", sx * 2.2, 3.2, 0, 0.4, 2.6, 0.7, G, "Metal", { tag = "turn" })
		box(out, "MirrorKnob", "Ball", sx * 2.5, 4.2, 0, 0.8, 0.8, 0.8, T, "SmoothPlastic", { tag = "turn" })
	end
	box(out, "MirrorRim", "Cylinder", 0, 4.2, 0, 0.4, 4, 4, G, "Metal", { ry = HALF_PI, tag = "turn" })
	box(out, "MirrorGlass", "Cylinder", 0, 4.2, 0.06, 0.44, 3.4, 3.4, "#fff6dc", "Glass", { ry = HALF_PI, tag = "turn" })
	return out
end

-- ---- The Ring Gallery ----------------------------------------------------------------------------------------------------

City.RING_AT = { u = 0, y = 20, v = 453.4 }
City.RING_R = { 16.4, 11.9, 7.4 } -- outer, middle, inner (each 3.8 wide)
City.RING_PEDESTAL = { { 13, 431 }, { 0, 428 }, { -13, 431 } } -- (outer on your left, coming in)
City.RING_SPOT = at(0, 0.4, 429)
function City.ringsPieces(): Out
	local out: Out = {}
	box(out, "GalleryFloor", "Block", 0, -1, 419, 66, 2, 74, S, "Sandstone", { solid = true })
	for k = 0, 8 do
		for q = -3, 3 do
			box(out, "GalleryTile", "Block", q * 8.6, 0.03, 387 + k * 7.6, 8.2, 0.1, 7.2, if (k + q) % 2 == 0 then P else S, "Sandstone", { lod = "near" })
		end
	end
	-- A strip of gold and teal leading to the rings.
	for k = 0, 9 do
		box(out, "GalleryInlay", "Block", 0, 0.1, 390 + k * 4, 2.2, 0.1, 2.2, if k % 2 == 0 then G else T, if k % 2 == 0 then "Metal" else "SmoothPlastic", { ry = math.pi / 4 })
	end
	for _, sx in { -1, 1 } do
		sideWall(out, sx * 32, -sx, 382, 456, -2, 44, 300 + sx)
		frieze(out, sx * 31.7, 24, 419, 72, false, -sx, 310 + sx)
		for k = 0, 3 do
			local v = 391 + k * 14.5
			column(out, sx * 24, 0, v, 40, 3.2)
			lamp(out, sx * 17, 15 + (k % 2) * 2, v + 6, 41, 1.2, k % 2 == 1)
			if k < 3 then
				-- Between them, old kings of the city, hourglass in hand.
				local u = sx * 28.4
				local vv = v + 7.2
				box(out, "KingBase", "Block", u, 1.4, vv, 4.6, 2.8, 4.6, D, "Sandstone", { solid = true })
				box(out, "KingBand", "Block", u, 2.9, vv, 4.9, 0.4, 4.9, G, "Metal")
				box(out, "KingRobe", "Block", u, 6.6, vv, 3, 7, 3.6, P, "Sandstone", { solid = true })
				box(out, "KingBelt", "Block", u, 8, vv, 3.3, 0.6, 3.9, G, "Metal")
				box(out, "KingChest", "Block", u, 11.2, vv, 2.8, 2.8, 4.4, S, "Sandstone")
				box(out, "KingCollar", "Block", u, 12.4, vv, 3.1, 0.7, 4, T, "SmoothPlastic")
				box(out, "KingHead", "Block", u - sx * 0.2, 14, vv, 2, 2.4, 2, P, "Sandstone")
				box(out, "KingHood", "Block", u + sx * 0.5, 14.3, vv, 1.6, 3.2, 3, GD, "Metal")
				post(out, "KingCrown", u, 15.2, vv, 2, 1.8, G, "Metal")
				for _, q in { -1, 1 } do
					box(out, "KingEye", "Block", u - sx * 1.22, 14.2, vv + q * 0.45, 0.1, 0.24, 0.42, C.sun, "Neon")
					span(out, "KingArm", "Block", { u, 11.8, vv + q * 2.4 }, { u - sx * 2.6, 9.8, vv + q * 0.8 }, 1, 1, S, "Sandstone")
				end
				for _, sy in { -1, 1 } do
					box(out, "KingGlass", "Ball", u - sx * 2.9, 10 + sy * 0.6, vv, 1.2, 1.2, 1.2, C.glow, "Neon")
					box(out, "KingGlassPlate", "Cylinder", u - sx * 2.9, 10 + sy * 1.3, vv, 0.2, 1.5, 1.5, G, "Metal", { rz = HALF_PI })
				end
			end
		end
	end
	-- The great wall of the rings: their bed, a pointer over the top, a sun in the middle.
	local R = City.RING_AT
	box(out, "RingWall", "Block", 0, 21, 456.4, 66, 46, 3, D, "Sandstone", { solid = true, tag = "ringwall" })
	box(out, "RingBed", "Cylinder", 0, R.y, 454.6, 0.8, 38, 38, E, "Sandstone", { ry = HALF_PI })
	for k = 0, 23 do
		local a = k * math.pi / 12
		box(out, "RingTick", "Block", math.sin(a) * 19.8, R.y + math.cos(a) * 19.8, 454.4, 0.7, 1.5, 0.7, if k % 3 == 0 then G else P, if k % 3 == 0 then "Metal" else "Sandstone", { rz = -a })
	end
	box(out, "RingPointer", "Wedge", 0.9, R.y + 20.4, 453.2, 1, 3, 1.8, C.sun, "Neon", { rx = math.pi, ry = HALF_PI })
	box(out, "RingPointer", "Wedge", -0.9, R.y + 20.4, 453.2, 1, 3, 1.8, C.sun, "Neon", { rx = math.pi, ry = -HALF_PI })
	-- Behind the door in their middle: a passage, lit from its far end.
	for k = 0, 3 do
		box(out, "RingPassage", "Cylinder", 0, R.y, 454.25 - k * 0.06, 0.2, 10.4 - k * 2.2, 10.4 - k * 2.2, ({ "#2a1b10", "#4a3018", "#8a5828", "#ffc46a" })[k + 1], if k == 3 then "Neon" else "SmoothPlastic", { ry = HALF_PI })
	end
	-- The words, a plaque either side of them.
	for k, words in { "WHAT THE\nCITY CARVED", "THE RINGS\nREMEMBER" } do
		-- (+u is on your left, coming in.)
		local u = if k == 1 then 25.8 else -25.8
		box(out, "RingWordsEdge", "Block", u, 14, 454.7, 11.4, 6.4, 0.5, G, "Metal")
		box(out, "RingWords", "Block", u, 14, 454.5, 10.8, 5.8, 0.6, INKSTONE, "Sandstone", { text = words, tc = "#ffe2a0", ts = "none", font = "LuckiestGuy", noFrame = true })
	end
	for _, sx in { -1, 1 } do
		brazier(out, sx * 20, 0, 447)
	end
	-- The turning stones, one a ring.
	for k, q in City.RING_PEDESTAL do
		box(out, "TurnBase", "Block", q[1], 1.4, q[2], 3.4, 2.8, 3.4, D, "Sandstone", { solid = true })
		box(out, "TurnBand", "Block", q[1], 2.9, q[2], 3.7, 0.4, 3.7, G, "Metal")
		box(out, "TurnWheel", "Cylinder", q[1], 3.5, q[2], 0.6, 3.2, 3.2, GD, "Metal", { rz = HALF_PI })
		box(out, "TurnGem", "Ball", q[1], 4, q[2], 1.2, 1.2, 1.2, ({ C.sun, T, "#c8503a" })[k], "Neon")
		box(out, "TurnWord", "Block", q[1], 1.5, q[2] - 1.75, 3.2, 1.5, 0.1, INKSTONE, "Sandstone", { text = ({ "OUTER", "MIDDLE", "INNER" })[k], tc = "#ffe2a0", ts = "none", font = "LuckiestGuy", noFrame = true })
		for s = 0, 3 do
			local a = s * HALF_PI
			box(out, "TurnHandle", "Block", q[1] + math.sin(a) * 1.7, 3.7, q[2] + math.cos(a) * 1.7, 0.5, 0.9, 0.5, G, "Metal", { lod = "fine" })
		end
	end
	-- The roof.
	box(out, "RingRoof", "Block", 0, 45, 419, 70, 3, 80, E, "Sandstone")
	for k = 0, 6 do
		box(out, "RingBeam", "Block", 0, 42.4, 388 + k * 10.4, 64, 2.2, 2.4, D, "Sandstone")
	end
	return out
end
-- Ring k's pieces round its own middle (its signs outward from it, front toward -v); it's turned
-- about v. Sign 1 is at the top when it's at rest.
function City.ringPieces(k: number): Out
	local out: Out = {}
	local R = City.RING_R[k]
	local c, c2 = ({ S, P, S })[k], ({ D, S, D })[k]
	local n = 24
	for q = 0, n - 1 do
		local a = (q + 0.5) * math.pi * 2 / n
		box(out, "RingStone", "Block", math.sin(a) * R, math.cos(a) * R, 0, 2 * (R + 2) * math.tan(math.pi / n) + 0.02, 4, 1.4, if q % 2 == 0 then c else c2, "Sandstone", { rz = -a })
	end
	for q = 0, 31 do
		local a, b = q * math.pi / 16, (q + 1) * math.pi / 16
		for _, e in { -1.95, 1.95 } do
			local r = R + e
			span(out, "RingEdge", "Block", { math.sin(a) * r, math.cos(a) * r, -0.7 }, { math.sin(b) * r, math.cos(b) * r, -0.7 }, 0.3, 0.3, G, "Metal", { lod = "near" })
		end
	end
	for q = 0, 7 do
		local a = q * math.pi / 4
		box(out, "RingMedal", "Cylinder", math.sin(a) * R, math.cos(a) * R, -0.75, 0.3, 3.5, 3.5, ENAMEL, "SmoothPlastic", { ry = HALF_PI })
		box(out, "RingSign", "Block", math.sin(a) * R, math.cos(a) * R, -0.95, 2.5, 2.5, 0.05, ENAMEL, "SmoothPlastic", { t = 1, rz = -a, text = City.SIGNS[q + 1], tc = "#ffffff", ts = "none", noFrame = true })
	end
	return out
end
-- The door in the rings' middle (tag "gate"), and the passage behind it down to the vault's floor.
-- It rolls away once they're right; you step through (client/SandglassCity).
function City.ringDoor(): Out
	local out: Out = {}
	local y = City.RING_AT.y
	box(out, "RingDoor", "Cylinder", 0, y, 0, 1.3, 10.4, 10.4, GD, "Metal", { ry = HALF_PI, tag = "gate" })
	box(out, "RingDoorIn", "Cylinder", 0, y, -0.4, 1, 8, 8, G, "Metal", { ry = HALF_PI, tag = "gate" })
	box(out, "RingDoorEye", "Cylinder", 0, y, -0.8, 0.6, 3.4, 3.4, C.sun, "Neon", { ry = HALF_PI, tag = "gate", light = { range = 30, brightness = 1.6, colour = C.sun } })
	for k = 0, 7 do
		local a = k * math.pi / 4
		box(out, "RingDoorRay", "Block", math.sin(a) * 2.9, y + math.cos(a) * 2.9, -0.95, 0.5, 1.5, 0.3, GD, "Metal", { rz = -a, tag = "gate" })
	end
	return out
end
-- The stair that slides out of the wall once the rings are right (tag "stair"), up to their middle.
function City.ringStair(): Out
	local out: Out = {}
	for k = 0, 11 do
		local y = (k + 1) * 1.24
		box(out, "RingStep", "Block", 0, y / 2, 434.6 + k * 1.5, 11 - k * 0.12, y, 1.52, if k % 2 == 0 then S else P, "Sandstone", { solid = true, tag = "stair" })
		box(out, "RingStepNose", "Block", 0, y + 0.02, 434 + k * 1.5, 11 - k * 0.12, 0.1, 0.3, G, "Metal", { tag = "stair" })
	end
	box(out, "RingLanding", "Block", 0, 14.6, 453.2, 9.6, 0.6, 2.4, S, "Sandstone", { solid = true, tag = "stair" })
	return out
end
-- Where you step through: at the top of it.
City.RING_WAY = at(0, 15.2, 451)

-- ---- The Hourglass Vault ---------------------------------------------------------------------------------------------------

City.CAR = at(0, 2.6, 497, math.pi)
City.HOURGLASS = { u = 0, y = 21, v = 524 }
function City.vaultPieces(): Out
	local out: Out = {}
	box(out, "VaultFloor", "Block", 0, -1, 498, 84, 2, 88, "#4a3524", "Slate", { solid = true })
	for k = 0, 6 do
		box(out, "VaultRing", "Cylinder", 0, 0.02 + k * 0.012, 497, 0.06, 74 - k * 8, 74 - k * 8, if k % 2 == 0 then D else "#5f4630", if k % 2 == 0 then "Sandstone" else "Slate", { rz = HALF_PI })
	end
	for _, sx in { -1, 1 } do
		if sx == 1 then
			-- (Its side door: the way out.)
			sideWall(out, 40, -1, 456, 515, -2, 56, 401)
			sideWall(out, 40, -1, 529, 540, -2, 56, 402)
			box(out, "SideDoorOver", "Block", 41.5, 36, 522, 3, 42, 14, S, "Sandstone", { solid = true })
			for _, sz in { -1, 1 } do
				box(out, "SideDoorPost", "Block", 39.6, 7.5, 522 + sz * 7.6, 2, 15, 1.6, P, "Sandstone", { solid = true })
			end
			box(out, "SideDoorLintel", "Block", 39.4, 15.9, 522, 2.4, 2, 17.6, D, "Sandstone")
			box(out, "SideDoorSun", "Cylinder", 38, 16, 522, 0.5, 2.6, 2.6, C.sun, "Neon")
		else
			sideWall(out, -40, 1, 456, 540, -2, 56, 403)
		end
		frieze(out, sx * 39.7, 30, 498, 82, false, -sx, 410 + sx)
		for k = 0, 3 do
			if not (sx == 1 and k == 3) then
				column(out, sx * 33, 0, 466 + k * 19, 44, 3.8)
				lamp(out, sx * 25, 17, 474 + k * 19, 53, 1.5, (k + sx) % 2 == 0)
			end
		end
	end
	endWall(out, 456, 1, -42, 42, -2, 58)
	endWall(out, 540, -1, -42, 42, -2, 58)
	frieze(out, 0, 30, 539.6, 78, true, -1, 420)
	doorway(out, 0, 456, 1, 10, 13)
	box(out, "VaultWayGlow", "Block", 0, 6.5, 456.2, 9.6, 12.6, 0.3, "#5a3a20", "Slate")
	box(out, "VaultRoof", "Block", 0, 57, 498, 88, 3, 90, E, "Sandstone")
	for k = 0, 7 do
		box(out, "VaultBeam", "Block", 0, 54.4, 462 + k * 10.4, 80, 2.4, 2.6, D, "Sandstone")
		box(out, "VaultBeamGold", "Block", 0, 53.1, 462 + k * 10.4, 78, 0.3, 1.4, G, "Metal", { lod = "fine" })
	end
	-- The plinth the car stands on.
	box(out, "Plinth", "Cylinder", 0, 0.6, 497, 1.2, 25, 25, D, "Sandstone", { rz = HALF_PI, solid = true })
	box(out, "Plinth", "Cylinder", 0, 1.5, 497, 1, 22, 22, P, "Sandstone", { rz = HALF_PI, solid = true })
	box(out, "PlinthBand", "Cylinder", 0, 1.2, 497, 0.4, 22.6, 22.6, C.sun, "Neon", { rz = HALF_PI })
	box(out, "PlinthTop", "Cylinder", 0, 2.1, 497, 0.4, 19, 19, "#3b2a1c", "Metal", { rz = HALF_PI, solid = true })
	for k = 0, 15 do
		local a = k * math.pi / 8
		box(out, "PlinthRay", "Block", math.sin(a) * 9.9, 2.06, 497 + math.cos(a) * 9.9, 0.7, 0.2, 1.8, G, "Metal", { ry = a })
	end
	-- Treasure in heaps: coins, cups, chests, crowns, sun-glass.
	for k, q in { { -24, 482, 1.2 }, { 24, 480, 1 }, { -27, 512, 1.4 }, { 23, 509, 0.9 }, { -14, 531, 1 }, { 15, 532, 1.1 }, { -30, 466, 0.8 }, { 30, 466, 0.9 } } do
		local u, v, s = q[1], q[2], q[3]
		-- (Each heap a dark core under a skin of coins, every one lying as the heap slopes there.)
		for m, e in { { u, 0.6, v, 5.5 * s, 2.8 * s, 4.8 * s, 30 }, { u + 3 * s, 0.4, v + 3 * s, 4 * s, 2 * s, 3.5 * s, 16 } } do
			box(out, "GoldHeap", "Egg", e[1], e[2], e[3], e[4] * 2, e[5] * 2, e[6] * 2, "#a8761f", "Sand")
			for c = 1, e[7] do
				local a, r = c * 2.39996 + k + m, math.sqrt((c - 0.5) / e[7]) * 0.94
				local x, z = math.sin(a) * r, math.cos(a) * r
				local top = math.sqrt(1 - r * r)
				-- (The slope's way out: the egg's own normal there, a little ruffled.)
				local nx, ny, nz = x / e[4] + (h(k, c) - 0.5) * 0.12, top / e[5], z / e[6] + (h(k, c + 60) - 0.5) * 0.12
				local l = math.sqrt(nx * nx + ny * ny + nz * nz)
				nx, ny, nz = nx / l, ny / l, nz / l
				local fl = math.sqrt(ny * ny + nx * nx)
				local ax, ay = -ny / fl, nx / fl
				local coin = box(out, "Coin", "Cylinder", e[1] + x * e[4], e[2] + top * e[5] + 0.05, e[3] + z * e[6], 0.2, 1.7 + h(k, c + 90) * 0.4, 1.7 + h(k, c + 90) * 0.4, ({ "#ffd45a", "#f0b93a", "#ffe28a" })[c % 3 + 1], "Metal", { lod = if c % 2 == 0 then "fine" else nil })
				Kit.orient(coin, { nx, ny, nz }, { ax, ay, 0 }, { ny * 0 - nz * ay, nz * ax - nx * 0, nx * ay - ny * ax })
			end
		end
		-- (Stacks and strays about its foot.)
		for c = 0, 6 do
			local a = h(k, c + 140) * 6.28
			local r = (6 + h(k, c + 150) * 1.6) * s
			for q = 0, if c % 3 == 0 then 3 else 0 do
				box(out, "Coin", "Cylinder", u + math.sin(a) * r + q * 0.05, 0.16 + q * 0.2, v + math.cos(a) * r, 0.19, 1.6, 1.6, if q % 2 == 0 then "#ffd45a" else "#f0b93a", "Metal", { rz = HALF_PI, lod = "fine" })
			end
		end
		post(out, "Cup", u - 2 * s, 2.7 * s, v - 1 * s, 1.1, 0.4, G, "Metal", { lod = "fine" })
		box(out, "CupBowl", "Ball", u - 2 * s, 2.7 * s + 1.5, v - 1 * s, 1.5, 1.5, 1.5, G, "Metal", { lod = "fine" })
		box(out, "Gem", "Block", u + 1 * s, 3 * s, v, 0.9, 0.9, 0.9, ({ T, "#c8503a", "#b79bff" })[k % 3 + 1], "Neon", { ry = 0.6, rz = 0.7 })
		if k % 2 == 1 then
			local cu, cv = u + 4.6 * s, v - 3.4 * s
			box(out, "Chest", "Block", cu, 1, cv, 3.6, 2, 2.4, "#6b4226", "WoodPlanks", { ry = k, solid = true })
			box(out, "ChestGold", "Egg", cu, 2.1, cv, 3, 1.2, 1.9, "#ffd45a", "Metal", { ry = k })
			box(out, "ChestBand", "Block", cu, 1, cv, 3.8, 0.5, 2.6, G, "Metal", { ry = k })
		end
	end
	-- The hourglass's frame, up on its dais (the glass itself turns: City.glassPieces).
	local H = City.HOURGLASS
	box(out, "GlassDais", "Block", 0, 0.8, H.v, 26, 1.6, 15, D, "Sandstone", { solid = true })
	box(out, "GlassDais", "Block", 0, 2, H.v + 0.6, 22, 1, 12.6, P, "Sandstone", { solid = true })
	for _, sx in { -1, 1 } do
		box(out, "GlassTower", "Block", sx * 11.6, 12.5, H.v, 3.4, 22, 5, S, "Sandstone", { solid = true })
		box(out, "GlassTowerBand", "Block", sx * 11.6, 8, H.v, 3.8, 0.7, 5.4, G, "Metal")
		box(out, "GlassTowerBand", "Block", sx * 11.6, 16, H.v, 3.8, 0.7, 5.4, T, "SmoothPlastic")
		box(out, "GlassBearing", "Cylinder", sx * 10.2, H.y, H.v, 2.4, 5, 5, G, "Metal")
		box(out, "GlassBearingCap", "Cylinder", sx * 13.6, H.y, H.v, 0.8, 3.6, 3.6, GD, "Metal")
		box(out, "GlassTowerCap", "Block", sx * 11.6, 24, H.v, 4.6, 1.2, 6.2, D, "Sandstone")
		brazier(out, sx * 9, 2.4, H.v - 5)
	end
	return out
end
-- The great hourglass round its middle (0, 0, 0), standing up: plates, rods, the two bulbs. The sand
-- in them is apart (tags "upper", "lower"), so it can run.
function City.glassPieces(): Out
	local out: Out = {}
	for _, sy in { -1, 1 } do
		box(out, "GlassPlate", "Cylinder", 0, sy * 16, 0, 1.4, 15, 15, G, "Metal", { rz = HALF_PI })
		box(out, "GlassPlate", "Cylinder", 0, sy * 15, 0, 0.8, 12.6, 12.6, GD, "Metal", { rz = HALF_PI })
		box(out, "GlassBulb", "Ball", 0, sy * 7.8, 0, 13, 13, 13, "#ffe7bd", "Glass", { t = 0.62 })
		post(out, "GlassNeck", 0, if sy == 1 then 0 else -2.4, 0, 2.4, 2.6, "#ffe7bd", "Glass", { t = 0.5 })
		for k = 0, 7 do
			local a = k * math.pi / 4
			box(out, "GlassStud", "Ball", math.sin(a) * 6.9, sy * 16.8, math.cos(a) * 6.9, 0.9, 0.9, 0.9, T, "SmoothPlastic", { lod = "fine" })
		end
	end
	box(out, "GlassCollar", "Cylinder", 0, 0, 0, 1.2, 4, 4, G, "Metal", { rz = HALF_PI })
	for _, sx in { -1, 1 } do
		box(out, "GlassAxle", "Cylinder", sx * 6, 0, 0, 8.4, 1.8, 1.8, GD, "Metal")
	end
	for k = 0, 3 do
		local a = math.pi / 4 + k * HALF_PI
		post(out, "GlassRod", math.sin(a) * 6.6, -15.6, math.cos(a) * 6.6, 31.2, 0.8, G, "Metal")
	end
	box(out, "GlassSand", "Egg", 0, -9.8, 0, 11.4, 8.4, 11.4, SAND, "Sand", { tag = "lower" })
	return out
end

-- ---- The way out ---------------------------------------------------------------------------------------------------------

function City.runPieces(): Out
	local out: Out = {}
	local W = City.WAY_W
	local function gapAt(s: number): boolean
		for _, g in City.GAPS do
			if s > g.s and s < g.s + g.len then
				return true
			end
		end
		return false
	end
	-- Floor, walls and roof along each leg, the floor in slabs with the gaps left out.
	for i = 1, #City.PATH - 1 do
		local a, b = City.PATH[i], City.PATH[i + 1]
		local du, dy, dv = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local flat = math.sqrt(du * du + dv * dv)
		local len = math.sqrt(flat * flat + dy * dy)
		local eu, ev = du / flat, dv / flat
		local s0 = City.AT_S[i]
		-- (The slab's stretches between gaps.)
		local cuts = { 0 }
		for _, g in City.GAPS do
			if g.s > s0 and g.s + g.len < s0 + len then
				table.insert(cuts, g.s - s0)
				table.insert(cuts, g.s + g.len - s0)
			end
		end
		table.insert(cuts, len)
		local function pt(t: number, up: number): { number }
			return { a[1] + du * t / len, a[2] + dy * t / len + up, a[3] + dv * t / len }
		end
		-- (Stretched half a width past each corner, so turns have a floor.)
		local ext = W / 2
		for q = 1, #cuts, 2 do
			local t0 = if cuts[q] == 0 then -ext else cuts[q]
			local t1 = if cuts[q + 1] == len then len + ext else cuts[q + 1]
			if dy ~= 0 then
				t0, t1 = math.max(t0, 0), math.min(t1, len)
			end
			span(out, "RunFloor", "Block", pt(t0, -1), pt(t1, -1), W, 2, S, "Sandstone", { solid = true })
			span(out, "RunFloorIn", "Block", pt(t0 + 0.4, 0.02), pt(t1 - 0.4, 0.02), W - 5, 0.12, P, "Sandstone")
			for _, e in { t0, t1 } do
				if e > 0.5 and e < len - 0.5 then
					local p = pt(e, -0.5)
					local lip = box(out, "RunLip", "Block", p[1], p[2], p[3], W, 1.4, 0.5, "#c8503a", "SmoothPlastic")
					lip.ry = math.atan2(eu, ev)
				end
			end
		end
		-- (Walls down round each gap, so there's only sand to see in it.)
		for q = 2, #cuts - 1, 2 do
			local g0, g1 = cuts[q] - 1.2, cuts[q + 1] + 1.2
			for _, side in { -1, 1 } do
				local ou, ov = ev * side * (W / 2 + 0.6), -eu * side * (W / 2 + 0.6)
				local p0, p1 = pt(g0, -9.6), pt(g1, -9.6)
				span(out, "GapWall", "Block", { p0[1] + ou, p0[2], p0[3] + ov }, { p1[1] + ou, p1[2], p1[3] + ov }, 1.4, 17, "#8a6238", "Sandstone")
			end
			for _, e in { g0, g1 } do
				local p = pt(e, -9.6)
				box(out, "GapEnd", "Block", p[1], p[2], p[3], W + 2, 15, 1, D, "Sandstone").ry = math.atan2(eu, ev)
			end
			local p = pt((g0 + g1) / 2, -15.8)
			drift(out, p[1], p[2], p[3], W, 3, g1 - g0, q)
		end
		-- (A corner's walls stop short, so the next leg opens off it.)
		local before = City.PATH[i - 1]
		local after = City.PATH[i + 2]
		local function turns(p: any, q: any, r: any): number
			if not p or not r then
				return 0
			end
			local x1, z1, x2, z2 = q[1] - p[1], q[3] - p[3], r[1] - q[1], r[3] - q[3]
			local cr = x1 * z2 - z1 * x2
			return if math.abs(cr) < 1 then 0 else -math.sign(cr)
		end
		local tb, ta = turns(before, a, b), turns(a, b, after)
		for _, side in { -1, 1 } do
			-- (side +1: to the right of the way, (ev, -eu).)
			local ou, ov = ev * side * (W / 2 + 1), -eu * side * (W / 2 + 1)
			-- A corner turning toward this side is open here; away from it, the wall runs on round.
			local t0 = if tb == 0 then 0 elseif tb == side then W / 2 else -W / 2 - 2
			local t1 = if i == #City.PATH - 1 then len + W / 2 elseif ta == 0 then len elseif ta == side then len - W / 2 else len + W / 2 + 2
			local p0, p1 = pt(t0, 7), pt(t1, 7)
			span(out, "RunWall", "Block", { p0[1] + ou, p0[2], p0[3] + ov }, { p1[1] + ou, p1[2], p1[3] + ov }, 2, 18, if i % 2 == 0 then S else "#cfa06a", "Sandstone", { solid = true })
			local q0, q1 = pt(t0, 1), pt(t1, 1)
			span(out, "RunWallFoot", "Block", { q0[1] + ou * 0.86, q0[2], q0[3] + ov * 0.86 }, { q1[1] + ou * 0.86, q1[2], q1[3] + ov * 0.86 }, 0.6, 1.8, E, "Sandstone")
			local r0, r1 = pt(t0, 10), pt(t1, 10)
			span(out, "RunBand", "Block", { r0[1] + ou * 0.88, r0[2], r0[3] + ov * 0.88 }, { r1[1] + ou * 0.88, r1[2], r1[3] + ov * 0.88 }, 0.4, 0.8, G, "Metal")
		end
		local last = i == #City.PATH - 1
		local p0, p1 = pt(if tb ~= 0 then -W / 2 else 0, 16.6), pt(if ta ~= 0 or last then len + W / 2 else len, 16.6)
		span(out, "RunRoof", "Block", p0, p1, W + 4, 2, E, "Sandstone")
		-- The pit under it.
		span(out, "RunPit", "Block", pt(0, -17), pt(len, -17), W, 1.4, SAND, "Sand", { solid = true })
		-- Ribs every so often, a torch on them, stones and sand along the edges, arrows on the floor.
		local n = math.floor(len / 17)
		for k = 0, n do
			local t = 6 + k * 17
			if t < len - 6 then
				local yaw = math.atan2(eu, ev)
				for _, side in { -1, 1 } do
					local p = pt(t, 7.4)
					box(out, "RunRib", "Block", p[1] + ev * side * 6.4, p[2], p[3] - eu * side * 6.4, 1.4, 16.4, 2, D, "Sandstone", { ry = yaw })
				end
				if t + 8.5 < len - 6 then
					-- Between the ribs: a carved panel either side, a jar or a fallen block under some.
					for _, side in { -1, 1 } do
						local c = pt(t + 8.5, 5.2)
						local cu, cv = c[1] + ev * side * 6.9, c[3] - eu * side * 6.9
						box(out, "RunPanel", "Block", cu, c[2], cv, 0.4, 6, 9, D, "Sandstone", { ry = yaw })
						box(out, "RunPanelIn", "Block", cu - ev * side * 0.12, c[2], cv + eu * side * 0.12, 0.4, 5, 8, P, "Sandstone", { ry = yaw })
						local kind = (k * 3 + i + side) % 3
						for q = -1, 1 do
							-- (Three signs along it: an hourglass, a sun, a drop, in turn.)
							local g = (q + kind) % 3
							local gu, gv = cu - ev * side * 0.36 + eu * q * 2.4, cv + eu * side * 0.36 + ev * q * 2.4
							local col = if g == 1 then T else G
							local mat = if g == 1 then "SmoothPlastic" else "Metal"
							if g == 0 then
								box(out, "RunSign", "Block", gu, c[2] + 1.2, gv, 0.16, 0.3, 1.6, col, mat, { ry = yaw, lod = "fine" })
								box(out, "RunSign", "Block", gu, c[2] - 1.2, gv, 0.16, 0.3, 1.6, col, mat, { ry = yaw, lod = "fine" })
								box(out, "RunSign", "Block", gu, c[2], gv, 0.16, 1.5, 0.4, col, mat, { ry = yaw, lod = "fine" })
							else
								box(out, "RunSign", "Block", gu, c[2], gv, 0.16, 1.3, 1.3, col, mat, { ry = yaw, rx = math.pi / 4, lod = "fine" })
								box(out, "RunSign", "Block", gu, c[2] + (if g == 1 then 0.9 else 0), gv, 0.17, (if g == 1 then 0.8 else 1.3), (if g == 1 then 0.4 else 1.3), col, mat, { ry = yaw, lod = "fine" })
							end
						end
					end
				end
				local p = pt(t, 14.8)
				box(out, "RunRibTop", "Block", p[1], p[2], p[3], W, 1.8, 2, D, "Sandstone", { ry = yaw })
				local side = if (k + i) % 2 == 0 then 1 else -1
				local q = pt(t, 6.6)
				local lit = (k + i) % 2 == 0
				box(out, "RunTorch", "Block", q[1] + ev * side * 5.4, q[2], q[3] - eu * side * 5.4, 0.7, 2, 0.7, GD, "Metal", { ry = yaw })
				box(out, "RunFlame", "Block", q[1] + ev * side * 5.4, q[2] + 1.4, q[3] - eu * side * 5.4, 0.6, 0.9, 0.6, C.sun, "Neon", if lit then { ry = yaw, fire = true, light = { range = 30, brightness = 1.6, colour = C.sun } } else { ry = yaw })
				if not gapAt(s0 + t + 8) and not gapAt(s0 + t + 5) and not gapAt(s0 + t + 11) then
					local r = pt(t + 8, 0.12)
					local tilt = -math.atan2(dy, flat)
					for _, sd in { -1, 1 } do
						local m = box(out, "RunArrow", "Block", r[1] + ev * sd * 0.9, r[2], r[3] - eu * sd * 0.9, 0.7, 0.1, 2.8, C.sun, "Neon", { ry = yaw - sd * 0.75 })
						m.rx = tilt
					end
					local e = pt(t + 9, 0.2)
					drift(out, e[1] + ev * -side * 6.2, e[2] - 0.3, e[3] - eu * -side * 6.2, 5, 2.6, 6, k)
				end
			end
		end
	end
	-- The end: daylight at the top of the last steps.
	local e = City.PATH[#City.PATH]
	box(out, "RunEnd", "Block", e[1], e[2] + 7, e[3] + W / 2 + 1, W + 4, 18, 2, S, "Sandstone", { solid = true })
	box(out, "RunDaylight", "Block", e[1], e[2] + 6.5, e[3] + W / 2 - 0.2, 9, 13, 0.3, "#fff6dc", "Neon", { light = { range = 50, brightness = 2.4, colour = "#fff0cf" } })
	for _, sx in { -1, 1 } do
		box(out, "RunEndPost", "Block", e[1] + sx * 5.4, e[2] + 6.8, e[3] + W / 2 - 0.4, 1.8, 14, 1.4, P, "Sandstone")
	end
	box(out, "RunEndLintel", "Block", e[1], e[2] + 14, e[3] + W / 2 - 0.4, 13, 1.6, 1.8, D, "Sandstone")
	return out
end

-- Everything still in a room, by its id.
-- (Pale stone and gold burn out under lamps this many: every light turned well down, Studio
-- 2026-12-26.)
City.LIGHT = 0.32
-- (The street is dark wood, cloth and doors under the open cavern, not pale stone: twice as bright.)
City.STREET_LIGHT = 0.55
local function dimmed(make: () -> Out, k: number?): () -> Out
	return function()
		local out = make()
		for _, p in out do
			if p.light then
				p.light = { range = p.light.range, brightness = p.light.brightness * (k or City.LIGHT), colour = p.light.colour }
			end
		end
		return out
	end
end
City.ringDoor = dimmed(City.ringDoor)
City.PIECES = { street = dimmed(City.streetPieces, City.STREET_LIGHT), hall = dimmed(City.hallPieces, 0.42), court = dimmed(City.courtPieces), rings = dimmed(City.ringsPieces), vault = dimmed(City.vaultPieces), run = dimmed(City.runPieces) }

return City
