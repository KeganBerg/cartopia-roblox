--!strict
-- Mango Key's ground (Kegan, 2026-12-24: "I hate how ugly and barren looking the ground is"), in
-- two layers, both off the roads, the jungle trail, Port Sol, the landmarks and the coast spots:
--
-- 1. Cover.spots(): plants and rocks over the island's open land for client/Farmland, as the
--    jungle's are (shared/IslandJungle): flowering hibiscus bushes, ferns, agaves, young palms,
--    banana plants, tall feathery grass and mossy boulders on the grass; sea grape bushes and
--    beach morning glory along the top of the sand. Spots { x, y, z, yaw, make } in CELL squares.
-- 2. Cover.cell(ix, iz): the close-up cover right round the player (client/Farmland draws it as it
--    draws shared/GroundCover on the mainland): grass clumps (taller and thicker on the lush
--    LeafyGrass patches), little flower patches, heliconias, low leafy patches, stones, fallen
--    palm fronds, coconuts under the palms; beach grass, shells, starfish, driftwood and seaweed on
--    the sand; leaf litter and mushrooms under the jungle. Pieces in the world's frame (u = x,
--    v = z, y the ground's height), all "near", nothing to bump into.
--
-- Plain arithmetic (no Roblox calls), so the tests and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Coast = shared("IslandCoast")
local Exit = shared("FathomExit")
local Jungle = shared("IslandJungle")

local Cover = {}

type Piece = { [string]: any }
type Out = { Piece }

Cover.CELL = 64 -- the close-up cover's squares
local SPOT_CELL = 128 -- the plants' spots
local GRID = 22 -- one plant may stand in each GRID square
local SINK = 0.6
local HALF_PI = math.pi / 2
local hash = Kit.hash
local box, rod, blade = Kit.box, Kit.rod, Kit.blade

local LUSH = { "#58a83c", "#4f9e35", "#66b046", "#5aa43a" }
local GREEN = { "#7cc04a", "#8fcc58", "#6fb847", "#9ccf5e" }
local DRY = { "#a6a15a", "#b5ac66", "#93945a" }
local DUNE = { "#a9b06a", "#94a35a", "#b8b878" }
local BLOOMS = { "#ffffff", "#ffd54f", "#ff6f91", "#c77dff", "#ff8a3d", "#ffe4f0" }
local STONE = { "#8f8a80", "#a09a8e", "#7f7b73" }
local LAVA_STONE = { "#4a4644", "#3e3a38", "#57524e" }
local SHELL = { "#fff4e6", "#ffd9c7", "#f7e7c4", "#ffc2c7" }
local COCONUT = "#5a3f22"

-- ---- Where things may go -------------------------------------------------------------------------

export type Ground = { x: number, z: number, y: number, mat: string, shore: number, jungle: number }

-- The ground at (x, z) for something of reach `room` to stand on, or nil where nothing goes: the sea
-- and the falls' pool, Port Sol, the roads, the trail, the landmarks and coast spots, the volcano's
-- bare top and lava, the Sunset Lookout.
local function ground(x: number, z: number, room: number): Ground?
	if not Island.inBox(x, z, -20) then
		return nil
	end
	local s = Island.sample(x, z)
	if s.h < Island.WATER + 0.3 or (s.water and s.water > s.h - 0.2) then
		return nil
	end
	if s.town > 0.02 or s.mat == "Asphalt" or s.mat == "CrackedLava" then
		return nil
	end
	if not Jungle.clear(x, z, room) or Coast.onLookout(x, z, room + 3) then
		return nil
	end
	if Exit.road(x, z, room) then
		return nil -- (Fathom's tunnel comes up here: shared/FathomExit)
	end
	return { x = x, z = z, y = s.h, mat = s.mat, shore = s.shore, jungle = Island.jungleWeight(x, z) }
end
Cover.ground = ground

-- The open places that read bare from the road (the airfield, the plantation, the Buggy Dunes and the
-- reef's shore): more plants round them. Play-test, 2026-12-24.
local function openPlace(x: number, z: number): boolean
	if Island.airstrip(x, z) < 90 or Island.plantation(x, z) < 70 or Island.inDunes(x, z, 60) then
		return true
	end
	local ru, rv = Island.frameLocal(Island.REEF_FRAME, x, z)
	return math.abs(ru) < 170 and rv > 60 and rv < 160
end

-- The coast's palms (shared/IslandCoast) by 40-stud square, for what lies under them and to keep the
-- plants off their trunks.
local PALM_SQ = 40
local palmIndex: { [number]: { any } }? = nil
local function palmsNear(x: number, z: number): { any }
	if not palmIndex then
		local idx: { [number]: { any } } = {}
		for _, p in Coast.palms() do
			local key = math.floor(p.x / PALM_SQ) * 8192 + math.floor(p.z / PALM_SQ)
			idx[key] = idx[key] or {}
			table.insert(idx[key], p)
		end
		palmIndex = idx
	end
	local out = {}
	local ix, iz = math.floor(x / PALM_SQ), math.floor(z / PALM_SQ)
	for dx = -1, 1 do
		for dz = -1, 1 do
			for _, p in (palmIndex :: any)[(ix + dx) * 8192 + iz + dz] or {} do
				table.insert(out, p)
			end
		end
	end
	return out
end
local function offPalms(x: number, z: number, r: number): boolean
	for _, p in palmsNear(x, z) do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < r * r then
			return false
		end
	end
	return true
end

-- ---- The close-up pieces -------------------------------------------------------------------------

-- A clump of `n` tapering blades (wedges, tips up) fanning out from (x, y, z), each leaning out its
-- own way, two shades.
local function clump(out: Out, x: number, y: number, z: number, seed: number, n: number, tall: number, lean0: number, colour: string, tip: string, width: number?)
	local turn = hash(seed, 1) * math.pi * 2
	for b = 1, n do
		local a = turn + b * (math.pi * 2 / n) + (hash(seed, 10 + b) - 0.5) * 0.9
		local h = tall * (0.62 + 0.38 * hash(seed, 20 + b))
		local lean = lean0 + 0.3 * hash(seed, 30 + b)
		local ry = a - HALF_PI
		local up = { math.sin(-lean) * math.sin(ry), math.cos(lean), math.sin(-lean) * math.cos(ry) }
		local foot = 0.3
		table.insert(out, {
			n = "Blade",
			s = "Wedge",
			u = x + math.cos(a) * 0.15 + up[1] * (h / 2 - foot),
			y = y + up[2] * (h / 2 - foot),
			v = z - math.sin(a) * 0.15 + up[3] * (h / 2 - foot),
			w = 0.12,
			h = h,
			d = width or 0.5,
			ry = ry,
			rx = -lean,
			c = if b % 2 == 0 then tip else colour,
			m = "Grass",
		})
	end
end

-- A little flower patch: a low leafy cushion with blooms dotted on it (yellow hearts on the big ones).
local function flowers(out: Out, g: Ground, seed: number)
	local k = 0.8 + 0.5 * hash(seed, 1)
	box(out, "FlowerLeaves", "Egg", g.x, g.y + 0.45 * k, g.z, 2.6 * k, 1.6 * k, 2.3 * k, LUSH[seed % #LUSH + 1], "Grass", { ry = hash(seed, 2) * math.pi })
	local col = BLOOMS[seed % #BLOOMS + 1]
	for f = 0, 4 do
		local a = hash(seed, 10 + f) * math.pi * 2
		local r = (0.2 + 0.75 * hash(seed, 20 + f)) * k
		local bx, bz = g.x + math.cos(a) * r, g.z + math.sin(a) * r
		-- (On the cushion's skin: higher toward its middle.)
		local by = g.y + 0.45 * k + 0.8 * k * math.sqrt(math.max(0, 1 - (r / (1.25 * k)) ^ 2))
		box(out, "Bloom", "Egg", bx, by, bz, 0.9, 0.3, 0.9, col, "SmoothPlastic", { rx = 0.25, ry = a })
		if f < 3 then
			box(out, "BloomHeart", "Ball", bx, by + 0.13, bz, 0.28, 0.28, 0.28, "#ffcf33", "SmoothPlastic")
		end
	end
end

-- A low rosette of broad leaves fanned out flat over the ground, tips lifted.
local function rosette(out: Out, g: Ground, seed: number)
	local k = 0.8 + 0.5 * hash(seed, 1)
	local spin = hash(seed, 2) * math.pi * 2
	local col = LUSH[seed % #LUSH + 1]
	for i = 0, 5 do
		local a = spin + i * (math.pi / 3) + (hash(seed, 10 + i) - 0.5) * 0.4
		local r = 0.75 * k
		box(out, "RosetteLeaf", "Egg", g.x + math.sin(a) * r, g.y + 0.2, g.z + math.cos(a) * r, 0.8 * k, 0.16, 1.7 * k, if i % 2 == 0 then col else "#6fb847", "Grass", { ry = a, rx = -0.25 })
	end
end

-- A heliconia: broad upright leaves and a stalk of bright beak-shaped bracts, red tipped yellow.
local function heliconia(out: Out, g: Ground, seed: number)
	local k = 0.85 + 0.35 * hash(seed, 1)
	local spin = hash(seed, 2) * math.pi * 2
	for i = 0, 2 do
		local a = spin + i * 2.1
		local fu, fv = math.sin(a), math.cos(a)
		local p0 = { g.x + fu * 0.2, g.y - 0.2, g.z + fv * 0.2 }
		local p1 = { g.x + fu * 0.9 * k, g.y + 2.6 * k, g.z + fv * 0.9 * k }
		local p2 = { g.x + fu * 1.9 * k, g.y + 4.2 * k, g.z + fv * 1.9 * k }
		blade(out, "HeliLeafStem", p0, p1, 0.2, 0, 0, "#4f8a32", "Grass")
		blade(out, "HeliLeaf", p1, p2, 1.1 * k, 0.15, 0, LUSH[(seed + i) % #LUSH + 1], "Grass")
	end
	local top = g.y + 3.4 * k
	rod(out, "HeliStalk", { g.x, g.y - 0.2, g.z }, { g.x, top, g.z }, 0.25, "#5f8f35", "Grass")
	for b = 0, 3 do
		local y = top - 0.45 - b * 0.7 * k
		local side = if b % 2 == 0 then 1 else -1
		local a = spin + HALF_PI
		box(out, "HeliBract", "Wedge", g.x + math.sin(a) * side * 0.45, y, g.z + math.cos(a) * side * 0.45, 0.35, 0.55, 1.0 * k, if b % 2 == 0 then "#e8362f" else "#f2552c", "SmoothPlastic", { ry = a + (if side > 0 then 0 else math.pi), rx = 0.3 })
	end
end

-- A dry palm frond lying on the ground: its stem and leaflets swept back either side.
local function frond(out: Out, x: number, z: number, seed: number)
	local a = hash(seed, 1) * math.pi * 2
	local L = 5.5 + 2.5 * hash(seed, 2)
	local du, dv = math.sin(a) * L / 2, math.cos(a) * L / 2
	local x0, z0, x1, z1 = x - du, z - dv, x + du, z + dv
	local y0, y1 = Island.sample(x0, z0).h + 0.1, Island.sample(x1, z1).h + 0.1
	local brown = if hash(seed, 3) < 0.5 then "#a8915a" else "#9a8550"
	rod(out, "FrondStem", { x0, y0, z0 }, { x1, y1, z1 }, 0.3, "#8a7346", "Wood")
	local ux, uz = (x1 - x0) / L, (z1 - z0) / L
	for i = 1, 5 do
		local t = 0.15 + i * 0.15
		local px, py, pz = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t
		local len = 2.6 * (1 - t * 0.5)
		for side = -1, 1, 2 do
			-- (Swept back toward the stem's foot, flat on the ground.)
			local ex = px + (-uz * side * 0.8 - ux * 0.6) * len
			local ez = pz + (ux * side * 0.8 - uz * 0.6) * len
			blade(out, "FrondLeaf", { px, py, pz }, { ex, Island.sample(ex, ez).h + 0.08, ez }, 0.35, 0, 0, brown, "Grass")
		end
	end
end

local function coconuts(out: Out, x: number, z: number, seed: number, n: number)
	for i = 1, n do
		local a = hash(seed, 40 + i) * math.pi * 2
		local cx, cz = x + math.cos(a) * 0.9 * i, z + math.sin(a) * 0.9 * i
		box(out, "Coconut", "Ball", cx, Island.sample(cx, cz).h + 0.35, cz, 1.1, 1.1, 1.1, if i == 3 then "#7a8a3a" else COCONUT, "SmoothPlastic")
	end
end

local function stone(out: Out, g: Ground, seed: number, colours: { string }, size: number)
	-- (On the ground as Roblox draws it, which on the volcano's steep slopes sits off Island.sample.)
	local y = Island.drawnHeight(g.x, g.z)
	box(out, "Stone", "Egg", g.x, y + size * 0.08, g.z, size * 1.3, size * 0.65, size, colours[seed % #colours + 1], "Slate", { ry = hash(seed, 2) * math.pi, rz = (hash(seed, 3) - 0.5) * 0.3 })
end

local function shell(out: Out, g: Ground, seed: number)
	local col = SHELL[seed % #SHELL + 1]
	if hash(seed, 1) < 0.25 then
		-- A starfish: five arms round a little middle.
		local col2 = if hash(seed, 2) < 0.5 then "#ff8a50" else "#f2a33a"
		local spin = hash(seed, 3) * math.pi * 2
		for i = 0, 4 do
			local a = spin + i * (math.pi * 2 / 5)
			box(out, "StarArm", "Wedge", g.x + math.sin(a) * 0.45, g.y + 0.06, g.z + math.cos(a) * 0.45, 0.32, 0.14, 0.8, col2, "SmoothPlastic", { ry = a + math.pi })
		end
		box(out, "StarMiddle", "Cylinder", g.x, g.y + 0.06, g.z, 0.16, 0.5, 0.5, col2, "SmoothPlastic", { rz = HALF_PI })
	else
		-- A scallop: a fan on the sand, its ribs lighter.
		box(out, "Shell", "Egg", g.x, g.y + 0.08, g.z, 0.8, 0.25, 0.7, col, "SmoothPlastic", { ry = hash(seed, 4) * math.pi })
		box(out, "ShellHinge", "Egg", g.x, g.y + 0.1, g.z, 0.35, 0.2, 0.3, "#ffffff", "SmoothPlastic")
	end
end

local function driftwood(out: Out, g: Ground, seed: number)
	local a = hash(seed, 1) * math.pi
	local L = 4 + 3 * hash(seed, 2)
	local du, dv = math.sin(a) * L / 2, math.cos(a) * L / 2
	local y0 = Island.sample(g.x - du, g.z - dv).h + 0.25
	local y1 = Island.sample(g.x + du, g.z + dv).h + 0.25
	local grey = if hash(seed, 3) < 0.5 then "#b9ab92" else "#a8997f"
	rod(out, "Driftwood", { g.x - du, y0, g.z - dv }, { g.x + du, y1, g.z + dv }, 0.6, grey, "Wood")
	local bx, bz = g.x + du * 0.3, g.z + dv * 0.3
	local ex, ez = bx + math.cos(a) * 1.8, bz - math.sin(a) * 1.8
	rod(out, "DriftBranch", { bx, (y0 + y1) / 2 + 0.05, bz }, { ex, Island.sample(ex, ez).h + 0.2, ez }, 0.3, grey, "Wood")
end

local function seaweed(out: Out, g: Ground, seed: number)
	for i = 0, 2 do
		local a = hash(seed, 10 + i) * math.pi
		local x, z = g.x + (hash(seed, 20 + i) - 0.5) * 2, g.z + (hash(seed, 30 + i) - 0.5) * 2
		box(out, "Seaweed", "Egg", x, g.y + 0.05, z, 0.5, 0.12, 2.0, if i == 1 then "#4f6b2a" else "#3b5a26", "Grass", { ry = a })
	end
end

local function litter(out: Out, g: Ground, seed: number)
	for i = 0, 2 do
		local x, z = g.x + (hash(seed, 10 + i) - 0.5) * 3, g.z + (hash(seed, 20 + i) - 0.5) * 3
		local col = ({ "#7a5e36", "#8f7440", "#5f6b2e", "#6e5232" })[(seed + i) % 4 + 1]
		box(out, "LeafLitter", "Egg", x, Island.sample(x, z).h + 0.04, z, 1.3, 0.12, 0.8, col, "Grass", { ry = hash(seed, 30 + i) * math.pi })
	end
end

local function mushrooms(out: Out, g: Ground, seed: number)
	for b = 0, 2 do
		local x, z = g.x + (b - 1) * 0.7, g.z + (hash(seed, 10 + b) - 0.5) * 0.9
		local h = 0.5 + 0.3 * hash(seed, 20 + b)
		box(out, "MushStalk", "Cylinder", x, g.y + h / 2, z, h, 0.25, 0.25, "#f2eee4", "SmoothPlastic", { rz = HALF_PI })
		box(out, "MushCap", "Egg", x, g.y + h, z, 0.8, 0.4, 0.8, if b == 1 then "#e07a2e" else "#c9a46a", "SmoothPlastic")
	end
end

-- The close-up cover in one CELL square (ix, iz).
function Cover.cell(ix: number, iz: number): Out
	local out: Out = {}
	local C = Cover.CELL
	local x0, z0 = ix * C, iz * C
	if not Island.inBox(x0 + C / 2, z0 + C / 2, C) then
		return out
	end
	local seed = ix * 92821 + iz * 68917 + 31
	local function spot(k: number, room: number): Ground?
		return ground(x0 + hash(seed, k) * C, z0 + hash(seed, k + 5000) * C, room)
	end
	-- 1. Grass: clumps all over, taller and thicker on the lush patches, dry tufts on bare ground and
	-- rock, beach grass along the top of the sand.
	for k = 1, 56 do
		local g = spot(k, 0)
		if not g then
			continue
		end
		local s = seed * 31 + k
		-- (Thick in drifts and thin between, tall in the drifts and short at their edges, so the
		-- tufts don't read as an even pattern: Studio look, 2026-12-24.)
		local drift = Island.fbm(g.x / 26, g.z / 26, 777, 2)
		local keep = hash(s, 9) < 0.2 + drift * 1.2
		local size = 0.55 + drift * 1.1 + 0.3 * hash(s, 8)
		if not keep and (g.mat == "LeafyGrass" or g.mat == "Grass") then
			continue
		end
		if g.mat == "LeafyGrass" then
			clump(out, g.x, g.y, g.z, s, 4 + k % 2, (1.8 + 1.0 * hash(s, 2)) * size, 0.25, LUSH[k % #LUSH + 1], "#9ad35e", 0.6)
		elseif g.mat == "Grass" then
			clump(out, g.x, g.y, g.z, s, 3 + k % 2, (1.3 + 0.8 * hash(s, 2)) * size, 0.3, GREEN[k % #GREEN + 1], "#b2dc6e")
		elseif g.mat == "Ground" or g.mat == "Rock" then
			if k % 2 == 0 then
				clump(out, g.x, g.y, g.z, s, 4, 1.2 + 0.8 * hash(s, 2), 0.4, DRY[k % #DRY + 1], "#7f9a4a")
			end
		elseif g.mat == "Sand" then
			if g.shore > Island.BEACH * 0.6 and k % 2 == 0 then
				clump(out, g.x, g.y, g.z, s, 6, 2.2 + 1.2 * hash(s, 2), 0.35, DUNE[k % #DUNE + 1], "#c9c48a", 0.35)
			end
		end
	end
	-- 2. Flowers, heliconias and low leafy patches on the grass.
	for k = 101, 106 do
		local g = spot(k, 1)
		if g and (g.mat == "Grass" or g.mat == "LeafyGrass") then
			flowers(out, g, seed * 7 + k)
		end
	end
	if hash(seed, 110) < 0.4 then
		local g = spot(111, 2)
		if g and (g.mat == "Grass" or g.mat == "LeafyGrass") and offPalms(g.x, g.z, 3) then
			heliconia(out, g, seed + 111)
		end
	end
	for k = 121, 123 do
		local g = spot(k, 1)
		if g and (g.mat == "Grass" or g.mat == "LeafyGrass" or g.mat == "Ground") then
			rosette(out, g, seed * 5 + k)
		end
	end
	-- 3. Stones: grey on the grass and bare ground, dark lava stones up the volcano.
	for k = 131, 138 do
		local g = spot(k, 1)
		-- (The second four only on the volcano's bare ground and rock.)
		if g and g.mat ~= "Sand" and (k < 135 or g.mat == "Rock" or g.mat == "Basalt" or g.mat == "Ground") then
			local s = seed * 3 + k
			local lava = g.mat == "Basalt" or g.mat == "Rock"
			stone(out, g, s, if lava then LAVA_STONE else STONE, 0.7 + (if lava then 2.0 else 1.2) * hash(s, 1))
		end
	end
	-- 4. Fallen fronds now and then on the open grass.
	if hash(seed, 140) < 0.35 then
		local g = spot(141, 4)
		if g and (g.mat == "Grass" or g.mat == "LeafyGrass") and offPalms(g.x, g.z, 3) then
			frond(out, g.x, g.z, seed + 141)
		end
	end
	-- 5. Under the coast's palms: coconuts and a dry frond.
	for _, p in palmsNear(x0 + C / 2, z0 + C / 2) do
		if p.x >= x0 and p.x < x0 + C and p.z >= z0 and p.z < z0 + C then
			local a = hash(p.seed, 77) * math.pi * 2
			local cx, cz = p.x + math.cos(a) * 3, p.z + math.sin(a) * 3
			if ground(cx, cz, 0) then
				coconuts(out, cx, cz, p.seed, 2 + math.floor(hash(p.seed, 78) * 2))
			end
			if hash(p.seed, 79) < 0.6 then
				local b = a + 2.4
				local fx, fz = p.x + math.cos(b) * 5, p.z + math.sin(b) * 5
				if ground(fx, fz, 3) then
					frond(out, fx, fz, p.seed + 3)
				end
			end
		end
	end
	-- 6. The beach: shells and starfish, seaweed at the water's edge, driftwood up the sand.
	for k = 151, 158 do
		local g = spot(k, 1)
		if g and g.mat == "Sand" then
			local s = seed * 11 + k
			if g.shore < 7 then
				seaweed(out, g, s)
			elseif g.shore < Island.BEACH * 0.7 then
				shell(out, g, s)
			elseif k % 4 == 0 and offPalms(g.x, g.z, 3) then
				driftwood(out, g, s)
			end
		end
	end
	-- 8. Round the open places: more flowers, leafy rosettes and heliconias on their grass.
	if openPlace(x0 + C / 2, z0 + C / 2) then
		for k = 171, 178 do
			local g = spot(k, 1)
			if g and (g.mat == "Grass" or g.mat == "LeafyGrass") then
				if k % 3 == 0 then
					rosette(out, g, seed * 5 + k)
				else
					flowers(out, g, seed * 7 + k)
				end
			end
		end
		for k = 181, 182 do
			local g = spot(k, 2)
			if g and (g.mat == "Grass" or g.mat == "LeafyGrass") and offPalms(g.x, g.z, 3) then
				heliconia(out, g, seed + k)
			end
		end
	end
	-- 7. Under the jungle: leaf litter and mushrooms.
	for k = 161, 164 do
		local g = spot(k, 2)
		if g and g.jungle > 0.4 and g.mat ~= "Sand" then
			if k == 164 then
				mushrooms(out, g, seed + k)
			else
				litter(out, g, seed * 13 + k)
			end
		end
	end
	for _, p in out do
		p.lod = "near"
	end
	return out
end

-- The extra-thick grass right round the player, in smaller DENSE squares (drawn closer in than
-- Cover.cell, and not at all on low graphics settings): short clumps over the grass, lush patches
-- and the top of the sand.
Cover.DENSE = 32
function Cover.dense(ix: number, iz: number): Out
	local out: Out = {}
	local C = Cover.DENSE
	local x0, z0 = ix * C, iz * C
	if not Island.inBox(x0 + C / 2, z0 + C / 2, C) then
		return out
	end
	local seed = ix * 51749 + iz * 86243 + 77
	for k = 1, 40 do
		local g = ground(x0 + hash(seed, k) * C, z0 + hash(seed, k + 5000) * C, 0)
		if not g then
			continue
		end
		local s = seed * 17 + k
		local drift = Island.fbm(g.x / 26, g.z / 26, 777, 2)
		local size = 0.55 + drift * 1.1 + 0.3 * hash(s, 8)
		if hash(s, 9) > 0.2 + drift * 1.2 and (g.mat == "LeafyGrass" or g.mat == "Grass") then
			continue
		end
		if g.mat == "LeafyGrass" then
			clump(out, g.x, g.y, g.z, s, 3, (1.5 + 0.8 * hash(s, 2)) * size, 0.3, LUSH[k % #LUSH + 1], "#9ad35e", 0.55)
		elseif g.mat == "Grass" then
			clump(out, g.x, g.y, g.z, s, 3, (1.0 + 0.6 * hash(s, 2)) * size, 0.35, GREEN[k % #GREEN + 1], "#b2dc6e")
		elseif g.mat == "Sand" and g.shore > Island.BEACH * 0.75 and k % 3 == 0 then
			clump(out, g.x, g.y, g.z, s, 4, 1.6 + 0.8 * hash(s, 2), 0.4, DUNE[k % #DUNE + 1], "#c9c48a", 0.35)
		elseif (g.mat == "Ground" or g.mat == "Rock") and k % 4 == 0 then
			clump(out, g.x, g.y, g.z, s, 3, 1.0 + 0.6 * hash(s, 2), 0.45, DRY[k % #DRY + 1], "#7f9a4a")
		end
	end
	for _, p in out do
		p.lod = "near"
	end
	return out
end

-- ---- The open land's plants ----------------------------------------------------------------------

export type Plant = { x: number, z: number, y: number, kind: string, seed: number }

-- An agave: stiff blue-green spikes up and out from a low heart, now and then a tall flower stalk.
local function agave(out: Out, x: number, g: number, z: number, seed: number)
	local k = 0.8 + 0.5 * hash(seed, 1)
	local spin = hash(seed, 2) * math.pi * 2
	box(out, "AgaveHeart", "Egg", x, g + 0.5 * k, z, 2.2 * k, 1.4 * k, 2.2 * k, "#6f8f5e", "Grass", { lod = "both" })
	for i = 0, 8 do
		local a = spin + i * (math.pi * 2 / 9)
		local up = 0.6 + 0.6 * ((i % 3) / 2)
		local L = (3.2 - up * 0.6) * k
		local p0 = { x + math.sin(a) * 0.3, g + 0.3, z + math.cos(a) * 0.3 }
		local p1 = { x + math.sin(a) * L * math.cos(up), g + 0.3 + L * math.sin(up), z + math.cos(a) * L * math.cos(up) }
		-- (Each spike a stiff plank, a shorter narrower one along its tip so it tapers.)
		local col = if i % 2 == 0 then "#7f9e6c" else "#6a8a5a"
		local mid = { p0[1] + (p1[1] - p0[1]) * 0.6, p0[2] + (p1[2] - p0[2]) * 0.6, p0[3] + (p1[3] - p0[3]) * 0.6 }
		blade(out, "AgaveLeaf", p0, mid, 0.85 * k, 0, 0, col, "Grass", { lod = "near" })
		blade(out, "AgaveTip", mid, p1, 0.4 * k, 0, 0, col, "Grass", { lod = "near" })
	end
	if hash(seed, 3) < 0.25 then
		local top = g + 9 * k
		rod(out, "AgaveSpike", { x, g + 1, z }, { x, top, z }, 0.35, "#7a8a4a", "Wood", { lod = "near" })
		for i = 0, 2 do
			box(out, "AgaveFlower", "Egg", x + (i - 1) * 0.6, top - 1.5 + i * 0.6, z, 1.1, 0.6, 1.1, "#e8c23a", "SmoothPlastic", { lod = "fine" })
		end
	end
end

-- Tall fountain grass: a dense spray of long arching blades from a low tussock, in two shades.
local function tallGrass(out: Out, x: number, g: number, z: number, seed: number, dry: boolean)
	local k = 0.8 + 0.4 * hash(seed, 1)
	local col = if dry then DRY[seed % #DRY + 1] else LUSH[seed % #LUSH + 1]
	box(out, "Tussock", "Egg", x, g + 0.1 * k, z, 1.8 * k, 0.7 * k, 1.8 * k, col, "Grass", { lod = "both" })
	local list: Out = {}
	clump(list, x, g, z, seed, 7, 4.4 * k, 0.35, col, if dry then "#c2b77a" else "#7fc04e", 0.7)
	clump(list, x, g, z, seed + 99, 5, 3.0 * k, 0.6, if dry then "#b0a666" else "#5aa83c", col, 0.6)
	for _, p in list do
		p.lod = "near"
		table.insert(out, p)
	end
end

-- A mossy boulder: two craggy near-cubes tipped over and half sunk, moss over the top (solid).
local function boulder(out: Out, x: number, g: number, z: number, seed: number)
	local size = 4 + 4 * hash(seed, 1)
	local turn = hash(seed, 2) * math.pi
	local tilt = (hash(seed, 3) - 0.5) * 0.3
	local low = math.min(g, Island.drawnHeight(x, z))
	for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		low = math.min(low, Island.drawnHeight(x + o[1] * size * 0.6, z + o[2] * size * 0.6))
	end
	local col = STONE[seed % #STONE + 1]
	box(out, "Boulder", "Block", x, low + size * 0.12, z, size, size * 0.85, size * 0.9, col, "Slate", { lod = "both", solid = true, ry = turn, rz = 0.6 + tilt, rx = 0.5 - tilt })
	box(out, "Boulder", "Block", x + math.cos(turn) * size * 0.45, low + size * 0.02, z - math.sin(turn) * size * 0.45, size * 0.7, size * 0.65, size * 0.65, STONE[(seed + 1) % #STONE + 1], "Slate", { lod = "near", solid = true, ry = turn + 0.9, rz = -0.55, rx = 0.7 })
	box(out, "BoulderMoss", "Egg", x, low + size * 0.5, z, size * 0.95, size * 0.3, size * 0.88, "#4f8a35", "Grass", { lod = "near", ry = turn })
	-- A third slab split off the other side, and stones fallen against its foot.
	local bx, bz = x - math.cos(turn) * size * 0.42, z + math.sin(turn) * size * 0.42
	box(out, "Boulder", "Block", bx, low + size * 0.05, bz, size * 0.55, size * 0.5, size * 0.6, STONE[(seed + 2) % #STONE + 1], "Slate", { lod = "near", solid = true, ry = turn - 0.7, rz = 0.45, rx = -0.6 })
	for i = 0, 2 do
		local a = turn + 1.3 + i * 1.9
		local r = size * 0.63
		local sz = size * (0.22 + 0.08 * hash(seed, 10 + i))
		local px, pz = x + math.cos(a) * r, z - math.sin(a) * r
		box(out, "BoulderStone", "Egg", px, Island.sample(px, pz).h + sz * 0.15, pz, sz * 1.4, sz * 0.8, sz, STONE[(seed + i) % #STONE + 1], "Slate", { lod = "fine", ry = a })
	end
end

-- A sea grape bush: short twisted trunks and big round leaves, a few turned red.
local function seaGrape(out: Out, x: number, g: number, z: number, seed: number)
	local k = 0.9 + 0.4 * hash(seed, 1)
	box(out, "GrapeBush", "Egg", x, g + 1.6 * k, z, 6 * k, 3.4 * k, 5 * k, "#4f8a36", "Grass", { lod = "both" })
	for i = 0, 2 do
		local a = hash(seed, 10 + i) * math.pi * 2
		rod(out, "GrapeTrunk", { x, g - 0.3, z }, { x + math.sin(a) * 2 * k, g + 2.4 * k, z + math.cos(a) * 2 * k }, 0.5, "#7a6450", "Wood", { lod = "near" })
	end
	for i = 0, 9 do
		local a = i * 0.63 + hash(seed, 20 + i)
		local el = 0.2 + 0.8 * hash(seed, 30 + i)
		local rx, rz = 2.8 * k * math.cos(el), 2.3 * k * math.cos(el)
		local lx, lz = x + math.sin(a) * rx, z + math.cos(a) * rz
		local ly = g + 1.6 * k + 1.55 * k * math.sin(el)
		box(out, "GrapeLeaf", "Cylinder", lx, ly, lz, 0.15, 1.7, 1.7, if i % 5 == 0 then "#b0483a" else "#5fa043", "Grass", { lod = "fine", rz = HALF_PI + (hash(seed, 40 + i) - 0.5) * 0.8, ry = a })
	end
end

-- Beach morning glory: a mat of trailing leaves over the sand with purple trumpet flowers.
local function morningGlory(out: Out, x: number, g: number, z: number, seed: number)
	local spin = hash(seed, 1) * math.pi * 2
	for i = 0, 3 do
		local a = spin + i * HALF_PI + (hash(seed, 10 + i) - 0.5) * 0.6
		local L = 4 + 3 * hash(seed, 20 + i)
		local ex, ez = x + math.sin(a) * L, z + math.cos(a) * L
		local ey = Island.sample(ex, ez).h
		rod(out, "GloryVine", { x, g + 0.1, z }, { ex, ey + 0.1, ez }, 0.18, "#4f7a32", "Grass", { lod = "near" })
		for l = 1, 3 do
			local t = l / 3.5
			local lx, lz = x + (ex - x) * t, z + (ez - z) * t
			local ly = g + (ey - g) * t
			box(out, "GloryLeaf", "Egg", lx, ly + 0.15, lz, 1.0, 0.18, 1.0, "#4f9a3a", "Grass", { lod = "near" })
			if (l + i) % 2 == 0 then
				box(out, "GloryFlower", "Cylinder", lx + 0.4, ly + 0.3, lz, 0.35, 0.8, 0.8, "#c04fd0", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
			end
		end
	end
	box(out, "GloryMat", "Egg", x, g + 0.2, z, 4, 0.6, 4, "#4a8f36", "Grass", { lod = "mid" })
end

local plantsCache: { Plant }? = nil
function Cover.plants(): { Plant }
	if plantsCache then
		return plantsCache
	end
	local out: { Plant } = {}
	local B = Island.BOX
	for ix = math.floor(B.x0 / GRID), math.ceil(B.x1 / GRID) do
		for iz = math.floor(B.z0 / GRID), math.ceil(B.z1 / GRID) do
			local x = (ix + 0.5 + (Island.hash(ix, iz, 601) - 0.5) * 0.8) * GRID
			local z = (iz + 0.5 + (Island.hash(ix, iz, 602) - 0.5) * 0.8) * GRID
			local r = Island.hash(ix, iz, 603)
			if r > 0.34 or Island.jungleWeight(x, z) > 0.4 then
				continue -- (the jungle plants its own: shared/IslandJungle)
			end
			local _, s = Island.natural(x, z)
			local beach = s < Island.BEACH + 8
			if s < Island.BEACH * 0.65 then
				continue -- (the sand by the water stays open)
			end
			local q = Island.hash(ix, iz, 604)
			local kind, room
			if beach then
				kind, room = if q < 0.6 then "seagrape" else "glory", (if q < 0.6 then 4 else 5)
			else
				kind = if q < 0.2 then "flowers" elseif q < 0.33 then "fern" elseif q < 0.46 then "agave" elseif q < 0.56 then "palm" elseif q < 0.63 then "banana" elseif q < 0.74 then "boulder" else "grass"
				room = if kind == "boulder" then 6 elseif kind == "palm" or kind == "banana" then 4 else 3
			end
			local g = ground(x, z, room)
			if not g or not offPalms(x, z, room + 3) then
				continue
			end
			if beach and g.mat ~= "Sand" and g.mat ~= "Grass" and g.mat ~= "LeafyGrass" then
				continue
			end
			if not beach then
				if g.mat == "Sand" then
					continue
				elseif g.mat == "Rock" or g.mat == "Ground" or g.mat == "Basalt" then
					-- (Up Mount Ember's lower slopes and on bare ground: boulders, agaves, dry grass.)
					if g.mat == "Basalt" then
						continue
					end
					kind = if q < 0.4 then "boulder" elseif q < 0.7 then "agave" else "drygrass"
				end
			end
			table.insert(out, { x = x, z = z, y = g.y, kind = kind, seed = ix * 7919 + iz * 104729 + 17 })
		end
	end
	plantsCache = out
	return out
end

local function plantPieces(out: Out, p: Plant, cx: number, cz: number)
	local list: Out = {}
	local x, z, g = p.x, p.z, p.y
	if p.kind == "flowers" then
		Jungle.flowerBush(list, x, g, z, p.seed)
	elseif p.kind == "fern" then
		Jungle.fern(list, x, g, z, p.seed)
	elseif p.kind == "agave" then
		agave(list, x, g, z, p.seed)
	elseif p.kind == "palm" then
		-- (A young palm, a third to half grown.)
		Kit.palm(list, x, g - 0.6, z, p.seed, nil, 0.4 + 0.15 * hash(p.seed, 5))
	elseif p.kind == "banana" then
		Jungle.banana(list, x, g, z, p.seed)
	elseif p.kind == "boulder" then
		boulder(list, x, g, z, p.seed)
	elseif p.kind == "seagrape" then
		seaGrape(list, x, g, z, p.seed)
	elseif p.kind == "glory" then
		morningGlory(list, x, g, z, p.seed)
	else
		tallGrass(list, x, g, z, p.seed, p.kind == "drygrass")
	end
	for _, q in list do
		q.u -= cx
		q.v -= cz
		table.insert(out, q)
	end
end

function Cover.spots(): { { [string]: any } }
	local out = {}
	local cells: { [number]: { Plant } } = {}
	local keys = {}
	for _, p in Cover.plants() do
		local key = (math.floor(p.x / SPOT_CELL) + 1000) * 4096 + math.floor(p.z / SPOT_CELL) + 1000
		if not cells[key] then
			cells[key] = {}
			table.insert(keys, key)
		end
		table.insert(cells[key], p)
	end
	table.sort(keys)
	for _, key in keys do
		local list = cells[key]
		local cx = (math.floor(list[1].x / SPOT_CELL) + 0.5) * SPOT_CELL
		local cz = (math.floor(list[1].z / SPOT_CELL) + 0.5) * SPOT_CELL
		table.insert(out, {
			x = cx,
			y = SINK,
			z = cz,
			yaw = 0,
			kind = "cover",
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
	return out
end

return Cover
