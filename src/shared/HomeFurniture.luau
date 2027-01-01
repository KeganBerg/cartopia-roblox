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
local LONG_CAR = 13 -- the show car's length on a car stand (client/HomeShowCar)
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
		roll.ry = (roll.ry or 0) + math.pi / 2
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
	-- Its seams and a carry handle.
	k:pole("Seam", 0, 1.05, 0, 0.08, 2.86, shade(c, 0.7), "SmoothPlastic")
	k:box("BagHandle", 0, 2.75, 1.05, 0.9, 0.12, 0.25, shade(c, 0.6), "SmoothPlastic")
	k:pole("BagBase", 0, 0, 0, 0.2, 2.2, shade(c, 0.75), "SmoothPlastic")
end
DRAW["dining-chair"] = function(k, w, d, c)
	chair(k, c, 2.2, OAK)
end
DRAW["bar-stool"] = function(k, w, d, c)
	k:pole("StoolBase", 0, 0, 0, 0.2, 1.6, STEEL, "Metal")
	k:pole("BaseRing", 0, 0.2, 0, 0.1, 1.2, "#90a4ae", "Metal")
	k:pole("StoolStem", 0, 0.2, 0, 3.2, 0.25, STEEL, "Metal")
	k:pole("GasLift", 0, 2.4, 0, 0.8, 0.4, BLACK, "Metal")
	k:pole("FootRing", 0, 1.5, 0, 0.12, 1.3, STEEL, "Metal")
	for i = 0, 3 do
		local a = i * math.pi / 2
		local spoke = k:rod("FootSpoke", math.cos(a) * 0.35, 1.55, math.sin(a) * 0.35, 0.7, 0.08, STEEL, "Metal")
		spoke.ry = (spoke.ry or 0) - a
	end
	k:pole("StoolSeat", 0, 3.4, 0, 0.45, 1.7, c, "SmoothPlastic", true)
	k:pole("SeatPiping", 0, 3.55, 0, 0.12, 1.78, shade(c, 0.7), "SmoothPlastic")
	-- A low back rest.
	k:box("StoolBack", 0, 3.85, 0.7, 1.3, 0.9, 0.18, c, "SmoothPlastic")
	k:box("BackPost", 0, 3.6, 0.8, 0.12, 0.6, 0.12, STEEL, "Metal")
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
-- What's on: a race (a plain blue screen looked like a set with no signal). Drawn over a screen
-- whose bottom is `y`, at depth z, sw x sh: hills, the track, its white line and a car.
local function raceOnTv(k: any, y: number, z: number, sw: number, sh: number)
	k:box("TvShowHill", -sw * 0.2, y + sh * 0.4, z - 0.03, sw * 0.6, sh * 0.16, 0.04, "#2c6e49", "Neon")
	k:box("TvShowGrass", 0, y, z - 0.035, sw, sh * 0.42, 0.04, "#3f8f4f", "Neon")
	k:box("TvShowTrack", 0, y + sh * 0.07, z - 0.045, sw, sh * 0.25, 0.04, "#343a46", "Neon")
	k:box("TvShowLine", 0, y + sh * 0.18, z - 0.055, sw * 0.94, sh * 0.02, 0.04, "#cfd8dc", "Neon")
	k:box("TvShowCar", sw * 0.1, y + sh * 0.16, z - 0.07, sw * 0.26, sh * 0.12, 0.05, "#d8432f", "Neon")
	k:box("TvShowCarRoof", sw * 0.09, y + sh * 0.28, z - 0.07, sw * 0.13, sh * 0.08, 0.05, "#a8301f", "Neon")
	for _, x in { 0.01, 0.17 } do
		k:box("TvShowCarWheel", sw * x + sw * 0.01, y + sh * 0.12, z - 0.08, sw * 0.05, sh * 0.08, 0.05, "#15181d", "SmoothPlastic")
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
	k:box("TvScreen", 0, 2.75, 0.24, w - 1.3, 2.9, 0.05, "#1c6fb8", "Neon")
	raceOnTv(k, 2.75, 0.24, w - 1.3, 2.9)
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
	local spout = k:rod("Spout", -w / 4, 4.6, 0.6, 0.7, 0.15, STEEL, "Metal")
	spout.ry = (spout.ry or 0) + math.pi / 2
	k:box("Hob", w / 4, 3.55, 0, 2.2, 0.06, 1.8, BLACK, "Glass")
	k:box("CuttingBoard", 0.4, 3.56, -0.2, 1.4, 0.1, 0.9, OAK, "Wood")
end
DRAW["fridge"] = function(k, w, d, c)
	k:box("Fridge", 0, 0.3, 0.05, w, 6.9, d - 0.1, "#cfd8dc", "Metal", true)
	k:box("Kick", 0, 0, 0.15, w - 0.2, 0.3, d - 0.3, BLACK)
	-- Two doors, a freezer drawer under them.
	k:box("FridgeDoor", -w / 4, 2.6, -d / 2 - 0.02, w / 2 - 0.06, 4.5, 0.08, "#dfe6e9", "Metal")
	k:box("FridgeDoor", w / 4, 2.6, -d / 2 - 0.02, w / 2 - 0.06, 4.5, 0.08, "#dfe6e9", "Metal")
	k:box("Freezer", 0, 0.35, -d / 2 - 0.02, w - 0.06, 2.15, 0.08, "#d5dde0", "Metal")
	k:box("Handle", -0.15, 3.4, -d / 2 - 0.15, 0.12, 2.6, 0.12, "#78909c", "Metal")
	k:box("Handle", 0.15, 3.4, -d / 2 - 0.15, 0.12, 2.6, 0.12, "#78909c", "Metal")
	k:box("FreezerHandle", 0, 2.1, -d / 2 - 0.15, w - 0.8, 0.12, 0.12, "#78909c", "Metal")
	k:box("Display", -w / 4, 5.4, -d / 2 - 0.08, 0.7, 0.4, 0.05, "#4fc3f7", "Neon")
	k:box("Dispenser", -w / 4, 3.6, -d / 2 - 0.08, 0.7, 1.1, 0.06, "#37474f", "Glass")
	-- Magnets and a note on the door.
	k:box("Note", w / 4, 4.6, -d / 2 - 0.08, 0.6, 0.7, 0.02, "#fff59d", "SmoothPlastic")
	k:box("Magnet", w / 4 - 0.1, 5.0, -d / 2 - 0.1, 0.2, 0.2, 0.05, "#e53935", "SmoothPlastic")
	k:box("Magnet", w / 4 + 0.3, 3.9, -d / 2 - 0.1, 0.2, 0.2, 0.05, "#43a047", "SmoothPlastic")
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
	k:pole("BaseStep", 0, 0.2, 0, 0.15, 0.8, "#37474f", "Metal")
	k:pole("LampStem", 0, 0.35, 0, 5.05, 0.15, BLACK, "Metal")
	k:pole("Harp", 0, 5.1, 0, 0.12, 0.9, BLACK, "Metal")
	local s = k:pole("LampShade", 0, 5.2, 0, 1.4, 1.6, c, "SmoothPlastic")
	k:pole("ShadeTrim", 0, 6.45, 0, 0.1, 1.65, shade(c, 0.7), "SmoothPlastic")
	local glow = k:pole("LampGlow", 0, 5.25, 0, 1.2, 1.2, "#fff3e0", "Neon")
	glow.lamp = true
	glow.light = { range = 14, brightness = 1, colour = "#ffd9a0" }
	s.n = "LampShade"
end
DRAW["arc-lamp"] = function(k, w, d, c)
	k:box("ArcBase", 0, 0, d / 2 - 0.8, 1.4, 0.5, 1.4, "#eceff1", "Marble")
	k:pole("ArcStem", 0, 0.5, d / 2 - 0.8, 5, 0.2, STEEL, "Metal")
	local arm = k:rod("ArcArm", 0, 6.6, 0, d - 0.4, 0.18, STEEL, "Metal")
	arm.ry = (arm.ry or 0) + math.pi / 2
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
-- The first Gold in the Lava Run (shared/Eruption): a live coal off Mount Ember in a corked flask, on a
-- foot of its black rock. client/EmberLamp makes it glow brighter as the next eruption nears.
DRAW["bottled-ember"] = function(k, w, d, c)
	local ROCK = { "#3d3734", "#2f2a28", "#4a4440" }
	for i = 0, 6 do
		local a = i * math.pi * 2 / 7
		local p = k:box("EmberFoot", math.cos(a) * 0.6, 0, math.sin(a) * 0.6, 0.6, 0.4 + (i % 3) * 0.12, 0.62, ROCK[i % 3 + 1], "Basalt")
		p.ry = (p.ry or 0) - a
	end
	k:pole("EmberSeat", 0, 0.38, 0, 0.16, 1.14, "#c9973f", "Metal")
	-- The coal: black rock split with fire, on the flask's floor.
	local y = 1.18
	local core = k:ball("EmberCore", 0, y, 0, 0.98, "#ff7a1c", "Neon")
	core.lamp = true
	core.light = { range = 14, brightness = 1.1, colour = "#ff8a3c" }
	for i = 0, 8 do
		-- (Spread round it, the fire showing between them.)
		local up = 0.86 - i * 0.215
		local a, r = i * 2.4, 0.43 * math.sqrt(1 - up * up)
		local p = k:box("EmberCrust", math.cos(a) * r, y + up * 0.43 - 0.14, math.sin(a) * r, 0.34, 0.28, 0.3, ROCK[i % 3 + 1], "Basalt")
		p.ry, p.rz = (p.ry or 0) - a, up
	end
	k:ball("EmberGlass", 0, 1.36, 0, 1.78, "#d6ecf5", "Glass").t = 0.7
	k:pole("EmberNeck", 0, 2.16, 0, 0.5, 0.62, "#d6ecf5", "Glass").t = 0.55
	k:pole("EmberLip", 0, 2.6, 0, 0.13, 0.8, "#d6ecf5", "Glass").t = 0.35
	k:pole("EmberCork", 0, 2.45, 0, 0.46, 0.5, "#a9743f", "Wood")
	-- A brass collar round its neck, a tag hung from it.
	k:pole("EmberCord", 0, 2.2, 0, 0.1, 0.7, "#c9973f", "Metal")
	k:box("EmberTag", 0.12, 1.78, -0.62, 0.3, 0.42, 0.05, "#d9ae55", "Metal").rz = 0.14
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
	-- (Its layers clear of every floor finish's top, so none flicker: 0.1 flats, 0.16 rooms.)
	k:box("Rug", 0, 0.02, 0, w, 0.16, d, c, "SmoothPlastic")
	k:box("RugBorder", 0, 0.18, 0, w - 0.6, 0.02, d - 0.6, shade(c, 1.2), "SmoothPlastic")
	k:box("RugInner", 0, 0.2, 0, w - 1.4, 0.02, d - 1.4, c, "SmoothPlastic")
	-- A pattern: a diamond in the middle and stripes at each end; fringes past the ends.
	local dia = k:box("RugDiamond", 0, 0.22, 0, math.min(w, d) * 0.35, 0.02, math.min(w, d) * 0.35, shade(c, 0.75), "SmoothPlastic")
	dia.ry = (dia.ry or 0) + math.pi / 4
	for _, e in { -1, 1 } do
		k:box("Fringe", e * (w / 2 + 0.2), 0.02, 0, 0.4, 0.06, d - 0.4, "#f5f0e6", "SmoothPlastic")
	end
end
DRAW["round-rug"] = function(k, w, d, c)
	k:pole("Rug", 0, 0.02, 0, 0.16, w, c, "SmoothPlastic")
	k:pole("RugRing", 0, 0.18, 0, 0.02, w - 0.8, shade(c, 1.2), "SmoothPlastic")
	k:pole("RugMiddle", 0, 0.2, 0, 0.02, w - 1.8, c, "SmoothPlastic")
	k:pole("RugRing", 0, 0.22, 0, 0.02, w * 0.45, shade(c, 0.75), "SmoothPlastic")
	k:pole("RugMiddle", 0, 0.24, 0, 0.02, w * 0.3, c, "SmoothPlastic")
	k:pole("RugDot", 0, 0.26, 0, 0.02, 0.8, shade(c, 1.35), "SmoothPlastic")
end
DRAW["plant"] = function(k, w, d, c)
	-- A glazed pot with a rim and soil, a fiddle-leaf fig: a stem and leaves turned every way.
	k:pole("Pot", 0, 0, 0, 1.4, 1.2, "#d7ccc8", "SmoothPlastic", true)
	k:pole("PotRim", 0, 1.3, 0, 0.25, 1.35, "#bcaaa4", "SmoothPlastic")
	k:pole("Soil", 0, 1.5, 0, 0.06, 1.1, "#4e342e", "SmoothPlastic")
	k:pole("PlantStem", 0, 1.5, 0, 2.6, 0.14, "#5d4037", "Wood")
	for i = 0, 4 do
		local a = i * 2.4
		local y = 2.4 + i * 0.4
		local leaf = k:box("Leaf", math.cos(a) * 0.45, y, math.sin(a) * 0.45, 0.9, 0.1, 0.6, if i % 2 == 0 then "#4f8a33" else "#5d9c3a", "SmoothPlastic")
		leaf.ry = (leaf.ry or 0) - a
		leaf.rz = 0.35
	end
	k:ball("Leaves", 0, 4.3, 0, 1.2, "#558b2f", "SmoothPlastic")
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
-- The player's own trophies on show (client/HomeView puts each of the owner's event and secret
-- trophies on a TrophySpot, best first): two glass shelves of three on marble risers, a dark
-- velvet back, a lit top and a brass plaque.
DRAW["trophy-case"] = function(k, w, d, c)
	k:box("CaseBase", 0, 0, 0, w, 1.4, d, DARK, "Wood", true)
	-- (Not Glass: Roblox draws nothing see-through behind Glass, so the trophy pictures hid.)
	k:box("CaseGlass", 0, 1.4, 0, w - 0.2, 4.4, d - 0.2, "#cfe6f2", "SmoothPlastic").t = 0.82
	k:box("CaseTop", 0, 5.8, 0, w, 0.3, d, DARK, "Wood")
	k:box("CaseBack", 0, 1.4, d / 2 - 0.18, w - 0.3, 4.4, 0.1, "#1f2a44", "SmoothPlastic")
	k:box("CaseShelf", 0, 3.5, 0, w - 0.3, 0.12, d - 0.4, "#eceff1", "Glass")
	local plaque = k:box("CasePlaque", 0, 0.4, -d / 2 - 0.03, 2.4, 0.55, 0.06, "#c9a227", "Metal")
	plaque.text = "MY TROPHIES"
	plaque.tc = "#3e2723"
	-- (Each shelf: a marble riser and one spot for three trophies, side by side.)
	for row, y in { 1.4, 3.62 } do
		k:box("Riser", 0, y, 0.05, 3.6, 0.2, 0.85, "#263238", "Marble")
		local spot = k:box(`TrophySpot{row}`, 0, y + 0.2, 0.05, 3.6, 1.15, 0.04, WHITE, "SmoothPlastic")
		spot.t = 1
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
-- The ride out of Canary Deep, framed (client/RidePhoto puts the owner's own picture over the painted
-- one, on the RideSpot): walnut with a brass lip, a cream mount, a little plaque.
DRAW["ride-photo"] = function(k, w, d, c)
	local z, y, h = d / 2, 4.3, 3.6
	k:box("PhotoBack", 0, y + 0.04, z - 0.06, w - 0.08, h - 0.08, 0.12, "#3d2a1f", "Wood")
	for _, e in { -1, 1 } do
		k:box("PhotoRail", 0, y + h / 2 + e * (h / 2 - 0.14) - 0.14, z - 0.17, w, 0.28, 0.34, "#5a3a28", "Wood")
		k:box("PhotoStile", e * (w / 2 - 0.14), y + 0.28, z - 0.17, 0.28, h - 0.56, 0.32, "#5a3a28", "Wood")
		k:box("PhotoLip", 0, y + h / 2 + e * (h / 2 - 0.32) - 0.04, z - 0.18, w - 0.56, 0.08, 0.28, "#d9ae55", "Metal")
		k:box("PhotoLip", e * (w / 2 - 0.32), y + 0.36, z - 0.18, 0.08, h - 0.72, 0.26, "#d9ae55", "Metal")
	end
	k:box("PhotoMount", 0, y + 0.36, z - 0.15, w - 0.72, h - 0.72, 0.06, "#fbf1d6", "SmoothPlastic")
	local pw, ph, py = w - 1.1, h - 1.1, y + 0.55
	k:box("PhotoSky", 0, py, z - 0.19, pw, ph, 0.02, "#f7b267", "SmoothPlastic")
	k:box("PhotoCliff", 0, py, z - 0.21, pw, ph * 0.34, 0.02, "#8a6a58", "SmoothPlastic")
	k:box("PhotoCar", 0.1, py + ph * 0.46, z - 0.23, pw * 0.42, ph * 0.18, 0.02, "#d2652a", "SmoothPlastic").rz = 0.16
	local spot = k:box("RideSpot", 0, py, z - 0.26, pw, ph, 0.02, "#ffffff", "SmoothPlastic")
	spot.t = 1
	k:box("PhotoPlaque", 0, y + 0.05, z - 0.36, 1.3, 0.2, 0.05, "#d9ae55", "Metal")
end
-- The first Gold in Gem Rush (shared/GemRush): Birdie's canary in gold on a walnut shield, over two
-- crossed picks, its owner's best score on the plate (client/RidePhoto.score writes it on the ScoreSpot).
DRAW["gold-canary"] = function(k, w, d, c)
	local z, y = d / 2, 4.2
	local GOLD, PALE, DEEP = "#f2bf3a", "#ffe08a", "#c98f1f"
	-- The shield: a board with its corners let down, in a darker edge.
	k:box("PlaqueEdge", 0, y, z - 0.07, 3.3, 3.9, 0.14, "#3d2a1f", "Wood")
	k:box("PlaqueEdge", 0, y + 0.35, z - 0.08, 3.8, 3.2, 0.16, "#3d2a1f", "Wood")
	k:box("PlaqueBoard", 0, y + 0.17, z - 0.17, 3, 3.56, 0.1, "#6d4630", "Wood")
	k:box("PlaqueBoard", 0, y + 0.52, z - 0.18, 3.46, 2.86, 0.12, "#6d4630", "Wood")
	-- A gold ring round a deep blue field.
	local cy = y + 2.35
	local ring = k:rod("PlaqueRing", 0, cy, z - 0.27, 0.1, 2.5, GOLD, "Metal")
	ring.ry += math.pi / 2
	local field = k:rod("PlaqueField", 0, cy, z - 0.31, 0.1, 2.16, "#2b2350", "SmoothPlastic")
	field.ry += math.pi / 2
	-- The picks, crossed behind her.
	for _, a in { -1, 1 } do
		k:box("PickHaft", 0, cy - 1.15, z - 0.4, 0.13, 2.3, 0.1, "#b98756", "Wood").rz = a * 0.72
		local head = k:box("PickHead", -a * 0.7, cy + 0.72, z - 0.43 - (a + 1) * 0.02, 0.86, 0.15, 0.12, PALE, "Metal")
		head.rz = a * 0.72
	end
	-- The bird, side on, singing.
	local function ball(n: string, x: number, yy: number, sw: number, sh: number, sd: number, col: string, out: number): any
		local p = k:box(n, x, cy + yy - sh / 2, z - 0.4 - out, sw, sh, sd, col, "Metal")
		p.s = "Ball"
		return p
	end
	ball("GoldBody", -0.04, -0.14, 1.06, 0.8, 0.5, GOLD, 0.14).rz = 0.42
	ball("GoldHead", 0.4, 0.38, 0.52, 0.52, 0.46, PALE, 0.18)
	ball("GoldWing", -0.2, -0.14, 0.76, 0.42, 0.24, DEEP, 0.36).rz = 0.3
	ball("GoldEye", 0.5, 0.44, 0.1, 0.1, 0.1, "#1a1410", 0.4)
	k:box("GoldTail", -0.72, cy - 0.62, z - 0.52, 0.6, 0.2, 0.14, DEEP, "Metal").rz = 0.62
	for _, a in { -1, 1 } do
		k:box("GoldBill", 0.72, cy + 0.4 + a * 0.045, z - 0.58, 0.24, 0.07, 0.12, "#ff9a2e", "Metal").rz = a * 0.24
	end
	k:rod("GoldPerch", 0, cy - 0.66, z - 0.5, 1.5, 0.12, PALE, "Metal")
	for _, a in { -0.08, 0.14 } do
		k:box("GoldLeg", a, cy - 0.64, z - 0.52, 0.06, 0.2, 0.06, "#ff9a2e", "Metal")
	end
	-- The plate, with the score.
	k:box("PlaquePlate", 0, y + 0.3, z - 0.27, 2.4, 0.66, 0.08, GOLD, "Metal")
	k:box("PlaquePlate", 0, y + 0.36, z - 0.3, 2.24, 0.54, 0.06, "#3a2718", "SmoothPlastic")
	k:box("ScoreSpot", 0, y + 0.36, z - 0.345, 2.2, 0.54, 0.02, "#ffffff", "SmoothPlastic").t = 1
	for _, a in { -1, 1 } do
		ball("PlaqueStud", a * 1.42, -2.02, 0.16, 0.16, 0.12, PALE, -0.12)
	end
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
	k:box("MonitorBar", 0, 3.95, d / 2 - 0.5, 3.4, 0.2, 0.25, "#424242", "Metal")
	k:box("Keyboard", -0.3, 2.75, -0.1, 2, 0.12, 0.7, "#212121")
	k:box("KeyGlow", -0.3, 2.87, -0.1, 1.8, 0.02, 0.5, "#ff4081", "Neon")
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
	-- (Wooden sides and a rim round the water, open on top.)
	k:box("TubShell", 0, 0, 0, w, 0.8, d, "#eceff1", "SmoothPlastic", true)
	for _, e in { -1, 1 } do
		k:box("TubShell", e * (w / 2 - 0.25), 0.8, 0, 0.5, 2.2, d, "#8d6e63", "WoodPlanks", true)
		k:box("TubShell", 0, 0.8, e * (d / 2 - 0.25), w - 1, 2.2, 0.5, "#8d6e63", "WoodPlanks", true)
		k:box("TubRim", e * (w / 2 - 0.3), 3, 0, 0.6, 0.3, d, "#6d4c41", "Wood")
		k:box("TubRim", 0, 3, e * (d / 2 - 0.3), w - 1.2, 0.3, 0.6, "#6d4c41", "Wood")
	end

	k:box("TubWater", 0, 2.4, 0, w - 1.2, 0.7, d - 1.2, "#4dd0e1", "Glass").t = 0.25
	local glow = k:box("TubGlow", 0, 2.15, 0, w - 1.6, 0.1, d - 1.6, "#80deea", "Neon")
	glow.lamp = true
	glow.light = { range = 14, brightness = 1.2, colour = "#80deea" }
	-- Seats round the inside, headrests, jets, bubbles.
	for _, e in { -1, 1 } do
		k:box("TubSeat", e * (w / 2 - 1.3), 0.8, 0, 1.4, 1.5, d - 2.4, "#e0e0e0", "SmoothPlastic")
		k:box("TubSeat", 0, 0.8, e * (d / 2 - 1.3), w - 2.4, 1.5, 1.4, "#e0e0e0", "SmoothPlastic")
		for _, z in { -1.8, 1.8 } do
			k:box("Headrest", e * (w / 2 - 0.65), 2.8, z, 0.5, 0.45, 1.3, "#455a64", "SmoothPlastic")
		end
	end
	for i = 0, 5 do
		k:ball("Bubble", -2.5 + (i % 3) * 2.4, 3.15, -1.5 + math.floor(i / 3) * 3, 0.5, "#e0f7fa", "Glass").t = 0.3
	end
	-- Wooden steps with a hand rail, a rolled cover and a towel.
	k:box("Step", 0, 0, -d / 2 - 0.6, 3, 1.2, 1.2, "#6d4c41", "WoodPlanks", true)
	k:pole("RailPost", 1.7, 0, -d / 2 - 0.9, 4, 0.15, STEEL, "Metal")
	local cover = k:rod("TubCover", 0, 3.75, d / 2 - 0.4, w - 1, 0.9, "#37474f", "SmoothPlastic")
	cover.n = "TubCover"
	k:box("Towel", w / 2 - 1.5, 3.3, -d / 2 + 0.4, 2, 0.2, 0.8, "#ef5350", "SmoothPlastic")
end
DRAW["car-stand"] = function(k, w, d, c)
	-- A turntable plinth, lit round its edge, and on it one of the game's real cars: client/
	-- HomeShowCar puts the car on the hidden ShowCarSpot (the car models live on the clients).
	local r = math.min(w, d) - 0.4
	k:pole("Plinth", 0, 0, 0, 0.5, r, "#eceff1", "Marble", true)
	k:pole("PlinthGlow", 0, 0.5, 0, 0.08, r - 0.3, "#00e5ff", "Neon").lamp = true
	k:pole("Turntable", 0, 0.58, 0, 0.27, r - 1, "#cfd8dc", "Metal", true)
	k:pole("TurntableRing", 0, 0.85, 0, 0.03, r - 1.6, "#90a4ae", "Metal")
	k:box("ShowCarSpot", 0, 0.85, 0, 5, 0.1, LONG_CAR, "#ffffff").t = 1
	-- Brass posts with velvet ropes across the front, a name plaque and two spotlights.
	local front = -d / 2 + 0.6
	for i, x in { -w / 2 + 0.6, -2, 2, w / 2 - 0.6 } do
		k:pole("RopePost", x, 0, front, 3, 0.3, "#c9a227", "Metal")
		k:ball("PostCap", x, 3.1, front, 0.45, "#c9a227", "Metal")
		k:pole("PostFoot", x, 0, front, 0.15, 0.9, "#c9a227", "Metal")
		if i < 4 and i ~= 2 then
			local nx = ({ -2, 2, w / 2 - 0.6 })[if i == 1 then 1 else 3]
			k:rod("VelvetRope", (x + nx) / 2, 2.5, front, math.abs(nx - x), 0.18, "#b71c1c", "SmoothPlastic")
		end
	end
	k:box("Plaque", 0, 0, front + 0.1, 3, 1.4, 0.5, BLACK, "Marble")
	k:box("PlaqueGold", 0, 0.5, front - 0.16, 2.4, 0.5, 0.04, "#d4a72c", "Metal")
	for _, e in { -1, 1 } do
		k:pole("SpotStand", e * (w / 2 - 0.7), 0, d / 2 - 0.7, 6, 0.2, BLACK, "Metal")
		local spot = k:pole("Spot", e * (w / 2 - 0.7), 6, d / 2 - 1, 1.2, 0.9, BLACK, "Metal")
		spot.rx = -0.9
		k:pole("SpotGlow", e * (w / 2 - 0.7), 6.03, d / 2 - 1.5, 0.05, 0.7, "#fff3e0", "Neon").lamp = true
	end
end

-- ---- Added in the furnishing audit (2026-12-15) -------------------------------------------------

DRAW["cinema-seats"] = function(k, w, d, c)
	-- Three leather recliners joined by arms with cup holders, footrests out.
	local n = 3
	local sw = (w - 0.8) / n
	k:box("ReclinerBase", 0, 0, 0.4, w, 0.5, d - 1.6, BLACK, "SmoothPlastic", true)
	for i = 0, n do
		local x = -w / 2 + 0.4 + i * sw
		k:box("ReclinerArm", x, 0.5, 0.4, 0.8, 1.9, d - 1.8, shade(c, 0.7), "SmoothPlastic", true)
		k:pole("CupHolder", x, 2.4, -0.6, 0.12, 0.5, BLACK, "Metal")
		k:pole("Cup", x, 2.45, -0.6, 0.5, 0.35, "#e53935", "SmoothPlastic")
	end
	for i = 1, n do
		local x = -w / 2 + 0.4 + (i - 0.5) * sw
		k:box("ReclinerSeat", x, 0.5, 0.2, sw - 0.9, 1.1, d - 2.4, c, "SmoothPlastic", true)
		local back = k:box("ReclinerBack", x, 1.2, d / 2 - 1.1, sw - 0.9, 3.4, 0.9, c, "SmoothPlastic", true)
		back.rx = -0.18
		k:box("Headrest", x, 4.1, d / 2 - 0.9, sw - 1.3, 0.8, 0.7, shade(c, 1.15), "SmoothPlastic")
		k:box("Footrest", x, 0.6, -d / 2 + 0.9, sw - 1.1, 0.45, 1.7, shade(c, 0.9), "SmoothPlastic")
		k:box("SeatGlow", x, 0.05, -d / 2 + 0.2, sw - 1.2, 0.08, 0.1, "#40c4ff", "Neon").lamp = true
	end
end
DRAW["throne"] = function(k, w, d, c)
	local gold = "#d4a72c"
	k:box("Dais", 0, 0, 0, w, 0.5, d, "#4a148c", "SmoothPlastic", true)
	k:box("DaisEdge", 0, 0.5, -d / 2 + 0.1, w, 0.06, 0.12, gold, "Metal")
	k:box("ThroneSeat", 0, 0.5, -0.2, w - 1.6, 1.6, d - 1.4, gold, "Metal", true)
	k:box("ThroneCushion", 0, 2.1, -0.4, w - 2.2, 0.4, d - 2, c, "SmoothPlastic")
	k:box("ThroneBack", 0, 2.1, d / 2 - 0.9, w - 1.6, 5.6, 0.7, gold, "Metal", true)
	k:box("BackPanel", 0, 2.6, d / 2 - 1.3, w - 2.4, 4.4, 0.12, c, "SmoothPlastic")
	for _, e in { -1, 1 } do
		k:box("ThroneArm", e * (w / 2 - 1), 2.1, -0.2, 0.6, 1.4, d - 1.6, gold, "Metal")
		k:ball("ArmKnob", e * (w / 2 - 1), 3.6, -d / 2 + 0.9, 0.8, gold, "Metal")
		k:pole("Finial", e * (w / 2 - 1.1), 7.7, d / 2 - 0.9, 0.9, 0.5, gold, "Metal")
		k:ball("FinialBall", e * (w / 2 - 1.1), 8.8, d / 2 - 0.9, 0.6, "#e53935", "Glass")
	end
	-- Three crown points along the top.
	for i = -1, 1 do
		local pt = k:box("CrownPoint", i * 0.9, 7.7, d / 2 - 0.9, 0.6, 0.9 + (if i == 0 then 0.5 else 0), 0.6, gold, "Metal")
		pt.rz = math.pi / 4
		k:ball("CrownJewel", i * 0.9, 8.9 + (if i == 0 then 0.3 else 0), d / 2 - 0.9, 0.4, if i == 0 then "#1e88e5" else "#e53935", "Glass")
	end
end
DRAW["dresser"] = function(k, w, d, c)
	k:box("Dresser", 0, 0.4, 0, w, 3.4, d, OAK, "Wood", true)
	k:box("DresserTop", 0, 3.8, 0, w + 0.15, 0.15, d + 0.1, shade(OAK, 0.85), "Wood")
	for row = 0, 2 do
		for col = -1, 1, 2 do
			local x = col * w / 4
			k:box("Drawer", x, 0.6 + row * 1.05, -d / 2 - 0.04, w / 2 - 0.3, 0.9, 0.08, shade(OAK, 1.08), "Wood")
			k:box("Pull", x, 1.0 + row * 1.05, -d / 2 - 0.12, 0.7, 0.1, 0.1, "#c9a227", "Metal")
		end
	end
	legs(k, w, d, 0.4, 0.3, DARK, 0.3)
	-- On top: a mirror, a dish and a little plant.
	k:box("DresserMirror", 0, 4, d / 2 - 0.25, w * 0.6, 2.8, 0.12, "#cfd8dc", "Glass")
	k:box("MirrorFrame", 0, 3.95, d / 2 - 0.18, w * 0.6 + 0.3, 2.95, 0.08, DARK, "Wood")
	k:pole("Dish", -w / 3, 3.95, -0.1, 0.12, 0.8, "#eceff1", "Marble")
	plantBall(k, w / 3, 3.95, 0, 0.4)
end
DRAW["vanity"] = function(k, w, d, c)
	k:box("VanityTop", 0, 2.8, 0, w, 0.2, d, WHITE, "Marble", true)
	for _, e in { -1, 1 } do
		k:box("VanityLeg", e * (w / 2 - 0.2), 0, 0, 0.25, 2.8, d - 0.2, "#c9a227", "Metal")
	end
	k:box("VanityDrawer", 0, 2.2, -0.1, w - 1, 0.6, d - 0.4, "#f8bbd0", "SmoothPlastic")
	-- A round mirror ringed with bulbs.
	k:pole("MirrorStand", 0, 3, d / 2 - 0.3, 1, 0.25, "#c9a227", "Metal")
	local m = k:pole("VanityMirror", 0, 5.4, d / 2 - 0.3, 0.12, 3, "#cfd8dc", "Glass")
	m.rz, m.ry = 0, (m.ry or 0) + math.pi / 2
	m.y = 5.4
	for i = 0, 7 do
		local a = i * math.pi / 4
		k:ball("MirrorBulb", math.cos(a) * 1.65, 5.4 + math.sin(a) * 1.65, d / 2 - 0.4, 0.3, "#fff3e0", "Neon").lamp = i == 0
	end
	k:pole("Perfume", -1.2, 3, -0.2, 0.6, 0.35, "#ce93d8", "Glass")
	k:pole("Perfume", -0.7, 3, -0.3, 0.45, 0.3, "#80deea", "Glass")
	-- The stool: a round padded seat with a gold rim on four slim gold legs.
	k:pole("Stool", 0, 1.35, -d / 2 - 1, 0.45, 1.6, "#f8bbd0", "Fabric", true)
	k:pole("StoolRim", 0, 1.25, -d / 2 - 1, 0.12, 1.68, "#c9a227", "Metal")
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		k:box("StoolLeg", s[1] * 0.48, 0, -d / 2 - 1 + s[2] * 0.48, 0.16, 1.25, 0.16, "#c9a227", "Metal")
	end
end
DRAW["canopy-bed"] = function(k, w, d, c)
	bedBody(k, w - 1, d - 1, c)
	local wood = "#3e2723"
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:pole("CanopyPost", x * (w / 2 - 0.3), 0, z * (d / 2 - 0.3), 10.4, 0.45, wood, "Wood")
			k:ball("PostTop", x * (w / 2 - 0.3), 10.55, z * (d / 2 - 0.3), 0.6, "#c9a227", "Metal")
		end
		k:box("CanopyRail", x * (w / 2 - 0.3), 10, 0, 0.3, 0.3, d - 0.4, wood, "Wood")
	end
	for _, z in { -1, 1 } do
		k:box("CanopyRail", 0, 10, z * (d / 2 - 0.3), w - 0.4, 0.3, 0.3, wood, "Wood")
	end
	k:box("CanopyTop", 0, 10.25, 0, w - 0.6, 0.08, d - 0.6, "#fafafa", "SmoothPlastic")
	-- Drapes tied back at each post.
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:box("Drape", x * (w / 2 - 0.73), 2.5, z * (d / 2 - 0.73), 0.5, 7.6, 0.5, shade(c, 1.5), "SmoothPlastic")
			k:box("DrapeTie", x * (w / 2 - 0.7), 5, z * (d / 2 - 0.7), 0.6, 0.2, 0.6, "#c9a227", "Metal")
		end
	end
end
DRAW["console-table"] = function(k, w, d, c)
	k:box("ConsoleTop", 0, 3.2, 0, w, 0.2, d, "#eceff1", "Marble", true)
	k:box("ConsoleShelf", 0, 0.6, 0, w - 0.4, 0.15, d - 0.3, OAK, "Wood")
	legs(k, w, d, 3.2, 0.2, BLACK, 0.18)
	k:pole("Vase", -w / 3, 3.4, 0, 1.6, 0.6, "#5c6bc0", "SmoothPlastic")
	k:pole("Stem", -w / 3, 5, 0, 0.9, 0.06, "#558b2f")
	k:ball("Bloom", -w / 3, 6, 0, 0.5, "#f48fb1")
	k:box("BookStack", w / 4, 3.4, 0, 1.4, 0.5, 0.9, "#8d6e63", "SmoothPlastic")
	k:box("BookStack", w / 4, 3.9, 0, 1.2, 0.3, 0.8, "#26a69a", "SmoothPlastic")
	k:box("Basket", 0, 0.75, 0, 1.6, 0.9, 1.1, "#bcaaa4", "Wood")
end
DRAW["round-table"] = function(k, w, d, c)
	local top = k:pole("RoundTop", 0, 2.9, 0, 0.3, w - 0.2, OAK, "Wood", true)
	top.n = "RoundTop"
	k:pole("Pedestal", 0, 0.3, 0, 2.6, 0.6, DARK, "Wood")
	k:pole("PedestalFoot", 0, 0, 0, 0.3, 2.2, DARK, "Wood")
	k:pole("Runner", 0, 3.2, 0, 0.04, w * 0.45, "#eceff1", "SmoothPlastic")
	k:pole("Bowl", 0, 3.24, 0, 0.4, 1.2, WHITE, "SmoothPlastic")
	for i, col in { "#e53935", "#fdd835", "#7cb342" } do
		k:ball("Fruit", (i - 2) * 0.3, 3.75, (i % 2) * 0.2, 0.45, col)
	end
end
DRAW["media-wall"] = function(k, w, d, c)
	k:box("MediaPanel", 0, 0, d / 2 - 0.4, w, 9.8, 0.8, "#3e2723", "Wood", true)
	for i = 0, math.floor(w / 1.2) - 1 do
		k:box("Slat", -w / 2 + 0.6 + i * 1.2, 0.2, d / 2 - 0.85, 0.5, 9.4, 0.1, "#5d4037", "Wood")
	end
	k:box("MediaCabinet", 0, 0, -0.2, w - 1, 1.8, d - 0.6, "#263238", "Wood", true)
	k:box("CabinetTop", 0, 1.8, -0.2, w - 0.9, 0.1, d - 0.5, OAK, "Wood")
	k:box("BigTv", 0, 3.4, d / 2 - 1, w * 0.7, w * 0.7 * 0.5, 0.25, "#111111", "SmoothPlastic")
	local scr = k:box("BigTvScreen", 0, 3.6, d / 2 - 1.15, w * 0.7 - 0.4, w * 0.7 * 0.5 - 0.4, 0.04, "#1e3a5f", "Neon")
	scr.lamp = true
	raceOnTv(k, 3.6, d / 2 - 1.15, w * 0.7 - 0.4, w * 0.7 * 0.5 - 0.4)
	k:box("Soundbar", 0, 2.4, d / 2 - 1.2, w * 0.45, 0.45, 0.5, BLACK, "Metal")
	k:box("LedStrip", 0, 0.05, -d / 2 + 0.6, w - 1.2, 0.08, 0.1, "#7c4dff", "Neon").lamp = true
	for _, e in { -1, 1 } do
		k:box("Speaker", e * (w / 2 - 1.3), 1.9, -0.3, 1.2, 3.4, 1.1, BLACK, "Metal")
		k:pole("Cone", e * (w / 2 - 1.3), 3.8, -0.86, 0.06, 0.8, "#424242").rz = 0
	end
	plantBall(k, 0, 1.9, -0.2, 0.35)
end
DRAW["sink-unit"] = function(k, w, d, c)
	k:box("SinkCabinet", 0, 0.3, 0, w, 3, d, "#eceff1", "Wood", true)
	k:box("Kick", 0, 0, 0.1, w - 0.2, 0.3, d - 0.2, BLACK)
	k:box("SinkTop", 0, 3.3, 0, w + 0.1, 0.2, d + 0.1, "#37474f", "Marble", true)
	k:box("Basin", -0.4, 3.32, -0.1, 2.4, 0.2, 1.7, STEEL, "Metal")
	k:pole("Tap", -0.4, 3.5, 0.9, 1.3, 0.18, STEEL, "Metal")
	local spout = k:rod("Spout", -0.4, 4.7, 0.6, 0.7, 0.15, STEEL, "Metal")
	spout.ry = (spout.ry or 0) + math.pi / 2
	k:box("DishRack", w / 2 - 1.1, 3.5, 0, 1.5, 0.6, 1.4, STEEL, "Metal")
	for i = 0, 2 do
		k:pole("Plate", w / 2 - 1.5 + i * 0.4, 3.6, 0, 0.9, 0.06, "#fafafa").rz = 0
	end
	for _, x in { -w / 4, w / 4 } do
		k:box("CabinetDoor", x, 0.5, -d / 2 - 0.04, w / 2 - 0.3, 2.6, 0.08, "#f5f5f5", "Wood")
		k:box("Pull", x + (if x < 0 then w / 4 - 0.5 else -w / 4 + 0.5), 2.4, -d / 2 - 0.12, 0.1, 0.8, 0.1, STEEL, "Metal")
	end
end
DRAW["bar-cart"] = function(k, w, d, c)
	local gold = "#c9a227"
	for _, y in { 0.8, 2.8 } do
		k:box("CartShelf", 0, y, 0, w - 0.2, 0.12, d - 0.2, "#cfd8dc", "Glass")
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:pole("CartPost", x * (w / 2 - 0.15), 0.3, z * (d / 2 - 0.15), 2.9, 0.12, gold, "Metal")
		end
		local wheel = k:rod("CartWheel", x * (w / 2 - 0.15), 0.3, -d / 2 + 0.2, 0.12, 0.6, BLACK)
		wheel.ry = (wheel.ry or 0)
	end
	k:box("CartHandle", 0, 3.4, d / 2 - 0.1, w - 0.2, 0.1, 0.1, gold, "Metal")
	for i, col in { "#2e7d32", "#6d4c41", "#c62828" } do
		k:pole("Bottle", -0.8 + (i - 1) * 0.8, 2.92, 0.2, 1.2, 0.35, col, "Glass")
		k:pole("BottleNeck", -0.8 + (i - 1) * 0.8, 4.1, 0.2, 0.4, 0.14, col, "Glass")
	end
	for i = 0, 1 do
		k:pole("Glass", -0.4 + i * 0.8, 0.92, -0.2, 0.6, 0.3, "#e0f7fa", "Glass")
	end
	k:pole("IceBucket", 0.6, 2.92, -0.3, 0.7, 0.6, STEEL, "Metal")
end
DRAW["breakfast-bar"] = function(k, w, d, c)
	k:box("BarBase", 0, 0, 0.5, w, 3.5, d - 1, "#455a64", "Wood", true)
	k:box("BarTop", 0, 3.5, 0, w + 0.2, 0.25, d, OAK, "Wood", true)
	k:box("FootRail", 0, 0.8, -d / 2 + 0.75, w - 0.4, 0.15, 0.15, STEEL, "Metal")
	for _, x in { -w / 3, 0, w / 3 } do
		k:pole("Stool", x, 0, -d / 2 - 0.6, 3.1, 0.22, STEEL, "Metal")
		k:pole("StoolSeat", x, 3.1, -d / 2 - 0.6, 0.35, 1.3, "#e57373", "SmoothPlastic")
	end
	k:pole("Mug", -w / 4, 3.75, 0, 0.45, 0.4, WHITE)
	k:pole("Plate", w / 5, 3.75, 0.1, 0.06, 0.9, WHITE)
	k:box("Toast", w / 5, 3.8, 0.1, 0.5, 0.12, 0.45, "#d7a86e")
end
DRAW["wine-fridge"] = function(k, w, d, c)
	-- (A cabinet open at the front behind its glass door, so the bottles show.)
	k:box("WineFridge", 0, 0, d / 2 - 0.15, w, 6.6, 0.3, BLACK, "Metal", true)
	for _, e in { -1, 1 } do
		k:box("WineSide", e * (w / 2 - 0.1), 0, 0, 0.2, 6.6, d, BLACK, "Metal", true)
	end
	k:box("WineTop", 0, 6.4, 0, w, 0.2, d, BLACK, "Metal")
	k:box("WineFloor", 0, 0, 0, w, 0.4, d, BLACK, "Metal")
	k:box("WineDoor", 0, 0.4, -d / 2 - 0.02, w - 0.4, 5.8, 0.06, "#37474f", "Glass").t = 0.75
	k:box("WineGlow", 0, 0.6, d / 2 - 0.35, w - 0.8, 5.4, 0.05, "#7e57c2", "Neon").lamp = true
	for row = 0, 5 do
		for col = 0, 1 do
			local b = k:rod("WineBottle", -0.5 + col * 1, 1 + row * 0.85, -0.1, 1.6, 0.4, if (row + col) % 2 == 0 then "#4a148c" else "#1b5e20", "Glass")
			b.ry = (b.ry or 0) + math.pi / 2
		end
	end
	k:box("Handle", w / 2 - 0.4, 2.2, -d / 2 - 0.12, 0.15, 2.4, 0.15, STEEL, "Metal")
end
DRAW["home-bar"] = function(k, w, d, c)
	-- A curved-front bar: a padded front, a marble top, a back shelf of bottles lit from under.
	k:box("BarBody", 0, 0, -0.4, w, 3.6, 2, "#3e2723", "Wood", true)
	for i = 0, math.floor(w / 1.5) - 1 do
		k:box("BarPanel", -w / 2 + 0.75 + i * 1.5, 0.4, -1.42, 1.3, 2.8, 0.06, "#5d4037", "Wood")
	end
	k:box("BarTop", 0, 3.6, -0.5, w + 0.4, 0.25, 2.6, "#eceff1", "Marble", true)
	k:box("BarFootRail", 0, 0.7, -1.7, w - 0.6, 0.15, 0.15, "#c9a227", "Metal")
	k:box("BarGlow", 0, 3.45, -1.8, w, 0.08, 0.08, "#ffb74d", "Neon").lamp = true
	k:box("BackBar", 0, 0, d / 2 - 0.5, w, 3, 1, "#263238", "Wood", true)
	for j, y in { 4.4, 6.2 } do
		k:box("BackShelf", 0, y, d / 2 - 0.45, w - 0.6, 0.15, 0.9, "#cfd8dc", "Glass")
		k:box("ShelfGlow", 0, y - 0.1, d / 2 - 0.45, w - 0.8, 0.06, 0.6, "#ffcc80", "Neon").lamp = j == 1
		for i = 0, 7 do
			local col = ({ "#2e7d32", "#6d4c41", "#c62828", "#f9a825", "#4a148c" })[1 + (i + j) % 5]
			k:pole("Bottle", -w / 2 + 1 + i * (w - 2) / 7, y + 0.15, d / 2 - 0.45, 1.1, 0.35, col, "Glass")
		end
	end
	for i = 0, 3 do
		k:pole("Glass", -1.5 + i, 3.85, -0.6, 0.5, 0.3, "#e0f7fa", "Glass")
	end
	for _, x in { -w / 3, 0, w / 3 } do
		k:pole("BarStool", x, 0, -d / 2 - 0.6, 3.2, 0.25, "#c9a227", "Metal")
		k:pole("BarStoolSeat", x, 3.2, -d / 2 - 0.6, 0.4, 1.5, "#212121", "SmoothPlastic")
	end
end
DRAW["lamp-table"] = function(k, w, d, c)
	k:box("LampTableTop", 0, 2.4, 0, w, 0.2, d, OAK, "Wood", true)
	k:box("LampTableShelf", 0, 0.8, 0, w - 0.3, 0.12, d - 0.3, OAK, "Wood")
	legs(k, w, d, 2.4, 0.15, DARK, 0.18)
	k:pole("LampBody", 0, 2.6, 0, 1.4, 0.7, "#eceff1", "Marble")
	k:pole("LampNeck", 0, 4, 0, 0.5, 0.12, "#c9a227", "Metal")
	local sh = k:pole("TableShade", 0, 4.4, 0, 1.1, 1.4, c, "SmoothPlastic")
	sh.n = "TableShade"
	local glow = k:pole("LampGlow", 0, 4.42, 0, 0.9, 1.15, "#fff3e0", "Neon")
	glow.lamp = true
	glow.light = { range = 12, brightness = 0.9, colour = "#ffd9a0" }
	k:box("Book", 0.45, 0.92, 0, 0.8, 0.2, 0.6, "#c62828", "SmoothPlastic")
end
DRAW["globe-lamp"] = function(k, w, d, c)
	k:pole("GlobeBase", 0, 0, 0, 0.25, 1.4, "#c9a227", "Metal")
	k:pole("GlobeStem", 0, 0.25, 0, 3.6, 0.14, "#c9a227", "Metal")
	for i, y in { 4.2, 5.3 } do
		local g = k:ball("Globe", (i - 1.5) * 0.5, y, 0, 1.1 - i * 0.1, "#fff8e1", "Neon")
		g.lamp = i == 1
		if i == 1 then
			g.light = { range = 13, brightness = 0.9, colour = "#ffe0b2" }
		end
		k:rod("GlobeArm", (i - 1.5) * 0.25, y, 0, 0.5, 0.08, "#c9a227", "Metal")
	end
	k:ball("Globe", 0, 6.2, 0, 0.8, "#fff8e1", "Neon")
end
DRAW["paper-lantern"] = function(k, w, d, c)
	k:pole("LanternBase", 0, 0, 0, 0.2, 1.2, DARK, "Wood")
	k:pole("LanternPole", 0, 0.2, 0, 3.4, 0.12, DARK, "Wood")
	for i = 0, 3 do
		k:pole("LanternRib", 0, 3.6 + i * 0.5, 0, 0.06, 1.9 - math.abs(i - 1.5) * 0.4, shade(c, 0.6), "SmoothPlastic")
	end
	local g = k:ball("Lantern", 0, 4.4, 0, 2, c, "Neon")
	g.lamp = true
	g.light = { range = 13, brightness = 0.8, colour = "#ffcc80" }
	k:pole("LanternCap", 0, 5.4, 0, 0.3, 0.7, DARK, "Wood")
	k:box("Tassel", 0, 2.8, 0, 0.15, 0.6, 0.15, "#c62828", "SmoothPlastic")
end
DRAW["tripod-lamp"] = function(k, w, d, c)
	for i = 0, 2 do
		local a = i * 2 * math.pi / 3
		local leg = k:pole("TripodLeg", math.cos(a) * 0.7, 0, math.sin(a) * 0.7, 5.2, 0.2, "#5d4037", "Wood")
		leg.rx = math.sin(a) * 0.25
		leg.rz = math.pi / 2 - math.cos(a) * 0.25
	end
	k:box("TripodHead", 0, 5, 0, 0.6, 0.6, 0.6, BLACK, "Metal")
	local sh = k:pole("SpotShade", 0, 5.4, -0.3, 1.6, 1.6, BLACK, "Metal")
	sh.rx = 1.1
	local glow = k:pole("SpotGlow", 0, 5.5, -0.9, 0.1, 1.3, "#fff3e0", "Neon")
	glow.rx = 1.1
	glow.lamp = true
	glow.light = { range = 15, brightness = 1, colour = "#ffe0b2" }
end
DRAW["fireplace"] = function(k, w, d, c)
	k:box("Hearth", 0, 0, -0.2, w + 0.6, 0.4, d + 0.8, "#455a64", "Slate", true)
	k:box("FireSurround", 0, 0.4, 0.3, w, 4.6, d - 0.6, "#eceff1", "Marble", true)
	k:box("Mantel", 0, 5, 0.1, w + 0.6, 0.4, d, "#d7ccc8", "Marble")
	k:box("Firebox", 0, 0.5, -0.45, w - 2.4, 2.8, 0.1, "#1a1a1a", "SmoothPlastic")
	for i = 0, 2 do
		local log = k:rod("Log", (i - 1) * 0.7, 0.85 + (if i == 1 then 0.35 else 0), -0.75, 1.8, 0.5, "#4e342e", "Wood")
		log.ry = (log.ry or 0) + 0.3 * (i - 1)
	end
	local flame = k:ball("Flame", 0, 1.6, -0.8, 1.3, "#ff6d00", "Neon")
	flame.lamp = true
	flame.light = { range = 16, brightness = 1.2, colour = "#ffab40" }
	k:ball("Flame", -0.5, 1.4, -0.8, 0.8, "#ffab00", "Neon")
	k:ball("Flame", 0.5, 1.45, -0.8, 0.9, "#ffd180", "Neon")
	k:box("Grate", 0, 0.5, -0.9, w - 2.6, 0.15, 0.15, BLACK, "Metal")
	-- Candles and a frame on the mantel.
	for i = 0, 2 do
		k:pole("Candle", -w / 3 + i * 0.5, 5.4, 0, 0.6 + i * 0.2, 0.3, "#fff8e1", "SmoothPlastic")
	end
	k:box("MantelFrame", w / 4, 5.4, 0.3, 1.6, 1.3, 0.12, DARK, "Wood")
	k:box("MantelPhoto", w / 4, 5.55, 0.22, 1.3, 1, 0.04, "#90caf9", "SmoothPlastic")
end
DRAW["statue"] = function(k, w, d, c)
	local marble = "#f5f5f5"
	k:box("Plinth", 0, 0, 0, w - 0.4, 3, d - 0.4, "#cfd8dc", "Marble", true)
	k:box("PlinthCap", 0, 3, 0, w - 0.1, 0.25, d - 0.1, "#eceff1", "Marble")
	-- A figure: legs, a robe, a torso, an arm raised, a head with a wreath.
	k:box("StatueLeg", -0.3, 3.25, 0, 0.45, 2, 0.5, marble, "Marble")
	k:box("StatueLeg", 0.3, 3.25, 0, 0.45, 2, 0.5, marble, "Marble")
	k:box("Robe", 0, 4.4, 0, 1.4, 1.6, 0.8, marble, "Marble")
	k:box("Torso", 0, 5.9, 0, 1.2, 1.8, 0.7, marble, "Marble")
	k:box("StatueArm", -0.8, 6, 0, 0.35, 1.6, 0.4, marble, "Marble")
	local arm = k:box("StatueArm", 0.8, 6.8, 0, 0.35, 1.8, 0.4, marble, "Marble")
	arm.rz = -0.5
	k:ball("StatueHead", 0, 8.2, 0, 0.9, marble, "Marble")
	k:pole("Wreath", 0, 8.4, 0, 0.15, 1, "#c9a227", "Metal")
end
DRAW["sculpture"] = function(k, w, d, c)
	local gold = "#d4a72c"
	k:pole("SculptBase", 0, 0, 0, 0.6, w - 0.4, BLACK, "Marble", true)
	k:pole("SculptStem", 0, 0.6, 0, 1.2, 0.5, gold, "Metal")
	-- A twisted ribbon of gold rings rising and turning.
	for i = 0, 9 do
		local a = i * 0.65
		local r = 0.9 - math.abs(i - 4.5) * 0.08
		local ring = k:box("SculptRibbon", math.cos(a) * r, 1.8 + i * 0.5, math.sin(a) * r, 1.4, 0.35, 0.35, gold, "Foil")
		ring.ry = (ring.ry or 0) - a
		ring.rz = 0.5
	end
	k:ball("SculptOrb", 0, 7.3, 0, 0.9, "#fff8e1", "Neon").lamp = true
end
DRAW["koi-pond"] = function(k, w, d, c)
	-- (A stone kerb round the water, so the water and the fish show.)
	for _, e in { -1, 1 } do
		k:box("PondRim", e * (w / 2 - 0.3), 0, 0, 0.6, 1.2, d, "#9e9e9e", "Slate", true)
		k:box("PondRim", 0, 0, e * (d / 2 - 0.3), w - 1.2, 1.2, 0.6, "#9e9e9e", "Slate", true)
	end
	k:box("PondWater", 0, 0.3, 0, w - 1.2, 0.75, d - 1.2, "#26a69a", "Glass").t = 0.35
	k:box("PondBed", 0, 0.1, 0, w - 1.3, 0.2, d - 1.3, "#37474f", "Slate")
	for i, col in { "#ff7043", "#fafafa", "#ffb300", "#ff7043" } do
		local f = k:box("Koi", -2 + i * 1.1, 0.6, (i % 2) * 1.4 - 0.7, 1.1, 0.2, 0.4, col, "SmoothPlastic")
		f.ry = (f.ry or 0) + i * 0.9
	end
	for _, p in { { -w / 2 + 1.5, -d / 2 + 1.5 }, { w / 2 - 1.8, d / 2 - 1.6 } } do
		k:pole("LilyPad", p[1], 1.08, p[2], 0.04, 1.3, "#43a047", "SmoothPlastic")
		k:ball("Lily", p[1], 1.2, p[2], 0.4, "#f8bbd0", "SmoothPlastic")
	end
	for i = 0, 5 do
		local a = i * 1.05
		k:ball("PondStone", math.cos(a) * (w / 2 - 0.3), 1.2, math.sin(a) * (d / 2 - 0.3), 0.9, "#757575", "Slate")
	end
	k:box("PondGlow", 0, 0.31, 0, w - 2, 0.05, d - 2, "#80cbc4", "Neon").lamp = true
end
DRAW["trophy-wall"] = function(k, w, d, c)
	local gold = "#d4a72c"
	k:box("TrophyWall", 0, 0, d / 2 - 0.4, w, 10, 0.8, "#1a237e", "SmoothPlastic", true)
	k:box("WallTrim", 0, 9.55, d / 2 - 0.9, w, 0.4, 0.3, gold, "Metal")
	k:box("Banner", 0, 7.4, d / 2 - 0.85, w * 0.5, 1.6, 0.06, "#c62828", "SmoothPlastic")
	k:box("BannerStripe", 0, 7.5, d / 2 - 0.9, w * 0.5 - 0.4, 0.15, 0.04, gold, "Metal")
	for row, y in { 1.8, 4.6 } do
		k:box("TrophyShelf", 0, y, d / 2 - 1.3, w - 0.6, 0.2, 1.4, "#eceff1", "Marble")
		k:box("ShelfGlow", 0, y - 0.1, d / 2 - 1.3, w - 1, 0.06, 1, "#fff3e0", "Neon").lamp = row == 1
		for i = 0, 5 do
			local x = -w / 2 + 1.2 + i * (w - 2.4) / 5
			local h = 1.2 + ((i + row) % 3) * 0.4
			k:pole("CupBase", x, y + 0.2, d / 2 - 1.3, 0.3, 0.7, BLACK, "Marble")
			k:pole("CupStem", x, y + 0.5, d / 2 - 1.3, h * 0.4, 0.2, gold, "Metal")
			k:ball("Cup", x, y + 0.5 + h * 0.4 + 0.4, d / 2 - 1.3, 0.8, if (i + row) % 4 == 0 then "#b0bec5" else gold, "Metal")
		end
	end
	k:box("Plaque", 0, 0.6, d / 2 - 0.85, 3, 0.8, 0.08, gold, "Metal")
end
DRAW["fountain"] = function(k, w, d, c)
	local marble = "#eceff1"
	k:pole("FountainBasin", 0, 0, 0, 1.4, w, marble, "Marble", true)
	k:pole("BasinWater", 0, 1.05, 0, 0.3, w - 0.9, "#4fc3f7", "Glass").t = 0.3
	k:pole("BasinLip", 0, 1.4, 0, 0.15, w + 0.2, "#cfd8dc", "Marble")
	k:pole("FountainColumn", 0, 1.4, 0, 2.6, 1, marble, "Marble")
	k:pole("UpperBowl", 0, 4, 0, 0.6, 3.4, marble, "Marble")
	k:pole("UpperWater", 0, 4.45, 0, 0.18, 2.8, "#4fc3f7", "Glass").t = 0.3
	k:pole("TopColumn", 0, 4.6, 0, 1.4, 0.5, marble, "Marble")
	k:ball("TopFinial", 0, 6.3, 0, 0.8, "#d4a72c", "Metal")
	-- Water falling from the upper bowl, and a spout on top.
	for i = 0, 5 do
		local a = i * math.pi / 3
		k:box("Fall", math.cos(a) * 1.6, 1.4, math.sin(a) * 1.6, 0.25, 2.7, 0.25, "#b3e5fc", "Glass").t = 0.45
	end
	k:pole("Spout", 0, 6.7, 0, 1.2, 0.2, "#b3e5fc", "Glass").t = 0.4
	k:pole("FountainGlow", 0, 0.95, 0, 0.05, w - 1.4, "#81d4fa", "Neon").lamp = true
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
