--!strict
-- Mango Key on this player's client (shared/Island has its shape, shared/Ferry the ferry's ends):
--
--   - the Sunbird ferry's ticket windows: E at the Seaport terminal's window (F in your car, from
--     the street) to sail to Port Sol; E at Port Sol's booth on the pier (F in your car on the pier)
--     to sail back. Free.
--   - the ride: the screen fades, the server puts you in your car on the island (server/Island),
--     and the Sunbird sails in to Port Sol while the camera follows it (Ferry.RIDE seconds, or
--     SKIP); you're set down in your car on the pier facing the town. Home: the Sunbird pulls away
--     from Port Sol (Ferry.LEAVE seconds, or SKIP) and you come off on the street by the Seaport
--     terminal.
--   - the Sunbird moored at Port Sol's T-head, smoke curling from its funnel.
--   - the island's look while you're there: always summer (DayNight.tropic: no snow, no season's
--     tint, the town's weather stands down), its own grass, sand and turquoise water, the sea drawn
--     out to the horizon, the far side of the island still there past where Roblox streams Terrain
--     (shared/IslandFar), and the mainland's far land hidden (client/Horizon reads OnIsland).
--
-- Port Sol's buildings, the Coast Road and the palms are client/Farmland's (shared/IslandTown,
-- shared/IslandCoast); the shops' insides client/Interiors'.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Island = require(Shared:WaitForChild("Island")) :: any
local Town = require(Shared:WaitForChild("IslandTown")) :: any
local Ferry = require(Shared:WaitForChild("Ferry")) :: any
local Sunbird = require(Shared:WaitForChild("Sunbird")) :: any
local Far = require(Shared:WaitForChild("IslandFar")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any

local IslandClient = {}

local player = Players.LocalPlayer

-- ---- Little helpers --------------------------------------------------------------------------------

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4.5, function()
		Motion.out(t)
	end)
end

local function rootOf(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character, root, humanoid
end

local function plainPart(parent: Instance, name: string, size: Vector3, cf: CFrame, hex: string, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(hex)
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- ---- The island's look -------------------------------------------------------------------------------

IslandClient.GROUND = { Grass = Far.COLOURS.Grass, LeafyGrass = Far.COLOURS.LeafyGrass, Sand = Far.COLOURS.Sand, Ground = Far.COLOURS.Ground, Rock = Far.COLOURS.Rock, Mud = Far.COLOURS.Mud, Concrete = "#bfe3d0", Cobblestone = "#5fc4c0" } -- (the last two: the lagoon's floor, server/Island.BED)
IslandClient.WATER = { color = "#1ea7b8", transparency = 0.4, reflectance = 0.08, size = 0.08, speed = 10 } -- (more reflectance speckles it with bits of bright sky)
IslandClient.SEA = "#188ca2" -- the sea drawn to the horizon (under the water's top near the island)
IslandClient.NIGHT = { sea = "#0d4a5e", water = "#10586a" } -- ... and by night, when the sky over it goes dark

local lookOn = false
local kept: { [Enum.Material]: Color3 } = {}
local keptWater: { any }? = nil
local seaFolder: Folder? = nil
local farFolder: Folder? = nil
local farTiles: { { x: number, z: number, model: Model, shown: boolean } } = {}

local function buildFar()
	for _, tile in Far.tiles() do
		local m = Instance.new("Model")
		m.Name = "FarTile"
		for _, w in tile.wedges do
			local p = Instance.new("WedgePart")
			p.Name = "FarGround"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Color3.fromHex(w.c)
			p.Size = Vector3.new(Far.THICK, math.max(0.05, w.h), math.max(0.05, w.d))
			p.CFrame = CFrame.fromMatrix(Vector3.new(w.at[1], w.at[2], w.at[3]), Vector3.new(w.right[1], w.right[2], w.right[3]), Vector3.new(w.up[1], w.up[2], w.up[3]), Vector3.new(w.back[1], w.back[2], w.back[3]))
			p.Parent = m
		end
		table.insert(farTiles, { x = tile.x, z = tile.z, model = m, shown = false })
	end
	-- (Shown by placeLook, tile by tile, past Far.NEAR.)
end

-- The sea's colours for the time of day (looked at twice a second; set only when they've moved).
local seaNight = -1
local function seaLight()
	local n = clock.nightAmount(clock.dayPhase(ClockShift.now()))
	if not seaFolder or math.abs(n - seaNight) < 0.01 then
		return
	end
	seaNight = n
	local N = IslandClient.NIGHT
	local c = Color3.fromHex(IslandClient.SEA):Lerp(Color3.fromHex(N.sea), n)
	for _, p in seaFolder:GetChildren() do
		(p :: Part).Color = c
	end
	workspace.Terrain.WaterColor = Color3.fromHex(IslandClient.WATER.color):Lerp(Color3.fromHex(N.water), n)
end

local function setLook(on: boolean)
	if on == lookOn then
		return
	end
	lookOn = on
	local terrain = workspace.Terrain
	if on then
		for name, hex in IslandClient.GROUND do
			local m = (Enum.Material :: any)[name]
			kept[m] = terrain:GetMaterialColor(m)
			terrain:SetMaterialColor(m, Color3.fromHex(hex))
		end
		keptWater = { terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed }
		terrain.WaterColor = Color3.fromHex(IslandClient.WATER.color)
		terrain.WaterTransparency = IslandClient.WATER.transparency
		terrain.WaterReflectance = IslandClient.WATER.reflectance
		terrain.WaterWaveSize, terrain.WaterWaveSpeed = IslandClient.WATER.size, IslandClient.WATER.speed
		local sea = Instance.new("Folder")
		sea.Name = "MangoKeySea"
		for _, sh in Island.seaSheets() do
			local w, d = math.min(sh.w, 2048), math.min(sh.d, 2048)
			local thick = if sh.fade then Island.SEA_BLEND.thick else 1
			local p = plainPart(sea, if sh.far then "SeaFar" else "Sea", Vector3.new(w, thick, d), CFrame.new(sh.x, sh.top - thick / 2, sh.z), IslandClient.SEA)
			p.Reflectance = 0.05
			p.Transparency = sh.fade or 0
			if sh.far then
				-- (Wider than a part can be: its mesh stretched.)
				local mesh = Instance.new("BlockMesh")
				mesh.Scale = Vector3.new(sh.w / w, 1, sh.d / d)
				mesh.Parent = p
			end
		end
		sea.Parent = workspace
		seaFolder = sea
		seaNight = -1
		seaLight()
		local far = Instance.new("Folder")
		far.Name = "MangoKeyFar"
		far.Parent = workspace
		farFolder = far
		buildFar()
	else
		for m, c in kept do
			terrain:SetMaterialColor(m, c)
		end
		kept = {}
		local w = keptWater
		if w then
			terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = w[1], w[2], w[3]
			terrain.WaterWaveSize, terrain.WaterWaveSpeed = w[4], w[5]
		end
		keptWater = nil
		if seaFolder then
			seaFolder:Destroy()
			seaFolder = nil
		end
		if farFolder then
			farFolder:Destroy()
			farFolder = nil
		end
		for _, t in farTiles do
			t.model:Destroy()
		end
		farTiles = {}
	end
	DayNight.tropic = on
	player:SetAttribute("OnIsland", if on then true else nil)
end
IslandClient.setLook = setLook

-- The far copy's tiles shown past Far.NEAR from p.
local function placeLook(p: Vector3)
	local folder = farFolder
	for _, t in farTiles do
		local show = math.max(math.abs(t.x - p.X), math.abs(t.z - p.Z)) > Far.NEAR
		if show ~= t.shown then
			t.shown = show
			t.model.Parent = if show then folder else nil
		end
	end
end

-- ---- The Sunbird at Port Sol ---------------------------------------------------------------------------

-- The ramp's drop to the T-head's top from the car deck (shared/Sunbird: below the deck, so
-- negative is up).
local RAMP_DROP = -(Town.FLOOR - Island.WATER - Sunbird.DECK) - 0.45

-- The ship as a model round an unseen root at its frame's origin (its waterline, midships).
local function shipModel(ramp: string): Model
	local m = Instance.new("Model")
	m.Name = "Sunbird"
	local root = plainPart(m, "ShipRoot", Vector3.new(1, 1, 1), CFrame.identity, "#ffffff")
	root.Transparency = 1
	m.PrimaryPart = root
	for _, p in Sunbird.pieces(ramp, 6, RAMP_DROP) do
		if p.who or p.lod == "mid" then
			continue
		end
		-- (No furnished rooms at sea: client/WindowRooms can't follow a block that moves.)
		p.room = nil
		local part = Farmland.make(p, CFrame.identity) :: BasePart
		part.Parent = m
		if p.smoke then
			-- A soft grey curl of smoke from the funnel.
			local at = Instance.new("Attachment")
			at.CFrame = CFrame.new(0, part.Size.Y / 2, 0)
			local e = Instance.new("ParticleEmitter")
			e.Name = "Smoke"
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromHex("#e9edf0"), Color3.fromHex("#b9c1c7"))
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.8), NumberSequenceKeypoint.new(1, 1) })
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 7) })
			e.Lifetime = NumberRange.new(4, 6)
			e.Rate = 5
			e.Speed = NumberRange.new(4, 6)
			e.SpreadAngle = Vector2.new(8, 8)
			e.Acceleration = Vector3.new(2, 1, 0)
			e.RotSpeed = NumberRange.new(-20, 20)
			e.Rotation = NumberRange.new(0, 360)
			e.EmissionDirection = Enum.NormalId.Top
			e.Parent = at
			at.Parent = part
		end
	end
	return m
end

-- Foam along the hull while it sails: a wake off the stern and spray off the bow.
local function addWake(m: Model)
	for _, w in { { z = -Sunbird.LEN / 2 + 1, rate = 26, size = 7, life = 4 }, { z = Sunbird.LEN / 2 - 6, rate = 14, size = 3.5, life = 1.6 } } do
		local p = plainPart(m, "Wake", Vector3.new(Sunbird.BEAM * 0.8, 0.2, 1), CFrame.new(0, 0.3, w.z), "#ffffff")
		p.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Name = "Foam"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#ffffff"))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, w.size * 0.5), NumberSequenceKeypoint.new(1, w.size) })
		e.Lifetime = NumberRange.new(w.life * 0.8, w.life)
		e.Rate = w.rate
		e.Speed = NumberRange.new(0.5, 1.5)
		e.SpreadAngle = Vector2.new(40, 5)
		e.EmissionDirection = Enum.NormalId.Back
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		e.Parent = p
	end
end

local moored: Model? = nil
local function berthFrame(): CFrame
	local b = Town.berth()
	return CFrame.new(b.x, Island.WATER, b.z) * CFrame.Angles(0, b.yaw, 0)
end
local function shipFrame(at: { x: number, z: number, yaw: number }, t: number): CFrame
	-- (A gentle roll and pitch on the swell.)
	return CFrame.new(at.x, Island.WATER + math.sin(t * 0.9) * 0.25, at.z) * CFrame.Angles(0, at.yaw, 0) * CFrame.Angles(math.sin(t * 0.7) * 0.012, 0, math.sin(t * 0.55) * 0.02)
end

-- ---- The ride ---------------------------------------------------------------------------------------------

local riding = false
function IslandClient.riding(): boolean
	return riding
end

-- Every other screen off while the ride plays (and back after), as client/ShotMode does.
local hiddenGuis: { [LayerCollector]: boolean } = {}
local coreWas: boolean? = nil
local function hideGuis(except: Instance)
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	for _, g in pg:GetDescendants() do
		if g:IsA("LayerCollector") and g ~= except and g.Enabled and not g:IsDescendantOf(except) then
			hiddenGuis[g] = true
			g.Enabled = false
		end
	end
	local ok, was = pcall(function()
		return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.All)
	end)
	coreWas = if ok then was else nil
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
end
local function showGuis()
	for g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	hiddenGuis = {}
	if coreWas ~= false then
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
			-- (The game keeps Roblox's player list off: client/Hud.)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end)
	end
	coreWas = nil
end

IslandClient.FADE = 0.45 -- seconds of each fade to and from black
IslandClient.BAR = 56 -- the letterbox bars' height (px): the title in the top one, SKIP in the bottom one
IslandClient.SKIP_W, IslandClient.SKIP_H, IslandClient.SKIP_TEXT = 124, 40, 20

type Screen = { gui: ScreenGui, black: Frame, title: TextLabel, skip: Frame, skipped: boolean }
local function screen(title: string): Screen
	local pg = player:WaitForChild("PlayerGui")
	local gui = Ui.new("ScreenGui", { Name = "FerryRide", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1900, Parent = pg }) :: ScreenGui
	for _, y in { 0, 1 } do
		Ui.new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, IslandClient.BAR), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 2, Parent = gui })
	end
	local t = Ui.text({ Name = "Title", Text = title, TextSize = 30, Stroke = 2.5, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, IslandClient.BAR / 2), Size = UDim2.new(0.9, 0, 0, IslandClient.BAR - 16), TextScaled = true, ZIndex = 3, Parent = gui })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 14, Parent = t })
	local s: Screen = { gui = gui, black = nil :: any, title = t, skip = nil :: any, skipped = false }
	s.skip = (Ui.buy({
		Name = "Skip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -IslandClient.BAR / 2),
		Size = UDim2.fromOffset(IslandClient.SKIP_W, IslandClient.SKIP_H),
		ZIndex = 4,
		Parent = gui,
	}, "SKIP", "green", function()
		s.skipped = true
	end, IslandClient.SKIP_TEXT))
	s.skip.Visible = false
	-- (Its word over the button's bevel, which takes the ZIndex given above.)
	for _, d in s.skip:GetDescendants() do
		if d:IsA("TextLabel") then
			d.ZIndex = 6
		end
	end
	s.black = Ui.new("Frame", { Name = "Black", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Parent = gui })
	return s
end
local function fade(s: Screen, to: number, time: number?)
	local tw = TweenService:Create(s.black, TweenInfo.new(time or IslandClient.FADE, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = to })
	tw:Play()
	task.wait(time or IslandClient.FADE)
end

-- Holds the character still at cf (the car's root frame) until there's solid floor under it (or
-- `hold` seconds), then lets it go.
local function setDown(character: Model, root: BasePart, cf: CFrame, hold: number)
	root.Anchored = true
	character:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local t0 = os.clock()
	while character.Parent and os.clock() - t0 < hold do
		if workspace:Raycast(cf.Position, Vector3.new(0, -14, 0), params) then
			break
		end
		task.wait(0.05)
	end
	if character.Parent and root.Parent then
		character:PivotTo(cf)
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

local function carFrame(a: { x: number, y: number, z: number, dx: number, dz: number }): CFrame
	-- (Where server's placeInCar puts a car: 4 studs over the ground, facing the way.)
	local at = Vector3.new(a.x, a.y + 4, a.z)
	return CFrame.lookAt(at, at + Vector3.new(a.dx, 0, a.dz))
end

local function hideSelf(character: Model, on: boolean)
	local parts: { Instance } = character:GetDescendants()
	-- (And the car you're sitting in, so it doesn't stay parked on the pier in the ride's shots.)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat then
		local car: Instance = seat
		while car.Parent and car.Parent ~= workspace and car.Parent:IsA("Model") do
			car = car.Parent
		end
		if car ~= character and car:IsA("Model") then
			for _, d in car:GetDescendants() do
				table.insert(parts, d)
			end
		end
	end
	for _, d in parts do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if on then 1 else 0
		end
	end
end

-- The camera's shots for a ride: each { from, to (seconds), cam (t, ship frame) -> (eye, look) }.
type Shot = { t0: number, t1: number, cam: (t: number, ship: CFrame) -> (Vector3, Vector3) }
local function shotsIn(): { Shot }
	local _, _, pyaw = Town.pierFrame()
	local fixedEye
	do
		-- (Off the T-head's far end, over the water, looking back along its front as the ship
		-- comes in alongside it.)
		local x, z = Town.pierWorld(Town.RAMP + 110, Town.PIER_LEN + Town.HEAD_D + 34)
		fixedEye = Vector3.new(x, Town.FLOOR + 12, z)
	end
	local _ = pyaw
	return {
		-- Alongside, on its port side, a little behind: the whole ship on the open sea.
		{ t0 = 0, t1 = 7.5, cam = function(t: number, ship: CFrame)
			local drift = t * 1.5
			local eye = ship:PointToWorldSpace(Vector3.new(-115 + drift, 30, -40 + drift * 2))
			return eye, ship:PointToWorldSpace(Vector3.new(0, 10, 6))
		end },
		-- High over its stern: Port Sol and Mount Ember ahead.
		{ t0 = 7.5, t1 = 15, cam = function(t: number, ship: CFrame)
			local k = (t - 7.5) / 7.5
			local eye = ship:PointToWorldSpace(Vector3.new(22, 44 - k * 6, -100 + k * 10))
			local b = Town.berth()
			local look = ship.Position:Lerp(Vector3.new(b.x, 20, b.z), 0.55)
			return eye, look + Vector3.new(0, 14, 0)
		end },
		-- Off the T-head's end: the Sunbird sliding in alongside it.
		{ t0 = 15, t1 = math.huge, cam = function(_t: number, ship: CFrame)
			return fixedEye, ship.Position + Vector3.new(0, 8, 0)
		end },
	}
end
local function shotsOut(): { Shot }
	local nearEye, highEye
	do
		local x, z = Town.pierWorld(-44, Town.PIER_LEN + 10)
		nearEye = Vector3.new(x, Town.FLOOR + 7, z)
		local hx, hz = Town.at(10, 110)
		highEye = Vector3.new(hx, 70, hz)
	end
	return {
		-- From the T-head by the booth: the Sunbird pulling away.
		{ t0 = 0, t1 = 6.5, cam = function(_t: number, ship: CFrame)
			return nearEye, ship.Position + Vector3.new(0, 9, 0)
		end },
		-- High over the promenade: out to sea, toward Velora.
		{ t0 = 6.5, t1 = math.huge, cam = function(t: number, ship: CFrame)
			local k = (t - 6.5) / 7.5
			return highEye + Vector3.new(0, k * 10, 0), ship.Position + Vector3.new(0, 6, 0)
		end },
	}
end

-- Plays the Sunbird sailing (dir "in" to Port Sol, "out" from it) for `length` seconds, or till
-- SKIP. The screen is black when it starts and when it returns.
local function sail(s: Screen, dir: string, length: number, shots: { Shot })
	local cam = workspace.CurrentCamera
	if moored then
		moored.Parent = nil
	end
	local ship = shipModel("up")
	addWake(ship)
	ship:PivotTo(shipFrame(Ferry.shipAt(dir, 0), 0))
	ship.Parent = workspace
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	local t0 = os.clock()
	local cut = 1
	local function frame()
		local t = os.clock() - t0
		local f = math.clamp(t / length, 0, 1)
		local cf = shipFrame(Ferry.shipAt(dir, f), t)
		ship:PivotTo(cf)
		while shots[cut + 1] and t >= shots[cut].t1 do
			cut += 1
		end
		local eye, look = shots[cut].cam(t, cf)
		cam.CFrame = CFrame.lookAt(eye, look)
		-- (Roblox lights lamps only near the camera's Focus: on the ship and the pier, not the hold.)
		cam.Focus = CFrame.new(look)
		-- A soft dip through black at each cut.
		local dip = 1
		for k = 2, #shots do
			dip = math.min(dip, math.abs(t - shots[k].t0) / 0.22)
		end
		if t > IslandClient.FADE then
			s.black.BackgroundTransparency = math.clamp(dip, 0, 1)
		end
		return t
	end
	frame()
	local conn = RunService.RenderStepped:Connect(frame)
	s.skip.Visible = true
	fade(s, 1)
	while not s.skipped and os.clock() - t0 < length + 0.6 and s.gui.Parent do
		task.wait()
	end
	s.skip.Visible = false
	conn:Disconnect()
	fade(s, 0)
	ship:Destroy()
	if moored then
		moored.Parent = workspace
	end
end

local function restoreCamera(humanoid: Humanoid?, kept0: { any })
	local cam = workspace.CurrentCamera
	cam.CameraType = kept0[1]
	cam.CameraSubject = humanoid or kept0[2]
	cam.FieldOfView = kept0[3]
end

local remote: RemoteFunction? = nil
local function ferryRemote(): RemoteFunction?
	if remote and remote.Parent then
		return remote
	end
	local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
	local r = remotes and remotes:FindFirstChild("Ferry")
	remote = if r and r:IsA("RemoteFunction") then r else nil
	return remote
end

local WHY: { [string]: string } = {
	["finish race"] = "🏁 Finish your race first",
	["too far"] = "⛴️ Get closer to the ticket window",
	["too soon"] = "⛴️ The Sunbird is just loading up, try again",
}

-- To Port Sol: from the Seaport terminal's window.
function IslandClient.sailOut()
	if riding then
		return
	end
	local fn = ferryRemote()
	local character, root, humanoid = rootOf()
	if not (fn and character and root) then
		return
	end
	riding = true
	local cam = workspace.CurrentCamera
	local keptCam = { cam.CameraType, cam.CameraSubject, cam.FieldOfView }
	local s = screen("⛴️ SAILING TO MANGO KEY")
	fade(s, 0)
	hideGuis(s.gui)
	local ok, why = pcall(function()
		return (fn :: RemoteFunction):InvokeServer("sail")
	end)
	local done = ok and why == true
	if not done then
		showGuis()
		fade(s, 1)
		s.gui:Destroy()
		riding = false
		toast(WHY[if ok then tostring(why) else ""] or "⛴️ The Sunbird can't take you right now")
		return
	end
	-- (The server has put us in our car under Port Sol: hold still there while the ship sails in.)
	character, root, humanoid = rootOf()
	local hp = Ferry.hold()
	local hold = Vector3.new(hp.x, hp.y, hp.z)
	local t0 = os.clock()
	while root and (root.Position - hold).Magnitude > 60 and os.clock() - t0 < 3 do
		task.wait(0.05)
	end
	if character and root then
		root.Anchored = true
		character:PivotTo(CFrame.new(hold + Vector3.new(0, 4, 0)))
	end
	setLook(true)
	sail(s, "in", Ferry.RIDE, shotsIn())
	-- Set down on the pier, facing the town.
	character, root, humanoid = rootOf()
	local a = Ferry.islandArrive()
	cam.CFrame = CFrame.lookAt(Vector3.new(a.x - a.dx * 24, a.y + 10, a.z - a.dz * 24), Vector3.new(a.x, a.y + 3, a.z))
	cam.Focus = CFrame.new(a.x, a.y, a.z)
	if character and root then
		setDown(character, root, carFrame(a), 5)
	end
	restoreCamera(humanoid, keptCam)
	showGuis()
	fade(s, 1)
	s.gui:Destroy()
	riding = false
end

-- Home to the Seaport: from Port Sol's booth.
function IslandClient.sailHome()
	if riding then
		return
	end
	local fn = ferryRemote()
	local character, root, humanoid = rootOf()
	if not (fn and character and root) then
		return
	end
	riding = true
	local cam = workspace.CurrentCamera
	local keptCam = { cam.CameraType, cam.CameraSubject, cam.FieldOfView }
	local s = screen("⛴️ SAILING TO VELORA")
	fade(s, 0)
	hideGuis(s.gui)
	local here = root.CFrame
	root.Anchored = true
	hideSelf(character, true)
	sail(s, "out", Ferry.LEAVE, shotsOut())
	-- (Let go again before the server moves us: it carries the car along.)
	character, root, humanoid = rootOf()
	if character and root then
		character:PivotTo(here)
		root.Anchored = false
		hideSelf(character, false)
	end
	local ok, why = pcall(function()
		return (fn :: RemoteFunction):InvokeServer("home")
	end)
	if not (ok and why == true) then
		restoreCamera(humanoid, keptCam)
		showGuis()
		fade(s, 1)
		s.gui:Destroy()
		riding = false
		toast(WHY[if ok then tostring(why) else ""] or "⛴️ The Sunbird can't take you right now")
		return
	end
	local a = Ferry.meridianArrive()
	local want = Vector3.new(a.x, a.y, a.z)
	local t0 = os.clock()
	character, root, humanoid = rootOf()
	while root and (root.Position - want).Magnitude > 60 and os.clock() - t0 < 3 do
		task.wait(0.05)
	end
	setLook(false)
	cam.CFrame = CFrame.lookAt(want - Vector3.new(a.dx, 0, a.dz) * 24 + Vector3.new(0, 10, 0), want + Vector3.new(0, 3, 0))
	cam.Focus = CFrame.new(want)
	character, root, humanoid = rootOf()
	if character and root then
		setDown(character, root, carFrame(a), 6)
	end
	restoreCamera(humanoid, keptCam)
	showGuis()
	fade(s, 1)
	s.gui:Destroy()
	riding = false
end

-- ---- The ticket windows ------------------------------------------------------------------------------------

local function v3(p: { x: number, y: number, z: number }): Vector3
	return Vector3.new(p.x, p.y, p.z)
end
local function window(name: string, at: Vector3, carAt: Vector3, action: string, go: () -> ()): { ProximityPrompt }
	local folder = workspace:FindFirstChild("FerryWindows") or Instance.new("Folder")
	folder.Name = "FerryWindows"
	folder.Parent = workspace
	local prompts = {}
	for _, w in { { at = at, key = Enum.KeyCode.E, reach = Ferry.FOOT, car = false }, { at = carAt, key = Enum.KeyCode.F, reach = Ferry.CAR, car = true } } do
		local p = plainPart(folder, name, Vector3.new(1, 1, 1), CFrame.new(w.at), "#ffffff")
		p.Transparency = 1
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = action
		prompt.ObjectText = "Sunbird ferry, free"
		prompt.KeyboardKeyCode = w.key
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = w.reach
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("InCar", w.car)
		prompt.Triggered:Connect(function()
			task.spawn(go)
		end)
		prompt.Parent = p
		table.insert(prompts, prompt)
	end
	return prompts
end

-- ---- Start -----------------------------------------------------------------------------------------------

function IslandClient.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local prompts: { ProximityPrompt } = {}
		do
			local a = Ferry.meridianArrive()
			-- (The car prompt over the street by the window, where the ferry lets you off coming back.)
			for _, p in window("MeridianFerry", v3(Ferry.meridianTicket()), Vector3.new(a.x, a.y + 3, a.z), "Sail to Mango Key", IslandClient.sailOut) do
				table.insert(prompts, p)
			end
			for _, p in window("PortSolFerry", v3(Ferry.portTicket()), v3(Ferry.portGangway()), "Sail to Velora", IslandClient.sailHome) do
				table.insert(prompts, p)
			end
		end
		local function promptsFit()
			local driving = player:GetAttribute("Driving") == true
			for _, p in prompts do
				p.Enabled = not riding and (p:GetAttribute("InCar") == driving)
			end
		end
		player:GetAttributeChangedSignal("Driving"):Connect(promptsFit)
		promptsFit()
		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			-- (Warped away: the look goes at once, or the sea would lie over the place you land in.)
			if lookOn and not riding then
				local _, r = rootOf()
				if r and not Island.near(r.Position.X, r.Position.Z) then
					setLook(false)
				end
			end
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.5
			promptsFit()
			local _, root = rootOf()
			local cam = workspace.CurrentCamera
			local p = if root then root.Position elseif cam then cam.Focus.Position else nil
			if not p then
				return
			end
			-- The island's look while you're there (the ride turns it on itself, behind its fade).
			if not riding then
				setLook(Island.near(p.X, p.Z))
			end
			if lookOn then
				placeLook(p)
				seaLight()
			end
			-- The Sunbird moored at Port Sol while you're anywhere near.
			local b = Town.berth()
			local d = math.sqrt((p.X - b.x) ^ 2 + (p.Z - b.z) ^ 2)
			if lookOn and d < 1500 and not moored then
				local m = shipModel("down")
				m:PivotTo(berthFrame())
				if not riding then
					m.Parent = workspace
				end
				moored = m
			elseif (not lookOn or d > 1800) and moored and not riding then
				moored:Destroy()
				moored = nil
			end
		end)
	end)
end

return IslandClient
