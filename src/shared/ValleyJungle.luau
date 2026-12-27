--!strict
-- The Lost Valley's jungle (shared/LostValley): big canopy trees, palms, bananas, bamboo, ferns and
-- flowers over all its floor but the paths, the river and the places (shared/ValleyPlaces,
-- shared/ValleyTemple), thickest under the cliffs. As spots for client/Farmland in CELL squares, whose
-- simple far shapes show from anywhere in the valley, so the first look from the ledge is over a full
-- green canopy. Plain arithmetic, for the tests and the preview tools.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Valley = shared("LostValley")
local Kit = shared("IslandKit")
local Island = shared("IslandJungle")
local Places = shared("ValleyPlaces")

local Jungle = {}

type Out = { { [string]: any } }
export type Plant = { x: number, z: number, y: number, kind: string, seed: number, sc: number }

local hash = Kit.hash
local box, blade = Kit.box, Kit.blade
local SINK = 0.6
local GRID = 17
local CELL = 144
Jungle.CELL = CELL

local function round(x: number, z: number, p: { [string]: number }, r: number): boolean
	return (x - p.x) ^ 2 + (z - p.z) ^ 2 < r * r
end

-- Whether (x, z) is under the last of the Basilisk's leap (ValleyPlaces.leapAt), where it and the camera
-- behind it come down through where a crown would be.
local function landing(x: number, z: number, room: number): boolean
	local ax, _, az = Places.leapAt(0.72)
	local B = Places.LANDING
	local dx, dz = B.x - ax, B.z - az
	local t = math.clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
	return (x - ax - dx * t) ^ 2 + (z - az - dz * t) ^ 2 < (16 + room) ^ 2
end

-- Whether a plant reaching `room` may stand at (x, z).
function Jungle.clear(x: number, z: number, room: number): boolean
	if Valley.inward(x, z) < 16 then
		return false
	end
	local s = Valley.sample(x, z)
	if s.river < 44 + room or s.path < 3 + room then
		return false
	end
	local u, v = Valley.temple(x, z)
	local P = Valley.TEMPLE.plaza + 6 + room
	if (math.abs(u) < P and math.abs(v) < P) or (math.abs(u) < 48 + room and v > 0 and v < 460) then
		return false
	end
	local V = Valley
	if round(x, z, V.CAMP, 62 + room) or round(x, z, V.GLADE, 84 + room) or round(x, z, V.LEDGE, 50 + room) or round(x, z, V.SPRINGS, 52 + room) or round(x, z, V.RUINS, 60 + room) or round(x, z, V.POOL, V.POOL.r + 14 + room) or round(x, z, V.MOUTH :: any, 34 + room) or round(x, z, V.BEACH :: any, 48 + room) or round(x, z, Places.LOOKOUT, 21 + room) then
		return false
	end
	-- The fallen tree, end to end and round its roots.
	local A, B = Places.TREE.a, Places.TREE.b
	local dx, dz = B.x - A.x, B.z - A.z
	local t = math.clamp(((x - A.x) * dx + (z - A.z) * dz) / (dx * dx + dz * dz), 0, 1)
	return (x - A.x - dx * t) ^ 2 + (z - A.z - dz * t) ^ 2 > (24 + room) ^ 2
end

local cache: { Plant }? = nil
function Jungle.plants(): { Plant }
	if cache then
		return cache
	end
	local out: { Plant } = {}
	local W = Valley.R + 80
	for ix = math.floor((Valley.X - W) / GRID), math.ceil((Valley.X + W) / GRID) do
		for iz = math.floor((Valley.Z - W) / GRID), math.ceil((Valley.Z + W) / GRID) do
			local a, b = ix + 1000, iz + 1000
			local x = (ix + 0.5 + (hash(a, b + 3000) - 0.5) * 0.7) * GRID
			local z = (iz + 0.5 + (hash(a + 3000, b) - 0.5) * 0.7) * GRID
			local din = Valley.inward(x, z)
			if din < 16 then
				continue
			end
			local r = hash(a * 3 + 1, b * 7 + 2)
			-- (Every other square in both ways is a tree's: room for its crown.)
			local kind, room, sc
			if ix % 2 == 0 and iz % 2 == 0 then
				kind, room, sc = if r < 0.2 then "palm" else "tree", 11, 0.85 + 0.8 * hash(a, b + 7000) ^ 1.5
			elseif r < 0.52 then
				kind, room, sc = ({ "banana", "fern", "fern", "flowers", "bamboo", "banana" })[math.floor(r / 0.52 * 6) + 1], 2, 1
			else
				continue
			end
			if not Jungle.clear(x, z, room) or ((kind == "tree" or kind == "palm") and landing(x, z, room)) then
				if kind == "tree" and Jungle.clear(x, z, 0) then
					kind = "fern"
				else
					continue
				end
			end
			-- (Nothing stands on a steep bank.)
			local h = Valley.sample(x, z).h
			if math.abs(Valley.sample(x + 5, z).h - h) > 4 or math.abs(Valley.sample(x, z + 5).h - h) > 4 then
				continue
			end
			table.insert(out, { x = x, z = z, y = h, kind = kind, seed = a * 7919 + b * 104729, sc = sc })
		end
	end
	cache = out
	return out
end

local LEAF = { { "#2f7d32", "#3b8f3a" }, { "#276b2c", "#33803a" }, { "#3a8a35", "#2c7530" } }

local function plant(out: Out, p: Plant, cx: number, cz: number)
	local x, z, g = p.x - cx, p.z - cz, p.y
	local list: Out = {}
	if p.kind == "tree" then
		Island.canopyTree(list, x, g, z, p.seed, p.sc)
	elseif p.kind == "palm" then
		Kit.palm(list, x, g - 0.8, z, p.seed, hash(p.seed, 9) * math.pi * 2, 1.25)
	elseif p.kind == "banana" then
		Island.banana(list, x, g, z, p.seed)
	elseif p.kind == "bamboo" then
		Island.bamboo(list, x, g, z, p.seed)
	elseif p.kind == "flowers" then
		Island.flowerBush(list, x, g, z, p.seed)
	else
		Island.fern(list, x, g, z, p.seed)
	end
	-- (Seen from right across the valley, so the far shapes are few: a tree is a trunk and two clumps
	-- of leaves, a palm its crown, the undergrowth the ground's own green.)
	for _, q in list do
		if q.lod == "mid" then
			continue
		elseif q.lod == "both" then
			q.lod = "near"
		end
		table.insert(out, q)
	end
	if p.kind == "tree" then
		local k = p.sc
		local H = (34 + 10 * hash(p.seed, 2)) * k
		local c = LEAF[p.seed % 3 + 1]
		box(out, "FarTrunk", "Cylinder", x, g + H * 0.36, z, H * 0.74, 3 * k, 3 * k, "#6e5f4e", "Wood", { lod = "mid", rz = math.pi / 2 })
		box(out, "FarCrown", "Egg", x, g + H * 0.72 + 3.6 * k, z, 25 * k, 10 * k, 23 * k, c[1], "Grass", { lod = "mid", ry = p.seed % 7 })
		box(out, "FarCrown", "Egg", x + 4 * k, g + H * 0.72 + 7 * k, z - 3 * k, 14 * k, 7 * k, 15 * k, c[2], "Grass", { lod = "mid" })
	elseif p.kind == "palm" then
		local H = 36
		box(out, "FarTrunk", "Cylinder", x, g + H * 0.45, z, H * 0.9, 2, 2, "#8a6a48", "Wood", { lod = "mid", rz = math.pi / 2 })
		for i = 0, 2 do
			box(out, "FarFrond", "Egg", x, g + H * 0.92, z, 23, 1.6, 4.4, "#3aa046", "Grass", { lod = "mid", ry = i * math.pi / 3 })
		end
	end
end

-- Tufts of grass, small flowers and fallen leaves by the paths' edges.
local function pathside(out: Out, x0: number, z0: number, cx: number, cz: number)
	for i = 0, 130 do
		local x, z = x0 + hash(i, math.floor(x0)) * CELL, z0 + hash(math.floor(z0), i + 200) * CELL
		if Valley.inward(x, z) < 20 then
			continue
		end
		local s = Valley.sample(x, z)
		if s.path < 1 or s.path > 14 or s.river < 42 then
			continue
		end
		local r = hash(i, 77)
		if r < 0.62 then
			for b = 0, 3 do
				local a = b * 1.6 + i
				blade(out, "ValleyGrass", { x - cx, s.h - 0.1, z - cz }, { x + math.sin(a) * 0.9 - cx, s.h + 1.7 + hash(i, b), z + math.cos(a) * 0.9 - cz }, 0.42, 0.2, 0, if b % 2 == 0 then "#5fae44" else "#4a9c40", "Grass", { lod = "fine" })
			end
		else
			box(out, "ValleyBloomStem", "Block", x - cx, s.h + 0.5, z - cz, 0.14, 1.2, 0.14, "#4a9c40", "Grass", { lod = "fine" })
			box(out, "ValleyBloom", "Egg", x - cx, s.h + 1.2, z - cz, 0.9, 0.5, 0.9, ({ "#ff8fb1", "#ffd25e", "#ffffff", "#c58bff" })[i % 4 + 1], "SmoothPlastic", { lod = "fine" })
		end
	end
end

function Jungle.spots(): { any }
	local cells: { [number]: { Plant } } = {}
	local keys = {}
	for _, p in Jungle.plants() do
		local key = (math.floor(p.x / CELL) + 1000) * 4096 + math.floor(p.z / CELL) + 1000
		if not cells[key] then
			cells[key] = {}
			table.insert(keys, key)
		end
		table.insert(cells[key], p)
	end
	table.sort(keys)
	local out = {}
	for _, key in keys do
		local list = cells[key]
		local x0 = math.floor(list[1].x / CELL) * CELL
		local z0 = math.floor(list[1].z / CELL) * CELL
		local cx, cz = x0 + CELL / 2, z0 + CELL / 2
		table.insert(out, {
			x = cx,
			y = SINK,
			z = cz,
			yaw = 0,
			kind = "valleyjungle",
			city = true,
			far = true,
			valley = true,
			make = function()
				local pieces: Out = {}
				for _, p in list do
					plant(pieces, p, cx, cz)
				end
				pathside(pieces, x0, z0, cx, cz)
				return pieces
			end,
		})
	end
	return out
end

return Jungle
