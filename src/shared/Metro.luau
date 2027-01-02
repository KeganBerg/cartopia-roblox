--!strict
-- Velora City: the big skyline past the world's -x/-z corner, made into a city you can drive.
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
local Storefront = shared("Storefront")
local Facades = shared("Facades")
local WallArt = shared("WallArt")
local TowerLooks = shared("TowerLooks")
local Crowns = shared("Crowns")
local StreetKit = shared("StreetKit")
local StreetLight = shared("StreetLight")
local CaseBoard = shared("CaseBoard")
local PropDetail = shared("PropDetail")
local DistrictKit = shared("DistrictKit")
local Museum = shared("Museum")
local Vendors = shared("Vendors")
local Roadworks = shared("Roadworks")
local Seasonal = shared("Seasonal")
local StreetClutter = shared("StreetClutter")
local Garage = shared("Garage")
local RoadLook = shared("RoadLook")
local Raceway = shared("Raceway")
local Harbour = shared("Harbour")

local Metro = {}

type Piece = { [string]: any }
-- wide: a landmark block whose small trimmings (its "fine" pieces) show from across it, not only
-- right by its middle (the harbour: client/Farmland WIDE_FINE).
-- (With Metro.spots(season, true), pieces is nil and make() builds them when asked: see there.)
export type Spot = { x: number, y: number, z: number, yaw: number, pieces: { Piece }?, make: (() -> { Piece })?, tall: number, far: boolean?, rows: boolean?, lot: number?, wide: boolean? }

Metro.NAME = "VELORA CITY"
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

-- ---- The street race's stretch ------------------------------------------------------------------
-- Park Street (V_LINES[7]) between the city's two tallest towers is the time trial's half-mile
-- street race (shared/TrialRoutes, Kegan 2026-12-15). From crossing U_LINES[i0] to U_LINES[i1 + 1]
-- it is a wide boulevard: the blocks either side stand EXTRA studs further back
-- (their lots, sidewalks, lamps and walkers with them), it has no parked cars, bus stops or through
-- traffic (cars still cross it at the lights), and lane lines either side of the double yellow.
-- The race runs FROM to TO along it (2,000 studs: half a mile, the game's 4,000 studs to the mile),
-- its start arch at FROM and finish arch at TO.
Metro.RACE = (function()
	local j, i0, i1, extra = 7, 7, 12, 12
	return {
		j = j, -- its street line, V_LINES[j]
		v = Metro.V_LINES[j],
		i0 = i0, -- the blocks (by i) along it that stand back
		i1 = i1,
		u0 = Metro.U_LINES[i0], -- the wide stretch's ends (crossings)
		u1 = Metro.U_LINES[i1 + 1],
		extra = extra,
		half = KERB + extra, -- its middle to its kerb
		from = -1000,
		to = 1000,
	}
end)()
local RACE = Metro.RACE

-- How much further back than usual block (i, j)'s side stands from its street: side 1 (-v),
-- 2 (+v), 3 (-u), 4 (+u).
function Metro.inset(i: number, j: number, side: number): number
	if i >= RACE.i0 and i <= RACE.i1 and ((j == RACE.j - 1 and side == 2) or (j == RACE.j and side == 1)) then
		return RACE.extra
	end
	return 0
end

-- A street's middle to its kerb: along u on the line v = line (alongU) or along v on u = line, at
-- s along it. (The race's boulevard at its end crossings counts as wide.)
function Metro.streetHalf(alongU: boolean, line: number, s: number): number
	if alongU and math.abs(line - RACE.v) < 1 and s >= RACE.u0 - 0.5 and s <= RACE.u1 + 0.5 then
		return RACE.half
	end
	return KERB
end

-- ---- The highway --------------------------------------------------------------------------------

-- From just past Highvale's outer crossing (on the world's diagonal, u = 0) to the city's first street.
local HV_FROM = (function()
	local outer = Landscape.CITY_LINES[#Landscape.CITY_LINES]
	local _, v = Metro.toCity(outer, outer)
	return v + KERB + 6
end)()
Metro.HIGHWAY_FROM, Metro.HIGHWAY_TO = HV_FROM, Metro.V0

-- The suburbs round the city (shared/MetroEdge) are driven to: the highway's sides are open from
-- here to the city (its slip roads and the roadside stop), and the city's walls have gates where
-- these streets run out of it to the suburb street: { u, v, nu, nv } at the city ground's edge,
-- (nu, nv) pointing out of the city.
-- (The deck is laid in pieces of ~30 studs, HIGHWAY_SEG; its sides open from the first piece's
-- start past 8,985.)
Metro.HIGHWAY_SEG = (function()
	local from, to = HV_FROM, Metro.V0 - Metro.EDGE - 0.3
	return (to - from) / math.ceil((to - from) / 30)
end)()
Metro.EXIT_FROM = HV_FROM + math.ceil((8985 - HV_FROM) / Metro.HIGHWAY_SEG) * Metro.HIGHWAY_SEG
Metro.GATE_HALF = 16 -- each gate's opening each side of its street's middle line
Metro.GATES = (function()
	-- Every street that reaches the city's edge runs on out to the suburbs (Kegan, 2026-12-15: an
	-- invisible wall stopped him driving out of the city toward them; most streets used to end in
	-- the city's wall). Not the corner streets (they run along the edge, the corner parks are past
	-- their ends) nor, in front, the highway's own street.
	local u0, u1 = Metro.U0 - Metro.EDGE, Metro.U1 + Metro.EDGE
	local v0, v1 = Metro.V0 - Metro.EDGE, Metro.V1 + Metro.EDGE
	local out = {}
	for _, u in Metro.U_LINES do
		if u > Metro.U0 + 1 and u < Metro.U1 - 1 then
			if math.abs(u) > 1 then
				table.insert(out, { u, v0, 0, -1 })
			end
			table.insert(out, { u, v1, 0, 1 })
		end
	end
	for _, v in Metro.V_LINES do
		if v > Metro.V0 + 1 and v < Metro.V1 - 1 then
			table.insert(out, { u0, v, -1, 0 })
			table.insert(out, { u1, v, 1, 0 })
		end
	end
	return out
end)()

-- The highway's road top at v (along its middle): level with the city's streets where it meets them,
-- at the edge of the city's ground (a tenth of a stud short, it drew a dark line across the road).
function Metro.highwayY(v: number): number
	local t = (v - HV_FROM) / (Metro.V0 - Metro.EDGE - HV_FROM)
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

-- The tallest a building may stand at (u, v): mid-rise (~75) along the city's outer streets, rising
-- over EDGE_EASE studs (to 470) and no cap past that, so downtown's towers ease down into the suburbs (shared/
-- MetroEdge: two- and three-storey houses past the edge) instead of stopping dead at a wall of them.
local EDGE_EASE = 820
local function edgeCap(u: number, v: number): number
	local d = math.min(u - Metro.U0, Metro.U1 - u, v - Metro.V0, Metro.V1 - v)
	if d >= EDGE_EASE + 40 then
		return math.huge
	end
	return 70 + 400 * smooth((d - 40) / EDGE_EASE)
end
Metro.edgeCap = edgeCap

-- ---- The raceway's arena ------------------------------------------------------------------------
-- The Cartopia Raceway (shared/Raceway) stands on blocks I0..I1 by J0..J1: they have no buildings,
-- and the streets between them are closed (the arena's floor and track cover them; no traffic,
-- people, paint or lights there). The streets round it stay.

local RC = Raceway.CITY
-- Whether block (i, j) (between U_LINES[i], [i + 1] and V_LINES[j], [j + 1]) is the arena's.
function Metro.inArenaBlock(i: number, j: number): boolean
	return i >= RC.I0 and i <= RC.I1 and j >= RC.J0 and j <= RC.J1
end

-- Whether the street from crossing (i, j) one step toward (di, dj) is closed (inside the arena:
-- arena blocks on both its sides).
function Metro.closedStep(i: number, j: number, di: number, dj: number): boolean
	if di ~= 0 then
		-- Along u on line V[j], between U[i] and U[i + di]: blocks (k, j - 1) and (k, j).
		local k = if di > 0 then i else i - 1
		return Metro.inArenaBlock(k, j - 1) and Metro.inArenaBlock(k, j)
	end
	local k = if dj > 0 then j else j - 1
	return Metro.inArenaBlock(i - 1, k) and Metro.inArenaBlock(i, k)
end

-- Whether a street (city space) is closed at s along it: along "x" (u) on the line v = line,
-- or along "z" (v) on the line u = line (as client/WorldLife's nets see the city).
function Metro.closed(along: string, line: number, s: number): boolean
	local U, V = Metro.U_LINES, Metro.V_LINES
	local u0, u1, v0, v1 = U[RC.I0], U[RC.I1 + 1], V[RC.J0], V[RC.J1 + 1]
	if along == "x" then
		-- (The race's boulevard is closed to traffic along it too: cars only cross it.)
		if math.abs(line - RACE.v) < 1 and s > RACE.u0 + 1 and s < RACE.u1 - 1 then
			return true
		end
		return line > v0 + 1 and line < v1 - 1 and s > u0 + 1 and s < u1 - 1
	end
	return line > u0 + 1 and line < u1 - 1 and s > v0 + 1 and s < v1 - 1
end

-- Whether world (x, z) is on the arena's ground, from street middle to street middle round it
-- (with `margin` more).
function Metro.inArena(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local u, v = Metro.toCity(x, z)
	local A = Raceway.ARENA
	return u > A.u0 - m and u < A.u1 + m and v > A.v0 - m and v < A.v1 + m
end

-- ---- Blocks and lots ----------------------------------------------------------------------------

-- Towers this tall get a lobby (lifts, desk, seats) in the middle unit of their first street side.
local LOBBY_FROM = 160
type Lot = { u: number, v: number, w: number, d: number, h: number, hex: string, seed: number, faces: { { number } }, lobby: boolean?, district: string?, garage: boolean?, nth: { number }?, row: { { any } }?, storeys: { number }?, sets: { number }? }
type Block = { i: number, j: number, u: number, v: number, park: boolean, square: boolean, arena: boolean, lots: { Lot }, district: string, inset: { number } }

-- The city's parts of town, each with its own shopfronts and trades (shared/Storefront), paving,
-- lamps and banners (shared/StreetKit):
--   downtown  where the skyline stands tallest: glass and stone, granite slabs, steel LED poles
--   market    Market Street (street line V_LINES[MARKET]) and the blocks either side: grocers,
--             diners and cafes on warm cobbles, green lanterns, festoons of bulbs across it
--   old       the low streets (round the highway's way in too): brick, timber and stone fronts,
--             brick sidewalks, cast-iron lanterns with flower baskets
--   chinatown the west side (Metro.CHINATOWN): pagoda fronts, red lanterns, gates
--   financial the tallest towers (Metro.FINANCIAL): granite and bronze, tickers, the bull
--   seaport   the back corner (Metro.SEAPORT): clapboard fronts, fish and chowder, the harbour
--   mixed     the rest, between them: a bit of everything, as before
Metro.MARKET = 3
-- The streets' names, on the signs at every crossing with lights and on the bus shelters: the
-- avenues (U_LINES, running away from the world; the middle one carries the highway in) and the
-- streets (V_LINES, across them; Market Street is V_LINES[MARKET]).
Metro.AVENUES = { "PIER AVE", "BEACON AVE", "LINDEN AVE", "CEDAR AVE", "WILLOW AVE", "MAPLE AVE", "CHESTNUT AVE", "WALNUT AVE", "BIRCH AVE", "VELORA AVE", "OAK AVE", "ELM AVE", "ASH AVE", "SPRUCE AVE", "HAZEL AVE", "ROWAN AVE", "ASPEN AVE", "LAUREL AVE", "BAY AVE" }
Metro.STREETS = { "FRONT ST", "MILL ST", "MARKET ST", "BANK ST", "UNION ST", "CENTRAL ST", "PARK ST", "HILL ST", "RIDGE ST", "SUMMIT ST" }
Metro.MARKET_FROM, Metro.MARKET_TO = 4, 15 -- the blocks (by i) Market Street runs past
local DOWNTOWN_FROM, OLD_UNDER = 300, 120
-- Chinatown (Kegan, 2026-12-15): the west side's blocks i 1..4, rows j 4..7, by the city's edge.
-- Pagoda fronts (shared/Storefront), dim sum halls and herbal shops, red lanterns strung across its
-- streets, red-and-gold lamp posts and a gate over every street into it (Metro.gates).
Metro.CHINATOWN = { 1, 4, 4, 7 }
-- The Financial District (Kegan, 2026-12-15): the tallest towers' blocks downtown, i 8..12, rows
-- j 6..7. Black granite and bronze fronts (shared/Storefront), banks, brokerages and jewellers,
-- lit stock tickers over the shop fronts (client/Tickers), a bronze bull on the towers' plazas.
Metro.FINANCIAL = { 8, 12, 6, 7 }
-- The Seaport (Kegan, 2026-12-15): the city's back corner, blocks i 15..18, rows j 7..9. Painted
-- clapboard fronts in harbour colours, fishmongers and seafood shacks, boardwalk sidewalks, ship's
-- lanterns; its corner block is the harbour itself (shared/Harbour: Metro.LANDMARKS).
Metro.SEAPORT = { 15, 18, 7, 9 }
local function districtOf(i: number, j: number, high: number): string
	local F = Metro.FINANCIAL
	if i >= F[1] and i <= F[2] and j >= F[3] and j <= F[4] then
		return "financial"
	end
	local S = Metro.SEAPORT
	if i >= S[1] and i <= S[2] and j >= S[3] and j <= S[4] then
		return "seaport"
	end
	if high >= DOWNTOWN_FROM then
		return "downtown"
	end
	if i >= Metro.CHINATOWN[1] and i <= Metro.CHINATOWN[2] and j >= Metro.CHINATOWN[3] and j <= Metro.CHINATOWN[4] then
		return "chinatown"
	end
	if (j == Metro.MARKET - 1 or j == Metro.MARKET) and i >= Metro.MARKET_FROM and i <= Metro.MARKET_TO then
		return "market"
	end
	if high < OLD_UNDER then
		return "old"
	end
	return "mixed"
end

-- The civic blocks (shared/CityServices: City Hall, the fire and police stations, the hospital, the
-- post office and the bus depot), by "<u line>,<j>": the block from that u street line, j-th from
-- the city's front. No towers on them: their ground is left for those buildings.
Metro.CIVIC = { ["-380,1"] = true, ["-380,2"] = true, ["-380,3"] = true }
-- Driveways across a block's sidewalk kept clear (no lamp, tree, meter or parking bay in them): a
-- block's { side (1 -v, 2 +v, 3 -u, 4 +u), from, to (along the side, from the block's middle) }.
-- The fire station's two bays (shared/CityServices; tests/cityservices.luau checks they match).
Metro.DRIVES = { ["-380,3"] = { { 4, -110, -46 } } } :: { [string]: { { number } } }
local function inDrive(i: number, j: number, side: number, a: number, b: number): boolean
	local list = Metro.DRIVES[`{Metro.U_LINES[i]},{j}`]
	if not list then
		return false
	end
	for _, d in list do
		if d[1] == side and b > d[2] and a < d[3] then
			return true
		end
	end
	return false
end
Metro.inDrive = inDrive
-- Landmark blocks: a big building of their own, drawn by its own module (no towers, lots or
-- parks; the sidewalks and streets round them stay). "-380,5": Velora Arena (shared/Arena,
-- client/Arena), across Velora Ave from the Raceway.
-- "3040,9": the harbour (shared/Harbour), the Seaport's corner.
-- (The Skyframe, "1520,7": the half-built skyscraper by the Seaport, the secret climb; shared/
-- Skyframe builds it, so no lots or towers here.) "-1520,1": the Velora Museum (shared/Museum), in
-- the old town, the Midnight Museum secret. "380,6": the Diamond Exchange (shared/Exchange), across
-- Park Street from "380,7": the Velora Reserve (shared/Reserve), the
-- Financial District's landmark bank and the Hideout behind it, where heists start (shared/Heists).
-- "1900,1": the Velora Motor Museum (shared/MotorMuseum) on the old town's front street.
Metro.LANDMARKS = { ["-380,5"] = "arena", ["3040,9"] = "harbour", ["1520,7"] = "skyframe", ["-1520,1"] = "museum", ["380,7"] = "reserve", ["380,6"] = "exchange", ["1900,1"] = "motormuseum" } :: { [string]: string }
-- (Those that lay their own plaza over the whole lot.)
local OWN_PLAZA: { [string]: boolean } = { museum = true, reserve = true, exchange = true, motormuseum = true }
-- The harbour's block middle (u, v), and its basin in the city's frame (shared/Harbour.BASIN).
function Metro.harbourBlock(): (number, number)
	local U, V = Metro.U_LINES, Metro.V_LINES
	return (U[Harbour.I] + U[Harbour.I + 1]) / 2, (V[Harbour.J] + V[Harbour.J + 1]) / 2
end
function Metro.harbourBasin(): { [string]: number }
	local hu, hv = Metro.harbourBlock()
	local B = Harbour.BASIN
	return { u0 = hu + B.u0, u1 = hu + B.u1, v0 = hv + B.v0, v1 = hv + B.v1 }
end

local SINK = 0.6

-- ---- Row buildings: every shop its own building -------------------------------------------------
-- On the low streets (lots under ROW_UNDER studs, away from downtown's towers) a lot isn't one
-- block over its shops: each shop has its own building over it, as on a real high street (Kegan,
-- 2026-12-15: "every business is unique ... building height, apartments above"). Each is one to
-- five storeys of flats (STOREY a floor, shared/Facades' window grid) over the shop, in its own
-- colour with its own windows, never the same height as the shop next door; the corner buildings
-- where two shop rows meet have theirs. Behind them the lot's core (the back of the block) is as
-- tall as the lowest of them.
--
-- l.row: the lot's masses (masses()): the core (drawn far off, in client/Horizon's skyline) and
-- each building (near = true: client/Farmland draws those up close, so the skyline holds no more
-- parts than before). l.storeys[k]: how many storeys of flats over the k-th shop (Storefront.units).
local ROW_UNDER = 120
local STOREY = Facades.CELL
Metro.ROW_UNDER, Metro.STOREY = ROW_UNDER, STOREY
-- Wall colours by family; a shop's building never wears the same family as the one beside it, so a
-- row reads as separate buildings (brick, then plaster, then stone ...).
local ROW_FAMILIES: { [string]: { string } } = {
	brick = { "#8e4330", "#a8573c", "#7a3b2a", "#b06a4a", "#6e3426", "#9a4a32" },
	plaster = { "#e7c9c3", "#e9dcc0", "#cfe0d6", "#d9e3ec", "#f1e4ef", "#efe3c8", "#f2d0a4", "#c5d8c2" },
	stone = { "#e6dfd2", "#d9c7a5", "#cfc6b6", "#c2b8a3", "#d7c4a3" },
	dark = { "#3e4a52", "#2f3e46", "#4a3b35", "#38464f", "#5d4037" },
	grey = { "#d8d6d0", "#bfc2c4", "#9ea3a8", "#a7a39a" },
	-- (Chinatown's: lacquer reds, jade greens, warm ochres.)
	lacquer = { "#9e2a22", "#b5382b", "#8a2a1f", "#a63a2c" },
	jade = { "#4f7f6a", "#3f6f5c", "#5e8c74", "#46786a" },
	ochre = { "#d6a54a", "#c98f3a", "#e0b75e", "#cf9b52" },
}
local ROW_PAINT: { [string]: { string } } = {
	old = { "brick", "brick", "plaster", "stone", "dark" },
	market = { "plaster", "plaster", "brick", "stone" },
	chinatown = { "lacquer", "plaster", "jade", "ochre", "stone", "lacquer" },
	mixed = { "brick", "plaster", "stone", "grey", "dark" },
}
Metro.ROW_PAINT, Metro.ROW_FAMILIES = ROW_PAINT, ROW_FAMILIES

-- Which kind of flat a shop's building has over it to rent or buy (Metro.flats), if any: u its shop,
-- n its storeys.
local flatTier: (u: any, n: number, district: string?) -> string?

-- How far back from the sidewalk a shop's building may stand, over its shop's own roof terrace: no
-- two side by side stand the same, so a row isn't one flat wall (Kegan, 2027-01-01: "the buildings
-- don't all look flat from the road").
-- (No two of them 4 apart, the windows' skin's own depth: one's wall then stood level with the next
-- one's windows, and flickered.)
local SETBACKS = { 0, 5, 9.3, 13.8 }
Metro.SETBACKS = SETBACKS

-- The side walls of the taller shops' buildings, over the roof next door: as on old high streets, about
-- half have no windows but an old painted ad or a mural; on the tallest of the rest, a fire escape.
-- m.blind: its sides without windows ({ u, v } out of each). m.sides: what's on its sides:
-- { f, foot, top (over the lot), deep, mid (along the wall), art (shared/WallArt) or escape = true }.
local ADS = { "ad-coffee", "ad-tires", "ad-pianos", "ad-flour", "ad-cider", "ad-soap", "ad-hats", "mural-coast", "mural-greetings", "mural-shapes", "mural-koi" }
local OWN_ADS: { [string]: { string } } = {
	chinatown = { "ad-tea", "mural-koi", "ad-tea", "mural-shapes" },
	seaport = { "ad-rope", "mural-coast", "ad-rope", "ad-flour" },
}
local TALL_ADS = { "mural-bloom", "ad-oil", "mural-whale", "ad-ginger", "mural-night" }
local artAt = 0
local function sideWalls(l: Lot, list: { any })
	for _, m in list do
		if not m[7] or m.home then
			continue
		end
		local style = Facades.style(m[9], m[8])
		if style.bandM then
			continue -- (a glass front's sides are glass)
		end
		for k, f in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local across = f[2] ~= 0
			local eu, ev = m[5] + f[1] * (m[3] / 2 + 1), m[6] + f[2] * (m[4] / 2 + 1)
			local o: any = nil
			for _, q in list do
				if q ~= m and q[7] and math.abs(eu - q[5]) < q[3] / 2 and math.abs(ev - q[6]) < q[4] / 2 then
					o = q
				end
			end
			local rise = if o then m[2] - o[2] else 0
			if rise < 12 then
				continue
			end
			-- (Along the wall: only where the roof next door runs under it.)
			local mc, mh = if across then m[5] else m[6], (if across then m[3] else m[4]) / 2
			local oc, oh = if across then o[5] else o[6], (if across then o[3] else o[4]) / 2
			local a0, a1 = math.max(mc - mh, oc - oh), math.min(mc + mh, oc + oh)
			if a1 - a0 < 14 then
				continue
			end
			local s = m[9] * 5 + k
			-- (Which way the street is along the wall: the picture goes at that end.)
			local street = if across then math.sign(m[5]) else math.sign(m[6])
			m.sides = m.sides or {}
			if hash(s, 191) < 0.5 then
				m.blind = m.blind or {}
				table.insert(m.blind, f)
				-- (Round the whole list, so the same one never stands twice in a street.)
				local own = OWN_ADS[l.district or ""]
				local from = if rise >= 24 then TALL_ADS elseif own and hash(s, 192) < 0.6 then own else ADS
				artAt += 1
				table.insert(m.sides, { f = f, foot = o[2], top = m[2], mid = (a0 + a1) / 2, deep = a1 - a0, street = street, art = from[1 + artAt % #from] })
			elseif rise >= 24 and hash(s, 193) < 0.7 then
				table.insert(m.sides, { f = f, foot = o[2], top = m[2], mid = (a0 + a1) / 2, deep = a1 - a0, escape = true })
			end
		end
	end
end

-- What sideWalls gave a building, as pieces.
local function sideArt(out: { Piece }, m: any, winter: boolean)
	for _, sd in m.sides or {} do
		local f = sd.f
		local across = f[2] ~= 0
		local wall = if across then m[4] / 2 else m[3] / 2
		-- A block a along the wall (from its middle), q out from it.
		local function put(n: string, a: number, q: number, y: number, along: number, h: number, deep: number, c: string, mat: string, extra: Piece?)
			local p: Piece = {
				n = n, s = "Block", c = c, m = mat, lod = "fine",
				u = if across then sd.mid + a else m[5] + f[1] * (wall + q), v = if across then m[6] + f[2] * (wall + q) else sd.mid + a,
				y = y, w = if across then along else deep, h = h, d = if across then deep else along,
			}
			for key, x in extra or {} do
				p[key] = x
			end
			table.insert(out, p)
		end
		local foot, top = SINK + sd.foot, SINK + sd.top
		if sd.art then
			local shape = WallArt[sd.art].shape
			local w = math.min(sd.deep - 2.4, (top - foot - 1.8) * shape)
			local h = w / shape
			put("WallArt", sd.street * ((sd.deep - w) / 2 - 1.2), 0.08, math.max(foot + 0.9 + h / 2, top - 1 - h / 2 - (top - foot - h - 1.8) * 0.3), w, h, 0.1, m[8], "SmoothPlastic", { w = w, d = 0.1, ry = math.atan2(-f[1], -f[2]), t = 1, art = sd.art, lod = "near" })
			-- Three swan-neck lamps over it, lit after dark.
			local at = sd.street * ((sd.deep - w) / 2 - 1.2)
			local head = math.max(foot + 0.9 + h / 2, top - 1 - h / 2 - (top - foot - h - 1.8) * 0.3) + h / 2
			if head + 0.8 < top then
				for k = -1, 1 do
					local a = at + k * w * 0.32
					put("WallLampArm", a, 0.9, head + 0.62, 0.16, 0.16, 1.8, "#25282c", "Metal")
					put("WallLampShade", a, 1.9, head + 0.48, 1, 0.34, 0.8, "#2f3a36", "Metal")
					put("WallLampGlow", a, 1.9, head + 0.27, 0.8, 0.1, 0.6, "#fff1cf", "Glass", if k == 0 then { lamp = "#ffcf7a", light = { range = 16, brightness = 1.1, colour = "#ffcf8a" } } else { lamp = "#ffcf7a" })
				end
			end
			-- A downpipe from the roof, down the wall's back edge.
			local pipe = -sd.street * (sd.deep / 2 - 0.7)
			put("Downpipe", pipe, 0.35, (foot + top) / 2, 0.55, top - foot - 0.8, 0.6, "#4b5358", "Metal")
			put("PipeHopper", pipe, 0.5, top - 1.1, 1, 1.1, 0.95, "#4b5358", "Metal")
			for y = foot + 2.5, top - 3, 6 do
				put("PipeClip", pipe, 0.3, y, 0.85, 0.3, 0.68, "#343b3f", "Metal")
			end
		else
			-- A fire escape: a landing at each floor over the roof next door, railed, with a stair down
			-- to the one under it, out past the windows' skin.
			local P = Facades.PROUD
			local nV, cv = Facades.fit(sd.top - Metro.BASE)
			local iron = "#25282c"
			local last = foot + 0.6
			local wide = math.min(13, sd.deep - 4)
			local turn = 1
			for j = 1, nV - 1 do
				local y = SINK + Metro.BASE + j * cv
				if y < foot + 7 then
					continue
				end
				put("Landing", 0, P + 1.9, y, wide, 0.25, 3.6, iron, "DiamondPlate", { lod = "near" })
				put("EscapeRail", 0, P + 3.6, y + 3.1, wide, 0.2, 0.2, iron, "Metal", { lod = "near" })
				put("EscapeRail", 0, P + 3.6, y + 1.6, wide, 0.14, 0.14, iron, "Metal")
				for e = -1, 1, 2 do
					put("EscapePost", e * (wide / 2 - 0.12), P + 3.6, y + 1.65, 0.22, 3.1, 0.22, iron, "Metal", { lod = "near" })
					put("EscapeRail", e * (wide / 2 - 0.12), P + 1.9, y + 3.1, 0.18, 0.18, 3.4, iron, "Metal")
					put("EscapeBrace", e * (wide / 2 - 1), P + 1.0, y - 0.45, 0.2, 0.65, 2, iron, "Metal")
				end
				-- The stair: two strings and its treads.
				local drop, run = y - last, wide - 4.2
				local long = math.sqrt(drop * drop + run * run)
				local tilt = math.atan2(drop, run) * turn
				for _, q in { 1.5, 3.1 } do
					put("EscapeStair", 0, P + q, (y + last) / 2, long, 0.35, 0.16, iron, "Metal", if across then { rz = tilt, lod = "near" } else { rx = -tilt, lod = "near" })
				end
				-- (Its handrail on the outer side, a foot where it lands, and the landing's toe boards.)
				put("EscapeRail", 0, P + 3.1, (y + last) / 2 + 2.9, long, 0.16, 0.16, iron, "Metal", if across then { rz = tilt } else { rx = -tilt })
				for _, t in { 0.06, 0.5, 0.94 } do
					put("EscapePost", (t - 0.5) * run * turn, P + 3.1, last + drop * t + 1.45, 0.16, 2.9, 0.16, iron, "Metal")
				end
				put("EscapeFoot", -0.5 * run * turn, P + 2.3, last + 0.06, 1.6, 0.14, 2.2, iron, "DiamondPlate")
				put("EscapeToe", 0, P + 3.66, y + 0.3, wide, 0.4, 0.1, iron, "Metal")
				for e = -1, 1, 2 do
					put("EscapeStay", e * (wide / 2 - 1), P + 1.7, y - 0.95, 0.18, 0.18, 3.4, iron, "Metal", if across then { rx = f[2] * 0.5 * -1 } else { rz = f[1] * 0.5 })
				end
				-- (From the top one, a ladder on over the roof's edge.)
				if j == nV - 1 then
					local up, a = top + 2.6 - y, turn * (wide / 2 - 1.6)
					for _, e in { -0.7, 0.7 } do
						put("EscapeLadder", a + e, P + 0.35, y + up / 2, 0.16, up, 0.2, iron, "Metal")
						put("EscapeLadder", a + e, P / 2 - 0.4, top + 2.6, 0.16, 0.16, P + 1.5, iron, "Metal")
					end
					for r = 1, math.floor(up / 1.2) do
						put("EscapeRung", a, P + 0.35, y + r * 1.2 - 0.3, 1.4, 0.12, 0.12, iron, "Metal")
					end
				end
				local steps = math.max(4, math.floor(drop / 1.5))
				for i = 1, steps - 1 do
					local t = i / steps
					put("EscapeTread", (t - 0.5) * run * turn, P + 2.3, last + drop * t, 0.95, 0.12, 1.5, iron, "DiamondPlate")
				end
				last = y
				turn = -turn
			end
		end
	end
end

local function rowBuildings(l: Lot)
	local D = Storefront.DEPTH
	local function onStreet(fu: number, fv: number): boolean
		for _, f in l.faces do
			if f[1] == fu and f[2] == fv then
				return true
			end
		end
		return false
	end
	local families = ROW_PAINT[l.district or "mixed"] or ROW_PAINT.mixed
	local lastFamily = ""
	local function paint(seed: number): string
		local fam = families[1 + math.floor(hash(seed, 82) * #families)]
		local k = 0
		while fam == lastFamily and k < 8 do
			k += 1
			fam = families[1 + math.floor(hash(seed + k * 31, 82) * #families)]
		end
		if fam == lastFamily then
			fam = if fam == "brick" then "plaster" else "brick"
		end
		lastFamily = fam
		local list = ROW_FAMILIES[fam]
		return list[1 + math.floor(hash(seed, 87) * #list)]
	end
	local target = math.clamp((l.h - Metro.BASE) / STOREY, 1, 5)
	local list: { { any } } = {}
	local storeys: { number } = {}
	local sets: { number } = {}
	local lastSet = 0
	local lowest = math.huge
	local prev, prevFace = -1, nil :: any
	local units = Storefront.units(l)
	for k, u in units do
		local f = u.face
		local fu, fv = f[1], f[2]
		local au, av = math.cos(u.theta), -math.sin(u.theta)
		local L = if fv ~= 0 then l.w else l.d
		local half = if fv ~= 0 then l.d / 2 else l.w / 2
		local c = u.front[1] * au + u.front[2] * av
		local lo, hi = c - u.w / 2, c + u.w / 2
		-- (The run's ends reach the lot's edge where there's no corner building.)
		local first = k == 1 or units[k - 1].face ~= f
		local last = k == #units or units[k + 1].face ~= f
		if first then
			local eu, ev = math.floor(-au + 0.5), math.floor(-av + 0.5)
			lo = if onStreet(eu, ev) then -L / 2 + D else -L / 2
		end
		if last then
			local eu, ev = math.floor(au + 0.5), math.floor(av + 0.5)
			hi = if onStreet(eu, ev) then L / 2 - D else L / 2
		end
		local n = math.clamp(math.floor(target * (0.55 + 0.9 * hash(u.seed, 81)) + 0.5), 1, 5)
		if prevFace == f and n == prev then
			n = if n < 5 then n + 1 else n - 1
		end
		prev, prevFace = n, f
		storeys[k] = n
		lowest = math.min(lowest, n)
		-- Set back or not, and its storeys a little lower or higher than next door's. (A flat to rent
		-- keeps to the plain grid at the front: its windows are the home's own.)
		local home = flatTier(u, n, l.district) ~= nil
		local set, lift = 0, 0
		if not home then
			local s0 = math.floor(hash(u.seed, 181) * #SETBACKS)
			for step = 0, #SETBACKS - 1 do
				set = SETBACKS[1 + (s0 + step) % #SETBACKS]
				-- (The run's ends stand back from the corner buildings, which are always at the front.)
				if math.abs(set - lastSet) > 1 and not ((first or last) and set == 0) then
					break
				end
			end
			lift = ({ -2.4, 0.9, 1.8, 3.6 })[1 + math.floor(hash(u.seed, 182) * 4)]
		end
		sets[k], lastSet = set, set
		local mc = (lo + hi) / 2
		-- (Its back a hair deeper than next door's: level, what shows of the taller one's side wall
		-- flickered with the lower one's back.)
		local deep = D - set + (if home or first or last then 0 else 0.07 * (1 + k % 2))
		local du, dv = fu * (half - set - deep / 2) + au * mc, fv * (half - set - deep / 2) + av * mc
		local w, d = if fv ~= 0 then hi - lo else deep, if fv ~= 0 then deep else hi - lo
		if first then
			lastFamily = ""
		end
		table.insert(list, { 0, Metro.BASE + STOREY * n + lift, w, d, du, dv, true, paint(u.seed), u.seed, set, home = home } :: { any })
	end
	-- The corner buildings: a storey or two over their neighbours, often.
	for ci, cc in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		if onStreet(cc[1], 0) and onStreet(0, cc[2]) then
			local cs = l.seed * 7 + ci
			local n = math.clamp(math.floor(target * (0.8 + 0.8 * hash(cs, 83)) + 0.5), 1, 6)
			lowest = math.min(lowest, n)
			lastFamily = ""
			-- (Its two inner sides a hair short of its neighbours' backs: level, they flickered.)
			local C = D - 0.07
			table.insert(list, { 0, Metro.BASE + STOREY * n, C, C, cc[1] * (l.w / 2 - C / 2), cc[2] * (l.d / 2 - C / 2), true, paint(cs), cs } :: { any })
		end
	end
	if lowest == math.huge then
		return
	end
	-- The core behind them, as tall as the lowest.
	local u0 = -l.w / 2 + (if onStreet(-1, 0) then D else 0)
	local u1 = l.w / 2 - (if onStreet(1, 0) then D else 0)
	local v0 = -l.d / 2 + (if onStreet(0, -1) then D else 0)
	local v1 = l.d / 2 - (if onStreet(0, 1) then D else 0)
	if u1 - u0 > 2 and v1 - v0 > 2 then
		table.insert(list, 1, { 0, Metro.BASE + STOREY * lowest, u1 - u0, v1 - v0, (u0 + u1) / 2, (v0 + v1) / 2 })
	end
	sideWalls(l, list)
	l.row, l.storeys, l.sets = list, storeys, sets
	l.h = Metro.BASE + STOREY * lowest
	for _, m in list do
		l.h = math.max(l.h, m[2])
	end
end

local BLOCKS: { Block }? = nil
local BY_IJ: { [number]: Block } = {}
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
			local high = skyline(cu, cv)
			-- The first block right of the highway's end: the city's square, with its sign.
			local square = U[i] == 0 and j == 1
			-- The Cartopia Raceway's arena (shared/Raceway) takes these blocks whole: no buildings.
			-- Nor on the civic blocks, kept for the city's service buildings (and never parks).
			local arena = Metro.inArenaBlock(i, j)
			local civic = Metro.CIVIC[`{U[i]},{j}`] == true or Metro.LANDMARKS[`{U[i]},{j}`] ~= nil
			local park = not arena and not civic and (square or (high < 70 and hash(seed, 1) < 0.16))
			local inset = { Metro.inset(i, j, 1), Metro.inset(i, j, 2), Metro.inset(i, j, 3), Metro.inset(i, j, 4) }
			local b: Block = { i = i, j = j, u = cu, v = cv, park = park, square = square, arena = arena, lots = {}, district = districtOf(i, j, high), inset = inset }
			table.insert(out, b)
			if park or arena or civic then
				continue
			end
			-- Near the city's edge the skyline steps down toward the suburbs (see edgeCap), so the
			-- block's layout follows the stepped-down height.
			high = math.min(high, edgeCap(cu, cv))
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
			local last: string? = nil
			for k, l in spans do
				local s = seed * 10 + k
				local lu, lv = cu + l[1], cv + l[2]
				local here = skyline(lu, lv)
				-- Heights spread wide round the skyline's, with now and then a tall one among low ones.
				local h = math.max(28 + 70 * hash(s, 9), here * (0.5 + 0.85 * hash(s, 6)))
				if here < 220 and hash(s, 12) < 0.12 then
					h = math.max(h, 140 + 180 * hash(s, 13))
				end
				-- Stepped down near the edge, each a little different so the roofline isn't one wall.
				local cap = edgeCap(lu, lv)
				if h > cap then
					h = math.max(28, cap * (0.78 + 0.22 * hash(s, 31)))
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
				-- (What it's built of goes by its colour: glass, brick, stone ... shared/Facades.PAINT.)
				last = Facades.paint(s, h, if b.district == "mixed" then nil else b.district, last)
				table.insert(b.lots, { u = lu, v = lv, w = l[3], d = l[4], h = h, hex = last :: string, seed = s, faces = faces, lobby = h > LOBBY_FROM, district = if b.district == "mixed" then nil else b.district })
			end
			-- Along the race's boulevard the lots stop EXTRA short of the street (Metro.RACE).
			for _, l in b.lots do
				local u0, u1 = math.max(l.u - l.w / 2, cu - lot + inset[3]), math.min(l.u + l.w / 2, cu + lot - inset[4])
				local v0, v1 = math.max(l.v - l.d / 2, cv - lot + inset[1]), math.min(l.v + l.d / 2, cv + lot - inset[2])
				l.u, l.w, l.v, l.d = (u0 + u1) / 2, u1 - u0, (v0 + v1) / 2, v1 - v0
			end
			-- Now and then, away from Old Town and Market Street, one lower lot is a multi-storey
			-- car park (shared/Garage) instead of a building.
			if #b.lots >= 2 and (b.district == "mixed" or b.district == "downtown" or b.district == "financial") and hash(seed, 77) < 0.3 then
				for _, l in b.lots do
					if Garage.fits(l.w, l.d) and l.h < 150 and #l.faces > 0 then
						l.garage, l.lobby, l.h = true, false, Garage.HEIGHT
						break
					end
				end
			end
		end
	end
	-- The tall ones are painted again all together, so none stands by another like it (Facades.skyline).
	local tall = {}
	for _, b in out do
		for _, l in b.lots do
			if not l.garage and l.h > 260 and (not l.district or l.district == "downtown" or l.district == "financial") then
				table.insert(tall, l)
			end
		end
	end
	table.sort(tall, function(a, b)
		return if a.h ~= b.h then a.h > b.h else a.seed < b.seed
	end)
	local places = {}
	for k, l in tall do
		places[k] = { l.u, l.v, l.h, l.seed }
	end
	for k, hex in Facades.skyline(places) do
		tall[k].hex = hex
	end
	-- On the low streets every shop gets its own building over it (rowBuildings).
	for _, b in out do
		for _, l in b.lots do
			if not l.garage and not l.lobby and l.h < ROW_UNDER and #l.faces > 0 and b.district ~= "downtown" and b.district ~= "financial" then
				rowBuildings(l)
			end
		end
	end
	-- Every shop its own name (shared/ShopNames): numbered among its kind, block by block.
	local shops = {}
	for _, b in out do
		for _, l in b.lots do
			if not l.garage then
				table.insert(shops, l)
			end
		end
	end
	Storefront.number(shops)
	BLOCKS = out
	for _, b in out do
		BY_IJ[b.i * 1000 + b.j] = b
	end
	return out
end
Metro.blocks = blocks

-- The block between street lines U[i]..U[i+1] and V[j]..V[j+1], if any.
local function blockAt(i: number, j: number): Block?
	blocks()
	return BY_IJ[i * 1000 + j]
end
Metro.blockAt = blockAt

-- The part of town round (u, v) in the city's frame: "downtown", "market", "old" or "mixed".
function Metro.district(u: number, v: number): string
	local U, V = Metro.U_LINES, Metro.V_LINES
	local i = math.clamp(math.floor((u - U[1]) / Metro.STEP) + 1, 1, #U - 1)
	local j = math.clamp(math.floor((v - V[1]) / Metro.STEP) + 1, 1, #V - 1)
	local b = blockAt(i, j)
	return if b then b.district else "mixed"
end

-- ---- Fronts that stand in and out ----------------------------------------------------------------
-- A tower's street side isn't one flat wall on the lot's edge (Kegan, 2027-01-01: "different roof
-- heights, outcrop widths, so the buildings don't all look flat from the road"): over its shops the
-- main wall stands SET studs back behind a terrace, and bays stand out of it to the edge again, each
-- of its own width and height: a corner tower where two streets meet, a wing, a pair of bays.

-- (The Skyline Run is built on these two towers, shared/SkyRun: 5431 stays just as it is; 5961's walls
-- stay, and its bays hang out of them well under the run, which reaches it 750 studs up.)
local STILL = { [5961] = 0.7, [5431] = 0 }

-- Whether mass m (of the lot's list) carries homes or a lift's rooms that go by its exact size: the
-- top mass of a tower over a lobby, deep enough for flats (shared/HomeBand). It stays as it is.
local function housed(l: Lot, m: { any }, list: { { any } }): boolean
	if not l.lobby then
		return false
	end
	local top = m
	for _, o in list do
		if o[3] >= 12 and o[1] + o[2] > top[1] + top[2] then
			top = o
		end
	end
	return top == m and math.min(m[3], m[4]) >= 100
end

-- Reworks the masses standing on the street floor (list) so: see above.
local function relief(l: Lot, list: { { any } })
	local fixed: number? = STILL[l.seed]
	if fixed == 0 then
		return
	end
	local bays = {}
	for k, m in list do
		local H = m[2]
		if m[1] > 0 or m[3] < 50 or m[4] < 50 or H < Metro.BASE + 6 then
			continue
		end
		local s = l.seed * 17 + k
		local still = fixed ~= nil or housed(l, m, list)
		-- (Where the wall can't stand back, for the homes in it or the tower straight up over it, the
		-- bays hang out instead: a little over the sidewalk, more over a plaza.)
		local hang = if #l.faces == 4 then 7 else 3.4
		local hung: { [any]: boolean } = {}
		local set = if math.min(m[3], m[4]) < 90 then 8 elseif hash(s, 201) < 0.5 then 10 else 13
		-- Its sides on the street, and how far what stands on it keeps in from each.
		local sides: { { number } } = {}
		for _, f in l.faces do
			local edge = if f[1] ~= 0 then m[5] * f[1] + m[3] / 2 else m[6] * f[2] + m[4] / 2
			local lotEdge = if f[1] ~= 0 then l.w / 2 else l.d / 2
			if math.abs(edge - lotEdge) >= 0.5 then
				continue
			end
			local free = not still
			-- (What stands on it flush with this side steps back with it, unless there are homes in it.)
			local over = {}
			for _, o in list do
				if o ~= m and o[1] >= H - 1 and math.abs(o[5] - m[5]) < m[3] / 2 and math.abs(o[6] - m[6]) < m[4] / 2 then
					local e = if f[1] ~= 0 then o[5] * f[1] + o[3] / 2 else o[6] * f[2] + o[4] / 2
					if e > edge - set - 1 then
						if housed(l, o, list) then
							free = false
						else
							table.insert(over, o)
						end
					end
				end
			end
			for _, o in over do
				if not free then
					break
				end
				local at, size = if f[1] ~= 0 then 5 else 6, if f[1] ~= 0 then 3 else 4
				o[size] -= set
				o[at] -= (f[1] + f[2]) * set / 2
			end
			hung[f] = not free
			table.insert(sides, f)
		end
		if #sides == 0 then
			continue
		end
		for _, f in sides do
			if hung[f] then
				continue
			elseif f[1] ~= 0 then
				m[3] -= set
				m[5] -= f[1] * set / 2
			else
				m[4] -= set
				m[6] -= f[2] * set / 2
			end
		end
		-- Nothing stands on it: a bay may rise over its roof.
		local open = not l.lobby
		for _, o in list do
			if o ~= m and o[1] + o[2] > H + 1 then
				open = false
			end
		end
		local floors = math.max(1, math.floor((H - Metro.BASE) / STOREY + 0.5))
		-- (Its own storey, a little over or under STOREY: bays in it keep their floors level with its.)
		local storey = (H - Metro.BASE) / floors
		-- (A podium under a tower: its bays climb a few storeys up in front of the tower.)
		local podium = not open and floors <= 2
		local over = math.huge
		-- (And the storey of the tower standing on it: a bay's floors go by that one from there up.)
		local storey2 = storey
		for _, o in list do
			if o ~= m and o[3] >= 12 and math.abs(o[1] - H) < 1 then
				storey2 = o[2] / math.max(1, math.floor(o[2] / STOREY + 0.5))
			end
		end
		for _, o in list do
			if o ~= m and o[3] >= 12 then
				over = math.min(over, math.floor((o[1] + o[2] - Metro.BASE) / STOREY) - 2)
			end
		end
		local last = -1
		local function rise(n: number): number
			-- (In whole storeys of its own, never the main roof's height nor the last bay's.)
			local r = hash(s, 210 + n)
			if podium then
				local p = math.clamp(2 + math.floor(r * 4), 1, math.max(1, over))
				if p == last or p == floors then
					p = if p > floors + 1 then p - 1 else p + 1
				end
				last = p
				return if p > floors then H + storey2 * (p - floors) else Metro.BASE + storey * p
			end
			local up = if open and r < 0.4 then floors + 1 + math.floor(r * 5) else math.max(2, math.floor(floors * (0.35 + 0.5 * r) + 0.5))
			if up == floors then
				up = if floors > 3 then floors - 1 else floors + 1
			end
			if up == last then
				up = if up > 3 then up - 1 else up + 1
				if up == floors then
					up += 1
				end
			end
			if not open then
				up = math.min(up, math.max(2, floors - 1))
			end
			if fixed then
				up = math.min(up, math.floor(floors * fixed) - n % 2)
			end
			last = up
			return Metro.BASE + storey * up
		end
		-- (One that climbs past the podium is two, one on the other, so each has the floors of the wall
		-- behind it. joined: the lower one, no roof's edge on it.)
		local function raise(b: { [any]: any })
			local top = b[1] + b[2]
			if podium and top > H + 1 then
				local up = table.clone(b)
				up[1], up[2] = H, top - H
				b[2] = H - b[1]
				b.joined = true
				table.insert(bays, b :: any)
				table.insert(bays, up :: any)
			else
				table.insert(bays, b :: any)
			end
		end
		-- A bay out of side f, from a0 to a1 along it, its front `back` studs short of the lot's edge.
		local function bay(f: { number }, a0: number, a1: number, back: number, h: number)
			local out1 = if hung[f] then hang else 0
			local deep = (if hung[f] then hang else set) - back + (if h > H then 30 else 16)
			local mid, w = (a0 + a1) / 2, a1 - a0
			-- (bay: the way it faces; buried: its back is inside the main wall all the way up.)
			local b: { [any]: any }
			if f[1] ~= 0 then
				b = { 0, h, deep, w, f[1] * (l.w / 2 + out1 - back - deep / 2), mid }
			else
				b = { 0, h, w, deep, mid, f[2] * (l.d / 2 + out1 - back - deep / 2) }
			end
			b.bay, b.buried = f, h <= H
			if hung[f] then
				-- (It hangs over the sidewalk: from the first floor up.)
				b[1], b[2] = Metro.BASE, h - Metro.BASE
			end
			raise(b)
		end
		-- The corner tower: where two of its streets meet.
		local corner: { number }? = nil
		for _, f in sides do
			for _, g in sides do
				if f[1] ~= 0 and g[2] ~= 0 and not corner and not hung[f] and not hung[g] and hash(s, 204) < 0.62 then
					corner = { f[1], g[2] }
				end
			end
		end
		if corner then
			local cu, cv = corner[1], corner[2]
			local w = STOREY * (2 + math.floor(hash(s, 205) * 2)) + set
			local d = STOREY * (2 + math.floor(hash(s, 206) * 2)) + set
			local c: { [any]: any } = { 0, rise(1), w, d, cu * (l.w / 2 - w / 2), cv * (l.d / 2 - d / 2) }
			c.corner = true
			raise(c)
		end
		-- And along each side: one bay, or on a long one two.
		for k2, f in sides do
			local across = f[2] ~= 0
			local L = if across then m[3] else m[4]
			local mid = if across then m[5] else m[6]
			local n, cu = Facades.fit(L)
			-- (Whole windows of the main wall, two clear of its ends and of the corner tower.)
			local from, to = 1, n - 1
			if corner then
				local end_ = if across then corner[1] else corner[2]
				if end_ > 0 then
					to = n - 6
				else
					from = 6
				end
			end
			local room = to - from
			if room < 3 then
				continue
			end
			local r1, r2 = hash(s, 220 + k2), hash(s, 230 + k2)
			local function put(i0: number, k0: number, n0: number)
				bay(f, mid - L / 2 + i0 * cu, mid - L / 2 + (i0 + k0) * cu, if not hung[f] and hash(s, 240 + k2 * 4 + n0) < 0.35 then 4.4 else 0, rise(1 + k2 * 2 + n0))
			end
			if hung[f] and room >= 7 then
				-- (A wall that can't stand back: shallow bays all along it, up to four.)
				local k0 = 2 + math.floor(r1 * 2)
				local count = math.clamp(math.floor((room + 2) / (k0 + 2)), 2, 4)
				local gap = (room - count * k0) / (count - 1)
				for c = 0, count - 1 do
					put(from + math.floor(c * (k0 + gap) + 0.5), k0, c)
				end
			elseif room >= 8 and k2 <= 2 then
				-- (A narrow one and a wide one.)
				local k0 = if room >= 11 then 2 + math.floor(r1 * 2) else 2
				local k1 = math.min(room - k0 - 2, 3 + math.floor(r2 * 3))
				if r1 > 0.5 then
					k0, k1 = k1, k0
				end
				local spare = math.max(0, room - k0 - k1 - 2)
				put(from + math.floor(r2 * spare * 0.5), k0, 0)
				put(to - k1 - math.floor(r1 * spare * 0.5), k1, 1)
			else
				-- (One on a tower's third and fourth streets: what's built up adds up.)
				local k0 = math.clamp((if room >= 9 then 3 else 2) + math.floor(r1 * 4), 2, room - 1)
				put(from + math.floor(r2 * (room - k0 + 0.99)), k0, 0)
			end
		end
	end
	for _, b in bays do
		table.insert(list, b)
	end
end

-- A lot's masses above the street: { y0 (over the street), height, width, depth, du, dv (its middle
-- off the lot's) } each. Every lot gets a style, so the skyline mixes shapes:
--   stack   setbacks one over another, centred or stepping back to one corner
--   twin    two towers of different heights on a low podium
--   ell     an L: a long block and a lower wing
--   slim    a tall slender tower on a podium, a crown on top
-- The street floor (BASE) under all of them is the lot's full footprint (its shops).
local function masses(l: Lot): { { any } }
	local out = {}
	if l.garage then
		return out -- (its decks are pieces: building())
	end
	if l.row then
		return table.clone(l.row)
	end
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
		-- (In whole storeys of the long one, so their floors meet level.)
		local storey = (H - Metro.BASE) / math.max(1, math.floor((H - Metro.BASE) / STOREY + 0.5))
		local low = math.max(30, H * (0.35 + 0.4 * hash(l.seed, 47)))
		low = Metro.BASE + storey * math.max(1, math.floor((low - Metro.BASE) / storey + 0.5))
		table.insert(out, { 0, low, w * 0.5, d * 0.5, side * w * 0.25, -back * d * 0.25 })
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
	relief(l, out)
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
-- How far a tower's cornice (client/Horizon) stands over its roof: what's on the roof stands on it.
Metro.CAP = 4.6

-- The towers' bodies, in Scenery.CITY's row shape: { x, y (middle), z, w, h, d, yaw, hex, seed }
-- (seed: its lot's, so all of a building's masses wear the same windows, shared/Facades).
-- hollow: leave the street floor (BASE) out, for the shared world, where client/Farmland builds
-- it: the shops you can walk into, or a solid block from further off.
function Metro.towers(hollow: boolean?): { { any } }
	local out = {}
	for _, b in blocks() do
		for _, l in b.lots do
			local list = masses(l)
			for _, m in list do
				if m[7] then
					continue -- (a shop's own building: client/Farmland's, up close)
				end
				local y0, h = m[1], m[2]
				if hollow and y0 < Metro.BASE then
					h -= Metro.BASE - y0
					y0 = Metro.BASE
				end
				local x, z = Metro.toWorld(l.u + m[5], l.v + m[6])
				-- (What client/Horizon dresses it by, shared/TowerLooks: how high its lot goes, whether
				-- anything stands on it, whether there are homes or a lift's rooms in it.)
				local look = nil
				if not l.row and not (m :: any).bay and not (m :: any).corner and l.h > TowerLooks.FROM and math.min(m[3], m[4]) >= 12 then
					look = { high = l.h, top = true, homes = housed(l, m, list) or STILL[l.seed] ~= nil }
					for _, o in list do
						if o[3] >= 12 and not (o :: any).bay and o[1] >= m[1] + m[2] - 1 and math.abs(o[5] - m[5]) < m[3] / 2 and math.abs(o[6] - m[6]) < m[4] / 2 then
							look.top = false
						end
					end
				end
				-- (A row lot's core: no cornice, its shops' buildings stand round it.)
				table.insert(out, { x, Metro.Y + y0 + h / 2, z, m[3], h, m[4], Metro.YAW, l.hex, l.seed, if l.row then true else nil, (m :: any).bay, (m :: any).buried, (m :: any).joined, look })
			end
		end
	end
	return out
end

-- ---- Detail -------------------------------------------------------------------------------------

local SHOPS = { "#c62828", "#2e7d32", "#1565c0", "#f9a825", "#6a1b9a", "#ef6c00", "#00838f", "#ad1457" }
local SHOP_NAMES = {
	"DELI", "RAMEN", "BOUTIQUE", "GALLERY", "BAGELS", "SUSHI", "JUICE", "VINYL", "SHOES", "OPTICS",
	"BISTRO", "GAMES", "FLORIST", "TEA HOUSE", "BURGERS", "BOOKS", "HOTEL", "BANK", "PHARMACY", "GYM",
}
-- Pieces stand on the frame Farmland gives a spot: its y SINK (0.6) under the street's top.

-- A lot's detail, in its own frame (u, v from its middle).
--   mid:  the street floor as one solid block under the tower (it's drawn from anywhere)
--   near: the street floor as shops: glass fronts with an open door each, walls between them, an
--         awning and the business's sign over each door; ledges, piers and roof plant up above
-- (Inside each shop is client/Interiors', built only right by it.)
-- One shop's own building over it (rowBuildings' mass m): its walls with windows from the shop's
-- roof up (client/Farmland dresses "win" pieces, client/Facades builds real windows up close), a
-- cornice along its street front, a coping round its roof and something on the roof (a chimney
-- stack, an air-con box or a water tank), all in its own colour.
local function rowBuilding(out: { Piece }, l: Lot, m: { any }, winter: boolean)
	local mh, mw, md, du, dv, hex, seed = m[2], m[3], m[4], m[5], m[6], m[8], m[9]
	local lo = Metro.BASE
	local tall = mh - lo
	-- (Drawn from further off too, its plain shape with the window picture: past client/Farmland's
	-- NEAR a low street would otherwise be only its row core, smaller and a different colour, a
	-- different street from a tower's roof. Metro.spots puts these in a spot of their own.)
	-- (Its back wall a hair out, into the row's core: on the row's own depth line it stood level with the end windows' skin of
	-- the building round the corner, and the two flickered.)
	local pu, pv, pw, pd = du, dv, mw, md
	if not m.home then
		if math.abs(du) + mw / 2 < l.w / 2 - 14 and math.abs(math.abs(dv) - md / 2 - (l.d / 2 - 30)) < 0.5 then
			pv, pd = dv - math.sign(dv) * 0.07, md + 0.14
		elseif math.abs(dv) + md / 2 < l.d / 2 - 14 and math.abs(math.abs(du) - mw / 2 - (l.w / 2 - 30)) < 0.5 then
			pu, pw = du - math.sign(du) * 0.07, mw + 0.14
		end
	end
	table.insert(out, { n = "Upper", s = "Block", u = pu, y = SINK + lo + tall / 2, v = pv, w = pw, h = tall, d = pd, c = hex, m = "SmoothPlastic", lod = "both", solid = true, win = true, shadow = true, seed = seed, blind = m.blind })
	sideArt(out, m, winter)
	-- Along each side that looks onto a street, a cornice on top of the wall, standing out past the
	-- real windows' skin (shared/Facades.PROUD: inside it, it vanished up close): stone or wood
	-- mouldings on brick and stone, a slim metal edge on the others.
	local style = Facades.style(seed, hex)
	local stone = style.crown == "cornice"
	local trim = if style.sill and stone then style.sill :: string else darker(hex, if stone then 0.78 else 0.55)
	local cm = if stone then "Limestone" else "Metal"
	local cap = if winter then "#eef2f5" else darker(hex, 0.7)
	local streets: { { number } } = {}
	for _, f in l.faces do
		local edge = if f[2] ~= 0 then dv + f[2] * md / 2 else du + f[1] * mw / 2
		local lotEdge = if f[2] ~= 0 then f[2] * l.d / 2 else f[1] * l.w / 2
		if math.abs(edge - lotEdge) < 0.5 + (m[10] or 0) then
			table.insert(streets, f)
		end
	end
	-- (How far along each other side it has to reach round a corner onto two streets.)
	local function band(n: string, over: number, y: number, h: number, c: string, lod: string)
		local reach = Facades.PROUD + over
		for k, f in streets do
			local across = f[2] ~= 0
			local half, turn = (if across then mw else md) / 2 - 0.05, 0
			for _, g in streets do
				-- (One of the two takes the corner.)
				if g ~= f and across and g[2] == 0 then
					turn = g[1]
				end
			end
			local x0 = -half - (if turn < 0 then reach - 0.05 else 0)
			local x1 = half + (if turn > 0 then reach - 0.05 else 0)
			local deep = reach + 0.8
			local out1 = (if across then md else mw) / 2 + reach - deep / 2
			local a, w = (x0 + x1) / 2, x1 - x0
			local yy = y + (k - 1) * 0.02
			if across then
				table.insert(out, { n = n, s = "Block", u = du + a, y = yy, v = dv + f[2] * out1, w = w, h = h, d = deep, c = c, m = cm, lod = lod } :: any)
			else
				table.insert(out, { n = n, s = "Block", u = du + f[1] * out1, y = yy, v = dv + a, w = deep, h = h, d = w, c = c, m = cm, lod = lod } :: any)
			end
		end
	end
	local y1 = SINK + mh
	if stone then
		band("RowCornice", 0.35, y1 + 0.52, 1.1, trim, "near")
		band("RowCorniceLip", 0.75, y1 + 1.34, 0.6, trim, "fine")
		-- Stone brackets in a row under it, out on the windows' skin.
		for _, f in streets do
			local across = f[2] ~= 0
			local long = if across then mw else md
			local n = math.max(3, math.floor(long / 4.4))
			local q = (if across then md else mw) / 2 + Facades.PROUD + 0.12
			for k = 0, n - 1 do
				local a = (k + 0.5) * long / n - long / 2
				table.insert(out, { n = "RowBracket", s = "Block", u = if across then du + a else du + f[1] * q, y = y1 - 0.58, v = if across then dv + f[2] * q else dv + a, w = if across then 0.8 else 0.62, h = 1.15, d = if across then 0.62 else 0.8, c = trim, m = cm, lod = "fine" })
			end
		end
	else
		band("RowCornice", 0.5, y1 + 0.67, 1.4, trim, "near")
	end
	table.insert(out, { n = "RowCoping", s = "Block", u = du, y = SINK + mh + 0.25, v = dv, w = mw, h = 0.5, d = md, c = cap, lod = "fine" })
	-- On its roof, by its seed.
	local r = hash(seed, 84)
	-- (Clear of the windows a taller neighbour wears down its side, shared/Facades.PROUD.)
	local ru, rv = du + (hash(seed, 85) - 0.5) * (mw - 14), dv + (hash(seed, 86) - 0.5) * (md - 14)
	if r < 0.4 then
		table.insert(out, { n = "Chimney", s = "Block", u = ru, y = SINK + mh + 0.5 + 2.2, v = rv, w = 2.4, h = 4.4, d = 2.4, c = darker(hex, 0.85), m = "Brick", lod = "fine" })
		table.insert(out, { n = "ChimneyCap", s = "Block", u = ru, y = SINK + mh + 0.5 + 4.6, v = rv, w = 2.9, h = 0.4, d = 2.9, c = "#5d5d5d", m = "Concrete", lod = "fine" })
		for _, e in { -0.65, 0.65 } do
			table.insert(out, { n = "ChimneyPot", s = "Cylinder", u = ru + e, y = SINK + mh + 0.5 + 5.4, v = rv, w = 1.3, h = 0.85, d = 0.85, rz = HALF_PI, c = "#a8583a", m = "Concrete", lod = "fine" })
		end
		table.insert(out, { n = "ChimneyBand", s = "Block", u = ru, y = SINK + mh + 0.5 + 3.7, v = rv, w = 2.65, h = 0.3, d = 2.65, c = darker(hex, 0.7), m = "Brick", lod = "fine" })
	elseif r < 0.75 then
		table.insert(out, { n = "AirCon", s = "Block", u = ru, y = SINK + mh + 0.5 + 1.2, v = rv, w = 3.6, h = 2.4, d = 2.8, c = "#b0b5b9", m = "Metal", lod = "fine" })
		table.insert(out, { n = "AirConFan", s = "Cylinder", u = ru, y = SINK + mh + 0.5 + 2.45, v = rv, w = 0.1, h = 2, d = 2, rz = HALF_PI, c = "#3a3f44", m = "Metal", lod = "fine" })
	else
		table.insert(out, { n = "WaterTank", s = "Cylinder", u = ru, y = SINK + mh + 0.5 + 1.6 + 2.6, v = rv, w = 5.2, h = 4.4, d = 4.4, rz = HALF_PI, c = "#8d6e63", m = "WoodPlanks", lod = "fine" })
		for k = 0, 2 do
			table.insert(out, { n = "TankHoop", s = "Cylinder", u = ru, y = SINK + mh + 0.5 + 2.4 + k * 1.7, v = rv, w = 0.2, h = 4.55, d = 4.55, rz = HALF_PI, c = "#2e3438", m = "Metal", lod = "fine" })
		end
		for k = 0, 1 do
			table.insert(out, { n = "TankCap", s = "Cylinder", u = ru, y = SINK + mh + 0.5 + 7.05 + k * 0.5, v = rv, w = 0.5, h = 5 - k * 2, d = 5 - k * 2, rz = HALF_PI, c = if winter then "#eef2f5" else "#4b5156", m = "Slate", lod = "fine" })
		end
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			table.insert(out, { n = "WaterTankLeg", s = "Block", u = ru + c[1] * 1.4, y = SINK + mh + 0.5 + 0.8, v = rv + c[2] * 1.4, w = 0.4, h = 1.6, d = 0.4, c = "#37474f", m = "Metal", lod = "fine" })
		end
	end
end

-- rows: where the shops' own buildings over a low street go (rowBuilding), if apart from the rest.
-- What stands on a building's roof (roofPlant: up to 12 x 9.4 studs, 8 high), in its lot's frame: { { u, v } }.
-- (Metro.lobbies hands them on: shared/Story keeps Steele clear of his tower's.)
local function roofPlants(l: Lot, roof: { any }): { { number } }
	local out = {}
	for k = 1, 2 + math.floor(hash(l.seed, 4) * 2) do
		local u, v = roof[5] + (hash(l.seed, 10 + k) - 0.5) * roof[3] * 0.6, roof[6] + (hash(l.seed, 20 + k) - 0.5) * roof[4] * 0.6
		-- (None through another, nor through the mast in the roof's middle.)
		local clear = l.h <= 360 or math.abs(u - roof[5]) > 8 or math.abs(v - roof[6]) > 7
		for _, p in out do
			clear = clear and (math.abs(p[1] - u) > 14 or math.abs(p[2] - v) > 10.5)
		end
		if clear then
			table.insert(out, { u, v })
		end
	end
	return out
end

-- One of them: the lift's machine house (the first: the building's own walls, a door, a flat cap and
-- a vent) or an air-cooling plant (a steel cabinet with louvred sides, two big fans on top, a pipe
-- into the roof). (u, v): its middle, y: the roof edge's top (its foot goes on down to the roof).
local function roofPlant(out: { Piece }, k: number, u: number, y: number, v: number, l: Lot, winter: boolean)
	local function add(n: string, s: string, du: number, dy: number, dv: number, w: number, h: number, d: number, c: string, m: string, lod: string, rz: number?)
		table.insert(out, { n = n, s = s, u = u + du, y = y + dy, v = v + dv, w = w, h = h, d = d, rz = rz, c = c, m = m, lod = lod } :: any)
	end
	local snow = "#eef2f5"
	if k == 1 then
		local style = Facades.style(l.seed, l.hex)
		add("Plant", "Block", 0, 3.6 - Metro.CAP / 2, 0, 11, 7.2 + Metro.CAP, 8.4, darker(l.hex, 0.86), style.wall, "near")
		add("PlantCap", "Block", 0, 7.5, 0, 12, 0.6, 9.4, if winter then snow else "#4b5156", "Concrete", "fine")
		add("PlantDoor", "Block", -2.6, 2.75, 4.27, 2.6, 5.1, 0.2, "#3c444b", "Metal", "fine")
		add("PlantVent", "Block", 2.4, 4.6, 4.27, 3.4, 2.2, 0.2, "#2c3237", "DiamondPlate", "fine")
		add("PlantPipe", "Cylinder", 3, 9, -1.6, 2.6, 1, 1, "#a9b1b6", "Metal", "fine", HALF_PI)
		return
	end
	add("Plant", "Block", 0, 3.3, 0, 11.4, 5.4, 7.2, "#aab1b6", "Metal", "near")
	add("PlantFoot", "Block", 0, 0.38 - Metro.CAP / 2, 0, 10.4, 0.7 + Metro.CAP, 6.2, "#3c444b", "Metal", "near")
	for _, s in { -1, 1 } do
		add("PlantLouvre", "Block", 0, 3.1, s * 3.65, 9.8, 3.6, 0.16, "#3b4349", "DiamondPlate", "fine")
		add("PlantFan", "Cylinder", s * 2.8, 6.2, 0, 0.5, 4.8, 4.8, "#6d767c", "Metal", "fine", HALF_PI)
		add("PlantBlades", "Cylinder", s * 2.8, 6.5, 0, 0.16, 4.1, 4.1, if winter then "#c9d2d8" else "#23282c", "DiamondPlate", "fine", HALF_PI)
	end
	add("PlantPipe", "Cylinder", 6.1, 1.4, 1.2, 4.9, 0.9, 0.9, "#c3cace", "Metal", "fine", HALF_PI)
end

-- What's on the wide flat roof behind a low street's shops (its core, mass m): a stair house, skylights
-- that glow after dark, air-cooling units with their ducts, a wooden water tank and vents, spread over
-- it in cells. It was one bare sheet seen from any tower or fire escape (detail pass, 2027-01-01).
local function coreRoof(out: { Piece }, l: Lot, m: { any }, winter: boolean)
	local y = SINK + m[1] + m[2] + 0.3
	local steel, dark, cap = "#aab1b6", "#3c444b", if winter then "#eef2f5" else "#5b6166"
	local nu, nv = math.max(1, math.floor((m[3] - 16) / 36)), math.max(1, math.floor((m[4] - 16) / 36))
	local home = 1 + math.floor(hash(l.seed, 231) * nu * nv)
	for a = 1, nu do
		for b = 1, nv do
			local s = l.seed * 7 + a * 13 + b * 31
			local cu = m[5] + (a - 0.5 - nu / 2) * (m[3] - 16) / nu + (hash(s, 232) - 0.5) * 8
			local cv = m[6] + (b - 0.5 - nv / 2) * (m[4] - 16) / nv + (hash(s, 233) - 0.5) * 8
			local function add(n: string, sh: string, du: number, dy: number, dv: number, w: number, h: number, d: number, c: string, mat: string, lod: string, extra: Piece?)
				local p: Piece = { n = n, s = sh, u = cu + du, y = y + dy, v = cv + dv, w = w, h = h, d = d, c = c, m = mat, lod = lod }
				for key, x in extra or {} do
					p[key] = x
				end
				table.insert(out, p)
			end
			local r = hash(s, 234)
			if (a - 1) * nv + b == home then
				add("RoofHouse", "Block", 0, 4, 0, 10, 8, 8, darker(l.hex, 0.9), "Brick", "near")
				add("RoofHouseCap", "Block", 0, 8.25, 0, 11, 0.5, 9, cap, "Concrete", "fine")
				add("RoofDoor", "Block", -2, 3.1, 4.05, 3, 5.8, 0.2, "#35513f", "Metal", "fine")
				add("RoofDoorKnob", "Ball", -0.9, 3, 4.2, 0.3, 0.3, 0.3, "#b0b5b9", "Metal", "fine")
				add("RoofStep", "Block", -2, 0.15, 4.9, 3.8, 0.3, 1.8, "#8b8f90", "Concrete", "fine")
				add("RoofLamp", "Block", -2, 6.8, 4.25, 0.9, 0.5, 0.5, "#fff1cf", "Glass", "fine", { lamp = "#ffcf7a" })
				for k = 0, 4 do
					add("Duckboard", "Block", -2, 0.12, 7.2 + k * 2.1, 2.6, 0.22, 1.9, "#8a6f55", "WoodPlanks", "fine")
				end
				add("RoofVent", "Block", 2.6, 5, 4.05, 2.6, 1.8, 0.2, dark, "DiamondPlate", "fine")
			elseif r < 0.3 then
				-- A skylight: two panes leaning together on a kerb, glazing bars between.
				add("SkylightKerb", "Block", 0, 0.5, 0, 15, 1, 8, "#8b9196", "Concrete", "near")
				for _, e in { -1, 1 } do
					add("SkylightGlass", "Block", 0, 2.2, e * 1.9, 14.4, 0.2, 4.5, "#a9c6d2", "Glass", "near", { rx = e * 0.56, lamp = "#d99a4a" })
					for k = -2, 2 do
						add("SkylightBar", "Block", k * 3.55, 2.3, e * 1.9, 0.25, 0.3, 4.6, "#e4e8ea", "Metal", "fine", { rx = e * 0.56 })
					end
				end
				add("SkylightRidge", "Block", 0, 3.45, 0, 14.8, 0.35, 0.6, "#e4e8ea", "Metal", "fine")
				for _, e in { -1, 1 } do
					add("SkylightEnd", "Block", e * 7.2, 1.6, 0, 0.25, 1.4, 5, "#e4e8ea", "Metal", "fine")
				end
			elseif r < 0.58 then
				-- An air-cooling unit on rails, two fans on top, its duct running off across the roof.
				for _, e in { -1, 1 } do
					add("UnitRail", "Block", 0, 0.3, e * 2.3, 10.5, 0.6, 0.6, dark, "Metal", "fine")
					add("UnitLouvre", "Block", 0, 2.8, e * 3.03, 8, 2.8, 0.14, dark, "DiamondPlate", "fine")
					add("UnitFan", "Cylinder", e * 2.4, 5.2, 0, 0.5, 3.9, 3.9, "#6d767c", "Metal", "fine", { rz = HALF_PI })
					add("UnitBlades", "Cylinder", e * 2.4, 5.48, 0, 0.14, 3.2, 3.2, if winter then "#c9d2d8" else "#23282c", "DiamondPlate", "fine", { rz = HALF_PI })
				end
				add("RoofUnit", "Block", 0, 2.8, 0, 9.6, 4.4, 6, steel, "Metal", "near")
				add("RoofDuct", "Block", 9.2, 1.6, -1, 9, 1.8, 2, "#c3cace", "Metal", "fine")
				add("RoofDuct", "Block", 13.7, 1.6, 2.5, 2, 1.8, 9, "#c3cace", "Metal", "fine")
				for k = 0, 2 do
					add("DuctJoint", "Block", 6.4 + k * 2.8, 1.6, -1, 0.25, 2.1, 2.3, "#8d979d", "Metal", "fine")
				end
				add("DuctFoot", "Block", 10, 0.35, -1, 0.5, 0.7, 2.4, dark, "Metal", "fine")
				add("DuctFoot", "Block", 13.7, 0.35, 4.5, 2.4, 0.7, 0.5, dark, "Metal", "fine")
			elseif r < 0.72 then
				-- A wooden water tank on a steel frame, iron hoops round it and a shingled cone's cap.
				for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
					add("TankLeg", "Block", q[1] * 2.6, 2.5, q[2] * 2.6, 0.5, 5, 0.5, "#37474f", "Metal", "fine")
				end
				add("TankBeam", "Block", 0, 4.9, 0, 6.4, 0.4, 6.4, "#37474f", "Metal", "fine")
				add("RoofTank", "Cylinder", 0, 8.8, 0, 7.4, 7.6, 7.6, "#8d6e63", "WoodPlanks", "near", { rz = HALF_PI })
				for k = 0, 2 do
					add("TankHoop", "Cylinder", 0, 6.6 + k * 2.2, 0, 0.25, 7.8, 7.8, "#2e3438", "Metal", "fine", { rz = HALF_PI })
				end
				add("TankCap", "Cylinder", 0, 12.8, 0, 0.8, 8.2, 8.2, cap, "Slate", "fine", { rz = HALF_PI })
				add("TankCap", "Cylinder", 0, 13.5, 0, 0.8, 5, 5, cap, "Slate", "fine", { rz = HALF_PI })
				add("TankPipe", "Cylinder", 0.6, 2.4, 0.4, 4.8, 0.7, 0.7, "#8d979d", "Metal", "fine", { rz = HALF_PI })
			elseif r < 0.88 then
				-- Vents: cowled pipes of three heights and a round extractor.
				for k = 0, 2 do
					local h = 2 + k * 0.9
					add("VentPipe", "Cylinder", k * 2.6 - 4, h / 2, k * 0.8, h, 0.9, 0.9, "#a9b1b6", "Metal", "fine", { rz = HALF_PI })
					add("VentCowl", "Cylinder", k * 2.6 - 4, h + 0.25, k * 0.8, 0.5, 1.5, 1.5, "#7d878d", "Metal", "fine", { rz = HALF_PI })
				end
				add("Extractor", "Block", 5, 0.6, 0, 3.4, 1.2, 3.4, "#8b9196", "Concrete", "fine")
				add("ExtractorDrum", "Cylinder", 5, 2, 0, 1.6, 2.8, 2.8, "#c3cace", "Metal", "fine", { rz = HALF_PI })
				add("ExtractorCap", "Cylinder", 5, 3, 0, 0.4, 3.5, 3.5, "#8d979d", "Metal", "fine", { rz = HALF_PI })
			end
		end
	end
end

-- What a front standing in and out needs: over the shops in front of a wall that stands back, a roof
-- terrace with a parapet (and, where there's room, planters); and where one front stands further out
-- than the one it meets, its own side wall back to it. (Real windows are built on neither: client/
-- Facades.) list: the lot's masses.
local function steps(out: { Piece }, l: Lot, list: { { any } }, winter: boolean)
	local lo = SINK + Metro.BASE
	for _, m in list do
		if m[1] > Metro.BASE or m[3] < 10 or m[4] < 10 or (l.row and not m[7]) then
			continue
		end
		local hex: string = m[8] or l.hex
		local style = Facades.style(m[9] or l.seed, hex)
		-- (A glass tower's side walls are glass too, no blank steel.)
		local glassy = style.bandM ~= nil
		for _, f in l.faces do
			local across = f[2] ~= 0
			local sgn = if across then f[2] else f[1]
			local lotEdge = (if across then l.d else l.w) / 2
			local front = (if across then m[6] else m[5]) * sgn + (if across then m[4] else m[3]) / 2
			local mid, half = if across then m[5] else m[6], (if across then m[3] else m[4]) / 2
			local gap = lotEdge - front
			if gap > Facades.STEP then
				continue
			end
			local function put(n: string, a: number, w: number, q0: number, q1: number, y0: number, y1: number, c: string, mat: string, lod: string, t: number?)
				local q = sgn * (q0 + q1) / 2
				table.insert(out, { n = n, s = "Block", u = if across then a else q, y = (y0 + y1) / 2, v = if across then q else a, w = if across then w else q1 - q0, h = y1 - y0, d = if across then q1 - q0 else w, c = c, m = mat, lod = lod, t = t } :: any)
			end
			-- What else stands at a spot a along this side, q out from the lot's middle.
			local function at(a: number, q: number): { any }?
				for _, o in list do
					if o ~= m and o[1] <= Metro.BASE and not (l.row and not o[7]) then
						local du, dv = (if across then a else sgn * q) - o[5], (if across then sgn * q else a) - o[6]
						if math.abs(du) < o[3] / 2 - 0.05 and math.abs(dv) < o[4] / 2 - 0.05 then
							return o
						end
					end
				end
				return nil
			end
			-- Its side walls, out past a front it meets.
			for _, e in { -1, 1 } do
				local end_ = mid + e * half
				if at(end_ + e * 0.5, front - 0.5) then
					continue
				end
				local o = at(end_ + e * 0.5, front - Facades.STEP - 0.5)
				local back = if o then (if across then o[6] else o[5]) * sgn + (if across then o[4] else o[3]) / 2 else 0
				-- (One deep enough has windows down its sides instead: shared/Facades.ends. On a low street
				-- the shops' buildings are each their own.)
				if o and (l.row or front - back < Facades.SHALLOW) then
					put("Return", end_ + e * 0.1, 0.5, back - 0.2, front + Facades.PROUD - 0.52, lo - 0.05, SINK + math.min(m[1] + m[2], o[1] + o[2]) - 0.07, if glassy then style.bandC or hex else hex, if glassy then "Glass" else style.wall, if l.row then "fine" else "near")
				end
			end
			if m.bay == f and m[1] == Metro.BASE then
				-- (A bay hung out over the sidewalk: a finished underside.)
				put("BaySoffit", mid, half * 2 + Facades.PROUD * 2 + 0.1, lotEdge + 0.05, front + Facades.PROUD + 0.1, lo - 0.35, lo + 0.03, style.sill or "#4a5158", if style.sill then "Limestone" else "Metal", "near")
			end
			if gap < 1 then
				continue
			end
			-- The terrace: where nothing stands in front of it.
			local cuts: { { number } } = {}
			for _, o in list do
				if o ~= m and o[1] <= Metro.BASE and o[7] == m[7] then
					local of = (if across then o[6] else o[5]) * sgn + (if across then o[4] else o[3]) / 2
					local oa, oh = if across then o[5] else o[6], (if across then o[3] else o[4]) / 2
					if of > front + 1 and oa + oh > mid - half + 0.5 and oa - oh < mid + half - 0.5 then
						table.insert(cuts, { oa - oh, oa + oh })
					end
				end
			end
			table.sort(cuts, function(a, b)
				return a[1] < b[1]
			end)
			local runs: { { number } } = {}
			local x = mid - half
			for _, c in cuts do
				if c[1] > x + 1 then
					table.insert(runs, { x, c[1] })
				end
				x = math.max(x, c[2])
			end
			if mid + half > x + 1 then
				table.insert(runs, { x, mid + half })
			end
			local deckC = if winter then "#e8eef2" else "#7b7d7c"
			for _, r in runs do
				local a, w = (r[1] + r[2]) / 2, r[2] - r[1]
				put("Terrace", a, w - 0.04, front - 0.3, lotEdge - 0.06, lo - 0.1, lo + 0.4, deckC, if winter then "Snow" else "Concrete", "near")
				if gap < 5 then
					continue
				end
				local stone = style.crown == "cornice"
				if stone then
					put("TerraceWall", a, w - 0.1, lotEdge - 0.9, lotEdge - 0.14, lo + 0.1, lo + 2.3, hex, style.wall, "fine")
					put("TerraceCap", a, w - 0.06, lotEdge - 1.05, lotEdge + 0.05, lo + 2.3, lo + 2.6, if winter then "#eef2f5" else style.sill or "#d9d2c3", "Limestone", "fine")
				else
					put("TerraceGlass", a, w - 0.1, lotEdge - 0.55, lotEdge - 0.4, lo + 0.1, lo + 2.5, "#9fb9c4", "Glass", "fine", 0.5)
					put("TerraceRail", a, w - 0.06, lotEdge - 0.65, lotEdge - 0.3, lo + 2.5, lo + 2.7, "#3b444b", "Metal", "fine")
				end
				-- Planters along it, a couple of studs in from the ends.
				local count = math.min(3, math.floor((w - 4) / 11))
				for k = 1, count do
					local pa = r[1] + 2 + (w - 4) * (k - 0.5) / count
					put("TerracePlanter", pa, 7, lotEdge - 2.35, lotEdge - 1.15, lo + 0.3, lo + 1.7, if stone then "#8a5a44" else "#4c555b", if stone then "Brick" else "Metal", "fine")
					put("TerraceHedge", pa, 6.6, lotEdge - 2.25, lotEdge - 1.25, lo + 1.7, lo + 3.1, if winter then "#dfe8e4" else "#4e7a3c", if winter then "Snow" else "Grass", "fine")
				end
			end
		end
	end
end

local function building(l: Lot, winter: boolean, rows: { Piece }?): { Piece }
	if l.garage then
		return Garage.pieces(l.w, l.d, SINK + 0.4, l.faces[1], l.seed, winter)
	end
	local out: { Piece } = {}
	-- The street floor: walk-in shops (shared/Storefront).
	Storefront.floor(out, l, SINK + 0.4, darker(l.hex, 0.86), darker(l.hex, 0.7))
	-- Up above: its plant and a mast on the roof. (Its walls are client/Facades', its roof's edge
	-- client/Horizon's.)
	local list = masses(l)
	steps(if l.row then rows or out else out, l, list, winter)
	if not l.row and not l.lobby then
		-- (The open corner of an L: its shops' roofs, one deck over them all.)
		local open = false
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local covered = false
			for _, m in list do
				covered = covered or (m[1] < 1 and math.abs(q[1] * l.w / 4 - m[5]) < m[3] / 2 and math.abs(q[2] * l.d / 4 - m[6]) < m[4] / 2)
			end
			open = open or not covered
		end
		if open then
			local lo = SINK + Metro.BASE
			table.insert(out, { n = "YardDeck", s = "Block", u = 0, y = lo + 0.05, v = 0, w = l.w - 0.3, h = 0.4, d = l.d - 0.3, c = if winter then "#e8eef2" else "#7b7d7c", m = if winter then "Snow" else "Concrete", lod = "both" })
		end
	end
	local roof, top = nil, 0
	for _, m in list do
		local y0, mh, mw = m[1], m[2], m[3]
		if m[7] then
			rowBuilding(rows or out, l, m, winter)
			continue
		end
		if l.row then
			coreRoof(rows or out, l, m, winter)
		end
		if mw < 12 then
			continue -- (a spire)
		end
		if y0 + mh > top then
			roof, top = m, y0 + mh
		end
	end
	if roof and not l.row then
		-- (A landmark tower's own top stands there instead: shared/Crowns.)
		local crowned = Crowns.BY[l.seed] ~= nil
		for k, p in if crowned then {} else roofPlants(l, roof) do
			roofPlant(out, k, p[1], SINK + top + Metro.CAP, p[2], l, winter)
		end
		if l.h > 360 and not crowned then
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
			if l.garage then
				continue
			end
			local x, z = Metro.toWorld(l.u, l.v)
			for _, u in Storefront.world(l, x, z, Metro.YAW, Metro.Y + 0.4) do
				table.insert(out, u)
			end
		end
	end
	return out
end

-- The shops on the blocks' corners, the same way: apart from Metro.units, since those are the
-- businesses players can own (shared/Businesses).
function Metro.corners(): { { [string]: any } }
	local out = {}
	for _, b in blocks() do
		for _, l in b.lots do
			if not l.garage then
				local x, z = Metro.toWorld(l.u, l.v)
				for _, u in Storefront.world(l, x, z, Metro.YAW, Metro.Y + 0.4, Storefront.corners(l)) do
					table.insert(out, u)
				end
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
		-- (The middle slat from further off, the others close up.)
		table.insert(out, { n = "Bench", s = "Block", u = su, y = SINK + y + 1.65, v = sv, w = 6.4, h = 0.18, d = if i == 1 then 0.6 else 0.5, ry = turn, c = "#8d6e63", m = "WoodPlanks", lod = if i == 1 then "near" else "fine", solid = i == 1 })
	end
	for i = 0, 1 do
		local bu, bv = at(0, -1.05)
		table.insert(out, { n = "BenchBack", s = "Block", u = bu, y = SINK + y + 2.3 + i * 0.7, v = bv, w = 6.4, h = 0.45, d = 0.15, ry = turn, c = "#8d6e63", m = "WoodPlanks", lod = "near" })
	end
	for _, a in { -2.7, 2.7 } do
		local lu, lv = at(a, -0.3)
		table.insert(out, { n = "BenchLeg", s = "Block", u = lu, y = SINK + y + 0.8, v = lv, w = 0.3, h = 1.6, d = 1.6, ry = turn, c = "#263238", m = "Metal", lod = "fine" })
		local ku, kv = at(a, -1.05)
		table.insert(out, { n = "BenchLeg", s = "Block", u = ku, y = SINK + y + 2.2, v = kv, w = 0.3, h = 1.6, d = 0.2, ry = turn, c = "#263238", m = "Metal", lod = "fine" })
	end
end

-- One of the game's own models on the city's streets: name (a Catalog model, or "car" for a
-- traffic car picked by seed), at (u, v) in the city's frame, y over the street's top, turned turn
-- from the city's frame; drawn within reach studs.
export type Prop = { name: string, u: number, v: number, y: number, turn: number, seed: number, scale: number, reach: number, knock: string? }

-- Where the sidewalk's bands meet, from the block's middle: the lots' edge, the brick strip's
-- inner edge, the kerb's inner edge (its outer edge is the street's, half - KERB).
local LOTS = Metro.STEP / 2 - SIDEWALK - 3
local BRICKS = Metro.STEP / 2 - KERB - 7.5
local KERBS = Metro.STEP / 2 - KERB - 1.2
Metro.LOTS, Metro.BRICKS, Metro.KERBS = LOTS, BRICKS, KERBS

-- A square band round the block's middle from r0 to r1, as four strips side by side (the two
-- across +-v run the whole width, the two across +-u fit between them). ins: how much further in
-- each side (1 -v, 2 +v, 3 -u, 4 +u) stands (Metro.inset).
local NO_INSET = { 0, 0, 0, 0 }
local function band(out: { Piece }, name: string, r0: number, r1: number, y: number, h: number, c: string, m: string, lod: string, ins: { number })
	local t = r1 - r0
	local uLo, uHi = -(r1 - ins[3]), r1 - ins[4]
	local vLo, vHi = -(r0 - ins[1]), r0 - ins[2]
	for k, s in { -1, 1 } do
		table.insert(out, { n = name, s = "Block", u = (uLo + uHi) / 2, y = y, v = s * (r0 + t / 2 - ins[k]), w = uHi - uLo, h = h, d = t, c = c, m = m, lod = lod, solid = true })
		table.insert(out, { n = name, s = "Block", u = s * (r0 + t / 2 - ins[k + 2]), y = y, v = (vLo + vHi) / 2, w = t, h = h, d = vHi - vLo, c = c, m = m, lod = lod, solid = true })
	end
end

-- Each part of town's sidewalk: { colour, winter colour, material } for the kerb, the strip by it
-- (lamps, trees, meters), the paving to the shopfronts, the block's own ground inside, and the
-- plazas' planters (walls and the lip on top). Kegan, 2026-12-15, picked "concrete slabs + brick"
-- over the shiny marbled look: no Granite (it renders polished and veined) on any sidewalk; kerbs
-- and planters are concrete, downtown's paving square concrete slabs (Pavement).
type Paving = { kerb: { string }, strip: { string }, paving: { string }, inner: { string }, planter: { string }, lip: { string } }
local KERB_LOOK = { "#bdbab4", "#c6c8c9", "Concrete" }
local PLANTER = { "#8a8781", "#9a9a98", "Concrete" }
local LIP = { "#d4d0c8", "#d9dcdd", "Concrete" }
local PAVING: { [string]: Paving } = {
	mixed = {
		kerb = KERB_LOOK,
		strip = { "#9c5c46", "#8e6a60", "Brick" },
		paving = { "#c6c1b8", "#b7bbbe", "Pavement" },
		inner = { "#bcb0a0", "#b3aea7", "Cobblestone" },
		planter = PLANTER,
		lip = LIP,
	},
	-- Old Town: brick to the doors, grey setts along the kerb.
	old = {
		kerb = KERB_LOOK,
		strip = { "#8a857e", "#a3a4a3", "Cobblestone" },
		paving = { "#a8654b", "#977467", "Brick" },
		inner = { "#9d8b79", "#aaa49c", "Cobblestone" },
		planter = PLANTER,
		lip = LIP,
	},
	-- Market Street: warm cobbles, a brick strip.
	market = {
		kerb = KERB_LOOK,
		strip = { "#9c5c46", "#8e6a60", "Brick" },
		paving = { "#c4a888", "#b9b1a6", "Cobblestone" },
		inner = { "#b89d80", "#b0a89e", "Cobblestone" },
		planter = PLANTER,
		lip = LIP,
	},
	-- Chinatown: red brick to the doors, grey granite setts along the kerb.
	chinatown = {
		kerb = KERB_LOOK,
		strip = { "#7f7b76", "#9a9b9b", "Cobblestone" },
		paving = { "#a5503e", "#946a60", "Brick" },
		inner = { "#9b6a55", "#a8a29a", "Cobblestone" },
		planter = PLANTER,
		lip = LIP,
	},
	-- The Financial District: big warm-grey slabs to the doors, a dark slate strip by the kerb.
	financial = {
		kerb = { "#cfd2d4", "#d3d7da", "Concrete" },
		strip = { "#4a4d52", "#6f7377", "Slate" },
		paving = { "#d6d0c4", "#c9cbcc", "Pavement" },
		inner = { "#cdc6b8", "#c2c4c5", "Pavement" },
		planter = { "#3a3c40", "#55585c", "Slate" },
		lip = { "#c9a45c", "#c9a45c", "Metal" },
	},
	-- The Seaport: weathered timber boardwalk to the doors, a red brick strip, old cobbles behind.
	seaport = {
		kerb = { "#c6c8c9", "#d3d7da", "Concrete" },
		strip = { "#8a4a3a", "#86675d", "Brick" },
		paving = { "#9a7b5a", "#a89c90", "WoodPlanks" },
		inner = { "#7f7b76", "#a8a29a", "Cobblestone" },
		planter = { "#6b4f36", "#7a6a5a", "WoodPlanks" },
		lip = { "#1d3346", "#1d3346", "Metal" },
	},
	-- Downtown: pale square concrete slabs to the doors and on the plazas, a red brick strip.
	downtown = {
		kerb = { "#cfd2d4", "#d3d7da", "Concrete" },
		strip = { "#8f5a48", "#86675d", "Brick" },
		paving = { "#cfcbc3", "#c3c6c8", "Pavement" },
		inner = { "#c9c4bb", "#bfc2c4", "Pavement" },
		planter = PLANTER,
		lip = LIP,
	},
}
Metro.PAVING = PAVING

-- A block's sidewalk and its own ground (see furniture), all with one top, the kerb's.
local CURB = 0.4
-- A rectangle on a block side (1: -v, 2: +v, 3: -u, 4: +u): r0..r1 out from the block's middle,
-- s0..s1 along the side.
local function sideBox(out: { Piece }, side: number, r0: number, r1: number, s0: number, s1: number, p: Piece)
	local r, s, t, l = (r0 + r1) / 2, (s0 + s1) / 2, r1 - r0, s1 - s0
	if side <= 2 then
		p.u, p.v, p.w, p.d = s, (if side == 1 then -r else r), l, t
	else
		p.u, p.v, p.w, p.d = (if side == 3 then -r else r), s, t, l
	end
	table.insert(out, p)
end

-- band() with gaps: cuts[side] = { { from, to } } along that side, left out of its strip.
-- (ins: each side's inset, as band(): that side's strip in from it, its ends meeting the others'.)
local function bandCut(out: { Piece }, name: string, r0: number, r1: number, y: number, h: number, c: string, m: string, lod: string, cuts: { [number]: { { number } } }, ins: { number })
	for side = 1, 4 do
		local lo, hi
		if side <= 2 then
			lo, hi = -(r1 - ins[3]), r1 - ins[4]
		else
			lo, hi = -(r0 - ins[1]), r0 - ins[2]
		end
		local reach = hi
		local from = lo
		local gaps: { { number } } = table.clone(cuts[side] or {})
		table.sort(gaps, function(x: { number }, z: { number }): boolean
			return x[1] < z[1]
		end)
		table.insert(gaps, { reach, reach })
		for _, g in gaps do
			if g[1] > from + 0.01 then
				sideBox(out, side, r0 - ins[side], r1 - ins[side], from, g[1], { n = name, s = "Block", y = y, h = h, c = c, m = m, lod = lod, solid = true })
			end
			from = math.max(from, g[2])
		end
	end
end

local function sidewalk(out: { Piece }, half: number, park: boolean, winter: boolean, district: string?, bayList: { Bay }?, ins: { number }, hole: { [string]: number }?, bare: boolean?)
	local y, h = SINK + CURB / 2, CURB
	local pv = PAVING[district or "mixed"] or PAVING.mixed
	local function look(t: { string }): (string, string)
		return if winter then t[2] else t[1], t[3]
	end
	local kc, km = look(pv.kerb)
	local sc, sm = look(pv.strip)
	local pc, pm = look(pv.paving)
	-- Parking bays (Metro.bays) let into the kerb and the strip by it: a kerb along the bay's back
	-- and at its ends, the street's asphalt (under it all) its floor, a white line between spaces.
	local kerbCuts: { [number]: { { number } } } = {}
	local stripCuts: { [number]: { { number } } } = {}
	local K = Metro.BAY_KERB
	local paint = if winter then "#dfe6ea" else "#f5f5f5"
	for _, bay in bayList or ({} :: { Bay }) do
		local sd = bay.side
		kerbCuts[sd] = kerbCuts[sd] or {}
		stripCuts[sd] = stripCuts[sd] or {}
		table.insert(kerbCuts[sd], { bay.a, bay.b })
		table.insert(stripCuts[sd], { bay.a - K, bay.b + K })
		sideBox(out, sd, BRICKS, BRICKS + K, bay.a - K, bay.b + K, { n = "Kerb", s = "Block", y = y, h = h, c = kc, m = km, lod = "both", solid = true })
		for _, e in { bay.a - K, bay.b } do
			sideBox(out, sd, BRICKS + K, KERBS, e, e + K, { n = "Kerb", s = "Block", y = y, h = h, c = kc, m = km, lod = "both", solid = true })
		end
		for n = 2, #bay.spaces do
			local at = (bay.spaces[n - 1] + bay.spaces[n]) / 2
			sideBox(out, sd, BRICKS + K + 0.3, half - KERB - 0.5, at - 0.2, at + 0.2, { n = "BayLine", s = "Block", y = SINK + 0.1, h = 0.2, c = paint, lod = "near", proud = 0.2 })
		end
	end
	bandCut(out, "Kerb", KERBS, half - KERB, y, h, kc, km, "both", kerbCuts, ins)
	bandCut(out, "Bricks", BRICKS, KERBS, y, h, sc, sm, "both", stripCuts, ins)
	band(out, "Paving", LOTS, BRICKS, y, h, pc, pm, "both", ins)
	if park then
		-- A lawn a step up, edged in granite, the edging open where the paths come in.
		table.insert(out, { n = "Lawn", s = "Block", u = 0, y = SINK + (CURB + 0.4) / 2, v = 0, w = LOTS * 2, h = CURB + 0.4, d = LOTS * 2, c = if winter then "#e8eef2" else "#7cb342", m = if winter then "Snow" else "Grass", lod = "both", solid = true })
		local edge = if winter then "#c2c5c7" else "#a8a39b"
		local r0, r1 = LOTS - 0.6, LOTS + 0.6
		for _, s in { -1, 1 } do
			for _, e in { -1, 1 } do
				-- From the corner to the path (6 either side of the middle).
				local len = r1 - 6
				local mid = e * (6 + len / 2)
				table.insert(out, { n = "Edging", s = "Block", u = mid, y = SINK + (CURB + 0.7) / 2, v = s * LOTS, w = len, h = CURB + 0.7, d = r1 - r0, c = edge, m = "Concrete", lod = "near", solid = true })
				table.insert(out, { n = "Edging", s = "Block", u = s * LOTS, y = SINK + (CURB + 0.7) / 2, v = mid, w = r1 - r0, h = CURB + 0.7, d = len - 1.2, c = edge, m = "Concrete", lod = "near", solid = true })
			end
		end
	else
		local ic, im = look(pv.inner)
		local u0, u1, v0, v1 = -LOTS + ins[3], LOTS - ins[4], -LOTS + ins[1], LOTS - ins[2]
		local rects = { { u0, u1, v0, v1 } }
		if bare then
			-- (The museum and the Reserve lay their own plaza over the whole lot.)
			rects = {}
		elseif hole then
			-- (Round the harbour's basin: four pieces, none over the water.)
			rects = { { u0, hole.u0, v0, v1 }, { hole.u1, u1, v0, v1 }, { hole.u0, hole.u1, v0, hole.v0 }, { hole.u0, hole.u1, hole.v1, v1 } }
		end
		for _, r in rects do
			if r[2] - r[1] > 0.01 and r[4] - r[3] > 0.01 then
				table.insert(out, { n = "Cobbles", s = "Block", u = (r[1] + r[2]) / 2, y = y, v = (r[3] + r[4]) / 2, w = r[2] - r[1], h = h, d = r[4] - r[3], c = ic, m = im, lod = "both", solid = true })
			end
		end
	end
	-- Drains let into the kerb's street face now and then (close up only).
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local sd = if side[2] == -1 then 1 elseif side[2] == 1 then 2 elseif side[1] == -1 then 3 else 4
		for a = -half + 60, half - 60, 70 do
			-- (In a bay, in its back kerb's face.)
			local out_: number? = half - KERB + 0.06 - ins[sd]
			for _, bay in bayList or ({} :: { Bay }) do
				if bay.side == sd and a > bay.a + 1.6 and a < bay.b - 1.6 then
					out_ = BRICKS + K + 0.06
				elseif bay.side == sd and a > bay.a - K - 1.6 and a < bay.b + K + 1.6 then
					out_ = nil
				end
			end
			if not out_ then
				continue
			end
			local u = if side[1] ~= 0 then side[1] * out_ else a
			local v = if side[2] ~= 0 then side[2] * out_ else a
			table.insert(out, { n = "Drain", s = "Block", u = u, y = SINK + 0.15, v = v, w = if side[1] ~= 0 then 0.3 else 3, h = 0.3, d = if side[1] ~= 0 then 3 else 0.3, c = "#1d1f21", m = "Metal", lod = "fine" })
		end
	end
end

-- A raised planter with a tree and a bench along its front, at (u, v), long along the block's
-- side f (its street's way out from the middle); turn: f's turn (0 for -v).
local function planter(out: { Piece }, u: number, v: number, f: { number }, turn: number, winter: boolean, prop: any, seed: number, pv: Paving)
	local alongU = f[2] ~= 0
	local L, D, H = 16, 6, 2.4
	local rim, rm = if winter then pv.planter[2] else pv.planter[1], pv.planter[3]
	local lc, lm = if winter then pv.lip[2] else pv.lip[1], pv.lip[3]
	local w, d = if alongU then L else D, if alongU then D else L
	for _, s in { -1, 1 } do
		-- Long walls, then the ends between them.
		table.insert(out, { n = "Planter", s = "Block", u = u + (if alongU then 0 else s * (D / 2 - 0.4)), y = SINK + CURB + H / 2, v = v + (if alongU then s * (D / 2 - 0.4) else 0), w = if alongU then L else 0.8, h = H, d = if alongU then 0.8 else L, c = rim, m = rm, lod = "near", solid = true })
		table.insert(out, { n = "Planter", s = "Block", u = u + (if alongU then s * (L / 2 - 0.4) else 0), y = SINK + CURB + H / 2, v = v + (if alongU then 0 else s * (L / 2 - 0.4)), w = if alongU then 0.8 else D - 1.6, h = H, d = if alongU then D - 1.6 else 0.8, c = rim, m = rm, lod = "near", solid = true })
		-- A stone lip along the walls' tops, a little proud of them each side (long sides whole,
		-- the ends between them).
		table.insert(out, { n = "PlanterLip", s = "Block", u = u + (if alongU then 0 else s * (D / 2 - 0.4)), y = SINK + CURB + H + 0.15, v = v + (if alongU then s * (D / 2 - 0.4) else 0), w = if alongU then L + 0.5 else 1.3, h = 0.3, d = if alongU then 1.3 else L + 0.5, c = lc, m = lm, lod = "near" })
		table.insert(out, { n = "PlanterLip", s = "Block", u = u + (if alongU then s * (L / 2 - 0.4) else 0), y = SINK + CURB + H + 0.15, v = v + (if alongU then 0 else s * (L / 2 - 0.4)), w = if alongU then 1.3 else D - 2.1, h = 0.3, d = if alongU then D - 2.1 else 1.3, c = lc, m = lm, lod = "near" })
	end
	table.insert(out, { n = "Soil", s = "Block", u = u, y = SINK + CURB + (H - 0.3) / 2, v = v, w = w - 1.6, h = H - 0.3, d = d - 1.6, c = if winter then "#eef2f4" else "#4e3b2c", m = if winter then "Snow" else "Ground", lod = "near" })
	-- Low evergreen shrubs along the bed either side of the tree, each two rounded clumps.
	local leaf = { "#3f6f2e", "#4f8236", "#5e8f3e" }
	for _, a in { -5.2, -2.6, 2.6, 5.2 } do
		for c = 1, 2 do
			local r = if c == 1 then 1.5 else 1.05
			local du = if c == 1 then 0 else (hash(seed, 20 + math.floor(a * 10)) - 0.5) * 1.2
			local au, av = if alongU then a + du else 0, if alongU then 0 else a + du
			local col = leaf[1 + (math.floor(a * 10) + c + seed) % 3]
			if winter then
				col = if c == 1 then "#4d6b45" else "#e6edf0"
			end
			table.insert(out, { n = "Shrub", s = "Ball", u = u + au, y = SINK + CURB + H - 0.3 + (if c == 1 then 0.75 else 1.4), v = v + av, w = r * 2, h = r * 2, d = r * 2, c = col, m = if winter and c == 2 then "Snow" else "LeafyGrass", lod = "fine" })
		end
	end
	prop(if hash(seed, 1) < 0.3 then "pine@1" else "tree@1", u, v, CURB + H - 0.3, hash(seed, 2) * math.pi * 2, { scale = 0.85 + 0.3 * hash(seed, 3), reach = 700 })
	-- The bench in front, on the street side, its back to the planter.
	bench(out, u + f[1] * (D / 2 + 1.6), v + f[2] * (D / 2 + 1.6), CURB, turn + math.pi)
end

-- In front of a tower set back from its streets: a plaza (the block's cobbles), its edge on the
-- sidewalk marked by bollards (gaps to walk in by), planters with benches, a fountain on two sides
-- (in the Financial District a bronze bull in place of one planter).
local function plaza(out: { Piece }, l: Lot, winter: boolean, prop: any, ins: { number }, mid: { number })
	local bull = false -- (one to a tower)
	for fi, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local alongU = f[2] ~= 0
		local LOTS = LOTS - ins[fi] -- (the race's boulevard: this side stands further back)
		-- The tower's face from the block's middle (a lot along the boulevard was cut back, so its
		-- middle may sit off the block's), and how wide it is.
		local reach = if alongU then l.d / 2 + f[2] * (l.v - mid[2]) else l.w / 2 + f[1] * (l.u - mid[1])
		local span = if alongU then l.w / 2 else l.d / 2
		local back = LOTS - reach -- how far it stands back
		if back < 20 then
			continue
		end
		-- (along: from the block's middle; the tower's trees and planters go by its own middle)
		local shift = if alongU then l.u - mid[1] else l.v - mid[2]
		local function at(a: number, r: number, own: boolean?): (number, number)
			local s = a + (if own then shift else 0)
			return if alongU then s else f[1] * r, if alongU then f[2] * r else s
		end
		-- (Facing the street: the bench's turn.)
		local turn = if f[2] == -1 then 0 elseif f[2] == 1 then math.pi elseif f[1] == -1 then HALF_PI else -HALF_PI
		for a = -LOTS + 8, LOTS - 8, 20 do
			if math.abs(a) > 18 and math.abs(math.abs(a) - span * 0.55) > 12 then
				local u, v = at(a, LOTS - 1.2)
				-- (A car takes one over on its own: client/Knocks.)
				local id = `bollard|{math.floor(l.u)},{math.floor(l.v)},{fi},{math.floor(a)}`
				table.insert(out, { n = "Bollard", s = "Cylinder", u = u, y = SINK + CURB + 1.3, v = v, w = 2.6, h = 1, d = 1, rz = HALF_PI, c = "#37474f", m = "Metal", lod = "near", solid = true, knock = id })
				table.insert(out, { n = "BollardCap", s = "Ball", u = u, y = SINK + CURB + 2.6, v = v, w = 1, h = 1, d = 1, c = "#37474f", m = "Metal", lod = "fine", knock = id })
			end
		end
		-- A row of trees in grates nearer the tower, clear of the way in and of the planters.
		local tr = LOTS - back * 0.72
		for a = -span + 14, span - 14, 30 do
			if math.abs(a) > 20 and math.abs(math.abs(a) - span * 0.55) > 16 then
				local u, v = at(a, tr, true)
				table.insert(out, { n = "TreeGrate", s = "Block", u = u, y = SINK + CURB + 0.02, v = v, w = 5, h = 0.3, d = 5, c = if winter then "#8d9399" else "#3d4044", m = "DiamondPlate", lod = "near" })
				local sd = l.seed * 31 + fi * 97 + math.floor(a)
				prop(if hash(sd, 1) < 0.2 then "pine@1" else "tree@1", u, v, CURB, hash(sd, 2) * math.pi * 2, { scale = 0.95 + 0.3 * hash(sd, 3), reach = 700 })
			end
		end
		local r = LOTS - back / 2
		for k, a in { -span * 0.55, span * 0.55 } do
			local u, v = at(a, r, true)
			if k == 2 and back >= 34 and fi % 2 == 0 then
				StreetKit.fountain(out, u, v, SINK + CURB, 11, winter)
			elseif k == 1 and l.district == "financial" and back >= 28 and not bull then
				bull = true
				-- The Financial District's bronze bull, side on to the street.
				StreetKit.bull(out, u, v, SINK + CURB, turn, winter)
			else
				planter(out, u, v, f, turn, winter, prop, l.seed * 7 + fi * 2 + k, PAVING[l.district or "mixed"] or PAVING.mixed)
			end
		end
	end
end

-- Bus stops: on about a third of the blocks (parks too), one side's middle furniture slot (the
-- fifth from the corner, between two lamps).
local SHELTER_SLOT = 5
local function shelterSide(b: Block): number?
	local seed = b.i * 53 + b.j * 11
	if b.arena then
		return nil
	end
	if hash(seed, 500) < 0.36 then
		local side = 1 + math.floor(hash(seed, 501) * 4)
		-- (No bus stops on the race's boulevard: no buses or parked cars along it.)
		if b.inset[side] > 0 then
			return nil
		end
		return side
	end
	return nil
end
-- Chinatown's gates: one over every street that leads out of it, near that end of the street, its
-- columns on the two sidewalks' furniture lines (GATE_AT from each block's middle) in the slot
-- before the corner (slot 2 or 11, where no bay, lamp or bus stop goes). Whether a block side's
-- slot k has a gate's column, and whether this block builds the gate (the +v / +u side's block).
Metro.GATE_AT = 172.5
local function inChinatown(i: number, j: number): boolean
	local C = Metro.CHINATOWN
	return i >= C[1] and i <= C[2] and j >= C[3] and j <= C[4]
end
local function gateSlot(b: Block, side: number, k: number): (boolean, boolean)
	if k ~= 2 and k ~= 11 then
		return false, false
	end
	local function open(i: number, j: number): boolean
		local x = blockAt(i, j)
		return x ~= nil and inChinatown(i, j) and not x.park and not x.arena and not x.square
	end
	local oi, oj = b.i, b.j
	if side == 1 then
		oj -= 1
	elseif side == 2 then
		oj += 1
	elseif side == 3 then
		oi -= 1
	else
		oi += 1
	end
	if not (open(b.i, b.j) and open(oi, oj)) then
		return false, false
	end
	-- (Sides 1 and 2 run along i, 3 and 4 along j; slot 11 is the street's + end, slot 2 its - end.)
	local step = if k == 11 then 1 else -1
	local ni, nj = b.i, b.j
	if side <= 2 then
		ni += step
	else
		nj += step
	end
	if inChinatown(ni, nj) then
		return false, false
	end
	return true, side == 2 or side == 4
end
Metro.gateSlot = gateSlot

-- Parking bays (Kegan, 2026-12-15: "Add street parking lanes", picked bays cut into the sidewalk):
-- the city parks its cars in bays let into the sidewalk's kerb strip, so the whole road (kerb to
-- kerb) is clear to drive. Along each block side the furniture slots run lamp, slot, slot, lamp...
-- (every 28 from -156): the two slots between lamps make one bay of two spaces (56 long, a space
-- centred on each slot), the lamp standing on the bit of sidewalk left between bays. Not every
-- pair is a bay (some keep their trees and benches), never in front of a bus stop or a car park's
-- entrance, and none by the far corner (the last pair has room for one space only).
Metro.BAY_IN = BRICKS -- the bay's inner kerb, from the block's middle (its inner edge)
Metro.BAY_KERB = 1.2 -- the inner and end kerbs' width
Metro.BAY_SPACE = 28 -- one space's length
-- A parked car's middle, from the block's middle: halfway between the inner kerb and the road.
Metro.BAY_CAR = (BRICKS + Metro.BAY_KERB + (Metro.STEP / 2 - KERB)) / 2
-- works: closed for roadworks (shared/Roadworks), no cars in it and none parked there by the city.
export type Bay = { side: number, a: number, b: number, spaces: { number }, cars: { boolean }, works: boolean? }
local BAYS: { [number]: { Bay } } = {}
local function bays(b: Block): { Bay }
	local key = b.i * 1000 + b.j
	local got = BAYS[key]
	if got then
		return got
	end
	local out: { Bay } = {}
	BAYS[key] = out
	if b.arena then
		return out
	end
	local seed = b.i * 53 + b.j * 11
	local half = Metro.STEP / 2
	local edge = half - SIDEWALK + 4
	local function slot(k: number): number
		return -edge + 14 + (k - 1) * 28
	end
	for side = 1, 4 do
		-- (None along the race's boulevard, its kerb stood back: Metro.RACE.)
		if b.inset[side] > 0 then
			continue
		end
		-- (Where a car park's entrance meets this side: no bay across it.)
		local entries: { number } = {}
		for _, l in b.lots do
			local f = l.faces[1]
			if l.garage and f then
				local s = if side <= 2 then f[2] == (if side == 1 then -1 else 1) else f[1] == (if side == 3 then -1 else 1)
				if s then
					table.insert(entries, if side <= 2 then l.u - b.u else l.v - b.v)
				end
			end
		end
		for _, pair in { { 2, 3 }, { 5, 6 }, { 8, 9 }, { 11 } } do
			if hash(seed * 4 + side, pair[1] + 300) >= 0.72 then
				continue
			end
			if shelterSide(b) == side and (pair[1] == SHELTER_SLOT or pair[2] == SHELTER_SLOT) then
				continue
			end
			if (gateSlot(b, side, pair[1])) then
				continue -- (a Chinatown gate's column stands there)
			end
			local spaces = {}
			for _, k in pair do
				table.insert(spaces, slot(k))
			end
			local a, z = spaces[1] - Metro.BAY_SPACE / 2, spaces[#spaces] + Metro.BAY_SPACE / 2
			local blocked = inDrive(b.i, b.j, side, a, z)
			for _, e in entries do
				if e > a - 22 and e < z + 22 then
					blocked = true
				end
			end
			if blocked then
				continue
			end
			local cars = {}
			for n = 1, #spaces do
				-- (About half full: more of them made the streets a squeeze to drive, Kegan 2026-12-28.)
				cars[n] = hash(seed * 4 + side, pair[n] + 340) < 0.45
			end
			table.insert(out, { side = side, a = a, b = z, spaces = spaces, cars = cars })
		end
	end
	-- Now and then one two-space bay in a block is closed for roadworks.
	if hash(seed, 777) < 0.13 then
		local two: { Bay } = {}
		for _, bay in out do
			if #bay.spaces == 2 then
				table.insert(two, bay)
			end
		end
		if #two > 0 then
			local bay = two[1 + math.floor(hash(seed, 778) * #two) % #two]
			bay.works = true
			for n in bay.cars do
				bay.cars[n] = false
			end
		end
	end
	return out
end
Metro.bays = bays

-- The parking space nearest (u, v) in the city's frame that the city left empty, as (u, v) of its
-- middle and the way a car in it faces (its turn in the city's frame), or nil if its block has none.
function Metro.emptyBay(u: number, v: number): (number?, number?, number?)
	local U, V = Metro.U_LINES, Metro.V_LINES
	local i = math.clamp(math.floor((u - U[1]) / Metro.STEP) + 1, 1, #U - 1)
	local j = math.clamp(math.floor((v - V[1]) / Metro.STEP) + 1, 1, #V - 1)
	local b = blockAt(i, j)
	if not b then
		return nil
	end
	local best, bu, bv, bt = math.huge, nil, nil, nil
	for _, bay in bays(b) do
		if bay.works then
			continue -- (closed for roadworks)
		end
		for n, s in bay.spaces do
			if bay.cars[n] then
				continue
			end
			local side = bay.side
			local r = Metro.BAY_CAR
			local su = if side <= 2 then s elseif side == 3 then -r else r
			local sv = if side >= 3 then s elseif side == 1 then -r else r
			local d = (b.u + su - u) ^ 2 + (b.v + sv - v) ^ 2
			if d < best then
				best, bu, bv = d, b.u + su, b.v + sv
				bt = if side == 1 then HALF_PI elseif side == 2 then -HALF_PI elseif side == 3 then math.pi else 0
			end
		end
	end
	return bu, bv, bt
end

-- The name of the street a block's side (1: -v, 2: +v, 3: -u, 4: +u) looks onto.
local function streetOf(b: Block, side: number): string
	if side == 1 then
		return Metro.STREETS[b.j]
	elseif side == 2 then
		return Metro.STREETS[b.j + 1]
	elseif side == 3 then
		return Metro.AVENUES[b.i]
	end
	return Metro.AVENUES[b.i + 1]
end

-- The alleys between a block's buildings, in the block's frame: { at (across), lo, hi (along),
-- alongV (it runs along v), gap (its width), left, right (the lots either side: -at, +at) }.
type Alley = { at: number, lo: number, hi: number, alongV: boolean, gap: number, left: Lot, right: Lot, bu: number, bv: number }
local function alleys(b: Block): { Alley }
	local out: { Alley } = {}
	for x = 1, #b.lots do
		for y = 1, #b.lots do
			local p, q = b.lots[x], b.lots[y]
			for _, alongV in { true, false } do
				local pa, pw = if alongV then p.u - b.u else p.v - b.v, if alongV then p.w else p.d
				local qa, qw = if alongV then q.u - b.u else q.v - b.v, if alongV then q.w else q.d
				local pb, pd = if alongV then p.v - b.v else p.u - b.u, if alongV then p.d else p.w
				local qb, qd = if alongV then q.v - b.v else q.u - b.u, if alongV then q.d else q.w
				local gap = (qa - qw / 2) - (pa + pw / 2)
				local lo, hi = math.max(pb - pd / 2, qb - qd / 2), math.min(pb + pd / 2, qb + qd / 2)
				if gap > 3 and gap < 14 and hi - lo > 30 then
					table.insert(out, { at = pa + pw / 2 + gap / 2, lo = lo, hi = hi, alongV = alongV, gap = gap, left = p, right = q, bu = b.u, bv = b.v })
				end
			end
		end
	end
	return out
end

-- A fire escape up a building's side wall into an alley: landings every storey from the first
-- over the shops, stairs between them, rails, and a drop ladder. (wu, wv): the wall at its
-- middle; (nu, nv): out from the wall; (au, av): along it.
local function fireEscape(out: { Piece }, wu: number, wv: number, nu: number, nv: number, floors: number, lot: Lot)
	local au, av = -nv, nu
	local steel = "#2b2e31"
	local function at(a: number, n: number): (number, number)
		return wu + au * a + nu * n, wv + av * a + nv * n
	end
	local ry = math.atan2(-av, au) -- the pieces' x along the wall
	local L, D = 11, 2.6
	for f = 1, floors do
		local y = SINK + 0.4 + Metro.BASE + (f - 1) * 13
		local u, v = at(0, D / 2)
		table.insert(out, { n = "EscapeLanding", s = "Block", u = u, y = y, v = v, w = L, h = 0.3, d = D, ry = ry, c = steel, m = "DiamondPlate", lod = "near" })
		local ru, rv = at(0, D - 0.1)
		table.insert(out, { n = "EscapeRail", s = "Block", u = ru, y = y + 3, v = rv, w = L, h = 0.18, d = 0.18, ry = ry, c = steel, m = "Metal", lod = "fine" })
		for _, a in { -L / 2 + 0.1, 0, L / 2 - 0.1 } do
			local pu, pv = at(a, D - 0.1)
			table.insert(out, { n = "EscapePost", s = "Block", u = pu, y = y + 1.5, v = pv, w = 0.16, h = 3, d = 0.16, ry = ry, c = steel, m = "Metal", lod = "fine" })
		end
		if f < floors then
			-- Stairs from this landing up to the next, along the wall: two stringers and open
			-- treads between them.
			local run = L - 2
			local len = math.sqrt(run * run + 13 * 13)
			local sgn = if f % 2 == 1 then 1 else -1
			local tilt = sgn * math.atan2(13, run)
			for _, n in { D * 0.5 - 0.8, D * 0.5 + 0.8 } do
				local su, sv = at(0, n)
				table.insert(out, { n = "EscapeStair", s = "Block", u = su, y = y + 6.5, v = sv, w = len, h = 0.45, d = 0.14, ry = ry, rz = tilt, c = steel, m = "Metal", lod = "fine" })
			end
			local STEPS = 9
			for t = 1, STEPS do
				local q = t / (STEPS + 1)
				local tu, tv = at(sgn * (q - 0.5) * run, D * 0.5)
				table.insert(out, { n = "EscapeTread", s = "Block", u = tu, y = y + q * 13, v = tv, w = 0.9, h = 0.12, d = 1.5, ry = ry, c = steel, m = "DiamondPlate", lod = "fine" })
			end
		else
			-- The drop ladder hangs from the lowest landing's end.
			local lu, lv = at(L / 2 - 1, D - 0.5)
			table.insert(out, { n = "EscapeLadder", s = "Block", u = lu, y = SINK + 0.4 + Metro.BASE - 4, v = lv, w = 1.2, h = 8, d = 0.15, ry = ry, c = steel, m = "Metal", lod = "fine" })
		end
	end
end

-- How many of a fire escape's floors have the lot's wall right behind them: (lu, lv) the wall's
-- middle from the lot's middle, (nu, nv) out of the wall into the alley. Each floor needs a mass
-- whose face is on that line, standing over the landing and its rail, wide enough for the landing.
local function backed(lot: Lot, lu: number, lv: number, nu: number, nv: number, floors: number): number
	local au, av = -nv, nu
	local wallN, wallA = lu * nu + lv * nv, lu * au + lv * av
	local list = masses(lot)
	local n = 0
	for f = 1, floors do
		local y = 0.4 + Metro.BASE + (f - 1) * 13
		local ok = false
		for _, m in list do
			if m[3] >= 12 and m[1] <= y and m[1] + m[2] >= y + 7 then
				local face = m[5] * nu + m[6] * nv + (if nu ~= 0 then m[3] else m[4]) / 2
				local mid, half = m[5] * au + m[6] * av, (if au ~= 0 then m[3] else m[4]) / 2
				if math.abs(face - wallN) < 0.25 and math.abs(wallA - mid) + 5.5 <= half then
					ok = true
				end
			end
		end
		if not ok then
			break
		end
		n = f
	end
	return n
end

-- An alley's dressing at its mouth onto the street (end: -1 or 1 along it): a dumpster against
-- one wall, bin bags and crates against the other, a fire escape up the taller building.
local function alleyMouth(out: { Piece }, a: Alley, end_: number, seed: number, winter: boolean, lots: number)
	local function at(across: number, along: number): (number, number)
		-- (across from the alley's middle line, along from its mouth inward; lots: the lots' edge
		-- on that side, LOTS less the race boulevard's inset)
		local l = end_ * (lots - 6 - along)
		if a.alongV then
			return a.at + across, l
		end
		return l, a.at + across
	end
	local turn = if a.alongV then 0 else HALF_PI -- pieces' x across the alley
	local side = if hash(seed, 1) < 0.5 then -1 else 1
	local wall = a.gap / 2 - 1.9
	local u, v = at(side * wall, 6)
	local colour = if hash(seed, 2) < 0.5 then "#2e6b3f" else "#2a4d7a"
	table.insert(out, { n = "Dumpster", s = "Block", u = u, y = SINK + 0.4 + 2.1, v = v, w = 3.4, h = 3.6, d = 6.4, ry = turn, c = colour, m = "Metal", lod = "near", solid = true })
	table.insert(out, { n = "DumpsterLid", s = "Block", u = u, y = SINK + 0.4 + 4.05, v = v, w = 3.7, h = 0.3, d = 6.6, ry = turn, c = darker(colour, 0.75), m = "Plastic", lod = "fine" })
	if winter then
		table.insert(out, { n = "DumpsterSnow", s = "Block", u = u, y = SINK + 0.4 + 4.35, v = v, w = 3.5, h = 0.3, d = 6.3, ry = turn, c = "#eef2f5", m = "Snow", lod = "fine" })
	end
	for k = 0, 2 do
		local bu, bv = at(-side * (wall + 0.2), 4 + k * 1.6)
		table.insert(out, { n = "BinBag", s = "Ball", u = bu, y = SINK + 0.4 + 0.8, v = bv, w = 1.7, h = 1.6, d = 1.7, c = "#1d1f22", m = "Plastic", lod = "fine" })
	end
	local cu, cv = at(-side * (wall - 0.2), 10)
	for _, crate in {
		{ n = "Crate", s = "Block", u = cu, y = SINK + 0.4 + 1.1, v = cv, w = 2.2, h = 2.2, d = 2.2, ry = turn + 0.2, c = "#a1774f", m = "WoodPlanks", lod = "fine", solid = true },
		{ n = "Crate", s = "Block", u = cu, y = SINK + 0.4 + 3.15, v = cv, w = 2, h = 1.9, d = 2, ry = turn - 0.15, c = "#8d6748", m = "WoodPlanks", lod = "fine" },
	} do
		table.insert(out, crate)
		for _, t in PropDetail.crateTrims(crate) do
			table.insert(out, t)
		end
	end
	-- The fire escape, on the side wall of the taller of the two (not a car park).
	local lot = if a.left.h >= a.right.h then a.left else a.right
	local floors = math.min(4, math.floor((lot.h - Metro.BASE - 6) / 13))
	if not lot.garage and floors >= 2 and hash(seed, 3) < 0.7 then
		local s = if lot == a.left then -1 else 1
		local wu, wv = at(s * a.gap / 2, 16)
		local nu, nv = if a.alongV then -s else 0, if a.alongV then 0 else -s
		-- Only as high as a wall stands right at the alley behind it (a tower set back from its
		-- lot's edge, or stepping in, would leave the landings hanging in the air).
		floors = backed(lot, wu + a.bu - lot.u, wv + a.bv - lot.v, nu, nv, floors)
		if floors >= 2 then
			fireEscape(out, wu, wv, nu, nv, floors, lot)
		end
	end
end

-- Velora Metro: a subway entrance in every park, beside the path in from its -v street, its way
-- in facing the path (StreetKit.subway; client/Popups/Subway rides between them).
local KIOSK = { 8, -146 } -- its front edge's middle, in the park's frame
-- Whether a park tree there would stand in the Old Town park's diner, statue or oak (shared/OldTown;
-- only once the 1955 secret's open). (Asked for here and not at the top: OldTown reads Metro.)
local PastOpen = shared("Past").OPEN
local function inOldTown(b: Block, u: number, v: number): boolean
	return PastOpen and not (shared("OldTown") :: any).clear(b.i, b.j, u, v)
end
-- Whether a spot on Velora Square's lawn is where Detective Quill's case board stands (no trees).
local function byCaseBoard(u: number, v: number): boolean
	return (u - CaseBoard.U) ^ 2 + (v - CaseBoard.V) ^ 2 < CaseBoard.CLEAR ^ 2
end
local function titled(s: string): string
	local t = string.gsub(string.lower(s), "(%a)([%w]*)", function(a: string, b: string): string
		return string.upper(a) .. b
	end :: any)
	return t
end
local STATIONS: { { [string]: any } }? = nil
local function stations(): { { [string]: any } }
	if STATIONS then
		return STATIONS
	end
	local out, used = {}, {}
	for _, b in blocks() do
		if not b.park then
			continue
		end
		-- Named for its street, else an avenue by it, else both.
		local name = "Velora Square"
		if not b.square then
			for _, c in { Metro.STREETS[b.j], Metro.AVENUES[b.i + 1], Metro.AVENUES[b.i], `{Metro.STREETS[b.j]} AND {Metro.AVENUES[b.i]}` } do
				name = titled(c)
				if not used[name] then
					break
				end
			end
		end
		used[name] = true
		table.insert(out, { name = name, block = b, district = b.district })
	end
	STATIONS = out
	return out
end

-- A block's sidewalk, street furniture and (for a park) its lawn, in the block's frame.
-- season: Catalog.SEASON, for the seasonal dressing (shared/Seasonal); nil leaves it off.
local function furniture(b: Block, winter: boolean, props: { Prop }?, season: string?): { Piece }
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
	-- The sidewalk, laid side by side at one top (never stacked): a granite kerb, a brick strip by
	-- it where the lamps, trees and meters stand, then paving slabs to the shopfronts. Inside the
	-- lots' edge the block's own ground: cobbled between and in front of its buildings, a lawn in a
	-- park.
	local bayList = bays(b)
	local harbour = Metro.LANDMARKS[`{Metro.U_LINES[b.i]},{b.j}`] == "harbour"
	sidewalk(out, half, b.park, winter, b.district, bayList, b.inset, if harbour then Harbour.BASIN else nil, OWN_PLAZA[Metro.LANDMARKS[`{Metro.U_LINES[b.i]},{b.j}`] or ""] == true)
	if harbour then
		Harbour.build(out, prop, winter)
	end
	-- The bay (and its space's number) a furniture slot at s along side lies in, if any.
	local function inBay(side: number, at: number): (Bay?, number?)
		for _, bay in bayList do
			if bay.side == side then
				for n, sp in bay.spaces do
					if math.abs(sp - at) < 1 then
						return bay, n
					end
				end
			end
		end
		return nil, nil
	end
	-- Its part of town's lamps and banners (the game's own street lamp downtown and in the mixed
	-- blocks, cast-iron lanterns in Old Town and on Market Street).
	local look = StreetKit.LOOKS[b.district]
	-- Its bins, benches and street clock (shared/DistrictKit; the mixed blocks keep the game's own
	-- bin and the plain bench).
	local kit = DistrictKit.KITS[b.district]
	-- A bay closed for roadworks (shared/Roadworks): its barriers, trench, digger and workers.
	for _, bay in bayList do
		if bay.works then
			local sd = bay.side
			local along = (bay.a + bay.b) / 2
			local r = (BRICKS + Metro.BAY_KERB + half - KERB) / 2
			local wu = if sd <= 2 then along elseif sd == 3 then -r else r
			local wv = if sd >= 3 then along elseif sd == 1 then -r else r
			local turn = if sd == 1 then 0 elseif sd == 2 then math.pi elseif sd == 3 then HALF_PI else -HALF_PI
			local from = #out
			Roadworks.bay(out, wu, wv, turn, bay.b - bay.a, SINK, winter, seed + sd)
			-- (Each barrier and cone is knocked over on its own; the digger stands.)
			local id: string? = nil
			for n = from + 1, #out do
				local p = out[n]
				if p.n == "Barrier" then
					id = `barrier|{b.i},{b.j},{sd},{n - from}`
				elseif p.n == "ConeBase" then
					id = `cone|{b.i},{b.j},{sd},{n - from}`
				end
				if string.match(p.n, "^Barrier") or string.match(p.n, "^Cone") then
					p.knock = id
				end
			end
		end
	end
	local leaf = if winter then "#e3eaee" else "#4f8a33"
	local edge = half - SIDEWALK + 4
	local cart, mapped = false, false
	-- Marks the pieces laid since out[from] as one thing a car knocks over (client/Knocks), of a
	-- kind in shared/PropHits.KNOCK. The people standing by it jump clear, back from the kerb and
	-- apart (client/InsidePeople): `leap`, how far, in the block's frame.
	local function gives(kind: string, side: number, k: number, from: number): string
		local id = `{kind}|{b.i},{b.j},{side},{k}`
		for n = from + 1, #out do
			local p = out[n]
			if p.who then
				p.stall = id
				local mid, wall = -edge + 14 + (k - 1) * 28, (if side % 2 == 1 then -1 else 1) * (edge - 6)
				p.leap = if side <= 2 then { (p.u - mid) * 1.5, wall - p.v } else { wall - p.u, (p.v - mid) * 1.5 }
			else
				p.knock = id
			end
		end
		return id
	end
	-- Marks the bulbs or lanterns laid since out[from] as strung between this side's k-th lamp and
	-- the one facing it (block i, j's): either lamp knocked over, and they come down (client/Knocks).
	local function hangs(side: number, k: number, from: number, i: number, j: number)
		for n = from + 1, #out do
			out[n].hang = { `lamp|{b.i},{b.j},{side},{k}`, `lamp|{i},{j},{side - 1},{k}` }
		end
	end
	for side = 1, 4 do
		local k = 0
		local s = -edge + 14
		-- (Along the race's boulevard the furniture line stands further back with the kerb.)
		local wide = b.inset[side] > 0
		local line = edge - b.inset[side]
		while s < edge - 10 do
			k += 1
			local u, v
			if side == 1 then
				u, v = s, -line
			elseif side == 2 then
				u, v = s, line
			elseif side == 3 then
				u, v = -line, s
			else
				u, v = line, s
			end
			-- Clear round the race's start and finish arches' posts (server/TrialGates).
			if wide and (math.abs(b.u + u - RACE.from) < 11 or math.abs(b.u + u - RACE.to) < 11) then
				s += 28
				continue
			end
			-- Nothing across a driveway (Metro.DRIVES).
			if inDrive(b.i, b.j, side, s - 4, s + 4) then
				s += 28
				continue
			end
			-- (Which way the street is from here, for what faces it: a lamp's arm, a parked car.)
			local toStreet = if side == 1 then 0 elseif side == 2 then math.pi elseif side == 3 then HALF_PI else -HALF_PI
			local gate, builds = gateSlot(b, side, k)
			if gate then
				-- A Chinatown gate over the street (this block builds it, its far column on the
				-- sidewalk across).
				if builds then
					local G = Metro.GATE_AT
					if side == 2 then
						StreetKit.gate(out, s, G, s, Metro.STEP - G, SINK + curb, "CHINATOWN", winter)
					else
						StreetKit.gate(out, G, s, Metro.STEP - G, s, SINK + curb, "CHINATOWN", winter)
					end
				end
			elseif k % 3 == 1 then
				-- A street lamp, its arm out over the road, and a bin at its foot.
				local from = #out
				local lampId = `lamp|{b.i},{b.j},{side},{k}`
				if look then
					if look.kind == "model" then
						prop("prop:lamp", u, v, curb, toStreet, { knock = lampId, light = StreetLight.lamp(b.district, seed) })
					end
					StreetKit.lamp(out, look, u, v, SINK + curb, toStreet, winter, seed * 16 + side * 4 + k, k % 6 == 1)
					if season == "winter" then
						-- A Christmas wreath on the post (shared/Seasonal).
						Seasonal.wreath(out, u, v, SINK + curb, toStreet, if look.kind == "model" then 0.55 else 0.375, 5.6)
					end
					gives("lamp", side, k, from)
					from = #out
					if b.district == "market" and side == 2 and b.j == Metro.MARKET - 1 then
						-- Festoons of bulbs across Market Street, to the lamp facing this one,
						-- where both sides are on Market Street.
						local across = blockAt(b.i, b.j + 1)
						if across and across.district == "market" then
							local far = Metro.STEP - v
							StreetKit.festoon(out, u, v, u, far, SINK + curb + StreetKit.HANG, 2.2, seed + k)
							hangs(side, k, from, b.i, b.j + 1)
						end
					end
					if b.district == "chinatown" and (side == 2 or side == 4) then
						-- Strings of red lanterns across Chinatown's streets, lamp to lamp.
						local across = if side == 2 then blockAt(b.i, b.j + 1) else blockAt(b.i + 1, b.j)
						if across and across.district == "chinatown" and not across.park and not across.square then
							local y = SINK + curb + StreetKit.HANG
							if side == 2 then
								StreetKit.lanterns(out, u, v, u, Metro.STEP - v, y, 2.4, seed + k)
							else
								StreetKit.lanterns(out, u, v, Metro.STEP - u, v, y, 2.4, seed + k)
							end
							hangs(side, k, from, across.i, across.j)
						end
					end
				else
					prop("prop:lamp", u, v, curb, toStreet, { knock = lampId, light = StreetLight.lamp(b.district, seed) })
					if season == "winter" then
						Seasonal.wreath(out, u, v, SINK + curb, toStreet, 0.55, 5.6)
						gives("lamp", side, k, from)
					end
				end
				if hash(seed * 4 + side, k + 20) < 0.45 then
					local du, dv = if side >= 3 then 0 else 3.2, if side <= 2 then 0 else 3.2
					if kit then
						-- (A twin bin reaches 1.7 along the kerb: a little further from the lamp.)
						local off = if kit.bin == "steel" then 0.6 else 0
						from = #out
						DistrictKit.bin(out, kit, u + du + (if du > 0 then off else 0), v + dv + (if dv > 0 then off else 0), SINK + curb, toStreet, winter)
						gives("bin", side, k, from)
					else
						prop("prop:bin", u + du, v + dv, curb, toStreet)
					end
				end
			elseif kit and kit.clock and k == 2 and side == 1 + seed % 4 and not inBay(side, s) then
				-- The part of town's street clock, once a block.
				local from = #out
				DistrictKit.clock(out, kit, u, v, SINK + curb, toStreet, winter)
				gives("clock", side, k, from)
			elseif k == SHELTER_SLOT and shelterSide(b) == side then
				-- A bus stop: the shelter, and no car parked in front of it.
				StreetKit.shelter(out, u, v, SINK + curb, toStreet, streetOf(b, side), seed + side)
			elseif inBay(side, s) then
				-- A space in a parking bay (Metro.bays): now and then a car in it, facing the way the
				-- traffic on its side goes; the bay's meter on the sidewalk just past its end.
				local bay, n = inBay(side, s)
				assert(bay and n)
				if bay.cars[n] then
					local r = Metro.BAY_CAR
					local cu = if side <= 2 then s elseif side == 3 then -r else r
					local cv = if side >= 3 then s elseif side == 1 then -r else r
					local facing = if side == 1 then HALF_PI elseif side == 2 then -HALF_PI elseif side == 3 then math.pi else 0
					prop("car", cu, cv, 0, facing, { seed = seed * 100 + side * 30 + k })
				end
				if n == #bay.spaces then
					local r = (BRICKS + KERBS) / 2
					local at = bay.b + 3.5
					local mu = if side <= 2 then at elseif side == 3 then -r else r
					local mv = if side >= 3 then at elseif side == 1 then -r else r
					prop("prop:meter", mu, mv, curb, toStreet)
				end
			elseif hash(seed * 4 + side, k + 90) < 0.6 then
				-- A street tree in a little square of soil.
				-- A steel grate round its foot, a little proud of the bricks.
				table.insert(out, { n = "TreeGrate", s = "Block", u = u, y = SINK + curb + 0.02, v = v, w = 5, h = 0.3, d = 5, c = if winter then "#8d9399" else "#3d4044", m = "DiamondPlate", lod = "near" })
				prop(if hash(seed, k * 7 + side) < 0.25 then "pine@1" else "tree@1", u, v, curb, hash(seed + side, k) * math.pi * 2, { scale = 0.9 + 0.35 * hash(seed + k, side), reach = 700 })
			elseif hash(seed * 4 + side, k + 70) < 0.5 then
				local from = #out
				if kit then
					DistrictKit.bench(out, kit, u, v, SINK + curb, toStreet, winter)
				else
					local turn = if side <= 2 then 0 else HALF_PI
					bench(out, u, v, curb, turn)
				end
				gives("bench", side, k, from)
			elseif not wide and not cart and not b.park and hash(seed * 4 + side, k + 170) < 0.3 then
				-- A street vendor's cart, its seller and now and then a customer (shared/Vendors), at
				-- most one a block.
				cart = true
				local from = #out
				Vendors.cart(out, Vendors.kindFor(b.district, seed + side * 3 + k), u, v, SINK + curb, toStreet, winter)
				gives("cart", side, k, from)
			elseif hash(seed * 4 + side, k + 190) < 0.45 then
				-- Everyday sidewalk clutter (shared/StreetClutter): hire bikes and scooters, a street
				-- cabinet, a payphone, a map board.
				local kind = StreetClutter.pick(b.district, hash(seed * 4 + side, k + 210), mapped)
				mapped = mapped or kind == "mapboard"
				local from = #out
				StreetClutter.put(out, kind, u, v, SINK + curb, toStreet, winter, seed + side * 7 + k)
				gives("clutter", side, k, from)
			else
				local r = hash(seed * 4 + side, k + 130)
				prop(if r < 0.4 then "prop:hydrant" elseif r < 0.6 then "prop:bikes" elseif r < 0.8 then "prop:news" else "prop:planter", u, v, curb, toStreet)
			end
			s += 28
		end
	end
	if b.park then
		local inner = half - SIDEWALK
		-- (The lawn and its granite edging are sidewalk()'s; paths cross it, cleared in winter.)
		local path = if winter then "#b4b8bb" else "#cfc8bd"
		table.insert(out, { n = "Path", s = "Block", u = 0, y = SINK + curb + 0.3, v = 0, w = (LOTS + 0.3) * 2, h = 0.4, d = 12, c = path, m = "Pavement", lod = "near" })
		table.insert(out, { n = "Path", s = "Block", u = 0, y = SINK + curb + 0.3, v = 0, w = 12, h = 0.4, d = (LOTS + 0.3) * 2, c = path, m = "Pavement", lod = "near" })
		-- A loop path round the fountain's garden, benches on it facing in, lamps along every path.
		local loop = 96
		for _, sd in { -1, 1 } do
			table.insert(out, { n = "Path", s = "Block", u = 0, y = SINK + curb + 0.3, v = sd * loop, w = loop * 2 + 8, h = 0.4, d = 8, c = path, m = "Pavement", lod = "near" })
			table.insert(out, { n = "Path", s = "Block", u = sd * loop, y = SINK + curb + 0.3, v = 0, w = 8, h = 0.4, d = loop * 2 - 8, c = path, m = "Pavement", lod = "near" })
			for _, a in { -52, 52 } do
				bench(out, a, sd * (loop - 6), curb + 0.4, if sd < 0 then math.pi else 0)
				bench(out, sd * (loop - 6), a, curb + 0.4, if sd < 0 then -HALF_PI else HALF_PI)
			end
			for _, r in { 70, 130 } do
				prop("prop:lamp", 9, sd * r, curb + 0.4, HALF_PI)
				prop("prop:lamp", sd * r, -9, curb + 0.4, 0)
			end
		end
		-- Trees out in each corner of the lawn, between the loop and the hedge.
		local square = b.square
		for q, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			for t = 1, 3 do
				local a = 112 + 34 * hash(seed, 300 + q * 7 + t)
				local b = 20 + 120 * hash(seed, 320 + q * 7 + t)
				local tu, tv = if t % 2 == 0 then a else b, if t % 2 == 0 then b else a
				if t == 3 then
					tu, tv = 128 + 12 * hash(seed, 340 + q), 128 + 12 * hash(seed, 350 + q)
				end
				if math.abs(c[1] * tu - (KIOSK[1] + 6)) < 16 and math.abs(c[2] * tv - KIOSK[2]) < 16 then
					continue -- (the subway entrance stands here)
				end
				if square and byCaseBoard(c[1] * tu, c[2] * tv) then
					continue
				end
				prop(if hash(seed, 360 + q * 7 + t) < 0.35 then "pine@1" else "tree@1", c[1] * tu, c[2] * tv, curb + 0.4, hash(seed, 380 + q * 7 + t) * math.pi * 2, { scale = 1.1 + 0.5 * hash(seed, 390 + q * 7 + t), reach = 900 })
			end
		end
		-- A clipped hedge just inside the edging, open where the paths come in; snow on it in winter.
		local hr = LOTS - 3
		for _, sd in { -1, 1 } do
			for _, e in { -1, 1 } do
				local len = hr + 1.25 - 9
				local mid = e * (9 + len / 2)
				for _, q in { { mid, sd * hr, len, 2.5 }, { sd * hr, mid, 2.5, len - 2.5 } } do
					table.insert(out, { n = "Hedge", s = "Block", u = q[1], y = SINK + curb + 0.4 + 1.5, v = q[2], w = q[3], h = 3, d = q[4], c = "#3b5e34", m = "LeafyGrass", lod = "near", solid = true })
					if winter then
						table.insert(out, { n = "HedgeSnow", s = "Block", u = q[1], y = SINK + curb + 0.4 + 3.15, v = q[2], w = q[3] + 0.2, h = 0.5, d = q[4] + 0.2, c = "#f1f5f7", m = "Snow", lod = "near" })
					end
				end
			end
		end
		StreetKit.fountain(out, 0, 0, SINK + curb + 0.4, 18, winter, true)
		-- The season's dressing on the lawns either side of the fountain (shared/Seasonal):
		-- snowmen in winter, tulip beds in spring, harvest displays in the fall, facing the fountain.
		local lawn = SINK + curb + 0.4
		for q, c in { { 32, 32 }, { -32, -32 }, { 32, -32 }, { -32, 32 } } do
			local face = math.atan2(c[1], c[2])
			if season == "winter" and q <= 2 then
				Seasonal.snowman(out, c[1], c[2], lawn, face, seed + q)
			elseif season == "spring" then
				Seasonal.tulips(out, c[1], c[2], lawn, face + HALF_PI, 4, 10, seed + q)
			elseif season == "fall" and q >= 3 then
				Seasonal.harvest(out, c[1], c[2], lawn, face, seed + q)
			end
		end
		-- An ice cream cart (hot cocoa in winter) on the path in from the south, between its lamps.
		Vendors.cart(out, "icecream", 0, -52, SINK + curb + 0.5, -HALF_PI, winter)
		-- Trees in a ring and scattered.
		for k = 0, 13 do
			local a = k / 14 * math.pi * 2
			local r = inner * (0.55 + 0.3 * hash(seed, 200 + k))
			local tu, tv = math.cos(a) * r, math.sin(a) * r
			if math.abs(tu) < 10 or math.abs(tv) < 10 or (math.abs(tu - (KIOSK[1] + 6)) < 16 and math.abs(tv - KIOSK[2]) < 16) or (b.square and byCaseBoard(tu, tv)) or inOldTown(b, tu, tv) then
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
		-- The subway entrance.
		for _, st in stations() do
			if st.block == b then
				StreetKit.subway(out, KIOSK[1], KIOSK[2], SINK + curb + 0.4, HALF_PI, string.upper(st.name), winter)
			end
		end
		if b.square then
			-- The city's sign, at the square's corner by the highway's end, facing the way in (-v).
			local su, sv = -inner + 27.2, -inner + 27.2 -- (its ends clear of the hedges)
			table.insert(out, { n = "Sign", s = "Block", u = su, y = SINK + curb + 10, v = sv, w = 60, h = 13, d = 2, ry = math.pi / 4, c = "#1e3a5f", lod = "both", solid = true, text = Metro.NAME })
			-- Detective Quill's case board, by the path up from the subway (shared/CaseBoard).
			CaseBoard.pieces(out, SINK + curb + 0.4, winter)
		end
	end
	if not b.park and #b.lots == 1 then
		plaza(out, b.lots[1], winter, prop, b.inset, { b.u, b.v })
	end
	-- The alleys between its buildings, dressed where they open on to the street.
	for k, a in alleys(b) do
		for _, e in { -1, 1 } do
			-- (An alley along v opens on the -v / +v sides, one along u on -u / +u.)
			local side = (if a.alongV then 1 else 3) + (if e > 0 then 1 else 0)
			local lots = LOTS - b.inset[side]
			if (e < 0 and a.lo <= -lots + 10) or (e > 0 and a.hi >= lots - 10) then
				alleyMouth(out, a, e, seed * 13 + k * 2 + (if e > 0 then 1 else 0), winter, lots)
			end
		end
	end
	return out
end

-- Manhole covers by crossing (i, j), in its frame: one in each lane-free middle stretch on to the
-- next crossings in +u and +v (a little off the middle line, clear of the double yellow).
local function manholesAt(i: number, j: number): { { number } }
	local U, V = Metro.U_LINES, Metro.V_LINES
	local out = {}
	local h = hash(i * 31 + j, 404)
	-- (None in the raceway's arena: its inside streets are closed.)
	if i < #U and not Metro.closedStep(i, j, 1, 0) then
		table.insert(out, { 70 + 120 * h, if h < 0.5 then -2.6 else 2.6 })
	end
	if j < #V and not Metro.closedStep(i, j, 0, 1) then
		local g = hash(i * 31 + j, 405)
		table.insert(out, { if g < 0.5 then -2.6 else 2.6, 70 + 120 * g })
	end
	return out
end

-- A crossing of street lines U[i] and V[j], in its own frame: zebras over each street leaving it,
-- double yellow lines on to the next crossings in +u and +v, traffic lights on two corners.
-- The half-width (middle to kerb) of the street along u on V_LINES[j] beside block column i (the
-- race's boulevard is wider).
local function legHalf(i: number, j: number): number
	if j == RACE.j and i >= RACE.i0 and i <= RACE.i1 then
		return RACE.half
	end
	return KERB
end
Metro.legHalf = legHalf

-- What a crossing's light pole (at (u, v), corner c: -1 or 1) is knocked over as (client/Knocks).
function Metro.lightId(u: number, v: number, c: number): string
	return `light|{math.round(u)},{math.round(v)},{c}`
end

local function crossing(i: number, j: number, winter: boolean): { Piece }
	local out: { Piece } = {}
	local U, V = Metro.U_LINES, Metro.V_LINES
	local paint = if winter then "#dfe6ea" else "#f5f5f5"
	local lift = SINK + 0.1
	-- The street along u here: its half-width on each side of the crossing (west, east), and the
	-- wider of the two (the zebras over the avenue and the lights stand clear of it).
	local hW, hE = legHalf(i - 1, j), legHalf(i, j)
	local hV = math.max(hW, hE)
	for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local ni, nj = i + dir[1], j + dir[2]
		local highway = U[i] == 0 and j == 1 and dir[2] == -1
		if not highway and (ni < 1 or ni > #U or nj < 1 or nj > #V) then
			continue
		end
		if Metro.closedStep(i, j, dir[1], dir[2]) then
			continue
		end
		if dir[1] ~= 0 then
			-- Over the street along u (as wide as its leg: more stripes over the boulevard).
			local h = if dir[1] > 0 then hE else hW
			local m = math.floor((h - 4.4) / 3.2) / 2
			for k = -m, m do
				table.insert(out, { n = "Zebra", s = "Block", u = dir[1] * (KERB + 4), y = lift, v = k * 6.4, w = 6, h = 0.2, d = 3.4, c = paint, lod = "near", proud = 0.2 })
			end
		else
			for k = -1.5, 1.5 do
				table.insert(out, { n = "Zebra", s = "Block", u = k * 6.4, y = lift, v = dir[2] * (hV + 4), w = 3.4, h = 0.2, d = 6, c = paint, lod = "near", proud = 0.2 })
			end
		end
	end
	local run = Metro.STEP - 2 * (KERB + 8)
	local yellow = if winter then "#e8d48a" else "#fbc02d"
	if i < #U and not Metro.closedStep(i, j, 1, 0) then
		for _, off in { -0.5, 0.5 } do
			table.insert(out, { n = "Centre", s = "Block", u = Metro.STEP / 2, y = lift, v = off, w = run, h = 0.2, d = 0.4, c = yellow, lod = "near", proud = 0.2 })
		end
		if hE > KERB then
			-- The boulevard's lanes: a dashed white line each side of the double yellow.
			local lane = hE / 2
			local n = math.floor(run / 30)
			for _, side in { -1, 1 } do
				for k = 0, n - 1 do
					local a = KERB + 8 + (k + 0.5) * run / n
					table.insert(out, { n = "LaneDash", s = "Block", u = a, y = lift, v = side * lane, w = 10, h = 0.2, d = 0.45, c = paint, lod = "near", proud = 0.2 })
				end
			end
		end
	end
	if j < #V and not Metro.closedStep(i, j, 0, 1) then
		-- (Along v from here to the next crossing: clear of the street along u at each end.)
		local a0 = hV + 8
		local a1 = Metro.STEP - math.max(legHalf(i - 1, j + 1), legHalf(i, j + 1)) - 8
		for _, off in { -0.5, 0.5 } do
			table.insert(out, { n = "Centre", s = "Block", u = off, y = lift, v = (a0 + a1) / 2, w = 0.4, h = 0.2, d = a1 - a0, c = yellow, lod = "near", proud = 0.2 })
		end
	end
	-- Manhole covers in the lanes on to the next crossings (Metro.manholes).
	for _, m in manholesAt(i, j) do
		table.insert(out, { n = "Manhole", s = "Cylinder", u = m[1], y = SINK + 0.07, v = m[2], w = 0.14, h = 3.4, d = 3.4, rz = HALF_PI, c = "#3b3d40", m = "DiamondPlate", lod = "near" })
		table.insert(out, { n = "ManholeRim", s = "Cylinder", u = m[1], y = SINK + 0.05, v = m[2], w = 0.1, h = 3.9, d = 3.9, rz = HALF_PI, c = "#2a2c2e", m = "Metal", lod = "fine" })
	end
	-- (No lights inside the raceway's arena, where every street is closed.)
	local inside = Metro.closedStep(i, j, 1, 0) and Metro.closedStep(i, j, -1, 0)
	if i > 1 and j > 1 and i < #U and j < #V and not inside then
		for _, c in { { -1, -1, 0 }, { 1, 1, math.pi } } do
			-- (Its corner's block: the one on the -u side for the -u pole.)
			local from = #out
			local cu, cv = c[1] * (KERB + 3), c[2] * ((if c[1] < 0 then hW else hE) + 3)
			-- Street-name blades on the pole, reaching in over the crossing: along u the street
			-- (V_LINES[j]) that runs that way, along v the avenue (U_LINES[i]). Each is held by a
			-- clamp round the pole and a bracket out to the blade; the name reads on both faces.
			for k = 1, 2 do
				local alongU = k == 1
				local name = if alongU then Metro.STREETS[j] else Metro.AVENUES[i]
				-- Big bold names: tall blades in the game's sign font (Luckiest Guy), centred, held
				-- between the walk signal (top SINK + 10.1) and the lights' box (bottom SINK + 13.4).
				local LEN, H = 8.4, 1.25
				local reach = 0.75 + LEN / 2
				local sy = SINK + 10.9 + (k - 1) * 1.5
				local du, dv = if alongU then -c[1] else 0, if alongU then 0 else -c[2]
				-- (Turned so its long side runs out from the pole: along u unturned, along v a
				-- quarter turn.)
				local ry = if alongU then 0 else HALF_PI
				table.insert(out, {
					n = "StreetSign", s = "Block",
					u = cu + du * reach, y = sy, v = cv + dv * reach,
					w = LEN, h = H, d = 0.12, ry = ry, c = "#1d6b3c", m = "SmoothPlastic", lod = "near",
					text = name, both = true, font = "LuckiestGuy", tc = "#ffffff", ts = "#0e3a20", pad = 0.08,
				})
				for _, side in { 1, -1 } do
					table.insert(out, { n = "SignFrame", s = "Block", u = cu + du * reach, y = sy + side * (H / 2 + 0.045), v = cv + dv * reach, w = LEN + 0.1, h = 0.09, d = 0.16, ry = ry, c = "#e8e8e8", m = "SmoothPlastic", lod = "fine" })
				end
				table.insert(out, { n = "SignBracket", s = "Block", u = cu + du * 0.6, y = sy, v = cv + dv * 0.6, w = 0.5, h = H + 0.2, d = 0.22, ry = ry, c = "#263238", m = "Metal", lod = "near" })
				table.insert(out, { n = "SignClamp", s = "Cylinder", u = cu, y = sy, v = cv, w = H + 0.25, h = 1.0, d = 1.0, rz = HALF_PI, c = "#263238", m = "Metal", lod = "fine" })
			end
			table.insert(out, { n = "LightPole", s = "Cylinder", u = cu, y = SINK + 7, v = cv, w = 14, h = 0.8, d = 0.8, rz = HALF_PI, c = "#263238", m = "Metal", lod = "near", solid = true })
			table.insert(out, { n = "LightBox", s = "Block", u = cu, y = SINK + 15.5, v = cv, w = 1.6, h = 4.2, d = 1.6, ry = c[3], c = "#212121", lod = "near" })
			-- Unlit lenses: client/CityLife lights the one each way's traffic is shown.
			for _, l in { { 16.9, "#4a2a2a" }, { 15.5, "#4a422a" }, { 14.1, "#2a4a36" } } do
				for _, turn in { 0, HALF_PI } do
					table.insert(out, { n = "Signal", s = "Cylinder", u = cu, y = SINK + l[1] :: number, v = cv, w = 1.8, h = 1.1, d = 1.1, ry = turn, c = l[2], m = "Glass", lod = "near" })
				end
			end
			-- A car takes the whole pole over (client/Knocks), its lit lamps and walk signals with
			-- it (client/CityLife marks those with the same id).
			for n = from + 1, #out do
				out[n].knock = Metro.lightId(U[i], V[j], c[1])
			end
		end
	end
	return out
end

-- Every bus stop, for the buses (world space): { x, z (the shelter's middle on the furniture
-- line), y (the sidewalk's top), yaw (the way out to the street), stopX, stopZ (where a bus pulls
-- in: the parking strip, 11 from the street's middle), street (its name) }.
function Metro.shelters(): { { [string]: any } }
	local out = {}
	local half = Metro.STEP / 2
	local edge = half - SIDEWALK + 4
	local s = -edge + 14 + (SHELTER_SLOT - 1) * 28
	for _, b in blocks() do
		local side = shelterSide(b)
		if not side then
			continue
		end
		local u, v, fu, fv
		if side == 1 then
			u, v, fu, fv = s, -edge, 0, -1
		elseif side == 2 then
			u, v, fu, fv = s, edge, 0, 1
		elseif side == 3 then
			u, v, fu, fv = -edge, s, -1, 0
		else
			u, v, fu, fv = edge, s, 1, 0
		end
		local x, z = Metro.toWorld(b.u + u, b.v + v)
		local out_ = half - 11 - edge
		local sx, sz = Metro.toWorld(b.u + u + fu * out_, b.v + v + fv * out_)
		local turn = if side == 1 then 0 elseif side == 2 then math.pi elseif side == 3 then HALF_PI else -HALF_PI
		table.insert(out, { x = x, z = z, y = Metro.Y + 0.4, yaw = Metro.YAW + turn, stopX = sx, stopZ = sz, street = streetOf(b, side) })
	end
	return out
end

-- The city's car parks (shared/Garage), in the city's frame: { u, v, w, d, fu, fv } each, (fu, fv)
-- the way its entrance faces (its first street side).
function Metro.garages(): { { number } }
	local out = {}
	for _, b in blocks() do
		for _, l in b.lots do
			if l.garage then
				table.insert(out, { l.u, l.v, l.w, l.d, l.faces[1][1], l.faces[1][2] })
			end
		end
	end
	return out
end

-- Velora Metro's stations (client/Popups/Subway, server's "subway" op), in world space:
-- { name, district, x, y, z (its way in, on the plinth's front), exitX, exitZ, exitYaw (where
-- you come up: on the path in front, facing the street) }.
function Metro.stations(): { { [string]: any } }
	local out = {}
	for _, st in stations() do
		local b = st.block
		local x, z = Metro.toWorld(b.u + KIOSK[1] + 1.5, b.v + KIOSK[2])
		local ex, ez = Metro.toWorld(b.u + 2.5, b.v + KIOSK[2])
		local fx, fz = Metro.toWorld(b.u + 2.5, b.v + KIOSK[2] - 10)
		table.insert(out, { name = st.name, district = st.district, x = x, y = Metro.Y + 0.4 + 0.4 + 1.8, z = z, exitX = ex, exitZ = ez, exitY = Metro.Y + 0.9, exitYaw = math.atan2(-(fx - ex), -(fz - ez)) })
	end
	return out
end

-- Every manhole cover in the city's streets, in world space: { x, y (the street's top), z }.
function Metro.manholes(): { { number } }
	local out = {}
	local U, V = Metro.U_LINES, Metro.V_LINES
	for i = 1, #U do
		for j = 1, #V do
			for _, m in manholesAt(i, j) do
				local x, z = Metro.toWorld(U[i] + m[1], V[j] + m[2])
				table.insert(out, { x, Metro.Y, z })
			end
		end
	end
	return out
end

-- A wide lot's small street trimmings (what's in its shop windows, its signs' brackets, door mats)
-- in parts of their own along its street sides, CELL studs or so each. client/Farmland builds such
-- trimmings only near their spot's middle, and a wide lot's is so far in that its corner windows
-- stood empty however close you came (Kegan's corner shopfronts, 2027-01-01).
local CELL = 100
local lastLot: Lot?, lastWinter: boolean?, lastMade: { Piece }? = nil, nil, nil
-- The parts' middles from the lot's; none on a small lot.
local function trimCells(l: Lot): { { number } }
	local out: { { number } } = {}
	if l.garage or math.max(l.w, l.d) < 140 then
		return out
	end
	local nu, nv = math.max(2, math.floor(l.w / CELL + 0.5)), math.max(2, math.floor(l.d / CELL + 0.5))
	for a = 1, nu do
		for b = 1, nv do
			local street = false
			for _, f in l.faces do
				street = street or (f[1] == -1 and a == 1) or (f[1] == 1 and a == nu) or (f[2] == -1 and b == 1) or (f[2] == 1 and b == nv)
			end
			if street then
				table.insert(out, { (a - 0.5) * l.w / nu - l.w / 2, (b - 0.5) * l.d / nv - l.d / 2 })
			end
		end
	end
	return out
end
-- One part's pieces (from its own middle), or with cell 0 all that's in none.
local function trimmed(l: Lot, cells: { { number } }, pieces: { Piece }, cell: number): { Piece }
	local out: { Piece } = {}
	for _, p in pieces do
		local at = 0
		if p.lod == "fine" and p.y < SINK + Metro.BASE + 4 and p.u and p.v then
			local near = math.huge
			for k, c in cells do
				local d = math.max(math.abs(p.u - c[1]), math.abs(p.v - c[2]))
				if d < near then
					at, near = k, d
				end
			end
		end
		if at == cell then
			if cell > 0 then
				p = table.clone(p)
				p.u -= cells[cell][1]
				p.v -= cells[cell][2]
			end
			table.insert(out, p)
		end
	end
	return out
end

-- Every detail spot in the city. season: Catalog.SEASON.
-- lazy: each spot carries make() instead of its pieces, building them afresh each time it's
-- called (the same pieces every time: they follow only the lot's seed). The whole city's pieces are
-- ~340k tables, over 200 MB of Lua memory; client/Farmland holds a block's only while building it.
function Metro.spots(season: string?, lazy: boolean?): { Spot }
	local winter = season == "winter"
	local out: { Spot } = {}
	local function add(u: number, v: number, make: () -> { Piece }, tall: number, known: { Piece }?)
		local x, z = Metro.toWorld(u, v)
		local spot: Spot = { x = x, y = Metro.Y, z = z, yaw = Metro.YAW, tall = tall }
		if lazy then
			spot.make = make
		else
			spot.pieces = known or make()
		end
		table.insert(out, spot)
	end
	local U, V = Metro.U_LINES, Metro.V_LINES
	for i = 1, #U do
		for j = 1, #V do
			local c = crossing(i, j, winter)
			if #c > 0 then
				add(U[i], V[j], function()
					return crossing(i, j, winter)
				end, 0, c)
			end
		end
	end
	for _, b in blocks() do
		if b.arena then
			-- (The raceway draws its own: client/Raceway.)
			continue
		end
		add(b.u, b.v, function()
			return furniture(b, winter, nil, season)
		end, 0)
		if Metro.LANDMARKS[`{U[b.i]},{b.j}`] == "harbour" then
			out[#out].wide = true
		end
		for _, l in b.lots do
			-- A low street's shop buildings (masses marked [7]: rowBuilding) go in a spot of their own.
			local hasRows = false
			for _, m in masses(l) do
				if m[7] then
					hasRows = true
				end
			end
			local rows: { Piece } = {}
			local main = if lazy then nil else building(l, winter, rows)
			local cells = trimCells(l)
			-- (A lot split so is made once for all its parts, while they're asked for one after another.)
			local function part(cell: number): { Piece }
				local made = main
				if not made then
					if lastLot ~= l or lastWinter ~= winter then
						lastLot, lastWinter, lastMade = l, winter, building(l, winter, {})
					end
					made = lastMade
				end
				return trimmed(l, cells, made :: { Piece }, cell)
			end
			if #cells == 0 then
				add(l.u, l.v, function()
					return building(l, winter, {})
				end, l.h, main)
			else
				add(l.u, l.v, function()
					return part(0)
				end, l.h, if main then part(0) else nil)
			end
			-- (Its solid street floor shows from anywhere: the towers stand on it.)
			out[#out].far = true
			out[#out].lot = l.seed
			for k, c in cells do
				add(l.u + c[1], l.v + c[2], function()
					return part(k)
				end, 0, if main then part(k) else nil)
				out[#out].lot = l.seed -- (whose parts they are: tools/check/cityfit.mjs)
			end
			-- A low street's shop buildings: their plain shapes from a good way off (client/Farmland
			-- ROW_MID), so the street seen from a roof is the one walked down.
			if hasRows then
				add(l.u, l.v, function()
					local r: { Piece } = {}
					building(l, winter, r)
					return r
				end, l.h, if lazy then nil else rows)
				out[#out].rows = true
			end
		end
	end
	return out
end

-- ---- The city's outer side ---------------------------------------------------------------------
-- The outer streets' far side (toward the suburbs) has a sidewalk like every block's: kerb, strip
-- (lamps and trees), paving to the city ground's edge, then a low granite edging onto the suburbs'
-- verge (shared/MetroEdge). It stops at the gates' streets and the highway.
-- Each side: { line (the outer street's middle), out sign, along u?, from, to (along) }.
local RIM_SIDES = {
	{ Metro.V0, -1, true, Metro.U0 - Metro.EDGE, Metro.U1 + Metro.EDGE },
	{ Metro.V1, 1, true, Metro.U0 - Metro.EDGE, Metro.U1 + Metro.EDGE },
	{ Metro.U0, -1, false, Metro.V0 - Metro.EDGE, Metro.V1 + Metro.EDGE },
	{ Metro.U1, 1, false, Metro.V0 - Metro.EDGE, Metro.V1 + Metro.EDGE },
}
-- A side's stretches between its openings (the gates' streets, the highway): { a0, a1 } along it.
local function rimStretches(si: number, pad: number): { { number } }
	local sd = RIM_SIDES[si]
	local cuts = {}
	for _, g in Metro.GATES do
		local alongU = g[3] == 0
		local out = if alongU then g[4] else g[3]
		local line = if alongU then (if out < 0 then Metro.V0 else Metro.V1) else (if out < 0 then Metro.U0 else Metro.U1)
		if alongU == sd[3] and line == sd[1] then
			table.insert(cuts, if alongU then g[1] else g[2])
		end
	end
	local half = { }
	for _, c in cuts do
		table.insert(half, { c - Metro.GATE_HALF - pad, c + Metro.GATE_HALF + pad })
	end
	if si == 1 then
		table.insert(half, { -Metro.HIGHWAY_HALF - 2 - pad, Metro.HIGHWAY_HALF + 2 + pad })
	end
	table.sort(half, function(a, b)
		return a[1] < b[1]
	end)
	local out, at = {}, sd[4]
	for _, h in half do
		if h[1] > at then
			table.insert(out, { at, h[1] })
		end
		at = math.max(at, h[2])
	end
	if sd[5] > at then
		table.insert(out, { at, sd[5] })
	end
	return out
end
Metro.RIM_SIDES = RIM_SIDES
Metro.rimStretches = rimStretches

-- The game's own models along the streets and in the parks (client/CityProps), in world space:
-- { name, x, y (its foot), z, yaw, seed, scale, reach }.
function Metro.props(): { { [string]: any } }
	local list: { Prop } = {}
	for _, b in blocks() do
		if not b.arena then
			furniture(b, false, list)
		end
		for _, l in b.lots do
			if l.garage then
				for _, c in Garage.cars(l.w, l.d, l.faces[1], l.seed) do
					table.insert(list, { name = "car", u = l.u + c[1], v = l.v + c[2], y = 0.4 + c[3], turn = c[4], seed = c[5], scale = 1, reach = 320 })
				end
			end
		end
	end
	-- Along the outer streets' far sidewalk (see RIM_SIDES): a lamp every third slot, street trees
	-- in grates between, now and then a bin or a hydrant.
	for si, sd in RIM_SIDES do
		for _, st in rimStretches(si, 10) do
			local k = 0
			-- (From past the side streets' corners, on the strip, every 28 studs.)
			local a = math.max(st[1], (if sd[3] then Metro.U0 else Metro.V0) + KERB + 16) + 6
			local last = math.min(st[2], (if sd[3] then Metro.U1 else Metro.V1) - KERB - 16) - 6
			while a <= last do
				k += 1
				local off = sd[1] + sd[2] * (SIDEWALK - 4)
				local u, v = if sd[3] then a else off, if sd[3] then off else a
				-- (Facing the street: back toward the city.)
				local toStreet = if sd[3] then (if sd[2] < 0 then math.pi else 0) else (if sd[2] < 0 then -HALF_PI else HALF_PI)
				local seed = si * 7919 + math.floor(a)
				-- (Not where a side street meets the outer one, across from its mouth.)
				local mouth = math.huge
				for _, l in if sd[3] then Metro.U_LINES else Metro.V_LINES do
					mouth = math.min(mouth, math.abs(a - l))
				end
				if mouth < KERB + 6 then
					a += 28
					continue
				end
				if k % 3 == 1 then
					table.insert(list, { name = "prop:lamp", u = u, v = v, y = SINK + CURB, turn = toStreet, seed = seed, scale = 1, reach = 320 })
				elseif hash(seed, 41) < 0.78 then
					table.insert(list, { name = if hash(seed, 42) < 0.25 then "pine@1" else "tree@1", u = u, v = v, y = SINK + CURB, turn = hash(seed, 43) * math.pi * 2, seed = seed, scale = 0.9 + 0.35 * hash(seed, 44), reach = 700 })
				else
					local r = hash(seed, 45)
					table.insert(list, { name = if r < 0.5 then "prop:bin" else "prop:hydrant", u = u, v = v, y = SINK + CURB, turn = toStreet, seed = seed, scale = 1, reach = 320 })
				end
				a += 28
			end
		end
	end
	local out = {}
	for _, q in list do
		local x, z = Metro.toWorld(q.u, q.v)
		table.insert(out, { name = q.name, x = x, y = Metro.Y + q.y, z = z, yaw = Metro.YAW + q.turn, seed = q.seed, scale = q.scale, reach = q.reach, knock = q.knock, light = q.light })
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
	-- The ground: asphalt (every road's, shared/RoadLook), in tiles of at most 2,000 studs.
	local u0, u1 = Metro.U0 - Metro.EDGE, Metro.U1 + Metro.EDGE
	local v0, v1 = Metro.V0 - Metro.EDGE, Metro.V1 + Metro.EDGE
	local nu, nv = math.ceil((u1 - u0) / 2000), math.ceil((v1 - v0) / 2000)
	local su, sv = (u1 - u0) / nu, (v1 - v0) / nv
	-- (Open over the harbour's basin, shared/Harbour, which has its water and walls below, and
	-- over the Velora Museum's Spinning Floor, whose drop goes down under the street: shared/
	-- Museum.HOLE.)
	local holes = { Metro.harbourBasin() }
	do
		local mh = Museum.HOLE
		table.insert(holes, { u0 = Museum.BU + mh[1], u1 = Museum.BU + mh[2], v0 = Museum.BV + mh[3], v1 = Museum.BV + mh[4] })
	end
	for a = 0, nu - 1 do
		for b = 0, nv - 1 do
			local t0, t1, s0, s1 = u0 + a * su, u0 + (a + 1) * su, v0 + b * sv, v0 + (b + 1) * sv
			local rects = { { t0, t1, s0, s1 } }
			for _, H in holes do
				local cut = {}
				for _, r in rects do
					local r0, r1, q0, q1 = r[1], r[2], r[3], r[4]
					if H.u0 < r1 and H.u1 > r0 and H.v0 < q1 and H.v1 > q0 then
						local h0, h1, k0, k1 = math.max(H.u0, r0), math.min(H.u1, r1), math.max(H.v0, q0), math.min(H.v1, q1)
						table.insert(cut, { r0, h0, q0, q1 })
						table.insert(cut, { h1, r1, q0, q1 })
						table.insert(cut, { h0, h1, q0, k0 })
						table.insert(cut, { h0, h1, k1, q1 })
					else
						table.insert(cut, r)
					end
				end
				rects = cut
			end
			for _, r in rects do
				if r[2] - r[1] > 0.01 and r[4] - r[3] > 0.01 then
					put({ n = "Street", s = "Block", y = Metro.Y - 2, w = r[2] - r[1], h = 4, d = r[4] - r[3], c = RoadLook.HEX, m = RoadLook.MATERIAL, road = true, solid = true }, (r[1] + r[2]) / 2, (r[3] + r[4]) / 2)
				end
			end
		end
	end
	-- The harbour's water, its bed and quay walls (in the city's ground's hole).
	do
		local hu, hv = Metro.harbourBlock()
		for _, p in Harbour.fixed(winter) do
			local pu, pv = hu + p.u, hv + p.v
			p.u, p.v = nil, nil
			p.y = Metro.Y - SINK + p.y
			put(p, pu, pv)
		end
	end
	-- The outer streets' far sidewalk (see RIM_SIDES), its bands side by side out from the kerb.
	do
		local pv = PAVING.mixed
		local function look(t: { string }): (string, string)
			return if winter then t[2] else t[1], t[3]
		end
		local kc, km = look(pv.kerb)
		local sc, sm = look(pv.strip)
		local pc, pm = look(pv.paving)
		local bands = {
			{ "Kerb", KERB, KERB + 1.2, CURB, kc, km },
			{ "Bricks", KERB + 1.2, KERB + 7.5, CURB, sc, sm },
			{ "Paving", KERB + 7.5, Metro.EDGE - 0.8, CURB, pc, pm },
			{ "Edging", Metro.EDGE - 0.8, Metro.EDGE, CURB + 0.5, if winter then "#c2c5c7" else "#a8a39b", "Concrete" },
		}
		for si, sd in RIM_SIDES do
			for _, st in rimStretches(si, 0) do
				local a0, a1 = st[1], st[2]
				-- (Not across the side streets' own sidewalks at the corners: those run on out.)
				-- The sides along u own the four corner squares: the others stop at their kerb,
				-- so no corner is laid twice (it flickered).
				if not sd[3] then
					a0, a1 = math.max(a0, Metro.V0 - KERB), math.min(a1, Metro.V1 + KERB)
				end
				local len = a1 - a0
				local n = math.ceil(len / 2000)
				for k = 0, n - 1 do
					local b0 = a0 + len * k / n
					local b1 = a0 + len * (k + 1) / n
					for _, bd in bands do
						local mid = sd[1] + sd[2] * (bd[2] + bd[3]) / 2
						local wide = bd[3] - bd[2]
						local p = { n = bd[1], s = "Block", y = Metro.Y + SINK + bd[4] / 2, w = if sd[3] then b1 - b0 else wide, h = bd[4], d = if sd[3] then wide else b1 - b0, c = bd[5], m = bd[6], solid = true }
						if sd[3] then
							put(p, (b0 + b1) / 2, mid)
						else
							put(p, mid, (b0 + b1) / 2)
						end
					end
				end
			end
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
	-- Each side's wall, broken at the highway and at the gates out to the suburbs.
	local G = Metro.GATE_HALF
	local function side(ua: number, va: number, ub: number, vb: number, cuts: { number })
		-- cuts: each opening's two ends, in pairs; the wall runs between the openings.
		local alongU = math.abs(ub - ua) > math.abs(vb - va)
		table.sort(cuts)
		local ends = { if alongU then ua else va }
		for _, c in cuts do
			table.insert(ends, c)
		end
		table.insert(ends, if alongU then ub else vb)
		for k = 1, #ends - 1, 2 do
			local a, b = ends[k], ends[k + 1]
			if b - a > 0.5 then
				if alongU then
					wall(a, va, b, vb)
				else
					wall(ua, a, ub, b)
				end
			end
		end
	end
	local cuts: { [string]: { number } } = { front = { -Metro.HIGHWAY_HALF, Metro.HIGHWAY_HALF }, back = {}, left = {}, right = {} }
	for _, g in Metro.GATES do
		local key = if g[4] < 0 then "front" elseif g[4] > 0 then "back" elseif g[3] < 0 then "left" else "right"
		local at = if g[3] == 0 then g[1] else g[2]
		table.insert(cuts[key], at - G)
		table.insert(cuts[key], at + G)
	end
	side(u0, v0, u1, v0, cuts.front)
	side(u0, v1, u1, v1, cuts.back)
	side(u0, v0, u0, v1, cuts.left)
	side(u1, v0, u1, v1, cuts.right)
	-- The highway: a deck from Highvale to the city's first street, rising gently, on pillars.
	local SEG = 30
	-- (Its pieces run 0.3 past their ends: the last one just touches the city's ground, not over it.)
	local from, to = Metro.HIGHWAY_FROM, Metro.V0 - Metro.EDGE - 0.3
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
		put({ n = "Deck", s = "Block", y = dy, w = Metro.HIGHWAY_HALF * 2, h = 2, d = len + 0.6, rx = rx, c = RoadLook.HEX, m = RoadLook.MATERIAL, road = true, solid = true }, 0, dv)
		local lv, ly = along(0.06)
		put({ n = "Dash", s = "Block", y = ly, w = 0.5, h = 0.1, d = 12, rx = rx, c = paint }, 0, lv)
		-- (Past EXIT_FROM its sides are open: the slip roads off to the suburbs and the roadside stop.)
		local open = a > Metro.EXIT_FROM - 0.01
		for _, side in { -1, 1 } do
			if not open then
				local rv, ry = along(1.3)
				put({ n = "Barrier", s = "Block", y = ry, w = 1.4, h = 2.6, d = len + 0.6, rx = rx, c = "#cfcfcf", m = "Concrete", solid = true }, side * (Metro.HIGHWAY_HALF - 0.7), rv)
				local hv, hy = along(30)
				put({ n = "Edge", s = "Block", y = hy, w = 2, h = 60, d = len + 0.6, rx = rx, c = "#808080", solid = true, hidden = true }, side * (Metro.HIGHWAY_HALF - 0.5), hv)
			end
			put({ n = "Line", s = "Block", y = ly, w = 0.5, h = 0.1, d = len, rx = rx, c = paint }, side * (Metro.KERB - 1), lv)
		end
		if k % 4 == 2 then
			-- Pillars down into the land, and a lamp over one side.
			for _, side in { -1, 1 } do
				put({ n = "Pillar", s = "Block", y = (my - 2 + -40) / 2, w = 4, h = my - 2 + 40, d = 4, c = "#b0b0b0", m = "Concrete", solid = true }, side * 12, mid)
			end
			local side = if k % 8 == 2 then 1 else -1
			put({ n = "LampPost", s = "Block", y = my + 9, w = 0.8, h = 18, d = 0.8, c = "#37474f", m = "Metal", solid = true }, side * (Metro.HIGHWAY_HALF - 1.2), mid)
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
	-- (Each board hangs straight under its beam on two short brackets.)
	local function board(name: string, text: string, u: number, v: number, foot: number, w: number, h: number, beam: number, pad: number?)
		put({ n = name, s = "Block", y = foot + h / 2, w = w, h = h, d = 0.6, c = "#1b5e20", text = text, pad = pad }, u, v)
		for _, k in { -1, 1 } do
			put({ n = "SignHanger", s = "Block", y = (foot + h + beam) / 2, w = 0.5, h = beam - foot - h + 0.2, d = 0.4, c = "#546e7a", m = "Metal" }, u + k * w * 0.32, v)
		end
	end
	board("CitySign", Metro.NAME, 0, gv, gy + 15, 34, 7, gy + 22.8)
	-- And one before the slip roads, a board over each side: the suburbs are off to the sides.
	local ev = Metro.EXIT_FROM - 70
	local ey = Metro.highwayY(ev)
	for _, side in { -1, 1 } do
		put({ n = "GantryLeg", s = "Block", y = ey + 12, w = 1.6, h = 24, d = 1.6, c = "#78909c", m = "Metal", solid = true }, side * (Metro.HIGHWAY_HALF - 2.2), ev)
		-- (The two boards fill the room between the legs: a stud clear of each leg and of each other.)
		local room = (Metro.HIGHWAY_HALF - 2.2 - 0.8) * 2
		local w = (room - 3) / 2
		board("ExitSign", "SUBURBS\nEXIT", side * (w + 1) / 2, ev, ey + 16, w, 6, ey + 22.8, 0.05)
	end
	put({ n = "Gantry", s = "Block", y = ey + 23.5, w = Metro.HIGHWAY_HALF * 2 - 2, h = 1.4, d = 1.4, c = "#78909c", m = "Metal" }, 0, ev)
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

-- Every block, for the Warp menu's map picture (tools/worldmap): { i, j, u, v, park, arena,
-- district, lots = { { u, v, w (along u), d (along v), h, hex } } }.
function Metro.mapBlocks(): { { [string]: any } }
	local out = {}
	for _, b in blocks() do
		local lots = {}
		for _, l in b.lots do
			table.insert(lots, { u = l.u, v = l.v, w = l.w, d = l.d, h = l.h, hex = l.hex })
		end
		table.insert(out, { i = b.i, j = b.j, u = b.u, v = b.v, park = b.park, arena = b.arena, district = b.district, lots = lots })
	end
	return out
end

-- The park blocks (the square among them), for the people walking the city (shared/CityStreets):
-- { i, j } each, the block between U_LINES[i], U_LINES[i + 1] and V_LINES[j], V_LINES[j + 1].
function Metro.parks(): { { number } }
	local out = {}
	for _, b in blocks() do
		if b.park then
			table.insert(out, { b.i, b.j })
		end
	end
	return out
end

-- The towers over Velora's lobbies, for the lifts (client/Lifts): { unit (as Metro.units gives
-- it), yaw, base (world y of its first storey), top (its roof's), segs { y0, y1, x, z, w, d }
-- (world: the tallest mass and the ones under it that it stands on, from the first storey up) }.
function Metro.lobbies(): { { [string]: any } }
	local out = {}
	for _, b in blocks() do
		for _, l in b.lots do
			if not l.lobby then
				continue
			end
			-- The tallest mass (not a spire) and those under its middle.
			local list = masses(l)
			local top: { number }? = nil
			for _, m in list do
				if m[3] >= 12 and (not top or m[1] + m[2] > top[1] + top[2]) then
					top = m
				end
			end
			if not top then
				continue
			end
			local t = top :: { number }
			local chain = {}
			for _, m in list do
				if m[3] >= 12 and m[1] < t[1] + t[2] and math.abs(t[5] - m[5]) <= m[3] / 2 and math.abs(t[6] - m[6]) <= m[4] / 2 then
					table.insert(chain, m)
				end
			end
			table.sort(chain, function(a, c)
				return a[1] < c[1]
			end)
			local segs = {}
			for _, m in chain do
				local y0, y1 = math.max(m[1], Metro.BASE), m[1] + m[2]
				if y1 - y0 > 4 then
					local x, z = Metro.toWorld(l.u + m[5], l.v + m[6])
					table.insert(segs, { Metro.Y + y0, Metro.Y + y1, x, z, m[3], m[4] })
				end
			end
			if #segs == 0 then
				continue
			end
			-- (Its roof's plant rooms, in the world: building()'s, on the same tallest mass.)
			local plants = {}
			if not l.row then
				for _, p in roofPlants(l, t) do
					local px, pz = Metro.toWorld(l.u + p[1], l.v + p[2])
					table.insert(plants, { px, pz })
				end
			end
			local x, z = Metro.toWorld(l.u, l.v)
			for _, u in Storefront.world(l, x, z, Metro.YAW, Metro.Y + 0.4) do
				if u.kind == "lobby" then
					table.insert(out, { unit = u, yaw = Metro.YAW, base = segs[1][1], top = segs[#segs][2], segs = segs, plants = plants })
				end
			end
		end
	end
	return out
end

-- ---- Flats over the shops -----------------------------------------------------------------------
-- About one in FLAT_EVERY of the low streets' shops has its flat over it to rent or buy (the homes
-- in shared/Homes: a ring hovers in front of its window and a pad on the sidewalk opens its card,
-- client/HomeRings). Which kind of flat follows the shop under it: over a cafe a cafe studio, over
-- a market shop a warehouse flat, over a neon or diner front a neon studio, over a boutique a duplex
-- (two storeys or more), in Old Town over a brick, timber or stone front a townhouse (three or
-- more), else a loft.
local FLAT_EVERY = 6
Metro.FLAT_EVERY = FLAT_EVERY
-- (Since 2026-12-21 the flats over cafes, market shops, neon fronts, boutiques and Old Town shops
-- are about twice as wide (shared/Homes.TIERS): only shops at least { width } wide get one, one
-- in { every } of those, so there are about as many as before. A shop's width is its flat's + 4.)
local FLAT_WIDE: { [string]: { number } } = {
	cafe = { 44, 2 },
	market = { 48, 2 },
	neon = { 44, 3 },
	duplex = { 60, 1 },
	townhouse = { 64, 1 },
}
Metro.FLAT_WIDE = FLAT_WIDE
function flatTier(u: any, n: number, district: string?): string?
	local style = Storefront.style(u.kind, u.seed, u.district)
	local tier = "loft"
	if style == "cafe" then
		tier = "cafe"
	elseif style == "market" then
		tier = "market"
	elseif style == "neon" or style == "diner" then
		tier = "neon"
	elseif style == "boutique" and n >= 2 then
		tier = "duplex"
	elseif district == "old" and (style == "brick" or style == "timber" or style == "stone") and n >= 3 then
		tier = "townhouse"
	end
	local wide = FLAT_WIDE[tier]
	if hash(u.seed, 700) >= 1 / (if wide then wide[2] else FLAT_EVERY) or (wide and u.w < wide[1]) then
		return nil
	end
	return tier
end

local FLATS: { { [string]: any } }? = nil

-- Is the pad at (pu, pv) (city frame) at least 4 studs clear of every street thing round it (lamps,
-- bins, benches, planters, shelters, trees, parked cars) and of the kerb?
local function padClear(b: Block, pu: number, pv: number, nearby: { { number } }): boolean
	local half = Metro.STEP / 2
	local du, dv = math.abs(pu - b.u), math.abs(pv - b.v)
	if math.max(du, dv) > KERBS - 4 - 2 then
		return false
	end
	for _, q in nearby do
		local ex = math.max(0, math.abs(pu - q[1]) - q[3])
		local ez = math.max(0, math.abs(pv - q[2]) - q[4])
		if ex * ex + ez * ez < 6 * 6 then
			return false
		end
	end
	return half > 0
end

-- Every flat over a shop: { id, key (its shop's: "m:<seed>"), tier, storeys (of flats over the
-- shop), ring = { x, y, z } (in front of its first-floor window), door = { x, y, z } (the pad on
-- the sidewalk), room = { x, y, z (its floor's middle), w (along the window), d (in from it), yaw
-- (its -Z looks out of the window) }, shop = { name, kind } }.
function Metro.flats(): { { [string]: any } }
	if FLATS then
		return FLATS
	end
	local out = {}
	local D = Storefront.DEPTH
	local props = Metro.props()
	local shelters = Metro.shelters()
	for _, b in blocks() do
		local nearby: { { number } }? = nil
		for _, l in b.lots do
			if not l.row or not l.storeys then
				continue
			end
			for k, u in Storefront.units(l) do
				local n = l.storeys[k]
				if not n or u.kind == "lobby" then
					continue
				end
				local tier = flatTier(u, n, l.district)
				if not tier then
					continue
				end
				-- What's on the sidewalk round this block (once per block): street furniture pieces
				-- standing up off the paving, the props (lamps, trees, cars), the bus shelters.
				if not nearby then
					local list: { { number } } = {}
					for _, p in furniture(b, false, nil) do
						if p.y - p.h / 2 > SINK + 0.6 or p.h > 1.2 then
							local r = math.max(p.w, p.d) / 2
							table.insert(list, { b.u + p.u, b.v + p.v, r, r })
						end
					end
					for _, p in props do
						local pu, pv = Metro.toCity(p.x, p.z)
						if math.abs(pu - b.u) < Metro.STEP and math.abs(pv - b.v) < Metro.STEP then
							table.insert(list, { pu, pv, 2, 2 })
						end
					end
					for _, sh in shelters do
						local su, sv = Metro.toCity(sh.x, sh.z)
						table.insert(list, { su, sv, 8, 8 })
					end
					nearby = list
				end
				-- The shop's front in the city's frame: its middle, out and along.
				local fu, fv = u.face[1], u.face[2]
				local au, av = math.cos(u.theta), -math.sin(u.theta)
				local cu, cv = l.u + u.front[1], l.v + u.front[2]
				-- The pad: to one side of the shop's door, out on the sidewalk, clear of everything.
				local pu, pv
				for _, side in { 1, -1 } do
					local a = side * (u.w / 2 - 4)
					local tu, tv = cu + au * a + fu * 4.5, cv + av * a + fv * 4.5
					if math.abs(a) >= 6 and padClear(b, tu, tv, nearby :: { { number } }) then
						pu, pv = tu, tv
						break
					end
				end
				if not pu then
					continue
				end
				local yaw = Metro.YAW + u.theta
				local rx, rz = Metro.toWorld(cu + fu * 3, cv + fv * 3)
				local dx, dz = Metro.toWorld(pu, pv)
				local mx, mz = Metro.toWorld(cu - fu * D / 2, cv - fv * D / 2)
				local key = `m:{u.seed}`
				table.insert(out, {
					id = key .. ":F",
					key = key,
					tier = tier,
					storeys = n,
					ring = { x = rx, y = Metro.Y + Metro.BASE + STOREY / 2, z = rz },
					door = { x = dx, y = Metro.Y + 0.4, z = dz },
					room = { x = mx, y = Metro.Y + Metro.BASE, z = mz, w = u.w - 2, d = D - 2, yaw = yaw },
					shop = { name = Storefront.name(u.kind, u.seed, u.nth), kind = u.kind },
				})
			end
		end
	end
	FLATS = out
	return out
end

return Metro
