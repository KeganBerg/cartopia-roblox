--!strict
-- The hub plaza's dressing (server/World builds the square, lawn and paths, then calls this): a
-- tall three-tier fountain with water jets, a CARTOPIA arch over each road into the square, double
-- lamp posts with string lights between them, slatted benches, bins, raised flower beds, banner
-- poles round the edge, round hedges and fat layered trees.
--
-- Built from plain parts in the style of popular Roblox games: big readable shapes, layered with
-- trims, steps, bands and small props so nothing is a bare block, Roblox's own materials for
-- texture (marble, slate, brick, wood planks, metal, grass, snow), saturated colours and glowing
-- accents. No uploaded meshes, so it looks the same on every device. Kept cheap: simple shapes
-- Roblox batches, shadows only on the big pieces, a light only in each lamp.
-- Preview: tools/emulate/hub.luau.

local SignText = require(script.Parent:WaitForChild("SignText"))

local HubPlaza = {}

local CREAM = Color3.fromHex("#f6ecd6")
local STONE = Color3.fromHex("#d9ccb2")
local STONE_DARK = Color3.fromHex("#9c8f7a")
local WATER = Color3.fromHex("#3cc3f5")
local WATER_FALL = Color3.fromHex("#a8e6ff")
local GOLD = Color3.fromHex("#ffc531")
local GOLD_DARK = Color3.fromHex("#d8901c")
local BLUE = Color3.fromHex("#2f6fe4")
local BLUE_DARK = Color3.fromHex("#1c3f94")
local BLUE_INSET = Color3.fromHex("#2558c0")
local TEAL = Color3.fromHex("#16807f")
local TEAL_DARK = Color3.fromHex("#0d4f55")
local IRON = Color3.fromHex("#2b3238")
local GLOW = Color3.fromHex("#ffd98a")
local WOOD = Color3.fromHex("#c7773b")
local TERRACOTTA = Color3.fromHex("#e0673a")
local SOIL = Color3.fromHex("#5a3a28")
local HEDGE = Color3.fromHex("#4f9a3a")
local HEDGE_LIGHT = Color3.fromHex("#6fbb45")
local TRUNK = Color3.fromHex("#7a4b2c")
local TILE_A = Color3.fromHex("#f0a35e")
local TILE_B = Color3.fromHex("#fbd36b")
local BANNERS = { Color3.fromHex("#e53950"), Color3.fromHex("#2f6fe4"), Color3.fromHex("#ffb300"), Color3.fromHex("#16a085") }
local BULBS = { Color3.fromHex("#ffd98a"), Color3.fromHex("#ff7aa8"), Color3.fromHex("#7fd8ff"), Color3.fromHex("#b8ff7a") }
-- Blooms in the flower beds by season (winter: snow and holly berries).
local FLOWERS: { [string]: { string } } = {
	summer = { "#ff5c8a", "#ffd23f", "#b06cff", "#ffffff", "#ff8a3d" },
	fall = { "#ff8a3d", "#ffd23f", "#c2185b", "#ffb627", "#e8452c" },
	spring = { "#ffa9c9", "#fff176", "#b39ddb", "#ffffff", "#81d4fa" },
	winter = { "#f4f8fb", "#d32f2f", "#f4f8fb", "#e53935", "#ffffff" },
}
-- Hedges and the beds' bushes by season: (main, lighter). Winter's are snow-dusted evergreens.
local HEDGES: { [string]: { Color3 } } = {
	winter = { Color3.fromHex("#3f6f4a"), Color3.fromHex("#e9f0f4") },
	fall = { Color3.fromHex("#5c8a34"), Color3.fromHex("#b5a33a") },
}
-- Tree crowns by season (Catalog.SEASON), bright and few.
local LEAVES: { [string]: { string } } = {
	fall = { "#ff7a1a", "#e8452c", "#ffb627", "#f05a28" },
	winter = { "#f4f8fb", "#e6eef3", "#f4f8fb" }, -- snow-laden crowns over evergreen (see tree)
	spring = { "#ffa9c9", "#8fd14f", "#ff8fb8", "#6fc243" },
	summer = { "#5cb83a", "#7bcf48", "#47a23a", "#8edb57" },
}
local EVERGREEN = Color3.fromHex("#3f6f4a")

local LAWN_R = 88 -- the lawn's radius (server/World)
local LAMP_R = 104 -- the round path's outer edge, where lamps and benches stand
local ENTRY = 153 -- the arches, in from the square's edge (half the square, 160, less a little)
-- The fountain and the lawn's flower beds are built full size, then shrunk to these (the square
-- shrank from 520 to 320 across on 2026-12-09, so it's a short walk).
local FOUNTAIN = 0.55
local PLANTER = 0.32
local CENTREPIECE = 0.7
-- The street furniture, built at the old size and shrunk to fit a Roblox avatar (about 5 studs
-- tall; 2026-12-11, Kegan: a bench's seat was at his head). Bench seat 2 studs up, lamps' arms
-- about 16.5, bins 3, stall counters about chest high, banner poles 28.
local BENCH = 0.45
local BIN = 0.55
local LAMP = 0.5
local STALL = 0.6
local POLE = 0.6
local HEDGE_K = 0.5
-- Where the stalls, stages and booths stand: SPOT_OUT out along a road into the square and
-- SPOT_SIDE to either side of it.
local SPOT_OUT, SPOT_SIDE = 124, 54
local LAMP_TOP = 33 -- the lamps' crossarm, where the string lights hang from

local M = Enum.Material

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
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

local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing up

-- A round disc or drum standing on y (its bottom), d across and h tall.
local function drum(parent: Instance, name: string, d: number, h: number, at: Vector3, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, Vector3.new(h, d, d), CFrame.new(at + Vector3.new(0, h / 2, 0)) * UP, color, opts)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent: Instance, name: string, d: number, at: Vector3, color: Color3, opts: { [string]: any }?): Part
	local p = part(parent, name, Vector3.new(d, d, d), CFrame.new(at), color, opts)
	p.Shape = Enum.PartType.Ball
	return p
end

-- A thin rod from a to b (wires, chains, branches).
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, color: Color3, opts: { [string]: any }?): Part
	return part(parent, name, Vector3.new(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, opts)
end

-- Water drops: a soft round spray that falls back under gravity.
local function spray(parent: Attachment, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Spray"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#e9f9ff"), Color3.fromHex("#7fd6ff"))
	e.LightEmission = 0.4
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 2.6) })
	e.Acceleration = Vector3.new(0, -60, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Drag = 0.4
	e.LockedToPart = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
end

local function attachment(parent: BasePart, cf: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.CFrame = cf
	a.Parent = parent
	return a
end

-- A warm glow round a lantern, for the evening.
local function glow(parent: BasePart, range: number)
	local l = Instance.new("PointLight")
	l.Color = GLOW
	l.Range = range
	l.Brightness = 1.4
	l.Shadows = false
	l.Parent = parent
end

-- A prompt that lets a player use a hub prop (server/HubProps does what it does, client/HubProps
-- plays its sound). kind: the attribute HubProp it carries.
local function usePrompt(parent: BasePart, kind: string, action: string, object: string, reach: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "HubPropPrompt"
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = reach
	p.RequiresLineOfSight = false
	p:SetAttribute("HubProp", kind)
	p.Parent = parent
	return p
end

-- A burst of sparkles on `parent` (an attachment), fired by server/HubProps with :Emit (named Burst).
local function burst(parent: Instance, colours: { Color3 }, size: number, speed: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Burst"
	e.Rate = 0
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(colours[1], colours[#colours])
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Acceleration = Vector3.new(0, -speed * 1.2, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
end

-- Shrinks everything in `model` by k toward `origin` (parts' sizes and places, and the attachments
-- in them), keeping each part's turn.
local function shrink(model: Instance, origin: Vector3, k: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local cf = d.CFrame
			d.Size *= k
			d.CFrame = (cf - cf.Position) + origin + (cf.Position - origin) * k
		elseif d:IsA("Attachment") then
			local cf = d.CFrame
			d.CFrame = (cf - cf.Position) + cf.Position * k
		elseif d:IsA("ParticleEmitter") then
			-- Sprays reach a k as far, with drops a k as big.
			d.Speed = NumberRange.new(d.Speed.Min * k, d.Speed.Max * k)
			d.Acceleration *= k
			local keys = {}
			for _, p in d.Size.Keypoints do
				table.insert(keys, NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k))
			end
			d.Size = NumberSequence.new(keys)
		end
	end
end

-- Builds a prop with `build` into a model of its own named `name`, then shrinks it by k toward
-- `origin` (its foot).
local function scaled(m: Instance, name: string, origin: Vector3, k: number, build: (Instance) -> ())
	local p = Instance.new("Model")
	p.Name = name
	p.Parent = m
	build(p)
	shrink(p, origin, k)
end

-- A bowl of the fountain at height y: a tapered underside of stacked drums, the bowl, a gold
-- lip with a row of drips round it, and its water.
local function bowl(f: Instance, d: number, y: number, drips: number)
	drum(f, "BowlFoot", d * 0.42, 2, Vector3.new(0, y - 4, 0), STONE, { Material = M.Marble })
	drum(f, "BowlUnder", d * 0.7, 2, Vector3.new(0, y - 2, 0), STONE, { Material = M.Marble })
	drum(f, "Bowl", d, 4, Vector3.new(0, y, 0), CREAM, { Material = M.Marble, CastShadow = true })
	drum(f, "BowlLip", d + 4, 1.3, Vector3.new(0, y + 3.4, 0), GOLD, { Material = M.Metal })
	drum(f, "BowlWater", d - 4, 0.8, Vector3.new(0, y + 4.1, 0), WATER, { Material = M.Glass, Transparency = 0.1, CanCollide = false })
	for k = 0, drips - 1 do
		local a = (k + 0.5) * math.pi * 2 / drips
		ball(f, "Drip", 3, Vector3.new(math.cos(a) * (d / 2 + 1.2), y + 2.6, math.sin(a) * (d / 2 + 1.2)), GOLD_DARK, { Material = M.Metal })
	end
end

-- The fountain: a round paved apron with a ring of bright tiles, a stepped pool with a chunky
-- marble rim, eight jets on little plinths arcing in, a banded pedestal carrying two bowls that
-- spill water sheets into the tier below, and a golden crown shooting a jet up.
local function fountain(m: Instance, top: number)
	local f = Instance.new("Model")
	f.Name = "Fountain"
	f.Parent = m
	local y = top
	drum(f, "Apron", 176, 0.6, Vector3.new(0, y + 1.0, 0), CREAM, { Material = M.Pavement })
	for k = 0, 23 do
		local a = (k + 0.5) * math.pi / 12
		local at = Vector3.new(math.cos(a) * 74, y + 1.75, math.sin(a) * 74)
		part(f, "Tile", Vector3.new(12, 0.3, 17), CFrame.lookAt(at, Vector3.new(0, at.Y, 0)), if k % 2 == 0 then TILE_A else TILE_B, { Material = M.Slate })
		-- A dark stud between tiles, out at the ring's edge.
		local b = k * math.pi / 12
		ball(f, "Stud", 2.4, Vector3.new(math.cos(b) * 84, y + 1.7, math.sin(b) * 84), STONE_DARK)
	end
	-- The pool: its floor, the water, a low step round it and a rim of 24 marble blocks.
	local base = y + 1.6
	drum(f, "PoolFloor", 124, 1.4, Vector3.new(0, base, 0), STONE_DARK, { Material = M.Slate })
	local water = drum(f, "Water", 116, 2.2, Vector3.new(0, base + 1.4, 0), WATER, { Transparency = 0.12, Reflectance = 0.15, CanCollide = false, Material = M.Glass })
	for k = 0, 23 do
		local a = k * math.pi / 12
		local at = Vector3.new(math.cos(a) * 61, base + 2.6, math.sin(a) * 61)
		local face = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
		part(f, "Step", Vector3.new(17.6, 1.6, 4), face * CFrame.new(0, -1.8, 5), STONE_DARK, { Material = M.Slate })
		part(f, "Rim", Vector3.new(16.6, 5.2, 7), face, STONE, { CastShadow = true, Material = M.Marble })
		part(f, "RimCap", Vector3.new(17.2, 1.2, 8.4), face * CFrame.new(0, 3.2, 0), CREAM, { Material = M.Marble })
	end
	-- Eight wishing spots round the rim (anyone at the rim is near one): toss a coin, a splash.
	for k = 0, 7 do
		local a = (k + 0.5) * math.pi / 4
		local spot = part(f, "WishSpot", Vector3.new(2, 2, 2), CFrame.new(math.cos(a) * 56, base + 2.6, math.sin(a) * 56), WATER, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		burst(attachment(spot, CFrame.new()), { Color3.fromHex("#ffe17a"), WATER_FALL }, 1.6, 22)
		usePrompt(spot, "fountain", "Make a wish", "Fountain", 14)
	end
	-- Jets on little plinths in the water, arcing in towards the pedestal.
	for k = 0, 7 do
		local a = (k + 0.5) * math.pi / 4
		local at = Vector3.new(math.cos(a) * 52, base + 1.4, math.sin(a) * 52)
		drum(f, "JetPlinth", 5, 3.4, at, STONE, { Material = M.Marble })
		drum(f, "JetRing", 5.8, 0.8, at + Vector3.new(0, 3.4, 0), GOLD, { Material = M.Metal })
		local nozzle = ball(f, "Nozzle", 3, at + Vector3.new(0, 5, 0), GOLD, { Material = M.Metal })
		-- Pointing up and in: an emitter's Top is its attachment's +Y.
		local inward = Vector3.new(-math.cos(a), 0, -math.sin(a))
		local dir = (Vector3.new(0, 1, 0) + inward * 0.75).Unit
		local right = Vector3.new(-inward.Z, 0, inward.X)
		local att = attachment(nozzle, CFrame.fromMatrix(Vector3.zero, right, dir))
		spray(att, { Rate = 22, Speed = NumberRange.new(34, 38), Lifetime = NumberRange.new(1.1, 1.3), SpreadAngle = Vector2.new(3, 3) })
	end
	-- The pedestal: a stepped plinth, a column with gold bands, and the two bowls, each with a
	-- falling sheet of water round it.
	local w = base + 3.6
	drum(f, "Plinth", 30, 2.4, Vector3.new(0, w - 1, 0), STONE_DARK, { Material = M.Slate, CastShadow = true })
	drum(f, "Plinth", 22, 2.4, Vector3.new(0, w + 1.4, 0), STONE, { Material = M.Marble })
	drum(f, "Column", 13, 14, Vector3.new(0, w + 3.8, 0), CREAM, { Material = M.Marble, CastShadow = true })
	drum(f, "ColumnBand", 14.4, 1.2, Vector3.new(0, w + 7, 0), GOLD, { Material = M.Metal })
	drum(f, "ColumnBand", 14.4, 1.2, Vector3.new(0, w + 13, 0), GOLD, { Material = M.Metal })
	local b1 = w + 22
	bowl(f, 54, b1, 16)
	drum(f, "Sheet", 55, b1 - w - 4, Vector3.new(0, w, 0), WATER_FALL, { Transparency = 0.7, CanCollide = false, CanQuery = false })
	drum(f, "Column", 9, 13, Vector3.new(0, b1 + 4.9, 0), CREAM, { Material = M.Marble, CastShadow = true })
	drum(f, "ColumnBand", 10.2, 1, Vector3.new(0, b1 + 10, 0), GOLD, { Material = M.Metal })
	local b2 = b1 + 21
	bowl(f, 28, b2, 10)
	drum(f, "Sheet", 29, b2 - b1 - 8.5, Vector3.new(0, b1 + 4.9, 0), WATER_FALL, { Transparency = 0.7, CanCollide = false, CanQuery = false })
	-- The golden crown: a stem, a ring of balls and a big orb, shooting a jet up.
	drum(f, "Stem", 4, 7, Vector3.new(0, b2 + 4, 0), GOLD_DARK, { Material = M.Metal })
	for k = 0, 5 do
		local a = k * math.pi / 3
		ball(f, "Crown", 3.4, Vector3.new(math.cos(a) * 5, b2 + 9, math.sin(a) * 5), GOLD, { Material = M.Metal })
	end
	local orb = ball(f, "Orb", 8, Vector3.new(0, b2 + 13, 0), GOLD, { Reflectance = 0.2, CastShadow = true, Material = M.Metal })
	local att = attachment(orb, CFrame.new(0, 3.5, 0))
	spray(att, { Rate = 40, Speed = NumberRange.new(30, 36), Lifetime = NumberRange.new(1.3, 1.6), SpreadAngle = Vector2.new(9, 9) })
	-- Splashes where the sheets land.
	local splash = attachment(water, CFrame.new(1.2, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2))
	spray(splash, { Rate = 18, Speed = NumberRange.new(8, 12), Lifetime = NumberRange.new(0.6, 0.8), SpreadAngle = Vector2.new(70, 70), Size = NumberSequence.new(2.4, 3.4) })
end

-- A CARTOPIA arch over the road into the square at `cf` (its middle on the ground, facing out).
local function arch(m: Instance, cf: CFrame, n: number): { Vector3 }
	local a = Instance.new("Model")
	a.Name = "Arch"
	a.Parent = m
	local SPAN, H = 72, 46
	for _, s in { -1, 1 } do
		local x = s * SPAN / 2
		-- A stepped brick foot, a painted shaft with sunken panels and gold bands, a stepped cap.
		part(a, "PillarFoot", Vector3.new(18, 3, 18), cf * CFrame.new(x, 1.5, 0), BLUE_DARK, { Material = M.Brick, CastShadow = true })
		part(a, "PillarBase", Vector3.new(15, 4, 15), cf * CFrame.new(x, 5, 0), BLUE_DARK, { Material = M.Brick, CastShadow = true })
		part(a, "Pillar", Vector3.new(11, H - 7, 11), cf * CFrame.new(x, 7 + (H - 7) / 2, 0), BLUE, { CastShadow = true })
		-- Sunken panels on the sides and the inner face (the outer face carries a banner).
		for _, f in { CFrame.new(0, 0, 5.6), CFrame.new(-5.6, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), CFrame.new(5.6, 0, 0) * CFrame.Angles(0, math.pi / 2, 0) } do
			part(a, "Panel", Vector3.new(7, 14, 0.5), cf * CFrame.new(x, 19.5, 0) * f, BLUE_INSET)
		end
		part(a, "Band", Vector3.new(12.4, 2.2, 12.4), cf * CFrame.new(x, 9.6, 0), GOLD, { Material = M.Metal })
		part(a, "Band", Vector3.new(12.4, 1.6, 12.4), cf * CFrame.new(x, 28.6, 0), GOLD, { Material = M.Metal })
		part(a, "PillarCap", Vector3.new(13.6, 2, 13.6), cf * CFrame.new(x, H + 1, 0), GOLD_DARK, { Material = M.Metal })
		part(a, "PillarCap", Vector3.new(15.4, 2.4, 15.4), cf * CFrame.new(x, H + 3.2, 0), GOLD, { Material = M.Metal })
		drum(a, "FinialFoot", 6, 2, (cf * CFrame.new(x, H + 4.4, 0)).Position, GOLD_DARK, { Material = M.Metal })
		ball(a, "Finial", 7, (cf * CFrame.new(x, H + 9, 0)).Position, GOLD, { Reflectance = 0.15, Material = M.Metal })
		-- A banner hung on the pillar's outer face, the colours turning from arch to arch.
		local face = cf * CFrame.new(x, 0, -5.85)
		local colour = BANNERS[(n + (if s > 0 then 1 else 0)) % #BANNERS + 1]
		part(a, "BannerRod", Vector3.new(9, 0.8, 0.8), face * CFrame.new(0, 26.6, -0.4), GOLD, { Material = M.Metal })
		part(a, "Banner", Vector3.new(7.4, 13.4, 0.3), face * CFrame.new(0, 19.6, -0.3), colour, { Material = M.Fabric })
		part(a, "BannerFringe", Vector3.new(7.6, 1, 0.5), face * CFrame.new(0, 12.6, -0.35), GOLD, { Material = M.Fabric })
		local medal = part(a, "BannerBadge", Vector3.new(0.5, 4.4, 4.4), face * CFrame.new(0, 20.4, -0.5) * CFrame.Angles(0, math.pi / 2, 0), CREAM)
		medal.Shape = Enum.PartType.Cylinder
	end
	-- The beam: a cornice of gold dentils along its top, gold trims, the name on both faces.
	part(a, "Beam", Vector3.new(SPAN + 8, 15, 8), cf * CFrame.new(0, H - 9.5, 0), BLUE, { CastShadow = true })
	part(a, "Trim", Vector3.new(SPAN + 12, 2.2, 9.4), cf * CFrame.new(0, H - 1, 0), GOLD, { Material = M.Metal })
	part(a, "Trim", Vector3.new(SPAN + 4, 1.8, 9.4), cf * CFrame.new(0, H - 17.6, 0), GOLD, { Material = M.Metal })
	for k = -5, 5, 2 do
		part(a, "Dentil", Vector3.new(2.2, 1.6, 10), cf * CFrame.new(k * 7, H - 2.9, 0), GOLD_DARK, { Material = M.Metal })
	end
	-- A raised name panel on each face of the beam: a gold frame round a dark blue board.
	for _, side in { -1, 1 } do
		-- (Its Back face, +Z, looks out from the beam.)
		local at = cf * CFrame.new(0, H - 9.5, side * 4.4) * (if side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
		part(a, "SignFrame", Vector3.new(62, 12.4, 0.8), at, GOLD, { Material = M.Metal })
		local board = part(a, "Sign", Vector3.new(59, 10, 1.2), at * CFrame.new(0, 0, 0.3), BLUE_DARK)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.CanvasSize = Vector2.new(472, 80)
		gui.LightInfluence = 0
		gui.Parent = board
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 0.9)
		text.Position = UDim2.fromScale(0, 0.05)
		text.BackgroundTransparency = 1
		text.Text = "CARTOPIA"
		text.TextScaled = true
		text.Font = Enum.Font.LuckiestGuy
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeColor3 = Color3.fromHex("#0b1f4d")
		text.TextStrokeTransparency = 0
		SignText.mark(text, "LuckiestGuy")
		text.Parent = gui
	end
	-- Glowing bulbs along the underside.
	for k = -4, 4 do
		ball(a, "Bulb", 2.6, (cf * CFrame.new(k * 7.6, H - 20, 0)).Position, GLOW, { Material = M.Neon, CanCollide = false })
	end
	-- A wheel on top, the game's car in a word: a tyre, a gold rim, spokes and a glowing hub.
	local wheel = cf * CFrame.new(0, H + 9, 0) * CFrame.Angles(0, math.pi / 2, 0)
	local tyre = part(a, "Tyre", Vector3.new(3.4, 21, 21), wheel, IRON, { CastShadow = true })
	tyre.Shape = Enum.PartType.Cylinder
	local rim = part(a, "Rim", Vector3.new(3.8, 15, 15), wheel, GOLD, { Material = M.Metal })
	rim.Shape = Enum.PartType.Cylinder
	local inner = part(a, "RimInner", Vector3.new(4, 11.6, 11.6), wheel, BLUE_DARK)
	inner.Shape = Enum.PartType.Cylinder
	for k = 0, 4 do
		local ang = k * math.pi * 2 / 5
		part(a, "Spoke", Vector3.new(4.2, 1.4, 5.6), wheel * CFrame.Angles(ang, 0, 0) * CFrame.new(0, 0, 3), GOLD, { Material = M.Metal })
	end
	local hub = part(a, "WheelHub", Vector3.new(4.4, 4.4, 4.4), wheel, GLOW, { Material = M.Neon })
	hub.Shape = Enum.PartType.Cylinder
	-- Where bunting can hang from: just under each pillar's cap.
	return { (cf * CFrame.new(-SPAN / 2, H - 2, 0)).Position, (cf * CFrame.new(SPAN / 2, H - 2, 0)).Position }
end

-- A lantern hanging at `at` (its middle): a cap, a glowing core between corner posts, a foot.
local function lantern(m: Instance, at: Vector3, lit: boolean)
	part(m, "LanternCap", Vector3.new(4.6, 1, 4.6), CFrame.new(at + Vector3.new(0, 2.6, 0)), TEAL_DARK, { Material = M.Metal })
	ball(m, "LanternTop", 1.8, at + Vector3.new(0, 3.4, 0), GOLD, { Material = M.Metal })
	local core = part(m, "Lantern", Vector3.new(3.2, 4.2, 3.2), CFrame.new(at), GLOW, { Material = M.Neon, CanCollide = false })
	-- (No corner posts: 64 of them across the square, too small to see from a car or the sky.)
	part(m, "LanternFoot", Vector3.new(3.8, 0.8, 3.8), CFrame.new(at + Vector3.new(0, -2.5, 0)), TEAL_DARK, { Material = M.Metal })
	if lit then
		glow(core, 30)
	end
end

-- A double lamp post: a stepped base, a teal post with gold bands, a crossarm with a lantern
-- hanging from each end, and a finial on top. `along`: the direction the arm runs.
local function lamp(m: Instance, at: Vector3, along: Vector3)
	part(m, "LampFoot", Vector3.new(7, 1.6, 7), CFrame.new(at + Vector3.new(0, 0.8, 0)), TEAL_DARK, { Material = M.Metal })
	part(m, "LampBase", Vector3.new(4.6, 3.4, 4.6), CFrame.new(at + Vector3.new(0, 3.3, 0)), TEAL_DARK, { Material = M.Metal })
	local post = part(m, "LampPost", Vector3.new(LAMP_TOP - 5, 2.4, 2.4), CFrame.new(at + Vector3.new(0, (LAMP_TOP + 5) / 2, 0)) * UP, TEAL, { Material = M.Metal })
	post.Shape = Enum.PartType.Cylinder
	for _, h in { 7, 12, LAMP_TOP - 3 } do
		drum(m, "LampBand", 3.4, 0.9, at + Vector3.new(0, h, 0), GOLD, { Material = M.Metal })
	end
	local arm = CFrame.lookAt(at + Vector3.new(0, LAMP_TOP, 0), at + Vector3.new(0, LAMP_TOP, 0) + along)
	part(m, "LampArm", Vector3.new(1.2, 1.2, 15), arm, TEAL_DARK, { Material = M.Metal })
	for _, s in { -1, 1 } do
		local tip = (arm * CFrame.new(0, 0, s * 7)).Position
		ball(m, "ArmEnd", 1.8, tip, GOLD, { Material = M.Metal })
		rod(m, "Chain", tip, tip - Vector3.new(0, 2.2, 0), 0.4, IRON)
		lantern(m, tip - Vector3.new(0, 5.6, 0), s > 0)
	end
	drum(m, "LampCrown", 2.8, 2.6, at + Vector3.new(0, LAMP_TOP + 0.6, 0), GOLD_DARK, { Material = M.Metal })
	ball(m, "LampTop", 2.6, at + Vector3.new(0, LAMP_TOP + 4.2, 0), GOLD, { Material = M.Metal })
end

-- String lights from a to b: a sagging wire with coloured bulbs along it.
local function lights(m: Instance, a: Vector3, b: Vector3, sag: number, bulbs: number, k0: number)
	local function at(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
	end
	local SEG = 3
	for i = 0, SEG - 1 do
		rod(m, "Wire", at(i / SEG), at((i + 1) / SEG), 0.25, IRON, { CanCollide = false, CanQuery = false })
	end
	for i = 1, bulbs do
		ball(m, "Bulb", 1.1, at(i / (bulbs + 1)) - Vector3.new(0, 0.6, 0), BULBS[(i + k0) % #BULBS + 1], { Material = M.Neon, CanCollide = false, CanQuery = false })
	end
end

-- A park bench facing `face`'s front: iron sides with armrests, a seat of three wooden slats and
-- a back of two.
local function bench(m: Instance, face: CFrame)
	for _, s in { -1, 1 } do
		part(m, "BenchLeg", Vector3.new(1, 4.2, 4.6), face * CFrame.new(s * 7, 2.1, 0), IRON, { Material = M.Metal })
		part(m, "BenchArm", Vector3.new(1.2, 0.8, 5.4), face * CFrame.new(s * 7, 5.8, -0.2), IRON, { Material = M.Metal })
	end
	-- One plank seat and one plank back (the planks' own texture draws the slats): every bench
	-- piece is always loaded, and the square has 16 benches.
	part(m, "BenchSlat", Vector3.new(14.8, 0.7, 5), face * CFrame.new(0, 4.4, 0), WOOD, { Material = M.WoodPlanks })
	part(m, "BenchBack", Vector3.new(15, 3.7, 0.6), face * CFrame.new(0, 7.7, 2.6) * CFrame.Angles(math.rad(-12), 0, 0), WOOD, { Material = M.WoodPlanks })
	-- Two places to sit, facing the bench's front: the E prompt sits you down (server/HubProps);
	-- walking into one doesn't (CanTouch off), and jump gets you up.
	for _, s in { -1, 1 } do
		local seat = Instance.new("Seat")
		seat.Name = "BenchSeat"
		seat.Size = Vector3.new(5, 0.4, 4)
		seat.CFrame = face * CFrame.new(s * 3.6, 4.95, 0)
		seat.Anchored = true
		seat.CanCollide = false
		seat.CanTouch = false
		seat.Transparency = 1
		seat.Parent = m
		usePrompt(seat, "bench", "Sit", "Bench", 7)
	end
end

-- A park bin: an iron drum with a gold band and a domed lid.
local function bin(m: Instance, at: Vector3)
	drum(m, "BinFoot", 4.6, 0.6, at, IRON, { Material = M.Metal })
	drum(m, "Bin", 4, 5, at + Vector3.new(0, 0.6, 0), TEAL, { Material = M.Metal })
	drum(m, "BinBand", 4.3, 0.6, at + Vector3.new(0, 4.6, 0), GOLD, { Material = M.Metal })
	local lid = ball(m, "BinLid", 3.8, at + Vector3.new(0, 5.6, 0), TEAL_DARK, { Material = M.Metal })
	burst(attachment(lid, CFrame.new()), { Color3.fromHex("#ffffff"), Color3.fromHex("#b8ff7a") }, 1, 10)
	usePrompt(lid, "bin", "Tidy up", "Bin", 7)
end

-- A raised round flower bed: a brick drum with a cream rim, soil, a round bush in the middle,
-- blooms round it and ivy spilling over the edge.
local function planter(m: Instance, at: Vector3, rng: Random, flowers: { string }, bush: Color3, leafy: Enum.Material)
	drum(m, "PlanterFoot", 37, 1, at, STONE_DARK, { Material = M.Slate })
	drum(m, "Planter", 34, 4.5, at + Vector3.new(0, 1, 0), TERRACOTTA, { Material = M.Brick, CastShadow = true })
	drum(m, "PlanterRim", 36.4, 1, at + Vector3.new(0, 5.5, 0), CREAM, { Material = M.Marble })
	drum(m, "Soil", 31, 0.6, at + Vector3.new(0, 6.3, 0), SOIL, { CanCollide = false, Material = M.Ground })
	ball(m, "Bush", 14, at + Vector3.new(0, 11, 0), bush, { CanCollide = false, CastShadow = true, Material = leafy })
	ball(m, "Bush", 8, at + Vector3.new(3, 16.5, 2), bush, { CanCollide = false, Material = leafy })
	for k = 0, 5 do
		local a = k * math.pi * 2 / 6 + rng:NextNumber(-0.15, 0.15)
		local r = rng:NextNumber(10, 12.5)
		local c = Color3.fromHex(flowers[(k % #flowers) + 1])
		ball(m, "Bloom", rng:NextNumber(4, 5.2), at + Vector3.new(math.cos(a) * r, 8.2, math.sin(a) * r), c, { CanCollide = false })
	end
	for k = 0, 3 do
		local a = k * math.pi / 2 + 0.4
		ball(m, "Ivy", 4.6, at + Vector3.new(math.cos(a) * 17.6, 5.2, math.sin(a) * 17.6), HEDGE, { CanCollide = false, Material = M.Grass })
	end
end

-- A banner pole on the square's edge: a stone foot, an iron pole, a gold ball and a long banner
-- on a crossbar, `face` turned so the banner faces into the square.
local function pole(m: Instance, at: Vector3, face: CFrame, colour: Color3)
	drum(m, "PoleFoot", 5, 2, at, STONE, { Material = M.Marble })
	local p = part(m, "Pole", Vector3.new(44, 1.4, 1.4), CFrame.new(at + Vector3.new(0, 24, 0)) * UP, IRON, { Material = M.Metal })
	p.Shape = Enum.PartType.Cylinder
	ball(m, "PoleTop", 2.6, at + Vector3.new(0, 47, 0), GOLD, { Material = M.Metal })
	local f = face.Rotation + at
	part(m, "PoleBar", Vector3.new(10, 0.6, 0.6), f * CFrame.new(4.4, 42, 0), GOLD, { Material = M.Metal })
	part(m, "PoleBanner", Vector3.new(8, 18, 0.3), f * CFrame.new(4.8, 32.4, 0), colour, { Material = M.Fabric })
	part(m, "PoleStripe", Vector3.new(8.1, 1.2, 0.4), f * CFrame.new(4.8, 37, 0), CREAM, { Material = M.Fabric })
	part(m, "PoleFringe", Vector3.new(8.2, 1, 0.4), f * CFrame.new(4.8, 23, 0), GOLD, { Material = M.Fabric })
end

-- A fat round tree: a thick trunk on root flares, a branch, and a crown of overlapping balls in
-- the season's colours (in winter, snow lying on an evergreen).
local function tree(m: Instance, at: Vector3, size: number, leaves: { string }, rng: Random, winter: boolean)
	local trunk = part(m, "Trunk", Vector3.new(size * 0.6, size * 0.2, size * 0.2), CFrame.new(at + Vector3.new(0, size * 0.3, 0)) * UP, TRUNK, { Material = M.Wood })
	trunk.Shape = Enum.PartType.Cylinder
	local c = Color3.fromHex(leaves[rng:NextInteger(1, #leaves)])
	local h, s, v = c:ToHSV()
	local dark = if winter then EVERGREEN else Color3.fromHSV(h, s, v * 0.82)
	local leafy = if winter then M.Snow else M.Grass
	local under = if winter then M.Grass else leafy
	local a = rng:NextNumber(0, math.pi * 2)
	rod(m, "Branch", at + Vector3.new(0, size * 0.45, 0), at + Vector3.new(math.cos(a) * size * 0.3, size * 0.7, math.sin(a) * size * 0.3), size * 0.07, TRUNK, { Material = M.Wood })
	ball(m, "Crown", size * 0.78, at + Vector3.new(0, size * 0.85, 0), c, { CanCollide = false, CastShadow = true, Material = leafy })
	ball(m, "Crown", size * 0.55, at + Vector3.new(math.cos(a) * size * 0.32, size * 0.66, math.sin(a) * size * 0.32), dark, { CanCollide = false, Material = under })
	ball(m, "Crown", size * 0.5, at + Vector3.new(-math.cos(a) * size * 0.28, size * 1.1, -math.sin(a) * size * 0.28), c, { CanCollide = false, Material = leafy })
end

-- A corner tree: the round one below on a "HubTree" model, which every player's screen swaps for
-- the towns' own detailed pine or oak once its meshes are down (client/HubTrees).
local function cornerTree(m: Instance, at: Vector3, size: number, leaves: { string }, rng: Random, winter: boolean, kind: string)
	local t = Instance.new("Model")
	t.Name = "HubTree"
	t:SetAttribute("Kind", kind)
	t:SetAttribute("Foot", at)
	t:SetAttribute("Height", size * 1.2)
	tree(t, at, size, leaves, rng, winter)
	t.Parent = m
end

-- Bunting from a to b: a sagging cord with little diamond flags in bright colours.
local function bunting(m: Instance, a: Vector3, b: Vector3, k0: number)
	local function at(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, 7 * 4 * t * (1 - t), 0)
	end
	for i = 0, 3 do
		rod(m, "Cord", at(i / 4), at((i + 1) / 4), 0.3, CREAM, { CanCollide = false, CanQuery = false })
	end
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local count = math.max(4, math.floor(flat.Magnitude / 9))
	for i = 1, count do
		local p = at(i / (count + 1))
		local face = CFrame.lookAt(p, p + flat) * CFrame.Angles(0, math.pi / 2, 0)
		part(m, "Pennant", Vector3.new(2.6, 2.6, 0.2), face * CFrame.new(0, -1.9, 0) * CFrame.Angles(0, 0, math.pi / 4), BANNERS[(i + k0) % #BANNERS + 1], { Material = M.Fabric, CanCollide = false, CanQuery = false })
	end
end

-- A market stall facing the fountain (`cf`'s front, -Z): a wooden counter under a striped
-- awning with a scalloped edge, a name board on top, and a few of its wares on the counter.
local STALLS = {
	{ name = "Cocoa Corner", colour = Color3.fromHex("#8d4a2b"), wares = { "#6d3b1f", "#f6ecd6", "#6d3b1f" }, give = "cocoa", action = "Grab a cocoa" },
	{ name = "Pop Balloons", colour = Color3.fromHex("#e53950"), wares = { "#ff7aa8", "#7fd8ff", "#ffd23f" }, balloons = true, give = "balloon", action = "Grab a balloon" },
	{ name = "Snack Shack", colour = Color3.fromHex("#ffb300"), wares = { "#ff8a3d", "#ffd23f", "#e53950" }, give = "snack", action = "Grab a snack" },
}
local function stall(m: Instance, cf: CFrame, kind: any, rng: Random)
	local s = Instance.new("Model")
	s.Name = "Stall"
	s.Parent = m
	local c = kind.colour
	part(s, "StallFloor", Vector3.new(24, 0.6, 15), cf * CFrame.new(0, 0.3, 0.5), STONE, { Material = M.Pavement })
	part(s, "StallBack", Vector3.new(20, 12, 1), cf * CFrame.new(0, 6.6, 6), c, { Material = M.WoodPlanks, CastShadow = true })
	part(s, "Counter", Vector3.new(21, 5, 4), cf * CFrame.new(0, 3.1, -3.5), c, { Material = M.WoodPlanks, CastShadow = true })
	part(s, "CounterPanel", Vector3.new(17, 3, 0.4), cf * CFrame.new(0, 3.1, -5.6), CREAM, { Material = M.WoodPlanks })
	local top = part(s, "CounterTop", Vector3.new(22, 0.6, 5), cf * CFrame.new(0, 5.9, -3.5), CREAM, { Material = M.Marble })
	usePrompt(top, kind.give, kind.action, kind.name, 12)
	for _, px in { -10.5, 10.5 } do
		for _, pz in { -5.6, 6 } do
			part(s, "StallPost", Vector3.new(1, 15, 1), cf * CFrame.new(px, 7.8, pz), WOOD, { Material = M.Wood })
		end
	end
	-- The awning: five stripes sloping down to the front, a scalloped edge under it.
	local tilt = cf * CFrame.new(0, 16, 0.2) * CFrame.Angles(math.rad(14), 0, 0)
	for i = -2, 2 do
		part(s, "Awning", Vector3.new(4.6, 0.5, 15), tilt * CFrame.new(i * 4.6, 0, 0), if i % 2 == 0 then c else Color3.new(1, 1, 1), { Material = M.Fabric, CastShadow = i == 0 })
	end
	for i = -5, 5, 2 do
		ball(s, "Scallop", 3.2, (tilt * CFrame.new(i * 2.1, -0.6, -7.4)).Position, if i % 2 == 0 then c else Color3.new(1, 1, 1), { Material = M.Fabric, CanCollide = false })
	end
	-- The name board over the awning (turned round: its Back face, +Z, carries the words).
	local board = part(s, "StallSign", Vector3.new(17, 4.4, 0.8), cf * CFrame.new(0, 20.6, -4) * CFrame.Angles(0, math.pi, 0), Color3.fromHex("#1a2340"))
	part(s, "StallSignFrame", Vector3.new(18, 5.4, 0.5), cf * CFrame.new(0, 20.6, -3.4), GOLD, { Material = M.Metal })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(340, 88)
	gui.LightInfluence = 0
	gui.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.94, 0.84)
	t.Position = UDim2.fromScale(0.03, 0.08)
	t.BackgroundTransparency = 1
	t.Text = kind.name
	t.TextScaled = true
	t.Font = Enum.Font.LuckiestGuy
	t.TextColor3 = Color3.new(1, 1, 1)
	SignText.mark(t, "LuckiestGuy")
	t.Parent = gui
	-- The stall's name on the board's outer face too (it looks out along a road into the square),
	-- and a striped back wall instead of bare planks.
	local outer = part(s, "StallSignBack", Vector3.new(17, 4.4, 0.4), cf * CFrame.new(0, 20.6, -2.95), Color3.fromHex("#1a2340"))
	local og = Instance.new("SurfaceGui")
	og.Face = Enum.NormalId.Back
	og.CanvasSize = Vector2.new(340, 88)
	og.LightInfluence = 0
	og.Parent = outer
	local ot = t:Clone()
	ot.Parent = og
	for i = -2, 2 do
		part(s, "StallBackStripe", Vector3.new(4, 11.4, 0.3), cf * CFrame.new(i * 4, 6.6, 6.62), if i % 2 == 0 then c else CREAM, { Material = M.WoodPlanks })
	end
	-- Wares on the counter.
	for i, w in kind.wares do
		local x = (i - 2) * 6
		drum(s, "Ware", 3, 2.4, (cf * CFrame.new(x, 6.2, -3.5)).Position, Color3.fromHex(w), { CanCollide = false })
		ball(s, "Ware", 2.4, (cf * CFrame.new(x, 9.2, -3.5)).Position, Color3.fromHex(kind.wares[(i % #kind.wares) + 1]), { CanCollide = false })
	end
	-- A bunch of balloons on strings tied to the corner post.
	if kind.balloons then
		local knot = (cf * CFrame.new(10.5, 15, -5.6)).Position
		for k = 0, 6 do
			local a = k * math.pi * 2 / 7
			local up = knot + Vector3.new(math.cos(a) * 4 + 2, 12 + rng:NextNumber(0, 5), math.sin(a) * 4)
			rod(s, "String", knot, up, 0.15, Color3.new(1, 1, 1), { CanCollide = false, CanQuery = false })
			ball(s, "Balloon", 4.4, up + Vector3.new(0, 2, 0), BULBS[k % #BULBS + 1], { Material = M.Glass, Reflectance = 0.2, CanCollide = false, CanQuery = false })
		end
	end
end

-- The show car's stage: a round two-step stage with a glowing ring, spotlights round it, and a
-- turntable on top (named ShowTable: client/HubShow stands a car on it and turns it).
-- A text label on a board's SurfaceGui (scaled text, Fredoka).
local function words(gui: Instance, name: string, text: string, y: number, h: number, color: Color3, stroke: Color3?)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Size = UDim2.fromScale(0.92, h)
	t.Position = UDim2.fromScale(0.04, y)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.LuckiestGuy
	t.TextColor3 = color
	if stroke then
		t.TextStrokeColor3 = stroke
		t.TextStrokeTransparency = 0
	end
	SignText.mark(t, "LuckiestGuy")
	t.Parent = gui
	return t
end

-- A showcase stage for one of the top cars (client/HubShow puts the car on its ShowTable and fills
-- the backdrop's Info board): a lit turntable, spotlights, the title at its foot and a tall
-- gold-framed backdrop behind it, facing the square's middle.
local function stage(m: Instance, at: Vector3, name: string, title: string, accent: Color3)
	local s = Instance.new("Model")
	s.Name = name
	s.Parent = m
	drum(s, "StageStep", 36, 1.6, at, STONE_DARK, { Material = M.Slate, CastShadow = true })
	drum(s, "StageGlow", 31.6, 0.6, at + Vector3.new(0, 1.6, 0), accent, { Material = M.Neon })
	drum(s, "Stage", 30, 2.2, at + Vector3.new(0, 1.8, 0), Color3.fromHex("#1a2340"), { Material = M.Metal, CastShadow = true })
	drum(s, "ShowTable", 24, 0.6, at + Vector3.new(0, 4, 0), Color3.fromHex("#e9edf2"), { Material = M.Metal, CanCollide = false })
	local face = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		local foot = at + Vector3.new(math.cos(a) * 22, 0, math.sin(a) * 22)
		part(s, "SpotPole", Vector3.new(1.2, 12, 1.2), CFrame.new(foot + Vector3.new(0, 6, 0)), IRON, { Material = M.Metal })
		local head = CFrame.lookAt(foot + Vector3.new(0, 12.5, 0), at + Vector3.new(0, 5, 0))
		local can = part(s, "SpotCan", Vector3.new(4, 3, 3), head * CFrame.Angles(0, math.pi / 2, 0), IRON, { Material = M.Metal })
		can.Shape = Enum.PartType.Cylinder
		local lens = part(s, "SpotLens", Vector3.new(0.4, 2.4, 2.4), head * CFrame.new(0, 0, -2.1) * CFrame.Angles(0, math.pi / 2, 0), GLOW, { Material = M.Neon })
		lens.Shape = Enum.PartType.Cylinder
	end
	-- The title at the stage's foot, its text (Back face) turned to the square's middle.
	local board = part(s, "StageSign", Vector3.new(20, 3.4, 0.6), face * CFrame.new(0, 3, -18.2) * CFrame.Angles(0, math.pi, 0), accent, { Material = M.Metal })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(400, 68)
	gui.LightInfluence = 0
	gui.Parent = board
	words(gui, "Title", title, 0.07, 0.86, Color3.fromHex("#1a2340"))
	-- The backdrop: two posts, a navy board in a thick gold frame with a crown of lights on top.
	local back = face * CFrame.new(0, 0, 21)
	for _, x in { -15.5, 15.5 } do
		part(s, "BackPost", Vector3.new(2.4, 30, 2.4), back * CFrame.new(x, 15, 0), GOLD_DARK, { Material = M.Metal, CastShadow = true })
		ball(s, "BackKnob", 3.6, (back * CFrame.new(x, 31, 0)).Position, GOLD, { Material = M.Metal })
	end
	part(s, "BackFrame", Vector3.new(30, 15, 1.2), back * CFrame.new(0, 21, 0), GOLD, { Material = M.Metal, CastShadow = true })
	part(s, "BackEdge", Vector3.new(30.8, 0.8, 1.6), back * CFrame.new(0, 13.6, 0), accent, { Material = M.Neon })
	part(s, "BackEdge", Vector3.new(30.8, 0.8, 1.6), back * CFrame.new(0, 28.4, 0), accent, { Material = M.Neon })
	local info = part(s, "Info", Vector3.new(27.4, 12.6, 0.4), back * CFrame.new(0, 21, -0.75) * CFrame.Angles(0, math.pi, 0), Color3.fromHex("#1a2340"), { Material = M.SmoothPlastic })
	local ig = Instance.new("SurfaceGui")
	ig.Face = Enum.NormalId.Back
	ig.CanvasSize = Vector2.new(548, 252)
	ig.LightInfluence = 0
	ig.Parent = info
	words(ig, "Head", title, 0.05, 0.2, GOLD)
	words(ig, "Car", "Loading...", 0.27, 0.27, Color3.new(1, 1, 1), Color3.fromHex("#0d1428"))
	words(ig, "Pi", "", 0.55, 0.2, accent, Color3.fromHex("#0d1428"))
	words(ig, "Owner", "", 0.77, 0.17, Color3.fromHex("#c9d4ff"))
	for k = -3, 3 do
		ball(s, "BackBulb", 1.4, (back * CFrame.new(k * 4, 29.6, 0)).Position, if k % 2 == 0 then GLOW else accent, { Material = M.Neon, CanCollide = false })
	end
	-- The backdrop's outer face looks down a road into the square: the stage's name there too,
	-- so it isn't a bare gold board to anyone walking or driving in.
	local out = part(s, "BackOut", Vector3.new(27.4, 12.6, 0.4), back * CFrame.new(0, 21, 0.75), Color3.fromHex("#1a2340"), { Material = M.SmoothPlastic })
	local og = Instance.new("SurfaceGui")
	og.Face = Enum.NormalId.Back
	og.CanvasSize = Vector2.new(548, 252)
	og.LightInfluence = 0
	og.Parent = out
	local first, rest = string.match(title, "^(TOP CAR) (.+)$")
	words(og, "Head", first or title, 0.1, 0.42, GOLD, Color3.fromHex("#0d1428"))
	words(og, "Sub", rest or "", 0.56, 0.3, Color3.new(1, 1, 1), Color3.fromHex("#0d1428"))
end

-- The season's centrepiece: in winter a giant decorated pine (stacked tiers, snow on each,
-- baubles, a glowing star, presents under it); otherwise a giant tree of the season's colours.
local function centrepiece(m: Instance, at: Vector3, now: string, leaves: { string }, rng: Random)
	local t = Instance.new("Model")
	t.Name = "Centrepiece"
	t.Parent = m
	-- Shake it (server/HubProps): a burst from its crown, snow in winter, leaves otherwise.
	local shake = part(t, "ShakeSpot", Vector3.new(2, 2, 2), CFrame.new(at + Vector3.new(0, 34, 0)), GOLD, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local colours = if now == "winter" then { Color3.fromHex("#ffffff"), Color3.fromHex("#ffd98a") } else { Color3.fromHex(leaves[1]), Color3.fromHex(leaves[#leaves]) }
	burst(attachment(shake, CFrame.new()), colours, 2.4, 26)
	local ring = part(t, "ShakeHere", Vector3.new(2, 2, 2), CFrame.new(at + Vector3.new(0, 3, 0)), GOLD, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	usePrompt(ring, "tree", "Shake the tree", if now == "winter" then "Holiday Tree" else "Big Tree", 24)
	if now ~= "winter" then
		drum(t, "TreeRing", 34, 1.6, at, STONE, { Material = M.Marble })
		drum(t, "TreeSoil", 30, 0.4, at + Vector3.new(0, 1.6, 0), SOIL, { Material = M.Ground })
		tree(t, at + Vector3.new(0, 1.6, 0), 64, leaves, rng, false)
		return
	end
	drum(t, "TreeRing", 40, 1.6, at, STONE, { Material = M.Marble })
	drum(t, "TreeTrunk", 8, 6, at + Vector3.new(0, 1.6, 0), TRUNK, { Material = M.Wood })
	-- Five tiers, each a ring of eight wedges sloping out from the trunk (an eight-sided cone),
	-- with baubles hung on the slopes.
	local TIERS = 5
	for i = 0, TIERS - 1 do
		local r = 25 - i * 4
		local h = 15 - i * 1.6
		local y = at.Y + 6 + i * 8.4
		local w = r * 0.9
		for k = 0, 7 do
			local a = k * math.pi / 4 + i * 0.2
			local wedge = part(t, "Tier", Vector3.new(w, h, r), CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, h / 2, -r / 2), if k % 2 == 0 then EVERGREEN else Color3.fromHex("#356243"), { Material = M.Grass, CastShadow = i < 2 })
			wedge.Shape = Enum.PartType.Wedge
			-- Snow along the slope's lower edge, and a bauble on it.
			part(t, "TierSnow", Vector3.new(w * 0.9, 0.8, 2.2), CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.4, -r + 1.3), Color3.fromHex("#f4f8fb"), { Material = M.Snow, CanCollide = false })
			local ba = a + math.pi / 8
			ball(t, "Bauble", 2.6, Vector3.new(at.X + math.sin(ba) * -r * 0.62, y + h * 0.42, at.Z + math.cos(ba) * -r * 0.62), BULBS[(k + i) % #BULBS + 1], { Material = if k % 2 == 0 then M.Neon else M.Metal, CanCollide = false })
		end
	end
	local topY = at.Y + 6 + (TIERS - 1) * 8.4 + 15 - (TIERS - 1) * 1.6 - 3
	ball(t, "Star", 6, Vector3.new(at.X, topY + 3, at.Z), GOLD, { Material = M.Neon })
	for k = 0, 4 do
		local a = k * math.pi * 2 / 5
		part(t, "StarPoint", Vector3.new(1.6, 4.4, 1.6), CFrame.new(at.X, topY + 3, at.Z) * CFrame.Angles(0, math.pi / 2, a) * CFrame.new(0, 3.4, 0), GOLD, { Material = M.Neon, CanCollide = false })
	end
	glow(part(t, "StarLight", Vector3.new(1, 1, 1), CFrame.new(at.X, topY + 3, at.Z), GOLD, { Transparency = 1, CanCollide = false, CanQuery = false }), 40)
	-- Presents round the foot.
	for k = 0, 6 do
		local a = k * math.pi * 2 / 7 + 0.3
		local size = rng:NextNumber(3.4, 5.2)
		local p = at + Vector3.new(math.cos(a) * 22, 1.6 + size / 2, math.sin(a) * 22)
		local box = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0)
		part(t, "Present", Vector3.new(size, size, size), box, BANNERS[k % #BANNERS + 1], { Material = M.SmoothPlastic })
		part(t, "Ribbon", Vector3.new(size + 0.2, size + 0.2, 0.8), box, GOLD, { Material = M.Fabric, CanCollide = false })
		part(t, "Ribbon", Vector3.new(0.8, size + 0.2, size + 0.2), box, GOLD, { Material = M.Fabric, CanCollide = false })
		ball(t, "Bow", 1.6, p + Vector3.new(0, size / 2 + 0.6, 0), GOLD, { Material = M.Fabric, CanCollide = false })
	end
end

-- Drifting in the air over the whole square: snowflakes in winter, blossom in spring, leaves in
-- autumn, motes of pollen in summer; and fireflies over the lawn. One emitter each, from an
-- invisible box (so cheap: about 300 specks in the air at once).
local DRIFT: { [string]: { colour: { Color3 }, size: number, rate: number, fall: number } } = {
	winter = { colour = { Color3.fromHex("#ffffff"), Color3.fromHex("#e6f2ff") }, size = 1.1, rate = 45, fall = 5 },
	spring = { colour = { Color3.fromHex("#ffb3d1"), Color3.fromHex("#ffffff") }, size = 0.9, rate = 22, fall = 3 },
	fall = { colour = { Color3.fromHex("#ff8a3d"), Color3.fromHex("#e8452c") }, size = 1.2, rate = 18, fall = 4 },
	summer = { colour = { Color3.fromHex("#fff6b0"), Color3.fromHex("#ffffff") }, size = 0.6, rate = 16, fall = 1 },
}
local function air(m: Instance, top: number, now: string)
	local d = DRIFT[now] or DRIFT.summer
	local sky = part(m, "Drift", Vector3.new(300, 2, 300), CFrame.new(0, top + 80, 0), Color3.new(1, 1, 1), { Transparency = 1, CanCollide = false, CanQuery = false })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Drift"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(d.colour[1], d.colour[2])
	e.Size = NumberSequence.new(d.size)
	e.Rate = d.rate
	e.Lifetime = NumberRange.new(14, 18)
	e.Speed = NumberRange.new(d.fall, d.fall * 1.4)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Acceleration = Vector3.new(1.2, 0, 0.6)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = sky
	local lawn = part(m, "Fireflies", Vector3.new(250, 14, 250), CFrame.new(0, top + 10, 0), GLOW, { Transparency = 1, CanCollide = false, CanQuery = false })
	local f = Instance.new("ParticleEmitter")
	f.Name = "Fireflies"
	f.Shape = Enum.ParticleEmitterShape.Box
	f.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	f.Color = ColorSequence.new(Color3.fromHex("#fff2a8"))
	f.LightEmission = 1
	f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 0.2) })
	f.Rate = 10
	f.Lifetime = NumberRange.new(4, 6)
	f.Speed = NumberRange.new(0.5, 1.6)
	f.SpreadAngle = Vector2.new(180, 180)
	f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 1) })
	f.Parent = lawn
end

-- Dresses the hub's square, whose paving's top is at `top`. skip: the corner (x, z signs) the Hall
-- of Fame stands in (client/HallOfFame), kept clear of trees and poles.
function HubPlaza.build(hub: Instance, top: number, season: string?, skip: Vector3?): Model
	local m = Instance.new("Model")
	m.Name = "Plaza"
	m.Parent = hub
	local rng = Random.new(11)
	local now = if season and LEAVES[season] then season else "summer"
	local leaves = LEAVES[now]
	local hedge = HEDGES[now] or { HEDGE, HEDGE_LIGHT }
	local leafy = if now == "winter" then M.Snow else M.Grass
	fountain(m, top)
	shrink(m:FindFirstChild("Fountain") :: Instance, Vector3.new(0, top, 0), FOUNTAIN)
	-- An arch over each road into the square, facing out along it.
	local pillars: { Vector3 } = {}
	for n, d in { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		local at = d * ENTRY + Vector3.new(0, top, 0)
		for _, p in arch(m, CFrame.lookAt(at, at + d), n) do
			table.insert(pillars, p)
		end
	end
	-- Round the lawn's path: lamps on the diagonals and either side of each path, string lights
	-- from lamp to lamp, benches either side of each lamp and a bin by it.
	local tops: { Vector3 } = {}
	for k = 0, 7 do
		local a = k * math.pi / 4 + math.pi / 8
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = dir * LAMP_R + Vector3.new(0, top, 0)
		scaled(m, "Lamp", at, LAMP, function(p)
			lamp(p, at, Vector3.new(-dir.Z, 0, dir.X))
		end)
		tops[k + 1] = at + Vector3.new(0, (LAMP_TOP + 1.6) * LAMP, 0)
		for _, off in { -1, 1 } do
			local b = a + off * math.rad(11)
			local spot = Vector3.new(math.cos(b), 0, math.sin(b)) * (LAMP_R + 2) + Vector3.new(0, top, 0)
			-- Facing the fountain (lookAt's front), its back (+Z) away from it.
			scaled(m, "Bench", spot, BENCH, function(p)
				bench(p, CFrame.lookAt(spot, Vector3.new(0, top, 0)))
			end)
		end
		local c = a + math.rad(4.5)
		local binAt = Vector3.new(math.cos(c), 0, math.sin(c)) * (LAMP_R + 3) + Vector3.new(0, top, 0)
		scaled(m, "Bin", binAt, BIN, function(p)
			bin(p, binAt)
		end)
	end
	for k = 1, 8 do
		lights(m, tops[k], tops[k % 8 + 1], 9 * LAMP, 7, k)
	end
	-- Flower beds on the lawn between the paths, round hedges along the lawn's edge.
	local lawnTop = top + 0.8
	for _, q in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		local at = q.Unit * 60 + Vector3.new(0, lawnTop, 0)
		local bed = Instance.new("Model")
		bed.Name = "Planter"
		bed.Parent = m
		planter(bed, at, rng, FLOWERS[now], hedge[2], leafy)
		shrink(bed, at, PLANTER)
	end
	for k = 0, 3 do
		for _, off in { 18, 30, 60, 72 } do
			local a = k * math.pi / 2 + math.rad(off)
			local r = LAWN_R - 8
			local d = rng:NextNumber(10, 13) * HEDGE_K
			local at = Vector3.new(math.cos(a) * r, lawnTop + d * 0.35, math.sin(a) * r)
			ball(m, "Hedge", d, at, hedge[1], { CanCollide = false, Material = M.Grass })
			ball(m, "Hedge", d * 0.6, at + Vector3.new(0, d * 0.32, 0), hedge[2], { CanCollide = false, Material = leafy })
		end
	end
	-- Banner poles along the square's edge, either side of each arch, facing in.
	local n = 0
	for _, d in { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		local side = Vector3.new(-d.Z, 0, d.X)
		for _, s in { -1, 1 } do
			local at = d * 136 + side * s * 84 + Vector3.new(0, top, 0)
			if not (skip and math.sign(at.X) == skip.X and math.sign(at.Z) == skip.Z and math.min(math.abs(at.X), math.abs(at.Z)) > 60) then
				n += 1
				scaled(m, "Pole", at, POLE, function(p)
					pole(p, at, CFrame.lookAt(at, at - d), BANNERS[n % #BANNERS + 1])
				end)
				-- Bunting from the pole's top to the nearest arch pillar.
				local near, best = nil, math.huge
				for _, p in pillars do
					local dist = (Vector3.new(p.X, 0, p.Z) - Vector3.new(at.X, 0, at.Z)).Magnitude
					if dist < best then
						near, best = p, dist
					end
				end
				if near and best < 100 then
					bunting(m, at + Vector3.new(0, 41 * POLE, 0), near, n)
				end
			end
		end
	end
	-- Market stalls, the show car's stage and the season's centrepiece on the open paving
	-- between the lamps and the square's edge, either side of each road in.
	local function spot(d: Vector3, side: number): Vector3
		return d * SPOT_OUT + Vector3.new(-d.Z, 0, d.X) * side * SPOT_SIDE + Vector3.new(0, top, 0)
	end
	local stalls = {
		{ Vector3.new(1, 0, 0), -1 },
		{ Vector3.new(1, 0, 0), 1 },
		-- (spot((-1, 0, 0), -1), the Snack Shack's until 2026-12-10, is the Crate Carousel's:
		-- shared/TownSquare.hubCrates, drawn by client/TownSquare.)
		-- (spot((-1, 0, 0), 1) is the Trading Post's, shared/TradingPost.)
		-- (spot((0, 0, 1), 1) is the Lucky Roll machine's, shared/RollMachine.)
	}
	for i, st in stalls do
		local at = spot(st[1], st[2])
		scaled(m, "StallScaled", at, STALL, function(p)
			stall(p, CFrame.lookAt(at, Vector3.new(0, top, 0)), STALLS[i], rng)
		end)
	end
	stage(m, spot(Vector3.new(0, 0, 1), -1), "ShowStage", "TOP CAR IN CARTOPIA", GOLD)
	stage(m, spot(Vector3.new(0, 0, -1), -1), "ServerStage", "TOP CAR IN THIS SERVER", Color3.fromHex("#2fd4ff"))
	local treeAt = spot(Vector3.new(0, 0, -1), 1)
	centrepiece(m, treeAt, now, leaves, rng)
	shrink(m:FindFirstChild("Centrepiece") :: Instance, treeAt, CENTREPIECE)
	air(m, top, now)
	-- Trees in the square's corners, outside the round path (but the Hall of Fame's).
	for _, q in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		if not (skip and q.X == skip.X and q.Z == skip.Z) then
			for i, spot in { { 136, 136 }, { 124, 104 }, { 104, 124 } } do
				local at = Vector3.new(q.X * (spot[1] + rng:NextNumber(-3, 3)), top, q.Z * (spot[2] + rng:NextNumber(-3, 3)))
				-- (Two pines and an oak to a corner.)
				cornerTree(m, at, rng:NextNumber(30, 40), leaves, rng, now == "winter", if i == 2 then "oak" else "pine")
			end
		end
	end
	return m
end

return HubPlaza
