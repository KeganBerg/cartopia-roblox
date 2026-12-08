--!strict
-- The hub plaza's dressing (server/World builds the square, lawn and paths, then calls this): a
-- tall three-tier fountain with water jets, a CARTOPIA arch over each road into the square,
-- chunky lamp posts that glow, benches, raised flower beds, round hedges and fat layered trees.
--
-- Built from plain parts in the style of popular Roblox games (big readable shapes, thick trims,
-- saturated colours, glowing accents), so it needs no uploaded meshes, looks the same on every
-- device, and stays cheap: about 330 parts, shadows only on the big pieces, no lights.
-- Preview: tools/emulate/hub.luau.

local HubPlaza = {}

local CREAM = Color3.fromHex("#f6ecd6")
local STONE = Color3.fromHex("#cbbda3")
local STONE_DARK = Color3.fromHex("#9c8f7a")
local WATER = Color3.fromHex("#3cc3f5")
local WATER_FALL = Color3.fromHex("#a8e6ff")
local GOLD = Color3.fromHex("#ffc531")
local GOLD_DARK = Color3.fromHex("#d8901c")
local BLUE = Color3.fromHex("#2f6fe4")
local BLUE_DARK = Color3.fromHex("#1c3f94")
local TEAL = Color3.fromHex("#16807f")
local TEAL_DARK = Color3.fromHex("#0d4f55")
local GLOW = Color3.fromHex("#ffd98a")
local WOOD = Color3.fromHex("#c7773b")
local WOOD_DARK = Color3.fromHex("#8a4a22")
local TERRACOTTA = Color3.fromHex("#e0673a")
local SOIL = Color3.fromHex("#5a3a28")
local HEDGE = Color3.fromHex("#4f9a3a")
local HEDGE_LIGHT = Color3.fromHex("#6fbb45")
local TRUNK = Color3.fromHex("#7a4b2c")
local TILE_A = Color3.fromHex("#f0a35e")
local TILE_B = Color3.fromHex("#fbd36b")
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

local LAWN_R = 135 -- the lawn's radius (server/World)
local LAMP_R = 158 -- the round path's outer edge, where lamps and benches stand
local ENTRY = 252 -- the arches, in from the square's edge (half the square, 260, less its border)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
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

-- The fountain: a wide pool with a chunky segmented rim and a ring of bright tiles round it, a
-- pedestal carrying two bowls that spill water sheets into the tier below, a golden crown on top
-- shooting a jet up, and eight jets arcing in from the rim.
local function fountain(m: Instance, top: number)
	local f = Instance.new("Model")
	f.Name = "Fountain"
	f.Parent = m
	local y = top
	-- A round paved apron under it all, and a ring of tiles in two warm colours.
	drum(f, "Apron", 176, 0.6, Vector3.new(0, y + 1.0, 0), CREAM)
	for k = 0, 23 do
		local a = (k + 0.5) * math.pi / 12
		local at = Vector3.new(math.cos(a) * 74, y + 1.6 + 0.15, math.sin(a) * 74)
		part(f, "Tile", Vector3.new(12, 0.3, 17), CFrame.lookAt(at, Vector3.new(0, at.Y, 0)), if k % 2 == 0 then TILE_A else TILE_B)
	end
	-- The pool: its floor, the water, and a rim of 24 chunky blocks with a lighter cap.
	local base = y + 1.6
	drum(f, "PoolFloor", 124, 1.4, Vector3.new(0, base, 0), STONE_DARK)
	local water = drum(f, "Water", 116, 2.2, Vector3.new(0, base + 1.4, 0), WATER, { Transparency = 0.12, Reflectance = 0.15, CanCollide = false })
	water.Material = Enum.Material.Glass
	for k = 0, 23 do
		local a = k * math.pi / 12
		local at = Vector3.new(math.cos(a) * 61, base + 2.6, math.sin(a) * 61)
		local face = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
		part(f, "Rim", Vector3.new(16.6, 5.2, 7), face, STONE, { CastShadow = true })
		part(f, "RimCap", Vector3.new(17.2, 1.2, 8.4), face * CFrame.new(0, 3.2, 0), CREAM)
	end
	-- Jets from the rim, arcing in towards the pedestal.
	for k = 0, 7 do
		local a = (k + 0.5) * math.pi / 4
		local at = Vector3.new(math.cos(a) * 54, base + 4.2, math.sin(a) * 54)
		local nozzle = ball(f, "Nozzle", 3.2, at, GOLD)
		-- Pointing up and in: Top is the attachment's +Y.
		local inward = Vector3.new(-math.cos(a), 0, -math.sin(a))
		local dir = (Vector3.new(0, 1, 0) + inward * 0.75).Unit
		local right = Vector3.new(-inward.Z, 0, inward.X)
		local att = attachment(nozzle, CFrame.fromMatrix(Vector3.zero, right, dir))
		spray(att, { Rate = 22, Speed = NumberRange.new(34, 38), Lifetime = NumberRange.new(1.1, 1.3), SpreadAngle = Vector2.new(3, 3) })
	end
	-- The pedestal and its two bowls, each with a falling sheet of water round it.
	local w = base + 3.6
	drum(f, "Plinth", 26, 4, Vector3.new(0, w - 1, 0), STONE, { CastShadow = true })
	drum(f, "Column", 13, 20, Vector3.new(0, w + 3, 0), CREAM, { CastShadow = true })
	local b1 = w + 22
	drum(f, "BowlFoot", 22, 3, Vector3.new(0, b1 - 3, 0), STONE)
	drum(f, "Bowl", 54, 4.5, Vector3.new(0, b1, 0), CREAM, { CastShadow = true })
	drum(f, "BowlLip", 58, 1.4, Vector3.new(0, b1 + 3.6, 0), GOLD)
	drum(f, "BowlWater", 50, 0.8, Vector3.new(0, b1 + 4.6, 0), WATER, { Material = Enum.Material.Glass, Transparency = 0.1, CanCollide = false })
	drum(f, "Sheet", 55, b1 - w + 0.5, Vector3.new(0, w, 0), WATER_FALL, { Transparency = 0.62, CanCollide = false, CanQuery = false })
	drum(f, "Column", 9, 14, Vector3.new(0, b1 + 5, 0), CREAM, { CastShadow = true })
	local b2 = b1 + 19
	drum(f, "BowlFoot", 14, 2, Vector3.new(0, b2 - 2, 0), STONE)
	drum(f, "Bowl", 28, 3.5, Vector3.new(0, b2, 0), CREAM, { CastShadow = true })
	drum(f, "BowlLip", 31, 1.2, Vector3.new(0, b2 + 2.8, 0), GOLD)
	drum(f, "BowlWater", 25, 0.6, Vector3.new(0, b2 + 3.6, 0), WATER, { Material = Enum.Material.Glass, Transparency = 0.1, CanCollide = false })
	drum(f, "Sheet", 29, b2 - b1 - 4.5, Vector3.new(0, b1 + 4.6, 0), WATER_FALL, { Transparency = 0.62, CanCollide = false, CanQuery = false })
	-- The golden crown: a stem, a ring of balls and a big orb, shooting a jet up.
	drum(f, "Stem", 4, 7, Vector3.new(0, b2 + 4, 0), GOLD_DARK)
	for k = 0, 5 do
		local a = k * math.pi / 3
		ball(f, "Crown", 3.4, Vector3.new(math.cos(a) * 5, b2 + 9, math.sin(a) * 5), GOLD)
	end
	local orb = ball(f, "Orb", 8, Vector3.new(0, b2 + 13, 0), GOLD, { Reflectance = 0.2, CastShadow = true })
	local att = attachment(orb, CFrame.new(0, 3.5, 0))
	spray(att, { Rate = 40, Speed = NumberRange.new(30, 36), Lifetime = NumberRange.new(1.3, 1.6), SpreadAngle = Vector2.new(9, 9) })
	-- Splashes where the sheets land.
	local splash = attachment(water, CFrame.new(1.2, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2))
	spray(splash, { Rate = 18, Speed = NumberRange.new(8, 12), Lifetime = NumberRange.new(0.6, 0.8), SpreadAngle = Vector2.new(70, 70), Size = NumberSequence.new(2.4, 3.4) })
end

-- A CARTOPIA arch over the road into the square at `cf` (its middle on the ground, facing out).
local function arch(m: Instance, cf: CFrame)
	local a = Instance.new("Model")
	a.Name = "Arch"
	a.Parent = m
	local SPAN, H = 72, 46
	for _, s in { -1, 1 } do
		local x = s * SPAN / 2
		part(a, "PillarBase", Vector3.new(16, 7, 16), cf * CFrame.new(x, 3.5, 0), BLUE_DARK, { CastShadow = true })
		part(a, "Pillar", Vector3.new(11, H - 7, 11), cf * CFrame.new(x, 7 + (H - 7) / 2, 0), BLUE, { CastShadow = true })
		part(a, "Band", Vector3.new(12.4, 2.4, 12.4), cf * CFrame.new(x, 20, 0), GOLD)
		part(a, "Band", Vector3.new(12.4, 2.4, 12.4), cf * CFrame.new(x, 32, 0), GOLD)
		part(a, "PillarCap", Vector3.new(15, 4, 15), cf * CFrame.new(x, H + 2, 0), GOLD)
		ball(a, "Finial", 8, (cf * CFrame.new(x, H + 8, 0)).Position, GOLD, { Reflectance = 0.15 })
	end
	-- The beam, with a gold trim along its top and bottom and the name on both faces.
	part(a, "Beam", Vector3.new(SPAN + 8, 15, 8), cf * CFrame.new(0, H - 9.5, 0), BLUE, { CastShadow = true })
	part(a, "Trim", Vector3.new(SPAN + 12, 2.2, 9.4), cf * CFrame.new(0, H - 1, 0), GOLD)
	part(a, "Trim", Vector3.new(SPAN + 4, 1.8, 9.4), cf * CFrame.new(0, H - 17.6, 0), GOLD)
	-- A raised name panel on each face of the beam: a gold frame round a dark blue board.
	for _, side in { -1, 1 } do
		-- (Its Back face, +Z, looks out from the beam.)
		local at = cf * CFrame.new(0, H - 9.5, side * 4.4) * (if side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
		part(a, "SignFrame", Vector3.new(62, 12.4, 0.8), at, GOLD)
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
		text.Font = Enum.Font.FredokaOne
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeColor3 = Color3.fromHex("#0b1f4d")
		text.TextStrokeTransparency = 0
		text.Parent = gui
	end
	-- Glowing bulbs along the underside.
	for k = -4, 4 do
		ball(a, "Bulb", 2.6, (cf * CFrame.new(k * 7.6, H - 19.6, 0)).Position, GLOW, { Material = Enum.Material.Neon, CanCollide = false })
	end
	-- A golden wheel badge on top, the game's car in a word.
	local badge = part(a, "Badge", Vector3.new(3, 20, 20), cf * CFrame.new(0, H + 8, 0) * CFrame.Angles(0, math.pi / 2, 0), GOLD, { CastShadow = true })
	badge.Shape = Enum.PartType.Cylinder
	local hub = part(a, "BadgeHub", Vector3.new(3.6, 10, 10), cf * CFrame.new(0, H + 8, 0) * CFrame.Angles(0, math.pi / 2, 0), BLUE_DARK)
	hub.Shape = Enum.PartType.Cylinder
	local glow = part(a, "BadgeGlow", Vector3.new(4.2, 5, 5), cf * CFrame.new(0, H + 8, 0) * CFrame.Angles(0, math.pi / 2, 0), GLOW, { Material = Enum.Material.Neon })
	glow.Shape = Enum.PartType.Cylinder
end

-- A lamp post: a dark base, a teal post with gold bands, a glowing lantern under a cap.
local function lamp(m: Instance, at: Vector3)
	part(m, "LampBase", Vector3.new(6, 3, 6), CFrame.new(at + Vector3.new(0, 1.5, 0)), TEAL_DARK)
	local post = part(m, "LampPost", Vector3.new(24, 2.6, 2.6), CFrame.new(at + Vector3.new(0, 15, 0)) * UP, TEAL)
	post.Shape = Enum.PartType.Cylinder
	part(m, "LampBand", Vector3.new(3.8, 1.2, 3.8), CFrame.new(at + Vector3.new(0, 8, 0)), GOLD)
	part(m, "LampBand", Vector3.new(4.4, 1.4, 4.4), CFrame.new(at + Vector3.new(0, 27, 0)), GOLD)
	part(m, "Lantern", Vector3.new(5, 6, 5), CFrame.new(at + Vector3.new(0, 30.7, 0)), GLOW, { Material = Enum.Material.Neon, CanCollide = false })
	part(m, "LampCap", Vector3.new(7.4, 1.8, 7.4), CFrame.new(at + Vector3.new(0, 34.6, 0)), TEAL_DARK)
	ball(m, "LampTop", 2.6, at + Vector3.new(0, 36.2, 0), GOLD)
end

-- A bench facing `face`'s front: stone feet, a chunky wooden seat and back, armrests.
local function bench(m: Instance, face: CFrame)
	for _, s in { -1, 1 } do
		part(m, "BenchFoot", Vector3.new(2.4, 3, 5.4), face * CFrame.new(s * 6.5, 1.5, 0), STONE_DARK)
		part(m, "BenchArm", Vector3.new(1.6, 1.2, 5.4), face * CFrame.new(s * 7.6, 5.2, 0), WOOD_DARK)
	end
	part(m, "BenchSeat", Vector3.new(16, 1.6, 5.6), face * CFrame.new(0, 3.8, 0), WOOD)
	part(m, "BenchBack", Vector3.new(16, 4.4, 1.2), face * CFrame.new(0, 7, 2.6) * CFrame.Angles(math.rad(-12), 0, 0), WOOD)
end

-- A raised round flower bed: a terracotta drum with a cream rim, soil, a round bush in the middle
-- and blooms round it.
local function planter(m: Instance, at: Vector3, rng: Random, flowers: { string }, bush: Color3)
	drum(m, "Planter", 34, 4.5, at, TERRACOTTA, { CastShadow = true })
	drum(m, "PlanterRim", 36, 1, at + Vector3.new(0, 4.5, 0), CREAM)
	drum(m, "Soil", 31, 0.6, at + Vector3.new(0, 5.3, 0), SOIL, { CanCollide = false })
	ball(m, "Bush", 14, at + Vector3.new(0, 10, 0), bush, { CanCollide = false, CastShadow = true })
	for k = 0, 6 do
		local a = k * math.pi * 2 / 7 + rng:NextNumber(-0.2, 0.2)
		local r = rng:NextNumber(10, 12)
		local c = Color3.fromHex(flowers[(k % #flowers) + 1])
		ball(m, "Bloom", rng:NextNumber(4.4, 5.6), at + Vector3.new(math.cos(a) * r, 7.2, math.sin(a) * r), c, { CanCollide = false })
	end
end

-- A fat round tree: a thick trunk and a crown of three overlapping balls in the season's colours.
local function tree(m: Instance, at: Vector3, size: number, leaves: { string }, rng: Random, winter: boolean)
	local trunk = part(m, "Trunk", Vector3.new(size * 0.55, size * 0.2, size * 0.2), CFrame.new(at + Vector3.new(0, size * 0.27, 0)) * UP, TRUNK)
	trunk.Shape = Enum.PartType.Cylinder
	local c = Color3.fromHex(leaves[rng:NextInteger(1, #leaves)])
	local h, s, v = c:ToHSV()
	-- (In winter the lower ball is the evergreen under the snow.)
	local dark = if winter then Color3.fromHex("#3f6f4a") else Color3.fromHSV(h, s, v * 0.82)
	ball(m, "Crown", size * 0.78, at + Vector3.new(0, size * 0.8, 0), c, { CanCollide = false, CastShadow = true })
	local a = rng:NextNumber(0, math.pi * 2)
	ball(m, "Crown", size * 0.55, at + Vector3.new(math.cos(a) * size * 0.3, size * 0.62, math.sin(a) * size * 0.3), dark, { CanCollide = false })
	ball(m, "Crown", size * 0.5, at + Vector3.new(-math.cos(a) * size * 0.26, size * 1.08, -math.sin(a) * size * 0.26), c, { CanCollide = false })
end

-- Dresses the hub's square, whose paving's top is at `top`. skip: the corner (x, z signs) the Hall
-- of Fame stands in (client/HallOfFame), kept clear of trees.
function HubPlaza.build(hub: Instance, top: number, season: string?, skip: Vector3?): Model
	local m = Instance.new("Model")
	m.Name = "Plaza"
	m.Parent = hub
	local rng = Random.new(11)
	local now = if season and LEAVES[season] then season else "summer"
	local leaves = LEAVES[now]
	local hedge = HEDGES[now] or { HEDGE, HEDGE_LIGHT }
	fountain(m, top)
	-- An arch over each road into the square, facing out along it.
	for _, d in { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		local at = d * ENTRY + Vector3.new(0, top, 0)
		arch(m, CFrame.lookAt(at, at + d))
	end
	-- Round the lawn's path: lamps on the diagonals and either side of each path, benches between.
	for k = 0, 7 do
		local a = k * math.pi / 4 + math.pi / 8
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		lamp(m, dir * LAMP_R + Vector3.new(0, top, 0))
		for _, off in { -1, 1 } do
			local b = a + off * math.rad(11)
			local at = Vector3.new(math.cos(b), 0, math.sin(b)) * (LAMP_R + 2) + Vector3.new(0, top, 0)
			-- Facing the fountain (lookAt's front), its back (+Z) away from it.
			bench(m, CFrame.lookAt(at, Vector3.new(0, top, 0)))
		end
	end
	-- Flower beds on the lawn between the paths, round hedges along the lawn's edge.
	local lawnTop = top + 0.8
	for _, q in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		planter(m, q.Unit * 104 + Vector3.new(0, lawnTop, 0), rng, FLOWERS[now], hedge[2])
	end
	for k = 0, 3 do
		for _, off in { 18, 30, 60, 72 } do
			local a = k * math.pi / 2 + math.rad(off)
			local r = LAWN_R - 8
			local d = rng:NextNumber(10, 13)
			ball(m, "Hedge", d, Vector3.new(math.cos(a) * r, lawnTop + d * 0.35, math.sin(a) * r), if off % 20 == 0 then hedge[2] else hedge[1], { CanCollide = false })
		end
	end
	-- Trees in the square's corners, outside the round path (but the Hall of Fame's).
	for _, q in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		if not (skip and q.X == skip.X and q.Z == skip.Z) then
			for _, spot in { { 212, 212 }, { 232, 170 }, { 170, 232 }, { 196, 150 }, { 150, 196 } } do
				local at = Vector3.new(q.X * (spot[1] + rng:NextNumber(-6, 6)), top, q.Z * (spot[2] + rng:NextNumber(-6, 6)))
				tree(m, at, rng:NextNumber(30, 40), leaves, rng, now == "winter")
			end
		end
	end
	return m
end

return HubPlaza
