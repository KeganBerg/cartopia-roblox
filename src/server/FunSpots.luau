--!strict
-- The meadow's fun spots (shared/MeadowLand.SPOTS: round every town and the hub; Kegan picked
-- them, 2026-12-18):
--   - a sledding hill: a rack of sleds and a start gate on its top; E ("Ride sled") there hands
--     you a sled, sits you on it, and client/FunSpots rides it down the packed run to the bottom;
--   - a campfire: a stone ring, logs crackling over embers, three log seats round it (E to sit) and
--     a woodpile;
--   - a frozen pond (winter only) with a bench, rocks and frozen reeds on its snowy bank: walk onto
--     the ice and you slide (client/FunSpots).
-- Each has a wooden sign with its name. The ground is MeadowLand's own shape (server/MeadowGround
-- lays it as Terrain and leaves this folder's things out of its "things standing on the meadow").
-- No rewards: they're for fun.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeadowLand = require(Shared:WaitForChild("MeadowLand")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any

local FunSpots = {}

local TOP = MeadowLand.MEADOW_TOP
local HILL = MeadowLand.HILL

local BARK = Color3.fromHex("#5b4030")
local BARK_DARK = Color3.fromHex("#45301f")
local CUT = Color3.fromHex("#c9a477")
local PLANK = Color3.fromHex("#8a5a36")
local PLANK_DARK = Color3.fromHex("#6b4428")
local STONE = Color3.fromHex("#7d8288")
local STONE_DARK = Color3.fromHex("#5f646a")
local CHAR = Color3.fromHex("#2b2420")
local EMBER = Color3.fromHex("#ff7a2a")
local SNOW = Color3.fromHex("#f2f5f8")
local ROPE = Color3.fromHex("#d7c49e")
local IRON = Color3.fromHex("#3b3f45")
local SLEDS = { "#c62828", "#1565c0", "#2e7d32", "#f9a825" }

local season: string? = nil
local winter = false

local function part(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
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
local function lump(into: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(into, name, size, cf, color, material)
	p.CanQuery = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A log lying along base's x axis (length len, thickness d): bark, pale cut ends with a darker
-- ring of bark round them.
local function log(into: Instance, base: CFrame, len: number, d: number, solid: boolean?): Part
	local p = part(into, "Log", Vector3.new(len, d, d), base, BARK, Enum.Material.Wood, Enum.PartType.Cylinder)
	p.CanCollide = solid == true
	for _, s in { -1, 1 } do
		local cap = part(into, "LogEnd", Vector3.new(0.06, d * 0.86, d * 0.86), base * CFrame.new(s * (len / 2 + 0.02), 0, 0), CUT, Enum.Material.Wood, Enum.PartType.Cylinder)
		cap.CanQuery = false
	end
	return p
end

-- The ground's height (world y) at (x, z).
local function groundY(x: number, z: number): number
	return TOP + MeadowLand.groundTop(x, z, season)
end

-- A wooden sign on two posts, its words on both faces, facing along base's look.
local function sign(into: Instance, base: CFrame, text: string, w: number)
	for _, x in { -w / 2 + 0.6, w / 2 - 0.6 } do
		part(into, "SignPost", Vector3.new(0.6, 6.4, 0.6), base * CFrame.new(x, 2.6, 0), PLANK_DARK, Enum.Material.Wood).CanCollide = true
	end
	local board = part(into, "SignBoard", Vector3.new(w, 2.6, 0.35), base * CFrame.new(0, 4.4, 0), PLANK, Enum.Material.WoodPlanks)
	board.CanCollide = true
	-- A darker frame round it (just proud of the board, front and back).
	for _, y in { -1.36, 1.36 } do
		part(into, "SignTrim", Vector3.new(w + 0.3, 0.3, 0.5), base * CFrame.new(0, 4.4 + y, 0), PLANK_DARK, Enum.Material.Wood)
	end
	for _, x in { -1, 1 } do
		part(into, "SignTrim", Vector3.new(0.3, 3, 0.5), base * CFrame.new(x * (w / 2 + 0.0), 4.4, 0), PLANK_DARK, Enum.Material.Wood)
	end
	if winter then
		lump(into, "Snow", Vector3.new(w + 0.2, 0.5, 0.8), base * CFrame.new(0, 5.95, 0), SNOW, Enum.Material.Snow)
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.6
		gui.MaxDistance = 220
		gui.Parent = board
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.Size = UDim2.fromScale(0.84, 0.66)
		t.Position = UDim2.fromScale(0.08, 0.17)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = Color3.fromHex("#fff3d6")
		t.TextStrokeColor3 = Color3.fromHex("#3a2210")
		t.TextStrokeTransparency = 0.15
		t.Parent = gui
		SignText.mark(t, "LuckiestGuy")
	end
end

-- An E prompt (hidden while the player drives: client/FunSpots).
local function prompt(at: BasePart, action: string, object: string, distance: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.HoldDuration = 0
	p:AddTag("FunPrompt")
	p.Parent = at
	return p
end

-- An invisible anchor for a prompt.
local function anchor(into: Instance, name: string, cf: CFrame, size: Vector3): Part
	local p = part(into, name, size, cf, Color3.new(1, 1, 1))
	p.Transparency = 1
	p.CanQuery = false
	return p
end

-- A seat on a log or bench: E to sit (walking past never sits you).
local function seat(into: Instance, cf: CFrame): Seat
	local s = Instance.new("Seat")
	s.Name = "FunSeat"
	s.Anchored = true
	s.CanCollide = false
	s.CanTouch = false
	s.Transparency = 1
	s.Size = Vector3.new(1.8, 0.4, 1.8)
	s.CFrame = cf
	s.Parent = into
	return s
end

-- A snow-capped stone, half sunk.
local function stone(into: Instance, cf: CFrame, s: number, salt: number)
	lump(into, "Stone", Vector3.new(1.5, 1.0, 1.25) * s, cf * CFrame.Angles(salt * 2, salt * 5, salt * 3 % 0.4), if salt % 0.2 < 0.1 then STONE else STONE_DARK, Enum.Material.Slate)
	if winter then
		lump(into, "Snow", Vector3.new(1.1, 0.35, 0.9) * s, cf * CFrame.new(0, 0.42 * s, 0), SNOW, Enum.Material.Snow)
	end
end

-- ---- The sled --------------------------------------------------------------------------------
-- A wooden sled a sitting avatar fits on: runners curling up at the front, a slatted deck, side
-- rails, a tow rope. Its Seat is at the deck's middle (origin), the runners' feet 0.7 below it,
-- the front towards -z. riding: unanchored, welded to the seat, nothing colliding (it's moved
-- along the hill by its rider's client).
local function sled(into: Instance, at: CFrame, colour: Color3, riding: boolean): (Model, Seat?)
	local m = Instance.new("Model")
	m.Name = "Sled"
	local parts: { BasePart } = {}
	local function add(p: BasePart): BasePart
		table.insert(parts, p)
		return p
	end
	local RUNNER = Color3.fromHex("#5d4037")
	for _, x in { -1.05, 1.05 } do
		add(part(m, "Runner", Vector3.new(0.22, 0.22, 5.0), at * CFrame.new(x, -0.59, 0.3), RUNNER, Enum.Material.Wood))
		add(part(m, "Runner", Vector3.new(0.22, 0.22, 1.1), at * CFrame.new(x, -0.3, -2.55) * CFrame.Angles(math.rad(50), 0, 0), RUNNER, Enum.Material.Wood))
		add(part(m, "Runner", Vector3.new(0.22, 0.22, 0.7), at * CFrame.new(x, 0.25, -2.68) * CFrame.Angles(math.rad(-30), 0, 0), RUNNER, Enum.Material.Wood))
		for _, z in { -1.5, 0.3, 2.1 } do
			add(part(m, "Strut", Vector3.new(0.2, 0.5, 0.2), at * CFrame.new(x, -0.25, z), RUNNER, Enum.Material.Wood))
		end
		-- A side rail to hold on to.
		add(part(m, "Rail", Vector3.new(0.18, 0.18, 3.6), at * CFrame.new(x * 1.05, 0.42, 0.5), RUNNER, Enum.Material.Wood))
		for _, z in { -1.1, 2.1 } do
			add(part(m, "RailPost", Vector3.new(0.14, 0.4, 0.14), at * CFrame.new(x * 1.05, 0.2, z), RUNNER, Enum.Material.Wood))
		end
	end
	for i = 0, 5 do
		add(part(m, "Slat", Vector3.new(0.4, 0.14, 4.6), at * CFrame.new(-1.0 + i * 0.4, 0.0, 0.4), if i % 2 == 0 then colour else colour:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.Wood))
	end
	add(part(m, "Bar", Vector3.new(2.5, 0.18, 0.26), at * CFrame.new(0, 0.0, -1.95), RUNNER, Enum.Material.Wood))
	-- The tow rope, from the front bar's ends up to a loop held over the front.
	for _, x in { -0.8, 0.8 } do
		add(part(m, "Rope", Vector3.new(0.12, 0.12, 1.3), at * CFrame.new(x * 0.6, 0.3, -2.3) * CFrame.Angles(math.rad(25), x * 0.4, 0), ROPE, Enum.Material.Fabric))
	end
	local s: Seat? = nil
	if riding then
		local st = Instance.new("Seat")
		st.Name = "SledSeat"
		st.Transparency = 1
		st.CanCollide = false
		st.CanTouch = false
		st.CanQuery = false
		st.Size = Vector3.new(1.8, 0.3, 1.8)
		st.CFrame = at * CFrame.new(0, 0.1, 0.6)
		st.Parent = m
		m.PrimaryPart = st
		for _, p in parts do
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = st
			w.Part1 = p
			w.Parent = p
		end
		st.Anchored = false
		s = st
	elseif winter then
		lump(m, "Snow", Vector3.new(1.2, 0.3, 1.6), at * CFrame.new(0.2, 0.15, 1.0), SNOW, Enum.Material.Snow)
	end
	m.Parent = into
	return m, s
end

-- ---- The spots -------------------------------------------------------------------------------
local function onGround(x: number, z: number, yaw: number, lift: number?): CFrame
	return CFrame.new(x, groundY(x, z) + (lift or 0), z) * CFrame.Angles(0, yaw, 0)
end

-- The sled hill: its top's start gate and rack of sleds, the prompt, and its sign at the foot.
local function hill(m: Model, s: any)
	local fx, fz = s.fx, s.fz
	local yaw = math.atan2(-fx, -fz) -- (a CFrame's look along +a)
	local function at(a: number, b: number): (number, number)
		return s.x + fx * a - fz * b, s.z + fz * a + fx * b
	end
	-- The start gate: two posts either side of the run with a striped banner over it.
	local gx, gz = at(1, 0)
	local gy = groundY(gx, gz)
	local gate = CFrame.new(gx, gy, gz) * CFrame.Angles(0, yaw, 0)
	for _, b in { -4.5, 4.5 } do
		local post = part(m, "GatePost", Vector3.new(0.7, 7.2, 0.7), gate * CFrame.new(b, 3.4, 0), PLANK_DARK, Enum.Material.Wood)
		post.CanCollide = true
		if winter then
			lump(m, "Snow", Vector3.new(0.9, 0.4, 0.9), gate * CFrame.new(b, 7.05, 0), SNOW, Enum.Material.Snow)
		end
	end
	for i = 0, 7 do
		part(m, "Banner", Vector3.new(1.05, 1.3, 0.12), gate * CFrame.new(-3.7 + i * 1.06, 6.1, 0), Color3.fromHex(if i % 2 == 0 then "#c62828" else "#fafafa"), Enum.Material.Fabric)
	end
	part(m, "BannerBar", Vector3.new(9.4, 0.2, 0.2), gate * CFrame.new(0, 6.85, 0), PLANK_DARK, Enum.Material.Wood)
	-- A rack of sleds beside the top: an A-frame with three leaning on it.
	local rx, rz = at(-8, 6.5)
	local rack = onGround(rx, rz, yaw + math.pi / 2)
	for _, x in { -2.6, 2.6 } do
		for _, k in { -1, 1 } do
			part(m, "RackLeg", Vector3.new(0.3, 4.4, 0.3), rack * CFrame.new(x, 1.9, k * 0.7) * CFrame.Angles(k * 0.32, 0, 0), PLANK_DARK, Enum.Material.Wood)
		end
	end
	part(m, "RackBar", Vector3.new(5.8, 0.3, 0.3), rack * CFrame.new(0, 4.0, 0), PLANK_DARK, Enum.Material.Wood)
	for i = 0, 2 do
		local x = -1.8 + i * 1.8
		sled(m, rack * CFrame.new(x, 2.0, 1.15) * CFrame.Angles(math.rad(-68), 0, 0) * CFrame.Angles(0, math.pi, 0), Color3.fromHex(SLEDS[(s.i + i) % #SLEDS + 1]), false)
	end
	if winter then
		lump(m, "Snow", Vector3.new(6, 0.35, 0.6), rack * CFrame.new(0, 4.22, 0), SNOW, Enum.Material.Snow)
	end
	-- E to ride, on the top by the gate.
	local px, pz = at(-5, 0)
	local spot = anchor(m, "SledStart", CFrame.new(px, groundY(px, pz) + 2.5, pz), Vector3.new(4, 4, 4))
	local pr = prompt(spot, "Ride sled", "Sled Hill", 12)
	pr:SetAttribute("FunSled", s.i)
	-- The sign at the foot of the back (where you walk up), and one at the run-out's end.
	local sx, sz = at(HILL.BACK - 6, -(HILL.HALF + 6))
	sign(m, onGround(sx, sz, yaw), "SLED HILL", 9)
	local ex, ez = at(HILL.RUN - 4, HILL.HALF + 9)
	sign(m, onGround(ex, ez, yaw + math.pi), "SLED HILL", 9)
end

-- The campfire: stones, logs over embers and a fire, three log seats, a woodpile and a chopping
-- stump.
local function fire(m: Model, s: any)
	local base = onGround(s.x, s.z, s.i * 1.3)
	-- The ring of stones.
	for k = 0, 10 do
		local a = k / 11 * math.pi * 2
		stone(m, base * CFrame.new(math.cos(a) * 2.6, 0.2, math.sin(a) * 2.6) * CFrame.Angles(0, -a, 0), 0.85 + (k % 3) * 0.12, k * 0.37 + s.i * 0.11)
	end
	part(m, "Ash", Vector3.new(0.2, 4.4, 4.4), base * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2), CHAR, Enum.Material.Slate, Enum.PartType.Cylinder).CanQuery = false
	local embers = part(m, "Embers", Vector3.new(0.25, 2.2, 2.2), base * CFrame.new(0, 0.18, 0) * CFrame.Angles(0, 0, math.pi / 2), EMBER, Enum.Material.Neon, Enum.PartType.Cylinder)
	embers.CanQuery = false
	-- Logs leaning together over the embers, charred at their feet.
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2 + 0.3
		local cf = base * CFrame.Angles(0, -a, 0) * CFrame.new(0.95, 0.85, 0) * CFrame.Angles(0, 0, math.rad(-62))
		local p = part(m, "FireLog", Vector3.new(2.4, 0.42, 0.42), cf, if k % 2 == 0 then BARK else BARK_DARK, Enum.Material.Wood, Enum.PartType.Cylinder)
		p.CanQuery = false
		part(m, "Char", Vector3.new(0.7, 0.46, 0.46), cf * CFrame.new(0.9, 0, 0), CHAR, Enum.Material.Slate, Enum.PartType.Cylinder).CanQuery = false
	end
	-- The fire itself (flames, embers rising, a wisp of smoke) and its warm light; client/FunSpots
	-- makes the light flicker.
	local core = anchor(m, "Fire", base * CFrame.new(0, 0.9, 0), Vector3.new(1, 1, 1))
	core:AddTag("FunFire")
	core:AddTag("HeatSource") -- heat shimmers over it (client/HeatHaze)
	local FIRE = "rbxasset://textures/particles/fire_main.dds"
	local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local function emitter(name: string, texture: string): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = texture
		e.EmissionDirection = Enum.NormalId.Top
		e.LightInfluence = 0
		e.Parent = core
		return e
	end
	local flames = emitter("Flames", FIRE)
	flames.Rate = 22
	flames.Lifetime = NumberRange.new(0.45, 0.8)
	flames.Speed = NumberRange.new(2, 3.6)
	flames.SpreadAngle = Vector2.new(10, 10)
	flames.Rotation = NumberRange.new(0, 360)
	flames.RotSpeed = NumberRange.new(-50, 50)
	flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.9), NumberSequenceKeypoint.new(0.5, 1.4), NumberSequenceKeypoint.new(1, 0.3) })
	flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) })
	flames.Color = ColorSequence.new(Color3.fromHex("#ffd27a"), Color3.fromHex("#ff5a1a"))
	flames.LightEmission = 0.8
	local inner = emitter("FlameCore", FIRE)
	inner.Rate = 14
	inner.Lifetime = NumberRange.new(0.3, 0.5)
	inner.Speed = NumberRange.new(1.2, 2.2)
	inner.SpreadAngle = Vector2.new(6, 6)
	inner.Rotation = NumberRange.new(0, 360)
	inner.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.0), NumberSequenceKeypoint.new(1, 0.2) })
	inner.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	inner.Color = ColorSequence.new(Color3.fromHex("#fff4c2"), Color3.fromHex("#ffb347"))
	inner.LightEmission = 1
	local sparks = emitter("Sparks", SPARK)
	sparks.Rate = 3
	sparks.Lifetime = NumberRange.new(1.4, 2.4)
	sparks.Speed = NumberRange.new(2.5, 5)
	sparks.SpreadAngle = Vector2.new(25, 25)
	sparks.Acceleration = Vector3.new(0, 1.2, 0)
	sparks.Size = NumberSequence.new(0.12)
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	sparks.Color = ColorSequence.new(Color3.fromHex("#ffb050"))
	sparks.LightEmission = 1
	local smoke = emitter("Smoke", SMOKE)
	smoke.Rate = 2.5
	smoke.Lifetime = NumberRange.new(3, 4.5)
	smoke.Speed = NumberRange.new(2, 3)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Acceleration = Vector3.new(0.6, 0.4, 0.3)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-15, 15)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.82), NumberSequenceKeypoint.new(1, 1) })
	smoke.Color = ColorSequence.new(Color3.fromHex("#9e9e9e"))
	smoke.LightInfluence = 0.6
	smoke.Parent = core
	local light = Instance.new("PointLight")
	light.Name = "FireLight"
	light.Color = Color3.fromHex("#ff9a4a")
	light.Range = 20
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = core
	-- Three log seats round it, facing the fire.
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2 + 0.25
		local r = 6.4
		local x, z = s.x + math.cos(a) * r, s.z + math.sin(a) * r
		local y = groundY(x, z)
		-- (Lying across the way to the fire; a seat's front looks at it.)
		local face = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(s.x, y, s.z))
		local body = log(m, face * CFrame.new(0, 0.75, 0), 6, 1.6, true)
		body.Name = "SeatLog"
		-- Little chocks either side so it doesn't roll.
		for _, side in { -1, 1 } do
			part(m, "Chock", Vector3.new(0.5, 0.4, 0.5), face * CFrame.new(side * 1.6, 0.15, 0.85), BARK_DARK, Enum.Material.Wood).CanQuery = false
		end
		local seats = Instance.new("Model")
		seats.Name = "Seats"
		seats.Parent = m
		for _, sx in { -1.4, 1.4 } do
			seat(seats, face * CFrame.new(sx, 1.45, 0))
		end
		if winter then
			-- Snow on the ends, brushed off where you sit.
			for _, sx in { -2.6, 2.6 } do
				lump(m, "Snow", Vector3.new(0.7, 0.3, 1.0), face * CFrame.new(sx, 1.55, 0), SNOW, Enum.Material.Snow)
			end
		end
		local pr = prompt(anchor(seats, "SitHere", face * CFrame.new(0, 1.6, 0), Vector3.new(4, 1, 1)), "Sit", "Campfire", 8)
		pr:SetAttribute("FunSit", true)
	end
	-- The woodpile: split logs stacked in a little pyramid, and a chopping stump with an axe in it.
	local wa = 3.5
	local wx, wz = s.x + math.cos(wa) * 10.5, s.z + math.sin(wa) * 10.5
	local pile = onGround(wx, wz, -wa)
	local n = 0
	for row = 0, 2 do
		for k = 0, 3 - row do
			n += 1
			log(m, pile * CFrame.new(0, 0.4 + row * 0.66, -1.1 + (k + row * 0.5) * 0.72) * CFrame.Angles(0, (n % 3 - 1) * 0.04, 0), 2.6, 0.7)
		end
	end
	if winter then
		lump(m, "Snow", Vector3.new(2.8, 0.4, 1.6), pile * CFrame.new(0, 2.0, 0), SNOW, Enum.Material.Snow)
	end
	local ta = 4.3
	local tx, tz = s.x + math.cos(ta) * 10, s.z + math.sin(ta) * 10
	local stump = onGround(tx, tz, ta)
	part(m, "Stump", Vector3.new(1.4, 1.9, 1.9), stump * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2), BARK, Enum.Material.Wood, Enum.PartType.Cylinder).CanCollide = true
	part(m, "StumpTop", Vector3.new(0.06, 1.65, 1.65), stump * CFrame.new(0, 1.31, 0) * CFrame.Angles(0, 0, math.pi / 2), CUT, Enum.Material.Wood, Enum.PartType.Cylinder)
	local axe = stump * CFrame.new(0.2, 1.3, 0) * CFrame.Angles(0, 0, math.rad(-35))
	part(m, "AxeHead", Vector3.new(0.7, 0.5, 0.12), axe * CFrame.new(0, 0.1, 0), IRON, Enum.Material.Metal)
	part(m, "AxeHandle", Vector3.new(0.16, 2.2, 0.16), axe * CFrame.new(0.2, 1.1, 0), PLANK, Enum.Material.Wood)
	local signA = s.i * 1.3 + 1.2
	local gx, gz = s.x + math.cos(signA) * (MeadowLand.FIRE_R + 5), s.z + math.sin(signA) * (MeadowLand.FIRE_R + 5)
	sign(m, onGround(gx, gz, -signA + math.pi / 2), "CAMPFIRE", 8.5)
end

-- The frozen pond's bank: a bench looking over the ice, rocks, frozen reeds, the sign.
local function pond(m: Model, s: any)
	local R = MeadowLand.POND_R
	local a0 = s.i * 0.9
	-- The bench: two log stools and a plank seat with a back.
	local ba = a0
	local bx, bz = s.x + math.cos(ba) * (R + 6), s.z + math.sin(ba) * (R + 6)
	local by = groundY(bx, bz)
	local face = CFrame.lookAt(Vector3.new(bx, by, bz), Vector3.new(s.x, by, s.z))
	for _, x in { -2.2, 2.2 } do
		part(m, "BenchLeg", Vector3.new(1.4, 1.2, 1.2), face * CFrame.new(x, 0.65, 0) * CFrame.Angles(0, 0, math.pi / 2), BARK, Enum.Material.Wood, Enum.PartType.Cylinder).CanCollide = true
	end
	part(m, "BenchSeat", Vector3.new(6, 0.35, 1.6), face * CFrame.new(0, 1.42, 0), PLANK, Enum.Material.WoodPlanks).CanCollide = true
	for _, x in { -2.2, 2.2 } do
		part(m, "BenchPost", Vector3.new(0.3, 2.0, 0.3), face * CFrame.new(x, 2.3, 0.7) * CFrame.Angles(math.rad(10), 0, 0), PLANK_DARK, Enum.Material.Wood)
	end
	part(m, "BenchBack", Vector3.new(6, 0.8, 0.22), face * CFrame.new(0, 2.85, 0.82) * CFrame.Angles(math.rad(10), 0, 0), PLANK, Enum.Material.WoodPlanks)
	lump(m, "Snow", Vector3.new(1.6, 0.25, 0.9), face * CFrame.new(2.4, 1.66, 0.1), SNOW, Enum.Material.Snow)
	local seats = Instance.new("Model")
	seats.Name = "Seats"
	seats.Parent = m
	for _, x in { -1.4, 1.4 } do
		seat(seats, face * CFrame.new(x, 1.6, 0))
	end
	prompt(anchor(seats, "SitHere", face * CFrame.new(0, 1.8, 0), Vector3.new(4, 1, 1)), "Sit", "Ice Pond", 8):SetAttribute("FunSit", true)
	-- Rocks and frozen reeds round the bank.
	for k = 0, 6 do
		local a = a0 + 0.8 + k * 0.72 + MeadowLand.hash(s.i, k, 5) * 0.3
		local d = R + 2.5 + MeadowLand.hash(s.i, k, 6) * 2.5
		local x, z = s.x + math.cos(a) * d, s.z + math.sin(a) * d
		local base = onGround(x, z, a)
		if k % 2 == 0 then
			stone(m, base * CFrame.new(0, 0.2, 0), 1.2 + MeadowLand.hash(s.i, k, 7) * 0.9, k * 0.29 + s.i * 0.07)
		else
			for j = 0, 5 do
				local ox, oz = (MeadowLand.hash(s.i * 9 + k, j, 8) - 0.5) * 2.4, (MeadowLand.hash(s.i * 9 + k, j, 9) - 0.5) * 1.6
				local h = 1.8 + MeadowLand.hash(s.i * 9 + k, j, 10) * 1.6
				local reed = base * CFrame.new(ox, h / 2 - 0.2, oz) * CFrame.Angles((ox - 1) * 0.08, 0, oz * 0.12)
				part(m, "Reed", Vector3.new(0.12, h, 0.12), reed, Color3.fromHex("#8d7a52"), Enum.Material.Grass).CanQuery = false
				if j % 2 == 0 then
					part(m, "ReedHead", Vector3.new(0.26, 0.7, 0.26), reed * CFrame.new(0, h / 2 - 0.2, 0), Color3.fromHex("#5d4630"), Enum.Material.Fabric, Enum.PartType.Cylinder).CanQuery = false
				end
			end
		end
	end
	local sa = a0 + math.pi
	local gx, gz = s.x + math.cos(sa) * (R + 7), s.z + math.sin(sa) * (R + 7)
	sign(m, onGround(gx, gz, -sa + math.pi / 2), "ICE POND", 8.5)
end

-- One spot's things, as a model (the preview tool builds them this way too).
function FunSpots._build(s: any, buildSeason: string?): Model
	season = buildSeason
	winter = buildSeason == "winter"
	local m = Instance.new("Model")
	m.Name = "FunSpot"
	m:SetAttribute("Kind", s.kind)
	m:SetAttribute("Spot", s.i)
	if s.kind == "hill" then
		hill(m, s)
	elseif s.kind == "fire" then
		fire(m, s)
	else
		pond(m, s)
	end
	return m
end

-- ---- Riding and sitting ----------------------------------------------------------------------
local rides: { [Player]: Model } = {}
local last: { [Player]: number } = {}
local folder: Folder

local function finish(player: Player)
	local m = rides[player]
	rides[player] = nil
	if m then
		m:Destroy()
	end
end

local function rider(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) or humanoid.Health <= 0 or humanoid.SeatPart then
		return nil, nil
	end
	-- (Not from a car: E is also the key that gets you out, and the car is welded round you.)
	if player:GetAttribute("Driving") == true then
		return nil, nil
	end
	return humanoid, root
end

local function ride(player: Player, prompt: ProximityPrompt, i: number)
	local s = MeadowLand.SPOTS[i]
	if not s or s.kind ~= "hill" or rides[player] then
		return
	end
	local humanoid, root = rider(player)
	local at = prompt.Parent
	if not (humanoid and root and at and at:IsA("BasePart")) or (root.Position - at.Position).Magnitude > 18 then
		return
	end
	local a = -4
	local x, z = s.x + s.fx * a, s.z + s.fz * a
	local start = CFrame.lookAt(Vector3.new(x, groundY(x, z) + 0.7, z), Vector3.new(x + s.fx, groundY(x, z) + 0.7, z + s.fz))
	local m, st = sled(folder, start, Color3.fromHex(SLEDS[(s.i + player.UserId) % #SLEDS + 1]), true)
	if not st then
		m:Destroy()
		return
	end
	m:SetAttribute("Rider", player.UserId)
	st:SetAttribute("Sled", i)
	rides[player] = m
	st:Sit(humanoid)
	pcall(function()
		st:SetNetworkOwner(player)
	end)
	-- Gone when its rider gets off (or the run ends: client/FunSpots), and in any case soon.
	st:GetPropertyChangedSignal("Occupant"):Connect(function()
		if st.Occupant == nil then
			task.delay(0.4, function()
				if rides[player] == m and st.Occupant == nil then
					finish(player)
				end
			end)
		end
	end)
	task.delay(45, function()
		if rides[player] == m then
			finish(player)
		end
	end)
end

local function sit(player: Player, prompt: ProximityPrompt)
	local humanoid, root = rider(player)
	local seats = prompt.Parent and prompt.Parent.Parent
	if not (humanoid and root and seats) then
		return
	end
	-- The free seat on that log nearest you.
	local best, bestD = nil, 12
	for _, d in seats:GetChildren() do
		if d:IsA("Seat") and not d.Occupant then
			local dist = (d.Position - root.Position).Magnitude
			if dist < bestD then
				best, bestD = d, dist
			end
		end
	end
	if best then
		best:Sit(humanoid)
	end
end

local started = false
-- Builds every spot (this season's) and handles their prompts. buildSeason: Catalog.SEASON.
function FunSpots.start(world: Instance, buildSeason: string?)
	if started then
		return
	end
	started = true
	folder = Instance.new("Folder")
	folder.Name = "FunSpots"
	folder.Parent = world
	for _, s in MeadowLand.spots(buildSeason) do
		local ok, m = pcall(FunSpots._build, s, buildSeason)
		if ok then
			m.Parent = folder
		else
			warn(`FunSpots: spot {s.i}: {m}`)
		end
	end
	season = buildSeason
	winter = buildSeason == "winter"
	local remotes = ReplicatedStorage:WaitForChild("Cartopia")
	local done = Instance.new("RemoteEvent")
	done.Name = "SledDone"
	done.Parent = remotes
	done.OnServerEvent:Connect(function(player: Player)
		finish(player)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if not prompt:IsDescendantOf(folder) then
			return
		end
		local now = os.clock()
		if now - (last[player] or 0) < 1 then
			return
		end
		last[player] = now
		local i = prompt:GetAttribute("FunSled")
		if typeof(i) == "number" then
			ride(player, prompt, i)
		elseif prompt:GetAttribute("FunSit") then
			sit(player, prompt)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		finish(player)
		last[player] = nil
	end)
end

return FunSpots
