--!strict
-- The tall towers' roofs (shared/Floors' "roof" floor, ridden to by lift, client/Lifts): a real
-- rooftop, the way the city's roofs look in the big Roblox city games. A parapet round the edge with
-- a coping, a glass guard and a handrail, red warning lamps on its corners; the lift lobby (a hut
-- with a lit canopy and a readable ROOFTOP sign under its eave); a paved walk from the lift to a
-- lookout at the front edge under strings of lights; wooden terrace decks in front of the lift
-- (sofas, dining under umbrellas, a fire pit, planters and benches, an outdoor grill bar) and the
-- building's plant behind it (air-con units, vents and ducts, solar panels, a dish, and one wooden
-- water tower).
--
-- Everything stands on y = 0, the tower's real top (client/Lifts hides the tower's own roof cap and
-- roof clutter while you're up here, so what you see is what you stand on).
--
-- Pieces are in the floor's frame (a across, b in, from the middle; the lift's doors face +b), the
-- Interiors kit's shape.

local Rooftops = {}

Rooftops.HUT_H = 12 -- the lift lobby's walls (its roof slab sits on them)
Rooftops.HUT_D = 9 -- deep (a tower's spire, 8 across, stands inside it)
Rooftops.PARAPET = 3 -- the edge wall's height
Rooftops.GUARD = 6.2 -- the glass guard's top
Rooftops.CELL = 18 -- a set piece's square (each stays within 8 of its middle)
local MOST_SETS = 16 -- set pieces at most
local MOST_TERRACE = 7 -- of them on the terrace
local MOST_VENTS = 24 -- and lighter plant on the cells past those
local BUDGET = 720 -- no more set pieces once the roof has this many pieces (client/Lifts builds them all at once)

local HALF_PI = math.pi / 2

-- ---- Colours ------------------------------------------------------------------------------------

local MEMBRANE = "#9aa1a7"
local PARAPET = "#c9ced3"
local COPING = "#5f6a73"
local STEEL = "#37474f"
local UNIT = "#d7dbde"
local GRILLE = "#4f5b64"
local DECK = "#a7784e"
local PAVER = "#c3c7ca"
local WARM = "#ffd59a"
local LEAF = { "#4f8a3c", "#3f7a33", "#689f38" }
local CUSHION = { "#efe9dd", "#e3e8ea", "#f1e4cf" }
local ACCENT = { "#26a69a", "#ef6f5e", "#3f6fb5", "#f2b134", "#8e5bb5" }

local function pick(kit: any, list: { string }, k: number): string
	return list[1 + math.floor(kit:r(k) * #list)]
end

-- A rod from p to q (both { a, y, b }), across thick.
local function rodBetween(kit: any, n: string, p: { number }, q: { number }, across: number, c: string, m: string?)
	local da, dy, db = q[1] - p[1], q[2] - p[2], q[3] - p[3]
	local flat = math.sqrt(da * da + db * db)
	local len = math.sqrt(flat * flat + dy * dy)
	local r = kit:rod(n, (p[1] + q[1]) / 2, (p[2] + q[2]) / 2, (p[3] + q[3]) / 2, len, across, c, m)
	r.ry = math.atan2(-db, da)
	r.rz = math.atan2(dy, flat)
	return r
end

-- A shrub in a pot: the pot, its soil and a few leafy balls.
local function potPlant(kit: any, a: number, y0: number, b: number, size: number, k: number)
	kit:box("Pot", a, y0, b, size, size * 0.9, size, "#6d5d52", "Concrete", true)
	kit:box("PotRim", a, y0 + size * 0.9, b, size + 0.3, 0.25, size + 0.3, "#5a4b41", "Concrete")
	local top = y0 + size * 0.9 + 0.25
	kit:ball("Shrub", a, top + size * 0.45, b, size * 1.15, pick(kit, LEAF, k))
	kit:ball("Shrub", a + size * 0.3, top + size * 0.3, b - size * 0.2, size * 0.8, pick(kit, LEAF, k + 1))
	kit:ball("Shrub", a - size * 0.3, top + size * 0.35, b + size * 0.25, size * 0.75, pick(kit, LEAF, k + 2))
end

-- ---- The terrace's set pieces (on a deck, top y0) -----------------------------------------------

-- An outdoor sofa along a, its back to -b when s = 1 (it looks out towards +b), cushions and pillows.
local function sofa(kit: any, a: number, y0: number, b: number, len: number, s: number, k: number)
	local cushion = pick(kit, CUSHION, k)
	local frame = "#3e4a52"
	kit:box("SofaBase", a, y0, b, len, 1.2, 3.2, frame, "Wood", true)
	local n = math.max(2, math.floor(len / 2.9))
	local seg = (len - 1.6) / n
	for i = 0, n - 1 do
		local sa = a - len / 2 + 0.8 + (i + 0.5) * seg
		kit:box("SofaCushion", sa, y0 + 1.2, b + s * 0.2, seg - 0.1, 0.6, 2.6, cushion)
		kit:box("BackCushion", sa, y0 + 1.6, b - s * 1.15, seg - 0.1, 1.9, 0.8, cushion)
		kit:spot(sa, b + s * 0.4, 0, s, y0 + 1.8)
	end
	kit:box("SofaBack", a, y0 + 1.2, b - s * 1.45, len, 2.2, 0.3, frame, "Wood")
	for _, e in { -1, 1 } do
		kit:box("SofaArm", a + e * (len / 2 - 0.4), y0 + 1.2, b, 0.8, 1.2, 3.2, frame, "Wood")
	end
	local accent = pick(kit, ACCENT, k + 3)
	for _, e in { -1, 1 } do
		kit:box("Pillow", a + e * (len / 2 - 1.6), y0 + 1.8, b - s * 0.55, 1.4, 1.3, 0.4, accent)
	end
end

local function lounge(kit: any, a: number, y0: number, b: number, k: number)
	-- A rug, the sofa behind a low table, an armchair each side, potted plants in the back corners
	-- and a lantern on the table.
	kit:box("OutdoorRug", a, y0, b + 0.5, 12, 0.06, 8.5, pick(kit, { "#d7ccb6", "#bfc9cf", "#cbb9a6" }, k + 9))
	sofa(kit, a, y0, b - 3.4, 10, 1, k)
	kit:box("CoffeeTable", a, y0 + 1.1, b + 0.6, 4.6, 0.3, 2.6, "#8d6e63", "Wood", true)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		kit:box("TableLeg", a + c[1] * 2, y0, b + 0.6 + c[2] * 1, 0.3, 1.1, 0.3, "#3e4a52", "Metal")
	end
	kit:pole("Lantern", a + 1.2, y0 + 1.4, b + 0.6, 0.9, 0.7, STEEL, "Metal")
	kit:ball("LanternGlow", a + 1.2, y0 + 1.85, b + 0.6, 0.5, WARM, "Neon")
	kit:box("TableBook", a - 1, y0 + 1.4, b + 0.4, 1.2, 0.15, 0.9, pick(kit, ACCENT, k + 4))
	local cushion = pick(kit, CUSHION, k + 5)
	for _, e in { -1, 1 } do
		local ca = a + e * 5.3
		kit:box("ChairBase", ca, y0, b + 0.6, 3, 1.2, 3, "#3e4a52", "Wood", true)
		kit:box("CouchSeat", ca, y0 + 1.2, b + 0.6, 2.6, 0.55, 2.6, cushion)
		kit:box("ChairBack", ca + e * 1.25, y0 + 1.2, b + 0.6, 0.5, 2.4, 3, "#3e4a52", "Wood")
		kit:box("ChairBackCushion", ca + e * 0.85, y0 + 1.75, b + 0.6, 0.6, 1.7, 2.5, cushion)
		kit:spot(ca, b + 0.6, -e, 0, y0 + 1.75)
		potPlant(kit, a + e * 6.6, y0, b - 5.4, 1.8, k + 10 + e)
	end
end

local function dining(kit: any, a: number, y0: number, b: number, k: number)
	-- A round table for four under a big umbrella.
	kit:pole("TableBase", a, y0, b, 0.2, 2.2, STEEL, "Metal")
	kit:pole("TableStem", a, y0, b, 2.8, 0.4, STEEL, "Metal")
	kit:pole("TableTop", a, y0 + 2.8, b, 0.25, 4.6, "#eceff1", "Marble", true)
	for i = 0, 3 do
		local t = i * HALF_PI + math.pi / 4
		local ca, cb = a + math.cos(t) * 3.4, b + math.sin(t) * 3.4
		local ry = -t - HALF_PI
		local seat = kit:box("ChairSeat", ca, y0 + 1.6, cb, 2, 0.25, 2, "#455a64", "Metal", true)
		seat.ry = ry
		kit:box("ChairCushion", ca, y0 + 1.85, cb, 1.8, 0.25, 1.8, pick(kit, CUSHION, k)).ry = ry
		local ba, bb = a + math.cos(t) * 4.4, b + math.sin(t) * 4.4
		kit:box("ChairBack", ba, y0 + 1.85, bb, 2, 2.2, 0.25, "#455a64", "Metal").ry = ry
		for _, e in { -0.8, 0.8 } do
			-- (Legs under the seat's corners, along its width.)
			local la = ca + e * math.cos(-ry)
			local lb = cb - e * math.sin(-ry)
			kit:box("ChairLeg", la, y0, lb, 0.2, 1.6, 0.2, "#263238", "Metal")
		end
		kit:spot(ca, cb, a - ca, b - cb, y0 + 2.1)
	end
	-- Plates and a vase of flowers.
	for i = 0, 3 do
		local t = i * HALF_PI + math.pi / 4
		kit:pole("Plate", a + math.cos(t) * 1.4, y0 + 3.05, b + math.sin(t) * 1.4, 0.08, 1, "#ffffff")
	end
	kit:pole("Vase", a + 0.6, y0 + 3.05, b - 0.3, 0.8, 0.45, "#e0f2f1", "Glass")
	kit:ball("Flowers", a + 0.6, y0 + 4.05, b - 0.3, 0.7, pick(kit, { "#f06292", "#ffd54f", "#ff8a65" }, k + 2))
	-- The umbrella: its pole through the table, a canopy in three tiers and a finial.
	local cloth = pick(kit, ACCENT, k + 1)
	kit:pole("UmbrellaPole", a, y0 + 3.05, b, 6.2, 0.3, "#eceff1", "Metal")
	kit:pole("Umbrella", a, y0 + 8.3, b, 0.35, 9.5, cloth)
	kit:pole("UmbrellaTier", a, y0 + 8.65, b, 0.3, 6.6, cloth)
	kit:pole("UmbrellaTier", a, y0 + 8.95, b, 0.3, 3.6, cloth)
	kit:pole("UmbrellaTrim", a, y0 + 8.1, b, 0.2, 9.7, "#fafafa")
	kit:ball("UmbrellaTop", a, y0 + 9.45, b, 0.6, "#fafafa")
end

local function firePit(kit: any, a: number, y0: number, b: number, k: number)
	-- A stone ring with a glowing bed of embers and low flames, four lounge chairs round it.
	kit:pole("FirePit", a, y0, b, 1.2, 5, "#7b7f83", "Slate", true)
	kit:pole("FirePitRim", a, y0 + 1.2, b, 0.25, 5.4, "#9ea3a7", "Slate")
	kit:pole("Embers", a, y0 + 1.45, b, 0.1, 3.6, "#ff7043", "Neon")
	for _, t in { 0.3, 1.9 } do
		local log = kit:rod("FireLog", a, y0 + 1.75, b, 2.8, 0.5, "#4e342e", "Wood")
		log.ry = t
	end
	kit:ball("Flame", a, y0 + 2.2, b, 1.2, "#ffab40", "Neon")
	kit:ball("Flame", a + 0.4, y0 + 2.0, b - 0.3, 0.8, "#ffd740", "Neon")
	kit:ball("Flame", a - 0.4, y0 + 2.0, b + 0.3, 0.8, "#ff9100", "Neon")
	local cushion = pick(kit, CUSHION, k)
	for i = 0, 3 do
		local t = i * HALF_PI + math.pi / 4
		local ry = -t - HALF_PI
		local ca, cb = a + math.cos(t) * 5.2, b + math.sin(t) * 5.2
		kit:box("LoungeChair", ca, y0, cb, 2.8, 1.2, 2.8, "#8d6e63", "Wood", true).ry = ry
		kit:box("LoungerCushion", ca, y0 + 1.2, cb, 2.5, 0.45, 2.5, cushion).ry = ry
		local ba, bb = a + math.cos(t) * 6.5, b + math.sin(t) * 6.5
		kit:box("LoungeBack", ba, y0 + 1.2, bb, 2.8, 2.6, 0.35, "#8d6e63", "Wood").ry = ry
		kit:spot(ca, cb, a - ca, b - cb, y0 + 1.65)
	end
end

local function garden(kit: any, a: number, y0: number, b: number, k: number)
	-- A raised bed with a little tree in the middle, benches either side, flower boxes at the ends.
	kit:box("RaisedBed", a, y0, b, 5, 2, 5, "#8d6e63", "WoodPlanks", true)
	kit:box("BedSoil", a, y0 + 2, b, 4.4, 0.1, 4.4, "#4e3b2d")
	kit:pole("TreeTrunk", a, y0 + 2.1, b, 4, 0.6, "#5d4037", "Wood")
	kit:ball("TreeTop", a, y0 + 6.8, b, 4.4, pick(kit, LEAF, k))
	kit:ball("TreeTop", a + 1.2, y0 + 6.1, b + 0.6, 3, pick(kit, LEAF, k + 1))
	kit:ball("TreeTop", a - 1.1, y0 + 6.3, b - 0.7, 3.1, pick(kit, LEAF, k + 2))
	for _, e in { -1, 1 } do
		local bb = b + e * 4.4
		for i = 0, 2 do
			kit:box("BenchSlat", a, y0 + 1.5, bb + (i - 1) * 0.5, 6, 0.18, 0.42, "#a1887f", "WoodPlanks", i == 1)
		end
		kit:box("BenchBack", a, y0 + 2.1, bb + e * 0.9, 6, 1.2, 0.2, "#a1887f", "WoodPlanks")
		for _, s in { -2.6, 2.6 } do
			kit:box("BenchLeg", a + s, y0, bb, 0.3, 1.5, 1.4, STEEL, "Metal")
			kit:box("BenchLeg", a + s, y0 + 1.5, bb + e * 0.9, 0.3, 1.8, 0.26, STEEL, "Metal")
		end
		kit:spot(a - 1.5, bb, 0, -e, y0 + 1.7)
		kit:spot(a + 1.5, bb, 0, -e, y0 + 1.7)
		-- Flower boxes at the bed's ends.
		kit:box("FlowerBox", a + e * 6.2, y0, b, 2, 1.4, 5, "#6d4c41", "WoodPlanks", true)
		for i = -1, 1 do
			kit:ball("Bloom", a + e * 6.2, y0 + 1.7, b + i * 1.5, 1.2, pick(kit, { "#f06292", "#ffd54f", "#ba68c8", "#ff8a65" }, k + 5 + i + e))
		end
	end
end

local function grillBar(kit: any, a: number, y0: number, b: number, k: number)
	-- An outdoor kitchen along the cell's back: a stone counter, a grill with its lid up, a sink,
	-- bar stools in front and a pergola over it with warm lights.
	local cb = b - 3.5
	kit:box("BarCounter", a, y0, cb, 12, 3, 2.6, "#8a8f93", "Slate", true)
	kit:box("BarTop", a, y0 + 3, cb, 12.4, 0.3, 3, "#263238", "Granite")
	kit:box("Grill", a - 3.5, y0 + 3.3, cb, 3.4, 0.6, 2.2, "#212121", "Metal")
	kit:box("GrillGrate", a - 3.5, y0 + 3.9, cb, 3, 0.05, 1.8, "#616161", "Metal")
	kit:box("GrillLid", a - 3.5, y0 + 3.9, cb - 1.1, 3.4, 1.6, 0.2, "#212121", "Metal")
	kit:box("GrillHandle", a - 3.5, y0 + 5.2, cb - 1.3, 2, 0.15, 0.15, "#b0bec5", "Metal")
	kit:box("Sink", a + 2.5, y0 + 3.3, cb, 2.2, 0.1, 1.6, "#b0bec5", "Metal")
	kit:pole("Tap", a + 2.5, y0 + 3.3, cb - 0.9, 1.2, 0.2, "#b0bec5", "Metal")
	kit:box("Cutting", a + 0.2, y0 + 3.3, cb + 0.3, 1.6, 0.12, 1.1, "#d7a86e", "Wood")
	kit:box("Bottle", a + 4.6, y0 + 3.3, cb - 0.6, 0.35, 1, 0.35, "#2e7d32", "Glass")
	kit:box("Bottle", a + 5.1, y0 + 3.3, cb - 0.4, 0.35, 1.1, 0.35, "#6a1b9a", "Glass")
	for i = 0, 3 do
		local sa = a - 4.5 + i * 3
		kit:pole("StoolLeg", sa, y0, b - 0.4, 2.2, 0.35, STEEL, "Metal")
		kit:pole("StoolSeat", sa, y0 + 2.2, b - 0.4, 0.4, 1.5, pick(kit, ACCENT, k), nil, true)
		kit:spot(sa, b - 0.4, 0, -1, y0 + 2.6)
	end
	-- The pergola: four posts, two beams, slats across and a string of warm bulbs.
	for _, e in { -1, 1 } do
		for _, f in { -1, 1 } do
			kit:box("PergolaPost", a + e * 6.6, y0, b - 2 + f * 3.6, 0.6, 8.4, 0.6, "#5d4037", "Wood")
		end
		kit:box("PergolaBeam", a + e * 6.6, y0 + 8.4, b - 2, 0.6, 0.6, 8.4, "#5d4037", "Wood")
	end
	for i = 0, 6 do
		kit:box("PergolaSlat", a, y0 + 9, b - 5.4 + i * 1.13, 14, 0.4, 0.3, "#6d4c41", "Wood")
	end
	for i = 0, 5 do
		kit:ball("Bulb", a - 5.5 + i * 2.2, y0 + 8.6, b - 2, 0.45, WARM, "Neon")
	end
	kit:box("BulbWire", a, y0 + 8.83, b - 2, 12.6, 0.06, 0.06, "#212121")
end

-- ---- The plant (on the roof itself) ------------------------------------------------------------

local function hvac(kit: any, a: number, b: number, k: number)
	-- Two big air-con units on a pad, fans up top, louvres on the side, pipes off to the core.
	kit:box("HvacPad", a, 0, b, 15, 0.4, 12, "#aab0b5", "Concrete", true)
	for _, e in { -1, 1 } do
		local ub = b + e * 3
		kit:box("HvacRail", a, 0.4, ub - 2, 10, 0.35, 0.4, STEEL, "Metal")
		kit:box("HvacRail", a, 0.4, ub + 2, 10, 0.35, 0.4, STEEL, "Metal")
		kit:box("Hvac", a, 0.75, ub, 10, 4, 5, UNIT, "Metal", true)
		kit:box("HvacLid", a, 4.75, ub, 10.3, 0.3, 5.3, "#b9bfc3", "Metal")
		for _, f in { -1, 1 } do
			kit:box("HvacCorner", a + f * 4.95, 0.75, ub + e * 2.45, 0.3, 4, 0.3, "#b0b6ba", "Metal")
		end
		for i = 0, 1 do
			local fa = a - 2.4 + i * 4.8
			kit:pole("FanShroud", fa, 5.05, ub, 0.6, 3.6, "#3a454d", "Metal")
			kit:pole("FanGrille", fa, 5.65, ub, 0.08, 3.3, "#7a8590", "DiamondPlate")
			kit:pole("FanHub", fa, 5.73, ub, 0.15, 0.8, "#263238", "Metal")
			for _, t in { 0.4, 0.4 + HALF_PI } do
				kit:box("FanBlade", fa, 5.65, ub, 2.9, 0.06, 0.5, "#263238", "Metal").ry = t + kit:r(k + i)
			end
		end
		-- Louvres on its outer side.
		for i = 0, 4 do
			kit:box("Louvre", a, 1.4 + i * 0.6, ub + e * 2.56, 8.6, 0.16, 0.12, GRILLE, "Metal")
		end
		-- Its switch box and the pipes in at one end.
		kit:box("Disconnect", a + 5.25, 1.6, ub, 0.5, 1.4, 1, "#90a4ae", "Metal")
		kit:box("Conduit", a + 5.15, 0.4, ub, 0.2, 1.2, 0.2, STEEL, "Metal")
	end
	for _, d in { -0.8, 0.8 } do
		kit:rod("Pipe", a - 6.2, 1.2, b + d, 2.4, 0.4, if d < 0 then "#cfd8dc" else "#263238", "Metal")
	end
	kit:box("PipeStand", a - 6.6, 0.4, b, 0.4, 0.6, 2.4, STEEL, "Metal")
end

local function vents(kit: any, a: number, b: number, k: number)
	-- A roof hatch, an exhaust stack with its rain cap, mushroom and gooseneck vents, and a duct
	-- run on its stands.
	kit:box("RoofHatch", a - 4.5, 0, b - 4, 4, 1.4, 4, "#b0b6ba", "Metal", true)
	kit:box("HatchLid", a - 4.5, 1.4, b - 4, 4.4, 0.25, 4.4, "#8d969c", "DiamondPlate")
	kit:box("HatchHandle", a - 4.5, 1.65, b - 2.1, 1.6, 0.15, 0.15, "#ffca28", "Metal")
	kit:pole("Stack", a + 4.5, 0, b - 4.5, 6.5, 1.6, "#8d969c", "Metal", true)
	for _, y in { 2, 4.4 } do
		kit:pole("StackBand", a + 4.5, y, b - 4.5, 0.25, 1.8, STEEL, "Metal")
	end
	for _, c in { { -0.5, 0 }, { 0.5, 0 } } do
		kit:box("CapPost", a + 4.5 + c[1], 6.5, b - 4.5, 0.12, 0.7, 0.12, STEEL, "Metal")
	end
	kit:pole("RainCap", a + 4.5, 7.2, b - 4.5, 0.2, 2.8, "#78838c", "Metal")
	for i, at in { { -5, 3.5 }, { -2, 5.5 } } do
		kit:pole("MushroomVent", a + at[1], 0, b + at[2], 2, 1.2, "#aab0b5", "Metal")
		kit:pole("VentCap", a + at[1], 2, b + at[2], 0.5, 2.2, "#8d969c", "Metal")
		kit:pole("VentCapTop", a + at[1], 2.5, b + at[2], 0.25, 1.4, "#8d969c", "Metal")
	end
	-- A gooseneck: up, over and down.
	kit:pole("Gooseneck", a + 5, 0, b + 4.5, 3, 0.9, "#aab0b5", "Metal")
	kit:ball("GooseElbow", a + 5, 3, b + 4.5, 0.95, "#aab0b5", "Metal")
	kit:rod("GooseArm", a + 5.8, 3, b + 4.5, 1.6, 0.9, "#aab0b5", "Metal")
	kit:pole("GooseMouth", a + 6.6, 1.9, b + 4.5, 1.1, 1.1, "#8d969c", "Metal")
	-- The duct: across the cell on two stands, down into a riser at its end.
	kit:box("Duct", a, 1.2, b + 0.2, 11, 1.8, 2.2, "#c5cbcf", "Metal")
	for i = -1, 1, 2 do
		kit:box("DuctStand", a + i * 3.5, 0, b + 0.2, 0.6, 1.2, 2.6, STEEL, "Metal")
		kit:box("DuctSeam", a + i * 1.8, 1.15, b + 0.2, 0.2, 1.9, 2.3, "#9ea5aa", "Metal")
	end
	kit:box("DuctRiser", a - 6.6, 0, b + 0.2, 2.2, 3.2, 2.6, "#c5cbcf", "Metal", true)
end

local function solar(kit: any, a: number, b: number, k: number)
	-- Three rows of solar panels tilted to the sky on their frames.
	local tilt = 0.38
	local nx, ny = -math.sin(tilt), math.cos(tilt)
	local xx, xy = math.cos(tilt), math.sin(tilt)
	for i = 0, 2 do
		local pa = a - 5.6 + i * 5.6
		local cy = 1.6
		local p = kit:box("SolarPanel", pa, cy - 0.08, b, 4.6, 0.16, 13, "#1d3557", "Glass")
		p.rz = tilt
		local fr = kit:box("PanelFrame", pa - nx * 0.1, cy - ny * 0.1 - 0.06, b, 4.8, 0.12, 13.2, "#cfd8dc", "Metal")
		fr.rz = tilt
		-- Cell lines: two along it, four across.
		for _, off in { -0.8, 0.8 } do
			local l = kit:box("PanelLine", pa + xx * off + nx * 0.09, cy + xy * off + ny * 0.09 - 0.02, b, 0.08, 0.04, 12.8, "#9fb3c8", "Metal")
			l.rz = tilt
		end
		for j = 1, 4 do
			local l = kit:box("PanelLine", pa + nx * 0.09, cy + ny * 0.09 - 0.02, b - 6.5 + j * 2.6, 4.4, 0.04, 0.08, "#9fb3c8", "Metal")
			l.rz = tilt
		end
		-- Legs: short on the low side, tall on the high side, at both ends.
		for _, e in { -5.6, 5.6 } do
			kit:box("PanelLeg", pa - xx * 1.9, 0, b + e, 0.3, cy - xy * 1.9 - 0.1, 0.3, STEEL, "Metal")
			kit:box("PanelLeg", pa + xx * 1.9, 0, b + e, 0.3, cy + xy * 1.9 - 0.1, 0.3, STEEL, "Metal")
		end
		kit:box("PanelFoot", pa, 0, b, 4.4, 0.3, 13.4, "#aab0b5", "Concrete", true)
	end
	-- Their inverter box.
	kit:box("Inverter", a + 7.6, 0, b - 5, 0.8, 2.4, 1.8, "#eceff1", "Metal")
	kit:box("InverterLight", a + 7.2, 1.8, b - 5.4, 0.05, 0.2, 0.2, "#66bb6a", "Neon")
end

local function dish(kit: any, a: number, b: number, k: number)
	-- A satellite dish on its ballast frame and a radio mast with a red lamp on top.
	kit:box("Ballast", a - 3, 0, b, 4, 0.8, 4, "#9e9e9e", "Concrete", true)
	kit:pole("DishMast", a - 3, 0.8, b, 2.6, 0.5, STEEL, "Metal")
	local d = kit:rod("Dish", a - 2.7, 4.2, b, 0.35, 4.4, "#eceff1", "Metal")
	d.rz = 0.75
	local back = kit:rod("DishBack", a - 2.95, 3.95, b, 0.5, 1.6, "#b0bec5", "Metal")
	back.rz = 0.75
	rodBetween(kit, "FeedArm", { a - 2.6, 4.3, b }, { a - 1.2, 5.6, b }, 0.15, STEEL, "Metal")
	kit:box("Feed", a - 1.2, 5.4, b, 0.5, 0.5, 0.5, "#424242", "Metal")
	-- The mast: a lattice of three legs read as one slim pole with rungs, guy wires to the roof.
	kit:box("MastBase", a + 3.5, 0, b + 2, 2, 0.6, 2, "#9e9e9e", "Concrete", true)
	kit:pole("RadioMast", a + 3.5, 0.6, b + 2, 11, 0.5, "#eceff1", "Metal")
	for i = 1, 4 do
		kit:box("MastRung", a + 3.5, 0.6 + i * 2.2, b + 2, 1.4, 0.15, 0.15, "#cfd8dc", "Metal")
		kit:box("Antenna", a + 3.5 + (if i % 2 == 0 then 0.7 else -0.7), 0.6 + i * 2.2, b + 2, 0.15, 1.6, 0.15, "#cfd8dc", "Metal")
	end
	kit:pole("MastLampFoot", a + 3.5, 11.6, b + 2, 0.4, 0.6, "#212121", "Metal")
	kit:ball("MastLamp", a + 3.5, 12.3, b + 2, 0.8, "#ff3b30", "Neon")
	for _, g in { { 3, 0 }, { -2, 3 }, { -2, -3 } } do
		rodBetween(kit, "GuyWire", { a + 3.5, 8.5, b + 2 }, { a + 3.5 + g[1], 0.1, b + 2 + g[2] }, 0.06, "#455a64", "Metal")
		kit:box("GuyAnchor", a + 3.5 + g[1], 0, b + 2 + g[2], 0.5, 0.25, 0.5, STEEL, "Metal")
	end
end

local function waterTower(kit: any, a: number, b: number, k: number)
	-- The city's classic wooden water tank on steel legs, braced, hooped, a cone roof and a ladder.
	local leg = 3.9
	local deckY = 7
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		kit:box("TowerFooting", a + c[1] * leg, 0, b + c[2] * leg, 1.3, 0.5, 1.3, "#9e9e9e", "Concrete", true)
		kit:pole("TowerLeg", a + c[1] * leg, 0.5, b + c[2] * leg, deckY - 0.5, 0.7, "#455a64", "Metal", true)
	end
	-- Cross braces on all four sides.
	for _, side in { -1, 1 } do
		for _, s in { -1, 1 } do
			rodBetween(kit, "TowerBrace", { a - leg, 0.7 + (if s < 0 then 0 else 5.6), b + side * leg }, { a + leg, 0.7 + (if s < 0 then 5.6 else 0), b + side * leg }, 0.22, STEEL, "Metal")
			rodBetween(kit, "TowerBrace", { a + side * leg, 0.7 + (if s < 0 then 0 else 5.6), b - leg }, { a + side * leg, 0.7 + (if s < 0 then 5.6 else 0), b + leg }, 0.22, STEEL, "Metal")
		end
	end
	kit:box("TowerDeck", a, deckY, b, 10.4, 0.4, 10.4, "#546e7a", "DiamondPlate")
	local tankY = deckY + 0.4
	local tankH = 9
	kit:pole("WaterTank", a, tankY, b, tankH, 9, "#8a5a3b", "WoodPlanks", true)
	for _, y in { 1.2, 4.4, 7.6 } do
		kit:pole("TankHoop", a, tankY + y, b, 0.3, 9.3, "#263238", "Metal")
	end
	local roofY = tankY + tankH
	kit:pole("TankRoof", a, roofY, b, 0.4, 9.8, "#4e3b31", "WoodPlanks")
	kit:pole("TankRoof", a, roofY + 0.4, b, 0.7, 7.6, "#4e3b31", "WoodPlanks")
	kit:pole("TankRoof", a, roofY + 1.1, b, 0.7, 5.2, "#4e3b31", "WoodPlanks")
	kit:pole("TankRoof", a, roofY + 1.8, b, 0.7, 2.8, "#4e3b31", "WoodPlanks")
	kit:ball("TankFinial", a, roofY + 2.8, b, 0.8, "#263238", "Metal")
	-- The ladder up the +a side, from the roof to the deck and on up the tank.
	local la = a + 5
	for _, e in { -0.55, 0.55 } do
		kit:box("LadderRail", la, 0, b + e, 0.15, roofY, 0.15, "#cfd8dc", "Metal")
	end
	local rungs = math.floor(roofY / 1.4)
	for i = 1, rungs do
		kit:box("LadderRung", la, i * 1.4 - 0.08, b, 0.15, 0.15, 1.1, "#cfd8dc", "Metal")
	end
	kit:box("LadderStay", a + 4.75, tankY + 4.4, b, 0.4, 0.2, 0.2, "#cfd8dc", "Metal")
end

-- Lighter plant for a big roof's far cells: few pieces each, but big enough to fill the space.
local function plantRoom(kit: any, a: number, b: number, k: number)
	-- A plant room: a low block with a louvred band, a steel door and a roof slab.
	kit:box("PlantRoom", a, 0, b, 15, 7, 11, "#cfd4d8", "Concrete", true)
	kit:box("PlantRoomRoof", a, 7, b, 15.6, 0.4, 11.6, "#6f7a82", "Metal")
	kit:box("PlantLouvres", a, 3.4, b + 5.52, 11, 2.6, 0.1, GRILLE, "DiamondPlate")
	kit:box("PlantDoor", a - 5.2, 0, b - 5.52, 2.6, 5.4, 0.1, "#546e7a", "Metal")
	local sign = kit:box("PlantSign", a - 5.2, 5.7, b - 5.55, 2.6, 0.6, 0.06, "#ffca28")
	sign.text, sign.tc, sign.ts = "PLANT ROOM", "#263238", "none"
end
local function coolingTower(kit: any, a: number, b: number, k: number)
	-- A cooling tower: a big louvred box with two fan stacks on top.
	kit:box("CoolingTower", a, 0, b, 14, 6, 9, "#b9c3c9", "Metal", true)
	for _, e in { -1, 1 } do
		kit:box("CoolingLouvres", a, 0.6, b + e * 4.55, 13, 4, 0.1, GRILLE, "DiamondPlate")
		kit:pole("CoolingStack", a + e * 3.4, 6, b, 1.6, 5.4, "#8d969c", "Metal")
		kit:pole("CoolingFan", a + e * 3.4, 7.6, b, 0.1, 4.8, "#263238", "DiamondPlate")
	end
end
local function skylights(kit: any, a: number, b: number, k: number)
	-- Two skylights: a curb and a glass hip over it.
	for _, e in { -1, 1 } do
		kit:box("SkylightCurb", a + e * 4, 0, b, 6, 1.2, 10, "#aab0b5", "Concrete", true)
		kit:box("Skylight", a + e * 4, 1.2, b, 5.6, 0.9, 9.6, "#a7d3ea", "Glass").t = 0.35
		kit:box("SkylightRidge", a + e * 4, 2.1, b, 0.3, 0.3, 9.6, "#78909c", "Metal")
	end
end
local function pipeRack(kit: any, a: number, b: number, k: number)
	-- Three pipes across the cell on two stands, and a mushroom vent.
	for _, e in { -5.5, 5.5 } do
		kit:box("RackStand", a + e, 0, b, 0.5, 2.4, 4, STEEL, "Metal")
	end
	for i, c in { "#cfd8dc", "#ffca28", "#455a64" } do
		kit:rod("Pipe", a, 2.75, b - 2.2 + i * 1.1, 16, 0.7, c, "Metal")
	end
	kit:pole("MushroomVent", a + 2, 0, b + 5, 2, 1.2, "#aab0b5", "Metal")
	kit:pole("VentCap", a + 2, 2, b + 5, 0.5, 2.2, "#8d969c", "Metal")
end
local FAR = { plantRoom, pipeRack, coolingTower, skylights }

local TERRACE = { lounge, dining, firePit, garden, dining, lounge, grillBar }
local PLANT = { hvac, vents, solar, hvac, dish, vents }

-- ---- The lift lobby ----------------------------------------------------------------------------

-- The hut over the lift: walls, pilasters, a fascia and an eave, its doors and call panel, a lit
-- canopy, the ROOFTOP sign between the doors' tops and the eave (clear of it), wall lamps, and a
-- little plant on its roof. Returns its width.
local function hut(kit: any, W: number): number
	local H, D = Rooftops.HUT_H, Rooftops.HUT_D
	local two = W >= 70
	local w = if two then 16 else 10
	local front = D / 2
	kit:box("Core", 0, 0, 0, w, H, D, "#e4e7ea", nil, true)
	kit:box("HutPlinth", 0, 0, 0, w + 0.5, 0.7, D + 0.5, "#78838c", "Concrete")
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		kit:box("HutPilaster", c[1] * (w / 2 - 0.2), 0.7, c[2] * (D / 2 - 0.2), 0.9, H - 1.7, 0.9, "#a7b1b9")
	end
	kit:box("HutFascia", 0, H - 1, 0, w + 0.8, 1, D + 0.8, "#2f3b44")
	kit:box("CoreRoof", 0, H, 0, w + 1.6, 0.5, D + 1.6, "#455a64", "Metal")
	-- The doors (one lift in a narrow tower, two in a wide one) and the call panel.
	local doors: { number } = if two then { -4, 4 } else { -1.2 }
	for _, la in doors do
		kit:box("LiftFrame", la, 0, front + 0.1, 4.8, 8.6, 0.3, "#b0bec5", "Metal")
		kit:box("LiftDoor", la - 1.05, 0.1, front + 0.25, 2, 7.8, 0.12, "#cfd8dc", "Metal")
		kit:box("LiftDoor", la + 1.05, 0.1, front + 0.25, 2, 7.8, 0.12, "#cfd8dc", "Metal")
		kit:box("DoorLight", la, 8.0, front + 0.28, 1.2, 0.3, 0.08, "#fff59d", "Neon")
	end
	local ca = if two then 0 else 2.6
	kit:box("LiftCall", ca, 3.4, front + 0.15, 1, 1.8, 0.2, "#90a4ae", "Metal")
	kit:ball("CallButton", ca, 4.6, front + 0.3, 0.35, "#fff176", "Neon")
	kit:ball("CallButton", ca, 4, front + 0.3, 0.35, "#fff176", "Neon")
	-- The sign: a dark panel with a glowing edge, from just over the doors to just under the fascia.
	local sign = kit:box("FloorSign", 0, 8.95, front + 0.2, w - 1.4, 1.9, 0.3, "#1c2a35")
	sign.text = "ROOFTOP"
	sign.centre = true
	sign.ry = math.pi
	kit:box("SignEdge", 0, 8.85, front + 0.3, w - 1.4, 0.1, 0.12, "#4dd0e1", "Neon")
	-- The canopy over the doors: a steel plate on two tie rods, a light strip under its edge.
	kit:box("Canopy", 0, 8.62, front + 1.6, w - 0.6, 0.22, 3, "#37474f", "Metal")
	kit:box("CanopyLight", 0, 8.55, front + 2.95, w - 1, 0.08, 0.2, WARM, "Neon").light = { range = 14, brightness = 1.2, colour = "#ffe2b0" }
	for _, e in { -1, 1 } do
		-- (Held up from under by two brackets, out to the sides: nothing crosses the sign.)
		kit:box("CanopyBracket", e * (w / 2 - 0.6), 7.9, front + 1.1, 0.3, 0.72, 2.2, STEEL, "Metal")
		-- Wall lamps either side of the doors.
		local la = e * (w / 2 - 0.85)
		kit:box("WallLamp", la, 6.2, front + 0.2, 0.6, 1.1, 0.4, "#263238", "Metal")
		kit:box("WallLampLens", la, 6.35, front + 0.42, 0.4, 0.8, 0.06, WARM, "Neon")
	end
	-- On its roof: a small air-con box and two vent pipes, clear of the middle (a tower's mast or
	-- spire comes up through there).
	kit:box("HutAC", -(w / 2 - 1.8), H + 0.5, -(D / 2 - 1.8), 2.4, 1.5, 2.4, "#cfd8dc", "Metal")
	kit:pole("HutVent", w / 2 - 1.4, H + 0.5, -(D / 2 - 1.4), 1.6, 0.6, "#90a4ae", "Metal")
	kit:pole("HutVent", w / 2 - 1.4, H + 0.5, D / 2 - 1.4, 1.2, 0.6, "#90a4ae", "Metal")
	-- Plants either side of the doors.
	for _, e in { -1, 1 } do
		potPlant(kit, e * (w / 2 + 1.6), 0, front + 1.4, 1.6, 30 + e)
	end
	return w
end

-- ---- The edge ----------------------------------------------------------------------------------

local function edge(kit: any, W: number, D: number)
	local P, T = Rooftops.PARAPET, 1
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local along = side[2] ~= 0
		local len = if along then W else D
		local inner = len - 2 * T -- (the corners' piers fill the ends)
		local ga, gb = side[1] * (W / 2 - T / 2), side[2] * (D / 2 - T / 2)
		local function piece(n: string, y0: number, h: number, thick: number, l: number, c: string, m: string?, solid: boolean?): any
			return kit:box(n, ga, y0, gb, if along then l else thick, h, if along then thick else l, c, m, solid)
		end
		piece("Parapet", 0, P, T, inner, PARAPET, "Concrete", true)
		piece("Coping", P, 0.35, T + 0.4, inner, COPING)
		piece("GuardGlass", P + 0.35, Rooftops.GUARD - P - 0.35, 0.2, inner, "#cfe6f2", "Glass", true).t = 0.65
		local rail = kit:rod("Handrail", ga, Rooftops.GUARD + 0.1, gb, inner, 0.35, "#b0bec5", "Metal")
		if not along then
			rail.ry = HALF_PI
		end
		-- (An unseen wall over the guard, so nobody jumps off the tower.)
		piece("RoofGuard", Rooftops.GUARD + 0.3, 4, 0.2, inner, "#ffffff", nil, true).t = 1
		local n = math.max(1, math.floor(inner / (if inner > 150 then 16 else 12)))
		for i = 1, n - 1 do
			local o = -inner / 2 + i * inner / n
			local pa, pb = if along then o else ga, if along then gb else o
			kit:box("RailPost", pa, P + 0.35, pb, 0.35, Rooftops.GUARD - P - 0.25, 0.35, "#90a4ae", "Metal")
		end
		-- Warm marker lights low on its inner face, and a drain at its foot.
		local nl = math.max(1, math.floor(inner / (if inner > 150 then 26 else 16)))
		for i = 0, nl - 1 do
			local o = -inner / 2 + (i + 0.5) * inner / nl
			local ia = if along then o else ga - side[1] * (T / 2 + 0.05)
			local ib = if along then gb - side[2] * (T / 2 + 0.05) else o
			kit:box("MarkerLight", ia, 0.9, ib, if along then 1 else 0.1, 0.25, if along then 0.1 else 1, WARM, "Neon")
		end
	end
	-- The corners: a pier each, a red warning lamp on top.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local ca, cb = c[1] * (W / 2 - T / 2 - 0.1), c[2] * (D / 2 - T / 2 - 0.1)
		-- (A little wider than the coping, so their outer faces aren't flush.)
		kit:box("ParapetPier", ca, 0, cb, T + 0.7, P + 0.8, T + 0.7, PARAPET, "Concrete", true)
		kit:box("PierCap", ca, P + 0.8, cb, T + 0.9, 0.3, T + 0.9, COPING)
		kit:box("LampFoot", ca, P + 1.1, cb, 0.6, 0.5, 0.6, "#212121", "Metal")
		kit:ball("AviationLamp", ca, P + 1.95, cb, 0.8, "#ff3b30", "Neon")
		kit:pole("RoofDrain", c[1] * (W / 2 - 2.4), 0, c[2] * (D / 2 - 2.4), 0.08, 1.2, "#3a3f44", "Metal")
	end
end

-- ---- The walk from the lift --------------------------------------------------------------------

-- A paved walk from the lift's doors to the front edge, bollard lights either side, two strings of
-- lights over it from the hut's fascia to posts at the edge, and a lookout at its end (a telescope
-- you can look through, client/Lifts, and coin binoculars).
local function walk(kit: any, W: number, D: number, w: number)
	local from, to = Rooftops.HUT_D / 2 + 0.4, D / 2 - 1
	local len = to - from
	kit:box("Walkway", 0, 0, (from + to) / 2, 6, 0.12, len, PAVER, "Concrete")
	local n = math.floor(len / 3)
	for i = 1, n - 1 do
		kit:box("PaverJoint", 0, 0.12, from + i * len / n, 6, 0.02, 0.1, "#9aa0a5")
	end
	for _, e in { -1, 1 } do
		kit:box("WalkEdge", e * 3.1, 0, (from + to) / 2, 0.2, 0.2, len, "#7d858c", "Concrete")
	end
	local nb = math.max(1, math.floor(len / 10))
	for i = 0, nb - 1 do
		local bb = from + 3 + i * (len - 4) / nb
		for _, e in { -1, 1 } do
			kit:pole("Bollard", e * 3.8, 0, bb, 1.5, 0.5, "#37474f", "Metal")
			kit:pole("BollardGlow", e * 3.8, 1.5, bb, 0.25, 0.42, WARM, "Neon")
			kit:pole("BollardCap", e * 3.8, 1.75, bb, 0.12, 0.6, "#263238", "Metal")
		end
	end
	-- The lights' posts at the front edge (against the parapet) and the strings from the fascia.
	-- (On tall posts by the canopy and at the edge, either side of the walk and wide of the sign, and
	-- higher than its top: no wire ever crosses it from where you stand.)
	local pa = w / 2 + 0.8
	local nearB, farB = Rooftops.HUT_D / 2 + 2.8, D / 2 - 1.3
	if farB - nearB >= 8 then
		for _, e in { -1, 1 } do
			for _, pb in { nearB, farB } do
				kit:box("LightPost", e * pa, 0, pb, 0.5, 13.4, 0.5, "#37474f", "Metal")
				kit:ball("PostTop", e * pa, 13.5, pb, 0.6, "#37474f", "Metal")
				-- (The string's glow on the walk below, after dark.)
				kit:box("PostLamp", e * pa, 12.9, pb, 0.56, 0.2, 0.56, WARM, "Neon").light = { range = 18, brightness = 0.9, colour = "#ffd9a0" }
			end
			local p0 = { e * pa, 13.1, nearB + 0.3 }
			local p1 = { e * pa, 13.1, farB - 0.3 }
			local bulbs = math.clamp(math.floor((p1[3] - p0[3]) / 3), 3, 14)
			local sag = math.min(1, 0.05 * (p1[3] - p0[3]))
			local last: { number }? = nil
			for i = 0, bulbs do
				local t = i / bulbs
				local pt = { p0[1], p0[2] - sag * 4 * t * (1 - t), p0[3] + (p1[3] - p0[3]) * t }
				if last then
					rodBetween(kit, "LightString", last, pt, 0.07, "#212121")
				end
				if i > 0 and i < bulbs then
					kit:ball("StringBulb", pt[1], pt[2] - 0.3, pt[3], 0.45, WARM, "Neon")
				end
				last = pt
			end
		end
	end
	-- The lookout (on a roof deep enough for it to stand clear of the lift).
	local lb = D / 2 - 4
	if lb >= 15 then
		kit:pole("TelescopeLeg", 0, 0.12, lb, 3.9, 0.4, "#424242", "Metal")
		local scope = kit:rod("Telescope", 0, 4.6, lb, 4, 0.8, "#eceff1", "Metal")
		scope.rz = 0.5
		scope.ry = -HALF_PI
		for _, e in { -1, 1 } do
			kit:pole("ViewerPost", e * 2.4, 0.12, lb + 1.2, 3.4, 0.45, "#1e88e5", "Metal")
			kit:box("Viewer", e * 2.4, 3.5, lb + 1.2, 1.6, 1, 1.1, "#1e88e5", "Metal")
			for _, f in { -0.4, 0.4 } do
				local eye = kit:rod("ViewerEye", e * 2.4 + f, 4, lb + 1.9, 0.5, 0.45, "#212121", "Metal")
				eye.ry = HALF_PI
			end
		end
	end
end

-- ---- The whole roof ----------------------------------------------------------------------------

-- Builds the roof into kit (W by D, the floor's frame). keep: spots set pieces stay off
-- ({ a, b, r } circles, e.g. a helipad), and skip: how many terrace cells nearest the lift to
-- leave empty (a home's hot tub goes there).
function Rooftops.build(kit: any, W: number, D: number, opts: { keep: { { number } }?, skip: number? }?): { { number } }
	local o: { keep: { { number } }?, skip: number? } = opts or {}
	kit:box("Floor", 0, -0.6, 0, W, 0.6, D, MEMBRANE, "Concrete", true)
	-- The roofing's seams, a sheet every 16 studs each way.
	for _, along in { true, false } do
		local len = if along then W else D
		local n = math.floor((if along then D else W) / 16)
		for i = 1, n - 1 do
			local at = -(if along then D else W) / 2 + i * (if along then D else W) / n
			kit:box("Seam", if along then 0 else at, 0, if along then at else 0, if along then len - 2 else 0.25, 0.03, if along then 0.25 else len - 2, "#8b9298")
		end
	end
	edge(kit, W, D)
	local w = hut(kit, W)
	walk(kit, W, D, w)
	-- The cells: in columns either side of the lift (packed out from it), and in the middle behind
	-- it; the middle in front is the walk.
	local CELL = Rooftops.CELL
	local half = CELL / 2
	local cells: { { number } } = {}
	local keep: { { number } } = o.keep or {}
	local function add(a: number, b: number)
		if math.abs(a) + 8 > W / 2 - 1 or math.abs(b) + half > D / 2 - 1 then
			return
		end
		for _, c in keep do
			if math.abs(a - c[1]) < c[3] + half and math.abs(b - c[2]) < c[3] + half then
				return
			end
		end
		table.insert(cells, { a, b, math.abs(a) + math.abs(b) })
	end
	local side = w / 2 + 2
	local cols = math.floor((W / 2 - 1 - side) / CELL)
	local rows = math.floor((D - 2) / CELL)
	-- (A narrow roof with not quite a cell's room beside the lift still gets one column, a set piece's
	-- full 16 across, in the middle of the room there is.)
	local first = side + half
	if cols == 0 and W / 2 - 1 - side >= 16 then
		cols, first = 1, (side + W / 2 - 1) / 2
	end
	for k = 0, cols - 1 do
		local a = first + k * CELL
		for j = 0, rows - 1 do
			local b = -rows * CELL / 2 + (j + 0.5) * CELL
			add(a, b)
			add(-a, b)
		end
	end
	local j = 0
	while Rooftops.HUT_D / 2 + 1 + half + j * CELL + half <= D / 2 - 1 do
		add(0, -(Rooftops.HUT_D / 2 + 1 + half + j * CELL))
		j += 1
	end
	table.sort(cells, function(x, y)
		if x[3] ~= y[3] then
			return x[3] < y[3]
		end
		return x[1] + x[2] * 0.001 < y[1] + y[2] * 0.001
	end)
	-- The terrace in front of the lift (b > 0), the plant behind; the water tower on the plant cell
	-- farthest out, when there's one.
	-- The terrace on the cells in front of the lift nearest it; the plant spread over the rest
	-- (evenly, so a vast roof has its units all over it, not huddled round the lift), the water
	-- tower on the plant cell farthest out behind the lift.
	local skip = o.skip or 0
	local terrace: { { number } }, rest: { { number } } = {}, {}
	for _, cell in cells do
		table.insert(if cell[2] > 0 and #terrace < MOST_TERRACE + skip then terrace else rest, cell)
	end
	local plant: { { number } } = {}
	local slots = math.min(#rest, MOST_SETS - #terrace + skip)
	local used: { [number]: boolean } = {}
	for i = 1, slots do
		local c = math.floor((i - 0.5) * #rest / slots) + 1
		table.insert(plant, rest[c])
		used[c] = true
	end
	local towerAt = 0
	if W >= 44 and D >= 44 then
		local far = -1
		for i, cell in plant do
			if cell[2] <= 0 and cell[3] > far then
				towerAt, far = i, cell[3]
			end
		end
	end
	local shift = math.floor(kit:r(71) * #TERRACE)
	local skipped: { { number } } = {}
	for i, cell in terrace do
		if i <= skip then
			table.insert(skipped, cell)
			continue
		end
		if #kit.out > BUDGET then
			continue
		end
		local a, b = cell[1], cell[2]
		kit:box("Deck", a, 0, b, CELL - 1, 0.3, CELL - 1, DECK, "WoodPlanks", true)
		kit:box("DeckEdge", a, 0, b - (CELL - 1) / 2 + 0.15, CELL - 1, 0.32, 0.3, "#7b5536", "WoodPlanks")
		kit:box("DeckEdge", a, 0, b + (CELL - 1) / 2 - 0.15, CELL - 1, 0.32, 0.3, "#7b5536", "WoodPlanks")
		TERRACE[1 + (i - 1 + shift) % #TERRACE](kit, a, 0.3, b, i * 7)
	end
	if towerAt > 0 then
		waterTower(kit, plant[towerAt][1], plant[towerAt][2], 5)
	end
	local pshift = math.floor(kit:r(72) * #PLANT)
	local n = 0
	for i, cell in plant do
		if i == towerAt then
			continue
		end
		if #kit.out > BUDGET then
			used[table.find(rest, cell) :: number] = nil
			continue
		end
		n += 1
		PLANT[1 + (n - 1 + pshift) % #PLANT](kit, cell[1], cell[2], i * 5)
	end
	-- A roof too small for any set piece: a bench with a plant at each front corner, looking out,
	-- and a little plant behind the lift.
	if #cells == 0 then
		local ca, cb = W / 2 - 4.6, D / 2 - 3.4
		if ca >= 6 and cb >= Rooftops.HUT_D / 2 + 4 then
			for _, e in { -1, 1 } do
				local a = e * ca
				for i = 0, 2 do
					kit:box("BenchSlat", a, 1.5, cb + (i - 1) * 0.5, 4, 0.18, 0.42, "#a1887f", "WoodPlanks", i == 1)
				end
				kit:box("BenchBack", a, 2.1, cb - 0.9, 4, 1.2, 0.2, "#a1887f", "WoodPlanks")
				for _, s in { -1.6, 1.6 } do
					kit:box("BenchLeg", a + s, 0, cb, 0.3, 1.5, 1.4, STEEL, "Metal")
					kit:box("BenchLeg", a + s, 1.5, cb - 0.9, 0.3, 1.8, 0.26, STEEL, "Metal")
				end
				kit:spot(a, cb, 0, 1, 1.7)
				potPlant(kit, e * (W / 2 - 2.2), 0, cb - 3, 1.6, 40 + e)
			end
		end
		local bb = -(Rooftops.HUT_D / 2 + 1 + (D / 2 - 1 - Rooftops.HUT_D / 2 - 1) / 2)
		if D / 2 - 1 - Rooftops.HUT_D / 2 - 1 >= 6 then
			kit:box("RoofBox", -2.5, 0, bb, 3.4, 2.2, 2.6, "#c5cbcf", "Metal", true)
			kit:box("Louvre", -2.5, 0.8, bb + 1.35, 3, 0.16, 0.12, GRILLE, "Metal")
			kit:box("Louvre", -2.5, 1.4, bb + 1.35, 3, 0.16, 0.12, GRILLE, "Metal")
			kit:pole("MushroomVent", 2.5, 0, bb, 2, 1.2, "#aab0b5", "Metal")
			kit:pole("VentCap", 2.5, 2, bb, 0.5, 2.2, "#8d969c", "Metal")
		end
	end
	-- Past the set pieces, plain vents dotted about so a big roof isn't bare.
	local dotted = 0
	local free: { { number } } = {}
	for c, cell in rest do
		if not used[c] then
			table.insert(free, cell)
		end
	end
	local vents = math.min(#free, MOST_VENTS)
	for i = 1, vents do
		if #kit.out > BUDGET + 150 then
			break
		end
		local c = math.floor((i - 0.5) * #free / vents) + 1
		local a, b = free[c][1], free[c][2]
		FAR[1 + (i + pshift) % #FAR](kit, a, b, c)
		dotted += 1
	end
	return skipped
end

return Rooftops
