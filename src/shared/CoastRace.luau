--!strict
-- Coast to Coast (Kegan's pick and his prizes, 2026-12-29): one long race across the whole map, 14
-- miles by the roads there are, from sunset in the snow at Alpenglow Village, over Whitepine Pass, past
-- the farms, round Velora in the rain, past the Hub and through Storm Country to sunrise at the end of
-- Hoodoo Road. Up to eight on the line, computer drivers (matched to your car) in the empty places.
--
--   the way       shared/CoastRoute's points, rounded where the roads turn (CoastRace.path)
--   stages        six, each with its own weather and time of day, seen by its racers only; each
--                 finished pays, whatever happens after
--   forecasts     which weather, a week at a time, the same for everyone; four take turns
--   boost         a tank of it, about four miles: empty, the car still drives, only without boost
--   pit stops     four, off the left of the road: a tap in time fills the tank and fits the tyres for
--                 the weather ahead (CoastRace.tap); the wrong tyres slide (CoastRace.grip)
--   medals        by the car brought (CoastRace.times), so a starter car can win Gold too
--
-- server/CoastRace keeps the clock and pays, client/CoastRace draws it all. Plain arithmetic, so the
-- server, every screen and the tests (tests/coastrace.luau) work out the same race.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Phantom = shared("Phantom")
local RivalDriver = shared("RivalDriver")
local CarFeel = shared("CarFeel")
local ROUTE: string = shared("CoastRoute")

local CoastRace = {}

CoastRace.NAME = "Coast to Coast"
CoastRace.MILE = 4000 -- studs
CoastRace.FIELD = 8 -- cars on the line
CoastRace.WAIT = 20 -- seconds the line waits for others once somebody's on it
CoastRace.COUNT = 5 -- and the countdown, with nobody more let in
CoastRace.START = 112 -- studs along the way: the start arch, the grid behind it
CoastRace.FINISH_LEFT = 46 -- the finish arch, this far before the road's end
CoastRace.LANE = 5.3 -- the way runs this far right of the road's middle
CoastRace.HALF = 13.5 -- half the narrowest road's width
CoastRace.STEP = 10 -- studs between the way's points
CoastRace.RADIUS = 36 -- how near a checkpoint's middle counts as through it
CoastRace.CHECK_EVERY = 260
CoastRace.JUMP = 400 -- studs in one look: a warp, not driving
CoastRace.OFF = 170 -- studs from the way that's lost,
CoastRace.LOST = 6 -- for this many seconds: put back on the road
CoastRace.IDLE = 150 -- seconds without a checkpoint: out of the race
CoastRace.LIMIT = 30 * 60 -- the longest anyone may take (s)
CoastRace.FASTEST = 200 -- studs a second no car averages

-- ---- The way ------------------------------------------------------------------------------------

export type Path = {
	x: { number },
	y: { number },
	z: { number },
	s: { number }, -- studs along, from the way's first point
	line: { { number } }, -- the same as { x, z, y } (shared/Phantom's paths)
}

local path: Path? = nil

function CoastRace.path(): Path
	if path then
		return path
	end
	local raw: { { number } } = {}
	for x, y, z in string.gmatch(ROUTE, "([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)") do
		table.insert(raw, { tonumber(x) :: number, tonumber(z) :: number, tonumber(y) :: number })
	end
	-- Evenly spaced along it, then each point the average of its neighbours': a crossroads becomes a
	-- bend about 30 studs round, the way a car takes it.
	local even = { raw[1] }
	local left = CoastRace.STEP
	for i = 2, #raw do
		local a, b = raw[i - 1], raw[i]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local d = left
		while d <= len do
			local f = d / len
			table.insert(even, { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f })
			d += CoastRace.STEP
		end
		left = d - len
	end
	local n = #even
	for _ = 1, 2 do
		local nxt = table.create(n) :: { { number } }
		for i = 1, n do
			local k = math.min(2, i - 1, n - i)
			local x, z, y = 0, 0, 0
			for j = i - k, i + k do
				local p = even[j]
				x += p[1]
				z += p[2]
				y += p[3]
			end
			nxt[i] = { x / (2 * k + 1), z / (2 * k + 1), y / (2 * k + 1) }
		end
		even = nxt
	end
	local p: Path = { x = table.create(n, 0), y = table.create(n, 0), z = table.create(n, 0), s = table.create(n, 0), line = even }
	for i, q in even do
		p.x[i], p.z[i], p.y[i] = q[1], q[2], q[3]
		p.s[i] = if i == 1 then 0 else p.s[i - 1] + math.sqrt((q[1] - p.x[i - 1]) ^ 2 + (q[2] - p.z[i - 1]) ^ 2)
	end
	path = p
	return p
end

-- The finish arch, studs along the way.
function CoastRace.finish(): number
	local s = CoastRace.path().s
	return s[#s] - CoastRace.FINISH_LEFT
end

-- From the start arch to the finish (studs).
function CoastRace.length(): number
	return CoastRace.finish() - CoastRace.START
end

local function stretch(list: { number }, x: number): number
	local lo, hi = 1, #list
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if list[mid] <= x then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

-- Where s studs along is, `right` studs right of the way: x, y, z, and the way it goes there (dx, dz, a
-- unit across the ground, and how much it climbs).
function CoastRace.at(s: number, right: number?): (number, number, number, number, number, number)
	local p = CoastRace.path()
	local i = stretch(p.s, s)
	local j = i + 1
	local len = math.max(p.s[j] - p.s[i], 1e-6)
	local f = math.clamp((s - p.s[i]) / len, 0, 1)
	-- (Turning evenly from one point's way to the next, so a car's nose doesn't tick round.)
	local function way(k: number): (number, number)
		local a, b = math.max(1, k - 1), math.min(#p.s, k + 1)
		local dx, dz = p.x[b] - p.x[a], p.z[b] - p.z[a]
		local l = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
		return dx / l, dz / l
	end
	local ax, az = way(i)
	local bx, bz = way(j)
	local dx, dz = ax + (bx - ax) * f, az + (bz - az) * f
	local l = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
	dx, dz = dx / l, dz / l
	local r = right or 0
	return p.x[i] + (p.x[j] - p.x[i]) * f - dz * r, p.y[i] + (p.y[j] - p.y[i]) * f, p.z[i] + (p.z[j] - p.z[i]) * f + dx * r, dx, dz, (p.y[j] - p.y[i]) / len
end

-- How far along world (x, z) is and how far right of the way, looking round `near` (studs along: the
-- way goes up and down the same highway, so where they were last says which). The third: studs off it.
function CoastRace.locate(x: number, z: number, near: number, back: number?, on: number?): (number, number, number)
	local p = CoastRace.path()
	local from = stretch(p.s, near - (back or 120))
	local to = math.min(stretch(p.s, near + (on or 400)) + 1, #p.s)
	local best, bs, br = math.huge, near, 0
	for i = from, to - 1 do
		local dx, dz = p.x[i + 1] - p.x[i], p.z[i + 1] - p.z[i]
		local l2 = math.max(dx * dx + dz * dz, 1e-9)
		local f = math.clamp(((x - p.x[i]) * dx + (z - p.z[i]) * dz) / l2, 0, 1)
		local ox, oz = x - p.x[i] - dx * f, z - p.z[i] - dz * f
		local d2 = ox * ox + oz * oz
		if d2 < best then
			best = d2
			local l = math.sqrt(l2)
			bs, br = p.s[i] + l * f, (oz * dx - ox * dz) / l
		end
	end
	return bs, br, math.sqrt(best)
end

-- ---- The stages ---------------------------------------------------------------------------------

export type Stage = { id: string, name: string, from: number, to: number, color: string }

-- (Studs along the way.)
local ENDS = { 3500, 15400, 30200, 43400, 53000 }
local NAMES = {
	{ "pass", "Whitepine Pass", "#3aa0ff" },
	{ "farms", "The Farms", "#ff9d1e" },
	{ "velora", "Velora City", "#ff3d8b" },
	{ "hub", "The Hub", "#8b5cff" },
	{ "storm", "Storm Country", "#16b8a6" },
	{ "badlands", "The Badlands", "#ff5a2a" },
}

local stages: { Stage }? = nil
function CoastRace.stages(): { Stage }
	if not stages then
		local out: { Stage } = {}
		local from = CoastRace.START
		for i, n in NAMES do
			local to = ENDS[i] or CoastRace.finish()
			table.insert(out, { id = n[1], name = n[2], from = from, to = to, color = n[3] })
			from = to
		end
		stages = out
	end
	return stages :: { Stage }
end

-- The stage s studs along is in.
function CoastRace.stageAt(s: number): number
	local list = CoastRace.stages()
	for i, st in list do
		if s < st.to then
			return i
		end
	end
	return #list
end

-- ---- The checkpoints ----------------------------------------------------------------------------

export type Check = { number } -- { x, y, z, dx, dz, s }
local checks: { Check }? = nil

-- One at least every CHECK_EVERY studs, one at each corner's far side, one where each stage ends and
-- the finish. (Pit stops lie well inside their reach.)
function CoastRace.checkpoints(): { Check }
	if checks then
		return checks
	end
	local p = CoastRace.path()
	local out: { Check } = {}
	local finish = CoastRace.finish()
	local function put(s: number)
		local x, y, z, dx, dz = CoastRace.at(s)
		table.insert(out, { x, y, z, dx, dz, s })
	end
	local last, turned = CoastRace.START, 0
	local nextEnd = 1
	for i = 2, #p.s - 1 do
		local s = p.s[i]
		if s <= CoastRace.START then
			continue
		end
		if s >= finish - 40 then
			break
		end
		if ENDS[nextEnd] and s >= ENDS[nextEnd] then
			put(ENDS[nextEnd])
			last, turned = ENDS[nextEnd], 0
			nextEnd += 1
			continue
		end
		local ax, az = p.x[i] - p.x[i - 1], p.z[i] - p.z[i - 1]
		local bx, bz = p.x[i + 1] - p.x[i], p.z[i + 1] - p.z[i]
		turned += math.atan2(ax * bz - az * bx, ax * bx + az * bz)
		if ENDS[nextEnd] and ENDS[nextEnd] - s < 60 then
			continue
		end
		if (math.abs(turned) > math.rad(40) and s - last > 60) or s - last >= CoastRace.CHECK_EVERY then
			put(s)
			last, turned = s, 0
		end
	end
	put(finish)
	checks = out
	return out
end

-- The turns worth calling out before a driver gets to them, and the pit stops (client/PaceNotes draws
-- them): { s, x, y, z, way (1 right, -1 left), grade (1 the tightest), word }.
local called: { any }? = nil
function CoastRace.calls(): { any }
	if called then
		return called
	end
	local p = CoastRace.path()
	local n = #p.s
	local out: { any } = {}
	local W = 6 -- points each side: a corner's 120 studs
	local function heading(i: number): number
		local a, b = math.max(1, i - 1), math.min(n, i + 1)
		return math.atan2(p.z[b] - p.z[a], p.x[b] - p.x[a])
	end
	local best: { any }? = nil
	for i = 1 + W, n - W do
		local s = p.s[i]
		if s < CoastRace.START + 60 or s > CoastRace.finish() - 60 then
			continue
		end
		local d = (heading(i + W) - heading(i - W) + math.pi) % (2 * math.pi) - math.pi
		local deg = math.deg(math.abs(d))
		if deg >= 38 then
			if not best or deg > best.deg then
				best = { deg = deg, i = i, way = if d > 0 then 1 else -1 }
			end
		elseif best then
			-- (Called where the turn starts, not at its middle.)
			local k = math.max(1, best.i - 3)
			local last = out[#out]
			if not last or p.s[k] - last.s > 80 or last.way ~= best.way then
				table.insert(out, { s = p.s[k], x = p.x[k], y = p.y[k], z = p.z[k], way = best.way, grade = if best.deg > 75 then 1 elseif best.deg > 52 then 2 else 3, word = if best.way > 0 then "RIGHT" else "LEFT" })
			end
			best = nil
		end
	end
	for _, pit in CoastRace.PITS do
		local x, y, z = CoastRace.at(pit.s - 70)
		table.insert(out, { s = pit.s - 70, x = x, y = y, z = z, way = -1, grade = 4, word = "PIT STOP", pit = true })
	end
	table.sort(out, function(a, b)
		return a.s < b.s
	end)
	called = out
	return out
end

-- ---- The weather --------------------------------------------------------------------------------

-- What a road under each weather is (client/TownWeather's kinds).
local ROAD = { blizzard = "snow", snow = "snow", rain = "wet", storm = "wet", drizzle = "wet" }
CoastRace.TYRES = { "dry", "wet", "snow" }
CoastRace.TYRE_NAME = { dry = "Dry tyres", wet = "Rain tyres", snow = "Snow tyres" }
CoastRace.TYRE_ICON = { dry = "☀️", wet = "🌧️", snow = "❄️" }

-- How well each set of tyres holds each road, as a share of a dry road's grip (shared/Ice).
local GRIP: { [string]: { [string]: number } } = {
	dry = { dry = 1, wet = 0.72, snow = 0.6 },
	wet = { dry = 0.9, wet = 0.93, snow = 0.7 },
	snow = { dry = 0.84, wet = 0.8, snow = 0.88 },
}
function CoastRace.grip(tyre: string, road: string): number
	return (GRIP[tyre] or GRIP.dry)[road] or 1
end

export type Sky = { kind: string, icon: string, phase: number, tornado: boolean? }
export type Forecast = { id: string, name: string, icon: string, skies: { Sky } }

-- phase: the time of day (shared/Game/clock: 0.28 sunset, 0.5 midnight, 0.74 sunrise). Each week's
-- starts at sunset and ends at sunrise.
-- Keep the ids: medals are saved under them.
CoastRace.FORECASTS = {
	{ id = "stormfront", name = "Storm Front", icon = "🌪️", skies = {
		{ kind = "blizzard", icon = "🌨️", phase = 0.31 },
		{ kind = "fog", icon = "🌫️", phase = 0.4 },
		{ kind = "rain", icon = "🌧️", phase = 0.48 },
		{ kind = "clear", icon = "🌙", phase = 0.55 },
		{ kind = "storm", icon = "🌪️", phase = 0.66, tornado = true },
		{ kind = "clear", icon = "🌅", phase = 0.735 },
	} },
	{ id = "deepfreeze", name = "Deep Freeze", icon = "❄️", skies = {
		{ kind = "snow", icon = "🌨️", phase = 0.29 },
		{ kind = "snow", icon = "🌨️", phase = 0.38 },
		{ kind = "clear", icon = "🌙", phase = 0.47 },
		{ kind = "blizzard", icon = "🌨️", phase = 0.55 },
		{ kind = "wind", icon = "💨", phase = 0.65 },
		{ kind = "clear", icon = "🌅", phase = 0.735 },
	} },
	{ id = "monsoon", name = "Monsoon", icon = "🌧️", skies = {
		{ kind = "snow", icon = "🌨️", phase = 0.3 },
		{ kind = "rain", icon = "🌧️", phase = 0.38 },
		{ kind = "storm", icon = "⛈️", phase = 0.48 },
		{ kind = "drizzle", icon = "🌧️", phase = 0.56 },
		{ kind = "fog", icon = "🌫️", phase = 0.67 },
		{ kind = "clear", icon = "🌅", phase = 0.735 },
	} },
	{ id = "twister", name = "Twister Week", icon = "💨", skies = {
		{ kind = "blizzard", icon = "🌨️", phase = 0.29 },
		{ kind = "wind", icon = "💨", phase = 0.37 },
		{ kind = "fog", icon = "🌫️", phase = 0.47 },
		{ kind = "rain", icon = "🌧️", phase = 0.56 },
		{ kind = "storm", icon = "🌪️", phase = 0.67, tornado = true },
		{ kind = "clear", icon = "🌅", phase = 0.735 },
	} },
} :: { Forecast }

-- The week (Monday 00:00 UTC to Monday) unix seconds t is in, counted since 1970.
function CoastRace.week(t: number): number
	return math.floor((t / 86400 + 3) / 7)
end
function CoastRace.weekEnds(t: number): number
	return ((CoastRace.week(t) + 1) * 7 - 3) * 86400
end
function CoastRace.forecastOf(week: number): (Forecast, number)
	local i = week % #CoastRace.FORECASTS + 1
	return CoastRace.FORECASTS[i], i
end

-- The road under stage i in a forecast.
function CoastRace.road(f: Forecast, i: number): string
	return (ROAD :: any)[f.skies[i].kind] or "dry"
end

-- The weather and the time s studs along: the stage's sky, the one coming in over it, and how far (0..1).
-- It turns over the last TURN studs before a stage ends, so the new sky's there with the new stage. The
-- time never stands still: it runs on from each stage's to the next's.
CoastRace.TURN = 900
function CoastRace.sky(f: Forecast, s: number): (Sky, Sky, number, number)
	local list = CoastRace.stages()
	local i = CoastRace.stageAt(s)
	local st, a = list[i], f.skies[i]
	local b = f.skies[i + 1] or a
	local k = math.clamp((s - (st.to - CoastRace.TURN)) / CoastRace.TURN, 0, 1)
	k = k * k * (3 - 2 * k)
	local along = math.clamp((s - st.from) / (st.to - st.from), 0, 1)
	-- (The sun comes up over the last stage as it's driven.)
	local phase = if i == #list then a.phase + 0.035 * along else a.phase + (b.phase - a.phase) * along
	return a, b, if f.skies[i + 1] then k else 0, phase
end

-- The tyres to drive from s studs along to `to`: the ones that lose least grip over it.
function CoastRace.bestTyre(f: Forecast, s: number, to: number): string
	local best, most = "dry", -1
	for _, t in CoastRace.TYRES do
		local sum = 0
		for i, st in CoastRace.stages() do
			local len = math.min(st.to, to) - math.max(st.from, s)
			if len > 0 then
				sum += len * CoastRace.grip(t, CoastRace.road(f, i))
			end
		end
		if sum > most + 1e-6 then
			best, most = t, sum
		end
	end
	return best
end

-- ---- Boost and the pit stops ----------------------------------------------------------------------

CoastRace.TANK = 4 * CoastRace.MILE -- studs of boost in a full tank

-- side: the box's middle, studs right of the way (so: off the road's left). Each is a clear, level spot
-- (tools/check/roadblocks.luau looks at them); the two in the country have the land levelled for them
-- (Landscape.PITS).
export type Pit = { id: string, name: string, s: number, side: number }
CoastRace.PITS = {
	{ id = "farm", name = "Farm Loop", s = 10970, side = -34 },
	{ id = "velora", name = "Velora Roadside", s = 29070, side = -36 },
	{ id = "hub", name = "The Hub", s = 42200, side = -42 },
	{ id = "storm", name = "Storm Center", s = 49480, side = -34 },
} :: { Pit }
CoastRace.PAD = { w = 24, l = 92, top = 0.42 } -- a pit's concrete: how big, how far its top is over the road's
CoastRace.PIT_LONG = 15 -- half the box's length,
CoastRace.PIT_WIDE = 8 -- and width: stopped within these is in it
CoastRace.PIT_STOP = 10 -- studs a second: slower than this is stopped

-- The timing bar: a marker runs from end to end and back, SWEEP seconds each way; a tap with it in the
-- green is a perfect stop.
CoastRace.SWEEP = 1.1
CoastRace.GREEN = 0.09 -- half the green's width, as a share of the bar, about its middle
CoastRace.PIT_PERFECT = 3 -- seconds held in the box
CoastRace.PIT_MISS = 6
function CoastRace.marker(t: number): number
	local u = (t / CoastRace.SWEEP) % 2
	return if u > 1 then 2 - u else u
end
function CoastRace.tap(t: number): boolean
	return math.abs(CoastRace.marker(t) - 0.5) <= CoastRace.GREEN
end

-- The tyres fitted at pit k: right for the way to the next one (after it, the finish).
function CoastRace.pitTyre(f: Forecast, k: number): string
	local nxt = CoastRace.PITS[k + 1]
	return CoastRace.bestTyre(f, CoastRace.PITS[k].s, if nxt then nxt.s else CoastRace.finish())
end
function CoastRace.startTyre(f: Forecast): string
	return CoastRace.bestTyre(f, CoastRace.START, CoastRace.stages()[1].to)
end

-- The pit whose box world (x, z) is in, or nil. s: about how far along they are.
function CoastRace.pitAt(x: number, z: number, s: number): number?
	for k, pit in CoastRace.PITS do
		if math.abs(s - pit.s) < 200 then
			local bx, _, bz, dx, dz = CoastRace.at(pit.s, pit.side)
			local ox, oz = x - bx, z - bz
			if math.abs(ox * dx + oz * dz) <= CoastRace.PIT_LONG and math.abs(oz * dx - ox * dz) <= CoastRace.PIT_WIDE then
				return k
			end
		end
	end
	return nil
end

-- ---- Medals ---------------------------------------------------------------------------------------

export type Times = { gold: number, silver: number, bronze: number }
CoastRace.RANK = { bronze = 1, silver = 2, gold = 3 } :: { [string]: number }
CoastRace.MEDALS = { "gold", "silver", "bronze" }
CoastRace.STOPS = 36 -- seconds four pit stops cost, slowing down, stopping and pulling away

local perfects: { [number]: number } = {}
local limits: { [number]: { s: { number }, limit: { number } } } = {}

-- The bends' limits for a car of this PI from the start arch to the finish, for the drivers below.
local function limitsOf(pi: number): { s: { number }, limit: { number } }
	local got = limits[pi]
	if got then
		return got
	end
	local p = CoastRace.path()
	local from, to = stretch(p.s, CoastRace.START), stretch(p.s, CoastRace.finish()) + 1
	local line = table.move(p.line, from, to, 1, {})
	local s, _, perfect, limit = Phantom.profile(line, pi)
	got = { s = s, limit = limit }
	limits = { [pi] = got } -- (Big lists: only the last car's are kept.)
	perfects[pi] = perfect
	return got
end

-- A perfect drive by a car of this PI on dry roads, boost all the way and no stops (s).
function CoastRace.perfect(pi: number): number
	pi = math.floor(pi + 0.5)
	if not perfects[pi] then
		limitsOf(pi)
	end
	return perfects[pi]
end

-- The medal times for a car of this PI (s): Gold a tidy drive with its pit stops made, Bronze one that
-- never touched the boost.
function CoastRace.times(pi: number): Times
	local t = CoastRace.perfect(pi)
	return {
		gold = math.ceil(t * 1.1 + CoastRace.STOPS),
		silver = math.ceil(t * 1.22 + CoastRace.STOPS),
		bronze = math.ceil(t * 1.5 + CoastRace.STOPS),
	}
end
function CoastRace.medal(pi: number, secs: number): string?
	local t: any = CoastRace.times(pi)
	for _, m in CoastRace.MEDALS do
		if secs <= t[m] then
			return m
		end
	end
	return nil
end

-- ---- The prizes (Kegan's, 2026-12-29) ---------------------------------------------------------------

CoastRace.STAGE_COINS = 1000
CoastRace.PLACE_COINS = { 6000, 4000, 3000, 2000, 2000, 2000, 2000, 2000 }
CoastRace.FIRST_GOLD = { car = "sunchaser", carName = "Sunchaser", pi = 128, coins = 50000, title = "Coast to Coast" }
CoastRace.ALL_GOLD = { coins = 100000, gems = 1000, paint = "sunrise", paintName = "Sunrise" }
CoastRace.WEEKLY = {
	{ coins = 10000, gems = 150 },
	{ coins = 6000, gems = 105 },
	{ coins = 4000, gems = 75 },
}
CoastRace.WEEKLY_TITLE = "King of the Road"

-- What's saved with the player's side quests (server/SideQuests: numbers that only go up).
CoastRace.CAR_KEY = "coast.car" -- the Sunchaser's in their garage
CoastRace.GOLD_KEY = "coast.gold" -- first Gold's coins and title paid
CoastRace.ALL_KEY = "coast.all" -- Gold in all four paid
CoastRace.WEEK_KEY = "coast.paid" -- the last week whose prize they've had (or hadn't one)
function CoastRace.medalKey(f: string): string
	return `coast.m_{f}`
end
function CoastRace.bestKey(f: string): string
	return `coast.b_{f}` -- (milliseconds, negative: more is better)
end

-- What's still owed for the medals they have: the first Gold's prizes, all four's. (Marked paid only once
-- they have been: server/CoastRace.)
function CoastRace.owed(st: { [string]: number }): (boolean, boolean)
	local golds = 0
	for _, o in CoastRace.FORECASTS do
		if (st[CoastRace.medalKey(o.id)] or 0) >= 3 then
			golds += 1
		end
	end
	return golds > 0 and (st[CoastRace.GOLD_KEY] or 0) < 1, golds == #CoastRace.FORECASTS and (st[CoastRace.ALL_KEY] or 0) < 1
end

-- What a finish earns. st: their saved state; f: the forecast's id. The marks to save come second.
export type Earned = { medal: string?, best: number, pb: boolean, firstGold: boolean, allGold: boolean, golds: number }
function CoastRace.earned(st: { [string]: number }, f: string, pi: number, ms: number): (Earned, { { any } })
	local marks: { { any } } = {}
	local medal = CoastRace.medal(pi, ms / 1000)
	local rank = if medal then CoastRace.RANK[medal] else 0
	local old = st[CoastRace.bestKey(f)]
	local pb = old == nil or -ms > old
	if pb then
		table.insert(marks, { CoastRace.bestKey(f), -ms })
	end
	if rank > (st[CoastRace.medalKey(f)] or 0) then
		table.insert(marks, { CoastRace.medalKey(f), rank })
	end
	local golds = 0
	for _, o in CoastRace.FORECASTS do
		if (if o.id == f then math.max(rank, st[CoastRace.medalKey(f)] or 0) else st[CoastRace.medalKey(o.id)] or 0) >= 3 then
			golds += 1
		end
	end
	local firstGold = golds > 0 and (st[CoastRace.GOLD_KEY] or 0) < 1
	local allGold = golds == #CoastRace.FORECASTS and (st[CoastRace.ALL_KEY] or 0) < 1
	return { medal = medal, best = if pb then ms else -(old :: number), pb = pb and old ~= nil, firstGold = firstGold, allGold = allGold, golds = golds }, marks
end

-- ---- The line -------------------------------------------------------------------------------------

-- Grid place g (1 at the front): two by two behind the arch, studs along and right of the way. (Far enough
-- back that the front row's cameras see its name under the countdown.)
function CoastRace.slot(g: number): (number, number)
	local row = (g - 1) // 2
	return CoastRace.START - 49 - row * 17 - (g - 1) % 2 * 5, if g % 2 == 1 then -CoastRace.LANE - 5.6 else -CoastRace.LANE + 5.6
end

-- ---- The computer drivers ---------------------------------------------------------------------------

CoastRace.DRIVERS = { "Roxy Rumble", "Dash Hollow", "Sunny Vega", "Moose Miller", "Kit Calloway", "Nova Reyes", "Buck Wilder", "Ivy Torque", "Axel Moon", "Tilly Throttle", "Rex Rivet", "Skye Banner" }
-- How long each takes, as a share of Gold's time for the car they're matched to: one to beat at the
-- front, and somebody to race all the way down.
CoastRace.PACES = { 0.985, 1.02, 1.05, 1.085, 1.12, 1.16, 1.21 }

export type Bot = { name: string, model: string, color: string, grid: number, secs: number, seed: number }

-- The places players take, first come first: the middle of the grid, somebody to catch and somebody behind.
CoastRace.TAKE = { 5, 6, 3, 4, 7, 8, 1, 2 }

-- The drivers for a race's empty places. taken: the players' grid places; cars: { model, color } to pick
-- from.
function CoastRace.bots(seed: number, pi: number, taken: { [number]: any }, cars: { { model: string, color: string } }): { Bot }
	local free: { number } = {}
	for g = 1, CoastRace.FIELD do
		if not taken[g] then
			table.insert(free, g)
		end
	end
	local n = #free
	local gold = CoastRace.times(pi).gold
	local s = seed % 2147483646 + 1
	local function roll(m: number): number
		s = (s * 16807) % 2147483647
		return s % m + 1
	end
	-- (Every place's driver is picked, taken or not, so nobody else changes when a player joins.)
	local names = table.clone(CoastRace.DRIVERS)
	local who: { Bot } = {}
	for g = 1, CoastRace.FIELD do
		local name = table.remove(names, roll(#names)) :: string
		local car = cars[(g - 1) % #cars + 1]
		table.insert(who, { name = name, model = car.model, color = car.color, grid = g, secs = 0, seed = roll(100000) })
	end
	local out: { Bot } = {}
	for k, g in free do
		-- (Spread over the whole range however few there are.)
		local at = if n == 1 then 2 else 1 + (k - 1) * (#CoastRace.PACES - 1) / (n - 1)
		local a = math.floor(at)
		local pace = CoastRace.PACES[a] + ((CoastRace.PACES[a + 1] or CoastRace.PACES[a]) - CoastRace.PACES[a]) * (at - a)
		local bot = who[g]
		bot.secs = math.floor(gold * pace * 100 + 0.5) / 100
		table.insert(out, bot)
	end
	return out
end

-- Which pit stops a computer driver makes: three of the four, or all of them.
local function botPits(seed: number): { [number]: boolean }
	local skip = seed % 5 -- (0: none)
	return { [1] = skip ~= 1, [2] = skip ~= 2 and skip ~= 4, [3] = skip ~= 3, [4] = true }
end
CoastRace.botPits = botPits

-- A computer driver's whole race (shared/RivalDriver), from their grid place. pi: the car they're
-- matched to. In a pit they roll through the box at a walk, about as long as a good stop.
function CoastRace.drive(bot: Bot, pi: number): any
	local p = CoastRace.path()
	local lim = limitsOf(math.floor(pi + 0.5))
	local first = stretch(p.s, CoastRace.START)
	local slot = CoastRace.slot(bot.grid)
	local from, to = stretch(p.s, slot), first + #lim.s - 1
	local pits = botPits(bot.seed)
	local s, limit = {}, {}
	for i = from, to do
		local at = p.s[i]
		local v = if i >= first then lim.limit[i - first + 1] else math.huge
		for k, pit in CoastRace.PITS do
			if pits[k] then
				local off = math.abs(at - pit.s)
				if off < 22 then
					v = math.min(v, 11)
				elseif off < 75 then
					v = math.min(v, 45)
				end
			end
		end
		table.insert(s, at - slot)
		table.insert(limit, v)
	end
	s[1] = 0
	local tune = CarFeel.tune(pi)
	local top, pull = tune.top * CarFeel.BOOST, tune.accel * CarFeel.BOOST_ACCEL
	-- (Their time is theirs to the finish arch, a little before the last point.)
	return RivalDriver.run({ s = s, limit = limit, top = top, pull = pull, brake = Phantom.BRAKE, target = bot.secs, style = RivalDriver.styleOf(bot.name), seed = bot.seed })
end

-- How far right of the way a computer driver wants to be, s studs along: their line, the box when
-- they're stopping at one.
function CoastRace.lineOf(bot: Bot, s: number): number
	local _, grid = CoastRace.slot(bot.grid)
	local side = ((bot.seed % 7) - 3) * 1.4 - CoastRace.LANE * 0.5
	local out = grid + (side - grid) * math.clamp((s - CoastRace.START) / 400, 0, 1)
	local pits = botPits(bot.seed)
	for k, pit in CoastRace.PITS do
		if pits[k] and math.abs(s - pit.s) < 110 then
			local f = math.clamp((110 - math.abs(s - pit.s)) / 75, 0, 1)
			f = f * f * (3 - 2 * f)
			out += (pit.side - out) * f
		end
	end
	return out
end

-- A time as "9:42.35".
function CoastRace.clock(ms: number): string
	local cs = math.floor(math.max(ms, 0) / 10 + 0.5)
	return string.format("%d:%02d.%02d", cs // 6000, cs // 100 % 60, cs % 100)
end
-- ... and "9:42" on the way.
function CoastRace.short(secs: number): string
	local s = math.floor(math.max(secs, 0))
	return string.format("%d:%02d", s // 60, s % 60)
end
-- Miles from the start arch, "3.2".
function CoastRace.miles(s: number): string
	return string.format("%.1f", math.clamp(s - CoastRace.START, 0, CoastRace.length()) / CoastRace.MILE)
end

return CoastRace
