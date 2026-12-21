--!strict
-- Shipwreck Cove: the secret on the lake's east shore (Kegan, 2026-12-18: "secrets and exploration
-- is the focus", every secret long, multi-stage and worth getting). A crescent of sand under a sheer
-- cliff (shared/Landscape.coveCut), the wreck of the Saltwind broken in two on it, and a waterfall
-- spilling over the cliff with a sea cave hidden behind it. Seen across the water from the lake's
-- bridge; the Warp menu's rumours hint at lights in an old wreck.
--
--   1. The Rigging: climb the bow half's foremast, cross the storm-tangled spars to the mainmast
--      and up to the crow's nest, where young Tam hid Captain Hale's Brass Key.
--   2. The Flooded Hold: from the bow's broken end, down across the wreckage into the stern half's
--      flooded hold and through it, floating barrels and rotten hatch covers that sink, to the
--      first Saltwind Doubloon at its aft end. A rope ladder up to the landing at the cabin's door.
--   3. The Captain's Cabin: the Brass Key opens it. The second doubloon on her desk, her last log
--      and her chart: the vault is behind the white water.
--   4. The Smugglers' Grotto: step through the falls (E) into the sea cave under the ridge, a long
--      climb over a black tide pool, a rope bridge, chains and ledges up to the Lantern Ledge, where
--      the third doubloon waits.
--   5. The Saltwind Vault: three doubloons in the door's three slots, and the captain's hoard: the
--      Tidebreaker, the coins, the gems, the Cove Raider title and the Tidecaller aura.
--
-- Falls fade back to a checkpoint (never a death): into the water between the halves or in the
-- hold, into the grotto's black pool. The server keeps each player's items (server/Cove) and the
-- vault's chest finishes the secret Side Quest (shared/SideQuests "cove").
--
-- Everything is pieces (shared/IceCave's shape: n, s, x, y, z, r, w, h, d, c, m, t, solid, tag,
-- light, text...), built on a player's own client while they're near (client/Cove): the wreck and
-- the beach by shared/CoveWreck, the grotto by shared/CoveGrotto. Plain arithmetic, so the tests
-- and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")

local Cove = {}

export type Piece = { [string]: any }
export type Mat = { number }
export type Frame = { x: number, y: number, z: number, r: Mat, k: number? }

-- ---------------------------------------------------------------------------------------------
-- The kit: rotations (CFrame's: columns are the part's right, up and back), frames and pieces.

local K = {}
Cove.kit = K

function K.rotY(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
function K.rotX(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
function K.rotZ(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
function K.mul(a: Mat, b: Mat): Mat
	local o = table.create(9, 0)
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
		end
	end
	return o
end
function K.apply(m: Mat, x: number, y: number, z: number): (number, number, number)
	return m[1] * x + m[2] * y + m[3] * z, m[4] * x + m[5] * y + m[6] * z, m[7] * x + m[8] * y + m[9] * z
end
K.ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 } :: Mat
-- Turn about up (yaw), then lean about the part's own right (pitch), then roll about its back.
function K.ypr(yaw: number, pitch: number?, roll: number?): Mat
	local m = K.rotY(yaw)
	if pitch and pitch ~= 0 then
		m = K.mul(m, K.rotX(pitch))
	end
	if roll and roll ~= 0 then
		m = K.mul(m, K.rotZ(roll))
	end
	return m
end
-- A turn whose X axis points along (dx, dy, dz) and whose Y axis is as near (ux, uy, uz) as it
-- can be (straight up if not given).
function K.axisX(dx: number, dy: number, dz: number, ux: number?, uy: number?, uz: number?): Mat
	local l = math.sqrt(dx * dx + dy * dy + dz * dz)
	local xx, xy, xz = dx / l, dy / l, dz / l
	local px, py, pz = ux or 0, uy or 1, uz or 0
	if not ux and math.abs(xy) > 0.95 then
		px, py, pz = 1, 0, 0
	end
	-- z = x cross up, y = z cross x.
	local zx, zy, zz = xy * pz - xz * py, xz * px - xx * pz, xx * py - xy * px
	local zl = math.sqrt(zx * zx + zy * zy + zz * zz)
	if zl < 1e-6 then
		return K.axisX(dx, dy, dz, 1, 0, 0)
	end
	zx, zy, zz = zx / zl, zy / zl, zz / zl
	local yx, yy, yz = zy * xz - zz * xy, zz * xx - zx * xz, zx * xy - zy * xx
	return { xx, yx, zx, xy, yy, zy, xz, yz, zz }
end
-- A frame: a spot, a turn, and k, how many studs one of its own units is (the ship's frames are
-- drawn bigger than her plan's numbers: Cove.SIZE).
function K.frame(x: number, y: number, z: number, r: Mat?, k: number?): Frame
	return { x = x, y = y, z = z, r = r or K.ID, k = k }
end
-- A point of frame f in the world.
function K.at(f: Frame, lx: number, ly: number, lz: number): (number, number, number)
	local k = f.k or 1
	local ax, ay, az = K.apply(f.r, lx * k, ly * k, lz * k)
	return f.x + ax, f.y + ay, f.z + az
end
-- A frame inside frame f (the same size of unit unless k is given).
function K.sub(f: Frame, lx: number, ly: number, lz: number, r: Mat?, k: number?): Frame
	local x, y, z = K.at(f, lx, ly, lz)
	return { x = x, y = y, z = z, r = if r then K.mul(f.r, r) else f.r, k = k or f.k }
end

function K.hash(a: number, b: number, c: number?): number
	local n = bit32.bxor(math.floor(a * 7919) * 73856093 % 4294967296, math.floor(b * 104729) * 19349663 % 4294967296)
	n = bit32.bxor(n, math.floor((c or 0) * 1299709) * 83492791 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- While set, pieces are marked fine: extra detail a phone or low graphics leaves out.
K.FINE = false

function K.put(list: { Piece }, f: Frame?, n: string, s: string, lx: number, ly: number, lz: number, r: Mat, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?): Piece
	local x, y, z, rr = lx, ly, lz, r
	if f then
		local k = f.k or 1
		local ax, ay, az = K.apply(f.r, lx * k, ly * k, lz * k)
		x, y, z, rr = f.x + ax, f.y + ay, f.z + az, K.mul(f.r, r)
		w, h, d = w * k, h * k, d * k
	end
	local p: Piece = { n = n, s = s, x = x, y = y, z = z, r = rr, w = w, h = h, d = d, c = c, m = m, fine = if K.FINE then true else nil }
	if o then
		for k, v in o do
			p[k] = v
		end
	end
	table.insert(list, p)
	return p
end

-- A Block (or Cylinder: its axis is X) from one point to another in frame f (world if nil):
-- thick across, its up as near (ux, uy, uz) as it can be.
function K.beam(list: { Piece }, f: Frame?, n: string, s: string, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, thick: number, c: string, m: string, o: { [string]: any }?, deep: number?): Piece
	local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	return K.put(list, f, n, s, (x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2, K.axisX(dx, dy, dz), len, thick, deep or thick, c, m, o)
end

-- A rope: a thin dark Cylinder between two points (fine detail unless strong).
function K.rope(list: { Piece }, f: Frame?, x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, thick: number?, strong: boolean?): Piece
	local was = K.FINE
	K.FINE = was or not strong
	local p = K.beam(list, f, "Rope", "Cylinder", x1, y1, z1, x2, y2, z2, thick or 0.22, "#6b5a3e", "Fabric")
	K.FINE = was
	return p
end

-- ---------------------------------------------------------------------------------------------
-- Where things are.

local COVE = Landscape.COVE
Cove.CX, Cove.CZ = COVE.x, COVE.z
Cove.WATER = Landscape.WATER
Cove.NEAR = 750 -- studs from the cove inside which it's built (client/Cove): it shows from the bridge
Cove.REACH = 7 -- studs from an item's spot that count as at it (in 3D)

-- Near the cove (flat distance from the beach's middle).
function Cove.near(x: number, z: number, r: number?): boolean
	local dx, dz = x - Cove.CX, z - Cove.CZ
	local reach = r or Cove.NEAR
	return dx * dx + dz * dz < reach * reach
end

-- The ship. Stations s along her keel, 0 at the stern's transom to 125 at the bow's stem; she broke
-- in two between s 41 and 59. The bow half lies aground on the beach, nose up; the stern half sits
-- out in the shallows, sunk deeper, a little askew. In a half's frame: a along the keel (s - the
-- break's station: the bow half's a runs 0..66, the stern half's -41..0), y up from the keel at
-- the break, w across (+ starboard).
--
-- Her plan's numbers (stations, beam, depth, masts, her fittings) are in ship units; her two
-- halves' frames draw one unit SIZE studs (Kegan 2026-12-21, "why is ship so small": 125 units is
-- a 200 stud ship, 35 across, her deck ~25 over her keel, a real galleon next to a 5 stud
-- avatar). The courses' hops, the lanterns and the barrels stay at a player's own size.
local SHIP_LEN = 125
local SIZE = 1.6
Cove.SIZE = SIZE
Cove.BREAK_BOW, Cove.BREAK_STERN = 59, 41
Cove.BOW = K.frame(COVE.x - 80, -9.5, COVE.z - 5, K.mul(K.rotZ(0.075), K.rotX(0.07)), SIZE)
Cove.STERN = K.frame(COVE.x - 110, -12.5, COVE.z - 13, K.mul(K.rotY(0.12), K.mul(K.rotZ(-0.02), K.rotX(-0.08))), SIZE)
Cove.SHIP_LEN = SHIP_LEN

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
Cove.smooth = smooth

-- The hull's half-beam at the deck line at station s.
function Cove.beam(s: number): number
	if s < 30 then
		return 8.6 + 2.4 * (math.max(0, s) / 30) ^ 0.7
	elseif s <= 85 then
		return 11
	end
	local k = math.min(1, (s - 85) / 40)
	return 11 * math.sqrt(math.max(0, 1 - k * k))
end
-- Keel to the main deck's edge at s (the sheer: higher at both ends, the stern's highest).
function Cove.depth(s: number): number
	return 15 + 4 * ((s - 62) / 63) ^ 2 + (if s < 45 then 5 * (1 - s / 45) ^ 1.5 else 0)
end
-- The keel's rise toward the stem (the forefoot).
function Cove.keel(s: number): number
	return if s > 105 then 5 * ((s - 105) / 20) ^ 2 else 0
end
-- The hull's section: how far out (share of the beam) it is t of the way from keel to deck.
function Cove.section(t: number): number
	local f = (1 - (1 - math.clamp(t, 0, 1)) ^ 2.6) ^ 0.55
	return f * (1 - 0.06 * math.max(0, (t - 0.7) / 0.3))
end
-- A point on the hull's skin in its half's frame: station s, t from keel (0) to deck (1), side +-1.
function Cove.skin(s: number, t: number, side: number, half: string): (number, number, number)
	local k = Cove.keel(s)
	local y = k + t * (Cove.depth(s) - k)
	local a = s - (if half == "bow" then Cove.BREAK_BOW else Cove.BREAK_STERN)
	return a, y, side * Cove.beam(s) * Cove.section(t)
end
-- The raised decks: the forecastle (bow) and the quarterdeck over the captain's cabin (stern).
Cove.FORECASTLE = { s0 = 108, rise = 5 }
Cove.QUARTER = { s0 = 0.8, s1 = 11, rise = 8 }
Cove.BULWARK = 3.2 -- the hull's sides stand this far over the deck

-- A world point of a half at station s, height y over its keel (frame y), across w.
function Cove.world(half: string, s: number, y: number, w: number): (number, number, number)
	local f = if half == "bow" then Cove.BOW else Cove.STERN
	local a = s - (if half == "bow" then Cove.BREAK_BOW else Cove.BREAK_STERN)
	return K.at(f, a, y, w)
end
function Cove.frameOf(half: string): Frame
	return if half == "bow" then Cove.BOW else Cove.STERN
end

-- The masts (bow half: fore and main; the stern half's mizzen snapped off): station, height over
-- the deck at their foot, and their platforms.
Cove.FOREMAST = { s = 112, h = 50, top = 22, cross = 38 }
Cove.MAINMAST = { s = 82, h = 62, top = 28, cross = 44, nest = 44 + 10 / SIZE } -- (the nest 10 studs over the crosstrees)
Cove.MIZZEN = { s = 29 } -- snapped off just over the deck's line (its top: a hop in the hold)

-- The hold's water (a still, dark surface inside the stern half and between the halves).
Cove.HOLD_WATER = Cove.WATER + 1

-- ---------------------------------------------------------------------------------------------
-- The courses. A hop: something to land on (kind, its middle and top, size across its own x (w)
-- and z (d), and yaw); kind "start", "check" (a checkpoint), "finish", "crumble" (gives way a
-- moment after you land), "ladder" (a rope ladder: climbed, not jumped; w and d its truss's size,
-- y its top, bottom its foot), or a plain thing to stand on ("crate", "barrel", "beam", "spar",
-- "hang", "rock", "plank", "chain", "ledge"...). The shapes are drawn by shared/CoveWreck and
-- shared/CoveGrotto; tests/coverun.luau checks every one can be reached from the one before.

export type Hop = { kind: string, x: number, y: number, z: number, w: number, d: number, yaw: number, bottom: number?, look: string?, round: boolean?, face: { number }?, backX: number?, backZ: number? }

-- In a frame f: local (a, w) across its ground, top in world y; size along a (la) and across (lw);
-- yaw turned in the frame.
local function hopIn(f: Frame, kind: string, a: number, w: number, top: number, la: number, lw: number, yaw: number?, extra: { [string]: any }?): Hop
	local x, _, z = K.at(f, a, 0, w)
	-- Frame's heading (its x axis, flat) plus the hop's own turn; a hop's d runs along that.
	local hx, _, hz = K.apply(f.r, 1, 0, 0)
	local heading = math.atan2(hx, hz)
	local h: Hop = { kind = kind, x = x, y = top, z = z, w = lw, d = la, yaw = heading + (yaw or 0) }
	if extra then
		for k, v in extra do
			(h :: any)[k] = v
		end
	end
	return h
end
Cove.hopIn = hopIn

-- The rigging (bow half). Mast feet on the deck; platforms level in the world.
local function mastTop(m: any, up: number): (number, number, number)
	local s = m.s
	return Cove.world("bow", s, Cove.depth(s) + (if s >= Cove.FORECASTLE.s0 then Cove.FORECASTLE.rise else 0) + up, 0)
end
Cove.mastAt = mastTop

do
	local fm, mm = Cove.FOREMAST, Cove.MAINMAST
	-- The foremast's foot on the forecastle, the mainmast's on the main deck.
	local fx, fy, fz = mastTop(fm, 0)
	local tx, ty, tz = mastTop(fm, fm.top)
	local mx, my, mz = mastTop(mm, mm.top)
	local cx, cy, cz = mastTop(mm, mm.cross)
	local nx, ny, nz = mastTop(mm, mm.nest)
	local deckDir = math.atan2(mx - tx, mz - tz) -- aft, from the fore top toward the main top
	local f = K.frame(tx, 0, tz, K.rotY(deckDir - math.pi / 2)) -- a: aft along the ship, w: across (to port)
	local span = math.sqrt((mx - tx) ^ 2 + (mz - tz) ^ 2)
	local rig: { Hop } = {}
	local LADDER_SIDE = 2
	-- (A ladder's truss hangs this far off a mast's middle: clear of the lower mast, 2.4 units thick.)
	local OFF = 1.2 * SIZE + 1.1
	-- The rope ladder up the foremast's fore side, from the forecastle to the fore top.
	local hx, _, hz = K.apply(f.r, 1, 0, 0)
	-- (The start: timbers on the forecastle just ahead of the ladder.)
	-- (Climbing down by EXIT puts you on it 2.5 studs nearer the ladder: its middle is under the
	-- forecastle deck's edge, no head room.)
	table.insert(rig, { kind = "start", x = fx - hx * (OFF + 4.6), y = fy, z = fz - hz * (OFF + 4.6), w = 8, d = 7, yaw = deckDir, look = "deck", backX = fx - hx * (OFF + 2.1), backZ = fz - hz * (OFF + 2.1) })
	table.insert(rig, { kind = "ladder", x = fx - hx * OFF, y = ty, z = fz - hz * OFF, w = 2, d = 2, yaw = deckDir, bottom = fy - 0.5 })
	table.insert(rig, { kind = "top", x = tx, y = ty, z = tz, w = 9, d = 9, yaw = deckDir, round = true, look = "foretop" })
	-- Storm-tangled spars hanging between the masts, each on two ropes from the stay overhead: as
	-- many as the span between the tops needs, zig-zagging, easing down from the fore top's height
	-- to the main top's.
	local looks = {
		-- kind, w, along, across, yaw, wobble in height
		{ "spar", -1.5, 2, 7, 0.15, -0.6 },
		{ "hang", 2, 3.4, 3.4, 0.2, 0.5 },
		{ "crumble", -0.5, 4, 4, -0.15, -0.3 },
		{ "spar", 1.5, 2, 7, -0.1, 0.4 },
		{ "hang", -2, 3.4, 3.4, 0.25, -0.4 },
		{ "crumble", 0.5, 4, 4, 0.1, 0.3 },
	}
	-- (Spread between the platforms' rims: the fore top's 4.5 aft of its mast, the main top's 5 short.)
	local a0, a1 = 4.5, span - 5
	local n = math.max(3, math.ceil((a1 - a0) / 6.4))
	for i = 1, n do
		local sp = looks[1 + (i - 1) % #looks]
		local t = i / (n + 1)
		local top = ty + (my - ty) * t + sp[6]
		table.insert(rig, hopIn(f, sp[1], a0 + (a1 - a0) * t, sp[2], top, sp[3], sp[4], sp[5], { look = sp[1] }))
	end
	-- (A fall brings you back onto the main top beside the mast, on the side you came from, never
	-- into the mast through its middle.)
	local bx, bz = mx - (mx - tx) / span * 3, mz - (mz - tz) / span * 3
	table.insert(rig, { kind = "check", x = mx, y = my, z = mz, w = 10, d = 10, yaw = deckDir, round = true, look = "maintop", backX = bx, backZ = bz })
	-- Up the mainmast's aft side to the crosstrees, out along the topsail yard, then back in and up
	-- to the crow's nest by a hanging cask and a block.
	-- (Off to one side of the topsail yard, which runs aft over the mast's back: hanging under it
	-- your head met the yard and the crosstrees, Kegan 2026-12-18. Across 2 and the crosstrees'
	-- lubber's hole over you, CoveWreck.)
	local wx, _, wz = K.apply(f.r, 0, 0, 1)
	table.insert(rig, { kind = "ladder", x = mx + hx * (OFF - 0.4) + wx * LADDER_SIDE, y = cy, z = mz + hz * (OFF - 0.4) + wz * LADDER_SIDE, w = 2, d = 2, yaw = deckDir, bottom = my - 0.5, face = { hx, hz } })
	table.insert(rig, { kind = "cross", x = cx, y = cy, z = cz, w = 6, d = 6, yaw = deckDir, look = "cross" })
	local g = K.frame(cx, 0, cz, K.rotY(deckDir - math.pi / 2))
	table.insert(rig, hopIn(g, "yard", 0, -8.5, cy, 1.9, 13, 0, { look = "yard" }))
	table.insert(rig, hopIn(g, "hang", -6, -14, cy + 2.6, 3.4, 3.4, 0.3, { look = "cask" }))
	table.insert(rig, hopIn(g, "spar", -7, -7.5, cy + 5, 2, 5, 0, { look = "spar" }))
	table.insert(rig, hopIn(g, "hang", -6, -1, cy + 7.4, 3.2, 3.2, 0, { look = "block" }))
	table.insert(rig, { kind = "finish", x = nx, y = ny, z = nz, w = 6.4, d = 6.4, yaw = deckDir, round = true, look = "nest" })
	Cove.RIG = rig
	Cove.RIG_FRAME = f
	Cove.DECK_DIR = deckDir
end

-- The way aboard: a boarding net down the bow half's port side (toward the beach's sign) from a gap
-- in her bulwark (stations GAP0..GAP0+3), a plank across from it to the deck.
Cove.BOARD_GAP = 95
do
	local s = Cove.BOARD_GAP + 1.5
	local dx, dy, dz = Cove.world("bow", s, Cove.depth(s), -(Cove.beam(s) - 5))
	local ex, ey, ez = Cove.world("bow", s, Cove.depth(s), -(Cove.beam(s) + 1.3 / SIZE))
	local hx, _, hz = K.apply(Cove.BOW.r, 1, 0, 0)
	local ground = Landscape.sample(ex, ez).h
	Cove.BOARD = { kind = "ladder", x = ex, y = ey + 0.4, z = ez, w = 2, d = 2, yaw = math.atan2(hx, hz), bottom = ground - 0.5, look = "net" }
	Cove.BOARD_DECK = { x = dx, y = dy, z = dz }
end

-- The landing in front of the captain's cabin (between the cabin's forward wall and the hold).
function Cove.LANDING(): { x: number, y: number, z: number, yaw: number }
	local s = (Cove.QUARTER.s1 + 16) / 2
	local x, y, z = Cove.world("stern", s, Cove.depth(s), 0)
	local hx, _, hz = K.apply(Cove.STERN.r, 1, 0, 0)
	return { x = x, y = y, z = z, yaw = math.atan2(hx, hz) }
end

-- The flooded hold (from the bow's broken end into the stern half), in the stern half's frame: a
-- runs aft to -25 (the aft bulkhead under the cabin's landing), w across.
do
	local S = Cove.STERN
	-- (The hops' spots are in her plan's units, spread to her size; the hops stay a player's size,
	-- with more of them where the spread leaves too far a jump.)
	local SW = K.frame(S.x, S.y, S.z, S.r)
	local hold: { Hop } = {}
	local function add(h: Hop)
		local prev = hold[#hold]
		if prev and prev.kind ~= "ladder" and h.kind ~= "ladder" then
			local dx, dz = h.x - prev.x, h.z - prev.z
			local dist = math.sqrt(dx * dx + dz * dz)
			-- (How far each hop reaches toward the other: a box's half-size along the line.)
			local ux, uz = dx / dist, dz / dist
			local function reachOf(o: Hop): number
				if o.round then
					return o.w / 2
				end
				local c, sn = math.cos(o.yaw), math.sin(o.yaw)
				return math.abs(ux * c - uz * sn) * o.w / 2 + math.abs(ux * sn + uz * c) * o.d / 2
			end
			local ra, rb = reachOf(prev), reachOf(h)
			local far = dist - ra - rb
			-- (Between the two hops' edges, new ones 4.6 along, gaps under 3.6; a gap of 4.6 is an
			-- easy jump, so only past that.)
			local extra = 0
			if far > 4.6 then
				extra = 1
				while (far - extra * 4.6) / (extra + 1) > 3.6 do
					extra += 1
				end
			end
			local g = (far - extra * 4.6) / (extra + 1)
			if g < 0.8 then
				extra = 0 -- (no room for one between: the jump as it is)
			end
			for k = 1, extra do
				local t = (ra + g * k + 4.6 * (k - 0.5)) / dist
				local top = prev.y + (h.y - prev.y) * t
				local high = top > Cove.HOLD_WATER + 8
				-- (Low: a barrel bobbing in the water or a crate stood on the bottom, by turns; high: a
				-- crate hung from the cargo boom.)
				local round = not high and (#hold + k) % 2 == 0
				table.insert(hold, {
					kind = if high then "hang" else if round then "barrel" else "crate",
					x = prev.x + dx * t,
					y = top,
					z = prev.z + dz * t,
					w = if round then 3.4 else 3.8,
					d = if round then 3.4 else 3.8,
					yaw = math.atan2(-uz, ux) + (if k % 2 == 0 then 0.12 else -0.12),
					look = if round then "barrel" else "crate",
					round = round,
				})
			end
		end
		table.insert(hold, h)
	end
	-- The start: a timber platform on the bow half's broken deck end.
	local bx, by, bz = Cove.world("bow", Cove.BREAK_BOW + 3.5, Cove.depth(Cove.BREAK_BOW + 3.5), 0)
	local hx, _, hz = K.apply(Cove.BOW.r, 1, 0, 0)
	table.insert(hold, { kind = "start", x = bx, y = by + 0.6, z = bz, w = 10, d = 6, yaw = math.atan2(hx, hz), look = "deck" })
	local L = Cove.LANDING().y
	Cove.LAND_Y = L
	local list = {
		-- kind, a, w, top, along, across, yaw, look
		{ "crate", 13.8, 3, 5.2, 4.5, 4.5, 0.2, "crates" },
		{ "barrel", 8.6, -2.6, 2.6, 3.6, 3.6, 0, "barrels" },
		{ "plank", 3.5, -6.5, 2.2, 5, 2.6, 0.3, "keel" },
		{ "crate", -2.5, -6.5, 2.8, 4, 4, 0.25, "crate" },
		{ "crumble", -9.6, -4.4, 2.4, 4.4, 4.4, 0.1, "cover" },
		{ "barrel", -14.5, -6.5, 3.2, 3.4, 3.4, 0, "barrel" },
		{ "check", -18.5, 0.5, 6.0, 5, 5, 0, "stack" }, -- (above high tide: Cove.TIDE)
		{ "barrel", -18, 7, 4.4, 3.4, 3.4, 0, "barrel" },
		{ "crate", -12, 5.5, 5, 4, 4, -0.2, "crate" },
		{ "beam", -5, 6, 5.4, 7, 2.2, 0, "mast" },
		{ "barrel", 2.5, 5.5, 5.8, 3.4, 3.4, 0, "barrels" },
	}
	for _, h in list do
		add(hopIn(SW, h[1], h[2] * SIZE, h[3] * SIZE, h[4], h[5], h[6], h[7], { look = h[8], round = h[8] == "barrel" or h[8] == "barrels" }))
	end
	-- A cargo net up to the high way back aft: a grating, crates hung from the cargo boom, the
	-- mizzen's snapped stump, to the shelf at the cabin's landing.
	do
		local x, _, z = K.at(S, 3.4, 0, 1.6)
		table.insert(hold, { kind = "ladder", x = x, y = L - 1.2, z = z, w = 2, d = 2, yaw = hold[#hold].yaw, bottom = 5.3, look = "net" })
	end
	local high = {
		{ "plank", 0.8, -1.2, L - 1.2, 4, 4.5, 0, "grating" },
		{ "hang", -5.5, 0, L - 0.8, 3.6, 3.6, 0.2, "crate" },
		{ "stump", -12, 0, L - 1.0, 2.6, 2.6, 0, "stump" },
		{ "crumble", -17.5, 0.5, L - 0.4, 3.4, 3.4, -0.2, "crate" },
		{ "finish", -25 + 1.9 / SIZE, 0, L, 3.6, 14 * SIZE, 0, "shelf" },
	}
	for _, h in high do
		add(hopIn(SW, h[1], h[2] * SIZE, h[3] * SIZE, h[4], h[5], h[6], h[7], { look = h[8], round = h[8] == "stump" }))
	end
	Cove.HOLD = hold
end

-- ---------------------------------------------------------------------------------------------
-- The items and the spots that matter. Item ids: "key" (the Brass Key, crow's nest), "d1" (the hold),
-- "d2" (the cabin; needs the key), "d3" (the grotto). The vault opens with d1, d2 and d3.

Cove.ITEMS = {
	key = { name = "Brass Key", icon = "🗝️" },
	d1 = { name = "Anchor Doubloon", icon = "⚓", face = "⚓" },
	d2 = { name = "Star Doubloon", icon = "⭐", face = "⭐" },
	d3 = { name = "Lantern Doubloon", icon = "🏮", face = "🏮" },
}
-- The order they go in the vault's door (Kegan's "real challenge" pick, 2026-12-21). The captain's
-- log only hints at it: first what showed the way (the star), then what held her fast (the
-- anchor), last what lit her home (the lantern). A wrong one and all set so far drop back out.
Cove.ORDER = { "d2", "d1", "d3" }
Cove.LOG = "Three doubloons open my vault behind the falls. Set them as we sailed: first what showed us the way, then what held us fast through the storm, last what lit us home. Capt. R. Hale"
Cove.IDS = { "key", "d1", "d2", "d3" }
Cove.COINS = { "d1", "d2", "d3" }

-- Where each lies (set below and with the grotto).
Cove.SPOTS = {} :: { [string]: { x: number, y: number, z: number } }
do
	local n = Cove.RIG[#Cove.RIG]
	Cove.SPOTS.key = { x = n.x, y = n.y, z = n.z }
	local f = Cove.HOLD[#Cove.HOLD]
	Cove.SPOTS.d1 = { x = f.x, y = f.y, z = f.z }
	-- The captain's desk, in the cabin under the quarterdeck.
	local s = (Cove.QUARTER.s0 + Cove.QUARTER.s1) / 2
	local x, y, z = Cove.world("stern", s, Cove.depth(s), 2.5)
	Cove.SPOTS.d2 = { x = x, y = y, z = z }
	-- The cabin's door: on its forward wall, onto the landing.
	local dx, dy, dz = Cove.world("stern", Cove.QUARTER.s1, Cove.depth(Cove.QUARTER.s1), 0)
	Cove.DOOR = { x = dx, y = dy, z = dz }
end

-- ---------------------------------------------------------------------------------------------
-- The falls and the grotto.

do
	local v = COVE.fallsV
	local foot = Landscape.coveFoot(v)
	local x, z = COVE.x + foot, COVE.z + v
	Cove.FALLS = { x = x, z = z, top = COVE.notch, y = Landscape.coveBeach(foot) }
	-- Step through here (E): at the falls' foot, on the beach side of the pool.
	Cove.FALLS_PROMPT = { x = x - 4, y = Cove.FALLS.y + 4, z = z }
	local ox = x - 13
	Cove.OUTSIDE = { x = ox, y = Landscape.sample(ox, z).h + 3, z = z, yaw = math.pi / 2 }
end

-- The beach's warning sign (shared/CoveWreck draws it), and the spot the Warp menu puts you by it,
-- facing it (the wreck past it).
do
	local sx, sz = COVE.x, COVE.z - 40
	Cove.SIGN = { x = sx, y = Landscape.sample(sx, sz).h, z = sz }
	local x, z = sx - 4, sz - 6
	Cove.BEACH_SPOT = { x = x, y = Landscape.sample(x, z).h, z = z, lx = sx, lz = sz }
end

-- On the wreck: aboard either half (on deck, in her hold, up her masts), not just beside her.
function Cove.onWreck(x: number, y: number, z: number): boolean
	if y < Cove.WATER - 4 or y > 150 then
		return false
	end
	if Cove.inHold(x, z) and y > Cove.HOLD_WATER + 1 then
		return true
	end
	local B = Cove.BOW
	local dx, dz = x - B.x, z - B.z
	local r = B.r
	local a = r[1] * dx + r[7] * dz
	local w = r[3] * dx + r[9] * dz
	local s = Cove.BREAK_BOW + a / SIZE
	if a > 0 and s < Cove.SHIP_LEN + 2 and math.abs(w) < Cove.beam(math.min(s, Cove.SHIP_LEN)) * SIZE + 1 then
		local _, deckY = Cove.world("bow", s, Cove.depth(s), 0)
		return y > deckY - 1
	end
	return false
end

-- Whether (x, z) is under either half's hull (with margin studs round it): the beach's little
-- things (shells, crabs, kelp) keep out from under her.
function Cove.overShip(x: number, z: number, margin: number?): boolean
	local m = (margin or 0) / SIZE
	for _, half in { "bow", "stern" } do
		local F = Cove.frameOf(half)
		local r = F.r
		local dx, dz = x - F.x, z - F.z
		local a, w = (r[1] * dx + r[7] * dz) / SIZE, (r[3] * dx + r[9] * dz) / SIZE
		local s = a + (if half == "bow" then Cove.BREAK_BOW else Cove.BREAK_STERN)
		local lo, hi = if half == "bow" then Cove.BREAK_BOW else 0, if half == "bow" then SHIP_LEN + 2 else Cove.BREAK_STERN
		if s > lo - 1 - m and s < hi + m and math.abs(w) < Cove.beam(math.clamp(s, 0, SHIP_LEN)) + 1 + m then
			return true
		end
	end
	return false
end

-- The grotto's pocket under the ridge (deep under the land: server/Landscape fills only a dozen
-- studs under the ground's top).
Cove.GROTTO = { x = 4610, y = -110, z = -640 }
Cove.BOX = { x0 = 4478, x1 = 4730, y0 = -135, y1 = -40, z0 = -760, z1 = -520 }

function Cove.inGrotto(x: number, y: number, z: number): boolean
	local b = Cove.BOX
	return x > b.x0 and x < b.x1 and y > b.y0 and y < b.y1 and z > b.z0 and z < b.z1
end
-- How far inside the grotto (x, y, z) is: 1 well inside, easing to 0 at the box's edge (sounds).
function Cove.depthIn(x: number, y: number, z: number): number
	local b = Cove.BOX
	local d = math.min(x - b.x0, b.x1 - x, z - b.z0, b.z1 - z, y - b.y0, b.y1 - y)
	return math.clamp(d / 20, 0, 1)
end

-- The wreck's ground: in the cove at all (the beach, the wreck and the water off it, the cliff top
-- over it), for the arrival banner and the found-places list.
function Cove.inside(x: number, y: number, z: number): boolean
	if Cove.inGrotto(x, y, z) then
		return true
	end
	local u, v = x - COVE.x, z - COVE.z
	return u > -195 and u < 45 and math.abs(v) < 120 and y > -16 and y < 160
end

-- ---------------------------------------------------------------------------------------------
-- The tide (the same pick): the hold's water and the grotto's pool rise and fall on the server's
-- clock, every PERIOD seconds: low for LOW, rising for TURN, high for HIGH, falling for TURN. At high
-- tide the hold's low way inside the stern half (its crates and barrels) and the grotto's first
-- rocks are under, so a
-- crossing has to be timed. (Its checkpoints stand above high water.)
Cove.TIDE = { period = 120, low = 45, turn = 15, high = 45, hold = 5.5, grotto = 5.6 }
-- How high the tide is at server time t: 0 low, 1 high.
function Cove.tide(t: number?): number
	if not t then
		return 0
	end
	local T = Cove.TIDE
	local s = t % T.period
	if s < T.low then
		return 0
	end
	s -= T.low
	if s < T.turn then
		return smooth(0, 1, s / T.turn)
	end
	s -= T.turn
	if s < T.high then
		return 1
	end
	s -= T.high
	return 1 - smooth(0, 1, s / T.turn)
end
-- The hold's water and the grotto pool's top at server time t (low tide if t is nil).
function Cove.holdWater(t: number?): number
	return Cove.HOLD_WATER + Cove.tide(t) * Cove.TIDE.hold
end
-- The water's top at (x, z) in the hold: the tide rises inside the stern half's hull (behind the
-- broken bulkhead at her break); between the halves it's the lake's, which doesn't.
function Cove.holdWaterAt(x: number, z: number, t: number?): number
	local S = Cove.STERN
	local a = S.r[1] * (x - S.x) + S.r[7] * (z - S.z)
	return if a < 0 then Cove.holdWater(t) else Cove.HOLD_WATER
end
function Cove.poolAt(x: number, t: number?): number
	-- (Only out over the pit: the Landing's ledge, where the course starts, stays dry.)
	if x - Cove.GROTTO.x < -48 then
		return Cove.POOL_Y
	end
	return Cove.POOL_Y + Cove.tide(t) * Cove.TIDE.grotto
end

-- ---------------------------------------------------------------------------------------------
-- Falling: in the water between the halves or in the stern's hold (feet at the water's top), in
-- the grotto's pool (Cove.POOL_Y). Returns which course's checkpoint to
-- go back to: "hold", "grotto".

-- Whether (x, z) is in the water between the halves or inside the stern half's hull.
function Cove.inHold(x: number, z: number): boolean
	local S = Cove.STERN
	local dx, dz = x - S.x, z - S.z
	-- Into the stern half's frame (flat).
	local r = S.r
	local a = r[1] * dx + r[7] * dz
	local w = r[3] * dx + r[9] * dz
	if a > -26 * SIZE and a < 0 and math.abs(w) < Cove.beam(Cove.BREAK_STERN + a / SIZE) * SIZE - 0.5 then
		return true
	end
	-- The gap between the halves (to the bow's broken end).
	local bx, _, bz = Cove.world("bow", Cove.BREAK_BOW, 0, 0)
	local reach = r[1] * (bx - S.x) + r[7] * (bz - S.z)
	return a >= 0 and a < reach + 1 and math.abs(w) < 11 * SIZE
end

-- The bottom under (x, z) in the hold: the stern half's planking inside her hull, else the lake's
-- bed (between the halves). What stands in the hold stands on it.
function Cove.holdFloor(x: number, z: number): number
	local S = Cove.STERN
	local r = S.r
	local dx, dz = x - S.x, z - S.z
	local a, w = (r[1] * dx + r[7] * dz) / SIZE, (r[3] * dx + r[9] * dz) / SIZE
	local s = Cove.BREAK_STERN + a
	local bed = Landscape.sample(x, z).h
	if a > 0 or s < 0 then
		return bed
	end
	local half = Cove.beam(s)
	if math.abs(w) >= half * Cove.section(1) then
		return bed
	end
	-- (How far up her side she's as wide as w: the planking's height there.)
	local lo, hi = 0, 1
	for _ = 1, 24 do
		local mid = (lo + hi) / 2
		if half * Cove.section(mid) < math.abs(w) then
			lo = mid
		else
			hi = mid
		end
	end
	local k = Cove.keel(s)
	local _, y = Cove.world("stern", s, k + lo * (Cove.depth(s) - k), w)
	return math.max(bed, y)
end

-- t: the server's time (the tide); low tide if nil.
function Cove.fallAt(x: number, y: number, z: number, t: number?): string?
	-- (Feet: the root stands 3 over them.)
	local feet = y - 3
	if feet < Cove.holdWaterAt(x, z, t) + 0.3 and feet > Cove.WATER - 12 and Cove.inHold(x, z) then
		return "hold"
	end
	if Cove.inGrotto(x, y, z) and feet < Cove.poolAt(x, t) + 0.3 then
		return "grotto"
	end
	return nil
end

-- The rigging's checkpoint (the main top) catches a fall too (Kegan 2026-12-21: checkpoints must
-- really put you back): once it's reached, feet more than RIG_DROP under it, within RIG_FALL_R of
-- it across, is a fall off the upper rigging (client/Cove puts you back on the main top while
-- you're falling). at: the rig checkpoint reached (its index in Cove.RIG).
Cove.RIG_DROP = 8
Cove.RIG_FALL_R = 34
function Cove.rigFell(x: number, feet: number, z: number, at: number?): boolean
	local c = at and Cove.RIG[at]
	if not c or c.kind ~= "check" then
		return false
	end
	local dx, dz = x - c.x, z - c.z
	return dx * dx + dz * dz < Cove.RIG_FALL_R * Cove.RIG_FALL_R and feet < c.y - Cove.RIG_DROP and feet > Cove.WATER - 12
end

-- Where a fall brings you back: the course's start, or its checkpoint once reached. Looking along
-- the way on.
local function facing(from: Hop, to: Hop): { x: number, y: number, z: number, yaw: number }
	local x, z = from.backX or from.x, from.backZ or from.z
	local dx, dz = to.x - x, to.z - z
	return { x = x, y = from.y + 3, z = z, yaw = math.atan2(-dx, -dz) }
end
Cove.facing = facing
function Cove.backTo(course: string, at: number?): { x: number, y: number, z: number, yaw: number }
	local list = Cove.course(course)
	local i = at or 1
	if i < 1 or i >= #list then
		i = 1
	end
	return facing(list[i], list[i + 1])
end

-- A course by name: "rig", "hold" or "grotto".
function Cove.course(name: string): { Hop }
	return if name == "hold" then Cove.HOLD elseif name == "rig" then Cove.RIG else Cove.GROTTO_HOPS
end

-- ---------------------------------------------------------------------------------------------
-- Each player's progress (the server keeps it; the client draws it).

export type State = { have: { [string]: boolean }, open: boolean, set: { string }? }

function Cove.fresh(): State
	return { have = {}, open = false, set = {} }
end

local function close(p: { x: number, y: number, z: number }, x: number, y: number, z: number, r: number): boolean
	local dx, dy, dz = p.x - x, p.y - y, p.z - z
	return dx * dx + dy * dy * 0.5 + dz * dz <= r * r
end
Cove.close = close

-- Taking item id with the player's feet at (x, y, z): "took", or why not ("have", "far",
-- "locked": the cabin's doubloon without the key).
function Cove.take(s: State, id: string, x: number, y: number, z: number): string
	local spot = Cove.SPOTS[id]
	if not spot or not Cove.ITEMS[id] then
		return "none"
	end
	if s.have[id] then
		return "have"
	end
	if id == "d2" and not s.have.key then
		return "locked"
	end
	if not close(spot, x, y, z, Cove.REACH + 3) then
		return "far"
	end
	s.have[id] = true
	return "took"
end

-- How many doubloons they hold.
function Cove.coins(s: State): number
	local n = 0
	for _, id in Cove.COINS do
		if s.have[id] then
			n += 1
		end
	end
	return n
end

-- Setting doubloon id in the vault's door at (x, y, z): "set" (right, more to go), "open" (the
-- third, in order: the door swings open), "wrong" (out of order: every one set drops back out),
-- or why not ("far", "none": not held, "have": set already, "done": open already).
function Cove.place(s: State, id: string, x: number, y: number, z: number): string
	if s.open then
		return "done"
	end
	local door = Cove.VAULT_DOOR
	if not door or not close(door, x, y, z, Cove.REACH + 5) then
		return "far"
	end
	if not s.have[id] or not table.find(Cove.COINS, id) then
		return "none"
	end
	local set = s.set or {}
	s.set = set
	if table.find(set, id) then
		return "have"
	end
	if Cove.ORDER[#set + 1] ~= id then
		table.clear(set)
		return "wrong"
	end
	table.insert(set, id)
	if #set >= #Cove.ORDER then
		s.open = true
		return "open"
	end
	return "set"
end

-- Opening the vault's door at (x, y, z) with all three at once (before the order mattered; kept
-- for the tests' and old callers' sake): "open", or why not ("need": not all three doubloons).
function Cove.unlock(s: State, x: number, y: number, z: number): string
	if s.open then
		return "done"
	end
	local door = Cove.VAULT_DOOR
	if not door or not close(door, x, y, z, Cove.REACH + 5) then
		return "far"
	end
	if Cove.coins(s) < 3 then
		return "need"
	end
	s.open = true
	return "open"
end

function Cove.encode(s: State): string
	local have = {}
	for _, id in Cove.IDS do
		if s.have[id] then
			table.insert(have, id)
		end
	end
	return `have={table.concat(have, ",")};open={if s.open then 1 else 0};set={table.concat(s.set or {}, ",")}`
end

function Cove.decode(text: string?): State
	local s = Cove.fresh()
	local t = text or ""
	for id in string.gmatch(string.match(t, "have=([%w,]*)") or "", "%w+") do
		if Cove.ITEMS[id] then
			s.have[id] = true
		end
	end
	s.open = string.match(t, "open=1") ~= nil
	local set = {}
	for id in string.gmatch(string.match(t, "set=([%w,]*)") or "", "%w+") do
		if s.have[id] and table.find(Cove.COINS, id) and not table.find(set, id) then
			table.insert(set, id)
		end
	end
	s.set = set
	return s
end

-- ---------------------------------------------------------------------------------------------
-- The Smugglers' Grotto: a pocket of rooms deep under the ridge (shared/CoveGrotto draws them). In
-- the grotto's frame: x east (deeper under the ridge), z south, y up from its floor (Cove.GROTTO).
--
--   Smugglers' Landing (west, where the falls let you in: the falls' back, a jetty, the smugglers'
--   camp) -> the Drowned Grotto (a long cave over a black tide pool: the course, a checkpoint on
--   its island and one on the wreck of an old cutter) -> a tunnel up to the Glowworm Cavern's Lantern
--   Ledge (the third doubloon) -> drop to the Cavern's floor: the Saltwind Vault's round door in its
--   north wall, and the smugglers' back tunnel to the Landing (one way: a drop at its end).

do
	local G = Cove.GROTTO
	local function W(lx: number, ly: number, lz: number): (number, number, number)
		return G.x + lx, G.y + ly, G.z + lz
	end
	Cove.gw = W
	-- Rooms: middle, half-widths, height; pit = no floor (the pool).
	Cove.ROOMS = {
		landing = { x = -88, z = 0, rx = 20, rz = 17, h = 26 },
		drowned = { x = 0, z = 0, rx = 60, rz = 30, h = 46, pit = true },
		cavern = { x = 84, z = 0, rx = 21, rz = 19, h = 36 },
		vault = { x = 84, z = -44, rx = 15, rz = 12, h = 20 },
	}
	-- Tunnels: from, to (local x, z, floor y each end), width, height.
	Cove.TUNNELS = {
		{ name = "in", x0 = -70, z0 = 0, y0 = 0, x1 = -57, z1 = 0, y1 = 0, w = 10, h = 11 },
		{ name = "up", x0 = 55, z0 = 2, y0 = 13, x1 = 66, z1 = 2, y1 = 13, w = 9, h = 10 },
		{ name = "vault", x0 = 84, z0 = -17, y0 = 0, x1 = 84, z1 = -33, y1 = 0, w = 10, h = 12 },
		-- The back tunnel: up out of the Cavern's south side, west along the Drowned Grotto, and out
		-- over the Landing's south wall (a 10 stud drop: no climbing back in that way).
		{ name = "back1", x0 = 84, z0 = 17, y0 = 10, x1 = 84, z1 = 46, y1 = 10, w = 9, h = 10 },
		{ name = "back2", x0 = 84, z0 = 46, y0 = 10, x1 = -88, z1 = 46, y1 = 10, w = 9, h = 10 },
		{ name = "back3", x0 = -88, z0 = 46, y0 = 10, x1 = -88, z1 = 15, y1 = 10, w = 9, h = 10 },
	}
	Cove.POOL_LOCAL = -6
	Cove.POOL_Y = G.y + Cove.POOL_LOCAL
	-- The course, west to east over the pool. kind, x, z, top, along x, across, yaw, look.
	local list = {
		{ "start", -53, 0, 0, 8, 14, 0, "ledge" },
		{ "rock", -45.5, 3, -1.4, 4, 4, 0.3, "rock" }, -- (the first three: under at high tide)
		{ "rock", -41, 7.5, -0.9, 3.6, 3.6, 0.8, "rock" }, -- (clearly under at high tide, not flush)
		{ "crumble", -35.5, 5.5, -0.6, 4, 3.2, 0.2, "jetty" },
		{ "rock", -30, 1.5, 0.6, 3.4, 3.4, 0.5, "rock" },
		{ "hang", -24.5, -2.5, 4, 3.2, 3.2, 0.3, "cask" },
		{ "rock", -19, -6.5, 4.6, 3.6, 3.6, 1.1, "pillar" },
		{ "plank", -12.5, -6.5, 4.6, 6, 2.2, 0, "bridge" },
		{ "plank", -4, -6.5, 4.6, 6, 2.2, 0, "bridge" },
		{ "check", 4.5, -3.5, 5.4, 7, 7, 0.2, "island" },
		{ "rock", 11.5, 1.5, 6.2, 2.8, 2.8, 0, "spike" },
		{ "crumble", 16.5, 5.5, 6, 3.6, 3.6, 0.3, "jetty" },
		{ "hang", 22, 3, 8.2, 3, 3, 0.1, "cage" },
		{ "check", 28.5, -1.5, 9.2, 6, 5, -0.3, "cutter" },
		{ "crumble", 34.5, -5, 9.6, 3.4, 3.4, 0.2, "jetty" },
		{ "hang", 40, -2.5, 11.6, 3, 3, 0.4, "cask" },
		{ "rock", 45.5, 1, 12.2, 3.4, 3.4, 0.6, "pillar" },
		{ "plank", 51, 2, 12.6, 4.5, 2.2, 0, "beam" },
		{ "finish", 57.5, 2, 13, 6, 9, 0, "tunnel" },
	}
	local hops: { Hop } = {}
	for _, h in list do
		local x, y, z = W(h[2], h[4], h[3])
		table.insert(hops, { kind = h[1], x = x, y = y, z = z, w = h[6], d = h[5], yaw = math.pi / 2 + h[7], look = h[8], round = h[8] == "rock" or h[8] == "pillar" or h[8] == "spike" or h[8] == "cask" })
	end
	Cove.GROTTO_HOPS = hops
	-- The Lantern Ledge (a shelf on the Cavern's west wall, the "up" tunnel's end): the third
	-- doubloon and the smugglers' old lantern.
	do
		local x, y, z = W(70, 13, 2)
		Cove.LEDGE = { x = x, y = y, z = z }
		Cove.SPOTS.d3 = { x = x + 1.5, y = y, z = z - 2.5 }
	end
	do
		local x, y, z = W(84, 0, -18)
		Cove.VAULT_DOOR = { x = x, y = y, z = z }
		local cx, cy, cz = W(84, 0, -52)
		Cove.CHEST = { x = cx, y = cy, z = cz }
		local ax, ay, az = W(74, 0.6, -44)
		Cove.CAR = { x = ax, y = ay, z = az, yaw = 0.35, model = "tidebreaker" }
	end
	do
		-- Arriving: just inside the falls (their back on the Landing's west wall), looking east.
		local x, y, z = W(-99, 3, 0)
		Cove.ARRIVE = { x = x, y = y, z = z, yaw = -math.pi / 2 }
		local ex, ey, ez = W(-103, 3, 0)
		Cove.EXIT = { x = ex, y = ey, z = ez }
	end
end

return Cove
