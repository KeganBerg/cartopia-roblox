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
local Interiors = shared("Interiors")
local M = Interiors.make

local HomeRooms = {}

type Piece = { [string]: any }

local H = HomeTowers.H
local SLAB = 2 -- slab under each storey (its top the storey's floor)
local HALF_PI = math.pi / 2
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

-- ---- Outside ------------------------------------------------------------------------------------

-- A run of glass across x0..x1 at the glass line (z = 0 of a flat frame), with mullions and a sill,
-- leaving the balcony door's gap (and its door slid aside).
local function glazing(k: any, x0: number, x1: number, slide: { number }?, lite: boolean?)
	if lite then
		-- (Far off: one pane with its frame, the door's frame as two mullions.)
		k:box("Glass", (x0 + x1) / 2, 0, 0.2, x1 - x0, H, 0.3, GLASS, "Glass", true).t = 0.55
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
		k:box("Glass", (a + b) / 2, 0, 0.2, b - a, H, 0.3, GLASS, "Glass", true).t = 0.55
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
		k:box("Transom", (slide[1] + slide[2]) / 2, 9, 0.2, slide[2] - slide[1], H - 9, 0.3, GLASS, "Glass", true).t = 0.55
		local dw = slide[2] - slide[1]
		k:box("SlideDoor", slide[2] + dw / 2 - 0.2, 0, 0.75, dw, 8.6, 0.2, GLASS, "Glass").t = 0.5
		k:box("SlideRail", slide[2] + dw / 2 - 0.2, 8.5, 0.75, dw + 0.2, 0.15, 0.3, FRAME, "Metal")
	else
		pane(x0, x1)
	end
	-- A sill and a head rail along the whole run.
	k:box("Sill", (x0 + x1) / 2, 0, 0.45, x1 - x0, 0.3, 0.6, FRAME, "Metal")
	k:box("Head", (x0 + x1) / 2, H - 0.4, 0.45, x1 - x0, 0.4, 0.6, FRAME, "Metal")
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
	k:box("BalconyEdge", cx, -1.3, -dep + 0.15, w + 0.1, 0.3, 0.3, FRAME, "Metal")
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
		k:ball("Shrub", x0 + 1.4, 2.1, -dep + 1.4, 2.1, if (k0 % 2) == 0 then "#4f8a33" else "#6b9b37", "Grass")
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
	if st.tier == "penthouse" then
		-- Glass right round, with a deep terrace on the +v side.
		for _, side in { 1, -1 } do
			local k = kit(out, 0, 0, st.turn + (if side == 1 then math.pi else 0), f.seed + side)
			-- (In this frame the glass is at z = -T / 2: move the origin there.)
			local oa, ob = turn(0, side * T / 2, st.turn)
			k.oa, k.ob = oa, ob
			glazing(k, -L / 2 + 0.5, L / 2 - 0.5, if side == 1 then { -4, 4 } else nil, lite)
			if side == 1 then
				local tw = math.min(L - 8, 64)
				balcony(k, -tw / 2, tw / 2, 7, colour, f.seed, lite)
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
		local v0, v1 = side * T / 2, side * (T / 2 - shape.d - 1 - HomeTowers.CORRIDOR - 1)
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

function HomeRooms.inside(st: any): { Piece }
	local out: { Piece } = {}
	local f = st.f
	local L, T = st.L, st.T
	local r = rows(out, st)
	local carpet = CARPET[1 + (f.seed % #CARPET)]
	if st.tier == "penthouse" then
		-- One room: its floor and ceiling, and the bathroom suite behind the lift core.
		r:box("FloorFinish", 0, 0, 0, L - 0.6, 0.1, T - 0.6, "#d7ccc8", "Marble", true)
		r:box("Ceiling", 0, H - 0.3, 0, L, 0.3, T, "#fafafa")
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
		s:box("ShowerGlass", a0 + 10.5, 0, b1 - 3.5, 0.15, 8, 5, "#cfe6f2", "Glass").t = 0.6
		s:pole("RainHead", a0 + 12.5, 9.2, b1 - 2, 0.2, 1.6, "#b0bec5", "Metal")
		s:box("RainPipe", a0 + 12.5, 9.4, b1 - 2, 0.15, H - 9.4, 0.15, "#b0bec5", "Metal")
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
	local C = HomeTowers.CORRIDOR
	local inner = T / 2 - d - 1 -- corridor's flat side (v, for side +1)
	local outer = inner - C -- its other side
	local span = st.span
	local hall = HomeTowers.HALL
	-- The floor everywhere between the rows (the slab under it is the shell's).
	r:span("FloorFinish", -span, span, 0, -outer, outer, 0.1, "#cfc6bb", "Marble", true)
	r:span("HallCeiling", -hall, hall, H - 0.3, -outer, outer, 0.3, "#fafafa")
	for _, side in { 1, -1 } do
		local v0, v1 = side * inner, side * outer
		-- The corridor: carpet, ceiling, a light every 10 studs, the wall opposite the doors (open to
		-- the lift hall), skirting.
		r:span("Carpet", -span, span, 0.1, v0, v1, 0.05, carpet, "Fabric", true)
		r:span("CorridorCeiling", -span, span, H - 2.3, v0, v1, 0.3, "#fafafa")
		local n = math.max(1, math.floor(2 * span / 10))
		for i = 1, n do
			local p = r:box("CorridorLight", -span + (i - 0.5) * 2 * span / n, H - 2.45, (v0 + v1) / 2, 2.2, 0.15, 1.2, "#fff8e1", "Neon")
			p.lamp = true
		end
		out[#out].light = { range = 40, brightness = 1, colour = "#ffe7c2" }
		for _, e in { -1, 1 } do
			local u0, u1 = e * hall, e * span
			r:span("CorridorWall", u0, u1, 0, v1, v1 - side * 1, H, WALL, nil, true)
			r:span("Skirting", u0, u1, 0, v1, v1 + side * 0.15, 0.6, TRIM)
			-- The corridor's end wall, with a window-less panel and a fire exit sign.
			r:span("CorridorEnd", e * (span + 0.5) - 0.5, e * (span + 0.5) + 0.5, 0, v0, v1, H, WALL, nil, true)
			local sign = r:box("ExitSign", e * (span - 0.2), 8.2, (v0 + v1) / 2, 0.2, 0.8, 2.4, "#2e7d32", "Neon")
			sign.ry = (sign.ry or 0) + (if e > 0 then HALF_PI else -HALF_PI)
			sign.text = "EXIT"
			sign.tc = "#ffffff"
		end
		-- Every flat's door wall, its door, a number plate and a little light over it; party walls.
		for _, flat in st.flats do
			if flat.side ~= side then
				continue
			end
			local k = flatKit(out, flat, f.seed + flat.u)
			local x0, x1 = shape.door[1], shape.door[2]
			k:span("FlatWall", -flat.w / 2, x0, 0, d, d + 1, H, WALL, nil, true)
			k:span("FlatWall", x1, flat.w / 2, 0, d, d + 1, H, WALL, nil, true)
			k:span("FlatWall", x0, x1, 9, d, d + 1, H - 9, WALL, nil, true)
			k:span("DoorFrame", x0 - 0.3, x0, 0, d - 0.1, d + 1.1, 9, "#5d4037", "Wood")
			k:span("DoorFrame", x1, x1 + 0.3, 0, d - 0.1, d + 1.1, 9, "#5d4037", "Wood")
			k:span("DoorFrame", x0 - 0.3, x1 + 0.3, 8.7, d - 0.1, d + 1.1, 0.3, "#5d4037", "Wood")
			local door = k:span("FlatDoor", x0, x1, 0.1, d + 0.35, d + 0.65, 8.6, "#6d4c41", "Wood", true)
			door.slot = flat.slot
			local handle = k:box("DoorHandle", x1 - 0.6, 3.8, d + 0.95, 0.5, 0.2, 0.3, "#c9a227", "Metal")
			handle.slot = flat.slot
			local plate = k:box("FlatPlate", (x0 + x1) / 2, 9.3, d + 1.06, 3.2, 1.1, 0.1, "#263238", "Metal")
			plate.ry = (plate.ry or 0) + math.pi
			plate.text = `{f.label}{flat.slot}`
			plate.slot = flat.slot
			local glow = k:box("DoorLight", x1 + 1.6, 7.4, d + 1.1, 0.7, 1, 0.25, "#fff3e0", "Neon")
			glow.lamp = true
			if flat.u < span - flat.w / 2 - 0.1 then
				-- The party wall to the next flat along.
				k:span("PartyWall", flat.w / 2, flat.w / 2 + 1, 0, 0.3, d + 1, H, WALL, nil, true)
			end
		end
	end
	-- The lift hall: its side walls between the corridors, a bench, plants, the storey's sign.
	for _, e in { -1, 1 } do
		r:span("HallWall", e * hall, e * (hall + 1), 0, -outer, outer, H, WALL, nil, true)
		r:span("HallTrim", e * hall, e * (hall + 0.15), 0, -outer, outer, 0.6, TRIM)
	end
	local nl = math.max(1, math.floor(2 * outer / 12))
	for i = 1, nl do
		for _, e in { -1, 1 } do
			local p = r:box("HallLight", e * 6, H - 0.45, -outer + (i - 0.5) * 2 * outer / nl, 1.2, 0.15, 4, "#fff8e1", "Neon")
			p.lamp = true
		end
	end
	out[#out].light = { range = 50, brightness = 1.2, colour = "#ffe7c2" }
	local hk = kit(out, 0, 0, st.turn, f.seed)
	for _, e in { -1, 1 } do
		M.plant(hk, e * (hall - 2), e * (outer - 3), 1.1)
	end
	return out
end

-- ---- A flat's room ------------------------------------------------------------------------------

local FLOORS = { "#c8a27a", "#b08968", "#d7ccc8", "#a1887f", "#8d6e63" }

-- One flat's room. lit: someone's home (lights on, the room finished); otherwise only its floor and
-- dim walls, for flats nobody is in.
function HomeRooms.flat(st: any, flat: any, lit: boolean): { Piece }
	local out: { Piece } = {}
	local f = st.f
	if flat.tier == "penthouse" then
		return out -- (its room is the whole storey: inside())
	end
	local shape = HomeTowers.SHAPES[flat.tier]
	local w, d = flat.w, flat.d
	local k = flatKit(out, flat, f.seed * 7 + math.floor(flat.u))
	local wood = FLOORS[1 + math.floor(k:r(1) * #FLOORS)]
	k:box("FlatFloor", 0, 0, d / 2, w, 0.1, d - 0.2, wood, "WoodPlanks", true)
	k:box("FlatCeiling", 0, H - 0.3, d / 2, w, 0.3, d, "#fafafa")
	if not lit then
		return out
	end
	-- Ceiling lights.
	for i, x in { -w / 4, w / 4 } do
		local p = k:box("FlatLight", x, H - 0.45, d / 2, 3, 0.12, 3, "#fff3e0", "Neon")
		p.lamp = true
		if i == 1 then
			p.light = { range = 32, brightness = 1.1, colour = "#ffe0b2" }
		end
	end
	k:box("Skirting", 0, 0, d - 0.1, w, 0.6, 0.2, TRIM)
	-- The bathroom: walls, a door, tiles, a shower, a basin.
	local b = shape.bath
	if b then
		k:span("BathWall", b.x1 - 0.5, b.x1, 0, b.z0 + 4, b.z1, H, WALL, nil, true)
		k:span("BathWall", b.x1 - 0.5, b.x1, 8.5, b.z0, b.z0 + 4, H - 8.5, WALL, nil, true)
		k:span("BathWall", b.x0, b.x1, 0, b.z0, b.z0 + 0.5, H, WALL, nil, true)
		k:span("BathDoor", b.x1 - 0.4, b.x1 - 0.1, 0.1, b.z0 + 0.5, b.z0 + 3.9, 8.3, "#eceff1", "Wood")
		k:span("BathTile", b.x0, b.x1 - 0.5, 0.1, b.z0 + 0.5, b.z1, 0.05, TILE, "Marble")
		k:span("ShowerTray", b.x0 + 0.2, b.x0 + 3.2, 0.15, b.z1 - 3.2, b.z1 - 0.1, 0.3, "#fafafa", "Marble")
		k:span("ShowerGlass", b.x0 + 3.2, b.x0 + 3.35, 0.15, b.z1 - 3.2, b.z1 - 0.1, 7, "#cfe6f2", "Glass").t = 0.6
		-- The head hangs off an arm from the side wall, fed by a riser and a valve.
		k:pole("ShowerHead", b.x0 + 1.7, 7.8, b.z1 - 1.6, 0.15, 1, "#b0bec5", "Metal")
		k:rod("ShowerArm", b.x0 + 0.9, 8.02, b.z1 - 1.6, 1.8, 0.15, "#b0bec5", "Metal")
		k:box("ShowerRiser", b.x0 + 0.08, 3.6, b.z1 - 1.6, 0.15, 4.5, 0.15, "#b0bec5", "Metal")
		k:box("ShowerValve", b.x0 + 0.1, 3.8, b.z1 - 1.6, 0.2, 0.5, 0.5, "#b0bec5", "Metal")
		k:span("Basin", b.x1 - 3.5, b.x1 - 0.7, 0, b.z1 - 1.8, b.z1 - 0.1, 2.9, "#fafafa", "Marble")
		k:span("BathMirror", b.x1 - 3.4, b.x1 - 0.8, 4, b.z1 - 0.15, b.z1 - 0.1, 2.4, "#cfd8dc", "Glass").t = 0.1
		k:span("Towel", b.x0 + 3.6, b.x0 + 4.8, 5, b.z0 + 0.5, b.z0 + 0.7, 2.2, "#4fc3f7", "Fabric")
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
	k:span("DoorMat", x0 + 0.3, x1 - 0.3, 0.1, d - 2.6, d - 0.3, 0.05, "#795548", "Fabric")
	k:box("CoatHook", x1 + 1.2, 5.4, d - 0.2, 1.4, 0.2, 0.2, "#c9a227", "Metal")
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
		if flat.tier == "penthouse" then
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
			k:box("Blind", 0, H - 0.3 - 6, 0.9, w - 1, 6, 0.1, if k:r(3) < 0.5 then "#f5f0e6" else "#cfc6b8", "Fabric")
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
