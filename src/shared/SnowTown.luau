--!strict
-- Alpenglow Village, Snowcrest Peaks' village (shared/Snowcrest levels its pad above the hairpins of
-- Whitepine Pass, Snowcrest.VILLAGE), and the pass's own furniture. An alpine village round a plaza
-- with an ice rink and a big lit tree:
--   along the top of the plaza, facing it: Fondue & Fireside (a cafe round a stone fireplace),
--     Powder Hound (ski and snowboard rentals) and the Ticket Hall (lift map and lockers);
--   on its west side: Summit Supply (a gear shop) and Little Strudel (a bakery);
--   on its east side: the Sleepy Marmot Inn, three storeys of balconies;
--   down by the village road: the car park and Peak Fuel (pumps under a snowy canopy, a mini mart).
-- Every shop is a timber chalet on a stone ground floor you walk into (shared/Interiors' rooms).
-- On the pass: its paint, snow poles along its edges, guard rails where the ground falls away, the
-- avalanche gallery past the gorge, the welcome arch at the village, signposts.
--
-- Places are in the village's frame: a = u - VILLAGE.u, b = v - VILLAGE.v (shared/Snowcrest's
-- frame, +a toward +u, +b out along the diagonal). Spots are for client/Farmland ({ x, y, z, yaw,
-- make }); units for client/Interiors. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local RoadLook = shared("RoadLook")
local Snow = shared("Snowcrest")
local Landscape = shared("Landscape")
local Kit = shared("IslandKit")
local Interiors = shared("Interiors")

local Town = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number, make: (() -> { Piece })?, pieces: { Piece }?, city: boolean?, kind: string }

local HALF_PI = math.pi / 2
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local V = Snow.VILLAGE
local GROUND = V.y -- the pad's level
local FLOOR = GROUND + 0.6 -- the plaza's paving, the stoops and the shop floors
Town.FLOOR = FLOOR
local DEPTH = Interiors.DEPTH
local box, post, span = Kit.box, Kit.post, Kit.span
local hash = Kit.hash

local SNOW = "#f4f7fa"
local ICICLE = "#cfeaf7"

-- ---- The village's frame ------------------------------------------------------------------------

-- World x, z of village (a, b).
local function at(a: number, b: number): (number, number)
	return Snow.toWorld(V.u + a, V.v + b)
end
Town.at = at
local function yawOf(da: number, db: number): number
	return Snow.yawOf(da, db)
end
Town.yawOf = yawOf
-- The ground's height at village (a, b).
local function groundAt(a: number, b: number): number
	local x, z = at(a, b)
	return Snow.sample(x, z).h
end
Town.groundAt = groundAt

-- The plaza (paved, the rink in its middle), and where its things stand.
Town.PLAZA = { a0 = -105, a1 = 105, b0 = -55, b1 = 55 }
Town.RINK = { a = -15, b = 0, len = 92, wid = 46 }
Town.TREE = { a = 72, b = 22 }
-- The shops: their glass's middle (a, b), which way their inside runs from it (ia, ib), width.
export type Shop = { key: string, a: number, b: number, ia: number, ib: number, w: number, kind: string, name: string, sub: string, storeys: number, wall: string, timber: string, trim: string, shutter: string, roof: string, sign: string, tc: string, bare: { [number]: string }?, porch: boolean?, back: string? }
Town.SHOPS = {
	{ key = "cafe", a = -68, b = 80, ia = 0, ib = 1, w = 50, kind = "fondue", name = "FONDUE & FIRESIDE", sub = "CAFE", storeys = 1, wall = "#efe6d6", timber = "#8a5a36", trim = "#f4ead6", shutter = "#2f6b3a", roof = "#5b4a42", sign = "#3b2a20", tc = "#ffd27a" },
	{ key = "rentals", a = 0, b = 80, ia = 0, ib = 1, w = 50, kind = "skirent", name = "POWDER HOUND", sub = "RENTALS", storeys = 1, wall = "#e9eef2", timber = "#6f4a30", trim = "#f2f4f6", shutter = "#c0392b", roof = "#4a4f57", sign = "#1f3b5a", tc = "#ffffff" },
	{ key = "tickets", a = 68, b = 80, ia = 0, ib = 1, w = 50, kind = "tickets", name = "TICKET HALL", sub = "LIFT MAP", storeys = 1, wall = "#f1ebe1", timber = "#7a4e2e", trim = "#f6efe2", shutter = "#1f4e79", roof = "#5a4038", sign = "#7a1f1f", tc = "#fff4e0" },
	{ key = "gear", a = -125, b = 30, ia = -1, ib = 0, w = 46, kind = "gear", name = "SUMMIT SUPPLY", sub = "GEAR", storeys = 1, wall = "#e8e1d4", timber = "#6b4428", trim = "#efe7da", shutter = "#d35400", roof = "#4b4440", sign = "#24452f", tc = "#ffe9b0" },
	{ key = "bakery", a = -125, b = -29, ia = -1, ib = 0, w = 46, kind = "bakery", name = "LITTLE STRUDEL", sub = "BAKERY", storeys = 1, wall = "#f6e9d4", timber = "#8c5b33", trim = "#fbf1e0", shutter = "#b03a48", roof = "#634a3c", sign = "#6b2e1f", tc = "#ffe3a8" },
	{ key = "inn", a = 125, b = 0, ia = 1, ib = 0, w = 70, kind = "inn", name = "SLEEPY MARMOT INN", sub = "ROOMS", storeys = 2, porch = true, wall = "#efe4d2", timber = "#7b4f2d", trim = "#f5ecdc", shutter = "#2e5e4e", roof = "#4d3f38", sign = "#2d4a3e", tc = "#ffe7a6" },
} :: { Shop }
-- Peak Fuel by the village road: its forecourt, the canopy over the pumps, the mini mart behind.
Town.FUEL = { a0 = 182, a1 = 282, b0 = -160, b1 = -108, canopyA = 232, canopyB = -132, martA = 232, martB = -170, martW = 44 }
-- The car park across the road from the plaza.
Town.PARK = { a0 = 20, a1 = 140, b0 = -170, b1 = -112 }
-- The welcome arch over the pass at the village's edge, the crossroads by it.
Town.ARCH = { a = -127, b = -204 }

-- The shop's frame: its glass's middle in the world, and its yaw (its +z runs into it).
local function shopFrame(shop: Shop): (number, number, number)
	local x, z = at(shop.a, shop.b)
	return x, z, yawOf(shop.ia, shop.ib)
end
Town.shopFrame = shopFrame

-- ---- Little alpine things ------------------------------------------------------------------------

-- An iron lantern frame round its glowing glass: a cap and a base, four corner posts (an open
-- frame, so the glass shows on every side).
local function cage(out: { Piece }, name: string, a: number, y: number, b: number, w: number, h: number, c: string, glass: string, lamp: string)
	box(out, name .. "Glass", "Block", a, y, b, w - 0.3, h - 0.4, w - 0.3, glass, "SmoothPlastic", { lod = "near", lamp = lamp })
	box(out, name .. "Cap", "Block", a, y + h / 2 - 0.1, b, w, 0.2, w, c, "Metal", { lod = "near" })
	box(out, name .. "Base", "Block", a, y - h / 2 + 0.1, b, w, 0.2, w, c, "Metal", { lod = "near" })
	for _, sa in { -1, 1 } do
		for _, sb in { -1, 1 } do
			box(out, name .. "Post", "Block", a + sa * (w / 2 - 0.08), y, b + sb * (w / 2 - 0.08), 0.16, h - 0.4, 0.16, c, "Metal", { lod = "fine" })
		end
	end
end

-- A gable's wall under a pitched roof, its top edges running clean along the slopes: a band up to
-- where the roof meets the wall's ends and a wedge each side of the ridge. (Rows of boards stepping
-- in left dark notches under the roof.) (a, y, b): the middle of its foot; hw: half the wall's width;
-- half, rise: the roof's half width and height over y; along: which way the wall runs.
function Town.gable(out: { Piece }, name: string, along: "x" | "z", a: number, y: number, b: number, hw: number, half: number, rise: number, thick: number, c: string, lod: string)
	local band = rise * (1 - hw / half)
	local up = rise - band
	local x = along == "x"
	if band > 0.05 then
		box(out, name, "Block", a, y + band / 2, b, if x then 2 * hw else thick, band, if x then thick else 2 * hw, c, "WoodPlanks", { lod = lod })
	end
	for _, f in { -1, 1 } do
		box(out, name, "Wedge", a + (if x then f * hw / 2 else 0), y + band + up / 2, b + (if x then 0 else f * hw / 2), thick, up, hw, c, "WoodPlanks", { lod = lod, ry = if x then -f * HALF_PI elseif f > 0 then math.pi else 0 })
	end
end

-- A park bench whose legs are drawn as far as its seat is, so on phones none floats.
function Town.bench(out: { Piece }, a: number, y: number, b: number, face: number)
	local from = #out + 1
	Kit.bench(out, a, y, b, face)
	for i = from, #out do
		out[i].lod = "near"
	end
end

-- The back of a big board (its panel w by h about y, its back face at z): stained planks, a rail
-- top and bottom, a cross of braces, and what it's for on a plaque, for whoever comes from behind.
function Town.boardBack(out: { Piece }, y: number, z: number, w: number, h: number, words: string, c: string)
	local n = math.floor(w / 2.4)
	local pw = w / n
	for k = 0, n - 1 do
		box(out, "BackPlank", "Block", -w / 2 + (k + 0.5) * pw, y, z + 0.1, pw - 0.12, h, 0.2, if k % 2 == 0 then "#6b4428" else "#7a4e2e", "WoodPlanks", { lod = "near" })
	end
	for _, e in { -1, 1 } do
		box(out, "BackRail", "Block", 0, y + e * (h / 2 - 0.7), z + 0.35, w, 0.8, 0.3, "#4a3020", "Wood", { lod = "near" })
	end
	local ph = math.min(h * 0.3, 3.6)
	local pl = math.min(w - 2, ph * (0.8 + #words * 0.62))
	box(out, "BackPlaque", "Block", 0, y, z + 0.4, pl, ph, 0.4, c, "Wood", { lod = "both", text = words, tc = "#ffffff", font = "LuckiestGuy", ry = math.pi })
end

-- A snow-capped lantern on a bracket off a wall (face: the way it looks out).
function Town.wallLantern(out: { Piece }, a: number, y: number, b: number)
	box(out, "LanternBracket", "Block", a, y + 1.9, b - 0.7, 0.2, 0.2, 1.4, "#22262b", "Metal", { lod = "near" })
	cage(out, "Lantern", a, y + 0.8, b - 1.3, 1, 1.6, "#22262b", "#ffe9b8", "#ffd890")
	box(out, "LanternRoof", "Wedge", a, y + 1.8, b - 1.3, 1.3, 0.5, 1.3, "#22262b", "Metal", { lod = "near" })
	box(out, "LanternSnow", "Block", a, y + 2.1, b - 1.3, 1.1, 0.18, 1.1, SNOW, "Snow", { lod = "fine" })
end

-- A plaza lamp: a black iron post with a four-sided lantern, a wreath on it.
function Town.plazaLamp(out: { Piece }, a: number, y: number, b: number)
	post(out, "LampFoot", a, y, b, 1.4, 1.6, "#1f2326", "Metal", { lod = "near", solid = true })
	post(out, "LampPost", a, y, b, 11, 0.6, "#1f2326", "Metal", { lod = "both", solid = true })
	post(out, "LampCollar", a, y + 9.2, b, 0.4, 0.9, "#1f2326", "Metal", { lod = "fine" })
	cage(out, "Lamp", a, y + 12, b, 1.8, 2.2, "#1f2326", "#fff1cc", "#ffdca0")
	box(out, "LampHat", "Wedge", a, y + 13.5, b - 0.55, 2.2, 0.8, 1.1, "#1f2326", "Metal", { lod = "near", ry = 0 })
	box(out, "LampHat", "Wedge", a, y + 13.5, b + 0.55, 2.2, 0.8, 1.1, "#1f2326", "Metal", { lod = "near", ry = math.pi })
	box(out, "LampSnow", "Block", a, y + 14, b, 1.2, 0.3, 1.2, SNOW, "Snow", { lod = "fine" })
	-- A wreath with a red bow half way up.
	box(out, "Wreath", "Cylinder", a, y + 8.2, b, 0.5, 2.4, 2.4, "#2f6b3a", "Grass", { lod = "fine", ry = HALF_PI })
	box(out, "WreathBow", "Block", a, y + 7.4, b - 0.35, 0.9, 0.6, 0.2, "#c62828", "Fabric", { lod = "fine" })
end

-- A snowman, facing the angle `face`: three balls, coal eyes and buttons, a carrot nose, a hat and
-- a scarf, stick arms.
function Town.snowman(out: { Piece }, a: number, y: number, b: number, face: number, seed: number)
	local fa, fb = math.sin(face), math.cos(face)
	local sa, sb = fb, -fa
	box(out, "SnowmanBase", "Ball", a, y + 2.2, b, 4.6, 4.6, 4.6, SNOW, "Snow", { lod = "both", solid = true })
	box(out, "SnowmanMiddle", "Ball", a, y + 5.4, b, 3.4, 3.4, 3.4, SNOW, "Snow", { lod = "both" })
	box(out, "SnowmanHead", "Ball", a, y + 7.8, b, 2.4, 2.4, 2.4, SNOW, "Snow", { lod = "near" })
	for _, e in { -0.45, 0.45 } do
		box(out, "SnowmanEye", "Ball", a + fa * 1.05 + sa * e, y + 8.1, b + fb * 1.05 + sb * e, 0.3, 0.3, 0.3, "#1b1b1b", "SmoothPlastic", { lod = "fine" })
	end
	box(out, "SnowmanNose", "Cylinder", a + fa * 1.45, y + 7.8, b + fb * 1.45, 1, 0.3, 0.3, "#ef7d1a", "SmoothPlastic", { lod = "fine", ry = face - HALF_PI })
	for k = 0, 2 do
		box(out, "SnowmanButton", "Ball", a + fa * (1.62 - math.abs(k - 1) * 0.08), y + 4.7 + k * 0.7, b + fb * (1.62 - math.abs(k - 1) * 0.08), 0.32, 0.32, 0.32, "#1b1b1b", "SmoothPlastic", { lod = "fine" })
	end
	local scarf = if seed % 2 == 0 then "#c62828" else "#1e88e5"
	box(out, "SnowmanScarf", "Cylinder", a, y + 6.8, b, 0.6, 2.7, 2.7, scarf, "Fabric", { lod = "near", rz = HALF_PI })
	box(out, "SnowmanScarfEnd", "Block", a + fa * 1.1 + sa * 0.6, y + 6, b + fb * 1.1 + sb * 0.6, 0.6, 1.6, 0.2, scarf, "Fabric", { lod = "fine", ry = face, rz = 0.15 })
	post(out, "SnowmanHatBrim", a, y + 8.85, b, 0.2, 2.4, "#1b1b1b", "SmoothPlastic", { lod = "near" })
	post(out, "SnowmanHat", a, y + 9, b, 1.5, 1.6, "#1b1b1b", "SmoothPlastic", { lod = "near" })
	for _, e in { -1, 1 } do
		span(out, "SnowmanArm", "Block", { a + sa * e * 1.5, y + 5.8, b + sb * e * 1.5 }, { a + sa * e * 3.4, y + 7.1, b + sb * e * 3.4 }, 0.18, 0.18, "#5d4037", "Wood", { lod = "fine" })
	end
end

-- A snow bank: a long low mound of piled snow, along (da, db) from (a, b).
function Town.snowBank(out: { Piece }, a: number, y: number, b: number, len: number, ry: number, seed: number)
	local ca, cb = math.sin(ry), math.cos(ry)
	local n = math.max(2, math.floor(len / 5))
	for k = 0, n - 1 do
		local t = (k + 0.5) / n - 0.5
		local s = 3.6 + 1.6 * hash(seed, k)
		box(out, "SnowBank", "Ball", a + ca * t * len, y + s * 0.18, b + cb * t * len, s * 1.6, s * 0.75, s * 1.3, SNOW, "Snow", { lod = "near" })
	end
end

-- A snow pole (the orange marker posts along a mountain road's edge, black tip, a reflector).
local function snowPole(out: { Piece }, a: number, y: number, b: number)
	post(out, "SnowPole", a, y - 0.5, b, 7.5, 0.32, "#f26c1a", "SmoothPlastic", { lod = "both" })
	post(out, "SnowPoleTip", a, y + 6.2, b, 0.9, 0.34, "#1b1b1b", "SmoothPlastic", { lod = "near" })
	box(out, "SnowPoleReflector", "Block", a, y + 5.2, b, 0.36, 0.6, 0.36, "#fff3c4", "SmoothPlastic", { lod = "fine", lamp = "#ffe7a0" })
end

-- A small snowy pine in a planter or by a door (seen up close, not a forest tree).
local function smallPine(out: { Piece }, a: number, y: number, b: number, h: number)
	post(out, "PineTrunk", a, y, b, h * 0.25, h * 0.08, "#5d4037", "Wood", { lod = "near" })
	for k = 0, 2 do
		local r = h * (0.42 - k * 0.11)
		local ty = y + h * (0.18 + k * 0.24)
		box(out, "PineTier", "Cylinder", a, ty + h * 0.12, b, h * 0.26, r * 2, r * 2, "#2f5e3c", "Grass", { lod = "near", rz = HALF_PI })
		box(out, "PineSnow", "Cylinder", a, ty + h * 0.26, b, h * 0.05, r * 1.6, r * 1.6, SNOW, "Snow", { lod = "fine", rz = HALF_PI })
	end
	box(out, "PineTop", "Ball", a, y + h * 0.95, b, h * 0.16, h * 0.16, h * 0.16, SNOW, "Snow", { lod = "fine" })
end
Town.smallPine = smallPine

-- ---- Chalets -------------------------------------------------------------------------------------

local H1 = 16.4 -- the shop floor's storey (the room inside is 15.6 high)
local H2 = 11 -- each storey of timber over it
Town.H1, Town.H2 = H1, H2

-- One chalet, in its own frame (a across, b in from its glass, y up from its floor): a stone and
-- plaster ground floor with big windows and the door (the room behind is shared/Interiors'), a
-- timber storey (two for the inn) with a carved balcony and shuttered windows, a wide gable roof
-- deep in snow with icicles along its eaves, a chimney, lanterns, window boxes, the shop's name.
-- (In three goes, so Hollowmere Lodge's wings, shared/SnowPlaces, stand on the same ground floor and
-- storeys under a roof of their own.)
local function signWidth(shop: Shop): number
	return math.min(shop.w - 6, 6 + #shop.name * 1.45)
end

-- (A shop's sides may stand against something, shop.bare[-1 / 1]: "all" of a side's trimmings are left
-- off where another building stands against it, just its "windows" where a chimney does.)
local function bare(shop: Shop, side: number, what: string): boolean
	local b = shop.bare and (shop.bare :: any)[side]
	return b == "all" or b == what
end

-- A window in a back wall whose face is at `face`, looking out (+z): lit glass in a trimmed frame
-- with a snowy sill, a shutter each side.
local function backWindow(out: { Piece }, shop: Shop, a: number, y: number, face: number, w: number, h: number)
	local trim = shop.trim
	box(out, "BackFrame", "Block", a, y, face + 0.04, w + 0.8, h + 0.8, 0.16, trim, "Wood", { lod = "near" })
	box(out, "BackGlass", "Block", a, y, face + 0.13, w, h, 0.16, "#33505e", "Glass", { lod = "near", t = 0.15, lamp = "#ffcf8a" })
	box(out, "BackCross", "Block", a, y, face + 0.24, 0.25, h, 0.12, trim, "Wood", { lod = "fine" })
	box(out, "BackCross", "Block", a, y + h * 0.12, face + 0.25, w, 0.25, 0.12, trim, "Wood", { lod = "fine" })
	box(out, "BackSill", "Block", a, y - h / 2 - 0.5, face + 0.35, w + 1.4, 0.3, 0.8, trim, "Wood", { lod = "near" })
	box(out, "BackSillSnow", "Block", a, y - h / 2 - 0.24, face + 0.42, w + 1, 0.22, 0.6, SNOW, "Snow", { lod = "fine" })
	for _, e in { -1, 1 } do
		box(out, "Shutter", "Block", a + e * (w / 2 + 1.35), y, face + 0.12, 1.9, h + 0.6, 0.26, shop.shutter, "WoodPlanks", { lod = "near" })
		box(out, "ShutterCut", "Block", a + e * (w / 2 + 1.35), y + h * 0.26, face + 0.27, 0.7, 0.9, 0.08, "#2a1d14", "Wood", { lod = "fine" })
	end
end

-- And windows down a ground floor's open sides.
local function groundSides(out: { Piece }, shop: Shop)
	local trim = shop.trim
	for _, sx in { -1, 1 } do
		if bare(shop, sx, "windows") then
			continue
		end
		local face = shop.w / 2 + 1
		for k = 0, 1 do
			local b, y = DEPTH * (0.3 + k * 0.4), 8.4
			box(out, "SideFrame", "Block", sx * (face + 0.04), y, b, 0.16, 6.2, 5.2, trim, "Wood", { lod = "near" })
			box(out, "SideGlass", "Block", sx * (face + 0.13), y, b, 0.16, 5.4, 4.4, "#33505e", "Glass", { lod = "near", t = 0.15, lamp = "#ffcf8a" })
			box(out, "SideCross", "Block", sx * (face + 0.24), y, b, 0.12, 5.4, 0.25, trim, "Wood", { lod = "fine" })
			box(out, "SideCross", "Block", sx * (face + 0.25), y + 0.65, b, 0.12, 0.25, 4.4, trim, "Wood", { lod = "fine" })
			box(out, "SideSill", "Block", sx * (face + 0.35), y - 3.2, b, 0.8, 0.3, 5.8, trim, "Wood", { lod = "near" })
			box(out, "SideSillSnow", "Block", sx * (face + 0.42), y - 2.94, b, 0.6, 0.22, 5.4, SNOW, "Snow", { lod = "fine" })
			for _, e in { -1, 1 } do
				box(out, "Shutter", "Block", sx * (face + 0.12), y, b + e * 3.55, 0.26, 6, 1.9, shop.shutter, "WoodPlanks", { lod = "near" })
				box(out, "ShutterCut", "Block", sx * (face + 0.27), y + 1.4, b + e * 3.55, 0.08, 0.9, 0.7, "#2a1d14", "Wood", { lod = "fine" })
			end
		end
	end
end

-- The back of a ground floor: the lifts and the slopes look straight at the village's. A trade door
-- with its hood and lantern, shuttered windows, quoins, firewood stacked by the door. (shop.back
-- "slim": nothing standing out from the wall, where people pass close behind.)
local function groundBack(out: { Piece }, shop: Shop)
	local W, face = shop.w, DEPTH + 0.9
	local timber, trim = shop.timber, shop.trim
	local slim = shop.back == "slim"
	for _, sx in { -1, 1 } do
		if not bare(shop, sx, "quoins") then
			for k = 0, 4 do
				local long = k % 2 == 0
				box(out, "Quoin", "Block", sx * (W / 2 + 1.35 - (if long then 1.3 else 0.9)), 4 + k * 2.4, face + 0.1, if long then 2.6 else 1.8, 2.2, 0.5, "#a7a9ad", "Slate", { lod = "fine" })
			end
		end
	end
	box(out, "BackBeam", "Block", 0, H1 - 0.6, face + 0.15, W + 1.6, 0.9, 0.5, timber, "Wood", { lod = "near" })
	-- The door, to one side.
	local da = -W * 0.3
	box(out, "BackDoor", "Block", da, 4.6, face + 0.45, 4.6, 8.6, 0.3, shop.shutter, "WoodPlanks", { lod = "near" })
	for _, e in { -1, 1 } do
		box(out, "BackDoorPost", "Block", da + e * 2.6, 4.9, face + 0.45, 0.6, 9.8, 0.7, trim, "Wood", { lod = "near" })
	end
	box(out, "BackDoorHead", "Block", da, 9.35, face + 0.46, 4.6, 0.9, 0.7, trim, "Wood", { lod = "near" })
	box(out, "BackDoorPane", "Block", da, 6.8, face + 0.62, 2.4, 2, 0.1, "#33505e", "Glass", { lod = "near", t = 0.15, lamp = "#ffcf8a" })
	box(out, "BackDoorRail", "Block", da, 2.4, face + 0.62, 3.4, 0.4, 0.1, trim, "Wood", { lod = "fine" })
	box(out, "BackDoorPull", "Ball", da + 1.7, 4.5, face + 0.72, 0.4, 0.4, 0.4, "#c9a227", "Metal", { lod = "fine" })
	box(out, "BackStep", "Block", da, 0, face + (if slim then 0.8 else 1.7), 6.4, 0.4, if slim then 1.4 else 3.2, "#a3a5aa", "Slate", { lod = "near", solid = not slim })
	-- Windows along the rest of the wall.
	local from, to = da + 6.6, W / 2 - 3.4
	local n = math.max(1, math.floor((to - from) / 12))
	for k = 0, n - 1 do
		backWindow(out, shop, from + (k + 0.5) * (to - from) / n, 8.4, face, 4.4, 5.4)
	end
	if slim then
		return
	end
	-- A little hood over the door, on brackets, under its snow.
	box(out, "BackHood", "Block", da, 11, face + 1.7, 7, 0.35, 3.6, timber, "WoodPlanks", { lod = "near", rx = 0.24 })
	box(out, "BackHoodSnow", "Block", da, 11.35, face + 1.75, 6.7, 0.4, 3.3, SNOW, "Snow", { lod = "near", rx = 0.24 })
	for _, e in { -1, 1 } do
		span(out, "BackHoodBrace", "Block", { da + e * 3.1, 8.6, face + 0.2 }, { da + e * 3.1, 10.5, face + 2.7 }, 0.35, 0.35, timber, "Wood", { lod = "fine" })
	end
	-- Firewood stacked under the far window, and snow along the wall's foot.
	local fa = to - 3
	for row = 0, 2 do
		for k = 0, 6 - row do
			local tone = (k + row) % 3
			box(out, "BackLog", "Cylinder", fa - 3 + row * 0.5 + k, 0.5 + row * 0.86, face + 1.75, 2.4, 0.98, 0.98, if tone == 0 then "#8d6e4f" elseif tone == 1 then "#a0805e" else "#b08e68", "Wood", { lod = if row == 0 then "near" else "fine", ry = HALF_PI })
		end
	end
	box(out, "BackLogSnow", "Ball", fa, 2.75, face + 1.75, 5.4, 0.8, 2.3, SNOW, "Snow", { lod = "near" })
	for k = 0, 2 do
		local sa = from - 1 + k * (fa - 5 - from) / 2
		box(out, "BackDrift", "Ball", sa, -0.1, face + 0.7, 6 + 2 * hash(W + k, 41), 1.8 + hash(W + k, 42), 3, SNOW, "Snow", { lod = "near" })
	end
end

function Town.groundFloor(out: { Piece }, shop: Shop)
	local W, D = shop.w, DEPTH
	local wall, timber, trim = shop.wall, shop.timber, shop.trim
	local function put(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		return box(out, n, s, a, y, b, w, h, d, c, m, extra)
	end
	-- (A stone footing down into the snow, so no daylight shows under the walls.)
	put("Footing", "Block", 0, -0.85, D / 2, W + 2.2, 1.6, D + 1.8, "#7d7f84", "Cobblestone", { lod = "both", solid = true })
	-- The ground floor: a stone plinth, plastered walls, stone quoins at the corners.
	for _, sx in { -1, 1 } do
		put("ShopWall", "Block", sx * (W / 2 + 0.5), H1 / 2, D / 2 + 0.2, 1, H1, D + 1.2, wall, "Plaster", { lod = "both", solid = true })
		put("Plinth", "Block", sx * (W / 2 + 0.6), 1.4, D / 2 + 0.2, 1.3, 2.8, D + 1.5, "#8d8f94", "Cobblestone", { lod = "near" })
		for k = 0, if bare(shop, sx, "quoins") then -1 else 4 do
			local qy = 4 + k * 2.4
			local long = k % 2 == 0
			put("Quoin", "Block", sx * (W / 2 + 1.3), qy, if long then 0.9 else 0.5, 0.5, 2.2, if long then 2.6 else 1.8, "#a7a9ad", "Slate", { lod = "fine" })
		end
	end
	put("ShopBack", "Block", 0, H1 / 2, D + 0.4, W + 2, H1, 1, wall, "Plaster", { lod = "both", solid = true })
	put("PlinthBack", "Block", 0, 1.4, D + 0.6, W + 2.4, 2.8, 1.3, "#8d8f94", "Cobblestone", { lod = "near" })
	groundBack(out, shop)
	groundSides(out, shop)
	-- The front: stone piers, a riser under each window, the glass with its glazing bars, the door.
	for _, sx in { -1, 1 } do
		put("Pier", "Block", sx * (W / 2 - 0.8), H1 / 2 - 0.05, -0.3, 1.8, H1 - 0.1, 1.2, "#9a9ca1", "Cobblestone", { lod = "both", solid = true })
		local g0, g1 = 4, W / 2 - 1.7
		local gw = g1 - g0
		local ga = sx * (g0 + g1) / 2
		put("Riser", "Block", ga, 1.3, -0.2, gw, 2.6, 0.8, "#9a9ca1", "Cobblestone", { lod = "near", solid = true })
		put("Sill", "Block", ga, 2.75, -0.5, gw + 0.6, 0.3, 1.3, trim, "Wood", { lod = "near" })
		put("SillSnow", "Block", ga, 3.01, -0.75, gw + 0.4, 0.22, 0.7, SNOW, "Snow", { lod = "fine" })
		-- (Not Glass: Roblox draws no sign words behind Glass, so the boards inside looked blank.)
		put("ShopGlass", "Block", ga, 7.55, -0.1, gw, 9.3, 0.3, "#a9d7e6", "SmoothPlastic", { lod = "both", t = 0.72, solid = true })
		local bars = math.max(2, math.floor(gw / 4.5))
		for k = 1, bars - 1 do
			put("GlazingBar", "Block", sx * (g0 + gw * k / bars), 7.6, -0.28, 0.3, 9.4, 0.35, timber, "Wood", { lod = "near" })
		end
		put("Transom", "Block", ga, 10.2, -0.28, gw, 0.3, 0.35, timber, "Wood", { lod = "near" })
		put("Lintel", "Block", ga, 12.55, -0.35, gw + 0.4, 0.7, 0.8, timber, "Wood", { lod = "near" })
		put("DoorPost", "Block", sx * 3.4, 6.2, -0.3, 0.7, 12.4, 0.9, timber, "Wood", { lod = "near" })
		-- A lantern each side of the door.
		Town.wallLantern(out, sx * 5.2, 8.6, -0.8)
	end
	put("DoorHead", "Block", 0, 12.55, -0.35, 7.6, 0.7, 0.9, timber, "Wood", { lod = "near" })
	put("Fanlight", "Block", 0, 11.2, -0.1, 6.2, 2, 0.3, "#a9d7e6", "SmoothPlastic", { lod = "near", t = 0.7 })
	-- The band over the windows: plaster, the shop's name on a carved board, its trade under it.
	put("Band", "Block", 0, (12.9 + H1) / 2, -0.4, W + 2, H1 - 12.9, 0.9, wall, "Plaster", { lod = "both", solid = true })
	local sw = signWidth(shop)
	-- (Under a porch, shop.porch, the name stands on the porch's front instead: innExtras.)
	if not shop.porch then
		put("ShopSign", "Block", 0, 14.75, -1, sw, 2.7, 0.3, shop.sign, "Wood", { lod = "near", text = shop.name, tc = shop.tc, font = "LuckiestGuy", glow = true })
	end
	-- A canopy over the door on two carved brackets, snow on it.
	put("DoorCanopy", "Block", 0, 13.1, -2.1, 9.4, 0.4, 3.6, timber, "WoodPlanks", { lod = "near", rx = -0.18 })
	put("DoorCanopySnow", "Block", 0, 13.55, -2.1, 9, 0.35, 3.2, SNOW, "Snow", { lod = "fine", rx = -0.18 })
	for _, sx in { -1, 1 } do
		span(out, "CanopyBracket", "Block", { sx * 4.2, 10.6, -0.6 }, { sx * 4.2, 12.9, -3.4 }, 0.35, 0.35, timber, "Wood", { lod = "fine" })
	end
	-- The stoop: two stone steps up to the door, a boot scraper, a mat.
	put("Stoop", "Block", 0, -0.15, -2.4, 10, 0.3, 4.6, "#a3a5aa", "Slate", { lod = "near", solid = true })
	put("DoorMat", "Block", 0, 0.05, -1.4, 4.4, 0.08, 2, "#6d4c41", "Fabric", { lod = "fine" })
end

function Town.upperStoreys(out: { Piece }, shop: Shop)
	local W, D = shop.w, DEPTH
	local timber, trim, shutter = shop.timber, shop.trim, shop.shutter
	local sw = signWidth(shop)
	local function put(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		return box(out, n, s, a, y, b, w, h, d, c, m, extra)
	end
	-- The timber storeys: log-cabin boards, overhanging the front a little, with a balcony.
	for s = 0, shop.storeys - 1 do
		local y0 = H1 + s * H2
		put("Storey", "Block", 0, y0 + H2 / 2, D / 2 - 0.4, W + 2.6, H2, D + 2.4, timber, "WoodPlanks", { lod = "both", solid = true })
		-- Dark log ends at the corners.
		for _, sx in { -1, 1 } do
			for k = 0, if bare(shop, sx, "logs") then -1 else 4 do
				put("LogEnd", "Block", sx * (W / 2 + 1.5), y0 + 1 + k * 2.2, -0.6, 0.7, 1.2, 1.1, "#5a3a22", "Wood", { lod = "fine" })
			end
		end
		-- Windows with shutters and a box of evergreens on each sill, across the front and down
		-- the sides.
		local wins = math.max(2, math.floor(W / 14))
		for k = 0, wins - 1 do
			local wa = -W / 2 + (k + 0.5) * W / wins
			local wy = y0 + 5.6
			put("UpperGlass", "Block", wa, wy, -1.7, 3.6, 4.6, 0.2, "#33505e", "Glass", { lod = "near", t = 0.15, lamp = "#ffcf8a" })
			put("WinFrame", "Block", wa, wy, -1.62, 4.4, 5.4, 0.12, trim, "Wood", { lod = "near" })
			put("WinCross", "Block", wa, wy, -1.82, 0.25, 4.6, 0.12, trim, "Wood", { lod = "fine" })
			put("WinCross", "Block", wa, wy, -1.82, 3.6, 0.25, 0.12, trim, "Wood", { lod = "fine" })
			for _, e in { -1, 1 } do
				put("Shutter", "Block", wa + e * 3.15, wy, -1.85, 1.9, 5.2, 0.25, shutter, "WoodPlanks", { lod = "near" })
				put("ShutterCut", "Block", wa + e * 3.15, wy + 1.2, -2, 0.7, 0.9, 0.08, "#2a1d14", "Wood", { lod = "fine" })
			end
			put("WindowBox", "Block", wa, wy - 3.1, -2.4, 4.4, 1, 1.1, "#6b4428", "WoodPlanks", { lod = "near" })
			for f = 0, 3 do
				put("BoxGreen", "Ball", wa - 1.6 + f * 1.07, wy - 2.35, -2.4, 1.1, 0.9, 0.9, if f % 2 == 0 then "#2f5e3c" else "#3a6e46", "Grass", { lod = "fine" })
			end
			put("BoxBerry", "Ball", wa - 0.6, wy - 2.1, -2.75, 0.35, 0.35, 0.35, "#c62828", "SmoothPlastic", { lod = "fine" })
			put("BoxBerry", "Ball", wa + 0.9, wy - 2.15, -2.75, 0.35, 0.35, 0.35, "#c62828", "SmoothPlastic", { lod = "fine" })
		end
		for _, sx in { -1, 1 } do
			for k = 0, if bare(shop, sx, "windows") then -1 else 1 do
				local wb = D * (0.3 + k * 0.4)
				put("SideGlass", "Block", sx * (W / 2 + 1.42), y0 + 5.6, wb, 0.2, 4.6, 3.6, "#33505e", "Glass", { lod = "near", t = 0.15, lamp = "#ffcf8a" })
				put("SideFrame", "Block", sx * (W / 2 + 1.36), y0 + 5.6, wb, 0.12, 5.4, 4.4, trim, "Wood", { lod = "near" })
				for _, e in { -1, 1 } do
					put("Shutter", "Block", sx * (W / 2 + 1.55), y0 + 5.6, wb + e * 3.15, 0.25, 5.2, 1.9, shutter, "WoodPlanks", { lod = "near" })
				end
			end
		end
		for k = 0, wins - 1 do
			backWindow(out, shop, -W / 2 + (k + 0.5) * W / wins, y0 + 5.6, D + 0.8, 3.6, 4.6)
		end
		-- The balcony: a deck on brackets, its rail of cut-out boards, snow along the top.
		local BD = 3.6
		put("Balcony", "Block", 0, y0 + 0.2, -1.7 - BD / 2, W + 1, 0.5, BD, timber, "WoodPlanks", { lod = "both", solid = true })
		local boards = math.floor((W + 1) / 1.2)
		for k = 0, boards - 1 do
			local ba = -(W + 1) / 2 + (k + 0.5) * (W + 1) / boards
			put("RailBoard", "Block", ba, y0 + 2, -1.7 - BD + 0.15, 0.9, 3.1, 0.2, if k % 2 == 0 then "#9c6b40" else "#8a5a33", "WoodPlanks", { lod = "fine" })
			if k % 2 == 1 then
				put("RailHeart", "Block", ba, y0 + 2.4, -1.7 - BD + 0.02, 0.35, 0.5, 0.06, "#3a2617", "Wood", { lod = "fine" })
			end
		end
		-- (A plain panel behind them, so from further off, and on phones, the balcony still has its rail.)
		put("RailPanel", "Block", 0, y0 + 2, -1.7 - BD + 0.32, W + 0.8, 2.9, 0.1, "#6f4526", "WoodPlanks", { lod = "near" })
		put("RailCap", "Block", 0, y0 + 3.65, -1.7 - BD + 0.15, W + 1.2, 0.3, 0.45, "#5a3a22", "Wood", { lod = "near" })
		put("RailSnow", "Block", 0, y0 + 3.9, -1.7 - BD + 0.15, W + 1, 0.25, 0.55, SNOW, "Snow", { lod = "fine" })
		put("RailBase", "Block", 0, y0 + 0.55, -1.7 - BD + 0.15, W + 1.2, 0.3, 0.4, "#5a3a22", "Wood", { lod = "fine" })
		for _, sx in { -1, 1 } do
			put("RailEnd", "Block", sx * (W + 1) / 2, y0 + 2, -1.7 - BD / 2, 0.3, 3.4, BD, "#5a3a22", "Wood", { lod = "near" })
		end
		local brackets = math.max(3, math.floor(W / 10))
		for k = 0, brackets - 1 do
			local ba = -W / 2 + 1 + k * (W - 2) / (brackets - 1)
			-- (Never across the shop's name board on the first floor.)
			if s == 0 and not shop.porch and math.abs(ba) < sw / 2 + 0.8 then
				continue
			end
			span(out, "BalconyBracket", "Block", { ba, y0 - 2.6, -1.4 }, { ba, y0 - 0.1, -1.7 - BD + 0.6 }, 0.45, 0.45, "#5a3a22", "Wood", { lod = "fine" })
		end
	end
end

local function chalet(out: { Piece }, shop: Shop, seed: number)
	local W, D = shop.w, DEPTH
	local top = H1 + shop.storeys * H2 -- the eaves' line
	local timber, trim = shop.timber, shop.trim
	local function put(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
		return box(out, n, s, a, y, b, w, h, d, c, m, extra)
	end
	Town.groundFloor(out, shop)
	Town.upperStoreys(out, shop)
	-- The roof: a wide gable facing the front, its ridge running back, eaves deep over the walls,
	-- the snow lying thick on it.
	local half = W / 2 + 3.2
	local rise = half * 0.58
	local len = math.sqrt(half * half + rise * rise)
	local ang = math.atan2(rise, half)
	local fb, bb = -7.4, D + 2.6 -- its front and back edges
	local rd = bb - fb
	local rb = (fb + bb) / 2
	for _, sx in { -1, 1 } do
		put("Roof", "Block", sx * half / 2, top + rise / 2 + 0.2, rb, len + 0.3, 0.7, rd, shop.roof, "WoodPlanks", { lod = "both", rz = -sx * ang, solid = true })
		local sn = put("RoofSnow", "Block", sx * (half / 2 - 0.2), top + rise / 2 + 0.85, rb, len - 0.2, 0.9, rd - 0.5, SNOW, "Snow", { lod = "both", rz = -sx * ang })
		sn.shadow = true
		-- The snow's soft lip hanging over the eaves, icicles under it.
		put("EaveSnow", "Cylinder", sx * (half - 0.2), top + 0.55, rb, rd - 0.6, 1.1, 1.1, SNOW, "Snow", { lod = "near", ry = HALF_PI })
		local n = math.floor(rd / 2.4)
		for k = 0, n - 1 do
			local ib = fb + 0.8 + (k + 0.5) * (rd - 1.6) / n
			local ih = 0.8 + 1.6 * hash(seed * 13 + k, sx + 5)
			put("Icicle", "Wedge", sx * (half - 0.25), top - ih / 2 + 0.1, ib, 0.35, ih, 0.35, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
		end
	end
	put("RidgeSnow", "Cylinder", 0, top + rise + 1.05, rb, rd - 0.4, 1.4, 1.4, SNOW, "Snow", { lod = "near", ry = HALF_PI })
	-- The front gable: boarded up to the roof, a carved board along each edge, a round
	-- window in it, a little hood over the balcony door's window.
	Town.gable(out, "Gable", "x", 0, top, -0.9, W / 2 + 1.2, half, rise, 0.8, timber, "both")
	Town.gable(out, "GableBack", "x", 0, top, D + 0.6, W / 2 + 1.2, half, rise, 0.8, timber, "both")
	for _, sx in { -1, 1 } do
		put("Bargeboard", "Block", sx * half / 2, top + rise / 2 - 0.25, fb + 0.2, len + 0.2, 0.9, 0.35, trim, "Wood", { lod = "near", rz = -sx * ang })
		put("Bargeboard", "Block", sx * half / 2, top + rise / 2 - 0.25, bb - 0.2, len + 0.2, 0.9, 0.35, trim, "Wood", { lod = "near", rz = -sx * ang })
		for k = 1, 5 do
			local t = k / 6
			put("BargeTooth", "Wedge", sx * half * (1 - t), top + rise * t - 1, fb + 0.25, 0.5, 0.7, 0.3, trim, "Wood", { lod = "fine", rx = math.pi })
		end
	end
	put("GableWindow", "Cylinder", 0, top + rise * 0.42, -1.35, 0.25, 3.4, 3.4, "#33505e", "Glass", { lod = "near", ry = HALF_PI, lamp = "#ffcf8a" })
	put("GableWindowRim", "Cylinder", 0, top + rise * 0.42, -1.3, 0.2, 4.1, 4.1, trim, "Wood", { lod = "near", ry = HALF_PI })
	put("GableWindow", "Cylinder", 0, top + rise * 0.42, D + 1.05, 0.25, 3.4, 3.4, "#33505e", "Glass", { lod = "near", ry = HALF_PI, lamp = "#ffcf8a" })
	put("GableWindowRim", "Cylinder", 0, top + rise * 0.42, D + 1, 0.2, 4.1, 4.1, trim, "Wood", { lod = "near", ry = HALF_PI })
	-- Beams under the eaves at the front.
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			put("PurlinEnd", "Block", sx * (W / 2 - 2 - k * W / 6), top + rise * (1 - (W / 2 - 2 - k * W / 6) / half) - 1.1, fb + 0.6, 0.8, 0.8, 1.4, "#5a3a22", "Wood", { lod = "fine" })
		end
	end
	put("RidgeEnd", "Block", 0, top + rise - 0.6, fb + 0.6, 1, 1, 1.6, "#5a3a22", "Wood", { lod = "fine" })
	-- The chimney: stone, up past the ridge at the back, a cap, snow on it, smoke stain.
	local ca = (if seed % 2 == 0 then 1 else -1) * W * 0.22
	local cy = top + rise * (1 - math.abs(ca) / half)
	put("Chimney", "Block", ca, cy + 2.2, D * 0.72, 3.4, 7.4, 3.4, "#8a8c91", "Cobblestone", { lod = "both", solid = true })
	put("ChimneyCap", "Block", ca, cy + 6.1, D * 0.72, 4.2, 0.5, 4.2, "#5b5d61", "Slate", { lod = "near" })
	put("ChimneySnow", "Block", ca, cy + 6.5, D * 0.72, 3.8, 0.4, 3.8, SNOW, "Snow", { lod = "fine" })
	put("ChimneyPot", "Cylinder", ca + 0.6, cy + 6.9, D * 0.72, 1.4, 0.9, 0.9, "#7a4a35", "Brick", { lod = "fine", rz = HALF_PI })
	-- A hanging sign out from the wall on an iron bracket (the trade's name, both faces).
	local ha = W / 2 - 3
	put("SignArm", "Block", ha, 12.2, -2.6, 0.3, 0.3, 4.4, "#22262b", "Metal", { lod = "near" })
	span(out, "SignArmBrace", "Block", { ha, 10.6, -0.7 }, { ha, 12.1, -3.2 }, 0.2, 0.2, "#22262b", "Metal", { lod = "fine" })
	put("HangSign", "Block", ha, 10.6, -3.6, 3.6, 2.6, 0.3, shop.sign, "Wood", { lod = "near", ry = HALF_PI, text = shop.sub, tc = shop.tc, font = "LuckiestGuy", both = true })
	for _, e in { -1.2, 1.2 } do
		put("SignChain", "Block", ha, 11.65, -3.6 + e, 0.1, 0.9, 0.1, "#22262b", "Metal", { lod = "fine" })
	end
	-- A little pine in a tub each side of the stoop.
	for _, sx in { -1, 1 } do
		put("Tub", "Cylinder", sx * 6.6, 0.9, -2.9, 1.8, 2, 2, "#6b4428", "WoodPlanks", { lod = "near", rz = HALF_PI })
		smallPine(out, sx * 6.6, 1.6, -2.9, 5.5)
	end
end
Town.chalet = chalet

-- The inn's extras: a portico on posts over its door, the inn's name standing along its front, a bench and a luggage trolley by it.
local function innExtras(out: { Piece }, shop: Shop, words: string?)
	local W = shop.w
	local timber = shop.timber
	box(out, "Portico", "Block", 0, H1 - 3.3, -5, 24, 0.6, 9, timber, "WoodPlanks", { lod = "both" })
	box(out, "PorticoSnow", "Block", 0, H1 - 2.8, -4.7, 23.6, 0.45, 8, SNOW, "Snow", { lod = "near" })
	for _, sx in { -1, 1 } do
		box(out, "PorticoPost", "Block", sx * 7.2, (H1 - 3.6) / 2, -8.8, 1, H1 - 3.6, 1, "#5a3a22", "Wood", { lod = "both", solid = true })
		span(out, "PorticoBrace", "Block", { sx * 7.2, H1 - 6, -8.8 }, { sx * 4.4, H1 - 3.7, -8.8 }, 0.4, 0.4, "#5a3a22", "Wood", { lod = "fine" })
		Town.bench(out, sx * (W / 2 - 8), 0, -3.6, math.pi)
	end
	box(out, "PorticoName", "Block", 0, H1 - 1.55, -9.2, 23, 2.9, 0.35, shop.sign, "Wood", { lod = "near", text = shop.name, tc = shop.tc, font = "LuckiestGuy", glow = true })
	box(out, "PorticoNameSnow", "Block", 0, H1 + 0.05, -9.2, 23.4, 0.3, 0.7, SNOW, "Snow", { lod = "fine" })
	box(out, "PorticoSign", "Block", 0, H1 - 4.6, -9.45, 11, 1.8, 0.3, shop.sign, "Wood", { lod = "near", text = words or "RECEPTION", tc = shop.tc, font = "LuckiestGuy" })
	-- A brass luggage trolley with two cases on it.
	local la, lb = -10, -5
	box(out, "TrolleyBase", "Block", la, 0.9, lb, 3, 0.3, 4.6, "#c9a227", "Metal", { lod = "near" })
	for _, e in { -1.4, 1.4 } do
		post(out, "TrolleyPole", la + e, 1, lb, 6, 0.25, "#c9a227", "Metal", { lod = "fine" })
	end
	box(out, "TrolleyBar", "Cylinder", la, 7, lb, 3, 0.3, 0.3, "#c9a227", "Metal", { lod = "fine" })
	box(out, "Suitcase", "Block", la, 2.2, lb - 0.8, 2.4, 2.3, 1.2, "#8e2f2f", "Leather", { lod = "near" })
	box(out, "Suitcase", "Block", la, 2, lb + 1, 2.2, 1.9, 1.1, "#2f4f7a", "Leather", { lod = "near" })
end

Town.innExtras = innExtras

-- client/Interiors' units: every shop, the inn's lobby, Peak Fuel's mini mart.
function Town.units(): { { [string]: any } }
	local out: { { [string]: any } } = {}
	for i, shop in Town.SHOPS do
		local x, z, yaw = shopFrame(shop)
		-- (No name board hung inside the glass: the chalets' carved sign outside says it, and inside the
		-- board crowded the band over the windows, Studio 2026-12-26.)
		table.insert(out, { x = x, y = FLOOR, z = z, yaw = yaw, w = shop.w - 2, lit = true, kind = shop.kind, seed = 96000 + i * 41, name = shop.name })
	end
	local F = Town.FUEL
	local fx, fz = at(F.martA, F.martB)
	table.insert(out, { x = fx, y = FLOOR, z = fz, yaw = yawOf(0, -1), w = F.martW - 2, kind = "snowmart", seed = 96400, name = "PEAK FUEL", sign = { name = "PEAK FUEL", font = "LuckiestGuy", tc = "#d7263d" } })
	return out
end

-- ---- The plaza ---------------------------------------------------------------------------------

-- The paving (in slabs, a border of darker setts), its steps down to the village road.
local function plazaPieces(): { Piece }
	local out: { Piece } = {}
	local P = Town.PLAZA
	local cw, cd = P.a1 - P.a0, P.b1 - P.b0
	-- (This spot's frame is the plaza's middle, +z along +b.)
	local na, nb = 6, 3
	for i = 0, na - 1 do
		for j = 0, nb - 1 do
			local w, d = cw / na, cd / nb
			box(out, "Paving", "Block", -cw / 2 + (i + 0.5) * w, -0.3, -cd / 2 + (j + 0.5) * d, w + 0.02, 1.2, d + 0.02, "#c9c2b6", "Pavement", { lod = "both", solid = true })
		end
	end
	for _, e in { -1, 1 } do
		box(out, "PavingBorder", "Block", 0, 0.32, e * (cd / 2 - 1.2), cw, 0.06, 2.4, "#8e877c", "Cobblestone", { lod = "near" })
		box(out, "PavingBorder", "Block", e * (cw / 2 - 1.2), 0.32, 0, 2.4, 0.06, cd - 4.8, "#8e877c", "Cobblestone", { lod = "near" })
	end
	-- Paths from the plaza to each shop's stoop.
	for _, shop in Town.SHOPS do
		local pa, pb = shop.a - (V.u - V.u), shop.b
		local ca, cb = (P.a0 + P.a1) / 2, (P.b0 + P.b1) / 2
		local la, lb = pa - ca, pb - cb
		if shop.ib ~= 0 then
			local b0 = P.b1 - cb
			box(out, "ShopPath", "Block", la, -0.3, (b0 + lb - 4) / 2, 12, 1.2, lb - 4 - b0 + 0.1, "#c9c2b6", "Pavement", { lod = "near", solid = true })
		else
			local edge = if shop.ia < 0 then P.a0 - ca else P.a1 - ca
			local a0, a1 = math.min(edge, la - shop.ia * 4), math.max(edge, la - shop.ia * 4)
			box(out, "ShopPath", "Block", (a0 + a1) / 2, -0.3, lb, a1 - a0 + 0.1, 1.2, 12, "#c9c2b6", "Pavement", { lod = "near", solid = true })
		end
	end
	-- The walk down to the village road, flanked by low stone walls.
	local wb0, wb1 = -cd / 2 - 18, -cd / 2
	box(out, "Walk", "Block", 0, -0.3, (wb0 + wb1) / 2, 16, 1.2, wb1 - wb0 + 0.1, "#c9c2b6", "Pavement", { lod = "near", solid = true })
	for _, sx in { -1, 1 } do
		box(out, "WalkWall", "Block", sx * 9, 0.9, (wb0 + wb1) / 2 + 2, 1.4, 1.8, wb1 - wb0 - 4, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
		box(out, "WalkWallSnow", "Block", sx * 9, 1.95, (wb0 + wb1) / 2 + 2, 1.5, 0.3, wb1 - wb0 - 4, SNOW, "Snow", { lod = "fine" })
	end
	return out
end

-- The rink: an oval of ice inside white boards with a blue cap, gaps to step on at each end,
-- benches beside it, a rope of lights round it on posts.
local function rinkPieces(): { Piece }
	local out: { Piece } = {}
	local R = Town.RINK
	local L, Wd = R.len, R.wid
	local r = Wd / 2
	local straight = L - Wd
	box(out, "RinkIce", "Block", 0, 0.32, 0, straight, 0.2, Wd, "#8fcbe8", "Ice", { lod = "both" })
	for _, e in { -1, 1 } do
		box(out, "RinkIce", "Cylinder", e * straight / 2, 0.32, 0, 0.2, Wd, Wd, "#8fcbe8", "Ice", { lod = "both", rz = HALF_PI })
	end
	-- Scuffed skate marks on it.
	for k = 0, 9 do
		local a = (hash(k, 3) - 0.5) * (straight + r)
		local b = (hash(k, 4) - 0.5) * Wd * 0.7
		box(out, "SkateMark", "Block", a, 0.44, b, 6 + 6 * hash(k, 5), 0.04, 0.25, "#eef8fd", "Ice", { lod = "fine", ry = hash(k, 6) * math.pi })
	end
	-- The boards: straight runs along the sides, short pieces round each end (open at its tip).
	local function board(a0: number, b0: number, a1: number, b1: number)
		local mid = { (a0 + a1) / 2, (b0 + b1) / 2 }
		local len = math.sqrt((a1 - a0) ^ 2 + (b1 - b0) ^ 2)
		local ry = math.atan2(a1 - a0, b1 - b0)
		box(out, "RinkBoard", "Block", mid[1], 1.8, mid[2], 0.5, 3.6, len + 0.3, "#f7f9fb", "SmoothPlastic", { lod = "both", ry = ry, solid = true })
		box(out, "RinkCap", "Block", mid[1], 3.7, mid[2], 0.8, 0.25, len + 0.3, "#1e5aa8", "SmoothPlastic", { lod = "near", ry = ry })
		box(out, "RinkKick", "Block", mid[1], 0.5, mid[2], 0.56, 0.6, len + 0.2, "#f2c230", "SmoothPlastic", { lod = "fine", ry = ry })
	end
	for _, e in { -1, 1 } do
		board(-straight / 2, e * (r + 0.25), straight / 2, e * (r + 0.25))
	end
	for _, e in { -1, 1 } do
		local cx = e * straight / 2
		local seg = 10
		for k = 0, seg - 1 do
			local t0, t1 = k / seg, (k + 1) / seg
			local a0, a1 = -HALF_PI + t0 * math.pi, -HALF_PI + t1 * math.pi
			-- (A gap at the end's tip, to step on from the plaza.)
			if k == 4 or k == 5 then
				continue
			end
			local rr = r + 0.25
			board(cx + e * math.cos(a0) * rr, math.sin(a0) * rr, cx + e * math.cos(a1) * rr, math.sin(a1) * rr)
		end
	end
	-- Rope lights round it on short posts.
	local pts = {}
	for k = 0, 15 do
		local t = k / 16 * math.pi * 2
		local ca, sa = math.cos(t), math.sin(t)
		local a = ca * (straight / 2 + r + 3.5)
		local b = sa * (r + 3.5)
		table.insert(pts, { a, b })
		post(out, "LightPost", a, 0.3, b, 6.6, 0.3, "#1f2326", "Metal", { lod = "near" })
	end
	for k = 1, #pts do
		local p, q = pts[k], pts[k % #pts + 1]
		Kit.lights(out, { p[1], 6.7, p[2] }, { q[1], 6.7, q[2] }, 0.7, k)
	end
	return out
end

-- The village's big tree: a tall pine dressed in lights and baubles, a star on top, gifts under it,
-- in a ring of low fence.
local function treePieces(): { Piece }
	local out: { Piece } = {}
	local H = 34
	post(out, "TreeTrunk", 0, 0, 0, 8, 2.2, "#5d4037", "Wood", { lod = "both", solid = true })
	local tiers = 6
	local bulbs = { "#ffd54f", "#ff7043", "#4fc3f7", "#ef5350", "#fff8e1" }
	local balls = { "#c62828", "#f2c230", "#1e88e5", "#ffffff" }
	for k = 0, tiers - 1 do
		local t = k / tiers
		local r = 11 * (1 - t) + 1.6
		local y = 4 + t * (H - 8)
		-- Each tier a skirt of boughs sloping out and down (a ring of wedges round a core), so the
		-- tree reads as a cone of branches, not a stack of discs (Studio 2026-12-26).
		local rIn = r * 0.42
		local green = if k % 2 == 0 then "#255c35" else "#2c6a3e"
		post(out, "TreeCore", 0, y, 0, 5.4, rIn * 2, green, "Grass", { lod = "both" })
		local N = 14
		for f = 0, N - 1 do
			local a = (f + (k % 2) * 0.5) / N * math.pi * 2
			local ca, sa = math.cos(a), math.sin(a)
			local mid = (r + rIn) / 2
			box(out, "TreeBough", "Wedge", ca * mid, y + 2.7, sa * mid, 2 * r * math.tan(math.pi / N) + 0.5, 5.4, r - rIn + 0.2, if f % 3 == 0 then "#2f7244" else green, "Grass", { lod = "both", ry = math.atan2(-ca, -sa) })
			-- (Snow lying on every other bough: a soft clump on its slope, a smaller one at its tip.)
			if f % 2 == 0 then
				local hs = 1.9 + 1.1 * hash(f, k + 20)
				local rs = r - (r - rIn) * hs / 5.4
				local w = r * math.tan(math.pi / N) * (1.1 + 0.5 * hash(f, k + 40)) + 0.4
				box(out, "TreeSnow", "Ball", ca * rs, y + hs, sa * rs, w, 0.8, 1.5 + r * 0.06, SNOW, "Snow", { lod = "near", ry = math.atan2(-ca, -sa) })
				box(out, "TreeSnow", "Ball", ca * (r - 0.35), y + 0.45, sa * (r - 0.35), w * 0.75, 0.55, 1, SNOW, "Snow", { lod = "fine", ry = math.atan2(-ca, -sa) })
			end
		end
		local n = math.floor(6 + r * 1.2)
		local below = if k > 0 then 4 + (k - 1) / tiers * (H - 8) + 5.2 else -math.huge
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2 + k * 0.7
			local ca, sa = math.cos(a), math.sin(a)
			-- (Not down inside the wider tier under it.)
			if y + 1.4 + (i % 3) * 1.2 - 0.3 < below then
				continue
			end
			-- (On the boughs' slope at its height: the skirt narrows from r at its foot to rIn on top.)
			local hh = 1.4 + (i % 3) * 1.2
			local sr = r - (r - rIn) * hh / 5.4 + 0.15
			box(out, "TreeLight", "Ball", ca * sr, y + hh, sa * sr, 0.6, 0.6, 0.6, bulbs[(i + k) % #bulbs + 1], "SmoothPlastic", { lod = "fine", lamp = bulbs[(i + k) % #bulbs + 1] })
			if i % 2 == 0 then
				box(out, "Bauble", "Ball", ca * (r - 0.5), y - 0.45, sa * (r - 0.5), 1.2, 1.2, 1.2, balls[(i // 2 + k) % #balls + 1], "Glass", { lod = "near" })
			end
		end
	end
	-- Its crown: a last narrow ring of boughs closing to a point just under the star.
	local cy = 4 + (tiers - 1) / tiers * (H - 8) + 4.6
	local ch = H - 0.6 - cy
	for f = 0, 7 do
		local a = f / 8 * math.pi * 2
		local ca, sa = math.cos(a), math.sin(a)
		box(out, "TreeCrown", "Wedge", ca * 0.95, cy + ch / 2, sa * 0.95, 2 * 1.9 * math.tan(math.pi / 8) + 0.2, ch, 1.9, if f % 2 == 0 then "#2f7244" else "#2c6a3e", "Grass", { lod = "both", ry = math.atan2(-ca, -sa) })
	end
	-- The star on top, glowing.
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		box(out, "StarPoint", "Wedge", math.sin(a) * 1.1, H + 0.6 + math.cos(a) * 1.1, 0, 0.5, 2.2, 1.2, "#ffd54f", "Neon", { lod = "near", rz = -a })
	end
	box(out, "StarCore", "Ball", 0, H + 0.6, 0, 1.6, 1.6, 1.6, "#ffe082", "Neon", { lod = "both", lamp = "#ffe082" })
	-- Gifts under it.
	local gifts = { { "#c62828", "#f2c230" }, { "#1e88e5", "#ffffff" }, { "#2e7d32", "#c62828" }, { "#8e24aa", "#ffd54f" }, { "#f4f7fa", "#c62828" } }
	for i, g in gifts do
		local a = i / #gifts * math.pi * 2 + 0.4
		local s = 2 + hash(i, 9) * 1.4
		local ga, gb = math.cos(a) * 7, math.sin(a) * 7
		box(out, "Gift", "Block", ga, s / 2, gb, s, s, s, g[1], "SmoothPlastic", { lod = "near", ry = a, solid = true })
		box(out, "GiftRibbon", "Block", ga, s / 2, gb, s + 0.06, s + 0.06, 0.4, g[2], "Fabric", { lod = "fine", ry = a })
		box(out, "GiftRibbon", "Block", ga, s / 2, gb, 0.4, s + 0.06, s + 0.06, g[2], "Fabric", { lod = "fine", ry = a })
		box(out, "GiftBow", "Ball", ga, s + 0.3, gb, 0.9, 0.6, 0.9, g[2], "Fabric", { lod = "fine" })
	end
	-- A ring of low white fence round it.
	for k = 0, 19 do
		local a = k / 20 * math.pi * 2
		local p0 = { math.cos(a) * 12.5, 0, math.sin(a) * 12.5 }
		local a1 = (k + 1) / 20 * math.pi * 2
		post(out, "FencePost", p0[1], 0, p0[3], 2.6, 0.4, "#f4f1ea", "Wood", { lod = "near", solid = true })
		span(out, "FenceRail", "Block", { p0[1], 2, p0[3] }, { math.cos(a1) * 12.5, 2, math.sin(a1) * 12.5 }, 0.3, 0.3, "#f4f1ea", "Wood", { lod = "near" })
		span(out, "FenceRail", "Block", { p0[1], 1, p0[3] }, { math.cos(a1) * 12.5, 1, math.sin(a1) * 12.5 }, 0.25, 0.25, "#f4f1ea", "Wood", { lod = "fine" })
	end
	return out
end

-- The plaza's furniture: lamps round it, benches, snowmen, strings of lights across, the village's
-- map board, a cocoa cart, planters with little pines.
local function plazaThings(): { Piece }
	local out: { Piece } = {}
	local P = Town.PLAZA
	local ca, cb = (P.a0 + P.a1) / 2, (P.b0 + P.b1) / 2
	local function l(a: number, b: number): (number, number)
		return a - ca, b - cb
	end
	for _, s in { { -95, -45 }, { 0, -45 }, { 95, -45 }, { -95, 45 }, { 0, 45 }, { 95, 45 } } do
		local a, b = l(s[1], s[2])
		Town.plazaLamp(out, a, 0, b)
	end
	for _, s in { { -78, 46, math.pi }, { -40, 46, math.pi }, { 40, 46, math.pi }, { -78, -46, 0 }, { 40, -46, 0 }, { 78, -46, 0 } } do
		local a, b = l(s[1], s[2])
		Town.bench(out, a, 0, b, s[3])
		box(out, "BenchSnow", "Block", a, 2.75, b - math.cos(s[3]) * 0.85, 5, 0.25, 0.3, SNOW, "Snow", { lod = "fine", ry = s[3] })
	end
	do
		local a, b = l(-88, 2)
		Town.snowman(out, a, 0, b, HALF_PI, 1)
		local a2, b2 = l(92, -14)
		Town.snowman(out, a2, 0, b2, -HALF_PI, 2)
	end
	-- Strings of lights across the plaza on tall poles.
	for _, lb in { 42, -30 } do
		local a0, b0 = l(P.a0 + 2, lb)
		local a1, b1 = l(P.a1 - 2, lb)
		for _, p in { { a0, b0 }, { a1, b1 } } do
			post(out, "StringPole", p[1], 0, p[2], 14, 0.5, "#1f2326", "Metal", { lod = "near", solid = true })
		end
		local mid = (a0 + a1) / 2
		Kit.lights(out, { a0, 13.6, b0 }, { mid, 13.6, b0 }, 1.6, 3)
		Kit.lights(out, { mid, 13.6, b0 }, { a1, 13.6, b1 }, 1.6, 7)
	end
	post(out, "StringPole", 0 - ca + (-15), 0, 42 - cb, 14, 0.5, "#1f2326", "Metal", { lod = "near", solid = true })
	post(out, "StringPole", 0 - ca + (-15), 0, -30 - cb, 14, 0.5, "#1f2326", "Metal", { lod = "near", solid = true })
	-- The village's map board by the walk up from the road: a painted plan on each face, turned the way
	-- you're looking (what's up on it is ahead of you), with a dot for where you stand and a key.
	do
		local a, b = l(-24, -50)
		local BW, BH, BY = 13, 7, 5.6
		for _, e in { -BW / 2 - 0.4, BW / 2 + 0.4 } do
			box(out, "MapPost", "Block", a + e, 4.7, b, 0.8, 9.4, 0.8, "#5a3a22", "Wood", { lod = "near", solid = true })
		end
		box(out, "MapBoard", "Block", a, BY, b, BW, BH, 0.3, "#24452f", "Wood", { lod = "near" })
		local S = 0.0165 -- board studs to a village stud
		local MIDB = -30 -- the village b at the plan's middle
		for _, s in { -1, 1 } do
			-- (s = -1: the face you read looking along +b, the plan's right side is +a.)
			local ry = if s > 0 then math.pi else 0
			local right = -s
			local py, pa = BY - 0.55, a - right * 3
			box(out, "MapTitle", "Block", a, BY + BH / 2 - 0.75, b + s * 0.2, BW - 1, 1, 0.12, "#24452f", "Wood", { lod = "near", text = "ALPENGLOW VILLAGE", tc = "#ffe9b0", font = "LuckiestGuy", ry = ry, noFrame = true })
			box(out, "MapPlan", "Block", pa, py, b + s * 0.19, 6.2, 5.1, 0.1, "#dfe9ee", "SmoothPlastic", { lod = "near" })
			local function mark(n: string, ma: number, mb: number, w: number, h: number, c: string, up: number, shape: string?)
				box(out, n, shape or "Block", pa + ma * S, py - s * (mb - MIDB) * S, b + s * (0.24 + up), w * S, h * S, 0.06, c, "SmoothPlastic", { lod = "near" })
			end
			mark("MapRoad", 0, -88, 370, 26, "#7d838a", 0)
			mark("MapPlaza", 0, 0, 210, 110, "#c9c2b6", 0)
			mark("MapPark", (Town.PARK.a0 + Town.PARK.a1) / 2, (Town.PARK.b0 + Town.PARK.b1) / 2, 100, 40, "#7d838a", 0)
			mark("MapRink", Town.RINK.a, Town.RINK.b, Town.RINK.len, Town.RINK.wid, "#58b6e0", 0.03)
			mark("MapTree", Town.TREE.a, Town.TREE.b, 24, 24, "#2f7244", 0.03)
			local key = { { "CAFE", "#e8a33d" }, { "SKI RENTALS", "#3f7fc4" }, { "TICKET HALL", "#c0392b" }, { "GEAR SHOP", "#3f9d5a" }, { "BAKERY", "#d9779a" }, { "INN", "#8e5bb5" } }
			for i, shop in Town.SHOPS do
				local across = shop.ia ~= 0
				mark("MapShop", shop.a + shop.ia * 15, shop.b + shop.ib * 15, if across then 30 else shop.w, if across then shop.w else 30, key[i][2], 0.03)
				local ky = BY + 1.62 - (i - 1) * 0.7
				box(out, "MapKey", "Block", a + right * 0.75, ky, b + s * 0.2, 0.42, 0.42, 0.12, key[i][2], "SmoothPlastic", { lod = "near" })
				box(out, "MapKeyName", "Block", a + right * 3.65, ky, b + s * 0.2, 4.9, 0.62, 0.12, "#24452f", "Wood", { lod = "near", text = key[i][1], tc = "#fff4e0", font = "LuckiestGuy", ry = ry, noFrame = true })
			end
			-- You are here.
			mark("MapHere", -24, -50, 20, 20, "#ff3b30", 0.06)
			box(out, "MapKey", "Block", a + right * 0.75, BY + 1.62 - 6 * 0.7, b + s * 0.2, 0.42, 0.42, 0.12, "#ff3b30", "SmoothPlastic", { lod = "near" })
			box(out, "MapKeyName", "Block", a + right * 3.65, BY + 1.62 - 6 * 0.7, b + s * 0.2, 4.9, 0.62, 0.12, "#24452f", "Wood", { lod = "near", text = "YOU ARE HERE", tc = "#fff4e0", font = "LuckiestGuy", ry = ry, noFrame = true })
		end
		box(out, "MapRoof", "Wedge", a, 9.95, b - 0.8, BW + 2.6, 1.3, 1.6, "#5a3a22", "WoodPlanks", { lod = "near" })
		box(out, "MapRoof", "Wedge", a, 9.95, b + 0.8, BW + 2.6, 1.3, 1.6, "#5a3a22", "WoodPlanks", { lod = "near", ry = math.pi })
		box(out, "MapRoofSnow", "Block", a, 10.7, b, BW + 2.4, 0.35, 1.4, SNOW, "Snow", { lod = "fine" })
	end
	-- A hot cocoa cart by the rink: a red wooden cart with a striped roof, mugs and a big pot.
	do
		local a, b = l(42, -22)
		box(out, "CartBody", "Block", a, 2.6, b, 7, 3.2, 3.6, "#b71c1c", "WoodPlanks", { lod = "near", solid = true })
		box(out, "CartTop", "Block", a, 4.3, b, 7.4, 0.3, 4, "#6d4c41", "Wood", { lod = "near" })
		for _, e in { -1, 1 } do
			box(out, "CartWheel", "Cylinder", a + e * 2.6, 1.2, b + 2, 0.4, 2.4, 2.4, "#4e342e", "Wood", { lod = "near" })
			post(out, "CartPole", a + e * 3.3, 4.4, b - 1.6, 4.4, 0.3, "#f4f1ea", "Wood", { lod = "fine" })
			post(out, "CartPole", a + e * 3.3, 4.4, b + 1.6, 4.4, 0.3, "#f4f1ea", "Wood", { lod = "fine" })
		end
		for k = 0, 5 do
			box(out, "CartAwning", "Block", a - 3.1 + k * 1.24, 9, b, 1.24, 0.3, 4.6, if k % 2 == 0 then "#c62828" else "#fff8e7", "Fabric", { lod = "near" })
		end
		box(out, "CartSign", "Block", a, 3, b - 1.85, 5.6, 1.6, 0.2, "#5a2d1a", "Wood", { lod = "near", text = "HOT COCOA", tc = "#fff4e0", font = "LuckiestGuy" })
		box(out, "CocoaPot", "Cylinder", a - 1.6, 5.2, b, 1.6, 1.8, 1.8, "#9e9e9e", "Metal", { lod = "near", rz = HALF_PI })
		for k = 0, 3 do
			box(out, "Mug", "Cylinder", a + 0.6 + k * 0.9, 4.85, b - 0.8, 0.8, 0.6, 0.6, if k % 2 == 0 then "#f4f1ea" else "#c62828", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
		end
		box(out, "Marshmallows", "Block", a + 1.9, 4.7, b + 0.7, 1.6, 0.5, 1, "#fff8e7", "SmoothPlastic", { lod = "fine" })
	end
	-- Planters with little pines at the plaza's corners.
	for _, s in { { -100, -50 }, { 100, -50 }, { -100, 50 }, { 100, 50 } } do
		local a, b = l(s[1], s[2])
		box(out, "Planter", "Block", a, 1.1, b, 4.4, 2.2, 4.4, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
		box(out, "PlanterSnow", "Block", a, 2.3, b, 4, 0.25, 4, SNOW, "Snow", { lod = "fine" })
		smallPine(out, a, 2.2, b, 7)
	end
	return out
end

-- ---- Peak Fuel ---------------------------------------------------------------------------------

-- A fuel pump: a slim cabinet in the station's red with a lit display, a hose and nozzle each side.
local function pump(out: { Piece }, a: number, y0: number, b: number, num: number)
	box(out, "PumpPlinth", "Block", a, y0 + 0.3, b, 3, 0.6, 2, "#d8d4cc", "Concrete", { lod = "near", solid = true })
	box(out, "Pump", "Block", a, y0 + 3.6, b, 2.4, 6, 1.4, "#d7263d", "SmoothPlastic", { lod = "both", solid = true })
	box(out, "PumpTop", "Block", a, y0 + 6.9, b, 2.6, 0.6, 1.6, "#f4f1ea", "SmoothPlastic", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "PumpDisplay", "Block", a, y0 + 5.3, b + s * 0.72, 1.8, 1.1, 0.06, "#0d1b2a", "SmoothPlastic", { lod = "near" })
		box(out, "PumpDigits", "Block", a, y0 + 5.35, b + s * 0.76, 1.4, 0.4, 0.04, "#7cf2a0", "Neon", { lod = "fine" })
		box(out, "PumpNumber", "Block", a, y0 + 6.2, b + s * 0.74, 1.1, 0.8, 0.06, "#f4f1ea", "SmoothPlastic", { lod = "fine", text = tostring(num), tc = "#d7263d", font = "LuckiestGuy", ry = if s > 0 then math.pi else 0 })
		box(out, "Nozzle", "Block", a + s * 1.3, y0 + 3.6, b, 0.4, 1.2, 0.5, "#1b1b1b", "SmoothPlastic", { lod = "fine" })
		span(out, "Hose", "Block", { a + s * 1.25, y0 + 3, b }, { a + s * 1.6, y0 + 1.4, b }, 0.2, 0.2, "#1b1b1b", "Rubber", { lod = "fine" })
	end
end

-- The canopy over the pumps: four steel columns, a deep fascia in red and white with the name, snow
-- on its roof, lights under it; two pump islands.
local function canopyPieces(): { Piece }
	local out: { Piece } = {}
	local CW, CD, CH = 44, 26, 15
	for _, sa in { -1, 1 } do
		for _, sb in { -1, 1 } do
			box(out, "CanopyColumn", "Block", sa * (CW / 2 - 4), CH / 2, sb * (CD / 2 - 5), 1.4, CH, 1.4, "#e6e6e6", "Metal", { lod = "both", solid = true })
			box(out, "ColumnGuard", "Cylinder", sa * (CW / 2 - 4), 1.5, sb * (CD / 2 - 5), 3, 2.2, 2.2, "#f2c230", "SmoothPlastic", { lod = "near", rz = HALF_PI })
		end
	end
	box(out, "CanopyRoof", "Block", 0, CH + 1.2, 0, CW, 2.4, CD, "#f4f1ea", "SmoothPlastic", { lod = "both", solid = true })
	box(out, "CanopySnow", "Block", 0, CH + 2.7, 0, CW - 0.6, 0.7, CD - 0.6, SNOW, "Snow", { lod = "both" })
	for _, s in { -1, 1 } do
		box(out, "CanopyBand", "Block", 0, CH + 0.6, s * (CD / 2 + 0.05), CW + 0.1, 1, 0.1, "#d7263d", "SmoothPlastic", { lod = "near" })
		box(out, "CanopyName", "Block", 0, CH + 1.4, s * (CD / 2 + 0.12), 22, 2.2, 0.1, "#d7263d", "SmoothPlastic", { lod = "near", text = "PEAK FUEL", tc = "#ffffff", font = "LuckiestGuy", ry = if s > 0 then math.pi else 0, noFrame = true })
		box(out, "CanopyBand", "Block", s * (CW / 2 + 0.05), CH + 0.6, 0, 0.1, 1, CD + 0.1, "#d7263d", "SmoothPlastic", { lod = "near" })
		-- Icicles along the front and back.
		for k = 0, 13 do
			local ia = -CW / 2 + 1.5 + k * (CW - 3) / 13
			box(out, "Icicle", "Wedge", ia, CH - 0.5 - hash(k, s + 3) * 0.6, s * (CD / 2 - 0.1), 0.3, 1 + hash(k, s + 4) * 1.2, 0.3, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
		end
	end
	for k = 0, 3 do
		-- (Not named a lamp: client/Reflections would hang its own lights there, white on the pale paving.)
		box(out, "CanopyPanel", "Block", -CW / 2 + 6 + k * (CW - 12) / 3, CH - 0.1, 0, 5, 0.2, 2, "#fff8e1", "Neon", { lod = "near", lamp = "#fff3d0" })
	end
	-- The pump islands: kerbed, a pump at each end, a bin and a squeegee bucket in the middle.
	for _, sa in { -1, 1 } do
		local ia = sa * 9
		box(out, "Island", "Block", ia, 0.4, 0, 4, 0.8, 18, "#d8d4cc", "Concrete", { lod = "both", solid = true })
		box(out, "IslandKerb", "Block", ia, 0.45, 0, 4.3, 0.6, 18.3, "#f2c230", "SmoothPlastic", { lod = "fine" })
		pump(out, ia, 0.8, -5, if sa < 0 then 1 else 3)
		pump(out, ia, 0.8, 5, if sa < 0 then 2 else 4)
		box(out, "Bin", "Cylinder", ia, 2.2, 0, 2.6, 1.4, 1.4, "#2f6b3a", "SmoothPlastic", { lod = "near", rz = HALF_PI })
		box(out, "Bucket", "Cylinder", ia + 1, 1.5, 1.4, 1.2, 1.1, 1.1, "#1e88e5", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
	end
	return out
end

-- The mini mart behind the pumps: a small chalet (shared/Interiors "gasshop" inside), firewood and
-- sledges out front, a propane cage, an air pump.
local function martPieces(): { Piece }
	local out: { Piece } = {}
	local shop: Shop = { key = "fuel", a = 0, b = 0, ia = 0, ib = -1, w = Town.FUEL.martW, kind = "gasshop", name = "PEAK FUEL", sub = "MART", storeys = 1, wall = "#f2ece2", timber = "#7a4e2e", trim = "#f8f2e8", shutter = "#d7263d", roof = "#4d4a48", sign = "#d7263d", tc = "#ffffff" }
	chalet(out, shop, 7)
	local W = shop.w
	-- Firewood stacked under a little roof by the door, an axe in the block.
	local fa = -W / 2 + 6
	for row = 0, 3 do
		for k = 0, 6 do
			box(out, "Log", "Cylinder", fa - 3 + k * 1, 0.5 + row * 0.95, -4.4, 2.8, 0.95, 0.95, if (k + row) % 3 == 0 then "#8d6e4f" else "#a0805e", "Wood", { lod = if row < 2 then "near" else "fine", ry = HALF_PI })
		end
	end
	box(out, "WoodRoof", "Block", fa, 4.6, -4.4, 8.4, 0.3, 3.6, "#5a3a22", "WoodPlanks", { lod = "near", rx = 0.12 })
	box(out, "WoodRoofSnow", "Block", fa, 4.95, -4.4, 8, 0.3, 3.2, SNOW, "Snow", { lod = "fine", rx = 0.12 })
	box(out, "WoodSign", "Block", fa, 5.9, -6.25, 5, 1.2, 0.2, "#5a3a22", "Wood", { lod = "near", text = "FIREWOOD", tc = "#fff4e0", font = "LuckiestGuy" })
	-- Sledges leaning on the wall.
	for k = 0, 2 do
		local sa = W / 2 - 4 - k * 2.6
		box(out, "Sledge", "Block", sa, 2.4, -1.6, 2, 4.6, 0.3, if k == 1 then "#1e88e5" else "#c62828", "SmoothPlastic", { lod = "near", rx = 0.25 })
		box(out, "SledgeRunner", "Block", sa - 0.8, 2.4, -1.85, 0.2, 4.8, 0.2, "#5a3a22", "Wood", { lod = "fine", rx = 0.25 })
		box(out, "SledgeRunner", "Block", sa + 0.8, 2.4, -1.85, 0.2, 4.8, 0.2, "#5a3a22", "Wood", { lod = "fine", rx = 0.25 })
	end
	-- A propane cage at the side.
	local pa = W / 2 + 4
	box(out, "Cage", "Block", pa, 3, 6, 4.4, 6, 3, "#9e9e9e", "DiamondPlate", { lod = "near", t = 0.55, solid = true })
	for k = 0, 2 do
		post(out, "Propane", pa - 1.3 + k * 1.3, 0.2, 6, 3.2, 1.1, "#f4f1ea", "Metal", { lod = "fine" })
	end
	box(out, "CageSign", "Block", pa, 6.6, 4.4, 3.6, 1, 0.15, "#d7263d", "SmoothPlastic", { lod = "fine", text = "PROPANE", tc = "#ffffff", font = "LuckiestGuy" })
	-- An air and water machine.
	box(out, "AirPump", "Block", -W / 2 - 4, 2.4, 0, 1.8, 4.8, 1.4, "#1e88e5", "SmoothPlastic", { lod = "near", solid = true })
	box(out, "AirSign", "Block", -W / 2 - 4, 4.2, -0.75, 1.6, 0.9, 0.08, "#0d3b66", "SmoothPlastic", { lod = "fine", text = "AIR", tc = "#ffffff", font = "LuckiestGuy" })
	return out
end

-- The tall sign by the road: PEAK FUEL with its snowy mountain, the prices under it.
local function pylonPieces(): { Piece }
	local out: { Piece } = {}
	for _, e in { -3.4, 3.4 } do
		box(out, "PylonLeg", "Block", e, 9, 0, 1.2, 18, 1, "#5b5d61", "Metal", { lod = "both", solid = true })
	end
	box(out, "PylonBase", "Block", 0, 1, 0, 9.6, 2, 2.4, "#8d8f94", "Cobblestone", { lod = "near", solid = true })
	box(out, "PylonBoard", "Block", 0, 15.2, 0, 9.4, 6.4, 1.2, "#d7263d", "SmoothPlastic", { lod = "both" })
	for _, s in { -1, 1 } do
		-- The mountain logo: a grey peak with a white snowcap, on both faces.
		box(out, "LogoPeak", "Wedge", -1.1, 16.4, s * 0.66, 0.08, 3, 2.4, "#5b6b7a", "SmoothPlastic", { lod = "near", ry = if s > 0 then HALF_PI else -HALF_PI })
		box(out, "LogoPeak", "Wedge", 1.1, 16.4, s * 0.66, 0.08, 3, 2.4, "#5b6b7a", "SmoothPlastic", { lod = "near", ry = if s > 0 then -HALF_PI else HALF_PI })
		box(out, "PylonName", "Block", 0, 13.6, s * 0.66, 8.6, 2.4, 0.08, "#d7263d", "SmoothPlastic", { lod = "near", text = "PEAK FUEL", tc = "#ffffff", font = "LuckiestGuy", ry = if s > 0 then math.pi else 0, noFrame = true })
		box(out, "PriceBoard", "Block", 0, 9.8, s * 0.66, 8.4, 2.6, 0.08, "#1b2f44", "SmoothPlastic", { lod = "near", text = "OPEN ALL WINTER", tc = "#ffffff", font = "LuckiestGuy", ry = if s > 0 then math.pi else 0, noFrame = true })
	end
	box(out, "PylonCap", "Block", 0, 18.6, 0, 10, 0.5, 1.8, "#3e4044", "Metal", { lod = "near" })
	box(out, "PylonSnow", "Block", 0, 19, 0, 9.8, 0.4, 1.6, SNOW, "Snow", { lod = "fine" })
	box(out, "PriceFrame", "Block", 0, 9.8, 0, 8.8, 3, 1.1, "#3e4044", "Metal", { lod = "near" })
	return out
end

-- ---- The car park --------------------------------------------------------------------------------

local function parkPieces(): { Piece }
	local out: { Piece } = {}
	local P = Town.PARK
	local w, d = P.a1 - P.a0, P.b1 - P.b0
	-- (Frame: the car park's middle, +z along +b.)
	local na, nb = 3, 2
	for i = 0, na - 1 do
		for j = 0, nb - 1 do
			box(out, "Tarmac", "Block", -w / 2 + (i + 0.5) * w / na, -0.3, -d / 2 + (j + 0.5) * d / nb, w / na + 0.02, 1, d / nb + 0.02, "#7d838a", "Asphalt", { lod = "both", solid = true })
		end
	end
	-- Two rows of bays facing a middle aisle, their lines.
	local bays = math.floor((w - 8) / 10)
	for row = 0, 1 do
		local bb = if row == 0 then -d / 2 + 9 else d / 2 - 9
		for k = 0, bays do
			local la = -w / 2 + 4 + k * 10
			box(out, "BayLine", "Block", la, 0.22, bb, 0.5, 0.06, 15, "#f2eee4", "SmoothPlastic", { lod = "near" })
		end
	end
	-- Snow ploughed into banks round its edges, lamps, a pay machine, its sign.
	Town.snowBank(out, 0, 0, -d / 2 - 3, w - 10, HALF_PI, 4)
	Town.snowBank(out, -w / 2 - 3, 0, 0, d - 10, 0, 5)
	Town.snowBank(out, w / 2 + 3, 0, 0, d - 10, 0, 6)
	for _, s in { { -w / 2 + 2, 0 }, { w / 2 - 2, 0 } } do
		Kit.lamp(out, s[1], 0.2, s[2], if s[1] < 0 then HALF_PI else -HALF_PI)
	end
	box(out, "PayMachine", "Block", -w / 2 + 6, 2.6, d / 2 - 2, 1.8, 5.2, 1.4, "#1f4e79", "SmoothPlastic", { lod = "near", solid = true })
	box(out, "PayScreen", "Block", -w / 2 + 6, 3.9, d / 2 - 2.72, 1.2, 0.9, 0.06, "#7cc6f2", "Neon", { lod = "fine" })
	box(out, "PayFree", "Block", -w / 2 + 6, 2.8, d / 2 - 2.74, 1.4, 0.7, 0.06, "#0d2c47", "SmoothPlastic", { lod = "fine", text = "FREE", tc = "#ffffff", font = "LuckiestGuy" })
	post(out, "ParkSignPost", -w / 2 + 10, 0, d / 2 + 1, 8, 0.4, "#5b5d61", "Metal", { lod = "near" })
	box(out, "ParkSign", "Block", -w / 2 + 10, 8.6, d / 2 + 1, 3.4, 3.4, 0.25, "#1e5aa8", "SmoothPlastic", { lod = "near", text = "P", tc = "#ffffff", font = "LuckiestGuy", ry = math.pi, both = true })
	return out
end

-- ---- The pass ------------------------------------------------------------------------------------

-- The welcome arch over the pass at the village's edge: two log towers on stone feet, a timber
-- beam with the resort's name on both faces, pine boughs and lanterns, snow along its top.
local ARCH_HALF = Landscape.SHOULDER + 5
local function archPieces(): { Piece }
	local out: { Piece } = {}
	local H = 22
	for _, sx in { -1, 1 } do
		local a = sx * ARCH_HALF
		box(out, "ArchFoot", "Block", a, 2, 0, 4.4, 4, 4.4, "#8d8f94", "Cobblestone", { lod = "both", solid = true })
		box(out, "ArchFootSnow", "Block", a, 4.15, 0, 4.6, 0.3, 4.6, SNOW, "Snow", { lod = "fine" })
		for _, e in { -1, 1 } do
			post(out, "ArchLog", a + e * 0.9, 4, 0, H - 4, 1.5, "#7a4e2e", "Wood", { lod = "both", solid = true })
		end
		box(out, "ArchLantern", "Block", a, H - 6, -1.4, 1, 1.6, 1, "#ffe9b8", "SmoothPlastic", { lod = "near", lamp = "#ffd890" })
		box(out, "ArchLanternCage", "Block", a, H - 6, -1.4, 1.2, 1.9, 1.2, "#22262b", "Metal", { lod = "near", t = 0.4 })
		box(out, "ArchLantern", "Block", a, H - 6, 1.4, 1, 1.6, 1, "#ffe9b8", "SmoothPlastic", { lod = "near", lamp = "#ffd890" })
		span(out, "ArchBrace", "Block", { a, H - 7, 0 }, { a - sx * 4, H - 2.6, 0 }, 0.8, 0.8, "#6b4428", "Wood", { lod = "near" })
	end
	box(out, "ArchBeam", "Block", 0, H - 1.6, 0, ARCH_HALF * 2 + 6, 2.2, 2.2, "#6b4428", "Wood", { lod = "both" })
	box(out, "ArchRoof", "Wedge", 0, H + 0.6, -0.9, ARCH_HALF * 2 + 7, 2, 1.8, "#4d3f38", "WoodPlanks", { lod = "near" })
	box(out, "ArchRoof", "Wedge", 0, H + 0.6, 0.9, ARCH_HALF * 2 + 7, 2, 1.8, "#4d3f38", "WoodPlanks", { lod = "near", ry = math.pi })
	box(out, "ArchSnow", "Cylinder", 0, H + 1.7, 0, ARCH_HALF * 2 + 6.4, 1.3, 1.3, SNOW, "Snow", { lod = "near" })
	for _, s in { -1, 1 } do
		box(out, "ArchSign", "Block", 0, H - 5.2, s * 0.4, ARCH_HALF * 2 - 6, 4.4, 0.3, "#24452f", "Wood", { lod = "near", text = if s < 0 then "SNOWCREST PEAKS" else "BACK TO THE FARMS", tc = "#ffe9b0", font = "LuckiestGuy", ry = if s > 0 then math.pi else 0 })
		box(out, "ArchSubSign", "Block", 0, H - 8.4, s * 0.4, 18, 1.8, 0.3, "#6b4428", "Wood", { lod = "near", text = if s < 0 then "ALPENGLOW VILLAGE" else "DOWN WHITEPINE PASS", tc = "#fff4e0", font = "LuckiestGuy", ry = if s > 0 then math.pi else 0 })
		for k = 0, 9 do
			local a = -ARCH_HALF + 2 + k * (ARCH_HALF * 2 - 4) / 9
			box(out, "Bough", "Ball", a, H - 2.8, s * 1.3, 2.6, 1.4, 1.2, if k % 2 == 0 then "#2f5e3c" else "#3a6e46", "Grass", { lod = "fine" })
		end
	end
	for _, e in { -5, 5 } do
		span(out, "SignChain", "Block", { e, H - 2.7, 0 }, { e, H - 3, 0 }, 0.15, 0.15, "#22262b", "Metal", { lod = "fine" })
	end
	return out
end
Town.ARCH_HALF = ARCH_HALF

-- A fingerpost at the crossroads: a timber post, arms pointing each way, snow on its cap.
-- arms: { text, angle (the way it points, about up, in the spot's frame) }.
local function fingerpost(arms: { { any } }): { Piece }
	local out: { Piece } = {}
	post(out, "FingerPost", 0, -0.5, 0, 12.5, 0.9, "#6b4428", "Wood", { lod = "both", solid = true })
	box(out, "FingerCap", "Wedge", 0, 12.3, 0, 1.4, 0.8, 1.4, "#4d3f38", "WoodPlanks", { lod = "near" })
	box(out, "FingerCapSnow", "Ball", 0, 12.8, 0, 1.4, 0.5, 1.4, SNOW, "Snow", { lod = "fine" })
	for i, arm in arms do
		local text, ang = arm[1] :: string, arm[2] :: number
		local y = 11 - (i - 1) * 2.1
		local len = 4 + #text * 0.78
		local ca, sa = math.sin(ang), math.cos(ang)
		-- (The arm's board runs out along ang from the post, its words on both faces.)
		-- (Its board's long side along ry = ang - 90 degrees: local +x then points along ang.)
		box(out, "FingerArm", "Block", ca * (len / 2 + 0.4), y, sa * (len / 2 + 0.4), len, 1.6, 0.3, "#24452f", "Wood", { lod = "near", ry = ang - HALF_PI, text = text, tc = "#ffe9b0", font = "LuckiestGuy", both = true })
		-- (The arrow's point: a square of the same board on its corner, half of it past the arm's end.)
		box(out, "FingerTip", "Block", ca * (len + 0.4), y, sa * (len + 0.4), 1.12, 1.12, 0.26, "#24452f", "Wood", { lod = "near", ry = ang - HALF_PI, rz = math.pi / 4 })
		box(out, "FingerSnow", "Block", ca * (len / 2 + 0.4), y + 0.88, sa * (len / 2 + 0.4), len, 0.16, 0.34, SNOW, "Snow", { lod = "fine", ry = ang - HALF_PI })
	end
	return out
end

Town.fingerpost = fingerpost

-- The avalanche gallery over the pass in the gorge, just short of the world's corner: a concrete roof on a
-- mountain's side and columns on the other, its portals lettered, lamps inside, snow over it.
Town.GALLERY = Landscape.SNOW_GALLERY
-- The snow banked against the mountain behind the gallery, level with the snow on its roof (y =
-- top) where they meet, and running down to the gorge's floor past each portal, held off the road
-- by a concrete wing wall. (Parts, not Terrain: see Landscape.SNOW_GALLERY.)
local function galleryBank(out: { Piece }, len: number, WD: number, top: number)
	local EDGE = -WD - 0.5 -- the bank's road side: against the roof's snow, inside the walls
	local ACROSS = 54 -- from there into the mountain's side
	local UP, FALL = 0.1, 0.42 -- how steeply it rises to the mountain, and falls past the portals
	local THICK = 2.2
	-- A block whose top lies on the bank from (u0, v0) for `run` studs along the way it falls.
	local function slab(v0: number, run: number, fall: number, dir: number)
		local a, b = -UP, -fall * dir -- the top's slopes along +u and +v
		local n = math.sqrt(1 + a * a + b * b)
		local rz, rx = math.atan(a), -math.asin(b / n)
		local w, d = ACROSS / math.cos(rz), run / math.cos(rx)
		-- (Its road-side edge at v0's end is EDGE; a tilted block's other end lies a little uphill.)
		local lean = math.sin(rz) * math.sin(rx) * d / 2 * dir
		local u = EDGE - ACROSS / 2 + lean
		local v = v0 + dir * run / 2
		local y = top + (u - EDGE) * a + dir * run / 2 * b
		box(out, "GalleryBank", "Block", u + a / n * THICK / 2, y - THICK / n / 2, v + b / n * THICK / 2, w, THICK, d, SNOW, "Snow", { lod = "both", rz = rz, rx = rx, solid = true })
	end
	slab(-len / 2, len, 0, 1)
	local WING = 42 -- the wing walls' length: to where the bank's edge meets the ground
	local TALL = WING * FALL
	for _, s in { -1, 1 } do
		slab(s * len / 2, 66, FALL, s)
		local v = s * (len / 2 + WING / 2)
		local ry = if s < 0 then 0 else math.pi
		box(out, "GalleryWing", "Block", -WD - 1.2, -1.7, v, 2.4, 4, WING, "#b9bbbe", "Concrete", { lod = "both", solid = true })
		box(out, "GalleryWing", "Wedge", -WD - 1.2, 0.3 + TALL / 2, v, 2.4, TALL, WING, "#b9bbbe", "Concrete", { lod = "both", solid = true, ry = ry })
		-- Its coping and the snow lying on it, down to a square pier that ends the wall.
		local PIER = 2.4
		local pitch = math.atan(FALL)
		local run = (WING - PIER) / math.cos(pitch)
		local cv = s * (len / 2 + (WING - PIER) / 2)
		local cy = 0.3 + (WING + PIER) / 2 * FALL
		box(out, "GalleryCoping", "Block", -WD - 1.1, cy + 0.2, cv, 3, 0.7, run, "#d8d4cc", "Concrete", { lod = "near", rx = s * pitch })
		box(out, "GalleryCopingSnow", "Block", -WD - 1.1, cy + 0.65, cv, 2.6, 0.5, run, SNOW, "Snow", { lod = "near", rx = s * pitch })
		local pv = s * (len / 2 + WING - PIER / 2 + 0.3)
		box(out, "GalleryPier", "Block", -WD - 1.1, -0.2, pv, 3.4, 6.4, PIER + 0.8, "#b9bbbe", "Concrete", { lod = "both", solid = true })
		box(out, "GalleryPierCap", "Block", -WD - 1.1, 3.25, pv, 3.9, 0.5, PIER + 1.3, "#d8d4cc", "Concrete", { lod = "near" })
		box(out, "GalleryPierSnow", "Block", -WD - 1.1, 3.7, pv, 3.5, 0.4, PIER + 0.9, SNOW, "Snow", { lod = "near" })
	end
end
local function galleryPieces(len: number, climb: number): { Piece } -- (climb: how much its far end's road lies higher)
	local out: { Piece } = {}
	local WD = Landscape.SHOULDER + 2.5 -- from the road's middle to the inside of the wall / columns
	local H = 14
	local CONC = "#b9bbbe"
	-- (Frame: the gallery's middle on the road, +z along the road, +x across.)
	box(out, "GalleryWall", "Block", -WD - 1.2, H / 2 - 1.5, 0, 2.4, H + 3, len, CONC, "Concrete", { lod = "both", solid = true })
	box(out, "GalleryRoof", "Block", 0, H + 0.9, 0, WD * 2 + 5, 1.8, len, CONC, "Concrete", { lod = "both", solid = true })
	box(out, "GallerySnow", "Block", 0.8, H + 2.2, 0, WD * 2 + 2.6, 0.9, len - 0.6, SNOW, "Snow", { lod = "both" })
	galleryBank(out, len, WD, H + 2.65)
	local n = math.floor(len / 10)
	for k = 0, n do
		local z = -len / 2 + k * len / n
		box(out, "GalleryColumn", "Block", WD + 1, H / 2 - 1.5, z, 1.8, H + 3, 1.8, CONC, "Concrete", { lod = "both", solid = true })
		box(out, "GalleryHaunch", "Wedge", WD - 0.3, H - 1, z, 1.8, 2, 2.4, CONC, "Concrete", { lod = "near", ry = HALF_PI, rx = math.pi })
		if k < n then
			box(out, "GalleryLamp", "Block", -WD + 0.1, H - 1.5, z + len / n / 2, 0.4, 0.6, 2.4, "#fff3d0", "Neon", { lod = "near", lamp = "#ffe7b0" })
		end
	end
	-- Hazard stripes on the columns' feet, a kerb along the wall.
	for k = 0, n do
		local z = -len / 2 + k * len / n
		box(out, "ColumnStripe", "Block", WD + 1, 1.2, z, 1.9, 2.4, 1.9, "#f2c230", "SmoothPlastic", { lod = "fine" })
	end
	-- (Climbing with the road, or it sank out of sight halfway through.)
	box(out, "GalleryKerb", "Block", -WD + 0.4, 0.4 + climb / 2, 0, 0.8, 0.8, len, "#d8d4cc", "Concrete", { lod = "near", rx = -math.atan2(climb, len) })
	for _, s in { -1, 1 } do
		box(out, "PortalBand", "Block", 0, H + 0.9, s * (len / 2 + 0.1), WD * 2 + 5.2, 1.9, 0.2, "#f2c230", "SmoothPlastic", { lod = "near" })
		box(out, "PortalSign", "Block", -1, H - 1.2, s * (len / 2 + 0.2), 16, 2, 0.25, "#24452f", "Wood", { lod = "near", text = "WHITEPINE PASS", tc = "#ffe9b0", font = "LuckiestGuy", both = true, ry = if s < 0 then 0 else math.pi })
		-- Icicles along the portal's lip. (None across the sign: from inside they hung in front of its
		-- letters, which read as smeared.)
		for k = 0, 11 do
			local x = -WD + k * (WD * 2 + 2) / 11
			if math.abs(x + 1) < 8.6 then
				continue
			end
			box(out, "Icicle", "Wedge", x, H - 0.4 - hash(k, s + 8) * 0.8, s * (len / 2 - 0.2), 0.3, 1.2 + hash(k, s + 9) * 1.4, 0.3, ICICLE, "Ice", { lod = "fine", rx = math.pi, t = 0.2 })
		end
	end
	return out
end

-- ---- Road paint, snow poles and guard rails -----------------------------------------------------

-- The pass and the village road painted as the Sundown Gap's (shared/DesertTown): a dashed yellow
-- middle line, a solid white line along each edge, laid on the asphalt.
local PAINT_RUN = 12
local PAINT_UP = 0.25
local PAINT_EDGE = Landscape.ROAD_HALF - 1.4
Town.PAINT_EDGE = PAINT_EDGE
local function groundOf(x: number, z: number): number
	if math.max(x, -z) > Landscape.REACH then
		return Snow.sample(x, z).h
	end
	return Landscape.sample(x, z).h
end
Town.groundOf = groundOf
local function nearestOf(roads: { { { number } } }, x: number, z: number): number
	local best = math.huge
	for _, r in roads do
		for i = 1, #r - 1 do
			local a, b = r[i], r[i + 1]
			if math.abs(a[1] - x) < 60 and math.abs(a[2] - z) < 60 then
				local dx, dz = b[1] - a[1], b[2] - a[2]
				local len2 = dx * dx + dz * dz
				local t = if len2 > 0 then math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / len2, 0, 1) else 0
				local px, pz = a[1] + dx * t - x, a[2] + dz * t - z
				best = math.min(best, math.sqrt(px * px + pz * pz))
			end
		end
	end
	return best
end
-- Through the gorge the asphalt is parts too, a hair over the Terrain's: between its walls Roblox's
-- coarse drawing of the Terrain turns the road to snow (Studio, 2026-12-28), and a part is always
-- drawn as it is.
local DECK_UP = 0.12
local DECK_FROM, DECK_TO = 8200, 9150 -- in the resort's v
local function decked(p: { number }): boolean
	local u, v = Snow.frame(p[1], p[2])
	return v >= DECK_FROM and v <= DECK_TO and math.abs(u) < 200
end
local function paintRoad(out: { Spot }, pts: { { number } }, first: number, last: number, others: { { { number } } })
	local i0 = first
	while i0 < last do
		local i1 = math.min(i0 + PAINT_RUN, last)
		local a, b = pts[i0], pts[i1]
		local ox, oz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local oy = math.min(a[3], b[3])
		local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local from, to = i0, i1
		table.insert(out, { x = ox, y = oy + SINK, z = oz, yaw = yaw, kind = "roadpaint", make = function()
			local list: { Piece } = {}
			for k = from, to - 1 do
				local p, q = pts[k], pts[k + 1]
				local dx, dz, dy = q[1] - p[1], q[2] - p[2], q[3] - p[3]
				local len = math.sqrt(dx * dx + dz * dz)
				-- The road's side at one of its points, square to the way through it: consecutive
				-- pieces of a line meet there, round the outside of a bend too.
				local function sideAt(i: number): (number, number)
					local e, f = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
					local ex, ez = f[1] - e[1], f[2] - e[2]
					local el = math.sqrt(ex * ex + ez * ez)
					return ez / el, -ex / el
				end
				local sx0, sz0 = sideAt(k)
				local sx1, sz1 = sideAt(k + 1)
				local function line(n: string, off: number, w: number, c: string, clear: number)
					local x0, z0 = p[1] + sx0 * off, p[2] + sz0 * off
					local x1, z1 = q[1] + sx1 * off, q[2] + sz1 * off
					local gx, gz = (x0 + x1) / 2, (z0 + z1) / 2
					local run = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
					local ry = math.atan2(x1 - x0, z1 - z0) - yaw
					local rx = -math.atan2(dy, run)
					if #others > 0 and nearestOf(others, gx, gz) < clear then
						return
					end
					local wx, wz = gx - ox, gz - oz
					local lu, lv = wx * cy - wz * sy, wx * sy + wz * cy
					local g = groundOf(gx, gz)
					local y = g + PAINT_UP - 0.2 - oy
					box(list, n, "Block", lu, y, lv, w, 0.4, run + 0.3, c, "SmoothPlastic", { lod = "near", ry = ry, rx = rx })
				end
				if decked(p) and decked(q) then
					-- (Middle to middle of the stretch, as long as its outer side on a bend.)
					local mx, mz = (p[1] + q[1]) / 2 - ox, (p[2] + q[2]) / 2 - oz
					local ry = math.atan2(dx, dz) - yaw
					local g0, g1 = groundOf(p[1], p[2]), groundOf(q[1], q[2])
					local turn = math.abs(sx0 * sz1 - sz0 * sx1) * Landscape.PAVED
					box(list, "RoadDeck", "Block", mx * cy - mz * sy, (g0 + g1) / 2 + DECK_UP - 0.5 - oy, mx * sy + mz * cy, Landscape.PAVED * 2, 1, len + turn + 0.1, RoadLook.HEX, RoadLook.MATERIAL, { lod = "both", solid = true, coat = true, ry = ry, rx = -math.atan2(g1 - g0, len) })
				end
				line("RoadEdgeLine", PAINT_EDGE, 0.7, "#f2eee4", Landscape.ROAD_HALF + 3)
				line("RoadEdgeLine", -PAINT_EDGE, 0.7, "#f2eee4", Landscape.ROAD_HALF + 3)
				if k % 2 == 0 then
					line("RoadCentreLine", 0, 0.6, "#f2c230", Landscape.ROAD_HALF)
				end
			end
			return list
		end })
		i0 = i1
	end
end

-- Snow poles along both edges of the pass every POLE_STEP of its points (past the Farm Loop's
-- fields), and a guard rail on the side where the ground falls away from the road (the hairpins'
-- outer edges), in runs of RAIL_RUN points.
local POLE_EVERY = 4 -- road points (10 studs apart)
local POLE_OFF = Landscape.SHOULDER + 1.6
local RAIL_OFF = Landscape.SHOULDER + 0.6
local RAIL_RUN = 6
local function edgeSpots(out: { Spot }, pts: { { number } }, first: number, last: number, others: { { { number } } })
	-- Which side, if either, the ground falls away at point i: -1, 1 or 0.
	local function falls(i: number): number
		local p, q = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
		local dx, dz = q[1] - p[1], q[2] - p[2]
		local len = math.sqrt(dx * dx + dz * dz)
		local nx, nz = dz / len, -dx / len
		local c = pts[i]
		local best, side = 0, 0
		for _, s in { -1, 1 } do
			local g = groundOf(c[1] + nx * s * (RAIL_OFF + 8), c[2] + nz * s * (RAIL_OFF + 8))
			local drop = c[3] - g
			if drop > 2.2 and drop > best then
				best, side = drop, s
			end
		end
		return side
	end
	local i0 = first
	while i0 < last do
		local i1 = math.min(i0 + RAIL_RUN, last)
		local a, b = pts[i0], pts[i1]
		local ox, oz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local oy = math.min(a[3], b[3])
		local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local from, to = i0, i1
		table.insert(out, { x = ox, y = oy + SINK, z = oz, yaw = yaw, kind = "passedge", make = function()
			local list: { Piece } = {}
			local function local_(gx: number, gz: number): (number, number)
				local wx, wz = gx - ox, gz - oz
				return wx * cy - wz * sy, wx * sy + wz * cy
			end
			for k = from, to - 1 do
				local p, q = pts[k], pts[k + 1]
				local dx, dz = q[1] - p[1], q[2] - p[2]
				local len = math.sqrt(dx * dx + dz * dz)
				local nx, nz = dz / len, -dx / len
				local side = falls(k)
				for _, s in { -1, 1 } do
					-- (Not across another road's mouth.)
					if nearestOf(others, p[1] + nx * s * POLE_OFF, p[2] + nz * s * POLE_OFF) < POLE_OFF + 1.5 then
						continue
					end
					if s == side then
						-- A steel guard rail on wooden posts.
						local gx0, gz0 = p[1] + nx * s * RAIL_OFF, p[2] + nz * s * RAIL_OFF
						local gx1, gz1 = q[1] + nx * s * RAIL_OFF, q[2] + nz * s * RAIL_OFF
						local la, lb = local_(gx0, gz0)
						local la1, lb1 = local_(gx1, gz1)
						local y0, y1 = p[3] - oy, q[3] - oy
						post(list, "RailPost", la, y0 - 1.2, lb, 4.4, 0.55, "#6b4428", "Wood", { lod = "near", solid = true })
						span(list, "GuardRail", "Block", { la, y0 + 2.4, lb }, { la1, y1 + 2.4, lb1 }, 0.25, 1.1, "#c9ced3", "DiamondPlate", { lod = "near", solid = true })
						span(list, "GuardRailSnow", "Block", { la, y0 + 3.05, lb }, { la1, y1 + 3.05, lb1 }, 0.4, 0.2, SNOW, "Snow", { lod = "fine" })
					elseif k % POLE_EVERY == 0 then
						local gx, gz = p[1] + nx * s * POLE_OFF, p[2] + nz * s * POLE_OFF
						local la, lb = local_(gx, gz)
						snowPole(list, la, groundOf(gx, gz) - oy, lb)
					end
				end
			end
			return list
		end })
		i0 = i1
	end
end

-- How many of the Lodge Road's points lie short of Hollowmere Lodge's court (shared/SnowPlaces),
-- which is laid over its end.
local function lodgeRoadEnd(): number
	local pts = Landscape.SNOW_ROADS.lodge
	for i, p in pts do
		local _, v = Snow.frame(p[1], p[2])
		if v > Snow.PADS.lodge.v - 63 then
			return i - 1
		end
	end
	return #pts
end

local function roadPaintSpots(out: { Spot })
	local pts = Landscape.WHITEPINE_ROAD
	local lake = Landscape.SNOW_ROADS.lake
	-- (Clear of the Farm Loop's own asphalt at the start; to its end at the crossroads.)
	local lodge, steam = Landscape.SNOW_ROADS.lodge, Landscape.SNOW_ROADS.steamvale
	paintRoad(out, pts, 9, #pts - 1, { lake, lodge, steam })
	paintRoad(out, lake, 2, #lake - 2, { pts, lodge })
	paintRoad(out, lodge, 2, lodgeRoadEnd(), { pts, lake })
	paintRoad(out, steam, 2, #steam - 1, { pts })
end

-- ---- Spots ----------------------------------------------------------------------------------------

-- The lowest ground under these village (a, b) points: stood there, no foot floats.
local function lowestUnder(pts: { { number } }): number
	local low = math.huge
	for _, p in pts do
		low = math.min(low, groundAt(p[1], p[2]))
	end
	return low
end

-- The spot for something whose frame's middle is village (a, b), its +z running along (da, db).
local function spot(kind: string, a: number, b: number, da: number, db: number, y: number, make: () -> { Piece }, city: boolean?): Spot
	local x, z = at(a, b)
	return { x = x, y = y + SINK, z = z, yaw = yawOf(da, db), kind = kind, city = city, make = make }
end

-- A flat slab over a0..a1, b0..b1 (Peak Fuel's forecourt), top at FLOOR, in pieces.
local function slabSpot(kind: string, a0: number, a1: number, b0: number, b1: number, c: string, m: string): Spot
	local ca, cb = (a0 + a1) / 2, (b0 + b1) / 2
	return spot(kind, ca, cb, 0, 1, GROUND, function()
		local out: { Piece } = {}
		local na = math.ceil((a1 - a0) / 40)
		local nb = math.ceil((b1 - b0) / 40)
		-- (yawOf(0, 1) points +z along +b; +x is then -a in this mirrored frame: lay the slab
		-- symmetric so either way it covers the same ground.)
		for i = 0, na - 1 do
			for j = 0, nb - 1 do
				local w, l = (a1 - a0) / na, (b1 - b0) / nb
				local aa = a0 + (i + 0.5) * w - ca
				local bb = b0 + (j + 0.5) * l - cb
				box(out, kind, "Block", -aa, -0.3, bb, w + 0.02, 1, l + 0.02, c, m, { lod = "both", solid = true })
			end
		end
		return out
	end)
end

function Town.spots(_season: string?): { Spot }
	local out: { Spot } = {}
	-- The plaza: its paving, the rink, the tree, its furniture.
	local P = Town.PLAZA
	local pa, pb = (P.a0 + P.a1) / 2, (P.b0 + P.b1) / 2
	-- (The plaza's frame faces +b; its +x is then -a (shared/Snowcrest's frame is mirrored to the
	-- world's), so its pieces are laid out mirrored in a: plazaPieces/plazaThings use -a for +x.)
	table.insert(out, spot("plaza", pa, pb, 0, 1, FLOOR, function()
		local list = plazaPieces()
		for _, p in list do
			p.u = -p.u
		end
		return list
	end, true))
	table.insert(out, spot("plazathings", pa, pb, 0, 1, FLOOR, function()
		local list = plazaThings()
		for _, p in list do
			p.u = -p.u
			if p.ry then
				p.ry = -p.ry
			end
		end
		return list
	end, true))
	table.insert(out, spot("rink", Town.RINK.a, Town.RINK.b, 0, 1, FLOOR, rinkPieces, true))
	table.insert(out, spot("tree", Town.TREE.a, Town.TREE.b, 0, 1, FLOOR, treePieces, true))
	-- The chalets.
	for i, shop in Town.SHOPS do
		local x, z, yaw = shopFrame(shop)
		table.insert(out, { x = x, y = FLOOR + SINK, z = z, yaw = yaw, kind = "shop", city = true, make = function()
			local pieces: { Piece } = {}
			chalet(pieces, shop, i)
			if shop.key == "inn" then
				innExtras(pieces, shop)
			end
			return pieces
		end })
	end
	-- Peak Fuel: its forecourt, the canopy and pumps, the mini mart, the sign by the road.
	local F = Town.FUEL
	table.insert(out, slabSpot("Forecourt", F.a0, F.a1, F.b0, F.b1 + 4, "#cfcac0", "Concrete"))
	table.insert(out, spot("canopy", F.canopyA, F.canopyB, 0, 1, FLOOR - 0.4, canopyPieces, true))
	table.insert(out, spot("mart", F.martA, F.martB, 0, -1, FLOOR, martPieces, true))
	table.insert(out, spot("pylon", F.a0 - 7, F.b1 - 10, 0, -1, lowestUnder({ { F.a0 - 11, F.b1 - 10 }, { F.a0 - 3, F.b1 - 10 } }), pylonPieces))
	-- The car park.
	local K = Town.PARK
	table.insert(out, spot("park", (K.a0 + K.a1) / 2, (K.b0 + K.b1) / 2, 0, 1, GROUND + 0.4, parkPieces, true))
	-- The welcome arch over the pass, a fingerpost at the crossroads.
	do
		local pts = Landscape.WHITEPINE_ROAD
		-- (Square across the road where it passes the arch's point.)
		local best, bi = math.huge, 1
		local ax, az = at(Town.ARCH.a, Town.ARCH.b)
		for i, p in pts do
			local d = (p[1] - ax) ^ 2 + (p[2] - az) ^ 2
			if d < best then
				best, bi = d, i
			end
		end
		local p, q = pts[math.max(1, bi - 2)], pts[math.min(#pts, bi + 2)]
		local c = pts[bi]
		local yaw = math.atan2(q[1] - p[1], q[2] - p[2])
		local gy = math.min(groundOf(c[1] + math.cos(yaw) * ARCH_HALF, c[2] - math.sin(yaw) * ARCH_HALF), groundOf(c[1] - math.cos(yaw) * ARCH_HALF, c[2] + math.sin(yaw) * ARCH_HALF))
		table.insert(out, { x = c[1], y = gy + SINK, z = c[2], yaw = yaw, kind = "arch", make = archPieces })
	end
	do
		-- The crossroads' fingerpost, on the verge between the pass and the village road.
		local fa, fb = -112, -170
		local x, z = at(fa, fb)
		local function toward(ta: number, tb: number): number
			-- (The angle about up, in a spot of yaw 0, that points from the post to village (ta, tb).)
			local tx, tz = at(ta, tb)
			return math.atan2(tx - x, tz - z)
		end
		local arms: { { any } } = {
			{ "ALPENGLOW VILLAGE", toward(-20, -40) },
			{ "LAKE GLASSMERE", toward(300, -90) },
			{ "FARMS", toward(-130, -300) },
		}
		table.insert(out, { x = x, y = groundAt(fa, fb) + SINK, z = z, yaw = 0, kind = "fingerpost", make = function()
			return fingerpost(arms)
		end })
	end
	-- The avalanche gallery on the pass.
	do
		local pts = Landscape.WHITEPINE_ROAD
		local G = Town.GALLERY
		local i0, i1 = nil :: number?, nil :: number?
		for i, p in pts do
			local _, v = Snow.frame(p[1], p[2])
			if not i0 and v >= G.v0 then
				i0 = i
			end
			if v <= G.v1 then
				i1 = i
			end
		end
		local a, b = pts[i0 :: number], pts[i1 :: number]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local yaw = math.atan2(b[1] - a[1], b[2] - a[2])
		table.insert(out, { x = (a[1] + b[1]) / 2, y = math.min(a[3], b[3]) + SINK, z = (a[2] + b[2]) / 2, yaw = yaw, kind = "gallery", make = function()
			return galleryPieces(len, b[3] - a[3])
		end })
	end
	roadPaintSpots(out)
	do
		local pass = Landscape.WHITEPINE_ROAD
		local lodge, steam = Landscape.SNOW_ROADS.lodge, Landscape.SNOW_ROADS.steamvale
		-- (The pass from where it leaves the farmland's fields, the rim's foot, to the village.)
		local first = 1
		for i, p in pass do
			if math.max(p[1], -p[2]) > Landscape.REACH - 760 then
				first = i
				break
			end
		end
		edgeSpots(out, pass, first, #pass - 2, { lodge, steam, Landscape.SNOW_ROADS.lake })
		edgeSpots(out, lodge, 2, lodgeRoadEnd() - 1, { pass, Landscape.SNOW_ROADS.lake })
		edgeSpots(out, steam, 2, #steam - 1, { pass })
	end
	return Kit.dressSpots(out)
end

-- What the village keeps clear (for client/Farmland's woods and the tests): its pad's buildings,
-- the plaza, the car park, Peak Fuel, in village (a0, a1, b0, b1).
-- The welcome arch's point in the world (Places.spot("snowcrest") stops short of it).
function Town.archAt(): (number, number)
	return at(Town.ARCH.a, Town.ARCH.b)
end

Town.KEEP = {
	{ -175, 175, -60, 130 },
	{ Town.PARK.a0 - 8, Town.PARK.a1 + 8, Town.PARK.b0 - 8, Town.PARK.b1 + 4 },
	{ Town.FUEL.a0 - 8, Town.FUEL.a1 + 8, Town.FUEL.b0 - 40, Town.FUEL.b1 + 6 },
}

return Town
