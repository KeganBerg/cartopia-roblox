--!strict
-- Snowcrest Peaks' pinewoods (shared/Snowcrest): groves of the towns' own pines (client/TownTrees,
-- snowy all year) over the valley floor and up the mountains' lower slopes, thinning out as the
-- slopes climb. Kept off every road and verge (shared/RoadClear's rule), Alpenglow Village and its car
-- park and Peak Fuel (shared/SnowTown.KEEP), Lake Glassmere, and the places the resort's later steps
-- build on (the lodge, the ski runs and lifts, Eagle Leap, Steamvale, the Old Line, the Rescue Hut,
-- the Snowcat Depot, the glacier). One spot per CELL-stud square, for client/Farmland.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Snow = shared("Snowcrest")
local SnowTown = shared("SnowTown")
local SnowRuns = shared("SnowRuns")
local SnowTrack = shared("SnowTrack")
local SnowLeap = shared("SnowLeap")
local RoadClear = shared("RoadClear")
local Landscape = shared("Landscape")

local Woods = {}

Woods.CELL = 160
Woods.STEP = 30 -- the grid the trees are jittered off
local PINE_H = 17.5 -- the towns' pine's own height at scale 1 (shared/FarmProps TREE_H)
local PINE_C = "#2f5d3a"

-- Kept clear for what the later steps build: { u, v, radius } in Snowcrest's frame.
Woods.RESERVED = {
	{ -460, 10850, 190 }, -- Hollowmere Lodge and its drive
	{ -1260, 9760, 180 }, -- Steamvale Hot Springs
	{ -1155, 11082, 140 }, -- the Old Line's station
	{ 1490, 10810, 110 }, -- Rescue Hut 7
	{ 470, 9990, 130 }, -- the Snowcat Depot
	{ 900, 10010, 75 }, -- the warm-up hut on Lake Glassmere
	{ 372, 10884, 90 }, -- Halfway Station
	{ 690, 11190, 170 }, -- Mount Halvard's summit
	{ -440, 11250, 320 }, -- the Vale Glacier's tongue
	{ -604, 10990, 46 }, -- its snout, behind the lodge (shared/ValePlaces)
	{ -1361, 9850, 26 }, -- Steamvale's cave
	{ -1148, 10880, 74 }, -- the ladder and the last cabin of the Old Line
	-- Where Lost Skier's ski pole, glove and skier lie (shared/SnowQuests.skier).
	{ 1440, 10560, 18 },
	{ 1345, 10400, 18 },
	{ 1180, 10270, 22 },
}
-- Under the lifts (shared/SnowLifts): the chairlift, the gondola.
Woods.LIFTS = { Snow.LIFTS.chair, Snow.LIFTS.gondola }

local function hash(a: number, b: number, c: number): number
	local s = math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453
	return s - math.floor(s)
end

local function vnoise(x: number, z: number, seed: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
	local a, b = hash(ix, iz, seed), hash(ix + 1, iz, seed)
	local c, d = hash(ix, iz + 1, seed), hash(ix + 1, iz + 1, seed)
	return (a + (b - a) * fx) + ((c + (d - c) * fx) - (a + (b - a) * fx)) * fz
end

-- How thick the woods are at (u, v): groves and glades.
local function density(u: number, v: number): number
	return 0.65 * vnoise(u / 420, v / 420, 801) + 0.35 * vnoise(u / 130, v / 130, 802)
end

local function segDist(u: number, v: number, a: { number }, b: { number }): number
	local du, dv = b[1] - a[1], b[2] - a[2]
	local t = math.clamp(((u - a[1]) * du + (v - a[2]) * dv) / (du * du + dv * dv), 0, 1)
	return math.sqrt((u - a[1] - du * t) ^ 2 + (v - a[2] - dv * t) ^ 2)
end

-- Whether a tree may stand at (x, z) (u, v in Snowcrest's frame).
function Woods.clear(x: number, z: number, u: number, v: number): boolean
	if not Snow.inside(x, z) then
		return false
	end
	-- (Not on the gorge's floor before the valley: Whitepine Pass is cliff there.)
	if v < Snow.V_TOP - 200 then
		return false
	end
	if RoadClear.blocked(x, z, 10) or Landscape.road(x, z) < Landscape.SHOULDER + 12 then
		return false
	end
	local a, b = u - Snow.VILLAGE.u, v - Snow.VILLAGE.v
	for _, k in SnowTown.KEEP do
		if a > k[1] - 12 and a < k[2] + 12 and b > k[3] - 12 and b < k[4] + 12 then
			return false
		end
	end
	if Snow.village(x, z) < 30 or Snow.lake(x, z, u, v) > -0.12 then
		return false
	end
	for _, r in Woods.RESERVED do
		if (u - r[1]) ^ 2 + (v - r[2]) ^ 2 < r[3] * r[3] then
			return false
		end
	end
	local L = Snow.OLD_LINE
	if math.abs(u - L.u) < 24 and v > L.v0 - 24 and v < L.v1 then
		return false
	end
	for _, t in Snow.TRAILS do
		for i = 1, #t - 1 do
			if segDist(u, v, t[i], t[i + 1]) < 24 then
				return false
			end
		end
	end
	-- Off the ski runs (their edges are lined with pines, a little way back) and from under the lifts.
	local run = SnowRuns.near(u, v)
	if run and run < 14 then
		return false
	end
	-- ... off Eagle Leap and what stands beside it, and off the Glacier Rally's track.
	local leap = SnowLeap.near(u, v)
	if leap and leap < SnowLeap.CLEAR then
		return false
	end
	if SnowTrack.near(u, v) < SnowTrack.HALF + 13 then
		return false
	end
	for _, l in Woods.LIFTS do
		if segDist(u, v, l[1], l[2]) < 34 then
			return false
		end
	end
	return true
end

-- The trees in the cell whose low corner is (cu, cv) in Snowcrest's frame: { u, v, x, z, y, h }.
local function cellTrees(cu: number, cv: number): { { number } }
	local out = {}
	local S = Woods.STEP
	for i = 0, Woods.CELL / S - 1 do
		for j = 0, Woods.CELL / S - 1 do
			local gu, gv = cu + i * S, cv + j * S
			local u = gu + (hash(gu, gv, 811) - 0.5) * S * 0.8
			local v = gv + (hash(gu, gv, 812) - 0.5) * S * 0.8
			local x, z = Snow.toWorld(u, v)
			local din = Snow.inward(x, z)
			-- Up the slopes they thin out, and stop well short of the bare rock.
			local up = math.clamp(-din / 520, 0, 1)
			local want = 0.5 + up * 0.35
			if density(u, v) < want or hash(gu, gv, 813) < 0.15 + up * 0.3 then
				continue
			end
			if not Woods.clear(x, z, u, v) then
				continue
			end
			local s = Snow.sample(x, z)
			-- (Not on a steep face or a ledge: the ground round its foot must be near level.)
			local d = 6
			local sx = Snow.sample(x + d, z).h - Snow.sample(x - d, z).h
			local sz = Snow.sample(x, z + d).h - Snow.sample(x, z - d).h
			local slope = math.sqrt(sx * sx + sz * sz) / (2 * d)
			if slope > 0.75 or s.h < Snow.FLOOR_Y - 60 then
				continue
			end
			local h = 22 + hash(gu, gv, 814) * 20 - up * 6
			table.insert(out, { u, v, x, z, s.h, h, slope })
		end
	end
	return out
end

local cache: { any }? = nil
-- Every grove's spot ({ x, y, z, yaw, kind, make }), the pieces made only when it's drawn.
function Woods.spots(): { any }
	if cache then
		return cache
	end
	local list = {}
	local B = Snow.BOX
	local C = Woods.CELL
	local cu = math.floor(B.u0 / C) * C
	while cu < B.u1 do
		local cv = math.floor((Snow.V_TOP - 200) / C) * C
		while cv < B.v1 do
			local mu, mv = cu + C / 2, cv + C / 2
			local mx, mz = Snow.toWorld(mu, mv)
			if Snow.near(mx, mz, C) then
				local ccu, ccv = cu, cv
				local my = Snow.sample(mx, mz).h
				table.insert(list, {
					x = mx,
					y = my + 0.6, -- (client/Farmland sets each spot 0.6 into the ground)
					z = mz,
					yaw = 0,
					kind = "snowwoods",
					make = function()
						local out = {}
						for _, t in cellTrees(ccu, ccv) do
							local h = t[6]
							local sc = h / PINE_H
							-- (Sunk a little into the snow so no foot shows on a slope.)
							local y = t[5] - my - 0.4 - t[7] * 3
							-- (lod "both": with "mid" alone every pine went missing within Farmland's NEAR,
							-- 450 studs, of the player. lite: simple up close too, there are so many.)
							table.insert(out, { n = "Tree", s = "Model", tree = "pine", season = "winter", u = t[3] - mx, y = y, v = t[4] - mz, sc = sc, ry = hash(t[1], t[2], 815) * math.pi * 2, w = 13 * sc, h = h, d = 13 * sc, c = PINE_C, lod = "both", lite = true, solid = true })
						end
						return out
					end,
				})
			end
			cv += C
		end
		cu += C
	end
	cache = list
	return list
end

-- Every tree's place (tests and previews): { x, z, y, h }.
function Woods.trees(): { { number } }
	local out = {}
	for _, s in Woods.spots() do
		for _, p in s.make() do
			table.insert(out, { s.x + p.u, s.z + p.v, s.y + p.y, p.h })
		end
	end
	return out
end

return Woods
