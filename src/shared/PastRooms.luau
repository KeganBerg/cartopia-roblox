--!strict
-- The insides of the old town's shops (shared/PastTown), as they were kept in 1955: linoleum and
-- pressed-tin ceilings, panelled walls, glass-fronted counters with a brass till, ceiling fans, and
-- on the shelves whatever the shop sells. shared/Interiors builds them like any other business
-- (Interiors.unit): PastRooms.add gives it these kinds and what goes in each.

local PastRooms = {}

type Piece = { [string]: any }
type Kit = any
type Item = (kit: Kit, a: number, y: number, b: number, k: number) -> ()

local HALF_PI = math.pi / 2
local BRASS, WOOD, CREAM = "#c9a24a", "#7a4d2c", "#f6ecd2"

-- Every kind: the colours it's kept in. (label, awning, floor, wall as in Interiors.KINDS; panel:
-- its wainscot; fan: how many ceiling fans.)
PastRooms.KINDS = {
	["55hats"] = { label = "HATS", awning = "#2f7a6d", floor = "#c9a77a", wall = "#dfeee6", panel = "#2f7a6d" },
	["55soda"] = { label = "SODA", awning = "#b03a3a", floor = "#efe6d2", wall = "#fbe3dc", panel = "#b03a3a" },
	["55cones"] = { label = "ICE CREAM", awning = "#d0708a", floor = "#f3ead8", wall = "#fde6ec", panel = "#6fb8b0" },
	["55lunch"] = { label = "LUNCH", awning = "#2f7d8c", floor = "#e4ded0", wall = "#e2f0f0", panel = "#2f7d8c" },
	["55barber"] = { label = "BARBER", awning = "#2b4a7d", floor = "#d9d2c4", wall = "#e6edf4", panel = "#f4efe4" },
	["55hardware"] = { label = "HARDWARE", awning = "#3a4a5c", floor = "#a57f56", wall = "#e8d8b8", panel = "#5f4a34" },
	["55bakery"] = { label = "BAKERY", awning = "#b5663a", floor = "#d8c4a0", wall = "#fbefd8", panel = "#b5764a" },
	["55hotel"] = { label = "HOTEL", awning = "#5a2f3a", floor = "#7a3a44", wall = "#ecdcc0", panel = "#5e3a26" },
	["55records"] = { label = "RECORDS", awning = "#7a3a8c", floor = "#8a6a4a", wall = "#ece0f0", panel = "#7a3a8c" },
	["55dime"] = { label = "FIVE AND DIME", awning = "#b8372f", floor = "#c8ab7c", wall = "#fbeed6", panel = "#b8372f" },
	["55toys"] = { label = "TOYS", awning = "#c8872d", floor = "#c8ab7c", wall = "#fdf0cf", panel = "#3a7a9c" },
	["55candy"] = { label = "CANDY", awning = "#c8527a", floor = "#f0e4d4", wall = "#fde8ef", panel = "#c8527a" },
	["55shoes"] = { label = "SHOES", awning = "#3f5f4a", floor = "#8f3f3a", wall = "#e9eddd", panel = "#3f5f4a" },
	["55cycles"] = { label = "CYCLES", awning = "#1f6f8b", floor = "#a57f56", wall = "#dcebf0", panel = "#1f6f8b" },
	["55tv"] = { label = "TELEVISIONS", awning = "#24506b", floor = "#6f8a94", wall = "#e8e2d2", panel = "#6b4a30" },
	["55flowers"] = { label = "FLOWERS", awning = "#5b7f3f", floor = "#cdbfa4", wall = "#eef5e0", panel = "#5b7f3f" },
	["55books"] = { label = "BOOKS", awning = "#5d3b2a", floor = "#8a6242", wall = "#ecdfc4", panel = "#5d3b2a" },
	["55tailor"] = { label = "TAILOR", awning = "#35507e", floor = "#93704e", wall = "#e6e4dc", panel = "#4a3526" },
	["55grocer"] = { label = "GROCER", awning = "#3f6b3a", floor = "#b58f62", wall = "#f2ecd0", panel = "#3f6b3a" },
	["55chemist"] = { label = "PHARMACY", awning = "#1f7a73", floor = "#e6e4d8", wall = "#e4f3ee", panel = "#6b4a30" },
	["55watches"] = { label = "WATCHES", awning = "#2b2f4a", floor = "#5f4a5a", wall = "#e9e2ea", panel = "#2b2f4a" },
	["55cameras"] = { label = "CAMERAS", awning = "#4a4f5a", floor = "#9c8a70", wall = "#ece6d8", panel = "#4a4f5a" },
	["55sofas"] = { label = "FURNITURE", awning = "#6b3f5a", floor = "#a57f56", wall = "#f0e4ea", panel = "#6b3f5a" },
	["55bank"] = { label = "BANK", awning = "#2f4f3f", floor = "#d9d4c4", wall = "#ece8d8", panel = "#2f4f3f" },
	["55post"] = { label = "POST OFFICE", awning = "#2f4f7a", floor = "#c9bfa8", wall = "#eee8d6", panel = "#6b4a30" },
	["55laundry"] = { label = "LAUNDRY", awning = "#3a8f9c", floor = "#dfe4e0", wall = "#e6f4f5", panel = "#3a8f9c" },
	["55pianos"] = { label = "PIANOS", awning = "#3a2a3f", floor = "#7a5238", wall = "#ebe0d4", panel = "#3a2a3f" },
	["55gowns"] = { label = "DEPARTMENT STORE", awning = "#4a3a6b", floor = "#c9b79a", wall = "#efe8f6", panel = "#4a3a6b" },
	["55fishing"] = { label = "FISHING", awning = "#2f6b4f", floor = "#a57f56", wall = "#e4eee0", panel = "#2f6b4f" },
	["55optics"] = { label = "OPTICIAN", awning = "#2f3f5f", floor = "#d4ccba", wall = "#e8ecf2", panel = "#2f3f5f" },
	["55starlight"] = { label = "DINER", awning = "#c4303a", floor = "#f3ede0", wall = "#d8f0ec", panel = "#c4303a" },
} :: { [string]: { [string]: any } }

local SWEET = { "#e5484d", "#f2b632", "#5fae6b", "#ff8fb0", "#5aa3d8", "#f7f1e1", "#a86fc9", "#f08a3c" }
local MUTED = { "#a5403a", "#c8872d", "#3f6b4a", "#35507e", "#7a4a6b", "#d9c39a", "#2f7a73", "#8a5a34" }
local function pick(list: { string }, k: number): string
	return list[math.floor(math.abs(k) * 7 + math.floor(math.abs(k) / 100) * 3) % #list + 1]
end

-- ---- What every shop has ------------------------------------------------------------------------

local function basics(kit: Kit, info: { [string]: any })
	local W, D, H = kit.W, kit.D, kit.H
	-- Linoleum: a border and a runner from the door.
	local dark = info.panel
	for _, s in { -1, 1 } do
		kit:box("FloorBorder", s * (W / 2 - 1.2), 0.08, D / 2 + 0.25, 0.5, 0.03, D - 2, dark)
		-- Panelled walls to waist height with a rail, and a picture rail.
		kit:box("Wainscot", s * (W / 2 - 0.42), 0.08, D / 2 + 0.3, 0.14, 4, D - 1.4, dark, "Wood")
		kit:box("WainscotRail", s * (W / 2 - 0.5), 4.08, D / 2 + 0.3, 0.3, 0.28, D - 1.4, WOOD, "Wood")
		kit:box("PictureRail", s * (W / 2 - 0.42), 12.2, D / 2 + 0.3, 0.16, 0.22, D - 1.4, WOOD, "Wood")
		for k = 0, 4 do
			kit:box("WainscotPanel", s * (W / 2 - 0.53), 0.9, 4 + k * 5.4, 0.08, 2.4, 3.8, dark, "WoodPlanks")
		end
	end
	kit:box("FloorBorder", 0, 0.08, 1.5, W - 2.9, 0.03, 0.5, dark)
	-- The pressed-tin ceiling's ribs.
	for k = 1, 3 do
		kit:box("TinRib", 0, H - 0.5, k * D / 4, W - 0.8, 0.2, 0.4, "#e6e0d0", "Metal")
	end
	-- A slow fan, and glass globes on brass stems.
	kit:pole("FanStem", 0, H - 2.2, D / 2, 1.8, 0.2, BRASS, "Metal")
	kit:pole("FanHub", 0, H - 2.7, D / 2, 0.6, 1.1, BRASS, "Metal")
	for k = 0, 3 do
		local an = k * HALF_PI + 0.4
		local p = kit:box("FanBlade", math.sin(an) * 2.3, H - 2.5, D / 2 + math.cos(an) * 2.3, 0.8, 0.1, 3.8, WOOD, "Wood")
		p.ry = an
	end
	for _, s in { -1, 1 } do
		for _, b in { 8, D - 8 } do
			kit:pole("GlobeStem", s * W / 4, H - 2.4, b, 2, 0.12, BRASS, "Metal")
			kit:ball("GlobeLamp", s * W / 4, H - 3, b, 1.5, "#ffe9bd", "Neon")
		end
	end
	kit:box("DoorMat", 0, 0.08, 1.9, 5, 0.06, 2.2, "#4a3a2e", "Fabric")
	-- A round clock over the counter, and a calendar for July 1955.
	local clock = kit:pole("WallClock", W / 2 - 4, 10.4, D - 0.6, 0.2, 2, CREAM)
	clock.rz, clock.ry, clock.y = 0, HALF_PI, 11
	kit:box("ClockHand", W / 2 - 4, 11, D - 0.75, 0.12, 0.75, 0.05, "#2a2320")
	kit:box("ClockHand", W / 2 - 3.75, 10.95, D - 0.75, 0.5, 0.12, 0.05, "#2a2320")
	local open = kit:box("OpenSign", W / 2 - 4.6, 7.6, 0.7, 3, 1.3, 0.15, "#24302c", "Wood")
	open.text, open.tc, open.pad = "OPEN", "#ffe2a0", 0.14
	local back = kit:box("OpenBack", W / 2 - 4.6, 7.6, 0.82, 3, 1.3, 0.08, "#24302c", "Wood")
	back.ry = math.pi
	back.text, back.tc, back.pad = "COME AGAIN", "#ffe2a0", 0.14
	for _, e in { -1, 1 } do
		kit:rod("Cord", W / 2 - 4.6 + e * 1.2, (H + 8.9) / 2, 0.75, H - 8.9, 0.07, "#4a3a2e").rz = HALF_PI
	end
end

-- A brass till with its flags up.
local function till(kit: Kit, a: number, y: number, b: number)
	kit:box("Till", a, y, b, 1.5, 0.7, 1.3, "#8a5a34", "Wood")
	kit:box("TillBody", a, y + 0.7, b + 0.1, 1.4, 0.7, 0.9, BRASS, "Metal")
	kit:box("TillTop", a, y + 1.4, b + 0.2, 1.2, 0.6, 0.6, BRASS, "Metal")
	kit:box("TillFlag", a - 0.25, y + 1.95, b + 0.2, 0.3, 0.35, 0.06, CREAM)
	kit:box("TillFlag", a + 0.2, y + 1.95, b + 0.2, 0.3, 0.35, 0.06, CREAM)
	for r = 0, 1 do
		local p = kit:box("TillKeys", a, y + 0.8 + r * 0.25, b + 0.62 + (if r == 0 then 0.12 else 0), 1.1, 0.12, 0.2, CREAM)
		p.solid = false
	end
end

-- A shop counter across the back (its middle at a, b): a panelled base, a glass top case with goods
-- in, the till, someone serving behind.
local function counter(kit: Kit, a: number, b: number, len: number, c: string, goods: Item?)
	kit:box("Counter", a, 0, b, len, 2.2, 2.4, c, "Wood", true)
	for k = 0, math.floor(len / 2.6) - 1 do
		local n = math.floor(len / 2.6)
		kit:box("CounterPanel", a - len / 2 + (k + 0.5) * len / n, 0.45, b - 1.24, len / n - 0.6, 1.4, 0.1, WOOD, "WoodPlanks")
	end
	kit:box("CaseBase", a, 2.2, b, len, 0.12, 2.4, CREAM)
	kit:box("CaseGlass", a, 2.3, b - 1.15, len, 1.3, 0.1, "#dff1f7", "Glass").t = 0.6
	for _, e in { -1, 1 } do
		kit:box("CaseEnd", a + e * (len / 2 - 0.1), 2.2, b, 0.2, 1.4, 2.4, WOOD, "Wood")
	end
	kit:box("CounterTop", a, 3.6, b, len + 0.3, 0.2, 2.7, "#efe4cc", "Marble", true)
	if goods then
		local n = math.max(3, math.floor((len - 1) / 1.5))
		for k = 0, n - 1 do
			goods(kit, a - len / 2 + 0.8 + (k + 0.5) * (len - 1.6) / n, 2.32, b - 0.3, k)
		end
	end
	till(kit, a + len / 2 - 1.6, 3.8, b)
	kit:spot(a - len / 4, b + 2.4, 0, -1, nil, "staff")
	kit:spot(a - len / 4 + 0.8, b - 2.6, 0, 1)
end

-- Wooden shelves on a side wall (-1 | 1), from b0 to b1, over a run of cupboards.
local function wall(kit: Kit, side: number, b0: number, b1: number, levels: number, step: number, item: Item, c: string?)
	local W = kit.W
	local len, mid = b1 - b0, (b0 + b1) / 2
	local at = side * (W / 2 - 1.5)
	kit:box("Cupboards", at, 0.08, mid, 1.9, 2.6, len, c or WOOD, "Wood", true)
	for k = 0, math.floor(len / 3) - 1 do
		local n = math.floor(len / 3)
		local v = b0 + (k + 0.5) * len / n
		kit:box("CupboardDoor", at - side * 0.98, 0.5, v, 0.1, 1.9, len / n - 0.4, c or WOOD, "WoodPlanks")
		kit:ball("CupboardKnob", at - side * 1.08, 1.5, v + len / n * 0.32, 0.2, BRASS, "Metal")
	end
	for l = 0, levels - 1 do
		local y = 2.7 + l * 2.2
		kit:box("WallShelf", at + side * 0.2, y, mid, 1.6, 0.18, len, WOOD, "Wood")
		local n = math.floor(len / step)
		for i = 0, n - 1 do
			item(kit, at + side * 0.2, y + 0.18, b0 + (i + 0.5) * len / n, l * 100 + i + (if side > 0 then 40 else 0))
		end
	end
	for _, v in { b0 + 0.1, b1 - 0.1 } do
		kit:box("ShelfPost", at + side * 0.2, 2.7, v, 1.6, levels * 2.2, 0.2, WOOD, "Wood")
	end
	kit:box("ShelfCrown", at + side * 0.1, 2.7 + levels * 2.2, mid, 1.9, 0.4, len + 0.4, WOOD, "Wood")
end

-- The same across the back wall.
local function back(kit: Kit, a0: number, a1: number, levels: number, step: number, item: Item, c: string?)
	local D = kit.D
	local len, mid = a1 - a0, (a0 + a1) / 2
	local at = D - 1.5
	kit:box("Cupboards", mid, 0.08, at, len, 2.6, 1.7, c or WOOD, "Wood", true)
	for l = 0, levels - 1 do
		local y = 2.7 + l * 2.2
		kit:box("WallShelf", mid, y, at + 0.1, len, 0.18, 1.5, WOOD, "Wood")
		local n = math.floor(len / step)
		for i = 0, n - 1 do
			item(kit, a0 + (i + 0.5) * len / n, y + 0.18, at + 0.1, l * 100 + i + 70)
		end
	end
	for _, u in { a0 + 0.1, a1 - 0.1 } do
		kit:box("ShelfPost", u, 2.7, at + 0.1, 0.2, levels * 2.2, 1.5, WOOD, "Wood")
	end
	kit:box("ShelfCrown", mid, 2.7 + levels * 2.2, at, len + 0.4, 0.4, 1.8, WOOD, "Wood")
end

-- A round pedestal table with something on it.
local function pedestal(kit: Kit, a: number, b: number, r: number, h: number, c: string)
	kit:pole("PedestalFoot", a, 0.08, b, 0.2, r * 0.7, BRASS, "Metal")
	kit:pole("PedestalStem", a, 0.1, b, h, 0.35, BRASS, "Metal")
	kit:pole("PedestalTop", a, h, b, 0.2, r, c, "Wood", true)
end

-- A red-topped chrome stool, its sitter facing (fa, fb).
local function stool(kit: Kit, a: number, b: number, c: string, fa: number, fb: number)
	kit:pole("StoolFoot", a, 0.08, b, 0.15, 1.2, "#cfd8de", "Metal")
	kit:pole("StoolStem", a, 0.1, b, 2.3, 0.28, "#cfd8de", "Metal")
	kit:pole("StoolRing", a, 2.25, b, 0.25, 1.56, "#cfd8de", "Metal")
	kit:pole("StoolSeat", a, 2.45, b, 0.3, 1.46, c, "Fabric")
	kit:spot(a, b, fa, fb, 2.75)
end

-- A bentwood chair, facing (fa, fb).
local function chair(kit: Kit, a: number, b: number, fa: number, fb: number, c: string)
	kit:chair("Seat", a, 0.08, b, 1.7, 2, 1.7, c, "Fabric", false, fa, fb)
	kit:spot(a, b, fa, fb, 2.1)
end

-- A framed board on the back wall, words on it.
local function board(kit: Kit, a: number, y: number, w: number, h: number, c: string, text: string, tc: string)
	kit:box("BoardFrame", a, y - 0.2, kit.D - 0.55, w + 0.4, h + 0.4, 0.2, WOOD, "Wood")
	local p = kit:box("Board", a, y, kit.D - 0.72, w, h, 0.14, c, "Wood")
	p.text, p.tc, p.pad = text, tc, 0.12
end

-- A poster on a side wall, its words read from in the room.
local function poster(kit: Kit, side: number, b: number, y: number, w: number, h: number, c: string, text: string, tc: string)
	local u = side * (kit.W / 2 - 0.5)
	local f = kit:box("PosterFrame", u + side * 0.06, y - 0.15, b, w + 0.3, h + 0.3, 0.1, WOOD, "Wood")
	f.ry = side * HALF_PI
	local p = kit:box("Poster", u, y, b, w, h, 0.12, c)
	p.ry = side * HALF_PI
	p.text, p.tc, p.pad = text, tc, 0.1
end

-- ---- Goods --------------------------------------------------------------------------------------

local function hat(kit: Kit, a: number, y: number, b: number, k: number)
	local c = pick(MUTED, k)
	kit:pole("HatBrim", a, y, b, 0.1, 1.5, c, "Fabric")
	kit:pole("HatCrown", a, y + 0.1, b, 0.6, 0.85, c, "Fabric")
	kit:pole("HatBand", a, y + 0.12, b, 0.18, 0.9, pick(SWEET, k + 3), "Fabric")
end
local function jar(kit: Kit, a: number, y: number, b: number, k: number)
	kit:pole("Jar", a, y, b, 1, 0.8, "#e6f3f6", "Glass").t = 0.5
	kit:pole("JarFill", a, y + 0.05, b, 0.75, 0.68, pick(SWEET, k), "SmoothPlastic")
	kit:pole("JarLid", a, y + 1, b, 0.16, 0.7, BRASS, "Metal")
end
local function tin(kit: Kit, a: number, y: number, b: number, k: number)
	local c = pick(MUTED, k)
	for j = 0, 1 do
		kit:pole("Tin", a, y + j * 0.75, b, 0.72, 0.7, if j == 0 then c else pick(MUTED, k + 5), "Metal")
	end
end
local function packet(kit: Kit, a: number, y: number, b: number, k: number)
	local h = 0.9 + (k % 3) * 0.25
	kit:box("Packet", a, y, b, 0.8, h, 0.7, pick(SWEET, k), "SmoothPlastic")
	kit:box("PacketLabel", a, y + h * 0.3, b, 0.84, h * 0.34, 0.74, CREAM, "SmoothPlastic")
end
local function bottle(kit: Kit, a: number, y: number, b: number, k: number)
	local c = ({ "#6b3f1f", "#2f6b4f", "#3a6f9c", "#d9e6e0" })[k % 4 + 1]
	kit:pole("Bottle", a, y, b, 0.8, 0.5, c, "Glass")
	kit:pole("BottleNeck", a, y + 0.8, b, 0.35, 0.22, c, "Glass")
	kit:pole("BottleLabel", a, y + 0.2, b, 0.35, 0.53, CREAM, "SmoothPlastic")
end
local function books(kit: Kit, a: number, y: number, b: number, k: number)
	-- (Three spines, one leaning; along the wall whichever way the shelf runs.)
	local side = math.abs(a) > kit.W / 2 - 3
	for j = 0, 2 do
		local h = 1.2 + ((k + j) % 3) * 0.18
		local o = (j - 1) * 0.42
		kit:box("Book", if side then a else a + o, y, if side then b + o else b, if side then 1 else 0.38, h, if side then 0.38 else 1, pick(MUTED, k * 3 + j), "Fabric")
	end
end
local function shoePair(kit: Kit, a: number, y: number, b: number, k: number)
	local c = ({ "#3a2418", "#8a4a2a", "#1f1d1c", "#a5403a", "#f0e6d0" })[k % 5 + 1]
	local side = math.abs(a) > kit.W / 2 - 3
	for _, e in { -0.24, 0.24 } do
		kit:box("Shoe", if side then a else a + e, y, if side then b + e else b, if side then 1.1 else 0.38, 0.34, if side then 0.38 else 1.1, c, "Fabric")
		kit:box("ShoeHeel", if side then a + (if a > 0 then 0.3 else -0.3) else a + e, y + 0.3, if side then b + e else b + 0.3, if side then 0.45 else 0.36, 0.3, if side then 0.36 else 0.45, c, "Fabric")
	end
end
local function loaf(kit: Kit, a: number, y: number, b: number, k: number)
	local kind = k % 3
	if kind == 0 then
		local p = kit:ball("Loaf", a, y + 0.4, b, 1, "#c98a4a", "Fabric")
		p.s, p.w, p.h, p.d = "Egg", 1.3, 0.8, 1
	elseif kind == 1 then
		kit:pole("Pie", a, y, b, 0.3, 1.2, "#d9a45a", "Fabric")
		kit:pole("PieFill", a, y + 0.28, b, 0.08, 0.95, "#a5303a", "SmoothPlastic")
	else
		kit:pole("Cake", a, y, b, 0.7, 1.1, pick(SWEET, k), "SmoothPlastic")
		kit:pole("Icing", a, y + 0.65, b, 0.18, 1.18, "#fff6ea", "SmoothPlastic")
		kit:ball("Cherry", a, y + 0.95, b, 0.26, "#d9303a")
	end
end
local function flower(kit: Kit, a: number, y: number, b: number, k: number)
	kit:pole("Vase", a, y, b, 0.8, 0.55, ({ "#5aa3d8", "#e9e2d0", "#8fbf7a" })[k % 3 + 1], "Glass")
	for j = 0, 2 do
		local an = j * 2.1 + k
		kit:ball("Flower", a + math.sin(an) * 0.3, y + 1.15 + j * 0.12, b + math.cos(an) * 0.3, 0.55, pick(SWEET, k), "Fabric")
	end
end
local function toy(kit: Kit, a: number, y: number, b: number, k: number)
	local q = k % 4
	if q == 0 then -- a bear
		kit:ball("Bear", a, y + 0.45, b, 0.9, "#a5703f", "Fabric")
		kit:ball("BearHead", a, y + 1.1, b, 0.65, "#a5703f", "Fabric")
		for _, e in { -0.24, 0.24 } do
			kit:ball("BearEar", a + e, y + 1.42, b, 0.24, "#7a4d2c", "Fabric")
		end
	elseif q == 1 then -- blocks
		kit:box("ToyBlock", a - 0.25, y, b, 0.5, 0.5, 0.5, "#e5484d", "Wood")
		kit:box("ToyBlock", a + 0.28, y, b, 0.5, 0.5, 0.5, "#5aa3d8", "Wood")
		kit:box("ToyBlock", a, y + 0.5, b, 0.5, 0.5, 0.5, "#f2b632", "Wood")
	elseif q == 2 then -- a ball
		kit:ball("ToyBall", a, y + 0.5, b, 1, pick(SWEET, k), "SmoothPlastic")
		kit:pole("ToyBallBand", a, y + 0.4, b, 0.2, 1.03, CREAM, "SmoothPlastic")
	else -- a tin rocket
		kit:pole("Rocket", a, y + 0.2, b, 1, 0.5, "#c8372d", "Metal")
		kit:ball("RocketNose", a, y + 1.25, b, 0.48, "#f2b632", "Metal")
		kit:box("RocketFins", a, y, b, 0.95, 0.4, 0.12, "#3a6f9c", "Metal")
		kit:box("RocketFins", a, y, b, 0.12, 0.4, 0.95, "#3a6f9c", "Metal")
	end
end
local function camera(kit: Kit, a: number, y: number, b: number, k: number)
	local side = math.abs(a) > kit.W / 2 - 3
	local s = if a > 0 then -1 else 1
	kit:box("CameraBody", a, y, b, if side then 0.5 else 1, 0.7, if side then 1 else 0.5, if k % 2 == 0 then "#26221f" else "#7a4d2c", "Fabric")
	local l = kit:rod("CameraLens", if side then a + s * 0.35 else a, y + 0.34, if side then b else b - 0.35, 0.35, 0.45, "#cfd8de", "Metal")
	l.ry = if side then 0 else HALF_PI
	kit:box("CameraTop", a, y + 0.7, b, if side then 0.3 else 0.5, 0.18, if side then 0.5 else 0.3, "#cfd8de", "Metal")
end
local function clockItem(kit: Kit, a: number, y: number, b: number, k: number)
	local side = math.abs(a) > kit.W / 2 - 3
	local s = if a > 0 then -1 else 1
	kit:box("MantelClock", a, y, b, if side then 0.7 else 1.2, 1.1, if side then 1.2 else 0.7, pick({ "#5e3a26", "#8a5a34", "#2b2f4a" }, k), "Wood")
	local f = kit:rod("ClockFace", if side then a + s * 0.36 else a, y + 0.6, if side then b else b - 0.36, 0.06, 0.75, CREAM)
	f.ry = if side then 0 else HALF_PI
	kit:box("ClockFoot", a, y, b, if side then 0.9 else 1.5, 0.14, if side then 1.5 else 0.9, BRASS, "Metal")
end
local function radioItem(kit: Kit, a: number, y: number, b: number, k: number)
	local side = math.abs(a) > kit.W / 2 - 3
	local s = if a > 0 then -1 else 1
	local c = ({ "#6b3f24", "#b03a3a", "#e6d6b4", "#2f7d8c" })[k % 4 + 1]
	kit:box("Radio", a, y, b, if side then 0.9 else 1.8, 1.2, if side then 1.8 else 0.9, c, "SmoothPlastic")
	kit:box("RadioDial", if side then a + s * 0.47 else a + 0.4, y + 0.55, if side then b + 0.4 else b - 0.47, if side then 0.06 else 0.7, 0.45, if side then 0.7 else 0.06, "#ffe2a0", "Neon")
	kit:box("RadioCloth", if side then a + s * 0.47 else a - 0.4, y + 0.25, if side then b - 0.4 else b - 0.47, if side then 0.06 else 0.7, 0.8, if side then 0.7 else 0.06, "#c9a77a", "Fabric")
end
local function tool(kit: Kit, a: number, y: number, b: number, k: number)
	if k % 2 == 0 then
		kit:pole("PaintTin", a, y, b, 0.9, 0.85, "#aeb7bc", "Metal")
		kit:pole("PaintBand", a, y + 0.2, b, 0.45, 0.88, pick(SWEET, k), "SmoothPlastic")
	else
		kit:box("NailBox", a, y, b, 1, 0.6, 0.9, "#c9a77a", "SmoothPlastic")
		kit:box("NailLabel", a, y + 0.14, b, 1.04, 0.26, 0.94, pick(MUTED, k), "SmoothPlastic")
	end
end
local function eyeglasses(kit: Kit, a: number, y: number, b: number, k: number)
	local c = ({ "#26221f", "#8a5a34", "#a5403a", "#35507e" })[k % 4 + 1]
	kit:box("GlassesStand", a, y, b, 0.3, 0.5, 0.3, WOOD, "Wood")
	for _, e in { -0.32, 0.32 } do
		local r = kit:rod("GlassesRim", a, y + 0.7, b, 0.08, 0.5, c)
		if math.abs(a) > kit.W / 2 - 3 then
			r.v = b + e
		else
			r.u, r.ry = a + e, HALF_PI
		end
	end
end
local function lure(kit: Kit, a: number, y: number, b: number, k: number)
	kit:box("TackleBox", a, y, b, 1.1, 0.6, 1, ({ "#2f6b4f", "#a5403a", "#35507e" })[k % 3 + 1], "Metal")
	kit:ball("Float", a - 0.2, y + 0.75, b, 0.35, "#e5484d")
	kit:ball("Float", a + 0.25, y + 0.75, b + 0.15, 0.3, CREAM)
end
local function parcel(kit: Kit, a: number, y: number, b: number, k: number)
	local h = 0.8 + (k % 3) * 0.3
	kit:box("Parcel", a, y, b, 1.1, h, 1, if k % 2 == 0 then "#b98d5c" else "#c9a27a", "SmoothPlastic")
	kit:box("ParcelString", a, y, b, 0.1, h + 0.03, 1.04, CREAM, "Fabric")
	kit:box("ParcelString", a, y + h / 2 - 0.05, b, 1.14, 0.1, 1.04, CREAM, "Fabric")
end
local function linen(kit: Kit, a: number, y: number, b: number, k: number)
	for j = 0, 2 do
		kit:box("Linen", a, y + j * 0.42, b, 1.15, 0.38, 1.1, ({ "#f6f2e6", "#8fc1d4", "#f2c9c9", "#f2e2a8" })[(k + j) % 4 + 1], "Fabric")
	end
end
local function cloth(kit: Kit, a: number, y: number, b: number, k: number)
	-- (Bolts of cloth lying end on.)
	for j = 0, 2 do
		local r = kit:rod("ClothBolt", a, y + 0.32 + (if j == 2 then 0.55 else 0), b, 1.3, 0.6, pick(MUTED, k * 3 + j), "Fabric")
		local o = ({ -0.32, 0.32, 0 })[j + 1]
		if math.abs(a) > kit.W / 2 - 3 then
			r.v = b + o
		else
			r.u, r.ry = a + o, HALF_PI
		end
	end
end
local function record(kit: Kit, a: number, y: number, b: number, k: number)
	local side = math.abs(a) > kit.W / 2 - 3
	local s = if a > 0 then -1 else 1
	kit:box("RecordSleeve", a, y, b, if side then 0.14 else 1.5, 1.5, if side then 1.5 else 0.14, pick(SWEET, k), "SmoothPlastic")
	local d = kit:rod("RecordDisc", if side then a + s * 0.1 else a, y + 0.75, if side then b else b - 0.1, 0.06, 1.05, "#1d1b1f")
	d.ry = if side then 0 else HALF_PI
	local l = kit:rod("RecordLabel", if side then a + s * 0.13 else a, y + 0.75, if side then b else b - 0.13, 0.06, 0.4, pick(SWEET, k + 3))
	l.ry = if side then 0 else HALF_PI
end

-- ---- Each shop ----------------------------------------------------------------------------------

local ROOM: { [string]: (kit: Kit, info: { [string]: any }) -> () } = {}

-- A shop of goods: both side walls and the back shelved with `item`, a counter across the back.
local function goodsShop(kit: Kit, info: { [string]: any }, item: Item, step: number, case: Item?, words: string)
	local W, D = kit.W, kit.D
	wall(kit, -1, 5, D - 8, 3, step, item, info.panel)
	wall(kit, 1, 7, D - 8, 3, step, item, info.panel)
	-- (The back shelves stop short of the board beside them.)
	back(kit, -W / 2 + 3, math.min(3, W / 2 - 10), 3, step, item, info.panel)
	counter(kit, -1, D - 7, W * 0.5, info.panel, case or item)
	board(kit, W / 2 - 6.4, 6.6, 6, 2.6, info.awning, words, "#fff1c9")
end

-- A dress form in a full-skirted frock.
local function frock(kit: Kit, a: number, b: number, c: string, c2: string)
	kit:pole("FormFoot", a, 0.08, b, 0.16, 1.5, WOOD, "Wood")
	kit:pole("FormStem", a, 0.1, b, 1.4, 0.2, BRASS, "Metal")
	for j = 0, 4 do
		kit:pole("Skirt", a, 1.2 + j * 0.42, b, 0.44, 3 - j * 0.42, c, "Fabric")
	end
	kit:pole("Sash", a, 3.3, b, 0.24, 1.12, c2, "Fabric")
	kit:pole("Bodice", a, 3.5, b, 1.2, 1.2, c, "Fabric")
	kit:box("Shoulders", a, 4.5, b, 1.7, 0.3, 0.8, c, "Fabric")
	kit:pole("FormNeck", a, 4.7, b, 0.5, 0.45, "#e9d9bd", "Fabric")
	kit:ball("FormKnob", a, 5.3, b, 0.3, BRASS, "Metal")
end

ROOM["55hats"] = function(kit, info)
	goodsShop(kit, info, hat, 2, hat, "HATS\nFOR EVERY HEAD")
	-- Two hat trees by the window and a mirror.
	for i, a in { -kit.W / 4 + 0.6, kit.W / 4 } do
		kit:pole("HatTreeFoot", a, 0.08, 6 + i, 0.2, 1.8, WOOD, "Wood")
		kit:pole("HatTree", a, 0.1, 6 + i, 5.4, 0.25, WOOD, "Wood", true)
		hat(kit, a, 5.5, 6 + i, i * 3)
		for j = 0, 2 do
			local an = j * 2.1
			kit:ball("HatPeg", a + math.sin(an) * 0.7, 3.9, 6 + i + math.cos(an) * 0.7, 0.3, WOOD, "Wood")
			hat(kit, a + math.sin(an) * 0.95, 4, 6 + i + math.cos(an) * 0.95, i * 5 + j)
		end
	end
	pedestal(kit, 0.2, 13, 3.4, 2.4, "#efe4cc")
	hat(kit, -0.6, 2.6, 12.6, 9)
	hat(kit, 0.9, 2.6, 13.4, 14)
	kit:box("TableMirror", 0.2, 2.6, 14, 1.2, 1.7, 0.14, "#dff1f7", "Glass")
end

local function gowns(kit: Kit, info: { [string]: any }, words: string)
	local W, D = kit.W, kit.D
	wall(kit, -1, 6, D - 8, 3, 2.2, linen, info.panel)
	-- Frocks on a rail down the other side.
	local ra = W / 2 - 2.2
	for _, v in { 7, D - 9 } do
		kit:pole("RailPost", ra, 0.08, v, 5.4, 0.22, BRASS, "Metal")
	end
	local bar = kit:rod("FrockRail", ra, 5.4, (7 + D - 9) / 2, D - 16, 0.2, BRASS, "Metal")
	bar.ry = HALF_PI
	for k = 0, 10 do
		local v = 7.7 + k * (D - 17.4) / 10
		kit:box("Hanger", ra, 5.1, v, 1.5, 0.12, 0.1, WOOD, "Wood")
		kit:box("FrockTop", ra, 3.9, v, 1.4, 1.2, 0.5, pick(SWEET, k * 3 + 1), "Fabric")
		kit:box("FrockSkirt", ra, 1.7, v, 2, 2.2, 0.7, pick(SWEET, k * 3 + 1), "Fabric")
	end
	frock(kit, -W / 4, 6, "#c4506a", "#fff1e0")
	frock(kit, W / 4 - 1, 5.6, "#2f7a8c", "#f2d27a")
	frock(kit, -3.4, 14, "#f2b632", "#7a3a2a")
	counter(kit, -W / 2 + 9, D - 6, 9, info.panel, linen)
	board(kit, 3, 6.6, 7, 2.6, info.awning, words, "#fff1c9")
	kit:box("FitMirror", W / 2 - 3.6, 0.5, D - 2, 3, 7, 0.25, "#dff1f7", "Glass", true)
	kit:box("FitMirrorFrame", W / 2 - 3.6, 0.2, D - 1.8, 3.6, 7.7, 0.25, WOOD, "Wood")
end
ROOM["55gowns"] = function(kit, info)
	gowns(kit, info, "LADIES\nFASHIONS")
end

ROOM["55tailor"] = function(kit, info)
	local W, D = kit.W, kit.D
	wall(kit, -1, 5, D - 8, 3, 2.2, cloth, info.panel)
	back(kit, -W / 2 + 3, 2, 3, 2.2, cloth, info.panel)
	counter(kit, -W / 4 + 1, D - 7, W * 0.42, info.panel, cloth)
	-- Suits on forms, and the sewing machine on its iron treadle.
	for i, c in { "#35507e", "#4a4a4a" } do
		local a, b = W / 2 - 4 - (i - 1) * 4, 6
		kit:pole("FormFoot", a, 0.08, b, 0.16, 1.5, WOOD, "Wood")
		kit:pole("FormStem", a, 0.1, b, 2.2, 0.2, BRASS, "Metal")
		kit:box("Jacket", a, 2.1, b, 1.8, 2.5, 1, c, "Fabric")
		kit:box("Shirt", a, 3.1, b - 0.52, 0.6, 1.5, 0.06, "#f6f2e6", "Fabric")
		kit:box("Tie", a, 3, b - 0.57, 0.2, 1.4, 0.06, "#a5403a", "Fabric")
		for _, e in { -1.1, 1.1 } do
			kit:box("Sleeve", a + e, 2.2, b, 0.5, 2.3, 0.8, c, "Fabric")
		end
		kit:pole("FormNeck", a, 4.6, b, 0.5, 0.45, "#e9d9bd", "Fabric")
	end
	local sa, sb = W / 2 - 4.4, 15
	kit:legged("SewTable", sa, 0.08, sb, 4.4, 3, 2, WOOD, "Wood", true, "#26221f")
	kit:box("SewBase", sa, 3.08, sb, 2, 0.24, 0.9, "#1d1b1f", "Metal")
	kit:box("SewArm", sa + 0.1, 4.1, sb, 1.8, 0.4, 0.5, "#1d1b1f", "Metal")
	kit:box("SewPost", sa + 0.8, 3.3, sb, 0.4, 1, 0.5, "#1d1b1f", "Metal")
	kit:box("SewHead", sa - 0.7, 3.5, sb, 0.4, 0.9, 0.45, "#1d1b1f", "Metal")
	kit:rod("SewWheel", sa + 1.15, 4.2, sb, 0.16, 0.9, BRASS, "Metal")
	kit:box("SewCloth", sa - 0.9, 3.1, sb - 0.2, 1.8, 0.08, 1.6, "#35507e", "Fabric")
	chair(kit, sa, sb + 2.4, 0, -1, "#8a5a34")
	board(kit, W / 2 - 6, 6.6, 6, 2.6, info.awning, "SUITS\nCUT TO FIT", "#fff1c9")
	poster(kit, 1, 15, 5.4, 3, 4, "#e9dcbf", "THE\n1955\nCUT", "#35507e")
end

-- A soda counter: stools along a marble bar, the fountain's taps, a mirror and tall glasses behind.
local function sodaBar(kit: Kit, info: { [string]: any }, words: string, food: boolean)
	local W, D = kit.W, kit.D
	local seat = info.awning
	local len = W - 9
	local b = D - 8
	kit:box("Bar", 0, 0, b, len, 3.4, 2, info.panel, "SmoothPlastic", true)
	for r = 0, 2 do
		kit:box("BarStripe", 0, 0.7 + r * 0.8, b - 1.04, len, 0.2, 0.1, "#cfd8de", "Metal")
	end
	kit:box("BarTop", 0, 3.4, b - 0.2, len + 0.4, 0.28, 2.8, "#f3efe6", "Marble", true)
	kit:box("BarEdge", 0, 3.42, b - 1.65, len + 0.4, 0.2, 0.12, "#cfd8de", "Metal")
	kit:rod("FootRail", 0, 0.6, b - 1.5, len, 0.2, BRASS, "Metal")
	local n = math.floor(len / 3.2)
	for k = 0, n - 1 do
		stool(kit, -len / 2 + (k + 0.5) * len / n, b - 3, seat, 0, 1)
	end
	-- The fountain: a chrome dome with three swan-neck taps; malt mixers; straws, cherries, napkins.
	kit:box("Fountain", 0, 3.7, b + 0.2, 3, 1.1, 1, "#cfd8de", "Metal")
	kit:box("FountainBadge", 0, 4, b - 0.33, 1.6, 0.5, 0.08, info.awning, "SmoothPlastic")
	for _, e in { -1, 0, 1 } do
		kit:pole("Tap", e, 4.8, b + 0.2, 1, 0.16, "#cfd8de", "Metal")
		kit:box("TapNeck", e, 5.7, b - 0.1, 0.14, 0.14, 0.7, "#cfd8de", "Metal")
		kit:ball("TapKnob", e, 5.95, b + 0.2, 0.32, ({ "#e5484d", "#26221f", "#f2b632" })[e + 2], "SmoothPlastic")
	end
	for _, e in { -1, 1 } do
		local a = e * len * 0.3
		kit:pole("Straws", a, 3.7, b - 0.6, 0.9, 0.5, "#e6f3f6", "Glass").t = 0.4
		kit:pole("StrawTops", a, 4, b - 0.6, 1, 0.34, "#e5484d", "SmoothPlastic")
		kit:box("Napkins", a + 1.2, 3.7, b - 0.6, 0.6, 0.6, 0.5, "#cfd8de", "Metal")
		kit:box("MaltBase", a, 3.7, b + 0.5, 0.8, 0.3, 0.8, "#6fb8b0", "Metal")
		kit:box("MaltPost", a, 4, b + 0.75, 0.4, 1.5, 0.3, "#6fb8b0", "Metal")
		kit:box("MaltHead", a, 5.3, b + 0.5, 0.6, 0.5, 0.8, "#6fb8b0", "Metal")
		kit:pole("MaltCup", a, 4, b + 0.4, 0.9, 0.5, "#cfd8de", "Metal")
	end
	for k = 0, 2 do
		-- A sundae, a soda float, a slice under glass.
		local a = -len / 2 + 2 + k * len / 3
		if food and k == 1 then
			kit:pole("CakeStand", a, 3.7, b - 0.7, 0.4, 0.4, "#e6f3f6", "Glass")
			kit:pole("CakePlate", a, 4.1, b - 0.7, 0.1, 1.5, "#e6f3f6", "Glass")
			loaf(kit, a, 4.2, b - 0.7, 1)
		else
			kit:pole("Float", a, 3.7, b - 0.8, 0.9, 0.5, ({ "#7a4a2c", "#ff8fb0", "#5fae6b" })[k + 1], "Glass")
			kit:ball("Scoop", a, 4.75, b - 0.8, 0.55, "#fff6e4")
			kit:ball("Cherry", a, 5.08, b - 0.8, 0.2, "#d9303a")
		end
	end
	-- Behind: a long mirror, glass shelves of sundae glasses, the board.
	kit:box("BackBar", 0, 0.08, D - 1.6, len, 3, 1.8, info.panel, "Wood", true)
	kit:box("BackBarTop", 0, 3.08, D - 1.6, len + 0.3, 0.2, 2, "#f3efe6", "Marble")
	kit:box("BarMirror", 0, 3.6, D - 0.6, len, 3.6, 0.16, "#cfe6ec", "Glass")
	kit:box("MirrorFrame", 0, 7.2, D - 0.6, len + 0.4, 0.3, 0.3, "#cfd8de", "Metal")
	kit:box("GlassShelf", 0, 5.3, D - 1.1, len, 0.1, 1, "#dff1f7", "Glass")
	local g = math.floor(len / 1.7)
	for k = 0, g - 1 do
		local a = -len / 2 + (k + 0.5) * len / g
		kit:pole("SundaeGlass", a, 5.4, D - 1.1, 0.8, 0.5, pick(SWEET, k), "Glass").t = 0.25
		if k % 2 == 0 then
			jar(kit, a, 3.3, D - 1.6, k)
		end
	end
	board(kit, 0, 8, math.min(len, 14), 3, info.awning, words, "#fff6e0")
	kit:spot(-len / 5, b + 2.3, 0, -1, nil, "staff")
	kit:spot(len / 5, b + 2.3, 0, -1, nil, "staff")
	-- Two booths by the window: high-backed benches with a table between.
	for _, s in { -1, 1 } do
		local a = s * (W / 2 - 3.2)
		kit:box("BoothTable", a, 2.6, 9, 4.2, 0.2, 2.4, "#f3efe6", "Marble", true)
		kit:pole("BoothLeg", a, 0.08, 9, 2.6, 0.4, "#cfd8de", "Metal")
		kit:box("Shaker", a + 1.4, 2.8, 9, 0.3, 0.5, 0.3, "#cfd8de", "Metal")
		for _, e in { -1, 1 } do
			kit:box("BoothSeat", a, 0.08, 9 + e * 2.7, 4.2, 1.7, 1.8, seat, "Fabric", true)
			kit:box("BoothBack", a, 1.78, 9 + e * 3.4, 4.2, 2.6, 0.5, seat, "Fabric")
			kit:box("BoothTrim", a, 4.38, 9 + e * 3.4, 4.3, 0.16, 0.6, "#cfd8de", "Metal")
			kit:spot(a, 9 + e * 2.6, 0, -e, 1.8)
		end
	end
	-- A jukebox glowing in the corner.
	local ja, jb = W / 2 - 2.2, D - 13.4
	kit:box("Jukebox", ja, 0.08, jb, 1.8, 4.4, 2.8, "#6b3f24", "Wood", true)
	local arch = kit:rod("JukeArch", ja, 4.4, jb, 1.8, 2.8, "#6b3f24", "Wood")
	arch.solid = false
	kit:box("JukeGlow", ja - 0.93, 0.8, jb - 1.1, 0.08, 3.6, 0.35, "#ff8a4a", "Neon")
	kit:box("JukeGlow", ja - 0.93, 0.8, jb + 1.1, 0.08, 3.6, 0.35, "#ff8a4a", "Neon")
	kit:box("JukeGrille", ja - 0.93, 0.8, jb, 0.08, 1.7, 1.6, BRASS, "Metal")
	kit:rod("JukeWindow", ja - 0.05, 4.3, jb, 1.84, 2, "#ffe2a0", "Neon")
end
ROOM["55soda"] = function(kit, info)
	sodaBar(kit, info, "FLOATS AND SUNDAES", false)
end
ROOM["55cones"] = function(kit, info)
	sodaBar(kit, info, "TWELVE FLAVORS", false)
	-- (A giant cone by the door.)
	for k = 0, 3 do
		kit:pole("BigCone", -4.6, 0.1 + k * 0.6, 4.6, 0.62, 0.6 + k * 0.4, "#d9a45b", "WoodPlanks")
	end
	kit:ball("BigScoop", -4.6, 3.1, 4.6, 2, "#ff9fbc", "SmoothPlastic")
	kit:ball("BigCherry", -4.6, 4.2, 4.6, 0.5, "#d9303a", "SmoothPlastic")
end
ROOM["55lunch"] = function(kit, info)
	sodaBar(kit, info, "HOT LUNCH 45 CENTS", true)
end

-- The Starlight Diner (shared/PastPlaces): a long chrome counter with the kitchen's hatch behind it,
-- booths down the windows, and the jukebox the whole town knows.
ROOM["55starlight"] = function(kit, info)
	local W, D = kit.W, kit.D
	local CH, RED, TEAL, CREAMY = "#d5dde2", info.awning, "#2f8f8a", "#fbf6ea"
	-- Chequered tiles.
	for i = -7, 6 do
		for j = 0, 5 do
			if (i + j) % 2 == 0 then
				kit:box("FloorTile", (i + 0.5) * 2.8, 0.08, 4 + j * 2.8, 2.8, 0.03, 2.8, "#2c3a40", "SmoothPlastic")
			end
		end
	end
	-- The counter: red panels between chrome ribs, a cream top, eleven stools.
	local len, b = W - 14, D - 8.4
	kit:box("Bar", 0, 0.08, b, len, 3.4, 2.2, RED, "SmoothPlastic", true)
	for k = 0, 10 do
		kit:box("BarRib", -len / 2 + k * len / 10, 0.4, b - 1.13, 0.3, 2.8, 0.1, CH, "Metal")
	end
	kit:box("BarKick", 0, 0.08, b - 1.12, len, 0.4, 0.08, CH, "Metal")
	kit:box("BarTop", 0, 3.48, b - 0.2, len + 0.5, 0.26, 3, CREAMY, "Marble", true)
	kit:box("BarEdge", 0, 3.5, b - 1.74, len + 0.5, 0.2, 0.12, CH, "Metal")
	kit:rod("FootRail", 0, 0.7, b - 1.6, len, 0.2, CH, "Metal")
	for k = 0, 8 do
		stool(kit, -len / 2 + (k + 0.5) * len / 9, b - 3.1, if k % 2 == 0 then RED else TEAL, 0, 1)
	end
	for k = 0, 4 do
		local a = -len / 2 + 2 + k * (len - 4) / 4
		kit:box("Napkins", a, 3.74, b - 0.7, 0.6, 0.7, 0.5, CH, "Metal")
		kit:pole("Ketchup", a + 0.8, 3.74, b - 0.7, 0.9, 0.34, "#c62828", "SmoothPlastic")
		kit:pole("Mustard", a + 1.25, 3.74, b - 0.7, 0.9, 0.34, "#f2b632", "SmoothPlastic")
	end
	-- Supper on it: burgers and fries, a malt with a cherry, mugs of coffee, pies under glass.
	for k = 0, 2 do
		local a = -len / 2 + 5.2 + k * 8.6
		kit:pole("Plate", a, 3.74, b - 1, 0.08, 1.4, "#ffffff", "SmoothPlastic")
		kit:pole("Bun", a - 0.25, 3.82, b - 1, 0.18, 0.7, "#d9a066", "SmoothPlastic")
		kit:pole("Patty", a - 0.25, 4, b - 1, 0.14, 0.74, "#5d3a1a", "SmoothPlastic")
		kit:ball("BunTop", a - 0.25, 4.18, b - 1, 0.66, "#e0a85a", "SmoothPlastic")
		kit:box("Fries", a + 0.38, 3.82, b - 1, 0.4, 0.36, 0.5, "#ffca28", "SmoothPlastic")
		kit:pole("Malt", a + 1.4, 3.74, b - 1, 1, 0.5, ({ "#ff8fb0", "#7a4a2c", "#fff1c9" })[k + 1], "Glass")
		kit:ball("MaltTop", a + 1.4, 4.85, b - 1, 0.52, "#fffaf0", "SmoothPlastic")
		kit:ball("Cherry", a + 1.4, 5.14, b - 1, 0.2, "#d9303a", "SmoothPlastic")
	end
	kit:pole("PieStand", len / 2 - 2.6, 3.74, b, 0.4, 0.5, CH, "Metal")
	kit:pole("PiePlate", len / 2 - 2.6, 4.14, b, 0.1, 2.2, CH, "Metal")
	kit:pole("Pie", len / 2 - 2.6, 4.24, b, 0.4, 1.7, "#d9a066", "SmoothPlastic")
	kit:ball("PieDome", len / 2 - 2.6, 4.7, b, 2.1, "#e3f2fd", "Glass").t = 0.65
	till(kit, -len / 2 + 1.6, 3.74, b + 0.2)
	-- (The spike by it, tonight's slips stuck on: shared/PastCase's second clue.)
	kit:pole("SpikeFoot", -len / 2 + 3.4, 3.74, b, 0.12, 0.8, "#26221f", "Metal")
	kit:pole("Spike", -len / 2 + 3.4, 3.86, b, 1.5, 0.08, CH, "Metal")
	for k = 0, 5 do
		local slip = kit:box("OrderSlip", -len / 2 + 3.4, 3.96 + k * 0.17, b, 0.62, 0.03, 0.95, if k % 2 == 0 then "#fff8e4" else "#d8efd6", "SmoothPlastic")
		slip.ry = (k * 37 % 11 - 5) * 0.09
	end
	kit:spot(-len / 4, b + 2.4, 0, -1, nil, "staff")
	kit:spot(len / 4, b + 2.4, 0, -1, nil, "staff")
	-- Behind it: quilted steel, the hatch to the kitchen with two orders up, coffee urns, glasses.
	kit:box("BackSteel", 0, 0.08, D - 0.55, len + 4, 7.6, 0.2, "#c3ccd1", "DiamondPlate")
	kit:box("SteelTrim", 0, 7.68, D - 0.6, len + 4, 0.24, 0.3, CH, "Metal")
	kit:box("BackBar", 0, 0.08, D - 1.7, len, 3.2, 1.9, CH, "Metal", true)
	kit:box("BackBarTop", 0, 3.28, D - 1.7, len + 0.2, 0.16, 2, CREAMY, "Marble")
	kit:box("HatchDark", 0, 4.4, D - 0.7, 9, 2.8, 0.1, "#3a2f2a", "SmoothPlastic")
	kit:box("HatchGlow", 0, 6.5, D - 0.78, 8.6, 0.5, 0.08, "#ffc27a", "Neon")
	for _, e in { -1, 1 } do
		kit:box("HatchSide", e * 4.7, 4.2, D - 0.8, 0.4, 3.3, 0.5, RED, "SmoothPlastic")
		kit:pole("OrderPlate", e * 2.4, 4.5, D - 1.2, 0.08, 1.3, "#ffffff", "SmoothPlastic")
		kit:pole("OrderBun", e * 2.4, 4.58, D - 1.2, 0.34, 0.8, "#d9a066", "SmoothPlastic")
		-- (An urn of coffee either side, and rows of tumblers over it.)
		kit:pole("Urn", e * 7.4, 3.44, D - 1.6, 2, 1.3, CH, "Metal")
		kit:ball("UrnLid", e * 7.4, 5.4, D - 1.6, 1.24, CH, "Metal")
		kit:box("UrnTap", e * 7.4, 3.9, D - 2.35, 0.2, 0.3, 0.4, "#26221f", "Metal")
		kit:box("GlassShelf", e * 11, 5.6, D - 1.1, 5.4, 0.12, 1, "#dff1f7", "Glass")
		for k = 0, 4 do
			kit:pole("Tumbler", e * 11 - 2 + k, 5.72, D - 1.1, 0.8, 0.5, pick(SWEET, k + e), "Glass").t = 0.25
			kit:pole("Mug", e * 11 - 2 + k, 3.44, D - 1.7, 0.6, 0.55, "#ffffff", "SmoothPlastic")
		end
	end
	kit:box("HatchTop", 0, 7.2, D - 0.8, 9.8, 0.4, 0.5, RED, "SmoothPlastic")
	kit:box("HatchShelf", 0, 4.3, D - 1.1, 9.8, 0.2, 1, CH, "Metal")
	board(kit, 0, 8.6, 17, 3, "#1b2a4a", "TRY OUR STARLIGHT MALT", "#d4fff5")
	board(kit, -14, 8.6, 7, 3, "#1b2a4a", "BURGER 35c\nPIE 20c", "#ffe2a0")
	-- Booths down the windows either side of the door, their backs to one another.
	for _, s in { -1, 1 } do
		for k = 0, 1 do
			local a = s * (8.2 + k * 8)
			kit:box("BoothTable", a, 2.6, 4.2, 2.6, 0.22, 4.4, CREAMY, "Marble", true)
			kit:box("TableEdge", a, 2.56, 4.2, 2.72, 0.14, 4.52, CH, "Metal")
			kit:pole("BoothLeg", a, 0.08, 4.2, 2.5, 0.4, CH, "Metal")
			kit:pole("BoothFoot", a, 0.08, 4.2, 0.16, 1.5, CH, "Metal")
			kit:box("Napkins", a, 2.82, 2.6, 0.6, 0.7, 0.5, CH, "Metal")
			kit:pole("Malt", a + 0.6, 2.82, 4.6, 0.9, 0.46, if k == 0 then "#ff8fb0" else "#7a4a2c", "Glass")
			for _, e in { -1, 1 } do
				local c = if (k + (s + 1) / 2) % 2 == 0 then RED else TEAL
				kit:box("BoothSeat", a + e * 2.6, 0.08, 4.2, 1.8, 1.7, 4.6, c, "Leather", true)
				kit:box("BoothBack", a + e * 3.5, 1.78, 4.2, 0.6, 2.8, 4.6, c, "Leather")
				kit:box("BoothTrim", a + e * 3.5, 4.58, 4.2, 0.7, 0.16, 4.7, CH, "Metal")
				for t = -1, 1 do
					kit:box("BoothTuft", a + e * 3.18, 2, 4.2 + t * 1.4, 0.06, 2.3, 0.12, CREAMY, "Leather")
				end
				kit:spot(a + e * 2.5, 4.9, -e, 0, 1.8)
			end
		end
	end
	-- The jukebox against the side wall: a walnut arch, tubes of coloured light round it that never
	-- stop bubbling, the records behind glass, the buttons and a brass grille.
	local ja, jb = -W / 2 + 1.7, 14
	kit:box("Jukebox", ja, 0.08, jb, 2.2, 4.6, 3.8, "#6b3f24", "Wood", true)
	kit:rod("JukeArch", ja, 4.68, jb, 2.2, 3.8, "#6b3f24", "Wood")
	kit:rod("JukeGlowArch", ja + 0.08, 4.68, jb, 2.14, 3.4, "#ff9d4a", "Neon")
	kit:rod("JukeInner", ja + 0.16, 4.68, jb, 2.1, 2.7, "#7a2230", "SmoothPlastic")
	kit:rod("JukeWindow", ja + 0.22, 4.68, jb, 2.08, 2.4, "#ffe2a0", "Neon")
	kit:box("JukeFace", ja + 1.13, 3, jb, 0.12, 1.7, 2.6, "#7a2230", "SmoothPlastic")
	kit:rod("JukeRecord", ja + 1.16, 4.4, jb, 0.16, 1.5, "#1d1b1f", "SmoothPlastic")
	kit:rod("JukeLabel", ja + 1.2, 4.4, jb, 0.14, 0.5, "#e5484d", "SmoothPlastic")
	for _, e in { -1, 1 } do
		for t = 0, 2 do
			kit:pole("JukeTube", ja + 1.16, 0.6 + t * 1.36, jb + e * 1.55, 1.3, 0.34, ({ "#ff8a4a", "#6dffe0", "#ff7fb0" })[t + 1], "Neon")
			kit:pole("TubeRing", ja + 1.16, 0.5 + t * 1.36, jb + e * 1.55, 0.12, 0.44, BRASS, "Metal")
		end
	end
	for r = 0, 1 do
		for t = 0, 4 do
			kit:box("JukeButton", ja + 1.24, 2.7 + r * 0.34, jb - 0.8 + t * 0.4, 0.12, 0.22, 0.26, if r == 0 then CREAMY else "#ffd98a", "SmoothPlastic")
		end
	end
	kit:box("JukeGrille", ja + 1.12, 0.5, jb, 0.12, 2, 2.3, BRASS, "DiamondPlate")
	kit:box("JukeStar", ja + 1.2, 1.2, jb, 0.08, 0.6, 0.6, "#fff1c9", "Neon").rx = math.pi / 4
	-- The walls: records, a pennant, and tonight's bill; a hat stand by the end of the counter.
	for k = 0, 2 do
		local r = kit:rod("WallRecord", W / 2 - 0.56, 7.4 + (k % 2) * 1.2, 9 + k * 3, 0.14, 2.2, "#1d1b1f", "SmoothPlastic")
		r.m = "SmoothPlastic"
		kit:rod("RecordLabel", W / 2 - 0.62, 7.4 + (k % 2) * 1.2, 9 + k * 3, 0.12, 0.8, SWEET[k * 2 + 1], "SmoothPlastic")
	end
	poster(kit, 1, 20, 6, 3.4, 4.6, "#24506b", "MOTOR\nSHOW\nTONIGHT", "#ffe07a")
	poster(kit, -1, 21, 6, 3.4, 4.6, "#f2e2b8", "MOON\nOVER\nVELORA", "#a83232")
	poster(kit, -1, 8, 6, 3, 4, "#cfe9e4", "FIZZ\nPOP\n5c", "#a83232")
	kit:pole("HatStand", W / 2 - 2, 0.08, D - 6, 6, 0.25, WOOD, "Wood", true)
	hat(kit, W / 2 - 2, 6, D - 6, 2)
	hat(kit, W / 2 - 2.7, 4.8, D - 6.2, 5)
end

ROOM["55barber"] = function(kit, info)
	local W, D = kit.W, kit.D
	-- Three great chairs before a mirrored wall.
	local wa = -W / 2 + 0.6
	kit:box("BarberShelf", wa + 0.8, 3, D / 2 + 1, 1.6, 0.25, D - 9, "#f3efe6", "Marble")
	kit:box("BarberCabinet", wa + 0.7, 0.08, D / 2 + 1, 1.3, 2.9, D - 9, WOOD, "Wood", true)
	for k = 0, 2 do
		local b = 8 + k * 7
		kit:box("BarberMirror", wa + 0.1, 3.8, b, 0.14, 4.6, 4.6, "#cfe6ec", "Glass")
		kit:box("MirrorTop", wa + 0.1, 8.4, b, 0.3, 0.3, 5, BRASS, "Metal")
		for j = 0, 3 do
			bottle(kit, wa + 0.9, 3.25, b - 1.6 + j * 1.05, k + j)
		end
		local a = wa + 5
		kit:pole("ChairBase", a, 0.08, b, 0.3, 2.4, "#cfd8de", "Metal")
		kit:pole("ChairStem", a, 0.3, b, 1.3, 0.8, "#cfd8de", "Metal")
		kit:box("BarberSeat", a, 1.6, b, 2, 0.6, 2, "#a5303a", "Leather", true)
		local bk = kit:box("BarberBack", a + 1.1, 2.1, b, 0.45, 2.5, 1.9, "#a5303a", "Leather")
		bk.rz = -0.14
		kit:box("HeadRest", a + 1.4, 4.6, b, 0.4, 0.6, 1, "#f6f2e6", "Leather")
		for _, e in { -1.1, 1.1 } do
			kit:box("ChairArm", a, 2.7, b + e, 1.9, 0.24, 0.35, "#f3efe6", "SmoothPlastic")
			kit:box("ChairArmPost", a - 0.6, 2.1, b + e, 0.2, 0.7, 0.2, "#cfd8de", "Metal")
		end
		kit:box("FootPlate", a - 1.7, 0.7, b, 0.8, 0.16, 1.5, "#cfd8de", "Metal")
		if k ~= 1 then
			kit:spot(a, b, -1, 0, 2.2)
			kit:spot(a + 2.7, b + 0.6, -1, 0, nil, "staff")
		end
	end
	-- The waiting side: chairs, a hat stand, papers, the price board.
	for k = 0, 3 do
		chair(kit, W / 2 - 2, 7 + k * 3, -1, 0, "#2b4a7d")
	end
	kit:pole("HatStand", W / 2 - 2, 0.08, 20.5, 6, 0.25, WOOD, "Wood", true)
	hat(kit, W / 2 - 2, 6, 20.5, 2)
	hat(kit, W / 2 - 1.4, 4.8, 20.9, 7)
	pedestal(kit, W / 2 - 5.6, 11.6, 2.4, 2, "#8a5a34")
	for k = 0, 2 do
		kit:box("Magazine", W / 2 - 5.9 + k * 0.4, 2.2 + k * 0.07, 11.4 + k * 0.2, 0.9, 0.06, 1.2, pick(SWEET, k), "SmoothPlastic").ry = k * 0.4
	end
	kit:box("TillStand", W / 2 - 4, 0.08, D - 4, 3, 3.2, 2, WOOD, "Wood", true)
	till(kit, W / 2 - 4, 3.3, D - 4)
	board(kit, 0, 6.4, 9, 3.6, info.awning, "HAIRCUT 75 CENTS\nSHAVE 50 CENTS", "#fff1c9")
	poster(kit, 1, 9, 6, 3, 4, "#f2e2b8", "LOOK\nSHARP", "#a5303a")
	poster(kit, 1, 15, 6, 3, 4, "#cfe3ee", "FLAT\nTOPS", "#2b4a7d")
end

ROOM["55hardware"] = function(kit, info)
	goodsShop(kit, info, tool, 1.5, tool, "NAILS, PAINT\nAND TOOLS")
	-- Barrels of nails, spades in a rack, a ladder.
	for k = 0, 2 do
		local a = -4.4 + k * 3.4
		kit:pole("NailKeg", a, 0.08, 11, 2.2, 2, "#8a6a48", "WoodPlanks", true)
		kit:pole("KegHoop", a, 0.6, 11, 0.2, 2.06, "#3a3a3a", "Metal")
		kit:pole("KegHoop", a, 1.7, 11, 0.2, 2.06, "#3a3a3a", "Metal")
		kit:pole("Nails", a, 2.2, 11, 0.12, 1.7, "#8b949a", "Metal")
	end
	for k = 0, 3 do
		local a = kit.W / 2 - 4.4
		kit:pole("SpadeShaft", a, 1.2, 4 + k * 0.9, 4, 0.2, "#b98d5c", "Wood")
		kit:box("SpadeBlade", a, 0.1, 4 + k * 0.9, 0.9, 1.2, 0.12, "#79848a", "Metal")
	end
	poster(kit, -1, 3.2, 6, 2.6, 3.6, "#f2e2b8", "PAINT\nUP", "#a5403a")
end

ROOM["55bakery"] = function(kit, info)
	goodsShop(kit, info, loaf, 2, loaf, "FRESH\nEVERY MORNING")
	-- The wedding cake in the window.
	pedestal(kit, -kit.W / 4 + 0.4, 6, 3.6, 2.2, CREAM)
	for k = 0, 3 do
		kit:pole("CakeTier", -kit.W / 4 + 0.4, 2.4 + k * 0.8, 6, 0.8, 2.8 - k * 0.65, "#fff8ee", "SmoothPlastic")
		kit:pole("CakePiping", -kit.W / 4 + 0.4, 2.4 + k * 0.8, 6, 0.16, 2.95 - k * 0.65, "#ffb6c8", "SmoothPlastic")
	end
	kit:ball("CakeTop", -kit.W / 4 + 0.4, 5.8, 6, 0.5, "#ffb6c8")
	pedestal(kit, kit.W / 4 - 0.6, 7, 3.4, 2.2, CREAM)
	for k = 0, 4 do
		loaf(kit, kit.W / 4 - 0.6 + math.sin(k * 1.26) * 1, 2.4, 7 + math.cos(k * 1.26) * 1, k)
	end
end

ROOM["55hotel"] = function(kit, info)
	local W, D = kit.W, kit.D
	-- The desk with its wall of keys, a bell, the stairs' foot, a lounge under a palm.
	kit:box("HotelDesk", -W / 4 + 1, 0, D - 6.4, W * 0.42, 3.6, 2, info.panel, "Wood", true)
	for k = 0, 4 do
		kit:box("DeskPanel", -W / 4 + 1 - W * 0.21 + (k + 0.5) * W * 0.084, 0.6, D - 7.44, W * 0.07, 2.4, 0.1, "#7a4d2c", "WoodPlanks")
	end
	kit:box("DeskTop", -W / 4 + 1, 3.6, D - 6.5, W * 0.42 + 0.5, 0.24, 2.6, "#efe4cc", "Marble", true)
	kit:pole("DeskBell", -W / 4 + 1, 3.84, D - 7, 0.3, 0.6, BRASS, "Metal")
	kit:box("Register", -W / 4 - 1.4, 3.84, D - 6.8, 1.8, 0.16, 1.3, CREAM, "SmoothPlastic")
	kit:box("KeyBoard", -W / 4 + 1, 4.4, D - 0.7, W * 0.36, 5, 0.3, info.panel, "Wood")
	for r = 0, 3 do
		for c = 0, 6 do
			local a = -W / 4 + 1 - W * 0.15 + c * W * 0.05
			kit:box("KeyHook", a, 5 + r * 1.1, D - 0.9, 0.12, 0.7, 0.1, BRASS, "Metal")
			kit:box("KeyTag", a, 4.8 + r * 1.1, D - 0.95, 0.4, 0.4, 0.08, "#a5303a", "SmoothPlastic")
		end
	end
	kit:spot(-W / 4 + 1, D - 3.8, 0, -1, nil, "staff")
	kit:spot(-W / 4 + 2, D - 9.4, 0, 1)
	board(kit, W / 4 - 2.6, 7.6, 7, 2.6, "#5a2f3a", "ROOMS $3", "#ffe2a0")
	-- (The door the stairs go up to.)
	kit:box("StairDoorFrame", W / 2 - 2.7, 6.6, D - 0.5, 4, 7, 0.2, "#4a2a1a", "Wood")
	kit:box("StairDoor", W / 2 - 2.7, 6.6, D - 0.65, 3.3, 6.6, 0.2, "#7a4d2c", "Wood")
	kit:ball("StairKnob", W / 2 - 3.9, 9.6, D - 0.85, 0.3, BRASS, "Metal")
	local up = kit:box("StairSign", W / 2 - 2.7, 11.6, D - 0.85, 2.2, 0.8, 0.1, "#5a2f3a", "Wood")
	up.text, up.tc, up.pad = "ROOMS", "#ffe2a0", 0.14
	-- Stairs going up along the right wall.
	for k = 0, 6 do
		kit:box("Stair", W / 2 - 2.6, 0.08, D - 2.4 - (6 - k) * 1.3, 4, 0.8 + (k) * 0.95, 1.3, "#7a3a44", "Fabric", true)
		kit:pole("Baluster", W / 2 - 4.7, 0.9 + k * 0.95, D - 2.4 - (6 - k) * 1.3, 2.6, 0.2, BRASS, "Metal")
	end
	-- The lounge.
	kit:box("Rug", -1, 0.09, 9.4, 13, 0.05, 8, "#8f2f3a", "Fabric")
	kit:box("RugIn", -1, 0.1, 9.4, 11.6, 0.06, 6.6, "#c9a24a", "Fabric")
	kit:box("RugMid", -1, 0.11, 9.4, 11, 0.07, 6, "#8f2f3a", "Fabric")
	for _, s in { -1, 1 } do
		local a = -1 + s * 5
		kit:box("ArmSeat", a, 0.08, 9.4, 2.6, 1.8, 2.8, "#2f5f58", "Fabric", true)
		kit:box("ArmBack", a + s * 1.2, 1.5, 9.4, 0.7, 2.4, 2.8, "#2f5f58", "Fabric")
		for _, e in { -1.5, 1.5 } do
			kit:box("ArmRest", a, 1.4, 9.4 + e, 2.6, 1.3, 0.5, "#2f5f58", "Fabric")
		end
		kit:spot(a, 9.4, -s, 0, 1.9)
	end
	pedestal(kit, -1, 9.4, 2.8, 1.8, "#8a5a34")
	flower(kit, -1, 2, 9.4, 3)
	kit:pole("PalmPot", -W / 2 + 3, 0.08, 6, 1.8, 2, BRASS, "Metal", true)
	kit:pole("PalmTrunk", -W / 2 + 3, 1.8, 6, 3, 0.4, "#7a5a3a", "Wood")
	for k = 0, 6 do
		local an = k * 0.9
		local p = kit:box("PalmLeaf", -W / 2 + 3 + math.sin(an) * 1.3, 5, 6 + math.cos(an) * 1.3, 0.7, 0.1, 2.8, "#4f8a3f", "Grass")
		p.ry, p.rx = an, 0.35
	end
	for k = 0, 1 do
		kit:box("Suitcase", W / 2 - 5.6 - k * 0.2, 0.08, 6 + k * 1.2, 2.2 - k * 0.4, 1.6 - k * 0.3, 0.8, ({ "#8a5a34", "#35507e" })[k + 1], "Leather", true)
		kit:box("SuitcaseBand", W / 2 - 5.6 - k * 0.2, 0.08, 6 + k * 1.2, 0.2, 1.62 - k * 0.3, 0.84, BRASS, "Metal")
	end
end

local function bins(kit: Kit, info: { [string]: any }, item: Item, count: number)
	-- Waist-high tables down the middle, goods in rows on top.
	for j = 0, count - 1 do
		local b = 7 + j * 6
		for _, s in { -1, 1 } do
			local a = s * (kit.W / 4 - 1.2)
			kit:legged("TradeTable", a, 0.08, b, 6, 2.6, 2.6, WOOD, "Wood", true, WOOD, "Wood")
			kit:box("TableRim", a, 2.68, b - 1.25, 6, 0.4, 0.12, info.panel, "Wood")
			for k = 0, 3 do
				item(kit, a - 2.1 + k * 1.4, 2.7, b, j * 13 + k + (if s > 0 then 7 else 0))
			end
		end
	end
end

ROOM["55records"] = function(kit, info)
	goodsShop(kit, info, record, 2.2, record, "45s AND LPs")
	for _, s in { -1, 1 } do
		local a = s * (kit.W / 4 - 1)
		kit:box("RecordBin", a, 0.08, 10, 5.4, 2.8, 2.6, WOOD, "Wood", true)
		for r = 0, 8 do
			kit:box("Record", a - 2.3 + r * 0.56, 2, 10, 0.12, 1.7, 1.9, pick(SWEET, r + s * 3 + 4), "SmoothPlastic").rz = -0.16
		end
	end
	-- A gramophone with its horn on the window table.
	pedestal(kit, kit.W / 4 - 1, 5, 2.8, 2.4, "#8a5a34")
	kit:box("Gramophone", kit.W / 4 - 1, 2.6, 5, 1.5, 0.6, 1.5, "#6b3f24", "Wood")
	kit:pole("GramDisc", kit.W / 4 - 1, 3.2, 5, 0.1, 1.3, "#1d1b1f")
	for k = 0, 3 do
		local h = kit:rod("GramHorn", kit.W / 4 - 1.1 - k * 0.3, 4 + k * 0.4, 5.2, 0.45, 0.5 + k * 0.5, BRASS, "Metal")
		h.rz = -0.9
	end
end
ROOM["55dime"] = function(kit, info)
	goodsShop(kit, info, packet, 1.3, jar, "NOTHING OVER\nTEN CENTS")
	bins(kit, info, packet, 2)
end
ROOM["55toys"] = function(kit, info)
	goodsShop(kit, info, toy, 1.9, toy, "TOYS\nAND GAMES")
	-- A train set running round a table, and a rocking horse.
	kit:box("TrainTable", 0, 0.08, 11, 9, 2.4, 5, "#4f7a44", "Grass", true)
	for k = 0, 11 do
		local an = k / 12 * math.pi * 2
		local p = kit:box("TrainTrack", math.sin(an) * 3.4, 2.5, 11 + math.cos(an) * 1.8, 0.5, 0.1, 1.5, "#5a4a3a", "Metal")
		p.ry = math.atan2(math.cos(an) * 3.4, -math.sin(an) * 1.8)
	end
	for k = 0, 2 do
		kit:box("TrainCar", -1.1 + k * 1.1, 2.6, 9.2, 1, 0.6, 0.55, ({ "#c8372d", "#2f5a50", "#f2b632" })[k + 1], "Metal")
	end
	kit:pole("TrainStack", -1.3, 3.2, 9.2, 0.4, 0.22, "#26221f", "Metal")
	kit:box("TownBlock", 0, 2.5, 11, 1.4, 1, 1, "#f2d9a0", "Wood")
	local ha, hb = -kit.W / 4 - 1, 5
	kit:box("HorseBody", ha, 1.7, hb, 2.2, 1, 0.8, "#e9e2d0", "Wood", true)
	kit:box("HorseNeck", ha - 1.1, 2.4, hb, 0.6, 1.4, 0.6, "#e9e2d0", "Wood").rz = 0.35
	kit:box("HorseHead", ha - 1.7, 3.6, hb, 1.1, 0.6, 0.55, "#e9e2d0", "Wood")
	kit:box("HorseMane", ha - 0.95, 2.7, hb, 0.25, 1.5, 0.3, "#7a4d2c", "Fabric").rz = 0.35
	kit:box("HorseSaddle", ha + 0.1, 2.68, hb, 0.9, 0.16, 0.9, "#c8372d", "Fabric")
	for _, e in { -0.8, 0.8 } do
		for _, q in { -0.3, 0.3 } do
			kit:box("HorseLeg", ha + e, 0.5, hb + q, 0.24, 1.3, 0.24, "#e9e2d0", "Wood")
		end
	end
	for _, q in { -0.4, 0.4 } do
		kit:box("Rocker", ha, 0.3, hb + q, 3.2, 0.24, 0.2, "#c8372d", "Wood")
	end
end
ROOM["55candy"] = function(kit, info)
	goodsShop(kit, info, jar, 1.6, jar, "PENNY\nCANDY")
	bins(kit, info, jar, 1)
	for k = 0, 2 do
		-- Lollipops as big as your head, in the window.
		local a = -kit.W / 4 - 1.4 + k * 1.6
		kit:pole("LollyStick", a, 0.1, 4.2, 3.4 + k * 0.4, 0.14, CREAM)
		local d = kit:rod("Lolly", a, 4 + k * 0.4, 4.2, 0.35, 1.7, pick(SWEET, k * 2))
		d.ry = HALF_PI
		local e = kit:rod("LollySwirl", a, 4 + k * 0.4, 4.2, 0.4, 1, CREAM)
		e.ry = HALF_PI
	end
end
ROOM["55shoes"] = function(kit, info)
	goodsShop(kit, info, shoePair, 2, shoePair, "FITTED\nWITH CARE")
	for _, s in { -1, 1 } do
		local a = s * (kit.W / 4 - 1)
		kit:box("FittingBench", a, 0.08, 11, 5.6, 1.9, 2, "#8f3f3a", "Leather", true)
		kit:box("BenchTrim", a, 0.5, 11, 5.7, 0.2, 2.1, BRASS, "Metal")
		kit:box("FootStool", a, 0.08, 8, 1.6, 1.2, 1.4, WOOD, "Wood", true)
		kit:spot(a, 11, 0, -1, 2)
	end
end
ROOM["55cycles"] = function(kit, info)
	goodsShop(kit, info, tool, 1.6, tool, "NEW AND\nREPAIRED")
	-- Two bicycles on stands and wheels on the wall.
	for i, s in { -1, 1 } do
		local a, b = s * 5.2, 9
		local c = ({ "#c8372d", "#1f6f8b" })[i]
		for _, e in { -1.8, 1.8 } do
			for _, q in { { 2.5, "#24211f" }, { 2.1, "#dfe4e0" } } :: { { any } } do
				local w = kit:rod("BikeWheel", a, 1.6, b + e, if q[1] > 2.2 then 0.16 else 0.2, q[1], q[2])
				w.solid = false
			end
		end
		for _, q in { { 0, 2.8, -0.6, 3.9, 0.5 }, { 0, 2.2, 0.7, 2.6, -0.9 }, { 0, 2, -1.1, 1.7, 0.3 } } do
			local p = kit:box("BikeFrame", a, q[2] - 0.1, b + q[3] * 0.2, 0.22, 0.22, q[4] * 0.8, c, "Metal")
			p.rx = q[5]
		end
		kit:box("BikeSaddle", a, 3.4, b + 0.8, 0.6, 0.25, 1.1, "#4a2f20", "Leather")
		kit:rod("BikeBars", a, 3.8, b - 1.3, 1.8, 0.16, "#cfd8de", "Metal")
		kit:box("BikeStand", a, 0.08, b, 1.6, 0.3, 1.2, "#5d666b", "Metal", true)
	end
end
ROOM["55tv"] = function(kit, info)
	local W, D = kit.W, kit.D
	wall(kit, -1, 6, D - 8, 3, 2.4, radioItem, info.panel)
	counter(kit, W / 4 - 1, D - 6, W * 0.4, info.panel, radioItem)
	-- Sets in wooden cabinets, every one on the same show: a moon over a skyline.
	local function set(a: number, b: number, s: number, c: string, legs: boolean)
		local y = if legs then 1.3 else 0.08
		kit:box("TvCabinet", a, y, b, 4 * s, 3.4 * s, 2.2, c, "Wood", true)
		if legs then
			for _, e in { -1.6 * s, 1.6 * s } do
				kit:box("TvLeg", a + e, 0.08, b, 0.24, 1.3, 1.6, "#4a3224", "Wood")
			end
		end
		kit:box("TvMask", a - 0.4 * s, y + 0.5 * s, b - 1.14, 2.9 * s, 2.5 * s, 0.1, "#26221f")
		kit:box("TvScreen", a - 0.4 * s, y + 0.65 * s, b - 1.2, 2.6 * s, 2.2 * s, 0.08, "#9fb6c4", "Neon")
		local m = kit:rod("TvMoon", a - 0.9 * s, y + 2.2 * s, b - 1.26, 0.05, 0.7 * s, "#e6eef2", "Neon")
		m.ry = HALF_PI
		for k = 0, 3 do
			kit:box("TvSkyline", a - 1.4 * s + k * 0.66 * s, y + 0.65 * s, b - 1.27, 0.55 * s, (0.6 + (k * 7 % 4) * 0.22) * s, 0.05, "#3f4f5a")
		end
		for j = 0, 1 do
			local n = kit:rod("TvKnob", a + 1.5 * s, y + (2.4 - j * 0.9) * s, b - 1.2, 0.2, 0.5 * s, BRASS, "Metal")
			n.ry = HALF_PI
		end
		for _, e in { -1, 1 } do
			local r = kit:rod("RabbitEar", a + e * 0.5 * s, y + 3.4 * s + 0.8, b, 1.8, 0.08, "#cfd8de", "Metal")
			r.rz = HALF_PI - e * 0.5
		end
	end
	set(-W / 4 - 0.6, 6, 1.15, "#8a5a34", true)
	set(W / 4 + 0.6, 6, 1.15, "#6b3f24", true)
	set(W / 2 - 4, 14.4, 1, "#a5703f", true)
	set(-2, 15.4, 1, "#7a4d2c", true)
	set(-W / 2 + 6.4, D - 3, 1.2, "#6b3f24", false)
	board(kit, W / 4 - 1, 7, 9, 3, info.awning, "TELEVISION\nIS HERE", "#d6efff")
	poster(kit, 1, 9, 6, 3.2, 4, "#24506b", "21 INCH\nPICTURE", "#ffe2a0")
end
ROOM["55flowers"] = function(kit, info)
	goodsShop(kit, info, flower, 2.1, flower, "SAY IT\nWITH ROSES")
	for k = 0, 5 do
		local a, b = -4.8 + (k % 3) * 4.6 + (if k > 2 then 1 else 0), 8 + math.floor(k / 3) * 5
		kit:pole("FlowerPail", a, 0.08, b, 1.7, 1.6, "#9aa5ab", "Metal", true)
		for j = 0, 5 do
			local an = j * 1.05
			kit:ball("Flower", a + math.sin(an) * 0.6, 2.5 + (j % 2) * 0.4, b + math.cos(an) * 0.6, 0.75, pick(SWEET, k * 2 + 1), "Fabric")
		end
		kit:ball("FlowerLeaf", a, 2, b, 1.3, "#4f8a3f", "Grass")
	end
end
ROOM["55books"] = function(kit, info)
	goodsShop(kit, info, books, 1.6, books, "NEW AND\nSECOND HAND")
	bins(kit, info, function(k, a, y, b, n)
		for j = 0, 2 do
			k:box("BookPile", a, y + j * 0.3, b, 1, 0.28, 1.4, pick(MUTED, n + j * 3), "Fabric").ry = (n + j) % 3 * 0.12
		end
	end, 1)
	-- A reading chair and lamp.
	local a, b = 0, 15.4
	kit:box("ReadSeat", a, 0.08, b, 2.8, 1.8, 2.6, "#7a3a2f", "Leather", true)
	kit:box("ReadBack", a, 1.6, b + 1.2, 2.8, 2.8, 0.6, "#7a3a2f", "Leather")
	for _, e in { -1.5, 1.5 } do
		kit:box("ReadArm", a + e, 1.4, b, 0.5, 1.2, 2.6, "#7a3a2f", "Leather")
	end
	kit:spot(a, b, 0, -1, 1.9)
	kit:pole("ReadLamp", a + 2.6, 0.08, b + 0.6, 5, 0.16, BRASS, "Metal")
	kit:pole("ReadShade", a + 2.6, 4.8, b + 0.6, 0.9, 1.5, "#f2d9a0", "Fabric")
end
ROOM["55grocer"] = function(kit, info)
	goodsShop(kit, info, tin, 1.2, packet, "FARM FRESH\nEGGS TODAY")
	for _, s in { -1, 1 } do
		local a = s * (kit.W / 4 - 1.4)
		for r = 0, 1 do
			local t = kit:box("FruitTray", a, 1.6 + r * 0.8, 9 + r * 1.9, 5.6, 0.2, 2, WOOD, "WoodPlanks", r == 0)
			t.rx = -0.25
			for k = 0, 7 do
				kit:ball("Fruit", a - 2.4 + (k % 4) * 1.6, 2.3 + r * 0.8 - (if k > 3 then 0.12 else -0.12), 9 + r * 1.9 + (if k > 3 then -0.45 else 0.45), 0.85, ({ "#d9303a", "#f39c1f", "#7fb53c", "#f4d03f" })[r * 2 + (if s > 0 then 2 else 1)], "SmoothPlastic")
			end
		end
		kit:box("TrayStand", a, 0.08, 10, 5.2, 1.4, 3.4, "#8a6a48", "WoodPlanks", true)
	end
	-- Brass scales on the counter.
	local sa, sb = -kit.W * 0.2, kit.D - 7
	kit:pole("ScaleStem", sa, 3.8, sb, 1.5, 0.2, BRASS, "Metal")
	kit:box("ScaleBeam", sa, 5.2, sb, 2.2, 0.14, 0.14, BRASS, "Metal")
	for _, e in { -1, 1 } do
		kit:pole("ScalePan", sa + e, 4.5, sb, 0.12, 0.9, BRASS, "Metal")
	end
end
ROOM["55chemist"] = function(kit, info)
	goodsShop(kit, info, bottle, 1.5, bottle, "PRESCRIPTIONS")
	-- The two great coloured bottles every druggist had, and a weighing machine.
	for i, a in { -kit.W / 4 - 1, kit.W / 4 + 1 } do
		pedestal(kit, a, 5.4, 2.4, 2.6, CREAM)
		local c = ({ "#c8372d", "#2f8f7a" })[i]
		kit:ball("ShowGlobe", a, 3.8, 5.4, 2, c, "Glass")
		kit:pole("ShowNeck", a, 4.6, 5.4, 1, 0.5, c, "Glass")
		kit:ball("ShowStopper", a, 5.8, 5.4, 0.6, "#e6f3f6", "Glass")
	end
	kit:box("ScalesBase", 3.6, 0.08, 14.4, 2, 0.5, 2.4, "#f3efe6", "Metal", true)
	kit:box("ScalesPost", 3.6, 0.5, 15.2, 0.7, 4.4, 0.6, "#f3efe6", "Metal", true)
	local d = kit:rod("ScalesDial", 3.6, 5.6, 15, 0.7, 1.9, "#a5303a", "Metal")
	d.ry = HALF_PI
	local f = kit:rod("ScalesFace", 3.6, 5.6, 14.96, 0.7, 1.5, CREAM)
	f.ry = HALF_PI
	bins(kit, info, packet, 1)
end
ROOM["55watches"] = function(kit, info)
	goodsShop(kit, info, clockItem, 2.2, function(k, a, y, b, n)
		k:box("WatchCushion", a, y, b, 0.9, 0.24, 0.8, "#6b2f4a", "Fabric")
		k:pole("Watch", a, y + 0.24, b, 0.1, 0.42, if n % 2 == 0 then BRASS else "#cfd8de", "Metal")
		k:box("WatchStrap", a, y + 0.24, b, 0.2, 0.06, 0.75, "#3a2418", "Fabric")
	end, "WATCHES\nMENDED")
	-- Two longcase clocks.
	for _, s in { -1, 1 } do
		local a, b = s * (kit.W / 4 + 0.6), 6
		kit:box("LongClock", a, 0.08, b, 1.9, 8, 1.4, "#5e3a26", "Wood", true)
		kit:box("LongClockFoot", a, 0.08, b, 2.3, 1.2, 1.7, "#5e3a26", "Wood")
		kit:box("LongClockHood", a, 7.6, b, 2.4, 0.5, 1.8, "#5e3a26", "Wood")
		local f = kit:rod("LongClockFace", a, 6.7, b - 0.72, 0.08, 1.4, CREAM)
		f.ry = HALF_PI
		kit:box("ClockHand", a, 6.7, b - 0.8, 0.08, 0.5, 0.05, "#26221f")
		kit:box("ClockHand", a + 0.15, 6.68, b - 0.8, 0.35, 0.08, 0.05, "#26221f")
		kit:box("PendulumGlass", a, 2, b - 0.72, 1.1, 3.4, 0.06, "#dff1f7", "Glass").t = 0.4
		kit:pole("PendulumRod", a, 2.6, b - 0.6, 2.6, 0.08, BRASS, "Metal")
		kit:ball("Pendulum", a, 2.6, b - 0.6, 0.6, BRASS, "Metal")
	end
end
ROOM["55cameras"] = function(kit, info)
	goodsShop(kit, info, camera, 1.7, camera, "FILM IN\nBY NOON")
	-- A plate camera on its tripod before a painted backdrop.
	local a, b = -4, 12
	for k = 0, 2 do
		local an = k * 2.1
		local p = kit:box("TripodLeg", a + math.sin(an) * 0.8, 0.08, b + math.cos(an) * 0.8, 0.2, 4.2, 0.2, WOOD, "Wood")
		p.ry, p.rx = an, 0.32
	end
	kit:box("PlateCamera", a, 4.2, b, 1.5, 1.5, 0.6, WOOD, "Wood", true)
	for k = 0, 3 do
		kit:box("Bellows", a + 0.55 + k * 0.22, 4.35 + k * 0.05, b, 0.16, 1.2 - k * 0.1, 1.2 - k * 0.1, "#5a2028", "Fabric")
	end
	kit:rod("PlateLens", a + 1.6, 4.95, b, 0.5, 0.7, BRASS, "Metal")
	kit:box("Backdrop", 5, 0.1, b + 1.6, 6.4, 6.4, 0.2, "#8fb3c4", "Fabric", true)
	kit:rod("BackdropPole", 5, 6.6, b + 1.6, 7, 0.2, WOOD, "Wood")
	for _, e in { 3, 7 } do
		kit:pole("BackdropStand", e < 5 and 1.6 or 8.4, 0.08, b + 1.6, 6.7, 0.16, WOOD, "Wood")
	end
	kit:box("PaintedHill", 5, 0.1, b + 1.46, 6.4, 2.2, 0.08, "#6f9a5a", "Fabric")
	poster(kit, -1, 3.2, 6, 2.6, 3.6, "#f2e2b8", "SAY\nCHEESE", "#4a4f5a")
end
ROOM["55sofas"] = function(kit, info)
	local W, D = kit.W, kit.D
	-- Two little rooms set out for sale: a sofa, a kidney table, lamps; a bed at the back.
	local function sofa(a: number, b: number, c: string)
		kit:box("SofaSeat", a, 0.6, b, 6, 1.1, 2.6, c, "Fabric", true)
		kit:box("SofaBack", a, 1.6, b + 1.2, 6, 1.9, 0.6, c, "Fabric")
		for _, e in { -3, 3 } do
			kit:box("SofaArm", a + e, 0.9, b, 0.6, 1.8, 2.6, c, "Fabric")
			for _, v in { -1, 1 } do
				kit:box("SofaLeg", a + e * 0.86, 0.08, b + v, 0.24, 0.6, 0.24, "#4a3224", "Wood")
			end
		end
		kit:box("Cushion", a - 1.8, 1.7, b + 0.7, 1.4, 1.2, 0.4, "#f2b632", "Fabric").rx = -0.2
		kit:box("Cushion", a + 1.8, 1.7, b + 0.7, 1.4, 1.2, 0.4, "#f6f2e6", "Fabric").rx = -0.2
		kit:spot(a, b - 0.2, 0, -1, 1.7)
		pedestal(kit, a, b - 3.2, 3, 1.4, "#8a5a34")
		kit:box("SaleCard", a, 1.6, b - 3.2, 1.3, 0.8, 0.1, CREAM).text = "SALE"
		kit.out[#kit.out].tc = "#a5303a"
	end
	sofa(-W / 4, 9, "#2f7d8c")
	sofa(W / 4, 9, "#c4506a")
	for i, a in { -W / 2 + 1.8, W / 2 - 1.8 } do
		kit:pole("LampFoot", a, 0.08, 10, 0.2, 1.3, BRASS, "Metal")
		kit:pole("LampStem", a, 0.1, 10, 5, 0.16, BRASS, "Metal")
		kit:pole("LampShade", a, 4.8, 10, 1.2, 1.9, ({ "#f2d9a0", "#e9a0a0" })[i], "Fabric")
	end
	local ba, bb = -W / 4, D - 6
	kit:box("BedFrame", ba, 0.5, bb, 6, 0.8, 8, "#8a5a34", "Wood", true)
	kit:box("Mattress", ba, 1.3, bb, 5.6, 0.8, 7.6, "#f6f2e6", "Fabric")
	kit:box("Quilt", ba, 1.5, bb - 1.2, 5.9, 0.75, 5.4, "#7a4a6b", "Fabric")
	kit:box("HeadBoard", ba, 0.08, bb + 4, 6.4, 4.4, 0.4, "#8a5a34", "Wood")
	for _, e in { -1.4, 1.4 } do
		kit:box("Pillow", ba + e, 2.1, bb + 2.8, 2.2, 0.5, 1.4, "#ffffff", "Fabric")
	end
	counter(kit, W / 4, D - 6, W * 0.34, info.panel, linen)
	board(kit, W / 4, 7, 7, 2.6, info.awning, "EASY TERMS", "#fff1c9")
	poster(kit, 1, 17, 5.6, 3, 4, "#f2e2b8", "MODERN\nLIVING", "#6b3f5a")
end
ROOM["55bank"] = function(kit, info)
	local W, D = kit.W, kit.D
	-- Marble counters under brass grilles, the vault's round door behind.
	local b = D - 10
	kit:box("TellerBase", 0, 0, b, W - 4, 3.6, 2, "#e6e0d0", "Marble", true)
	kit:box("TellerTop", 0, 3.6, b, W - 3.6, 0.24, 2.6, info.panel, "Marble", true)
	local n = 3
	for k = 0, n - 1 do
		local a = -W / 2 + 2 + (k + 0.5) * (W - 4) / n
		for j = 0, 6 do
			if j ~= 3 then
				kit:pole("Grille", a - 2.4 + j * 0.8, 3.84, b, 4, 0.12, BRASS, "Metal")
			end
		end
		kit:box("GrilleRail", a, 7.8, b, 5.6, 0.24, 0.3, BRASS, "Metal")
		kit:box("GrilleRail", a, 5.4, b, 5.4, 0.16, 0.2, BRASS, "Metal")
		local s = kit:box("TellerSign", a, 8, b, 2.4, 0.8, 0.14, info.panel, "Wood")
		s.text, s.tc, s.pad = ({ "SAVE", "PAY IN", "LOANS" })[k + 1], "#ffe2a0", 0.14
		kit:spot(a, b + 2.6, 0, -1, nil, if k == 1 then "guest" else "staff")
		kit:spot(a, b - 2.8, 0, 1)
	end
	for k = 0, n do
		local a = -W / 2 + 2 + k * (W - 4) / n
		kit:pole("BankColumn", a, 3.8, b, kit.H - 4.2, 0.9, "#e6e0d0", "Marble")
	end
	local v = kit:rod("VaultFrame", 0, 6, D - 0.7, 0.5, 8.6, "#8b949a", "Metal")
	v.ry = HALF_PI
	local door = kit:rod("VaultDoor", 0, 6, D - 0.95, 0.6, 7.2, "#b4bdc2", "Metal")
	door.ry = HALF_PI
	for k = 0, 11 do
		local an = k / 12 * math.pi * 2
		kit:ball("VaultBolt", math.sin(an) * 3.1, 6 + math.cos(an) * 3.1, D - 1.3, 0.5, BRASS, "Metal")
	end
	for k = 0, 2 do
		kit:box("VaultWheel", 0, 5.9, D - 1.5, 3, 0.2, 0.2, BRASS, "Metal").rz = k * math.pi / 3
	end
	local hub = kit:rod("VaultHub", 0, 6, D - 1.45, 0.4, 0.9, BRASS, "Metal")
	hub.ry = HALF_PI
	-- A writing desk with pens on chains.
	kit:legged("BankDesk", 0, 0.08, 9, 6, 3.4, 2.2, WOOD, "Wood", true, WOOD, "Wood")
	kit:box("BankBlotter", -1.5, 3.5, 9, 1.8, 0.06, 1.3, "#3f6b4a", "Fabric")
	kit:box("BankBlotter", 1.5, 3.5, 9, 1.8, 0.06, 1.3, "#3f6b4a", "Fabric")
	kit:pole("InkWell", 0, 3.5, 9, 0.4, 0.45, "#26221f", "Glass")
	kit:box("BankRug", 0, 0.09, 9, 12, 0.05, 6, "#2f4f3f", "Fabric")
	kit:box("BankRugIn", 0, 0.1, 9, 11, 0.06, 5, "#c9a24a", "Fabric")
	kit:box("BankRugMid", 0, 0.11, 9, 10.5, 0.07, 4.5, "#2f4f3f", "Fabric")
	-- Brass posts and a rope to queue by; benches and palms along the walls.
	for _, s in { -1, 1 } do
		for k = 0, 1 do
			kit:pole("QueueFoot", s * 4, 0.08, 13.4 + k * 3, 0.16, 1, BRASS, "Metal")
			kit:pole("QueuePost", s * 4, 0.1, 13.4 + k * 3, 3, 0.2, BRASS, "Metal")
			kit:ball("QueueKnob", s * 4, 3.2, 13.4 + k * 3, 0.42, BRASS, "Metal")
		end
		kit:box("QueueRope", s * 4, 2.5, 14.9, 0.2, 0.2, 2.9, "#a5303a", "Fabric")
		kit:box("BankSeat", s * (W / 2 - 2), 0.08, 13.6, 1.8, 1.8, 5, "#7a4d2c", "Wood", true)
		kit:box("BankSeatPad", s * (W / 2 - 2), 1.88, 13.6, 1.7, 0.3, 4.8, "#2f5f58", "Leather")
		kit:spot(s * (W / 2 - 2), 13, -s, 0, 2.2)
		kit:pole("PalmPot", s * (W / 2 - 2.2), 0.08, 6, 1.6, 1.8, BRASS, "Metal", true)
		kit:pole("PalmTrunk", s * (W / 2 - 2.2), 1.6, 6, 2.6, 0.35, "#7a5a3a", "Wood")
		for k = 0, 6 do
			local an = k * 0.9
			local p = kit:box("PalmLeaf", s * (W / 2 - 2.2) + math.sin(an) * 0.8, 4.3, 6 + math.cos(an) * 0.8, 0.6, 0.1, 1.9, "#4f8a3f", "Grass")
			p.ry, p.rx = an, 0.35
		end
	end
	poster(kit, -1, 8, 6, 3.2, 4, "#2f4f3f", "A PENNY\nSAVED", "#ffe2a0")
	poster(kit, 1, 8, 6, 3.2, 4, "#f2e2b8", "OUR 40TH\nYEAR", "#2f4f3f")
end
ROOM["55post"] = function(kit, info)
	goodsShop(kit, info, parcel, 1.8, parcel, "STAMPS\n3 CENTS")
	-- A wall of brass boxes on one side of the door, a sack trolley.
	for r = 0, 3 do
		for c = 0, 5 do
			kit:box("PostBox", -kit.W / 2 + 4.6 + c * 1.1, 2 + r * 1.1, 12, 1, 1, 0.4, BRASS, "Metal")
		end
	end
	kit:box("PostBoxStand", -kit.W / 2 + 7.35, 0.08, 12.2, 6.8, 6.6, 0.5, WOOD, "Wood", true)
	kit:box("SackCart", 5, 0.5, 11, 3, 0.2, 4, WOOD, "Wood", true)
	for k = 0, 1 do
		kit:ball("MailSack", 5, 1.7, 10 + k * 2, 2, "#c9b48a", "Fabric")
		kit:pole("SackTie", 5, 2.6, 10 + k * 2, 0.4, 0.5, "#8a6a48", "Fabric")
	end
end
ROOM["55laundry"] = function(kit, info)
	local W, D = kit.W, kit.D
	-- A row of round-doored machines down each side, a folding table, wicker baskets.
	for _, s in { -1, 1 } do
		for k = 0, 4 do
			local a, b = s * (W / 2 - 2), 6 + k * 3.6
			kit:box("Washer", a, 0.08, b, 2.6, 3.6, 3.2, "#f3f4f0", "Metal", true)
			local r = kit:rod("WasherRing", a - s * 1.35, 2, b, 0.16, 2, "#cfd8de", "Metal")
			local g = kit:rod("WasherGlass", a - s * 1.42, 2, b, 0.16, 1.5, pick({ "#8fc1d4", "#e9a0a0", "#f2e2a8" }, k), "Glass")
			local _ = { r, g }
			kit:box("WasherPanel", a - s * 1.32, 3.1, b, 0.1, 0.4, 2.6, info.panel, "Metal")
		end
	end
	kit:legged("FoldTable", 0, 0.08, 11, 7, 3, 3, "#f3efe6", "Wood", true, "#cfd8de")
	for k = 0, 2 do
		linen(kit, -2.2 + k * 2.2, 3.1, 11, k)
	end
	for k = 0, 1 do
		kit:pole("WashBasket", -3 + k * 6, 0.08, 15.4, 1.6, 2.4, "#b98d5c", "WoodPlanks", true)
		kit:ball("WashPile", -3 + k * 6, 1.8, 15.4, 1.9, ({ "#f6f2e6", "#8fc1d4" })[k + 1], "Fabric")
	end
	back(kit, -W / 2 + 3, math.min(2, W / 2 - 10), 3, 2, linen, info.panel)
	counter(kit, -3, D - 6, W * 0.42, info.panel, linen)
	board(kit, W / 2 - 6.4, 6.6, 6, 2.6, info.awning, "WASHED\nAND PRESSED", "#ffffff")
end
ROOM["55pianos"] = function(kit, info)
	local W, D = kit.W, kit.D
	local function upright(a: number, b: number, c: string)
		kit:box("PianoCase", a, 0.08, b, 5, 4.6, 1.6, c, "Wood", true)
		kit:box("PianoLid", a, 4.68, b, 5.3, 0.2, 1.9, c, "Wood")
		kit:box("PianoKeyBed", a, 2.3, b - 1.3, 4.8, 0.4, 1.3, c, "Wood")
		kit:box("PianoKeys", a, 2.7, b - 1.4, 4.4, 0.1, 0.9, "#f6f2e6")
		for k = 0, 9 do
			kit:box("BlackKey", a - 1.95 + k * 0.43, 2.8, b - 1.2, 0.18, 0.08, 0.5, "#1d1b1f")
		end
		kit:box("MusicStand", a, 3.2, b - 0.95, 1.8, 1.1, 0.12, c, "Wood").rx = 0.15
		kit:box("SheetMusic", a, 3.25, b - 1.06, 1.3, 0.9, 0.06, CREAM).rx = 0.15
		kit:box("PianoBench", a, 1.4, b - 3.4, 2.8, 0.4, 1.3, "#7a2f3a", "Leather", true)
		for _, e in { -1.1, 1.1 } do
			kit:box("PianoBenchLeg", a + e, 0.08, b - 3.4, 0.24, 1.4, 1, c, "Wood")
			kit:box("PianoLeg", a + e * 1.9, 0.08, b - 1.7, 0.3, 2.3, 0.3, c, "Wood")
		end
	end
	upright(-W / 4 - 0.5, D - 2.4, "#4a2a1a")
	upright(W / 4 + 0.5, D - 2.4, "#26201d")
	kit:spot(-W / 4 - 0.5, D - 5.8, 0, 1, 1.8)
	-- The grand in the window, its lid up.
	local a, b = -1, 11
	kit:box("GrandCase", a, 2.3, b, 5.4, 1.2, 4, "#1d1b1f", "Wood", true)
	kit:pole("GrandCurve", a + 1.2, 2.3, b + 2, 1.2, 3, "#1d1b1f", "Wood")
	kit:box("GrandKeys", a - 3, 2.8, b, 0.9, 0.12, 3.6, "#f6f2e6")
	kit:box("GrandBed", a - 3, 2.4, b, 1.1, 0.4, 4, "#1d1b1f", "Wood")
	kit:box("GrandLid", a + 0.6, 4.5, b + 1.4, 4.8, 0.16, 3.6, "#1d1b1f", "Wood").rx = -0.7
	kit:pole("LidProp", a + 1.6, 3.4, b - 0.6, 1.4, 0.1, BRASS, "Metal")
	kit:box("GrandGold", a + 0.6, 3.52, b, 3.8, 0.08, 3.4, BRASS, "Metal")
	for _, e in { { -2.3, -1.6 }, { -2.3, 1.6 }, { 2, 0.4 } } do
		kit:pole("GrandLeg", a + e[1], 0.08, b + e[2], 2.3, 0.45, "#1d1b1f", "Wood")
	end
	kit:box("GrandStool", a - 5, 1.4, b, 1.4, 0.4, 2.4, "#7a2f3a", "Leather", true)
	for _, e in { -0.9, 0.9 } do
		kit:box("GrandStoolLeg", a - 5, 0.08, b + e, 1, 1.4, 0.24, "#1d1b1f", "Wood")
	end
	-- Violins and horns on the walls.
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			local wa, v = s * (W / 2 - 0.6), 8 + k * 5
			if (k + (if s > 0 then 1 else 0)) % 2 == 0 then
				kit:rod("Violin", wa, 6.4, v, 0.4, 1.7, "#a5562a", "Wood")
				kit:rod("Violin", wa, 7.5, v, 0.4, 1.3, "#a5562a", "Wood")
				kit:box("ViolinNeck", wa - s * 0.1, 8, v, 0.24, 2, 0.24, "#26201d", "Wood")
			else
				for j = 0, 3 do
					kit:box("HornBody", wa - s * 0.2, 6.6 + j * 0.3, v, 0.2, 0.18, 2.6, BRASS, "Metal")
				end
				kit:ball("HornBell", wa - s * 0.3, 7, v - 1.6, 1.1, BRASS, "Metal")
			end
		end
	end
	kit:box("TillStand", W / 2 - 4, 0.08, 15.6, 3.4, 3.2, 1.8, WOOD, "Wood", true)
	till(kit, W / 2 - 4, 3.3, 15.6)
	kit:spot(W / 2 - 4, 18, 0, -1, nil, "staff")
	board(kit, 0, 8, 9, 2.6, info.awning, "LESSONS 50 CENTS", "#ffe2a0")
end
ROOM["55fishing"] = function(kit, info)
	goodsShop(kit, info, lure, 1.7, lure, "WORMS\nIN BACK")
	-- A rack of rods, a canoe hung from the ceiling, a big one on a plaque.
	for k = 0, 6 do
		local r = kit:pole("FishRod", -5 + k * 0.7, 0.6, 9, 7.4, 0.12, pick(MUTED, k), "Wood")
		r.solid = false
		kit:pole("RodGrip", -5 + k * 0.7, 0.6, 9, 1.4, 0.26, "#c9a27a", "Fabric")
	end
	kit:box("RodRack", -2.9, 0.08, 9, 5.6, 0.6, 1, WOOD, "Wood", true)
	kit:box("RodRackTop", -2.9, 3.4, 9, 5.6, 0.3, 0.5, WOOD, "Wood")
	local y = 11.4
	for _, s in { -1, 1 } do
		kit:box("CanoeSide", 4 + s * 0.9, y, 13, 0.2, 1.2, 11, "#a5403a", "Wood").rz = -s * 0.3
	end
	kit:box("CanoeFloor", 4, y, 13, 1.4, 0.2, 10.6, "#8a3a30", "Wood")
	for _, e in { -1, 1 } do
		-- (Its sides come together at a point fore and aft.)
		for _, q in { -1, 1 } do
			local p = kit:box("CanoeBow", 4 + q * 0.5, y + 0.1, 13 + e * 6.4, 0.2, 1.3, 2.4, "#a5403a", "Wood")
			p.ry = -q * e * 0.45
		end
		kit:box("CanoeSeat", 4, y + 0.8, 13 + e * 3, 1.9, 0.14, 0.9, "#c9a27a", "Wood")
	end
	for _, v in { 9, 17 } do
		kit:rod("CanoeRope", 4, (kit.H + y + 1) / 2, v, kit.H - y - 1, 0.1, "#c9b48a").rz = HALF_PI
	end
	kit:box("FishPlaque", kit.W / 2 - 6.4, 10, kit.D - 0.6, 4, 1.8, 0.2, "#5e3a26", "Wood")
	local f = kit:ball("BigFish", kit.W / 2 - 6.4, 10.9, kit.D - 0.9, 1, "#6f9aa8", "SmoothPlastic")
	f.s, f.w, f.h, f.d = "Egg", 2.8, 0.9, 0.5
	kit:box("FishTail", kit.W / 2 - 4.9, 10.6, kit.D - 0.9, 0.5, 0.9, 0.12, "#6f9aa8")
end
ROOM["55optics"] = function(kit, info)
	goodsShop(kit, info, eyeglasses, 1.6, eyeglasses, "E F P\nT O Z L P")
	-- The testing chair and its lens on an arm; giant spectacles in the window.
	kit:box("TestSeat", 0, 1.4, 12, 2.2, 0.6, 2.2, "#35507e", "Leather", true)
	kit:pole("TestStem", 0, 0.08, 12, 1.4, 0.8, "#cfd8de", "Metal")
	kit:box("TestBack", 0, 2, 13, 2.2, 2.8, 0.4, "#35507e", "Leather")
	kit:spot(0, 12, 0, -1, 2)
	kit:pole("LensPost", 2.4, 0.08, 11, 5, 0.24, "#cfd8de", "Metal")
	kit:box("LensArm", 1.3, 4.9, 11, 2.4, 0.18, 0.18, "#cfd8de", "Metal")
	for _, e in { -0.45, 0.45 } do
		local r = kit:rod("Lens", e, 4.7, 11, 0.3, 0.8, "#26221f", "Metal")
		r.ry = HALF_PI
	end
	for _, s in { -1, 1 } do
		local a = -kit.W / 4 - 0.6 + s * 1.5
		local r = kit:rod("BigRim", a, 5.4, 3, 0.3, 2.6, "#26221f")
		r.ry = HALF_PI
		local g = kit:rod("BigLens", a, 5.4, 3, 0.36, 2.1, "#cfe6ec", "Glass")
		g.ry = HALF_PI
	end
	for _, e in { -1.5, 1.5 } do
		kit:pole("BigCord", -kit.W / 4 - 0.6 + e, 6.7, 3, kit.H - 7, 0.08, "#4a3a2e")
	end
	kit:box("BigBridge", -kit.W / 4 - 0.6, 5.7, 3, 0.8, 0.3, 0.3, "#26221f")
end

-- Gives shared/Interiors these kinds (kinds: its KINDS; fit, more: its furnishers). Each draws all
-- its own fittings, so nothing of today's (shared/Interiors' fittings) is added to it.
function PastRooms.add(kinds: { [string]: any }, fit: { [string]: any }, more: { [string]: any })
	for kind, info in PastRooms.KINDS do
		assert(ROOM[kind], `no room for {kind}`)
		kinds[kind] = info
		info.past = true
		fit[kind] = function(kit: Kit)
			basics(kit, info)
			ROOM[kind](kit, info)
			for _, p in kit.out do
				if p.text then
					p.centre = true
				end
			end
		end
		more[kind] = function() end
	end
end

return PastRooms
