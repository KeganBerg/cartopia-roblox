--!strict
--!native
-- Velora's outskirts: the land round Velora City and along its highway in from Downtown
-- Highvale, past the world's edge. Before this the city stood on the far land's plain, pressed flat
-- for 1,300 studs round it: from the highway and the city's outer streets there was nothing but
-- empty snow out to the hills (Kegan, 2026-12-14: "fill the users view with terrain or structure").
--
-- Now, out from the city's ground on every side:
--   a level verge, then a suburb street round the city (open where the highway comes in), houses
--   on both sides of it (the towns' own house models), mailboxes, lamps and yard trees;
--   roadside shops facing the highway (gas, diner, motel, ...) on level pads either side of it;
--   past the suburbs, wooded hills (60 to 170 studs, lower in front so the skyline shows over
--   them), which hide the far land and fall away at the rim (OUT), where the far land carries on;
--   down to the world's edge level (-3) at the world's edge, where shared/Landscape's ground meets it.
-- The highway's valley stays open: the ground beside the deck lies just under it.
--
-- It's driven: gates in the city's walls (Metro.GATES) lead out along short streets to the suburb
-- street, which runs right round the city and, in front, on into the highway on both sides (its
-- slip roads: the highway's sides are open from Metro.EXIT_FROM to the city). Off those slip roads
-- is the roadside stop, its shops facing the highway, and at each of the street's four corners a
-- park (playground and pond, skate park, mini golf, gardens). An invisible wall (WALL) past the
-- houses' back yards keeps players off the hills. Plain arithmetic, so the tests and preview tools
-- can use it:
--   MetroEdge.inside(x, z)        the Terrain's ground here is this module's (server/Landscape)
--   MetroEdge.sample(x, z)        the ground's height (and facts for its material)
--   MetroEdge.material(...)       what the ground's top is made of
--   MetroEdge.trees(season)       the hills' forest, in shared/Landscape.trees' shape (server-built)
--   MetroEdge.props()             houses, shops, yard trees, mailboxes, lamps (client/CityProps)
--   MetroEdge.lots()              every building's footprint (far copies, tests)
--   MetroEdge.parks()             the corner parks: their models and name signs
--   MetroEdge.reachable(x, z)     inside the drivable suburbs (not the city itself)
--   MetroEdge.roadside(x, z)      in the roadside stop (part of the suburbs)
--   MetroEdge.fixed(season)       the outer wall and the parks' name signs (client/Metro)
--                                 (the streets themselves and the yards: shared/SuburbStreets, SuburbYards)
--   MetroEdge.fallen(x, y, z)     for client/LandCatch: well under the suburbs' ground

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local Metro = shared("Metro")
local RoadLook = shared("RoadLook")
local AutoRow = shared("AutoRow")
local Baked = shared("Baked")
local Past = shared("Past")
local Route55 = shared("Route55")

local MetroEdge = {}

MetroEdge.OUT = 1300 -- how far past the city's ground the outskirts reach (the far land's past it)
MetroEdge.Y = Metro.Y - 0.5 -- the suburbs' level, just under the city's streets
MetroEdge.STREET = 150 -- the suburb street's middle, out from the city's ground
MetroEdge.STREET_HALF = 11 -- its asphalt each side of the middle
MetroEdge.WALK = 16 -- its sidewalks reach this far from the middle
MetroEdge.GAP = 130 -- in front, no houses this far each side of the highway (its slip roads)
MetroEdge.WALL = 245 -- the invisible wall round the suburbs, out from the city's ground
MetroEdge.HIGHWAY_KERB = 34 -- the suburb street's outer kerb and sidewalk end this far from the highway's middle
MetroEdge.FRONTAGE = 54 -- the roadside stop's frontage roads' middles, out from the highway's
MetroEdge.ROADSIDE_U = 215 -- the roadside stop reaches this far each side of the highway's middle
MetroEdge.EDGE_Y = -3 -- the ground at the world's edge (shared/Landscape's EDGE_Y)
MetroEdge.RIM_Y = -22 -- the ground at the rim, just over the far land pressed down under it (-30)
MetroEdge.HILLS = 250 -- the hills start rising this far from the city's ground (and past the shops)
MetroEdge.SHOPS_FROM = 9012 -- the first shop's near end (along the highway, past the world's edge)
MetroEdge.SHOPS_U = 150 -- the roadside shops' fronts' line, each side of the highway's middle
MetroEdge.UNDER_DECK = 14 -- the ground under the highway deck's middle, under its top (past the exits)

local U0, U1 = Metro.U0 - Metro.EDGE, Metro.U1 + Metro.EDGE
local V0, V1 = Metro.V0 - Metro.EDGE, Metro.V1 + Metro.EDGE
MetroEdge.BOX = { u0 = U0, u1 = U1, v0 = V0, v1 = V1 }
local OUT, S = MetroEdge.OUT, MetroEdge.STREET
local COS, SIN = math.cos(Metro.YAW), math.sin(Metro.YAW)

local hash = Landscape.hash

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function vnoise(x: number, z: number, seed: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	local ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	local a, b = hash(ix, iz, seed), hash(ix + 1, iz, seed)
	local c, d = hash(ix, iz + 1, seed), hash(ix + 1, iz + 1, seed)
	return lerp(lerp(a, b, ux), lerp(c, d, ux), uz)
end

local function fbm(x: number, z: number, seed: number, octaves: number): number
	local sum, amp, norm = 0, 0.5, 0
	for o = 1, octaves do
		sum += vnoise(x, z, seed + o * 17) * amp
		norm += amp
		amp *= 0.5
		x, z = x * 2.03 + 11.7, z * 2.03 - 5.3
	end
	return sum / norm
end

-- Sharp ridges (craggy peaks), 0..1 (shared/Landscape's).
local function ridge(x: number, z: number, seed: number, octaves: number): number
	local sum, amp, norm, weight = 0, 0.5, 0, 1
	for o = 1, octaves do
		local n = 1 - math.abs(vnoise(x, z, seed + o * 31) * 2 - 1)
		n = n * n * weight
		weight = math.clamp(n * 1.6, 0, 1)
		sum += n * amp
		norm += amp
		amp *= 0.5
		x, z = x * 2.11 - 7.1, z * 2.11 + 3.9
	end
	return sum / norm
end

-- A direction in the city's frame (along u, along v) as a world one (x, z).
local function dirWorld(du: number, dv: number): (number, number)
	return du * COS + dv * SIN, -du * SIN + dv * COS
end

-- How far (u, v) is outside the city's ground (0 inside).
local function boxDist(u: number, v: number): number
	local du = math.max(0, U0 - u, u - U1)
	local dv = math.max(0, V0 - v, v - V1)
	return math.sqrt(du * du + dv * dv)
end
MetroEdge.boxDist = boxDist

-- How far (u, v) is from the highway's middle line (huge away from it).
local function hwyDist(u: number, v: number): number
	if v > Metro.HIGHWAY_FROM - 300 and v < V0 + 20 then
		return math.abs(u)
	end
	return math.huge
end

-- How far (x, z) is past the world's edge (under 0 inside the world).
local function edgeDist(x: number, z: number): number
	return math.max(math.abs(x), math.abs(z)) - Landscape.REACH
end

-- Is (x, z) the outskirts' ground (past the world's edge, round the city, outside its ground)?
function MetroEdge.inside(x: number, z: number): boolean
	if edgeDist(x, z) <= 0 then
		return false
	end
	local u, v = Metro.toCity(x, z)
	local d = boxDist(u, v)
	return d > 0 and d < OUT
end

-- Is (x, z) near the outskirts (or in the city), within margin studs? (client/CityProps)
function MetroEdge.near(x: number, z: number, margin: number?): boolean
	local u, v = Metro.toCity(x, z)
	return boxDist(u, v) < OUT + (margin or 0)
end

-- ---- The suburb street ------------------------------------------------------------------------

-- The gates' streets out of the city (Metro.GATES), in the city's frame: { along-axis is u?, at,
-- outward sign }.
local GATES = {}
for _, g in Metro.GATES do
	table.insert(GATES, { alongU = g[3] == 0, at = if g[3] == 0 then g[1] else g[2], out = if g[3] == 0 then g[4] else g[3] })
end
MetroEdge.GATES = GATES

-- How far (u, v) is from a gate street's middle (one runs straight out of each gate to the suburb
-- street), and huge away from them.
local function gateDist(u: number, v: number): number
	local best = math.huge
	for _, g in GATES do
		local along = if g.alongU then u else v
		local out = if g.alongU then (if g.out < 0 then V0 - v else v - V1) else (if g.out < 0 then U0 - u else u - U1)
		if out > -1 and out < S + 2 then
			best = math.min(best, math.abs(along - g.at))
		end
	end
	return best
end

-- How far (u, v) is from the suburb street's middle: a loop STREET out from the city's ground,
-- round at the corners; in front it runs on across the highway's valley into the highway's sides
-- (no street under its deck), and the gate streets join it.
local function streetDist(u: number, v: number, d: number): number
	local across = math.abs(d - S)
	if v < V0 and math.abs(u) < Metro.HIGHWAY_HALF then
		across = math.huge
	end
	-- The roadside stop's frontage roads, beside the highway from the exits to the suburb street.
	local au = math.abs(u)
	if au > Metro.HIGHWAY_HALF and v > Metro.EXIT_FROM + 12 and v < V0 - S then
		across = math.min(across, math.abs(au - MetroEdge.FRONTAGE))
	end
	return math.min(across, gateDist(u, v))
end

-- ---- Lots (houses and shops) ------------------------------------------------------------------

-- The buildings' footprints round their origin (studs, as Catalog draws them: front toward +z),
-- and their tops. tests/metroedge.luau checks them against Catalog.
local KINDS: { [string]: { number } } = {
	-- x0, x1, z0, z1, top
	house = { -11.5, 11.5, -11.5, 12.0, 17.5 },
	cottage = { -9.5, 9.5, -12.0, 12.6, 16.2 },
	bungalow = { -10.8, 15.9, -12.3, 10.2, 11.3 },
	duplex = { -15.9, 15.9, -17.4, 10.05, 20.0 },
	townhouse = { -10.1, 16.1, -10.5, 13.3, 24.7 },
	victorian = { -10.0, 16.1, -14.1, 12.8, 33.9 },
	cabin = { -9.5, 9.5, -11.0, 10.1, 14.3 },
	mansion = { -19.6, 23.95, -29.4, 26.0, 33.0 },
	villa = { -25.5, 31.1, -25.0, 33.9, 25.7 },
	gas = { -25.5, 19.4, -19.2, 19.2, 20.2 },
	diner = { -25.1, 25.1, -26.1, 25.4, 23.2 },
	motel = { -25.1, 25.1, -26.1, 25.4, 23.2 },
	burger = { -16.3, 16.3, -17.3, 17.8, 22.1 },
	market = { -19.7, 19.7, -20.9, 21.6, 22.14 },
	tires = { -16.3, 16.3, -17.3, 17.8, 23.4 },
	coffee = { -10.4, 10.4, -10.5, 13.7, 21.8 },
	pizza = { -16.3, 16.3, -17.3, 17.8, 21.2 },
}
MetroEdge.KINDS = KINDS
-- The size each kind is drawn at (its footprint and walls above are the model's own, at 1). The
-- towns' models have 4 to 8 stud doors; the city's standard is a door about 8 studs tall, 1.6 times a
-- 5-stud player, as the civic buildings (shared/CityServices.SCALE), with a garage a parked car fits
-- in and a mailbox (prop:mail, MAIL_SCALE) about waist high. Up to 2026-12-18 they stood at 1: front
-- doors no taller than a player, cottages smaller than the cars going by.
local SCALES: { [string]: number } = {
	house = 1.4, -- 6-stud door
	cottage = 1.75, -- 4.2
	bungalow = 1.4, -- 5.9
	duplex = 1.45, -- 6.2, and its garage
	townhouse = 1.2, -- 7.8
	victorian = 1.35, -- 6.2
	cabin = 1.4, -- 5.6 to 6.2
	mansion = 1.2, -- 8.8
	villa = 1, -- 7.5 already (and its deep plan just fits in front of the suburbs' wall)
	gas = 1.1, -- the shops' 6.6 to 6.8 (the gas station's canopy over a car; the row still ends
	-- short of the suburb street)
	diner = 1.1,
	motel = 1.1,
	burger = 1.1,
	market = 1.1,
	tires = 1.1,
	coffee = 1.1,
	pizza = 1.1,
}
MetroEdge.SCALES = SCALES
function MetroEdge.scaleOf(kind: string): number
	return SCALES[kind] or 1
end
-- Each one's main walls (its biggest upright box): middle x, z, width, depth, top. The far copies
-- (tools/landfar) draw a little inside these, so up close the real model always hides its copy.
MetroEdge.CORE = {
	house = { 0.0, 0.0, 13.0, 12.0, 10.0 },
	cottage = { 0.0, -2.7, 12.4, 7.8, 7.1 },
	bungalow = { -2.1, -2.6, 12.0, 9.2, 7.7 },
	duplex = { 0.0, -3.3, 18.4, 12.0, 6.6 },
	townhouse = { -3.3, -3.4, 12.0, 11.8, 20.1 },
	victorian = { -1.0, -3.2, 12.0, 9.0, 15.6 },
	cabin = { -0.5, -4.0, 9.9, 8.5, 8.6 },
	mansion = { 0.0, -13.5, 27.0, 11.0, 17.0 },
	villa = { -6.5, -12.5, 22.0, 13.0, 16.0 },
	gas = { 15.3, -6.5, 7.5, 6.0, 11.0 },
	diner = { 0.0, -1.0, 32.8, 14.4, 15.0 },
	motel = { 0.0, -1.0, 32.8, 14.4, 15.0 },
	burger = { 0.0, -1.0, 16.4, 14.4, 13.0 },
	market = { 0.0, -3.0, 35.0, 13.0, 14.5 },
	tires = { 0.0, -1.0, 16.4, 14.4, 13.0 },
	coffee = { 0.0, -1.5, 15.0, 12.5, 12.5 },
	pizza = { 0.0, -1.0, 16.4, 14.4, 13.0 },
}
-- Each home kind's designs: the game's own homes as they look upgraded (server/Levels: a kind's
-- model changes at these levels, levels 7+ being a new design, often a short row), so a street isn't
-- the same house over and over. { model, footprint (as KINDS), main walls (as CORE) }. Level 1 is
-- in the client's Catalog; the server hands the client the others (ModelLibrary.Suburbs).
-- tests/metroedge.luau checks every footprint against its model.
local DESIGNS: { [string]: { { any } } } = {
	house = {
		{ "house@1", KINDS.house, MetroEdge.CORE.house, true },
		{ "house@3", { -12.0, 12.0, -12.0, 14.9, 23.0 }, { 0.0, 0.0, 13.6, 12.4, 15.0 } },
	},
	cottage = {
		{ "cottage@1", KINDS.cottage, MetroEdge.CORE.cottage, true },
		{ "cottage@5", { -9.5, 13.0, -12.8, 14.1, 17.3 }, { -0.1, -4.0, 17.2, 10.0, 8.1 }, true },
		{ "cottage@7", { -12.2, 12.2, -9.5, 15.7, 12.9 }, { 0.0, -4.2, 18.2, 7.2, 7.3 } },
		{ "cottage@10", { -12.2, 12.2, -9.5, 15.7, 13.8 }, { 0.0, -4.2, 18.2, 7.2, 8.2 } },
	},
	bungalow = {
		{ "bungalow@1", KINDS.bungalow, MetroEdge.CORE.bungalow, true },
		{ "bungalow@5", { -11.5, 15.9, -13.4, 10.2, 15.0 }, { -2.4, -3.2, 12.6, 10.0, 8.2 }, true },
		{ "bungalow@7", { -12.9, 12.9, -15.3, 9.5, 9.9 }, { 0.0, -0.9, 18.8, 16.4, 7.1 } },
		{ "bungalow@10", { -12.9, 12.9, -15.3, 10.1, 10.8 }, { 0.0, -0.9, 18.8, 16.4, 8.0 } },
	},
	duplex = {
		{ "duplex@1", KINDS.duplex, MetroEdge.CORE.duplex, true },
		{ "duplex@5", { -15.9, 15.9, -17.4, 10.9, 26.0 }, { 0.0, -3.3, 18.4, 12.0, 6.6 }, true },
		{ "duplex@7", { -11.3, 11.7, -12.0, 11.8, 14.8 }, { 0.0, -2.2, 18.2, 13.5, 6.0 } },
		{ "duplex@10", { -11.3, 11.7, -12.0, 11.8, 29.2 }, { 0.0, -2.2, 18.2, 13.5, 6.0 } },
	},
	townhouse = {
		{ "townhouse@1", KINDS.townhouse, MetroEdge.CORE.townhouse },
		{ "townhouse@5", { -11.9, 11.9, -10.5, 10.3, 24.7 }, { 0.0, -3.7, 18.9, 11.3, 20.1 } },
		{ "townhouse@7", { -11.9, 11.9, -14.6, 11.8, 35.2 }, { 0.0, -3.7, 18.9, 11.3, 25.6 } },
		{ "townhouse@10", { -11.9, 11.9, -14.6, 12.1, 37.0 }, { 0.0, -3.7, 18.9, 11.3, 25.6 } },
	},
	victorian = {
		{ "victorian@1", KINDS.victorian, MetroEdge.CORE.victorian, true },
		{ "victorian@5", { -10.0, 19.4, -14.1, 15.7, 40.5 }, { -1.0, -3.2, 12.0, 9.0, 22.2 }, true },
		{ "victorian@7", { -13.8, 13.8, -9.6, 17.7, 26.0 }, { 0.0, -3.5, 18.2, 10.0, 21.0 } },
		{ "victorian@10", { -13.8, 13.8, -9.6, 17.7, 28.2 }, { 0.0, -3.5, 18.2, 10.0, 22.5 } },
	},
	cabin = {
		{ "cabin@1", KINDS.cabin, MetroEdge.CORE.cabin, true },
		{ "cabin@5", { -10.3, 14.3, -10.0, 10.8, 18.0 }, { -1.2, -3.8, 11.5, 9.1, 9.7 }, true },
		{ "cabin@10", { -12.1, 11.3, -10.4, 9.9, 21.2 }, { -2.7, -4.0, 12.8, 10.0, 6.3 } },
	},
	mansion = {
		{ "mansion@1", KINDS.mansion, MetroEdge.CORE.mansion },
		{ "mansion@7", { -23.0, 23.95, -29.4, 26.0, 46.9 }, { 0.0, -13.5, 38.2, 11.0, 25.5 } },
	},
	villa = {
		{ "villa@1", KINDS.villa, MetroEdge.CORE.villa },
		{ "villa@7", { -25.5, 31.1, -25.0, 33.9, 37.2 }, { -1.0, -12.5, 33.0, 13.0, 33.0 } },
	},
}
MetroEdge.DESIGNS = DESIGNS
-- The designs the server hands the client (not in its Catalog: level 2 and up).
function MetroEdge.served(): { string }
	local out = {}
	for _, list in DESIGNS do
		for _, d in list do
			if not string.find(d[1], "@1$") then
				table.insert(out, d[1])
			end
		end
	end
	table.sort(out)
	return out
end
-- Paint for the homes with painted walls (the rest are brick, logs, stone or modern): a lot's walls,
-- and its roof where it isn't under snow, in one of a few soft schemes, or the model's own colours.
-- Each model's shades of its wall (or roof) colour stay lighter or darker than each other.
-- { the model's wall colours, its roof colours (first: the main one) }
local PAINTED: { [string]: { { string } } } = {
	house = { { "#fff3e0" }, {} },
	cottage = { { "#fce4ec", "#facedd", "#fdedf2" }, { "#5d4037", "#8b6155" } },
	bungalow = { { "#fff59d", "#fff375", "#fff7b1" }, { "#546e7a", "#40555e" } },
	victorian = { { "#b39ddb", "#d4ade0", "#aa92d4", "#b7c0e3", "#a891d2" }, { "#4a148c" } },
}
MetroEdge.PAINTED = PAINTED
-- { walls, roof }
local SCHEMES = {
	{ "#dfeedd", "#455a64" }, -- sage, charcoal
	{ "#d8e8f5", "#3f5866" }, -- sky, navy
	{ "#fff1b8", "#6d4c41" }, -- butter, brown
	{ "#f9dde5", "#5d4037" }, -- blush, brown
	{ "#e4dbf2", "#4a3f6b" }, -- lilac, plum
	{ "#d5efe6", "#546e7a" }, -- mint, slate
	{ "#efdcc6", "#7b4b3a" }, -- sand, red-brown
	{ "#c9d6e8", "#37474f" }, -- blue-grey, slate
	{ "#fafafa", "#455a64" }, -- white, charcoal
}
MetroEdge.SCHEMES = SCHEMES

local function hsv(hex: string): (number, number, number)
	local r = tonumber(string.sub(hex, 2, 3), 16) / 255
	local g = tonumber(string.sub(hex, 4, 5), 16) / 255
	local b = tonumber(string.sub(hex, 6, 7), 16) / 255
	local hi, lo = math.max(r, g, b), math.min(r, g, b)
	local d = hi - lo
	local h = 0
	if d > 0 then
		if hi == r then
			h = ((g - b) / d) % 6
		elseif hi == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h /= 6
	end
	return h, if hi > 0 then d / hi else 0, hi
end
local function hex(h: number, s: number, v: number): string
	s, v = math.clamp(s, 0, 1), math.clamp(v, 0, 1)
	local i = math.floor(h * 6) % 6
	local f = h * 6 - math.floor(h * 6)
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	local rgb = ({ { v, t, p }, { q, v, p }, { p, v, t }, { p, q, v }, { t, p, v }, { v, p, q } })[i + 1]
	return string.format("#%02x%02x%02x", math.floor(rgb[1] * 255 + 0.5), math.floor(rgb[2] * 255 + 0.5), math.floor(rgb[3] * 255 + 0.5))
end
-- A shade of the model's main colour (base) moved onto a scheme's colour (to).
local function shift(shade: string, base: string, to: string): string
	local _, ss, sv = hsv(shade)
	local _, bs, bv = hsv(base)
	local th, ts, tv = hsv(to)
	return hex(th, if bs > 0.02 then ts * ss / bs else ts, if bv > 0 then tv * sv / bv else tv)
end

-- A home's colours swapped (its model's colour -> the lot's, "#rrggbb"), or nil to keep its own.
-- (Not the level 7+ designs: rows of homes already each in their own colour.)
function MetroEdge.paintOf(kind: string, seed: number, name: string?): { [string]: string }?
	local own = PAINTED[kind]
	local level = tonumber(string.match(name or "", "@(%d+)") or "1") or 1
	if not own or level >= 7 then
		return nil
	end
	-- (The model's own colours as often as any one scheme.)
	local i = math.floor(hash(seed, 7, 409) * (#SCHEMES + 1))
	local scheme = SCHEMES[i]
	if not scheme then
		return nil
	end
	local out = {}
	for _, c in own[1] do
		out[c] = shift(c, own[1][1], scheme[1])
	end
	for _, c in own[2] do
		out[c] = shift(c, own[2][1], scheme[2])
	end
	return out
end

local HOMES = { "house", "cottage", "bungalow", "duplex", "townhouse", "victorian", "cabin", "house", "cottage", "bungalow" }
local NEAR_CITY = { "townhouse", "duplex", "victorian", "townhouse", "house", "duplex", "victorian", "townhouse" }
local SHOPS = { { "gas", "diner", "coffee", "burger" }, { "market", "tires", "pizza", "motel" } }

-- Walls and roofs for the far copies (tools/landfar), by kind: a pale wall and a roof colour.
MetroEdge.FAR_LOOK = {
	home = { "#e8dcc8", "#8d5a4a" },
	shop = { "#d9d4cc", "#5f6b73" },
}

export type Lot = {
	name: string, -- the Catalog model, "<kind>@1"
	kind: string,
	x: number,
	z: number,
	y: number,
	yaw: number, -- turned so its front (+z) faces the street or highway
	-- Its footprint in the city's frame: middle (u, v), half sizes along and across the street,
	-- and its front's direction (fu, fv): for driveways, the far copies and the tests.
	u: number,
	v: number,
	along: number,
	deep: number,
	fu: number,
	fv: number,
	shop: boolean,
	seed: number,
	core: { number }, -- its main walls (CORE's shape) for its design
	mail: boolean, -- its design has its own mailbox
	top: number, -- its design's top
	scale: number, -- the size it's drawn at (MetroEdge.scaleOf); the sizes above are already scaled
	-- Its yard (homes only: shared/SuburbYards), out from its middle: how far it goes to its left (lo) and
	-- right (hi) as it looks at the street, its back fence's line (under 0: behind it), and whether
	-- its left side is open (no neighbour there whose fence it shares).
	lo: number,
	hi: number,
	back: number,
	open: boolean,
}

local VERGE_HEDGE = 78 -- the hedge along the inner homes' back yards (see MetroEdge.fixed), out from the city

local lotList: { Lot }? = nil

-- Every house and shop, worked out once.
function MetroEdge.lots(): { Lot }
	if lotList then
		return lotList
	end
	local out: { Lot } = {}
	-- design: a home's { model, footprint, main walls } (DESIGNS); shops have the one.
	local function place(kind: string, u: number, v: number, fu: number, fv: number, shop: boolean, seed: number, design: { any }?, yard: { any }?)
		local s = MetroEdge.scaleOf(kind)
		local k0 = if design then design[2] else KINDS[kind]
		local k = { k0[1] * s, k0[2] * s, k0[3] * s, k0[4] * s, k0[5] * s }
		local c0 = if design then design[3] else MetroEdge.CORE[kind]
		-- The origin goes where the footprint's middle should be, less the model's own offset.
		local x, z = Metro.toWorld(u, v)
		local wx, wz = dirWorld(fu, fv)
		local yaw = math.atan2(wx, wz)
		table.insert(out, {
			name = if design then design[1] else `{kind}@1`,
			kind = kind,
			x = x,
			z = z,
			y = MetroEdge.Y,
			yaw = yaw,
			u = u,
			v = v,
			along = math.max(-k[1], k[2]),
			deep = math.max(-k[3], k[4]),
			fu = fu,
			fv = fv,
			shop = shop,
			seed = seed,
			core = { c0[1] * s, c0[2] * s, c0[3] * s, c0[4] * s, c0[5] * s },
			mail = design ~= nil and design[4] == true,
			top = k[5],
			scale = s,
			lo = if yard then yard[1] else 0,
			hi = if yard then yard[1] else 0,
			back = if yard then yard[2] else 0,
			open = yard ~= nil and yard[3],
		})
	end
	-- Along each straight side of the street: a row each side, fronts to the street.
	-- side: { start (u, v), along (du, dv), length, outward (nu, nv) }
	local sides = {
		{ U0, V0, 1, 0, U1 - U0, 0, -1 }, -- front (toward the world)
		{ U1, V0, 0, 1, V1 - V0, 1, 0 }, -- right
		{ U1, V1, -1, 0, U1 - U0, 0, 1 }, -- back
		{ U0, V1, 0, -1, V1 - V0, -1, 0 }, -- left
	}
	local seed = 0
	for si, sd in sides do
		local su, sv, du, dv, len, nu, nv = sd[1], sd[2], sd[3], sd[4], sd[5], sd[6], sd[7]
		for row = 1, 2 do
			local inner = row == 1
			local lastName = ""
			local lastEnd = -1 -- where the last home's yard ended along the side
			local rowOf: { Lot } = {}
			local t = 30
			while t < len - 30 do
				seed += 1
				local pick = hash(si * 7 + row, seed, 401)
				-- The row facing the city: its taller homes (townhouses, duplexes, victorians), a step
				-- between the city's mid-rise edge and the cottages and bungalows behind.
				local kind = if inner then NEAR_CITY[math.floor(pick * #NEAR_CITY) + 1] else HOMES[math.floor(pick * #HOMES) + 1]
				if not inner and hash(si, seed, 402) < 0.08 then
					kind = if hash(si, seed, 408) < 0.5 then "mansion" else "villa"
				end
				-- One of its designs (the plain one as often as any other).
				-- (Never the same as the home before it in the row.)
				local list = DESIGNS[kind]
				local di = math.floor(hash(si * 5 + row, seed, 407) * #list) + 1
				if list[di][1] == lastName then
					di = di % #list + 1
				end
				local design = list[di]
				local ks = MetroEdge.scaleOf(kind)
				local k = { design[2][1] * ks, design[2][2] * ks, design[2][3] * ks, design[2][4] * ks }
				local half = math.max(-k[1], k[2])
				local gap = 10 + 8 * hash(si, seed, 403)
				local mid = t + half + gap / 2
				if mid + half > len - 30 then
					break
				end
				t = mid + half + gap / 2
				-- (An empty lot now and then, a yard between houses.)
				if hash(si * 3 + row, seed, 404) < 0.1 then
					continue
				end
				local bu, bv = su + du * mid, sv + dv * mid
				-- Front planes 5 back from the sidewalk; the inner row faces out, the outer row in.
				-- (deep: the footprint's longer half front to back, so its back clears too.)
				local deep = math.max(-k[3], k[4])
				local front = if inner then S - MetroEdge.WALK - 5 else S + MetroEdge.WALK + 5
				local offset = if inner then front - deep else front + deep
				local u, v = bu + nu * offset, bv + nv * offset
				-- In front: none in the highway's gap, nor across the roadside shops' pads.
				if si == 1 and (math.abs(u) < MetroEdge.GAP + half + 20 or (not inner and math.abs(u) < MetroEdge.SHOPS_U + 90)) then
					continue
				end
				-- Nor on Auto Row's lots (shared/AutoRow: the car businesses take the houses' place).
				if si == 1 and not inner and AutoRow.at(u, v, half + 6) then
					continue
				end
				-- Nor across a gate's street (the inner row stands between the city and the suburb street).
				if inner and gateDist(u, v) < half + MetroEdge.WALK + 6 then
					continue
				end
				local fu, fv = if inner then nu else -nu, if inner then nv else -nv
				-- (Its yard: half the gap to each neighbour, and back to the verge's hedge or the
				-- end fence.)
				local side = half + gap / 2
				local rear = if inner then offset - VERGE_HEDGE - 1.4 else 237.3 - offset
				place(kind, u, v, fu, fv, false, seed, design, { side, -rear, true })
				-- (Neighbours share a fence: the one whose right side it is draws it.)
				local mine = out[#out]
				-- (And off the sidewalk of a gate's street, where one's next door.)
				local right = fv * du - fu * dv -- 1 if its right is on along the side, -1 if it's back
				for _, g in GATES do
					if inner and g.alongU == (du ~= 0) and g.out == nu + nv then
						local off = (g.at - (if g.alongU then u else v)) * (du + dv) * right
						local most = math.abs(off) - MetroEdge.WALK - 1.5
						if off > 0 then
							mine.hi = math.min(mine.hi, most)
						else
							mine.lo = math.min(mine.lo, most)
						end
					end
				end
				local before = rowOf[#rowOf]
				if before and math.abs(mid - side - lastEnd) < 0.01 then
					-- (A home's right runs along the side's way in one row, against it in the other.)
					if right > 0 then
						mine.open = false
					else
						before.open = false
					end
				end
				table.insert(rowOf, mine)
				lastEnd = mid + side
				lastName = design[1]
			end
		end
	end
	-- The roadside shops: a row each side of the highway, fronts to it, their forecourts between.
	for _, side in { -1, 1 } do
		local list = SHOPS[if side < 0 then 1 else 2]
		local v = MetroEdge.SHOPS_FROM
		for i, kind in list do
			local ks = MetroEdge.scaleOf(kind)
			local k = { KINDS[kind][1] * ks, KINDS[kind][2] * ks, KINDS[kind][3] * ks, KINDS[kind][4] * ks }
			local half = math.max(-k[1], k[2])
			local mid = v + half
			v = mid + half + 8
			seed += 1
			place(kind, side * (MetroEdge.SHOPS_U + math.max(-k[3], k[4])), mid, -side, 0, true, seed + i)
		end
	end
	for _, l in out do
		l.y = MetroEdge.sample(l.x, l.z).h
	end
	lotList = out
	return out
end

-- Lots bucketed by 100-stud cell (city frame), for the ground's driveways and the trees.
local LCELL = 100
local lotBuckets: { [number]: { Lot } }? = nil
local function lkey(a: number, b: number): number
	return (a + 2000) * 8192 + (b + 2000)
end
local function lotsNear(u: number, v: number): { Lot }
	if not lotBuckets then
		local buckets: { [number]: { Lot } } = {}
		lotBuckets = buckets
		for _, l in MetroEdge.lots() do
			local r = math.max(l.along, l.deep) + 60
			for a = math.floor((l.u - r) / LCELL), math.floor((l.u + r) / LCELL) do
				for b = math.floor((l.v - r) / LCELL), math.floor((l.v + r) / LCELL) do
					local k = lkey(a, b)
					buckets[k] = buckets[k] or {}
					table.insert(buckets[k], l)
				end
			end
		end
	end
	return (lotBuckets :: any)[lkey(math.floor(u / LCELL), math.floor(v / LCELL))] or {}
end

-- In a lot's paved part (a shop's forecourt) at (u, v)? (Auto Row's paving and the corner parks' paths
-- are parts: shared/SuburbYards.)
local function paved(u: number, v: number): boolean
	for _, l in lotsNear(u, v) do
		-- A shop's forecourt: the building's width, from its front out to the highway's verge. (A
		-- home's driveway is a part: shared/SuburbYards.)
		if l.shop then
			-- (a: along the street, b: out of the lot's front)
			local du, dv = u - l.u, v - l.v
			local a = du * l.fv - dv * l.fu
			local b = du * l.fu + dv * l.fv
			if math.abs(a) < l.along + 6 and b > l.deep - 2 and b < l.deep + 70 then
				return true
			end
		end
	end
	return false
end

-- ---- The ground -------------------------------------------------------------------------------

-- How far into the open (u, v) is: from the city's ground, and from the highway's roadside shops
-- (they stand SHOPS_U out from its middle): the hills rise only past HILLS of it.
function MetroEdge.open(d: number, dh: number, v: number): number
	-- (Before the shops, by the world's edge, the hills come in closer to the highway.)
	local near = 70 * (1 - smooth(MetroEdge.SHOPS_FROM - 80, MetroEdge.SHOPS_FROM, v))
	return math.min(d, dh - 10 + near)
end

-- The ground's height at (x, z) (Landscape.Sample's shape: road is how far the suburb street's
-- middle is; lake and yard don't apply).
function MetroEdge.sample(x: number, z: number): { h: number, road: number, lake: number, yard: number? }
	local u, v = Metro.toCity(x, z)
	local d = boxDist(u, v)
	local dh = hwyDist(u, v)
	-- The suburbs' level; beside the highway, just under its deck, rising to it.
	local h = MetroEdge.Y
	-- Past EXIT_FROM the highway's sides are open: there the ground meets its deck's edge (the slip
	-- roads drive straight off it) and climbs gently to the suburbs' level (still under the deck).
	local exits = smooth(Metro.EXIT_FROM - 30, Metro.EXIT_FROM, v)
	if dh < 260 then
		local hy = Metro.highwayY(math.clamp(v, Metro.HIGHWAY_FROM, Metro.V0))
		local beside = hy - lerp(2.6, 1.2, smooth(Metro.HIGHWAY_HALF, Metro.HIGHWAY_HALF + 10, dh))
		local walled = lerp(beside, h, smooth(Metro.HIGHWAY_HALF + 10, 110, dh))
		-- (Under the deck the ground drops well away: Roblox draws Terrain seen from 25 studs up
		-- or more at a coarse level of detail that filled a shallow gap under the deck and drew
		-- snow over the road, Kegan 2026-12-18. Deep under its middle like the dip before the
		-- exits, back up to just under its edges, where the slip roads meet it.)
		local under = lerp(MetroEdge.UNDER_DECK, 2.6, smooth(Metro.HIGHWAY_HALF - 6, Metro.HIGHWAY_HALF - 1, dh))
		local level = if dh < Metro.HIGHWAY_HALF then hy - under else lerp(hy - 0.15, h, smooth(Metro.HIGHWAY_HALF + 2, 120, dh))
		h = lerp(walled, level, exits)
	end
	-- The hills, past the suburbs and away from the highway, lower in front of the city.
	local open = MetroEdge.open(d, dh, v)
	local rise = smooth(MetroEdge.HILLS, MetroEdge.HILLS + 300, open)
	local fall = 1 - smooth(OUT - 380, OUT - 20, d)
	if rise > 0 and fall > 0 then
		local front = lerp(0.6, 1, smooth(V0 - 300, V0 + 500, v))
		local tall = (60 + 110 * fbm(x / 900, z / 900, 301, 3)) * front
		local shape = 0.5 + 0.65 * fbm(x / 320, z / 320, 302, 4)
		h += tall * shape * rise * fall
	end
	-- A gentle roll past the suburbs.
	h += 8 * (fbm(x / 160, z / 160, 303, 3) - 0.5) * smooth(MetroEdge.HILLS - 20, MetroEdge.HILLS + 60, open)
	-- And a sheer cliff just past where players can go (MetroEdge.beyond), rising from the foot of
	-- the hidden wall (MetroEdge.fixed), so the suburbs end at rock,
	-- not at an invisible wall in an open field. Shared/Landscape's rim is the same range.
	local past = MetroEdge.beyond(u, v, d)
	-- (Its foot wanders back from the wall a little, with buttresses and gullies, so it never runs
	-- in a dead straight line along the city's side.)
	local foot = MetroEdge.CLIFF_OUT + MetroEdge.cliffWander(x, z)
	if past > foot and fall > 0 then
		-- (Sheerest at its foot, easing back near the top, with a few ledges.)
		local k = smooth(foot, foot + MetroEdge.CLIFF_RUN, past) ^ 0.6
		k = 0.85 * k + 0.15 * math.floor(k * 4 + 0.5) / 4
		h += (90 + 200 * fbm(x / 300, z / 300, 304, 3)) * k * fall
		-- Craggy peaks behind its top.
		h += 240 * ridge(x / 500, z / 500, 305, 5) ^ 1.2 * smooth(foot + MetroEdge.CLIFF_RUN, 260, past) * fall
	end
	-- (And Route 55's canyon through them, once it's open: shared/Route55.)
	h = Route55.carve(u, v, h)
	-- Down to the rim, where the far land (pressed down under all this) carries on.
	h = lerp(h, MetroEdge.RIM_Y, smooth(OUT - 300, OUT - 5, d))
	-- And to the world's edge level at the world's edge, where shared/Landscape's ground meets it.
	-- (Narrower by the roadside stop, whose first forecourts come within 70 of the world's edge.)
	-- (Where shared/Landscape's rim stands at the edge, its height there: the cliffs run on.)
	h = lerp(Landscape.edgeY(x, z), h, smooth(0, lerp(90, 50, exits * (1 - smooth(260, 300, dh))), edgeDist(x, z)))
	return { h = h, road = streetDist(u, v, d), lake = 9, yard = nil }
end

-- How far the Terrain at (x, z) is pressed down under the streets' own parts (shared/SuburbStreets,
-- their tops at sample's height), so it never shows through them: server/Landscape takes it off.
MetroEdge.BED = 1.2
function MetroEdge.bed(x: number, z: number, road: number): number
	if road >= MetroEdge.WALK or MetroEdge.solid(x, z) then
		return 0
	end
	-- (All of it under the asphalt, none under the back of the sidewalk: a voxel being 4 studs
	-- across, the Terrain Roblox draws would sag past the sidewalk's edge too, and bare its side.)
	return MetroEdge.BED * smooth(MetroEdge.WALK - 2, MetroEdge.STREET_HALF + 0.5, road)
end

-- What the ground's top at (x, z) is made of (shared/Landscape.material's names).
function MetroEdge.material(x: number, z: number, s: { h: number, road: number }, slope: number, season: string?): string
	local winter = season == "winter"
	if MetroEdge.solid(x, z) then
		if s.road < MetroEdge.STREET_HALF then
			return "Asphalt"
		end
		if s.road < MetroEdge.WALK then
			return "Pavement"
		end
	elseif s.road < MetroEdge.STREET_HALF then
		-- (Out of sight under the streets' own parts, shared/SuburbStreets; the far copy and the map
		-- take their colour from it. No pavement: a voxel is 4 studs across, and would show as a
		-- ragged edge past the sidewalk.)
		return "Asphalt"
	end
	local u, v = Metro.toCity(x, z)
	local d = boxDist(u, v)
	if v < V0 and math.abs(u) < MetroEdge.ROADSIDE_U and paved(u, v) then
		return "Pavement"
	end
	-- Bare rock only where it's steep (the cliffs, the crags), all of a piece: a lower bar on high
	-- ground speckled the hills' faces with rock wherever their slope hovered round it.
	if slope > MetroEdge.ROCK_SLOPE then
		-- (In winter, snow-filled gullies streak down the cliffs past the walls, so their rock
		-- doesn't read as one long dark band along the city's side.)
		-- (Broad streaks, not small blotches: from a tower's roof small ones read as camouflage.)
		-- (They wander as they run down the face, the height shifting the pattern, with ragged
		-- edges, so none stands as a straight vertical stripe.)
		local gully = fbm((x + 0.9 * s.h) / 150, (z - 0.7 * s.h) / 150, 310, 2) + 0.12 * (fbm(x / 34, (z + s.h) / 34, 311, 2) - 0.5)
		if winter and slope < 12 and MetroEdge.beyond(u, v, d) > 0 and gully > 0.55 then
			return "Snow"
		end
		-- (Snow lies on the cliffs' gentler ledges too, so bare rock is only the sheerest faces and
		-- the long cliff breaks up instead of standing as one dark wall over the snow at its foot.)
		if winter and slope < MetroEdge.SNOW_LEDGE then
			return "Snow"
		end
		-- (The cliffs past the walls show bands of darker slate, like shared/Landscape's rim.)
		-- (Wavy and tilted, so no band runs level and straight along the cliff.)
		local dip = 0.04 * (x + z)
		if slope > 1.1 and math.floor((s.h + dip + 40 * fbm(x / 160, z / 160, 306, 2)) / 26) % 3 == 0 then
			return "Slate"
		end
		return "Rock"
	end
	-- (Route 55's canyon floor: bare dry ground, too sheltered for the snow to lie.)
	if d > MetroEdge.WALL and Route55.inside(u, v, 8) then
		return "Ground"
	end
	if winter then
		return "Snow"
	end
	-- The forest floor under the woods, grass elsewhere.
	if d > MetroEdge.HILLS + 80 and fbm(x / 650, z / 650, 304, 3) > 0.5 then
		return "Ground"
	end
	return "Grass"
end

-- ---- The forest -------------------------------------------------------------------------------

local treeList: { [string]: { { any } } } = {}

-- The hills' trees, in shared/Landscape.trees' shape: { x, z, y (ground), kind, scale, turn }.
-- Clumps of pines (and oaks), off the suburbs, the shops and the world's edge; on any slope a
-- tree can stand on.
function MetroEdge.trees(season: string?): { { any } }
	local key = season or ""
	if treeList[key] then
		return treeList[key]
	end
	local out: { { any } } = {}
	local CELL_T = 86
	for iu = math.floor((U0 - OUT) / CELL_T), math.ceil((U1 + OUT) / CELL_T) do
		for iv = math.floor((V0 - OUT) / CELL_T), math.ceil((V1 + OUT) / CELL_T) do
			local u = (iu + 0.15 + 0.7 * hash(iu, iv, 411)) * CELL_T
			local v = (iv + 0.15 + 0.7 * hash(iu, iv, 412)) * CELL_T
			local d = boxDist(u, v)
			if d <= 0 or d > OUT - 60 then
				continue
			end
			local open = MetroEdge.open(d, hwyDist(u, v), v)
			if open < MetroEdge.HILLS + 40 or Route55.bare(u, v) then
				continue
			end
			local x, z = Metro.toWorld(u, v)
			if edgeDist(x, z) < 60 then
				continue
			end
			-- Woods in clumps, thickest on the hills.
			local clump = smooth(0.38, 0.6, fbm(x / 650, z / 650, 304, 3))
			local density = (0.12 + 0.68 * clump) * smooth(MetroEdge.HILLS + 40, MetroEdge.HILLS + 200, open)
			if hash(iu, iv, 413) > density then
				continue
			end
			local here = MetroEdge.sample(x, z)
			local dx = MetroEdge.sample(x + 6, z).h - MetroEdge.sample(x - 6, z).h
			local dz = MetroEdge.sample(x, z + 6).h - MetroEdge.sample(x, z - 6).h
			if math.sqrt(dx * dx + dz * dz) / 12 > 0.6 then
				continue
			end
			local kind = if hash(iu, iv, 414) < 0.22 then "oak" else "pine"
			table.insert(out, { x, z, here.h, kind, 2.4 + 1.6 * hash(iu, iv, 415), hash(iu, iv, 416) * 2 * math.pi })
		end
	end
	-- A grove each side of the highway where it comes in past the world's edge, before the shops.
	local GROVE = 26
	for iv = math.floor(Metro.HIGHWAY_FROM / GROVE), math.floor((MetroEdge.SHOPS_FROM - 30) / GROVE) do
		for side = -1, 1, 2 do
			for row = 0, 3 do
				local v = (iv + 0.2 + 0.6 * hash(iv, row * side, 421)) * GROVE
				local u = side * (78 + row * 26 + 10 * hash(iv, row * side, 422))
				local x, z = Metro.toWorld(u, v)
				if not MetroEdge.inside(x, z) or edgeDist(x, z) < 25 or hash(iv, row * side, 423) > 0.62 then
					continue
				end
				local here = MetroEdge.sample(x, z)
				table.insert(out, { x, z, here.h, "pine", 1.5 + 0.8 * hash(iv, row * side, 424), hash(iv, row * side, 425) * 2 * math.pi })
			end
		end
	end
	treeList[key] = out
	return out
end

-- ---- The suburbs' small things (client/CityProps) ----------------------------------------------

-- The houses and shops, and round them yard trees, mailboxes and street lamps, in Metro.props'
-- shape: { name, x, y, z, yaw, seed, scale, reach }.
-- The verge round the city (see MetroEdge.props and .fixed): each straight side of the city's
-- ground { start u, v, along du, dv, length, out nu, nv }, the tree rows' and hedge's distance out.
local VERGE_SIDES = {
	{ U0, V0, 1, 0, U1 - U0, 0, -1 },
	{ U1, V0, 0, 1, V1 - V0, 1, 0 },
	{ U1, V1, -1, 0, U1 - U0, 0, 1 },
	{ U0, V1, 0, -1, V1 - V0, -1, 0 },
}
local VERGE_TREES = { 24, 50 }
local VERGE_CORNER = 135 -- clear of the corner parks
-- Room for the verge at (u, v) on side si: not in a gate's street, nor in front by the highway's
-- valley and the roadside stop.
local function vergeOpen(si: number, u: number, v: number): boolean
	if gateDist(u, v) < MetroEdge.WALK + 10 then
		return false
	end
	if si == 1 and math.abs(u) < MetroEdge.ROADSIDE_U + 40 then
		return false
	end
	return true
end

-- Set this far into the ground, or the tips of a tree's roots and a bush's round underside show clear of
-- the Terrain, which Roblox draws a little lower between its voxels.
MetroEdge.ROOTED = { ["tree@1"] = 0.35, ["pine@1"] = 0.35, ["bush@1"] = 0.6 }

-- On one of the street's straight sides (not round a corner, nor past the solid front) at (u, v)?
function MetroEdge.straight(u: number, v: number): boolean
	return (u > U0 and u < U1 and not (v < V0 and math.abs(u) < MetroEdge.FRONTAGE + MetroEdge.WALK + 12)) or (v > V0 and v < V1)
end

-- Which back corner of a home's yard a tree stands in: -1 its left, 1 its right, 0 none.
function MetroEdge.treeSide(l: Lot): number
	return if hash(l.seed, 1, 406) >= 0.55 then 0 elseif hash(l.seed, 0, 405) < 0.5 then 1 else -1
end

function MetroEdge.props(): { { [string]: any } }
	local out = {}
	local function add(name: string, u: number, v: number, yaw: number, seed: number, scale: number, reach: number)
		local x, z = Metro.toWorld(u, v)
		table.insert(out, { name = name, x = x, y = MetroEdge.sample(x, z).h - (MetroEdge.ROOTED[name] or 0), z = z, yaw = yaw, seed = seed, scale = scale, reach = reach })
	end
	-- Street lamps along the street's inner sidewalk (raised: shared/SuburbStreets).
	local CURB = shared("SuburbStreets").CURB
	local Yards = shared("SuburbYards")
	local lamps: { { number } } = {}
	local sides = {
		{ U0, V0 - S, 1, 0, U1 - U0, 0, 1 },
		{ U1 + S, V0, 0, 1, V1 - V0, -1, 0 },
		{ U1, V1 + S, -1, 0, U1 - U0, 0, -1 },
		{ U0 - S, V1, 0, -1, V1 - V0, 1, 0 },
	}
	for si, sd in sides do
		local t = 40
		while t < sd[5] - 20 do
			-- (Moved along a little where it would stand on a home's driveway or front path.)
			local u, v = 0, 0
			for j = 0, 8 do
				local at = t + (if j % 2 == 0 then 1 else -1) * ((j + 1) // 2) * 2.5
				u = sd[1] + sd[3] * at + sd[6] * (MetroEdge.STREET_HALF + 2)
				v = sd[2] + sd[4] * at + sd[7] * (MetroEdge.STREET_HALF + 2)
				local blocked = false
				for _, l in lotsNear(u, v) do
					blocked = blocked or Yards.inWay(l, u, v, 1.4)
				end
				if not blocked then
					break
				end
			end
			-- (None under the highway's deck nor in a gate street's mouth.)
			if not (si == 1 and math.abs(u) < Metro.HIGHWAY_HALF + 12) and gateDist(u, v) > MetroEdge.WALK + 4 then
				-- (Facing the street: away from the city.)
				local wx, wz = dirWorld(-sd[6], -sd[7])
				add("prop:lamp", u, v, math.atan2(wx, wz), si * 1000 + t, 1, 400)
				if MetroEdge.straight(u, v) then
					out[#out].y += CURB
				end
				table.insert(lamps, { u, v })
			end
			t += 110
		end
	end
	for _, l in MetroEdge.lots() do
		-- (box: its main walls, solid, so cars stop at them: { x, z, width, depth, top } in the model's frame.)
		table.insert(out, { name = l.name, x = l.x, y = l.y, z = l.z, yaw = l.yaw, seed = l.seed, scale = l.scale, reach = if l.shop then 900 else 540, box = l.core, paint = MetroEdge.paintOf(l.kind, l.seed, l.name) })
		if l.shop then
			-- Cars parked nose in along its forecourt (not at the gas station's pumps), and a lamp at
			-- its corner by the frontage road.
			local au, av = l.fv, -l.fu
			local k = 0
			for row, b in if l.kind == "gas" then {} else { l.deep + 14, l.deep + 32 } do
				local a = -l.along + 6
				while a < l.along - 5 do
					k += 1
					if hash(l.seed, k, 433) < 0.7 then
						local cu, cv = l.u + au * a + l.fu * b, l.v + av * a + l.fv * b
						-- (The first row nose in to the shop, the second backing onto it.)
						local wx, wz = dirWorld(if row == 1 then -l.fu else l.fu, if row == 1 then -l.fv else l.fv)
						add("car", cu, cv, math.atan2(wx, wz), l.seed * 13 + k, 1, 500)
						-- (Whose car park it's in: After Dark's diner meet takes the diner's over at
						-- night, client/CityProps leaves these out then.)
						out[#out].meet = l.kind
					end
					a += 10
				end
			end
			local lu, lv = l.u + au * (l.along + 4) + l.fu * (l.deep + 44), l.v + av * (l.along + 4) + l.fv * (l.deep + 44)
			local wx, wz = dirWorld(l.fu, l.fv)
			add("prop:lamp", lu, lv, math.atan2(wx, wz), l.seed, 1, 400)
			continue
		end
		-- (a: along the street, b: out of the lot's front, in the city's frame)
		local au, av = l.fv, -l.fu
		local function at(a: number, b: number): (number, number)
			return l.u + au * a + l.fu * b, l.v + av * a + l.fv * b
		end
		-- A fire hydrant at the kerb now and then, on the line between two yards (clear of driveways and
		-- of the street's lamps). The mailboxes are the yards' own: shared/SuburbYards.
		if hash(l.seed, 4, 406) < 0.16 then
			local hu, hv = at(l.hi, l.deep + 8.2)
			local clear = MetroEdge.straight(hu, hv) and gateDist(hu, hv) > MetroEdge.WALK + 4
			for _, q in lamps do
				if math.abs(q[1] - hu) + math.abs(q[2] - hv) < 8 then
					clear = false
				end
			end
			if clear then
				add("prop:hydrant", hu, hv, l.yaw, l.seed, 0.85, 260)
				out[#out].y += CURB
			end
		end
		-- A tree in a back corner of the yard now and then, over the roof from the street.
		local side = MetroEdge.treeSide(l)
		if side ~= 0 then
			local tu, tv = at(side * (l.hi - 5.5), l.back + 5.5)
			add("tree@1", tu, tv, hash(l.seed, 2, 406) * 2 * math.pi, l.seed, 1.3 + 0.5 * hash(l.seed, 3, 406), 700)
		end
	end
	-- The verge between the city's sidewalk and the houses' back yards: two staggered rows of street
	-- trees (VERGE_TREES out from the city's ground), a hedge behind them (MetroEdge.fixed).
	for si, sd in VERGE_SIDES do
		local t = VERGE_CORNER
		local k = 0
		while t < sd[5] - VERGE_CORNER do
			k += 1
			local row = (k % 2) + 1
			local d = VERGE_TREES[row] + 6 * (hash(si, k, 471) - 0.5)
			local a = t + 8 * (hash(si, k, 472) - 0.5)
			local u = sd[1] + sd[3] * a + sd[6] * d
			local v = sd[2] + sd[4] * a + sd[7] * d
			if vergeOpen(si, u, v) then
				add(if hash(si, k, 473) < 0.35 then "pine@1" else "tree@1", u, v, hash(si, k, 474) * 2 * math.pi, si * 3000 + k, 1.2 + 0.5 * hash(si, k, 475), 700)
			end
			t += 26
		end
	end
	-- The trees on the greens beside the gate streets (shared/SuburbYards.greens).
	for i, g in Yards.greens(MetroEdge) do
		for k, t in g.trees do
			add(if hash(i, k, 477) < 0.3 then "pine@1" else "tree@1", t[1], t[2], hash(i, k, 478) * 2 * math.pi, 9000 + i * 10 + k, 1.2 + 0.4 * hash(i, k, 479), 700)
		end
	end
	-- Trees outside each bend of the street, between it and the end fence.
	for ci, c in { { U1, V0, -math.pi / 2 }, { U1, V1, 0 }, { U0, V1, math.pi / 2 }, { U0, V0, math.pi } } do
		for k = 1, 9 do
			local a = c[3] + (k - 0.5 + 0.5 * (hash(ci, k, 481) - 0.5)) / 9 * math.pi / 2
			local d = S + MetroEdge.WALK + (if k % 2 == 0 then 42 else 16) + 6 * hash(ci, k, 482)
			add(if hash(ci, k, 483) < 0.4 then "pine@1" else "tree@1", c[1] + d * math.cos(a), c[2] + d * math.sin(a), hash(ci, k, 484) * 2 * math.pi, 9500 + ci * 10 + k, 1.2 + 0.5 * hash(ci, k, 485), 700)
		end
	end
	-- The corner parks' models, benches and trees.
	for _, park in MetroEdge.parks() do
		for _, it in park.items do
			table.insert(out, { name = it.name, x = it.x, y = it.y, z = it.z, yaw = it.yaw, seed = it.seed, scale = it.scale, reach = it.reach, box = it.box, paint = it.paint })
		end
	end
	return out
end

-- ---- The corner parks -------------------------------------------------------------------------

-- At each corner of the suburb street, between it and the city: a park, its biggest model in the
-- middle, two more either side, benches and trees, and its name on a sign by the street.
-- Placed { m model, a, b, t turn } with a, b out from the city ground's corner (along u, along v), and
-- turn: "d" faces the street across the corner, "u" / "v" faces out along u / v.
local PARKS: { any } = {
	{ name = "MAPLE PARK", corner = { -1, -1 }, items = { { m = "playground@1", a = 55, b = 55, t = "d" }, { m = "pond@1", a = 100, b = 8, t = "u" }, { m = "picnic@1", a = 10, b = 100, t = "v" }, { m = "picnic@1", a = 26, b = 104, t = "v" } } },
	{ name = "RIDGE SKATE PARK", corner = { 1, -1 }, items = { { m = "skatepark@1", a = 55, b = 55, t = "d" }, { m = "court@1", a = 100, b = 4, t = "u" }, { m = "hotdog@1", a = 8, b = 100, t = "v" } } },
	{ name = "SUNNY MINI GOLF", corner = { 1, 1 }, items = { { m = "minigolf@1", a = 55, b = 55, t = "d" }, { m = "icecream@1", a = 97, b = 4, t = "u" }, { m = "flowers@1", a = 8, b = 100, t = "v" }, { m = "flowers@1", a = 24, b = 104, t = "v" } } },
	{ name = "WILLOW GARDENS", corner = { -1, 1 }, items = { { m = "garden@1", a = 55, b = 55, t = "d" }, { m = "gazebo@1", a = 100, b = 6, t = "u" }, { m = "fountain@1", a = 6, b = 100, t = "v" } } },
}
MetroEdge.PARK_NAMES = {}
for _, p in PARKS do
	table.insert(MetroEdge.PARK_NAMES, p.name)
end
-- The solid parts of the park models cars stop at (the rest, the gazebo too, you walk through):
-- { x, z, width, depth, top } in the model's frame.
local PARK_SOLID: { [string]: { number } } = {
	["fountain@1"] = { 0, 0, 18, 18, 3 },
	["icecream@1"] = { 0, -1, 16.4, 14.4, 13 },
	["hotdog@1"] = { 1.4, 0, 10.8, 6, 6.7 },
}
export type Park = { name: string, u: number, v: number, x: number, z: number, cu: number, cv: number, items: { { [string]: any } }, paths: { { number } } }
local parkList: { Park }? = nil

function MetroEdge.parks(): { Park }
	if parkList then
		return parkList
	end
	local out: { Park } = {}
	for pi, p in PARKS do
		local su, sv = p.corner[1], p.corner[2]
		local cu, cv = if su < 0 then U0 else U1, if sv < 0 then V0 else V1
		local items = {}
		local function add(name: string, a: number, b: number, fu: number, fv: number, seed: number, scale: number, reach: number, box: { number }?)
			local u, v = cu + su * a, cv + sv * b
			local x, z = Metro.toWorld(u, v)
			local wx, wz = dirWorld(fu, fv)
			table.insert(items, { name = name, u = u, v = v, x = x, z = z, y = MetroEdge.sample(x, z).h - (MetroEdge.ROOTED[name] or 0), yaw = math.atan2(wx, wz), seed = seed, scale = scale, reach = reach, box = box })
		end
		for k, it in p.items do
			local fu, fv = if it.t == "v" then 0 else su, if it.t == "u" then 0 else sv
			add(it.m, it.a, it.b, fu, fv, pi * 100 + k, 1, 700, PARK_SOLID[it.m])
		end
		-- Paved paths from its sign by the street to the middle, and on to the other two; lamps and
		-- benches beside them, flower beds by the sign, bushes and trees round the edge.
		local SIGN = (S - MetroEdge.WALK - 9) / math.sqrt(2)
		local paths = { { SIGN, SIGN, p.items[1].a, p.items[1].b } }
		for k = 2, 3 do
			table.insert(paths, { p.items[1].a, p.items[1].b, p.items[k].a, p.items[k].b })
		end
		for k, ln in paths do
			-- (Beside each path, halfway along: a lamp one side and a bench the other, facing it.)
			local da, db = ln[3] - ln[1], ln[4] - ln[2]
			local len = math.sqrt(da * da + db * db)
			local na, nb = -db / len, da / len
			local t = if k == 1 then 0.35 else 0.62
			local ma, mb = ln[1] + da * t, ln[2] + db * t
			add("prop:lamp", ma + na * 6, mb + nb * 6, -na * su, -nb * sv, pi * 100 + 10 + k, 1, 400, nil)
			add("bench@1", ma - na * 7, mb - nb * 7, na * su, nb * sv, pi * 100 + 20 + k, 1, 360, nil)
		end
		for k, side in { -1, 1 } do
			add("flowers@1", SIGN - 8 + side * 13, SIGN - 8 - side * 13, su, sv, pi * 100 + 30 + k, 0.8, 360, nil)
		end
		for k, ab in { { 30, 104 }, { 104, 30 }, { 12, 50 }, { 50, 12 } } do
			add("bush@1", ab[1], ab[2], su, sv, pi * 100 + 35 + k, 0.8 + 0.3 * hash(pi, k, 432), 360, nil)
			-- (Its winter look makes the middle ball all white, bigger than the green ones: a giant snowball.)
			items[#items].paint = { ["#f5f8fa"] = "#3a8a3e" }
		end
		for k, ab in { { 18, 18 }, { 109, 57 }, { 57, 109 }, { 116, 44 }, { 44, 116 }, { 10, 76 }, { 76, 10 }, { 34, 4 }, { 4, 34 } } do
			local seed = pi * 100 + 40 + k
			add(if hash(seed, 1, 431) < 0.3 then "pine@1" else "tree@1", ab[1], ab[2], 0, 1, seed, 1.15 + 0.4 * hash(seed, 0, 431), 700, nil)
		end
		local pathsUV = {}
		for _, ln in paths do
			table.insert(pathsUV, { cu + su * ln[1], cv + sv * ln[2], cu + su * ln[3], cv + sv * ln[4] })
		end
		local mu, mv = cu + su * 55, cv + sv * 55
		local mx, mz = Metro.toWorld(mu, mv)
		table.insert(out, { name = p.name, u = mu, v = mv, x = mx, z = mz, cu = su, cv = sv, items = items, paths = pathsUV })
	end
	parkList = out
	return out
end

-- ---- Where players can go ---------------------------------------------------------------------

-- How far (u, v) lies past the hidden walls round where players can go (under 0 inside): WALL
-- round the city's ground, and in front the roadside stop's sides (ROADSIDE_U each side of the
-- highway). (d: boxDist(u, v), if known.)
MetroEdge.CLIFF_OUT = 2 -- the cliff's foot is this far past the wall (the wall stands at its foot)
MetroEdge.CLIFF_RUN = 46 -- and it's this far from foot to top
MetroEdge.CLIFF_WANDER = 26 -- the foot wanders back from the wall by up to this
MetroEdge.ROCK_SLOPE = 1.05 -- the hills are bare rock (not grass or snow) only this steep
MetroEdge.SNOW_LEDGE = 1.5 -- in winter, rock slopes gentler than this still hold snow

-- How far the cliff's foot stands back from MetroEdge.CLIFF_OUT at (x, z), 0..CLIFF_WANDER.
function MetroEdge.cliffWander(x: number, z: number): number
	local w = 34 * (fbm(x / 600, z / 600, 307, 3) - 0.2) + 14 * (fbm(x / 140, z / 140, 308, 2) - 0.5)
	return math.clamp(w, 0, MetroEdge.CLIFF_WANDER)
end
function MetroEdge.beyond(u: number, v: number, d: number?): number
	local past = (d or boxDist(u, v)) - MetroEdge.WALL
	-- (In front the wall is broken for the roadside stop, whose sides are walled instead.)
	if v < V0 - MetroEdge.WALL or (v < V0 and math.abs(u) < MetroEdge.ROADSIDE_U) then
		past = math.min(past, math.abs(u) - MetroEdge.ROADSIDE_U)
	end
	return past
end

-- Inside the drivable suburbs (not the city's own ground, not the highway's deck)?
function MetroEdge.reachable(x: number, z: number): boolean
	local u, v = Metro.toCity(x, z)
	local d = boxDist(u, v)
	if d <= 0 then
		return false
	end
	if v < V0 and math.abs(u) < MetroEdge.ROADSIDE_U then
		return math.abs(u) > Metro.HIGHWAY_HALF and v > Metro.EXIT_FROM
	end
	return d < MetroEdge.WALL or Route55.inside(u, v)
end

-- In the roadside stop, by the highway before the suburb street?
function MetroEdge.roadside(x: number, z: number): boolean
	local u, v = Metro.toCity(x, z)
	return math.abs(u) > Metro.HIGHWAY_HALF and math.abs(u) < MetroEdge.ROADSIDE_U and v > Metro.EXIT_FROM and v < V0 - S - MetroEdge.WALK
end

-- Well under the suburbs' ground (fell through, or the Terrain hasn't streamed in yet): true, with
-- where to stand (the ground's height, here).
function MetroEdge.fallen(x: number, y: number, z: number): (boolean, number?)
	if y < -400 or not MetroEdge.reachable(x, z) then
		return false, nil
	end
	local g = MetroEdge.sample(x, z).h
	if y < g - 8 then
		return true, g
	end
	return false, nil
end

-- The invisible wall round the suburbs and the parks' name signs, in Metro.fixed's shape (world
-- space, built by client/Metro with the city's own).
function MetroEdge.fixed(season: string?): { { [string]: any } }
	local out = {}
	local W, RU, HALF = MetroEdge.WALL, MetroEdge.ROADSIDE_U, Metro.HIGHWAY_HALF
	local function put(p: { [string]: any }, u: number, v: number, turn: number)
		p.x, p.z = Metro.toWorld(u, v)
		p.ry = turn + Metro.YAW
		table.insert(out, p)
	end
	local function wall(ua: number, va: number, ub: number, vb: number)
		local du, dv = ub - ua, vb - va
		local len = math.sqrt(du * du + dv * dv)
		if len < 0.5 then
			return
		end
		local n = math.ceil(len / 2000)
		for k = 0, n - 1 do
			local f = (k + 0.5) / n
			-- (Long walls run along their own z; a little longer than their stretch, so the joins close.)
			put({ n = "Edge", s = "Block", y = Metro.Y + 60, w = 10, h = 260, d = len / n + 6, c = "#808080", solid = true, hidden = true }, ua + du * f, va + dv * f, math.atan2(du, dv))
		end
	end
	-- Round the city's ground at WALL, rounded at the corners, broken in front for the roadside stop.
	local pts: { { number } } = {}
	local function arc(cu: number, cv: number, a0: number, a1: number)
		for k = 0, 12 do
			local a = a0 + (a1 - a0) * k / 12
			table.insert(pts, { cu + W * math.cos(a), cv + W * math.sin(a) })
		end
	end
	table.insert(pts, { RU, V0 - W })
	arc(U1, V0, -math.pi / 2, 0)
	arc(U1, V1, 0, math.pi / 2)
	arc(U0, V1, math.pi / 2, math.pi)
	arc(U0, V0, math.pi, 3 * math.pi / 2)
	table.insert(pts, { -RU, V0 - W })
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		if Past.OPEN and a[1] == b[1] and a[1] > U1 and b[2] - a[2] > 1000 then
			-- (Along the far side, open where Route 55 goes through; its own walls carry on from there.)
			local _, v = Route55.point(Route55.HOUSE_WALL)
			wall(a[1], a[2], a[1], v - Route55.WALL - 8)
			wall(a[1], v + Route55.WALL + 8, a[1], b[2])
			for _, q in Route55.walls() do
				wall(q[1], q[2], q[3], q[4])
			end
		else
			wall(a[1], a[2], b[1], b[2])
		end
	end
	-- The roadside stop's sides and end, closing on the highway's own walls before the exits.
	for _, side in { -1, 1 } do
		wall(side * RU, V0 - W, side * RU, Metro.EXIT_FROM)
		wall(side * RU, Metro.EXIT_FROM, side * (HALF + 0.5), Metro.EXIT_FROM)
		wall(side * (HALF + 5.5), Metro.EXIT_FROM - 45, side * (HALF + 5.5), Metro.EXIT_FROM)
	end
	local winter = season == "winter"
	-- The verge's hedge along the houses' back yards, in stretches between the gates' streets.
	for si, sd in VERGE_SIDES do
		local a, from = VERGE_CORNER, nil
		local function flush(to: number)
			if not from or to - from < 6 then
				return
			end
			local len = to - from
			local n = math.ceil(len / 300)
			for k = 0, n - 1 do
				local b0 = from + len * k / n
				local b1 = from + len * (k + 1) / n
				local m = (b0 + b1) / 2
				local u = sd[1] + sd[3] * m + sd[6] * VERGE_HEDGE
				local v = sd[2] + sd[4] * m + sd[7] * VERGE_HEDGE
				local base = MetroEdge.sample(Metro.toWorld(u, v)).h
				local turn = math.atan2(sd[3], sd[4])
				put({ n = "Hedge", s = "Block", y = base + 1.4, w = 2.6, h = 3.4, d = b1 - b0, c = shared("SuburbYards").lookOf(season).hedge, m = "Grass", solid = true }, u, v, turn)
				if winter then
					put({ n = "HedgeSnow", s = "Block", y = base + 3.25, w = 2.8, h = 0.5, d = b1 - b0 + 0.2, c = "#f1f5f7", m = "Snow" }, u, v, turn)
				end
			end
		end
		while a <= sd[5] - VERGE_CORNER do
			local u = sd[1] + sd[3] * a + sd[6] * VERGE_HEDGE
			local v = sd[2] + sd[4] * a + sd[7] * VERGE_HEDGE
			if vergeOpen(si, u, v) then
				from = from or a
			else
				flush(a)
				from = nil
			end
			a += 4
		end
		flush(math.min(a, sd[5] - VERGE_CORNER))
	end
	-- The parks' name signs, by the suburb street across each corner.
	for _, p in MetroEdge.parks() do
		local su, sv = p.cu, p.cv
		local cu, cv = if su < 0 then U0 else U1, if sv < 0 then V0 else V1
		local a = (S - MetroEdge.WALK - 9) / math.sqrt(2)
		local u, v = cu + su * a, cv + sv * a
		-- (Its face, the board's front (-z), toward the street.)
		local turn = math.atan2(-su, -sv)
		local au, av = math.cos(turn), -math.sin(turn)
		local base = MetroEdge.sample(Metro.toWorld(u, v)).h
		for _, k in { -1, 1 } do
			-- (At the board's ends: across its face they stood in front of the name's first and last letters.)
			put({ n = "SignPost", s = "Block", y = base + 3.7, w = 0.8, h = 7.4, d = 0.8, c = "#4e342e", m = "Wood", solid = true }, u + au * k * 8.88, v + av * k * 8.88, turn)
		end
		put({ n = "ParkSign", s = "Block", y = base + 5.2, w = 17, h = 3.6, d = 0.6, c = if winter then "#2e5d32" else "#2e7d32", m = "Wood", text = p.name }, u, v, turn)
	end
	return out
end

-- ---- Solid ground by the highway -------------------------------------------------------------
-- Past the exits, from the highway's deck out to the roadside stop's sides (the slip roads, the
-- frontage roads, the forecourts and the snow between), the ground is plain parts, not Terrain:
-- Roblox draws Terrain seen from afar (or short of memory) at a coarse level of detail, and in this
-- narrow valley between the cliffs that rough surface rose over the deck, its lamps and the
-- roadside shops (Kegan 2026-12-18; Studio: the voxels were right, only the drawing was wrong). A
-- part is always drawn where it is. server/Landscape leaves these columns out (MetroEdge.solid);
-- client/Metro builds MetroEdge.ground() with the city's ground. Same heights (MetroEdge.sample)
-- and materials (MetroEdge.material) as the Terrain had.
MetroEdge.SOLID_FROM = Metro.EXIT_FROM - 30 -- along the highway (where its sides start to open)
MetroEdge.SOLID_U = MetroEdge.ROADSIDE_U + 2 -- each side of its middle (the cliffs' foot, CLIFF_OUT, is never nearer)
MetroEdge.SOLID_STEP = 2 -- the grid the pieces' edges lie on
MetroEdge.SOLID_FIT = 0.03 -- how far a piece's flat top may stray from the ground's height (neighbours then meet within ~0.05, too little to draw a line)

-- Is (x, z)'s ground one of those parts? inset: studs further in from their edges. (Server/Landscape
-- leaves out the Terrain columns whose middles are 3 inside, so the diagonal edge's 4-stud columns
-- overlap the parts a little rather than leave a gap.)
function MetroEdge.solid(x: number, z: number, inset: number?): boolean
	local u, v = Metro.toCity(x, z)
	local m = inset or 0
	return v >= MetroEdge.SOLID_FROM + m and v < V0 - m and math.abs(u) < MetroEdge.SOLID_U - m
end

-- The pieces: { n, s, x, y, z, w, h, d, ry, rx, rz, c, m, solid, road? } in world space (each a
-- block turned with the highway (ry), then tilted to the ground's slope across it (rz) and along it
-- (rx), its top on the ground). meadow: the grass's colour (spring to fall).
local SOLID_COLOURS = { Snow = "#f4f7fa", Pavement = "#d6d2c8", Asphalt = RoadLook.TERRAIN_HEX }
function MetroEdge.ground(season: string?, meadow: string?, pause: (() -> ())?): { { [string]: any } }
	local out = {}
	local HALF = Metro.HIGHWAY_HALF
	local A0, A1 = HALF, MetroEdge.SOLID_U
	local VA, VB = MetroEdge.SOLID_FROM, V0
	local na = math.ceil((A1 - A0) / MetroEdge.SOLID_STEP)
	local nv = math.ceil((VB - VA) / MetroEdge.SOLID_STEP)
	local sa, sv = (A1 - A0) / na, (VB - VA) / nv
	local THICK = 4
	for _, side in { -1, 1 } do
		-- The ground's height at every grid corner, and what it's made of in every cell.
		local H: { { number } } = {}
		for i = 0, na do
			if pause then
				pause()
			end
			local row = {}
			for j = 0, nv do
				-- (A hair off the deck's edge, so rounding never puts the first corner under it.)
				row[j] = MetroEdge.sample(Metro.toWorld(side * math.max(A0 + i * sa, A0 + 0.01), VA + j * sv)).h
			end
			H[i] = row
		end
		local M: { { string } } = {}
		for i = 0, na - 1 do
			if pause then
				pause()
			end
			local row = {}
			for j = 0, nv - 1 do
				local x, z = Metro.toWorld(side * (A0 + (i + 0.5) * sa), VA + (j + 0.5) * sv)
				local m = MetroEdge.material(x, z, MetroEdge.sample(x, z), 0, season)
				row[j] = if m == "Asphalt" or m == "Pavement" then m else "Snow"
			end
			M[i] = row
		end
		local winter = season == "winter"
		-- Cut the side into rectangles of one material each whose tops fit the ground, cutting at a
		-- change of material first, else across the middle of the longer side.
		local function leaf(i0: number, i1: number, j0: number, j1: number)
			local m = M[i0][j0]
			-- The plane through the middle: its height and slopes (per grid step).
			local im, jm = (i0 + i1) / 2, (j0 + j1) / 2
			local function at(i: number, j: number): number
				local fi, fj = math.floor(i), math.floor(j)
				local ti, tj = i - fi, j - fj
				local ci, cj = math.min(fi + 1, na), math.min(fj + 1, nv)
				return lerp(lerp(H[fi][fj], H[ci][fj], ti), lerp(H[fi][cj], H[ci][cj], ti), tj)
			end
			local top = (H[i0][j0] + H[i1][j0] + H[i0][j1] + H[i1][j1]) / 4
			local di = ((H[i1][j0] + H[i1][j1]) - (H[i0][j0] + H[i0][j1])) / 2 / (i1 - i0)
			local dj = ((H[i0][j1] + H[i1][j1]) - (H[i0][j0] + H[i1][j0])) / 2 / (j1 - j0)
			return m, top, di, dj, at, im, jm
		end
		local function cut(i0: number, i1: number, j0: number, j1: number)
			-- (Long thin pieces at most 64 studs.)
			if (i1 - i0) * sa > 64 then
				local mid = (i0 + i1) // 2
				cut(i0, mid, j0, j1)
				cut(mid, i1, j0, j1)
				return
			end
			if (j1 - j0) * sv > 64 then
				local mid = (j0 + j1) // 2
				cut(i0, i1, j0, mid)
				cut(i0, i1, mid, j1)
				return
			end
			-- A change of material across a whole column or row line: cut there.
			local m0 = M[i0][j0]
			for i = i0, i1 - 1 do
				for j = j0, j1 - 1 do
					if M[i][j] ~= m0 then
						-- Cut along the line just before the first differing cell, the way that
						-- splits it off (across i if this column differs from the first one).
						if i > i0 then
							cut(i0, i, j0, j1)
							cut(i, i1, j0, j1)
						else
							cut(i0, i1, j0, j)
							cut(i0, i1, j, j1)
						end
						return
					end
				end
			end
			local m, top, di, dj, at, im, jm = leaf(i0, i1, j0, j1)
			local worst = 0
			for _, q in { { i0, j0 }, { i1, j0 }, { i0, j1 }, { i1, j1 }, { im, j0 }, { im, j1 }, { i0, jm }, { i1, jm }, { im, jm } } do
				local plane = top + (q[1] - im) * di + (q[2] - jm) * dj
				worst = math.max(worst, math.abs(at(q[1], q[2]) - plane))
			end
			if worst > MetroEdge.SOLID_FIT and (i1 - i0 > 1 or j1 - j0 > 1) then
				if (i1 - i0) * sa >= (j1 - j0) * sv and i1 - i0 > 1 then
					local mid = (i0 + i1) // 2
					cut(i0, mid, j0, j1)
					cut(mid, i1, j0, j1)
				else
					local mid = (j0 + j1) // 2
					cut(i0, i1, j0, mid)
					cut(i0, i1, mid, j1)
				end
				return
			end
			-- The piece: w across (u), d along (v), its top's middle on the plane.
			local w, d = (i1 - i0) * sa, (j1 - j0) * sv
			local su, svv = side * di / sa, dj / sv -- slopes per stud along +u and +v
			local rz, rx = math.atan(su), -math.atan(svv)
			local u, v = side * (A0 + im * sa), VA + jm * sv
			-- (Down from the top's middle by half its thickness along its own up.)
			local ux, uy, uz = -math.sin(rz), math.cos(rz) * math.cos(rx), math.cos(rz) * math.sin(rx)
			local cu, cy, cv = u - ux * THICK / 2, top - uy * THICK / 2, v - uz * THICK / 2
			local x, z = Metro.toWorld(cu, cv)
			local colour = if m == "Snow" and not winter then (meadow or "#a9b793") else SOLID_COLOURS[m]
			local material = if m == "Snow" then (if winter then "Snow" else "Grass") else m
			table.insert(out, {
				n = "HighwayGround",
				s = "Block",
				x = x,
				y = cy,
				z = z,
				-- (A hair longer and wider than its cell, so neighbouring tilted tops meet.)
				w = w / math.cos(rz) + 0.05,
				h = THICK,
				d = d / math.cos(rx) + 0.05,
				ry = Metro.YAW,
				rx = rx,
				rz = rz,
				c = colour,
				m = material,
				solid = true,
				road = m == "Asphalt" or nil,
			})
		end
		cut(0, na, 0, nv)
	end
	-- Under the deck (no Terrain there either): a floor well down, out of sight, so nothing falls
	-- for ever.
	local n = math.ceil((VB - VA) / 60)
	for k = 0, n - 1 do
		local v = VA + (k + 0.5) * (VB - VA) / n
		local x, z = Metro.toWorld(0, v)
		local hy = Metro.highwayY(math.clamp(v, Metro.HIGHWAY_FROM, Metro.V0))
		table.insert(out, { n = "HighwayFloor", s = "Block", x = x, y = hy - MetroEdge.UNDER_DECK - THICK / 2, z = z, w = HALF * 2 + 1, h = THICK, d = (VB - VA) / n + 0.5, ry = Metro.YAW, c = "#6e6b68", m = "Slate", solid = true })
	end
	return out
end

-- Everything client/Metro draws: the city's fixed pieces, the suburbs' and the ground above.
-- Worked out once at publish (shared/Baked) for that build's season; half a second of every
-- player's join otherwise. `pause` is for when it wasn't.
function MetroEdge.all(season: string?, meadow: string?, pause: (() -> ())?): { { [string]: any } }
	return Baked.get(`metro:{season}:{meadow}`, function(): { { [string]: any } }
		local pieces: { { [string]: any } } = Metro.fixed(season) :: any
		for _, list in { MetroEdge.fixed(season), MetroEdge.ground(season, meadow, pause), shared("SuburbStreets").fixed(MetroEdge, season, meadow) } do
			for _, p in list do
				table.insert(pieces, p)
			end
		end
		return pieces
	end)
end

return MetroEdge
