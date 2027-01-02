--!strict
-- Rooms behind the windows of buildings that can't be walked into (interior mapping): the town's
-- buildings (server/TownView's web models) and the same models in Velora's suburbs and roadside
-- shops (client/CityProps). Their windows are glass panes on a solid wall block (shared/Models/
-- Grand.glaze, tagged "Window"); client/WindowRooms swaps such a block, near the camera only, for
-- the same block with a shallow room cut in behind each of its panes, and makes the panes see-
-- through. From outside the building looks exactly as before: same size, colour and material.
--
-- This is the arithmetic: a block's size and its panes (rectangles on its side faces) in, the
-- pieces to build out, in the block's own frame. Plain numbers, so tests can check it.
--   Core     the block, shrunk by the room depth on each side face that has a pane
--   Wall     a skin DEPTH thick over each such face: a thin front wall round the openings, and
--            behind it the wall round the rooms (which reach past their windows, as real rooms do)
--   Room*    each room's linings (back wall, sides, floor, ceiling), a ceiling light, and things
--            suited to the building: sofas and beds, desks, shelves of goods, beds and monitors...
-- Faces running along X (their normal along Z) give way to those along Z at the corners, so the
-- skins never overlap: the +X/-X skins run the block's whole depth, the +Z/-Z skins only between
-- them. A pane too near a corner, the top or the foot (where the room would cut into another skin
-- or the roof) gets no room.

local roblox: any = (getfenv(1) :: any).game
local ShopWindows: any = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ShopWindows"))
	else (require :: any)("./ShopWindows")

local WindowRooms = {}

-- How deep a room is, at most, and the least wall left in the middle (the block's core).
WindowRooms.DEPTH = 3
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
	street: boolean?, -- a window at street height: a shop's things stand in it (shared/ShopWindows)
	tight: boolean?, -- its room may not reach past the pane (something else of the model is near)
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
	-- A Z pane too near an X side's corner to clear its rooms: whichever side has more window
	-- keeps its rooms (strip windows running the length of a building beat its end's windows).
	local xArea = { X1 = 0, ["X-1"] = 0 }
	local blocked = { X1 = 0, ["X-1"] = 0 }
	for _, p in panes do
		local a = (p.u1 - p.u0) * (p.v1 - p.v0)
		if p.axis == "X" then
			local key = "X" .. p.sign
			xArea[key] += a
		else
			if out.X1 > 0 and hx - p.u1 - EDGE < MIN_DEPTH then
				blocked.X1 += a
			end
			if out["X-1"] > 0 and p.u0 + hx - EDGE < MIN_DEPTH then
				blocked["X-1"] += a
			end
		end
	end
	for _, key in { "X1", "X-1" } do
		if blocked[key] > xArea[key] then
			out[key] = 0
		end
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
	-- (The biggest first: a door's small pane in front of a shop's wide window doesn't take its room.)
	local order = {}
	for i in panes do
		out[i] = false
		table.insert(order, i)
	end
	local function area(i: number): number
		return (panes[i].u1 - panes[i].u0) * (panes[i].v1 - panes[i].v0)
	end
	table.sort(order, function(a, b)
		local x, y = area(a), area(b)
		return if x == y then a < b else x > y
	end)
	for k, i in order do
		local p = panes[i]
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
			for n = 1, k - 1 do
				local j = order[n]
				local q = panes[j]
				if out[j] and q.axis == p.axis and q.sign == p.sign and p.u0 < q.u1 and q.u0 < p.u1 and p.v0 < q.v1 and q.v0 < p.v1 then
					ok = false -- (overlapping panes: the bigger keeps its room)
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

-- ---- What's in the rooms ---------------------------------------------------------------------
-- Each building's rooms suit what it is (its model id: "pizza", "offices", "house"...): homes
-- get sofas, beds, kitchens and shelves; offices desks with lit screens, cabinets, whiteboards and
-- meeting tables; shops shelves of goods, counters and drinks fridges; cafés and diners counters,
-- booths, stools and menu boards; clinics beds, curtains and monitors; schools desks, chalkboards
-- and bookshelves; garages pegboards, workbenches, tyre stacks and tool chests. Colours by day
-- are a little dim (the rooms are in shade behind glass); lamps, screens and back walls glow at
-- night when WindowLights lights the window.

local KINDS: { [string]: string } = {}
local function kindsOf(kind: string, ids: string)
	for _, id in string.split(ids, " ") do
		KINDS[id] = kind
	end
end
kindsOf("home", "house bungalow cottage cabin condos duplex townhouse victorian trailer haunted motel crew")
kindsOf("grand", "mansion villa grandhotel symphony")
kindsOf("office", "offices hq glasstower cityhall postoffice police helipad clocktower stadium bank aquarium planetarium spacecenter")
kindsOf("shop", "market laundry parts tires arcade showroom wraps junkyard gas bowling cinema minigolf funfair waterpark pool")
kindsOf("food", "pizza burger diner coffee donut icecream hotdog tacos club")
kindsOf("clinic", "hospital vet rescue")
kindsOf("school", "school academy highschool university library")
kindsOf("garage", "bodyshop brakes garage lube muffler engines dynolab racefab tuner carwash firehouse busdepot")

-- A model id ("pizza@3/2x2x1", "pizza", "season:...") -> what its rooms hold.
function WindowRooms.kindOf(id: string?): string
	if not id then
		return "home"
	end
	local base = string.match(id, "^([%a_]+)") or ""
	return KINDS[base] or "home"
end

type Look = { walls: { string }, floors: { string }, ceiling: string, back: { string }, lamp: string, kit: { string } }
local LOOKS: { [string]: Look } = {
	home = {
		walls = { "#a39482", "#969da0", "#a89a86", "#9d8d7e", "#949b8f" },
		floors = { "#6e523b", "#7d5f44", "#5f4a3a", "#7a6a5c" },
		ceiling = "#c4bdb1",
		back = { "#e3bd7e", "#e8c896", "#dcae6a" },
		lamp = "#d8bd86",
		kit = { "sofa", "bed", "shelf", "tv", "kitchen", "table" },
	},
	grand = {
		walls = { "#c2ad8f", "#b6a7a0", "#a9b3a6", "#c4b59c" },
		floors = { "#5a3d2a", "#6a4a32" },
		ceiling = "#d2c9b8",
		back = { "#e3bd7e", "#e6c48e" },
		lamp = "#d8bd86",
		kit = { "sofa", "bed", "piano", "shelf", "table" },
	},
	office = {
		walls = { "#c3c7c9", "#b9bfc3", "#cbc8c0" },
		floors = { "#5d6670", "#6b6f73", "#59606a" },
		ceiling = "#d6d9da",
		back = { "#d6dce4", "#cfd8e2" },
		lamp = "#b9c4d4",
		kit = { "desk", "desk", "cabinet", "whiteboard", "meeting", "printer" },
	},
	shop = {
		walls = { "#ddd6ca", "#d1dcde", "#e6d9bf" },
		floors = { "#b2aba0", "#a9a39a" },
		ceiling = "#e2e0da",
		back = { "#e4d8bc", "#d8dee4" },
		lamp = "#d6c9a6",
		kit = { "goods", "goods", "counter", "fridge", "display" },
	},
	food = {
		walls = { "#e0c9a6", "#d3b29a", "#c7d9cf", "#e6c7b0" },
		floors = { "#7a3e2e", "#4a4440", "#6b4a35" },
		ceiling = "#e0d6c6",
		back = { "#e2b672", "#dca460" },
		lamp = "#d9b06e",
		kit = { "counter", "booth", "stools", "menu" },
	},
	clinic = {
		walls = { "#d7e3e0", "#dfe7ea", "#e2e6dc" },
		floors = { "#b2bdbb", "#a8b4b6" },
		ceiling = "#e6ecec",
		back = { "#d4e2e6", "#d0e4da" },
		lamp = "#bccbd0",
		kit = { "ward", "ward", "medcab", "desk" },
	},
	school = {
		walls = { "#e0d6ba", "#d2dac6", "#d9cfc2" },
		floors = { "#8a6a4a", "#7d5f44" },
		ceiling = "#e3ddcc",
		back = { "#e2d0a8", "#e6d8b8" },
		lamp = "#d6c49a",
		kit = { "pupils", "pupils", "chalkboard", "shelf", "globe" },
	},
	garage = {
		walls = { "#9a9d9f", "#a8a39a", "#8f979c" },
		floors = { "#6f7173", "#7b7d7f" },
		ceiling = "#b0b2b3",
		back = { "#dccaa6", "#d2d8de" },
		lamp = "#c8c8bc",
		kit = { "pegboard", "bench", "tyres", "toolbox" },
	},
}

-- The car ferry's decks: the lounge below, the cabins over it.
LOOKS.lounge = {
	walls = { "#e6e2d6", "#d8e2e4" },
	floors = { "#2f6f86", "#35586e" },
	ceiling = "#e4e6e4",
	back = { "#ecd6a4", "#e6cf9c" },
	lamp = "#d9c08a",
	kit = { "booth", "booth", "table", "sofa", "counter", "shelf" },
}
LOOKS.cabin = {
	walls = { "#dfd6c4", "#cfdadd" },
	floors = { "#35586e", "#6e523b" },
	ceiling = "#e4e6e4",
	back = { "#e8c896", "#e3bd7e" },
	lamp = "#d8bd86",
	kit = { "bed", "bed", "desk", "sofa" },
}

-- A hotel's or motel's guest rooms (every one has its bed or a sofa), and its lobby.
LOOKS.hotel = {
	walls = { "#b9ab95", "#a6b4b3", "#bda596", "#b3b49a" },
	floors = { "#7d5f44", "#8a7a63", "#6e523b" },
	ceiling = "#cfc8bb",
	back = { "#e3bd7e", "#e8c896" },
	lamp = "#d8bd86",
	kit = { "bed", "bed", "tv", "sofa", "table" },
}
LOOKS.lobby = {
	walls = { "#c4b59c", "#c9b7a4" },
	floors = { "#8a6a4a" },
	ceiling = "#d8d0c0",
	back = { "#e6c48e", "#e8c896" },
	lamp = "#d8bd86",
	kit = { "sofa", "counter", "table", "sofa", "piano", "shelf" },
}

-- Abandoned buildings (the desert's ghost town): bare boards under dust, and what was left behind,
-- by what the place was. Their kinds are "ruin:" and one of these.
for what, kit in {
	saloon = { "stools", "table", "shelf", "piano" },
	hotel = { "bed", "bed", "cabinet", "table" },
	bank = { "desk", "cabinet", "shelf" },
	assay = { "table", "shelf", "cabinet" },
	sheriff = { "table", "cabinet", "shelf" },
	store = { "shelf", "counter", "goods" },
	barber = { "table", "shelf", "cabinet" },
	church = { "pews" },
} :: { [string]: { string } } do
	LOOKS["ruin:" .. what] = {
		walls = { "#8a7760", "#7d6b57", "#937f66" },
		floors = { "#5f4c3a", "#6b5742" },
		ceiling = "#57483a",
		back = { "#8a7760", "#7d6b57" },
		lamp = "#57483a",
		kit = kit,
	}
end

-- A colour under a thick layer of dust, for those rooms.
local function dusty(hex: string): string
	local function ch(i: number, dust: number): number
		return math.floor((tonumber(string.sub(hex, i, i + 1), 16) or 128) * 0.35 + dust * 0.65 + 0.5)
	end
	return string.format("#%02x%02x%02x", ch(2, 104), ch(4, 88), ch(6, 68))
end

local WOOD = { "#8a6a4a", "#6e5038", "#a68462" }
local FABRIC = { "#5c6f82", "#8e5a4a", "#6b7f5a", "#b8a58a", "#7a5c8e", "#4f6b74" }
local ART = { "#e07a5f", "#3d85c6", "#d5e2e8", "#81b29a", "#c06c84", "#5b8e7d" }
local GOODS = { "#e4572e", "#f3a712", "#29335c", "#669bbc", "#a8c686", "#db5461", "#f0e2a3" }
local BOOKS = { "#8e3b46", "#2e5266", "#6e8b3d", "#c9a227", "#5d4e6d", "#a44a3f" }
local LEAF = { "#3f6b3a", "#4d7a3f", "#35603a" }
local SCREEN, SCREEN_LIT = "#1d2228", "#7f9fc4"
local METAL, DARK = "#9aa1a6", "#2f3337"

-- How far a room reaches past its window inside the wall (so you see floor below the sill and
-- wall beside the frame, like a real room), and the front wall's thickness round the opening.
local REACH_SIDE, REACH_DOWN, REACH_UP = 0.7, 0.6, 0.45
local FRONT = 0.3
local GAP = 0.12 -- wall kept between two rooms

-- Each usable pane's room rectangle on its face (u0, u1, v0, v1): the pane's, grown by the
-- reaches above as far as the face's edges and its neighbours allow. `tight` panes stay as they are.
local function rooms(size: Size, panes: { Pane }, use: { boolean }, depths: { [string]: number }): { [number]: { number } }
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local out: { [number]: { number } } = {}
	for i, p in panes do
		if use[i] then
			local lo, hi
			if p.axis == "X" then
				lo, hi = -hz + EDGE, hz - EDGE
			else
				lo, hi = -hx + depths["X-1"] + EDGE, hx - depths.X1 - EDGE
			end
			-- (Shallow rooms reach less: a deep reach into a thin room looks like a cupboard.)
			local t = if p.tight then 0 else math.clamp((depths[p.axis .. p.sign] - 0.8) / 1.2, 0.3, 1)
			out[i] = {
				math.max(lo, p.u0 - REACH_SIDE * t),
				math.min(hi, p.u1 + REACH_SIDE * t),
				math.max(-hy + EDGE, p.v0 - REACH_DOWN * t),
				math.min(hy - EDGE, p.v1 + REACH_UP * t),
			}
			-- (Never smaller than the pane itself.)
			local r = out[i]
			r[1], r[2], r[3], r[4] = math.min(r[1], p.u0), math.max(r[2], p.u1), math.min(r[3], p.v0), math.max(r[4], p.v1)
		end
	end
	-- Neighbours on a face split the wall between them, along whichever way they're furthest apart.
	for i, p in panes do
		for j, q in panes do
			if j > i and out[i] and out[j] and p.axis == q.axis and p.sign == q.sign then
				local a, b = out[i], out[j]
				if a[1] < b[2] and b[1] < a[2] and a[3] < b[4] and b[3] < a[4] then
					local gu = math.max(q.u0 - p.u1, p.u0 - q.u1)
					local gv = math.max(q.v0 - p.v1, p.v0 - q.v1)
					if gu >= gv then
						local half = math.max(0, (gu - GAP) / 2)
						if q.u0 >= p.u1 then
							a[2] = math.min(a[2], p.u1 + half)
							b[1] = math.max(b[1], q.u0 - half)
						else
							b[2] = math.min(b[2], q.u1 + half)
							a[1] = math.max(a[1], p.u0 - half)
						end
					else
						local half = math.max(0, (gv - GAP) / 2)
						if q.v0 >= p.v1 then
							a[4] = math.min(a[4], p.v1 + half)
							b[3] = math.max(b[3], q.v0 - half)
						else
							b[4] = math.min(b[4], q.v1 + half)
							a[3] = math.max(a[3], p.v0 - half)
						end
					end
				end
			end
		end
	end
	return out
end
WindowRooms.rooms = rooms

local function frontOf(D: number): number
	return math.min(FRONT, D * 0.3)
end

-- The pieces for a block of `size` with `panes` on its sides (WindowRooms.usable picks which get
-- rooms). Without any usable pane, nothing: the block stays as it is. `kind`: what the building
-- is (WindowRooms.kindOf); `low`: phones and low graphics (fewer things in each room). `id`: the
-- building's model id, for what stands in its street windows.
function WindowRooms.carve(size: Size, panes: { Pane }, kind: string?, low: boolean?, id: string?): { Piece }
	local wares = ShopWindows.of(id)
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
	local look = LOOKS[kind or "home"] or LOOKS.home
	local ruin = string.sub(kind or "", 1, 5) == "ruin:"
	local rects = rooms(size, panes, use, depths)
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
		local T = frontOf(D)
		local u0, u1
		if axis == "X" then
			u0, u1 = -hz, hz
		else
			u0, u1 = cx0, cx1
		end
		local openings, cavities = {}, {}
		for _, i in list do
			local p = panes[i]
			table.insert(openings, { p.u0, p.u1, p.v0, p.v1 })
			table.insert(cavities, rects[i])
		end
		-- The front wall round the openings, and behind it the wall round the (bigger) rooms.
		for _, r in around(u0, u1, -hy, hy, openings) do
			table.insert(out, box(axis, sign, "Wall", r[1], r[2], r[3], r[4], 0, T))
		end
		for _, r in around(u0, u1, -hy, hy, cavities) do
			table.insert(out, box(axis, sign, "Wall", r[1], r[2], r[3], r[4], T, D))
		end
		-- Each room: linings, a ceiling light, and things along it.
		for _, i in list do
			local p = panes[i]
			local r = rects[i]
			local h1 = hash(p.seed, 11)
			local h2 = hash(p.seed * 3 + 1, 29)
			local function pick<T>(list_: { T }, h: number): T
				return list_[1 + math.floor(h * 997) % #list_]
			end
			local wall = pick(look.walls, h1)
			local floor = pick(look.floors, h2)
			local a, b, lo, hi = r[1], r[2], r[3], r[4]
			local wb = D - 0.08 -- the back wall's face
			local wf = T + 0.02 -- just behind the front wall
			table.insert(out, box(axis, sign, "RoomBack", a, b, lo, hi, wb, D, { pane = i, c = wall, lit = pick(look.back, h1 * 7) }))
			table.insert(out, box(axis, sign, "RoomSide", a, a + SKIN, lo, hi, T, wb, { pane = i, c = wall }))
			table.insert(out, box(axis, sign, "RoomSide", b - SKIN, b, lo, hi, T, wb, { pane = i, c = wall }))
			table.insert(out, box(axis, sign, "RoomFloor", a + SKIN, b - SKIN, lo, lo + SKIN, T, wb, { pane = i, c = floor, m = if look == LOOKS.garage or look == LOOKS.clinic or look == LOOKS.shop then nil else "Wood" }))
			table.insert(out, box(axis, sign, "RoomCeiling", a + SKIN, b - SKIN, hi - SKIN, hi, T, wb, { pane = i, c = look.ceiling }))
			local f, c = lo + SKIN, hi - SKIN -- floor and ceiling heights
			local L, R = a + SKIN + 0.04, b - SKIN - 0.04 -- the room's inside, across
			local RD, RH = wb - wf, c - f
			-- A shop's street window: a bench along the glass up to its sill, its things in a row on it. The
			-- room behind keeps the rest of the depth.
			if wares and p.street and RD >= 1.1 and p.u1 - p.u0 >= 1.8 and p.v1 - p.v0 >= 1.8 then
				local deep = math.min(1.5, RD * 0.6)
				local top = math.max(f + 0.1, p.v0 + 0.06)
				-- (Clear of the window's frame, and of a door's beside it.)
				local l, q = math.max(L, p.u0 + 0.2), math.min(R, p.u1 - 0.2)
				local function put(nm: string, u: number, tw: number, y0: number, y1: number, wc: number, td: number, extra: { [string]: any })
					extra.pane = i
					table.insert(out, box(axis, sign, nm, u - tw / 2, u + tw / 2, y0, y1, wc - td / 2, wc + td / 2, extra))
				end
				local wc = wf + deep / 2
				put("DisplayBase", (L + R) / 2, R - L, f, top - 0.06, wc, deep - 0.06, { c = "#5d4636", m = "Wood" })
				put("DisplayTop", (L + R) / 2, R - L, top - 0.06, top, wc, deep, { c = "#8a6a4a", m = "Wood" })
				-- (Under half the window's height, so the room still shows over them.)
				local tall = (p.v1 - p.v0) * 0.5
				local many = math.clamp(math.floor((q - l) / 1.75), 1, if low then 2 else 8)
				local each = (q - l) / many
				local from = math.floor(hash(p.seed * 5, 13) * 97)
				-- (One size for all of them, so a cup isn't drawn as big as a tyre stack.)
				local m = math.huge
				for _, t in wares do
					m = math.min(m, (each - 0.12) / t.wide, (deep - 0.04) / t.deep, (math.min(tall, c - top - 0.05)) / t.tall, 1.9)
				end
				for s = 1, many do
					local t = wares[(from + s) % #wares + 1]
					local u = l + each * (s - 0.5)
					for _, b in t.bits do
						put("Ware", u + b.u * m, b.w * m, top + b.y0 * m, top + b.y1 * m, wc, b.d * m, { c = b.c, s = b.s, m = b.m })
					end
				end
				wf += deep + 0.04
				RD = wb - wf
			end
			-- A ceiling light, a little in from the window (lit at night).
			if not low and not ruin then
				local lw = math.min(1.2, (R - L) * 0.4)
				local mid = (a + b) / 2
				table.insert(out, box(axis, sign, "RoomLamp", mid - lw / 2, mid + lw / 2, c - 0.06, c, wf + RD * 0.35, wf + RD * 0.65, { pane = i, c = "#e9e4da", lit = look.lamp }))
			end
			-- Things, one set per slot across the room. k: their size (a room 4 studs high = 1).
			local k = math.clamp(RH / 4, 0.4, 1.5)
			-- (Wards, offices and classrooms sit closer together.)
			local slot = (if look == LOOKS.clinic or look == LOOKS.office or look == LOOKS.school or look == LOOKS.lounge then 2.2 else 2.7) * k
			local n = math.max(1, math.floor((R - L) / slot))
			n = math.min(n, if low then 1 else 8)
			local sw = (R - L) / n
			for s = 1, n do
				local cu = L + sw * (s - 0.5)
				local hs = hash(p.seed * 7 + s, 41)
				local what = pick(look.kit, hs)
				-- A shallow room takes only what stands flat to its back wall.
				local FLAT = { shelf = true, goods = true, whiteboard = true, chalkboard = true, menu = true, pegboard = true }
				if RD < 1.2 * k and not FLAT[what] then
					local flat = {}
					for _, w in look.kit do
						if FLAT[w] then
							table.insert(flat, w)
						end
					end
					what = if #flat > 0 then pick(flat, hs) else "art"
				end
				-- Each set's size: fits its slot, the room's depth and height.
				local function scale(wn: number, dn: number, hn: number): number
					return math.min(k, (sw - 0.1) / wn, (RD - 0.02) / dn, (RH - 0.05) / hn)
				end
				local function put(nm: string, cuu: number, tw: number, y0: number, y1: number, w0: number, w1: number, extra: { [string]: any })
					extra.pane = i
					w0, w1 = math.max(w0, wf), math.min(w1, wb)
					y0, y1 = math.max(y0, f), math.min(y1, c)
					if w1 - w0 > 0.02 and y1 - y0 > 0.02 and tw > 0.02 then
						table.insert(out, box(axis, sign, nm, cuu - tw / 2, cuu + tw / 2, y0, y1, w0, w1, extra))
					end
				end
				-- Against the back wall (depth td), or standing at depth wc in the room.
				local function back(nm: string, cuu: number, tw: number, y0: number, y1: number, td: number, extra: { [string]: any })
					put(nm, cuu, tw, y0, y1, wb - td, wb, extra)
				end
				local function stand(nm: string, cuu: number, tw: number, y0: number, y1: number, wc: number, td: number, extra: { [string]: any })
					put(nm, cuu, tw, y0, y1, wc - td / 2, wc + td / 2, extra)
				end
				local wood = pick(WOOD, hs * 3)
				local cloth = pick(FABRIC, hs * 5)
				local function plant(cuu: number, m: number)
					back("Pot", cuu, 0.35 * m, f, f + 0.4 * m, 0.35 * m, { c = "#8b5a3c" })
					back("Leaves", cuu, 0.6 * m, f + 0.35 * m, f + 0.95 * m, 0.6 * m, { c = pick(LEAF, hs * 7), m = "Grass", s = "Ball" })
				end
				local function art(cuu: number, m: number, y: number)
					back("Frame", cuu, 0.9 * m, y, y + 0.65 * m, 0.04, { c = "#3a3230" })
					back("Art", cuu, 0.78 * m, y + 0.06 * m, y + 0.59 * m, 0.06, { c = pick(ART, hs * 11) })
					if not low then
						-- (Hills along the foot of it, so it reads as a picture when the wall behind is lit.)
						back("Art", cuu - 0.14 * m, 0.5 * m, y + 0.06 * m, y + 0.24 * m, 0.075, { c = "#2f4f4a" })
						back("Art", cuu + 0.2 * m, 0.38 * m, y + 0.06 * m, y + 0.32 * m, 0.07, { c = "#47706a" })
					end
				end
				local function chair(cuu: number, wc: number, m: number, facing: number)
					stand("Seat", cuu, 0.5 * m, f + 0.42 * m, f + 0.5 * m, wc, 0.5 * m, { c = cloth, m = "Fabric" })
					stand("ChairLeg", cuu, 0.08 * m, f, f + 0.42 * m, wc, 0.08 * m, { c = DARK })
					stand("ChairBack", cuu, 0.5 * m, f + 0.5 * m, f + 1.05 * m, wc + facing * 0.23 * m, 0.06 * m, { c = cloth, m = "Fabric" })
				end
				-- Something on the wall at window height, seen from the street below (beside things
				-- that keep low).
				local LOW = { bed = true, tv = true, table = true, meeting = true, desk = true, cabinet = true, medcab = true, printer = true, counter = true, display = true, booth = true, ward = true, pews = true, pupils = true, globe = true, bench = true, tyres = true, toolbox = true, kitchen = true }
				if what == "art" then
					local m = scale(1.0, 0.1, 0.8)
					art(cu, m, math.max(f + 0.2, (p.v0 + p.v1) / 2 - 0.35 * m))
				elseif LOW[what] and not low then
					local m = scale(1.2, 0.1, 2.2)
					local top = f + (if what == "kitchen" then 2.15 elseif what == "ward" then 1.6 else 1.35) * k
					local y = math.max(top, (p.v0 + p.v1) / 2 - 0.3 * m)
					if y + 0.65 * m <= c - 0.1 then
						art(cu + (if what == "bed" then -0.15 else 0) * m, m, y)
					end
				end
				if what == "sofa" then
					local m = scale(2.1, 0.9, 2.2)
					back("Sofa", cu, 1.8 * m, f, f + 0.45 * m, 0.8 * m, { c = cloth, m = "Fabric" })
					back("SofaBack", cu, 1.8 * m, f + 0.45 * m, f + 0.95 * m, 0.22 * m, { c = cloth, m = "Fabric" })
					back("SofaArm", cu - 0.95 * m, 0.2 * m, f, f + 0.68 * m, 0.8 * m, { c = cloth, m = "Fabric" })
					back("SofaArm", cu + 0.95 * m, 0.2 * m, f, f + 0.68 * m, 0.8 * m, { c = cloth, m = "Fabric" })
					if not low then
						back("Cushion", cu - 0.5 * m, 0.4 * m, f + 0.45 * m, f + 0.8 * m, 0.34 * m, { c = pick(ART, hs * 13), m = "Fabric" })
						art(cu, m, f + 1.3 * m)
						stand("Rug", cu, 1.6 * m, f, f + 0.03, wb - 1.3 * m, 0.9 * m, { c = pick(ART, hs * 17), m = "Fabric" })
					end
				elseif what == "bed" then
					local m = scale(2.2, 2.0, 1.3)
					back("BedFrame", cu - 0.15 * m, 1.6 * m, f, f + 0.35 * m, 1.9 * m, { c = wood, m = "Wood" })
					back("Mattress", cu - 0.15 * m, 1.5 * m, f + 0.35 * m, f + 0.55 * m, 1.85 * m, { c = "#ece7dc", m = "Fabric" })
					back("Blanket", cu - 0.15 * m, 1.54 * m, f + 0.4 * m, f + 0.6 * m, 1.2 * m, { c = cloth, m = "Fabric" })
					back("Headboard", cu - 0.15 * m, 1.7 * m, f, f + 1.1 * m, 0.12 * m, { c = wood, m = "Wood" })
					if not low then
						back("Pillow", cu - 0.15 * m, 1.2 * m, f + 0.55 * m, f + 0.72 * m, 0.4 * m, { c = "#f4f1ea", m = "Fabric" })
						back("Nightstand", cu + 0.9 * m, 0.38 * m, f, f + 0.5 * m, 0.4 * m, { c = wood, m = "Wood" })
						back("LampShade", cu + 0.9 * m, 0.3 * m, f + 0.62 * m, f + 0.9 * m, 0.3 * m, { c = "#efe3c8", lit = "#d9ae6a" })
					end
				elseif what == "shelf" then
					local m = scale(1.3, 0.45, 2.0)
					back("Shelf", cu, 1.2 * m, f, f + 1.9 * m, 0.4 * m, { c = wood, m = "Wood" })
					for row = 0, if low then 1 else 2 do
						local y = f + (0.15 + row * 0.6) * m
						back("Books", cu, 1.04 * m, y, y + 0.36 * m, 0.42 * m, { c = pick(BOOKS, hs * (19 + row)) })
					end
				elseif what == "tv" then
					local m = scale(2.0, 0.6, 1.5)
					back("TvUnit", cu, 1.4 * m, f, f + 0.5 * m, 0.45 * m, { c = wood, m = "Wood" })
					back("Tv", cu, 1.2 * m, f + 0.62 * m, f + 1.32 * m, 0.07 * m, { c = SCREEN, lit = SCREEN_LIT })
					if not low then
						plant(cu + 0.85 * m, m)
					end
				elseif what == "kitchen" then
					local m = scale(2.0, 0.7, 2.2)
					local cw = math.min(sw - 0.1, 2.0 * m)
					back("Counter", cu, cw, f, f + 0.88 * m, 0.6 * m, { c = pick({ "#e8e4dc", "#6f8a91", "#b9a07e" }, hs * 3) })
					back("Worktop", cu, cw + 0.04, f + 0.88 * m, f + 0.95 * m, 0.64 * m, { c = "#3b3a38" })
					if not low and RH > 2.3 * m then
						back("Cupboards", cu, cw, f + 1.5 * m, f + 2.1 * m, 0.35 * m, { c = pick({ "#e8e4dc", "#6f8a91", "#b9a07e" }, hs * 3) })
						back("Kettle", cu + 0.4 * m, 0.2 * m, f + 0.95 * m, f + 1.2 * m, 0.2 * m, { c = "#c0392b" })
					end
				elseif what == "table" or what == "meeting" then
					local m = scale(if what == "meeting" then 2.4 else 1.9, 1.6, 1.2)
					local wc = wb - 0.95 * m
					local tw = if what == "meeting" then 1.6 * m else 1.1 * m
					stand("TableTop", cu, tw, f + 0.72 * m, f + 0.8 * m, wc, 0.8 * m, { c = if what == "meeting" then "#d8d2c4" else wood, m = if what == "meeting" then nil else "Wood" })
					stand("TableLeg", cu, 0.14 * m, f, f + 0.72 * m, wc, 0.14 * m, { c = DARK })
					if not low then
						chair(cu - tw / 2 - 0.15 * m, wc, m, 0)
						chair(cu + tw / 2 + 0.15 * m, wc, m, 0)
					end
				elseif what == "piano" then
					local m = scale(1.8, 0.8, 1.6)
					back("Piano", cu, 1.5 * m, f, f + 1.25 * m, 0.6 * m, { c = "#1f1b1a" })
					back("Keys", cu, 1.3 * m, f + 0.72 * m, f + 0.78 * m, 0.85 * m, { c = "#f2efe8" })
					if not low then
						art(cu, m, f + 1.5 * m)
					end
				elseif what == "desk" then
					local m = scale(1.8, 1.6, 1.4)
					local kd = math.min(RD - 0.05, 1.6 * m)
					back("DeskTop", cu, 1.6 * m, f + 0.72 * m, f + 0.8 * m, 0.8 * m, { c = if look == LOOKS.clinic then "#e8e8e4" else pick({ "#d8d2c4", "#8a6a4a", "#e9e9e6" }, hs * 3) })
					back("DeskPanel", cu, 1.5 * m, f, f + 0.72 * m, 0.08 * m, { c = METAL })
					if ruin then
						back("Ledger", cu - 0.2 * m, 0.45 * m, f + 0.8 * m, f + 0.88 * m, 0.5 * m, { c = BOOKS[1] })
						back("InkPot", cu + 0.35 * m, 0.12 * m, f + 0.8 * m, f + 0.95 * m, 0.4 * m, { c = DARK })
					else
						back("Screen", cu, 0.7 * m, f + 0.85 * m, f + 1.3 * m, 0.48 * m, { c = SCREEN, lit = SCREEN_LIT })
						back("ScreenBack", cu, 0.72 * m, f + 0.84 * m, f + 1.31 * m, 0.42 * m, { c = DARK })
					end
					if kd >= 1.5 * m and not low then
						chair(cu, wb - 1.25 * m, m, -1)
					end
				elseif what == "cabinet" or what == "medcab" then
					local m = scale(1.6, 0.6, 1.5)
					back("Cabinet", cu - 0.3 * m, 0.7 * m, f, f + 1.3 * m, 0.55 * m, { c = if what == "medcab" then "#f1f3f2" else "#8c949a" })
					back("Drawer", cu - 0.3 * m, 0.6 * m, f + 0.85 * m, f + 0.88 * m, 0.57 * m, { c = DARK })
					back("Drawer", cu - 0.3 * m, 0.6 * m, f + 0.45 * m, f + 0.48 * m, 0.57 * m, { c = DARK })
					if what == "medcab" then
						back("Cross", cu - 0.3 * m, 0.3 * m, f + 1.0 * m, f + 1.1 * m, 0.58 * m, { c = "#d63b3b" })
						back("Cross", cu - 0.3 * m, 0.1 * m, f + 0.9 * m, f + 1.2 * m, 0.58 * m, { c = "#d63b3b" })
					elseif not low and not ruin then
						plant(cu + 0.45 * m, m)
					end
				elseif what == "whiteboard" or what == "chalkboard" or what == "menu" then
					local m = scale(1.8, 0.2, 2.2)
					local board = if what == "whiteboard" then "#e3e7e5" elseif what == "chalkboard" then "#2f4a3a" else "#2b2826"
					local y0 = f + (if what == "menu" then 1.2 else 0.85) * m
					back("BoardFrame", cu, 1.7 * m, y0, y0 + 1.0 * m, 0.05, { c = if what == "whiteboard" then METAL else wood, m = if what == "whiteboard" then nil else "Wood" })
					back("Board", cu, 1.58 * m, y0 + 0.06 * m, y0 + 0.94 * m, 0.07, { c = board })
					if what == "menu" and not low then
						-- (Its lines of chalk: the board stays dark when the room's lit.)
						for i, long in { 0.7, 1.2, 1.0, 1.25 } do
							local v = y0 + (0.88 - i * 0.185) * m
							back("Line", cu - (1.3 - long) * 0.5 * m, long * m, v, v + 0.06 * m, 0.085, { c = if i == 1 then "#f0b95a" else "#dfe4e2" })
						end
					end
					if what == "menu" then
						back("Counter", cu, math.min(sw - 0.1, 1.9 * m), f, f + 0.95 * m, 0.6 * m, { c = wood, m = "Wood" })
					elseif not low then
						back("Ledge", cu, 1.5 * m, y0 - 0.06 * m, y0, 0.15 * m, { c = METAL })
					end
				elseif what == "printer" then
					local m = scale(1.6, 0.6, 1.2)
					back("Printer", cu - 0.3 * m, 0.7 * m, f, f + 0.95 * m, 0.55 * m, { c = "#d9dcde" })
					back("PrinterTop", cu - 0.3 * m, 0.6 * m, f + 0.95 * m, f + 1.02 * m, 0.45 * m, { c = DARK })
					if not low then
						plant(cu + 0.45 * m, m)
					end
				elseif what == "goods" then
					local m = scale(1.5, 0.5, 2.0)
					back("Rack", cu, 1.4 * m, f, f + 1.85 * m, 0.45 * m, { c = "#c9ccd0" })
					for row = 0, if low then 1 else 2 do
						local y = f + (0.12 + row * 0.6) * m
						back("Goods", cu - 0.33 * m, 0.6 * m, y, y + 0.38 * m, 0.47 * m, { c = pick(GOODS, hs * (23 + row)) })
						if not low then
							back("Goods", cu + 0.33 * m, 0.6 * m, y, y + 0.3 * m, 0.47 * m, { c = pick(GOODS, hs * (29 + row)) })
						end
					end
				elseif what == "counter" then
					local m = scale(1.9, 1.0, 1.4)
					local wc = wb - 0.9 * m
					stand("Counter", cu, 1.7 * m, f, f + 0.95 * m, wc, 0.6 * m, { c = wood, m = "Wood" })
					stand("CounterTop", cu, 1.76 * m, f + 0.95 * m, f + 1.02 * m, wc, 0.66 * m, { c = "#3b3a38" })
					stand("Till", cu + 0.45 * m, 0.4 * m, f + 1.02 * m, f + 1.3 * m, wc, 0.32 * m, { c = DARK })
					if not low then
						back("ShelfBack", cu, 1.6 * m, f + 1.1 * m, f + 1.16 * m, 0.3 * m, { c = wood, m = "Wood" })
						back("Goods", cu - 0.4 * m, 0.5 * m, f + 1.16 * m, f + 1.45 * m, 0.25 * m, { c = pick(GOODS, hs * 31) })
					end
				elseif what == "fridge" then
					local m = scale(1.2, 0.7, 2.2)
					back("Fridge", cu, 1.0 * m, f, f + 2.0 * m, 0.6 * m, { c = "#e9ecee" })
					back("FridgeGlass", cu, 0.84 * m, f + 0.15 * m, f + 1.85 * m, 0.62 * m, { c = "#bcd6dd", lit = "#b8cdd6" })
					if not low then
						for row = 0, 2 do
							local y = f + (0.3 + row * 0.5) * m
							back("Drinks", cu, 0.74 * m, y, y + 0.28 * m, 0.64 * m, { c = pick(GOODS, hs * (37 + row)) })
						end
					end
				elseif what == "display" then
					local m = scale(1.5, 1.0, 1.2)
					local wc = wb - 0.8 * m
					stand("Display", cu, 1.2 * m, f, f + 0.8 * m, wc, 0.7 * m, { c = "#e8e4dc" })
					stand("Goods", cu - 0.3 * m, 0.4 * m, f + 0.8 * m, f + 1.05 * m, wc, 0.35 * m, { c = pick(GOODS, hs * 41) })
					stand("Goods", cu + 0.3 * m, 0.35 * m, f + 0.8 * m, f + 1.15 * m, wc, 0.3 * m, { c = pick(GOODS, hs * 43) })
				elseif what == "booth" then
					local m = scale(1.9, 1.4, 1.3)
					local wc = wb - 0.7 * m
					back("BoothBack", cu, 1.8 * m, f, f + 1.05 * m, 0.25 * m, { c = pick({ "#b03a2e", "#2e6f8e", "#7a5230" }, hs * 3), m = "Fabric" })
					back("BoothSeat", cu, 1.8 * m, f, f + 0.45 * m, 0.6 * m, { c = pick({ "#b03a2e", "#2e6f8e", "#7a5230" }, hs * 3), m = "Fabric" })
					stand("TableTop", cu, 1.2 * m, f + 0.72 * m, f + 0.78 * m, wc - 0.55 * m, 0.6 * m, { c = "#e8e4dc" })
					stand("TableLeg", cu, 0.12 * m, f, f + 0.72 * m, wc - 0.55 * m, 0.12 * m, { c = METAL })
				elseif what == "stools" then
					local m = scale(1.9, 1.2, 1.4)
					back("Counter", cu, math.min(sw - 0.1, 1.9 * m), f, f + 1.0 * m, 0.55 * m, { c = wood, m = "Wood" })
					back("CounterTop", cu, math.min(sw - 0.06, 1.95 * m), f + 1.0 * m, f + 1.07 * m, 0.6 * m, { c = "#3b3a38" })
					if not low then
						for _, o in { -0.5, 0.5 } do
							stand("Stool", cu + o * m, 0.36 * m, f + 0.62 * m, f + 0.7 * m, wb - 0.85 * m, 0.36 * m, { c = "#b03a2e", s = "Cyl" })
							stand("StoolLeg", cu + o * m, 0.07 * m, f, f + 0.62 * m, wb - 0.85 * m, 0.07 * m, { c = METAL })
						end
					end
				elseif what == "ward" then
					local m = scale(2.2, 2.0, 1.9)
					back("BedFrame", cu - 0.2 * m, 0.95 * m, f, f + 0.55 * m, 1.9 * m, { c = "#c9cfd2" })
					back("Mattress", cu - 0.2 * m, 0.9 * m, f + 0.55 * m, f + 0.68 * m, 1.85 * m, { c = "#f4f6f6", m = "Fabric" })
					back("Blanket", cu - 0.2 * m, 0.94 * m, f + 0.6 * m, f + 0.72 * m, 1.1 * m, { c = "#8fb9c9", m = "Fabric" })
					back("Pillow", cu - 0.2 * m, 0.7 * m, f + 0.68 * m, f + 0.82 * m, 0.35 * m, { c = "#ffffff", m = "Fabric" })
					if not low then
						back("MonitorPole", cu + 0.55 * m, 0.06 * m, f, f + 1.55 * m, 0.2 * m, { c = METAL })
						back("Monitor", cu + 0.55 * m, 0.45 * m, f + 1.2 * m, f + 1.55 * m, 0.28 * m, { c = SCREEN, lit = "#5fbf86" })
						stand("Curtain", cu + 0.9 * m, 0.05 * m, f + 0.1 * m, f + 1.9 * m, wb - 0.8 * m, 1.4 * m, { c = "#a9d6cf", m = "Fabric" })
					end
				elseif what == "pupils" then
					local m = scale(2.2, 1.3, 1.2)
					for _, o in { -0.55, 0.55 } do
						back("DeskTop", cu + o * m, 0.8 * m, f + 0.62 * m, f + 0.68 * m, 0.55 * m, { c = "#c8a878", m = "Wood" })
						back("DeskLeg", cu + o * m, 0.7 * m, f, f + 0.62 * m, 0.06 * m, { c = METAL })
						if not low then
							stand("Seat", cu + o * m, 0.42 * m, f + 0.36 * m, f + 0.42 * m, wb - 0.85 * m, 0.4 * m, { c = "#3f7fbf" })
							stand("ChairBack", cu + o * m, 0.42 * m, f + 0.42 * m, f + 0.85 * m, wb - 1.06 * m, 0.05 * m, { c = "#3f7fbf" })
						end
					end
				elseif what == "globe" then
					local m = scale(1.5, 0.6, 1.4)
					back("Cabinet", cu, 1.2 * m, f, f + 0.8 * m, 0.5 * m, { c = wood, m = "Wood" })
					back("Globe", cu - 0.25 * m, 0.42 * m, f + 0.9 * m, f + 1.32 * m, 0.42 * m, { c = "#3d7fb8", s = "Ball" })
					back("GlobeStand", cu - 0.25 * m, 0.08 * m, f + 0.8 * m, f + 0.92 * m, 0.08 * m, { c = "#c9a227" })
					if not low then
						back("Books", cu + 0.3 * m, 0.45 * m, f + 0.8 * m, f + 1.1 * m, 0.3 * m, { c = pick(BOOKS, hs * 7) })
					end
				elseif what == "pegboard" then
					local m = scale(1.8, 0.4, 2.0)
					back("Pegboard", cu, 1.6 * m, f + 0.9 * m, f + 1.9 * m, 0.05, { c = "#b98d5b", m = "Wood" })
					local tools = if low then 2 else 4
					for t = 1, tools do
						local tu = cu - 0.6 * m + (t - 1) * (1.2 * m / math.max(1, tools - 1))
						back("Tool", tu, 0.08 * m, f + 1.15 * m, f + 1.65 * m - (t % 2) * 0.15 * m, 0.1, { c = if t % 2 == 0 then "#c0392b" else DARK })
					end
					back("BenchTop", cu, 1.6 * m, f + 0.8 * m, f + 0.88 * m, 0.4 * m, { c = "#7a5a3a", m = "Wood" })
				elseif what == "bench" then
					local m = scale(1.9, 0.8, 1.4)
					back("BenchTop", cu, 1.7 * m, f + 0.82 * m, f + 0.92 * m, 0.7 * m, { c = "#7a5a3a", m = "Wood" })
					back("BenchBase", cu, 1.6 * m, f, f + 0.82 * m, 0.6 * m, { c = "#5b6b78" })
					if not low then
						back("Vise", cu - 0.6 * m, 0.25 * m, f + 0.92 * m, f + 1.1 * m, 0.3 * m, { c = "#2e5e9e" })
						back("Part", cu + 0.3 * m, 0.4 * m, f + 0.92 * m, f + 1.12 * m, 0.35 * m, { c = METAL })
					end
				elseif what == "pews" then
					-- Two rows facing along the nave, a hymn book left on one.
					local m = scale(2.0, 1.7, 1.2)
					for row, wc in { wb - 0.35 * m, wb - 1.15 * m } do
						stand("PewSeat", cu, 1.8 * m, f + 0.42 * m, f + 0.5 * m, wc, 0.5 * m, { c = wood, m = "Wood" })
						stand("PewBack", cu, 1.8 * m, f + 0.5 * m, f + 1.05 * m, wc + 0.22 * m, 0.08 * m, { c = wood, m = "Wood" })
						for _, o in { -0.86, 0.86 } do
							stand("PewEnd", cu + o * m, 0.1 * m, f, f + (if low then 0.5 else 0.8) * m, wc, 0.5 * m, { c = wood, m = "Wood" })
						end
						if row == 1 and not low then
							stand("HymnBook", cu + 0.3 * m, 0.22 * m, f + 0.5 * m, f + 0.56 * m, wc, 0.28 * m, { c = BOOKS[1] })
						end
					end
				elseif what == "tyres" then
					local m = scale(1.6, 0.8, 1.6)
					for t = 0, if low then 1 else 2 do
						back("Tyre", cu - 0.35 * m, 0.7 * m, f + t * 0.3 * m, f + (t + 1) * 0.3 * m - 0.02, 0.7 * m, { c = "#222426", s = "Cyl" })
					end
					if not low then
						back("Tyre", cu + 0.45 * m, 0.7 * m, f, f + 0.28 * m, 0.7 * m, { c = "#222426", s = "Cyl" })
					end
				elseif what == "art" then
					-- (Hung above.)
				else -- toolbox
					local m = scale(1.6, 0.6, 1.4)
					back("Toolbox", cu - 0.25 * m, 0.75 * m, f, f + 1.05 * m, 0.48 * m, { c = "#c0392b" })
					for d = 1, if low then 1 else 3 do
						back("Drawer", cu - 0.25 * m, 0.65 * m, f + d * 0.25 * m, f + d * 0.25 * m + 0.03, 0.5 * m, { c = DARK })
					end
					if not low then
						back("Oil", cu + 0.45 * m, 0.25 * m, f, f + 0.45 * m, 0.25 * m, { c = "#e0a526", s = "Cyl" })
					end
				end
			end
		end
	end
	if ruin then
		-- (Left for years: everything under the same dust, nothing lit.)
		for _, p in out do
			if p.n ~= "Core" and p.n ~= "Wall" then
				p.c, p.lit = dusty(p.c or "#6b5a47"), nil
			end
		end
	end
	return out
end

-- The room openings and rooms alone, to cut out of the whole block in one go (client/WindowRooms
-- uses CSG for this, so the block's brick or wood pattern runs on round the windows unbroken,
-- which separate wall pieces can't do: each would start the pattern again). Per usable pane: its
-- opening, from just outside the face through the front wall, and its room behind that.
function WindowRooms.holes(size: Size, panes: { Pane }): { Piece }
	local out: { Piece } = {}
	local use = WindowRooms.usable(size, panes)
	local depths = WindowRooms.depths(size, panes)
	local rects = rooms(size, panes, use, depths)
	local hx, hz = size.X / 2, size.Z / 2
	local function add(p: Pane, i: number, u0: number, u1: number, v0: number, v1: number, w0: number, w1: number)
		local u, v, w = (u0 + u1) / 2, (v0 + v1) / 2, (w0 + w1) / 2
		if p.axis == "X" then
			table.insert(out, { n = "Hole", x = p.sign * (hx - w), y = v, z = u, w = w1 - w0, h = v1 - v0, d = u1 - u0, pane = i })
		else
			table.insert(out, { n = "Hole", x = u, y = v, z = p.sign * (hz - w), w = u1 - u0, h = v1 - v0, d = w1 - w0, pane = i })
		end
	end
	for i, p in panes do
		if use[i] then
			local D = depths[p.axis .. tostring(p.sign)]
			local T = frontOf(D)
			local r = rects[i]
			add(p, i, p.u0, p.u1, p.v0, p.v1, -0.05, T + 0.01)
			add(p, i, r[1], r[2], r[3], r[4], T, D)
		end
	end
	return out
end

-- The rooms someone can be seen in: wide and deep enough for them to walk to and fro behind the
-- window, with nothing in their way that shows over the sill. On a face: from u0 to u1 along it (u0 =
-- u1: just room to stand), `w` in from its surface, their feet at `floor`, `k` their size (1: as big
-- as the people outside).
export type Spot = { axis: string, sign: number, u0: number, u1: number, w: number, floor: number, k: number, pane: number }
-- (A person's height, half their thickness seen walking by, and half their width with their arms.)
local TALL, HALF, ARMS = 5.5, 0.75, 1.2
function WindowRooms.spots(size: Size, panes: { Pane }, pieces: { Piece }): { Spot }
	local out: { Spot } = {}
	local use = WindowRooms.usable(size, panes)
	local depths = WindowRooms.depths(size, panes)
	local rects = rooms(size, panes, use, depths)
	local hx, hz = size.X / 2, size.Z / 2
	for i, p in panes do
		local r = rects[i]
		if not r then
			continue
		end
		local D = depths[p.axis .. p.sign]
		local T = frontOf(D)
		-- (In a low room their shoes are a little under its floor, which the sill hides.)
		local sunk = if p.v0 - r[3] > 0.3 then 0.5 else 0
		-- (Their whole head in the window, not behind the wall over it.)
		local k = math.min(0.95, (math.min(r[4] - SKIN - 0.04, p.v1 + 0.15) - r[3] - SKIN + sunk) / TALL)
		if k < 0.6 or D - T < 2 * ARMS * k + 0.16 or r[2] - r[1] < 2 * ARMS * k + 0.3 then
			continue
		end
		local w = T + 0.06 + ARMS * k
		local clear = true
		for _, b in pieces do
			if b.pane == i and string.sub(b.n, 1, 4) ~= "Room" and b.y + b.h / 2 > p.v0 + 0.05 then
				local at = if p.axis == "X" then hx - p.sign * b.x else hz - p.sign * b.z
				if at - (if p.axis == "X" then b.w else b.d) / 2 < w + ARMS * k * 0.8 then
					clear = false
				end
			end
		end
		if clear then
			local mid = (r[1] + r[2]) / 2
			local far = math.max(0, (r[2] - r[1]) / 2 - ARMS * k - 0.12)
			if far * 2 < HALF then
				far = 0
			end
			table.insert(out, { axis = p.axis, sign = p.sign, u0 = mid - far, u1 = mid + far, w = w, floor = math.min(r[3] + SKIN, math.min(r[4] - SKIN - 0.04, p.v1 + 0.15) - k * TALL), k = k, pane = i })
		end
	end
	return out
end

return WindowRooms
