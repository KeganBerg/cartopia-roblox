--!nocheck
-- Works out the barn finds' hidden old sheds (shared/BarnFinds) from the world itself and writes
-- them into src/shared/BarnSheds.luau, so the game never works them out while it runs:
--
--   luau tools/barnfinds/sheds.luau > src/shared/BarnSheds.luau
--
-- Each shed stands on near-level ground in the countryside's woods between the ring road and the
-- mountains: well off every road (so it's found by looking, not driving past), never in rock, the
-- lake, a farm's yard, a clearing (a secret's own ground) or near a treasure spot, a camp, a place
-- or another shed, and with trees round it (so its picture of trees is a real clue). Its doors face
-- the nearest road. tests/barnfinds checks every shed against the same rules.
--
-- The shed's ground is a clearing (shared/Landscape.CLEARINGS reads BarnSheds), so no tree grows
-- through it. Run this BEFORE adding those clearings or the trees it counts will be gone.

local Landscape = require("../../src/shared/Landscape")
local Spots = require("../../src/shared/TreasureSpots")
local Places = require("../../src/shared/Places")
local RoadClear = require("../../src/shared/RoadClear")

local WANT = 12
local SPACING = 700 -- studs between two sheds at least
local W, D = 30, 24 -- the shed's footprint and a little round it (studs)
local FLAT = 4 -- the most its ground may rise across the footprint (its stone footing takes up the rest)
local STEP = 30

local function round(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

-- Trees in 40-stud buckets, to count the woods round a spot quickly.
local trees = Landscape.trees(nil)
local bucket = {}
for _, t in trees do
	local k = `{math.floor(t[1] / 40)},{math.floor(t[2] / 40)}`
	bucket[k] = bucket[k] or {}
	table.insert(bucket[k], t)
end
local function treesNear(x: number, z: number, r: number): (number, number)
	local n, closest = 0, math.huge
	for i = math.floor((x - r) / 40), math.floor((x + r) / 40) do
		for j = math.floor((z - r) / 40), math.floor((z + r) / 40) do
			for _, t in bucket[`{i},{j}`] or {} do
				local d = math.sqrt((t[1] - x) ^ 2 + (t[2] - z) ^ 2)
				if d < r then
					n += 1
				end
				closest = math.min(closest, d)
			end
		end
	end
	return n, closest
end

local keep = {}
for _, s in Spots do
	table.insert(keep, { s.x, s.z, 160 })
end
for _, p in Places.LIST or {} do
	if p.x and p.z then
		table.insert(keep, { p.x, p.z, 260 })
	end
end
for _, c in Landscape.CAMPS do
	table.insert(keep, { c.x, c.z, 300 })
end

local function ok(x: number, z: number): (boolean, number?, number?, number?)
	if not Landscape.inside(x, z) then
		return false
	end
	local m = math.max(math.abs(x), math.abs(z))
	if m < Landscape.INNER + 150 or m > Landscape.COUNTRY - 120 then
		return false
	end
	local d = Landscape.road(x, z)
	if d < 90 or d > 420 then
		return false
	end
	if Landscape.inRock(x, z, 30) or Landscape.clearing(x, z, 80) or Landscape.underBridge(x, z) then
		return false
	end
	if Landscape.cityDistance(x, z) < 400 or Landscape.lakeQ(x, z) < 1.6 then
		return false
	end
	if RoadClear.blocked(x, z, 60) then
		return false
	end
	for _, k in keep do
		if (k[1] - x) ^ 2 + (k[2] - z) ^ 2 < k[3] * k[3] then
			return false
		end
	end
	local s = Landscape.sample(x, z)
	if s.yard < 160 or s.h < Landscape.WATER + 4 then
		return false
	end
	-- Level enough: the ground over the footprint (any way round).
	local lo, hi = math.huge, -math.huge
	for _, o in { { 0, 0 }, { W / 2, D / 2 }, { -W / 2, D / 2 }, { W / 2, -D / 2 }, { -W / 2, -D / 2 }, { W / 2, 0 }, { -W / 2, 0 }, { 0, D / 2 }, { 0, -D / 2 }, { D / 2, W / 2 }, { -D / 2, W / 2 }, { D / 2, -W / 2 }, { -D / 2, -W / 2 } } do
		local h = Landscape.sample(x + o[1], z + o[2]).h
		lo, hi = math.min(lo, h), math.max(hi, h)
	end
	if hi - lo > FLAT then
		return false
	end
	local n, closest = treesNear(x, z, 140)
	if n < 4 or closest < 18 or closest > 70 then
		return false
	end
	return true, hi, lo, n
end

-- Candidates, best hidden first.
local cands = {}
local R = Landscape.COUNTRY
for x = -R, R, STEP do
	for z = -R, R, STEP do
		local good, hi, lo, n = ok(x, z)
		if good then
			table.insert(cands, { x = x, z = z, hi = hi, lo = lo, n = n })
		end
	end
end
table.sort(cands, function(a, b)
	if a.n ~= b.n then
		return a.n > b.n
	end
	return a.x * 7 + a.z < b.x * 7 + b.z
end)

local picked = {}
for _, c in cands do
	if #picked >= WANT then
		break
	end
	local far = true
	for _, p in picked do
		if (p.x - c.x) ^ 2 + (p.z - c.z) ^ 2 < SPACING * SPACING then
			far = false
			break
		end
	end
	if far then
		table.insert(picked, c)
	end
end
assert(#picked >= WANT, `only {#picked} shed spots found ({#cands} candidates)`)

-- Doors toward the nearest road: the way down the slope of road distance.
local lines = {}
for i, p in picked do
	local e = 6
	local gx = Landscape.road(p.x + e, p.z) - Landscape.road(p.x - e, p.z)
	local gz = Landscape.road(p.x, p.z + e) - Landscape.road(p.x, p.z - e)
	local len = math.sqrt(gx * gx + gz * gz)
	local fx, fz = -gx / len, -gz / len
	-- yaw: the shed's front (its -Z) looks along (fx, fz).
	local yaw = math.atan2(-fx, -fz)
	table.insert(lines, string.format("\t{ id = \"shed%d\", x = %s, y = %s, low = %s, z = %s, yaw = %s, trees = %d },", i, tostring(round(p.x)), tostring(round(p.hi)), tostring(round(p.lo)), tostring(round(p.z)), tostring(math.floor(yaw * 1000 + 0.5) / 1000), p.n))
end

print([[--!strict
-- The barn finds' hidden old sheds (shared/BarnFinds), worked out from the world by
-- tools/barnfinds/sheds.luau: don't edit by hand, run `luau tools/barnfinds/sheds.luau >
-- src/shared/BarnSheds.luau` again (before the sheds' clearings are in shared/Landscape, or remove
-- them first: the trees it counts must still be there). Ids are saved: never rename one.
-- { id, x, y (the floor's level: the ground's highest point under it), low (its lowest), z, yaw
-- (the doors face the nearest road: the shed's -Z), trees (round it, when it was worked out) }

return {]])
for _, l in lines do
	print(l)
end
print("}")
