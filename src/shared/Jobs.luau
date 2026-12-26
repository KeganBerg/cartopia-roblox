--!strict
-- Taxi and delivery jobs in Meridian City and Downtown Highvale (Kegan's pick, plan and pay approved
-- 2026-12-23, "Build it as shown"). Start a shift at a taxi rank (Sal's Cabs by the Lollipop Lodge
-- in Meridian, or the rank on Highvale's square) and the city keeps sending you fares in your own
-- car: a rider waves at the kerb outside a shop, you pull up, they get in, and you race the meter to
-- the shop they want. Every fare is different: riders in a hurry, tourists who pay extra for a
-- landmark on the way, groups with three stops, long hauls between the two cities, "follow that
-- car!", celebrities with paparazzi on their tail, night riders, and the rare Golden VIP.
--
--   server/Jobs        hands out the jobs, watches each driver's car (pickups, drop-offs, bumps),
--                      pays, keeps ranks, titles and the weekly TOP CABBIE board
--   client/Taxi        the rider at the kerb, the GPS line, the roof light, the lead car and the
--                      paparazzi, the job card and the prize card (client/Popups/Taxi)
--
-- Plain arithmetic (the stops, the jobs, the clock, the stars, the pay, the ranks), so the tests can
-- use it and the server and every client agree.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Metro = shared("Metro")
local Landscape = shared("Landscape")
local CityStreets = shared("CityStreets")
local Businesses = shared("Businesses")

local Jobs = {}

---------------------------------------------------------------------------------------------------
-- Pay (Kegan approved 2026-12-23). One unit grows with the player's level like the police chases'
-- bounty: 150 + 25 a level (175 at level 1, 400 at level 10, 900 at level 30).

function Jobs.unit(level: number): number
	return 150 + 25 * math.max(1, math.floor(level))
end

Jobs.SHORT = 1100 -- studs along the streets: a fare shorter than this is a short hop
Jobs.TIP = 0.5 -- the tip at five stars (none at one star)
Jobs.STREAK_STEP = 0.1 -- each job in a row without failing adds this...
Jobs.STREAK_MAX = 0.5 -- ...up to this
Jobs.DAILY = 2 -- the Job of the Day pays this many times as much
Jobs.TOURIST_BONUS = 0.25 -- a tourist who saw their landmark on the way
Jobs.VIP_GEMS = 10
Jobs.VIP_ODDS = 40 -- about one fare in this many is a Golden VIP

-- The kinds of fare. mult: units of pay (nil: a short hop's or cross-town's by its length); xp (nil:
-- a short hop's or cross-town's); where: the city it happens in only.
export type Twist = { id: string, name: string, icon: string, line: string, mult: number?, xp: number?, xpPlus: number?, weight: number, where: string?, hurry: boolean? }
Jobs.TWISTS = {
	{ id = "regular", name = "Fare", icon = "🚕", line = "Drop them at the door", weight = 36 },
	{ id = "hurry", name = "In a Hurry", icon = "⏱️", line = "Tight clock, big pay", xpPlus = 10, weight = 13, hurry = true },
	{ id = "tourist", name = "Tourist", icon = "📸", line = "Drive past the landmark for a bonus", weight = 11, where = "meridian" },
	{ id = "group", name = "Group", icon = "👥", line = "Three friends, three stops", mult = 1.8, xp = 45, weight = 9 },
	{ id = "longhaul", name = "Long Haul", icon = "🛣️", line = "All the way to the other city", mult = 3, xp = 80, weight = 8 },
	{ id = "follow", name = "Follow That Car!", icon = "🚗", line = "Tail the car, don't lose it", mult = 1.5, xp = 40, weight = 9, where = "meridian" },
	{ id = "celebrity", name = "Celebrity", icon = "🌟", line = "Lose the paparazzi on the way", mult = 2, xp = 50, weight = 8, where = "meridian" },
} :: { Twist }
Jobs.VIP = { id = "vip", name = "Golden VIP", icon = "👑", line = "Five-star service, golden pay", mult = 5, xp = 120, weight = 0 } :: Twist
Jobs.BY_TWIST = {} :: { [string]: Twist }
for _, t in Jobs.TWISTS do
	Jobs.BY_TWIST[t.id] = t
end
Jobs.BY_TWIST.vip = Jobs.VIP

-- A short hop's and a cross-town fare's units and XP.
local SHORT_MULT, CROSS_MULT = 0.6, 1
local SHORT_XP, CROSS_XP = 15, 25
local HURRY_PAY = 1.5

-- The Job of the Day: one kind of fare pays double all day (UTC), the same for everyone.
Jobs.DAILY_LIST = { "hurry", "tourist", "group", "longhaul", "follow", "celebrity", "regular" }
function Jobs.dayTwist(day: number): string
	-- (A fixed shuffle, so two days in a row are rarely the same.)
	local n = #Jobs.DAILY_LIST
	return Jobs.DAILY_LIST[(math.floor(day) * 5 + 3) % n + 1]
end

-- The UTC day number (days since 1970) at unix time `t`.
function Jobs.day(t: number): number
	return math.floor(t / 86400)
end

export type Pay = { coins: number, xp: number, gems: number, tip: number, base: number }

-- What a finished fare pays. j: the job; stars 1-5; streak: jobs in a row before this one;
-- daily: it's the Job of the Day's kind; saw: a tourist saw their landmark.
function Jobs.pay(j: Job, stars: number, streak: number, level: number, daily: boolean, saw: boolean?): Pay
	local t = Jobs.BY_TWIST[j.twist] or Jobs.TWISTS[1]
	local short = j.dist < Jobs.SHORT
	local mult = t.mult or (if short then SHORT_MULT else CROSS_MULT)
	if t.hurry then
		mult *= HURRY_PAY
	end
	if j.twist == "tourist" and saw then
		mult *= 1 + Jobs.TOURIST_BONUS
	end
	local s = math.clamp(math.floor(stars), 1, 5)
	local tip = Jobs.TIP * (s - 1) / 4
	local run = math.min(Jobs.STREAK_MAX, Jobs.STREAK_STEP * math.max(0, math.floor(streak)))
	local base = Jobs.unit(level) * mult
	local coins = base * (1 + tip) * (1 + run) * (if daily then Jobs.DAILY else 1)
	local xp = (t.xp or (if short then SHORT_XP else CROSS_XP)) + (t.xpPlus or 0)
	return {
		coins = math.floor(coins + 0.5),
		xp = xp,
		gems = if j.twist == "vip" then Jobs.VIP_GEMS else 0,
		tip = math.floor(base * tip + 0.5),
		base = math.floor(base + 0.5),
	}
end

---------------------------------------------------------------------------------------------------
-- The clock and the stars.

Jobs.PACE = 30 -- studs a second the clock allows (a starter car does ~34 on the streets)
Jobs.HURRY_PACE = 42
Jobs.LEAD_SPEED = 30 -- the car to follow drives this fast (studs a second)
Jobs.FAST = 220 -- studs a second: a drop-off sooner than the way at this pace doesn't pay

-- Seconds on the meter for a way `dist` studs long.
function Jobs.limit(dist: number, twist: string): number
	if twist == "hurry" then
		return math.ceil((8 + dist / Jobs.HURRY_PACE) / 5) * 5
	elseif twist == "follow" then
		return math.ceil((15 + dist / Jobs.LEAD_SPEED) / 5) * 5
	end
	return math.ceil((15 + dist / Jobs.PACE) / 5) * 5
end

-- Stars for a fare that took `took` of its `limit` seconds with `bumps` hard knocks on the way:
-- by the time it took, one fewer for each bump, never under one.
function Jobs.stars(took: number, limit: number, bumps: number): number
	local f = took / math.max(1, limit)
	local s = if f <= 0.55 then 5 elseif f <= 0.7 then 4 elseif f <= 0.85 then 3 else 2
	return math.max(1, s - math.max(0, math.floor(bumps)))
end

-- The soonest a fare `dist` studs long can honestly be done.
function Jobs.soonest(dist: number): number
	return math.max(6, dist / Jobs.FAST)
end

---------------------------------------------------------------------------------------------------
-- The stops: every shop on the cities' streets, each with the spot its rider waits at (on the
-- sidewalk just outside its door) and where a car stops for them (at the kerb in front).

export type Stop = {
	key: string,
	name: string,
	kind: string,
	district: string?,
	city: string, -- "meridian" | "highvale"
	-- The rider's spot (the sidewalk's top), facing the street.
	x: number,
	y: number,
	z: number,
	yaw: number,
	-- Where the car stops: the street's top at the kerb.
	cx: number,
	cy: number,
	cz: number,
	-- In the district's own frame: the stop's kerb spot (lx, lz), for distances along the streets.
	lx: number,
	lz: number,
}

Jobs.OUT = 4 -- the rider stands this far out of the shop's door
Jobs.KERB_IN = 5 -- the car stops this far in from the kerb
Jobs.NEAR = 20 -- studs: a car this near the kerb spot...
Jobs.SLOW = 9 -- ...and slower than this...
Jobs.HOLD = 1 -- ...this long (seconds) picks up or drops off

local function nearestIn(list: { number }, v: number): (number, number)
	local best, bi = math.huge, 1
	for i, l in list do
		local d = math.abs(l - v)
		if d < best then
			best, bi = d, i
		end
	end
	return bi, best
end

local STOPS: { Stop }? = nil
local BY_KEY: { [string]: Stop } = {}

function Jobs.stops(): { Stop }
	if STOPS then
		return STOPS
	end
	local out: { Stop } = {}
	for _, b in Businesses.all() do
		local city = if string.sub(b.key, 1, 2) == "m:" then "meridian" else "highvale"
		local d = if city == "meridian" then CityStreets.MERIDIAN else CityStreets.HIGHVALE
		-- (Not in the Raceway's walled block: its streets are closed.)
		if city == "meridian" and Metro.inArena(b.x, b.z, 40) then
			continue
		end
		local lx, lz = CityStreets.toLocal(d, b.x, b.z)
		local xi, dx = nearestIn(d.xs, lx)
		local zj, dz = nearestIn(d.zs, lz)
		-- The street the door's on: along z (on x = xs[xi]) if that's nearer, else along x.
		local alongZ = dx <= dz
		local off = if alongZ then dx else dz
		if off > 40 then
			continue
		end
		-- (Not at a crossing: a rider there would stand in the road's corner.)
		local s = if alongZ then lz else lx
		local cross = if alongZ then d.zs[zj] else d.xs[xi]
		if math.abs(s - cross) < 40 then
			continue
		end
		-- (Not on a city's outer streets: Meridian's rim cliffs are close behind them; nor off the
		-- grid's ends.)
		local lines = if alongZ then d.zs else d.xs
		if s < lines[1] + 40 or s > lines[#lines] - 40 then
			continue
		end
		local line = if alongZ then d.xs[xi] else d.zs[zj]
		local outerLines = if alongZ then d.xs else d.zs
		if city == "meridian" and (line == outerLines[1] or line == outerLines[#outerLines]) then
			continue
		end
		local along = if alongZ then "z" else "x"
		if d.closed and d.closed(along, line, s) then
			continue
		end
		local side = if alongZ then (if lx >= line then 1 else -1) else (if lz >= line then 1 else -1)
		local half = CityStreets.halfAt(d, along, line, s)
		local kx, kz
		if alongZ then
			kx, kz = line + side * (half - Jobs.KERB_IN), lz
		else
			kx, kz = lx, line + side * (half - Jobs.KERB_IN)
		end
		local cx, cz = CityStreets.toWorld(d, kx, kz)
		-- The rider: just out of the door, facing the street (a door's yaw faces in).
		local ox, oz = -math.sin(b.yaw), -math.cos(b.yaw)
		local stop: Stop = {
			key = b.key,
			name = b.name,
			kind = b.kind,
			district = b.district,
			city = city,
			x = b.x + ox * Jobs.OUT,
			y = b.y,
			z = b.z + oz * Jobs.OUT,
			yaw = math.atan2(ox, oz),
			cx = cx,
			cy = d.y,
			cz = cz,
			lx = kx,
			lz = kz,
		}
		table.insert(out, stop)
	end
	table.sort(out, function(a, c)
		return a.key < c.key
	end)
	for _, s in out do
		BY_KEY[s.key] = s
	end
	STOPS = out
	return out
end

function Jobs.stop(key: string): Stop?
	Jobs.stops()
	if string.sub(key, 1, 5) == "farm:" and not BY_KEY[key] then
		Jobs.farmStops()
	end
	return BY_KEY[key]
end

-- The ranks: Sal's Cabs in Meridian, outside the Lollipop Lodge by the city's square (where Sal
-- waits for the Rush Hour Fares quest), and Highvale's on its square. Each { city, name, x, y, z,
-- yaw (the sign faces the street), cx, cz (the kerb in front, where the car pulls up) }.
export type Rank = { id: string, city: string, name: string, x: number, y: number, z: number, yaw: number, cx: number, cy: number, cz: number }
local RANKS: { Rank }? = nil
function Jobs.ranks(): { Rank }
	if RANKS then
		return RANKS
	end
	local out: { Rank } = {}
	local CityQuests = shared("CityQuests")
	local f = CityQuests.fares()
	local r = f.rank
	-- (Meridian: the rank stands where Sal does; its kerb is the stop of the shop he's outside.)
	local function kerbOf(x: number, z: number, city: string): Stop?
		local best, bd = nil, math.huge
		for _, s in Jobs.stops() do
			if s.city == city then
				local d = (s.x - x) ^ 2 + (s.z - z) ^ 2
				if d < bd then
					best, bd = s, d
				end
			end
		end
		return best
	end
	-- (The rank's frame is where Sal stands, 7 left of the hotel's door: the quest's sign, bench and
	-- luggage stand round it, shared/QuestProps "taxiRank".)
	local sal = f.sal
	local mk = Jobs.stop(sal.key or "") or kerbOf(r.x, r.z, "meridian")
	if mk then
		table.insert(out, { id = "meridian", city = "meridian", name = "Sal's Cabs", x = sal.x, y = sal.y, z = sal.z, yaw = sal.yaw, cx = mk.cx, cy = mk.cy, cz = mk.cz })
	end
	-- Highvale: the shop nearest the middle of its square (the block by its avenues), its frame 7
	-- left of the door like Sal's.
	local lines = Landscape.CITY_LINES
	local a, b = math.max(lines[1], lines[#lines]), math.max(lines[1], lines[#lines]) - 205
	local mid = (a + b) / 2
	local hk = kerbOf(mid, mid, "highvale")
	if hk then
		local ox, oz = math.sin(hk.yaw), math.cos(hk.yaw)
		local sx, sz = oz, -ox
		table.insert(out, { id = "highvale", city = "highvale", name = "Highvale Cabs", x = hk.x - 7 * sx, y = hk.y, z = hk.z - 7 * sz, yaw = hk.yaw, cx = hk.cx, cy = hk.cy, cz = hk.cz })
	end
	RANKS = out
	return out
end

-- A spot in a rank's frame (u along the shop front, to the right looking out; v out toward the
-- street) in the world: x, z.
function Jobs.atRank(r: Rank, u: number, v: number): (number, number)
	local ox, oz = math.sin(r.yaw), math.cos(r.yaw)
	local sx, sz = oz, -ox
	return r.x + sx * u + ox * v, r.z + sz * u + oz * v
end

-- Where the START SHIFT prompt stands in a rank's frame: at the rank's sign post by the kerb.
Jobs.POST_U, Jobs.POST_V = -3, 6.5
-- The TOP CABBIE board: against the shop's front, right of its door (the bench and luggage are left).
Jobs.BOARD_U, Jobs.BOARD_V = 19, -2.2 -- (right of the door: the shops are 40+ wide)

---------------------------------------------------------------------------------------------------
-- Distances along the streets (the grids are square, so a fare's way is about its Manhattan
-- distance in the district's frame), and between the cities by the highway.

local function districtOf(city: string): any
	return if city == "meridian" then CityStreets.MERIDIAN else CityStreets.HIGHVALE
end
Jobs.districtOf = districtOf

-- Each city's end of the highway between them, in its own frame: Meridian's first street on the
-- world's diagonal (u = 0), Highvale's outer corner crossing.
local function highwayEnd(city: string): (number, number)
	if city == "meridian" then
		return 0, Metro.V0
	end
	local lines = Landscape.CITY_LINES
	local o = math.min(lines[1], lines[#lines])
	return o, o
end
Jobs.highwayEnd = highwayEnd

local HIGHWAY_LEN = (function()
	local ax, az = CityStreets.toWorld(CityStreets.MERIDIAN, highwayEnd("meridian"))
	local bx, bz = CityStreets.toWorld(CityStreets.HIGHVALE, highwayEnd("highvale"))
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end)()
Jobs.HIGHWAY_LEN = HIGHWAY_LEN

-- Studs along the streets from local (x0, z0) in city a to local (x1, z1) in city b.
function Jobs.distance(a: string, x0: number, z0: number, b: string, x1: number, z1: number): number
	if a == b then
		return math.abs(x1 - x0) + math.abs(z1 - z0)
	end
	local ax, az = highwayEnd(a)
	local bx, bz = highwayEnd(b)
	return math.abs(ax - x0) + math.abs(az - z0) + HIGHWAY_LEN + math.abs(x1 - bx) + math.abs(z1 - bz)
end

---------------------------------------------------------------------------------------------------
-- The farms (couriers' farm runs): the few farms on the Farm Loop nearest Highvale's inner corner,
-- where its two avenues run out to the loop. A farm's stop is on the loop by its drive (city
-- "farm"); the way there is Highvale's streets to the corner, out along the avenue that meets the
-- loop nearer the farm, then along the loop.

Jobs.FARM_REACH = 1300 -- studs along the loop from an avenue's end: farms further out aren't used
Jobs.FARM_NEAR = 45 -- this near the farm roads (the avenues and that stretch of loop) counts as on them

type FarmNet = { loop: { { number } }, avenues: { [string]: { { number } } }, meet: { [string]: number }, lo: number, hi: number, corner: { number }, pts: { { number } }, len: { number } }
local FARMNET: FarmNet? = nil
local FARMSTOPS: { Stop }? = nil

local function farmNet(): FarmNet
	if FARMNET then
		return FARMNET
	end
	local loop = Landscape.ROADS[Landscape.FARM_ROAD]
	local base = Landscape.CITY_STREET + 2 * #Landscape.CITY_LINES
	local avenues: { [string]: { { number } } } = { x = Landscape.ROADS[base], z = Landscape.ROADS[base + 1] }
	local meet: { [string]: number } = {}
	for axis, a in avenues do
		local e = a[#a]
		local bi, bd = 1, math.huge
		for i, q in loop do
			local d = (q[1] - e[1]) ^ 2 + (q[2] - e[2]) ^ 2
			if d < bd then
				bi, bd = i, d
			end
		end
		meet[axis] = bi
	end
	-- (Running lengths along the loop, for distances.)
	local len = { 0 }
	for i = 2, #loop do
		len[i] = len[i - 1] + math.sqrt((loop[i][1] - loop[i - 1][1]) ^ 2 + (loop[i][2] - loop[i - 1][2]) ^ 2)
	end
	local inner = Landscape.CITY_LINES[1]
	local net: FarmNet = { loop = loop, avenues = avenues, meet = meet, lo = 0, hi = 0, corner = { inner, inner }, pts = {}, len = len }
	FARMNET = net
	return net
end

-- Studs along the loop between two of its points (the loop's not closed here: the farms are on one
-- stretch of it).
local function loopLen(net: FarmNet, i: number, j: number): number
	return math.abs(net.len[j] - net.len[i])
end

local function avenueLen(a: { { number } }): number
	local n = 0
	for k = 2, #a do
		n += math.sqrt((a[k][1] - a[k - 1][1]) ^ 2 + (a[k][2] - a[k - 1][2]) ^ 2)
	end
	return n
end

function Jobs.farmStops(): { Stop }
	if FARMSTOPS then
		return FARMSTOPS
	end
	local net = farmNet()
	local FarmProps = shared("FarmProps")
	local out: { Stop } = {}
	local lo, hi = math.huge, -math.huge
	for _, f in Landscape.FARMS do
		-- The drive meets the road on the yard's near side (-o), past its gap.
		local back = Landscape.YARD_D / 2 + Landscape.YARD_GAP
		local rx, rz = f.x - f.ox * back, f.z - f.oz * back
		local bi, bd = 1, math.huge
		for i, q in net.loop do
			local d = (q[1] - rx) ^ 2 + (q[2] - rz) ^ 2
			if d < bd then
				bi, bd = i, d
			end
		end
		if bd > 80 * 80 then
			continue
		end
		local axis = if loopLen(net, net.meet.x, bi) <= loopLen(net, net.meet.z, bi) then "x" else "z"
		if loopLen(net, net.meet[axis], bi) > Jobs.FARM_REACH then
			continue
		end
		local q = net.loop[bi]
		-- The kerb spot: on the farm's side of the road; the crates stand at the drive's mouth.
		local tx, tz = f.ox, f.oz
		local cx, cz = q[1] + tx * 4, q[2] + tz * 4
		local gx, gz = q[1] + tx * 15, q[2] + tz * 15
		local gy = Landscape.sample(gx, gz).h
		table.insert(out, {
			key = `farm:{f.seed}`,
			name = FarmProps.title(f.kind, f.seed),
			kind = f.kind,
			district = "farms",
			city = "farm",
			x = gx,
			y = gy,
			z = gz,
			yaw = math.atan2(-tx, -tz),
			cx = cx,
			cy = q[3],
			cz = cz,
			lx = bi,
			lz = 0,
			exit = axis,
		} :: any)
		lo, hi = math.min(lo, bi, net.meet[axis]), math.max(hi, bi, net.meet[axis])
	end
	table.sort(out, function(a, b)
		return a.key < b.key
	end)
	net.lo, net.hi = lo - 30, hi + 30
	-- (The farm roads' points, to tell when you're on them.)
	for i = math.max(1, net.lo), math.min(#net.loop, net.hi) do
		table.insert(net.pts, net.loop[i])
	end
	for _, a in net.avenues do
		for _, q in a do
			table.insert(net.pts, q)
		end
	end
	for _, st in out do
		BY_KEY[st.key] = st
	end
	FARMSTOPS = out
	return out
end

-- Whether world (x, z) is on the farm roads (the avenues and the loop past the farms).
function Jobs.onFarmRoad(x: number, z: number): boolean
	Jobs.farmStops()
	local net = farmNet()
	local r2 = Jobs.FARM_NEAR * Jobs.FARM_NEAR
	for _, q in net.pts do
		if (q[1] - x) ^ 2 + (q[2] - z) ^ 2 <= r2 then
			return true
		end
	end
	return false
end

-- Studs from Highvale's inner corner crossing out to a farm stop.
local function farmFromCorner(t: Stop): number
	local net = farmNet()
	local axis = (t :: any).exit
	return avenueLen(net.avenues[axis]) + loopLen(net, net.meet[axis], t.lx)
end

-- The corner crossing as a Highvale stop's local spot.
local function cornerLocal(): (number, number)
	local net = farmNet()
	return CityStreets.toLocal(CityStreets.HIGHVALE, net.corner[1], net.corner[2])
end

local function between(s: Stop, t: Stop): number
	if s.city == "farm" or t.city == "farm" then
		if s.city == "farm" and t.city == "farm" then
			local net = farmNet()
			if (s :: any).exit == (t :: any).exit then
				return loopLen(net, s.lx, t.lx)
			end
			return farmFromCorner(s) + farmFromCorner(t)
		end
		local farm, other = if s.city == "farm" then s else t, if s.city == "farm" then t else s
		local cx, cz = cornerLocal()
		return farmFromCorner(farm) + Jobs.distance("highvale", cx, cz, other.city, other.lx, other.lz)
	end
	return Jobs.distance(s.city, s.lx, s.lz, t.city, t.lx, t.lz)
end
Jobs.between = between

-- Studs from local (x, z) in `city` to stop t (any stop, a farm's too).
function Jobs.toStop(city: string, x: number, z: number, t: Stop): number
	if t.city == "farm" then
		local cx, cz = cornerLocal()
		return Jobs.distance(city, x, z, "highvale", cx, cz) + farmFromCorner(t)
	end
	return Jobs.distance(city, x, z, t.city, t.lx, t.lz)
end

---------------------------------------------------------------------------------------------------
-- Tourists' landmarks (Meridian): pass within SEE studs of one on the way and they pay extra.

Jobs.SEE = 260
export type Landmark = { id: string, name: string, x: number, z: number }
local MARKS: { Landmark }? = nil
function Jobs.landmarks(): { Landmark }
	if MARKS then
		return MARKS
	end
	local Places = shared("Places")
	local out: { Landmark } = {}
	for _, e in { { "raceway", "the Raceway" }, { "arena", "Meridian Arena" }, { "seaport", "the Seaport" }, { "financial", "the bronze bull" }, { "chinatown", "Chinatown's gate" } } do
		local p = Places.get(e[1])
		if p then
			table.insert(out, { id = e[1], name = e[2], x = p.x, z = p.z })
		end
	end
	MARKS = out
	return out
end

function Jobs.landmark(id: string?): Landmark?
	for _, m in Jobs.landmarks() do
		if m.id == id then
			return m
		end
	end
	return nil
end

---------------------------------------------------------------------------------------------------
-- The riders: the city's regulars, each with their look (client/QuestFolk dresses them), what
-- they say, and a running story told a line a ride (the more you drive them, the more you hear).

export type Rider = {
	id: string,
	name: string,
	look: { [string]: any },
	night: boolean?, -- only after dark
	vip: boolean?, -- the Golden VIP
	twists: { string }?, -- the kinds of fare they take (nil: any but the special ones)
	hello: string,
	story: { string },
}

local function look(skin: string, shirt: string, pants: string, top: string, hair: string, hairColour: string, extra: { [string]: any }?): { [string]: any }
	local l = { skin = skin, shirt = shirt, pants = pants, top = top, hair = hair, hairColour = hairColour, pose = "wave" }
	for k, v in extra or {} do
		l[k] = v
	end
	return l
end

Jobs.RIDERS = {
	{ id = "gloria", name = "Gloria Finch", look = look("#ffdbac", "#f48fb1", "#5d4037", "jacket", "bun", "#d9d9d9", { coat = "#ad1457", glasses = true, hold = "shopping" }), hello = "To the shops, dear, and mind the bumps!", story = { "My grandson races at the Raceway, you know. Fastest boy in Meridian.", "I baked his team a cake. They ate it before the race. Now he blames the cake.", "He won! First place! I told him it was the cake." } },
	{ id = "dex", name = "Dex Malone", look = look("#c68642", "#263238", "#37474f", "hoodie", "curly", "#1b1b1b", { coat = "#00897b", hold = "guitar" }), hello = "Gig tonight! Can't be late, man.", story = { "Last week I played to three people and a pigeon.", "The pigeon came back with friends. That's a fanbase.", "Tonight there's a queue round the block. Pigeons too." } },
	{ id = "priya", name = "Dr. Priya Shah", look = look("#a1665e", "#fafafa", "#1f2a44", "jacket", "ponytail", "#1b1b1b", { coat = "#26a69a", hold = "briefcase" }), twists = { "regular", "hurry", "longhaul" }, hello = "Hospital rounds, then a meeting. Quick as you can.", story = { "Someone came in with a traffic cone stuck on their head. Third this month.", "Turns out it's a dare at the Stunt Park. I've written to the mayor.", "The mayor came in with a cone on his head. I give up." } },
	{ id = "otto", name = "Otto Brenner", look = look("#f1c27d", "#795548", "#4e342e", "jacket", "short", "#9e9e9e", { coat = "#5d4037", hat = "flat", hatColour = "#3e2723", beard = "#bdbdbd", hold = "map" }), twists = { "regular", "tourist", "longhaul" }, hello = "First time in Meridian! Show me something good.", story = { "In my town the tallest thing is the church. Here I can't see the sky!", "I bought a postcard of the Globe Tower. Then I saw it for real. Better.", "I'm moving here. Don't tell my wife yet." } },
	{ id = "mei", name = "Mei Lin", look = look("#f1c27d", "#c62828", "#212121", "tee", "long", "#1b1b1b", { hold = "takeaway" }), hello = "Dumplings are getting cold. Step on it!", story = { "My nan runs the dumpling stall in Chinatown. Secret recipe.", "A rich man offered her a million coins for it. She said no.", "Then she gave it to the pigeon guy for free. Says he has an honest face." } },
	{ id = "brock", name = "Brock Stone", look = look("#8d5524", "#d32f2f", "#212121", "tee", "cap", "#1b1b1b", { hatColour = "#1565c0", hold = "duffel" }), twists = { "regular", "hurry", "group" }, hello = "Leg day! Don't make me run there.", story = { "I can lift a car. Not yours, a small one.", "Coach says I should try lifting a book. Weird advice.", "Read my first book. It was about lifting. Five stars." } },
	{ id = "sterling", name = "Mr. Sterling", look = look("#f1c27d", "#fafafa", "#1f2a44", "jacket", "short", "#5d4037", { coat = "#1f2a44", glasses = true, hold = "briefcase" }), twists = { "regular", "hurry", "longhaul", "follow" }, hello = "The markets wait for no one. Drive.", story = { "I bought shares in a company that makes traffic cones. Business is booming.", "Somebody keeps stealing them at the Stunt Park. Even better for business.", "I may have started the dare myself. Don't tell Dr. Shah." } },
	{ id = "nova", name = "DJ Nova", look = look("#e0ac69", "#212121", "#37474f", "hoodie", "ponytail", "#ec407a", { coat = "#6a1b9a", hold = "records" }), twists = { "regular", "hurry", "celebrity" }, hello = "These records are vintage. Corners nice and gentle.", story = { "I'm on at the Neon Owl later. The lights dance to my beats.", "Last time the lights danced so hard a bulb flew off. Hit the mayor.", "He wasn't mad. He asked for a song." } },
	{ id = "bea", name = "Bea Hollow", look = look("#ffdbac", "#80deea", "#3f51b5", "hoodie", "ponytail", "#d84315", { coat = "#ff7043", hold = "lead" }), hello = "Biscuit's been to the groomer. Isn't he handsome?", story = { "Biscuit ran off again yesterday. Found him at the bakery.", "The baker gives him a biscuit every time. That's how he got the name.", "Biscuit has a job there now. Official taste tester." } },
	{ id = "hank", name = "Hank Diaz", look = look("#c68642", "#ff6f00", "#263238", "jacket", "short", "#3e2723", { coat = "#ff8f00", hat = "hard", hatColour = "#fdd835", beard = "#3e2723", hold = "clipboard" }), twists = { "regular", "group", "longhaul" }, hello = "Site meeting. They're building another tower.", story = { "We found an old road under Meridian while digging. Goes on for miles.", "My boss says it's nothing. Then he told us to stop digging there.", "I saw him go down there with a torch at midnight. Something's going on." } },
	{ id = "luna", name = "Luna Park", look = look("#e0ac69", "#8e24aa", "#5d4037", "hoodie", "long", "#212121", { coat = "#7b1fa2", hold = "camera" }), twists = { "regular", "tourist", "follow" }, hello = "I'm a photographer. If you see something cool, slow down!", story = { "I got a picture of a glowing car on the highway at midnight.", "Nobody believes me. The picture is all blurry.", "I saw it again. It waved its headlights at me. I waved back." } },
	{ id = "theo", name = "Theo Quill", look = look("#ffdbac", "#546e7a", "#424242", "jacket", "buzz", "#bdbdbd", { coat = "#6d4c41", glasses = true, hold = "clipboard" }), hello = "Library, please. My books are overdue. Very overdue.", story = { "I borrowed a book about the sewers under Meridian. Fifteen years ago.", "The fine is now bigger than my house.", "I went down there to see for myself. There's a rat wearing a crown. I'm serious." } },
	{ id = "rosa", name = "Rosa Vega", look = look("#c68642", "#ffb300", "#263238", "hoodie", "curly", "#1b1b1b", { coat = "#00897b", hat = "beret", hatColour = "#c62828", hold = "canvas" }), twists = { "regular", "tourist", "group" }, hello = "Careful with the painting, it's still wet!", story = { "The museum wants to show my paintings! Next to the old masters!", "The night guard says something weird happens in the east wing after dark.", "I painted it. They put it in the east wing. Now it's gone." } },
	{ id = "kofi", name = "Kofi Mensah", look = look("#8d5524", "#1565c0", "#455a64", "hoodie", "curly", "#2b1d17", { coat = "#00838f" }), twists = { "regular", "hurry", "group" }, hello = "Big game tonight at the Arena. Go Meteors!", story = { "I've been to every Meteors game this season. Every single one.", "Comet the mascot knows my name now. He gives me a high five.", "I found out who's inside Comet. I can never tell anyone. Ever." } },
	{ id = "ivy", name = "Ivy Thorn", look = look("#ffdbac", "#43a047", "#5d4037", "tee", "long", "#c0392b", { apron = "#a5d6a7", hold = "pie" }), hello = "Flower shop delivery... I mean, I'm the delivery. Just drive!", story = { "I grow the biggest pumpkins in Meridian. On my balcony.", "One got so big it fell off. Landed on a parked car. Not my fault.", "The car was the mayor's. He wants to buy a pumpkin now." } },
	{ id = "max", name = "Max Power", look = look("#e0ac69", "#ff1744", "#212121", "jacket", "short", "#ffd54f", { coat = "#212121", glasses = true }), twists = { "regular", "hurry", "follow", "celebrity" }, hello = "I'm a stunt driver. Show me what this car can do!", story = { "I once jumped a car over twelve buses. Well, three. Okay, one small bus.", "The Stunt Park's loop is nothing. I want to jump the harbour.", "The harbour master said no. I'm asking again tomorrow." } },
	{ id = "june", name = "June Bell", look = look("#a1665e", "#fff59d", "#5d4037", "tee", "long", "#6d4c41", { apron = "#66bb6a", hold = "takeaway" }), hello = "Lunch break's only half an hour. Go, go, go!", story = { "I work at the bank. Today a man paid in jellybeans.", "We counted them. All four thousand. He was one short.", "He came back with the last jellybean. Honest man. We gave him a loan." } },
	{ id = "felix", name = "Felix Grand", look = look("#f1c27d", "#fafafa", "#212121", "jacket", "short", "#212121", { coat = "#4a148c", hat = "top", hatColour = "#1b1b1b", hold = "hat" }), twists = { "regular", "tourist", "celebrity" }, hello = "The Great Felix, magician! Mind my hat, there's a rabbit in it.", story = { "I made a car disappear last night! It was a trick, I promise.", "The owner wants it back. I'm working on that part.", "Found it. It was in the car park the whole time. Magic!" } },
	{ id = "olga", name = "Olga Petrov", look = look("#ffdbac", "#1565c0", "#263238", "stripe", "beanie", "#c62828", { hat = "beanie", hatColour = "#c62828", beard = nil, hold = "duffel" }), twists = { "regular", "longhaul", "group" }, hello = "Back from sea! Take me somewhere with no waves.", story = { "Six weeks on the container ship. I saw a whale the size of the Raceway.", "The captain says it follows the ship. It likes the music.", "We played it DJ Nova's records. It sang back. True story." } },
	{ id = "sam", name = "Sam Okafor", look = look("#8d5524", "#ef6c00", "#263238", "polo", "cap", "#1b1b1b", { hatColour = "#ef6c00", bag = "#5d4037", hold = "parcel" }), hello = "Off shift! I drive the parcel van, so impress me.", story = { "I've delivered parcels to every door in Meridian. Every one.", "There's one address I can't find. Number 13, Old Meridian Road.", "I found the road. It goes into a tunnel. I didn't go in." } },
	{ id = "ruby", name = "Ruby Cole", look = look("#e0ac69", "#ad1457", "#37474f", "tee", "ponytail", "#1b1b1b", { hold = "shopping" }), hello = "Shopping spree! I've got coins to spend.", story = { "I found a golden key in the park. Just lying in the grass!", "A man said there are twenty of them hidden all over.", "I've found four. Don't tell anyone where. Okay, one was by a lake." } },
	{ id = "gus", name = "Gus the Plumber", look = look("#c68642", "#3949ab", "#263238", "jacket", "short", "#3e2723", { coat = "#1a237e", hat = "flat", hatColour = "#1a237e", beard = "#3e2723", hold = "clipboard" }), twists = { "regular", "hurry", "longhaul" }, hello = "Burst pipe on the other side of town! Hurry!", story = { "The pipes under this city go deeper than anyone knows.", "There's a vent by the sewer with my name on it. Literally. Gus.", "If you ever go down there, say hi to the rats. They're friendly. Mostly." } },
	{ id = "nana", name = "Nana Rose", look = look("#ffdbac", "#8e6fa8", "#5d4037", "jacket", "bun", "#d9d9d9", { coat = "#a1887f", glasses = true, hold = "pie" }), twists = { "regular", "group" }, hello = "Bingo night! I've got my lucky pen.", story = { "I've won bingo nine weeks in a row. They think I cheat.", "I don't cheat. I just remember every number ever called.", "Next week I'm going to the Lucky Roll machine. Watch out." } },
	{ id = "zed", name = "Zed Ryder", look = look("#a1665e", "#212121", "#212121", "jacket", "short", "#1b1b1b", { coat = "#37474f", glasses = true }), twists = { "regular", "follow", "celebrity" }, hello = "Keep it quiet. I'm on a secret job.", story = { "I'm a private detective. Somebody's been taking traffic cones.", "All clues point to a man in a suit. Very rich.", "It's Mr. Sterling. I knew it. Nobody believes me." } },
	-- After dark.
	{ id = "neon", name = "Neon Nikki", night = true, look = look("#e0ac69", "#e040fb", "#212121", "jacket", "ponytail", "#00e5ff", { coat = "#212121", glasses = true }), hello = "The club's just opening! Let's go, let's go!", story = { "The Neon Owl's floor lights up when you dance. I broke a tile.", "They fixed it. It lights up even brighter now. Thanks to me.", "They named a drink after me. It glows." } },
	{ id = "mo", name = "Old Mo", night = true, look = look("#8d5524", "#cfd8dc", "#1f2a44", "jacket", "short", "#bdbdbd", { coat = "#26324d", hat = "flat", hatColour = "#1f2a44", beard = "#e0e0e0", glasses = true }), hello = "Night shift at the museum. Can't be late.", story = { "Thirty years guarding that museum. I've seen things.", "Paintings that move. Floors that spin. Lasers that sing.", "Somebody got past them all last month. I'd like to shake their hand." } },
	{ id = "vince", name = "Vince the Baker", night = true, look = look("#f1c27d", "#fafafa", "#5d4037", "tee", "short", "#5d4037", { apron = "#fafafa", hat = "flat", hatColour = "#fafafa", hold = "pie" }), hello = "Bread's got to be in the oven by four. Morning rush!", story = { "I start baking at 2 AM. The city's so quiet then.", "Sometimes I hear engines on the highway. Fast ones. Just one car.", "I left a loaf by the highway once. Next night it was gone. Ghosts like bread." } },
	{ id = "stella", name = "Stella Ray", night = true, look = look("#ffdbac", "#3949ab", "#263238", "jacket", "ponytail", "#1b1b1b", { coat = "#1a237e", glasses = true, hold = "binoculars" }), hello = "Clear skies tonight! Perfect for stargazing.", story = { "I saw a comet last night over the south cliffs.", "There's an observatory out there. Stargazer Point. It's magical.", "The comet came back. It had a tail of three colours. I named it after you." } },
	{ id = "jojo", name = "JoJo Fresh", night = true, look = look("#8d5524", "#ffeb3b", "#212121", "hoodie", "cap", "#1b1b1b", { coat = "#212121", hatColour = "#ffeb3b" }), hello = "After-party! Crank the tunes!", story = { "We danced so hard at the Neon Owl the whole block shook.", "The police came. They joined in.", "Officer Reyes can really move. Who knew?" } },
	{ id = "wren", name = "Nurse Wren", night = true, look = look("#a1665e", "#80cbc4", "#26a69a", "tee", "bun", "#1b1b1b", { hold = "duffel" }), hello = "Night shift at the hospital. Coffee first, then hospital.", story = { "Quiet night so far. Too quiet.", "Somebody brought in a man who swallowed a golden key.", "He's fine. He wants it back though. Says it opens something." } },
	-- The Golden VIP (about one fare in forty).
	{ id = "vip", name = "Countess Aurelia", vip = true, look = look("#ffdbac", "#ffd54f", "#212121", "jacket", "long", "#fff3c4", { coat = "#b8860b", glasses = true, hat = "top", hatColour = "#1b1b1b", hold = "briefcase" }), hello = "Darling, I hear you're the best driver in the city. Prove it.", story = { "I own three islands and a moon. A small moon.", "My butler drives like a snail. You, my dear, are a rocket.", "Here's a little something extra. Don't spend it all on tires." } },
} :: { Rider }
Jobs.BY_RIDER = {} :: { [string]: Rider }
for _, r in Jobs.RIDERS do
	Jobs.BY_RIDER[r.id] = r
end

-- What riders say as it goes (any rider).
Jobs.BUMP = { "Whoa! Easy!", "My coffee!", "Was that a lamp post?", "I'd like to arrive in one piece!", "Ouch!" }
Jobs.FAST_LINES = { "Now that's driving!", "Wheee!", "Smooth!", "You're a natural!", "I love this car!" }
Jobs.LATE = { "We're going to be late...", "Tick tock!", "Any faster?" }
Jobs.THANKS = { "Thanks, driver!", "Keep the change!", "Best ride ever!", "Five stars from me!", "See you next time!" }

-- The story line a rider tells on their n-th ride (1st, 2nd, ...): the next line each time,
-- round again after the last.
function Jobs.storyLine(r: Rider, n: number): string
	local k = (math.max(1, math.floor(n)) - 1) % #r.story + 1
	return r.story[k]
end

---------------------------------------------------------------------------------------------------
-- A job: who, where from, where to (one stop, or three for a group), the meter, and for the
-- special kinds what makes them special.

export type Job = {
	id: number,
	twist: string,
	rider: string,
	from: string, -- the pickup stop's key
	to: { string }, -- the drop-offs' keys, in order
	dist: number, -- studs along the streets from pickup through every drop-off
	limit: number, -- seconds on the meter
	landmark: string?, -- a tourist's landmark id
	daily: boolean?, -- the Job of the Day's kind (pays double)
}

Jobs.PICK_NEAR, Jobs.PICK_FAR = 140, 650 -- studs along the streets from the driver to the next pickup

-- A random number source: whole numbers 1..n.
export type Rand = (n: number) -> number

local function stopsIn(city: string): { Stop }
	local out = {}
	for _, s in Jobs.stops() do
		if s.city == city then
			table.insert(out, s)
		end
	end
	return out
end

local BY_CITY: { [string]: { Stop } } = {}
local function cityStops(city: string): { Stop }
	local c = BY_CITY[city]
	if not c then
		c = stopsIn(city)
		BY_CITY[city] = c
	end
	return c
end

-- A stop in `city` whose way from `from` is between lo and hi studs (the one nearest the middle of
-- that if none is); a few random tries first so they vary.
local function pickStop(rand: Rand, city: string, fromCity: string, fx: number, fz: number, lo: number, hi: number, avoid: { [string]: boolean }): Stop
	local list = cityStops(city)
	local fits = {}
	for _, s in list do
		local d = Jobs.distance(fromCity, fx, fz, s.city, s.lx, s.lz)
		if d >= lo and d <= hi and not avoid[s.key] then
			table.insert(fits, s)
		end
	end
	if #fits > 0 then
		return fits[rand(#fits)]
	end
	local want = (lo + hi) / 2
	local best, bd = list[1], math.huge
	for _, s in list do
		if not avoid[s.key] then
			local d = math.abs(Jobs.distance(fromCity, fx, fz, s.city, s.lx, s.lz) - want)
			if d < bd then
				best, bd = s, d
			end
		end
	end
	return best
end

-- Picks one of a list by weight.
local function byWeight(rand: Rand, list: { Twist }): Twist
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

-- The riders who take this kind of fare (at night, the night riders too; by day, not them).
local function ridersFor(twist: string, night: boolean): { Rider }
	local out = {}
	for _, r in Jobs.RIDERS do
		if r.vip then
			if twist == "vip" then
				table.insert(out, r)
			end
		elseif twist ~= "vip" and (r.night ~= true or night) then
			local ok = r.twists == nil or table.find(r.twists, twist) ~= nil
			if ok then
				table.insert(out, r)
			end
		end
	end
	-- (At night the night riders are the likelier: twice in the list.)
	if night then
		for _, r in table.clone(out) do
			if r.night then
				table.insert(out, r)
			end
		end
	end
	return out
end

-- A new job for a driver at local (x, z) in `city` (its district's frame). id: the job's number;
-- night: after dark; dayTwist: the Job of the Day's kind; last: the rider of the last job (not
-- again straight away).
function Jobs.make(rand: Rand, id: number, city: string, x: number, z: number, night: boolean, dayTwist: string?, last: string?): Job
	-- The kind of fare: a Golden VIP now and then, else by weight among those this city has.
	local twist: Twist
	if rand(Jobs.VIP_ODDS) == 1 then
		twist = Jobs.VIP
	else
		local list = {}
		for _, t in Jobs.TWISTS do
			if t.where == nil or t.where == city then
				table.insert(list, t)
			end
		end
		twist = byWeight(rand, list)
	end
	local avoid: { [string]: boolean } = {}
	local from = pickStop(rand, city, city, x, z, Jobs.PICK_NEAR, Jobs.PICK_FAR, avoid)
	avoid[from.key] = true
	local to: { Stop } = {}
	if twist.id == "longhaul" then
		local other = if city == "meridian" then "highvale" else "meridian"
		local hx, hz = highwayEnd(other)
		table.insert(to, pickStop(rand, other, other, hx, hz, 200, 900, avoid))
	elseif twist.id == "group" then
		local at = from
		for _ = 1, 3 do
			local s = pickStop(rand, city, at.city, at.lx, at.lz, 350, 900, avoid)
			avoid[s.key] = true
			table.insert(to, s)
			at = s
		end
	else
		-- Half short hops, half across town (Highvale's small: mostly short).
		local short = rand(2) == 1 or city == "highvale"
		local lo, hi = if short then 500 else 1400, if short then 1050 else 2800
		if twist.id == "follow" then
			lo, hi = 700, 1500
		end
		table.insert(to, pickStop(rand, city, from.city, from.lx, from.lz, lo, hi, avoid))
	end
	local dist = 0
	local at = from
	for _, s in to do
		dist += between(at, s)
		at = s
	end
	local riders = ridersFor(twist.id, night)
	local rider = riders[rand(#riders)]
	if #riders > 1 and rider.id == last then
		rider = riders[(table.find(riders, rider) :: number) % #riders + 1]
	end
	local keys = {}
	for _, s in to do
		table.insert(keys, s.key)
	end
	local job: Job = {
		id = id,
		twist = twist.id,
		rider = rider.id,
		from = from.key,
		to = keys,
		dist = math.floor(dist + 0.5),
		limit = Jobs.limit(dist, twist.id),
		landmark = nil,
		daily = if dayTwist and dayTwist == twist.id then true else nil,
	}
	if twist.id == "tourist" then
		-- The landmark nearest halfway along their way.
		local a, b = from, to[#to]
		local mx, mz = (a.cx + b.cx) / 2, (a.cz + b.cz) / 2
		local best, bd = nil, math.huge
		for _, m in Jobs.landmarks() do
			local d = (m.x - mx) ^ 2 + (m.z - mz) ^ 2
			if d < bd then
				best, bd = m, d
			end
		end
		if best then
			job.landmark = best.id
			-- (Time to go by it: there and on to the drop-off.)
			local via = math.abs(best.x - a.cx) + math.abs(best.z - a.cz) + math.abs(b.cx - best.x) + math.abs(b.cz - best.z)
			job.limit = Jobs.limit(math.max(dist, via * 0.85), "tourist")
		end
	end
	return job
end

---------------------------------------------------------------------------------------------------
-- The car to follow ("Follow That Car!", Meridian): it drives the streets from the pickup to the
-- drop-off at LEAD_SPEED, the same on the server (which checks you keep up) and on your screen
-- (which draws it). Its way: world { x, y, z } points along the right-hand lane (shared/CityRoute).

function Jobs.leadPath(j: Job): { { number } }
	local a, b = Jobs.stop(j.from), Jobs.stop(j.to[1])
	if not (a and b) then
		return {}
	end
	local CityRoute = shared("CityRoute")
	local au, av = Metro.toCity(a.cx, a.cz)
	local p = { id = "lead", name = "", icon = "", kind = "", x = b.cx, z = b.cz }
	local bu, bv = Metro.toCity(b.cx, b.cz)
	local s = CityRoute.snap(bu, bv)
	if not s then
		return {}
	end
	;(p :: any).u, (p :: any).v, (p :: any).stop = s.u, s.v, s
	local pts = CityRoute.find(au, av, nil, nil, p)
	if not pts then
		return {}
	end
	return CityRoute.lane(pts)
end

Jobs.LEAD_START = 3 -- seconds after the pickup the car to follow pulls away
Jobs.LEAD_LOSE = 220 -- studs behind it...
Jobs.LEAD_LOSE_TIME = 6 -- ...this long and you've lost it
Jobs.LEAD_DONE = 70 -- studs from it when it stops: you followed it all the way

-- Where the car to follow is `t` seconds after the pickup along `path`: world x, y, z, its heading
-- (sin, cos form: atan2(dx, dz)) and whether it's stopped at the end.
function Jobs.leadAt(path: { { number } }, t: number): (number, number, number, number, boolean)
	if #path == 0 then
		return 0, 0, 0, 0, true
	end
	local s = math.max(0, t - Jobs.LEAD_START) * Jobs.LEAD_SPEED
	for k = 2, #path do
		local a, b = path[k - 1], path[k]
		local dx, dz = b[1] - a[1], b[3] - a[3]
		local len = math.sqrt(dx * dx + dz * dz)
		if s <= len and len > 1e-6 then
			local f = s / len
			return a[1] + dx * f, a[2] + (b[2] - a[2]) * f, a[3] + dz * f, math.atan2(dx, dz), false
		end
		s -= len
	end
	local n = #path
	local last, prev = path[n], path[math.max(1, n - 1)]
	return last[1], last[2], last[3], math.atan2(last[1] - prev[1], last[3] - prev[3]), true
end

---------------------------------------------------------------------------------------------------
-- Ranks: every finished fare counts toward the next. Taxi ranks 1-10 and their prizes (Kegan
-- approved 2026-12-23). Rank 7's paint skin and rank 10's car come with their models (shown to
-- Kegan first); until then a driver who reaches them gets them as soon as they're in the game.

Jobs.RANK_AT = { 0, 5, 15, 30, 50, 80, 120, 170, 230, 300, 400 } -- fares for ranks 1..11 (10 is the top)
Jobs.TOP_RANK = 10

function Jobs.rankOf(done: number): number
	local r = 1
	for i = 2, Jobs.TOP_RANK do
		if done >= Jobs.RANK_AT[i] then
			r = i
		end
	end
	return r
end

-- Fares for the next rank (nil at the top).
function Jobs.nextAt(rank: number): number?
	return if rank < Jobs.TOP_RANK then Jobs.RANK_AT[rank + 1] else nil
end

export type Prize = { gems: number?, title: string?, light: boolean?, skin: string?, car: string? }
Jobs.TAXI_PRIZES = {
	[2] = { gems = 25 },
	[3] = { title = "City Cabbie" },
	[4] = { gems = 50 },
	[5] = { light = true },
	[6] = { gems = 75 },
	[7] = { skin = "checkeredcab" },
	[8] = { gems = 100 },
	[9] = { gems = 150 },
	[10] = { car = "meridiancab", title = "Cab Legend" },
} :: { [number]: Prize }

Jobs.RANK_NAMES = { "Rookie", "Driver", "City Cabbie", "Road Pro", "Gold Light", "Street Ace", "Checkered", "Night Owl", "Meter Master", "Cab Legend" }

-- Courier ranks (the same fares-to-rank steps), Kegan's prizes 2026-12-23: rank 5's gold parcel
-- rack (`light`), rank 7's Express Stripe skin, rank 10's Parcel Rocket van.
Jobs.COURIER_PRIZES = {
	[2] = { gems = 25 },
	[3] = { title = "Parcel Pro" },
	[4] = { gems = 50 },
	[5] = { light = true },
	[6] = { gems = 75 },
	[7] = { skin = "expressstripe" },
	[8] = { gems = 100 },
	[9] = { gems = 150 },
	[10] = { car = "parcelrocket", title = "Courier King" },
} :: { [number]: Prize }
Jobs.COURIER_NAMES = { "Rookie", "Runner", "Parcel Pro", "Route Pro", "Gold Rack", "Speedy", "Express", "Night Runner", "Route Master", "Courier King" }

function Jobs.prizesOf(kind: string?): { [number]: Prize }
	return if kind == "courier" then Jobs.COURIER_PRIZES else Jobs.TAXI_PRIZES
end

-- The best title a taxi (or courier) rank has earned, or nil.
function Jobs.titleOf(rank: number, kind: string?): string?
	local t: string? = nil
	local prizes = Jobs.prizesOf(kind)
	for i = 1, math.min(rank, Jobs.TOP_RANK) do
		local p = prizes[i]
		if p and p.title then
			t = p.title
		end
	end
	return t
end

---------------------------------------------------------------------------------------------------
-- A driver's record (server/Jobs keeps it in the "Jobs_v1" DataStore).

export type Record = {
	taxi: number, -- fares finished
	stars: number, -- stars earned, all time
	paid: number, -- the highest taxi rank whose prize has been given
	skin: boolean?, -- rank 7's skin given
	car: boolean?, -- rank 10's car given
	best: number, -- the longest streak in one shift
	vips: number, -- Golden VIPs driven
	visits: { [string]: number }, -- rides with each regular
	-- The same for deliveries.
	courier: number,
	cstars: number,
	cpaid: number,
	cskin: boolean?,
	ccar: boolean?,
	cbest: number,
}

-- A record's fields for each kind of job.
Jobs.FIELDS = ({
	taxi = { done = "taxi", stars = "stars", paid = "paid", skin = "skin", car = "car", best = "best" },
	courier = { done = "courier", stars = "cstars", paid = "cpaid", skin = "cskin", car = "ccar", best = "cbest" },
} :: any) :: { [string]: { [string]: string } }

function Jobs.fresh(): Record
	return { taxi = 0, stars = 0, paid = 1, skin = nil, car = nil, best = 0, vips = 0, visits = {}, courier = 0, cstars = 0, cpaid = 1, cskin = nil, ccar = nil, cbest = 0 }
end

function Jobs.clean(raw: any): Record
	local r = Jobs.fresh()
	if type(raw) ~= "table" then
		return r
	end
	local function n(v: any, lo: number, hi: number): number
		return if type(v) == "number" and v == v then math.clamp(math.floor(v), lo, hi) else lo
	end
	local rr = r :: any
	for _, f in Jobs.FIELDS do
		rr[f.done] = n(raw[f.done], 0, 1e9)
		rr[f.stars] = n(raw[f.stars], 0, 1e10)
		rr[f.paid] = n(raw[f.paid], 1, Jobs.TOP_RANK)
		rr[f.skin] = if raw[f.skin] == true then true else nil
		rr[f.car] = if raw[f.car] == true then true else nil
		rr[f.best] = n(raw[f.best], 0, 1e6)
	end
	r.vips = n(raw.vips, 0, 1e9)
	if type(raw.visits) == "table" then
		for id, v in raw.visits do
			if type(id) == "string" and Jobs.BY_RIDER[id] then
				r.visits[id] = n(v, 0, 1e9)
			end
		end
	end
	return r
end

-- Two records of the same driver (two servers): the bigger of each count.
function Jobs.merge(a: Record, b: Record): Record
	local r = Jobs.fresh() :: any
	local aa, bb = a :: any, b :: any
	for _, f in Jobs.FIELDS do
		for _, k in { f.done, f.stars, f.paid, f.best } do
			r[k] = math.max(aa[k], bb[k])
		end
		for _, k in { f.skin, f.car } do
			r[k] = if aa[k] or bb[k] then true else nil
		end
	end
	r.vips = math.max(a.vips, b.vips)
	for id, v in a.visits do
		r.visits[id] = v
	end
	for id, v in b.visits do
		r.visits[id] = math.max(r.visits[id] or 0, v)
	end
	return r
end

-- The rank prizes now due on a record (ranks past `paid` up to its rank), in order. The skin and
-- the car only once `has(id)` says the game has them (else they wait, and `paid` stops short of
-- them only for those: the gems and titles past them still come). kind: "taxi" (nil) or "courier".
function Jobs.due(rec: Record, has: (kind: string, id: string) -> boolean, kind: string?): { { rank: number, prize: Prize } }
	local out = {}
	local f = Jobs.FIELDS[kind or "taxi"] or Jobs.FIELDS.taxi
	local rr = rec :: any
	local prizes = Jobs.prizesOf(kind)
	local rank = Jobs.rankOf(rr[f.done])
	for i = 2, rank do
		local p = prizes[i]
		if p then
			local newRank = i > rr[f.paid]
			local wantSkin = p.skin ~= nil and not rr[f.skin] and has("skin", p.skin :: string)
			local wantCar = p.car ~= nil and not rr[f.car] and has("car", p.car :: string)
			if newRank or wantSkin or wantCar then
				local give: Prize = {}
				if newRank then
					give.gems, give.title, give.light = p.gems, p.title, p.light
				end
				if wantSkin then
					give.skin = p.skin
				end
				if wantCar then
					give.car = p.car
				end
				if give.gems or give.title or give.light or give.skin or give.car then
					table.insert(out, { rank = i, prize = give })
				end
			end
		end
	end
	return out
end

-- The weekly TOP CABBIE board: stars earned this week.
Jobs.BOARD_TOP = 10

---------------------------------------------------------------------------------------------------
-- The GPS line for a fare (client/Taxi hands it to client/CityGps): the way along the streets from
-- world (x, z) to a stop, in either city and across the highway between them, as world { x, y, z }
-- points on the road, kept LANE right of the street's middle and rounded at the corners like
-- shared/CityRoute's line. Empty when (x, z) is nowhere near either city's streets.

Jobs.LANE = 5.5
Jobs.BEND = 16
Jobs.BEND_STEPS = 6
Jobs.NEAR_CITY = 90 -- this far outside a city's streets still counts as in it (its edge roads)

-- Which city's streets (x, z) is on or by, or "highway", or nil.
function Jobs.cityAt(x: number, z: number): string?
	local d = CityStreets.at(x, z, Jobs.NEAR_CITY)
	if d then
		return d.name
	end
	local u, v = Metro.toCity(x, z)
	if math.abs(u) <= Metro.HIGHWAY_HALF + 8 and v >= Metro.HIGHWAY_FROM - 40 and v <= Metro.V0 + 1 then
		return "highway"
	end
	if Jobs.onFarmRoad(x, z) then
		return "farm"
	end
	return nil
end

-- Local street points (the district's frame) into world centre-line points on its road.
local function toWorldPts(d: any, pts: { { number } }, out: { { number } })
	for _, p in pts do
		local x, z = CityStreets.toWorld(d, p[1], p[2])
		local y = d.y
		if d.name == "meridian" then
			local CityRoute = shared("CityRoute")
			y = CityRoute.groundY(p[1], p[2])
		end
		local last = out[#out]
		if not last or math.abs(last[1] - x) + math.abs(last[3] - z) > 0.5 then
			table.insert(out, { x, y, z })
		end
	end
end

-- The highway's middle, Meridian's end to Highvale's (or back), as world points on its deck.
local function highwayPts(toMeridian: boolean, out: { { number } })
	local from, to = Metro.HIGHWAY_FROM, Metro.V0
	local n = math.max(2, math.ceil((to - from) / 40))
	local pts = {}
	for q = 0, n do
		local v = from + (to - from) * q / n
		local x, z = Metro.toWorld(0, v)
		table.insert(pts, { x, Metro.highwayY(v), z })
	end
	if not toMeridian then
		local r = {}
		for k = #pts, 1, -1 do
			table.insert(r, pts[k])
		end
		pts = r
	end
	for _, p in pts do
		table.insert(out, p)
	end
end

-- The farm roads' points into world centre-line points ({ x, z, y } road points to { x, y, z }).
local function pushRoad(out: { { number } }, q: { number })
	local last = out[#out]
	if not last or math.abs(last[1] - q[1]) + math.abs(last[3] - q[2]) > 0.5 then
		table.insert(out, { q[1], q[3], q[2] })
	end
end

-- From Highvale's inner corner out to farm stop t: along its avenue, then the loop.
local function farmTail(t: Stop, out: { { number } })
	local net = farmNet()
	local axis = (t :: any).exit
	for _, q in net.avenues[axis] do
		pushRoad(out, q)
	end
	local i, j = net.meet[axis], t.lx
	local step = if j >= i then 1 else -1
	for k = i, j, step do
		pushRoad(out, net.loop[k])
	end
end

-- Where world (x, z) is on the farm roads: ("loop", index) or ("x"/"z", the avenue's index).
local function farmSpot(x: number, z: number): (string, number)
	local net = farmNet()
	local where, at, bd = "loop", net.lo, math.huge
	for k = math.max(1, net.lo), math.min(#net.loop, net.hi) do
		local q = net.loop[k]
		local d = (q[1] - x) ^ 2 + (q[2] - z) ^ 2
		if d < bd then
			where, at, bd = "loop", k, d
		end
	end
	for axis, a in net.avenues do
		for k, q in a do
			local d = (q[1] - x) ^ 2 + (q[2] - z) ^ 2
			if d < bd then
				where, at, bd = axis, k, d
			end
		end
	end
	return where, at
end

-- From world (x, z) on the farm roads back to Highvale's inner corner.
local function farmHead(x: number, z: number, out: { { number } })
	local net = farmNet()
	local where, at = farmSpot(x, z)
	local axis = where
	if where == "loop" then
		axis = if loopLen(net, net.meet.x, at) <= loopLen(net, net.meet.z, at) then "x" else "z"
		local m = net.meet[axis]
		local step = if m >= at then 1 else -1
		for k = at, m, step do
			pushRoad(out, net.loop[k])
		end
		at = #net.avenues[axis]
	end
	local a = net.avenues[axis]
	for k = at, 1, -1 do
		pushRoad(out, a[k])
	end
end

-- One city's leg: local (fx, fz) to (tx, tz) along its streets, as world points onto `out`.
local function leg(out: { { number } }, city: string, fx: number, fz: number, tx: number, tz: number)
	local Chase = shared("Chase")
	local d = districtOf(city)
	local sx, sz = Chase.toStreet(d, fx, fz)
	local pts = Chase.route(d, fx, fz, tx, tz)
	table.insert(pts, 1, { sx, sz })
	toWorldPts(d, pts, out)
end

-- The centre line (world points) from world (x, z) to stop t, or nil.
function Jobs.wayMiddle(x: number, z: number, t: Stop): { { number } }?
	local here = Jobs.cityAt(x, z)
	if not here then
		return nil
	end
	local out: { { number } } = {}
	if here == "farm" then
		local net = farmNet()
		local where, at = farmSpot(x, z)
		if t.city == "farm" and where == "loop" and (t :: any).exit == (if loopLen(net, net.meet.x, at) <= loopLen(net, net.meet.z, at) then "x" else "z") then
			-- (Along the loop from one farm to the next.)
			local step = if t.lx >= at then 1 else -1
			for k = at, t.lx, step do
				pushRoad(out, net.loop[k])
			end
			return out
		end
		farmHead(x, z, out)
		if t.city == "farm" then
			farmTail(t, out)
			return out
		end
		local cx, cz = cornerLocal()
		if t.city == "highvale" then
			leg(out, "highvale", cx, cz, t.lx, t.lz)
		else
			local hx, hz = highwayEnd("highvale")
			leg(out, "highvale", cx, cz, hx, hz)
			highwayPts(true, out)
			local bx, bz = highwayEnd(t.city)
			leg(out, t.city, bx, bz, t.lx, t.lz)
		end
		return out
	end
	if t.city == "farm" then
		-- (To Highvale's inner corner, then out along the farm roads.)
		local cx, cz = cornerLocal()
		local corner = { city = "highvale", lx = cx, lz = cz } :: any
		local to = Jobs.wayMiddle(x, z, corner) or {}
		farmTail(t, to)
		return to
	end
	if here == "highway" then
		-- (On the highway: on to whichever end the stop's city is.)
		highwayPts(t.city == "meridian", out)
		local hx, hz = highwayEnd(t.city)
		leg(out, t.city, hx, hz, t.lx, t.lz)
		-- (Start from where you are along it: drop the points behind you.)
		local best, bk = math.huge, 1
		for k, p in out do
			local dd = (p[1] - x) ^ 2 + (p[3] - z) ^ 2
			if dd < best then
				best, bk = dd, k
			end
		end
		local trimmed = {}
		for k = bk, #out do
			table.insert(trimmed, out[k])
		end
		return trimmed
	end
	local d = districtOf(here)
	local lx, lz = CityStreets.toLocal(d, x, z)
	if here == t.city then
		leg(out, here, lx, lz, t.lx, t.lz)
		return out
	end
	local hx, hz = highwayEnd(here)
	leg(out, here, lx, lz, hx, hz)
	highwayPts(t.city == "meridian", out)
	local bx, bz = highwayEnd(t.city)
	leg(out, t.city, bx, bz, t.lx, t.lz)
	return out
end

-- A centre line kept LANE to its right and rounded at the corners (world points with heights).
function Jobs.lane(pts: { { number } }): { { number } }
	local n = #pts
	if n < 2 then
		return {}
	end
	local rights = {}
	for k = 1, n - 1 do
		local dx, dz = pts[k + 1][1] - pts[k][1], pts[k + 1][3] - pts[k][3]
		local len = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
		-- (Facing -z, right is +x.)
		rights[k] = { -dz / len, dx / len }
	end
	local L = Jobs.LANE
	local off = {}
	for k = 1, n do
		local r1 = rights[math.max(1, k - 1)]
		local r2 = rights[math.min(n - 1, k)]
		local mx, mz = r1[1] + r2[1], r1[2] + r2[2]
		local m = math.sqrt(mx * mx + mz * mz)
		local ox, oz
		if m < 1e-3 then
			ox, oz = r1[1] * L, r1[2] * L
		else
			mx, mz = mx / m, mz / m
			local c = math.max(0.2, mx * r1[1] + mz * r1[2])
			ox, oz = mx * L / c, mz * L / c
		end
		off[k] = { pts[k][1] + ox, pts[k][2], pts[k][3] + oz }
	end
	local out: { { number } } = { off[1] }
	for k = 2, n - 1 do
		local p, a, b = off[k], off[k - 1], off[k + 1]
		local ix, iz = p[1] - a[1], p[3] - a[3]
		local ox, oz = b[1] - p[1], b[3] - p[3]
		local li, lo = math.sqrt(ix * ix + iz * iz), math.sqrt(ox * ox + oz * oz)
		local t = math.min(Jobs.BEND, li * 0.45, lo * 0.45)
		-- (Straight on, or too short to round: as it is.)
		local turn = if li > 1e-6 and lo > 1e-6 then (ix * ox + iz * oz) / (li * lo) else 1
		if t < 1 or turn > 0.995 then
			table.insert(out, p)
			continue
		end
		local s0 = { p[1] - ix / li * t, p[3] - iz / li * t }
		local s1 = { p[1] + ox / lo * t, p[3] + oz / lo * t }
		for q = 0, Jobs.BEND_STEPS do
			local f = q / Jobs.BEND_STEPS
			local g = 1 - f
			table.insert(out, {
				g * g * s0[1] + 2 * g * f * p[1] + f * f * s1[1],
				p[2],
				g * g * s0[2] + 2 * g * f * p[3] + f * f * s1[2],
			})
		end
	end
	table.insert(out, off[n])
	return out
end

-- The GPS line from world (x, z) to stop t (see above), ending at the stop's kerb spot.
function Jobs.way(x: number, z: number, t: Stop): { { number } }
	local mid = Jobs.wayMiddle(x, z, t)
	if not mid or #mid < 1 then
		return {}
	end
	local out = Jobs.lane(mid)
	if #out == 0 then
		out = { { mid[1][1], mid[1][2], mid[1][3] } }
	end
	-- (Ends where the car stops, by the rider: the kerb spot is on the street's near side.)
	table.insert(out, { t.cx, t.cy, t.cz })
	return out
end

return Jobs
