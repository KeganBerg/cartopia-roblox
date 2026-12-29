--!strict
-- Velora in 1955 (shared/Past): its streets, shops, houses and all that stands along them, listed
-- for client/Farmland (spots: { x, y, z, yaw, make, close }) and client/Interiors (units). The
-- town's frame is shared/Past's: a east, b south, y up from the road.
--
--   Main Street      b = 0, the whole way across, round the square at (0, 0)
--   Velora Avenue    a = 0, from the ring road north to the radio station
--   Ring Road        a rounded rectangle RA by RB, houses along it
--
-- Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Past = shared("Past")
local Kit = shared("PastKit")
local Props = shared("IslandKit")
local Places = shared("PastPlaces")
local Land = shared("PastLand")

local Town = {}

type Piece = { [string]: any }
type Out = { Piece }
export type Spot = { x: number, y: number, z: number, yaw: number, make: () -> Out, close: number?, wide: boolean?, kind: string, surf: boolean? }

local HALF_PI = math.pi / 2
local box = Props.box
local WALK = Past.WALK
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)

-- ---- The layout ---------------------------------------------------------------------------------

local MAIN, AVE = 18, 14 -- half the roads' widths, kerb to kerb
local MAIN_WALK, AVE_WALK = 12, 12
local RING_WALK = 8
local RA, RB, CORNER = 290, 215, 46 -- the ring road's middle, and its corners' radius
local ISLAND, CIRCLE = 34, 62 -- the square: its garden's rim, and its roadway's
Town.MAIN, Town.AVE, Town.RA, Town.RB, Town.CORNER = MAIN, AVE, RA, RB, CORNER
Town.ISLAND, Town.CIRCLE = ISLAND, CIRCLE
local MAIN_GLASS, AVE_GLASS = MAIN + MAIN_WALK + 1, AVE + AVE_WALK + 1

local ASPHALT, PAVING, KERB, GRASS = "#6b6e76", "#c3b9a6", "#a79e8d", "#5f8a45"
local WHITE, YELLOW = "#efe9da", "#e8bd3a"

-- Every shop: which street's side it's on ("N"/"S" of Main Street, "W"/"E" of the Avenue), the
-- middle of its front along that street, and shared/PastKit's Shop.
local R, S_, T = "bracket", "step", "corbel"
export type Lot = { on: string, at: number, shop: any }
local function shop(on: string, at: number, w: number, up: number, name: string, kind: string, wall: string, trim: string, paint: string, front: string, top: string, head: string, neon: string, more: { [string]: any }?): Lot
	local s: { [string]: any } = { name = name, kind = kind, w = w, up = up, wall = wall, trim = trim, paint = paint, front = front, top = top, head = head, neon = neon, tc = "#fff1c9" }
	for k, v in (more or {}) :: { [string]: any } do
		s[k] = v
	end
	return { on = on, at = at, shop = s }
end
local BRICK, RUST, TAN, CREAM, PLUM, GREY, SAND, OX = "#a5553f", "#b4683f", "#c9a878", "#dccba6", "#7d4a4a", "#8f938c", "#d3b48a", "#8a4034"
local STONE, IVORY, DARK = "#e8dcc4", "#f3ead6", "#5c4433"

Town.SHOPS = {
	-- Main Street, north side, west of the square.
	shop("N", -99, 28, 1, "PEARL'S HATS", "55hats", BRICK, STONE, "#2f7a6d", "awning", R, "key", "#6dffe0", { side = -1, stripe = { "#2f8f7c", "#f8f1e2" }, extra = "flowers" }),
	shop("N", -129.6, 30, 2, "SODA FOUNTAIN", "55soda", GREY, IVORY, "#b03a3a", "tile", "deco", "flat", "#ff5d8f", { blade = "SODA", tc = "#ffd9e4", extra = "gumball" }),
	shop("N", -159.2, 26, 1, "BARBER", "55barber", TAN, DARK, "#2b4a7d", "wood", S_, "flat", "#6db8ff", { extra = "barber", year = "1911" }),
	shop("N", -188.8, 30, 2, "HARDWARE", "55hardware", OX, STONE, "#3a4a5c", "wood", T, "arch", "#ffb84d", { ghost = "NAILS BY\nTHE POUND" }),
	shop("N", -218.4, 26, 1, "BAKERY", "55bakery", CREAM, DARK, "#b5663a", "awning", R, "flat", "#ffb84d", { stripe = { "#d98a3d", "#fff3dc" }, extra = "bench" }),
	shop("N", -248, 30, 2, "HOTEL VELORA", "55hotel", RUST, STONE, "#5a2f3a", "tile", T, "key", "#ff6a5a", { side = 1, blade = "HOTEL" }),
	-- North side, east of the square, past the Quill Motor Works.
	shop("N", 169, 28, 1, "RECORDS", "55records", GREY, IVORY, "#7a3a8c", "tile", "deco", "flat", "#c58bff", { blade = "MUSIC", tc = "#ecd9ff" }),
	shop("N", 198.6, 28, 2, "FIVE AND DIME", "55dime", BRICK, STONE, "#b8372f", "awning", T, "arch", "#ff6a5a", { stripe = { "#c8372d", "#fff1d8" }, extra = "gumball" }),
	shop("N", 226.2, 24, 1, "SHOES", "55shoes", SAND, DARK, "#3f5f4a", "wood", S_, "flat", "#7dff8a", { year = "1924" }),
	shop("N", 253.8, 28, 2, "CYCLES", "55cycles", PLUM, STONE, "#1f6f8b", "wood", R, "key", "#6db8ff", { side = -1, extra = "bikes" }),
	-- South side, west, past the Bijou.
	shop("S", -164, 30, 2, "TELEVISIONS", "55tv", GREY, IVORY, "#24506b", "tile", "deco", "flat", "#6db8ff", { extra = "tvs", tc = "#d6efff", blade = "RADIO" }),
	shop("S", -194.6, 28, 1, "FLOWERS", "55flowers", CREAM, DARK, "#5b7f3f", "awning", R, "arch", "#7dff8a", { stripe = { "#5f9a48", "#fff6e4" }, extra = "flowers" }),
	shop("S", -224.2, 28, 2, "BOOKS", "55books", BRICK, STONE, "#5d3b2a", "wood", T, "arch", "#ffb84d", { extra = "bench", ghost = "READ\nMORE" }),
	shop("S", -253.8, 28, 1, "TAILOR", "55tailor", TAN, DARK, "#35507e", "wood", S_, "key", "#6db8ff", { side = -1, year = "1919" }),
	-- South side, east, past the Starlight Diner.
	shop("S", 171, 28, 1, "GROCER", "55grocer", OX, STONE, "#3f6b3a", "awning", T, "arch", "#7dff8a", { side = -1, stripe = { "#3f8a3a", "#f8f1e2" }, extra = "fruit" }),
	shop("S", 200.6, 28, 2, "PHARMACY", "55chemist", SAND, DARK, "#1f7a73", "tile", R, "flat", "#6dffe0", { blade = "SODA", tc = "#d4fff5" }),
	shop("S", 229.2, 26, 1, "TOYS", "55toys", RUST, STONE, "#c8872d", "awning", S_, "arch", "#ffb84d", { stripe = { "#e0a02f", "#fff6e0" }, year = "1930", extra = "bikes" }),
	shop("S", 255.8, 24, 1, "WATCHES", "55watches", PLUM, IVORY, "#2b2f4a", "wood", R, "key", "#ffe07a", { side = 1, extra = "bench" }),
	-- The Avenue, north of the square: past the Telephone Exchange (west) and before the Herald (east).
	shop("W", -151, 24, 1, "CAMERAS", "55cameras", CREAM, DARK, "#4a4f5a", "wood", S_, "flat", "#ffb84d", { year = "1927" }),
	shop("W", -177, 25, 2, "FURNITURE", "55sofas", BRICK, STONE, "#6b3f5a", "awning", T, "key", "#c58bff", { side = -1, stripe = { "#8a5a7a", "#fbf0e4" } }),
	shop("E", -95, 26, 2, "SAVINGS BANK", "55bank", SAND, IVORY, "#2f4f3f", "wood", R, "key", "#7dff8a", { side = -1 }),
	shop("E", -123.6, 28, 1, "LUNCH", "55lunch", RUST, STONE, "#2f7d8c", "tile", "deco", "flat", "#6dffe0", { blade = "EATS", tc = "#d4fff5" }),
	-- The Avenue, south of the square.
	shop("W", 95, 26, 2, "POST OFFICE", "55post", OX, STONE, "#2f4f7a", "wood", R, "arch", "#6db8ff", { side = -1 }),
	shop("W", 123.6, 28, 1, "LAUNDRY", "55laundry", CREAM, DARK, "#3a8f9c", "awning", S_, "flat", "#6dffe0", { stripe = { "#4aa3b0", "#ffffff" }, year = "1931" }),
	shop("W", 152.2, 26, 2, "PIANOS", "55pianos", PLUM, IVORY, "#3a2a3f", "wood", T, "arch", "#c58bff", { ghost = "MUSIC\nLESSONS" }),
	shop("W", 178.8, 24, 1, "CANDY", "55candy", TAN, DARK, "#c8527a", "awning", R, "flat", "#ff8fc0", { side = 1, stripe = { "#e07a9f", "#fff4f7" }, extra = "gumball" }),
	shop("E", 95, 26, 1, "ICE CREAM", "55cones", SAND, IVORY, "#d0708a", "tile", "deco", "flat", "#ff8fc0", { side = 1, blade = "CONES", tc = "#ffe3ee" }),
	shop("E", 123.6, 28, 2, "DEPARTMENT STORE", "55gowns", GREY, IVORY, "#4a3a6b", "awning", T, "key", "#c58bff", { stripe = { "#6a4f9a", "#f6f0ff" } }),
	shop("E", 152.2, 26, 1, "FISHING", "55fishing", BRICK, STONE, "#2f6b4f", "wood", R, "arch", "#7dff8a", { extra = "bench" }),
	shop("E", 178.8, 24, 2, "OPTICIAN", "55optics", RUST, STONE, "#2f3f5f", "wood", S_, "key", "#6db8ff", { side = -1, year = "1908" }),
} :: { Lot }

-- The yaw whose +z (a shop's inside) points away from its street, and the middle of its glass.
local YAW = { N = math.pi, S = 0, W = -HALF_PI, E = HALF_PI }
function Town.front(on: string, at: number): (number, number, number)
	if on == "N" then
		return at, -MAIN_GLASS, YAW.N
	elseif on == "S" then
		return at, MAIN_GLASS, YAW.S
	elseif on == "W" then
		return -AVE_GLASS, at, YAW.W
	end
	return AVE_GLASS, at, YAW.E
end

-- The houses: each a spot of the ring road, its front (the way its door looks) and its paint.
local WALLS = { "#cfe0dc", "#f2d9a0", "#e9c9bd", "#dfe6ee", "#c9d8b6", "#f4ecd8", "#d8cde0", "#bcd3df" }
local ROOFS = { "#6b4a44", "#4f5b58", "#5a4a5f", "#7a4f3c", "#46525f" }
local DOORS = { "#c4503f", "#2f6f73", "#d59a2f", "#3a5a8c", "#4f7a44", "#8c3f5f" }
Town.HOUSES = {} :: { { a: number, b: number, yaw: number, seed: number } }
do
	local n = 0
	local function add(a: number, b: number, yaw: number)
		n += 1
		table.insert(Town.HOUSES, { a = a, b = b, yaw = yaw, seed = n })
	end
	local inner, outer = RB - AVE - RING_WALK - 18, RB + AVE + RING_WALK + 18
	for _, sa in { -1, 1 } do
		for i = 0, 3 do
			add(sa * (98 + i * 44), -inner, 0)
			add(sa * (98 + i * 44), inner, math.pi)
		end
		for i = 0, 4 do
			add(sa * (52 + i * 44), -outer, math.pi)
			add(sa * (30 + i * 44), outer, 0)
		end
	end
end

function Town.house(i: number): any
	return {
		wall = WALLS[(i * 5) % #WALLS + 1],
		trim = "#fbf7ec",
		roof = ROOFS[(i * 3) % #ROOFS + 1],
		door = DOORS[(i * 7) % #DOORS + 1],
		seed = i,
	}
end

-- ---- Ground and roads ---------------------------------------------------------------------------

-- A flat slab from (a0, b0) to (a1, b1), its top at y, in a frame at (ca, cb).
local function slab(out: Out, n: string, ca: number, cb: number, a0: number, a1: number, b0: number, b1: number, top: number, thick: number, c: string, m: string, e: { [string]: any }?)
	local x = { lod = "both", solid = true } :: { [string]: any }
	for k, v in (e or {}) :: { [string]: any } do
		x[k] = v
	end
	return box(out, n, "Block", (a0 + a1) / 2 - ca, top - thick / 2, (b0 + b1) / 2 - cb, math.abs(a1 - a0), thick, math.abs(b1 - b0), c, m, x)
end

-- A sidewalk from a0..a1, b0..b1 with its kerb along the street side ("a0" | "a1" | "b0" | "b1") and
-- the joints between its flags.
local function walk(out: Out, ca: number, cb: number, a0: number, a1: number, b0: number, b1: number, kerb: string)
	local K = 0.9
	local pa0, pa1, pb0, pb1 = a0, a1, b0, b1
	local ka0, ka1, kb0, kb1 = a0, a1, b0, b1
	if kerb == "a0" then
		pa0, ka1 = a0 + K, a0 + K
	elseif kerb == "a1" then
		pa1, ka0 = a1 - K, a1 - K
	elseif kerb == "b0" then
		pb0, kb1 = b0 + K, b0 + K
	else
		pb1, kb0 = b1 - K, b1 - K
	end
	slab(out, "Sidewalk", ca, cb, pa0, pa1, pb0, pb1, WALK, 1.6, PAVING, "Concrete")
	slab(out, "Kerb", ca, cb, ka0, ka1, kb0, kb1, WALK + 0.04, 1.6, KERB, "Concrete")
	local STEP = 6
	if a1 - a0 > b1 - b0 then
		for k = 1, math.floor((a1 - a0) / STEP + 0.01) - 1 do
			slab(out, "FlagJoint", ca, cb, a0 + k * STEP - 0.05, a0 + k * STEP + 0.05, pb0, pb1, WALK + 0.012, 0.05, "#9c937f", "Concrete", { lod = "near", solid = false })
		end
		slab(out, "FlagJoint", ca, cb, a0, a1, (pb0 + pb1) / 2 - 0.05, (pb0 + pb1) / 2 + 0.05, WALK + 0.012, 0.05, "#9c937f", "Concrete", { lod = "near", solid = false })
	else
		for k = 1, math.floor((b1 - b0) / STEP + 0.01) - 1 do
			slab(out, "FlagJoint", ca, cb, pa0, pa1, b0 + k * STEP - 0.05, b0 + k * STEP + 0.05, WALK + 0.012, 0.05, "#9c937f", "Concrete", { lod = "near", solid = false })
		end
		slab(out, "FlagJoint", ca, cb, (pa0 + pa1) / 2 - 0.05, (pa0 + pa1) / 2 + 0.05, b0, b1, WALK + 0.012, 0.05, "#9c937f", "Concrete", { lod = "near", solid = false })
	end
end

-- Paint on the road, just over it.
local function paint(out: Out, n: string, ca: number, cb: number, a0: number, a1: number, b0: number, b1: number, c: string, lod: string?)
	slab(out, n, ca, cb, a0, a1, b0, b1, 0.05, 0.1, c, "SmoothPlastic", { solid = false, lod = lod or "both" })
end

local function dashes(out: Out, ca: number, cb: number, along: string, from: number, to: number, at: number)
	local k = from + 3
	while k + 6 <= to do
		if along == "a" then
			paint(out, "RoadDash", ca, cb, k, k + 6, at - 0.3, at + 0.3, YELLOW)
		else
			paint(out, "RoadDash", ca, cb, at - 0.3, at + 0.3, k, k + 6, YELLOW)
		end
		k += 14
	end
end

-- A zebra crossing over a road running along `along`, its middle at `at` on it.
local function zebra(out: Out, ca: number, cb: number, along: string, at: number, half: number)
	local n = math.floor(half / 2)
	for k = 0, n - 1 do
		local c = -half + (k + 0.5) * 2 * half / n
		if along == "a" then
			paint(out, "Zebra", ca, cb, at - 3.5, at + 3.5, c - 0.9, c + 0.9, WHITE, "near")
		else
			paint(out, "Zebra", ca, cb, c - 0.9, c + 0.9, at - 3.5, at + 3.5, WHITE, "near")
		end
	end
end

-- ---- Main Street and the Avenue -----------------------------------------------------------------

-- A shop front's middle right here? (Nothing tall is stood before a door or its sign.)
local DOORS_AT = { N = { 119 - 29.8, 95.2, 116, 141 }, S = { 122, -116, -106, -126 }, W = { -109 }, E = { -165 + 14.8 } }
local function byDoor(on: string, at: number, gap: number): boolean
	for _, d in DOORS_AT[on] do
		if math.abs(d - at) < gap then
			return true
		end
	end
	for _, l in Town.SHOPS do
		if l.on == on and math.abs(l.at - at) < gap then
			return true
		end
	end
	return false
end

-- What stands along a stretch of shopping street's kerb: lamps, parking meters, trees, and one or
-- two other things (a hydrant, a letter box, a phone booth, a bench). on: which side.
local function kerbside(out: Out, ca: number, cb: number, on: string, from: number, to: number, seed: number)
	local main = on == "N" or on == "S"
	local s = if on == "N" or on == "W" then -1 else 1
	local off = (if main then MAIN else AVE) + 2.3
	local function at(p: number, inn: number?): (number, number)
		local o = s * (off + (inn or 0))
		if main then
			return p - ca, o - cb
		end
		return o - ca, p - cb
	end
	local along = if main then HALF_PI else 0
	-- (Which way a person at the kerb looks at the shops, and back at the road.)
	local toRoad = if on == "N" then 0 elseif on == "S" then math.pi elseif on == "W" then HALF_PI else -HALF_PI
	local k = 0
	local p = from + 7
	while p < to - 4 do
		k += 1
		local u, v = at(p)
		if on == "S" and math.abs(p - Places.BIJOU.a) < 27 and k % 2 == 1 then
			Kit.meter(out, u, WALK, v, toRoad) -- (Nothing tall under the picture house's marquee.)
		elseif k % 4 == 1 then
			Kit.lamp(out, u, WALK, v, along)
		elseif k % 4 == 3 and not byDoor(on, p, 6) then
			Kit.streetTree(out, u, WALK, v, seed + k, 0.82)
		elseif k == 4 then
			Kit.hydrant(out, u, WALK, v)
		elseif k == 6 and seed % 2 == 0 then
			Kit.mailbox(out, u, WALK, v, toRoad + math.pi)
		elseif k == 6 and not byDoor(on, p, 7) then
			local bu, bv = at(p, 0.1)
			Kit.phoneBooth(out, bu, WALK, bv, toRoad + math.pi)
		else
			Kit.meter(out, u, WALK, v, toRoad)
		end
		p += 11
	end
end

local spots: { Spot }? = nil

local function spot(list: { Spot }, kind: string, a: number, b: number, yaw: number, close: number?, make: () -> Out, y: number?): Spot
	local s: Spot = { x = Past.X + a, y = Past.Y + SINK + (y or 0), z = Past.Z + b, yaw = yaw, make = make, close = close, kind = kind, surf = true }
	table.insert(list, s)
	return s
end
-- Where a lane turns off the ring's sidewalk: Steele's, and the cannery's. No lamp or tree there.
local MOUTHS = { { -307, -163 }, { 304, 185 } }
local function laneMouth(a: number, b: number): boolean
	for _, m in MOUTHS do
		if (a - m[1]) ^ 2 + (b - m[2]) ^ 2 < 12 ^ 2 then
			return true
		end
	end
	return false
end

Town.CLOSE = 230 -- how near a building or a stretch of street gets its full detail

local function mainStreet(list: { Spot })
	-- The shopping street's four stretches, then the country road out either end.
	for _, sa in { -1, 1 } do
		for i = 0, 1 do
			local from, to = 70 + i * 101, 171 + i * 101
			local a0, a1 = if sa < 0 then -to else from, if sa < 0 then -from else to
			local ca = (a0 + a1) / 2
			spot(list, "main", ca, 0, 0, Town.CLOSE, function()
				local out: Out = {}
				slab(out, "Road", ca, 0, a0, a1, -MAIN, MAIN, 0, 0.8, ASPHALT, "Asphalt")
				dashes(out, ca, 0, "a", a0 + (if sa > 0 and i == 0 then 10 else 0), a1 - (if sa < 0 and i == 0 then 10 else 0), 0)
				-- Parking bays along both kerbs, a car's length each (shared/PastLife parks in them).
				for _, sb in { -1, 1 } do
					local k = a0 + (if sa > 0 and i == 0 then 20 else 9)
					while k < a1 - (if sa < 0 and i == 0 then 20 else 4) do
						slab(out, "BayLine", ca, 0, k - 0.18, k + 0.18, sb * (MAIN - 4.3) - 3.7, sb * (MAIN - 4.3) + 3.7, 0.05, 0.1, WHITE, "SmoothPlastic", { solid = false, lod = "near" })
						-- (Its corner's marked along the road too, as a T.)
						slab(out, "BayTee", ca, 0, k - 1.6, k + 1.6, sb * (MAIN - 8) - 0.18, sb * (MAIN - 8) + 0.18, 0.05, 0.1, WHITE, "SmoothPlastic", { solid = false, lod = "near" })
						k += 20
					end
				end
				walk(out, ca, 0, a0, a1, -MAIN - MAIN_WALK - 1, -MAIN, "b1")
				walk(out, ca, 0, a0, a1, MAIN, MAIN + MAIN_WALK + 1, "b0")
				kerbside(out, ca, 0, "N", a0 + (if sa > 0 and i == 0 then 8 else 0), a1 - (if sa < 0 and i == 0 then 8 else 0), 11 + i * 7 + sa)
				kerbside(out, ca, 0, "S", a0 + (if sa > 0 and i == 0 then 8 else 0), a1 - (if sa < 0 and i == 0 then 8 else 0), 23 + i * 5 + sa)
				if i == 0 then
					zebra(out, ca, 0, "a", sa * 80, MAIN)
				end
				return out
			end)
		end
		local a0, a1 = if sa < 0 then -RA + AVE else 272, if sa < 0 then -272 else RA - AVE
		spot(list, "main", sa * RA, 0, 0, Town.CLOSE, function()
			-- (Where it meets the ring road: the crossing, a signal on each corner.)
			local out: Out = {}
			local ca = sa * RA
			slab(out, "Road", ca, 0, a0, a1, -MAIN, MAIN, 0, 0.8, ASPHALT, "Asphalt")
			walk(out, ca, 0, a0, a1, -MAIN - MAIN_WALK - 1, -MAIN, "b1")
			walk(out, ca, 0, a0, a1, MAIN, MAIN + MAIN_WALK + 1, "b0")
			slab(out, "Road", ca, 0, ca - AVE, ca + AVE, -MAIN - 13, MAIN + 13, 0, 0.8, ASPHALT, "Asphalt")
			zebra(out, ca, 0, "a", ca - sa * (AVE + 5), MAIN)
			for _, sb in { -1, 1 } do
				local inner = ca - sa * (AVE + 2.6)
				Kit.signal(out, inner - ca, WALK, sb * (MAIN + 2.6), if sb > 0 then sa * HALF_PI else -sa * HALF_PI)
			end
			return out
		end)
		-- The country road: a gravel verge, telephone poles, out to the end.
		for i = 0, 3 do
			local from, to = RA + AVE + i * 114, RA + AVE + (i + 1) * 114
			local r0, r1 = if sa < 0 then -to else from, if sa < 0 then -from else to
			local ca = (r0 + r1) / 2
			spot(list, "lane", ca, 0, 0, 260, function()
				local out: Out = {}
				slab(out, "Road", ca, 0, r0, r1, -MAIN, MAIN, 0, 0.8, ASPHALT, "Asphalt")
				dashes(out, ca, 0, "a", r0, r1, 0)
				for _, sb in { -1, 1 } do
					paint(out, "EdgeLine", ca, 0, r0, r1, sb * (MAIN - 1.2) - 0.25, sb * (MAIN - 1.2) + 0.25, WHITE)
					slab(out, "Verge", ca, 0, r0, r1, sb * MAIN, sb * (MAIN + 5), -0.06, 0.8, "#a08e6f", "Ground")
				end
				for k = 0, 1 do
					-- (Clear of the barn's door to the north out west, of the gas station's forecourt and
					-- the drive-in's way in out east.)
					local a, b = r0 + k * 57 - ca, sa * (MAIN + 8)
					Kit.pole(out, a, 0, b, HALF_PI)
					if not (sa > 0 and i == 3 and k == 1) then
						Kit.wires(out, { a, 0, b }, { a + 57, 0, b }, HALF_PI)
					end
				end
				return out
			end)
		end
	end
end

local function avenue(list: { Spot })
	for _, sb in { -1, 1 } do
		local b0, b1 = if sb < 0 then -193 else 70, if sb < 0 then -70 else 193
		local cb = (b0 + b1) / 2
		spot(list, "avenue", 0, cb, 0, Town.CLOSE, function()
			local out: Out = {}
			local e = sb * (RB - AVE)
			slab(out, "Road", 0, cb, -AVE, AVE, if sb < 0 then e else b0, if sb < 0 then b1 else e, 0, 0.8, ASPHALT, "Asphalt")
			dashes(out, 0, cb, "b", b0 + (if sb > 0 then 12 else 8), b1 - (if sb < 0 then 12 else 8), 0)
			for _, sa in { -1, 1 } do
				if sa < 0 then
					walk(out, 0, cb, -AVE - AVE_WALK - 1, -AVE, b0, b1, "a1")
				else
					walk(out, 0, cb, AVE, AVE + AVE_WALK + 1, b0, b1, "a0")
				end
			end
			kerbside(out, 0, cb, "W", b0 + 6, b1 - 4, 31 + sb)
			kerbside(out, 0, cb, "E", b0 + 6, b1 - 4, 41 + sb)
			zebra(out, 0, cb, "b", sb * 80, AVE)
			return out
		end)
	end
	-- North past the ring, up to the radio station.
	for i = 0, 2 do
		local b1 = -RB - AVE - i * 86
		local b0 = b1 - 86
		local cb = (b0 + b1) / 2
		spot(list, "lane", 0, cb, 0, 260, function()
			local out: Out = {}
			slab(out, "Road", 0, cb, -AVE + 2, AVE - 2, b0, b1, 0, 0.8, ASPHALT, "Asphalt")
			dashes(out, 0, cb, "b", b0, b1, 0)
			for _, sa in { -1, 1 } do
				slab(out, "Verge", 0, cb, sa * (AVE - 2), sa * (AVE + 3), b0, b1, -0.06, 0.8, "#a08e6f", "Ground")
			end
			local a = AVE + 6
			Kit.pole(out, a, 0, 20, 0)
			Kit.wires(out, { a, 0, 20 }, { a, 0, -66 }, 0)
			return out
		end)
	end
end

-- ---- The ring road ------------------------------------------------------------------------------

local function ringRoad(list: { Spot })
	local function side(kind: string, along: string, fixed: number, from: number, to: number, gaps: { { number } }, seed: number)
		-- One straight of the ring, in stretches of about 100, with gaps in its sidewalks where
		-- another road comes in. gaps: { from, to, -1 | 1 (which side; 0 both) }.
		local n = math.max(1, math.floor((to - from) / 100 + 0.5))
		for i = 0, n - 1 do
			local p0, p1 = from + i * (to - from) / n, from + (i + 1) * (to - from) / n
			local mid = (p0 + p1) / 2
			local ca, cb = if along == "a" then mid else fixed, if along == "a" then fixed else mid
			spot(list, kind, ca, cb, 0, Town.CLOSE, function()
				local out: Out = {}
				if along == "a" then
					slab(out, "Road", ca, cb, p0, p1, fixed - AVE, fixed + AVE, 0, 0.8, ASPHALT, "Asphalt")
				else
					-- (The crossing with Main Street is Main Street's own.)
					for _, q in { { p0, math.min(p1, -MAIN - 13) }, { math.max(p0, MAIN + 13), p1 } } do
						if q[2] - q[1] > 0.5 then
							slab(out, "Road", ca, cb, fixed - AVE, fixed + AVE, q[1], q[2], 0, 0.8, ASPHALT, "Asphalt")
						end
					end
				end
				local inside = if fixed < 0 then 1 else -1
				for _, sd in { -1, 1 } do
					-- The sidewalk on this side, cut where the gaps are.
					local cuts = { { p0, p1 } }
					for _, g in gaps do
						if g[3] == 0 or g[3] == sd * inside then
							local nextCuts = {}
							for _, c in cuts do
								if g[1] > c[1] and g[1] < c[2] then
									table.insert(nextCuts, { c[1], g[1] })
								end
								if g[2] > c[1] and g[2] < c[2] then
									table.insert(nextCuts, { g[2], c[2] })
								end
								if g[2] <= c[1] or g[1] >= c[2] then
									table.insert(nextCuts, c)
								end
							end
							cuts = nextCuts
						end
					end
					for _, c in cuts do
						if c[2] - c[1] < 1 then
							continue
						end
						local o0, o1 = fixed + sd * AVE, fixed + sd * (AVE + RING_WALK)
						if along == "a" then
							walk(out, ca, cb, c[1], c[2], math.min(o0, o1), math.max(o0, o1), if sd > 0 then "b0" else "b1")
						else
							walk(out, ca, cb, math.min(o0, o1), math.max(o0, o1), c[1], c[2], if sd > 0 then "a0" else "a1")
						end
						-- A lamp every so often, trees between.
						local p, k = c[1] + 14, 0
						while p < c[2] - 6 do
							k += 1
							local o = fixed + sd * (AVE + 2)
							local u, v = if along == "a" then p - ca else o - ca, if along == "a" then o - cb else p - cb
							if laneMouth(ca + u, cb + v) then
								-- (Left open for whoever turns in.)
							elseif (k + (if sd > 0 then 1 else 0)) % 2 == 1 then
								Kit.lamp(out, u, WALK, v, if along == "a" then HALF_PI else 0)
							else
								Kit.streetTree(out, u, WALK, v, seed * 7 + k + i * 5, 0.95)
							end
							p += 24
						end
					end
				end
				local d0, d1 = p0, p1
				if along == "b" then
					if p0 < MAIN + 13 and p1 > -MAIN - 13 then
						return out
					end
				end
				dashes(out, ca, cb, along, d0, d1, fixed)
				return out
			end)
		end
	end
	local ea, eb = RA - CORNER, RB - CORNER
	side("ring", "a", -RB, -ea, ea, { { -AVE, AVE, 0 } }, 3)
	side("ring", "a", RB, -ea, ea, { { -AVE, AVE, 1 } }, 5)
	side("ring", "b", -RA, -eb, eb, { { -MAIN, MAIN, -1 }, { -MAIN - 13, MAIN + 13, 1 } }, 7)
	side("ring", "b", RA, -eb, eb, { { -MAIN, MAIN, -1 }, { -MAIN - 13, MAIN + 13, 1 } }, 9)
	-- The corners: the road, its two sidewalks and kerbs in short straight pieces round the bend.
	for _, sa in { -1, 1 } do
		for _, sb in { -1, 1 } do
			local ca, cb = sa * ea, sb * eb
			spot(list, "bend", ca + sa * 32, cb + sb * 32, 0, Town.CLOSE, function()
				local out: Out = {}
				local N = 14
				local function arc(n: string, r0: number, r1: number, top: number, thick: number, c: string, m: string, e: { [string]: any }?)
					for k = 0, N - 1 do
						local an = (k + 0.5) / N * HALF_PI
						local r = (r0 + r1) / 2
						local x = { lod = "both", solid = true } :: { [string]: any }
						for key, v in (e or {}) :: { [string]: any } do
							x[key] = v
						end
						local p = box(out, n, "Block", sa * math.cos(an) * r - sa * 32, top - thick / 2 - (k % 2) * 0.006, sb * math.sin(an) * r - sb * 32, r1 - r0, thick, 2 * r1 * math.tan(HALF_PI / N / 2) + 0.06, c, m, x)
						p.ry = -sa * sb * an
					end
				end
				arc("Road", CORNER - AVE, CORNER + AVE, 0, 0.8, ASPHALT, "Asphalt")
				arc("Kerb", CORNER - AVE - 0.9, CORNER - AVE, WALK + 0.04, 1.6, KERB, "Concrete")
				arc("Sidewalk", CORNER - AVE - RING_WALK, CORNER - AVE - 0.9, WALK, 1.6, PAVING, "Concrete")
				arc("Kerb", CORNER + AVE, CORNER + AVE + 0.9, WALK + 0.04, 1.6, KERB, "Concrete")
				arc("Sidewalk", CORNER + AVE + 0.9, CORNER + AVE + RING_WALK, WALK, 1.6, PAVING, "Concrete")
				for k = 0, 2 do
					local an = (k * 2 + 1) / 6 * HALF_PI
					local u, v = sa * math.cos(an) * (CORNER + AVE + 2.2) - sa * 32, sb * math.sin(an) * (CORNER + AVE + 2.2) - sb * 32
					if laneMouth(ca + sa * 32 + u, cb + sb * 32 + v) then
						-- (Left open for whoever turns in.)
					elseif k == 1 then
						Kit.lamp(out, u, WALK, v, -sa * sb * an)
					else
						Kit.streetTree(out, u, WALK, v, k + sa * 3 + sb, 0.95)
					end
				end
				return out
			end)
		end
	end
end

-- ---- The square ---------------------------------------------------------------------------------

local function square(list: { Spot })
	local s = spot(list, "square", 0, 0, 0, 300, function()
		local out: Out = {}
		slab(out, "Road", 0, 0, -70, 70, -70, 70, 0, 0.8, ASPHALT, "Asphalt")
		-- Its four paved corners: strips laid up to the roadway's round rim, with a curved kerb.
		local STEP = 2
		for _, sa in { -1, 1 } do
			for _, sb in { -1, 1 } do
				local a = AVE + 0.4
				while a < 70 do
					local a2 = math.min(a + STEP, 70)
					-- (From its nearer corner, a little back from the rim: the kerb covers the steps.)
					local r = CIRCLE + 0.4
					local b0 = if a < r then math.sqrt(r * r - a * a) else 0
					b0 = math.max(b0, MAIN + 0.4)
					if b0 < 70 then
						slab(out, "Sidewalk", 0, 0, sa * a, sa * a2, sb * b0, sb * 70.02, WALK, 1.6, PAVING, "Concrete", { lod = "both" })
					end
					a = a2
				end
				-- (From where the rim meets Main Street's kerb to where it meets the Avenue's.)
				local an0, an1 = math.asin(MAIN / CIRCLE), math.acos(AVE / CIRCLE)
				local N = 12
				for k = 0, N - 1 do
					local an = an0 + (k + 0.5) / N * (an1 - an0)
					local len = 2 * CIRCLE * math.tan((an1 - an0) / N / 2) + 0.12
					local p = box(out, "Kerb", "Block", sa * math.cos(an) * (CIRCLE + 0.3), WALK + 0.05 - 0.8, sb * math.sin(an) * (CIRCLE + 0.3), 1.9, 1.6, len, KERB, "Concrete", { lod = "both", solid = true })
					p.ry = -sa * sb * an
				end
				slab(out, "Kerb", 0, 0, sa * (CIRCLE * math.cos(an0) - 1), sa * 70, sb * MAIN, sb * (MAIN + 0.9), WALK + 0.045, 1.6, KERB, "Concrete")
				slab(out, "Kerb", 0, 0, sa * AVE, sa * (AVE + 0.9), sb * (CIRCLE * math.sin(an1) - 1), sb * 70, WALK + 0.045, 1.6, KERB, "Concrete")
				-- Lamps and trees round the corner.
				for k = 0, 2 do
					local an = an0 + (k + 0.5) / 3 * (an1 - an0)
					local u, v = sa * math.cos(an) * (CIRCLE + 3), sb * math.sin(an) * (CIRCLE + 3)
					if k == 1 then
						Kit.lamp(out, u, WALK, v, -sa * sb * an)
					else
						Kit.streetTree(out, u, WALK, v, 60 + k + sa + sb * 2, 0.9)
					end
				end
			end
		end
		Places.garden(out, ISLAND)
		return out
	end)
	s.wide = true
end

-- ---- Everything ---------------------------------------------------------------------------------

function Town.spots(): { Spot }
	if spots then
		return spots
	end
	local list: { Spot } = {}
	-- The ground under it all, out to the hills.
	for ia = -1, 1 do
		for ib = -1, 1 do
			local ca, cb = ia * 700, ib * 700
			local s = spot(list, "ground", ca, cb, 0, nil, function()
				local out: Out = {}
				slab(out, "Meadow", ca, cb, ca - 350, ca + 350, cb - 350, cb + 350, -0.15, 4, GRASS, "Grass")
				return out
			end)
			s.wide = true
		end
	end
	mainStreet(list)
	avenue(list)
	ringRoad(list)
	square(list)
	for i, l in Town.SHOPS do
		local a, b, yaw = Town.front(l.on, l.at)
		spot(list, "shop", a, b, yaw, Town.CLOSE, function()
			local out: Out = {}
			Kit.shop(out, l.shop, 100 + i)
			return out
		end, WALK)
	end
	for i, h in Town.HOUSES do
		spot(list, "house", h.a, h.b, h.yaw, Town.CLOSE, function()
			local out: Out = {}
			Kit.house(out, Town.house(i))
			return out
		end, -0.15)
	end
	local function add(kind: string, a: number, b: number, yaw: number, close: number?, make: () -> Out, y: number?)
		return spot(list, kind, a, b, yaw, close, make, y)
	end
	Places.spots(add)
	Land.spots(add, Town.HOUSES)
	spots = list
	return list
end

-- The shops' rooms (client/Interiors).
function Town.units(): { { [string]: any } }
	local out = {}
	for i, l in Town.SHOPS do
		local a, b, yaw = Town.front(l.on, l.at)
		table.insert(out, { x = Past.X + a, y = Past.Y + WALK, z = Past.Z + b, yaw = yaw, w = l.shop.w - 1.4, kind = l.shop.kind, seed = 95500 + i * 37, name = l.shop.name })
	end
	local d = Places.DINER
	table.insert(out, { x = Past.X + d.a, y = Past.Y + WALK, z = Past.Z + d.b, yaw = d.yaw, w = d.room - 0.8, kind = "55starlight", seed = 95480, name = "STARLIGHT DINER" })
	return out
end

return Town
