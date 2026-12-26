--!strict
-- What lives in the Sundown Badlands (client/DesertLife draws them): vultures wheeling high over
-- Gulch City, the stuck train and Bone Ridge, red-tailed hawks over Eagle Mesa and Hoodoo Valley,
-- roadrunners dashing along the roads' edges, jackrabbits hopping about the open floor, collared
-- lizards doing push-ups on their sunning rocks, and tumbleweeds rolling across the flats before
-- the wind.
--
-- Plain arithmetic, so the tests can check everyone's where they should be: the ones on the ground
-- on open, gently rolling floor clear of the roads (the roadrunners just off them), the places'
-- pads, Cactus Junction's buildings, the mesas, canyons and cliffs; the birds well up in the air.
-- Each one's place at a time t is DesertFolk.pose(a, t); their pieces (in shared/FarmProps' shape,
-- facing +z, standing on y = 0) are here too.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Desert = shared("Desert")
local Landscape = shared("Landscape")
local Kit = shared("IslandKit")
local Town = shared("DesertTown")
local Places = shared("DesertPlaces")

type Piece = { [string]: any }

local DesertFolk = {}

local hash = Kit.hash
local TAU = 2 * math.pi
local box = Kit.box
local rod = Kit.rod

-- kind: soar (vulture, hawk: round a circle `r` about (x, z) at height y, `speed` radians a
-- second, gliding with a flap now and then), dash (roadrunner: along `path` beside a road, a dash
-- and a stop, there and back), hop (jackrabbit: along `path` in hops, sitting up between runs),
-- bask (lizard: on its rock at (x, y, z), push-ups and a turn now and then), roll (tumbleweed:
-- along `path` with the wind, one way, fading in at its start and out at its end).
export type Animal = {
	kind: string,
	look: string,
	id: number,
	x: number,
	y: number,
	z: number,
	r: number,
	speed: number,
	phase: number,
	face: number,
	path: { { number } }?,
	len: number?,
	size: number?,
	street: boolean?, -- (rolling down Gulch City's dirt street)
}

-- The wind the tumbleweeds roll before: out of the west (+u), toward the salt flats.
DesertFolk.WIND = { -0.93, 0.36 } -- (u, v), a unit vector
DesertFolk.ROLL_FADE = 24 -- a tumbleweed fades in and out over this far at its path's ends

local function at(u: number, v: number): (number, number)
	return Desert.toWorld(u, v)
end

local function ground(x: number, z: number): number
	return Desert.sample(x, z).h
end

-- Whether (u, v) is open floor: off the roads by m, clear of the places' pads, Cactus Junction's
-- buildings, Hoodoo Valley, the mesas, canyon, gorge and dunes, well in from the cliffs, and
-- gently rolling (so what stands there sits on the ground as Roblox draws it).
function DesertFolk.open(u: number, v: number, m: number): boolean
	local x, z = at(u, v)
	if not Desert.inside(x, z) then
		return false
	end
	if Desert.inward(x, z) < Desert.CLIFF_RUN + Desert.APRON + 40 + m then
		return false
	end
	if Landscape.road(x, z) < Landscape.SHOULDER + m then
		return false
	end
	-- (Nor on the rally's track.)
	if Desert.track(u, v) < Desert.TRACK_HALF + 4 + m then
		return false
	end
	if Desert.junction(x, z) < m + 30 or not Town.clear(u, v, m) then
		return false
	end
	for _, pad in Desert.PADS do
		local du, dv = u - pad.u, v - pad.v
		if math.sqrt(du * du + dv * dv) < pad.r + pad.ease + m then
			return false
		end
	end
	local H = Places.HOODOO
	if ((u - H.u) / (H.ru + 30)) ^ 2 + ((v - H.v) / (H.rv + 30)) ^ 2 < 1 then
		return false
	end
	if Desert.mesa(x, z, u, v) > 0.2 or Desert.dune(x, z, u, v) > 0.5 then
		return false
	end
	local cd, cdepth = Desert.canyon(u, v)
	if cdepth > 0 and cd < Desert.CANYON_FLOOR + Desert.CANYON_WALL + 30 then
		return false
	end
	local gd, gdepth = Desert.gorge(u, v)
	if gdepth > 0 and gd < Desert.GORGE_FLOOR + Desert.GORGE_WALL + 30 then
		return false
	end
	local h = ground(x, z)
	for _, o in { { 6, 0 }, { -6, 0 }, { 0, 6 }, { 0, -6 } } do
		if math.abs(ground(x + o[1], z + o[2]) - h) > 1.2 then
			return false
		end
	end
	return true
end

local function lineOf(pts: { { number } }): ({ { number } }, number)
	local len = 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		len += math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
	end
	return pts, len
end

-- Where along a path a distance d is (0 .. len), and which way it's going.
local function along(pts: { { number } }, d: number): (number, number, number, number, number)
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
		if d <= seg or i == #pts then
			local f = if seg > 0 then math.clamp(d / seg, 0, 1) else 0
			return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, b[1] - a[1], b[3] - a[3]
		end
		d -= seg
	end
	local p = pts[#pts]
	return p[1], p[2], p[3], 0, 1
end

-- There and back: d runs 0 .. 2 len.
local function toAndFro(pts: { { number } }, len: number, d: number): (number, number, number, number, number)
	d %= 2 * len
	if d > len then
		local x, y, z, dx, dz = along(pts, 2 * len - d)
		return x, y, z, -dx, -dz
	end
	return along(pts, d)
end

local function unit(dx: number, dz: number): (number, number)
	local m = math.sqrt(dx * dx + dz * dz)
	if m < 1e-6 then
		return 0, 1
	end
	return dx / m, dz / m
end

-- A path on the ground through (u, v) points, a point every `step` studs or so.
local function groundPath(uv: { { number } }, step: number): { { number } }
	local pts: { { number } } = {}
	for i = 1, #uv - 1 do
		local a, b = uv[i], uv[i + 1]
		local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local n = math.max(1, math.ceil(seg / step))
		for k = 0, (if i == #uv - 1 then n else n - 1) do
			local f = k / n
			local x, z = at(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f)
			table.insert(pts, { x, ground(x, z), z })
		end
	end
	return pts
end

local animals: { Animal }? = nil

function DesertFolk.animals(): { Animal }
	if animals then
		return animals
	end
	local out: { Animal } = {}
	local id = 0
	local function add(a: any)
		id += 1
		a.id = id
		a.phase = a.phase or hash(id, 9, 911) * 100
		a.r = a.r or 0
		a.speed = a.speed or 0
		a.face = a.face or 0
		table.insert(out, a)
	end

	-- Vultures over Gulch City, over the stuck train on the Coyote trestle, and over Bone Ridge's
	-- dig: three or four to a circle, at different heights and speeds (they never quite line up).
	local P = Desert.PADS
	local circles = {
		{ u = P.gulch.u, v = P.gulch.v, n = 4, y = 74, r = 56 },
		{ u = 330, v = 10980, n = 3, y = 88, r = 48 },
		{ u = P.dig.u - 40, v = P.dig.v + 30, n = 3, y = 62, r = 42 },
	}
	for ci, c in circles do
		for j = 1, c.n do
			local x, z = at(c.u + 18 * (hash(ci, j, 912) - 0.5), c.v + 18 * (hash(ci, j, 913) - 0.5))
			local s = 0.12 + 0.05 * hash(ci, j, 914)
			add({
				kind = "soar",
				look = "vulture",
				x = x,
				y = Desert.PAD_Y + c.y + 9 * j,
				z = z,
				r = c.r + 10 * hash(ci, j, 915),
				speed = if ci == 2 then -s else s,
				phase = j * 17 + ci * 5,
			})
		end
	end
	-- Hawks: a pair over Eagle Mesa's top, one over Hoodoo Valley.
	for _, m in Desert.MESAS do
		if m.name == "eagle" then
			for j = 1, 2 do
				local x, z = at(m.u + 30 * j, m.v - 20 * j)
				add({ kind = "soar", look = "hawk", x = x, y = Desert.FLOOR_Y + m.h + 34 + 14 * j, z = z, r = 70 + 25 * j, speed = 0.17 + 0.03 * j, phase = j * 23 })
			end
		end
	end
	do
		local H = Places.HOODOO
		local x, z = at(H.u - 40, H.v + 20)
		add({ kind = "soar", look = "hawk", x = x, y = Desert.FLOOR_Y + 70, z = z, r = 90, speed = -0.15 })
	end

	-- Roadrunners just off the roads' edges: a run of the road's shoulder a little under 80 studs
	-- long, a few studs out, on whichever side is open.
	local made = 0
	for _, name in { "gulch", "salt", "hoodoo", "mesa", "salt", "gulch" } do
		local road = Landscape.DESERT_ROADS[name]
		local tries = 0
		while tries < 30 do
			tries += 1
			made += 1
			local i0 = 4 + math.floor(hash(made, 1, 916) * (#road - 14))
			local i1 = math.min(#road, i0 + 7)
			local side = if hash(made, 2, 916) < 0.5 then -1 else 1
			local uv: { { number } } = {}
			local ok = true
			for i = i0, i1 do
				local a, b = road[math.max(1, i - 1)], road[math.min(#road, i + 1)]
				local tx, tz = unit(b[1] - a[1], b[2] - a[2])
				local off = Landscape.SHOULDER + 11
				local x, z = road[i][1] - tz * off * side, road[i][2] + tx * off * side
				local u, v = Desert.frame(x, z)
				if not DesertFolk.open(u, v, 0) then
					ok = false
					break
				end
				table.insert(uv, { u, v })
			end
			if ok and #uv >= 6 then
				local path, len = lineOf(groundPath(uv, 6))
				add({ kind = "dash", look = "roadrunner", path = path, len = len, x = path[1][1], y = path[1][2], z = path[1][3], speed = 15 })
				break
			end
		end
	end

	-- Jackrabbits about the open floor: a ragged loop of a few spots 10-16 studs apart.
	local spots = {
		{ -200, 9760 },
		{ 300, 9760 },
		{ -380, 10300 },
		{ 380, 10200 },
		{ -820, 10850 },
		{ 520, 10820 },
		{ -60, 10600 },
		{ 1000, 10450 },
		{ -1000, 9950 },
		{ 700, 11300 },
	}
	for k, s in spots do
		local tries = 0
		while tries < 40 do
			tries += 1
			local u0 = s[1] + 120 * (hash(k, tries, 917) - 0.5)
			local v0 = s[2] + 120 * (hash(k, tries, 918) - 0.5)
			local uv: { { number } } = { { u0, v0 } }
			local a = hash(k, tries, 919) * TAU
			local ok = DesertFolk.open(u0, v0, 6)
			for j = 1, 4 do
				if not ok then
					break
				end
				a += 1.1 + 0.6 * hash(k, j, 920)
				local d = 10 + 6 * hash(k, j, 921)
				local p = uv[#uv]
				local u, v = p[1] + math.cos(a) * d, p[2] + math.sin(a) * d
				ok = DesertFolk.open(u, v, 6)
				table.insert(uv, { u, v })
			end
			if ok then
				local path, len = lineOf(groundPath(uv, 3))
				add({ kind = "hop", look = "jackrabbit", path = path, len = len, x = path[1][1], y = path[1][2], z = path[1][3], speed = 7 })
				break
			end
		end
	end

	-- Collared lizards on their sunning rocks: at the mesas' feet, out by the hoodoos, along the
	-- salt flats' edge, near the dig.
	local rocks = {
		{ 760 - 125, 9800 },
		{ 920 - 145, 10080 },
		{ 1300 - 255, 9890 },
		{ 1140 - 110, 10340 },
		{ 140 - 340, 11400 },
		{ 140 + 330, 11420 },
		{ -960 + 520, 10490 },
		{ -1228 + 90, 11232 - 40 },
		{ 1500 - 120, 10250 },
	}
	for k, s in rocks do
		local tries = 0
		while tries < 80 do
			tries += 1
			local u = s[1] + 140 * (hash(k, tries, 922) - 0.5)
			local v = s[2] + 140 * (hash(k, tries, 923) - 0.5)
			if DesertFolk.open(u, v, 4) then
				local x, z = at(u, v)
				add({ kind = "bask", look = "lizard", x = x, y = ground(x, z), z = z, face = hash(k, 1, 924) * TAU })
				break
			end
		end
	end

	-- Tumbleweeds rolling before the wind: down Gulch City's street (the old dirt road, straight
	-- through between the buildings) and across the open flats, each a long run with the wind.
	do
		local G = P.gulch
		local road = Landscape.DESERT_ROADS.gulch
		local uv: { { number } } = {}
		for _, p in road do
			local u, v = Desert.frame(p[1], p[2])
			local du, dv = u - G.u, v - G.v
			if math.sqrt(du * du + dv * dv) < G.r + 8 then
				-- (Rolling west to east, against the road's own way: it runs out of town toward the fork.)
				table.insert(uv, 1, { u, v })
			end
		end
		if #uv >= 2 then
			local path, len = lineOf(groundPath(uv, 4))
			add({ kind = "roll", look = "tumbleweed", path = path, len = len, x = path[1][1], y = path[1][2], z = path[1][3], speed = 6.5, size = 1.6, street = true })
		end
	end
	local W = DesertFolk.WIND
	local starts = {
		{ 500, 9700 },
		{ 200, 10150 },
		{ -300, 10750 },
		{ -500, 10450 },
		{ -700, 10200 },
		{ 900, 10500 },
		{ 400, 11250 },
		{ -1100, 10900 },
		{ 1200, 10700 },
	}
	for k, s in starts do
		local tries = 0
		while tries < 30 do
			tries += 1
			local u0 = s[1] + 100 * (hash(k, tries, 925) - 0.5)
			local v0 = s[2] + 100 * (hash(k, tries, 926) - 0.5)
			-- (The wind veers a little from one to the next, and each one wanders as it goes.)
			local a = math.atan2(W[2], W[1]) + 0.5 * (hash(k, tries, 927) - 0.5)
			local uv: { { number } } = { { u0, v0 } }
			local ok = DesertFolk.open(u0, v0, 4)
			local n = 8 + math.floor(hash(k, tries, 928) * 6)
			for j = 1, n do
				if not ok then
					break
				end
				local b = a + 0.35 * math.sin(j * 1.3 + k)
				local p = uv[#uv]
				local u, v = p[1] + math.cos(b) * 30, p[2] + math.sin(b) * 30
				if not DesertFolk.open(u, v, 4) then
					-- (It runs as far as the open ground goes: at least 150 studs.)
					break
				end
				table.insert(uv, { u, v })
			end
			if ok and #uv >= 6 then
				local path, len = lineOf(groundPath(uv, 5))
				add({ kind = "roll", look = "tumbleweed", path = path, len = len, x = path[1][1], y = path[1][2], z = path[1][3], speed = 5 + 3 * hash(k, 3, 929), size = 1.3 + 0.6 * hash(k, 4, 929) })
				break
			end
		end
	end
	animals = out
	return out
end

-- Where an animal is at time t: x, y, z (its pieces' origin), facing fx, fz, its nose-up pitch,
-- a 0..1 beat for its wings, legs or push-ups, how far it's banked (roll, + to its right), and
-- how much of it shows (0..1: a tumbleweed fades in and out at its run's ends).
function DesertFolk.pose(a: Animal, t: number): (number, number, number, number, number, number, number, number, number)
	local k = a.phase + t
	if a.kind == "soar" then
		local th = k * a.speed
		local s = if a.speed < 0 then -1 else 1
		local x, z = a.x + math.cos(th) * a.r, a.z + math.sin(th) * a.r
		local bob = math.sin(k * 0.3) * 2.5
		-- Gliding on its wings, banked into the turn; a few slow flaps every 14 s or so.
		local c = k % 14
		local beat = if c < 2.4 then (c * 1.25) % 1 else 0.5
		return x, a.y + bob, z, -math.sin(th) * s, math.cos(th) * s, 0, beat, 0.32 * s, 1
	elseif a.kind == "dash" then
		-- A 2 s dash, then 3 s stood still (bobbing its head and tail), there and back along the road.
		local CYC, RUN = 5, 2
		local leg = math.floor(k / CYC)
		local c = k % CYC
		local d = (leg * RUN + math.min(c, RUN)) * a.speed
		local x, y, z, dx, dz = toAndFro(a.path :: any, a.len :: number, d)
		local fx, fz = unit(dx, dz)
		local beat = if c < RUN then (c * 5) % 1 else 0.5 + 0.5 * math.max(0, math.sin(c * 6))
		return x, y, z, fx, fz, if c < RUN then -0.25 else 0, beat, 0, 1
	elseif a.kind == "hop" then
		-- Six hops of half a second, then 4 s sat up; there and back round its loop.
		local HOPS, HOP, SIT = 6, 0.5, 4
		local CYC = HOPS * HOP + SIT
		local leg = math.floor(k / CYC)
		local c = k % CYC
		local run = math.min(c, HOPS * HOP)
		local step = a.speed * HOP
		local d = leg * HOPS * step + run * a.speed
		local x, y, z, dx, dz = toAndFro(a.path :: any, a.len :: number, d)
		local fx, fz = unit(dx, dz)
		if c < HOPS * HOP then
			local f = (c / HOP) % 1
			return x, y + 1.3 * 4 * f * (1 - f), z, fx, fz, 0.35 * (1 - 2 * f), f, 0, 1
		end
		-- (Sat up: its front lifted a little, its ears turning.)
		return x, y, z, fx, fz, 0.12, 0, 0, 1
	elseif a.kind == "bask" then
		-- Push-ups on its rock every few seconds, and a quick turn to a new way every 9 s.
		local c = k % 9
		local turn = math.floor(k / 9)
		local face = a.face + turn * 1.9
		if c < 0.3 then
			face -= 1.9 * (1 - c / 0.3)
		end
		local beat = if c > 3 and c < 4.6 then math.abs(math.sin((c - 3) * math.pi * 2.5)) else 0
		return a.x, a.y, a.z, math.sin(face), math.cos(face), 0, beat, 0, 1
	elseif a.kind == "roll" then
		local len = a.len :: number
		-- (A gap at the end of each run, then on from its start again.)
		local total = len + 40
		local d = (k * a.speed) % total
		if d > len then
			return a.x, a.y - 50, a.z, 0, 1, 0, 0, 0, 0
		end
		local x, y, z, dx, dz = along(a.path :: any, d)
		local fx, fz = unit(dx, dz)
		local r = a.size or 1.5
		-- Bouncing as it goes, rolling over and over.
		local hop = math.abs(math.sin(d / (r * 3.1))) * 0.9 * r * 0.5
		local F = DesertFolk.ROLL_FADE
		local show = math.clamp(math.min(d, len - d) / F, 0, 1)
		return x, y + r + hop, z, fx, fz, -d / r, 0, 0, show
	end
	return a.x, a.y, a.z, 0, 1, 0, 0, 0, 1
end

-- ---- Their pieces ------------------------------------------------------------------------------
-- Facing +z, the body's middle at the origin for a bird (y = 0) and a tumbleweed, standing on
-- y = 0 for the rest. Wing* pieces flap about the shoulder (their `side`); Leg* pieces swing
-- about their top; Head* pieces bob; Rock* pieces stay put on the ground while the lizard turns.

local function soarer(out: { Piece }, k: number, body: string, under: string, head: string, beak: string, tail: string, bare: boolean)
	box(out, "BirdBody", "Ball", 0, 0, 0, 1.1 * k, 0.9 * k, 2.2 * k, body, "SmoothPlastic")
	box(out, "BirdChest", "Ball", 0, -0.15 * k, 0.45 * k, 0.9 * k, 0.75 * k, 1.1 * k, under, "SmoothPlastic")
	-- Its neck (a vulture's a ruff of feathers round a bare neck) and head.
	if bare then
		box(out, "BirdRuff", "Ball", 0, 0.12 * k, 0.95 * k, 0.95 * k, 0.7 * k, 0.6 * k, "#3a2e28", "SmoothPlastic")
		box(out, "BirdNeck", "Ball", 0, 0.22 * k, 1.25 * k, 0.32 * k, 0.32 * k, 0.5 * k, head, "SmoothPlastic")
	else
		box(out, "BirdNeck", "Ball", 0, 0.2 * k, 1.05 * k, 0.6 * k, 0.6 * k, 0.65 * k, body, "SmoothPlastic")
	end
	box(out, "BirdHead", "Ball", 0, 0.3 * k, 1.5 * k, 0.48 * k, 0.48 * k, 0.6 * k, head, "SmoothPlastic")
	box(out, "BirdBeak", "Wedge", 0, 0.24 * k, 1.86 * k, 0.16 * k, 0.24 * k, 0.32 * k, beak, "SmoothPlastic", { rx = math.pi })
	box(out, "BirdHook", "Ball", 0, 0.16 * k, 2.0 * k, 0.12 * k, 0.14 * k, 0.12 * k, Kit.shade(beak, 0.6), "SmoothPlastic")
	for _, e in { -1, 1 } do
		box(out, "BirdEye", "Ball", e * 0.2 * k, 0.38 * k, 1.62 * k, 0.1 * k, 0.1 * k, 0.1 * k, "#111111", "SmoothPlastic")
		-- Feet tucked under in flight.
		box(out, "BirdFoot", "Block", e * 0.2 * k, -0.42 * k, -0.6 * k, 0.14 * k, 0.12 * k, 0.5 * k, "#c9b48a", "SmoothPlastic")
	end
	-- A broad tail, fanned.
	box(out, "BirdTail", "Block", 0, 0, -1.4 * k, 0.9 * k, 0.1 * k, 0.9 * k, tail, "SmoothPlastic")
	box(out, "BirdTailTip", "Block", 0, 0, -1.9 * k, 1.1 * k, 0.08 * k, 0.3 * k, Kit.shade(tail, 0.8), "SmoothPlastic")
	for _, e in { -1, 1 } do
		-- Each wing: a broad inner part, the hand, and its long fingered tips spread apart.
		box(out, "WingIn", "Block", e * 1.15 * k, 0.05 * k, 0.1 * k, 1.5 * k, 0.12 * k, 1.25 * k, body, "SmoothPlastic", { side = e })
		box(out, "WingLining", "Block", e * 1.15 * k, -0.03 * k, -0.18 * k, 1.5 * k, 0.06 * k, 0.6 * k, under, "SmoothPlastic", { side = e })
		box(out, "WingHand", "Block", e * 2.45 * k, 0.05 * k, 0.05 * k, 1.2 * k, 0.1 * k, 1.0 * k, Kit.shade(body, 0.85), "SmoothPlastic", { side = e })
		for f = 0, 3 do
			local z = 0.4 * k - f * 0.26 * k
			box(out, "WingFinger", "Block", e * (3.3 + 0.08 * f) * k, 0.05 * k, z, 0.7 * k, 0.06 * k, 0.18 * k, Kit.shade(body, 0.65), "SmoothPlastic", { side = e, ry = e * (0.08 * f - 0.1) })
		end
	end
end

local function rabbitLeg(out: { Piece }, e: number, fur: string)
	-- Long hind legs folded under its haunch, a big hind foot; slim forelegs.
	box(out, "LegHind", "Ball", e * 0.34, 0.42, -0.42, 0.34, 0.6, 0.7, fur, "SmoothPlastic", { side = e })
	box(out, "LegHindFoot", "Block", e * 0.34, 0.06, -0.2, 0.22, 0.12, 0.85, Kit.shade(fur, 0.9), "SmoothPlastic", { side = e })
	box(out, "LegFore", "Block", e * 0.2, 0.25, 0.5, 0.14, 0.5, 0.14, fur, "SmoothPlastic", { side = -e })
end

function DesertFolk.pieces(look: string, size: number?): { Piece }
	local out: { Piece } = {}
	if look == "vulture" then
		-- A turkey vulture: dark brown-black, silver-grey flight feathers under, bare red head,
		-- pale hooked bill.
		soarer(out, 1.5, "#2e2620", "#8f8a84", "#c2453a", "#ece2c8", "#2a231e", true)
	elseif look == "hawk" then
		-- A red-tailed hawk: brown back, pale streaked chest, its rust-red tail.
		soarer(out, 1.2, "#6b4a30", "#e8dcc4", "#6b4a30", "#3b3b3b", "#b5532e", false)
		box(out, "BirdBellyBand", "Ball", 0, -0.32 * 1.2, -0.1, 0.95 * 1.2, 0.3, 0.8, "#8a6040", "SmoothPlastic")
	elseif look == "roadrunner" then
		local back, streak, pale = "#6e5a44", "#3e3226", "#e6dccb"
		box(out, "RunnerBody", "Ball", 0, 1.35, 0, 0.6, 0.62, 1.25, back, "SmoothPlastic", { rx = -0.25 })
		box(out, "RunnerBelly", "Ball", 0, 1.22, 0.12, 0.48, 0.45, 0.9, pale, "SmoothPlastic", { rx = -0.25 })
		for j = 0, 2 do
			box(out, "RunnerStreak", "Block", 0, 1.62 - j * 0.05, 0.25 - j * 0.3, 0.62, 0.06, 0.12, streak, "SmoothPlastic", { rx = -0.25 })
		end
		box(out, "HeadNeck", "Ball", 0, 1.75, 0.55, 0.32, 0.5, 0.34, back, "SmoothPlastic", { rx = 0.4 })
		box(out, "HeadTop", "Ball", 0, 2.02, 0.72, 0.36, 0.36, 0.46, back, "SmoothPlastic")
		box(out, "HeadCrest", "Wedge", 0, 2.24, 0.62, 0.08, 0.2, 0.32, streak, "SmoothPlastic")
		box(out, "HeadBeak", "Block", 0, 1.98, 1.12, 0.1, 0.1, 0.48, "#2b2b2b", "SmoothPlastic")
		for _, e in { -1, 1 } do
			box(out, "HeadEye", "Ball", e * 0.15, 2.06, 0.82, 0.08, 0.08, 0.08, "#111111", "SmoothPlastic")
			-- The bare blue-and-orange patch behind its eye.
			box(out, "HeadPatch", "Block", e * 0.18, 2.03, 0.7, 0.02, 0.08, 0.2, "#4a7fb5", "SmoothPlastic")
			box(out, "HeadPatchRed", "Block", e * 0.18, 2.03, 0.58, 0.02, 0.08, 0.06, "#d9652b", "SmoothPlastic")
			-- Long bare legs, two toes forward and two back.
			box(out, "LegRunner", "Block", e * 0.15, 0.55, 0, 0.08, 1.1, 0.08, "#8e8a70", "SmoothPlastic", { side = e })
			box(out, "LegToes", "Block", e * 0.15, 0.03, 0.02, 0.1, 0.05, 0.42, "#8e8a70", "SmoothPlastic", { side = e })
			box(out, "RunnerWing", "Ball", e * 0.3, 1.42, -0.05, 0.12, 0.42, 0.95, streak, "SmoothPlastic", { rx = -0.25 })
		end
		-- Its long tail, cocked up.
		box(out, "RunnerTail", "Block", 0, 1.72, -0.95, 0.24, 0.08, 1.15, streak, "SmoothPlastic", { rx = 0.55 })
		box(out, "RunnerTailTip", "Block", 0, 2.02, -1.4, 0.26, 0.06, 0.22, pale, "SmoothPlastic", { rx = 0.55 })
	elseif look == "jackrabbit" then
		local fur, pale = "#a8875e", "#eadfca"
		box(out, "RabbitBody", "Ball", 0, 0.62, -0.05, 0.75, 0.7, 1.15, fur, "SmoothPlastic", { rx = -0.2 })
		box(out, "RabbitBelly", "Ball", 0, 0.5, 0.1, 0.55, 0.45, 0.75, pale, "SmoothPlastic")
		box(out, "HeadRabbit", "Ball", 0, 1.08, 0.5, 0.5, 0.48, 0.62, fur, "SmoothPlastic")
		box(out, "HeadMuzzle", "Ball", 0, 0.98, 0.78, 0.3, 0.26, 0.24, pale, "SmoothPlastic")
		box(out, "HeadNose", "Ball", 0, 1.02, 0.9, 0.08, 0.06, 0.06, "#c48a80", "SmoothPlastic")
		for _, e in { -1, 1 } do
			box(out, "HeadEye", "Ball", e * 0.2, 1.16, 0.64, 0.1, 0.1, 0.1, "#1a1410", "SmoothPlastic")
			-- Its big ears, upright, black-tipped, pink inside.
			box(out, "HeadEar", "Ball", e * 0.13, 1.68, 0.36, 0.2, 0.9, 0.08, fur, "SmoothPlastic", { rz = -e * 0.12, rx = -0.15 })
			box(out, "HeadEarIn", "Ball", e * 0.13, 1.66, 0.4, 0.12, 0.7, 0.02, "#d8a89a", "SmoothPlastic", { rz = -e * 0.12, rx = -0.15 })
			box(out, "HeadEarTip", "Ball", e * 0.18, 2.08, 0.3, 0.14, 0.18, 0.08, "#2a2420", "SmoothPlastic", { rz = -e * 0.12, rx = -0.15 })
			box(out, "HeadWhisker", "Block", e * 0.2, 0.98, 0.84, 0.3, 0.02, 0.02, "#f4f0e8", "SmoothPlastic")
			rabbitLeg(out, e, fur)
		end
		-- The white cotton tail with its black top.
		box(out, "RabbitTail", "Ball", 0, 0.78, -0.68, 0.3, 0.3, 0.26, "#f4f0e8", "SmoothPlastic")
		box(out, "RabbitTailTop", "Ball", 0, 0.88, -0.66, 0.2, 0.12, 0.2, "#2a2420", "SmoothPlastic")
	elseif look == "lizard" then
		-- Its sunning rock: a flat slab of red sandstone, a smaller stone tucked against it, lichen.
		box(out, "RockBoulder", "Ball", 0, 0.5, 0, 3.6, 1.1, 2.8, "#a85a3a", "Slate", { ry = 0.2 })
		box(out, "RockLayer", "Ball", 0.15, 0.25, 0.1, 3.9, 0.5, 3.1, "#94503a", "Slate", { ry = 0.35 })
		box(out, "RockStone", "Ball", 1.75, 0.35, -0.9, 1.3, 0.8, 1.1, "#8a4a34", "Slate")
		box(out, "RockStone", "Ball", -1.6, 0.25, 0.9, 0.9, 0.55, 0.8, "#b0644a", "Slate")
		box(out, "RockLichen", "Ball", -0.9, 0.86, -0.45, 0.7, 0.12, 0.5, "#c9b45a", "SmoothPlastic", { ry = 0.6 })
		box(out, "RockLichen", "Ball", 0.9, 0.82, 0.5, 0.45, 0.1, 0.35, "#d6c878", "SmoothPlastic", { ry = -0.4 })
		box(out, "RockPebble", "Ball", 2.3, 0.12, 0.6, 0.35, 0.25, 0.3, "#c08060", "Slate")
		-- A collared lizard on top: blue-green body, tan head, two black bands round its neck.
		local y0 = 1.05
		local body, head = "#3f9a8a", "#d8b86a"
		box(out, "LizardBody", "Ball", 0, y0 + 0.16, 0, 0.36, 0.22, 0.75, body, "SmoothPlastic")
		box(out, "LizardSpots", "Ball", 0, y0 + 0.24, -0.05, 0.28, 0.08, 0.6, "#7cc4a8", "SmoothPlastic")
		box(out, "HeadLizard", "Ball", 0, y0 + 0.2, 0.52, 0.28, 0.2, 0.36, head, "SmoothPlastic")
		for j = 0, 1 do
			box(out, "LizardCollar", "Ball", 0, y0 + 0.18, 0.3 - j * 0.1, 0.3, 0.22, 0.05, "#1a1a1a", "SmoothPlastic")
		end
		box(out, "LizardTail", "Block", 0, y0 + 0.1, -0.75, 0.12, 0.08, 0.8, body, "SmoothPlastic", { ry = 0.15 })
		box(out, "LizardTailTip", "Block", 0.08, y0 + 0.08, -1.25, 0.06, 0.05, 0.35, "#b89a5a", "SmoothPlastic", { ry = 0.35 })
		for _, e in { -1, 1 } do
			box(out, "HeadEye", "Ball", e * 0.11, y0 + 0.27, 0.6, 0.05, 0.05, 0.05, "#111111", "SmoothPlastic")
			box(out, "LegLizard", "Block", e * 0.24, y0 + 0.06, 0.22, 0.2, 0.06, 0.06, body, "SmoothPlastic", { side = e })
			box(out, "LegLizardBack", "Block", e * 0.24, y0 + 0.06, -0.22, 0.2, 0.06, 0.06, body, "SmoothPlastic", { side = e })
		end
	else
		-- A tumbleweed: a loose ball of dry, tangled twigs (see-through), a denser heart in it.
		local r = size or 1.5
		box(out, "Tumbleweed", "Ball", 0, 0, 0, r * 2, r * 2, r * 2, "#b99a62", "Fabric", { t = 0.45 })
		box(out, "TumbleHeart", "Ball", 0, 0, 0, r * 1.2, r * 1.2, r * 1.2, "#8f7442", "Fabric", { t = 0.25 })
		for j = 0, 9 do
			-- (Twigs round it in a spiral, each a chord across the ball.)
			local a = j * 2.4
			local yy = (j / 9) * 1.6 - 0.8
			local rr = math.sqrt(1 - yy * yy)
			local p = { math.cos(a) * rr * r, yy * r, math.sin(a) * rr * r }
			local q = { -math.cos(a + 1.2) * rr * r * 0.8, -yy * r * 0.7, -math.sin(a + 1.2) * rr * r * 0.8 }
			rod(out, "TumbleTwig", p, q, 0.1, if j % 2 == 0 then "#9c7d48" else "#7a5f36", "Wood")
		end
	end
	for _, p in out do
		p.lod = "both"
	end
	return out
end

return DesertFolk
