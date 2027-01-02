--!strict
-- The world past the countryside, as the web game's free view shows it (Horizon.tsx): land
-- rolling out to the horizon, 15,000 studs each way, with a snowy mountain range and wind farm
-- behind the town, farmland, a railway, a highway and a distant city ahead of it, a lake between
-- wooded hills on one side and hot-air balloons over forest on the other; and over it all the
-- web game's sky, baked into skyboxes for each step of the town's day (Horizon.sky, which
-- DayNight calls with the clock).
--
-- The land is the web game's own, converted by tools/models/build.mjs ("horizon:land" in
-- Shared.Models.Scenery), and drawn here on the client round this player's town only. Its meshes
-- load after everything else (Builder.loadLate), so it appears a little after the town does. The
-- wind turbines' rotors and the balloons are left out of it and moved here (Horizon.movers).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Scenery = require(Models:WaitForChild("Scenery")) :: any
local SkyImages = require(Models:WaitForChild("SkyImages")) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local weather = require(Game:WaitForChild("weather")) :: any
local ClockShift = require(script.Parent.ClockShift)
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local FacadeShape = require(Shared:WaitForChild("Facades")) :: any
local Crowns = require(Shared:WaitForChild("Crowns")) :: any
local TowerLooks = require(Shared:WaitForChild("TowerLooks")) :: any
local WallArt = require(Shared:WaitForChild("WallArt")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Facades = require(script.Parent.Facades)
local Detail = require(script.Parent.Detail)
local FadeIn = require(script.Parent.FadeIn)

local Horizon = {}

local LAND = "horizon:land"
-- The countryside's far copy (tools/landfar): its hills, fields and forests, under the real Terrain.
local LANDSCAPE = "horizon:landscape"
-- Its trees' far copies (simple cones), a mesh per LANDTREES_CELL-stud square, hidden round the
-- camera (FarTrees), where the real trees (server/Landscape's, client/Farmland's) stand: up close
-- a far copy alone, before or without its real tree, stood out as a crude cone pair.
local LANDTREES = "horizon:landtrees"

-- Every mesh the far land needs, by key (of names: LAND and LANDSCAPE by default). The far trees
-- (LANDTREES) aren't waited for: on 2026-12-14 most of their meshes failed to upload, the wait
-- never ended and servers drew no far land or skyline at all (Kegan: "What happened to the
-- horizon"). They're drawn only once all of theirs are here (haveAll).
local function meshKeys(names: { string }?): { string }
	local keys, seen = {}, {}
	for _, name in names or { LAND, LANDSCAPE } do
		for _, p in Scenery.MODELS[name] or {} do
			local key = p[13]
			if p[1] == "m" and type(key) == "string" and not seen[key] then
				seen[key] = true
				table.insert(keys, key)
			end
		end
	end
	return keys
end

-- Whether the server has shared every mesh of model name (no box stand-ins).
local function haveAll(name: string): boolean
	local library = ReplicatedStorage:FindFirstChild("MeshLibrary")
	if not library then
		return false
	end
	for _, key in meshKeys({ name }) do
		if not library:FindFirstChild(key) then
			return false
		end
	end
	return true
end

-- Waits (up to timeout seconds) until the server has shared every mesh of the far land, and says
-- whether it did: a model built with some missing would leave holes in the hills for good.
local function waitForMeshes(timeout: number): boolean
	local library = ReplicatedStorage:WaitForChild("MeshLibrary", timeout)
	if not library then
		return false
	end
	local keys = meshKeys()
	local deadline = os.clock() + timeout
	while os.clock() < deadline do
		local missing = false
		for _, key in keys do
			if not library:FindFirstChild(key) then
				missing = true
				break
			end
		end
		if not missing then
			return true
		end
		task.wait(1)
	end
	return false
end

-- Other players' towns stand on their own lots, 4,500 studs apart, which is out among this
-- town's hills: their meadows (always streamed in) would show through as flat green squares, so
-- they're hidden here, as is the place's spare Ground block when it isn't under this town.
local function hideOthers(mine: Folder)
	local function hide(m: Instance)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			end
		end
		m.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			end
		end)
	end
	local towns = mine.Parent :: Instance
	local function check(f: Instance)
		-- (In the shared world the far land stays past the world's ground, and the neighbours'
		-- land is part of the world.)
		if f ~= mine and not workspace:FindFirstChild("World") then
			local meadow = f:WaitForChild("Meadow", 30)
			if meadow then
				hide(meadow)
			end
		end
	end
	for _, f in towns:GetChildren() do
		task.spawn(check, f)
	end
	towns.ChildAdded:Connect(check)
	local ground = workspace:FindFirstChild("Ground")
	local origin: Vector3 = mine:GetAttribute("Origin") :: any
	if ground and ground:IsA("BasePart") and (ground.Position - origin).Magnitude > 1000 then
		ground.LocalTransparencyModifier = 1
	end
end

-- In the shared world (server/World) the land round a town is the world's own ground, roads and
-- neighbours, out to the ground's edge. The far land is drawn round the world's middle instead:
-- tools/models/export.test.tsx pushes it out to start at that edge (its inner rim, flat and just
-- under the meadow, lies along the ground's edge and the hills rise from there), so nothing of it
-- lies on the world's ground and there's land all the way out under the hills.
-- Under the seam between the world's ground and the far land, a flat frame of meadow, well below
-- both, so no sky shows between them. Well below the far land's lakes and sea too, which lie flat
-- at -14: at -14 itself the apron flickered through the water in blue stripes.
local APRON_TOP = -24
local APRON_IN, APRON_OUT = 500, 900

-- How far (studs, each way from its middle) the shared world's ground reaches, or nil outside it.
-- As server/World works it out (its Reach attribute): half a plot past the last ring, and the
-- countryside's width (World.OUTSKIRTS) more.
local function worldReach(): number?
	local world = workspace:FindFirstChild("World")
	local reach = world and world:GetAttribute("Reach")
	return if type(reach) == "number" then reach else nil
end

-- The frame of meadow under the seam, from APRON_IN inside the ground's edge to APRON_OUT past
-- it, in pieces of at most 2,000 studs.
local function apron(parent: Instance, origin: Vector3, reach: number)
	local inner, outer = reach - APRON_IN, reach + APRON_OUT
	local width = outer - inner
	local world = workspace:FindFirstChild("World")
	local color = Color3.fromHex("#8c9a43")
	local ground = world and world:FindFirstChild("Meadow", true)
	if ground and ground:IsA("BasePart") then
		color = ground.Color
	end
	local function piece(cx: number, cz: number, sx: number, sz: number)
		local p = Instance.new("Part")
		p.Name = "Apron"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.Color = color
		p.Size = Vector3.new(sx, 2, sz)
		p.CFrame = CFrame.new(origin + Vector3.new(cx, APRON_TOP - 1, cz))
		p.Parent = parent
	end
	-- Each side runs the frame's whole length on x (north and south) or between them on z.
	local n = math.ceil(outer * 2 / 2000)
	local each = outer * 2 / n
	for i = 0, n - 1 do
		local along = -outer + (i + 0.5) * each
		for _, sd in { -1, 1 } do
			piece(along, sd * (inner + width / 2), each, width)
		end
	end
	local m = math.ceil(inner * 2 / 2000)
	local step = inner * 2 / m
	for i = 0, m - 1 do
		local along = -inner + (i + 0.5) * step
		for _, sd in { -1, 1 } do
			piece(sd * (inner + width / 2), along, width, step)
		end
	end
end

-- Draws the far land round a town whose middle is at origin, into parent. reach: the shared
-- world's ground reaches that far each way from origin; the far land starts past it.
-- noLandscape: leave out the countryside's far copy (see Horizon.start).
function Horizon.draw(origin: Vector3, parent: Instance, reach: number?, noLandscape: boolean?): Model?
	local land = Builder.build(LAND)
	if not land then
		return nil
	end
	-- (Only in the shared world, round its middle: the countryside lies round it.)
	local landscape = if reach and not noLandscape and Scenery.MODELS[LANDSCAPE] then Builder.build(LANDSCAPE) else nil
	if landscape then
		for _, d in landscape:GetChildren() do
			d:SetAttribute("Landscape", true) -- (revealWhole fades these in the first time)
			d.Parent = land
		end
		landscape:Destroy()
		-- (Kept together under FarTrees, which Horizon.farTrees shows only away from the camera.)
		local trees = if Scenery.MODELS[LANDTREES] and haveAll(LANDTREES) then Builder.build(LANDTREES) else nil
		if trees then
			trees.Name = "FarTrees"
			for _, d in trees:GetDescendants() do
				if d:IsA("BasePart") then
					-- (Hidden until the first look round the camera, which dissolves in the ones away
					-- from it; each square right under FarTrees.)
					d.Transparency = 0
					d.LocalTransparencyModifier = 1
					d:SetAttribute("FarHidden", true)
					d.Parent = trees
				end
			end
			trees.Parent = land
		end
	end
	for _, d in land:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	land:PivotTo(CFrame.new(origin))
	if reach then
		apron(land, origin, reach)
	end
	land.Parent = parent
	return land
end

-- ---- What moves: the wind farm's rotors and the hot-air balloons ------------------------------
-- Built from plain parts here (Horizon.tsx's shapes, web units x 10) and moved every frame the
-- way the web game moves them: about fifty anchored parts in one BulkMoveTo, cheap on phones.

local TAU = 2 * math.pi
local WHITE = Color3.fromHex("#f2f4f5")
local BLADE = 300 -- studs, the web's 30

-- Horizon.tsx BALLOONS: angle round the town, distance, height, colour, drift speed.
local A_WOODS, A_LAKE = -math.pi / 4, 3 * math.pi / 4
local BALLOONS = {
	{ a = A_WOODS - 0.25, r = 3300, y = 950, c = "#e53935", v = 0.012 },
	{ a = A_WOODS + 0.1, r = 4200, y = 1200, c = "#fdd835", v = -0.009 },
	{ a = A_WOODS + 0.42, r = 3000, y = 800, c = "#1e88e5", v = 0.01 },
	{ a = A_LAKE - 0.5, r = 3800, y = 1100, c = "#8e24aa", v = -0.011 },
}

local function part(parent: Instance, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Parent = parent
	return p
end

type Piece = { part: BasePart, at: CFrame }

-- Builds the rotors and balloons round a town whose middle is at origin, into parent, and
-- returns a function that moves them on: dt seconds since the last call, t since they appeared.
function Horizon.movers(origin: Vector3, parent: Instance): (dt: number, t: number) -> ()
	local folder = Instance.new("Folder")
	folder.Name = "HorizonMovers"
	folder.Parent = parent
	local turbines = Scenery.TURBINES or {}

	-- Three blades round a hub, turning about the rotor's own z (Horizon.tsx WindFarm), each
	-- rotor starting from its own angle.
	local rotors: { { Piece } } = {}
	local spins: { number } = {}
	for i, t in turbines do
		local pieces: { Piece } = {}
		for b = 0, 2 do
			table.insert(pieces, {
				part = part(folder, Vector3.new(24, BLADE, 6), WHITE),
				at = CFrame.Angles(0, 0, b / 3 * TAU) * CFrame.new(0, BLADE / 2 + 10, 0),
			})
		end
		table.insert(pieces, { part = part(folder, Vector3.new(46, 46, 46), WHITE, Enum.PartType.Ball), at = CFrame.identity })
		rotors[i] = pieces
		spins[i] = t[5] * TAU
	end

	-- An envelope, a white band under it and a basket hanging below.
	local balloons: { { Piece } } = {}
	local flock = Instance.new("Folder")
	flock.Name = "Balloons"
	flock.Parent = folder
	for i, b in BALLOONS do
		local envelope = part(flock, Vector3.new(180, 220, 180), Color3.fromHex(b.c))
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = envelope
		balloons[i] = {
			{ part = envelope, at = CFrame.identity },
			{
				part = part(flock, Vector3.new(40, 157, 157), Color3.new(1, 1, 1), Enum.PartType.Cylinder),
				at = CFrame.new(0, -55, 0) * CFrame.Angles(0, 0, math.pi / 2),
			},
			{ part = part(flock, Vector3.new(32, 26, 32), Color3.fromHex("#8d6e63")), at = CFrame.new(0, -150, 0) },
		}
	end

	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	local flying = true
	return function(dt: number, t: number)
		local w = weather.weatherNow()
		local n = 0
		local function place(pieces: { Piece }, cf: CFrame)
			for _, p in pieces do
				n += 1
				parts[n] = p.part
				cframes[n] = cf * p.at
			end
		end
		-- The rotors face the town together and turn faster in a breeze.
		local speed = 0.9 + w.wind * 2.2
		for i, tb in turbines do
			spins[i] += math.min(dt, 0.1) * speed * (0.85 + tb[5] * 0.3)
			place(rotors[i], CFrame.new(origin + Vector3.new(tb[1], tb[2], tb[3])) * CFrame.fromEulerAnglesYXZ(0, tb[4], spins[i]))
		end
		-- The balloons only fly in fair weather, by day.
		local night = clock.nightAmount(clock.dayPhase(ClockShift.now()))
		local fly = night < 0.5 and w.rain < 0.2 and w.snow < 0.2 and w.wind < 0.6
		if fly ~= flying then
			flying = fly
			flock.Parent = if fly then folder else nil
		end
		if fly then
			for i, b in BALLOONS do
				local k = i - 1
				local a = b.a + math.sin(t * b.v * 3 + k) * 0.08 + t * b.v * 0.1
				local at = origin + Vector3.new(math.cos(a) * b.r, b.y + math.sin(t * 0.3 + k * 2) * 40, math.sin(a) * b.r)
				place(balloons[i], CFrame.new(at) * CFrame.Angles(0, t * 0.05 + k, 0))
			end
		end
		for j = #parts, n + 1, -1 do
			parts[j] = nil
			cframes[j] = nil
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ---- The far city -----------------------------------------------------------------------------
-- Horizon.tsx City: towers tallest in the middle, stepping back in tiers, low blocks round their
-- feet, and red aircraft-warning lamps on the tall roofs and spires (real-sized up close). Built here from plain parts (Scenery.CITY, about 200) rather than baked into the land, so
-- each tower wears the web's window picture (Catalog.TEXTURES tower) tiled four windows across
-- and eight floors up, and after dark about half its windows light up (towerGlow, drawn unlit
-- through a SurfaceGui), fading in with the dusk as the web's emissive windows do. Only the faces
-- turned towards the world get windows: the far sides are never seen.

-- Masses shorter than this (studs) get no windows or caps (every storey of Velora's podiums does).
local CITY_WINDOWS_FROM = 12
-- Lit windows only on towers at least this tall (studs), on faces turned at least this much
-- towards the town (the dot of their outward normal with the way to it): about 150 of them.
local CITY_GLOW_FROM = 100
local CITY_GLOW_FACING = 0.15
-- Red warning lamps on buildings whose roof is at least this high over the street (studs).
local LAMPS_FROM = 220
-- A lamp's lens: its real size (studs) up close; past that it grows this much a stud away, so it
-- stays a dot about 3 pixels across, up to LAMP_FAR.
local LAMP_NEAR, LAMP_PER_STUD, LAMP_FAR = 1.5, 0.0038, 14
-- The line of light round a tall tower's crown (CROWN_H studs high): its colours after dark (not pale
-- ones, which burn out to white), and the metal it is by day.
local CROWN_H = 1.3
local CROWN_WARM, CROWN_COOL = Color3.fromHex("#d98a2b"), Color3.fromHex("#3f86c9")
local CROWN_DAY = Color3.fromHex("#7d868c")
-- Window pictures drawn at this many pixels a stud (a SurfaceGui's canvas).
local CITY_PPS = 0.5
-- How see-through the sky in the towers' glass is at its strongest (client side, by day).
local SKY_CLEAR = 0.1

-- Builds the city round a town whose middle is at origin, into parent, and returns a function to
-- call every frame (t: seconds since it appeared) that blinks its lights and lights its windows.
-- The towers are Velora City's (shared/Metro): the web skyline rebuilt on a street grid, so it
-- can be driven. They're solid, and wear windows on every side (the city's streets go all round
-- them), tiled to whole windows about a storey (shared/Facades.CELL) a side (the web's 140 reads
-- as giant windows from the street); up close client/Facades builds real ones in their place.

-- hollow: in the shared world, where client/Farmland builds the towers' street floors (shops).
function Horizon.city(origin: Vector3, parent: Instance, hollow: boolean?): (t: number) -> ()
	local rows = Metro.towers(hollow)
	local folder = Instance.new("Folder")
	folder.Name = "HorizonCity"
	local textures = Catalog.TEXTURES or {}
	local day, glow = textures.tower, textures.towerGlow
	local hasDay = day and day.image ~= 0
	local hasGlow = glow and glow.image ~= 0
	local low = Detail.low()
	local snowy = Catalog.SEASON == "winter"
	local panes: { Texture } = {}
	-- Each window picture's face (its middle and outward normal): on phones and low graphics
	-- settings a picture on a face turned away from the camera is taken off (it can't be seen: a
	-- texture shows only from in front), about half the skyline's pictures at any moment.
	local paneFaces: { { tex: Texture, part: BasePart, at: Vector3, n: Vector3, on: boolean } } = {}
	local glows: { SurfaceGui } = {}
	local skies: { Texture } = {} -- the sky in the towers' glass
	-- (Each lot's highest roof, by its seed, and the spires: where the red lights go.)
	local roofs: { [any]: { cf: CFrame, size: Vector3, lift: number, out: number, foot: number, cool: boolean, seed: number, hex: string } } = {}
	local spires: { { cf: CFrame, size: Vector3 } } = {}
	local boxes: { { cf: CFrame, size: Vector3 } } = {}
	-- (How high each lot goes: only its top roof has the full edge, see below.)
	local peak: { [any]: number } = {}
	for k, r in rows do
		if r[4] >= 12 or r[6] >= 12 then
			peak[r[9] or k] = math.max(peak[r[9] or k] or 0, r[2] + r[5] / 2)
		end
	end
	for k, r in rows do
		local size = Vector3.new(r[4], r[5], r[6])
		local cf = CFrame.new(origin + Vector3.new(r[1], r[2], r[3])) * CFrame.fromEulerAnglesYXZ(0, r[7], 0)
		local colour = Color3.fromHex(r[8])
		local p = part(folder, size, colour)
		p.Name = "Tower"
		p.CFrame = cf
		p.CanCollide = true
		p.CanQuery = true
		table.insert(boxes, { cf = cf, size = size })
		-- (A spire on a tall tower's roof: plain dark steel. Windows tiled on an 8-stud face lit up
		-- after dark as one thin bright streak standing over the skyline.)
		if size.X < 12 and size.Z < 12 then
			if Crowns.BY[r[9]] then
				p:Destroy() -- (its own crown has a needle: shared/Crowns)
				table.remove(boxes)
				continue
			end
			p.Name = "Spire"
			p.Color = Color3.fromHex("#37474f")
			p.Material = Enum.Material.Metal
			table.insert(spires, { cf = cf, size = size })
			continue
		end
		if size.Y < CITY_WINDOWS_FROM then
			continue
		end
		-- (A low street's core behind its shops' own buildings, shared/Metro rowBuildings: windows,
		-- but no cornice: it would stick out through those buildings.)
		local plain = r[10] == true
		-- Its roof's edge, standing out past the real windows' skin up close (inside it, it vanished):
		-- a stone cornice on stone and brick buildings, a slim metal parapet on the others; and the
		-- roof on top, dark gravel (not on phones and low graphics: seen from above only).
		local style = FacadeShape.style(if type(r[9]) == "number" then r[9] else k, r[8])
		local _, cv = FacadeShape.fit(size.Y)
		local stone = style.crown == "cornice"
		local out = FacadeShape.PROUD + (if stone then 1.8 else 1)
		-- (Its foot in the band over the top floor's windows, so it never cuts them.)
		local foot = size.Y / 2 - (1 - style.t) * cv * 0.7
		-- (A lower roof's edge stays under the sills of the floor beside or over it: higher, it cut
		-- across those windows.)
		local highest = r[2] + r[5] / 2 > (peak[r[9] or k] or 0) - 1
		local top = size.Y / 2 + (if highest then Metro.CAP - 0.3 else math.min(Metro.CAP - 0.3, style.b * cv - 0.35))
		local lift = top - 4
		-- (On phones a bay goes without one; a shallow one never gets a roof deck of its own.)
		if not plain and not (low and r[11]) and not r[13] then
			local h, s, v = colour:ToHSV()
			local cap = part(folder, Vector3.new(size.X + out * 2, top - foot, size.Z + out * 2), if stone then Color3.fromHSV(h, s * 0.7, math.min(1, v * 0.9)) else Color3.fromHSV(h, s * 0.7, math.min(0.62, v * 0.8)))
			cap.Name = "Cornice"
			cap.Material = if stone then Enum.Material.Limestone else Enum.Material.Metal
			cap.CFrame = cf * CFrame.new(0, (foot + top) / 2, 0)
		end
		if (plain or not (low or r[12])) and not r[13] then
			-- (A low street's core gets one too, over its own walls: on phones as well, its roof would
			-- be bare brick.)
			local over = if plain then Vector3.new(size.X - 0.1, 0.3, size.Z - 0.1) else Vector3.new(size.X + out * 2 - 3, 0.3, size.Z + out * 2 - 3)
			local deck = part(folder, over, if snowy then Color3.fromHex("#e8eef2") else Color3.fromHex("#6a6d6e"))
			deck.Name = "RoofDeck"
			deck.Material = if snowy then Enum.Material.Snow else Enum.Material.Concrete
			deck.CastShadow = false
			deck.CFrame = cf * CFrame.new(0, (if plain then size.Y / 2 else top) + 0.15, 0)
		end
		-- Its look from the street (shared/TowerLooks): ribs, crosses, slabs or bands over its windows.
		local dress = r[14]
		local looks = dress and TowerLooks.of(r[9], style.name)
		if looks then
			for _, c in TowerLooks.pieces(looks, size.X, size.Z, size.Y, style, r[8], dress.top and not Crowns.BY[r[9]], dress.homes, low) do
				local q = part(folder, Vector3.new(c.w, c.h, c.d), Color3.fromHex(c.c))
				-- (Over the roof it goes with the crowns: client/Lifts clears those for the roof terrace.)
				q.Name = if c.over then "TowerCrown" else "TowerLook"
				q.Material = (Enum.Material :: any)[c.m]
				local turn = if c.face == 1 then math.pi elseif c.face == 2 then 0 elseif c.face == 3 then -math.pi / 2 else math.pi / 2
				local deep = if c.face <= 2 then size.Z / 2 else size.X / 2
				q.CFrame = cf * CFrame.Angles(0, turn, 0) * CFrame.new(c.x, c.y - size.Y / 2, deep + c.z) * CFrame.Angles(0, 0, c.rz or 0)
			end
		end
		local key = r[9] or k
		local best = roofs[key]
		if not best or cf.Y + size.Y / 2 > best.cf.Y + best.size.Y / 2 then
			roofs[key] = { cf = cf, size = size, lift = lift + 4, out = out, foot = foot, cool = not stone and style.name ~= "bronze", seed = if type(r[9]) == "number" then r[9] else k, hex = r[8] }
		end
		local toTown = (origin - cf.Position) * Vector3.new(1, 0, 1)
		toTown = if toTown.Magnitude > 0 then toTown.Unit else Vector3.zAxis
		-- The window picture, fitted to whole windows, and real windows up close (client/Facades).
		-- (A bay out of a tower's front, shared/Metro's relief: its back is inside the wall behind it.)
		local bay: { number }? = r[11]
		-- (On phones only its front lights up at night from far off, not its two narrow sides.)
		local hidden: Enum.NormalId?, ahead: Enum.NormalId? = nil, nil
		if bay then
			local N = Enum.NormalId
			local back
			if bay[1] ~= 0 then
				ahead, back = if bay[1] > 0 then N.Right else N.Left, if bay[1] > 0 then N.Left else N.Right
			else
				ahead, back = if bay[2] > 0 then N.Back else N.Front, if bay[2] > 0 then N.Front else N.Back
			end
			hidden = if r[12] then back else nil
		end
		for _, side in Facades.dress(p, if hasDay then day else nil, colour, r[9] or k, hidden) do
			local face = side.face
			local normal = cf:VectorToWorldSpace(Vector3.fromNormalId(face))
			if side.texture then
				-- (The plain windows fade after dark, leaving the lit ones; a style's own stay, dark
				-- glass in a dark wall.)
				if not side.own then
					table.insert(panes, side.texture)
				end
				-- (Glass takes on more of the sky the higher it goes: pale with cloud at the top of the lot,
				-- its own colour at the street. By day; not on phones and low graphics.)
				local sky = WallArt["sky-rise"]
				if (dress or bay) and style.wall == "Metal" and not low and sky and sky.image ~= 0 then
					local high = math.max(TowerLooks.FROM, if dress then dress.high else 0, (peak[r[9] or k] or 0) - Metro.Y)
					local rise = Instance.new("Texture")
					rise.Name = "SkyRise"
					rise.Face = face
					Pictures.set(rise, "Texture", sky.image)
					rise:SetAttribute("Image", sky.name)
					rise.StudsPerTileU = 420
					rise.StudsPerTileV = high
					rise.OffsetStudsU = (r[9] or k) * 97 % 420
					rise.OffsetStudsV = math.max(0, high - (r[2] + r[5] / 2 - Metro.Y))
					rise.ZIndex = 2
					rise.Transparency = SKY_CLEAR
					rise.Parent = p
					table.insert(skies, rise)
				end
				local half = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then size.X / 2 else size.Z / 2
				table.insert(paneFaces, { tex = side.texture, part = p, at = cf.Position + normal * half, n = normal, on = true })
			end
			local facing = normal:Dot(toTown)
			-- (Lit windows on the faces looking the town's way, on the taller towers only: each is
			-- a SurfaceGui, drawn only after dark, tiled to the same windows.)
			-- (The same picture client/Facades puts on faces near the camera, and the windows it
			-- builds up close light these very rooms.)
			if hasGlow and face ~= hidden and not (low and bay and face ~= ahead) and facing >= CITY_GLOW_FACING and size.Y >= CITY_GLOW_FROM then
				local gui = Facades.glowPicture(p, face, side.cu, side.cv, side.seed, CITY_PPS, side.style)
				if gui then
					gui:SetAttribute("Skyline", true)
					table.insert(glows, gui)
				end
			end
		end
	end
	-- Red aircraft-warning lights, as on real towers: a small lamp on two opposite corners of
	-- each tall building's cornice and one on the tip of each spire, all slowly pulsing together.
	-- (They used to be 30 to 44-stud red balls floating over the roofs: from the street they read
	-- as huge red spotlights.) A lamp is its real size (a lens about a stud and a half) up close,
	-- and grows with distance to stay a small dot a few pixels across seen from the far land.
	local crowns: { { part: BasePart, colour: Color3, day: Color3? } } = {}
	local lamps: { BasePart } = {}
	local lampFoot: { CFrame } = {}
	local function inside(at: Vector3): boolean
		for _, b in boxes do
			local o = b.cf:PointToObjectSpace(at)
			if math.abs(o.X) < b.size.X / 2 + 1 and math.abs(o.Y) < b.size.Y / 2 + 1 and math.abs(o.Z) < b.size.Z / 2 + 1 then
				return true
			end
		end
		return false
	end
	local red = Color3.fromHex("#ff2a1f")
	local redDay = Color3.fromHex("#8e2a24") -- (an unlit lens by day)
	local steel = Color3.fromHex("#263238")
	local function lamp(foot: CFrame)
		local housing = part(folder, Vector3.new(0.9, 1.4, 1.4), steel, Enum.PartType.Cylinder)
		housing.Name = "WarningLampBase"
		housing.Material = Enum.Material.Metal
		housing.CFrame = foot * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local lens = part(folder, Vector3.new(LAMP_NEAR, LAMP_NEAR, LAMP_NEAR), red, Enum.PartType.Ball)
		lens.Name = "WarningLamp"
		lens.Material = Enum.Material.Neon
		local seat = foot * CFrame.new(0, 0.9, 0)
		lens.CFrame = seat * CFrame.new(0, LAMP_NEAR / 2 - 0.2, 0)
		table.insert(lamps, lens)
		table.insert(lampFoot, seat)
	end
	for _, roof in roofs do
		local top = roof.cf.Y + roof.size.Y / 2 - Metro.Y
		if top < LAMPS_FROM then
			continue
		end
		-- A line of light round its crown, under the cornice: after dark only (by day a metal band).
		local band = part(folder, Vector3.new(roof.size.X + roof.out * 2 - 0.7, CROWN_H, roof.size.Z + roof.out * 2 - 0.7), CROWN_DAY)
		band.Name = "CrownLight"
		band.Material = Enum.Material.Metal
		band.CastShadow = false
		band.CFrame = roof.cf * CFrame.new(0, roof.foot - CROWN_H / 2 + 0.2, 0)
		table.insert(crowns, { part = band, colour = if roof.cool then CROWN_COOL else CROWN_WARM })
		-- (Two opposite corners, an inset in from the cornice's outer edge; which pair by its seed.)
		local flip = if roof.seed % 2 == 0 then 1 else -1
		local ix, iz = roof.size.X / 2 + roof.out - 1.6, roof.size.Z / 2 + roof.out - 1.6
		for _, sgn in { 1, -1 } do
			local foot = roof.cf * CFrame.new(sgn * ix, roof.lift, sgn * flip * iz)
			if not inside(foot.Position + Vector3.new(0, 1, 0)) then
				lamp(foot)
			end
		end
	end
	-- The landmark towers' own tops (shared/Crowns), on their roofs' cornices.
	for _, roof in roofs do
		local kind = Crowns.BY[roof.seed]
		if not kind then
			continue
		end
		local style = FacadeShape.style(roof.seed, roof.hex)
		local top = roof.cf * CFrame.new(0, roof.lift, 0)
		local pieces, tip = Crowns.pieces(kind, roof.size.X, roof.size.Z, roof.hex, style.wall, low)
		if tip > 0 then
			lamp(top * CFrame.new(0, tip, 0))
		end
		for _, c in pieces do
			local shape = if c.s == "Cylinder" then Enum.PartType.Cylinder elseif c.s == "Ball" then Enum.PartType.Ball elseif c.s == "Wedge" or c.s == "Face" then Enum.PartType.Wedge else nil
			local q = part(folder, Vector3.new(c.w, c.h, c.d), Color3.fromHex(c.c), shape)
			q.Name = "TowerCrown"
			q.Material = (Enum.Material :: any)[c.m]
			if c.m == "Glass" then
				q.Reflectance = 0.18
			end
			q.CFrame = top * Crowns.frame(c)
			if c.lit then
				table.insert(crowns, { part = q, colour = Color3.fromHex(c.lit), day = q.Color })
			end
		end
	end
	for _, sp in spires do
		lamp(sp.cf * CFrame.new(0, sp.size.Y / 2, 0))
	end
	folder.Parent = parent

	local lit = -1
	local lampsLit: boolean? = nil
	local sizedNight = -1
	local camera = workspace.CurrentCamera
	local shown = -1
	local sized = -math.huge
	local faced = -math.huge
	local function face(eye: Vector3?)
		for _, pf in paneFaces do
			-- (A little past edge-on still counts as facing: no picture pops as a face turns.)
			local want = eye == nil or pf.n:Dot(eye - pf.at) > -8
			if want ~= pf.on then
				pf.on = want
				pf.tex.Parent = if want then pf.part else nil
			end
		end
	end
	return function(t: number)
		-- (Phones: the pictures on faces turned away taken off, twice a second.)
		if t - faced > 0.5 then
			faced = t
			local cam = workspace.CurrentCamera
			face(if cam and Detail.low() then cam.CFrame.Position else nil)
		end
		-- The windows light as the web's do: with the night, and a little under heavy cloud. The
		-- warning lamps follow the same dusk: by day each is just its small red lens (no glow, its
		-- real size), so no field of red dots hangs over the skyline in sunshine; after dark it
		-- glows, pulses and grows with distance to stay a dot a few pixels across.
		local want = Facades.glowLevel()
		local lampNight = math.clamp((want - 0.15) / 0.5, 0, 1)
		local glowing = lampNight > 0
		if glowing ~= lampsLit then
			lampsLit = glowing
			for _, l in lamps do
				l.Material = if glowing then Enum.Material.Neon else Enum.Material.SmoothPlastic
				l.Color = if glowing then red else redDay
			end
			for _, c in crowns do
				c.part.Material = if glowing then Enum.Material.Neon else Enum.Material.Metal
				c.part.Color = if glowing then c.colour else c.day or CROWN_DAY
			end
		end
		-- A slow soft pulse (about 3 s), never a hard on and off (after dark only).
		local glow = math.clamp((math.sin(t * 2.1) + 0.35) * 1.6, 0, 1)
		glow = glow * glow * (3 - 2 * glow)
		local fade = math.floor((1 - glow) * 0.85 * lampNight * 40 + 0.5) / 40
		if fade ~= shown then
			shown = fade
			for _, l in lamps do
				l.Transparency = fade
			end
		end
		-- (Sizes follow the camera a few times a second.)
		if camera and (t - sized > 0.25 or lampNight ~= sizedNight) then
			sized = t
			sizedNight = lampNight
			local eye = camera.CFrame.Position
			for i, l in lamps do
				local seat = lampFoot[i]
				local d = (seat.Position - eye).Magnitude
				local across = LAMP_NEAR + (math.clamp(d * LAMP_PER_STUD, LAMP_NEAR, LAMP_FAR) - LAMP_NEAR) * lampNight
				if math.abs(across - l.Size.X) > 0.05 * across then
					l.Size = Vector3.new(across, across, across)
					l.CFrame = seat * CFrame.new(0, across / 2 - 0.2, 0)
				end
			end
		end
		if want == lit then
			return
		end
		lit = want
		for _, tex in skies do
			tex.Transparency = SKY_CLEAR + (1 - SKY_CLEAR) * want
		end
		for _, tex in panes do
			tex.Transparency = want * 0.6
		end
		for _, gui in glows do
			Facades.setGlow(gui, want)
		end
	end
end

-- ---- Far trees: shown only away from the camera ---------------------------------------------
-- A far tree square is hidden while the camera is within FAR_TREES_HIDE studs of it (its nearest
-- edge, along the ground): out to there the real trees are drawn (instance streaming sends the
-- countryside's within 1,024 studs and at least 256; client/Farmland draws the fields' within
-- 1,000), so a far copy is never seen up close. Looked at every FAR_TREES_EVERY seconds.
local FAR_TREES_HIDE = 350
local FAR_TREES_EVERY = 0.25
local FAR_TREES_FADE = 0.9 -- seconds a square takes to dissolve in or out

-- Whether a far tree square (a part, axis-aligned) should show for a camera at eye.
function Horizon.farTreeShows(part: BasePart, eye: Vector3): boolean
	local p, half = part.CFrame.Position, part.Size / 2
	local dx = math.max(0, math.abs(eye.X - p.X) - half.X)
	local dz = math.max(0, math.abs(eye.Z - p.Z) - half.Z)
	return dx * dx + dz * dz > FAR_TREES_HIDE * FAR_TREES_HIDE
end

local farWait = 0
local function farTrees(land: Model?, dt: number)
	farWait -= dt
	if farWait > 0 or not land then
		return
	end
	farWait = FAR_TREES_EVERY
	local trees = land:FindFirstChild("FarTrees")
	local camera = workspace.CurrentCamera
	if not trees or not camera then
		return
	end
	local eye = camera.CFrame.Position
	for _, d in trees:GetChildren() do
		if d:IsA("BasePart") then
			-- (Dissolving in and out over FAR_TREES_FADE rather than switching: client/FadeIn.)
			local hide = not Horizon.farTreeShows(d, eye)
			if (d:GetAttribute("FarHidden") == true) ~= hide then
				d:SetAttribute("FarHidden", hide)
				if hide then
					FadeIn.hide(d, FAR_TREES_FADE)
				else
					FadeIn.show(d, FAR_TREES_FADE)
				end
			end
		end
	end
end

-- A MeshPart shows nothing until its mesh has downloaded. On a player's first visit (nothing
-- downloaded yet) the far land's ~1,250 meshes took 5-10 s after the loading screen to come in, so
-- the mountain range filled in piece by piece with pale gaps along the skyline (Studio, 2026-12-23,
-- empty download cache; asking for them sooner didn't help). So a new copy's meshes are hidden
-- until every one is in (or REVEAL_WAIT seconds), then shown together: faded in over REVEAL_FADE
-- the first time. (Studio, 2026-12-23: all in and faded in ~10 s after it's drawn on a first
-- visit, ~2.3 s on a device that has played before, never a partial range; the fade costs ~2 ms a
-- frame for its 0.8 s.)
-- Its plain parts (the meadow apron) show straight away; the far trees keep their own show/hide.
local REVEAL_WAIT = 15
local REVEAL_FADE = 0.8
-- fade: "all" the first time; "landscape" when only the countryside's copy is new (the rest swaps for
-- the old copy where it stands); nil for a plain swap. swap takes the old copy away.
local function revealWhole(model: Model, fade: string?, swap: () -> ())
	local trees = model:FindFirstChild("FarTrees")
	local parts: { BasePart } = {}
	local pending: { [string]: boolean } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not (trees and d:IsDescendantOf(trees)) then
			if d:IsA("MeshPart") then
				table.insert(parts, d)
				if d.MeshId ~= "" then
					pending[d.MeshId] = true
				end
			elseif fade ~= "all" then
				-- (Behind the old copy, its plain parts would lie in the very same places and flicker.)
				table.insert(parts, d)
			end
		end
	end
	local function check()
		for id in pending do
			local ok, status = pcall(ContentProvider.GetAssetFetchStatus, ContentProvider, id)
			-- (A mesh that failed or timed out won't come: not waited for.)
			if not ok or status == Enum.AssetFetchStatus.Success or status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
				pending[id] = nil
			end
		end
		return next(pending) == nil
	end
	if check() and fade ~= "landscape" then
		swap()
		return
	end
	for _, p in parts do
		p.LocalTransparencyModifier = 1
	end
	-- (Asked for outright too, in case hidden parts aren't fetched on their own.)
	task.spawn(function()
		local ask: { Instance } = {}
		for _, p in parts do
			if p:IsA("MeshPart") and pending[p.MeshId] then
				table.insert(ask, p)
			end
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, ask)
	end)
	local deadline = os.clock() + REVEAL_WAIT
	while not check() and os.clock() < deadline and model.Parent do
		task.wait(0.3)
	end
	if fade ~= "all" then
		local new: { BasePart } = {}
		for _, p in parts do
			if fade == "landscape" and p:GetAttribute("Landscape") then
				table.insert(new, p)
			else
				p.LocalTransparencyModifier = 0
			end
		end
		parts = new
	end
	swap()
	if #parts == 0 then
		return
	end
	local t = 0
	while t < REVEAL_FADE do
		t += RunService.RenderStepped:Wait()
		local a = math.clamp(t / REVEAL_FADE, 0, 1)
		local v = 1 - a * a * (3 - 2 * a)
		for _, p in parts do
			p.LocalTransparencyModifier = v
		end
	end
	for _, p in parts do
		p.LocalTransparencyModifier = 0
	end
end

-- True once the far land is drawn sharp (or that has given up).
Horizon.ready = false
-- True once the far land is first drawn, sharp or not (or that has given up): what the Loading
-- pill waits for (client/LandHint). Sharpening can take another minute and more on a new server,
-- and the pill sat there all that time while the game was ready to play (2026-12-18).
Horizon.drawn = false
local LANDSCAPE_WAIT = 75 -- seconds to wait for sharp far land before drawing it anyway

function Horizon.start()
	local Town = require(script.Parent.Town)
	task.spawn(function()
		local folder: Folder? = nil
		while not folder do
			folder = Town.folder()
			if not folder then
				task.wait(0.5)
			end
		end
		hideOthers(folder :: Folder)
		-- Without its meshes (not uploaded yet, or a pack that failed) the land would be a city
		-- and some cars standing on nothing, so it waits for the next server instead.
		if not waitForMeshes(180) then
			-- Nothing more is coming: the Loading pill (client/LandHint) mustn't wait on it.
			Horizon.ready = true
			Horizon.drawn = true
			return
		end
		Builder.useLibrary(5)
		-- Round this player's town, or in the shared world round its middle, past its ground.
		local reach = worldReach()
		local origin: Vector3 = if reach then Vector3.zero else (folder :: Folder):GetAttribute("Origin") :: any
		local land: Model? = nil
		local shownLandscape = false
		local function redraw(noLandscape: boolean?)
			local was = land
			local fade = if was == nil then "all" elseif not noLandscape and not shownLandscape then "landscape" else nil
			local made = Horizon.draw(origin, workspace, reach, noLandscape)
			if made then
				made.Name = "Horizon"
				-- Shown only once its meshes are downloaded (see revealWhole): the first time with a
				-- soft fade, after that swapped for the old copy, which stays up meanwhile.
				shownLandscape = shownLandscape or not noLandscape
				revealWhole(made, fade, function()
					land = made
					if was then
						was:Destroy()
					end
				end)
			end
		end
		-- Drawn now, then again once the server has swapped in full-detail meshes (Builder
		-- sharpenHorizon): the first copies crack apart from afar.
		-- The countryside's far copy lies right under the player's feet out past the world's edge
		-- (Velora's suburbs and roadside stop), in parts up to 2,000 studs across: until they're
		-- Precise, Roblox draws them at the low detail of a far part and their pines and slopes stood
		-- up as pale shards round the shops and trees. So it waits for its sharp copies
		-- (LandscapeSharp, which the server makes first; or LANDSCAPE_WAIT seconds, if sharpening
		-- never finishes), and the web's far land, drawn at once, is drawn again once it's sharp
		-- too (HorizonSharp). The Loading pill shows till the countryside's copy is in.
		local library = ReplicatedStorage:FindFirstChild("MeshLibrary")
		local function flag(name: string): boolean
			return not library or library:GetAttribute(name) == true
		end
		local withLandscape = flag("LandscapeSharp") or flag("HorizonSharp")
		local okDraw, errDraw = pcall(redraw, not withLandscape)
		if not okDraw then
			warn(`[Cartopia] far land: {errDraw}`)
		end
		local sharp = flag("HorizonSharp")
		Horizon.drawn = withLandscape
		Horizon.ready = sharp
		if not sharp then
			task.spawn(function()
				local waited = 0
				if not withLandscape then
					while not (flag("LandscapeSharp") or flag("HorizonSharp")) and waited < LANDSCAPE_WAIT do
						task.wait(0.5)
						waited += 0.5
					end
					-- (Let the last swapped meshes replicate.)
					task.wait(2)
					local whole = flag("HorizonSharp")
					local ok, err = pcall(redraw)
					if not ok then
						warn(`[Cartopia] far land: {err}`)
					end
					Horizon.drawn = true
					if whole or waited >= LANDSCAPE_WAIT then
						-- (All of it was sharp by then, or sharpening has given up: no second redraw.)
						Horizon.ready = true
						return
					end
				end
				while not flag("HorizonSharp") and waited < LANDSCAPE_WAIT do
					task.wait(0.5)
					waited += 0.5
				end
				task.wait(2)
				local ok, err = pcall(redraw)
				if not ok then
					warn(`[Cartopia] far land: {err}`)
				end
				Horizon.drawn = true
				Horizon.ready = true
			end)
		end
		local move = Horizon.movers(origin, workspace)
		local city = Horizon.city(origin, workspace, reach ~= nil)
		local t = 0
		local me = game:GetService("Players").LocalPlayer
		local awayFolders: { [string]: Instance } = {}
		RunService.RenderStepped:Connect(function(dt)
			t += dt
			move(dt, t)
			city(t)
			-- Down in the sewer (client/Sewer sets ExploringSewer) the far land is out of the world:
			-- its flat meadow frame and lakes lie ~9-15 studs over the tunnels' floor out there and
			-- cut white sheets through the lift room and the flood gate (2026-12-21 Studio check),
			-- and nothing of it can be seen from underground anyway.
			-- Out on Mango Key (client/Island sets OnIsland) the mainland is out of sight over the sea's
			-- horizon: its far land, the skyline and the wind farm and balloons go while you're there.
			-- (And from Velora in 1955, shared/Past, which has hills of its own all round it, and from the sea floor, shared/Fathom;
			-- and from Blackgull out behind the north cliffs, whose far copy cut across the island, Studio 2026-12-28.)
			local island = me ~= nil and (me:GetAttribute("OnIsland") == true or me:GetAttribute("InPast") == true or me:GetAttribute("InFathom") == true or me:GetAttribute("OnBlackgull") == true)
			local l = land
			if l then
				-- (Indoors at Grimsworth Manor too: client/Mansion sets ManorIndoors; the frame cut
				-- white sheets through its hall and library, Studio check 2026-12-25. And under the west
				-- cliffs in Canary Deep: client/Mine.)
				local want = if me and (me:GetAttribute("ExploringSewer") or me:GetAttribute("ManorIndoors") or me:GetAttribute("ExploringSandglass") or me:GetAttribute("ExploringVale") or me:GetAttribute("ExploringTemple") or me:GetAttribute("ExploringForge") or me:GetAttribute("ExploringLab") or me:GetAttribute("ExploringStation") or me:GetAttribute("InMine") or island) then nil else workspace
				if l.Parent ~= want then
					l.Parent = want
				end
			end
			for _, name in { "HorizonCity", "HorizonMovers" } do
				local f = if island then workspace:FindFirstChild(name) else awayFolders[name]
				if island and f then
					awayFolders[name] = f
					f.Parent = nil
				elseif not island and f then
					f.Parent = workspace
					awayFolders[name] = nil
				end
			end
			farTrees(land, dt)
		end)
	end)
end

-- ---- The sky ---------------------------------------------------------------------------------

local SkyPick = require(Shared:WaitForChild("SkyPick")) :: any
local FACES = SkyPick.FACES
local shown: { [string]: string } = {}
-- The step showing, and the steps whose six pictures have downloaded: the sky moves on to a new
-- step only once all of it is in, so it never shows some faces of one time and some of another.
local current: any = nil
local ready: { [any]: boolean } = {}
local loading: { [any]: boolean } = {}

-- An uploaded picture's image as the sky should ask for it, once the server has looked it up
-- (server/Sky): nil until then. Asking a Sky for the decal's own id draws that face black.
local function lookUp(id: number): string?
	local found = workspace:GetAttribute(`Sky{id}`)
	return if type(found) == "string" and found ~= "" then found else nil
end

local function preload(step: any)
	if not step or ready[step] or loading[step] then
		return
	end
	local images = SkyPick.images(step, lookUp)
	if not images then
		return
	end
	loading[step] = true
	task.spawn(function()
		local list = {}
		for _, face in FACES do
			table.insert(list, images[face])
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, list)
		ready[step] = true
	end)
end

-- Shows the baked sky for a phase of the town clock (0 noon, 0.5 midnight) and returns the
-- colour the far land fades into at that time. Only a step whose six images the server has looked
-- up is ever shown; until one is, Roblox's own sky stays (never a black one).
function Horizon.sky(phase: number): Color3?
	local d = SkyPick.distance(phase)
	local best, images = SkyPick.pick(SkyImages.steps, d, lookUp)
	if best then
		-- The steps either side load ahead, so each change shows the moment its time comes.
		local at = table.find(SkyImages.steps, best)
		preload(best)
		preload(SkyImages.steps[(at or 0) - 1])
		preload(SkyImages.steps[(at or 0) + 1])
		if best ~= current and (current == nil or ready[best]) then
			current = best
		end
	end
	local step = current
	local sky = Lighting:FindFirstChildWhichIsA("Sky")
	if step then
		if not sky then
			sky = Instance.new("Sky")
			sky.Name = "Sky"
			sky.Parent = Lighting
		end
		local s = sky :: Sky
		-- The sun is Roblox's (DayNight stands it where the web game's light is); the stars and the
		-- clouds are baked in.
		s.CelestialBodiesShown = true
		s.MoonAngularSize = 0
		s.StarCount = 0
		local faces = if step == best and images then images else SkyPick.images(step, lookUp)
		for _, face in FACES do
			local want = faces and faces[face]
			if want and shown[face] ~= want then
				shown[face] = want;
				(s :: any)[`Skybox{face}`] = want
			end
		end
	end
	-- The haze between the two baked steps either side of now, so the far land's colour glides
	-- while the pictures change step by step.
	return SkyPick.haze(SkyImages.steps, d)
end

return Horizon
