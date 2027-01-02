--!strict
-- A city lot's street floor as a row of walk-in shops, shared by Velora City (shared/Metro) and
-- Downtown Highvale (shared/Downtown). Each street side of a lot is cut into shop units about UNIT
-- wide and DEPTH deep; each gets a glass front with an open door, walls between it and the next,
-- a fascia with its business's sign and an awning. Behind the shops and at corners where two runs
-- meet, the floor is solid. Inside each shop is client/Interiors' (shared/Interiors), built only
-- right by its door.
--
-- Pieces are in the lot's own frame (u, v from its middle), in shared/FarmProps' shape; floor is
-- the y of the shops' floor in that frame and HEIGHT the storey's height above it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Interiors = shared("Interiors")
local ShopNames = shared("ShopNames")
local PropDetail = shared("PropDetail")
local Facades = shared("Facades")

local Storefront = {}

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

type Piece = { [string]: any }
-- lobby: the tower over it is tall enough for a lobby (its first shop on its first street side).
-- district: the part of town it stands in (Storefront.DISTRICTS), which leans its shops' trades
-- and fronts that way; nil for no lean.
-- nth: each shop's number among its kind (Storefront.number), by its place in Storefront.units' list.
export type Lot = { w: number, d: number, seed: number, faces: { { number } }, lobby: boolean?, district: string?, nth: { number }?, row: { any }? }
-- One shop: face { fu, fv } (its outward side), theta (its frame's turn: a along its front, b
-- inward), front { u, v } (its front's middle in the lot's frame), w (its width), seed, kind.
-- nth: its number among the businesses of its kind (its own name, shared/ShopNames), if numbered.
-- side: a shop's second front, on the other street of its corner: a window all along, no door.
-- upper: a building of its own stands over it, flush with its front (shared/Metro's row buildings).
export type Unit = { face: { number }, theta: number, front: { number }, w: number, seed: number, kind: string, district: string?, nth: number?, upper: boolean?, side: boolean? }

-- The parts of town, each with its own lean (see Storefront.style and Storefront.trade):
--   old       Old Town: brick, painted timber and stone fronts; bookshops, tea rooms, bistros
--   market    Market Street: grocers' open fronts, diners and cafes; delis, bagels, juice, flowers
--   downtown  the towers' streets: glass and stone; banks, hotels, galleries, sushi, gyms
--   chinatown pagoda fronts (red lacquer, green tiled eaves, gold-on-red signs); dim sum halls,
--             herbal shops, tea houses, noodle bars, bakeries
--   financial black granite and bronze, lit tickers on the canopies; banks, brokers, jewellers
--   seaport   painted clapboard in harbour colours, rope and life rings, ship's lanterns;
--             fishmongers, chowder and crab shacks, tea rooms, a harbour hotel
Storefront.DISTRICTS = { "old", "market", "downtown", "chinatown", "financial", "seaport" }
local TRADES: { [string]: { string } } = {
	old = { "books", "tea", "bistro", "florist", "boutique", "bagels", "vinyl", "deli" },
	market = { "deli", "bagels", "juice", "florist", "burgers", "tea", "ramen" },
	downtown = { "bank", "hotel", "gallery", "sushi", "gym", "optics", "pharmacy", "shoes" },
	chinatown = { "dimsum", "dimsum", "dimsum", "herbal", "herbal", "tea", "ramen", "bagels", "florist", "games" },
	financial = { "broker", "broker", "broker", "jeweler", "jeweler", "bank", "bank", "hotel", "sushi", "bistro", "shoes" },
	seaport = { "fish", "fish", "fish", "chowder", "chowder", "chowder", "tea", "bistro", "hotel", "books", "florist" },
}
-- How often a shop takes one of its part of town's trades (else any).
local KEEN: { [string]: number } = { chinatown = 0.75, financial = 0.75, seaport = 0.75 }
local LEANS: { [string]: { string } } = {
	old = { "brick", "brick", "timber", "timber", "stone", "cafe", "boutique" },
	market = { "market", "market", "market", "diner", "cafe", "timber", "brick" },
	downtown = { "modern", "modern", "modern", "stone", "stone", "boutique", "cafe", "neon" },
	chinatown = { "pagoda", "pagoda", "pagoda", "pagoda", "neon", "cafe", "timber" },
	financial = { "granite", "granite", "granite", "stone", "stone", "modern" },
	seaport = { "dock", "dock", "dock", "dock", "brick", "timber", "cafe" },
}

Storefront.UNIT = 46 -- about this wide
Storefront.DEPTH = Interiors.DEPTH
Storefront.HEIGHT = 15.6 -- the street floor's storey, floor to the tower's first storey
Storefront.MIN = 22 -- narrower runs are left solid
local GLASS = "#9fc6dc"
local DOOR, TOP = 7, 11.5
-- Corner display windows: the backdrop (a deep, muted shade, so the window reads as a lit room
-- behind glass, never a flat coloured panel) and its glow after dark (a touch warmer, Neon only on
-- the backdrop, behind the goods), the deck's carpet, the risers and plinths, goods and the card.
local DISPLAYS = {
	{ back = "#3b2f28", glow = "#5a4434", deck = "#6d5a4a", riser = "#f4efe6", goods = { "#e53950", "#2f6fe4", "#f6c445", "#f5f5f5" }, card = "#e53950", cardTc = "#ffffff", word = "SALE" },
	{ back = "#26363b", glow = "#3a5157", deck = "#9aa5a8", riser = "#2b3035", goods = { "#f5f5f5", "#9fd3c7", "#385170", "#e0673a" }, card = "#2b3035", cardTc = "#ffffff", word = "NEW IN" },
	{ back = "#3e2228", glow = "#5c343c", deck = "#c9b9a6", riser = "#7a1f2b", goods = { "#f3e6c8", "#b450d6", "#ff8a3d", "#2f6fe4" }, card = "#ffffff", cardTc = "#7a1f2b", word = "OPEN" },
	{ back = "#232a3c", glow = "#363f58", deck = "#b9ae94", riser = "#d9cfa8", goods = { "#16a085", "#e0673a", "#2f6fe4", "#f6c445" }, card = "#163a63", cardTc = "#ffffff", word = "THIS WEEK" },
}

local function onStreet(l: Lot, fu: number, fv: number): boolean
	for _, f in l.faces do
		if f[1] == fu and f[2] == fv then
			return true
		end
	end
	return false
end

-- The shop units along a lot's street sides.
function Storefront.units(l: Lot): { Unit }
	local out: { Unit } = {}
	local D = Storefront.DEPTH
	for fi, f in l.faces do
		local fu, fv = f[1], f[2]
		local theta = math.atan2(-fu, -fv)
		local au, av = math.cos(theta), -math.sin(theta) -- along
		local L = if fv ~= 0 then l.w else l.d
		local half = if fv ~= 0 then l.d / 2 else l.w / 2
		-- Where the run starts and ends: short of the corners shared with another street side.
		local function endOf(sign: number): number
			local eu, ev = math.floor(au * sign + 0.5), math.floor(av * sign + 0.5)
			return if onStreet(l, eu, ev) then D else 1
		end
		local from, to = -L / 2 + endOf(-1), L / 2 - endOf(1)
		local len = to - from
		if len < Storefront.MIN then
			continue
		end
		-- Shops of different widths along the run, as real streets have: narrow ones and wide ones,
		-- none under MIN.
		local rs = l.seed * 100 + fi * 13
		local n = math.max(1, math.floor(len / (28 + 26 * hash(rs, 1)) + 0.5))
		local widths: { number }
		repeat
			local weights, sum = {}, 0
			for k = 1, n do
				weights[k] = 0.55 + hash(rs, 10 + k)
				sum += weights[k]
			end
			widths = {}
			local narrow = false
			for k = 1, n do
				widths[k] = len * weights[k] / sum
				narrow = narrow or widths[k] < Storefront.MIN
			end
			if narrow then
				n -= 1
			end
		until not narrow or n <= 1
		if n <= 1 then
			widths = { len }
		end
		local mid = math.floor((#widths - 1) / 2)
		local at, last = from, ""
		for k = 0, #widths - 1 do
			local uw = widths[k + 1]
			local c = at + uw / 2
			at += uw
			local seed = l.seed * 100 + fi * 13 + k
			local kind = if l.lobby and fi == 1 and k == mid then "lobby" else Storefront.trade(seed, l.district)
			-- Never the same business twice side by side.
			local tries = 0
			while kind == last and kind ~= "lobby" and tries < 5 do
				tries += 1
				kind = Storefront.trade(seed + 977 * tries, l.district)
			end
			last = kind
			table.insert(out, {
				face = f,
				theta = theta,
				front = { fu * half + au * c, fv * half + av * c },
				w = uw,
				seed = seed,
				kind = kind,
				district = l.district,
				upper = l.row ~= nil,
				-- (How far its building over it stands back: shared/Metro rowBuildings.)
				set = if l.sets then l.sets[#out + 1] else nil,
				nth = if l.nth then l.nth[#out + 1] else nil,
			})
		end
	end
	return out
end

-- Numbers every shop on these lots (in this order) among the businesses of its kind, so each has a
-- name of its own (shared/ShopNames): l.nth. Counting up from 0, or (down) from the top of each
-- kind's names, so two towns numbered apart never meet in the middle.
function Storefront.number(lots: { Lot }, down: boolean?)
	local counts: { [string]: number } = {}
	for _, l in lots do
		l.nth = nil
		local nth = {}
		for k, u in Storefront.units(l) do
			local n = counts[u.kind] or 0
			counts[u.kind] = n + 1
			nth[k] = if down then ShopNames.size(u.kind) - 1 - n else n
		end
		l.nth = nth
	end
	-- (The corner shops after all the others, so no shop's name changed when they came.)
	for _, l in lots do
		local own = {}
		for k, u in Storefront.corners(l) do
			repeat
				local n = counts[u.kind] or 0
				counts[u.kind] = n + 1
				own[k] = if down then ShopNames.size(u.kind) - 1 - n else n
				-- (Never "Copper Kettle Kettle".)
				local seen: { [string]: boolean } = {}
				local twice = false
				for word in string.gmatch(string.lower(ShopNames.of(u.kind, own[k]) or ""), "%a%a%a+") do
					twice = twice or seen[word] == true
					seen[word] = true
				end
			until not twice
		end
		(l :: any).cnth = own
	end
end

local GOLD = "#d4a53a"

-- A trade in a word, for small signs.
local SHORT: { [string]: string } = {
	deli = "DELI", ramen = "RAMEN", boutique = "SHOP", gallery = "ART", bagels = "BAKERY", sushi = "SUSHI",
	juice = "JUICE", vinyl = "RECORDS", shoes = "SHOES", optics = "EYES", bistro = "CAFE", games = "GAMES",
	florist = "FLOWERS", tea = "TEA", burgers = "EAT", books = "BOOKS", hotel = "HOTEL", bank = "BANK",
	pharmacy = "PHARMACY", gym = "GYM", lobby = "LOBBY", dimsum = "DIM SUM", herbal = "HERBS", broker = "STOCKS", jeweler = "JEWELS", fish = "FISH", chowder = "CHOWDER",
}

-- ---- Corner shops ------------------------------------------------------------------------------
-- Where two shop runs meet, a shop of its own on the corner, with a front on both streets: its door,
-- sign and awning on one, a deep display window, sign and awning on the other, and a glass corner
-- post between them with the window's centrepiece in it and the trade's word over it.
local POST = 4.6 -- the corner post's width, and how deep the display window is
-- What a corner shop sells, by its part of town (trades with something to put in a window).
local CORNER: { [string]: { string } } = {
	old = { "books", "tea", "boutique", "vinyl", "florist" },
	market = { "bagels", "florist", "tea", "boutique", "shoes" },
	downtown = { "boutique", "shoes", "optics", "jeweler", "books", "games" },
	chinatown = { "herbal", "tea", "florist", "games" },
	financial = { "jeweler", "shoes", "boutique", "tea", "books" },
	seaport = { "books", "tea", "florist", "bagels", "boutique" },
}

-- The shops on a lot's corners (front, face... of the side with the door; side: on its other street).
function Storefront.corners(l: Lot): { any }
	local out = {}
	local D = Storefront.DEPTH
	local W = D - POST
	if (l :: any).garage then
		return out
	end
	local taken: { [string]: boolean } = {}
	for _, u in Storefront.units(l) do
		taken[u.kind] = true
	end
	for i, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		if onStreet(l, c[1], 0) and onStreet(l, 0, c[2]) then
			local seed = l.seed * 100 + 90 + i
			local list = CORNER[l.district or "downtown"] or CORNER.downtown
			local first = math.floor(hash(seed, 71) * #list)
			local kind = list[1 + first % #list]
			for k = 0, #list - 1 do
				local other = list[1 + (first + k) % #list]
				if not taken[other] then
					kind = other
					break
				end
			end
			taken[kind] = true
			local inset = POST + W / 2
			local onU = { face = { c[1], 0 }, front = { c[1] * l.w / 2, c[2] * (l.d / 2 - inset) } }
			local onV = { face = { 0, c[2] }, front = { c[1] * (l.w / 2 - inset), c[2] * l.d / 2 } }
			local door, side = onU, onV
			if hash(seed, 72) < 0.5 then
				door, side = onV, onU
			end
			local own = (l :: any).cnth
			local nth = if own then own[#out + 1] else nil
			local function unit(f: any, isSide: boolean?): any
				return { face = f.face, front = f.front, theta = math.atan2(-f.face[1], -f.face[2]), w = W, seed = seed, kind = kind, district = l.district, nth = nth, side = isSide }
			end
			local u = unit(door)
			u.corner = c
			u.other = unit(side, true)
			table.insert(out, u)
		end
	end
	return out
end

local SMALL = { Cornice = true, Entablature = true, Valance = true, Bracket = true, Chrome = true, Neon = true, ShutterBox = true, TickerBack = true, BladeSign = true, SignBox = true, Stand = true, Column = true, Partition = true }

-- One corner shop's pieces (Storefront.floor). Structure (backdrop, ceiling, glass, post) is
-- "near"; what's on show is "fine".
function Storefront.corner(out: { Piece }, l: Lot, u: any, floor: number)
	local H = Storefront.HEIGHT
	local D = Storefront.DEPTH
	local c = u.corner
	local from = #out + 1
	local style = Storefront.front(out, u, floor)
	Storefront.front(out, u.other, floor)
	for k = from, #out do
		local p = out[k]
		p.biz = nil -- (not one of the businesses players own)
		-- (Two fronts to a shop: the small parts of both only close up.)
		if p.lod == "near" and SMALL[p.n] then
			p.lod = "fine"
		end
	end
	local kind, seed = u.kind, u.seed
	local look = DISPLAYS[1 + math.floor(hash(seed, 1) * #DISPLAYS) % #DISPLAYS]
	local base = math.max(style.riser, 0.8)
	local deck = floor + base - 0.05 -- the display's raised floor, just under the glass's foot
	local side = u.other.face
	local alongU = side[2] ~= 0
	local fu, fv = u.other.front[1], u.other.front[2]
	local cs = if alongU then c[1] else c[2] -- (x grows along the window towards the corner)
	local W = u.w
	-- A block at x along the window, n back from the glass, standing on y0: along x by up by deep.
	local function put(name: string, x: number, n: number, y0: number, along: number, up: number, deep: number, col: string, mat: string?, lod: string?, shape: string?): Piece
		local pu, pv
		if alongU then
			pu, pv = fu + cs * x, fv - side[2] * n
		else
			pu, pv = fu - side[1] * n, fv + cs * x
		end
		local p = { n = name, s = shape or "Block", u = pu, y = y0 + up / 2, v = pv, w = if alongU then along else deep, h = up, d = if alongU then deep else along, c = col, m = mat or "SmoothPlastic", lod = lod or "fine" }
		table.insert(out, p)
		return p
	end
	-- An upright cylinder (its axis up), dia across, standing on y0.
	local function post(name: string, x: number, n: number, y0: number, height: number, dia: number, col: string, mat: string?): Piece
		local p = put(name, x, n, y0, dia, height, dia, col, mat, "fine", "Cylinder")
		p.w, p.h, p.d, p.rz = height, dia, dia, math.pi / 2
		return p
	end
	local function ball(name: string, x: number, n: number, y: number, size: number, col: string, mat: string?): Piece
		return put(name, x, n, y - size / 2, size, size, size, col, mat, "fine", "Ball")
	end
	local function spot(x: number, n: number)
		post("DisplaySpot", x, n, floor + TOP - 0.9, 0.6, 0.7, "#1c1c1c", "Metal")
		ball("DisplayLamp", x, n, floor + TOP - 1.05, 0.45, "#fff1cf", "Neon")
	end
	-- The window's room: backdrop, end wall, floor, ceiling (over the corner post too).
	put("Display", -0.1, POST - 0.25, floor, W - 0.4, TOP, 0.2, look.back, nil, "near").lamp = look.glow
	put("DisplayEnd", -W / 2 + 0.25, POST / 2 + 0.2, floor, 0.4, TOP, POST - 0.4, style.wall, style.wallM, "fine").solid = true
	put("DisplayDeck", 0.05, POST / 2 + 0.2, floor, W - 0.2, base - 0.05, POST - 0.5, look.deck, "Fabric")
	put("DisplayCeiling", POST / 2, POST / 2 + 0.1, floor + TOP - 0.3, W + POST - 0.6, 0.4, POST - 0.3, "#2a2724", nil, "fine")
	-- What's on show, bay by bay.
	local x0, x1 = -W / 2 + 0.9, W / 2 - 0.5
	local bays = 3
	local bw = (x1 - x0) / bays
	local start = math.floor(hash(seed, 30) * 3)
	-- (How its goods are shaped: books and boxes, jars and bottles, or round things.)
	local boxy = if kind == "books" or kind == "shoes" or kind == "vinyl" or kind == "games" then 1 elseif kind == "herbal" or kind == "tea" then 0.25 else 0.5
	for b = 0, bays - 1 do
		local x = x0 + (b + 0.5) * bw
		local k = seed * 7 + b * 31
		local function good(j: number): string
			return look.goods[1 + math.floor(hash(k, 40 + j) * #look.goods) % #look.goods]
		end
		if kind == "boutique" and b ~= start then
			-- Two mannequins on round plinths, dressed in the window's colours.
			for m = -1, 1, 2 do
				local mx, mn = x + m * 1.7, POST * 0.5 + m * 0.4
				post("MannequinPlinth", mx, mn, deck, 0.3, 1.5, look.riser)
				post("MannequinStand", mx, mn, deck + 0.3, 0.8, 0.16, "#b8b8b8", "Metal")
				put("MannequinLegs", mx, mn, deck + 1.1, 1.0, 2.3, 0.55, if m < 0 then "#2b2f36" else good(m), "Fabric")
				put("MannequinBody", mx, mn, deck + 3.4, 1.5, 2.0, 0.75, good(m + 3), "Fabric")
				for e = -1, 1, 2 do
					put("MannequinArm", mx + e * 0.95, mn, deck + 3.55, 0.35, 1.8, 0.4, good(m + 3), "Fabric")
				end
				post("MannequinNeck", mx, mn, deck + 5.4, 0.3, 0.34, "#e6ded2")
				ball("MannequinHead", mx, mn, deck + 6.15, 0.9, "#e6ded2")
			end
		elseif (b + start) % 2 == 0 then
			-- Stepped risers with goods on each, a price tag at the front of each.
			for r = -1, 1 do
				local rh = 0.9 + (1 - math.abs(r)) * 0.9 + (r + 1) * 0.35
				local rx, rn = x + r * 2.3, POST * 0.5
				put("DisplayRiser", rx, rn, deck, 2.1, rh, 1.7, look.riser)
				for g = -1, 1, 2 do
					local gh = 0.9 + 0.9 * hash(k, 10 + r * 3 + g)
					if hash(k, 50 + r * 3 + g) < boxy then
						put("DisplayGood", rx + g * 0.5, rn, deck + rh, 0.8, gh, 0.7, good(r * 3 + g))
					else
						post("DisplayGood", rx + g * 0.5, rn, deck + rh, gh + 0.3, 0.6, good(r * 3 + g), "Glass")
					end
				end
				put("PriceTag", rx, rn - 0.88, deck + rh - 0.45, 0.7, 0.35, 0.05, "#fafafa")
			end
		else
			-- Shelves on the backdrop, each laid with goods.
			for s = 0, 2 do
				local sy = deck + 0.9 + s * 2.2
				put("DisplayShelf", x, POST - 0.95, sy, bw - 1.2, 0.2, 1.1, look.riser, "Wood")
				local n = 5
				for i = 0, n - 1 do
					local gx = x - (bw - 2) / 2 + (i + 0.5) * (bw - 2) / n
					local gh = 0.8 + 0.6 * hash(k, 60 + s * 5 + i)
					if hash(k, 90 + s * 5 + i) < boxy then
						put("DisplayGood", gx, POST - 0.95, sy + 0.2, 0.85, gh, 0.7, good(s * 5 + i))
					else
						post("DisplayGood", gx, POST - 0.95, sy + 0.2, gh + 0.1, 0.6, good(s * 5 + i), "Glass")
					end
				end
			end
		end
		spot(x, 1.5)
	end
	-- The corner post: a plinth, glass on both streets round its outer edge, a block over it with the
	-- trade's word on both faces, a moulding along its head.
	local hx, hn = W / 2 + POST / 2, POST / 2
	local function block(name: string, y0: number, up: number, proud: number, col: string, mat: string?, lod: string): Piece
		local p = put(name, hx + proud / 2, hn - proud / 2, y0, POST + proud, up, POST + proud, col, mat, lod)
		p.solid = true
		return p
	end
	block("PostBase", floor, base + 0.06, 0.5, style.wall, style.wallM, "near")
	block("PostHead", floor + TOP, H - TOP - 0.2, 0.9, style.fascia, style.fasciaM, "near")
	block("PostCap", floor + H - 0.72, 0.78, 1.5, style.frame, style.frameM, "fine")
	put("PostFoot", hx + 0.38, hn - 0.38, floor, POST + 0.66, 0.5, POST + 0.66, style.frame, style.frameM, "fine")
	local y0, gh = floor + base + 0.06, TOP - base - 0.06
	put("Post", W / 2 + POST - 0.45, 0.45, y0, 0.9, gh, 0.9, style.frame, style.frameM, "near").solid = true
	local gw = POST - 0.9
	local g1 = put("Glass", W / 2 + gw / 2, 0.15, y0, gw, gh, 0.3, GLASS, "Glass", "near")
	local g2 = put("Glass", W / 2 + POST - 0.15, 0.9 + gw / 2, y0, 0.3, gh, gw, GLASS, "Glass", "near")
	g1.t, g2.t, g1.solid, g2.solid = 0.55, 0.55, true, true
	-- (Its word: lettered as its signs are.)
	local sign = style.sign
	for _, f in { u.face, side } do
		local wide, high, out_ = POST - 0.5, H - TOP - 1.3, 0.9 + 0.12
		local cu, cv = c[1] * (l.w / 2 - POST / 2), c[2] * (l.d / 2 - POST / 2)
		table.insert(out, {
			n = "ShopSign", s = "Block",
			u = if f[1] ~= 0 then c[1] * (l.w / 2 + out_) else cu + c[1] * 0.45,
			v = if f[2] ~= 0 then c[2] * (l.d / 2 + out_) else cv + c[2] * 0.45,
			y = floor + TOP + 0.35 + high / 2, w = wide, h = high, d = 0.24, ry = math.atan2(-f[1], -f[2]),
			c = sign.plate or style.fascia, m = if sign.plate then sign.plateM else style.fasciaM, lod = "fine",
			text = if kind == "optics" then "OPTICS" else SHORT[kind] or sign.name, font = sign.font, tc = sign.tc, ts = sign.ts, glow = sign.glow, pad = 0.14,
		})
	end
	-- The centrepiece in it, on a two-tier plinth under its own spotlight.
	local top = floor + base + 0.06
	post("HeroPlinth", hx, hn, top, 0.5, 2.9, look.riser)
	post("HeroPlinth", hx, hn, top + 0.5, 0.4, 2.2, look.card)
	local y = top + 0.9
	local g = look.goods
	if kind == "games" then
		-- A toy car.
		put("HeroCar", hx, hn, y + 0.3, 2.0, 0.55, 1.0, g[1])
		put("HeroCabin", hx - 0.1, hn, y + 0.85, 1.1, 0.45, 0.9, "#cfe3ee", "Glass")
		for e = -1, 1, 2 do
			for f = -1, 1, 2 do
				local wh = put("HeroWheel", hx + e * 0.65, hn + f * 0.5, y, 0.5, 0.5, 0.2, "#1b1b1b", nil, "fine", "Cylinder")
				wh.w, wh.h, wh.d, wh.ry = 0.2, 0.5, 0.5, if alongU then math.pi / 2 else 0
			end
		end
	elseif kind == "books" then
		-- A twisting stack of books.
		for i = 0, 6 do
			put("HeroBook", hx, hn, y + i * 0.42, 1.7 - i * 0.07, 0.4, 1.2, g[1 + i % #g]).ry = i * 0.35
		end
	elseif kind == "florist" then
		-- A tall vase of flowers.
		post("HeroVase", hx, hn, y, 1.5, 0.9, g[2], "Glass")
		for i = 0, 6 do
			local a = i / 6 * math.pi * 2
			local r = if i == 6 then 0 else 0.65
			ball("HeroBloom", hx + math.cos(a) * r, hn + math.sin(a) * r, y + 2.2 + (i % 2) * 0.35 + (if i == 6 then 0.5 else 0), 0.75, ({ "#e53950", "#f6c445", "#f48fb1", "#ffffff" })[1 + i % 4], "Fabric")
		end
		ball("HeroLeaves", hx, hn, y + 1.9, 1.3, "#4c8a3f", "Fabric")
	elseif kind == "jeweler" then
		-- A necklace bust with a stone.
		post("HeroStand", hx, hn, y, 1.2, 0.5, "#1b1b1f")
		ball("HeroBust", hx, hn, y + 1.9, 1.7, "#1b1b1f", "Fabric")
		put("HeroSetting", hx, hn - 0.85, y + 1.4, 0.55, 0.55, 0.2, GOLD, "Metal").rz = math.pi / 4
		ball("HeroStone", hx, hn - 0.98, y + 1.67, 0.42, "#58c6ff", "Glass")
	elseif kind == "vinyl" then
		-- A gold disc standing on edge.
		local disc = put("HeroDisc", hx, hn, y, 2.5, 2.5, 0.14, GOLD, "Metal", "fine", "Cylinder")
		disc.w, disc.h, disc.d, disc.ry = 0.14, 2.5, 2.5, if alongU then math.pi / 2 else 0
		local label = put("HeroLabel", hx, hn, y + 0.85, 0.8, 0.8, 0.22, g[1], nil, "fine", "Cylinder")
		label.w, label.h, label.d, label.ry = 0.22, 0.8, 0.8, disc.ry
	elseif kind == "tea" or kind == "herbal" then
		-- A big teapot, a cup by it.
		ball("HeroPot", hx - 0.2, hn, y + 0.85, 1.7, g[3], "Glass")
		post("HeroLid", hx - 0.2, hn, y + 1.55, 0.2, 0.9, GOLD, "Metal")
		ball("HeroKnob", hx - 0.2, hn, y + 1.85, 0.32, GOLD, "Metal")
		put("HeroSpout", hx + 0.8, hn, y + 0.6, 0.3, 1.0, 0.3, g[3]).rz = if alongU then -cs * 0.6 else nil
		for i = 0, 1 do
			put("HeroHandle", hx - 1.15, hn, y + 0.45 + i * 0.75, 0.5, 0.18, 0.2, GOLD, "Metal")
		end
		put("HeroHandle", hx - 1.4, hn, y + 0.45, 0.18, 0.93, 0.2, GOLD, "Metal")
	elseif kind == "bagels" then
		-- A three-tier cake.
		for i = 0, 2 do
			post("HeroCake", hx, hn, y + i * 0.85, 0.8, 2.0 - i * 0.55, ({ "#f7d9e3", "#ffffff", "#f7d9e3" })[i + 1])
			post("HeroIcing", hx, hn, y + i * 0.85 + 0.68, 0.17, 2.08 - i * 0.55, "#c2185b")
		end
		ball("HeroCherry", hx, hn, y + 2.7, 0.4, "#d32f2f")
	else
		-- Gift boxes in a stack, ribboned.
		for i = 0, 2 do
			local s = 1.7 - i * 0.42
			put("HeroBox", hx, hn, y + i * 0.95, s, 0.95, s, g[1 + i % #g]).ry = i * 0.3
			put("HeroRibbon", hx, hn, y + i * 0.95 + 0.02, 0.28, 0.96, s + 0.06, GOLD, "Fabric").ry = i * 0.3
		end
		ball("HeroBow", hx, hn, y + 3.0, 0.5, GOLD, "Fabric")
	end
	spot(hx, hn)
end

-- The street floor's pieces, added to out:
--   mid:  one solid block (drawn from far off)
--   near: the solid core behind the shops and corners, and each shop's front: glass either side
--         of an open door, pillars, the walls between shops, a fascia, sign, awning and mat
-- wall: the walls' colour; base: the far block's colour.
function Storefront.floor(out: { Piece }, l: Lot, floor: number, wall: string, base: string)
	local w, d = l.w, l.d
	local H = Storefront.HEIGHT
	local D = Storefront.DEPTH
	local mid = floor + H / 2
	table.insert(out, { n = "Base", s = "Block", u = 0, y = mid, v = 0, w = w, h = H, d = d, c = base, lod = "mid", solid = true })
	local u0 = -w / 2 + (if onStreet(l, -1, 0) then D else 0)
	local u1 = w / 2 - (if onStreet(l, 1, 0) then D else 0)
	local v0 = -d / 2 + (if onStreet(l, 0, -1) then D else 0)
	local v1 = d / 2 - (if onStreet(l, 0, 1) then D else 0)
	if u1 - u0 > 1 and v1 - v0 > 1 then
		table.insert(out, { n = "Core", s = "Block", u = (u0 + u1) / 2, y = mid, v = (v0 + v1) / 2, w = u1 - u0, h = H, d = v1 - v0, c = wall, lod = "near", solid = true })
	end
	-- Where two shop runs meet, a shop on the corner with a front on both streets.
	for _, u in Storefront.corners(l) do
		Storefront.corner(out, l, u, floor)
	end
	-- A run too short for shops is solid wall too (Storefront.units skips it).
	local made: { [string]: boolean } = {}
	local list = Storefront.units(l)
	for _, u in list do
		made[`{u.face[1]},{u.face[2]}`] = true
	end
	for _, f in l.faces do
		if not made[`{f[1]},{f[2]}`] then
			local alongU = f[2] ~= 0
			local du, dv = f[1] * (w / 2 - D / 2), f[2] * (d / 2 - D / 2)
			table.insert(out, { n = "Shut", s = "Block", u = du, y = mid, v = dv, w = if alongU then w else D, h = H, d = if alongU then D else d, c = wall, lod = "near", solid = true })
		end
	end
	for _, u in list do
		Storefront.front(out, u, floor)
	end
end

-- ---- Shopfronts -------------------------------------------------------------------------------
-- Every shop gets its own front, in one of these styles, so a street reads as many businesses
-- side by side rather than one smooth wall:
--   brick     brick piers with stone caps, a painted timber front: low panel, glazing bars, a
--             moulded fascia with a cornice, often a striped canvas awning
--   timber    a painted wooden shopfront: carved pilasters with capitals, panelled riser, deep
--             moulded fascia, a plain canvas awning
--   modern    flush stone or concrete frame, full-height glass on slim black bars, a steel canopy
--   market    an open-fronted grocer's look: roller-shutter box, a deep striped awning, crates of
--             produce on stands out front
--   diner     tiled riser, chrome bands, enamel panels, a round-cornered look
--   stone     stone columns either side, a heavy entablature, bronze frames (banks, hotels)
--   cafe      a dark painted front, a black awning with a valance, a table and chairs out front
--   boutique  pale plaster, tall slender glazing with gold trim, a scalloped awning
--   neon      dark tiles, tinted glass, neon strips round the fascia (games, records)
-- Which style: by the business (a bank looks like a bank), else by the shop's seed.
--   pagoda    red lacquer columns, dark lattice glazing, a green glazed-tile eave with turned-up
--             ends, gold letters on a red board, a tall sign down the front, lanterns by the door
--   granite   polished black granite piers with bronze fins, tall clear glass in bronze, gilded
--             letters on black glass, a bronze canopy carrying a lit stock ticker
--   dock      painted clapboard in harbour colours with white trim, a rope along the fascia, a
--             striped awning, a ship's lantern by the door, a life ring, crates and a barrel out front
Storefront.STYLES = { "brick", "timber", "modern", "market", "diner", "stone", "cafe", "boutique", "neon", "pagoda", "granite", "dock" }
local LIKES: { [string]: { string } } = {
	deli = { "market", "brick" },
	ramen = { "cafe", "timber" },
	boutique = { "boutique", "timber" },
	gallery = { "modern", "boutique" },
	bagels = { "market", "brick", "timber" },
	sushi = { "modern", "cafe" },
	juice = { "market", "modern", "cafe" },
	vinyl = { "neon", "brick" },
	shoes = { "boutique", "modern" },
	optics = { "modern", "boutique" },
	bistro = { "cafe", "timber", "brick" },
	games = { "neon" },
	florist = { "market", "timber" },
	tea = { "cafe", "timber" },
	burgers = { "diner", "neon" },
	books = { "timber", "brick" },
	hotel = { "stone", "modern" },
	bank = { "stone" },
	pharmacy = { "modern" },
	gym = { "modern", "brick" },
	lobby = { "stone", "modern" },
	dimsum = { "pagoda" },
	broker = { "granite", "modern" },
	jeweler = { "granite", "stone" },
	fish = { "dock", "market" },
	chowder = { "dock", "diner" },
	herbal = { "pagoda", "timber" },
}
function Storefront.style(kind: string, seed: number, district: string?): string
	local likes = LIKES[kind]
	local lean = district and LEANS[district]
	if lean and not (kind == "bank" or kind == "lobby" or kind == "games") and hash(seed, 34) < 0.65 then
		-- The part of town sets the look (a bank stays a bank, an arcade an arcade).
		return lean[1 + math.floor(hash(seed, 35) * #lean)]
	end
	if likes and hash(seed, 31) < 0.8 then
		return likes[1 + math.floor(hash(seed, 32) * #likes)]
	end
	local any = { "brick", "timber", "modern", "cafe", "boutique", "brick" }
	return any[1 + math.floor(hash(seed, 33) * #any)]
end

-- A shop's trade: half the time one its part of town is known for, else any.
function Storefront.trade(seed: number, district: string?): string
	local list = district and TRADES[district]
	if list and hash(seed, 36) < (KEEN[district :: string] or 0.5) then
		return list[1 + math.floor(hash(seed, 37) * #list)]
	end
	return Interiors.pick(seed)
end

-- How well letters in colour a read on b: 1 (not at all) to 21 (black on white); 3 is the least for
-- big letters.
function Storefront.contrast(a: string, b: string): number
	local function bright(hex: string): number
		local sum = 0
		for i, share in { 0.2126, 0.7152, 0.0722 } do
			local c = (tonumber(string.sub(hex, i * 2, i * 2 + 1), 16) or 0) / 255
			sum += share * (if c <= 0.03928 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4)
		end
		return sum
	end
	local x, y = bright(a), bright(b)
	return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end
-- A sign's letters on a board: its own colour, or near black (or white) where that wouldn't read.
local function readable(tc: string, on: string): (string, boolean)
	if Storefront.contrast(tc, on) >= 3 then
		return tc, true
	end
	return if Storefront.contrast("#1b1712", on) >= 4.5 then "#1b1712" else "#fffaf0", false
end

local function pick(list: { string }, seed: number, k: number): string
	return list[1 + math.floor(hash(seed, k) * #list)]
end
local BRICKS = { "#8e4330", "#a8573c", "#7a3b2a", "#9a4a32", "#b06a4a", "#6e3426" }
local PAINT = { "#1f4d3a", "#7b1f1f", "#0d2a4a", "#2b2b2b", "#3e2a5a", "#5a3a22", "#1d5b5e", "#6b2d3e" }
local PASTEL = { "#e7c9c3", "#e9dcc0", "#cfe0d6", "#d9e3ec", "#f1e4ef", "#efe3c8", "#e0d4e8" }
local STONE = { "#e6dfd2", "#d9c7a5", "#cfc6b6", "#e8e2d4" }
local CONCRETE = { "#d8d6d0", "#bfc2c4", "#2d3033", "#e4e1da", "#9ea3a8" }
local CANVAS = { { "#2e7d32", "#f5f1e6" }, { "#c62828", "#fdf6e3" }, { "#1565c0", "#f5f5f5" }, { "#f9a825", "#fffdf5" }, { "#6a1b9a", "#ffffff" }, { "#00695c", "#f5f1e6" }, { "#d84315", "#fff8e1" }, { "#263238", "#eceff1" } }
local CREAM = "#e8e0d2"
-- Chinatown's pagoda fronts: lacquer reds, gold, glazed tiles ({ eave, ridge and edge }).
local LACQUER = { "#a8231d", "#8e1b17", "#9e2a22", "#b52a20" }
-- The Seaport's clapboard: harbour colours, white trim, rope.
local HARBOUR = { "#2f5d7c", "#b3261e", "#e0b23c", "#3f7f6e", "#1d3346", "#6fa3b8", "#e07b24" }
-- (Of them, the ones too pale to read as letters on a white board: lettered in navy instead.)
local PALE: { [string]: boolean } = { ["#e0b23c"] = true, ["#6fa3b8"] = true, ["#e07b24"] = true }
local TRIM, ROPE = "#f4f1ea", "#c8a870"
-- The Financial District's granite fronts: bronze, and the market's prices on their tickers.
local BRONZE = "#9c7a42"
local function quote(sym: string, ch: number): string
	local up = ch >= 0
	return `<font color="{if up then "#2ee88a" else "#ff5a5a"}">{sym} {if up then "+" else ""}{string.format("%.1f", ch)}%</font>`
end
Storefront.TICKER = table.concat({
	quote("MRD", 2.4), quote("CRTP", 1.8), quote("HVLE", -0.6), quote("TURBO", 3.1), quote("RUSTY", 0.9),
	quote("LUCKY", 7.7), quote("GEMS", 4.2), quote("DRFT", -1.2), quote("KART", 0.5), quote("RACE", 2.2),
	quote("FARM", -0.3), quote("TIRE", 1.4),
}, "     ") .. "     "
local TILES = { { "#2f7d57", "#1f5e40" }, { "#2a6f6a", "#1d514e" }, { "#c9871f", "#9a6414" }, { "#3d7a3a", "#2a5a28" } }
-- Bold sign colours (lightboxes): every business picks its own.
local BRANDS = { "#e53935", "#1e88e5", "#43a047", "#8e24aa", "#fb8c00", "#00897b", "#d81b60", "#3949ab", "#f4511e", "#6d4c41", "#00acc1", "#c0ca33" }

-- Every business's name, invented, by kind (a shop picks one by its seed). Each says what it is.
local NAMES: { [string]: { string } } = {
	deli = { "Mario's Deli", "Sal & Rosa Deli", "Corner Deli", "Brickyard Deli", "Lucky Pickle Deli", "Stacks Deli" },
	ramen = { "Mori Ramen", "Hikari Noodle Bar", "Slurp Ramen", "Noodle Lab", "Golden Broth", "Kumo Ramen" },
	boutique = { "Maison Clemence", "Velvet & Vine", "Atelier Rue", "Saffron Lane", "Bluebird Boutique", "Thread & Bloom" },
	gallery = { "Gallery Nine", "The White Room", "Lumen Gallery", "Canvas & Co", "Studio Ardent", "North Light Gallery" },
	bagels = { "Bagel Brothers", "Golden Crust Bakery", "Rise & Roll", "Hole Lot Bagels", "Morning Bagel Co", "Dough Bros" },
	sushi = { "Koen Sushi", "Tide Sushi Bar", "Umi Sushi", "Sakana House", "Blue Fin Sushi", "Roll Call Sushi" },
	juice = { "Squeeze Juice Bar", "Greenleaf Juicery", "Citrus Club", "Blend & Co", "Peel Juice Bar", "Sunny Press" },
	vinyl = { "Groove Records", "Needle Drop Vinyl", "B Side Records", "Spin City Vinyl", "Wax Works", "Low End Records" },
	shoes = { "Stride Shoes", "Lace & Last", "Kicks Corner", "Sole Society", "Heel & Toe", "Step Up Shoes" },
	optics = { "Nova Optics", "Clear View Opticians", "Lens & Frame", "Bright Eyes Optical", "Iris Optics", "Focal Point" },
	bistro = { "Bistro Margaux", "Little Ember Bistro", "Copper Pot", "The Olive Table", "Cafe Lumiere", "Juniper Bistro" },
	games = { "Pixel Pit", "Level Up Games", "Arcade Zone", "Joystick Junction", "Power Up Games", "Boss Fight Arcade" },
	florist = { "Bloom & Stem", "Petal Pushers", "Wildflower Co", "Fern & Fig", "The Rose Cart", "Daisy Chain Florist" },
	tea = { "Jade Tea House", "Steep & Co", "Leaf Tea House", "Kettle Corner", "Matcha Moon", "Twin Pines Tea" },
	burgers = { "Rosie's Diner", "Patty Wagon", "Big Stack Burgers", "Grill Sergeant", "Bun Run", "Route 9 Diner" },
	books = { "Hollis & Finch Books", "Dog Ear Books", "Paper Lantern Books", "Chapter One", "Ink & Oak Books", "Second Shelf" },
	hotel = { "Hotel Velora", "The Ashford Hotel", "Grand Larkin Hotel", "Hotel Belvedere", "The Harbor Inn", "Hotel Corvina" },
	bank = { "Velora Trust", "Harbor Savings Bank", "First Union Bank", "Granite State Bank", "Civic Bank", "Keystone Savings" },
	pharmacy = { "Corner Pharmacy", "Wellspring Pharmacy", "Green Cross Pharmacy", "City Chemist", "Care Plus Pharmacy", "Remedy Pharmacy" },
	gym = { "Iron House Gym", "Pulse Fitness", "Peak Gym", "Flex Factory", "Momentum Gym", "Core Club" },
	dimsum = { "Golden Dragon Dim Sum", "Jade Garden", "Lucky Star Dim Sum", "Red Lantern Teahouse", "Phoenix Palace", "Lotus Dim Sum" },
	herbal = { "Chen Herbal Shop", "Jade Root Herbs", "Golden Lotus Herbs", "Wong Apothecary", "Five Treasures Herbs", "Old Pine Herbs" },
	broker = { "Velora Capital", "Bullseye Brokers", "Summit Securities", "Golden Ledger", "Ironclad Investments", "Bluechip & Co" },
	jeweler = { "Diamond Dome", "Carat Club", "Gilded Gem", "Sparkle & Stone", "The Ring Vault", "Goldleaf Jewels" },
	fish = { "Pier Fish Co", "Gull Point Seafood", "Tidewater Fish", "Saltwind Fishmongers", "Blue Harbor Fish", "Net and Hook" },
	chowder = { "Pier Chowder House", "Crabby Jack's", "Lobster Pot", "The Galley", "Clam Cove", "Anchor Fry House" },
	lobby = { "One Velora Plaza", "Harbor Tower", "Skyline Center", "Lexington Tower", "Atlas Building", "Crown Plaza Tower" },
}
-- With nth (Storefront.number) the shop's own name, never another's (shared/ShopNames).
function Storefront.name(kind: string, seed: number, nth: number?): string
	if nth then
		local own = ShopNames.of(kind, nth)
		if own then
			return own
		end
	end
	local list = NAMES[kind]
	if not list then
		return (Interiors.KINDS[kind] :: any).label
	end
	return list[1 + math.floor(hash(seed, 51) * #list)]
end

-- A shop's signs: its name and how it's lettered, by its front's style. Each field is optional:
--   font, tc (letters), ts (outline colour, "none" for none), glow (lit), pad (margin, of height)
--   plate / plateM   a board behind the letters (none: letters straight on the fascia)
--   blade            words on a board hung out on a bracket (bladeC, bladeTc, bladeFont)
--   box              words on a lit lightbox on a bracket (boxTc)
--   glass            words on the glass by the door (glassFont, glassTc)
--   tag              a line for the awning's valance
export type Sign = { [string]: any }
local FOOD = { deli = true, ramen = true, bagels = true, sushi = true, juice = true, bistro = true, tea = true, burgers = true, dimsum = true, fish = true, chowder = true }
function Storefront.sign(kind: string, seed: number, style: string, nth: number?): Sign
	local name = Storefront.name(kind, seed, nth)
	local short = SHORT[kind] or name
	local r = hash(seed, 52)
	if style == "brick" then
		-- Painted lettering on the timber fascia: gold or cream serif, a blade sign half the time.
		return { name = name, font = if r < 0.5 then "Merriweather" else "Garamond", tc = if r < 0.7 then "#e8c66a" else "#f3ead7", ts = "#2b1d10", pad = 0.12, blade = if hash(seed, 53) < 0.5 then short else nil, bladeTc = "#7b1f1f" }
	elseif style == "timber" then
		return { name = name, font = if r < 0.5 then "Garamond" else "Merriweather", tc = "#f3ead7", ts = "#1b1b1b", pad = 0.12, glass = if hash(seed, 54) < 0.6 then short else nil }
	elseif style == "modern" then
		-- A lit lightbox in the business's own colour, big bold letters with a dark outline.
		local plate = pick(BRANDS, seed, 59)
		return { name = string.upper(name), font = if r < 0.4 then "GothamBlack" elseif r < 0.7 then "LuckiestGuy" else "DenkOne", plate = plate, plateM = "SmoothPlastic", tc = "#ffffff", ts = "#14171a", glow = true, pad = 0.1 }
	elseif style == "market" then
		-- A painted board in big friendly letters; the name again on the awning.
		return { name = string.upper(name), font = if r < 0.4 then "DenkOne" elseif r < 0.7 then "Bangers" else "SpecialElite", plate = "#f3ead7", plateM = "Wood", tc = "#2e2a24", ts = "none", pad = 0.12 }
	elseif style == "diner" then
		-- Neon script over chrome, and a lit lightbox out on a bracket.
		local tube = pick({ "#ff4f8b", "#4ff0ff", "#ffd34f" }, seed, 56)
		return { name = name, font = if r < 0.6 then "Kalam" else "PermanentMarker", plate = pick({ "#12343b", "#1b2447", "#4a1420" }, seed, 62), plateM = "SmoothPlastic", tc = tube, ts = "#16181c", glow = true, pad = 0.05, box = short, boxTc = "#c62828" }
	elseif style == "stone" then
		-- Gilded letters on a deep-coloured panel framed in the stone, lit at night.
		local plate = pick({ "#0d2a4a", "#1f4d3a", "#3b1420", "#1b1b1f", "#2c1f4a" }, seed, 59)
		return { name = string.upper(name), font = if r < 0.5 then "Bodoni" else "Fondamento", plate = plate, plateM = "SmoothPlastic", tc = "#f2c84b", ts = "#3a2a08", glow = true, pad = 0.12 }
	elseif style == "cafe" then
		return { name = string.lower(name), font = "FredokaOne", tc = "#f5f5f5", ts = "none", pad = 0.16, tag = pick(if FOOD[kind] then { "fresh every morning", "open late", "made by hand", "eat in or take away" } else { "come on in", "open late", "chosen by hand", "ask us anything" }, seed, 57), blade = if hash(seed, 58) < 0.35 then short else nil, bladeC = "#1d1d1d", bladeTc = "#f5f5f5", bladeFont = "FredokaOne" }
	elseif style == "boutique" then
		-- Gold script on the fascia and the glass, a brass hanging sign.
		return { name = name, font = if r < 0.5 then "Kalam" else "Fondamento", tc = "#e9c25a", ts = "#2a1d05", pad = 0.08, glass = short, glassFont = "Garamond", blade = string.sub(name, 1, 1), bladeC = "#1d1d1d", bladeTc = "#d9b65a", bladeFont = "Garamond" }
	elseif style == "granite" then
		-- Gilded letters on black glass, lit; the canopy's ticker runs the market's prices.
		return { name = string.upper(name), font = if r < 0.5 then "Bodoni" else "GothamBlack", plate = "#0e0f12", plateM = "Glass", tc = "#ecc96a", ts = "#2a1d05", glow = true, pad = 0.14, ticker = true }
	elseif style == "dock" then
		-- Big friendly painted letters on a white plank board, the trade's word on a board hung out.
		local paint = pick(HARBOUR, seed, 1)
		return { name = string.upper(name), font = if r < 0.5 then "LuckiestGuy" else "DenkOne", plate = TRIM, plateM = "WoodPlanks", tc = if PALE[paint] then "#1d3346" else paint, ts = "none", pad = 0.12, blade = short, bladeC = "#1d3346", bladeTc = TRIM, bladeFont = "LuckiestGuy" }
	elseif style == "pagoda" then
		-- Gold letters on a red lacquer board (or red on gold), lit after dark, and the trade's word
		-- down a tall red sign hung out over the sidewalk.
		local gold = hash(seed, 60) < 0.75
		return { name = string.upper(name), font = if r < 0.5 then "LuckiestGuy" else "Bangers", plate = if gold then pick({ "#a8231d", "#8e1b17", "#b8291f" }, seed, 61) else "#d9a93a", plateM = "SmoothPlastic", tc = if gold then "#f6cf5a" else "#8e1b17", ts = if gold then "#3a1205" else "#f8e3a0", glow = true, pad = 0.1, tall = short }
	elseif style == "neon" then
		local tube = pick({ "#4ff0ff", "#ff4fd8", "#7dff6a", "#ffd34f" }, seed, 5)
		return { name = string.upper(name), font = if r < 0.5 then "Bangers" else "Arcade", tc = tube, ts = "#ffffff", glow = true, pad = 0.08 }
	end
	return { name = name }
end

-- One shop's front, in its own frame (a along the front, b in from the glass), added to out.
-- Returns its look (wall, frame, riser...), for a corner shop's post.
function Storefront.front(out: { Piece }, u: Unit, floor: number): { [string]: any }
	local H = Storefront.HEIGHT
	local D = Storefront.DEPTH
	local DOOR = if u.side then 0 else DOOR
	local th = u.theta
	local au, av = math.cos(th), -math.sin(th)
	local bu, bv = -u.face[1], -u.face[2]
	local W = u.w
	local seed = u.seed
	local style = Storefront.style(u.kind, seed, u.district)
	local function put(p: Piece, a: number, b: number)
		p.u, p.v = u.front[1] + au * a + bu * b, u.front[2] + av * a + bv * b
		p.ry = th + (p.ry or 0)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local function box(n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: Piece?)
		local p: Piece = { n = n, s = "Block", y = floor + y0 + h / 2, w = w, h = h, d = d, c = c, m = m }
		if extra then
			for k, x in extra do
				p[k] = x
			end
		end
		put(p, a, b)
		return p
	end
	-- A wooden crate: the box with its corner posts and braces (shared/PropDetail).
	local function crate(a: number, y0: number, b: number, w: number, h: number, d: number, c: string)
		local p = box("Crate", a, y0, b, w, h, d, c, "WoodPlanks", { lod = "fine" })
		for _, t in PropDetail.crateTrims(p) do
			table.insert(out, t)
		end
	end

	-- The style's parts: wall (piers, partitions), frame (the timber or metal round the glass),
	-- riser (under the glass), pier width and how far they stand out, the fascia's look.
	local wall, wallM, frame, frameM = "#888888", "Concrete", "#37474f", "Metal"
	local riser, riserM = 2.4, "WoodPlanks"
	local pierW, pierOut, pierM = 1.6, 0.8, "Concrete"
	local bars = 7 -- glazing bar spacing (0: none)
	local transom = false
	if style == "brick" then
		wall, wallM = pick(BRICKS, seed, 1), "Brick"
		frame, frameM = pick(PAINT, seed, 2), "WoodPlanks"
		riser, pierW, pierOut, pierM, bars, transom = 2.4, 2.6, 1.4, "Brick", 7, true
	elseif style == "timber" then
		wall, wallM = pick(PASTEL, seed, 1), "Plaster"
		frame, frameM = pick(PAINT, seed, 2), "WoodPlanks"
		riser, pierW, pierOut, pierM, bars, transom = 2.8, 2, 1, "WoodPlanks", 5.5, true
	elseif style == "modern" then
		wall, wallM = pick(CONCRETE, seed, 1), (if hash(seed, 3) < 0.5 then "Limestone" else "Concrete")
		frame, frameM = "#1d2125", "Metal"
		riser, pierW, pierOut, pierM, bars = 0.6, 1.4, 0.5, wallM, 8
	elseif style == "market" then
		wall, wallM = pick(PASTEL, seed, 1), "Plaster"
		frame, frameM = "#5d4a3a", "WoodPlanks"
		riser, pierW, pierOut, pierM, bars = 1.6, 1.8, 0.9, "Plaster", 0
	elseif style == "diner" then
		wall, wallM = "#eef3f2", "SmoothPlastic"
		frame, frameM = "#cfd8dc", "Metal"
		riser, pierW, pierOut, pierM, bars = 3.2, 1.4, 0.6, "SmoothPlastic", 9
	elseif style == "stone" then
		wall, wallM = pick(STONE, seed, 1), "Limestone"
		frame, frameM = "#7a5a2a", "Metal"
		riser, pierW, pierOut, pierM, bars, transom = 1.4, 2.6, 2.2, "Limestone", 0, true
	elseif style == "cafe" then
		wall, wallM = pick({ "#111417", "#1f2a24", "#2a1f1a", "#1a2230" }, seed, 1), "WoodPlanks"
		frame, frameM = wall, "WoodPlanks"
		riser, pierW, pierOut, pierM, bars = 1.6, 1.6, 0.7, "WoodPlanks", 6
	elseif style == "boutique" then
		wall, wallM = pick(PASTEL, seed, 1), "Plaster"
		frame, frameM = "#c9a24a", "Metal"
		riser, pierW, pierOut, pierM, bars, transom = 1.2, 1.8, 0.8, "Plaster", 4.5, true
	elseif style == "dock" then
		wall, wallM = pick(HARBOUR, seed, 1), "WoodPlanks"
		frame, frameM = TRIM, "WoodPlanks"
		riser, pierW, pierOut, pierM, bars, transom = 2.6, 1.8, 0.9, "WoodPlanks", 4.5, true
	elseif style == "granite" then
		wall, wallM = pick({ "#1c1d21", "#24262b", "#2b2622" }, seed, 1), "SmoothPlastic"
		frame, frameM = BRONZE, "Metal"
		riser, pierW, pierOut, pierM, bars, transom = 0.8, 2.6, 1, "SmoothPlastic", 0, true
	elseif style == "pagoda" then
		wall, wallM = pick(LACQUER, seed, 1), "SmoothPlastic"
		frame, frameM = "#3b1f14", "Wood"
		riser, pierW, pierOut, pierM, bars, transom = 1.8, 2.2, 1.2, "SmoothPlastic", 2.2, true
	elseif style == "neon" then
		wall, wallM = pick({ "#14121c", "#1a1426", "#101a22" }, seed, 1), "Slate"
		frame, frameM = "#2b2b33", "Metal"
		riser, pierW, pierOut, pierM, bars = 1, 1.6, 0.6, "Slate", 0
	end

	-- Partitions between this shop and the next (inside, behind the glass line).
	for _, sd in if u.side then {} else { -1, 1 } do
		box("Partition", sd * (W / 2 - 0.36), 0, D / 2 - 0.05, 0.6, H, D - 0.7, wall, wallM, { solid = true })
	end
	-- Piers at the ends, standing out from the glass by pierOut; stone gets round columns.
	for _, sd in { -1, 1 } do
		local a = sd * (W / 2 - pierW / 2)
		if style == "stone" then
			box("Pier", a, 0, 0.2, pierW, H, 1.6, wall, wallM, { solid = true })
			put({ n = "Column", s = "Cylinder", y = floor + (H - 2.6) / 2 + 0.8, w = H - 2.6 - 0.8, h = pierW - 0.4, d = pierW - 0.4, rz = math.pi / 2, c = wall, m = "Marble", solid = true }, a, -pierOut + (pierW - 0.4) / 2)
			box("Plinth", a, 0, -pierOut + (pierW - 0.4) / 2, pierW + 0.2, 0.8, pierW + 0.2, wall, "Limestone", { lod = "fine" })
		elseif style == "pagoda" then
			-- A round red lacquer column on a stone drum, a gold band at its head.
			local cb = -pierOut + (pierW - 0.4) / 2
			box("Pier", a, 0, 0.2, pierW, H, 1.6, wall, wallM, { solid = true })
			put({ n = "Drum", s = "Cylinder", y = floor + 0.45, w = 0.9, h = pierW + 0.3, d = pierW + 0.3, rz = math.pi / 2, c = "#8f8a82", m = "Concrete", lod = "fine" }, a, cb)
			put({ n = "Column", s = "Cylinder", y = floor + (0.9 + TOP) / 2, w = TOP - 0.9, h = pierW - 0.4, d = pierW - 0.4, rz = math.pi / 2, c = wall, m = "SmoothPlastic", solid = true }, a, cb)
			put({ n = "Band", s = "Cylinder", y = floor + TOP - 0.9, w = 0.35, h = pierW - 0.2, d = pierW - 0.2, rz = math.pi / 2, c = GOLD, m = "Metal", lod = "fine" }, a, cb)
		else
			box("Pier", a, 0, (0.2 - pierOut) / 2 + 0.1, pierW, H, pierOut + 0.2, wall, pierM, { solid = true })
			if style == "brick" or style == "timber" then
				-- A stone or carved cap where the fascia meets the pier, and a plinth.
				-- (Its back just inside the pier's, seen from in the shop. Kept to its own shop's side of the party wall: the next shop's cap is another colour.)
				box("PierCap", a - sd * 0.1, TOP - 0.4, -pierOut / 2 - 0.03, pierW + 0.1, 1, pierOut + 0.54, if style == "brick" then CREAM else frame, if style == "brick" then "Limestone" else "WoodPlanks", { lod = "fine" })
				box("Plinth", a - sd * 0.1, 0, -pierOut / 2, pierW + 0.1, 0.9, pierOut + 0.5, if style == "brick" then CREAM else frame, if style == "brick" then "Limestone" else "WoodPlanks", { lod = "fine" })
			end
		end
	end
	local inner = W - 2 * pierW -- between the piers
	-- Under the glass, a riser; the glass either side of the door; the door's frame.
	local pane = (inner - DOOR) / 2
	if pane > 0.5 then
		for _, sd in { -1, 1 } do
			local a = sd * (DOOR / 2 + pane / 2)
			if riser > 0.7 then
				if style == "diner" then
					-- Tiles in two colours, a chrome rail on top.
					local tiles = math.max(2, math.floor(pane / 2.2))
					local tw = pane / tiles
					local ta, tb = pick({ "#c62828", "#1565c0", "#2e7d32", "#212121" }, seed, 4), "#f5f5f5"
					for t = 0, tiles - 1 do
						box("Tile", a - pane / 2 + (t + 0.5) * tw, 0, 0.05, tw, riser, 0.6, if t % 2 == 0 then ta else tb, "CeramicTiles", { lod = "fine" })
					end
					box("Riser", a, 0, 0.3, pane, riser, 0.5, "#eeeeee", "CeramicTiles", { solid = true })
					box("Chrome", a, riser, -0.1, pane, 0.3, 0.8, "#dfe6ea", "Metal", { lod = "fine" })
				else
					box("Riser", a, 0, 0, pane, riser, 0.8, frame, frameM, { solid = true })
					if style == "timber" or style == "brick" then
						-- A raised panel on the riser.
						box("Panel", a, 0.5, -0.45, pane - 1.2, riser - 1, 0.15, frame, frameM, { lod = "fine" })
					end
				end
			end
			local y0 = math.max(riser, 0.3)
			box("Glass", a, y0, 0, pane, TOP - y0, 0.3, if style == "neon" then "#4a4366" else GLASS, "Glass", { t = 0.55, solid = true })
			box("Sill", a, y0 - 0.2, -0.35, pane, 0.25, 0.7, frame, frameM, { lod = "fine" })
			-- Glazing bars.
			if bars > 0 then
				local nb = math.max(1, math.floor(pane / bars + 0.5))
				for k = 1, nb - 1 do
					box("Bar", a - pane / 2 + k * pane / nb, y0, -0.05, 0.3, TOP - y0, 0.45, frame, frameM, { lod = "fine" })
				end
			end
			if transom then
				box("Transom", a, TOP - 2.6, -0.05, pane, 0.35, 0.45, frame, frameM, { lod = "fine" })
			end
		end
	end
	for _, sd in if u.side then { 0 } else { -1, 1 } do
		box("Frame", sd * DOOR / 2, 0, 0, 0.5, TOP, 0.5, frame, frameM, { lod = "fine" })
	end
	box("DoorHead", 0, TOP - 0.5, 0, DOOR + 0.5, 0.5, 0.5, frame, frameM, { lod = "fine" })

	-- Over the glass: the fascia, carrying the business's sign.
	local fasciaOut = 0.8
	local fasciaC, fasciaM = frame, frameM
	if style == "modern" or style == "stone" then
		fasciaC, fasciaM = wall, wallM
	elseif style == "diner" then
		fasciaC, fasciaM = "#f6f1e3", "SmoothPlastic"
	elseif style == "neon" then
		fasciaC, fasciaM = "#1b1b22", "Metal"
	elseif style == "pagoda" then
		fasciaC, fasciaM = wall, "SmoothPlastic"
	elseif style == "granite" then
		fasciaC, fasciaM = wall, "SmoothPlastic"
	end
	-- (Its top a little under the piers' and the cornice's, never level with them: two tops in
	-- one plane flicker seen from above.)
	box("Fascia", 0, TOP, -fasciaOut / 2 + 0.4, inner, H - TOP - 0.15, fasciaOut, fasciaC, fasciaM, { solid = true })
	if style == "brick" or style == "timber" or style == "boutique" then
		-- Mouldings: a cornice over the fascia, a bead under it.
		-- (Standing a little proud of the piers' tops, and its ends just inside the shop's, so it
		-- never overlaps the next shop's cornice or lines up with a pier's side.)
		box("Cornice", 0, H - 0.8, -fasciaOut - 0.2, W - 0.1, 0.9, 1.4, if style == "brick" then CREAM else frame, if style == "brick" then "Limestone" else "WoodPlanks")
		box("Bead", 0, TOP, -fasciaOut - 0.05, inner, 0.35, 0.4, if style == "boutique" then "#c9a24a" else CREAM, if style == "boutique" then "Metal" else "Limestone", { lod = "fine" })
	elseif style == "stone" then
		box("Entablature", 0, TOP - 0.2, -2, W - 0.1, H - TOP + 0.2, 1.6, wall, "Limestone")
		box("Cornice", 0, H - 0.7, -2.6, W - 0.1, 0.8, 2.4, wall, "Limestone")
	elseif style == "diner" then
		box("Chrome", 0, TOP, -fasciaOut - 0.1, inner, 0.3, 0.3, "#dfe6ea", "Metal", { lod = "fine" })
		box("Chrome", 0, H - 0.3, -fasciaOut - 0.1, inner, 0.3, 0.3, "#dfe6ea", "Metal", { lod = "fine" })
	elseif style == "dock" then
		-- A white cornice over the fascia, a rope along its foot.
		box("Cornice", 0, H - 0.7, -fasciaOut - 0.2, W - 0.1, 0.8, 1.2, TRIM, "WoodPlanks")
		put({ n = "Rope", s = "Cylinder", y = floor + TOP + 0.2, w = inner, h = 0.45, d = 0.45, c = ROPE, m = "Fabric", lod = "fine" }, 0, -fasciaOut - 0.15)
	elseif style == "granite" then
		-- Bronze fins up the piers, a bronze band along the fascia's head.
		for _, sd in { -1, 1 } do
			for _, e in { -0.7, 0.7 } do
				box("Fin", sd * (W / 2 - pierW / 2) + e, 0, -pierOut - 0.05, 0.25, H, 0.3, BRONZE, "Metal", { lod = "fine" })
			end
		end
		box("Band", 0, H - 0.5, -fasciaOut - 0.05, inner, 0.4, 0.35, BRONZE, "Metal", { lod = "fine" })
	elseif style == "pagoda" then
		-- Gold beads along the fascia's foot and head.
		box("Bead", 0, TOP, -fasciaOut - 0.05, inner, 0.3, 0.4, GOLD, "Metal", { lod = "fine" })
		box("Bead", 0, H - 0.4, -fasciaOut - 0.05, inner, 0.3, 0.4, GOLD, "Metal", { lod = "fine" })
	elseif style == "neon" then
		-- Neon tubes round the fascia (they glow by night and day).
		local tube = pick({ "#4ff0ff", "#ff4fd8", "#7dff6a", "#ffd34f" }, seed, 5)
		box("Neon", 0, TOP + 0.2, -fasciaOut - 0.1, inner - 0.6, 0.22, 0.22, tube, "Neon")
		box("Neon", 0, H - 0.5, -fasciaOut - 0.1, inner - 0.6, 0.22, 0.22, tube, "Neon")
	end
	local sign = Storefront.sign(u.kind, seed, style, u.nth)
	local name = sign.name
	if not sign.plate then
		-- (Gilt letters on a mustard front read as nothing at all.)
		local tc, same = readable(sign.tc, fasciaC)
		if not same then
			sign.tc, sign.ts = tc, "none"
		end
	end
	local signW = math.min(inner - 3, 26)
	-- (Stone carries its letters on the entablature, which stands further out.)
	local front = if style == "stone" then -3 else -fasciaOut - 0.2
	-- The lettering on the fascia, in the style's way (see Storefront.sign).
	put({ n = "ShopSign", s = "Block", y = floor + TOP + 2.05, w = signW, h = (H - TOP) - 0.9, d = 0.3, c = sign.plate or fasciaC, m = sign.plateM, t = if sign.plate then nil else 1, text = name, font = sign.font, tc = sign.tc, ts = sign.ts, glow = sign.glow, pad = sign.pad, biz = seed }, 0, front)
	-- An iron bracket on the pier at a, holding a hanging board (its middle at b, `wide` along the
	-- arm): a plate on the pier's face, an arm out over the board, a strut from the plate's foot up to
	-- the arm short of the board, two hangers. All of it under the cornice, which stands out over the
	-- pier (a strut through it showed as two broken pieces), and under the wall of the storey above.
	-- Returns the height of the board's top.
	local function hangBracket(a: number, b: number, wide: number, c: string): number
		local face = 0.1 - pierOut -- the pier's front
		local arm, top = H - 1.2, H - 1.5
		local tip = b - wide / 2 + 0.15
		box("BracketPlate", a, arm - 1.35, face - 0.05, 0.6, 1.75, 0.2, c, "Metal", { lod = "fine" })
		box("Bracket", a, arm, (face + tip) / 2, 0.25, 0.25, face - tip, c, "Metal")
		put({ n = "BracketTip", s = "Ball", y = floor + arm + 0.125, w = 0.42, h = 0.42, d = 0.42, c = c, m = "Metal", lod = "fine" }, a, tip)
		-- (Its foot in the plate, its head in the arm.)
		local b0, y0, b1, y1 = face - 0.1, arm - 1.1, b + wide / 2 + 0.3, arm + 0.08
		local rise, run = y1 - y0, b0 - b1
		put({ n = "BracketStrut", s = "Block", y = floor + (y0 + y1) / 2, w = 0.18, h = 0.18, d = math.sqrt(rise * rise + run * run), rx = math.atan2(rise, run), c = c, m = "Metal", lod = "fine" }, a, (b0 + b1) / 2)
		for _, e in { -1, 1 } do
			box("BracketHanger", a, top - 0.05, b + e * wide * 0.32, 0.1, arm - top + 0.1, 0.1, c, "Metal", { lod = "fine" })
		end
		return top
	end
	if sign.blade then
		-- A sign hung out over the sidewalk on an iron bracket, readable both ways along it.
		local side = if hash(seed, 40) < 0.5 then -1 else 1
		local a = side * (W / 2 - pierW / 2)
		local top = hangBracket(a, front - 3.2, 3.4, "#1b1b1b")
		put({ n = "BladeSign", s = "Block", y = floor + top - 1.7, w = 3.4, h = 3.4, d = 0.3, ry = math.pi / 2, c = sign.bladeC or "#f1e3c3", m = "Wood", text = sign.blade, font = sign.bladeFont or sign.font, tc = sign.bladeTc or "#1b1b1b", ts = "none", both = true, pad = 0.15 }, a, front - 3.2)
	end
	if sign.box then
		-- A round-cornered lightbox on a bracket, lit (a diner's EAT).
		local side = if hash(seed, 41) < 0.5 then -1 else 1
		local a = side * (W / 2 - pierW / 2)
		local top = hangBracket(a, front - 3, 4.6, "#cfd8dc")
		put({ n = "SignBox", s = "Block", y = floor + top - 1.7, w = 4.2, h = 3, d = 0.6, ry = math.pi / 2, c = "#fff8e1", m = "SmoothPlastic", text = sign.box, font = "Bangers", tc = sign.boxTc or "#c62828", ts = "none", both = true, glow = true, pad = 0.12 }, a, front - 3)
		put({ n = "SignBoxRim", s = "Block", y = floor + top - 1.7, w = 4.6, h = 3.4, d = 0.4, ry = math.pi / 2, c = sign.boxTc or "#c62828", m = "SmoothPlastic", lod = "fine" }, a, front - 3)
	end
	if sign.glass then
		-- Lettering on the glass beside the door (gold leaf or white), a line under the name.
		local sd = if hash(seed, 42) < 0.5 then -1 else 1
		local pw = (inner - DOOR) / 2
		if pw > 6 then
			put({ n = "GlassSign", s = "Block", y = floor + 6.2, w = pw - 1.6, h = 1.4, d = 0.1, c = "#ffffff", t = 1, text = sign.glass, font = sign.glassFont or "Garamond", tc = sign.glassTc or "#d9b65a", ts = "none", pad = 0.05, lod = "fine" }, sd * (DOOR / 2 + pw / 2), -0.25)
		end
	end

	-- Awnings and canopies.
	local canvas = CANVAS[1 + math.floor(hash(seed, 6) * #CANVAS)]
	local function slope(n: string, w: number, deep: number, c1: string, c2: string?, drop: number, words: Piece?)
		-- A sloped canvas: strips across (alternating when striped), a valance hanging at its edge,
		-- steel arms at the ends.
		local strips = if c2 then math.max(3, math.floor(w / 4)) else 1
		local sw = w / strips
		local tilt = 0.42
		for k = 0, strips - 1 do
			put({ n = n, s = "Block", y = floor + TOP - 0.3 - math.sin(tilt) * deep / 2, w = sw, h = 0.2, d = deep, rx = -tilt, c = if c2 and k % 2 == 1 then c2 else c1, m = "Fabric" }, -w / 2 + (k + 0.5) * sw, -fasciaOut - math.cos(tilt) * deep / 2)
		end
		local valance: Piece = { n = "Valance", s = "Block", y = floor + TOP - 0.3 - math.sin(tilt) * deep - drop / 2, w = w, h = drop, d = 0.15, c = c1, m = "Fabric" }
		if words then
			-- The business's name printed along the valance.
			for k, x in words do
				valance[k] = x
			end
		end
		put(valance, 0, -fasciaOut - math.cos(tilt) * deep)
		for _, sd in { -1, 1 } do
			-- (Each arm beside the canvas's edge, not through it: level with it, they'd flicker.)
			put({ n = "AwningArm", s = "Block", lod = "fine", y = floor + TOP - 0.3 - math.sin(tilt) * deep / 2, w = 0.2, h = 0.2, d = deep, rx = -tilt, c = "#333333", m = "Metal" }, sd * (w / 2 + 0.1), -fasciaOut - math.cos(tilt) * deep / 2)
		end
	end
	if u.kind == "lobby" then
		-- Two flagpoles leaning out over the tower's doors, the city's flag on each.
		for _, sd in { -1, 1 } do
			local a, tilt = sd * math.min(inner / 2 - 0.6, signW / 2 + 3.2), 0.62
			local y0, b0, long = TOP + 1.2, -math.abs(front) - 0.1, 7
			box("FlagSocket", a, y0 - 0.5, b0 + 0.2, 0.9, 1, 1.1, "#8a6a2c", "Metal", { lod = "fine" })
			put({ n = "FlagPole", s = "Block", y = floor + y0 + math.sin(tilt) * long / 2, w = 0.22, h = 0.22, d = long, rx = tilt, c = "#dfe4e7", m = "Metal", lod = "near" }, a, b0 - math.cos(tilt) * long / 2)
			put({ n = "FlagBall", s = "Ball", y = floor + y0 + math.sin(tilt) * long + 0.1, w = 0.55, h = 0.55, d = 0.55, c = "#d9b65a", m = "Metal", lod = "fine" }, a, b0 - math.cos(tilt) * (long + 0.15))
			for k, band in { { "#1d3f72", 1.5 }, { "#f2c84b", 0.5 }, { "#f5f7f8", 1.5 } } do
				-- (Hung from the pole's outer end, its three stripes side by side down from it.)
				local q = long - 0.6 - (if k == 1 then 0.75 elseif k == 2 then 1.75 else 2.75)
				box("Flag", a, y0 + math.sin(tilt) * q - 3.5, b0 - math.cos(tilt) * q, 0.08, 3.4, band[2] * math.cos(tilt) + 0.02, band[1], "Fabric", { lod = "near" })
			end
		end
	end
	if style == "brick" then
		if hash(seed, 7) < 0.6 then
			slope("Awning", inner - 0.6, 5, canvas[1], canvas[2], 0.9)
		end
	elseif style == "timber" then
		slope("Awning", inner - 0.6, 4.6, canvas[1], nil, 0.8, { text = name, font = "Garamond", tc = (readable(canvas[2], canvas[1])), ts = "none", pad = 0.08, biz = seed })
	elseif style == "market" then
		slope("Awning", W - 0.4, 6.4, canvas[1], canvas[2], 1.1, { text = name, font = sign.font, tc = (readable(canvas[2], canvas[1])), ts = "none", pad = 0.06, biz = seed })
		box("ShutterBox", 0, TOP - 0.2, -0.7, inner, 1.4, 1.4, "#9e9e9e", "Metal")
		-- Produce on stands either side of the door.
		for _, sd in if u.side then {} else { -1, 1 } do
			local a = sd * (DOOR / 2 + math.max(pane, 4) / 2)
			local sw2 = math.min(pane - 1, 8)
			if sw2 > 3 then
				box("Stand", a, 0, -1.6, sw2, 2.2, 2.4, "#6d4c41", "WoodPlanks", { solid = true, lod = "near" })
				local fruit = { "#d32f2f", "#fbc02d", "#689f38", "#ff7043", "#8e24aa", "#ffeb3b" }
				for k = 0, math.floor(sw2 / 2.6) - 1 do
					local fa = a - sw2 / 2 + 1.3 + k * 2.6
					crate(fa, 2.2, -1.6, 2.3, 0.9, 2, "#a1774f")
					put({ n = "Produce", s = "Ball", y = floor + 3.25, w = 1.9, h = 0.9, d = 1.6, c = pick(fruit, seed + k, 8 + sd), m = "SmoothPlastic", lod = "fine" }, fa, -1.6)
				end
			end
		end
	elseif style == "modern" then
		box("Canopy", 0, TOP + 0.1, -2.2, inner, 0.35, 4, "#1d2125", "Metal")
	elseif style == "cafe" then
		slope("Awning", inner - 0.6, 5.4, "#1d1d1d", nil, 1, { text = sign.tag, font = "FredokaOne", tc = "#e0e0e0", ts = "none", pad = 0.12 })
		-- A table and two chairs out front, by the door.
		local sd = if hash(seed, 9) < 0.5 then -1 else 1
		local a = sd * (DOOR / 2 + 3.4)
		if pane > 5 then
			put({ n = "Table", s = "Cylinder", y = floor + 2.9, w = 0.15, h = 2.4, d = 2.4, rz = math.pi / 2, c = "#eceff1", m = "Metal", lod = "fine", solid = true }, a, -2.4)
			put({ n = "TableLeg", s = "Cylinder", y = floor + 1.45, w = 2.9, h = 0.2, d = 0.2, rz = math.pi / 2, c = "#263238", m = "Metal", lod = "fine" }, a, -2.4)
			for _, c2 in { -1, 1 } do
				box("Chair", a + c2 * 2, 0, -2.4, 1.1, 1.6, 1.1, "#263238", "Metal", { lod = "fine" })
				box("ChairBack", a + c2 * 2.5, 1.6, -2.4, 0.15, 1.4, 1.1, "#263238", "Metal", { lod = "fine" })
			end
		end
	elseif style == "dock" then
		-- A striped awning in the front's colour; a ship's lantern on a bracket by the door; a life
		-- ring on the pier; a barrel and a crate (or a lobster pot) out front.
		local paint = pick(HARBOUR, seed, 1)
		slope("Awning", inner - 0.6, 4.6, if paint == "#1d3346" then "#2f5d7c" else "#1d3346", nil, 0.9)
		local sd = if hash(seed, 44) < 0.5 then -1 else 1
		local la = sd * (DOOR / 2 + 1.3)
		box("LanternArm", la, 8.6, -0.7, 0.2, 0.2, 1.2, "#1b1b1b", "Metal", { lod = "fine" })
		box("LanternCap", la, 8.25, -1.25, 0.9, 0.35, 0.9, "#1b1b1b", "Metal", { lod = "fine" })
		put({ n = "ShopLantern", s = "Block", y = floor + 7.55, w = 0.75, h = 1.05, d = 0.75, c = "#ffe9b0", m = "Glass", lamp = "#ffcf7a", lod = "fine" }, la, -1.25)
		box("LanternCap", la, 6.85, -1.25, 0.9, 0.18, 0.9, "#c9a24a", "Metal", { lod = "fine" })
		local ra = -sd * (W / 2 - pierW / 2)
		for k = 0, 7 do
			local ang = k / 8 * math.pi * 2
			put({ n = "LifeRing", s = "Block", y = floor + 6.5 + math.sin(ang) * 0.9, w = 0.5, h = 0.75, d = 0.25, rz = ang, c = if k % 2 == 0 then "#e53935" else "#f4f4f2", m = "SmoothPlastic", lod = "fine" }, ra + math.cos(ang) * 0.9, -pierOut - 0.15)
		end
		if pane > 4 then
			local ca = sd * (W / 2 - pierW - 2.2)
			put({ n = "Barrel", s = "Cylinder", y = floor + 1.4, w = 2.8, h = 2, d = 2, rz = math.pi / 2, c = "#7a5a3a", m = "WoodPlanks", lod = "fine" }, ca, -1.6)
			if hash(seed, 45) < 0.5 then
				crate(ca - sd * 2.4, 0, -1.6, 2, 1.6, 2, "#b08a5a")
			else
				box("LobsterPot", ca - sd * 2.4, 0, -1.6, 2.2, 1.4, 2.8, "#35543c", "Fabric", { lod = "fine" })
			end
		end
	elseif style == "granite" then
		-- A bronze canopy on two tie rods, lights under it, its front a lit stock ticker that runs
		-- the market's prices along the street (client/Tickers scrolls it).
		local cw, deep = inner - 0.4, 4.2
		box("Canopy", 0, TOP + 0.1, -fasciaOut - deep / 2, cw, 0.4, deep, BRONZE, "Metal")
		-- (A little proud of the canopy's front, never flush with it.)
		box("TickerBack", 0, TOP - 0.5, -fasciaOut - deep + 0.05, cw, 1.4, 0.3, "#0b0d10", "SmoothPlastic")
		put({ n = "Ticker", s = "Block", y = floor + TOP + 0.2, w = cw - 0.4, h = 1.1, d = 0.1, c = "#0b0d10", m = "SmoothPlastic", text = Storefront.TICKER, rich = true, ticker = true, font = "GothamBlack", tc = "#2ee88a", ts = "none", glow = true, lod = "fine" }, 0, -fasciaOut - deep - 0.15)
		for _, sd in { -1, 1 } do
			put({ n = "TieRod", s = "Block", y = floor + TOP + 2.2, w = 0.15, h = 0.15, d = deep + 0.6, rx = -0.55, c = BRONZE, m = "Metal", lod = "fine" }, sd * (cw / 2 - 1), -fasciaOut - deep / 2 + 0.1)
		end
		local nl = math.max(2, math.floor(cw / 6))
		for k = 0, nl - 1 do
			box("Downlight", -cw / 2 + (k + 0.5) * cw / nl, TOP - 0.05, -fasciaOut - deep / 2, 0.8, 0.15, 0.8, "#fff3d6", "Neon", { lod = "fine" })
		end
		-- The building's number on a bronze plate by the door.
		local plate = box("Number", (DOOR / 2 + 1.2), 7.4, -0.25, 1.6, 0.9, 0.1, BRONZE, "Metal", { lod = "fine" })
		plate.text, plate.font, plate.tc, plate.ts = tostring(10 + seed % 290), "Bodoni", "#1c1d21", "none"
	elseif style == "pagoda" then
		-- A glazed green tile eave over the fascia: a ridge along the wall, rows of round tiles down
		-- the slope, a rounded edge, its ends turned up with gold tips.
		local ew, deep, tilt = W - pierW, 4, 0.38
		local tile = pick(TILES, seed, 62)
		local top = H + 0.9
		box("Ridge", 0, H - 0.1, -0.6, ew + 0.4, 1.3, 0.8, tile[2], "SmoothPlastic", { lod = "fine" })
		local ey, eb = floor + top - math.sin(tilt) * deep / 2, -0.8 - math.cos(tilt) * deep / 2
		put({ n = "Eave", s = "Block", y = ey, w = ew, h = 0.35, d = deep, rx = -tilt, c = tile[1], m = "SmoothPlastic" }, 0, eb)
		local nr = math.floor(ew / 1.6)
		for k = 0, nr - 1 do
			put({ n = "EaveTile", s = "Block", y = ey + 0.28, w = 0.45, h = 0.3, d = deep, rx = -tilt, c = tile[2], m = "SmoothPlastic", lod = "fine" }, -ew / 2 + (k + 0.5) * ew / nr, eb)
		end
		local ly, lb = floor + top - math.sin(tilt) * deep, -0.8 - math.cos(tilt) * deep
		put({ n = "EaveEdge", s = "Cylinder", y = ly, w = ew, h = 0.55, d = 0.55, c = tile[2], m = "SmoothPlastic", lod = "fine" }, 0, lb)
		-- (The upturned tips stay inside the shop's own width: the next shop's tips met them face
		-- to face and flickered.)
		local tipX = math.min(ew / 2 + 0.5, W / 2 - 1.75)
		for _, sd in { -1, 1 } do
			put({ n = "EaveTip", s = "Block", y = ly + 0.45, w = 1.8, h = 0.4, d = 0.9, rz = sd * 0.55, c = tile[2], m = "SmoothPlastic", lod = "fine" }, sd * tipX, lb)
			put({ n = "TipBall", s = "Ball", y = ly + 1.05, w = 0.5, h = 0.5, d = 0.5, c = GOLD, m = "Metal", lod = "fine" }, sd * (tipX + 0.8), lb)
		end
		-- Red lanterns either side of the door, on arms from the fascia's foot (lit after dark).
		for _, sd in { -1, 1 } do
			local a = sd * (if u.side then W / 4 else DOOR / 2 + 1.4)
			box("LanternArm", a, TOP - 0.35, -1.1, 0.2, 0.2, 1.6, "#1b1b1b", "Metal", { lod = "fine" })
			box("LanternHook", a, TOP - 0.85, -1.7, 0.08, 0.55, 0.08, "#1b1b1b", "Metal", { lod = "fine" })
			box("LanternCap", a, TOP - 1.1, -1.7, 0.8, 0.25, 0.8, GOLD, "Metal", { lod = "fine" })
			put({ n = "ShopLantern", s = "Ball", y = floor + TOP - 1.8, w = 1.5, h = 1.3, d = 1.5, c = "#c8302a", m = "SmoothPlastic", lamp = "#ff6b4a", lod = "fine" }, a, -1.7)
			box("LanternCap", a, TOP - 2.7, -1.7, 0.8, 0.25, 0.8, GOLD, "Metal", { lod = "fine" })
			box("Tassel", a, TOP - 3.7, -1.7, 0.16, 1, 0.16, "#e53935", "SmoothPlastic", { lod = "fine" })
		end
		if sign.tall and u.upper then
			-- The trade's word down a tall red sign hung out from the storey above, read both ways
			-- along the street, framed in gold, on two iron brackets.
			local sd = if hash(seed, 43) < 0.5 then -1 else 1
			local a = sd * (W / 2 - 3.2)
			local letters = {}
			for ch in string.gmatch(string.gsub(sign.tall, " ", ""), ".") do
				table.insert(letters, ch)
			end
			local tallH = math.clamp(#letters * 1.5 + 1, 5, 10)
			local y0 = H + 2.2
			-- (Clear of the windows built up close over the shops and their sills, which stand
			-- PROUD + 0.7 out from the wall: hung nearer, the sign was half inside them.)
			local out0 = Facades.PROUD + 0.7 + 0.3
			local tb = -out0 - 1.45
			for _, by in { y0 + 0.6, y0 + tallH - 0.6 } do
				box("TallBracket", a, by, ((u.set or 0) - out0 - 0.2) / 2, 0.25, 0.25, out0 + 0.2 + (u.set or 0), "#1b1b1b", "Metal", { lod = "fine" })
			end
			put({ n = "TallSignRim", s = "Block", y = floor + y0 + tallH / 2, w = 2.9, h = tallH + 0.4, d = 0.3, ry = math.pi / 2, c = GOLD, m = "Metal", lod = "fine" }, a, tb)
			put({ n = "TallSign", s = "Block", y = floor + y0 + tallH / 2, w = 2.5, h = tallH, d = 0.5, ry = math.pi / 2, c = sign.plate, m = "SmoothPlastic", text = table.concat(letters, "\n"), font = sign.font, tc = sign.tc, ts = sign.ts, both = true, glow = true, pad = 0.06, biz = seed, bizTall = true }, a, tb)
		end
	elseif style == "boutique" then
		slope("Awning", math.min(inner - 0.6, 14), 3.6, pick({ "#f8bbd0", "#d1c4e9", "#b2dfdb", "#fff9c4" }, seed, 10), "#ffffff", 0.7)
	end
	if not u.side then
		box("Mat", 0, 0, 1.4, DOOR - 1, 0.1, 2.4, "#4e342e", "Fabric", { lod = "fine" })
	end
	return { wall = wall, wallM = wallM, frame = frame, frameM = frameM, riser = riser, fascia = fasciaC, fasciaM = fasciaM, sign = sign }
end

-- A lot's shops in world space, for client/Interiors: the lot's middle (x, z), its frame's turn
-- yaw (u = its frame's x), the shops' floor y. Each: { x, y, z, yaw, w, kind, seed }.
-- list: those shops (Storefront.corners) rather than the runs'.
function Storefront.world(l: Lot, x: number, z: number, yaw: number, y: number, list: { Unit }?): { { [string]: any } }
	local out = {}
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, u in list or Storefront.units(l) do
		local fu, fv = u.front[1], u.front[2]
		-- (Its sign's name and lettering, for the name board inside: shared/Interiors.unit.)
		local sign = Storefront.sign(u.kind, u.seed, Storefront.style(u.kind, u.seed, u.district), u.nth)
		table.insert(out, { x = x + fu * c + fv * s, y = y, z = z - fu * s + fv * c, yaw = yaw + u.theta, w = u.w, kind = u.kind, seed = u.seed, nth = u.nth, district = u.district, name = sign.name, sign = { name = sign.name, font = sign.font, tc = sign.tc } })
	end
	return out
end

return Storefront
