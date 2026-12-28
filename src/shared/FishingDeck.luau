--!strict
-- The Lakeside fishing deck (shared/Fishing.DECK): a timber deck off the lake bridge's west
-- walkway, in the middle of the lake, level with the walkway. Built from plain parts in the style
-- of the Hub's dressing (shared/TreasureStand): planks with gaps and nail heads, joists and piles
-- with cross braces down into the water, a rail of posts and two rails round the lake sides, a
-- timber arch over the opening in the bridge's rail with the LAKESIDE FISHING sign, two lanterns,
-- a bench, a bait cooler, a tackle box, a bucket with a fish tail sticking out, a lifebuoy, rod
-- holders and a coil of rope. Each fishing mark is a soft glowing ring on the planks with a fish
-- painted in it. In winter (the lake frozen) a hole is cut in the ice under each mark, a dark
-- water disc with a rim of broken ice and snow.
--
--   FishingDeck.build(parent, season)   (server/Landscape, after the bridge)
--
-- Old Pete himself is drawn on each screen (client/Fishing, a client/QuestFolk figure).
-- Preview: tools/emulate/fishdeck.luau.

local Fishing = require(script.Parent:WaitForChild("Fishing")) :: any
local SignText = require(script.Parent:WaitForChild("SignText")) :: any

local FishingDeck = {}

local M = Enum.Material
local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up
FishingDeck.PPS = 40 -- the sign's SurfaceGui pixels a stud
FishingDeck.MARK = "FishMark" -- each mark's ring part (its attributes: Spot, Mark)

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local WOOD = hex("#a8743f")
local WOOD_2 = hex("#9a6835")
local WOOD_3 = hex("#b5824c")
local WOOD_DARK = hex("#5e3a1e")
local WOOD_WET = hex("#4a3220")
local IRON = hex("#2b3238")
local ROPE = hex("#c9a46a")
local RED = hex("#d8402f")
local CREAM = hex("#f3ead8")

local function mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanQuery = false
	p.CanCollide = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts then
		for k, v in opts do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function cyl(parent: Instance, name: string, d: number, len: number, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, Vector3.new(len, d, d), cf, color, opts)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function egg(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, size, cf, color, opts)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A stick of thickness t from a to b.
local function stick(parent: Instance, name: string, a: Vector3, b: Vector3, t: number, color: Color3, opts: { [string]: any }?): Part
	return part(parent, name, Vector3.new(t, t, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, opts)
end

-- A torus of n segments (a ring: a lifebuoy, a coil of rope), lying in cf's XZ plane.
local function ring(parent: Instance, name: string, cf: CFrame, r: number, t: number, n: number, color: (i: number) -> Color3, opts: { [string]: any }?)
	for i = 0, n - 1 do
		local a0, a1 = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
		local p0 = cf * Vector3.new(math.cos(a0) * r, 0, math.sin(a0) * r)
		local p1 = cf * Vector3.new(math.cos(a1) * r, 0, math.sin(a1) * r)
		local seg = cyl(parent, name, t, (p1 - p0).Magnitude * 1.12, CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.pi / 2, 0), color(i), opts)
		seg.Material = (opts and opts.Material) or M.SmoothPlastic
	end
end

-- ---- The sign ---------------------------------------------------------------------------------

-- A board with words on both faces, in a dark timber frame (thinner than the board, so both
-- faces stand proud of it), the words in Luckiest Guy with a dark outline and centred by their
-- capitals (shared/SignText). One board with a SurfaceGui on its Front and one on its Back: the
-- Studio play-test (2026-12-24) found the road side of two back-to-back boards drawn blank.
local function signBoard(parent: Instance, name: string, cf: CFrame, w: number, h: number, text: string, face: Color3, ink: Color3, stroke: Color3): Part
	part(parent, name .. "Frame", Vector3.new(w + 0.7, h + 0.7, 0.3), cf, WOOD_DARK, { Material = M.Wood, CastShadow = true })
	local board = part(parent, name, Vector3.new(w, h, 0.4), cf, face, { Material = M.WoodPlanks })
	-- Corner bolts on the frame, both sides.
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			cyl(parent, name .. "Bolt", 0.22, 0.42, cf * CFrame.new(sx * (w / 2 + 0.17), sy * (h / 2 + 0.17), 0) * CFrame.Angles(0, math.pi / 2, 0), IRON, { Material = M.Metal })
		end
	end
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = if side == Enum.NormalId.Front then "Words" else "WordsBack"
		gui.Face = side
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = FishingDeck.PPS
		gui.LightInfluence = 0.4
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = text
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextColor3 = ink
		label.TextStrokeTransparency = 1
		label.Parent = gui
		local line = SignText.outline(h * FishingDeck.PPS, 6)
		local outline = Instance.new("UIStroke")
		outline.Color = stroke
		outline.Thickness = line
		outline.LineJoinMode = Enum.LineJoinMode.Round
		outline.Parent = label
		SignText.pad(label, w * FishingDeck.PPS, h * FishingDeck.PPS, nil, line)
		SignText.centre(label, "LuckiestGuy")
	end
	return board
end

-- ---- Props ------------------------------------------------------------------------------------

local function lantern(parent: Instance, base: CFrame, h: number)
	cyl(parent, "LanternPost", 0.55, h, base * CFrame.new(0, h / 2, 0) * UP, WOOD_DARK, { Material = M.Wood, CastShadow = true })
	part(parent, "LanternArm", Vector3.new(0.25, 0.25, 1.5), base * CFrame.new(0, h - 0.35, -0.6), IRON, { Material = M.Metal })
	stick(parent, "LanternBrace", (base * CFrame.new(0, h - 1.3, 0)).Position, (base * CFrame.new(0, h - 0.4, -1.0)).Position, 0.16, IRON, { Material = M.Metal })
	local at = base * CFrame.new(0, h - 1.25, -1.25)
	cyl(parent, "LanternHook", 0.08, 0.5, at * CFrame.new(0, 0.85, 0) * UP, IRON, { Material = M.Metal })
	part(parent, "LanternCap", Vector3.new(0.95, 0.2, 0.95), at * CFrame.new(0, 0.55, 0), IRON, { Material = M.Metal })
	egg(parent, "LanternDome", Vector3.new(0.7, 0.35, 0.7), at * CFrame.new(0, 0.68, 0), IRON, { Material = M.Metal })
	local glass = part(parent, "LanternGlass", Vector3.new(0.68, 0.85, 0.68), at, hex("#ffd98a"), { Material = M.Neon, Transparency = 0.15 })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(parent, "LanternBar", Vector3.new(0.09, 0.9, 0.09), at * CFrame.new(sx * 0.36, 0, sz * 0.36), IRON, { Material = M.Metal })
		end
	end
	part(parent, "LanternBase", Vector3.new(0.85, 0.15, 0.85), at * CFrame.new(0, -0.5, 0), IRON, { Material = M.Metal })
	local light = Instance.new("PointLight")
	light.Color = hex("#ffcf80")
	light.Range = 16
	light.Brightness = 1.1
	light.Shadows = false
	light.Parent = glass
end

local function bench(parent: Instance, cf: CFrame)
	-- cf: the seat's middle at deck level, facing -Z.
	for _, sx in { -1.6, 1.6 } do
		part(parent, "BenchLeg", Vector3.new(0.3, 1.5, 1.5), cf * CFrame.new(sx, 0.75, 0), WOOD_DARK, { Material = M.Wood })
		part(parent, "BenchBackPost", Vector3.new(0.3, 1.6, 0.3), cf * CFrame.new(sx, 2.2, 0.62) * CFrame.Angles(math.rad(-10), 0, 0), WOOD_DARK, { Material = M.Wood })
	end
	for i, dz in { -0.5, 0, 0.5 } do
		part(parent, "BenchSlat", Vector3.new(4, 0.18, 0.42), cf * CFrame.new(0, 1.55, dz), if i % 2 == 0 then WOOD_3 else WOOD, { Material = M.Wood, CanCollide = true })
	end
	for i, dy in { 2.25, 2.75 } do
		part(parent, "BenchBack", Vector3.new(4, 0.36, 0.14), cf * CFrame.new(0, dy, 0.72 + (i - 1) * 0.09) * CFrame.Angles(math.rad(-10), 0, 0), WOOD_3, { Material = M.Wood })
	end
end

local function cooler(parent: Instance, cf: CFrame)
	local blue = hex("#2f7fd0")
	part(parent, "Cooler", Vector3.new(2.2, 1.3, 1.4), cf * CFrame.new(0, 0.65, 0), blue, { CastShadow = true })
	part(parent, "CoolerLid", Vector3.new(2.3, 0.3, 1.5), cf * CFrame.new(0, 1.45, 0), CREAM)
	part(parent, "CoolerBand", Vector3.new(2.24, 0.14, 1.44), cf * CFrame.new(0, 1.18, 0), CREAM)
	for _, sx in { -1, 1 } do
		part(parent, "CoolerHandle", Vector3.new(0.14, 0.18, 0.7), cf * CFrame.new(sx * 1.17, 1.0, 0), CREAM)
	end
	part(parent, "CoolerLatch", Vector3.new(0.4, 0.3, 0.08), cf * CFrame.new(0, 1.3, -0.76), CREAM)
end

local function tackleBox(parent: Instance, cf: CFrame)
	local green = hex("#3d7a46")
	part(parent, "TackleBox", Vector3.new(1.6, 0.7, 0.9), cf * CFrame.new(0, 0.35, 0), green, { CastShadow = true })
	part(parent, "TackleLid", Vector3.new(1.64, 0.18, 0.94), cf * CFrame.new(0, 0.78, 0), mix(green, Color3.new(0, 0, 0), 0.15))
	part(parent, "TackleHandle", Vector3.new(0.7, 0.12, 0.12), cf * CFrame.new(0, 1.05, 0), IRON, { Material = M.Metal })
	for _, sx in { -0.35, 0.35 } do
		part(parent, "TackleHandleFoot", Vector3.new(0.1, 0.22, 0.1), cf * CFrame.new(sx, 0.93, 0), IRON, { Material = M.Metal })
	end
	part(parent, "TackleClasp", Vector3.new(0.24, 0.2, 0.06), cf * CFrame.new(0, 0.66, -0.47), hex("#d6d6d6"), { Material = M.Metal })
	-- A lure hooked on the side.
	egg(parent, "TackleLure", Vector3.new(0.18, 0.18, 0.4), cf * CFrame.new(0.55, 0.45, -0.5), hex("#ff6a3d"))
end

local function bucket(parent: Instance, cf: CFrame)
	local tin = hex("#a9b3bb")
	cyl(parent, "Bucket", 1.2, 1.3, cf * CFrame.new(0, 0.65, 0) * UP, tin, { Material = M.Metal, CastShadow = true })
	cyl(parent, "BucketRim", 1.32, 0.12, cf * CFrame.new(0, 1.28, 0) * UP, mix(tin, Color3.new(1, 1, 1), 0.3), { Material = M.Metal })
	cyl(parent, "BucketWater", 1.1, 0.05, cf * CFrame.new(0, 1.15, 0) * UP, hex("#3f6f8a"), { Material = M.Glass, Transparency = 0.2 })
	-- A tail sticking up out of the water.
	local fin = hex("#7fa65a")
	part(parent, "BucketTail", Vector3.new(0.08, 0.5, 0.35), cf * CFrame.new(0.15, 1.45, 0) * CFrame.Angles(0, 0, math.rad(12)), fin)
	part(parent, "BucketTailFin", Vector3.new(0.06, 0.4, 0.6), cf * CFrame.new(0.22, 1.78, 0) * CFrame.Angles(0, 0, math.rad(12)), mix(fin, hex("#e06a2a"), 0.35))
	-- The handle, an arc of wire.
	for i = 0, 5 do
		local a0, a1 = i / 6 * math.pi, (i + 1) / 6 * math.pi
		local p0 = cf * Vector3.new(math.cos(a0) * 0.62, 1.3 + math.sin(a0) * 0.6, 0)
		local p1 = cf * Vector3.new(math.cos(a1) * 0.62, 1.3 + math.sin(a1) * 0.6, 0)
		stick(parent, "BucketHandle", p0, p1, 0.06, IRON, { Material = M.Metal })
	end
end

local function lifebuoy(parent: Instance, post: CFrame)
	-- On the rail post at `post` (its top), hanging on its outer face (-Z).
	local at = post * CFrame.new(0, -1.3, -0.42) * CFrame.Angles(math.pi / 2, 0, 0)
	ring(parent, "Lifebuoy", at, 0.72, 0.36, 16, function(i)
		return if math.floor(i / 2) % 2 == 0 then RED else CREAM
	end)
	ring(parent, "LifebuoyRope", at * CFrame.new(0, 0.2, 0), 0.72, 0.07, 16, function()
		return ROPE
	end)
end

local function ropeCoil(parent: Instance, cf: CFrame)
	for k = 0, 2 do
		ring(parent, "Rope", cf * CFrame.new(0, 0.1 + k * 0.13, 0), 0.62 - k * 0.07, 0.14, 14, function()
			return ROPE
		end, { Material = M.Fabric })
	end
end

-- A rod in a holder on the rail post (top at cf), leaning out over the lake (-Z).
local function rodHolder(parent: Instance, cf: CFrame)
	cyl(parent, "RodHolder", 0.28, 1.2, cf * CFrame.new(0, -0.5, -0.35) * CFrame.Angles(math.rad(-25), 0, 0) * UP, IRON, { Material = M.Metal })
	local a = (cf * CFrame.new(0, -0.8, -0.2)).Position
	local b = (cf * CFrame.new(0, 4.6, -3.6)).Position
	stick(parent, "HeldRod", a, b, 0.09, hex("#3a3f45"))
	stick(parent, "HeldRodGrip", a, a:Lerp(b, 0.14), 0.16, hex("#b98a55"), { Material = M.Fabric })
	cyl(parent, "HeldRodReel", 0.38, 0.22, CFrame.lookAt(a:Lerp(b, 0.2), b) * CFrame.new(0, -0.22, 0) * CFrame.Angles(0, math.pi / 2, 0), hex("#c9ced4"), { Material = M.Metal })
	-- The line down to the water.
	local line = part(parent, "HeldLine", Vector3.new(0.03, 0.03, 1), CFrame.new(), CREAM, { Transparency = 0.25 })
	local down = Vector3.new(b.X, Fishing.WATER_Y + 0.05, b.Z) + (cf.LookVector * 2.5)
	line.Size = Vector3.new(0.03, 0.03, (down - b).Magnitude)
	line.CFrame = CFrame.lookAt((b + down) / 2, down)
end

-- A fishing mark: a soft glowing ring on the planks with a little fish in it. Its part carries
-- the spot and mark number so client/Fishing can find it.
local function mark(parent: Instance, spot: string, i: number, cf: CFrame)
	local glow = hex("#7fe3ff")
	local disc = part(parent, FishingDeck.MARK, Vector3.new(0.06, 3.6, 3.6), cf * CFrame.new(0, 0.04, 0) * UP, glow, { Material = M.Neon, Transparency = 0.72, Shape = Enum.PartType.Cylinder })
	disc:SetAttribute("Spot", spot)
	disc:SetAttribute("Mark", i)
	ring(parent, "FishMarkRing", cf * CFrame.new(0, 0.07, 0), 1.72, 0.16, 20, function()
		return glow
	end, { Material = M.Neon, Transparency = 0.25 })
	-- The fish: a body, a tail, an eye, facing out over the water (-Z), lying on the boards.
	local fish = hex("#d8f8ff")
	egg(parent, "FishMarkFish", Vector3.new(0.75, 0.06, 1.5), cf * CFrame.new(0, 0.09, -0.15), fish, { Material = M.Neon, Transparency = 0.15 })
	part(parent, "FishMarkTail", Vector3.new(0.7, 0.06, 0.5), cf * CFrame.new(0, 0.09, 0.78) * CFrame.Angles(0, math.rad(45), 0), fish, { Material = M.Neon, Transparency = 0.15 })
	cyl(parent, "FishMarkEye", 0.16, 0.04, cf * CFrame.new(0.14, 0.12, -0.55) * UP, hex("#1d4a5c"))
	return disc
end

-- A hole in the ice: dark water with broken ice and snow round its rim.
local function iceHole(parent: Instance, x: number, z: number, seed: number, waterY: number?)
	local y = waterY or Fishing.WATER_Y
	cyl(parent, "IceHoleWater", 4.2, 0.1, CFrame.new(x, y + 0.03, z) * UP, hex("#1b3a4e"), { Material = M.Glass, Transparency = 0.05, Reflectance = 0.15 })
	cyl(parent, "IceHoleDeep", 3.2, 0.1, CFrame.new(x, y + 0.04, z) * UP, hex("#0f2433"), { Material = M.SmoothPlastic })
	local rnd = Random.new(seed)
	local n = 11
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2 + rnd:NextNumber(-0.15, 0.15)
		local r = 2.25 + rnd:NextNumber(-0.1, 0.2)
		local s = rnd:NextNumber(0.7, 1.15)
		local cf = CFrame.new(x + math.cos(a) * r, y + 0.12, z + math.sin(a) * r) * CFrame.Angles(0, -a, rnd:NextNumber(-0.25, 0.25))
		if k % 3 == 0 then
			egg(parent, "IceHoleSnow", Vector3.new(0.9 * s, 0.45 * s, 1.3 * s), cf, hex("#f4f8fc"), { Material = M.Snow })
		else
			part(parent, "IceHoleChunk", Vector3.new(0.55 * s, 0.28 * s, 0.9 * s), cf * CFrame.Angles(rnd:NextNumber(-0.3, 0.3), 0, 0), hex("#cfe9f5"), { Material = M.Ice, Transparency = 0.1 })
		end
	end
end

-- ---- The deck ---------------------------------------------------------------------------------

function FishingDeck.build(parent: Instance, season: string?): Model
	local D = Fishing.DECK
	local m = Instance.new("Model")
	m.Name = "FishingDeck"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local x0, x1 = D.x - D.out, D.x + 0.5 -- the outer edge, and the edge under the bridge's rail
	local z0, z1 = D.z - D.len / 2, D.z + D.len / 2
	local top = D.top
	local cx = (x0 + x1) / 2

	-- The walking floor: one invisible slab (so feet never catch on plank gaps) under the planks.
	part(m, "DeckFloor", Vector3.new(x1 - x0, 0.6, z1 - z0), CFrame.new(cx, top - 0.42, D.z), WOOD_DARK, { CanCollide = true, CanQuery = true, Transparency = 1 })
	-- Planks across the deck (running out from the bridge), with a thin gap between, nail heads
	-- over each joist.
	local PLANK = 0.92
	local n = math.floor((z1 - z0) / PLANK)
	local first = z0 + ((z1 - z0) - n * PLANK) / 2
	local shades = { WOOD, WOOD_2, WOOD_3, WOOD, WOOD_2 }
	for i = 0, n - 1 do
		local pz = first + (i + 0.5) * PLANK
		local wobble = ((i * 7) % 5) * 0.012
		part(m, "Plank", Vector3.new(x1 - x0, 0.24, PLANK - 0.08), CFrame.new(cx, top - 0.12 - wobble, pz), shades[(i % #shades) + 1], { Material = M.WoodPlanks })
	end
	-- Joists under the planks (running along the deck), the edge boards round the outside.
	for k = 0, 4 do
		local jx = x0 + 0.6 + k * ((x1 - x0) - 1.2) / 4
		part(m, "Joist", Vector3.new(0.5, 0.9, z1 - z0), CFrame.new(jx, top - 0.7, D.z), WOOD_DARK, { Material = M.Wood })
		for i = 0, n - 1, 2 do
			local pz = first + (i + 0.5) * PLANK
			cyl(m, "Nail", 0.12, 0.02, CFrame.new(jx, top + 0.005, pz) * UP, IRON, { Material = M.Metal })
		end
	end
	part(m, "EdgeBoard", Vector3.new(0.3, 0.9, z1 - z0 + 0.6), CFrame.new(x0 - 0.15, top - 0.4, D.z), WOOD_2, { Material = M.Wood, CastShadow = true })
	for _, ez in { z0 - 0.15, z1 + 0.15 } do
		part(m, "EdgeBoard", Vector3.new(x1 - x0, 0.9, 0.3), CFrame.new(cx, top - 0.4, ez), WOOD_2, { Material = M.Wood, CastShadow = true })
	end
	-- Piles down into the lake (dark and wet below the waterline), braced in X pairs.
	local bed = Fishing.WATER_Y - 12
	local pileX = { x0 + 0.5, D.x - 6.5 }
	local pileZ = { z0 + 0.5, D.z - 6.5, D.z + 6.5, z1 - 0.5 }
	for _, px in pileX do
		for _, pz in pileZ do
			local h = top - 0.3 - bed
			cyl(m, "Pile", 1.1, h, CFrame.new(px, bed + h / 2, pz) * UP, WOOD_DARK, { Material = M.Wood, CastShadow = true })
			cyl(m, "PileWet", 1.16, 1.4, CFrame.new(px, Fishing.WATER_Y + 0.4, pz) * UP, WOOD_WET, { Material = M.Wood })
			cyl(m, "PileCap", 1.2, 0.2, CFrame.new(px, top - 1.2, pz) * UP, IRON, { Material = M.Metal })
		end
	end
	for _, px in pileX do
		for i = 1, #pileZ - 1 do
			local za, zb = pileZ[i], pileZ[i + 1]
			local hi, lo = top - 1.3, Fishing.WATER_Y + 1.6
			stick(m, "Brace", Vector3.new(px, hi, za), Vector3.new(px, lo, zb), 0.4, WOOD_DARK, { Material = M.Wood })
			stick(m, "Brace", Vector3.new(px, lo, za), Vector3.new(px, hi, zb), 0.4, WOOD_DARK, { Material = M.Wood })
		end
	end
	for _, pz in pileZ do
		stick(m, "Brace", Vector3.new(pileX[1], top - 1.3, pz), Vector3.new(pileX[2], Fishing.WATER_Y + 1.6, pz), 0.4, WOOD_DARK, { Material = M.Wood })
	end
	-- Steel brackets tying the deck's back to the bridge's edge.
	for _, bz in { z0 + 3, D.z - 9, D.z + 9, z1 - 3 } do
		stick(m, "Bracket", Vector3.new(D.x + 0.4, top - 4.5, bz), Vector3.new(D.x - 5, top - 1.1, bz), 0.45, IRON, { Material = M.Metal })
	end

	-- The rail round the three lake sides: posts every ~4 studs, a top rail you can lean on (it
	-- stops you walking off) and a middle rail.
	local RAIL = 3.4
	local railTops: { CFrame } = {}
	local function railRun(a: Vector3, b: Vector3, outward: Vector3)
		local len = (b - a).Magnitude
		local steps = math.max(1, math.round(len / 4))
		for i = 0, steps do
			local p = a:Lerp(b, i / steps)
			part(m, "RailPost", Vector3.new(0.5, RAIL + 0.1, 0.5), CFrame.new(p.X, top + RAIL / 2 - 0.05, p.Z), WOOD_DARK, { Material = M.Wood, CastShadow = true })
			cyl(m, "RailPostCap", 0.62, 0.14, CFrame.new(p.X, top + RAIL + 0.05, p.Z) * UP, WOOD_DARK, { Material = M.Wood })
			table.insert(railTops, CFrame.lookAt(Vector3.new(p.X, top + RAIL, p.Z), Vector3.new(p.X, top + RAIL, p.Z) + outward))
		end
		local mid = (a + b) / 2
		local look = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(b.X, 0, b.Z))
		part(m, "RailTop", Vector3.new(0.7, 0.28, len + 0.5), look + Vector3.new(0, top + RAIL - 0.1, 0), WOOD_3, { Material = M.Wood, CanCollide = true, CastShadow = true })
		part(m, "RailMid", Vector3.new(0.22, 0.3, len), look + Vector3.new(0, top + RAIL * 0.5, 0), WOOD, { Material = M.Wood })
		-- An invisible wall under the top rail, so nobody slips through between posts.
		part(m, "RailWall", Vector3.new(0.4, RAIL, len), look + Vector3.new(0, top + RAIL / 2, 0), WOOD, { Transparency = 1, CanCollide = true })
	end
	railRun(Vector3.new(x0 + 0.25, 0, z0 + 0.25), Vector3.new(x0 + 0.25, 0, z1 - 0.25), Vector3.new(-1, 0, 0))
	railRun(Vector3.new(x1 - 0.6, 0, z0 + 0.25), Vector3.new(x0 + 0.25, 0, z0 + 0.25), Vector3.new(0, 0, -1))
	railRun(Vector3.new(x0 + 0.25, 0, z1 - 0.25), Vector3.new(x1 - 0.6, 0, z1 - 0.25), Vector3.new(0, 0, 1))

	-- The marks.
	local spot = Fishing.SPOTS[1]
	for i, mk in spot.marks do
		mark(m, spot.id, i, CFrame.new(mk.x, top, mk.z) * CFrame.Angles(0, mk.yaw, 0))
	end

	-- The arch over the opening in the bridge's rail, with the sign facing the road (+x).
	local archX = D.x
	local half = D.gap / 2
	local ARCH = 9.5
	for _, s in { -1, 1 } do
		local az = D.z + s * (half + 0.55)
		part(m, "ArchPost", Vector3.new(0.9, ARCH, 0.9), CFrame.new(archX, top + ARCH / 2, az), WOOD_DARK, { Material = M.Wood, CastShadow = true, CanCollide = true })
		part(m, "ArchFoot", Vector3.new(1.3, 0.5, 1.3), CFrame.new(archX, top + 0.25, az), IRON, { Material = M.Metal })
		stick(m, "ArchKnee", Vector3.new(archX, top + ARCH - 2.4, az), Vector3.new(archX, top + ARCH - 0.5, az - s * 1.8), 0.4, WOOD_DARK, { Material = M.Wood })
	end
	part(m, "ArchBeam", Vector3.new(1, 0.9, D.gap + 3.2), CFrame.new(archX, top + ARCH - 0.2, D.z), WOOD_DARK, { Material = M.Wood, CastShadow = true })
	part(m, "ArchCap", Vector3.new(1.3, 0.25, D.gap + 3.6), CFrame.new(archX, top + ARCH + 0.35, D.z), WOOD_3, { Material = M.Wood })
	-- The sign hangs under the beam on two short chains, its words on both faces.
	local SIGN_W, SIGN_H = D.gap - 1.4, 2.6
	local signY = top + ARCH - 2.4
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			cyl(m, "SignChain", 0.16, 0.3, CFrame.new(archX, signY + SIGN_H / 2 + 0.45 + k * 0.32, D.z + s * (SIGN_W / 2 - 0.6)) * UP, IRON, { Material = M.Metal })
		end
	end
	local face = hex("#f6e2b8")
	signBoard(m, "FishingSign", CFrame.lookAt(Vector3.new(archX, signY, D.z), Vector3.new(archX + 10, signY, D.z)), SIGN_W, SIGN_H, "LAKESIDE FISHING", face, hex("#ffffff"), hex("#1e3a5c"))
	-- A carved fish over the beam.
	local fishC = hex("#5fb8d8")
	egg(m, "ArchFish", Vector3.new(0.35, 1.3, 2.6), CFrame.new(archX, top + ARCH + 1.1, D.z), fishC, { CastShadow = true })
	part(m, "ArchFishTail", Vector3.new(0.3, 1.2, 0.9), CFrame.new(archX, top + ARCH + 1.1, D.z + 1.55) * CFrame.Angles(math.rad(45), 0, 0), fishC)
	cyl(m, "ArchFishEye", 0.3, 0.42, CFrame.new(archX, top + ARCH + 1.3, D.z - 0.75), hex("#1d2a33"))

	-- Dressing: lanterns on the two outer corners, a bench against the bridge's rail facing the
	-- lake, the bait cooler and tackle box by Old Pete, a bucket, rope, a lifebuoy and two rods in
	-- holders on the outer rail between the marks.
	lantern(m, CFrame.lookAt(Vector3.new(x0 + 0.25, top, z0 + 0.25), Vector3.new(x0 - 1, top, z0 - 1)), 7)
	lantern(m, CFrame.lookAt(Vector3.new(x0 + 0.25, top, z1 - 0.25), Vector3.new(x0 - 1, top, z1 + 1)), 7)
	bench(m, CFrame.lookAt(Vector3.new(D.x - 1.6, top, z0 + 5), Vector3.new(D.x - 10, top, z0 + 5)))
	bench(m, CFrame.lookAt(Vector3.new(D.x - 1.6, top, z1 - 5), Vector3.new(D.x - 10, top, z1 - 5)))
	local pete = Fishing.PETE
	cooler(m, CFrame.lookAt(Vector3.new(pete.x - 0.6, top, pete.z + 2.6), Vector3.new(pete.x - 5, top, pete.z + 2.6)))
	tackleBox(m, CFrame.new(pete.x - 0.4, top + 1.6, pete.z + 2.6) * CFrame.Angles(0, math.rad(80), 0))
	bucket(m, CFrame.new(pete.x - 2.3, top, pete.z + 2.2))
	ropeCoil(m, CFrame.new(D.x - 2, top, D.z - D.gap / 2 - 3.5))
	-- The rail posts between marks hold rods and the lifebuoy (the outer run's posts are the first
	-- ones listed: z0 .. z1).
	local outer = math.max(1, math.round((z1 - z0) / 4)) + 1
	local function nearest(z: number): CFrame
		local best, bd = railTops[1], math.huge
		for i = 1, outer do
			local d = math.abs(railTops[i].Position.Z - z)
			if d < bd then
				best, bd = railTops[i], d
			end
		end
		return best
	end
	rodHolder(m, nearest(D.z - 9))
	rodHolder(m, nearest(D.z + 9))
	lifebuoy(m, nearest(D.z))

	-- Winter: the lake is ice, so a hole under each mark where the bobber lands.
	if season == "winter" then
		for i, mk in spot.marks do
			local hx, _, hz = Fishing.landing(spot.id, mk, 0, true)
			iceHole(m, hx, hz, 91 + i)
		end
	end

	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Locked = true
		end
	end
	m.Parent = parent
	return m
end

-- A fishing spot away from the lake (shared/Fishing): its glowing marks, a framed board with its
-- name (both faces) on two timber posts with a carved fish on top and a lantern post each side, and
-- a fisherman's clutter (a cooler, a tackle box, a bucket, a rope coil) by the sign. `piled`: the
-- sign stands on pilings in the water (its posts run down past the sea's top, no clutter).
local function buildSpot(parent: Instance, spotId: string, S: any, text: string, piled: boolean): Model?
	local spot = Fishing.spot(spotId)
	if not spot or not spot.open or not S then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = spotId:sub(1, 1):upper() .. spotId:sub(2) .. "Fishing"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for i, mk in spot.marks do
		mark(m, spot.id, i, CFrame.new(mk.x, mk.y, mk.z) * CFrame.Angles(0, mk.yaw, 0))
	end
	local base = CFrame.new(S.x, S.y, S.z) * CFrame.Angles(0, S.yaw, 0)
	local W, H, POST = math.max(9, #text * 0.6), 2.4, 6.4
	local below = if piled then S.y - spot.water + 3 else 0
	for _, sx in { -1, 1 } do
		local foot = base * CFrame.new(sx * (W / 2 + 0.55), 0, 0)
		part(m, "SignPost", Vector3.new(0.55, POST + below, 0.55), foot * CFrame.new(0, (POST - below) / 2, 0), WOOD_DARK, { Material = M.Wood, CanCollide = true, CastShadow = true })
		part(m, "SignPostCap", Vector3.new(0.75, 0.25, 0.75), foot * CFrame.new(0, POST + 0.12, 0), WOOD_3, { Material = M.Wood })
		if piled then
			cyl(m, "SignPostWet", 0.62, 1.2, foot * CFrame.new(0, spot.water - S.y + 0.3, 0) * UP, WOOD_WET, { Material = M.Wood })
		else
			part(m, "SignPostFoot", Vector3.new(0.9, 0.35, 0.9), foot * CFrame.new(0, 0.17, 0), IRON, { Material = M.Metal })
		end
	end
	if piled then
		-- A cross brace between the pilings, under the board.
		part(m, "SignBrace", Vector3.new(W + 1.1, 0.4, 0.3), base * CFrame.new(0, 1.2, 0.3), WOOD_DARK, { Material = M.Wood })
	else
		for _, sx in { -1, 1 } do
			lantern(m, base * CFrame.new(sx * (W / 2 + 3.4), 0, 0), 7)
		end
	end
	signBoard(m, "SpotSign", base * CFrame.new(0, POST - H / 2 - 0.5, 0), W, H, text, hex("#f6e2b8"), hex("#ffffff"), hex("#1e3a5c"))
	local fishC = hex("#5fb8d8")
	local top = base * CFrame.new(0, POST + 0.55, 0)
	egg(m, "SignFish", Vector3.new(0.5, 0.9, 2.2), top * CFrame.Angles(0, math.pi / 2, 0), fishC, { Material = M.Wood })
	part(m, "SignFishTail", Vector3.new(0.4, 0.9, 0.9), top * CFrame.new(1.25, 0, 0) * CFrame.Angles(math.rad(45), 0, 0), fishC, { Material = M.Wood })
	cyl(m, "SignFishEye", 0.22, 0.56, top * CFrame.new(-0.7, 0.12, 0) * CFrame.Angles(0, math.pi / 2, 0), hex("#1d3340"))
	if not piled then
		cooler(m, base * CFrame.new(-W / 2 - 2.2, 0, 1.6) * CFrame.Angles(0, 0.3, 0))
		tackleBox(m, base * CFrame.new(-W / 2 - 0.6, 0, 1.9) * CFrame.Angles(0, -0.2, 0))
		bucket(m, base * CFrame.new(W / 2 + 1.8, 0, 1.4))
		ropeCoil(m, base * CFrame.new(W / 2 + 0.4, 0, 2.2))
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Locked = true
		end
	end
	m.Parent = parent
	return m
end

-- The week's Biggest Catch board by the Seaport fish market (Fishing.CATCH_BOARD): a slate board in
-- a timber frame on two posts, a carved fish on top, BIGGEST CATCH over the week's top five (each
-- player's heaviest fish this week: name, fish, kg). server/Fishing fills it with drawBoard.
FishingDeck.BOARD_W, FishingDeck.BOARD_H = 10, 7
local BOARD_PPS = 48
local BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
function FishingDeck.buildBoard(parent: Instance): Part?
	local S = Fishing.CATCH_BOARD
	if not S then
		return nil
	end
	local W, H, POST = FishingDeck.BOARD_W, FishingDeck.BOARD_H, 10
	local m = Instance.new("Model")
	m.Name = "CatchBoard"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local base = CFrame.new(S.x, S.y, S.z) * CFrame.Angles(0, S.yaw, 0)
	for _, sx in { -1, 1 } do
		local foot = base * CFrame.new(sx * (W / 2 + 0.6), 0, 0)
		part(m, "BoardPost", Vector3.new(0.7, POST, 0.7), foot * CFrame.new(0, POST / 2, 0), WOOD_DARK, { Material = M.Wood, CanCollide = true, CastShadow = true })
		part(m, "BoardPostCap", Vector3.new(0.95, 0.3, 0.95), foot * CFrame.new(0, POST + 0.15, 0), WOOD_3, { Material = M.Wood })
		part(m, "BoardPostFoot", Vector3.new(1.1, 0.4, 1.1), foot * CFrame.new(0, 0.2, 0), IRON, { Material = M.Metal })
	end
	local mid = base * CFrame.new(0, POST - H / 2 - 0.4, 0)
	part(m, "BoardFrame", Vector3.new(W + 0.8, H + 0.8, 0.35), mid, WOOD_DARK, { Material = M.Wood, CastShadow = true })
	local slate = hex("#26445f")
	local face = part(m, "BoardFace", Vector3.new(W, H, 0.5), mid, slate, { Material = M.Slate })
	part(m, "BoardBack", Vector3.new(W - 0.4, H - 0.4, 0.1), mid * CFrame.new(0, 0, 0.3), WOOD_2, { Material = M.WoodPlanks })
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			cyl(m, "BoardBolt", 0.24, 0.62, mid * CFrame.new(sx * (W / 2 + 0.2), sy * (H / 2 + 0.2), 0) * CFrame.Angles(0, math.pi / 2, 0), IRON, { Material = M.Metal })
		end
	end
	-- A little roof over the board against the rain, and a carved fish on its ridge.
	local roofY = POST + 0.55
	for _, sd in { -1, 1 } do
		part(m, "BoardRoof", Vector3.new(W + 2.4, 0.25, 1.5), base * CFrame.new(0, roofY, sd * 0.6) * CFrame.Angles(sd * -0.5, 0, 0), WOOD_3, { Material = M.WoodPlanks, CastShadow = true })
	end
	local fishC = hex("#f2b233")
	local top = base * CFrame.new(0, roofY + 0.9, 0)
	egg(m, "BoardFish", Vector3.new(0.5, 1.1, 2.8), top * CFrame.Angles(0, math.pi / 2, 0), fishC, { Material = M.Wood })
	part(m, "BoardFishTail", Vector3.new(0.4, 1.1, 1.1), top * CFrame.new(1.6, 0, 0) * CFrame.Angles(math.rad(45), 0, 0), fishC, { Material = M.Wood })
	cyl(m, "BoardFishEye", 0.26, 0.56, top * CFrame.new(-0.9, 0.15, 0) * CFrame.Angles(0, math.pi / 2, 0), hex("#1d3340"))
	-- A cooler and a bucket at its feet.
	cooler(m, base * CFrame.new(W / 2 + 2, 0, 1) * CFrame.Angles(0, -0.25, 0))
	bucket(m, base * CFrame.new(-W / 2 - 1.8, 0, 1.2))

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Rows"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = BOARD_PPS
	gui.LightInfluence = 0.2
	gui.MaxDistance = 220
	gui.Parent = face
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.04, 0.03)
	title.Size = UDim2.fromScale(0.92, 0.17)
	title.Text = "BIGGEST CATCH"
	title.Font = Enum.Font.LuckiestGuy
	title.TextScaled = true
	title.TextColor3 = hex("#ffd54a")
	SignText.mark(title, "LuckiestGuy")
	title.Parent = gui
	local ts = Instance.new("UIStroke")
	ts.Color = hex("#3a2200")
	ts.Thickness = 5
	ts.LineJoinMode = Enum.LineJoinMode.Round
	ts.Parent = title
	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0.04, 0.2)
	sub.Size = UDim2.fromScale(0.92, 0.08)
	sub.Text = "This week's heaviest fish"
	sub.FontFace = BOLD
	sub.TextScaled = true
	sub.TextColor3 = hex("#cfe3f5")
	sub.Parent = gui
	for i = 1, Fishing.BOARD_TOP do
		local row = Instance.new("Frame")
		row.Name = `Row{i}`
		row.BackgroundColor3 = if i % 2 == 0 then hex("#2a4058") else hex("#33506d")
		row.BorderSizePixel = 0
		row.Position = UDim2.fromScale(0.04, 0.31 + (i - 1) * 0.132)
		row.Size = UDim2.fromScale(0.92, 0.115)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = row
		row.Parent = gui
		local function cell(name: string, x: number, w: number, align: Enum.TextXAlignment)
			local l = Instance.new("TextLabel")
			l.Name = name
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(x, 0.14)
			l.Size = UDim2.fromScale(w, 0.72)
			l.FontFace = BOLD
			l.TextSize = 22 -- (one size on every row, so a long name doesn't shrink its row)
			l.TextTruncate = Enum.TextTruncate.AtEnd
			l.TextXAlignment = align
			l.TextColor3 = Color3.new(1, 1, 1)
			l.Text = ""
			l.Parent = row
		end
		cell("Name", 0.03, 0.44, Enum.TextXAlignment.Left)
		cell("Fish", 0.48, 0.49, Enum.TextXAlignment.Right)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Locked = true
		end
	end
	m.Parent = parent
	FishingDeck.drawBoard(face, {})
	return face
end

-- Fills the board's rows: { name, fish (shared/Fishing id), kg }, heaviest first.
function FishingDeck.drawBoard(face: Instance, rows: { { name: string, fish: string, kg: number } })
	local gui = face:FindFirstChild("Rows")
	if not gui then
		return
	end
	local medals = { "🥇", "🥈", "🥉" }
	for i = 1, Fishing.BOARD_TOP do
		local row = gui:FindFirstChild(`Row{i}`)
		if not row then
			continue
		end
		local nameL = row:FindFirstChild("Name") :: TextLabel
		local fishL = row:FindFirstChild("Fish") :: TextLabel
		local r = rows[i]
		local gold = hex("#ffe17a")
		if r then
			local f = Fishing.fish(r.fish)
			local name = if #r.name > 12 then r.name:sub(1, 11) .. "…" else r.name
			nameL.Text = `{medals[i] or `{i}.`}  {name}`
			fishL.Text = `{if f then f.name else "Fish"}  {string.format("%.1f", r.kg)} kg`
			nameL.TextColor3 = if i == 1 then gold else Color3.new(1, 1, 1)
			fishL.TextColor3 = if f then Color3.fromHex(Fishing.rarity(f.rarity).color) else Color3.new(1, 1, 1)
		elseif i == 1 then
			nameL.Text = "Be the first! 🎣"
			nameL.TextColor3 = gold
			fishL.Text = ""
		else
			nameL.Text = `{i}.`
			nameL.TextColor3 = hex("#8e9aab")
			fishL.Text = ""
		end
	end
end

-- Frostfall Pool (the ice cave's Frozen Lake): a hole cut in the ice in front of each mark, the
-- marks, and a frosted FROSTFALL POOL sign on the shore by the old camp, icicles hanging off its
-- frame, snow on its posts, a lantern each side (the cave is dark), a tackle box and a bucket.
function FishingDeck.buildFrostfall(parent: Instance): Model?
	local spot = Fishing.spot("frostfall")
	local S = Fishing.FROSTFALL_SIGN
	if not spot or not spot.open or not S then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "FrostfallFishing"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for i, mk in spot.marks do
		mark(m, spot.id, i, CFrame.new(mk.x, mk.y, mk.z) * CFrame.Angles(0, mk.yaw, 0))
		local hx, hy, hz = Fishing.landing(spot.id, mk, 0, true)
		iceHole(m, hx, hz, 300 + i, hy)
	end
	local base = CFrame.new(S.x, S.y, S.z) * CFrame.Angles(0, S.yaw, 0)
	local text = "FROSTFALL POOL"
	local W, H, POST = 9.6, 2.4, 6.4
	local ICE_WOOD = hex("#4a5a66")
	local SNOW = hex("#f2f8fc")
	for _, sx in { -1, 1 } do
		local foot = base * CFrame.new(sx * (W / 2 + 0.55), 0, 0)
		part(m, "SignPost", Vector3.new(0.55, POST, 0.55), foot * CFrame.new(0, POST / 2, 0), ICE_WOOD, { Material = M.Wood, CanCollide = true, CastShadow = true })
		egg(m, "SignPostSnow", Vector3.new(0.9, 0.45, 0.9), foot * CFrame.new(0, POST + 0.12, 0), SNOW, { Material = M.Snow })
		egg(m, "SignPostDrift", Vector3.new(1.6, 0.7, 1.4), foot * CFrame.new(0, 0.1, 0), SNOW, { Material = M.Snow })
		lantern(m, base * CFrame.new(sx * (W / 2 + 3.2), 0, 0), 6)
	end
	local signCf = base * CFrame.new(0, POST - H / 2 - 0.5, 0)
	signBoard(m, "SpotSign", signCf, W, H, text, hex("#dff3fb"), hex("#ffffff"), hex("#1e4a6e"))
	-- Snow along the frame's top, icicles hanging off its bottom.
	part(m, "SignSnow", Vector3.new(W + 0.9, 0.3, 0.55), signCf * CFrame.new(0, H / 2 + 0.45, 0), SNOW, { Material = M.Snow })
	local rnd = Random.new(77)
	for k = 0, 9 do
		local x = -W / 2 + 0.4 + k * (W - 0.8) / 9
		local len = 0.25 + rnd:NextNumber() * 0.45
		part(m, "Icicle", Vector3.new(0.14, len, 0.14), signCf * CFrame.new(x, -H / 2 - 0.35 - len / 2, 0) * CFrame.Angles(0, math.rad(45), 0), hex("#cfefff"), { Material = M.Ice, Transparency = 0.15 })
	end
	-- A carved fish on top, frosted.
	local fishC = hex("#8fd8f6")
	local top = base * CFrame.new(0, POST + 0.55, 0)
	egg(m, "SignFish", Vector3.new(0.5, 0.9, 2.2), top * CFrame.Angles(0, math.pi / 2, 0), fishC, { Material = M.Ice })
	part(m, "SignFishTail", Vector3.new(0.4, 0.9, 0.9), top * CFrame.new(1.25, 0, 0) * CFrame.Angles(math.rad(45), 0, 0), fishC, { Material = M.Ice })
	cyl(m, "SignFishEye", 0.22, 0.56, top * CFrame.new(-0.7, 0.12, 0) * CFrame.Angles(0, math.pi / 2, 0), hex("#1d3340"))
	tackleBox(m, base * CFrame.new(-W / 2 - 0.6, 0, 1.9) * CFrame.Angles(0, -0.2, 0))
	bucket(m, base * CFrame.new(W / 2 + 1.6, 0, 1.6))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Locked = true
		end
	end
	m.Parent = parent
	return m
end

-- Seaport Quay (the west quay of Velora's harbour) and Snapper Bay (Mango Key's jetty).
function FishingDeck.buildSeaport(parent: Instance): Model?
	return buildSpot(parent, "seaport", Fishing.SEAPORT_SIGN, "SEAPORT FISHING", false)
end
function FishingDeck.buildSnapper(parent: Instance): Model?
	return buildSpot(parent, "snapper", Fishing.SNAPPER_SIGN, "SNAPPER BAY FISHING", true)
end

return FishingDeck
