--!strict
-- Mango Key's jungle (step 2 of the island plan): the west of the island between the Coast Road and
-- Mount Ember's bare slopes (shared/Island.jungleWeight), thick with palms, banana plants, big canopy
-- trees hung with vines, ferns, flowering shrubs, bamboo and fallen logs; the jungle trail for buggies
-- (shared/Island.TRAIL) with its arches, marker posts and two rope bridges; the jungle ruins; the
-- treehouse and its zipline down to the beach; and Emerald Falls (shared/Island.FALLS) pouring into
-- its pool. As spots for client/Farmland: { x, y, z, yaw, make } whose pieces are in shared/FarmProps'
-- shape, carrying their real heights (the spots sit at y = SINK). Plain arithmetic, so the tests and
-- the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Spots = shared("IslandSpots")
local Jump = shared("IslandJump")

local Jungle = {}

type Piece = { [string]: any }
type Out = { Piece }

local SINK = 0.6
local HALF_PI = math.pi / 2
local WOOD = "#8a6a48"
local WOOD_DARK = "#5a4330"
local ROPE = "#c8a878"
local STONE = { "#8c8f7e", "#7d8170", "#9a9b88", "#6f7464" } -- old weathered stone, mossy grey
local MOSS = { "#4f7a35", "#5d8a3c", "#466d30" }
local LEAF = { "#2f7d32", "#3b8f3a", "#276b2c", "#44993f" }
local hash = Kit.hash
local box, post, span, rod, blade = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.blade

local function ground(x: number, z: number): number
	return Island.sample(x, z).h
end

-- Pieces built in a local frame (u across, v forward, at (x, z) turned yaw), moved into the world.
local function place(out: Out, list: Out, x: number, z: number, yaw: number)
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, p in list do
		local u, v = p.u, p.v
		p.u, p.v = x + u * c + v * s, z - u * s + v * c
		p.ry = (p.ry or 0) + yaw
		table.insert(out, p)
	end
end
local function toWorld(x: number, z: number, yaw: number, u: number, v: number): (number, number)
	local c, s = math.cos(yaw), math.sin(yaw)
	return x + u * c + v * s, z - u * s + v * c
end

-- ---- The landmarks' places -----------------------------------------------------------------------

-- The trail point nearest a bearing / distance from the island's middle.
local function trailNear(th: number, r: number): number
	local x, z = Island.X + math.cos(th) * r, Island.Z + math.sin(th) * r
	local best, bk = math.huge, 1
	for k, p in Island.TRAIL do
		local d = (p.x - x) ^ 2 + (p.z - z) ^ 2
		if d < best then
			best, bk = d, k
		end
	end
	return bk
end

-- The ruins: on the trail's uphill side by its bend at bearing 2.66, their front to the trail.
-- The treehouse: on its seaward side by the bend at 3.45, the zipline from it out over the Coast
-- Road to a landing on the beach.
local RUINS_K = trailNear(2.66, 560)
local TREE_K = trailNear(3.47, 604)
do
	local p = Island.TRAIL[RUINS_K]
	local off = Island.TRAIL_HALF + 30
	local x, z = p.x - p.nx * off, p.z - p.nz * off
	Jungle.RUINS = { x = x, z = z, yaw = math.atan2(p.nx, p.nz), half = 22, k = RUINS_K }
end
do
	local p = Island.TRAIL[TREE_K]
	local off = Island.TRAIL_HALF + 16
	local x, z = p.x + p.nx * off, p.z + p.nz * off
	local g = ground(x, z)
	-- (yaw: the treehouse's +v looks out to sea, along the zipline.)
	local th = math.atan2(z - Island.Z, x - Island.X)
	local ox, oz = math.cos(th), math.sin(th)
	Jungle.TREE = { x = x, z = z, g = g, yaw = math.atan2(ox, oz), deck = g + 24, k = TREE_K }
	-- The zipline's ends: the launch at the deck's seaward edge, the landing on the beach's sand.
	local shore = Island.shore(th)
	local lr = shore - Island.BEACH * 0.45
	local lx, lz = Island.X + ox * lr, Island.Z + oz * lr
	local lg = ground(lx, lz)
	local deck = g + 24
	Jungle.ZIP = {
		a = { x = x + ox * 11, y = deck + 9, z = z + oz * 11 }, -- the cable's top (over the launch)
		b = { x = lx, y = lg + 4.2 + 7.5, z = lz }, -- its bottom (over the landing)
		launch = { x = x + ox * 11, y = deck, z = z + oz * 11 },
		land = { x = lx, y = lg + 4.2, z = lz },
		dir = { ox, oz },
	}
end

-- Whether (x, z) is within margin of a landmark's ground (where the jungle plants nothing tall).
local function onLandmark(x: number, z: number, margin: number): boolean
	local R = Jungle.RUINS
	if (x - R.x) ^ 2 + (z - R.z) ^ 2 < (R.half + 8 + margin) ^ 2 then
		return true
	end
	local T = Jungle.TREE
	if (x - T.x) ^ 2 + (z - T.z) ^ 2 < (16 + margin) ^ 2 then
		return true
	end
	-- The zipline's line, seen from above.
	local Z = Jungle.ZIP
	local ex, ez = Z.b.x - Z.a.x, Z.b.z - Z.a.z
	local len2 = ex * ex + ez * ez
	local t = math.clamp(((x - Z.a.x) * ex + (z - Z.a.z) * ez) / len2, 0, 1)
	if (x - Z.a.x - ex * t) ^ 2 + (z - Z.a.z - ez * t) ^ 2 < (10 + margin) ^ 2 then
		return true
	end
	return false
end
Jungle.onLandmark = onLandmark

-- ---- Plants --------------------------------------------------------------------------------------

-- A banana plant: its fat stem, broad arching leaves, a hanging bunch with its purple bell.
local function banana(out: Out, x: number, g: number, z: number, seed: number)
	local k = 0.9 + 0.35 * hash(seed, 1)
	local H = 6.5 * k
	post(out, "BananaStem", x, g - 0.5, z, H + 0.5, 1.1 * k, "#6f8f3a", "Grass", { lod = "near", solid = true })
	post(out, "BananaStem", x, g - 0.5, z, H + 0.5, 1.1 * k, "#6f8f3a", "Grass", { lod = "mid" })
	local top = g + H
	local spin = hash(seed, 2) * math.pi * 2
	for i = 0, 5 do
		local a = spin + i / 6 * math.pi * 2 + (hash(seed, 10 + i) - 0.5) * 0.4
		local fu, fv = math.sin(a), math.cos(a)
		local l1, l2 = (3.2 + hash(seed, 20 + i)) * k, (3.6 + hash(seed, 30 + i)) * k
		local p0 = { x + fu * 0.3, top - 0.2, z + fv * 0.3 }
		local p1 = { x + fu * l1, top + l1 * 0.55, z + fv * l1 }
		local p2 = { p1[1] + fu * l2, p1[2] - l2 * (0.45 + 0.3 * hash(seed, 40 + i)), p1[3] + fv * l2 }
		local col = if i == 5 then "#9aa83f" else ({ "#4f9a3a", "#5fae44", "#57a33f" })[(seed + i) % 3 + 1]
		blade(out, "BananaLeaf", p0, p1, 2.0 * k, 0.12, 0, col, "Grass", { lod = "near" })
		blade(out, "BananaLeaf", p1, p2, 2.2 * k, -0.12, 0, col, "Grass", { lod = "near" })
		if i % 2 == 0 then
			span(out, "BananaLeaf", "Block", p0, p2, 2.4 * k, 0.3, col, "Grass", { lod = "mid" })
		end
	end
	-- The bunch: a curved stalk out from under the leaves, green fingers in rows, the bell below.
	local a = spin + 0.4
	local fu, fv = math.sin(a), math.cos(a)
	local s0 = { x + fu * 0.4, top - 0.4, z + fv * 0.4 }
	local s1 = { x + fu * 1.6, top - 1.6, z + fv * 1.6 }
	rod(out, "BananaStalk", s0, s1, 0.3, "#5f7a32", "Grass", { lod = "near" })
	for r = 0, 2 do
		box(out, "BananaHand", "Egg", s1[1], s1[2] - 0.3 - r * 0.55, s1[3], 1.3 - r * 0.2, 0.6, 1.3 - r * 0.2, if r == 0 then "#a8c24a" else "#9bba45", "SmoothPlastic", { lod = "fine" })
	end
	box(out, "BananaBell", "Egg", s1[1], s1[2] - 1.9, s1[3], 0.6, 1.1, 0.6, "#7a2d5a", "SmoothPlastic", { lod = "fine" })
end

Jungle.banana = banana

-- A fern clump: fronds rising and arching out from a low heart.
local function fern(out: Out, x: number, g: number, z: number, seed: number)
	local k = 0.8 + 0.5 * hash(seed, 1)
	local spin = hash(seed, 2) * math.pi * 2
	local col = ({ "#3f8f3a", "#4a9c40", "#367f34" })[seed % 3 + 1]
	-- (Its heart a low leafy clump the fronds hide up close, standing in for them further off.)
	box(out, "FernHeart", "Egg", x, g + 0.5 * k, z, 4.2 * k, 1.6 * k, 4.2 * k, "#2f6b2a", "Grass", { lod = "near" })
	for i = 0, 7 do
		local a = spin + i / 8 * math.pi * 2
		local fu, fv = math.sin(a), math.cos(a)
		local p0 = { x, g + 0.4, z }
		local p1 = { x + fu * 1.9 * k, g + 2.1 * k, z + fv * 1.9 * k }
		local p2 = { x + fu * 3.9 * k, g + 1.0 * k, z + fv * 3.9 * k }
		blade(out, "FernFrond", p0, p1, 1.0 * k, 0.2, 0, col, "Grass", { lod = "fine" })
		blade(out, "FernFrond", p1, p2, 0.85 * k, -0.2, 0, col, "Grass", { lod = "fine" })
	end
	box(out, "FernFar", "Egg", x, g + 0.9 * k, z, 6 * k, 1.8 * k, 6 * k, col, "Grass", { lod = "mid" })
end

Jungle.fern = fern

-- A big canopy tree: a tall trunk on buttress roots, branches to a broad crown of leaf clumps, vines
-- hanging from it.
local function canopyTree(out: Out, x: number, g: number, z: number, seed: number, scale: number?)
	local k = scale or (0.85 + 0.35 * hash(seed, 1))
	local H = (34 + 10 * hash(seed, 2)) * k
	local la = hash(seed, 3) * math.pi * 2
	local lx, lz = math.sin(la) * 1.5 * k, math.cos(la) * 1.5 * k
	local mid = { x + lx * 0.4, g + H * 0.45, z + lz * 0.4 }
	local top = { x + lx, g + H * 0.72, z + lz }
	local bark = ({ "#7a6a58", "#6e5f4e", "#85735f" })[seed % 3 + 1]
	rod(out, "TreeTrunk", { x, g - 1, z }, mid, 3.4 * k, bark, "Wood", { lod = "near", solid = true, shadow = true })
	rod(out, "TreeTrunk", { mid[1], mid[2] - 0.4, mid[3] }, top, 2.5 * k, bark, "Wood", { lod = "near", shadow = true })
	rod(out, "TreeTrunk", { x, g - 1, z }, top, 3 * k, bark, "Wood", { lod = "mid" })
	-- Buttress roots: thin fins down and out from the trunk's foot.
	for i = 0, 3 do
		local a = la + i * HALF_PI + 0.4
		local fu, fv = math.sin(a), math.cos(a)
		span(out, "TreeButtress", "Block", { x + fu * 1.2 * k, g + 5.5 * k, z + fv * 1.2 * k }, { x + fu * 5 * k, g - 0.4, z + fv * 5 * k }, 0.9 * k, 2.6 * k, bark, "Wood", { lod = "near" })
	end
	-- The crown: a big clump over the top, and one at each branch's end.
	local crown = ({ { "#2f7d32", "#3b8f3a" }, { "#276b2c", "#33803a" }, { "#3a8a35", "#2c7530" } })[seed % 3 + 1]
	box(out, "TreeCrown", "Egg", top[1], top[2] + 3 * k, top[3], 16 * k, 7 * k, 16 * k, crown[1], "Grass", { lod = "both" })
	local spin = hash(seed, 4) * math.pi * 2
	for i = 0, 3 do
		local a = spin + i * HALF_PI + (hash(seed, 10 + i) - 0.5) * 0.5
		local fu, fv = math.sin(a), math.cos(a)
		local from = { top[1] - lx * (0.2 + i * 0.05), top[2] - (2 + i) * k, top[3] - lz * (0.2 + i * 0.05) }
		local reach = (7 + 2 * hash(seed, 20 + i)) * k
		local tip = { top[1] + fu * reach, top[2] + (3 + 2 * hash(seed, 30 + i)) * k, top[3] + fv * reach }
		rod(out, "TreeBranch", from, tip, 1.1 * k, bark, "Wood", { lod = "near" })
		box(out, "TreeCrown", "Egg", tip[1], tip[2] + 1.4 * k, tip[3], 10 * k, 4.6 * k, 10 * k, crown[i % 2 + 1], "Grass", { lod = if i % 2 == 0 then "both" else "near" })
		-- A vine hanging from the branch, with leaves along it.
		if i < 3 then
			local vx, vz = from[1] + (tip[1] - from[1]) * 0.7, from[3] + (tip[3] - from[3]) * 0.7
			local vy = from[2] + (tip[2] - from[2]) * 0.7
			local drop = (9 + 6 * hash(seed, 40 + i)) * k
			local bottom = math.max(g + 3, vy - drop)
			rod(out, "Vine", { vx, vy + 0.3, vz }, { vx + 0.4, bottom, vz + 0.3 }, 0.28, "#3f6b2a", "Grass", { lod = "near" })
			for l = 1, 3 do
				local ly = vy - (vy - bottom) * l / 4
				blade(out, "VineLeaf", { vx + 0.2, ly, vz + 0.1 }, { vx + 0.2 + fv * 1.1, ly - 0.6, vz + 0.1 - fu * 1.1 }, 0.6, 0.3, 0, "#4f8f3a", "Grass", { lod = "fine" })
			end
		end
	end
end
Jungle.canopyTree = canopyTree

-- A flowering shrub: a leafy mound with hibiscus flowers on it.
local BLOOMS = { "#e8364f", "#ff6f91", "#ff9f43", "#f9d649", "#d04ad6" }
local function flowerBush(out: Out, x: number, g: number, z: number, seed: number)
	local k = 0.8 + 0.4 * hash(seed, 1)
	box(out, "Shrub", "Egg", x, g + 1.3 * k, z, 5 * k, 3.2 * k, 4.4 * k, "#3d8b3a", "Grass", { lod = "both", ry = hash(seed, 2) * 3 })
	box(out, "Shrub", "Egg", x + 1.6 * k, g + 1.0 * k, z - 1.2 * k, 3.2 * k, 2.4 * k, 3 * k, "#357d33", "Grass", { lod = "near" })
	local col = BLOOMS[seed % #BLOOMS + 1]
	for f = 0, 6 do
		local a = f * 0.9 + seed
		-- (On the mound's skin: round its middle, a little up.)
		local el = 0.3 + 0.7 * hash(seed, 10 + f)
		local r = 1.55 * k * math.cos(el)
		local bx, bz = x + math.sin(a) * r, z + math.cos(a) * r
		local by = g + 1.3 * k + 1.55 * k * math.sin(el)
		box(out, "Bloom", "Egg", bx, by, bz, 1.0, 0.35, 1.0, col, "SmoothPlastic", { lod = "fine", rx = 0.3, ry = a })
		box(out, "BloomHeart", "Ball", bx, by + 0.15, bz, 0.3, 0.3, 0.3, "#fff3b0", "SmoothPlastic", { lod = "fine" })
	end
end

Jungle.flowerBush = flowerBush

-- A fallen log: mossy, its cut ends lighter, mushrooms on it, a broken branch stub.
local function fallenLog(out: Out, x: number, z: number, seed: number)
	local a = hash(seed, 1) * math.pi
	local L = 11 + 5 * hash(seed, 2)
	local du, dv = math.sin(a) * L / 2, math.cos(a) * L / 2
	local x0, z0, x1, z1 = x - du, z - dv, x + du, z + dv
	local R = 1.1 + 0.3 * hash(seed, 3)
	local y0, y1 = ground(x0, z0) + R * 0.75, ground(x1, z1) + R * 0.75
	rod(out, "FallenLog", { x0, y0, z0 }, { x1, y1, z1 }, R * 2, "#6b5440", "Wood", { lod = "both", solid = true })
	local ux, uy, uz = (x1 - x0) / L, (y1 - y0) / L, (z1 - z0) / L
	for _, e in { { x0, y0, z0, -1 }, { x1, y1, z1, 1 } } do
		local s = e[4]
		rod(out, "LogEnd", { e[1] + ux * s * 0.02, e[2] + uy * s * 0.02, e[3] + uz * s * 0.02 }, { e[1] + ux * s * 0.14, e[2] + uy * s * 0.14, e[3] + uz * s * 0.14 }, R * 1.8, "#b08a5a", "Wood", { lod = "fine" })
	end
	for m = 0, 2 do
		local t = 0.2 + m * 0.3
		box(out, "LogMoss", "Egg", x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + R * 0.8, z0 + (z1 - z0) * t, 1.8, 0.7, 2.6, MOSS[m + 1], "Grass", { lod = "near", ry = a })
	end
	for m = 0, 2 do
		local t = 0.35 + m * 0.12
		local mx, mz = x0 + (x1 - x0) * t + math.cos(a) * R * 0.9, z0 + (z1 - z0) * t - math.sin(a) * R * 0.9
		local my = y0 + (y1 - y0) * t
		post(out, "MushroomStem", mx, my - 0.3, mz, 0.8, 0.22, "#efe6d2", "SmoothPlastic", { lod = "fine" })
		box(out, "MushroomCap", "Egg", mx, my + 0.55, mz, 0.8, 0.35, 0.8, ({ "#e2552f", "#d98b3a", "#f2e2c2" })[m + 1], "SmoothPlastic", { lod = "fine" })
	end
	local t = 0.6
	local bx, bz = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
	local by = y0 + (y1 - y0) * t
	rod(out, "LogBranch", { bx, by + R * 0.5, bz }, { bx + math.cos(a) * 1.2, by + R + 1.6, bz - math.sin(a) * 1.2 }, 0.5, "#6b5440", "Wood", { lod = "near" })
end

-- A clump of bamboo: tall jointed canes leaning out a little, leaf sprays at their tops.
local function bamboo(out: Out, x: number, g: number, z: number, seed: number)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + hash(seed, i)
		local r = 0.8 + 0.8 * hash(seed, 10 + i)
		local bx, bz = x + math.sin(a) * r, z + math.cos(a) * r
		local H = 17 + 8 * hash(seed, 20 + i)
		local lean = 0.12
		local tx, tz = bx + math.sin(a) * H * lean, bz + math.cos(a) * H * lean
		local col = if i % 2 == 0 then "#8fb04a" else "#7a9c3c"
		rod(out, "BambooCane", { bx, g - 0.5, bz }, { tx, g + H, tz }, 0.55, col, "SmoothPlastic", { lod = if i < 3 then "both" else "near", solid = i == 0 })
		for n = 1, 2 do
			local t = n / 3
			rod(out, "BambooNode", { bx + (tx - bx) * t, g + H * t - 0.12, bz + (tz - bz) * t }, { bx + (tx - bx) * (t + 0.008), g + H * t + 0.12, bz + (tz - bz) * (t + 0.008) }, 0.68, "#6b8a34", "SmoothPlastic", { lod = "fine" })
		end
		for l = 0, 2 do
			local la = a + (l - 1) * 0.9
			local top = { tx, g + H - 0.6 - l * 1.4, tz }
			blade(out, "BambooLeaf", top, { top[1] + math.sin(la) * 3, top[2] - 1.2, top[3] + math.cos(la) * 3 }, 0.7, 0.3, 0, "#5f9a3a", "Grass", { lod = "near" })
		end
	end
end
Jungle.bamboo = bamboo

-- ---- Where the jungle grows ----------------------------------------------------------------------

local GRID = 15
export type Plant = { x: number, z: number, y: number, kind: string, seed: number }

-- Whether a plant of reach `room` may stand at (x, z): off the roads, the trail, the falls' bowl and
-- stream, the landmarks, the ravines' floors and the coast spots.
local function clear(x: number, z: number, room: number): boolean
	local rd = Island.road(x, z, 40)
	if rd and rd < Island.ROAD_HALF + 4 + room then
		return false
	end
	local td = Island.trail(x, z, 30)
	if td and td < Island.TRAIL_HALF + 1.5 + room then
		return false
	end
	local W = Island.FALLS
	local a, b = Island.fallsLocal(x, z)
	if math.sqrt(a * a + b * b) < W.R + 2 + room then
		return false
	end
	if math.abs(a) < 8 + room and b < -W.R + 6 and b > -W.R - W.stream - 10 then
		return false
	end
	if onLandmark(x, z, room) then
		return false
	end
	if Island.gullyCut(x, z) > 2 then
		return false
	end
	if #Island.ember(x, z, Island.EMBER.half + 4 + room) > 0 then
		return false
	end
	if Spots.covers(x, z, 6) or Jump.foot(x, z, 3 + room) then
		return false
	end
	if Island.airstrip(x, z) < 8 + room or Island.plantation(x, z) < 6 + room or Island.inDunes(x, z, 4 + room) or Island.inMangroves(x, z, 2 + room) then
		return false
	end
	return true
end
Jungle.clear = clear

local plantsCache: { Plant }? = nil
function Jungle.plants(): { Plant }
	if plantsCache then
		return plantsCache
	end
	local out: { Plant } = {}
	local B = Island.BOX
	for ix = math.floor(B.x0 / GRID), math.ceil(B.x1 / GRID) do
		for iz = math.floor(B.z0 / GRID), math.ceil(B.z1 / GRID) do
			local x = (ix + 0.5 + (Island.hash(ix, iz, 501) - 0.5) * 0.8) * GRID
			local z = (iz + 0.5 + (Island.hash(ix, iz, 502) - 0.5) * 0.8) * GRID
			local w = Island.jungleWeight(x, z)
			if w <= 0.05 or Island.hash(ix, iz, 503) > w * 0.72 then
				continue
			end
			local _, s = Island.natural(x, z)
			if s < Island.BEACH + 10 then
				continue
			end
			local r = Island.hash(ix, iz, 504)
			local kind = if r < 0.24 then "palm" elseif r < 0.44 then "banana" elseif r < 0.66 then "fern" elseif r < 0.78 then "tree" elseif r < 0.88 then "flowers" elseif r < 0.95 then "bamboo" else "log"
			local room = if kind == "tree" then 7 elseif kind == "palm" or kind == "log" or kind == "bamboo" then 3 else 1
			if not clear(x, z, room) then
				-- (By the trail's edge something low still grows.)
				if kind ~= "fern" and kind ~= "flowers" and clear(x, z, 0) then
					kind = if r < 0.5 then "fern" else "flowers"
				else
					continue
				end
			end
			table.insert(out, { x = x, z = z, y = ground(x, z), kind = kind, seed = ix * 7919 + iz * 104729 })
		end
	end
	plantsCache = out
	return out
end

local function plantPieces(out: Out, p: Plant, cx: number, cz: number)
	local x, z, g = p.x - cx, p.z - cz, p.y
	if p.kind == "palm" then
		Kit.palm(out, x, g - 0.8, z, p.seed, hash(p.seed, 9) * math.pi * 2)
	elseif p.kind == "banana" then
		banana(out, x, g, z, p.seed)
	elseif p.kind == "fern" then
		fern(out, x, g, z, p.seed)
	elseif p.kind == "tree" then
		canopyTree(out, x, g, z, p.seed)
	elseif p.kind == "flowers" then
		flowerBush(out, x, g, z, p.seed)
	elseif p.kind == "bamboo" then
		bamboo(out, x, g, z, p.seed)
	else
		local list: Out = {}
		fallenLog(list, p.x, p.z, p.seed)
		for _, q in list do
			q.u -= cx
			q.v -= cz
			table.insert(out, q)
		end
	end
end

-- ---- The trail: arches, marker posts, rope bridges -----------------------------------------------

-- A bamboo arch over the trail at point k with its sign, facing back along the trail (dir -1: the
-- way you come in from the start; 1: from the end).
local function trailArch(out: Out, k: number, dir: number)
	local p = Island.TRAIL[k]
	local half = Island.TRAIL_HALF + 1.6
	local ry = math.atan2(p.tx * -dir, p.tz * -dir) + math.pi
	-- (text on -v: its normal (-sin ry, -cos ry) = the trail's way back out, dir * -tangent... )
	local fx, fz = -p.tx * -dir, -p.tz * -dir
	ry = math.atan2(-fx, -fz)
	local tops = {}
	for _, side in { -1, 1 } do
		local x, z = p.x + p.nx * side * half, p.z + p.nz * side * half
		local g = ground(x, z)
		post(out, "ArchPole", x, g - 1, z, 14, 1.3, "#b8954f", "Wood", { lod = "both", solid = true })
		for n = 1, 4 do
			post(out, "ArchPoleBand", x, g + n * 3 - 0.2, z, 0.35, 1.45, "#7a5a2e", "Wood", { lod = "fine" })
		end
		-- A vine wound up the pole and a fern at its foot.
		rod(out, "Vine", { x + 0.6, g + 12.5, z + 0.3 }, { x + 0.7, g + 0.2, z - 0.4 }, 0.26, "#3f6b2a", "Grass", { lod = "near" })
		Kit.torch(out, x + p.tx * 2.2 * dir, g, z + p.tz * 2.2 * dir)
		table.insert(tops, { x, g + 12.4, z })
	end
	local a, b = tops[1], tops[2]
	local y = math.max(a[2], b[2])
	rod(out, "ArchBeam", { a[1] - p.nx * 1.2, y, a[3] - p.nz * 1.2 }, { b[1] + p.nx * 1.2, y, b[3] + p.nz * 1.2 }, 1.2, "#b8954f", "Wood", { lod = "both" })
	rod(out, "ArchBeam", { a[1], y + 1.3, a[3] }, { b[1], y + 1.3, b[3] }, 0.9, "#a68443", "Wood", { lod = "near" })
	for _, side in { -1, 1 } do
		local x, z = p.x + p.nx * side * half, p.z + p.nz * side * half
		post(out, "ArchPost", x, y, z, 1.5, 0.8, "#a68443", "Wood", { lod = "fine" })
	end
	local sign = box(out, "TrailSign", "Block", p.x, y - 2.4, p.z, 10.5, 2.6, 0.45, "#f1dfb8", "Wood", { lod = "both", ry = ry })
	sign.text, sign.tc, sign.ts, sign.font, sign.both = "JUNGLE TRAIL", "#3d5a1e", "none", "LuckiestGuy", true
	box(out, "TrailSignFrame", "Block", p.x, y - 2.4, p.z, 11.1, 3.1, 0.3, "#6b4a2a", "Wood", { lod = "near", ry = ry })
	for _, e in { -4, 4 } do
		local ex, ez = p.x + p.nx * e, p.z + p.nz * e
		rod(out, "SignRope", { ex, y - 0.6, ez }, { ex, y - 1.1, ez }, 0.18, ROPE, "Fabric", { lod = "fine" })
	end
	-- Hanging vines off the beam.
	for i = 1, 4 do
		local e = -half + i * half * 2 / 5
		local vx, vz = p.x + p.nx * e + p.tx * 0.5, p.z + p.nz * e + p.tz * 0.5
		if math.abs(e) > 5.4 then
			rod(out, "Vine", { vx, y, vz }, { vx, y - 3 - (i % 2) * 2, vz }, 0.22, "#3f6b2a", "Grass", { lod = "fine" })
		end
	end
end

-- Marker posts along the trail: a short post with an orange band, every 12 points, side to side.
local function trailPosts(out: Out, k0: number, k1: number)
	for k = k0, k1 do
		if k % 12 ~= 6 or k < 8 or k > #Island.TRAIL - 8 then
			continue
		end
		local onGully = false
		for _, gl in Island.GULLIES do
			if math.abs(k - gl.k) < 8 then
				onGully = true
			end
		end
		if onGully then
			continue
		end
		local p = Island.TRAIL[k]
		local side = if (k // 12) % 2 == 0 then 1 else -1
		local x, z = p.x + p.nx * side * (Island.TRAIL_HALF + 1.8), p.z + p.nz * side * (Island.TRAIL_HALF + 1.8)
		local g = ground(x, z)
		post(out, "TrailPost", x, g - 0.8, z, 4, 0.75, WOOD, "Wood", { lod = "near", solid = true })
		post(out, "TrailPostBand", x, g + 2.2, z, 0.45, 0.82, "#ef7d2b", "SmoothPlastic", { lod = "near" })
		post(out, "TrailPostCap", x, g + 3.2, z, 0.12, 0.9, WOOD_DARK, "Wood", { lod = "fine" })
	end
end

-- A rope bridge over a ravine: plank deck on stringers, posts at both ends, side ropes sagging with
-- hangers down to the deck, and an unseen solid walkway under the planks for cars.
local function ropeBridge(out: Out, gl: { [string]: any })
	local pts = Island.TRAIL
	local L = gl.half + 10
	local p = pts[gl.k]
	local tx, tz = p.tx, p.tz
	local nx, nz = tz, -tx
	-- Its ends on the trail either side; the deck sags 0.9 in the middle.
	local yA = p.y
	local function at(t: number): (number, number, number) -- t from -1 to 1
		local d = t * L
		local x, z = gl.x + tx * d, gl.z + tz * d
		local _, ty = Island.trail(x, z, 6)
		local base = if ty ~= 0 then ty else yA
		return x, base + 0.15 - 0.9 * (1 - t * t), z
	end
	local W = Island.TRAIL_HALF * 2 - 1.2
	local ry = math.atan2(tx, tz)
	local n = math.floor(L * 2 / 1.25)
	for i = 0, n do
		local t = -1 + 2 * i / n
		local x, y, z = at(t)
		box(out, "BridgePlank", "Block", x, y, z, W, 0.35, 1.0, if i % 3 == 0 then "#9a7a52" else "#a8875a", "WoodPlanks", { lod = if i % 2 == 0 then "both" else "near", ry = ry })
	end
	-- Stringers under the planks and the walkway, in short straight runs.
	local SEG = 8
	for i = 0, SEG - 1 do
		local ax, ay, az = at(-1 + 2 * i / SEG)
		local bx, by, bz = at(-1 + 2 * (i + 1) / SEG)
		for _, e in { -W / 2 + 0.6, W / 2 - 0.6 } do
			span(out, "BridgeStringer", "Block", { ax + nx * e, ay - 0.4, az + nz * e }, { bx + nx * e, by - 0.4, bz + nz * e }, 0.5, 0.45, WOOD_DARK, "Wood", { lod = "near" })
		end
		local wk = span(out, "BridgeWalk", "Block", { ax, ay - 0.1, az }, { bx, by - 0.1, bz }, W, 0.5, "#9a7a52", "WoodPlanks", { lod = "near", solid = true, t = 1 })
		wk.d += 0.3
	end
	-- Posts at the four corners and the ropes.
	local ends = {}
	for _, t in { -1, 1 } do
		local x, y, z = at(t)
		for _, side in { -1, 1 } do
			local px, pz = x + nx * side * (W / 2 + 0.5) + tx * t * 0.8, z + nz * side * (W / 2 + 0.5) + tz * t * 0.8
			local g = ground(px, pz)
			local top = y + 4.2
			post(out, "BridgePost", px, math.min(g, y) - 1.2, pz, top - (math.min(g, y) - 1.2), 0.9, WOOD_DARK, "Wood", { lod = "both", solid = true })
			post(out, "BridgePostCap", px, top, pz, 0.3, 1.05, "#4a3424", "Wood", { lod = "fine" })
			ends[`{t},{side}`] = { px, top - 0.4, pz }
		end
	end
	for _, side in { -1, 1 } do
		local a, b = ends[`-1,{side}`], ends[`1,{side}`]
		local prev = a
		local RS = 8
		for i = 1, RS do
			local t = i / RS
			local x = a[1] + (b[1] - a[1]) * t
			local z = a[3] + (b[3] - a[3]) * t
			local _, dy = at(-1 + 2 * t)
			local y = dy + 3.6 - 0.5 * (1 - (2 * t - 1) ^ 2)
			if i == RS then
				y = b[2]
			end
			local cur = { x, y, z }
			rod(out, "BridgeRope", prev, cur, 0.3, ROPE, "Fabric", { lod = "near" })
			-- A hanger down to the deck's edge.
			if i < RS then
				local _, hy = at(-1 + 2 * t)
				rod(out, "BridgeHanger", { x, y, z }, { x, hy + 0.1, z }, 0.14, ROPE, "Fabric", { lod = "fine" })
			end
			prev = cur
		end
	end
	-- Rocks down in the ravine.
	for i = 0, 5 do
		local sd = (i - 2.5) * gl.len / 4
		local ax = (hash(gl.k, i) - 0.5) * 3
		local x, z = gl.x + nx * sd + tx * ax, gl.z + nz * sd + tz * ax
		local g = ground(x, z)
		local r = 1.4 + hash(gl.k, 10 + i) * 1.6
		box(out, "RockBoulder", "Egg", x, g + r * 0.25, z, r * 2.2, r * 1.3, r * 1.8, STONE[i % 4 + 1], "Rock", { lod = "near", ry = i })
	end
end

-- ---- The jungle ruins ----------------------------------------------------------------------------

-- In the ruins' frame: v + toward the trail (their front), u across. A stepped stone platform with
-- stairs up its front, carved pillars on top (one fallen in pieces), broken walls round the back and
-- sides, a great half-buried stone head beside it, moss and vines and rubble.
local function ruinsPieces(): Out
	local R = Jungle.RUINS
	local list: Out = {}
	local function gAt(u: number, v: number): number
		local x, z = toWorld(R.x, R.z, R.yaw, u, v)
		return ground(x, z)
	end
	local function lowAt(u: number, v: number, w: number, d: number): number
		local lo = math.huge
		for _, a in { -0.5, 0, 0.5 } do
			for _, b in { -0.5, 0, 0.5 } do
				lo = math.min(lo, gAt(u + a * w, v + b * d))
			end
		end
		return lo
	end
	local function highAt(u: number, v: number, w: number, d: number): number
		local hi = -math.huge
		for _, a in { -0.5, 0, 0.5 } do
			for _, b in { -0.5, 0, 0.5 } do
				hi = math.max(hi, gAt(u + a * w, v + b * d))
			end
		end
		return hi
	end
	-- The platform: two tiers, each sunk to the lowest ground under it.
	local base = highAt(0, -4, 26, 22)
	local lo = lowAt(0, -4, 26, 22)
	local t1 = base + 2.6
	box(list, "RuinTier", "Block", 0, (lo - 1 + t1) / 2, -4, 26, t1 - lo + 1, 22, STONE[1], "Cobblestone", { lod = "both", solid = true })
	local t2 = t1 + 2.6
	box(list, "RuinTier", "Block", 0, (t1 + t2) / 2 - 0.05, -6, 19, 2.7, 15, STONE[2], "Cobblestone", { lod = "both", solid = true })
	-- Ledges round each tier's top edge.
	for _, sd in { -1, 1 } do
		-- (Either side of the stairs.)
		box(list, "RuinLedge", "Block", sd * 9.35, t1 + 0.15, -4 + 11.2, 7.9, 0.4, 0.8, STONE[3], "Slate", { lod = "near" })
	end
	box(list, "RuinLedge", "Block", 0, t2 + 0.15, -6 + 7.7, 19.6, 0.4, 0.8, STONE[3], "Slate", { lod = "near" })
	-- Stairs up the front: lower flight to tier 1, upper to tier 2.
	local frontG = gAt(0, 9.5)
	local n1 = math.max(3, math.ceil((t1 - frontG) / 0.65))
	for i = 1, n1 do
		local top = frontG + (t1 - frontG) * i / n1
		local v = 7 + 1.0 * (n1 - i) + 0.5
		box(list, "RuinStep", "Block", 0, (top + lo - 1) / 2, v, 8, top - lo + 1, 1.0, STONE[(i % 3) + 1], "Cobblestone", { lod = if i % 2 == 0 then "both" else "near", solid = true })
	end
	for i = 1, 4 do
		local top = t1 + 2.6 * i / 4
		box(list, "RuinStep", "Block", 0, (t1 + top) / 2, 1.5 + 0.95 * (4 - i) + 0.5, 6.5, top - t1, 0.95, STONE[(i % 3) + 1], "Cobblestone", { lod = "near", solid = true })
	end
	-- Stair cheeks either side of the lower flight.
	for _, s in { -1, 1 } do
		local cv = 7 + n1 * 0.5
		box(list, "RuinCheek", "Block", s * 4.6, (lo - 1 + t1 + 0.4) / 2, cv, 1.2, t1 + 0.4 - lo + 1, n1 * 1.0 + 0.4, STONE[4], "Cobblestone", { lod = "near", solid = true })
	end
	-- Carved pillars on the top tier: base, shaft with carved bands, capital; the back left one
	-- broken, and one fallen in pieces on tier 1.
	for i, c in { { -7.5, -1 }, { 7.5, -1 }, { -7.5, -11 }, { 7.5, -11 } } do
		local u, v = c[1], c[2]
		local H = if i == 3 then 4.5 else 9
		box(list, "PillarBase", "Block", u, t2 + 0.4, v, 2.8, 0.8, 2.8, STONE[3], "Slate", { lod = "near", solid = true })
		post(list, "PillarShaft", u, t2 + 0.7, v, H, 2.0, STONE[1], "Cobblestone", { lod = "both", solid = true })
		for b = 1, math.floor(H / 3) do
			post(list, "PillarCarving", u, t2 + 0.7 + b * 2.8 - 0.25, v, 0.5, 2.2, STONE[4], "Slate", { lod = "fine" })
		end
		if i ~= 3 then
			box(list, "PillarCapital", "Block", u, t2 + 0.7 + H + 0.45, v, 3.0, 0.9, 3.0, STONE[3], "Slate", { lod = "near" })
			box(list, "PillarCapital", "Block", u, t2 + 0.7 + H + 1.1, v, 2.4, 0.4, 2.4, STONE[2], "Slate", { lod = "fine" })
		else
			-- Broken off: a jagged top.
			box(list, "PillarBreak", "Block", u + 0.3, t2 + 0.7 + H + 0.3, v, 1.4, 0.8, 1.6, STONE[1], "Cobblestone", { lod = "fine", rz = 0.35 })
		end
	end
	-- A lintel across the front pair.
	box(list, "RuinLintel", "Block", 0, t2 + 0.7 + 9 + 1.5, -1, 17.6, 1.2, 2.2, STONE[2], "Slate", { lod = "both" })
	for s = -3, 3 do
		box(list, "LintelGlyph", "Block", s * 2.2, t2 + 0.7 + 9 + 1.5, 0.15, 1.2, 0.7, 0.2, STONE[4], "Slate", { lod = "fine" })
	end
	-- The fallen pillar: three drums lying on tier 1, rolled apart.
	for d = 0, 2 do
		local u = 9 + d * 0.4
		local v = 3 + d * 3.1
		box(list, "PillarDrum", "Cylinder", u, t1 + 1.0, v, 2.8, 2.0, 2.0, STONE[(d % 2) + 1], "Cobblestone", { lod = "near", solid = d == 0, ry = HALF_PI + d * 0.2 })
	end
	-- Broken walls round the back and the sides: courses of blocks, their tops ragged.
	local function wall(u0: number, v0: number, u1: number, v1: number, H: number, seed: number)
		local len = math.sqrt((u1 - u0) ^ 2 + (v1 - v0) ^ 2)
		local du, dv = (u1 - u0) / len, (v1 - v0) / len
		local ry = math.atan2(du, dv) - HALF_PI
		local u, idx = 0, 0
		while u < len - 0.5 do
			local bl = math.min(len - u, 3 + 2 * hash(seed, idx))
			local mu = u0 + du * (u + bl / 2)
			local mv = v0 + dv * (u + bl / 2)
			local g = lowAt(mu, mv, bl, 2)
			local h = H * (0.35 + 0.65 * math.abs(math.sin(idx * 1.3 + seed))) -- (ragged)
			local courses = math.max(1, math.floor(h / 1.6))
			for c = 0, courses - 1 do
				local off = if c % 2 == 0 then 0 else 0.35
				local cy = g - 0.6 + c * 1.6 + 0.8
				box(list, "RuinWall", "Block", mu + du * off, cy, mv + dv * off, bl - 0.12, 1.55, 2.0, STONE[(idx + c) % 4 + 1], "Cobblestone", { lod = if c == 0 then "both" else "near", solid = true, ry = ry })
			end
			-- Moss on some tops.
			if idx % 3 == 0 then
				box(list, "WallMoss", "Block", mu, g - 0.6 + courses * 1.6 + 0.1, mv, bl * 0.7, 0.25, 1.6, MOSS[idx % 3 + 1], "Grass", { lod = "fine", ry = ry })
			end
			u += bl
			idx += 1
		end
	end
	wall(-R.half, -R.half + 2, R.half, -R.half + 2, 6.5, 3)
	wall(-R.half, -R.half + 2, -R.half, R.half - 8, 5, 7)
	wall(R.half, -R.half + 2, R.half, 2, 5.5, 11)
	-- Vines down the back wall and over the lintel.
	for i = 0, 5 do
		local u = -R.half + 4 + i * 7.5
		local g = gAt(u, -R.half + 2)
		rod(list, "Vine", { u, g + 5.4, -R.half + 0.9 }, { u + 0.3, g + 0.4, -R.half + 0.8 }, 0.26, "#3f6b2a", "Grass", { lod = "near" })
	end
	-- The great stone head, half-buried by the right-hand wall and leaning, its face to the trail.
	do
		local hu, hv = 15, 9
		local g = gAt(hu, hv)
		local cy = g + 3.2
		local tilt = 0.18
		local function piece(n: string, du: number, dy: number, dv: number, w: number, h: number, d: number, c: string, m: string, lod: string, s: string?)
			-- (Tilted about the v axis: dy, du turn together.)
			local cu = hu + du * math.cos(tilt) - dy * math.sin(tilt)
			local yy = cy + du * math.sin(tilt) + dy * math.cos(tilt)
			return box(list, n, s or "Block", cu, yy, hv + dv, w, h, d, c, m, { lod = lod, rz = tilt })
		end
		piece("StoneHead", 0, 0, 0, 8, 9.5, 7, STONE[1], "Cobblestone", "both").solid = true
		piece("StoneHeadBrow", 0, 1.6, 3.6, 7.2, 1.3, 1.0, STONE[3], "Slate", "near")
		for _, e in { -1.8, 1.8 } do
			piece("StoneHeadEye", e, 0.6, 3.55, 1.6, 0.9, 0.3, "#3e4236", "Slate", "near")
			piece("StoneHeadEar", e * 2.35, -0.2, 0, 0.8, 3.4, 1.8, STONE[2], "Cobblestone", "near")
		end
		piece("StoneHeadNose", 0, -0.9, 3.9, 1.6, 2.6, 1.6, STONE[2], "Cobblestone", "near")
		piece("StoneHeadMouth", 0, -2.9, 3.55, 3.4, 0.6, 0.3, "#3e4236", "Slate", "near")
		piece("StoneHeadLip", 0, -3.5, 3.7, 3.8, 0.6, 0.6, STONE[3], "Slate", "fine")
		piece("StoneHeadBand", 0, 3.6, 0, 8.4, 1.2, 7.4, STONE[4], "Slate", "near")
		for s = -2, 2 do
			piece("StoneHeadCrest", s * 1.6, 5.0, 0.5, 1.0, 1.6 + (2 - math.abs(s)) * 0.6, 1.0, STONE[3], "Slate", "fine")
		end
		piece("HeadMoss", -1.0, 4.9, -2.0, 3.4, 0.9, 2.4, MOSS[1], "Grass", "fine", "Egg")
	end
	-- Rubble scattered round.
	for i = 0, 9 do
		local u = (hash(i, 61) - 0.5) * R.half * 1.8
		local v = (hash(i, 62) - 0.5) * R.half * 1.6
		if math.abs(u) < 14 and v > -15 and v < 12 then
			u = u + (if u < 0 then -14 else 14)
		end
		local g = gAt(u, v)
		local s = 1 + hash(i, 63) * 1.4
		box(list, "Rubble", "Block", u, g + s * 0.3, v, s * 1.4, s * 0.9, s * 1.1, STONE[i % 4 + 1], "Cobblestone", { lod = "near", ry = i * 0.7, rz = (hash(i, 64) - 0.5) * 0.4 })
	end
	-- A ferns or two against the tiers.
	for i, c in { { -9.5, 13 }, { 10, 14 }, { -17, 6 } } do
		fern(list, c[1], gAt(c[1], c[2]), c[2], 700 + i)
	end
	return list
end

-- ---- The treehouse and the zipline ---------------------------------------------------------------

-- In the treehouse's frame (v + out to sea, along the zipline): a giant tree, a square deck round
-- its trunk on knee braces, a thatched hut on the deck, rope railings, a ladder up from the ground
-- (a real climbable truss), a lookout up a second ladder, and the zipline's launch platform.
local function treehousePieces(): Out
	local T = Jungle.TREE
	local list: Out = {}
	local g = T.g
	local D = T.deck
	-- The giant tree (its trunk through the deck).
	canopyTree(list, 0, g, 0, 4242, 1.5)
	-- The deck: 22 square, planks on joists, knee braces to the trunk.
	local S = 22
	box(list, "TreeDeck", "Block", 0, D - 0.25, 0, S, 0.5, S, "#a8875a", "WoodPlanks", { lod = "both", solid = true })
	for i = -5, 5 do
		box(list, "DeckBoard", "Block", i * 2, D + 0.02, 0, 0.12, 0.08, S - 0.2, "#7a5a3a", "Wood", { lod = "fine" })
	end
	for _, e in { -S / 2 + 0.4, S / 2 - 0.4 } do
		box(list, "DeckJoist", "Block", e, D - 0.9, 0, 0.8, 0.8, S, WOOD_DARK, "Wood", { lod = "near" })
		box(list, "DeckJoist", "Block", 0, D - 0.9, e, S, 0.8, 0.8, WOOD_DARK, "Wood", { lod = "near" })
	end
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		span(list, "DeckBrace", "Block", { c[1] * 2.2, D - 8, c[2] * 2.2 }, { c[1] * (S / 2 - 1), D - 1.2, c[2] * (S / 2 - 1) }, 0.8, 0.8, WOOD_DARK, "Wood", { lod = "near" })
	end
	-- Rope railings: posts round the edge, two ropes, gaps for the ladder (-u side) and the launch
	-- (+v side).
	local function railRun(a: { number }, b: { number })
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local n = math.max(1, math.floor(len / 3.6))
		for i = 0, n do
			local t = i / n
			local u, v = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
			post(list, "RailPost", u, D, v, 3.6, 0.45, WOOD_DARK, "Wood", { lod = "near" })
		end
		for _, hy in { 3.3, 1.8 } do
			rod(list, "RailRope", { a[1], D + hy, a[2] }, { b[1], D + hy, b[2] }, 0.18, ROPE, "Fabric", { lod = "near" })
		end
	end
	local e = S / 2 - 0.3
	railRun({ -e, -e }, { e, -e })
	railRun({ e, -e }, { e, e })
	railRun({ e, e }, { 3, e })
	railRun({ -3, e }, { -e, e })
	railRun({ -e, e }, { -e, 2.5 })
	railRun({ -e, -2.5 }, { -e, -e })
	-- The ladder up the -u side: a climbable truss, rails and rungs drawn on it.
	do
		local u = -S / 2 - 0.6
		local bottom = math.min(ground(toWorld(T.x, T.z, T.yaw, u, 0)), g) - 0.5
		local len = D + 3 - bottom
		box(list, "LadderTruss", "Truss", u, bottom + len / 2, 0, 2, len, 2, WOOD, "Wood", { lod = "near", solid = true, t = 1 })
		for _, s in { -1.1, 1.1 } do
			post(list, "LadderRail", u, bottom, s, len, 0.35, WOOD_DARK, "Wood", { lod = "both" })
		end
		for r = 1, math.floor(len / 1.4) do
			rod(list, "LadderRung", { u, bottom + r * 1.4, -1.1 }, { u, bottom + r * 1.4, 1.1 }, 0.22, WOOD, "Wood", { lod = "near" })
		end
	end
	-- The hut on the deck's back half: plank walls, a doorway to the front, windows, thatched roof.
	do
		local hv = -6.9
		local W, Dp, H = 10, 7, 7
		local WALL = "#b08a5a"
		local function wallRun(u0: number, v0: number, u1: number, v1: number, holes: { { number } })
			-- A wall from (u0, v0) to (u1, v1), with holes { from, to, bottom, top } along it.
			local len = math.sqrt((u1 - u0) ^ 2 + (v1 - v0) ^ 2)
			local du, dv = (u1 - u0) / len, (v1 - v0) / len
			local ry = math.atan2(du, dv) - HALF_PI
			table.sort(holes, function(x, y)
				return x[1] < y[1]
			end)
			local cuts = { 0 }
			for _, h in holes do
				table.insert(cuts, h[1])
				table.insert(cuts, h[2])
			end
			table.insert(cuts, len)
			for i = 1, #cuts - 1, 2 do
				local a, b = cuts[i], cuts[i + 1]
				if b - a > 0.05 then
					local m = (a + b) / 2
					box(list, "HutWall", "Block", u0 + du * m, D + H / 2, v0 + dv * m, b - a, H, 0.4, WALL, "WoodPlanks", { lod = "both", ry = ry })
				end
			end
			for _, h in holes do
				local m = (h[1] + h[2]) / 2
				local w = h[2] - h[1]
				if h[3] > 0 then
					box(list, "HutWall", "Block", u0 + du * m, D + h[3] / 2, v0 + dv * m, w, h[3], 0.4, WALL, "WoodPlanks", { lod = "near", ry = ry })
				end
				box(list, "HutWall", "Block", u0 + du * m, D + (h[4] + H) / 2, v0 + dv * m, w, H - h[4], 0.4, WALL, "WoodPlanks", { lod = "near", ry = ry })
				box(list, "HutSill", "Block", u0 + du * m, D + math.max(h[3], 0.1), v0 + dv * m, w + 0.4, 0.2, 0.6, WOOD_DARK, "Wood", { lod = "fine", ry = ry })
			end
		end
		local u0, u1 = -W / 2, W / 2
		local v0, v1 = hv - Dp / 2, hv + Dp / 2
		wallRun(u0, v1, u1, v1, { { 3.8, 6.2, 0, 5.6 }, { 7.0, 8.8, 2.6, 5.0 }, { 1.2, 3.0, 2.6, 5.0 } }) -- front: door, two windows
		wallRun(u0, v0, u1, v0, { { 4, 6, 2.6, 5 } })
		wallRun(u0, v0, u0, v1, { { 3, 5, 2.6, 5 } })
		wallRun(u1, v0, u1, v1, {})
		for _, c in { { u0, v0 }, { u1, v0 }, { u0, v1 }, { u1, v1 } } do
			post(list, "HutCorner", c[1], D, c[2], H + 0.2, 0.7, WOOD_DARK, "Wood", { lod = "near" })
		end
		-- Thatched hip roof: four slopes from the eaves to a ridge.
		local over = 1.4
		local ey = D + H
		local ridge = ey + 3.8
		for _, s in { -1, 1 } do
			span(list, "HutThatch", "Block", { 0, ridge, hv }, { 0, ey - 0.4, hv + s * (Dp / 2 + over) }, W + over * 2, 0.6, "#c9a35a", "Grass", { lod = "both" })
			span(list, "HutThatch", "Block", { 0, ridge - 0.4, hv }, { s * (W / 2 + over), ey - 0.4, hv }, Dp - 1, 0.6, "#bf9a52", "Grass", { lod = "near" })
		end
		rod(list, "HutRidge", { -W / 2 + 1, ridge + 0.2, hv }, { W / 2 - 1, ridge + 0.2, hv }, 0.7, "#8a6a3a", "Grass", { lod = "near" })
		-- A hammock between the trunk and a post, a lantern by the door.
		local lx = 2.6
		box(list, "Hammock", "Block", lx + 3.5, D + 2.0, 3.8, 1.4, 0.2, 5, "#e8604c", "Fabric", { lod = "near", rx = 0.08 })
		post(list, "HammockPost", lx + 3.5, D, 7.0, 3.6, 0.5, WOOD_DARK, "Wood", { lod = "near" })
		rod(list, "HammockRope", { lx + 3.5, D + 2.0, 6.2 }, { lx + 3.5, D + 3.3, 7.0 }, 0.12, ROPE, "Fabric", { lod = "fine" })
		rod(list, "HammockRope", { lx + 3.5, D + 2.0, 1.3 }, { lx + 1.6, D + 3.4, 0.6 }, 0.12, ROPE, "Fabric", { lod = "fine" })
		box(list, "HutLantern", "Block", 1.5, D + 6, v1 + 0.5, 0.7, 0.9, 0.7, "#ffd27a", "SmoothPlastic", { lod = "near", lamp = "#ffcf80" })
	end
	-- The lookout: a small railed platform up the trunk's back, a ladder up to it from the deck.
	do
		local L = D + 12
		box(list, "LookoutDeck", "Block", 2.5, L - 0.2, -3.4, 9, 0.4, 4.2, "#a8875a", "WoodPlanks", { lod = "near", solid = true })
		span(list, "LookoutBrace", "Block", { 0, L - 6, -1.6 }, { 0, L - 0.5, -5.2 }, 0.6, 0.6, WOOD_DARK, "Wood", { lod = "near" })
		for _, s in { -3.3, 3.3 } do
			post(list, "RailPost", s, L, -5.3, 3.2, 0.4, WOOD_DARK, "Wood", { lod = "near" })
			rod(list, "RailRope", { s, L + 2.9, -5.3 }, { s, L + 2.9, -1.7 }, 0.16, ROPE, "Fabric", { lod = "fine" })
		end
		rod(list, "RailRope", { -3.3, L + 2.9, -5.3 }, { 3.3, L + 2.9, -5.3 }, 0.16, ROPE, "Fabric", { lod = "fine" })
		local lu, lv = 6.4, -2.2
		local len = L - D + 3
		box(list, "LadderTruss", "Truss", lu, D + len / 2, lv, 2, len, 2, WOOD, "Wood", { lod = "near", solid = true, t = 1 })
		for _, s in { -1.1, 1.1 } do
			post(list, "LadderRail", lu, D, lv + s, len, 0.3, WOOD_DARK, "Wood", { lod = "near" })
		end
		for r = 1, math.floor(len / 1.4) do
			rod(list, "LadderRung", { lu, D + r * 1.4, lv - 1.1 }, { lu, D + r * 1.4, lv + 1.1 }, 0.2, WOOD, "Wood", { lod = "fine" })
		end
	end
	-- The zipline launch: a platform out over the edge, a gantry whose top beam holds the cable.
	do
		local lv = 11
		box(list, "LaunchDeck", "Block", 0, D - 0.25, lv + 1.5, 6, 0.5, 4, "#a8875a", "WoodPlanks", { lod = "both", solid = true })
		span(list, "DeckBrace", "Block", { 0, D - 7, 3 }, { 0, D - 0.9, lv + 2.8 }, 0.8, 0.8, WOOD_DARK, "Wood", { lod = "near" })
		for _, s in { -2.6, 2.6 } do
			post(list, "ZipGantry", s, D - 1, lv, 11, 0.8, WOOD_DARK, "Wood", { lod = "both" })
			post(list, "RailPost", s, D, lv + 3.2, 3.6, 0.45, WOOD_DARK, "Wood", { lod = "near" })
			rod(list, "RailRope", { s, D + 3.3, lv - 0.3 }, { s, D + 3.3, lv + 3.2 }, 0.18, ROPE, "Fabric", { lod = "near" })
		end
		rod(list, "ZipBeam", { -3.2, D + 9.6, lv }, { 3.2, D + 9.6, lv }, 0.9, WOOD_DARK, "Wood", { lod = "both" })
		box(list, "ZipPulleyBlock", "Block", 0, D + 9.0, lv, 0.9, 0.6, 1.2, "#3a3d42", "Metal", { lod = "near" })
		local sign = box(list, "ZipSign", "Block", 0, D + 7.6, lv - 0.2, 4.6, 1.5, 0.3, "#ef7d2b", "Wood", { lod = "near", ry = math.pi })
		sign.text, sign.tc, sign.ts, sign.font, sign.both = "ZIPLINE", "#ffffff", "none", "LuckiestGuy", true
		rod(list, "SignRope", { -1.6, D + 8.35, lv - 0.2 }, { -1.6, D + 9.2, lv - 0.1 }, 0.12, ROPE, "Fabric", { lod = "fine" })
		rod(list, "SignRope", { 1.6, D + 8.35, lv - 0.2 }, { 1.6, D + 9.2, lv - 0.1 }, 0.12, ROPE, "Fabric", { lod = "fine" })
	end
	-- A sign at the ladder's foot so you know what's up there.
	do
		local u = -S / 2 - 3.5
		local sg = ground(toWorld(T.x, T.z, T.yaw, u, 3))
		post(list, "SignPost", u, sg - 0.8, 3, 6, 0.6, WOOD_DARK, "Wood", { lod = "near", solid = true })
		local b = box(list, "TreeSign", "Block", u, sg + 4.2, 3, 5.6, 1.6, 0.35, "#f1dfb8", "Wood", { lod = "near", ry = HALF_PI })
		b.text, b.tc, b.ts, b.font, b.both = "ZIPLINE ^", "#7a3e12", "none", "LuckiestGuy", true
	end
	return list
end

-- The zipline's cable (sagging a little, in segments), its anchor at the bottom and the landing
-- platform on the beach with steps down to the sand.
local function zipPieces(cx: number, cz: number): Out
	local Z = Jungle.ZIP
	local out: Out = {}
	local a, b = Z.a, Z.b
	local N = 6
	local prev = { a.x, a.y, a.z }
	for i = 1, N do
		local t = i / N
		local x = a.x + (b.x - a.x) * t
		local z = a.z + (b.z - a.z) * t
		local y = a.y + (b.y - a.y) * t - 2.2 * 4 * t * (1 - t)
		local cur = { x, y, z }
		rod(out, "ZipCable", prev, cur, 0.3, "#3a3d42", "Metal", { lod = "both" })
		prev = cur
	end
	-- The landing: a deck on posts in the sand, a frame holding the cable's end, a buffer, steps.
	local ox, oz = Z.dir[1], Z.dir[2]
	local yaw = math.atan2(ox, oz)
	local list: Out = {}
	local L = Z.land
	local g = ground(L.x, L.z)
	local top = L.y
	box(list, "LandingDeck", "Block", 0, top - 0.25, 0, 7, 0.5, 8, "#a8875a", "WoodPlanks", { lod = "both", solid = true })
	for _, c in { { -3, -3.5 }, { 3, -3.5 }, { -3, 3.5 }, { 3, 3.5 } } do
		local pg = ground(toWorld(L.x, L.z, yaw, c[1], c[2]))
		post(list, "LandingPost", c[1], pg - 1.5, c[2], top - pg + 1.3, 0.8, WOOD_DARK, "Wood", { lod = "near", solid = true })
	end
	for _, s in { -3.1, 3.1 } do
		post(list, "ZipGantry", s, top - 1.2, 1.5, 10.1, 0.8, WOOD_DARK, "Wood", { lod = "both" })
	end
	rod(list, "ZipBeam", { -3.6, top + 8.3, 1.5 }, { 3.6, top + 8.3, 1.5 }, 0.9, WOOD_DARK, "Wood", { lod = "both" })
	box(list, "ZipBuffer", "Block", 0, top + 7.4, 1.5, 1.4, 0.9, 1.4, "#e8604c", "SmoothPlastic", { lod = "near" })
	-- Steps down the landward... no: down the seaward end to the sand.
	local steps = math.max(2, math.ceil((top - g) / 0.8))
	for i = 1, steps do
		local sy = top - (top - g) * i / (steps + 1)
		box(list, "LandingStep", "Block", 0, sy - 0.2, 4 + i * 1.0, 4, 0.4, 1.0, "#a8875a", "WoodPlanks", { lod = "near", solid = true })
		post(list, "StepPost", 2.2, g - 1, 4 + i * 1.0, sy - g + 0.8, 0.35, WOOD_DARK, "Wood", { lod = "fine" })
		post(list, "StepPost", -2.2, g - 1, 4 + i * 1.0, sy - g + 0.8, 0.35, WOOD_DARK, "Wood", { lod = "fine" })
	end
	-- A board at the landing's foot pointing back up: "ZIPLINE" (you ride it down only).
	local sg = ground(toWorld(L.x, L.z, yaw, 7.5, 2))
	post(list, "SignPost", 7.5, sg - 0.8, 2, 5.2, 0.5, WOOD_DARK, "Wood", { lod = "near", solid = true })
	local bd = box(list, "LandingSign", "Block", 7.5, sg + 3.6, 2, 3.6, 1.2, 0.3, "#ef7d2b", "Wood", { lod = "near", ry = math.pi })
	bd.text, bd.tc, bd.ts, bd.font, bd.both = "ZIPLINE", "#ffffff", "none", "LuckiestGuy", true
	place(out, list, L.x, L.z, yaw)
	for _, p in out do
		p.u -= cx
		p.v -= cz
	end
	return out
end

-- ---- Emerald Falls -------------------------------------------------------------------------------

-- The falls' frame (shared/Island.FALLS: a along the back wall, b out from it). Falling water in
-- sheets from the lip into the pool, foam and spray where it lands, mist, the stream down to the lip
-- as a strip of water on its bed, rocks along the stream and round the pool, ferns, a sign.
local function fallsPieces(): Out
	local W = Island.FALLS
	local list: Out = {}
	local yaw = math.atan2(W.ox, W.oz) -- (frame: +v = out from the wall, +u = -a... see below)
	-- Local (u, v) for the frame: v = b, u = -a (so u, v, up is right-handed with the place()
	-- turning used here).
	local function gAt(a: number, b: number): number
		local x, z = Island.fallsWorld(a, b)
		return ground(x, z)
	end
	local function add(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string, extra: { [string]: any }?): Piece
		return box(list, n, s, -a, y, b, w, h, d, c, m, extra)
	end
	local wallB = -W.R + 1 -- the back wall's top edge (its foot is about 5 further out)
	local lip = W.lip
	-- The water over the lip: sheets side by side down the wall's face, a little apart, from the lip
	-- to the pool, leaning out with the wall.
	local foot = W.water
	local bot = wallB + 6.5
	for i, e in { { -4.2, 0.2, 4.4 }, { 0, 0.6, 5.2 }, { 4.2, 0.3, 4.2 } } do
		span(list, "FallsWater", "Block", { -e[1], lip + 0.4, wallB + 0.6 + e[2] }, { -e[1], foot - 0.2, bot + e[2] }, e[3], 0.6, if i == 2 then "#a8e0f2" else "#c4ecf7", "Glass", { lod = "both", t = 0.15 })
	end
	span(list, "FallsWater", "Block", { 0, lip + 0.2, wallB + 0.1 }, { 0, foot - 0.2, bot - 0.6 }, 13, 0.4, "#7ccbe4", "SmoothPlastic", { lod = "near", t = 0.25 })
	-- White streaks down the falls (fine).
	for s = 0, 7 do
		local a = -5.6 + s * 1.6
		local t = 0.45 + 0.45 * hash(s, 71)
		local y1 = lip - (lip - foot) * t
		local b1 = wallB + 1.4 + (bot - wallB) * t
		span(list, "FallsStreak", "Block", { -a, lip + 0.3, wallB + 1.25 + (s % 2) * 0.2 }, { -a, y1, b1 + (s % 2) * 0.2 }, 0.45, 0.1, "#f7fdff", "SmoothPlastic", { lod = "fine", t = 0.2 })
	end
	-- The lip: water curling over, rocks either side.
	add("FallsLip", "Block", 0, lip + 0.3, wallB - 0.4, 13.5, 0.6, 2.6, "#b8e8f5", "Glass", { lod = "near", t = 0.25 })
	for _, s in { -1, 1 } do
		add("LipRock", "Egg", s * 8.8, lip + 0.6, wallB - 0.8, 4.6, 3, 4.2, STONE[2], "Rock", { lod = "near", solid = true })
		add("LipRock", "Egg", s * 11.8, lip + 0.2, wallB - 3.2, 3.4, 2.4, 3, STONE[4], "Rock", { lod = "fine" })
	end
	-- Where it lands: foam ring, churn, spray and mist emitters.
	local fb = bot + 1
	add("FallsFoam", "Cylinder", 0, foot + 0.12, fb, 0.25, 18, 16, "#f2fbff", "SmoothPlastic", { lod = "both", rz = HALF_PI, t = 0.15 })
	add("FallsFoam", "Cylinder", 0, foot + 0.2, fb + 2, 0.2, 8, 9, "#ffffff", "SmoothPlastic", { lod = "near", rz = HALF_PI, t = 0.05 })
	for i = 0, 2 do
		add("FallsSpray", "Block", (i - 1) * 4.2, foot - 0.1, fb, 1, 0.4, 1, "#ffffff", "SmoothPlastic", { lod = "near", t = 1, spray = { size = 2.8, rate = 14, speed = 16, life = 1.3, spread = 32 } })
	end
	add("FallsMist", "Block", 0, foot + 1, fb + 3, 1, 0.4, 1, "#ffffff", "SmoothPlastic", { lod = "near", t = 1, spray = { size = 6, rate = 6, speed = 6, life = 2.2, spread = 70 } })
	-- Ripples across the pool (thin pale rings).
	for r = 1, 3 do
		add("PoolRipple", "Cylinder", 0, foot + 0.06, W.poolB + 2, 0.08, 6 + r * 7, 6 + r * 7, "#d8f3fb", "SmoothPlastic", { lod = "fine", rz = HALF_PI, t = 0.55 + r * 0.1 })
	end
	-- Rocks round the pool's edge, and stepping stones across its outflow side.
	for i = 0, 13 do
		local ang = -0.4 + i / 14 * (math.pi * 2 - 0.8) -- (none right under the falls)
		local r = W.poolR + 0.8 + hash(i, 81) * 2.5
		local a = math.sin(ang) * r
		local b = W.poolB - math.cos(ang) * r
		if b < wallB + 5 then
			continue
		end
		local g = gAt(a, b)
		local s = 1.6 + hash(i, 82) * 2.2
		add("PoolRock", "Egg", a, g + s * 0.25, b, s * 2, s * 1.2, s * 1.7, STONE[i % 4 + 1], "Rock", { lod = if i % 2 == 0 then "both" else "near", solid = s > 2.6, ry = i })
		if i % 3 == 0 then
			-- A fern just behind the rock.
			local fa, fbb = math.sin(ang) * (r + 4), W.poolB - math.cos(ang) * (r + 4)
			fern(list, -fa, gAt(fa, fbb), fbb, 900 + i)
		end
	end
	-- The stream down the slope to the lip: water strips on its bed, rocks along its banks.
	do
		local N = 12
		local b0 = -W.R + 1
		local prev: { number }? = nil
		for i = 0, N do
			local b = b0 - i * W.stream / N
			local wy = math.max(lip + 0.35, gAt(0, b) + 0.35)
			local cur = { 0, wy, b }
			if prev then
				local p0 = prev :: { number }
				span(list, "StreamWater", "Block", { -p0[1], p0[2], p0[3] }, { -cur[1], cur[2], cur[3] }, 7.5, 0.3, "#8fd3ea", "Glass", { lod = if i % 2 == 0 then "both" else "near", t = 0.2 }).d += 0.6
				if i % 3 == 1 then
					span(list, "StreamFoam", "Block", { -0.8, p0[2] + 0.18, p0[3] }, { -1.2, cur[2] + 0.18, cur[3] }, 0.5, 0.06, "#f4fcff", "SmoothPlastic", { lod = "fine", t = 0.25 })
				end
			end
			for _, s in { -1, 1 } do
				if i % 2 == 1 then
					local ra = s * (5.5 + hash(i, 91 + s) * 1.5)
					local rg = gAt(ra, b)
					local sz = 1.4 + hash(i, 93) * 1.6
					add("StreamRock", "Egg", ra, rg + sz * 0.2, b, sz * 2, sz * 1.1, sz * 1.8, STONE[(i + s) % 4 + 2] or STONE[1], "Rock", { lod = "near", ry = i * 0.6 })
				end
			end
			prev = cur
		end
	end
	-- A wooden sign by the trail side of the pool.
	do
		local a, b = -14, W.R + 6
		local g = gAt(a, b)
		for _, e in { -2.4, 2.4 } do
			post(list, "SignPost", -(a + e), g - 0.8, b, 6.2, 0.6, WOOD_DARK, "Wood", { lod = "near", solid = true })
		end
		local sgn = add("FallsSign", "Block", a, g + 4.4, b, 6.2, 1.8, 0.35, "#f1dfb8", "Wood", { lod = "near", ry = math.pi })
		sgn.text, sgn.tc, sgn.ts, sgn.font, sgn.both = "EMERALD FALLS", "#1f6b5a", "none", "LuckiestGuy", true
	end
	-- (u = -a, v = b; the spot's turn by yaw sends +v along (ox, oz) and +u along (cos yaw,
	-- -sin yaw) = (oz, -ox) = -(the a axis (-oz, ox)): matches u = -a.)
	local _ = yaw
	return list
end

-- ---- Spots -----------------------------------------------------------------------------------------

local CELL = 128
local TRAIL_CHUNK = 30

function Jungle.spots(): { { [string]: any } }
	local out = {}
	-- The plants, in CELL squares.
	local cells: { [number]: { Plant } } = {}
	local keys = {}
	for _, p in Jungle.plants() do
		local key = math.floor(p.x / CELL) * 4096 + math.floor(p.z / CELL)
		if not cells[key] then
			cells[key] = {}
			table.insert(keys, key)
		end
		table.insert(cells[key], p)
	end
	table.sort(keys)
	for _, key in keys do
		local list = cells[key]
		local cx = (math.floor(list[1].x / CELL) + 0.5) * CELL
		local cz = (math.floor(list[1].z / CELL) + 0.5) * CELL
		table.insert(out, {
			x = cx,
			y = SINK,
			z = cz,
			yaw = 0,
			kind = "jungle",
			city = true,
			make = function()
				local pieces: Out = {}
				for _, p in list do
					plantPieces(pieces, p, cx, cz)
				end
				return pieces
			end,
		})
	end
	-- The trail's dressing in chunks: arches at both ends, posts, bridges.
	local pts = Island.TRAIL
	local n = #pts
	for k0 = 1, n, TRAIL_CHUNK do
		local k1 = math.min(n, k0 + TRAIL_CHUNK - 1)
		local mid = pts[(k0 + k1) // 2]
		table.insert(out, {
			x = mid.x,
			y = SINK,
			z = mid.z,
			yaw = 0,
			kind = "jungletrail",
			make = function()
				local pieces: Out = {}
				trailPosts(pieces, k0, k1)
				if k0 <= 5 and k1 >= 5 then
					trailArch(pieces, 5, -1)
				end
				if k0 <= n - 4 and k1 >= n - 4 then
					trailArch(pieces, n - 4, 1)
				end
				for _, gl in Island.GULLIES do
					if gl.k >= k0 and gl.k <= k1 then
						ropeBridge(pieces, gl)
					end
				end
				for _, p in pieces do
					p.u -= mid.x
					p.v -= mid.z
				end
				return pieces
			end,
		})
	end
	-- The landmarks.
	table.insert(out, { x = Jungle.RUINS.x, y = SINK, z = Jungle.RUINS.z, yaw = Jungle.RUINS.yaw, kind = "jungleruins", make = ruinsPieces })
	table.insert(out, { x = Jungle.TREE.x, y = SINK, z = Jungle.TREE.z, yaw = Jungle.TREE.yaw, kind = "treehouse", make = treehousePieces })
	do
		local Z = Jungle.ZIP
		local cx, cz = (Z.a.x + Z.b.x) / 2, (Z.a.z + Z.b.z) / 2
		table.insert(out, {
			x = cx,
			y = SINK,
			z = cz,
			yaw = 0,
			kind = "zipline",
			make = function()
				return zipPieces(cx, cz)
			end,
		})
	end
	do
		local W = Island.FALLS
		table.insert(out, { x = W.x, y = SINK, z = W.z, yaw = math.atan2(W.ox, W.oz), kind = "falls", make = fallsPieces })
	end
	return Kit.dressSpots(out)
end

-- Whether (x, z) is on the jungle trail (within margin of its edge).
function Jungle.onTrail(x: number, z: number, margin: number?): boolean
	local d = Island.trail(x, z, Island.TRAIL_HALF + (margin or 0) + 1)
	return d ~= nil and d < Island.TRAIL_HALF + (margin or 0)
end

return Jungle
