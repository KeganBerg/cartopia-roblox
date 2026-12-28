--!strict
-- Street vendors' carts on Velora's and Highvale's sidewalks and in the parks, each with its
-- seller behind it and now and then a customer or two at the counter (client/Farmland hands the
-- "who" spots to client/InsidePeople, which draws and poses them like the people in the shops).
-- Built from pieces in shared/FarmProps' shape so client/Farmland draws them by distance; the
-- cart's body is solid, so players and cars stop at it. Each part of town has its own:
--
--   hotdog     downtown and the mixed streets: a steel cart under a red and yellow umbrella
--   coffee     downtown too: a green coffee cart under a flat striped canopy, cups and a machine
--   pretzel    the Financial District: black and brass, a glass case of pretzels, navy umbrella
--   fruit      Market Street: a wooden barrow of fruit crates under a green and white awning
--   dumpling   Chinatown: a red cart with stacked bamboo steamers and a red lantern
--   flowers    Old Town and Highvale: a green barrow with buckets of flowers
--              (in winter: roast chestnuts, a coal roaster glowing at night)
--   icecream   the parks: a white and pink cart under a pink umbrella
--              (in winter: hot cocoa, a brown and cream cart)
--
-- Vendors.cart(out, kind, u, v, y, turn, winter, shift?): (u, v) the middle of the cart on the furniture
-- line, y the ground's top, turn the way to the street (0: the street is to -v; as
-- shared/DistrictKit). The seller stands on the street side facing the shops; customers come up
-- on the shop side. Vendors.REACH: how far it reaches along the kerb either way (umbrellas
-- included); Vendors.BACK and Vendors.OUT: toward the shops and toward the street.

local Vendors = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

Vendors.REACH = 4.3
Vendors.BACK = 3.6
Vendors.OUT = 4.6 -- (an umbrella, 8 studs up, reaches furthest out over the kerb side)

-- The cart for each part of town (two downtown, taken in turn by the seed).
Vendors.BY_DISTRICT = {
	downtown = { "hotdog", "coffee" },
	mixed = { "hotdog", "coffee" },
	financial = { "pretzel", "coffee" },
	market = { "fruit" },
	chinatown = { "dumpling" },
	old = { "flowers" },
	highvale = { "flowers", "coffee" },
} :: { [string]: { string } }

local function placer(out: { Piece }, u: number, v: number, turn: number)
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	-- a: along the kerb; t: out toward the street.
	return function(p: Piece, a: number, t: number)
		p.u, p.v = u + au * a + tu * t, v + av * a + tv * t
		p.ry = turn + (p.ry or 0)
		-- (The cart's body from further off; everything on it only up close.)
		p.lod = p.lod or "fine"
		table.insert(out, p)
	end
end

local STEEL, DARK, RUBBER = "#c4cad0", "#2b2f33", "#1d1f21"

-- The two big wheels on the cart's left end, a pair of legs on its right, and a push handle.
local function chassis(put: (Piece, number, number) -> (), y: number, L: number, D: number, frame: string)
	for _, t in { -D / 2 - 0.2, D / 2 + 0.2 } do
		put({ n = "CartTyre", s = "Cylinder", y = y + 1, w = 0.32, h = 2, d = 2, ry = HALF_PI, c = RUBBER, m = "SmoothPlastic", lod = "near" }, -L / 2 + 1.2, t)
		put({ n = "CartRim", s = "Cylinder", y = y + 1, w = 0.36, h = 1.3, d = 1.3, ry = HALF_PI, c = frame, m = "Metal" }, -L / 2 + 1.2, t)
		put({ n = "CartHub", s = "Cylinder", y = y + 1, w = 0.44, h = 0.4, d = 0.4, ry = HALF_PI, c = DARK, m = "Metal" }, -L / 2 + 1.2, t)
		-- Spokes: three bars across the rim.
		for k = 0, 2 do
			put({ n = "CartSpoke", s = "Block", y = y + 1, w = 0.1, h = 1.25, d = 0.1, rx = k * math.pi / 3, ry = HALF_PI, c = frame, m = "Metal" }, -L / 2 + 1.2, t + (if t > 0 then 0.02 else -0.02))
		end
		put({ n = "CartLeg", s = "Block", y = y + 0.6, w = 0.22, h = 1.2, d = 0.22, c = frame, m = "Metal", lod = "near" }, L / 2 - 0.6, t * 0.85)
		put({ n = "CartFoot", s = "Block", y = y + 0.05, w = 0.5, h = 0.1, d = 0.5, c = DARK, m = "Metal" }, L / 2 - 0.6, t * 0.85)
	end
	-- The axle under the body.
	put({ n = "CartAxle", s = "Cylinder", y = y + 1, w = D + 0.6, h = 0.16, d = 0.16, ry = HALF_PI, c = DARK, m = "Metal" }, -L / 2 + 1.2, 0)
	-- The handle: two arms out of the right end and a bar across with a grip.
	for _, t in { -D / 2 + 0.3, D / 2 - 0.3 } do
		put({ n = "CartArm", s = "Cylinder", y = y + 3.1, w = 1.2, h = 0.14, d = 0.14, c = frame, m = "Metal" }, L / 2 + 0.55, t)
	end
	put({ n = "CartBar", s = "Cylinder", y = y + 3.1, w = D - 0.4, h = 0.2, d = 0.2, ry = HALF_PI, c = frame, m = "Metal" }, L / 2 + 1.1, 0)
	put({ n = "CartGrip", s = "Cylinder", y = y + 3.1, w = D - 1.2, h = 0.26, d = 0.26, ry = HALF_PI, c = RUBBER, m = "SmoothPlastic" }, L / 2 + 1.1, 0)
end

-- A round umbrella on a pole: three stepped tiers in alternating colours, a striped valance
-- round its rim and a ball on top. (a, t): where the pole stands; r: the canopy's radius.
local function umbrella(put: (Piece, number, number) -> (), y: number, a: number, t: number, r: number, c1: string, c2: string, winter: boolean)
	local top = y + 8.6
	put({ n = "CartUmbrellaPole", s = "Cylinder", y = (y + 3.5 + top) / 2, w = top - y - 3.5, h = 0.2, d = 0.2, rz = HALF_PI, c = "#d9dde1", m = "Metal", lod = "near" }, a, t)
	put({ n = "CartUmbrellaTier", s = "Cylinder", y = top, w = 0.22, h = r * 2, d = r * 2, rz = HALF_PI, c = c1, m = "Fabric", lod = "near" }, a, t)
	put({ n = "CartUmbrellaTier", s = "Cylinder", y = top + 0.24, w = 0.26, h = r * 1.45, d = r * 1.45, rz = HALF_PI, c = c2, m = "Fabric" }, a, t)
	put({ n = "CartUmbrellaTier", s = "Cylinder", y = top + 0.5, w = 0.26, h = r * 0.85, d = r * 0.85, rz = HALF_PI, c = c1, m = "Fabric" }, a, t)
	put({ n = "CartUmbrellaTier", s = "Cylinder", y = top + 0.72, w = 0.2, h = r * 0.35, d = r * 0.35, rz = HALF_PI, c = c2, m = "Fabric" }, a, t)
	put({ n = "CartUmbrellaTop", s = "Ball", y = top + 0.95, w = 0.35, h = 0.35, d = 0.35, c = "#d9dde1", m = "Metal" }, a, t)
	if winter then
		put({ n = "CartUmbrellaSnow", s = "Cylinder", y = top + 0.18, w = 0.1, h = r * 1.9, d = r * 1.9, rz = HALF_PI, c = "#eef2f5", m = "Snow" }, a, t)
	end
	-- The valance: scalloped flaps round the rim, the stripes alternating.
	local n = 16
	for k = 0, n - 1 do
		local f = (k + 0.5) / n * math.pi * 2
		local w = 2 * r * math.sin(math.pi / n) + 0.06
		put({ n = "CartUmbrellaFlap", s = "Block", y = top - 0.3, w = w, h = 0.45, d = 0.06, ry = f + HALF_PI, c = if k % 2 == 0 then c1 else c2, m = "Fabric" }, a + math.cos(f) * (r - 0.02), t + math.sin(f) * (r - 0.02))
	end
end

-- A flat canopy on four posts (a coffee cart's, a fruit barrow's): stripes along it and a
-- scalloped edge on the long sides.
local function canopy(put: (Piece, number, number) -> (), y: number, L: number, D: number, c1: string, c2: string, post: string, winter: boolean)
	local top = y + 7.4
	for _, a in { -L / 2 + 0.2, L / 2 - 0.2 } do
		for _, t in { -D / 2 + 0.15, D / 2 - 0.15 } do
			put({ n = "CartCanopyPost", s = "Block", y = (y + 3.5 + top) / 2, w = 0.16, h = top - y - 3.5, d = 0.16, c = post, m = "Metal", lod = "near" }, a, t)
		end
	end
	local stripes = 6
	local sw = (L + 0.8) / stripes
	for k = 0, stripes - 1 do
		local a = -(L + 0.8) / 2 + sw * (k + 0.5)
		put({ n = "CartCanopyCloth", s = "Block", y = top + 0.1, w = sw + 0.01, h = 0.2, d = D + 1.4, c = if k % 2 == 0 then c1 else c2, m = "Fabric", lod = "near" }, a, 0)
		for _, t in { -(D + 1.4) / 2, (D + 1.4) / 2 } do
			put({ n = "CartCanopyFlap", s = "Block", y = top - 0.25, w = sw + 0.01, h = 0.5, d = 0.06, c = if k % 2 == 0 then c1 else c2, m = "Fabric" }, a, t)
		end
	end
	if winter then
		put({ n = "CartCanopySnow", s = "Block", y = top + 0.27, w = L + 0.6, h = 0.14, d = D + 1.2, c = "#eef2f5", m = "Snow" }, 0, 0)
	end
end

-- A player's own cart's sign (shared/Business: their business's name and sign colours), set
-- while Vendors.cart draws it.
local OWN: { text: string, bg: string, tc: string, ts: string }? = nil

-- The cart's name on its customers' side (and the street's), a board along the body.
local function sign(put: (Piece, number, number) -> (), y: number, L: number, D: number, text: string, bg: string, tc: string, stroke: string)
	if OWN then
		text, bg, tc, stroke = OWN.text, OWN.bg, OWN.tc, OWN.ts
	end
	put({ n = "CartSign", s = "Block", y = y + 2.25, w = L - 0.6, h = 1.15, d = 0.08, ry = math.pi, c = bg, m = "SmoothPlastic", text = text, tc = tc, ts = stroke, pad = 0.08, lod = "near" }, 0, -D / 2 - 0.05)
	put({ n = "CartSign", s = "Block", y = y + 2.25, w = L - 0.6, h = 1.15, d = 0.08, c = bg, m = "SmoothPlastic", text = text, tc = tc, ts = stroke, pad = 0.08, lod = "near" }, 0, D / 2 + 0.05)
end

-- The seller (street side, facing the shops) and two places at the counter for customers.
local function people(put: (Piece, number, number) -> (), y: number, D: number)
	-- (Spots, not parts: no size, nothing drawn.)
	put({ n = "Seller", who = "staff", y = y, w = 0, h = 0, d = 0, lod = "near" }, 0.4, D / 2 + 1.3)
	put({ n = "Customer", who = "shop", y = y, w = 0, h = 0, d = 0, ry = math.pi, lod = "near" }, -1.2, -D / 2 - 1.5)
	put({ n = "Customer", who = "shop", y = y, w = 0, h = 0, d = 0, ry = math.pi, lod = "near" }, 1.4, -D / 2 - 1.7)
end

-- A plain box body: a frame colour, a skirt in the cart's colour round the bottom, a counter.
local function body(put: (Piece, number, number) -> (), y: number, L: number, D: number, c: string, m: string, top: string, topM: string)
	put({ n = "CartBody", s = "Block", y = y + 2.15, w = L, h = 2.1, d = D, c = c, m = m, solid = true, lod = "near" }, 0, 0)
	put({ n = "CartBase", s = "Block", y = y + 1.05, w = L - 0.2, h = 0.14, d = D - 0.2, c = DARK, m = "Metal" }, 0, 0)
	put({ n = "CartCounter", s = "Block", y = y + 3.3, w = L + 0.3, h = 0.2, d = D + 0.3, c = top, m = topM, lod = "near" }, 0, 0)
	-- Corner trims down the body's edges.
	for _, a in { -L / 2, L / 2 } do
		for _, t in { -D / 2, D / 2 } do
			put({ n = "CartCorner", s = "Block", y = y + 2.15, w = 0.14, h = 2.1, d = 0.14, c = DARK, m = "Metal" }, a, t)
		end
	end
end

local function hotdog(put: (Piece, number, number) -> (), y: number, winter: boolean)
	local L, D = 5.4, 2.4
	body(put, y, L, D, STEEL, "Metal", "#9aa2a9", "DiamondPlate")
	chassis(put, y, L, D, "#8a939b")
	sign(put, y, L, D, "HOT DOGS", "#c62828", "#ffd54f", "#5a0f0f")
	-- Two steam wells with domed lids, a griddle, ketchup and mustard.
	for _, a in { -1.4, 0 } do
		put({ n = "CartWell", s = "Cylinder", y = y + 3.55, w = 0.3, h = 1.2, d = 1.2, rz = HALF_PI, c = "#dfe3e6", m = "Metal" }, a, 0)
		put({ n = "CartLid", s = "Egg", y = y + 3.65, w = 1.1, h = 0.55, d = 1.1, c = "#e8ebee", m = "Metal" }, a, 0)
		put({ n = "CartLidKnob", s = "Ball", y = y + 3.98, w = 0.18, h = 0.18, d = 0.18, c = DARK, m = "Metal" }, a, 0)
	end
	put({ n = "CartGriddle", s = "Block", y = y + 3.45, w = 1.4, h = 0.1, d = 1.3, c = "#3a3a3a", m = "Metal" }, 1.6, 0)
	for k = 0, 2 do
		put({ n = "Sausage", s = "Cylinder", y = y + 3.56, w = 0.9, h = 0.2, d = 0.2, ry = HALF_PI, c = "#a0472e", m = "SmoothPlastic" }, 1.2 + k * 0.4, 0)
	end
	for i, c in { "#c62828", "#f2c12e" } do
		local a = -2.4 + i * 0.35
		put({ n = "Bottle", s = "Cylinder", y = y + 3.75, w = 0.7, h = 0.28, d = 0.28, rz = HALF_PI, c = c, m = "SmoothPlastic" }, a, -0.8)
		put({ n = "BottleTip", s = "Cylinder", y = y + 4.2, w = 0.2, h = 0.1, d = 0.1, rz = HALF_PI, c = c, m = "SmoothPlastic" }, a, -0.8)
	end
	umbrella(put, y, -0.7, 1.0, 3.5, "#d32f2f", "#fbc02d", winter)
end

local function coffee(put: (Piece, number, number) -> (), y: number, winter: boolean)
	local L, D = 5, 2.4
	body(put, y, L, D, "#1f5a46", "SmoothPlastic", "#6d4c41", "WoodPlanks")
	chassis(put, y, L, D, "#c9a45c")
	sign(put, y, L, D, "COFFEE", "#f4ecd8", "#1f5a46", "#f4ecd8")
	-- The espresso machine: a steel box, its group heads and a dome on top; cups stacked by it.
	put({ n = "Espresso", s = "Block", y = y + 4.15, w = 1.8, h = 1.5, d = 1.1, c = "#d3d8dc", m = "Metal" }, -1, 0.3)
	put({ n = "EspressoTop", s = "Egg", y = y + 4.95, w = 0.9, h = 0.45, d = 0.9, c = "#c9a45c", m = "Metal" }, -1, 0.3)
	for _, a in { -1.45, -0.55 } do
		put({ n = "EspressoHead", s = "Cylinder", y = y + 3.85, w = 0.3, h = 0.35, d = 0.35, ry = HALF_PI, c = DARK, m = "Metal" }, a, -0.35)
	end
	for k = 0, 3 do
		put({ n = "Cup", s = "Cylinder", y = y + 3.55 + k * 0.32, w = 0.34, h = 0.42, d = 0.42, rz = HALF_PI, c = "#fafafa", m = "SmoothPlastic" }, 1.3, -0.5)
	end
	for k = 0, 1 do
		put({ n = "CupSleeve", s = "Cylinder", y = y + 3.6, w = 0.44, h = 0.44, d = 0.44, rz = HALF_PI, c = "#8d6e63", m = "SmoothPlastic" }, 0.6 + k * 0.5, -0.7)
	end
	canopy(put, y, L, D, "#1f5a46", "#f4ecd8", "#c9a45c", winter)
end

local function pretzel(put: (Piece, number, number) -> (), y: number, winter: boolean)
	local L, D = 5.2, 2.4
	body(put, y, L, D, "#1f2125", "SmoothPlastic", "#c9a45c", "Metal")
	chassis(put, y, L, D, "#c9a45c")
	sign(put, y, L, D, "PRETZELS", "#0b2545", "#f2d27a", "#0b2545")
	-- A glass case: brass frame, shelves of pretzels (knots of three small loops).
	put({ n = "PretzelCase", s = "Block", y = y + 4.4, w = 2.6, h = 2, d = 1.5, c = "#cfe3ec", m = "Glass", t = 0.55 }, -0.8, 0)
	put({ n = "PretzelCaseTop", s = "Block", y = y + 5.45, w = 2.75, h = 0.12, d = 1.65, c = "#c9a45c", m = "Metal" }, -0.8, 0)
	for _, h in { 3.9, 4.7 } do
		put({ n = "PretzelShelf", s = "Block", y = y + h - 0.12, w = 2.5, h = 0.06, d = 1.4, c = "#c9a45c", m = "Metal" }, -0.8, 0)
		for k = 0, 2 do
			for _, dx in { -0.17, 0.17 } do
				put({ n = "Pretzel", s = "Cylinder", y = y + h + 0.06, w = 0.12, h = 0.4, d = 0.4, ry = HALF_PI, c = "#9c5a22", m = "SmoothPlastic" }, -1.6 + k * 0.8 + dx, 0)
			end
			put({ n = "Pretzel", s = "Cylinder", y = y + h + 0.3, w = 0.12, h = 0.3, d = 0.3, ry = HALF_PI, c = "#9c5a22", m = "SmoothPlastic" }, -1.6 + k * 0.8, 0)
		end
	end
	-- A mustard pot and napkins.
	put({ n = "Mustard", s = "Cylinder", y = y + 3.7, w = 0.6, h = 0.5, d = 0.5, rz = HALF_PI, c = "#f2c12e", m = "SmoothPlastic" }, 1.4, -0.5)
	put({ n = "Napkins", s = "Block", y = y + 3.6, w = 0.6, h = 0.4, d = 0.4, c = "#fafafa", m = "SmoothPlastic" }, 1.9, -0.5)
	umbrella(put, y, 0.8, 1.1, 3.3, "#0b2545", "#f4ecd8", winter)
end

local function fruit(put: (Piece, number, number) -> (), y: number, winter: boolean)
	local L, D = 5.6, 2.8
	body(put, y, L, D, "#8a5a33", "WoodPlanks", "#6b4226", "WoodPlanks")
	chassis(put, y, L, D, "#3e2a1a")
	sign(put, y, L, D, "FRESH FRUIT", "#2e7d32", "#fff8e1", "#1b4d1e")
	-- Crates tipped toward the customers, piled with apples, oranges, lemons, pears and grapes.
	local fruitC = if winter then { "#c62828", "#ef8a17", "#f2d23a", "#b8c43a", "#c62828", "#ef8a17" } else { "#c62828", "#ef8a17", "#f2d23a", "#8bc34a", "#6a1b9a", "#e53935" }
	for k = 0, 5 do
		local a = -1.85 + (k % 3) * 1.85
		local t = if k < 3 then -0.6 else 0.7
		local h = if k < 3 then 3.65 else 3.95
		put({ n = "FruitCrate", s = "Block", y = y + h, w = 1.7, h = 0.55, d = 1.2, rx = -0.25, c = "#c9a06a", m = "WoodPlanks", lod = if k == 0 then "near" else "fine" }, a, t)
		for f = 0, 3 do
			put({ n = "Fruit", s = "Ball", y = y + h + 0.38, w = 0.42, h = 0.42, d = 0.42, c = fruitC[k + 1], m = "SmoothPlastic" }, a - 0.55 + f * 0.37, t + (if f % 2 == 0 then -0.15 else 0.15))
		end
	end
	canopy(put, y, L, D, "#2e7d32", "#f4f4ec", "#3e2a1a", winter)
end

local function dumpling(put: (Piece, number, number) -> (), y: number, winter: boolean)
	local L, D = 5, 2.4
	body(put, y, L, D, "#9e1b16", "SmoothPlastic", "#2b2b2b", "Wood")
	chassis(put, y, L, D, "#d4a53a")
	sign(put, y, L, D, "DUMPLINGS", "#2b2b2b", "#f6cf5a", "#2b2b2b")
	-- Two stacks of bamboo steamers with lids, a wok on its burner.
	for _, a in { -1.6, -0.3 } do
		for k = 0, 2 do
			put({ n = "Steamer", s = "Cylinder", y = y + 3.65 + k * 0.42, w = 0.4, h = 1.15, d = 1.15, rz = HALF_PI, c = if k % 2 == 0 then "#d6b478" else "#c9a464", m = "WoodPlanks" }, a, 0)
		end
		put({ n = "SteamerLid", s = "Egg", y = y + 4.85, w = 1.1, h = 0.35, d = 1.1, c = "#d6b478", m = "WoodPlanks" }, a, 0)
	end
	put({ n = "Wok", s = "Egg", y = y + 3.65, w = 1.4, h = 0.5, d = 1.4, c = "#2b2b2b", m = "Metal" }, 1.4, 0)
	-- A pole at the back corner with an arm and a red lantern on it.
	put({ n = "LanternPole", s = "Cylinder", y = y + 5.6, w = 4.2, h = 0.14, d = 0.14, rz = HALF_PI, c = "#d4a53a", m = "Metal", lod = "near" }, -L / 2 + 0.2, D / 2 - 0.2)
	put({ n = "LanternArm", s = "Cylinder", y = y + 7.6, w = 1.4, h = 0.12, d = 0.12, c = "#d4a53a", m = "Metal" }, -L / 2 + 0.85, D / 2 - 0.2)
	put({ n = "CartLantern", s = "Egg", y = y + 6.7, w = 1.1, h = 1.3, d = 1.1, c = "#d32f2f", m = "SmoothPlastic", lamp = "#ff6a4a", lod = "near" }, -L / 2 + 1.4, D / 2 - 0.2)
	put({ n = "CartLanternCap", s = "Cylinder", y = y + 7.38, w = 0.14, h = 0.55, d = 0.55, rz = HALF_PI, c = "#d4a53a", m = "Metal" }, -L / 2 + 1.4, D / 2 - 0.2)
	put({ n = "CartLanternTassel", s = "Block", y = y + 5.85, w = 0.1, h = 0.45, d = 0.1, c = "#f6cf5a", m = "Fabric" }, -L / 2 + 1.4, D / 2 - 0.2)
end

local function flowers(put: (Piece, number, number) -> (), y: number, winter: boolean)
	local L, D = 5.4, 2.6
	body(put, y, L, D, "#1f4a3a", "WoodPlanks", "#6b4226", "WoodPlanks")
	chassis(put, y, L, D, "#b8923a")
	if winter then
		-- Roast chestnuts: a black drum roaster on legs, coals glowing in its open front, paper cones.
		sign(put, y, L, D, "ROAST CHESTNUTS", "#3b2416", "#ffcc80", "#1a0f08")
		put({ n = "Roaster", s = "Cylinder", y = y + 4.2, w = 2.2, h = 1.4, d = 1.4, c = "#2b2b2b", m = "Metal" }, -0.9, 0)
		put({ n = "RoasterCoals", s = "Block", y = y + 3.6, w = 1.8, h = 0.25, d = 0.9, c = "#ff6d00", m = "Neon", lamp = "#ff7a2a" }, -0.9, 0)
		put({ n = "RoasterPipe", s = "Cylinder", y = y + 5.6, w = 1.6, h = 0.3, d = 0.3, rz = HALF_PI, c = "#2b2b2b", m = "Metal" }, -1.8, 0.3)
		for k = 0, 4 do
			put({ n = "Chestnut", s = "Egg", y = y + 4.95, w = 0.3, h = 0.24, d = 0.3, c = "#6d3b1f", m = "SmoothPlastic" }, -1.7 + k * 0.38, (k % 2) * 0.2 - 0.1)
		end
		for k = 0, 3 do
			put({ n = "PaperCone", s = "Cylinder", y = y + 3.65, w = 0.5, h = 0.4, d = 0.4, rz = HALF_PI, c = "#e8d9b5", m = "SmoothPlastic" }, 1.1 + (k % 2) * 0.55, -0.4 + math.floor(k / 2) * 0.6)
		end
		umbrella(put, y, 1.2, 1.15, 2.6, "#1f4a3a", "#b8923a", winter)
		return
	end
	sign(put, y, L, D, "FLOWERS", "#f4ecd8", "#1f4a3a", "#f4ecd8")
	-- Tiered shelves of zinc buckets, each a bunch of one colour on green stems.
	local colours = { "#e53935", "#f8bbd0", "#fdd835", "#ffffff", "#8e24aa", "#ff7043", "#e53935", "#fdd835" }
	for k = 0, 7 do
		local a = -2.1 + (k % 4) * 1.4
		local back = k >= 4
		local h = if back then 4.0 else 3.4
		local t = if back then 0.55 else -0.55
		if back then
			put({ n = "FlowerStep", s = "Block", y = y + 3.6, w = 1.3, h = 0.6, d = 1.1, c = "#6b4226", m = "WoodPlanks" }, a, t)
		end
		put({ n = "Bucket", s = "Cylinder", y = y + h + 0.35, w = 0.7, h = 0.75, d = 0.75, rz = HALF_PI, c = "#9aa4ab", m = "Metal", lod = if k == 0 then "near" else "fine" }, a, t)
		put({ n = "Stems", s = "Cylinder", y = y + h + 0.9, w = 0.5, h = 0.6, d = 0.6, rz = HALF_PI, c = "#4f8a33", m = "Grass" }, a, t)
		put({ n = "Bloom", s = "Egg", y = y + h + 1.3, w = 0.95, h = 0.6, d = 0.95, c = colours[k + 1], m = "Fabric" }, a, t)
	end
	canopy(put, y, L, D, "#1f4a3a", "#f4ecd8", "#b8923a", winter)
end

local function icecream(put: (Piece, number, number) -> (), y: number, winter: boolean)
	local L, D = 5, 2.4
	if winter then
		-- Hot cocoa: a brown and cream cart, a big urn, mugs, marshmallows.
		body(put, y, L, D, "#5d3a24", "SmoothPlastic", "#f4ecd8", "SmoothPlastic")
		chassis(put, y, L, D, "#f4ecd8")
		sign(put, y, L, D, "HOT COCOA", "#f4ecd8", "#5d3a24", "#f4ecd8")
		put({ n = "Urn", s = "Cylinder", y = y + 4.35, w = 1.9, h = 1.3, d = 1.3, rz = HALF_PI, c = "#c0c6cc", m = "Metal" }, -1.2, 0)
		put({ n = "UrnLid", s = "Egg", y = y + 5.3, w = 1.3, h = 0.5, d = 1.3, c = "#c0c6cc", m = "Metal" }, -1.2, 0)
		put({ n = "UrnTap", s = "Block", y = y + 3.8, w = 0.2, h = 0.3, d = 0.4, c = DARK, m = "Metal" }, -1.2, -0.8)
		for k = 0, 3 do
			put({ n = "Mug", s = "Cylinder", y = y + 3.65, w = 0.5, h = 0.45, d = 0.45, rz = HALF_PI, c = if k % 2 == 0 then "#c62828" else "#f4ecd8", m = "SmoothPlastic" }, 0.4 + k * 0.55, -0.5)
			put({ n = "Marshmallow", s = "Egg", y = y + 3.94, w = 0.22, h = 0.18, d = 0.22, c = "#ffffff", m = "SmoothPlastic" }, 0.4 + k * 0.55, -0.5)
		end
		umbrella(put, y, 0.6, 1.1, 3.3, "#5d3a24", "#f4ecd8", winter)
		return
	end
	body(put, y, L, D, "#fafafa", "SmoothPlastic", "#f48fb1", "SmoothPlastic")
	chassis(put, y, L, D, "#f48fb1")
	sign(put, y, L, D, "ICE CREAM", "#f48fb1", "#ffffff", "#ad1457")
	-- The freezer's lids, and a big cone on top: wafer cone, three scoops and a cherry.
	for _, a in { -1.3, 0.1 } do
		put({ n = "FreezerLid", s = "Block", y = y + 3.48, w = 1.2, h = 0.14, d = 1.6, c = "#e3f2fd", m = "SmoothPlastic" }, a, 0)
		put({ n = "FreezerHandle", s = "Block", y = y + 3.6, w = 0.6, h = 0.1, d = 0.14, c = DARK, m = "Metal" }, a, -0.6)
	end
	put({ n = "ConeSign", s = "Cylinder", y = y + 4.25, w = 1.4, h = 0.7, d = 0.7, rz = HALF_PI, c = "#d7a35c", m = "WoodPlanks" }, 1.6, 0)
	for k, c in { "#fff3e0", "#f48fb1", "#6d4c41" } do
		put({ n = "Scoop", s = "Egg", y = y + 4.85 + (k - 1) * 0.5, w = 0.85, h = 0.7, d = 0.85, c = c, m = "SmoothPlastic" }, 1.6, 0)
	end
	put({ n = "Cherry", s = "Ball", y = y + 6.15, w = 0.28, h = 0.28, d = 0.28, c = "#d50000", m = "SmoothPlastic" }, 1.6, 0)
	umbrella(put, y, -0.6, 1.1, 3.3, "#f48fb1", "#ffffff", winter)
end

local KINDS: { [string]: (put: (Piece, number, number) -> (), y: number, winter: boolean) -> () } = {
	hotdog = hotdog,
	coffee = coffee,
	pretzel = pretzel,
	fruit = fruit,
	dumpling = dumpling,
	flowers = flowers,
	icecream = icecream,
}
Vendors.KINDS = {}
for k in KINDS do
	table.insert(Vendors.KINDS, k)
end
table.sort(Vendors.KINDS)

-- The cart a part of town gets for a seed.
function Vendors.kindFor(district: string?, seed: number): string
	local list = Vendors.BY_DISTRICT[district or "mixed"] or Vendors.BY_DISTRICT.mixed
	return list[1 + seed % #list]
end

function Vendors.cart(out: { Piece }, kind: string, u: number, v: number, y: number, turn: number, winter: boolean, shift: number?, own: { text: string, bg: string, tc: string, ts: string }?)
	-- (shift: stand it this far out toward the street from (u, v), where the sidewalk's furniture
	-- line is close to the shops. own: a player's cart's own sign, client/Business.)
	local o = shift or 0
	local put = placer(out, u - math.sin(turn) * o, v - math.cos(turn) * o, turn)
	local make = KINDS[kind] or hotdog
	OWN = own
	make(put, y, winter)
	OWN = nil
	people(put, y, if kind == "fruit" then 2.8 else 2.4)
end

return Vendors
