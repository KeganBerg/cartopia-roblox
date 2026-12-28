--!strict
-- What players' home storeys look like (shared/HomeTowers lays them out): pieces in shared/Floors'
-- floor frame and Interiors' piece shape (n, s, u = a, y, v = b, w, h, d, ry, rz, c, m, solid, t,
-- text, light), drawn by client/HomeView.
--
--   shell(st, colour)   the storey seen from outside: its slab, the glass of every flat with its
--                       mullions, the balconies past the glass, the solid ends of the rows (and on
--                       the penthouse storey glass all round and its terrace).
--   inside(st)          the storey's common parts: the lift hall, the corridors, every flat's door
--                       wall with its door ("FlatDoor", .slot), number plate ("FlatPlate", .slot)
--                       and party walls.
--   flat(st, flat, lit) one flat's room: its floor, bathroom, bedroom wall, ceiling lights (lit:
--                       someone's home, so its lights are on), or a bare dim room when it's empty.
--
-- The tower's own sides past the rows' ends are client/HomeView's (one dressed panel a face).

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local HomeTowers = shared("HomeTowers")
local HomeFurniture = shared("HomeFurniture")
local Homes = shared("Homes")
local Interiors = shared("Interiors")
local M = Interiors.make

local HomeRooms = {}

type Piece = { [string]: any }

local H = HomeTowers.H
local SLAB = 2 -- slab under each storey (its top the storey's floor)
local HALF_PI = math.pi / 2
local corridorArt: (r: any, u: number, v: number, out: number, seed: number) -> ()
local hallDress: (r: any, st: any, hall: number, outer: number) -> ()
local turn = HomeTowers.turn

-- A kit drawing in a sub-frame of the floor frame: origin (oa, ob), turned th; x across, z in.
local Kit = {}
Kit.__index = Kit

local function kit(out: { Piece }, oa: number, ob: number, th: number, seed: number): any
	return setmetatable({ out = out, oa = oa, ob = ob, th = th, seed = seed, H = H }, Kit)
end

local function put(self: any, p: Piece): Piece
	local a, b = turn(p.u, p.v, self.th)
	p.u, p.v = self.oa + a, self.ob + b
	p.ry = (p.ry or 0) + self.th
	table.insert(self.out, p)
	return p
end

function Kit.box(self: any, n: string, x: number, y0: number, z: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?): Piece
	return put(self, { n = n, s = "Block", u = x, y = y0 + h / 2, v = z, w = w, h = h, d = d, c = c, m = m, solid = solid == true })
end
-- A box from x0..x1, z0..z1.
function Kit.span(self: any, n: string, x0: number, x1: number, y0: number, z0: number, z1: number, h: number, c: string, m: string?, solid: boolean?): Piece
	return self:box(n, (x0 + x1) / 2, y0, (z0 + z1) / 2, math.abs(x1 - x0), h, math.abs(z1 - z0), c, m, solid)
end
function Kit.pole(self: any, n: string, x: number, y0: number, z: number, height: number, across: number, c: string, m: string?, solid: boolean?): Piece
	return put(self, { n = n, s = "Cylinder", u = x, y = y0 + height / 2, v = z, w = height, h = across, d = across, rz = HALF_PI, c = c, m = m, solid = solid == true })
end
function Kit.rod(self: any, n: string, x: number, y: number, z: number, len: number, across: number, c: string, m: string?): Piece
	return put(self, { n = n, s = "Cylinder", u = x, y = y, v = z, w = len, h = across, d = across, c = c, m = m })
end
function Kit.ball(self: any, n: string, x: number, y: number, z: number, size: number, c: string, m: string?): Piece
	return put(self, { n = n, s = "Ball", u = x, y = y, v = z, w = size, h = size, d = size, c = c, m = m })
end
function Kit.r(self: any, k: number): number
	return M.hash(self.seed, k)
end
HomeRooms.kit = kit

-- The row frame of a storey (u along the rows, v across, glass at v = ±T / 2).
local function rows(out: { Piece }, st: any): any
	return kit(out, 0, 0, st.turn, st.f.seed)
end

-- A flat's own frame (x across its glass, z in from it).
local function flatKit(out: { Piece }, flat: any, seed: number): any
	return kit(out, flat.oa, flat.ob, flat.yaw, seed)
end
HomeRooms.flatKit = flatKit

local GLASS = "#a9cfe2"
local FRAME = "#37474f"
local WALL = "#f3eee6"
local TRIM = "#d7ccc8"
local TILE = "#eceff1"
HomeRooms.TERRACE = 9 -- the penthouse terrace's depth past its glass

-- ---- Outside ------------------------------------------------------------------------------------

-- A run of glass across x0..x1 at the glass line (z = 0 of a flat frame), with mullions and a sill,
-- leaving the balcony door's gap (and its door slid aside).
local function glazing(k: any, x0: number, x1: number, slide: { number }?, lite: boolean?)
	if lite then
		-- (Far off: one pane with its frame, the door's frame as two mullions.)
		k:box("Glass", (x0 + x1) / 2, 0.1, 0.2, x1 - x0 - 0.04, H - 0.3, 0.3, GLASS, "Glass", true).t = 0.55
		if slide then
			k:box("DoorFrame", slide[1], 0, 0.2, 0.4, H, 0.6, FRAME, "Metal")
			k:box("DoorFrame", slide[2], 0, 0.2, 0.4, H, 0.6, FRAME, "Metal")
		end
		k:box("Sill", (x0 + x1) / 2, 0, 0.45, x1 - x0, 0.3, 0.6, FRAME, "Metal")
		return
	end
	local function pane(a: number, b: number)
		if b - a < 0.2 then
			return
		end
		k:box("Glass", (a + b) / 2, 0.1, 0.2, b - a - 0.04, H - 0.3, 0.3, GLASS, "Glass", true).t = 0.55
		-- Mullions about every 7 studs.
		local n = math.max(1, math.floor((b - a) / 7 + 0.5))
		for i = 1, n - 1 do
			k:box("Mullion", a + i * (b - a) / n, 0, 0.2, 0.35, H, 0.55, FRAME, "Metal")
		end
	end
	if slide then
		pane(x0, slide[1])
		pane(slide[2], x1)
		-- The door frame, and the glass door slid aside inside the next pane.
		k:box("DoorFrame", slide[1], 0, 0.2, 0.4, H, 0.6, FRAME, "Metal")
		k:box("DoorFrame", slide[2], 0, 0.2, 0.4, H, 0.6, FRAME, "Metal")
		k:box("DoorHead", (slide[1] + slide[2]) / 2, 8.6, 0.2, slide[2] - slide[1], 0.4, 0.6, FRAME, "Metal")
		k:box("Transom", (slide[1] + slide[2]) / 2, 9, 0.2, slide[2] - slide[1] - 0.04, H - 9.2, 0.3, GLASS, "Glass", true).t = 0.55
		local dw = slide[2] - slide[1]
		k:box("SlideDoor", slide[2] + dw / 2 - 0.2, 0, 0.75, dw, 8.6, 0.2, GLASS, "Glass").t = 0.5
		k:box("SlideRail", slide[2] + dw / 2 - 0.2, 8.5, 0.75, dw + 0.2, 0.15, 0.3, FRAME, "Metal")
	else
		pane(x0, x1)
	end
	-- A sill and a head rail along the whole run.
	k:box("Sill", (x0 + x1) / 2, 0, 0.45, x1 - x0, 0.3, 0.6, FRAME, "Metal")
	k:box("Head", (x0 + x1) / 2, H - 0.42, 0.45, x1 - x0 + 0.04, 0.4, 0.6, FRAME, "Metal") -- (its top a hair under the ceiling and walls')
end

-- A balcony out past the glass: x0..x1, dep deep, glass balustrade on its three open sides.
local function balcony(k: any, x0: number, x1: number, dep: number, colour: string, k0: number, lite: boolean?)
	local w = x1 - x0
	local cx = (x0 + x1) / 2
	if lite then
		k:box("Balcony", cx, -1.2, -dep / 2, w, 1.2, dep, colour, "Concrete", true)
		k:box("Balustrade", cx, 0, -dep / 2 + 0.1, w, 3.4, dep - 0.2, "#cfe6f2", "Glass").t = 0.75
		k:box("HandRail", cx, 3.4, -dep + 0.25, w, 0.25, 0.35, "#b0bec5", "Metal")
		return
	end
	k:box("Balcony", cx, -1.2, -dep / 2, w, 1.2, dep, colour, "Concrete", true)
	k:box("BalconyDeck", cx, 0, -dep / 2, w - 0.4, 0.05, dep - 0.2, "#a1887f", "WoodPlanks", true)
	k:box("BalconyEdge", cx, -1.3, -dep + 0.13, w + 0.1, 0.3, 0.3, FRAME, "Metal")
	-- Glass panes in a frame, a hand rail on top (solid: nobody steps off).
	k:box("Balustrade", cx, 0, -dep + 0.25, w - 0.4, 3.4, 0.15, "#cfe6f2", "Glass", true).t = 0.6
	k:box("HandRail", cx, 3.4, -dep + 0.25, w, 0.25, 0.35, "#b0bec5", "Metal")
	for _, e in { -1, 1 } do
		local x = if e < 0 then x0 + 0.2 else x1 - 0.2
		k:box("Balustrade", x, 0, -dep / 2, 0.15, 3.4, dep - 0.4, "#cfe6f2", "Glass", true).t = 0.6
		k:box("HandRail", x, 3.4, -dep / 2, 0.35, 0.25, dep, "#b0bec5", "Metal")
		k:box("RailPost", x, 0, -dep + 0.25, 0.3, 3.6, 0.3, "#90a4ae", "Metal")
	end
	-- (Under the next storey's balcony: a little light by the door.)
	local lamp = k:box("BalconyLamp", x1 - 1.2, 7.6, -0.25, 0.8, 0.5, 0.3, "#fff3e0", "Neon")
	lamp.lamp = true
	if dep >= 5 then
		-- A planter in the far corner.
		k:box("Planter", x0 + 1.4, 0, -dep + 1.4, 2, 1.4, 2, "#8d6e63", "Wood", true)
		k:ball("Shrub", x0 + 1.4, 2.1, -dep + 1.4, 2.1, if (k0 % 2) == 0 then "#4f8a33" else "#6b9b37", "SmoothPlastic")
	end
end

-- The storey from outside, colour the tower's.
-- lite: a storey far from the camera, with fewer, plainer pieces (the same outline).
function HomeRooms.shell(st: any, colour: string, lite: boolean?): { Piece }
	local out: { Piece } = {}
	local f = st.f
	local L, T = st.L, st.T
	local r = rows(out, st)
	-- The slab under the storey: the band between this storey's glass and the one below's.
	r:box("Slab", 0, -SLAB, 0, L, SLAB, T, colour, "Concrete", true)
	if Homes.TOP[st.tier] then
		-- Glass right round, with a deep terrace on the +v side.
		for _, side in { 1, -1 } do
			local k = kit(out, 0, 0, st.turn + (if side == 1 then math.pi else 0), f.seed + side)
			-- (In this frame the glass is at z = -T / 2: move the origin there.)
			local oa, ob = turn(0, side * T / 2, st.turn)
			k.oa, k.ob = oa, ob
			glazing(k, -L / 2 + 0.5, L / 2 - 0.5, if side == 1 then { -4, 4 } else nil, lite)
			if side == 1 then
				local tw = math.min(L - 8, 64)
				balcony(k, -tw / 2, tw / 2, HomeRooms.TERRACE, colour, f.seed, lite)
			end
		end
		for _, side in { 1, -1 } do
			local th = st.turn + (if side == 1 then -HALF_PI else HALF_PI)
			local oa, ob = turn(side * L / 2, 0, st.turn)
			local k = kit(out, oa, ob, th, f.seed + 7)
			glazing(k, -T / 2 + 0.5, T / 2 - 0.5, nil, lite)
		end
		-- The corners: solid piers.
		for _, cu in { -1, 1 } do
			for _, cv in { -1, 1 } do
				r:box("Corner", cu * (L / 2 - 0.5), 0, cv * (T / 2 - 0.5), 1, H, 1, colour, "Concrete")
			end
		end
		return out
	end
	local shape = HomeTowers.SHAPES[st.tier]
	for _, flat in st.flats do
		local k = flatKit(out, flat, f.seed)
		glazing(k, -flat.w / 2, flat.w / 2, shape.slide, lite)
		balcony(k, shape.balcony[1], shape.balcony[2], shape.balcony[3], colour, #out, lite)
		-- The party wall's end at the glass, in the tower's colour.
		k:box("Pier", flat.w / 2 + 0.5, 0, 0.3, 1, H, 0.6, colour, "Concrete")
	end
	-- Each row's solid ends, to the tower's sides (client/HomeView's panels cover the sides).
	for _, side in { 1, -1 } do
		local v0, v1 = side * T / 2, side * (T / 2 - shape.d - 1 - HomeTowers.corridor(T, shape.d) - 1)
		for _, e in { -1, 1 } do
			local u0, u1 = e * st.span, e * (L / 2 - 1)
			if math.abs(u1 - u0) > 0.05 then
				r:span("RowEnd", u0, u1, 0, v0, v1, H, colour, "Concrete", true)
			end
		end
	end
	return out
end

-- ---- The storey's common parts ------------------------------------------------------------------

local CARPET = { "#5d4037", "#37474f", "#4e342e", "#263238", "#3e2723" }

local function shadeOf(hex: string, f: number): string
	local function c(i: number): string
		local v = tonumber(string.sub(hex, i, i + 1), 16) :: number
		return string.format("%02x", math.clamp(math.floor(v * f + 0.5), 0, 255))
	end
	return "#" .. c(2) .. c(4) .. c(6)
end

-- Paint, trims, curtains, art and the kitchenette in a lived-in flat (its frame: x across the
-- glass, z in from it, walls at x = ±w / 2 and z = d).
local PAINTS = { "#ece4d6", "#dfe6df", "#e4dde6", "#efe2cf", "#dce4ec", "#e9dcd6" }
local FEATURES = { "#7d8f7a", "#5f7489", "#a0796a", "#b89a5e", "#56636e", "#8a6f86" }
local CURTAINS = { "#d9cbb4", "#9fb3c8", "#b7a2a0", "#c8c2a6", "#8e9aa5" }
local CABINETS = { "#f4f1ec", "#5c6b73", "#c8a27a", "#2f3b45" }
-- The over-shop flats' own looks (shared/HomeTowers.SHAPES .style, shared/HomeStreet).
local STYLES: { [string]: { paints: { string }, features: { string }, floor: { string }, cabinets: { string } } } = {
	cafe = { paints = { "#f1e3cf", "#ece0cb", "#efe6d8" }, features = { "#8a9a5b", "#c06c4c", "#6f8f8a" }, floor = { "#c49a6c", "WoodPlanks" }, cabinets = { "#8a9a5b", "#f4f1ec", "#6f8f8a" } },
	market = { paints = { "#e9e4dc", "#dcd6cc" }, features = { "#9c5a43" }, floor = { "#8f9497", "Concrete" }, cabinets = { "#2f3b45", "#5c6b73" } },
	neon = { paints = { "#2b2d42", "#262a3f", "#2d2438" }, features = { "#3d2a5c", "#1d3b4f", "#4a1f3d" }, floor = { "#3e3a45", "WoodPlanks" }, cabinets = { "#1c1f26", "#2f3b45" } },
	duplex = { paints = { "#f4efe8", "#efe8f0", "#eef0ea" }, features = { "#c9a3a0", "#b8c4b0", "#a9b8c9" }, floor = { "#e6dfd3", "Marble" }, cabinets = { "#f4f1ec", "#2f3b45" } },
	townhouse = { paints = { "#e9dfcc", "#e3d9c4" }, features = { "#4e5d4a", "#5c3d34", "#3f4f5f" }, floor = { "#7a5232", "WoodPlanks" }, cabinets = { "#4e5d4a", "#5c3d34" } },
}
HomeRooms.STYLES = STYLES
local ART = { { "#e76f51", "#f4a261", "#2a9d8f" }, { "#264653", "#e9c46a", "#f4f1de" }, { "#8ecae6", "#219ebc", "#ffb703" }, { "#d4a5a5", "#9a8c98", "#4a4e69" } }

-- A run of wall from a to b (along x on the back wall, along z on a side wall).
local function wallRun(k: any, side: string, a: number, b: number, w: number, d: number, paint: string, finish: string?)
	if b - a < 0.4 then
		return
	end
	local function piece(n: string, y0: number, h: number, proud: number, c: string, m: string?)
		local mid, len = (a + b) / 2, b - a
		if side == "back" then
			k:box(n, mid, y0, d - proud / 2, len, h, proud, c, m)
		elseif side == "right" then
			k:box(n, w / 2 - proud / 2, y0, mid, proud, h, len, c, m)
		elseif side == "left" then
			k:box(n, -w / 2 + proud / 2, y0, mid, proud, h, len, c, m)
		else
			-- A face of an inner wall at x = side's number, facing -x ("<x") or +x (">x").
			local face = tonumber(string.sub(side, 2)) :: number
			local dir = if string.sub(side, 1, 1) == "<" then -1 else 1
			k:box(n, face + dir * proud / 2, y0, mid, proud, h, len, c, m)
		end
	end
	piece("WallPaint", 0.65, H - 1.3, if finish then 0.12 else 0.04, paint, finish)
	piece("Skirting", 0.1, 0.6, 0.18, "#fafafa", "Wood")
	piece("Cornice", H - 0.65, 0.35, 0.22, "#fafafa")
	piece("CorniceLip", H - 0.75, 0.1, 0.3, "#f0ebe3")
end

local function frame(k: any, side: string, at: number, y: number, size: number, colours: { string })
	-- A picture: a dark frame, a white mount, three colour fields.
	local function put(n: string, along: number, up: number, wide: number, tall: number, proud: number, c: string)
		local y0 = y + up - tall / 2
		if side == "back" then
			k:box(n, at + along, y0, k.backZ - proud / 2, wide, tall, proud, c)
		elseif side == "right" then
			k:box(n, k.sideX - proud / 2, y0, at + along, proud, tall, wide, c)
		else
			k:box(n, -k.sideX + proud / 2, y0, at + along, proud, tall, wide, c)
		end
	end
	put("ArtFrame", 0, 0, size, size * 0.72, 0.2, "#263238")
	put("ArtMount", 0, 0, size - 0.4, size * 0.72 - 0.4, 0.24, "#f5f5f5")
	local fw = (size - 1) / 3
	for i, c in colours do
		put("ArtPaint", -(size - 1) / 2 + (i - 0.5) * fw, (i % 2) * 0.25 - 0.12, fw - 0.1, size * 0.72 - 1.2 - (i % 2) * 0.4, 0.27, c)
	end
end

local function kitchenette(k: any, x0: number, x1: number, d: number, cab: string, fridge: boolean)
	local top = "#3b4248"
	local steel = "#cfd8dc"
	local z = d - 1.25
	local cx1 = if fridge then x1 - 2.6 else x1
	-- Base cupboards, doors and handles, the worktop, the tiles, the wall cupboards.
	k:span("Cupboards", x0, cx1, 0.1, d - 2.4, d, 2.85, cab, "SmoothPlastic", true)
	k:span("Kick", x0 + 0.05, cx1 - 0.05, 0.1, d - 2.46, d - 2.4, 0.35, "#263238")
	local doors = math.max(1, math.floor((cx1 - x0) / 1.6))
	local dw = (cx1 - x0) / doors
	for i = 1, doors do
		local x = x0 + (i - 0.5) * dw
		k:box("CupboardDoor", x, 0.5, d - 2.44, dw - 0.12, 2.3, 0.08, shadeOf(cab, 0.94))
		k:box("Handle", x + (if i % 2 == 0 then -1 else 1) * (dw / 2 - 0.35), 1.9, d - 2.52, 0.1, 0.8, 0.1, steel, "Metal")
	end
	k:span("Worktop", x0 - 0.05, cx1 + 0.05, 2.95, d - 2.55, d, 0.25, top, "Marble", true)
	k:span("Splashback", x0, cx1, 3.2, d - 0.06, d, 2.2, "#f2f4f5", "Marble")
	k:span("TileLine", x0, cx1, 4.3, d - 0.08, d - 0.06, 0.05, "#cfd8dc")
	k:span("WallCupboards", x0, cx1, 5.6, d - 1.35, d, 2.6, cab, "SmoothPlastic")
	k:span("UnderLight", x0 + 0.2, cx1 - 0.2, 5.5, d - 1.3, d - 1.1, 0.1, "#fff3e0", "Neon").lamp = true
	for i = 1, doors do
		local x = x0 + (i - 0.5) * dw
		k:box("WallDoor", x, 5.75, d - 1.39, dw - 0.12, 2.3, 0.08, shadeOf(cab, 0.94))
	end
	-- The sink and tap at one end, the hob at the other.
	local sx = x0 + 1.1
	k:box("Sink", sx, 3.15, z - 0.2, 1.5, 0.08, 1.2, steel, "Metal")
	k:box("SinkBowl", sx, 3.1, z - 0.2, 1.2, 0.12, 0.9, "#90a4ae", "Metal")
	k:pole("Tap", sx, 3.2, z + 0.65, 0.9, 0.16, steel, "Metal")
	local spout = k:rod("Spout", sx, 4.05, z + 0.35, 0.7, 0.13, steel, "Metal")
	spout.ry = (spout.ry or 0) + math.pi / 2
	local hx = cx1 - 1.1
	if hx - sx > 1.6 then
		k:box("Hob", hx, 3.2, z - 0.1, 1.6, 0.05, 1.5, "#1c1c1c", "Glass")
		for _, o in { { -0.4, -0.4 }, { 0.4, -0.4 }, { -0.4, 0.35 }, { 0.4, 0.35 } } do
			k:pole("Ring", hx + o[1], 3.25, z - 0.1 + o[2], 0.02, 0.55, "#5d4037", "SmoothPlastic")
		end
	end
	-- Lived in: a kettle, a fruit bowl, a chopping board, a stack of plates.
	local wx = (sx + cx1) / 2
	k:pole("Kettle", wx - 0.5, 3.2, z + 0.4, 0.8, 0.6, "#eceff1", "SmoothPlastic")
	k:box("KettleHandle", wx - 0.5, 3.75, z + 0.72, 0.12, 0.35, 0.12, "#37474f")
	k:pole("FruitBowl", wx + 0.6, 3.2, z - 0.3, 0.3, 1.0, "#8d6e63", "Wood")
	for i, c in { "#e53935", "#fdd835", "#7cb342" } do
		k:ball("Fruit", wx + 0.4 + (i - 2) * 0.25, 3.6, z - 0.3 + (i % 2) * 0.15, 0.38, c, "SmoothPlastic")
	end
	k:box("ChopBoard", sx + 1.3, 3.2, z - 0.55, 1.1, 0.08, 0.7, "#c8a27a", "Wood")
	for i = 0, 2 do
		k:pole("Plate", sx + 1.3, 3.28 + i * 0.07, z + 0.55, 0.06, 0.75, "#fafafa", "SmoothPlastic")
	end
	if fridge then
		local fx = x1 - 1.3
		k:box("Fridge", fx, 0.1, d - 1.25, 2.5, 7.3, 2.4, steel, "SmoothPlastic", true)
		k:box("FridgeLine", fx, 4.9, d - 2.47, 2.4, 0.06, 0.05, "#90a4ae")
		k:box("FridgeHandle", fx - 0.95, 2.8, d - 2.6, 0.12, 1.6, 0.15, "#90a4ae", "Metal")
		k:box("FridgeHandle", fx - 0.95, 5.4, d - 2.6, 0.12, 1.2, 0.15, "#90a4ae", "Metal")
	end
end

local function dress(k: any, shape: any, w: number, d: number)
	local look = shape.style and STYLES[shape.style]
	local paints, features = if look then look.paints else PAINTS, if look then look.features else FEATURES
	local paint = paints[1 + math.floor(k:r(21) * #paints)]
	local feature = features[1 + math.floor(k:r(22) * #features)]
	local x0, x1 = shape.door[1] - 0.3, shape.door[2] + 0.3
	local b = shape.bath
	local kit0, kit1 = shape.kitchen[1], shape.kitchen[2]
	-- The back wall: round the door, the bathroom and the kitchenette.
	local cuts = { { x0, x1 }, { kit0, kit1 } }
	if b and b.z1 >= d - 0.01 then
		table.insert(cuts, { -w / 2, b.x1 })
	end
	table.sort(cuts, function(p, q)
		return p[1] < q[1]
	end)
	local at = -w / 2
	for _, c in cuts do
		wallRun(k, "back", at, c[1], w, d, paint)
		at = math.max(at, c[2])
	end
	wallRun(k, "back", at, w / 2, w, d, paint)
	-- The side walls: the feature colour on the right, round the bathroom on the left.
	if shape.brick then
		-- Shop lofts: the old building's bare brick on the feature wall.
		wallRun(k, "right", 0.4, d, w, d, "#9c5a43", "Brick")
	else
		wallRun(k, "right", 0.4, d, w, d, feature)
	end
	wallRun(k, "left", 0.4, if b and b.x0 <= -w / 2 + 0.01 then b.z0 else d, w, d, paint)
	-- Both faces of the bedroom wall, either side of its doorway.
	local pw = shape.part
	if pw then
		local g = shape.gap
		for _, side in { `<{pw.x0}`, `>{pw.x1}` } do
			local c = if string.sub(side, 1, 1) == "<" then feature else paint
			wallRun(k, side, 0.4, g[1], w, d, c)
			wallRun(k, side, g[2], d, w, d, c)
		end
	end
	-- Curtains at both ends of the glass, on a rod.
	local cc = CURTAINS[1 + math.floor(k:r(23) * #CURTAINS)]
	k:box("CurtainRod", 0, H - 1.0, 0.75, w - 0.4, 0.14, 0.14, "#3e2723", "Metal")
	for _, e in { -1, 1 } do
		k:box("RodBracket", e * (w / 2 - 0.35), H - 1.05, 0.55, 0.15, 0.3, 0.5, "#3e2723", "Metal")
		for j = 0, 3 do
			local x = e * (w / 2 - 0.5 - j * 0.6)
			k:box("Curtain", x, 0.25, 0.75 + (j % 2) * 0.12, 0.62, H - 1.3, 0.12, shadeOf(cc, if j % 2 == 0 then 1 else 0.9))
		end
	end
	-- Pictures: one on the feature wall, one on the left wall.
	k.backZ = d
	k.sideX = w / 2
	-- (Hung over the tallest furniture: a bunk bed is 8.6.)
	frame(k, "right", d * 0.45, 9.95, 3.6, ART[1 + math.floor(k:r(24) * #ART)])
	frame(k, "left", math.min(d * 0.35, (if b then b.z0 else d) - 3), 9.85, 3.0, ART[1 + math.floor(k:r(25) * #ART)])
	-- The kitchenette along the back wall.
	local cabs = if look then look.cabinets else CABINETS
	local cab = cabs[1 + math.floor(k:r(26) * #cabs)]
	kitchenette(k, kit0, kit1, d, cab, kit1 - kit0 >= 6)
	-- An island with two stools in front of it (City Apartments).
	local isl = shape.island
	if isl then
		k:span("Island", isl[1] + 0.2, isl[2] - 0.2, 0.1, isl[3] + 0.8, isl[4] - 0.2, 2.85, cab, "SmoothPlastic", true)
		k:span("IslandTop", isl[1], isl[2], 2.95, isl[3] + 0.6, isl[4], 0.25, "#3b4248", "Marble", true)
		for _, x in { isl[1] + 1.4, isl[2] - 1.4 } do
			k:pole("StoolBase", x, 0.1, isl[3] - 0.1, 0.15, 1.2, "#263238", "Metal")
			k:pole("StoolStem", x, 0.25, isl[3] - 0.1, 2.3, 0.2, "#90a4ae", "Metal")
			k:pole("StoolSeat", x, 2.55, isl[3] - 0.1, 0.35, 1.4, "#c8a27a", "Wood")
		end
		local fx, fz = (isl[1] + isl[2]) / 2, (isl[3] + isl[4]) / 2 + 0.2
		k:pole("Vase", fx, 3.2, fz, 1.1, 0.42, "#cfe6f2", "Glass").t = 0.35
		for i = 0, 4 do
			local a = i * 1.257
			local sx, sz = fx + math.cos(a) * 0.12, fz + math.sin(a) * 0.12
			k:pole("Stem", sx, 4.3, sz, 0.7, 0.05, "#4f7a3a", "SmoothPlastic")
			k:ball("Bloom", sx, 5.0, sz, 0.28, if i % 2 == 0 then "#f48fb1" else "#fff59d", "SmoothPlastic")
		end
		k:ball("Bloom", fx, 5.2, fz, 0.3, "#ef5350", "SmoothPlastic")
		k:pole("Stem", fx, 4.3, fz, 0.9, 0.05, "#4f7a3a", "SmoothPlastic")
	end
	-- A built-in wardrobe wall (City Apartments' bedroom).
	local wr = shape.wardrobe
	if wr then
		k:span("WardrobeWall", wr[1], wr[2], 0.1, d - 2.2, d, 8.4, "#eae4da", "Wood", true)
		local n = math.max(2, math.floor((wr[2] - wr[1]) / 2))
		local ww = (wr[2] - wr[1]) / n
		for i = 1, n do
			local x = wr[1] + (i - 0.5) * ww
			k:box("WardrobeDoor", x, 0.4, d - 2.24, ww - 0.12, 7.8, 0.08, "#f5f0e8", "Wood")
			k:box("WardrobePull", x + (if i % 2 == 0 then -1 else 1) * (ww / 2 - 0.3), 3.2, d - 2.32, 0.1, 1.6, 0.1, "#c9a227", "Metal")
		end
	end
end

-- A staged piece of furniture (shared/HomeFurniture) at (u, v) in the storey's row frame, turned
-- rr from facing -v.
local function stage(out: { Piece }, st: any, id: string, u: number, v: number, rr: number, colour: string?)
	local it = nil
	for _, e in (shared("Homes") :: any).ITEMS do
		if e.id == id then
			it = e
			break
		end
	end
	if not it then
		return
	end
	local oa, ob = turn(u, v, st.turn)
	local k = kit(out, oa, ob, st.turn + rr, st.f.seed)
	HomeFurniture.draw(k, it, colour)
end


-- ---- The big floors' extra rooms (HomeTowers.penthouse P.extra): { kind, u0, u1, v0, v1 } in the
-- row frame. Walled ones (guest bedroom, cinema, library) open by a doorway at the end nearest the
-- middle of the floor; the rest are open-plan zones on their own rug or floor.
local ART2 = { "#c75b39", "#2f6f8f", "#e0b04a", "#5b8c5a", "#8e5a9b" }
local extraRooms: (out: { Piece }, st: any, r: any, P: any) -> ()
local BOOKS = { "#8d2f2f", "#2f5d8d", "#c9a227", "#3e7d4f", "#6d4c41", "#455a64", "#b0643a" }
local function pendant(r: any, u: number, v: number, shade: string)
	r:pole("PendantCord", u, H - 2.1, v, 1.8, 0.08, "#212121")
	r:pole("PendantShade", u, H - 2.9, v, 0.8, 1.6, shade, "Metal")
	r:ball("PendantBulb", u, H - 3.0, v, 0.6, "#fff3e0", "Neon").lamp = true
end
local function rugAt(r: any, n: string, u0: number, u1: number, v0: number, v1: number, base: string, border: string)
	r:span(n, u0, u1, 0.1, v0, v1, 0.06, base, "SmoothPlastic")
	r:span(n .. "Border", u0 + 0.8, u1 - 0.8, 0.16, v0 + 0.8, v1 - 0.8, 0.02, border, "SmoothPlastic")
	r:span(n .. "Inner", u0 + 1.2, u1 - 1.2, 0.17, v0 + 1.2, v1 - 1.2, 0.02, base, "SmoothPlastic")
end
-- A row of books on a shelf from u0 to u1 at height y, against v = fv (books stand out to +s).
local function bookRow(r: any, u0: number, u1: number, y: number, fv: number, s: number, k: number)
	local u = u0
	local i = 0
	while u < u1 - 0.4 do
		i += 1
		-- (A run of books in one colour and height a part, so a wall of shelves stays cheap.)
		local w = 1.3 + ((k + i) % 3) * 0.45
		local h = 1.1 + ((k * 3 + i) % 4) * 0.15
		r:span("Book", u, u + w - 0.12, y, math.min(fv - s * 0.06, fv + s * 0.74), math.max(fv - s * 0.06, fv + s * 0.74), h, BOOKS[1 + (k + i) % #BOOKS], "SmoothPlastic")
		u += w
	end
end
local function art(r: any, u: number, y: number, fv: number, s: number, c1: string, c2: string)
	local a, b = math.min(fv, fv + s * 0.2), math.max(fv, fv + s * 0.2)
	r:span("ArtFrame", u - 2.4, u + 2.4, y, a, b, 3.4, "#2b2f33", "Wood")
	local a2, b2 = math.min(fv + s * 0.2, fv + s * 0.26), math.max(fv + s * 0.2, fv + s * 0.26)
	r:span("ArtPaint", u - 2, u + 2, y + 0.4, a2, b2, 2.6, c1, "SmoothPlastic")
	local a3, b3 = math.min(fv + s * 0.26, fv + s * 0.3), math.max(fv + s * 0.26, fv + s * 0.3)
	r:span("ArtPaint", u - 1.6, u + 0.4, y + 0.8, a3, b3, 1.2, c2, "SmoothPlastic")
end

extraRooms = function(out: { Piece }, st: any, r: any, P: any)
	local L2 = st.L / 2
	local seed = st.f.seed
	for i, x in P.extra do
		local kind, u0, u1, v0, v1 = x[1], x[2], x[3], x[4], x[5]
		local uc, vc = (u0 + u1) / 2, (v0 + v1) / 2
		local W, D = u1 - u0, v1 - v0
		-- The end nearest the floor's middle, and which way it lies (+1: u1 is the inner end).
		local inner = if math.abs(u0) < math.abs(u1) then u0 else u1
		local io = if inner == u1 then 1 else -1
		local walled = kind == "guest" or kind == "cinema" or kind == "library" or kind == "bath"
		local wallC = if kind == "cinema" then "#2a2a33" elseif kind == "bath" then "#e8eef0" else "#ece4d6"
		if walled then
			-- Front wall (+v) with a doorway near the inner end, side walls where it isn't the glass.
			local dd0, dd1 = if io > 0 then u1 - 9 else u0 + 4, if io > 0 then u1 - 4 else u0 + 9
			r:span(kind .. "Wall", u0, dd0, 0, v1, v1 + 1, H, wallC, nil, true)
			r:span(kind .. "Wall", dd1, u1, 0, v1, v1 + 1, H, wallC, nil, true)
			r:span(kind .. "Wall", dd0, dd1, 8.6, v1, v1 + 1, H - 8.6, wallC, nil, true)
			r:span("DoorFrame", dd0 - 0.3, dd0, 0, v1 - 0.1, v1 + 1.1, 8.9, "#5d4037", "Wood")
			r:span("DoorFrame", dd1, dd1 + 0.3, 0, v1 - 0.1, v1 + 1.1, 8.9, "#5d4037", "Wood")
			local T2 = st.T / 2
			local vb = if v0 > -T2 + 2 then v0 - 1 else v0
			for _, eu in { u0, u1 } do
				if math.abs(eu) < L2 - 2 then
					local a = if eu == u0 then eu - 1 else eu
					r:span(kind .. "Wall", a, a + 1, 0, vb, v1 + 1, H, wallC, nil, true)
				end
			end
			if v0 > -T2 + 2 then
				-- (Out in the floor: a back wall too.)
				r:span(kind .. "Wall", u0 - 1, u1 + 1, 0, v0 - 1, v0, H, wallC, nil, true)
			end
			r:span("Skirting", u0, u1, 0.1, v1 - 0.18, v1, 0.6, "#fafafa", "Wood")
			r:span("Cornice", u0, u1, H - 0.65, v1 - 0.25, v1, 0.35, "#fafafa")
			-- (Its outside face, on the living side: art either side of the door.)
			for _, au in { (u0 + dd0) / 2, (dd1 + u1) / 2 } do
				if math.abs(au - (dd0 + dd1) / 2) > 7 then
					art(r, au, 4.2, v1 + 1, 1, ART2[1 + (seed + i) % #ART2], ART2[1 + (seed + i + 2) % #ART2])
				end
			end
		end
		if not walled then
			-- An open zone is set off from the rest of the floor by a long planter of shrubs along
			-- its inner side, a gap left in the middle to walk through.
			local pu = inner + io * 1.2
			local half = (D - 8) / 2
			for _, e in { -1, 1 } do
				local a, b = if e < 0 then vc - half else vc + 2.5, if e < 0 then vc - 2.5 else vc + half
				if b - a >= 4 then
					r:span("Planter", pu - 0.9, pu + 0.9, 0.1, a, b, 2, "#d7ccc8", "Concrete", true)
					r:span("PlanterSoil", pu - 0.7, pu + 0.7, 2.1, a + 0.2, b - 0.2, 0.1, "#4e342e", "SmoothPlastic")
					local n = math.floor((b - a) / 2.6)
					for k = 1, n do
						local v = a + (k - 0.5) * (b - a) / n
						r:ball("Shrub", pu, 2.9, v, 1.9 + (k % 2) * 0.4, if k % 3 == 0 then "#5b8c5a" else "#4f7a45", "SmoothPlastic")
					end
				end
			end
		end
		if kind == "guest" then
			r:span("GuestCarpet", u0, u1, 0.1, v0, v1, 0.06, "#d8cbb8", "SmoothPlastic")
			local bu = if io > 0 then uc - 4 else uc + 4
			r:span("FeaturePanel", bu - 7, bu + 7, 0.7, v1 - 0.14, v1, 9, "#6f7f6a", "Wood")
			stage(out, st, "king-bed", bu, v1 - 5.2, math.pi, "#e8eaf6")
			stage(out, st, "nightstand", bu - 6.6, v1 - 1.8, math.pi)
			stage(out, st, "nightstand", bu + 6.6, v1 - 1.8, math.pi)
			for _, e in { -1, 1 } do
				r:pole("Sconce", bu + e * 6.6, 6, v1 - 0.4, 0.9, 0.6, "#fff3e0", "Neon").lamp = true
			end
			stage(out, st, "rug", bu, v1 - 13, 0, "#a1887f")
			stage(out, st, "wardrobe", bu - io * 2, v0 + 2, 0)
			stage(out, st, "wardrobe", bu - io * 8, v0 + 2, 0)
			stage(out, st, "armchair", u0 + 4, vc, math.pi / 2 * io, "#b0bec5")
			stage(out, st, "side-table", u0 + 4, vc + 4, 0)
			stage(out, st, "floor-lamp", u1 - 3, v0 + 4, 0, "#c9a227")
			stage(out, st, "plant", u1 - 3, v1 - 3, 0)
			stage(out, st, "desk", uc, v0 + 9, math.pi)
		elseif kind == "cinema" then
			r:span("CinemaCarpet", u0, u1, 0.1, v0, v1, 0.06, "#3b1f2b", "SmoothPlastic")
			r:span("ScreenWall", u0, u1, 0, v0 + 0.6, v0 + 1.6, H, "#1a1a1f", nil, true)
			local sw = math.min(W - 8, 22)
			r:span("CinemaScreen", uc - sw / 2, uc + sw / 2, 2.4, v0 + 1.6, v0 + 1.75, sw * 0.42, "#f5f5f5", "SmoothPlastic")
			r:span("ScreenGlow", uc - sw / 2 + 0.3, uc + sw / 2 - 0.3, 2.7, v0 + 1.75, v0 + 1.8, sw * 0.42 - 0.6, "#5b7fa8", "Neon").lamp = true
			r:span("Curtain", uc - sw / 2 - 2.4, uc - sw / 2, 0.1, v0 + 1.6, v0 + 2.4, H - 0.6, "#8e1b2c", "SmoothPlastic")
			r:span("Curtain", uc + sw / 2, uc + sw / 2 + 2.4, 0.1, v0 + 1.6, v0 + 2.4, H - 0.6, "#8e1b2c", "SmoothPlastic")
			local n = math.max(1, math.floor((W - 6) / 10))
			local row = 0
			local v = v0 + 13
			while v <= v1 - 4 and row < 3 do
				for j = 1, n do
					stage(out, st, "sofa", uc + (j - (n + 1) / 2) * 10, v, 0, "#7b1f2f")
				end
				-- Aisle lights along each row.
				r:span("AisleLight", u0 + 1, u1 - 1, 0.12, v + 2.4, v + 2.55, 0.05, "#ffb74d", "Neon").lamp = true
				row += 1
				v += 7
			end
			-- Stars in the ceiling, sconces and acoustic panels on the side walls.
			for k = 1, 24 do
				local su = u0 + 1 + M.hash(seed + i, k) * (W - 2)
				local sv = v0 + 2 + M.hash(seed + i, k + 50) * (D - 3)
				r:ball("CeilingStar", su, H - 0.35, sv, 0.25, "#fffde7", "Neon")
			end
			for _, eu in { u0 + 0.6, u1 - 0.6 } do
				for k = 1, 3 do
					local pv = v0 + k * D / 4
					r:span("AcousticPanel", eu - 0.25, eu + 0.25, 3, pv - 2, pv + 2, 5, "#4a2c3a", "SmoothPlastic")
					r:pole("Sconce", eu, 8.6, pv, 0.8, 0.55, "#ffcc80", "Neon").lamp = true
				end
			end
			-- A popcorn cart by the door.
			local pu = inner - io * 3
			r:span("PopcornCart", pu - 1.2, pu + 1.2, 0.1, v1 - 4, v1 - 1.8, 3.2, "#c62828", "SmoothPlastic", true)
			r:span("PopcornGlass", pu - 1.1, pu + 1.1, 3.3, v1 - 3.9, v1 - 1.9, 2, "#fff8e1", "Glass").t = 0.35
			r:span("Popcorn", pu - 1, pu + 1, 3.35, v1 - 3.8, v1 - 2, 0.9, "#ffe082", "SmoothPlastic")
			r:span("PopcornRoof", pu - 1.3, pu + 1.3, 5.3, v1 - 4.1, v1 - 1.7, 0.3, "#c62828", "SmoothPlastic")
		elseif kind == "library" then
			r:span("LibraryFloor", u0, u1, 0.1, v0, v1, 0.06, "#7a5236", "WoodPlanks")
			-- Floor-to-ceiling shelves along the glass side, books on every shelf, a rolling ladder.
			r:span("LibraryShelves", u0 + 1, u1 - 1, 0.1, v0 + 0.8, v0 + 2.4, H - 1, "#4e342e", "Wood", true)
			for j = 0, 4 do
				local y = 0.6 + j * 2.1
				r:span("Shelf", u0 + 1, u1 - 1, y, v0 + 2.4, v0 + 2.5, 0.12, "#5d4037", "Wood")
				bookRow(r, u0 + 1.4, u1 - 1.4, y + 0.12, v0 + 2.4, -1, seed + j * 7)
			end
			r:span("LadderRail", u0 + 1, u1 - 1, H - 1.6, v0 + 2.6, v0 + 2.8, 0.15, "#c9a227", "Metal")
			local lu = uc + 3
			for _, e in { -0.7, 0.7 } do
				r:span("Ladder", lu + e - 0.1, lu + e + 0.1, 0.1, v0 + 2.8, v0 + 4.6, H - 1.7, "#8d6e63", "Wood")
			end
			for k = 1, 7 do
				r:span("LadderRung", lu - 0.7, lu + 0.7, k * 1.3, v0 + 2.9 + k * 0.22, v0 + 3.1 + k * 0.22, 0.12, "#8d6e63", "Wood")
			end
			rugAt(r, "LibraryRug", uc - 9, uc + 9, vc - 4, vc + 8, "#7b2d26", "#d7b98e")
			stage(out, st, "armchair", uc - 4, vc + 2, math.pi * 0.8, "#6d4c41")
			stage(out, st, "armchair", uc + 4, vc + 2, -math.pi * 0.8, "#6d4c41")
			-- (A shallow library's desk chair comes back to the armchairs: no side table then.)
			if v1 - vc >= 13 then
				stage(out, st, "side-table", uc, vc + 4, 0)
			end
			stage(out, st, "floor-lamp", uc - 7, vc + 6, 0, "#c9a227")
			stage(out, st, "desk", uc, v1 - 4, 0)
			stage(out, st, "gaming-chair", uc, v1 - 6.6, 0, "#4e342e")
			stage(out, st, "plant", u0 + 3, v1 - 3, 0)
			pendant(r, uc, vc + 2, "#c9a227")
		elseif kind == "wine" then
			r:span("WineFloor", u0, u1, 0.1, v0, v1, 0.06, "#5b4636", "WoodPlanks")
			-- A wine wall: a dark timber frame, its grid of bottle ends lit warm from behind.
			r:span("WineWall", u0 + 2, u1 - 2, 0.1, v0 + 1.2, v0 + 3, H - 1.2, "#2b1d14", "Wood", true)
			r:span("WineGlow", u0 + 2.5, u1 - 2.5, 0.7, v0 + 3, v0 + 3.05, H - 2.4, "#ffb74d", "Neon").lamp = true
			local cols = { "#3b0d16", "#4a1520", "#2d3b1f", "#5a1a2a" }
			local nu = math.floor((W - 5) / 1.1)
			for j = 0, 4 do
				local y = 1.3 + j * 1.9
				r:span("WineRack", u0 + 2.5, u1 - 2.5, y - 0.15, v0 + 3, v0 + 3.4, 0.12, "#3e2a1e", "Wood")
				for k = 0, nu - 1, 3 do
					r:rod("Bottle", u0 + 3 + k * 1.1 + (j % 2) * 1.6, y + 0.35, v0 + 3.25, 0.5, 0.45, cols[1 + (k + j) % #cols], "Glass").ry = math.pi / 2
				end
			end
			rugAt(r, "WineRug", uc - 10, uc + 10, vc - 3, vc + 9, "#3e2723", "#c9a227")
			stage(out, st, "sofa", uc - 6, vc + 3, math.pi / 2, "#5d3a1a")
			stage(out, st, "sofa", uc + 6, vc + 3, -math.pi / 2, "#5d3a1a")
			stage(out, st, "coffee-table", uc, vc + 3, math.pi / 2)
			stage(out, st, "armchair", uc, vc + 8, math.pi, "#8d6e63")
			stage(out, st, "floor-lamp", uc - 9, vc + 8, 0, "#c9a227")
			stage(out, st, "aquarium", uc, v1 - 2, math.pi)
			stage(out, st, "plant", u1 - 3, v1 - 3, 0)
			pendant(r, uc, vc + 3, "#8d6e63")
		elseif kind == "gym" then
			r:span("GymFloor", u0 + 1, u1 - 1, 0.1, v0 + 1, v1 - 1, 0.08, "#37393d", "SmoothPlastic")
			r:span("GymStripe", u0 + 1, u1 - 1, 0.19, v0 + 1, v0 + 1.3, 0.02, "#ffb300", "SmoothPlastic")
			-- A mirror wall on the outer side, treadmills facing it, a weights rack and bench, a bag.
			local outer = if io > 0 then u0 + 1.5 else u1 - 1.5
			r:span("GymMirror", outer - 0.2, outer + 0.2, 0.4, v0 + 3, v1 - 3, 8, "#d5e3ea", "Glass").t = 0.1
			local n = math.max(1, math.min(3, math.floor((D - 8) / 5)))
			for j = 1, n do
				stage(out, st, "treadmill", outer + io * 6, v0 + 2 + j * 5, -math.pi / 2 * io)
			end
			local ru = uc + io * 4
			-- (An open steel rack: end frames, two sloped shelves, dumbbells in pairs on them.)
			for _, e in { -1, 1 } do
				r:span("RackEnd", ru + e * 4 - 0.15, ru + e * 4 + 0.15, 0.1, v1 - 3.6, v1 - 1.6, 3.2, "#263238", "Metal", true)
			end
			for j = 0, 1 do
				r:span("RackShelf", ru - 4, ru + 4, 0.9 + j * 1.3, v1 - 3.4 + j * 0.6, v1 - 2.2 + j * 0.6, 0.15, "#37474f", "Metal")
				for k = 0, 4 do
					local du = ru - 3.2 + k * 1.6
					local dv = v1 - 2.8 + j * 0.6
					r:rod("Dumbbell", du, 1.35 + j * 1.3, dv, 1.2, 0.2, "#9e9e9e", "Metal")
					r:pole("DumbbellEnd", du - 0.55, 1.225 + j * 1.3, dv, 0.25, 0.6, "#212121", "Metal").rz = 0
					r:pole("DumbbellEnd", du + 0.55, 1.225 + j * 1.3, dv, 0.25, 0.6, "#212121", "Metal").rz = 0
				end
			end
			r:span("Bench", ru - 0.8, ru + 0.8, 1.2, vc - 2, vc + 2, 0.5, "#212121", "SmoothPlastic", true)
			r:span("BenchLeg", ru - 0.3, ru + 0.3, 0.1, vc - 1.5, vc + 1.5, 1.1, "#455a64", "Metal")
			r:pole("BagChain", uc - io * 2, H - 2.5, vc, 2.4, 0.1, "#9e9e9e", "Metal")
			r:pole("PunchBag", uc - io * 2, 3.8, vc, 5.2, 1.6, "#b71c1c", "SmoothPlastic")
			for k = 0, 2 do
				r:span("YogaMat", uc - io * 2 - 3 + k * 2.2, uc - io * 2 - 1.4 + k * 2.2, 0.2, v0 + 3, v0 + 9, 0.08, if k == 1 then "#4db6ac" else "#9575cd", "SmoothPlastic")
			end
			r:span("WaterCooler", inner - io * 2.5 - 0.7, inner - io * 2.5 + 0.7, 0.1, v1 - 2.6, v1 - 1.2, 3.4, "#eceff1", "SmoothPlastic", true)
			r:pole("WaterBottle", inner - io * 2.5, 3.5, v1 - 1.9, 1.6, 1.1, "#81d4fa", "Glass").t = 0.3
			stage(out, st, "plant", inner - io * 2.5, v0 + 3, 0)
		elseif kind == "dining" then
			local dv = vc
			rugAt(r, "DiningRug", uc - 11, uc + 11, dv - 6.5, dv + 6.5, "#d8c3a5", "#6d4c41")
			stage(out, st, "dining-table", uc - 3.5, dv, 0)
			stage(out, st, "dining-table", uc + 3.5, dv, 0)
			for _, du in { -6, -3, 0, 3, 6 } do
				stage(out, st, "dining-chair", uc + du, dv - 3, 0, "#5d4037")
				stage(out, st, "dining-chair", uc + du, dv + 3, math.pi, "#5d4037")
			end
			stage(out, st, "dining-chair", uc - 8.6, dv, math.pi / 2, "#5d4037")
			stage(out, st, "dining-chair", uc + 8.6, dv, -math.pi / 2, "#5d4037")
			-- Candles and a runner on the table; a ring chandelier over it.
			r:span("TableRunner", uc - 6, uc + 6, 2.92, dv - 0.6, dv + 0.6, 0.03, "#8e1b2c", "SmoothPlastic")
			for _, du in { -4, 0, 4 } do
				r:pole("Candle", uc + du, 2.95, dv, 0.9, 0.25, "#fff8e1", "SmoothPlastic")
				r:ball("Flame", uc + du, 4, dv, 0.22, "#ffb74d", "Neon")
			end
			for _, du in { -3.5, 3.5 } do
				r:pole("ChandelierRod", uc + du, H - 2.4, dv, 2.1, 0.1, "#c9a227", "Metal")
				for k = 0, 7 do
					local a = k / 8 * math.pi * 2
					r:ball("ChandelierBulb", uc + du + math.cos(a) * 1.6, H - 2.6, dv + math.sin(a) * 1.6, 0.4, "#fff3e0", "Neon").lamp = k == 0
				end
				r:pole("ChandelierRing", uc + du, H - 2.7, dv, 0.15, 3.4, "#c9a227", "Metal")
			end
			-- A sideboard with vases along one long side, plants at the ends.
			local sv = if v1 - dv > 9 then dv + 8.5 else dv - 8.5
			r:span("Sideboard", uc - 5, uc + 5, 0.1, sv - 0.9, sv + 0.9, 3, "#4e342e", "Wood", true)
			r:span("SideboardTop", uc - 5.1, uc + 5.1, 3.1, sv - 1, sv + 1, 0.15, "#eceff1", "Marble")
			for _, du in { -3, 0.5, 3.4 } do
				r:pole("Vase", uc + du, 3.25, sv, 1 + math.abs(du) * 0.2, 0.7, "#eceff1", "SmoothPlastic")
			end
			stage(out, st, "plant", u0 + 3, vc, 0)
			stage(out, st, "plant", u1 - 3, vc, 0)
		elseif kind == "bath" then
			-- A full bathroom: tiles, a vanity with a lit mirror and twin basins, a toilet, a walk-in
			-- shower behind glass in the far corner, a tub along the back where there's room.
			local ou = if io > 0 then u0 else u1 -- (the end away from the door)
			local function at(a: number): number
				return ou + io * a -- a studs in from the far end
			end
			r:span("BathTiles", u0, u1, 0.1, v0, v1, 0.05, "#dfe5e8", "Marble")
			for g = v0 + 2, v1 - 1, 2 do
				r:span("Grout", u0, u1, 0.15, g - 0.03, g + 0.03, 0.01, "#b0b7bc", "SmoothPlastic")
			end
			r:span("Wainscot", u0, u1, 0.1, v0, v0 + 0.15, 4.4, "#9fb8c2", "Marble")
			-- The shower in the far front corner.
			local s0, s1 = math.min(at(0), at(5)), math.max(at(0), at(5))
			r:span("ShowerTray", s0 + 0.1, s1 - 0.1, 0.15, v1 - 5, v1 - 0.1, 0.3, "#fafafa", "Marble")
			r:span("ShowerTiles", s0, s1, 0.1, v1 - 0.15, v1, H - 0.4, "#5f7d8c", "Marble")
			local gu = at(5)
			r:span("ShowerGlass", gu - 0.08, gu + 0.08, 0.45, v1 - 5, v1 - 0.1, 7, "#cfe6f2", "Glass").t = 0.6
			r:span("ShowerGlass", s0, s1, 0.45, v1 - 5.08, v1 - 4.92, 7, "#cfe6f2", "Glass").t = 0.6
			r:pole("RainHead", at(2.5), 9.2, v1 - 2.5, 0.2, 1.6, "#b0bec5", "Metal")
			r:span("RainPipe", at(2.5) - 0.08, at(2.5) + 0.08, 9.4, v1 - 2.58, v1 - 2.42, H - 9.4, "#b0bec5", "Metal")
			-- The vanity along the back wall: twin basins, a lit mirror.
			local va0, va1 = math.min(at(1), at(8)), math.max(at(1), at(8))
			r:span("Vanity", va0, va1, 0.4, v0 + 0.15, v0 + 2, 2.5, "#6d4c41", "Wood", true)
			r:span("VanityTop", va0 - 0.1, va1 + 0.1, 2.9, v0 + 0.1, v0 + 2.1, 0.2, "#eceff1", "Marble", true)
			for _, a in { 2.75, 6.25 } do
				r:pole("BasinBowl", at(a), 3.1, v0 + 1.1, 0.4, 1.4, "#fafafa", "Marble")
				r:pole("Tap", at(a), 3.1, v0 + 0.4, 0.9, 0.16, "#b0bec5", "Metal")
			end
			r:span("BathMirror", va0 + 0.3, va1 - 0.3, 4.3, v0 + 0.15, v0 + 0.22, 2.8, "#cfd8dc", "Glass").t = 0.1
			r:span("MirrorLight", va0 + 0.4, va1 - 0.4, 7.3, v0 + 0.15, v0 + 0.4, 0.2, "#fff3e0", "Neon").lamp = true
			-- The toilet beside it.
			local tu = at(10)
			r:span("Cistern", tu - 0.9, tu + 0.9, 0.1, v0 + 0.15, v0 + 0.8, 3.1, "#fafafa", "Marble", true)
			r:pole("ToiletBase", tu, 0.1, v0 + 1.4, 1.0, 0.9, "#fafafa", "Marble")
			r:pole("ToiletBowl", tu, 1.1, v0 + 1.45, 0.6, 1.3, "#fafafa", "Marble")
			r:pole("ToiletSeat", tu, 1.7, v0 + 1.45, 0.12, 1.35, "#eceff1", "SmoothPlastic")
			r:span("RollHolder", tu + 1.4, tu + 1.5, 2.6, v0 + 0.15, v0 + 0.8, 0.12, "#b0bec5", "Metal")
			-- A tub where it's long enough, else a towel rail and a plant.
			if W >= 20 then
				local te = math.min(W - 1, 22.5)
				local b0, b1 = math.min(at(12.5), at(te)), math.max(at(12.5), at(te))
				r:span("Bathtub", b0, b1, 0.1, v0 + 0.3, v0 + 3.6, 2.2, "#fafafa", "Marble", true)
				r:span("BathWater", b0 + 0.4, b1 - 0.4, 1.7, v0 + 0.7, v0 + 3.2, 0.3, "#80deea", "Glass").t = 0.3
			end
			r:span("TowelRail", s0, s1, 5.2, v1 - 5.4, v1 - 5.3, 0.12, "#b0bec5", "Metal")
			r:span("Towel", (s0 + s1) / 2 - 1, (s0 + s1) / 2 + 1, 3.6, v1 - 5.55, v1 - 5.15, 1.6, "#ffcc80", "SmoothPlastic")
			r:span("BathMat", math.min(at(1), at(4)), math.max(at(1), at(4)), 0.15, v1 - 7.4, v1 - 5.6, 0.06, "#80cbc4", "SmoothPlastic")
			if W < 20 then
				stage(out, st, "plant", inner - io * 2, v0 + 2.5, 0)
			else
				-- (A big bathroom: a bench and plants fill the middle, a plant by the tub's end.)
				r:span("BathBench", uc - 3, uc + 3, 0.1, vc - 0.9, vc + 0.9, 1.8, "#8d6e63", "Wood", true)
				r:span("BathBenchTop", uc - 3.1, uc + 3.1, 1.9, vc - 1, vc + 1, 0.2, "#d7ccc8", "Wood")
				stage(out, st, "plant", uc - io * 5, vc, 0)
				if W >= 26 then
					stage(out, st, "plant", at(24.5), v0 + 2.5, 0)
				end
			end
			r:pole("BathLight", uc, H - 0.45, vc, 0.12, 1.2, "#fff3e0", "Neon").lamp = true
		elseif kind == "arcade" then
			r:span("ArcadeFloor", u0 + 1.03, u1 - 1.03, 0.1, v0 + 1.03, v1 - 1.03, 0.06, "#1a1033", "SmoothPlastic")
			for _, e in { 0, 1 } do
				r:span("ArcadeEdge", u0 + 1, u1 - 1, 0.17, if e == 0 then v0 + 1 else v1 - 1.3, if e == 0 then v0 + 1.3 else v1 - 1, 0.02, "#e040fb", "Neon").lamp = e == 0
			end
			local n = math.max(2, math.min(5, math.floor((W - 4) / 3.4)))
			for j = 1, n do
				stage(out, st, "arcade-machine", u0 + 2 + (j - 0.5) * (W - 4) / n, v0 + 2.5, math.pi)
			end
			stage(out, st, "game-console", uc, v1 - 3, 0)
			for _, e in { -1, 1 } do
				stage(out, st, "beanbag", uc + e * 2.5, v1 - 8, math.pi, if e < 0 then "#e53935" else "#1e88e5")
			end
			-- (On a taller stand than the shop's: at its usual height the machines hid its word.)
			local first = #out + 1
			stage(out, st, "neon-sign", uc, v0 + 0.95, math.pi)
			for i = first, #out do
				local p = out[i]
				if p.n == "SignStand" then
					p.h += 2.5
					p.y += 1.25
				elseif p.n ~= "SignBack" then
					p.y += 2.5
				end
			end
			stage(out, st, "lava-lamp", u1 - 2.5, v1 - 2.5, 0)
		elseif kind == "music" then
			r:span("StageFloor", uc - 9, uc + 9, 0.1, v0 + 1, v0 + 11, 0.9, "#3e2723", "WoodPlanks", true)
			r:span("StageEdge", uc - 9, uc + 9, 0.95, v0 + 10.82, v0 + 11.02, 0.06, "#ffb74d", "Neon").lamp = true
			stage(out, st, "dj-booth", uc + 4, v0 + 6, math.pi)
			stage(out, st, "piano", uc - 4.5, v1 - 5, 0)
			for _, e in { -1, 1 } do
				r:span("Speaker", uc + e * 10 - 1, uc + e * 10 + 1, 0.1, v0 + 2, v0 + 3.6, 5.5, "#212121", "SmoothPlastic", true)
				r:pole("SpeakerCone", uc + e * 10, 3.4, v0 + 3.65, 0.1, 1.4, "#424242", "Metal").rz = 0
				r:pole("SpeakerCone", uc + e * 10, 1.4, v0 + 3.65, 0.1, 1.0, "#424242", "Metal").rz = 0
			end
			stage(out, st, "armchair", uc + 5, v1 - 4, math.pi, "#455a64")
			stage(out, st, "bar-stool", uc + 1, v1 - 4, 0, "#c8a27a")
			stage(out, st, "plant", u0 + 2.5, v1 - 2.5, 0)
			pendant(r, uc, v0 + 6, "#ffb74d")
		elseif kind == "spa" then
			r:span("SpaTiles", u0 + 1.03, u1 - 1.03, 0.1, v0 + 1.03, v1 - 1.03, 0.06, "#e0e7e9", "Marble")
			stage(out, st, "hot-tub", uc - 3, vc - 1, 0)
			-- Two massage beds, rolled towels, candles, bamboo in a long planter.
			for _, e in { 0, 1 } do
				local bu = uc + 6 + e * 3.4
				r:span("SpaBed", bu - 1.2, bu + 1.2, 1.6, vc - 4, vc + 3, 0.6, "#fafafa", "SmoothPlastic", true)
				r:span("SpaBedLeg", bu - 1, bu + 1, 0.1, vc - 3.6, vc + 2.6, 1.5, "#8d6e63", "Wood")
				r:rod("Towel", bu, 2.45, vc - 3.2, 1.6, 0.5, "#80cbc4", "SmoothPlastic")
			end
			r:span("BambooPlanter", u0 + 2, u1 - 2, 0.1, v1 - 2.6, v1 - 1.2, 1.4, "#5d4037", "Wood", true)
			local nb = math.floor((W - 4) / 1.3)
			for j = 1, nb do
				r:pole("Bamboo", u0 + 2 + (j - 0.5) * (W - 4) / nb, 1.5, v1 - 1.9, 6 + (j % 3), 0.3, "#8bc34a", "SmoothPlastic")
			end
			for j = 0, 2 do
				r:pole("Candle", u0 + 3 + j * 1.2, 0.2, v0 + 2.5, 0.8 + j * 0.3, 0.35, "#fff8e1", "SmoothPlastic")
			end
			pendant(r, uc - 3, vc - 1, "#eceff1")
		elseif kind == "office" then
			r:span("OfficeFloor", u0 + 1.03, u1 - 1.03, 0.1, v0 + 1.03, v1 - 1.03, 0.06, "#8d6e63", "WoodPlanks")
			stage(out, st, "desk", uc - 3, vc, math.pi)
			stage(out, st, "gaming-chair", uc - 3, vc - 2.6, math.pi, "#37474f")
			stage(out, st, "desk", uc + 4, vc, math.pi)
			stage(out, st, "gaming-chair", uc + 4, vc - 2.6, math.pi, "#37474f")
			stage(out, st, "bookcase", uc - 3, v1 - 1.5, 0)
			stage(out, st, "bookcase", uc + 3, v1 - 1.5, 0)
			stage(out, st, "armchair", u0 + 3, v0 + 3, math.pi * 0.75, "#a1887f")
			stage(out, st, "plant", u1 - 2.5, v0 + 2.5, 0)
			pendant(r, uc - 3, vc, "#37474f")
			pendant(r, uc + 4, vc, "#37474f")
		elseif kind == "gallery" then
			r:span("GalleryFloor", u0 + 1.03, u1 - 1.03, 0.1, v0 + 1.03, v1 - 1.03, 0.06, "#eeeeee", "Marble")
			-- Two free-standing white walls hung with art, sculptures on plinths between them, a bench.
			for _, e in { -1, 1 } do
				local gv = vc + e * (D / 2 - 3)
				r:span("GalleryWall", u0 + 3, u1 - 3, 0.1, gv - 0.4, gv + 0.4, 8, "#fafafa", nil, true)
				local na = math.max(1, math.floor((W - 6) / 7))
				for j = 1, na do
					local au = u0 + 3 + (j - 0.5) * (W - 6) / na
					art(r, au, 3.4, gv - e * 0.4, -e, ART2[1 + (seed + j + i) % #ART2], ART2[1 + (seed + j + i + 2) % #ART2])
					r:ball("ArtLight", au, 7.6, gv - e * 0.9, 0.35, "#fff8e1", "Neon")
				end
			end
			for j, du in { -6, 6 } do
				r:span("Plinth", uc + du - 1, uc + du + 1, 0.1, vc - 1, vc + 1, 3.2, "#fafafa", "Marble", true)
				if j == 1 then
					r:ball("Sculpture", uc + du, 4.3, vc, 2, "#c9a227", "Metal")
				else
					r:span("Sculpture", uc + du - 0.4, uc + du + 0.4, 3.3, vc - 0.4, vc + 0.4, 3, "#455a64", "Metal").ry = 0.6
				end
			end
			r:span("GalleryBench", uc - 2.5, uc + 2.5, 1.5, vc - 0.8, vc + 0.8, 0.5, "#5d4037", "Wood", true)
			r:span("GalleryBenchBase", uc - 2, uc + 2, 0.1, vc - 0.6, vc + 0.6, 1.4, "#263238", "Metal")
		elseif kind == "trophy" then
			r:span("TrophyFloor", u0 + 1.03, u1 - 1.03, 0.1, v0 + 1.03, v1 - 1.03, 0.06, "#263238", "SmoothPlastic")
			local n = math.max(1, math.min(3, math.floor((W - 4) / 6)))
			for j = 1, n do
				stage(out, st, "trophy-case", u0 + 2 + (j - 0.5) * (W - 4) / n, v0 + 2, math.pi)
			end
			stage(out, st, "round-rug", uc, vc + 2, 0, "#b71c1c")
			stage(out, st, "armchair", uc - 3, vc + 3, math.pi * 0.8, "#4e342e")
			stage(out, st, "armchair", uc + 3, vc + 3, -math.pi * 0.8, "#4e342e")
			stage(out, st, "side-table", uc, vc + 4.5, 0)
			pendant(r, uc, vc + 2, "#c9a227")
		elseif kind == "court" then
			-- An indoor basketball court along its longer side: maple boards, lines, two hoops.
			local along = W >= D -- (runs along u)
			local len, wid = math.max(W, D) - 2, math.min(W, D) - 2
			local function at(a: number, b: number): (number, number)
				if along then
					return uc + a, vc + b
				end
				return uc + b, vc + a
			end
			local function line(n: string, a0: number, a1: number, b0: number, b1: number, c: string)
				local x0, y0 = at(a0, b0)
				local x1, y1 = at(a1, b1)
				r:span(n, math.min(x0, x1), math.max(x0, x1), 0.17, math.min(y0, y1), math.max(y0, y1), 0.03, c, "SmoothPlastic")
			end
			line("CourtFloor", -len / 2, len / 2, -wid / 2, wid / 2, "#d9a467")
			r.out[#r.out].m = "WoodPlanks"
			r.out[#r.out].y = 0.12
			local L, Wd = len / 2 - 1, wid / 2 - 1
			line("CourtLine", -L, L, -Wd, -Wd + 0.3, "#ffffff")
			line("CourtLine", -L, L, Wd - 0.3, Wd, "#ffffff")
			line("CourtLine", -L, -L + 0.3, -Wd, Wd, "#ffffff")
			line("CourtLine", L - 0.3, L, -Wd, Wd, "#ffffff")
			line("CourtLine", -0.15, 0.15, -Wd, Wd, "#ffffff")
			for _, e in { -1, 1 } do
				line("CourtKey", if e < 0 then -L + 0.3 else L - 10, if e < 0 then -L + 10 else L - 0.3, -3.5, 3.5, "#c62828")
				r.out[#r.out].y -= 0.01 -- (under the lines it meets)
				local hx, hy = at(e * (L - 1), 0)
				local bx, by = at(e * (L - 1.35), 0) -- (on the pole)
				r:pole("HoopPole", hx, 0.1, hy, 11, 0.5, "#37474f", "Metal")
				local board = r:box("Backboard", bx, 7.2, by, if along then 0.2 else 4.6, 3, if along then 4.6 else 0.2, "#eceff1", "Glass")
				board.t = 0.3
				local rx, ry = at(e * (L - 2.45), 0)
				r:pole("HoopRim", rx, 7.6, ry, 0.12, 1.9, "#ff5722", "Metal")
				r:pole("HoopNet", rx, 6.6, ry, 1, 1.5, "#fafafa", "SmoothPlastic").t = 0.5
			end
			local cx, cy = at(0, 0)
			r:pole("CentreCircle", cx, 0.15, cy, 0.04, 7, "#ffffff", "SmoothPlastic")
			r:pole("CentreSpot", cx, 0.16, cy, 0.05, 6.4, "#d9a467", "WoodPlanks")
			local qx, qy = at(-L + 6, Wd - 3)
			r:ball("Basketball", qx, 0.95, qy, 1.6, "#ef6c00", "SmoothPlastic")
			local sx, sy = at(0, Wd + 0.6)
			r:span("CourtBench", sx - (if along then 4 else 0.7), sx + (if along then 4 else 0.7), 0, sy - (if along then 0.7 else 4), sy + (if along then 0.7 else 4), 1.8, "#455a64", "SmoothPlastic", true)
			for _, e in { -1, 1 } do
				local fx, fy = at(e * L * 0.5, 0)
				r:span("CourtLight", fx - 3, fx + 3, H - 0.5, fy - 3, fy + 3, 0.2, "#fffde7", "Neon").lamp = e < 0
			end
		elseif kind == "garden" then
			-- A garden atrium: a lawn in a timber edge, a pond with stones and lilies, a stepping-
			-- stone path, palms and shrubs, benches, a skylight strip over it.
			r:span("GardenEdge", u0 + 0.5, u1 - 0.5, 0.1, v0 + 0.5, v1 - 0.5, 0.5, "#6d4c41", "WoodPlanks", true)
			r:span("Lawn", u0 + 1, u1 - 1, 0.6, v0 + 1, v1 - 1, 0.05, "#6fa35a", "SmoothPlastic")
			local pr = math.min(W, D) * 0.18
			local pu, pv = uc + W * 0.15, vc - D * 0.1
			r:pole("PondRim", pu, 0.1, pv, 0.75, pr * 2 + 1.2, "#9e9e9e", "Slate")
			r:pole("Pond", pu, 0.15, pv, 0.65, pr * 2, "#4fa3c7", "Glass").t = 0.25
			for k = 0, 2 do
				local a = k * 2.1 + seed % 3
				r:pole("LilyPad", pu + math.cos(a) * pr * 0.5, 0.88, pv + math.sin(a) * pr * 0.5, 0.05, 1.4, "#4caf50", "SmoothPlastic")
			end
			for k = 0, 5 do
				local a = k / 6 * math.pi * 2
				r:ball("PondStone", pu + math.cos(a) * (pr + 0.9), 0.7, pv + math.sin(a) * (pr + 0.9), 1.1, "#bdbdbd", "Slate")
			end
			local steps = math.floor((D - 4) / 2.6)
			for k = 1, steps do
				r:pole("SteppingStone", uc - W * 0.2 + math.sin(k) * 1.2, 0.62, v0 + 2 + (k - 0.5) * (D - 4) / steps, 0.12, 1.8, "#d7ccc8", "Slate")
			end
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				stage(out, st, "palm", uc + c[1] * (W / 2 - 4), vc + c[2] * (D / 2 - 4), 0)
			end
			for k = 1, 6 do
				local su = u0 + 2.5 + M.hash(seed + i, k) * (W - 5)
				local sv = v0 + 2.5 + M.hash(seed + i, k + 9) * (D - 5)
				if math.abs(su - pu) > pr + 2 or math.abs(sv - pv) > pr + 2 then
					r:ball("Shrub", su, 1.4, sv, 1.6 + (k % 3) * 0.5, if k % 2 == 0 then "#5b8c5a" else "#7cb342", "SmoothPlastic")
				end
			end
			for _, e in { -1, 1 } do
				local bu, bv = uc - W * 0.2 + e * 4, vc + D * 0.25
				r:span("GardenBench", bu - 2.2, bu + 2.2, 1.6, bv - 0.7, bv + 0.7, 0.35, "#8d6e63", "WoodPlanks", true)
				r:span("GardenBenchLeg", bu - 1.8, bu + 1.8, 0.6, bv - 0.5, bv + 0.5, 1, "#37474f", "Metal")
			end
			r:span("Skylight", u0 + 3, u1 - 3, H - 0.42, vc - 2, vc + 2, 0.12, "#e1f5fe", "Neon").lamp = true
		elseif kind == "beds" then
			-- A raised planting bed: shrubs round a tree, a low lamp at each end.
			r:span("BedEdge", u0 + 1, u1 - 1, 0.1, v0 + 1, v1 - 1, 1.4, "#d7ccc8", "Concrete", true)
			r:span("BedSoil", u0 + 1.4, u1 - 1.4, 1.5, v0 + 1.4, v1 - 1.4, 0.05, "#4e342e", "SmoothPlastic")
			if math.min(W, D) >= 8 then
				stage(out, st, "palm", uc, vc, 0)
			end
			local n = math.max(2, math.min(10, math.floor((W + D) / 6)))
			local ru, rv = math.max(0, W / 2 - 2.6), math.max(0, D / 2 - 2.6)
			for k = 1, n do
				local a = k / n * math.pi * 2
				r:ball("Shrub", uc + math.cos(a) * ru, 2.3, vc + math.sin(a) * rv, math.min(2.2, math.min(W, D) - 2.6) + (k % 2) * 0.3, if k % 2 == 0 then "#5b8c5a" else "#7cb342", "SmoothPlastic")
			end
			for _, e in { -1, 1 } do
				r:ball("BedLamp", uc + e * (W / 2 - 1.6), 1.9, vc, 0.6, "#fff3c4", "Neon")
			end
		elseif kind == "lounge" then
			rugAt(r, "LoungeRug2", uc - 9, uc + 9, vc - 6, vc + 6, "#cfd8dc", "#455a64")
			stage(out, st, "corner-sofa", uc - 2, vc + 2, 0, "#b0a99f")
			stage(out, st, "armchair", uc + 6.5, vc - 2, -math.pi / 2, "#8d6e63")
			stage(out, st, "armchair", uc + 6.5, vc + 3, -math.pi / 2, "#8d6e63")
			stage(out, st, "coffee-table", uc, vc - 2.5, 0)
			stage(out, st, "arc-lamp", uc - 7.5, vc + 4, 0)
			stage(out, st, "side-table", uc + 6.5, vc + 0.5, 0)
			stage(out, st, "bookcase", uc, v0 + 1.5, math.pi)
			stage(out, st, "plant", u0 + 2.5, v0 + 2.5, 0)
			stage(out, st, "palm", u1 - 2.5, v1 - 2.5, 0)
			pendant(r, uc - 1, vc, "#90a4ae")
		end
	end
end

-- The penthouse's rooms (HomeTowers.penthouse): master bedroom, kitchen and dining wing with a
-- bar on its living side, a media wall facing the terrace. r: the row-frame kit.
local function penthouseRooms(out: { Piece }, st: any, r: any)
	local P = HomeTowers.penthouse(st)
	local L2 = st.L / 2
	local seed = st.f.seed
	-- ---- The master bedroom: walls, a door, a king bed, nightstands, a wardrobe wall, a rug.
	local u0, u1, v0, v1 = P.bed[1], P.bed[2], P.bed[3], P.bed[4]
	local bedWall = "#e9e1d3"
	local dg0, dg1 = v1 - 9, v1 - 4
	r:span("BedroomWall", u1, u1 + 1, 0, v0, dg0, H, bedWall, nil, true)
	r:span("BedroomWall", u1, u1 + 1, 0, dg1, v1 + 1, H, bedWall, nil, true)
	r:span("BedroomWall", u1, u1 + 1, 8.6, dg0, dg1, H - 8.6, bedWall, nil, true)
	r:span("BedroomDoorFrame", u1 - 0.1, u1 + 1.1, 0, dg0 - 0.3, dg0, 8.9, "#5d4037", "Wood")
	r:span("BedroomDoorFrame", u1 - 0.1, u1 + 1.1, 0, dg1, dg1 + 0.3, 8.9, "#5d4037", "Wood")
	r:span("BedroomWall", u0, u1 + 1, 0, v1, v1 + 1, H, bedWall, nil, true)
	if u0 > -L2 + 1 then
		r:span("BedroomWall", u0 - 1, u0, 0, v0, v1 + 1, H, bedWall, nil, true)
	end
	r:span("BedroomCarpet", u0, u1, 0.1, v0, v1, 0.06, "#cbbba6", "SmoothPlastic")
	r:span("Skirting", u0, u1, 0.1, v1 - 0.18, v1, 0.6, "#fafafa", "Wood")
	r:span("Skirting", u1 - 0.18, u1, 0.1, v0, dg0 - 0.3, 0.6, "#fafafa", "Wood")
	r:span("Cornice", u0, u1, H - 0.65, v1 - 0.25, v1, 0.35, "#fafafa")
	r:span("FeaturePanel", (u0 + u1) / 2 - 8, (u0 + u1) / 2 + 8, 0.7, v1 - 0.14, v1, 9.5, "#5f6e7a", "Wood")
	local um = (u0 + u1) / 2
	stage(out, st, "king-bed", um, v1 - 5.2, math.pi, "#eceff1")
	stage(out, st, "nightstand", um - 6.6, v1 - 1.8, math.pi)
	stage(out, st, "nightstand", um + 6.6, v1 - 1.8, math.pi)
	stage(out, st, "rug", um, v1 - 12, 0, "#8d6e63")
	stage(out, st, "armchair", u0 + 4, v0 + 5, -math.pi / 4, "#a1887f")
	stage(out, st, "floor-lamp", u0 + 2, v0 + 9, 0, "#c9a227")
	stage(out, st, "plant", u1 - 3, v0 + 3, 0)
	-- A bench at the bed's foot, a TV facing the bed, a reading corner.
	r:span("BedBench", um - 4, um + 4, 1.5, v1 - 11.6, v1 - 10.2, 0.6, "#a1887f", "SmoothPlastic", true)
	r:span("BedBenchLeg", um - 3.6, um + 3.6, 0.1, v1 - 11.4, v1 - 10.4, 1.4, "#5d4037", "Wood")
	stage(out, st, "tv-unit", um, v0 + 1.6, math.pi)
	stage(out, st, "armchair", u0 + 4, v1 - 10, math.pi / 2, "#a1887f")
	stage(out, st, "side-table", u0 + 4, v1 - 13.5, 0)
	stage(out, st, "bookcase", u0 + 1.6, v1 - 18, math.pi / 2)
	-- Wardrobes along the wall by the door.
	local wv0, wv1 = v0 + 8, dg0 - 1.5
	if wv1 - wv0 > 6 then
		r:span("WardrobeWall", u1 - 2.4, u1, 0.1, wv0, wv1, 8.6, "#efe9df", "Wood", true)
		local n = math.max(2, math.floor((wv1 - wv0) / 2.2))
		local ww = (wv1 - wv0) / n
		for i = 1, n do
			local v = wv0 + (i - 0.5) * ww
			r:box("WardrobeDoor", u1 - 2.44, 0.4, v, 0.08, 8, ww - 0.12, "#f7f3ec", "Wood")
			r:box("WardrobePull", u1 - 2.52, 3.4, v + (if i % 2 == 0 then -1 else 1) * (ww / 2 - 0.3), 0.1, 1.6, 0.1, "#c9a227", "Metal")
		end
	end
	-- ---- The kitchen and dining wing: a tall kitchen wall along v1, an island, a dining table.
	local k0, k1, kv0, kv1 = P.kitchen[1], P.kitchen[2], P.kitchen[3], P.kitchen[4]
	r:span("KitchenWall", k0, k1, 0, kv1, kv1 + 1, H, "#ece6dc", nil, true)
	local cab = if seed % 2 == 0 then "#2f3b45" else "#f4f1ec"
	kitchenette(r, k0 + 1, k1 - 1, kv1, cab, true)
	local im = (k0 + k1) / 2
	r:span("Island", im - 5, im + 5, 0.1, kv1 - 8.5, kv1 - 6, 2.85, cab, "SmoothPlastic", true)
	r:span("IslandTop", im - 5.3, im + 5.3, 2.95, kv1 - 8.8, kv1 - 5.7, 0.25, "#eceff1", "Marble", true)
	for i = -1, 1 do
		stage(out, st, "bar-stool", im + i * 3, kv1 - 10.2, 0, "#c8a27a")
	end
	-- A long table for eight on a rug, a sideboard behind it, plants at the corners.
	r:span("DiningRug", im - 10, im + 10, 0.1, kv0 + 3, kv0 + 15, 0.06, "#d8c3a5", "SmoothPlastic")
	r:span("DiningRugBorder", im - 9.2, im + 9.2, 0.16, kv0 + 3.8, kv0 + 14.2, 0.02, "#6d4c41", "SmoothPlastic")
	r:span("DiningRugInner", im - 8.8, im + 8.8, 0.17, kv0 + 4.2, kv0 + 13.8, 0.02, "#d8c3a5", "SmoothPlastic")
	for _, du in { -3.5, 3.5 } do
		stage(out, st, "dining-table", im + du, kv0 + 9, 0)
	end
	for _, e in { -1, 1 } do
		for _, du in { -5, -2, 2, 5 } do
			stage(out, st, "dining-chair", im + du, kv0 + 9 + e * 3, if e > 0 then math.pi else 0, "#8d6e63")
		end
	end
	r:span("Sideboard", im - 5, im + 5, 0.1, kv0 + 0.8, kv0 + 2.4, 3, "#4e342e", "Wood", true)
	r:span("SideboardTop", im - 5.1, im + 5.1, 3.1, kv0 + 0.7, kv0 + 2.5, 0.15, "#eceff1", "Marble")
	for _, du in { -3, 0.5, 3.4 } do
		r:pole("Vase", im + du, 3.25, kv0 + 1.6, 1 + math.abs(du) * 0.2, 0.7, "#eceff1", "SmoothPlastic")
	end
	stage(out, st, "plant", k1 - 3, kv0 + 3, 0)
	stage(out, st, "plant", k0 + 3, kv0 + 3, 0)
	-- Pendants over the island and the table.
	for _, at in { { im - 2.5, kv1 - 7.25 }, { im + 2.5, kv1 - 7.25 }, { im, kv0 + 9 } } do
		r:pole("PendantCord", at[1], H - 2.1, at[2], 1.8, 0.08, "#212121")
		r:pole("PendantShade", at[1], H - 2.9, at[2], 0.8, 1.6, "#c9a227", "Metal")
		r:ball("PendantBulb", at[1], H - 3.0, at[2], 0.6, "#fff3e0", "Neon").lamp = true
	end
	-- The bar on the wall's living side: back bar of bottles, a counter, three stools.
	local b0 = kv1 + 1
	local ba0, ba1 = k0 + 2, math.min(k1 - 2, k0 + 16)
	r:span("BackBar", ba0, ba1, 0.1, b0, b0 + 1.4, 3.2, "#2b2f33", "Wood", true)
	r:span("BackBarTop", ba0 - 0.1, ba1 + 0.1, 3.3, b0, b0 + 1.5, 0.2, "#eceff1", "Marble")
	r:span("BarMirror", ba0 + 0.3, ba1 - 0.3, 3.6, b0, b0 + 0.05, 5.4, "#cfd8dc", "Glass").t = 0.2
	local cols = { "#2e7d32", "#6d4c41", "#ad1457", "#f9a825", "#1565c0" }
	for j = 0, 1 do
		local y = 5 + j * 1.8
		r:span("BottleShelf", ba0 + 0.4, ba1 - 0.4, y, b0 + 0.05, b0 + 1.0, 0.12, "#c9a227", "Metal")
		local n = math.floor((ba1 - ba0 - 1) / 0.7)
		for i = 1, n do
			r:pole("Bottle", ba0 + 0.5 + (i - 0.5) * (ba1 - ba0 - 1) / n, y + 0.12, b0 + 0.5, 0.9 + (i % 3) * 0.25, 0.38, cols[1 + (i + j) % #cols], "Glass").t = 0.15
		end
	end
	r:span("BarCounter", ba0, ba1, 0.1, b0 + 3.4, b0 + 5.2, 3.6, "#2b2f33", "Wood", true)
	r:span("BarTop", ba0 - 0.2, ba1 + 0.2, 3.7, b0 + 3.2, b0 + 5.4, 0.25, "#eceff1", "Marble", true)
	r:span("BarStrip", ba0 + 0.3, ba1 - 0.3, 0.2, b0 + 5.2, b0 + 5.26, 0.12, "#ffb74d", "Neon").lamp = true
	for i = 1, 3 do
		local u = ba0 + (ba1 - ba0) * i / 4
		r:pole("BarStoolBase", u, 0.1, b0 + 6.3, 0.15, 1.2, "#263238", "Metal")
		r:pole("BarStoolStem", u, 0.25, b0 + 6.3, 2.8, 0.2, "#c9a227", "Metal")
		r:pole("BarStoolSeat", u, 3.05, b0 + 6.3, 0.35, 1.4, "#4e342e", "SmoothPlastic")
	end
	-- The living-room faces of the bedroom and kitchen walls: skirting, cornice, pictures, plants.
	local ART = { "#c75b39", "#2f6f8f", "#e0b04a", "#5b8c5a", "#8e5a9b" }
	local function livingFace(a0: number, a1: number, fv: number, skip0: number?, skip1: number?)
		r:span("Skirting", a0, a1, 0.1, fv, fv + 0.18, 0.6, "#fafafa", "Wood")
		r:span("Cornice", a0, a1, H - 0.65, fv, fv + 0.25, 0.35, "#fafafa")
		local n = math.floor((a1 - a0) / 12)
		for i = 1, n do
			local u = a0 + (i - 0.5) * (a1 - a0) / n
			if not (skip0 and u > skip0 - 4 and u < (skip1 :: number) + 4) then
				local c = ART[1 + (seed + i) % #ART]
				r:span("ArtFrame", u - 2.4, u + 2.4, 4.2, fv, fv + 0.2, 3.4, "#2b2f33", "Wood")
				r:span("ArtMount", u - 2.1, u + 2.1, 4.5, fv + 0.2, fv + 0.24, 2.8, "#f5f1e8", "SmoothPlastic")
				r:span("ArtPaint", u - 1.6, u + 1.6, 4.9, fv + 0.24, fv + 0.27, 2.0, c, "SmoothPlastic")
				r:span("ArtPaint", u - 1.6, u + 0.2, 4.9, fv + 0.27, fv + 0.29, 1.0, ART[1 + (seed + i + 2) % #ART], "SmoothPlastic")
			end
		end
	end
	livingFace(u0 - (if u0 > -L2 + 1 then 1 else 0), u1 + 1, v1 + 1)
	livingFace(k0, k1, kv1 + 1, ba0, ba1)
	stage(out, st, "plant", math.min(ba1 + 4, k1 - 2), kv1 + 2.5, 0)
	-- ---- The media wall facing the terrace: a big screen, a fire strip, shelves.
	local m0, m1, mv = P.media[1], P.media[2], P.media[3]
	r:span("MediaWall", m0, m1, 0, mv - 1, mv, 9, "#3e4a52", "Wood", true)
	r:span("MediaCap", m0 - 0.1, m1 + 0.1, 9, mv - 1.1, mv + 0.1, 0.2, "#2b2f33", "Wood")
	r:span("Screen", -6, 6, 3.2, mv, mv + 0.15, 4.8, "#0d1117", "Glass")
	r:span("ScreenGlow", -5.7, 5.7, 3.45, mv + 0.15, mv + 0.18, 4.3, "#1e3a5f", "Neon").lamp = true
	r:span("FireBox", -5, 5, 0.6, mv, mv + 0.3, 1.6, "#1c1c1c", "Metal")
	r:span("Flames", -4.6, 4.6, 0.85, mv + 0.15, mv + 0.32, 0.5, "#ff8a3d", "Neon").lamp = true
	for _, e in { -1, 1 } do
		for j = 0, 2 do
			local y = 2 + j * 2.3
			r:span("MediaShelf", e * 8, e * 15, y, mv, mv + 1.1, 0.2, "#c8a27a", "Wood")
			r:span("Books", e * 8.6, e * 11.2, y + 0.2, mv + 0.15, mv + 0.95, 1.3, cols[1 + j], "SmoothPlastic")
			r:pole("Vase", e * 13.2, y + 0.2, mv + 0.55, 1.1, 0.55, "#eceff1", "SmoothPlastic")
		end
	end
	-- ---- The lounge in front of it: three sofas round two coffee tables on a big rug, the middle
	-- sofa 11 studs back from the screen so it's a comfortable watch.
	if P.lounge then
		local lg = P.lounge
		local sofa = if seed % 3 == 0 then "#d7ccc8" elseif seed % 3 == 1 then "#90a4ae" else "#bcaaa4"
		r:span("LoungeRug", lg[1] + 1, lg[2] - 1, 0.1, lg[3] + 1, lg[4] - 1, 0.06, "#e8dccb", "SmoothPlastic")
		r:span("LoungeRugBorder", lg[1] + 2, lg[2] - 2, 0.16, lg[3] + 2, lg[4] - 2, 0.02, "#a1887f", "SmoothPlastic")
		r:span("LoungeRugInner", lg[1] + 2.4, lg[2] - 2.4, 0.17, lg[3] + 2.4, lg[4] - 2.4, 0.02, "#efe6d8", "SmoothPlastic")
		stage(out, st, "sofa", 0, 33, 0, sofa)
		stage(out, st, "sofa", -10.5, 27.5, -math.pi / 2, sofa)
		stage(out, st, "sofa", 10.5, 27.5, math.pi / 2, sofa)
		stage(out, st, "coffee-table", -2.4, 27.5, 0)
		stage(out, st, "coffee-table", 2.4, 27.5, 0)
		stage(out, st, "side-table", -6.4, 33.5, 0)
		stage(out, st, "side-table", 6.4, 33.5, 0)
		stage(out, st, "floor-lamp", -12.5, 34.5, 0, "#c9a227")
		stage(out, st, "floor-lamp", 12.5, 34.5, 0, "#c9a227")
		stage(out, st, "plant", -16.5, 22.5, 0)
		stage(out, st, "plant", 16.5, 22.5, 0)
	end
	-- ---- The Sky Villa's indoor pool, where the lounge would be: a raised plunge pool in white
	-- marble coping, lit blue from inside, towels and plants at its corners.
	if P.pool then
		local p0, p1, pv0, pv1 = P.pool[1] + 1, P.pool[2] - 1, P.pool[3] + 1, P.pool[4] - 1
		local wall, coping = 1.0, "#f5f5f5"
		r:span("PoolDeck", p0 - 1, p1 + 1, 0.1, pv0 - 1, pv1 + 1, 0.12, "#bcaaa4", "WoodPlanks")
		r:span("PoolWall", p0, p1, 0.1, pv0, pv0 + wall, 1.6, "#eceff1", "Marble", true)
		r:span("PoolWall", p0, p1, 0.1, pv1 - wall, pv1, 1.6, "#eceff1", "Marble", true)
		r:span("PoolWall", p0, p0 + wall, 0.1, pv0, pv1, 1.6, "#eceff1", "Marble", true)
		r:span("PoolWall", p1 - wall, p1, 0.1, pv0, pv1, 1.6, "#eceff1", "Marble", true)
		r:span("PoolCoping", p0 - 0.15, p1 + 0.15, 1.7, pv0 - 0.15, pv0 + wall + 0.1, 0.2, coping, "Marble")
		r:span("PoolCoping", p0 - 0.15, p1 + 0.15, 1.7, pv1 - wall - 0.1, pv1 + 0.15, 0.2, coping, "Marble")
		r:span("PoolCoping", p0 - 0.15, p0 + wall + 0.1, 1.7, pv0, pv1, 0.2, coping, "Marble")
		r:span("PoolCoping", p1 - wall - 0.1, p1 + 0.15, 1.7, pv0, pv1, 0.2, coping, "Marble")
		-- Inside: tiles with lane lines, lights in the walls, the water.
		local i0, i1, iv0, iv1 = p0 + wall, p1 - wall, pv0 + wall, pv1 - wall
		r:span("PoolTiles", i0, i1, 0.12, iv0, iv1, 0.06, "#4fc3f7", "SmoothPlastic")
		for k = 1, 3 do
			local v = iv0 + k * (iv1 - iv0) / 4
			r:span("PoolLane", i0 + 1, i1 - 1, 0.19, v - 0.12, v + 0.12, 0.02, "#0277bd", "SmoothPlastic")
		end
		for _, u in { i0 + 0.05, i1 - 0.05 } do
			for _, v in { (iv0 + iv1) / 2 - 3, (iv0 + iv1) / 2 + 3 } do
				r:box("PoolLight", u, 0.6, v, 0.1, 0.4, 1.0, "#80deea", "Neon").lamp = true
			end
		end
		local water = r:span("PoolWater", i0, i1, 0.2, iv0, iv1, 1.25, "#29b6f6", "Glass")
		water.t = 0.35
		-- Steps in at one end and a chrome ladder at the other.
		for k = 0, 2 do
			r:span("PoolStep", i0, i0 + 3 - k, 0.2, iv0, iv1, 0.4 * (k + 1), "#e0f7fa", "Marble")
		end
		for _, v in { (iv0 + iv1) / 2 - 1, (iv0 + iv1) / 2 + 1 } do
			r:pole("LadderRail", i1 - 0.4, 0.2, v, 2.6, 0.15, "#cfd8dc", "Metal")
		end
		r:span("LadderTop", i1 - 0.4, i1 + 0.6, 2.7, (iv0 + iv1) / 2 - 1.05, (iv0 + iv1) / 2 + 1.05, 0.12, "#cfd8dc", "Metal")
		-- Towels rolled on the coping, plants in the corners, a skylight glow over the water.
		for k, c in { "#ffffff", "#ffcc80", "#80cbc4" } do
			r:rod("Towel", p1 - 2.5, 2.05, pv0 + 0.5 + k * 0.55, 1.6, 0.5, c, "SmoothPlastic")
		end
		stage(out, st, "plant", P.pool[1] - 1.5, P.pool[3] + 1.5, 0)
		stage(out, st, "plant", P.pool[2] + 1.5, P.pool[3] + 1.5, 0)
		r:span("Skylight", i0 + 2, i1 - 2, H - 0.42, iv0 + 1, iv1 - 1, 0.12, "#e1f5fe", "Neon").lamp = true
	end
	-- ---- The Crown Suite's car showroom, where the lounge would be: two of the game's real cars on
	-- turntables (client/HomeShowCar), on a dark polished floor behind a rope line.
	if P.garage then
		local g0, g1, gv0, gv1 = P.garage[1], P.garage[2], P.garage[3], P.garage[4]
		local gm = (gv0 + gv1) / 2
		r:span("ShowroomFloor", g0, g1, 0.1, gv0, gv1, 0.08, "#263238", "Marble")
		r:span("ShowroomEdge", g0, g1, 0.12, gv0, gv0 + 0.3, 0.08, "#ffd54f", "Neon").lamp = true
		for _, u in { -7.4, 7.4 } do
			stage(out, st, "car-stand", u, gm + 0.5, math.pi / 2)
			r:pole("SpotCan", u, H - 1.2, gm + 0.5, 1.0, 1.0, "#212121", "Metal")
			r:ball("SpotBulb", u, H - 1.75, gm + 0.5, 0.6, "#fffde7", "Neon").lamp = true
		end
		-- Rope line along the front: brass posts, red rope.
		for u = g0 + 1, g1 - 1, 4 do
			r:pole("RopePost", u, 0.1, gv0 + 0.8, 2.8, 0.25, "#c9a227", "Metal")
			r:ball("RopeTop", u, 3.0, gv0 + 0.8, 0.45, "#c9a227", "Metal")
		end
		r:span("Rope", g0 + 1, g1 - 1, 2.55, gv0 + 0.72, gv0 + 0.88, 0.14, "#b71c1c", "SmoothPlastic")
	end
	-- ---- A games den (+u) and a study (-u), each on its own rug.
	if P.den then
		local d0, d1, dv0, dv1 = P.den[1], P.den[2], P.den[3], P.den[4]
		local du, dv = (d0 + d1) / 2, (dv0 + dv1) / 2
		r:span("DenRug", d0 + 1, d1 - 1, 0.1, dv0 + 1, dv1 - 1, 0.06, "#37474f", "SmoothPlastic")
		r:span("DenRugBorder", d0 + 1.8, d1 - 1.8, 0.16, dv0 + 1.8, dv1 - 1.8, 0.02, "#ffb300", "SmoothPlastic")
		r:span("DenRugInner", d0 + 2.2, d1 - 2.2, 0.17, dv0 + 2.2, dv1 - 2.2, 0.02, "#37474f", "SmoothPlastic")
		stage(out, st, "pool-table", du - 2, dv, 0)
		for _, at in { -2.2, 2.2 } do
			r:pole("PendantCord", du - 2 + at, H - 2.1, dv, 1.8, 0.08, "#212121")
			r:pole("PendantShade", du - 2 + at, H - 2.9, dv, 0.8, 1.6, "#2e7d32", "Metal")
			r:ball("PendantBulb", du - 2 + at, H - 3.0, dv, 0.6, "#fff3e0", "Neon").lamp = true
		end
		stage(out, st, "arcade-machine", d1 - 3, dv - 3.5, math.pi / 2)
		stage(out, st, "arcade-machine", d1 - 3, dv + 0.5, math.pi / 2)
		stage(out, st, "bar-stool", d0 + 3, dv1 - 3, 0, "#c8a27a")
		stage(out, st, "bar-stool", d0 + 3, dv0 + 3, 0, "#c8a27a")
		local s0, s1, sv0, sv1 = P.study[1], P.study[2], P.study[3], P.study[4]
		local su, sv = (s0 + s1) / 2, (sv0 + sv1) / 2
		r:span("StudyRug", s0 + 1.03, s1 - 1.03, 0.1, sv0 + 1.03, sv1 - 1.03, 0.06, "#6d4c41", "SmoothPlastic")
		r:span("StudyRugBorder", s0 + 1.8, s1 - 1.8, 0.16, sv0 + 1.8, sv1 - 1.8, 0.02, "#d7ccc8", "SmoothPlastic")
		r:span("StudyRugInner", s0 + 2.2, s1 - 2.2, 0.17, sv0 + 2.2, sv1 - 2.2, 0.02, "#6d4c41", "SmoothPlastic")
		for i = -1, 1 do
			stage(out, st, "bookcase", s0 + 2, sv + i * 5.4, -math.pi / 2)
		end
		stage(out, st, "desk", su + 1, sv - 2, math.pi)
		stage(out, st, "gaming-chair", su + 1, sv - 4.6, math.pi, "#4e342e")
		stage(out, st, "armchair", su - 2, sv + 5, 0, "#8d6e63")
		stage(out, st, "armchair", su + 4.5, sv + 5, 0, "#8d6e63")
		stage(out, st, "side-table", su + 1.25, sv + 5, 0)
		stage(out, st, "floor-lamp", s1 - 2.5, sv + 8.5, 0, "#c9a227")
	end
	-- ---- By the terrace glass: a show car on its stand and a grand piano, palms in the corners.
	if P.car and st.tier == "crown" then
		-- The Crown Suite's car lift: a steel deck with hazard edges between four guide rails up
		-- to the ceiling, glass on three sides, a car on it (client/HomeShowCar).
		local cu, cv = P.car[1], P.car[2]
		local lw, ld = 8, 15
		r:span("LiftPit", cu - lw / 2 - 0.4, cu + lw / 2 + 0.4, 0.1, cv - ld / 2 - 0.4, cv + ld / 2 + 0.4, 0.1, "#212121", "Metal")
		r:span("LiftDeck", cu - lw / 2, cu + lw / 2, 0.2, cv - ld / 2, cv + ld / 2, 0.45, "#90a4ae", "DiamondPlate", true)
		for k = 0, 7 do
			local v = cv - ld / 2 + (k + 0.5) * ld / 8
			for _, e in { -1, 1 } do
				r:span("LiftHazard", cu + e * (lw / 2 - 0.35) - 0.3, cu + e * (lw / 2 - 0.35) + 0.3, 0.66, v - ld / 16, v + ld / 16, 0.03, if k % 2 == 0 then "#fdd835" else "#212121", "SmoothPlastic")
			end
		end
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			r:span("LiftRail", cu + c[1] * (lw / 2 + 0.2) - 0.3, cu + c[1] * (lw / 2 + 0.2) + 0.3, 0, cv + c[2] * (ld / 2 + 0.2) - 0.3, cv + c[2] * (ld / 2 + 0.2) + 0.3, H, "#455a64", "Metal")
		end
		for _, e in { -1, 1 } do
			r:span("LiftGlass", cu + e * (lw / 2 + 0.2) - 0.06, cu + e * (lw / 2 + 0.2) + 0.06, 0.65, cv - ld / 2, cv + ld / 2, H - 0.9, "#cfe6f2", "Glass").t = 0.65
		end
		r:span("LiftGlass", cu - lw / 2, cu + lw / 2, 0.65, cv + ld / 2 + 0.14, cv + ld / 2 + 0.26, H - 0.9, "#cfe6f2", "Glass").t = 0.65
		r:span("LiftBeacon", cu - 1, cu + 1, H - 0.5, cv - ld / 2 - 0.3, cv - ld / 2 + 0.3, 0.2, "#ffb300", "Neon").lamp = true
		local spot = r:box("ShowCarSpot", cu, 0.75, cv, 5, 0.1, 13, "#ffffff")
		spot.t = 1
		stage(out, st, "piano", P.piano[1], P.piano[2], math.pi)
		stage(out, st, "round-rug", P.piano[1], P.piano[2], 0, "#d7ccc8")
	elseif P.car then
		stage(out, st, "car-stand", P.car[1], P.car[2], math.pi)
		stage(out, st, "piano", P.piano[1], P.piano[2], math.pi)
		stage(out, st, "round-rug", P.piano[1], P.piano[2], 0, "#d7ccc8")
	end
	local T2, L2 = st.T / 2, st.L / 2
	for _, e in { -1, 1 } do
		stage(out, st, "palm", e * (L2 - 3), T2 - 2.5, 0)
	end
	-- (The extra rooms' pieces are marked: a phone seeing a lived-in top floor from outside leaves
	-- them out, client/HomeView.)
	local first = #out + 1
	extraRooms(out, st, r, P)
	for n = first, #out do
		out[n].extra = true
	end
end

function HomeRooms.inside(st: any): { Piece }
	local out: { Piece } = {}
	local f = st.f
	local L, T = st.L, st.T
	local r = rows(out, st)
	local carpet = CARPET[1 + (f.seed % #CARPET)]
	if Homes.TOP[st.tier] then
		-- One room: its floor and ceiling, and the bathroom suite behind the lift core.
		r:box("FloorFinish", 0, 0, 0, L - 0.6, 0.1, T - 0.6, "#d7ccc8", "Marble", true)
		r:box("Ceiling", 0, H - 0.3, 0, L, 0.3, T, "#fafafa", nil, true)
		local q = HomeTowers.suite(st)
		local s = kit(out, 0, 0, 0, f.seed)
		local a0, a1, b0, b1 = q[1], q[2], q[3], q[4]
		s:span("SuiteWall", a0, a1, 0, b0, b0 + 0.6, H, WALL, nil, true)
		s:span("SuiteWall", a0, a0 + 0.6, 0, b0, b1, H, WALL, nil, true)
		s:span("SuiteWall", a1 - 0.6, a1, 0, b0, b1 - 4, H, WALL, nil, true)
		s:span("SuiteWall", a1 - 0.6, a1, 8, b1 - 4, b1, H - 8, WALL, nil, true)
		s:span("SuiteTile", a0 + 0.6, a1 - 0.6, 0.1, b0 + 0.6, b1, 0.05, TILE, "Marble")
		-- A freestanding bath, twin basins, a rain shower behind glass.
		s:box("Bath", a0 + 4, 0, b0 + 3.2, 6, 2.2, 3.2, "#fafafa", "Marble", true)
		s:box("BathWater", a0 + 4, 1.7, b0 + 3.2, 5.2, 0.3, 2.4, "#80deea", "Glass").t = 0.3
		s:box("Vanity", a1 - 4.5, 0, b0 + 1.6, 7, 3, 2, "#5d4037", "Wood", true)
		s:box("VanityTop", a1 - 4.5, 3, b0 + 1.6, 7.2, 0.25, 2.2, "#eceff1", "Marble")
		s:box("Mirror", a1 - 4.5, 4.4, b0 + 0.65, 6.4, 3.2, 0.1, "#cfd8dc", "Glass").t = 0.1
		-- The toilet between the bath and the vanity.
		local tx = a0 + 9
		s:box("Cistern", tx, 0, b0 + 0.95, 1.8, 3.1, 0.65, "#fafafa", "Marble", true)
		s:pole("ToiletBase", tx, 0.1, b0 + 2, 1.0, 0.9, "#fafafa", "Marble")
		s:pole("ToiletBowl", tx, 1.1, b0 + 2.05, 0.6, 1.3, "#fafafa", "Marble")
		s:pole("ToiletSeat", tx, 1.7, b0 + 2.05, 0.12, 1.35, "#eceff1", "SmoothPlastic")
		s:box("ShowerGlass", a0 + 10.5, 0, b1 - 3.5, 0.15, 8, 5, "#cfe6f2", "Glass").t = 0.6
		s:pole("RainHead", a0 + 12.5, 9.2, b1 - 2, 0.2, 1.6, "#b0bec5", "Metal")
		s:box("RainPipe", a0 + 12.5, 9.4, b1 - 2, 0.15, H - 9.4, 0.15, "#b0bec5", "Metal")
		penthouseRooms(out, st, r)
		-- Out on the terrace: a built-in hot tub, loungers with side tables, an outdoor sofa facing the
		-- view, planters, a parasol and string lights along the rail.
		local tk = kit(out, 0, 0, st.turn + math.pi, f.seed + 1)
		tk.oa, tk.ob = turn(0, T / 2, st.turn)
		local tw = math.min(L - 8, 64)
		local dep = HomeRooms.TERRACE
		local hx = tw / 2 - 7.5
		tk:box("TubDeck", hx, 0, -dep / 2, 9, 1.4, 8, "#8d6e63", "WoodPlanks", true)
		tk:box("TubStep", hx - 5.2, 0, -dep / 2, 1.4, 0.7, 3, "#8d6e63", "WoodPlanks", true)
		tk:box("TubShell", hx, 1.4, -dep / 2, 7.4, 1.3, 6.4, "#eceff1", "Marble", true)
		tk:box("TubWater", hx, 2.2, -dep / 2, 6.6, 0.4, 5.6, "#4dd0e1", "Glass").t = 0.3
		tk:box("TubGlow", hx, 1.9, -dep / 2, 6.2, 0.12, 5.2, "#80deea", "Neon").lamp = true
		for _, e in { -1, 1 } do
			tk:box("TubSeat", hx + e * 2.4, 1.6, -dep / 2, 1.4, 0.5, 5.2, "#cfd8dc", "Marble")
		end
		tk:box("TubTowels", hx - 2.5, 2.7, -dep / 2 + 3.6, 1.6, 0.45, 1, "#fafafa", "SmoothPlastic")
		for i = 1, 4 do
			local x = -tw / 2 + 5 + (i - 1) * 5.2
			tk:box("LoungerFrame", x, 0, -5.6, 2.4, 0.9, 5.6, "#eceff1", "SmoothPlastic", true)
			tk:box("LoungerPad", x, 0.9, -5.9, 2.2, 0.35, 4.6, "#26a69a", "SmoothPlastic")
			tk:box("LoungerBack", x, 0.9, -3.2, 2.2, 1.6, 0.35, "#26a69a", "SmoothPlastic")
			tk:box("LoungerPillow", x, 1.6, -3.7, 1.8, 0.45, 0.8, "#fafafa", "SmoothPlastic")
			if i < 4 then
				tk:pole("SideTable", x + 2.6, 0, -4.4, 1.6, 0.9, "#eceff1", "SmoothPlastic")
				tk:pole("Drink", x + 2.6, 1.6, -4.4, 0.5, 0.25, "#ffb74d", "Glass").t = 0.3
			end
		end
		local px = -tw / 2 + 5 + 4 * 5.2
		tk:pole("ParasolBase", px, 0, -5.6, 0.3, 1.6, "#37474f", "Metal")
		tk:pole("ParasolPole", px, 0.3, -5.6, 6.6, 0.25, "#eceff1", "Metal")
		tk:pole("Parasol", px, 6.9, -5.6, 0.4, 6, "#ffffff", "SmoothPlastic")
		-- The outdoor sofa between the loungers and the tub, backs to the glass.
		local ox = math.max((px + 3.5 + hx - 6) / 2, 9.6) -- (clear of the terrace door)
		if hx - 6 - ox > 4.5 then
			tk:box("OutSofaBase", ox, 0, -2.6, 9, 1.4, 3, "#5d4037", "Wood", true)
			tk:box("OutSofaSeat", ox, 1.4, -2.8, 8.6, 0.5, 2.6, "#f5f1e8", "SmoothPlastic")
			tk:box("OutSofaBack", ox, 1.4, -1.35, 8.6, 1.9, 0.6, "#f5f1e8", "SmoothPlastic")
			for _, e in { -1, 1 } do
				tk:box("OutSofaArm", ox + e * 4.45, 1.4, -2.6, 0.5, 1.2, 3, "#5d4037", "Wood")
				tk:box("Cushion", ox + e * 2.2, 1.9, -1.8, 1.5, 1.3, 0.4, "#ff8a65", "SmoothPlastic")
			end
			tk:box("FireTable", ox, 0, -6.4, 5, 1.6, 2.4, "#455a64", "Slate", true)
			tk:box("FireGlass", ox, 1.6, -6.4, 3.6, 0.1, 1.2, "#263238", "Glass")
			tk:box("Fire", ox, 1.7, -6.4, 3, 0.35, 0.5, "#ff8a3d", "Neon").lamp = true
		end
		for _, e in { -1, 1 } do
			tk:box("Planter", e * (tw / 2 - 1.6), 0, -dep + 2.6, 2.4, 2.2, 4, "#5d4037", "Wood", true)
			tk:ball("Shrub", e * (tw / 2 - 1.6), 2.9, -dep + 2.6, 2.6, "#4f8a33", "SmoothPlastic")
		end
		-- String lights on short posts along the rail (bulbs glow at night).
		local n = math.floor(tw / 3)
		tk:box("LightLine", 0, 5.4, -dep + 0.25, tw - 1, 0.05, 0.05, "#212121", "SmoothPlastic")
		for i = 0, n do
			local x = -tw / 2 + 0.5 + i * (tw - 1) / n
			tk:ball("Festoon", x, 5.1, -dep + 0.25, 0.35, "#ffe082", "Neon").lamp = true
		end
		for _, e in { -1, 1 } do
			tk:box("LightPost", e * (tw / 2 - 0.5), 3.65, -dep + 0.25, 0.15, 1.8, 0.15, "#212121", "Metal")
		end
		-- Ceiling lights in rows, warm.
		local nx, nz = math.max(1, math.floor(L / 24)), math.max(1, math.floor(T / 24))
		for i = 1, nx do
			for j = 1, nz do
				local p = r:box("Downlight", -L / 2 + (i - 0.5) * L / nx, H - 0.4, -T / 2 + (j - 0.5) * T / nz, 1.6, 0.1, 1.6, "#fff3e0", "Neon")
				p.lamp = true
			end
		end
		out[#out].light = { range = 60, brightness = 1.2, colour = "#ffe0b2" }
		return out
	end
	local shape = HomeTowers.SHAPES[st.tier]
	local d = shape.d
	local C = HomeTowers.corridor(T, d)
	local inner = T / 2 - d - 1 -- corridor's flat side (v, for side +1)
	local outer = inner - C -- its other side
	local span = st.span
	local hall = HomeTowers.HALL
	-- The floor everywhere between the rows (the slab under it is the shell's).
	r:span("FloorFinish", -span, span, 0, -outer, outer, 0.1, "#cfc6bb", "Marble", true)
	r:span("HallCeiling", -hall, hall, H - 0.3, -outer, outer, 0.3, "#fafafa", nil, true)
	-- The corridors' trim: a painted dado under a rail, a crown under the ceiling, the doors' casings.
	local dado = shadeOf(WALL, 0.86)
	local rail = "#6d4c33"
	local casing = "#4e342e"
	for _, side in { 1, -1 } do
		local v0, v1 = side * inner, side * outer
		local mid = (v0 + v1) / 2
		-- The corridor: carpet, a ceiling at the lift hall's height (a dropped one crowded the
		-- camera), a recessed light every 10 studs.
		r:span("Carpet", -span, span, 0.1, v0, v1, 0.05, carpet, "SmoothPlastic", true)
		r:span("CorridorCeiling", -span, span, H - 0.3, v0, v1, 0.3, "#fafafa", nil, true)
		local n = math.max(1, math.floor(2 * span / 10))
		for i = 1, n do
			local u = -span + (i - 0.5) * 2 * span / n
			r:box("LightBezel", u, H - 0.42, mid, 2.8, 0.12, 1.8, "#e0e0e0", "Metal")
			local p = r:box("CorridorLight", u, H - 0.5, mid, 2.2, 0.12, 1.2, "#fff8e1", "Neon")
			p.lamp = true
		end
		out[#out].light = { range = 40, brightness = 1, colour = "#ffe7c2" }
		-- The wall opposite the doors (open to the lift hall), dressed: skirting, dado and its rail,
		-- crown.
		for _, e in { -1, 1 } do
			local u0, u1 = e * (hall + 1.2), e * (span - 0.05)
			r:span("CorridorWall", e * hall, e * span, 0, v1, v1 - side * 1, H, WALL, nil, true)
			r:span("Skirting", u0, u1, 0, v1, v1 + side * 0.15, 0.6, TRIM)
			r:span("Dado", u0, u1, 0.6, v1, v1 + side * 0.08, 2.9, dado, "SmoothPlastic")
			r:span("ChairRail", u0, u1, 3.5, v1, v1 + side * 0.2, 0.25, rail, "Wood")
			r:span("Crown", u0, u1, H - 0.6, v1, v1 + side * 0.2, 0.3, TRIM)
			-- The lift hall's way in framed: a cased pier each side and a header over it.
			r:span("HallCasing", e * (hall - 0.4), e * (hall + 1.2), 0, v1 + side * 0.25, v1 - side * 1.25, H - 0.3, TRIM, nil, true)
			-- The corridor's end wall (just proud of the tower's own end wall, so they never fight),
			-- with a fire door under a lit EXIT sign.
			local endU = e * (span - 0.05)
			r:span("CorridorEnd", e * (span - 0.05), e * (span + 0.95), 0, v0, v1, H, WALL, nil, true)
			-- (And the row's end wall, glass to corridor: past it is the tower's corner, nobody's.)
			r:span("RowEnd", e * (span - 0.05), e * (span + 0.95), 0, side * (T / 2 - 0.3), v0, H, WALL, nil, true)
			local function off(dep: number): number
				return endU - e * dep
			end
			r:span("Skirting", off(0), off(0.15), 0, v0 - side * 0.05, v1 + side * 0.05, 0.6, TRIM)
			r:span("Crown", off(0), off(0.2), H - 0.6, v0 - side * 0.05, v1 + side * 0.05, 0.3, TRIM)
			r:span("FireFrame", off(0), off(0.3), 0, mid - 3.4, mid - 3, 8.9, "#455a64", "Metal")
			r:span("FireFrame", off(0), off(0.3), 0, mid + 3, mid + 3.4, 8.9, "#455a64", "Metal")
			r:span("FireFrame", off(0), off(0.3), 8.5, mid - 3.4, mid + 3.4, 0.4, "#455a64", "Metal")
			for _, s in { -1, 1 } do
				local c0, c1 = mid + s * 0.03, mid + s * 3
				r:span("FireDoor", off(0), off(0.2), 0.05, c0, c1, 8.45, "#9e3d32", "Metal", true)
				local g0, g1 = mid + s * 0.9, mid + s * 2.1
				r:span("FireDoorGlass", off(0.2), off(0.24), 5.2, g0, g1, 2.4, "#a9cfe2", "Glass")
				r:span("PushBar", off(0.2), off(0.55), 3.6, mid + s * 0.4, mid + s * 2.6, 0.3, "#cfd8dc", "Metal")
			end
			r:span("ExitBox", off(0), off(0.35), 9.4, mid - 1.4, mid + 1.4, 1, "#eceff1", "SmoothPlastic")
			local sign = r:box("ExitSign", off(0.38), 9.5, mid, 2.4, 0.8, 0.06, "#2e7d32", "Neon")
			sign.ry = (sign.ry or 0) + (if e > 0 then HALF_PI else -HALF_PI)
			sign.text = "EXIT"
			sign.tc = "#ffffff"
		end
		-- Down its long wall, framed prints with a sconce between each two; on the doors' side one print
		-- in each flat's long stretch of wall (corridorArt), and a border on the carpet.
		for _, e in { -1, 1 } do
			local a0, a1 = hall + 4, span - 3
			local m = math.max(1, math.floor((a1 - a0) / 18 + 0.5))
			local step = (a1 - a0) / m
			for i = 1, m do
				corridorArt(r, e * (a0 + (i - 0.5) * step), v1, side, f.seed + i + (if e > 0 then 3 else 0) + (if side > 0 then 1 else 0))
				if i < m then
					local u = e * (a0 + i * step)
					r:span("SconcePlate", u - 0.25, u + 0.25, 5.7, v1, v1 + side * 0.12, 0.9, "#c9a227", "Metal")
					local glow = r:span("Sconce", u - 0.25, u + 0.25, 6.1, v1 + side * 0.15, v1 + side * 0.55, 0.9, "#fff1d6", "Neon")
					glow.lamp = true
				end
			end
		end
		for _, v in { v0 - side * 0.6, v1 + side * 0.6 } do
			r:span("CarpetEdge", -span + 0.1, span - 0.1, 0.15, v - 0.12, v + 0.12, 0.02, "#c8a96a", "SmoothPlastic")
		end
		r:span("HallHeader", -(hall - 0.4), hall - 0.4, 9.6, v1 + side * 0.25, v1 - side * 1.25, H - 9.9, TRIM, nil, true)
		-- Every flat's door wall, its cased door, a number plate and a little light over it; party
		-- walls.
		for _, flat in st.flats do
			if flat.side ~= side then
				continue
			end
			local k = flatKit(out, flat, f.seed + flat.u)
			local x0, x1 = shape.door[1], shape.door[2]
			local fw = d + 1 -- the wall's corridor face
			-- (Up to the frame's jambs, not into them: the wall's end and the jamb's face drew in
			-- the same place, a pale strip down the frame.)
			k:span("FlatWall", -flat.w / 2, x0 - 0.3, 0, d, fw, H, WALL, nil, true)
			k:span("FlatWall", x1 + 0.3, flat.w / 2, 0, d, fw, H, WALL, nil, true)
			k:span("FlatWall", x0 - 0.3, x1 + 0.3, 9, d, fw, H - 9, WALL, nil, true)
			k:span("DoorFrame", x0 - 0.3, x0, 0, d - 0.1, fw + 0.1, 9, "#5d4037", "Wood")
			k:span("DoorFrame", x1, x1 + 0.3, 0, d - 0.1, fw + 0.1, 9, "#5d4037", "Wood")
			k:span("DoorFrame", x0 - 0.3, x1 + 0.3, 8.7, d - 0.1, fw + 0.1, 0.3, "#5d4037", "Wood")
			-- The casing round it on the corridor side, with a little cornice.
			k:span("Architrave", x0 - 0.8, x0 - 0.3, 0, fw, fw + 0.22, 9.5, casing, "Wood")
			k:span("Architrave", x1 + 0.3, x1 + 0.8, 0, fw, fw + 0.22, 9.5, casing, "Wood")
			k:span("Architrave", x0 - 0.3, x1 + 0.3, 9, fw, fw + 0.22, 0.5, casing, "Wood")
			k:span("DoorCornice", x0 - 1, x1 + 1, 9.5, fw, fw + 0.38, 0.25, casing, "Wood")
			local door = k:span("FlatDoor", x0, x1, 0.1, d + 0.35, d + 0.65, 8.6, "#6d4c41", "Wood", true)
			door.slot = flat.slot
			-- (The leaf's panels, kick plate and spy hole swing with it: client/HomeView.)
			local function leaf(p: Piece): Piece
				p.slot = flat.slot
				p.leaf = true
				return p
			end
			local px0, px1 = x0 + 0.55, x1 - 0.55
			leaf(k:span("DoorPanel", px0, px1, 4.9, d + 0.65, d + 0.75, 3.1, "#7b5a4c", "Wood"))
			leaf(k:span("DoorPanel", px0, px1, 1.3, d + 0.65, d + 0.75, 3.1, "#7b5a4c", "Wood"))
			leaf(k:span("KickPlate", x0 + 0.2, x1 - 0.2, 0.25, d + 0.65, d + 0.7, 0.8, "#b8953f", "Metal"))
			leaf(k:box("SpyHole", (x0 + x1) / 2, 6.6, d + 0.78, 0.25, 0.25, 0.08, "#c9a227", "Metal"))
			local handle = k:box("DoorHandle", x1 - 0.6, 3.8, d + 0.82, 0.5, 0.2, 0.34, "#c9a227", "Metal")
			handle.slot = flat.slot
			local plate = k:box("FlatPlate", (x0 + x1) / 2, 9.9, fw + 0.42, 3.2, 1.1, 0.1, "#263238", "Metal")
			plate.ry = (plate.ry or 0) + math.pi
			plate.text = `{f.label}{flat.slot}`
			plate.slot = flat.slot
			k:span("DoorLightPlate", x1 + 1.25, x1 + 1.95, 7.2, fw, fw + 0.08, 1.4, "#c9a227", "Metal")
			local glow = k:box("DoorLight", x1 + 1.6, 7.4, fw + 0.2, 0.5, 1, 0.25, "#fff3e0", "Neon")
			glow.lamp = true
			-- The door wall's skirting, dado, rail and crown either side of the casing.
			-- (Into the party wall's middle where a neighbour's door wall goes on, so the trim runs
			-- unbroken along the corridor; u = flat.u - side * x.)
			local function reach(x: number): number
				return if math.abs(flat.u - side * x) < span - 0.2 then 0.5 else -0.05
			end
			local xa, xb = -flat.w / 2 - reach(-flat.w / 2), flat.w / 2 + reach(flat.w / 2)
			for _, run in { { xa, x0 - 0.8 }, { x1 + 0.8, xb } } do
				if run[2] - run[1] > 0.5 then
					k:span("Skirting", run[1], run[2], 0, fw, fw + 0.15, 0.6, TRIM)
					k:span("Dado", run[1], run[2], 0.6, fw, fw + 0.08, 2.9, dado, "SmoothPlastic")
					k:span("ChairRail", run[1], run[2], 3.5, fw, fw + 0.2, 0.25, rail, "Wood")
				end
			end
			do
				-- (In the longer stretch beside the door, clear of the light by it.)
				local left, right = x0 - 0.8 + flat.w / 2, flat.w / 2 - x1 - 2.4
				local x = if left > right then (-flat.w / 2 + x0 - 0.8) / 2 else (x1 + 2.4 + flat.w / 2) / 2
				if math.max(left, right) > 8 then
					corridorArt(r, flat.u - side * x, v0, -side, f.seed + math.floor(math.abs(flat.u)))
				end
			end
			k:span("Crown", xa, xb, H - 0.6, fw, fw + 0.2, 0.3, TRIM)
			if flat.u < span - flat.w / 2 - 0.1 then
				-- The party wall to the next flat along (in the row frame: on the +v row a flat's own
				-- x runs the other way along the row).
				local u0 = flat.u + flat.w / 2
				r:span("PartyWall", u0, u0 + HomeTowers.WALL, 0, side * (T / 2 - 0.3), side * (T / 2 - d - 1), H, WALL, nil, true)
			end
		end
	end
	-- The lift hall: its side walls between the corridors, a bench, plants, the storey's sign.
	for _, e in { -1, 1 } do
		r:span("HallWall", e * hall, e * (hall + 1), 0, -outer, outer, H, WALL, nil, true)
		r:span("HallTrim", e * (hall - 0.15), e * hall, 0, -outer + 1.3, outer - 1.3, 0.6, TRIM)
	end
	local nl = math.max(1, math.floor(2 * outer / 12))
	for i = 1, nl do
		for _, e in { -1, 1 } do
			local p = r:box("HallLight", e * 6, H - 0.45, -outer + (i - 0.5) * 2 * outer / nl, 1.2, 0.15, 4, "#fff8e1", "Neon")
			p.lamp = true
		end
	end
	out[#out].light = { range = 44, brightness = 0.75, colour = "#ffd9a8" }
	local hk = kit(out, 0, 0, st.turn, f.seed)
	for _, e in { -1, 1 } do
		M.plant(hk, e * (hall - 2), e * (outer - 3), 1.1)
	end
	hallDress(r, st, hall, outer)
	return out
end

-- A framed print on a corridor wall: u along it, v its face, out the way it looks (+-1 along v).
local PRINTS = { { "#5f7a6b", "#e0a84a" }, { "#4f6378", "#d98c5f" }, { "#a5574a", "#e9c46a" }, { "#6b6f4f", "#c9d6df" }, { "#58506b", "#f2b5a0" } }
function corridorArt(r: any, u: number, v: number, out: number, seed: number)
	local c = PRINTS[1 + seed % #PRINTS]
	local s = if seed % 2 == 0 then 1 else -1
	local function layer(name: string, du: number, y: number, w: number, h: number, d0: number, d1: number, color: string, mat: string)
		r:span(name, u + du - w / 2, u + du + w / 2, y, v + out * d0, v + out * d1, h, color, mat)
	end
	layer("ArtFrame", 0, 4.7, 4.6, 3.2, 0, 0.2, "#3b2a20", "Wood")
	layer("ArtCanvas", 0, 4.9, 4.2, 2.8, 0.2, 0.25, "#efe6d6", "SmoothPlastic")
	-- (Hills under a sun, in two colours.)
	layer("ArtStroke", 0, 5.1, 3.8, 0.8, 0.25, 0.29, c[1], "SmoothPlastic")
	layer("ArtStroke", -s * 0.7, 5.9, 2.4, 0.5, 0.25, 0.29, c[1], "SmoothPlastic")
	layer("ArtSun", s * 1.1, 6.5, 0.7, 0.7, 0.25, 0.29, c[2], "SmoothPlastic")
end

-- The lift hall's side walls dressed like a good apartment building's: a painted feature wall
-- over oak wainscot with a rail, framed art lit by a pair of sconces, a console with a lamp and a
-- mirror on one side, a bench and the residents' mailboxes on the other, a runner from the lifts.
-- (Kept within 1.6 of the walls and clear of the way out of the lift, shared/Floors.SPAWN.)
local HALL_PAINT = { "#5f7a6b", "#4f6378", "#7a5c58", "#6b6f4f", "#58506b" }
local OAKW = "#8b6a4a"
function hallDress(r: any, st: any, hall: number, outer: number)
	local paint = HALL_PAINT[1 + (st.f.seed % #HALL_PAINT)]
	local brass = "#c9a227"
	local len = 2 * outer
	for _, e in { -1, 1 } do
		local w = e * hall -- the wall's face
		local function at(dep: number): number
			return w - e * dep
		end
		-- Feature paint, wainscot and its rail, a crown moulding.
		r:box("HallPaint", at(0.05), 0, 0, 0.1, H, len - 0.1, paint, "SmoothPlastic")
		r:box("Wainscot", at(0.12), 0.6, 0, 0.12, 3, len - 0.3, OAKW, "Wood")
		r:box("WainscotRail", at(0.2), 3.55, 0, 0.25, 0.25, len - 0.4, "#6d4c33", "Wood")
		r:box("Crown", at(0.15), H - 0.6, 0, 0.3, 0.3, len - 0.25, TRIM, "SmoothPlastic")
		-- Framed art in the middle, a sconce either side.
		local aw = math.min(5, len * 0.3)
		r:box("ArtFrame", at(0.15), 4.6, 0, 0.2, 3.4, aw + 0.4, "#212121", "Wood")
		local c1 = HALL_PAINT[1 + ((st.f.seed + 2 + (if e > 0 then 1 else 0)) % #HALL_PAINT)]
		r:box("ArtCanvas", at(0.27), 4.8, 0, 0.06, 3, aw, "#efe6d6", "SmoothPlastic")
		r:box("ArtStroke", at(0.31), 5.6, -aw * 0.12, 0.04, 1.2, aw * 0.55, c1, "SmoothPlastic")
		r:ball("ArtSun", at(0.31), 6.4, aw * 0.22, 0.9, "#e0a84a", "SmoothPlastic")
		for _, s in { -1, 1 } do
			local v = s * (aw / 2 + 1.6)
			r:box("SconcePlate", at(0.1), 5.7, v, 0.12, 0.9, 0.5, brass, "Metal")
			local glow = r:box("Sconce", at(0.4), 6.1, v, 0.5, 0.9, 0.5, "#fff1d6", "Neon")
			glow.lamp = true
		end
		local v0 = -e * outer * 0.5
		if e > 0 then
			-- A console with a lamp, a bowl, and a round mirror over it.
			r:box("Console", at(0.7), 2.6, v0, 1.2, 0.25, 4, OAKW, "Wood", true)
			for _, s in { -1, 1 } do
				r:box("ConsoleLeg", at(0.7), 0, v0 + s * 1.8, 0.2, 2.6, 0.2, "#212121", "Metal")
			end
			r:box("ConsoleShelf", at(0.7), 0.6, v0, 1, 0.15, 3.6, OAKW, "Wood")
			r:pole("LampBase", at(0.7), 2.85, v0 - 1.2, 1.1, 0.5, "#eceff1", "Marble")
			local shade = r:pole("LampShade", at(0.7), 3.95, v0 - 1.2, 0.9, 1.1, "#fff3e0", "Neon")
			shade.lamp = true
			r:pole("Bowl", at(0.7), 2.85, v0 + 0.8, 0.35, 1, "#455a64", "Marble")
			r:box("MirrorFrame", at(0.1), 4.3, v0, 0.12, 3.1, 2.7, brass, "Metal")
			r:box("Mirror", at(0.17), 4.45, v0, 0.06, 2.8, 2.4, "#8fa6b2", "Glass")
		else
			-- A bench with a cushion, and the residents' mailboxes beside it.
			r:box("HallBench", at(0.8), 1.2, v0, 1.6, 0.3, 4, OAKW, "Wood", true)
			r:box("BenchCushion", at(0.8), 1.5, v0, 1.4, 0.3, 3.8, "#c8b79e", "SmoothPlastic")
			r:box("BenchBase", at(0.8), 0, v0, 1.2, 1.2, 3.4, "#3e2723", "Wood", true)
			-- (On the bench's far side: towards the middle they hung over the framed art and its sconce.)
			local mv = (if v0 > 0 then 1 else -1) * math.min(math.abs(v0) + 3.8, outer - 1.8)
			r:box("Mailboxes", at(0.25), 3.6, mv, 0.5, 3, 3, "#3e3a36", "Metal")
			for i = 0, 2 do
				for j = 0, 1 do
					r:box("MailDoor", at(0.52), 3.8 + i * 0.95, mv - 0.7 + j * 1.4, 0.05, 0.8, 1.25, "#b8953f", "Metal")
				end
			end
		end
	end
	-- A runner from the lifts, edged.
	r:box("Runner", 0, 0.11, 0, 6, 0.04, len - 1, "#6b2f2f", "SmoothPlastic")
	r:box("RunnerEdge", 0, 0.1, 0, 6.8, 0.04, len - 0.6, "#c8a96a", "SmoothPlastic")
end

-- ---- A flat's room ------------------------------------------------------------------------------

local FLOORS = { "#c8a27a", "#b08968", "#a47551", "#8d6e63", "#d2b48c" }

-- A flat's bathroom fitted out (inside its walls; b: the shape's bath rect, the door on its x1
-- side near z0): a tiled floor and wainscot, tiled shower with a niche, a vanity with a basin and
-- a lit mirror, a toilet, a heated towel rail, a mat, a plant.
local BATH_TILES = { { "#e3e7ea", "#9fb3c1" }, { "#efe6da", "#b49a7c" }, { "#e6ece6", "#7fa08a" }, { "#ece9f2", "#8b86a8" } }
local function bathroom(k: any, b: any, seed: number)
	local pal = BATH_TILES[1 + seed % #BATH_TILES]
	local tile, accent = pal[1], pal[2]
	local x0, x1, z0, z1 = b.x0, b.x1 - 0.5, b.z0 + 0.5, b.z1
	-- Floor: big tiles with grout lines.
	k:span("BathTile", x0, x1, 0.1, z0, z1, 0.05, "#d5d9dc", "Marble")
	for x = x0 + 2, x1 - 0.5, 2 do
		k:span("Grout", x - 0.03, x + 0.03, 0.15, z0, z1, 0.01, "#b0b7bc", "SmoothPlastic")
	end
	for z = z0 + 2, z1 - 0.5, 2 do
		k:span("Grout", x0, x1, 0.15, z - 0.03, z + 0.03, 0.01, "#b0b7bc", "SmoothPlastic")
	end
	-- Wainscot tiles round the room (to y 4.5) and a trim line on top.
	local function wain(n: string, ax0: number, ax1: number, az0: number, az1: number)
		k:span(n, ax0, ax1, 0.1, az0, az1, 4.4, tile, "Marble")
		local tx0, tx1 = if ax1 - ax0 < 0.5 then ax0 - 0.04 else ax0, if ax1 - ax0 < 0.5 then ax1 + 0.04 else ax1
		local tz0, tz1 = if az1 - az0 < 0.5 then az0 - 0.04 else az0, if az1 - az0 < 0.5 then az1 + 0.04 else az1
		k:span("TileTrim", tx0, tx1, 4.5, tz0, tz1, 0.22, accent, "SmoothPlastic")
	end
	wain("Wainscot", x0, x0 + 0.12, z0, z1) -- party wall
	wain("Wainscot", x0, x1, z1 - 0.12, z1) -- back
	wain("Wainscot", x0, x1, z0, z0 + 0.12) -- front
	-- The shower: tiled to the ceiling in the accent colour, a tray, glass with a frame, a niche.
	local sx1, sz0 = x0 + 3.2, z1 - 3.2
	k:span("ShowerTiles", x0, x0 + 0.14, 0.1, sz0, z1, H - 0.4, accent, "Marble")
	k:span("ShowerTiles", x0, sx1, 0.1, z1 - 0.14, z1, H - 0.4, accent, "Marble")
	k:span("ShowerTray", x0 + 0.2, sx1, 0.15, sz0, z1 - 0.15, 0.3, "#fafafa", "Marble")
	k:pole("ShowerDrain", (x0 + sx1) / 2, 0.45, (sz0 + z1) / 2, 0.02, 0.5, "#90a4ae", "Metal")
	k:span("ShowerGlass", sx1, sx1 + 0.15, 0.45, sz0, z1 - 0.15, 7, "#cfe6f2", "Glass").t = 0.6
	k:span("GlassFrame", sx1 - 0.02, sx1 + 0.17, 0.45, sz0 - 0.02, sz0 + 0.15, 7, "#90a4ae", "Metal")
	k:span("GlassFrame", sx1 - 0.02, sx1 + 0.17, 7.45, sz0, z1 - 0.13, 0.12, "#90a4ae", "Metal")
	k:pole("ShowerHead", x0 + 1.7, 7.8, z1 - 1.6, 0.15, 1, "#b0bec5", "Metal")
	k:rod("ShowerArm", x0 + 0.9, 8.02, z1 - 1.6, 1.8, 0.15, "#b0bec5", "Metal")
	k:box("ShowerRiser", x0 + 0.22, 3.6, z1 - 1.6, 0.15, 4.5, 0.15, "#b0bec5", "Metal")
	k:box("ShowerValve", x0 + 0.24, 3.8, z1 - 1.6, 0.2, 0.5, 0.5, "#b0bec5", "Metal")
	k:span("Niche", x0 + 0.6, x0 + 2.6, 5, z1 - 0.3, z1 - 0.14, 1.3, "#5d6b74", "SmoothPlastic")
	k:span("NicheShelf", x0 + 0.63, x0 + 2.57, 5.03, z1 - 0.7, z1 - 0.16, 0.08, "#fafafa", "Marble")
	for i, c in { "#ef9a9a", "#80cbc4", "#fff59d" } do
		k:pole("Bottle", x0 + 0.6 + i * 0.5, 5.08, z1 - 0.45, 0.7 + (i % 2) * 0.2, 0.3, c, "SmoothPlastic")
	end
	-- The vanity on the back wall: a cabinet, a stone top, a bowl, a tap, a lit mirror.
	local vx0, vx1 = math.max(sx1 + 0.4, x1 - 3.4), x1 - 0.2
	local vm = (vx0 + vx1) / 2
	k:span("Vanity", vx0, vx1, 0.4, z1 - 1.9, z1 - 0.12, 2.5, "#6d4c41", "Wood", true)
	k:span("VanityDoor", vx0 + 0.1, vm - 0.05, 0.55, z1 - 1.94, z1 - 1.9, 2.2, "#7b5a4c", "Wood")
	k:span("VanityDoor", vm + 0.05, vx1 - 0.1, 0.55, z1 - 1.94, z1 - 1.9, 2.2, "#7b5a4c", "Wood")
	k:span("VanityTop", vx0 - 0.1, vx1 + 0.1, 2.9, z1 - 2.05, z1 - 0.12, 0.2, "#eceff1", "Marble", true)
	k:pole("BasinBowl", vm, 3.1, z1 - 1.1, 0.4, 1.5, "#fafafa", "Marble")
	k:pole("BasinWater", vm, 3.42, z1 - 1.1, 0.04, 1.2, "#cfe6f2", "Glass").t = 0.4
	k:pole("Tap", vm, 3.1, z1 - 0.35, 0.9, 0.16, "#b0bec5", "Metal")
	k:box("TapSpout", vm, 3.85, z1 - 0.55, 0.14, 0.14, 0.5, "#b0bec5", "Metal")
	k:span("MirrorFrame", vx0 + 0.1, vx1 - 0.1, 4.2, z1 - 0.2, z1 - 0.12, 3, "#37474f", "Metal")
	k:span("BathMirror", vx0 + 0.25, vx1 - 0.25, 4.35, z1 - 0.24, z1 - 0.2, 2.7, "#cfd8dc", "Glass").t = 0.1
	k:span("MirrorLight", vx0 + 0.3, vx1 - 0.3, 7.4, z1 - 0.4, z1 - 0.12, 0.2, "#fff3e0", "Neon").lamp = true
	k:span("Soap", vx1 - 0.7, vx1 - 0.35, 3.1, z1 - 0.6, z1 - 0.3, 0.6, "#a5d6a7", "SmoothPlastic")
	-- The toilet against the front wall, by the party wall.
	local tx = x0 + 1.3
	k:span("Cistern", tx - 0.9, tx + 0.9, 0.1, z0 + 0.12, z0 + 0.8, 3.1, "#fafafa", "Marble", true)
	k:span("CisternLid", tx - 0.95, tx + 0.95, 3.2, z0 + 0.1, z0 + 0.85, 0.15, "#fafafa", "Marble")
	k:box("Flush", tx, 3.35, z0 + 0.45, 0.4, 0.05, 0.3, "#b0bec5", "Metal")
	k:pole("ToiletBase", tx, 0.1, z0 + 1.4, 1.0, 0.9, "#fafafa", "Marble")
	k:pole("ToiletBowl", tx, 1.1, z0 + 1.45, 0.6, 1.3, "#fafafa", "Marble")
	k:pole("ToiletSeat", tx, 1.7, z0 + 1.45, 0.12, 1.35, "#eceff1", "SmoothPlastic")
	k:box("ToiletLid", tx, 1.82, z0 + 0.95, 1.3, 1.5, 0.12, "#eceff1", "SmoothPlastic")
	k:box("RollHolder", x0 + 0.2, 2.6, z0 + 2.6, 0.12, 0.12, 0.7, "#b0bec5", "Metal")
	k:rod("ToiletRoll", x0 + 0.5, 2.6, z0 + 2.6, 0.5, 0.55, "#fafafa", "SmoothPlastic")
	-- A towel over the shower glass, a mat, a little plant on the vanity.
	k:box("Towel", sx1 + 0.075, 6.3, sz0 + 1.2, 0.55, 1.4, 1.3, accent, "SmoothPlastic")
	k:span("BathMat", vx0, vx1, 0.15, z1 - 4.2, z1 - 2.4, 0.06, accent, "SmoothPlastic")
	k:pole("PlantPot", vx0 + 0.45, 3.1, z1 - 0.5, 0.6, 0.5, "#eceff1", "SmoothPlastic")
	k:ball("Plant", vx0 + 0.45, 3.95, z1 - 0.5, 0.75, "#5b8c5a", "SmoothPlastic")
	-- A downlight.
	k:pole("BathLight", (x0 + x1) / 2, H - 0.45, (z0 + z1) / 2 - 1, 0.12, 1, "#fff3e0", "Neon").lamp = true
end

-- One flat's room. lit: someone's home (lights on, the room finished); otherwise only its floor and
-- dim walls, for flats nobody is in.
-- ---- Over the shops (shared/HomeStreet) ----------------------------------------------------------

local STOREY = HomeTowers.STOREY -- (the shops' buildings' storeys are the towers' too: 14)

-- Pieces added to `out` since `from`, lifted dy (a kit draws from its floor at y 0).
local function lift(out: { Piece }, from: number, dy: number)
	for i = from + 1, #out do
		out[i].y += dy
	end
end

-- A built-in piece of furniture (shared/HomeFurniture) at (x, z) in a flat's frame, turned r
-- quarter turns, dy up.
local function builtIn(out: { Piece }, id: string, x: number, z: number, r: number, dy: number, colour: string?)
	local it = Homes.item(id)
	if not it then
		return
	end
	local from = #out
	local k = kit(out, x, z, r * HALF_PI, 1)
	HomeFurniture.draw(k, it, if it.tint then (colour or Homes.PAINT[11]) else nil)
	lift(out, from, dy)
end

-- One flight of stairs in a rect: steps from y0 up a storey, rising towards +z (up = 1) or -z
-- (up = -1), a stringer wall on the x0 side, a handrail on posts and an invisible ramp to walk on.
local function flight(k: any, q: any, y0: number, up: number, tread: string, stringer: string)
	local n = 14
	local run = (q.z1 - q.z0) / n
	local rise = STOREY / n
	for i = 1, n do
		local z0 = if up > 0 then q.z0 + (i - 1) * run else q.z1 - i * run
		k:span("Step", q.x0 + 0.4, q.x1, y0 + (i - 1) * rise, z0, z0 + run, rise, tread, "WoodPlanks")
		k:span("StepNose", q.x0 + 0.4, q.x1, y0 + i * rise - 0.08, if up > 0 then z0 - 0.06 else z0 + run - 0.04, if up > 0 then z0 + 0.04 else z0 + run + 0.06, 0.1, "#3e2723", "Wood")
	end
	-- (The stringer: a thin wall under the steps' open side, stepped like them.)
	for i = 1, n, 2 do
		local z0 = if up > 0 then q.z0 + (i - 1) * run else q.z1 - (i + 1) * run
		k:span("Stringer", q.x0, q.x0 + 0.4, y0, z0, z0 + run * 2, (i + 1) * rise, stringer, "SmoothPlastic")
	end
	-- Handrail: posts at the open side and a rail along their tops.
	for i = 0, n, 3 do
		local z = if up > 0 then q.z0 + i * run else q.z1 - i * run
		k:pole("RailPost", q.x0 + 0.2, y0 + i * rise, z, 3.4, 0.18, "#263238", "Metal")
	end
	local len = math.sqrt((q.z1 - q.z0) ^ 2 + STOREY ^ 2)
	local ang = math.atan(STOREY / (q.z1 - q.z0))
	local rail = k:box("Handrail", q.x0 + 0.2, y0 + STOREY / 2 + 3.4 - 0.1, (q.z0 + q.z1) / 2, len, 0.2, 0.25, "#3e2723", "Wood")
	rail.ry += HALF_PI
	rail.rz = -up * ang
	-- (Walked on, not the steps: a smooth slope under them.)
	local ramp = k:box("StairRamp", (q.x0 + q.x1) / 2 + 0.2, y0 + STOREY / 2 - 0.35, (q.z0 + q.z1) / 2, len, 0.5, q.x1 - q.x0 - 0.4, "#ffffff", nil, true)
	ramp.ry += HALF_PI
	ramp.rz = -up * ang
	ramp.t = 1
end

-- A floor slab at height y over the flat, with holes (rects) left open.
local function slab(k: any, w: number, d: number, y: number, holes: { any }, top: string, m: string?)
	-- (Cut into strips across x at each hole's edges, each strip solid but where a hole covers it.)
	local xs = { -w / 2, w / 2 }
	for _, h in holes do
		table.insert(xs, h.x0)
		table.insert(xs, h.x1)
	end
	table.sort(xs)
	for i = 1, #xs - 1 do
		local a, b = xs[i], xs[i + 1]
		if b - a < 0.05 then
			continue
		end
		local mid = (a + b) / 2
		local cuts = {}
		for _, h in holes do
			if mid > h.x0 and mid < h.x1 then
				table.insert(cuts, { h.z0, h.z1 })
			end
		end
		table.sort(cuts, function(p, q)
			return p[1] < q[1]
		end)
		local z = 0
		for _, c in cuts do
			if c[1] - z > 0.05 then
				k:span("UpperFloor", a, b, y, z, c[1], 2, "#fafafa", nil, true)
				k:span("UpperFinish", a, b, y + 2, z, c[1], 0.1, top, m)
			end
			z = math.max(z, c[2])
		end
		if d - z > 0.05 then
			k:span("UpperFloor", a, b, y, z, d, 2, "#fafafa", nil, true)
			k:span("UpperFinish", a, b, y + 2, z, d, 0.1, top, m)
		end
	end
end

-- A guard rail along x = x0 from z0 to z1 at height y (round a stairwell).
local function guard(k: any, x: number, z0: number, z1: number, y: number)
	k:span("GuardRail", x - 0.12, x + 0.12, y + 3.3, z0, z1, 0.2, "#3e2723", "Wood")
	k:span("GuardGlass", x - 0.05, x + 0.05, y + 0.2, z0, z1, 3.1, "#cfe6f2", "Glass").t = 0.55
	for z = z0, z1, 3 do
		k:pole("GuardPost", x, y, z, 3.4, 0.16, "#263238", "Metal")
	end
end

-- The walls of a built-in storey dy up (paint, skirting, cornice), a light and its ceiling.
local function upperRoom(k: any, out: { Piece }, w: number, d: number, dy: number, paint: string, feature: string, holes: { any })
	local from = #out
	wallRun(k, "back", -w / 2, w / 2, w, d, paint)
	wallRun(k, "left", 0.4, d, w, d, feature)
	wallRun(k, "right", 0.4, d, w, d, paint)
	lift(out, from, dy)
	local brass = "#c9a227"
	for _, x in { -w / 4, w / 6 } do
		k:pole("CeilingRose", x, dy + H - 0.45, d / 2, 0.15, 0.7, brass, "Metal")
		k:pole("PendantCord", x, dy + H - 2.1, d / 2, 1.7, 0.08, "#212121")
		k:pole("PendantShade", x, dy + H - 2.85, d / 2, 0.8, 1.7, brass, "Metal")
		local bulb = k:ball("PendantBulb", x, dy + H - 2.95, d / 2, 0.6, "#fff3e0", "Neon")
		bulb.lamp = true
	end
	-- (Its ceiling: under the next storey's slab, or the roof's.)
	local _ = holes
end

-- What only the flats over shops have: their look's built-ins (shelves, beams, neon), and the
-- duplex's and townhouse's stairs and built-in storeys over the furnished one.
local function streetExtras(out: { Piece }, k: any, shape: any, w: number, d: number, seed: number)
	local look = shape.style
	local paint = STYLES[look] and STYLES[look].paints[1] or PAINTS[1]
	local feature = STYLES[look] and STYLES[look].features[1 + math.floor(k:r(22) * #STYLES[look].features)] or FEATURES[1]
	if look == "cafe" then
		-- Open shelves over the kitchenette, jars and mugs on them; plants hanging by the glass.
		local k0, k1 = shape.kitchen[1], shape.kitchen[2]
		for i, y in { 7.2, 8.9 } do
			k:span("Shelf", k0 + 0.3, k1 - 0.3, y, d - 1.1, d - 0.05, 0.18, "#8d6e63", "Wood")
			for x = k0 + 0.9, k1 - 0.9, 1.2 do
				local r = k:r(40 + i * 10 + math.floor(x * 3))
				if r < 0.45 then
					k:pole("Jar", x, y + 0.18, d - 0.6, 0.9, 0.55, "#e3f2fd", "Glass").t = 0.3
					k:pole("JarLid", x, y + 1.08, d - 0.6, 0.12, 0.6, "#a1887f", "Wood")
				elseif r < 0.8 then
					k:pole("Mug", x, y + 0.18, d - 0.6, 0.6, 0.45, if r < 0.6 then "#f4f1ec" else "#c06c4c", "SmoothPlastic")
				end
			end
		end
		for _, x in { -w / 2 + 4, w / 2 - 4 } do
			k:pole("PlantHook", x, H - 2.4, 1.8, 2.1, 0.06, "#5d4037")
			k:pole("HangingPot", x, H - 3.4, 1.8, 1.0, 1.3, "#d7ccc8", "SmoothPlastic")
			for j = 0, 4 do
				local a = j * 1.257
				k:ball("Trailing", x + math.cos(a) * 0.55, H - 3.3 - (j % 2) * 0.6, 1.8 + math.sin(a) * 0.55, 0.7, if j % 2 == 0 then "#4f7a3a" else "#6b8f47", "SmoothPlastic")
			end
		end
	elseif look == "market" then
		-- A warehouse ceiling: steel beams across, a round duct along it, cage lamps.
		for x = -w / 2 + 3, w / 2 - 2, 5 do
			k:span("BeamWeb", x - 0.12, x + 0.12, H - 1.5, 0, d, 1.2, "#37474f", "Metal")
			k:span("BeamFlange", x - 0.5, x + 0.5, H - 1.6, 0, d, 0.12, "#37474f", "Metal")
		end
		local duct = k:rod("Duct", w / 2 - 3, H - 1.4, d / 2, d - 1, 1.2, "#b0bec5", "Metal")
		duct.ry = (duct.ry or 0) + HALF_PI
		for z = 3, d - 3, 6 do
			k:rod("DuctBand", w / 2 - 3, H - 1.4, z, 0.25, 1.3, "#78909c", "Metal").ry += HALF_PI
		end
	elseif look == "neon" then
		-- Neon coves round the ceiling, pink one side and cyan the other, and a ring over the room.
		local pink, cyan = "#ff4fa3", "#36e6ff"
		k:box("NeonCove", -w / 2 + 0.15, H - 0.9, d / 2, 0.12, 0.12, d - 1, pink, "Neon").lamp = true
		k:box("NeonCove", w / 2 - 0.15, H - 0.9, d / 2, 0.12, 0.12, d - 1, cyan, "Neon").lamp = true
		k:box("NeonCove", 0, H - 0.9, d - 0.15, w - 1, 0.12, 0.12, pink, "Neon").lamp = true
		for i = 0, 15 do
			local a = i * math.pi / 8
			local seg = k:box("NeonRing", math.cos(a) * 3, H - 1.2, d / 2 - 2 + math.sin(a) * 3, 1.25, 0.14, 0.14, if i % 2 == 0 then cyan else pink, "Neon")
			seg.ry += -a + HALF_PI
			seg.lamp = true
		end
	end
	local q = shape.stairs
	if not q then
		return
	end
	local floors = if look == "townhouse" then 3 else 2
	local tread = if look == "townhouse" then "#5d4037" else "#d7ccc8"
	flight(k, q, 0, 1, tread, paint)
	-- The storey over it: its slab (open over the stairs), a glass guard round the stairwell.
	local q2 = { x0 = q.x0 - 4.6, x1 = q.x0 - 0.1, z0 = q.z0, z1 = q.z1 }
	slab(k, w, d, STOREY - 2, { q }, if look == "townhouse" then "#6d4c41" else "#e8e1d6", if look == "townhouse" then "WoodPlanks" else "Marble")
	guard(k, q.x0, q.z0, q.z1, STOREY)
	guard(k, q.x0 + (q.x1 - q.x0) / 2, q.z0, q.z0 + 0.3, STOREY)
	upperRoom(k, out, w, d, STOREY, paint, feature, { q })
	-- The bedroom up there: a king bed against the back wall, nightstands, lamps, a rug, a chair
	-- by the glass, the wardrobe on the left wall.
	local bx = if floors == 3 then -1 else 0
	-- A bathroom up here too, in the back-left corner (as the one downstairs: its walls, a door
	-- on its right, tiles, a shower, a basin, a toilet).
	do
		local from = #out
		local b = { x0 = -w / 2, x1 = -w / 2 + 6.5, z0 = d - 7, z1 = d }
		k:span("BathWall", b.x1 - 0.5, b.x1, 0, b.z0 + 4, b.z1, H, paint, nil, true)
		k:span("BathWall", b.x1 - 0.5, b.x1, 8.5, b.z0, b.z0 + 4, H - 8.5, paint, nil, true)
		k:span("BathWall", b.x0, b.x1, 0, b.z0, b.z0 + 0.5, H, paint, nil, true)
		k:span("BathDoor", b.x1 - 0.4, b.x1 - 0.1, 0.1, b.z0 + 0.5, b.z0 + 3.9, 8.3, "#eceff1", "Wood")
		bathroom(k, b, seed + 5)
		lift(out, from, STOREY)
	end
	builtIn(out, "round-rug", bx, d - 9, 0, STOREY, Homes.PAINT[13])
	builtIn(out, "king-bed", bx, d - 5.2, 0, STOREY, Homes.PAINT[12])
	builtIn(out, "nightstand", bx - 6.2, d - 1.6, 0, STOREY)
	builtIn(out, "nightstand", bx + 6.2, d - 1.6, 0, STOREY)
	builtIn(out, "wardrobe", -w / 2 + 1.2, 8, 1, STOREY)
	builtIn(out, "armchair", bx + 4, 3.5, 0, STOREY, Homes.PAINT[2])
	builtIn(out, "floor-lamp", bx + 6, 2.5, 0, STOREY, Homes.PAINT[1])
	builtIn(out, "plant", -w / 2 + 2, 2, 0, STOREY)
	-- (Wide enough since 2026-12-21: a reading corner past the bed, between it and the stairs.)
	local function nook(c: number, dy: number)
		builtIn(out, "rug", c, d - 8, 0, dy, Homes.PAINT[9])
		builtIn(out, "armchair", c - 3.5, d - 8, 3, dy, Homes.PAINT[5])
		builtIn(out, "armchair", c + 3.5, d - 8, 1, dy, Homes.PAINT[5])
		builtIn(out, "side-table", c, d - 8, 0, dy)
		builtIn(out, "floor-lamp", c - 6, d - 4, 0, dy, Homes.PAINT[1])
	end
	if w >= 50 then
		nook(if floors == 3 then 13 else 14.5, STOREY)
	end
	if floors == 2 then
		-- The roof over the duplex's upper storey.
		slab(k, w, d, 2 * STOREY - 2, {}, "#fafafa")
		return
	end
	-- The townhouse's third storey: up a second flight beside the first, the study at the top.
	flight(k, q2, STOREY, -1, tread, paint)
	slab(k, w, d, 2 * STOREY - 2, { q, q2 }, "#6d4c41", "WoodPlanks")
	-- (Its ceiling over the first stairwell: the third storey's floor is solid there.)
	guard(k, q2.x0, q2.z0, q2.z1, 2 * STOREY)
	upperRoom(k, out, w, d, 2 * STOREY, paint, feature, { q2 })
	builtIn(out, "bookcase", -8, d - 1, 2, 2 * STOREY)
	builtIn(out, "bookcase", -2.5, d - 1, 2, 2 * STOREY)
	builtIn(out, "desk", -8, 3, 2, 2 * STOREY)
	builtIn(out, "gaming-chair", -8, 5.4, 0, 2 * STOREY, Homes.PAINT[2])
	builtIn(out, "armchair", -13, 10, 1, 2 * STOREY, Homes.PAINT[6])
	builtIn(out, "side-table", -13, 13.5, 0, 2 * STOREY)
	builtIn(out, "rug", -6, 11, 0, 2 * STOREY, Homes.PAINT[10])
	builtIn(out, "plant", 2, 2, 0, 2 * STOREY)
	if w >= 50 then
		nook(12, 2 * STOREY)
	end
	slab(k, w, d, 3 * STOREY - 2, {}, "#fafafa")
	local _ = seed
end
HomeRooms.streetExtras = streetExtras

function HomeRooms.flat(st: any, flat: any, lit: boolean): { Piece }
	local out: { Piece } = {}
	local f = st.f
	if Homes.TOP[flat.tier] then
		return out -- (its room is the whole storey: inside())
	end
	local shape = HomeTowers.SHAPES[flat.tier]
	local w, d = flat.w, flat.d
	local k = flatKit(out, flat, f.seed * 7 + math.floor(flat.u))
	local wood = FLOORS[1 + math.floor(k:r(1) * #FLOORS)]
	local look = shape.style and STYLES[shape.style]
	k:box("FlatFloor", 0, 0, d / 2, w, 0.1, d - 0.2, if look then look.floor[1] else wood, if look then look.floor[2] else "WoodPlanks", true)
	if shape.stairs then
		-- (Open over the stairs up: the storey over it is streetExtras'.)
		local q = shape.stairs
		k:span("FlatCeiling", -w / 2, q.x0, H - 0.3, 0, d, 0.3, "#fafafa", nil, true)
		k:span("FlatCeiling", q.x0, w / 2, H - 0.3, 0, q.z0, 0.3, "#fafafa", nil, true)
		k:span("FlatCeiling", q.x0, w / 2, H - 0.3, q.z1, d, 0.3, "#fafafa", nil, true)
	else
		k:box("FlatCeiling", 0, H - 0.3, d / 2, w, 0.3, d, "#fafafa", nil, true)
	end
	if not lit then
		return out
	end
	-- Pendant lights: a ceiling rose, a cord, a shade and its bulb.
	local brass = if k:r(9) < 0.5 then "#c9a227" else "#263238"
	for i, x in { -w / 4, w / 4 } do
		local z = d / 2 - 1
		k:pole("CeilingRose", x, H - 0.45, z, 0.15, 0.7, brass, "Metal")
		k:pole("PendantCord", x, H - 2.1, z, 1.7, 0.08, "#212121")
		k:pole("PendantShade", x, H - 2.85, z, 0.8, 1.7, brass, "Metal")
		local bulb = k:ball("PendantBulb", x, H - 2.95, z, 0.6, "#fff3e0", "Neon")
		bulb.lamp = true
		if i == 1 then
			bulb.light = { range = 32, brightness = 1.1, colour = "#ffe0b2" }
		end
	end
	dress(k, shape, w, d)
	-- The bathroom: walls, a door, tiles, a shower, a basin.
	local b = shape.bath
	if b then
		k:span("BathWall", b.x1 - 0.5, b.x1, 0, b.z0 + 4, b.z1, H, WALL, nil, true)
		k:span("BathWall", b.x1 - 0.5, b.x1, 8.5, b.z0, b.z0 + 4, H - 8.5, WALL, nil, true)
		k:span("BathWall", b.x0, b.x1, 0, b.z0, b.z0 + 0.5, H, WALL, nil, true)
		k:span("BathDoor", b.x1 - 0.4, b.x1 - 0.1, 0.1, b.z0 + 0.5, b.z0 + 3.9, 8.3, "#eceff1", "Wood")
		bathroom(k, b, f.seed + math.floor(flat.u))
	end
	-- The bedroom wall, with its doorway.
	local p = shape.part
	if p then
		local g = shape.gap :: { number }
		k:span("InnerWall", p.x0, p.x1, 0, 0.3, g[1], H, WALL, nil, true)
		k:span("InnerWall", p.x0, p.x1, 0, g[2], p.z1, H, WALL, nil, true)
		k:span("InnerWall", p.x0, p.x1, 8.5, g[1], g[2], H - 8.5, WALL, nil, true)
	end
	-- A coat hook and a mat by the front door; a little kitchen-ette shelf over the counter space.
	local x0, x1 = shape.door[1], shape.door[2]
	k:span("DoorMat", x0 + 0.3, x1 - 0.3, 0.1, d - 2.6, d - 0.3, 0.05, "#795548", "SmoothPlastic")
	if flat.street then
		-- Over a shop: the door to the stairs down to the street (client/HomeStreetView's way out),
		-- and the flat's own built-ins.
		k:span("StreetDoorFrame", x0 - 0.3, x1 + 0.3, 0, d - 0.1, d + 0.5, 8.9, "#5d4037", "Wood")
		k:span("StreetDoor", x0 + 0.1, x1 - 0.1, 0.1, d - 0.25, d - 0.05, 8.5, "#6d4c41", "Wood", true)
		k:pole("StreetDoorKnob", x1 - 0.6, 4, d - 0.35, 0.3, 0.3, "#c9a227", "Metal")
		streetExtras(out, k, shape, w, d, f.seed)
	end
	return out
end

-- A storey nobody's near enough to see into: each flat a room-deep backdrop (its back wall, party
-- walls, floor), so its glass never looks straight through the tower. Some have their blinds down;
-- after dark about a third have a light on (pieces with .night: client/HomeView lights them).
function HomeRooms.dim(st: any): { Piece }
	local out: { Piece } = {}
	local f = st.f
	local tones = { "#e8e0d4", "#d9d2c5", "#efe9df", "#d4cabb" }
	for i, flat in st.flats do
		local k = flatKit(out, flat, f.seed * 3 + i)
		local w, d = flat.w, flat.d
		if Homes.TOP[flat.tier] then
			k:box("DimFloor", 0, 0, d / 2, w - 1, 0.1, d - 1, "#cbbfb3", "Marble")
			k:box("DimWall", 0, 0, d / 2, w * 0.5, H, 1, tones[1], nil)
			k:box("DimLight", 0, H - 0.4, d / 2 - 6, w * 0.4, 0.1, 2, "#fff3e0", "SmoothPlastic").night = true
			continue
		end
		local tone = tones[1 + math.floor(k:r(1) * #tones)]
		k:box("DimFloor", 0, 0, d / 2, w, 0.1, d, "#b9a48c", "WoodPlanks")
		k:box("DimWall", 0, 0, d - 0.5, w, H, 1, tone, nil)
		k:box("DimSide", w / 2 + 0.5, 0, d / 2, 1, H, d, tone, nil)
		if k:r(2) < 0.3 then
			k:box("Blind", 0, H - 0.3 - 6, 0.9, w - 1, 6, 0.1, if k:r(3) < 0.5 then "#f5f0e6" else "#cfc6b8", "SmoothPlastic")
		end
		if k:r(4) < 0.35 then
			k:box("DimLight", (k:r(5) - 0.5) * w * 0.5, H - 0.4, d / 2, 3, 0.1, 3, "#fff3e0", "SmoothPlastic").night = true
		end
	end
	return out
end

-- The tower's two sides past the rows' ends (u = ±L / 2) on loft and apartment storeys: in the
-- floor frame, { a, b, w (along a), d (along b) } for client/HomeView's dressed panels.
function HomeRooms.sides(st: any): { { number } }
	local out = {}
	for _, e in { -1, 1 } do
		local a, b = turn(e * (st.L / 2 - 0.5), 0, st.turn)
		local across = math.abs(math.sin(st.turn)) > 0.5
		table.insert(out, { a, b, if across then st.T else 1, if across then 1 else st.T })
	end
	return out
end

return HomeRooms
