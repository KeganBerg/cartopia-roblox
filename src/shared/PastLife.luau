--!strict
-- Who and what moves in the Velora of 1955 (shared/Past), and where each is at any moment of the
-- evening: the cars going round its streets, the cars parked along them, the people out walking and
-- the ones standing about. client/PastLife draws them.
--
-- Everything goes by the server's clock and nothing else, so every player in the town sees the same
-- car at the same corner at the same minute, evening after evening: that's what lets a clue be
-- "the milk van passes the bank at half past eight".
--
-- The town's frame is shared/Past's: a east, b south. Headings are yaws (+z of a model forward),
-- so a car driving east has yaw pi / 2.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Past = shared("Past")
local Case = shared("PastCase")
local Clues = shared("PastClues")
local Places = shared("PastPlaces")
local Town = shared("PastTown")

local Life = {}

local PI = math.pi
local HALF_PI = PI / 2

type Pt = { number }

-- ---- The streets, as routes ---------------------------------------------------------------------

local LANE = 5 -- how far right of the middle a car keeps
local ROUND = 48 -- the square's roundabout: where cars go round it
local JOIN = math.rad(28) -- how far round from a street they come onto it and leave it
local TRIM = 21 -- how far short of a corner's middle a car starts its turn
Life.LANE, Life.ROUND = LANE, ROUND

-- The junctions: west and east ends of Main Street, north and south of the Avenue, on the ring road.
local JUNCTION: { [string]: Pt } = {
	W = { -Town.RA, 0 },
	E = { Town.RA, 0 },
	N = { 0, -Town.RB },
	S = { 0, Town.RB },
}
-- Which way each lies from the square (radians, b south): how the roundabout's exits stand.
local ANGLE: { [string]: number } = { E = 0, S = HALF_PI, W = PI, N = -HALF_PI }

-- `pts` moved over to the right by d of the way they run.
local function aside(pts: { Pt }, d: number): { Pt }
	local out = {}
	for i, p in pts do
		local q, r = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
		local da, db = r[1] - q[1], r[2] - q[2]
		local l = math.sqrt(da * da + db * db)
		out[i] = { p[1] - db / l * d, p[2] + da / l * d }
	end
	return out
end

-- The ring road's middle from one junction round a corner to the next, TRIM short of each.
local function quarter(from: string, to: string): { Pt }
	local f, t = JUNCTION[from], JUNCTION[to]
	local sa, sb = math.sign(f[1] + t[1]), math.sign(f[2] + t[2])
	local C = Town.CORNER
	local ca, cb = sa * (Town.RA - C), sb * (Town.RB - C)
	local pts: { Pt } = {}
	-- (From the end on Main Street round to the one on the Avenue; turned about if need be.)
	table.insert(pts, { sa * Town.RA, sb * TRIM })
	for k = 0, 10 do
		local an = k / 10 * HALF_PI
		table.insert(pts, { ca + sa * C * math.cos(an), cb + sb * C * math.sin(an) })
	end
	table.insert(pts, { sa * TRIM, sb * Town.RB })
	if f[1] == 0 then
		local back = {}
		for i = #pts, 1, -1 do
			table.insert(back, pts[i])
		end
		pts = back
	end
	return pts
end

-- A curve from a to b, leaving along (da, db) and arriving along (ea, eb): a cubic whose handles
-- are as long as suits a road's corner.
local function bend(out: { Pt }, a: Pt, da: number, db: number, b: Pt, ea: number, eb: number)
	local d = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	local h = d * 0.39
	for k = 1, 9 do
		local t = k / 10
		local u = 1 - t
		local c1, c2, c3, c4 = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
		table.insert(out, {
			c1 * a[1] + c2 * (a[1] + da * h) + c3 * (b[1] - ea * h) + c4 * b[1],
			c1 * a[2] + c2 * (a[2] + db * h) + c3 * (b[2] - eb * h) + c4 * b[2],
		})
	end
end

local function dirAt(pts: { Pt }, last: boolean): (number, number)
	local p, q = pts[if last then #pts - 1 else 1], pts[if last then #pts else 2]
	local da, db = q[1] - p[1], q[2] - p[2]
	local l = math.sqrt(da * da + db * db)
	return da / l, db / l
end

-- The way through a list of junctions and back to the first: "C" between two of them goes by way of
-- the square, round its garden the way everyone drives round it; without, along the ring road.
local function route(stops: { string }): { Pt }
	local legs: { { Pt } } = {}
	local n = #stops
	local i = 1
	while i <= n do
		local from = stops[i]
		local via = stops[i % n + 1]
		if via == "C" then
			local to = stops[(i + 1) % n + 1]
			local f, t = ANGLE[from], ANGLE[to]
			local RIM = Town.CIRCLE + 8
			local reach = math.max(math.abs(JUNCTION[from][1]), math.abs(JUNCTION[from][2])) - TRIM
			table.insert(legs, aside({ { math.cos(f) * reach, math.sin(f) * reach }, { math.cos(f) * RIM, math.sin(f) * RIM } }, LANE))
			local a0, a1 = f - JOIN, t + JOIN
			while a1 > a0 - 0.2 do
				a1 -= 2 * PI
			end
			local arc: { Pt } = {}
			local steps = math.ceil((a0 - a1) / 0.13)
			for k = 0, steps do
				local an = a0 + (a1 - a0) * k / steps
				table.insert(arc, { math.cos(an) * ROUND, math.sin(an) * ROUND })
			end
			table.insert(legs, arc)
			reach = math.max(math.abs(JUNCTION[to][1]), math.abs(JUNCTION[to][2])) - TRIM
			table.insert(legs, aside({ { math.cos(t) * RIM, math.sin(t) * RIM }, { math.cos(t) * reach, math.sin(t) * reach } }, LANE))
			i += 2
		else
			table.insert(legs, aside(quarter(from, via), LANE))
			i += 1
		end
	end
	local out: { Pt } = {}
	for k, leg in legs do
		for _, p in leg do
			table.insert(out, p)
		end
		local nextLeg = legs[k % #legs + 1]
		local da, db = dirAt(leg, true)
		local ea, eb = dirAt(nextLeg, false)
		bend(out, leg[#leg], da, db, nextLeg[1], ea, eb)
	end
	return out
end

-- ---- Going round one in time --------------------------------------------------------------------

-- A closed way measured out for something that goes round it: the points every STEP studs, the way
-- it faces at each, and the moment (0 to 1 of a lap) it gets there.
export type Way = { a: { number }, b: { number }, yaw: { number }, when: { number }, n: number, length: number, step: number }

local function measure(pts: { Pt }, step: number, paceAt: (i: number, ways: Way) -> number, ease: number, holds: { { number } }?): Way
	-- Points an even distance apart.
	local total = 0
	local m = #pts
	for i = 1, m do
		local p, q = pts[i], pts[i % m + 1]
		total += math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
	end
	local n = math.floor(total / step + 0.5)
	local w: Way = { a = {}, b = {}, yaw = {}, when = {}, n = n, length = total, step = total / n }
	local i, into = 1, 0
	for k = 0, n - 1 do
		local want = k * total / n
		while true do
			local p, q = pts[i], pts[i % m + 1]
			local l = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
			if into + l >= want or i == m then
				local f = if l > 0 then math.clamp((want - into) / l, 0, 1) else 0
				w.a[k + 1], w.b[k + 1] = p[1] + (q[1] - p[1]) * f, p[2] + (q[2] - p[2]) * f
				break
			end
			into += l
			i += 1
		end
	end
	for k = 1, n do
		local p, q = (k - 2) % n + 1, k % n + 1
		w.yaw[k] = math.atan2(w.a[q] - w.a[p], w.b[q] - w.b[p])
	end
	-- How fast it goes at each, easing off for what's ahead and picking up again after it.
	local v = {}
	for k = 1, n do
		v[k] = paceAt(k, w)
	end
	for _ = 1, 2 do
		for k = 1, n do
			local before = v[(k - 2) % n + 1]
			v[k] = math.min(v[k], math.sqrt(before * before + 2 * ease * w.step))
		end
		for k = n, 1, -1 do
			local after = v[k % n + 1]
			v[k] = math.min(v[k], math.sqrt(after * after + 2 * ease * w.step))
		end
	end
	-- (holds: { how far round (0 to 1), seconds it stops there }, on top.)
	local at = 0
	local held = {}
	for _, h in (holds or {}) :: { { number } } do
		held[math.floor(h[1] * n) % n + 1] = h[2]
	end
	for k = 1, n do
		w.when[k] = at
		at += (held[k] or 0) + w.step * 2 / (v[k] + v[k % n + 1])
	end
	for k = 1, n do
		w.when[k] /= at
	end
	return w
end

local function turnBetween(p: number, q: number, f: number): number
	local d = (q - p + PI) % (2 * PI) - PI
	return p + d * f
end

-- Where on `w` it is, `lap` (0 to 1) of the way through its lap: a, b, yaw, and how far round
-- (studs), which stops changing while it stands still.
function Life.along(w: Way, lap: number): (number, number, number, number)
	lap %= 1
	local lo, hi = 1, w.n
	while lo < hi do
		local m = math.ceil((lo + hi) / 2)
		if w.when[m] <= lap then
			lo = m
		else
			hi = m - 1
		end
	end
	local k = lo
	local j = k % w.n + 1
	local t0, t1 = w.when[k], if j == 1 then 1 else w.when[j]
	local f = if t1 > t0 then (lap - t0) / (t1 - t0) else 0
	-- (A stop's all at the start of its stretch: it sets off again in the last moment of it.)
	local usual = w.step / w.length * 1.9
	if t1 - t0 > usual * 2 then
		f = math.clamp(1 - (t1 - lap) / usual, 0, 1)
	end
	return w.a[k] + (w.a[j] - w.a[k]) * f, w.b[k] + (w.b[j] - w.b[k]) * f, turnBetween(w.yaw[k], w.yaw[j], f), (k - 1 + f) * w.step
end

-- ---- Cars ---------------------------------------------------------------------------------------

Life.LAPS = 9 -- every car goes round this many times an evening, whatever its way
local GRIP = 15 -- how hard it'll corner, studs a second a second

local function carWay(stops: { string }): Way
	return measure(route(stops), 3, function(k: number, w: Way): number
		local n = w.n
		local p, q = w.yaw[(k - 3) % n + 1], w.yaw[(k + 1) % n + 1]
		local d = math.abs((q - p + PI) % (2 * PI) - PI)
		local r = if d > 1e-4 then 4 * w.step / d else 1e4
		return math.clamp(math.sqrt(GRIP * r), 9, 30)
	end, 11)
end

local WAYS = {
	{ "W", "C", "E", "N" }, -- east along Main Street, back round the north
	{ "E", "C", "W", "S" }, -- west along Main Street, back round the south
	{ "N", "C", "S", "E" }, -- down the Avenue, back round the east
	{ "S", "C", "N", "W" }, -- up the Avenue, back round the west
	{ "N", "E", "S", "W" }, -- round the ring road
}
local ways: { Way } = {}
function Life.way(i: number): Way
	if not ways[i] then
		ways[i] = carWay(WAYS[i])
	end
	return ways[i]
end

export type Car = { model: string, color: string?, way: number, slot: number, phone: boolean? }
-- (slot: where in its lap it is at the evening's start. tests/pastlife checks that no two ever
-- meet; tools used to pick them are in that test's `slots`.)
Life.CARS = {
	{ model = "svc:hardtop55", color = "#2a9d9b", way = 1, slot = 0.873, phone = true },
	{ model = "svc:sedan55", color = "#7fa8c9", way = 2, slot = 0.432, phone = true },
	{ model = "svc:cab55", way = 3, slot = 0.308, phone = true },
	{ model = "svc:milkvan55", way = 5, slot = 0.107, phone = true },
	{ model = "svc:wagon55", color = "#8d2f2b", way = 4, slot = 0.327, phone = true },
	{ model = "svc:patrol55", way = 5, slot = 0.2, phone = true },
	{ model = "svc:hardtop55", color = "#d9576b", way = 2, slot = 0.528 },
	{ model = "svc:pickup55", color = "#5f8f4e", way = 1, slot = 0.314 },
	{ model = "svc:sedan55", color = "#3f5f4a", way = 4, slot = 0.044 },
	{ model = "svc:hardtop55", color = "#e3c65b", way = 3, slot = 0.429 },
	{ model = "svc:sedan55", color = "#8b4a5a", way = 5, slot = 0.514 },
	{ model = "svc:wagon55", color = "#3d6a8a", way = 1, slot = 0.597 },
} :: { Car }

-- Where car c is at server time t (`late`: seconds it's behind its time): a, b, yaw, how far it's
-- rolled this lap.
function Life.carAt(c: Car, t: number, late: number?): (number, number, number, number)
	return Life.along(Life.way(c.way), Past.through(t - (late or 0)) * Life.LAPS + c.slot)
end

-- The cars standing along the streets: in Main Street's bays, in the lots
-- behind the shops and in front of the drive-in's screen.
export type Parked = { model: string, color: string?, a: number, b: number, yaw: number, phone: boolean?, truck: number? }
local parked: { Parked }? = nil
function Life.parked(): { Parked }
	if parked then
		return parked
	end
	local list: { Parked } = {}
	local PAINT = { "#c0392b", "#efe3c8", "#2f6f73", "#7fa8c9", "#e39aa8", "#3a3f4a", "#a8c686", "#d98a3d" }
	local MODEL = { "svc:hardtop55", "svc:sedan55", "svc:wagon55", "svc:hardtop55", "svc:pickup55", "svc:sedan55" }
	-- Main Street's bays: the lines stand at a0 + 9 (or 20) + 20 k (shared/PastTown), a car between
	-- two, facing the way its side of the street drives.
	-- { side of the square, stretch, which bay, side of the street }
	for i, s in {
		{ -1, 0, 0, -1 }, { -1, 0, 2, -1 }, { -1, 1, 1, -1 }, { -1, 1, 3, -1 }, { 1, 0, 1, -1 }, { 1, 1, 0, -1 }, { 1, 1, 2, -1 },
		{ -1, 0, 1, 1 }, { -1, 1, 0, 1 }, { -1, 1, 2, 1 }, { 1, 0, 0, 1 }, { 1, 0, 2, 1 }, { 1, 1, 1, 1 }, { 1, 1, 3, 1 },
	} do
		local from, to = 70 + s[2] * 101, 171 + s[2] * 101
		local a0 = if s[1] < 0 then -to else from
		local a = a0 + (if s[1] > 0 and s[2] == 0 then 20 else 9) + 20 * s[3] + 10
		table.insert(list, { model = MODEL[i % #MODEL + 1], color = PAINT[(i * 3) % #PAINT + 1], a = a, b = s[4] * (Town.MAIN - 4.2), yaw = s[4] * HALF_PI, phone = i % 2 == 1 })
	end
	-- In the lots behind the shops, noses to the wheel stops (shared/PastLand: 11 apart).
	for i, p in { { -1, -1, 3 }, { -1, 1, 8 }, { 1, -1, 5 }, { 1, 1, 2 }, { 1, 1, 9 }, { -1, 1, 4 } } do
		table.insert(list, { model = MODEL[(i * 2) % #MODEL + 1], color = PAINT[(i * 5 + 1) % #PAINT + 1], a = p[1] * 168 - 72.5 + p[3] * 11, b = p[2] * (88 + 7.4), yaw = if p[2] > 0 then 0 else PI, phone = i % 3 == 1 })
	end
	-- The dozen trucks of the first clue (shared/PastCase), backed into the same lots: their tyres to
	-- whoever comes to look.
	for k, t in Case.TRUCKS do
		table.insert(list, { model = t.model, color = t.color, a = t.su * 168 - 72.5 + t.bay * 11, b = t.sv * (88 + 7.4), yaw = if t.sv > 0 then PI else 0, phone = true, truck = k })
	end
	-- At the drive-in, noses to the screen (shared/PastPlaces: four rows, a speaker to each).
	local D = Places.DRIVEIN
	for i, p in { { 0, -20 }, { 0, 20 }, { 1, -34 }, { 1, 20 }, { 1, 48 }, { 2, -20 }, { 2, 34 } } do
		table.insert(list, { model = MODEL[(i * 5) % #MODEL + 1], color = PAINT[(i * 3 + 2) % #PAINT + 1], a = D.a + 44 - p[1] * 28, b = D.b - p[2], yaw = HALF_PI, phone = i % 3 == 1 })
	end
	-- One at the pumps.
	table.insert(list, { model = "svc:sedan55", color = "#a8c686", a = Places.GAS.a - 6, b = Places.GAS.b + 22, yaw = -HALF_PI, phone = true })
	parked = list
	return list
end

-- ---- People -------------------------------------------------------------------------------------

-- What a person's dressed as (client/PastLife's wardrobe), how tall, and the bits they carry.
export type Walker = { who: string, seed: number, way: number, slot: number, side: number, laps: number, size: number?, phone: boolean? }

-- The four blocks between the shopping streets and the ring road, each a stroll along its
-- sidewalks: up Main Street's shops, round by the houses, down the Avenue's shops and past the
-- square's corner. (sa, sb): which.
local BLOCKS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
local WALK_LINE = 6.5 -- how far from the kerb people walk along the shops: past the lamps and trees, clear of what stands before the shops
local RING_LINE = 5.1 -- ... and along the ring road

-- Where on each stroll (0 to 1) people stop to look in a window, and for how long (seconds).
local HOLDS = {
	{ { 0.1, 6 }, { 0.52, 5 }, { 0.8, 7 } },
	{ { 0.16, 7 }, { 0.6, 5 }, { 0.88, 6 } },
	{ { 0.13, 5 }, { 0.57, 7 }, { 0.84, 6 } },
	{ { 0.07, 7 }, { 0.48, 6 }, { 0.76, 5 } },
}

local function stroll(sa: number, sb: number, off: number): { Pt }
	local mb, aa = Town.MAIN + WALK_LINE + off, Town.AVE + WALK_LINE + off
	local ra, rb = Town.RA - Town.AVE - RING_LINE - off, Town.RB - Town.AVE - RING_LINE - off
	local C = Town.CORNER - Town.AVE - RING_LINE - off
	local pts: { Pt } = {}
	local function to(a: number, b: number)
		table.insert(pts, { sa * a, sb * b })
	end
	-- Round a corner whose sides it leaves along one and arrives along the other.
	local function round(ca: number, cb: number, r: number, an0: number, an1: number)
		for k = 0, 6 do
			local an = an0 + (an1 - an0) * k / 6
			to(ca + math.cos(an) * r, cb + math.sin(an) * r)
		end
	end
	local rim = Town.CIRCLE + 7.5 + off
	local s0, s1 = math.asin(mb / rim), math.acos(aa / rim)
	-- Out along Main Street from the square's corner, up the ring road, back along it, down the Avenue.
	round(ra - 5, mb + 5, 5, -HALF_PI, 0)
	round(ra - math.max(C, 4), rb - math.max(C, 4), math.max(C, 4), 0, HALF_PI)
	round(aa + 5, rb - 5, 5, HALF_PI, PI)
	round(0, 0, rim, s1, s0)
	return pts
end

local strolls: { [string]: Way } = {}
-- The way walker w goes: a block's stroll, two blocks one way round and two the other, stopping to
-- look in windows. Everyone on a block stops at the same windows, so nobody ever walks into anyone.
local function walkWay(w: Walker): Way
	local key = `{w.way}:{w.side}`
	if strolls[key] then
		return strolls[key]
	end
	local bl = BLOCKS[w.way]
	local pts = stroll(bl[1], bl[2], w.side)
	if w.way == 2 or w.way == 3 then
		local back = {}
		for i = #pts, 1, -1 do
			table.insert(back, pts[i])
		end
		pts = back
	end
	local way = measure(pts, 2, function(): number
		return 5
	end, 3, HOLDS[w.way])
	strolls[key] = way
	return way
end

Life.WALKERS = {} :: { Walker }
do
	local WHO = { "suit", "dress", "teen", "coat", "work", "bobby", "greaser", "matron", "sailor", "dress", "suit", "teen" }
	-- (Two by two: arm in arm, or a parent and child.)
	local TWO = { { "suit", "dress" }, { "matron", "boy" }, { "greaser", "bobby" }, { "coat", "girl" }, { "dress", "teen" }, { "sailor", "bobby" } }
	local n = 0
	for way = 1, 4 do
		for k = 0, 5 do
			n += 1
			local slot = (k / 6 + way * 0.041) % 1
			local phone = k % 2 == way % 2
			if k % 2 == 1 then
				local two = TWO[n // 2 % #TWO + 1]
				for i, who in two do
					local small = who == "boy" or who == "girl"
					table.insert(Life.WALKERS, { who = who, seed = n * 17 + i * 5, way = way, slot = slot, side = if i == 1 then 0.9 else -0.9, laps = 4, phone = phone, size = if small then 0.72 else nil })
				end
			else
				table.insert(Life.WALKERS, { who = WHO[n % #WHO + 1], seed = n * 17, way = way, slot = slot, side = 0, laps = 4, phone = phone })
			end
		end
	end
end

-- Where walker w is at server time t: a, b, yaw, how far they've walked this lap.
function Life.walkerAt(w: Walker, t: number): (number, number, number, number)
	return Life.along(walkWay(w), Past.through(t) * w.laps + w.slot)
end

-- Which way the shop windows are from the way walker w is going: 1 toward +x of theirs, -1 the other side.
function Life.windowSide(w: Walker): number
	return if w.way >= 3 then 1 else -1
end

-- The ones standing or sitting about: what they do, and the hours they do it (none: all evening).
-- y: over the sidewalk's top (0) or wherever their feet are; seat: how high they sit.
export type Stander = { who: string, seed: number, a: number, b: number, yaw: number, does: string, from: number?, to: number?, seat: number?, y: number?, size: number?, holds: string?, phone: boolean? }
Life.STANDERS = {
	-- The queue along the Bijou's front, till the late picture starts.
	{ who = "suit", seed = 3, a = -101, b = 28.6, yaw = -HALF_PI, does = "wait", to = 22, phone = true },
	{ who = "dress", seed = 8, a = -98, b = 28.9, yaw = -HALF_PI, does = "wait", to = 22 },
	{ who = "greaser", seed = 14, a = -94.6, b = 28.5, yaw = -HALF_PI, does = "wait", to = 22, phone = true },
	{ who = "bobby", seed = 19, a = -92, b = 28.8, yaw = -HALF_PI - 0.5, does = "talk", to = 22 },
	-- In the square's garden: on the benches, and looking over the stage before the show.
	{ who = "matron", seed = 23, a = 7, b = 24, yaw = -HALF_PI, does = "sit", seat = 1.75, phone = true },
	{ who = "coat", seed = 29, a = -7, b = -24, yaw = HALF_PI, does = "sit", seat = 1.75, holds = "paper", phone = true },
	{ who = "boy", seed = 31, a = 17.6, b = 6, yaw = -1.9, does = "point", size = 0.72 },
	{ who = "suit", seed = 37, a = 20.4, b = 4.4, yaw = -1.75, does = "stand", phone = true },
	{ who = "work", seed = 41, a = -18.4, b = 3, yaw = 1.75, does = "hands", to = 23 },
	{ who = "sailor", seed = 43, a = -4, b = 29.4, yaw = 0.75, does = "talk" },
	{ who = "bobby", seed = 47, a = -1.6, b = 31.6, yaw = 0.75 + PI, does = "talk" },
	-- The newsboy outside the Herald, once there's a story to shout about.
	{ who = "paperboy", seed = 53, a = 23.6, b = -134, yaw = -HALF_PI, does = "shout", from = 21.2, holds = "paper", size = 0.78, phone = true },
	-- The man at the filling station's pumps.
	{ who = "pump", seed = 59, a = Places.GAS.a - 1, b = Places.GAS.b + 28, yaw = PI, does = "hands", phone = true },
	-- The officer on the corner by the bank.
	{ who = "officer", seed = 61, a = 69, b = -27, yaw = 0.5, does = "hands", phone = true },
	-- Word gets round: a crowd before the Quill Motor Works from nine o'clock.
	{ who = "suit", seed = 67, a = 108, b = -27.4, yaw = PI + 0.3, does = "point", from = 21, to = 22.5, phone = true },
	{ who = "dress", seed = 71, a = 113, b = -27.2, yaw = PI, does = "stand", from = 21, to = 22.6 },
	{ who = "work", seed = 73, a = 124.6, b = -27.3, yaw = PI - 0.2, does = "hands", from = 21.05, to = 22.4 },
	{ who = "matron", seed = 79, a = 129.4, b = -27.5, yaw = PI - 0.4, does = "talk", from = 21.05, to = 22.6, phone = true },
} :: { Stander }
do
	-- Dottie in her workshop by the empty stand, and the three operators at their boards (the fourth
	-- chair is empty: shared/PastClues).
	local a, b, y = Places.clue("dottie")
	table.insert(Life.STANDERS, { who = "dottie", seed = 7, a = a, b = b, y = y - Past.WALK, yaw = 0.85, does = "talk", phone = true })
	-- Lou, VLRA's night man, at his microphone.
	local la, lb, ly = Places.clue("lou")
	table.insert(Life.STANDERS, { who = "suit", seed = 97, a = la, b = lb, y = ly - Past.WALK, yaw = Places.RADIO.yaw + PI, does = "sit", seat = 2.4, phone = true })
	for k, u in Clues.POSITIONS do
		if k ~= 3 then
			local oa, ob, oy = Places.point(Places.EXCHANGE, { u, 1.26, 23.8 })
			table.insert(Life.STANDERS, { who = "operator", seed = 83 + k * 5, a = oa, b = ob, y = oy - Past.WALK, yaw = Places.EXCHANGE.yaw, does = "plug", seat = 2.4, phone = true })
		end
	end
end

-- The whole town out along Main Street's kerbs to see the Tomorrow off, once the thief's been named
-- (client/PastRun calls them out for whoever's about to drive her home): kerb by kerb from where she
-- stands to the east end, two deep here and there, in between the lamps and whatever else is there.
Life.CROWD = {} :: { Stander }
do
	local WHO = { "suit", "bobby", "matron", "teen", "dress", "work", "girl", "coat", "greaser", "boy", "sailor", "dress" }
	local DOES = { "cheer", "wave", "clap", "wave", "cheer", "clap", "cheer" }
	-- (Where a lamp, a tree or a meter stands already: a step to one side of it.)
	local function step(...: number): { [number]: number }
		local out = {}
		for _, k in { ... } do
			out[math.abs(k)] = if k < 0 then -2.5 else 2.5
		end
		return out
	end
	local ASIDE = { [-1] = step(-3, -5, -8, -12, 14, 17, -20, -25), [1] = step(-3, -5, -8, -12, -15, 17, -20, 22, -23, -25) }
	ASIDE[-1][0], ASIDE[1][0] = -2.5, -2.5
	for _, side in { -1, 1 } do
		for k = 0, 27 do
			if k == 26 then
				continue -- (the traffic signal's)
			end
			local n = k * 2 + (side + 1) // 2
			local who = WHO[(n * 5 + k // 3) % #WHO + 1]
			local small = who == "boy" or who == "girl"
			local back = k % 3 == 1 and not small
			table.insert(Life.CROWD, {
				who = who,
				seed = 700 + n * 13,
				a = 96 + k * 6.8 + (n * 7 % 5 - 2) * 0.35 + (ASIDE[side][k] or 0),
				b = side * (Town.MAIN + if back then 3.6 else 1.9),
				yaw = if side < 0 then 0 else PI, -- (facing the road)
				does = DOES[n % #DOES + 1],
				size = if small then 0.72 else nil,
				phone = k % 3 == 0,
			})
		end
	end
end

-- Whether someone standing about is there at hour h, and how solid they look (0 to 1): they come
-- and go in the crowd over a couple of minutes of the evening.
function Life.present(s: Stander, h: number): number
	local FADE = 0.02
	local i = if s.from then math.clamp((h - s.from) / FADE, 0, 1) else 1
	local o = if s.to then math.clamp((s.to - h) / FADE, 0, 1) else 1
	return math.min(i, o)
end

return Life
