--!strict
-- The skiers and snowboarders on Snowcrest Peaks' runs (client/SnowSkiers draws them). Everyone goes
-- round and round their own hill: up on the Halfway Chair, the Halvard Gondola or the Magic Carpet,
-- across to the top of a run, down it between its gates, and back to the lift's queue.
--
-- Where each one is follows from the server's clock alone, like the chairs they sit on
-- (shared/SnowLifts): every player sees the same people in the same places. Their rounds last a
-- whole number of chairs, so there's always one there when it's their turn.
--
-- Plain arithmetic, so the tests can use it (tests/snowskiers: nobody skis through anything).

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Snow = shared("Snowcrest")
local Runs = shared("SnowRuns")
local Lifts = shared("SnowLifts")
local Slopes = shared("SnowSlopes")

local Skiers = {}

local WALK = 8 -- studs a second, shuffling along on the flat
local STEP = 4
local HOP = 0.7 -- seconds to sit down on a chair, and to get off it

-- hill: which run, and so which lift. board: a snowboard, not skis. slot: which chair of the round
-- they take (the carpet: how far round, 0..1). seat: which seat. lane: studs off the others' line.
-- pace: how quick they are.
export type One = { id: number, hill: string, board: boolean, slot: number, seat: number, lane: number, pace: number }

Skiers.LIST = {
	{ id = 1, hill = "edelweiss", board = false, slot = 0, seat = 4, lane = 1.8, pace = 1.02 },
	{ id = 2, hill = "edelweiss", board = false, slot = 0, seat = 1, lane = -1.8, pace = 0.96 },
	{ id = 3, hill = "edelweiss", board = true, slot = 7, seat = 4, lane = 1, pace = 1.05 },
	{ id = 4, hill = "edelweiss", board = false, slot = 12, seat = 1, lane = -1, pace = 0.98 },
	{ id = 5, hill = "edelweiss", board = false, slot = 18, seat = 4, lane = 2, pace = 1.04 },
	{ id = 6, hill = "edelweiss", board = true, slot = 18, seat = 1, lane = -2, pace = 0.97 },
	{ id = 7, hill = "edelweiss", board = false, slot = 26, seat = 4, lane = 0, pace = 1 },
	{ id = 8, hill = "devil", board = false, slot = 0, seat = 3, lane = 1.6, pace = 1.04 },
	{ id = 9, hill = "devil", board = true, slot = 6, seat = 6, lane = -1.6, pace = 0.98 },
	{ id = 10, hill = "devil", board = false, slot = 12, seat = 3, lane = 0, pace = 1.01 },
	{ id = 11, hill = "devil", board = false, slot = 18, seat = 6, lane = 1, pace = 1.03 },
	{ id = 12, hill = "bunny", board = false, slot = 0, seat = 0, lane = 0.6, pace = 1 },
	{ id = 13, hill = "bunny", board = false, slot = 0.21, seat = 0, lane = -0.6, pace = 1 },
	{ id = 14, hill = "bunny", board = true, slot = 0.48, seat = 0, lane = 0, pace = 1 },
	{ id = 15, hill = "bunny", board = false, slot = 0.74, seat = 0, lane = 0.4, pace = 1 },
} :: { One }

-- Each hill: its lift, how fast its people ski, and the ways they take between the lift and the run
-- ({ u, v }; from where the lift sets you down, and to where you get on it).
type Hill = { lift: string?, speed: number, out: { { number } }, back: { { number } } }
local HILLS: { [string]: Hill } = {
	edelweiss = {
		lift = "chair",
		speed = 27,
		out = { { 372, 10863 }, { 356, 10849 } },
		back = { { 172, 10222 }, { 166, 10198 }, { 136, 10180 }, { 98, 10184 }, { 40, 10176 }, { -22, 10168 }, { -46, 10176 }, { -61, 10192 }, { -57, 10204 }, { -51.5, 10216 } },
	},
	devil = {
		lift = "gondola",
		speed = 36,
		-- (Along the flat between the cafe's back and the summit's rock, not over the rock.)
		out = { { 634, 11172 }, { 643, 11179 }, { 654, 11180.5 }, { 690, 11180.5 }, { 718, 11180.5 }, { 732, 11183 }, { 739, 11178 }, { 741, 11163 } },
		back = { { 250, 10214 }, { 214, 10186 }, { 150, 10174 }, { 96, 10176 }, { 78, 10192 }, { 80, 10208 } },
	},
	bunny = {
		speed = 15,
		out = { { 499, 10122 }, { 494, 10129 }, { 486, 10125 } },
		back = { { 192, 10098 }, { 182, 10082 }, { 186, 10058 }, { 214, 10038 }, { 260, 10026 }, { 330, 10030 }, { 390, 10034 }, { 410, 10041 } },
	},
}

-- ---- Their ways down -----------------------------------------------------------------------------

-- A point of a way: { x, z, seconds from its start, the snow's height, 1 where they're on the run }.
type Way = { pts: { { number } }, dur: number, a: { number }, b: { number } }

-- How far to the side of a run's middle someone is s studs down it: through its gates, past its
-- kickers, and easing from one to the next.
local function sideAt(knots: { { number } }, s: number): number
	for i = 2, #knots do
		local a, b = knots[i - 1], knots[i]
		if s <= b[1] then
			local t = math.clamp((s - a[1]) / math.max(b[1] - a[1], 1e-6), 0, 1)
			return a[2] + (b[2] - a[2]) * t * t * (3 - 2 * t)
		end
	end
	return knots[#knots][2]
end
local function knotsOf(key: string): { { number } }
	local r = Runs.BY_KEY[key]
	local len = Runs.line(key).len
	local out: { { number } } = { { 0, 0 } }
	for _, g in Runs.gates(key) do
		table.insert(out, { g.s, g.off })
	end
	for _, j in r.jumps or {} do
		-- (Past a kicker on the side of the gate they've come through.)
		local s, off, best = j * len + Runs.KICK.len / 2, 0, math.huge
		for _, g in Runs.gates(key) do
			if g.s < s and s - g.s < best then
				best, off = s - g.s, g.off
			end
		end
		local by = (if off < 0 then -1 else 1) * (Runs.KICK.half + 6)
		table.insert(out, { s - 14, by })
		table.insert(out, { s + 14, by })
	end
	table.insert(out, { len, 0 })
	table.sort(out, function(a, b)
		return a[1] < b[1]
	end)
	return out
end

-- A smooth line through { u, v } points, a point every STEP or so (all but the last one).
local function curve(P: { { number } }, add: (number, number) -> ())
	local n = #P
	for i = 1, n - 1 do
		local a, b, c, d = P[math.max(i - 1, 1)], P[i], P[i + 1], P[math.min(i + 2, n)]
		local k = math.max(1, math.ceil(math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2) / STEP))
		for j = 0, k - 1 do
			local t = j / k
			local t2, t3 = t * t, t * t * t
			local q = {}
			for e = 1, 2 do
				q[e] = 0.5 * (2 * b[e] + (c[e] - a[e]) * t + (2 * a[e] - 5 * b[e] + 4 * c[e] - d[e]) * t2 + (3 * b[e] - a[e] - 3 * c[e] + d[e]) * t3)
			end
			add(q[1], q[2])
		end
	end
end

local ways: { [number]: Way } = {}
local function wayOf(o: One): Way
	local have = ways[o.id]
	if have then
		return have
	end
	local hill = HILLS[o.hill]
	local a: { number }, b: { number }
	if hill.lift then
		local s, w = Lifts.stand(hill.lift, "top", true)
		a = { Snow.frame(Lifts.toWorld(hill.lift, s, w)) }
		s, w = Lifts.stand(hill.lift, "bottom")
		b = { Snow.frame(Lifts.toWorld(hill.lift, s, w)) }
	else
		a, b = { Runs.CARPET.u1, Runs.CARPET.v1 }, { Runs.CARPET.u0, Runs.CARPET.v0 }
	end
	local len = Runs.line(o.hill).len
	local knots = knotsOf(o.hill)
	local uv: { { number } } = {} -- { u, v, on the run (0 / 1), how far down it }
	local function put(on: number, s: number): (number, number) -> ()
		return function(u: number, v: number)
			table.insert(uv, { u, v, on, s })
		end
	end
	local first = { Runs.at(o.hill, 6) }
	local out = { a }
	table.move(hill.out, 1, #hill.out, 2, out)
	table.insert(out, { first[1], first[2] })
	curve(out, put(0, 0))
	local n = math.floor((len - 6) / STEP)
	for i = 0, n do
		local s = 6 + i * (len - 6) / n
		local u, v, _, du, dv = Runs.at(o.hill, s)
		-- (Into their own lane past the start gate, out of it before the end.)
		local off = sideAt(knots, s) + o.lane * math.clamp(math.min(s - 20, len - s) / 60, 0, 1)
		put(1, s)(u - dv * off, v + du * off)
	end
	local back = { { uv[#uv][1], uv[#uv][2] } }
	table.remove(uv)
	table.move(hill.back, 1, #hill.back, 2, back)
	table.insert(back, b)
	curve(back, put(0, len))
	table.insert(uv, { b[1], b[2], 0, len })
	-- The seconds: up to speed over the first of the run, easing off past the finish.
	local pts: { { number } } = {}
	local t = 0
	local speed = WALK
	for i, q in uv do
		local x, z = Snow.toWorld(q[1], q[2])
		if i > 1 then
			local p = pts[i - 1]
			local d = math.sqrt((x - p[1]) ^ 2 + (z - p[2]) ^ 2)
			local want = if q[3] == 1 then hill.speed else WALK
			-- (Slower where it bends.)
			if q[3] == 1 and i > 3 and i < #uv - 3 then
				local e, f = uv[i - 3], uv[i + 3]
				local ax, ay, bx, by = q[1] - e[1], q[2] - e[2], f[1] - q[1], f[2] - q[2]
				local cos = (ax * bx + ay * by) / math.max(math.sqrt((ax * ax + ay * ay) * (bx * bx + by * by)), 1e-6)
				want *= math.clamp(0.55 + 0.45 * (cos - 0.75) / 0.23, 0.55, 1)
			end
			speed += math.clamp(want - speed, -d * 0.5, d * 0.28)
			t += d / math.max(speed, 2) / o.pace
		end
		pts[i] = { x, z, t, Snow.sample(x, z).h, q[3] }
	end
	local way: Way = { pts = pts, dur = t, a = pts[1], b = pts[#pts] }
	ways[o.id] = way
	return way
end

local function along(way: Way, t: number): (number, number, number, number, number)
	local pts = way.pts
	t = math.clamp(t, 0, way.dur)
	local lo, hi = 1, #pts
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if pts[mid][3] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = pts[lo], pts[hi]
	local d = math.max(b[3] - a[3], 1e-6)
	local f = (t - a[3]) / d
	local x, z = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
	local speed = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / d
	return x, z, a[4] + (b[4] - a[4]) * f, if a[5] == 1 and b[5] == 1 then 1 else 0, speed
end

-- ---- Their rounds --------------------------------------------------------------------------------

-- Seconds round for everyone on a hill: the lift, the slowest one's way down, a moment in the queue.
local rounds: { [string]: number } = {}
local function carpetSecs(): number
	return (Slopes.CARPET.len - 2.5) / Runs.CARPET.speed
end
function Skiers.round(hill: string): number
	local have = rounds[hill]
	if have then
		return have
	end
	local dur = 0
	for _, o in Skiers.LIST do
		if o.hill == hill then
			dur = math.max(dur, wayOf(o).dur)
		end
	end
	local lift = HILLS[hill].lift
	local t = dur + carpetSecs() + 1.5
	if lift then
		local gap = Lifts.shape(lift).gap
		t = math.ceil((dur + Lifts.ride(lift, "bottom") + 2) / gap) * gap
	end
	rounds[hill] = t
	return t
end

-- What someone's doing: "ski" (on the run), "walk" (to or from the lift), "wait" (in the queue),
-- "lift" (sat on it: `car` and `seat` say where), "carpet".
export type State = {
	mode: string,
	x: number,
	y: number, -- their feet; a seat's top on a lift
	z: number,
	yaw: number,
	pitch: number, -- the slope they're on, down positive
	lean: number, -- into a turn (to their +x side positive)
	speed: number,
	car: number?,
	hop: number?, -- 0..1 onto the seat, or off it
}

-- The snow's height at (x, z), or a station's deck over it.
local DECKS = { chair = { 17, -16, 22 }, gondola = { 23.5, -21.5, 25.5 } } -- { half as wide, from, to } round its wheel
local function floorOf(hill: string, x: number, z: number, h: number): number
	local lift = HILLS[hill].lift
	if lift then
		local g = Lifts.shape(lift)
		local u, v = Snow.frame(x, z)
		local a, b = u - g.u0, v - g.v0
		local s, w = a * g.du + b * g.dv, b * g.du - a * g.dv
		local d = DECKS[lift]
		if math.abs(w) < d[1] then
			if s > d[2] and s < d[3] then
				return math.max(h, Lifts.floor(lift, "bottom"))
			elseif g.len - s > d[2] and g.len - s < d[3] then
				return math.max(h, Lifts.floor(lift, "top"))
			end
		end
	end
	return h
end

local function turn(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

function Skiers.at(o: One, now: number, exact: boolean?): State
	local hill = HILLS[o.hill]
	local way = wayOf(o)
	local lift = hill.lift
	local T = Skiers.round(o.hill)
	local up = if lift then Lifts.ride(lift, "bottom") else carpetSecs()
	local t: number
	if lift then
		local g = Lifts.shape(lift)
		-- (A chair stands at the boarding point at board, board + gap, ...)
		local board = Lifts.timeTo(lift, (Lifts.stops(lift, "bottom")))
		t = (now - board - o.slot * g.gap) % T
	else
		t = (now - o.slot * T) % T
	end
	if t < up then
		if lift then
			local g = Lifts.shape(lift)
			local k = math.floor((Lifts.timeTo(lift, (Lifts.stops(lift, "bottom"))) - (now - t)) / g.gap + 0.5) % g.cars
			if k == 0 then
				k = g.cars
			end
			local cx, cy, cz, cyaw = Lifts.car(lift, k, now)
			local s = Lifts.SEATS[lift][o.seat]
			local c, n = math.cos(cyaw), math.sin(cyaw)
			local x, y, z = cx + s[1] * c + s[3] * n, cy + s[2], cz - s[1] * n + s[3] * c
			local yaw = cyaw + s[4]
			local hop = math.min(t / HOP, (up - t) / HOP, 1)
			if hop < 1 then
				local e = if t < up / 2 then way.b else way.a
				local k2 = hop * hop * (3 - 2 * hop)
				local fy = Lifts.floor(lift, if t < up / 2 then "bottom" else "top")
				x, y, z = e[1] + (x - e[1]) * k2, fy + (y - fy) * k2, e[2] + (z - e[2]) * k2
			end
			return { mode = "lift", x = x, y = y, z = z, yaw = yaw, pitch = 0, lean = 0, speed = 0, car = k, hop = hop }
		end
		local C = Slopes.CARPET
		local f = C.frame
		local z = 1.5 + t * Runs.CARPET.speed
		local y = f.y + Slopes.carpetY(z)
		return { mode = "carpet", x = f.x + math.sin(f.yaw) * z, y = y, z = f.z + math.cos(f.yaw) * z, yaw = f.yaw, pitch = -math.atan((Slopes.carpetY(z + 1) - Slopes.carpetY(z - 1)) / 2), lean = 0, speed = 0 }
	end
	t -= up
	local waiting = t >= way.dur
	local s = math.min(t, way.dur)
	local x, z, h, on, speed = along(way, s)
	-- The way they're heading, eased over a moment, and how sharply it's turning.
	local function heading(e: number): (number, number, number)
		local x0, z0, h0 = along(way, e - 0.3)
		local x1, z1, h1 = along(way, e + 0.3)
		return math.atan2(x1 - x0, z1 - z0), h0 - h1, math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	end
	local e = math.clamp(s, 0.35, way.dur - 0.35)
	local yaw, drop, run = heading(e)
	local y = floorOf(o.hill, x, z, if exact then Snow.sample(x, z).h + Runs.kicker(Snow.frame(x, z)) else h)
	if not lift and s < 0.6 then
		-- (Off the end of the carpet, a step down to the snow.)
		local C = Slopes.CARPET
		y = math.max(y, C.frame.y + Slopes.carpetY(C.len) + (y - C.frame.y - Slopes.carpetY(C.len)) * s / 0.6)
	end
	if waiting then
		return { mode = "wait", x = x, y = y, z = z, yaw = yaw, pitch = 0, lean = 0, speed = 0 }
	end
	-- (Shuffling about between the lift and the run, off a station's step: never tipped far over.)
	local tilt = math.atan2(drop, math.max(run, 0.1))
	local lean = 0
	if on == 1 then
		local rate = turn((heading(math.max(e - 0.25, 0.35))), (heading(math.min(e + 0.25, way.dur - 0.35)))) / 0.5
		lean = math.clamp(rate * speed / 75, -0.6, 0.6)
	end
	return { mode = if on == 1 then "ski" else "walk", x = x, y = y, z = z, yaw = yaw, pitch = if on == 1 then tilt else math.clamp(tilt, -0.3, 0.3), lean = lean, speed = speed }
end

-- Whether one of these is sat in a chair's seat (client/SnowLifts puts you in another).
function Skiers.sits(lift: string, car: number, seat: number, now: number): boolean
	for _, o in Skiers.LIST do
		if HILLS[o.hill].lift == lift and o.seat == seat then
			local s = Skiers.at(o, now)
			if s.mode == "lift" and s.car == car then
				return true
			end
		end
	end
	return false
end

return Skiers
