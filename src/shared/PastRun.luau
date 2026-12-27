--!strict
-- The two drives at the end of the 1955 mystery (shared/PastCase): following the ice truck from
-- Steele's gates to the old cannery without its driver noticing, and racing the Tomorrow from there
-- round the ring road to the show before midnight, two of Steele's cars behind. All in the town's
-- frame (shared/Past). Plain arithmetic: client/PastRun plays them, server/PastCase checks the
-- times, the tests drive both.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Town = shared("PastTown")

local Run = {}

type Pt = { number }

-- ---- A way to drive -------------------------------------------------------------------------------

export type Path = { a: { number }, b: { number }, yaw: { number }, top: { number }, n: number, step: number, length: number }
local STEP = 3

-- Its corners rounded off, then a point every STEP studs with the way it faces there and how fast
-- a truck would take it.
local function path(pts: { Pt }, most: number): Path
	for _ = 1, 3 do
		local out: { Pt } = { pts[1] }
		for i = 1, #pts - 1 do
			local p, q = pts[i], pts[i + 1]
			-- (No more than 14 studs off each corner, so a long straight stays where it is.)
			local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
			local cut = math.min(0.25, 14 / math.max(len, 1))
			table.insert(out, { p[1] + (q[1] - p[1]) * cut, p[2] + (q[2] - p[2]) * cut })
			table.insert(out, { q[1] + (p[1] - q[1]) * cut, q[2] + (p[2] - q[2]) * cut })
		end
		table.insert(out, pts[#pts])
		pts = out
	end
	local w: Path = { a = {}, b = {}, yaw = {}, top = {}, n = 0, step = STEP, length = 0 }
	local into = 0
	for i = 1, #pts - 1 do
		local p, q = pts[i], pts[i + 1]
		local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		while into <= len do
			w.n += 1
			w.a[w.n], w.b[w.n] = p[1] + (q[1] - p[1]) * into / math.max(len, 1e-6), p[2] + (q[2] - p[2]) * into / math.max(len, 1e-6)
			into += STEP
		end
		into -= len
	end
	w.length = (w.n - 1) * STEP
	for k = 1, w.n do
		local i, j = math.max(1, k - 1), math.min(w.n, k + 1)
		w.yaw[k] = math.atan2(w.a[j] - w.a[i], w.b[j] - w.b[i])
	end
	for k = 1, w.n do
		local i, j = math.max(1, k - 2), math.min(w.n, k + 2)
		local turn = math.abs((w.yaw[j] - w.yaw[i] + math.pi) % (2 * math.pi) - math.pi)
		w.top[k] = if turn > 1e-3 then math.clamp(math.sqrt(16 * (j - i) * STEP / turn), 10, most) else most
	end
	for k = w.n - 1, 1, -1 do
		w.top[k] = math.min(w.top[k], math.sqrt(w.top[k + 1] ^ 2 + 2 * 10 * STEP))
	end
	return w
end

-- Where s studs along it is: a, b, yaw.
function Run.point(w: Path, s: number): (number, number, number)
	local x = math.clamp(s / STEP, 0, w.n - 1)
	local k = math.min(math.floor(x) + 1, w.n - 1)
	local f = x - (k - 1)
	local d = (w.yaw[k + 1] - w.yaw[k] + math.pi) % (2 * math.pi) - math.pi
	return w.a[k] + (w.a[k + 1] - w.a[k]) * f, w.b[k] + (w.b[k + 1] - w.b[k]) * f, w.yaw[k] + d * f
end
-- The nearest point of it to (a, b): how far along, and how far off.
function Run.nearest(w: Path, a: number, b: number): (number, number)
	local best, at = math.huge, 1
	for k = 1, w.n do
		local d = (w.a[k] - a) ^ 2 + (w.b[k] - b) ^ 2
		if d < best then
			best, at = d, k
		end
	end
	return (at - 1) * STEP, math.sqrt(best)
end

local RA, RB, C = Town.RA, Town.RB, Town.CORNER
local LANE = 5
-- A stretch of arc about (ca, cb), radius r, from angle t0 to t1 (0 = east, a quarter = south).
local function arc(out: { Pt }, ca: number, cb: number, r: number, t0: number, t1: number)
	local n = math.max(2, math.ceil(math.abs(t1 - t0) / 0.2))
	for k = 0, n do
		local t = t0 + (t1 - t0) * k / n
		table.insert(out, { ca + r * math.cos(t), cb + r * math.sin(t) })
	end
end

-- ---- Following the truck --------------------------------------------------------------------------

-- Down the lane from the house, along Main Street, round the square and out by the south to the
-- cannery's yard.
do
	local pts: { Pt } = { { -588, -243 }, { -560, -234 }, { -420, -198 }, { -312, -170 }, { -RA - LANE, -148 }, { -RA - LANE, -12 }, { -RA + 8, LANE }, { -RA + 26, LANE }, { -80, LANE } }
	arc(pts, 0, 0, 48, math.pi - 0.5, math.pi / 2 + 0.5)
	for _, p in { { -LANE, 80 }, { -LANE, RB - 24 }, { 24, RB + LANE }, { RA - C - 20, RB + LANE } } do
		table.insert(pts, p)
	end
	arc(pts, RA - C, RB - C, C + LANE, math.pi / 2, 1)
	for _, p in { { 300, 186 }, { 330, 184 }, { 400, 234 }, { 590, 276 }, { 622, 292 }, { 650, 306 } } do
		table.insert(pts, p)
	end
	Run.TRAIL = path(pts, 27)
end
-- Where he pulls over for a look behind him.
Run.LOOKS = { 330, 880, 1180 }
Run.LOOK_FOR = 4 -- seconds each time
Run.CLOSE = 30 -- studs: nearer than this he starts to wonder
Run.CLOSE_LOOK = 52 -- ... and while he's looking
Run.WONDER = 1.7 -- seconds of it before he's sure
Run.FAR = 190 -- studs behind that you've lost him at
Run.LOSE = 5 -- ... after this long
Run.START = { 45, 170 } -- how far off he has to be followed from to set off

export type Trail = { s: number, v: number, from: number, look: number, looked: number, wonder: number, far: number, waiting: boolean, ready: number }
function Run.trail(from: number?): Trail
	local s = from or 0
	local looked = 0
	for i, x in Run.LOOKS do
		if s >= x - 1 then
			looked = i
		end
	end
	return { s = s, v = 0, from = s, look = 0, looked = looked, wonder = 0, far = 0, waiting = true, ready = 0 }
end
-- One frame of it: the player `away` studs from the truck in a car (nil: on foot, or nowhere near);
-- room: how clear the road is ahead of him (0 to 1). Returns what's happened: nil, "off" (he sets
-- off), "seen", "lost" or "there"; after "seen" or "lost" he waits at the last place he stopped.
function Run.follow(st: Trail, dt: number, away: number?, room: number?): string?
	local w = Run.TRAIL
	if st.waiting then
		local ok = away ~= nil and away > Run.START[1] and away < Run.START[2]
		st.ready = if ok then st.ready + dt else 0
		if st.ready > 1 then
			st.waiting = false
			return "off"
		end
		return nil
	end
	local want = w.top[math.clamp(math.floor(st.s / STEP) + 1, 1, w.n)] * (room or 1)
	local nextLook = Run.LOOKS[st.looked + 1]
	if st.look > 0 then
		st.look -= dt
		want = 0
	elseif nextLook then
		local left = nextLook - st.s
		if left < 0.6 then
			st.look = Run.LOOK_FOR
			st.looked += 1
			st.from = st.s
			want = 0
		else
			want = math.min(want, math.sqrt(2 * 9 * left))
		end
	end
	want = math.min(want, math.sqrt(2 * 9 * math.max(0, w.length - st.s)) + 0.5)
	st.v += math.clamp(want - st.v, -22 * dt, 9 * dt)
	st.s = math.min(w.length, st.s + st.v * dt)
	if st.s >= w.length - 1 then
		return "there"
	end
	local near = if st.look > 0 then Run.CLOSE_LOOK else Run.CLOSE
	if away and away < near then
		st.wonder += dt
	else
		st.wonder = math.max(0, st.wonder - dt * 0.6)
	end
	st.far = if not away or away > Run.FAR then st.far + dt else 0
	local out = if st.wonder > Run.WONDER then "seen" elseif st.far > Run.LOSE then "lost" else nil
	if out then
		local fresh = Run.trail(st.from)
		for k, x in fresh :: any do
			(st :: any)[k] = x
		end
	end
	return out
end
-- The least time the whole of it can take, for the server.
Run.TRAIL_TIME = Run.TRAIL.length / 27 + #Run.LOOKS * Run.LOOK_FOR - 4

-- ---- The race -------------------------------------------------------------------------------------

-- Main Street's end is blocked, so it's the long way: the lane, the ring road by the south and the
-- west, down the Avenue from the north to the square.
do
	local pts: { Pt } = { { 614, 312 }, { 614, 292 }, { 590, 280 }, { 400, 240 }, { 330, 190 }, { 300, 180 } }
	arc(pts, RA - C, RB - C, C - LANE, 0.6, math.pi / 2)
	table.insert(pts, { -(RA - C), RB - LANE })
	arc(pts, -(RA - C), RB - C, C - LANE, math.pi / 2, math.pi)
	table.insert(pts, { -(RA - LANE), -(RB - C) })
	arc(pts, -(RA - C), -(RB - C), C - LANE, math.pi, math.pi * 1.5)
	table.insert(pts, { -26, -(RB - LANE) })
	table.insert(pts, { -LANE, -(RB - 28) })
	table.insert(pts, { -LANE, -78 })
	Run.RACE = path(pts, 60)
end
-- The gates to go through: how far along each is, the last the finish by the square.
Run.GATES = {}
do
	local L = Run.RACE.length
	for i = 1, 8 do
		Run.GATES[i] = if i == 8 then L - 2 else math.floor(L * i / 8)
	end
end
Run.GATE = 24 -- studs from its middle that counts as through it
Run.TIME = 45 -- seconds to midnight
Run.GRACE = 6 -- (... for a slow connection, on the server's own watch)
Run.LEAST = Run.RACE.length / 140
Run.GRAB = 11 -- studs: one of his cars this close ...
Run.SLOW = 14 -- ... while you're slower than this (studs a second) ...
Run.HOLD = 2.2 -- ... for this long, and they have you

-- His two cars go where you went: how fast one goes `gap` studs of road behind you when you're
-- doing `yours`, `i` the first or the second.
function Run.chaser(gap: number, yours: number, i: number): number
	local want = 26 + i * 12
	return math.clamp(math.abs(yours) * 0.96 + (gap - want) * 0.55, 0, 135)
end
-- Where they start: across the yard, so many studs of road behind you, a moment after you do.
Run.LEAD_IN = path({ { 688, 262 }, { 668, 290 }, { 640, 306 }, { 614, 314 } }, 60)
Run.HEAD_START = { 60, 80 }
Run.WAIT = 1.4
-- Where Main Street's blocked, so far east of the square.
Run.BLOCK = 267
-- How high the show's stage is.
Run.STAGE_TOP = 3.02

return Run
