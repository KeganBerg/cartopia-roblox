--!strict
--!native
-- Meridian's outskirts: the land round Meridian City and along its highway in from Downtown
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
-- Nobody walks or drives out here (the city's and highway's invisible walls stop them), so there
-- are no roads to drive: the street is Terrain asphalt to look at. Plain arithmetic, so the tests
-- and preview tools can use it:
--   MetroEdge.inside(x, z)        the Terrain's ground here is this module's (server/Landscape)
--   MetroEdge.sample(x, z)        the ground's height (and facts for its material)
--   MetroEdge.material(...)       what the ground's top is made of
--   MetroEdge.trees(season)       the hills' forest, in shared/Landscape.trees' shape (server-built)
--   MetroEdge.props()             houses, shops, yard trees, mailboxes, lamps (client/CityProps)
--   MetroEdge.lots()              every building's footprint (far copies, tests)

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local Metro = shared("Metro")

local MetroEdge = {}

MetroEdge.OUT = 1300 -- how far past the city's ground the outskirts reach (the far land's past it)
MetroEdge.Y = Metro.Y - 0.5 -- the suburbs' level, just under the city's streets
MetroEdge.STREET = 150 -- the suburb street's middle, out from the city's ground
MetroEdge.STREET_HALF = 11 -- its asphalt each side of the middle
MetroEdge.WALK = 16 -- its sidewalks reach this far from the middle
MetroEdge.GAP = 130 -- the street stops this far each side of the highway (a turning circle)
MetroEdge.EDGE_Y = -3 -- the ground at the world's edge (shared/Landscape's EDGE_Y)
MetroEdge.RIM_Y = -22 -- the ground at the rim, just over the far land pressed down under it (-30)
MetroEdge.HILLS = 250 -- the hills start rising this far from the city's ground (and past the shops)
MetroEdge.SHOPS_FROM = 8950 -- the first shop's near end (along the highway, past the world's edge)
MetroEdge.SHOPS_U = 150 -- the roadside shops' fronts' line, each side of the highway's middle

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

-- How far (u, v) is from the suburb street's middle: a loop STREET out from the city's ground,
-- round at the corners, open across the highway's valley in front.
local function streetDist(u: number, v: number, d: number): number
	local across = math.abs(d - S)
	if v < V0 and u > U0 and u < U1 and math.abs(u) < MetroEdge.GAP then
		-- In front, the gap the highway comes through: the street's two ends.
		return math.sqrt((MetroEdge.GAP - math.abs(u)) ^ 2 + across * across)
	end
	return across
end

-- ---- Lots (houses and shops) ------------------------------------------------------------------

-- The buildings' footprints round their origin (studs, as Catalog draws them: front toward +z),
-- and their tops. tests/metroedge.luau checks them against Catalog.
local KINDS: { [string]: { number } } = {
	-- x0, x1, z0, z1, top
	house = { -11.5, 11.5, -11.5, 12.0, 17.5 },
	cottage = { -9.5, 9.5, -12.0, 12.6, 16.2 },
	bungalow = { -10.8, 15.9, -12.3, 10.2, 11.3 },
	duplex = { -15.9, 15.9, -17.4, 10.5, 20.0 },
	townhouse = { -10.1, 16.1, -10.5, 13.3, 24.7 },
	victorian = { -10.0, 16.1, -14.1, 12.8, 33.9 },
	cabin = { -9.5, 9.5, -11.0, 10.1, 14.3 },
	mansion = { -19.6, 23.0, -29.4, 26.0, 33.0 },
	gas = { -25.5, 19.4, -19.2, 19.2, 20.2 },
	diner = { -25.1, 25.1, -26.1, 25.4, 23.2 },
	motel = { -25.1, 25.1, -26.1, 25.4, 23.2 },
	burger = { -16.3, 16.3, -17.3, 17.8, 22.1 },
	market = { -19.7, 19.7, -20.9, 21.6, 21.9 },
	tires = { -16.3, 16.3, -17.3, 17.8, 23.4 },
	coffee = { -10.4, 10.4, -10.5, 13.7, 21.8 },
	pizza = { -16.3, 16.3, -17.3, 17.8, 21.2 },
}
MetroEdge.KINDS = KINDS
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
	gas = { 15.3, -6.5, 7.5, 6.0, 11.0 },
	diner = { 0.0, -1.0, 32.8, 14.4, 15.0 },
	motel = { 0.0, -1.0, 32.8, 14.4, 15.0 },
	burger = { 0.0, -1.0, 16.4, 14.4, 13.0 },
	market = { 0.0, -3.0, 35.0, 13.0, 14.5 },
	tires = { 0.0, -1.0, 16.4, 14.4, 13.0 },
	coffee = { 0.0, -1.5, 15.0, 12.5, 12.5 },
	pizza = { 0.0, -1.0, 16.4, 14.4, 13.0 },
}
local HOMES = { "house", "cottage", "bungalow", "duplex", "townhouse", "victorian", "cabin", "house", "cottage", "bungalow" }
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
}

local lotList: { Lot }? = nil

-- Every house and shop, worked out once.
function MetroEdge.lots(): { Lot }
	if lotList then
		return lotList
	end
	local out: { Lot } = {}
	local function place(kind: string, u: number, v: number, fu: number, fv: number, shop: boolean, seed: number)
		local k = KINDS[kind]
		-- The origin goes where the footprint's middle should be, less the model's own offset.
		local x, z = Metro.toWorld(u, v)
		local wx, wz = dirWorld(fu, fv)
		local yaw = math.atan2(wx, wz)
		table.insert(out, {
			name = `{kind}@1`,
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
			local t = 30
			while t < len - 30 do
				seed += 1
				local pick = hash(si * 7 + row, seed, 401)
				local kind = HOMES[math.floor(pick * #HOMES) + 1]
				if not inner and hash(si, seed, 402) < 0.08 then
					kind = "mansion"
				end
				local k = KINDS[kind]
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
				local fu, fv = if inner then nu else -nu, if inner then nv else -nv
				place(kind, u, v, fu, fv, false, seed)
			end
		end
	end
	-- The roadside shops: a row each side of the highway, fronts to it, their forecourts between.
	for _, side in { -1, 1 } do
		local list = SHOPS[if side < 0 then 1 else 2]
		local v = MetroEdge.SHOPS_FROM
		for i, kind in list do
			local k = KINDS[kind]
			local half = math.max(-k[1], k[2])
			local mid = v + half
			v = mid + half + 16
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

-- In a lot's paved part (a shop's forecourt, a house's driveway) at (u, v)?
local function paved(u: number, v: number): boolean
	for _, l in lotsNear(u, v) do
		-- (a: along the street, b: out of the lot's front)
		local du, dv = u - l.u, v - l.v
		local a = du * l.fv - dv * l.fu
		local b = du * l.fu + dv * l.fv
		if l.shop then
			-- The forecourt: the building's width, from its front out to the highway's verge.
			if math.abs(a) < l.along + 6 and b > l.deep - 2 and b < l.deep + 70 then
				return true
			end
		else
			-- The driveway: 9 wide beside the house, from its front to the street.
			local side = if hash(l.seed, 0, 405) < 0.5 then -1 else 1
			local da = a - side * (l.along - 4)
			if math.abs(da) < 4.5 and b > l.deep - 14 and b < l.deep + 30 then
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
	if dh < 260 then
		local hy = Metro.highwayY(math.clamp(v, Metro.HIGHWAY_FROM, Metro.V0))
		local beside = hy - lerp(2.6, 1.2, smooth(Metro.HIGHWAY_HALF, Metro.HIGHWAY_HALF + 10, dh))
		h = lerp(beside, h, smooth(Metro.HIGHWAY_HALF + 10, 110, dh))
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
	-- Down to the rim, where the far land (pressed down under all this) carries on.
	h = lerp(h, MetroEdge.RIM_Y, smooth(OUT - 300, OUT - 5, d))
	-- And to the world's edge level at the world's edge, where shared/Landscape's ground meets it.
	h = lerp(MetroEdge.EDGE_Y, h, smooth(0, 90, edgeDist(x, z)))
	return { h = h, road = streetDist(u, v, d), lake = 9, yard = nil }
end

-- What the ground's top at (x, z) is made of (shared/Landscape.material's names).
function MetroEdge.material(x: number, z: number, s: { h: number, road: number }, slope: number, season: string?): string
	local winter = season == "winter"
	if s.road < MetroEdge.STREET_HALF then
		return "Asphalt"
	end
	if s.road < MetroEdge.WALK then
		return "Pavement"
	end
	local u, v = Metro.toCity(x, z)
	local d = boxDist(u, v)
	if d < S + 120 and paved(u, v) then
		return "Pavement"
	end
	if slope > 1 or (slope > 0.75 and s.h > 90) then
		return "Rock"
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
			if open < MetroEdge.HILLS + 40 then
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
function MetroEdge.props(): { { [string]: any } }
	local out = {}
	local function add(name: string, u: number, v: number, yaw: number, seed: number, scale: number, reach: number)
		local x, z = Metro.toWorld(u, v)
		table.insert(out, { name = name, x = x, y = MetroEdge.sample(x, z).h, z = z, yaw = yaw, seed = seed, scale = scale, reach = reach })
	end
	for _, l in MetroEdge.lots() do
		table.insert(out, { name = l.name, x = l.x, y = l.y, z = l.z, yaw = l.yaw, seed = l.seed, scale = 1, reach = if l.shop then 900 else 540 })
		if l.shop then
			continue
		end
		-- (a: along the street, b: out of the lot's front, in the city's frame)
		local au, av = l.fv, -l.fu
		local function at(a: number, b: number): (number, number)
			return l.u + au * a + l.fu * b, l.v + av * a + l.fv * b
		end
		local drive = if hash(l.seed, 0, 405) < 0.5 then -1 else 1
		-- A mailbox by the sidewalk, at the driveway.
		local mu, mv = at(drive * (l.along - 10), l.deep + 6.5)
		add("prop:mail", mu, mv, l.yaw, l.seed, 1, 260)
		-- A tree in the back yard now and then, over the roof from the street.
		if hash(l.seed, 1, 406) < 0.55 then
			local tu, tv = at(-drive * l.along * 0.4, -(l.deep + 9))
			add("tree@1", tu, tv, hash(l.seed, 2, 406) * 2 * math.pi, l.seed, 1.3 + 0.5 * hash(l.seed, 3, 406), 700)
		end
	end
	-- Street lamps along the street's inner sidewalk.
	local sides = {
		{ U0, V0 - S, 1, 0, U1 - U0, 0, 1 },
		{ U1 + S, V0, 0, 1, V1 - V0, -1, 0 },
		{ U1, V1 + S, -1, 0, U1 - U0, 0, -1 },
		{ U0 - S, V1, 0, -1, V1 - V0, 1, 0 },
	}
	for si, sd in sides do
		local t = 40
		while t < sd[5] - 20 do
			local u = sd[1] + sd[3] * t + sd[6] * (MetroEdge.STREET_HALF + 2)
			local v = sd[2] + sd[4] * t + sd[7] * (MetroEdge.STREET_HALF + 2)
			if not (si == 1 and math.abs(u) < MetroEdge.GAP + 10) then
				-- (Facing the street: away from the city.)
				local wx, wz = dirWorld(-sd[6], -sd[7])
				add("prop:lamp", u, v, math.atan2(wx, wz), si * 1000 + t, 1, 400)
			end
			t += 110
		end
	end
	return out
end

return MetroEdge
