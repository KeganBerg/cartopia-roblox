--!strict
-- Who's about on Mango Key (client/IslandLife draws them): people strolling Port Sol's sidewalks,
-- promenade and pier, fishing off the pier, sunbathing on towels, walking the beaches, swimming and
-- surfing; and the island's animals: crabs scuttling on the sand, sea turtles crawling up Turtle
-- Beach, gulls and pelicans wheeling over the coast, parrots and toucans over the jungle, dolphins
-- leaping out in the lagoon, a whale's tail far out, and fish in schools over the reef.
--
-- Plain arithmetic, so the tests can check everyone's where they should be: walkers on walkways
-- clear of lamps, benches and planters, sunbathers on open sand, swimmers in the shallows, fish
-- under water, birds up in the air. Each one's place at a time t is IslandFolk.at(one, t); the
-- animals' pieces (in shared/FarmProps' shape, facing +z, standing on y = 0) are here too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Town = shared("IslandTown")
local Spots = shared("IslandSpots")
local Coast = shared("IslandCoast")

local IslandFolk = {}

type Piece = { [string]: any }
local WATER = Island.WATER
local TAU = 2 * math.pi
local hash = Kit.hash

-- ---- Things in the way ---------------------------------------------------------------------------

-- Every piece of Port Sol and the coast spots that stands up off the ground (a lamp, a bench, a
-- planter, a lounger, a hut), as circles in buckets: nobody's put on one.
local OPEN = { "^Ground", "^Sand", "^Path", "^Boardwalk", "^Sidewalk", "^Kerb", "^Road", "^Lane", "^Square", "^Paving", "^Deck", "^Pier", "^Zebra", "^Line", "^Asphalt", "^Plaza", "^Grass", "^Promenade", "^Seawall", "^Strip", "^Slab", "^Shadow", "^Rug", "^Mat" }
local CELL = 32
local things: { [number]: { { number } } }? = nil
local function key(ix: number, iz: number): number
	return (ix + 4000) * 16384 + (iz + 4000)
end

local function index(): { [number]: { { number } } }
	if things then
		return things
	end
	local t: { [number]: { { number } } } = {}
	local lists = { Town.spots("summer"), Spots.spots(), Coast.spots() }
	for _, list in lists do
		for _, sp in list do
			local pieces = sp.pieces or (sp.make and sp.make()) or {}
			local c, s = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
			local base = sp.y - 0.6
			for _, p in pieces do
				if p.who or p.lod == "mid" or (p.t or 0) > 0.9 then
					continue
				end
				local open = false
				for _, pat in OPEN do
					if string.match(p.n, pat) then
						open = true
						break
					end
				end
				-- (Flat and wide: ground, not a thing.)
				if open or (p.h < 1.5 and p.w * p.d > 60) then
					continue
				end
				local x = sp.x + p.u * c + p.v * s
				local z = sp.z - p.u * s + p.v * c
				local r = math.min(math.sqrt(p.w * p.w + p.d * p.d) / 2, 30)
				local top = base + p.y + p.h / 2
				local bottom = base + p.y - p.h / 2
				local entry = { x, z, r, bottom, top }
				for ix = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
					for iz = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
						local k = key(ix, iz)
						local b = t[k]
						if not b then
							b = {}
							t[k] = b
						end
						table.insert(b, entry)
					end
				end
			end
		end
	end
	things = t
	return t
end

-- Is the ground at (x, z) clear of things by `room` studs (between feet at y and head height)?
function IslandFolk.clear(x: number, z: number, y: number, room: number): boolean
	local t = index()
	local b = t[key(math.floor(x / CELL), math.floor(z / CELL))]
	if not b then
		return true
	end
	for _, e in b do
		if e[5] > y + 0.35 and e[4] < y + 5.5 then
			local d = math.sqrt((e[1] - x) ^ 2 + (e[2] - z) ^ 2)
			if d < e[3] + room then
				return false
			end
		end
	end
	return true
end

-- ---- Who and where -------------------------------------------------------------------------------

-- kind: walk (along `path`, there and back, `speed` studs/s), stand (fishing off the pier: `face`),
-- towel (lying on one), swim (in the shallows, drifting along `path`), surf (riding in along
-- `path`, paddling back out). Every point is { x, y, z }.
export type One = { kind: string, id: number, path: { { number } }?, len: number?, speed: number, phase: number, x: number, y: number, z: number, face: number, color: string? }

local function lineOf(pts: { { number } }): ({ { number } }, number)
	local len = 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		len += math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
	end
	return pts, len
end

-- Where along a path a distance d is (there and back: d runs 0 .. 2 len), and which way it's going.
local function along(pts: { { number } }, len: number, d: number): (number, number, number, number, number)
	d %= 2 * len
	local back = d > len
	if back then
		d = 2 * len - d
	end
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
		if d <= seg or i == #pts then
			local f = if seg > 0 then math.clamp(d / seg, 0, 1) else 0
			local dx, dz = b[1] - a[1], b[3] - a[3]
			if back then
				dx, dz = -dx, -dz
			end
			return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, dx, dz
		end
		d -= seg
	end
	local p = pts[#pts]
	return p[1], p[2], p[3], 0, 1
end
IslandFolk.along = along

-- Where one is at time t: (x, y, z), the way it faces (fx, fz), and what it's doing: "walk",
-- "stand", "lie", "swim", "ride" (standing on a board coming in) or "paddle" (lying on it going out).
function IslandFolk.at(o: One, t: number): (number, number, number, number, number, string)
	if o.kind == "walk" or o.kind == "swim" then
		local x, y, z, dx, dz = along(o.path :: any, o.len :: number, o.phase + t * o.speed)
		local m = math.sqrt(dx * dx + dz * dz)
		if m < 1e-6 then
			dx, dz, m = 0, 1, 1
		end
		return x, y, z, dx / m, dz / m, o.kind
	elseif o.kind == "surf" then
		-- In on a wave (RIDE s) standing, back out paddling (twice as long) on a line beside it.
		local RIDE, OUT = 9, 18
		local k = (o.phase + t) % (RIDE + OUT)
		local pts = o.path :: { { number } }
		local a, b = pts[1], pts[2] -- out at sea .. near the beach
		local dx, dz = b[1] - a[1], b[3] - a[3]
		local m = math.sqrt(dx * dx + dz * dz)
		dx, dz = dx / m, dz / m
		if k < RIDE then
			local f = k / RIDE
			-- (Easing in as the wave runs out.)
			f = 1 - (1 - f) ^ 1.6
			return a[1] + (b[1] - a[1]) * f, WATER, a[3] + (b[3] - a[3]) * f, dx, dz, "ride"
		end
		local f = (k - RIDE) / OUT
		local side = 6
		return b[1] + (a[1] - b[1]) * f + dz * side, WATER, b[3] + (a[3] - b[3]) * f - dx * side, -dx, -dz, "paddle"
	elseif o.kind == "towel" then
		return o.x, o.y, o.z, math.sin(o.face), math.cos(o.face), "lie"
	end
	return o.x, o.y, o.z, math.sin(o.face), math.cos(o.face), "stand"
end

-- The water's edge out from a spot's frame at u: the first v (stepping out from the road) where the
-- ground is under the sea.
local shores: { [any]: { [number]: number } } = {}
local function shoreV(F: any, u: number): number
	-- (Kept per frame and every 2 studs along: it's asked a lot.)
	local cache = shores[F]
	if not cache then
		cache = {}
		shores[F] = cache
	end
	local ku = math.floor(u / 2 + 0.5)
	local hit = cache[ku]
	if hit then
		return hit
	end
	local uu = ku * 2
	-- Out in big steps, then back in small ones.
	local v = Island.ROAD_HALF + 10
	while v < 700 and Spots.ground(F, uu, v) >= WATER do
		v += 12
	end
	local lo = math.max(Island.ROAD_HALF + 10, v - 12)
	while lo < v and Spots.ground(F, uu, lo) >= WATER do
		lo += 2
	end
	cache[ku] = lo
	return lo
end
IslandFolk.shoreV = shoreV

local people: { One }? = nil

function IslandFolk.people(): { One }
	if people then
		return people
	end
	local out: { One } = {}
	local id = 0
	local function add(o: any)
		id += 1
		o.id = id
		o.phase = o.phase or hash(id, 3) * 200
		table.insert(out, o)
	end
	local FLOOR = Town.FLOOR
	-- A walkway as a path of points, every 6 studs, keeping only the stretches clear of things;
	-- each clear stretch long enough gets walkers.
	local function walkway(pts: { { number } }, n: number, speed: { number }, room: number)
		local runs, cur = {}, {}
		for _, p in pts do
			if IslandFolk.clear(p[1], p[3], p[2], room) then
				table.insert(cur, p)
			else
				if #cur >= 6 then
					table.insert(runs, cur)
				end
				cur = {}
			end
		end
		if #cur >= 6 then
			table.insert(runs, cur)
		end
		-- (Walkers shared out over the runs by length.)
		local total = 0
		for _, r in runs do
			total += #r
		end
		for _, r in runs do
			local k = math.max(1, math.floor(n * #r / math.max(total, 1) + 0.5))
			local path, len = lineOf(r)
			for j = 1, k do
				add({ kind = "walk", path = path, len = len, speed = speed[1] + (speed[2] - speed[1]) * hash(id + j, 7), x = 0, y = 0, z = 0, face = 0, phase = (j - 1) / k * 2 * len })
			end
		end
	end
	-- Port Sol: both sidewalks (in the town frame: s along the road, n out to sea), keeping to the
	-- shop side of the lamps and planters; the promenade both ways; the pier out and back.
	local T = Island.TOWN.half
	for _, n in { -21, 21 } do
		local pts = {}
		local s = -T + 8
		while s <= T - 8 do
			local x, z = Town.at(s, n)
			table.insert(pts, { x, FLOOR, z })
			s += 6
		end
		walkway(pts, 6, { 4.2, 5.6 }, 1.2)
	end
	for _, n in { 134.5, 140.5 } do
		local pts = {}
		local s = -T + 10
		while s <= T - 10 do
			local x, z = Town.at(s, n)
			table.insert(pts, { x, FLOOR, z })
			s += 6
		end
		walkway(pts, 4, { 3.6, 5 }, 1.2)
	end
	for _, u in { -4.5, 4.5 } do
		local pts = {}
		local v = 4
		while v <= Town.PIER_LEN - 4 do
			local x, z = Town.pierWorld(u, v)
			table.insert(pts, { x, FLOOR, z })
			v += 6
		end
		walkway(pts, 2, { 3.4, 4.6 }, 1.0)
	end
	-- Fishing off the pier's sides, between its lamps, facing out over the rope.
	for _, f in { { -1, 42 }, { -1, 114 }, { 1, 96 }, { 1, 168 } } do
		-- (Slid along to a clear bit of rail: posts and lamps stand there too.)
		for _, dv in { 0, 3, -3, 6, -6, 9, -9 } do
			local x, z = Town.pierWorld(f[1] * 9.4, f[2] + dv)
			if IslandFolk.clear(x, z, FLOOR, 0.9) then
				local ox, oz = Town.pierWorld(f[1] * 20, f[2] + dv)
				add({ kind = "stand", x = x, y = FLOOR, z = z, face = math.atan2(ox - x, oz - z), speed = 0 })
				break
			end
		end
	end
	-- The beaches: sunbathers on towels on open sand, people strolling at the water's edge,
	-- swimmers in the shallows.
	local SAND_COLS = { "#ef5350", "#29b6f6", "#ffca28", "#66bb6a", "#ab47bc", "#ff8a65", "#ffffff" }
	local function beach(spot: string, towels: number, walkers: number, swimmers: number)
		local d = Spots.get(spot) :: any
		local F = Spots.frame(spot)
		local half = d.half - 8
		-- Towels: a grid of tries over the sand, kept where it's clear and dry and level enough.
		local made = 0
		local tries = 0
		local placed = {}
		while made < towels and tries < towels * 30 do
			tries += 1
			local u = (hash(tries, 41) * 2 - 1) * half
			local edge = shoreV(F, u)
			local v = edge - 10 - hash(tries, 43) * 26
			local x, z = Spots.toWorld(F, u, v)
			local s = Island.sample(x, z)
			-- (And spread out: no towel within 9 studs of another.)
			local roomy = true
			for _, q in placed do
				if (q[1] - x) ^ 2 + (q[2] - z) ^ 2 < 81 then
					roomy = false
					break
				end
			end
			if roomy and s.h > WATER + 0.6 and s.mat == "Sand" and IslandFolk.clear(x, z, s.h, 3.2) then
				table.insert(placed, { x, z })
				-- Facing the sea (feet toward it), a little turned.
				local face = F.yaw + (hash(tries, 47) - 0.5) * 0.6
				add({ kind = "towel", x = x, y = s.h, z = z, face = face, speed = 0, color = SAND_COLS[(tries % #SAND_COLS) + 1] })
				made += 1
			end
		end
		-- Strollers along the water's edge.
		local pts = {}
		local u = -half
		while u <= half do
			local v = shoreV(F, u) - 5
			local x, z = Spots.toWorld(F, u, v)
			table.insert(pts, { x, Island.sample(x, z).h, z })
			u += 6
		end
		walkway(pts, walkers, { 2.8, 4 }, 1)
		-- Swimmers: in water 1.8 .. 3.4 deep, drifting a little along the shore.
		for j = 1, swimmers do
			local u0 = (hash(j, 61 + #spot) * 2 - 1) * (half - 12)
			local spts = {}
			for k = 0, 3 do
				local uu = u0 + k * 4
				local v = shoreV(F, uu)
				while v < shoreV(F, uu) + 80 and Spots.ground(F, uu, v) > WATER - 1.8 do
					v += 1
				end
				local x, z = Spots.toWorld(F, uu, v + 2)
				table.insert(spts, { x, WATER, z })
			end
			local path, len = lineOf(spts)
			add({ kind = "swim", path = path, len = len, speed = 0.9, x = 0, y = 0, z = 0, face = 0 })
		end
	end
	beach("palmbeach", 10, 4, 5)
	beach("coralsands", 6, 3, 3)
	beach("turtlebeach", 2, 2, 0)
	beach("surfpoint", 4, 2, 0)
	-- Surfers off Surf Point: in from out past the break toward the beach.
	do
		local F = Spots.frame("surfpoint")
		for j = 1, 4 do
			local u = (j - 2.5) * 22
			local edge = shoreV(F, u)
			local ax, az = Spots.toWorld(F, u, edge + 90)
			local bx, bz = Spots.toWorld(F, u, edge + 22)
			add({ kind = "surf", path = { { ax, WATER, az }, { bx, WATER, bz } }, speed = 0, x = ax, y = WATER, z = az, face = 0, phase = j * 6.5 })
		end
	end
	people = out
	return out
end

local function both(out: { Piece }): { Piece }
	for _, p in out do
		p.lod = "both"
	end
	return out
end

-- A beach towel under a sunbather lying at (0, 0, 0), their head toward -z.
function IslandFolk.towel(color: string): { Piece }
	local out: { Piece } = {}
	Kit.box(out, "BeachTowel", "Block", 0, 0.05, 0, 2.6, 0.1, 6.2, color, "Fabric")
	Kit.box(out, "TowelStripe", "Block", 0, 0.11, 2.2, 2.6, 0.04, 0.5, "#fffaf0", "Fabric")
	Kit.box(out, "TowelStripe", "Block", 0, 0.11, -2.2, 2.6, 0.04, 0.5, "#fffaf0", "Fabric")
	-- A bag and a bottle beside it.
	Kit.box(out, "BeachBag", "Block", 1.72, 0.5, -1.6, 0.9, 1.0, 1.4, Kit.shade(color, 0.6), "Fabric")
	Kit.box(out, "BagStrap", "Block", 1.72, 1.05, -1.6, 0.12, 0.6, 1.0, "#3b2a22", "Fabric")
	Kit.post(out, "SunBottle", 1.42, 0, 0.2, 0.9, 0.35, "#ffb347", "SmoothPlastic")
	Kit.post(out, "BottleCap", 1.42, 0.9, 0.2, 0.2, 0.2, "#ffffff", "SmoothPlastic")
	return both(out)
end

-- A surfboard (its middle at the origin, its nose to +z, lying flat).
local BOARDS = { { "#ff7043", "#fff3e0" }, { "#26c6da", "#ffffff" }, { "#ffd54f", "#e53935" }, { "#9575cd", "#ffffff" } }
function IslandFolk.board(seed: number): { Piece }
	local out: { Piece } = {}
	local cols = BOARDS[seed % #BOARDS + 1]
	Kit.box(out, "Surfboard", "Block", 0, 0.15, 0, 1.6, 0.3, 5.0, cols[1], "SmoothPlastic")
	Kit.box(out, "SurfboardTip", "Ball", 0, 0.15, 2.6, 1.6, 0.3, 2.0, cols[1], "SmoothPlastic")
	Kit.box(out, "SurfboardTip", "Ball", 0, 0.15, -2.6, 1.6, 0.3, 2.0, cols[1], "SmoothPlastic")
	Kit.box(out, "SurfboardStripe", "Block", 0, 0.31, 0, 0.35, 0.04, 5.6, cols[2], "SmoothPlastic")
	Kit.box(out, "SurfboardFin", "Block", 0, -0.25, -2.7, 0.12, 0.6, 0.8, cols[2], "SmoothPlastic")
	return both(out)
end

-- A fishing rod held out from the hands at (0, 0, 0) toward +z, its line down to the water `drop`
-- studs below its tip.
function IslandFolk.rod(drop: number): { Piece }
	local out: { Piece } = {}
	local tip = { 0, 3.4, 7.6 }
	Kit.rod(out, "FishingRod", { 0, 0, 0 }, tip, 0.14, "#2b2f33", "Metal")
	Kit.rod(out, "RodGrip", { 0, -0.2, -0.6 }, { 0, 0.1, 0.3 }, 0.24, "#6b4426", "Wood")
	Kit.box(out, "RodReel", "Cylinder", 0, -0.05, 0.45, 0.3, 0.5, 0.5, "#c9ced3", "Metal")
	Kit.rod(out, "FishingLine", tip, { tip[1], tip[2] - drop, tip[3] + 0.4 }, 0.04, "#f4f4f4", "SmoothPlastic", { t = 0.3 })
	Kit.box(out, "Bobber", "Ball", tip[1], tip[2] - drop, tip[3] + 0.4, 0.4, 0.4, 0.4, "#ff3b3b", "SmoothPlastic")
	return both(out)
end

-- ---- Animals -------------------------------------------------------------------------------------

-- kind: crab (scuttling sideways along `path`, stopping now and then), turtle (crawling up the
-- beach and back), bird (gull, pelican, parrot, toucan: round a circle `r` about (x, z) at height y,
-- `speed` radians a second), dolphin (swimming along `path` and leaping), whale (its tail up out of
-- the sea now and then), fish (a school round a circle under the water).
export type Animal = { kind: string, look: string, id: number, x: number, y: number, z: number, r: number, speed: number, phase: number, path: { { number } }?, len: number?, n: number? }

local animals: { Animal }? = nil

function IslandFolk.animals(): { Animal }
	if animals then
		return animals
	end
	local out: { Animal } = {}
	local id = 0
	local function add(a: any)
		id += 1
		a.id = id
		a.phase = a.phase or hash(id, 9) * 100
		a.r = a.r or 0
		a.speed = a.speed or 0
		table.insert(out, a)
	end
	-- Crabs on the sand just up from the water, a few to each beach.
	for _, spot in { "palmbeach", "turtlebeach", "coralsands", "surfpoint", "snapperbay", "seastacks" } do
		local d = Spots.get(spot) :: any
		local F = Spots.frame(spot)
		local made, tries = 0, 0
		while made < 3 and tries < 60 do
			tries += 1
			local u = (hash(tries, 71 + #spot) * 2 - 1) * (d.half - 6)
			local edge = shoreV(F, u)
			local v = edge - 3 - hash(tries, 73) * 8
			local pts = {}
			local ok = true
			-- Sideways along the shore, 8 studs.
			for k = 0, 2 do
				local x, z = Spots.toWorld(F, u + k * 4, v)
				local s = Island.sample(x, z)
				if s.h < WATER + 0.15 or not IslandFolk.clear(x, z, s.h, 1) then
					ok = false
					break
				end
				table.insert(pts, { x, s.h, z })
			end
			if ok then
				local path, len = lineOf(pts)
				add({ kind = "crab", look = "crab", path = path, len = len, x = pts[1][1], y = pts[1][2], z = pts[1][3], speed = 2.2 })
				made += 1
			end
		end
	end
	-- Sea turtles up Turtle Beach: from the water's edge up the sand and back, slowly.
	do
		local F = Spots.frame("turtlebeach")
		for _, u in { -48, 0, 50 } do
			local edge = shoreV(F, u)
			local pts = {}
			for k = 0, 4 do
				local v = edge + 2 - k * 5
				local x, z = Spots.toWorld(F, u, v)
				table.insert(pts, { x, math.max(Island.sample(x, z).h, WATER - 0.3), z })
			end
			local clear = true
			for _, p in pts do
				if not IslandFolk.clear(p[1], p[3], p[2], 2) then
					clear = false
				end
			end
			if clear then
				local path, len = lineOf(pts)
				add({ kind = "turtle", look = "turtle", path = path, len = len, x = pts[1][1], y = pts[1][2], z = pts[1][3], speed = 0.6 })
			end
		end
	end
	-- Birds: gulls over every beach and Port Sol's harbour, more round the Sea Stacks; pelicans
	-- over the harbour and Snapper Bay; parrots and toucans over the jungle.
	for _, spot in { "palmbeach", "turtlebeach", "seastacks", "lighthousepoint", "snapperbay", "coralsands", "surfpoint" } do
		local F = Spots.frame(spot)
		local edge = shoreV(F, 0)
		local n = if spot == "seastacks" then 4 else 2
		for j = 1, n do
			local x, z = Spots.toWorld(F, (j - 1.5) * 30, edge + 10 + j * 8)
			add({ kind = "bird", look = "gull", x = x, y = 30 + hash(j, #spot) * 22, z = z, r = 26 + hash(j, 5 + #spot) * 30, speed = (if j % 2 == 0 then 1 else -1) * (0.22 + hash(j, 3) * 0.12) })
		end
		if spot == "snapperbay" then
			local x, z = Spots.toWorld(F, 10, edge + 30)
			add({ kind = "bird", look = "pelican", x = x, y = 26, z = z, r = 40, speed = 0.16 })
		end
	end
	do
		for j = 1, 3 do
			local x, z = Town.pierWorld((j - 2) * 40, Town.PIER_LEN * 0.6)
			add({ kind = "bird", look = if j == 2 then "pelican" else "gull", x = x, y = 34 + j * 5, z = z, r = 34 + j * 10, speed = if j % 2 == 0 then 0.18 else -0.24 })
		end
	end
	do
		-- Over the jungle (shared/Island.JUNGLE), round open air over its trees.
		local made, tries = 0, 0
		while made < 8 and tries < 400 do
			tries += 1
			local a = Island.JUNGLE.th0 + (Island.JUNGLE.th1 - Island.JUNGLE.th0) * hash(tries, 91)
			local r = Island.VOLCANO.r + 40 + hash(tries, 93) * 260
			local x, z = Island.X + math.cos(a) * r, Island.Z + math.sin(a) * r
			if Island.jungleWeight(x, z) > 0.6 then
				local g = Island.sample(x, z).h
				local look = if made % 3 == 2 then "toucan" else "parrot"
				add({ kind = "bird", look = look, x = x, y = g + 34 + hash(tries, 95) * 10, z = z, r = 14 + hash(tries, 97) * 16, speed = (if made % 2 == 0 then 1 else -1) * (0.45 + hash(tries, 99) * 0.2) })
				made += 1
			end
		end
	end
	-- Dolphins: pods out in the lagoon, along a line parallel to the shore, leaping as they go.
	for _, f in { 0.19, 0.47, 0.9 } do
		local F = Island.roadFrame(f)
		local pts = {}
		for k = 0, 4 do
			local u = -160 + k * 80
			-- (Out past the shore and the reef, in open water at least 14 deep.)
			local v = 300
			local x, z = Island.frameWorld(F, u, v)
			while Island.sample(x, z).h > -14 and v < 900 do
				v += 10
				x, z = Island.frameWorld(F, u, v)
			end
			table.insert(pts, { x, WATER, z })
		end
		local path, len = lineOf(pts)
		for j = 1, 3 do
			add({ kind = "dolphin", look = "dolphin", path = path, len = len, x = pts[1][1], y = WATER, z = pts[1][3], speed = 14, phase = j * 9 })
		end
	end
	do
		local F = Island.roadFrame(0.3)
		local x, z = Island.frameWorld(F, 0, 760)
		add({ kind = "whale", look = "whale", x = x, y = WATER, z = z })
	end
	-- Fish over the reef (shared/Island.REEF): schools circling in water deep enough to hide them.
	do
		local R = Island.REEF
		local made, tries = 0, 0
		while made < 6 and tries < 200 do
			tries += 1
			local u = R.u0 + (R.u1 - R.u0) * hash(tries, 101)
			local v = R.v0 + (R.v1 - R.v0) * hash(tries, 103)
			local x, z = Island.frameWorld(Island.REEF_FRAME, u, v)
			local g = Island.sample(x, z).h
			if g < WATER - 5 then
				local look = ({ "fishyellow", "fishblue", "fishstripe" })[made % 3 + 1]
				add({ kind = "fish", look = look, x = x, y = math.max(g + 1.6, WATER - 3.4), z = z, r = 5 + hash(tries, 105) * 4, speed = 0.5 + hash(tries, 107) * 0.3, n = 6 })
				made += 1
			end
		end
	end
	animals = out
	return out
end

-- Where an animal is at time t (its pose: x, y, z, facing fx, fz, its nose-up pitch) and a 0..1
-- for its flapping, paddling or scuttling. A fish school's fish `i` (1 .. n) is placed round its
-- circle. Animals out of sight under the sea (a dolphin between leaps, a whale's tail down) give
-- `under` true.
function IslandFolk.pose(a: Animal, t: number, i: number?): (number, number, number, number, number, number, number, boolean)
	local k = a.phase + t
	if a.kind == "bird" then
		local th = k * a.speed
		local s = if a.speed < 0 then -1 else 1
		local x, z = a.x + math.cos(th) * a.r, a.z + math.sin(th) * a.r
		local bob = math.sin(k * 0.7) * 1.5
		return x, a.y + bob, z, -math.sin(th) * s, math.cos(th) * s, 0, (k * (if a.look == "pelican" then 1.3 else 2.6)) % 1, false
	elseif a.kind == "fish" then
		local j = i or 1
		local n = a.n or 6
		local th = k * a.speed + j / n * TAU * 0.35
		local r = a.r + (j % 3) * 0.9
		local x, z = a.x + math.cos(th) * r, a.z + math.sin(th) * r
		return x, a.y + math.sin(k * 1.3 + j) * 0.3, z, -math.sin(th), math.cos(th), 0, (k * 3 + j * 0.3) % 1, false
	elseif a.kind == "crab" then
		-- Scuttle, stop, scuttle: it faces across its path (crabs go sideways).
		local cyc = k % 6
		local d = if cyc < 3 then cyc / 3 else 1
		local leg = math.floor(k / 6)
		local dist = (leg + d) * a.len :: number
		local x, y, z, dx, dz = along(a.path :: any, a.len :: number, dist)
		local m = math.sqrt(dx * dx + dz * dz)
		if m < 1e-6 then
			dx, dz, m = 1, 0, 1
		end
		dx, dz = dx / m, dz / m
		return x, y, z, -dz, dx, 0, if cyc < 3 then (k * 4) % 1 else 0, false
	elseif a.kind == "turtle" then
		-- Up the sand and back, resting a while at the top.
		local x, y, z, dx, dz = along(a.path :: any, a.len :: number, k * a.speed)
		local m = math.sqrt(dx * dx + dz * dz)
		if m < 1e-6 then
			dx, dz, m = 0, 1, 1
		end
		return x, y, z, dx / m, dz / m, 0, (k * 0.8) % 1, false
	elseif a.kind == "dolphin" then
		local x, _, z, dx, dz = along(a.path :: any, a.len :: number, k * a.speed)
		local m = math.sqrt(dx * dx + dz * dz)
		dx, dz = dx / m, dz / m
		-- A leap every 5 s, 1.4 s long, 5 studs up.
		local c = k % 5
		local LEAP = 1.4
		if c < LEAP then
			local f = c / LEAP
			local y = WATER - 1 + 6 * 4 * f * (1 - f)
			local pitch = math.atan2(6 * 4 * (1 - 2 * f) / LEAP, a.speed)
			return x, y, z, dx, dz, pitch, f, false
		end
		return x, WATER - 4, z, dx, dz, 0, 0, true
	elseif a.kind == "whale" then
		-- Its tail rises out of the sea and slips back down every 24 s.
		local c = k % 24
		if c < 6 then
			local f = c / 6
			return a.x, WATER - 6 + 12 * math.sin(f * math.pi), a.z, 1, 0, 0, f, false
		end
		return a.x, WATER - 20, a.z, 1, 0, 0, 0, true
	end
	return a.x, a.y, a.z, 0, 1, 0, 0, false
end

-- An animal's pieces, facing +z on y = 0 (its middle at the origin; a bird's body at y = 0, a
-- fish's middle). `wing`: the pieces that flap (names starting with Wing, Flipper or Leg).
local function birdPieces(out: { Piece }, body: string, wing: string, head: string, beak: string, k: number, beakLen: number, beakH: number)
	Kit.box(out, "BirdBody", "Ball", 0, 0, 0, 0.9 * k, 0.85 * k, 1.8 * k, body, "SmoothPlastic")
	Kit.box(out, "BirdHead", "Ball", 0, 0.45 * k, 0.95 * k, 0.6 * k, 0.6 * k, 0.65 * k, head, "SmoothPlastic")
	Kit.box(out, "BirdBeak", "Block", 0, 0.4 * k, 0.95 * k + 0.3 * k + beakLen / 2, 0.16 * k, beakH, beakLen, beak, "SmoothPlastic")
	Kit.box(out, "BirdTail", "Block", 0, 0.05 * k, -1.05 * k, 0.6 * k, 0.1 * k, 0.6 * k, wing, "SmoothPlastic")
	-- Its neck, and its feet tucked up under it in flight.
	Kit.box(out, "BirdNeck", "Ball", 0, 0.25 * k, 0.65 * k, 0.55 * k, 0.6 * k, 0.6 * k, head, "SmoothPlastic")
	for _, e in { -1, 1 } do
		Kit.box(out, "BirdFoot", "Block", e * 0.15 * k, -0.4 * k, -0.6 * k, 0.12 * k, 0.1 * k, 0.4 * k, beak, "SmoothPlastic")
	end
	for _, e in { -1, 1 } do
		Kit.box(out, "BirdEye", "Ball", e * 0.22 * k, 0.55 * k, 1.15 * k, 0.12 * k, 0.12 * k, 0.12 * k, "#111111", "SmoothPlastic")
		-- Each wing in two parts: the inner (shoulder out) and the tip, both flapping.
		Kit.box(out, "WingIn", "Block", e * 0.95 * k, 0.1 * k, 0.05 * k, 1.2 * k, 0.1 * k, 0.9 * k, wing, "SmoothPlastic", { side = e })
		Kit.box(out, "WingTip", "Block", e * 2.0 * k, 0.1 * k, -0.05 * k, 1.0 * k, 0.08 * k, 0.65 * k, Kit.shade(wing, 0.7), "SmoothPlastic", { side = e })
	end
end

function IslandFolk.pieces(look: string): { Piece }
	local out: { Piece } = {}
	if look == "gull" then
		birdPieces(out, "#f4f4f2", "#aab3b9", "#f4f4f2", "#f6c445", 1, 0.45, 0.14)
	elseif look == "pelican" then
		birdPieces(out, "#e9e4da", "#8d8a84", "#f2eee6", "#e8a23a", 1.6, 1.5, 0.3)
		Kit.box(out, "BirdPouch", "Ball", 0, 0.38 * 1.6 - 0.3, 0.95 * 1.6 + 0.3 * 1.6 + 0.6, 0.3, 0.4, 1.1, "#e8b35a", "SmoothPlastic")
	elseif look == "parrot" then
		birdPieces(out, "#e53935", "#1e88e5", "#e53935", "#2b2b2b", 0.8, 0.3, 0.3)
		Kit.box(out, "BirdTailLong", "Block", 0, -0.05, -1.3, 0.3, 0.08, 1.2, "#fdd835", "SmoothPlastic")
	elseif look == "toucan" then
		birdPieces(out, "#1b1b1b", "#262626", "#1b1b1b", "#ff9800", 0.8, 0.9, 0.42)
		Kit.box(out, "BirdBib", "Ball", 0, 0.25, 0.75, 0.5, 0.45, 0.35, "#fff59d", "SmoothPlastic")
	elseif look == "crab" then
		Kit.box(out, "CrabShell", "Ball", 0, 0.35, 0, 1.3, 0.5, 0.95, "#e8572e", "SmoothPlastic")
		Kit.box(out, "CrabShellTop", "Ball", 0, 0.5, 0, 1.0, 0.3, 0.7, "#f07a4a", "SmoothPlastic")
		for _, e in { -1, 1 } do
			Kit.rod(out, "CrabStalk", { e * 0.2, 0.55, 0.35 }, { e * 0.24, 0.85, 0.42 }, 0.06, "#e8572e", "SmoothPlastic")
			Kit.box(out, "CrabEye", "Ball", e * 0.24, 0.88, 0.42, 0.13, 0.13, 0.13, "#111111", "SmoothPlastic")
			Kit.rod(out, "LegArm", { e * 0.45, 0.35, 0.35 }, { e * 0.75, 0.4, 0.75 }, 0.12, "#e8572e", "SmoothPlastic", { side = e })
			Kit.box(out, "CrabClaw", "Ball", e * 0.8, 0.42, 0.88, 0.42, 0.3, 0.5, "#f26b3a", "SmoothPlastic")
			-- The claw's two fingers, a little open, and a pale spot on the shell.
			Kit.box(out, "CrabPincer", "Block", e * 0.74, 0.5, 1.15, 0.1, 0.09, 0.32, "#f6a07a", "SmoothPlastic")
			Kit.box(out, "CrabPincer", "Block", e * 0.86, 0.36, 1.13, 0.1, 0.08, 0.3, "#f6a07a", "SmoothPlastic")
			Kit.box(out, "CrabSpot", "Ball", e * 0.3, 0.62, -0.1, 0.22, 0.08, 0.22, "#f8b088", "SmoothPlastic")
			for j = 0, 2 do
				local z = 0.2 - j * 0.28
				Kit.rod(out, "LegCrab", { e * 0.55, 0.32, z }, { e * 1.05, 0.04, z - 0.1 }, 0.07, "#d9481f", "SmoothPlastic", { side = e })
			end
		end
	elseif look == "turtle" then
		Kit.box(out, "TurtleShell", "Ball", 0, 0.75, 0, 3.0, 1.4, 3.8, "#5b6e34", "SmoothPlastic")
		Kit.box(out, "TurtleScutes", "Ball", 0, 1.05, 0, 2.1, 1.0, 2.7, "#7d8f45", "SmoothPlastic")
		Kit.box(out, "TurtlePlastron", "Block", 0, 0.32, 0.2, 2.8, 0.2, 3.8, "#cdb57c", "SmoothPlastic")
		Kit.box(out, "TurtleHead", "Ball", 0, 0.65, 2.15, 0.9, 0.8, 1.15, "#8a8f5a", "SmoothPlastic")
		for _, e in { -1, 1 } do
			Kit.box(out, "TurtleEye", "Ball", e * 0.32, 0.8, 2.5, 0.14, 0.14, 0.14, "#111111", "SmoothPlastic")
			Kit.box(out, "FlipperFront", "Block", e * 1.7, 0.32, 0.9, 1.8, 0.22, 0.9, "#7a7f4a", "SmoothPlastic", { ry = e * 0.5, side = e })
			Kit.box(out, "FlipperBack", "Block", e * 1.1, 0.32, -1.6, 1.0, 0.22, 0.75, "#7a7f4a", "SmoothPlastic", { ry = -e * 0.6, side = e })
		end
		Kit.box(out, "TurtleTail", "Block", 0, 0.4, -2.0, 0.3, 0.2, 0.6, "#7a7f4a", "SmoothPlastic")
		-- The shell's paler rim and the beak of its mouth.
		Kit.box(out, "TurtleRim", "Ball", 0, 0.55, 0, 3.2, 0.35, 4.0, "#8c9a52", "SmoothPlastic")
		Kit.box(out, "TurtleBeak", "Ball", 0, 0.5, 2.68, 0.45, 0.3, 0.35, "#5e5a3a", "SmoothPlastic")
	elseif look == "dolphin" then
		Kit.box(out, "DolphinBody", "Ball", 0, 0, 0, 1.6, 1.7, 6.4, "#7d8fa0", "SmoothPlastic")
		Kit.box(out, "DolphinBelly", "Ball", 0, -0.3, 0.3, 1.3, 1.1, 5.2, "#dfe6ec", "SmoothPlastic")
		Kit.box(out, "DolphinSnout", "Ball", 0, -0.15, 3.4, 0.6, 0.5, 1.4, "#7d8fa0", "SmoothPlastic")
		Kit.box(out, "DolphinFin", "Wedge", 0, 1.1, -0.2, 0.2, 1.1, 1.4, "#6d7f90", "SmoothPlastic")
		Kit.box(out, "DolphinFluke", "Block", 0, 0, -3.3, 2.6, 0.18, 0.8, "#6d7f90", "SmoothPlastic")
		Kit.box(out, "DolphinStock", "Ball", 0, 0, -2.6, 0.7, 0.8, 1.6, "#7d8fa0", "SmoothPlastic")
		for _, e in { -1, 1 } do
			Kit.box(out, "FlipperSide", "Block", e * 0.9, -0.5, 1.0, 1.1, 0.15, 0.6, "#6d7f90", "SmoothPlastic", { rz = e * 0.4, side = e })
			Kit.box(out, "DolphinEye", "Ball", e * 0.55, 0.15, 2.4, 0.15, 0.15, 0.15, "#111111", "SmoothPlastic")
		end
	elseif look == "whale" then
		-- Its tail: the stock rising out of the sea and the broad flukes on top.
		Kit.box(out, "WhaleStock", "Ball", 0, 0, 0, 3.2, 9, 3.6, "#3b4a58", "SmoothPlastic")
		for _, e in { -1, 1 } do
			Kit.box(out, "WhaleFluke", "Ball", e * 4.2, 4.3, 0, 7.4, 0.8, 3.4, "#3b4a58", "SmoothPlastic", { rz = -e * 0.22 })
			Kit.box(out, "WhaleFlukeUnder", "Ball", e * 4.0, 4.0, 0, 6.4, 0.5, 2.6, "#d7dde2", "SmoothPlastic", { rz = -e * 0.22 })
			-- Barnacles on the stock, and sea water streaming off each fluke's edge.
			Kit.box(out, "WhaleBarnacle", "Ball", e * 1.2, 1.5 + e * 1.2, 1.55, 0.7, 0.5, 0.4, "#9aa3a8", "SmoothPlastic")
			Kit.box(out, "WhaleDrip", "Block", e * 6.6, 1.9, 0, 0.25, 3.6, 0.25, "#e8f6ff", "Glass", { t = 0.45 })
			Kit.box(out, "WhaleDrip", "Block", e * 3.4, 2.1, 0.9, 0.2, 3.0, 0.2, "#e8f6ff", "Glass", { t = 0.45 })
		end
		Kit.box(out, "WhaleNotch", "Ball", 0, 4.4, 0, 1.6, 1.0, 3.0, "#34424f", "SmoothPlastic")
	else
		-- Fish: yellow tang, blue chromis, a striped one.
		local body = if look == "fishyellow" then "#ffd23f" elseif look == "fishblue" then "#2f80ed" else "#ff8c42"
		Kit.box(out, "FishBody", "Ball", 0, 0, 0, 0.35, 0.7, 1.1, body, "SmoothPlastic")
		Kit.box(out, "FishTail", "Block", 0, 0, -0.65, 0.06, 0.5, 0.4, Kit.shade(body, 0.8), "SmoothPlastic")
		Kit.box(out, "FishFin", "Block", 0, 0.38, -0.05, 0.05, 0.22, 0.5, Kit.shade(body, 0.8), "SmoothPlastic")
		if look == "fishstripe" then
			Kit.box(out, "FishStripe", "Block", 0, 0, 0.12, 0.37, 0.66, 0.14, "#ffffff", "SmoothPlastic")
		end
		Kit.box(out, "FishEye", "Ball", 0, 0.1, 0.38, 0.38, 0.1, 0.1, "#111111", "SmoothPlastic")
	end
	for _, p in out do
		p.lod = "both"
	end
	return out
end

return IslandFolk
