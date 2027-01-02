--!strict
-- Where the businesses stand (shared/Business): the Hot Dog Carts' pitches, one in each of
-- Velora's parks on the path in from the east, and the Corner Cafes, the cafes nearest the
-- middle of the city that have no flat over them (so the FOR LEASE hoop has the sidewalk by the
-- door to itself). Each server hands them out in order: the first player to buy a cart gets the
-- first pitch free in that server, and so on (server/Business); the same business keeps its name,
-- upgrades and stars wherever it stands.
--
-- Plain arithmetic, the same on the server and every client. Worked out on first use, not at
-- require (no whole-city lists kept from the start: Kegan's phones' memory).
--
--   BizSpots.list(kind)   { Spot } for "cart" or "cafe", in hand-out order
--   BizSpots.get(kind, i) one of them
--   Spot = { kind, i, key, x, y, z, yaw (the front's frame: -z out to the street for a shop; for
--          a cart, its length along x and customers on +z), ring = { x, z, yaw } (the FOR LEASE
--          hoop), seed (a shop's: shared/Interiors' seed), shop (a shop's unit: kind, w, name, district, nth) }

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end

local Metro = shared("Metro")

local BizSpots = {}

BizSpots.CAFES = 12 -- cafes on the list
BizSpots.PITCH = { 52, 0 } -- a cart's pitch in its park's frame (on the east path, past the lamps)
BizSpots.RING_R = 2.8 -- the hoop's radius (as the homes' rings, client/HomeRings)

export type Spot = {
	kind: string,
	i: number,
	key: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	ring: { x: number, z: number, yaw: number },
	seed: number,
	shop: { [string]: any }?,
}

local LISTS: { [string]: { Spot } } = {}

-- World (x, z) of (a, b) in a frame at (x, z) turned yaw (CFrame.Angles(0, yaw, 0)'s turn).
function BizSpots.out(x: number, z: number, yaw: number, a: number, b: number): (number, number)
	local c, s = math.cos(yaw), math.sin(yaw)
	return x + a * c + b * s, z - a * s + b * c
end

-- A cart's people, in the cart's frame (x along it, +z its customers' side; shared/Vendors' cart
-- turned to face +z): where its seller stands and where the queue's first customer waits.
BizSpots.CART_SELLER = { 0.4, -2.5 }
BizSpots.CART_FRONT = { -1.2, 2.9 }
BizSpots.CART_QUEUE_STEP = { -2.6, 0 } -- each customer after the first, this much further back

local function pitches(): { Spot }
	local out: { Spot } = {}
	local parks = {}
	for _, b in Metro.mapBlocks() do
		if b.park and not b.arena then
			table.insert(parks, b)
		end
	end
	-- (Steady order: by street, then avenue.)
	table.sort(parks, function(a, b)
		if a.j ~= b.j then
			return a.j < b.j
		end
		return a.i < b.i
	end)
	for i, b in parks do
		local u, v = b.u + BizSpots.PITCH[1], b.v + BizSpots.PITCH[2]
		local x, z = Metro.toWorld(u, v)
		-- The cart's length along the path (city +u), its customers on the path's +v side; the hoop
		-- where the first customer would stand.
		local yaw = Metro.YAW
		local rx, rz = Metro.toWorld(u + BizSpots.CART_FRONT[1], v + BizSpots.CART_FRONT[2] + 1.6)
		table.insert(out, {
			kind = "cart",
			i = i,
			key = `p:{b.i},{b.j}`,
			x = x,
			y = Metro.Y,
			z = z,
			yaw = yaw,
			ring = { x = rx, z = rz, yaw = yaw },
			seed = b.i * 100 + b.j,
		})
	end
	return out
end

-- The 12 shops of a "shop" business (the cafe: bagels, juice, tea; the diner: burgers, deli, ramen,
-- ...) nearest the city's middle: no flats over them (homes), not a market front.
local function shops(kindId: string): { Spot }
	local Business = shared("Business")
	local kinds: { [string]: boolean } = {}
	for _, k in (Business.kind(kindId) :: any).shops do
		kinds[k] = true
	end
	local Businesses = shared("Businesses")
	local Storefront = shared("Storefront")
	local flats: { [string]: boolean } = {}
	for _, f in Businesses.flats() do
		flats[f.key] = true
	end
	local cx, cz = Metro.toWorld(0, (Metro.V0 + Metro.V1) / 2)
	local list = {}
	for _, u in Metro.units() do
		local key = `m:{u.seed}`
		-- (Not a market front: its awning hangs low over the sidewalk.)
		if kinds[u.kind] and not flats[key] and u.w >= 22 and u.w <= 50 and Storefront.style(u.kind, u.seed, u.district) ~= "market" then
			table.insert(list, { d = (u.x - cx) ^ 2 + (u.z - cz) ^ 2, u = u, key = key })
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local out: { Spot } = {}
	for i = 1, math.min(BizSpots.CAFES, #list) do
		local u = list[i].u
		-- The hoop: on the sidewalk to one side of the door (the door is the front's middle).
		local px, pz = BizSpots.out(u.x, u.z, u.yaw, BizSpots.RING_AT[list[i].key] or BizSpots.RING_A, -4.5)
		table.insert(out, {
			kind = kindId,
			i = i,
			key = list[i].key,
			x = u.x,
			y = u.y,
			z = u.z,
			yaw = u.yaw,
			ring = { x = px, z = pz, yaw = u.yaw },
			seed = u.seed,
			shop = { kind = u.kind, w = u.w, name = u.name, district = u.district, nth = u.nth },
		})
	end
	return out
end

-- Where along its front a cafe's hoop stands (studs from the door, + to the right as you face
-- it from the street... the front's own +x): near its end unless something on the sidewalk is in
-- the way there (tools/check/cityfit checks every hoop and says where's clear).
BizSpots.RING_AT = { ["m:521226"] = -6.5, ["m:468118"] = -6.5, ["m:415526"] = -13.55 } :: { [string]: number }
BizSpots.RING_A = 6.5 -- (beside the door, clear of the piers at the front's ends)

-- An Auto Row business (shared/AutoRow): its one lot. The frame's middle is the lot's, +z to the
-- street. The car wash's hoop stands by its pay kiosk, at the tunnel's way in (BizSpots.WASH_KIOSK,
-- in the lot's frame: client/Centres/CarSpa's kiosk for a 2 x 2 lot).
BizSpots.WASH_KIOSK = { -30.5, -10 } -- the pay kiosk (the owner serves beside it)
BizSpots.WASH_STAND = { -37.6, -6.5 } -- where the owner stands, on the kiosk's street side
BizSpots.WASH_CAR = { -35.5, -13.25 } -- the car paying at the kiosk (the order's customer)
BizSpots.WASH_RING = { -37.6, -1.5 } -- the FOR LEASE hoop
-- The tuning garage (client/BizGarage): two bays under one roof, doors to the street. Its customer's
-- car stands on the lift in the left bay; the owner works beside the lift; the hoop is out front.
BizSpots.GARAGE_STAND = { -21.5, -3 }
BizSpots.GARAGE_CAR = { -13, -7 }
BizSpots.GARAGE_RING = { -21.5, 13 }
-- The dealership (client/BizDealer): a glass showroom with its four cars on the floor, the sales desk
-- at its right end (the owner stands by it, the buyer waits in front), the hoop by its door, and the
-- test drive's spot on the forecourt's right edge, facing the street.
BizSpots.DEALER_STAND = { 18, -7 }
BizSpots.DEALER_BUYER = { 18, -2 }
BizSpots.DEALER_RING = { 12, 9 }
BizSpots.DEALER_DRIVE = { 26, 14.5 }
-- Where its four showroom cars stand (x, z, turn), in the order of its items: two along the back
-- wall, one by the glass, the last on the turntable at the front.
BizSpots.DEALER_CARS = { { -23, -13, 1.87 }, { -1, -13, 1.27 }, { -24, -1.3, 1.32 }, { -6, -1.8, 0 } }
-- Each Auto Row business's spots, by kind: stand, car and ring as above.
BizSpots.ROW = {
	wash = { stand = BizSpots.WASH_STAND, car = BizSpots.WASH_CAR, ring = BizSpots.WASH_RING },
	garage = { stand = BizSpots.GARAGE_STAND, car = BizSpots.GARAGE_CAR, ring = BizSpots.GARAGE_RING },
	dealer = { stand = BizSpots.DEALER_STAND, car = BizSpots.DEALER_BUYER, ring = BizSpots.DEALER_RING },
} :: { [string]: { stand: { number }, car: { number }, ring: { number } } }
local function row(kind: string): { Spot }
	local AutoRow = shared("AutoRow")
	local x, y, z, yaw = AutoRow.frame(kind)
	if not x then
		return {}
	end
	local r = BizSpots.ROW[kind]
	if not r then
		return {}
	end
	local rx, rz = BizSpots.out(x, z, yaw, r.ring[1], r.ring[2])
	return {
		{
			kind = kind,
			i = 1,
			key = `row:{kind}`,
			x = x,
			y = y,
			z = z,
			yaw = yaw,
			ring = { x = rx, z = rz, yaw = yaw },
			seed = if kind == "wash" then 7301 else 7300 + #kind * 13,
		},
	}
end

-- The dealership's test drive at spot i: the start on its forecourt (x, z, and yaw to face the
-- street), the far marker down the street toward the car wash, and back where it started.
function BizSpots.driveMarks(kind: string, i: number): any
	local s = BizSpots.get(kind, i)
	if not s then
		return nil
	end
	local AutoRow = shared("AutoRow")
	local Business = shared("Business")
	local lot = AutoRow.lot(kind)
	if not lot then
		return nil
	end
	local sx, sz = BizSpots.out(s.x, s.z, s.yaw, BizSpots.DEALER_DRIVE[1], BizSpots.DEALER_DRIVE[2])
	-- (Down the suburb street toward the car wash, in its near lane: 4 past the kerb the drops use.
	-- The street line from AutoRow put the flag on the far side's lawn. Studio play-test 2026-12-25.)
	local fx, fz = BizSpots.out(s.x, s.z, s.yaw, -Business.DRIVE_FAR, 37)
	return { start = { x = sx, z = sz, yaw = s.yaw }, far = { x = fx, z = fz }, back = { x = sx, z = sz } }
end

-- Whether a shop (by its seed) is one players can own.
local SHOPS: { [number]: boolean }? = nil
function BizSpots.isShop(seed: number): boolean
	local own = SHOPS
	if not own then
		local all: { [number]: boolean } = {}
		for _, kind in { "cafe", "diner" } do
			for _, s in BizSpots.list(kind) do
				all[s.seed] = true
			end
		end
		SHOPS = all
		own = all
	end
	return (own :: any)[seed] == true
end

function BizSpots.list(kind: string): { Spot }
	local l = LISTS[kind]
	if l then
		return l
	end
	l = if kind == "cart" then pitches() elseif kind == "cafe" or kind == "diner" then shops(kind) elseif BizSpots.ROW[kind] then row(kind) else {}
	LISTS[kind] = l
	return l
end

function BizSpots.get(kind: string, i: any): Spot?
	if type(i) ~= "number" then
		return nil
	end
	return BizSpots.list(kind)[i]
end


-- ---- Supply runs (part 2) -----------------------------------------------------------------------
-- The food depot, Market Street Supply: the Market Street deli nearest the street's middle (a taxi
-- stop, shared/Jobs: its kerb is where the car pulls up to load). Its crates and sign stand on its
-- sidewalk (client/Business). And where each business's load is dropped: a shop's own kerb, a
-- cart's the stop nearest its pitch.
local DEPOT: any = nil
local PARTS: any = nil
-- (kind: a business kind's id; Auto Row's load comes from the parts depot, the rest from the food
-- depot.)
function BizSpots.depot(kind: string?): any
	if kind and BizSpots.usesParts(kind) then
		return BizSpots.parts()
	end
	if DEPOT then
		return DEPOT
	end
	local Jobs = shared("Jobs")
	local line = Metro.V_LINES[Metro.MARKET]
	local best, bd = nil, math.huge
	for _, st in Jobs.stops() do
		if st.city == "meridian" and st.district == "market" and st.kind == "deli" then
			local u, v = Metro.toCity(st.cx, st.cz)
			local mid = (Metro.U_LINES[Metro.MARKET_FROM] + Metro.U_LINES[Metro.MARKET_TO]) / 2
			local d = math.abs(v - line) * 4 + math.abs(u - mid)
			if d < bd then
				best, bd = st, d
			end
		end
	end
	DEPOT = best
	return best
end

function BizSpots.usesParts(kind: string): boolean
	local Business = shared("Business")
	local k = Business.kind(kind)
	return k ~= nil and k.place == "row"
end

-- The parts depot, Seaport Supply: the harbour shop nearest the fish hall's middle of the Seaport
-- (as the couriers' Seaport Freight crates come from: shared/Courier), its kerb the loading spot.
function BizSpots.parts(): any
	if PARTS then
		return PARTS
	end
	local Jobs = shared("Jobs")
	local stops = {}
	for _, st in Jobs.stops() do
		if st.city == "meridian" and st.district == "seaport" and (st.kind == "fish" or st.kind == "chowder") then
			table.insert(stops, st)
		end
	end
	-- (The one nearest the harbour stops' middle: steady, whichever of them that is.)
	local mx, mz = 0, 0
	for _, st in stops do
		mx += st.cx / #stops
		mz += st.cz / #stops
	end
	local best, bd = nil, math.huge
	for _, st in stops do
		local d = (st.cx - mx) ^ 2 + (st.cz - mz) ^ 2
		if d < bd then
			best, bd = st, d
		end
	end
	PARTS = best
	return best
end

-- Every depot with its sort ("food" or "parts"), for the props on their sidewalks.
function BizSpots.depots(): { { stop: any, sort: string } }
	local out = {}
	local f, p = BizSpots.depot(), BizSpots.parts()
	if f then
		table.insert(out, { stop = f, sort = "food" })
	end
	if p then
		table.insert(out, { stop = p, sort = "parts" })
	end
	return out
end

-- Auto Row's way in and out of the city, for the GPS line: the city's gate street just past the lot
-- (every avenue runs out through the front wall, Metro.GATES). `gate`: a kerb on it just inside the
-- city (a Jobs stop's shape, for Jobs.way); `leg`: world points from there out to the suburb street
-- and along it to the lot's kerb.
function BizSpots.rowLeg(kind: string): (any, { { number } })
	local AutoRow = shared("AutoRow")
	local CityStreets = shared("CityStreets")
	local Jobs = shared("Jobs")
	local l = AutoRow.lot(kind)
	local drop = BizSpots.drop(kind, 1)
	if not l or not drop then
		return nil, {}
	end
	local gu = math.huge
	for _, u in Metro.U_LINES do
		if u > l.u + l.along and u < gu then
			gu = u
		end
	end
	local d = CityStreets.MERIDIAN
	local inV = Metro.V0 + 30
	local half = CityStreets.halfAt(d, "z", gu, inV)
	local kx, kz = gu - (half - Jobs.KERB_IN), inV
	local cx, cz = CityStreets.toWorld(d, kx, kz)
	local gate = { key = `gate:{kind}`, name = "", kind = "gate", city = "meridian", x = cx, y = d.y, z = cz, yaw = 0, cx = cx, cy = d.y, cz = cz, lx = kx, lz = kz }
	local y = AutoRow.Y
	local street = Metro.V0 - Metro.EDGE - AutoRow.STREET - 5
	local leg = {}
	for _, p in { { kx, Metro.V0 - Metro.EDGE }, { kx, street + 12 }, { kx - 12, street }, { l.u + 20, street } } do
		local x, z = Metro.toWorld(p[1], p[2])
		table.insert(leg, { x, y, z })
	end
	table.insert(leg, { drop.cx, y, drop.cz })
	return gate, leg
end

BizSpots.LOAD_REACH = 24 -- studs from the kerb spot the car must stop to load or unload

local DROPS: { [string]: any } = {}
-- A kerb stop right outside a shop the taxi stops leave out (by a crossing, on an outer street):
-- the street its door is on, the kerb in front of the door, kept back from the crossing a little.
-- Same shape as a Jobs stop, so the GPS line and the load check treat it alike.
BizSpots.CROSS_BACK = 24
function BizSpots.kerb(s: Spot): any
	local Jobs = shared("Jobs")
	local CityStreets = shared("CityStreets")
	local d = CityStreets.MERIDIAN
	local lx, lz = CityStreets.toLocal(d, s.x, s.z)
	local function nearest(list: { number }, v: number): number
		local best, bi = math.huge, 1
		for i, l in list do
			if math.abs(l - v) < best then
				best, bi = math.abs(l - v), i
			end
		end
		return bi
	end
	local xi, zj = nearest(d.xs, lx), nearest(d.zs, lz)
	-- (Both streets by the shop: the kerb nearer its door wins, so a corner shop gets the street
	-- its door faces.)
	local ox, oz = -math.sin(s.yaw), -math.cos(s.yaw)
	local doorX, doorZ = s.x + ox * Jobs.OUT, s.z + oz * Jobs.OUT
	local best, kx, kz = math.huge, 0, 0
	for _, alongZ in { true, false } do
		local line = if alongZ then d.xs[xi] else d.zs[zj]
		local sAt = if alongZ then lz else lx
		local cross = if alongZ then d.zs[zj] else d.xs[xi]
		if math.abs(sAt - cross) < BizSpots.CROSS_BACK then
			sAt = cross + (if sAt >= cross then 1 else -1) * BizSpots.CROSS_BACK
		end
		local along = if alongZ then "z" else "x"
		local side = if (if alongZ then lx else lz) >= line then 1 else -1
		local half = CityStreets.halfAt(d, along, line, sAt)
		local ax, az
		if alongZ then
			ax, az = line + side * (half - Jobs.KERB_IN), sAt
		else
			ax, az = sAt, line + side * (half - Jobs.KERB_IN)
		end
		local wx, wz = CityStreets.toWorld(d, ax, az)
		local dd = (wx - doorX) ^ 2 + (wz - doorZ) ^ 2
		if dd < best then
			best, kx, kz = dd, ax, az
		end
	end
	local cx, cz = CityStreets.toWorld(d, kx, kz)
	return {
		key = s.key,
		name = s.shop and s.shop.name or "",
		kind = s.shop and s.shop.kind or "",
		city = "meridian",
		x = s.x + ox * Jobs.OUT,
		y = s.y,
		z = s.z + oz * Jobs.OUT,
		yaw = math.atan2(ox, oz),
		cx = cx,
		cy = d.y,
		cz = cz,
		lx = kx,
		lz = kz,
	}
end

function BizSpots.drop(kind: string, i: number): any
	local s = BizSpots.get(kind, i)
	if not s then
		return nil
	end
	local key = `{kind}_{i}`
	if DROPS[key] then
		return DROPS[key]
	end
	local Jobs = shared("Jobs")
	local st
	if s.key == `row:{kind}` then
		-- (Auto Row: at the suburb street's kerb in front of the lot, 13 out from its front.)
		local cx, cz = BizSpots.out(s.x, s.z, s.yaw, 0, 33)
		st = { key = s.key, name = "", kind = kind, city = "suburb", x = cx, y = s.y, z = cz, yaw = s.yaw, cx = cx, cy = s.y, cz = cz, lx = 0, lz = 0 }
	else
		st = Jobs.stop(s.key) or BizSpots.kerb(s)
	end
	DROPS[key] = st
	return st
end

return BizSpots
