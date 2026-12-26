--!strict
-- The race venues' Roblox-only dressing (spots in shared/VenueDress), built into each drag strip
-- (client/DragStrip buildStrip) once, with it.
--
-- The crowd by the start and finish: detailed townspeople (client/Raceway folk) cheering,
-- waving and filming, where the web game's fans stand. On a phone or low settings, half as many.
-- Then each venue's own: Sunset Boardwalk's umbrellas and palms (beach).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spots = require(ReplicatedStorage.Shared:WaitForChild("VenueDress")) :: any
local Kit = require(ReplicatedStorage.Shared:WaitForChild("IslandKit")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Farmland = require(script.Parent:WaitForChild("Farmland")) :: any
local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local FarmProps = require(ReplicatedStorage.Shared:WaitForChild("FarmProps")) :: any
local DesertTown = require(ReplicatedStorage.Shared:WaitForChild("DesertTown")) :: any
local Catalog = require(ReplicatedStorage.Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local IslandSpots = require(ReplicatedStorage.Shared:WaitForChild("IslandSpots")) :: any
local DesertSites = require(ReplicatedStorage.Shared:WaitForChild("DesertSites")) :: any
local Players = game:GetService("Players")

local VenueDress = {}

-- What moves on the strip built last (VenueDress.step runs it each frame of a race): the fans, who
-- jump and cheer as the cars come past, and each venue's movers (boats across the bay, a tractor
-- in the field, a freight train past the mesas).
type Fan = { parts: { BasePart }, bases: { CFrame }, z: number, k: number, up: boolean }
-- (start: puts it somewhere new for the race about to run, so no two races look quite the same.)
type Mover = { start: (rng: Random) -> (), step: (t: number, dt: number) -> () }
local live: { into: Instance, fans: { Fan }, movers: { Mover }, t: number }? = nil

-- Pieces (shared/IslandKit's shape, in the strip's frame) as parts: the close-up shapes, and on a
-- phone without the smallest trimmings. A tree piece is one of the towns' trees (client/TownTrees);
-- `far`: seen only from a way off (no smallest trimmings, trees only their biggest pieces).
local function place(list: { any }, frame: CFrame, into: Instance, phone: boolean, far: boolean?)
	for _, p in list do
		local lod = p.lod
		if lod == "mid" or ((phone or far) and lod == "fine") then
			continue
		end
		if p.s == "Model" then
			local tree = TownTrees.build(p.tree, p.sc, { lite = far or phone, shadow = false })
			if tree then
				tree:PivotTo(frame * CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0))
				tree.Parent = into
			end
			continue
		end
		local part = Farmland.make(p, frame)
		if far then
			part.CastShadow = false
		end
		part.Parent = into
	end
end

-- Pieces drawn at the towns' size, k times as big (the venues are drawn 1.4 times the towns' size,
-- as the race cars and the fans are). Copies; the list is left as it was.
local function scaled(list: { any }, k: number): { any }
	local out = {}
	for _, p in list do
		local q = table.clone(p)
		q.u *= k
		q.v *= k
		q.y *= k
		q.w *= k
		q.h *= k
		q.d *= k
		if q.su then
			q.su *= k
		end
		if q.sy then
			q.sy *= k
		end
		if q.sc then
			q.sc *= k
		end
		if q.mesh then
			-- (An animal's piece: shared/Animals.)
			q.mk *= k
			q.mx *= k
			q.my *= k
			q.mz *= k
		end
		if q.wire then
			local w = table.clone(q.wire)
			w.u *= k
			w.v *= k
			w.y *= k
			q.wire = w
		end
		table.insert(out, q)
	end
	return out
end

-- The pieces of `list` (drawn about their own 0, 0, 0, facing -v), turned `yaw` and set at (x, y, z).
local function moved(list: { any }, x: number, y: number, z: number, yaw: number): { any }
	local c, s = math.cos(yaw), math.sin(yaw)
	local out = {}
	for _, p in list do
		local q = table.clone(p)
		q.u = x + p.u * c + p.v * s
		q.v = z - p.u * s + p.v * c
		q.y = y + p.y
		q.ry = yaw + (p.ry or 0)
		table.insert(out, q)
	end
	return out
end

-- A plain anchored part, no collisions, no clicks.
local function block(into: Instance, name: string, size: Vector3, cf: CFrame, color: string, mat: Enum.Material?, shape: string?): BasePart
	local p: BasePart
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if shape == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif shape == "Ball" then
			q.Shape = Enum.PartType.Ball
		elseif shape == "Egg" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = q
		end
		p = q
	end
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = into
	return p
end

local GRASS = { "#9cae5a", "#b3b56a", "#8aa04e", "#c2b979" }

-- A tuft of dune grass at `at` (its foot): a few thin blades fanning out.
local function tuft(into: Instance, at: CFrame, seed: number, k: number)
	local n = 5 + seed % 3
	for b = 0, n - 1 do
		local a = b / n * math.pi * 2 + seed
		local tilt = 0.35 + ((seed * 7 + b * 3) % 5) * 0.07
		local h = (2.2 + ((seed + b * 5) % 4) * 0.45) * k
		local cf = at * CFrame.Angles(0, a, 0) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, h / 2, 0)
		local blade = block(into, "DuneGrass", Vector3.new(0.35 * k, h, 0.12), cf, GRASS[(seed + b) % #GRASS + 1], Enum.Material.Grass)
		blade.CastShadow = false
	end
end

-- Sunset Boardwalk: striped umbrellas with loungers on the sand, coconut palms along the boardwalk,
-- low dunes with grass between the street and the umbrellas, the sand sloping up to the wet sand
-- and the sea (the web's sea sits a couple of studs above its beach: a hard step before), and a
-- headland with a lighthouse out across the bay, riding with the far horizon.
local SAND = -2 -- the beach's top
local SAND_COL = { "#e6cf98", "#dcc28a", "#ead6a4" }
local function beach(into: Instance, frame: CFrame, len: number, phone: boolean, far: Model?)
	local spots = Spots.beach(len)
	local m = Instance.new("Model")
	m.Name = "Beach"
	local out = {}
	-- The sand's top at x: flat, then up the bank to the wet sand by the sea.
	local bankFoot, bankTop = Spots.SHORE + 30, Spots.SHORE + 16
	local function sandAt(x: number): number
		return SAND + (Spots.WET_TOP - SAND) * math.clamp((bankFoot - x) / (bankFoot - bankTop), 0, 1)
	end
	for i, u in spots.umbrellas do
		Kit.umbrella(out, u.x, sandAt(u.x), u.z, -math.pi / 2 + ((i * 37) % 9 - 4) * 0.06, u.c + i)
	end
	for i, t in spots.palms do
		local lean = math.abs(t.lean) * 0.4 + 0.06
		Kit.palm(out, t.x, SAND, t.z, 300 + i, if t.lean >= 0 then math.pi / 2 else -math.pi / 2, t.h / 29, lean)
	end
	place(out, frame, m, phone)

	-- The bank up to the wet sand: wedges, high side toward the sea (a wedge's tall face is its +Z).
	local dressed = len + Spots.DRESS * Spots.S -- how far down the street the scenery runs
	local from, to = -400, dressed + 600
	local z = from
	while z < to do
		local l = math.min(800, to - z)
		local cf = frame * CFrame.new(Spots.SHORE + 16 + 7, SAND + (Spots.WET_TOP - SAND) / 2, z + l / 2) * CFrame.Angles(0, -math.pi / 2, 0)
		local bank = block(m, "SandBank", Vector3.new(l, Spots.WET_TOP - SAND, 14), cf, "#d8bd86", Enum.Material.Sand, "Wedge")
		bank.CastShadow = false
		z += l
	end

	-- Low dunes with grass, between the sidewalk and the umbrellas.
	local rng = Random.new(len + 17)
	z = -260
	local step = if phone then 110 else 70
	while z < dressed + 360 do
		local w, h, d = rng:NextNumber(9, 14), rng:NextNumber(2.4, 4.2), rng:NextNumber(26, 46)
		local x = -(Spots.EDGE + 3 + w / 2 + rng:NextNumber(0, 2))
		local cf = frame * CFrame.new(x, SAND - h * 0.2, z) * CFrame.Angles(0, rng:NextNumber(-0.15, 0.15), 0)
		local dune = block(m, "Dune", Vector3.new(w, h, d), cf, SAND_COL[rng:NextInteger(1, #SAND_COL)], Enum.Material.Sand, "Egg")
		dune.CastShadow = false
		for t = 1, if phone then 2 else 4 do
			local tz = rng:NextNumber(-d * 0.35, d * 0.35)
			local tx = rng:NextNumber(-w * 0.25, w * 0.25)
			-- (On the dune's curve: height above its foot falls off toward its edges.)
			local up = h * 0.8 * math.sqrt(math.max(0, 1 - (2 * tx / w) ^ 2 - (2 * tz / d) ^ 2)) - 0.2
			tuft(m, cf * CFrame.new(tx, up - h * 0.3, tz), t * 13 + math.floor(z), rng:NextNumber(0.8, 1.2))
		end
		z += step + rng:NextNumber(-15, 25)
	end

	-- Across the bay: a green headland on its rocks, and a striped lighthouse at its point. It rides
	-- with the far horizon (client/DragStrip moves that with the camera), so it stays out there.
	if far then
		local hz = Instance.new("Model")
		hz.Name = "Headland"
		local base = far:GetPivot()
		local function at(x: number, y: number, zz: number): CFrame
			return base * CFrame.new(x, y, zz)
		end
		local HX, HZ = -1050, 950
		for _, h in { { 0, 0, 520, 120, 360, "#5f7d3a" }, { -190, 40, 380, 170, 300, "#55733a" }, { 210, -70, 300, 90, 260, "#6b8a43" }, { -60, 150, 260, 210, 240, "#4f6b36" } } do
			block(hz, "Hill", Vector3.new(h[3], h[4], h[5]), at(HX + h[1], -h[4] * 0.18, HZ + h[2]), h[6], Enum.Material.Grass, "Egg").CastShadow = false
		end
		for r = 0, 6 do
			local a = r / 7 * math.pi * 2
			local s = 50 + (r * 37) % 40
			block(hz, "Rock", Vector3.new(s * 1.4, s * 0.6, s), at(HX + 240 + math.cos(a) * 60, 6, HZ - 120 + math.sin(a) * 70) * CFrame.Angles(0, a, 0.2), "#7d7a74", Enum.Material.Slate, "Egg").CastShadow = false
		end
		-- The lighthouse: white tower with red bands, a gallery and a glowing lamp room.
		local LX, LZ, LY = HX + 250, HZ - 130, 18
		for band = 0, 5 do
			local col = if band % 2 == 0 then "#f4f1ea" else "#d84a3a"
			local dia = 22 - band * 1.4
			block(hz, "Tower", Vector3.new(12, dia, dia), at(LX, LY + 6 + band * 12, LZ) * CFrame.Angles(0, 0, math.pi / 2), col, Enum.Material.SmoothPlastic, "Cylinder").CastShadow = false
		end
		block(hz, "Gallery", Vector3.new(2, 20, 20), at(LX, LY + 79, LZ) * CFrame.Angles(0, 0, math.pi / 2), "#3a3f44", Enum.Material.Metal, "Cylinder").CastShadow = false
		local lamp = block(hz, "Lamp", Vector3.new(9, 11, 11), at(LX, LY + 85, LZ) * CFrame.Angles(0, 0, math.pi / 2), "#fff2b0", Enum.Material.Neon, "Cylinder")
		lamp.CastShadow = false
		block(hz, "Cap", Vector3.new(7, 13, 13), at(LX, LY + 92.5, LZ) * CFrame.Angles(0, 0, math.pi / 2), "#d84a3a", Enum.Material.SmoothPlastic, "Cylinder").CastShadow = false
		hz.Parent = far
	end
	m.Parent = into
end


local GROUND = -2 -- the venues' ground (the web's ground plane, a little under the street)
local SCALE = 1.4 -- the venues against the towns (client/DragStrip: race cars are drawn 1.4x)

-- A row of the towns' trees (client/TownTrees) along x = `x` (give or take `spread`), every `step`
-- studs (give or take) from z0 to z1, now and then left out for a gap; `far`: only their biggest
-- pieces.
local function treeRow(into: Instance, frame: CFrame, rng: Random, x: number, spread: number, z0: number, z1: number, step: number, far: boolean)
	local z = z0
	while z < z1 do
		if rng:NextNumber() > 0.18 then
			local kind = if rng:NextNumber() < 0.55 then "pine" else "oak"
			local tree = TownTrees.build(kind, SCALE * rng:NextNumber(0.9, 1.35), { lite = far, shadow = false })
			if tree then
				tree:PivotTo(frame * CFrame.new(x + rng:NextNumber(-spread, spread), GROUND, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
				tree.Parent = into
			end
		end
		z += step * rng:NextNumber(0.7, 1.3)
	end
end

-- Low drifts along a fence or shoulder at x = `x` (give or take), from z0 to z1: snow in winter,
-- or sand in the desert, so the ground swells into the scenery instead of meeting it in a hard line.
local function drifts(into: Instance, frame: CFrame, rng: Random, x: number, spread: number, z0: number, z1: number, step: number, colors: { string }, mat: Enum.Material, size: number)
	local z = z0
	while z < z1 do
		local w, h, d = rng:NextNumber(10, 18) * size, rng:NextNumber(2, 3.6) * size, rng:NextNumber(30, 60) * size
		local cf = frame * CFrame.new(x + rng:NextNumber(-spread, spread), GROUND - h * 0.25, z) * CFrame.Angles(0, rng:NextNumber(-0.12, 0.12), 0)
		block(into, "Drift", Vector3.new(w, h, d), cf, colors[rng:NextInteger(1, #colors)], mat, "Egg").CastShadow = false
		z += step * rng:NextNumber(0.7, 1.3)
	end
end

local COWS = { { "#fafafa", "#1f1f1f" }, { "#8a5a3c", "#f3ece2" }, { "#f3ece2", "#7a4b2e" } }
local SNOW = { "#f4f7fa", "#e8eef3", "#eef3f7" }

-- Meadowbrook Farm (RaceVenues Farm, drawn `len + DRESS` long): the web's box cows, scarecrow and
-- hay bales give way to the farms' own detailed ones (shared/FarmProps); snow drifts along the
-- fences in winter; rows of the towns' trees behind the pasture and the corn, and two whole
-- farmsteads out past them, so the fields run into farmland instead of empty ground.
local function farm(into: Instance, frame: CFrame, len: number, phone: boolean, _far: Model?)
	local season = Catalog.SEASON
	local winter = season == "winter"
	local m = Instance.new("Model")
	m.Name = "Farm"
	local dressed = len + Spots.DRESS * Spots.S
	local lenW = dressed / Spots.S
	local E = Spots.EDGE
	local rng = Random.new(41)
	-- (A farmstead's pieces stand FarmProps.SINK into its ground; the farms' animals and props drawn
	-- on their own stand on it.)
	local sink = GROUND - FarmProps.SINK * SCALE
	-- Where the web's barn and pond stand (web units along the street: RaceVenues Farm).
	local barnZ, pondZ = lenW * 0.62 * Spots.S, lenW * 0.86 * Spots.S
	local function clear(z: number): boolean
		return math.abs(z - barnZ) > 90 and math.abs(z - pondZ) > 70
	end

	local out = {}
	-- Cows grazing all down the pasture (clear of the farmhouse yard), so they're in sight from the
	-- start line to past the finish.
	local yardZ = lenW * 0.32 * Spots.S
	local cows = if phone then 8 else 14
	for i = 1, cows do
		local z = rng:NextNumber(15, lenW + 20) * Spots.S
		if clear(z) and math.abs(z - yardZ) > 70 then
			local pick = COWS[rng:NextInteger(1, #COWS)]
			local cow = scaled(FarmProps.cowPieces(pick[1], pick[2], true), SCALE)
			for _, p in moved(cow, E + rng:NextNumber(42, 95), GROUND - 0.2, z, rng:NextNumber(0, math.pi * 2)) do
				table.insert(out, p)
			end
		end
	end
	-- Round bales along the pasture fence (the web leaves the stretch by the farmhouse clear),
	-- now and then a stack.
	local z = -80
	while z < dressed + 300 do
		if (z < lenW * 0.25 * Spots.S or z > lenW * 0.48 * Spots.S) and clear(z) then
			local list = FarmProps.gallery(if rng:NextNumber() < 0.25 then "bales" else "bale", season)
			for _, p in moved(scaled(list, SCALE), E + rng:NextNumber(20, 40), GROUND - 0.2, z, rng:NextNumber(0, math.pi)) do
				table.insert(out, p)
			end
		end
		z += rng:NextNumber(70, 150) * (if phone then 1.6 else 1)
	end
	-- A scarecrow minding the corn (where the web's stood).
	for _, p in moved(scaled(FarmProps.gallery("scarecrow", season), SCALE), -(E + 41), GROUND - 0.2, lenW * 0.4 * Spots.S, math.pi / 2) do
		table.insert(out, p)
	end
	place(out, frame, m, phone)

	-- Two farmsteads out past the trees (house, barn, silos, yard), facing the street.
	do
		local yards = { { "dairy", 1, lenW * 0.18 }, { "hay", -1, lenW * 0.68 } }
		for i, y in yards do
			local list = scaled(FarmProps.pieces(y[1], 900 + i * 37, season), SCALE)
			place(moved(list, y[2] * (E + 330), sink, y[3] * Spots.S, y[2] * math.pi / 2), frame, m, phone, true)
		end
	end

	-- Trees: a row behind the pasture and the corn (past the web's own), and copses further out.
	local trees = Instance.new("Model")
	trees.Name = "Trees"
	local step = if phone then 70 else 44
	for _, side in { -1, 1 } do
		treeRow(trees, frame, rng, side * (E + 215), 30, -300, dressed + 900, step, false)
		treeRow(trees, frame, rng, side * (E + 560), 120, -200, dressed + 1400, step * 1.8, true)
	end
	trees.Parent = m

	-- Snow drifting against both fences and along the corn's edge in winter.
	if winter then
		local dstep = if phone then 110 else 65
		for _, side in { -1, 1 } do
			drifts(m, frame, rng, side * (E + 7), 2, -150, dressed + 400, dstep, SNOW, Enum.Material.Snow, 0.8)
		end
		drifts(m, frame, rng, E + 120, 40, -150, dressed + 400, dstep * 1.5, SNOW, Enum.Material.Snow, 1.4)
		-- The cornfield under snow (RaceVenues Farm: 13 rows 0.62 apart from EDGE + 1.1, on its
		-- ploughed ground from 12 before the start to 40 past the dressed end): a blanket of snow
		-- over the whole field, soft rounded ridges along the rows, and clumps of dry cut stalks
		-- poking through near the street.
		local z0, z1 = -12 * Spots.S, dressed + 40 * Spots.S
		local x0, x1 = -(E + 0.7 * Spots.S), -(E + 9.2 * Spots.S)
		local zz = z0
		while zz < z1 do
			local l = math.min(2000, z1 - zz)
			block(m, "FieldSnow", Vector3.new(x0 - x1, 0.4, l), frame * CFrame.new((x0 + x1) / 2, 0.62, zz + l / 2), "#e9eef2", Enum.Material.Snow).CastShadow = false
			zz += l
		end
		for row = 0, 12, 2 do
			local x = -(E + (1.1 + row * 0.62) * Spots.S)
			zz = z0
			while zz < z1 do
				local l = math.min(400, z1 - zz)
				block(m, "FurrowRidge", Vector3.new(4.2, 1.6, l), frame * CFrame.new(x, 0.75, zz + l / 2), "#f4f7fa", Enum.Material.Snow, "Egg").CastShadow = false
				zz += l
			end
		end
		if not phone then
			local stalk = { "#b59a64", "#a88b55", "#c2a874" }
			for row = 1, 12, 2 do
				local x = -(E + (1.1 + row * 0.62) * Spots.S)
				zz = z0 + rng:NextNumber(0, 30)
				while zz < len + 400 do
					for b = 0, 2 do
						local h = rng:NextNumber(1.6, 2.8)
						local cf = frame * CFrame.new(x + rng:NextNumber(-1, 1), 0.7, zz + b * 0.9) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 3), rng:NextNumber(-0.25, 0.25)) * CFrame.new(0, h / 2, 0)
						block(m, "Stalk", Vector3.new(0.45, h, 0.45), cf, stalk[rng:NextInteger(1, 3)], Enum.Material.Wood).CastShadow = false
					end
					zz += rng:NextNumber(26, 44)
				end
			end
		end
	end
	m.Parent = into
end

local SAND = { "#d9a46c", "#d29a62", "#deb07a" }

-- Dusty Mesa (RaceVenues Desert, drawn `len + DRESS` long): the towns' ribbed saguaros (shared/
-- DesertTown) in the web's saguaros' spots, with barrel cactus, prickly pear and a tumbleweed
-- caught here and there between them, and low sand drifts swelling up off the flat ground.
local function desert(into: Instance, frame: CFrame, len: number, phone: boolean, _far: Model?)
	local m = Instance.new("Model")
	m.Name = "Desert"
	local spots = Spots.desert(len)
	local dressed = len + Spots.DRESS * Spots.S
	local E = Spots.EDGE
	local rng = Random.new(9)
	local out = {}
	for i, c in spots.saguaros do
		-- (None on the railway line: desertLife.)
		if (phone and i % 3 == 0) or math.abs(c.x - Spots.RAIL_X) < 14 then
			continue
		end
		-- (The towns' saguaro stands 14 to 20 studs: sized to the web's.)
		DesertTown.saguaro(out, c.x, GROUND, c.z, 500 + i, c.h / 17)
		-- A smaller cactus or a tumbleweed at its foot, now and then.
		local roll = rng:NextNumber()
		local ox, oz = rng:NextNumber(5, 12) * (if rng:NextNumber() < 0.5 then -1 else 1), rng:NextNumber(-12, 12)
		local x = c.x + ox
		if math.abs(x) > E + 6 and math.abs(x - Spots.RAIL_X) > 12 then
			if roll < 0.35 then
				DesertTown.barrelCactus(out, x, GROUND, c.z + oz, 600 + i)
			elseif roll < 0.6 then
				DesertTown.pricklyPear(out, x, GROUND, c.z + oz, 700 + i)
			elseif roll < 0.72 then
				DesertTown.tumbleweed(out, x, GROUND, c.z + oz, 800 + i)
			end
		end
	end
	place(out, frame, m, phone)
	-- Low sand drifts on both sides, past the shoulders and out among the mesas.
	local dstep = if phone then 120 else 70
	for _, side in { -1, 1 } do
		drifts(m, frame, rng, side * (E + 40), 14, -150, dressed + 400, dstep, SAND, Enum.Material.Sand, 1.1)
		drifts(m, frame, rng, side * (E + 150), 60, -150, dressed + 600, dstep * 1.4, SAND, Enum.Material.Sand, 2.2)
	end
	m.Parent = into
end

-- A model of `list` (pieces drawn about 0, 0, 0 in the strip's frame) that a mover can put
-- anywhere along the strip: its pivot is the strip's frame, so PivotTo(frame * offset) moves it.
local function rig(into: Instance, name: string, list: { any }, frame: CFrame, phone: boolean): Model
	local m = Instance.new("Model")
	m.Name = name
	place(list, frame, m, phone, true)
	m.WorldPivot = frame
	m.Parent = into
	return m
end

local function addMover(start: (rng: Random) -> (), step: (t: number, dt: number) -> ())
	if live then
		table.insert(live.movers, { start = start, step = step })
	end
end

-- Fishing boats crossing a bay: `lanes` of { x, scale, speed } (studs, studs a second along +z or
-- back), bobbing on water whose top is `sea`, from z0 to z1 and round again (out of sight, far
-- behind the camera or lost in the haze ahead).
local BOATS = { "#e53935", "#1e88e5", "#fdd835", "#43a047" }
local function boats(into: Instance, frame: CFrame, phone: boolean, lanes: { { number } }, sea: number, z0: number, z1: number)
	for i, ln in lanes do
		local k = ln[2]
		local list = {}
		IslandSpots.boat(list, BOATS[(i - 1) % #BOATS + 1], 40 + i, i % 2 == 1)
		local m = rig(into, "Boat", moved(scaled(list, k), 0, sea - IslandSpots.BOAT_WATER * k, 0, 0), frame, phone)
		local z = z0 + (z1 - z0) * ((i * 0.37) % 1)
		local dir = if ln[3] >= 0 then 1 else -1
		addMover(function(rng: Random)
			-- (Somewhere ahead of the start line, where the race will see it.)
			z = rng:NextNumber(150, 1100)
		end, function(t: number, dt: number)
			z += ln[3] * dt
			if z > z1 then
				z = z0
			elseif z < z0 then
				z = z1
			end
			local bob = math.sin(t * 1.3 + i * 2) * 0.35 * k
			m:PivotTo(frame * CFrame.new(ln[1], bob, z) * CFrame.Angles(math.sin(t * 1.1 + i) * 0.03, if dir > 0 then 0 else math.pi, math.sin(t * 0.9 + i) * 0.05))
		end)
	end
end

-- ---- What moves at each venue (VenueDress.step) ---------------------------------------------------

-- Sunset Boardwalk: fishing boats crossing the bay, some with a mast, near and far.
local function beachLife(into: Instance, frame: CFrame, len: number, phone: boolean)
	local dressed = len + Spots.DRESS * Spots.S
	local lanes = if phone then { { Spots.SHORE - 230, 2.2, 9 }, { Spots.SHORE - 520, 3, -6 } } else { { Spots.SHORE - 170, 1.8, 11 }, { Spots.SHORE - 330, 2.4, -7 }, { Spots.SHORE - 560, 3, 5 } }
	boats(into, frame, phone, lanes, 0.625, -700, dressed + 900)
end

-- Harbour Docks: boats chugging along past the quay.
local function docksLife(into: Instance, frame: CFrame, len: number, phone: boolean)
	local dressed = len + Spots.DRESS * Spots.S
	local quay = -(Spots.EDGE + 30)
	local lanes = if phone then { { quay - 260, 2.6, -8 } } else { { quay - 160, 2.2, 10 }, { quay - 420, 3, -7 } }
	boats(into, frame, phone, lanes, 0.625, -700, dressed + 900)
end

-- Meadowbrook Farm: a tractor working up and down the far side of the pasture, turning round at
-- each end of its run.
local function farmLife(into: Instance, frame: CFrame, len: number, phone: boolean)
	local dressed = len + Spots.DRESS * Spots.S
	local m = rig(into, "Tractor", scaled(FarmProps.tractorPieces(7), SCALE), frame, phone)
	local x = Spots.EDGE + 165
	local z0, z1 = 150, math.max(600, dressed - 400)
	local z, dir, yaw = z0 + (z1 - z0) * 0.3, 1, 0
	local SPEED = 9
	addMover(function(rng: Random)
		z = rng:NextNumber(300, 1000)
		dir = if rng:NextNumber() < 0.5 then 1 else -1
		yaw = if dir > 0 then math.pi else 0
	end, function(t: number, dt: number)
		z += dir * SPEED * dt
		if z > z1 then
			dir = -1
		elseif z < z0 then
			dir = 1
		end
		-- (Its model faces -v: turned half round to drive +z; it swings round over a few seconds.)
		local want = if dir > 0 then math.pi else 0
		yaw += (want - yaw) * math.min(1, dt * 0.8)
		local rock = math.sin(t * 7) * 0.012
		m:PivotTo(frame * CFrame.new(x + math.sin(yaw) * 6, GROUND - 0.1, z) * CFrame.Angles(rock, yaw, 0))
	end)
end

-- Dusty Mesa: a steam freight rolling up its line toward the start, between the roadside and the
-- mesas (the conversion moves the mesas on that side back off the line: export.test.tsx).
local function desertLife(into: Instance, frame: CFrame, len: number, phone: boolean)
	local dressed = len + Spots.DRESS * Spots.S
	local x = Spots.RAIL_X
	local z0, z1 = -800, dressed + 1200
	-- The line: a gravel bed and two rails, its whole length.
	local line = Instance.new("Model")
	line.Name = "Railway"
	local zz = z0
	while zz < z1 do
		local l = math.min(2000, z1 - zz)
		block(line, "RailBed", Vector3.new(16, 2.4, l), frame * CFrame.new(x, GROUND + 0.6, zz + l / 2), "#9c7c5c", Enum.Material.Pebble).CastShadow = false
		for _, sx in { -1, 1 } do
			block(line, "Rail", Vector3.new(0.6, 0.6, l), frame * CFrame.new(x + sx * 3.6, GROUND + 2.1, zz + l / 2), "#5a5550", Enum.Material.Metal).CastShadow = false
		end
		zz += l
	end
	line.Parent = into
	local list, length = DesertSites.freight(if phone then 3 else 6)
	local m = rig(into, "Freight", scaled(list, SCALE), frame, phone)
	local z = 900
	local SPEED = 45
	addMover(function(rng: Random)
		z = rng:NextNumber(650, 1150)
	end, function(_t: number, dt: number)
		-- (Engine first, toward -z; once its last car is well behind the start it comes round again.)
		z -= SPEED * dt
		if z + length * SCALE < z0 then
			z = z1 - length * SCALE
		end
		m:PivotTo(frame * CFrame.new(x, GROUND + 2.4, z) * CFrame.Angles(0, math.pi, 0))
	end)
end

local LIFE: { [string]: (Instance, CFrame, number, boolean) -> () } = { beach = beachLife, docks = docksLife, farm = farmLife, desert = desertLife }

-- A sign with the player's name, planted at the back of the sidewalk behind a knot of fans at
-- (x, z), turned a little toward the street, for the cars coming down it to read.
local function nameSign(into: Instance, frame: CFrame, x: number, z: number, side: number, name: string)
	local yaw = side * 0.35
	local list = {
		{ n = "SignPost", s = "Block", u = -3.6, y = 6, v = 0.3, w = 0.5, h = 12, d = 0.4, c = "#8d6e63", m = "Wood", lod = "near" },
		{ n = "SignPost", s = "Block", u = 3.6, y = 6, v = 0.3, w = 0.5, h = 12, d = 0.4, c = "#8d6e63", m = "Wood", lod = "near" },
		{ n = "SignFrame", s = "Block", u = 0, y = 12, v = 0.05, w = 12, h = 4.8, d = 0.3, c = "#fffdf5", m = "SmoothPlastic", lod = "near" },
		{ n = "FanSign", s = "Block", u = 0, y = 12, v = -0.2, w = 11.4, h = 4.2, d = 0.3, c = "#e53935", m = "SmoothPlastic", lod = "near", text = `GO {name}!`, tc = "#ffffff" },
	}
	local m = Instance.new("Model")
	m.Name = "NameSign"
	place(moved(list, x, Spots.SIDEWALK_Y, z, yaw), frame, m, false)
	m.Parent = into
end

local DRESS: { [string]: (Instance, CFrame, number, boolean, Model?) -> () } = { beach = beach, farm = farm, desert = desert }

-- Scales everything in `m` by k about `pivot` (each part's size and its place from the pivot).
local function grow(m: Instance, pivot: CFrame, k: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			d.Size *= k
			d.CFrame = pivot * (CFrame.new(rel.Position * k) * (rel - rel.Position))
		elseif d:IsA("SpecialMesh") and d.MeshType ~= Enum.MeshType.Brick then
			-- (A sphere or cylinder mesh follows its part's size; a file mesh's scale is its own.)
			if d.MeshType == Enum.MeshType.FileMesh then
				d.Scale *= k
			end
		end
	end
end

-- Dresses the strip `into` (its frame: the start line's middle, the street running down +z) for
-- venue `venueId`, `len` studs to the finish line. `far`: the strip's far horizon (it rides with
-- the camera), for dressing seen far off.
function VenueDress.build(into: Instance, frame: CFrame, venueId: string, len: number, far: Model?)
	local okR, Raceway = pcall(function()
		return require(script.Parent:WaitForChild("Raceway")) :: any
	end)
	if not okR or type(Raceway) ~= "table" or not Raceway.folk then
		return
	end
	local folk = Raceway.folk
	local phone = Detail.phone() or Detail.low()
	local crowd = Instance.new("Model")
	crowd.Name = "Crowd"
	local seed = math.floor(len)
	for i = 1, #venueId do
		seed = seed * 31 + string.byte(venueId, i)
	end
	local rng = Random.new(seed % 2147483647)
	live = { into = into, fans = {}, movers = {}, t = 0 }
	local fans = Spots.fans(len, if phone then 2 else 1)
	for _, f in Spots.midFans(len, if phone then 2 else 1) do
		table.insert(fans, f)
	end
	for _, f in fans do
		local at = (frame * CFrame.new(f.x, Spots.SIDEWALK_Y, f.z)).Position
		local cf = CFrame.new(at) * (frame - frame.Position) * CFrame.Angles(0, f.face, 0)
		local p = folk.personOf(rng, cf, Color3.fromHex(f.shirt))
		local fan = Instance.new("Model")
		fan.Name = "Fan"
		local ok, err = pcall(folk.build, fan, { { p = p, kind = f.kind, dressed = true } })
		if not ok then
			warn(`[Cartopia] Venue crowd not built: {err}`)
			break
		end
		-- The venues are drawn 1.4 times the town's size (as the race cars are): so are their fans.
		grow(fan, cf, Spots.FAN_SCALE)
		fan.Parent = crowd
		local parts, bases = {}, {}
		for _, d in fan:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
				table.insert(bases, d.CFrame)
			end
		end
		table.insert((live :: any).fans, { parts = parts, bases = bases, z = f.z, k = f.i, up = false })
	end
	crowd.Parent = into
	-- Two signs down the street with the player's name.
	local me = Players.LocalPlayer
	local okN, shown = pcall(function()
		return if me then me.DisplayName else nil
	end)
	local name = if okN and type(shown) == "string" and shown ~= "" then string.upper(shown) else "RACER"
	if name and #name > 0 and #name <= 14 then
		local mid = Spots.midFans(len)
		for _, pick in { mid[2], mid[#mid // 2 + 2] } do
			if pick then
				local side = if pick.x > 0 then 1 else -1
				pcall(nameSign, into, frame, side * (Spots.EDGE - 1), pick.z + 6, side, name)
			end
		end
	end
	local dress = DRESS[venueId]
	if dress then
		local okD, errD = pcall(dress, into, frame, len, phone, far)
		if not okD then
			warn(`[Cartopia] Venue dressing not built: {errD}`)
		end
	end
	local alive = LIFE[venueId]
	if alive then
		local okL, errL = pcall(alive, into, frame, len, phone)
		if not okL then
			warn(`[Cartopia] Venue movers not built: {errL}`)
		end
	end
end

-- A race is about to run on the strip built last: everything that moves starts from somewhere new.
function VenueDress.start()
	local l = live
	if not l then
		return
	end
	local rng = Random.new()
	for _, mv in l.movers do
		mv.start(rng)
		mv.step(l.t, 0)
	end
end

-- Each frame of a race on the strip built last (client/DragStrip): the movers move, and fans
-- near either car jump and cheer as it comes past. `cars`: each car's place along the strip, studs.
local REACH = 75 -- how far from a car its fans are on their feet
local HOP = 1.8 -- studs at the top of a jump
function VenueDress.step(dt: number, cars: { number })
	local l = live
	if not l or not l.into.Parent then
		return
	end
	l.t += dt
	local t = l.t
	for _, mv in l.movers do
		mv.step(t, dt)
	end
	-- (All the fans that move this frame in one go: Roblox moves a batch of parts much faster than
	-- one model at a time.)
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for _, f in l.fans do
		local d = math.huge
		for _, cz in cars do
			d = math.min(d, math.abs(f.z - cz))
		end
		local h = 0
		if d < REACH then
			h = math.abs(math.sin(t * 8 + f.k * 1.7)) * HOP * (1 - d / REACH)
		elseif not f.up then
			continue
		end
		f.up = h > 0
		local lift = Vector3.new(0, h, 0)
		for i, part in f.parts do
			table.insert(parts, part)
			table.insert(cfs, f.bases[i] + lift)
		end
	end
	if #parts > 0 and not pcall(workspace.BulkMoveTo, workspace, parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) then
		for i, part in parts do
			part.CFrame = cfs[i]
		end
	end
end

return VenueDress
