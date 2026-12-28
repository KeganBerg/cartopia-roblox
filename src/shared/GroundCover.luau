--!strict
-- The close-up ground cover out in the countryside and the farmland: grass clumps, weeds,
-- wildflowers, sunflowers, ferns, mushrooms, stones, mossy boulders, fallen logs, and reeds round
-- the lake, so the land isn't bare grass between the trees. Plain arithmetic (no Roblox calls), so
-- the tests and preview tools can use it; client/Farmland draws it only right round the player
-- (a small radius, fewer on low graphics settings): pieces in shared/FarmProps' shape, all "near",
-- in the world's frame (u = x, v = z, y the ground's height), nothing to bump into but boulders
-- and logs.
--
-- What grows follows the ground: grass and flowers on grass, stones on rock and bare ground,
-- reeds on the lake's sandy shore, nothing on crops, ploughed rows, roads, yards or downtown; in
-- winter only dry tufts, stones and boulders, frosted.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Land = shared("Landscape")
local RoadClear = shared("RoadClear")

local GroundCover = {}

GroundCover.CELL = 100

type Piece = { [string]: any }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local HALF_PI = math.pi / 2
local FLOWERS = { "#f06292", "#ffd54f", "#ba68c8", "#ffffff", "#ff8a65", "#64b5f6" }
local GRASS = { summer = { "#8dbf4e", "#9ccc5a", "#7cae45" }, spring = { "#94cc55", "#a5d863", "#86bd4a" }, fall = { "#b0a650", "#bfa85a", "#98a048" }, winter = { "#cfc49c", "#d9cfaa", "#bfb48d" } }

-- What the ground is at (x, z), for what may grow there: its height and Landscape material, or nil
-- where nothing goes (roads and their verges, yards, downtown, water, past the world's edge).
local function ground(x: number, z: number, season: string?, clear: number): (number?, string?)
	local m = math.max(math.abs(x), math.abs(z))
	if m < Land.INNER + 40 or m > Land.REACH - 30 or Land.cityDistance(x, z) < 20 or Land.underBridge(x, z) or Land.inRock(x, z, 4) then
		return nil, nil
	end
	if RoadClear.blocked(x, z, clear + 2) then
		return nil, nil
	end
	local s = Land.sample(x, z)
	if (s.yard or 1000) < 6 + clear then
		return nil, nil
	end
	if m > Land.REACH - Land.RIM and Land.camp(x, z) < 4 + clear then
		return nil, nil
	end
	if m > Land.COUNTRY and Land.campTrack(x, z) < Land.TRACK_HALF + 1 + clear then
		return nil, nil
	end
	if s.lake < 1 and s.h < Land.WATER then
		return nil, nil
	end
	local dx = Land.sample(x + 3, z).h - s.h
	local dz = Land.sample(x, z + 3).h - s.h
	local slope = math.sqrt(dx * dx + dz * dz) / 3
	return s.h, Land.material(x, z, s, slope, season)
end

-- The pieces round one cell (ix, iz): CELL studs square from ix * CELL, iz * CELL.
function GroundCover.cell(ix: number, iz: number, season: string?): { Piece }
	local out: { Piece } = {}
	local C = GroundCover.CELL
	local x0, z0 = ix * C, iz * C
	local mid = math.max(math.abs(x0 + C / 2), math.abs(z0 + C / 2))
	if mid < Land.INNER - C or mid > Land.REACH + C then
		return out
	end
	local seed = ix * 92821 + iz * 68917 + 7
	local winter = season == "winter"
	local greens = GRASS[season or "summer"] or GRASS.summer
	local function spot(k: number): (number, number)
		return x0 + hash(seed, k) * C, z0 + hash(seed, k + 5000) * C
	end
	local function add(p: Piece)
		p.lod = "near"
		table.insert(out, p)
	end
	-- Grass clumps: BLADES thin tapering blades (wedges, their tips pointed) fanning out from a point,
	-- each leaning out a little its own way, in two shades. (Three flat slabs read as shards.)
	local BLADES = 5
	local function clump(x: number, y: number, z: number, k: number, colour: string, tall: number, dry: boolean)
		local turn = hash(seed, k + 100) * math.pi * 2
		for b = 1, BLADES do
			local a = turn + b * (math.pi * 2 / BLADES) + (hash(seed, k * 8 + b + 150) - 0.5) * 0.9
			local h = tall * (0.65 + 0.35 * hash(seed, k * 8 + b + 170))
			local lean = 0.3 + 0.35 * hash(seed, k * 8 + b + 190)
			-- (A wedge's tip is at the top of its +Z edge; tilted toward its -Z, turned so that leans
			-- out along a, its foot at the clump's point and a hair under the ground.)
			local ry = a - HALF_PI
			local up = { math.sin(-lean) * math.sin(ry), math.cos(lean), math.sin(-lean) * math.cos(ry) }
			local foot = 0.25
			add({
				n = "Blade",
				s = "Wedge",
				u = x + math.cos(a) * 0.15 + up[1] * (h / 2 - foot),
				y = y + up[2] * (h / 2 - foot),
				v = z - math.sin(a) * 0.15 + up[3] * (h / 2 - foot),
				w = 0.12,
				h = h,
				d = 0.5,
				ry = ry,
				rx = -lean,
				c = if b % 2 == 0 then colour else (if dry then "#a99b6e" else "#6f9a3c"),
				m = "Grass",
			})
		end
	end
	-- Where this cell's boulder will lie (4. below), if it has one: the clumps keep out of it.
	local bx, bz, br = 0, 0, -1
	if hash(seed, 800) < 0.4 then
		bx, bz = spot(801)
		br = (5 + 5 * hash(seed, 802)) * 0.8
	end
	local function clearOfBoulder(x: number, z: number): boolean
		return (x - bx) ^ 2 + (z - bz) ^ 2 > (br + 1) ^ 2
	end
	-- 1. Grass clumps and weeds on grass (dry, frosted tufts in winter).
	for k = 1, 14 do
		local x, z = spot(k)
		local y, m = ground(x, z, season, 1)
		if y and (m == "Grass" or m == "Ground" or (winter and m == "Snow")) and clearOfBoulder(x, z) then
			local colour = greens[1 + math.floor(hash(seed, k + 200) * #greens)]
			-- (Winter's dry tufts are shorter, poking up out of the snow.)
			clump(x, y, z, k, colour, (1.6 + 1.4 * hash(seed, k + 300)) * (if winter then 0.75 else 1), winter or season == "fall")
		end
	end
	for k = 1, 3 do
		local x, z = spot(30 + k)
		local y, m = ground(x, z, season, 1)
		if y and m == "Grass" and not winter then
			-- A weed: two tall stalks with seed heads.
			for b = 0, 1 do
				local du = (b - 0.5) * 0.8
				local tall = 2.2 + hash(seed, 400 + k * 2 + b) * 1.2
				add({ n = "Stalk", s = "Block", u = x + du, y = y + tall / 2, v = z, w = 0.2, h = tall, d = 0.2, rz = (b - 0.5) * 0.25, c = greens[3], m = "Grass" })
			end
			add({ n = "WeedLeaves", s = "Ball", u = x, y = y + 0.5, v = z, w = 1.8, h = 1.8, d = 1.8, c = greens[3], m = "Grass" })
			add({ n = "Seeds", s = "Ball", u = x, y = y + 3.3, v = z, w = 0.6, h = 0.6, d = 0.6, c = if season == "fall" then "#b08a52" else "#d8d0b0", m = "Fabric" })
		end
	end
	-- 2. Wildflowers in little patches (spring and summer the most).
	local flowers = if winter then 0 elseif season == "fall" then 1 else 3
	for k = 1, flowers do
		local x, z = spot(40 + k)
		local y, m = ground(x, z, season, 2)
		if y and m == "Grass" then
			add({ n = "Leaves", s = "Ball", u = x, y = y + 0.3, v = z, w = 2.2, h = 2.2, d = 2.2, c = greens[3], m = "Grass" })
			for f = 1, 3 do
				local a = hash(seed, 500 + k * 4 + f) * math.pi * 2
				local colour = FLOWERS[1 + math.floor(hash(seed, 520 + k) * #FLOWERS)]
				add({ n = "Flower", s = "Ball", u = x + math.cos(a) * 1.1, y = y + 1.3, v = z + math.sin(a) * 1.1, w = 0.8, h = 0.8, d = 0.8, c = colour, m = "SmoothPlastic" })
			end
		end
	end
	-- 3. A patch of sunflowers now and then (summer and early autumn), facing the morning sun.
	if (season == "summer" or season == "fall") and hash(seed, 600) < 0.18 then
		local cx, cz = spot(601)
		for f = 1, 6 do
			local x, z = cx + (f % 3) * 3.2 + hash(seed, 610 + f), cz + math.floor((f - 1) / 3) * 3.4 + hash(seed, 620 + f)
			local y, m = ground(x, z, season, 3)
			if y and m == "Grass" then
				local tall = 6 + 2 * hash(seed, 630 + f)
				add({ n = "Stem", s = "Cylinder", u = x, y = y + tall / 2, v = z, w = tall, h = 0.35, d = 0.35, rz = HALF_PI, c = "#4f7a2a", m = "Grass" })
				-- The head: a yellow disc with a brown middle, tipped to face +x (east).
				add({ n = "Petals", s = "Cylinder", u = x + 0.2, y = y + tall, v = z, w = 0.3, h = 2.8, d = 2.8, rz = 0.35, c = if season == "fall" then "#e0a820" else "#ffcc1f", m = "SmoothPlastic" })
				add({ n = "Middle", s = "Cylinder", u = x + 0.35, y = y + tall, v = z, w = 0.35, h = 1.3, d = 1.3, rz = 0.35, c = "#5d3a1a", m = "SmoothPlastic" })
			end
		end
	end
	-- 4. Stones on bare ground and rock, and now and then a mossy boulder (solid).
	for k = 1, 4 do
		local x, z = spot(700 + k)
		local y, m = ground(x, z, season, 1)
		-- (In winter most lie under the snow: only the odd one on a bare bank or by the road.)
		if y and m ~= "Sand" and not (winter and m == "Snow" and k > 1) and clearOfBoulder(x, z) then
			-- A rounded stone half sunk in the ground (a box read as a dropped brick).
			local size = 0.8 + 1.4 * hash(seed, 720 + k)
			add({ n = "Stone", s = "Egg", u = x, y = y + size * 0.1, v = z, w = size * 1.3, h = size * 0.7, d = size, ry = hash(seed, 730 + k) * math.pi, rz = (hash(seed, 740 + k) - 0.5) * 0.3, c = if hash(seed, 750 + k) < 0.5 then "#8f8a84" else "#a39d94", m = "Slate" })
		end
	end
	if hash(seed, 800) < 0.4 then
		local x, z = spot(801)
		local y, m = ground(x, z, season, 6)
		if y and m ~= "Sand" then
			local size = 5 + 5 * hash(seed, 802)
			local turn = hash(seed, 803) * math.pi
			local tilt = (hash(seed, 804) - 0.5) * 0.3
			-- Bedded on the lowest ground under it, so no edge stands clear of a slope.
			local low = y :: number
			for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				low = math.min(low, Land.sample(x + o[1] * size * 0.6, z + o[2] * size * 0.6).h)
			end
			-- Craggy, as the countryside's boulders (FarmProps): two near-cubes tipped well over
			-- and half sunk, moss (snow in winter) lying over the top that their corners poke through.
			add({ n = "Boulder", s = "Block", u = x, y = low + size * 0.12, v = z, w = size, h = size * 0.85, d = size * 0.9, ry = turn, rz = 0.6 + tilt, rx = 0.5 - tilt, c = "#8a8580", m = "Slate", solid = true })
			add({ n = "Boulder", s = "Block", u = x + math.cos(turn) * size * 0.45, y = low + size * 0.02, v = z - math.sin(turn) * size * 0.45, w = size * 0.7, h = size * 0.65, d = size * 0.65, ry = turn + 0.9, rz = -0.55, rx = 0.7, c = "#9b958c", m = "Slate", solid = true })
			add({ n = "Moss", s = "Egg", u = x, y = low + size * 0.5, v = z, w = size * 0.95, h = size * 0.3, d = size * 0.88, ry = turn, c = if winter then "#eef2f5" else "#5f7f35", m = if winter then "Snow" else "Grass" })
		end
	end
	-- 5. Where the land is wooded (the south's forest, glades round the countryside, the farmland's
	-- knolls): ferns, a cluster
	-- of mushrooms, now and then a fallen log.
	local mx, mz = x0 + C / 2, z0 + C / 2
	local inBand = mid < Land.COUNTRY
	local wooded = Land.knoll(mx, mz) > 0.35 or (inBand and (mz > math.abs(mx) or hash(seed, 970) < 0.35))
	if wooded and not winter then
		for k = 1, 2 do
			local x, z = spot(900 + k)
			local y, m = ground(x, z, season, 1)
			if y and m == "Grass" then
				for b = 0, 2 do
					local a = hash(seed, 910 + k) * math.pi + b * (math.pi * 2 / 3)
					add({ n = "Frond", s = "Wedge", u = x + math.cos(a) * 1.1, y = y + 0.7, v = z - math.sin(a) * 1.1, w = 0.9, h = 1.4, d = 2.6, ry = a + HALF_PI, c = "#3f7a32", m = "Grass" })
				end
			end
		end
		if hash(seed, 950) < 0.45 then
			local x, z = spot(951)
			local y, m = ground(x, z, season, 1)
			if y and m == "Grass" then
				for b = 0, 2 do
					local u, v = x + (b - 1) * 1.1, z + hash(seed, 960 + b) * 1.2
					add({ n = "Stalk", s = "Cylinder", u = u, y = y + 0.5, v = v, w = 1, h = 0.4, d = 0.4, rz = HALF_PI, c = "#f2eee4", m = "SmoothPlastic" })
					add({ n = "Cap", s = "Ball", u = u, y = y + 1.1, v = v, w = 1.1, h = 1.1, d = 1.1, c = if b == 1 then "#c62828" else "#a1683a", m = "SmoothPlastic" })
				end
			end
		end
	end
	if wooded and hash(seed, 980) < 0.3 then
		local x, z = spot(981)
		local y = ground(x, z, season, 8)
		if y then
			local turn = hash(seed, 982) * math.pi
			-- Lying along the slope, each end on the ground (it floated at one end on a slope).
			local ex, ez = math.cos(turn) * 5.5, -math.sin(turn) * 5.5
			local ya = math.min(y :: number, Land.sample(x + ex, z + ez).h)
			local yb = math.min(y :: number, Land.sample(x - ex, z - ez).h)
			local tilt = math.atan2(ya - yb, 11)
			local mid = (ya + yb) / 2 + 0.8
			add({ n = "Log", s = "Cylinder", u = x, y = mid, v = z, w = 12, h = 2.2, d = 2.2, ry = turn, rz = tilt, c = "#7a5f48", m = "Wood", solid = true })
			if winter then
				local side = -math.sin(tilt) * 1.1
				add({ n = "Snow", s = "Block", u = x + side * math.cos(turn), y = mid + math.cos(tilt) * 1.1, v = z - side * math.sin(turn), w = 11, h = 0.3, d = 1.4, ry = turn, rz = tilt, c = "#eef2f5", m = "Snow" })
			end
		end
	end
	-- 7. Winter: wind-blown drifts (low mounds of the same snow, so the white land isn't one smooth
	-- sheet up close) and now and then a frozen puddle in a level hollow, dry reeds at its edge.
	if winter then
		for k = 1, 3 do
			local x, z = spot(1100 + k)
			local y = ground(x, z, season, 6)
			if y and clearOfBoulder(x, z) then
				local len = 7 + 7 * hash(seed, 1110 + k)
				local tall = 0.9 + 0.8 * hash(seed, 1120 + k)
				local turn = hash(seed, 1130 + k) * math.pi
				-- (Its ends on the ground on a slope: bedded at the lower of its two ends.)
				local ex, ez = math.cos(turn) * len * 0.45, -math.sin(turn) * len * 0.45
				local low = math.min(y :: number, Land.sample(x + ex, z + ez).h, Land.sample(x - ex, z - ez).h)
				add({ n = "Drift", s = "Egg", u = x, y = low + tall * 0.2, v = z, w = len, h = tall, d = len * (0.35 + 0.15 * hash(seed, 1140 + k)), ry = turn, c = "#f4f7fa", m = "Snow" })
			end
		end
		if hash(seed, 1150) < 0.22 then
			local x, z = spot(1151)
			local y = ground(x, z, season, 8)
			local r = 3 + 3 * hash(seed, 1152)
			if y and clearOfBoulder(x, z) then
				-- Level enough under the whole pond (its rim no more than a few tenths off).
				local lo, hi = y :: number, y :: number
				for a = 0, 5 do
					local t = a / 6 * math.pi * 2
					local h = Land.sample(x + math.cos(t) * r, z + math.sin(t) * r).h
					lo, hi = math.min(lo, h), math.max(hi, h)
				end
				if hi - lo < 0.25 then
					add({ n = "Ice", s = "Cylinder", u = x, y = hi + 0.06, v = z, w = 0.12, h = r * 2, d = r * 2 * 0.8, rz = HALF_PI, ry = hash(seed, 1153) * math.pi, c = "#bfe2f0", m = "Ice" })
					for b = 0, 2 do
						local t = hash(seed, 1160 + b) * math.pi * 2
						local u, v = x + math.cos(t) * (r * 0.85), z + math.sin(t) * (r * 0.75)
						local gy = Land.sample(u, v).h
						add({ n = "DryReed", s = "Block", u = u, y = gy + 1.1, v = v, w = 0.18, h = 2.4, d = 0.18, rz = (b - 1) * 0.2, c = "#a99b6e", m = "Grass" })
					end
				end
			end
		end
	end
	-- 6. Reeds and cattails along the lake's shore.
	for k = 1, 5 do
		local x, z = spot(1000 + k)
		local q = Land.lakeQ(x, z)
		if q > 0.92 and q < 1.12 and not winter then
			local s = Land.sample(x, z)
			local base = math.max(s.h, Land.WATER - 0.2)
			for b = 0, 2 do
				local tall = 4 + 2 * hash(seed, 1010 + k * 3 + b)
				local u = x + (b - 1) * 0.7
				add({ n = "Reed", s = "Block", u = u, y = base + tall / 2, v = z, w = 0.25, h = tall, d = 0.25, rz = (b - 1) * 0.15, c = "#6f8a3a", m = "Grass" })
				if b == 1 then
					add({ n = "Cattail", s = "Cylinder", u = u, y = base + tall - 0.3, v = z, w = 1.4, h = 0.6, d = 0.6, rz = HALF_PI, c = "#6b4423", m = "Fabric" })
				end
			end
		end
	end
	return out
end

return GroundCover
