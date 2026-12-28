--!strict
-- Samples one of the lands past the world's edges for its own map picture (tools/worldmap/
-- regions.mjs): the ground, its roads, and what stands on it seen from above.
--   luau tools/worldmap/regions.luau -a <desert | snow | island> <width> <height>
-- The picture's frame is shared/MapRegions', which client/Popups/Warp puts its pins by.

local Regions = require("../../src/shared/MapRegions") :: any
local Landscape = require("../../src/shared/Landscape") :: any
local Desert = require("../../src/shared/Desert") :: any
local Snow = require("../../src/shared/Snowcrest") :: any
local Island = require("../../src/shared/Island") :: any

local args = { ... }
local id = args[1] or "desert"
local W, H = tonumber(args[2]) or 1020, tonumber(args[3]) or 816
local region = Regions.byId[id]
local EXT = region.ext
local STEP = EXT / W -- studs a pixel

local R2 = math.sqrt(0.5)
local function toWorld(a: number, u: number): (number, number)
	return -R2 * a - R2 * u, -R2 * a + R2 * u
end
local function pix(x: number, z: number): (number, number)
	local fx, fy = Regions.point(region, x, z)
	return fx * W, fy * H
end
local function r1(n: number): string
	return tostring(math.floor(n * 10 + 0.5) / 10)
end

-- ---- The ground: its height, what it's made of, and how much of it to draw (0-100, fading out
-- past the land's high edges) -----------------------------------------------------------------------
local heights = table.create(W * H, 0)
local mats = table.create(W * H, 0)
local names: { string } = {}
local codeOf: { [string]: number } = {}
local function code(mat: string): number
	local c = codeOf[mat]
	if not c then
		table.insert(names, mat)
		c = #names
		codeOf[mat] = c
	end
	return c
end
local shows = table.create(W * H, 0)
local function sampleAt(x: number, z: number): (any, any?)
	if id == "island" then
		return Island.sample(x, z), nil
	end
	local land: any = if id == "desert" then Desert else Snow
	if math.max(math.abs(x), math.abs(z)) <= Landscape.REACH then
		return Landscape.sample(x, z), Landscape
	end
	return land.sample(x, z), land
end
local samples = table.create(W * H)
local lands: { any } = table.create(W * H)
local function worldOf(i: number, j: number): (number, number, number, number)
	local a = region.cx + ((i + 0.5) / W - 0.5) * EXT
	local u = region.cy + (0.5 - (j + 0.5) / H) * (H * STEP)
	local x, z = toWorld(a, u)
	return x, z, a, u
end
for j = 0, H - 1 do
	for i = 0, W - 1 do
		local x, z = worldOf(i, j)
		local k = j * W + i + 1
		local s, land = sampleAt(x, z)
		heights[k], samples[k], lands[k] = s.h, s, land or false
	end
end
-- (Then what it's made of: a slope from the neighbouring pixels.)
for j = 0, H - 1 do
	for i = 0, W - 1 do
		local x, z, a, u = worldOf(i, j)
		local k = j * W + i + 1
		local s, land = samples[k], lands[k]
		if not land then
			mats[k] = if s.h < Island.WATER - 0.4 then code("Water") else code(s.mat)
			-- (All of it: the deep sea at its edges is the card's own blue, shared/MapRegions.)
			shows[k] = 100
		else
			local function hAt(di: number, dj: number): number
				return heights[math.clamp(j + dj, 0, H - 1) * W + math.clamp(i + di, 0, W - 1) + 1]
			end
			local slope = math.sqrt((hAt(1, 0) - hAt(-1, 0)) ^ 2 + (hAt(0, 1) - hAt(0, -1)) ^ 2) / (2 * STEP)
			mats[k] = code(land.material(x, z, s, slope, if id == "snow" then "winter" else "summer"))
			local inward = if id == "desert" then Desert.inward(x, z) else Snow.inward(x, z)
			local fade = if id == "desert" then 300 else 760
			-- (The way in from the world is part of the picture: the canyon and the gorge.)
			local v = if id == "desert" then -a else -u
			local side = if id == "desert" then u else a
			local top = if id == "desert" then Desert.V_TOP else Snow.V_TOP
			local mouth = if v > top + 600 then 0 else math.clamp((v - (top - 620)) / 260, 0, 1) * math.clamp((720 - math.abs(side)) / 380, 0, 1)
			shows[k] = math.floor(math.max(math.clamp((inward + fade) / fade, 0, 1), mouth) * 100 + 0.5)
		end
	end
end

-- ---- The roads, each a line of pixels ------------------------------------------------------------
local roads: { string } = {}
local function addRoad(pts: { { number } }, loop: boolean?)
	local out = {}
	for k, p in pts do
		if k % 2 == 1 or k == #pts then
			local px, py = pix(p[1], p[2])
			table.insert(out, `{r1(px)},{r1(py)}`)
		end
	end
	if loop then
		table.insert(out, out[1])
	end
	table.insert(roads, `[{table.concat(out, ",")}]`)
end
if id == "island" then
	local ring = {}
	for _, p in Island.ROAD do
		table.insert(ring, { p.x, p.z })
	end
	addRoad(ring, true)
else
	local list = { if id == "desert" then Landscape.SUNDOWN_ROAD else Landscape.WHITEPINE_ROAD }
	for _, road in (if id == "desert" then Landscape.DESERT_ROADS else Landscape.SNOW_ROADS) do
		table.insert(list, road)
	end
	for _, road in list do
		local pts: { { number } } = {}
		for _, p in road do
			local fx, fy = Regions.point(region, p[1], p[2])
			if fx > -0.05 and fx < 1.05 and fy > -0.05 and fy < 1.05 then
				table.insert(pts, p)
			end
		end
		if #pts > 1 then
			addRoad(pts)
		end
	end
end

-- ---- What stands on it: every piece wide enough to see, from the pieces the game itself builds
-- (the spots client/Farmland draws), lowest first ---------------------------------------------------
-- (Not the secrets' own: a map mustn't give them away.)
local MODULES = {
	desert = { "DesertTown", "DesertSites", "DesertPlaces", "DesertHQ", "DesertSpeed", "DesertCover" },
	snow = { "SnowTown", "SnowPlaces", "SnowLifts", "SnowSlopes", "SnowLake", "SnowLeapSite" },
	island = { "IslandTown", "IslandCoast", "IslandSpots", "IslandEmber", "IslandJungle", "IslandCover", "IslandSites" },
}
local SMALLEST = 9 -- square studs seen from above
type Drawn = { top: number, up: number, hex: string, shape: string, pts: { number } }
local drawn: { Drawn } = {}
local function hull(pts: { { number } }): { { number } }
	table.sort(pts, function(a, b)
		return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2])
	end)
	local function cross(o: { number }, a: { number }, b: { number }): number
		return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
	end
	local out: { { number } } = {}
	for pass = 1, 2 do
		local start = #out
		for k = 1, #pts do
			local p = if pass == 1 then pts[k] else pts[#pts + 1 - k]
			while #out >= start + 2 and cross(out[#out - 1], out[#out], p) <= 0 do
				table.remove(out)
			end
			table.insert(out, p)
		end
		table.remove(out)
	end
	return out
end
local function groundAt(x: number, z: number): number
	local s = sampleAt(x, z)
	return s.h
end
for _, name in (MODULES :: any)[id] do
	local m = (require :: any)(`../../src/shared/{name}`)
	for _, spot in m.spots("summer") do
		local c, s = math.cos(spot.yaw or 0), math.sin(spot.yaw or 0)
		for _, p in spot.make() do
			if type(p.w) ~= "number" or type(p.h) ~= "number" or type(p.d) ~= "number" or type(p.c) ~= "string" or (p.t or 0) > 0.6 or p.lod == "mid" then
				continue
			end
			if p.w * p.d < SMALLEST and p.h * p.d < SMALLEST and p.w * p.h < SMALLEST then
				continue
			end
			-- Turned as client/Farmland turns it: about y, then z, then x.
			local ry, rz, rx = p.ry or 0, p.rz or 0, p.rx or 0
			local cy, sy, cz, sz, cx, sx = math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz), math.cos(rx), math.sin(rx)
			-- (Its own x, y and z ways, in the spot's frame.)
			local ax = { cy * cz, sz, -sy * cz }
			local ay0 = { -cy * sz, cz, sy * sz }
			local az0 = { sy, 0, cy }
			local ay = { ay0[1] * cx + az0[1] * sx, ay0[2] * cx + az0[2] * sx, ay0[3] * cx + az0[3] * sx }
			local az = { az0[1] * cx - ay0[1] * sx, az0[2] * cx - ay0[2] * sx, az0[3] * cx - ay0[3] * sx }
			local pts: { { number } } = {}
			local top, low = -math.huge, math.huge
			for _, i in { -0.5, 0.5 } do
				for _, j in { -0.5, 0.5 } do
					for _, k in { -0.5, 0.5 } do
						local lx = p.u + ax[1] * p.w * i + ay[1] * p.h * j + az[1] * p.d * k
						local ly = p.y + ax[2] * p.w * i + ay[2] * p.h * j + az[2] * p.d * k
						local lz = p.v + ax[3] * p.w * i + ay[3] * p.h * j + az[3] * p.d * k
						local wx, wz = spot.x + lx * c + lz * s, spot.z - lx * s + lz * c
						local px, py = pix(wx, wz)
						table.insert(pts, { px, py })
						top = math.max(top, spot.y + ly)
						low = math.min(low, spot.y + ly)
					end
				end
			end
			local shape = hull(pts)
			local area = 0
			local mx, my = 0, 0
			for k, q in shape do
				local n = shape[k % #shape + 1]
				area += q[1] * n[2] - n[1] * q[2]
				mx += q[1]
				my += q[2]
			end
			area = math.abs(area) / 2 * STEP * STEP
			mx /= #shape
			my /= #shape
			if area < SMALLEST or mx < 0 or my < 0 or mx > W or my > H then
				continue
			end
			local wx, wz = spot.x + p.u * c + p.v * s, spot.z - p.u * s + p.v * c
			local ground = groundAt(wx, wz)
			-- (Under the ground, or under the water.)
			if top < ground - 0.5 or (id == "island" and top < Island.WATER - 0.5) then
				continue
			end
			local flat: { number } = {}
			local round = p.s == "Egg" or p.s == "Ball" or (p.s == "Cylinder" and math.abs(ax[2]) > 0.7)
			if round then
				table.insert(flat, mx)
				table.insert(flat, my)
				table.insert(flat, math.sqrt(area / math.pi) / STEP * 0.95)
			else
				for _, q in shape do
					table.insert(flat, q[1])
					table.insert(flat, q[2])
				end
			end
			table.insert(drawn, { top = top, up = math.max(0, top - math.max(ground, if id == "island" then 0 else -math.huge)), hex = p.c, shape = if round then "o" else "p", pts = flat })
		end
	end
end
table.sort(drawn, function(a, b)
	return a.top < b.top
end)
local pieces: { string } = {}
for _, d in drawn do
	local n = {}
	for _, q in d.pts do
		table.insert(n, r1(q))
	end
	table.insert(pieces, `["{d.shape}","{d.hex}",{r1(d.up)},{table.concat(n, ",")}]`)
end

-- Snowcrest's pinewoods: { px, py, radius px }.
local trees: { string } = {}
if id == "snow" then
	for _, t in (require :: any)("../../src/shared/SnowWoods").trees() do
		local px, py = pix(t[1], t[2])
		table.insert(trees, `{r1(px)},{r1(py)},{r1(t[4] * 0.32 / STEP)}`)
	end
end

local hs = table.create(#heights)
for k, h in heights do
	hs[k] = tostring(math.floor(h * 2 + 0.5) / 2)
end
local quoted = {}
for _, n in names do
	table.insert(quoted, `"{n}"`)
end
print(`\{"w":{W},"h":{H},"step":{STEP},"names":[{table.concat(quoted, ",")}],"heights":[{table.concat(hs, ",")}],"mats":[{table.concat(mats, ",")}],"shows":[{table.concat(shows, ",")}],"roads":[{table.concat(roads, ",")}],"pieces":[{table.concat(pieces, ",")}],"trees":[{table.concat(trees, ",")}]}`)
