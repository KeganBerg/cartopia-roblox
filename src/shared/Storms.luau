--!strict
-- Storm chasing (Kegan's approved plan, 2026-12-25): a tornado touches down in the farmland ring
-- four times a day, at random times (Kegan, 2026-12-26: they came every 15 minutes before): the same
-- storm at the same moment in every server, with nothing to keep in step: everything here is worked out from the storm's number and the server clock, so the
-- server and every client (and a player who joins halfway) agree on where it is, how big, and what
-- it has torn up.
--
--   index(t)        which storm (t: workspace:GetServerTimeNow(), seconds)
--   storm(i)        storm i: its EF rating, width and path
--   at(t)           where things stand now: the phase, the funnel's spot and width, what's next
--   wreck rules     which farm pieces a storm tears off, where they fly and land, when they're back
--
-- A storm runs LENGTH seconds from its start (FORM: the cloud builds over the start of its path;
-- TORNADO: the funnel down and moving along it; ROPE: it thins to a rope and lifts), then all is
-- calm until the next one. The path keeps to the farmland ring (Landscape.COUNTRY..REACH), crosses
-- the Farm Loop, and stays off the border cliffs, the corners (Downtown Highvale's among them), the
-- cliffside camps and the Storm Center.
--
-- Used by: client/Storms (cloud, funnel, rain, warning card), client/StormWreck (barns and farm
-- things torn apart and back), shared/StormCenter, shared/Places, server (Part 2: probes and pay).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		local folder = env.game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		return require(folder:WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")

local Storms = {}

-- ---- When ---------------------------------------------------------------------------------------

-- One storm in each quarter of the (UTC) day, at a random moment of its first 5 hours (picked by its
-- number, Storms.startOf): four a day, never less than an hour apart.
Storms.SLOT = 6 * 3600
Storms.SPREAD = 5 * 3600
Storms.FORM = 120 -- the cloud builds (2 min)
Storms.TORNADO = 240 -- the funnel is down (4 min)
Storms.ROPE = 60 -- it ropes out and lifts (1 min)
Storms.LENGTH = Storms.FORM + Storms.TORNADO + Storms.ROPE -- 7 min, then calm till the next
-- Torn-up farms come back this long after the storm that wrecked them has ended.
Storms.REBUILD = 15 * 60
-- The warning card goes up this long before touchdown (the whole forming phase).
Storms.WARN = Storms.FORM

-- ---- Ratings (the real Enhanced Fujita scale: Kegan, 2026-12-24) ---------------------------------

export type Rating = { ef: number, name: string, odds: number, pay: number, width: number, color: string, words: string }
Storms.RATINGS = {
	{ ef = 0, name = "EF0", odds = 30, pay = 1, width = 25, color = "#7ec8e3", words = "Light damage" },
	{ ef = 1, name = "EF1", odds = 28, pay = 1.25, width = 40, color = "#59c96b", words = "Moderate damage" },
	{ ef = 2, name = "EF2", odds = 20, pay = 1.5, width = 60, color = "#f2d43d", words = "Considerable damage" },
	{ ef = 3, name = "EF3", odds = 12, pay = 2, width = 80, color = "#f59a2f", words = "Severe damage" },
	{ ef = 4, name = "EF4", odds = 7, pay = 2.5, width = 100, color = "#e8463a", words = "Devastating damage" },
	{ ef = 5, name = "EF5", odds = 3, pay = 3.5, width = 120, color = "#b04ad8", words = "Incredible damage" },
} :: { Rating }

-- ---- The Storm Center ----------------------------------------------------------------------------
-- Dr. Rae's storm lab on the Farm Loop's east side, just south of where the east gorge road meets
-- it (shared/StormCenter builds it). A frame like a farm's: (ax, az) along the road, (ox, oz) away
-- from it (into the country), so -v faces the road; the lot's front edge LOT_FRONT from the middle.
local LOT = Landscape.STORM
Storms.CENTER_W = LOT.w -- along the road
Storms.CENTER_D = LOT.d -- deep
Storms.CENTER = { x = LOT.x, z = LOT.z, y = LOT.y, ax = LOT.ax, az = LOT.az, ox = LOT.ox, oz = LOT.oz, roadX = LOT.roadX, roadZ = LOT.roadZ }
-- Where Dr. Rae stands (frame u, v), at the lab's front steps.
Storms.RAE = { u = -19, v = 3 }

-- Dr. Rae, the storm chaser who runs it (a figure like the Side Quests' people: client/QuestFolk),
-- and her talk card (client/StoryTalk) the first time you come by and whenever you talk to her.
Storms.RAE_NAME = "Dr. Rae"
Storms.LOOKS = {
	rae = { skin = "#8d5524", shirt = "#2f80b8", pants = "#37474f", top = "jacket", coat = "#ff7a1a", hair = "bun", hairColour = "#2b1d14", glasses = true, hold = "clipboard", pose = "wave" },
}
Storms.CAST = {
	rae = { name = "Dr. Rae", colour = "#ff7a1a", look = "rae" },
}

-- A point (u, y, v) in the Storm Center's frame, in the world.
function Storms.centerPoint(u: number, v: number): (number, number)
	local C = Storms.CENTER
	return C.x + C.ax * u + C.ox * v, C.z + C.az * u + C.oz * v
end

-- Is (x, z) on the Storm Center's lot (or within pad studs of it)?
function Storms.atCenter(x: number, z: number, pad: number?): boolean
	local C = Storms.CENTER
	local dx, dz = x - C.x, z - C.z
	local u = dx * C.ax + dz * C.az
	local v = dx * C.ox + dz * C.oz
	local p = pad or 0
	return math.abs(u) <= Storms.CENTER_W / 2 + p and math.abs(v) <= Storms.CENTER_D / 2 + p
end

-- ---- Numbers from a seed (exact on every machine: bit32 only, no floating maths) ----------------

local function xorshift(x: number): number
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	return x
end

-- A number in [0, 1) from up to three whole numbers.
local function rand(a: number, b: number?, c: number?): number
	local x = bit32.band((a * 7919 + (b or 0) * 104729 + (c or 0) * 1299709 + 0x9E3779B9) % 4294967296, 0xFFFFFFFF)
	if x == 0 then
		x = 0x6D2B79F5
	end
	x = xorshift(xorshift(xorshift(x)))
	return x / 4294967296
end
Storms.rand = rand

-- ---- The storms ---------------------------------------------------------------------------------

export type Storm = {
	i: number,
	start: number, -- server time it begins (forming)
	touch: number, -- the funnel comes down
	lift: number, -- it starts roping out
	ends: number,
	rating: Rating,
	width: number,
	-- The path: N + 1 points, from where it touches down (s = 0) to where it ropes out (s = 1),
	-- and a little past that (ROPE_RUN) for the rope's last drift.
	xs: { number },
	zs: { number },
	side: number, -- 1 +x, 2 +z, 3 -x, 4 -z: the side of the ring it's on
	dx: number, -- which way it travels (unit)
	dz: number,
}

local N = 96
Storms.N = N
Storms.LENGTH_PATH = 1000 -- studs from touchdown to rope out (about 4 studs/s: a car catches it)
local ROPE_RUN = 0.12 -- the rope drifts on this much further (of the path) as it lifts
Storms.ROPE_RUN = ROPE_RUN
-- The band it keeps to: its middle's distance out from the world's middle (the larger of |x|, |z|).
local BAND_IN, BAND_OUT = 4950, 5590
local ALONG = 4600 -- and this far each way along a side from its middle (off the corners)
Storms.CAMP_CLEAR = 300 -- studs between the funnel's edge and a camp, or the Storm Center
Storms.BAND = { BAND_IN, BAND_OUT, ALONG }

-- ---- Extra storms (the owner's admin panel: server/LiveEvents kind "storm") ----------------------
-- When the timetable's storm i begins (server time, whole seconds).
function Storms.startOf(i: number): number
	return i * Storms.SLOT + math.floor(rand(i, 11) * Storms.SPREAD)
end

-- The timetable's latest storm that's begun by t.
local function slotAt(t: number): number
	local i = math.floor(t / Storms.SLOT)
	return if t < Storms.startOf(i) then i - 1 else i
end

-- One more tornado between the timetable's, of a rating the owner picked, in every server at once.
-- shared/HostEvents hands them over from the live events list. An extra has a number of its own
-- between its neighbours' (1234.000567: 567 s after storm 1234 began), which picks its path as any storm's
-- does. It holds the sky until `hold`: the timetable's next storm sits out if it would overlap.
export type Extra = { i: number, start: number, ef: number, hold: number, skips: number? }
local extras: { Extra } = {} -- oldest first; kept after they end, so the farms they wrecked stay wrecked

-- When an extra storm that starts at `start` gives the sky back, and the slot it makes sit out.
function Storms.holdFor(start: number): (number, number?)
	local ends = start + Storms.LENGTH
	local after = slotAt(start) + 1
	if ends > Storms.startOf(after) then
		return Storms.startOf(after) + Storms.LENGTH, after
	end
	return ends, nil
end

-- Adds the extra storm that starts at `start` (server time) with rating EF `ef` (once).
function Storms.addExtra(start: number, ef: number)
	start = math.floor(start)
	if start == Storms.startOf(slotAt(start)) then
		start += 1
	end
	for _, e in extras do
		if e.start == start then
			return
		end
	end
	local hold, skips = Storms.holdFor(start)
	local slot = slotAt(start)
	table.insert(extras, { i = (slot * 1000000 + start - Storms.startOf(slot)) / 1000000, start = start, ef = math.clamp(math.floor(ef), 0, 5), hold = hold, skips = skips })
	table.sort(extras, function(a, b)
		return a.start < b.start
	end)
	if #extras > 8 then
		table.remove(extras, 1)
	end
end

function Storms.clearExtras()
	table.clear(extras)
end

local function skipped(i: number): boolean
	for _, e in extras do
		if e.skips == i then
			return true
		end
	end
	return false
end

local function extraOf(i: number): Extra?
	for _, e in extras do
		if e.i == i then
			return e
		end
	end
	return nil
end

function Storms.index(t: number): number
	for _, e in extras do
		if t >= e.start and t < e.hold then
			return e.i
		end
	end
	return slotAt(t)
end

-- The timetable's next storm after t.
function Storms.nextIndex(t: number): number
	local i = slotAt(t) + 1
	while skipped(i) do
		i += 1
	end
	return i
end

-- The storms that began in the last `slots` slots before t's, and t's own, oldest first (the ones
-- that sat out for an extra left out).
function Storms.recent(t: number, slots: number): { number }
	local now = slotAt(t)
	local out: { number } = {}
	for i = now - slots, now do
		if not skipped(i) then
			table.insert(out, i)
		end
	end
	for _, e in extras do
		if e.start <= t and e.i > now - slots then
			table.insert(out, e.i)
		end
	end
	table.sort(out)
	return out
end

local function world(side: number, a: number, b: number): (number, number)
	if side == 1 then
		return a, b
	elseif side == 2 then
		return -b, a
	elseif side == 3 then
		return -a, -b
	end
	return b, -a
end

local bandFarms: () -> { any }

local function clear(xs: { number }, zs: { number }, width: number): boolean
	local need = Storms.CAMP_CLEAR + width / 2
	local C = Storms.CENTER
	for k = 1, #xs do
		local x, z = xs[k], zs[k]
		if (x - C.x) ^ 2 + (z - C.z) ^ 2 < (need + Storms.CENTER_W / 2) ^ 2 then
			return false
		end
		for _, c in Landscape.CAMPS do
			if (x - c.x) ^ 2 + (z - c.z) ^ 2 < need * need then
				return false
			end
		end
		-- (Off the border's scree and cliffs, and out of Downtown Highvale's corner.)
		if Landscape.rimDepth(x, z) < Landscape.RIM + width / 2 + 15 then
			return false
		end
		if Landscape.cityDistance(x, z) < 400 + width then
			return false
		end
	end
	return true
end

-- The farms a storm can make for: in the band and along a side (not the corners), each with its
-- side and where it stands across (a) and along (b) that side.
local band: { any }? = nil
bandFarms = function(): { any }
	if band then
		return band
	end
	local list = {}
	for _, f in Landscape.FARMS do
		for side = 1, 4 do
			-- (a, b) for this side: the inverse of world().
			local a, b
			if side == 1 then
				a, b = f.x, f.z
			elseif side == 2 then
				a, b = f.z, -f.x
			elseif side == 3 then
				a, b = -f.x, -f.z
			else
				a, b = -f.z, f.x
			end
			if a > BAND_IN + 40 and a < BAND_OUT - 30 and math.abs(b) < ALONG - 250 then
				table.insert(list, { farm = f, side = side, a = a, b = b })
			end
		end
	end
	band = list
	return list
end
Storms.bandFarms = bandFarms

local cache: { [number]: Storm } = {}
local cached = 0

function Storms.storm(i: number): Storm
	local got = cache[i]
	if got then
		return got
	end
	-- The rating.
	local extra = extraOf(i)
	local id = i
	if extra then
		-- (Whole numbers only go into the seed.)
		i = extra.start
	end
	local roll, acc = rand(i, 1) * 100, 0
	local rating = Storms.RATINGS[#Storms.RATINGS]
	for _, r in Storms.RATINGS do
		acc += r.odds
		if roll < acc then
			rating = r
			break
		end
	end
	if extra then
		rating = Storms.RATINGS[extra.ef + 1]
	end
	local width = rating.width
	-- The path: along one side of the ring, wandering in and out across the Farm Loop. Tried with
	-- the storm's next numbers until it keeps clear of everything (the first try nearly always does).
	local xs, zs = table.create(N + 1, 0) :: { number }, table.create(N + 1, 0) :: { number }
	local side, dir = 1, 1
	-- Each storm makes for a farm (a farm in its band, picked by its numbers): the path passes over
	-- it about halfway along, so every storm tears into at least one farmstead.
	local farms = bandFarms()
	for try = 0, 40 do
		local target = farms[1 + math.floor(rand(i, 2, try) * #farms) % #farms]
		side = target.side
		dir = if rand(i, 3, try) < 0.5 then -1 else 1
		local run = Storms.LENGTH_PATH * (1 + ROPE_RUN)
		local sF = 0.3 + rand(i, 4, try) * 0.4 -- where along the path it reaches the farm
		local b0 = target.b - dir * sF * Storms.LENGTH_PATH
		local amp = 110 + rand(i, 6, try) * 150
		local wave = 0.6 + rand(i, 7, try) * 0.9 -- how many times it swings in and out
		local ph = rand(i, 8, try) * math.pi * 2
		local mid = target.a - amp * math.sin(ph + sF * wave * math.pi * 2)
		local lo, hi = BAND_IN + width / 2, BAND_OUT - width / 2
		local fits = math.min(b0, b0 + dir * run) >= -ALONG and math.max(b0, b0 + dir * run) <= ALONG
		for k = 0, N do
			local s = k / N * (1 + ROPE_RUN)
			local b = b0 + dir * s * Storms.LENGTH_PATH
			local a = math.clamp(mid + amp * math.sin(ph + s * wave * math.pi * 2), lo, hi)
			local x, z = world(side, a, b)
			xs[k + 1], zs[k + 1] = x, z
		end
		if fits and clear(xs, zs, width) then
			break
		end
	end
	local ex, ez = world(side, 0, dir)
	local start = if extra then extra.start else Storms.startOf(i)
	i = id
	local s: Storm = {
		i = i,
		start = start,
		touch = start + Storms.FORM,
		lift = start + Storms.FORM + Storms.TORNADO,
		ends = start + Storms.LENGTH,
		rating = rating,
		width = width,
		xs = xs,
		zs = zs,
		side = side,
		dx = ex,
		dz = ez,
	}
	-- (Only a handful are ever wanted at once: the cache is emptied now and then.)
	cached += 1
	if cached > 32 then
		cache, cached = {}, 1
	end
	cache[i] = s
	return s
end

-- The path's point at s (0 touchdown .. 1 rope out .. 1 + ROPE_RUN).
function Storms.pathAt(s: Storm, k: number): (number, number)
	local f = math.clamp(k / (1 + ROPE_RUN), 0, 1) * N
	local a = math.floor(f)
	local b = math.min(N, a + 1)
	local w = f - a
	return s.xs[a + 1] + (s.xs[b + 1] - s.xs[a + 1]) * w, s.zs[a + 1] + (s.zs[b + 1] - s.zs[a + 1]) * w
end

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How far along its path the funnel is at time t (eased off the line at touchdown, so it doesn't
-- jump away; slowing as it ropes out).
function Storms.progress(s: Storm, t: number): number
	if t <= s.touch then
		return 0
	end
	if t <= s.lift then
		local k = (t - s.touch) / Storms.TORNADO
		-- (A gentle start over its first few seconds.)
		local ease = 8 / Storms.TORNADO
		if k < ease then
			return k * k / (2 * ease)
		end
		return (k - ease / 2) / (1 - ease / 2)
	end
	local k = math.clamp((t - s.lift) / Storms.ROPE, 0, 1)
	return 1 + ROPE_RUN * (1 - (1 - k) * (1 - k))
end

export type State = {
	i: number,
	storm: Storm,
	phase: string, -- "form" | "tornado" | "rope" | "calm"
	k: number, -- how far through the phase (0..1)
	x: number, -- the funnel's foot (or where it will come down)
	z: number,
	width: number, -- the funnel's width at the ground now (0 while forming / calm)
	cloud: number, -- the storm cloud's strength (0 calm .. 1 full)
	next: number, -- the next touchdown (server time)
}

-- Where everything stands at server time t.
function Storms.at(t: number): State
	local i = Storms.index(t)
	local s = Storms.storm(i)
	local into = t - s.start
	local phase, k = "calm", 0
	local width, cloud = 0, 0
	if into < Storms.FORM then
		phase, k = "form", into / Storms.FORM
		cloud = smooth(0, 0.8, k)
	elseif into < Storms.FORM + Storms.TORNADO then
		phase, k = "tornado", (into - Storms.FORM) / Storms.TORNADO
		-- (It comes down over its first 12 s.)
		width = s.width * (0.3 + 0.7 * smooth(0, 12, into - Storms.FORM))
		cloud = 1
	elseif into < Storms.LENGTH then
		phase, k = "rope", (into - Storms.FORM - Storms.TORNADO) / Storms.ROPE
		width = s.width * (0.25 + 0.75 * (1 - smooth(0, 0.6, k))) * (1 - smooth(0.75, 1, k))
		cloud = 1 - smooth(0.2, 1, k)
	else
		local quiet = Storms.startOf(Storms.nextIndex(t)) - s.ends
		k = math.clamp((t - s.ends) / math.max(quiet, 1), 0, 1)
	end
	local x, z = Storms.pathAt(s, Storms.progress(s, t))
	local nextTouch = if phase == "form" then s.touch else Storms.startOf(Storms.nextIndex(t)) + Storms.FORM
	return { i = i, storm = s, phase = phase, k = k, x = x, z = z, width = width, cloud = cloud, next = nextTouch }
end

-- Is the storm on (forming, down or roping out) at t?
function Storms.active(t: number): boolean
	local s = Storms.storm(Storms.index(t))
	return t - s.start < Storms.LENGTH
end

-- The closest the funnel's path (while it's down) comes to (x, z): the distance, the moment, and
-- the funnel's width then. kFrom/kTo: the path's sample range to look in (all of it if nil).
function Storms.closest(s: Storm, x: number, z: number): (number, number, number)
	local best, bk = math.huge, 0
	local last = math.floor(N / (1 + ROPE_RUN) + 0.5) -- the rope's drift does no damage
	for k = 0, last do
		local d = (s.xs[k + 1] - x) ^ 2 + (s.zs[k + 1] - z) ^ 2
		if d < best then
			best, bk = d, k
		end
	end
	-- Refined between the samples either side.
	local a, b = math.max(0, bk - 1), math.min(last, bk + 1)
	local ax, az, bx, bz = s.xs[a + 1], s.zs[a + 1], s.xs[b + 1], s.zs[b + 1]
	local vx, vz = bx - ax, bz - az
	local l2 = vx * vx + vz * vz
	local w = if l2 > 0 then math.clamp(((x - ax) * vx + (z - az) * vz) / l2, 0, 1) else 0
	local px, pz = ax + vx * w, az + vz * w
	local d = math.sqrt((px - x) ^ 2 + (pz - z) ^ 2)
	local sAt = (a + (b - a) * w) / N * (1 + ROPE_RUN)
	-- (Progress is nearly linear in time while it's down: inverted the same way.)
	local ease = 8 / Storms.TORNADO
	local kk = if sAt < ease / 2 then math.sqrt(sAt * 2 * ease) else sAt * (1 - ease / 2) + ease / 2
	local t = s.touch + kk * Storms.TORNADO
	return d, t, s.width
end

-- ---- What the wind tears up ---------------------------------------------------------------------
-- Farm pieces (shared/FarmProps, drawn by client/Farmland) by name: how readily the wind takes
-- each and how it goes. "fly": torn off and carried (roof panels, doors, boards, bales, buckets);
-- "heavy": only by the stronger storms (walls, posts, beams); "topple": falls over where it stands
-- (trees, the windmill's vane pole); "shatter": glass, gone; anything not named stays put (the
-- floors, footings, machinery, the animals, which just walk away from it all).
-- { how, chance at EF0 .. EF5 at the funnel's middle }
local C: { [string]: { any } } = {
	light = { "fly", { 0.35, 0.55, 0.75, 0.9, 1, 1 } },
	roof = { "fly", { 0.12, 0.35, 0.65, 0.85, 1, 1 } },
	board = { "fly", { 0.05, 0.2, 0.45, 0.7, 0.9, 1 } },
	heavy = { "fly", { 0, 0, 0.08, 0.35, 0.65, 0.9 } },
	topple = { "topple", { 0, 0.1, 0.3, 0.55, 0.8, 0.95 } },
	shatter = { "shatter", { 0.2, 0.45, 0.7, 0.9, 1, 1 } },
	inside = { "fly", { 0, 0, 0.05, 0.25, 0.55, 0.85 } },
}
Storms.CLASSES = C
local CLASS: { [string]: string } = {}
for name, cls in
	{
		-- Loose things in the yard.
		Bale = "light", Hay = "light", Straw = "light", Bucket = "light", MilkCan = "light", Barrow = "light", BarrowWheel = "light",
		BarrowHandle = "light", Mailbox = "light", Flag = "light", Feed = "light", Tool = "light", Lantern = "light", Crate = "light",
		Barrel = "light", Hat = "light", Shirt = "light", Sleeve = "light", Bib = "light", Brim = "light", Pumpkin = "light", Sack = "light",
		Tyre = "light", Ladder = "light", Rung = "light", Bench = "light", BenchLegs = "light", Trough = "light", Cart = "light",
		Scarecrow = "light", Coat = "light", Boot = "light", GateSign = "light", NameBoard = "light", Sign = "light",
		-- Roofs and their bits.
		Roof = "roof", CoopRoof = "roof", CupolaRoof = "roof", Cupola = "roof", Ridge = "roof", Eave = "roof", Fascia = "roof",
		Louvre = "roof", Rooster = "roof", ChimneyCap = "roof", Vane = "roof", Arrow = "roof", Shingle = "roof", Rib = "roof",
		-- Boards, doors and trim.
		Door = "board", BackDoor = "board", Shutter = "board", Board = "board", Trim = "board", Gate = "board", GateRail = "board",
		Rail = "board", RunRail = "board", Batten = "board", Patch = "board", Hatch = "board", NestLid = "board", Sill = "board",
		LoftRail = "board", Fence = "board", Wattle = "board", Lining = "board", Surround = "board", Step = "board",
		-- The structure: only the stronger storms.
		Wall = "heavy", Post = "heavy", RunPost = "heavy", Beam = "heavy", Brace = "heavy", Corner = "heavy", Gable = "heavy",
		Coop = "heavy", NestBox = "heavy", LeanTo = "heavy", Porch = "heavy", Chimney = "heavy", Column = "heavy", GatePost = "heavy",
		GateBeam = "heavy", LoftPost = "heavy", Loft = "heavy", Upstairs = "heavy", Ceiling = "heavy", Frame = "heavy", Ramp = "heavy",
		-- Glass.
		Window = "shatter", Glass = "shatter", Pane = "shatter", DoorGlass = "shatter",
		-- Things inside, once the walls and roof are going.
		Chair = "inside", ChairBack = "inside", ChairLegs = "inside", Table = "inside", TableLegs = "inside", TableLeg = "inside",
		Sofa = "inside", SofaArm = "inside", SofaBack = "inside", Cushion = "inside", Armchair = "inside", ArmBack = "inside",
		Rug = "inside", Lamp = "inside", LampShade = "inside", LampStand = "inside", Books = "inside", Book = "inside", Picture = "inside",
		Painting = "inside", Mat = "inside", Shelf = "inside", Mug = "inside", Bowl = "inside", Pot = "inside", Plant = "inside",
		Flowers = "inside", Jar = "inside", Bookcase = "inside", CoffeeTable = "inside", Saddle = "inside", SaddleRail = "inside",
		-- Falling over where they stand.
		Tree = "topple", VanePole = "topple", MailPost = "topple",
	} :: { [string]: string }
do
	CLASS[name] = cls
end
Storms.CLASS = CLASS

-- How far out from the funnel's middle the wind still does damage: the funnel's half width and
-- a ring of wind round it (wider for the stronger storms).
function Storms.reach(s: Storm): number
	return s.width / 2 + 30 + 10 * s.rating.ef
end

-- Farms that storm i can touch: { farm, d (closest the path comes to the farm's middle), t (when) }.
-- The farms holding this week's barn finds are left alone (their doors open for the car), and so
-- is every farm off the storm's side of the ring.
local FARM_R = 80 -- a farm's yard reaches about this far from its middle (FarmProps)
local hitsCache: { [number]: { any } } = {}
local hitsN = 0
local function hitsOf(i: number): { any }
	local cachedHits = hitsCache[i]
	if cachedHits then
		return cachedHits
	end
	local s = Storms.storm(i)
	local reach = Storms.reach(s)
	local got: { any } = {}
	for _, f in Landscape.FARMS do
		local d, t = Storms.closest(s, f.x, f.z)
		if d < reach + FARM_R then
			table.insert(got, { farm = f, d = d, t = t })
		end
	end
	hitsN += 1
	if hitsN > 16 then
		hitsCache, hitsN = {}, 1
	end
	hitsCache[i] = got
	return got
end

function Storms.farmHits(i: number, skip: { [number]: boolean }?): { any }
	local got = hitsOf(i)
	if not skip then
		return got
	end
	local out = {}
	for _, h in got do
		if not skip[h.farm.seed] then
			table.insert(out, h)
		end
	end
	return out
end

-- The storms that have a farm (by its seed) torn up at time t, oldest first, and when it's whole
-- again: every storm that hit it while it was still down pushes that back (Kegan: back 15 minutes
-- after the storm ends; hit again and the wait starts over). Empty when it's whole.
function Storms.wrecked(seed: number, t: number): ({ Storm }, number)
	-- (A wreck lasts LENGTH + REBUILD from its storm's start: the last two storms are all that can
	-- still have it down, and the one before them if a storm hit it again in between.)
	local chain: { Storm } = {}
	local back = 0
	for _, j in Storms.recent(t, 3) do
		local s = Storms.storm(j)
		local hit = false
		for _, h in Storms.farmHits(j) do
			if h.farm.seed == seed then
				hit = h.t <= t
				break
			end
		end
		if hit then
			if #chain > 0 and s.start >= back then
				-- (Whole again before this one came: an earlier wreck is over.)
				table.clear(chain)
			end
			table.insert(chain, s)
			back = s.ends + Storms.REBUILD
		end
	end
	if #chain == 0 or t >= back then
		return {}, 0
	end
	return chain, back
end

export type Fate = {
	how: string, -- "fly" | "topple" | "shatter"
	at: number, -- server time it's torn away
	time: number, -- seconds in the air
	high: number, -- how high it's carried (over where it started)
	lx: number, -- where it lands (world x, z; y found from the ground by the client)
	lz: number,
	turn: number, -- its turn on the ground (radians about up)
	tip: number, -- 0 flat on its face, 1 on its side, 2 on end (how it comes to rest)
	spin: number, -- how fast it tumbles (turns a second)
	orbit: number, -- how far round the funnel it's swung before it's flung out (radians)
	fall: number, -- topple: the way it falls (radians about up)
}

local function key(x: number): number
	return math.floor(x * 4 + 0.5) % 1000003
end

-- What storm s does to one farm piece: nil if it stands, or how it goes. name: its piece name; (x,
-- y, z): where it stands (world, so the same on every machine for the same farm); farmSeed: whose.
-- landing(x, z) -> boolean (optional): may a piece come down there? (Not on a road or in a lake:
-- the client asks Landscape; tests too.)
function Storms.fate(s: Storm, farmSeed: number, name: string, x: number, y: number, z: number, landing: ((x: number, z: number) -> boolean)?): Fate?
	local cls = CLASS[name]
	if not cls then
		return nil
	end
	local rule = C[cls]
	local reach = Storms.reach(s)
	local d, t = Storms.closest(s, x, z)
	if d > reach then
		return nil
	end
	local ef = s.rating.ef
	-- Strongest in the funnel; falling away over the wind ring round it.
	local core = s.width / 2
	local fall = if d <= core then 1 else 1 - smooth(core, reach, d) * 0.85
	local chance = rule[2][ef + 1] * fall
	local k1, k2 = key(x), key(z)
	local seed = (farmSeed % 100000) * 31 + key(y)
	if rand(s.i * 13 + k1, seed, k2) >= chance then
		return nil
	end
	local how = rule[1]
	local r = function(n: number): number
		return rand(s.i * 17 + n, seed + k1, k2 + n * 7)
	end
	-- Torn away as the funnel's edge reaches it (a little before its middle passes).
	local speed = Storms.LENGTH_PATH / Storms.TORNADO
	local at = t - math.max(0, (reach - d) / speed) * 0.5 + r(1) * 0.6
	-- Thrown along the way it travels and out to its side, the stronger storms further.
	local heavy = cls == "heavy" or cls == "inside"
	local far = (if heavy then 18 else 35) + (12 + 22 * ef) * (0.4 + r(2) * 0.9)
	if how == "shatter" then
		far = 0
	end
	-- (Which side of the path it's on: flung out that way.)
	local px, pz = Storms.pathAt(s, Storms.progress(s, t))
	local sx, sz = x - px, z - pz
	local sl = math.sqrt(sx * sx + sz * sz)
	if sl < 0.01 then
		sx, sz, sl = -s.dz, s.dx, 1
	end
	sx, sz = sx / sl, sz / sl
	local lx, lz = x, z
	local ok = how ~= "fly"
	if how == "fly" then
		for tries = 0, 5 do
			local fwd = 0.35 + r(3 + tries) * 0.9
			local out = 0.3 + r(9 + tries) * 0.7
			local dx, dz = s.dx * fwd + sx * out, s.dz * fwd + sz * out
			local dl = math.sqrt(dx * dx + dz * dz)
			lx, lz = x + dx / dl * far, z + dz / dl * far
			if not landing or landing(lx, lz) then
				ok = true
				break
			end
			far *= 0.75
		end
	end
	if not ok then
		-- Nowhere fit to land (all road or lake round it): carried off for good, then.
		how = "gone"
	end
	local high = if how == "fly" then (if heavy then 10 else 22) + (8 + 14 * ef) * r(15) else 0
	return {
		how = how,
		at = at,
		time = if how == "fly" or how == "gone" then 2.5 + r(16) * 2 + ef * 0.4 else if how == "topple" then 1.6 + r(16) else 0.3,
		high = high,
		lx = lx,
		lz = lz,
		turn = r(17) * math.pi * 2,
		tip = math.floor(r(18) * 3),
		spin = 0.6 + r(19) * 1.6,
		orbit = (0.6 + r(20) * 1.6) * math.pi,
		fall = math.atan2(s.dx + sx * 0.6, s.dz + sz * 0.6) + (r(21) - 0.5) * 0.8,
	}
end

-- The fastest a car can be lifted: within this much of the funnel's middle, the wind takes it
-- and sets it down again EJECT studs away, no harm done; but you're out of the chase for
-- OUT seconds: no probes, photos or core punch (Kegan, 2026-12-26: "Back in after 60 seconds").
-- What's been earned is kept, and probes already down still score. On foot the same.
Storms.LIFT_IN = 0.5 -- of the funnel's width
Storms.EJECT = 80
Storms.OUT = 60

-- Swept away by storm s at t: when you're back in. Too late for this one (it'd be roping out by
-- then), you're out until it ends.
function Storms.outUntil(s: Storm, t: number): number
	return if t + Storms.OUT < s.lift then math.ceil(t + Storms.OUT) else s.ends
end

-- Out until `out`, at t: when the chase is on again, and whether that's still this storm.
function Storms.chaseAgain(s: Storm, out: number, t: number): (number, boolean)
	if out < s.ends then
		return out, true
	end
	return Storms.at(math.max(t, s.ends)).next, false
end

-- ---- Chasing it: probes, photos, the core punch (Kegan's approved pay, 2026-12-25) -------------------

Storms.PROBES = 3 -- probes a storm (the Storm Kit adds a 4th and a 5th)
Storms.NEAR = 500 -- studs from the funnel: the PROBE and PHOTO buttons show, the radar card too
Storms.HIT = 60 -- the funnel's middle passes this close to a probe: a hit
Storms.DIRECT = 20 -- ... this close: a direct hit
Storms.PHOTO_REACH = 900 -- a photo of it counts from this far
Storms.CORE_RING = 30 -- the core: the ring this wide just outside the funnel
Storms.CORE_SECS = 5 -- seconds in it, in a car, for the core punch
-- Before the rating's multiplier (coins and XP; gems as they are).
Storms.PAY = {
	hit = { coins = 400, xp = 20 },
	direct = { coins = 900, xp = 40 },
	photo = { 200, 450, 900 }, -- coins for the storm's best photo, by stars
	core = { coins = 1200, gems = 5, bigGems = 15 }, -- 15 gems at EF4 and EF5
}
-- The Storm Kit, from Dr. Rae, for coins.
Storms.KIT = {
	{ id = "probe4", name = "4th Probe", price = 15000, words = "Carry 4 probes a storm" },
	{ id = "probe5", name = "5th Probe", price = 60000, words = "Carry 5 probes a storm", needs = "probe4" },
	{ id = "radar", name = "Radar Lock", price = 40000, words = "See the way it's heading" },
	{ id = "plating", name = "Heavy Plating", price = 100000, words = "Half the wind push in the core" },
}
Storms.KIT_BY = {} :: { [string]: any }
for i, k in Storms.KIT do
	k.bit = 2 ^ (i - 1)
	Storms.KIT_BY[k.id] = k
end

-- Coins, XP and gems for something done in a storm of rating r (ef 0..5).
function Storms.payFor(kind: string, ef: number, stars: number?): { coins: number, xp: number, gems: number }
	local mult = Storms.RATINGS[ef + 1].pay
	local function round(x: number): number
		return math.floor(x / 5 + 0.5) * 5
	end
	local P = Storms.PAY
	if kind == "hit" or kind == "direct" then
		local p = P[kind]
		return { coins = round(p.coins * mult), xp = round(p.xp * mult), gems = 0 }
	elseif kind == "photo" then
		return { coins = round(P.photo[math.clamp(stars or 1, 1, 3)] * mult), xp = 0, gems = 0 }
	elseif kind == "core" then
		return { coins = round(P.core.coins * mult), xp = 0, gems = if ef >= 4 then P.core.bigGems else P.core.gems }
	end
	return { coins = 0, xp = 0, gems = 0 }
end

-- Is a player caught, d studs from the funnel's middle?
function Storms.caught(st: State, d: number): boolean
	return st.phase == "tornado" and d < st.width * Storms.LIFT_IN
end

-- A photo's stars: how close you are and how square the funnel is in the frame (angle: degrees
-- between where the camera looks and the funnel's middle). 0: not a photo of it.
function Storms.photoStars(dist: number, angle: number): number
	if dist > Storms.PHOTO_REACH or angle > 30 then
		return 0
	end
	if dist < 220 and angle < 14 then
		return 3
	elseif dist < 480 then
		return 2
	end
	return 1
end

-- The closest the funnel's middle comes to (x, z) from time t on while it's down: the distance
-- and when. (math.huge if it's lifting already.)
function Storms.closestAfter(s: Storm, x: number, z: number, t: number): (number, number)
	local from = math.max(t, s.touch)
	if from >= s.lift then
		return math.huge, from
	end
	local best, bt = math.huge, from
	local step = 0.5
	local tt = from
	while tt <= s.lift do
		local px, pz = Storms.pathAt(s, Storms.progress(s, tt))
		local d = (px - x) ^ 2 + (pz - z) ^ 2
		if d < best then
			best, bt = d, tt
		end
		tt += step
	end
	return math.sqrt(best), bt
end

-- Probes a player carries a storm (their Storm Kit bits).
function Storms.probesFor(kit: number): number
	local n = Storms.PROBES
	if bit32.band(kit, Storms.KIT_BY.probe4.bit) ~= 0 then
		n += 1
	end
	if bit32.band(kit, Storms.KIT_BY.probe5.bit) ~= 0 then
		n += 1
	end
	return n
end

function Storms.hasKit(kit: number, id: string): boolean
	local k = Storms.KIT_BY[id]
	return k ~= nil and bit32.band(kit, k.bit) ~= 0
end

-- A player's storm record (server/Storms keeps it; their client reads it from the "Storm"
-- attribute): totals, the ratings seen (bits 0..5), the Storm Kit (bits), Dr. Rae's hello heard,
-- and the storm they last chased with what they've used of it.
export type Record = {
	hits: number,
	directs: number,
	cores: number,
	photos: number,
	seen: number,
	kit: number,
	hello: boolean,
	storm: number, -- the storm the next three, and `out`, are about
	used: number, -- probes dropped in it
	photo: number, -- the best photo's stars paid in it
	core: boolean, -- its core punch paid
	ms: number, -- the milestones given (MILESTONES[i].bit)
	out: number, -- swept away by it: no probes, photos or core punch till this server time (0: never)
}

function Storms.clean(raw: any): Record
	local r = if type(raw) == "table" then raw else {}
	local function n(v: any): number
		return if type(v) == "number" and v == v and v >= 0 then math.floor(v) else 0
	end
	return {
		hits = n(r.hits),
		directs = n(r.directs),
		cores = n(r.cores),
		photos = n(r.photos),
		seen = n(r.seen),
		kit = n(r.kit),
		hello = r.hello == true,
		-- (Not rounded: an extra storm's number has a part after the point.)
		storm = if type(r.storm) == "number" and r.storm == r.storm and r.storm >= 0 then r.storm else 0,
		used = n(r.used),
		photo = n(r.photo),
		core = r.core == true,
		ms = n(r.ms),
		-- (Saves from before 2026-12-26 hold true or false here, about storms long gone.)
		out = n(r.out),
	}
end

-- The record moved on to storm i (a new storm: its probes, photo and core start fresh).
function Storms.onStorm(r: Record, i: number): Record
	if r.storm ~= i then
		r.storm, r.used, r.photo, r.core, r.out = i, 0, 0, false, 0
	end
	return r
end

function Storms.encode(r: Record): string
	return table.concat({ r.hits, r.directs, r.cores, r.photos, r.seen, r.kit, if r.hello then 1 else 0, r.storm, r.used, r.photo, if r.core then 1 else 0, r.ms, r.out }, ",")
end

function Storms.decode(s: any): Record
	local r = Storms.clean(nil)
	if type(s) ~= "string" then
		return r
	end
	local v = {}
	for part in string.gmatch(s, "[^,]+") do
		table.insert(v, tonumber(part) or 0)
	end
	return Storms.clean({ hits = v[1], directs = v[2], cores = v[3], photos = v[4], seen = v[5], kit = v[6], hello = v[7] == 1, storm = v[8], used = v[9], photo = v[10], core = v[11] == 1, ms = v[12], out = v[13] })
end

-- ---- Milestones (once each; Kegan's approved plan, 2026-12-25) -----------------------------------
-- 10 probe hits: STORM CHASER and 50 gems. Scoring at all six ratings (a hit, a photo or a core punch
-- in an EF0 to an EF5 storm): EF5 WITNESS and 100 gems. 25 core punches: the Eye of the Storm aura
-- (x1.3 luck, shared/RollOdds) and 250 gems. 100 probe hits: the Doppler truck (tools/rollcars; until
-- a publish puts it in the game data, catch-up gives it later), TORNADO LEGEND and 500 gems.
export type Milestone = { key: string, bit: number, hits: number?, cores: number?, seenAll: boolean?, title: string?, gems: number, aura: string?, car: string?, icon: string, words: string }
Storms.MILESTONES = {
	{ key = "chaser", bit = 1, hits = 10, title = "Storm Chaser", gems = 50, icon = "📡", words = "10 probe hits" },
	{ key = "witness", bit = 2, seenAll = true, title = "EF5 Witness", gems = 100, icon = "🌪️", words = "Score in all six ratings" },
	{ key = "eye", bit = 4, cores = 25, aura = "stormeye", gems = 250, icon = "🌀", words = "25 core punches" },
	{ key = "legend", bit = 8, hits = 100, title = "Tornado Legend", gems = 500, car = "doppler", icon = "🏆", words = "100 probe hits" },
} :: { Milestone }
Storms.ALL_SEEN = 63 -- seen bits 0..5

-- The weekly Closest Probe board at the Storm Center (bragging only, no prize): each player's
-- closest probe hit this week (how near the funnel's middle passed it), closest first.
Storms.BOARD_TOP = 6
Storms.BOARD_ATTR = "StormBoard" -- the rows, as JSON, on the remotes folder (server/Storms)

-- How far a record is toward a milestone: (have, need).
function Storms.goal(r: Record, m: Milestone): (number, number)
	if m.hits then
		return math.min(r.hits, m.hits), m.hits
	elseif m.cores then
		return math.min(r.cores, m.cores), m.cores
	end
	local n = 0
	for ef = 0, 5 do
		if bit32.band(r.seen, 2 ^ ef) ~= 0 then
			n += 1
		end
	end
	return n, 6
end

-- Milestones this record has reached and not been given (their indexes in MILESTONES).
function Storms.due(r: Record): { number }
	local out = {}
	for i, m in Storms.MILESTONES do
		if bit32.band(r.ms, m.bit) == 0 then
			local have, need = Storms.goal(r, m)
			if have >= need then
				table.insert(out, i)
			end
		end
	end
	return out
end

-- Dr. Rae's hello the first time you come by (and again whenever you talk to her).
Storms.HELLO = {
	{ who = "rae", line = "I'm Dr. Rae. A tornado touches down out here four times a day. My board counts down to the next one." },
	{ who = "rae", line = "Get close and press PROBE to drop a probe in its path. It pays if the tornado passes within 60 studs." },
	{ who = "rae", line = "Press PHOTO for a storm shot: closer and dead centre gets 3 stars." },
	{ who = "rae", line = "Brave? Drive the ring round the funnel for 5 seconds. That's a core punch: coins and gems." },
	{ who = "rae", line = "Don't touch the funnel! It'll sweep you away, and you're out of the chase for a minute." },
	{ who = "rae", line = "Chase enough storms and you'll earn titles, gems, an aura and my Doppler truck. Tap 🏆 on my kit to see them." },
}

-- ---- Getting there (the warning card's GO) -------------------------------------------------------
-- A spot on the Farm Loop about CHASE studs behind where the funnel is (or will touch down), on the
-- road, facing along it toward the storm: the server puts you there in your car. nil when calm.
Storms.CHASE = 380
function Storms.chaseSpot(t: number): { x: number, y: number, z: number, dx: number, dz: number }?
	local st = Storms.at(t)
	if st.phase == "calm" then
		return nil
	end
	local s = st.storm
	local loop = Landscape.ROADS[6]
	local best, bi = math.huge, nil
	for k, p in loop do
		local dx, dz = p[1] - st.x, p[2] - st.z
		local d = math.sqrt(dx * dx + dz * dz)
		-- (Behind it, where it's come from, rather than in its way.)
		local behind = dx * s.dx + dz * s.dz < 0
		local score = math.abs(d - Storms.CHASE) + (if behind then 0 else 400)
		if d > s.width / 2 + 120 and score < best then
			best, bi = score, k
		end
	end
	if not bi then
		return nil
	end
	local p = loop[bi]
	-- Facing along the road whichever way brings it nearer the storm.
	local a, b = loop[math.max(1, bi - 2)], loop[math.min(#loop, bi + 2)]
	local tx, tz = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(tx * tx + tz * tz)
	tx, tz = tx / len, tz / len
	if tx * (st.x - p[1]) + tz * (st.z - p[2]) < 0 then
		tx, tz = -tx, -tz
	end
	local _, top = Landscape.road(p[1], p[2])
	-- (The right-hand lane.)
	local x, z = p[1] - tz * 7, p[2] + tx * 7
	return { x = x, y = top or Landscape.sample(x, z).h, z = z, dx = tx, dz = tz }
end

-- ---- Words for the warning card -------------------------------------------------------------------

-- "2:05" from seconds; an hour or more off, "3h 05m".
function Storms.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds + 0.5))
	if s >= 3600 then
		return string.format("%dh %02dm", s // 3600, s % 3600 // 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

return Storms
