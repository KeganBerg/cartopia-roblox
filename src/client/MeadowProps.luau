--!strict
-- The things out on the open meadow inside the ring road (shared/MeadowLand picks where): park
-- benches facing the footpaths, split-rail fences along them, snowmen, sleds and snow-capped rock
-- piles in winter (benches, fences and rocks the rest of the year). On this player's screen only,
-- in the squares round where they are (camera.Focus, not the orbiting camera), fading in and out
-- (client/FadeIn), fewer and closer on phones (client/Detail).
--
-- Each thing stands on the real ground: a ray down onto the Terrain (server/MeadowGround) finds
-- its foot, and a spot whose ground isn't that Terrain (a road, a town's lawn, ground not streamed
-- in yet) is skipped and tried again later. When a town buys the land under one, it goes.
-- Plain parts, built round the player's size (a 5-stud avatar): nothing needs uploading.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeadowLand = require(Shared:WaitForChild("MeadowLand")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local FadeIn = require(script.Parent.FadeIn)
local Detail = require(script.Parent.Detail)

local MeadowProps = {}
MeadowProps._ground = nil :: ((number, number) -> (number?, Enum.Material?))?

local SEASON = Catalog.SEASON
local WINTER = SEASON == "winter"
local RADIUS, RADIUS_LOW = 320, 190 -- squares within this of the player are drawn...
local KEEP = 80 -- ...and kept till this much farther
local CHECK = 0.5 -- seconds between looks round
local RECHECK = 3 -- seconds between checks that each thing's ground is still there
local BUDGET = 0.003 -- seconds of a frame spent building

local SNOW = Color3.fromHex("#f4f8fb")
local SNOW_SHADE = Color3.fromHex("#e3ebf2")
local WOOD = Color3.fromHex(if WINTER then "#6d5446" else "#8d6e63")
local WOOD_DARK = Color3.fromHex(if WINTER then "#5a4438" else "#76574b")
local IRON = Color3.fromHex("#2f3a3f")
-- (Frost-dusted, lighter in winter, like the countryside's rock (server/Landscape): the darker greys
-- read as black lumps on the snow from the town view on a phone, Kegan 2026-12-26.)
local ROCKS = if WINTER
	then { Color3.fromHex("#a4a9ad"), Color3.fromHex("#969ca0"), Color3.fromHex("#b0b4b7") }
	else { Color3.fromHex("#7d878c"), Color3.fromHex("#6c757a"), Color3.fromHex("#8c9396") }
local MOSS = Color3.fromHex("#7c8f5a")
local COAL = Color3.fromHex("#263238")
local CARROT = Color3.fromHex("#ff7a1a")
local SCARVES = { "#d32f2f", "#1e88e5", "#43a047", "#8e24aa", "#fb8c00" }

local function part(into: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = "MeadowProp"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = into
	return p
end

-- A rounded lump (an ellipsoid: a ball part can't be stretched, a sphere mesh can).
local function lump(into: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(into, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- ---- Ground --------------------------------------------------------------------------------
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = true
local folder: Folder? = nil
-- Whether the thing being built stands in snow (its foot gets a drift) or on grass or earth.
local onSnow = true

-- The meadow's ground under (x, z): its height and material, or nil where it isn't the meadow's
-- Terrain (a road, a lawn, a path, or not streamed in yet).
local function groundAt(x: number, z: number, onPath: boolean?): (number?, Enum.Material?)
	if MeadowProps._ground then
		-- (The preview tools' stand-in ground, where there's no Terrain to cast at.)
		return MeadowProps._ground(x, z)
	end
	local hit = workspace:Raycast(Vector3.new(x, MeadowLand.MEADOW_TOP + 40, z), Vector3.new(0, -60, 0), ray)
	if not hit or hit.Instance ~= workspace.Terrain then
		return nil, nil
	end
	local m = hit.Material
	if not onPath and (m == Enum.Material.Concrete or m == Enum.Material.Glacier or m == Enum.Material.Ice) then
		return nil, nil
	end
	return hit.Position.Y, m
end

-- ---- The things ----------------------------------------------------------------------------
-- A cast-iron park bench with wooden slats, facing -z of base (its seat ~1.7 up), snow on it in
-- winter.
local function bench(into: Model, base: CFrame, pick: number)
	local L = 6.4
	for _, sx in { -1, 1 } do
		local x = sx * (L / 2 - 0.45)
		-- The iron side: front leg, back leg running up into the backrest, the seat rail and arm.
		part(into, Vector3.new(0.28, 1.75, 0.28), base * CFrame.new(x, 0.875, -0.55), IRON, Enum.Material.Metal)
		part(into, Vector3.new(0.28, 3.7, 0.28), base * CFrame.new(x, 1.8, 0.62) * CFrame.Angles(math.rad(12), 0, 0), IRON, Enum.Material.Metal)
		part(into, Vector3.new(0.24, 0.22, 1.6), base * CFrame.new(x, 1.62, 0.02), IRON, Enum.Material.Metal)
		part(into, Vector3.new(0.3, 0.22, 1.5), base * CFrame.new(x, 2.55, -0.05), IRON, Enum.Material.Metal)
		part(into, Vector3.new(0.26, 0.95, 0.26), base * CFrame.new(x, 2.05, -0.62), IRON, Enum.Material.Metal)
		part(into, Vector3.new(0.6, 0.14, 0.6), base * CFrame.new(x, 0.07, -0.55), IRON, Enum.Material.Metal)
		part(into, Vector3.new(0.6, 0.14, 0.6), base * CFrame.new(x, 0.07, 0.3), IRON, Enum.Material.Metal)
	end
	-- Seat slats, then the back's, leaning back.
	for i, z in { -0.5, -0.05, 0.4 } do
		part(into, Vector3.new(L, 0.2, 0.38), base * CFrame.new(0, 1.82, z), if i % 2 == 0 then WOOD_DARK else WOOD, Enum.Material.Wood)
	end
	for i, y in { 2.55, 3.15 } do
		part(into, Vector3.new(L, 0.38, 0.18), base * CFrame.new(0, y, 0.72 + (y - 1.8) * 0.21) * CFrame.Angles(math.rad(12), 0, 0), if i % 2 == 0 then WOOD_DARK else WOOD, Enum.Material.Wood)
	end
	if WINTER then
		-- Snow along the seat (thicker in the middle, swept off one end) and the back's top rail.
		local w = L * (0.55 + pick * 0.3)
		lump(into, Vector3.new(w, 0.5, 1.25), base * CFrame.new((pick - 0.5) * 1.2, 1.98, -0.05), SNOW, Enum.Material.Snow)
		lump(into, Vector3.new(L * 0.85, 0.3, 0.34), base * CFrame.new(0, 3.42, 0.98) * CFrame.Angles(math.rad(12), 0, 0), SNOW, Enum.Material.Snow)
		-- A little drift heaped against the back legs.
		if onSnow then
			lump(into, Vector3.new(L * 0.95, 0.7, 2.4), base * CFrame.new(0, -0.05, 1.4), SNOW_SHADE, Enum.Material.Snow)
		end
	end
end

-- A snowman of three rolled balls (about avatar height, or a small one), coal eyes and buttons,
-- a carrot nose, a scarf, a hat or a bucket, and stick arms.
local function snowman(into: Model, base: CFrame, pick: number, s: number)
	local b1, b2, b3 = 3.2 * s, 2.45 * s, 1.8 * s
	local y1 = b1 * 0.42
	local y2 = y1 + b1 * 0.4 + b2 * 0.38
	local y3 = y2 + b2 * 0.4 + b3 * 0.38
	part(into, Vector3.one * b1, base * CFrame.new(0, y1, 0), SNOW, Enum.Material.Snow, Enum.PartType.Ball)
	part(into, Vector3.one * b2, base * CFrame.new(0, y2, 0), SNOW, Enum.Material.Snow, Enum.PartType.Ball)
	part(into, Vector3.one * b3, base * CFrame.new(0, y3, 0), SNOW, Enum.Material.Snow, Enum.PartType.Ball)
	-- Snow packed round the foot (rolled from here: a bare patch round it on grass).
	lump(into, Vector3.new(b1 * 1.35, 0.5 * s, b1 * 1.25), base * CFrame.new(0, 0.1, 0), SNOW_SHADE, Enum.Material.Snow)
	local f = b3 / 2 -- the head's front
	for _, x in { -0.28, 0.28 } do
		part(into, Vector3.one * 0.22 * s, base * CFrame.new(x * s, y3 + 0.15 * s, -f * 0.92), COAL, nil, Enum.PartType.Ball)
	end
	for i = 0, 2 do
		part(into, Vector3.one * 0.24 * s, base * CFrame.new(0, y2 + (0.55 - i * 0.5) * s, -b2 / 2 * (0.97 - math.abs(i - 1) * 0.06)), COAL, nil, Enum.PartType.Ball)
	end
	part(into, Vector3.new(0.85 * s, 0.24 * s, 0.24 * s), base * CFrame.new(0, y3 - 0.05 * s, -f - 0.3 * s) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.rad(-6)), CARROT, nil, Enum.PartType.Cylinder)
	local scarf = Color3.fromHex(SCARVES[math.floor(pick * #SCARVES) % #SCARVES + 1])
	part(into, Vector3.new(0.42 * s, b3 * 1.02, b3 * 1.02), base * CFrame.new(0, y3 - b3 * 0.42, 0) * CFrame.Angles(0, 0, math.pi / 2), scarf, Enum.Material.Fabric, Enum.PartType.Cylinder)
	part(into, Vector3.new(0.4 * s, 1.1 * s, 0.14 * s), base * CFrame.new(0.4 * s, y3 - b3 * 0.42 - 0.5 * s, -b3 * 0.42) * CFrame.Angles(0.25, 0, 0.18), scarf, Enum.Material.Fabric)
	if pick < 0.5 then
		-- A top hat.
		part(into, Vector3.new(0.14 * s, b3 * 0.95, b3 * 0.95), base * CFrame.new(0, y3 + b3 * 0.42, 0) * CFrame.Angles(0, 0, math.pi / 2), COAL, nil, Enum.PartType.Cylinder)
		part(into, Vector3.new(0.9 * s, b3 * 0.6, b3 * 0.6), base * CFrame.new(0, y3 + b3 * 0.42 + 0.45 * s, 0) * CFrame.Angles(0, 0, math.pi / 2), COAL, nil, Enum.PartType.Cylinder)
		part(into, Vector3.new(0.16 * s, b3 * 0.61, b3 * 0.61), base * CFrame.new(0, y3 + b3 * 0.42 + 0.15 * s, 0) * CFrame.Angles(0, 0, math.pi / 2), scarf, Enum.Material.Fabric, Enum.PartType.Cylinder)
	else
		-- A tin bucket, tipped back.
		part(into, Vector3.new(0.8 * s, b3 * 0.62, b3 * 0.62), base * CFrame.new(0, y3 + b3 * 0.5, 0.1 * s) * CFrame.Angles(math.rad(-14), 0, math.pi / 2), Color3.fromHex("#90a4ae"), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- Stick arms.
	for _, sx in { -1, 1 } do
		local arm = base * CFrame.new(sx * b2 * 0.62, y2 + 0.2 * s, 0) * CFrame.Angles(0, 0, sx * math.rad(28 + pick * 20))
		part(into, Vector3.new(1.9 * s, 0.13 * s, 0.13 * s), arm * CFrame.new(sx * 0.9 * s, 0, 0), WOOD_DARK, Enum.Material.Wood)
		part(into, Vector3.new(0.6 * s, 0.1 * s, 0.1 * s), arm * CFrame.new(sx * 1.6 * s, 0.22 * s, 0) * CFrame.Angles(0, 0, sx * 0.7), WOOD_DARK, Enum.Material.Wood)
	end
end

-- One weathered boulder about w across and h high, centred on `at` (its foot): four blocks of
-- slate tipped against each other, so its outline breaks into facets instead of a box, bedded a
-- third into the ground.
local function boulder(into: Model, at: CFrame, w: number, h: number, colour: Color3, salt: number)
	local dark = colour:Lerp(Color3.new(0, 0, 0), 0.1)
	local light = colour:Lerp(Color3.new(1, 1, 1), 0.06)
	local pieces = {
		{ 1.0, 0.75, 0.85, 0, 0.3, 0, 0.45, 0.2, -0.4, colour },
		{ 0.8, 0.7, 0.95, 0.12, 0.38, -0.05, -0.45, 0.9, 0.3, dark },
		{ 0.7, 0.6, 0.7, -0.15, 0.48, 0.08, 0.5, -0.6, 0.42, light },
		{ 0.55, 0.45, 0.6, 0.05, 0.62, 0.02, -0.3, 0.3, -0.55, colour },
	}
	for i, q in pieces do
		local wob = 1 + 0.12 * math.sin(salt * 7 + i * 2.3)
		local cf = at * CFrame.new(q[4] * w, q[5] * h, q[6] * w) * CFrame.Angles(q[7] * wob, q[8] + salt, q[9] * wob)
		part(into, Vector3.new(q[1] * w, q[2] * h, q[3] * w), cf, q[10], Enum.Material.Slate)
	end
	if WINTER then
		-- Snow settled on its top, and a drift round its foot.
		lump(into, Vector3.new(w * 0.85, h * 0.3, w * 0.75), at * CFrame.new(0.02 * w, h * 0.72, 0) * CFrame.Angles(0.08, salt, -0.06), SNOW, Enum.Material.Snow)
		lump(into, Vector3.new(w * 0.5, h * 0.2, w * 0.42), at * CFrame.new(-0.18 * w, h * 0.62, 0.16 * w) * CFrame.Angles(-0.2, salt + 1, 0.15), SNOW_SHADE, Enum.Material.Snow)
		if onSnow then
			lump(into, Vector3.new(w * 1.7, h * 0.3, w * 1.5), at * CFrame.new(0, 0.02, 0), SNOW_SHADE, Enum.Material.Snow)
		end
	else
		lump(into, Vector3.new(w * 0.55, h * 0.16, w * 0.45), at * CFrame.new(-0.1 * w, h * 0.84, 0.05 * w) * CFrame.Angles(0.1, salt, 0), MOSS, Enum.Material.Grass)
	end
end

-- A pile of two or three boulders, one big and the rest leaning against it.
local function rocks(into: Model, base: CFrame, pick: number)
	local n = 2 + math.floor(pick * 2.99)
	for i = 1, n do
		local a = i * 2.4 + pick * 6
		local r = if i == 1 then 0 else 2.6 + (i * 0.7 + pick) % 1.0
		local w = (if i == 1 then 4.2 else 2.3) * (0.85 + ((pick * 7 + i * 0.37) % 0.4))
		local h = w * (0.62 + ((pick * 3 + i * 0.23) % 0.25))
		local at = base * CFrame.new(math.cos(a) * r, -h * 0.12, math.sin(a) * r)
		boulder(into, at, w, h, ROCKS[(i + math.floor(pick * 3)) % #ROCKS + 1], pick * 5 + i)
	end
end

-- A run of split-rail fence along (fx, fz) from `at`, len studs: posts every 8 studs, each on
-- its own ground, two rails between them, snow on the caps and rails in winter.
local function fence(into: Model, x: number, z: number, fx: number, fz: number, len: number, pick: number): boolean
	local posts: { Vector3 } = {}
	local snowy: { boolean } = {}
	local n = math.max(2, math.floor(len / 8) + 1)
	for i = 0, n - 1 do
		local s = (i - (n - 1) / 2) * 8
		local px, pz = x + fx * s, z + fz * s
		local y, mat = groundAt(px, pz)
		if not y then
			-- (Stops where the meadow does.)
			if #posts >= 2 then
				break
			end
			posts, snowy = {}, {}
			continue
		end
		table.insert(posts, Vector3.new(px, y, pz))
		table.insert(snowy, mat == nil or mat == Enum.Material.Snow)
	end
	if #posts < 2 then
		return false
	end
	for i, p in posts do
		local lean = CFrame.Angles(0.04 * math.sin(i * 2.1 + pick * 9), 0, 0.04 * math.cos(i * 1.3 + pick * 5))
		local post = CFrame.new(p) * CFrame.Angles(0, math.atan2(fx, fz), 0) * lean
		part(into, Vector3.new(0.55, 4.2, 0.55), post * CFrame.new(0, 1.7, 0), WOOD_DARK, Enum.Material.Wood)
		if WINTER then
			lump(into, Vector3.new(0.85, 0.45, 0.85), post * CFrame.new(0, 3.85, 0), SNOW, Enum.Material.Snow)
			if snowy[i] then
				lump(into, Vector3.new(1.4, 0.5, 1.3), post * CFrame.new(0, -0.05, 0), SNOW_SHADE, Enum.Material.Snow)
			end
		end
	end
	for i = 1, #posts - 1 do
		local a, b = posts[i], posts[i + 1]
		for k, h in { 1.5, 2.9 } do
			local p0, p1 = a + Vector3.new(0, h, 0), b + Vector3.new(0, h + (if k == 1 then 0.08 else -0.06), 0)
			local mid = (p0 + p1) / 2
			local rail = CFrame.lookAt(mid, p1)
			part(into, Vector3.new(0.32, 0.38, (p1 - p0).Magnitude + 0.5), rail, if k == 1 then WOOD else WOOD_DARK, Enum.Material.Wood)
			if WINTER and k == 2 then
				lump(into, Vector3.new(0.5, 0.26, (p1 - p0).Magnitude * 0.92), rail * CFrame.new(0, 0.26, 0), SNOW, Enum.Material.Snow)
			end
		end
	end
	return true
end

-- A wooden sled: slatted red deck on two runners that curl up at the front, a tow rope, and a
-- little snow on it. About 4.5 studs long, knee high to an avatar.
local function sled(into: Model, base: CFrame, pick: number)
	local RED = Color3.fromHex(if pick < 0.5 then "#c62828" else "#1565c0")
	local RUNNER = Color3.fromHex("#5d4037")
	for _, x in { -0.85, 0.85 } do
		part(into, Vector3.new(0.18, 0.18, 4.2), base * CFrame.new(x, 0.09, 0.25), RUNNER, Enum.Material.Wood)
		-- The curl at the front: rising, then over the top.
		part(into, Vector3.new(0.18, 0.18, 0.9), base * CFrame.new(x, 0.32, -2.15) * CFrame.Angles(math.rad(50), 0, 0), RUNNER, Enum.Material.Wood)
		part(into, Vector3.new(0.18, 0.18, 0.55), base * CFrame.new(x, 0.8, -2.25) * CFrame.Angles(math.rad(-30), 0, 0), RUNNER, Enum.Material.Wood)
		-- Struts up to the deck.
		for _, z in { -1.2, 0.3, 1.8 } do
			part(into, Vector3.new(0.16, 0.42, 0.16), base * CFrame.new(x, 0.38, z), RUNNER, Enum.Material.Wood)
		end
	end
	for i = 0, 4 do
		part(into, Vector3.new(0.4, 0.12, 3.8), base * CFrame.new(-0.84 + i * 0.42, 0.64, 0.35), if i % 2 == 0 then RED else RED:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.Wood)
	end
	part(into, Vector3.new(2.1, 0.16, 0.22), base * CFrame.new(0, 0.62, -1.55), RUNNER, Enum.Material.Wood)
	-- The tow rope, lying in a loop in front.
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		part(into, Vector3.new(0.12, 0.12, 0.9), base * CFrame.new(math.cos(a) * 0.75, 0.06, -3.1 + math.sin(a) * 0.55) * CFrame.Angles(0, a + math.pi / 2, 0), Color3.fromHex("#d7c49e"), Enum.Material.Fabric)
	end
	part(into, Vector3.new(0.12, 0.12, 0.9), base * CFrame.new(0, 0.3, -2.4) * CFrame.Angles(math.rad(35), 0, 0), Color3.fromHex("#d7c49e"), Enum.Material.Fabric)
	lump(into, Vector3.new(1.0, 0.36, 1.3), base * CFrame.new(0.1, 0.76, 0.9), SNOW, Enum.Material.Snow)
end

-- One thing from MeadowLand.cell. Nil while its ground isn't there to stand on.
local function build(p: any): Model?
	local m = Instance.new("Model")
	m.Name = `Meadow{p.kind}`
	if p.kind == "fence" then
		if not fence(m, p.x, p.z, p.fx or 1, p.fz or 0, p.len or 24, p.pick) then
			m:Destroy()
			return nil
		end
		m:SetAttribute("At", Vector3.new(p.x, 0, p.z))
		return m
	end
	local y, mat = groundAt(p.x, p.z)
	if not y then
		m:Destroy()
		return nil
	end
	onSnow = mat == nil or mat == Enum.Material.Snow
	-- Feet a touch into the snow, so nothing looks set down on it.
	local base = CFrame.new(p.x, y - 0.15, p.z) * CFrame.Angles(0, p.ry, 0)
	if p.kind == "bench" then
		bench(m, base, p.pick)
	elseif p.kind == "snowman" then
		snowman(m, base, p.pick, 0.95 + p.pick * 0.25)
		if p.pick > 0.6 then
			-- And a little one beside it.
			snowman(m, base * CFrame.new(4.2, 0, 1.5) * CFrame.Angles(0, -0.5, 0), 1 - p.pick, 0.55)
		end
	elseif p.kind == "sled" then
		sled(m, base, p.pick)
		if p.pick > 0.5 then
			snowman(m, base * CFrame.new(-4.5, 0, 2.5), p.pick, 0.6)
		end
	else
		rocks(m, base, p.pick)
	end
	m:SetAttribute("At", Vector3.new(p.x, y, p.z))
	return m
end

-- (For the preview tools: one thing, built where MeadowLand puts it.)
MeadowProps._build = build

-- ---- Round the player ----------------------------------------------------------------------
type Cell = { models: { Model } }
local cells: { [string]: Cell } = {}
local queue: { { any } } = {} -- {cellKey, prop}

local function cellKey(ix: number, iz: number): string
	return `{ix},{iz}`
end

local function focus(): Vector3?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	return cam.Focus.Position
end

-- Where the focus was at the last look, for building ahead of a pan or a drive: the squares
-- round where it will be in LEAD seconds come in too, before they're on screen.
local LEAD = 1.2
local lastAt: Vector3? = nil
-- And the far part of the view: a tilted camera sees well past RADIUS on that side, where things
-- came in on screen however early they were asked for. Up to this far from the focus.
local AHEAD, AHEAD_LOW = 700, 360

-- Where the ground near the top of the screen is, at most `most` studs from the focus.
local function farView(at: Vector3, most: number): Vector3?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local size = cam.ViewportSize
	local r = cam:ViewportPointToRay(size.X / 2, size.Y * 0.12)
	local flat: Vector3
	if r.Direction.Y < -0.02 then
		local hit = r.Origin + r.Direction * ((MeadowLand.MEADOW_TOP - r.Origin.Y) / r.Direction.Y)
		flat = Vector3.new(hit.X - at.X, 0, hit.Z - at.Z)
	else
		-- (Looking out at the horizon.)
		flat = Vector3.new(r.Direction.X, 0, r.Direction.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit * most else Vector3.zero
	end
	local d = flat.Magnitude
	if d < 60 then
		return nil
	end
	return Vector3.new(at.X, 0, at.Z) + flat * (math.min(d, most) / d)
end

local function look()
	local at = focus()
	local inside = at ~= nil and math.max(math.abs(at.X), math.abs(at.Z)) < MeadowLand.REACH + 200 and at.Y < MeadowLand.MEADOW_TOP + 120
	local r = if Detail.low() then RADIUS_LOW else RADIUS
	local C = MeadowLand.CELL
	local want: { [string]: boolean } = {}
	local centres: { Vector3 } = {}
	if inside and at then
		table.insert(centres, at)
		local prev = lastAt
		if prev then
			local step = Vector3.new(at.X - prev.X, 0, at.Z - prev.Z)
			-- (A jump, like a warp or the camera's first move, isn't a pan.)
			if step.Magnitude > 2 and step.Magnitude < 600 then
				table.insert(centres, at + step * (LEAD / CHECK))
			end
		end
	end
	if inside and at then
		local far = farView(at, if Detail.low() then AHEAD_LOW else AHEAD)
		if far then
			-- (Squares overlap by a radius each step, so none are missed between.)
			local steps = math.max(1, math.ceil((far - Vector3.new(at.X, 0, at.Z)).Magnitude / r))
			for i = 1, steps do
				table.insert(centres, at:Lerp(far, i / steps))
			end
		end
	end
	lastAt = at
	local added = false
	for _, centre in centres do
		for ix = math.floor((centre.X - r) / C), math.floor((centre.X + r) / C) do
			for iz = math.floor((centre.Z - r) / C), math.floor((centre.Z + r) / C) do
				local cx, cz = (ix + 0.5) * C, (iz + 0.5) * C
				local d = math.max(math.abs(cx - centre.X), math.abs(cz - centre.Z)) - C / 2
				local k = cellKey(ix, iz)
				if d < r then
					want[k] = true
					if not cells[k] then
						local c: Cell = { models = {} }
						cells[k] = c
						for _, p in MeadowLand.cell(ix, iz, SEASON) do
							table.insert(queue, { k, p })
						end
						added = true
					end
				elseif cells[k] and d < r + KEEP then
					want[k] = true
				end
			end
		end
	end
	-- Nearest first: what's on screen now before what's coming.
	if added and at then
		local function dist(item: { any }): number
			local p = item[2]
			local x, z = (p :: any).x, (p :: any).z
			if type(x) ~= "number" or type(z) ~= "number" then
				return math.huge
			end
			return (x - at.X) ^ 2 + (z - at.Z) ^ 2
		end
		table.sort(queue, function(i1, i2)
			return dist(i1) < dist(i2)
		end)
	end
	for k, c in cells do
		if not want[k] then
			for _, m in c.models do
				FadeIn.out(m)
			end
			cells[k] = nil
		end
	end
end

-- Builds queued things a slice of a frame at a time; any whose ground isn't in yet go back on
-- the queue for the next look round.
local retry: { { any } } = {}
local function work()
	local t0 = os.clock()
	while #queue > 0 and os.clock() - t0 < BUDGET do
		local item = table.remove(queue, 1) :: { any }
		local c = cells[item[1]]
		if not c then
			continue
		end
		local m = build(item[2])
		if m then
			m.Parent = folder
			FadeIn.show(m)
			table.insert(c.models, m)
		else
			table.insert(retry, item)
		end
	end
end

-- Things whose ground has gone (a town bought the land) go too.
local function recheck()
	for _, c in cells do
		for i = #c.models, 1, -1 do
			local m = c.models[i]
			local at = m:GetAttribute("At")
			if typeof(at) == "Vector3" and not groundAt(at.X, at.Z) then
				table.remove(c.models, i)
				FadeIn.out(m)
			end
		end
	end
end

function MeadowProps.start()
	local f = Instance.new("Folder")
	f.Name = "MeadowProps"
	f.Parent = workspace
	folder = f
	ray.FilterDescendantsInstances = { f }
	local nextLook, nextCheck, nextRetry = 0, RECHECK, 2
	RunService.Heartbeat:Connect(function(dt: number)
		nextLook -= dt
		nextCheck -= dt
		nextRetry -= dt
		if nextLook <= 0 then
			nextLook = CHECK
			-- (Characters and cars aren't the ground: leave them out of the rays.)
			local skip: { Instance } = { f }
			for _, p in game:GetService("Players"):GetPlayers() do
				if p.Character then
					table.insert(skip, p.Character)
				end
			end
			ray.FilterDescendantsInstances = skip
			look()
		end
		if nextRetry <= 0 then
			nextRetry = 2
			for _, item in retry do
				table.insert(queue, item)
			end
			table.clear(retry)
		end
		if nextCheck <= 0 then
			nextCheck = RECHECK
			recheck()
		end
		if #queue > 0 then
			work()
		end
	end)
end

return MeadowProps
