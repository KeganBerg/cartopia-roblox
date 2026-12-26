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

local VenueDress = {}

-- Pieces (shared/IslandKit's shape, in the strip's frame) as parts: the close-up shapes, and on a
-- phone without the smallest trimmings.
local function place(list: { any }, frame: CFrame, into: Instance, phone: boolean)
	for _, p in list do
		local lod = p.lod
		if lod == "mid" or (phone and lod == "fine") then
			continue
		end
		local part = Farmland.make(p, frame)
		part.Parent = into
	end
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

local DRESS: { [string]: (Instance, CFrame, number, boolean, Model?) -> () } = { beach = beach }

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
	for _, f in Spots.fans(len, if phone then 2 else 1) do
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
	end
	crowd.Parent = into
	local dress = DRESS[venueId]
	if dress then
		local okD, errD = pcall(dress, into, frame, len, phone, far)
		if not okD then
			warn(`[Cartopia] Venue dressing not built: {errD}`)
		end
	end
end

return VenueDress
