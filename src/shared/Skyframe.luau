--!strict
-- The Skyframe: a half-built skyscraper in Velora, the secret climb (Kegan, 2026-12-18: "secrets
-- and exploration is the focus"). Building work stopped one day and never started again: the
-- hoarding round the block is still up, the hoist still on its mast, the tower crane still parked
-- over the steel with its cab light on, 600 studs up.
--
-- How you find it and get to the top (shared/SideQuests "skyframe"; a rumour in the Warp menu is
-- the only hint, shared/Places):
--   1. One panel in the hoarding on Spruce Ave hangs loose: squeeze through into the yard.
--   2. The site office (the upper cabin): the foreman's desk has the HOIST KEY on it.
--   3. Up the cabin's roof ladder, over onto the scaffold, up its lifts (ladders, gaps in the
--      boards, stacks of bricks to hop up) to Floor 4.
--   4. Floors 4 to 12, inside: each floor's way up is somewhere else (a ladder through a hole, a
--      scissor lift, a builders' stair, a stack of blocks), round unpoured bays and stacked stuff.
--   5. Floor 12: the hoist. The key turns it on, and it rides up the face to Floor 24.
--   6. Floors 24 to 40, bare steel: beam walks, ladders up the columns, a beam bundle hung from the
--      crane swinging across a gap, the core's climbing rungs, splices with gaps, the goods hoist,
--      loose planks that give way.
--   7. Floor 40, the top: the topping-out tree. Across the crane tie, up the mast ladder to the
--      slewing deck, and into the cab: the prize (Kegan's: the Highrise, the Steelstorm aura,
--      1,000 gems, 50,000 coins + 2,500 a level, the Skywalker title).
--   Fall and the screen fades, and you're back at the last checkpoint you reached (no dying: the
--   ice cave's rule).
--
-- Site space: a across the block (the city's u), l along it (the city's v), y the world's height;
-- the block's middle at a = l = 0. Floor k's top (slab or beam tops) is Skyframe.floorY(k).
--
-- Plain arithmetic (no Roblox calls), so shared/Metro (the block it takes), shared/SideQuests,
-- the tests and the preview tools can all use it; client/Skyframe builds it.
--
-- A piece: { n, s ("Block" | "Wedge" | "Cylinder" (axis along X) | "Ball" | "Truss" (an unseen
-- climbable truss: a ladder's), x, y, z, r (9 numbers, row by row), w, h, d, c (hex), m (material),
-- t?, solid?, tier? ("far": the silhouette from across the city, gone once you're close; "fine":
-- the small stuff, only near you, not on phones), light? { colour, range, brightness },
-- text?, textFace?, tc?, font?, fx? ("sparks" | "steam" | "dust"), tag? ("mover:<id>",
-- "crumble:<id>", "gate:hoist", "check:<k>", "beacon", "cablight") }.

local Skyframe = {}

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local PropDetail = shared("PropDetail")

export type Piece = { [string]: any }
type Mat = { number }

Skyframe.NAME = "The Skyframe"
Skyframe.I, Skyframe.J = 14, 7
Skyframe.KEY = "1520,7" -- shared/Metro.LANDMARKS' key ("<u line>,<j>")
Skyframe.BU, Skyframe.BV = 1710, 11890 -- the block's middle (city u, v)
Skyframe.YAW = -3 * math.pi / 4 -- shared/Metro.YAW
Skyframe.STREET_Y = 21 -- shared/Metro.Y
Skyframe.G = 21.5 -- the yard's gravel top
Skyframe.FH = 14 -- floor to floor
Skyframe.SLABS = 24 -- floors 1..24 are poured concrete; above them bare steel
Skyframe.TOP = 40 -- the steel's top floor
Skyframe.CORE_TOP = 42 -- the concrete core leads the steel by two floors
Skyframe.HALF = 48 -- the frame's outer column lines (a, l = +-48)
Skyframe.FENCE = 163 -- the hoarding, out from the middle
Skyframe.REACH = 9 -- studs (3D) from a checkpoint or prompt that count as at it
Skyframe.FAR = 4500 -- the silhouette is drawn within this
Skyframe.NEAR = 620 -- the whole site (everything but the fine detail) within this
Skyframe.FINE = 110 -- the fine detail within this of the player (by floor bands)
Skyframe.BAND = 3 -- floors to a fine band

local G, FH = Skyframe.G, Skyframe.FH
local HALF = Skyframe.HALF
local HALF_PI = math.pi / 2

function Skyframe.floorY(k: number): number
	return G + 0.6 + FH * k
end
local floorY = Skyframe.floorY

local COS, SIN = math.cos(Skyframe.YAW), math.sin(Skyframe.YAW)
-- Site (a, l) to the world (x, z), and back.
function Skyframe.toWorld(a: number, l: number): (number, number)
	local u, v = Skyframe.BU + a, Skyframe.BV + l
	return u * COS + v * SIN, -u * SIN + v * COS
end
function Skyframe.toSite(x: number, z: number): (number, number)
	local u, v = x * COS - z * SIN, x * SIN + z * COS
	return u - Skyframe.BU, v - Skyframe.BV
end

-- ---------------------------------------------------------------------------------------------
-- Maths.

local function rotY(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rotX(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function rotZ(a: number): Mat
	local c, s = math.cos(a), math.sin(a)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
local function mul(a: Mat, b: Mat): Mat
	local o = table.create(9, 0)
	for i = 0, 2 do
		for j = 0, 2 do
			o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7]
		end
	end
	return o
end
local function ypr(yaw: number?, pitch: number?, roll: number?): Mat
	local m = rotY(yaw or 0)
	if pitch and pitch ~= 0 then
		m = mul(m, rotX(pitch))
	end
	if roll and roll ~= 0 then
		m = mul(m, rotZ(roll))
	end
	return m
end
Skyframe.ypr = ypr

local function hash(a: number, b: number, c: number?): number
	local n = bit32.bxor((a * 73856093) % 4294967296, (b * 19349663) % 4294967296, ((c or 0) * 83492791) % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
Skyframe.hash = hash

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A piece in site space: its middle at (a, y, l) (y the world's), its size w along a, h up, d
-- along l; o: more fields (ry, rx, rz turn the piece itself in site space).
local function put(list: { Piece }, n: string, s: string, a: number, y: number, l: number, w: number, h: number, d: number, c: string, m: string, o: { [string]: any }?): Piece
	local x, z = Skyframe.toWorld(a, l)
	local p: Piece = { n = n, s = s, x = x, y = y, z = z, w = w, h = h, d = d, c = c, m = m }
	local ry, rx, rz = 0, 0, 0
	if o then
		for k, v in o do
			if k == "ry" then
				ry = v
			elseif k == "rx" then
				rx = v
			elseif k == "rz" then
				rz = v
			else
				p[k] = v
			end
		end
	end
	p.r = ypr(Skyframe.YAW + ry, rx, rz)
	p.a, p.l = a, l
	table.insert(list, p)
	return p
end
Skyframe.put = put

-- A box from corner to corner (site space; y the world's).
local function box(list: { Piece }, n: string, a0: number, a1: number, y0: number, y1: number, l0: number, l1: number, c: string, m: string, o: { [string]: any }?): Piece
	return put(list, n, "Block", (a0 + a1) / 2, (y0 + y1) / 2, (l0 + l1) / 2, math.abs(a1 - a0), math.abs(y1 - y0), math.abs(l1 - l0), c, m, o)
end

-- A rod from p to q (site space, y the world's): a cylinder (round) or a block (square), of
-- thickness r.
local function rod(list: { Piece }, n: string, a0: number, y0: number, l0: number, a1: number, y1: number, l1: number, r: number, c: string, m: string, o: { [string]: any }?, square: boolean?): Piece?
	local da, dy, dl = a1 - a0, y1 - y0, l1 - l0
	local len = math.sqrt(da * da + dy * dy + dl * dl)
	if len < 0.05 then
		return nil
	end
	-- Turn the X axis onto the rod: yaw about y, then roll about z (CFrame.Angles(0, yaw, 0) *
	-- CFrame.Angles(0, 0, roll) takes X to (cos roll cos yaw, sin roll, -cos roll sin yaw)).
	local flat = math.sqrt(da * da + dl * dl)
	local yaw = math.atan2(-dl, da)
	local roll = math.atan2(dy, flat)
	local oo: { [string]: any } = { ry = yaw, rz = roll }
	if o then
		for k, v in o do
			oo[k] = v
		end
	end
	return put(list, n, if square then "Block" else "Cylinder", (a0 + a1) / 2, (y0 + y1) / 2, (l0 + l1) / 2, len, r, r, c, m, oo)
end

-- ---------------------------------------------------------------------------------------------
-- Colours.

local STEEL = "#b4492f" -- red-oxide primer
local STEEL_DARK = "#8a3824"
local GALV = "#9ba4ac" -- galvanised scaffold, rails
local GALV_DARK = "#6d757c"
local CONCRETE = "#bdb8ae"
local CONCRETE_DARK = "#9d988f"
local CONCRETE_NEW = "#cfcac0"
local BOARD = "#b98b4e" -- scaffold boards
local BOARD_DARK = "#8e6a3a"
local PLY = "#c9a46a"
local YELLOW = "#f2c230" -- crane, hoist
local YELLOW_DARK = "#c99a12"
local ORANGE = "#ff7a1a" -- safety mesh
local BARRIER = "#ffd23f"
local NAVY = "#1d3556" -- hoarding
local NAVY_DARK = "#142640"
local GRAVEL = "#8f877b"
local MUD = "#6f6253"
local GLASS = "#7fb3d1"
local BLACK = "#1c1d20"
local WHITE = "#f2f1ec"
local RED = "#d23a2a"
local GREEN = "#3f8f4d"
local REBAR = "#6b4a3a"

-- ---------------------------------------------------------------------------------------------
-- The frame: columns, beams, slabs, the core.

-- The column lines each way, and the core (a concrete box, the lifts' and stairs' shaft).
local LINES = { -48, -24, 24, 48 }
Skyframe.LINES = LINES
local CORE = 12 -- the core's walls: a, l within +-CORE
Skyframe.CORE = CORE
local BEAM_W = 2.0 -- a beam's top flange (what you walk on)
local BEAM_D = 1.6 -- its depth
Skyframe.BEAM_W = BEAM_W

-- A steel I-beam along a (from a0 to a1 at line l) or along l (from l0 to l1 at line a), its top
-- at y. solid: you walk on it.
local function ibeam(list: { Piece }, alongA: boolean, s0: number, s1: number, at: number, y: number, fine: boolean?)
	local len = math.abs(s1 - s0)
	local mid = (s0 + s1) / 2
	local function part(n: string, dy: number, h: number, wide: number, solid: boolean)
		if alongA then
			put(list, n, "Block", mid, y - dy, at, len, h, wide, STEEL, "Metal", { solid = solid })
		else
			put(list, n, "Block", at, y - dy, mid, wide, h, len, STEEL, "Metal", { solid = solid })
		end
	end
	part("BeamTop", 0.15, 0.3, BEAM_W, true)
	part("BeamWeb", 0.3 + (BEAM_D - 0.6) / 2, BEAM_D - 0.6, 0.35, true)
	part("BeamFoot", BEAM_D - 0.15, 0.3, BEAM_W, true)
	-- The bolted end plates and their bolts (fine: only near you).
	if fine ~= false then
		for _, e in { s0, s1 } do
			local inward = if e == s0 then 1 else -1
			local ea = e + inward * 0.9
			for _, side in { -1, 1 } do
				local off = side * 0.3
				if alongA then
					put(list, "Cleat", "Block", ea, y - BEAM_D / 2, at + off, 1.2, BEAM_D - 0.7, 0.12, STEEL_DARK, "Metal", { tier = "fine" })
				else
					put(list, "Cleat", "Block", at + off, y - BEAM_D / 2, ea, 0.12, BEAM_D - 0.7, 1.2, STEEL_DARK, "Metal", { tier = "fine" })
				end
			end
			for k = 0, 1 do
				local by = y - 0.55 - k * 0.5
				if alongA then
					put(list, "Bolt", "Cylinder", ea, by, at, 0.28, 0.32, 0.32, GALV_DARK, "Metal", { tier = "fine", ry = HALF_PI, d = 0.95 })
				else
					put(list, "Bolt", "Cylinder", at, by, ea, 0.95, 0.32, 0.32, GALV_DARK, "Metal", { tier = "fine" })
				end
			end
		end
	end
end
Skyframe.ibeam = ibeam

-- A steel H column at (a, l) from y0 to y1.
local function hcolumn(list: { Piece }, a: number, l: number, y0: number, y1: number)
	local h = y1 - y0
	local y = (y0 + y1) / 2
	put(list, "Column", "Block", a, y, l - 0.85, 2.0, h, 0.3, STEEL, "Metal", { solid = true })
	put(list, "Column", "Block", a, y, l + 0.85, 2.0, h, 0.3, STEEL, "Metal", { solid = true })
	put(list, "Column", "Block", a, y, l, 0.35, h, 1.4, STEEL, "Metal", { solid = true })
end

-- Which beams are missing on a steel floor (the gaps the climb crosses), by "<k>:<a|l>:<line>:<s0>".
-- Set by the route below.
local MISSING: { [string]: boolean } = {}
local function beamKey(k: number, alongA: boolean, at: number, s0: number): string
	return `{k}:{if alongA then "a" else "l"}:{at}:{s0}`
end

-- The spans of a line: column to column (and the infill lines to the core).
local SPANS = { { -48, -24 }, { -24, 24 }, { 24, 48 } }
local INFILL = { { -48, -CORE }, { CORE, 48 } }

-- Concrete slab of floor k with holes (site rects { a0, a1, l0, l1 }), as few boxes as cover it.
local function slab(list: { Piece }, k: number, holes: { { number } }, edge: number?)
	local E = edge or (HALF + 1.5)
	local as, ls = { -E, E }, { -E, E }
	for _, h in holes do
		table.insert(as, math.clamp(h[1], -E, E))
		table.insert(as, math.clamp(h[2], -E, E))
		table.insert(ls, math.clamp(h[3], -E, E))
		table.insert(ls, math.clamp(h[4], -E, E))
	end
	table.sort(as)
	table.sort(ls)
	local function uniq(t: { number }): { number }
		local o = {}
		for _, v in t do
			if #o == 0 or math.abs(v - o[#o]) > 0.01 then
				table.insert(o, v)
			end
		end
		return o
	end
	as, ls = uniq(as), uniq(ls)
	local function inHole(a: number, l: number): boolean
		for _, h in holes do
			if a > h[1] and a < h[2] and l > h[3] and l < h[4] then
				return true
			end
		end
		return false
	end
	local y = floorY(k)
	-- Rows of cells along a, merged where they run on unbroken.
	for j = 1, #ls - 1 do
		local l0, l1 = ls[j], ls[j + 1]
		local run: number? = nil
		for i = 1, #as do
			local filled = i < #as and not inHole((as[i] + as[i + 1]) / 2, (l0 + l1) / 2)
			if filled and not run then
				run = as[i]
			elseif not filled and run then
				box(list, "Slab", run, as[i], y - 1.2, y, l0, l1, CONCRETE, "Concrete", { solid = true })
				run = nil
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Ladders, hoists, the route's pieces.

-- A ladder: an unseen climbable truss with a real ladder drawn on its face (rails, rungs, a cage
-- of hoops above head height). (a, l): the truss's middle; (fa, fl): the way out to where you
-- climb from (one of the axes); y0 to y1: its foot and top (the top level with what you step off
-- onto behind it).
-- exit: where you step off at the top if not behind it (site a, l: rungs up a wall come out
-- through a hatch beside you); then the truss runs on 1.6 past the top so you can step across.
export type Ladder = { a: number, l: number, fa: number, fl: number, y0: number, y1: number, exit: { number }? }
Skyframe.LADDERS = {} :: { Ladder }
local function ladder(list: { Piece }, a: number, l: number, fa: number, fl: number, y0: number, y1: number, cage: boolean?, exit: { number }?)
	table.insert(Skyframe.LADDERS, { a = a, l = l, fa = fa, fl = fl, y0 = y0, y1 = y1, exit = exit })
	local top = if exit then y1 + 1.6 else y1
	put(list, "Ladder", "Truss", a, (y0 + top) / 2, l, 2, top - y0, 2, GALV, "Metal", { t = 1, solid = true })
	-- The rails either side (they run up past the top, to hold on to), the rungs a foot apart.
	local ca, cl = a + fa * 1.05, l + fl * 1.05
	local sa, sl = fl, fa -- across the ladder
	for _, side in { -1, 1 } do
		put(list, "LadderRail", "Block", ca + sa * side * 0.85, (y0 + y1 + 3.4) / 2, cl + sl * side * 0.85, 0.22 + math.abs(fa) * 0.0, y1 + 3.4 - y0, 0.22, YELLOW, "Metal")
	end
	local y = y0 + 1
	while y < y1 - 0.2 do
		put(list, "Rung", "Block", ca, y, cl, if fa ~= 0 then 0.2 else 1.7, 0.2, if fa ~= 0 then 1.7 else 0.2, GALV_DARK, "Metal", { tier = "fine" })
		y += 1
	end
	if cage and y1 - y0 > 12 then
		-- Hoops round you from 8 up, joined by flat bars.
		local hy = y0 + 8
		while hy < y1 + 2 do
			for _, q in { { -1.2, 0 }, { 1.2, 0 } } do
				local ha, hl = ca + fa * 1.3 + sa * q[1], cl + fl * 1.3 + sl * q[1]
				put(list, "Hoop", "Block", ha, hy, hl, if fa ~= 0 then 2.6 else 0.15, 0.15, if fa ~= 0 then 0.15 else 2.6, YELLOW, "Metal", { tier = "fine" })
			end
			put(list, "Hoop", "Block", ca + fa * 2.6, hy, cl + fl * 2.6, if fa ~= 0 then 0.15 else 2.6, 0.15, if fa ~= 0 then 2.6 else 0.15, YELLOW, "Metal", { tier = "fine" })
			hy += 3
		end
		for _, q in { { -1.25, 1.3 }, { 1.25, 1.3 }, { 0, 2.6 } } do
			put(list, "CageBar", "Block", ca + fa * q[2] + sa * q[1], (y0 + 8 + y1 + 2) / 2, cl + fl * q[2] + sl * q[1], 0.12, y1 + 2 - y0 - 8, 0.12, YELLOW, "Metal", { tier = "fine" })
		end
	end
end

-- A moving thing on the server's clock: a platform (w across a, d along l) whose top goes from
-- (a0, y0, l0) to (a1, y1, l1): waits `wait` seconds, travels `travel`, waits, travels back.
-- open: the sides with no rail (where you get on and off: "-a", "+a", "-l", "+l").
export type Mover = { id: string, kind: string, a0: number, y0: number, l0: number, a1: number, y1: number, l1: number, w: number, d: number, wait: number, travel: number, phase: number, key: boolean?, open: { string }? }
Skyframe.MOVERS = {} :: { Mover }
local MOVER_BY: { [string]: Mover } = {}
local function mover(m: Mover): Mover
	table.insert(Skyframe.MOVERS, m)
	MOVER_BY[m.id] = m
	return m
end
-- How far along its run (0 = start, 1 = end) a mover is at t, and whether it's waiting.
function Skyframe.moverK(m: Mover, t: number): (number, boolean)
	local period = 2 * (m.wait + m.travel)
	local s = (t + m.phase) % period
	if s < m.wait then
		return 0, true
	end
	s -= m.wait
	if s < m.travel then
		return smooth(s / m.travel), false
	end
	s -= m.travel
	if s < m.wait then
		return 1, true
	end
	s -= m.wait
	return 1 - smooth(s / m.travel), false
end
-- Its platform's top middle at t (site a, world y, site l).
function Skyframe.moverAt(m: Mover, t: number): (number, number, number)
	local k = Skyframe.moverK(m, t)
	return m.a0 + (m.a1 - m.a0) * k, m.y0 + (m.y1 - m.y0) * k, m.l0 + (m.l1 - m.l0) * k
end
function Skyframe.mover(id: string): Mover?
	return MOVER_BY[id]
end

-- The loose planks (shake, then drop away when stood on; back after a few seconds).
Skyframe.CRUMBLES = {} :: { { id: string, a: number, l: number, y: number, w: number, d: number } }

-- Checkpoints, in order: where you stand to light one, and where a fall puts you back. yaw: the
-- world yaw to face when put back (Roblox's: 0 looks along -z).
export type Spot = { x: number, y: number, z: number, a: number, l: number, yaw: number, name: string }
local function spot(a: number, y: number, l: number, fa: number, fl: number, name: string): Spot
	local x, z = Skyframe.toWorld(a, l)
	local x2, z2 = Skyframe.toWorld(a + fa, l + fl)
	return { x = x, y = y + 3.2, z = z, a = a, l = l, yaw = math.atan2(-(x2 - x), -(z2 - z)), name = name }
end
Skyframe.spot = spot

-- ---------------------------------------------------------------------------------------------
-- The route (stage by stage), as data; the pieces for it are made in Skyframe.pieces().

-- 0: the yard. The loose hoarding panel on Spruce Ave (the -a side), and the site office.
Skyframe.GAP = { a = -Skyframe.FENCE, l = 57, w = 8 } -- the loose panel's opening (along l)
-- The cabins: two stacked, out past the scaffold (-l), their +a end level with its -a end; a
-- board bridge from their roof down onto the scaffold's second lift.
local CAB = { a0 = -74, a1 = -50, l0 = -75, l1 = -65, h = 9 }
Skyframe.CAB = CAB
-- The foreman's desk in the upper cabin (the hoist key on it).
Skyframe.DESK = { a = CAB.a0 + 8.5, l = CAB.l0 + 5, y = G + CAB.h + 0.4 }
-- The scaffold on the frame's -l face: lifts every 7 studs up to Floor 4.
local SCAF = { a0 = -57, a1 = 57, l0 = -58.5, l1 = -50.5, lift = 7 }
Skyframe.SCAF = SCAF
local function liftY(n: number): number
	return G + 0.6 + SCAF.lift * n
end
Skyframe.liftY = liftY

-- The checkpoints.
Skyframe.CHECKS = {
	spot(Skyframe.GAP.a + 10, G, Skyframe.GAP.l, 1, 0, "The yard"),
	spot(-38, floorY(4), -40, 1, 0, "Floor 4"),
	spot(0, floorY(12), 42, 0, 1, "Floor 12"),
	spot(0, floorY(24), 44, 0, -1, "Floor 24"),
	spot(18, floorY(32), -42, 1, 0, "Floor 32"),
	spot(-14, floorY(40), 40, 1, 0, "Floor 40"),
	spot(68, floorY(43), -3, -1, 0, "The crane"),
} :: { Spot }

-- The hoist: a cage on the frame's +l face, Floor 12 to Floor 24 (the key turns it on).
local HOIST = mover({ id = "hoist", kind = "hoist", a0 = 0, y0 = floorY(12), l0 = 56, a1 = 0, y1 = floorY(24), l1 = 56, w = 10, d = 12, wait = 8, travel = 14, phase = 0, key = true })
Skyframe.HOIST = HOIST
-- Its key switch on Floor 12, by the landing.
Skyframe.SWITCH = { a = 7.5, l = 46.5, y = floorY(12) }

-- Sal's safe (Kegan's "every secret a real challenge" pick, 2026-12-21): the hoist key isn't on the
-- desk any more. Sal's whiteboard says it's locked in the safe on Floor 12, under the core's F12
-- sign, and that the code is the numbers Sal boxed in orange paint on Floors 4, 8 and 12 (in that
-- order). Other painted numbers on those floors aren't boxed. A wrong code jams the dials for JAM
-- seconds (server/Skyframe keeps the clock and marks SAFE_KEY, which the switch's step needs).
Skyframe.SAFE = { a = 0, l = CORE + 1.3, y = floorY(12), w = 3, h = 4.2, d = 2.6 }
Skyframe.CODE = { 7, 2, 9 }
Skyframe.SAFE_KEY = "sky.safe"
Skyframe.SAFE_NEAR = 7 -- studs from the safe's front to turn its dials
Skyframe.JAM = 60
function Skyframe.opens(digits: { number }): boolean
	for i, d in Skyframe.CODE do
		if digits[i] ~= d then
			return false
		end
	end
	return #digits == #Skyframe.CODE
end
-- The painted numbers: on a concrete column's case, face +l or -l (fl), at floor k. boxed: Sal's.
Skyframe.MARKS = {
	{ k = 4, a = -24, l = 24, fl = -1, text = "7", boxed = true },
	{ k = 4, a = 24, l = -24, fl = -1, text = "4" },
	{ k = 4, a = -24, l = -24, fl = 1, text = "2400" },
	{ k = 8, a = 24, l = 24, fl = 1, text = "2", boxed = true },
	{ k = 8, a = -24, l = -24, fl = -1, text = "6" },
	{ k = 8, a = -24, l = 24, fl = 1, text = "BAY C" },
	{ k = 12, a = -24, l = -24, fl = -1, text = "9", boxed = true },
	{ k = 12, a = 24, l = -24, fl = 1, text = "1" },
	{ k = 12, a = 24, l = 24, fl = -1, text = "NO" },
} :: { { k: number, a: number, l: number, fl: number, text: string, boxed: boolean? } }

-- The wind on the bare steel (the same pick): gusts on the server's clock, every PERIOD seconds,
-- blowing BLOW seconds one way (one of four, a new one each gust); the flags whip WARN seconds
-- before. Anyone out on Floors 24 to 40 and not tucked in by a column or the core is shoved along
-- at SPEED studs a second (client/Skyframe): get to a column when the flags whip.
Skyframe.GUST = { period = 15, warn = 3, blow = 2.6, speed = 7 }
local GUST_DIRS = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
-- At server time t: "calm", "warn" or "blow", the way it blows (site da, dl), and how hard
-- (0..1: eases in and out over the blow).
function Skyframe.gust(t: number): (string, number, number, number)
	local g = Skyframe.GUST
	local n = math.floor(t / g.period)
	local s = t - n * g.period
	local d = GUST_DIRS[1 + math.floor(hash(n, 7, 3) * 4) % 4]
	local blowAt = g.period - g.blow
	if s >= blowAt then
		local k = (s - blowAt) / g.blow
		return "blow", d[1], d[2], math.sin(math.pi * k) ^ 0.5
	elseif s >= blowAt - g.warn then
		return "warn", d[1], d[2], 0
	end
	return "calm", d[1], d[2], 0
end
-- Whether feet at (a, y, l) are out where the wind gets them: on Floors 24 to 40, within the frame.
function Skyframe.windy(a: number, y: number, l: number): boolean
	return y > floorY(24) - 0.5 and y < floorY(40) + 12 and math.abs(a) <= HALF + 5 and math.abs(l) <= HALF + 5
end
-- Whether (a, l) is tucked in: by a column (on its plate) or round the core (its decks).
function Skyframe.sheltered(a: number, l: number): boolean
	if math.abs(a) <= CORE + 5.5 and math.abs(l) <= CORE + 5.5 then
		return true
	end
	for _, ca in LINES do
		for _, cl in LINES do
			if math.abs(a - ca) <= 3 and math.abs(l - cl) <= 3 then
				return true
			end
		end
	end
	return false
end
-- The flags that warn of a gust: on a pole lashed to a column (site a, l, the pole's foot y).
Skyframe.FLAGS = {} :: { { a: number, l: number, y: number } }
Skyframe.FLAG_POLE = 9 -- the pole's height
-- The pennant's three strips: out from the pole (middle), how tall.
Skyframe.FLAG_SEGS = { { s = 1.2, h = 4.2 }, { s = 3.6, h = 3.1 }, { s = 6.0, h = 1.9 } }
Skyframe.FLAG_SEG = 2.4 -- each strip's length

-- The cab, at the slewing deck's side, and the prize chest in it.
local SLEW_Y = floorY(43)
Skyframe.SLEW_Y = SLEW_Y
local MAST = { a = 72, l = 0, half = 4 }
Skyframe.MAST = MAST
local CABIN = { a0 = 60, a1 = 68, l0 = 7.5, l1 = 14.5, h = 7.5 }
Skyframe.CABIN = CABIN
Skyframe.CHEST = { a = 64.5, l = 13.3, y = SLEW_Y + 0.6 }

-- ---------------------------------------------------------------------------------------------
-- The yard and the hoarding.

local function yard(out: { Piece }, far: { Piece })
	local F = Skyframe.FENCE
	-- Gravel over the block, a muddy track to the gate and round to the crane's base.
	box(out, "Gravel", -F - 3, F + 3, Skyframe.STREET_Y, G, -F - 3, F + 3, GRAVEL, "Pebble", { solid = true })
	box(out, "Track", -8, 8, G, G + 0.05, 62, F + 2, MUD, "Mud", { tier = "fine" })
	box(out, "Track", 8, 90, G, G + 0.05, 62, 76, MUD, "Mud", { tier = "fine" })
	-- The hoarding: navy plywood panels between posts, a printed band along the top, the vehicle
	-- gate on Hill St (+l), the loose panel on Spruce Ave (-a).
	local H = 9
	local gap = Skyframe.GAP
	local function run(alongA: boolean, at: number, s0: number, s1: number, side: number)
		local s = s0
		local n = 0
		while s < s1 - 0.01 do
			local e = math.min(s1, s + 8)
			n += 1
			local mid = (s + e) / 2
			local skip = false
			-- The loose panel: hangs open, swung in on its one bolt left (at the opening's +l end).
			if not alongA and at == -F and mid > gap.l - gap.w / 2 and mid < gap.l + gap.w / 2 then
				skip = true
				local ha, hl = at, e
				local da, dl = math.sin(1.31), -math.cos(1.31) -- (swung in 75 degrees)
				put(out, "LoosePanel", "Block", ha + da * 4.1, G + H / 2 - 0.4, hl + dl * 4.1, 0.5, H - 0.8, 8, NAVY, "WoodPlanks", { ry = math.atan2(da, dl), solid = true })
				put(out, "PanelBolt", "Cylinder", ha + 0.3, G + H - 1.2, hl - 0.2, 0.5, 0.3, 0.3, GALV_DARK, "Metal", { tier = "fine" })
				put(out, "PanelSign", "Block", ha + da * 4.1 + dl * 0.29, G + 4.2, hl + dl * 4.1 - da * 0.29, 0.06, 2.8, 4, WHITE, "SmoothPlastic", { ry = math.atan2(da, dl), text = "KEEP\nOUT", textFace = "Right", tc = RED, tier = "fine" })
			end
			if not skip then
				if alongA then
					put(out, "Hoarding", "Block", mid, G + H / 2, at, e - s, H, 0.5, NAVY, "WoodPlanks", { solid = true })
				else
					put(out, "Hoarding", "Block", at, G + H / 2, mid, 0.5, H, e - s, NAVY, "WoodPlanks", { solid = true })
				end
				-- The printed band (the finished tower's name and a skyline), on the street side.
				local band = if n % 2 == 0 then "VELORA SKYFRAME" else "60 FLOORS OF SKY"
				local face = if alongA then (if side > 0 then "Back" else "Front") else (if side > 0 then "Right" else "Left")
				if alongA then
					put(out, "HoardBand", "Block", mid, G + H - 1.4, at + side * 0.3, e - s, 2.4, 0.1, YELLOW, "SmoothPlastic", { text = band, textFace = face, tc = NAVY_DARK })
				else
					put(out, "HoardBand", "Block", at + side * 0.3, G + H - 1.4, mid, 0.1, 2.4, e - s, YELLOW, "SmoothPlastic", { text = band, textFace = face, tc = NAVY_DARK })
				end
				if n % 6 == 3 then
					local warn = if n % 12 == 3 then "DANGER\nKEEP OUT" else "HARD HATS\nMUST BE WORN"
					if alongA then
						put(out, "KeepOut", "Block", mid, G + 4.4, at + side * 0.32, 3.4, 3.4, 0.08, WHITE, "SmoothPlastic", { text = warn, textFace = face, tc = RED, tier = "fine" })
					else
						put(out, "KeepOut", "Block", at + side * 0.32, G + 4.4, mid, 0.08, 3.4, 3.4, WHITE, "SmoothPlastic", { text = warn, textFace = face, tc = RED, tier = "fine" })
					end
				end
			end
			-- A post at each joint.
			if alongA then
				put(out, "HoardPost", "Block", s, G + H / 2 + 0.3, at - side * 0.45, 0.6, H + 0.6, 0.6, NAVY_DARK, "Wood", { tier = "fine" })
			else
				put(out, "HoardPost", "Block", at - side * 0.45, G + H / 2 + 0.3, s, 0.6, H + 0.6, 0.6, NAVY_DARK, "Wood", { tier = "fine" })
			end
			s = e
		end
	end
	run(true, -F, -F, F, -1)
	run(false, F, -F, F, 1)
	run(false, -F, -F, F, -1)
	-- The +l side: hoarding either side of the gate (a 20 wide, chained shut).
	run(true, F, -F, -10, 1)
	run(true, F, 10, F, 1)
	for _, s in { -1, 1 } do
		-- (A leaf: a tube frame round a mesh panel, a mid rail.)
		local a0, a1 = math.min(0, s * 10), math.max(0, s * 10)
		box(out, "GateLeaf", a0, a1, G + 0.4, G + 0.7, F - 0.15, F + 0.15, GALV, "Metal", { solid = true })
		box(out, "GateLeaf", a0, a1, G + 7.9, G + 8.4, F - 0.15, F + 0.15, GALV, "Metal", { solid = true })
		box(out, "GateLeaf", a0 + 4.85, a0 + 5.15, G + 0.7, G + 7.9, F - 0.12, F + 0.12, GALV, "Metal", { tier = "fine" })
		box(out, "GateLeaf", a0, a1, G + 4.1, G + 4.4, F - 0.12, F + 0.12, GALV, "Metal", { tier = "fine" })
		box(out, "GateStile", a0, a0 + 0.3, G + 0.4, G + 8.4, F - 0.15, F + 0.15, GALV, "Metal", { solid = true })
		box(out, "GateStile", a1 - 0.3, a1, G + 0.4, G + 8.4, F - 0.15, F + 0.15, GALV, "Metal", { solid = true })
		box(out, "GateMesh", a0 + 0.3, a1 - 0.3, G + 0.7, G + 7.9, F - 0.04, F + 0.04, GALV_DARK, "Fabric", { t = 0.35, solid = true })
		put(out, "GatePost", "Block", s * 10.3, G + 4.8, F, 0.6, 9.6, 0.6, GALV_DARK, "Metal")
	end
	put(out, "GateChain", "Block", 0, G + 4.2, F + 0.35, 1.6, 1.0, 0.2, "#4a4d52", "Metal", { tier = "fine" })
	put(out, "GatePadlock", "Block", 0, G + 3.5, F + 0.45, 0.6, 0.7, 0.3, "#c8a032", "Metal", { tier = "fine" })
	put(out, "GateSign", "Block", -5, G + 5.6, F + 0.2, 6, 2.4, 0.1, WHITE, "SmoothPlastic", { text = "SITE CLOSED", textFace = "Back", tc = RED })
	-- Far: the hoarding as four low walls.
	box(far, "Hoarding", -F, F, G, G + H, -F - 0.25, -F + 0.25, NAVY, "WoodPlanks")
	box(far, "Hoarding", -F, F, G, G + H, F - 0.25, F + 0.25, NAVY, "WoodPlanks")
	box(far, "Hoarding", -F - 0.25, -F + 0.25, G, G + H, -F, F, NAVY, "WoodPlanks")
	box(far, "Hoarding", F - 0.25, F + 0.25, G, G + H, -F, F, NAVY, "WoodPlanks")
end

-- The site office: two portable cabins stacked, a steel stair up the yard side, the roof ladder
-- on the +a end, the board bridge from the roof onto the scaffold.
local function cabins(out: { Piece })
	local C = CAB
	local h = C.h
	-- Doors (a ranges) in the +l wall: the welfare cabin's and the office's.
	local DOORS = { { C.a0 + 12, C.a0 + 15.5 }, { C.a0 + 4, C.a0 + 7.5 } }
	for k = 0, 1 do
		local y0 = G + k * h
		local col = if k == 0 then "#e4e1d8" else "#dcd8cc"
		box(out, "CabinFloor", C.a0, C.a1, y0, y0 + 0.4, C.l0, C.l1, "#6f6a63", "DiamondPlate", { solid = true })
		box(out, "CabinRoof", C.a0, C.a1, y0 + h - 0.4, y0 + h, C.l0, C.l1, col, "CorrodedMetal", { solid = true })
		box(out, "CabinWall", C.a0, C.a1, y0 + 0.4, y0 + h - 0.4, C.l0, C.l0 + 0.3, col, "CorrodedMetal", { solid = true })
		local door = DOORS[k + 1]
		box(out, "CabinWall", C.a0, door[1], y0 + 0.4, y0 + h - 0.4, C.l1 - 0.3, C.l1, col, "CorrodedMetal", { solid = true })
		box(out, "CabinWall", door[2], C.a1, y0 + 0.4, y0 + h - 0.4, C.l1 - 0.3, C.l1, col, "CorrodedMetal", { solid = true })
		box(out, "CabinWall", door[1], door[2], y0 + 7.4, y0 + h - 0.4, C.l1 - 0.3, C.l1, col, "CorrodedMetal", { solid = true })
		box(out, "CabinWall", C.a0, C.a0 + 0.3, y0 + 0.4, y0 + h - 0.4, C.l0 + 0.3, C.l1 - 0.3, col, "CorrodedMetal", { solid = true })
		box(out, "CabinWall", C.a1 - 0.3, C.a1, y0 + 0.4, y0 + h - 0.4, C.l0 + 0.3, C.l1 - 0.3, col, "CorrodedMetal", { solid = true })
		-- Corrugation ribs on the long walls (fine), corner castings.
		local a = C.a0 + 1.5
		while a < C.a1 - 1 do
			if not (a > door[1] - 0.4 and a < door[2] + 0.4) and not (a > door[2] + 1.5 and a < door[2] + 6.5) and not (a > door[1] - 6.5 and a < door[1] - 1.5) then
				put(out, "Rib", "Block", a, y0 + h / 2, C.l1 + 0.06, 0.25, h - 1.2, 0.12, "#c9c5b8", "CorrodedMetal", { tier = "fine" })
			end
			put(out, "Rib", "Block", a, y0 + h / 2, C.l0 - 0.06, 0.25, h - 1.2, 0.12, "#c9c5b8", "CorrodedMetal", { tier = "fine" })
			a += 2
		end
		for _, ca in { C.a0, C.a1 } do
			for _, cl in { C.l0, C.l1 } do
				put(out, "Casting", "Block", ca, y0 + (h - 0.42) / 2, cl, 0.7, h - 0.42, 0.7, "#4c4f54", "Metal", { tier = "fine" })
			end
		end
		-- Windows either side of the door.
		for _, wa in { door[1] - 4, door[2] + 4 } do
			if wa > C.a0 + 2 and wa < C.a1 - 2 then
				put(out, "CabinWindow", "Block", wa, y0 + 5, C.l1 + 0.05, 4, 2.6, 0.1, "#9cc6dc", "Glass", { t = 0.35 })
				put(out, "WindowBars", "Block", wa, y0 + 5, C.l1 + 0.12, 4.2, 0.15, 0.1, "#5e6266", "Metal", { tier = "fine" })
			end
		end
		-- The door, opened out against the wall.
		put(out, "CabinDoor", "Block", door[1] - 1.7, y0 + 3.8, C.l1 + 0.25, 3.4, 6.8, 0.25, "#7a8a95", "Metal")
		put(out, "DoorSign", "Block", (door[1] + door[2]) / 2, y0 + 8.0, C.l1 + 0.06, 3.4, 0.9, 0.08, WHITE, "SmoothPlastic", { text = if k == 1 then "SITE OFFICE" else "WELFARE", textFace = "Back", tc = NAVY_DARK, tier = "fine" })
	end
	-- The stair up the +l side to the office door: it climbs toward -a, a landing at the top.
	local top = G + h
	local d = DOORS[2]
	box(out, "Landing", d[1] - 1, d[2] + 2.5, top - 0.3, top + 0.4, C.l1, C.l1 + 4, GALV, "DiamondPlate", { solid = true })
	local steps = 13
	local s0, s1 = C.a1 - 2, d[2] + 2.5 -- the stair's foot and head (along a)
	for i = 1, steps do
		local t = i / (steps + 1)
		local y = G + (top + 0.4 - G) * t
		local a = s0 + (s1 - s0) * t
		box(out, "Step", a - 0.8, a + 0.8, y - 0.3, y, C.l1 + 0.3, C.l1 + 3.7, GALV, "DiamondPlate", { solid = true })
	end
	for _, sl in { C.l1 + 0.2, C.l1 + 3.8 } do
		rod(out, "Stringer", s0, G, sl, s1, top + 0.4, sl, 0.3, GALV_DARK, "Metal", nil, true)
	end
	rod(out, "StairRail", s0 + 0.5, G + 3.6, C.l1 + 4, s1, top + 3.8, C.l1 + 4, 0.25, YELLOW, "Metal")
	rod(out, "StairRail", s1, top + 3.8, C.l1 + 4, d[1] - 1, top + 3.8, C.l1 + 4, 0.25, YELLOW, "Metal")
	for i = 0, 2 do
		local t = i / 2
		put(out, "RailPost", "Block", s0 + 0.5 + (s1 - s0 - 0.5) * t, G + (top + 0.4 - G) * t + 1.9, C.l1 + 4, 0.2, 3.8, 0.2, YELLOW, "Metal")
	end
	-- The roof ladder on the +a end (from the yard), and the board bridge from the roof's +l edge
	-- down onto the scaffold's second lift.
	ladder(out, C.a1 + 1, C.l0 + 3, 1, 0, G, top + h, true)
	do
		local y0, y1 = top + h, liftY(2)
		local l0, l1 = C.l1, SCAF.l0 + 0.5
		rod(out, "Bridge", -55, y0 - 0.15, l0 - 0.5, -55, y1 - 0.15, l1 + 1.5, 0.3, BOARD, "WoodPlanks", { solid = true, d = 2.4 }, true)
		rod(out, "Bridge", -53, y0 - 0.15, l0 - 0.5, -53, y1 - 0.15, l1 + 1.5, 0.3, BOARD, "WoodPlanks", { solid = true, d = 2.4 }, true)
	end
	-- Inside the office: the foreman's desk and the HOIST KEY, plans, hard hats, a kettle.
	local dk = Skyframe.DESK
	local fy = top + 0.4
	box(out, "Desk", dk.a - 2.6, dk.a + 2.6, fy + 2.4, fy + 2.7, dk.l - 1.6, dk.l + 1.6, "#8c6a4a", "Wood", { solid = true })
	for _, q in { { -2.3, -1.3 }, { 2.3, -1.3 }, { -2.3, 1.3 }, { 2.3, 1.3 } } do
		put(out, "DeskLeg", "Block", dk.a + q[1], fy + 1.2, dk.l + q[2], 0.25, 2.4, 0.25, "#5c5f63", "Metal")
	end
	put(out, "Plans", "Block", dk.a - 0.8, fy + 2.73, dk.l - 0.2, 2.6, 0.06, 1.8, "#e8edf2", "SmoothPlastic", { ry = 0.12 })
	put(out, "PlansLines", "Block", dk.a - 0.8, fy + 2.765, dk.l - 0.2, 2.2, 0.01, 1.4, "#3a6ea5", "SmoothPlastic", { ry = 0.12, tier = "fine" })
	-- (No key on it now: Sal locked it in the safe on Floor 12. An empty key hook and a sticky note.)
	put(out, "StickyNote", "Block", dk.a + 1.5, fy + 2.72, dk.l + 0.5, 0.9, 0.04, 0.9, "#ffe066", "SmoothPlastic", { ry = -0.2 })
	put(out, "Mug", "Cylinder", dk.a + 1.9, fy + 3.0, dk.l - 1.0, 0.6, 0.5, 0.5, WHITE, "SmoothPlastic", { rz = HALF_PI, tier = "fine" })
	put(out, "Chair", "Block", dk.a, fy + 1.5, dk.l - 2.4, 1.8, 0.3, 1.8, BLACK, "Fabric", { tier = "fine" })
	put(out, "ChairBack", "Block", dk.a, fy + 2.8, dk.l - 3.2, 1.8, 2.4, 0.3, BLACK, "Fabric", { tier = "fine" })
	put(out, "ChairPost", "Cylinder", dk.a, fy + 0.675, dk.l - 2.4, 1.35, 0.3, 0.3, "#4a4d52", "Metal", { rz = HALF_PI, tier = "fine" })
	-- The whiteboard: the foreman's last note (the way on; clear of the kettle's shelf).
	put(out, "Whiteboard", "Block", C.a0 + 13.8, fy + 4.6, C.l0 + 0.42, 8, 3.6, 0.15, WHITE, "SmoothPlastic", { text = "SITE SHUT TILL FURTHER NOTICE\nHOIST KEY: MY SAFE ON 12, UNDER THE F12 SIGN\nSAFE CODE: MY BOXED NUMBERS ON 4, 8, 12\nROOF LADDER + BOARD TO THE SCAFFOLD\nLUNCH IN THE CRANE CAB - SAL", textFace = "Back", tc = "#1f3f8a", font = "hand" })
	put(out, "BoardFrame", "Block", C.a0 + 13.8, fy + 4.6, C.l0 + 0.34, 8.3, 3.9, 0.05, GALV, "Metal", { tier = "fine" })
	-- Hard hats on their hooks, hi-vis vests, a filing cabinet, a kettle on a shelf.
	for i = 0, 3 do
		local ha = C.a0 + 1.5 + i * 1.6
		put(out, "Hook", "Block", ha, fy + 5.6, C.l0 + 0.55, 0.15, 0.15, 0.5, GALV_DARK, "Metal", { tier = "fine" })
		put(out, "HardHat", "Egg", ha, fy + 5.95, C.l0 + 0.95, 1.2, 0.7, 1.2, if i % 2 == 0 then "#ffd23f" else WHITE, "SmoothPlastic", { tier = "fine" })
		put(out, "Vest", "Block", ha, fy + 4.4, C.l0 + 0.38, 1.1, 1.8, 0.15, "#d7ff3a", "Fabric", { tier = "fine" })
	end
	box(out, "Cabinet", C.a1 - 2.3, C.a1 - 0.3, fy, fy + 4.2, C.l0 + 0.3, C.l0 + 2.3, "#7a8186", "Metal", { solid = true })
	for i = 0, 2 do
		put(out, "Drawer", "Block", C.a1 - 1.3, fy + 0.8 + i * 1.3, C.l0 + 2.33, 1.6, 1.0, 0.05, "#8f979c", "Metal", { tier = "fine" })
	end
	box(out, "Shelf", C.a1 - 6, C.a1 - 3.6, fy + 3.6, fy + 3.8, C.l0 + 0.3, C.l0 + 1.5, "#8c6a4a", "Wood", { tier = "fine" })
	put(out, "Kettle", "Cylinder", C.a1 - 4.8, fy + 4.25, C.l0 + 0.9, 0.9, 0.9, 0.9, "#c4c9cc", "Metal", { rz = HALF_PI, tier = "fine" })
	put(out, "OfficeLight", "Block", (C.a0 + C.a1) / 2, top + h - 0.5, (C.l0 + C.l1) / 2, 6, 0.2, 1, "#fff6dc", "Neon", { light = { colour = "#ffe9c2", range = 16, brightness = 0.6 } })
	-- The welfare cabin below: a table, benches, lockers.
	local ma = C.a0 + 9
	box(out, "MessTable", ma - 3, ma + 3, G + 2.6, G + 2.9, C.l0 + 3, C.l0 + 7, "#9c8b74", "Wood", { solid = true })
	box(out, "Bench", ma - 3, ma + 3, G + 1.5, G + 1.8, C.l0 + 1.4, C.l0 + 2.4, "#6f655a", "Wood", { tier = "fine" })
	box(out, "Bench", ma - 3, ma + 3, G + 1.5, G + 1.8, C.l0 + 7.6, C.l0 + 8.6, "#6f655a", "Wood", { tier = "fine" })
	for _, qa in { -2.6, 2.6 } do
		for _, ql in { 3.4, 6.6 } do
			box(out, "TableLeg", ma + qa - 0.15, ma + qa + 0.15, G + 0.4, G + 2.6, C.l0 + ql - 0.15, C.l0 + ql + 0.15, "#4a4d52", "Metal")
		end
		for _, ql in { 1.9, 8.1 } do
			box(out, "BenchLeg", ma + qa - 0.15, ma + qa + 0.15, G + 0.4, G + 1.5, C.l0 + ql - 0.15, C.l0 + ql + 0.15, "#4a4d52", "Metal", { tier = "fine" })
		end
	end
	for i = 0, 3 do
		box(out, "Locker", C.a1 - 7 + i * 1.6, C.a1 - 5.6 + i * 1.6, G + 0.4, G + 6.4, C.l0 + 0.3, C.l0 + 1.5, "#5c7d96", "Metal", { tier = "fine" })
	end
end

-- Yard dressing: an excavator, a mixer, skips, rebar, pipes, pallets, portaloos, floodlights,
-- the generator, cones and barriers. (Kept off the route's run from the gap to the cabins.)
local function yardProps(out: { Piece })
	-- Portaloos.
	for i = 0, 2 do
		local a = -150 + i * 5
		box(out, "Portaloo", a - 2, a + 2, G, G + 8, 130, 134, if i == 1 then "#2f7d4a" else "#3a6fb0", "Plastic", { solid = true })
		put(out, "LooRoof", "Block", a, G + 8.2, 132, 4.4, 0.4, 4.4, WHITE, "Plastic", { tier = "fine" })
		put(out, "LooDoor", "Block", a, G + 3.8, 129.9, 3.2, 6.8, 0.1, WHITE, "Plastic", { tier = "fine", text = "WC", textFace = "Front", tc = BLACK })
	end
	-- Skips.
	for i, q in { { 110, -120 }, { 130, -120 } } do
		box(out, "Skip", q[1] - 6, q[1] + 6, G, G + 5, q[2] - 3.5, q[2] + 3.5, if i == 1 then "#e0a21a" else "#2f6b9a", "Metal", { solid = true })
		box(out, "Rubble", q[1] - 5.6, q[1] + 5.6, G + 4.6, G + 5.4, q[2] - 3, q[2] + 3, "#8a8174", "Slate", { tier = "fine" })
	end
	-- Rebar bundles and pipe stacks on timber bearers.
	for i = 0, 4 do
		local l = -147 + i * 5
		for b = 0, 4 do
			put(out, "Rebar", "Cylinder", 100, G + 0.875 + (b % 2) * 0.287, l + b * 0.2 - 0.4, 30, 0.35, 0.35, REBAR, "Metal", { tier = "fine" })
		end
		box(out, "Bearer", 88, 89, G, G + 0.7, l - 2, l + 2, "#7a5a3a", "Wood")
		box(out, "Bearer", 111, 112, G, G + 0.7, l - 2, l + 2, "#7a5a3a", "Wood")
	end
	for i = 0, 5 do
		put(out, "Pipe", "Cylinder", 130, G + 1.6 + math.floor(i / 3) * 2.2, -95 + (i % 3) * 2.4, 20, 2.2, 2.2, "#6c7a86", "Metal", { solid = true })
	end
	for _, a in { 123, 137 } do
		box(out, "Bearer", a - 0.5, a + 0.5, G, G + 0.55, -97, -88.4, "#7a5a3a", "Wood")
		-- (Chocks against the outer pipes, so they don't roll off.)
		for _, l in { -96.55, -88.85 } do
			box(out, "Chock", a - 0.4, a + 0.4, G + 0.5, G + 1.3, l - 0.4, l + 0.4, "#7a5a3a", "Wood", { tier = "fine" })
		end
	end
	-- Pallets of blocks and bags round the frame's foot.
	for i = 0, 7 do
		local a = -100 + (i % 4) * 7
		local l = 90 + math.floor(i / 4) * 7
		box(out, "Pallet", a - 2.4, a + 2.4, G, G + 0.6, l - 2.4, l + 2.4, "#a37c4c", "WoodPlanks", { solid = true })
		box(out, "Blocks", a - 2.2, a + 2.2, G + 0.6, G + 3.2, l - 2.2, l + 2.2, if i % 3 == 0 then "#c7c1b6" else "#9a4f3a", if i % 3 == 0 then "Concrete" else "Brick", { solid = true })
	end
	-- The excavator, parked with its bucket down.
	do
		local a, l = 120, 40
		box(out, "Tracks", a - 6, a + 6, G, G + 2.4, l - 5, l - 2.4, BLACK, "Rubber", { solid = true })
		box(out, "Tracks", a - 6, a + 6, G, G + 2.4, l + 2.4, l + 5, BLACK, "Rubber", { solid = true })
		box(out, "Body", a - 4.5, a + 4.5, G + 2.4, G + 6.4, l - 4, l + 4, YELLOW, "SmoothPlastic", { solid = true })
		box(out, "ExCab", a - 4.4, a - 0.4, G + 6.4, G + 10.4, l - 3.9, l - 0.4, YELLOW, "SmoothPlastic", { solid = true })
		box(out, "ExGlass", a - 4.45, a - 0.5, G + 7.2, G + 10.0, l - 3.8, l - 0.5, "#4f6c7c", "Glass", { t = 0.3, tier = "fine" })
		rod(out, "Boom", a - 2, G + 6, l + 1.5, a - 12, G + 13, l + 1.5, 1.6, YELLOW, "SmoothPlastic", nil, true)
		rod(out, "Stick", a - 12, G + 13, l + 1.5, a - 17, G + 2.5, l + 1.5, 1.2, YELLOW, "SmoothPlastic", nil, true)
		box(out, "Bucket", a - 19.5, a - 16, G, G + 2.8, l - 0.5, l + 3.5, "#4a4d52", "Metal", { solid = true })
		put(out, "Counterweight", "Block", a + 4.9, G + 4.4, l, 1, 3.6, 7.6, "#3b3d41", "Metal", { tier = "fine" })
	end
	-- The concrete mixer truck by the gate.
	do
		local a, l = 30, 120
		box(out, "MixerChassis", a - 4, a + 4, G + 1.2, G + 2.4, l - 13, l + 9, "#33363a", "Metal", { solid = true })
		box(out, "MixerCab", a - 4, a + 4, G + 2.4, G + 8.5, l + 3, l + 9, WHITE, "SmoothPlastic", { solid = true })
		box(out, "MixerWind", a - 3.6, a + 3.6, G + 5.5, G + 8, l + 8.95, l + 9.05, "#4f6c7c", "Glass", { t = 0.3, tier = "fine" })
		put(out, "Drum", "Egg", a, G + 6.4, l - 5, 7, 7, 15, "#e86a2a", "SmoothPlastic", { solid = true, rx = 0.18 })
		put(out, "DrumStripe", "Egg", a, G + 6.4, l - 5, 7.1, 7.1, 4, WHITE, "SmoothPlastic", { rx = 0.18, tier = "fine" })
		for _, wl in { -11, -7, 6 } do
			for _, s in { -1, 1 } do
				put(out, "Wheel", "Cylinder", a + s * 3.9, G + 1.5, l + wl, 1.2, 3, 3, BLACK, "Rubber")
			end
		end
		rod(out, "Chute", a, G + 4.2, l - 12.5, a, G + 2.8, l - 17, 0.9, "#9aa3ab", "Metal")
	end
	-- The generator (dead: the site's power is off, bar the cab's light on its own battery).
	box(out, "Generator", 40, 52, G, G + 5, -120, -114, "#2f7d4a", "Metal", { solid = true })
	put(out, "GenSign", "Block", 46, G + 3.4, -113.95, 4, 1, 0.08, WHITE, "SmoothPlastic", { text = "OUT OF FUEL", textFace = "Back", tc = RED, tier = "fine" })
	-- Floodlight masts at two corners (off, bar a dim one).
	for i, q in { { -140, -140 }, { 140, 140 } } do
		put(out, "LightMast", "Cylinder", q[1], G + 12, q[2], 24, 0.6, 0.6, GALV, "Metal", { rz = HALF_PI, solid = true })
		box(out, "LightBase", q[1] - 2, q[1] + 2, G, G + 1.2, q[2] - 2, q[2] + 2, "#e0a21a", "Metal", { solid = true })
		box(out, "LampBar", q[1] - 1.9, q[1] + 1.9, G + 23.8, G + 24.0, q[2] - 0.15, q[2] + 0.15, GALV, "Metal", { tier = "fine" })
		for k = -1, 1 do
			put(out, "Floodlamp", "Block", q[1] + k * 1.2, G + 24.4, q[2], 1, 0.8, 0.5, "#3b3d41", "Metal", { tier = "fine", light = if i == 1 and k == 0 then { colour = "#fff1d6", range = 40, brightness = 0.5 } else nil })
		end
	end
	-- Cones and water-filled barriers by the track.
	for i = 0, 5 do
		local l = 70 + i * 13
		put(out, "Cone", "Wedge", 10, G + 0.8, l, 0.9, 1.6, 0.9, ORANGE, "Plastic", { tier = "fine" })
		box(out, "Barrier", -16, -12, G, G + 2.8, l - 3, l + 3, if i % 2 == 0 then RED else WHITE, "Plastic", { solid = true })
	end
	-- The site board by the gate (inside, facing in): who was building it.
	put(out, "SiteBoard", "Block", -30, G + 6.5, 150, 14, 7, 0.3, NAVY, "SmoothPlastic", { text = "VELORA SKYFRAME\nA 60 STOREY TOWER\nTOPPING OUT: SOON", textFace = "Front", solid = true })
	put(out, "SiteBoardPost", "Block", -36, G + 2.5, 150.4, 0.5, 5, 0.5, GALV, "Metal")
	put(out, "SiteBoardPost", "Block", -24, G + 2.5, 150.4, 0.5, 5, 0.5, GALV, "Metal")
end

-- ---------------------------------------------------------------------------------------------
-- The building.

-- Floors 1 to 3 are glazed (the curtain wall had started); floors 4 to 24 open with edge
-- barriers (gaps where the scaffold and the hoist land).
local BARRIER_GAPS: { [number]: { { any } } } = {
	[4] = { { "l", -1, -45, -35 } },
	[12] = { { "l", 1, -5.5, 5.5 } },
	[24] = { { "l", 1, -5.5, 5.5 } },
}

local function barriers(out: { Piece }, k: number)
	local y = floorY(k)
	local E = HALF + 1
	for _, side in { { "a", -1 }, { "a", 1 }, { "l", -1 }, { "l", 1 } } do
		local at = side[2] * E
		-- The runs between the gaps: one rail, one mesh, one foot each (posts every 8, fine).
		local runs = { { -E, E } }
		for _, g in BARRIER_GAPS[k] or {} do
			if g[1] == side[1] and g[2] == side[2] then
				local nxt = {}
				for _, r in runs do
					if g[3] > r[1] then
						table.insert(nxt, { r[1], math.min(r[2], g[3]) })
					end
					if g[4] < r[2] then
						table.insert(nxt, { math.max(r[1], g[4]), r[2] })
					end
				end
				runs = nxt
			end
		end
		for _, r in runs do
			local s, e = r[1], r[2]
			if e - s < 0.5 then
				continue
			end
			if side[1] == "l" then
				box(out, "EdgeRail", s, e, y + 3.4, y + 3.7, at - 0.12, at + 0.12, BARRIER, "Metal", { solid = true })
				box(out, "EdgeMesh", s + 0.2, e - 0.2, y + 0.5, y + 3.4, at - 0.04, at + 0.04, ORANGE, "Fabric", { t = 0.25, solid = true })
				box(out, "EdgeFoot", s, e, y, y + 0.5, at - 0.15, at + 0.15, BARRIER, "Metal", { solid = true })
			else
				box(out, "EdgeRail", at - 0.12, at + 0.12, y + 3.4, y + 3.7, s, e, BARRIER, "Metal", { solid = true })
				box(out, "EdgeMesh", at - 0.04, at + 0.04, y + 0.5, y + 3.4, s + 0.2, e - 0.2, ORANGE, "Fabric", { t = 0.25, solid = true })
				box(out, "EdgeFoot", at - 0.15, at + 0.15, y, y + 0.5, s, e, BARRIER, "Metal", { solid = true })
			end
			local q = s
			while q <= e + 0.01 do
				local qa, ql = if side[1] == "l" then q else at, if side[1] == "l" then at else q
				local inCol = false
				for _, la in LINES do
					for _, ll in LINES do
						if math.abs(qa - la) < 1.7 and math.abs(ql - ll) < 1.7 then
							inCol = true
						end
					end
				end
				if inCol then
					q += 8
					continue
				end
				if side[1] == "l" then
					put(out, "EdgePost", "Block", math.clamp(q, s + 0.15, e - 0.15), y + 1.85, at, 0.3, 3.7, 0.3, BARRIER, "Metal", { tier = "fine" })
				else
					put(out, "EdgePost", "Block", at, y + 1.85, math.clamp(q, s + 0.15, e - 0.15), 0.3, 3.7, 0.3, BARRIER, "Metal", { tier = "fine" })
				end
				q += 8
			end
		end
	end
end

-- The glass of floors 1-3 (and the ground floor's shopfront-to-be, left boarded).
local function curtain(out: { Piece }, k: number)
	local y0, y1 = floorY(k), floorY(k + 1) - 1.2
	local E = HALF + 1.3
	for _, side in { { "a", -1 }, { "a", 1 }, { "l", -1 }, { "l", 1 } } do
		local at = side[2] * E
		for b = 1, 3 do
			local s0, s1 = SPANS[b][1], SPANS[b][2]
			-- Panels 6 wide between mullions.
			local n = math.max(1, math.floor((s1 - s0) / 6 + 0.5))
			for q = 0, n - 1 do
				local a0 = s0 + (s1 - s0) * q / n
				local a1 = s0 + (s1 - s0) * (q + 1) / n
				local boarded = k == 0
				-- (0.16 thick: at 0.2 its outer face was flush with the corner columns' casing.)
				if side[1] == "l" then
					box(out, if boarded then "Boarding" else "Glass", a0 + 0.1, a1 - 0.1, y0, y1, at - 0.08, at + 0.08, if boarded then PLY else GLASS, if boarded then "WoodPlanks" else "Glass", { t = if boarded then nil else 0.35, solid = true })
					box(out, "Mullion", a0 - 0.15, a0 + 0.15, y0 + 0.02, y1 - 0.02, at - 0.25, at + 0.25, "#5c646b", "Metal", { tier = "fine" })
				else
					box(out, if boarded then "Boarding" else "Glass", at - 0.08, at + 0.08, y0, y1, a0 + 0.1, a1 - 0.1, if boarded then PLY else GLASS, if boarded then "WoodPlanks" else "Glass", { t = if boarded then nil else 0.35, solid = true })
					box(out, "Mullion", at - 0.25, at + 0.25, y0 + 0.02, y1 - 0.02, a0 - 0.15, a0 + 0.15, "#5c646b", "Metal", { tier = "fine" })
				end
			end
		end
	end
end

-- Builders' clutter on a concrete floor: pallets of blocks, plasterboard, cable drums, rebar
-- cages, props (acrow props holding up the slab above), buckets, a wheelbarrow. Kept off `keep`
-- (site rects: the route's way across).
local function clutter(out: { Piece }, k: number, keep: { { number } }, n: number)
	local y = floorY(k)
	-- (Each thing placed joins `keep`, so nothing lands on top of another.)
	local taken: { { number } } = table.clone(keep)
	local function free(a: number, l: number, r: number): boolean
		if math.abs(a) < CORE + r + 1 and math.abs(l) < CORE + r + 1 then
			return false
		end
		if math.abs(a) > HALF - r - 1 or math.abs(l) > HALF - r - 1 then
			return false
		end
		for _, q in taken do
			if a + r > q[1] and a - r < q[2] and l + r > q[3] and l - r < q[4] then
				return false
			end
		end
		-- (Clear of the columns.)
		for _, ca in LINES do
			for _, cl in LINES do
				if math.abs(a - ca) < r + 2 and math.abs(l - cl) < r + 2 then
					return false
				end
			end
		end
		return true
	end
	local function clear(a: number, l: number, r: number): boolean
		if free(a, l, r) then
			table.insert(taken, { a - r - 0.5, a + r + 0.5, l - r - 0.5, l + r + 0.5 })
			return true
		end
		return false
	end
	local made = 0
	local tries = 0
	while made < n and tries < n * 12 do
		tries += 1
		local a = -44 + 88 * hash(k, tries, 1)
		local l = -44 + 88 * hash(k, tries, 2)
		local kind = math.floor(hash(k, tries, 3) * 12)
		if kind == 0 and clear(a, l, 3) then
			box(out, "Pallet", a - 2.4, a + 2.4, y, y + 0.6, l - 2.4, l + 2.4, "#a37c4c", "WoodPlanks", { solid = true })
			box(out, "Blocks", a - 2.2, a + 2.2, y + 0.6, y + 2, l - 2.2, l + 2.2, "#c7c1b6", "Concrete", { solid = true })
			-- (Some of the top course gone already; the joints between the blocks.)
			for q = 0, 3 do
				if hash(k * 7 + tries, q, 5) < 0.7 then
					local qa, ql = a - 1.1 + (q % 2) * 2.2, l - 1.1 + math.floor(q / 2) * 2.2
					box(out, "Blocks", qa - 1.06, qa + 1.06, y + 2, y + 2.7, ql - 1.06, ql + 1.06, "#d0cabf", "Concrete", { solid = true })
				end
			end
			for q = 0, 1 do
				box(out, "BlockJoint", a - 2.22, a + 2.22, y + 1.28, y + 1.33, l - 2.22, l + 2.22, "#8f897e", "SmoothPlastic", { tier = "fine" })
				box(out, "BlockJoint", a - 0.75 + q * 1.5, a - 0.7 + q * 1.5, y + 0.6, y + 1.96, l - 2.22, l + 2.22, "#8f897e", "SmoothPlastic", { tier = "fine" })
			end
			made += 1
		elseif kind == 1 and clear(a, l, 4) then
			for b = 0, 2 do
				box(out, "Plasterboard", a - 4, a + 4, y + b * 0.5, y + b * 0.5 + 0.45, l - 2, l + 2, "#e9e6df", "SmoothPlastic", { solid = true })
			end
			made += 1
		elseif kind == 2 and clear(a, l, 2) then
			-- (Two wooden flanges with the cable wound between them, a hub each side.)
			local turn = hash(k, tries, 4) * math.pi
			local ax, az = math.cos(turn), -math.sin(turn)
			for _, sd in { -1, 1 } do
				put(out, "CableDrum", "Cylinder", a + ax * sd * 0.95, y + 2, l + az * sd * 0.95, 0.3, 4, 4, "#8a5a32", "Wood", { solid = true, ry = turn })
				put(out, "DrumHub", "Cylinder", a + ax * sd * 1.12, y + 2, l + az * sd * 1.12, 0.12, 1.1, 1.1, "#5f3d22", "Wood", { ry = turn, tier = "fine" })
			end
			put(out, "Cable", "Cylinder", a, y + 2, l, 1.6, 3.1, 3.1, if tries % 2 == 0 then BLACK else "#c2562b", "Rubber", { ry = turn })
			made += 1
		elseif kind == 3 and clear(a, l, 3) then
			-- A rebar cage laid flat.
			for r = 0, 3 do
				put(out, "Rebar", "Cylinder", a, y + 0.4 + (r % 2) * 1.4, l - 1 + math.floor(r / 2) * 2, 8, 0.25, 0.25, REBAR, "Metal", { tier = "fine" })
			end
			for r = 0, 4 do
				box(out, "Link", a - 3.6 + r * 1.8, a - 3.4 + r * 1.8, y, y + 1.9, l - 1.2, l + 1.2, REBAR, "Metal", { tier = "fine" })
			end
			made += 1
		elseif kind == 4 and clear(a, l, 1) then
			-- Acrow props, holding the slab above while it cures.
			local top = floorY(k + 1) - 1.2
			put(out, "Prop", "Cylinder", a, (y + top) / 2, l, top - y, 0.35, 0.35, "#d24b2a", "Metal", { rz = HALF_PI, solid = true })
			box(out, "PropFoot", a - 0.6, a + 0.6, y, y + 0.15, l - 0.6, l + 0.6, GALV_DARK, "Metal", { tier = "fine" })
			box(out, "PropHead", a - 0.6, a + 0.6, top - 0.15, top, l - 0.6, l + 0.6, GALV_DARK, "Metal", { tier = "fine" })
			made += 1
		elseif kind == 5 and clear(a, l, 2) then
			-- A wheelbarrow, buckets.
			box(out, "Barrow", a - 1.2, a + 1.2, y + 1, y + 2.2, l - 1.8, l + 1.2, "#2f7d4a", "Metal", { solid = true })
			put(out, "BarrowWheel", "Cylinder", a, y + 0.6, l + 1.8, 0.4, 1.2, 1.2, BLACK, "Rubber")
			for _, sd in { -1, 1 } do
				rod(out, "BarrowArm", a + sd * 0.7, y + 1.1, l - 3, a + sd * 0.25, y + 0.6, l + 1.8, 0.16, "#3b3d41", "Metal", { tier = "fine" }, true)
				box(out, "BarrowLeg", a + sd * 0.7 - 0.08, a + sd * 0.7 + 0.08, y, y + 1.05, l - 1.6, l - 1.44, "#3b3d41", "Metal")
			end
			put(out, "Bucket", "Cylinder", a + 2.4, y + 0.6, l - 1, 1.2, 1.1, 1.1, "#1f1f22", "Plastic", { rz = HALF_PI, tier = "fine" })
			made += 1
		elseif kind == 6 and clear(a, l, 2) then
			-- A tool chest on castors, its drawers, a hammer left on top.
			box(out, "ToolChest", a - 1.7, a + 1.7, y + 0.5, y + 3.3, l - 0.9, l + 0.9, "#b8352b", "Metal", { solid = true })
			box(out, "ChestTop", a - 1.8, a + 1.8, y + 3.3, y + 3.45, l - 1, l + 1, "#2b2d31", "Rubber")
			for q = 0, 3 do
				box(out, "ChestDrawer", a - 1.5, a + 1.5, y + 0.75 + q * 0.63, y + 1.27 + q * 0.63, l - 0.98, l - 0.9, "#d0473b", "Metal", { tier = "fine" })
				box(out, "ChestPull", a - 0.7, a + 0.7, y + 1.05 + q * 0.63, y + 1.15 + q * 0.63, l - 1.06, l - 0.98, "#d5d9dc", "Metal", { tier = "fine" })
			end
			for _, ca in { -1.4, 1.4 } do
				for _, cl in { -0.7, 0.7 } do
					put(out, "Castor", "Cylinder", a + ca, y + 0.25, l + cl, 0.3, 0.5, 0.5, BLACK, "Rubber", { tier = "fine" })
				end
			end
			rod(out, "HammerHandle", a - 0.9, y + 3.53, l - 0.2, a + 0.5, y + 3.53, l + 0.3, 0.14, "#c08a4a", "Wood", { tier = "fine" }, true)
			box(out, "HammerHead", a + 0.4, a + 0.75, y + 3.45, y + 3.75, l - 0.1, l + 0.7, "#5a5e63", "Metal", { tier = "fine" })
			made += 1
		elseif kind == 7 and clear(a, l, 3) then
			-- Bricks on a pallet under a blue tarp, strapped down, the front corner bare.
			box(out, "Pallet", a - 2.4, a + 2.4, y, y + 0.6, l - 1.9, l + 1.9, "#a37c4c", "WoodPlanks", { solid = true })
			box(out, "BrickStack", a - 2.1, a + 2.1, y + 0.6, y + 3.4, l - 1.6, l + 1.6, "#9a4f3a", "Brick", { solid = true })
			box(out, "Tarp", a - 1.2, a + 2.22, y + 1.7, y + 3.52, l - 1.72, l + 1.72, "#2f6fb0", "Fabric")
			box(out, "TarpHem", a - 1.3, a + 2.3, y + 1.55, y + 1.72, l - 1.8, l + 1.8, "#255a90", "Fabric", { tier = "fine" })
			for _, q in { 0, 1.4 } do
				box(out, "TarpStrap", a + q - 0.12, a + q + 0.12, y + 0.6, y + 3.56, l - 1.8, l + 1.8, "#e0b13a", "Fabric", { tier = "fine" })
			end
			made += 1
		elseif kind == 8 and clear(a, l, 3) then
			-- Bags of cement, laid crosswise, one split; a shovel leaning on them.
			for r = 0, 2 do
				for q = 0, if r == 2 then 1 else 2 do
					local along = r % 2 == 0
					local off = (q - (if r == 2 then 0.5 else 1)) * 1.35
					box(out, "CementBag", a - (if along then 0.62 else 1.95) + (if along then off else 0), a + (if along then 0.62 else 1.95) + (if along then off else 0), y + r * 0.55, y + r * 0.55 + 0.52, l - (if along then 1.95 else 0.62) + (if along then 0 else off), l + (if along then 1.95 else 0.62) + (if along then 0 else off), if (q + r) % 2 == 0 then "#cfc4ab" else "#c3b799", "Fabric", { solid = true })
				end
			end
			put(out, "CementSpill", "Cylinder", a + 2.5, y + 0.03, l + 0.4, 0.06, 1.8, 1.8, "#b5b2aa", "Sand", { rz = HALF_PI, tier = "fine" })
			rod(out, "ShovelHandle", a - 2.9, y + 0.8, l, a - 1.9, y + 4.2, l, 0.18, "#c08a4a", "Wood", nil, true)
			box(out, "ShovelBlade", a - 3.3, a - 2.7, y + 0.02, y + 0.95, l - 0.42, l + 0.42, "#5a5e63", "Metal")
			made += 1
		elseif kind == 9 and clear(a, l, 2) then
			-- A step ladder, open, a paint tin on its top.
			for _, sd in { -1, 1 } do
				rod(out, "StepRail", a - 1.5, y, l + sd * 1, a, y + 6, l + sd * 0.7, 0.24, "#e0a52e", "Metal", { solid = true })
				rod(out, "StepBack", a + 1.5, y, l + sd * 1, a, y + 6, l + sd * 0.7, 0.18, "#c8cdd2", "Metal")
			end
			for q = 1, 5 do
				local f = q / 6
				box(out, "StepTread", a - 1.5 + 1.5 * f - 0.35, a - 1.5 + 1.5 * f + 0.35, y + 6 * f - 0.06, y + 6 * f + 0.06, l - 1 + 0.3 * f, l + 1 - 0.3 * f, "#c8cdd2", "Metal")
			end
			box(out, "StepTop", a - 0.6, a + 0.6, y + 6, y + 6.15, l - 0.8, l + 0.8, "#e0a52e", "Metal")
			put(out, "PaintTin", "Cylinder", a, y + 6.5, l, 0.7, 0.7, 0.7, "#d5d9dc", "Metal", { rz = HALF_PI, tier = "fine" })
			made += 1
		elseif kind == 10 and clear(a, l, 3) then
			-- A saw bench: trestles, a plank half cut, the blade, sawdust under it.
			box(out, "SawTable", a - 2.2, a + 2.2, y + 2.7, y + 3, l - 1.2, l + 1.2, "#b9bec3", "Metal", { solid = true })
			for _, ca in { -2, 2 } do
				for _, cl in { -1, 1 } do
					rod(out, "SawLeg", a + ca * 1.05, y, l + cl * 1.1, a + ca * 0.9, y + 2.7, l + cl * 0.9, 0.2, "#3b3d41", "Metal")
				end
			end
			put(out, "SawBlade", "Cylinder", a + 0.3, y + 3, l, 0.06, 1.5, 1.5, "#e3e6e8", "Metal", { ry = HALF_PI })
			box(out, "SawGuard", a - 0.5, a + 1.1, y + 3.55, y + 3.95, l - 0.14, l + 0.14, "#e0a52e", "Plastic", { tier = "fine" })
			box(out, "SawPlank", a - 3.4, a + 0.2, y + 3, y + 3.16, l - 0.7, l + 0.7, "#c9a468", "WoodPlanks")
			put(out, "Sawdust", "Cylinder", a + 0.4, y + 0.04, l, 0.08, 3, 3, "#d9bd84", "Sand", { rz = HALF_PI, tier = "fine" })
			made += 1
		elseif kind == 11 and clear(a, l, 2) then
			-- Two cones and a coil of rope.
			for q = 0, 1 do
				local ca, cl = a - 1 + q * 1.7, l - 0.5 + q * 1.2
				box(out, "ConeFoot", ca - 0.6, ca + 0.6, y, y + 0.12, cl - 0.6, cl + 0.6, "#1f1f22", "Rubber")
				for r = 0, 3 do
					put(out, "Cone", "Cylinder", ca, y + 0.35 + r * 0.42, cl, 0.44, 0.9 - r * 0.2, 0.9 - r * 0.2, if r == 2 then "#f3f3f0" else "#ee6a24", "Plastic", { rz = HALF_PI })
				end
			end
			for r = 0, 2 do
				put(out, "RopeCoil", "Cylinder", a + 0.9, y + 0.14 + r * 0.22, l - 1.1, 0.24, 1.5 - r * 0.1, 1.5 - r * 0.1, if r % 2 == 0 then "#c8a878" else "#b8966a", "Fabric", { rz = HALF_PI, tier = "fine" })
			end
			made += 1
		end
	end
end

-- Floor numbers painted on the core (each floor, both sides you'd see) and on the columns.
local function floorMarks(out: { Piece }, k: number)
	local y = floorY(k) + 6
	for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local a, l = f[1] * (CORE + 0.06), f[2] * (CORE + 0.06)
		local face = if f[2] < 0 then "Front" elseif f[2] > 0 then "Back" elseif f[1] < 0 then "Left" else "Right"
		put(out, "FloorNo", "Block", a, y, l, if f[1] ~= 0 then 0.1 else 5, 3.2, if f[1] ~= 0 then 5 else 0.1, "#2b2c2f", "SmoothPlastic", { text = `F{k}`, textFace = face, tc = "#ffd23f" })
	end
end

-- ---------------------------------------------------------------------------------------------
-- Sal's safe, the painted numbers, the wind flags.

local SAFE_GREEN, SAFE_GREEN_LIGHT, BRASS = "#3b6650", "#47785e", "#d4ac2c"
local PAINT = "#ff6a1f" -- marking paint

-- The safe on Floor 12, its back to the core under the F12 sign, its door to +l. Its door and all
-- on it carry "safedoor" (client/Skyframe swings it open on its hinge, the -a edge); the key on
-- its shelf carries "key" (gone once taken).
local function safe(out: { Piece })
	local S = Skyframe.SAFE
	local y0, a0, a1 = S.y, S.a - S.w / 2, S.a + S.w / 2
	local l0 = S.l - S.d / 2
	local l1 = S.l + S.d / 2 - 0.2 -- the shell's front (the door stands proud of it)
	local top = y0 + S.h
	-- Feet, the shell (open to +l: back, sides, top, bottom), the shelf.
	for _, q in { { a0 + 0.3, l0 + 0.3 }, { a1 - 0.3, l0 + 0.3 }, { a0 + 0.3, l1 - 0.3 }, { a1 - 0.3, l1 - 0.3 } } do
		box(out, "SafeFoot", q[1] - 0.22, q[1] + 0.22, y0, y0 + 0.35, q[2] - 0.22, q[2] + 0.22, BLACK, "Metal")
	end
	box(out, "SafeBack", a0, a1, y0 + 0.35, top, l0, l0 + 0.4, SAFE_GREEN, "Metal", { solid = true })
	box(out, "SafeSide", a0, a0 + 0.3, y0 + 0.35, top, l0 + 0.4, l1, SAFE_GREEN, "Metal", { solid = true })
	box(out, "SafeSide", a1 - 0.3, a1, y0 + 0.35, top, l0 + 0.4, l1, SAFE_GREEN, "Metal", { solid = true })
	box(out, "SafeTop", a0 + 0.3, a1 - 0.3, top - 0.3, top, l0 + 0.4, l1, SAFE_GREEN, "Metal", { solid = true })
	box(out, "SafeBottom", a0 + 0.3, a1 - 0.3, y0 + 0.35, y0 + 0.7, l0 + 0.4, l1, SAFE_GREEN, "Metal", { solid = true })
	box(out, "SafeInside", a0 + 0.3, a1 - 0.3, y0 + 0.7, top - 0.3, l0 + 0.4, l0 + 0.45, "#1c2620", "Metal")
	box(out, "SafeShelf", a0 + 0.3, a1 - 0.3, y0 + 2.25, y0 + 2.35, l0 + 0.45, l1 - 0.1, "#1c2620", "Metal")
	-- A brass trim round the top edge, the hinges on the -a edge.
	box(out, "SafeTrim", a0 - 0.02, a1 + 0.02, top - 0.12, top + 0.02, l1 - 0.12, l1 + 0.02, BRASS, "Metal")
	for _, hy in { y0 + 1.3, y0 + 3.3 } do
		put(out, "SafeHinge", "Cylinder", a0 + 0.22, hy, l1 + 0.18, 0.6, 0.24, 0.24, "#22282a", "Metal", { rz = HALF_PI })
	end
	-- Inside: the hoist key (red tag) on the shelf, a bundle of notes and Sal's papers below.
	put(out, "HoistKey", "Block", S.a + 0.2, y0 + 2.42, S.l + 0.2, 0.9, 0.12, 0.35, "#ffcf3a", "Neon", { tag = "key" })
	put(out, "KeyTag", "Block", S.a - 0.5, y0 + 2.385, S.l + 0.25, 0.55, 0.05, 0.55, RED, "SmoothPlastic", { tag = "key" })
	box(out, "Notes", S.a - 0.9, S.a - 0.1, y0 + 0.7, y0 + 1.05, S.l - 0.4, S.l + 0.1, "#5e8f5a", "SmoothPlastic")
	box(out, "NoteBand", S.a - 0.55, S.a - 0.45, y0 + 0.7, y0 + 1.07, S.l - 0.42, S.l + 0.12, WHITE, "SmoothPlastic", { tier = "fine" })
	box(out, "Papers", S.a + 0.1, S.a + 1.0, y0 + 0.7, y0 + 0.9, S.l - 0.5, S.l + 0.3, "#e9e4d4", "SmoothPlastic", { ry = 0.1 })
	-- The door: a slab with a brass pinstripe, three numbered dials, the maker's plate, a spoked
	-- handle.
	local da0, da1 = a0 + 0.3, a1 - 0.3
	local dl0, dl1 = l1, l1 + 0.25
	local f = dl1 + 0.01
	local o = { tag = "safedoor" }
	box(out, "SafeDoor", da0, da1, y0 + 0.7, top - 0.3, dl0, dl1, SAFE_GREEN_LIGHT, "Metal", { solid = true, tag = "safedoor" })
	box(out, "SafeStripe", da0 + 0.15, da1 - 0.15, top - 0.5, top - 0.44, f, f + 0.02, BRASS, "Metal", o)
	box(out, "SafeStripe", da0 + 0.15, da1 - 0.15, y0 + 0.84, y0 + 0.9, f, f + 0.02, BRASS, "Metal", o)
	box(out, "SafeStripe", da0 + 0.15, da0 + 0.21, y0 + 0.84, top - 0.44, f, f + 0.02, BRASS, "Metal", o)
	box(out, "SafeStripe", da1 - 0.21, da1 - 0.15, y0 + 0.84, top - 0.44, f, f + 0.02, BRASS, "Metal", o)
	for i = -1, 1 do
		local ca, cy = S.a + i * 0.68, y0 + 3.15
		put(out, "SafeDial", "Cylinder", ca, cy, f + 0.09, 0.18, 0.6, 0.6, BRASS, "Metal", { ry = HALF_PI, tag = "safedoor" })
		put(out, "SafeKnob", "Cylinder", ca, cy, f + 0.25, 0.16, 0.3, 0.3, "#7a5f16", "Metal", { ry = HALF_PI, tag = "safedoor" })
		box(out, "SafeTick", ca - 0.03, ca + 0.03, cy + 0.32, cy + 0.42, f, f + 0.03, WHITE, "SmoothPlastic", o)
	end
	box(out, "SafePlate", S.a - 0.8, S.a + 0.8, y0 + 2.42, y0 + 2.78, f, f + 0.04, BRASS, "Metal", { tag = "safedoor", text = "IRONSIDE", textFace = "Back", tc = "#2a2210" })
	local hy = y0 + 1.52
	put(out, "SafeHub", "Cylinder", S.a, hy, f + 0.1, 0.2, 0.5, 0.5, "#c8ccd0", "Metal", { ry = HALF_PI, tag = "safedoor" })
	for j = 0, 2 do
		local th = HALF_PI + j * 2 * math.pi / 3
		local ca, cs = math.cos(th), math.sin(th)
		put(out, "SafeSpoke", "Block", S.a + ca * 0.38, hy + cs * 0.38, f + 0.22, 0.76, 0.12, 0.12, "#c8ccd0", "Metal", { rz = th, tag = "safedoor" })
		put(out, "SafeSpokeEnd", "Ball", S.a + ca * 0.76, hy + cs * 0.76, f + 0.22, 0.22, 0.22, 0.22, "#c8ccd0", "Metal", { tag = "safedoor" })
	end
end
-- The door's hinge (site a, l), for client/Skyframe.
function Skyframe.safeHinge(): (number, number)
	local S = Skyframe.SAFE
	return S.a - S.w / 2 + 0.3, S.l + S.d / 2 - 0.2 + 0.12
end

-- The numbers painted on the column cases (Sal's boxed ones, and the rest of the site's).
local function marks(out: { Piece })
	for i, m in Skyframe.MARKS do
		local y = floorY(m.k) + 4.6
		local l = m.l + m.fl * 1.43
		local face = if m.fl < 0 then "Front" else "Back"
		local w = if #m.text == 1 then 1.7 else 0.62 * #m.text + 0.4
		local tilt = (hash(i, m.k, 5) - 0.5) * 0.12
		put(out, "Painted", "Block", m.a, y, l, w, if #m.text == 1 then 1.75 else 1.3, 0.04, PAINT, "SmoothPlastic", { t = 1, rz = tilt, text = m.text, textFace = face, tc = PAINT, font = "hand" })
		if m.boxed then
			local bw, bh, th = w + 0.3, 2.05, 0.13
			local ol = l + m.fl * 0.02
			local c, s2 = math.cos(tilt), math.sin(tilt)
			local edges: { { number } } = { { 0, bh / 2, bw, th }, { 0, -bh / 2, bw, th }, { -bw / 2, 0, th, bh }, { bw / 2, 0, th, bh } }
			for _, e in edges do
				put(out, "PaintBox", "Block", m.a + e[1] * c - e[2] * s2, y + e[1] * s2 + e[2] * c, ol, e[3], e[4], 0.03, PAINT, "SmoothPlastic", { rz = tilt })
			end
		end
	end
end

-- The wind flags: a pole lashed to each corner column on every other floor from 26 to 40 (and two by the
-- hoist's landing on 24), a red and white pennant at its top (tag "flag:<i>:<strip>": the client
-- flies them with the wind).
local function flags(out: { Piece })
	table.clear(Skyframe.FLAGS)
	local spots: { { number } } = { { -24, HALF, 24 }, { 24, HALF, 24 } }
	for k = 26, 40, 2 do
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			table.insert(spots, { q[1] * HALF, q[2] * HALF, k })
		end
	end
	for i, sp in spots do
		local sa, sl = if sp[1] < 0 then -1 else 1, if sp[2] < 0 then -1 else 1
		local a, l, y = sp[1] - sa * 1.5, sp[2] - sl * 1.5, floorY(sp[3]) -- (inside the corner, seen from the floor)
		table.insert(Skyframe.FLAGS, { a = a, l = l, y = y })
		local top = y + Skyframe.FLAG_POLE
		put(out, "FlagPole", "Cylinder", a, (y + top) / 2, l, top - y, 0.22, 0.22, GALV, "Metal", { rz = HALF_PI })
		put(out, "FlagCap", "Ball", a, top + 0.1, l, 0.36, 0.36, 0.36, YELLOW, "Metal")
		for _, by in { y + 1.5, y + 4.5 } do
			box(out, "FlagLash", a - 0.16, a + 0.16, by - 0.12, by + 0.12, l - 0.16, l + 0.16, "#2b2c2f", "Fabric", { tier = "fine" })
		end
		for j, sg in Skyframe.FLAG_SEGS do
			put(out, "Pennant", "Block", a + sg.s, top - 0.2 - sg.h / 2, l, Skyframe.FLAG_SEG + 0.02, sg.h, 0.06, if j == 2 then "#ffffff" else "#ff2a1a", "SmoothPlastic", { tag = `flag:{i}:{j}` })
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The pieces.

local CACHE: { Piece }? = nil
local FAR_CACHE: { Piece }? = nil

local function build(): ({ Piece }, { Piece })
	local out: { Piece } = {}
	local far: { Piece } = {}
	table.clear(Skyframe.LADDERS)
	table.clear(Skyframe.CRUMBLES)

	yard(out, far)
	cabins(out)
	yardProps(out)

	local E = HALF + 1.5

	-- ---- The core: concrete to Floor 42, its climbing formwork on top ----------------------------
	do
		local top = floorY(Skyframe.CORE_TOP)
		box(out, "Core", -CORE, CORE, G, top, -CORE, CORE, CONCRETE_NEW, "Concrete", { solid = true })
		box(far, "Core", -CORE, CORE, G, top, -CORE, CORE, CONCRETE_NEW, "Concrete")
		-- The pour lines, a darker band every floor (fine).
		for k = 1, Skyframe.CORE_TOP do
			for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
				put(out, "PourLine", "Block", f[1] * (CORE + 0.03), floorY(k) - 1.25, f[2] * (CORE + 0.03), if f[1] ~= 0 then 0.06 else 24, 0.15, if f[1] ~= 0 then 24 else 0.06, CONCRETE_DARK, "Concrete", { tier = "fine" })
			end
		end
		-- The jump-form rig round its top: a deck all round, screens, a little crane of its own.
		local d0 = top - 4
		for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
			local a, l = f[1] * (CORE + 2.2), f[2] * (CORE + 2.2)
			put(out, "FormDeck", "Block", a, d0, l, if f[1] ~= 0 then 4 else 28.4, 0.4, if f[1] ~= 0 then 28.4 else 4, GALV, "DiamondPlate", { solid = true })
			put(out, "FormScreen", "Block", f[1] * (CORE + 4.3), top - 0.5, f[2] * (CORE + 4.3), if f[1] ~= 0 then 0.2 else 28.8, 7.4, if f[1] ~= 0 then 28.8 else 0.2, YELLOW, "Metal", { solid = true })
			put(out, "FormLogo", "Block", f[1] * (CORE + 4.42), top + 0.6, f[2] * (CORE + 4.42), if f[1] ~= 0 then 0.05 else 18, 2.8, if f[1] ~= 0 then 18 else 0.05, NAVY, "SmoothPlastic", { text = "SKYFRAME", textFace = if f[2] < 0 then "Front" elseif f[2] > 0 then "Back" elseif f[1] < 0 then "Left" else "Right" })
			put(far, "FormScreen", "Block", f[1] * (CORE + 4.3), top - 0.5, f[2] * (CORE + 4.3), if f[1] ~= 0 then 0.2 else 28.8, 7.4, if f[1] ~= 0 then 28.8 else 0.2, YELLOW, "Metal")
		end
		-- Starter bars sticking up out of the top pour.
		for i = 0, 11 do
			local q = -10 + i * (20 / 11)
			for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
				local a = if f[1] ~= 0 then f[1] * (CORE - 0.6) else q
				local l = if f[2] ~= 0 then f[2] * (CORE - 0.6) else q
				put(out, "StarterBar", "Cylinder", a, top + 1.6, l, 3.2, 0.22, 0.22, REBAR, "Metal", { rz = HALF_PI, tier = "fine" })
			end
		end
	end

	-- ---- Columns -------------------------------------------------------------------------------
	for _, ca in LINES do
		for _, cl in LINES do
			-- Concrete-cased up to the last slab, bare steel above, stubs over the top for the next tier.
			box(out, "ColumnCase", ca - 1.4, ca + 1.4, G, floorY(Skyframe.SLABS) - 1.2, cl - 1.4, cl + 1.4, CONCRETE, "Concrete", { solid = true })
			hcolumn(out, ca, cl, floorY(Skyframe.SLABS) - 1.0, floorY(Skyframe.TOP) + 3)
			box(far, "Column", ca - 1.2, ca + 1.2, G, floorY(Skyframe.TOP) + 3, cl - 1.2, cl + 1.2, STEEL, "Metal")
			-- The splice plates every three floors (fine) and the stub's lifting lug.
			for k = Skyframe.SLABS + 2, Skyframe.TOP, 3 do
				put(out, "Splice", "Block", ca, floorY(k) + 2, cl, 2.3, 1.6, 2.3, STEEL_DARK, "Metal", { tier = "fine" })
			end
			put(out, "Lug", "Block", ca, floorY(Skyframe.TOP) + 3.4, cl, 0.25, 0.8, 1.2, STEEL_DARK, "Metal", { tier = "fine" })
		end
	end

	-- ---- The concrete floors (1..24) ----------------------------------------------------------
	-- Holes: the core, and on the climb's floors the ways up and the unpoured bays.
	local HOLES: { [number]: { { number } } } = {}
	local function hole(k: number, r: { number })
		HOLES[k] = HOLES[k] or {}
		table.insert(HOLES[k], r)
	end
	-- The stage-2 floors: each one's way up and its obstacles (see the header).
	-- F4 -> F5: a ladder through a hole in F5 at (40, -36), climbed from the -a side.
	-- F5 -> F6: a scissor lift at (36, 36) up through a hole in F6.
	-- F6 -> F7: a builders' stair at a -42..-36, l 10..30, under a hole in F7.
	-- F7 -> F8: a ladder through F8 at (-40, -38), climbed from the +l side.
	-- F8 -> F9: three stacks of blocks at l -42..-38 (a 24..38), the last under a hole in F9.
	-- F9 -> F10: a scissor lift at (-36, -40).
	-- F10 -> F11: a ladder through F11 at (-40, 36), climbed from the -l side.
	-- F11 -> F12: a builders' stair at a 36..42, l -10..10, under a hole in F12.
	hole(5, { 35, 41, -38.5, -33.5 })
	hole(6, { 32.9, 39.1, 31.9, 40.1 })
	hole(7, { -43, -35, 14, 30 })
	hole(8, { -42.5, -37.5, -39, -33 })
	hole(9, { 32.5, 40, -44, -36 })
	hole(10, { -39.1, -32.9, -44.1, -35.9 })
	hole(11, { -42.5, -37.5, 32.5, 37.2 })
	hole(12, { 35, 43, -6, 10 })
	-- Unpoured bays (rebar mesh only, open to the floor below), crossed on planks or walked round.
	local UNPOURED: { [number]: { { number } } } = {
		[4] = { { -6, 18, -46.5, -26 } },
		[5] = { { 26, 46.5, -10, 10 } },
		[7] = { { -46.5, -26, -8, 6 } },
		[9] = { { -8, 8, -46.5, -30 } },
		[11] = { { -20, -2, 26, 46.5 } },
	}
	for k, list in UNPOURED do
		for _, r in list do
			hole(k, r)
		end
	end
	for k = 1, Skyframe.SLABS do
		local holes = { { -CORE, CORE, -CORE, CORE } }
		for _, h in HOLES[k] or {} do
			table.insert(holes, h)
		end
		slab(out, k, holes)
		-- The slab's edge beam (a downstand) all round.
		local y = floorY(k)
		for _, side in { -1, 1 } do
			box(out, "SlabEdge", -E, E, y - 2.2, y - 1.2, side * E - 0.6, side * E + 0.6, CONCRETE_DARK, "Concrete")
			box(out, "SlabEdge", side * E - 0.6, side * E + 0.6, y - 2.2, y - 1.2, -E + 0.6, E - 0.6, CONCRETE_DARK, "Concrete")
		end
		box(far, "Slab", -E, E, y - 2.2, y, -E, E, CONCRETE, "Concrete")
		if k <= 3 then
			curtain(out, k)
		else
			barriers(out, k)
		end
		floorMarks(out, k)
	end
	-- The ground floor: its slab (a step up from the gravel) and the boarded front.
	slab(out, 0, { { -CORE, CORE, -CORE, CORE } })
	curtain(out, 0)
	-- Rebar mesh over each unpoured bay, sagging a little, and the planks across.
	for k, list in UNPOURED do
		local y = floorY(k) - 1.0
		for _, r in list do
			local a = r[1] + 1
			while a < r[2] - 0.5 do
				box(out, "Mesh", a - 0.08, a + 0.08, y - 0.08, y + 0.08, r[3], r[4], REBAR, "Metal", { tier = "fine" })
				a += 2
			end
			local l = r[3] + 1
			while l < r[4] - 0.5 do
				box(out, "Mesh", r[1], r[2], y - 0.08, y + 0.08, l - 0.08, l + 0.08, REBAR, "Metal", { tier = "fine" })
				l += 2
			end
			-- Formwork edge round the bay.
			box(out, "FormEdge", r[1], r[2], floorY(k) - 1.25, floorY(k) + 0.2, r[3] - 0.15, r[3] + 0.15, PLY, "WoodPlanks", { tier = "fine" })
			box(out, "FormEdge", r[1], r[2], floorY(k) - 1.25, floorY(k) + 0.2, r[4] - 0.15, r[4] + 0.15, PLY, "WoodPlanks", { tier = "fine" })
		end
	end
	-- The planks across the unpoured bays (scaffold boards, two side by side), laid along the way.
	local function plank(k: number, alongA: boolean, s0: number, s1: number, at: number)
		local y = floorY(k)
		for _, off in { -0.6, 0.6 } do
			if alongA then
				box(out, "Plank", s0, s1, y, y + 0.3, at + off - 0.61, at + off + 0.61, BOARD, "WoodPlanks", { solid = true })
			else
				box(out, "Plank", at + off - 0.61, at + off + 0.61, y, y + 0.3, s0, s1, BOARD, "WoodPlanks", { solid = true })
			end
		end
	end
	plank(4, true, -7, 19, -40)
	plank(4, true, -7, 19, -32)
	plank(5, false, -11, 11, 36)
	plank(7, false, -9, 7, -40)
	plank(9, true, -9, 9, -38)
	plank(11, false, 25, 47, -11)

	-- The stage-2 ways up.
	ladder(out, 40, -36, -1, 0, floorY(4), floorY(5), false)
	ladder(out, -40, -38, 0, 1, floorY(7), floorY(8), false)
	ladder(out, -40, 36, 0, -1, floorY(10), floorY(11), false)
	-- Scissor lifts (a platform on crossed arms, up through the hole and back).
	local function scissor(id: string, k: number, a: number, l: number, phase: number, open: { string })
		mover({ id = id, kind = "scissor", a0 = a, y0 = floorY(k) + 1.4, l0 = l, a1 = a, y1 = floorY(k + 1), l1 = l, w = 6, d = 8, wait = 3, travel = 3.5, phase = phase, open = open })
		-- Its base (fixed): the chassis, wheels, the controls box.
		local y = floorY(k)
		box(out, "ScissorBase", a - 3, a + 3, y, y + 1.4, l - 4, l + 4, "#1f5aa6", "Metal", { solid = true })
		for _, q in { { -2.4, -3.2 }, { 2.4, -3.2 }, { -2.4, 3.2 }, { 2.4, 3.2 } } do
			put(out, "ScissorWheel", "Cylinder", a + q[1], y + 0.5, l + q[2], 0.5, 1, 1, BLACK, "Rubber", { ry = HALF_PI, tier = "fine" })
		end
		put(out, "ScissorSign", "Block", a + 3.05, y + 0.8, l, 0.05, 0.6, 3, WHITE, "SmoothPlastic", { text = "LIFT", textFace = "Right", tc = "#1f5aa6", tier = "fine" })
	end
	scissor("scissor5", 5, 36, 36, 0, { "-l", "+l" })
	scissor("scissor9", 9, -36, -40, 2, { "+a", "+l" })
	-- Builders' stairs (temporary steel: treads, stringers, a rail).
	local function stair(k: number, a0: number, a1: number, l0: number, l1: number)
		local y0, y1 = floorY(k), floorY(k + 1)
		local n = 20
		for i = 1, n do
			local y = y0 + (y1 - y0) * i / n
			local l = l0 + (l1 - l0) * (i - 0.5) / n
			local run = (l1 - l0) / n
			box(out, "Tread", a0, a1, y - 0.25, y, l - run / 2, l + run / 2, GALV, "DiamondPlate", { solid = true })
		end
		for _, a in { a0 - 0.15, a1 + 0.15 } do
			rod(out, "Stringer", a, y0 - 0.4, l0, a, y1 - 0.4, l1, 0.8, GALV_DARK, "Metal", nil, true)
			rod(out, "StairRail", a, y0 + 3.4, l0, a, y1 + 3.4, l1, 0.2, YELLOW, "Metal")
			-- Posts up from the stringer, so the rail isn't hanging in the air.
			local posts = math.max(2, math.floor(math.abs(l1 - l0) / 5) + 1)
			for j = 0, posts - 1 do
				local t = (j + 0.5) / posts
				local py, pl = y0 + (y1 - y0) * t, l0 + (l1 - l0) * t
				rod(out, "RailPost", a, py, pl, a, py + 3.4, pl, 0.2, YELLOW, "Metal", { tier = if j % 2 == 1 then "fine" else nil })
			end
		end
	end
	stair(6, -42, -36, 10, 30)
	stair(11, 36, 42, -10, 10)
	-- The stacks of blocks up to F9.
	do
		local y = floorY(8)
		for i, q in { { 24, 28, 3.4 }, { 29, 33, 6.8 }, { 34, 38, 10.2 } } do
			box(out, "Stack", q[1], q[2], y, y + q[3], -42, -38, if i == 2 then "#9a4f3a" else "#c7c1b6", if i == 2 then "Brick" else "Concrete", { solid = true })
			-- A pallet under each layer, every 3.4 (fine).
			for p = 0, math.floor(q[3] / 3.4) - 1 do
				box(out, "PalletEdge", q[1] - 0.05, q[2] + 0.05, y + p * 3.4, y + p * 3.4 + 0.5, -42.05, -37.95, "#a37c4c", "WoodPlanks", { tier = "fine" })
			end
		end
	end
	-- Clutter on the climb's floors (and fewer things higher up), off the ways across.
	local KEEP: { [number]: { { number } } } = {
		[4] = { { -46, 46, -46, -30 } },
		[5] = { { 30, 46, -46, 46 } },
		[6] = { { -46, 46, 28, 46 }, { -46, -30, 4, 46 } },
		[7] = { { -46, -30, -46, 36 } },
		[8] = { { -46, 46, -46, -32 } },
		[9] = { { -46, 46, -46, -32 } },
		[10] = { { -46, -30, -46, 46 } },
		[11] = { { -46, 46, 30, 46 }, { 26, 46, -14, 46 } },
		[12] = { { -14, 46, 14, 46 }, { 30, 46, -10, 46 } },
		[24] = { { -46, 46, 34, 48 }, { -48, -30, 30, 48 } },
	}
	for k = 1, Skyframe.SLABS do
		if k >= 4 then
			clutter(out, k, KEEP[k] or {}, if k <= 12 or k == 24 then 14 else 6)
		end
	end
	-- Work lights strung along the slab edges, every few floors (warm bulbs at night).
	for k = 4, Skyframe.SLABS, 4 do
		local y = floorY(k + 1) - 2
		for b = 0, 7 do
			local a = -42 + b * 12
			put(out, "Bulb", "Ball", a, y, -E + 1.2, 0.5, 0.5, 0.5, "#ffd98a", "Neon", { tier = "fine", light = if b % 3 == 1 then { colour = "#ffcf87", range = 18, brightness = 0.6 } else nil })
		end
		box(out, "Festoon", -48, 48, y + 0.3, y + 0.38, -E + 1.16, -E + 1.24, BLACK, "Plastic", { tier = "fine" })
	end

	-- ---- The scaffold on the -l face (ground to Floor 4) -----------------------------------------
	do
		local S = SCAF
		-- Each lift's boards (a0, a1 along a; with gaps) and its way up to the next.
		-- There's no ladder up from the ground (taken away): you come on at lift 2, over the board
		-- bridge from the cabins' roof.
		local LIFTS: { [number]: { { number } } } = {
			[1] = { { -57, 57 } },
			[2] = { { -57, 57 } },
			[3] = { { -57, 57 } },
			[4] = { { -49, 57 } }, -- (the -a end open over the brick stack)
			[5] = { { -57, -5 }, { 0, 57 } }, -- a board missing
			[6] = { { -57, 18 }, { 22.5, 57 } }, -- another
			[7] = { { -57, 49 } }, -- (the +a end open over the bags)
			[8] = { { -57, 57 } },
		}
		-- Ladder hatches: lift n's way up at a (a hole in lift n+1's boards over it).
		local HATCH: { [number]: number } = { [2] = 52, [4] = 52, [5] = -52, [7] = -52 }
		for n = 1, 8 do
			local y = liftY(n)
			for _, r in LIFTS[n] do
				local a0, a1 = r[1], r[2]
				-- (Cut round the hatch from the lift below.)
				local cuts = {}
				local h = HATCH[n - 1]
				if h then
					table.insert(cuts, { h - 2.5, h + 2.5 })
				end
				local s = a0
				for _, c in cuts do
					if c[1] > s and c[1] < a1 then
						box(out, "Boards", s, c[1], y - 0.3, y, S.l0 + 0.5, S.l1 - 0.5, BOARD, "WoodPlanks", { solid = true })
						-- The hatch's own boards beside the ladder (the half away from the face).
						box(out, "Boards", c[1], c[2], y - 0.3, y, S.l0 + 0.5, S.l0 + 3.2, BOARD, "WoodPlanks", { solid = true })
						s = c[2]
					end
				end
				box(out, "Boards", s, a1, y - 0.3, y, S.l0 + 0.5, S.l1 - 0.5, BOARD, "WoodPlanks", { solid = true })
				-- Toe boards on the outside, the guard rail and mid rail (solid: you can't step off).
				box(out, "ToeBoard", a0, a1, y, y + 0.7, S.l0 + 0.2, S.l0 + 0.5, BOARD_DARK, "WoodPlanks", { solid = true })
				box(out, "GuardRail", a0, a1, y + 3.4, y + 3.6, S.l0 - 0.1, S.l0 + 0.1, GALV, "Metal", { solid = true })
				box(out, "MidRail", a0, a1, y + 1.8, y + 2.0, S.l0 - 0.1, S.l0 + 0.1, GALV, "Metal", { solid = true })
				-- (The board lines, fine.)
				for b = 1, 3 do
					box(out, "BoardLine", a0, a1, y + 0.005, y + 0.02, S.l0 + 0.5 + b * 2 - 0.05, S.l0 + 0.5 + b * 2 + 0.05, BOARD_DARK, "Wood", { tier = "fine" })
				end
			end
		end
		-- Standards (the uprights) every 8 along both faces, ledgers along each lift, transoms
		-- across, cross bracing on the outer face.
		local a = S.a0
		while a <= S.a1 + 0.01 do
			for _, l in { S.l0, S.l1 } do
				put(out, "Standard", "Cylinder", a, (G + liftY(8) + 4) / 2, l, liftY(8) + 4 - G, 0.35, 0.35, GALV, "Metal", { rz = HALF_PI, solid = true })
				put(out, "BasePlate", "Block", a, G + 0.1, l, 0.9, 0.2, 0.9, GALV_DARK, "Metal", { tier = "fine" })
				put(out, "SolePlate", "Block", a, G + 0.05, l, 1.2, 0.1, 2.6, "#7a5a3a", "Wood", { tier = "fine" })
			end
			for n = 1, 8 do
				put(out, "Transom", "Cylinder", a, liftY(n) - 0.45, (S.l0 + S.l1) / 2, 0.3, 0.3, S.l1 - S.l0 + 0.6, GALV, "Metal", { ry = HALF_PI, tier = "fine", w = S.l1 - S.l0 + 0.6, d = 0.3 })
			end
			a += 8
		end
		for n = 1, 8 do
			for _, l in { S.l0, S.l1 } do
				put(out, "Ledger", "Cylinder", (S.a0 + S.a1) / 2, liftY(n) - 0.3, l, S.a1 - S.a0, 0.3, 0.3, GALV, "Metal", { tier = "fine" })
			end
		end
		local b = S.a0
		while b < S.a1 - 0.01 do
			rod(out, "Brace", b, G + 0.5, S.l0 - 0.2, b + 16, liftY(8) - 0.5, S.l0 - 0.2, 0.25, GALV, "Metal", { tier = "fine" })
			b += 16
		end
		-- The way on: the cabin's roof is at lift 2.6 or so; you drop onto lift 2 at its -a end.
		-- (Lift 1 and 2 have no ladder from the ground: it was taken away. A sign says so.)
		-- (Clipped to the upright nearest a = -20.)
		local tagA = S.a0 + math.round((-20 - S.a0) / 8) * 8
		for _, dy in { -1, 1 } do
			box(out, "TagClip", tagA - 0.3, tagA + 0.3, G + 4 + dy - 0.12, G + 4 + dy + 0.12, S.l0 - 0.28, S.l0 + 0.22, GALV_DARK, "Metal", { tier = "fine" })
		end
		put(out, "ScafTag", "Block", tagA, G + 4, S.l0 - 0.3, 4, 3, 0.1, RED, "SmoothPlastic", { text = "SCAFFOLD\nINCOMPLETE\nDO NOT USE", textFace = "Front", tc = WHITE })
		-- Ladders between lifts (through hatches).
		for n, ha in HATCH do
			ladder(out, ha, S.l0 + 4.4, 0, 1, liftY(n), liftY(n + 1), false)
		end
		-- The hops: a pallet of bricks on lift 3 at the -a end, bags of cement on lift 6 at the +a end.
		local y3 = liftY(3)
		box(out, "BrickStack", -56.5, -50.5, y3, y3 + 3.6, S.l0 + 1.5, S.l1 - 1.5, "#9a4f3a", "Brick", { solid = true })
		box(out, "PalletEdge", -56.6, -50.4, y3, y3 + 0.5, S.l0 + 1.45, S.l1 - 1.45, "#a37c4c", "WoodPlanks", { tier = "fine" })
		local y6 = liftY(6)
		box(out, "CementBags", 50, 56.5, y6, y6 + 3.6, S.l0 + 1.5, S.l1 - 1.5, "#d9d4c6", "Fabric", { solid = true })
		for r = 0, 2 do
			box(out, "BagLine", 49.95, 56.55, y6 + 1.2 * (r + 1) - 0.05, y6 + 1.2 * (r + 1) + 0.05, S.l0 + 1.45, S.l1 - 1.45, "#b5ae9d", "Fabric", { tier = "fine" })
		end
		-- The board across from lift 8 onto Floor 4, through the gap in its edge barrier.
		box(out, "Boards", -45, -35, liftY(8) - 0.3, liftY(8), S.l1 - 0.6, -HALF - 1.55, BOARD, "WoodPlanks", { solid = true })
		-- Debris netting on the outer face, from lift 3 up (fine; gaps over the hops).
		box(out, "Netting", S.a0, S.a1, liftY(3) + 3.6, liftY(8) + 3.6, S.l0 - 0.35, S.l0 - 0.3, "#3d6b4a", "Fabric", { t = 0.55, tier = "fine" })
	end

	-- ---- The steel (floors 25..40) -------------------------------------------------------------
	-- The gaps the climb crosses, and what crosses them.
	-- S1: F24 slab, ladder at the (-48, 48) corner up to F27.
	-- S2: F27, the infill beam l = 0 from a = -48 to the core is missing: a bundle of beams hung
	--     from the crane carries you across to the core's deck.
	-- S3: the core's rungs, F27 to F30.
	-- S4: F30, the infill a = 0 from the core to the -l edge, only stubs (splices not bolted).
	-- S5: F30 -> F32, a ladder at the (24, -48) column. Checkpoint 4 on the decking there.
	-- S6: F32 -> F36, the goods hoist on the +a face at l 24..36.
	-- S7: F36, the edge beam a = 48 from l 24 to 48 missing: loose planks along it.
	-- S8: F36 -> F38, ladder at the (48, 48) corner.
	-- S9: F38, the edge l = 48 from a 48 to -24: splices with gaps.
	-- S10: F38 -> F40, ladder at (-24, 48). Checkpoint 5: the topping-out deck.
	-- S11: F40, along the edges to (48, 0), the crane tie across to the mast; up the mast.
	MISSING[beamKey(27, true, 0, -48)] = true -- (infill l = 0, a -48..-12)
	MISSING[beamKey(30, false, 0, -48)] = true -- (infill a = 0, l -48..-12: stubs instead)
	MISSING[beamKey(36, false, 48, 24)] = true -- (edge a = 48, l 24..48: planks)
	MISSING[beamKey(38, true, 48, -24)] = true -- (edge l = 48, a -24..24: stubs)
	MISSING[beamKey(38, true, 48, 24)] = true -- (edge l = 48, a 24..48: stubs)
	-- Above the slabs, every floor's beams. The lower steel (to Floor 29) is fully framed, the
	-- column lines and the infill to the core; higher up the erectors had only got the edges in
	-- (and on Floors 36 and 38 not even all of those): see erected().
	local function erected(k: number, alongA: boolean, line: number, infill: boolean): boolean
		if k <= 29 then
			return true
		end
		if infill then
			return false
		end
		local edge = math.abs(line) == HALF
		if k == 36 then
			-- (a = 48 and l = 48 only: the loose planks are the only way along.)
			return line == HALF
		elseif k == 38 then
			return false -- (the stubs along l = 48, below)
		end
		return edge
	end
	for k = Skyframe.SLABS + 1, Skyframe.TOP do
		local y = floorY(k)
		for _, line in LINES do
			for _, sp in SPANS do
				if erected(k, true, line, false) and not MISSING[beamKey(k, true, line, sp[1])] then
					ibeam(out, true, sp[1] + 1, sp[2] - 1, line, y)
				end
				if erected(k, false, line, false) and not MISSING[beamKey(k, false, line, sp[1])] then
					ibeam(out, false, sp[1] + 1, sp[2] - 1, line, y)
				end
			end
		end
		for _, sp in INFILL do
			if erected(k, true, 0, true) and not MISSING[beamKey(k, true, 0, sp[1])] then
				ibeam(out, true, sp[1] + 1, sp[2], 0, y)
			end
			if erected(k, false, 0, true) and not MISSING[beamKey(k, false, 0, sp[1])] then
				ibeam(out, false, sp[1] + 1, sp[2], 0, y)
			end
		end
		-- A plate round each column where its beams meet (decking the erectors stand on to bolt
		-- up; you step round the column on it), on the floors framed there.
		for _, ca in LINES do
			for _, cl in LINES do
				local framed = erected(k, true, cl, false) or erected(k, false, ca, false)
				if k == 38 and ca == 24 and cl == HALF then
					framed = true
				end
				if framed then
					box(out, "ColumnPlate", ca - 2.6, ca + 2.6, y - 0.22, y + 0.03, cl - 2.6, cl + 2.6, GALV, "DiamondPlate", { solid = true })
				end
			end
		end
		-- Far: the edge beams as plain boxes.
		for _, side in { -1, 1 } do
			box(far, "Edge", -HALF, HALF, y - BEAM_D, y, side * HALF - 1, side * HALF + 1, STEEL, "Metal")
			box(far, "Edge", side * HALF - 1, side * HALF + 1, y - BEAM_D, y, -HALF + 1, HALF - 1, STEEL, "Metal")
		end
		-- Cross bracing in the frame's middle bays (the wind braces), every other floor.
		if k % 2 == 0 and k <= 28 then
			for _, side in { -1, 1 } do
				rod(out, "WindBrace", -24, y + 0.2, side * HALF, 24, floorY(k + 1) - BEAM_D, side * HALF, 0.6, STEEL_DARK, "Metal", nil, true)
				rod(out, "WindBrace", side * HALF, y + 0.2, 24, side * HALF, floorY(k + 1) - BEAM_D, -24, 0.6, STEEL_DARK, "Metal", nil, true)
			end
		end
		-- Safety netting slung under the working floors (fine) and the perimeter cable (solid
		-- enough to lean on, not to stop a jump).
		if k == Skyframe.SLABS + 2 or k == Skyframe.SLABS + 8 then
			for _, side in { -1, 1 } do
				box(out, "CatchFan", -HALF, HALF, y - 3, y - 2.9, side * (HALF + 4), side * (HALF + 1), "#2f2f33", "Fabric", { t = 0.5, tier = "fine" })
			end
		end
		for _, side in { -1, 1 } do
			box(out, "EdgeCable", -HALF, HALF, y + 2.55, y + 2.65, side * (HALF + 0.9) - 0.05, side * (HALF + 0.9) + 0.05, "#3b3d41", "Metal", { tier = "fine" })
			box(out, "EdgeCable", side * (HALF + 0.9) - 0.05, side * (HALF + 0.9) + 0.05, y + 2.55, y + 2.65, -HALF, HALF, "#3b3d41", "Metal", { tier = "fine" })
		end
		-- Floor number stencilled on a corner column's case.
		put(out, "FloorTag", "Block", -HALF - 1.2, y + 2.5, -HALF, 0.06, 1.8, 2.6, "#2b2c2f", "SmoothPlastic", { text = `{k}`, textFace = "Left", tc = "#ffd23f", tier = "fine" })
	end

	-- S1: the ladder up from F24 at the (-48, 48) corner (climbed from +a), a landing plate at F27.
	ladder(out, -44.5, 44.5, 1, 0, floorY(24), floorY(27), true)
	box(out, "Decking", -48.95, -45.5, floorY(27) - 0.25, floorY(27), 42, 49, GALV, "DiamondPlate", { solid = true })

	-- S2: the beam bundle on the crane's hook, across F27's missing infill to the core.
	mover({ id = "bundle", kind = "load", a0 = -40, y0 = floorY(27), l0 = 0, a1 = -21, y1 = floorY(27), l1 = 0, w = 10, d = 4, wait = 4, travel = 4, phase = 1 })
	-- The core's decks at F27 (its -a side) and F30 (round its -a and -l sides).
	box(out, "CoreDeck", -16.5, -CORE, floorY(27) - 0.3, floorY(27), -12, 12, GALV, "DiamondPlate", { solid = true })
	box(out, "CoreDeckRail", -16.5, -16.3, floorY(27), floorY(27) + 3.5, -12, -3, YELLOW, "Metal", { solid = true })
	box(out, "CoreDeckRail", -16.5, -16.3, floorY(27), floorY(27) + 3.5, 6, 12, YELLOW, "Metal", { solid = true })
	for _, l in { -12, 12 } do
		rod(out, "DeckBracket", -16.4, floorY(27) - 0.3, l, -CORE, floorY(27) - 4, l, 0.4, GALV_DARK, "Metal", nil, true)
	end
	-- S3: rungs cast into the core, F27 to F30 (climbed from -a), at l = 6.
	ladder(out, -CORE - 1, 6, -1, 0, floorY(27), floorY(30), true, { -15.5, 9.8 })
	-- (The F30 deck has a hatch where the rungs come up: a -17..-14, l 4.4..7.6.)
	box(out, "CoreDeck", -17, -CORE, floorY(30) - 0.3, floorY(30), -17, 4.4, GALV, "DiamondPlate", { solid = true })
	box(out, "CoreDeck", -17, -CORE, floorY(30) - 0.3, floorY(30), 7.6, 12, GALV, "DiamondPlate", { solid = true })
	box(out, "CoreDeck", -14, -CORE, floorY(30) - 0.3, floorY(30), 4.4, 7.6, GALV, "DiamondPlate", { solid = true })
	box(out, "CoreDeck", -CORE, 12, floorY(30) - 0.3, floorY(30), -17, -CORE, GALV, "DiamondPlate", { solid = true })
	for _, l in { -16, 11 } do
		rod(out, "DeckBracket", -16.9, floorY(30) - 0.3, l, -CORE, floorY(30) - 4, l, 0.4, GALV_DARK, "Metal", nil, true)
	end
	-- S4: the stubs along a = 0 at F30 (4 to 5 studs between).
	for _, st in { { -24, -17 }, { -31.5, -28 }, { -40, -35.5 }, { -47, -44 } } do
		ibeam(out, false, st[1], st[2], 0, floorY(30))
		-- Shored up off the beam a floor below: an acrow prop near each end.
		local top, foot = floorY(30) - BEAM_D, floorY(29)
		for _, l in { st[1] + 0.8, st[2] - 0.8 } do
			put(out, "Prop", "Cylinder", 0, (foot + top) / 2, l, top - foot, 0.35, 0.35, "#d24b2a", "Metal", { rz = HALF_PI })
			put(out, "PropCollar", "Cylinder", 0, foot + 6.5, l, 0.5, 0.6, 0.6, GALV_DARK, "Metal", { rz = HALF_PI, tier = "fine" })
			box(out, "PropFoot", -0.6, 0.6, foot, foot + 0.15, l - 0.6, l + 0.6, GALV_DARK, "Metal", { tier = "fine" })
			box(out, "PropHead", -0.6, 0.6, top - 0.15, top, l - 0.6, l + 0.6, GALV_DARK, "Metal", { tier = "fine" })
		end
	end
	-- S5: the ladder up the (24, -48) column from F30 to F32, climbed from -a; the decking at F32.
	box(out, "Decking", 16, 23.5, floorY(30) - 0.25, floorY(30), -47, -41, GALV, "DiamondPlate", { solid = true })
	ladder(out, 21.5, -44.5, -1, 0, floorY(30), floorY(32), true)
	box(out, "Decking", 22.5, 47, floorY(32) - 0.25, floorY(32), -47, -37, GALV, "DiamondPlate", { solid = true })
	box(out, "Decking", 12, 22.5, floorY(32) - 0.25, floorY(32), -47, -37, GALV, "DiamondPlate", { solid = true })
	-- S6: the goods hoist on the +a face (F32 to F36), its mast outside.
	mover({ id = "goods", kind = "goods", a0 = 54.5, y0 = floorY(32), l0 = 30, a1 = 54.5, y1 = floorY(36), l1 = 30, w = 11, d = 12, wait = 5, travel = 6, phase = 3 })
	do
		local ma = 62.5
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			put(out, "GoodsMast", "Block", ma + q[1] * 1.2, (floorY(30) + floorY(37)) / 2, 30 + q[2] * 1.2, 0.4, floorY(37) - floorY(30), 0.4, YELLOW, "Metal", { solid = true })
		end
		local y = floorY(30)
		while y < floorY(37) do
			put(out, "GoodsRack", "Block", ma - 1.35, y, 30, 0.2, 0.3, 2.4, YELLOW_DARK, "Metal", { tier = "fine" })
			y += 3
		end
		for _, k in { 30, 33 } do
			rod(out, "GoodsTie", 48.1, floorY(k) - 0.8, 30, ma - 1.2, floorY(k) - 0.8, 30, 0.4, YELLOW, "Metal", nil, true)
		end
		put(out, "GoodsSign", "Block", ma + 1.45, floorY(32) + 4, 30, 0.08, 2.4, 3.6, YELLOW, "SmoothPlastic", { text = "GOODS\nHOIST", textFace = "Right", tc = BLACK, tier = "fine" })
	end
	-- S7: the loose planks along a = 48 at F36, l 25..48.
	for i, q in { { 25, 32.6 }, { 32.6, 40.4 }, { 40.4, 48 } } do
		local id = `p36_{i}`
		table.insert(Skyframe.CRUMBLES, { id = id, a = 48, l = (q[1] + q[2]) / 2, y = floorY(36), w = 2.2, d = q[2] - q[1] })
		box(out, "LoosePlank", 46.9, 49.1, floorY(36) - 0.3, floorY(36), q[1], q[2], BOARD, "WoodPlanks", { solid = true, tag = `crumble:{id}` })
		box(out, "PlankEnd", 46.9, 49.1, floorY(36) - 0.32, floorY(36) - 0.28, q[2] - 0.4, q[2] - 0.2, BOARD_DARK, "Wood", { tag = `crumble:{id}`, tier = "fine" })
	end
	box(out, "Decking", 40.5, 46.9, floorY(36) - 0.25, floorY(36), 40, 47, GALV, "DiamondPlate", { solid = true })
	-- S8: the ladder at the (48, 48) corner, F36 -> F38 (climbed from -l).
	ladder(out, 44.5, 44.5, 0, -1, floorY(36), floorY(38), true)
	box(out, "Decking", 43.5, 49, floorY(38) - 0.25, floorY(38), 45.5, 49, GALV, "DiamondPlate", { solid = true })
	-- S9: the stubs along l = 48 at F38 (a 47 down to -23).
	for _, st in { { 30.5, 41.5 }, { 6, 17 }, { -17.5, 1.5 } } do
		ibeam(out, true, st[1], st[2], 48, floorY(38))
		-- Slung from the beam a floor up till it's bolted: a strap round each end, two slings from it
		-- up either side of you to a clamp on the beam overhead.
		local y, over = floorY(38), floorY(39) - BEAM_D
		for _, a in { st[1] + 1.5, st[2] - 1.5 } do
			box(out, "Strap", a - 0.2, a + 0.2, y - BEAM_D - 0.06, y + 0.04, 48 - BEAM_W / 2 - 0.08, 48 + BEAM_W / 2 + 0.08, "#f2a20a", "Fabric")
			box(out, "Clamp", a - 0.4, a + 0.4, over - 0.5, over + 0.35, 48 - BEAM_W / 2 - 0.1, 48 + BEAM_W / 2 + 0.1, YELLOW_DARK, "Metal")
			for _, s in { -1, 1 } do
				rod(out, "Sling", a, y - 0.1, 48 + s * (BEAM_W / 2 + 0.05), a, over - 0.4, 48 + s * 0.8, 0.15, "#3b3d41", "Metal")
			end
		end
	end
	box(out, "Decking", -23, -15, floorY(38) - 0.25, floorY(38), 42.5, 47, GALV, "DiamondPlate", { solid = true })
	-- S10: the ladder at (-24, 48), F38 -> F40 (climbed from +a); the topping-out deck at F40.
	ladder(out, -21, 44.5, 1, 0, floorY(38), floorY(40), true)
	box(out, "Decking", -26, -1, floorY(40) - 0.25, floorY(40), 34, 47, GALV, "DiamondPlate", { solid = true })
	-- The topping-out tree (a little fir lashed to the top beam) and the flag.
	do
		local a, l, y = -4, 44, floorY(40)
		put(out, "TreeTrunk", "Cylinder", a, y + 1.5, l, 3, 0.4, 0.4, "#6b4a2a", "Wood", { rz = HALF_PI })
		for i = 0, 3 do
			put(out, "Fir", "Egg", a, y + 3 + i * 1.4, l, 3.4 - i * 0.7, 1.8, 3.4 - i * 0.7, if i % 2 == 0 then "#2f6b3a" else "#3d7d47", "Grass")
		end
		put(out, "FlagPole", "Cylinder", -24, y + 6, 46, 12, 0.3, 0.3, GALV, "Metal", { rz = HALF_PI, solid = true })
		put(out, "Flag", "Block", -24, y + 10.4, 49.3, 0.08, 3.2, 6.2, "#1d3556", "Fabric", { text = "M", textFace = "Right", tc = "#ffd23f" })
		-- The ironworkers' signatures on the last beam (a white-painted beam, names in marker).
		put(out, "LastBeam", "Block", -11, y + 0.6, 45.6, 12, 1.2, 1.6, WHITE, "SmoothPlastic", { solid = true, text = "SAL  RITA  DEV  MO  BIG JIM  TOMAS  - WE WERE HERE", textFace = "Front", tc = "#1f3f8a", font = "hand" })
	end
	-- S11: the crane tie: a catwalk from the frame's +a edge at l = 0 to the mast, F40.
	box(out, "TieWalk", 49, MAST.a - MAST.half, floorY(40) - 0.3, floorY(40), -1.6, 1.6, GALV, "DiamondPlate", { solid = true })
	for _, s in { -1, 1 } do
		box(out, "TieRail", 49, MAST.a - MAST.half, floorY(40) + 3.4, floorY(40) + 3.6, s * 1.7 - 0.1, s * 1.7 + 0.1, YELLOW, "Metal", { solid = true })
		box(out, "TieRail", 49, MAST.a - MAST.half, floorY(40) + 1.8, floorY(40) + 2.0, s * 1.7 - 0.1, s * 1.7 + 0.1, YELLOW, "Metal", { solid = true })
		box(out, "TieBeam", 49, MAST.a - MAST.half, floorY(40) - 1.6, floorY(40) - 0.3, s * 1.3 - 0.3, s * 1.3 + 0.3, YELLOW_DARK, "Metal")
		-- The rails' posts, bolted to the walk's edge (clear of the mast's ladder at its far end).
		local a0, a1 = 49.1, MAST.a - MAST.half - 3
		for i = 0, 3 do
			local a = a0 + (a1 - a0) * i / 3
			box(out, "TiePost", a - 0.1, a + 0.1, floorY(40) - 0.5, floorY(40) + 3.4, s * 1.7 - 0.1, s * 1.7 + 0.1, YELLOW, "Metal", { solid = true })
		end
	end
	-- (The crane's other ties, at F16 and F28: plain struts.)
	for _, k in { 16, 28 } do
		for _, s in { -1, 1 } do
			rod(out, "CraneTie", 49, floorY(k) - 1, s * 4, MAST.a - MAST.half, floorY(k) - 1, s * 3, 1.0, YELLOW, "Metal", nil, true)
		end
	end

	-- ---- The hoist (Floor 12 to 24) on the +l face: its mast, the landings ---------------------
	do
		local h = HOIST
		-- The mast: two columns of lattice behind the cage, ground to above F24.
		local mt = floorY(26)
		local ml = h.l0 + h.d / 2 + 1.2
		for _, s in { -1.2, 1.2 } do
			for _, q in { -0.9, 0.9 } do
				put(out, "HoistMast", "Block", s + q, (G + mt) / 2, ml, 0.3, mt - G, 0.3, YELLOW, "Metal", { solid = true })
			end
		end
		put(far, "HoistMast", "Block", 0, (G + mt) / 2, ml, 2.6, mt - G, 0.8, YELLOW, "Metal")
		-- Its bracing: steep zig-zag diagonals with a girt every section, so it reads as a mast's
		-- lattice and not a ladder (it isn't one: rungs a foot apart up it had players trying to
		-- climb it, Kegan 2026-12-18). The cage's gear rack runs up its middle.
		local y = G + 2
		local up = true
		while y + 3 <= mt do
			rod(out, "MastBrace", if up then -2.1 else 2.1, y, ml, if up then 2.1 else -2.1, y + 3, ml, 0.2, YELLOW_DARK, "Metal", { tier = "fine" }, true)
			if not up then
				put(out, "MastGirt", "Block", 0, y + 3, ml, 4.2, 0.2, 0.2, YELLOW_DARK, "Metal", { tier = "fine" })
			end
			up = not up
			y += 3
		end
		y = G + 2
		while y < mt do
			put(out, "Rack", "Block", 0, y, ml - 0.3, 0.4, 1.4, 0.3, GALV_DARK, "Metal", { tier = "fine" })
			y += 1.5
		end
		-- The ground enclosure (cage parked out of service: the hoist's base fenced and locked).
		box(out, "HoistPen", -7, 7, G, G + 7, h.l0 - 7, h.l0 - 6.8, GALV, "Fabric", { t = 0.3, solid = true })
		box(out, "HoistPen", -7, -6.8, G, G + 7, h.l0 - 7, ml + 2, GALV, "Fabric", { t = 0.3, solid = true })
		box(out, "HoistPen", 6.8, 7, G, G + 7, h.l0 - 7, ml + 2, GALV, "Fabric", { t = 0.3, solid = true })
		put(out, "PenSign", "Block", 0, G + 4, h.l0 - 7.05, 4, 2, 0.06, YELLOW, "SmoothPlastic", { text = "HOIST\nOUT OF SERVICE", textFace = "Front", tc = BLACK })
		-- The landings: a bridge plate and a gate frame at F12 and F24.
		for _, k in { 12, 24 } do
			local ly = floorY(k)
			box(out, "LandingPlate", -5, 5, ly - 0.25, ly, HALF + 1.5, h.l0 - h.d / 2, GALV, "DiamondPlate", { solid = true })
			put(out, "LandingSign", "Block", 0, ly + 9.2, HALF + 1.3, 8, 1.6, 0.1, YELLOW, "SmoothPlastic", { text = `HOIST  LEVEL {k}`, textFace = "Back", tc = BLACK })
			for _, sa in { -3, 3 } do
				box(out, "SignHanger", sa - 0.06, sa + 0.06, ly + 10, ly + FH - BEAM_D, HALF + 1.24, HALF + 1.36, GALV_DARK, "Metal")
				-- (Off a bracket under the edge beam overhead.)
				box(out, "SignArm", sa - 0.15, sa + 0.15, ly + FH - BEAM_D - 0.3, ly + FH - BEAM_D + 0.05, HALF + 0.4, HALF + 1.4, GALV_DARK, "Metal")
			end
		end
		-- The key switch on F12.
		local sw = Skyframe.SWITCH
		box(out, "SwitchPost", sw.a - 0.2, sw.a + 0.2, sw.y, sw.y + 3.6, sw.l - 0.2, sw.l + 0.2, GALV_DARK, "Metal")
		box(out, "SwitchBox", sw.a - 0.9, sw.a + 0.9, sw.y + 3.6, sw.y + 5.4, sw.l - 0.5, sw.l + 0.5, YELLOW, "Metal", { tag = "switch" })
		put(out, "SwitchLamp", "Ball", sw.a, sw.y + 5.6, sw.l, 0.4, 0.4, 0.4, RED, "Neon", { tag = "switchlamp" })
	end
	safe(out)
	marks(out)
	flags(out)

	-- ---- The tower crane ------------------------------------------------------------------------
	do
		local ma, ml, mh = MAST.a, MAST.l, MAST.half
		local top = SLEW_Y - 1.2
		-- The base: a concrete pad and ballast blocks.
		box(out, "CraneBase", ma - 8, ma + 8, G, G + 2.4, ml - 8, ml + 8, CONCRETE, "Concrete", { solid = true })
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			box(out, "Ballast", ma + q[1] * 5 - 2.6, ma + q[1] * 5 + 2.6, G + 2.4, G + 5, ml + q[2] * 5 - 2.6, ml + q[2] * 5 + 2.6, CONCRETE_DARK, "Concrete", { solid = true })
		end
		-- The mast: four chords, lattice diagonals on every face every section.
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			box(out, "Chord", ma + q[1] * mh - 0.35, ma + q[1] * mh + 0.35, G + 2.4, top, ml + q[2] * mh - 0.35, ml + q[2] * mh + 0.35, YELLOW, "Metal", { solid = true })
			box(far, "Chord", ma + q[1] * mh - 0.5, ma + q[1] * mh + 0.5, G + 2.4, top, ml + q[2] * mh - 0.5, ml + q[2] * mh + 0.5, YELLOW, "Metal")
		end
		local SEC = 8
		local y = G + 2.4
		local n = 0
		while y + SEC <= top + 0.01 do
			n += 1
			-- Diagonals (zig-zag) on all four faces; horizontals at each section joint. The face
			-- the ladder's inside (-a) leaves the diagonals out where you'd climb.
			for _, f in { { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, 0 } } do
				local up = n % 2 == 0
				if f[1] ~= 0 then
					rod(out, "Lattice", ma + f[1] * mh, y, ml + (if up then -mh else mh), ma + f[1] * mh, y + SEC, ml + (if up then mh else -mh), 0.35, YELLOW, "Metal", { tier = if f[1] < 0 then "fine" else nil }, true)
					box(out, "Girt", ma + f[1] * mh - 0.15, ma + f[1] * mh + 0.15, y - 0.15, y + 0.15, ml - mh, ml + mh, YELLOW, "Metal", { tier = "fine" })
				else
					rod(out, "Lattice", ma + (if up then -mh else mh), y, ml + f[2] * mh, ma + (if up then mh else -mh), y + SEC, ml + f[2] * mh, 0.35, YELLOW, "Metal", nil, true)
					box(out, "Girt", ma - mh, ma + mh, y - 0.15, y + 0.15, ml + f[2] * mh - 0.15, ml + f[2] * mh + 0.15, YELLOW, "Metal", { tier = "fine" })
				end
			end
			y += SEC
		end
		-- Inside: the ladder from F40 up to the slewing deck (with a rest platform half way).
		ladder(out, ma - 1.5, ml, 1, 0, floorY(40), SLEW_Y, true)
		box(out, "RestDeck", ma - mh + 0.4, ma - 2.1, floorY(41.5) - 0.3, floorY(41.5), ml - mh + 0.4, ml + mh - 0.4, GALV, "DiamondPlate", { solid = true })
		-- The tie walk meets a door in the mast's -a face (no lattice there at F40).
		box(out, "MastFloor", ma - mh, ma + mh - 0.4, floorY(40) - 0.3, floorY(40), ml - mh + 0.4, ml + mh - 0.4, GALV, "DiamondPlate", { solid = true })
		-- The slewing unit: a ring, the deck round it with rails, the cab on its +l side.
		-- (A ring of segments: the ladder climbs up through its middle.)
		for i = 0, 15 do
			local ang = i / 16 * math.pi * 2
			local ra, rl = ma + math.cos(ang) * 4, ml + math.sin(ang) * 4
			put(out, "SlewRing", "Block", ra, SLEW_Y - 0.75, rl, 1.1, 0.9, 1.7, "#3b3d41", "Metal", { ry = -ang, solid = true })
		end
		-- The deck, with a hatch where the ladder comes up (a 69.5..73.6, l -1.5..1.5).
		local hA0, hA1, hL0, hL1 = ma - 2.5, ma + 1.6, ml - 1.5, ml + 1.5
		for _, r in { { ma - 10, ma + 7, ml - 7, hL0 }, { ma - 10, ma + 7, hL1, ml + 7 }, { ma - 10, hA0, hL0, hL1 }, { hA1, ma + 7, hL0, hL1 } } do
			box(out, "SlewDeck", r[1], r[2], SLEW_Y - 0.3, SLEW_Y, r[3], r[4], GALV, "DiamondPlate", { solid = true })
		end
		for _, r in { { hA0, hA1, hL0 - 0.1, hL0 }, { hA0, hA1, hL1, hL1 + 0.1 }, { hA1, hA1 + 0.1, hL0, hL1 } } do
			box(out, "HatchLip", r[1], r[2], SLEW_Y, SLEW_Y + 0.25, r[3], r[4], YELLOW, "Metal", { tier = "fine" })
		end
		box(far, "SlewDeck", ma - 10, ma + 7, SLEW_Y - 1.5, SLEW_Y, ml - 7, ml + 7, YELLOW, "Metal")
		for _, r in { { ma - 10, ma + 7, ml - 7, ml - 7.2 }, { ma + 7, ma + 7.2, ml - 7, ml + 7 }, { ma - 10.2, ma - 10, ml - 7, ml - 2.5 }, { ma - 10.2, ma - 10, ml + 2.5, ml + 7 } } do
			box(out, "SlewRail", r[1], r[2], SLEW_Y, SLEW_Y + 3.6, math.min(r[3], r[4]), math.max(r[3], r[4]), YELLOW, "Metal", { solid = true })
		end
		box(out, "SlewRail", ma - 1, ma + 7, SLEW_Y, SLEW_Y + 3.6, ml + 7, ml + 7.2, YELLOW, "Metal", { solid = true })
		-- The machinery house over the ring: winch, electrics.
		box(out, "SlewHouse", ma + 1.8, ma + 6.8, SLEW_Y, SLEW_Y + 6, ml - 5, ml + 5, YELLOW, "Metal", { solid = true })
		put(out, "SlewHouseName", "Block", ma + 4.3, SLEW_Y + 4.8, ml + 5.06, 4.6, 1.5, 0.06, NAVY, "SmoothPlastic", { text = "SKYFRAME", textFace = "Back", tc = YELLOW })
		box(far, "SlewHouse", ma + 1.8, ma + 6.8, SLEW_Y, SLEW_Y + 6, ml - 5, ml + 5, YELLOW, "Metal")
		-- The cab: glass front (toward the jib, -a) and sides, the door on +a, roof.
		local C = CABIN
		box(out, "CabFloor", C.a0, C.a1, SLEW_Y - 0.3, SLEW_Y + 0.3, C.l0, C.l1, "#4a4d52", "DiamondPlate", { solid = true })
		-- The cab hangs off the deck's +l side on brackets; a railed porch leads to its door.
		box(out, "CabBracket", C.a0, C.a1, SLEW_Y - 0.9, SLEW_Y, ml + 7, C.l0, "#3b3d41", "Metal", { solid = true })
		box(out, "CabPorch", C.a1, ma - 1, SLEW_Y - 0.3, SLEW_Y, ml + 7, C.l1, GALV, "DiamondPlate", { solid = true })
		box(out, "PorchRail", C.a1, ma - 1, SLEW_Y, SLEW_Y + 3.6, C.l1, C.l1 + 0.2, YELLOW, "Metal", { solid = true })
		box(out, "PorchRail", ma - 1, ma - 0.8, SLEW_Y, SLEW_Y + 3.6, ml + 7, C.l1 + 0.2, YELLOW, "Metal", { solid = true })
		box(out, "PorchToe", C.a1, ma - 1, SLEW_Y, SLEW_Y + 0.5, C.l1 - 0.1, C.l1, YELLOW, "Metal", { tier = "fine" })
		box(out, "CabRoof", C.a0 - 0.4, C.a1 + 0.2, SLEW_Y + C.h, SLEW_Y + C.h + 0.4, C.l0 - 0.2, C.l1 + 0.4, YELLOW, "Metal", { solid = true })
		box(out, "CabGlass", C.a0 - 0.15, C.a0 + 0.15, SLEW_Y + 2.2, SLEW_Y + C.h, C.l0, C.l1, "#9cc6dc", "Glass", { t = 0.45, solid = true })
		box(out, "CabFloorGlass", C.a0 + 0.3, C.a0 + 2.6, SLEW_Y + 0.31, SLEW_Y + 0.35, C.l0 + 1, C.l1 - 1, "#9cc6dc", "Glass", { t = 0.5, tier = "fine" })
		box(out, "CabSide", C.a0, C.a1, SLEW_Y + 0.3, SLEW_Y + 2.2, C.l1 - 0.2, C.l1, YELLOW, "Metal", { solid = true })
		box(out, "CabGlass", C.a0, C.a1 - 2.6, SLEW_Y + 2.2, SLEW_Y + C.h, C.l1 - 0.2, C.l1, "#9cc6dc", "Glass", { t = 0.45, solid = true })
		box(out, "CabSide", C.a1 - 2.6, C.a1, SLEW_Y + 2.2, SLEW_Y + C.h, C.l1 - 0.2, C.l1, YELLOW, "Metal", { solid = true })
		box(out, "CabSide", C.a0, C.a1, SLEW_Y + 0.3, SLEW_Y + C.h, C.l0, C.l0 + 0.2, YELLOW, "Metal", { solid = true })
		box(out, "CabBack", C.a1 - 0.2, C.a1, SLEW_Y + 0.3, SLEW_Y + C.h, C.l0 + 0.2, C.l0 + 2.4, YELLOW, "Metal", { solid = true })
		box(out, "CabBack", C.a1 - 0.2, C.a1, SLEW_Y + 6.6, SLEW_Y + C.h, C.l0 + 2.4, C.l1 - 0.2, YELLOW, "Metal", { solid = true })
		box(out, "CabBack", C.a1 - 0.2, C.a1, SLEW_Y + 0.3, SLEW_Y + C.h, C.l1 - 1.2, C.l1 - 0.2, YELLOW, "Metal", { solid = true })
		put(out, "CabDoor", "Block", C.a1 + 1.3, SLEW_Y + 3.4, C.l0 + 2.5, 2.6, 6.2, 0.2, YELLOW_DARK, "Metal", { ry = 0.35 })
		put(far, "Cab", "Block", (C.a0 + C.a1) / 2, SLEW_Y + C.h / 2, (C.l0 + C.l1) / 2, C.a1 - C.a0, C.h, C.l1 - C.l0, YELLOW, "Metal")
		-- Inside: the operator's seat with joystick arms, the screens, the radio, Sal's lunch.
		local sa, sl = C.a0 + 3.5, C.l0 + 2.6
		box(out, "CabSeat", sa - 1.1, sa + 1.1, SLEW_Y + 1.6, SLEW_Y + 2.1, sl - 1.1, sl + 1.1, BLACK, "Fabric", { solid = true })
		put(out, "CabSeatBack", "Block", sa + 1.2, SLEW_Y + 3.4, sl, 0.4, 2.8, 2.2, BLACK, "Fabric", { rz = -0.15 })
		put(out, "SeatPost", "Cylinder", sa, SLEW_Y + 0.95, sl, 1.3, 0.5, 0.5, "#4a4d52", "Metal", { rz = HALF_PI })
		for _, s in { -1, 1 } do
			box(out, "Armrest", sa - 1.2, sa + 0.6, SLEW_Y + 2.1, SLEW_Y + 2.9, sl + s * 1.4 - 0.4, sl + s * 1.4 + 0.4, "#3b3d41", "Metal")
			put(out, "Joystick", "Cylinder", sa - 0.9, SLEW_Y + 3.3, sl + s * 1.4, 0.8, 0.25, 0.25, BLACK, "Rubber", { rz = HALF_PI })
			put(out, "JoyKnob", "Ball", sa - 0.9, SLEW_Y + 3.75, sl + s * 1.4, 0.4, 0.4, 0.4, RED, "SmoothPlastic", { tier = "fine" })
		end
		box(out, "Console", C.a0 + 0.3, C.a0 + 1.4, SLEW_Y + 0.3, SLEW_Y + 2.4, C.l0 + 0.5, C.l1 - 0.5, "#3b3d41", "Metal", { solid = true })
		box(out, "ScreenArm", C.a0 + 0.7, C.a0 + 0.9, SLEW_Y + 2.4, SLEW_Y + 2.6, C.l1 - 1.6, C.l1 - 1.4, "#3b3d41", "Metal", { tier = "fine" })
		put(out, "Screen", "Block", C.a0 + 0.9, SLEW_Y + 3.15, C.l1 - 1.5, 0.12, 1.2, 1.6, "#0f1720", "Neon", { ry = 0.4, text = "LOAD 0.0 t\nWIND 31 mph", textFace = "Right", tc = "#7dffb0" })
		put(out, "Radio", "Block", C.a1 - 0.6, SLEW_Y + 4.4, C.l0 + 1.0, 0.6, 1.2, 0.8, BLACK, "Plastic", { tier = "fine" })
		put(out, "Aerial", "Cylinder", C.a1 - 0.6, SLEW_Y + 5.6, C.l0 + 1.1, 1.4, 0.08, 0.08, BLACK, "Plastic", { rz = HALF_PI, tier = "fine" })
		put(out, "Lunchbox", "Block", C.a1 - 1.6, SLEW_Y + 0.75, C.l0 + 1.0, 1.4, 0.9, 0.9, "#2f6bb0", "Plastic")
		put(out, "Thermos", "Cylinder", C.a1 - 0.6, SLEW_Y + 1.1, C.l0 + 1.7, 1.6, 0.6, 0.6, "#b03a2a", "Metal", { rz = HALF_PI, tier = "fine" })
		put(out, "CabLight", "Block", (C.a0 + C.a1) / 2, SLEW_Y + C.h - 0.075, sl, 2, 0.15, 0.8, "#fff2c8", "Neon", { tag = "cablight", light = { colour = "#ffe7b0", range = 14, brightness = 0.9 } })
		-- The prize chest under the window: the foreman's strongbox.
		local ch = Skyframe.CHEST
		box(out, "Strongbox", ch.a - 1.3, ch.a + 1.3, SLEW_Y + 0.3, SLEW_Y + 1.9, ch.l - 0.9, ch.l + 0.9, "#3c3f44", "DiamondPlate", { solid = true, tag = "chest" })
		box(out, "StrongboxLid", ch.a - 1.35, ch.a + 1.35, SLEW_Y + 1.9, SLEW_Y + 2.3, ch.l - 0.95, ch.l + 0.95, "#c9a032", "Metal", { tag = "chestlid" })
		put(out, "StrongboxLock", "Block", ch.a + 1.36, SLEW_Y + 1.5, ch.l, 0.1, 0.6, 0.6, "#ffd23f", "Neon", { tag = "chest" })
		-- The tower head (an A-frame) and its pendant bars down to the jib and counter-jib.
		local ty = SLEW_Y + 6
		local apex = SLEW_Y + 44
		for _, s in { -1, 1 } do
			rod(out, "Apex", ma - 2, ty, ml + s * 3, ma + 0.5, apex, ml + s * 0.6, 0.9, YELLOW, "Metal", nil, true)
			rod(out, "Apex", ma + 3, ty, ml + s * 3, ma + 0.5, apex, ml + s * 0.6, 0.9, YELLOW, "Metal", nil, true)
			rod(far, "Apex", ma, ty, ml + s * 3, ma + 0.5, apex, ml, 1.2, YELLOW, "Metal", nil, true)
		end
		put(out, "ApexLamp", "Ball", ma + 0.5, apex + 0.8, ml, 1.2, 1.2, 1.2, "#ff2a1a", "Neon", { tag = "beacon", light = { colour = "#ff3020", range = 22, brightness = 1 } })
		put(far, "ApexLamp", "Ball", ma + 0.5, apex + 0.8, ml, 1.6, 1.6, 1.6, "#ff2a1a", "Neon", { tag = "beacon" })
		-- The jib: a triangle of lattice, 6 wide, 7 tall, from the head out over the frame to -a.
		local jy0 = SLEW_Y + 5
		local jy1 = jy0 + 7
		local tipA = ma - 200
		for _, s in { -1, 1 } do
			box(out, "JibChord", tipA, ma - 2, jy0 - 0.4, jy0 + 0.4, ml + s * 3 - 0.4, ml + s * 3 + 0.4, YELLOW, "Metal", { solid = true })
			box(far, "JibChord", tipA, ma - 2, jy0 - 0.5, jy0 + 0.5, ml + s * 3 - 0.5, ml + s * 3 + 0.5, YELLOW, "Metal")
		end
		box(out, "JibTop", tipA, ma - 2, jy1 - 0.4, jy1 + 0.4, ml - 0.4, ml + 0.4, YELLOW, "Metal")
		box(far, "JibTop", tipA, ma - 2, jy1 - 0.5, jy1 + 0.5, ml - 0.5, ml + 0.5, YELLOW, "Metal")
		local a = ma - 2
		local i = 0
		while a - 5 >= tipA do
			i += 1
			for _, s in { -1, 1 } do
				rod(out, "JibLattice", a, jy0, ml + s * 3, a - 5, jy1, ml, 0.3, YELLOW, "Metal", { tier = if i % 2 == 0 then "fine" else nil }, true)
				rod(out, "JibLattice", a - 5, jy1, ml, a - 10, jy0, ml + s * 3, 0.3, YELLOW, "Metal", { tier = if i % 2 == 0 then "fine" else nil }, true)
			end
			box(out, "JibCross", a - 0.15, a + 0.15, jy0 - 0.15, jy0 + 0.15, ml - 3, ml + 3, YELLOW, "Metal", { tier = "fine" })
			a -= 10
		end
		-- The walkway along the jib's floor (you can walk out to the tip for the view), its rails.
		box(out, "JibWalk", tipA + 2, ma - 17, jy0 + 0.4, jy0 + 0.6, ml - 2.4, ml + 2.4, GALV, "DiamondPlate", { solid = true })
		-- (From the deck up onto the jib walk: five steps, a stringer each side.)
		for s = 1, 5 do
			box(out, "JibStep", ma - 10 - s * 1.4, ma - 10 - (s - 1) * 1.4, SLEW_Y + s * 1.12 - 0.3, SLEW_Y + s * 1.12, ml - 2.4, ml + 2.4, GALV, "DiamondPlate", { solid = true })
		end
		for _, sd in { -1, 1 } do
			rod(out, "JibStringer", ma - 10, SLEW_Y - 0.2, ml + sd * 2.5, ma - 17, jy0 + 0.4, ml + sd * 2.5, 0.25, YELLOW, "Metal", nil, true)
			rod(out, "JibStepRail", ma - 10, SLEW_Y + 3.4, ml + sd * 2.5, ma - 17, jy0 + 4, ml + sd * 2.5, 0.2, YELLOW, "Metal", nil, true)
		end
		-- (The name boards hung on the bottom chords' outer faces, standing on nothing else.)
		put(out, "JibName", "Block", (tipA + ma) / 2 + 30, jy0 + 2.6, ml + 3.45, 40, 4.4, 0.1, NAVY, "SmoothPlastic", { text = "VELORA SKYFRAME", textFace = "Back", tc = YELLOW })
		put(out, "JibName", "Block", (tipA + ma) / 2 + 30, jy0 + 2.6, ml - 3.45, 40, 4.4, 0.1, NAVY, "SmoothPlastic", { text = "VELORA SKYFRAME", textFace = "Front", tc = YELLOW })
		put(out, "TipLamp", "Ball", tipA, jy1 + 0.8, ml, 1, 1, 1, "#ff2a1a", "Neon", { tag = "beacon", light = { colour = "#ff3020", range = 16, brightness = 0.8 } })
		put(far, "TipLamp", "Ball", tipA, jy1 + 0.8, ml, 1.4, 1.4, 1.4, "#ff2a1a", "Neon", { tag = "beacon" })
		-- Pendants (bars from the apex to the jib and counter-jib).
		rod(out, "Pendant", ma + 0.5, apex, ml, tipA + 60, jy1, ml, 0.3, "#3b3d41", "Metal")
		rod(out, "Pendant", ma + 0.5, apex, ml, ma + 52, jy1, ml, 0.3, "#3b3d41", "Metal")
		rod(far, "Pendant", ma + 0.5, apex, ml, tipA + 60, jy1, ml, 0.5, "#3b3d41", "Metal")
		rod(far, "Pendant", ma + 0.5, apex, ml, ma + 52, jy1, ml, 0.5, "#3b3d41", "Metal")
		-- The counter-jib: a walk, the winch, the counterweights.
		box(out, "CounterJib", ma + 6, ma + 60, jy0 - 0.6, jy0 + 0.4, ml - 3.2, ml + 3.2, YELLOW, "Metal", { solid = true })
		box(far, "CounterJib", ma + 6, ma + 60, jy0 - 0.6, jy0 + 0.4, ml - 3.2, ml + 3.2, YELLOW, "Metal")
		for w = 0, 3 do
			box(out, "Counterweight", ma + 46 + w * 3.4, ma + 49 + w * 3.4, jy0 - 9, jy0 - 0.6, ml - 3, ml + 3, CONCRETE, "Concrete", { solid = true })
			box(far, "Counterweight", ma + 46 + w * 3.4, ma + 49 + w * 3.4, jy0 - 9, jy0 - 0.6, ml - 3, ml + 3, CONCRETE, "Concrete")
		end
		put(out, "Winch", "Cylinder", ma + 26, jy0 + 2, ml, 4, 3.2, 3.2, "#3b3d41", "Metal", { ry = HALF_PI, w = 4 })
		box(out, "WinchFrame", ma + 22, ma + 30, jy0 + 0.4, jy0 + 3.8, ml - 2.6, ml + 2.6, YELLOW_DARK, "Metal")
	end

	-- ---- Fine extras on the steel: welders' gear, bolt bags, a lunch spot -----------------------
	do
		local function weld(a: number, l: number, k: number)
			local y = floorY(k)
			put(out, "WelderBox", "Block", a, y + 0.7, l, 1.8, 1.4, 1.2, "#1f5aa6", "Metal", { tier = "fine" })
			put(out, "Gas", "Cylinder", a, y + 1.5, l + 1.4, 3, 0.7, 0.7, "#2f7d4a", "Metal", { rz = HALF_PI, tier = "fine" })
			put(out, "Sparks", "Block", a, y + 0.15, l - 1.3, 0.3, 0.3, 0.3, "#ffd27a", "Neon", { tier = "fine", fx = "sparks", t = 0.5 })
		end
		weld(-47.7, 12, 26)
		weld(40, -46, 32)
		weld(47.7, -6, 37)
		local function bolts(a: number, l: number, k: number)
			put(out, "BoltBag", "Egg", a, floorY(k) + 0.6, l, 1.4, 1.2, 1.2, "#6b5a3a", "Fabric", { tier = "fine" })
		end
		bolts(-24, -24.8, 29)
		bolts(48, 23, 35)
		bolts(-6, 48, 39)
		-- A forgotten hard hat on the core deck, a lunch spot on the F40 deck (cooler, crates).
		put(out, "HardHat", "Egg", -15, floorY(30) + 0.4, 9, 1.2, 0.7, 1.2, "#ffd23f", "SmoothPlastic", { tier = "fine" })
		box(out, "Cooler", -24.5, -22, floorY(40), floorY(40) + 1.6, 35, 37, "#2f6bb0", "Plastic", { tier = "fine" })
		box(out, "Crate", -24.5, -21.5, floorY(40), floorY(40) + 2.2, 38, 41, "#a37c4c", "WoodPlanks", { tier = "fine" })
		for _, t in PropDetail.crate(3, 2.2, 3) do
			put(out, t.n, "Block", -23 + t.x, floorY(40) + 1.1 + t.y, 39.5 + t.z, t.w, t.h, t.d, PropDetail.POST, "Wood", { tier = "fine", rz = if t.rz ~= 0 then t.rz else nil })
		end
	end
	return out, far
end

-- Every piece of the site (cached).
function Skyframe.pieces(): { Piece }
	if not CACHE then
		local out, far = build()
		CACHE, FAR_CACHE = out, far
	end
	return CACHE :: { Piece }
end
-- The silhouette (cached): drawn from far off, gone once the site's built near.
function Skyframe.farPieces(): { Piece }
	Skyframe.pieces()
	return FAR_CACHE :: { Piece }
end

-- (Made now, so the movers, ladders and loose planks lists are there for everyone.)
Skyframe.pieces()

-- A fine piece's band (client/Skyframe builds the bands near the player).
function Skyframe.bandOf(y: number): number
	return math.floor((y - G) / (FH * Skyframe.BAND))
end

-- The moving platforms' pieces: built at the mover's start, moved by the client each frame.
-- (Their tops at the run's start: (a0, y0, l0).)
function Skyframe.moverPieces(m: Mover): { Piece }
	local out: { Piece } = {}
	local tag = `mover:{m.id}`
	local a, y, l = m.a0, m.y0, m.l0
	local w, d = m.w, m.d
	if m.kind == "scissor" then
		box(out, "LiftDeck", a - w / 2, a + w / 2, y - 0.4, y, l - d / 2, l + d / 2, "#1f5aa6", "DiamondPlate", { solid = true, tag = tag })
		-- Rails on the sides you don't get on or off by (a chain across the open ones, fine).
		local open = m.open or {}
		for _, sd in { { "-a", -1, 0 }, { "+a", 1, 0 }, { "-l", 0, -1 }, { "+l", 0, 1 } } do
			local isOpen = table.find(open, sd[1]) ~= nil
			local ca, cl = a + sd[2] * (w / 2 - 0.1), l + sd[3] * (d / 2 - 0.1)
			local sw, sd2 = if sd[2] ~= 0 then 0.2 else w, if sd[2] ~= 0 then d else 0.2
			if isOpen then
				put(out, "LiftChain", "Block", ca, y + 3.0, cl, if sd[2] ~= 0 then 0.08 else w - 0.4, 0.08, if sd[2] ~= 0 then d - 0.4 else 0.08, YELLOW, "Metal", { tag = tag, tier = "fine" })
			else
				put(out, "LiftRail", "Block", ca, y + 3.3, cl, sw, 0.2, sd2, YELLOW, "Metal", { solid = true, tag = tag })
				put(out, "LiftMidRail", "Block", ca, y + 1.7, cl, sw, 0.15, sd2, YELLOW, "Metal", { solid = true, tag = tag })
			end
		end
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			put(out, "LiftPost", "Block", a + q[1] * (w / 2 - 0.1), y + 1.7, l + q[2] * (d / 2 - 0.1), 0.2, 3.4, 0.2, YELLOW, "Metal", { tag = tag })
		end
		box(out, "LiftToe", a - w / 2, a + w / 2, y, y + 0.5, l - d / 2, l - d / 2 + 0.15, YELLOW, "Metal", { tag = tag })
		box(out, "LiftToe", a - w / 2, a + w / 2, y, y + 0.5, l + d / 2 - 0.15, l + d / 2, YELLOW, "Metal", { tag = tag })
		-- (The crossed arms are stretched by the client: tagged scissorArm.)
		for _, s in { -1, 1 } do
			box(out, "ScissorArm", a + s * (w / 2 - 0.4) - 0.2, a + s * (w / 2 - 0.4) + 0.2, y - 1.4, y - 0.4, l - d / 2 + 0.6, l + d / 2 - 0.6, "#3b3d41", "Metal", { tag = `arm:{m.id}` })
		end
	elseif m.kind == "hoist" then
		-- The cage: floor, roof, mesh walls on three sides, the gate on the building side (-l).
		box(out, "CageFloor", a - w / 2, a + w / 2, y - 0.4, y, l - d / 2, l + d / 2, GALV, "DiamondPlate", { solid = true, tag = tag })
		box(out, "CageRoof", a - w / 2, a + w / 2, y + 8.4, y + 8.8, l - d / 2, l + d / 2, YELLOW, "Metal", { solid = true, tag = tag })
		for _, s in { -1, 1 } do
			box(out, "CageWall", a + s * w / 2 - 0.1, a + s * w / 2 + 0.1, y, y + 8.4, l - d / 2, l + d / 2, GALV_DARK, "Fabric", { t = 0.35, solid = true, tag = tag })
			box(out, "CageFrame", a + s * w / 2 - 0.2, a + s * w / 2 + 0.2, y, y + 8.4, l - d / 2 - 0.2, l - d / 2 + 0.2, YELLOW, "Metal", { tag = tag })
		end
		box(out, "CageWall", a - w / 2, a + w / 2, y, y + 8.4, l + d / 2 - 0.1, l + d / 2 + 0.1, GALV_DARK, "Fabric", { t = 0.35, solid = true, tag = tag })
		box(out, "CageGate", a - w / 2 + 0.2, a + w / 2 - 0.2, y, y + 7, l - d / 2 - 0.1, l - d / 2 + 0.1, YELLOW, "Fabric", { t = 0.3, solid = true, tag = "gate:hoist" })
		box(out, "CagePanel", a + w / 2 - 1.6, a + w / 2 - 0.3, y + 3.2, y + 5.2, l + d / 2 - 0.6, l + d / 2 - 0.2, "#3b3d41", "Metal", { tag = tag })
		put(out, "CageButton", "Ball", a + w / 2 - 0.95, y + 4.6, l + d / 2 - 0.65, 0.35, 0.35, 0.35, "#2fd25a", "Neon", { tag = tag })
		put(out, "CageLamp", "Block", a, y + 8.2, l, 1.4, 0.2, 1.4, "#fff2c8", "Neon", { tag = tag, light = { colour = "#ffe7b0", range = 12, brightness = 0.6 } })
		put(out, "CageName", "Block", a + w / 2 + 0.12, y + 6.6, l, 0.06, 1.4, 6, YELLOW, "SmoothPlastic", { text = "SKYFRAME HOIST", textFace = "Right", tc = BLACK, tag = tag })
	elseif m.kind == "goods" then
		box(out, "GoodsDeck", a - w / 2, a + w / 2, y - 0.4, y, l - d / 2, l + d / 2, GALV, "DiamondPlate", { solid = true, tag = tag })
		for _, s in { -1, 1 } do
			box(out, "GoodsRail", a - w / 2, a + w / 2, y, y + 3.6, l + s * d / 2 - 0.1, l + s * d / 2 + 0.1, YELLOW, "Metal", { solid = true, tag = tag })
		end
		box(out, "GoodsRail", a + w / 2 - 0.2, a + w / 2, y, y + 3.6, l - d / 2, l + d / 2, YELLOW, "Metal", { solid = true, tag = tag })
		box(out, "GoodsLoad", a + 1, a + 4.5, y, y + 1.6, l - 4.5, l - 1.5, PLY, "WoodPlanks", { solid = true, tag = tag })
	elseif m.kind == "load" then
		-- A bundle of four beams strapped together, slings up to the hook block, the rope up to the
		-- trolley on the jib (the rope and trolley move with it: tagged, stretched by the client).
		for b = 0, 3 do
			local bl = l - 1.5 + b
			box(out, "BundleBeam", a - w / 2, a + w / 2, y - 0.9, y, bl - 0.5, bl + 0.5, STEEL, "Metal", { solid = true, tag = tag })
		end
		for _, s in { -3, 3 } do
			box(out, "Strap", a + s - 0.2, a + s + 0.2, y - 1.0, y + 0.05, l - 2.1, l + 2.1, "#f2a20a", "Fabric", { tag = tag })
			rod(out, "Sling", a + s, y + 0.1, l, a, y + 5, l, 0.15, "#3b3d41", "Metal", { tag = tag })
		end
		box(out, "HookBlock", a - 0.8, a + 0.8, y + 5, y + 7, l - 0.5, l + 0.5, YELLOW, "Metal", { tag = tag })
		put(out, "Hook", "Block", a, y + 4.8, l, 0.3, 0.8, 0.3, "#3b3d41", "Metal", { tag = tag })
		-- (The rope: from the hook block to the jib; its length set by the client.)
		box(out, "Rope", a - 0.1, a + 0.1, y + 7, SLEW_Y + 4.6, l - 0.1, l + 0.1, "#2b2c2f", "Metal", { tag = `rope:{m.id}` })
		box(out, "Trolley", a - 1.6, a + 1.6, SLEW_Y + 4.0, SLEW_Y + 4.8, l - 3, l + 3, YELLOW_DARK, "Metal", { tag = tag })
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Where you are.

-- Inside the hoarding (anywhere up to the crane's top).
function Skyframe.inside(x: number, y: number, z: number): boolean
	local a, l = Skyframe.toSite(x, z)
	return math.abs(a) < Skyframe.FENCE - 0.5 and math.abs(l) < Skyframe.FENCE - 0.5 and y > G - 6 and y < SLEW_Y + 80
end
-- Near the site (for building it): within r of the block's middle (flat).
function Skyframe.near(x: number, z: number, r: number): boolean
	local a, l = Skyframe.toSite(x, z)
	return a * a + l * l < r * r
end

-- Whether the player whose feet are at (x, y, z), having reached checkpoint k, has fallen (the
-- screen fades and they're put back at checkpoint k): more than DROP below k's floor, inside the
-- hoarding. (Checkpoint 1 is the yard: nothing to fall from there.)
Skyframe.DROP = 8
function Skyframe.fell(x: number, y: number, z: number, k: number): boolean
	if k <= 1 then
		return false
	end
	local c = Skyframe.CHECKS[k]
	if not c then
		return false
	end
	local a, l = Skyframe.toSite(x, z)
	if math.abs(a) > Skyframe.FENCE + 40 or math.abs(l) > Skyframe.FENCE + 40 then
		return false
	end
	return y < c.y - 3.2 - Skyframe.DROP
end

-- The hoist's gate: open (not solid) while it waits at a landing.
function Skyframe.gateOpen(t: number): boolean
	local _, waiting = Skyframe.moverK(HOIST, t)
	return waiting
end

-- The world position of a site point (a, y, l).
function Skyframe.at(a: number, y: number, l: number): (number, number, number)
	local x, z = Skyframe.toWorld(a, l)
	return x, y, z
end

-- The Warp menu's way back (once found): on foot on the sidewalk outside the loose panel, facing
-- it (as the sewer's and the ice cave's: by the way in, not in).
function Skyframe.warpSpot(): { [string]: number }
	local g = Skyframe.GAP
	local x, z = Skyframe.toWorld(g.a - 9, g.l)
	local lx, lz = Skyframe.toWorld(g.a, g.l)
	return { x = x, y = Skyframe.STREET_Y + 0.4, z = z, lx = lx, lz = lz }
end

return Skyframe
