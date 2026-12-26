--!strict
-- Rooms behind the windows of buildings that can't be walked into (interior mapping): the town's
-- buildings (server/TownView's web models) and the same models in Meridian's suburbs and roadside
-- shops (client/CityProps). Their windows are glass panes on a solid wall block (shared/Models/
-- Grand.glaze, tagged "Window"); client/WindowRooms swaps such a block, near the camera only, for
-- the same block with a shallow room cut in behind each of its panes, and makes the panes see-
-- through. From outside the building looks exactly as before: same size, colour and material.
--
-- This is the arithmetic: a block's size and its panes (rectangles on its side faces) in, the
-- pieces to build out, in the block's own frame. Plain numbers, so tests can check it.
--   Core     the block, shrunk by the room depth on each side face that has a pane
--   Wall     a skin DEPTH thick over each such face, cut into pieces round the holes
--   Room*    each hole's room: back wall, side walls, floor and ceiling (thin linings), and one
--            thing inside it (a shelf, a lamp, a plant, a sofa back, a picture)
-- Faces running along X (their normal along Z) give way to those along Z at the corners, so the
-- skins never overlap: the +X/-X skins run the block's whole depth, the +Z/-Z skins only between
-- them. A pane too near a corner, the top or the foot (where the room would cut into another skin
-- or the roof) gets no room.

local WindowRooms = {}

-- How deep a room is, at most, and the least wall left in the middle (the block's core).
WindowRooms.DEPTH = 2
WindowRooms.CORE = 1.5
-- The linings' thickness.
local SKIN = 0.08
-- Gap kept from a face's edge (and from the other skins) for a pane to get a room.
local EDGE = 0.15

export type Pane = {
	axis: string, -- "X" or "Z": the face's normal axis in the block's frame
	sign: number, -- 1 or -1: which side
	u0: number, -- the pane's rectangle on the face: u along the face (Z for an X face, X for a Z
	u1: number, -- face), v up (Y), both in the block's frame
	v0: number,
	v1: number,
	seed: number, -- tells its room apart
}

export type Piece = {
	n: string, -- Core, Wall, RoomBack, RoomSide, RoomFloor, RoomCeiling, or what's inside
	x: number,
	y: number,
	z: number,
	w: number, -- size along X, Y, Z of the block's frame
	h: number,
	d: number,
	pane: number?, -- the pane whose room it is (its index in the panes given)
	c: string?, -- its own colour (rooms); walls and core wear the block's
	m: string?, -- material (SmoothPlastic if nil); walls and core wear the block's
	s: string?, -- shape: "Ball" (else a block)
	lit: string?, -- glows this colour while its window is lit at night
}

-- A block's size (a Vector3 in the game; any table with X, Y and Z in tests).
export type Size = { X: number, Y: number, Z: number }

local function hash(a: number, b: number): number
	local n = bit32.bxor(math.floor(a) * 73856093 % 4294967296, math.floor(b) * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
WindowRooms.hash = hash

-- The rooms' colours by day: walls, ceilings and floors warm and soft, a little dim (they're in
-- shade behind glass); lit at night in warm lamp light.
local WALLS = { "#a89a88", "#9aa3a6", "#b0a18e", "#a39486", "#98a094" }
local FLOORS = { "#6e523b", "#7d5f44", "#5f4a3a", "#6b6560" }
local CEILING = "#b9b2a6"
local BACK_LIT = { "#ffd98a", "#ffe7b3", "#ffc970" }
local SIDE_LIT = "#c9a46a"
local WOOD = { "#8a6a4a", "#6e5038", "#a68462" }
local SOFA = { "#5c6f82", "#8e5a4a", "#6b7f5a", "#b8a58a", "#7a5c8e" }
local ART = { "#e07a5f", "#3d85c6", "#f2cc8f", "#81b29a", "#c06c84" }
local LEAF = { "#3f6b3a", "#4d7a3f", "#35603a" }

-- How deep each side's rooms are: { ["X1"] = d, ["X-1"] = d, ["Z1"] = d, ["Z-1"] = d } (0 for a side
-- with no pane). DEPTH at most, less if the block is too thin to keep its core. The X sides' skins
-- run the block's whole depth and the Z sides' only between them, so a Z pane must sit clear of
-- the X skins: an X side's rooms are made shallower to clear a Z pane near its corner (down to
-- MIN_DEPTH; a pane closer than that gets no room instead).
local MIN_DEPTH = 0.8
function WindowRooms.depths(size: Size, panes: { Pane }): { [string]: number }
	local hx = size.X / 2
	local capX = math.min(WindowRooms.DEPTH, (size.X - WindowRooms.CORE) / 2)
	local capZ = math.min(WindowRooms.DEPTH, (size.Z - WindowRooms.CORE) / 2)
	local out = { X1 = 0, ["X-1"] = 0, Z1 = 0, ["Z-1"] = 0 }
	for _, p in panes do
		local key = p.axis .. p.sign
		out[key] = if p.axis == "X" then capX else capZ
	end
	for _, p in panes do
		if p.axis == "Z" then
			local right = hx - p.u1 - EDGE
			local left = p.u0 + hx - EDGE
			if out.X1 > 0 and right >= MIN_DEPTH then
				out.X1 = math.min(out.X1, right)
			end
			if out["X-1"] > 0 and left >= MIN_DEPTH then
				out["X-1"] = math.min(out["X-1"], left)
			end
		end
	end
	return out
end

-- Which of the panes get rooms (the rest stay plain glass on the wall): those clear of the face's
-- edges, the X skins (Z panes) and each other, on a side deep enough.
function WindowRooms.usable(size: Size, panes: { Pane }): { boolean }
	local D = WindowRooms.depths(size, panes)
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local out = {}
	for i, p in panes do
		local ok = D[p.axis .. p.sign] >= MIN_DEPTH - 1e-9 and p.u1 - p.u0 > 0.4 and p.v1 - p.v0 > 0.4
		if ok then
			local lo, hi
			if p.axis == "X" then
				lo, hi = -hz, hz
			else
				lo, hi = -hx + D["X-1"], hx - D.X1
			end
			ok = p.u0 >= lo + EDGE - 1e-9 and p.u1 <= hi - EDGE + 1e-9 and p.v0 >= -hy + EDGE and p.v1 <= hy - EDGE
		end
		if ok then
			for j = 1, i - 1 do
				local q = panes[j]
				if out[j] and q.axis == p.axis and q.sign == p.sign and p.u0 < q.u1 and q.u0 < p.u1 and p.v0 < q.v1 and q.v0 < p.v1 then
					ok = false -- (overlapping panes: the first keeps its room)
					break
				end
			end
		end
		out[i] = ok
	end
	return out
end

-- The free rectangles of [u0,u1] x [v0,v1] round the holes (each { u0, u1, v0, v1 }), in columns.
local function around(u0: number, u1: number, v0: number, v1: number, holes: { { number } }): { { number } }
	local cuts = { u0, u1 }
	for _, h in holes do
		table.insert(cuts, h[1])
		table.insert(cuts, h[2])
	end
	table.sort(cuts)
	local out = {}
	local prev: { { number } }? = nil
	for k = 1, #cuts - 1 do
		local a, b = cuts[k], cuts[k + 1]
		if b - a > 1e-6 then
			-- The column's free spans up it.
			local spans = {}
			local inCol = {}
			for _, h in holes do
				if h[1] < b - 1e-6 and h[2] > a + 1e-6 then
					table.insert(inCol, h)
				end
			end
			table.sort(inCol, function(p, q)
				return p[3] < q[3]
			end)
			local y = v0
			for _, h in inCol do
				if h[3] > y + 1e-6 then
					table.insert(spans, { y, h[3] })
				end
				y = math.max(y, h[4])
			end
			if v1 > y + 1e-6 then
				table.insert(spans, { y, v1 })
			end
			-- (A column with the same spans as the one before it widens that one instead.)
			local same = prev ~= nil and #prev == #spans
			if same and prev then
				for s = 1, #spans do
					if math.abs(prev[s][3] - spans[s][1]) > 1e-6 or math.abs(prev[s][4] - spans[s][2]) > 1e-6 then
						same = false
						break
					end
				end
			end
			if same and prev then
				for _, r in prev do
					r[2] = b
				end
			else
				local col = {}
				for _, s in spans do
					local r = { a, b, s[1], s[2] }
					table.insert(out, r)
					table.insert(col, r)
				end
				prev = col
			end
		end
	end
	return out
end
WindowRooms.around = around

-- The pieces for a block of `size` with `panes` on its sides (WindowRooms.usable picks which get
-- rooms). Without any usable pane, nothing: the block stays as it is.
function WindowRooms.carve(size: Size, panes: { Pane }): { Piece }
	local use = WindowRooms.usable(size, panes)
	local depths = WindowRooms.depths(size, panes)
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local faces: { [string]: { number } } = {}
	local any = false
	for i, p in panes do
		if use[i] then
			local key = p.axis .. p.sign
			faces[key] = faces[key] or {}
			table.insert(faces[key], i)
			any = true
		end
	end
	local out: { Piece } = {}
	if not any then
		return out
	end
	-- (A side whose panes all lost their rooms keeps its whole wall.)
	local function dep(key: string): number
		return if faces[key] then depths[key] else 0
	end
	local xm, xp, zm, zp = dep("X-1"), dep("X1"), dep("Z-1"), dep("Z1")
	-- The core.
	local cx0, cx1, cz0, cz1 = -hx + xm, hx - xp, -hz + zm, hz - zp
	table.insert(out, { n = "Core", x = (cx0 + cx1) / 2, y = 0, z = (cz0 + cz1) / 2, w = cx1 - cx0, h = size.Y, d = cz1 - cz0 })

	-- A point on a face (axis, sign) at u along it, v up, w in from its surface, as block coords.
	local function at(axis: string, sign: number, u: number, v: number, w: number): (number, number, number)
		if axis == "X" then
			return sign * (hx - w), v, u
		end
		return u, v, sign * (hz - w)
	end
	-- A box on a face: u, v, w ranges -> a piece.
	local function box(axis: string, sign: number, n: string, u0: number, u1: number, v0: number, v1: number, w0: number, w1: number, extra: { [string]: any }?): Piece
		local x, y, z = at(axis, sign, (u0 + u1) / 2, (v0 + v1) / 2, (w0 + w1) / 2)
		local p: Piece = if axis == "X"
			then { n = n, x = x, y = y, z = z, w = w1 - w0, h = v1 - v0, d = u1 - u0 }
			else { n = n, x = x, y = y, z = z, w = u1 - u0, h = v1 - v0, d = w1 - w0 }
		if extra then
			for k, v in extra do
				(p :: any)[k] = v
			end
		end
		return p
	end

	for key, list in faces do
		local axis, sign = string.sub(key, 1, 1), tonumber(string.sub(key, 2)) :: number
		local D = depths[key]
		local u0, u1
		if axis == "X" then
			u0, u1 = -hz, hz
		else
			u0, u1 = cx0, cx1
		end
		local holes = {}
		for _, i in list do
			local p = panes[i]
			table.insert(holes, { p.u0, p.u1, p.v0, p.v1 })
		end
		-- The skin round the holes.
		for _, r in around(u0, u1, -hy, hy, holes) do
			table.insert(out, box(axis, sign, "Wall", r[1], r[2], r[3], r[4], 0, D))
		end
		-- Each hole's room.
		for _, i in list do
			local p = panes[i]
			local h1 = hash(p.seed, 11)
			local h2 = hash(p.seed * 3 + 1, 29)
			local wall = WALLS[1 + math.floor(h1 * 997) % #WALLS]
			local floor = FLOORS[1 + math.floor(h2 * 991) % #FLOORS]
			local back = BACK_LIT[1 + math.floor(h1 * 37) % #BACK_LIT]
			local a, b, lo, hi = p.u0, p.u1, p.v0, p.v1
			local W, H = b - a, hi - lo
			local w0, w1 = 0.02, D - 0.1
			table.insert(out, box(axis, sign, "RoomBack", a, b, lo, hi, D - 0.1, D, { pane = i, c = wall, lit = back }))
			table.insert(out, box(axis, sign, "RoomSide", a, a + SKIN, lo, hi, w0, w1, { pane = i, c = wall, lit = SIDE_LIT }))
			table.insert(out, box(axis, sign, "RoomSide", b - SKIN, b, lo, hi, w0, w1, { pane = i, c = wall, lit = SIDE_LIT }))
			table.insert(out, box(axis, sign, "RoomFloor", a + SKIN, b - SKIN, lo, lo + SKIN, w0, w1, { pane = i, c = floor }))
			table.insert(out, box(axis, sign, "RoomCeiling", a + SKIN, b - SKIN, hi - SKIN, hi, w0, w1, { pane = i, c = CEILING, lit = SIDE_LIT }))
			-- One thing in the room, against its back wall, off to one side.
			local side = if h2 < 0.5 then -1 else 1
			local mid = (a + b) / 2 + side * W * 0.18
			local deep = math.min(0.7, (D - 0.2) * 0.45)
			local wb = D - 0.1 -- the back wall's face
			local kind = math.floor(h1 * 5)
			local function thing(n: string, cu: number, tw: number, v0: number, v1: number, td: number, extra: { [string]: any })
				tw = math.min(tw, W - SKIN * 2 - 0.1)
				cu = math.clamp(cu, a + SKIN + 0.05 + tw / 2, b - SKIN - 0.05 - tw / 2)
				extra.pane = i
				table.insert(out, box(axis, sign, n, cu - tw / 2, cu + tw / 2, v0, v1, wb - td, wb, extra))
			end
			local floorY = lo + SKIN
			if kind == 0 then
				thing("Shelf", mid, W * 0.42, floorY, floorY + H * 0.62, deep, { c = WOOD[1 + math.floor(h2 * 97) % #WOOD], m = "Wood" })
			elseif kind == 1 then
				thing("LampShade", mid, W * 0.16, lo + H * 0.42, lo + H * 0.56, deep * 0.8, { c = "#efe3c8", lit = "#ffd88a" })
			elseif kind == 2 then
				-- A plant: a ball of leaves (kept clear of the room's sides and floor).
				local r = math.min(W * 0.2, H * 0.22, deep)
				thing("Leaves", mid, r * 2, floorY + H * 0.12, floorY + H * 0.12 + r * 2, r * 2, { c = LEAF[1 + math.floor(h2 * 97) % #LEAF], m = "Grass", s = "Ball" })
			elseif kind == 3 then
				thing("SofaBack", (a + b) / 2, W * 0.7, floorY, floorY + H * 0.32, deep, { c = SOFA[1 + math.floor(h2 * 97) % #SOFA], m = "Fabric" })
			else
				thing("Art", mid, W * 0.3, lo + H * 0.45, lo + H * 0.7, 0.06, { c = ART[1 + math.floor(h2 * 97) % #ART] })
			end
		end
	end
	return out
end

-- The room openings alone, to cut out of the whole block in one go (client/WindowRooms uses
-- CSG for this, so the block's brick or wood pattern runs on round the windows unbroken, which
-- separate wall pieces can't do: each would start the pattern again). One box per usable pane,
-- from just outside the face to the back of its room.
function WindowRooms.holes(size: Size, panes: { Pane }): { Piece }
	local out: { Piece } = {}
	local use = WindowRooms.usable(size, panes)
	local depths = WindowRooms.depths(size, panes)
	local hx, hz = size.X / 2, size.Z / 2
	for i, p in panes do
		if not use[i] then
			continue
		end
		local D = depths[p.axis .. tostring(p.sign)]
		local w0, w1 = -0.05, D -- depth in from the face
		local u, v, w = (p.u0 + p.u1) / 2, (p.v0 + p.v1) / 2, (w0 + w1) / 2
		if p.axis == "X" then
			table.insert(out, { n = "Hole", x = p.sign * (hx - w), y = v, z = u, w = w1 - w0, h = p.v1 - p.v0, d = p.u1 - p.u0, pane = i })
		else
			table.insert(out, { n = "Hole", x = u, y = v, z = p.sign * (hz - w), w = p.u1 - p.u0, h = p.v1 - p.v0, d = w1 - w0, pane = i })
		end
	end
	return out
end

return WindowRooms
