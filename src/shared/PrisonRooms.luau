--!strict
-- Inside Blackgull's Cell Block C (shared/PrisonPlaces has its shell): a hall of three floors, nine
-- cells a side, caged walkways, two flights of steel stairs at the west end and one at the east, a
-- bridge across each upper floor. What's the same for everyone is spots for client/Farmland; what's a
-- player's own (whose keepsake is in which cell, the gates, Vane's door) is lists of pieces for
-- client/PrisonBlock, each about its own middle. Plain arithmetic, for the tests and previews too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Gull = shared("Blackgull")
local Kit = shared("PrisonKit")
local Prison = shared("Prison")

local Rooms = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod, span, hash = Kit.box, Kit.post, Kit.rod, Kit.span, Kit.hash
local TOP = Gull.TOP
local HALF_PI = math.pi / 2
local IRON, STEEL, CREAM = Kit.IRON, Kit.STEEL, Kit.CREAM
local PAINT, PAINT_D, LINE = "#cfc8b2", "#5d7a6b", "#3f574c" -- the old two-tone paint and its line
local FLOOR, SLAB = "#7a7f80", "#8a8f90"
local RAIL = "#4d6a78"

-- ---- Where things are (the island's own frame) -----------------------------------------------------------

Rooms.STEP = 17 -- floor to floor
Rooms.U0, Rooms.U1 = -38, 162 -- its inside, west to east
Rooms.V0, Rooms.V1 = -42, 26
Rooms.HIGH = 57 -- floor to ceiling
Rooms.SLOT = 20
Rooms.LIP = 0.3 -- the hall's floor stands this far over the ground
-- The two sides: their cells' fronts, their walkways' edges.
Rooms.SIDES = {
	{ back = -42, front = -25.5, edge = -18, out = 1 },
	{ back = 26, front = 9.5, edge = 2, out = -1 },
}
Rooms.DOOR_U = 12 -- the main door's middle (the south side's third place on the ground floor)
Rooms.DOOR_W = 18 -- and how wide it is
Rooms.GATE_U = { 42, 102 } -- the walkway gates' places along each side
Rooms.BRIDGE_U = 72
Rooms.STAIRS = {
	-- { from u, floor, to u, floor, v, how wide }
	{ 2, 0, -27, 1, -14.4, 6 },
	{ -27, 1, -2, 2, -2, 6 },
	{ 151, 1, 126, 2, -13.6, 6 },
}
Rooms.DECKS = {
	-- { u0, u1, v0, v1, floor, posts at u... }: landings joining the stairs to the walkways
	{ -38, -27, -18, 2, 1 },
	{ -2, 8, -18, 2, 2, -1.4, 3.2 },
	{ 151, 162, -18, -9.6, 1, 158.2, 161.4 },
	{ 116, 126, -18, -9.6, 2, 116.6, 121.8 },
}
Rooms.DESK = { u = 72, v = -8 }
Rooms.STASH = { u = 146, v = -26 } -- the soap chess set (shared/PrisonStashes)

function Rooms.slotU(slot: number): number
	return Rooms.U0 + (slot - 0.5) * Rooms.SLOT
end
-- The slot (1 to 10, west to east) of the k-th cell in a row: one place in each row isn't a cell.
function Rooms.slotOf(floor: number, side: number, k: number): number
	if floor > 1 then
		return k + 1 -- (the stairs' end)
	elseif side == 2 then
		return if k < 3 then k else k + 1 -- (the main door)
	end
	return k -- (the laundry's the last)
end
-- A cell's front, the middle of its doorway at floor height: { u, y, v }, and which way it faces (v).
function Rooms.door(n: number): { u: number, y: number, v: number, out: number }
	local floor, side, k = Prison.cellOf(n)
	local S = Rooms.SIDES[side]
	return { u = Rooms.slotU(Rooms.slotOf(floor, side, k)) + 4.5, y = TOP + Rooms.LIP + (floor - 1) * Rooms.STEP, v = S.front, out = S.out }
end
-- The middle of cell n's floor.
function Rooms.cell(n: number): { u: number, y: number, v: number, out: number }
	local floor, side, k = Prison.cellOf(n)
	local S = Rooms.SIDES[side]
	return { u = Rooms.slotU(Rooms.slotOf(floor, side, k)), y = TOP + Rooms.LIP + (floor - 1) * Rooms.STEP, v = (S.back + S.front) / 2, out = S.out }
end
-- The block's shell (shared/PrisonPlaces draws it from outside): a window high in the back wall of every
-- cell, so you see into each from the yard and out of it from the bunk; at the ends, windows on the hall.
do
	local B = { u = 62, v = -8, w = 204, d = 72 }
	local at: { [string]: { any } } = { n = {}, s = {}, e = {}, w = {} }
	local shut: { [string]: boolean } = {}
	for floor = 1, 3 do
		local y = TOP + Rooms.LIP + (floor - 1) * Rooms.STEP + 10.4
		for side = 1, 2 do
			local key = if side == 1 then "n" else "s"
			local taken = {}
			local function window(slot: number, u: number)
				table.insert(at[key], { a = (if side == 1 then -1 else 1) * (u - B.u), y = y, floor = floor - 1, k = slot, w = 4.6, h = 5 })
			end
			for k = 1, Prison.ROW do
				local n = Prison.cellNo(floor, side, k)
				local slot = Rooms.slotOf(floor, side, k)
				taken[slot] = true
				window(slot, Rooms.slotU(slot) + 3.4 * (if n % 2 == 0 then -1 else 1))
			end
			for slot = 1, 10 do
				-- (The laundry's, and the bricked-up ends': blinds. None over the main door.)
				if not taken[slot] and not (floor == 1 and side == 2) then
					window(slot, Rooms.slotU(slot))
					shut[`{key}{floor - 1}{slot}`] = true
				end
			end
		end
		for i, a in { -8, 8 } do
			for _, key in { "e", "w" } do
				table.insert(at[key], { a = a, y = y, floor = floor - 1, k = i, w = 5, h = 7 })
			end
		end
	end
	Rooms.SHELL = {
		u = B.u, v = B.v, w = B.w, d = B.d, y = TOP, h = 58, c = Kit.BRICK, floors = 3, first = 9, step = 17, win = { 5, 8 }, lit = 0.5, glow = "blind", seed = 1,
		doors = { { side = "s", a = Rooms.DOOR_U - B.u, w = 18, h = 16 } }, at = at,
		look = function(side: string, u: number, _: number, floor: number): string
			return if shut[`{side}{floor}{math.floor((u - Rooms.U0) / Rooms.SLOT) + 1}`] then "blind" else "open"
		end,
	}
end
-- Whether a point of the island's frame is inside the block.
function Rooms.inBlock(u: number, y: number, v: number): boolean
	return u > Rooms.U0 - 1 and u < Rooms.U1 + 1 and v > Rooms.V0 - 1 and v < Rooms.V1 + 1 and y > TOP - 6 and y < TOP + Rooms.HIGH + 2
end
-- The gate i (shared/Prison GATES): its middle at floor height, and whether it's across the bridge.
function Rooms.gate(i: number): { u: number, y: number, v: number, w: number, bridge: boolean }
	local g = Prison.GATES[i]
	local y = TOP + Rooms.LIP + (g.floor - 1) * Rooms.STEP
	if g.at == 3 then
		return { u = Rooms.BRIDGE_U, y = y, v = -8, w = 8, bridge = true }
	end
	local S = Rooms.SIDES[g.side]
	return { u = Rooms.GATE_U[g.at], y = y, v = (S.front + S.edge) / 2, w = math.abs(S.edge - S.front), bridge = false }
end
-- The three record cards, and the four levers by the desk.
Rooms.CARDS = {
	{ u = 66.4, y = TOP + Rooms.LIP + 4.3, v = -8 }, -- on the desk
	{ u = 152, y = TOP + Rooms.LIP + 4.35, v = -34 }, -- in the laundry
	{ u = -33, y = TOP + Rooms.LIP + Rooms.STEP + 4.3, v = -8 }, -- on the stairs' first landing
}
Rooms.LEVERS = {}
for i = 1, Prison.LEVERS do
	Rooms.LEVERS[i] = { u = 104 - i * 4, y = TOP + Rooms.LIP + 3.4, v = -8 }
end
Rooms.PLAN = { u = 94, y = TOP + Rooms.LIP + 11, v = -9.6, w = 24, h = 8 } -- the gates' board over them

-- ---- Pieces -------------------------------------------------------------------------------------------------

-- An upright grille of bars between two points of a floor plan, y0 to y1 (solid, by one unseen block).
local function bars(out: Out, u0: number, v0: number, u1: number, v1: number, y0: number, y1: number, gap: number, c: string, solid: boolean?, bare: string?)
	local long = math.sqrt((u1 - u0) ^ 2 + (v1 - v0) ^ 2)
	local turn = -math.atan2(v1 - v0, u1 - u0)
	local n = math.max(1, math.floor(long / gap + 0.5))
	-- (bare: the end with a door post there already, so no bar.)
	for k = if bare == "first" then 1 else 0, if bare == "last" then n - 1 else n do
		local t = k / n
		box(out, "CageBar", "Block", u0 + (u1 - u0) * t, (y0 + y1) / 2, v0 + (v1 - v0) * t, 0.26, y1 - y0, 0.26, c, "Metal", { lod = "near" })
	end
	if solid then
		box(out, "CageBlock", "Block", (u0 + u1) / 2, (y0 + y1) / 2, (v0 + v1) / 2, long, y1 - y0, 0.4, c, "Metal", { lod = "near", t = 1, solid = true, ry = turn })
	end
end
-- A length of rail with it: top, middle and foot.
local function rail(out: Out, u0: number, v0: number, u1: number, v1: number, y: number, c: string)
	for i, h in { 0.35, 2.1, 3.9 } do
		span(out, "CageRail", "Block", { u0, y + h, v0 }, { u1, y + h, v1 }, if i == 3 then 0.5 else 0.3, if i == 3 then 0.4 else 0.3, c, "Metal", { lod = "near" })
	end
end
-- A steel stair from (u0, y0) to (u1, y1) along u, w wide about v, over one smooth unseen ramp.
local function stairs(out: Out, u0: number, y0: number, u1: number, y1: number, v: number, w: number)
	local n = math.floor((y1 - y0) / 1.1)
	local dir = if u1 > u0 then 1 else -1
	local run = math.abs(u1 - u0)
	for k = 1, n do
		local t = (k - 0.5) / n
		box(out, "StairTread", "Block", u0 + (u1 - u0) * t, y0 + (y1 - y0) * k / n - 0.25, v, run / n + 0.35, 0.35, w, STEEL, "DiamondPlate", { lod = "near" })
	end
	-- (A step's edge catches nobody: they walk the ramp.)
	local long = math.sqrt(run * run + (y1 - y0) ^ 2)
	local ramp = box(out, "StairRamp", "Block", (u0 + u1) / 2, (y0 + y1) / 2 - 0.42, v, long, 0.6, w, STEEL, "Metal", { lod = "near", t = 1, solid = true })
	ramp.rz = math.atan2(y1 - y0, run) * dir
	for _, s in { -1, 1 } do
		local e = v + s * (w / 2 + 0.15)
		span(out, "StairSide", "Block", { u0, y0 - 0.5, e }, { u1, y1 - 0.5, e }, 0.35, 1.5, RAIL, "Metal", { lod = "near" })
		span(out, "StairRail", "Block", { u0, y0 + 3.7, e }, { u1, y1 + 3.7, e }, 0.4, 0.4, RAIL, "Metal", { lod = "near" })
		span(out, "StairRail", "Block", { u0, y0 + 2, e }, { u1, y1 + 2, e }, 0.24, 0.24, RAIL, "Metal", { lod = "near" })
		for k = 0, 5 do
			local t = k / 5
			box(out, "StairPost", "Block", u0 + (u1 - u0) * t, y0 + (y1 - y0) * t + 1.7, e, 0.3, 4, 0.3, RAIL, "Metal", { lod = "near" })
		end
		local wall = box(out, "StairGuard", "Block", (u0 + u1) / 2, (y0 + y1) / 2 + 2.6, e, long, 5, 0.3, RAIL, "Metal", { lod = "near", t = 1, solid = true })
		wall.rz = ramp.rz
	end
end

-- A cell's insides: bunk, toilet, basin, shelf, its window's moonlight and its number. (Everything in
-- the cell's own frame: a along u, o out from its back wall.)
local BLANKETS = { "#7d8a94", "#8a7a5c", "#6d7f6a", "#86706c" }
local function cell(out: Out, n: number)
	local C = Rooms.cell(n)
	local floor, side = Prison.cellOf(n)
	local S = Rooms.SIDES[side]
	local s = S.out
	local y = C.y
	local flip = if n % 2 == 0 then -1 else 1
	local function put(name: string, shape: string, a: number, h: number, o: number, w: number, hh: number, d: number, c: string, m: string?, e: { [string]: any }?): Piece
		return box(out, name, shape, C.u + a * flip, y + h, S.back + s * o, w, hh, d, c, m, e)
	end
	-- The bunk along a side wall: two beds, or one and a rolled mattress.
	for b = 0, 1 do
		local h = 2.1 + b * 4.2
		put("BunkFrame", "Block", -7.4, h, 5.2, 3.9, 0.4, 8.6, IRON, "Metal", { lod = "near", solid = b == 0 })
		local roll = hash(n, 11 + b) < 0.3
		if roll then
			put("Mattress", "Block", -7.4, h + 0.35, 5.2, 3.6, 0.3, 8.2, "#8d8a7c", "Fabric", { lod = "fine" })
			put("MattressRoll", "Cylinder", -7.4, h + 1.1, 2.2, 3.5, 1.7, 1.7, "#a9a594", "Fabric", { lod = "fine" })
		else
			put("Mattress", "Block", -7.4, h + 0.5, 5.2, 3.6, 0.7, 8.2, "#b9b5a4", "Fabric", { lod = "near" })
			put("Blanket", "Block", -7.4, h + 0.66, 6.68, 3.8, 0.7, 5.4, BLANKETS[(n + b) % 4 + 1], "Fabric", { lod = "fine" })
			put("Pillow", "Egg", -7.4, h + 1.1, 1.9, 2.8, 0.8, 1.5, "#ddd8c6", "Fabric", { lod = "fine" })
		end
	end
	for _, o in { 0.9, 9.5 } do
		for _, a in { -9.2, -5.6 } do
			put("BunkPost", "Block", a, 3.7, o, 0.32, 7.4, 0.32, IRON, "Metal", { lod = "near" })
		end
	end
	-- Toilet and basin on the back wall.
	put("PanFoot", "Block", 1.2, 0.7, 1.9, 1, 1.4, 1.8, "#dcdad0", "SmoothPlastic", { lod = "fine" })
	put("Pan", "Egg", 1.2, 1.5, 2.3, 1.9, 1.1, 2.6, "#e6e4da", "SmoothPlastic", { lod = "near" })
	put("Cistern", "Block", 1.2, 2.9, 0.8, 2.1, 1.7, 1, "#e6e4da", "SmoothPlastic", { lod = "near" })
	put("Basin", "Block", 5.6, 3, 1.3, 2.6, 0.9, 2, "#e6e4da", "SmoothPlastic", { lod = "near" })
	put("BasinBowl", "Block", 5.6, 3.42, 1.4, 1.9, 0.12, 1.3, "#a9b0b0", "SmoothPlastic", { lod = "fine" })
	put("Tap", "Block", 5.6, 3.9, 0.8, 0.24, 0.8, 0.5, STEEL, "Metal", { lod = "fine" })
	put("BasinPipe", "Block", 5.6, 1.3, 0.7, 0.36, 2.6, 0.36, STEEL, "Metal", { lod = "fine" })
	-- The barred window high up: a real one, through the block's own wall (Rooms.WINDOWS).
	for _, q in { -1, 1 } do
		put("CellWindowJamb", "Block", 3.4 + q * 2.44, 10.4, 0.2, 0.4, 5, 0.4, SLAB, "Concrete", { lod = "near" })
	end
	put("CellWindowHead", "Block", 3.4, 13.1, 0.2, 5.4, 0.4, 0.4, SLAB, "Concrete", { lod = "near" })
	put("CellWindowSill", "Block", 3.4, 7.7, 0.4, 5, 0.5, 0.9, SLAB, "Concrete", { lod = "fine" })
	-- Marks scratched on the wall, one a day.
	if hash(n, 5) < 0.6 then
		for k = 0, 2 + math.floor(hash(n, 6) * 3) do
			local w = put("Tally", "Block", -3.2 + (k % 3) * 1.5, 6.6 - math.floor(k / 3) * 1.4, 0.1, 1.1, 0.12, 0.08, "#efe9d6", "SmoothPlastic", { lod = "fine" })
			w.rz = 0.5 * flip
			for q = 0, 3 do
				put("Tally", "Block", -3.6 + (k % 3) * 1.5 + q * 0.27, 6.6 - math.floor(k / 3) * 1.4, 0.1, 0.1, 0.95, 0.08, "#efe9d6", "SmoothPlastic", { lod = "fine" })
			end
		end
	end
	-- Its number over the door.
	local plate = box(out, "CellNumber", "Block", C.u - 4.6, y + 13.2, S.front + s * 0.6, 3.4, 1.9, 0.2, "#39434d", "Metal", { lod = "near", text = tostring(n), tc = CREAM, ts = "none", pad = 0.1, noFrame = true, dressed = true })
	plate.ry = if s > 0 then math.pi else 0
end
-- The bars across a place's front, a doorway left 5.4 wide (its door is hung apart).
local function front(out: Out, slot: number, side: number, y: number)
	local S = Rooms.SIDES[side]
	local u = Rooms.slotU(slot)
	local v = S.front
	local d0, d1 = u + 4.5 - 2.7, u + 4.5 + 2.7
	local a0, a1 = u - 9.6, u + 9.6
	bars(out, a0, v, d0, v, y, y + 12, 1.25, RAIL, true, "last")
	bars(out, d1, v, a1, v, y, y + 12, 1.2, RAIL, true, "first")
	for _, h in { 0.3, 4.2, 9.4 } do
		box(out, "CellRail", "Block", (a0 + d0) / 2, y + h, v, d0 - a0, 0.5, 0.5, RAIL, "Metal", { lod = "near" })
		box(out, "CellRail", "Block", (d1 + a1) / 2, y + h, v, a1 - d1, 0.5, 0.5, RAIL, "Metal", { lod = "near" })
	end
	for _, q in { d0, d1 } do
		box(out, "DoorPost", "Block", q, y + 6, v, 0.6, 12, 0.8, "#3d5663", "Metal", { lod = "near" })
	end
	box(out, "CellLintel", "Block", u, y + 13.9, v, 20, 3.8, 1, PAINT, "Concrete", { lod = "near", solid = true })
	box(out, "CellLintelLine", "Block", u, y + 12.1, v, 19.4, 0.4, 1.3, LINE, "Metal", { lod = "near" })
end
-- A cell's barred door, about the middle of its doorway at floor height.
function Rooms.cellDoor(): Out
	local out: Out = {}
	for k = 0, 4 do
		box(out, "DoorBar", "Block", -2.2 + k * 1.1, 5.9, 0, 0.3, 11.4, 0.3, RAIL, "Metal")
	end
	for _, h in { 0.5, 4.2, 9.4, 11.4 } do
		box(out, "DoorRail", "Block", 0, h, 0, 4.9, 0.5, 0.45, RAIL, "Metal")
	end
	box(out, "DoorLock", "Block", 1.7, 5.3, 0.1, 1.3, 1.6, 0.8, "#b58a3c", "Metal")
	box(out, "DoorKeyhole", "Block", 1.7, 5.3, 0.55, 0.24, 0.6, 0.06, "#1d2530", "SmoothPlastic")
	box(out, "DoorBlock", "Block", 0, 6, 0, 5, 12, 0.5, RAIL, "Metal", { t = 1, solid = true })
	return out
end
-- A walkway gate w wide, 15 high, about its middle at floor height, across the walkway (along z).
function Rooms.gateLeaf(w: number): Out
	local out: Out = {}
	local n = math.floor(w / 1.2)
	for k = 0, n do
		box(out, "GateBar", "Block", 0, 7.4, -w / 2 + 0.2 + k * (w - 0.4) / n, 0.34, 14.6, 0.34, "#d9b23a", "Metal")
	end
	for _, h in { 0.4, 5, 10, 14.4 } do
		box(out, "GateRail", "Block", 0, h, 0, 0.5, 0.6, w, "#d9b23a", "Metal")
	end
	box(out, "GateBlock", "Block", 0, 7.6, 0, 0.6, 15.2, w, "#d9b23a", "Metal", { t = 1, solid = true })
	return out
end

-- The hall: its floor, ceiling, walls' paint, slabs, walkways, stairs, bridges, lamps.
local function hallPieces(out: Out)
	local y0 = TOP + Rooms.LIP
	local U0, U1, V0, V1 = Rooms.U0, Rooms.U1, Rooms.V0, Rooms.V1
	local mid, wide = (U0 + U1) / 2, U1 - U0
	local holes = Kit.holes(Rooms.SHELL)
	box(out, "HallFloor", "Block", mid, y0 - 0.5, (V0 + V1) / 2, wide, 1, V1 - V0, FLOOR, "Concrete", { lod = "near", solid = true })
	-- (Worn flagstones down the middle, two shades.)
	for i = 0, 19 do
		for j = 0, 1 do
			if (i + j) % 2 == 0 then
				box(out, "HallTile", "Block", U0 + 5 + i * 10, y0 + 0.02, -13 + j * 10, 9.8, 0.1, 9.8, "#6d7374", "Concrete", { lod = "near" })
			end
		end
	end
	for _, v in { -18.2, 2.2 } do
		box(out, "HallLine", "Block", mid, y0 + 0.06, v, wide, 0.12, 0.5, "#c9a24a", "SmoothPlastic", { lod = "near" })
	end
	box(out, "HallCeiling", "Block", mid, TOP + Rooms.HIGH + 0.5, (V0 + V1) / 2, wide, 1, V1 - V0, "#565f66", "WoodPlanks", { lod = "near", solid = true })
	for k = 0, 6 do
		box(out, "RoofTruss", "Block", U0 + 14 + k * 28.6, TOP + Rooms.HIGH - 1, -8, 1.2, 1.8, 26, IRON, "Metal", { lod = "near" })
	end
	-- The dividing walls between places, painted two-tone, on each floor.
	for floor = 1, 3 do
		local y = y0 + (floor - 1) * Rooms.STEP
		for side, S in Rooms.SIDES do
			local v = (S.back + S.front) / 2
			local d = math.abs(S.front - S.back)
			for i = 1, 9 do
				local u = U0 + i * Rooms.SLOT
				box(out, "CellWall", "Block", u, y + 8, v, 0.8, 16, d, PAINT, "Concrete", { lod = "near", solid = true })
				box(out, "CellWallLow", "Block", u, y + 2.7, v, 0.92, 5.4, d - 0.1, PAINT_D, "Concrete", { lod = "near" })
				box(out, "CellWallLine", "Block", u, y + 5.5, v, 0.96, 0.24, d - 0.1, LINE, "SmoothPlastic", { lod = "fine" })
			end
			-- (The back wall's paint.)
			-- (Not across the main door: open, it still looked shut, Studio 2026-12-28.)
			local runs = { { U0, U1 } }
			if floor == 1 and S.out < 0 then
				runs = { { U0, Rooms.DOOR_U - Rooms.DOOR_W / 2 }, { Rooms.DOOR_U + Rooms.DOOR_W / 2, U1 } }
			end
			for _, r in runs do
				local at, w = (r[1] + r[2]) / 2, r[2] - r[1]
				for _, h in Kit.cut(r[1], r[2], y, y + 16, holes[if side == 1 then "n" else "s"]) do
					box(out, "BackPaint", "Block", (h[1] + h[2]) / 2, (h[3] + h[4]) / 2, S.back + S.out * 0.05, h[2] - h[1], h[4] - h[3], 0.1, PAINT, "Concrete", { lod = "near" })
				end
				box(out, "BackPaintLow", "Block", at, y + 2.7, S.back + S.out * 0.08, w, 5.4, 0.1, PAINT_D, "Concrete", { lod = "near" })
			end
			-- The next floor's slab, its edge striped.
			if floor < 3 then
				local e = S.edge
				box(out, "Walkway", "Block", mid, y + Rooms.STEP - 0.6, (S.back + e) / 2, wide, 1.2, math.abs(e - S.back), SLAB, "Concrete", { lod = "near", solid = true })
				box(out, "WalkwayEdge", "Block", mid, y + Rooms.STEP - 0.6, e + S.out * 0.1, wide, 1.4, 0.4, RAIL, "Metal", { lod = "near" })
				box(out, "WalkwayPipe", "Block", mid, y + Rooms.STEP - 1.7, S.front + S.out * 1.2, wide, 0.7, 0.7, "#8a4a38", "Metal", { lod = "near" })
			end
		end
		for _, s in { -1, 1 } do
			local u = if s < 0 then U0 + 0.05 else U1 - 0.05
			for _, h in Kit.cut(V0, V1, y - 0.5, y + 16.5, holes[if s < 0 then "w" else "e"]) do
				box(out, "EndPaint", "Block", u, (h[3] + h[4]) / 2, (h[1] + h[2]) / 2, 0.1, h[4] - h[3], h[2] - h[1], PAINT, "Concrete", { lod = "near" })
			end
			box(out, "EndPaintLow", "Block", u - s * 0.05, y + 2.7, -8, 0.1, 5.4, V1 - V0, PAINT_D, "Concrete", { lod = "near" })
		end
	end
	-- The walkways' cages, broken where a landing or the bridge comes off them.
	for floor = 2, 3 do
		local y = y0 + (floor - 1) * Rooms.STEP
		local top = y + 15.6
		for side, S in Rooms.SIDES do
			local gaps = { { Rooms.BRIDGE_U - 4, Rooms.BRIDGE_U + 4 } }
			for _, d in Rooms.DECKS do
				if d[5] == floor - 1 and (if side == 1 then d[3] == S.edge else d[4] == S.edge) then
					table.insert(gaps, { d[1], d[2] })
				end
			end
			table.sort(gaps, function(a, b)
				return a[1] < b[1]
			end)
			local from = U0
			local function run(a: number, b: number)
				if b - a > 0.5 then
					bars(out, a, S.edge, b, S.edge, y, top, 2.5, RAIL, true)
					rail(out, a, S.edge, b, S.edge, y, RAIL)
				end
			end
			for _, g in gaps do
				run(from, g[1])
				from = g[2]
			end
			run(from, U1)
			-- The gates' frames.
			for _, u in Rooms.GATE_U do
				for _, v in { S.front + S.out * 0.3, S.edge - S.out * 0.3 } do
					box(out, "GatePost", "Block", u, y + 7.8, v, 1, 15.6, 0.8, "#3d5663", "Metal", { lod = "near" })
				end
				box(out, "GateHead", "Block", u, y + 15.26, (S.front + S.edge) / 2, 1.2, 1, math.abs(S.edge - S.front), "#3d5663", "Metal", { lod = "near" })
			end
			-- The stairs' end of each row: no cell, a bricked-up arch with a notice and a fire bucket.
			local u = Rooms.slotU(1)
			box(out, "EndWall", "Block", u, y + 8, S.front, 20, 16, 1, PAINT, "Concrete", { lod = "near", solid = true })
			box(out, "EndWallLow", "Block", u, y + 2.7, S.front + S.out * 0.04, 20, 5.4, 1.04, PAINT_D, "Concrete", { lod = "near" })
			local text = if side == 1 then (if floor == 2 then "CELLS 19 TO 27" else "CELLS 37 TO 45") elseif floor == 2 then "CELLS 28 TO 36" else "CELLS 46 TO 54"
			local sign = box(out, "RowSign", "Block", u, y + 10, S.front + S.out * 0.7, 14, 2.6, 0.3, "#39434d", "Metal", { lod = "near", text = text, tc = CREAM, ts = "none", pad = 0.1 })
			sign.ry = if S.out > 0 then math.pi else 0
			for k = 0, 1 do
				post(out, "FireBucket", u - 3 + k * 3, y + 3, S.front + S.out * 1.4, 1.7, 1.6, "#b5332e", "Metal", { lod = "near" })
				box(out, "BucketHook", "Block", u - 3 + k * 3, y + 5.2, S.front + S.out * 0.8, 0.3, 0.5, 0.8, IRON, "Metal", { lod = "fine" })
			end
		end
		-- The bridge across, caged too.
		box(out, "Bridge", "Block", Rooms.BRIDGE_U, y - 0.5, -8, 8, 1, 20, STEEL, "DiamondPlate", { lod = "near", solid = true })
		for _, s in { -1, 1 } do
			local u = Rooms.BRIDGE_U + s * 4
			bars(out, u, -18, u, 2, y, top, 2.5, RAIL, true)
			rail(out, u, -18, u, 2, y, RAIL)
			box(out, "BridgeBeam", "Block", u, y - 1.2, -8, 0.7, 1.6, 20, RAIL, "Metal", { lod = "near" })
			box(out, "GatePost", "Block", u - s * 0.3, y + 7.8, -8, 0.8, 15.6, 1, "#3d5663", "Metal", { lod = "near" })
		end
		box(out, "GateHead", "Block", Rooms.BRIDGE_U, y + 15.3, -8, 8, 1, 1.2, "#3d5663", "Metal", { lod = "near" })
	end
	-- Landings and stairs.
	for _, d in Rooms.DECKS do
		local y = y0 + d[5] * Rooms.STEP
		box(out, "Landing", "Block", (d[1] + d[2]) / 2, y - 0.5, (d[3] + d[4]) / 2, d[2] - d[1], 1, d[4] - d[3], STEEL, "DiamondPlate", { lod = "near", solid = true })
		-- (Its posts stand clear of the cells' numbers and the laundry's sign behind them.)
		for _, u in { d[6] or d[1] + 0.6, d[7] or d[2] - 0.6 } do
			for _, v in { d[3] + 0.8, d[4] - 0.8 } do
				box(out, "LandingLeg", "Block", u, y0 + (y - y0) / 2 - 0.5, v, 0.7, y - y0, 0.7, RAIL, "Metal", { lod = "near" })
			end
		end
	end
	for _, s in Rooms.STAIRS do
		stairs(out, s[1], y0 + s[2] * Rooms.STEP, s[3], y0 + s[4] * Rooms.STEP, s[5], s[6])
	end
	-- The landings' open sides railed, leaving their stairs' mouths.
	local function guard(u0: number, v0: number, u1: number, v1: number, floor: number)
		local y = y0 + floor * Rooms.STEP
		bars(out, u0, v0, u1, v1, y, y + 4, 2, RAIL, false)
		rail(out, u0, v0, u1, v1, y, RAIL)
		box(out, "LandingGuard", "Block", (u0 + u1) / 2, y + 3, (v0 + v1) / 2, math.max(0.4, math.abs(u1 - u0)), 6, math.max(0.4, math.abs(v1 - v0)), RAIL, "Metal", { lod = "near", t = 1, solid = true })
	end
	guard(-27, -11.2, -27, -5.2, 1)
	guard(-27, 1.2, -27, 2, 1)
	guard(-2, -18, -2, -5.2, 2)
	guard(8, -18, 8, 2, 2)
	guard(-2, 1.2, -2, 2, 2)
	guard(151, -9.6, 162, -9.6, 1)
	guard(116, -18, 116, -9.6, 2)
	guard(116, -9.6, 126, -9.6, 2)
	-- Lamps down the middle, on long rods, most of them working.
	for k = 0, 6 do
		local u = U0 + 16 + k * 28
		local y = TOP + 47
		post(out, "LampRod", u, y + 1.6, -8, Rooms.HIGH - 48.5, 0.3, IRON, "Metal", { lod = "near" })
		post(out, "LampShade", u, y + 0.4, -8, 1.3, 4.2, "#2f4a40", "Metal", { lod = "near" })
		post(out, "LampShadeTop", u, y + 1.6, -8, 0.8, 2.2, "#2f4a40", "Metal", { lod = "near" })
		if k ~= 2 then
			box(out, "LampBulb", "Ball", u, y + 0.1, -8, 1.9, 1.9, 1.9, "#ffe2a8", "Neon", { lod = "near", light = { colour = "#ffd79a", range = 54, brightness = 1.1 } })
		end
	end
	-- And a small one under each walkway, by the doors.
	for floor = 1, 3 do
		for side, S in Rooms.SIDES do
			for k = 0, 2 do
				local y = y0 + floor * Rooms.STEP - 2.2
				local v = (S.front + S.edge) / 2
				local u = U0 + 32 + k * 66
				box(out, "HallLight", "Block", u, y, v, 3, 0.5, 1.4, "#ffe2a8", "Neon", { lod = "near", light = { colour = "#ffd79a", range = 26, brightness = 0.7 } })
				box(out, "HallLightCage", "Block", u, y + 0.3, v, 3.4, 0.4, 1.8, IRON, "Metal", { lod = "near" })
			end
		end
	end
	-- Big painted words along the walkways' edges.
	for floor = 2, 3 do
		local e = box(out, "FloorWord", "Block", 30, y0 + (floor - 1) * Rooms.STEP - 0.6, -17.6, 16, 1.3, 0.1, RAIL, "Metal", { lod = "near", t = 1, text = `FLOOR {floor}`, tc = CREAM, ts = "none", noFrame = true, dressed = true })
		e.ry = math.pi
		box(out, "FloorWord", "Block", 110, y0 + (floor - 1) * Rooms.STEP - 0.6, 1.6, 16, 1.3, 0.1, RAIL, "Metal", { lod = "near", t = 1, text = `FLOOR {floor}`, tc = CREAM, ts = "none", noFrame = true, dressed = true })
	end
	-- The way in from the main door: painted, a mat, a height chart.
	local du = Rooms.DOOR_U
	box(out, "DoorMat", "Block", du, y0 + 0.08, 18, 14, 0.14, 8, "#4a4f46", "Fabric", { lod = "near" })
	for k = 0, 5 do
		local l = box(out, "HeightLine", "Block", du - 9.5, y0 + 2 + k * 1.1, 17, 0.1, 0.14, if k % 2 == 0 then 5 else 3, "#c43f3a", "SmoothPlastic", { lod = "near" })
		l.v = 17
	end
	-- (Its words sit in the middle of what shows under the walkway's pipe.)
	box(out, "DoorArchHead", "Block", du, y0 + 13.9, 9.5, 20, 4, 1, PAINT, "Concrete", { lod = "near", solid = true })
	local welcome = box(out, "HallSign", "Block", du, y0 + 13.3, 8.8, 17, 2.2, 0.3, "#39434d", "Metal", { lod = "near", text = "ALL GATES BY LEVER", tc = CREAM, ts = "none", pad = 0.08 })
	welcome.ry = 0
end

-- The guards' desk in the middle of the hall, its lamp and logbook, the levers and the gates' board.
local function deskPieces(out: Out)
	local D = Rooms.DESK
	local y = TOP + Rooms.LIP
	local WOOD = "#6b4a30"
	box(out, "DeskTop", "Block", D.u, y + 4, D.v, 18, 0.6, 7, WOOD, "Wood", { lod = "near", solid = true })
	box(out, "DeskEdge", "Block", D.u, y + 4.32, D.v, 16.8, 0.08, 5.8, "#3f5a4c", "Fabric", { lod = "fine" })
	for _, s in { -1, 1 } do
		box(out, "DeskDrawers", "Block", D.u + s * 6.8, y + 1.85, D.v, 3.8, 3.7, 6, "#5b3d27", "Wood", { lod = "near", solid = true })
		for k = 0, 2 do
			box(out, "DrawerFront", "Block", D.u + s * 6.8, y + 0.8 + k * 1.15, D.v - 3.06, 3.3, 1, 0.14, WOOD, "Wood", { lod = "fine" })
			box(out, "DrawerKnob", "Ball", D.u + s * 6.8, y + 0.8 + k * 1.15, D.v - 3.2, 0.3, 0.3, 0.3, "#b58a3c", "Metal", { lod = "fine" })
		end
	end
	box(out, "DeskPanel", "Block", D.u, y + 2, D.v + 2.8, 10, 3.6, 0.3, "#5b3d27", "Wood", { lod = "near" })
	-- A green desk lamp, the logbook, a tin mug, a bell.
	post(out, "DeskLampFoot", D.u + 5.6, y + 4.3, D.v + 1.6, 0.3, 1.5, "#b58a3c", "Metal", { lod = "fine" })
	post(out, "DeskLampStem", D.u + 5.6, y + 4.5, D.v + 1.6, 2.2, 0.2, "#b58a3c", "Metal", { lod = "fine" })
	box(out, "DeskLampShade", "Block", D.u + 5.6, y + 6.8, D.v + 1.2, 2.6, 0.8, 1.3, "#2f7a58", "SmoothPlastic", { lod = "near", light = { colour = "#ffe2a8", range = 16, brightness = 1 } })
	for _, s in { -1, 1 } do
		local p = box(out, "LogPage", "Block", D.u + s * 0.95, y + 4.5, D.v, 1.9, 0.2, 2.7, "#c4b793", "SmoothPlastic", { lod = "fine" })
		p.rz = s * 0.08
	end
	box(out, "LogCover", "Block", D.u, y + 4.38, D.v, 4, 0.1, 2.9, "#7a2f2c", "Fabric", { lod = "fine" })
	post(out, "TinMug", D.u + 3.4, y + 4.3, D.v - 1.5, 0.9, 0.8, "#c9d2d6", "Metal", { lod = "fine" })
	box(out, "DeskBell", "Egg", D.u - 3.2, y + 4.6, D.v - 1.7, 1, 0.8, 1, "#c9a24a", "Metal", { lod = "fine" })
	-- A swivel chair.
	post(out, "ChairStem", D.u, y, D.v + 6, 2.2, 0.5, IRON, "Metal", { lod = "fine" })
	box(out, "ChairSeat", "Block", D.u, y + 2.4, D.v + 6, 3, 0.6, 2.8, "#7a2f2c", "Leather", { lod = "near" })
	local back = box(out, "ChairBack", "Block", D.u, y + 4.5, D.v + 7.3, 2.8, 3, 0.5, "#7a2f2c", "Leather", { lod = "near" })
	back.rx = 0.12
	for k = 0, 3 do
		local a = k * HALF_PI + 0.5
		rod(out, "ChairLeg", { D.u, y + 0.5, D.v + 6 }, { D.u + math.sin(a) * 1.5, y + 0.15, D.v + 6 + math.cos(a) * 1.5 }, 0.24, IRON, "Metal", { lod = "fine" })
	end
	-- The levers' cabinet: a slot for each (the levers themselves are client/PrisonBlock's).
	local P = Rooms.PLAN
	box(out, "LeverCabinet", "Block", P.u, y + 1.7, D.v, 20, 3.4, 4.4, "#3f5866", "Metal", { lod = "near", solid = true })
	box(out, "LeverTop", "Block", P.u, y + 3.5, D.v, 20.6, 0.4, 5, "#4d6a78", "DiamondPlate", { lod = "near" })
	for i, L in Rooms.LEVERS do
		box(out, "LeverSlot", "Block", L.u, y + 3.75, L.v, 0.8, 0.1, 3.6, "#12181e", "SmoothPlastic", { lod = "near" })
		local n = box(out, "LeverNumber", "Block", L.u, y + 1.9, D.v - 2.3, 2, 2, 0.12, CREAM, "Metal", { lod = "near", text = tostring(i), tc = "#1d2530", ts = "none", pad = 0.06, noFrame = true, dressed = true })
		n.ry = 0
	end
	-- The board on its posts: both upper floors as a plan. (Its lamps are client/PrisonBlock's.)
	for _, s in { -1, 1 } do
		box(out, "PlanPost", "Block", P.u + s * (P.w / 2 - 1), y + 7.5, P.v + 2.6, 0.7, 15, 0.7, IRON, "Metal", { lod = "near", solid = true })
	end
	box(out, "PlanFrame", "Block", P.u, P.y, P.v + 2.2, P.w + 1, P.h + 1, 0.5, IRON, "Metal", { lod = "near" })
	box(out, "PlanBoard", "Block", P.u, P.y, P.v + 1.95, P.w, P.h, 0.3, "#1f3a34", "SmoothPlastic", { lod = "near" })
	for f = 2, 3 do
		local x = P.u + (if f == 2 then 1 else -1) * P.w / 4
		local t = box(out, "PlanWord", "Block", x, P.y + P.h / 2 - 1, P.v + 1.75, P.w / 2 - 1.4, 1.3, 0.1, "#1f3a34", "SmoothPlastic", { lod = "near", t = 1, text = `FLOOR {f}`, tc = CREAM, ts = "none", noFrame = true, dressed = true })
		t.ry = 0
		-- (Seen from the levers, facing +v: east is on the left, the south side at the top.)
		for side = 1, 2 do
			local h = P.y - 0.2 + (if side == 2 then 1.1 else -2.3)
			box(out, "PlanWalk", "Block", x, h, P.v + 1.78, P.w / 2 - 2, 0.5, 0.06, "#7fb8a4", "SmoothPlastic", { lod = "near" })
		end
		box(out, "PlanWalk", "Block", x, P.y - 0.8, P.v + 1.78, 0.5, 3.4, 0.06, "#7fb8a4", "SmoothPlastic", { lod = "near" })
	end
end
-- Where gate i's lamp stands on the board (u, y, v).
function Rooms.planLamp(i: number): (number, number, number)
	local g = Prison.GATES[i]
	local P = Rooms.PLAN
	local x = P.u + (if g.floor == 2 then 1 else -1) * P.w / 4
	if g.at == 3 then
		return x, P.y - 0.8, P.v + 1.7
	end
	return x + (if g.at == 1 then -1 else 1) * 2.7, P.y - 0.2 + (if g.side == 2 then 1.1 else -2.3), P.v + 1.7
end
-- A lever about its foot, up (off): client/PrisonBlock tips it.
function Rooms.lever(): Out
	local out: Out = {}
	box(out, "LeverArm", "Block", 0, 1.9, 0, 0.42, 3.8, 0.5, STEEL, "Metal")
	box(out, "LeverGrip", "Egg", 0, 4.1, 0, 0.9, 1.5, 0.9, "#c43f3a", "SmoothPlastic")
	box(out, "LeverHub", "Cylinder", 0, 0.1, 0, 0.9, 1, 1, IRON, "Metal")
	return out
end
-- A record card about its middle, lying flat.
function Rooms.card(): Out
	local out: Out = {}
	box(out, "CardFolder", "Block", 0, 0, 0, 2.6, 0.12, 3.4, "#d9b26a", "Fabric")
	box(out, "CardSheet", "Block", 0.08, 0.1, 0.1, 2.3, 0.08, 3, "#f6f0de", "SmoothPlastic")
	box(out, "CardPhoto", "Block", -0.5, 0.16, -0.8, 0.9, 0.05, 1.1, "#6f7f8a", "SmoothPlastic")
	for k = 0, 3 do
		box(out, "CardLine", "Block", 0.1, 0.16, 0.2 + k * 0.32, 1.7, 0.04, 0.1, "#6a6458", "SmoothPlastic")
	end
	box(out, "CardStamp", "Block", 0.7, 0.16, -0.9, 0.8, 0.05, 0.5, "#c43f3a", "SmoothPlastic", { ry = 0.2 })
	return out
end

-- The main door: a steel shutter 18 wide and 16 high, about its middle at the foot. It rolls up into the
-- wall over it.
function Rooms.shutter(): Out
	local out: Out = {}
	for k = 0, 9 do
		box(out, "ShutterRib", "Block", 0, 0.8 + k * 1.6, 0, 18, 1.5, 1.2, if k % 2 == 0 then "#566a76" else "#4d606c", "Metal", { solid = true })
	end
	for _, s in { -1, 1 } do
		box(out, "ShutterRivets", "Block", s * 8.4, 8, 0.62, 0.7, 15.6, 0.2, IRON, "Metal")
	end
	box(out, "ShutterStripe", "Block", 0, 5.6, 0.66, 16, 1.2, 0.1, "#d9b23a", "Metal")
	return out
end
Rooms.SHUTTER = { u = Rooms.DOOR_U, y = TOP, v = 27.1, up = 16 }
Rooms.SENSOR = { u = Rooms.DOOR_U, y = TOP + 29.4, v = 29.4 }

-- A guard's locker to hide in, about its foot, its louvred door to the front (+z).
function Rooms.locker(): Out
	local out: Out = {}
	box(out, "LockerBack", "Block", 0, 4, -1.5, 4, 8, 0.3, "#4d6a78", "Metal", { solid = true })
	for _, s in { -1, 1 } do
		box(out, "LockerSide", "Block", s * 1.9, 4, 0, 0.3, 8, 3.2, "#4d6a78", "Metal")
	end
	box(out, "LockerTop", "Block", 0, 8.1, 0, 4.2, 0.3, 3.4, "#5d7c8b", "Metal")
	box(out, "LockerFoot", "Block", 0, 0.2, 0, 4.2, 0.4, 3.4, "#3d5663", "Metal")
	box(out, "LockerDoor", "Block", 0, 4.1, 1.6, 3.6, 7.4, 0.25, "#587786", "Metal")
	for k = 0, 4 do
		box(out, "LockerLouvre", "Block", 0, 6 + k * 0.36, 1.76, 2.2, 0.16, 0.12, "#22303a", "Metal")
	end
	box(out, "LockerHandle", "Block", 1.3, 4, 1.85, 0.24, 1.2, 0.3, STEEL, "Metal")
	return out
end
-- (Two on the ground floor, one by the first landing: { u, floor, v, yaw }.)
Rooms.LOCKERS = { { 34, 1, 0.2, math.pi }, { 118, 1, -16.2, 0 }, { -35.6, 2, -14.4, HALF_PI } }

-- ---- Officer Hargreave's round --------------------------------------------------------------------------------

-- Round the hall, up to the first landing for a look, and down again: { u, y over the hall's floor, v,
-- seconds stood there }.
Rooms.ROUND = {
	{ -20, 0, -20.6, 1 }, { 58, 0, -20.6, 0 }, { 100, 0, -20.6, 1.5 }, { 154, 0, -20.6, 2 }, { 154, 0, 4.4, 0 }, { 88, 0, 4.4, 1.5 }, { 12, 0, 4.4, 2 }, { 6, 0, -14.4, 0 },
	{ 2, 0, -14.4, 0 }, { -27, 17, -14.4, 0 }, { -31, 17, -8, 3 }, { -27, 17, -14.4, 0 }, { 2, 0, -14.4, 0 }, { -14, 0, -20.6, 0 },
} :: { { number } }
Rooms.PACE = 7.5 -- studs a second
Rooms.SIGHT, Rooms.SPREAD = 30, math.rad(25)
local legs: { { t: number, long: number } } = {}
local whole = 0
do
	local R = Rooms.ROUND
	for i, a in R do
		local b = R[i % #R + 1]
		local long = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2) / Rooms.PACE
		legs[i] = { t = whole, long = long }
		whole += a[4] + long
	end
end
Rooms.ROUND_TIME = whole
-- Where the officer is at time t: u, y over the hall's floor, v, the way they look (0 is +v), walking or not.
function Rooms.officer(t: number): (number, number, number, number, boolean)
	local R = Rooms.ROUND
	local at = t % whole
	for i, a in R do
		local b = R[i % #R + 1]
		local from = at - legs[i].t
		if from < a[4] + legs[i].long then
			local yaw = math.atan2(b[1] - a[1], b[3] - a[3])
			if from < a[4] then
				-- (Stood still, looking about.)
				local p = R[(i - 2) % #R + 1]
				local was = math.atan2(a[1] - p[1], a[3] - p[3])
				local k = from / a[4]
				local turn = (yaw - was + math.pi) % (math.pi * 2) - math.pi
				return a[1], a[2], a[3], was + turn * k * k * (3 - 2 * k) + math.sin(k * math.pi * 2) * 0.5, false
			end
			local k = (from - a[4]) / legs[i].long
			return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, yaw, true
		end
	end
	return R[1][1], R[1][2], R[1][3], 0, false
end
-- Whether feet at (u, y, v) are in the officer's light at time t (walls apart).
function Rooms.lit(t: number, u: number, y: number, v: number): boolean
	local a, h, b, yaw = Rooms.officer(t)
	local du, dv = u - a, v - b
	local d = math.sqrt(du * du + dv * dv)
	if d > Rooms.SIGHT or math.abs(y - h) > 7 then
		return false
	elseif d < 4 then
		return true
	end
	local off = (math.atan2(du, dv) - yaw + math.pi) % (math.pi * 2) - math.pi
	return math.abs(off) < Rooms.SPREAD
end

-- The laundry, the last place on the ground floor's north side: two big washers, a mangle, baskets,
-- sheets on a line.
local function laundryPieces(out: Out)
	local y = TOP + Rooms.LIP
	local u = Rooms.slotU(10)
	local S = Rooms.SIDES[1]
	for k = 0, 1 do
		local a = u - 5.6 + k * 6
		box(out, "Washer", "Block", a, y + 2.6, S.back + 3, 5.2, 5.2, 5, "#dfe3e0", "SmoothPlastic", { lod = "near", solid = true })
		box(out, "WasherTop", "Block", a, y + 5.5, S.back + 3, 5.4, 0.6, 5.2, "#8fa3a8", "Metal", { lod = "near" })
		box(out, "WasherRing", "Cylinder", a, y + 2.7, S.back + 5.6, 0.4, 3.6, 3.6, STEEL, "Metal", { lod = "near", ry = HALF_PI })
		box(out, "WasherGlass", "Cylinder", a, y + 2.7, S.back + 5.75, 0.3, 2.8, 2.8, "#2f4a5a", "SmoothPlastic", { lod = "near", ry = HALF_PI })
		for q = 0, 1 do
			box(out, "WasherKnob", "Cylinder", a - 1.6 + q * 0.9, y + 4.85, S.back + 5.6, 0.3, 0.6, 0.6, "#c43f3a", "SmoothPlastic", { lod = "fine", ry = HALF_PI })
		end
	end
	-- The folding table, where a card lies.
	box(out, "FoldTable", "Block", u, y + 3.9, -34, 9, 0.5, 4.6, "#8a6440", "Wood", { lod = "near", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "TableLeg", "Block", u + a * 4, y + 1.8, -34 + b * 1.8, 0.5, 3.6, 0.5, "#6b4a30", "Wood", { lod = "near" })
		end
	end
	for k = 0, 3 do
		box(out, "FoldedSheet", "Block", u + 3, y + 4.35 + k * 0.45, -34, 2.6, 0.42, 3, if k % 2 == 0 then "#e8e4d6" else "#b9c4cb", "Fabric", { lod = "near" })
	end
	-- Baskets, one tipped.
	for k = 0, 1 do
		local a = u + 7
		local v = -30.6 - k * 4.6
		box(out, "Basket", "Block", a, y + 1.4, v, 3.4, 2.8, 3.6, "#b08a54", "WoodPlanks", { lod = "near", solid = true })
		box(out, "BasketRim", "Block", a, y + 2.8, v, 3.7, 0.3, 3.9, "#8a6a3c", "Wood", { lod = "near" })
		box(out, "Laundry", "Egg", a, y + 3, v, 3, 1.6, 3.2, if k == 0 then "#e8e4d6" else "#c9b88f", "Fabric", { lod = "near" })
	end
	-- Striped shirts on a line across the place.
	rod(out, "WashLine", { u - 9.6, y + 10.6, -29 }, { u + 9.6, y + 10.6, -29 }, 0.12, CREAM, "Fabric", { lod = "near" })
	for k = 0, 3 do
		local a = u - 6.6 + k * 4.2
		box(out, "Shirt", "Block", a, y + 9, -29, 2.6, 3, 0.3, "#e8e4d6", "Fabric", { lod = "near" })
		for q = 0, 2 do
			box(out, "ShirtStripe", "Block", a, y + 8 + q, -29, 2.64, 0.42, 0.36, "#2f3a44", "Fabric", { lod = "fine" })
		end
		for _, s in { -1, 1 } do
			local sl = box(out, "ShirtSleeve", "Block", a + s * 1.6, y + 9.8, -29, 1.4, 1, 0.28, "#e8e4d6", "Fabric", { lod = "fine" })
			sl.rz = s * -0.5
		end
	end
	local sign = box(out, "LaundrySign", "Block", u, y + 13.3, S.front + 0.7, 10, 2.2, 0.3, "#39434d", "Metal", { lod = "near", text = "LAUNDRY", tc = CREAM, ts = "none", pad = 0.1 })
	sign.ry = math.pi
	box(out, "LaundryLintel", "Block", u, y + 13.9, S.front, 20, 3.8, 1, PAINT, "Concrete", { lod = "near", solid = true })
end

-- ---- Each cell's keepsake: one of nine, about the middle of its floor ----------------------------------------

-- kind: an index of Prison.THINGS.
function Rooms.keepsake(kind: number): Out
	local out: Out = {}
	local name = Prison.THINGS[kind]
	local GOLD, WOOD, DARK = "#d9b23a", "#8a6440", "#3a2c22"
	if name == "birdcage" then
		post(out, "CageStand", 0, 0, 0, 4.4, 0.3, GOLD, "Metal")
		post(out, "CageFoot", 0, 0, 0, 0.3, 2.2, GOLD, "Metal")
		post(out, "CageBase", 0, 4.4, 0, 0.4, 3.2, GOLD, "Metal")
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			post(out, "CageWire", math.cos(a) * 1.5, 4.6, math.sin(a) * 1.5, 3.2, 0.12, GOLD, "Metal")
			rod(out, "CageDome", { math.cos(a) * 1.5, 7.8, math.sin(a) * 1.5 }, { 0, 9.1, 0 }, 0.12, GOLD, "Metal")
		end
		box(out, "CageTop", "Ball", 0, 9.3, 0, 0.5, 0.5, 0.5, GOLD, "Metal")
		box(out, "BirdBody", "Egg", 0, 6.1, 0, 0.9, 1.1, 1.5, "#ffd23f", "SmoothPlastic")
		box(out, "BirdHead", "Ball", 0, 6.8, 0.5, 0.8, 0.8, 0.8, "#ffd23f", "SmoothPlastic")
		box(out, "BirdBeak", "Block", 0, 6.75, 1, 0.24, 0.2, 0.4, "#ff8a2a", "SmoothPlastic")
	elseif name == "guitar" then
		local tilt = -0.2
		local list: Out = {}
		box(list, "GuitarBody", "Egg", 0, 2, 0, 3.4, 3.2, 0.9, "#c77a34", "Wood")
		box(list, "GuitarBody", "Egg", 0, 4, 0, 2.6, 2.6, 0.9, "#c77a34", "Wood")
		box(list, "GuitarHole", "Cylinder", 0, 3.1, 0.45, 0.1, 1.1, 1.1, "#2a1c12", "SmoothPlastic", { ry = HALF_PI })
		box(list, "GuitarNeck", "Block", 0, 6.8, 0.2, 0.6, 4.6, 0.4, DARK, "Wood")
		box(list, "GuitarHead", "Block", 0, 9.5, 0.1, 1, 1.4, 0.4, DARK, "Wood")
		box(list, "GuitarBridge", "Block", 0, 1.7, 0.5, 1.3, 0.3, 0.2, DARK, "Wood")
		for k = -1, 1 do
			box(list, "GuitarString", "Block", k * 0.16, 5.4, 0.46, 0.05, 7.4, 0.05, "#f4ead0", "Metal")
		end
		for _, p in list do
			p.rx = (p.rx or 0) + tilt
			local y, v = p.y, p.v
			p.y = y * math.cos(tilt) - v * math.sin(tilt)
			p.v = y * math.sin(tilt) + v * math.cos(tilt) + 1
			table.insert(out, p)
		end
		box(out, "GuitarStand", "Block", 0, 0.4, 0.8, 2.4, 0.8, 1.6, DARK, "Wood")
	elseif name == "globe" then
		post(out, "GlobeFoot", 0, 0, 0, 0.5, 2.6, WOOD, "Wood")
		post(out, "GlobeStem", 0, 0.4, 0, 2.4, 0.5, WOOD, "Wood")
		box(out, "Globe", "Ball", 0, 5, 0, 4.2, 4.2, 4.2, "#3f8fd0", "SmoothPlastic")
		for k, q in { { 0.9, 5.7, 1.6, 1.6, 1.5 }, { -1.2, 5.2, 1.4, 1.2, 1.9 }, { 0.2, 3.9, 1.6, 1.5, 0.9 }, { -0.9, 6.2, -1.1, 1.8, 1.2 }, { 1.4, 4.4, -1, 1.2, 1.5 } } do
			box(out, "GlobeLand", "Egg", q[1], q[2], q[3], q[4], q[5], 1, if k % 2 == 0 then "#5fae5a" else "#7cbf5e", "SmoothPlastic")
		end
		for k = 0, 9 do
			local a, b = -1.3 + k * 0.26, -1.3 + (k + 1) * 0.26
			rod(out, "GlobeArc", { math.cos(a) * 2.5, 5 + math.sin(a) * 2.5, 0 }, { math.cos(b) * 2.5, 5 + math.sin(b) * 2.5, 0 }, 0.3, GOLD, "Metal")
		end
	elseif name == "cactus" then
		post(out, "CactusPot", 0, 0, 0, 2.2, 2.8, "#c4643c", "Concrete")
		post(out, "CactusRim", 0, 2, 0, 0.5, 3.2, "#d4744a", "Concrete")
		box(out, "CactusBody", "Egg", 0, 4.9, 0, 2, 5.6, 2, "#4f9a52", "SmoothPlastic")
		for _, s in { -1, 1 } do
			box(out, "CactusArm", "Egg", s * 1.5, 4.6 + s * 0.4, 0, 1.6, 0.9, 0.9, "#4f9a52", "SmoothPlastic")
			box(out, "CactusArm", "Egg", s * 2.1, 5.5 + s * 0.4, 0, 0.9, 2.2, 0.9, "#5aa85c", "SmoothPlastic")
		end
		box(out, "CactusFlower", "Egg", 0, 7.8, 0, 1.2, 0.8, 1.2, "#ff6fa8", "SmoothPlastic")
	elseif name == "radio" then
		box(out, "RadioTable", "Block", 0, 1.3, 0, 3.4, 2.6, 2.4, WOOD, "WoodPlanks")
		box(out, "RadioBody", "Block", 0, 4, 0, 4.4, 2.8, 1.8, "#a8432f", "SmoothPlastic")
		box(out, "RadioGrille", "Cylinder", -0.9, 4, 0.95, 0.12, 2, 2, "#f0dcae", "Fabric", { ry = HALF_PI })
		box(out, "RadioDial", "Block", 1.1, 4.5, 0.95, 1.5, 0.8, 0.1, "#ffe2a0", "Neon")
		for _, s in { -1, 1 } do
			box(out, "RadioKnob", "Cylinder", 1.1 + s * 0.45, 3.4, 1, 0.3, 0.6, 0.6, GOLD, "Metal", { ry = HALF_PI })
		end
		rod(out, "RadioAerial", { 1.8, 5.3, 0 }, { 3, 8.6, 0 }, 0.12, STEEL, "Metal")
	elseif name == "boxing gloves" then
		post(out, "GlovePost", 0, 0, 0, 8, 0.4, IRON, "Metal")
		post(out, "GloveFoot", 0, 0, 0, 0.3, 2.6, IRON, "Metal")
		box(out, "GloveArm", "Block", 0, 7.7, 0, 3.2, 0.3, 0.3, IRON, "Metal")
		for _, s in { -1, 1 } do
			rod(out, "GloveLace", { s * 1.3, 7.7, 0 }, { s * 1.3, 6.4, 0 }, 0.12, CREAM, "Fabric")
			box(out, "GloveCuff", "Block", s * 1.3, 5.9, 0, 1.4, 1.1, 1.4, CREAM, "Leather")
			box(out, "Glove", "Egg", s * 1.3, 4.4, 0.2, 2.1, 2.7, 2.3, "#d0312d", "Leather")
			box(out, "GloveThumb", "Egg", s * 0.5, 4.8, 0.9, 0.9, 1.5, 0.9, "#d0312d", "Leather")
		end
	elseif name == "telescope" then
		for k = 0, 2 do
			local a = k / 3 * math.pi * 2 + 0.5
			rod(out, "TelescopeLeg", { 0, 4.8, 0 }, { math.cos(a) * 2, 0, math.sin(a) * 2 }, 0.3, WOOD, "Wood")
		end
		rod(out, "TelescopeTube", { 0, 4.4, 1.6 }, { 0, 6.8, -2 }, 1.3, GOLD, "Metal")
		rod(out, "TelescopeTube", { 0, 3.8, 2.6 }, { 0, 4.5, 1.5 }, 0.9, "#b58a3c", "Metal")
		rod(out, "TelescopeRing", { 0, 6.7, -1.9 }, { 0, 7, -2.3 }, 1.7, DARK, "Metal")
	elseif name == "easel" then
		for _, s in { -1, 1 } do
			rod(out, "EaselLeg", { s * 0.5, 8.6, 0 }, { s * 1.9, 0, 0.6 }, 0.32, WOOD, "Wood")
		end
		rod(out, "EaselLeg", { 0, 8.4, -0.1 }, { 0, 0, -2.4 }, 0.32, WOOD, "Wood")
		box(out, "EaselShelf", "Block", 0, 3, 0.7, 4.2, 0.3, 0.9, WOOD, "Wood")
		box(out, "Canvas", "Block", 0, 5.3, 0.5, 4.4, 4, 0.3, "#8fd0ea", "SmoothPlastic")
		box(out, "CanvasSea", "Block", 0, 4.1, 0.68, 4.4, 1.6, 0.06, "#2f6fa8", "SmoothPlastic")
		box(out, "CanvasSun", "Cylinder", 1.1, 6.3, 0.68, 0.06, 1.1, 1.1, "#ffc93f", "SmoothPlastic", { ry = HALF_PI })
		box(out, "CanvasSail", "Wedge", -0.8, 5.4, 0.7, 0.1, 1.5, 1.2, "#ffffff", "SmoothPlastic", { ry = HALF_PI })
	else
		box(out, "BowlTable", "Block", 0, 1.5, 0, 3, 3, 3, WOOD, "WoodPlanks")
		-- (Clear water: the fish has to read from across the hall.)
		box(out, "BowlWater", "Ball", 0, 4.6, 0, 3.2, 3.2, 3.2, "#8fdcf4", "SmoothPlastic", { t = 0.78 })
		post(out, "BowlRim", 0, 5.85, 0, 0.25, 2.1, "#e8f6fb", "SmoothPlastic")
		box(out, "FishBody", "Egg", 0.15, 4.75, 0, 1.8, 1.2, 0.8, "#ff7a1a", "SmoothPlastic")
		box(out, "FishTail", "Wedge", -0.9, 4.75, 0, 0.24, 1.1, 0.8, "#ff7a1a", "SmoothPlastic", { ry = HALF_PI })
		box(out, "FishFin", "Block", 0.1, 5.4, 0, 0.7, 0.3, 0.16, "#ff9a4a", "SmoothPlastic", { rz = -0.2 })
		for _, e in { -1, 1 } do
			box(out, "FishEye", "Ball", 0.7, 4.95, e * 0.3, 0.24, 0.24, 0.24, "#1d2530", "SmoothPlastic")
		end
		box(out, "BowlSand", "Egg", 0, 3.6, 0, 2, 0.5, 2, "#e3c98a", "SmoothPlastic")
	end
	return out
end
-- Where a cell's keepsake stands (the island's frame), turned to look out through the bars.
function Rooms.keepsakeAt(n: number): { u: number, y: number, v: number, yaw: number }
	local C = Rooms.cell(n)
	return { u = C.u - 2.5, y = C.y, v = Rooms.SIDES[select(2, Prison.cellOf(n))].front - C.out * 5.2, yaw = if C.out > 0 then 0 else math.pi }
end

-- ---- The spots -------------------------------------------------------------------------------------------

function Rooms.blockPieces(): Out
	local out: Out = {}
	hallPieces(out)
	deskPieces(out)
	laundryPieces(out)
	for _, L in Rooms.LOCKERS do
		local list = Rooms.locker()
		for _, p in list do
			p.lod = "near"
			p.y += TOP + Rooms.LIP + (L[2] - 1) * Rooms.STEP
		end
		Kit.place(out, list, L[1], L[3], L[4])
	end
	return out
end
function Rooms.rowPieces(floor: number, side: number): Out
	local out: Out = {}
	local y = TOP + Rooms.LIP + (floor - 1) * Rooms.STEP
	for k = 1, Prison.ROW do
		cell(out, Prison.cellNo(floor, side, k))
		front(out, Rooms.slotOf(floor, side, k), side, y)
	end
	return out
end

return Rooms
