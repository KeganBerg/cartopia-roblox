--!strict
-- Who's about in Snowcrest Peaks, and what smokes and steams (client/SnowLife draws them): couples
-- strolling round Alpenglow's plaza, skaters gliding round its rink, people resting on the benches,
-- ice fishers on their stools on Lake Glassmere, spectators in its grandstand, guests round Hollowmere Lodge's fountain and fire
-- bowl, bathers in Steamvale's pools, a driver at the Snowcat Depot, the patrol at Rescue Hut 7.
--
-- Everyone who moves goes round a closed loop, so nobody ever spins on the spot to turn back.
--
-- Plain arithmetic, so the tests can use it (tests/snowfolk checks each one stands on something and
-- walks through nothing). Written in the resort's own frame (u, v), handed out in the world's.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Snow = shared("Snowcrest")
local Town = shared("SnowTown")
local SnowPlaces = shared("SnowPlaces")
local SnowLake = shared("SnowLake")
local SnowLeapSite = shared("SnowLeapSite")

local SnowFolk = {}

local PI = math.pi

-- kind: walk / skate (round `loop`, `speed` studs/s, `side` studs off its line), stand, sit (on
-- something whose top is y), soak (sat on a pool's floor, which is y), fish (sat at a hole).
-- dress: winter (coat, beanie, scarf), swim, patrol, crew.
export type One = {
	id: number,
	kind: string,
	dress: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	phase: number,
	speed: number,
	side: number,
	loop: Loop?,
	sip: boolean?, -- lifts a mug now and then
}
export type Loop = { pts: { { number } }, len: number } -- each point { x, z, how far round }

-- ---- Loops ---------------------------------------------------------------------------------------

local function close(uv: { { number } }): Loop
	local pts: { { number } } = {}
	local len = 0
	for i, p in uv do
		local x, z = Snow.toWorld(p[1], p[2])
		if i > 1 then
			local q = pts[i - 1]
			len += math.sqrt((x - q[1]) ^ 2 + (z - q[2]) ^ 2)
		end
		table.insert(pts, { x, z, len })
	end
	local a, b = pts[1], pts[#pts]
	len += math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
	table.insert(pts, { a[1], a[2], len })
	return { pts = pts, len = len }
end

-- A rectangle u0..u1 by v0..v1 with corners rounded to r (r = half its width: a racetrack).
local function round(u0: number, v0: number, u1: number, v1: number, r: number): Loop
	local uv = {}
	for c, q in { { u1 - r, v0 + r, -PI / 2 }, { u1 - r, v1 - r, 0 }, { u0 + r, v1 - r, PI / 2 }, { u0 + r, v0 + r, PI } } do
		for k = 0, 12 do
			-- (The last point of a corner is the next one's first where the side between has no length.)
			local t = q[3] + k / 12 * PI / 2
			local p = { q[1] + math.cos(t) * r, q[2] + math.sin(t) * r }
			local last = uv[#uv]
			local first = uv[1]
			local twin = (last and math.abs(last[1] - p[1]) + math.abs(last[2] - p[2]) < 0.01)
				or (c == 4 and first and math.abs(first[1] - p[1]) + math.abs(first[2] - p[2]) < 0.01)
			if not twin then
				table.insert(uv, p)
			end
		end
	end
	return close(uv)
end

-- Where a loop is d studs round, and the way it runs there, eased over a stride so a corner turns
-- smoothly: x, z, dx, dz.
local function raw(loop: Loop, d: number): (number, number)
	d %= loop.len
	local pts = loop.pts
	local lo, hi = 1, #pts
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if pts[mid][3] <= d then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = pts[lo], pts[hi]
	local f = (d - a[3]) / math.max(b[3] - a[3], 1e-6)
	return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
end
function SnowFolk.along(loop: Loop, d: number): (number, number, number, number)
	local x, z = raw(loop, d)
	local x0, z0 = raw(loop, d - 1.2)
	local x1, z1 = raw(loop, d + 1.2)
	local dx, dz = x1 - x0, z1 - z0
	local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
	return x, z, dx / m, dz / m
end

-- Where one is at time t: x, y, z, and the way they face (a yaw).
function SnowFolk.at(o: One, t: number): (number, number, number, number)
	local loop = o.loop
	if not loop then
		return o.x, o.y, o.z, o.yaw
	end
	local way = if o.speed < 0 then -1 else 1
	local x, z, dx, dz = SnowFolk.along(loop, o.phase + t * o.speed)
	return x - dz * o.side, o.y, z + dx * o.side, math.atan2(dx * way, dz * way)
end

-- ---- Who and where -------------------------------------------------------------------------------

local folk: { One }? = nil
function SnowFolk.people(): { One }
	if folk then
		return folk
	end
	local out: { One } = {}
	local function add(kind: string, dress: string, x: number, y: number, z: number, yaw: number): One
		local id = #out + 1
		local o: One = { id = id, kind = kind, dress = dress, x = x, y = y, z = z, yaw = yaw, phase = 0, speed = 0, side = 0 }
		table.insert(out, o)
		return o
	end
	local function goes(kind: string, loop: Loop, y: number, part: number, speed: number, side: number)
		local o = add(kind, "winter", 0, y, 0, 0)
		o.loop, o.phase, o.speed, o.side = loop, part * loop.len, speed, side
	end
	-- (u, v) facing (du, dv).
	local function put(kind: string, dress: string, u: number, y: number, v: number, du: number, dv: number): One
		local x, z = Snow.toWorld(u, v)
		return add(kind, dress, x, y, z, Snow.yawOf(du, dv))
	end

	-- ---- Alpenglow Village
	local VU, VV = Snow.VILLAGE.u, Snow.VILLAGE.v
	local PAVED = Town.FLOOR + 0.3
	local BENCH = PAVED + 1.45
	-- Round the rink: two couples arm in arm and two on their own, some each way.
	local around = round(VU - 78, VV - 39, VU + 53, VV + 38, 9)
	for _, w in { { 0.05, 4.2, -1.5 }, { 0.05, 4.2, 1.5 }, { 0.55, 4.2, -1.5 }, { 0.55, 4.2, 1.5 }, { 0.3, 5.2, 0.6 }, { 0.8, -4.8, 2.4 } } do
		goes("walk", around, PAVED, w[1], w[2], w[3])
	end
	-- Before the inn.
	local inn = round(VU + 58, VV - 38, VU + 96, VV - 33, 2.5)
	goes("walk", inn, PAVED, 0.1, 4.4, 0)
	goes("walk", inn, PAVED, 0.6, 4.4, 0)
	-- On the ice, all the same way round, the quick ones outside.
	local R = Town.RINK
	local ICE = Town.FLOOR + 0.42
	for _, w in { { 17.5, 0.0, 14 }, { 17.5, 0.42, 14 }, { 13.5, 0.2, 11 }, { 13.5, 0.7, 11 }, { 9.5, 0.1, 8 }, { 9.5, 0.6, 8 } } do
		local r = w[1]
		local half = (R.len - R.wid) / 2 + r
		goes("skate", round(VU + R.a - half, VV + R.b - r, VU + R.a + half, VV + R.b + r, r), ICE, w[2], w[3], 0)
	end
	-- On the benches.
	for i, b in { { -78, 46, -1, -1.5 }, { -78, 46, -1, 1.5 }, { 40, 46, -1, 0.9 }, { 78, -46, 1, -0.8 } } do
		put("sit", "winter", VU + b[1] + b[4], BENCH, VV + b[2] + b[3] * 0.1, 0, b[3]).sip = i % 2 == 1
	end
	-- At the cocoa cart, and two friends by the big tree.
	put("stand", "winter", VU + 40.5, PAVED, VV - 17.4, 0.2, -1).sip = true
	put("stand", "winter", VU + 56, PAVED, VV + 6, 1, 0.25).sip = true
	put("stand", "winter", VU + 60, PAVED, VV + 7, -1, -0.25)

	-- ---- Hollowmere Lodge
	local L = SnowPlaces.FRAMES.lodge
	local COURT = L.y - 0.05
	local fu, fv = Snow.PADS.lodge.u, Snow.PADS.lodge.v + 15 + SnowPlaces.FOUNTAIN.z
	local r = SnowPlaces.FOUNTAIN.r + 5
	local fountain = round(fu - r, fv - r, fu + r, fv + r, r)
	goes("walk", fountain, COURT, 0, 3.8, -1.5)
	goes("walk", fountain, COURT, 0, 3.8, 1.5)
	goes("walk", fountain, COURT, 0.55, -4.4, 0)
	-- Deep in the chairs round the fire bowl.
	for k, t in { 1, 2, 4, 5 } do
		local a = (t + 0.5) / 6 * PI * 2
		local dx, dz = math.sin(a), math.cos(a)
		local x, z = SnowPlaces.toWorld(L, SnowPlaces.TERRACE.x + dx * 8.1, SnowPlaces.TERRACE.z + dz * 8.1)
		add("sit", "winter", x, L.y + 1.6, z, L.yaw + a + PI).sip = k % 2 == 0
	end

	-- ---- Steamvale
	local S = SnowPlaces.FRAMES.steamvale
	local swim = { { 0.6, -0.5, 1.9 }, { 0.3, 2.2 }, { 0.8, -0.9, 1.6 }, { 0.4, -1.6 } }
	for i, q in SnowPlaces.POOLS do
		for _, a in swim[i] do
			local x, z = SnowPlaces.toWorld(S, q.x + math.sin(a) * (q.r - 3), q.z + math.cos(a) * (q.r - 3))
			-- (On the ledge under the water, facing its middle, shoulders out.)
			add("soak", "swim", x, S.y - 0.6 + q.y - 2.1, z, S.yaw + a + PI)
		end
	end
	local court = round(Snow.PADS.steamvale.u - 38, Snow.PADS.steamvale.v - 18, Snow.PADS.steamvale.u + 22, Snow.PADS.steamvale.v - 12, 3)
	goes("walk", court, S.y - 0.05, 0.2, 4.2, 0)
	goes("walk", court, S.y - 0.05, 0.75, 4.2, 0)

	-- ---- Lake Glassmere: at each hut's hole, and two on the warm-up hut's benches.
	for i = 1, #SnowPlaces.FISHING do
		local f = SnowPlaces.fishingFrame(i)
		local x, z = SnowPlaces.toWorld(f, 6, -10.1)
		add("fish", "winter", x, f.y + 2.2, z, f.yaw - PI / 2)
	end
	local W = SnowPlaces.FRAMES.glassmere
	for _, e in { -1, 1 } do
		local x, z = SnowPlaces.toWorld(W, e * 12.5 + 0.9, -4.5)
		add("sit", "winter", x, W.y + 1.55, z, W.yaw + PI).sip = e == 1
	end

	-- ---- Watching the ice races from the grandstand (shared/SnowLake).
	for i, q in { { 0, -9, 0 }, { 0, -6.6, 0 }, { 1, 5, 0 }, { 1, 30, 0 }, { 2, -33, 0 }, { 2, -30.6, 0 }, { 3, 10, 0 }, { 4, -4, 0 }, { 0, 27, 0 }, { 1, -26, 0 } } do
		local y, z = SnowLake.row(q[1])
		local x0, z0 = SnowPlaces.toWorld(SnowLake.STAND, q[2], z)
		add("sit", "winter", x0, SnowLake.STAND.y + y + 1.63, z0, SnowLake.STAND.yaw + PI).sip = i % 3 == 1
	end

	-- ---- Eagle Leap (shared/SnowLeapSite): its three judges at their desk, and a crowd on the benches.
	do
		local J = SnowLeapSite.at(SnowLeapSite.JUDGES.s, SnowLeapSite.JUDGES.o)
		for i = 1, 3 do
			local x, z = SnowPlaces.toWorld(J, SnowLeapSite.STOOL.x, (i - 2) * SnowLeapSite.STOOL.apart)
			add("sit", "winter", x, J.y + SnowLeapSite.STOOL.y, z, J.yaw - PI / 2).sip = i == 2
		end
		for i, q in { { 1, 0, -3 }, { 1, 2, 1.5 }, { 2, 1, -1 }, { 2, 1, 1.4 }, { 2, 3, 3.4 }, { 3, 0, 2.6 }, { 3, 2, -3.2 } } do
			local f, floor = SnowLeapSite.bench(q[1])
			local x, z = SnowPlaces.toWorld(f, q[3], 1.6 + q[2] * SnowLeapSite.BENCH.depth + 0.45)
			add("sit", "winter", x, f.y + floor + q[2] * SnowLeapSite.BENCH.rise + 1.63, z, f.yaw + PI).sip = i % 3 == 1
		end
	end

	-- ---- The Snowcat Depot's driver, and the patrol at Rescue Hut 7.
	do
		local D = SnowPlaces.FRAMES.depot
		local x, z = SnowPlaces.toWorld(D, 14, -16)
		add("stand", "crew", x, D.y - 0.05, z, D.yaw - PI / 2 - 0.3).sip = true
		local H = SnowPlaces.FRAMES.hut
		for _, p in { { -7, -7.5, PI + 0.5 }, { -9.6, -10.5, 0.7 } } do
			local px, pz = SnowPlaces.toWorld(H, p[1], p[2])
			add("stand", "patrol", px, H.y - 0.6, pz, H.yaw + p[3])
		end
	end
	folk = out
	return out
end

-- ---- Smoke ---------------------------------------------------------------------------------------

-- The chimneys with a fire under them: { u, v, y of the top, how big }. (tests/snowfolk checks each
-- against the pot it's on. The lodge's east wing is shut: no smoke there.)
local CHIMNEYS = {
	{ -117.6, 10141.6, 115.6, 1 },
	{ -71.6, 10141.6, 115.6, 1 },
	{ 18.4, 10141.6, 115.6, 1 },
	{ -206.6, 10059.3, 114.9, 1 },
	{ -206.6, 10020.5, 114.9, 1 },
	{ 86.6, 10056, 129.8, 1 },
	{ -474.7, 10916.6, 208.8, 1.3 },
	{ -545.4, 10911.2, 199.5, 1.3 },
	{ -1225.5, 9844.6, 138.9, 1 },
	{ 891.5, 10029.6, 101.3, 1 },
	{ 1497.8, 10821.6, 251.6, 1 },
	{ 1008.4, 9908.3, 78.9, 0.6 },
	{ 1048.7, 9899.7, 78.9, 0.6 },
	{ 1087.7, 9910.8, 78.9, 0.6 },
	{ 1043.6, 9867.1, 78.9, 0.6 },
}
-- { x, y, z, how big } in the world.
function SnowFolk.chimneys(): { { number } }
	local out = {}
	for _, c in CHIMNEYS do
		local x, z = Snow.toWorld(c[1], c[2])
		table.insert(out, { x, c[3], z, c[4] })
	end
	return out
end

return SnowFolk
