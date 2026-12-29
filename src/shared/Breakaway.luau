--!strict
-- The Breakaway: the car nobody can catch (Kegan, 2026-12-29, "Build it as planned"). A driverless
-- red racer that snapped its tow chain roams the whole map, day and night, about ten minutes in each
-- of five places, then drives on to the next:
--
--   1 Country Loop   2 The Farms   3 Velora   4 Snowcrest   5 Sundown Badlands
--
-- Its tyre marks, its sparking chain and the map's last sighting give it away. Get near and it bolts;
-- keep up until its tank runs dry and a link of its chain breaks off for you: one link a day, one from
-- each place. With all five the next chase is the last: run it dry, pull alongside, leap into its seat
-- and hold it on the road for fifteen seconds.
--
-- Everyone on a server sees the same car in the same place (server/Breakaway drives it, client/Breakaway
-- draws it); everyone who keeps up earns their own link.
--
-- Prizes (Kegan's, approved 2026-12-29): each link 15,000 coins and 150 gems; the catch the Breakaway
-- (145 PI), 700,000 coins, 7,000 gems, the Flying Sparks aura (x2 luck) and the UNCATCHABLE title;
-- caught again, once a day, 2,500 coins and 10 gems.
--
-- Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local CarFeel = shared("CarFeel")
local Metro = shared("Metro")
local Desert = shared("Desert")
local Snowcrest = shared("Snowcrest")
local WorldRoute = shared("WorldRoute")
local CityStreets = shared("CityStreets")

local Breakaway = {}

Breakaway.NAME = "The Breakaway"
Breakaway.CAR = "breakaway"
Breakaway.AURA = "flyingsparks"
Breakaway.TITLE = "Uncatchable"
Breakaway.COLOR = "#ffb020" -- its sparks, its tank's bar

Breakaway.LINK_PAY = { coins = 15000, gems = 150 }
Breakaway.PRIZE = { car = Breakaway.CAR, aura = Breakaway.AURA, coins = 700000, gems = 7000 }
Breakaway.AGAIN_PAY = { coins = 2500, gems = 10 }

-- What's kept with the player's side quests (server/SideQuests state; bigger wins).
Breakaway.SEEN_KEY = "breakaway.seen" -- they've been near it once
Breakaway.DAY_KEY = "breakaway.day" -- the day of the last link
Breakaway.WON_KEY = "breakaway.won" -- it's theirs
Breakaway.AGAIN_KEY = "breakaway.again" -- the day of the last catch
function Breakaway.linkKey(place: number): string
	return `breakaway.l{place}`
end
-- How many links they have, as flags for the quest's steps ("breakaway.n3": three or more).
function Breakaway.countKey(n: number): string
	return `breakaway.n{n}`
end

-- ---- The rules ------------------------------------------------------------------------------------

Breakaway.DWELL = 600 -- seconds in each place
Breakaway.CRUISE = 52 -- studs a second, looking for trouble
Breakaway.TRAVEL = 230 -- and flat out between places (nobody can follow it there)
Breakaway.NOTICE = 110 -- a car this near makes it bolt
Breakaway.KEEP = 190 -- further behind than this is losing it
Breakaway.LOSE = 8 -- seconds too far behind: it gets away
Breakaway.TANK = 60 -- seconds of keeping up that run its tank dry
Breakaway.REST = 5 -- seconds after a chase before it bolts from the same car again
Breakaway.FINAL_PI = 100 -- its pace on the last chase
Breakaway.LEAP = 30 -- how near its side to leap across
Breakaway.LEAP_TIME = 30 -- seconds it splutters along with an empty tank before it gets away
Breakaway.LEAP_PACE = 62 -- studs a second, spluttering
Breakaway.HOLD = 15 -- seconds in its seat, on the road, to tame it
Breakaway.HOLD_WIDE = 26 -- further from the way it's going than this is off the road
Breakaway.HOLD_SLOW = 26 -- slower than this for a moment and it throws you
Breakaway.HOLD_GRACE = 1.6 -- seconds off the road (or too slow) before it does
Breakaway.GONE = 60 -- seconds after it's caught before it breaks loose again

export type Place = {
	id: string,
	name: string, -- as signs and the map have it
	at: string, -- "in the Farms"
	pi: number, -- the car it takes
	trick: string,
	region: string?,
}
Breakaway.PLACES = {
	{ id = "country", name = "Country Loop", at = "on the Country Loop", pi = 50, trick = "Watch out: it spins round and doubles back!" },
	{ id = "farms", name = "Farms", at = "in the Farms", pi = 60, trick = "It cuts through the corn and leaps the ditches!" },
	{ id = "velora", name = "Velora", at = "in Velora", pi = 70, trick = "It weaves through the traffic and dives round every corner!" },
	{ id = "snowcrest", name = "Snowcrest", at = "in Snowcrest", pi = 80, trick = "It slides for miles on the frozen lake!" },
	{ id = "badlands", name = "Sundown Badlands", at = "in the Sundown Badlands", pi = 90, trick = "It hides in its dust and jumps the canyon!" },
} :: { Place }

-- The day a moment (Unix ms) is in: links and catches start afresh at midnight UTC, as the game's
-- other daily things do.
function Breakaway.day(ms: number): number
	return math.floor(ms / 86400000)
end

-- What a chase would be for, from a player's saved state: "link" (this place's), "final" (they have
-- all five, or it's theirs already), or nil and why not: "today" (a link won today), "have" (this
-- place's link is theirs: another place), "again" (caught once more today already).
function Breakaway.chaseFor(st: { [string]: number }, place: number, day: number): (string?, string?)
	if st[Breakaway.WON_KEY] then
		if (st[Breakaway.AGAIN_KEY] or 0) >= day then
			return nil, "again"
		end
		return "final", nil
	end
	local n = Breakaway.links(st)
	if n >= #Breakaway.PLACES then
		return "final", nil
	end
	if (st[Breakaway.DAY_KEY] or 0) >= day then
		return nil, "today"
	end
	if st[Breakaway.linkKey(place)] then
		return nil, "have"
	end
	return "link", nil
end

function Breakaway.links(st: { [string]: number }): number
	local n = 0
	for k in Breakaway.PLACES do
		if st[Breakaway.linkKey(k)] then
			n += 1
		end
	end
	return n
end

-- The player's state for their own screen: a bit for each link, the last link's day, whether it's
-- theirs, the last catch's day, whether they've seen it.
function Breakaway.encode(st: { [string]: number }): string
	local bits = ""
	for k in Breakaway.PLACES do
		bits ..= if st[Breakaway.linkKey(k)] then "1" else "0"
	end
	return `{bits},{st[Breakaway.DAY_KEY] or 0},{if st[Breakaway.WON_KEY] then 1 else 0},{st[Breakaway.AGAIN_KEY] or 0},{if st[Breakaway.SEEN_KEY] then 1 else 0}`
end
function Breakaway.decode(s: any): { [string]: number }
	local st: { [string]: number } = {}
	if type(s) ~= "string" then
		return st
	end
	local p = string.split(s, ",")
	for k in Breakaway.PLACES do
		if string.sub(p[1], k, k) == "1" then
			st[Breakaway.linkKey(k)] = 1
		end
	end
	for i, key in { Breakaway.DAY_KEY, Breakaway.WON_KEY, Breakaway.AGAIN_KEY, Breakaway.SEEN_KEY } do
		local v = tonumber(p[i + 1]) or 0
		if v > 0 then
			st[key] = v
		end
	end
	return st
end

-- ---- Its ways round each place ---------------------------------------------------------------------

local STEP = 8 -- studs between a way's points

type Flat = { { number } }

-- A line through corners { across, along, radius? } rounded off, a point about every STEP studs.
local function round(list: Flat, closed: boolean, r0: number): Flat
	local n = #list
	local out: Flat = {}
	local function line(ax: number, az: number, bx: number, bz: number)
		local d = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local m = math.max(1, math.floor(d / STEP + 0.5))
		for k = 1, m do
			table.insert(out, { ax + (bx - ax) * k / m, az + (bz - az) * k / m })
		end
	end
	local px: number?, pz: number? = nil, nil
	local function go(x: number, z: number)
		if px and pz then
			if (x - px) ^ 2 + (z - pz) ^ 2 > 0.25 then
				line(px, pz, x, z)
			end
		else
			table.insert(out, { x, z })
		end
		px, pz = x, z
	end
	for i = 1, n do
		local p = list[i]
		local a, b = list[(i - 2) % n + 1], list[i % n + 1]
		if not closed and (i == 1 or i == n) then
			go(p[1], p[2])
			continue
		end
		local ux, uz = a[1] - p[1], a[2] - p[2]
		local vx, vz = b[1] - p[1], b[2] - p[2]
		local ul, vl = math.sqrt(ux * ux + uz * uz), math.sqrt(vx * vx + vz * vz)
		ux, uz, vx, vz = ux / ul, uz / ul, vx / vl, vz / vl
		local cos = math.clamp(ux * vx + uz * vz, -1, 1)
		local half = math.acos(cos) / 2
		if half > math.pi / 2 - 0.02 then
			go(p[1], p[2])
			continue
		end
		-- (How far back along each side the bend starts, never past its middle.)
		local cut = math.min((p[3] or r0) / math.tan(half), ul * 0.48, vl * 0.48)
		local r = cut * math.tan(half)
		local sx, sz, ex, ez = p[1] + ux * cut, p[2] + uz * cut, p[1] + vx * cut, p[2] + vz * cut
		go(sx, sz)
		local mx, mz = ux + vx, uz + vz
		local ml = math.sqrt(mx * mx + mz * mz)
		local reach = r / math.sin(half)
		local cx, cz = p[1] + mx / ml * reach, p[2] + mz / ml * reach
		local a0, a1 = math.atan2(sz - cz, sx - cx), math.atan2(ez - cz, ex - cx)
		local sweep = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
		local m = math.max(1, math.ceil(math.abs(sweep) * r / STEP))
		for k = 1, m do
			local t = a0 + sweep * k / m
			table.insert(out, { cx + math.cos(t) * r, cz + math.sin(t) * r })
		end
		px, pz = ex, ez
	end
	if closed then
		go(out[1][1], out[1][2])
		table.remove(out) -- (the first point again)
	end
	return out
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A way: points { x, y, z }, how far along each is, and what it does where. (A closed one's last
-- point leads back to its first.)
export type Mark = { s: number, len: number, what: string } -- "corn" | "leap" | "jump" | "ice" | "dust"
export type Way = {
	x: { number },
	y: { number },
	z: { number },
	s: { number },
	len: number,
	closed: boolean,
	marks: { Mark },
	limits: { [number]: { number } }, -- by PI: how fast it takes each point
}

local function way(pts: { { number } }, closed: boolean): Way
	local w: Way = { x = {}, y = {}, z = {}, s = {}, len = 0, closed = closed, marks = {}, limits = {} }
	local s = 0
	for i, p in pts do
		if i > 1 then
			s += math.sqrt((p[1] - pts[i - 1][1]) ^ 2 + (p[3] - pts[i - 1][3]) ^ 2)
		end
		w.x[i], w.y[i], w.z[i], w.s[i] = p[1], p[2], p[3], s
	end
	if closed then
		local a, b = pts[#pts], pts[1]
		s += math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2)
	end
	w.len = s
	return w
end

local function lift(flat: Flat, toWorld: ((number, number) -> (number, number))?): { { number } }
	local out = {}
	for i, p in flat do
		local x, z = p[1], p[2]
		if toWorld then
			x, z = toWorld(x, z)
		end
		out[i] = { x, WorldRoute.ground(x, z), z }
	end
	return out
end

-- The Farms: right round the Farm Loop, off it into the corn where the fields come down to the road.
-- { the road's point at its middle, which side, how far in }: rows and rows of crops, and nothing
-- solid in the way (tools/check/roadblocks).
local HALF_CUT = 40 -- the road's points either side a cut takes
Breakaway.CUTS = {
	{ 420, -1, 110 }, { 600, 1, 110 }, { 935, 1, 170 }, { 1100, 1, 170 }, { 1320, 1, 110 }, { 1440, -1, 110 }, { 2020, 1, 110 }, { 2220, 1, 170 },
	{ 2615, -1, 110 }, { 2900, -1, 110 }, { 3160, -1, 110 }, { 3420, -1, 110 }, { 3560, 1, 110 }, { 4075, 1, 100 },
}
-- A farm ditch across each cut: muddy water between two earth banks, each a run up to its crest and
-- down its other side, so a slow car rolls over and a fast one flies.
Breakaway.DITCH = 22 -- crest to crest
Breakaway.BANK = 14 -- each bank's run up to its crest
Breakaway.BANK_IN = 8.5 -- and down its inside
Breakaway.BANK_H = 3.2
Breakaway.DITCH_HALF = 15 -- half its length, across the way

local function country(): Way
	local pts = {}
	local r = Landscape.ROADS[1]
	for i = 1, #r - 1 do
		pts[i] = { r[i][1], r[i][3], r[i][2] }
	end
	return way(pts, true)
end

local function farms(): Way
	local r = Landscape.ROADS[Landscape.FARM_ROAD]
	local n = #r - 1
	local off = table.create(n, 0)
	for _, c in Breakaway.CUTS do
		for k = -HALF_CUT, HALF_CUT do
			off[(c[1] + k) % n + 1] = c[2] * c[3] * smooth((1 - math.abs(k) / HALF_CUT) * 2.2)
		end
	end
	local pts = {}
	for i = 1, n do
		local a, b = r[(i - 2) % n + 1], r[i % n + 1]
		local tx, tz = b[1] - a[1], b[2] - a[2]
		local l = math.sqrt(tx * tx + tz * tz)
		local x, z = r[i][1] + tz / l * off[i], r[i][2] - tx / l * off[i]
		pts[i] = { x, if off[i] == 0 then r[i][3] else WorldRoute.ground(x, z), z }
	end
	local w = way(pts, true)
	for _, c in Breakaway.CUTS do
		local at = w.s[c[1] + 1]
		table.insert(w.marks, { s = at - 230, len = 460, what = "corn" })
		table.insert(w.marks, { s = at, len = Breakaway.DITCH, what = "leap" })
	end
	return w
end

-- Velora: a lap of the city's streets, zig-zagging between its towers.
-- (Metro's u, v.)
Breakaway.CITY = {
	{ 0, 9800 }, { -760, 9800 }, { -760, 10180 }, { -1520, 10180 }, { -1520, 10560 }, { -1900, 10560 },
	{ -1900, 10940 }, { -1520, 10940 }, { -1520, 11320 }, { -1140, 11320 }, { -1140, 11700 }, { 0, 11700 }, { 0, 11320 },
	{ 1140, 11320 }, { 1140, 10560 }, { 1900, 10560 }, { 1900, 9800 }, { 1140, 9800 }, { 1140, 9420 }, { 0, 9420 },
} :: Flat
Breakaway.WEAVE = 4.5 -- how far off the middle it weaves down a street
local WEAVE_LONG = 210

local function velora(): Way
	local w = way(lift(round(Breakaway.CITY, true, 30), Metro.toWorld), true)
	return w
end

-- Snowcrest: from the village down the lake road, out over Lake Glassmere's ice, and back through
-- the woods to Whitepine Pass's last bends. (Snowcrest's u, v.)
Breakaway.ICE = {
	{ 620, 9912, 120 }, { 880, 9930, 200 }, { 1180, 9930, 200 }, { 1385, 9845, 90 }, { 1345, 9650, 75 }, { 660, 9650, 90 }, { 560, 9580, 80 },
	{ 470, 9572, 100 }, { 390, 9567, 100 }, { 330, 9592, 80 }, { 240, 9640, 60 }, { 110, 9662, 60 },
} :: Flat

local function trackOf(F: any, road: Flat): Flat
	local out: Flat = {}
	for _, p in road do
		local u, v = F.frame(p[1], p[2])
		table.insert(out, { u, v })
	end
	return out
end
-- The part of a road's points from the nearest to a to the nearest to b.
local function between(list: Flat, a: { number }, b: { number }): Flat
	local function near(p: { number }): number
		local best, bestD = 1, math.huge
		for i, q in list do
			local d = (q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2
			if d < bestD then
				best, bestD = i, d
			end
		end
		return best
	end
	local i, j = near(a), near(b)
	local out: Flat = {}
	for k = i, j, if j >= i then 1 else -1 do
		table.insert(out, list[k])
	end
	return out
end
local function thin(list: Flat, every: number): Flat
	local out: Flat = {}
	for i, p in list do
		if i == 1 or i == #list or i % every == 0 then
			table.insert(out, p)
		end
	end
	return out
end
local function add(out: Flat, list: Flat)
	for _, p in list do
		local l = out[#out]
		if not l or (l[1] - p[1]) ^ 2 + (l[2] - p[2]) ^ 2 > 100 then
			table.insert(out, p)
		end
	end
end

local function snowcrest(): Way
	local S = Snowcrest
	local pass = trackOf(S, Landscape.WHITEPINE_ROAD)
	local lake = trackOf(S, Landscape.SNOW_ROADS.lake)
	local list: Flat = {}
	add(list, thin(between(lake, { -200, 9890 }, { 510, 9908 }), 3))
	add(list, Breakaway.ICE)
	add(list, thin(between(pass, { 8, 9712 }, { -200, 9866 }), 3))
	local w = way(lift(round(list, true, 60), S.toWorld), true)
	-- (Wherever it's on the ice it slides.)
	local from: number? = nil
	for i in w.x do
		local ice = S.grip(w.x[i], w.z[i]) < 0.9
		if ice and not from then
			from = w.s[i]
		elseif not ice and from then
			table.insert(w.marks, { s = from, len = w.s[i] - from, what = "ice" })
			from = nil
		end
	end
	return w
end

-- The Sundown Badlands: out along the Mesa Road, the canyon rally's track round Eagle Mesa and down
-- Rattlesnake Canyon, then over the Coyote Gorge by the broken bridge and home up the Gulch Road.
-- (The desert's u, v.)
Breakaway.BRIDGE = { u = 370, v = 10978 } -- the gorge's middle, where it jumps
Breakaway.GAP = 30 -- how much of the old bridge's middle is missing
Breakaway.BRIDGE_HALF = 11 -- its deck's half width
Breakaway.BRIDGE_REACH = 58 -- each end's foot, from the gorge's middle
Breakaway.BRIDGE_UP = 10 -- how high the end it jumps from stands over the ground
Breakaway.BRIDGE_DOWN = 4 -- and the one it lands on

local function badlands(): Way
	local D = Desert
	local track, _ = D.trackPoints()
	local rally: Flat = {}
	for _, p in track do
		table.insert(rally, { p[1], p[2] })
	end
	local B = Breakaway.BRIDGE
	local list: Flat = {}
	add(list, thin(trackOf(D, Landscape.DESERT_ROADS.mesa), 4))
	add(list, thin(between(rally, { 548, 9996 }, { 425, 11324 }), 3))
	add(list, { { B.u + 8, 11338, 50 }, { B.u, 11220, 60 }, { B.u, B.v + 90 }, { B.u, B.v - 90 }, { B.u, 10760, 60 }, { 352, 10570, 60 } })
	add(list, thin(between(trackOf(D, Landscape.DESERT_ROADS.gulch), { 330, 10395 }, { 0, 9930 }), 4))
	local w = way(lift(round(list, true, 50), D.toWorld), true)
	local bx, bz = D.toWorld(B.u, B.v)
	local at, best = 0, math.huge
	for i in w.x do
		local d = (w.x[i] - bx) ^ 2 + (w.z[i] - bz) ^ 2
		if d < best then
			at, best = w.s[i], d
		end
	end
	table.insert(w.marks, { s = at, len = Breakaway.GAP, what = "jump" })
	-- (Over the gorge it's on the bridge, not down on the gorge's floor.)
	local R = Breakaway.BRIDGE_REACH + STEP
	local _, y0 = Breakaway.at(w, at - R)
	local _, y1 = Breakaway.at(w, at + R)
	for i in w.y do
		local d = w.s[i] - at
		if math.abs(d) < R then
			w.y[i] = y0 + (y1 - y0) * (d + R) / (2 * R)
		end
	end
	return w
end

-- How high the broken bridge's deck stands over the ground, d studs past the gorge's middle the way
-- it's jumped (before it: the end it leaves from, curving up; after: the one it lands on).
function Breakaway.deck(d: number): number
	local G, R = Breakaway.GAP / 2, Breakaway.BRIDGE_REACH
	if math.abs(d) >= R then
		return 0
	end
	local t = math.clamp((R - math.abs(d)) / (R - G), 0, 1)
	return if d < 0 then Breakaway.BRIDGE_UP * t ^ 1.5 else Breakaway.BRIDGE_DOWN * t
end
-- And a ditch's bank, d studs from the ditch's middle.
function Breakaway.bank(d: number): number
	local c = Breakaway.DITCH / 2
	d = math.abs(d)
	if d >= c then
		return Breakaway.BANK_H * math.max(0, 1 - (d - c) / Breakaway.BANK)
	end
	return Breakaway.BANK_H * math.max(0, 1 - (c - d) / Breakaway.BANK_IN)
end

-- What it flies over s along its way, going dir (1 or -1): how high it is over the ground there, and
-- how steeply it climbs (rise over run), or 0, 0.
function Breakaway.hop(w: Way, s: number, dir: number): (number, number)
	for _, m in w.marks do
		if m.what ~= "leap" and m.what ~= "jump" then
			continue
		end
		local d = (s - m.s + w.len / 2) % w.len - w.len / 2
		local jump = m.what == "jump"
		local reach = if jump then Breakaway.BRIDGE_REACH else Breakaway.DITCH / 2 + Breakaway.BANK
		if math.abs(d) >= reach then
			continue
		end
		local lip = if jump then Breakaway.GAP / 2 else Breakaway.DITCH / 2
		local floor = if jump then Breakaway.deck else Breakaway.bank
		if math.abs(d) >= lip then
			return floor(d), (floor(d + 0.5) - floor(d - 0.5)) * dir
		end
		-- (Through the air: an arc from one lip to the other.)
		local a, b = floor(-lip - 0.01), floor(lip + 0.01)
		local t = (d + lip) / (2 * lip)
		local up = if jump then 5 else 3.4
		return a + (b - a) * t + 4 * up * t * (1 - t), ((b - a) / (2 * lip) + 4 * up * (1 - 2 * t) / (2 * lip)) * dir
	end
	return 0, 0
end

local MAKE = { country, farms, velora, snowcrest, badlands }
local ways: { [number]: Way } = {}
-- Place k's way round, made the first time it's asked for.
function Breakaway.way(k: number): Way
	local w = ways[k]
	if not w then
		w = MAKE[k]()
		ways[k] = w
	end
	return w
end

-- The way from place k, left s along its own, to the next place (where that one's way starts): along
-- the world's roads, flat out. The server and every screen work out the same one.
local roads: { [string]: Way } = {}
function Breakaway.road(k: number, s: number): Way
	s = math.floor(s + 0.5) % math.ceil(Breakaway.way(k).len)
	local id = `{k}:{s}`
	local w = roads[id]
	if not w then
		local x, _, z = Breakaway.at(Breakaway.way(k), s)
		local tx, ty, tz = Breakaway.at(Breakaway.way(k % #Breakaway.PLACES + 1), 0)
		local pts = WorldRoute.find(x, z, { x = tx, z = tz })
		if #pts < 2 then
			local _, y = Breakaway.at(Breakaway.way(k), s)
			pts = { { x, y, z }, { tx, ty, tz } }
		end
		w = way(pts, false)
		roads = { [id] = w } -- (one at a time)
	end
	return w
end

-- Where it should be at a moment (seconds, the server's clock), and when it moves on: the same on
-- every server, so friends on different ones hunt in the same place.
function Breakaway.due(now: number): (number, number)
	local slot = math.floor(now / Breakaway.DWELL)
	return slot % #Breakaway.PLACES + 1, (slot + 1) * Breakaway.DWELL
end

-- Whether (x, z) is on a road or a street, any road: what counts as holding it on the road (its own
-- way through the corn and over the ice counts too: server/Breakaway).
function Breakaway.onRoad(x: number, z: number): boolean
	if Landscape.road(x, z) <= Breakaway.HOLD_WIDE then
		return true
	end
	local d = CityStreets.at(x, z)
	if not d then
		return false
	end
	local lx, lz = CityStreets.toLocal(d, x, z)
	for _, line in d.xs do
		if math.abs(lx - line) <= Breakaway.HOLD_WIDE then
			return true
		end
	end
	for _, line in d.zs do
		if math.abs(lz - line) <= Breakaway.HOLD_WIDE then
			return true
		end
	end
	return false
end

-- ---- Along a way -----------------------------------------------------------------------------------

-- The point before s along it, and how far on toward the next.
local function find(w: Way, s: number): (number, number, number)
	local n = #w.s
	if w.closed then
		s = s % w.len
	else
		s = math.clamp(s, 0, w.len)
	end
	local lo, hi = 1, n + 1
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if w.s[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local nextAt = if lo < n then w.s[lo + 1] else w.len
	local to = if lo < n then lo + 1 elseif w.closed then 1 else n
	local gap = nextAt - w.s[lo]
	return lo, to, if gap > 1e-6 then (s - w.s[lo]) / gap else 0
end

-- Where s along it is: x, y, z and the way it goes there (dx, dz, dy).
function Breakaway.at(w: Way, s: number): (number, number, number, number, number, number)
	local a, b, f = find(w, s)
	local x, y, z = w.x[a] + (w.x[b] - w.x[a]) * f, w.y[a] + (w.y[b] - w.y[a]) * f, w.z[a] + (w.z[b] - w.z[a]) * f
	local dx, dz, dy = w.x[b] - w.x[a], w.z[b] - w.z[a], w.y[b] - w.y[a]
	local l = math.sqrt(dx * dx + dz * dz)
	if l < 1e-6 then
		return x, y, z, 0, 1, 0
	end
	return x, y, z, dx / l, dz / l, dy / l
end

-- How far (x, z) is from the way, and where along it that is, looking `reach` studs either side of s
-- (everywhere: leave s out).
function Breakaway.nearest(w: Way, x: number, z: number, s: number?, reach: number?): (number, number)
	local n = #w.x
	local best, at = math.huge, 0
	local function try(i: number)
		local j = if i < n then i + 1 else 1
		if i == n and not w.closed then
			return
		end
		local dx, dz = w.x[j] - w.x[i], w.z[j] - w.z[i]
		local l2 = dx * dx + dz * dz
		if l2 < 1e-9 then
			return
		end
		local f = math.clamp(((x - w.x[i]) * dx + (z - w.z[i]) * dz) / l2, 0, 1)
		local d = (w.x[i] + dx * f - x) ^ 2 + (w.z[i] + dz * f - z) ^ 2
		if d < best then
			best, at = d, w.s[i] + math.sqrt(l2) * f
		end
	end
	if s then
		local i0 = find(w, s)
		local m = math.min(n // 2, math.ceil((reach or 200) / STEP) + 2)
		for k = -m, m do
			local i = i0 + k
			if w.closed then
				i = (i - 1) % n + 1
			elseif i < 1 or i > n then
				continue
			end
			try(i)
		end
	else
		for i = 1, n do
			try(i)
		end
	end
	return math.sqrt(best), at
end

local BRAKE = 60
local function bendSpeed(r: number): number
	local lo, hi = 5, 260
	for _ = 1, 24 do
		local mid = (lo + hi) / 2
		if mid / CarFeel.turnRate(mid) <= r then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

-- How fast a perfect driver in a car of this PI, boosting, takes each point (braking ahead of each
-- bend; the same bends either way round, so the slower of the two ways at each point).
function Breakaway.limits(w: Way, pi: number): { number }
	local got = w.limits[pi]
	if got then
		return got
	end
	local top = CarFeel.tune(pi).top * CarFeel.BOOST
	local n = #w.x
	local function wrap(i: number): number
		return if w.closed then (i - 1) % n + 1 else math.clamp(i, 1, n)
	end
	local lim = table.create(n, top)
	for i = 1, n do
		local a, c = wrap(i - 3), wrap(i + 3)
		local ab = math.sqrt((w.x[i] - w.x[a]) ^ 2 + (w.z[i] - w.z[a]) ^ 2)
		local bc = math.sqrt((w.x[c] - w.x[i]) ^ 2 + (w.z[c] - w.z[i]) ^ 2)
		local ca = math.sqrt((w.x[a] - w.x[c]) ^ 2 + (w.z[a] - w.z[c]) ^ 2)
		local cross = math.abs((w.x[i] - w.x[a]) * (w.z[c] - w.z[a]) - (w.z[i] - w.z[a]) * (w.x[c] - w.x[a]))
		if cross > 1e-6 then
			lim[i] = math.min(top, bendSpeed(ab * bc * ca / (2 * cross)) * 0.95)
		end
	end
	for _, m in w.marks do
		if m.what == "ice" then
			-- (A real car has less pull and bite out there, shared/Ice.)
			for i = 1, n do
				if (w.s[i] - m.s) % w.len < m.len then
					lim[i] = math.min(lim[i], top * 0.8)
				end
			end
		end
	end
	-- (Twice round a closed one, for the bends just past its first point.)
	for _ = 1, if w.closed then 2 else 1 do
		for i = n, 1, -1 do
			local j = wrap(i + 1)
			local gap = if j > i then w.s[j] - w.s[i] else w.len - w.s[i]
			lim[i] = math.min(lim[i], math.sqrt(lim[j] ^ 2 + 2 * BRAKE * gap))
		end
		for i = 1, n do
			local j = wrap(i - 1)
			local gap = if i > j then w.s[i] - w.s[j] else w.len - w.s[j]
			lim[i] = math.min(lim[i], math.sqrt(lim[j] ^ 2 + 2 * BRAKE * gap))
		end
	end
	w.limits[pi] = lim
	return lim
end

function Breakaway.limitAt(w: Way, s: number, pi: number): number
	local lim = Breakaway.limits(w, pi)
	local a, b, f = find(w, s)
	return lim[a] + (lim[b] - lim[a]) * f
end

-- How far to the side of its way it's weaving s along it, and how its nose is turned from the way it's
-- going there (radians): down Velora's streets and through the corn it weaves, on the ice it slides.
-- (Eased in and out over each mark, so nothing jumps.)
function Breakaway.weave(k: number, w: Way, s: number): (number, number)
	local function inside(what: string, ease: number): number
		local m, f = Breakaway.markAt(w, s, what)
		return if m then smooth(math.min(f, 1 - f) * m.len / ease) else 0
	end
	local id = Breakaway.PLACES[k] and Breakaway.PLACES[k].id
	-- (A whole number of weaves round the way, so its end meets its start.)
	local function wave(long: number, wide: number): (number, number)
		local a = 2 * math.pi * math.max(1, math.floor(w.len / long + 0.5)) / w.len
		return math.sin(a * s) * wide, math.cos(a * s) * wide * a
	end
	if id == "velora" then
		return wave(WEAVE_LONG, Breakaway.WEAVE)
	elseif id == "farms" then
		local m = Breakaway.markAt(w, s, "corn")
		if m then
			-- (Straight at the ditch in its middle.)
			local e = inside("corn", 80) * smooth((math.abs((s - m.s) % w.len - m.len / 2) - 40) / 70)
			local o, t = wave(170, 3)
			return o * e, t * e
		end
	elseif id == "snowcrest" then
		local e = inside("ice", 60)
		local o, t = wave(260, 5)
		return o * e, t * e + math.sin(2 * math.pi * s / 330) * 0.62 * e
	end
	return 0, 0
end

-- How hard it bucks under whoever's in its seat, t seconds in: how fast it swings its nose (radians a
-- second, + right). Slow at first, harder as it tires; always less than the wheel can answer.
function Breakaway.buck(t: number): number
	local much = 0.55 + 0.45 * smooth(t / Breakaway.HOLD)
	return much * smooth(t / 0.8) * (0.5 * math.sin(t * 2.3) + 0.3 * math.sin(t * 3.9 + 1.2))
end

-- How fresh its marks are s along its way (0 just laid, 1 all but gone), or nil where it hasn't been.
-- at, lo, hi: where it is and how far it's been either way, unwound (server/Breakaway's S, Lo, Hi).
Breakaway.TRAIL = 12000 -- studs of its way its marks last
function Breakaway.marks(w: Way, s: number, at: number, lo: number, hi: number): number?
	local most = math.min(Breakaway.TRAIL, w.len * 0.72)
	local back = at - (at - s) % w.len -- (the last time it was there, going on; and the next)
	local best: number? = nil
	for _, u in { back, back + w.len } do
		if u >= lo and u <= hi then
			local d = math.abs(at - u) / most
			if d <= 1 and (not best or d < best) then
				best = d
			end
		end
	end
	return best
end

-- What it does s along its way (which: "corn", "leap", "jump", "ice"): the mark it's in, or nil, and
-- how far into it (0 to 1).
function Breakaway.markAt(w: Way, s: number, what: string): (Mark?, number)
	for _, m in w.marks do
		if m.what == what then
			local d = (s - m.s) % w.len
			if d < m.len then
				return m, d / m.len
			end
		end
	end
	return nil, 0
end

return Breakaway
