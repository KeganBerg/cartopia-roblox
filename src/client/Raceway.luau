--!strict
-- Draws the Cartopia Raceway (shared/Raceway) in its arena downtown in Meridian City, by distance.
-- Everything is laid out in the raceway's own flat frame (track space) and put into the city by
-- shared/Raceway.PLACE as each piece is built.
--
--   floor (kept for good, like the city's ground, client/Metro): the arena's mown lawn, which is
--        what cars drive on inside the wall.
--   far  (within FAR): the stadium's bulk from across the city: its wall, the grandstand's roof,
--        the control tower, the corner masts.
--   base (within BASE): the track itself (asphalt, edge lines, kerbs, gravel traps, the start
--        line's chequers), the pit lane and its wall, the pit building and control tower, the
--        main grandstand's shell, the footbridge, the stadium wall, its sidewalk and gate.
--   mid  (within MID): the smaller stands, floodlight towers, trees, the team transporters, the
--        podium.
--   near (within NEAR): barriers and tyre walls, catch fences, sponsor and braking boards,
--        marshal posts, the grid's slots, the crowd, the garages' insides (race cars, tools),
--        pit crews, the transporters' details and the paddock's things.
--   fine (within FINE): the small things up close: the crowd's arms and hair, the crews' hands,
--        lug nuts, handles, mirrors, cables.
--
-- The painted pieces (asphalt, lines, kerbs, gravel, paving) lie 0.2 over the lawn, side by side,
-- never stacked (no z-fighting). The start lights, the Best Lap board and the podium's names are
-- the server's (server/Raceway): it lights them and writes them.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local R = require(Shared:WaitForChild("Raceway")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Paint = require(Shared:WaitForChild("Models"):WaitForChild("Paint")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local TrialScenery = require(script.Parent:WaitForChild("TrialScenery")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))

local Raceway = {}

local CELL = 200
local FAR, BASE, MID, NEAR, FINE = 6000, 1500, 950, 560, 180
local KEEP = 1.15 -- built cells are cleared past this times their reach
local TOP_Y = 500 -- above this (the town or claim view), none is drawn
local PER_STEP = 3 -- cells built a step at most (no hitch when arriving)
local CAR_SCALE = 0.8 -- the size cars are driven at (server/Drive.SCALE)

local TOP = R.TOP :: number
local GROUND = R.GROUND :: number
local THICK = 1 -- painted surface parts reach this far down (into the lawn)
local WINTER = Catalog.SEASON == "winter"

-- Track space into the city.
local PLACE = (function(): CFrame
	local P = R.PLACE
	return CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0)
end)()

local ASPHALT = Color3.fromHex("#474c54")
local PIT_ASPHALT = Color3.fromHex("#555b63")
local WHITE = Color3.fromHex("#f5f5f0")
local RED = Color3.fromHex("#e0262f")
local BLACK = Color3.fromHex("#16181c")
local CONCRETE = Color3.fromHex("#d9d5cc")
local CONCRETE_DARK = Color3.fromHex("#a9a49a")
local STEEL = Color3.fromHex("#8e98a3")
local STEEL_DARK = Color3.fromHex("#4b555f")
local CHROME = Color3.fromHex("#dfe6ec")
local GLASS = Color3.fromHex("#9fd3ff")
local NAVY = Color3.fromHex("#14213d")
local ORANGE = Color3.fromHex("#ff8a00")
local SEAT = Color3.fromHex("#1e63c6")
local TYRE = Color3.fromHex("#1c1c1c")
local RUBBER = Color3.fromHex("#2a2a2a")
local LAWN = if WINTER then Color3.fromHex("#e4ebef") else Color3.fromHex("#5f9a3c")
local LAWN2 = if WINTER then Color3.fromHex("#d9e2e7") else Color3.fromHex("#6aa845")
local GRAVEL = if WINTER then Color3.fromHex("#d8d2c4") else Color3.fromHex("#d8c48e")
local PAVING = if WINTER then Color3.fromHex("#b7bbbe") else Color3.fromHex("#c6c1b8")
local FANS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#ffffff", "#00acc1", "#f06292", "#212121" }
local SKIN = { "#f1c27d", "#e0ac69", "#c68642", "#8d5524", "#ffdbac" }
local HAIR = { "#2b1d14", "#4a3020", "#7a4a26", "#d9b26a", "#1a1a1a", "#a0522d" }
local PANTS = { "#2c3e5c", "#37474f", "#1a237e", "#3e2723", "#212121" }

-- The ten teams (invented), one a garage: name, colour, second colour, the car they race.
local TEAMS = {
	{ "BOLT RACING", "#ffd400", "#14213d", "monoposto" },
	{ "REDLINE ROCKETS", "#e53935", "#ffffff", "lemans" },
	{ "COMET MOTORSPORT", "#1e88e5", "#ffffff", "monoposto" },
	{ "PISTON PIZZA GP", "#43a047", "#ff5252", "gtr" },
	{ "APEX FOXES", "#ff6d00", "#14213d", "monoposto" },
	{ "SKIDDY SODA SPEED", "#3949ab", "#ffeb3b", "raiden" },
	{ "NITRO NOODLES", "#fdd835", "#c62828", "monoposto" },
	{ "BLUE FLAME", "#00acc1", "#ffffff", "ringmeister" },
	{ "GEARHEAD GP", "#8e24aa", "#b2ff59", "monoposto" },
	{ "VOLT RACING", "#212121", "#00e676", "cottonmouth" },
}

local function family(name: string, weight: Enum.FontWeight?): Font
	return Font.new(`rbxasset://fonts/families/{name}.json`, weight or Enum.FontWeight.Regular)
end

-- ---------------------------------------------------------------------------------------------
-- Pieces

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- A wheel or anything round on its side: a cylinder `d` across and `w` thick, its axis along cf's X.
local function disc(parent: Instance, d: number, w: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return part(parent, Vector3.new(w, d, d), cf, color, material, false, Enum.PartType.Cylinder)
end

-- A post or pipe standing up: a cylinder `d` across and `h` tall.
local function post(parent: Instance, d: number, h: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return part(parent, Vector3.new(h, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, false, Enum.PartType.Cylinder)
end

-- A heading (dx, dz) as a turn about Y: a part's +Z then points that way.
local function yaw(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

-- A flat painted piece: its middle (x, z), the way it runs (dx, dz), its length along that and
-- width across, top at `top` (TOP).
local function slab(parent: Instance, x: number, z: number, dx: number, dz: number, len: number, wid: number, color: Color3, top: number?, material: Enum.Material?): Part
	local t = top or TOP
	return part(parent, Vector3.new(wid, THICK, len), CFrame.new(x, t - THICK / 2, z) * CFrame.Angles(0, yaw(dx, dz), 0), color, material)
end

-- A flat right-angled triangle (one WedgePart on its side): the right angle at (px, pz), one leg
-- l1 long along (ux, uz), the other l2 long along (vx, vz).
local function corner(parent: Instance, px: number, pz: number, ux: number, uz: number, l1: number, vx: number, vz: number, l2: number, color: Color3, material: Enum.Material?)
	if l1 < 0.05 or l2 < 0.05 then
		return
	end
	local u = Vector3.new(ux, 0, uz)
	local v = Vector3.new(vx, 0, vz)
	local xAxis = u:Cross(v).Unit
	-- WedgePart: right angle at local (y = -h/2, z = +l/2); legs along local -Z and +Y.
	local centre = Vector3.new(px, TOP - THICK / 2, pz) + v * (l2 / 2) + u * (l1 / 2)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Material = material or Enum.Material.SmoothPlastic
	w.Color = color
	w.Size = Vector3.new(THICK, l2, l1)
	w.CFrame = CFrame.fromMatrix(centre, xAxis, v, -u)
	w.Parent = parent
end

-- A ring's piece between angles a and b round (cx, cz), from radius r0 out to r1, as a
-- trapezoid: a block between the two chords, and a triangle at each end (`full`), or the block
-- alone (thin strips, where the ends' slivers don't show).
local function band(parent: Instance, cx: number, cz: number, a: number, b: number, r0: number, r1: number, color: Color3, full: boolean, material: Enum.Material?)
	local h = math.abs(b - a) / 2
	local m = (a + b) / 2
	local mx, mz = math.cos(m), math.sin(m)
	-- Along the chord, from a's end to b's.
	local sgn = if b >= a then 1 else -1
	local tx, tz = -mz * sgn, mx * sgn
	local cosH, sinH = math.cos(h), math.sin(h)
	local d0, d1 = r0 * cosH, r1 * cosH
	local inner = 2 * r0 * sinH
	local mid = (d0 + d1) / 2
	slab(parent, cx + mx * mid, cz + mz * mid, tx, tz, inner, d1 - d0, color, nil, material)
	if full then
		local wide = (r1 - r0) * sinH
		for _, e in { -1, 1 } do
			-- The end's right angle: on the outer chord's line, at the block's end.
			local px, pz = cx + mx * d1 + tx * e * r0 * sinH, cz + mz * d1 + tz * e * r0 * sinH
			corner(parent, px, pz, tx * e, tz * e, wide, -mx, -mz, d1 - d0, color, material)
		end
	end
end

-- Words on a part's face (a SurfaceGui with a label filling it).
local function words(p: BasePart, text: string, color: Color3, face: Enum.NormalId?, stroke: Color3?, font: Font?, ppu: number?, maxDistance: number?)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu or 20
	g.LightInfluence = 0
	g.MaxDistance = maxDistance or 900
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.FontFace = font or family("LuckiestGuy")
	if stroke then
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = stroke
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = l
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.06, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.02, 0), UDim.new(0.02, 0)
	pad.Parent = l
	l.Parent = g
	g.Parent = p
end

-- A sponsor's logo board face (TrialScenery's sponsors), on a part's face.
local function logo(p: BasePart, k: number, face: Enum.NormalId?, maxDistance: number?)
	local s = TrialScenery.SPONSORS[(k - 1) % #TrialScenery.SPONSORS + 1]
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(960, 280)
	g.LightInfluence = 0
	g.MaxDistance = maxDistance or 500
	TrialScenery.logo(g, s)
	g.Parent = p
end

local lamps: { BasePart } = {}
-- A lamp that glows at night (client: Neon from dusk to dawn).
local function lamp(p: BasePart): BasePart
	p:SetAttribute("Lamp", true)
	table.insert(lamps, p)
	return p
end

-- ---------------------------------------------------------------------------------------------
-- What goes where: each piece is a builder in a cell, in a tier. `needs`: the game's models it
-- uses (built only once their meshes are in, never as stand-in boxes).

type Cell = { key: string, x: number, z: number, tiers: { [string]: { (Instance) -> () } }, needs: { [string]: { string } }, of: { [string]: string } }
local cells: { [string]: Cell } = {}
local REACH = { far = FAR, base = BASE, mid = MID, near = NEAR, fine = FINE }
-- Each tier's reach on phones and low graphics settings, as a share of the above.
local LOW: { [string]: number } = { far = 1, base = 0.65, mid = 0.7, near = 0.7, fine = 0.8 }

-- Pieces that need car models loaded (needs: Builder ids) go in a tier of their own for those
-- ids, so the rest of their cell never waits on them.
local function add(tier: string, x: number, z: number, fn: (Instance) -> (), needs: { string }?)
	local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
	local key = `{cx}:{cz}`
	local c = cells[key]
	if not c then
		c = { key = key, x = (cx + 0.5) * CELL, z = (cz + 0.5) * CELL, tiers = { far = {}, base = {}, mid = {}, near = {}, fine = {} }, needs = {}, of = {} }
		cells[key] = c
	end
	local slot = tier
	if needs and #needs > 0 then
		slot = tier .. "+" .. table.concat(needs, ",")
		if not c.tiers[slot] then
			c.tiers[slot] = {}
			c.needs[slot] = table.clone(needs)
			c.of[slot] = tier
		end
	end
	table.insert(c.tiers[slot], fn)
end

-- ---------------------------------------------------------------------------------------------
-- People: fans in the stands, crews in the garages, guests in the paddock. Blocky like the game's
-- own players (a torso, head, arms, legs, hair or a cap), in a few poses. Each is planned once
-- (pure, seeded) so the near tier (torso, head) and the fine tier (arms, hair, flags) agree.

type Person = { cf: CFrame, shirt: Color3, skin: Color3, hair: Color3, pants: Color3, pose: number, cap: Color3?, flag: Color3? }

local function personOf(rng: Random, cf: CFrame, shirt: Color3?): Person
	local pose = rng:NextNumber()
	return {
		cf = cf,
		shirt = shirt or Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]),
		skin = Color3.fromHex(SKIN[rng:NextInteger(1, #SKIN)]),
		hair = Color3.fromHex(HAIR[rng:NextInteger(1, #HAIR)]),
		pants = Color3.fromHex(PANTS[rng:NextInteger(1, #PANTS)]),
		-- 0 arms down, 1 both up (cheering), 2 one up (waving a flag)
		pose = if pose < 0.55 then 0 elseif pose < 0.82 then 1 else 2,
		cap = if rng:NextNumber() < 0.35 then Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]) else nil,
		flag = if rng:NextNumber() < 0.6 then Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]) else nil,
	}
end

-- The near part of a seated person (cf: the seat's top, facing the way they look).
local function seatedNear(m: Instance, p: Person)
	part(m, Vector3.new(1.7, 1.8, 0.95), p.cf * CFrame.new(0, 0.9, 0.25), p.shirt)
	part(m, Vector3.new(1.15, 1.15, 1.15), p.cf * CFrame.new(0, 2.4, 0.25), p.skin, nil, false, Enum.PartType.Ball)
end

-- Arms, hair or a cap, and what they hold (fine).
local function upperFine(m: Instance, p: Person, base: CFrame)
	-- base: the shoulders' middle.
	if p.pose == 0 then
		for _, s in { -1, 1 } do
			part(m, Vector3.new(0.5, 1.55, 0.6), base * CFrame.new(s * 1.1, -0.85, 0) * CFrame.Angles(math.rad(-12), 0, 0), p.shirt)
		end
	elseif p.pose == 1 then
		for _, s in { -1, 1 } do
			part(m, Vector3.new(0.5, 1.6, 0.6), base * CFrame.new(s * 1.15, 0.7, 0) * CFrame.Angles(0, 0, s * math.rad(-18)), p.shirt)
			part(m, Vector3.new(0.5, 0.5, 0.5), base * CFrame.new(s * 1.42, 1.55, 0), p.skin)
		end
	else
		part(m, Vector3.new(0.5, 1.55, 0.6), base * CFrame.new(-1.1, -0.85, 0), p.shirt)
		part(m, Vector3.new(0.5, 1.6, 0.6), base * CFrame.new(1.15, 0.75, 0) * CFrame.Angles(0, 0, math.rad(-12)), p.shirt)
		if p.flag then
			part(m, Vector3.new(0.12, 3.4, 0.12), base * CFrame.new(1.35, 2.6, 0), STEEL_DARK)
			part(m, Vector3.new(0.08, 1.3, 2.1), base * CFrame.new(1.35, 3.6, 1.05), p.flag, Enum.Material.Fabric)
		end
	end
	local head = base * CFrame.new(0, 0.65, 0)
	if p.cap then
		part(m, Vector3.new(1.2, 0.42, 1.2), head * CFrame.new(0, 0.55, 0), p.cap)
		part(m, Vector3.new(1.0, 0.12, 0.7), head * CFrame.new(0, 0.38, -0.85), p.cap)
	else
		part(m, Vector3.new(1.22, 0.4, 1.22), head * CFrame.new(0, 0.5, 0.05), p.hair)
		part(m, Vector3.new(1.22, 0.7, 0.25), head * CFrame.new(0, 0.2, 0.55), p.hair)
	end
end

-- A standing person (cf: between their feet, facing the way they look), whole: near or fine parts.
local function standing(m: Instance, p: Person, tier: string)
	if tier == "near" then
		part(m, Vector3.new(1.7, 1.8, 0.95), p.cf * CFrame.new(0, 2.9, 0), p.shirt)
		part(m, Vector3.new(1.6, 2.0, 0.9), p.cf * CFrame.new(0, 1.0, 0), p.pants)
		part(m, Vector3.new(1.15, 1.15, 1.15), p.cf * CFrame.new(0, 4.4, 0), p.skin, nil, false, Enum.PartType.Ball)
	else
		upperFine(m, p, p.cf * CFrame.new(0, 3.75, 0))
		-- Shoes, and the line between the legs.
		for _, s in { -1, 1 } do
			part(m, Vector3.new(0.75, 0.4, 1.1), p.cf * CFrame.new(s * 0.42, 0.2, -0.15), BLACK)
		end
		part(m, Vector3.new(0.12, 1.6, 0.92), p.cf * CFrame.new(0, 0.9, 0), p.pants:Lerp(BLACK, 0.4))
	end
end

-- ---------------------------------------------------------------------------------------------
-- The floor: the arena's lawn, mown in stripes, kept for good.

local function floor(folder: Instance)
	local I = R.INSIDE
	local W = 40
	local n = math.ceil((I.z1 - I.z0) / W)
	local step = (I.z1 - I.z0) / n
	local m = Instance.new("Model")
	m.Name = "Floor"
	for k = 0, n - 1 do
		local z0 = I.z0 + k * step
		local p = part(m, Vector3.new(I.x1 - I.x0, 1, step), CFrame.new((I.x0 + I.x1) / 2, GROUND - 0.5, z0 + step / 2), if k % 2 == 0 then LAWN else LAWN2, if WINTER then Enum.Material.Snow else Enum.Material.Grass, true)
		p.Name = "Lawn"
		p.CanQuery = true
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = PLACE * d.CFrame
		end
	end
	m.Parent = folder
end

-- ---------------------------------------------------------------------------------------------
-- The track

local function trackSurface()
	local HALF, EDGE, KERB = R.HALF, R.EDGE, R.KERB
	for idx, p in R.PIECES do
		if p.kind == "arc" then
			local ro = p.r + EDGE + KERB
			local n = math.max(2, math.ceil(math.abs(p.da) * (p.r + HALF) / 10))
			for k = 0, n - 1 do
				local a = p.a0 + p.da * k / n
				local b = p.a0 + p.da * (k + 1) / n
				local mx, mz = p.cx + math.cos((a + b) / 2) * p.r, p.cz + math.sin((a + b) / 2) * p.r
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, p.r - HALF, p.r + HALF, ASPHALT, true)
					band(m, p.cx, p.cz, a, b, p.r - EDGE, p.r - HALF, WHITE, false)
					band(m, p.cx, p.cz, a, b, p.r + HALF, p.r + EDGE, WHITE, false)
				end)
			end
			-- Kerbs both sides, in 4-stud blocks of red and white.
			local kn = math.max(2, math.ceil(math.abs(p.da) * ro / 4))
			for k = 0, kn - 1 do
				local a = p.a0 + p.da * k / kn
				local b = p.a0 + p.da * (k + 1) / kn
				local mx, mz = p.cx + math.cos((a + b) / 2) * p.r, p.cz + math.sin((a + b) / 2) * p.r
				local c = if k % 2 == 0 then RED else WHITE
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, p.r - EDGE - KERB, p.r - EDGE, c, false)
					band(m, p.cx, p.cz, a, b, p.r + EDGE, p.r + EDGE + KERB, c, false)
				end)
			end
			-- The gravel trap round the outside, out to GRAVEL.
			local gn = math.max(2, math.ceil(math.abs(p.da) * (p.r + R.GRAVEL) / 24))
			local side = -p.turn
			for k = 0, gn - 1 do
				local a = p.a0 + p.da * k / gn
				local b = p.a0 + p.da * (k + 1) / gn
				local r0 = if side > 0 then p.r + EDGE + KERB else p.r - R.GRAVEL
				local r1 = if side > 0 then p.r + R.GRAVEL else p.r - EDGE - KERB
				-- (Outside of a bend is away from its middle: the outer radii.)
				r0, r1 = p.r + EDGE + KERB, p.r + R.GRAVEL
				local mx, mz = p.cx + math.cos((a + b) / 2) * (r0 + r1) / 2, p.cz + math.sin((a + b) / 2) * (r0 + r1) / 2
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, r0, r1, GRAVEL, true, Enum.Material.Sand)
				end)
			end
		else
			local dx, dz = p.bx - p.ax, p.bz - p.az
			local len = math.sqrt(dx * dx + dz * dz)
			dx, dz = dx / len, dz / len
			local rx, rz = -dz, dx
			-- Split where the start line crosses (the main straight) and into pieces of at most 180.
			local cuts = { 0, len }
			if idx == 2 then
				local s = R.START.z - p.az
				cuts = { 0, s - 2, s + 2, len }
			end
			for ci = 1, #cuts - 1 do
				local from, to = cuts[ci], cuts[ci + 1]
				local chequer = idx == 2 and ci == 2
				local pieces = math.max(1, math.ceil((to - from) / 180))
				for q = 0, pieces - 1 do
					local s0 = from + (to - from) * q / pieces
					local s1 = from + (to - from) * (q + 1) / pieces
					local sm = (s0 + s1) / 2
					local x, z = p.ax + dx * sm, p.az + dz * sm
					add("base", x, z, function(m)
						if chequer then
							-- The start/finish line: two rows of black and white squares.
							for row = 0, 1 do
								for col = 0, 19 do
									local off = -HALF + 1 + col * 2
									local along = s0 + 1 + row * 2
									local white = (row + col) % 2 == 0
									slab(m, p.ax + dx * along + rx * off, p.az + dz * along + rz * off, dx, dz, 2, 2, if white then WHITE else BLACK)
								end
							end
						else
							slab(m, x, z, dx, dz, s1 - s0, HALF * 2, ASPHALT)
						end
						for _, side in { -1, 1 } do
							local o = side * (HALF + R.LINE / 2)
							slab(m, x + rx * o, z + rz * o, dx, dz, s1 - s0, R.LINE, WHITE)
						end
					end)
				end
			end
			-- Kerbs running on 12 studs past the bends either end.
			for _, e in { { 0, 12 }, { len - 12, len } } do
				local n = 3
				for k = 0, n - 1 do
					local s0 = e[1] + (e[2] - e[1]) * k / n
					local s1 = e[1] + (e[2] - e[1]) * (k + 1) / n
					local sm = (s0 + s1) / 2
					local c = if k % 2 == 0 then WHITE else RED
					add("base", p.ax + dx * sm, p.az + dz * sm, function(m)
						for _, side in { -1, 1 } do
							-- (Not on the pit lane's side of the main straight.)
							if idx == 2 and side > 0 then
								continue
							end
							local o = side * (R.EDGE + R.KERB / 2)
							slab(m, p.ax + dx * sm + rx * o, p.az + dz * sm + rz * o, dx, dz, s1 - s0, R.KERB, c)
						end
					end)
				end
			end
			-- The gravel traps carried on along the straight past a bend (60 after, 20 before), on
			-- the side the bend's outside is (shared/Raceway.trap).
			local prev = R.PIECES[(idx - 2) % #R.PIECES + 1]
			local nextP = R.PIECES[idx % #R.PIECES + 1]
			for _, run in { { 0, math.min(60, len), -prev.turn }, { math.max(0, len - 20), len, -nextP.turn } } do
				local s0, s1, side = run[1], run[2], run[3]
				if s1 - s0 > 1 and not (idx == 2 and side > 0) then
					local off = side * (R.EDGE + R.KERB + (R.GRAVEL - R.EDGE - R.KERB) / 2)
					local sm = (s0 + s1) / 2
					-- (After the kerb's 12 studs the gravel starts at the line, so no lawn shows.)
					add("base", p.ax + dx * sm, p.az + dz * sm, function(m)
						slab(m, p.ax + dx * sm + rx * off, p.az + dz * sm + rz * off, dx, dz, s1 - s0, R.GRAVEL - R.EDGE - R.KERB, GRAVEL, nil, Enum.Material.Sand)
					end)
				end
			end
		end
	end
end

-- The grid's slots: an open white box for each car, a number on the asphalt beside it, near.
local function gridSlots()
	for i, g in R.GRID do
		add("near", g.x, g.z, function(m)
			local y = TOP + 0.1
			local w, d, t = 12, 16, 0.6
			-- (0.4 thick, its top 0.3 over the asphalt: well clear of it up close.)
			part(m, Vector3.new(w, 0.4, t), CFrame.new(g.x, y, g.z + d / 2), WHITE)
			part(m, Vector3.new(t, 0.4, d * 0.6), CFrame.new(g.x - w / 2 + t / 2, y, g.z + d / 2 - d * 0.3), WHITE)
			part(m, Vector3.new(t, 0.4, d * 0.6), CFrame.new(g.x + w / 2 - t / 2, y, g.z + d / 2 - d * 0.3), WHITE)
			local num = part(m, Vector3.new(5, 0.4, 5), CFrame.new(g.x + (if g.x < R.START.x then -9.5 else 9.5), y, g.z + d / 2 - 3), WHITE)
			num.Transparency = 1
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Top
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 24
			gui.LightInfluence = 1
			gui.MaxDistance = 220
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			l.Text = tostring(i)
			l.TextScaled = true
			l.TextColor3 = WHITE
			l.FontFace = family("LuckiestGuy")
			l.Rotation = 180
			l.Parent = gui
			gui.Parent = num
		end)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The pit lane: its asphalt, each team's box painted in front of its garage, the pit wall with
-- its catch fence and the teams' stands on it, and a gantry at each end (PIT IN / PIT OUT, the
-- speed limit and the exit light).

-- A run of catch fence from a to b (y: its foot): steel posts leaning in at the top, mesh panels
-- between them, cables along the top (near), the mesh's frame (fine).
local function catchFence(m: Instance, a: Vector3, b: Vector3, h: number, tier: string, inward: number?)
	local len = (b - a).Magnitude
	if len < 2 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + (b - a))
	local lean = math.rad(14) * (inward or 0)
	local n = math.max(1, math.ceil(len / 12))
	if tier == "near" then
		for k = 0, n do
			local p = a:Lerp(b, k / n)
			local base = CFrame.new(p) * cf.Rotation
			part(m, Vector3.new(0.7, h, 0.7), base * CFrame.new(0, h / 2, 0), STEEL_DARK, Enum.Material.Metal)
			if inward then
				part(m, Vector3.new(0.5, 3.2, 0.5), base * CFrame.new(0, h, 0) * CFrame.Angles(0, 0, lean) * CFrame.new(0, 1.6, 0), STEEL_DARK, Enum.Material.Metal)
			end
		end
		local mesh = part(m, Vector3.new(0.12, h - 1, len), cf * CFrame.new(0, h / 2 + 0.3, 0), STEEL, Enum.Material.DiamondPlate)
		mesh.Transparency = 0.7
		part(m, Vector3.new(0.3, 0.3, len), cf * CFrame.new(0, h - 0.2, 0), STEEL_DARK, Enum.Material.Metal)
		part(m, Vector3.new(0.3, 0.3, len), cf * CFrame.new(0, 0.6, 0), STEEL_DARK, Enum.Material.Metal)
	else
		-- Three cables along the top, a mid rail, the panels' joins.
		for _, y in { h * 0.35, h * 0.68 } do
			part(m, Vector3.new(0.18, 0.18, len), cf * CFrame.new(0.15, y, 0), STEEL_DARK, Enum.Material.Metal)
		end
		if inward then
			for k = 1, 3 do
				local up = CFrame.new(0, h, 0) * CFrame.Angles(0, 0, lean) * CFrame.new(0, k * 0.9, 0)
				part(m, Vector3.new(0.12, 0.12, len), cf * up, STEEL_DARK, Enum.Material.Metal)
			end
		end
	end
end

local function pitLane()
	local P = R.PIT
	local step = 160
	local z = P.z0
	while z < P.z1 - 1 do
		local z1 = math.min(P.z1, z + step)
		local zm = (z + z1) / 2
		local za, zb = z, z1
		add("base", (P.laneX0 + P.x1) / 2, zm, function(m)
			slab(m, (P.laneX0 + 1 + P.laneX1) / 2, zm, 0, 1, zb - za, P.laneX1 - P.laneX0 - 1, PIT_ASPHALT)
			slab(m, P.laneX0 + 0.5, zm, 0, 1, zb - za, 1, WHITE)
			-- The wall's strip: concrete under the wall, painted stripes where it's open.
			local wx = (P.laneX1 + P.x1) / 2
			local zz = za
			while zz < zb - 0.01 do
				local inWall = zz >= P.wz0 and zz < P.wz1
				local nextZ = if inWall then math.min(zb, P.wz1) else math.min(zb, zz + 4, if zz < P.wz0 then P.wz0 else zb)
				local k = math.floor((zz - P.z0) / 4)
				local c = if inWall then CONCRETE_DARK elseif k % 2 == 0 then WHITE else PIT_ASPHALT
				slab(m, wx, (zz + nextZ) / 2, 0, 1, nextZ - zz, P.wall, c)
				zz = nextZ
			end
			-- The wall itself: a concrete barrier on a dark plinth with the raceway's red along its
			-- top, sponsor panels along its track side.
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 > w0 then
				local h = 3.6
				part(m, Vector3.new(P.wall - 1, h, w1 - w0), CFrame.new(wx, TOP + h / 2, (w0 + w1) / 2), CONCRETE, Enum.Material.Concrete, true)
				part(m, Vector3.new(P.wall - 0.6, 0.5, w1 - w0), CFrame.new(wx, TOP + h + 0.25, (w0 + w1) / 2), RED)
				part(m, Vector3.new(P.wall - 0.6, 0.8, w1 - w0), CFrame.new(wx, TOP + 0.4, (w0 + w1) / 2), NAVY)
			end
		end)
		add("near", (P.laneX0 + P.x1) / 2, zm, function(m)
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 <= w0 then
				return
			end
			local wx = (P.laneX1 + P.x1) / 2
			catchFence(m, Vector3.new(wx + 1, TOP + 3.6, w0), Vector3.new(wx + 1, TOP + 3.6, w1), 10, "near", -1)
			-- Sponsor panels along the wall's track side, every 32 studs.
			local k = math.floor(w0 / 32)
			local zz = (k + 0.5) * 32
			while zz < w1 - 14 do
				if zz > w0 + 14 then
					local b = part(m, Vector3.new(0.2, 2.4, 28), CFrame.new(P.x1 - 0.4, TOP + 1.9, zz), WHITE)
					logo(b, k, Enum.NormalId.Right, 300)
				end
				k += 1
				zz += 32
			end
		end)
		add("fine", (P.laneX0 + P.x1) / 2, zm, function(m)
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 > w0 then
				local wx = (P.laneX1 + P.x1) / 2
				catchFence(m, Vector3.new(wx + 1, TOP + 3.6, w0), Vector3.new(wx + 1, TOP + 3.6, w1), 10, "fine", -1)
			end
		end)
		z = z1
	end
	-- Each team's box in front of its garage: a frame in its colour, its number, the spots the
	-- car stops on (raised 0.3, as the grid's).
	local G = R.GARAGE
	for i, t in TEAMS do
		local gz = R.garageZ(i)
		local col = Color3.fromHex(t[2])
		add("near", P.laneX0, gz, function(m)
			local y = TOP + 0.1
			local x0, x1 = P.laneX0 + 1.5, P.laneX0 + 11
			part(m, Vector3.new(x1 - x0, 0.4, 0.8), CFrame.new((x0 + x1) / 2, y, gz - 13), col)
			part(m, Vector3.new(x1 - x0, 0.4, 0.8), CFrame.new((x0 + x1) / 2, y, gz + 13), col)
			part(m, Vector3.new(0.8, 0.4, 26), CFrame.new(x1, y, gz), col)
			-- Where the wheels stop: four white bars.
			for _, dz in { -5.5, 5.5 } do
				for _, dx in { -3, 3 } do
					part(m, Vector3.new(2.2, 0.4, 0.6), CFrame.new((x0 + x1) / 2 + dx, y, gz + dz), WHITE)
				end
			end
		end)
		add("near", P.laneX1, gz, function(m)
			-- The team's stand on the pit wall: a steel desk under a roof, screens, stools.
			local wx = (P.laneX1 + P.x1) / 2
			local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
			local base = CFrame.new(wx - 3.5, TOP, gz)
			part(m, Vector3.new(3, 4.2, 10), base * CFrame.new(0, 2.1, 0), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(3.4, 0.4, 11), base * CFrame.new(0, 4.4, 0), col)
			for _, dz in { -2.6, 2.6 } do
				part(m, Vector3.new(0.3, 2.2, 3), base * CFrame.new(0.9, 5.7, dz), BLACK)
				lamp(part(m, Vector3.new(0.1, 1.8, 2.6), base * CFrame.new(1.1, 5.7, dz), Color3.fromHex("#2a7fff"), Enum.Material.Neon))
			end
			for _, dz in { -5, 5 } do
				part(m, Vector3.new(0.4, 5, 0.4), base * CFrame.new(-1.2, 6.9, dz), STEEL_DARK, Enum.Material.Metal)
			end
			local roof = part(m, Vector3.new(5, 0.5, 12), base * CFrame.new(-0.5, 9.6, 0), col2)
			local board = part(m, Vector3.new(0.3, 1.6, 11.6), base * CFrame.new(1.95, 8.8, 0), col)
			words(board, t[1], col2, Enum.NormalId.Right, NAVY, nil, 24, 260)
			local _ = roof
			-- Two of the crew on stools at the desk, facing the track.
			local rng = Random.new(i * 97)
			for _, dz in { -2.6, 2.6 } do
				part(m, Vector3.new(0.4, 2.4, 0.4), base * CFrame.new(-2.2, 1.2, dz), STEEL, Enum.Material.Metal)
				part(m, Vector3.new(1.4, 0.3, 1.4), base * CFrame.new(-2.2, 2.55, dz), BLACK)
				local who = personOf(rng, base * CFrame.new(-2.2, 2.7, dz) * CFrame.Angles(0, -math.pi / 2, 0), col)
				who.pose = 0
				who.cap = col2
				seatedNear(m, who)
			end
		end)
		add("fine", P.laneX1, gz, function(m)
			local wx = (P.laneX1 + P.x1) / 2
			local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
			local base = CFrame.new(wx - 3.5, TOP, gz)
			local rng = Random.new(i * 97)
			for _, dz in { -2.6, 2.6 } do
				local who = personOf(rng, base * CFrame.new(-2.2, 2.7, dz) * CFrame.Angles(0, -math.pi / 2, 0), col)
				who.pose = 0
				who.cap = col2
				upperFine(m, who, who.cf * CFrame.new(0, 1.75, 0.25))
				-- Headphones.
				part(m, Vector3.new(1.45, 0.25, 0.3), who.cf * CFrame.new(0, 3.05, 0.25), BLACK)
			end
			-- The desk's keyboards and the roof's cable.
			for _, dz in { -2.6, 2.6 } do
				part(m, Vector3.new(0.8, 0.12, 1.8), base * CFrame.new(0.4, 4.66, dz), BLACK)
			end
			local _ = G
		end)
	end
	-- The gantries over the lane at each end: PIT IN at the start, PIT OUT with its light at the
	-- end, the speed limit on both.
	for k, gz in { P.z0 + 30, P.z1 - 30 } do
		local inSide = k == 1
		add("base", (P.laneX0 + P.laneX1) / 2, gz, function(m)
			local x0, x1 = P.laneX0 - 2, P.laneX1 + 1
			local H = 16
			for _, x in { x0, x1 } do
				part(m, Vector3.new(1.4, H, 1.4), CFrame.new(x, TOP + H / 2, gz), STEEL_DARK, Enum.Material.Metal, true)
				part(m, Vector3.new(2.6, 0.6, 2.6), CFrame.new(x, TOP + 0.3, gz), CONCRETE, Enum.Material.Concrete)
			end
			part(m, Vector3.new(x1 - x0 + 2, 1.2, 1.2), CFrame.new((x0 + x1) / 2, TOP + H, gz), STEEL_DARK, Enum.Material.Metal)
			local sign = part(m, Vector3.new(x1 - x0 - 4, 4.2, 0.6), CFrame.new((x0 + x1) / 2, TOP + H - 2.8, gz), if inSide then Color3.fromHex("#1e63c6") else Color3.fromHex("#2e7d32"))
			words(sign, if inSide then "PIT IN" else "PIT OUT", WHITE, Enum.NormalId.Front, NAVY, nil, 20, 600)
			words(sign, if inSide then "PIT IN" else "PIT OUT", WHITE, Enum.NormalId.Back, NAVY, nil, 20, 600)
			-- The speed limit: a white disc ringed in red, on the lane's wall side.
			local disc0 = CFrame.new(x0 + 0.2, TOP + 9, gz) * CFrame.Angles(0, math.pi / 2, 0)
			disc(m, 5, 0.3, disc0 * CFrame.Angles(0, math.pi / 2, 0), RED)
			local face = part(m, Vector3.new(4, 4, 0.2), disc0 * CFrame.new(0, 0, inSide and -0.25 or 0.25), WHITE)
			face.Transparency = 1
			words(face, "50", BLACK, if inSide then Enum.NormalId.Front else Enum.NormalId.Back, nil, family("Oswald", Enum.FontWeight.Bold), 24, 300)
			if not inSide then
				-- The exit light, on the wall end: red over green, the green lit.
				local lx = x1 + 1.6
				part(m, Vector3.new(1.2, 5, 1.6), CFrame.new(lx, TOP + 9, gz + 2), BLACK)
				part(m, Vector3.new(0.3, 1.2, 1.2), CFrame.new(lx, TOP + 10.2, gz + 2.85), Color3.fromHex("#3a0d12"), Enum.Material.Neon).Shape = Enum.PartType.Block
				part(m, Vector3.new(0.3, 1.2, 1.2), CFrame.new(lx, TOP + 7.8, gz + 2.85), Color3.fromHex("#3dff6a"), Enum.Material.Neon)
			end
		end)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The pit building: ten garages and the control tower between the two rows of five. Concrete
-- piers between the garages carry a glazed hospitality floor (people at its balcony rail), a
-- red fascia with each team's name and number over its door; inside each garage the team's
-- race car on its stands with tyre warmers on, its crew, tool chests, a tyre rack, a wheel gun
-- and the engineers' screens. Out the back on the paddock side: closed roller doors, the teams'
-- logos, windows and the stairs.

local function garages()
	local G = R.GARAGE
	local x0, x1 = G.x0, G.x1
	local H = 15 -- the garages' roof
	local UP = 10 -- the hospitality floor's height over it
	local fx = (x0 + x1) / 2
	local zFirst = R.garageZ(1) - G.width / 2 - G.gap
	local zLast = R.garageZ(G.count) + G.width / 2 + G.gap
	-- The building's floor and roof, in two halves round the tower (pieces of at most 180).
	local spans = { { zFirst, R.towerZ() - G.tower / 2 }, { R.towerZ() + G.tower / 2, zLast } }
	for _, sp in spans do
		local zm = (sp[1] + sp[2]) / 2
		local za, zb = sp[1], sp[2]
		add("base", fx, zm, function(m)
			slab(m, fx, zm, 0, 1, zb - za, x1 - x0, Color3.fromHex("#c9ced3"))
			-- Back wall, the roof slab, and the hospitality floor: glass all along the front.
			part(m, Vector3.new(1.2, H, zb - za), CFrame.new(x0 + 0.6, TOP + H / 2, zm), CONCRETE, Enum.Material.Concrete, true)
			part(m, Vector3.new(x1 - x0 + 2, 1.4, zb - za), CFrame.new(fx + 1, TOP + H + 0.7, zm), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
			part(m, Vector3.new(x1 - x0 - 8, UP, zb - za - 2), CFrame.new(fx - 4, TOP + H + 1.4 + UP / 2, zm), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
			local glass = part(m, Vector3.new(0.6, UP - 1.6, zb - za - 3), CFrame.new(x1 - 7.7, TOP + H + 1.4 + UP / 2, zm), GLASS, Enum.Material.Glass)
			glass.Transparency = 0.35
			-- The roof over it, sticking out over the balcony, and its parapet.
			part(m, Vector3.new(x1 - x0 + 2, 1, zb - za), CFrame.new(fx + 1, TOP + H + 1.4 + UP + 0.5, zm), NAVY, Enum.Material.SmoothPlastic, true)
			part(m, Vector3.new(x1 - x0 + 2.4, 1.6, 0.8), CFrame.new(fx + 1, TOP + H + 1.4 + UP + 1.8, za + 0.4), NAVY)
			part(m, Vector3.new(x1 - x0 + 2.4, 1.6, 0.8), CFrame.new(fx + 1, TOP + H + 1.4 + UP + 1.8, zb - 0.4), NAVY)
			-- The fascia along the lane, in the raceway's red.
			part(m, Vector3.new(0.8, 2.4, zb - za), CFrame.new(x1 + 1.6, TOP + H + 0.4, zm), RED)
			-- The back: a dark plinth along it and a band of the raceway's red under the roof.
			part(m, Vector3.new(0.6, 1.4, zb - za), CFrame.new(x0 - 0.2, TOP + 0.7, zm), STEEL_DARK)
			part(m, Vector3.new(0.6, 1.6, zb - za), CFrame.new(x0 - 0.2, TOP + H - 0.8, zm), RED)
			-- The upper floor's back: windows in a row.
			part(m, Vector3.new(0.4, 3.2, zb - za - 4), CFrame.new(x0 + 3.9, TOP + H + 1.4 + UP / 2 + 0.6, zm), GLASS:Lerp(NAVY, 0.35), Enum.Material.Glass)
		end)
		add("near", fx, zm, function(m)
			-- Mullions down the glass front, the balcony's rail and its glass panes.
			local n = math.floor((zb - za) / 6)
			for k = 0, n do
				local z = za + 1.5 + (zb - za - 3) * k / n
				part(m, Vector3.new(0.5, UP - 1.6, 0.4), CFrame.new(x1 - 7.6, TOP + H + 1.4 + UP / 2, z), STEEL_DARK, Enum.Material.Metal)
				part(m, Vector3.new(0.25, 3.6, 0.25), CFrame.new(x1 + 0.3, TOP + H + 3.2, z), STEEL, Enum.Material.Metal)
				-- The back's windows, split.
				part(m, Vector3.new(0.5, 3.4, 0.5), CFrame.new(x0 + 3.7, TOP + H + 1.4 + UP / 2 + 0.6, z), STEEL_DARK, Enum.Material.Metal)
			end
			part(m, Vector3.new(0.35, 0.35, zb - za), CFrame.new(x1 + 0.3, TOP + H + 5, zm), STEEL, Enum.Material.Metal)
			local pane = part(m, Vector3.new(0.15, 3.2, zb - za), CFrame.new(x1 + 0.35, TOP + H + 3.1, zm), GLASS, Enum.Material.Glass)
			pane.Transparency = 0.6
			-- Air conditioners and vents on the roof.
			local k = 0
			local z = za + 14
			while z < zb - 10 do
				k += 1
				local ux = x0 + 6 + (k % 2) * 6
				part(m, Vector3.new(4.4, 2.6, 6), CFrame.new(ux, TOP + H + 1.4 + UP + 2.3, z), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
				disc(m, 3.4, 0.3, CFrame.new(ux, TOP + H + 1.4 + UP + 3.65, z) * CFrame.Angles(0, 0, math.pi / 2), STEEL_DARK, Enum.Material.Metal)
				z += 34
			end
			-- People along the balcony rail, watching the lane.
			local rng = Random.new(math.floor(zm))
			local zz = za + 4
			while zz < zb - 4 do
				if rng:NextNumber() < 0.35 then
					local who = personOf(rng, CFrame.new(x1 - 1.6, TOP + H + 1.4, zz) * CFrame.Angles(0, -math.pi / 2, 0))
					standing(m, who, "near")
				end
				zz += rng:NextNumber(3.5, 6)
			end
		end)
		add("fine", fx, zm, function(m)
			local rng = Random.new(math.floor(zm))
			local zz = za + 4
			while zz < zb - 4 do
				if rng:NextNumber() < 0.35 then
					local who = personOf(rng, CFrame.new(x1 - 1.6, TOP + H + 1.4, zz) * CFrame.Angles(0, -math.pi / 2, 0))
					standing(m, who, "fine")
				end
				zz += rng:NextNumber(3.5, 6)
			end
			-- Downpipes on the back wall.
			local z = za + 8
			while z < zb - 4 do
				post(m, 0.5, H + UP, CFrame.new(x0 - 0.5, TOP + (H + UP) / 2 + 0.6, z), STEEL, Enum.Material.Metal)
				z += 52
			end
		end)
	end
	-- Each garage.
	for i, t in TEAMS do
		local gz = R.garageZ(i)
		local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
		add("base", fx, gz, function(m)
			-- The piers either side, standing a little proud of the front, capped in the team's colour.
			for _, s in { -1, 1 } do
				local pz = gz + s * (G.width / 2 + G.gap / 2)
				part(m, Vector3.new(x1 - x0 + 1, H, G.gap + 1), CFrame.new(fx + 0.5, TOP + H / 2, pz), CONCRETE, Enum.Material.Concrete, true)
				part(m, Vector3.new(1.2, 2, G.gap + 1.4), CFrame.new(x1 + 0.6, TOP + 1, pz), STEEL_DARK)
			end
			-- Over the door: the roller door's drum housing, the team's name and number.
			part(m, Vector3.new(2.6, 2.6, G.width), CFrame.new(x1 - 1.3, TOP + H - 1.3, gz), Color3.fromHex("#b0bec5"), Enum.Material.Metal)
			local header = part(m, Vector3.new(1, 3.4, G.width - 10), CFrame.new(x1 + 1.5, TOP + H - 2.3, gz - 4), col)
			words(header, t[1], col2, Enum.NormalId.Right, NAVY, nil, 16, 600)
			local num = part(m, Vector3.new(1, 3.4, 8), CFrame.new(x1 + 1.5, TOP + H - 2.3, gz + G.width / 2 - 5), NAVY)
			words(num, tostring(i), WHITE, Enum.NormalId.Right, nil, nil, 16, 600)
			-- The door, half up (two garages have it lower, the car being worked on).
			local down = if i % 4 == 2 then 6 else 3
			local door = part(m, Vector3.new(0.3, down, G.width - 1), CFrame.new(x1 - 2.8, TOP + H - 2.6 - down / 2, gz), Color3.fromHex("#cfd8dc"), Enum.Material.CorrodedMetal)
			local _ = door
			-- Inside: the back wall in the team's colour, the floor painted grey with its stripe.
			part(m, Vector3.new(0.4, H - 1, G.width - 0.4), CFrame.new(x0 + 1.4, TOP + (H - 1) / 2, gz), col:Lerp(Color3.new(1, 1, 1), 0.15))
			-- The rear roller door (closed), on the paddock side.
			part(m, Vector3.new(0.3, 11, 16), CFrame.new(x0 - 0.3, TOP + 5.5, gz), Color3.fromHex("#b0bec5"), Enum.Material.CorrodedMetal)
			part(m, Vector3.new(0.5, 1.2, 17), CFrame.new(x0 - 0.4, TOP + 11.6, gz), STEEL_DARK)
			local logoBoard = part(m, Vector3.new(0.4, 5, 22), CFrame.new(x0 - 0.4, TOP + H + 1.4 + UP / 2 - 1.8, gz + 0.5), col)
			words(logoBoard, t[1], col2, Enum.NormalId.Left, NAVY, nil, 14, 500)
		end)
		add("near", fx, gz, function(m)
			local back = x0 + 1.6
			-- The door's slats.
			local down = if i % 4 == 2 then 6 else 3
			for k = 1, math.floor(down / 0.75) - 1 do
				part(m, Vector3.new(0.1, 0.12, G.width - 1.2), CFrame.new(x1 - 2.6, TOP + H - 2.6 - k * 0.75, gz), STEEL, Enum.Material.Metal)
			end
			-- The floor's team stripe and the lights.
			part(m, Vector3.new(x1 - x0 - 6, 0.4, 2), CFrame.new(fx + 1, TOP + 0.1, gz - 15), col)
			for _, dz in { -14, 0, 14 } do
				lamp(part(m, Vector3.new(14, 0.3, 1.2), CFrame.new(fx, TOP + H - 0.6, gz + dz), Color3.fromHex("#fffbe6"), Enum.Material.Neon))
			end
			-- Tool chests (red, drawers) along the back wall.
			for _, dz in { -18, -12.5 } do
				part(m, Vector3.new(3, 4.4, 5), CFrame.new(back + 1.5, TOP + 2.2, gz + dz), Color3.fromHex("#d32f2f"), Enum.Material.SmoothPlastic, true)
				part(m, Vector3.new(3.2, 0.5, 5.2), CFrame.new(back + 1.5, TOP + 4.6, gz + dz), STEEL_DARK, Enum.Material.Metal)
			end
			-- The engineers' bench: screens on a desk.
			part(m, Vector3.new(3, 0.4, 10), CFrame.new(back + 1.5, TOP + 3.4, gz + 3), Color3.fromHex("#37474f"), Enum.Material.Metal, true)
			for _, dz in { -1, 3, 7 } do
				part(m, Vector3.new(0.4, 2.4, 3.6), CFrame.new(back + 1.2, TOP + 5, gz + dz), BLACK)
				lamp(part(m, Vector3.new(0.1, 2, 3.2), CFrame.new(back + 1.45, TOP + 5, gz + dz), Color3.fromHex("#4fc3f7"), Enum.Material.Neon))
			end
			-- Tyres: two racks of sets (black, coloured walls), and a set in warmers by the car.
			for _, dz in { 14, 18.5 } do
				for k = 0, 3 do
					local c = CFrame.new(back + 2.4, TOP + 0.85 + k * 1.7, gz + dz)
					disc(m, 3.6, 1.5, c * CFrame.Angles(0, 0, math.pi / 2), TYRE)
					disc(m, 2.3, 1.55, c * CFrame.Angles(0, 0, math.pi / 2), col)
				end
			end
			-- The team's banner on the back wall.
			local banner = part(m, Vector3.new(0.3, 5, 22), CFrame.new(back + 0.1, TOP + 10, gz), col2)
			words(banner, t[1], col, Enum.NormalId.Right, NAVY, nil, 14, 260)
			-- The crew: four in team overalls round the car.
			local rng = Random.new(i * 131)
			for _, at in { { x1 - 9, -6, math.pi / 2 }, { x1 - 9, 6, -math.pi / 2 }, { x0 + 9, -7, math.pi * 0.75 }, { x1 - 4, 9, math.pi } } do
				local who = personOf(rng, CFrame.new(at[1], TOP, gz + at[2]) * CFrame.Angles(0, at[3], 0), col)
				who.pants = col2:Lerp(col, 0.5)
				who.pose = 0
				who.cap = col2
				standing(m, who, "near")
			end
		end)
		add("near", fx, gz, function(m)
			-- The race car on its stands, in the team's colours, nose to the lane.
			local cm = Builder.build(t[4])
			if not cm then
				return
			end
			if Builder.boxed(cm) then
				cm:Destroy()
				return
			end
			Paint.apply(cm, { color = t[2], finish = "gloss", stripe = false })
			if math.abs(cm:GetScale() - CAR_SCALE) > 1e-3 then
				cm:ScaleTo(CAR_SCALE)
			end
			for _, d in cm:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanTouch = false
					d.CanCollide = false
					d.CanQuery = false
					d.CastShadow = false
				end
			end
			cm:PivotTo(CFrame.new(fx - 1, TOP, gz) * CFrame.Angles(0, math.pi / 2, 0))
			cm.Parent = m
		end, { t[4] })
		add("fine", fx, gz, function(m)
			local back = x0 + 1.6
			-- Drawer handles on the chests, the wheel gun on its hose, the jack, the crew's arms.
			for _, dz in { -18, -12.5 } do
				for k = 0, 4 do
					part(m, Vector3.new(0.15, 0.15, 3.6), CFrame.new(back + 3.05, TOP + 0.8 + k * 0.8, gz + dz), STEEL, Enum.Material.Metal)
				end
			end
			part(m, Vector3.new(1.6, 0.8, 0.8), CFrame.new(x1 - 5, TOP + 0.4, gz - 10), Color3.fromHex("#ffb300"))
			-- (its hose lies coiled on the floor beside it)
			for k = 0, 2 do
				part(m, Vector3.new(2.6 - k * 0.5, 0.25, 0.25), CFrame.new(x1 - 6.5, TOP + 0.13, gz - 11 + k * 0.4) * CFrame.Angles(0, k * 0.5, 0), RUBBER)
			end
			part(m, Vector3.new(5, 0.6, 1.4), CFrame.new(x1 - 2.5, TOP + 0.3, gz + 11), RED)
			disc(m, 0.8, 0.4, CFrame.new(x1 - 0.4, TOP + 0.4, gz + 11), BLACK)
			local rng = Random.new(i * 131)
			for _, at in { { x1 - 9, -6, math.pi / 2 }, { x1 - 9, 6, -math.pi / 2 }, { x0 + 9, -7, math.pi * 0.75 }, { x1 - 4, 9, math.pi } } do
				local who = personOf(rng, CFrame.new(at[1], TOP, gz + at[2]) * CFrame.Angles(0, at[3], 0), Color3.fromHex(t[2]))
				who.pose = 0
				who.cap = Color3.fromHex(t[3])
				standing(m, who, "fine")
			end
		end)
	end
	-- The control tower between the two rows: three floors, a glass race control room on top with
	-- the raceway's name, and a clock.
	local tz = R.towerZ()
	add("base", fx, tz, function(m)
		local w = G.tower
		slab(m, fx, tz, 0, 1, w, x1 - x0, Color3.fromHex("#c9ced3"))
		part(m, Vector3.new(x1 - x0 - 4, 34, w - 4), CFrame.new(fx - 2, TOP + 17, tz), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
		for k = 0, 2 do
			local glass = part(m, Vector3.new(0.6, 7, w - 8), CFrame.new(x1 - 3.7, TOP + 6 + k * 10, tz), GLASS, Enum.Material.Glass)
			glass.Transparency = 0.3
			part(m, Vector3.new(1.2, 1, w - 4), CFrame.new(x1 - 3.4, TOP + 10.5 + k * 10, tz), RED)
			local backGlass = part(m, Vector3.new(0.6, 6, w - 12), CFrame.new(x0 - 0.3 + 2, TOP + 6 + k * 10, tz), GLASS:Lerp(NAVY, 0.35), Enum.Material.Glass)
			local _ = backGlass
		end
		-- Race control: a wider glass box, its roof sticking out.
		part(m, Vector3.new(x1 - x0 + 4, 1.4, w + 6), CFrame.new(fx + 1, TOP + 34.7, tz), NAVY, Enum.Material.SmoothPlastic, true)
		local rc = part(m, Vector3.new(x1 - x0, 10, w), CFrame.new(fx, TOP + 40.4, tz), GLASS, Enum.Material.Glass)
		rc.Transparency = 0.25
		part(m, Vector3.new(x1 - x0 + 6, 1.6, w + 8), CFrame.new(fx + 1, TOP + 46.2, tz), NAVY, Enum.Material.SmoothPlastic, true)
		local sign = part(m, Vector3.new(1, 9, w + 6), CFrame.new(x1 + 3.6, TOP + 52, tz), RED)
		words(sign, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Right, NAVY, nil, 16, 1500)
		local signBack = part(m, Vector3.new(1, 9, w + 6), CFrame.new(x0 - 1.6, TOP + 52, tz), RED)
		words(signBack, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Left, NAVY, nil, 16, 1500)
		for _, s in { -1, 1 } do
			part(m, Vector3.new(0.8, 6, 0.8), CFrame.new(fx + 1, TOP + 47.5 + 0, tz + s * (w / 2 + 2)), STEEL_DARK, Enum.Material.Metal)
		end
		-- The clock, toward the track.
		local clock = part(m, Vector3.new(0.6, 8, 8), CFrame.new(x1 - 1.4, TOP + 28.5, tz), WHITE, nil, false, Enum.PartType.Cylinder)
		clock.CFrame = CFrame.new(x1 - 1.4, TOP + 28.5, tz)
		part(m, Vector3.new(0.7, 3.2, 0.4), CFrame.new(x1 - 1.1, TOP + 29.6, tz), NAVY)
		part(m, Vector3.new(0.7, 0.4, 2.6), CFrame.new(x1 - 1.1, TOP + 28.5, tz + 1), NAVY)
		-- Flags on the roof.
		for k, c in { RED, WHITE, Color3.fromHex("#1e63c6") } do
			local zf = tz - 16 + k * 8
			part(m, Vector3.new(0.4, 12, 0.4), CFrame.new(x0 + 4, TOP + 53, zf), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.2, 3.6, 6), CFrame.new(x0 + 4, TOP + 57, zf + 3.2), c, Enum.Material.Fabric)
		end
		-- Stairs up the tower's back to the paddock, in a steel frame.
		for k = 0, 9 do
			part(m, Vector3.new(4, 0.6, 2), CFrame.new(x0 - 3, TOP + 1.5 + k * 1.4, tz - 12 + k * 2), STEEL_DARK, Enum.Material.Metal, true)
		end
		part(m, Vector3.new(4, 0.6, 6), CFrame.new(x0 - 3, TOP + 15.2, tz + 9), STEEL_DARK, Enum.Material.Metal, true)
	end)
	add("near", fx, tz, function(m)
		-- Race control's people and screens, the tower's mullions, the stair rail.
		local w = G.tower
		for k = -3, 3 do
			part(m, Vector3.new(0.5, 10, 0.5), CFrame.new(x1 - 0.2, TOP + 40.4, tz + k * (w / 6.6)), STEEL_DARK, Enum.Material.Metal)
		end
		part(m, Vector3.new(2, 1, w - 6), CFrame.new(x1 - 3, TOP + 36.9, tz), Color3.fromHex("#37474f"))
		for k = -2, 2 do
			lamp(part(m, Vector3.new(0.2, 2.2, 3.6), CFrame.new(x1 - 2.4, TOP + 38.6, tz + k * 9), Color3.fromHex("#4fc3f7"), Enum.Material.Neon))
		end
		local rng = Random.new(5151)
		for k = -2, 2 do
			if k ~= 0 then
				local who = personOf(rng, CFrame.new(x1 - 7, TOP + 35.4, tz + k * 9 + 2) * CFrame.Angles(0, -math.pi / 2, 0), WHITE)
				standing(m, who, "near")
			end
		end
		part(m, Vector3.new(0.3, 0.3, 21), CFrame.new(x0 - 4.8, TOP + 9.5, tz - 2) * CFrame.Angles(math.atan2(14, 20), 0, 0), STEEL, Enum.Material.Metal)
	end)
	-- The far tier: the building's and tower's bulk.
	add("far", fx, (zFirst + zLast) / 2, function(m)
		part(m, Vector3.new(x1 - x0, H + UP + 2.4, zLast - zFirst), CFrame.new(fx, TOP + (H + UP + 2.4) / 2, (zFirst + zLast) / 2), Color3.fromHex("#e3e7ea"))
		part(m, Vector3.new(x1 - x0, 48, G.tower), CFrame.new(fx, TOP + 24, tz), Color3.fromHex("#eceff1"))
		part(m, Vector3.new(1, 9, G.tower + 6), CFrame.new(x1 + 3.6, TOP + 52, tz), RED)
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The grandstands

-- Fans along a row of seats: front edge middle at `base` (facing the way they look), `len` long.
local function rowOf(base: CFrame, len: number, seed: number, every: number): { Person }
	local rng = Random.new(seed)
	local out = {}
	local x = -len / 2 + 1.6
	while x < len / 2 - 1 do
		if rng:NextNumber() < 0.78 then
			table.insert(out, personOf(rng, base * CFrame.new(x + rng:NextNumber(-0.25, 0.25), 0, 0)))
		end
		x += every
	end
	return out
end

-- The main grandstand along the main straight: eight rows of blue seats on concrete steps, in
-- three blocks with stairs between, under a cantilevered roof on steel trusses with the
-- raceway's name along its front; a big screen on its roof. A catch fence in front of it, and its
-- back is the stadium's face on the main avenue.
local function grandstand()
	local GS = R.GRANDSTAND
	local ROWS, STEP_D, STEP_H = 8, 5, 2.6
	local front = GS.x0 -- facing -x (the track)
	local blocks = 3
	local gap = 8
	local total = GS.z1 - GS.z0
	local blockLen = (total - (blocks - 1) * gap) / blocks
	local backX = front + ROWS * STEP_D
	local backH = 4 + ROWS * STEP_H + 16
	local roofY = TOP + backH + 1
	for b = 0, blocks - 1 do
		local za = GS.z0 + b * (blockLen + gap)
		local zb = za + blockLen
		-- Each block in two halves (at most ~110 studs a piece, a cell each).
		for half = 0, 1 do
			local z0 = za + blockLen * half / 2
			local z1 = za + blockLen * (half + 1) / 2
			local zm = (z0 + z1) / 2
			local len = z1 - z0
			add("base", front + 20, zm, function(m)
				-- Front wall, with an advertising band.
				part(m, Vector3.new(1.2, 4, len), CFrame.new(front - 0.6, TOP + 2, zm), CONCRETE, Enum.Material.Concrete, true)
				local bandP = part(m, Vector3.new(0.3, 2.4, len - 2), CFrame.new(front - 1.3, TOP + 2.2, zm), RED)
				words(bandP, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Left, nil, family("Bangers"), 10, 400)
				for r = 0, ROWS - 1 do
					local h = 4 + r * STEP_H
					local x = front + r * STEP_D + STEP_D / 2
					part(m, Vector3.new(STEP_D, h, len), CFrame.new(x, TOP + h / 2, zm), CONCRETE, Enum.Material.Concrete, true)
					-- The seats: a blue bench along the step, its back.
					part(m, Vector3.new(2.2, 0.9, len - 1), CFrame.new(x + 0.6, TOP + h + 0.45, zm), SEAT)
					part(m, Vector3.new(0.5, 1.6, len - 1), CFrame.new(x + 1.9, TOP + h + 0.8, zm), SEAT:Lerp(NAVY, 0.25))
				end
				-- The back wall (the stadium's face on the avenue) and the roof over it all.
				part(m, Vector3.new(1.4, backH, len), CFrame.new(backX + 0.7, TOP + backH / 2, zm), Color3.fromHex("#2c3e5c"), Enum.Material.SmoothPlastic, true)
				part(m, Vector3.new(ROWS * STEP_D + 14, 1.6, len + 0.2), CFrame.new(front + (ROWS * STEP_D) / 2, roofY, zm) * CFrame.Angles(0, 0, math.rad(-5)), Color3.fromHex("#eceff1"), Enum.Material.Metal)
				-- Columns at the back carrying it.
				local n = math.max(1, math.floor(len / 24))
				for k = 0, n do
					local zc = z0 + len * k / n
					part(m, Vector3.new(1.4, backH + 1, 1.4), CFrame.new(backX + 2, TOP + (backH + 1) / 2, zc), STEEL_DARK, Enum.Material.Metal, true)
				end
				-- The roof's front fascia.
				local fascia = part(m, Vector3.new(0.6, 3.6, len), CFrame.new(front - 7.6, roofY - 0.4, zm), NAVY)
				words(fascia, if half == 0 then "🏁 CARTOPIA RACEWAY" else "GRANDSTAND " .. string.char(65 + b), WHITE, Enum.NormalId.Left, nil, family("LuckiestGuy"), 8, 900)
				-- The back's face on the avenue: the raceway's name in big letters, every block.
				local face = part(m, Vector3.new(0.4, 12, len - 12), CFrame.new(backX + 1.65, TOP + backH - 12, zm), RED)
				words(face, if half == 0 then "CARTOPIA" else "RACEWAY", WHITE, Enum.NormalId.Right, NAVY, nil, 10, 1500)
			end)
			add("near", front + 20, zm, function(m)
				for r = 0, ROWS - 1 do
					local h = 4 + r * STEP_H
					local x = front + r * STEP_D + STEP_D / 2
					for _, p in rowOf(CFrame.new(x + 0.6, TOP + h + 0.9, zm) * CFrame.Angles(0, math.pi / 2, 0), len - 2, math.floor(zm) * 13 + b * 7 + r, 3.3) do
						seatedNear(m, p)
					end
				end
				-- Roof trusses: a strut from each column out under the roof, lights under it.
				local n = math.max(1, math.floor(len / 24))
				for k = 0, n do
					local zc = z0 + len * k / n
					part(m, Vector3.new(0.6, 0.6, ROWS * STEP_D + 8), CFrame.new(front + ROWS * STEP_D / 2 - 2, roofY - 1.6, zc) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-5), 0, 0), STEEL, Enum.Material.Metal)
					part(m, Vector3.new(0.5, 0.5, 18), CFrame.new(backX - 6, roofY - 6, zc) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-28), 0, 0), STEEL, Enum.Material.Metal)
				end
				for k = 0, math.floor(len / 12) - 1 do
					lamp(part(m, Vector3.new(1.2, 0.3, 4), CFrame.new(front + 14, roofY - 1.6, z0 + 6 + k * 12), Color3.fromHex("#fff6d8"), Enum.Material.SmoothPlastic))
				end
				-- The catch fence in front of it, on its front wall.
				catchFence(m, Vector3.new(front - 2.2, TOP + 4, z0), Vector3.new(front - 2.2, TOP + 4, z1), 9, "near", 1)
			end)
			add("fine", front + 20, zm, function(m)
				for r = 0, ROWS - 1 do
					local h = 4 + r * STEP_H
					local x = front + r * STEP_D + STEP_D / 2
					for _, p in rowOf(CFrame.new(x + 0.6, TOP + h + 0.9, zm) * CFrame.Angles(0, math.pi / 2, 0), len - 2, math.floor(zm) * 13 + b * 7 + r, 3.3) do
						upperFine(m, p, p.cf * CFrame.new(0, 1.75, 0.25))
					end
				end
				catchFence(m, Vector3.new(front - 2.2, TOP + 4, z0), Vector3.new(front - 2.2, TOP + 4, z1), 9, "fine", 1)
			end)
		end
		-- Stairs between the blocks.
		if b < blocks - 1 then
			local zs = zb + gap / 2
			add("base", front + 20, zs, function(m)
				for r = 0, ROWS * 2 - 1 do
					local h = 1.3 * (r + 1)
					part(m, Vector3.new(STEP_D / 2, h, gap), CFrame.new(front + r * STEP_D / 2 + STEP_D / 4, TOP + h / 2, zs), CONCRETE_DARK, Enum.Material.Concrete, true)
				end
				for _, s in { -1, 1 } do
					part(m, Vector3.new(ROWS * STEP_D, 0.3, 0.3), CFrame.new(front + ROWS * STEP_D / 2, TOP + 4 + ROWS * STEP_H / 2 + 3, zs + s * (gap / 2 - 0.4)) * CFrame.Angles(0, 0, math.atan2(ROWS * STEP_H, ROWS * STEP_D)), STEEL, Enum.Material.Metal)
				end
			end)
		end
	end
	-- Side walls at the ends.
	for _, zEnd in { GS.z0, GS.z1 } do
		add("base", front + 20, zEnd, function(m)
			local d = ROWS * STEP_D
			local h = backH
			part(m, Vector3.new(d, h, 1.4), CFrame.new(front + d / 2, TOP + h / 2, zEnd), CONCRETE, Enum.Material.Concrete, true)
			local out = if zEnd == GS.z0 then -1 else 1
			part(m, Vector3.new(d + 0.4, 4, 1.8), CFrame.new(front + d / 2, TOP + 2, zEnd), NAVY)
			part(m, Vector3.new(d + 0.4, 3, 1.8), CFrame.new(front + d / 2, TOP + h - 1.5, zEnd), RED)
			local sign = part(m, Vector3.new(d - 8, 9, 0.4), CFrame.new(front + d / 2, TOP + h * 0.55, zEnd + out * 0.9), RED)
			words(sign, R.NAME, WHITE, if out < 0 then Enum.NormalId.Front else Enum.NormalId.Back, NAVY, nil, 12, 900)
		end)
	end
	-- The big screen on a frame by the grandstand's middle, facing the track: the server writes
	-- the Best Lap board on it (server/Raceway). Here only its frame and legs.
	local zc = (GS.z0 + GS.z1) / 2
	add("base", front, zc, function(m)
		for _, s in { -1, 1 } do
			part(m, Vector3.new(1.6, 18, 1.6), CFrame.new(backX + 3, TOP + backH + 9, zc + s * 22), STEEL_DARK, Enum.Material.Metal)
		end
		part(m, Vector3.new(1.2, 1.2, 46), CFrame.new(backX + 3, TOP + backH + 4, zc), STEEL_DARK, Enum.Material.Metal)
	end)
	add("far", front + 20, zc, function(m)
		part(m, Vector3.new(ROWS * STEP_D + 14, 1.6, total), CFrame.new(front + (ROWS * STEP_D) / 2, roofY, zc) * CFrame.Angles(0, 0, math.rad(-5)), Color3.fromHex("#eceff1"))
		part(m, Vector3.new(1.4, backH, total), CFrame.new(backX + 0.7, TOP + backH / 2, zc), Color3.fromHex("#2c3e5c"))
		part(m, Vector3.new(ROWS * STEP_D, 4 + ROWS * STEP_H, total), CFrame.new(front + ROWS * STEP_D / 2, TOP + (4 + ROWS * STEP_H) / 2, zc), SEAT)
	end)
end

-- A smaller stand round a corner: three rows of seats on concrete steps, side walls, a striped
-- canopy on steel legs with the raceway's name along its front, full of fans. `at` the middle of
-- its front edge, facing (fx, fz), w wide.
local function smallStand(i: number, at: Vector3, fxz: Vector3, w: number)
	local cf = CFrame.lookAt(at, at + fxz)
	local D, Hs = 6, 3.2
	local back = 3 * D
	local wallH = 1.6 + 3 * Hs + 6
	add("mid", at.X, at.Z, function(m)
		part(m, Vector3.new(w + 2, 1.6, 3), cf * CFrame.new(0, 0.8, -1.5), CONCRETE, Enum.Material.Concrete, true)
		for r = 0, 2 do
			local h = 1.6 + (r + 1) * Hs
			local z = r * D + D / 2
			part(m, Vector3.new(w, h, D), cf * CFrame.new(0, h / 2, z), CONCRETE, Enum.Material.Concrete, true)
			part(m, Vector3.new(w - 1, 0.9, 2.2), cf * CFrame.new(0, h + 0.45, z + 1.2), SEAT)
			part(m, Vector3.new(w - 1, 1.4, 0.5), cf * CFrame.new(0, h + 0.7, z + 2.5), SEAT:Lerp(NAVY, 0.25))
		end
		part(m, Vector3.new(w, wallH, 1), cf * CFrame.new(0, wallH / 2, back + 0.5), Color3.fromHex("#2c3e5c"), nil, true)
		for _, side in { -1, 1 } do
			part(m, Vector3.new(1, wallH, back + 1), cf * CFrame.new(side * (w / 2 + 0.5), wallH / 2, back / 2), Color3.fromHex("#2c3e5c"), nil, true)
			part(m, Vector3.new(0.9, 22, 0.9), cf * CFrame.new(side * (w / 2 - 1), 11, -0.8), STEEL_DARK, Enum.Material.Metal)
		end
		local stripes = math.max(4, math.floor(w / 8))
		for k = 0, stripes - 1 do
			local x = -w / 2 - 2 + (w + 4) * (k + 0.5) / stripes
			part(m, Vector3.new((w + 4) / stripes, 0.8, back + 5), cf * CFrame.new(x, 22.5, back / 2 - 1) * CFrame.Angles(math.rad(-8), 0, 0), if k % 2 == 0 then RED else WHITE)
		end
		local fascia = part(m, Vector3.new(w + 4, 3, 0.6), cf * CFrame.new(0, 21.2, -3.6), NAVY)
		words(fascia, `🏁  {string.upper(R.NAME)}  🏁`, WHITE, Enum.NormalId.Front, nil, family("Bangers"), 12, 600)
	end)
	add("near", at.X, at.Z, function(m)
		for r = 0, 2 do
			local h = 1.6 + (r + 1) * Hs
			local z = r * D + D / 2
			for _, p in rowOf(cf * CFrame.new(0, h + 0.9, z + 0.8) * CFrame.Angles(0, math.pi, 0), w - 2, i * 71 + r, 3.2) do
				seatedNear(m, p)
			end
		end
		-- Its catch fence along the front.
		catchFence(m, (cf * CFrame.new(-w / 2, 0, -2.8)).Position, (cf * CFrame.new(w / 2, 0, -2.8)).Position, 9, "near", 1)
		-- Struts under the canopy.
		for _, x in { -w / 4, w / 4 } do
			part(m, Vector3.new(0.6, 0.6, back + 4), cf * CFrame.new(x, 21.6, back / 2 - 1) * CFrame.Angles(math.rad(-8), 0, 0), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.7, 22, 0.7), cf * CFrame.new(x, 11, back - 0.5), STEEL_DARK, Enum.Material.Metal)
		end
	end)
	add("fine", at.X, at.Z, function(m)
		for r = 0, 2 do
			local h = 1.6 + (r + 1) * Hs
			local z = r * D + D / 2
			for _, p in rowOf(cf * CFrame.new(0, h + 0.9, z + 0.8) * CFrame.Angles(0, math.pi, 0), w - 2, i * 71 + r, 3.2) do
				upperFine(m, p, p.cf * CFrame.new(0, 1.75, 0.25))
			end
		end
	end)
end

local function stands()
	for i, s in R.STANDS do
		smallStand(i, Vector3.new(s.x, TOP, s.z), Vector3.new(s.fx, 0, s.fz), s.w)
	end
end

-- ---------------------------------------------------------------------------------------------
-- Round the lap: barriers, tyre walls, sponsor boards, braking boards, corner numbers, marshal
-- posts, floodlight towers

local function tyreWall(m: Instance, a: Vector3, b: Vector3, k: number)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + (b - a))
	-- The belt over the front (red and white panels) and the tyres stacked behind it.
	part(m, Vector3.new(0.5, 3.8, len), cf * CFrame.new(0, 1.9, 0), if k % 2 == 0 then RED else WHITE, nil, true)
	part(m, Vector3.new(3.6, 3.4, len), cf * CFrame.new(2, 1.7, 0), TYRE, nil, true)
	local tyres = math.max(1, math.floor(len / 3.6))
	for q = 0, tyres - 1 do
		local f = (q + 0.5) / tyres - 0.5
		disc(m, 3.4, 1.4, cf * CFrame.new(2, 4.1, f * len) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#222222"))
	end
	-- The belt's straps.
	for q = 0, tyres - 1 do
		local f = (q + 0.5) / tyres - 0.5
		part(m, Vector3.new(0.6, 3.9, 0.4), cf * CFrame.new(-0.05, 1.95, f * len), STEEL_DARK)
	end
end

local function marshal(m: Instance, at: Vector3, face: Vector3, n: number)
	local cf = CFrame.lookAt(at, at + face)
	part(m, Vector3.new(8, 1, 7), cf * CFrame.new(0, 0.5, 0), CONCRETE, Enum.Material.Concrete, true)
	part(m, Vector3.new(7, 6, 6), cf * CFrame.new(0, 4, 0.5), ORANGE, nil, true)
	local win = part(m, Vector3.new(5.6, 2.4, 0.3), cf * CFrame.new(0, 5, -2.6), GLASS, Enum.Material.Glass)
	win.Transparency = 0.3
	part(m, Vector3.new(8.4, 0.6, 7.4), cf * CFrame.new(0, 7.3, 0.3), WHITE, nil, true)
	local num = part(m, Vector3.new(4, 1.6, 0.2), cf * CFrame.new(0, 6.2, -2.8), WHITE)
	words(num, `POST {n}`, NAVY, Enum.NormalId.Front, nil, family("Oswald", Enum.FontWeight.Bold), 20, 200)
	part(m, Vector3.new(0.3, 9, 0.3), cf * CFrame.new(4.2, 4.5, -2.5), STEEL_DARK, Enum.Material.Metal)
	part(m, Vector3.new(0.1, 2, 3), cf * CFrame.new(4.2, 8, -1), Color3.fromHex("#ffd400"), Enum.Material.Fabric)
	-- The marshal in orange, a fire extinguisher by the door.
	local who = personOf(Random.new(n * 17), cf * CFrame.new(-2, 1, -4.6), ORANGE)
	who.pose = if n % 2 == 0 then 2 else 0
	who.flag = Color3.fromHex("#ffd400")
	who.cap = WHITE
	standing(m, who, "near")
	standing(m, who, "fine")
	post(m, 0.9, 2, cf * CFrame.new(3, 2, -3.4), RED)
	-- The corner's number, on a board by the post.
	local board = part(m, Vector3.new(4.4, 4.4, 0.4), cf * CFrame.new(5.6, 9.4, -2.5), NAVY)
	words(board, `T{n}`, WHITE, Enum.NormalId.Front, nil, nil, 24, 600)
	part(m, Vector3.new(0.5, 7.2, 0.5), cf * CFrame.new(5.6, 3.6, -2.4), STEEL_DARK, Enum.Material.Metal)
end

-- A floodlight tower: a steel lattice mast on a concrete foot, a platform with a rail near the
-- top, and a bank of lamps in two rows, tipped toward the track (face). Mid: the mast's legs, the
-- bank and the platform; near: the lattice's braces, the ladder and the rail.
local function floodlight(m: Instance, at: Vector3, face: Vector3, tier: string, H: number?)
	local h = H or 56
	local cf = CFrame.lookAt(at, at + face)
	local w = 3.2 -- the mast's width at the foot
	local top = 1.6 -- and at the top
	local function leg(sx: number, sz: number): (Vector3, Vector3)
		local a = (cf * CFrame.new(sx * w / 2, 1.2, sz * w / 2)).Position
		local b = (cf * CFrame.new(sx * top / 2, h, sz * top / 2)).Position
		return a, b
	end
	if tier == "mid" then
		part(m, Vector3.new(w + 2.4, 1.2, w + 2.4), cf * CFrame.new(0, 0.6, 0), CONCRETE, Enum.Material.Concrete, true)
		for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			local a, b = leg(c[1], c[2])
			local mid = (a + b) / 2
			part(m, Vector3.new(0.5, 0.5, (b - a).Magnitude), CFrame.lookAt(mid, b), STEEL, Enum.Material.Metal)
		end
		-- The platform, and the lamp bank over it on its frame.
		part(m, Vector3.new(10, 0.5, 4.6), cf * CFrame.new(0, h, 0.6), STEEL_DARK, Enum.Material.DiamondPlate)
		part(m, Vector3.new(14, 7.2, 0.8), cf * CFrame.new(0, h + 5.2, -0.6) * CFrame.Angles(math.rad(-18), 0, 0), STEEL_DARK, Enum.Material.Metal)
		for row = 0, 1 do
			for k = -2, 2 do
				lamp(part(m, Vector3.new(2.2, 2.2, 0.5), cf * CFrame.new(0, h + 5.2, -0.6) * CFrame.Angles(math.rad(-18), 0, 0) * CFrame.new(k * 2.6, (row - 0.5) * 3.2, -0.6), Color3.fromHex("#fff6d8")))
			end
		end
	else
		-- Braces up each face, every 5 studs, criss-crossing.
		local n = math.floor((h - 2) / 5)
		for _, f in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			for k = 0, n - 1 do
				local t0, t1 = k / n, (k + 1) / n
				local function at(t: number, s: number): Vector3
					local half = (w + (top - w) * t) / 2
					local local_ = if f[1] ~= 0 then Vector3.new(f[1] * half, 1.2 + (h - 1.2) * t, s * half) else Vector3.new(s * half, 1.2 + (h - 1.2) * t, f[2] * half)
					return (cf * CFrame.new(local_)).Position
				end
				local s0 = if k % 2 == 0 then -1 else 1
				local a, b = at(t0, s0), at(t1, -s0)
				local mid = (a + b) / 2
				part(m, Vector3.new(0.22, 0.22, (b - a).Magnitude), CFrame.lookAt(mid, b), STEEL, Enum.Material.Metal)
				local c0, c1 = at(t1, -1), at(t1, 1)
				part(m, Vector3.new(0.22, 0.22, (c1 - c0).Magnitude), CFrame.lookAt((c0 + c1) / 2, c1), STEEL, Enum.Material.Metal)
			end
		end
		-- The platform's rail, the lamps' backs, a cable down.
		for _, x in { -5, 5 } do
			part(m, Vector3.new(0.25, 3, 0.25), cf * CFrame.new(x, h + 1.5, 2.8), STEEL_DARK, Enum.Material.Metal)
		end
		part(m, Vector3.new(10, 0.25, 0.25), cf * CFrame.new(0, h + 3, 2.8), STEEL_DARK, Enum.Material.Metal)
		part(m, Vector3.new(0.4, h - 2, 0.4), cf * CFrame.new(0.6, h / 2, 0.6), BLACK)
	end
end

-- A braking board by the track before a big stop: "3", "2", "1" stripes on a white board.
local function brakeBoard(m: Instance, at: Vector3, face: Vector3, n: number)
	local cf = CFrame.lookAt(at, at + face)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.5, 7, 0.5), cf * CFrame.new(s * 2.2, 3.5, 0.3), STEEL_DARK, Enum.Material.Metal)
	end
	part(m, Vector3.new(6, 6, 0.4), cf * CFrame.new(0, 7, 0), WHITE)
	for k = 1, n do
		part(m, Vector3.new(5.2, 0.8, 0.2), cf * CFrame.new(0, 4.8 + k * 1.3, -0.25), Color3.fromHex("#1e63c6"))
	end
end

local function roundTheLap()
	local rail, board = TrialScenery.kit.rail, TrialScenery.kit.board
	local P = R.PIT
	local ground = TOP - 0.2
	local L = R.LENGTH
	-- Every ~12 studs along the lap, each side: a barrier piece (armco where it's straight or on
	-- the inside of a bend, a tyre wall out past the gravel on the outside of one).
	local STEP = 12
	local n = math.ceil(L / STEP)
	local runs: { [number]: { any } } = { [-1] = {}, [1] = {} }
	local gs = R.GRANDSTAND
	for i = 0, n - 1 do
		local s0, s1 = L * i / n, L * (i + 1) / n
		for _, side in { -1, 1 } do
			local trap = R.trap((s0 + s1) / 2, side)
			local off = if trap then R.BARRIER else R.BARRIER_STRAIGHT
			local x0, z0, dx0, dz0 = R.at(s0)
			local x1, z1, dx1, dz1 = R.at(s1)
			local ax, az = x0 + -dz0 * side * off, z0 + dx0 * side * off
			local bx, bz = x1 + -dz1 * side * off, z1 + dx1 * side * off
			local mx, mz = (ax + bx) / 2, (az + bz) / 2
			-- Gaps: the pit lane (right of the main straight), the gate in from the city, the
			-- grandstand's front (its own catch fence stands there).
			local skip = false
			if side > 0 and math.abs(mx - R.START.x) < 60 and mz > P.z0 - 30 and mz < P.z1 + 30 then
				skip = true
			end
			if math.abs(mx - R.GATE.x) < R.GATE.w / 2 + 4 and mz < 4900 then
				skip = true
			end
			if side < 0 and mx > gs.x0 - 20 and mz > gs.z0 - 4 and mz < gs.z1 + 4 then
				skip = true
			end
			table.insert(runs[side], { a = Vector3.new(ax, ground, az), b = Vector3.new(bx, ground, bz), trap = trap, skip = skip, i = i, s = (s0 + s1) / 2 })
		end
	end
	for _, side in { -1, 1 } do
		local list = runs[side]
		for k, r in list do
			if r.skip then
				continue
			end
			local prev = list[(k - 2) % #list + 1]
			add("near", (r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, function(m)
				if r.trap then
					tyreWall(m, r.a, r.b, r.i)
				else
					rail(m, r.a, r.b)
				end
				-- Where a tyre wall meets a rail (or a gap starts), a stack of tyres closes it off.
				if prev.trap ~= r.trap or prev.skip then
					TrialScenery.kit.tyres(m, r.a, if side > 0 then RED else WHITE)
				end
			end)
			-- Catch fencing over the barriers where people stand near: by the stands.
			local near = false
			for _, a in R.AREAS do
				if R.boxDistance((r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, a) < 70 then
					near = true
				end
			end
			if near then
				local lift = if r.trap then 5.6 else 2.8
				local inward = -side
				local a2 = r.a + Vector3.new(0, lift, 0)
				local b2 = r.b + Vector3.new(0, lift, 0)
				add("near", (r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, function(m)
					catchFence(m, a2, b2, 9, "near", inward)
				end)
				add("fine", (r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, function(m)
					catchFence(m, a2, b2, 9, "fine", inward)
				end)
			end
		end
	end
	-- Sponsor boards behind the barriers, every ~140 studs, turned to the cars coming; marshal
	-- posts out past the tyre walls at each bend; floodlights round the outside.
	local rng = Random.new(77)
	local s = 40
	while s < L - 20 do
		local x, z, dx, dz = R.at(s)
		for _, side in { -1, 1 } do
			local trap = R.trap(s, side)
			local off = (if trap then R.BARRIER else R.BARRIER_STRAIGHT) + 8
			local bx, bz = x + -dz * side * off, z + dx * side * off
			local d = R.nearest(bx, bz)
			local onStand = bx > gs.x0 - 12 and bz > gs.z0 - 10 and bz < gs.z1 + 10
			local inPits = side > 0 and math.abs(bx - R.START.x) < 90 and bz > R.PIT.z0 - 40 and bz < R.PIT.z1 + 40
			if d > off - 4 and not onStand and not inPits and R.inArena(bx, bz, 8) and rng:NextNumber() < 0.8 then
				local seed = rng:NextInteger(1, 1e6)
				add("near", bx, bz, function(m)
					-- Turned toward the cars coming: back along the lap and in toward it.
					board(m, Vector3.new(bx, ground, bz), Vector3.new(-dx * 0.7 + dz * side * 0.7, 0, -dz * 0.7 - dx * side * 0.7), Random.new(seed))
				end)
			end
		end
		s += 140
	end
	local post_ = 0
	for _, p in R.PIECES do
		if p.kind ~= "arc" then
			continue
		end
		post_ += 1
		local num = post_
		local a = p.a0 + p.da * 0.5
		local out = p.r + R.BARRIER + 14
		local x, z = p.cx + math.cos(a) * out, p.cz + math.sin(a) * out
		local d = R.nearest(x, z)
		if d > R.BARRIER + 6 and R.inArena(x, z, 8) then
			add("near", x, z, function(m)
				marshal(m, Vector3.new(x, ground, z), Vector3.new(-math.cos(a), 0, -math.sin(a)), num)
			end)
		end
		-- Braking boards before the bigger stops (the hairpin, turn 1, turn 3): 150, 100, 50 short
		-- of the bend, on the outside.
		if p.r <= 70 or p.r >= 150 then
			local start = (p.s0 - R.START_S) % L
			for k, back in { 50, 100, 150 } do
				local bs = (start - back) % L
				local bx0, bz0, bdx, bdz = R.at(bs)
				local side = -p.turn
				local off = R.BARRIER_STRAIGHT + 5
				local px, pz = bx0 + -bdz * side * off, bz0 + bdx * side * off
				if R.nearest(px, pz) > R.BARRIER_STRAIGHT and R.inArena(px, pz, 6) then
					add("near", px, pz, function(m)
						brakeBoard(m, Vector3.new(px, ground, pz), Vector3.new(-bdx, 0, -bdz), k)
					end)
				end
			end
		end
	end
	local fs = 100
	while fs < L do
		local x, z, dx, dz = R.at(fs)
		for _, side in { -1, 1 } do
			local trap = R.trap(fs, side)
			local off = (if trap then R.BARRIER else R.BARRIER_STRAIGHT) + 22
			local fx, fz = x + -dz * side * off, z + dx * side * off
			local d = R.nearest(fx, fz)
			local blocked = (fx > gs.x0 - 20 and fz > gs.z0 - 20 and fz < gs.z1 + 20)
				or (side > 0 and math.abs(fx - R.START.x) < 120 and fz > R.PIT.z0 - 40 and fz < R.PIT.z1 + 40)
				or R.distance(fx, fz) <= 0 and R.material(fx, fz) == "Pavement"
			if d > off - 6 and not blocked and R.inArena(fx, fz, 10) and (math.floor(fs / 100) + side) % 3 == 0 then
				local face = Vector3.new(dz * side, 0, -dx * side)
				add("mid", fx, fz, function(m)
					floodlight(m, Vector3.new(fx, ground, fz), face, "mid")
				end)
				add("near", fx, fz, function(m)
					floodlight(m, Vector3.new(fx, ground, fz), face, "near")
				end)
			end
		end
		fs += 260
	end
end

-- ---------------------------------------------------------------------------------------------
-- The footbridge over the back straight

local function bridge()
	local s = R.BRIDGE_S
	local x, z, dx, dz = R.at(s)
	local rx, rz = -dz, dx
	add("base", x, z, function(m)
		local span = (R.BARRIER_STRAIGHT + 6) * 2
		local H = 22
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x + rx, TOP, z + rz))
		-- Towers either side, a deck across with railings, and a sponsor's name on both faces.
		for _, e in { -1, 1 } do
			local t = cf * CFrame.new(0, 0, e * span / 2)
			part(m, Vector3.new(10, H + 8, 8), t * CFrame.new(0, (H + 8) / 2, 0), CONCRETE, Enum.Material.Concrete, true)
			part(m, Vector3.new(10.6, 1.2, 8.6), t * CFrame.new(0, H + 8.6, 0), RED)
			-- Stairs down the tower's outside.
			for k = 0, 10 do
				local y = H - k * 2
				part(m, Vector3.new(4, 1, 2.2), t * CFrame.new(-7, y, e * (k * 2 - 8)), CONCRETE_DARK, Enum.Material.Concrete, true)
			end
		end
		local deck = part(m, Vector3.new(10, 3, span), cf * CFrame.new(0, H + 1.5, 0), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
		deck.Name = "Deck"
		for _, e in { -1, 1 } do
			local face = part(m, Vector3.new(0.4, 6, span - 10), cf * CFrame.new(e * 5.2, H + 3.6, 0), NAVY)
			words(face, "🏁 ZOOMBERRY BRIDGE 🍓", Color3.fromHex("#ff4d8d"), if e < 0 then Enum.NormalId.Left else Enum.NormalId.Right, WHITE, family("Bangers"), 10, 900)
			part(m, Vector3.new(0.3, 0.3, span), cf * CFrame.new(e * 4.6, H + 7.2, 0), STEEL, Enum.Material.Metal)
		end
		part(m, Vector3.new(10.6, 0.8, span + 1), cf * CFrame.new(0, H + 7.7, 0), RED)
	end)
	add("near", x, z, function(m)
		local span = (R.BARRIER_STRAIGHT + 6) * 2
		local H = 22
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x + rx, TOP, z + rz))
		-- Fans crossing and leaning on the rail.
		local rng = Random.new(808)
		for k = -4, 4 do
			if rng:NextNumber() < 0.6 then
				local who = personOf(rng, cf * CFrame.new((if k % 2 == 0 then -1 else 1) * 3.4, H + 3, k * 5) * CFrame.Angles(0, (if k % 2 == 0 then 1 else -1) * math.pi / 2, 0))
				standing(m, who, "near")
			end
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The stadium: the city's sidewalk round it, its wall (concrete piers, sponsor panels between,
-- the raceway's name along the top), a mast at each corner, and the gate in at the far end.

local function stadium()
	local I = R.INSIDE
	local SW = R.SIDEWALK
	local WALL = R.WALL
	local H = 18
	-- The street middles round it (track space).
	local ox0, ox1, oz0, oz1 = I.x0 - SW - WALL, I.x1 + SW + WALL, I.z0 - SW - WALL, I.z1 + SW + WALL
	local curbTop = TOP -- (the city's sidewalk top: 0.4 over its streets)
	-- The four sides: { from, to (along the side), the side's fixed coordinate (wall's inner
	-- face), outward (+1/-1), along x? }.
	local sides = {
		{ I.x0, I.x1, I.z0, -1, true },
		{ I.x0, I.x1, I.z1, 1, true },
		{ I.z0, I.z1, I.x0, -1, false },
		{ I.z0, I.z1, I.x1, 1, false },
	}
	local function at(alongX: boolean, a: number, c: number): (number, number)
		if alongX then
			return a, c
		end
		return c, a
	end
	local gate = R.GATE
	for si, sd in sides do
		local a0, a1, c, out, alongX = sd[1], sd[2], sd[3], sd[4], sd[5]
		-- The sidewalk's strips (granite kerb, bricks, paving), from the street out to the wall,
		-- running the side's whole length past the corners to the cross streets' kerbs.
		local ea0, ea1 = a0 - WALL - SW + 14, a1 + WALL + SW - 14
		local strips = { { 14, 15.2, "#b8b4ac", Enum.Material.Granite }, { 15.2, 21.5, "#9c5c46", Enum.Material.Brick }, { 21.5, SW, "#c6c1b8", Enum.Material.Pavement } }
		if WINTER then
			strips = { { 14, 15.2, "#c2c5c7", Enum.Material.Granite }, { 15.2, 21.5, "#8e6a60", Enum.Material.Brick }, { 21.5, SW, "#b7bbbe", Enum.Material.Pavement } }
		end
		local pieces = math.ceil((ea1 - ea0) / 180)
		local streetC = c + out * (WALL + SW)
		for q = 0, pieces - 1 do
			local qa, qb = ea0 + (ea1 - ea0) * q / pieces, ea0 + (ea1 - ea0) * (q + 1) / pieces
			local qm = (qa + qb) / 2
			local wx, wz = at(alongX, qm, c)
			add("base", wx, wz, function(m)
				for _, st in strips do
					local mid = streetC - out * (st[1] + st[2]) / 2
					local w = st[2] - st[1]
					local x, z = at(alongX, qm, mid)
					local size = if alongX then Vector3.new(qb - qa, 0.4, w) else Vector3.new(w, 0.4, qb - qa)
					part(m, size, CFrame.new(x, curbTop - 0.2, z), Color3.fromHex(st[3]), st[4], true)
				end
				-- The wall: plinth, concrete, a red band and coping along its top; open at the gate.
				local function wallRun(ra: number, rb: number)
					if rb - ra < 0.5 then
						return
					end
					local rm = (ra + rb) / 2
					local x, z = at(alongX, rm, c + out * WALL / 2)
					local size = function(w: number, h: number, t: number): Vector3
						return if alongX then Vector3.new(w, h, t) else Vector3.new(t, h, w)
					end
					part(m, size(rb - ra, H, WALL), CFrame.new(x, TOP + H / 2, z), CONCRETE, Enum.Material.Concrete, true)
					local ox, oz = at(alongX, rm, c + out * (WALL + 0.3))
					part(m, size(rb - ra, 2, 0.6), CFrame.new(ox, TOP + 1, oz), NAVY)
					part(m, size(rb - ra, 2.6, 0.6), CFrame.new(ox, TOP + H - 2.2, oz), RED)
					part(m, size(rb - ra + 0.6, 0.8, WALL + 1.2), CFrame.new(x, TOP + H + 0.4, z), CONCRETE_DARK, Enum.Material.Concrete)
				end
				local ga, gb = math.huge, -math.huge
				if si == 1 then
					ga, gb = gate.x - gate.w / 2, gate.x + gate.w / 2
				end
				local ra, rb = math.max(qa, a0 - WALL), math.min(qb, a1 + WALL)
				if gb < ra or ga > rb then
					wallRun(ra, rb)
				else
					wallRun(ra, math.min(rb, ga))
					wallRun(math.max(ra, gb), rb)
				end
			end)
		end
		-- Piers along the outside every 40 studs, sponsor panels between them, the raceway's name
		-- along the top every other bay (near); floodlit from below at night.
		local bays = math.floor((a1 - a0) / 40)
		for k = 0, bays - 1 do
			local ba, bb = a0 + (a1 - a0) * k / bays, a0 + (a1 - a0) * (k + 1) / bays
			local bm = (ba + bb) / 2
			local inGate = si == 1 and bm > gate.x - gate.w / 2 - 22 and bm < gate.x + gate.w / 2 + 22
			if inGate then
				continue
			end
			local px, pz = at(alongX, ba, c + out * (WALL + 0.9))
			local mx, mz = at(alongX, bm, c + out * (WALL + 0.35))
			local seed = si * 100 + k
			add("near", mx, mz, function(m)
				local pier = if alongX then Vector3.new(2.4, H + 1.6, 1.8) else Vector3.new(1.8, H + 1.6, 2.4)
				part(m, pier, CFrame.new(px, TOP + (H + 1.6) / 2, pz), CONCRETE_DARK, Enum.Material.Concrete, true)
				local panel = part(m, if alongX then Vector3.new(bb - ba - 6, 6.4, 0.3) else Vector3.new(0.3, 6.4, bb - ba - 6), CFrame.new(mx, TOP + 6.6, mz), WHITE)
				local face = if alongX then (if out > 0 then Enum.NormalId.Back else Enum.NormalId.Front) else (if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
				logo(panel, seed, face, 420)
				if k % 2 == 0 then
					local name = part(m, if alongX then Vector3.new(bb - ba - 4, 2.4, 0.2) else Vector3.new(0.2, 2.4, bb - ba - 4), CFrame.new(mx, TOP + H - 2.2, mz) + (if alongX then Vector3.new(0, 0, out * 0.2) else Vector3.new(out * 0.2, 0, 0)), RED)
					words(name, "CARTOPIA RACEWAY", WHITE, face, nil, family("Bangers"), 14, 600)
				end
				-- An uplight at the pier's foot.
				local lx, lz = at(alongX, ba, c + out * (WALL + 2.4))
				lamp(part(m, Vector3.new(1, 0.6, 1), CFrame.new(lx, TOP + 0.3, lz), Color3.fromHex("#fff6d8")))
			end)
		end
		-- Far: the wall as one long block.
		local fx, fz = at(alongX, (a0 + a1) / 2, c + out * WALL / 2)
		add("far", fx, fz, function(m)
			local len = a1 - a0 + WALL * 2
			part(m, if alongX then Vector3.new(len, H + 0.8, WALL) else Vector3.new(WALL, H + 0.8, len), CFrame.new(fx, TOP + (H + 0.8) / 2, fz), CONCRETE)
		end)
	end
	-- A mast at each corner of the wall, its lamps over the arena.
	for _, cxz in { { I.x0, I.z0 }, { I.x0, I.z1 }, { I.x1, I.z0 }, { I.x1, I.z1 } } do
		local x, z = cxz[1] + (if cxz[1] < 6000 then 12 else -12), cxz[2] + (if cxz[2] < 5500 then 12 else -12)
		local mid = Vector3.new((I.x0 + I.x1) / 2, 0, (I.z0 + I.z1) / 2)
		local face = Vector3.new(mid.X - x, 0, mid.Z - z).Unit
		add("mid", x, z, function(m)
			floodlight(m, Vector3.new(x, TOP - 0.2, z), face, "mid", 84)
		end)
		add("near", x, z, function(m)
			floodlight(m, Vector3.new(x, TOP - 0.2, z), face, "near", 84)
		end)
		add("far", x, z, function(m)
			part(m, Vector3.new(3, 84, 3), CFrame.new(x, TOP + 42, z), STEEL)
			part(m, Vector3.new(14, 7, 1), CFrame.lookAt(Vector3.new(x, TOP + 89, z), Vector3.new(x, TOP + 89, z) + face), STEEL_DARK)
		end)
	end
	-- The gate: an arch over the way in on the street side, its name on both faces, and a lane
	-- across to the bottom straight.
	local gx = gate.x
	local gz = I.z0
	add("base", gx, gz, function(m)
		local laneTo = 4900 - R.EDGE
		slab(m, gx, (gz + laneTo) / 2, 0, 1, laneTo - gz, gate.w, PIT_ASPHALT)
		local span, Hh = gate.w + 10, 30
		local cf = CFrame.new(gx, TOP, gz - WALL / 2)
		for _, e in { -1, 1 } do
			for k = 0, 6 do
				for c2 = 0, 1 do
					local white = (k + c2) % 2 == 0
					part(m, Vector3.new(3, 4, 3.4), cf * CFrame.new(e * span / 2 + (c2 - 0.5) * 3, 2 + k * 4, 0), if white then WHITE else NAVY, nil, true)
				end
			end
			part(m, Vector3.new(8, 2, 8), cf * CFrame.new(e * span / 2, Hh, 0), RED)
		end
		local beam = part(m, Vector3.new(span + 8, 9, 2.4), cf * CFrame.new(0, Hh - 2, 0), RED)
		words(beam, "🏁 CARTOPIA RACEWAY", WHITE, Enum.NormalId.Front, NAVY, nil, 16, 1200)
		words(beam, "MERIDIAN CITY", WHITE, Enum.NormalId.Back, NAVY, nil, 16, 900)
		-- (The gate stands in the city's sidewalk: its kerb dips there, a ramp each side.)
	end)
	add("near", gx, gz, function(m)
		-- Flags either side of the gate and a ticket booth.
		for _, e in { -1, 1 } do
			for k = 0, 2 do
				local x = gx + e * (gate.w / 2 + 14 + k * 9)
				part(m, Vector3.new(0.5, 26, 0.5), CFrame.new(x, TOP + 13, gz - WALL - 8), STEEL_DARK, Enum.Material.Metal)
				part(m, Vector3.new(0.2, 4, 7), CFrame.new(x, TOP + 23.5, gz - WALL - 8 + 3.6) * CFrame.Angles(0, math.pi / 2, 0), if k % 2 == 0 then RED else WHITE, Enum.Material.Fabric)
			end
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The paddock: the teams' transporters behind the garages, awnings out for the guests, and the
-- podium.

-- A team transporter: a three-axle tractor with a sleeper cab hauling a long box trailer in team
-- livery. cf: on the ground at the middle of its length, facing the way the cab points (-Z, as
-- CFrame.lookAt). Tiers: mid (the bulk, the wheels, the name), near (lights, glass, grille,
-- tanks, stacks, skirts, mirrors, doors, the awning and its guests), fine (handles, wipers,
-- lug nuts, steps, the awning's tables).
local function transporter(m: Instance, cf: CFrame, t: { string }, tier: string, seed: number)
	local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
	local W = 8.6
	-- Lengths along the truck, from its back (z = +27) to its nose (z = -27).
	local TR0, TR1 = 27, -14 -- the trailer
	local CAB0, CAB1 = -14, -27 -- the tractor
	local BOX_Y0, BOX_Y1 = 4.4, 14 -- the trailer's box, bottom and top
	local CAB_Y0, CAB_Y1 = 2.6, 11.2
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	local trailerWheels = { 22, 17.6, 13.2 }
	local tractorWheels = { -9, -12.8, -23.2 }
	if tier == "mid" then
		-- The trailer's box, its chassis rails under it, the skirt.
		local box = part(m, Vector3.new(W, BOX_Y1 - BOX_Y0, TR0 - TR1), at(0, (BOX_Y0 + BOX_Y1) / 2, (TR0 + TR1) / 2), col, nil, true)
		words(box, t[1], col2, Enum.NormalId.Right, NAVY, nil, 10, 600)
		words(box, t[1], col2, Enum.NormalId.Left, NAVY, nil, 10, 600)
		part(m, Vector3.new(W - 0.6, 1.2, TR0 - TR1 - 0.4), at(0, BOX_Y0 - 0.6, (TR0 + TR1) / 2), STEEL_DARK, Enum.Material.Metal)
		-- The second colour in a sweep along the box: a band and a wedge at the front.
		part(m, Vector3.new(W + 0.1, 1.6, TR0 - TR1 - 0.6), at(0, BOX_Y0 + 1.6, (TR0 + TR1) / 2), col2)
		-- The cab: the box behind the doors, the sleeper's roof fairing, the bonnet.
		part(m, Vector3.new(W - 0.2, CAB_Y1 - CAB_Y0, 8), at(0, (CAB_Y0 + CAB_Y1) / 2, -19.5), col, nil, true)
		part(m, Vector3.new(W - 0.4, 3.2, 6.2), at(0, CAB_Y1 + 1.4, -18.4), col)
		local fairing = Instance.new("WedgePart")
		fairing.Anchored, fairing.CanCollide, fairing.CanTouch, fairing.CanQuery, fairing.CastShadow = true, false, false, false, false
		fairing.Size = Vector3.new(W - 0.4, 3.2, 2.2)
		fairing.CFrame = at(0, CAB_Y1 + 1.4, -22.6) * CFrame.Angles(0, math.pi, 0)
		fairing.Color = col
		fairing.Material = Enum.Material.SmoothPlastic
		fairing.Parent = m
		part(m, Vector3.new(W - 0.6, 4.4, 3.4), at(0, 4.6, -25.3), col, nil, true)
		-- The tractor's chassis.
		part(m, Vector3.new(4, 1.2, 14), at(0, 2.4, -16.5), STEEL_DARK, Enum.Material.Metal)
		-- Wheels: twins on the trailer's three axles and the tractor's drive axles, singles at the
		-- front.
		for _, wz in trailerWheels do
			for _, e in { -1, 1 } do
				disc(m, 3.8, 1.9, at(e * (W / 2 - 1.1), 1.9, wz), TYRE)
			end
		end
		for _, wz in tractorWheels do
			for _, e in { -1, 1 } do
				disc(m, 3.8, if wz == -23.2 then 1.2 else 1.9, at(e * (W / 2 - (if wz == -23.2 then 0.7 else 1.1)), 1.9, wz), TYRE)
			end
		end
		return
	end
	if tier == "near" then
		-- Rims (chrome, the team's colour at the hub).
		for _, list in { trailerWheels, tractorWheels } do
			for _, wz in list do
				for _, e in { -1, 1 } do
					local single = wz == -23.2
					local x = e * (W / 2 - (if single then 0.7 else 1.1) + (if single then 0.62 else 0.97))
					disc(m, 2.5, 0.1, at(x, 1.9, wz), CHROME, Enum.Material.Metal)
					disc(m, 0.9, 0.16, at(x + e * 0.04, 1.9, wz), col2)
				end
			end
			-- The axle between.
		end
		-- Mud flaps behind the wheel sets, the trailer's side skirts between its axles and the tractor.
		for _, e in { -1, 1 } do
			for _, z in { 24.6, -6.6 } do
				part(m, Vector3.new(1.9, 2.6, 0.2), at(e * (W / 2 - 1.1), 1.6, z), BLACK)
			end
			part(m, Vector3.new(0.2, 2.2, 18), at(e * (W / 2 - 0.15), BOX_Y0 - 1.2, 1.6), col2:Lerp(BLACK, 0.2))
		end
		-- The trailer's back: two doors with their seam, bars and handles, tail lights, a bumper.
		part(m, Vector3.new(W - 0.4, BOX_Y1 - BOX_Y0 - 0.6, 0.2), at(0, (BOX_Y0 + BOX_Y1) / 2, TR0 + 0.05), col:Lerp(Color3.new(1, 1, 1), 0.12))
		part(m, Vector3.new(0.15, BOX_Y1 - BOX_Y0 - 0.6, 0.25), at(0, (BOX_Y0 + BOX_Y1) / 2, TR0 + 0.1), STEEL_DARK)
		for _, e in { -1, 1 } do
			for _, dx in { 0.9, 2.8 } do
				part(m, Vector3.new(0.22, BOX_Y1 - BOX_Y0 - 1.2, 0.22), at(e * dx, (BOX_Y0 + BOX_Y1) / 2, TR0 + 0.2), CHROME, Enum.Material.Metal)
			end
			lamp(part(m, Vector3.new(1.2, 0.8, 0.2), at(e * (W / 2 - 1), BOX_Y0 - 0.6, TR0 + 0.15), Color3.fromHex("#ff2a3a"), Enum.Material.Neon))
			part(m, Vector3.new(0.8, 0.8, 0.2), at(e * (W / 2 - 2.2), BOX_Y0 - 0.6, TR0 + 0.15), Color3.fromHex("#ffb020"), Enum.Material.Neon)
		end
		part(m, Vector3.new(W - 1, 0.6, 0.6), at(0, 2, TR0 - 0.2), STEEL_DARK, Enum.Material.Metal)
		-- The box's roof: a white cap with a rim, marker lights along its top edge.
		part(m, Vector3.new(W + 0.2, 0.4, TR0 - TR1 + 0.2), at(0, BOX_Y1 + 0.2, (TR0 + TR1) / 2), WHITE)
		for _, e in { -1, 1 } do
			for k = 0, 4 do
				part(m, Vector3.new(0.2, 0.4, 0.6), at(e * (W / 2 + 0.12), BOX_Y1 - 0.4, TR1 + 2 + k * 9.5), Color3.fromHex("#ffb020"), Enum.Material.Neon)
			end
		end
		-- The landing legs, and the coupling over the tractor's fifth wheel.
		for _, e in { -1, 1 } do
			part(m, Vector3.new(0.6, BOX_Y0 - 0.2, 0.6), at(e * 2.6, (BOX_Y0 - 0.2) / 2, -8.5), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(1.2, 0.3, 1.2), at(e * 2.6, 0.15, -8.5), STEEL_DARK, Enum.Material.Metal)
		end
		part(m, Vector3.new(3.6, 0.5, 3.6), at(0, 3.3, -11), BLACK)
		-- The cab: windscreen (split), side windows, the doors' lines, the grille, the bumper,
		-- headlamps, the sun visor, mirrors, steps, fuel tanks, the exhaust stacks.
		local nose = -27
		local ws = part(m, Vector3.new(W - 1.2, 3.4, 0.2), at(0, 9, -23.55) * CFrame.Angles(math.rad(-8), 0, 0), GLASS:Lerp(NAVY, 0.45), Enum.Material.Glass)
		ws.Transparency = 0.15
		part(m, Vector3.new(0.3, 3.4, 0.3), at(0, 9, -23.6) * CFrame.Angles(math.rad(-8), 0, 0), BLACK)
		for _, e in { -1, 1 } do
			local side = part(m, Vector3.new(0.2, 2.6, 3.4), at(e * (W / 2 - 0.05), 9, -21.5), GLASS:Lerp(NAVY, 0.45), Enum.Material.Glass)
			side.Transparency = 0.15
			part(m, Vector3.new(0.12, 6.4, 0.15), at(e * (W / 2), 6.4, -19.6), col:Lerp(BLACK, 0.4))
			-- Mirror on its arm.
			part(m, Vector3.new(1.6, 0.25, 0.25), at(e * (W / 2 + 0.7), 9.6, -23.4), BLACK)
			part(m, Vector3.new(0.4, 2.2, 1.1), at(e * (W / 2 + 1.5), 9.2, -23.4), BLACK)
			-- Fuel tank (chrome) and the step over it.
			disc(m, 2.2, 4.6, at(e * (W / 2 - 1.4), 2.6, -14.8) * CFrame.Angles(0, math.pi / 2, 0), CHROME, Enum.Material.Metal)
			-- Stacks behind the cab.
			post(m, 0.8, 9, at(e * (W / 2 - 0.9), 9.4, -14.9), CHROME, Enum.Material.Metal)
			part(m, Vector3.new(0.5, 0.3, 0.5), at(e * (W / 2 - 0.9), 14, -14.9), BLACK)
			-- Headlamps.
			lamp(part(m, Vector3.new(1.6, 0.9, 0.2), at(e * 2.9, 4.6, nose - 0.02), Color3.fromHex("#fffbe6")))
		end
		part(m, Vector3.new(W - 1.2, 0.5, 1.4), at(0, 11.3, -23.9), col2)
		-- The grille: a chrome frame, bars across it.
		part(m, Vector3.new(4, 3.6, 0.2), at(0, 4.9, nose - 0.05), CHROME, Enum.Material.Metal)
		for k = 0, 4 do
			part(m, Vector3.new(3.4, 0.25, 0.15), at(0, 3.5 + k * 0.7, nose - 0.17), BLACK)
		end
		part(m, Vector3.new(W, 1.2, 1), at(0, 1.9, nose - 0.3), CHROME, Enum.Material.Metal)
		-- Licence plate and the team's name over the windscreen.
		part(m, Vector3.new(2, 0.7, 0.12), at(0, 1.9, nose - 0.86), WHITE)
		local plate = part(m, Vector3.new(W - 1.6, 1.1, 0.2), at(0, 12.6, -24.1), NAVY)
		words(plate, t[1], WHITE, Enum.NormalId.Front, nil, nil, 20, 200)
		-- The awning out the trailer's right side, guests under it at tall tables, a flag.
		local AW = 10
		part(m, Vector3.new(AW, 0.3, 22), at(W / 2 + AW / 2, BOX_Y1 - 1.6, 6) * CFrame.Angles(0, 0, math.rad(-6)), col2)
		part(m, Vector3.new(0.3, 1.2, 22), at(W / 2 + AW + 0.1, BOX_Y1 - 2.8, 6), col)
		for _, z in { -4.6, 6, 16.6 } do
			part(m, Vector3.new(0.4, BOX_Y1 - 2.4, 0.4), at(W / 2 + AW - 0.2, (BOX_Y1 - 2.4) / 2, z), STEEL, Enum.Material.Metal)
		end
		local rng = Random.new(seed)
		for k, z in { 0, 8, 13 } do
			local tx = W / 2 + 4.6
			post(m, 0.4, 3.6, at(tx, 1.8, z), STEEL, Enum.Material.Metal)
			disc(m, 2.2, 0.2, at(tx, 3.7, z) * CFrame.Angles(0, 0, math.pi / 2), WHITE)
			for _, e in { -1, 1 } do
				if rng:NextNumber() < 0.75 then
					local who = personOf(rng, at(tx, 0, z + e * 1.7) * CFrame.Angles(0, if e > 0 then 0 else math.pi, 0), if k == 1 then col else nil)
					standing(m, who, "near")
				end
			end
		end
		part(m, Vector3.new(0.3, 18, 0.3), at(W / 2 + AW + 1.4, 9, -6.2), STEEL_DARK, Enum.Material.Metal)
		local flag = part(m, Vector3.new(0.15, 7, 3), at(W / 2 + AW + 1.4, 14, -4.6), col, Enum.Material.Fabric)
		local _ = flag
		-- A TV on the trailer's side under the awning.
		part(m, Vector3.new(0.3, 3.2, 5.4), at(W / 2 + 0.2, 8, 6), BLACK)
		lamp(part(m, Vector3.new(0.1, 2.8, 5), at(W / 2 + 0.4, 8, 6), Color3.fromHex("#4fc3f7"), Enum.Material.Neon))
		return
	end
	-- fine
	for _, e in { -1, 1 } do
		-- Door handles, steps, wipers.
		part(m, Vector3.new(0.15, 0.25, 0.9), at(e * (W / 2 + 0.05), 7.2, -20.8), CHROME, Enum.Material.Metal)
		for k = 0, 1 do
			part(m, Vector3.new(1.4, 0.25, 1.4), at(e * (W / 2 - 0.4), 3.2 + k * 1.3 - 0.8, -18.6), STEEL, Enum.Material.DiamondPlate)
		end
		part(m, Vector3.new(2.6, 0.15, 0.15), at(e * 1.6, 7.5, -23.85) * CFrame.Angles(0, 0, e * math.rad(20)), BLACK)
		-- Lug nuts on each hub.
		for _, list in { trailerWheels, tractorWheels } do
			for _, wz in list do
				local single = wz == -23.2
				local x = e * (W / 2 - (if single then 0.7 else 1.1) + (if single then 0.62 else 0.97) + 0.08)
				for k = 0, 5 do
					local a = k * math.pi / 3
					part(m, Vector3.new(0.12, 0.2, 0.2), at(x, 1.9 + math.sin(a) * 0.75, wz + math.cos(a) * 0.75), CHROME, Enum.Material.Metal)
				end
			end
		end
		-- The air horns on the roof.
		post(m, 0.35, 1.6, at(e * 1.2, CAB_Y1 + 3.2, -21) * CFrame.Angles(math.pi / 2, 0, 0), CHROME, Enum.Material.Metal)
	end
	-- Glasses and plates on the awning's tables.
	for _, z in { 0, 8, 13 } do
		local tx = W / 2 + 4.6
		for k = 0, 2 do
			local a = k * 2.1
			part(m, Vector3.new(0.25, 0.5, 0.25), at(tx + math.cos(a) * 0.6, 4.05, z + math.sin(a) * 0.6), GLASS, Enum.Material.Glass)
		end
	end
end

local function paddock()
	local P = R.PADDOCK
	local G = R.GARAGE
	-- The paddock's paving and its painted bays (base / near).
	local px0, px1 = P.x0, G.x0
	local pzm = (P.z0 + P.z1) / 2
	add("base", (px0 + px1) / 2, pzm, function(m)
		slab(m, (px0 + px1) / 2, pzm, 0, 1, P.z1 - P.z0, px1 - px0, PAVING, nil, Enum.Material.Pavement)
	end)
	-- The transporters: in a row behind the garages, backs to them (doors toward the garages),
	-- awnings out to the side.
	for i, t in TEAMS do
		if i > 6 then
			break
		end
		local z = P.z0 + 22 + (i - 1) * 40
		if z > P.z1 - 18 then
			break
		end
		local x = G.x0 - 38
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x - 1, TOP, z))
		for _, tier in { "mid", "near", "fine" } do
			add(tier, x, z, function(m)
				transporter(m, cf, t, tier, i * 313)
			end)
		end
	end
	-- The podium: 2, 1, 3 steps on a stage, a roof on four columns, a backdrop of sponsors with the
	-- raceway's name, the trophies; the winners' names over the steps are the server's
	-- (server/Raceway: plates Podium1..3).
	local qx, qz = R.PODIUM.x, R.PODIUM.z
	local cf = CFrame.lookAt(Vector3.new(qx, TOP, qz), Vector3.new(qx + 1, TOP, qz))
	add("mid", qx, qz, function(m)
		part(m, Vector3.new(64, 1.2, 30), cf * CFrame.new(0, 0.6, 1), NAVY, nil, true)
		part(m, Vector3.new(64.4, 0.4, 30.4), cf * CFrame.new(0, 1.3, 1), RED)
		-- Steps up the front.
		for k = 0, 1 do
			part(m, Vector3.new(20, 0.6, 2), cf * CFrame.new(0, 0.3 + k * 0.6 - 0.3, -14.4 - (1 - k) * 2), CONCRETE_DARK, Enum.Material.Concrete, true)
		end
		for _, st in { { -14, 8, "2", Color3.fromHex("#cfd8dc") }, { 0, 12, "1", Color3.fromHex("#ffd23f") }, { 14, 5, "3", Color3.fromHex("#d7955b") } } do
			local block = part(m, Vector3.new(13, st[2] :: number, 10), cf * CFrame.new(st[1] :: number, 1 + (st[2] :: number) / 2, 2), st[4] :: Color3, nil, true)
			words(block, st[3] :: string, NAVY, Enum.NormalId.Front, WHITE, nil, 12, 400)
			-- A white trim round its top.
			part(m, Vector3.new(13.4, 0.5, 10.4), cf * CFrame.new(st[1] :: number, 1 + (st[2] :: number) + 0.25, 2), WHITE)
		end
		-- The backdrop: red, with the raceway's name on a band above the winners' names.
		part(m, Vector3.new(56, 30, 1), cf * CFrame.new(0, 16, 9), RED)
		local bandP = part(m, Vector3.new(50, 6, 0.4), cf * CFrame.new(0, 27, 8.3), NAVY)
		words(bandP, "🏆 CARTOPIA RACEWAY", WHITE, Enum.NormalId.Front, nil, nil, 10, 600)
		-- The roof on its columns.
		for _, e in { -1, 1 } do
			for _, dz in { -12, 9.5 } do
				part(m, Vector3.new(1.4, 34, 1.4), cf * CFrame.new(e * 30, 17, dz), STEEL_DARK, Enum.Material.Metal, true)
			end
		end
		part(m, Vector3.new(66, 1.6, 26), cf * CFrame.new(0, 34.6, -1.2), WHITE, Enum.Material.Metal)
		local roofFace = part(m, Vector3.new(66, 3, 0.6), cf * CFrame.new(0, 33.4, -14.4), RED)
		words(roofFace, "WINNERS", WHITE, Enum.NormalId.Front, NAVY, nil, 12, 900)
	end)
	add("near", qx, qz, function(m)
		-- Sponsor tiles on the backdrop's lower half, either side of the steps.
		for k, xx in { -22, 22 } do
			for row = 0, 1 do
				local tile = part(m, Vector3.new(10, 3, 0.2), cf * CFrame.new(xx, 4 + row * 3.6, 8.4), WHITE)
				logo(tile, k * 2 + row, Enum.NormalId.Front, 300)
			end
		end
		-- The trophies: gold, silver and bronze cups on their steps.
		for _, tr in { { -14, 8, "#cfd8dc" }, { 0, 12, "#ffd23f" }, { 14, 5, "#d7955b" } } do
			local base = cf * CFrame.new(tr[1] :: number, 1 + (tr[2] :: number) + 0.5, 4)
			local c = Color3.fromHex(tr[3] :: string)
			part(m, Vector3.new(2.2, 1, 2.2), base * CFrame.new(0, 0.5, 0), NAVY)
			post(m, 0.5, 1.6, base * CFrame.new(0, 1.8, 0), c, Enum.Material.Metal)
			part(m, Vector3.new(2.4, 2.4, 2.4), base * CFrame.new(0, 3.6, 0), c, Enum.Material.Metal, false, Enum.PartType.Ball)
			disc(m, 2.6, 0.4, base * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, math.pi / 2), c, Enum.Material.Metal)
			for _, e in { -1, 1 } do
				disc(m, 1.2, 0.25, base * CFrame.new(e * 1.4, 3.8, 0) * CFrame.Angles(0, math.pi / 2, 0), c, Enum.Material.Metal)
			end
		end
		-- Flags on poles along the stage's back and the lights under the roof.
		for k = -2, 2 do
			part(m, Vector3.new(0.4, 14, 0.4), cf * CFrame.new(k * 12, 38, 9.5), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.15, 3, 5), cf * CFrame.new(k * 12, 43, 9.5) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, 0, 2.6), if k % 2 == 0 then RED else WHITE, Enum.Material.Fabric)
			lamp(part(m, Vector3.new(2, 0.3, 2), cf * CFrame.new(k * 12, 33.6, -4), Color3.fromHex("#fff6d8")))
		end
		-- Confetti on the stage.
		local rng = Random.new(2024)
		for _ = 1, 60 do
			part(m, Vector3.new(0.5, 0.1, 0.3), cf * CFrame.new(rng:NextNumber(-30, 30), 1.55, rng:NextNumber(-13, 14)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]))
		end
	end)
	-- Guests and crews about the paddock; barriers keeping them off the lanes; flags.
	add("near", (px0 + px1) / 2, pzm, function(m)
		local rng = Random.new(4040)
		for _ = 1, 26 do
			local x = rng:NextNumber(px0 + 8, px1 - 60)
			local z = rng:NextNumber(P.z0 + 8, P.z1 - 8)
			if math.abs(x - qx) < 40 and math.abs(z - qz) < 24 then
				continue
			end
			local who = personOf(rng, CFrame.new(x, TOP, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			standing(m, who, "near")
		end
		-- Team flags along the paddock's back edge.
		for k = 0, 9 do
			local z = P.z0 + 10 + k * (P.z1 - P.z0 - 20) / 9
			local t = TEAMS[k + 1]
			part(m, Vector3.new(0.4, 20, 0.4), CFrame.new(px0 + 4, TOP + 10, z), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.15, 9, 2.6), CFrame.new(px0 + 4, TOP + 14.5, z + 1.4), Color3.fromHex(t[2]), Enum.Material.Fabric)
		end
	end)
	add("fine", (px0 + px1) / 2, pzm, function(m)
		local rng = Random.new(4040)
		for _ = 1, 26 do
			local x = rng:NextNumber(px0 + 8, px1 - 60)
			local z = rng:NextNumber(P.z0 + 8, P.z1 - 8)
			if math.abs(x - qx) < 40 and math.abs(z - qz) < 24 then
				continue
			end
			local who = personOf(rng, CFrame.new(x, TOP, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			standing(m, who, "fine")
		end
	end)
	-- The concourse behind the grandstand (between its back and the wall): food stalls, fans
	-- queuing, bins and benches.
	local GS = R.GRANDSTAND
	local I = R.INSIDE
	local cx0 = GS.x0 + 8 * 5 + 4
	local cx1 = I.x1
	add("base", (cx0 + cx1) / 2, (GS.z0 + GS.z1) / 2, function(m)
		local zs, ze = GS.z0 - 16, GS.z1 + 16
		local pieces = math.ceil((ze - zs) / 180)
		for q = 0, pieces - 1 do
			local a, b = zs + (ze - zs) * q / pieces, zs + (ze - zs) * (q + 1) / pieces
			slab(m, (cx0 + cx1) / 2, (a + b) / 2, 0, 1, b - a, cx1 - cx0, PAVING, nil, Enum.Material.Pavement)
		end
	end)
	local stalls = { { "🍔 BURGERS", "#e53935" }, { "🌭 HOT DOGS", "#fb8c00" }, { "🍦 ICE CREAM", "#f06292" }, { "🥤 SODA", "#1e88e5" }, { "🍕 PIZZA", "#43a047" }, { "🏁 SHOP", "#14213d" } }
	for k, st in stalls do
		local z = GS.z0 + 40 + (k - 1) * (GS.z1 - GS.z0 - 80) / (#stalls - 1)
		local x = cx1 - 14
		add("mid", x, z, function(m)
			local c = Color3.fromHex(st[2])
			part(m, Vector3.new(10, 8, 14), CFrame.new(x + 2, TOP + 4, z), WHITE, nil, true)
			part(m, Vector3.new(12, 0.6, 16), CFrame.new(x + 1, TOP + 8.3, z), c)
			local sign = part(m, Vector3.new(0.4, 2.6, 13), CFrame.new(x - 4.4, TOP + 9.9, z), c)
			words(sign, st[1], WHITE, Enum.NormalId.Left, NAVY, nil, 18, 400)
			-- The counter's window and awning in stripes.
			for q = 0, 5 do
				part(m, Vector3.new(3.4, 0.3, 2.3), CFrame.new(x - 4.4, TOP + 7, z - 6 + q * 2.4) * CFrame.Angles(0, 0, math.rad(-20)), if q % 2 == 0 then c else WHITE)
			end
			part(m, Vector3.new(0.3, 3, 10), CFrame.new(x - 3.1, TOP + 5, z), BLACK)
		end)
		add("near", x, z, function(m)
			local rng = Random.new(k * 59)
			for q = 0, 3 do
				local who = personOf(rng, CFrame.new(x - 8 - q * 2.6, TOP, z + rng:NextNumber(-2, 2)) * CFrame.Angles(0, -math.pi / 2, 0))
				standing(m, who, "near")
			end
		end)
	end
end

-- Trees inside the arena: along the wall and in the infield's corners, off the track's run-off,
-- the stands, the paddock and the buildings (real models, by distance).
local function trees()
	local I = R.INSIDE
	local rng = Random.new(4242)
	local spacing = 40
	local x = I.x0 + 16
	while x < I.x1 - 10 do
		local z = I.z0 + 16
		while z < I.z1 - 10 do
			local px, pz = x + rng:NextNumber(-12, 12), z + rng:NextNumber(-12, 12)
			local d = R.nearest(px, pz)
			local ok = d > R.BARRIER + 24 and R.inArena(px, pz, 14) and R.material(px, pz) == "Grass"
			if ok then
				for _, b in R.AREAS do
					if R.boxDistance(px, pz, b) < 14 then
						ok = false
					end
				end
				local P = R.PADDOCK
				if px > P.x0 - 24 and px < R.PIT.x1 + 10 and pz > P.z0 - 24 and pz < R.PIT.z1 + 30 then
					ok = false
				end
				if math.abs(px - R.GATE.x) < 40 and pz < 4900 then
					ok = false
				end
				if px > R.GRANDSTAND.x0 - 20 then
					ok = false
				end
			end
			if ok and rng:NextNumber() < 0.55 then
				local pine = rng:NextNumber() < 0.45
				local scale = rng:NextNumber(3.4, 5.2)
				local turn = rng:NextNumber(0, math.pi * 2)
				local tx, tz = px, pz
				add("mid", tx, tz, function(m)
					TrialScenery.kit.plant(m, if pine then "pine@1" else "tree@1", Vector3.new(tx, GROUND, tz), turn, scale)
				end, { "tree@1", "pine@1" })
			end
			z += spacing
		end
		x += spacing
	end
end

-- ---------------------------------------------------------------------------------------------

local planned = false
local function plan()
	if planned then
		return
	end
	planned = true
	trackSurface()
	gridSlots()
	pitLane()
	garages()
	grandstand()
	stands()
	roundTheLap()
	bridge()
	stadium()
	paddock()
	trees()
end
Raceway.plan = plan
Raceway.cells = cells

-- The night: lamps glow from dusk to dawn.
local function night(): boolean
	local t = Lighting.ClockTime
	return t < 6.6 or t > 17.8
end

local function needsMet(list: { string }?): boolean
	if not list then
		return true
	end
	for _, n in list do
		if not Builder.complete(n) then
			return false
		end
	end
	return true
end

-- Starts drawing near the camera. Returns the step (for tools/emulate): (eye, all?) -> (); all
-- builds every cell in reach at once and keeps what it built (so several eyes fill a whole
-- picture). eye is in the world.
function Raceway.attach(): (eye: Vector3, all: boolean?) -> ()
	plan()
	local folder = Instance.new("Folder")
	folder.Name = "Raceway"
	folder.Parent = workspace
	floor(folder)
	local built: { [string]: Model } = {}
	return function(eye: Vector3, all: boolean?)
		-- Phones and low graphics settings (client/Detail): each tier closer in (the stadium's
		-- bulk, the far tier, still from anywhere).
		local low = Detail.low()
		local baseScale = if low then LOW.base else 1
		-- (In track space.)
		local ex, ez = R.toLocal(eye.X, eye.Z)
		local high = eye.Y - R.LIFT > TOP_Y
		local budget = if all then math.huge else PER_STEP
		for key, c in cells do
			local d = math.sqrt((c.x - ex) ^ 2 + (c.z - ez) ^ 2)
			for slot, fns in c.tiers do
				if #fns == 0 then
					continue
				end
				local tier = c.of[slot] or slot
				local k = key .. "/" .. slot
				local reach = REACH[tier] * (if low then LOW[tier] else 1)
				local have = built[k]
				if have then
					if not all and ((high and tier ~= "far") or d > reach * KEEP or (tier == "far" and d < BASE * baseScale * 0.9)) then
						have:Destroy()
						built[k] = nil
					end
				elseif (not high or tier == "far") and d < reach and (tier ~= "far" or d > BASE * baseScale) and budget > 0 and needsMet(c.needs[slot]) then
					budget -= 1
					local m = Instance.new("Model")
					m.Name = k
					for _, fn in fns do
						fn(m)
					end
					-- Into the city.
					for _, p in m:GetDescendants() do
						if p:IsA("BasePart") then
							p.CFrame = PLACE * p.CFrame
						end
					end
					m.Parent = folder
					built[k] = m
				end
			end
		end
		-- Lamps on at night (only those still here).
		local on = night()
		local keep = {}
		for _, l in lamps do
			if l.Parent then
				table.insert(keep, l)
				local want = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if l.Material ~= want and l.Color ~= Color3.fromHex("#2a7fff") then
					l.Material = want
				end
			end
		end
		lamps = keep
	end
end

function Raceway.start()
	task.spawn(function()
		local step = Raceway.attach()
		local wait = 0
		RunService.Heartbeat:Connect(function(dt: number)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.4
			local cam = workspace.CurrentCamera
			if cam then
				step(cam.CFrame.Position)
			end
		end)
	end)
end

return Raceway
