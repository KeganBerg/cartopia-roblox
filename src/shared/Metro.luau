--!strict
-- Meridian City: the big skyline past the world's -x/-z corner, made into a city you can drive.
--
-- The far land's skyline (Scenery.CITY, the web's Horizon city) is ~190 boxes piled anywhere, with
-- no room between them for a street. Here the same skyline is built again on a street grid: blocks
-- STEP studs apart along the city's own axes (u across, v away from the world, turned YAW like the
-- web's towers), each block one to four towers as tall as the web's skyline is round that spot,
-- so from home it still looks like the same city. A highway leaves Downtown Highvale's outer
-- crossing (shared/Downtown), runs out through a gap in the world's edge walls at its corner, and
-- becomes the city's middle avenue.
--
-- Everything here is plain arithmetic, so the tests and preview tools can use it:
--   Metro.towers()  the towers' bodies, rows in Scenery.CITY's shape (client/Horizon draws them
--                   from anywhere: they're the skyline, solid in the city)
--   Metro.spots()   the detail, in shared/Downtown's spot shape plus a yaw (client/Farmland draws
--                   it by distance: sidewalks, shopfronts, awnings, signs, ledges, lamps, trees,
--                   parked cars, crossings, parks; nothing past a couple of thousand studs)
--   Metro.fixed()   the ground, highway and invisible walls, in world space (client/Metro)
--   Metro.fallen()  for client/LandCatch: under the city's or highway's ground

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		local folder = env.game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		if name == "Scenery" then
			return require(folder:WaitForChild("Models"):WaitForChild("Scenery")) :: any
		end
		return require(folder:WaitForChild(name)) :: any
	end
	if name == "Scenery" then
		return (require :: any)("./Models/Scenery")
	end
	return (require :: any)(`./{name}`)
end
local Landscape = shared("Landscape")
local Scenery = shared("Scenery")

local Metro = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number, pieces: { Piece }, tall: number }

Metro.NAME = "MERIDIAN CITY"
Metro.YAW = -3 * math.pi / 4 -- the web's towers' yaw: u runs along (cos, -sin), v along (sin, cos)
Metro.Y = 21 -- the streets' top
Metro.STEP = 380 -- from one street's middle line to the next
Metro.U0, Metro.U1 = -3420, 3420
Metro.V0, Metro.V1 = 9420, 12840
local KERB = 14 -- street middle to kerb
local SIDEWALK = 24 -- street middle to the lots' edge
Metro.KERB = KERB
Metro.EDGE = 40 -- the ground reaches this far past the outer streets' middles
Metro.WALL_GAP = 34 -- the world's edge walls stop this far short of the corner (server/World)
Metro.HIGHWAY_HALF = 20 -- the highway's deck, each side of its middle (u = 0)

local COS, SIN = math.cos(Metro.YAW), math.sin(Metro.YAW)
local HALF_PI = math.pi / 2

-- World (x, z) from city (u, v), and back.
function Metro.toWorld(u: number, v: number): (number, number)
	return u * COS + v * SIN, -u * SIN + v * COS
end
function Metro.toCity(x: number, z: number): (number, number)
	return x * COS - z * SIN, x * SIN + z * COS
end

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local function darker(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.floor(r * k), math.floor(g * k), math.floor(b * k))
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The street lines each way.
local function lines(lo: number, hi: number): { number }
	local out = {}
	local s = lo
	while s <= hi + 0.01 do
		table.insert(out, s)
		s += Metro.STEP
	end
	return out
end
Metro.U_LINES = lines(Metro.U0, Metro.U1)
Metro.V_LINES = lines(Metro.V0, Metro.V1)

-- ---- The highway --------------------------------------------------------------------------------

-- From just past Highvale's outer crossing (on the world's diagonal, u = 0) to the city's first street.
local HV_FROM = (function()
	local outer = Landscape.CITY_LINES[#Landscape.CITY_LINES]
	local _, v = Metro.toCity(outer, outer)
	return v + KERB + 6
end)()
Metro.HIGHWAY_FROM, Metro.HIGHWAY_TO = HV_FROM, Metro.V0

-- The highway's road top at v (along its middle).
function Metro.highwayY(v: number): number
	local t = (v - HV_FROM) / (Metro.V0 - HV_FROM)
	return Landscape.CITY_Y + 0.05 + (Metro.Y - Landscape.CITY_Y - 0.05) * smooth(t)
end

-- ---- The skyline's height -----------------------------------------------------------------------

-- The web skyline's rows in city space: { u, v, halfU, halfV, top, hex }.
local SKY = {}
for _, r in Scenery.CITY or {} do
	local u, v = Metro.toCity(r[1], r[3])
	table.insert(SKY, { u, v, r[4] / 2, r[6] / 2, r[2] + r[5] / 2, r[8] })
end

-- How tall the web's skyline stands round (u, v) (studs over the streets), and its colour there.
local REACH = 200
local function skyline(u: number, v: number): (number, string)
	local best, hex, near = 0, "#b0bec5", math.huge
	for _, s in SKY do
		local du = math.max(0, math.abs(u - s[1]) - s[3])
		local dv = math.max(0, math.abs(v - s[2]) - s[4])
		local d = math.sqrt(du * du + dv * dv)
		local h = (s[5] - Metro.Y) * (1 - smooth(d / REACH))
		if h > best then
			best = h
		end
		if d < near then
			near, hex = d, s[6]
		end
	end
	return best, hex
end
Metro.skyline = skyline

-- ---- Blocks and lots ----------------------------------------------------------------------------

type Lot = { u: number, v: number, w: number, d: number, h: number, hex: string, seed: number, faces: { { number } } }
type Block = { i: number, j: number, u: number, v: number, park: boolean, square: boolean, lots: { Lot } }

local BLOCKS: { Block }? = nil
local function blocks(): { Block }
	if BLOCKS then
		return BLOCKS
	end
	local out: { Block } = {}
	local U, V = Metro.U_LINES, Metro.V_LINES
	local half = Metro.STEP / 2
	for i = 1, #U - 1 do
		for j = 1, #V - 1 do
			local cu, cv = (U[i] + U[i + 1]) / 2, (V[j] + V[j + 1]) / 2
			local seed = i * 53 + j * 11
			local high, hex = skyline(cu, cv)
			-- The first block right of the highway's end: the city's square, with its sign.
			local square = U[i] == 0 and j == 1
			local park = square or (high < 70 and hash(seed, 1) < 0.16)
			local b: Block = { i = i, j = j, u = cu, v = cv, park = park, square = square, lots = {} }
			table.insert(out, b)
			if park then
				continue
			end
			local lot = half - SIDEWALK - 3
			local split = hash(seed, 5)
			local spans: { { number } } = {}
			if high < 150 then
				-- Low-rise: shops and flats on halves or quarters of the block, never one big box.
				split = 0.35 + split * 0.65
			end
			if split < 0.35 or high > 420 then
				-- One tower; a big one stands back from the street on a plaza.
				local k = if high > 260 then 0.62 + 0.25 * hash(seed, 2) else 1
				spans = { { 0, 0, lot * 2 * k, lot * 2 * (if high > 260 then 0.62 + 0.25 * hash(seed, 3) else 1) } }
			elseif split < 0.65 then
				local q = lot - 6
				spans = { { -lot / 2 - 1, 0, q, lot * 2 }, { lot / 2 + 1, 0, q, lot * 2 } }
			else
				local q = lot - 6
				for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
					table.insert(spans, { c[1] * (lot / 2 + 1), c[2] * (lot / 2 + 1), q, q })
				end
			end
			for k, l in spans do
				local s = seed * 10 + k
				local lu, lv = cu + l[1], cv + l[2]
				local here = skyline(lu, lv)
				local h = math.max(34 + 60 * hash(s, 9), here * (0.78 + 0.32 * hash(s, 6)))
				-- Its sides on a street: all four for a whole-block lot, else the ones facing out.
				local faces = {}
				for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
					local off = if f[1] ~= 0 then l[1] * f[1] else l[2] * f[2]
					if off >= 0 then
						table.insert(faces, f)
					end
				end
				table.insert(b.lots, { u = lu, v = lv, w = l[3], d = l[4], h = h, hex = hex, seed = s, faces = faces })
			end
		end
	end
	BLOCKS = out
	return out
end

-- A lot's tiers: { y0 (over the street), height, width, depth } each, stepping back as they rise.
local function tiers(l: Lot): { { number } }
	local n = if l.h > 520 then 3 elseif l.h > 200 and hash(l.seed, 3) < 0.75 then 2 else 1
	local shares = if n == 3 then { 0.58, 0.28, 0.14 } elseif n == 2 then { 0.68, 0.32 } else { 1 }
	local out = {}
	local y, w, d = 0, l.w, l.d
	for k = 1, n do
		local th = l.h * shares[k]
		table.insert(out, { y, th, w, d })
		y += th
		w, d = w * 0.72, d * 0.72
	end
	return out
end

-- The towers' bodies, in Scenery.CITY's row shape: { x, y (middle), z, w, h, d, yaw, hex }.
function Metro.towers(): { { any } }
	local out = {}
	for _, b in blocks() do
		for _, l in b.lots do
			local x, z = Metro.toWorld(l.u, l.v)
			for _, t in tiers(l) do
				table.insert(out, { x, Metro.Y + t[1] + t[2] / 2, z, t[3], t[2], t[4], Metro.YAW, l.hex })
			end
		end
	end
	return out
end

-- ---- Detail -------------------------------------------------------------------------------------

local SHOPS = { "#c62828", "#2e7d32", "#1565c0", "#f9a825", "#6a1b9a", "#ef6c00", "#00838f", "#ad1457" }
local GLASS = "#9fc6dc"
local CARS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#fafafa", "#212121", "#8e24aa", "#fb8c00" }
local SHOP_NAMES = {
	"DELI", "RAMEN", "BOUTIQUE", "GALLERY", "BAGELS", "SUSHI", "JUICE", "VINYL", "SHOES", "OPTICS",
	"BISTRO", "GAMES", "FLORIST", "TEA HOUSE", "BURGERS", "BOOKS", "HOTEL", "BANK", "PHARMACY", "GYM",
}
-- Pieces stand on the frame Farmland gives a spot: its y SINK (0.6) under the street's top.
local SINK = 0.6

-- A lot's detail, in its own frame (u, v from its middle): the shop floor's glass and awnings, its
-- sign, a cornice on each tier, ledges, roof plant, a mast on the tallest.
local function building(l: Lot, winter: boolean): { Piece }
	local out: { Piece } = {}
	local shop = SHOPS[1 + math.floor(hash(l.seed, 2) * #SHOPS)]
	local w, d = l.w, l.d
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local alongU = side[1] == 0
		local len = (if alongU then w else d) - 8
		local u, v = side[1] * (w / 2 + 0.2), side[2] * (d / 2 + 0.2)
		table.insert(out, { n = "Shopfront", s = "Block", u = u, y = SINK + 5.5, v = v, w = if alongU then len else 0.4, h = 9, d = if alongU then 0.4 else len, c = GLASS, m = "Glass", lod = "near" })
		local au, av = side[1] * (w / 2 + 2.5), side[2] * (d / 2 + 2.5)
		table.insert(out, { n = "Awning", s = "Block", u = au, y = SINK + 11.5, v = av, w = if alongU then len else 5, h = 0.6, d = if alongU then 5 else len, c = shop, m = "Fabric", lod = "near" })
	end
	local face = l.faces[1 + math.floor(hash(l.seed, 7) * #l.faces)]
	if face then
		local alongU = face[1] == 0
		local turn = if face[2] < 0 then 0 elseif face[2] > 0 then math.pi elseif face[1] < 0 then HALF_PI else -HALF_PI
		local len = math.min((if alongU then w else d) - 12, 40)
		table.insert(out, { n = "ShopSign", s = "Block", u = face[1] * (w / 2 + 0.6), y = SINK + 13.2, v = face[2] * (d / 2 + 0.6), w = len, h = 3, d = 0.6, ry = turn, c = shop, lod = "near", text = SHOP_NAMES[1 + math.floor(hash(l.seed, 8) * #SHOP_NAMES)] })
	end
	local trim = darker(l.hex, 0.82)
	local top = 0
	local tw, td = w, d
	for k, t in tiers(l) do
		local y0, th
		y0, th, tw, td = t[1], t[2], t[3], t[4]
		top = y0 + th
		-- (Each tier's cornice is client/Horizon's, drawn with the tower from anywhere.)
		if k == 1 and th > 160 then
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				table.insert(out, { n = "Pier", s = "Block", u = c[1] * (tw / 2 - 1.2), y = SINK + y0 + th / 2, v = c[2] * (td / 2 - 1.2), w = 3.6, h = th, d = 3.6, c = trim, lod = "near" })
			end
		end
		local ly = y0 + 40
		while ly < top - 14 and ly < 260 do
			-- (Only up to where they can be told apart from the street.)
			table.insert(out, { n = "Ledge", s = "Block", u = 0, y = SINK + ly, v = 0, w = tw + 1.4, h = 1.4, d = td + 1.4, c = trim, lod = "near" })
			ly += 40
		end
	end
	for k = 1, 2 + math.floor(hash(l.seed, 4) * 2) do
		local ru, rv = (hash(l.seed, 10 + k) - 0.5) * tw * 0.7, (hash(l.seed, 20 + k) - 0.5) * td * 0.7
		table.insert(out, { n = "Plant", s = "Block", u = ru, y = SINK + top + 4, v = rv, w = 12, h = 8, d = 9, c = "#9e9e9e", m = "Metal", lod = "near" })
	end
	if l.h > 360 then
		table.insert(out, { n = "Mast", s = "Cylinder", u = 0, y = SINK + top + 30, v = 0, w = 60, h = 2.4, d = 2.4, rz = HALF_PI, c = "#cfd8dc", m = "Metal", lod = "both" })
	end
	return out
end

-- A parked car, plain parts. turn 0: nose along u.
local function car(out: { Piece }, u: number, v: number, turn: number, paint: string)
	local function at(du: number, dv: number): (number, number)
		return u + du * math.cos(turn) + dv * math.sin(turn), v - du * math.sin(turn) + dv * math.cos(turn)
	end
	table.insert(out, { n = "Car", s = "Block", u = u, y = SINK + 1.3, v = v, w = 11, h = 1.8, d = 5, ry = turn, c = paint, m = "SmoothPlastic", lod = "near", solid = true })
	local cu, cv = at(-0.6, 0)
	table.insert(out, { n = "Cabin", s = "Block", u = cu, y = SINK + 2.95, v = cv, w = 5.6, h = 1.5, d = 4.4, ry = turn, c = "#37474f", m = "Glass", lod = "near" })
	for _, a in { -3.6, 3.6 } do
		local wu, wv = at(a, 0)
		table.insert(out, { n = "Wheels", s = "Cylinder", u = wu, y = SINK + 0.7, v = wv, w = 5.2, h = 2.6, d = 2.6, ry = turn + HALF_PI, c = "#212121", lod = "near" })
	end
end

-- A block's sidewalk, street furniture and (for a park) its lawn, in the block's frame.
local function furniture(b: Block, winter: boolean): { Piece }
	local out: { Piece } = {}
	local half = Metro.STEP / 2
	local seed = b.i * 53 + b.j * 11
	local curb = 0.4
	-- The sidewalk: from kerb to kerb, a little over the street.
	table.insert(out, { n = "Sidewalk", s = "Block", u = 0, y = SINK + curb / 2, v = 0, w = (half - KERB) * 2, h = curb, d = (half - KERB) * 2, c = if winter then "#e4e9ec" else "#c9c4bb", m = "Concrete", lod = "both", solid = true })
	local leaf = if winter then "#e3eaee" else "#4f8a33"
	local edge = half - SIDEWALK + 4
	for side = 1, 4 do
		local k = 0
		local s = -edge + 14
		while s < edge - 10 do
			k += 1
			local u, v
			if side == 1 then
				u, v = s, -edge
			elseif side == 2 then
				u, v = s, edge
			elseif side == 3 then
				u, v = -edge, s
			else
				u, v = edge, s
			end
			if k % 3 == 1 then
				table.insert(out, { n = "LampPost", s = "Cylinder", u = u, y = SINK + curb + 9, v = v, w = 18, h = 0.7, d = 0.7, rz = HALF_PI, c = "#37474f", m = "Metal", lod = "near", solid = true })
				table.insert(out, { n = "Lamp", s = "Block", u = u, y = SINK + curb + 18.3, v = v, w = 2.2, h = 0.8, d = 2.2, c = "#fff3c4", m = "Neon", lod = "near" })
			elseif hash(seed * 4 + side, k) < 0.3 then
				-- A car parked at the kerb, nose along the street.
				local out_ = SIDEWALK - 4 - KERB + 3
				local cu = u + (if side >= 3 then (if side == 3 then -out_ else out_) else 0)
				local cv = v + (if side <= 2 then (if side == 1 then -out_ else out_) else 0)
				car(out, cu, cv, if side <= 2 then 0 else HALF_PI, CARS[1 + math.floor(hash(seed + side, k + 40) * #CARS)])
			elseif hash(seed * 4 + side, k + 90) < 0.6 then
				table.insert(out, { n = "Trunk", s = "Cylinder", u = u, y = SINK + curb + 4, v = v, w = 8, h = 1.2, d = 1.2, rz = HALF_PI, c = "#6d4c41", m = "Wood", lod = "near", solid = true })
				table.insert(out, { n = "Leaves", s = "Ball", u = u, y = SINK + curb + 10, v = v, w = 8, h = 8, d = 8, c = leaf, m = if winter then "Snow" else "Grass", lod = "near" })
			elseif hash(seed * 4 + side, k + 70) < 0.5 then
				local turn = if side <= 2 then 0 else HALF_PI
				table.insert(out, { n = "Bench", s = "Block", u = u, y = SINK + curb + 1.6, v = v, w = 7, h = 0.6, d = 2.2, ry = turn, c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = true })
			else
				table.insert(out, { n = "Hydrant", s = "Cylinder", u = u, y = SINK + curb + 1.2, v = v, w = 2.4, h = 1.3, d = 1.3, rz = HALF_PI, c = "#d32f2f", m = "Metal", lod = "near" })
			end
			s += 28
		end
	end
	if b.park then
		local inner = half - SIDEWALK
		local lawn = if winter then "#e8eef2" else "#7cb342"
		table.insert(out, { n = "Lawn", s = "Block", u = 0, y = SINK + curb + 0.2, v = 0, w = inner * 2, h = 0.4, d = inner * 2, c = lawn, m = if winter then "Snow" else "Grass", lod = "both" })
		table.insert(out, { n = "Path", s = "Block", u = 0, y = SINK + curb + 0.25, v = 0, w = inner * 2, h = 0.4, d = 12, c = "#d7ccc8", lod = "near" })
		table.insert(out, { n = "Path", s = "Block", u = 0, y = SINK + curb + 0.25, v = 0, w = 12, h = 0.4, d = inner * 2, c = "#d7ccc8", lod = "near" })
		table.insert(out, { n = "Basin", s = "Cylinder", u = 0, y = SINK + curb + 1.6, v = 0, w = 3.2, h = 40, d = 40, rz = HALF_PI, c = "#bdbdbd", m = "Concrete", lod = "both", solid = true })
		table.insert(out, { n = "Water", s = "Cylinder", u = 0, y = SINK + curb + 3.1, v = 0, w = 0.4, h = 35, d = 35, rz = HALF_PI, c = if winter then "#cfe8f5" else "#4fa3d1", m = if winter then "Ice" else "Glass", lod = "near" })
		table.insert(out, { n = "Column", s = "Cylinder", u = 0, y = SINK + curb + 8, v = 0, w = 12, h = 3, d = 3, rz = HALF_PI, c = "#e0e0e0", m = "Marble", lod = "near" })
		-- Trees in a ring and scattered.
		for k = 0, 13 do
			local a = k / 14 * math.pi * 2
			local r = inner * (0.55 + 0.3 * hash(seed, 200 + k))
			local tu, tv = math.cos(a) * r, math.sin(a) * r
			if math.abs(tu) < 10 or math.abs(tv) < 10 then
				continue
			end
			local size = 11 + 6 * hash(seed, 230 + k)
			table.insert(out, { n = "Trunk", s = "Cylinder", u = tu, y = SINK + curb + 5, v = tv, w = 10, h = 1.6, d = 1.6, rz = HALF_PI, c = "#6d4c41", m = "Wood", lod = "near", solid = true })
			table.insert(out, { n = "Leaves", s = "Ball", u = tu, y = SINK + curb + 9 + size / 2, v = tv, w = size, h = size, d = size, c = leaf, m = if winter then "Snow" else "Grass", lod = "both" })
		end
		for _, bn in { { 26, 0, HALF_PI }, { -26, 0, HALF_PI }, { 0, 26, 0 }, { 0, -26, 0 } } do
			table.insert(out, { n = "Bench", s = "Block", u = bn[1], y = SINK + curb + 1.6, v = bn[2], w = 7, h = 0.6, d = 2.2, ry = bn[3], c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = true })
		end
		if b.square then
			-- The city's sign, at the square's corner by the highway's end, facing the way in (-v).
			local su, sv = -inner + 26, -inner + 26
			table.insert(out, { n = "Sign", s = "Block", u = su, y = SINK + curb + 10, v = sv, w = 60, h = 13, d = 2, ry = math.pi / 4, c = "#1e3a5f", lod = "both", solid = true, text = Metro.NAME })
		end
	end
	return out
end

-- A crossing of street lines U[i] and V[j], in its own frame: zebras over each street leaving it,
-- double yellow lines on to the next crossings in +u and +v, traffic lights on two corners.
local function crossing(i: number, j: number, winter: boolean): { Piece }
	local out: { Piece } = {}
	local U, V = Metro.U_LINES, Metro.V_LINES
	local paint = if winter then "#dfe6ea" else "#f5f5f5"
	local lift = SINK + 0.1
	for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local ni, nj = i + dir[1], j + dir[2]
		local highway = U[i] == 0 and j == 1 and dir[2] == -1
		if not highway and (ni < 1 or ni > #U or nj < 1 or nj > #V) then
			continue
		end
		local along = KERB + 4
		for k = -1.5, 1.5 do
			local across = k * 6.4
			if dir[1] ~= 0 then
				table.insert(out, { n = "Zebra", s = "Block", u = dir[1] * along, y = lift, v = across, w = 6, h = 0.2, d = 3.4, c = paint, lod = "near" })
			else
				table.insert(out, { n = "Zebra", s = "Block", u = across, y = lift, v = dir[2] * along, w = 3.4, h = 0.2, d = 6, c = paint, lod = "near" })
			end
		end
	end
	local run = Metro.STEP - 2 * (KERB + 8)
	local yellow = if winter then "#e8d48a" else "#fbc02d"
	if i < #U then
		for _, off in { -0.5, 0.5 } do
			table.insert(out, { n = "Centre", s = "Block", u = Metro.STEP / 2, y = lift, v = off, w = run, h = 0.2, d = 0.4, c = yellow, lod = "near" })
		end
	end
	if j < #V then
		for _, off in { -0.5, 0.5 } do
			table.insert(out, { n = "Centre", s = "Block", u = off, y = lift, v = Metro.STEP / 2, w = 0.4, h = 0.2, d = run, c = yellow, lod = "near" })
		end
	end
	if i > 1 and j > 1 and i < #U and j < #V then
		for _, c in { { -1, -1, 0 }, { 1, 1, math.pi } } do
			local cu, cv = c[1] * (KERB + 3), c[2] * (KERB + 3)
			table.insert(out, { n = "LightPole", s = "Cylinder", u = cu, y = SINK + 7, v = cv, w = 14, h = 0.8, d = 0.8, rz = HALF_PI, c = "#263238", m = "Metal", lod = "near", solid = true })
			table.insert(out, { n = "LightBox", s = "Block", u = cu, y = SINK + 15.5, v = cv, w = 1.6, h = 4.2, d = 1.6, ry = c[3], c = "#212121", lod = "near" })
			for _, l in { { 16.9, "#ff5252" }, { 15.5, "#ffd740" }, { 14.1, "#69f0ae" } } do
				for _, turn in { 0, HALF_PI } do
					table.insert(out, { n = "Signal", s = "Cylinder", u = cu, y = SINK + l[1] :: number, v = cv, w = 1.8, h = 1.1, d = 1.1, ry = turn, c = l[2], m = "Neon", lod = "near" })
				end
			end
		end
	end
	return out
end

-- Every detail spot in the city. season: Catalog.SEASON.
function Metro.spots(season: string?): { Spot }
	local winter = season == "winter"
	local out: { Spot } = {}
	local function add(u: number, v: number, pieces: { Piece }, tall: number)
		local x, z = Metro.toWorld(u, v)
		table.insert(out, { x = x, y = Metro.Y, z = z, yaw = Metro.YAW, pieces = pieces, tall = tall })
	end
	local U, V = Metro.U_LINES, Metro.V_LINES
	for i = 1, #U do
		for j = 1, #V do
			add(U[i], V[j], crossing(i, j, winter), 0)
		end
	end
	for _, b in blocks() do
		add(b.u, b.v, furniture(b, winter), 0)
		for _, l in b.lots do
			add(l.u, l.v, building(l, winter), l.h)
		end
	end
	return out
end

-- ---- The ground, the highway and the walls (world space) ----------------------------------------

-- Pieces in world space: { n, s, x, y, z, w, h, d, ry, rx, c, m, solid, hidden }. Turned by ry about
-- y, then tilted by rx about their own x.
function Metro.fixed(season: string?): { Piece }
	local winter = season == "winter"
	local out: { Piece } = {}
	local function put(p: Piece, u: number, v: number)
		p.x, p.z = Metro.toWorld(u, v)
		p.ry = (p.ry or 0) + Metro.YAW
		table.insert(out, p)
	end
	-- The ground: asphalt, in tiles of at most 2,000 studs.
	local u0, u1 = Metro.U0 - Metro.EDGE, Metro.U1 + Metro.EDGE
	local v0, v1 = Metro.V0 - Metro.EDGE, Metro.V1 + Metro.EDGE
	local nu, nv = math.ceil((u1 - u0) / 2000), math.ceil((v1 - v0) / 2000)
	local su, sv = (u1 - u0) / nu, (v1 - v0) / nv
	for a = 0, nu - 1 do
		for b = 0, nv - 1 do
			put({ n = "Street", s = "Block", y = Metro.Y - 2, w = su, h = 4, d = sv, c = if winter then "#4a5056" else "#3d4247", m = "Asphalt", solid = true }, u0 + (a + 0.5) * su, v0 + (b + 0.5) * sv)
		end
	end
	-- Invisible walls round it, open where the highway comes in.
	local function wall(ua: number, va: number, ub: number, vb: number)
		local len = math.max(math.abs(ub - ua), math.abs(vb - va))
		local n = math.ceil(len / 2000)
		for k = 0, n - 1 do
			local f0, f1 = k / n, (k + 1) / n
			local cu, cv = ua + (ub - ua) * (f0 + f1) / 2, va + (vb - va) * (f0 + f1) / 2
			local alongU = math.abs(ub - ua) > math.abs(vb - va)
			put({ n = "Edge", s = "Block", y = Metro.Y + 100, w = if alongU then len / n else 10, h = 200, d = if alongU then 10 else len / n, c = "#808080", solid = true, hidden = true }, cu, cv)
		end
	end
	local gap = Metro.HIGHWAY_HALF
	wall(u0, v0, -gap, v0)
	wall(gap, v0, u1, v0)
	wall(u0, v1, u1, v1)
	wall(u0, v0, u0, v1)
	wall(u1, v0, u1, v1)
	-- The highway: a deck from Highvale to the city's first street, rising gently, on pillars.
	local SEG = 30
	local from, to = Metro.HIGHWAY_FROM, Metro.V0 - Metro.EDGE + 2
	local n = math.ceil((to - from) / SEG)
	local paint = if winter then "#dfe6ea" else "#f5f5f5"
	for k = 0, n - 1 do
		local a, b = from + (to - from) * k / n, from + (to - from) * (k + 1) / n
		local ya, yb = Metro.highwayY(a), Metro.highwayY(b)
		local len = math.sqrt((b - a) ^ 2 + (yb - ya) ^ 2)
		local rx = -math.atan2(yb - ya, b - a)
		local mid, my = (a + b) / 2, (ya + yb) / 2
		-- (Each piece's middle sits half its height under or over the road's line.)
		local c, s = math.cos(rx), math.sin(rx)
		local function along(up: number): (number, number)
			-- A point `up` studs along the deck's own up from the road line's middle: its v and y.
			return mid + up * s, my + up * c
		end
		local dv, dy = along(-1)
		put({ n = "Deck", s = "Block", y = dy, w = Metro.HIGHWAY_HALF * 2, h = 2, d = len + 0.6, rx = rx, c = if winter then "#4a5056" else "#3d4247", m = "Asphalt", solid = true }, 0, dv)
		local lv, ly = along(0.06)
		put({ n = "Dash", s = "Block", y = ly, w = 0.5, h = 0.1, d = 12, rx = rx, c = paint }, 0, lv)
		for _, side in { -1, 1 } do
			local rv, ry = along(1.3)
			put({ n = "Barrier", s = "Block", y = ry, w = 1.4, h = 2.6, d = len + 0.6, rx = rx, c = "#cfcfcf", m = "Concrete", solid = true }, side * (Metro.HIGHWAY_HALF - 0.7), rv)
			local hv, hy = along(30)
			put({ n = "Edge", s = "Block", y = hy, w = 2, h = 60, d = len + 0.6, rx = rx, c = "#808080", solid = true, hidden = true }, side * (Metro.HIGHWAY_HALF - 0.5), hv)
			put({ n = "Line", s = "Block", y = ly, w = 0.5, h = 0.1, d = len, rx = rx, c = paint }, side * (Metro.KERB - 1), lv)
		end
		if k % 4 == 2 then
			-- Pillars down into the land, and a lamp over one side.
			for _, side in { -1, 1 } do
				put({ n = "Pillar", s = "Block", y = (my - 2 + -40) / 2, w = 4, h = my - 2 + 40, d = 4, c = "#b0b0b0", m = "Concrete", solid = true }, side * 12, mid)
			end
			local side = if k % 8 == 2 then 1 else -1
			put({ n = "LampPost", s = "Block", y = my + 9, w = 0.8, h = 18, d = 0.8, c = "#37474f", m = "Metal" }, side * (Metro.HIGHWAY_HALF - 1.2), mid)
			put({ n = "Lamp", s = "Block", y = my + 18.2, w = 4, h = 0.8, d = 2, c = "#fff3c4", m = "Neon" }, side * (Metro.HIGHWAY_HALF - 3), mid)
		end
	end
	-- A sign gantry over the highway where it reaches the city.
	local gv = Metro.V0 - Metro.EDGE - 30
	local gy = Metro.highwayY(gv)
	for _, side in { -1, 1 } do
		put({ n = "GantryLeg", s = "Block", y = gy + 12, w = 1.6, h = 24, d = 1.6, c = "#78909c", m = "Metal", solid = true }, side * (Metro.HIGHWAY_HALF + 1), gv)
	end
	put({ n = "Gantry", s = "Block", y = gy + 23.5, w = Metro.HIGHWAY_HALF * 2 + 4, h = 1.4, d = 1.4, c = "#78909c", m = "Metal" }, 0, gv)
	put({ n = "CitySign", s = "Block", y = gy + 19, w = 34, h = 7, d = 0.6, c = "#1b5e20", text = Metro.NAME }, 0, gv - 1)
	return out
end

-- ---- Falling through --------------------------------------------------------------------------

-- Inside the city's ground or over the highway's deck, and well under it: true, with where to
-- stand (x, y, z: the nearest street's middle in the city, the deck on the highway).
function Metro.fallen(x: number, y: number, z: number): (boolean, number?, number?, number?)
	if y < -400 then
		return false, nil, nil, nil
	end
	local u, v = Metro.toCity(x, z)
	if u >= Metro.U0 - Metro.EDGE and u <= Metro.U1 + Metro.EDGE and v >= Metro.V0 - Metro.EDGE and v <= Metro.V1 + Metro.EDGE then
		if y >= Metro.Y - 8 then
			return false, nil, nil, nil
		end
		-- Onto the nearest street (never inside a tower).
		local su = math.clamp(Metro.U0 + math.floor((u - Metro.U0) / Metro.STEP + 0.5) * Metro.STEP, Metro.U0, Metro.U1)
		local sv = math.clamp(Metro.V0 + math.floor((v - Metro.V0) / Metro.STEP + 0.5) * Metro.STEP, Metro.V0, Metro.V1)
		if math.abs(su - u) < math.abs(sv - v) then
			u = su
		else
			v = sv
		end
		local wx, wz = Metro.toWorld(u, v)
		return true, Metro.Y, wx, wz
	end
	if math.abs(u) <= Metro.HIGHWAY_HALF + 4 and v >= Metro.HIGHWAY_FROM and v < Metro.V0 then
		local top = Metro.highwayY(v)
		if y < top - 8 then
			local wx, wz = Metro.toWorld(0, v)
			return true, top, wx, wz
		end
	end
	return false, nil, nil, nil
end

-- Is (x, z) in the city or on its highway (past the world's edge)? margin: studs further out.
function Metro.inside(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local u, v = Metro.toCity(x, z)
	if u >= Metro.U0 - Metro.EDGE - m and u <= Metro.U1 + Metro.EDGE + m and v >= Metro.V0 - Metro.EDGE - m and v <= Metro.V1 + Metro.EDGE + m then
		return true
	end
	return math.abs(u) <= Metro.HIGHWAY_HALF + m and v >= Metro.HIGHWAY_FROM - m and v < Metro.V0
end

return Metro
