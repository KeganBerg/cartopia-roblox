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
local Interiors = shared("Interiors")

local Metro = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number, pieces: { Piece }, tall: number, far: boolean? }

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
			elseif split < 0.52 then
				local q = lot - 6
				spans = { { -lot / 2 - 1, 0, q, lot * 2 }, { lot / 2 + 1, 0, q, lot * 2 } }
			elseif split < 0.68 then
				-- A wide building on one half, two on the other.
				local q = lot - 6
				local s = if hash(seed, 6) < 0.5 then -1 else 1
				spans = { { s * (lot / 2 + 1), 0, q, lot * 2 }, { -s * (lot / 2 + 1), -lot / 2 - 1, q, q }, { -s * (lot / 2 + 1), lot / 2 + 1, q, q } }
			elseif split < 0.82 then
				-- A row of six narrow buildings, three along each street side.
				local nw = (lot * 2 - 12) / 3
				local q = lot - 6
				for i = -1, 1 do
					for _, j in { -1, 1 } do
						table.insert(spans, { i * (nw + 6), j * (lot / 2 + 1), nw, q })
					end
				end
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
				-- Heights spread wide round the skyline's, with now and then a tall one among low ones.
				local h = math.max(28 + 70 * hash(s, 9), here * (0.5 + 0.85 * hash(s, 6)))
				if here < 220 and hash(s, 12) < 0.12 then
					h = math.max(h, 140 + 180 * hash(s, 13))
				end
				-- Its sides on a street: all four for a lone tower on its plaza, else the ones out at the
				-- block's edge.
				local faces = {}
				for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
					local out = if f[1] ~= 0 then (l[1] + f[1] * l[3] / 2) * f[1] else (l[2] + f[2] * l[4] / 2) * f[2]
					if #spans == 1 or out >= lot - 8 then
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

-- A lot's masses above the street: { y0 (over the street), height, width, depth, du, dv (its middle
-- off the lot's) } each. Every lot gets a style, so the skyline mixes shapes:
--   stack   setbacks one over another, centred or stepping back to one corner
--   twin    two towers of different heights on a low podium
--   ell     an L: a long block and a lower wing
--   slim    a tall slender tower on a podium, a crown on top
-- The street floor (BASE) under all of them is the lot's full footprint (its shops).
local function masses(l: Lot): { { number } }
	local out = {}
	local H, w, d = l.h, l.w, l.d
	local r = hash(l.seed, 41)
	local big = math.min(w, d) > 170
	if big and r < 0.16 and H > 120 then
		-- Twin towers on a podium.
		local ph = 30 + 30 * hash(l.seed, 42)
		table.insert(out, { 0, ph, w, d, 0, 0 })
		local tw, td = w * 0.4, d * 0.55
		local alongU = hash(l.seed, 43) < 0.5
		for k, s in { -1, 1 } do
			local th = (if k == 1 then H else H * (0.55 + 0.3 * hash(l.seed, 44))) - ph
			local du, dv = if alongU then s * w * 0.27 else 0, if alongU then 0 else s * d * 0.27
			local ww, dd = if alongU then tw else td, if alongU then td else tw
			table.insert(out, { ph, th * 0.8, ww, dd, du, dv })
			table.insert(out, { ph + th * 0.8, th * 0.2, ww * 0.7, dd * 0.7, du, dv })
		end
	elseif r < 0.32 and H > 50 then
		-- An L: a long block across the back and a lower wing down one side.
		local back = if hash(l.seed, 45) < 0.5 then -1 else 1
		local side = if hash(l.seed, 46) < 0.5 then -1 else 1
		table.insert(out, { 0, H, w, d * 0.5, 0, back * d * 0.25 })
		table.insert(out, { 0, math.max(30, H * (0.35 + 0.4 * hash(l.seed, 47))), w * 0.5, d * 0.5, side * w * 0.25, -back * d * 0.25 })
		if H > 260 then
			table.insert(out, { H, H * 0.15, w * 0.5, d * 0.35, side * w * 0.12, back * d * 0.25 })
		end
	elseif r < 0.46 and H > 150 then
		-- A slender tower on a podium, stepping in at the top.
		local ph = 26 + 24 * hash(l.seed, 48)
		table.insert(out, { 0, ph, w, d, 0, 0 })
		local tw, td = w * (0.42 + 0.14 * hash(l.seed, 49)), d * (0.42 + 0.14 * hash(l.seed, 50))
		local du, dv = (hash(l.seed, 51) - 0.5) * (w - tw), (hash(l.seed, 52) - 0.5) * (d - td)
		local th = H * 1.15 - ph
		table.insert(out, { ph, th * 0.86, tw, td, du, dv })
		table.insert(out, { ph + th * 0.86, th * 0.08, tw * 0.75, td * 0.75, du, dv })
		table.insert(out, { ph + th * 0.94, th * 0.06, tw * 0.45, td * 0.45, du, dv })
	else
		-- Setbacks: up to four tiers, each smaller, centred or stepping back to one corner.
		local n = if H > 600 then 4 elseif H > 380 then 3 elseif H > 160 then (if hash(l.seed, 3) < 0.75 then 2 else 1) else (if H > 60 and hash(l.seed, 3) < 0.35 then 2 else 1)
		local shrink = 0.58 + 0.27 * hash(l.seed, 53)
		local corner = hash(l.seed, 54) < 0.45
		local cu, cv = if hash(l.seed, 55) < 0.5 then -1 else 1, if hash(l.seed, 56) < 0.5 then -1 else 1
		local y, tw, td = 0, w, d
		local left = H
		for k = 1, n do
			local share = if k == n then 1 else 0.45 + 0.25 * hash(l.seed, 60 + k)
			local th = left * share
			local du = if corner then cu * (w - tw) / 2 else 0
			local dv = if corner then cv * (d - td) / 2 else 0
			table.insert(out, { y, th, tw, td, du, dv })
			y += th
			left -= th
			tw, td = tw * shrink, td * shrink
		end
	end
	-- The tallest get a spire.
	if H > 520 and hash(l.seed, 57) < 0.6 then
		local top, at = 0, out[1]
		for _, m in out do
			if m[1] + m[2] > top then
				top, at = m[1] + m[2], m
			end
		end
		table.insert(out, { top, H * 0.14, 8, 8, at[5], at[6] })
	end
	return out
end
Metro.masses = masses

-- The street floor's height: the shops' floor to the towers' first storey.
Metro.BASE = 16

-- The towers' bodies, in Scenery.CITY's row shape: { x, y (middle), z, w, h, d, yaw, hex }.
-- hollow: leave the street floor (BASE) out, for the shared world, where client/Farmland builds
-- it: the shops you can walk into, or a solid block from further off.
function Metro.towers(hollow: boolean?): { { any } }
	local out = {}
	for _, b in blocks() do
		for _, l in b.lots do
			for _, m in masses(l) do
				local y0, h = m[1], m[2]
				if hollow and y0 < Metro.BASE then
					h -= Metro.BASE - y0
					y0 = Metro.BASE
				end
				local x, z = Metro.toWorld(l.u + m[5], l.v + m[6])
				table.insert(out, { x, Metro.Y + y0 + h / 2, z, m[3], h, m[4], Metro.YAW, l.hex })
			end
		end
	end
	return out
end

-- ---- Detail -------------------------------------------------------------------------------------

local SHOPS = { "#c62828", "#2e7d32", "#1565c0", "#f9a825", "#6a1b9a", "#ef6c00", "#00838f", "#ad1457" }
local GLASS = "#9fc6dc"
local SHOP_NAMES = {
	"DELI", "RAMEN", "BOUTIQUE", "GALLERY", "BAGELS", "SUSHI", "JUICE", "VINYL", "SHOES", "OPTICS",
	"BISTRO", "GAMES", "FLORIST", "TEA HOUSE", "BURGERS", "BOOKS", "HOTEL", "BANK", "PHARMACY", "GYM",
}
-- Pieces stand on the frame Farmland gives a spot: its y SINK (0.6) under the street's top.
local SINK = 0.6

-- The shop units along a lot's street sides. Each: { a0, a1 (along its side, from the lot's
-- middle), face { fu, fv } (its outward side), theta (its frame's turn: a along, b inward), front
-- { u, v } (its front's middle in the lot's frame), w (its width), seed, kind }.
local UNIT = 46 -- about this wide
local UNIT_DEPTH = Interiors.DEPTH
type Unit = { face: { number }, theta: number, front: { number }, w: number, seed: number, kind: string }
local function units(l: Lot): { Unit }
	local out: { Unit } = {}
	local function street(fu: number, fv: number): boolean
		for _, f in l.faces do
			if f[1] == fu and f[2] == fv then
				return true
			end
		end
		return false
	end
	for fi, f in l.faces do
		local fu, fv = f[1], f[2]
		local theta = math.atan2(-fu, -fv)
		local au, av = math.cos(theta), -math.sin(theta) -- along
		local L = if fv ~= 0 then l.w else l.d
		local half = if fv ~= 0 then l.d / 2 else l.w / 2
		-- Where the run starts and ends: short of the corners shared with another street side.
		local function endOf(sign: number): number
			-- The side at this end of the run: along * sign.
			local eu, ev = math.floor(au * sign + 0.5), math.floor(av * sign + 0.5)
			return if street(eu, ev) then UNIT_DEPTH else 1
		end
		local from, to = -L / 2 + endOf(-1), L / 2 - endOf(1)
		local n = math.max(1, math.floor((to - from) / UNIT + 0.5))
		local uw = (to - from) / n
		if uw < 22 then
			continue
		end
		for k = 0, n - 1 do
			local c = from + (k + 0.5) * uw
			local seed = l.seed * 100 + fi * 13 + k
			table.insert(out, {
				face = f,
				theta = theta,
				front = { fu * half + au * c, fv * half + av * c },
				w = uw,
				seed = seed,
				kind = Interiors.pick(seed),
			})
		end
	end
	return out
end

-- A lot's detail, in its own frame (u, v from its middle).
--   mid:  the street floor as one solid block under the tower (it's drawn from anywhere)
--   near: the street floor as shops: glass fronts with an open door each, walls between them, an
--         awning and the business's sign over each door; ledges, piers and roof plant up above
-- (Inside each shop is client/Interiors', built only right by it.)
local function building(l: Lot, winter: boolean): { Piece }
	local out: { Piece } = {}
	local w, d = l.w, l.d
	local B = Metro.BASE
	local wall = darker(l.hex, 0.86)
	table.insert(out, { n = "Base", s = "Block", u = 0, y = SINK + 0.4 + (B - 0.4) / 2, v = 0, w = w, h = B - 0.4, d = d, c = darker(l.hex, 0.7), lod = "mid", solid = true })
	-- The street floor's core: everything behind the shops.
	local function street(fu: number, fv: number): boolean
		for _, f in l.faces do
			if f[1] == fu and f[2] == fv then
				return true
			end
		end
		return false
	end
	local u0 = -w / 2 + (if street(-1, 0) then UNIT_DEPTH else 0)
	local u1 = w / 2 - (if street(1, 0) then UNIT_DEPTH else 0)
	local v0 = -d / 2 + (if street(0, -1) then UNIT_DEPTH else 0)
	local v1 = d / 2 - (if street(0, 1) then UNIT_DEPTH else 0)
	if u1 - u0 > 1 and v1 - v0 > 1 then
		table.insert(out, { n = "Core", s = "Block", u = (u0 + u1) / 2, y = SINK + 0.4 + (B - 0.4) / 2, v = (v0 + v1) / 2, w = u1 - u0, h = B - 0.4, d = v1 - v0, c = wall, lod = "near", solid = true })
	end
	-- Solid corners where two shop runs meet.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		if street(c[1], 0) and street(0, c[2]) then
			table.insert(out, { n = "Corner", s = "Block", u = c[1] * (w / 2 - UNIT_DEPTH / 2), y = SINK + 0.4 + (B - 0.4) / 2, v = c[2] * (d / 2 - UNIT_DEPTH / 2), w = UNIT_DEPTH, h = B - 0.4, d = UNIT_DEPTH, c = wall, lod = "near", solid = true })
		end
	end
	-- Each shop's front and the wall at each end of it.
	local DOOR, TOP = 7, 11.5
	for _, u in units(l) do
		local info = Interiors.KINDS[u.kind]
		local th = u.theta
		local au, av = math.cos(th), -math.sin(th)
		local bu, bv = -u.face[1], -u.face[2]
		local function at(a: number, b: number): (number, number)
			return u.front[1] + au * a + bu * b, u.front[2] + av * a + bv * b
		end
		local function put(p: Piece, a: number, b: number)
			p.u, p.v = at(a, b)
			p.ry = th + (p.ry or 0)
			p.lod = p.lod or "near"
			table.insert(out, p)
		end
		local pane = (u.w - DOOR - 2.4) / 2
		for _, s in { -1, 1 } do
			-- A glass pane each side of the door, a pillar at each end.
			put({ n = "Glass", s = "Block", y = SINK + 0.4 + TOP / 2, w = pane, h = TOP, d = 0.3, c = GLASS, m = "Glass", t = 0.55, solid = true }, s * (DOOR / 2 + pane / 2), 0)
			put({ n = "Pillar", s = "Block", y = SINK + 0.4 + (B - 0.4) / 2, w = 1.2, h = B - 0.4, d = 1.6, c = wall, solid = true }, s * (u.w / 2 - 0.6), 0.2)
			-- The wall between this shop and the next.
			put({ n = "Partition", s = "Block", y = SINK + 0.4 + (B - 0.4) / 2, w = 0.6, h = B - 0.4, d = UNIT_DEPTH - 0.4, c = wall, solid = true }, s * (u.w / 2 - 0.3), UNIT_DEPTH / 2)
		end
		-- Over the glass and door: the fascia, the business's sign on it, an awning over the door.
		put({ n = "Fascia", s = "Block", y = SINK + 0.4 + TOP + (B - 0.4 - TOP) / 2, w = u.w - 2.4, h = B - 0.4 - TOP, d = 0.8, c = wall, solid = true }, 0, 0)
		put({ n = "Frame", s = "Block", y = SINK + 0.4 + TOP / 2, w = 0.5, h = TOP, d = 0.5, c = "#37474f", m = "Metal" }, -DOOR / 2, 0)
		put({ n = "Frame", s = "Block", y = SINK + 0.4 + TOP / 2, w = 0.5, h = TOP, d = 0.5, c = "#37474f", m = "Metal" }, DOOR / 2, 0)
		put({ n = "ShopSign", s = "Block", y = SINK + 0.4 + TOP + 2.2, w = math.min(u.w - 8, 26), h = 2.8, d = 0.4, c = info.awning, text = info.label }, 0, -0.6)
		put({ n = "Awning", s = "Block", y = SINK + 0.4 + TOP - 0.2, w = math.min(u.w - 6, 16), h = 0.5, d = 4.5, c = info.awning, m = "Fabric" }, 0, -2.4)
		put({ n = "Mat", s = "Block", y = SINK + 0.45, w = DOOR - 1, h = 0.1, d = 2.4, c = "#4e342e", m = "Fabric" }, 0, -1.4)
	end
	-- Up above: piers at the first mass's corners, ledges, plant and a mast on the roof.
	local trim = darker(l.hex, 0.82)
	local roof, top = nil, 0
	for k, m in masses(l) do
		local y0, mh, mw, md, du, dv = m[1], m[2], m[3], m[4], m[5], m[6]
		if mw < 12 then
			continue -- (a spire)
		end
		if y0 + mh > top then
			roof, top = m, y0 + mh
		end
		local lo = math.max(y0, Metro.BASE)
		if k == 1 and mh > 160 then
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				table.insert(out, { n = "Pier", s = "Block", u = du + c[1] * (mw / 2 - 1.2), y = SINK + lo + (y0 + mh - lo) / 2, v = dv + c[2] * (md / 2 - 1.2), w = 3.6, h = y0 + mh - lo, d = 3.6, c = trim, lod = "near" })
			end
		end
		local ly = lo + 34
		while ly < y0 + mh - 14 and ly < 260 do
			-- (Only up to where they can be told apart from the street.)
			table.insert(out, { n = "Ledge", s = "Block", u = du, y = SINK + ly, v = dv, w = mw + 1.4, h = 1.4, d = md + 1.4, c = trim, lod = "near" })
			ly += 40
		end
	end
	if roof then
		for k = 1, 2 + math.floor(hash(l.seed, 4) * 2) do
			local ru, rv = roof[5] + (hash(l.seed, 10 + k) - 0.5) * roof[3] * 0.6, roof[6] + (hash(l.seed, 20 + k) - 0.5) * roof[4] * 0.6
			table.insert(out, { n = "Plant", s = "Block", u = ru, y = SINK + top + 4, v = rv, w = 12, h = 8, d = 9, c = "#9e9e9e", m = "Metal", lod = "near" })
		end
		if l.h > 360 then
			table.insert(out, { n = "Mast", s = "Cylinder", u = roof[5], y = SINK + top + 30, v = roof[6], w = 60, h = 2.4, d = 2.4, rz = HALF_PI, c = "#cfd8dc", m = "Metal", lod = "both" })
		end
	end
	return out
end

-- Every shop on the city's streets, for client/Interiors: { x, y (its floor), z, yaw (its frame:
-- a along its front, b inward), w, kind, seed }.
function Metro.units(): { { [string]: any } }
	local out = {}
	for _, b in blocks() do
		for _, l in b.lots do
			for _, u in units(l) do
				local x, z = Metro.toWorld(l.u + u.front[1], l.v + u.front[2])
				table.insert(out, { x = x, y = Metro.Y + 0.4, z = z, yaw = Metro.YAW + u.theta, w = u.w, kind = u.kind, seed = u.seed })
			end
		end
	end
	return out
end

-- A bench: wooden slats on two iron legs, a slatted back. turn 0: seat along u, back to -v.
local function bench(out: { Piece }, u: number, v: number, y: number, turn: number)
	local function at(du: number, dv: number): (number, number)
		return u + du * math.cos(turn) + dv * math.sin(turn), v - du * math.sin(turn) + dv * math.cos(turn)
	end
	for i = 0, 2 do
		local su, sv = at(0, -0.6 + i * 0.6)
		table.insert(out, { n = "Bench", s = "Block", u = su, y = SINK + y + 1.65, v = sv, w = 6.4, h = 0.18, d = 0.5, ry = turn, c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = i == 1 })
	end
	for i = 0, 1 do
		local bu, bv = at(0, -1.05)
		table.insert(out, { n = "BenchBack", s = "Block", u = bu, y = SINK + y + 2.3 + i * 0.7, v = bv, w = 6.4, h = 0.45, d = 0.15, ry = turn, c = "#8d6e63", m = "WoodPlanks", lod = "near" })
	end
	for _, a in { -2.7, 2.7 } do
		local lu, lv = at(a, -0.3)
		table.insert(out, { n = "BenchLeg", s = "Block", u = lu, y = SINK + y + 0.8, v = lv, w = 0.3, h = 1.6, d = 1.6, ry = turn, c = "#263238", m = "Metal", lod = "near" })
		local ku, kv = at(a, -1.05)
		table.insert(out, { n = "BenchLeg", s = "Block", u = ku, y = SINK + y + 2.2, v = kv, w = 0.3, h = 1.6, d = 0.2, ry = turn, c = "#263238", m = "Metal", lod = "near" })
	end
end

-- One of the game's own models on the city's streets: name (a Catalog model, or "car" for a
-- traffic car picked by seed), at (u, v) in the city's frame, y over the street's top, turned turn
-- from the city's frame; drawn within reach studs.
export type Prop = { name: string, u: number, v: number, y: number, turn: number, seed: number, scale: number, reach: number }

-- A block's sidewalk, street furniture and (for a park) its lawn, in the block's frame.
local function furniture(b: Block, winter: boolean, props: { Prop }?): { Piece }
	local out: { Piece } = {}
	-- The game's own models (cars, trees, lamps, hydrants...), for client/CityProps, in the block's frame.
	local function prop(name: string, u: number, v: number, y: number, turn: number, extra: { [string]: any }?)
		if props then
			local q: Prop = { name = name, u = b.u + u, v = b.v + v, y = y, turn = turn, seed = 0, scale = 1, reach = 320 }
			if extra then
				for k, x in extra do
					(q :: any)[k] = x
				end
			end
			table.insert(props, q)
		end
	end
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
			-- (Which way the street is from here, for what faces it: a lamp's arm, a parked car.)
			local toStreet = if side == 1 then 0 elseif side == 2 then math.pi elseif side == 3 then HALF_PI else -HALF_PI
			if k % 3 == 1 then
				-- A street lamp, its arm out over the road, and a bin at its foot.
				prop("prop:lamp", u, v, curb, toStreet)
				if hash(seed * 4 + side, k + 20) < 0.45 then
					local du, dv = if side >= 3 then 0 else 3.2, if side <= 2 then 0 else 3.2
					prop("prop:bin", u + du, v + dv, curb, toStreet)
				end
			elseif hash(seed * 4 + side, k) < 0.3 then
				-- A car parked at the kerb, facing the way the traffic on its side goes, with a meter.
				local out_ = SIDEWALK - 4 - KERB + 3
				local cu = u + (if side >= 3 then (if side == 3 then -out_ else out_) else 0)
				local cv = v + (if side <= 2 then (if side == 1 then -out_ else out_) else 0)
				local facing = if side == 1 then HALF_PI elseif side == 2 then -HALF_PI elseif side == 3 then math.pi else 0
				prop("car", cu, cv, 0, facing, { seed = seed * 100 + side * 30 + k })
				prop("prop:meter", u, v, curb, toStreet)
			elseif hash(seed * 4 + side, k + 90) < 0.6 then
				-- A street tree in a little square of soil.
				table.insert(out, { n = "TreePit", s = "Block", u = u, y = SINK + curb + 0.05, v = v, w = 4.4, h = 0.12, d = 4.4, c = if winter then "#e8eef2" else "#5d4037", m = if winter then "Snow" else "Ground", lod = "near" })
				prop(if hash(seed, k * 7 + side) < 0.25 then "pine@1" else "tree@1", u, v, curb, hash(seed + side, k) * math.pi * 2, { scale = 0.9 + 0.35 * hash(seed + k, side), reach = 700 })
			elseif hash(seed * 4 + side, k + 70) < 0.5 then
				local turn = if side <= 2 then 0 else HALF_PI
				bench(out, u, v, curb, turn)
			else
				local r = hash(seed * 4 + side, k + 130)
				prop(if r < 0.4 then "prop:hydrant" elseif r < 0.6 then "prop:bikes" elseif r < 0.8 then "prop:news" else "prop:planter", u, v, curb, toStreet)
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
			prop(if hash(seed, 260 + k) < 0.3 then "pine@1" else "tree@1", tu, tv, curb + 0.4, hash(seed, 230 + k) * math.pi * 2, { scale = 1.2 + 0.5 * hash(seed, 240 + k), reach = 900 })
		end
		for _, bn in { { 26, 0, HALF_PI }, { -26, 0, HALF_PI }, { 0, 26, 0 }, { 0, -26, 0 } } do
			bench(out, bn[1], bn[2], curb + 0.4, bn[3])
		end
		-- Lamps beside the paths, out past the fountain, their arms over the path.
		for _, a in { -1, 1 } do
			for _, r in { -1, 1 } do
				prop("prop:lamp", a * 9, r * 34, curb + 0.4, a * HALF_PI)
				prop("prop:lamp", r * 34, a * 9, curb + 0.4, if a > 0 then 0 else math.pi)
			end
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
		add(b.u, b.v, furniture(b, winter, nil), 0)
		for _, l in b.lots do
			add(l.u, l.v, building(l, winter), l.h)
			-- (Its solid street floor shows from anywhere: the towers stand on it.)
			out[#out].far = true
		end
	end
	return out
end

-- The game's own models along the streets and in the parks (client/CityProps), in world space:
-- { name, x, y (its foot), z, yaw, seed, scale, reach }.
function Metro.props(): { { [string]: any } }
	local list: { Prop } = {}
	for _, b in blocks() do
		furniture(b, false, list)
	end
	local out = {}
	for _, q in list do
		local x, z = Metro.toWorld(q.u, q.v)
		table.insert(out, { name = q.name, x = x, y = Metro.Y + q.y, z = z, yaw = Metro.YAW + q.turn, seed = q.seed, scale = q.scale, reach = q.reach })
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
