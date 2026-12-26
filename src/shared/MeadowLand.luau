--!strict
--!native
-- The open meadow inside the last ring road (round every town, on a town's unbought land, and
-- round the hub's square), so it isn't one dead-flat sheet (Kegan, 2026-12-18: "make it less
-- boring"; he picked rolling ground, a real snow surface and footpaths with things along them):
--   - gentle rolling ground: long wind-blown drifts and soft rises, a few studs high at most;
--   - its surface: crisp snow in winter, with frosted grass and bare earth showing through in
--     patches and small frozen puddles in the hollows (grass with earth patches the rest of the year);
--   - packed-snow footpaths (earth paths out of winter) looping round every town and the hub's
--     square, with short paths out to the world's roads;
--   - things along the paths and dotted about: benches, split-rail fences, snowmen, sleds and
--     snow-capped rocks (client/MeadowProps draws them round the player).
--
-- server/MeadowGround lays the ground as Terrain over every flat "Meadow" part (server/World's and
-- server/TownView's), so it comes and goes with them (a plot bought or claimed loses its meadow).
-- The flat parts stay underneath: Roblox doesn't draw Terrain past the streaming radius, and from
-- that far the flat snow-coloured parts read the same (client/SeasonLook).
--
-- Plain arithmetic (no Roblox calls), so the tests can check it. Heights here are studs over the
-- meadow parts' top (MEADOW_TOP), and x, z are world studs.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local RoadClear = shared("RoadClear")
local TownLink = shared("TownLink")
local TownSquare = shared("TownSquare")
local StuntPark = shared("StuntPark")
local Baked = shared("Baked")

local MeadowLand = {}

MeadowLand.MEADOW_TOP = -0.9 -- server/World GROUND_TOP, server/TownView MEADOW_TOP
local PITCH = RoadClear.PITCH
local RINGS = RoadClear.RINGS
-- Nothing is laid past this (the last ring road's inner kerb is at 2.5 * PITCH - 25): the
-- countryside's own Terrain (server/Landscape) starts at its outer kerb.
MeadowLand.REACH = (RINGS + 0.5) * PITCH - RoadClear.ROAD_W / 2 - RoadClear.KERB

-- Surface heights over MEADOW_TOP.
local SNOW = 1.1 -- the snow's own depth on open ground (winter)
-- (The other seasons' ground, as deep as the snow: at 0.45 the flat parts under it came through
-- in big flat pools of another green, Studio 2026-12-26.)
local GRASS = 1.1
local EARTH = 0.7 -- bare earth
local ICE = 0.3 -- a frozen puddle, a little under the snow round it
local PATH = { winter = 0.4, other = 0.4 } -- the trodden path, below the snow beside it
MeadowLand.SINK = -1.6 -- at the meadow's edges the ground runs down under the flat parts
MeadowLand.PATH_HALF = 4.5 -- half a path's width

-- Smooth 0..1 between a and b.
local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
MeadowLand.smooth = smooth

local function hash(a: number, b: number, seed: number): number
	local n = bit32.bxor((a * 73856093 + seed * 83492791) % 4294967296, (b * 19349663) % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end
MeadowLand.hash = hash

-- Smooth value noise, 0..1, cells one unit across.
local function noise(x: number, z: number, seed: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	local ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	local a, b = hash(ix, iz, seed), hash(ix + 1, iz, seed)
	local c, d = hash(ix, iz + 1, seed), hash(ix + 1, iz + 1, seed)
	local ab = a + (b - a) * ux
	local cd = c + (d - c) * ux
	return ab + (cd - ab) * uz
end
MeadowLand.noise = noise

-- The wind that piled the drifts: they run long along it.
local WIND_C, WIND_S = math.cos(0.6), math.sin(0.6)

-- The rolling ground's own rise at (x, z) (studs, 0 on flat ground): drifts and soft hummocks.
function MeadowLand.rise(x: number, z: number): number
	local u, v = x * WIND_C + z * WIND_S, -x * WIND_S + z * WIND_C
	local n = noise(u / 160, v / 84, 11) * 0.7 + noise(u / 80, v / 44, 12) * 0.3
	local shape = smooth(0.38, 0.86, n)
	local amp = 1.4 + 2.8 * noise(x / 420, z / 420, 13)
	return amp * shape
end

-- ---- Paths -----------------------------------------------------------------------------------
-- Polylines of {x, z} points, about STEP studs apart.
local STEP = 8
export type Path = { { number } }
local PATHS: { Path } = {}
MeadowLand.PATHS = PATHS
-- Which paths are the short ones out to a road (the rest are loops).
local SPOKES: { [Path]: boolean } = {}
MeadowLand.SPOKES = SPOKES

-- A rounded square round (cx, cz), half-size h, corner radius r, wobbling sideways, as one loop.
local function loop(cx: number, cz: number, h: number, r: number, seed: number): Path
	local pts: Path = {}
	local straight = 2 * (h - r)
	local per = 4 * straight + 2 * math.pi * r
	local n = math.floor(per / STEP)
	for k = 0, n do
		local s = k / n * per
		-- Walk the square: each side is a straight then a quarter circle.
		local side = math.floor(s / (straight + math.pi * r / 2)) % 4
		local t = s - side * (straight + math.pi * r / 2)
		local lx, lz, nx, nz
		if t < straight then
			lx, lz, nx, nz = -h + r + t, -h, 0, -1
		else
			local a = (t - straight) / r - math.pi / 2
			lx, lz = (h - r) + math.cos(a) * r, (-h + r) + math.sin(a) * r
			nx, nz = math.cos(a), math.sin(a)
		end
		-- Turn the first side's frame round to this side.
		for _ = 1, side do
			lx, lz, nx, nz = -lz, lx, -nz, nx
		end
		local w = 15 * math.sin(s / 97 + seed) + 6 * math.sin(s / 41 + seed * 2.3)
		table.insert(pts, { cx + lx + nx * w, cz + lz + nz * w })
	end
	return pts
end

-- A path from (x0, z0) out along (dx, dz) for len studs, bending gently.
local function spoke(x0: number, z0: number, dx: number, dz: number, len: number, seed: number): Path
	local pts: Path = {}
	local n = math.floor(len / STEP)
	for k = 0, n do
		local s = k / n * len
		local w = 10 * math.sin(s / 53 + seed) * smooth(0, 40, s)
		table.insert(pts, { x0 + dx * s - dz * w, z0 + dz * s + dx * w })
	end
	return pts
end

-- Every plot's town: a loop round its land, and a path out to the world's road on each side
-- (off its town square and spur road).
local TRAIL = 470 -- the loop's half-size round a town (a town's land reaches 560 at most)
local HUB_TRAIL = 430 -- and round the hub's square
do
	local plot = 0
	for ring = 1, RINGS do
		for gx = -ring, ring do
			for gz = -ring, ring do
				if math.max(math.abs(gx), math.abs(gz)) ~= ring then
					continue
				end
				plot += 1
				-- (Not round the spare cells by the hub: they hold the hub's own places now.)
				if TownSquare.spare(gx, gz) then
					continue
				end
				local cx, cz = gx * PITCH, gz * PITCH
				table.insert(PATHS, loop(cx, cz, TRAIL, 120, plot * 1.7))
				local sx0, sx1, sz0, sz1 = TownSquare.rectXZ(cx, cz)
				local lx0, lx1, lz0, lz1 = TownLink.rectXZ(cx, cz)
				for side = 0, 3 do
					local dx, dz = if side == 0 then 1 elseif side == 2 then -1 else 0, if side == 1 then 1 elseif side == 3 then -1 else 0
					-- Along the side, away from the town square and its spur.
					for try = 0, 5 do
						local along = (hash(plot, side, 21 + try) - 0.5) * 640
						local bx, bz = cx + dx * TRAIL - dz * along, cz + dz * TRAIL + dx * along
						local clear = true
						for s = 0, 210, 10 do
							local x, z = bx + dx * s, bz + dz * s
							local margin = 24
							if x > math.min(sx0, lx0) - margin and x < math.max(sx1, lx1) + margin and z > math.min(sz0, lz0) - margin and z < math.max(sz1, lz1) + margin then
								clear = false
								break
							end
						end
						if clear then
							local sp = spoke(bx, bz, dx, dz, 210, plot + side)
							SPOKES[sp] = true
							table.insert(PATHS, sp)
							break
						end
					end
				end
			end
		end
	end
	table.insert(PATHS, loop(0, 0, HUB_TRAIL, 140, 0.4))
end

-- The paths' segments, bucketed by BUCKET-stud cells for nearest-path lookups.
local BUCKET = 64
local buckets: { [number]: { { number } } } = {}
local function bucketKey(bx: number, bz: number): number
	return (bx + 1000) * 4096 + (bz + 1000)
end
for _, p in PATHS do
	for k = 1, #p - 1 do
		local a, b = p[k], p[k + 1]
		local seg = { a[1], a[2], b[1], b[2] }
		local x0, x1 = math.min(a[1], b[1]), math.max(a[1], b[1])
		local z0, z1 = math.min(a[2], b[2]), math.max(a[2], b[2])
		for bx = math.floor(x0 / BUCKET), math.floor(x1 / BUCKET) do
			for bz = math.floor(z0 / BUCKET), math.floor(z1 / BUCKET) do
				local key = bucketKey(bx, bz)
				local list = buckets[key]
				if not list then
					list = {}
					buckets[key] = list
				end
				table.insert(list, seg)
			end
		end
	end
end

-- Distance (studs) from (x, z) to the nearest path, up to `cap` (anything farther returns cap).
function MeadowLand.pathDistance(x: number, z: number, cap: number?): number
	local far = cap or 40
	local best = far * far
	local bx0, bx1 = math.floor((x - far) / BUCKET), math.floor((x + far) / BUCKET)
	local bz0, bz1 = math.floor((z - far) / BUCKET), math.floor((z + far) / BUCKET)
	for bx = bx0, bx1 do
		for bz = bz0, bz1 do
			local list = buckets[bucketKey(bx, bz)]
			if list then
				for _, s in list do
					local ax, az, ex, ez = s[1], s[2], s[3], s[4]
					local vx, vz = ex - ax, ez - az
					local l2 = vx * vx + vz * vz
					local t = if l2 > 0 then math.clamp(((x - ax) * vx + (z - az) * vz) / l2, 0, 1) else 0
					local px, pz = ax + vx * t - x, az + vz * t - z
					local d2 = px * px + pz * pz
					if d2 < best then
						best = d2
					end
				end
			end
		end
	end
	return math.sqrt(best)
end

-- Whether (x, z) is open meadow a thing may stand on (the rest is checked on the real ground).
local function open(x: number, z: number, margin: number): boolean
	if math.max(math.abs(x), math.abs(z)) > MeadowLand.REACH - margin then
		return false
	end
	return not RoadClear.blocked(x, z, margin)
end
MeadowLand.open = open

-- ---- Fun spots -------------------------------------------------------------------------------
-- Places to play on the meadow (Kegan picked them, 2026-12-18): round every town and the hub, a
-- sledding hill you ride down (server/FunSpots hands you a sled at the top), a campfire with log
-- seats round it, and in winter a frozen pond you slide across (client/FunSpots). They sit on the
-- meadow that's always there: round a town, between its land (TOWN_LAND) and its roads, and round
-- the hub's square; never on a road, path, lane or another attraction.
--   kind "hill": (x, z) is the top of the run, where the slope starts; (fx, fz) points down it.
--   kind "pond", "fire": (x, z) is the middle.
export type Spot = { kind: string, x: number, z: number, fx: number, fz: number, i: number }
local SPOTS: { Spot } = {}
MeadowLand.SPOTS = SPOTS

MeadowLand.POND_R = 22 -- the ice's radius
MeadowLand.FIRE_R = 9 -- the trodden circle round the fire
-- The hill, along its run (a: studs down the slope from its top, b: studs across it).
local HILL = {
	H = 13, -- height over the meadow
	BACK = -46, -- the foot of its back (where you walk up)
	TOP = -14, -- the flat top runs from here to 0
	SLOPE = 80, -- the slope runs down from 0 to here
	RUN = 130, -- and the flat run-out past it, to here
	HALF = 9, -- full height this far either side of the middle
	FOOT = 26, -- and down to the meadow by here
}
MeadowLand.HILL = HILL
local TOWN_LAND = 560 -- how far a town's land reaches from its middle (server/World TOWN)

-- The hill's own height at (a, b) along/across its run.
function MeadowLand.hillRise(a: number, b: number): number
	local h
	if a < HILL.BACK or a > HILL.SLOPE then
		return 0
	elseif a < HILL.TOP then
		h = smooth(HILL.BACK, HILL.TOP, a)
	elseif a <= 0 then
		h = 1
	else
		h = 1 - smooth(0, HILL.SLOPE, a)
	end
	return HILL.H * h * (1 - smooth(HILL.HALF, HILL.FOOT, math.abs(b)))
end

-- Points over a spot's ground (with margin studs round it), for checking where it can go.
local function footprint(kind: string, x: number, z: number, fx: number, fz: number, margin: number): { { number } }
	local pts = {}
	if kind == "hill" then
		for a = HILL.BACK - margin, HILL.RUN + margin, 12 do
			for b = -(HILL.FOOT + margin), HILL.FOOT + margin, 10 do
				table.insert(pts, { x + fx * a - fz * b, z + fz * a + fx * b })
			end
		end
	else
		local r = (if kind == "pond" then MeadowLand.POND_R + 6 else MeadowLand.FIRE_R + 6) + margin
		table.insert(pts, { x, z })
		for k = 0, 11 do
			local t = k / 12 * math.pi * 2
			table.insert(pts, { x + math.cos(t) * r, z + math.sin(t) * r })
			table.insert(pts, { x + math.cos(t) * r * 0.5, z + math.sin(t) * r * 0.5 })
		end
	end
	return pts
end

-- How far a spot's ground reaches round its (x, z), for lookups.
local function reach(s: Spot): number
	return if s.kind == "hill" then HILL.RUN + 14 elseif s.kind == "pond" then MeadowLand.POND_R + 16 else MeadowLand.FIRE_R + 12
end

-- Whether (x, z) is within margin studs of a spot's ground.
local function inSpot(x: number, z: number, margin: number): boolean
	for _, s in SPOTS do
		local dx, dz = x - s.x, z - s.z
		if s.kind == "hill" then
			local a, b = dx * s.fx + dz * s.fz, -dx * s.fz + dz * s.fx
			if a > HILL.BACK - 12 - margin and a < HILL.RUN + 12 + margin and math.abs(b) < HILL.FOOT + 10 + margin then
				return true
			end
		else
			local r = reach(s) + margin
			if dx * dx + dz * dz < r * r then
				return true
			end
		end
	end
	return false
end
MeadowLand.inSpot = inSpot

local function placeSpots(): { Spot }
	local verge = PITCH / 2 - RoadClear.ROAD_W / 2 - RoadClear.KERB -- a plot's middle to its roads' kerbs
	-- Whether a spot fits at (x, z): all its ground on open meadow, off the paths and other spots;
	-- round a town, all of it in the frame between the town's land and its roads.
	local function fits(kind: string, x: number, z: number, fx: number, fz: number, cx: number, cz: number, town: boolean): boolean
		for _, q in footprint(kind, x, z, fx, fz, 4) do
			local px, pz = q[1], q[2]
			local ox, oz = math.abs(px - cx), math.abs(pz - cz)
			if town then
				if math.max(ox, oz) < TOWN_LAND + 14 or ox > verge or oz > verge then
					return false
				end
			elseif math.max(ox, oz) < RoadClear.HUB / 2 + 30 or StuntPark.inside(px, pz, 50) then
				-- (The stunt park's grandstands, back walls and signs stand round its pad, outside
				-- RoadClear's rectangle: a campfire once landed inside one.)
				return false
			end
			if not open(px, pz, 6) or MeadowLand.pathDistance(px, pz, 14) < MeadowLand.PATH_HALF + 6 or inSpot(px, pz, 14) then
				return false
			end
		end
		return true
	end
	-- Tries the places round (cx, cz) in a shuffled order (the same every time) till one fits.
	local function place(kind: string, cx: number, cz: number, town: boolean, seed: number)
		local tries = {}
		if town then
			-- Along the middle of the frame round the town, on all four sides.
			local mid = (TOWN_LAND + verge) / 2
			for side = 0, 3 do
				local nx, nz = if side == 0 then 1 elseif side == 2 then -1 else 0, if side == 1 then 1 elseif side == 3 then -1 else 0
				for t = -600, 600, 30 do
					local x, z = cx + nx * mid - nz * t, cz + nz * mid + nx * t
					-- (A hill runs along the frame, either way.)
					for _, dir in { 1, -1 } do
						table.insert(tries, { x, z, -nz * dir, nx * dir, hash(side * 100 + t, dir, seed) })
					end
				end
			end
		else
			-- Round the hub's square, nearest its footpath first (where players walk past).
			for x = -640, 640, 30 do
				for z = -640, 640, 30 do
					for d = 0, 3 do
						local fx, fz = if d == 0 then 1 elseif d == 2 then -1 else 0, if d == 1 then 1 elseif d == 3 then -1 else 0
						local r = math.max(math.abs(x), math.abs(z))
						table.insert(tries, { x, z, fx, fz, math.abs(r - HUB_TRAIL) / 300 + hash(x, z * 4 + d, seed) * 0.4 })
					end
				end
			end
		end
		table.sort(tries, function(p, q)
			return p[5] < q[5]
		end)
		for _, t in tries do
			if fits(kind, t[1], t[2], t[3], t[4], cx, cz, town) then
				table.insert(SPOTS, { kind = kind, x = t[1], z = t[2], fx = t[3], fz = t[4], i = #SPOTS + 1 })
				return
			end
		end
	end
	local plot = 0
	for ring = 1, RINGS do
		for gx = -ring, ring do
			for gz = -ring, ring do
				if math.max(math.abs(gx), math.abs(gz)) ~= ring then
					continue
				end
				plot += 1
				-- (None in the Hub Circuit's cell: the circuit takes all of it, shared/HubCircuit.)
				if shared("HubCircuit").covers(gx * PITCH, gz * PITCH) then
					continue
				end
				for k, kind in { "hill", "pond", "fire" } do
					place(kind, gx * PITCH, gz * PITCH, true, plot * 7 + k)
				end
			end
		end
	end
	for k, kind in { "hill", "pond", "fire" } do
		place(kind, 0, 0, false, 900 + k)
	end
	return SPOTS
end
-- (Worked out when the game is published: shared/Baked. Placing one looks at those before it in
-- SPOTS, so making them fills it.)
do
	local spots = Baked.get("meadowspots", placeSpots) :: { Spot }
	if spots ~= SPOTS then
		table.move(spots, 1, #spots, 1, SPOTS)
	end
end

-- The spots by BUCKET-stud cell, for the surface's lookups.
local spotBuckets: { [number]: { Spot } } = {}
for _, s in SPOTS do
	local r = reach(s)
	for bx = math.floor((s.x - r) / BUCKET), math.floor((s.x + r) / BUCKET) do
		for bz = math.floor((s.z - r) / BUCKET), math.floor((s.z + r) / BUCKET) do
			local key = bucketKey(bx, bz)
			local list = spotBuckets[key]
			if not list then
				list = {}
				spotBuckets[key] = list
			end
			table.insert(list, s)
		end
	end
end

-- The spots whose ground may reach (x, z).
function MeadowLand.spotsNear(x: number, z: number): { Spot }
	return spotBuckets[bucketKey(math.floor(x / BUCKET), math.floor(z / BUCKET))] or {}
end

-- The pond's ice, a hill's packed run, the fire's trodden circle: the ground at (x, z) as the
-- spots there shape it (top and mat as the open meadow's before).
local function shapeSpots(x: number, z: number, winter: boolean, top: number, mat: string): (number, string)
	for _, s in MeadowLand.spotsNear(x, z) do
		local dx, dz = x - s.x, z - s.z
		if s.kind == "hill" then
			local a, b = dx * s.fx + dz * s.fz, -dx * s.fz + dz * s.fx
			-- Smoothed flat under it (no drifts or patches), then the hill on that.
			local w = (1 - smooth(HILL.FOOT, HILL.FOOT + 10, math.abs(b))) * smooth(HILL.BACK - 12, HILL.BACK, a) * (1 - smooth(HILL.RUN, HILL.RUN + 12, a))
			if w > 0 then
				local base = (if winter then SNOW else GRASS) + (noise(x / 26, z / 26, 14) - 0.5) * 0.15
				top = top + (base - top) * w
				top += MeadowLand.hillRise(a, b)
				if w > 0.5 then
					mat = if winter then "Snow" else "Grass"
					-- The sleds' run, packed down the middle from the top to the end of the run-out.
					if winter and math.abs(b) < 3 and a > HILL.TOP and a < HILL.RUN - 6 then
						mat = "Path"
					end
				end
				if winter then
					top -= 0.25 * (1 - smooth(2.5, 4.5, math.abs(b))) * smooth(HILL.TOP, HILL.TOP + 6, a) * (1 - smooth(HILL.RUN - 12, HILL.RUN - 4, a))
				end
			end
		else
			local d = math.sqrt(dx * dx + dz * dz)
			if s.kind == "pond" and winter then
				local R = MeadowLand.POND_R
				-- Level ice, a soft bank of snow round it, easing out into the meadow.
				top = ICE + (top - ICE) * smooth(R, R + 14, d)
				top += 0.9 * smooth(R, R + 3, d) * (1 - smooth(R + 4, R + 11, d))
				if d < R then
					mat = "Pond" -- (its own ice: server/MeadowGround colours it clearer than a puddle's)
				elseif d < R + 8 then
					mat = "Snow"
				end
			elseif s.kind == "fire" then
				local R = MeadowLand.FIRE_R
				local flat = if winter then PATH.winter + 0.1 else EARTH
				top = flat + (top - flat) * smooth(R, R + 10, d)
				if d < 3.4 then
					mat = "Earth"
				elseif d < R then
					mat = if winter then "Path" else "Earth"
				elseif d < R + 4 and (mat == "Ice" or mat == "Earth") then
					mat = if winter then "Snow" else "Grass"
				end
			end
		end
	end
	return top, mat
end

-- The spots this season has (no pond out of winter: there's no ice to slide on).
function MeadowLand.spots(season: string?): { Spot }
	local out = {}
	for _, s in SPOTS do
		if s.kind ~= "pond" or season == "winter" then
			table.insert(out, s)
		end
	end
	return out
end

-- The ground's height (studs over MEADOW_TOP) at (x, z) on open meadow, well away from its edges
-- (server/FunSpots stands the spots' things on it).
function MeadowLand.groundTop(x: number, z: number, season: string?): number
	return (MeadowLand.surface(x, z, season, 99, 99))
end
-- ---- The surface ----------------------------------------------------------------------------
-- The ground's top (studs over MEADOW_TOP) and its material ("Snow", "Grass", "Earth", "Ice",
-- "Path") at (x, z). edge: studs to the meadow's nearest edge (a road, a town's own land, a hole);
-- cap: studs to the nearest thing standing on the meadow (no drift piles up against it).
function MeadowLand.surface(x: number, z: number, season: string?, edge: number, cap: number): (number, string)
	local winter = season == "winter"
	local dp = MeadowLand.pathDistance(x, z, 30)
	local W = MeadowLand.PATH_HALF
	local rise = MeadowLand.rise(x, z) * smooth(W + 2, W + 24, dp) * smooth(8, 30, edge) * smooth(3, 16, cap)
	local top, mat
	-- Fine ripples, so even the flat snow isn't a table top.
	local ripple = (noise(x / 26, z / 26, 14) - 0.5) * 0.5
	if winter then
		top, mat = SNOW + rise + ripple, "Snow"
		local g = (noise((x * 0.8 - z * 0.6) / 46, (z * 0.8 + x * 0.6) / 46, 15) + noise((x * 0.6 + z * 0.8) / 40, (z * 0.6 - x * 0.8) / 40, 20)) * 0.42 + noise(x / 17, z / 17, 16) * 0.16
		local bare = noise(x / 23, z / 23, 17)
		-- (Two turned copies of the noise averaged: one alone peaks in square blobs, which showed as
		-- a hard-cornered puddle from above.)
		local wet = (noise((x * 0.8 + z * 0.6) / 38, (z * 0.8 - x * 0.6) / 38, 18) + noise((x * 0.6 - z * 0.8) / 31, (z * 0.6 + x * 0.8) / 31, 19)) * 0.5
		-- Grass showing through here and there where the snow has thinned (on the low ground, not
		-- drifts), and a few frozen puddles in hollows. Each eases in over a few studs (no step in the
		-- ground where one starts). Kept few and broad: from the town view on a phone, lots of small
		-- grass and bare-earth patches read as choppy blotches over the snow (Kegan, 2026-12-26:
		-- "seamless", "pristine"), so no bare earth in winter, only the fire circles' own.
		-- (And no grass now either: olive blots all over the white in the town view, 2026-12-26.)
		local gw = 0 * g
		local ew = 0 * bare
		local iw = smooth(0.84, 0.88, wet) * (1 - smooth(0.08, 0.25, rise)) * smooth(W + 4, W + 10, dp) * (1 - gw)
		local grass = GRASS + rise * 0.5 + ripple * 0.4
		local earth = EARTH + ripple * 0.3
		top = top + (grass - top) * gw
		top = top + (earth - top) * ew
		top = top + (ICE - top) * iw
		if ew > 0.5 then
			mat = "Earth"
		elseif gw > 0.5 then
			mat = "Grass"
		elseif iw > 0.5 then
			mat = "Ice"
		end
	else
		top, mat = GRASS + rise + ripple * 0.6, "Grass"
		-- (A few broad worn patches, rounded: many small square ones read as choppy specks from the
		-- town view, Kegan 2026-12-26.)
		local e = (noise((x * 0.8 - z * 0.6) / 44, (z * 0.8 + x * 0.6) / 44, 17) + noise((x * 0.6 + z * 0.8) / 37, (z * 0.6 - x * 0.8) / 37, 21)) * 0.5
		local ew = smooth(0.74, 0.79, e) * (1 - smooth(0.25, 0.6, rise))
		top = top + (EARTH + ripple * 0.3 - top) * ew
		if ew > 0.5 then
			mat = "Earth"
		end
	end
	-- The path: trodden flat, a little under the ground beside it, easing up to it.
	local path = if winter then PATH.winter else PATH.other
	if dp < W then
		top, mat = path, "Path"
	elseif dp < W + 8 then
		top = path + (top - path) * smooth(W, W + 8, dp)
	end
	top, mat = shapeSpots(x, z, winter, top, mat)
	-- Down under the flat parts at the meadow's edge.
	-- (Right at the edge: over 14 studs, a flat strip of the parts under it showed in another shade
	-- all along every fence, Studio 2026-12-26.)
	top = MeadowLand.SINK + (top - MeadowLand.SINK) * smooth(0, 4, edge)
	return top, mat
end

-- ---- What stands on it ------------------------------------------------------------------------
-- Things along the paths and dotted about (client/MeadowProps draws them): kind, x, z, the way it
-- faces (ry), a 0..1 roll for its own variety, and for a fence, its run's direction (fx, fz) and
-- length. Worked out per CELL-stud square, so a screen only asks for the squares round it.
MeadowLand.CELL = 120
export type Prop = { kind: string, x: number, z: number, ry: number, pick: number, fx: number?, fz: number?, len: number? }

local WINTER_KINDS = { "bench", "snowman", "fence", "sled", "rocks", "bench", "fence", "snowman" }
local STOP = 75 -- studs of path between things along it


-- Along each path, every STOP studs, alternately left and right of it.
local stops: { [number]: { Prop } } = {}
local function addStop(p: Prop)
	local key = bucketKey(math.floor(p.x / MeadowLand.CELL), math.floor(p.z / MeadowLand.CELL))
	local list = stops[key]
	if not list then
		list = {}
		stops[key] = list
	end
	table.insert(list, p)
end
for pi, p in PATHS do
	local walked, nextAt, count = 0, 40 + hash(pi, 0, 31) * 40, 0
	for k = 1, #p - 1 do
		local a, b = p[k], p[k + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		if len < 0.01 then
			continue
		end
		local ux, uz = dx / len, dz / len
		while walked + len >= nextAt do
			local t = (nextAt - walked) / len
			local x, z = a[1] + dx * t, a[2] + dz * t
			count += 1
			local roll = hash(pi, count, 32)
			local side = if count % 2 == 0 then 1 else -1
			-- (The path's left is (-uz, ux).)
			local ox, oz = -uz * side, ux * side
			local kindIndex = math.floor(hash(pi, count, 33) * #WINTER_KINDS) + 1
			local kind = WINTER_KINDS[kindIndex]
			local off = if kind == "fence" or kind == "bench" then MeadowLand.PATH_HALF + 5.5 else MeadowLand.PATH_HALF + 9 + roll * 6
			local px, pz = x + ox * off, z + oz * off
			-- A bench faces the path; a fence runs along it; the rest face anywhere.
			local ry = if kind == "bench" then math.atan2(ox, oz) else roll * math.pi * 2
			addStop({ kind = kind, x = px, z = pz, ry = ry, pick = roll, fx = ux, fz = uz, len = if kind == "fence" then 24 + math.floor(roll * 3) * 8 else nil })
			nextAt += STOP * (0.8 + hash(pi, count, 34) * 0.5)
		end
		walked += len
	end
end

-- The things in cell (ix, iz): the path stops in it, and a rock pile, snowman or sled out in the
-- open now and then. Only spots on open meadow (off every road, path and hub attraction).
function MeadowLand.cell(ix: number, iz: number, season: string?): { Prop }
	local winter = season == "winter"
	local out: { Prop } = {}
	local here: { Prop } = stops[bucketKey(ix, iz)] or {}
	for _, p in here do
		local kind = p.kind
		if not winter then
			-- Out of winter: the snowmen and sleds are rock piles, benches and fences.
			kind = if kind == "snowman" then "rocks" elseif kind == "sled" then "bench" else kind
			if kind ~= p.kind then
				local q = table.clone(p)
				q.kind = kind
				p = q
			end
		end
		local ok = open(p.x, p.z, 8) and MeadowLand.pathDistance(p.x, p.z, 20) > MeadowLand.PATH_HALF + 3 and not inSpot(p.x, p.z, 4)
		if ok and p.kind == "fence" and p.fx and p.fz and p.len then
			-- (A fence's ends too: another path may cross near it.)
			for _, e in { -0.5, 0.5 } do
				local ex, ez = p.x + p.fx * p.len * e, p.z + p.fz * p.len * e
				ok = ok and open(ex, ez, 6) and MeadowLand.pathDistance(ex, ez, 20) > MeadowLand.PATH_HALF + 2
			end
		end
		if ok then
			table.insert(out, p)
		end
	end
	local C = MeadowLand.CELL
	for k = 1, 3 do
		local roll = hash(ix, iz, 40 + k)
		if roll < 0.5 then
			-- (Spread over the cell in thirds, so two never land on each other.)
			local x = (ix + (k - 1) / 3 + 0.05 + hash(ix, iz, 50 + k) * 0.25) * C
			local z = (iz + 0.1 + hash(ix, iz, 60 + k) * 0.8) * C
			if open(x, z, 24) and MeadowLand.pathDistance(x, z, 30) >= 24 and not inSpot(x, z, 8) then
				local pick = hash(ix, iz, 70 + k)
				local kind
				if winter then
					kind = if pick < 0.4 then "rocks" elseif pick < 0.6 then "fence" elseif pick < 0.82 then "snowman" else "sled"
				else
					kind = if pick < 0.65 then "rocks" else "fence"
				end
				local a = hash(ix, iz, 80 + k) * math.pi
				table.insert(out, { kind = kind, x = x, z = z, ry = pick * math.pi * 2, pick = pick, fx = math.cos(a), fz = math.sin(a), len = if kind == "fence" then 24 + math.floor(pick * 10) % 3 * 8 else nil })
			end
		end
	end
	return out
end

return MeadowLand
