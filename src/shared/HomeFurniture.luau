--!strict
-- What every piece of home furniture (shared/Homes.ITEMS) looks like: drawn into a kit (shared/
-- HomeRooms.kit) whose origin is the middle of the item's footprint on the floor, x across its w, z
-- across its d, its front facing -z (a sofa looks towards -z, a bed's head is at +z). tint: the
-- paint colour for items that take one (Homes.PAINT), else nil.
--
-- Same pieces in a flat (client/HomeView), in furnish mode's cards and ghost (client/HomeFurnish).

local HomeFurniture = {}

local DARK = "#4e342e"
local OAK = "#c8a27a"
local STEEL = "#b0bec5"
local BLACK = "#263238"
local WHITE = "#fafafa"
local CUSHION = "#eceff1"

local function shade(hex: string, f: number): string
	local r = tonumber(string.sub(hex, 2, 3), 16) :: number
	local g = tonumber(string.sub(hex, 4, 5), 16) :: number
	local b = tonumber(string.sub(hex, 6, 7), 16) :: number
	local function c(v: number): string
		return string.format("%02x", math.clamp(math.floor(v * f + 0.5), 0, 255))
	end
	return "#" .. c(r) .. c(g) .. c(b)
end
HomeFurniture.shade = shade

type Kit = any
type Draw = (k: Kit, w: number, d: number, c: string) -> ()

local function legs(k: Kit, w: number, d: number, h: number, inset: number, c: string, size: number?)
	local s = size or 0.3
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:box("Leg", x * (w / 2 - inset), 0, z * (d / 2 - inset), s, h, s, c, "Wood")
		end
	end
end

local function sofaBody(k: Kit, w: number, d: number, c: string)
	local dark = shade(c, 0.8)
	k:box("SofaBase", 0, 0.3, 0, w, 1.3, d, dark, "SmoothPlastic", true)
	k:box("SofaBack", 0, 1.6, d / 2 - 0.5, w, 2.2, 1, c, "SmoothPlastic", true)
	for _, e in { -1, 1 } do
		k:box("SofaArm", e * (w / 2 - 0.45), 1.6, 0, 0.9, 1.1, d, c, "SmoothPlastic", true)
		-- A rolled top on each arm, and piping down its front.
		local roll = k:rod("ArmRoll", e * (w / 2 - 0.45), 2.7, 0, d - 0.1, 0.95, c, "SmoothPlastic")
		roll.ry = math.pi / 2
		k:box("Piping", e * (w / 2 - 0.45), 0.4, -d / 2 - 0.04, 0.95, 2.3, 0.08, shade(c, 0.7), "SmoothPlastic")
	end
	k:rod("BackRoll", 0, 3.8, d / 2 - 0.5, w - 0.1, 0.95, c, "SmoothPlastic")
	local seats = math.max(1, math.floor((w - 1.8) / 2.8))
	local sw = (w - 1.8) / seats
	for i = 1, seats do
		local x = -w / 2 + 0.9 + (i - 0.5) * sw
		k:box("Cushion", x, 1.6, -0.4, sw - 0.15, 0.5, d - 1.6, shade(c, 1.08), "SmoothPlastic", true)
		k:box("BackCushion", x, 2.1, d / 2 - 1.2, sw - 0.3, 1.4, 0.5, shade(c, 1.12), "SmoothPlastic")
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:pole("Foot", x * (w / 2 - 0.4), 0, z * (d / 2 - 0.4), 0.3, 0.28, "#3e2723", "Wood")
		end
	end
	-- A pair of scatter cushions leaning in the corners.
	if w >= 5 then
		for _, e in { -1, 1 } do
			local p = k:box("Scatter", e * (w / 2 - 1.6), 2.1, d / 2 - 1.55, 1.3, 1.2, 0.35, shade(c, 1.35), "SmoothPlastic")
			p.ry = (p.ry or 0) + e * 0.25
		end
	end
end

local function bedBody(k: Kit, w: number, d: number, c: string, bunk: boolean?)
	k:box("BedFrame", 0, 0.3, 0, w, 0.9, d, DARK, "Wood", true)
	k:box("Headboard", 0, 0, d / 2 - 0.25, w, 4.6, 0.5, DARK, "Wood", true)
	k:box("HeadCap", 0, 4.6, d / 2 - 0.25, w + 0.1, 0.2, 0.6, shade(DARK, 0.8), "Wood")
	-- Upholstered panels on the headboard, buttoned in a grid.
	local cols = math.max(1, math.floor(w / 2.2))
	local pw = (w - 0.6) / cols
	for i = 1, cols do
		local x = -w / 2 + 0.3 + (i - 0.5) * pw
		k:box("HeadPad", x, 1.9, d / 2 - 0.55, pw - 0.12, 2.4, 0.12, shade(c, 0.55), "SmoothPlastic")
	end
	k:box("Mattress", 0, 1.2, -0.1, w - 0.4, 0.8, d - 0.8, WHITE, "SmoothPlastic", true)
	-- The duvet over the top and hanging down both sides and the foot.
	k:box("Duvet", 0, 1.6, -1, w - 0.1, 0.5, d - 2.6, c, "SmoothPlastic")
	for _, e in { -1, 1 } do
		k:box("DuvetSide", e * (w / 2 - 0.08), 1.25, -1, 0.12, 0.85, d - 2.6, c, "SmoothPlastic")
	end
	k:box("DuvetFoot", 0, 1.25, -d / 2 + 0.25, w - 0.1, 0.85, 0.12, c, "SmoothPlastic")
	k:box("DuvetFold", 0, 1.7, d / 2 - 3.2, w - 0.2, 0.45, 0.8, shade(c, 1.15), "SmoothPlastic")
	local pillows = if w >= 6 then 2 else 1
	for i = 1, pillows do
		local x = if pillows == 1 then 0 else (i - 1.5) * (w / 2)
		k:box("Pillow", x, 2, d / 2 - 1.5, math.min(2.6, w / pillows - 0.6), 0.6, 1.4, CUSHION, "SmoothPlastic")
	end
	legs(k, w, d, 0.3, 0.3, DARK, 0.4)
	if bunk then
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				k:box("BunkPost", x * (w / 2 - 0.2), 0, z * (d / 2 - 0.2), 0.4, 8.6, 0.4, DARK, "Wood")
			end
		end
		k:box("TopFrame", 0, 4.8, 0, w, 0.6, d, DARK, "Wood", true)
		k:box("TopMattress", 0, 5.4, 0, w - 0.4, 0.7, d - 0.6, WHITE, "SmoothPlastic", true)
		k:box("TopDuvet", 0, 5.9, -0.8, w - 0.3, 0.4, d - 2.4, shade(c, 0.85), "SmoothPlastic")
		k:box("TopPillow", 0, 6.1, d / 2 - 1.4, w - 1.2, 0.5, 1.2, CUSHION, "SmoothPlastic")
		k:box("Rail", 0, 6.4, -d / 2 + 0.2, w, 0.3, 0.2, DARK, "Wood")
		for i = 0, 3 do
			k:box("Rung", w / 2 - 0.3, 1 + i * 1.2, -d / 2 + 1.2, 0.2, 0.2, 1.4, OAK, "Wood")
		end
	end
end

local function chair(k: Kit, c: string, seatY: number, wood: string)
	legs(k, 1.8, 1.8, seatY, 0.2, wood, 0.22)
	k:box("Seat", 0, seatY, 0, 1.9, 0.25, 1.9, wood, "Wood", true)
	k:box("SeatPad", 0, seatY + 0.25, 0, 1.7, 0.2, 1.7, c, "SmoothPlastic")
	k:box("ChairBack", 0, seatY + 0.25, 0.8, 1.9, 2.4, 0.22, wood, "Wood")
	k:box("BackPad", 0, seatY + 1.2, 0.65, 1.6, 1.3, 0.12, c, "SmoothPlastic")
end

local function tableTop(k: Kit, w: number, d: number, h: number, top: string, leg: string)
	k:box("TableTop", 0, h - 0.3, 0, w, 0.3, d, top, "Wood", true)
	legs(k, w, d, h - 0.3, 0.4, leg, 0.35)
end

local function plantBall(k: Kit, x: number, y: number, z: number, s: number)
	k:pole("Pot", x, y, z, 1.1 * s, 1.1 * s, "#a1887f", "SmoothPlastic")
	k:ball("Leaves", x, y + 1.1 * s + 0.8 * s, z, 2 * s, "#4f8a33", "SmoothPlastic")
	k:ball("Leaves", x + 0.4 * s, y + 1.1 * s + 1.5 * s, z - 0.2 * s, 1.4 * s, "#5d9c3a", "SmoothPlastic")
end

local DRAW: { [string]: Draw } = {}

-- Seats
DRAW["armchair"] = function(k, w, d, c)
	sofaBody(k, w, d, c)
end
DRAW["sofa"] = function(k, w, d, c)
	sofaBody(k, w, d, c)
	k:box("Throw", w / 2 - 2, 1.62, -0.2, 1.6, 0.55, d - 1.6, shade(c, 0.65), "SmoothPlastic")
end
DRAW["corner-sofa"] = function(k, w, d, c)
	-- An L: a long run across the back and a chaise down the -x side.
	local dark = shade(c, 0.8)
	k:box("SofaBase", 0, 0.3, d / 2 - 2, w, 1.3, 4, dark, "SmoothPlastic", true)
	k:box("SofaBase", -w / 2 + 2, 0.3, -2, 4, 1.3, d - 4, dark, "SmoothPlastic", true)
	k:box("SofaBack", 0, 1.6, d / 2 - 0.5, w, 2.2, 1, c, "SmoothPlastic", true)
	k:box("SofaBack", -w / 2 + 0.5, 1.6, 0, 1, 2.2, d, c, "SmoothPlastic", true)
	k:box("SofaArm", w / 2 - 0.45, 1.6, d / 2 - 2, 0.9, 1.1, 4, c, "SmoothPlastic", true)
	k:box("SofaArm", -w / 2 + 2, 1.6, -d / 2 + 0.45, 4, 1.1, 0.9, c, "SmoothPlastic", true)
	for i = 0, 2 do
		k:box("Cushion", -w / 2 + 3.6 + i * 2.6, 1.6, d / 2 - 2.3, 2.4, 0.5, 2.6, shade(c, 1.08), "SmoothPlastic", true)
	end
	k:box("Cushion", -w / 2 + 2.3, 1.6, -1.2, 2.6, 0.5, d - 5.2, shade(c, 1.08), "SmoothPlastic", true)
	k:box("Pillow", w / 2 - 2, 2.1, d / 2 - 1.4, 1.4, 1.2, 0.5, "#ffb74d", "SmoothPlastic")
	k:box("Pillow", -w / 2 + 1.4, 2.1, -d / 2 + 2, 0.5, 1.2, 1.4, "#ffb74d", "SmoothPlastic")
end
DRAW["beanbag"] = function(k, w, d, c)
	k:ball("Bag", 0, 1.1, 0, 2.8, c, "SmoothPlastic")
	k:ball("Dent", 0, 1.85, -0.2, 1.9, shade(c, 1.1), "SmoothPlastic")
	k:ball("Back", 0, 2.1, 0.7, 1.6, shade(c, 0.9), "SmoothPlastic")
end
DRAW["dining-chair"] = function(k, w, d, c)
	chair(k, c, 2.2, OAK)
end
DRAW["bar-stool"] = function(k, w, d, c)
	k:pole("StoolStem", 0, 0.2, 0, 3.2, 0.25, STEEL, "Metal")
	k:pole("StoolBase", 0, 0, 0, 0.2, 1.6, STEEL, "Metal")
	k:pole("FootRing", 0, 1.5, 0, 0.12, 1.3, STEEL, "Metal")
	k:pole("StoolSeat", 0, 3.4, 0, 0.45, 1.7, c, "SmoothPlastic", true)
end
DRAW["gaming-chair"] = function(k, w, d, c)
	k:pole("ChairBase", 0, 0, 0, 0.3, 2.6, BLACK, "Metal")
	k:pole("ChairStem", 0, 0.3, 0, 1.4, 0.35, STEEL, "Metal")
	k:box("Seat", 0, 1.7, -0.1, 2.2, 0.5, 2.2, BLACK, "SmoothPlastic", true)
	k:box("SeatStripe", 0, 2.2, -0.1, 0.7, 0.05, 2, c, "SmoothPlastic")
	k:box("ChairBack", 0, 2.1, 1, 2.2, 3.6, 0.5, BLACK, "SmoothPlastic")
	k:box("BackStripe", 0, 2.6, 0.73, 0.7, 3, 0.05, c, "SmoothPlastic")
	k:box("Headrest", 0, 5.2, 0.85, 1.2, 0.6, 0.3, c, "SmoothPlastic")
	for _, e in { -1, 1 } do
		k:box("ArmRest", e * 1.15, 2.6, -0.1, 0.3, 0.3, 1.6, BLACK, "SmoothPlastic")
		k:box("ArmPost", e * 1.15, 1.9, 0.1, 0.25, 0.7, 0.25, STEEL, "Metal")
	end
end

-- Beds
DRAW["single-bed"] = function(k, w, d, c)
	bedBody(k, w, d, c)
end
DRAW["double-bed"] = function(k, w, d, c)
	bedBody(k, w, d, c)
end
DRAW["king-bed"] = function(k, w, d, c)
	bedBody(k, w, d, c)
	k:box("HeadPanel", 0, 2.2, d / 2 - 0.55, w - 1, 1.8, 0.15, shade(c, 0.75), "SmoothPlastic")
	k:box("BedRunner", 0, 2.12, -d / 2 + 2, w - 0.1, 0.1, 1.6, shade(c, 0.6), "SmoothPlastic")
end
DRAW["bunk-bed"] = function(k, w, d, c)
	bedBody(k, w, d, c, true)
end
DRAW["nightstand"] = function(k, w, d, c)
	k:box("Stand", 0, 0, 0, w, 2.2, d, OAK, "Wood", true)
	k:box("Drawer", 0, 1.2, -d / 2, w - 0.3, 0.7, 0.08, shade(OAK, 0.85), "Wood")
	k:box("Knob", 0, 1.55, -d / 2 - 0.08, 0.25, 0.2, 0.1, "#c9a227", "Metal")
	k:pole("LampBase", 0.3, 2.2, 0.2, 0.9, 0.3, "#c9a227", "Metal")
	local shadeP = k:pole("LampShade", 0.3, 3, 0.2, 0.8, 1.1, "#fff3e0", "Neon")
	shadeP.lamp = true
end
DRAW["wardrobe"] = function(k, w, d, c)
	k:box("Wardrobe", 0, 0, 0, w, 7.4, d, OAK, "Wood", true)
	k:box("WardrobeTop", 0, 7.4, 0, w + 0.2, 0.25, d + 0.2, shade(OAK, 0.85), "Wood")
	k:box("DoorLine", 0, 0.3, -d / 2, 0.08, 6.8, 0.06, shade(OAK, 0.6), "Wood")
	for _, e in { -1, 1 } do
		k:box("Handle", e * 0.35, 3.4, -d / 2 - 0.08, 0.12, 1.2, 0.12, STEEL, "Metal")
	end
	k:box("Plinth", 0, 0, -d / 2 + 0.05, w, 0.3, 0.1, DARK, "Wood")
end

-- Tables
DRAW["coffee-table"] = function(k, w, d, c)
	k:box("TableTop", 0, 1.3, 0, w, 0.25, d, OAK, "Wood", true)
	k:box("Shelf", 0, 0.4, 0, w - 0.6, 0.15, d - 0.4, OAK, "Wood")
	legs(k, w, d, 1.3, 0.25, BLACK, 0.2)
	k:box("Book", -0.8, 1.55, 0, 1, 0.2, 0.8, "#c62828")
	k:pole("Mug", 0.9, 1.55, 0.1, 0.4, 0.35, WHITE)
end
DRAW["dining-table"] = function(k, w, d, c)
	tableTop(k, w, d, 2.9, OAK, DARK)
	k:box("Runner", 0, 2.92, 0, w - 1.4, 0.04, 1.2, "#eceff1", "SmoothPlastic")
	k:pole("Vase", 0, 2.95, 0, 1, 0.5, "#4fc3f7", "Glass")
	k:ball("Flowers", 0, 4.2, 0, 0.9, "#ec407a", "SmoothPlastic")
end
DRAW["desk"] = function(k, w, d, c)
	tableTop(k, w, d, 2.8, WHITE, BLACK)
	k:box("Drawers", w / 2 - 0.9, 0, 0, 1.6, 2.5, d - 0.4, WHITE, "Wood")
	k:box("Monitor", 0, 3.2, d / 2 - 0.6, 2.6, 1.6, 0.15, BLACK, "Metal")
	k:box("Screen", 0, 3.3, d / 2 - 0.7, 2.4, 1.4, 0.05, "#4fc3f7", "Neon")
	k:box("MonitorStand", 0, 2.8, d / 2 - 0.5, 0.3, 0.5, 0.3, BLACK, "Metal")
	k:box("Keyboard", 0, 2.85, -0.2, 1.8, 0.1, 0.6, "#424242")
	k:box("Lamp", -w / 2 + 0.6, 2.8, d / 2 - 0.6, 0.2, 1.8, 0.2, BLACK, "Metal")
end
DRAW["side-table"] = function(k, w, d, c)
	k:pole("Top", 0, 2.1, 0, 0.2, 1.9, OAK, "Wood", true)
	k:pole("Stem", 0, 0.15, 0, 1.95, 0.25, BLACK, "Metal")
	k:pole("Foot", 0, 0, 0, 0.15, 1.2, BLACK, "Metal")
	plantBall(k, 0, 2.3, 0, 0.45)
end
DRAW["bookcase"] = function(k, w, d, c)
	k:box("CaseBack", 0, 0, d / 2 - 0.1, w, 7, 0.2, OAK, "Wood", true)
	for _, e in { -1, 1 } do
		k:box("CaseSide", e * (w / 2 - 0.12), 0, 0, 0.25, 7, d, OAK, "Wood", true)
	end
	local cols = { "#c62828", "#1565c0", "#2e7d32", "#f9a825", "#6a1b9a", "#ef6c00", "#00838f" }
	for i = 0, 4 do
		local y = i * 1.65
		k:box("Shelf", 0, y, 0, w - 0.3, 0.2, d - 0.2, OAK, "Wood", true)
		if i < 4 then
			local x = -w / 2 + 0.4
			local j = i
			while x < w / 2 - 0.8 do
				local bw = 0.25 + ((j * 7) % 3) * 0.1
				local bh = 1 + ((j * 5) % 4) * 0.12
				k:box("Book", x + bw / 2, y + 0.2, 0, bw, bh, d - 0.6, cols[1 + j % #cols])
				x += bw + 0.05
				j += 1
			end
		end
	end
end
DRAW["tv-unit"] = function(k, w, d, c)
	k:box("Cabinet", 0, 0.3, 0, w, 1.6, d, DARK, "Wood", true)
	for _, x in { -w / 3, 0, w / 3 } do
		k:box("CabinetDoor", x, 0.45, -d / 2, w / 3 - 0.2, 1.3, 0.06, shade(DARK, 1.2), "Wood")
	end
	legs(k, w, d, 0.3, 0.3, BLACK, 0.2)
	k:box("TvStand", 0, 1.9, 0.3, 1.4, 0.15, 0.8, BLACK, "Metal")
	k:box("TvNeck", 0, 2, 0.4, 0.3, 0.8, 0.2, BLACK, "Metal")
	k:box("Tv", 0, 2.6, 0.35, w - 1, 3.2, 0.2, "#111111", "Metal")
	k:box("TvScreen", 0, 2.75, 0.24, w - 1.3, 2.9, 0.05, "#1e88e5", "Neon")
	k:box("Speaker", -w / 2 + 0.4, 1.9, 0, 0.5, 0.9, 0.5, BLACK)
	k:box("Speaker", w / 2 - 0.4, 1.9, 0, 0.5, 0.9, 0.5, BLACK)
end

-- Kitchen
DRAW["counter"] = function(k, w, d, c)
	k:box("Cupboards", 0, 0.3, 0, w, 3, d, WHITE, "Wood", true)
	k:box("Kick", 0, 0, 0.1, w, 0.3, d - 0.2, BLACK)
	k:box("Worktop", 0, 3.3, 0, w + 0.1, 0.25, d + 0.1, "#cfd8dc", "Marble", true)
	for i = 0, 3 do
		local x = -w / 2 + (i + 0.5) * w / 4
		k:box("CupboardDoor", x, 0.45, -d / 2, w / 4 - 0.15, 2.7, 0.06, shade(WHITE, 0.95), "Wood")
		k:box("Handle", x + w / 8 - 0.4, 2.6, -d / 2 - 0.08, 0.12, 0.6, 0.12, STEEL, "Metal")
	end
	k:box("Sink", -w / 4, 3.4, 0, 2.2, 0.1, 1.6, "#90a4ae", "Metal")
	k:pole("Tap", -w / 4, 3.5, 0.9, 1.2, 0.2, STEEL, "Metal")
	k:rod("Spout", -w / 4, 4.6, 0.6, 0.7, 0.15, STEEL, "Metal").ry = math.pi / 2
	k:box("Hob", w / 4, 3.55, 0, 2.2, 0.06, 1.8, BLACK, "Glass")
	k:box("CuttingBoard", 0.4, 3.56, -0.2, 1.4, 0.1, 0.9, OAK, "Wood")
end
DRAW["fridge"] = function(k, w, d, c)
	k:box("Fridge", 0, 0, 0, w, 7.2, d, "#cfd8dc", "Metal", true)
	k:box("FridgeLine", 0, 4.6, -d / 2, w - 0.1, 0.08, 0.06, "#90a4ae", "Metal")
	k:box("Handle", w / 2 - 0.4, 2.2, -d / 2 - 0.12, 0.15, 2, 0.15, "#78909c", "Metal")
	k:box("Handle", w / 2 - 0.4, 5.2, -d / 2 - 0.12, 0.15, 1.6, 0.15, "#78909c", "Metal")
	k:box("Display", -0.6, 5.4, -d / 2 - 0.03, 0.7, 0.4, 0.05, "#4fc3f7", "Neon")
end
DRAW["oven"] = function(k, w, d, c)
	k:box("Oven", 0, 0, 0, w, 3.3, d, BLACK, "Metal", true)
	k:box("OvenDoor", 0, 0.5, -d / 2, w - 0.4, 2, 0.06, "#37474f", "Glass")
	k:box("OvenGlow", 0, 0.8, -d / 2 + 0.05, w - 1, 1.2, 0.04, "#ff8f00", "Neon")
	k:box("Handle", 0, 2.6, -d / 2 - 0.12, w - 0.8, 0.15, 0.15, STEEL, "Metal")
	k:box("Hob", 0, 3.3, 0, w, 0.12, d, "#212121", "Glass", true)
	for _, x in { -0.7, 0.7 } do
		for _, z in { -0.6, 0.6 } do
			k:pole("Ring", x, 3.42, z, 0.03, 0.8, "#c62828", "Neon")
		end
	end
	for i = -1, 1 do
		k:pole("Knob", i * 0.6, 3.05, -d / 2 - 0.05, 0.1, 0.25, STEEL, "Metal")
	end
end
DRAW["island"] = function(k, w, d, c)
	k:box("Island", 0, 0.3, 0.4, w, 3, d - 0.8, "#37474f", "Wood", true)
	k:box("Kick", 0, 0, 0.4, w - 0.2, 0.3, d - 1, BLACK)
	k:box("IslandTop", 0, 3.3, 0, w + 0.2, 0.3, d, "#eceff1", "Marble", true)
	-- Its stools on the -z side, under the overhang.
	for _, x in { -w / 4, w / 4 } do
		k:pole("Stool", x, 0, -d / 2 - 0.3, 2.4, 0.2, STEEL, "Metal")
		k:pole("StoolSeat", x, 2.4, -d / 2 - 0.3, 0.35, 1.3, OAK, "Wood")
	end
	k:pole("FruitBowl", 0, 3.6, 0, 0.35, 1.4, WHITE)
	k:ball("Fruit", -0.25, 3.9, 0, 0.45, "#e53935")
	k:ball("Fruit", 0.25, 3.9, 0.1, 0.45, "#fdd835")
end
DRAW["coffee-machine"] = function(k, w, d, c)
	k:box("BarCabinet", 0, 0, 0, w, 3, d, DARK, "Wood", true)
	k:box("BarTop", 0, 3, 0, w + 0.1, 0.2, d + 0.1, "#cfd8dc", "Marble")
	k:box("Machine", -0.6, 3.2, 0.2, 1.4, 1.6, 1.2, "#b0bec5", "Metal")
	k:box("MachineTop", -0.6, 4.8, 0.2, 1.4, 0.2, 1.2, "#78909c", "Metal")
	k:pole("Cup", -0.6, 3.25, -0.3, 0.4, 0.4, WHITE)
	k:box("Grinder", 0.9, 3.2, 0.3, 0.7, 1.2, 0.7, BLACK, "Metal")
	k:ball("Beans", 0.9, 4.65, 0.3, 0.7, "#5d4037", "Glass")
	for i = 0, 2 do
		k:pole("Mug", -1.2 + i * 0.6, 3.2, -0.6, 0.45, 0.4, ({ "#e53935", "#fdd835", "#1e88e5" })[i + 1])
	end
end

-- Lights
DRAW["floor-lamp"] = function(k, w, d, c)
	k:pole("LampBase", 0, 0, 0, 0.2, 1.4, BLACK, "Metal")
	k:pole("LampStem", 0, 0.2, 0, 5.2, 0.15, BLACK, "Metal")
	local s = k:pole("LampShade", 0, 5.2, 0, 1.4, 1.6, c, "SmoothPlastic")
	local glow = k:pole("LampGlow", 0, 5.25, 0, 1.2, 1.2, "#fff3e0", "Neon")
	glow.lamp = true
	glow.light = { range = 14, brightness = 1, colour = "#ffd9a0" }
	s.n = "LampShade"
end
DRAW["arc-lamp"] = function(k, w, d, c)
	k:box("ArcBase", 0, 0, d / 2 - 0.8, 1.4, 0.5, 1.4, "#eceff1", "Marble")
	k:pole("ArcStem", 0, 0.5, d / 2 - 0.8, 5, 0.2, STEEL, "Metal")
	local arm = k:rod("ArcArm", 0, 6.6, 0, d - 0.4, 0.18, STEEL, "Metal")
	arm.ry = math.pi / 2
	arm.rz = -0.35
	k:pole("ArcRise", 0, 5.4, d / 2 - 0.8, 1.6, 0.18, STEEL, "Metal")
	local shadeP = k:ball("ArcShade", 0, 6.2, -d / 2 + 0.8, 1.5, STEEL, "Metal")
	local glow = k:ball("ArcGlow", 0, 5.75, -d / 2 + 0.8, 0.9, "#fff3e0", "Neon")
	glow.lamp = true
	glow.light = { range = 14, brightness = 1, colour = "#ffd9a0" }
	shadeP.n = "ArcShade"
end
DRAW["lava-lamp"] = function(k, w, d, c)
	k:pole("LavaBase", 0, 0, 0, 0.8, 0.8, STEEL, "Metal")
	k:pole("LavaGlass", 0, 0.8, 0, 1.6, 0.6, shade(c, 0.6), "Glass").t = 0.3
	local b1 = k:ball("Blob", 0, 1.2, 0, 0.35, c, "Neon")
	b1.lamp = true
	k:ball("Blob", 0.05, 1.9, 0, 0.25, c, "Neon")
	k:pole("LavaCap", 0, 2.4, 0, 0.3, 0.5, STEEL, "Metal")
end
DRAW["fairy-lights"] = function(k, w, d, c)
	k:pole("TreePot", 0, 0, 0, 1, 1.2, "#eceff1", "SmoothPlastic")
	k:pole("Trunk", 0, 1, 0, 3, 0.2, "#5d4037", "Wood")
	k:ball("Crown", 0, 4.3, 0, 2.6, "#33691e", "SmoothPlastic")
	k:ball("Crown", 0, 5.4, 0, 1.8, "#558b2f", "SmoothPlastic")
	local cols = { "#ffd54f", "#ff8a65", "#81d4fa", "#ce93d8" }
	for i = 0, 9 do
		local a = i * 2.4
		local y = 3.4 + (i % 5) * 0.5
		-- On the crowns' surface, so every bulb shows.
		local rr = math.max(math.sqrt(math.max(0, 1.69 - (y - 4.3) ^ 2)), math.sqrt(math.max(0, 0.81 - (y - 5.4) ^ 2))) + 0.04
		local p = k:ball("FairyLight", math.cos(a) * rr, y, math.sin(a) * rr, 0.25, cols[1 + i % #cols], "Neon")
		p.lamp = true
	end
end

-- Decor
DRAW["rug"] = function(k, w, d, c)
	k:box("Rug", 0, 0, 0, w, 0.08, d, c, "SmoothPlastic")
	k:box("RugBorder", 0, 0.08, 0, w - 0.6, 0.02, d - 0.6, shade(c, 1.2), "SmoothPlastic")
	k:box("RugInner", 0, 0.1, 0, w - 1.4, 0.02, d - 1.4, c, "SmoothPlastic")
end
DRAW["round-rug"] = function(k, w, d, c)
	k:pole("Rug", 0, 0, 0, 0.08, w, c, "SmoothPlastic")
	k:pole("RugRing", 0, 0.08, 0, 0.02, w - 0.8, shade(c, 1.2), "SmoothPlastic")
	k:pole("RugMiddle", 0, 0.1, 0, 0.02, w - 1.8, c, "SmoothPlastic")
end
DRAW["plant"] = function(k, w, d, c)
	plantBall(k, 0, 0, 0, 1)
end
DRAW["palm"] = function(k, w, d, c)
	k:pole("PalmPot", 0, 0, 0, 1.6, 2.2, "#eceff1", "SmoothPlastic", true)
	k:pole("PalmTrunk", 0, 1.6, 0, 4.4, 0.4, "#8d6e63", "Wood")
	for i = 0, 5 do
		local a = i * math.pi / 3
		local leaf = k:box("Frond", math.cos(a) * 1.3, 5.8, math.sin(a) * 1.3, 3, 0.15, 0.9, "#43a047", "SmoothPlastic")
		leaf.ry = (leaf.ry or 0) - a
		leaf.rz = -0.4
	end
end
DRAW["painting"] = function(k, w, d, c)
	for _, e in { -1, 1 } do
		local leg = k:box("EaselLeg", e * 0.9, 0, 0.2, 0.2, 6, 0.2, OAK, "Wood")
		leg.rz = e * 0.12
	end
	k:box("EaselBack", 0, 0, 0.7, 0.2, 5.6, 0.2, OAK, "Wood")
	k:box("Ledge", 0, 2.2, -0.1, 2.6, 0.2, 0.5, OAK, "Wood")
	k:box("Canvas", 0, 2.4, 0, 2.6, 2.8, 0.12, WHITE, "SmoothPlastic")
	k:box("Sky", 0, 3.8, -0.08, 2.3, 1.2, 0.02, "#4fc3f7", "SmoothPlastic")
	k:box("Hill", 0, 2.7, -0.08, 2.3, 1.1, 0.02, "#66bb6a", "SmoothPlastic")
	k:ball("Sun", 0.6, 4.3, -0.1, 0.5, "#ffd54f", "SmoothPlastic")
end
DRAW["trophy-case"] = function(k, w, d, c)
	k:box("CaseBase", 0, 0, 0, w, 1.4, d, DARK, "Wood", true)
	k:box("CaseGlass", 0, 1.4, 0, w - 0.2, 4.4, d - 0.2, "#cfe6f2", "Glass").t = 0.65
	k:box("CaseTop", 0, 5.8, 0, w, 0.3, d, DARK, "Wood")
	k:box("CaseShelf", 0, 3.5, 0, w - 0.3, 0.12, d - 0.4, "#eceff1", "Glass")
	for i, x in { -1.2, 0, 1.2 } do
		local gold = ({ "#c9a227", "#b0bec5", "#a1887f" })[i]
		k:pole("Cup", x, 1.4, 0, 0.9, 0.6, gold, "Metal")
		k:pole("CupStem", x, 1.4, 0, 0.3, 0.25, gold, "Metal").y += 0.9
		k:pole("CupTop", x, 3.6, 0, 0.7, 0.5, gold, "Metal")
	end
	local l = k:box("CaseLight", 0, 5.65, 0, w - 0.6, 0.08, d - 0.6, "#fff8e1", "Neon")
	l.lamp = true
end
DRAW["blinds"] = function(k, w, d, c)
	-- Floor-standing blinds on a frame (for the glass): slats, a rail, the cord.
	k:box("BlindRail", 0, 9.2, 0, w, 0.4, 0.4, "#eceff1", "Metal")
	for _, e in { -1, 1 } do
		k:box("BlindPost", e * (w / 2 - 0.15), 0, 0, 0.2, 9.4, 0.2, "#eceff1", "Metal")
	end
	for i = 0, 11 do
		k:box("Slat", 0, 2 + i * 0.6, 0, w - 0.4, 0.06, 0.5, "#f5f0e6", "SmoothPlastic").rz = 0.25
	end
	k:box("Cord", w / 2 - 0.6, 3, -0.2, 0.06, 6, 0.06, "#bdbdbd")
end
DRAW["neon-sign"] = function(k, w, d, c)
	k:box("SignBack", 0, 0, 0.2, w, 0.3, 0.6, BLACK, "Metal")
	k:box("SignStand", 0, 0, 0.2, 0.3, 5.2, 0.3, BLACK, "Metal")
	k:box("SignBoard", 0, 5, 0.2, w, 2.6, 0.15, "#1a1a2e", "Glass")
	-- Glowing letters on clear glass, framed by a neon tube (a solid neon block hid letters of the same colour).
	local t = k:box("SignText", 0, 5.35, 0.08, w - 0.6, 1.8, 0.05, c, "Glass")
	t.t = 1
	t.text = "HOME"
	t.tc = c
	local top = k:box("SignTube", 0, 7.25, 0.08, w - 0.2, 0.12, 0.12, c, "Neon")
	top.lamp = true
	top.light = { range = 12, brightness = 1.5, colour = c }
	k:box("SignTube", 0, 5.13, 0.08, w - 0.2, 0.12, 0.12, c, "Neon").lamp = true
	k:box("SignTube", -w / 2 + 0.16, 5.13, 0.08, 0.12, 2.24, 0.12, c, "Neon").lamp = true
	k:box("SignTube", w / 2 - 0.16, 5.13, 0.08, 0.12, 2.24, 0.12, c, "Neon").lamp = true
end
DRAW["aquarium"] = function(k, w, d, c)
	k:box("TankStand", 0, 0, 0, w, 2.6, d, BLACK, "Wood", true)
	k:box("TankWater", 0, 2.6, 0, w - 0.2, 3, d - 0.2, "#4fc3f7", "Glass").t = 0.45
	k:box("TankLid", 0, 5.6, 0, w, 0.25, d, BLACK, "Metal")
	k:box("Gravel", 0, 2.6, 0, w - 0.4, 0.35, d - 0.4, "#ffcc80", "Sand")
	local fish = { "#ff7043", "#ffd54f", "#ba68c8", "#4dd0e1" }
	for i = 0, 3 do
		k:ball("Fish", -2 + i * 1.3, 3.6 + (i % 2) * 0.8, (i % 2) * 0.4 - 0.2, 0.45, fish[i + 1], "Neon")
	end
	k:box("Weed", -w / 2 + 0.8, 2.9, 0.3, 0.3, 1.8, 0.3, "#2e7d32", "SmoothPlastic")
	k:box("Weed", w / 2 - 1, 2.9, -0.2, 0.3, 1.4, 0.3, "#43a047", "SmoothPlastic")
	local l = k:box("TankLight", 0, 5.55, 0, w - 0.6, 0.06, d - 0.6, "#e1f5fe", "Neon")
	l.lamp = true
	l.light = { range = 10, brightness = 1, colour = "#81d4fa" }
end

-- Fun
DRAW["game-console"] = function(k, w, d, c)
	k:box("GameDesk", 0, 2.5, 0.3, w, 0.25, d - 0.6, BLACK, "Wood", true)
	for _, e in { -1, 1 } do
		k:box("DeskLeg", e * (w / 2 - 0.3), 0, 0.3, 0.3, 2.5, d - 0.8, BLACK, "Metal")
	end
	k:box("DeskGlow", 0, 2.45, 0.3, w - 0.4, 0.05, d - 0.9, "#7c4dff", "Neon").lamp = true
	for _, x in { -1.5, 1.5 } do
		k:box("Monitor", x, 3.6, d / 2 - 0.6, 2.7, 1.7, 0.15, "#111111", "Metal").ry = (if x < 0 then 0.25 else -0.25)
		k:box("Screen", x, 3.7, d / 2 - 0.7, 2.5, 1.5, 0.04, if x < 0 then "#00e5ff" else "#ff4081", "Neon").ry = (if x < 0 then 0.25 else -0.25)
	end
	k:box("MonitorArm", 0, 2.75, d / 2 - 0.5, 0.3, 1.2, 0.3, "#424242", "Metal")
	k:box("Keyboard", -0.3, 2.75, -0.1, 2, 0.12, 0.7, "#212121")
	k:box("KeyGlow", -0.3, 2.87, -0.1, 1.8, 0.02, 0.5, "#ff4081", "Neon")
	k:box("Mouse", 1.3, 2.75, -0.1, 0.35, 0.15, 0.5, "#212121")
	k:box("Tower", w / 2 - 0.8, 0, 0.3, 1, 2.2, 2, "#212121", "Metal")
	k:box("TowerGlass", w / 2 - 0.8, 0.2, -0.7, 0.9, 1.9, 0.05, "#7c4dff", "Neon")
	k:box("Headset", -w / 2 + 0.7, 2.75, 0.5, 0.8, 0.6, 0.3, BLACK)
end
DRAW["pool-table"] = function(k, w, d, c)
	k:box("PoolBody", 0, 1.2, 0, w, 1.4, d, DARK, "Wood", true)
	k:box("Felt", 0, 2.6, 0, w - 0.8, 0.1, d - 0.8, "#2e7d32", "SmoothPlastic")
	for _, e in { -1, 1 } do
		k:box("Cushion", 0, 2.6, e * (d / 2 - 0.3), w - 0.6, 0.3, 0.3, "#1b5e20", "SmoothPlastic")
		k:box("Cushion", e * (w / 2 - 0.3), 2.6, 0, 0.3, 0.3, d - 0.6, "#1b5e20", "SmoothPlastic")
	end
	for _, x in { -w / 2 + 0.5, 0, w / 2 - 0.5 } do
		for _, z in { -d / 2 + 0.5, d / 2 - 0.5 } do
			k:pole("Pocket", x, 2.55, z, 0.2, 0.55, "#111111")
		end
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:box("PoolLeg", x * (w / 2 - 0.7), 0, z * (d / 2 - 0.7), 0.8, 1.2, 0.8, DARK, "Wood")
		end
	end
	local balls = { "#fdd835", "#1e88e5", "#e53935", "#8e24aa", "#fb8c00", "#43a047", "#212121" }
	for i, col in balls do
		local row = math.floor((i - 1) / 3)
		k:ball("Ball", 1.6 + row * 0.38, 2.88, -0.4 + ((i - 1) % 3) * 0.38 - row * 0.15, 0.35, col)
	end
	k:ball("CueBall", -2, 2.88, 0, 0.35, WHITE)
	local cue = k:rod("Cue", 0, 2.95, -d / 2 + 0.9, 5.4, 0.12, OAK, "Wood")
	cue.ry = 0.05
end
DRAW["piano"] = function(k, w, d, c)
	-- A grand: the curved body (steps of black), lid up, keys at the -z end, a stool.
	k:box("PianoBody", 0, 2.2, 0.5, w, 1.4, d - 3, "#111111", "SmoothPlastic", true)
	k:box("PianoTail", 0.6, 2.2, d / 2 - 1.2, w - 1.4, 1.4, 1.6, "#111111", "SmoothPlastic", true)
	k:box("PianoTail", 1.2, 2.2, d / 2 - 0.3, w - 2.8, 1.4, 0.6, "#111111", "SmoothPlastic", true)
	local lid = k:box("PianoLid", 0.6, 4.4, 1, w - 0.6, 0.12, d - 3.4, "#111111", "SmoothPlastic")
	lid.rz = 0.5
	k:box("LidProp", -w / 2 + 1, 3.6, 0.4, 0.1, 1.8, 0.1, "#111111")
	k:box("Keybed", 0, 2.3, -d / 2 + 1.5, w - 0.4, 1, 1.2, "#111111", "SmoothPlastic")
	k:box("Keys", 0, 3.3, -d / 2 + 1.4, w - 0.8, 0.12, 0.9, WHITE)
	for i = 0, 13 do
		if i % 7 ~= 2 and i % 7 ~= 6 then
			k:box("BlackKey", -w / 2 + 0.7 + i * ((w - 1.4) / 14), 3.42, -d / 2 + 1.6, 0.18, 0.1, 0.5, "#111111")
		end
	end
	for _, p in { { -w / 2 + 0.6, -d / 2 + 2 }, { w / 2 - 0.6, -d / 2 + 2 }, { 0.6, d / 2 - 1.2 } } do
		k:box("PianoLeg", p[1], 0, p[2], 0.45, 2.2, 0.45, "#111111", "SmoothPlastic")
	end
	k:box("PianoStool", 0, 0, -d / 2 + 0.1, 2.4, 1.8, 1.1, "#111111", "SmoothPlastic")
	k:box("StoolTop", 0, 1.8, -d / 2 + 0.1, 2.4, 0.3, 1.1, "#3e2723", "SmoothPlastic")
end
DRAW["treadmill"] = function(k, w, d, c)
	k:box("TreadBase", 0, 0, 0.5, w, 0.7, d - 1, "#37474f", "Metal", true)
	k:box("Belt", 0, 0.7, 0.6, w - 0.6, 0.06, d - 1.6, "#212121", "SmoothPlastic")
	for _, e in { -1, 1 } do
		k:box("Upright", e * (w / 2 - 0.2), 0.7, -d / 2 + 0.6, 0.25, 4, 0.25, "#90a4ae", "Metal")
		k:box("Handrail", e * (w / 2 - 0.2), 3.6, -d / 2 + 1.4, 0.2, 0.2, 1.8, "#90a4ae", "Metal")
	end
	k:box("Console", 0, 4.4, -d / 2 + 0.6, w, 1, 0.5, "#263238", "Metal")
	k:box("ConsoleScreen", 0, 4.6, -d / 2 + 0.32, 1.4, 0.6, 0.05, "#64ffda", "Neon")
end
DRAW["arcade-machine"] = function(k, w, d, c)
	k:box("Cabinet", 0, 0, 0.3, w, 6.8, d - 0.6, "#311b92", "Wood", true)
	k:box("Marquee", 0, 5.8, -d / 2 + 0.35, w - 0.3, 0.9, 0.08, "#ff4081", "Neon").lamp = true
	k:box("ArcadeScreen", 0, 3.4, -d / 2 + 0.6, w - 0.7, 2, 0.08, "#00e5ff", "Neon").rz = 0
	k:box("ControlPanel", 0, 2.6, -d / 2 + 0.3, w, 0.3, 1.2, "#212121", "Metal")
	k:pole("Stick", -0.6, 2.9, -d / 2 + 0.2, 0.5, 0.12, BLACK)
	k:ball("StickTop", -0.6, 3.5, -d / 2 + 0.2, 0.35, "#e53935")
	for i = 0, 2 do
		k:pole("Button", 0.2 + i * 0.45, 2.9, -d / 2 + 0.2, 0.1, 0.3, ({ "#fdd835", "#43a047", "#1e88e5" })[i + 1], "Neon")
	end
	k:box("SideArt", -w / 2 - 0.03, 0.5, 0.3, 0.05, 5, d - 1, "#ff4081", "Neon")
	k:box("SideArt", w / 2 + 0.03, 0.5, 0.3, 0.05, 5, d - 1, "#ff4081", "Neon")
end
DRAW["dj-booth"] = function(k, w, d, c)
	k:box("Booth", 0, 0, 0.2, w, 3.4, d - 0.4, "#212121", "Metal", true)
	k:box("BoothFront", 0, 0.3, -d / 2 + 0.15, w - 0.4, 2.6, 0.08, "#7c4dff", "Neon").lamp = true
	k:box("BoothTop", 0, 3.4, 0.2, w + 0.2, 0.2, d - 0.2, "#111111", "Metal")
	for _, x in { -w / 4 - 0.4, w / 4 + 0.4 } do
		k:pole("Deck", x, 3.6, 0.3, 0.15, 1.8, "#424242", "Metal")
		k:pole("Platter", x, 3.75, 0.3, 0.06, 1.5, "#111111")
		k:pole("Label", x, 3.81, 0.3, 0.02, 0.5, "#ff4081", "Neon")
	end
	k:box("Mixer", 0, 3.6, 0.3, 1.4, 0.2, 1.4, "#37474f", "Metal")
	for i = 0, 3 do
		k:box("Fader", -0.45 + i * 0.3, 3.8, 0.3, 0.1, 0.12, 0.5, "#00e5ff", "Neon")
	end
	for _, e in { -1, 1 } do
		k:box("Speaker", e * (w / 2 - 0.6), 3.6, 0.6, 1, 2.2, 1, "#111111", "Metal")
		k:pole("Cone", e * (w / 2 - 0.6), 4.4, 0.08, 0.1, 0.8, "#424242").rz = 0
	end
end
DRAW["hot-tub"] = function(k, w, d, c)
	k:box("TubShell", 0, 0, 0, w, 3, d, "#8d6e63", "WoodPlanks", true)
	k:box("TubRim", 0, 3, 0, w, 0.3, d, "#6d4c41", "Wood")
	k:box("TubWater", 0, 2.4, 0, w - 1.2, 0.7, d - 1.2, "#4dd0e1", "Glass").t = 0.25
	local glow = k:box("TubGlow", 0, 2.2, 0, w - 1.6, 0.1, d - 1.6, "#80deea", "Neon")
	glow.lamp = true
	glow.light = { range = 14, brightness = 1.2, colour = "#80deea" }
	for i = 0, 5 do
		k:ball("Bubble", -2.5 + (i % 3) * 2.4, 3.15, -1.5 + math.floor(i / 3) * 3, 0.5, "#e0f7fa", "Glass").t = 0.3
	end
	k:box("Step", 0, 0, -d / 2 - 0.6, 3, 1.2, 1.2, "#6d4c41", "WoodPlanks", true)
	k:box("Towel", w / 2 - 1.5, 3.3, d / 2 - 0.4, 2, 0.2, 0.8, "#ef5350", "SmoothPlastic")
end
DRAW["car-stand"] = function(k, w, d, c)
	-- A turntable plinth with a little show car on it (a model, not a car you own), lit from above.
	k:pole("Plinth", 0, 0, 0, 0.8, math.min(w, d) - 0.4, "#eceff1", "Marble", true)
	k:pole("PlinthGlow", 0, 0.8, 0, 0.05, math.min(w, d) - 1, "#00e5ff", "Neon").lamp = true
	k:box("CarBody", 0, 1.6, 0, 6, 1.8, 13, "#e53935", "Metal", true)
	k:box("CarCabin", 0, 3.4, 0.8, 5.2, 1.6, 6.5, "#b71c1c", "Metal")
	k:box("Windscreen", 0, 3.4, -2.5, 5, 1.5, 0.2, "#90caf9", "Glass").rz = 0
	k:box("Spoiler", 0, 3.6, 6, 5.6, 0.25, 1, "#212121", "Metal")
	for _, x in { -1, 1 } do
		for _, z in { -4, 4 } do
			local wheel = k:rod("Wheel", x * 2.9, 1.8, z, 0.9, 2.2, "#212121")
			wheel.n = "Wheel"
			k:rod("Rim", x * 3.3, 1.8, z, 0.1, 1.3, STEEL, "Metal")
		end
	end
	for _, x in { -1.8, 1.8 } do
		k:box("Headlight", x, 2.4, -6.5, 1.2, 0.5, 0.1, "#fffde7", "Neon")
		k:box("Taillight", x, 2.4, 6.5, 1.2, 0.4, 0.1, "#ff1744", "Neon")
	end
end

function HomeFurniture.has(id: string): boolean
	return DRAW[id] ~= nil
end

-- Draw item `it` (shared/Homes.Item) into kit k, colour c (its paint, or nil).
function HomeFurniture.draw(k: Kit, it: any, c: string?)
	local f = DRAW[it.id]
	if f then
		f(k, it.w, it.d, c or "#90a4ae")
	end
end

return HomeFurniture
