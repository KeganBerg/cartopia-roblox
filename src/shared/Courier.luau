--!strict
-- Deliveries (jobs build 2; Kegan's plan and pay, approved 2026-12-23 "Build it as shown"). Start a
-- courier shift at Meridian Parcel Co. (the post office on the civic blocks) or Highvale Parcel Co.
-- (on Highvale's square) and the city keeps sending you deliveries in your own car, a parcel rack on
-- its roof: drive through the glowing spot to grab the load, then stop at each door to drop it.
--
--   Parcel Route     4 to 6 drops, any order (you pick the way); 0.35 unit a drop, +0.5 unit if
--                    every drop's in before the clock runs out
--   Hot Food         from a restaurant (ramen, dumplings, burgers, sushi, chowder, bistro); a heat
--                    bar cools as you drive: 0.8 unit + up to 0.4 for arriving hot
--   Fragile          a cake or a glass vase: each bump cracks it, three and it's broken (no pay);
--                    1.2 units, 0.3 off a crack
--   Express          one drop, a very short clock: 0.7 unit
--   Farm Run         crates from a farm on the Farm Loop by Highvale to its market (Highvale
--                    shifts: the farms are just outside it): 2.5 units
--   Seaport Freight  a crate from the harbour's fish market (Meridian) to a shop: 1.2 units
--
-- The tip (up to +50% at five stars), the shift streak (+10% a job, up to +50%) and the Job of the
-- Day (double) are the taxi's (shared/Jobs, which also has the stops, the ways, the clock and the
-- ranks). Plain arithmetic, so the tests can use it and the server and every client agree.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Jobs = shared("Jobs")
local Metro = shared("Metro")
local CityStreets = shared("CityStreets")
local Landscape = shared("Landscape")

local Courier = {}

export type Kind = { id: string, name: string, icon: string, line: string, weight: number, mult: number?, xp: number?, where: string?, hurry: boolean? }
Courier.TYPES = {
	{ id = "parcel", name = "Parcel Route", icon = "📦", line = "Drop them all, any order", weight = 30 },
	{ id = "food", name = "Hot Food", icon = "🍜", line = "Get it there while it's hot", weight = 22, mult = 0.8, xp = 20 },
	{ id = "fragile", name = "Fragile", icon = "🎂", line = "Three cracks and it breaks", weight = 14, mult = 1.2, xp = 30 },
	{ id = "express", name = "Express", icon = "⚡", line = "One drop, a very short clock", weight = 14, mult = 0.7, xp = 20, hurry = true },
	{ id = "farm", name = "Farm Run", icon = "🚜", line = "To the market in town", weight = 16, mult = 2.5, xp = 60, where = "highvale" },
	{ id = "freight", name = "Seaport Freight", icon = "⚓", line = "A crate from the harbour", weight = 11, mult = 1.2, xp = 30, where = "meridian" },
} :: { Kind }
Courier.BY_TYPE = {} :: { [string]: Kind }
for _, t in Courier.TYPES do
	Courier.BY_TYPE[t.id] = t
end

Courier.PARCEL_EACH = 0.35 -- units a parcel route's drop pays
Courier.PARCEL_BONUS = 0.5 -- ...and this if every drop's in on time
Courier.PARCEL_XP = 10 -- XP a drop
Courier.HOT_BONUS = 0.4 -- hot food's bonus at full heat
Courier.HOT_HOLD = 0.25 -- the food stays piping hot for this much of the clock, then cools
Courier.CRACK = 0.3 -- units off a fragile load each crack
Courier.CRACKS = 3 -- cracks and it's broken
Courier.DROP_TIME = 6 -- seconds the clock allows each drop (stopping at the door)

-- The Job of the Day (couriers' own list): one kind pays double all day (UTC), the same for all.
Courier.DAILY_LIST = { "food", "parcel", "fragile", "express", "freight", "farm" }
function Courier.dayType(day: number): string
	local n = #Courier.DAILY_LIST
	return Courier.DAILY_LIST[(math.floor(day) * 5 + 2) % n + 1]
end

-- How hot the food is (1 piping, 0 cold) `took` seconds into its `limit`.
function Courier.heat(took: number, limit: number): number
	local hold = limit * Courier.HOT_HOLD
	return math.clamp(1 - (took - hold) / math.max(1, limit - hold), 0, 1)
end

-- What a finished delivery pays. x: { drops = parcels dropped, ontime = every drop before the clock
-- ran out, heat = 0..1 on arrival, cracks = bumps on a fragile load }.
export type Extra = { drops: number?, ontime: boolean?, heat: number?, cracks: number? }
function Courier.pay(j: any, stars: number, streak: number, level: number, daily: boolean, x: Extra?): any
	local e = x or {}
	local t = Courier.BY_TYPE[j.twist] or Courier.TYPES[1]
	local mult, xp
	if t.id == "parcel" then
		local drops = math.max(0, math.floor(e.drops or #j.to))
		mult = Courier.PARCEL_EACH * drops + (if e.ontime ~= false and drops >= #j.to then Courier.PARCEL_BONUS else 0)
		xp = Courier.PARCEL_XP * drops
	elseif t.id == "food" then
		mult = (t.mult :: number) + Courier.HOT_BONUS * math.clamp(e.heat or 1, 0, 1)
		xp = t.xp
	elseif t.id == "fragile" then
		mult = math.max(0, (t.mult :: number) - Courier.CRACK * math.max(0, math.floor(e.cracks or 0)))
		xp = t.xp
	else
		mult, xp = t.mult :: number, t.xp
	end
	local s = math.clamp(math.floor(stars), 1, 5)
	local tip = Jobs.TIP * (s - 1) / 4
	local run = math.min(Jobs.STREAK_MAX, Jobs.STREAK_STEP * math.max(0, math.floor(streak)))
	local base = Jobs.unit(level) * mult
	local coins = base * (1 + tip) * (1 + run) * (if daily then Jobs.DAILY else 1)
	return {
		coins = math.floor(coins + 0.5),
		xp = xp :: number,
		gems = 0,
		tip = math.floor(base * tip + 0.5),
		base = math.floor(base + 0.5),
	}
end

-- Seconds on the clock for a delivery `dist` studs long with `drops` stops.
function Courier.limit(dist: number, kind: string, drops: number): number
	if kind == "express" then
		return math.ceil((8 + dist / Jobs.HURRY_PACE) / 5) * 5
	end
	return math.ceil((15 + dist / Jobs.PACE + Courier.DROP_TIME * math.max(0, drops - 1)) / 5) * 5
end

---------------------------------------------------------------------------------------------------
-- What's in the box (the card says it; the prize card too).

local FOOD: { [string]: { string } } = {
	ramen = { "Hot ramen", "Spicy miso ramen", "Two bowls of ramen" },
	dimsum = { "Steamed dumplings", "A dim sum basket", "Pork buns" },
	burgers = { "Double cheeseburgers", "Burgers and fries", "A milkshake and fries" },
	sushi = { "A sushi platter", "Salmon rolls", "A bento box" },
	chowder = { "Clam chowder", "Fish and chips", "Lobster rolls" },
	bistro = { "Steak frites", "French onion soup", "A croque monsieur" },
}
Courier.FOOD_KINDS = { "ramen", "dimsum", "burgers", "sushi", "chowder", "bistro" }
Courier.FRAGILE = { "A birthday cake", "A wedding cake", "A glass vase", "A fish tank", "A crystal lamp", "A stack of fine plates" }
Courier.EXPRESS = { "An urgent letter", "Concert tickets", "A forgotten phone", "House keys", "A signed contract" }
Courier.FREIGHT = { "A crate of bananas", "A crate of oranges", "Fresh tuna on ice", "A crate of coffee beans", "A crate of teacups", "Ship's parts" }
local FARM: { [string]: string } = { dairy = "Crates of milk", hay = "Bales of hay", barn = "Crates of eggs", orchard = "Crates of apples", windmill = "Sacks of flour" }
Courier.MARKET_KINDS = { "deli", "juice", "bagels", "bistro", "tea" }

---------------------------------------------------------------------------------------------------
-- The depots: Meridian Parcel Co. (the post office on the civic blocks, its counter facing the
-- avenue) and Highvale Parcel Co. (a shop on Highvale's square, across from its cab rank). Each like
-- a taxi rank (shared/Jobs.Rank): { id, city, name, x, y, z (the frame: just out of the door), yaw
-- (facing the street), cx, cy, cz (the kerb in front of its sign post), layout (where along the
-- front its sign post, board, roll cage, parcel stack and postbox stand; server/TaxiRank) }.

local DEPOTS: { any }? = nil
function Courier.depots(): { any }
	if DEPOTS then
		return DEPOTS
	end
	local out = {}
	local CityServices = shared("CityServices")
	local d = CityStreets.MERIDIAN
	for _, b in CityServices.buildings() do
		if b.id ~= "postoffice" then
			continue
		end
		-- Its front's middle in the city's frame (it faces +u), out to the street in front.
		local fu, fv = b.u + b.front, b.v
		local line = math.huge
		for _, u in Metro.U_LINES do
			if u > fu and u - fu < line - fu then
				line = u
			end
		end
		local x, z = Metro.toWorld(fu + 6, fv)
		local x2, z2 = Metro.toWorld(fu + 7, fv)
		local yaw = math.atan2(x2 - x, z2 - z)
		-- (Its furniture on the paved forecourt left of the door, clear of the door's lamp and sign
		-- pole: the blue mailboxes and the loading bay are on the right, and the post office has
		-- its own mailboxes.)
		local layout = { post = -30, board = -38, cage = -19, stack = -25, postbox = false }
		-- The kerb in front of the sign post.
		local ox, oz = math.sin(yaw), math.cos(yaw)
		local px, pz = x + oz * layout.post, z - ox * layout.post
		local _, pv = Metro.toCity(px, pz)
		local half = CityStreets.halfAt(d, "z", line, pv)
		local ku, kv = line - (half - Jobs.KERB_IN), pv
		local cx, cz = CityStreets.toWorld(d, ku, kv)
		table.insert(out, { id = "meridian", city = "meridian", name = "Meridian Parcel Co.", x = x, y = Metro.Y + 0.4, z = z, yaw = yaw, cx = cx, cy = Metro.Y, cz = cz, lx = ku, lz = kv, layout = layout })
	end
	-- Highvale: the shop nearest its square's middle, at least a block side from the cab rank.
	local lines = Landscape.CITY_LINES
	local a = math.max(lines[1], lines[#lines])
	local mid = a - 205 / 2
	local cab = nil
	for _, r in Jobs.ranks() do
		if r.city == "highvale" then
			cab = r
		end
	end
	local best, bd = nil, math.huge
	for _, s in Jobs.stops() do
		if s.city == "highvale" then
			local far = not cab or (s.cx - cab.cx) ^ 2 + (s.cz - cab.cz) ^ 2 > 120 * 120
			local dd = (s.x - mid) ^ 2 + (s.z - mid) ^ 2
			if far and dd < bd then
				best, bd = s, dd
			end
		end
	end
	if best then
		local ox, oz = math.sin(best.yaw), math.cos(best.yaw)
		local sx, sz = oz, -ox
		local layout = { post = Jobs.POST_U, board = Jobs.BOARD_U, cage = -9.5, stack = -13.6, postbox = 2.2 }
		table.insert(out, { id = "highvale", city = "highvale", name = "Highvale Parcel Co.", x = best.x - 7 * sx, y = best.y, z = best.z - 7 * sz, yaw = best.yaw, cx = best.cx, cy = best.cy, cz = best.cz, lx = best.lx, lz = best.lz, shop = best.key, layout = layout })
	end
	DEPOTS = out
	return out
end

---------------------------------------------------------------------------------------------------
-- A new delivery.

type Rand = (n: number) -> number

local function byWeight(rand: Rand, list: { Kind }): Kind
	local total = 0
	for _, t in list do
		total += t.weight
	end
	local r = rand(math.max(1, total))
	for _, t in list do
		r -= t.weight
		if r <= 0 then
			return t
		end
	end
	return list[1]
end

-- A stop that passes `ok`, between lo and hi studs (along the streets) from local (x, z) in
-- `city`; the nearest the middle of that if none is.
local function pick(rand: Rand, list: { any }, city: string, x: number, z: number, lo: number, hi: number, avoid: { [string]: boolean }): any
	local fits = {}
	local want, best, bd = (lo + hi) / 2, nil, math.huge
	for _, s in list do
		if avoid[s.key] then
			continue
		end
		local d = Jobs.toStop(city, x, z, s)
		if d >= lo and d <= hi then
			table.insert(fits, s)
		end
		if math.abs(d - want) < bd then
			best, bd = s, math.abs(d - want)
		end
	end
	if #fits > 0 then
		return fits[rand(#fits)]
	end
	return best
end

local function stopsWhere(ok: (any) -> boolean): { any }
	local out = {}
	for _, s in Jobs.stops() do
		if ok(s) then
			table.insert(out, s)
		end
	end
	return out
end

local CACHE: { [string]: { any } } = {}
local function listOf(name: string, ok: (any) -> boolean): { any }
	local c = CACHE[name]
	if not c then
		c = stopsWhere(ok)
		CACHE[name] = c
	end
	return c
end

-- The order a parcel route's drops are nearest-first from the pickup (the clock's estimate; you can
-- take them in any order).
local function routeDist(from: any, to: { any }): number
	local left = table.clone(to)
	local at, dist = from, 0
	while #left > 0 do
		local bi, bd = 1, math.huge
		for i, s in left do
			local d = Jobs.between(at, s)
			if d < bd then
				bi, bd = i, d
			end
		end
		dist += bd
		at = table.remove(left, bi)
	end
	return dist
end

-- A new delivery for a driver at local (x, z) in `city` (its district's frame). id: the job's
-- number; dayType: the Job of the Day's kind; last: the last job's kind (not twice running).
function Courier.make(rand: Rand, id: number, city: string, x: number, z: number, dayType: string?, last: string?): any
	local list = {}
	for _, t in Courier.TYPES do
		if (t.where == nil or t.where == city) and (t.id ~= last or t.id == "parcel") then
			table.insert(list, t)
		end
	end
	local kind = byWeight(rand, list)
	local inCity = listOf(city, function(s)
		return s.city == city
	end)
	local avoid: { [string]: boolean } = {}
	local from: any
	local to: { any } = {}
	local item = ""
	if kind.id == "food" then
		from = pick(rand, listOf(`food:{city}`, function(s)
			return s.city == city and table.find(Courier.FOOD_KINDS, s.kind) ~= nil
		end), city, x, z, Jobs.PICK_NEAR, Jobs.PICK_FAR, avoid)
		local dishes = FOOD[from.kind] or FOOD.bistro
		item = dishes[rand(#dishes)]
	elseif kind.id == "freight" then
		from = pick(rand, listOf("harbour", function(s)
			return s.city == "meridian" and s.district == "seaport" and (s.kind == "fish" or s.kind == "chowder")
		end), city, x, z, 0, 1e9, avoid)
		item = Courier.FREIGHT[rand(#Courier.FREIGHT)]
	elseif kind.id == "farm" then
		local farms = Jobs.farmStops()
		from = farms[rand(#farms)]
		item = FARM[from.kind] or "Crates of fresh food"
	else
		from = pick(rand, inCity, city, x, z, Jobs.PICK_NEAR, Jobs.PICK_FAR, avoid)
		if kind.id == "fragile" then
			item = Courier.FRAGILE[rand(#Courier.FRAGILE)]
		elseif kind.id == "express" then
			item = Courier.EXPRESS[rand(#Courier.EXPRESS)]
		end
	end
	avoid[from.key] = true
	local fx, fz = from.lx, from.lz
	local fromCity = from.city
	if kind.id == "parcel" then
		local n = 3 + rand(3)
		item = `{n} parcels`
		local at = from
		for _ = 1, n do
			local s = pick(rand, inCity, at.city, at.lx, at.lz, 250, 900, avoid)
			avoid[s.key] = true
			table.insert(to, s)
			at = s
		end
	elseif kind.id == "farm" then
		local market = listOf(`market:{city}`, function(s)
			return s.city == city and table.find(Courier.MARKET_KINDS, s.kind) ~= nil and (city ~= "meridian" or s.district == "market")
		end)
		-- (Measured from Highvale's inner corner, where the farm road comes in.)
		local cx, cz = CityStreets.toLocal(CityStreets.HIGHVALE, Landscape.CITY_LINES[1], Landscape.CITY_LINES[1])
		table.insert(to, pick(rand, market, "highvale", cx, cz, 300, 1200, avoid))
	else
		local lo, hi = 500, 1500
		if kind.id == "express" then
			lo, hi = 450, 1100
		elseif kind.id == "fragile" then
			lo, hi = 600, 1600
		elseif kind.id == "freight" then
			lo, hi = 700, 2000
		end
		if city == "highvale" then
			lo, hi = math.min(lo, 350), math.min(hi, 1000)
		end
		local dropCity = if fromCity == "farm" then city else fromCity
		-- (Hot food goes to someone who isn't cooking: never to another restaurant.)
		local food = kind.id == "food"
		table.insert(to, pick(rand, listOf(`{dropCity}:{if food then "eat" else "any"}`, function(s)
			return s.city == dropCity and not (food and table.find(Courier.FOOD_KINDS, s.kind) ~= nil)
		end), fromCity, fx, fz, lo, hi, avoid))
	end
	local dist = if kind.id == "parcel" then routeDist(from, to) else Jobs.between(from, to[1])
	local keys = {}
	for _, s in to do
		table.insert(keys, s.key)
	end
	return {
		id = id,
		kind = "courier",
		twist = kind.id,
		rider = "",
		item = item,
		from = from.key,
		to = keys,
		any = if kind.id == "parcel" then true else nil,
		dist = math.floor(dist + 0.5),
		limit = Courier.limit(dist, kind.id, #to),
		daily = if dayType and dayType == kind.id then true else nil,
	}
end

-- A delivery's next stop for a car at world (x, z): the pickup, or (a parcel route) the nearest of
-- the drops still to do, or the drop-off. done: the drops done so far ({ [index]: true }).
function Courier.next(j: any, phase: string, x: number, z: number, done: { [number]: boolean }?): (any?, number?)
	if phase == "pickup" then
		return Jobs.stop(j.from), nil
	end
	if phase ~= "ride" then
		return nil, nil
	end
	local best, bi, bd = nil, nil, math.huge
	for i, key in j.to do
		if done and done[i] then
			continue
		end
		local s = Jobs.stop(key)
		if s then
			local d = (s.cx - x) ^ 2 + (s.cz - z) ^ 2
			if not j.any then
				return s, i
			end
			if d < bd then
				best, bi, bd = s, i, d
			end
		end
	end
	return best, bi
end

return Courier
