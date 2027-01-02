--!strict
-- What's inside each business on a city street: shared/Metro cuts every tower's street floor into
-- shop units along its street sides, and each unit is one KIND of business, furnished here for
-- what it sells. Plain arithmetic, so the tests and preview tools can use it; client/Interiors builds
-- a unit's pieces only while the player is right by it (they come and go as you walk the street).
--
-- A unit's own frame: a across its front (-W/2 .. W/2), b in from its front (0 at the glass, D at
-- the back wall), y up from its floor (FLOOR_TOP: the sidewalk's top). Pieces are shared/FarmProps'
-- shape { n, s, u (= a), y (middle), v (= b), w, h, d, ry, rz, c, m, solid, t (transparency),
-- text, light }. A part's front (its -Z side, where a text sign shows) looks out at the door.

local Interiors = {}

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local PropDetail = shared("PropDetail")
local StreetLight = shared("StreetLight")
local Vale = shared("Vale")

type Piece = { [string]: any }

Interiors.HEIGHT = 15.6 -- floor to ceiling (the tower's body starts over it)
Interiors.DEPTH = 30 -- from the glass to the back wall
-- The shop window's lamps (Interiors.unit): this high, reaching this far (under the roof over the
-- street floor at about 16).
Interiors.FRONT_Y = 4.5
-- The ceiling's light panels: a warm mid tone, so they glow without blooming white through the glass.
local CEILING_GLOW = "#d8c49e"
Interiors.FRONT_REACH = 11

-- Every kind, its sign, awning colour, floor and walls.
-- (label: the sign over the door; floor/wall: the inside's finish.)
Interiors.KINDS = {
	deli = { label = "DELI", awning = "#2e7d32", floor = "#e8e2d4", wall = "#f3e9d2" },
	ramen = { label = "RAMEN", awning = "#c62828", floor = "#5d4037", wall = "#f5e6c8" },
	boutique = { label = "BOUTIQUE", awning = "#6a1b9a", floor = "#efe7e1", wall = "#fbf6f3" },
	gallery = { label = "GALLERY", awning = "#263238", floor = "#cfc8bd", wall = "#fafafa" },
	bagels = { label = "BAGELS", awning = "#ef6c00", floor = "#d7ccc8", wall = "#fff3e0" },
	sushi = { label = "SUSHI", awning = "#00838f", floor = "#8d6e63", wall = "#eceff1" },
	juice = { label = "JUICE BAR", awning = "#f9a825", floor = "#e0f2f1", wall = "#f1f8e9" },
	vinyl = { label = "VINYL", awning = "#212121", floor = "#455a64", wall = "#37474f" },
	shoes = { label = "SHOES", awning = "#ad1457", floor = "#d7ccc8", wall = "#fafafa" },
	optics = { label = "OPTICS", awning = "#1565c0", floor = "#eceff1", wall = "#e3f2fd" },
	bistro = { label = "BISTRO", awning = "#4e342e", floor = "#6d4c41", wall = "#efe0c9" },
	games = { label = "GAMES", awning = "#283593", floor = "#263238", wall = "#1a237e" },
	florist = { label = "FLORIST", awning = "#43a047", floor = "#d7ccc8", wall = "#f1f8e9" },
	tea = { label = "TEA HOUSE", awning = "#558b2f", floor = "#a1887f", wall = "#fff8e1" },
	burgers = { label = "BURGERS", awning = "#d84315", floor = "#eeeeee", wall = "#ffebee" },
	books = { label = "BOOKS", awning = "#5d4037", floor = "#8d6e63", wall = "#efebe9" },
	hotel = { label = "HOTEL", awning = "#37474f", floor = "#d7ccc8", wall = "#f5f0e6" },
	bank = { label = "BANK", awning = "#1b5e20", floor = "#e0e0e0", wall = "#eeeeee" },
	pharmacy = { label = "PHARMACY", awning = "#00897b", floor = "#f5f5f5", wall = "#ffffff" },
	gym = { label = "GYM", awning = "#b71c1c", floor = "#424242", wall = "#cfd8dc" },
	-- (Not picked at random: each tall tower's lobby, shared/Storefront.)
	lobby = { label = "LOBBY", awning = "#263238", floor = "#e6e1d8", wall = "#efeae2" },
	-- (Chinatown's own: picked only there, shared/Storefront's TRADES.chinatown.)
	dimsum = { label = "DIM SUM", awning = "#b71c1c", floor = "#8d6e63", wall = "#f6e7cf" },
	herbal = { label = "HERBS", awning = "#5a2e1a", floor = "#a1887f", wall = "#efe2c8" },
	-- (The Financial District's own: picked only there, shared/Storefront's TRADES.financial.)
	broker = { label = "BROKERS", awning = "#0b2545", floor = "#9aa3ad", wall = "#eef0f2" },
	jeweler = { label = "JEWELS", awning = "#141518", floor = "#e6e1d8", wall = "#f4efe8" },
	-- (The Seaport's own: picked only there, shared/Storefront's TRADES.seaport.)
	fish = { label = "FISH", awning = "#1f5aa6", floor = "#c9d3d8", wall = "#eef6f8" },
	chowder = { label = "CHOWDER", awning = "#b3261e", floor = "#8d6e63", wall = "#f4ede0" },
	-- (Mango Key's own, shared/IslandTown: placed there, never picked at random.)
	surf = { label = "SURF", awning = "#0097a7", floor = "#d9c7a5", wall = "#e9f7f6" },
	rentals = { label = "RENTALS", awning = "#ef6c00", floor = "#cdb79a", wall = "#fff4e0" },
	souvenir = { label = "SOUVENIRS", awning = "#ec407a", floor = "#d9c7a5", wall = "#fdf1f5" },
	tackle = { label = "BAIT AND TACKLE", awning = "#2e7d32", floor = "#9c8466", wall = "#eef3e6" },
	post = { label = "POST OFFICE", awning = "#c62828", floor = "#d7ccc8", wall = "#f6efe3" },
	-- (Cactus Junction's own, shared/DesertTown: placed there, never picked at random.)
	gasshop = { label = "MINI MART", awning = "#c8372d", floor = "#d9d2c3", wall = "#f3ece0" },
	diner = { label = "DINER", awning = "#c62828", floor = "#efe6d2", wall = "#fbefdc" },
	general = { label = "GENERAL STORE", awning = "#2f5d34", floor = "#8d6e4f", wall = "#e8d6b6" },
	-- (Alpenglow Village's own, shared/SnowTown: placed there, never picked at random.)
	fondue = { label = "CAFE", awning = "#3b2a20", floor = "#8a6240", wall = "#f3e6cf" },
	skirent = { label = "RENTALS", awning = "#1f3b5a", floor = "#9a7550", wall = "#eef2f5" },
	tickets = { label = "TICKETS", awning = "#7a1f1f", floor = "#8f6a46", wall = "#f5ecdc" },
	gear = { label = "GEAR", awning = "#24452f", floor = "#a07a52", wall = "#ece4d4" },
	bakery = { label = "BAKERY", awning = "#6b2e1f", floor = "#b08658", wall = "#fbefdc" },
	inn = { label = "INN", awning = "#2d4a3e", floor = "#7d5636", wall = "#f2e6d0" },
	snowmart = { label = "MINI MART", awning = "#d7263d", floor = "#c4ccd3", wall = "#eef3f6" },
	-- (Snowcrest's places round the valley, shared/SnowPlaces.)
	lodgelobby = { label = "LODGE", awning = "#23402f", floor = "#5e3f2a", wall = "#efe4d2" },
	lodgedine = { label = "DINING ROOM", awning = "#6e2323", floor = "#5e3f2a", wall = "#f1e2d2" },
	lodgelibrary = { label = "LIBRARY", awning = "#24405e", floor = "#5e3f2a", wall = "#e8e4da" },
	rescuehut = { label = "RESCUE", awning = "#b3261e", floor = "#8f6a46", wall = "#f3ead6" },
	bathhouse = { label = "BATHHOUSE", awning = "#1f6f78", floor = "#dfe9ea", wall = "#eef6f6" },
	warmhut = { label = "WARM-UP HUT", awning = "#1f4e79", floor = "#9a7550", wall = "#eee6d8" },
	-- (Up the ski lifts, shared/SnowSlopes.)
	summitcafe = { label = "SUMMIT CAFE", awning = "#1f5f8b", floor = "#a98258", wall = "#eef3f6" },
	halfway = { label = "HALFWAY STATION", awning = "#c8322b", floor = "#9a7550", wall = "#f1ebe0" },
}
-- The kinds a shop can be, picked by seed (lobby is placed, not picked).
Interiors.ORDER = { "deli", "ramen", "boutique", "gallery", "bagels", "sushi", "juice", "vinyl", "shoes", "optics", "bistro", "games", "florist", "tea", "burgers", "books", "hotel", "bank", "pharmacy", "gym" }

local HALF_PI = math.pi / 2

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- A kind for a unit, from its seed.
-- Every kind that can be built, the lobby too.
Interiors.ALL = table.clone(Interiors.ORDER)
table.insert(Interiors.ALL, "lobby")
table.insert(Interiors.ALL, "dimsum")
table.insert(Interiors.ALL, "herbal")
table.insert(Interiors.ALL, "broker")
table.insert(Interiors.ALL, "jeweler")
table.insert(Interiors.ALL, "fish")
table.insert(Interiors.ALL, "chowder")
for _, k in { "surf", "rentals", "souvenir", "tackle", "post", "gasshop", "diner", "general", "fondue", "skirent", "tickets", "gear", "bakery", "inn", "snowmart", "lodgelobby", "lodgedine", "lodgelibrary", "rescuehut", "bathhouse", "warmhut", "summitcafe", "halfway" } do
	table.insert(Interiors.ALL, k)
end

function Interiors.pick(seed: number): string
	return Interiors.ORDER[1 + math.floor(hash(seed, 77) * #Interiors.ORDER)]
end

-- ---- Pieces -----------------------------------------------------------------------------------

type Kit = {
	out: { Piece },
	W: number,
	D: number,
	H: number,
	seed: number,
	box: (self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?) -> Piece,
	pole: (self: Kit, n: string, a: number, y0: number, b: number, height: number, across: number, c: string, m: string?, solid: boolean?) -> Piece,
	rod: (self: Kit, n: string, a: number, y: number, b: number, len: number, across: number, c: string, m: string?) -> Piece,
	ball: (self: Kit, n: string, a: number, y: number, b: number, size: number, c: string, m: string?) -> Piece,
	r: (self: Kit, k: number) -> number,
	spots: { Spot },
	spot: (self: Kit, a: number, b: number, fa: number, fb: number, seat: number?, role: string?) -> (),
	legged: (self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?, legC: string?, legM: string?, top: number?) -> Piece,
	chair: (self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?, fa: number, fb: number) -> Piece,
	desk: (self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?, fb: number) -> Piece,
	crate: (self: Kit, p: Piece) -> Piece,
}
-- Where someone can be (client/InsidePeople): at (a, b) facing (fa, fb), sitting on a seat whose
-- top is `seat` high or standing (nil), as role: "staff" (behind a counter), "guest" (anywhere else).
export type Spot = { a: number, b: number, turn: number, seat: number?, role: string, keep: boolean? }

local Kit = {}
Kit.__index = Kit

-- A block standing on y0 (its bottom).
function Kit.box(self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?): Piece
	local p = { n = n, s = "Block", u = a, y = y0 + h / 2, v = b, w = w, h = h, d = d, c = c, m = m, solid = solid == true, lod = "inside" }
	table.insert(self.out, p)
	return p
end
-- An upright cylinder standing on y0.
function Kit.pole(self: Kit, n: string, a: number, y0: number, b: number, height: number, across: number, c: string, m: string?, solid: boolean?): Piece
	local p = { n = n, s = "Cylinder", u = a, y = y0 + height / 2, v = b, w = height, h = across, d = across, rz = HALF_PI, c = c, m = m, solid = solid == true, lod = "inside" }
	table.insert(self.out, p)
	return p
end
-- A lying cylinder along a, its middle at y.
function Kit.rod(self: Kit, n: string, a: number, y: number, b: number, len: number, across: number, c: string, m: string?): Piece
	local p = { n = n, s = "Cylinder", u = a, y = y, v = b, w = len, h = across, d = across, c = c, m = m, lod = "inside" }
	table.insert(self.out, p)
	return p
end
function Kit.ball(self: Kit, n: string, a: number, y: number, b: number, size: number, c: string, m: string?): Piece
	local p = { n = n, s = "Ball", u = a, y = y, v = b, w = size, h = size, d = size, c = c, m = m, lod = "inside" }
	table.insert(self.out, p)
	return p
end
-- A table or bench w x h x d standing on y0: its top (`top` thick; a padded bench's cushion is
-- thicker) on four legs set in from its corners. Returns the top (named n).
function Kit.legged(self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?, legC: string?, legM: string?, top: number?): Piece
	local th = top or math.clamp(h * 0.2, 0.2, 0.35)
	local p = self:box(n, a, y0 + h - th, b, w, th, d, c, m, solid)
	local leg = math.clamp(math.min(w, d) * 0.1, 0.18, 0.35)
	local ia, ib = w / 2 - leg / 2 - math.min(0.25, w * 0.06), d / 2 - leg / 2 - math.min(0.25, d * 0.06)
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		self:box(n .. "Leg", a + s[1] * ia, y0, b + s[2] * ib, leg, h - th, leg, legC or "#9e9e9e", legM or "Metal")
	end
	return p
end
-- A chair w x d whose seat's top is h over y0, facing (fa, fb) (one of them 0): its seat cushion
-- (named n) on four legs and a backrest rising from its back edge. Returns the seat.
function Kit.chair(self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?, fa: number, fb: number): Piece
	local seat = self:legged(n, a, y0, b, w, h, d, c, m, solid, "#3a3f45", "Metal", math.clamp(h * 0.25, 0.3, 0.45))
	local back = 0.25
	if fa ~= 0 then
		self:box(n .. "Back", a - fa * (w / 2 - back / 2), y0 + h, b, back, h * 1.05, d, c, m)
	else
		self:box(n .. "Back", a, y0 + h, b - fb * (d / 2 - back / 2), w, h * 1.05, back, c, m)
	end
	return seat
end
-- A desk w x h x d standing on y0, its sitter on the +b side when fb is 1 (-b when -1): its top
-- (named n) on two closed ends, a modesty panel on the far side from the sitter and a drawer
-- pedestal under one end, with handles. Returns the top.
function Kit.desk(self: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, solid: boolean?, fb: number): Piece
	local th = 0.25
	local p = self:box(n, a, y0 + h - th, b, w, th, d, c, m, solid)
	local side = 0.25
	for _, e in { -1, 1 } do
		self:box(n .. "End", a + e * (w / 2 - side / 2 - 0.05), y0, b, side, h - th, d - 0.1, c, m)
	end
	self:box(n .. "Panel", a, y0 + 0.4, b - fb * (d / 2 - 0.2), w - side * 2 - 0.1, h - th - 0.4, 0.15, c, m)
	-- The pedestal: three drawers on the sitter's side, under the +a end.
	local pw = math.min(1.6, w * 0.32)
	local pa = a + w / 2 - side - 0.05 - pw / 2
	self:box(n .. "Pedestal", pa, y0, b, pw, h - th, d - 0.5, c, m)
	local dh = (h - th - 0.2) / 3
	for k = 0, 2 do
		local y = y0 + 0.1 + k * dh
		self:box(n .. "Drawer", pa, y + 0.05, b + fb * ((d - 0.5) / 2 + 0.03), pw - 0.2, dh - 0.1, 0.06, "#3a2a20", "Wood")
		self:box(n .. "Handle", pa, y + dh / 2 - 0.06, b + fb * ((d - 0.5) / 2 + 0.1), 0.6, 0.12, 0.08, "#c9a227", "Metal")
	end
	return p
end
-- A crate box piece's corner posts and braces (shared/PropDetail), indoors. Returns the crate.
function Kit.crate(self: Kit, p: Piece): Piece
	for _, t in PropDetail.crateTrims(p :: any) do
		t.lod = "inside"
		table.insert(self.out, t :: any)
	end
	return p
end
function Kit.spot(self: Kit, a: number, b: number, fa: number, fb: number, seat: number?, role: string?)
	table.insert(self.spots, { a = a, b = b, turn = math.atan2(fa, fb), seat = seat, role = role or "guest" })
end
-- The k-th steady random number for this unit, 0..1.
function Kit.r(self: Kit, k: number): number
	return hash(self.seed, k)
end

local BRIGHT = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#00acc1", "#f06292", "#7cb342", "#5c6bc0" }
local function bright(kit: Kit, k: number): string
	return BRIGHT[1 + math.floor(kit:r(k) * #BRIGHT)]
end

-- ---- Shared fittings ----------------------------------------------------------------------------

-- A serving counter across the unit at depth b, len long, its customer side towards the door.
local function counter(kit: Kit, a: number, b: number, len: number, top: string, front: string)
	kit:box("Counter", a, 0, b, len, 3.4, 2.4, front, "Wood", true)
	kit:box("CounterTop", a, 3.4, b, len + 0.4, 0.3, 2.8, top, "Marble")
	-- The till, near one end.
	local ta = a + len / 2 - 2.2
	kit:box("Till", ta, 3.7, b + 0.3, 1.6, 0.9, 1.2, "#37474f", "Metal")
	kit:box("TillScreen", ta, 4.6, b + 0.5, 1.4, 1, 0.15, "#90caf9", "Neon")
	-- Someone serving behind it (at the till), and someone waiting in front.
	kit:spot(ta, b + 2.4, 0, -1, nil, "staff")
	kit:spot(ta - 0.6, b - 2.6, 0, 1)
end

-- A board on the back wall over the counter (text facing the door).
local function board(kit: Kit, a: number, y0: number, w: number, h: number, c: string, text: string)
	local p = kit:box("MenuBoard", a, y0, kit.D - 0.7, w, h, 0.3, c)
	p.text = text
end

-- Shelves on a wall: "back" (b = D), "left" (a = -W/2) or "right" (a = W/2). from..to along it.
-- Each shelf carries items made by item(kit, a, y, b, k) facing the room.
local function shelves(kit: Kit, wall: string, from: number, to: number, levels: number, wood: string, item: ((kit: Kit, a: number, y: number, b: number, k: number) -> ())?, step: number?)
	local len = to - from
	local mid = (from + to) / 2
	local deep = 1.8
	for k = 0, levels - 1 do
		local y = 0.6 + k * 2.2
		if wall == "back" then
			kit:box("Shelf", mid, y, kit.D - 1 - deep / 2, len, 0.25, deep, wood, "Wood")
		elseif wall == "left" then
			local p = kit:box("Shelf", -kit.W / 2 + 0.6 + deep / 2, y, mid, deep, 0.25, len, wood, "Wood")
			p.solid = false
		else
			kit:box("Shelf", kit.W / 2 - 0.6 - deep / 2, y, mid, deep, 0.25, len, wood, "Wood")
		end
		if item then
			local s = step or 1.4
			local n = math.floor(len / s)
			for i = 0, n - 1 do
				local along = from + (i + 0.5) * len / n
				if wall == "back" then
					item(kit, along, y + 0.25, kit.D - 1 - deep / 2, k * 100 + i)
				elseif wall == "left" then
					item(kit, -kit.W / 2 + 0.6 + deep / 2, y + 0.25, along, k * 100 + i)
				else
					item(kit, kit.W / 2 - 0.6 - deep / 2, y + 0.25, along, k * 100 + i)
				end
			end
		end
	end
	-- The upright ends.
	local top = 0.6 + (levels - 1) * 2.2 + 1.8
	if wall == "back" then
		for _, e in { from, to } do
			kit:box("ShelfEnd", e, 0, kit.D - 1 - deep / 2, 0.3, top, deep, wood, "Wood", true)
		end
	else
		local wa = if wall == "left" then -kit.W / 2 + 0.6 + deep / 2 else kit.W / 2 - 0.6 - deep / 2
		for _, e in { from, to } do
			kit:box("ShelfEnd", wa, 0, e, deep, top, 0.3, wood, "Wood", true)
		end
	end
end

-- A small table with chairs round it. round: a pedestal table, else four legs.
local function cafeTable(kit: Kit, a: number, b: number, top: string, chair: string, round: boolean, seats: number)
	if round then
		kit:pole("TableFoot", a, 0, b, 0.2, 1.6, "#424242", "Metal")
		kit:pole("TableStem", a, 0, b, 2.5, 0.3, "#424242", "Metal")
		local t = kit:pole("TableTop", a, 2.5, b, 0.2, 3.2, top, "Wood", true)
		t.solid = true
	else
		kit:box("TableTop", a, 2.4, b, 3.2, 0.2, 3.2, top, "Wood", true)
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			kit:box("TableLeg", a + c[1] * 1.4, 0, b + c[2] * 1.4, 0.25, 2.4, 0.25, "#3e2723", "Wood")
		end
	end
	for k = 0, seats - 1 do
		local ang = k / seats * math.pi * 2 + math.pi / 4
		local ca, cb = a + math.cos(ang) * 2.6, b + math.sin(ang) * 2.6
		kit:box("Seat", ca, 1.6, cb, 1.6, 0.25, 1.6, chair, "Wood")
		for _, c in { { -0.65, -0.65 }, { 0.65, -0.65 }, { -0.65, 0.65 }, { 0.65, 0.65 } } do
			kit:box("ChairLeg", ca + c[1], 0, cb + c[2], 0.18, 1.6, 0.18, "#3e2723", "Wood")
		end
		-- The back, on the side away from the table.
		local p = kit:box("ChairBack", ca + math.cos(ang) * 0.7, 1.85, cb + math.sin(ang) * 0.7, 1.6, 1.8, 0.2, chair, "Wood")
		p.ry = -ang - HALF_PI
		kit:spot(ca, cb, a - ca, b - cb, 1.85)
	end
end

-- A bar stool.
-- (Its sitter faces (fa, fb): into the room's back, +b, unless told.)
local function stool(kit: Kit, a: number, b: number, seat: string, fa: number?, fb: number?)
	kit:pole("StoolLeg", a, 0, b, 2.4, 0.3, "#9e9e9e", "Metal")
	kit:pole("StoolSeat", a, 2.4, b, 0.3, 1.4, seat, "Fabric")
	kit:spot(a, b, fa or 0, fb or 1, 2.7)
end

-- A potted plant.
local function plant(kit: Kit, a: number, b: number, size: number)
	kit:pole("Pot", a, 0, b, 1.4 * size, 1.4 * size, "#a1887f", "Concrete", true)
	kit:ball("Leaves", a, 1.4 * size + 1.1 * size, b, 2.6 * size, "#4f8a33", "Grass")
	kit:ball("Leaves", a + 0.5 * size, 1.4 * size + 1.9 * size, b - 0.3 * size, 1.8 * size, "#5d9c3a", "Grass")
end

-- A framed picture on the back wall (a, y0 bottom), or on a side wall (side -1 / 1, at depth b).
local function picture(kit: Kit, a: number, y0: number, b: number?, side: number?, w: number, h: number, k: number)
	local frame = if kit:r(k) < 0.5 then "#3e2723" else "#c9a227"
	local c1, c2 = bright(kit, k + 1), bright(kit, k + 2)
	if side then
		local wa = side * (kit.W / 2 - 0.5)
		kit:box("Frame", wa, y0, b :: number, 0.3, h, w, frame, "Wood")
		kit:box("Canvas", wa - side * 0.2, y0 + 0.3, b :: number, 0.1, h - 0.6, w - 0.6, c1)
		kit:box("Paint", wa - side * 0.26, y0 + h * 0.35, (b :: number) + (kit:r(k + 3) - 0.5) * w * 0.3, 0.05, h * 0.35, w * 0.4, c2)
	else
		local bb = kit.D - 0.5
		kit:box("Frame", a, y0, bb, w, h, 0.3, frame, "Wood")
		kit:box("Canvas", a, y0 + 0.3, bb - 0.2, w - 0.6, h - 0.6, 0.1, c1)
		kit:box("Paint", a + (kit:r(k + 3) - 0.5) * w * 0.3, y0 + h * 0.35, bb - 0.26, w * 0.4, h * 0.35, 0.05, c2)
	end
end

-- A glass-fronted cabinet against the back wall (a fridge, a flower cooler): its back, sides, top
-- and base, hollow inside, so what's on show stands in it; the glass door is the caller's.
-- Glass shelves across a cabinet (as cabinet() below), one just under each of ys (what stands
-- on it: bottles, drinks, flowers), from its front to its back panel.
-- A thin cord from the ceiling down to y (at a, b), for things that hang.
local function cord(kit: Kit, a: number, y: number, b: number)
	if kit.H - y > 0.05 then
		kit:rod("Cord", a, (kit.H + y) / 2, b, kit.H - y, 0.08, "#212121").rz = HALF_PI
	end
end

local function coolerShelves(kit: Kit, a: number, w: number, depth: number, ys: { number })
	local b0 = kit.D - 0.6 - depth
	for _, y in ys do
		kit:box("CabinetShelf", a, y - 0.12, (b0 + kit.D - 1.2) / 2, w - 0.8, 0.12, kit.D - 1.2 - b0, "#cfd8dc", "Glass")
	end
end

local function cabinet(kit: Kit, a: number, w: number, h: number, depth: number, c: string)
	local b0 = kit.D - 0.6 - depth -- its front
	kit:box("CabinetBack", a, 0, kit.D - 0.9, w, h, 0.6, c, "Metal", true)
	kit:box("CabinetBase", a, 0, b0 + depth / 2, w, 0.5, depth, c, "Metal", true)
	kit:box("CabinetTop", a, h - 0.5, b0 + depth / 2, w, 0.5, depth, c, "Metal")
	for _, s in { -1, 1 } do
		kit:box("CabinetSide", a + s * (w / 2 - 0.2), 0, b0 + depth / 2, 0.4, h, depth, c, "Metal", true)
	end
end

-- A desk monitor standing on a desk top at height `top`, its middle at (a, b), its screen facing
-- (0, face) in b (+1 towards +b, -1 towards -b) and turned ry more: a weighted foot, a neck up
-- the back, a slim housing with a rear hump, and the screen on the viewer's side. glow: the
-- screen's colour (Neon), or nil for a dark screen that show() lights. Returns show(name, x, y, w,
-- h, c, rz): a lit strip on the screen, x across and y up from its middle (a chart line, a bar).
local function monitor(kit: Kit, a: number, top: number, b: number, face: number, ry: number, w: number, h: number, glow: string?, lift: number?): (string, number, number, number, number, string, number?) -> ()
	local theta = ry + (if face > 0 then 0 else math.pi)
	local c, s = math.cos(theta), math.sin(theta)
	local function at(x: number, z: number): (number, number)
		return a + x * c + z * s, b - x * s + z * c
	end
	local function put(n: string, x: number, y0: number, z: number, pw: number, ph: number, pd: number, col: string, m: string?): Piece
		local pa, pb = at(x, z)
		local p = kit:box(n, pa, y0, pb, pw, ph, pd, col, m)
		p.ry = theta
		return p
	end
	local up = lift or 0.55
	local y0 = top + 0.08 + up
	put("MonitorFoot", 0, top, -0.2, math.min(1.2, w * 0.5), 0.08, 0.75, "#1b1d21", "Metal")
	put("MonitorNeck", 0, top + 0.08, -0.32, 0.24, up + h * 0.4, 0.12, "#2b2e33", "Metal")
	put("Monitor", 0, y0, 0, w, h, 0.14, "#1b1d21", "SmoothPlastic")
	put("MonitorBack", 0, y0 + h * 0.2, -0.15, w * 0.6, h * 0.55, 0.16, "#1b1d21", "SmoothPlastic")
	local screen = put(if glow then "Screen" else "ScreenBase", 0, y0 + 0.08, 0.085, w - 0.16, h - 0.2, 0.03, glow or "#0b1622", if glow then "Neon" else "SmoothPlastic")
	local _ = screen
	return function(n: string, x: number, y: number, sw: number, sh: number, col: string, rz: number?)
		local p = put(n, x, y0 + h / 2 + y - sh / 2, 0.11, sw, sh, 0.02, col, "Neon")
		if rz then
			p.rz = rz
		end
	end
end

-- ---- Each business ------------------------------------------------------------------------------

local FIT: { [string]: (kit: Kit) -> () } = {}

FIT.deli = function(kit)
	local W, D = kit.W, kit.D
	-- A long counter with a glass case of meats and cheeses.
	local len = math.min(W * 0.7, 34)
	counter(kit, 0, 18, len, "#eceff1", "#6d4c41")
	kit:box("CaseGlass", -2, 3.7, 17.6, len - 6, 2.2, 1.6, "#cfe8f5", "Glass").t = 0.6
	for i = 0, math.floor((len - 8) / 2.2) do
		local a = -2 - (len - 6) / 2 + 1.4 + i * 2.2
		if a > -2 + (len - 6) / 2 - 1 then
			break
		end
		local meat = if i % 3 == 0 then "#ef9a9a" elseif i % 3 == 1 then "#ffe082" else "#c62828"
		kit:box("Food", a, 3.75, 17.6, 1.6, 0.6, 1, meat)
	end
	-- Hanging salamis and cheeses on a rail over the back counter.
	-- (Clear of the menu board at the right-hand end.)
	local r0, r1 = -len / 2 + 1, len / 2 - 9
	kit:rod("Rail", (r0 + r1) / 2, 10.5, D - 3, r1 - r0, 0.2, "#9e9e9e", "Metal")
	cord(kit, r0 + 0.4, 10.6, D - 3)
	cord(kit, r1 - 0.4, 10.6, D - 3)
	for i = 0, 5 do
		local a = r0 + 1 + i * (r1 - r0 - 2) / 5
		kit:rod("Hanger", a, 10, D - 3, 1, 0.1, "#9e9e9e").rz = HALF_PI
		local p = kit:pole("Salami", a, 7.4, D - 3, 2.4, 0.8, if i % 2 == 0 then "#8d3b2f" else "#e6b800")
		p.rz = HALF_PI
	end
	-- Back wall: shelves of jars, the menu board, a drinks fridge.
	shelves(kit, "back", -len / 2, len / 2 - 8, 3, "#8d6e63", function(k, a, y, b, n)
		k:pole("Jar", a, y, b, 1.1, 0.8, if n % 2 == 0 then "#d84315" else "#689f38", "Glass")
		k:pole("Lid", a, y + 1.1, b, 0.2, 0.85, "#fbc02d", "Metal")
	end, 1.3)
	board(kit, len / 2 - 4, 7.2, 7, 3.6, "#1b1b1b", "SANDWICHES")
	cabinet(kit, len / 2 - 3.2, 4.4, 7.4, 2.6, "#eceff1")
	kit:box("FridgeDoor", len / 2 - 3.2, 0.4, D - 3.35, 3.8, 6.6, 0.1, "#cfe8f5", "Glass").t = 0.4
	for r = 0, 2 do
		for c = 0, 3 do
			kit:pole("Bottle", len / 2 - 4.7 + c * 1, 0.8 + r * 2.1, D - 2.6, 1.3, 0.5, bright(kit, 200 + r * 4 + c), "Glass")
		end
	end
	-- Tables by the window.
	cafeTable(kit, -W / 4, 7, "#d7ccc8", "#5d4037", false, 2)
	cafeTable(kit, W / 4, 7, "#d7ccc8", "#5d4037", false, 2)
end

FIT.ramen = function(kit)
	local W, D = kit.W, kit.D
	-- A bar along the left wall with stools, bowls of noodles on it.
	local bar0, bar1 = 4, D - 8
	kit:box("Bar", -W / 2 + 3.5, 0, (bar0 + bar1) / 2, 3, 3.4, bar1 - bar0, "#4e342e", "Wood", true)
	kit:box("BarTop", -W / 2 + 3.5, 3.4, (bar0 + bar1) / 2, 3.6, 0.3, bar1 - bar0 + 0.4, "#a1887f", "Wood")
	local n = math.floor((bar1 - bar0) / 3.2)
	for i = 0, n - 1 do
		local b = bar0 + 1.6 + i * 3.2
		stool(kit, -W / 2 + 6.4, b, "#c62828", -1, 0)
		kit:pole("Bowl", -W / 2 + 4.2, 3.7, b, 0.7, 1.5, "#fafafa")
		kit:pole("Broth", -W / 2 + 4.2, 4.3, b, 0.12, 1.3, "#e0a050")
		kit:ball("Egg", -W / 2 + 4.0, 4.45, b + 0.3, 0.5, "#fff3c4")
		local s = kit:box("Chopsticks", -W / 2 + 4.6, 4.5, b, 0.12, 0.12, 2, "#8d6e63")
		s.ry = 0.3
	end
	-- Tables on the right.
	for i = 0, math.max(1, math.floor((W - 16) / 10)) - 1 do
		cafeTable(kit, -W / 2 + 14 + i * 10, 9, "#6d4c41", "#3e2723", false, 2)
	end
	-- The kitchen at the back: a counter, big pots steaming, a curtain at its door.
	kit:box("Pass", 0, 0, D - 6, W - 4, 3.6, 2, "#3e2723", "Wood", true)
	kit:box("PassTop", 0, 3.6, D - 6, W - 3.6, 0.3, 2.4, "#bdbdbd", "Metal")
	for i = 0, 2 do
		local a = -6 + i * 6
		kit:box("Stove", a, 0, D - 2.5, 4, 3.4, 3, "#616161", "Metal", true)
		kit:pole("Pot", a, 3.4, D - 2.5, 2.4, 2.6, "#b0bec5", "Metal")
		kit:ball("Steam", a, 7.2, D - 2.5, 2.2, "#ffffff").t = 0.7
	end
	for i = 0, 4 do
		kit:box("Noren", W / 2 - 6 + i * 1.1, 9, D - 6.2, 1, 3.4, 0.1, if i % 2 == 0 then "#1a237e" else "#283593", "Fabric")
	end
	-- (On a rod hung from the ceiling.)
	kit:rod("NorenRod", W / 2 - 6 + 2.2, 12.5, D - 6.2, 6, 0.15, "#5d4037", "Wood")
	cord(kit, W / 2 - 6 - 0.5, 12.55, D - 6.2)
	cord(kit, W / 2 - 6 + 4.9, 12.55, D - 6.2)
	-- Red paper lanterns down the middle.
	for i = 0, 3 do
		local a = -W / 2 + 8 + i * (W - 16) / 3
		kit:rod("Cord", a, 14.2, 12, 2.6, 0.1, "#212121").rz = HALF_PI
		local l = kit:ball("Lantern", a, 12.2, 12, 1.8, "#e53935", "Neon")
		l.h = 2.2
	end
end

FIT.boutique = function(kit)
	local W, D = kit.W, kit.D
	-- Clothes rails, each hung with garments.
	local racks = math.max(2, math.floor(W / 14))
	for i = 0, racks - 1 do
		local a = -W / 2 + W / racks * (i + 0.5)
		local b = 12 + (i % 2) * 6
		for _, e in { -3, 3 } do
			kit:pole("RackPost", a + e, 0, b, 5.4, 0.3, "#bdbdbd", "Metal", true)
		end
		kit:rod("RackRail", a, 5.4, b, 6.4, 0.25, "#bdbdbd", "Metal")
		for g = 0, 6 do
			local p = kit:box("Garment", a - 2.6 + g * 0.85, 2.4, b, 0.25, 3, 2, bright(kit, i * 10 + g), "Fabric")
			p.ry = 0
		end
	end
	-- Two mannequins by the window.
	-- (Each on a round plinth and a steel stand: a dress flaring from the waist, a fitted top with
	-- its arms, a neck and a head, all one height with a shopper.)
	for _, a in { -W / 2 + 4, W / 2 - 4 } do
		local dress = bright(kit, a > 0 and 31 or 32)
		kit:pole("Stand", a, 0, 3, 0.3, 1.8, "#e9e4dc", "Marble")
		kit:pole("Pole", a, 0.3, 3, 1.2, 0.2, "#9e9e9e", "Metal")
		kit:box("Skirt", a, 1.5, 3, 1.9, 1.3, 1.3, dress, "Fabric")
		kit:box("SkirtTop", a, 2.8, 3, 1.5, 0.9, 1.0, dress, "Fabric")
		kit:box("Body", a, 3.7, 3, 1.5, 1.9, 0.85, dress, "Fabric")
		for _, e in { -1, 1 } do
			local arm = kit:box("Arm", a + e * 0.92, 3.75, 3, 0.36, 1.8, 0.42, "#efe9df")
			arm.rz = e * 0.08
		end
		kit:pole("Neck", a, 5.6, 3, 0.3, 0.36, "#efe9df")
		kit:ball("Head", a, 6.35, 3, 0.95, "#efe9df")
	end
	-- A table of folded shirts in piles.
	kit:box("DisplayTable", 0, 0, 6, 6, 2.6, 3, "#f5f5f5", "Wood", true)
	for i = 0, 3 do
		for h = 0, 2 do
			kit:box("Folded", -2.2 + i * 1.5, 2.6 + h * 0.3, 6, 1.3, 0.3, 1.6, bright(kit, 50 + i), "Fabric")
		end
	end
	-- A mirror and a fitting room at the back, the counter beside them.
	kit:box("Mirror", -W / 2 + 0.4, 0.5, D - 8, 0.2, 7, 3, "#e3f2fd", "Glass").t = 0.1
	kit:box("FittingWall", W / 2 - 6, 0, D - 6, 0.4, 9, 8, "#fbf6f3", nil, true)
	kit:rod("CurtainRail", W / 2 - 4, 9, D - 10, 4, 0.15, "#c9a227", "Metal")
	kit:box("Curtain", W / 2 - 4, 1, D - 10, 3.8, 8, 0.2, "#6a1b9a", "Fabric")
	counter(kit, -2, D - 5, 8, "#fafafa", "#ce93d8")
	kit:box("Rug", 0, 0.02, 14, math.min(W - 8, 18), 0.05, 10, "#f8bbd0", "Fabric")
end

FIT.gallery = function(kit)
	local W, D = kit.W, kit.D
	-- Paintings round the walls, a light over each.
	local n = math.max(2, math.floor(W / 10))
	for i = 0, n - 1 do
		local a = -W / 2 + W / n * (i + 0.5)
		local w = 5 + kit:r(i) * 2
		picture(kit, a, 4.5, nil, nil, w, 4 + kit:r(i + 40) * 2, i * 7)
		kit:box("Spot", a, 13.6, D - 3, 0.8, 0.8, 0.8, "#fff8e1", "Neon")
		cord(kit, a, 14.4, D - 3)
	end
	for _, side in { -1, 1 } do
		for i = 0, 1 do
			picture(kit, 0, 4.5, 10 + i * 9, side, 5, 4, 100 + i * 9 + side)
		end
	end
	-- Sculptures on plinths, and a bench to look from.
	for i, a in { -W / 4, W / 4 } do
		kit:box("Plinth", a, 0, 15, 2.6, 3.6, 2.6, "#fafafa", "Marble", true)
		if i == 1 then
			kit:ball("Sculpture", a, 5.2, 15, 2.6, "#b0bec5", "Metal")
			kit:ball("Sculpture", a + 0.6, 6.8, 15, 1.4, "#c9a227", "Metal")
		else
			local s = kit:pole("Sculpture", a, 3.6, 15, 3.6, 0.9, "#37474f", "Metal")
			s.rz = HALF_PI + 0.35
			kit:ball("Sculpture", a, 7.4, 15, 1.6, "#e53935")
		end
	end
	kit:box("Bench", 0, 1.4, 8, 7, 0.5, 2, "#212121", "Leather", true)
	kit:box("BenchLeg", -3, 0, 8, 0.3, 1.4, 1.6, "#212121", "Metal")
	kit:box("BenchLeg", 3, 0, 8, 0.3, 1.4, 1.6, "#212121", "Metal")
	kit:box("Desk", W / 2 - 5, 0, 4, 5, 3.2, 2, "#fafafa", "Wood", true)
	kit:box("Leaflets", W / 2 - 5, 3.2, 4, 1.6, 0.2, 1, "#ffcc80")
end

FIT.bagels = function(kit)
	local W, D = kit.W, kit.D
	local len = math.min(W * 0.75, 34)
	counter(kit, 0, 16, len, "#d7ccc8", "#bf6f2d")
	-- Wire baskets of bagels on the back wall.
	local baskets = math.floor((len - 4) / 4.4)
	for i = 0, baskets - 1 do
		local a = -len / 2 + 2.6 + i * 4.4
		for r = 0, 1 do
			local y = 4 + r * 3
			kit:box("Basket", a, y, D - 1.6, 3.6, 0.3, 2, "#9e9e9e", "Metal")
			kit:box("BasketFront", a, y, D - 2.5, 3.6, 1, 0.15, "#9e9e9e", "Metal")
			local tone = if (i + r) % 3 == 0 then "#d9a066" elseif (i + r) % 3 == 1 then "#8d5524" else "#f2d29b"
			for j = 0, 2 do
				local p = kit:pole("Bagel", a - 1.1 + j * 1.1, y + 0.3, D - 1.6, 0.5, 1, tone)
				p.rz = HALF_PI
				kit:pole("Hole", a - 1.1 + j * 1.1, y + 0.31, D - 1.6, 0.52, 0.32, "#5d4037")
			end
		end
	end
	-- The coffee machine and cups at one end.
	kit:box("Espresso", len / 2 - 3, 3.7, 16.2, 2.6, 2.2, 1.6, "#b0bec5", "Metal")
	for i = 0, 3 do
		kit:pole("Cup", len / 2 - 6 + i * 0.7, 3.7, 15.8, 0.7, 0.55, "#fafafa")
	end
	board(kit, 0, 10, 10, 3.6, "#3e2723", "FRESH BAGELS")
	cafeTable(kit, -W / 4, 7.5, "#ffe0b2", "#6d4c41", true, 3)
	cafeTable(kit, W / 4, 7.5, "#ffe0b2", "#6d4c41", true, 3)
end

FIT.sushi = function(kit)
	local W, D = kit.W, kit.D
	-- A conveyor counter round the chef: a loop of belt with plates going by.
	local lw, lb = math.min(W - 10, 30), 14
	local b0 = 9
	-- (The front run and the back run, then the two ends.)
	for _, b in { b0, b0 + lb } do
		kit:box("Conveyor", 0, 0, b, lw, 3.4, 1.8, "#8d6e63", "Wood", true)
	end
	for _, e in { -1, 1 } do
		kit:box("Conveyor", e * (lw / 2 - 0.9), 0, b0 + lb / 2, 1.8, 3.4, lb, "#8d6e63", "Wood", true)
	end
	local plates = { "#e53935", "#1e88e5", "#fdd835", "#43a047" }
	for i = 0, math.floor(lw / 2.4) - 1 do
		for _, b in { b0, b0 + lb } do
			local a = -lw / 2 + 1.6 + i * 2.4
			kit:pole("Plate", a, 3.4, b, 0.12, 1.4, plates[1 + (i % 4)])
			kit:box("Rice", a, 3.52, b, 0.9, 0.4, 0.5, "#fafafa")
			kit:box("Fish", a, 3.92, b, 0.95, 0.15, 0.55, if i % 2 == 0 then "#ff7043" else "#ef5350")
		end
	end
	-- Stools round the outside of the loop.
	for i = 0, math.floor(lw / 3.6) - 1 do
		stool(kit, -lw / 2 + 2 + i * 3.6, b0 - 2.2, "#212121")
	end
	-- The chef's board inside the loop, a fish tank on the back wall.
	kit:box("ChefTable", 0, 0, b0 + lb / 2, lw - 8, 3, 3, "#eeeeee", "Metal", true)
	kit:box("Board", 0, 3, b0 + lb / 2, 3, 0.25, 1.6, "#d7ccc8", "Wood")
	kit:box("Knife", 0.6, 3.3, b0 + lb / 2, 1.6, 0.08, 0.3, "#cfd8dc", "Metal")
	kit:box("Tank", -W / 2 + 6, 3, D - 1.8, 8, 4.6, 2.2, "#4fc3f7", "Glass").t = 0.45
	for i = 0, 4 do
		kit:ball("Fishy", -W / 2 + 3.5 + i * 1.2, 4.2 + (i % 3) * 1.1, D - 1.8, 0.5, if i % 2 == 0 then "#ff9800" else "#ffeb3b", "Neon")
	end
	kit:box("TankStand", -W / 2 + 6, 0, D - 1.8, 8, 3, 2.2, "#3e2723", "Wood", true)
	board(kit, W / 2 - 7, 9, 8, 3, "#1b1b1b", "SUSHI")
	for i = 0, 2 do
		local a = -W / 3 + i * W / 3
		kit:ball("Lantern", a, 12.4, D - 4, 1.6, "#fff3c4", "Neon")
		cord(kit, a, 13.2, D - 4)
	end
end

FIT.juice = function(kit)
	local W, D = kit.W, kit.D
	local len = math.min(W * 0.7, 30)
	counter(kit, 0, 17, len, "#ffffff", "#7cb342")
	-- Blenders whizzing on the counter.
	for i = 0, 2 do
		local a = -len / 2 + 3 + i * 3
		kit:box("BlenderBase", a, 3.7, 17, 1.2, 0.8, 1.2, "#37474f", "Metal")
		kit:pole("Jug", a, 4.5, 17, 1.8, 1, if i == 0 then "#ff9800" elseif i == 1 then "#e91e63" else "#8bc34a", "Glass").t = 0.2
	end
	-- Fruit piled in crates along the back.
	local fruit = { { "#ff9800", 0.9 }, { "#e53935", 0.9 }, { "#c0ca33", 0.7 }, { "#8e24aa", 0.6 }, { "#fdd835", 1.0 } }
	local crates = math.floor((len - 2) / 4.2)
	for i = 0, crates - 1 do
		local a = -len / 2 + 2.4 + i * 4.2
		kit:crate(kit:box("Crate", a, 0, D - 2.5, 3.8, 2.6, 3, "#a1887f", "WoodPlanks", true))
		local f = fruit[1 + i % #fruit]
		for x = 0, 2 do
			for z = 0, 1 do
				kit:ball("Fruit", a - 1.1 + x * 1.1, 2.6 + (f[2] :: number) / 2, D - 3.1 + z * 1.2, f[2] :: number, f[1] :: string)
			end
		end
	end
	board(kit, 0, 8.5, 12, 4, "#33691e", "SMOOTHIES")
	-- Stools at a window ledge, and plants.
	-- (Either side of the door.)
	local side = (W - 6) / 2 - 4
	if side > 3 then
		for _, s in { -1, 1 } do
			-- (Against the glass, on a leg at each end.)
			kit:box("Ledge", s * (4 + side / 2), 3.3, 1.15, side, 0.3, 2, "#fafafa", "Wood", true)
			for _, e in { -1, 1 } do
				kit:box("LedgeLeg", s * (4 + side / 2) + e * (side / 2 - 0.4), 0, 1.6, 0.3, 3.3, 0.3, "#9e9e9e", "Metal")
			end
			for i = 0, math.floor(side / 3.4) - 1 do
				stool(kit, s * (5.5 + i * 3.4), 3.9, "#fdd835", 0, -1)
			end
		end
	end
	plant(kit, -W / 2 + 2.5, D - 6, 1.2)
	plant(kit, W / 2 - 2.5, D - 6, 1.2)
end

FIT.vinyl = function(kit)
	local W, D = kit.W, kit.D
	-- Bins of records in rows down the shop.
	local rows = math.max(1, math.floor((W - 8) / 9))
	for i = 0, rows - 1 do
		local a = -W / 2 + 6 + i * 9
		for j = 0, 1 do
			local b = 8 + j * 8
			kit:box("Bin", a, 0, b, 6, 3, 2.6, "#5d4037", "WoodPlanks", true)
			for r = 0, 9 do
				local p = kit:box("Record", a - 2.6 + r * 0.55, 2.2, b, 0.12, 2.4, 2.4, bright(kit, i * 40 + j * 20 + r), "SmoothPlastic")
				p.rz = -0.15
			end
		end
	end
	-- A listening post: turntable on a stand, headphones.
	kit:box("Stand", W / 2 - 5, 0, D - 5, 4, 3.2, 3, "#212121", "Wood", true)
	kit:pole("Platter", W / 2 - 5.4, 3.2, D - 5, 0.25, 2.4, "#111111", "SmoothPlastic")
	kit:pole("Label", W / 2 - 5.4, 3.45, D - 5, 0.05, 0.8, "#e53935")
	local arm = kit:box("Arm", W / 2 - 4, 3.6, D - 5.4, 0.15, 0.15, 1.8, "#bdbdbd", "Metal")
	arm.ry = 0.5
	kit:rod("Headphones", W / 2 - 3.6, 3.6, D - 4, 1.2, 0.5, "#424242")
	-- Posters on the walls and a sofa.
	for i = 0, math.max(1, math.floor(W / 12)) - 1 do
		local a = -W / 2 + 6 + i * 12
		local p = kit:box("Poster", a, 6, D - 0.6, 5, 6.5, 0.1, bright(kit, 300 + i))
		p.text = if i % 2 == 0 then "LIVE" else "NEW"
	end
	kit:box("Sofa", -W / 2 + 6, 0, D - 3, 8, 2, 3, "#8d6e63", "Leather", true)
	kit:box("SofaBack", -W / 2 + 6, 2, D - 1.8, 8, 2.4, 0.8, "#8d6e63", "Leather")
	counter(kit, 0, D - 8, 8, "#424242", "#212121")
end

FIT.shoes = function(kit)
	local W, D = kit.W, kit.D
	-- Walls of shoes: little two-tone pairs on every shelf.
	local function pair(k: Kit, a: number, y: number, b: number, n: number)
		-- (A pair side by side, soles showing white under them.)
		k:box("Sole", a, y, b, 1.05, 0.14, 1.1, "#fafafa")
		k:box("Shoes", a, y + 0.14, b, 0.95, 0.42, 1, bright(k, 500 + n), "Fabric")
	end
	shelves(kit, "left", 4, D - 4, 4, "#fafafa", pair, 2.2)
	shelves(kit, "right", 4, D - 4, 4, "#fafafa", pair, 2.2)
	shelves(kit, "back", -math.min(W / 2 - 6, 18), math.min(W / 2 - 6, 18), 4, "#fafafa", pair, 2.2)
	-- Benches to try them on, a foot gauge, a mirror, a pile of boxes.
	for i, a in { -W / 6, W / 6 } do
		kit:box("Bench", a, 0, 13, 7, 1.8, 2, "#ad1457", "Leather", true)
		kit:box("Gauge", a + (i == 1 and 4.4 or -4.4), 0, 13, 1, 0.3, 2.2, "#9e9e9e", "Metal")
	end
	kit:box("Mirror", 0, 0.2, 13, 2.2, 3, 0.15, "#e3f2fd", "Glass").t = 0.1
	for h = 0, 4 do
		kit:box("ShoeBox", W / 2 - 6, h * 1.1, 6, 2.2, 1, 1.4, if h % 2 == 0 then "#ff7043" else "#ffffff")
	end
	counter(kit, -W / 2 + 7, D - 8, 6, "#fafafa", "#ad1457")
end

FIT.optics = function(kit)
	local W, D = kit.W, kit.D
	-- Glass cases of frames.
	local cases = math.min(5, math.max(2, math.floor(W / 11)))
	for i = 0, cases - 1 do
		local a = -W / 2 + W / cases * (i + 0.5)
		kit:box("Case", a, 0, 10, 6, 3, 2.6, "#eceff1", "Wood", true)
		kit:box("CaseGlass", a, 3, 10, 6, 1.4, 2.6, "#e3f2fd", "Glass").t = 0.55
		for g = 0, 3 do
			local ga = a - 2.2 + g * 1.45
			kit:box("Rim", ga - 0.3, 3.15, 10, 0.5, 0.35, 0.08, if g % 2 == 0 then "#212121" else "#8d6e63")
			kit:box("Rim", ga + 0.3, 3.15, 10, 0.5, 0.35, 0.08, if g % 2 == 0 then "#212121" else "#8d6e63")
			kit:box("Bridge", ga, 3.3, 10, 0.2, 0.06, 0.08, "#212121")
		end
	end
	-- Racks of frames on the back wall, an eye chart, the test chair.
	shelves(kit, "back", -W / 2 + 4, W / 2 - 14, 4, "#fafafa", function(k, a, y, b, n)
		k:box("Rim", a - 0.3, y + 0.1, b - 0.6, 0.5, 0.35, 0.08, if n % 3 == 0 then "#212121" elseif n % 3 == 1 then "#1565c0" else "#c62828")
		k:box("Rim", a + 0.3, y + 0.1, b - 0.6, 0.5, 0.35, 0.08, if n % 3 == 0 then "#212121" elseif n % 3 == 1 then "#1565c0" else "#c62828")
	end, 2.4)
	board(kit, W / 2 - 6, 5, 4, 6, "#ffffff", "E  F P  T O Z")
	kit.out[#kit.out].tc = "#111111"
	kit:box("ExamSeat", W / 2 - 6, 0, D - 9, 3, 2.2, 3, "#1565c0", "Leather", true)
	kit:box("ExamBack", W / 2 - 6, 2.2, D - 10.2, 3, 3.6, 0.6, "#1565c0", "Leather")
	kit:pole("Phoropter", W / 2 - 6, 4.8, D - 11.4, 0.6, 1.6, "#424242", "Metal")
	for _, s in { -1, 1 } do
		kit:box("Mirror", s * (W / 2 - 0.4), 2.5, 6, 0.2, 5, 2.4, "#e3f2fd", "Glass").t = 0.1
	end
	counter(kit, -W / 2 + 8, D - 6, 7, "#fafafa", "#1565c0")
end

FIT.bistro = function(kit)
	local W, D = kit.W, kit.D
	-- Round tables in white cloths, a candle on each.
	local cols = math.min(5, math.max(1, math.floor((W - 6) / 9)))
	for i = 0, cols - 1 do
		for j = 0, 1 do
			local a, b = -W / 2 + 3 + (i + 0.5) * (W - 6) / cols, 7 + j * 8
			cafeTable(kit, a, b, "#ffffff", "#5d4037", true, 2)
			kit:pole("Cloth", a, 1.4, b, 1.2, 3.4, "#fafafa", "Fabric")
			kit:pole("Candle", a, 2.7, b, 0.6, 0.25, "#fff8e1")
			kit:ball("Flame", a, 3.45, b, 0.25, "#ffb300", "Neon")
		end
	end
	-- The bar along the back, bottles in a rack, a chalkboard.
	kit:box("Bar", 0, 0, D - 5, W * 0.6, 3.6, 2, "#4e342e", "Wood", true)
	kit:box("BarTop", 0, 3.6, D - 5, W * 0.6 + 0.4, 0.3, 2.4, "#3e2723", "Wood")
	for i = 0, math.min(8, math.floor(W * 0.6 / 3)) - 1 do
		stool(kit, -W * 0.3 + 1.5 + i * 3, D - 7.4, "#795548")
	end
	local rackW = math.min(W * 0.5, 18)
	kit:box("WineRack", 0, 4, D - 0.9, rackW, 7, 1.2, "#3e2723", "Wood")
	for r = 0, 3 do
		for c = 0, math.floor(rackW / 1.6) - 1 do
			kit:rod("Wine", -rackW / 2 + 0.8 + c * 1.6, 4.9 + r * 1.6, D - 1.2, 0.4, 0.5, if (r + c) % 3 == 0 then "#880e4f" else "#1b5e20", "Glass").ry = HALF_PI
		end
	end
	-- (The day's board beside the wine rack, never in front of it.)
	local tw = math.min(6, W / 2 - rackW / 2 - 1.6)
	board(kit, rackW / 2 + 0.6 + tw / 2, 6, tw, 4, "#263238", "TODAY")
	for i = 0, 2 do
		local a = -W / 3 + i * W / 3
		kit:rod("Cord", a, 13.6, 11, 3.4, 0.1, "#212121").rz = HALF_PI
		kit:ball("Pendant", a, 11.6, 11, 1.4, "#ffe0b2", "Neon")
	end
end

FIT.games = function(kit)
	local W, D = kit.W, kit.D
	-- Arcade cabinets along one wall, screens glowing.
	local n = math.max(2, math.floor((W - 10) / 5))
	for i = 0, n - 1 do
		local a = -W / 2 + 4 + i * 5
		local c = bright(kit, 600 + i)
		kit:box("Cabinet", a, 0, D - 2.5, 3.4, 7.6, 3, c, "SmoothPlastic", true)
		kit:box("Screen", a, 4.2, D - 4.05, 2.6, 2.2, 0.1, "#4dd0e1", "Neon")
		kit:box("Marquee", a, 6.8, D - 4.05, 3, 0.7, 0.1, "#fff176", "Neon")
		kit:box("Controls", a, 3.4, D - 4.3, 3, 0.4, 1, "#212121")
		kit:ball("Stick", a - 0.6, 3.95, D - 4.4, 0.35, "#e53935")
		kit:ball("Button", a + 0.6, 3.9, D - 4.4, 0.25, "#fdd835")
	end
	-- Shelves of game boxes, a TV with a console and beanbags.
	shelves(kit, "left", 4, D - 6, 3, "#37474f", function(k, a, y, b, m)
		k:box("GameBox", a, y, b, 0.3, 1.6, 1.2, bright(k, 700 + m))
	end, 0.8)
	kit:box("TV", W / 2 - 0.6, 4, 12, 0.3, 4.4, 7.4, "#111111")
	kit:box("TVScreen", W / 2 - 0.8, 4.2, 12, 0.05, 4, 7, "#7e57c2", "Neon")
	-- (A racing game on it: a dusk sky, the road running off to a low sun, a car on the road.)
	kit:box("TVRoad", W / 2 - 0.84, 4.2, 12, 0.03, 1.5, 7, "#37474f")
	kit:box("TVLine", W / 2 - 0.86, 4.85, 12, 0.02, 0.12, 5.6, "#fff59d", "Neon")
	kit:box("TVSun", W / 2 - 0.84, 6.4, 13.4, 0.03, 0.9, 0.9, "#ffb74d", "Neon")
	kit:box("TVCar", W / 2 - 0.87, 4.55, 11.4, 0.04, 0.6, 1.2, "#e53935")
	kit:box("TVCarTop", W / 2 - 0.87, 5.15, 11.5, 0.04, 0.35, 0.7, "#b71c1c")
	kit:box("Console", W / 2 - 2, 0, 12, 2, 2, 5, "#212121", nil, true)
	for i = 0, 1 do
		kit:ball("Beanbag", W / 2 - 8, 1.5, 9.5 + i * 5, 3, if i == 0 then "#ff7043" else "#26c6da", "Fabric")
	end
	counter(kit, -1, 6, 8, "#37474f", "#283593")
	kit:box("Rug", W / 2 - 7, 0.02, 12, 8, 0.05, 10, "#5c6bc0", "Fabric")
end

FIT.florist = function(kit)
	local W, D = kit.W, kit.D
	-- Buckets of flowers in tiers by the window and along the walls.
	local function bucket(a: number, y0: number, b: number, k: number)
		kit:pole("Bucket", a, y0, b, 1.4, 1.4, "#90a4ae", "Metal")
		local c = bright(kit, 800 + k)
		for s = 0, 2 do
			local sa, sb = a + (hash(k, s) - 0.5) * 0.8, b + (hash(k, s + 9) - 0.5) * 0.8
			kit:pole("Stem", sa, y0 + 1.2, sb, 1.6, 0.12, "#558b2f")
			kit:ball("Bloom", sa, y0 + 2.9, sb, 0.7, c)
		end
	end
	-- (Either side of the door.)
	for i = 0, math.min(8, math.floor((W - 6) / 2.6)) - 1 do
		local a = -W / 2 + 3.6 + i * 2.6
		if math.abs(a) < 5 then
			continue
		end
		kit:box("Step", a, 0, 4, 2.4, 1, 2, "#8d6e63", "WoodPlanks", true)
		bucket(a, 1, 4, i)
	end
	for _, side in { -1, 1 } do
		for i = 0, 4 do
			bucket(side * (W / 2 - 1.5), 0, 9 + i * 3, 50 + i * 3 + side)
		end
	end
	-- A cooler of roses, a workbench with wrapping paper and ribbon, hanging pots.
	cabinet(kit, -W / 2 + 6, 8, 8, 2.8, "#eceff1")
	kit:box("CoolerGlass", -W / 2 + 6, 0.5, D - 3.45, 7.4, 7, 0.1, "#e1f5fe", "Glass").t = 0.4
	coolerShelves(kit, -W / 2 + 6, 8, 2.8, { 1.6, 1.6 + 2.4, 1.6 + 4.8 })
	for r = 0, 2 do
		for c = 0, 4 do
			kit:ball("Rose", -W / 2 + 3.2 + c * 1.4, 1.6 + r * 2.4, D - 2.4, 0.8, if r == 1 then "#ffffff" else "#d81b60")
		end
	end
	kit:box("Workbench", 4, 0, D - 6, 10, 3.2, 3, "#a1887f", "Wood", true)
	kit:rod("PaperRoll", 4, 3.6, D - 5.5, 6, 0.8, "#f8bbd0")
	kit:box("Ribbon", 1, 3.2, D - 6.6, 1, 0.3, 1, "#e53935")
	for i = 0, 2 do
		local a = -W / 4 + i * W / 4
		kit:rod("Chain", a, (12.2 + kit.H) / 2, 14, kit.H - 12.2, 0.1, "#757575").rz = HALF_PI
		kit:pole("HangPot", a, 11, 14, 1.2, 1.6, "#a1887f")
		kit:ball("Trail", a, 11.2, 14, 2.4, "#689f38", "Grass")
	end
	counter(kit, W / 2 - 7, D - 6, 6, "#fafafa", "#43a047")
end

FIT.tea = function(kit)
	local W, D = kit.W, kit.D
	-- Low tables on a raised floor, cushions round them, a teapot and cups.
	kit:box("Platform", 0, 0, 13, W - 4, 0.8, 14, "#d7ccc8", "WoodPlanks", true)
	local n = math.min(4, math.max(1, math.floor((W - 6) / 10)))
	for i = 0, n - 1 do
		local a = -W / 2 + 3 + (i + 0.5) * (W - 6) / n
		for j = 0, 1 do
			local b = 9.5 + j * 7
			kit:box("LowTable", a, 0.8, b, 4, 1.2, 2.6, "#5d4037", "Wood", true)
			for _, s in { -1, 1 } do
				kit:box("Cushion", a, 0.8, b + s * 2.4, 2, 0.5, 1.6, "#689f38", "Fabric")
			end
			kit:ball("Teapot", a, 2.5, b, 1, "#eceff1")
			kit:rod("Spout", a + 0.7, 2.6, b, 0.7, 0.2, "#eceff1").rz = 0.6
			for _, s in { -1, 1 } do
				kit:pole("Cup", a + s * 1.2, 2, b + 0.4, 0.4, 0.45, "#a5d6a7")
			end
		end
	end
	-- Paper screens on the walls, shelves of tea tins, a bonsai.
	for _, side in { -1, 1 } do
		kit:box("Screen", side * (W / 2 - 0.5), 1, 13, 0.2, 9, 14, "#fff8e1", "Fabric")
		for g = 0, 3 do
			kit:box("Lattice", side * (W / 2 - 0.7), 1, 6.5 + g * 4.3, 0.15, 9, 0.25, "#5d4037", "Wood")
		end
		kit:box("Lattice", side * (W / 2 - 0.7), 5.5, 13, 0.15, 0.25, 14, "#5d4037", "Wood")
	end
	shelves(kit, "back", -W / 2 + 3, W / 2 - 10, 3, "#6d4c41", function(k, a, y, b, m)
		k:pole("Tin", a, y, b, 1.2, 0.9, if m % 3 == 0 then "#2e7d32" elseif m % 3 == 1 then "#c62828" else "#f9a825", "Metal")
	end, 1.4)
	kit:box("BonsaiTable", W / 2 - 5, 0, D - 3, 3, 2.6, 2, "#3e2723", "Wood", true)
	kit:pole("BonsaiPot", W / 2 - 5, 2.6, D - 3, 0.6, 1.8, "#455a64")
	local t = kit:pole("BonsaiTrunk", W / 2 - 5, 3.2, D - 3, 1.4, 0.3, "#5d4037")
	t.rz = HALF_PI + 0.4
	kit:ball("BonsaiLeaves", W / 2 - 4.5, 4.8, D - 3, 1.8, "#33691e", "Grass")
	counter(kit, W / 2 - 6, D - 8, 6, "#d7ccc8", "#5d4037")
end

FIT.burgers = function(kit)
	local W, D = kit.W, kit.D
	local len = math.min(W * 0.75, 34)
	counter(kit, 0, 17, len, "#fafafa", "#d84315")
	-- A burger on a tray, up on the counter.
	local function burger(a: number, y: number, b: number)
		kit:pole("Bun", a, y, b, 0.3, 1.2, "#d9a066")
		kit:pole("Patty", a, y + 0.3, b, 0.25, 1.25, "#5d4037")
		kit:pole("Lettuce", a, y + 0.55, b, 0.1, 1.3, "#7cb342")
		kit:ball("BunTop", a, y + 0.85, b, 1.25, "#e0a85c").h = 0.7
	end
	for i = 0, 1 do
		kit:box("Tray", -len / 4 + i * 4, 3.7, 16.4, 2.6, 0.1, 1.8, "#c62828")
		burger(-len / 4 + i * 4 - 0.5, 3.8, 16.4)
		kit:box("Fries", -len / 4 + i * 4 + 0.7, 3.8, 16.4, 0.7, 1, 0.5, "#fdd835")
	end
	-- The kitchen: grill, fryer, the soda fountain.
	kit:box("Grill", -len / 2 + 4, 0, D - 2.2, 6, 3.4, 2.8, "#616161", "Metal", true)
	kit:box("Hotplate", -len / 2 + 4, 3.4, D - 2.2, 6, 0.15, 2.6, "#212121", "Metal")
	kit:box("Fryer", -len / 2 + 9, 0, D - 2.2, 3, 3.6, 2.6, "#9e9e9e", "Metal", true)
	kit:box("Oil", -len / 2 + 9, 3.6, D - 2.2, 2.4, 0.05, 2, "#ffca28")
	kit:box("Fountain", len / 2 - 3, 3.7, 17.4, 3.4, 3, 1.4, "#cfd8dc", "Metal")
	for i = 0, 2 do
		kit:box("Tap", len / 2 - 4.1 + i * 1.1, 4.8, 16.6, 0.8, 1, 0.1, bright(kit, 900 + i), "Neon")
	end
	-- (A header strip over the menu screens, MORE.burgers.)
	board(kit, 0, 12.75, math.min(len - 4, 18), 1.9, "#bf360c", "BURGERS FRIES SHAKES")
	-- Booths by the window.
	local booths = math.max(1, math.floor((W - 4) / 11))
	for i = 0, booths - 1 do
		local a = -W / 2 + 2 + (i + 0.5) * (W - 4) / booths
		kit:box("BoothTable", a, 2.5, 7, 3, 0.25, 4.4, "#fafafa", "SmoothPlastic", true)
		kit:pole("BoothLeg", a, 0, 7, 2.5, 0.4, "#9e9e9e", "Metal")
		for _, s in { -1, 1 } do
			kit:box("BoothSeat", a + s * 3, 0, 7, 2.4, 1.8, 4.4, "#c62828", "Leather", true)
			kit:box("BoothBack", a + s * 4, 1.8, 7, 0.6, 3, 4.4, "#c62828", "Leather")
		end
	end
end

FIT.books = function(kit)
	local W, D = kit.W, kit.D
	-- Books, shelf after shelf: rows of spines.
	local function book(k: Kit, a: number, y: number, b: number, n: number)
		-- (A run of a few books together, a little taller or shorter than the next run.)
		local h = 1.3 + hash(k.seed + n, 3) * 0.6
		local wall = math.abs(a) > k.W / 2 - 3
		k:box("Books", a, y, b, if wall then 1.2 else 1.4, h, if wall then 1.4 else 1.2, bright(k, 1000 + n))
	end
	shelves(kit, "left", 3, D - 2, 5, "#5d4037", book, 1.5)
	shelves(kit, "right", 3, D - 8, 5, "#5d4037", book, 1.5)
	shelves(kit, "back", -math.min(W / 2 - 4, 22), math.min(W / 2 - 4, 22), 5, "#5d4037", book, 1.5)
	-- An island shelf in the middle, a table of new books, a reading chair and lamp.
	if W > 30 then
		kit:box("Island", 0, 0, 16, 10, 5, 2.2, "#6d4c41", "Wood", true)
		for i = 0, 8 do
			for _, s in { -1, 1 } do
				kit:box("Books", -5 + 0.55 + i * 1.1, 2.6, 16 + s * 0.78, 1, 1.6, 0.56, bright(kit, 1200 + i * 2 + s))
			end
		end
	end
	kit:box("NewTable", -W / 5, 0, 7, 6, 2.6, 3, "#8d6e63", "Wood", true)
	for i = 0, 3 do
		for h = 0, 2 do
			kit:box("Stack", -W / 5 - 2.2 + i * 1.5, 2.6 + h * 0.35, 7, 1.2, 0.35, 1.6, bright(kit, 1300 + i * 3 + h))
		end
	end
	kit:box("Armchair", W / 2 - 5, 0, D - 12, 3.4, 2, 3.4, "#33691e", "Fabric", true)
	kit:box("ArmBack", W / 2 - 5, 2, D - 10.6, 3.4, 2.6, 0.7, "#33691e", "Fabric")
	kit:pole("LampStand", W / 2 - 2.5, 0, D - 12, 6, 0.2, "#424242", "Metal")
	kit:pole("LampShade", W / 2 - 2.5, 6, D - 12, 1.2, 1.6, "#fff3c4", "Neon")
	local ladder = kit:box("Ladder", -W / 2 + 3, 0, D / 2, 0.3, 10, 1.4, "#8d6e63", "Wood")
	ladder.rz = -0.2
	counter(kit, -W / 2 + 7.5, 8, 7, "#d7ccc8", "#5d4037")
end

FIT.hotel = function(kit)
	local W, D = kit.W, kit.D
	-- The reception desk with its bell, room keys on the wall behind.
	local len = math.min(W * 0.5, 16)
	kit:box("Desk", 0, 0, D - 6, len, 3.6, 2.6, "#3e2723", "Wood", true)
	kit:box("DeskTop", 0, 3.6, D - 6, len + 0.4, 0.3, 3, "#e0d6c8", "Marble")
	kit:ball("Bell", len / 2 - 1.5, 4.1, D - 6.4, 0.6, "#c9a227").h = 0.4
	-- (Clear of the lift doors on the same wall: in a narrower lobby it ran across them.)
	local kr = math.min((len - 2) / 2, W / 2 - 14.4)
	local kl = math.min(-(len - 2) / 2, kr - 6)
	kit:box("KeyBoard", (kl + kr) / 2, 5, D - 0.7, kr - kl, 4, 0.3, "#5d4037", "Wood")
	for r = 0, 2 do
		for c = 0, math.floor((kr - kl - 2) / 1.2) do
			kit:box("Key", kl + 1 + c * 1.2, 5.6 + r * 1.2, D - 0.95, 0.2, 0.6, 0.1, "#c9a227", "Metal")
		end
	end
	board(kit, 0, 10.5, 10, 2.4, "#c9a227", "RECEPTION")
	kit.out[#kit.out].tc = "#3e2723"
	-- A lounge: sofas round a rug and a coffee table, a tall plant.
	kit:box("Rug", -W / 4, 0.02, 10, math.min(12, W / 2 - 1), 0.05, 9, "#8d6e63", "Fabric")
	for _, s in { -1, 1 } do
		kit:box("Sofa", -W / 4, 0, 10 + s * 4, 8, 1.8, 2.6, "#455a64", "Fabric", true)
		kit:box("SofaBack", -W / 4, 1.8, 10 + s * 5.1, 8, 2, 0.6, "#455a64", "Fabric")
	end
	kit:box("CoffeeTable", -W / 4, 0, 10, 4, 1.4, 2.4, "#3e2723", "Wood", true)
	kit:box("Magazines", -W / 4, 1.4, 10, 1.2, 0.15, 1, "#e53935")
	plant(kit, -W / 2 + 2.5, D - 3, 1.6)
	-- The lift doors on the back wall, and a luggage cart.
	for i = 0, 1 do
		local a = W / 2 - 6 - i * 5.5
		kit:box("LiftFrame", a, 0, D - 0.7, 4.6, 8, 0.3, "#9e9e9e", "Metal")
		kit:box("LiftDoor", a - 1, 0.2, D - 0.9, 1.9, 7.4, 0.1, "#cfd8dc", "Metal")
		kit:box("LiftDoor", a + 1, 0.2, D - 0.9, 1.9, 7.4, 0.1, "#cfd8dc", "Metal")
		kit:box("LiftLight", a, 8.4, D - 0.9, 1, 0.4, 0.1, "#fff176", "Neon")
	end
	local ca, cb = W / 2 - 5, 8
	kit:box("CartBase", ca, 0.6, cb, 3.4, 0.3, 2.2, "#c9a227", "Metal")
	for _, s in { -1, 1 } do
		kit:pole("CartPost", ca + s * 1.5, 0.9, cb, 5, 0.2, "#c9a227", "Metal")
	end
	kit:rod("CartBar", ca, 5.9, cb, 3.2, 0.2, "#c9a227", "Metal")
	kit:box("Case", ca - 0.6, 0.9, cb, 1.8, 2.4, 1.2, "#6d4c41", "Leather")
	kit:box("Case", ca + 0.8, 0.9, cb, 1.2, 1.8, 1.4, "#1565c0", "Leather")
	for _, s in { -1, 1 } do
		for _, e in { -1, 1 } do
			kit:pole("Wheel", ca + s * 1.4, 0, cb + e * 0.9, 0.6, 0.3, "#212121").rz = 0
		end
	end
end

FIT.bank = function(kit)
	local W, D = kit.W, kit.D
	-- Tellers behind a counter with glass screens.
	local len = math.min(W - 8, 30)
	kit:box("TellerCounter", 0, 0, D - 9, len, 3.8, 2.4, "#5d4037", "Wood", true)
	kit:box("TellerTop", 0, 3.8, D - 9, len + 0.4, 0.3, 2.8, "#eeeeee", "Marble")
	local windows = math.max(2, math.floor(len / 7))
	for i = 0, windows - 1 do
		local a = -len / 2 + (i + 0.5) * len / windows
		kit:box("Screen", a, 4.1, D - 9, len / windows - 0.6, 4, 0.15, "#e3f2fd", "Glass").t = 0.5
		kit:box("TellerSign", a, 8.4, D - 9, 2.6, 0.9, 0.2, "#1b5e20").text = tostring(i + 1)
	end
	for i = 0, windows - 1 do
		kit:box("Divider", -len / 2 + i * len / windows, 4.1, D - 9, 0.3, 4.4, 2.4, "#5d4037", "Wood")
	end
	-- The vault door on the back wall: a big steel disc with a wheel.
	local va = -W / 2 + 7
	-- (Cylinders lie along a: turned a quarter about y, they face the room.)
	kit:rod("Vault", va, 5.6, D - 0.8, 1, 9, "#90a4ae", "DiamondPlate").ry = HALF_PI
	kit:rod("VaultHub", va, 5.6, D - 1.6, 0.8, 1.6, "#cfd8dc", "Metal").ry = HALF_PI
	for k = 0, 2 do
		local spoke = kit:box("Spoke", va, 3.6, D - 2, 0.3, 4, 0.3, "#cfd8dc", "Metal")
		spoke.rz = k * math.pi / 3
	end
	-- Queue posts and ropes, an ATM, a desk with chairs.
	for i = 0, 4 do
		local a = -len / 2 + 2 + i * (len - 4) / 4
		kit:pole("QueuePost", a, 0, 12, 3, 0.4, "#c9a227", "Metal")
		if i < 4 then
			kit:rod("Rope", a + (len - 4) / 8, 2.6, 12, (len - 4) / 4 - 0.4, 0.2, "#b71c1c", "Fabric")
		end
	end
	kit:box("ATM", W / 2 - 3, 0, 4, 3, 6.4, 2, "#455a64", "Metal", true)
	kit:box("ATMScreen", W / 2 - 3, 3.6, 2.95, 2, 1.4, 0.1, "#81d4fa", "Neon")
	kit:desk("Desk", -W / 2 + 6, 0, 9, 5, 2.6, 2.6, "#5d4037", "Wood", true, 1)
	for _, s in { -1, 1 } do
		kit:chair("Chair", -W / 2 + 6 + s * 1.2, 0, 6.6, 1.8, 1.8, 1.8, "#263238", "Leather", true, 0, 1)
	end
	plant(kit, W / 2 - 3, D - 3, 1.4)
end

FIT.pharmacy = function(kit)
	local W, D = kit.W, kit.D
	-- Aisles of shelves of little boxes and bottles.
	local aisles = math.min(4, math.max(1, math.floor((W - 6) / 9)))
	for i = 0, aisles - 1 do
		local a = -W / 2 + 4 + (i + 0.5) * (W - 8) / aisles
		kit:box("Aisle", a, 0, 12, 2.4, 6.4, 12, "#eceff1", "Metal", true)
		for s = -1, 1, 2 do
			for r = 0, 2 do
				for c = 0, 3 do
					local col = bright(kit, 1400 + i * 100 + r * 10 + c + (s > 0 and 50 or 0))
					kit:box("Products", a + s * 1.35, 1 + r * 2, 7.5 + c * 2.9, 0.3, 1.2, 2.6, col)
				end
			end
		end
	end
	-- The dispensary counter at the back, under a green cross.
	counter(kit, 0, D - 6, math.min(W - 8, 20), "#ffffff", "#00897b")
	shelves(kit, "back", -math.min(W / 2 - 4, 16), math.min(W / 2 - 4, 16), 4, "#ffffff", function(k, a, y, b, m)
		k:pole("Pill", a, y, b, 1, 0.7, if m % 2 == 0 then "#ffffff" else "#ff8a65")
	end, 1.6)
	kit:box("CrossV", W / 2 - 6, 9.4, D - 0.8, 1.2, 3.6, 0.3, "#00e676", "Neon")
	kit:box("CrossH", W / 2 - 6, 10.6, D - 0.8, 3.6, 1.2, 0.3, "#00e676", "Neon")
	-- Waiting chairs and a scale by the door.
	for i = 0, 2 do
		local a = -W / 2 + 3 + i * 2.2
		if a < -5 then
			kit:chair("Chair", a, 0, 3, 1.8, 1.8, 1.8, "#4db6ac", "Fabric", true, 0, 1)
		end
	end
	kit:box("Scale", W / 2 - 3, 0, 3, 2.2, 0.4, 2.2, "#bdbdbd", "Metal")
	kit:pole("ScalePost", W / 2 - 3, 0.4, 3.9, 4, 0.3, "#bdbdbd", "Metal")
	kit:box("ScaleFace", W / 2 - 3, 4.4, 3.9, 1.4, 1.4, 0.2, "#ffffff")
end

FIT.gym = function(kit)
	local W, D = kit.W, kit.D
	-- Treadmills in a row by the window.
	local n = math.max(2, math.floor((W - 6) / 5))
	for i = 0, n - 1 do
		local a = -W / 2 + 4 + i * 5
		if math.abs(a) < 6 then
			continue -- (the way in)
		end
		kit:box("TreadBase", a, 0, 5, 3, 0.8, 6, "#212121", "Metal", true)
		kit:box("Belt", a, 0.8, 5.4, 2.4, 0.1, 4.8, "#424242", "Rubber")
		for _, s in { -1, 1 } do
			kit:pole("Upright", a + s * 1.3, 0.8, 2.4, 4, 0.25, "#9e9e9e", "Metal")
		end
		kit:box("Console", a, 4.6, 2.4, 2.8, 1, 0.6, "#37474f")
		kit:box("ConsoleScreen", a, 4.8, 2.05, 1.4, 0.6, 0.1, "#69f0ae", "Neon")
	end
	-- Mats, a weight bench with a barbell, a rack of dumbbells, a punch bag.
	kit:box("Mat", -W / 4, 0.02, 15, 10, 0.2, 7, "#1565c0", "Rubber")
	local ba = W / 4
	kit:box("BenchPad", ba, 1.4, 15, 1.4, 0.5, 5, "#c62828", "Leather", true)
	kit:box("BenchFrame", ba, 0, 15, 0.4, 1.4, 4, "#212121", "Metal")
	for _, s in { -1, 1 } do
		kit:pole("Rack", ba + s * 2, 0, 12.4, 4.4, 0.3, "#9e9e9e", "Metal")
	end
	kit:rod("Bar", ba, 4.2, 12.4, 8, 0.25, "#bdbdbd", "Metal")
	for _, s in { -1, 1 } do
		local p = kit:rod("Plate", ba + s * 3.4, 4.2, 12.4, 0.5, 2.6, "#212121", "Rubber")
		p.d = 2.6
	end
	kit:box("DumbbellRack", 0, 0, D - 2, math.min(W - 8, 16), 2.6, 2, "#424242", "Metal", true)
	for i = 0, math.floor(math.min(W - 8, 16) / 1.8) - 1 do
		local a = -math.min(W - 8, 16) / 2 + 1 + i * 1.8
		kit:rod("Handle", a, 2.9, D - 2, 1.2, 0.25, "#9e9e9e", "Metal").ry = HALF_PI
		for _, e in { -0.5, 0.5 } do
			kit:box("Bell", a, 2.6, D - 2 + e, 0.8, 0.7, 0.3, "#212121", "Rubber")
		end
	end
	kit:box("Mirror", 0, 3, D - 0.5, W - 8, 5.6, 0.15, "#e3f2fd", "Glass").t = 0.1
	kit:rod("Chain", W / 2 - 4, 13.6, D - 8, 3, 0.1, "#757575").rz = HALF_PI
	kit:pole("PunchBag", W / 2 - 4, 6, D - 8, 6, 2, "#b71c1c", "Leather", true)
	board(kit, -W / 2 + 6, 9, 8, 2.6, "#212121", "NO PAIN NO GAIN")
end


-- ---- The detail pass: more in every shop ------------------------------------------------------

-- Small things every shop has, in the same places: a baseboard round the walls, an OPEN sign glowing
-- in the window, a clock, an extinguisher by the door, a bin, a speaker and a smoke alarm overhead,
-- and a welcome mat inside the door.
local function fittings(kit: Kit, info: any, kind: string)
	local W, D, H = kit.W, kit.D, kit.H
	local trim = "#5d4037"
	kit:box("Baseboard", 0, 0.08, D - 0.5, W - 0.6, 0.5, 0.15, trim, "Wood")
	for _, s in { -1, 1 } do
		kit:box("Baseboard", s * (W / 2 - 0.42), 0.08, D / 2 + 0.5, 0.15, 0.5, D - 1.6, trim, "Wood")
		kit:box("Crown", s * (W / 2 - 0.42), H - 0.9, D / 2, 0.2, 0.4, D - 1, "#ffffff")
	end
	-- (The sign hangs just inside the glass, to the right of the door, facing the street: its
	-- front is turned to -b.)
	-- (Not in a tower's lobby: it never shuts; nor Hollowmere Lodge's rooms or Rescue Hut 7.)
	if info.label ~= "LOBBY" and kind ~= "rescuehut" and not string.find(kind, "^lodge") then
		local open = kit:box("OpenSign", W / 2 - 5, 7.4, 0.7, 3.4, 1.4, 0.15, "#ff1744", "Neon")
		-- (On two cords from the ceiling.)
		for _, e in { -1, 1 } do
			cord(kit, W / 2 - 5 + e * 1.5, 8.9, 0.85)
		end
		open.text = "OPEN"
		open.tc = "#ffffff"
		-- (Its back, seen from inside the shop, says goodbye rather than showing a blank board.)
		local back = kit:box("OpenBack", W / 2 - 5, 7.3, 0.85, 3.8, 1.6, 0.1, "#212121")
		back.ry = math.pi
		back.text, back.tc, back.font = "COME AGAIN!", "#ffcf6e", "LuckiestGuy"
	end
	-- A clock on the left wall, an extinguisher on the right one near the door.
	kit:rod("Clock", -W / 2 + 0.55, 11.4, D / 2, 0.2, 1.8, "#fafafa")
	kit:box("Hands", -W / 2 + 0.68, 11.4, D / 2, 0.05, 0.7, 0.12, "#212121")
	kit:box("Hands", -W / 2 + 0.68, 11.6, D / 2 + 0.2, 0.05, 0.12, 0.5, "#212121")
	kit:pole("Extinguisher", W / 2 - 0.9, 0.08, 4.5, 2, 0.7, "#d32f2f", "Metal")
	kit:box("Nozzle", W / 2 - 0.9, 2.1, 4.5, 0.25, 0.4, 0.25, "#212121")
	kit:pole("Bin", -W / 2 + 1.4, 0.08, 4.5, 2, 1.4, "#616161", "Metal")
	kit:pole("BinLid", -W / 2 + 1.4, 2.08, 4.5, 0.15, 1.5, "#424242", "Metal")
	kit:box("Speaker", -W / 2 + 0.9, H - 2.6, D - 2, 0.8, 1.4, 1, "#263238")
	kit:pole("SmokeAlarm", 0, H - 0.6, 4, 0.25, 0.8, "#fafafa")
	kit:box("InsideMat", 0, 0.08, 1.8, 6, 0.06, 2.4, info.awning, "Fabric")
end

-- A pendant lamp hanging from the ceiling at (a, b), its shade's colour c.
local function pendant(kit: Kit, a: number, b: number, c: string, drop: number?)
	local low = kit.H - (drop or 3)
	kit:rod("Cord", a, (kit.H + low) / 2, b, kit.H - low, 0.08, "#212121").rz = HALF_PI
	kit:pole("Shade", a, low - 0.8, b, 0.8, 1.6, c, "Metal")
	kit:ball("Bulb", a, low - 0.9, b, 0.6, "#fff8e1", "Neon")
end

-- A sandwich board on the floor (a, b), its message on the side facing the door.
local function aboard(kit: Kit, a: number, b: number, c: string, text: string)
	local p = kit:box("ABoard", a, 0.08, b, 2.4, 3.4, 0.3, c, "Wood")
	p.rz = 0
	p.text = text
	kit:box("ABoardLeg", a, 0.08, b + 0.9, 2.4, 3.2, 0.2, "#5d4037", "Wood")
end

-- A poster on a side wall (side -1 / 1) at depth b.
local function poster(kit: Kit, side: number, b: number, y0: number, w: number, h: number, c: string, text: string?)
	local p = kit:box("Poster", side * (kit.W / 2 - 0.42), y0, b, 0.1, h, w, c)
	-- (Its front turned to face into the room.)
	p.ry = side * HALF_PI
	p.w, p.d = w, 0.1
	p.u = side * (kit.W / 2 - 0.42)
	if text then
		p.text = text
	end
end

-- A stack of crates on the floor.
local function crates(kit: Kit, a: number, b: number, n: number, c: string)
	for i = 0, n - 1 do
		local p = kit:box("Crate", a + (i % 2) * 0.3, 0.08 + i * 1.6, b, 2.6, 1.5, 2, c, "WoodPlanks", i == 0)
		p.ry = (i % 2) * 0.12
		kit:crate(p)
	end
end

local MORE: { [string]: (kit: Kit) -> () } = {}

MORE.deli = function(kit)
	local W = kit.W
	local len = math.min(W * 0.7, 34)
	-- A meat slicer and a bread basket on the counter, the coffee urn at its end.
	kit:box("Slicer", -len / 2 + 3, 3.7, 18.4, 1.6, 1, 1.4, "#cfd8dc", "Metal")
	kit:rod("Blade", -len / 2 + 3, 4.6, 18.2, 0.15, 1.4, "#eceff1", "Metal").ry = HALF_PI
	kit:box("BreadBasket", -len / 2 + 6, 3.7, 18.4, 2.4, 0.6, 1.4, "#a1887f", "WoodPlanks")
	for i = 0, 2 do
		kit:rod("Baguette", -len / 2 + 6, 4.5 + i * 0.1, 18.1 + i * 0.3, 2.6, 0.45, "#d9a066")
	end
	kit:pole("Urn", len / 2 - 1.2, 3.7, 18.8, 2, 1.2, "#b0bec5", "Metal")
	kit:box("Tap", len / 2 - 1.2, 4.1, 18.1, 0.3, 0.3, 0.5, "#212121")
	-- Napkins and salt on the tables, pendant lamps over the counter.
	for _, a in { -W / 4, W / 4 } do
		kit:box("Napkins", a, 2.6, 7, 0.8, 0.7, 0.4, "#eceff1", "Metal")
		kit:pole("Salt", a + 0.7, 2.6, 7, 0.6, 0.3, "#fafafa")
		kit:pole("Pepper", a + 1.1, 2.6, 7, 0.6, 0.3, "#424242")
	end
	for i = 0, 2 do
		pendant(kit, -len / 3 + i * len / 3, 16.5, "#2e7d32")
	end
	-- Crates of produce by the right wall, a chalk board by the door, a loaf shelf on the left wall.
	crates(kit, W / 2 - 2.4, 12, 3, "#a1887f")
	kit:ball("Apples", W / 2 - 2.4, 4.9, 12, 1, "#e53935")
	aboard(kit, -W / 2 + 6, 3, "#263238", "TODAY")
	kit:box("LoafShelf", -W / 2 + 1.1, 6, 12, 1.4, 0.3, 8, "#8d6e63", "Wood")
	for i = 0, 4 do
		kit:ball("Loaf", -W / 2 + 1.1, 6.6, 8.8 + i * 1.6, 1.2, "#c58b4a")
	end
end

MORE.ramen = function(kit)
	local W, D = kit.W, kit.D
	-- Soy sauce, a chopstick pot and a menu on every table.
	for i = 0, math.max(1, math.floor((W - 16) / 10)) - 1 do
		local a = -W / 2 + 14 + i * 10
		kit:pole("Soy", a - 0.6, 2.6, 9, 0.9, 0.35, "#3e2723", "Glass")
		kit:pole("SticksPot", a + 0.6, 2.6, 9, 0.8, 0.5, "#c62828")
		for k = 0, 2 do
			kit:pole("Stick", a + 0.6 + (k - 1) * 0.1, 3.2, 9, 0.9, 0.08, "#d7ccc8")
		end
		kit:box("MenuCard", a, 2.6, 9.9, 1.2, 0.9, 0.1, "#fff8e1")
	end
	-- Sake bottles on a shelf, a lucky cat on the counter, paper fans and a wave picture on the wall.
	kit:box("SakeShelf", W / 2 - 6, 6.5, D - 0.9, 8, 0.25, 1, "#4e342e", "Wood")
	for i = 0, 5 do
		kit:pole("Sake", W / 2 - 9.4 + i * 1.3, 6.75, D - 0.9, 1.6, 0.55, if i % 2 == 0 then "#eceff1" else "#1b5e20", "Glass")
	end
	kit:box("CatBody", -W / 2 + 3.5, 3.7, 5, 0.9, 1, 0.7, "#fafafa")
	kit:ball("CatHead", -W / 2 + 3.5, 5, 5, 0.9, "#fafafa")
	kit:box("CatPaw", -W / 2 + 3.9, 5.1, 5, 0.25, 0.6, 0.25, "#fafafa").rz = 0.3
	for i = 0, 1 do
		local p = kit:pole("Fan", W / 2 - 0.45, 9, 6 + i * 5, 0.1, 3, if i == 0 then "#e53935" else "#1565c0")
		p.rz = 0
	end
	poster(kit, 1, 16, 5, 7, 4, "#1565c0", "~ ~ ~")
	-- An umbrella stand by the door and a steaming rice cooker in the kitchen.
	kit:pole("UmbrellaStand", W / 2 - 1.5, 0.08, 2.6, 2.2, 1.2, "#5d4037", "Wood")
	for k = 0, 1 do
		kit:pole("Umbrella", W / 2 - 1.6 + k * 0.3, 0.6, 2.6, 3.6, 0.3, if k == 0 then "#1a237e" else "#c62828").rz = HALF_PI - 0.12
	end
	kit:pole("RiceCooker", W / 2 - 4, 3.9, D - 6, 1.4, 1.6, "#eceff1", "Metal")
	kit:box("Hood", 0, 11, D - 2.5, 20, 1.6, 4, "#9e9e9e", "Metal")
	-- The shop's word on the hood's front, over the steaming pots (a board on the back wall hid
	-- behind the hood).
	local word = kit:box("MenuBoard", 0, 11.1, D - 4.56, 8, 1.4, 0.12, "#b71c1c")
	word.text = "RAMEN"
end

MORE.boutique = function(kit)
	local W, D = kit.W, kit.D
	-- Hats on stands, bags on a wall shelf, shoes under the rails, a pouf to sit on, jewellery.
	for i = 0, 2 do
		local a = -W / 2 + 3 + i * 2.6
		kit:pole("HatStand", a, 0.08, D - 3, 5, 0.25, "#c9a227", "Metal")
		kit:pole("Hat", a, 5.1, D - 3, 0.9, 1.8, bright(kit, 60 + i), "Fabric")
		kit:pole("Brim", a, 5.1, D - 3, 0.12, 2.6, bright(kit, 60 + i), "Fabric")
	end
	kit:box("BagShelf", W / 2 - 1.1, 6, 13, 1.4, 0.3, 10, "#fafafa", "Wood")
	for i = 0, 3 do
		kit:box("Bag", W / 2 - 1.1, 6.3, 9 + i * 2.6, 1, 1.4, 1.8, bright(kit, 70 + i), "Leather")
		kit:rod("Strap", W / 2 - 1.1, 7.9, 9 + i * 2.6, 0.1, 1, "#3e2723").ry = HALF_PI
	end
	local racks = math.max(2, math.floor(W / 14))
	for i = 0, racks - 1 do
		local a = -W / 2 + W / racks * (i + 0.5)
		local b = 12 + (i % 2) * 6
		for k = 0, 2 do
			kit:box("Shoe", a - 1.6 + k * 1.6, 0.08, b + 1.4, 0.9, 0.5, 1.4, bright(kit, 80 + i * 3 + k), "Leather")
		end
	end
	kit:pole("Pouf", 6, 0.08, 9, 1.6, 2.6, "#f48fb1", "Fabric", true)
	kit:box("JewelCase", 4, 0.08, D - 5, 3, 3.4, 1.6, "#fafafa", "Wood", true)
	kit:box("JewelGlass", 4, 3.5, D - 5, 3, 0.8, 1.6, "#e3f2fd", "Glass").t = 0.5
	for i = 0, 3 do
		kit:ball("Jewel", 3 + i * 0.7, 3.65, D - 5, 0.3, if i % 2 == 0 then "#ffd54f" else "#b3e5fc", "Neon")
	end
	for i = 0, 1 do
		pendant(kit, -W / 4 + i * W / 2, 12, "#c9a227", 3.4)
	end
	poster(kit, -1, 14, 6, 6, 8, "#ce93d8", "NEW IN")
end

MORE.gallery = function(kit)
	local W, D = kit.W, kit.D
	-- Little plaques under the pictures, rope barriers, a vase on a plinth, a hanging mobile.
	local n = math.max(2, math.floor(W / 10))
	for i = 0, n - 1 do
		local a = -W / 2 + W / n * (i + 0.5)
		local plaque = kit:box("Plaque", a + 3, 3.6, D - 0.55, 1.2, 0.7, 0.1, "#fafafa")
		plaque.text, plaque.tc, plaque.ts, plaque.font = `No. {i + 1}`, "#37474f", "none", "Garamond"
	end
	for i = 0, 3 do
		local a = -W / 2 + 4 + i * (W - 8) / 3
		kit:pole("Stanchion", a, 0.08, D - 4, 2.8, 0.3, "#c9a227", "Metal")
		if i < 3 then
			kit:rod("Rope", a + (W - 8) / 6, 2.5, D - 4, (W - 8) / 3 - 0.4, 0.18, "#b71c1c", "Fabric")
		end
	end
	kit:box("VasePlinth", 0, 0.08, 20, 2, 3.4, 2, "#fafafa", "Marble", true)
	kit:ball("Vase", 0, 4.6, 20, 1.6, "#1565c0", "Glass")
	kit:pole("VaseNeck", 0, 5.2, 20, 1, 0.6, "#1565c0", "Glass")
	kit:rod("MobileBar", 0, 12.5, 13, 6, 0.08, "#212121", "Metal")
	for k = 0, 4 do
		kit:rod("MobileWire", -3 + k * 1.5, (12.5 + kit.H) / 2, 13, kit.H - 12.5, 0.05, "#212121").rz = HALF_PI
		kit:pole("MobileDisc", -3 + k * 1.5, 11.6, 13, 0.1, 1.2, bright(kit, 120 + k)).rz = 0
	end
	-- A guest book on a stand, a leaflet rack.
	kit:box("BookStand", -W / 2 + 4, 0.08, 6, 1.6, 3.6, 1.2, "#3e2723", "Wood", true)
	kit:box("GuestBook", -W / 2 + 4, 3.7, 6, 1.4, 0.2, 1, "#fafafa")
	kit:box("LeafletRack", W / 2 - 1.1, 2, 7, 0.6, 4, 2.4, "#bdbdbd", "Metal")
	for k = 0, 2 do
		kit:box("Leaflet", W / 2 - 1.4, 2.3 + k * 1.3, 7, 0.08, 1, 2, bright(kit, 130 + k))
	end
end

MORE.bagels = function(kit)
	local W = kit.W
	local len = math.min(W * 0.75, 34)
	-- A pastry case on the counter, tubs of cream cheese, a tip jar, a cup tower.
	kit:box("PastryCase", -len / 2 + 5, 3.7, 16.4, 6, 2, 1.6, "#e3f2fd", "Glass").t = 0.5
	for i = 0, 3 do
		kit:ball("Muffin", -len / 2 + 2.8 + i * 1.4, 4.2, 16.4, 0.9, "#8d5524")
		kit:pole("Croissant", -len / 2 + 2.8 + i * 1.4, 4.9, 16.4, 0.4, 0.9, "#e0a85c").rz = 0
	end
	for i = 0, 3 do
		kit:pole("Tub", -2 + i * 1.1, 3.7, 17.2, 0.6, 0.8, if i % 2 == 0 then "#fafafa" else "#c5e1a5")
	end
	kit:pole("TipJar", 1.6, 3.7, 16.2, 1, 0.8, "#e3f2fd", "Glass").t = 0.4
	for i = 0, 4 do
		kit:pole("CupStack", len / 2 - 7, 3.7 + i * 0.45, 17.2, 0.45, 0.6 - i * 0.02, "#fafafa")
	end
	-- Sacks of coffee beans by the wall, a sugar station, pendant lamps.
	for i = 0, 2 do
		kit:box("Sack", W / 2 - 2.2, 0.08, 12.5 + i * 2.6, 2, 2.6 - (i % 2) * 0.4, 2.2, "#bcaaa4", "Fabric", true).text = if i == 0 then "BEANS" else nil
	end
	kit:box("SugarStation", -W / 2 + 1.6, 0.08, 12, 2.4, 3.4, 3, "#8d6e63", "Wood", true)
	for k = 0, 2 do
		kit:pole("Shaker", -W / 2 + 1.6, 3.5, 11 + k, 0.8, 0.4, "#fafafa", "Glass")
	end
	for i = 0, 2 do
		pendant(kit, -len / 3 + i * len / 3, 14.5, "#ef6c00")
	end
	aboard(kit, W / 2 - 7, 3, "#3e2723", "HOT COFFEE")
end

MORE.sushi = function(kit)
	local W, D = kit.W, kit.D
	local lw = math.min(W - 10, 30)
	-- Tea cups, soy dishes and ginger at the seats, bamboo in pots, the chef's knives on a rack.
	for i = 0, math.floor(lw / 3.6) - 1 do
		local a = -lw / 2 + 2 + i * 3.6
		kit:pole("TeaCup", a - 0.4, 3.4, 8.6, 0.5, 0.45, "#a5d6a7")
		kit:pole("SoyDish", a + 0.4, 3.4, 8.6, 0.12, 0.7, "#fafafa")
	end
	for _, s in { -1, 1 } do
		local a = s * (W / 2 - 2)
		kit:pole("BambooPot", a, 0.08, D - 9, 1.6, 2, "#37474f", "Concrete", true)
		for k = 0, 3 do
			kit:pole("Bamboo", a + (k - 1.5) * 0.35, 1.6, D - 9 + (k % 2) * 0.3, 8 + k, 0.25, "#7cb342", "Grass")
		end
		kit:ball("BambooLeaves", a, 10.5, D - 9, 2.4, "#689f38", "Grass")
	end
	kit:box("KnifeRack", W / 2 - 7, 6, D - 0.6, 4, 0.5, 0.2, "#5d4037", "Wood")
	for k = 0, 3 do
		kit:box("KnifeBlade", W / 2 - 8.4 + k * 0.9, 4.8, D - 0.75, 0.15, 1.6, 0.05, "#cfd8dc", "Metal")
	end
	-- A sake fridge, a noren over the kitchen, a hanging lantern string over the bar.
	cabinet(kit, W / 2 - 12, 3.4, 7, 2.2, "#eceff1")
	kit:box("FridgeDoor", W / 2 - 12, 0.4, D - 2.95, 3, 6.2, 0.1, "#e1f5fe", "Glass").t = 0.4
	coolerShelves(kit, W / 2 - 12, 3.4, 2.2, { 0.6 + 2.1, 0.6 + 4.2 })
	for r = 0, 2 do
		for c = 0, 2 do
			kit:pole("Bottle", W / 2 - 13 + c, 0.6 + r * 2.1, D - 2, 1.4, 0.45, if (r + c) % 2 == 0 then "#eceff1" else "#1b5e20", "Glass")
		end
	end
	-- (From side wall to side wall.)
	kit:rod("LanternString", 0, 13.2, 6, W - 0.7, 0.06, "#212121")
	for k = 0, math.floor((W - 6) / 4) do
		kit:ball("SmallLantern", -W / 2 + 3 + k * 4, 12.6, 6, 0.9, if k % 2 == 0 then "#e53935" else "#fff3c4", "Neon")
	end
end

MORE.juice = function(kit)
	local W, D = kit.W, kit.D
	local len = math.min(W * 0.7, 30)
	-- Wheatgrass trays and a cup stack on the counter, hanging fruit baskets, a bottled-juice fridge.
	for i = 0, 1 do
		kit:box("Wheatgrass", len / 2 - 3 - i * 2.4, 3.7, 17.4, 2, 0.8, 1.2, "#76ff03", "Grass")
	end
	for i = 0, 5 do
		kit:pole("Cup", len / 2 - 8, 3.7 + i * 0.5, 16.6, 0.5, 0.7, "#e8f5e9")
	end
	for i = 0, 2 do
		local a = -len / 3 + i * len / 3
		kit:rod("BasketCord", a, 13.5, 12, 3.4, 0.06, "#5d4037").rz = HALF_PI
		kit:pole("HangBasket", a, 10.4, 12, 1, 2.4, "#a1887f", "WoodPlanks")
		for k = 0, 2 do
			kit:ball("Fruit", a - 0.6 + k * 0.6, 11.6, 12, 0.7, if k == 0 then "#ff9800" elseif k == 1 then "#fdd835" else "#e53935")
		end
	end
	cabinet(kit, W / 2 - 4, 4.4, 7.4, 2.6, "#fafafa")
	kit:box("FridgeDoor", W / 2 - 4, 0.4, D - 3.35, 3.8, 6.6, 0.1, "#e1f5fe", "Glass").t = 0.4
	for r = 0, 2 do
		for c = 0, 3 do
			kit:pole("Juice", W / 2 - 5.5 + c, 0.6 + r * 2.1, D - 2.4, 1.4, 0.5, if c % 3 == 0 then "#ff9800" elseif c % 3 == 1 then "#8bc34a" else "#e91e63", "Glass")
		end
	end
	-- A bowl of lemons and a cutting board, posters of fruit, pendant lamps.
	kit:pole("Bowl", -len / 2 + 9, 3.7, 17.4, 0.6, 2, "#fafafa")
	for k = 0, 3 do
		kit:ball("Lemon", -len / 2 + 8.4 + (k % 2) * 0.9, 4.4 + math.floor(k / 2) * 0.4, 17.4, 0.7, "#fff176")
	end
	poster(kit, -1, 10, 5, 6, 6, "#ffb300", "FRESH!")
	poster(kit, 1, 10, 5, 6, 6, "#66bb6a", "GREEN")
	for i = 0, 1 do
		pendant(kit, -len / 4 + i * len / 2, 17.5, "#f9a825")
	end
end

MORE.vinyl = function(kit)
	local W, D = kit.W, kit.D
	-- A wall of records face-out on the side walls, a guitar on its stand, big speakers, cassettes.
	for _, side in { -1, 1 } do
		for r = 0, 1 do
			for c = 0, 3 do
				local p = kit:box("FaceOut", side * (W / 2 - 0.5), 6 + r * 3.2, 6 + c * 3.2, 0.15, 2.8, 2.8, bright(kit, 200 + r * 10 + c + (side > 0 and 40 or 0)))
				p.u = side * (W / 2 - 0.5)
			end
		end
	end
	kit:box("GuitarStand", W / 2 - 3, 0.08, 6, 1.4, 1, 1.2, "#212121", "Metal")
	local body = kit:pole("GuitarBody", W / 2 - 3, 1, 6.4, 0.5, 2.4, "#d84315", "Wood")
	body.rz = 0
	body.ry = HALF_PI
	body.y = 2.4
	kit:box("GuitarNeck", W / 2 - 3, 3.4, 6.4, 0.4, 3.4, 0.2, "#3e2723", "Wood")
	for _, s in { -1, 1 } do
		kit:box("Speaker", s * (W / 2 - 2), 0.08, D - 2, 2.4, 5, 2, "#212121", "Wood", true)
		kit:rod("Woofer", s * (W / 2 - 2), 1.8, D - 3.05, 0.1, 1.6, "#616161").ry = HALF_PI
		kit:rod("Tweeter", s * (W / 2 - 2), 3.8, D - 3.05, 0.1, 0.8, "#616161").ry = HALF_PI
	end
	kit:box("CassetteRack", 0, 3.5, D - 7.6, 6, 1.6, 0.8, "#37474f")
	for k = 0, 7 do
		kit:box("Cassette", -2.6 + k * 0.75, 3.7, D - 8.1, 0.6, 1.2, 0.15, bright(kit, 240 + k))
	end
	-- A neon note on the wall and a rug.
	-- (Between the first two posters on the back wall, FIT.vinyl.)
	local na = -W / 2 + 12
	kit:box("NeonNote", na, 10, D - 0.6, 1, 3, 0.15, "#ff4081", "Neon")
	kit:ball("NeonHead", na - 0.6, 8.6, D - 0.6, 1.2, "#ff4081", "Neon")
	kit:box("Rug", 0, 0.08, 14, math.min(W - 6, 16), 0.05, 8, "#6d4c41", "Fabric")
end

MORE.shoes = function(kit)
	local W, D = kit.W, kit.D
	-- A podium with the season's trainers, a sock rack, stools and a long mirror, a sale sign.
	kit:pole("Podium", 0, 0.08, 9, 1.4, 4, "#fafafa", "Marble", true)
	for k = 0, 2 do
		local p = kit:box("Trainer", -1 + k, 1.5, 9 + (k - 1) * 0.6, 0.8, 0.7, 1.6, bright(kit, 300 + k), "Fabric")
		p.ry = k * 0.6
	end
	kit:box("SockRack", W / 2 - 4, 0.08, D - 9, 2, 5, 1.2, "#bdbdbd", "Metal", true)
	for r = 0, 3 do
		for c = 0, 1 do
			kit:box("Socks", W / 2 - 4.5 + c, 1 + r * 1, D - 9.7, 0.8, 0.8, 0.2, bright(kit, 320 + r * 2 + c), "Fabric")
		end
	end
	for _, a in { -W / 6 - 4.6, W / 6 + 4.6 } do
		kit:pole("Stool", a, 0.08, 13, 1.6, 1.4, "#ad1457", "Leather", true)
	end
	kit:box("LongMirror", 0, 0.5, D - 0.6, 3, 9, 0.15, "#e3f2fd", "Glass").t = 0.1
	poster(kit, -1, 4.5, 8, 3.4, 4, "#ff1744", "SALE")
	for i = 0, 1 do
		pendant(kit, -W / 6 + i * W / 3, 13, "#fafafa", 3)
	end
	kit:box("Rug", 0, 0.08, 13, math.min(W / 2, 14), 0.05, 4.4, "#f8bbd0", "Fabric")
end

MORE.optics = function(kit)
	local W, D = kit.W, kit.D
	-- A spinning stand of sunglasses, little mirrors on the cases, a lens machine, a waiting sofa.
	kit:pole("SunStand", -W / 2 + 4, 0.08, 4.5, 6, 0.3, "#bdbdbd", "Metal")
	for r = 0, 3 do
		for k = 0, 3 do
			local ang = k * HALF_PI
			local ga, gb = -W / 2 + 4 + math.cos(ang) * 0.9, 4.5 + math.sin(ang) * 0.9
			local p = kit:box("Shades", ga, 2 + r * 1, gb, 1, 0.35, 0.1, if r % 2 == 0 then "#212121" else "#6d4c41")
			p.ry = -ang + HALF_PI
			-- (On a little arm out from the stand's pole.)
			kit:box("SunArm", -W / 2 + 4 + math.cos(ang) * 0.5, 2.1 + r * 1, 4.5 + math.sin(ang) * 0.5, 0.1, 0.08, 0.75, "#bdbdbd", "Metal").ry = -ang + HALF_PI
		end
	end
	local cases = math.min(5, math.max(2, math.floor(W / 11)))
	for i = 0, cases - 1 do
		local a = -W / 2 + W / cases * (i + 0.5)
		local m = kit:box("CaseMirror", a + 2.4, 4.4, 9.4, 1.1, 1.6, 0.1, "#e3f2fd", "Glass")
		m.t = 0.1
		m.rz = 0
	end
	kit:box("LensMachine", -W / 2 + 4, 3.5, D - 6.4, 1.6, 1.2, 1.2, "#eceff1", "Metal")
	kit:box("MachineScreen", -W / 2 + 4, 4, D - 7.05, 0.9, 0.5, 0.1, "#80deea", "Neon")
	kit:box("Sofa", W / 2 - 2.6, 0.08, 15, 2.6, 1.8, 6, "#90caf9", "Fabric", true)
	kit:box("SofaBack", W / 2 - 1.1, 1.8, 15, 0.6, 2.2, 6, "#90caf9", "Fabric")
	kit:box("SideTable", W / 2 - 2.4, 0.08, 19.4, 2, 2, 2, "#fafafa", "Wood", true)
	kit:box("Magazine", W / 2 - 2.4, 2.1, 19.4, 1.2, 0.1, 1, "#ef5350")
	poster(kit, -1, 10.5, 6, 5, 6, "#1565c0", "SEE BETTER")
	plant(kit, W / 2 - 2.5, D - 3, 1.2)
end

MORE.bistro = function(kit)
	local W, D = kit.W, kit.D
	-- A dessert case on the bar, a coat stand by the door, a wall mirror, wine glasses on the tables.
	kit:box("DessertCase", -W * 0.3 + 3, 3.9, D - 5, 4, 1.8, 1.6, "#e3f2fd", "Glass").t = 0.5
	for k = 0, 2 do
		kit:pole("Cake", -W * 0.3 + 1.8 + k * 1.2, 3.9, D - 5, 0.8, 1, if k == 1 then "#f8bbd0" else "#795548")
	end
	kit:pole("CoatStand", -W / 2 + 2, 0.08, 3, 7, 0.3, "#3e2723", "Wood")
	for k = 0, 2 do
		kit:ball("Coat", -W / 2 + 2 + (k - 1) * 0.5, 6.2, 3, 1, if k == 0 then "#455a64" else "#8d6e63", "Fabric")
	end
	kit:box("WallMirror", -W / 2 + 0.5, 5, 14, 0.15, 5, 8, "#c9a227", "Metal")
	kit:box("MirrorGlass", -W / 2 + 0.6, 5.4, 14, 0.1, 4.2, 7.2, "#e3f2fd", "Glass").t = 0.1
	local cols = math.min(5, math.max(1, math.floor((W - 6) / 9)))
	for i = 0, cols - 1 do
		for j = 0, 1 do
			local a, b = -W / 2 + 3 + (i + 0.5) * (W - 6) / cols, 7 + j * 8
			kit:pole("WineGlass", a - 0.8, 2.7, b + 0.6, 0.9, 0.35, "#e3f2fd", "Glass").t = 0.4
			kit:pole("Plate", a + 0.6, 2.7, b - 0.5, 0.08, 1, "#fafafa")
		end
	end
	plant(kit, W / 2 - 2.4, 3.2, 1.4)
	kit:box("Bread", 6, 3.9, D - 5, 2, 0.6, 1, "#c58b4a")
end

MORE.games = function(kit)
	local W, D = kit.W, kit.D
	-- A claw machine full of toys and a pinball table, posters, gaming chairs at a demo station.
	local ca = W / 2 - 3
	kit:box("ClawBase", ca, 0.08, 4.5, 4, 3.6, 4, "#e91e63", "SmoothPlastic", true)
	kit:box("ClawGlass", ca, 3.7, 4.5, 4, 4.4, 4, "#e1f5fe", "Glass").t = 0.6
	kit:box("ClawTop", ca, 8.1, 4.5, 4.2, 1, 4.2, "#e91e63")
	for k = 0, 5 do
		kit:ball("Toy", ca - 1.2 + (k % 3) * 1.2, 4.2 + math.floor(k / 3) * 0.7, 4 + (k % 2) * 1, 0.9, bright(kit, 400 + k), "Fabric")
	end
	kit:pole("Claw", ca + 0.4, 6.8, 4.8, 1.2, 0.25, "#bdbdbd", "Metal")
	local pa = -W / 2 + 6
	kit:box("PinballTable", pa, 2.6, 14, 2.8, 0.8, 5.4, "#1a237e", nil, true).rz = 0
	kit:box("PinballGlass", pa, 3.45, 14, 2.6, 0.08, 5.2, "#7c4dff", "Neon").t = 0.3
	kit:box("Backbox", pa, 3.4, 16.4, 2.8, 3.4, 0.6, "#311b92")
	for _, e in { -1, 1 } do
		for _, f in { -1, 1 } do
			kit:box("PinLeg", pa + e * 1.2, 0.08, 14 + f * 2.4, 0.25, 2.6, 0.25, "#9e9e9e", "Metal")
		end
	end
	kit:box("DemoDesk", 0, 0.08, 14, 6, 2.6, 2, "#212121", "Wood", true)
	kit:box("Monitor", 0, 2.7, 14.6, 3.6, 2.2, 0.2, "#111111")
	kit:box("MonitorGlow", 0, 2.85, 14.45, 3.3, 1.9, 0.05, "#26c6da", "Neon")
	for _, s in { -1, 1 } do
		kit:box("GameChair", s * 1.6, 0.08, 12, 1.8, 1.6, 1.8, "#d50000", "Leather", true)
		kit:box("GameChairBack", s * 1.6, 1.7, 11.1, 1.8, 2.8, 0.4, "#d50000", "Leather")
	end
	poster(kit, -1, 6, 6.5, 4, 6, "#ff6d00", "LEVEL UP")
	kit:box("NeonStrip", 0, kit.H - 1.2, D - 0.6, W - 2, 0.3, 0.1, "#e040fb", "Neon")
end

MORE.florist = function(kit)
	local W, D = kit.W, kit.D
	-- Wreaths on the side walls, watering cans, seed packets on a rack, little trees in pots.
	for _, side in { -1, 1 } do
		for k = 0, 1 do
			local p = kit:rod("Wreath", side * (W / 2 - 0.6), 9.5, 12 + k * 8, 0.4, 2.8, "#33691e", "Grass")
			p.ry = 0
			kit:ball("Bow", side * (W / 2 - 0.8), 8.3, 12 + k * 8, 0.5, "#e53935")
		end
	end
	for k = 0, 1 do
		kit:pole("WateringCan", 2 + k * 1.6, 3.3, D - 6, 1.2, 1, if k == 0 then "#4caf50" else "#90a4ae", "Metal")
		kit:rod("CanSpout", 2.8 + k * 1.6, 4.2, D - 6, 1.2, 0.2, if k == 0 then "#4caf50" else "#90a4ae", "Metal").rz = 0.6
	end
	kit:box("SeedRack", -W / 2 + 1.2, 0.08, D - 9, 1.6, 5, 3, "#8d6e63", "Wood", true)
	for r = 0, 3 do
		for c = 0, 1 do
			kit:box("Seeds", -W / 2 + 2.05, 1 + r * 1.1, D - 9.7 + c * 1.4, 0.1, 0.9, 1, bright(kit, 450 + r * 2 + c))
		end
	end
	for k = 0, 1 do
		local a = W / 2 - 3 - k * 4
		kit:pole("TreePot", a, 0.08, 9 + k * 0.5, 1.6, 2, "#d7ccc8", "Concrete", true)
		kit:pole("TreeTrunk", a, 1.6, 9 + k * 0.5, 3.4, 0.3, "#6d4c41", "Wood")
		kit:ball("TreeTop", a, 6, 9 + k * 0.5, 3, if k == 0 then "#558b2f" else "#7cb342", "Grass")
		if k == 0 then
			for j = 0, 3 do
				kit:ball("Lemon", a - 1 + j * 0.6, 6 + (j % 2) * 0.6, 8.2, 0.45, "#fdd835")
			end
		end
	end
	kit:box("Ribbons", W / 2 - 7, 3.3, D - 5.4, 2, 0.8, 0.8, "#f8bbd0", "Fabric")
	aboard(kit, -6, 3, "#33691e", "FRESH")
end

MORE.tea = function(kit)
	local W, D = kit.W, kit.D
	-- A kettle and a tea scale on the counter, hanging scrolls, a paper lantern, a koi bowl.
	kit:pole("Kettle", W / 2 - 4.6, 3.7, D - 8, 1.2, 1.2, "#424242", "Metal")
	kit:rod("KettleHandle", W / 2 - 4.6, 5.2, D - 8, 1, 0.15, "#212121", "Metal")
	kit:box("Scale", W / 2 - 7.4, 3.7, D - 8, 1.2, 0.5, 1, "#c9a227", "Metal")
	kit:pole("ScalePan", W / 2 - 7.4, 4.2, D - 8, 0.1, 1.1, "#c9a227", "Metal")
	for k = 0, 1 do
		local a = -W / 4 + k * W / 2
		kit:box("Scroll", a, 6, D - 0.55, 2.4, 6, 0.08, "#fff8e1", "Fabric")
		kit:rod("ScrollRod", a, 12.1, D - 0.55, 2.8, 0.2, "#3e2723", "Wood")
		kit:box("Ink", a, 8, D - 0.6, 0.4, 3, 0.05, "#212121")
	end
	for k = 0, 1 do
		local a = -W / 4 + k * W / 2
		kit:rod("LanternCord", a, 14.2, 13, 2.4, 0.06, "#212121").rz = HALF_PI
		kit:pole("PaperLantern", a, 10.6, 13, 2.4, 1.8, "#fff3c4", "Neon")
	end
	kit:pole("KoiBowl", -W / 2 + 3, 0.08, D - 3, 2.2, 3, "#455a64", "Concrete", true)
	kit:pole("KoiWater", -W / 2 + 3, 2.2, D - 3, 0.1, 2.6, "#4fc3f7", "Glass")
	for k = 0, 1 do
		kit:ball("Koi", -W / 2 + 2.6 + k * 0.8, 2.3, D - 3 + k * 0.4, 0.4, if k == 0 then "#ff7043" else "#fafafa")
	end
	kit:box("ShoeRack", -W / 2 + 4, 0.08, 3, 4, 1.4, 1.4, "#6d4c41", "Wood", true)
	for k = 0, 2 do
		kit:box("Slipper", -W / 2 + 2.8 + k * 1.2, 1.5, 3, 0.7, 0.25, 1.2, "#9ccc65", "Fabric")
	end
end

local MENU_PAGES = { "CLASSIC  5\nCHEESE  6\nDOUBLE  8", "FRIES  3\nRINGS  4\nNUGGETS  5", "SHAKES  4\nSODA  2\nSUNDAE  3" }

MORE.burgers = function(kit)
	local W, D = kit.W, kit.D
	local len = math.min(W * 0.75, 34)
	-- A condiment station, a bin with a tray stack, ketchup and mustard on the booths, menu screens.
	kit:box("Condiments", W / 2 - 2, 0.08, 12, 2.6, 3.4, 4, "#bdbdbd", "Metal", true)
	for k = 0, 2 do
		kit:pole("Pump", W / 2 - 2, 3.5, 10.8 + k * 1.2, 1.2, 0.7, if k == 0 then "#d32f2f" elseif k == 1 then "#fbc02d" else "#7cb342")
	end
	kit:box("TrayBin", -W / 2 + 2, 0.08, 12, 2.6, 3.6, 3, "#d84315", "Wood", true)
	for k = 0, 3 do
		kit:box("Tray", -W / 2 + 2, 3.7 + k * 0.12, 12, 2.4, 0.1, 1.6, "#c62828")
	end
	local booths = math.max(1, math.floor((W - 4) / 11))
	for i = 0, booths - 1 do
		local a = -W / 2 + 2 + (i + 0.5) * (W - 4) / booths
		kit:pole("Ketchup", a - 0.5, 2.75, 5.6, 1, 0.4, "#d32f2f")
		kit:pole("Mustard", a + 0.5, 2.75, 5.6, 1, 0.4, "#fbc02d")
		kit:box("NapkinBox", a, 2.75, 8.6, 0.8, 0.7, 0.5, "#9e9e9e", "Metal")
	end
	for k = 0, 2 do
		local a = -len / 3 + k * len / 3
		-- (Each screen a page of the menu: a lit header in its colour over the items and prices.)
		kit:box("MenuScreen", a, 9.5, D - 0.7, 5, 3, 0.2, "#111111")
		local lines = kit:box("ScreenBase", a, 9.7, D - 0.82, 4.6, 1.95, 0.04, "#161616", "SmoothPlastic")
		lines.text = MENU_PAGES[k + 1]
		lines.tc, lines.font = "#fff8e1", "GothamBlack"
		kit:box("ScreenGlow", a, 11.7, D - 0.81, 4.6, 0.6, 0.02, bright(kit, 500 + k), "Neon")
	end
	kit:box("Shake", len / 2 - 6, 3.7, 16.4, 0.7, 1.4, 0.7, "#f8bbd0")
	kit:ball("Cream", len / 2 - 6, 5.2, 16.4, 0.7, "#fafafa")
	kit:box("CheckerFloor", 0, 0.08, 12, math.min(W - 4, 20), 0.03, 6, "#212121")
	for i = 0, 1 do
		pendant(kit, -len / 4 + i * len / 2, 17.4, "#d84315", 3.2)
	end
end

MORE.books = function(kit)
	local W, D = kit.W, kit.D
	-- A kids' corner (a rug, little chairs, a toy box), a spinning card stand, a globe, a step stool.
	local ka = W / 2 - 7
	kit:box("KidsRug", ka, 0.08, 6, 8, 0.06, 6, "#ffcc80", "Fabric")
	for k = 0, 2 do
		kit:box("KidChair", ka - 2.6 + k * 2.6, 0.08, 6 + (k % 2) * 1.6, 1.2, 1.2, 1.2, bright(kit, 600 + k), "Wood", true)
	end
	kit:box("ToyBox", ka + 3, 0.08, 4, 2.4, 1.6, 1.4, "#42a5f5", "Wood", true)
	kit:ball("Ball", ka + 3, 2.1, 4, 0.8, "#e53935")
	kit:pole("CardStand", -W / 4 + 4, 0.08, 12, 6, 0.3, "#bdbdbd", "Metal")
	for r = 0, 3 do
		for k = 0, 3 do
			local ang = k * HALF_PI
			local p = kit:box("Card", -W / 4 + 4 + math.cos(ang) * 0.7, 2.4 + r * 1, 12 + math.sin(ang) * 0.7, 0.9, 0.9, 0.08, bright(kit, 620 + r * 4 + k))
			p.ry = -ang + HALF_PI
			-- (In a wire pocket on an arm out from the stand's pole.)
			kit:box("CardArm", -W / 4 + 4 + math.cos(ang) * 0.4, 2.5 + r * 1, 12 + math.sin(ang) * 0.4, 0.1, 0.08, 0.55, "#bdbdbd", "Metal").ry = -ang + HALF_PI
		end
	end
	kit:pole("GlobeStand", W / 2 - 3, 0.08, D - 14, 3, 0.3, "#5d4037", "Wood")
	kit:ball("Globe", W / 2 - 3, 4, D - 14, 2, "#1e88e5")
	kit:ball("Land", W / 2 - 2.8, 4.3, D - 14.3, 1.2, "#43a047")
	-- A library step stool: the top step over the back half, the lower step out in front.
	kit:box("StepStool", -W / 2 + 4, 0.08, D - 5.65, 1.6, 1.4, 0.7, "#8d6e63", "Wood", true)
	kit:box("StoolStep", -W / 2 + 4, 0.08, D - 6.35, 1.6, 0.7, 0.7, "#a1887f", "Wood", true)
	for i = 0, 1 do
		pendant(kit, -W / 5 + i * W / 2.5, 10, "#33691e", 3.4)
	end
	-- (On the side wall past the end of its shelves, FIT.books.)
	poster(kit, 1, D - 5, 8, 4, 3, "#5d4037", "READ")
end

MORE.hotel = function(kit)
	local W, D = kit.W, kit.D
	-- A chandelier, a newspaper rack, an umbrella stand, clocks for other cities, an armchair.
	kit:rod("ChainC", 0, 14.4, 13, 1.8, 0.1, "#c9a227").rz = HALF_PI
	kit:pole("Chandelier", 0, 12.4, 13, 0.6, 3.4, "#c9a227", "Metal")
	for k = 0, 5 do
		local ang = k / 6 * math.pi * 2
		kit:ball("Candle", math.cos(ang) * 1.6, 13.2, 13 + math.sin(ang) * 1.6, 0.5, "#fff8e1", "Neon")
	end
	for k = 0, 2 do
		local a = -3 + k * 3
		kit:rod("CityClock", a, 13.2, D - 0.55, 0.15, 1.6, "#fafafa").ry = HALF_PI
		kit:box("ClockHand", a, 13.2, D - 0.65, 0.12, 0.6, 0.05, "#212121").rz = k * 0.9
	end
	kit:box("NewsRack", -W / 2 + 1.4, 0.08, 4.5, 2, 3.4, 2.4, "#3e2723", "Wood", true)
	for k = 0, 2 do
		kit:box("Paper", -W / 2 + 1.4, 3.5 + k * 0.1, 4.5, 1.6, 0.1, 2, "#eeeeee")
	end
	kit:pole("UmbrellaStand", W / 2 - 1.5, 0.08, 3, 2.2, 1.2, "#c9a227", "Metal")
	kit:pole("Umbrella", W / 2 - 1.5, 0.6, 3, 3.6, 0.3, "#1a237e").rz = HALF_PI - 0.1
	kit:box("Armchair", W / 2 - 3, 0.08, 15, 3, 1.8, 3, "#8d6e63", "Leather", true)
	kit:box("ArmBack", W / 2 - 1.8, 1.8, 15, 0.6, 2.6, 3, "#8d6e63", "Leather")
	kit:box("FloorLamp", W / 2 - 3, 0.08, 18.5, 0.3, 6, 0.3, "#c9a227", "Metal")
	kit:pole("LampShade", W / 2 - 3, 6, 18.5, 1.2, 1.6, "#fff3c4", "Neon")
	kit:box("Bellstand", 4, 0.08, 6, 1.4, 4, 1.4, "#3e2723", "Wood", true)
	kit:box("Brochures", 4, 4.1, 6, 1.2, 0.4, 0.8, "#4fc3f7")
end

MORE.bank = function(kit)
	local W, D = kit.W, kit.D
	-- Pens on chains and deposit slips at a writing desk, security cameras, safe deposit boxes,
	-- a brochure stand, a money counter behind the glass.
	kit:box("WritingDesk", 0, 0.08, 17, 6, 3.6, 1.6, "#5d4037", "Wood", true)
	for k = 0, 2 do
		kit:box("Slip", -2 + k * 2, 3.7, 17, 1, 0.05, 1.2, "#e8f5e9")
		kit:pole("Pen", -1.4 + k * 2, 3.7, 17.3, 0.15, 0.12, "#212121").rz = 0
	end
	for _, s in { -1, 1 } do
		kit:box("Camera", s * (W / 2 - 1), kit.H - 1.6, 3, 0.8, 0.6, 1.4, "#eceff1", "Metal")
		kit:box("Lens", s * (W / 2 - 1), kit.H - 1.6, 2.2, 0.5, 0.4, 0.2, "#212121")
	end
	local sa = W / 2 - 6
	kit:box("SafeBoxes", sa, 0.08, D - 0.9, 8, 9, 0.6, "#b0bec5", "Metal", true)
	for r = 0, 5 do
		for c = 0, 4 do
			kit:box("Door", sa - 3.2 + c * 1.6, 0.6 + r * 1.45, D - 1.25, 1.4, 1.25, 0.1, "#cfd8dc", "Metal")
			kit:ball("Knob", sa - 3.2 + c * 1.6, 1.2 + r * 1.45, D - 1.35, 0.2, "#c9a227")
		end
	end
	kit:box("BrochureStand", W / 2 - 3, 0.08, 9, 1.6, 4.4, 1.2, "#1b5e20", "Wood", true)
	for k = 0, 2 do
		kit:box("Brochure", W / 2 - 3, 2.4 + k * 0.8, 8.35, 1.2, 0.7, 0.08, bright(kit, 700 + k))
	end
	kit:box("MoneyCounter", -6, 4.1, D - 8.4, 1.4, 0.8, 1, "#455a64", "Metal")
	kit:box("Cash", -6, 4.9, D - 8.4, 1, 0.3, 0.5, "#81c784")
	kit:box("BankSign", 0, 11.4, D - 0.6, 10, 2, 0.2, "#1b5e20").text = "TRUST"
	for i = 0, 1 do
		pendant(kit, -W / 4 + i * W / 2, 13, "#c9a227", 2.6)
	end
end

MORE.pharmacy = function(kit)
	local W, D = kit.W, kit.D
	-- Hanging aisle signs, a blood pressure machine, a basket stack, a fridge of drinks, a prescription
	-- bell and bag tray.
	local aisles = math.min(4, math.max(1, math.floor((W - 6) / 9)))
	for i = 0, aisles - 1 do
		local a = -W / 2 + 4 + (i + 0.5) * (W - 8) / aisles
		kit:rod("SignWire", a, 13.6, 12, 2.4, 0.05, "#757575").rz = HALF_PI
		kit:box("AisleSign", a, 11.2, 12, 3, 1.2, 0.2, "#00897b").text = tostring(i + 1)
	end
	kit:box("BPMachine", -W / 2 + 2, 0.08, D - 9, 2.4, 3.4, 2.4, "#eceff1", nil, true)
	kit:box("BPSeat", -W / 2 + 2, 1.8, D - 11, 2, 0.4, 1.6, "#00897b", "Leather")
	kit:box("BPScreen", -W / 2 + 2, 3.6, D - 10.2, 1.2, 0.8, 0.1, "#80cbc4", "Neon")
	for k = 0, 3 do
		kit:box("Basket", W / 2 - 3, 0.08 + k * 0.35, 6, 2, 1, 1.4, "#e53935")
	end
	cabinet(kit, -W / 2 + 5.5, 3.4, 7, 2.2, "#fafafa")
	kit:box("FridgeDoor", -W / 2 + 5.5, 0.4, D - 2.95, 3, 6.2, 0.1, "#e1f5fe", "Glass").t = 0.4
	coolerShelves(kit, -W / 2 + 5.5, 3.4, 2.2, { 0.6 + 2.1, 0.6 + 4.2 })
	for r = 0, 2 do
		for c = 0, 2 do
			kit:pole("Drink", -W / 2 + 4.5 + c, 0.6 + r * 2.1, D - 2, 1.4, 0.45, bright(kit, 760 + r * 3 + c), "Glass")
		end
	end
	kit:box("BagTray", 4, 3.7, D - 5.8, 2.4, 0.8, 1.2, "#fafafa")
	for k = 0, 2 do
		kit:box("Bag", 3.2 + k * 0.8, 4.5, D - 5.8, 0.6, 1.2, 0.8, "#ffffff")
	end
	kit:ball("Bell", -2, 3.9, D - 6.6, 0.6, "#c9a227").h = 0.4
end

MORE.gym = function(kit)
	local W, D = kit.W, kit.D
	-- Kettlebells, an exercise bike, a rowing machine, lockers, a water cooler, towels.
	for k = 0, 4 do
		kit:ball("Kettlebell", -W / 2 + 3 + k * 1.5, 0.9, 11.5, 1.1 + k * 0.08, "#212121")
		kit:rod("KBHandle", -W / 2 + 3 + k * 1.5, 1.7, 11.5, 0.8, 0.2, "#424242", "Metal")
	end
	local ba = -W / 4
	kit:box("BikeBase", ba, 0.08, 19, 1, 0.6, 4, "#37474f", "Metal", true)
	kit:box("BikeFrame", ba, 0.6, 19, 0.4, 3.6, 0.4, "#e53935", "Metal")
	kit:box("BikeSeat", ba, 4.2, 19.6, 1, 0.3, 1.4, "#212121", "Leather")
	kit:box("BikeStem", ba, 3.9, 18.4, 0.3, 0.5, 1.3, "#e53935", "Metal")
	kit:box("BikeBars", ba, 4.4, 17.8, 2, 0.3, 0.3, "#9e9e9e", "Metal")
	kit:rod("Flywheel", ba, 1.4, 18.2, 0.4, 1.8, "#9e9e9e", "Metal")
	local ra = W / 2 - 3
	kit:box("RowRail", ra, 0.08, 14, 1, 0.8, 7, "#9e9e9e", "Metal", true)
	kit:box("RowSeat", ra, 0.9, 15, 1.2, 0.4, 1.2, "#212121", "Leather")
	kit:pole("RowFan", ra, 0.9, 11, 1.6, 2, "#37474f").rz = 0
	for k = 0, 3 do
		kit:box("Locker", -W / 2 + 1.1, 0.08, D - 10 - k * 2.2, 1.6, 7.6, 2, if k % 2 == 0 then "#1565c0" else "#1976d2", "Metal", true)
		kit:box("Vent", -W / 2 + 1.95, 6.2, D - 10 - k * 2.2, 0.05, 0.8, 1.2, "#0d47a1")
	end
	kit:box("Cooler", W / 2 - 2, 0.08, D - 3, 1.8, 3.8, 1.8, "#eceff1", "Metal", true)
	kit:pole("CoolerJug", W / 2 - 2, 3.9, D - 3, 2, 1.4, "#4fc3f7", "Glass").t = 0.3
	kit:box("TowelShelf", W / 2 - 1.1, 5, 19, 1.4, 0.25, 4, "#bdbdbd", "Metal")
	for k = 0, 2 do
		kit:box("Towel", W / 2 - 1.1, 5.25 + k * 0.4, 19, 1.2, 0.35, 3.2, if k % 2 == 0 then "#fafafa" else "#90caf9", "Fabric")
	end
	poster(kit, 1, 9, 7, 4, 5, "#b71c1c", "PUSH")
end

-- ---- A whole unit -------------------------------------------------------------------------------

-- Everything inside a unit of this kind, W wide, in its frame. seed: steady randomness.

-- Centre pieces for the shops whose middle floor still read as bare.
do
	local gallery, juice, florist, hotel = MORE.gallery, MORE.juice, MORE.florist, MORE.hotel
	MORE.gallery = function(kit)
		gallery(kit)
		-- A big piece in the middle of the room: stacked blocks turned on a low plinth.
		kit:box("Plinth", 0, 0, 19, 4, 1.2, 4, "#fafafa", "Marble", true)
		for i = 0, 2 do
			local b = kit:box("Sculpture", 0, 1.2 + i * 1.8, 19, 2.6 - i * 0.6, 1.8, 2.6 - i * 0.6, if i == 1 then "#1e88e5" else "#eceff1", "SmoothPlastic", i == 0)
			b.ry = i * 0.5
		end
		kit:ball("Sculpture", 0, 7.2, 19, 1.2, "#ffb300", "Metal")
	end
	MORE.juice = function(kit)
		juice(kit)
		-- Two high round tables with stools, and a fruit pyramid on a stand between them.
		for _, s in { -1, 1 } do
			local a = s * kit.W / 4
			kit:pole("TableLeg", a, 0, 11, 3.6, 0.4, "#bdbdbd", "Metal")
			kit:pole("TableTop", a, 3.6, 11, 0.2, 2.6, "#fafafa", "SmoothPlastic").solid = true
			for k = 0, 2 do
				local ang = k * 2.1
				kit:pole("Stool", a + math.cos(ang) * 2.1, 0, 11 + math.sin(ang) * 2.1, 2.6, 1.2, if k == 1 then "#8bc34a" else "#ffca28", "SmoothPlastic").solid = true
			end
		end
		kit:box("FruitStand", 0, 0, 12, 3, 2.4, 3, "#a1887f", "WoodPlanks", true)
		for layer = 0, 2 do
			local n = 3 - layer
			for x = 0, n - 1 do
				for z = 0, n - 1 do
					kit:ball("Fruit", (x - (n - 1) / 2) * 0.8, 2.75 + layer * 0.65, 12 + (z - (n - 1) / 2) * 0.8, 0.75, if (x + z + layer) % 2 == 0 then "#ff9800" else "#c62828")
				end
			end
		end
	end
	MORE.florist = function(kit)
		florist(kit)
		-- A centre table of buckets, each full of one colour of blooms.
		kit:box("FlowerTable", 0, 0, 13, 6, 2.6, 3, "#6d4c41", "Wood", true)
		for i = 0, 2 do
			for _, z in { -0.7, 0.7 } do
				local a = -2 + i * 2
				kit:pole("Bucket", a, 2.6, 13 + z, 1, 1, "#90a4ae", "Metal")
				kit:pole("Stems", a, 3.6, 13 + z, 1, 0.5, "#558b2f", "Grass")
				kit:ball("Blooms", a, 4.8, 13 + z, 1.1, bright(kit, 700 + i * 2 + (if z > 0 then 1 else 0)), "Fabric")
			end
		end
	end
	MORE.hotel = function(kit)
		hotel(kit)
		-- A rug and low coffee table in the lobby's middle, with a vase of flowers.
		kit:box("LobbyRug", 0, 0.08, 12, math.min(kit.W - 8, 12), 0.06, 6, "#7b1f2b", "Fabric")
		kit:box("CoffeeTable", 0, 0.08, 12, 4, 1.4, 2, "#3e2723", "Wood", true)
		kit:pole("Vase", 0, 1.5, 12, 1, 0.6, "#eceff1", "Glass")
		kit:ball("Blooms", 0, 2.8, 12, 1, "#f06292", "Fabric")
	end
end


-- ---- Chinatown's own businesses (Kegan, 2026-12-15) ---------------------------------------------
-- dimsum  a dim sum hall: round tables in white cloths with glass lazy susans and bamboo
--         steamers, red lacquer chairs, a steamer counter, a trolley, a fish tank, red lanterns
-- herbal  a herbal medicine shop: a wall of little drawers with brass knobs, jars of dried herbs,
--         an abacus and brass scales on the counter, ginseng in a glass case, baskets of goods

local LACQUER = "#a8231d"
local GOLD = "#d4a53a"

-- A red paper lantern on a cord from the ceiling, its middle at (a, y, b): gold caps, a tassel.
local function lantern(kit: Kit, a: number, b: number, y: number, size: number)
	local h = size * 0.85
	cord(kit, a, y + h / 2 + 0.25, b)
	kit:pole("LanternCap", a, y + h / 2 - 0.05, b, 0.3, size * 0.5, GOLD, "Metal")
	local p = kit:ball("Lantern", a, y, b, size, "#d0302a", "SmoothPlastic")
	p.h = h
	kit:pole("LanternCap", a, y - h / 2 - 0.25, b, 0.3, size * 0.5, GOLD, "Metal")
	kit:box("Tassel", a, y - h / 2 - 1.25, b, 0.18, 1, 0.18, "#e53935", "SmoothPlastic")
end

-- A stack of n bamboo steamers standing on y0, a lid on top.
local function steamers(kit: Kit, a: number, y0: number, b: number, n: number, size: number)
	for k = 0, n - 1 do
		kit:pole("Steamer", a, y0 + k * 0.55, b, 0.5, size, "#c8a165", "WoodPlanks")
		kit:pole("SteamerBand", a, y0 + k * 0.55 + 0.36, b, 0.1, size + 0.08, "#8d6e3f", "Wood")
	end
	kit:pole("SteamerLid", a, y0 + n * 0.55, b, 0.25, size - 0.1, "#d8b47a", "WoodPlanks")
end

-- A round dim sum table: a white cloth, a glass lazy susan with steamers and a teapot, a cup at
-- every place, red lacquer chairs round it (each a seat for someone).
local function roundTable(kit: Kit, a: number, b: number, seats: number)
	kit:pole("TableFoot", a, 0, b, 0.25, 2.2, "#3e2723", "Wood")
	kit:pole("TableStem", a, 0, b, 2.5, 0.5, "#3e2723", "Wood")
	kit:pole("TableTop", a, 2.5, b, 0.25, 5, "#5d4037", "Wood", true)
	kit:pole("TableCloth", a, 2.75, b, 0.08, 5.2, "#f7f3ea", "SmoothPlastic")
	kit:pole("LazySusan", a, 2.83, b, 0.12, 2.6, "#cfe8f5", "Glass").t = 0.35
	steamers(kit, a - 0.6, 2.95, b - 0.3, 2, 1.1)
	steamers(kit, a + 0.7, 2.95, b + 0.4, 1, 1.1)
	kit:ball("Teapot", a + 1.5, 3.3, b - 1.3, 0.9, "#f5f5f5")
	kit:rod("Spout", a + 2, 3.4, b - 1.3, 0.6, 0.15, "#f5f5f5").rz = 0.6
	for i = 0, seats - 1 do
		local ang = i / seats * math.pi * 2 + 0.3
		local ca, cb = math.cos(ang), math.sin(ang)
		kit:pole("Cup", a + ca * 1.95, 2.83, b + cb * 1.95, 0.4, 0.4, "#f5f5f5")
		local sa, sb = a + ca * 3.3, b + cb * 3.3
		kit:box("Seat", sa, 1.6, sb, 1.6, 0.3, 1.6, LACQUER, "Wood")
		for _, c in { { -0.6, -0.6 }, { 0.6, -0.6 }, { -0.6, 0.6 }, { 0.6, 0.6 } } do
			kit:box("ChairLeg", sa + c[1], 0, sb + c[2], 0.2, 1.6, 0.2, "#3e2723", "Wood")
		end
		local p = kit:box("ChairBack", sa + ca * 0.7, 1.9, sb + cb * 0.7, 1.6, 2, 0.2, LACQUER, "Wood")
		p.ry = -ang - HALF_PI
		kit:spot(sa, sb, a - sa, b - sb, 1.9)
	end
end

FIT.dimsum = function(kit)
	local W, D = kit.W, kit.D
	-- The steamer counter at the back, a steam cabinet behind it under the menu board.
	local len = math.min(W * 0.4, 12)
	local ca = W / 2 - len / 2 - 2
	counter(kit, ca, D - 7, len, "#f1e4c8", LACQUER)
	for k = 0, math.floor((len - 4) / 1.6) - 1 do
		steamers(kit, ca - len / 2 + 1.2 + k * 1.6, 3.7, D - 7.3, 2 + k % 2, 1.3)
	end
	local cw = math.min(len, 8)
	kit:box("SteamCabinet", ca, 0, D - 1.7, cw, 4.6, 2, "#cfd8dc", "Metal", true)
	for k = 0, 1 do
		kit:box("CabinetDoor", ca - cw / 4 + k * cw / 2, 0.6, D - 2.75, cw / 2 - 0.3, 3.4, 0.1, "#b0bec5", "Metal")
		kit:box("Handle", ca - cw / 4 + k * cw / 2 + (if k == 0 then cw / 4 - 0.6 else -cw / 4 + 0.6), 2.2, D - 2.85, 0.15, 0.9, 0.1, "#eceff1", "Metal")
	end
	kit:box("Steam", ca, 4.6, D - 1.7, cw - 1, 0.5, 1.2, "#fafafa", "SmoothPlastic").t = 0.55
	board(kit, ca, 7.4, math.min(len, 9), 3, "#8b1a1a", "DIM SUM")
	-- A fish tank on a stand at the back.
	local fa = -W / 2 + 4
	kit:box("TankStand", fa, 0, D - 2.2, 5, 2.8, 2.4, "#3e2723", "Wood", true)
	kit:box("Tank", fa, 2.8, D - 2.2, 5, 3, 2.2, "#9fd8e8", "Glass").t = 0.55
	kit:box("TankLid", fa, 5.8, D - 2.2, 5.2, 0.3, 2.4, "#212121", "Metal")
	kit:box("Gravel", fa, 2.8, D - 2.2, 4.8, 0.35, 2, "#d7ccc8", "Pebble")
	for k = 0, 2 do
		local fish = kit:ball("Fish", fa - 1.4 + k * 1.3, 3.9 + (k % 2) * 0.8, D - 2.2 + (k - 1) * 0.3, 0.55, if k == 1 then "#fafafa" else "#ff8f00")
		fish.w = 0.9
	end
	kit:pole("Weed", fa + 1.8, 3.15, D - 2.4, 1.8, 0.35, "#558b2f")
	-- Round tables, two rows (the first leaves the way in clear).
	local cols = math.clamp(math.floor((W - 4) / 11), 1, 3)
	local made = 0
	for row = 0, 1 do
		local b = if row == 0 then 9.5 else 16.5
		for c = 0, cols - 1 do
			local a = if cols == 1 then -W / 4 else -W / 2 + 5.5 + c * (W - 11) / (cols - 1)
			if made < 5 and not (row == 0 and math.abs(a) < 4) then
				roundTable(kit, a, b, if W > 40 then 5 else 4)
				made += 1
			end
		end
	end
	-- A dim sum trolley by the door, stacked with steamers.
	local ta = W / 2 - 3.6
	for _, y in { 0.7, 2.6 } do
		kit:box("TrolleyShelf", ta, y, 6, 3, 0.2, 2, "#cfd8dc", "Metal", y < 1)
	end
	for _, c in { { -1.35, -0.85 }, { 1.35, -0.85 }, { -1.35, 0.85 }, { 1.35, 0.85 } } do
		kit:box("TrolleyPost", ta + c[1], 0.35, 6 + c[2], 0.2, 2.45, 0.2, "#b0bec5", "Metal")
		kit:ball("Wheel", ta + c[1], 0.3, 6 + c[2], 0.5, "#212121", "Rubber")
	end
	kit:rod("TrolleyHandle", ta, 3.4, 6 - 1.2, 3, 0.15, "#eceff1", "Metal")
	for _, c in { -1.35, 1.35 } do
		kit:box("HandleArm", ta + c, 2.6, 5.4, 0.15, 0.15, 1.4, "#eceff1", "Metal").rx = -0.5
	end
	steamers(kit, ta - 0.75, 2.8, 6, 3, 1.2)
	steamers(kit, ta + 0.75, 2.8, 6, 2, 1.2)
	steamers(kit, ta, 0.9, 6, 2, 1.2)
end

FIT.herbal = function(kit)
	local W, D = kit.W, kit.D
	-- The wall of little drawers, brass knobs on every one; ginger jars on top.
	local cw = math.min(W - 6, 22)
	local cols = math.min(12, math.floor(cw / 1.7))
	local dw = cw / cols
	kit:box("DrawerCase", 0, 0, D - 1.7, cw + 0.6, 10.4, 2.2, "#4a2616", "Wood", true)
	for r = 0, 4 do
		for c = 0, cols - 1 do
			local a = -cw / 2 + (c + 0.5) * dw
			local y0 = 2.3 + r * 1.5
			kit:box("Drawer", a, y0, D - 2.86, dw - 0.18, 1.32, 0.12, if (r + c) % 2 == 0 then "#7a4a2c" else "#6d4126", "Wood")
			kit:ball("Knob", a, y0 + 0.66, D - 2.98, 0.22, GOLD, "Metal")
		end
	end
	for _, s in { -1, 1 } do
		kit:box("CupboardDoor", s * cw / 4, 0.3, D - 2.86, cw / 2 - 0.4, 1.7, 0.12, "#5a2e1a", "Wood")
	end
	for k = 0, 2 do
		local a = -cw / 3 + k * cw / 3
		kit:ball("GingerJar", a, 11.2, D - 1.7, 1.6, if k == 1 then "#1e4f8a" else "#f3f1ea", "SmoothPlastic").h = 1.6
		kit:pole("JarLid", a, 11.9, D - 1.7, 0.4, 0.7, "#1e4f8a")
	end
	-- The counter: an abacus, brass scales, a mortar and pestle, paper parcels.
	local len = math.min(W * 0.55, 16)
	counter(kit, 0, D - 7.5, len, "#d9c7a5", "#5a2e1a")
	local ab = -len / 2 + 1.8
	for _, s in { -1, 1 } do
		kit:box("AbacusSide", ab + s * 1.2, 3.7, D - 7.5, 0.15, 1.6, 0.4, "#3e2723", "Wood")
	end
	kit:rod("AbacusBar", ab, 4.55, D - 7.5, 2.4, 0.12, "#3e2723", "Wood")
	kit:rod("AbacusBar", ab, 5.25, D - 7.5, 2.4, 0.12, "#3e2723", "Wood")
	for c = 0, 4 do
		local a = ab - 0.8 + c * 0.4
		kit:pole("AbacusRod", a, 3.7, D - 7.5, 1.55, 0.05, "#bcaaa4")
		for k = 0, 2 do
			kit:ball("Bead", a, 3.95 + k * 0.22 + (if (c + k) % 3 == 0 then 0.25 else 0), D - 7.5, 0.24, "#6d1b1b", "Wood")
		end
	end
	local sa = -len / 2 + 4.6
	kit:box("ScaleBase", sa, 3.7, D - 7.5, 1.4, 0.3, 0.9, "#8d6e3f", "Wood")
	kit:pole("ScalePost", sa, 4, D - 7.5, 1.8, 0.15, GOLD, "Metal")
	kit:rod("ScaleBeam", sa, 5.8, D - 7.5, 2.4, 0.1, GOLD, "Metal")
	for _, s in { -1, 1 } do
		kit:pole("ScaleString", sa + s * 1.1, 4.35, D - 7.5, 1.4, 0.04, "#5d4037")
		kit:pole("ScalePan", sa + s * 1.1, 4.25, D - 7.5, 0.1, 0.9, GOLD, "Metal")
	end
	local ma = 1.2
	kit:pole("Mortar", ma, 3.7, D - 7.5, 0.8, 1, "#616161", "Slate")
	kit:rod("Pestle", ma + 0.3, 4.7, D - 7.5, 1.4, 0.2, "#9e9e9e", "Slate").rz = 1.1
	for k = 0, 2 do
		kit:box("Parcel", ma + 1.6 + k * 0.9, 3.7, D - 7.2 - (k % 2) * 0.5, 0.8, 0.5, 0.7, "#e9dcc0", "SmoothPlastic")
		kit:box("String", ma + 1.6 + k * 0.9, 3.7, D - 7.2 - (k % 2) * 0.5, 0.08, 0.52, 0.72, "#c62828")
	end
	-- Jars of dried herbs on the left wall's shelves, boxed teas and tonics on the right's.
	local HERBS = { "#8d6e63", "#c62828", "#6d4c41", "#a1887f", "#827717", "#bf8f45", "#4e342e", "#e0c27a" }
	shelves(kit, "left", 9.5, D - 10, 4, "#5a2e1a", function(k, a, y, b, n)
		local jar = k:pole("HerbJar", a, y, b, 1.3, 1, "#e8f4f8", "Glass")
		jar.t = 0.45
		k:pole("Herbs", a, y + 0.05, b, 0.85, 0.8, HERBS[1 + n % #HERBS], "SmoothPlastic")
		k:pole("JarLid", a, y + 1.3, b, 0.2, 1.05, if n % 2 == 0 then GOLD else LACQUER, "Metal")
	end, 1.6)
	shelves(kit, "right", 9.5, D - 10, 3, "#5a2e1a", function(k, a, y, b, n)
		k:box("TeaBox", a, y, b, 0.9, 1.5, 1.3, if n % 3 == 0 then LACQUER elseif n % 3 == 1 then "#1f6b4a" else "#e0a526", "SmoothPlastic")
		k:box("Label", a - 0.46, y + 0.5, b, 0.05, 0.6, 0.9, "#f3ead7", "SmoothPlastic")
	end, 1.8)
	-- Ginseng roots in a glass case by the window.
	local ga = -W / 4
	kit:box("CaseBase", ga, 0, 9, 4, 3, 2.4, "#4a2616", "Wood", true)
	kit:box("Velvet", ga, 3, 9, 3.8, 0.12, 2.2, "#7b1f1f", "SmoothPlastic")
	kit:box("CaseGlass", ga, 3, 9, 4, 1.6, 2.4, "#cfe8f5", "Glass").t = 0.65
	for k = 0, 2 do
		local a = ga - 1.1 + k * 1.1
		kit:rod("Ginseng", a, 3.35, 9, 1.2, 0.3, "#e3c9a0", "SmoothPlastic").ry = 0.6 + k * 0.5
		kit:rod("Rootlet", a + 0.3, 3.25, 9.2, 0.7, 0.1, "#d7b98a", "SmoothPlastic").ry = -0.4 + k * 0.3
	end
	-- Baskets of dried goods on a low stand.
	local ba = W / 4
	kit:box("BasketStand", ba, 0, 9, 5, 1.6, 2.6, "#6d4c41", "WoodPlanks", true)
	local GOODS = { "#b71c1c", "#5d4037", "#efe3c8" }
	for k = 0, 2 do
		local a = ba - 1.6 + k * 1.6
		kit:pole("Basket", a, 1.6, 9, 0.8, 1.4, "#b08850", "Wood")
		kit:pole("Goods", a, 2.3, 9, 0.2, 1.25, GOODS[k + 1], "SmoothPlastic")
		kit:box("PriceTag", a, 2.4, 9 - 0.72, 0.8, 0.5, 0.05, "#fafafa", "SmoothPlastic")
	end
end

MORE.dimsum = function(kit)
	local W, D = kit.W, kit.D
	-- Red lanterns over the tables.
	local n = math.clamp(math.floor(W / 10), 2, 6)
	for i = 0, n - 1 do
		lantern(kit, -W / 2 + (i + 0.5) * W / n, 13, 11.2, 1.7)
	end
	-- A gold lucky cat waving on the counter, by the till.
	local len = math.min(W * 0.4, 12)
	local ca = W / 2 - len / 2 - 2
	local la = ca + len / 2 - 0.6
	kit:ball("LuckyCat", la, 4.15, D - 7, 0.9, GOLD, "Metal")
	kit:ball("CatHead", la, 4.85, D - 7.05, 0.7, GOLD, "Metal")
	kit:box("CatCollar", la, 4.5, D - 7.05, 0.75, 0.12, 0.75, "#c62828", "SmoothPlastic")
	kit:rod("CatPaw", la + 0.4, 5.05, D - 7.05, 0.6, 0.2, GOLD, "Metal").rz = HALF_PI
	-- A long black lacquer panel on the left wall with a gold dragon winding along it.
	local pl = math.min(D - 12, 16)
	local wa = -W / 2 + 0.45
	kit:box("DragonPanel", wa, 7, 14, 0.12, 3.4, pl, "#1c1210", "SmoothPlastic")
	kit:box("PanelTrim", wa + 0.06, 6.8, 14, 0.1, 0.2, pl + 0.4, GOLD, "Metal")
	kit:box("PanelTrim", wa + 0.06, 10.4, 14, 0.1, 0.2, pl + 0.4, GOLD, "Metal")
	local segs = 9
	for k = 0, segs - 1 do
		local b = 14 - pl / 2 + 1.4 + k * (pl - 2.8) / (segs - 1)
		kit:ball("Dragon", wa + 0.18, 8.7 + math.sin(k * 1.1) * 0.9, b, if k == 0 then 1.1 else 0.8 - k * 0.03, GOLD, "Metal")
	end
	-- A lucky diamond on the right wall, a menu poster, a plant by the door.
	local d = kit:box("LuckyDiamond", W / 2 - 0.42, 7.6, 14, 0.1, 2.4, 2.4, "#c62828", "SmoothPlastic")
	d.rx = math.pi / 4
	local d2 = kit:box("DiamondTrim", W / 2 - 0.36, 7.4, 14, 0.06, 2.8, 2.8, GOLD, "Metal")
	d2.rx = math.pi / 4
	poster(kit, 1, 20, 6.5, 4, 3, "#f7e7b0", "HAR GOW\nSIU MAI\nBAO")
	plant(kit, -W / 2 + 2.2, 6.4, 0.9)
end

MORE.herbal = function(kit)
	local W, D = kit.W, kit.D
	-- Bundles of dried herbs hanging from a rail.
	local rl = math.min(W - 10, 14)
	kit:rod("HerbRail", 0, 12.5, 15, rl, 0.2, "#5d4037", "Wood")
	cord(kit, -rl / 2 + 0.4, 12.6, 15)
	cord(kit, rl / 2 - 0.4, 12.6, 15)
	local nb = math.max(3, math.floor(rl / 2.2))
	for k = 0, nb - 1 do
		local a = -rl / 2 + 1 + k * (rl - 2) / (nb - 1)
		kit:pole("Twine", a, 12, 15, 0.45, 0.06, "#8d6e3f")
		kit:box("Tie", a, 11.85, 15, 0.4, 0.2, 0.4, "#c62828", "SmoothPlastic")
		kit:pole("HerbBundle", a, 10.2, 15, 1.7, 0.7, if k % 3 == 0 then "#6b7f3a" elseif k % 3 == 1 then "#8d6e63" else "#a08a4a", "SmoothPlastic")
	end
	-- Red lanterns, hanging scrolls either side of the drawers, a stool at the counter, a plant.
	for _, s in { -1, 1 } do
		lantern(kit, s * W / 4, 19, 11, 1.5)
	end
	local cw = math.min(W - 6, 22)
	for _, s in { -1, 1 } do
		local a = s * (cw / 2 + 1.6)
		if math.abs(a) + 1 < W / 2 - 0.5 then
			kit:box("Scroll", a, 3.5, D - 0.55, 1.6, 6.5, 0.08, "#f3ead7", "SmoothPlastic")
			kit:rod("ScrollRod", a, 10.1, D - 0.55, 2, 0.2, "#3e2723", "Wood")
			kit:box("Ink", a, 5.5, D - 0.6, 0.3, 3.4, 0.05, "#212121")
		end
	end
	local len = math.min(W * 0.55, 16)
	stool(kit, -len / 2 + 1.2, D - 10.6, "#9a1b1b", 0, 1)
	plant(kit, W / 2 - 2.2, 6.2, 0.8)
end


-- ---- The Financial District's own businesses (Kegan, 2026-12-15) --------------------------------
-- broker   a trading floor: rows of desks with three screens of charts each, office chairs, a big
--          market wall with bars and the cities' clocks, a glass meeting room at the back
-- jeweler  a jeweller's: glass cases of rings, necklaces and watches on velvet, a mirrored back
--          wall, a chandelier, the vault door, a rug and chairs for customers

local BRONZE = "#b08a4a"
local UP, DOWN = "#2ee88a", "#ff5a5a"

-- A trading desk at (a, b): its trader sits on the door's side facing the market wall (+b), three
-- screens of charts angled round them, a keyboard and mouse, a phone and a coffee, papers, and a
-- drawer pedestal under the desk's walnut top on a dark steel frame.
local function tradeDesk(kit: Kit, a: number, b: number, k: number)
	kit:box("DeskTop", a, 2.5, b, 6, 0.2, 2.6, "#5b4636", "Wood", true)
	kit:box("DeskEdge", a, 2.42, b - 1.31, 6, 0.25, 0.06, "#2b2e33", "Metal")
	for _, s in { -1, 1 } do
		kit:box("DeskLeg", a + s * 2.85, 0, b - 1.1, 0.18, 2.5, 0.18, "#2b2e33", "Metal")
		kit:box("DeskLeg", a + s * 2.85, 0, b + 1.1, 0.18, 2.5, 0.18, "#2b2e33", "Metal")
	end
	kit:box("ModestyPanel", a, 0.9, b + 1.15, 5.5, 1.5, 0.08, "#3a3d42", "Metal")
	kit:box("Pedestal", a + 2, 0, b + 0.3, 1.3, 2.2, 1.8, "#3a3d42", "Metal", true)
	kit:box("DrawerPull", a + 2, 1.6, b - 0.62, 0.6, 0.06, 0.06, "#b0b6bc", "Metal")
	for m = -1, 1 do
		local ma = a + m * 1.9
		local mb = b + 0.55 + math.abs(m) * -0.2
		local show = monitor(kit, ma, 2.6, mb, -1, m * 0.3, 1.8, 1.15, nil, 0.45)
		local up = (k + m) % 3 ~= 0
		-- A price line across the screen, a candle row under it and the ticker's colour bar on top.
		show("Chart", 0, 0.12, 1.3, 0.07, if up then UP else DOWN, if up then 0.22 else -0.22)
		for i = -1, 1 do
			local hgt = 0.12 + 0.18 * hash(k * 5 + m + 3, 70 + i)
			show("ChartBar", i * 0.4, -0.3 + hgt / 2, 0.16, hgt, if (i + k + m) % 3 == 0 then DOWN else UP)
		end
	end
	kit:box("Keyboard", a - 0.3, 2.7, b - 0.55, 2, 0.08, 0.65, "#2b2e33", "SmoothPlastic")
	kit:box("Mouse", a + 1.2, 2.7, b - 0.5, 0.25, 0.1, 0.4, "#2b2e33", "SmoothPlastic")
	kit:box("DeskPhone", a - 2.3, 2.7, b + 0.2, 0.7, 0.25, 0.9, "#1b1d21", "SmoothPlastic")
	kit:pole("Coffee", a + 2.3, 2.7, b - 0.4, 0.45, 0.35, "#fafafa", "SmoothPlastic")
	local paper = kit:box("Papers", a + 1.7, 2.7, b + 0.35, 0.9, 0.05, 1.1, "#f5f5f0", "SmoothPlastic")
	paper.ry = 0.2 + 0.3 * hash(k, 71)
	-- The chair, on the door side, the trader facing the screens and the market wall beyond them.
	local cb = b - 2.2
	kit:pole("ChairBase", a, 0, cb, 0.15, 1.7, "#2b2e33", "Metal")
	kit:pole("ChairStem", a, 0.15, cb, 1.3, 0.25, "#9e9e9e", "Metal")
	kit:box("ChairSeat", a, 1.45, cb, 1.6, 0.35, 1.6, "#1f2a3a", "Fabric")
	kit:box("ChairBack", a, 1.8, cb - 0.8, 1.6, 2.1, 0.25, "#1f2a3a", "Fabric")
	for _, s in { -1, 1 } do
		kit:box("ChairArm", a + s * 0.85, 2.05, cb, 0.15, 0.12, 1.1, "#2b2e33", "Metal")
	end
	kit:spot(a, cb, 0, 1, 1.8)
end

FIT.broker = function(kit)
	local W, D = kit.W, kit.D
	-- The market wall at the back: a dark board with green and red bars and the index's word.
	local mw = math.min(W - 6, 24)
	kit:box("MarketWall", 0, 4.5, D - 0.6, mw, 7, 0.3, "#0b1622", "SmoothPlastic")
	kit:box("MarketFrame", 0, 4.3, D - 0.55, mw + 0.6, 7.4, 0.2, "#2b2e33", "Metal")
	local head = kit:box("MarketTitle", 0, 9.6, D - 0.8, math.min(mw - 2, 14), 1.4, 0.1, "#0b1622", "SmoothPlastic")
	head.text, head.tc, head.font = "VELORA 500  +1.84%", UP, "GothamBlack"
	local nb = math.floor((mw - 2) / 1.3)
	for k = 0, nb - 1 do
		local h = 0.6 + 3.4 * hash(kit.seed + k, 41)
		kit:box("MarketBar", -mw / 2 + 1 + (k + 0.5) * (mw - 2) / nb, 5, D - 0.8, 0.8, h, 0.1, if hash(kit.seed + k, 42) < 0.65 then UP else DOWN, "Neon")
	end
	-- The cities' clocks over the market wall.
	local CLOCKS = { "VELORA", "HIGHVALE", "THE HUB", "THE FARMS" }
	for k, name in CLOCKS do
		local a = -mw / 2 + (k - 0.5) * mw / #CLOCKS
		local face = kit:rod("WallClock", a, 13, D - 0.5, 0.2, 1.5, "#fafafa")
		face.ry = HALF_PI
		kit:box("ClockHand", a, 13, D - 0.62, 0.1, 0.6, 0.05, "#212121").rz = k * 0.7
		local tag = kit:box("ClockName", a, 11.6, D - 0.55, 2.4, 0.6, 0.1, "#2b2e33", "SmoothPlastic")
		tag.text, tag.tc = name, "#f5f5f5"
	end
	-- Rows of trading desks, the traders facing the market wall over their screens.
	local per = math.max(1, math.floor((W - 4) / 7))
	local made = 0
	local ra = -W / 2 + 4.2
	for row = 0, 1 do
		local b = if row == 0 then 12 else 18.5
		for c = 0, per - 1 do
			local a = -((per - 1) * 7) / 2 + c * 7
			-- (Clear of the door's way in and of the reception desk by it.)
			local byDesk = row == 0 and a - 3 < ra + 3.5
			if made < 6 and not (row == 0 and math.abs(a) < 4.2) and not byDesk then
				tradeDesk(kit, a, b, made)
				made += 1
			end
		end
	end
	-- A reception desk by the door.
	kit:box("Reception", ra, 0, 6, 4.6, 3.4, 2, "#1c1d21", "SmoothPlastic", true)
	kit:box("ReceptionTop", ra, 3.4, 6, 5, 0.25, 2.4, BRONZE, "Metal")
	kit:spot(ra, 8.2, 0, -1, nil, "staff")
end

FIT.jeweler = function(kit)
	local W, D = kit.W, kit.D
	-- Glass cases along both side walls and across the back, black lacquer bases, velvet inside.
	local VELVET = if kit:r(43) < 0.5 then "#1a2a5a" else "#5a1426"
	local function case(a: number, b: number, w: number, d: number, k: number)
		kit:box("CaseBase", a, 0, b, w, 3, d, "#141518", "SmoothPlastic", true)
		kit:box("CaseTrim", a, 3, b, w + 0.1, 0.12, d + 0.1, BRONZE, "Metal")
		kit:box("Velvet", a, 3.12, b, w - 0.4, 0.1, d - 0.4, VELVET, "SmoothPlastic")
		kit:box("CaseGlass", a, 3.12, b, w, 1.6, d, "#dff1f8", "Glass").t = 0.7
		-- What's on show: rings, a watch or a necklace on a little bust, by turns.
		local along = w > d
		local len = if along then w else d
		local n = math.max(1, math.floor((len - 1) / 1.6))
		for i = 0, n - 1 do
			local s = -len / 2 + 0.8 + (i + 0.5) * (len - 1.6) / n
			local ia, ib = if along then a + s else a, if along then b else b + s
			local kind = (i + k) % 3
			if kind == 0 then
				kit:pole("Ring", ia, 3.22, ib, 0.12, 0.45, "#e8c66a", "Metal")
				kit:ball("Gem", ia, 3.42, ib, 0.22, if (i + k) % 2 == 0 then "#e3f2fd" else "#e53935", "Glass")
			elseif kind == 1 then
				kit:box("WatchStrap", ia, 3.22, ib, 0.3, 0.06, 0.9, "#3e2723", "SmoothPlastic")
				kit:pole("WatchFace", ia, 3.28, ib, 0.12, 0.5, "#cfd8dc", "Metal")
			else
				kit:pole("Bust", ia, 3.22, ib, 0.9, 0.35, "#0d0d0f", "SmoothPlastic")
				kit:ball("BustTop", ia, 4.2, ib, 0.6, "#0d0d0f", "SmoothPlastic")
				kit:pole("Necklace", ia, 3.9, ib, 0.08, 0.55, "#e8c66a", "Metal")
			end
		end
	end
	local sl = math.min(D - 12, 12)
	for _, s in { -1, 1 } do
		case(s * (W / 2 - 1.8), 7.5 + sl / 2, 2.4, sl, if s < 0 then 0 else 1)
	end
	local cw = math.min(W - 12, 14)
	case(0, D - 9, cw, 2.4, 2)
	-- The counter behind the back case, the mirrored back wall with lit niches, the vault door.
	counter(kit, 0, D - 5.4, math.min(cw, 8), "#efe9df", "#141518")
	kit:box("Mirror", 0, 4, D - 0.45, math.min(W - 8, 18), 7, 0.1, "#e3eef5", "Glass").t = 0.15
	for _, s in { -1, 1 } do
		local va = s * math.min(W / 2 - 4, 12)
		if s > 0 then
			kit:rod("VaultDoor", va, 4.5, D - 0.8, 0.6, 5, "#b0b6bc", "Metal").ry = HALF_PI
			kit:rod("VaultWheel", va, 4.5, D - 1.2, 0.3, 1.6, "#d4a53a", "Metal").ry = HALF_PI
			kit:box("VaultBolt", va, 4.4, D - 1.4, 2.2, 0.2, 0.2, "#d4a53a", "Metal")
		else
			kit:box("Niche", va, 4, D - 0.6, 3, 4, 0.2, "#1c1d21", "SmoothPlastic")
			kit:ball("NicheGem", va, 6, D - 1, 0.8, "#4fc3f7", "Glass")
			kit:box("NicheLight", va, 7.7, D - 0.8, 2, 0.15, 0.4, "#fff3d6", "Neon")
		end
	end
	-- Two chairs at the side cases, a round rug in the middle.
	for _, s in { -1, 1 } do
		local a = s * (W / 2 - 4.6)
		kit:pole("ChairLeg", a, 0, 11, 1.8, 0.3, "#d4a53a", "Metal")
		kit:pole("ChairSeat", a, 1.8, 11, 0.4, 1.4, "#f3e9dc", "SmoothPlastic")
		kit:spot(a, 11, s, 0, 2.2)
	end
	kit:pole("Rug", 0, 0.08, 15, 0.06, math.min(W - 10, 10), "#e9e1d4", "SmoothPlastic")
end

MORE.broker = function(kit)
	local W, D = kit.W, kit.D
	-- A glass meeting room in the back corner, a water cooler, plants, a ticker strip on the wall.
	local ma = W / 2 - 4.5
	if W >= 44 then
		kit:box("MeetGlass", ma - 4, 0.08, D - 5, 0.2, 8, 8, "#dff1f8", "Glass").t = 0.6
		kit:box("MeetGlass", ma, 0.08, D - 9, 8, 8, 0.2, "#dff1f8", "Glass").t = 0.6
		kit:box("MeetTable", ma, 2.4, D - 5, 4, 0.2, 3, "#1c1d21", "SmoothPlastic", true)
		kit:pole("MeetLeg", ma, 0, D - 5, 2.4, 0.4, "#9e9e9e", "Metal")
		for _, s in { -1, 1 } do
			kit:chair("MeetChair", ma + s * 2.6, 0, D - 5, 1.4, 1.8, 1.4, "#1f2a3a", "SmoothPlastic", false, -s, 0)
		end
	end
	kit:box("Cooler", -W / 2 + 1.6, 0.08, 14.5, 1.6, 3.8, 1.6, "#eceff1", "Metal", true)
	kit:pole("CoolerJug", -W / 2 + 1.6, 3.9, 14.5, 1.8, 1.2, "#4fc3f7", "Glass").t = 0.3
	plant(kit, W / 2 - 2, 6.4, 0.9)
	local strip = kit:box("WallTicker", -W / 2 + 0.42, 9, D / 2, 0.1, 1, math.min(D - 8, 18), "#0b1622", "SmoothPlastic")
	strip.ry = -HALF_PI
	strip.w, strip.d = math.min(D - 8, 18), 0.1
	strip.text, strip.tc, strip.font = "CRTP +2.4   MRD +1.1   HVLE -0.6   TURBO +3.0", UP, "GothamBlack"
	for k = 0, 2 do
		pendant(kit, -W / 4 + k * W / 4, 14.5, "#2b2e33", 3.2)
	end
end

MORE.jeweler = function(kit)
	local W, D = kit.W, kit.D
	-- A crystal chandelier on a chain, spotlights over the cases, a doorman's stand, a plant.
	local cy = 11.6
	cord(kit, 0, cy + 0.6, 15)
	kit:pole("ChandelierRing", 0, cy, 15, 0.4, 3.2, "#d4a53a", "Metal")
	for k = 0, 7 do
		local ang = k / 8 * math.pi * 2
		kit:ball("Crystal", math.cos(ang) * 1.4, cy - 0.5, 15 + math.sin(ang) * 1.4, 0.5, "#f5fbff", "Glass")
		kit:ball("Candle", math.cos(ang) * 1.4, cy + 0.6, 15 + math.sin(ang) * 1.4, 0.35, "#fff3c4", "Neon")
	end
	kit:ball("CrystalDrop", 0, cy - 0.9, 15, 0.8, "#f5fbff", "Glass")
	for _, s in { -1, 1 } do
		kit:box("Spot", s * (W / 2 - 1.8), kit.H - 0.7, 12, 0.8, 0.4, 3, "#fff3d6", "Neon")
	end
	plant(kit, -W / 2 + 2.2, 4.6, 0.8)
	kit:box("PriceCard", 0, 3.25, D - 9 - 1.25, 1.4, 0.5, 0.05, "#fafafa", "SmoothPlastic")
end


-- ---- The Seaport's own businesses (Kegan, 2026-12-15) --------------------------------------------
-- fish     a fishmonger's: a long slab of crushed ice with the day's catch laid out on it, a lobster
--          tank, scales, a chalkboard of prices, crates of fish, nets and a life ring on the walls
-- chowder  a seafood shack: a counter with a steaming chowder pot, wooden booths, nets and floats
--          hung from the ceiling, an oar and a ship's wheel on the walls

local CATCH = { "#c0c8cf", "#e6835a", "#9aa7b0", "#f0b27a", "#7f8c8d", "#d98b8b" }

-- A life ring on a wall (side -1 / 1) at depth b: a white ring in red quarters.
local function lifeRing(kit: Kit, side: number, b: number, y: number)
	local wa = side * (kit.W / 2 - 0.45)
	for k = 0, 7 do
		local ang = k / 8 * math.pi * 2
		local seg = kit:box("LifeRing", wa, y + math.sin(ang) * 1.1 - 0.45, b + math.cos(ang) * 1.1, 0.3, 0.9, 0.6, if k % 2 == 0 then "#e53935" else "#f4f4f2", "SmoothPlastic")
		seg.rx = -ang
	end
end

-- A net slung across a side wall with floats along its top.
local function wallNet(kit: Kit, side: number, b: number, len: number, y: number)
	local wa = side * (kit.W / 2 - 0.35)
	kit:box("Net", wa, y, b, 0.1, 3.2, len, "#6f9a7a", "Fabric")
	local n = math.max(2, math.floor(len / 2.4))
	for k = 0, n - 1 do
		kit:ball("NetFloat", wa - side * 0.3, y + 3.2, b - len / 2 + (k + 0.5) * len / n, 0.6, if k % 2 == 0 then "#f28c28" else "#f6c445", "SmoothPlastic")
	end
end

FIT.fish = function(kit)
	local W, D = kit.W, kit.D
	-- The ice slab across the shop: a stainless counter, crushed ice sloping toward the customers,
	-- the catch laid in rows on it, price tags stuck in the ice.
	local len = math.min(W - 8, 22)
	local sb = 10
	kit:box("IceCounter", 0, 0, sb, len, 3, 3.2, "#cfd8dc", "Metal", true)
	local ice = kit:box("IceBed", 0, 3, sb, len - 0.4, 0.5, 3, "#e8f6fb", "Ice")
	ice.rx = 0.12
	local n = math.floor((len - 1) / 1.5)
	for row = 0, 1 do
		for k = 0, n - 1 do
			local a = -len / 2 + 0.75 + (k + 0.5) * (len - 1.5) / n
			local f = kit:ball("Catch", a, 3.75 + row * 0.2, sb - 0.6 + row * 1.2, 0.5, CATCH[1 + (k + row * 3) % #CATCH], "SmoothPlastic")
			f.w, f.h, f.d = 0.7, 0.45, 1.4
		end
	end
	for k = 0, 2 do
		local tag = kit:box("PriceTag", -len / 2 + 3 + k * (len - 6) / 2, 3.6, sb - 1.4, 1.4, 0.8, 0.1, "#fafafa", "SmoothPlastic")
		tag.text, tag.tc = ({ "COD", "CRAB", "SALMON" })[k + 1], "#1d3346"
	end
	-- The fishmonger behind it, scales on the counter's end.
	kit:spot(len / 2 - 3, sb + 2.6, 0, -1, nil, "staff")
	kit:spot(-2, sb - 3, 0, 1)
	kit:box("Scale", len / 2 - 1.4, 3, sb + 0.8, 1.4, 0.8, 1.2, "#b0b6bc", "Metal")
	kit:box("ScalePan", len / 2 - 1.4, 3.8, sb + 0.8, 1.6, 0.1, 1.6, "#dfe6ea", "Metal")
	-- A lobster tank by the side wall: glass, blue water, lobsters on the gravel.
	local ta = -W / 2 + 3
	kit:box("TankBase", ta, 0, D - 7, 3.4, 2.4, 6, "#1d3346", "WoodPlanks", true)
	kit:box("TankWater", ta, 2.4, D - 7, 3, 2.6, 5.6, "#4fb3d9", "Glass").t = 0.45
	kit:box("TankGravel", ta, 2.4, D - 7, 3, 0.3, 5.6, "#c8b89a", "Sand")
	for k = 0, 2 do
		local l = kit:ball("Lobster", ta - 0.6 + (k % 2) * 1.2, 2.95, D - 9 + k * 1.8, 0.5, "#c0392b", "SmoothPlastic")
		l.w, l.h, l.d = 0.6, 0.4, 1.3
	end
	-- The day's prices on a chalkboard over the back.
	board(kit, 0, 7, math.min(W - 10, 12), 4, "#22302a", "TODAY'S CATCH\nCOD   CRAB   SALMON   OYSTERS")
end

MORE.fish = function(kit)
	local W, D = kit.W, kit.D
	-- Crates of fish on ice along the other side, a net and a life ring on the walls, lamps.
	local ca = W / 2 - 2.6
	for k = 0, 1 do
		local cb = 8 + k * 4
		kit:box("FishCrate", ca, 0, cb, 2.8, 1.6, 2.4, "#c8a870", "WoodPlanks", true)
		kit:box("CrateIce", ca, 1.6, cb, 2.4, 0.2, 2, "#e8f6fb", "Ice")
		for f = 0, 2 do
			local fish = kit:ball("Catch", ca - 0.8 + f * 0.8, 1.95, cb, 0.4, CATCH[1 + (f + k) % #CATCH], "SmoothPlastic")
			fish.w, fish.h, fish.d = 0.5, 0.35, 1.1
		end
	end
	wallNet(kit, 1, D - 6, math.min(D - 14, 8), 7)
	lifeRing(kit, -1, 14, 7)
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 10, "#1d3346", 3)
	end
end

FIT.chowder = function(kit)
	local W, D = kit.W, kit.D
	-- The counter at the back with the big chowder pot steaming on it, the menu over it.
	local cl = math.min(W - 10, 14)
	counter(kit, 0, D - 6, cl, "#f4f1ea", "#1d3346")
	local pa = -cl / 2 + 2
	kit:pole("ChowderPot", pa, 3.7, D - 6, 1.6, 2.2, "#b0b6bc", "Metal")
	kit:pole("Chowder", pa, 5.2, D - 6, 0.15, 1.9, "#f3e6c8", "SmoothPlastic")
	kit:box("Ladle", pa + 0.6, 5.3, D - 6, 0.2, 1.6, 0.2, "#9e9e9e", "Metal")
	board(kit, 0, 7, math.min(W - 10, 12), 3.6, "#1d3346", "CLAM CHOWDER\nFISH AND CHIPS\nLOBSTER ROLL")
	-- Wooden booths down the side walls, a table between each pair of benches.
	for _, side in { -1, 1 } do
		local wa = side * (W / 2 - 3)
		for k = 0, 1 do
			local bb = 9 + k * 8
			kit:box("BoothTable", wa, 2.4, bb, 3.2, 0.25, 3, "#8a6a4a", "WoodPlanks", true)
			kit:box("BoothLeg", wa, 0, bb, 0.5, 2.4, 0.5, "#3e2723", "Wood")
			for _, e in { -1, 1 } do
				kit:box("BoothSeat", wa, 0, bb + e * 2.6, 3.2, 1.6, 1.4, "#b3261e", "SmoothPlastic", true)
				kit:box("BoothBack", wa, 1.6, bb + e * 3.2, 3.2, 2.4, 0.3, "#8a6a4a", "WoodPlanks")
				kit:spot(wa, bb + e * 2.4, 0, -e, 1.6)
			end
		end
	end
end

MORE.chowder = function(kit)
	local W, D = kit.W, kit.D
	-- Nets and floats hung on the walls, an oar, a ship's wheel, lamps like ship's lanterns.
	wallNet(kit, -1, D - 8, math.min(D - 16, 6), 6.5)
	lifeRing(kit, 1, D - 8, 8)
	local wb = 5
	kit:box("Oar", -W / 2 + 0.5, 5, wb, 0.2, 0.4, 7, "#c8a870", "Wood")
	local wheel = kit:rod("ShipWheel", W / 2 - 0.5, 9, 11, 0.3, 2.6, "#7a5a3a", "Wood")
	wheel.ry = 0
	for k = 0, 3 do
		local spoke = kit:box("WheelSpoke", W / 2 - 0.5, 9 - 1.8, 11, 0.2, 3.6, 0.25, "#7a5a3a", "Wood")
		spoke.rx = k * math.pi / 4
	end
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 13, "#c9a24a", 3)
	end
end


-- ---- Mango Key's shops (shared/IslandTown) ------------------------------------------------------

local SURF = { "#ff7043", "#29b6f6", "#ffca28", "#66bb6a", "#ec407a", "#7e57c2", "#26c6da", "#f4f1ea" }

-- A surfboard standing against a side wall (side -1 / 1) at depth b, leaning back a little: its
-- body, a rounded nose and tail (discs), a stripe down it and a fin.
local function surfboard(kit: Kit, side: number, b: number, len: number, c: string, stripe: string)
	local wa = side * (kit.W / 2 - 0.9)
	local lean = side * 0.08
	local body = kit:box("Surfboard", wa, 0.9, b, 0.3, len - 1.8, 1.8, c, "SmoothPlastic", true)
	body.rz = lean
	for _, e in { 0.9, len - 0.9 } do
		local disc = kit:box("SurfboardEnd", wa - side * (e - len / 2) * 0.08, e - 0.9, b, 0.3, 1.8, 1.8, c, "SmoothPlastic")
		disc.s, disc.rz = "Cylinder", lean
	end
	local st = kit:box("SurfStripe", wa - side * 0.17, 1.2, b, 0.05, len - 2.4, 0.35, stripe, "SmoothPlastic")
	st.rz = lean
	local fin = kit:box("SurfFin", wa - side * 0.4, 1.1, b, 0.6, 0.9, 0.12, "#263238", "SmoothPlastic")
	fin.rz = lean
end

FIT.surf = function(kit)
	local W, D = kit.W, kit.D
	-- Boards stood in a row down the left wall, longboards at the back.
	local n = math.floor((D - 10) / 2.6)
	for k = 0, n - 1 do
		surfboard(kit, -1, 6 + k * 2.6, if k >= n - 2 then 9.5 else 7 + (k % 3) * 0.6, SURF[k % #SURF + 1], SURF[(k + 3) % #SURF + 1])
	end
	-- Wetsuits on a rail down the right wall.
	local wa = W / 2 - 1.6
	local r = kit:rod("SuitRail", wa, 7.6, D / 2 - 2, D - 16, 0.2, "#9e9e9e", "Metal")
	r.ry = HALF_PI
	for _, e in { 6 + 1, D - 11 } do
		kit:box("RailBracket", W / 2 - 0.9, 7.4, e, 1.4, 0.2, 0.2, "#9e9e9e", "Metal")
	end
	local m = math.floor((D - 18) / 1.6)
	for k = 0, m - 1 do
		local b = 8 + k * 1.6
		kit:box("Hanger", wa, 7.1, b, 0.15, 0.5, 1.4, "#424242", "Metal")
		kit:box("Wetsuit", wa, 3.1, b, 0.35, 4, 1.5, "#1d1f24", "Fabric")
		kit:box("SuitPanel", wa, 5.1, b, 0.4, 1.4, 1.55, SURF[(k * 3) % #SURF + 1], "Fabric")
	end
	-- The counter at the back, wax and leashes on it, the shaper's longboard on the wall over it.
	local cl = math.min(W - 12, 12)
	counter(kit, 2, D - 6, cl, "#f2e3c6", "#0097a7")
	for k = 0, 3 do
		kit:box("WaxBar", 2 - cl / 2 + 1.2 + k * 0.8, 3.7, D - 6.3, 0.6, 0.4, 0.9, SURF[k + 1], "SmoothPlastic")
	end
	local lb = kit:box("WallBoard", 0, 8.2, D - 0.75, 12, 1.9, 0.3, "#ffca28", "SmoothPlastic")
	lb.text, lb.tc = "BIG WAVES", "#0b4f6c"
	for _, e in { -6.5, 6.5 } do
		local disc = kit:box("WallBoardEnd", e, 8.2, D - 0.75, 0.3, 1.9, 1.9, "#ffca28", "SmoothPlastic")
		disc.s, disc.ry = "Cylinder", HALF_PI
	end
	for _, e in { -4, 4 } do
		kit:box("BoardBracket", e, 7.9, D - 0.9, 0.3, 0.3, 0.6, "#5d4037", "Wood")
	end
	board(kit, 2, 11.2, math.min(W - 10, 12), 2.2, "#0b4f6c", "WAX   FINS   LEASHES")
end

MORE.surf = function(kit)
	local W = kit.W
	-- A table of folded tees and hats in the middle, a sunglasses stand, plants, pendant lamps.
	kit:box("TeeTable", 0, 0, 13, 6, 2.8, 3.4, "#c8a870", "WoodPlanks", true)
	for k = 0, 5 do
		local a = -2.2 + (k % 3) * 2.2
		local b = 12.2 + math.floor(k / 3) * 1.6
		for l = 0, 2 do
			kit:box("FoldedTee", a, 2.8 + l * 0.3, b, 1.7, 0.28, 1.3, SURF[(k + l) % #SURF + 1], "Fabric")
		end
	end
	for k = 0, 2 do
		kit:pole("Hat", -2 + k * 2, 2.8, 14.1, 0.5, 1.2, "#e8d3a3", "Fabric")
		kit:pole("HatBrim", -2 + k * 2, 2.8, 14.1, 0.08, 2, "#e8d3a3", "Fabric")
	end
	kit:pole("ShadesStand", 4.6, 0, 20, 5.6, 0.3, "#9e9e9e", "Metal")
	kit:pole("ShadesFoot", 4.6, 0, 20, 0.2, 1.8, "#9e9e9e", "Metal")
	for k = 0, 3 do
		kit:box("Shades", 4.6, 2.4 + k * 0.9, 19.7, 1.2, 0.35, 0.15, if k % 2 == 0 then "#212121" else "#ff7043", "SmoothPlastic")
	end
	plant(kit, W / 2 - 2, 4.2, 1)
	plant(kit, -W / 2 + 4, kit.D - 3, 1.1)
	poster(kit, 1, kit.D - 6, 8, 5, 3.4, "#29b6f6", "SURF POINT")
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 11, "#0097a7", 3)
	end
end

FIT.rentals = function(kit)
	local W, D = kit.W, kit.D
	-- The rental desk across the back, the key board behind it (tags in rows on hooks).
	local cl = math.min(W - 8, 16)
	counter(kit, 0, D - 7, cl, "#f2e3c6", "#ef6c00")
	local kw = math.min(W - 10, 10)
	kit:box("KeyBoard", 0, 5, D - 0.7, kw, 4, 0.3, "#5d4037", "Wood")
	for row = 0, 2 do
		for k = 0, 5 do
			local a = -kw / 2 + 1 + k * (kw - 2) / 5
			kit:box("KeyHook", a, 8 - row * 1.2, D - 0.95, 0.12, 0.12, 0.3, "#c9a227", "Metal")
			kit:box("KeyTag", a, 7.2 - row * 1.2, D - 0.92, 0.45, 0.65, 0.08, SURF[(row * 6 + k) % #SURF + 1], "SmoothPlastic")
		end
	end
	board(kit, 0, 10, math.min(W - 10, 12), 2.4, "#ef6c00", "BUGGIES   JEEPS   TUK-TUKS")
	-- Helmets on a shelf by the right wall, a brochure stand by the door.
	shelves(kit, "right", 10, 18, 3, "#8d6e63", function(k2, a, y, b, i)
		k2:ball("Helmet", a, y + 0.55, b, 1.1, SURF[i % #SURF + 1], "SmoothPlastic")
	end, 2)
	kit:box("BrochureStand", -W / 2 + 2.5, 0, 6, 1.6, 4.6, 1.2, "#5d4037", "Wood", true)
	for k = 0, 3 do
		kit:box("Brochure", -W / 2 + 2.5, 1.2 + k * 0.85, 5.35, 1.2, 0.7, 0.1, SURF[(k * 2) % #SURF + 1], "SmoothPlastic")
	end
end

MORE.rentals = function(kit)
	local W, D = kit.W, kit.D
	-- A big painted island map on the left wall, a bench to wait on, a tyre stack, a plant, lamps.
	poster(kit, -1, D / 2 + 2, 5, 10, 6, "#7fcfd8", "MANGO KEY")
	kit:box("WaitBench", -W / 2 + 2, 0, 14, 2.2, 1.7, 6, "#8d6e63", "WoodPlanks", true)
	kit:box("WaitBenchBack", -W / 2 + 1.1, 1.7, 14, 0.3, 2.2, 6, "#8d6e63", "WoodPlanks")
	kit:spot(-W / 2 + 2.2, 13, 1, 0, 1.7)
	for k = 0, 2 do
		kit:pole("Tyre", W / 2 - 3, 0.08 + k * 1.1, 6, 1.05, 2.8, "#1d1f24", "Rubber")
	end
	kit:pole("TyreRim", W / 2 - 3, 2.3, 6, 1.1, 1.4, "#b0b6bc", "Metal")
	plant(kit, -W / 2 + 2, D - 3, 1)
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 12, "#ef6c00", 3)
	end
end

local SHELLS = { "#f6d7c3", "#f2b8a2", "#fff3e0", "#e8c39e", "#f7c6d9", "#d7b899" }

FIT.souvenir = function(kit)
	local W, D = kit.W, kit.D
	-- Shelves of shells down both side walls, the counter by the door's right, tees on the back.
	shelves(kit, "left", 7, D - 5, 4, "#c8a870", function(k2, a, y, b, i)
		k2:ball("Shell", a, y + 0.4, b, 0.8, SHELLS[i % #SHELLS + 1], "SmoothPlastic")
	end, 1.2)
	shelves(kit, "right", 12, D - 5, 4, "#c8a870", function(k2, a, y, b, i)
		if i % 3 == 0 then
			k2:pole("SnowGlobeBase", a, y, b, 0.3, 0.9, "#5d4037", "Wood")
			k2:ball("SnowGlobe", a, y + 0.75, b, 0.9, "#bfe8f5", "Glass").t = 0.3
		else
			k2:pole("Jar", a, y, b, 1.1, 0.8, "#cfe8ee", "Glass").t = 0.25
			k2:ball("JarShell", a, y + 0.4, b, 0.5, SHELLS[i % #SHELLS + 1], "SmoothPlastic")
		end
	end, 1.3)
	local cl = 8
	counter(kit, W / 2 - cl / 2 - 1.5, 6, cl, "#f2e3c6", "#ec407a")
	-- Tees pinned across the back wall.
	local n = math.max(2, math.floor((W - 8) / 3.4))
	for k = 0, n - 1 do
		local a = -(n - 1) * 1.7 + k * 3.4
		kit:box("WallTee", a, 6.5, D - 0.6, 2.6, 3, 0.1, SURF[k % #SURF + 1], "Fabric")
		kit:box("TeeSleeves", a, 8.6, D - 0.62, 3.2, 0.9, 0.1, SURF[k % #SURF + 1], "Fabric")
	end
	board(kit, 0, 10.6, math.min(W - 10, 12), 2.2, "#ec407a", "SHELLS   GIFTS   POSTCARDS")
end

MORE.souvenir = function(kit)
	local W, D = kit.W, kit.D
	-- A postcard spinner, a straw-hat stand, coconut friends on a crate, lamps.
	kit:pole("SpinnerPole", -1, 0, 15, 6, 0.25, "#9e9e9e", "Metal")
	kit:pole("SpinnerFoot", -1, 0, 15, 0.2, 2, "#9e9e9e", "Metal")
	for row = 0, 3 do
		for k = 0, 3 do
			local ang = k * HALF_PI
			local card = kit:box("Postcard", -1 + math.sin(ang) * 0.6, 1.8 + row * 1.1, 15 + math.cos(ang) * 0.6, 0.9, 1, 0.06, SURF[(row + k) % #SURF + 1], "SmoothPlastic")
			card.ry = ang
		end
	end
	kit:pole("HatStand", 3.5, 0, D - 9, 5.4, 0.3, "#8d6e63", "Wood")
	for k = 0, 2 do
		kit:pole("StrawHat", 3.5, 2.6 + k * 1.2, D - 9, 0.5, 1.3, "#e8d3a3", "Fabric")
		kit:pole("StrawBrim", 3.5, 2.6 + k * 1.2, D - 9, 0.08, 2.2, "#e8d3a3", "Fabric")
	end
	crates(kit, -W / 2 + 4.5, D - 3, 1, "#c8a870")
	for k = 0, 2 do
		kit:ball("Coconut", -W / 2 + 3.6 + k * 0.9, 2.1, D - 3, 0.9, "#6d4c2f", "SmoothPlastic")
	end
	plant(kit, W / 2 - 2, D - 3, 1)
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 12, "#ec407a", 3)
	end
end

FIT.tackle = function(kit)
	local W, D = kit.W, kit.D
	-- Fishing rods stood in a rack along the left wall, reels on the shelf over them.
	local n = math.floor((D - 12) / 1.1)
	kit:box("RodRack", -W / 2 + 1.4, 0, D / 2 - 1, 1.2, 0.8, D - 12, "#5d4037", "Wood", true)
	kit:box("RodRackTop", -W / 2 + 1.0, 6, D / 2 - 1, 0.5, 0.3, D - 12, "#5d4037", "Wood")
	for k = 0, n - 1 do
		local b = 6 + k * 1.1
		kit:pole("FishingRod", -W / 2 + 1.3, 0.8, b, 8.6, 0.16, if k % 2 == 0 then "#263238" else "#8d1e1e", "SmoothPlastic")
		kit:pole("RodGrip", -W / 2 + 1.3, 0.8, b, 1.6, 0.3, "#3e2723", "Fabric")
		kit:box("Reel", -W / 2 + 1.6, 2.8, b, 0.4, 0.55, 0.55, "#b0b6bc", "Metal")
	end
	-- The bait cooler at the back (glass front), the counter on the right.
	cabinet(kit, -2, 7, 6.5, 3, "#f4f4f2")
	coolerShelves(kit, -2, 7, 3, { 2.2, 4.2 })
	for k = 0, 5 do
		kit:pole("BaitTub", -4.6 + (k % 3) * 2.6, if k < 3 then 2.2 else 4.2, D - 2.4, 0.7, 1.1, if k % 2 == 0 then "#ffffff" else "#ffd54f", "SmoothPlastic")
	end
	local door = kit:box("CoolerGlass", -2, 0.5, D - 3.65, 6.4, 5.5, 0.1, "#d6eef5", "Glass")
	door.t = 0.6
	counter(kit, W / 2 - 6, 10, 8, "#f2e3c6", "#2e7d32")
	-- (Beside the mounted fish on the same wall, MORE.tackle, not over it.)
	board(kit, 6.4, 9.2, 7, 2.2, "#2e7d32", "LIVE BAIT")
end

MORE.tackle = function(kit)
	local W, D = kit.W, kit.D
	-- Tackle boxes on shelves down the right wall, a net and a mounted fish, waders, lamps.
	shelves(kit, "right", 14, D - 5, 3, "#8d6e63", function(k2, a, y, b, i)
		k2:box("TackleBox", a, y, b, 1.3, 0.9, 1.6, if i % 2 == 0 then "#2e7d32" else "#ef6c00", "SmoothPlastic")
		k2:box("TackleHandle", a, y + 0.9, b, 0.2, 0.25, 0.9, "#212121", "SmoothPlastic")
	end, 2)
	wallNet(kit, 1, 7, 5, 7)
	local fish = kit:ball("MountedFish", 0, 12.2, D - 0.8, 1.2, "#5f8fa8", "SmoothPlastic")
	fish.w, fish.h, fish.d = 3.4, 1.4, 0.6
	-- (A pale belly, a forked tail, fins, a gill and an eye: a bare oval read as a blue bean.)
	local belly = kit:ball("FishBelly", 0.1, 11.95, D - 0.86, 1, "#dfe8ec", "SmoothPlastic")
	belly.w, belly.h, belly.d = 2.7, 0.9, 0.6
	for _, e in { -1, 1 } do
		kit:box("FishTail", -1.95, 12.05 + e * 0.38, D - 0.8, 1.1, 0.42, 0.14, "#3f6f88").rz = -e * 0.65
	end
	kit:box("FishFin", 0.1, 12.72, D - 0.8, 1.5, 0.5, 0.12, "#3f6f88").rz = -0.12
	kit:box("FishFin", 0.35, 12.0, D - 1.18, 0.7, 0.26, 0.08, "#3f6f88").rz = 0.5
	kit:box("FishGill", 0.85, 12.0, D - 1.1, 0.07, 0.6, 0.1, "#2f5567")
	kit:ball("FishEye", 1.25, 12.32, D - 1.02, 0.2, "#111111", "SmoothPlastic")
	local plate = kit:box("FishPlate", 0, 11.0, D - 0.73, 1.8, 0.4, 0.06, "#c9a227", "Metal")
	plate.text, plate.tc, plate.ts, plate.font = "THE BIG ONE", "#3b2a20", "none", "LuckiestGuy"
	kit:box("FishMount", 0, 10.8, D - 0.6, 5, 2.8, 0.2, "#5d4037", "Wood")
	for k = 0, 1 do
		kit:box("Waders", -W / 2 + 4 + k * 1.8, 0.08, D - 2.5, 1.4, 5.4, 0.8, "#4e6b3a", "Rubber")
	end
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 12, "#2e7d32", 3)
	end
end

FIT.post = function(kit)
	local W, D = kit.W, kit.D
	-- The counter across the back with two service windows, a scale and parcels on it.
	local cl = math.min(W - 6, 16)
	counter(kit, 0, D - 8, cl, "#e8dccb", "#c62828")
	kit:box("CounterScreen", 0, 3.7, D - 8, 0.2, 3.4, 2.6, "#cfd8dc", "Glass").t = 0.5
	kit:box("Scale", -cl / 2 + 2, 3.7, D - 8.2, 1.4, 0.6, 1.2, "#b0b6bc", "Metal")
	kit:box("ScalePan", -cl / 2 + 2, 4.3, D - 8.2, 1.6, 0.1, 1.6, "#dfe6ea", "Metal")
	for k = 0, 2 do
		local p = kit:box("Parcel", cl / 2 - 3 + (k % 2) * 0.4, 3.7 + k * 0.9, D - 7.6, 1.6 - k * 0.2, 0.9, 1.3, "#c8a870", "Cardboard")
		p.ry = k * 0.2
	end
	-- Rows of brass letterboxes down the left wall.
	local cols = math.floor((D - 14) / 1.5)
	for row = 0, 4 do
		for k = 0, cols - 1 do
			kit:box("LetterBox", -W / 2 + 0.55, 2 + row * 1.5, 6 + k * 1.5, 0.3, 1.3, 1.3, "#c9a227", "Metal")
			kit:box("BoxDial", -W / 2 + 0.72, 2.2 + row * 1.5, 6 + k * 1.5, 0.08, 0.35, 0.35, "#5d4037", "Metal")
		end
	end
	board(kit, 0, 10.6, math.min(W - 8, 12), 2.2, "#c62828", "STAMPS   PARCELS   POSTCARDS")
end

MORE.post = function(kit)
	local W, D = kit.W, kit.D
	-- A red post box inside the door, mail sacks, a writing desk with a lamp, a clock board, lamps.
	kit:box("PostBox", W / 2 - 2.5, 0.08, 6, 2, 4.2, 2, "#c62828", "Metal", true)
	kit:pole("PostBoxTop", W / 2 - 2.5, 4.28, 6, 0.4, 2.2, "#c62828", "Metal")
	kit:box("PostSlot", W / 2 - 2.5, 3.2, 4.95, 1.2, 0.25, 0.1, "#212121", "Metal")
	for k = 0, 2 do
		kit:ball("MailSack", W / 2 - 2.6 - k * 1.6, 1, D - 3, 2, "#d7c8a8", "Fabric")
	end
	kit:box("WritingDesk", W / 2 - 2.5, 0, 15, 3, 3.4, 6, "#8d6e63", "Wood", true)
	for k = 0, 2 do
		kit:box("Form", W / 2 - 2.5, 3.4, 13 + k * 2, 1, 0.05, 1.4, "#fafafa", "SmoothPlastic")
	end
	kit:pole("DeskLamp", W / 2 - 3, 3.4, 18, 1.4, 0.2, "#2e7d32", "Metal")
	kit:pole("DeskShade", W / 2 - 3, 4.8, 18, 0.5, 0.9, "#2e7d32", "Metal")
	plant(kit, -W / 2 + 3.5, 4.5, 1)
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 12, "#c62828", 3)
	end
end

-- ---- Cactus Junction's own (shared/DesertTown: placed there, never picked at random) -----------

local CANDY = { "#e53935", "#fdd835", "#1e88e5", "#43a047", "#fb8c00", "#8e24aa", "#00acc1", "#f4f1ea" }
-- (Goods' labels and logos: bold contrasting colours, never a blank white card, Studio 2026-12-26.)
local LABEL = { "#212121", "#fdd835", "#c62828", "#0d47a1", "#fafafa", "#1b5e20" }
local LOGO = { "#ff7043", "#fff176", "#4fc3f7", "#e040fb", "#ffffff", "#aed581" }

-- Last Chance Gas's mini mart: a terracotta-and-cream tiled floor, red-banded walls, lit drinks
-- coolers across the back under a COLD DRINKS sign, two snack gondolas with end displays and
-- signs hung over the aisles, an ice cream freezer between them, the counter by the door (a
-- candy rack in front of it, the till, a hot dog roller, a slushie machine), a coffee bar, and a
-- souvenir corner: Cactus Junction shirts, a cowboy hat, cactus plushies, a postcard spinner.
local GAS_RED, GAS_CREAM = "#c8372d", "#fff3c4"
local function gasSign(kit: Kit, n: string, a: number, y0: number, b: number, w: number, h: number, c: string, text: string, tc: string): Piece
	local p = kit:box(n, a, y0, b, w, h, 0.25, c, "SmoothPlastic")
	p.text, p.tc, p.font = text, tc, "LuckiestGuy"
	return p
end
-- A sign hung from the ceiling on two cords, words on both faces.
local function hungSign(kit: Kit, a: number, y0: number, b: number, w: number, h: number, c: string, text: string, tc: string)
	gasSign(kit, "AisleSign", a, y0, b - 0.15, w, h, c, text, tc)
	gasSign(kit, "AisleSign", a, y0, b + 0.15, w, h, c, text, tc).ry = math.pi
	for _, e in { -1, 1 } do
		cord(kit, a + e * (w / 2 - 0.5), y0 + h, b)
	end
end

-- (snow: Peak Fuel's, up in Snowcrest Peaks: the same shop in blue slate and winter goods.)
local function martFit(kit: Kit, snow: boolean)
	local W, D = kit.W, kit.D
	-- The floor: cream with terracotta tiles in a chequer (bigger tiles in a wider shop, so the
	-- count stays in bounds).
	local T = math.max(3, W / 14)
	local na, nb = math.floor((W - 1) / T), math.floor((D - 2) / T)
	for i = 0, na - 1 do
		for j = 0, nb - 1 do
			if (i + j) % 2 == 0 then
				kit:box("FloorTile", -na * T / 2 + (i + 0.5) * T, 0.08, 1 + (j + 0.5) * T, T - 0.08, 0.03, T - 0.08, if snow then "#7f95a6" else "#c98f6a", "SmoothPlastic")
			end
		end
	end
	-- The walls: a cream tiled dado to waist height, a red band over it.
	kit:box("Dado", 0, 0.08, D - 0.45, W - 0.6, 3.6, 0.1, "#efe4cf", "SmoothPlastic")
	kit:box("DadoBand", 0, 3.68, D - 0.48, W - 0.6, 0.45, 0.12, GAS_RED, "SmoothPlastic")
	for _, s in { -1, 1 } do
		kit:box("Dado", s * (W / 2 - 0.38), 0.08, D / 2 + 0.5, 0.1, 3.6, D - 1.6, "#efe4cf", "SmoothPlastic")
		kit:box("DadoBand", s * (W / 2 - 0.39), 3.68, D / 2 + 0.5, 0.12, 0.45, D - 1.6, GAS_RED, "SmoothPlastic")
	end
	-- Coolers across the back wall: glass doors, a lit strip over each, bottles with caps and
	-- six-pack cartons on the shelves.
	local cw = math.min(W - 10, 25)
	local n = math.max(2, math.floor(cw / 5))
	for i = 0, n - 1 do
		local a = -cw / 2 + (i + 0.5) * cw / n
		local w = cw / n
		cabinet(kit, a, w, 8.4, 2.6, "#eceff1")
		coolerShelves(kit, a, w, 2.6, { 2.2, 4.2, 6.2 })
		for lvl, y in { 2.2, 4.2, 6.2 } do
			if (i + lvl) % 3 == 0 then
				-- (A row of six-packs.)
				for k = 0, 1 do
					local c = CANDY[(i + k * 3 + lvl) % #CANDY + 1]
					kit:box("SixPack", a - w / 4 + k * w / 2, y, D - 2.3, w / 2 - 0.6, 1.1, 1.2, c, "SmoothPlastic")
					kit:box("SixPackTop", a - w / 4 + k * w / 2, y + 1.1, D - 2.3, w / 2 - 0.8, 0.35, 0.9, "#d7c4a3", "Cardboard")
				end
			else
				for k = 0, 3 do
					local ba = a - w / 2 + 0.8 + k * (w - 1.6) / 3
					local c = CANDY[(i * 4 + k + lvl) % #CANDY + 1]
					kit:pole("Bottle", ba, y, D - 2.2, 1.15, 0.5, c, "Glass")
					kit:pole("BottleCap", ba, y + 1.15, D - 2.2, 0.22, 0.3, "#fafafa", "Metal")
					kit:pole("BottleLabel", ba, y + 0.3, D - 2.2, 0.42, 0.54, LABEL[(i + k + lvl) % #LABEL + 1], "SmoothPlastic")
				end
			end
		end
		kit:box("CoolerDoor", a, 0.5, D - 0.6 - 2.6 - 0.05, w - 0.3, 7.3, 0.1, "#d8eef3", "Glass").t = 0.65
		kit:box("CoolerHandle", a + w / 2 - 0.7, 3.4, D - 3.45, 0.15, 2.4, 0.2, "#9e9e9e", "Metal")
		kit:box("CoolerLight", a, 7.95, D - 3.32, w - 0.6, 0.2, 0.08, "#f4fbff", "Neon")
	end
	gasSign(kit, "CoolerSign", 0, 9.2, D - 0.75, math.min(cw, 16), 2, "#1565c0", "COLD DRINKS", "#ffffff")
	kit:box("CoolerSignRim", 0, 9.05, D - 0.6, math.min(cw, 16) + 0.5, 2.3, 0.1, "#ffffff", "SmoothPlastic")
	-- Two snack gondolas down the middle, each with an end display facing the door and a sign hung
	-- over its aisle.
	for gi, a in { -W / 4 - 1, W / 4 + 1 } do
		kit:box("Gondola", a, 0, 15, 1.2, 5.6, 12, "#f4f4f4", "Metal", true)
		kit:box("GondolaKick", a, 0.08, 15, 2.6, 0.5, 12.2, "#424242", "Metal")
		for _, s in { -1, 1 } do
			for lvl = 0, 2 do
				local y = 0.6 + lvl * 1.8
				kit:box("GondolaShelf", a + s * 1.1, y, 15, 1, 0.15, 12, "#d7dde2", "Metal")
				local face = a + s * 1.6
				for k = 0, 6 do
					local col = CANDY[(k + lvl * 3 + (if s > 0 then 2 else 0) + gi) % #CANDY + 1]
					local b = 9.8 + k * 1.75
					if lvl == 0 then
						for _, e in { -0.38, 0.38 } do
							kit:pole("SnackCan", a + s * 1.2, y + 0.15, b + e, 0.95, 0.62, col, "Metal")
						end
					elseif lvl == 1 then
						local p = kit:box("SnackBag", a + s * 1.15, y + 0.15, b, 0.6, 1.25, 1.3, col, "SmoothPlastic")
						p.ry = (k % 2) * 0.08
						kit:box("SnackCrimp", a + s * 1.15, y + 1.4, b, 0.25, 0.12, 1.3, col, "SmoothPlastic")
						kit:box("SnackLabel", face - s * 0.13, y + 0.45, b, 0.04, 0.55, 0.9, LABEL[(k + lvl + gi) % #LABEL + 1], "SmoothPlastic")
						kit:rod("SnackLogo", face - s * 0.1, y + 1.05, b, 0.04, 0.5, LOGO[(k + gi) % #LOGO + 1], "SmoothPlastic")
					else
						-- (Two slim boxes a slot, cereal-box shaped, each with its band and logo.)
						for e, dbb in { -0.31, 0.31 } do
							local c2 = if e == 1 then col else CANDY[(k + lvl * 3 + gi + 4) % #CANDY + 1]
							kit:box("SnackBox", a + s * 1.15, y + 0.15, b + dbb, 0.7, 1.45, 0.52, c2, "SmoothPlastic")
							kit:rod("SnackLogo", face - s * 0.07, y + 1.05, b + dbb, 0.04, 0.36, LOGO[(k + lvl + gi + e) % #LOGO + 1], "SmoothPlastic")
							kit:box("SnackLabel", face - s * 0.08, y + 0.5, b + dbb, 0.04, 0.2, 0.44, LABEL[(k + gi + e) % #LABEL + 1], "SmoothPlastic")
						end
						kit:box("SnackBand", face - s * 0.08, y + 0.3, b, 0.04, 0.2, 1.2, "#3e2723", "SmoothPlastic")
					end
				end
			end
		end
		kit:box("GondolaTop", a, 5.6, 15, 1.4, 0.4, 12.2, GAS_RED, "SmoothPlastic")
		-- The end display: three stepped shelves of boxes, a card on top.
		kit:box("EndCap", a, 0, 8.4, 2.6, 4.8, 0.8, "#f4f4f4", "Metal", true)
		for lvl = 0, 2 do
			kit:box("EndShelf", a, 0.6 + lvl * 1.5, 7.6, 2.6, 0.15, 0.9, "#d7dde2", "Metal")
			for k = 0, 2 do
				kit:box("EndBox", a - 0.85 + k * 0.85, 0.75 + lvl * 1.5, 7.6, 0.7, 1.1, 0.6, CANDY[(k + lvl * 2 + gi * 3) % #CANDY + 1], "SmoothPlastic")
				kit:box("EndBoxBand", a - 0.85 + k * 0.85, 0.95 + lvl * 1.5, 7.28, 0.72, 0.25, 0.04, LABEL[(k + lvl + gi) % #LABEL + 1], "SmoothPlastic")
			end
		end
		if W >= 34 then
			gasSign(kit, "EndCard", a, 4.8, 8.2, 2.6, 1.2, "#fdd835", if gi == 1 then "SALE" else "NEW", GAS_RED)
		end
		hungSign(kit, a, 10.6, 15, 6, 1.6, GAS_RED, if gi == 1 then "SNACKS" elseif snow then "WARM UP" else "ROAD TRIP", GAS_CREAM)
	end
	-- The ice cream freezer between the aisles: a white chest under a glass lid, tubs inside.
	kit:box("Freezer", 0, 0, 17, 6, 3, 3, "#f4f6f8", "Metal", true)
	kit:box("FreezerBand", 0, 1.2, 15.46, 6, 0.6, 0.06, "#29b6f6", "SmoothPlastic")
	kit:box("FreezerLid", 0, 3, 17, 5.6, 0.15, 2.6, "#d8eef3", "Glass").t = 0.5
	for k = 0, 5 do
		kit:pole("IceCreamTub", -2.2 + (k % 3) * 2.2, 2.2, 16.4 + math.floor(k / 3) * 1.2, 0.7, 0.95, CANDY[(k * 3) % #CANDY + 1], "SmoothPlastic")
	end
	-- (Solid, so nobody is stood where their head goes through it: Studio 2026-12-26.)
	gasSign(kit, "FreezerSign", 0, 3.4, 18.3, 4.6, 1.3, "#29b6f6", "ICE CREAM", "#ffffff").solid = true
	-- The counter by the door on the right, the till facing the room, a PAY HERE sign over it.
	counter(kit, W / 2 - 6, 6, 8, "#e9dcc4", GAS_RED)
	hungSign(kit, W / 2 - 6, 10.4, 8.6, 5, 1.4, "#fdd835", "PAY HERE", GAS_RED)
	-- A candy rack on the customer side: three stepped shelves of bars.
	kit:box("CandyRack", W / 2 - 6, 0, 4.45, 4, 2.6, 0.7, "#424242", "Metal", true)
	for lvl = 0, 2 do
		kit:box("CandyTier", W / 2 - 6, 1 + lvl * 0.65, 4.3 - lvl * 0.15, 4, 0.12, 0.5, "#616161", "Metal")
		for k = 0, 4 do
			kit:box("CandyBar", W / 2 - 7.6 + k * 0.8, 1.12 + lvl * 0.65, 4.3 - lvl * 0.15, 0.6, 0.25, 0.45, CANDY[(k + lvl * 2 + 1) % #CANDY + 1], "SmoothPlastic")
		end
	end
	-- A hot dog roller (steel rollers, small sausages, a glass guard) and a slushie machine.
	local ra = W / 2 - 8.6
	kit:box("Roller", ra, 3.7, 5.8, 2.2, 0.5, 1.6, "#b0b6bc", "Metal")
	for k = 0, 5 do
		kit:rod("RollerBar", ra, 4.25, 5.15 + k * 0.26, 2, 0.12, "#e0e3e6", "Metal")
		if k % 2 == 0 or k == 5 then
			kit:rod("HotDog", ra, 4.4, 5.15 + k * 0.26, 1, 0.2, "#b5553a", "SmoothPlastic")
		end
	end
	kit:box("SneezeGlass", ra, 4.2, 5.0, 2.2, 1, 0.06, "#d8eef3", "Glass").t = 0.6
	kit:box("SlushBase", W / 2 - 3.2, 3.7, 6.6, 2.6, 0.9, 1.6, "#424242", "Metal")
	for _, e in { -0.65, 0.65 } do
		kit:pole("SlushBowl", W / 2 - 3.2 + e, 4.6, 6.6, 1.6, 1.1, if e < 0 then "#e53935" else "#1e88e5", "Glass").t = 0.25
		kit:ball("SlushDome", W / 2 - 3.2 + e, 6.25, 6.6, 1.1, "#e3f2fd", "Glass").t = 0.4
		kit:box("SlushTap", W / 2 - 3.2 + e, 4.6, 5.75, 0.3, 0.5, 0.3, "#212121", "Metal")
	end
	-- The coffee bar on the left wall: a brewer, two carafes on warmers, a stack of cups and lids.
	kit:box("CoffeeBar", -W / 2 + 1.8, 0, 7, 2.6, 3.4, 6, "#5d4037", "Wood", true)
	kit:box("CoffeeTop", -W / 2 + 1.8, 3.4, 7, 2.8, 0.2, 6.2, "#e9dcc4", "Marble")
	kit:box("Brewer", -W / 2 + 1.2, 3.6, 6.4, 1.4, 3, 3.2, "#212121", "Metal")
	for k = 0, 1 do
		local cb = 5.6 + k * 1.6
		kit:box("Warmer", -W / 2 + 2.2, 3.6, cb, 1.1, 0.15, 1.1, "#424242", "Metal")
		kit:pole("Carafe", -W / 2 + 2.2, 3.75, cb, 1, 0.85, "#cfd8dc", "Glass").t = 0.35
		kit:pole("CoffeeIn", -W / 2 + 2.2, 3.75, cb, 0.55, 0.75, "#3e2723")
		kit:pole("CarafeLid", -W / 2 + 2.2, 4.75, cb, 0.2, 0.6, if k == 0 then "#212121" else "#e65100", "SmoothPlastic")
		kit:box("CarafeHandle", -W / 2 + 2.75, 4.0, cb, 0.15, 0.6, 0.15, "#212121", "SmoothPlastic")
	end
	kit:pole("Cups", -W / 2 + 1.8, 3.6, 9.2, 1.8, 0.7, "#fafafa", "SmoothPlastic")
	kit:pole("CupSleeve", -W / 2 + 1.8, 4.2, 9.2, 0.5, 0.75, GAS_RED, "SmoothPlastic")
	poster(kit, -1, 7, 7.4, 5, 2.2, "#3e2723", "HOT COFFEE")
end
FIT.gasshop = function(kit)
	martFit(kit, false)
end
FIT.snowmart = function(kit)
	martFit(kit, true)
end

local function martMore(kit: Kit, snow: boolean)
	local W, D = kit.W, kit.D
	-- The souvenir corner on the left wall: two Cactus Junction shirts on a rail, a cowboy hat on
	-- its stand, cactus plushies in a basket, a rack of road maps, a postcard spinner by the door.
	kit:box("ShirtRail", -W / 2 + 0.7, 7.6, 18.5, 0.15, 0.15, 6, "#8d8d86", "Metal")
	for k, c in { "#c8372d", "#26a69a" } do
		local sb = 16.6 + (k - 1) * 3.6
		kit:box("Shirt", -W / 2 + 0.75, 4.6, sb, 0.2, 3, 2.4, c, "Fabric")
		kit:box("ShirtSleeves", -W / 2 + 0.78, 6.7, sb, 0.15, 0.9, 3.6, c, "Fabric")
		kit:box("ShirtPrint", -W / 2 + 0.88, 5.6, sb, 0.04, 0.9, 1.3, "#fdd835", "SmoothPlastic")
	end
	gasSign(kit, "SouvenirSign", -W / 2 + 0.6, 8.6, 18.5, 6, 1.4, "#26a69a", "SOUVENIRS", "#ffffff").ry = -HALF_PI
	-- (Up in the snow: a bobble hat on the stand, little snowmen in the basket.)
	kit:pole("HatStand", -W / 2 + 2.4, 0.08, 22.6, 4.6, 0.3, "#5d4037", "Wood")
	kit:pole("HatStandFoot", -W / 2 + 2.4, 0.08, 22.6, 0.2, 1.6, "#5d4037", "Wood")
	if snow then
		kit:ball("Beanie", -W / 2 + 2.4, 5.15, 22.6, 1.5, "#c62828", "Fabric")
		kit:pole("BeanieCuff", -W / 2 + 2.4, 4.6, 22.6, 0.45, 1.6, "#f4f1ea", "Fabric")
		kit:ball("Bobble", -W / 2 + 2.4, 6.05, 22.6, 0.6, "#f4f1ea", "Fabric")
	else
		kit:pole("HatBrim", -W / 2 + 2.4, 4.7, 22.6, 0.12, 2.4, "#a1744f", "Fabric")
		kit:pole("HatCrown", -W / 2 + 2.4, 4.8, 22.6, 0.9, 1.3, "#a1744f", "Fabric")
		kit:pole("HatBand", -W / 2 + 2.4, 4.9, 22.6, 0.25, 1.35, "#3e2723", "Fabric")
	end
	kit:pole("PlushBasket", -W / 2 + 2.2, 0.08, 25.2, 1.6, 2.4, "#c8a26b", "Fabric")
	for k = 0, 2 do
		if snow then
			local pa, pb = -W / 2 + 1.7 + k * 0.5, 24.7 + (k % 2) * 0.9
			kit:ball("SnowmanPlush", pa, 1.95, pb, 0.85, "#f7f9fb", "Fabric")
			kit:ball("SnowmanPlushHead", pa, 2.6, pb, 0.6, "#f7f9fb", "Fabric")
			kit:pole("SnowmanPlushScarf", pa, 2.25, pb, 0.14, 0.62, if k % 2 == 0 then "#c62828" else "#1e88e5", "Fabric")
			kit:ball("SnowmanPlushNose", pa + 0.3, 2.6, pb, 0.14, "#ef7d1a", "SmoothPlastic")
			continue
		end
		kit:pole("CactusPlush", -W / 2 + 1.7 + k * 0.5, 1.6, 24.9 + (k % 2) * 0.6, 1.4 - k * 0.2, 0.7, "#43a047", "Fabric")
		kit:ball("PlushTop", -W / 2 + 1.7 + k * 0.5, 3 - k * 0.2, 24.9 + (k % 2) * 0.6, 0.7, "#43a047", "Fabric")
	end
	kit:box("MapRack", -W / 2 + 2, 0, 13, 1.4, 5, 2.6, "#8d6e63", "Wood", true)
	for k = 0, 3 do
		kit:box("RoadMap", -W / 2 + 2.75, 1 + k * 1.05, 13, 0.08, 0.9, 2, CANDY[(k * 2) % #CANDY + 1], "SmoothPlastic")
	end
	local sa, sb = -6.5, 3.2
	kit:pole("SpinnerPole", sa, 0.08, sb, 6, 0.25, "#8d8d86", "Metal")
	kit:pole("SpinnerFoot", sa, 0.08, sb, 0.2, 1.8, "#616161", "Metal")
	for lvl = 0, 3 do
		for k = 0, 3 do
			local ang = k * HALF_PI + lvl * 0.3
			local p = kit:box("Postcard", sa + math.sin(ang) * 0.55, 2 + lvl * 1.05, sb + math.cos(ang) * 0.55, 0.9, 0.7, 0.04, CANDY[(k + lvl * 3) % #CANDY + 1], "SmoothPlastic")
			p.ry = ang
		end
	end
	gasSign(kit, "SpinnerTop", sa, 6.2, sb, 2.2, 0.8, "#fdd835", "POSTCARDS", GAS_RED)
	-- A jerky jar on the counter, a mop bucket and a wet floor sign, a security mirror, a clock,
	-- a welcome mat at the door, a poster.
	kit:pole("JerkyJar", W / 2 - 4.4, 3.7, 5.6, 1.3, 1, "#cfe8ee", "Glass").t = 0.3
	kit:pole("Jerky", W / 2 - 4.4, 3.75, 5.6, 0.9, 0.8, "#6d3b22", "SmoothPlastic")
	kit:pole("MopBucket", -W / 2 + 2, 0.08, D - 6, 1.4, 1.6, "#fdd835", "SmoothPlastic")
	kit:rod("Mop", -W / 2 + 2.2, 3.4, D - 6, 4.6, 0.15, "#8d6e63", "Wood").rz = 1.3
	local wet = kit:box("WetFloor", -W / 2 + 7, 0.08, D - 6.2, 1.4, 2.4, 0.9, "#fdd835", "SmoothPlastic")
	wet.text, wet.tc, wet.font = "WET", "#212121", "LuckiestGuy"
	kit:ball("SecurityMirror", W / 2 - 1.2, 10.8, D - 1.2, 1.6, "#cfd8dc", "Glass")
	kit:box("DoorMat", 0, 0.08, 1.8, 5, 0.05, 2.4, "#3b3f45", "Fabric")
	poster(kit, 1, 22, 6.4, 5, 2.4, GAS_RED, if snow then "HOT COCOA" else "LAST CHANCE")
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 13, GAS_RED, 2)
	end
	-- A desert mural along the left wall's top: sky in bands down to a sunset, the sun, mesas and
	-- saguaros against it, a postcard greeting over it all.
	local L = -W / 2 + 0.41
	-- (Past the wall clock, so the clock never hangs over it.)
	local m0, m1 = D / 2 + 1.8, D - 3.4 -- (and short of the corner speaker)
	local ml = m1 - m0
	local function wallPiece(n: string, b: number, y0: number, w: number, h: number, c: string, m: string?, off: number?): Piece
		local p = kit:box(n, L + (off or 0), y0, b, 0.08, h, w, c, m or "SmoothPlastic")
		p.ry, p.w, p.d = -HALF_PI, w, 0.08
		p.u = L + (off or 0)
		return p
	end
	local SKY: { string } = if snow then { "#1f3f73", "#2f5b9a", "#4f86c0", "#86b4dc", "#c5dff0" } else { "#3b6fb6", "#6f8fcf", "#e98c6a", "#f6b25c", "#ffd98a" }
	for k, c in SKY do
		wallPiece("MuralSky", (m0 + m1) / 2, 14.9 - k * 0.9, ml, 0.9, c)
	end
	if snow then
		-- Mount Halvard and its neighbours in stepped slopes, white from halfway up, pines along the
		-- valley's snow.
		for k, pk in { { 0.2, 4.2, 2.0 }, { 0.52, 5.2, 2.7 }, { 0.84, 4.0, 1.8 } } do
			local mb = m0 + ml * pk[1]
			local w = math.min(pk[2], ml * 0.36)
			for i = 0, 5 do
				local t = i / 6
				wallPiece("MuralPeak", mb, 10.5 + pk[3] * t, w * (1 - t), pk[3] / 6 + 0.02, if i >= 3 then "#ffffff" elseif k == 2 then "#5f7a94" else "#7590aa", nil, 0.03 + k * 0.012)
			end
		end
		for k, f in { 0.06, 0.34, 0.4, 0.68, 0.94 } do
			local pb, ph = m0 + ml * f, 1.0 + (k % 2) * 0.35
			for i = 0, 2 do
				wallPiece("MuralPine", pb, 10.55 + ph * i / 3, 0.75 - i * 0.22, ph / 3 + 0.02, "#22543a", nil, 0.085)
			end
		end
		wallPiece("MuralGround", (m0 + m1) / 2, 10.25, ml, 0.4, "#f4f8fb", nil, 0.09)
	else
		-- The sun low in the sky between the mesas, its glow round it.
		wallPiece("MuralSunGlow", m0 + ml * 0.55, 11.0, 3.2, 2.2, "#ffd98a", nil, 0.025)
		wallPiece("MuralSun", m0 + ml * 0.55, 11.3, 2.2, 1.6, "#fff1b8", "Neon", 0.03)
		-- Three mesas, low and far off, each with a lit face, a shadowed face and its cap rock.
		for k, mesa in { { 0.2, 3.4, 1.3 }, { 0.36, 1.8, 0.8 }, { 0.84, 3.8, 1.5 } } do
			local mb = m0 + ml * mesa[1]
			wallPiece("MuralMesa", mb, 10.6, mesa[2], mesa[3], if k == 2 then "#b4573a" else "#a3482c", nil, 0.04)
			wallPiece("MuralMesaShade", mb + mesa[2] * 0.3, 10.6, mesa[2] * 0.4, mesa[3], "#7d3520", nil, 0.055)
			wallPiece("MuralMesaTop", mb, 10.6 + mesa[3], mesa[2] + 0.5, 0.25, "#6e2c1a", nil, 0.07)
		end
		-- Saguaros in front, each with its arms up.
		for k, f in { 0.08, 0.68, 0.97 } do
			local cb, ch = m0 + ml * f, 2.2 + (k % 2) * 0.5
			wallPiece("MuralCactus", cb, 10.3, 0.4, ch, "#2e5d34", nil, 0.085)
			wallPiece("MuralCactusArm", cb + 0.42, 11.0, 0.3, 0.3, "#2e5d34", nil, 0.085)
			wallPiece("MuralCactusArm", cb + 0.62, 11.0, 0.3, 0.8, "#2e5d34", nil, 0.085)
			wallPiece("MuralCactusArm", cb - 0.42, 11.4, 0.3, 0.3, "#2e5d34", nil, 0.085)
			wallPiece("MuralCactusArm", cb - 0.62, 11.4, 0.3, 0.7, "#2e5d34", nil, 0.085)
		end
		wallPiece("MuralGround", (m0 + m1) / 2, 10.25, ml, 0.35, "#c98f5a", nil, 0.02)
	end
	local hi = wallPiece("MuralGreeting", (m0 + m1) / 2, 13.3, ml - 1, 1.3, if snow then "#1f3f73" else "#3b6fb6", nil, 0.07)
	hi.text, hi.tc, hi.font = if snow then "SNOWCREST PEAKS" else "GREETINGS FROM CACTUS JUNCTION", "#fff3c4", "LuckiestGuy"
	-- Old tin signs down the right wall, each in a rim.
	local R = W / 2 - 0.41
	local tins: { { string } } = if snow
		then { { "HOT SOUP", "#c62828", "#fff3c4" }, { "SNOW CHAINS", "#1b5e20", "#fdd835" }, { "FRESH JERKY", "#4e342e", "#ffcc80" }, { "DE-ICER", "#1565c0", "#ffffff" } }
		else { { "COLD POP", "#c62828", "#fff3c4" }, { "MOTOR OIL", "#1b5e20", "#fdd835" }, { "FRESH JERKY", "#4e342e", "#ffcc80" }, { "ICE", "#1565c0", "#ffffff" } }
	for k, t in tins do
		local b = 10 + (k - 1) * 4.6
		do
			local rim = kit:box("TinRim", R, 9.4, b, 0.08, 2.2, 3.6, "#9e9e9e", "Metal")
			rim.ry, rim.w, rim.d, rim.u = HALF_PI, 3.6, 0.08, R
			local sign = kit:box("TinSign", R - 0.12, 9.55, b, 0.06, 1.9, 3.3, t[2], "Metal")
			sign.ry, sign.w, sign.d, sign.u = HALF_PI, 3.3, 0.06, R - 0.12
			sign.text, sign.tc, sign.font = t[1], t[3], "LuckiestGuy"
		end
	end
	-- The freezer dressed: a chrome rim round its top, the glass lid's frame, a cone on its face.
	kit:box("FreezerRim", 0, 2.9, 15.48, 6.1, 0.15, 0.1, "#cfd8dc", "Metal")
	kit:box("FreezerRim", 0, 2.9, 18.52, 6.1, 0.15, 0.1, "#cfd8dc", "Metal")
	kit:box("FreezerLidFrame", 0, 3.15, 17, 0.15, 0.1, 2.7, "#b0bec5", "Metal")
	kit:box("FreezerKick", 0, 0.08, 15.47, 6, 0.35, 0.06, "#455a64", "SmoothPlastic")
	-- (A cone of waffle tiers narrowing down, a scoop on it with a drip, standing off the face.)
	for _, cone in { { -2.1, "#f48fb1" }, { 2.1, "#a5d6a7" } } do
		local ca = cone[1]
		for t = 0, 2 do
			kit:box("ConeDecal", ca, 0.7 + t * 0.32, 15.43, 0.24 + t * 0.2, 0.32, 0.05, if t % 2 == 0 then "#d9a066" else "#c68a4e", "SmoothPlastic")
		end
		local scoop = kit:ball("ConeScoop", ca, 1.95, 15.38, 0.85, cone[2], "SmoothPlastic")
		scoop.d = 0.18
		local drip = kit:ball("ConeDrip", ca + 0.2, 1.62, 15.37, 0.22, cone[2], "SmoothPlastic")
		drip.h, drip.d = 0.34, 0.12
	end
	-- Price strips along the gondolas' shelf edges.
	for _, a in { -W / 4 - 1, W / 4 + 1 } do
		for _, s2 in { -1, 1 } do
			for lvl = 0, 2 do
				kit:box("ShelfStrip", a + s2 * 1.63, 0.5 + lvl * 1.8, 15, 0.05, 0.3, 12, if lvl == 1 then "#fdd835" else GAS_RED, "SmoothPlastic")
			end
		end
	end
	-- Water jugs by the door in a wire rack (the desert's best seller), where there's room clear of
	-- the postcard spinner.
	if W < 30 then
		return
	end
	-- (Its wire frame: corner posts, a rail round each shelf, slats under the jugs.)
	for _, ca in { -W / 2 + 1.85, -W / 2 + 4.95 } do
		for _, cb in { 1.25, 3.15 } do
			kit:pole("JugRackPost", ca, 0.08, cb, 3.9, 0.1, "#9e9e9e", "Metal")
		end
	end
	for _, ry in { 0.2, 1.9, 3.85 } do
		kit:box("JugRackRail", -W / 2 + 3.4, ry, 1.25, 3.2, 0.08, 0.08, "#b0bec5", "Metal")
		kit:box("JugRackRail", -W / 2 + 3.4, ry, 3.15, 3.2, 0.08, 0.08, "#b0bec5", "Metal")
	end
	for _, sy in { 0.2, 1.9 } do
		for k = 0, 6 do
			kit:box("JugRackSlat", -W / 2 + 1.9 + k * 0.5, sy, 2.2, 0.06, 0.06, 1.9, "#9e9e9e", "Metal")
		end
	end
	-- Six jugs on the bottom shelf, three on the top.
	for k = 0, 8 do
		local top = k >= 6
		local ja = -W / 2 + 2.4 + (k % 3) * 1
		local jb = if top then 2.2 else 1.75 + math.floor(k / 3) * 0.9
		local jy = if top then 1.96 else 0.26
		kit:pole("WaterJug", ja, jy, jb, 1.3, 0.8, "#90caf9", "Glass").t = 0.25
		kit:pole("JugCap", ja, jy + 1.3, jb, 0.22, 0.32, "#1565c0", "SmoothPlastic")
		kit:pole("JugLabel", ja, jy + 0.45, jb, 0.35, 0.82, "#e3f2fd", "SmoothPlastic")
	end
	-- (Its sign on top of the rack, lettered both ways: toward the door and into the shop.)
	gasSign(kit, "JugSign", -W / 2 + 3.4, 3.95, 2.05, 3.2, 1.1, "#1565c0", "WATER", "#ffffff")
	gasSign(kit, "JugSign", -W / 2 + 3.4, 3.95, 2.35, 3.2, 1.1, "#1565c0", "WATER", "#ffffff").ry = math.pi
end
MORE.gasshop = function(kit)
	martMore(kit, false)
end
MORE.snowmart = function(kit)
	martMore(kit, true)
end

local DINER = { red = "#c62828", cream = "#fff3e0", chrome = "#cfd8dc", teal = "#26a69a" }

-- The Rusty Spur: a chrome-edged counter with spinning stools, booths down the window side, the
-- kitchen's pass window behind, a pie case, a jukebox, chequered floor squares.
FIT.diner = function(kit)
	local W, D = kit.W, kit.D
	-- Chequered tiles over the floor's middle.
	for i = -4, 3 do
		for j = 0, 5 do
			if (i + j) % 2 == 0 then
				kit:box("FloorTile", i * 2.4 + 1.2, 0.08, 9 + j * 2.4, 2.4, 0.04, 2.4, "#212121", "SmoothPlastic")
			end
		end
	end
	-- The counter along the back, chrome-edged, stools in front of it.
	local cl = math.min(W - 10, 26)
	kit:box("Counter", 0, 0, D - 8, cl, 3.4, 2.4, DINER.red, "SmoothPlastic", true)
	kit:box("CounterTop", 0, 3.4, D - 8, cl + 0.4, 0.3, 2.8, DINER.cream, "Marble")
	kit:box("CounterTrim", 0, 3.2, D - 9.42, cl + 0.4, 0.25, 0.1, DINER.chrome, "Metal")
	kit:box("CounterKick", 0, 0, D - 9.25, cl, 0.5, 0.1, DINER.chrome, "Metal")
	local stools = math.floor(cl / 3)
	for k = 0, stools - 1 do
		local a = -cl / 2 + 1.5 + k * (cl - 3) / math.max(1, stools - 1)
		kit:pole("StoolLeg", a, 0, D - 11, 2.4, 0.3, DINER.chrome, "Metal")
		kit:pole("StoolSeat", a, 2.4, D - 11, 0.4, 1.5, DINER.red, "Leather")
		kit:spot(a, D - 11, 0, 1, 2.8)
	end
	-- Plates and mugs on the counter.
	for k = 0, 2 do
		local a = -cl / 2 + 3 + k * 6
		kit:pole("Plate", a, 3.7, D - 8.4, 0.1, 1.4, "#fafafa", "SmoothPlastic")
		kit:pole("Mug", a + 1.1, 3.7, D - 8.4, 0.7, 0.5, "#fafafa", "SmoothPlastic")
	end
	-- The pie case at the counter's end: a glass dome over three pies on a stand.
	kit:pole("PieStand", cl / 2 - 2, 3.7, D - 8, 0.3, 2.4, DINER.chrome, "Metal")
	for k = 0, 2 do
		kit:pole("Pie", cl / 2 - 2.6 + k * 0.6, 4 + k * 0.1, D - 8 + (k - 1) * 0.5, 0.35, 1, if k == 1 then "#7b1f2a" else "#d9a066", "SmoothPlastic")
	end
	kit:ball("PieDome", cl / 2 - 2, 4.1, D - 8, 2.2, "#e3f2fd", "Glass").t = 0.6
	-- The kitchen pass in the back wall: a steel shelf, an order wheel, a bell.
	kit:box("PassWall", 0, 4.6, D - 0.6, 10, 3, 0.4, "#c3c9ce", "DiamondPlate")
	for _, e in { -1, 1 } do
		kit:box("PassFrame", e * 5.1, 4.4, D - 0.75, 0.3, 3.4, 0.5, DINER.red, "SmoothPlastic")
		-- Heat lamps over the pass, glowing orange.
		kit:pole("HeatLampCord", e * 2.6, 7.6, D - 1.3, 2.2, 0.1, "#212121", "Rubber")
		kit:pole("HeatLamp", e * 2.6, 7.1, D - 1.3, 0.6, 1.2, "#b0b6bc", "Metal")
		kit:pole("HeatGlow", e * 2.6, 7.0, D - 1.3, 0.1, 0.9, "#ff8a3d", "Neon")
		-- An order up on the shelf: a burger and fries on a plate.
		kit:pole("PassPlate", e * 2.6, 4.65, D - 1.2, 0.08, 1.3, "#fafafa", "SmoothPlastic")
		kit:pole("BurgerBun", e * 2.6 - 0.2, 4.73, D - 1.2, 0.2, 0.7, "#d9a066", "SmoothPlastic")
		kit:pole("BurgerPatty", e * 2.6 - 0.2, 4.93, D - 1.2, 0.14, 0.72, "#5d3a1a", "SmoothPlastic")
		kit:ball("BurgerTop", e * 2.6 - 0.2, 5.12, D - 1.2, 0.68, "#e0a85a", "SmoothPlastic")
		kit:box("Fries", e * 2.6 + 0.35, 4.73, D - 1.2, 0.4, 0.45, 0.3, "#ffca28", "SmoothPlastic")
	end
	kit:box("PassShelf", 0, 4.45, D - 1.2, 10, 0.2, 1.2, DINER.chrome, "Metal")
	kit:box("PassDark", 0, 4.8, D - 0.38, 9.6, 2.6, 0.06, "#263238", "SmoothPlastic")
	kit:rod("OrderWheel", -3, 7.3, D - 1.2, 3, 0.2, DINER.chrome, "Metal")
	for k = 0, 3 do
		kit:box("OrderSlip", -4.2 + k * 0.8, 6.6, D - 1.25, 0.6, 1, 0.04, "#fff8e1", "SmoothPlastic")
	end
	kit:ball("Bell", 3, 4.95, D - 1.4, 0.6, "#c9a227", "Metal")
	board(kit, 0, 9.6, math.min(W - 8, 20), 2.2, DINER.red, "PIE  COFFEE  CHILI")
	-- Booths down both sides by the glass.
	for _, side in { -1, 1 } do
		for k = 0, 1 do
			local b = 6 + k * 7
			local a = side * (W / 2 - 3.4)
			kit:box("BoothTable", a, 2.5, b, 3.8, 0.25, 3, DINER.cream, "SmoothPlastic", true)
			kit:pole("BoothLeg", a, 0, b, 2.5, 0.4, DINER.chrome, "Metal")
			kit:box("TableEdge", a, 2.45, b, 4, 0.12, 3.2, DINER.chrome, "Metal")
			for _, s in { -1, 1 } do
				kit:box("BoothSeat", a, 0, b + s * 2.6, 4.4, 1.8, 1.8, DINER.red, "Leather", true)
				kit:box("BoothBack", a, 1.8, b + s * 3.3, 4.4, 2.8, 0.5, DINER.red, "Leather")
				kit:box("BoothPiping", a, 4.55, b + s * 3.3, 4.5, 0.15, 0.6, DINER.cream, "Leather")
				-- (Tufted channels down its back, piping along the seat's front edge.)
				for t = -1, 1 do
					kit:box("BoothChannel", a + t * 1.45, 2.1, b + s * 3.03, 0.12, 2.3, 0.06, "#8e1b1b", "Leather")
				end
				kit:box("SeatPiping", a, 1.62, b + s * 1.68, 4.5, 0.14, 0.12, DINER.cream, "Leather")
				kit:box("SeatKick", a, 0.08, b + s * 1.68, 4.4, 0.4, 0.06, DINER.chrome, "Metal")
				kit:spot(a, b + s * 2.6, 0, -s, 1.9)
			end
			kit:box("Napkins", a - 0.8, 2.75, b, 0.6, 0.7, 0.4, DINER.chrome, "Metal")
			kit:pole("Ketchup", a + 0.8, 2.75, b, 0.9, 0.35, "#c62828", "SmoothPlastic")
		end
	end
end

MORE.diner = function(kit)
	local W, D = kit.W, kit.D
	-- A jukebox in the corner, glowing; a neon clock; a coat stand; pendant lamps over the counter.
	local ja = -W / 2 + 2.4
	kit:box("Jukebox", ja, 0, D - 3, 3, 5, 2, "#8d1e1e", "Wood", true)
	kit:ball("JukeTop", ja, 5, D - 3, 3, "#ffb74d", "Neon").h = 1.6
	kit:box("JukeGlass", ja, 2.6, D - 4.02, 2.2, 1.6, 0.06, "#ffe0b2", "Neon")
	for k = 0, 2 do
		kit:box("JukeStripe", ja - 1 + k, 0.4, D - 4.02, 0.2, 2, 0.06, CANDY[k + 1], "Neon")
	end
	kit:rod("NeonClock", W / 2 - 6, 12, D - 0.7, 0.2, 2.4, "#fafafa", "SmoothPlastic").ry = HALF_PI
	kit:rod("ClockRing", W / 2 - 6, 12, D - 0.62, 0.1, 2.8, "#ff4081", "Neon").ry = HALF_PI
	-- (Its face: twelve ticks and two hands, not a blank disc.)
	for t = 0, 11 do
		local ang = t * math.pi / 6
		local tick = kit:box("ClockTick", W / 2 - 6 + math.sin(ang) * 0.95, 12 + math.cos(ang) * 0.95 - (if t % 3 == 0 then 0.18 else 0.1), D - 0.82, 0.12, if t % 3 == 0 then 0.36 else 0.2, 0.04, "#212121", "SmoothPlastic")
		tick.rz = -ang
	end
	local hour = kit:box("ClockHand", W / 2 - 6 + 0.2, 12 - 0.05, D - 0.84, 0.14, 0.6, 0.04, "#212121", "SmoothPlastic")
	hour.rz = -2.1
	local minute = kit:box("ClockHand", W / 2 - 6, 12 - 0.02, D - 0.85, 0.1, 0.9, 0.04, "#212121", "SmoothPlastic")
	minute.u, minute.y, minute.rz = W / 2 - 6 - 0.05, 12 + 0.45, 0.2
	kit:pole("CoatStand", W / 2 - 2, 0, D - 3, 6, 0.3, "#3e2723", "Wood")
	kit:ball("Hat", W / 2 - 2, 6.1, D - 3, 1.2, "#6d4c41", "Fabric")
	for k = 0, 2 do
		pendant(kit, -8 + k * 8, D - 8, DINER.red, 3.5)
	end
	-- The walls: a cream dado with a chrome rail and a red band, road-trip licence plates down the
	-- left wall, framed records on the right one, the pie of the day on a chalkboard.
	kit:box("Dado", 0, 0.08, D - 0.45, W - 0.6, 3.4, 0.1, DINER.cream, "SmoothPlastic")
	kit:box("DadoRail", 0, 3.48, D - 0.5, W - 0.6, 0.25, 0.14, DINER.chrome, "Metal")
	kit:box("DadoBand", 0, 3.73, D - 0.46, W - 0.6, 0.7, 0.1, DINER.red, "SmoothPlastic")
	for _, s in { -1, 1 } do
		kit:box("Dado", s * (W / 2 - 0.38), 0.08, D / 2 + 0.5, 0.1, 3.4, D - 1.6, DINER.cream, "SmoothPlastic")
		kit:box("DadoRail", s * (W / 2 - 0.4), 3.48, D / 2 + 0.5, 0.14, 0.25, D - 1.6, DINER.chrome, "Metal")
		kit:box("DadoBand", s * (W / 2 - 0.37), 3.73, D / 2 + 0.5, 0.1, 0.7, D - 1.6, DINER.red, "SmoothPlastic")
	end
	local PLATES = { { "GO WEST", "#fff3e0", "#1565c0" }, { "DUSTY", "#ffe082", "#4e342e" }, { "MESA", "#e3f2fd", "#c62828" }, { "HOT ROD", "#fafafa", "#2e7d32" }, { "CACTUS", "#c8e6c9", "#1b5e20" }, { "SUNDOWN", "#ffccbc", "#bf360c" } }
	for k, pl in PLATES do
		local p = kit:box("LicencePlate", -W / 2 + 0.42, 6.2 + ((k - 1) % 2) * 1.8, 7 + math.floor((k - 1) / 2) * 4 + ((k - 1) % 2) * 1.2, 0.1, 1.3, 2.6, pl[2], "Metal")
		p.ry, p.w, p.d = -HALF_PI, 2.6, 0.1
		p.u = -W / 2 + 0.42
		p.text, p.tc, p.font = pl[1], pl[3], "LuckiestGuy"
	end
	for k = 0, 2 do
		local b = 8 + k * 5
		kit:box("RecordFrame", W / 2 - 0.42, 6.4, b, 0.1, 2.6, 2.6, "#212121", "Wood")
		local disc = kit:rod("Record", W / 2 - 0.55, 7.7, b, 0.08, 2.1, "#111111", "SmoothPlastic")
		disc.ry = 0
		kit:rod("RecordLabel", W / 2 - 0.6, 7.7, b, 0.06, 0.8, CANDY[k * 2 + 1], "SmoothPlastic")
	end
	-- The Western touches: longhorns mounted over the menu board, a wagon wheel up on each side
	-- wall, cowboy hats on pegs by the door, a lasso coiled on a hook.
	-- (Up on a plaque between the pendant lamps, clear of their shades.)
	local sa = 4
	local up = 0.6
	kit:box("HornMount", sa, 11.9 + up, D - 0.55, 2.2, 2.2, 0.25, "#6d4c41", "Wood")
	kit:box("HornMountEdge", sa, 11.75 + up, D - 0.5, 2.5, 2.5, 0.12, "#4e342e", "Wood")
	-- A steer skull: its broad brow, the long face narrowing to the muzzle, dark eye sockets and
	-- nostrils, a crack down the forehead.
	local BONE, DARK = "#efe6d2", "#3e2f24"
	local sb = D - 0.85
	kit:box("SkullBrow", sa, 13.0 + up, sb, 1.5, 0.75, 0.5, BONE, "SmoothPlastic")
	kit:box("SkullPoll", sa, 13.7 + up, sb + 0.05, 1.0, 0.25, 0.4, "#e9dfc7", "SmoothPlastic")
	kit:box("SkullFace", sa, 12.25 + up, sb, 0.95, 0.8, 0.45, BONE, "SmoothPlastic")
	kit:box("SkullMuzzle", sa, 11.7 + up, sb - 0.02, 0.75, 0.6, 0.45, "#e6dcc4", "SmoothPlastic")
	kit:box("SkullCrack", sa + 0.1, 12.9 + up, sb - 0.26, 0.05, 0.6, 0.04, "#b9ab8c", "SmoothPlastic")
	for _, e in { -1, 1 } do
		local eye = kit:ball("SkullEye", sa + e * 0.42, 13.18 + up, sb - 0.22, 0.4, DARK, "SmoothPlastic")
		eye.d = 0.12
		local nose = kit:ball("SkullNostril", sa + e * 0.17, 11.85 + up, sb - 0.24, 0.18, DARK, "SmoothPlastic")
		nose.h, nose.d = 0.26, 0.08
		kit:box("SkullCheek", sa + e * 0.52, 12.4 + up, sb + 0.02, 0.2, 0.55, 0.38, "#e2d7bd", "SmoothPlastic")
		-- Each horn sweeping out level, then curving up to a dark tip.
		local pts = { { 0.7, 13.55 }, { 1.7, 13.6 }, { 2.4, 13.9 }, { 2.8, 14.45 } }
		for i = 1, #pts - 1 do
			local p0, p1 = pts[i], pts[i + 1]
			local dx, dy = p1[1] - p0[1], p1[2] - p0[2]
			local len = math.sqrt(dx * dx + dy * dy)
			local horn = kit:rod(if i == #pts - 1 then "HornTip" else "Horn", sa + e * (p0[1] + p1[1]) / 2, (p0[2] + p1[2]) / 2 + up, sb - 0.05, len + 0.1, 0.34 - i * 0.07, if i == #pts - 1 then "#5d4a3a" else "#e8dcc0", "SmoothPlastic")
			horn.rz = e * math.atan2(dy, dx)
		end
	end
	-- A wagon wheel up on each side wall: an open wooden rim with its iron tyre, a hub and eight
	-- spokes, the wall showing between them.
	for _, e in { -1, 1 } do
		local wa, wy, wb = e * (W / 2 - 0.55), 11.6, D / 2 + 4
		local N, R = 14, 1.42
		for i = 0, N - 1 do
			local th = i / N * 2 * math.pi
			local seg = kit:box("WheelRim", wa, 0, wb + R * math.cos(th), 0.22, 0.3, 2 * math.pi * R / N * 1.08, "#6d4c41", "Wood")
			seg.y = wy + R * math.sin(th)
			seg.rx = math.pi / 2 - th
			local tyre = kit:box("WheelTyre", wa, 0, wb + (R + 0.2) * math.cos(th), 0.24, 0.1, 2 * math.pi * (R + 0.2) / N * 1.08, "#3a3a3a", "Metal")
			tyre.y = wy + (R + 0.2) * math.sin(th)
			tyre.rx = math.pi / 2 - th
		end
		for sp = 0, 3 do
			local spoke = kit:box("WheelSpoke", wa, 0, wb, 0.12, 2 * R, 0.16, "#8d6e63", "Wood")
			spoke.y = wy
			spoke.rx = sp * math.pi / 4
		end
		kit:rod("WheelHub", wa - e * 0.06, wy, wb, 0.36, 0.7, "#4e342e", "Wood")
		kit:rod("WheelHubCap", wa - e * 0.2, wy, wb, 0.1, 0.4, "#3a3a3a", "Metal")
	end
	-- Cowboy hats on a peg rail by the door: a curled brim, a pinched crown with its dent, a band.
	kit:box("HatRail", W / 2 - 0.5, 7.2, 3.4, 0.16, 0.45, 5.2, "#4e342e", "Wood")
	for k = 0, 2 do
		kit:box("HatPeg", W / 2 - 0.75, 7.35, 1.4 + k * 2, 0.4, 0.14, 0.14, "#2b1d14", "Wood")
	end
	for k = 0, 1 do
		local ha, hb, hy = W / 2 - 1.1, 1.4 + k * 2, 7.5
		local c = if k == 0 then "#8d5a34" else "#3e2723"
		kit:pole("CowboyHatBrim", ha, hy, hb, 0.08, 1.4, c, "Fabric")
		for _, e in { -1, 1 } do
			local curl = kit:box("CowboyHatCurl", ha, 0, hb + e * 0.78, 1.1, 0.08, 0.4, c, "Fabric")
			curl.y = hy + 0.16
			curl.rx = -e * 0.6
		end
		local crown = kit:ball("CowboyHatCrown", ha, hy + 0.42, hb, 0.8, c, "Fabric")
		crown.h, crown.d = 0.75, 0.9
		kit:pole("CowboyHatBand", ha, hy + 0.1, hb, 0.14, 0.84, if k == 0 then "#3e2723" else "#a1887f", "Fabric")
	end
	-- A lasso hung on a hook: three loops of rope coiled on the wall and its end hanging down.
	local la, ly, lb = -W / 2 + 0.55, 9.2, D - 3.2
	kit:box("LassoHook", la + 0.1, ly + 0.95, lb, 0.35, 0.12, 0.12, "#3a3a3a", "Metal")
	for ring = 0, 2 do
		local R, N = 0.85 - ring * 0.07, 12
		for i = 0, N - 1 do
			local th = i / N * 2 * math.pi
			local seg = kit:box("Lasso", la + ring * 0.07, 0, lb + R * math.cos(th) + ring * 0.05, 0.12, 0.12, 2 * math.pi * R / N * 1.15, "#c9a46a", "Fabric")
			seg.y = ly + R * math.sin(th) - ring * 0.05
			seg.rx = math.pi / 2 - th
		end
	end
	local tail = kit:box("LassoEnd", la + 0.05, ly - 1.6, lb + 0.5, 0.12, 1.1, 0.12, "#c9a46a", "Fabric")
	tail.rx = 0.15
	local chalk = kit:box("PieBoard", W / 2 - 0.45, 0.08 + 5.6, D - 7, 0.15, 2.6, 3.4, "#263238", "Slate")
	chalk.ry, chalk.w, chalk.d = HALF_PI, 3.4, 0.15
	chalk.u = W / 2 - 0.45
	chalk.text, chalk.tc, chalk.font = "PIE OF THE DAY", "#fff8e1", "LuckiestGuy"
end

local GOODS = { "#a1887f", "#8d6e63", "#c8a870", "#6d4c41", "#d7ccc8", "#795548" }

-- Prickly Pete's: a general store of plank shelves, sacks and barrels, rope and lanterns, a saddle
-- on a stand, pickaxes and a gold pan, the counter with candy jars and brass scales.
FIT.general = function(kit)
	local W, D = kit.W, kit.D
	-- Plank shelves down both side walls: jars, tins and folded blankets.
	shelves(kit, "left", 6, D - 4, 4, "#8d6e63", function(k2, a, y, b, i)
		if i % 3 == 0 then
			k2:box("Blanket", a, y, b, 1.4, 0.7, 1.1, CANDY[i % #CANDY + 1], "Fabric")
		else
			k2:pole("Tin", a, y, b, 0.9, 0.7, GOODS[i % #GOODS + 1], "Metal")
		end
	end, 1.3)
	shelves(kit, "right", 12, D - 4, 4, "#8d6e63", function(k2, a, y, b, i)
		k2:pole("Jar", a, y, b, 1.1, 0.8, "#d9ead3", "Glass").t = 0.3
		k2:ball("JarGoods", a, y + 0.45, b, 0.55, CANDY[(i + 2) % #CANDY + 1], "SmoothPlastic")
	end, 1.3)
	-- The counter across the back: candy jars and the brass scales on it.
	local cl = math.min(W - 10, 14)
	counter(kit, 0, D - 7, cl, "#c8a870", "#5b3a22")
	for k = 0, 2 do
		kit:pole("CandyJar", -cl / 2 + 1.6 + k * 1.3, 3.7, D - 7.3, 1.4, 1, "#e3f2fd", "Glass").t = 0.35
		kit:pole("Candy", -cl / 2 + 1.6 + k * 1.3, 3.75, D - 7.3, 0.9, 0.9, CANDY[k * 2 + 1], "SmoothPlastic")
	end
	kit:pole("ScalePost", 1.5, 3.7, D - 7.3, 1.6, 0.2, "#c9a227", "Metal")
	kit:rod("ScaleBeam", 1.5, 5.3, D - 7.3, 2.6, 0.12, "#c9a227", "Metal")
	for _, e in { -1.2, 1.2 } do
		kit:pole("ScalePan", 1.5 + e, 4.4, D - 7.3, 0.1, 1, "#c9a227", "Metal")
		kit:pole("ScaleChain", 1.5 + e, 4.45, D - 7.3, 0.88, 0.08, "#c9a227", "Metal")
	end
	-- Pickaxes, shovels and a gold pan hung on the back wall, a lantern each side.
	for k = 0, 2 do
		local a = -5.6 + k * 2.8
		local h = kit:rod("ToolHandle", a, 7.2, D - 0.8, 4.4, 0.25, "#8d6e63", "Wood")
		h.rz = HALF_PI
		if k == 1 then
			kit:box("ShovelBlade", a, 3.9, D - 0.8, 1.4, 1.6, 0.15, "#757575", "Metal")
		else
			kit:box("PickHead", a, 9.2, D - 0.8, 1.9, 0.4, 0.3, "#616161", "Metal")
		end
	end
	kit:rod("GoldPan", 4, 7.6, D - 0.75, 0.25, 2.4, "#6f6a62", "Metal").ry = HALF_PI
	kit:rod("GoldPanRim", 4, 7.6, D - 0.9, 0.08, 2.6, "#4e4a44", "Metal").ry = HALF_PI
	kit:rod("GoldPanRiffle", 4, 7.6, D - 0.92, 0.05, 1.5, "#857f76", "Metal").ry = HALF_PI
	for k = 0, 2 do
		kit:ball("PanNugget", 4 - 0.4 + k * 0.4, 7.35 + (k % 2) * 0.3, D - 0.98, 0.25, "#f2c94c", "Metal")
	end
	-- What's sold, painted on a board across the counter's front (up on the back wall it hid behind
	-- the shop's hanging name board from the door, Studio 2026-12-26).
	local cb = D - 7 - 1.2
	kit:box("CounterSignFrame", 0, 0.9, cb - 0.1, cl - 1.2, 1.8, 0.1, "#5b3a22", "Wood")
	local sign = kit:box("CounterSign", 0, 1.05, cb - 0.26, cl - 1.6, 1.5, 0.2, "#2f5d34", "Wood")
	sign.text, sign.tc, sign.font = "SUPPLIES   CANDY   TOOLS", "#fff3d6", "LuckiestGuy"
end

MORE.general = function(kit)
	local W, D = kit.W, kit.D
	-- Barrels and flour sacks in the middle, a saddle on a stand, coiled rope, hanging lanterns.
	for k = 0, 1 do
		kit:pole("Barrel", -3 + k * 3.2, 0.08, 12, 3.4, 2.4, "#7a5a3a", "WoodPlanks", true)
		kit:pole("BarrelHoop", -3 + k * 3.2, 0.7, 12, 0.25, 2.5, "#424242", "Metal")
		kit:pole("BarrelHoop", -3 + k * 3.2, 2.7, 12, 0.25, 2.5, "#424242", "Metal")
	end
	-- (A heap of apples on the first, not a flat red lid.)
	kit:pole("BarrelHead", -3, 3.48, 12, 0.12, 2.2, "#8a6a48", "WoodPlanks")
	for k = 0, 6 do
		local ang = k * 0.9
		local r = if k == 0 then 0 else 0.6
		kit:ball("Apple", -3 + math.cos(ang) * r, 3.85 + (if k == 0 then 0.35 else 0), 12 + math.sin(ang) * r, 0.62, if k % 3 == 1 then "#7cb342" else "#c62828", "SmoothPlastic")
	end
	for k = 0, 2 do
		local p = kit:box("FlourSack", 3 + (k % 2) * 1.2, 0.08 + math.floor(k / 2) * 1.2, 16, 1.6, 1.4, 1.1, "#efe6d2", "Fabric")
		p.ry = k * 0.2
	end
	kit:box("SaddleStand", -W / 2 + 4, 0, 7, 0.8, 3.4, 3, "#5d4037", "Wood", true)
	kit:box("Saddle", -W / 2 + 4, 3.4, 7, 1.8, 0.9, 2.6, "#8d4e2a", "Leather")
	kit:box("SaddleHorn", -W / 2 + 4, 4.3, 6.1, 0.4, 0.6, 0.4, "#6d3b22", "Leather")
	kit:pole("RopeCoil", W / 2 - 3, 0.08, 6, 0.6, 2, "#c9a46a", "Fabric")
	kit:pole("RopeCoil", W / 2 - 3, 0.68, 6, 0.5, 1.8, "#bf9a5e", "Fabric")
	for k = 0, 1 do
		cord(kit, -W / 6 + k * W / 3, 11.6, 9 + k * 8)
		kit:box("Lantern", -W / 6 + k * W / 3, 10.4, 9 + k * 8, 0.9, 1.2, 0.9, "#ffe3a3", "Neon")
		kit:box("LanternCap", -W / 6 + k * W / 3, 11.6, 9 + k * 8, 1.1, 0.3, 1.1, "#2b2b2b", "Metal")
	end
	plant(kit, -W / 2 + 2.2, D - 3, 1)
	-- Plank walls to waist height under a rail, a plank floor, a longhorn skull over the tools, a
	-- pot-bellied stove in the back corner with its pipe, a wanted poster.
	kit:box("PlankFloor", 0, 0.08, D / 2, W - 0.8, 0.04, D - 1.2, "#7a5a3a", "WoodPlanks")
	kit:box("Wainscot", 0, 0.08, D - 0.45, W - 0.6, 4, 0.1, "#8a6a48", "WoodPlanks")
	kit:box("WainscotRail", 0, 4.08, D - 0.5, W - 0.6, 0.3, 0.2, "#5b3a22", "Wood")
	for _, s in { -1, 1 } do
		kit:box("Wainscot", s * (W / 2 - 0.38), 0.08, D / 2 + 0.5, 0.1, 4, D - 1.6, "#8a6a48", "WoodPlanks")
		kit:box("WainscotRail", s * (W / 2 - 0.42), 4.08, D / 2 + 0.5, 0.2, 0.3, D - 1.6, "#5b3a22", "Wood")
	end
	kit:box("SkullMount", 0, 13.4, D - 0.6, 2.4, 1.6, 0.2, "#5b3a22", "Wood")
	kit:ball("Skull", 0, 14.1, D - 0.9, 1.2, "#efe6d2", "SmoothPlastic")
	for _, e in { -1, 1 } do
		local horn = kit:rod("Horn", e * 2.1, 14.3, D - 0.9, 3, 0.35, "#e8dcc0", "SmoothPlastic")
		horn.rz = e * 0.25
		kit:ball("HornTip", e * 3.55, 14.7, D - 0.9, 0.35, "#3e2723", "SmoothPlastic")
	end
	local sa, sb = W / 2 - 2.6, D - 2.2
	kit:pole("StoveFoot", sa, 0.08, sb, 0.5, 2.6, "#2b2b2b", "Metal")
	kit:pole("Stove", sa, 0.58, sb, 2.6, 2, "#333333", "Metal")
	kit:pole("StoveBelly", sa, 1.3, sb, 1.2, 2.4, "#2b2b2b", "Metal")
	-- Its fire door: an iron frame and grate bars with the coals glowing behind.
	kit:box("StoveFire", sa, 1.4, sb - 1.18, 0.8, 0.6, 0.06, "#e0662a", "Neon")
	kit:box("StoveDoorFrame", sa, 2.05, sb - 1.26, 1.1, 0.12, 0.08, "#1e1e1e", "Metal")
	kit:box("StoveDoorFrame", sa, 1.28, sb - 1.26, 1.1, 0.12, 0.08, "#1e1e1e", "Metal")
	for k = 0, 4 do
		kit:box("StoveGrate", sa - 0.48 + k * 0.24, 1.4, sb - 1.26, 0.07, 0.65, 0.06, "#1e1e1e", "Metal")
	end
	kit:box("StoveHandle", sa + 0.7, 1.6, sb - 1.3, 0.12, 0.3, 0.1, "#9e9e9e", "Metal")
	kit:pole("StoveTop", sa, 3.18, sb, 0.3, 1.6, "#2b2b2b", "Metal")
	kit:pole("StovePipe", sa, 3.48, sb, kit.H - 3.6, 0.6, "#3a3a3a", "Metal")
	poster(kit, 1, 9, 6.6, 3, 3.6, "#efe2c0", "WANTED")
end

-- ---- Alpenglow Village's shops (shared/SnowTown: placed there, never picked at random) ---------
-- Every one a chalet's ground floor: a plank floor, timber beams across the ceiling, a stone
-- feature somewhere, warm light, snow-country things.

-- One of the village's six old posters, framed on a side wall (side -1 / 1) with its middle at depth
-- b: a mountain, its year, its words and a painted note with its letter in it (the notes, oldest
-- first, are the song shared/Vale's piano wants).
local function valePoster(kit: Kit, side: number, b: number, shop: string, back: string, high: number?)
	local q: any = nil
	for _, p in Vale.POSTERS do
		if p.shop == shop then
			q = p
		end
	end
	local y0 = high or 5.5
	-- (off: along the wall, to the right as you look at it; up: its bottom, from the poster's; out:
	-- how far it stands from the wall.)
	local function lay(n: string, off: number, up: number, w: number, h: number, out: number, c: string, round: boolean?): Piece
		local a, d = side * (kit.W / 2 - 0.45 - out), b - side * off
		if round then
			return kit:rod(n, a, y0 + up + h / 2, d, 0.05, w, c)
		end
		-- (Its front turned to face into the room: words go on a piece's front.)
		local p = kit:box(n, a, y0 + up, d, w, h, 0.05, c)
		p.ry = side * HALF_PI
		return p
	end
	local INK, PAPER = "#2e2117", "#f0e4c8"
	lay("PosterFrame", 0, 0, 4.4, 5.8, 0, "#3b2718")
	lay("PosterPaper", 0, 0.2, 4, 5.4, 0.05, PAPER)
	lay("PosterSky", 0, 2.55, 3.6, 2.85, 0.1, back)
	lay("PosterSun", 0.95, 4.2, 0.85, 0.85, 0.13, "#ffd98a", true)
	-- (A peak and its snow, clear of the sky's edges.)
	local peak = lay("PosterPeak", -0.5, 2.9, 1.45, 1.45, 0.16, "#4a6076")
	peak.rz = math.pi / 4
	local cap = lay("PosterSnowcap", -0.5, 4.07, 0.5, 0.5, 0.2, "#ffffff")
	cap.rz = math.pi / 4
	lay("PosterSlope", 0, 2.55, 3.6, 0.95, 0.24, "#e8f0f5")
	local function words(n: string, off: number, up: number, w: number, h: number, text: string, c: string, tc: string)
		local p = lay(n, off, up, w, h, 0.28, c)
		p.text, p.tc, p.font, p.centre, p.pad = text, tc, "LuckiestGuy", true, 0.1
	end
	words("PosterWords", 0, 1.72, 3.6, 0.72, q.words, INK, PAPER)
	words("PosterYear", -0.75, 0.4, 2, 1.15, tostring(q.year), PAPER, INK)
	-- The note: its head with the letter in it, its stem and flag.
	lay("NoteHead", 0.95, 0.4, 1.05, 1.05, 0.12, "#a8322a", true)
	lay("NoteStem", 1.42, 0.92, 0.1, 0.76, 0.12, "#a8322a")
	local p = lay("NoteLetter", 0.95, 0.58, 0.68, 0.68, 0.3, "#a8322a")
	p.text, p.tc, p.font, p.centre, p.pad = q.note, "#ffffff", "LuckiestGuy", true, 0
end

local PINE_WOOD, DARK_BEAM = "#a0784f", "#5a3a22"
-- Beams across the ceiling and a plank floor, the chalets' own look.
local function chaletRoom(kit: Kit, floor: string)
	local W, D, H = kit.W, kit.D, kit.H
	kit:box("PlankFloor", 0, 0.08, D / 2, W - 0.8, 0.04, D - 1.2, floor, "WoodPlanks")
	local n = math.max(3, math.floor(D / 6))
	for k = 0, n - 1 do
		-- (Clear of the back wall's fittings and boards: the last a good way in from it.)
		kit:box("CeilingBeam", 0, H - 1.5, 3 + k * (D - 9) / (n - 1), W - 0.6, 1.2, 1, DARK_BEAM, "Wood")
	end
	for _, s in { -1, 1 } do
		kit:box("Wainscot", s * (W / 2 - 0.38), 0.08, D / 2 + 0.5, 0.1, 3.6, D - 1.6, PINE_WOOD, "WoodPlanks")
		kit:box("WainscotRail", s * (W / 2 - 0.42), 3.68, D / 2 + 0.5, 0.2, 0.3, D - 1.6, DARK_BEAM, "Wood")
	end
end
-- A stone fireplace against a side wall (side -1 / 1) at depth b, a fire glowing in it, logs by it.
local function fireplace(kit: Kit, side: number, b: number, wide: number)
	local W = kit.W
	local a = side * (W / 2 - 1.6)
	kit:box("Hearth", a - side * 0.6, 0.08, b, 3.6, 0.5, wide + 2, "#8a8c91", "Slate", true)
	kit:box("FireStone", a, 0.58, b - wide / 2 - 0.6, 2.4, 6.4, 1.2, "#9a9ca1", "Cobblestone", true)
	kit:box("FireStone", a, 0.58, b + wide / 2 + 0.6, 2.4, 6.4, 1.2, "#9a9ca1", "Cobblestone", true)
	kit:box("FireLintel", a, 6.98, b, 2.6, 1.2, wide + 2.6, "#6b4428", "Wood")
	kit:box("Chimneybreast", side * (W / 2 - 1.1), 8.18, b, 1.6, kit.H - 8.3, wide + 1.6, "#9a9ca1", "Cobblestone")
	kit:box("FireBack", side * (W / 2 - 0.5), 0.58, b, 0.3, 6.4, wide, "#2b2b2b", "Slate")
	for k = 0, 2 do
		local p = kit:rod("FireLog", a + side * 0.2, 1.1 + (k == 2 and 0.5 or 0), b - 0.8 + (k % 2) * 1.6 - (k == 2 and 0.8 or 0), 2, 0.6, "#5d4037", "Wood")
		p.ry = HALF_PI + (k - 1) * 0.3
	end
	-- The flames: tongues of orange round yellow hearts, leaning a little, licking up off the logs
	-- (not one glowing block, Studio 2026-12-26), the fire's light in the middle one.
	local tongues = math.max(3, math.floor((wide - 1.6) / 1.1))
	for k = 0, tongues - 1 do
		local tb = b - (wide - 2.4) / 2 + k * (wide - 2.4) / (tongues - 1)
		local tall = 1.1 + kit:r(3600 + k) * 0.9
		local lean = (kit:r(3620 + k) - 0.5) * 0.4
		local ta = a + side * (0.1 + kit:r(3610 + k) * 0.3)
		-- (Each tongue wide at its foot, narrowing in two steps to a tip, leaning a little.)
		local f = kit:box("Flame", ta, 1.1, tb, 0.7, tall, 0.7, if k % 2 == 0 then "#ff8a2a" else "#ff6f1a", "Neon")
		f.ry, f.rz, f.t = math.pi / 4, lean, 0.2
		local m = kit:box("FlameTip", ta, 1.1 + tall * 0.75, tb, 0.42, tall * 0.6, 0.42, "#ffa03a", "Neon")
		m.ry, m.rz, m.t = math.pi / 4, lean * 1.6, 0.25
		local heart = kit:box("FlameHeart", ta, 1.05, tb, 0.36, tall * 0.65, 0.36, "#ffd65a", "Neon")
		heart.ry = math.pi / 4
		if k == tongues // 2 then
			heart.light = { range = 18, brightness = 1.2, colour = "#ffb067" }
		end
	end
	kit:box("Embers", a + side * 0.1, 0.62, b, 1.4, 0.3, wide - 1, "#ff6a1a", "Neon")
	-- A stack of logs by it, a poker and a brush on a stand.
	for row = 0, 2 do
		for k = 0, 3 - row do
			kit:rod("SpareLog", a - side * 0.2, 0.9 + row * 0.75, b + wide / 2 + 2.2 + k * 0.78 + row * 0.39, 2.2, 0.75, if (k + row) % 2 == 0 then "#8d6e4f" else "#a0805e", "Wood").ry = 0
		end
	end
	kit:pole("ToolStand", a - side * 1.6, 0.08, b - wide / 2 - 1.6, 3.6, 0.2, "#22262b", "Metal")
	kit:box("Poker", a - side * 1.6, 1.2, b - wide / 2 - 1.3, 0.12, 2.6, 0.12, "#22262b", "Metal")
	-- Antler-free mantel things: a clock, two candles, a little carved marmot.
	kit:box("MantelClock", a - side * 0.4, 7.58, b, 1, 1.3, 1.6, "#6b4428", "Wood")
	kit:rod("ClockFace", a - side * 0.95, 8.25, b, 0.1, 1, "#f4f1ea").ry = 0
	for _, e in { -1, 1 } do
		kit:pole("Candle", a - side * 0.4, 7.58, b + e * (wide / 2 - 0.4), 0.9, 0.35, "#f4f1ea")
		kit:ball("Flame", a - side * 0.4, 8.62, b + e * (wide / 2 - 0.4), 0.22, "#ffcf70", "Neon")
	end
end
-- A pair of skis or a snowboard propped on a rack against a wall.
local SKI = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#ff7043", "#00acc1", "#212121", "#f4f1ea" }
local function skiRack(kit: Kit, side: number, b0: number, b1: number, seed: number)
	local W = kit.W
	local a = side * (W / 2 - 1.4)
	kit:box("RackRail", a, 1.2, (b0 + b1) / 2, 1, 0.4, b1 - b0, DARK_BEAM, "Wood")
	kit:box("RackRail", a + side * 0.3, 6.4, (b0 + b1) / 2, 0.6, 0.4, b1 - b0, DARK_BEAM, "Wood")
	for _, e in { b0, b1 } do
		kit:box("RackEnd", a, 0.08, e, 1.2, 7, 0.4, DARK_BEAM, "Wood", true)
	end
	local n = math.floor((b1 - b0) / 1.1)
	for k = 0, n - 1 do
		local b = b0 + 0.6 + k * (b1 - b0 - 1.2) / math.max(1, n - 1)
		local c = SKI[(seed + k * 3) % #SKI + 1]
		if (seed + k) % 4 == 0 then
			-- A snowboard: wide, round-ended, a binding on it.
			local p = kit:box("Snowboard", a + side * 0.2, 0.3, b, 0.25, 7.4, 1.4, c, "SmoothPlastic")
			p.rz = -side * 0.12
			kit:box("Binding", a - side * 0.1, 2.2, b, 0.5, 1.2, 1.2, "#212121", "SmoothPlastic")
			kit:box("Binding", a - side * 0.1, 4.8, b, 0.5, 1.2, 1.2, "#212121", "SmoothPlastic")
		else
			for _, e in { -0.22, 0.22 } do
				local p = kit:box("Ski", a + side * 0.2, 0.3, b + e, 0.18, 8.2, 0.35, c, "SmoothPlastic")
				p.rz = -side * 0.12
			end
			kit:box("SkiTip", a + side * 0.7, 8.4, b, 0.2, 0.5, 0.75, c, "SmoothPlastic")
		end
	end
end
-- Ski poles in a barrel.
local function poleBarrel(kit: Kit, a: number, b: number)
	kit:pole("PoleBarrel", a, 0.08, b, 3, 2.2, "#7a5a3a", "WoodPlanks", true)
	kit:pole("BarrelHoop", a, 0.6, b, 0.25, 2.3, "#424242", "Metal")
	kit:pole("BarrelHoop", a, 2.6, b, 0.25, 2.3, "#424242", "Metal")
	for k = 0, 7 do
		local t = k / 8 * math.pi * 2
		local p = kit:box("SkiPole", a + math.cos(t) * 0.55, 0.3, b + math.sin(t) * 0.55, 0.14, 6.4, 0.14, "#9e9e9e", "Metal")
		-- (Leaning out from the middle, each grip on its pole's top.)
		p.rz = -math.cos(t) * 0.12
		p.rx = math.sin(t) * 0.12
		kit:ball("PoleGrip", a + math.cos(t) * 0.95, 6.7, b + math.sin(t) * 0.95, 0.35, SKI[k % #SKI + 1], "SmoothPlastic")
	end
end

-- Fondue & Fireside: a warm cafe round a big stone fireplace, fondue pots bubbling on the tables,
-- a cocoa counter with mugs and a whipped-cream machine, a menu board, rugs, pine garland.
FIT.fondue = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#8a6240")
	fireplace(kit, -1, D * 0.55, 6)
	-- Two armchairs on a rug by the fire.
	kit:box("FireRug", -W / 2 + 7.5, 0.1, D * 0.55, 6, 0.05, 8, "#9c2f2f", "Fabric")
	for _, e in { -1, 1 } do
		local cb = D * 0.55 + e * 2.6
		kit:box("LoungeArmchair", -W / 2 + 8.6, 0.08, cb, 2.8, 1.8, 2.6, "#7a2e2e", "Fabric", true)
		kit:box("ArmBack", -W / 2 + 9.8, 0.08, cb, 0.6, 4.2, 2.6, "#7a2e2e", "Fabric")
		kit:box("ArmRest", -W / 2 + 8.6, 1.88, cb - 1.15, 2.8, 0.8, 0.4, "#6a2626", "Fabric")
		kit:box("ArmRest", -W / 2 + 8.6, 1.88, cb + 1.15, 2.8, 0.8, 0.4, "#6a2626", "Fabric")
		kit:spot(-W / 2 + 8.6, cb, -1, 0, 1.9)
	end
	-- The cocoa counter across the back.
	local cl = math.min(W - 16, 18)
	counter(kit, 6, D - 6.5, cl, "#5a3a22", "#7a4e2e")
	for k = 0, 5 do
		kit:pole("Mug", 6 - cl / 2 + 1.4 + k * 0.9, 3.7, D - 7.2, 0.8, 0.65, if k % 2 == 0 then "#f4f1ea" else "#c62828")
	end
	kit:box("CocoaMachine", 6 + 2.5, 3.7, D - 6.1, 2.4, 2.8, 1.6, "#9e9e9e", "Metal")
	kit:box("CocoaTap", 6 + 2.5, 4.4, D - 6.95, 0.4, 0.6, 0.3, "#5d4037", "Metal")
	kit:box("CreamBowl", 6 + 0.2, 3.7, D - 6.2, 1.4, 0.8, 1.4, "#fff8e7", "SmoothPlastic")
	kit:ball("Cream", 6 + 0.2, 4.6, D - 6.2, 1.2, "#fffdf6", "SmoothPlastic")
	board(kit, 6, 9.6, cl - 2, 3.6, "#24452f", "FONDUE  COCOA  STRUDEL")
	-- Cheese wheels and bread on shelves behind.
	shelves(kit, "back", 6 - cl / 2 + 1, 6 + cl / 2 - 1, 2, "#6b4428", function(k2, a, y, b, i)
		if i % 2 == 0 then
			k2:pole("CheeseWheel", a, y, b, 0.8, 1.3, "#f2c45a", "SmoothPlastic")
		else
			k2:box("Loaf", a, y, b, 1.2, 0.7, 0.8, "#c98a4b", "SmoothPlastic")
		end
	end, 1.5)
end

MORE.fondue = function(kit)
	valePoster(kit, 1, 9, "cafe", "#b9553f")
	local W, D = kit.W, kit.D
	-- Tables, each with a fondue pot on a little burner, bread cubes and long forks.
	local spots = { { 4, 9 }, { 13, 9 }, { 4, 17 }, { 13, 17 } }
	for i, s in spots do
		-- (Two tables in a narrow cafe, so the chairs have room.)
		if W < 34 and i % 2 == 0 then
			continue
		end
		local a, b = (s[1] - 2) * math.min(1, (W - 6) / 34), s[2]
		cafeTable(kit, a, b, "#8a5a33", "#6b4428", true, 3)
		kit:pole("Burner", a, 2.7, b, 0.4, 0.9, "#2b2b2b", "Metal")
		kit:ball("BurnerFlame", a, 3.15, b, 0.35, "#4fc3f7", "Neon")
		kit:pole("FonduePot", a, 3.2, b, 0.9, 1.3, if i % 2 == 0 then "#c62828" else "#e65100", "Metal")
		kit:pole("Cheese", a, 4.05, b, 0.1, 1.1, "#f2c45a")
		for k = 0, 2 do
			local t = k * 2.1 + i
			local f = kit:box("Fork", a + math.cos(t) * 0.55, 4.2, b + math.sin(t) * 0.55, 0.08, 1.6, 0.08, "#bdbdbd", "Metal")
			f.rz = math.cos(t) * 0.5
			f.rx = -math.sin(t) * 0.5
		end
		kit:box("BreadBoard", a + 1, 2.7, b + 0.6, 1, 0.12, 0.7, "#a0784f", "Wood")
		for k = 0, 2 do
			kit:box("BreadCube", a + 0.75 + (k % 2) * 0.45, 2.85, b + 0.45 + math.floor(k / 2) * 0.35, 0.3, 0.3, 0.3, "#d9a35f")
		end
	end
	-- Pine garland with lights along the beams, a wreath on the back wall, lanterns.
	-- (Hung along the middle three of chaletRoom's ceiling beams.)
	local beams = math.max(3, math.floor(D / 6))
	for k = 1, 3 do
		local b = 3 + k * (D - 9) / (beams - 1)
		-- (One long rope of pine along the beam's foot, tufts along it, a light on each.)
		kit:rod("Garland", 0, kit.H - 1.75, b, W - 6, 0.7, "#2f5e3c", "Grass")
		for i = 0, 11 do
			local ga = -W / 2 + 3.6 + i * (W - 7.2) / 11
			kit:ball("GarlandTuft", ga, kit.H - 1.8, b, 1, if i % 2 == 0 then "#2f5e3c" else "#3a6e46", "Grass")
			kit:ball("GarlandLight", ga, kit.H - 2.3, b, 0.3, if i % 2 == 0 then "#ffd54f" else "#ef5350", "Neon")
		end
	end
	-- (Clear of the menu board to its right.)
	kit:rod("Wreath", -7.5, 9.8, D - 0.6, 0.4, 3, "#2f5e3c", "Grass").ry = HALF_PI
	kit:rod("WreathMiddle", -7.5, 9.8, D - 0.79, 0.06, 1.4, "#e2cfae", "SmoothPlastic").ry = HALF_PI
	kit:box("WreathBow", -7.5, 8.3, D - 0.9, 0.9, 0.6, 0.2, "#c62828", "Fabric")
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3 + 4, 13, "#7a4e2e", 3.2)
	end
	plant(kit, W / 2 - 2.2, 4.5, 0.9)
	-- Skis crossed on the side wall, an old wooden sledge hung up.
	for _, e in { -1, 1 } do
		local s = kit:box("WallSki", W / 2 - 0.6, 7, D * 0.5, 0.15, 8, 0.4, "#8a5a33", "Wood")
		s.rx = e * 0.5
	end
	kit:box("OldSledge", W / 2 - 0.7, 10.6, D * 0.8, 0.3, 1.6, 5, "#8d6e4f", "WoodPlanks")
	kit:box("SledgeRunner", W / 2 - 0.55, 9.8, D * 0.8, 0.2, 0.3, 5.6, "#5d4037", "Wood")
end

-- Powder Hound: racks of skis and snowboards down both walls, a fitting bench with boots, a boot
-- wall of cubbies, helmets and goggles, the rental counter, a tuning bench with a board on it.
FIT.skirent = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#9a7550")
	skiRack(kit, -1, 5, D - 10, 3)
	skiRack(kit, 1, 5, D - 12, 7)
	-- The boot wall: cubbies across the back, a pair of boots in most.
	local bw = math.min(W - 14, 26)
	for row = 0, 3 do
		for k = 0, math.floor(bw / 2.2) - 1 do
			local a = -bw / 2 + 1.1 + k * 2.2
			local y = 0.6 + row * 2.4
			kit:box("Cubby", a, y, D - 1.6, 2.1, 0.2, 2, "#6b4428", "Wood")
			if (k + row) % 5 ~= 0 then
				local c = SKI[(k * 2 + row) % #SKI + 1]
				for _, e in { -0.45, 0.45 } do
					kit:box("SkiBoot", a + e, y + 0.2, D - 1.8, 0.75, 1.5, 1.4, c, "SmoothPlastic")
					kit:box("BootBuckle", a + e, y + 1, D - 2.55, 0.5, 0.15, 0.08, "#bdbdbd", "Metal")
				end
			end
		end
	end
	kit:box("CubbyTop", 0, 10.2, D - 1.6, bw, 0.3, 2.2, "#6b4428", "Wood")
	board(kit, 0, 11, math.min(W - 16, 22), 2.6, "#1f3b5a", "SKIS  BOARDS  BOOTS")
	-- The counter across the room, a size chart, a till.
	counter(kit, -4, D - 9, math.min(W - 18, 16), "#d7ccc8", "#1f3b5a")
	kit:box("SizeChart", -10, 3.7, D - 9.4, 2, 2.6, 0.15, "#f4f1ea")
end

MORE.skirent = function(kit)
	valePoster(kit, 1, 24, "rentals", "#3f8fb0", 7.4)
	local W, D = kit.W, kit.D
	-- A fitting bench with a pair of boots, a stool.
	kit:legged("FittingBench", -5, 0.08, 12, 7, 2, 2.2, "#a0784f", "WoodPlanks", true, DARK_BEAM, "Wood")
	kit:spot(-7, 12, 0, -1, 2.1)
	kit:box("SkiBoot", -2.8, 2.1, 12, 0.8, 1.5, 1.4, "#1e88e5", "SmoothPlastic")
	kit:box("SkiBoot", -1.8, 2.1, 12, 0.8, 1.5, 1.4, "#1e88e5", "SmoothPlastic")
	-- The tuning bench: a vice holding a snowboard, an iron, wax blocks.
	kit:legged("TuneBench", 6, 0.08, 15, 7, 3.2, 2.6, "#6b4428", "Wood", true, "#3a3f45", "Metal")
	kit:box("TuneBoard", 6, 4.3, 15, 6, 0.3, 1.5, "#ff7043", "SmoothPlastic")
	kit:box("Vice", 3.4, 3.4, 15, 0.8, 0.9, 1.6, "#424242", "Metal")
	kit:box("WaxIron", 7.4, 3.7, 14.6, 1, 0.5, 0.6, "#c62828", "Metal")
	for k = 0, 2 do
		kit:box("Wax", 4.8 + k * 0.7, 3.4, 16, 0.5, 0.3, 0.8, SKI[k + 2], "SmoothPlastic")
	end
	-- Helmets and goggles on a stand by the door.
	kit:box("HelmetStand", W / 2 - 6, 0.08, 8, 3, 5.4, 1.6, "#3a3f45", "Metal", true)
	for row = 0, 1 do
		for k = 0, 2 do
			local a = W / 2 - 7 + k * 1
			kit:ball("Helmet", a, 3.4 + row * 2, 7.6, 0.95, SKI[(k + row * 3) % #SKI + 1], "SmoothPlastic")
			kit:box("Goggle", a, 3.25 + row * 2, 7.1, 0.8, 0.35, 0.2, "#ffb300", "Glass")
		end
	end
	poleBarrel(kit, -W / 2 + 4, 4.5)
	poleBarrel(kit, W / 2 - 3.6, D - 7)
	aboard(kit, 4, 3.5, "#1f3b5a", "RENT HERE")
	-- A poster of a skier mid-air on the side wall.
	poster(kit, -1, D - 6, 7.2, 3.6, 4.6, "#1f3b5a", "POWDER DAY")
	for k = 0, 1 do
		pendant(kit, -W / 5 + k * W / 2.5, 10, "#1f3b5a", 3)
	end
end

-- The Ticket Hall: three ticket windows across the back under a big lift map, lockers down one wall,
-- benches, a queue rope, the opening hours, a rack for skis by the door.
FIT.tickets = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#8f6a46")
	-- The ticket counter: a timber front with three glazed windows.
	local cw = W - 10
	kit:box("TicketFront", 0, 0.08, D - 6, cw, 3.3, 1.4, "#7a4e2e", "WoodPlanks", true)
	kit:box("TicketTop", 0, 3.38, D - 6, cw + 0.4, 0.3, 1.8, "#5a3a22", "Wood")
	for k = 0, 2 do
		local a = -cw / 3 + k * cw / 3
		kit:box("TicketGlass", a, 3.68, D - 6.1, cw / 3 - 2, 5.1, 0.15, "#cfe8f7", "Glass").t = 0.55
		kit:box("TicketFrame", a, 8.78, D - 6.1, cw / 3 - 1.4, 0.4, 0.4, "#5a3a22", "Wood")
		kit:box("TicketSlot", a, 3.68, D - 6.5, 1.6, 0.25, 0.8, "#3a2617", "Wood")
		-- (Its number on a plate at the top of its glass, clear of the lift map over the windows.)
		local n = kit:box("WindowNum", a, 7.1, D - 6.25, 1.4, 1.3, 0.1, "#7a1f1f")
		n.text, n.tc, n.font = tostring(k + 1), "#fff4e0", "LuckiestGuy"
		-- (One clerk is the shop's staff; the other two windows have clerks of their own, always in.)
		kit:spot(a, D - 4, 0, -1, nil, if k == 0 then "staff" else "work")
		if k > 0 then
			kit.spots[#kit.spots].keep = true
		end
		monitor(kit, a + 1.6, 3.68, D - 4.6, -1, 0, 1.6, 1.1, "#7cc6f2")
	end
	for _, e in { -1, 1 } do
		kit:box("TicketPost", e * cw / 2, 3.68, D - 6.1, 0.5, 5.5, 0.5, "#5a3a22", "Wood")
	end
	-- The lift map: a painted board of the mountain over the windows, every line and tag inside its
	-- sky (Studio 2026-12-26: lines ran off its edges, tags off it and over each other).
	local mw = math.min(W - 12, 26)
	local MV = D - 0.6 -- the board's face
	local SKY0, SKY1 = 10.4, 13.9
	kit:box("MapFrame", 0, 10, MV, mw + 0.8, 5.1, 0.3, "#5a3a22", "Wood")
	kit:box("MapSky", 0, SKY0, MV - 0.2, mw, SKY1 - SKY0, 0.1, "#cfe8f7")
	-- Peaks: squares stood on a corner, the back row bigger, white caps on their tips.
	local peaks: { { at: number, half: number, c: string } } = {
		{ at = -0.32, half = 1.6, c = "#8fa3b8" },
		{ at = 0.02, half = 1.75, c = "#7d93aa" },
		{ at = 0.34, half = 1.55, c = "#8fa3b8" },
		{ at = -0.15, half = 1.15, c = "#9fb2c5" },
		{ at = 0.19, half = 1.1, c = "#9fb2c5" },
	}
	for i, pk in peaks do
		local pa, half = pk.at * mw, pk.half
		local front = i > 3
		local cy = SKY0 + 0.15 + half
		local sz = half * math.sqrt(2)
		local p = kit:box("MapPeak", pa, cy - sz / 2, MV - (if front then 0.3 else 0.26), sz, sz, 0.05, pk.c)
		p.rz = math.pi / 4
		local cap = 0.95
		local c = kit:box("MapSnowcap", pa, cy + half - cap * math.sqrt(2) / 2 - cap / 2, MV - (if front then 0.34 else 0.3), cap, cap, 0.05, "#ffffff")
		c.rz = math.pi / 4
	end
	-- The valley floor along the bottom, in front of the peaks' feet.
	kit:box("MapValley", 0, SKY0, MV - 0.38, mw, 0.75, 0.05, "#f4f7fa")
	-- Lifts and runs: each a stroke from one point to another on the board, kept inside the sky.
	local function stroke(n: string, a0: number, y0: number, a1: number, y1: number, th: number, c: string)
		local len = math.sqrt((a1 - a0) ^ 2 + (y1 - y0) ^ 2)
		local p = kit:box(n, (a0 + a1) / 2, (y0 + y1) / 2 - th / 2, MV - 0.42, len, th, 0.04, c)
		p.rz = math.atan2(y1 - y0, a1 - a0)
	end
	local lifts: { { from: number, to: number, c: string } } = {
		{ from = -0.36, to = -0.3, c = "#f2c230" }, -- the chairlift up the left peak
		{ from = -0.05, to = 0.02, c = "#e84393" }, -- the gondola up Mount Halvard
		{ from = 0.27, to = 0.34, c = "#f2c230" }, -- the drag up the right
	}
	for k, L in lifts do
		local a0, a1 = L.from * mw, L.to * mw
		local top = SKY0 + 0.15 + peaks[k].half * 2 - 0.55
		stroke("MapLift", a0 - 1.4, SKY0 + 0.45, a1, top, 0.16, L.c)
		local tag = kit:box("MapTag", a1 + 0.75, top - 0.35, MV - 0.46, 0.8, 0.8, 0.05, L.c)
		tag.text, tag.tc, tag.font = tostring(k), "#1b1b1b", "LuckiestGuy"
	end
	stroke("MapRun", -0.3 * mw, SKY0 + 2.6, -0.2 * mw, SKY0 + 0.5, 0.13, "#43a047")
	stroke("MapRun", 0.03 * mw, SKY0 + 2.9, 0.12 * mw, SKY0 + 0.5, 0.13, "#1e88e5")
	stroke("MapRun", 0.35 * mw, SKY0 + 2.5, 0.42 * mw, SKY0 + 0.6, 0.13, "#212121")
	local t = kit:box("MapTitle", 0, 14.05, MV - 0.25, mw - 4, 0.8, 0.1, "#7a1f1f")
	t.text, t.tc, t.font = "SNOWCREST PEAKS", "#fff4e0", "LuckiestGuy"
end

MORE.tickets = function(kit)
	valePoster(kit, -1, 10, "tickets", "#d98a3c")
	local W, D = kit.W, kit.D
	-- Lockers down the right wall: one steel cabinet, its doors in an even grid (Studio 2026-12-26:
	-- separate boxes looked uneven and ran into each other), a bench in front.
	local la = W / 2 - 1.4
	local n = math.floor((D - 12) / 2)
	local b0, b1 = 5, 5 + n * 2
	kit:box("LockerCabinet", la + 0.1, 0.08, (b0 + b1) / 2, 1.7, 9, b1 - b0, "#1a3f63", "Metal", true)
	kit:box("LockerTop", la, 9.08, (b0 + b1) / 2, 2, 0.25, b1 - b0 + 0.3, "#163a5c", "Metal")
	for k = 0, n - 1 do
		local b = b0 + 1 + k * 2
		for row = 0, 2 do
			kit:box("LockerDoor", la - 0.8, 0.28 + row * 2.95, b, 0.1, 2.75, 1.8, if (k + row) % 2 == 0 then "#1f4e79" else "#2b5f8f", "Metal")
			kit:box("LockerVent", la - 0.87, 1.9 + row * 2.95, b, 0.05, 0.6, 1.2, "#163a5c", "Metal")
			kit:box("LockerKey", la - 0.89, 1.3 + row * 2.95, b + 0.55, 0.05, 0.3, 0.2, "#c9a227", "Metal")
		end
	end
	kit:legged("LockerBench", la - 4, 0.08, 6 + n, 2, 2, n * 2 - 2, "#a0784f", "WoodPlanks", true, DARK_BEAM, "Wood")
	kit:spot(la - 4, 10, -1, 0, 2.1)
	-- The queue: posts and red ropes snaking to the windows.
	for k = 0, 3 do
		local a = -6 + k * 4
		kit:pole("QueuePost", a, 0.08, D - 12, 3.4, 0.4, "#c9a227", "Metal")
		kit:pole("QueueFoot", a, 0.08, D - 12, 0.3, 1.2, "#c9a227", "Metal")
		if k < 3 then
			kit:rod("QueueRope", a + 2, 3, D - 12, 3.6, 0.25, "#b71c1c", "Fabric")
		end
	end
	kit:spot(-4, D - 10, 0, 1)
	kit:spot(0, D - 10.4, 0, 1)
	-- Opening hours, a sign for the lifts, a ski rack by the door, benches on the left.
	poster(kit, -1, 4.5, 8.4, 3.4, 3.6, "#7a1f1f", "LIFTS 8 TO 5")
	kit:legged("Bench", -W / 2 + 2.6, 0.08, 12, 2.2, 2, 8, "#a0784f", "WoodPlanks", true, DARK_BEAM, "Wood")
	kit:spot(-W / 2 + 2.6, 10, 1, 0, 2.1)
	skiRack(kit, -1, 16, D - 9, 11)
	for k = 0, 1 do
		pendant(kit, -W / 5 + k * W / 2.5, 14, "#7a1f1f", 3)
	end
	plant(kit, -W / 2 + 2.4, 4.2, 0.9)
end

-- Summit Supply: rails of jackets in every colour, a wall of helmets and goggles, a mannequin in
-- full gear, gloves and hats in bins, a stack of sledges, the counter by a stone pillar.
FIT.gear = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#a07a52")
	-- Jacket rails: two free-standing rails either side of the aisle to the till (wide apart, short,
	-- so the cashier shows from the door), each jacket on its hanger with sleeves, a zip and a hood,
	-- room between them (Studio 2026-12-26: packed slabs, into the posts, hiding the cashier).
	for _, ra in { -7.5, 7.5 } do
		kit:pole("RailPost", ra, 0.08, 7, 6.2, 0.3, "#3a3f45", "Metal")
		kit:pole("RailPost", ra, 0.08, 16, 6.2, 0.3, "#3a3f45", "Metal")
		kit:pole("RailFoot", ra, 0.08, 7, 0.2, 1.4, "#3a3f45", "Metal")
		kit:pole("RailFoot", ra, 0.08, 16, 0.2, 1.4, "#3a3f45", "Metal")
		local r = kit:rod("JacketRail", ra, 6.1, 11.5, 9, 0.22, "#3a3f45", "Metal")
		r.ry = HALF_PI
		for k = 0, 5 do
			local b = 8 + k * 1.4
			local c = SKI[(k + (ra > 0 and 3 or 0)) % #SKI + 1]
			kit:box("Hanger", ra, 5.55, b, 1.6, 0.12, 0.08, "#9e9e9e", "Metal")
			kit:box("HangerHook", ra, 5.67, b, 0.1, 0.45, 0.08, "#9e9e9e", "Metal")
			kit:box("Jacket", ra, 2.55, b, 1.7, 2.95, 0.42, c, "SmoothPlastic")
			for _, e in { -1, 1 } do
				kit:box("JacketSleeve", ra + e * 1.02, 2.7, b, 0.34, 2.6, 0.36, c, "SmoothPlastic")
				kit:box("JacketCuff", ra + e * 1.02, 2.5, b, 0.36, 0.25, 0.38, "#263238", "Fabric")
			end
			kit:box("JacketHood", ra, 5.2, b, 1.0, 0.4, 0.4, c, "SmoothPlastic")
			kit:box("JacketZip", ra, 2.8, b, 0.08, 2.6, 0.47, "#263238", "Metal")
			kit:box("JacketHem", ra, 2.5, b, 1.76, 0.24, 0.5, "#263238", "Fabric")
		end
	end
	-- The helmet and goggle wall along the left.
	shelves(kit, "left", 5, D - 6, 4, "#6b4428", function(k2, a, y, b, i)
		if i % 2 == 0 then
			k2:ball("Helmet", a, y + 0.5, b, 1, SKI[i % #SKI + 1], "SmoothPlastic")
		else
			k2:box("GoggleBox", a, y, b, 1, 0.8, 1, "#263238")
			k2:box("Goggle", a + 0.52, y + 0.45, b, 0.05, 0.3, 0.7, "#ffb300", "Glass")
		end
	end, 1.5)
	-- The counter at the back, a stone pillar beside it.
	counter(kit, 4, D - 6, math.min(W - 16, 14), "#d7ccc8", "#24452f")
	kit:box("StonePillar", -6, 0.08, D - 6, 2.4, kit.H - 0.2, 2.4, "#9a9ca1", "Cobblestone", true)
	board(kit, 4, 10.6, math.min(W - 16, 18), 2.6, "#24452f", "JACKETS  HELMETS  GLOVES")
end

MORE.gear = function(kit)
	valePoster(kit, 1, 17, "gear", "#5a7fa8")
	local W, D = kit.W, kit.D
	-- A mannequin in full gear by the window.
	local ma, mb = W / 2 - 5, 4.5
	kit:pole("MannequinStand", ma, 0.08, mb, 0.3, 1.6, "#3a3f45", "Metal")
	kit:box("MannequinLegs", ma, 0.38, mb, 1.6, 3.6, 0.9, "#263238", "Fabric")
	kit:box("MannequinCoat", ma, 3.98, mb, 2.2, 3, 1.1, "#ff7043", "Fabric")
	kit:ball("MannequinHead", ma, 7.6, mb, 1.3, "#f4f1ea", "SmoothPlastic")
	kit:ball("MannequinHelmet", ma, 7.8, mb, 1.45, "#1e88e5", "SmoothPlastic")
	kit:box("MannequinGoggle", ma, 7.55, mb - 0.62, 1.1, 0.4, 0.2, "#ffb300", "Glass")
	for _, e in { -1, 1 } do
		kit:box("MannequinArm", ma + e * 1.4, 4.2, mb, 0.6, 2.8, 0.7, "#ff7043", "Fabric")
		kit:box("MannequinGlove", ma + e * 1.4, 3.6, mb, 0.65, 0.6, 0.75, "#212121", "Fabric")
	end
	-- Bins of gloves and bobble hats.
	for k = 0, 1 do
		local a = -W / 2 + 7 + k * 4
		kit:box("Bin", a, 0.08, D - 10, 3.2, 2.6, 2.6, "#6b4428", "WoodPlanks", true)
		for i = 0, 5 do
			local c = SKI[(i + k * 2) % #SKI + 1]
			if k == 0 then
				kit:box("Glove", a - 1 + (i % 3) * 1, 2.7, D - 10.6 + math.floor(i / 3) * 1.2, 0.8, 0.4, 1, c, "Fabric")
			else
				kit:ball("Beanie", a - 1 + (i % 3) * 1, 2.9, D - 10.6 + math.floor(i / 3) * 1.2, 0.9, c, "Fabric")
				kit:ball("Bobble", a - 1 + (i % 3) * 1, 3.45, D - 10.6 + math.floor(i / 3) * 1.2, 0.35, "#f4f1ea", "Fabric")
			end
		end
	end
	-- A stack of sledges, a rack of snowshoes, a rope coil, a map of the trails.
	-- (Each sledge: a slatted seat on two wooden runners, turned up at the front.)
	for k = 0, 2 do
		local y, sa, sb = 0.08 + k * 1.15, W / 2 - 3, D - 10
		for _, e in { -0.8, 0.8 } do
			kit:box("SledgeRunner", sa + e, y, sb, 0.2, 0.3, 4.4, "#8d6e4f", "Wood")
			kit:box("SledgeRunnerTip", sa + e, y + 0.05, sb - 2.45, 0.2, 0.3, 0.9, "#8d6e4f", "Wood").rx = 0.7
			for _, f in { -1.3, 1.3 } do
				kit:box("SledgeLeg", sa + e, y + 0.3, sb + f, 0.16, 0.5, 0.2, "#8d6e4f", "Wood")
			end
		end
		for i = -1, 1 do
			kit:box("SledgeSlat", sa + i * 0.68, y + 0.8, sb, 0.6, 0.16, 4, if k % 2 == 0 then "#c62828" else "#1e88e5", "WoodPlanks")
		end
	end
	for k = 0, 2 do
		local s = kit:box("Snowshoe", W / 2 - 0.7, 5 + k * 0.1, D - 6 - k * 1.6, 0.3, 3, 1.4, "#5d4037", "WoodPlanks")
		s.rx = 0.1
	end
	poster(kit, 1, D - 18, 7.6, 4, 3.2, "#24452f", "TRAIL MAP")
	for k = 0, 1 do
		pendant(kit, -W / 5 + k * W / 2.5, 12, "#24452f", 3)
	end
	plant(kit, -W / 2 + 2.2, 4.4, 0.9)
end

-- Little Strudel: a glass case of pastries (strudels, pretzels, cakes), bread on racks behind,
-- a brick oven with its fire, a flour-dusted worktable, two little tables by the window.
FIT.bakery = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#b08658")
	-- The pastry case: glass on a timber base, three tiers of treats.
	local cw = math.min(W - 14, 16)
	kit:box("CaseBase", 0, 0.08, D - 9, cw, 3, 2.6, "#8c5b33", "WoodPlanks", true)
	kit:box("CaseGlass", 0, 3.08, D - 9.9, cw, 2.6, 0.12, "#e3f2fd", "Glass").t = 0.6
	kit:box("CaseTop", 0, 5.68, D - 9, cw + 0.2, 0.2, 2.8, "#e3f2fd", "Glass").t = 0.5
	for tier = 0, 1 do
		kit:box("CaseShelf", 0, 3.2 + tier * 1.2, D - 9 + tier * 0.3, cw - 0.4, 0.1, 1.8, "#cfd8dc", "Glass")
		for k = 0, math.floor(cw / 1.6) - 1 do
			local a = -cw / 2 + 0.9 + k * 1.6
			local y = 3.3 + tier * 1.2
			local b = D - 9 + tier * 0.3
			local pick = (k + tier) % 4
			if pick == 0 then
				kit:box("Strudel", a, y, b, 1.3, 0.5, 0.7, "#d9a35f").ry = 0.2
				kit:box("Sugar", a, y + 0.5, b, 1.2, 0.06, 0.6, "#ffffff")
			elseif pick == 1 then
				kit:rod("Pretzel", a, y + 0.35, b, 0.2, 0.9, "#8d5a2b").ry = HALF_PI
			elseif pick == 2 then
				kit:pole("Cake", a, y, b, 0.7, 1.1, "#5d3a2a")
				kit:pole("Icing", a, y + 0.7, b, 0.12, 1.15, "#fff8e7")
				kit:ball("Cherry", a, y + 0.9, b, 0.25, "#c62828")
			else
				kit:pole("Tart", a, y, b, 0.35, 1, "#e0a85a")
				kit:pole("TartFruit", a, y + 0.35, b, 0.06, 0.8, "#c2185b")
			end
		end
	end
	counter(kit, cw / 2 + 4, D - 9, 5, "#e8dcc8", "#8c5b33")
	-- Bread racks on the back wall.
	shelves(kit, "back", -W / 2 + 3, W / 2 - 12, 4, "#6b4428", function(k2, a, y, b, i)
		if i % 3 == 0 then
			k2:box("Baguette", a, y, b, 1.2, 0.4, 0.5, "#d39b55").ry = 0.4
		else
			k2:ball("Loaf", a, y + 0.35, b, 0.9, if i % 2 == 0 then "#b8783e" else "#c98a4b")
		end
	end, 1.1)
	board(kit, -6, 11, math.min(W - 18, 16), 2.4, "#6b2e1f", "STRUDEL  PRETZELS  CAKES")
	-- The brick oven in the back corner, its fire glowing.
	local oa = W / 2 - 4.6
	kit:box("Oven", oa, 0.08, D - 3, 6, 6, 4.4, "#9c4a33", "Brick", true)
	kit:box("OvenMouth", oa, 2, D - 5.25, 2.6, 2, 0.15, "#2b1a12", "Slate")
	-- (In front of the mouth's dark, so it shows: embers along the bottom, three flames.)
	local f = kit:box("OvenFire", oa, 2.05, D - 5.36, 2.2, 0.3, 0.08, "#ff6a1f", "Neon")
	for k, fl in { { -0.65, 0.7, 0.5 }, { 0, 1.15, 0.65 }, { 0.62, 0.8, 0.5 } } do
		kit:box("OvenFlame", oa + fl[1], 2.3, D - 5.37 - k * 0.005, fl[3], fl[2], 0.06, "#ff8f3a", "Neon")
		kit:box("OvenFlameHeart", oa + fl[1], 2.3, D - 5.42 - k * 0.005, fl[3] * 0.5, fl[2] * 0.6, 0.06, "#ffd36b", "Neon")
	end
	kit:box("OvenLintel", oa, 4, D - 5.3, 3.4, 0.5, 0.3, "#7a3a28", "Brick")
	for _, e in { -1.5, 1.5 } do
		kit:box("OvenJamb", oa + e, 1.7, D - 5.3, 0.4, 2.3, 0.3, "#7a3a28", "Brick")
	end
	f.light = { range = 12, brightness = 0.8, colour = "#ffad60" }
	kit:pole("OvenFlue", oa, 6.08, D - 3, kit.H - 6.2, 1.4, "#7a3a28", "Brick")
	-- The bread peel stood up against the oven, its blade at the top.
	kit:box("Peel", oa - 3.1, 0.12, D - 4, 0.2, 7, 0.3, "#a0784f", "Wood")
	kit:box("PeelBlade", oa - 3.1, 6.6, D - 4, 0.2, 1.2, 1.6, "#a0784f", "Wood")
end

MORE.bakery = function(kit)
	valePoster(kit, 1, 13, "bakery", "#8a5a8f")
	local W = kit.W
	-- The worktable: flour dust, a rolling pin, dough, a sack of flour.
	kit:legged("WorkTable", -6, 0.08, 14, 8, 3.2, 3, "#d9c6a5", "Wood", true, DARK_BEAM, "Wood")
	kit:box("Flour", -6, 3.3, 14, 6, 0.04, 2.4, "#fbf7ee")
	kit:rod("RollingPin", -7.5, 3.6, 14, 2.4, 0.4, "#c9a46a", "Wood")
	kit:ball("Dough", -4.5, 3.6, 14, 1.4, "#f3dfb8")
	kit:box("FlourSack", math.max(-11, -W / 2 + 1.6), 0.08, 14, 1.8, 2.4, 1.4, "#efe6d2", "Fabric")
	kit:spot(-6, 16.4, 0, -1, nil, "staff")
	-- Two little tables by the window with a pastry and a cup on each.
	for _, a in { -W / 2 + 5, W / 2 - 6 } do
		cafeTable(kit, a, 8, "#f4f1ea", "#8c5b33", true, 2)
		kit:pole("Cup", a - 0.5, 2.7, 8, 0.5, 0.6, "#fff8e7")
		kit:box("Plate", a + 0.6, 2.7, 8, 1, 0.08, 1, "#ffffff")
		kit:box("Strudel", a + 0.6, 2.78, 8, 0.8, 0.4, 0.5, "#d9a35f")
	end
	-- Copper pans on the side wall, a gingerbread house on a stand, hanging lamps.
	for k = 0, 3 do
		local p = kit:rod("Pan", -W / 2 + 0.6, 9.6, 8 + k * 2.4, 0.2, 1.4 + k * 0.2, "#b8733a", "Metal")
		p.rz = HALF_PI
		p.ry = HALF_PI
		kit:box("PanHandle", -W / 2 + 0.6, 8.4 - k * 0.1, 8 + k * 2.4, 0.15, 1.2, 0.2, "#5d4037", "Wood")
	end
	local ga, gb = W / 2 - 3.5, 15
	kit:legged("GingerStand", ga, 0.08, gb, 3, 3, 3, "#8c5b33", "Wood", true, DARK_BEAM, "Wood")
	kit:box("Ginger", ga, 3.08, gb, 2, 1.4, 1.6, "#a8642e")
	for _, e in { -1, 1 } do
		local r = kit:box("GingerRoof", ga + e * 0.55, 4.8, gb, 1.4, 0.2, 1.9, "#fff8e7")
		r.rz = -e * 0.6
	end
	kit:box("GingerDoor", ga, 3.08, gb - 0.82, 0.5, 0.8, 0.05, "#5d3a2a")
	for k = 0, 1 do
		pendant(kit, -W / 5 + k * W / 2.5, 10, "#6b2e1f", 3)
	end
	aboard(kit, 4, 3.5, "#6b2e1f", "FRESH TODAY")
end

-- A buttoned leather armchair facing (fa, 0) or (0, fb).
local function clubChair(kit: Kit, a: number, b: number, fa: number, fb: number, c: string)
	local along = fa ~= 0
	local function part(n: string, f: number, s: number, y0: number, fw: number, h: number, sw: number, solid: boolean?)
		-- (f: towards the way it faces; s: across it.)
		if along then
			kit:box(n, a + fa * f, y0, b + s, fw, h, sw, c, "Leather", solid)
		else
			kit:box(n, a + s, y0, b + fb * f, sw, h, fw, c, "Leather", solid)
		end
	end
	part("LoungeArmchair", 0, 0, 0.4, 2.8, 1.5, 2.7, true)
	part("ArmBack", -1.35, 0, 1.2, 0.7, 3.2, 3.2)
	for _, e in { -1, 1 } do
		part("ArmRest", 0, e * 1.55, 0.4, 2.8, 2.4, 0.5)
		for _, f in { -1.1, 1.1 } do
			local la, lb = a + (if along then f else e * 1.3), b + (if along then e * 1.3 else f)
			kit:pole("ChairFoot", la, 0.08, lb, 0.34, 0.35, "#3b2718", "Wood")
		end
	end
	kit:spot(a, b, fa, fb, 1.95)
end

-- The Sleepy Marmot Inn's lobby: the reception desk with its key board and bell, a lounge round a
-- fireplace with a sofa and armchairs on a big rug, a staircase up, a grandfather clock, a portrait
-- of the inn's marmot, coat pegs with scarves, a luggage trolley.
FIT.inn = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#7d5636")
	-- Reception at the back right.
	local ra = W / 2 - 12
	-- (Counter height, as every shop's: a taller desk hid the receptionist to the chin, Studio 2026-12-26.)
	kit:box("Reception", ra, 0.08, D - 7, 14, 3.34, 2.2, "#6b4428", "WoodPlanks", true)
	kit:box("ReceptionTop", ra, 3.42, D - 7, 14.4, 0.3, 2.6, "#4a2e1a", "Wood")
	kit:pole("Bell", ra - 3, 3.72, D - 7.4, 0.5, 0.7, "#c9a227", "Metal")
	kit:box("Ledger", ra + 2, 3.72, D - 7.3, 1.8, 0.2, 1.3, "#7a1f1f", "Leather")
	kit:spot(ra, D - 5, 0, -1, nil, "staff")
	-- The key board behind it: hooks with brass keys and wooden tags.
	kit:box("KeyBoard", ra, 6.4, D - 0.6, 8, 5, 0.3, "#5a3a22", "Wood")
	for row = 0, 2 do
		for k = 0, 5 do
			local a = ra - 3.2 + k * 1.28
			local y = 7.4 + row * 1.4
			kit:box("Key", a, y, D - 0.85, 0.15, 0.6, 0.06, "#c9a227", "Metal")
			kit:box("KeyTag", a, y - 0.55, D - 0.85, 0.4, 0.5, 0.08, "#a0784f", "Wood")
		end
	end
	local sign = kit:box("ReceptionSign", ra, 12.4, D - 0.7, 10, 1.8, 0.2, "#2d4a3e")
	sign.text, sign.tc, sign.font = "RECEPTION", "#ffe7a6", "LuckiestGuy"
	-- The lounge: a fireplace on the left wall, a sofa and armchairs on a rug, a low table.
	fireplace(kit, -1, D * 0.5, 7)
	kit:box("LoungeRug", -W / 2 + 12, 0.12, D * 0.5, 10, 0.05, 12, "#7a2e2e", "Fabric")
	kit:box("RugBorder", -W / 2 + 12, 0.09, D * 0.5, 10.6, 0.04, 12.6, "#d9a35f", "Fabric")
	kit:box("Sofa", -W / 2 + 16.5, 0.08, D * 0.5, 3, 2, 8, "#2d4a3e", "Fabric", true)
	kit:box("SofaBack", -W / 2 + 18, 0.08, D * 0.5, 0.8, 4.4, 8, "#2d4a3e", "Fabric")
	for _, e in { -1, 1 } do
		kit:box("SofaArm", -W / 2 + 16.5, 2.08, D * 0.5 + e * 3.8, 3, 1, 0.6, "#24403a", "Fabric")
		kit:spot(-W / 2 + 16.3, D * 0.5 + e * 2, -1, 0, 2)
	end
	for k = 0, 2 do
		kit:box("Cushion", -W / 2 + 17.2, 2.1, D * 0.5 - 2.5 + k * 2.5, 0.6, 1.6, 1.6, if k == 1 then "#c62828" else "#d9a35f", "Fabric")
	end
	kit:legged("LowTable", -W / 2 + 12, 0.08, D * 0.5, 3.4, 1.6, 5, "#5a3a22", "Wood", true, DARK_BEAM, "Wood")
	kit:box("Book", -W / 2 + 12, 1.68, D * 0.5 - 1, 1.2, 0.3, 1.6, "#1f4e79")
	kit:pole("TeaPot", -W / 2 + 12, 1.68, D * 0.5 + 1, 0.9, 0.9, "#f4f1ea")
end

MORE.inn = function(kit)
	valePoster(kit, 1, 22, "inn", "#33496e")
	local W, D = kit.W, kit.D
	-- (The marmot's portrait beside the key board behind reception: FIT.inn's.)
	local pa = math.min(0, W / 2 - 12 - 7)
	-- A staircase up in the back left corner (its banister, a runner up the middle).
	local sa = -W / 2 + 6
	for k = 0, 9 do
		kit:box("Stair", sa, 0.08 + k * 1.1, D - 2 - k * 1.2, 7, 1.1, 1.6, "#6b4428", "WoodPlanks", k < 3)
		kit:box("StairRunner", sa, 1.19 + k * 1.1, D - 2 - k * 1.2, 3, 0.04, 1.6, "#7a2e2e", "Fabric")
	end
	local b0, b1 = D - 2, D - 2 - 9 * 1.2
	local rail = kit:box("Banister", sa + 3.5, 4, (b0 + b1) / 2, 0.4, 0.4, math.sqrt((b0 - b1) ^ 2 + 9.9 ^ 2), "#4a2e1a", "Wood")
	rail.rx = math.atan2(9.9, b0 - b1)
	for k = 0, 9, 2 do
		kit:box("Baluster", sa + 3.5, 0.08 + k * 1.1, D - 2 - k * 1.2, 0.25, 3.4, 0.25, "#4a2e1a", "Wood")
	end
	-- A grandfather clock, the marmot's portrait, coat pegs with scarves.
	local ca = W / 2 - 2.4
	kit:box("ClockCase", ca, 0.08, 6, 1.6, 8.6, 2, "#5a3a22", "Wood", true)
	kit:rod("ClockFace", ca - 0.9, 7.4, 6, 0.1, 1.5, "#f4f1ea").ry = 0
	kit:box("Pendulum", ca - 0.85, 3.6, 6, 0.05, 2.4, 0.3, "#c9a227", "Metal")
	kit:box("PortraitFrame", pa, 8, D - 0.6, 4.4, 5, 0.3, "#c9a227", "Wood")
	kit:box("Portrait", pa, 8.4, D - 0.78, 3.6, 4.2, 0.1, "#2d4a3e")
	-- The marmot painted flat on the canvas, in layers of discs (a body, a pale belly, a round head
	-- with ears and muzzle, eyes shut in sleep, a striped nightcap flopping over): Studio 2026-12-26
	-- found the old balls-and-box marmot crude, its cap floating off its head.
	local function disc(n: string, a: number, y: number, layer: number, dia: number, c: string): Piece
		local p = kit:rod(n, a, y, D - 0.86 - layer * 0.03, 0.02, dia, c)
		p.ry = HALF_PI
		return p
	end
	kit:box("PortraitSky", pa, 10.3, D - 0.84, 3.5, 2.2, 0.01, "#3f6b5c")
	disc("MarmotBody", pa, 9.75, 0, 2.6, "#8d5a2b")
	disc("MarmotBelly", pa, 9.55, 1, 1.6, "#c99a62")
	for _, e in { -1, 1 } do
		disc("MarmotEar", pa + e * 0.62, 11.85, 0, 0.5, "#7a4b22")
		disc("MarmotEarIn", pa + e * 0.62, 11.85, 1, 0.26, "#d79a8a")
		disc("MarmotPaw", pa + e * 0.55, 9.0, 2, 0.5, "#7a4b22")
	end
	disc("MarmotHead", pa, 11.25, 1, 1.6, "#9c6a3a")
	disc("MarmotMuzzle", pa, 11.0, 2, 0.75, "#e0c093")
	disc("MarmotNose", pa, 11.15, 3, 0.22, "#2b1a12")
	for _, e in { -1, 1 } do
		-- (Shut: a short dark stroke each, a sleepy marmot.)
		kit:box("MarmotEye", pa + e * 0.36, 11.42, D - 0.98, 0.34, 0.07, 0.02, "#1b1b1b")
	end
	-- The nightcap: a red cone (a square on its corner, its lower half behind the head) with a
	-- white band round the brow and a pompom on the tip, drooping to one side.
	local cap = kit:box("MarmotNightcap", pa + 0.15, 11.55, D - 0.89, 1.15, 1.15, 0.02, "#c62828")
	cap.rz = math.pi / 4 + 0.25
	kit:box("MarmotCapBand", pa, 11.86, D - 0.95, 1.5, 0.24, 0.02, "#f4f1ea")
	disc("MarmotPompom", pa + 0.62, 12.6, 3, 0.36, "#f4f1ea")
	local plate = kit:box("PortraitPlate", pa, 7.2, D - 0.82, 3, 0.55, 0.06, "#c9a227", "Metal")
	plate.text, plate.tc, plate.font = "BARON SNOOZE", "#3b2a20", "LuckiestGuy"
	-- Painted mountains in gilt frames either side, a brass sconce between each and the portrait.
	if W >= 46 then
		for _, e in { -1, 1 } do
			local ma = pa + e * 9
			kit:box("PaintingFrame", ma, 6.6, D - 0.6, 6.4, 4.4, 0.3, "#c9a227", "Wood")
			kit:box("PaintingSky", ma, 7, D - 0.78, 5.6, 3.6, 0.06, if e < 0 then "#f3b27a" else "#9fc9ea")
			for k = 0, 2 do
				local h = 1.4 + (k % 2) * 1 + (if k == 1 then 0.4 else 0)
				kit:box("PaintedPeak", ma - 1.8 + k * 1.8, 7, D - 0.82, 2.6, h, 0.04, if e < 0 then "#6b5a7a" else "#6f8399")
				kit:box("PaintedSnow", ma - 1.8 + k * 1.8, 7 + h - 0.45, D - 0.85, 1.2, 0.45, 0.04, "#ffffff")
			end
			kit:box("PaintedPines", ma, 7, D - 0.88, 5.4, 0.5, 0.04, "#2f5d3a")
			local sca = pa + e * 4.4
			kit:box("SconcePlate", sca, 9.4, D - 0.65, 0.5, 0.9, 0.1, "#c9a227", "Metal")
			kit:box("SconceArm", sca, 9.7, D - 1, 0.15, 0.15, 0.7, "#c9a227", "Metal")
			kit:pole("SconceShade", sca, 9.9, D - 1.35, 0.8, 0.7, "#fff1cc")
		end
	end
	kit:box("CoatRail", W / 2 - 0.7, 7.4, 12, 0.3, 0.4, 6, "#5a3a22", "Wood")
	for k = 0, 3 do
		kit:box("Peg", W / 2 - 1.1, 7.2, 9.8 + k * 1.5, 0.6, 0.2, 0.2, "#4a2e1a", "Wood")
		kit:box("Scarf", W / 2 - 1.3, 5.2, 9.8 + k * 1.5, 0.25, 3.8, 0.7, SKI[k + 1], "Fabric")
	end
	-- A luggage trolley with cases, plants, lamps, a welcome mat.
	local ta = math.min(11, W / 2 - 8)
	kit:box("TrolleyBase", ta, 0.6, 7, 2.8, 0.25, 4.4, "#c9a227", "Metal")
	for _, e in { -1.3, 1.3 } do
		kit:pole("TrolleyPole", ta + e, 0.85, 9, 5.6, 0.2, "#c9a227", "Metal")
	end
	kit:box("Suitcase", ta, 0.85, 6.4, 2.2, 2.2, 1.2, "#8e2f2f", "Leather", true)
	kit:box("Suitcase", ta, 0.85, 8, 2, 1.8, 1.1, "#2f4f7a", "Leather")
	plant(kit, -W / 2 + 2.4, 4.2, 1)
	plant(kit, W / 2 - 6, D - 2.4, 1)
	-- A big rug inside the door.
	kit:box("HallRug", 0, 0.12, 9.5, 13, 0.05, 8, "#2d4a3e", "Fabric")
	kit:box("HallRugBorder", 0, 0.09, 9.5, 13.8, 0.04, 8.8, "#d9a35f", "Fabric")
	kit:box("HallRugMiddle", 0, 0.17, 9.5, 8.5, 0.02, 4.4, "#3a6354", "Fabric")
	if W >= 56 then
		-- Breakfast under the paintings: a sideboard with an urn, juice, a bread basket and a ham
		-- under its dome, two laid tables before it.
		local sb = D - 2.2
		kit:box("Sideboard", 0, 0.08, sb, 16, 3.2, 2.2, "#6b4428", "Wood", true)
		kit:box("SideboardTop", 0, 3.28, sb, 16.5, 0.25, 2.5, "#4a2e1a", "Wood")
		for k = 0, 3 do
			kit:box("SideboardDoor", -6 + k * 4, 0.6, sb - 1.14, 3.4, 2.3, 0.1, "#8a5a33", "Wood")
			kit:ball("SideboardKnob", -4.7 + k * 4, 1.9, sb - 1.24, 0.24, "#c9a227", "Metal")
		end
		kit:pole("CoffeeUrn", -6.4, 3.53, sb, 2, 1.2, "#b8733a", "Metal")
		kit:pole("UrnLid", -6.4, 5.53, sb, 0.3, 0.8, "#c9a227", "Metal")
		kit:box("UrnTap", -6.4, 3.95, sb - 0.7, 0.2, 0.25, 0.4, "#c9a227", "Metal")
		for k = 0, 3 do
			kit:pole("BreakfastCup", -4.9 + k * 0.7, 3.53, sb - 0.3 + (k % 2) * 0.5, 0.45, 0.5, "#f4f1ea")
		end
		for k, c in { "#ff9f2e", "#c62828" } do
			kit:pole("JuiceJug", -1.6 + k * 1, 3.53, sb, 1.4, 0.7, c, "Glass")
		end
		kit:box("BreadBasket", 2.9, 3.53, sb, 2.4, 0.6, 1.5, "#a0784f", "WoodPlanks")
		for k = 0, 3 do
			local roll = kit:rod("Croissant", 2.2 + (k % 2) * 1.3, 4.3, sb - 0.3 + math.floor(k / 2) * 0.6, 1, 0.55, "#d79a4b", "SmoothPlastic")
			roll.ry = 0.5 * (k - 1.5)
		end
		kit:pole("HamPlate", 6.1, 3.53, sb, 0.12, 2, "#f4f1ea")
		kit:ball("PlateDome", 6.1, 3.85, sb, 1.6, "#c9ced2", "Metal")
		kit:ball("DomeKnob", 6.1, 4.75, sb, 0.28, "#c9a227", "Metal")
		for k, a in { -6, 5 } do
			local b = 19
			cafeTable(kit, a, b, "#8a5a33", "#6b4428", true, 3)
			for q = 0, 2 do
				local t = q * 2.1 + k
				kit:pole("BreakfastPlate", a + math.cos(t) * 0.85, 2.7, b + math.sin(t) * 0.85, 0.08, 0.8, "#f4f1ea")
			end
			kit:pole("JamJar", a, 2.7, b, 0.5, 0.45, if k == 1 then "#c62828" else "#e08a1e", "Glass")
		end
		-- A pair of armchairs by the window on the desk's side.
		local ca2 = W / 2 - 13
		kit:box("WindowRug", ca2, 0.12, 8.5, 10, 0.05, 6.6, "#7a2e2e", "Fabric")
		kit:box("RugBorder", ca2, 0.09, 8.5, 10.6, 0.04, 7.2, "#d9a35f", "Fabric")
		clubChair(kit, ca2 - 3, 8.5, 1, 0, "#2d4a3e")
		clubChair(kit, ca2 + 3, 8.5, -1, 0, "#2d4a3e")
		kit:pole("SideTable", ca2, 0.08, 8.5, 2, 0.3, "#4a2e1a", "Wood")
		kit:pole("SideTableTop", ca2, 2.08, 8.5, 0.2, 1.9, "#4a2e1a", "Wood")
		kit:box("PuzzleBox", ca2 + 0.1, 2.28, 8.4, 0.9, 0.3, 1.1, "#1f4e79")
	end
	for k = 0, 2 do
		pendant(kit, -W / 3 + k * W / 3, 14, "#2d4a3e", 3)
	end
end

-- ---- Snowcrest Peaks' other places (shared/SnowPlaces) -------------------------------------------

-- A framed photograph from the 1920s and 30s on the back wall (side nil) at a, or on a side wall
-- (side -1 / 1) at depth b: brown and cream, a racing car (kind 1), a mountain with a flag on it
-- (kind 2) or a line of skiers (kind 3).
local SEPIA, SEPIA_MID, SEPIA_DARK = "#e6d3ac", "#a98a5f", "#4d3826"
local function oldPhoto(kit: Kit, side: number?, along: number, y0: number, w: number, h: number, kind: number)
	local W, D = kit.W, kit.D
	-- Lays a flat piece on the wall: across it from its middle, its bottom up from the photo's, how
	-- far it stands out.
	local function lay(n: string, off: number, up: number, pw: number, ph: number, out: number, c: string, rz: number?, round: boolean?)
		local p: Piece
		if side then
			-- (Its face to the room: along the wall is b, so the piece is turned a quarter.)
			if round then
				p = kit:rod(n, side * (W / 2 - 0.45 - out), y0 + up + ph / 2, along - side * off, 0.03, pw, c)
			else
				p = kit:box(n, side * (W / 2 - 0.45 - out), y0 + up, along - side * off, pw, ph, 0.03, c)
				p.ry = side * HALF_PI
				p.rz = rz
			end
		else
			if round then
				p = kit:rod(n, along + off, y0 + up + ph / 2, D - 0.55 - out, 0.03, pw, c)
				p.ry = HALF_PI
			else
				p = kit:box(n, along + off, y0 + up, D - 0.55 - out, pw, ph, 0.03, c)
				p.rz = rz
			end
		end
	end
	lay("PhotoFrame", 0, 0, w, h, 0, "#3b2718")
	lay("PhotoMount", 0, 0.2, w - 0.4, h - 0.4, 0.04, "#f3ead6")
	local iw, ih = w - 1, h - 1
	lay("PhotoSky", 0, 0.5, iw, ih, 0.08, SEPIA)
	lay("PhotoGround", 0, 0.5, iw, ih * 0.28, 0.12, SEPIA_MID)
	local g = 0.5 + ih * 0.2
	if kind == 1 then
		local l = iw * 0.72
		lay("PhotoCar", 0, g + l * 0.1, l, l * 0.14, 0.16, SEPIA_DARK)
		lay("PhotoTail", -l * 0.42, g + l * 0.12, l * 0.2, l * 0.2, 0.16, SEPIA_DARK, math.pi / 4)
		lay("PhotoCowl", -l * 0.08, g + l * 0.2, l * 0.24, l * 0.09, 0.16, SEPIA_DARK)
		lay("PhotoDriver", -l * 0.1, g + l * 0.27, l * 0.13, l * 0.13, 0.2, SEPIA_DARK, nil, true)
		for _, e in { -0.32, 0.34 } do
			lay("PhotoWheel", l * e, g - l * 0.02, l * 0.24, l * 0.24, 0.2, "#2e2117", nil, true)
			lay("PhotoHub", l * e, g + l * 0.06, l * 0.08, l * 0.08, 0.24, SEPIA, nil, true)
		end
	elseif kind == 2 then
		local s = ih * 0.52
		lay("PhotoPeak", 0, 0.5 + ih * 0.12, s, s, 0.1, SEPIA_DARK, math.pi / 4)
		lay("PhotoSnowcap", 0, 0.5 + ih * 0.12 + s * 0.88, s * 0.3, s * 0.3, 0.14, "#f3ead6", math.pi / 4)
		lay("PhotoValley", 0, 0.5, iw, ih * 0.38, 0.18, SEPIA_MID)
	else
		for k = 0, 3 do
			local x = -iw * 0.33 + k * iw * 0.22
			lay("PhotoSkier", x, g + ih * 0.06, iw * 0.07, ih * 0.3, 0.16, SEPIA_DARK, 0.12)
			lay("PhotoHead", x - iw * 0.02, g + ih * 0.36, iw * 0.09, iw * 0.09, 0.16, SEPIA_DARK, nil, true)
			lay("PhotoSki", x, g + ih * 0.02, iw * 0.2, ih * 0.03, 0.2, "#2e2117", 0.08)
		end
	end
end

-- A brass ring chandelier on a chain over (a, b), candles round it.
local function ringLamp(kit: Kit, a: number, b: number, across: number)
	local y = kit.H - 4.4
	kit:rod("Chain", a, (kit.H + y) / 2, b, kit.H - y, 0.14, "#c9a227", "Metal").rz = HALF_PI
	kit:ball("ChandelierHub", a, y, b, 0.9, "#c9a227", "Metal")
	local n = 8
	local r = across / 2
	for k = 0, n - 1 do
		local t = k / n * math.pi * 2
		local seg = kit:box("ChandelierRing", a + math.cos(t) * r * 0.95, y - 0.15, b + math.sin(t) * r * 0.95, 0.24, 0.3, 2 * r * math.tan(math.pi / n), "#c9a227", "Metal")
		seg.ry = -t
		if k % 2 == 0 then
			local arm = kit:rod("ChandelierArm", a + math.cos(t) * r / 2, y, b + math.sin(t) * r / 2, r, 0.14, "#c9a227", "Metal")
			arm.ry = -t
		end
		kit:pole("Candle", a + math.cos(t) * r * 0.95, y + 0.15, b + math.sin(t) * r * 0.95, 0.7, 0.26, "#fff8e7")
		kit:ball("CandleGlow", a + math.cos(t) * r * 0.95, y + 1, b + math.sin(t) * r * 0.95, 0.26, "#ffd36b", "Neon")
	end
end

local HOLLOW_GREEN, HOLLOW_RED, BRASS = "#23402f", "#6e2323", "#c9a227"

-- The grand look the lodge's rooms share: dark planks, panelled walls with a paper of its own over
-- them, a picture rail, brass sconces along the sides.
local function lodgeRoom(kit: Kit, paper: string, bareLeft: boolean?)
	local W, D, H = kit.W, kit.D, kit.H
	chaletRoom(kit, "#5e3f2a")
	kit:box("PanelPaper", 0, 4.2, D - 0.46, W - 0.8, H - 6.2, 0.06, paper, "Fabric")
	kit:box("BackPanel", 0, 0.08, D - 0.46, W - 0.8, 4, 0.12, "#4a2e1a", "WoodPlanks")
	kit:box("PanelRail", 0, 4.05, D - 0.56, W - 0.8, 0.3, 0.3, "#3b2718", "Wood")
	kit:box("PictureRail", 0, H - 2.4, D - 0.56, W - 0.8, 0.25, 0.25, "#3b2718", "Wood")
	local sides: { number } = if bareLeft then { 1 } else { -1, 1 }
	for _, s in sides do
		for _, b in { 8, 22 } do
			kit:box("SconcePlate", s * (W / 2 - 0.5), 7.6, b, 0.1, 1.1, 0.6, BRASS, "Metal")
			kit:box("SconceArm", s * (W / 2 - 0.85), 7.9, b, 0.7, 0.15, 0.15, BRASS, "Metal")
			kit:pole("SconceShade", s * (W / 2 - 1.2), 8.1, b, 0.8, 0.75, "#fff1cc")
		end
	end
end

-- Hollowmere Lodge's lobby: Old Bertil's front desk with its wall of key cubbies, the great brass
-- altitude clock over the stair foot with five empty pin sockets round its dial, a fire with club
-- chairs, a sweeping stair, photographs of Augustin Vale's races, trunks nobody came back for.
FIT.lodgelobby = function(kit)
	local W, D = kit.W, kit.D
	lodgeRoom(kit, "#3f5a49", true)
	kit:box("Runner", 0, 0.13, D / 2 - 1, 7, 0.05, D - 7, HOLLOW_RED, "Fabric")
	for _, e in { -1, 1 } do
		kit:box("RunnerEdge", e * 3.3, 0.18, D / 2 - 1, 0.35, 0.02, D - 7, "#d9a35f", "Fabric")
	end
	-- The front desk, at the back right: carved panels, a brass rail along its foot, a bell, the
	-- guest book, a green lamp.
	local ra = W / 2 - 13
	kit:box("FrontDesk", ra, 0.08, D - 7.5, 16, 3.34, 2.4, "#4a2e1a", "Wood", true)
	kit:box("DeskTop", ra, 3.42, D - 7.5, 16.6, 0.3, 3, "#2a1a10", "Marble")
	for k = 0, 4 do
		kit:box("DeskPanel", ra - 6.2 + k * 3.1, 0.9, D - 8.76, 2.5, 2, 0.12, "#6b4428", "Wood")
		kit:box("DeskInlay", ra - 6.2 + k * 3.1, 1.3, D - 8.85, 1.6, 1.2, 0.06, "#5a3a22", "Wood")
	end
	kit:rod("FootRail", ra, 0.6, D - 9.3, 15, 0.22, BRASS, "Metal")
	kit:pole("Bell", ra - 4, 3.72, D - 8, 0.45, 0.7, BRASS, "Metal")
	kit:box("GuestBook", ra - 1.6, 3.72, D - 7.9, 2.2, 0.2, 1.5, HOLLOW_RED, "Leather")
	kit:box("GuestPages", ra - 1.6, 3.92, D - 7.9, 2, 0.06, 1.3, "#f3ead6")
	kit:pole("DeskLampStem", ra + 5.6, 3.72, D - 7.6, 1.3, 0.18, BRASS, "Metal")
	kit:rod("DeskLampShade", ra + 5.6, 5.2, D - 7.8, 1.8, 0.7, "#2e7d4f", "Glass")
	kit:rod("DeskLampGlow", ra + 5.6, 4.95, D - 7.8, 1.5, 0.3, "#fff1cc", "Neon")
	kit:spot(ra, D - 5, 0, -1, nil, "staff")
	-- (Old Bertil himself, client/Vale: nobody else stands there.)
	kit.spots[#kit.spots].dress = "quest"
	-- The key cubbies: pigeonholes with room keys, a letter waiting in a few.
	kit:box("CubbyBack", ra, 4.94, D - 0.75, 12.9, 6.3, 0.3, "#3b2718", "Wood")
	for row = 0, 4 do
		kit:box("CubbyShelf", ra, 4.9 + row * 1.55, D - 1.2, 13, 0.16, 0.9, "#6b4428", "Wood")
	end
	for k = 0, 8 do
		kit:box("CubbySide", ra - 6.4 + k * 1.6, 4.9, D - 1.2, 0.16, 6.3, 0.9, "#6b4428", "Wood")
	end
	for row = 0, 3 do
		for k = 0, 7 do
			local a = ra - 5.6 + k * 1.6
			local y = 5.1 + row * 1.55
			local pick = kit:r(700 + row * 8 + k)
			if pick < 0.6 then
				kit:box("RoomKey", a, y + 0.35, D - 1.1, 0.14, 0.7, 0.1, BRASS, "Metal")
				kit:box("KeyFob", a, y + 0.05, D - 1.12, 0.45, 0.45, 0.12, HOLLOW_RED, "Wood")
			elseif pick < 0.85 then
				local letter = kit:box("Letter", a, y + 0.05, D - 1.2, 1, 0.75, 0.05, "#f3ead6")
				letter.rz = 0.2
			end
		end
	end
	local sign = kit:box("DeskSign", ra, 12, D - 0.75, 11, 1.7, 0.2, HOLLOW_GREEN)
	sign.text, sign.tc, sign.font = "FRONT DESK", "#ffe7a6", "LuckiestGuy"
	-- The fire on the left wall, club chairs round it on a worn rug.
	fireplace(kit, -1, 10.5, 7)
	kit:box("FireRug", -W / 2 + 9.5, 0.12, 10.5, 9, 0.05, 11.6, HOLLOW_GREEN, "Fabric")
	kit:box("RugBorder", -W / 2 + 9.5, 0.09, 10.5, 9.8, 0.04, 12.4, "#d9a35f", "Fabric")
	clubChair(kit, -W / 2 + 11.6, 10.5 - 3.2, -1, 0, "#5a2b1f")
	clubChair(kit, -W / 2 + 11.6, 10.5 + 3.2, -1, 0, "#5a2b1f")
	kit:pole("SideTable", -W / 2 + 11.8, 0.08, 10.5, 2.2, 0.3, "#3b2718", "Wood")
	kit:pole("SideTableTop", -W / 2 + 11.8, 2.28, 10.5, 0.2, 1.9, "#3b2718", "Wood")
	kit:pole("CocoaCup", -W / 2 + 11.6, 2.48, 10.8, 0.5, 0.5, "#f3ead6")
	kit:box("OldNewspaper", -W / 2 + 12.1, 2.48, 10.1, 0.9, 0.08, 1.2, "#e6d3ac")
end

MORE.lodgelobby = function(kit)
	local W, D = kit.W, kit.D
	-- The altitude clock on the back wall, left of the desk: a brass dial as tall as a man, a second
	-- ring of heights round it, one hand pointing at the summit, five round sockets underneath,
	-- empty, a plaque.
	local ca = -3
	-- (Nobody stands about in front of it: its sockets are a puzzle to see and reach.)
	kit.open = { ca - 6, ca + 8, D - 14, D }
	local function disc(n: string, a: number, y: number, out: number, thick: number, dia: number, c: string, m: string?): Piece
		local p = kit:rod(n, a, y, D - 0.6 - out, thick, dia, c, m)
		p.ry = HALF_PI
		return p
	end
	kit:box("ClockPanel", ca, 1.4, D - 0.6, 9.4, 12, 0.35, "#3b2718", "Wood")
	disc("ClockRim", ca, 8.8, 0.3, 0.4, 7.6, BRASS, "Metal")
	disc("ClockFace", ca, 8.8, 0.42, 0.4, 6.8, "#f3ead6")
	disc("ClockSky", ca, 8.8, 0.52, 0.3, 4.6, "#24405e")
	-- (A mountain inlaid in the middle: its hand climbs it.)
	local peak = kit:box("ClockPeak", ca, 7.3, D - 1.3, 2, 2, 0.05, "#8fa6b8")
	peak.rz = math.pi / 4
	local cap = kit:box("ClockPeakSnow", ca, 9.08, D - 1.33, 0.75, 0.75, 0.05, "#ffffff")
	cap.rz = math.pi / 4
	for k = 0, 11 do
		local t = k / 12 * math.pi * 2
		local tick = kit:box("ClockTick", ca + math.sin(t) * 2.85, 8.8 + math.cos(t) * 2.85 - 0.35, D - 1.25, if k % 3 == 0 then 0.3 else 0.16, 0.7, 0.06, "#3b2718")
		tick.rz = -t
	end
	local hand = kit:box("ClockHand", ca + 0.95, 9.05, D - 1.4, 0.24, 3, 0.06, "#7a1f1f", "Metal")
	hand.rz = -0.75
	disc("ClockPin", ca, 8.8, 0.72, 0.3, 0.7, BRASS, "Metal")
	for k = 0, 4 do
		disc("PinSocketRim", ca - 3.4 + k * 1.7, 3.9, 0.22, 0.2, 1.2, BRASS, "Metal")
		disc("PinSocket", ca - 3.4 + k * 1.7, 3.9, 0.3, 0.16, 0.8, "#1b120b", "Slate")
	end
	local plaque = kit:box("ClockPlaque", ca, 1.75, D - 0.85, 7, 1.1, 0.12, HOLLOW_GREEN)
	plaque.text, plaque.tc, plaque.font = "A PIN FOR EVERY CLIMB", "#ffe7a6", "LuckiestGuy"
	-- The stair up the back left corner to the guest rooms: filled steps with a runner, a landing, a
	-- banister down its open side, the door at the top.
	local sa, steps, rise, run = -W / 2 + 5, 8, 0.86, 1.05
	local landing = steps * rise
	for k = 0, steps - 1 do
		local b = D - 4 - (steps - 1 - k) * run - run / 2
		kit:box("Stair", sa, 0.08, b, 8, (k + 1) * rise, run, "#4a2e1a", "WoodPlanks", true)
		kit:box("StairNosing", sa, 0.08 + (k + 1) * rise - 0.12, b - run / 2, 8.1, 0.16, 0.16, "#6b4428", "Wood")
		kit:box("StairRunner", sa, 0.08 + (k + 1) * rise, b, 4, 0.08, run, HOLLOW_RED, "Fabric")
		kit:box("StairBaluster", sa + 3.7, 0.08 + (k + 1) * rise, b, 0.22, 2.9, 0.22, "#6b4428", "Wood")
	end
	kit:box("StairLanding", sa, 0.08, D - 2.3, 8, landing, 3.4, "#4a2e1a", "WoodPlanks", true)
	kit:box("StairRunner", sa, 0.08 + landing, D - 2.3, 4, 0.08, 3.4, HOLLOW_RED, "Fabric")
	kit:box("StairBaluster", sa + 3.7, 0.08 + landing, D - 2, 0.22, 2.9, 0.22, "#6b4428", "Wood")
	kit:box("LandingRail", sa + 3.7, 2.98 + landing, D - 2.3, 0.4, 0.35, 3.4, "#3b2718", "Wood")
	local slope = math.atan2(rise, run)
	local rail = kit:box("Banister", sa + 3.7, 2.8 + landing / 2 + rise / 2, D - 4 - steps * run / 2, 0.4, 0.35, steps * run / math.cos(slope), "#3b2718", "Wood")
	rail.rx = -slope
	kit:box("NewelPost", sa + 3.7, 0.08, D - 4.2 - steps * run, 0.6, 4.4, 0.6, "#3b2718", "Wood", true)
	kit:ball("NewelKnob", sa + 3.7, 4.8, D - 4.2 - steps * run, 0.8, BRASS, "Metal")
	kit:box("RoomsDoorFrame", sa, 0.08 + landing, D - 0.65, 4.4, 6.6, 0.3, "#3b2718", "Wood")
	kit:box("RoomsDoor", sa, 0.08 + landing, D - 0.85, 3.7, 6.2, 0.15, HOLLOW_GREEN, "Wood")
	for q = 0, 1 do
		kit:box("RoomsDoorPanel", sa, 0.6 + landing + q * 2.8, D - 0.96, 2.6, 2.3, 0.08, "#2e5340", "Wood")
	end
	kit:ball("RoomsDoorKnob", sa + 1.45, 3 + landing, D - 1.05, 0.32, BRASS, "Metal")
	-- Photographs of the races along the right wall.
	for k, kind in { 1, 2, 3 } do
		oldPhoto(kit, 1, 11.3 + (k - 1) * 3.7, 5.8, 3.4, 2.8, kind)
	end
	-- Trunks and skis left by the door on the right, a brass umbrella stand.
	kit:box("Trunk", W / 2 - 4.4, 0.08, 7, 4, 2.4, 2.4, "#5a3a22", "Leather", true)
	for _, e in { -1.2, 1.2 } do
		kit:box("TrunkStrap", W / 2 - 4.4 + e, 0.06, 7, 0.35, 2.5, 2.5, BRASS, "Metal")
	end
	kit:box("SmallTrunk", W / 2 - 4.7, 2.5, 7, 2.8, 1.6, 1.8, HOLLOW_RED, "Leather")
	kit:box("TrunkHandle", W / 2 - 4.7, 3.2, 5.98, 0.9, 0.3, 0.2, BRASS, "Metal")
	kit:pole("UmbrellaStand", 7, 0.08, 4.2, 2.4, 1.3, BRASS, "Metal", true)
	for k = 0, 2 do
		local u = kit:box("Umbrella", 6.7 + k * 0.3, 0.6, 4.2, 0.2, 3.6, 0.2, if k == 1 then HOLLOW_RED else "#2b2b2b", "Fabric")
		u.rz = (k - 1) * 0.12
	end
	ringLamp(kit, 0, 12, 7)
	plant(kit, 6.6, D - 2.4, 1.1)
	-- Two more club chairs across the hall from the fire, a chess game half played between them.
	local ga, gb = W / 2 - 14, 9.6
	kit:box("GameRug", ga, 0.12, gb, 11, 0.05, 7, HOLLOW_GREEN, "Fabric")
	kit:box("RugBorder", ga, 0.09, gb, 11.8, 0.04, 7.8, "#d9a35f", "Fabric")
	clubChair(kit, ga - 3.4, gb, 1, 0, "#5a2b1f")
	clubChair(kit, ga + 3.4, gb, -1, 0, "#5a2b1f")
	kit:legged("GameTable", ga, 0.08, gb, 2.5, 2.3, 2.5, "#4a2e1a", "Wood", true, "#3b2718", "Wood")
	kit:box("ChessBoard", ga, 2.38, gb, 1.9, 0.1, 1.9, "#f3ead6", "Wood")
	for k = 0, 7 do
		kit:box("ChessSquare", ga - 0.71 + (k % 4) * 0.475, 2.48, gb - 0.7 + math.floor(k / 4) * 0.95 + (k % 2) * 0.47, 0.46, 0.02, 0.46, "#3b2718", "Wood")
	end
	for k = 0, 6 do
		kit:pole("ChessPiece", ga + (kit:r(860 + k) - 0.5) * 1.5, 2.48, gb + (kit:r(870 + k) - 0.5) * 1.5, 0.35 + 0.25 * kit:r(880 + k), 0.2, if k % 2 == 0 then "#f3ead6" else "#2b1d14", "Wood")
	end
	kit:pole("FloorLampStem", ga, 0.08, gb + 4.6, 6, 0.24, BRASS, "Metal")
	kit:pole("FloorLampFoot", ga, 0.08, gb + 4.6, 0.25, 1.6, BRASS, "Metal")
	kit:pole("FloorLampShade", ga, 5.9, gb + 4.6, 1.5, 2.2, "#fff1cc", "Fabric")
end

-- The dining room: white cloths laid for a dinner, the long bar down the back with its bottles
-- and mirror, a sideboard, photographs.
FIT.lodgedine = function(kit)
	local W, D = kit.W, kit.D
	lodgeRoom(kit, "#6a3b34")
	local bl = math.min(W - 14, 26)
	kit:box("Bar", 0, 0.08, D - 7, bl, 3.34, 2.2, "#4a2e1a", "Wood", true)
	kit:box("BarTop", 0, 3.42, D - 7, bl + 0.6, 0.3, 2.8, "#2a1a10", "Marble")
	for k = 0, math.floor(bl / 3) - 1 do
		kit:box("BarPanel", -bl / 2 + 1.5 + k * 3, 0.9, D - 8.16, 2.4, 2, 0.12, "#6b4428", "Wood")
	end
	kit:rod("BarRail", 0, 0.65, D - 8.7, bl - 1, 0.22, BRASS, "Metal")
	kit:spot(3, D - 4.6, 0, -1, nil, "staff")
	for k = 0, 4 do
		stool(kit, -bl / 2 + 3 + k * (bl - 6) / 4, D - 10, "#6e2323")
	end
	-- The back bar: a mirror between two pillars, three shelves of bottles.
	kit:box("BarMirror", 0, 5, D - 0.7, bl - 6, 6, 0.12, "#b9cdd6", "Glass")
	for _, e in { -1, 1 } do
		kit:box("BarPillar", e * (bl / 2 - 2.4), 0.08, D - 1.1, 1, 11.6, 0.9, "#3b2718", "Wood")
	end
	kit:box("BarCornice", 0, 11.2, D - 1.1, bl - 3, 0.7, 1.1, "#3b2718", "Wood")
	local GLASS = { "#2e5d3a", "#7a3a1e", "#c9a227", "#3c4a6b", "#8e2f2f" }
	for row = 0, 2 do
		local y = 4.4 + row * 2.1
		kit:box("BottleShelf", 0, y, D - 1.3, bl - 6, 0.18, 1.1, "#6b4428", "Wood")
		local n = math.max(2, math.floor((bl - 7) / 1.1))
		local half = math.max(0.5, (bl - 8) / 2)
		for k = 0, n - 1 do
			local a = -half + k * 2 * half / (n - 1)
			local c = GLASS[1 + (k * 2 + row) % #GLASS]
			kit:pole("Bottle", a, y + 0.18, D - 1.3, 0.95, 0.42, c, "Glass")
			kit:pole("BottleNeck", a, y + 1.13, D - 1.3, 0.4, 0.18, c, "Glass")
		end
	end
	for k = 0, 3 do
		kit:pole("BarGlass", -4.5 + k * 1, 3.72, D - 6.8, 0.6, 0.4, "#e3f2fd", "Glass").t = 0.4
	end
end

MORE.lodgedine = function(kit)
	local W = kit.W
	for i, s in { { -14, 9 }, { -5.5, 9.5 }, { 5.5, 9.5 }, { 14, 9 }, { -14, 16 }, { 14, 16 } } do
		local a, b = s[1] * math.min(1, (W - 8) / 38), s[2]
		cafeTable(kit, a, b, "#5a3a22", "#4a2e1a", true, 3)
		-- The cloth hangs over the edge, a plate and cutlery at each place, a candle, a folded napkin.
		kit:pole("TableCloth", a, 2.2, b, 0.55, 3.35, "#fbf7ee", "Fabric")
		for k = 0, 2 do
			local t = k / 3 * math.pi * 2 + math.pi / 4
			local pa, pb = a + math.cos(t) * 1.05, b + math.sin(t) * 1.05
			kit:pole("DinnerPlate", pa, 2.75, pb, 0.06, 0.85, "#ffffff")
			kit:pole("PlateRim", pa, 2.8, pb, 0.03, 0.6, "#d8dee3")
			kit:pole("WineGlass", pa + 0.35, 2.75, pb - 0.45, 0.55, 0.28, "#e3f2fd", "Glass").t = 0.35
		end
		kit:pole("CandleStick", a, 2.75, b, 0.5, 0.3, BRASS, "Metal")
		kit:pole("Candle", a, 3.25, b, 0.7, 0.2, "#fff8e7")
		kit:ball("CandleGlow", a, 4.1, b, 0.22, "#ffd36b", "Neon")
		if i == 1 then
			-- (One table kept for a guest who never came down: his card on it.)
			local card = kit:box("ReservedCard", a + 0.9, 4.5, b, 2, 0.85, 0.08, HOLLOW_GREEN)
			kit:pole("CardStand", a + 0.9, 2.75, b + 0.02, 1.75, 0.12, BRASS, "Metal")
			card.text, card.tc, card.font = "MR VALE", "#ffe7a6", "LuckiestGuy"
		end
	end
	for k, kind in { 3, 1, 2 } do
		oldPhoto(kit, -1, 11.3 + (k - 1) * 3.7, 5.8, 3.4, 2.8, kind)
	end
	kit:box("Sideboard", W / 2 - 1.7, 0.08, 14.5, 2.2, 3.2, 8, "#4a2e1a", "Wood", true)
	kit:box("SideboardTop", W / 2 - 1.7, 3.28, 14.5, 2.5, 0.25, 8.4, "#2a1a10", "Marble")
	for k = 0, 2 do
		kit:box("SideboardDoor", W / 2 - 2.84, 0.6, 12 + k * 2.5, 0.08, 2.2, 2, "#6b4428", "Wood")
		kit:ball("SideboardKnob", W / 2 - 2.95, 1.8, 12.7 + k * 2.5, 0.2, BRASS, "Metal")
	end
	kit:pole("SoupTureen", W / 2 - 1.7, 3.53, 13, 1.1, 1.5, "#f3ead6")
	kit:ball("TureenLid", W / 2 - 1.7, 4.7, 13, 1.1, "#f3ead6")
	kit:ball("TureenKnob", W / 2 - 1.7, 5.3, 13, 0.3, BRASS, "Metal")
	for k = 0, 2 do
		kit:pole("PlateStack", W / 2 - 1.7, 3.53, 15.6 + k * 1.1, 0.5 + 0.2 * (k % 2), 0.95, "#ffffff")
	end
	ringLamp(kit, -W / 5, 12, 5)
	ringLamp(kit, W / 5, 12, 5)
end

-- The library and lounge: books to the ceiling with a ladder on a rail, reading tables with green
-- lamps, a globe, a chess game left half played, a fire.
FIT.lodgelibrary = function(kit)
	local W, D, H = kit.W, kit.D, kit.H
	lodgeRoom(kit, "#2f4a5a")
	local BOOKS = { "#7a1f1f", "#1f4e79", "#2f5d34", "#8a5a14", "#4a2a5a", "#3b2718", "#a8641e", "#24405e" }
	-- (Seven shelves; each bay's books stand in runs of three to a spine colour, a few lying flat.)
	local x0, x1 = -W / 2 + 2, W / 2 - 2
	local bays = math.floor((x1 - x0) / 5.4)
	local bw = (x1 - x0) / bays
	for k = 0, bays do
		kit:box("CaseUpright", x0 + k * bw, 0.08, D - 1.7, 0.35, H - 2.6, 1.9, "#4a2e1a", "Wood", true)
	end
	for row = 0, 6 do
		local y = 0.5 + row * 1.85
		kit:box("CaseShelf", 0, y, D - 1.7, x1 - x0, 0.2, 1.8, "#5a3a22", "Wood")
		if row < 6 then
			for k = 0, bays - 1 do
				local a = x0 + k * bw + 0.35
				for q = 0, 3 do
					local run = (bw - 0.9) / 4
					local key = 900 + row * 40 + k * 5 + q
					local h = 1.05 + 0.45 * kit:r(key)
					if kit:r(key + 7) < 0.12 then
						kit:box("BooksFlat", a + run * (q + 0.5), y + 0.2, D - 1.8, run * 0.9, 0.5, 1.1, BOOKS[1 + math.floor(kit:r(key + 3) * #BOOKS)], "Leather")
					else
						kit:box("Books", a + run * (q + 0.5), y + 0.2, D - 1.8, run - 0.06, h, 1.1, BOOKS[1 + math.floor(kit:r(key + 3) * #BOOKS)], "Leather")
						kit:box("BookBand", a + run * (q + 0.5), y + 0.2 + h * 0.72, D - 2.37, run - 0.1, 0.09, 0.04, "#e0c27a")
					end
				end
			end
		end
	end
	kit:box("CaseCornice", 0, H - 2.7, D - 1.8, x1 - x0 + 0.6, 0.6, 2.2, "#3b2718", "Wood")
	-- The ladder on its brass rail.
	kit:rod("LadderRail", 0, 10.6, D - 2.9, x1 - x0, 0.2, BRASS, "Metal")
	for _, e in { -0.9, 0.9 } do
		local rail = kit:box("LadderSide", 7 + e, 0.2, D - 4.1, 0.22, 10.8, 0.35, "#8a5a33", "Wood")
		rail.rx = 0.2
	end
	for k = 0, 7 do
		kit:box("LadderRung", 7, 1.3 + k * 1.25, D - 5 + k * 0.255, 1.8, 0.16, 0.3, "#8a5a33", "Wood")
	end
	fireplace(kit, 1, 14, 6)
	clubChair(kit, W / 2 - 9, 11, 1, 0, "#23402f")
	clubChair(kit, W / 2 - 9, 17, 1, 0, "#23402f")
	kit:box("FireRug", W / 2 - 8, 0.12, 14, 8, 0.05, 11, "#6e2323", "Fabric")
	kit:box("RugBorder", W / 2 - 8, 0.09, 14, 8.8, 0.04, 11.8, "#d9a35f", "Fabric")
end

MORE.lodgelibrary = function(kit)
	local W, D = kit.W, kit.D
	-- Two reading tables, each with a green lamp and open books.
	for i, b in { 9.5, 18 } do
		local a = -W / 2 + 13
		kit:legged("ReadingTable", a, 0.08, b, 8, 3, 3.4, "#5a3a22", "Wood", true, "#3b2718", "Wood")
		kit:pole("ReadingLampStem", a, 3.08, b, 1.2, 0.2, BRASS, "Metal")
		kit:rod("ReadingLampShade", a, 4.5, b, 2, 0.75, "#2e7d4f", "Glass")
		kit:rod("ReadingLampGlow", a, 4.22, b, 1.7, 0.3, "#fff1cc", "Neon")
		for _, e in { -1, 1 } do
			for _, pg in { -1, 1 } do
				local page = kit:box("OpenBook", a + e * 2.4 + pg * 0.42, 3.12, b - 0.5, 0.84, 0.1, 1.2, "#f3ead6")
				page.rz = pg * 0.12
			end
			kit:chair("ReadingChair", a + e * 2.4, 0.08, b - 3, 1.7, 1.75, 1.7, "#4a2e1a", "Wood", true, 0, 1)
			if e == (if i == 1 then 1 else -1) then
				kit:spot(a + e * 2.4, b - 3, 0, 1, 1.85)
			end
		end
	end
	-- The globe in its stand.
	local ga, gb = -W / 2 + 4, 12.5
	for k = 0, 2 do
		local t = k / 3 * math.pi * 2
		local leg = kit:box("GlobeLeg", ga + math.cos(t) * 0.8, 0.08, gb + math.sin(t) * 0.8, 0.25, 2.4, 0.25, "#4a2e1a", "Wood")
		leg.rz = math.cos(t) * 0.25
		leg.rx = -math.sin(t) * 0.25
	end
	kit:pole("GlobeRing", ga, 3.4, gb, 0.2, 3.4, BRASS, "Metal")
	kit:ball("Globe", ga, 3.6, gb, 2.8, "#4a7f9c", "SmoothPlastic")
	for k, l in { { 0.7, 0.5, -0.9 }, { -0.8, 0.2, -0.8 }, { 0.1, 1, 0.5 }, { 0.9, -0.3, 0.5 } } do
		kit:ball("GlobeLand", ga + l[1] * 0.85, 3.6 + l[2] * 0.85, gb + l[3] * 0.85, 0.95 + (k % 2) * 0.25, "#b99a5b", "SmoothPlastic")
	end
	-- A chess game by the window, half played.
	local ta, tb = 5, 7
	kit:legged("ChessTable", ta, 0.08, tb, 3, 2.7, 3, "#5a3a22", "Wood", true, "#3b2718", "Wood")
	for r = 0, 3 do
		for c = 0, 3 do
			if (r + c) % 2 == 0 then
				kit:box("ChessSquare", ta - 0.9 + c * 0.6, 2.78, tb - 0.9 + r * 0.6, 0.6, 0.03, 0.6, "#f3ead6")
			end
		end
	end
	for k, q in { { -0.9, -0.9, 0.7 }, { 0.3, -0.9, 0.5 }, { -0.3, -0.3, 0.4 }, { 0.9, 0.3, 0.45 }, { 0.3, 0.9, 0.75 }, { -0.9, 0.9, 0.5 } } do
		local c = if k <= 3 then "#f3ead6" else "#2a1a10"
		kit:pole("ChessPiece", ta + q[1], 2.81, tb + q[2], q[3], 0.24, c)
		kit:ball("ChessHead", ta + q[1], 2.81 + q[3], tb + q[2], 0.26, c)
	end
	kit:chair("ChessChair", ta - 3, 0.08, tb, 1.8, 1.8, 1.8, "#23402f", "Leather", true, 1, 0)
	kit:chair("ChessChair", ta + 3, 0.08, tb, 1.8, 1.8, 1.8, "#23402f", "Leather", true, -1, 0)
	kit:spot(ta - 3, tb, 1, 0, 1.9)
	for k, kind in { 2, 1, 3 } do
		oldPhoto(kit, -1, 11.3 + (k - 1) * 3.7, 5.8, 3.4, 2.8, kind)
	end
	ringLamp(kit, 0, 14, 5.5)
	plant(kit, -W / 2 + 2.6, D - 6.5, 1)
end

-- Rescue Hut 7: the radio desk with its map of the ridge, bunks for the crew, stretchers and rope
-- on the walls, a wood stove, a box of lost gloves.
FIT.rescuehut = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#8f6a46")
	-- The radio desk against the back wall: two sets with dials, a microphone, a lamp, the log.
	kit:desk("RadioDesk", 5, 0.08, D - 3.4, 11, 3.3, 3, "#6b4428", "Wood", true, -1)
	for k, a in { 2.4, 6 } do
		kit:box("RadioSet", a, 3.38, D - 2.7, 3, 1.9, 1.3, "#3a4a3f", "Metal")
		kit:box("RadioFace", a, 3.55, D - 3.38, 2.7, 1.5, 0.06, "#263029", "Metal")
		for q = 0, 2 do
			local dial = kit:rod("RadioDial", a - 0.85 + q * 0.6, 3.95, D - 3.45, 0.1, 0.42, "#d8dee3", "Metal")
			dial.ry = HALF_PI
		end
		kit:box("RadioMeter", a + 0.7, 4.35, D - 3.44, 0.9, 0.5, 0.05, "#fff1cc", "Neon")
		local bulb = kit:ball("RadioLamp", a - 0.9 + k * 0.3, 4.65, D - 3.44, 0.2, if k == 1 then "#ff5252" else "#69f0ae", "Neon")
		bulb.m = "Neon"
	end
	kit:pole("MicFoot", 4.3, 3.38, D - 4, 0.12, 0.7, "#2b2b2b", "Metal")
	kit:pole("MicStem", 4.3, 3.5, D - 4, 0.8, 0.1, "#9e9e9e", "Metal")
	kit:ball("Mic", 4.3, 4.45, D - 4, 0.42, "#2b2b2b", "Metal")
	kit:box("LogBook", 8.3, 3.38, D - 3.7, 1.7, 0.18, 1.2, "#b3261e", "Leather")
	kit:chair("RadioChair", 4.4, 0.08, D - 6.6, 1.9, 1.9, 1.9, "#3a4a3f", "Fabric", true, 0, 1)
	kit:spot(4.4, D - 6.6, 0, 1, 2, "staff")
	-- The ridge map over it, the runs and the hut marked with pins.
	kit:box("RidgeMapFrame", 5, 6.4, D - 0.7, 11, 5.6, 0.25, DARK_BEAM, "Wood")
	kit:box("RidgeMap", 5, 6.7, D - 0.9, 10.4, 5, 0.06, "#dfe8ec")
	for k, q in { { -3.4, 1.9 }, { -0.4, 2.7 }, { 3, 2.1 } } do
		local pk = kit:box("MapPeak", 5 + q[1], 7 + 0.4, D - 0.95 - k * 0.01, q[2], q[2], 0.03, if k == 2 then "#7d93a5" else "#98aab8")
		pk.rz = math.pi / 4
	end
	kit:box("MapValley", 5, 6.7, D - 1, 10.4, 1.7, 0.03, "#c5d6cf")
	for k, q in { { -2.6, 8.2, "#c62828" }, { 0.8, 9.6, "#1e88e5" }, { 3.4, 8.7, "#c62828" }, { -0.6, 7.4, "#2e7d32" } } :: { { any } } do
		kit:ball("MapPin", 5 + q[1], q[2], D - 1.05, 0.32, q[3], "SmoothPlastic")
	end
	-- Bunks along the left wall, two high, blankets folded back.
	for i, b in { 10.5, 19.5 } do
		local a = -W / 2 + 3
		for _, e in { -1, 1 } do
			for _, f in { -3.4, 3.4 } do
				kit:box("BunkPost", a + e * 1.7, 0.08, b + f, 0.35, 8, 0.35, DARK_BEAM, "Wood", e == 1)
			end
		end
		for lv = 0, 1 do
			local y = 1.4 + lv * 4
			kit:box("BunkBoard", a, y, b, 3.4, 0.4, 6.8, PINE_WOOD, "WoodPlanks", lv == 0)
			kit:box("Mattress", a, y + 0.4, b, 3, 0.5, 6.4, "#f3ead6", "Fabric")
			kit:box("Blanket", a, y + 0.6, b - 1.05, 3.1, 0.4, 4.5, if (i + lv) % 2 == 0 then "#b3261e" else "#2f4a5a", "Fabric")
			kit:box("BlanketStripe", a, y + 1, b + 0.6, 3.12, 0.04, 0.5, "#f3ead6", "Fabric")
			kit:box("Pillow", a, y + 0.9, b + 2.4, 2.2, 0.45, 1.2, "#ffffff", "Fabric")
		end
		for q = 0, 5 do
			kit:box("BunkRung", a + 1.94, 1.2 + q * 1.1, b - 2.6, 0.14, 0.18, 1.9, PINE_WOOD, "Wood")
		end
		-- (The ladder's other rail: its rungs run from this to the bunk's post.)
		kit:box("BunkRail", a + 1.8, 0.08, b - 1.8, 0.2, 8, 0.3, DARK_BEAM, "Wood")
	end
end

MORE.rescuehut = function(kit)
	local W, D = kit.W, kit.D
	-- The stove by the right wall, its flue up through the roof, a kettle on it, wet gloves on a line.
	local sa, sb = W / 2 - 4, 19
	kit:box("StoveHearth", sa, 0.08, sb, 5, 0.25, 5, "#8a8c91", "Slate")
	for _, e in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		kit:box("StoveLeg", sa + e[1] * 1.1, 0.33, sb + e[2] * 1.1, 0.3, 0.7, 0.3, "#22262b", "Metal")
	end
	kit:box("Stove", sa, 1.03, sb, 2.8, 2.9, 2.8, "#2b2f33", "Metal", true)
	kit:box("StoveTop", sa, 3.93, sb, 3.1, 0.25, 3.1, "#22262b", "Metal")
	kit:box("StoveDoor", sa - 1.44, 1.6, sb, 0.1, 1.6, 1.7, "#3a3f45", "Metal")
	local glow = kit:box("StoveFire", sa - 1.5, 1.85, sb, 0.06, 1, 1.1, "#ff8f3a", "Neon")
	glow.light = { range = 14, brightness = 1, colour = "#ffb067" }
	kit:pole("StoveFlue", sa + 0.5, 4.18, sb, kit.H - 4.4, 0.8, "#22262b", "Metal")
	kit:pole("Kettle", sa - 0.6, 4.18, sb - 0.5, 0.9, 1.1, "#b3261e", "Metal")
	kit:ball("KettleLid", sa - 0.6, 5.1, sb - 0.5, 0.35, "#22262b", "Metal")
	-- Stretchers up on the right wall, coils of rope on pegs, a first-aid board.
	for k = 0, 1 do
		local y = 8.4 + k * 2.2
		for _, e in { -1, 1 } do
			kit:box("StretcherPole", W / 2 - 0.9 - e * 0.02, y + 0.9 + e * 0.8, 11, 0.2, 0.2, 8.4, "#c98a4b", "Wood")
		end
		kit:box("StretcherBed", W / 2 - 0.85, y + 0.25, 11, 0.12, 1.5, 6.6, "#d9562b", "Fabric")
		for _, e in { -1.8, 1.8 } do
			kit:box("StretcherStrap", W / 2 - 0.95, y + 0.2, 11 + e, 0.08, 1.6, 0.4, "#22262b", "Fabric")
		end
	end
	for k = 0, 3 do
		local c = ({ "#d9562b", "#1e88e5", "#43a047", "#fdd835" })[k + 1]
		kit:box("RopePeg", W / 2 - 0.8, 6.6, 6 + k * 2.4, 0.8, 0.2, 0.2, DARK_BEAM, "Wood")
		for q = 0, 1 do
			local coil = kit:rod("RopeCoil", W / 2 - 0.75 - q * 0.25, 5.4, 6 + k * 2.4, 0.22, 2 - q * 0.5, c, "Fabric")
			coil.m = "Fabric"
		end
		kit:rod("RopeHeart", W / 2 - 1.15, 5.4, 6 + k * 2.4, 0.1, 0.7, "#ece4d4", "SmoothPlastic")
	end
	local aid = kit:box("AidBoard", -6, 7.6, D - 0.7, 6.4, 3.4, 0.2, "#1b6e43")
	aid.text, aid.tc, aid.font = "RADIO CHANNEL 7", "#ffffff", "LuckiestGuy"
	-- The first-aid shelf under it: green boxes with a white cross, rolled blankets.
	kit:box("AidShelf", -6, 3.6, D - 1.4, 8, 0.25, 1.6, PINE_WOOD, "Wood")
	for k = 0, 2 do
		local a = -8.6 + k * 2
		kit:box("AidBox", a, 3.85, D - 1.4, 1.6, 1.3, 1.1, "#1b6e43", "SmoothPlastic")
		kit:box("AidCross", a, 4.35, D - 1.98, 0.8, 0.26, 0.05, "#ffffff")
		kit:box("AidCross", a, 4.08, D - 1.98, 0.26, 0.8, 0.05, "#ffffff")
	end
	for k = 0, 1 do
		kit:rod("RolledBlanket", -3.2, 4.3 + k * 0.85, D - 1.4, 1.7, 0.9, if k == 0 then "#b3261e" else "#2f4a5a", "Fabric")
	end
	-- The lost box by the door: odd gloves, a scarf, one ski.
	kit:crate(kit:box("LostBox", -6.4, 0.08, 5.4, 3.4, 2, 2.4, PINE_WOOD, "WoodPlanks", true))
	local lost = kit:box("LostSign", -6.4, 0.6, 6.88, 2.8, 0.9, 0.08, "#7a1f1f")
	-- (Its words to the room, not the window.)
	lost.ry = math.pi
	lost.text, lost.tc, lost.font = "LOST GLOVES", "#ffe9b0", "LuckiestGuy"
	for k = 0, 4 do
		local g = kit:box("LostGlove", -7.5 + k * 0.55, 1.9, 5 + (k % 2) * 0.8, 0.5, 0.9, 0.3, SKI[k + 1], "Fabric")
		g.rz = (k - 2) * 0.2
	end
	kit:legged("MapTable", -1.5, 0.08, 12.5, 5, 2.8, 3.2, "#6b4428", "Wood", true, DARK_BEAM, "Wood")
	kit:box("TableMap", -1.5, 2.9, 12.5, 3.8, 0.04, 2.4, "#e6efe6")
	kit:box("MapRoute", -1.9, 2.95, 12.5, 2.2, 0.02, 0.12, "#c62828").ry = 0.5
	kit:pole("Mug", 0.5, 2.88, 13.4, 0.6, 0.5, "#b3261e")
	kit:box("Compass", -3.2, 2.94, 11.6, 0.5, 0.12, 0.5, BRASS, "Metal")
	pendant(kit, -1.5, 12.5, "#b3261e", 3.6)
	pendant(kit, 5, D - 7, "#b3261e", 3.6)
end

-- Steamvale's bathhouse: lockers, towels rolled on shelves, slatted benches, a tub of ladles and
-- birch, robes on hooks, misty blue tiles.
FIT.bathhouse = function(kit)
	local W, D = kit.W, kit.D
	-- (Tiles, not planks: pale stone with a band of teal.)
	for i = 0, math.floor((W - 2) / 4) - 1 do
		for j = 0, 6 do
			if (i + j) % 2 == 0 then
				kit:box("BathTile", -W / 2 + 3 + i * 4, 0.08, 2.6 + j * 4, 3.96, 0.03, 3.96, "#a9cdd0", "SmoothPlastic")
			end
		end
	end
	for _, s in { -1, 1 } do
		kit:box("TileWall", s * (W / 2 - 0.38), 0.08, D / 2 + 0.5, 0.1, 5, D - 1.6, "#8fc3c6", "SmoothPlastic")
		kit:box("TileBand", s * (W / 2 - 0.42), 5.08, D / 2 + 0.5, 0.16, 0.5, D - 1.6, "#1f6f78", "SmoothPlastic")
	end
	kit:box("TileBack", 0, 0.08, D - 0.46, W - 0.8, 5, 0.1, "#8fc3c6", "SmoothPlastic")
	kit:box("TileBackBand", 0, 5.08, D - 0.5, W - 0.8, 0.5, 0.14, "#1f6f78", "SmoothPlastic")
	-- The towel counter at the back, rolled towels on the shelves behind.
	counter(kit, 3, D - 7, 14, "#e9f3f3", "#1f6f78")
	board(kit, 3, 11, 16, 2.4, "#1f5a62", "TOWELS  ROBES  TEA")
	for row = 0, 1 do
		kit:box("TowelShelf", 3, 6 + row * 2.2, D - 1.4, 14, 0.25, 1.7, PINE_WOOD, "Wood")
		for k = 0, 7 do
			for q = 0, 1 - (k % 2) do
				local roll = kit:rod("TowelRoll", -3 + k * 1.72, 6.75 + row * 2.2 + q * 0.0, D - 1.4 - q * 0.02, 1.4, 1, if (k + row) % 3 == 0 then "#f3a8a0" elseif (k + row) % 3 == 1 then "#ffffff" else "#9fd6d2", "Fabric")
				roll.ry = HALF_PI
				break
			end
		end
	end
	kit:pole("TeaUrn", 8, 3.7, D - 6.8, 1.8, 1.3, "#b8733a", "Metal")
	kit:box("TeaTap", 8, 4, D - 7.6, 0.2, 0.3, 0.4, BRASS, "Metal")
	for k = 0, 2 do
		kit:pole("TeaCup", 5.6 + k * 0.7, 3.7, D - 7.2, 0.45, 0.45, "#ffffff")
	end
	-- Lockers down the left wall: teal doors with vents and numbered plates.
	for k = 0, 6 do
		local b = 7.4 + k * 2.5
		kit:box("Locker", -W / 2 + 1.7, 0.08, b, 2, 7, 2.4, "#2a7a82", "Metal", true)
		kit:box("LockerDoor", -W / 2 + 2.74, 0.4, b, 0.08, 6.4, 2.1, "#3a929a", "Metal")
		for q = 0, 2 do
			kit:box("LockerVent", -W / 2 + 2.8, 5.4 + q * 0.35, b, 0.05, 0.12, 1.2, "#1b565c", "Metal")
		end
		kit:box("LockerHandle", -W / 2 + 2.85, 3.2, b + 0.75, 0.14, 0.8, 0.16, BRASS, "Metal")
	end
end

MORE.bathhouse = function(kit)
	local W, D = kit.W, kit.D
	-- Slatted benches before the lockers and by them (the way in from the door stays clear).
	for _, s in { { -W / 2 + 6.2, 15 }, { -7.5, 13 } } do
		for k = 0, 3 do
			kit:box("BenchSlat", s[1] - 0.9 + k * 0.6, 1.7, s[2], 0.5, 0.2, 9, PINE_WOOD, "Wood", k == 1)
		end
		for _, e in { -3.8, 0, 3.8 } do
			kit:box("BenchFrame", s[1], 0.08, s[2] + e, 2.2, 1.62, 0.35, DARK_BEAM, "Wood")
		end
		kit:spot(s[1], s[2] - 2, 1, 0, 1.95)
		kit:box("FoldedTowel", s[1], 1.9, s[2] + 2.4, 1.3, 0.4, 1, "#ffffff", "Fabric")
		kit:box("FoldedTowel", s[1], 2.3, s[2] + 2.4, 1.2, 0.35, 0.9, "#f3a8a0", "Fabric")
	end
	-- Robes on hooks along the right wall, wooden clogs under them.
	kit:box("HookRail", W / 2 - 0.7, 7.6, 13, 0.3, 0.5, 12, DARK_BEAM, "Wood")
	for k = 0, 4 do
		local b = 8.2 + k * 2.4
		local c = if k % 2 == 0 then "#ffffff" else "#9fd6d2"
		kit:box("Robe", W / 2 - 1.1, 3, b, 0.6, 4.6, 1.5, c, "Fabric")
		kit:box("RobeSleeve", W / 2 - 1.2, 4.6, b - 0.9, 0.5, 2.6, 0.45, c, "Fabric")
		kit:box("RobeSleeve", W / 2 - 1.2, 4.6, b + 0.9, 0.5, 2.6, 0.45, c, "Fabric")
		kit:box("RobeBelt", W / 2 - 1.45, 5, b, 0.08, 0.3, 1.55, "#1f6f78", "Fabric")
		for _, e in { -0.4, 0.4 } do
			kit:box("Clog", W / 2 - 1.6, 0.08, b + e, 1.2, 0.4, 0.5, "#c98a4b", "Wood")
		end
	end
	-- A cedar plunge tub, full, a ladle on its rim.
	local ta, tb = W / 2 - 8, 8.6
	kit:pole("PlungeTub", ta, 0.08, tb, 3, 5, "#a8703f", "WoodPlanks", true)
	kit:pole("TubHoop", ta, 0.6, tb, 0.25, 5.1, "#6d6f73", "Metal")
	kit:pole("TubHoop", ta, 2.2, tb, 0.25, 5.1, "#6d6f73", "Metal")
	kit:pole("TubWater", ta, 3.02, tb, 0.1, 4.4, "#5cc6cf", "Glass")
	kit:rod("Ladle", ta + 1.6, 3.35, tb - 1.6, 2.2, 0.16, PINE_WOOD, "Wood").ry = 0.7
	kit:pole("LadleCup", ta + 0.7, 3.2, tb - 0.9, 0.4, 0.6, PINE_WOOD, "Wood")
	plant(kit, 10, 3.4, 0.9)
	for k = 0, 2 do
		pendant(kit, -W / 3 + k * W / 3, 13, "#1f6f78", 3)
	end
	local rule = kit:box("PoolRules", -W / 2 + 0.6, 9.2, D - 6, 7, 2.4, 0.12, "#1f5a62")
	rule.ry = -HALF_PI
	rule.text, rule.tc, rule.font = "THE POOLS ARE HOT", "#ffffff", "LuckiestGuy"
end

-- The Summit Cafe: a coffee bar under the peak's name, a tall cake case, window tables, a round
-- fire in the middle of the room, a map of the mountain and its runs.
FIT.summitcafe = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#a98258")
	local cl = 17
	counter(kit, -5, D - 6.5, cl, "#5a3a22", "#1f5f8b")
	-- The coffee machine: a steel body, three heads, a rail of cups warming on top.
	kit:box("CoffeeMachine", -9, 3.7, D - 6.2, 4.2, 2.2, 1.8, "#c4ccd2", "Metal")
	kit:box("CoffeeMachineFace", -9, 4.3, D - 7.14, 3.8, 1, 0.08, "#c8322b", "Metal")
	for k = -1, 1 do
		kit:pole("CoffeeHead", -9 + k * 1.2, 3.95, D - 7.35, 0.35, 0.5, "#2b2f33", "Metal")
		kit:pole("CoffeeCup", -9 + k * 1.2, 3.7, D - 7.4, 0.32, 0.4, "#ffffff")
	end
	for k = 0, 5 do
		kit:pole("CupOnTop", -10.6 + k * 0.64, 5.9, D - 6.2, 0.45, 0.5, if k % 2 == 0 then "#ffffff" else "#1f5f8b")
	end
	-- The cake case: glass, three shelves of cakes.
	kit:box("CakeCase", -1.95, 3.7, D - 6.4, 4.6, 3, 1.9, "#cfe6ee", "Glass").t = 0.7
	kit:box("CakeCaseTop", -1.95, 6.7, D - 6.4, 4.8, 0.2, 2.1, DARK_BEAM, "Wood")
	local CAKE = { "#5a3420", "#f6d7dc", "#f2c45a", "#fff6e6", "#8e2f2f" }
	for row = 0, 1 do
		kit:box("CakeShelf", -1.95, 3.85 + row * 1.45, D - 6.4, 4.3, 0.08, 1.6, "#e3eef2", "SmoothPlastic")
		for k = 0, 3 do
			local a = -3.55 + k * 1.07
			local c = CAKE[(k + row * 2) % #CAKE + 1]
			kit:pole("Cake", a, 3.95 + row * 1.45, D - 6.4, 0.6, 0.9, c)
			kit:pole("CakeCream", a, 4.55 + row * 1.45, D - 6.4, 0.12, 0.94, "#fffaf0")
			kit:ball("CakeCherry", a, 4.75 + row * 1.45, D - 6.4, 0.2, "#c62828")
		end
	end
	board(kit, -5, 9.8, cl - 1, 3.2, "#1d3d57", "COFFEE  COCOA  CAKE")
	shelves(kit, "back", -5 - cl / 2 + 1, -5 + cl / 2 - 1, 2, "#6b4428", function(k2, a, y, b, i)
		if i % 3 == 0 then
			k2:box("CoffeeBag", a, y, b, 0.9, 1.3, 0.6, "#5a3a22", "Fabric")
			k2:box("CoffeeLabel", a, y + 0.35, b - 0.33, 0.6, 0.5, 0.04, "#f3ead6")
		elseif i % 3 == 1 then
			k2:pole("SyrupBottle", a, y, b, 1.1, 0.4, "#c98a2b", "Glass")
		else
			k2:pole("MugStack", a, y, b, 1.1, 0.6, "#ffffff")
		end
	end, 1.25)
	-- The fire in the middle: a stone ring, flames, a copper hood on a flue through the roof.
	local fa, fb = 8, 13.5
	kit:pole("FireRing", fa, 0.08, fb, 1.5, 6, "#8a8c91", "Slate", true)
	kit:pole("FireRingTop", fa, 1.58, fb, 0.25, 6.4, "#6b6d72", "Slate")
	kit:pole("FirePit", fa, 1.7, fb, 0.2, 4.6, "#2b2622", "Slate")
	for k = 0, 2 do
		local p = kit:rod("FireLog", fa, 2.15 + (k == 2 and 0.4 or 0), fb, 3, 0.55, "#5d4037", "Wood")
		p.ry = k * 1.1
	end
	for k = 0, 6 do
		local t = k / 7 * math.pi * 2
		local r = if k == 0 then 0 else 0.9
		local tall = 1.3 + kit:r(4100 + k) * 0.9
		local f = kit:box("Flame", fa + math.cos(t) * r, 1.95, fb + math.sin(t) * r, 0.6, tall, 0.6, if k % 2 == 0 then "#ff8a2a" else "#ff6f1a", "Neon")
		f.ry, f.t = t, 0.2
		local h = kit:box("FlameHeart", fa + math.cos(t) * r, 1.9, fb + math.sin(t) * r, 0.32, tall * 0.65, 0.32, "#ffd65a", "Neon")
		h.ry = t
		if k == 0 then
			h.light = { range = 18, brightness = 1.1, colour = "#ffb067" }
		end
	end
	kit:pole("FireHood", fa, 7, fb, 0.5, 5.2, "#b06a3b", "Metal")
	kit:pole("FireHood", fa, 7.5, fb, 0.9, 3.8, "#a86236", "Metal")
	kit:pole("FireHood", fa, 8.4, fb, 1.1, 2.4, "#9c5a31", "Metal")
	kit:pole("FireFlue", fa, 9.5, fb, kit.H - 9.7, 1.2, "#8d512c", "Metal")
	-- A curved bench round it on two sides, cushions.
	for _, e in { -1, 1 } do
		kit:legged("FireBench", fa + e * 5.2, 0.08, fb, 2, 1.9, 6, "#a0784f", "WoodPlanks", true, DARK_BEAM, "Wood")
		kit:box("BenchCushion", fa + e * 5.2, 1.98, fb, 1.8, 0.2, 5.6, if e < 0 then "#c8322b" else "#1f5f8b", "Fabric")
		kit:spot(fa + e * 5.2, fb - 1.5, -e, 0, 2.18)
	end
	kit:spot(-7, D - 4.4, 0, -1, nil, "staff")
end

MORE.summitcafe = function(kit)
	local W, D = kit.W, kit.D
	-- Tables along the window for the view, a mug and a slice on each.
	for i, a in { -16, -9, -2 } do
		cafeTable(kit, a, 6, "#8a5a33", "#6b4428", true, 3)
		kit:pole("CocoaMug", a - 0.5, 2.7, 6.1, 0.6, 0.5, if i % 2 == 0 then "#c8322b" else "#1f5f8b")
		kit:pole("Cocoa", a - 0.5, 3.24, 6.1, 0.08, 0.42, "#5d3a22")
		kit:pole("CakePlate", a + 0.55, 2.7, 5.8, 0.06, 0.9, "#ffffff")
		kit:box("CakeSlice", a + 0.55, 2.76, 5.8, 0.6, 0.4, 0.35, "#5a3420")
		kit:box("SliceCream", a + 0.55, 3.16, 5.8, 0.6, 0.08, 0.35, "#fffaf0")
	end
	-- The mountain's map on the right wall: the peak, and the three runs down it in their colours.
	local ma = W / 2 - 0.6
	kit:box("MapFrame", ma, 5.2, 17, 0.25, 6.6, 9.6, DARK_BEAM, "Wood")
	kit:box("MapSky", ma - 0.16, 5.5, 17, 0.06, 6, 9, "#a9d2ea")
	for k, m in { { 0, 5.6, "#8fa6b6" }, { -2.6, 3.6, "#a3b7c4" }, { 2.8, 3.8, "#a3b7c4" } } :: { { any } } do
		-- (Each peak a square on its corner, its foot behind the snowfield.)
		local pk = kit:box("MapPeak", ma - 0.18 - k * 0.01, 6.7 - m[2] / 2 + (if k == 1 then 2.3 else 1.2), 17 + m[1], 0.05, m[2] * 0.7, m[2] * 0.7, m[3])
		pk.rx = math.pi / 4
	end
	kit:box("MapSnow", ma - 0.24, 5.5, 17, 0.05, 1.7, 9, "#f4f7fa")
	for k, q in { { "#2e9e4f", 2.6, 1.6, 0.9 }, { "#2f7fe0", 0.9, 2.8, 0.5 }, { "#23262b", -0.8, 3.8, 0.35 } } :: { { any } } do
		local line = kit:box("MapRun", ma - 0.29 - k * 0.01, 6, 17 + q[2], 0.04, q[3], 0.22, q[1])
		line.rx = q[4]
		kit:ball("MapRunPin", ma - 0.34, 6, 17 + q[2] - math.sin(q[4]) * q[3] / 2, 0.4, q[1])
	end
	-- Old wooden skis crossed over the bar's end, a brass bell for whoever makes the first run.
	for _, e in { -1, 1 } do
		local s = kit:box("WallSki", 9.5, 7.6, D - 0.55 - (e + 1) * 0.06, 0.4, 7, 0.12, "#8a5a33", "Wood")
		s.rz = e * 0.5
	end
	kit:box("BellArm", 4.9, 8.2, D - 1.1, 0.3, 0.3, 1.4, DARK_BEAM, "Wood")
	kit:pole("Bell", 4.9, 6.9, D - 1.7, 0.9, 1, "#c9a227", "Metal")
	kit:pole("BellLip", 4.9, 6.8, D - 1.7, 0.18, 1.25, "#c9a227", "Metal")
	kit:ball("BellClapper", 4.9, 6.75, D - 1.7, 0.3, "#8d6e14", "Metal")
	poster(kit, -1, 16, 6.4, 3.4, 4.2, "#1d3d57", "TOP OF THE VALLEY")
	plant(kit, W / 2 - 2.2, 4.4, 1)
	plant(kit, -W / 2 + 2.2, D - 3, 0.9)
	for k = 0, 2 do
		pendant(kit, math.max(-16 + k * 7, 2 - W / 2 + k * 0.5), 6, "#1f5f8b", 3)
	end
end

-- Halfway Station's patrol room: the counter with its radio, lockers, a row of boot dryers, the
-- snow report, skis in racks, a sledge for the hurt.
FIT.halfway = function(kit)
	local W, D = kit.W, kit.D
	chaletRoom(kit, "#9a7550")
	counter(kit, 4, D - 6.5, 14, "#5a3a22", "#c8322b")
	kit:box("PatrolRadio", 0, 3.7, D - 6.2, 2.6, 1.5, 1.2, "#3a4a3f", "Metal")
	kit:box("RadioFace", 0, 3.9, D - 6.84, 2.3, 1.1, 0.06, "#263029", "Metal")
	kit:box("RadioMeter", -0.5, 4.4, D - 6.9, 0.8, 0.4, 0.04, "#fff1cc", "Neon")
	kit:ball("RadioLamp", 0.6, 4.5, D - 6.9, 0.18, "#69f0ae", "Neon")
	kit:pole("RadioAerial", 1, 5.2, D - 6, 2.4, 0.08, "#9e9e9e", "Metal")
	kit:pole("Thermos", 3, 3.7, D - 6.3, 1.4, 0.6, "#c8322b", "Metal")
	kit:pole("ThermosCup", 3, 5.1, D - 6.3, 0.3, 0.55, "#cfd8dc", "Metal")
	for k = 0, 2 do
		kit:box("PatrolLeaflet", 5 + k * 1.3, 3.7, D - 7.1, 0.9, 0.05, 1.2, ({ "#2e9e4f", "#2f7fe0", "#23262b" })[k + 1])
	end
	kit:spot(5, D - 4.4, 0, -1, nil, "staff")
	-- The snow report over the counter: a line for each run.
	board(kit, 4, 12, 15, 1.9, "#c8322b", "SNOW REPORT")
	kit:box("ReportFrame", 4, 6.1, D - 0.68, 15.4, 5.6, 0.2, DARK_BEAM, "Wood")
	for k, r in { { "BUNNY SLOPE", "#2e9e4f" }, { "EDELWEISS GLIDE", "#2f7fe0" }, { "DEVIL'S DROP", "#3a3f46" } } do
		local y = 9.9 - (k - 1) * 1.75
		kit:box("ReportDot", -2.4, y + 0.3, D - 0.86, 1, 1, 0.08, r[2])
		local name = kit:box("ReportName", 2.2, y, D - 0.86, 7.6, 1.55, 0.08, "#1d2b36")
		name.text, name.tc, name.font = r[1], "#ffffff", "LuckiestGuy"
		local open = kit:box("ReportOpen", 8.6, y, D - 0.86, 4.2, 1.55, 0.08, "#1b6e43")
		open.text, open.tc, open.font = "OPEN", "#ffffff", "LuckiestGuy"
	end
	skiRack(kit, 1, 5, 17, 5)
end

MORE.halfway = function(kit)
	local W, D = kit.W, kit.D
	-- Lockers along the left wall, a bench before them.
	for k = 0, 6 do
		local b = 5 + k * 1.9
		local c = if k % 2 == 0 then "#1f5f8b" else "#2a719f"
		kit:box("Locker", -W / 2 + 1.5, 0.08, b, 2, 7, 1.8, c, "Metal", true)
		kit:box("LockerDoor", -W / 2 + 2.54, 0.4, b, 0.08, 6.4, 1.6, "#3a86b8", "Metal")
		for q = 0, 2 do
			kit:box("LockerSlot", -W / 2 + 2.6, 5.6 + q * 0.3, b, 0.04, 0.12, 1, "#16405c", "Metal")
		end
		kit:box("LockerHandle", -W / 2 + 2.64, 3.4, b + 0.55, 0.12, 0.6, 0.14, "#e0e0e0", "Metal")
	end
	kit:legged("LockerBench", -W / 2 + 6, 0.08, 10.5, 1.8, 1.8, 10, "#a0784f", "WoodPlanks", true, DARK_BEAM, "Wood")
	kit:spot(-W / 2 + 6, 8, -1, 0, 1.88)
	-- Boot dryers on the back wall by the lockers: pegs with boots upside down.
	kit:box("DryerBoard", -11, 2.4, D - 0.8, 8, 4.4, 0.4, PINE_WOOD, "WoodPlanks")
	for row = 0, 1 do
		for k = 0, 3 do
			local a, y = -13.7 + k * 1.8, 3 + row * 2.1
			kit:rod("DryerPeg", a, y + 0.4, D - 1.3, 1, 0.2, "#9e9e9e", "Metal").ry = HALF_PI
			local c = SKI[(k * 2 + row) % #SKI + 1]
			kit:box("DryBoot", a, y + 0.4, D - 1.7, 0.75, 1.2, 0.8, c, "SmoothPlastic")
			kit:box("DryBootToe", a, y + 1.3, D - 1.95, 0.75, 0.5, 1.3, c, "SmoothPlastic")
			kit:box("DryBootBuckle", a, y + 0.8, D - 2.13, 0.6, 0.12, 0.06, "#e0e0e0", "Metal")
		end
	end
	-- The rescue sledge by the door: a red shell on runners, blankets strapped in, long handles.
	local sa, sb = 13.5, 22
	kit:box("SledgeShell", sa, 0.7, sb, 3, 0.9, 7.6, "#c8322b", "SmoothPlastic", true)
	kit:box("SledgeBlanket", sa, 1.55, sb + 0.3, 2.4, 0.5, 6, "#f3ead6", "Fabric")
	for _, e in { -1.6, 1.6 } do
		kit:box("SledgeStrap", sa, 1.62, sb + e, 2.6, 0.5, 0.35, "#22262b", "Fabric")
	end
	for _, e in { -1, 1 } do
		kit:box("SledgeRunner", sa + e * 1.2, 0.08, sb, 0.2, 0.6, 7, "#cfd8dc", "Metal")
		local h = kit:rod("SledgeHandle", sa + e * 0.9, 2.2, sb - 5, 3.4, 0.16, "#9e9e9e", "Metal")
		h.ry, h.rz = HALF_PI, 0.55
	end
	-- Red patrol jackets on pegs, a mountain clock.
	for k = 0, 2 do
		local b = 19.6 + k * 2
		kit:box("JacketPeg", -W / 2 + 0.8, 7.4, b, 0.8, 0.2, 0.2, DARK_BEAM, "Wood")
		kit:box("PatrolJacket", -W / 2 + 0.95, 4.4, b, 0.7, 3, 1.5, "#c62828", "Fabric")
		kit:box("JacketCross", -W / 2 + 1.33, 5.6, b, 0.06, 0.9, 0.28, "#ffffff")
		kit:box("JacketCross", -W / 2 + 1.33, 5.91, b, 0.06, 0.28, 0.9, "#ffffff")
	end
	poleBarrel(kit, W / 2 - 3, 19.5)
	plant(kit, -W / 2 + 2.4, D - 2.6, 0.8)
	for k = 0, 1 do
		pendant(kit, -W / 6 + k * W / 3, 11, "#c8322b", 3.2)
	end
end

-- The warm-up hut on Lake Glassmere's shore: a stove with benches round it, fish on the wall, a
-- soup counter, ice skates and augers, tyres with studs for the ice.
FIT.warmhut = function(kit)
	local D = kit.D
	chaletRoom(kit, "#9a7550")
	counter(kit, 3, D - 6.5, 12, "#5a3a22", "#1f4e79")
	board(kit, 3, 10.4, 14, 2.6, "#1f3b5a", "SOUP  COCOA  STUDS")
	kit:pole("SoupPot", 0.2, 3.7, D - 6.4, 1.5, 1.9, "#3a3f45", "Metal")
	kit:pole("Soup", 0.2, 5.15, D - 6.4, 0.08, 1.7, "#d9762b")
	kit:rod("SoupLadle", 0.6, 5.7, D - 6.7, 1.5, 0.14, "#bdbdbd", "Metal").rz = 1
	for k = 0, 3 do
		kit:pole("SoupBowl", 2.6 + k * 1, 3.7, D - 7, 0.45, 0.85, if k % 2 == 0 then "#f3ead6" else "#1f4e79")
	end
	shelves(kit, "back", -3, 9, 4, "#6b4428", function(k2, a, y, b, i)
		if i % 3 == 0 then
			k2:pole("SoupTin", a, y, b, 1, 0.75, "#c62828", "Metal")
			k2:pole("TinLabel", a, y + 0.25, b, 0.5, 0.78, "#f3ead6")
		elseif i % 3 == 1 then
			k2:box("CocoaBox", a, y, b, 0.8, 1.2, 0.7, "#5a3a22")
		else
			k2:pole("MugStack", a, y, b, 1.1, 0.6, "#1f4e79")
		end
	end, 1.3)
	-- The round stove in the middle, a bench on two sides.
	local sa, sb = -3, 12.5
	kit:pole("StoveHearth", sa, 0.08, sb, 0.25, 5.4, "#8a8c91", "Slate")
	kit:pole("PotStove", sa, 0.33, sb, 3.4, 2.4, "#2b2f33", "Metal", true)
	kit:pole("StoveBand", sa, 1.2, sb, 0.2, 2.5, "#4a4f55", "Metal")
	kit:pole("StoveLid", sa, 3.73, sb, 0.25, 2.7, "#22262b", "Metal")
	kit:pole("StoveFlue", sa, 3.98, sb, kit.H - 4.2, 0.8, "#22262b", "Metal")
	local glow = kit:box("StoveFire", sa, 1.6, sb - 1.2, 1.1, 0.9, 0.12, "#ff8f3a", "Neon")
	glow.light = { range = 14, brightness = 1, colour = "#ffb067" }
	for _, e in { -1, 1 } do
		kit:legged("WarmBench", sa + e * 5, 0.08, sb, 2, 1.9, 6.4, "#a0784f", "WoodPlanks", true, DARK_BEAM, "Wood")
		kit:spot(sa + e * 5, sb - 1.4, -e, 0, 2)
	end
end

MORE.warmhut = function(kit)
	local W, D = kit.W, kit.D
	-- The prize catch, mounted on a board on the left wall: a long pike, its fins and eye.
	local y, b = 8.6, 13
	kit:box("FishBoard", -W / 2 + 0.55, y - 1.4, b, 0.2, 2.8, 7.4, "#5a3a22", "Wood")
	-- (Its body is a run of balls, thick in the middle, the snout and the tail thin.)
	for k, r in { 0.55, 0.8, 1.05, 1.25, 1.35, 1.35, 1.25, 1.1, 0.9, 0.7 } do
		local fb = b - 2.7 + (k - 1) * 0.58
		kit:ball("PikeBody", -W / 2 + 0.85, y, fb, r, "#7d9c5a", "SmoothPlastic")
		kit:ball("PikeBelly", -W / 2 + 0.9, y - r * 0.16, fb, r * 0.86, "#e6dcae", "SmoothPlastic")
		if k > 2 and k % 2 == 0 then
			kit:ball("PikeStripe", -W / 2 + 0.95 + r * 0.32, y + r * 0.2, fb, 0.35, "#4a6338", "SmoothPlastic")
		end
	end
	for _, e in { -1, 1 } do
		local fin = kit:box("PikeTail", -W / 2 + 0.95, y - 0.4 + e * 0.45, b + 3, 0.16, 0.8, 0.9, "#5f7a4a", "SmoothPlastic")
		fin.rx = e * 0.5
	end
	kit:box("PikeFin", -W / 2 + 0.95, y + 0.45, b + 1.4, 0.12, 0.8, 1, "#4a6338", "SmoothPlastic")
	kit:ball("PikeEye", -W / 2 + 1.28, y + 0.2, b - 2.1, 0.24, "#fdd835", "SmoothPlastic")
	local plate = kit:box("FishPlate", -W / 2 + 0.72, y - 2.6, b, 6, 0.95, 0.1, "#1f3b5a")
	plate.ry = -HALF_PI
	plate.text, plate.tc, plate.font = "OLD WHISKERS 41 LB", "#ffe9b0", "LuckiestGuy"
	-- Ice augers and rods in a rack, skates on pegs along the right wall.
	kit:box("PegRail", W / 2 - 0.7, 7.2, 14, 0.3, 0.5, 13, DARK_BEAM, "Wood")
	for k = 0, 5 do
		local pb = 8.5 + k * 2.2
		kit:box("SkateBoot", W / 2 - 1.2, 5.4, pb, 0.9, 1.5, 0.8, if k % 2 == 0 then "#ffffff" else "#22262b", "Leather")
		kit:box("SkateToe", W / 2 - 1.5, 5.4, pb, 1.5, 0.7, 0.8, if k % 2 == 0 then "#ffffff" else "#22262b", "Leather")
		kit:box("SkateBlade", W / 2 - 1.4, 4.95, pb, 1.9, 0.35, 0.1, "#cfd8dc", "Metal")
		kit:box("SkateLace", W / 2 - 1.2, 6.9, pb, 0.08, 0.6, 0.08, "#e53935", "Fabric")
	end
	for k = 0, 1 do
		local a = W / 2 - 3 - k * 1.6
		kit:pole("AugerShaft", a, 0.4, D - 4.4, 6, 0.24, "#fdd835", "Metal")
		for q = 0, 4 do
			local blade = kit:pole("AugerBlade", a, 0.4 + q * 0.6, D - 4.4, 0.1, 1.1, "#9e9e9e", "Metal")
			blade.rz = HALF_PI + 0.25
		end
		kit:box("AugerHandle", a, 6.3, D - 4.4, 1.6, 0.25, 0.25, "#22262b", "Metal")
	end
	-- Studded tyres stacked by the door.
	for k = 0, 2 do
		local ta, tb = W / 2 - 4, 6
		kit:pole("IceTyre", ta, 0.08 + k * 1.1, tb, 1.05, 3, "#22262b", "Rubber", k == 0)
		kit:pole("TyreRim", ta, 0.1 + k * 1.1, tb, 1.07, 1.6, "#cfd8dc", "Metal")
		for q = 0, 9 do
			local t = q / 10 * math.pi * 2 + k * 0.3
			kit:ball("TyreStud", ta + math.cos(t) * 1.5, 0.6 + k * 1.1, tb + math.sin(t) * 1.5, 0.16, "#e0e0e0", "Metal")
		end
	end
	pendant(kit, 4, 11, "#1f4e79", 3.4)
	pendant(kit, -W / 2 + 6, 7, "#1f4e79", 3.4)
end

-- A tall tower's lobby: a security desk, a bank of lifts with call buttons and floor lights,
-- turnstiles before them, a waiting area with leather benches, the building's directory, a wall of
-- letterboxes, a big painting, plants and a chandelier.
FIT.lobby = function(kit)
	local W, D = kit.W, kit.D
	-- The runner from the door to the desk.
	kit:box("Runner", 0, 0.08, 9, 5, 0.04, 14, "#263238", "Fabric")
	-- The lifts on the back wall.
	local lifts = math.clamp(math.floor((W - 6) / 6), 1, 4)
	local span = lifts * 6
	for i = 0, lifts - 1 do
		local a = -span / 2 + 3 + i * 6
		kit:box("LiftFrame", a, 0, D - 0.7, 4.8, 8.6, 0.4, "#b0bec5", "Metal")
		kit:box("LiftDoor", a - 1.05, 0.1, D - 0.95, 2, 7.8, 0.12, "#cfd8dc", "Metal")
		kit:box("LiftDoor", a + 1.05, 0.1, D - 0.95, 2, 7.8, 0.12, "#cfd8dc", "Metal")
		kit:box("LiftLight", a, 9, D - 0.9, 2.2, 0.6, 0.1, if i % 2 == 0 then "#ffca28" else "#66bb6a", "Neon")
		if i < lifts - 1 then
			kit:box("CallPanel", a + 3, 3.6, D - 0.85, 0.5, 1.6, 0.1, "#90a4ae", "Metal")
			kit:ball("CallButton", a + 3, 4.8, D - 0.95, 0.3, "#fff176", "Neon")
			kit:ball("CallButton", a + 3, 4.2, D - 0.95, 0.3, "#fff176", "Neon")
		end
	end
	-- Turnstiles across the way to the lifts, with gaps to walk through.
	if W >= 30 then
		local tb = D - 9
		for i = -2, 2 do
			local a = i * 4
			kit:box("Turnstile", a, 0, tb, 0.8, 3.2, 2.6, "#455a64", "Metal", true)
			kit:box("TurnstileTop", a, 3.2, tb, 0.9, 0.15, 2.7, "#90a4ae", "Metal")
			kit:box("Reader", a, 3.35, tb - 0.6, 0.5, 0.1, 0.5, "#4fc3f7", "Neon")
			if i < 2 then
				kit:box("Flap", a + 1, 1.6, tb, 1.6, 1.4, 0.1, "#cfe6f2", "Glass").t = 0.5
			end
		end
	end
	-- The security desk to one side of the door, its screens and a lamp (an aisle 6 wide kept
	-- clear down the middle to the lifts, even in a narrow lobby).
	local da = math.min(-W / 2 + 7, -6.5)
	kit:box("Desk", da, 0, 13, 7, 3.6, 2.4, "#3e2723", "Wood", true)
	kit:box("DeskTop", da, 3.6, 13, 7.4, 0.3, 2.8, "#d7ccc8", "Marble")
	for i = 0, 1 do
		-- (Turned to the guard behind the desk.)
		kit:box("Screen", da - 1.6 + i * 2.2, 3.9, 13.6, 1.8, 1.2, 0.15, "#263238", "Metal")
		kit:box("ScreenGlow", da - 1.6 + i * 2.2, 4, 13.72, 1.6, 1, 0.05, "#80deea", "Neon")
	end
	kit:pole("LampStem", da + 2.8, 3.9, 12.8, 1.4, 0.15, "#c9a227", "Metal")
	kit:pole("LampShade", da + 2.8, 5.3, 12.8, 0.6, 1, "#fff3c4", "Neon")
	kit:box("Chair", da, 0, 15, 1.8, 2.2, 1.8, "#212121", "Leather", true)
	kit:box("ChairBack", da, 2.2, 15.8, 1.8, 2, 0.3, "#212121", "Leather")
	kit:spot(da, 15, 0, -1, 2.2, "staff")
	-- The waiting area: two benches face to face, a low table with magazines, a plant.
	local wa = math.max(W / 2 - 7, 6.5)
	for _, s in { -1, 1 } do
		kit:box("Bench", wa, 0, 11 + s * 3, 7, 1.8, 2.2, "#5d4037", "Leather", true)
		kit:box("BenchBack", wa, 1.8, 11 + s * 4, 7, 1.8, 0.5, "#5d4037", "Leather")
		if kit:r(30 + s) < 0.7 then
			kit:spot(wa + s * 1.5, 11 + s * 3.3, 0, -s, 1.8)
		end
	end
	kit:box("LowTable", wa, 0, 11, 3.6, 1.3, 2, "#eceff1", "Marble", true)
	kit:box("Magazines", wa - 0.6, 1.3, 11, 1.2, 0.15, 0.9, "#1e88e5")
	kit:box("Magazines", wa + 0.7, 1.3, 11.2, 1, 0.25, 0.8, "#e53935")
	plant(kit, W / 2 - 2.5, 4.5, 1.5)
	plant(kit, -W / 2 + 2.5, D - 3, 1.8)
end

MORE.lobby = function(kit)
	local W, D = kit.W, kit.D
	-- The directory on the side wall: the building's tenants, floor by floor.
	poster(kit, 1, D - 6, 4, 5, 5.6, "#263238")
	poster(kit, 1, D - 6, 9.7, 5, 1.2, "#263238", "DIRECTORY")
	for k = 0, 5 do
		kit:box("Plate", W / 2 - 0.52, 4.6 + k * 0.85, D - 6, 0.05, 0.5, 4, "#c9a227", "Metal")
	end
	-- Letterboxes on the other side wall.
	for r = 0, 3 do
		for c = 0, 3 do
			kit:box("Letterbox", -W / 2 + 0.55, 2.4 + r * 1.1, D - 13 + c * 1.5, 0.3, 0.9, 1.3, "#8d6e63", "Metal")
			kit:box("Slot", -W / 2 + 0.72, 2.75 + r * 1.1, D - 13 + c * 1.5, 0.05, 0.12, 0.8, "#212121")
		end
	end
	-- A big painting over the waiting area, and a chandelier in the middle.
	picture(kit, 0, 0, 10, 1, 8, 4.4, 300)
	kit:rod("Chain", 0, kit.H - 1.2, 12, 2.4, 0.1, "#c9a227", "Metal").rz = HALF_PI
	kit:pole("Chandelier", 0, kit.H - 3.6, 12, 1.2, 3.6, "#c9a227", "Metal")
	for k = 0, 5 do
		local ang = k / 6 * math.pi * 2
		kit:ball("Crystal", math.cos(ang) * 1.6, kit.H - 3.9, 12 + math.sin(ang) * 1.6, 0.6, "#fff8e1", "Neon")
	end
	-- A clock over the lifts.
	-- (A cylinder's axis is its own x: turned to run along b, its face looks out from the back wall.)
	local clock = kit:pole("LobbyClock", 0, 11, D - 0.75, 0.2, 2.2, "#fafafa")
	clock.rz, clock.ry = 0, HALF_PI
	kit:box("Hands", 0, 11.1, D - 0.9, 0.12, 0.8, 0.05, "#212121")
	kit:box("Hands", 0.25, 11.1, D - 0.9, 0.55, 0.12, 0.05, "#212121")
end

-- Is (a, b) clear of every solid piece, r studs round it?
local function clear(out: { Piece }, a: number, b: number, r: number): boolean
	for _, p in out do
		if p.solid and p.y - p.h / 2 < 5 then
			local hw, hd = p.w / 2, p.d / 2
			if p.ry or p.rz then
				local m = math.max(p.w, p.h, p.d) / 2
				hw, hd = m, m
			end
			if math.abs(a - p.u) < hw + r and math.abs(b - p.v) < hd + r then
				return false
			end
		end
	end
	return true
end

-- ---- Each business its own ----------------------------------------------------------------------
-- No two shops of a kind look the same inside (Kegan, 2026-12-15: "every business is unique"):
-- each has its own name over the back wall (in its shopfront sign's lettering), its own wall paint
-- and floor, often a feature wall in its own colour, and half of them are laid out the other way
-- round (mirrored across the door).

-- Paints a shop's walls lean towards, and its own colour (feature wall, name board, mat).
local TINTS = { "#f4d6c6", "#d9e8d0", "#d6e2f0", "#f3e7c4", "#e7d7ef", "#cfe7e4", "#f1d3dc", "#e9e2d3" }
local ACCENTS = { "#1f4d3a", "#7b1f1f", "#0d2a4a", "#3e2a5a", "#5a3a22", "#1d5b5e", "#6b2d3e", "#2f4858", "#8a5a14", "#33691e", "#4a148c", "#bf360c" }
local FLOORS = { "#8d6e63", "#a1887f", "#d7ccc8", "#cfc8bd", "#e0e0e0", "#6d4c41", "#bcaaa4", "#90a4ae" }

local function mix(a: string, b: string, t: number): string
	local function ch(h: string, i: number): number
		return tonumber(string.sub(h, i, i + 1), 16) :: number
	end
	local out = "#"
	for _, i in { 2, 4, 6 } do
		out ..= string.format("%02x", math.floor(ch(a, i) * (1 - t) + ch(b, i) * t + 0.5))
	end
	return out
end

-- The shops of Velora in 1955 (shared/PastRooms).
shared("PastRooms").add(Interiors.KINDS, FIT, MORE)

-- A business's own look inside: { wall, floor, accent, feature (a feature back wall), mirror }.
-- Kinds whose insides are a look of their own (the arcade's dark walls, the gallery's white cube,
-- the lobby) keep their walls.
local KEEP_WALLS = { games = true, vinyl = true, gallery = true, lobby = true }
function Interiors.look(kind: string, seed: number): { [string]: any }
	local info = Interiors.KINDS[kind]
	-- (The old town's shops too, shared/PastRooms: each kept as it was in 1955.)
	local keep = KEEP_WALLS[kind] == true or info.past == true
	local wall = if keep then info.wall else mix(info.wall, TINTS[1 + math.floor(hash(seed, 601) * #TINTS)], 0.35 + 0.3 * hash(seed, 602))
	-- (Peak Fuel's slate tiles keep their pale grey between them.)
	local floor = if keep or kind == "snowmart" or kind == "bathhouse" or hash(seed, 603) < 0.4 then info.floor else FLOORS[1 + math.floor(hash(seed, 604) * #FLOORS)]
	return {
		wall = wall,
		floor = floor,
		accent = ACCENTS[1 + math.floor(hash(seed, 605) * #ACCENTS)],
		feature = not keep and hash(seed, 606) < 0.45,
		mirror = kind ~= "lobby" and hash(seed, 607) < 0.5,
	}
end

-- sign: the shop's name and its shopfront sign's lettering ({ name, font, tc }), for the board
-- over its back wall (none for the cities' shops: their signs outside are shared/ShopSigns').
local CENTRED = { fondue = true, skirent = true, tickets = true, gear = true, bakery = true, inn = true, snowmart = true, lodgelobby = true, lodgedine = true, lodgelibrary = true, rescuehut = true, bathhouse = true, warmhut = true, summitcafe = true, halfway = true }
function Interiors.unit(kind: string, W: number, seed: number, sign: { [string]: any }?): { Piece }
	local info = Interiors.KINDS[kind]
	assert(info, `no business kind {kind}`)
	local kit: Kit = setmetatable({ out = {}, W = W, D = Interiors.DEPTH, H = Interiors.HEIGHT, seed = seed, spots = {} }, Kit) :: any
	local D, H = kit.D, kit.H
	local look = Interiors.look(kind, seed)
	-- The floor, the back wall's finish, the side walls' finish, the ceiling and its lights.
	kit:box("Floor", 0, 0, D / 2, W - 0.2, 0.08, D - 0.6, look.floor, if kind == "bank" or kind == "hotel" or kind == "lobby" or kind == "jeweler" then "Marble" elseif kind == "gym" then "Rubber" elseif kind == "books" or kind == "bistro" or kind == "ramen" or kind == "chowder" then "WoodPlanks" else "SmoothPlastic")
	kit:box("BackWall", 0, 0, D - 0.3, W - 0.2, H, 0.2, if look.feature then mix(look.accent, look.wall, 0.25) else look.wall)
	for _, s in { -1, 1 } do
		kit:box("SideWall", s * (W / 2 - 0.25), 0, D / 2, 0.2, H, D - 0.6, look.wall)
	end
	kit:box("Ceiling", 0, H - 0.3, D / 2, W - 0.2, 0.3, D - 0.6, "#fafafa")
	-- One warm light to fill the room, shining down from the whole ceiling (client/Interiors: a
	-- SurfaceLight under it, so none goes up through the roof).
	kit.out[#kit.out].light = { range = math.min(36, math.max(W, D) * 0.9), brightness = 0.9, colour = StreetLight.shop(kind) }
	-- And low lamps just inside the window, one about every 16 studs across: their warm glow lights
	-- the shop's front, its glass and sign and the sidewalk outside after dark, but stops (FRONT_REACH)
	-- well short of the roof over the street floor.
	local fronts = {}
	local nf = math.max(1, math.floor(W / 16 + 0.5))
	for i = 0, nf - 1 do
		table.insert(fronts, -W / 2 + (i + 0.5) * W / nf)
	end
	-- (Soft: brighter, with the room's own light behind, a shop's window read from the street as a
	-- flat white glare after dark.)
	kit.out[#kit.out].light.front = { a = fronts, y = Interiors.FRONT_Y, b = 3, range = Interiors.FRONT_REACH, brightness = 0.55 }
	local lights = math.max(1, math.floor(W / 14))
	if info.past then
		lights = 0 -- (globes on brass stems instead: shared/PastRooms)
	end
	for i = 0, lights - 1 do
		kit:box("CeilingLight", -W / 2 + (i + 0.5) * W / lights, H - 0.5, D / 2, 3, 0.2, D - 8, CEILING_GLOW, "Neon")
	end
	local before = #kit.out
	FIT[kind](kit)
	MORE[kind](kit)
	if not info.past then
		fittings(kit, info, kind)
	end
	if CENTRED[kind] then
		-- (Every word in the middle of its board, up and down too, with a clear margin: Studio 2026-12-26.)
		for _, p in kit.out do
			if p.text then
				p.centre, p.pad = true, 0.14
			end
		end
	end
	assert(#kit.out > before + 40, `{kind} has almost nothing in it`)
	-- Every business has someone working in it: with no counter to stand behind, a member of staff
	-- stands near the back, facing the door, wherever there's room.
	local staffed = false
	for _, sp in kit.spots do
		if sp.role == "staff" and (sp.seat or clear(kit.out, sp.a, sp.b, 0.9)) then
			staffed = true
		end
	end
	if not staffed then
		local b = D - 4
		while b > 6 and not staffed do
			for _, a in { 0, -3, 3, -6, 6, -9, 9, -12, 12 } do
				if not staffed and math.abs(a) < W / 2 - 1.5 and clear(kit.out, a, b, 0.8) then
					kit:spot(a, b, 0, -1, nil, "staff")
					staffed = true
				end
			end
			b -= 2
		end
	end
	-- Its name on a board hung from the ceiling just inside the window, lettered as its sign outside
	-- on both faces: read through the glass from the street, and from inside.
	if sign and sign.name and kind ~= "lobby" then
		local bw = math.min(W - 8, 6 + #sign.name * 0.75)
		local p = kit:box("NameSign", 0, 10.3, 5, bw, 1.8, 0.25, look.accent, "Wood")
		p.text, p.font, p.both = sign.name, sign.font, true
		p.tc = if sign.tc and sign.tc ~= "#1b1b1b" and sign.tc ~= "#2e2a24" and sign.tc ~= "#5e5648" then sign.tc else "#f5efe0"
		cord(kit, -bw / 2 + 0.6, 12.1, 5)
		cord(kit, bw / 2 - 0.6, 12.1, 5)
	end
	local spots = Interiors.settle(kit, -W / 2 + 2, W / 2 - 2, 5, D - 3, 6, if W > 40 then 3 else 2)
	-- Half the shops laid out the other way round: everything mirrored across the door's line.
	if look.mirror then
		for _, p in kit.out do
			p.u = -p.u
			if p.ry then
				p.ry = -p.ry
			end
			if p.rz then
				p.rz = -p.rz
			end
		end
		for _, sp in spots do
			sp.a = -sp.a
			sp.turn = -sp.turn
		end
	end
	-- (Its people: client/InsidePeople. The second result; most callers only want the pieces.)
	return kit.out, spots
end


-- The kit's people spots, settled: standing ones that ended up inside furniture dropped, and up to
-- `browsers` shoppers added standing about the floor (a0..a1, b0..b1) where it's clear, each facing
-- the nearest thing to look at. Not in front of the door (|a| < 4, b < door).
function Interiors.settle(kit: any, a0: number, a1: number, b0: number, b1: number, door: number, browsers: number): { Spot }
	local out: { Spot } = {}
	for _, sp in kit.spots do
		if sp.seat or clear(kit.out, sp.a, sp.b, 0.9) then
			table.insert(out, sp)
		end
	end
	local spots = {}
	local step = 3
	local a = a0
	while a <= a1 do
		local b = b0
		while b <= b1 do
			local held = kit.open -- (floor kept free: { a0, a1, b0, b1 })
			local free = not (held and a > held[1] and a < held[2] and b > held[3] and b < held[4])
			if free and not (math.abs(a) < 4 and b < door) and clear(kit.out, a, b, 1) then
				table.insert(spots, { a, b })
			end
			b += step
		end
		a += step
	end
	local added = 0
	local k = 0
	while added < browsers and #spots > 0 and k < 40 do
		k += 1
		local i = 1 + math.floor(kit:r(500 + k) * #spots)
		local c = table.remove(spots, i) :: { number }
		-- Face the nearest solid thing (a shelf, a rack, a table).
		local best, fa, fb = math.huge, 0, 1
		for _, p in kit.out do
			if p.solid and p.y - p.h / 2 < 5 then
				local d = (p.u - c[1]) ^ 2 + (p.v - c[2]) ^ 2
				if d < best and d > 0.5 then
					best, fa, fb = d, p.u - c[1], p.v - c[2]
				end
			end
		end
		table.insert(out, { a = c[1], b = c[2], turn = math.atan2(fa, fb), role = "guest" })
		added += 1
	end
	return out
end

-- For the tower floors over the lobbies (shared/Floors): a kit for a room W by D, H high, and the
-- furniture makers that only need a spot on the floor (not this unit's walls).
function Interiors.kit(W: number, D: number, H: number, seed: number): any
	return setmetatable({ out = {}, W = W, D = D, H = H, seed = seed, spots = {} }, Kit)
end
Interiors.make = { cafeTable = cafeTable, stool = stool, plant = plant, pendant = pendant, bright = bright, hash = hash, monitor = monitor }

return Interiors
