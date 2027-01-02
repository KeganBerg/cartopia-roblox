--!strict
-- Mount Ember waking up (Kegan's approved plan, 2026-12-29): the smoke, the lava lake and the shakes
-- that grow from Monday to Friday, the eruptions every weekend, and the run: down the volcano's six
-- bends ahead of the lava, for a medal a week. The rules only, plain arithmetic off the clock, so every
-- player sees the same mountain doing the same thing: client/Eruption draws and drives it,
-- server/Eruption keeps the runs and pays.
--
-- A week is New York's, Monday to Sunday. It erupts from Saturday noon to Sunday midnight there: at noon
-- itself, then at :10, :30 and :50 past every hour (the Hub's events have :00, :20 and :40). Each
-- eruption sends WAVES of lava down the road one after the other; each is a try at the run.
--
-- d: studs down the road from the run's start line by the car park (the line at 0, the way it's driven).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Island = shared("Island")

local Eruption = {}

Eruption.NAME = "Lava Run"
Eruption.TITLE = "Lava Runner"
-- Kegan's approved prizes (2026-12-29, "Build it as planned"), each once a week.
Eruption.PAY = { { coins = 5000, gems = 0 }, { coins = 10000, gems = 0 }, { coins = 20000, gems = 100 } }
Eruption.MEDALS = { "Bronze", "Silver", "Gold" }
Eruption.HUES = { "#e0915a", "#dfe6ee", "#ffd23f" }

-- ---- The week -------------------------------------------------------------------------------------------

local DAY, WEEK = 86400, 604800
local MONDAY = 345600 -- the first Monday of all, 00:00

-- The day (counted from 1970) of a date.
local function dayOf(y: number, m: number, d: number): number
	local yy = if m <= 2 then y - 1 else y
	local era = yy // 400
	local yoe = yy - era * 400
	local doy = (153 * (m + (if m > 2 then -3 else 9)) + 2) // 5 + d - 1
	return era * 146097 + yoe * 365 + yoe // 4 - yoe // 100 + doy - 719468
end
-- New York's clock, seconds from UTC: an hour on from the second Sunday of March, 2:00, to the first of
-- November.
function Eruption.offset(unix: number): number
	local year = 1970 + math.floor((unix - 5 * 3600) / (365.2425 * DAY))
	if unix - 5 * 3600 >= dayOf(year + 1, 1, 1) * DAY then
		year += 1
	elseif unix - 5 * 3600 < dayOf(year, 1, 1) * DAY then
		year -= 1
	end
	local function sunday(m: number, n: number): number
		local first = dayOf(year, m, 1)
		-- (Day 3 was a Sunday.)
		return first + (3 - first) % 7 + (n - 1) * 7
	end
	local from, to = sunday(3, 2) * DAY + 7 * 3600, sunday(11, 1) * DAY + 6 * 3600
	return if unix >= from and unix < to then -4 * 3600 else -5 * 3600
end
function Eruption.week(unix: number): number
	return (unix + Eruption.offset(unix) - MONDAY) // WEEK
end
-- When a week's `at` (seconds into it, by New York's clock) comes, in UTC.
local function when(week: number, at: number): number
	local here = MONDAY + week * WEEK + at
	return here - Eruption.offset(here + 5 * 3600)
end
Eruption.OPENS = 5 * DAY + 12 * 3600 -- Saturday noon
function Eruption.weekend(week: number): (number, number)
	return when(week, Eruption.OPENS), when(week + 1, 0)
end

-- How awake it is, 0 on Monday morning to 1 as it blows.
function Eruption.level(unix: number): number
	local week = Eruption.week(unix)
	local from, opens = when(week, 0), Eruption.weekend(week)
	return math.clamp((unix - from) / (opens - from), 0, 1)
end

-- ---- The eruptions ----------------------------------------------------------------------------------------

Eruption.WAVES = { 0, 120, 240 } -- when each wave's let go, seconds after it blows
Eruption.WARN = 60 -- the siren, before
Eruption.OVER = 345 -- the road's clear again
local EVERY, PAST = 1200, 600
-- The eruption under way at `unix` or, if there's none, the next one: when it blows.
function Eruption.next(unix: number): number
	local week = Eruption.week(unix)
	for w = week, week + 1 do
		local from, to = Eruption.weekend(w)
		if unix < from + Eruption.OVER then
			return from
		end
		local at = math.ceil((unix - Eruption.OVER - PAST) / EVERY) * EVERY + PAST
		-- (The one ten minutes after noon would tread on noon's heels.)
		at = math.max(at, from + 1800)
		if at + Eruption.OVER <= to then
			return at
		end
	end
	return Eruption.weekend(week + 1)
end

-- What the mountain's doing: "calm", "warn" (the siren) or "on"; at: when it blows or blew; t: seconds
-- since (before: below 0); wave: the one under way or, before it's let go, next; go: when that one goes.
export type State = { phase: string, at: number, t: number, wave: number, go: number }
function Eruption.state(unix: number): State
	local at = Eruption.next(unix)
	local t = unix - at
	local wave = 1
	for i, w in Eruption.WAVES do
		if t >= w - Eruption.COUNT then
			wave = i
		end
	end
	return { phase = if t < -Eruption.WARN then "calm" elseif t < 0 then "warn" else "on", at = at, t = t, wave = wave, go = at + Eruption.WAVES[wave] }
end
-- Whether its road's shut to everything but the run (the Hillclimb, server/IslandRaces).
-- Whether there's still time to get up there for a wave (the card that calls everyone, and its GO).
function Eruption.calls(unix: number): boolean
	local st = Eruption.state(unix)
	return st.phase == "warn" or (st.phase == "on" and st.t < Eruption.WAVES[#Eruption.WAVES] - 25)
end
Eruption.SHUT = 75 -- a climb begun just before would still be on it
function Eruption.shut(unix: number): boolean
	return unix - Eruption.next(unix) >= -Eruption.SHUT
end
-- The next wave that can still be got ready for: none whose cars are being put on the line (server/Eruption
-- .called), or whoever asked just then would be stood in a taken box.
Eruption.COUNT = 6 -- on the line, counting down
function Eruption.nextWave(unix: number): (number, number)
	local at = Eruption.next(unix)
	for i, w in Eruption.WAVES do
		if at + w - unix > Eruption.COUNT + 0.5 then
			return at + w, i
		end
	end
	return Eruption.next(at + Eruption.OVER + 1), 1
end

-- When the eruption after this one blows.
function Eruption.after(unix: number): number
	return Eruption.next(Eruption.next(unix) + Eruption.OVER + 1)
end

-- ---- The shakes --------------------------------------------------------------------------------------------

local function roll(seed: number): () -> number
	local x = math.floor(math.abs(seed)) % 2147483646 + 1
	return function(): number
		x = x * 48271 % 2147483647
		return x / 2147483647
	end
end
Eruption.roll = roll

-- One shake in each stretch of SLOT seconds, or none: more of them, longer and harder, as the week goes on.
local SLOT = 150
export type Shake = { at: number, long: number, hard: number }
function Eruption.shake(slot: number): Shake?
	local level = Eruption.level(slot * SLOT)
	local r = roll(slot * 7919 + 13)
	r()
	r()
	if r() > 0.12 + 0.7 * level then
		return nil
	end
	return { at = slot * SLOT + 10 + r() * (SLOT - 30), long = 2.2 + 3 * level * (0.6 + 0.4 * r()), hard = 0.18 + 0.5 * level * (0.7 + 0.3 * r()) }
end
-- How hard it's shaking at `unix`, 0 to 1: a swell and a dying away.
function Eruption.shaking(unix: number): number
	local s = Eruption.shake(unix // SLOT)
	local hard = 0
	if s and unix >= s.at and unix < s.at + s.long then
		local k = (unix - s.at) / s.long
		hard = s.hard * math.min(1, k * 5) * (1 - k) ^ 0.7
	end
	local st = Eruption.state(unix)
	if st.phase == "warn" then
		hard = math.max(hard, 0.15 + 0.35 * (1 + st.t / Eruption.WARN))
	elseif st.phase == "on" then
		for _, w in Eruption.WAVES do
			local since = st.t - w
			if since >= 0 and since < 5 then
				hard = math.max(hard, (1 - since / 5) ^ 1.5)
			end
		end
	end
	return hard
end

-- ---- The run's road ------------------------------------------------------------------------------------------

-- The Ember road from its top down: { x, y, z, dx, dz }, d of each point; the first LIP studs behind the line.
export type Point = { x: number, y: number, z: number, dx: number, dz: number, d: number, leg: number }
Eruption.HALF = Island.EMBER.half
Eruption.LINE = Island.EMBER_LINE -- studs from the road's top (the car park) to the line
Eruption.LIP = 22 - Eruption.LINE -- where the lava comes over the crater's rim onto the road
local PATH: { Point } = {}
do
	local pts = Island.EMBER_ROAD
	local top = pts[#pts].s
	for k = #pts, 8, -1 do
		local p = pts[k]
		table.insert(PATH, { x = p.x, y = p.y, z = p.z, dx = -p.tx, dz = -p.tz, d = top - p.s - Eruption.LINE, leg = p.leg })
	end
end
Eruption.PATH = PATH
Eruption.FINISH = PATH[#PATH].d - 24 -- short of the Coast Road
local STEP = PATH[2].d - PATH[1].d
-- The road at d: x, y, z and the way down it.
function Eruption.at(d: number): (number, number, number, number, number)
	local f = math.clamp((d - PATH[1].d) / STEP + 1, 1, #PATH)
	local i = math.min(math.floor(f), #PATH - 1)
	local a, b, t = PATH[i], PATH[i + 1], f - math.floor(f)
	if f >= #PATH then
		t = 1
	end
	local dx, dz = a.dx + (b.dx - a.dx) * t, a.dz + (b.dz - a.dz) * t
	local m = math.sqrt(dx * dx + dz * dz)
	return a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t, dx / m, dz / m
end
-- u studs to the right of the middle, going down.
function Eruption.beside(d: number, u: number): (number, number, number)
	local x, y, z, dx, dz = Eruption.at(d)
	return x - dz * u, y, z + dx * u
end
-- Where (x, y, z) is on it: d, how far to the right, and how far off its middle (its height counted, so
-- the bend above isn't the one below).
function Eruption.where(x: number, y: number, z: number): (number, number, number)
	local best, bi = math.huge, 1
	for i, p in PATH do
		local e = (x - p.x) ^ 2 + (z - p.z) ^ 2 + ((y - p.y) * 1.6) ^ 2
		if e < best then
			best, bi = e, i
		end
	end
	local p = PATH[bi]
	local along = (x - p.x) * p.dx + (z - p.z) * p.dz
	local right = -(x - p.x) * p.dz + (z - p.z) * p.dx
	return p.d + math.clamp(along, -STEP, STEP), right, math.sqrt(best)
end

-- The gates a run has to come through, in order: the middle of each leg, then the finish. (A short cut
-- skips a bend, never a leg.)
Eruption.GATES = {} :: { { number } } -- { x, y, z, d }
do
	for leg = 7, 1, -1 do
		local from, to = math.huge, -math.huge
		for _, p in PATH do
			if p.leg == leg then
				from, to = math.min(from, p.d), math.max(to, p.d)
			end
		end
		local d = math.max((from + to) / 2, 60)
		local x, y, z = Eruption.at(d)
		table.insert(Eruption.GATES, { x, y, z, d })
	end
	local x, y, z = Eruption.at(Eruption.FINISH)
	table.insert(Eruption.GATES, { x, y, z, Eruption.FINISH })
end
Eruption.RADIUS = 17 -- how near a gate's middle counts

-- Where the cars wait: two abreast and two deep behind the line, on the road's straight (shared/Island
-- .EMBER_START), so they all point the same way; a box each (shared/EruptionKit paints them), closed off
-- behind by nothing but the next one's gap. Measured against every car in the game (shared/CarShape,
-- tests/eruption): most are 9 studs wide and 15 long, the widest 11.2, the longest 21.7, and every one's
-- whole inside its box. d and u: the middle of a box's front. A car's nose is NOSE behind it, however long
-- it is (client/Eruption).
Eruption.SLOTS = 4
Eruption.BOX = { wide = 12.6, paint = 0.35, long = 23, front = -2.5, apart = 26, side = 7.3, nose = 0.8 }
Eruption.GRID_HALF = Island.EMBER.half + Island.EMBER_WIDER
function Eruption.slot(i: number): (number, number)
	local B = Eruption.BOX
	local n = (i - 1) % Eruption.SLOTS
	return B.front - B.apart * (n // 2), if n % 2 == 0 then -B.side else B.side
end
-- Who's down for which wave, as the server tells every screen: "go:cars:again" for each wave somebody's down
-- for, `again` of the cars having had a go this eruption already (a first-timer can have their place).
-- The first wave with a box for this player, and how many it has; nil if the eruption's full. And how many
-- are left in all its waves.
function Eruption.free(places: string, unix: number, firstTry: boolean): (number?, number, number)
	local down: { [number]: number } = {}
	for go, n, again in string.gmatch(places, "(%d+):(%d+):(%d+)") do
		down[tonumber(go) :: number] = (tonumber(n) :: number) - (if firstTry then tonumber(again) :: number else 0)
	end
	local first = Eruption.nextWave(unix)
	local go, here, left, all = first, nil :: number?, 0, 0
	while go - first < 300 do
		local n = math.max(0, Eruption.SLOTS - (down[math.floor(go + 0.5)] or 0))
		if here == nil and n > 0 then
			here, left = go, n
		end
		all += n
		go = Eruption.nextWave(go)
	end
	return here, left, all
end

-- Where cars stand in the car park at the top, clear of its benches and tables and of each other: u across,
-- v along (shared/Island.EMBER_PARK), facing the road down.
Eruption.PARK = { { -5, -20 }, { -15.2, -20 }, { 5.4, -20 }, { -5, -1.5 }, { -15.2, -1.5 }, { 5.4, -1.5 }, { 8.5, 14.2 } }
function Eruption.parking(i: number): (number, number, number, number, number)
	local P = Island.EMBER_PARK
	local at = Eruption.PARK[i]
	local c, s = math.cos(P.yaw), math.sin(P.yaw)
	return P.x + at[1] * c + at[2] * s, P.y, P.z - at[1] * s + at[2] * c, -s, -c
end
-- The one with the most room round it, with cars at `cars`.
function Eruption.parkAt(cars: { { x: number, z: number } }): number
	local best, room = 1, -1
	for i in Eruption.PARK do
		local x, _, z = Eruption.parking(i)
		local near = 20
		for _, c in cars do
			near = math.min(near, math.sqrt((c.x - x) ^ 2 + (c.z - z) ^ 2))
		end
		if near > room + 0.01 then
			best, room = i, near
		end
	end
	return best
end

-- Whether d is where they wait, or the line.
function Eruption.onGrid(d: number): boolean
	local B = Eruption.BOX
	return d > B.front - B.apart * (Eruption.SLOTS / 2 - 1) - B.long - 1 and d < 6
end

-- ---- The lava --------------------------------------------------------------------------------------------------

-- How it's driven: every car the same.
Eruption.MEDIUM = { top = 44, accel = 40 }
Eruption.REACH = 74 -- seconds the lava takes to the foot of the road (tests/eruption: what a driver takes)
Eruption.HOLD = 1.6 -- before it's over the rim and on the road
Eruption.COOLS = 8 -- seconds it glows on at the foot before it starts to crust over
Eruption.CLEAR = 104 -- and it's gone
local PACE = (Eruption.FINISH - Eruption.LIP) / (Eruption.REACH - Eruption.HOLD - 1.5)
-- How far down a wave's come, t seconds after it was let go (it gathers speed over its first 3).
function Eruption.front(t: number): number
	local s = t - Eruption.HOLD
	if s <= 0 then
		return Eruption.LIP
	end
	return math.min(Eruption.LIP + PACE * (if s < 3 then s * s / 6 else s - 1.5), Eruption.FINISH)
end
-- When it gets to d.
function Eruption.reaches(d: number): number
	local far = math.max(0, d - Eruption.LIP) / PACE
	return Eruption.HOLD + (if far < 1.5 then math.sqrt(far * 6) else far + 1.5)
end
-- How molten the road behind the front still is, 1 glowing to 0 gone.
function Eruption.heat(t: number): number
	return 1 - math.clamp((t - Eruption.REACH - Eruption.COOLS) / (Eruption.CLEAR - Eruption.REACH - Eruption.COOLS), 0, 1)
end
Eruption.TOUCH = 7 -- a car's back end behind its middle
-- Whether it's got a car at d, u to the side.
function Eruption.caught(d: number, off: number, t: number): boolean
	return t > Eruption.HOLD and off < Eruption.HALF + 5 and Eruption.heat(t) > 0.35 and Eruption.front(t) > d - Eruption.TOUCH and d > Eruption.LIP - 12
end

-- ---- The old lava flows: a way past a bend ----------------------------------------------------------------------

-- Tongues of old lava down the bank from one leg to the next. As a wave comes they're running with fire,
-- but each crusts over black for a few seconds, about when a good driver gets there.
export type Chute = { d: number, to: number, a: { number }, b: { number }, from: number, till: number, leg: number }
Eruption.CHUTE_HALF = 12
Eruption.CHUTES = {} :: { Chute }
do
	for _, bend in { 5.5, 3.5, 2.5 } do
		local from, to = math.huge, -math.huge
		for _, p in PATH do
			if p.leg == bend then
				from, to = math.min(from, p.d), math.max(to, p.d)
			end
		end
		local d0, d1 = from - 48, to + 48
		local ax, ay, az = Eruption.at(d0)
		local bx, by, bz = Eruption.at(d1)
		local m = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		local ex, ez = (bx - ax) / m, (bz - az) / m
		local e = Eruption.HALF -- (its ends lie on the road's edges)
		table.insert(Eruption.CHUTES, { d = d0, to = d1, a = { ax + ex * e, ay, az + ez * e }, b = { bx - ex * e, by, bz - ez * e }, from = d0 / 47 + 1, till = d0 / 38 + 3.5, leg = bend })
	end
end
-- Its top, f of the way down it (0 to 1): over the bank it runs down, with no step at either end.
local function profile(c: Chute): { number }
	local N = 8
	local top = {}
	for i = 0, N do
		local f = i / N
		local g = -math.huge
		for _, side in { -9, 0, 9 } do
			local ex, ez = c.b[1] - c.a[1], c.b[3] - c.a[3]
			local m = math.sqrt(ex * ex + ez * ez)
			g = math.max(g, Island.sample(c.a[1] + ex * f - ez / m * side, c.a[3] + ez * f + ex / m * side).h)
		end
		top[i + 1] = math.max(c.a[2] + (c.b[2] - c.a[2]) * f, g + 0.5)
	end
	top[1], top[N + 1] = c.a[2] + 0.06, c.b[2] + 0.06
	-- (Never up on the way down.)
	for i = 2, N do
		top[i] = math.clamp(top[i], top[N + 1], top[i - 1])
	end
	return top
end
local tops: { [Chute]: { number } } = {}
function Eruption.chuteAt(c: Chute, f: number): (number, number, number)
	local top = tops[c] or profile(c)
	tops[c] = top
	local q = math.clamp(f, 0, 1) * (#top - 1) + 1
	local i = math.min(math.floor(q), #top - 1)
	return c.a[1] + (c.b[1] - c.a[1]) * f, top[i] + (top[i + 1] - top[i]) * (q - i), c.a[3] + (c.b[3] - c.a[3]) * f
end
-- Whether (x, z) is in a tongue's way, `margin` round it: no barrier there (shared/IslandEmber).
function Eruption.inWay(x: number, z: number, margin: number): boolean
	for _, c in Eruption.CHUTES do
		local ex, ez = c.b[1] - c.a[1], c.b[3] - c.a[3]
		local len = math.sqrt(ex * ex + ez * ez)
		local along = ((x - c.a[1]) * ex + (z - c.a[3]) * ez) / len
		local across = ((x - c.a[1]) * -ez + (z - c.a[3]) * ex) / len
		if along > -margin and along < len + margin and math.abs(across) < Eruption.CHUTE_HALF + margin then
			return true
		end
	end
	return false
end
-- How a tongue is t seconds into a wave: "old" (cold, before and after), "fire", or "crust" with how
-- much of that's left (1 to 0).
function Eruption.chute(c: Chute, t: number): (string, number)
	if t < 0 or t > Eruption.CLEAR then
		return "old", 0
	elseif t >= c.from and t < c.till then
		return "crust", 1 - (t - c.from) / (c.till - c.from)
	end
	return "fire", 0
end
-- Which tongue (x, z) is on, if any.
function Eruption.onChute(x: number, y: number, z: number): Chute?
	for _, c in Eruption.CHUTES do
		local ex, ez = c.b[1] - c.a[1], c.b[3] - c.a[3]
		local len = math.sqrt(ex * ex + ez * ez)
		local along = ((x - c.a[1]) * ex + (z - c.a[3]) * ez) / len
		local across = ((x - c.a[1]) * -ez + (z - c.a[3]) * ex) / len
		if along > 3 and along < len - 3 and math.abs(across) < Eruption.CHUTE_HALF then
			local _, top = Eruption.chuteAt(c, along / len)
			if y - top < 7 and y - top > -8 then
				return c
			end
		end
	end
	return nil
end

-- ---- The rocks ----------------------------------------------------------------------------------------------------

export type Rock = { t: number, d: number, u: number, r: number, spin: number }
Eruption.SHADOW = 1.7 -- seconds its shadow's on the road before it lands
Eruption.LIES = 14 -- seconds it lies there, if the lava doesn't take it first
-- A wave's, by when they land: ahead of the lava, where the cars are, one lane at a time.
local kept: { [number]: { Rock } } = {}
function Eruption.rocks(go: number): { Rock }
	if kept[go] then
		return kept[go]
	end
	local r = roll(go // 10 + 5)
	r()
	r()
	local out: { Rock } = {}
	local t = 5
	while t < Eruption.REACH - 12 do
		local lo, hi = Eruption.front(t) + 90, math.min(42 * t + 130, Eruption.FINISH - 90)
		if hi > lo then
			local d = lo + (hi - lo) * r()
			local rock = { t = t, d = d, u = ({ -6.5, 0, 6.5 })[math.floor(r() * 3) + 1], r = 2.6 + 1.3 * r(), spin = r() * 6.28 }
			local free = true
			for _, p in PATH do
				if math.abs(p.d - d) < 16 and p.leg % 1 ~= 0 then
					free = false -- (none on a bend)
				end
			end
			for _, c in Eruption.CHUTES do
				free = free and math.abs(d - c.d) > 30 and math.abs(d - c.to) > 30
			end
			for _, q in out do
				free = free and (math.abs(q.d - d) > 44 or math.abs(q.t - t) > Eruption.LIES)
			end
			if free then
				table.insert(out, rock)
			end
		end
		t += 0.7 + 0.8 * r()
	end
	kept = { [go] = out }
	return out
end
-- What a rock's doing t seconds into its wave: nil, "falling" (0 to 1 of the way down) or "down".
function Eruption.rock(q: Rock, t: number): (string?, number)
	if t < q.t - Eruption.SHADOW or t > q.t + Eruption.LIES or Eruption.front(t) > q.d + 2 then
		return nil, 0
	elseif t < q.t then
		return "falling", 1 - (q.t - t) / Eruption.SHADOW
	end
	return "down", 1
end

-- ---- Medals -----------------------------------------------------------------------------------------------------------

-- By how many seconds ahead of the lava they reach the Coast Road: any at all is an escape.
Eruption.GOALS = { 0, 8, 17 }
function Eruption.lead(secs: number): number
	return Eruption.REACH - secs
end
function Eruption.medal(lead: number): number
	local m = 0
	for i, goal in Eruption.GOALS do
		m = if lead >= goal then i else m
	end
	return m
end
Eruption.LEAST = 36 -- seconds nobody could do it under (server/Eruption)

-- ---- What's kept ---------------------------------------------------------------------------------------------------------

-- With the side quests, a key's highest value.
Eruption.MEDAL_KEY = "ember.medal" -- week * 4 + medal
Eruption.BEST_KEY = "ember.best" -- the best lead ever, hundredths
Eruption.OUT_KEY = "ember.escaped" -- got away once: the forge's door
Eruption.GOLD_KEY = "ember.gold"
Eruption.ATTR = "EmberRun" -- on the player: "week|medal|best ever|escaped|gold"
export type Kept = { medal: number, best: number, escaped: boolean, gold: boolean }
function Eruption.kept(st: { [string]: number }?, week: number): Kept
	local s = st or {}
	local m = s[Eruption.MEDAL_KEY] or 0
	return { medal = if m // 4 == week then m % 4 else 0, best = s[Eruption.BEST_KEY] or 0, escaped = (s[Eruption.OUT_KEY] or 0) > 0, gold = (s[Eruption.GOLD_KEY] or 0) > 0 }
end
function Eruption.encode(k: Kept, week: number): string
	return `{week}|{k.medal}|{k.best}|{if k.escaped then 1 else 0}|{if k.gold then 1 else 0}`
end
function Eruption.decode(text: any, week: number): Kept
	local w, m, b, e, g = string.match(if type(text) == "string" then text else "", "^(%d+)|(%d)|(%d+)|([01])|([01])$")
	return { medal = if tonumber(w) == week then tonumber(m) or 0 else 0, best = tonumber(b) or 0, escaped = e == "1", gold = g == "1" }
end

-- ---- Tavi's needle -------------------------------------------------------------------------------------------------------

-- What the needle at the Observatory draws for one player in one week, over and over: the mountain's
-- own beat, as big (3), middling (2) and small (1) kicks.
Eruption.BEATS = 6
function Eruption.beat(userId: number, week: number): { number }
	local r = roll((userId % 1000003) * 31 + week * 977 + 5)
	for _ = 1, 3 do
		r()
	end
	local out: { number } = {}
	while #out < Eruption.BEATS do
		local n = 1 + math.floor(r() * 3)
		-- (Never three the same in a row, and all three somewhere in it.)
		if not (out[#out] == n and out[#out - 1] == n) then
			table.insert(out, n)
		end
	end
	for n = 1, 3 do
		if not table.find(out, n) then
			out[n * 2 - 1] = n
		end
	end
	return out
end

return Eruption
