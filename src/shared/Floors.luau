--!strict
-- The floors of the tall towers over Meridian City's and Downtown Highvale's lobbies (the lifts,
-- client/Lifts). Each tower's storeys are planned from its own seed: offices, apartments, a gym,
-- a sky restaurant, a lounge, a sky garden, a penthouse at the very top of the tallest, and the roof.
-- A floor is only ever built while someone is on it (client/Lifts), inside the tower's own walls, so
-- its glass looks out over the real city.
--
-- A floor's pieces are in its own frame: a across, b in, from the middle of the floor; y up from its
-- floor. The lift core stands in the middle, its doors facing +b; you step out at SPAWN.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Interiors = shared("Interiors")
local HomeBand = shared("HomeBand")
local Rooftops = shared("Rooftops")
local M = Interiors.make
local hash = M.hash

local Floors = {}

type Piece = { [string]: any }
-- homes: on a home tower (shared/HomeBand), the storey's tier ("loft", "apartment", "penthouse")
-- or "roof"; its flats, corridors and glass are shared/HomeRooms' and only the lift core is here.
-- On a homes storey W and D are the tower's whole top mass (the flats' glass is its faces).
export type Floor = { label: string, name: string, kind: string, y: number, x: number, z: number, yaw: number, W: number, D: number, seed: number, homes: string?, helipad: boolean? }

Floors.STOREY = 14 -- floor to floor
Floors.H = 12 -- floor to ceiling
Floors.MOST = 60 -- floors listed at most (the top ones of a very tall tower)
Floors.ROOM_MAX = 140 -- a floor's room is at most this wide either way (the middle of a vast one)
Floors.INSET = 4 -- in from the tower's faces (clear of its corner piers)
Floors.MIN = 50 -- a floor narrower than this either way is left as plain tower (no room to furnish)
Floors.ROOF_MAX = 400 -- the roof reaches the tower's edge (a stud in), however big (Meridian's widest is 326)
Floors.SPAWN = { 0, 9 } -- where you step out of the lift: (a, b), facing +b
local CELL = 17 -- a cell of furniture: each kind's pieces stay within 8.5 of its middle
local MOST_CELLS = 16

Floors.KINDS = {
	offices = { name = "Offices", floor = "#90a4ae", mat = "Carpet", wall = "#eceff1" },
	apartments = { name = "Apartments", floor = "#a1887f", mat = "WoodPlanks", wall = "#f3ede4" },
	lofts = { name = "Shop Lofts", floor = "#8d6e63", mat = "WoodPlanks", wall = "#efe6da" },
	gym = { name = "Gym", floor = "#37474f", mat = "Rubber", wall = "#e0e0e0" },
	restaurant = { name = "Sky Restaurant", floor = "#6d4c41", mat = "WoodPlanks", wall = "#efe4d4" },
	lounge = { name = "Lounge", floor = "#4a3b5c", mat = "Carpet", wall = "#e8e0f0" },
	garden = { name = "Sky Garden", floor = "#bcaaa4", mat = "Slate", wall = "#f1f8e9" },
	penthouse = { name = "Penthouse", floor = "#e6e1d8", mat = "Marble", wall = "#faf7f2" },
	roof = { name = "Roof", floor = "#8d6e63", mat = "WoodPlanks", wall = "#cfd8dc" },
}
-- The kinds a storey can be, picked by seed (offices and homes most often).
local POOL = { "offices", "offices", "offices", "apartments", "apartments", "apartments", "gym", "restaurant", "lounge", "garden" }

-- ---- Planning -----------------------------------------------------------------------------------

-- A tower's floors, lowest first, then its roof: tower as shared/Metro.lobbies and
-- shared/Downtown.lobbies give it ({ yaw, base, top, segs { y0, y1, x, z, w, d } }).
function Floors.plan(tower: { [string]: any }, seed: number): { Floor }
	local out: { Floor } = {}
	local segs = tower.segs
	local function at(y0: number, y1: number): ({ number }?, number, number)
		-- The segment holding the floor's middle, and the narrowest of those it touches.
		local mid: { number }? = nil
		local w, d = math.huge, math.huge
		for _, s in segs do
			if s[1] < y1 and s[2] > y0 then
				w, d = math.min(w, s[5]), math.min(d, s[6])
				local m = (y0 + y1) / 2
				if m >= s[1] and m <= s[2] then
					mid = s
				end
			end
		end
		return mid, w, d
	end
	local n = math.floor((tower.top - tower.base - 2) / Floors.STOREY)
	local first = math.max(1, n - Floors.MOST + 1)
	local used: { [string]: number } = {}
	-- A home tower's storeys up in its top mass are players' flats (shared/HomeBand).
	local band = HomeBand.of(tower)
	for k = first, n do
		local y = tower.base + (k - 1) * Floors.STOREY + 0.5
		local s, w, d = at(y, y + Floors.H)
		if not s or y + Floors.H > tower.top - 1 then
			continue
		end
		local tier = if band then HomeBand.tier(band, k) else nil
		if tier then
			local sb = s :: { number }
			local kind = if tier == "loft" then "lofts" elseif tier == "penthouse" or tier == "villa" or tier == "crown" then "penthouse" else "apartments"
			table.insert(out, { label = tostring(k), name = Floors.KINDS[kind].name, kind = kind, y = y, x = sb[3], z = sb[4], yaw = tower.yaw, W = sb[5], D = sb[6], seed = seed * 131 + k, homes = tier })
			continue
		end
		local W, D = math.min(w - 2 * Floors.INSET, Floors.ROOM_MAX), math.min(d - 2 * Floors.INSET, Floors.ROOM_MAX)
		if W < Floors.MIN or D < Floors.MIN then
			continue
		end
		local fs = seed * 131 + k
		local kind = POOL[1 + math.floor(hash(fs, 5) * #POOL)]
		-- (A restaurant, lounge or garden once a tower: a second one turns to offices or homes.)
		if (kind == "restaurant" or kind == "lounge" or kind == "garden") and used[kind] then
			kind = if hash(fs, 6) < 0.5 then "offices" else "apartments"
		end
		if k == n and n >= 10 then
			kind = "penthouse"
		end
		-- (Apartments are separate flats off corridors: a floor too shallow for two rows of them is offices.)
		if (kind == "apartments" or kind == "lofts") and Floors.flatsTier(W, D) == nil then
			kind = "offices"
		end
		used[kind] = (used[kind] or 0) + 1
		local sb = s :: { number }
		table.insert(out, { label = tostring(k), name = Floors.KINDS[kind].name, kind = kind, y = y, x = sb[3], z = sb[4], yaw = tower.yaw, W = W, D = D, seed = fs })
	end
	-- The roof, on the top segment.
	-- (Right to the edge, a stud in: up there there are no piers in the way, only the railing. The
	-- narrow way round goes across, so the lift's doors face down the long way.)
	local s = segs[#segs]
	local W, D = math.min(s[5] - 2, Floors.ROOF_MAX), math.min(s[6] - 2, Floors.ROOF_MAX)
	if W >= 18 and D >= 22 then
		-- (Its deck a hair over the tower's own top: level with it, the two flickered. Kegan, 2026-12-18.)
		table.insert(out, { label = "R", name = "Roof", kind = "roof", y = tower.top + 0.15, x = s[3], z = s[4], yaw = tower.yaw, W = W, D = D, seed = seed * 131 + 999, homes = if band then "roof" else nil, helipad = band ~= nil and band.top == "crown" })
	end
	return out
end

-- An ordinary tower's apartment storey is laid out like a home tower's (shared/HomeTowers): two
-- rows of separate flats along the glass, their corridors and the lift hall between. The tier whose
-- flats fit a floor W x D (City Apartment, else the smaller Shop Loft), or nil when neither does.
function Floors.flatsTier(W: number, D: number): string?
	local T = math.min(W, D)
	-- (Room for two rows of flats, their corridors and a lift hall at least 10 deep each side of
	-- the middle: shared/HomeTowers.)
	if T >= 108 then
		return "apartment"
	elseif T >= 90 then
		return "loft"
	end
	return nil
end

-- ---- Furniture ----------------------------------------------------------------------------------

-- A desk with its monitor, keyboard and chair; the sitter faces -b when turn is 0 (s = 1) or +b (s = -1).
local function desk(kit: any, a: number, b: number, s: number, k: number)
	kit:box("Desk", a, 2.5, b, 4.6, 0.25, 3, "#eceff1", "Wood", true)
	for _, e in { -1, 1 } do
		kit:box("DeskLeg", a + e * 2.1, 0, b, 0.3, 2.5, 2.8, "#78909c", "Metal")
	end
	-- (Its monitor at the back of the desk, the screen turned to the sitter.)
	M.monitor(kit, a, 2.75, b - s * 0.75, s, 0, 2.4, 1.6, if kit:r(k) < 0.5 then "#4fc3f7" else "#80cbc4", 0.5)
	kit:box("Keyboard", a, 2.75, b + s * 0.3, 1.8, 0.1, 0.6, "#424242")
	kit:box("Mug", a + 1.5, 2.75, b + s * 0.2, 0.4, 0.5, 0.4, M.bright(kit, k + 3))
	-- The chair, pulled up on the sitter's side.
	local cb = b + s * 2.6
	kit:pole("ChairStem", a, 0, cb, 1.6, 0.3, "#424242", "Metal")
	kit:box("ChairSeat", a, 1.6, cb, 1.8, 0.3, 1.8, "#263238", "SmoothPlastic", true)
	kit:box("ChairBack", a, 1.9, cb + s * 0.8, 1.8, 2, 0.25, "#263238", "SmoothPlastic")
	-- (Someone at most desks, at work on the screen.)
	if kit:r(k + 11) < 0.7 then
		kit:spot(a, cb, 0, -s, 1.9, "work")
	end
end

local function sofa(kit: any, a: number, b: number, len: number, back: number, c: string)
	-- Back to +b (back = 1) or -b (back = -1).
	-- (2.9 deep, not 3: its sides then don't line up with a rug's edge and flicker on it.)
	kit:box("Sofa", a, 0, b, len, 1.6, 2.9, c, "SmoothPlastic", true)
	kit:box("SofaBack", a, 1.6, b + back * 1.2, len, 1.8, 0.6, c, "SmoothPlastic")
	for _, e in { -1, 1 } do
		kit:box("SofaArm", a + e * (len / 2 - 0.4), 1.6, b, 0.8, 0.9, 2.9, c, "SmoothPlastic")
	end
	kit:box("Cushion", a - len / 4, 1.6, b - back * 0.1, 1.4, 0.9, 0.4, M.bright(kit, math.floor(a + b)), "SmoothPlastic")
	-- Seats along it, facing away from its back.
	local seats = math.max(1, math.floor(len / 3))
	for i = 0, seats - 1 do
		kit:spot(a - len / 2 + (i + 0.5) * len / seats, b - back * 0.3, 0, -back, 1.6)
	end
end

local function rug(kit: any, a: number, b: number, w: number, d: number, k: number)
	kit:box("Rug", a, 0.02, b, w, 0.06, d, M.bright(kit, k), "SmoothPlastic")
	kit:box("RugBorder", a, 0.03, b, w - 1, 0.06, d - 1, "#f5f0e6", "SmoothPlastic")
end

local function lamp(kit: any, a: number, b: number)
	kit:pole("LampFoot", a, 0, b, 0.2, 1.2, "#424242", "Metal")
	kit:pole("LampStem", a, 0.2, b, 5, 0.2, "#424242", "Metal")
	kit:pole("LampShade", a, 5.2, b, 1.2, 1.6, "#fff3c4", "Neon")
end

local function bed(kit: any, a: number, b: number, k: number)
	kit:box("BedFrame", a, 0, b, 6, 1.4, 8, "#5d4037", "Wood", true)
	kit:box("Mattress", a, 1.4, b, 5.6, 0.8, 7.6, "#fafafa", "SmoothPlastic")
	kit:box("Duvet", a, 2.2, b + 1, 5.8, 0.3, 5.4, M.bright(kit, k), "SmoothPlastic")
	kit:box("Headboard", a, 0, b - 4.2, 6.4, 4.6, 0.5, "#4e342e", "Wood")
	for _, e in { -1, 1 } do
		kit:box("Pillow", a + e * 1.4, 2.2, b - 3, 2.2, 0.6, 1.4, "#ffffff", "SmoothPlastic")
		kit:box("Nightstand", a + e * 4.4, 0, b - 3.4, 2, 2.2, 1.8, "#6d4c41", "Wood", true)
		kit:pole("BedLamp", a + e * 4.4, 2.2, b - 3.4, 1.2, 0.9, "#fff3c4", "Neon")
	end
end

local function counterRun(kit: any, a: number, b: number, len: number, top: string, front: string)
	kit:box("Counter", a, 0, b, len, 3.2, 2.4, front, "Wood", true)
	kit:box("CounterTop", a, 3.2, b, len + 0.3, 0.25, 2.6, top, "Marble")
end

-- The penthouse terrace's hot tub (a home tower's roof): a tiled tub sunk in a timber deck, its
-- water lit from below, a step up, a rim to sit on, jets bubbling and rolled towels.
local function hotTub(kit: any, a: number, b: number)
	kit:box("TubDeck", a, 0, b, 14, 1.2, 14, "#8d6e63", "WoodPlanks", true)
	for _, e in { -1, 1 } do
		kit:box("TubWall", a + e * 5.2, 1.2, b, 1.2, 2.4, 11.6, "#eceff1", "Marble", true)
		kit:box("TubWall", a, 1.2, b + e * 5.2, 9.2, 2.4, 1.2, "#eceff1", "Marble", true)
	end
	kit:box("TubFloor", a, 1.2, b, 9.2, 0.3, 9.2, "#4dd0e1", "Marble")
	kit:box("TubLight", a, 1.5, b, 8.4, 0.1, 8.4, "#80deea", "Neon")
	kit:box("Water", a, 1.6, b, 9.2, 1.6, 9.2, "#4fc3f7", "Glass").t = 0.45
	for k = 0, 5 do
		local ang = k / 6 * math.pi * 2
		kit:ball("Bubbles", a + math.cos(ang) * 3.4, 3.2, b + math.sin(ang) * 3.4, 0.7, "#e0f7fa", "Neon")
	end
	kit:box("TubStep", a, 0, b - 7.6, 5, 0.8, 1.6, "#795548", "WoodPlanks", true)
	for _, e in { -1, 1 } do
		kit:rod("Towel", a + e * 2.2, 1.6, b + 6.3, 2.4, 0.9, if e < 0 then "#ffffff" else "#4fc3f7", "SmoothPlastic")
	end
	kit:pole("TubLamp", a + 6.2, 1.2, b - 6.2, 3, 0.4, "#37474f", "Metal")
	kit:ball("TubLampGlow", a + 6.2, 4.4, b - 6.2, 0.9, "#fff3c4", "Neon")
end

-- The Crown Suite's helipad (its tower's roof): a raised round deck with a yellow ring, the H,
-- edge lights, a windsock, and a parked helicopter beside the H (body, glass nose, tail boom, fin,
-- tail rotor, skids, main rotor). R: the deck's radius.
Floors.PAD_R = 13
local function helipad(kit: any, a: number, b: number)
	local R = Floors.PAD_R
	kit:pole("PadBase", a, 0, b, 0.9, R * 2 + 1, "#455a64", "Concrete", true)
	kit:pole("PadRing", a, 0.9, b, 0.08, R * 2 - 1, "#fdd835", "SmoothPlastic")
	kit:pole("PadTop", a, 0.98, b, 0.06, R * 2 - 3, "#37474f", "SmoothPlastic")
	-- The H.
	for _, e in { -1, 1 } do
		kit:box("PadH", a + e * 2.6, 1.02, b, 1.1, 0.05, 8, "#ffffff", "SmoothPlastic")
	end
	kit:box("PadH", a, 1.02, b, 4.2, 0.05, 1.1, "#ffffff", "SmoothPlastic")
	-- Edge lights all round.
	for k = 0, 15 do
		local ang = k / 16 * math.pi * 2
		kit:ball("PadLight", a + math.cos(ang) * (R - 0.4), 1.1, b + math.sin(ang) * (R - 0.4), 0.45, if k % 2 == 0 then "#69f0ae" else "#fff59d", "Neon")
	end
	-- A step up from the deck.
	kit:box("PadStep", a, 0, b - R - 0.6, 5, 0.45, 1.4, "#546e7a", "Concrete", true)
	-- The windsock.
	kit:pole("SockPole", a + R + 1.5, 0, b + R - 3, 7, 0.25, "#cfd8dc", "Metal")
	local sock = kit:rod("Windsock", a + R + 2.9, 6.6, b + R - 3, 2.8, 0.7, "#ff7043", "SmoothPlastic")
	sock.rz = -0.25
	-- The helicopter, parked over the H's bar, nose to -b.
	local hy = 1.05
	for _, e in { -1, 1 } do
		kit:box("Skid", a + e * 1.9, hy + 0.2, b, 0.3, 0.3, 7.5, "#263238", "Metal")
		for _, f in { -1, 1 } do
			kit:box("SkidStrut", a + e * 1.6, hy + 0.3, b + f * 2, 0.25, 1.3, 0.25, "#263238", "Metal")
		end
	end
	kit:box("HeliBody", a, hy + 1.5, b + 0.4, 3.4, 3, 5.4, "#212121", "SmoothPlastic", true)
	kit:box("HeliStripe", a, hy + 2.2, b + 0.4, 3.45, 0.35, 5.45, "#ffc107", "SmoothPlastic")
	kit:ball("HeliNose", a, hy + 2.8, b - 2.3, 3.4, "#7fa8c4", "Glass").t = 0.25
	kit:box("HeliDoorGlass", a, hy + 2.4, b + 0.2, 3.5, 1.2, 1.8, "#7fa8c4", "Glass").t = 0.3
	local boom = kit:rod("TailBoom", a, hy + 3.2, b + 6.2, 7, 0.9, "#212121", "SmoothPlastic")
	boom.ry = math.pi / 2
	kit:box("TailFin", a, hy + 3.2, b + 9.4, 0.25, 2.4, 1.4, "#212121", "SmoothPlastic")
	kit:box("TailFinStripe", a, hy + 4.6, b + 9.4, 0.3, 0.3, 1.45, "#ffc107", "SmoothPlastic")
	local tr = kit:rod("TailRotor", a + 0.35, hy + 3.9, b + 9.6, 2.6, 0.18, "#90a4ae", "Metal")
	tr.ry = math.pi / 2
	tr.rz = math.pi / 2
	kit:pole("RotorMast", a, hy + 4.5, b + 0.4, 0.9, 0.4, "#37474f", "Metal")
	kit:pole("RotorHub", a, hy + 5.3, b + 0.4, 0.35, 0.9, "#37474f", "Metal")
	for i = 0, 1 do
		local blade = kit:box("RotorBlade", a, hy + 5.5, b + 0.4, 15, 0.1, 0.55, "#455a64", "Metal")
		blade.ry = i * math.pi / 2 + math.pi / 4
	end
	kit:ball("HeliBeacon", a, hy + 3.05, b + 3.2, 0.35, "#ff1744", "Neon")
end

-- One cell of a floor (CELL wide, its middle at a, b), furnished for the floor's kind.
local MODULES: { [string]: { (kit: any, a: number, b: number, k: number) -> () } } = {}

MODULES.offices = {
	function(kit, a, b, k) -- a pod of four desks with a screen between, the monitors back to back on it
		kit:box("Divider", a, 0, b, 10, 4, 0.3, "#b0bec5", "SmoothPlastic")
		for _, e in { -1, 1 } do
			desk(kit, a + e * 2.6, b - 2, -1, k + e)
			desk(kit, a + e * 2.6, b + 2, 1, k + e + 4)
		end
		M.plant(kit, a + 7, b - 6, 1)
	end,
	function(kit, a, b, k) -- a meeting table, its chairs and a wall screen
		kit:box("MeetingTable", a, 2.5, b, 11, 0.3, 4, "#4e342e", "Wood", true)
		kit:box("TableBase", a, 0, b, 8, 2.5, 1.2, "#3e2723", "Wood")
		for i = -2, 2, 2 do
			for _, e in { -1, 1 } do
				kit:pole("ChairStem", a + i * 1.6, 0, b + e * 3.2, 1.6, 0.3, "#424242", "Metal")
				kit:box("ChairSeat", a + i * 1.6, 1.6, b + e * 3.2, 1.8, 0.3, 1.8, "#37474f", "SmoothPlastic", true)
				kit:box("ChairBack", a + i * 1.6, 1.9, b + e * 4, 1.8, 2, 0.25, "#37474f", "SmoothPlastic")
				kit:spot(a + i * 1.6, b + e * 3.2, 0, -e, 1.9)
			end
		end
		kit:box("TVStand", a, 0, b - 7.5, 0.6, 5.5, 0.6, "#424242", "Metal")
		kit:box("TV", a, 5.5, b - 7.5, 7, 4, 0.3, "#212121", "Metal")
		kit:box("TVGlow", a, 5.7, b - 7.3, 6.6, 3.6, 0.05, "#90caf9", "Neon")
	end,
	function(kit, a, b, k) -- the break corner: sofa, water cooler, printer, plants
		sofa(kit, a - 2, b + 4, 8, 1, "#546e7a")
		kit:legged("LowTable", a - 2, 0, b, 4, 1.2, 2.4, "#eceff1", "Wood", true, "#9e9e9e", "Metal")
		kit:box("Printer", a + 5.5, 0, b - 5, 3, 3.2, 2.4, "#eceff1", "Metal", true)
		kit:box("PrinterTop", a + 5.5, 3.2, b - 5, 2.6, 0.4, 2, "#607d8b", "Metal")
		kit:pole("Cooler", a + 1, 0, b - 6, 3.4, 1.4, "#eceff1", "Metal", true)
		kit:pole("Bottle", a + 1, 3.4, b - 6, 1.6, 1.2, "#81d4fa", "Glass").t = 0.3
		M.plant(kit, a - 7, b - 6, 1.2)
		M.plant(kit, a + 7, b + 6, 1)
	end,
}
MODULES.apartments = {
	function(kit, a, b, k) -- a living room
		rug(kit, a, b, 12, 9, k)
		sofa(kit, a, b + 3, 9, 1, if kit:r(k) < 0.5 then "#8d6e63" else "#455a64")
		kit:box("CoffeeTable", a, 0, b - 0.5, 4.5, 1.3, 2.4, "#6d4c41", "Wood", true)
		kit:box("Books", a + 1, 1.3, b - 0.5, 1.4, 0.4, 1, M.bright(kit, k + 2))
		kit:box("TVUnit", a, 0, b - 6, 8, 2, 1.8, "#3e2723", "Wood", true)
		kit:box("TV", a, 2, b - 6, 6, 3.4, 0.3, "#212121", "Metal")
		kit:box("TVGlow", a, 2.2, b - 5.8, 5.6, 3, 0.05, "#64b5f6", "Neon")
		lamp(kit, a + 6.5, b + 4)
		M.plant(kit, a - 6.5, b - 6, 1)
	end,
	function(kit, a, b, k) -- a bedroom
		bed(kit, a, b + 1, k)
		kit:box("Wardrobe", a + 7, 0, b - 4, 2.4, 8, 6, "#6d4c41", "Wood", true)
		kit:box("Handle", a + 5.7, 4, b - 4, 0.15, 1.2, 0.3, "#c9a227", "Metal")
		rug(kit, a, b - 5, 7, 3, k + 5)
	end,
	function(kit, a, b, k) -- a kitchen with an island and stools
		counterRun(kit, a, b - 6, 14, "#eceff1", "#546e7a")
		kit:box("Sink", a - 3, 3.3, b - 6, 2.4, 0.2, 1.6, "#b0bec5", "Metal")
		kit:box("Hob", a + 3, 3.3, b - 6, 3, 0.1, 2, "#212121", "Metal")
		kit:box("Fridge", a + 8.4, 0, b - 6, 3, 7, 2.6, "#cfd8dc", "Metal", true)
		counterRun(kit, a, b + 1, 8, "#fafafa", "#8d6e63")
		for i = -1, 1 do
			M.stool(kit, a + i * 2.6, b + 3.4, "#e53935", 0, -1)
		end
		kit:box("FruitBowl", a + 2, 3.45, b + 1, 1.4, 0.6, 1.4, "#ffb300")
	end,
}
MODULES.gym = {
	function(kit, a, b, k) -- treadmills in a row
		for i = -1, 1 do
			local ta = a + i * 5
			kit:box("Treadmill", ta, 0, b, 3, 1, 7, "#263238", "Metal", true)
			kit:box("Belt", ta, 1, b, 2.4, 0.1, 6, "#212121", "Rubber")
			for _, e in { -1, 1 } do
				kit:box("Rail", ta + e * 1.4, 1, b - 2.8, 0.25, 4, 0.25, "#9e9e9e", "Metal")
			end
			kit:box("Console", ta, 4.4, b - 3, 2.8, 1.2, 0.6, "#37474f", "Metal")
			kit:box("ConsoleScreen", ta, 4.6, b - 2.68, 2, 0.7, 0.05, "#69f0ae", "Neon")
			if kit:r(k + i + 20) < 0.6 then
				kit:spot(ta, b + 0.5, 0, -1, 1.1, "run")
			end
		end
	end,
	function(kit, a, b, k) -- a weights rack and a bench
		kit:box("Rack", a, 0, b - 5, 10, 0.6, 2, "#212121", "Metal", true)
		for i = 0, 5 do
			for _, e in { -1, 1 } do
				kit:pole("Plate", a - 4 + i * 1.6 + e * 0.5, 0.6, b - 5, 1 + i * 0.1, 0.9, "#212121", "Metal").rz = 0
			end
			kit:rod("Bar", a - 4 + i * 1.6, 1.1, b - 5, 1, 0.25, "#9e9e9e", "Metal")
		end
		kit:legged("Bench", a, 0, b + 2, 2, 1.8, 6, "#c62828", "Leather", true, "#37474f", "Metal", 0.5)
		for _, e in { -1, 1 } do
			kit:box("Upright", a + e * 2.6, 0, b, 0.4, 5, 0.4, "#424242", "Metal")
		end
		kit:rod("Barbell", a, 4.6, b, 8, 0.3, "#9e9e9e", "Metal")
		for _, e in { -1, 1 } do
			kit:rod("Weight", a + e * 3.4, 4.6, b, 0.5, 2.6, "#212121", "Metal")
		end
	end,
	function(kit, a, b, k) -- mats, balls and a mirror
		for i = -1, 1 do
			kit:box("Mat", a + i * 4, 0.02, b, 2.6, 0.12, 6.5, M.bright(kit, k + i), "Rubber")
		end
		kit:ball("GymBall", a + 7, 1.6, b + 4, 3.2, "#7e57c2", "Rubber")
		kit:ball("GymBall", a - 7, 1.4, b + 5, 2.8, "#26a69a", "Rubber")
		kit:box("Mirror", a, 0.5, b - 7.5, 14, 8, 0.2, "#cfe6f2", "Glass").t = 0.2
	end,
}
MODULES.restaurant = {
	function(kit, a, b, k) -- two set tables under pendant lamps
		for _, e in { -1, 1 } do
			M.cafeTable(kit, a + e * 4.5, b, "#fafafa", "#6d4c41", true, 4)
			kit:pole("Plate", a + e * 4.5, 2.7, b, 0.08, 1.8, "#ffffff")
			kit:pole("Candle", a + e * 4.5, 2.7, b, 0.6, 0.3, "#ffe082", "Neon")
			M.pendant(kit, a + e * 4.5, b, "#c9a227", 4)
		end
		M.plant(kit, a, b + 7, 1)
	end,
	function(kit, a, b, k) -- the bar
		counterRun(kit, a, b, 14, "#212121", "#6d4c41")
		for i = -2, 2 do
			M.stool(kit, a + i * 2.6, b + 2.4, "#8e24aa", 0, -1)
		end
		-- The barman between the bar and the bottles.
		kit:spot(a, b - 2.6, 0, 1, nil, "staff")
		kit:box("BackBar", a, 0, b - 5, 14, 7, 1.4, "#3e2723", "Wood", true)
		for i = 0, 9 do
			kit:pole("Bottle", a - 6 + i * 1.3, 7, b - 5, 1.4, 0.5, if i % 3 == 0 then "#2e7d32" elseif i % 3 == 1 then "#ffb300" else "#c62828", "Glass")
		end
		kit:box("BarGlow", a, 6.9, b - 4.2, 14, 0.15, 0.2, "#ff8a65", "Neon")
	end,
}
MODULES.lounge = {
	function(kit, a, b, k) -- sofas round a low table
		rug(kit, a, b, 13, 13, k)
		sofa(kit, a, b + 4.5, 9, 1, "#5e35b1")
		sofa(kit, a, b - 4.5, 9, -1, "#5e35b1")
		kit:legged("LowTable", a, 0, b, 5, 1.2, 3, "#212121", "Marble", true, "#c9a227", "Metal")
		kit:pole("Vase", a, 1.2, b, 1.4, 0.8, "#c9a227", "Metal")
		lamp(kit, a + 7, b)
	end,
	function(kit, a, b, k) -- a pool table
		kit:box("PoolTable", a, 2.2, b, 6.5, 0.7, 11, "#4e342e", "Wood", true)
		kit:box("Felt", a, 2.9, b, 5.6, 0.1, 10, "#2e7d32", "SmoothPlastic")
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			kit:box("PoolLeg", a + c[1] * 2.6, 0, b + c[2] * 4.6, 0.7, 2.2, 0.7, "#3e2723", "Wood")
		end
		for i = 0, 5 do
			kit:ball("PoolBall", a - 1.5 + (i % 3) * 0.6, 3.25, b - 2 - math.floor(i / 3) * 0.6, 0.5, M.bright(kit, k + i), "SmoothPlastic")
		end
		kit:ball("CueBall", a, 3.25, b + 3, 0.5, "#ffffff", "SmoothPlastic")
		M.pendant(kit, a, b, "#2e7d32", 5)
		-- (A floor-standing rack.)
		kit:box("CueRack", a + 7.5, 0, b, 0.4, 7, 3, "#5d4037", "Wood")
	end,
}
MODULES.garden = {
	function(kit, a, b, k) -- a planted bed with a bench
		kit:box("Bed", a, 0, b, 12, 1.6, 5, "#8d6e63", "Brick", true)
		kit:box("Soil", a, 1.6, b, 11.4, 0.1, 4.4, "#4e342e", "Ground")
		for i = 0, 4 do
			kit:ball("Shrub", a - 4.5 + i * 2.2, 2.6, b + (kit:r(k + i) - 0.5), 2.4, if i % 2 == 0 then "#558b2f" else "#689f38", "Grass")
			kit:ball("Bloom", a - 4.5 + i * 2.2, 3.6, b, 0.8, M.bright(kit, k + i), "SmoothPlastic")
		end
		kit:box("Bench", a, 1.5, b + 5.5, 6, 0.3, 1.6, "#a1887f", "WoodPlanks", true)
		kit:spot(a - 1.4, b + 5.5, 0, -1, 1.8)
		for _, e in { -1, 1 } do
			kit:box("BenchLeg", a + e * 2.6, 0, b + 5.5, 0.3, 1.5, 1.4, "#424242", "Metal")
		end
	end,
	function(kit, a, b, k) -- a pond with stepping stones
		kit:box("PondEdge", a, 0, b, 12, 0.8, 9, "#9e9e9e", "Slate", true)
		kit:box("Water", a, 0.8, b, 11, 0.05, 8, "#4fc3f7", "Glass").t = 0.2
		for i = 0, 3 do
			kit:pole("Stone", a - 4 + i * 2.6, 0.8, b + (if i % 2 == 0 then -0.8 else 0.8), 0.25, 1.8, "#bdbdbd", "Slate")
		end
		kit:box("LilyPad", a + 3, 0.86, b - 2, 1.2, 0.04, 1.2, "#43a047")
		M.plant(kit, a - 7.5, b + 6, 1.4)
		M.plant(kit, a + 7.5, b - 6, 1.6)
	end,
}
MODULES.penthouse = {
	function(kit, a, b, k) -- a grand piano
		kit:box("Piano", a, 2.4, b, 5, 1.4, 7, "#111111", "SmoothPlastic", true)
		local lid = kit:box("PianoLid", a + 1.2, 4.6, b, 4.6, 0.15, 6.4, "#111111", "SmoothPlastic")
		lid.rz = 0.5
		kit:box("Keys", a, 3.2, b - 3.7, 4.4, 0.25, 0.8, "#fafafa")
		for _, c in { { -1, -1 }, { 1, -1 }, { 0, 1 } } do
			kit:pole("PianoLeg", a + c[1] * 2, 0, b + c[2] * 3, 2.4, 0.5, "#111111")
		end
		kit:box("PianoBench", a, 0, b - 5.5, 3.4, 1.8, 1.4, "#111111", "Leather", true)
		kit:spot(a, b - 5.5, 0, 1, 1.8, "play")
		rug(kit, a, b, 13, 13, k)
	end,
	function(kit, a, b, k) -- a big sofa facing the view
		sofa(kit, a, b, 12, 1, "#eceff1")
		sofa(kit, a - 6.5, b - 4, 6, 1, "#eceff1")
		kit:legged("LowTable", a, 0, b - 4, 5, 1.2, 3, "#c9a227", "Metal", true, "#8d6e1f", "Metal")
		kit:pole("Vase", a, 1.2, b - 4, 1.6, 0.9, "#ffffff")
		lamp(kit, a + 7.5, b + 1)
	end,
	function(kit, a, b, k)
		bed(kit, a, b, k)
		kit:legged("Bench", a, 0, b + 5.4, 5, 1.6, 1.4, "#c9a227", "Leather", true, "#5d4a1a", "Metal", 0.5)
	end,
}
MODULES.roof = {
	function(kit, a, b, k) -- loungers under an umbrella
		for _, e in { -1, 1 } do
			kit:box("Lounger", a + e * 3, 0, b, 2.6, 1.2, 7, "#fafafa", "SmoothPlastic", true)
			local back = kit:box("LoungerBack", a + e * 3, 1.6, b - 3, 2.6, 0.4, 3, "#fafafa", "SmoothPlastic")
			back.rz = 0
			back.ry = 0
		end
		kit:pole("UmbrellaPole", a, 0, b - 1, 8, 0.3, "#eceff1", "Metal")
		kit:pole("Umbrella", a, 8, b - 1, 0.5, 9, if kit:r(k) < 0.5 then "#ef5350" else "#26a69a", "SmoothPlastic")
		kit:box("SideTable", a, 0, b + 2.5, 1.6, 1.4, 1.6, "#8d6e63", "Wood", true)
	end,
	function(kit, a, b, k) -- planters and a table
		for _, c in { { -1, -1 }, { 1, 1 } } do
			kit:box("Planter", a + c[1] * 5, 0, b + c[2] * 5, 5, 2.4, 5, "#795548", "WoodPlanks", true)
			kit:ball("Shrub", a + c[1] * 5, 3.4, b + c[2] * 5, 4, "#558b2f", "Grass")
		end
		M.cafeTable(kit, a + 3, b - 3, "#eceff1", "#455a64", true, 4)
	end,
	function(kit, a, b, k) -- the roof's plant and a telescope
		for i = 0, 1 do
			kit:box("ACUnit", a - 4 + i * 6, 0, b + 4, 5, 4, 4, "#b0bec5", "Metal", true)
			kit:pole("Fan", a - 4 + i * 6, 4, b + 4, 0.2, 3.4, "#455a64", "Metal")
		end
		kit:pole("TelescopeLeg", a + 3, 0, b - 4, 4, 0.4, "#424242", "Metal")
		local scope = kit:rod("Telescope", a + 3, 4.6, b - 4, 4, 0.8, "#eceff1", "Metal")
		scope.rz = 0.5
	end,
}

-- (Shop lofts, on a home tower, are furnished as flats when someone rides there without HomeView.)
MODULES.lofts = MODULES.apartments

-- The order a floor's cells take its kind's set pieces in (from a point picked by its seed).
local MIX: { [string]: { number } } = {
	offices = { 1, 1, 2, 1, 1, 3, 1, 1 },
	apartments = { 1, 2, 3, 2 },
	lofts = { 1, 2, 3, 2 },
	gym = { 1, 2, 3, 1, 2 },
	restaurant = { 1 },
	lounge = { 1, 1, 2, 1 },
	garden = { 1, 1, 2, 1, 1 },
	penthouse = { 2, 1, 3, 2 },
	roof = { 1, 2, 1, 3, 2 },
}

-- ---- A floor ------------------------------------------------------------------------------------

-- The lift core in the middle of a floor: its lifts' doors facing +b, the call panel between them
-- and the floor's number and name over them.
local function liftCore(kit: any, f: Floor, info: any, roof: boolean): number
	local W, H = f.W, Floors.H
	-- The lift core in the middle, its two lifts' doors facing +b, the call panel between them.
	-- (One lift in a narrow tower, two in a wide one.)
	local coreH = if roof then 10 else H
	local two = W >= 70
	local coreW = if two then 16 else 10
	kit:box("Core", 0, 0, 0, coreW, coreH, 8, info.wall, nil, true)
	if roof then
		kit:box("CoreRoof", 0, coreH, 0, coreW + 1, 0.6, 9, "#546e7a", "Metal")
	end
	local doors: { number } = if two then { -4, 4 } else { -1.2 }
	for _, la in doors do
		kit:box("LiftFrame", la, 0, 4.1, 4.8, 8.6, 0.3, "#b0bec5", "Metal")
		kit:box("LiftDoor", la - 1.05, 0.1, 4.25, 2, 7.8, 0.12, "#cfd8dc", "Metal")
		kit:box("LiftDoor", la + 1.05, 0.1, 4.25, 2, 7.8, 0.12, "#cfd8dc", "Metal")
	end
	local ca = if two then 0 else 2.6
	kit:box("LiftCall", ca, 3.4, 4.15, 1, 1.8, 0.2, "#90a4ae", "Metal")
	kit:ball("CallButton", ca, 4.6, 4.3, 0.35, "#fff176", "Neon")
	kit:ball("CallButton", ca, 4, 4.3, 0.35, "#fff176", "Neon")
	-- The floor's number and name over the lifts, facing out.
	local sign = kit:box("FloorSign", 0, 8.9, 4.2, coreW - 1, 1.8, 0.2, "#263238")
	sign.text = if roof then "ROOF" else `{f.label}  {string.upper(info.name)}`
	sign.ry = math.pi
	return coreW
end


-- An apartment storey's flats (Floors.flatsTier): the corridors, the lift hall and every flat's
-- front wall and locked door, as on a home tower (shared/HomeRooms). Strangers' flats stay shut and
-- nobody wanders in; one of them is the building's show home, its door left open, furnished with the
-- starter set a player's own flat of that tier gets.
local function flats(kit: any, f: Floor, tier: string)
	local HomeTowers = shared("HomeTowers")
	local HomeRooms = shared("HomeRooms")
	local HomeFurniture = shared("HomeFurniture")
	local Homes = shared("Homes")
	-- (A copy marked as homes for the layout only: the real floor isn't anyone's, client/Lifts.)
	local st = HomeTowers.storey({ label = f.label, kind = f.kind, x = f.x, y = f.y, z = f.z, yaw = f.yaw, W = f.W, D = f.D, seed = f.seed, homes = tier })
	if not st or #st.flats == 0 then
		return
	end
	local show = st.flats[1 + math.floor(kit:r(77) * #st.flats)]
	local out = kit.out
	for _, p in HomeRooms.inside(st) do
		if p.slot == show.slot and (p.n == "FlatDoor" or p.n == "DoorHandle" or p.leaf) then
			continue
		end
		if p.slot == show.slot and p.n == "FlatPlate" then
			p.text = "SHOW HOME"
		end
		p.slot = nil
		table.insert(out, p)
	end
	for _, flat in st.flats do
		local lit = flat == show
		for _, p in HomeRooms.flat(st, flat, lit) do
			table.insert(out, p)
		end
		if lit then
			for _, placed in Homes.starterFor(tier) do
				local it = Homes.item(placed.i)
				if it then
					local oa, ob = HomeTowers.toFloor(flat, placed.x, placed.z)
					local k = HomeRooms.kit(out, oa, ob, flat.yaw + (placed.r or 0) * math.pi / 2, 1)
					HomeFurniture.draw(k, it, if it.tint then Homes.PAINT[placed.c or 1] else nil)
				end
			end
		end
	end
end

-- The floor's pieces (Interiors' shape: n, s, u = a, y, v = b, w, h, d, c, m, solid, text, light).
-- The parts the lifts are called from are named "LiftCall".
function Floors.room(f: Floor): { Piece }
	local info = Floors.KINDS[f.kind]
	local roof = f.kind == "roof"
	local W, D, H = f.W, f.D, Floors.H
	local kit = Interiors.kit(W, D, H, f.seed)
	-- A homes storey: only the lift core is here (its flats and corridors: shared/HomeRooms).
	if f.homes and not roof then
		liftCore(kit, f, info, false)
		return kit.out, {}
	end
	if roof then
		-- The roof is shared/Rooftops' (parapet, lift lobby, terrace, plant).
		-- (A home tower's roof: the Crown Suite's helipad keeps its circle clear, and the
		-- penthouse's hot tub takes the terrace cell nearest the lift.)
		local padB = D / 2 - Floors.PAD_R - 2
		local skipped = Rooftops.build(kit, W, D, {
			keep = if f.helipad then { { 0, padB, Floors.PAD_R + 2 } } else nil,
			skip = if f.homes == "roof" then 1 else 0,
		})
		if f.helipad then
			helipad(kit, 0, padB)
		end
		if f.homes == "roof" and skipped[1] then
			hotTub(kit, skipped[1][1], skipped[1][2])
		end
		local people = Interiors.settle(kit, -W / 2 + 2, W / 2 - 2, -D / 2 + 2, D / 2 - 2, 0, 3)
		for i = #people, 1, -1 do
			local sp = people[i]
			local onPad = f.helipad and math.abs(sp.a) < Floors.PAD_R + 1 and math.abs(sp.b - padB) < Floors.PAD_R + 1
			if onPad or (not sp.seat and math.abs(sp.a - Floors.SPAWN[1]) < 5 and math.abs(sp.b - Floors.SPAWN[2]) < 6) then
				table.remove(people, i)
			end
		end
		return kit.out, people
	end
	local flatsTier = if f.kind == "apartments" or f.kind == "lofts" then Floors.flatsTier(W, D) else nil
	-- The floor slab (on the roof, a deck over the tower's top).
	kit:box("Floor", 0, -0.6, 0, W, 0.6, D, info.floor, info.mat, true)
	if not roof then
		-- (Solid, so the camera stays under it when you jump.)
		local ceiling = kit:box("Ceiling", 0, H - 0.3, 0, W, 0.3, D, "#f5f5f5", nil, true)
		-- (And the slab over it up to the next floor, so a jump that touches the ceiling can't
		-- swing the camera out over a ceiling a few tenths of a stud thick.)
		kit:box("Slab", 0, H, 0, W, Floors.STOREY - H - 0.1, D, "#9e9e9e", "Concrete", true)
		-- (The floor's light shines down from the whole ceiling: client/Interiors.make.)
		-- (Softer on an apartment storey: its hall and corridors have their own lights.)
		ceiling.light = if flatsTier then { range = 40, brightness = 0.6, colour = "#ffe0b8" } else { range = 60, brightness = 1.4, colour = "#ffe7c2" }
		local lights = if flatsTier then 0 else math.max(1, math.floor(W / 18))
		for i = 0, lights - 1 do
			kit:box("CeilingLight", -W / 2 + (i + 0.5) * W / lights, H - 0.45, 0, 2.4, 0.15, D - 10, "#fff8e1", "Neon")
		end
		-- Glass all round (the tower's own walls aren't drawn from inside, so it looks out over the
		-- city), a dark mullion every 10 studs and a sill.
		for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
			local alongA = side[2] ~= 0
			local len = if alongA then W else D
			local ga, gb = side[1] * (W / 2 - 0.2), side[2] * (D / 2 - 0.2)
			kit:box("Glass", ga, 0, gb, if alongA then len else 0.3, H, if alongA then 0.3 else len, "#9fc6dc", "Glass", true).t = 0.7
			kit:box("Sill", ga, 0, gb, if alongA then len else 0.8, 0.8, if alongA then 0.8 else len, info.wall, nil, true)
			local n = math.floor(len / 10)
			for i = 1, n - 1 do
				local o = -len / 2 + i * len / n
				kit:box("Mullion", if alongA then o else ga, 0.8, if alongA then gb else o, 0.4, H - 1.1, 0.4, "#37474f", "Metal")
			end
		end
	else
		-- A railing round the edge, a post every 8 studs.
		for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
			local alongA = side[2] ~= 0
			local len = if alongA then W else D
			local ga, gb = side[1] * (W / 2 - 0.3), side[2] * (D / 2 - 0.3)
			kit:box("Rail", ga, 3.8, gb, if alongA then len else 0.3, 0.3, if alongA then 0.3 else len, "#cfd8dc", "Metal")
			kit:box("RailGlass", ga, 0, gb, if alongA then len else 0.15, 3.8, if alongA then 0.15 else len, "#cfe6f2", "Glass", true).t = 0.6
			local n = math.floor(len / 8)
			for i = 0, n do
				local o = -len / 2 + i * len / n
				kit:box("RailPost", if alongA then o else ga, 0, if alongA then gb else o, 0.3, 4.1, 0.3, "#90a4ae", "Metal")
			end
		end
	end
	local coreW = liftCore(kit, f, info, roof)
	if flatsTier then
		flats(kit, f, flatsTier)
		return kit.out, {}
	end
	if f.helipad then
		helipad(kit, 0, D / 2 - Floors.PAD_R - 2)
	end
	-- The rooms: a cell of furniture (CELL across) in columns either side of the lift core, and in
	-- the middle column behind it and well out in front, all clear of the way out of the lift.
	local mods = MODULES[f.kind]
	local half = CELL / 2
	local cells = {}
	-- (The Crown Suite's helipad takes the far end, behind the lift: no cells there.)
	local padB = D / 2 - Floors.PAD_R - 2
	local function add(a: number, b: number)
		if f.helipad and math.abs(a) < Floors.PAD_R + half + 1 and math.abs(b - padB) < Floors.PAD_R + half + 1 then
			return
		end
		if math.abs(a) + half <= W / 2 - 1 and math.abs(b) + half <= D / 2 - 1 then
			table.insert(cells, { a, b, math.abs(a) + math.abs(b) })
		end
	end
	-- (Columns packed from the core out, each as many cells deep as fit, centred.)
	local side = coreW / 2 + 1
	local cols = math.floor((W / 2 - 1 - side) / CELL)
	local rows = math.floor((D - 2) / CELL)
	for k = 0, cols - 1 do
		local a = side + half + k * CELL
		for j = 0, rows - 1 do
			local b = -rows * CELL / 2 + (j + 0.5) * CELL
			add(a, b)
			add(-a, b)
		end
	end
	local j = 0
	while 5 + half + j * CELL + half <= D / 2 - 1 do
		add(0, -(5 + half + j * CELL))
		add(0, 16 + half + j * CELL)
		j += 1
	end
	table.sort(cells, function(x, y)
		return x[3] < y[3]
	end)
	-- Which of the kind's set pieces each cell gets, nearest the lift first (MIX: one bar in a
	-- restaurant, a meeting room and a break corner among the office desks...).
	local mix = MIX[f.kind]
	local shift = math.floor(kit:r(99) * #mix)
	-- (A restaurant's tables are many small pieces: fewer of them.)
	for c = 1, math.min(#cells, if f.kind == "restaurant" then 11 else MOST_CELLS) do
		local a, b = cells[c][1], cells[c][2]
		local pick = if c == 1 and f.kind == "restaurant" then 2 else mix[1 + (c - 1 + shift) % #mix]
		if c == 1 and f.homes == "roof" then
			-- A home tower's roof is its penthouse's terrace: a hot tub nearest the lift.
			hotTub(kit, a, b)
			continue
		end
		mods[pick](kit, a, b, c * 7)
	end
	-- Plants by the lift.
	for _, e in { -1, 1 } do
		M.plant(kit, e * (coreW / 2 + 2), 5.5, 1)
	end
	-- (Its people: client/InsidePeople. Standing ones keep out of the way out of the lift.)
	local people = Interiors.settle(kit, -W / 2 + 2, W / 2 - 2, -D / 2 + 2, D / 2 - 2, 0, if roof then 3 else 5)
	for i = #people, 1, -1 do
		local sp = people[i]
		local onPad = f.helipad and math.abs(sp.a) < Floors.PAD_R + 1 and math.abs(sp.b - padB) < Floors.PAD_R + 1
		if onPad or (not sp.seat and math.abs(sp.a - Floors.SPAWN[1]) < 5 and math.abs(sp.b - Floors.SPAWN[2]) < 6) then
			table.remove(people, i)
		end
	end
	return kit.out, people
end

return Floors
