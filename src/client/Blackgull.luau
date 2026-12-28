--!strict
-- Blackgull on this player's client (shared/Blackgull has its ground, road and tide, shared/
-- PrisonPlaces what stands on it; client/Farmland builds those, client/Prison runs the challenges):
--
--   - the barred gate in the north cliffs, its chain, and the key on the bus's hook;
--   - the place's own look from halfway through the tunnel: thick sea fog, and night until you've
--     driven out of there for good;
--   - the sea, which goes down off the road and comes back over it, and what happens if it comes back
--     over you;
--   - the tide clocks, the searchlights on the towers, gulls and drifting mist.
--
-- Nothing at all while it's closed (Blackgull.OPEN).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Prison = require(Shared:WaitForChild("Prison")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Folk = require(Shared:WaitForChild("IslandFolk")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local AnimalMeshes = require(script.Parent.AnimalMeshes) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local ClockShift = require(script.Parent.ClockShift) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Detail = require(script.Parent.Detail) :: any
local Farmland = require(script.Parent.Farmland) :: any
local SandKit = require(script.Parent.SandKit) :: any

local ClientGull = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)

local function state(): any
	return Prison.decode(player:GetAttribute("Blackgull") :: string?)
end

-- ---- The look -----------------------------------------------------------------------------------------

local SUMMER = 200 * 86400000 -- a day in July, for the sky's own calendar
local NIGHT = 0.5 -- the town clock's phase held out there (shared/Game/clock: 0.5 is midnight)
local DAWN = 0.74
ClientGull.TINT = Color3.new(0.93, 0.98, 1)
ClientGull.SATURATION = -0.06
local EASE = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local lookOn = false
local kept: { [Enum.Material]: Color3 } = {}
local grade: ColorCorrectionEffect? = nil
local tween: Tween? = nil
local fog: any = nil
local keptClock: number? = nil
local dawnFrom: number? = nil -- when the sun started up (the drive home)
local root0: Folder? = nil

local function setLook(on: boolean)
	if on == lookOn then
		return
	end
	lookOn = on
	local terrain = workspace.Terrain
	if on then
		for name, hex in Gull.GROUND do
			local m = (Enum.Material :: any)[name]
			kept[m] = terrain:GetMaterialColor(m)
			terrain:SetMaterialColor(m, Color3.fromHex(hex))
		end
		keptClock = ClockShift.frozen
		fog = { color = Color3.fromHex("#8fa6b4"), near = 90, far = 1050, owner = root0 }
		DayNight.setRaceFog(fog)
	else
		for m, c in kept do
			terrain:SetMaterialColor(m, c)
		end
		kept = {}
		ClockShift.frozen = keptClock
		keptClock = nil
		dawnFrom = nil
		if fog then
			DayNight.endRaceFog(fog)
			fog = nil
		end
	end
	local g = grade
	if not g then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "BlackgullCold"
		made.TintColor = Color3.new(1, 1, 1)
		made.Saturation = 0
		made.Parent = Lighting
		grade = made
		g = made
	end
	if tween then
		tween:Cancel()
	end
	local t = TweenService:Create(g :: ColorCorrectionEffect, EASE, {
		TintColor = if on then ClientGull.TINT else Color3.new(1, 1, 1),
		Saturation = if on then ClientGull.SATURATION else 0,
	})
	tween = t
	t:Play()
	DayNight.tropic = on
	player:SetAttribute("OnBlackgull", if on then true else nil)
end
ClientGull.setLook = setLook

-- The sky out there: midnight till they've got away, then their own time. The sun comes up over the
-- drive home (client/Prison calls dawn).
ClientGull.driving = false -- the Dark Drive is on: midnight, whether or not they've got away before
function ClientGull.dawn()
	ClientGull.driving = false
	dawnFrom = os.clock()
end
local function holdClock()
	if not lookOn then
		return
	end
	if ClientGull.driving then
		dawnFrom = nil
		ClockShift.frozen = clock.nextPhaseAt(NIGHT, SUMMER)
	elseif dawnFrom then
		local k = math.clamp((os.clock() - dawnFrom) / 26, 0, 1)
		ClockShift.frozen = clock.nextPhaseAt(NIGHT + (DAWN - NIGHT) * k * k * (3 - 2 * k), SUMMER)
	elseif state().out then
		ClockShift.frozen = keptClock
	else
		ClockShift.frozen = clock.nextPhaseAt(NIGHT, SUMMER)
	end
end

-- Whether p is out there: past the cliffs, or this far along the tunnel (studs).
local INSIDE_FROM = 270
function ClientGull.inside(p: Vector3): boolean
	if not Gull.near(p.X, p.Z) then
		return p.Y < -80 and Gull.onIsland(p.X, p.Z)
	end
	local d, s = Gull.off(Gull.TUNNEL, p.X, p.Z, 24)
	if d < 24 and Gull.inTunnel(p.X, p.Y, p.Z, 6) then
		return s > INSIDE_FROM
	end
	return Gull.reachable(p.X, p.Z) or (p.Y < -80 and Gull.onIsland(p.X, p.Z))
end

-- ---- The sea --------------------------------------------------------------------------------------------

local TILE = 2048
local SEA_SOUTH = -6206 -- its south edge, inside the cliffs' rock
local seaParts: { BasePart } = {}
local seaRest: { CFrame } = {}
local seaY: number? = nil

local function plain(parent: Instance, name: string, size: Vector3, cf: CFrame, hex: string, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(hex)
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function buildSea(parent: Instance)
	for i = -1, 1 do
		for j = 0, 2 do
			-- (Its top at y 0 in rest; a clear skin a little over a darker deep, so it reads as water.)
			local x, z = Gull.X + i * TILE, SEA_SOUTH - (j + 0.5) * TILE
			local top = plain(parent, "BlackgullSea", Vector3.new(TILE, 1, TILE), CFrame.new(x, -0.5, z), Gull.SEA)
			top.Transparency = 0.18
			top.Reflectance = 0.06
			local deep = plain(parent, "BlackgullDeep", Vector3.new(TILE, 1, TILE), CFrame.new(x, -3.2, z), "#12303f")
			for _, p in { top, deep } do
				table.insert(seaParts, p)
				table.insert(seaRest, p.CFrame)
			end
		end
	end
	seaY = nil
end
local function moveSea(level: number)
	if seaY and math.abs(seaY - level) < 0.01 then
		return
	end
	seaY = level
	local cfs = {}
	for i, c in seaRest do
		cfs[i] = c + Vector3.new(0, level, 0)
	end
	workspace:BulkMoveTo(seaParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
-- The sea's top now (client/Prison's birds' eye of it too). Someone who has driven out of there for
-- good has the road up whenever they come.
function ClientGull.tide(): (number, boolean, number)
	if state().out then
		return Gull.TIDE.low, true, math.huge
	end
	return Gull.tide(workspace:GetServerTimeNow())
end

-- ---- The tide clocks --------------------------------------------------------------------------------------

type Clock = { hand: { any }, at: CFrame, label: TextLabel, stroke: UIStroke }
local clocks: { Clock } = {}
local function buildClocks(Places: any, parent: Instance)
	for _, C in Places.CLOCKS do
		local frame = CFrame.new(C.x, C.y, C.z) * CFrame.Angles(0, C.yaw, 0)
		local m = Instance.new("Model")
		m.Name = "TideClock"
		m.Parent = parent
		local at = frame * CFrame.new(0, C.dial, 1.72)
		local hand = SandKit.parts(Places.clockHand(), at, m)
		local board = plain(m, "TideCount", Vector3.new(10.6, 2.6, 0.1), frame * CFrame.new(0, 6, 1.08) * CFrame.Angles(0, math.pi, 0), "#152029")
		board.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Brightness = 1.6
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.92, 0.8)
		label.TextScaled = true
		label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
		label.TextColor3 = Color3.fromHex("#8ff0a8")
		label.Text = "ROAD OPEN"
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Color = Color3.fromHex("#0a1218")
		stroke.Parent = label
		SignText.mark(label)
		label.Parent = gui
		gui.Parent = board
		table.insert(clocks, { hand = hand, at = at, label = label, stroke = stroke })
	end
end
local function clockText(open: boolean, left: number): (string, Color3)
	if left == math.huge then
		return "ROAD OPEN", Color3.fromHex("#8ff0a8")
	end
	local n = math.max(0, math.ceil(left))
	local count = string.format("%d:%02d", math.floor(n / 60), n % 60)
	if open then
		return "ROAD OPEN " .. count, if left < 30 then Color3.fromHex("#ffb35c") else Color3.fromHex("#8ff0a8")
	end
	return "OPENS IN " .. count, Color3.fromHex("#8fd0ff")
end
ClientGull._clockText = clockText
local shownText = ""
local function drawClocks(open: boolean, left: number)
	local text, colour = clockText(open, left)
	if text == shownText then
		return
	end
	shownText = text
	local T = Gull.TIDE
	local through = if left == math.huge then 0 elseif open then T.up - left else T.cycle - left
	for _, c in clocks do
		-- (Its face from its front: clockwise is -z turned.)
		SandKit.shift(c.hand, c.at * CFrame.Angles(0, 0, -through / T.cycle * math.pi * 2))
		c.label.Text = text
		c.label.TextColor3 = colour
	end
end

-- ---- The gate and its key ---------------------------------------------------------------------------------

local GATE_NEAR = 460
type GateNow = { model: Model, leaves: { { list: { any }, hinge: CFrame, side: number } }, chain: { any }, key: Model?, open: number }
local gate: GateNow? = nil
local hasKey = false
local ask: (string, string?) -> () = function() end
function ClientGull.wire(fn: (string, string?) -> ())
	ask = fn
end

local function leafAt(l: any, k: number): CFrame
	local e = k * k * (3 - 2 * k)
	return l.hinge * CFrame.Angles(0, -l.side * e * 1.62, 0)
end
local function dropGate()
	if gate then
		gate.model:Destroy()
		gate = nil
	end
end
local function buildGate(Places: any, parent: Instance)
	local G = Places.GATE
	local frame = CFrame.new(G.x, G.y, G.z) * CFrame.Angles(0, G.yaw, 0)
	local m = Instance.new("Model")
	m.Name = "BlackgullGate"
	m.Parent = parent
	local s = state()
	local now: GateNow = { model = m, leaves = {}, chain = {}, key = nil, open = if s.gate then 1 else 0 }
	for _, side in { -1, 1 } do
		-- (Hung from the portal's sides, swinging inward.)
		local hinge = frame * CFrame.new(side * (G.w / 2 - 0.1), 0.2, -1.4)
		local l = { list = {}, hinge = hinge, side = side }
		l.list = SandKit.parts(Places.gateLeaf(side), leafAt(l, now.open), m)
		table.insert(now.leaves, l)
	end
	gate = now
	if s.gate then
		return
	end
	now.chain = SandKit.parts(Places.gateChain(), frame * CFrame.new(0, 0, -1.4), m)
	local lock = frame * CFrame.new(0, 5, 0.6)
	local prompt = SandKit.prompt(SandKit.anchor(m, "ChainSpot", lock.X, lock.Y, lock.Z), "Unlock the chain", "Old Tunnel Gate", 14)
	prompt.Triggered:Connect(function()
		if not SandKit.afoot() then
			return
		end
		if not hasKey then
			SandKit.sfx("error")
			SandKit.toast("The chain is locked. Did the bus driver leave a key? 🔑")
			return
		end
		prompt.Enabled = false
		ask("gate")
	end)
	if not hasKey then
		local H = Places.HOOK
		local kx, ky, kz = Places.busPoint(H.u, H.y - 0.1, H.v - 0.85)
		local km = Instance.new("Model")
		km.Name = "GateKey"
		km.Parent = m
		local at = CFrame.new(kx, ky, kz) * CFrame.Angles(0, Places.BUS.yaw, 0)
		local list = SandKit.parts(Places.gateKey(), at, km)
		if list[1] then
			SandKit.sparkle(list[1].part, "#ffd98a", 4)
			SandKit.glow(list[1].part, "#ffd98a", 8, 0.8)
		end
		now.key = km
		SandKit.prompt(SandKit.anchor(km, "KeySpot", kx, ky, kz), "Take the key", "Bus Driver's Hook", 9).Triggered:Connect(function()
			if hasKey or not SandKit.afoot() then
				return
			end
			hasKey = true
			SandKit.sfx("unlock")
			SandKit.toast("You took the tunnel key 🔑")
			km:Destroy()
			now.key = nil
		end)
	end
end
local function stepGate(dt: number)
	local g = gate
	if not g then
		return
	end
	if g.open < 1 and state().gate then
		if #g.chain > 0 then
			for _, b in g.chain do
				b.part:Destroy()
			end
			g.chain = {}
			local spot = g.model:FindFirstChild("ChainSpot")
			if spot then
				spot:Destroy()
			end
			SandKit.play("rescue-clunk", 0.7, 0.7)
			SandKit.toast("The gate swings open. You can smell the sea 🌊")
		end
		g.open = math.min(1, g.open + dt / 2.6)
		for _, l in g.leaves do
			SandKit.shift(l.list, leafAt(l, g.open))
		end
	end
end

-- ---- Searchlights --------------------------------------------------------------------------------------------

type Lamp = { k: number, from: Vector3, beam: Beam, a: Part, b: Part, pool: Part, pool2: Part }
local lamps: { Lamp } = {}
-- A beam of light with soft edges: the Searchlight aura's picture, which fades out to either side (and
-- so is drawn a little wider).
function ClientGull.soften(b: Beam)
	local pic = AuraTextures.towerbeam
	if pic and pic.id ~= 0 then
		Pictures.set(b, "Texture", pic.id)
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureLength = 1
		b.TextureSpeed = 0
		b.Width0 *= 1.35
		b.Width1 *= 1.35
	end
end
-- A searchlight from `from`, its pool r studs round: its head, the end of its beam, and the pool's two
-- rounds. (client/PrisonDrive makes its own seven so.)
function ClientGull.lamp(m: Instance, from: Vector3, r: number): (Part, Part, Beam, Part, Part)
	local a = plain(m, "LampHead", Vector3.new(4.4, 4.4, 4.4), CFrame.new(from), "#fff6dc", Enum.Material.Neon)
	a.Shape = Enum.PartType.Ball
	local b = plain(m, "LampEnd", Vector3.new(1, 1, 1), CFrame.new(from), "#ffffff")
	b.Transparency = 1
	local at0, at1 = Instance.new("Attachment"), Instance.new("Attachment")
	at0.Parent, at1.Parent = a, b
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = at0, at1
	beam.Width0, beam.Width1 = 3.4, r * 2
	beam.FaceCamera = true
	beam.LightEmission = 0.85
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(Color3.fromHex("#fff1c8"))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.6, 0.76), NumberSequenceKeypoint.new(1, 0.88) })
	beam.Segments = 6
	ClientGull.soften(beam)
	beam.Parent = a
	local function pool(q: number, t0: number): Part
		local p = plain(m, "LampPool", Vector3.new(0.16, q * 2, q * 2), CFrame.new(from), "#fff1c8", Enum.Material.Neon)
		p.Shape = Enum.PartType.Cylinder
		p.Transparency = t0
		return p
	end
	local p1, p2 = pool(r, 0.8), pool(r * 0.66, 0.8)
	local light = Instance.new("PointLight")
	light.Range = r * 1.9
	light.Brightness = 1.6
	light.Color = Color3.fromHex("#fff1c8")
	light.Shadows = false
	light.Parent = b
	return a, b, beam, p1, p2
end
local function buildLamps(Places: any, parent: Instance)
	for k, L in Prison.LAMPS do
		local t = Places.TOWERS[L.tower]
		local from = Vector3.new(Gull.X + t[1], Gull.TOP + 73, Gull.Z + t[2])
		local m = Instance.new("Model")
		m.Name = "Searchlight"
		m.Parent = parent
		local a, b, beam, p1, p2 = ClientGull.lamp(m, from, L.r)
		table.insert(lamps, { k = k, from = from, beam = beam, a = a, b = b, pool = p1, pool2 = p2 })
	end
end
-- (client/Prison turns lamps 1 and 2 off for the Dark Drive's own.)
ClientGull.lampsOff = false
local lampsShown = true
local function drawLamps(now: number, eye: Vector3)
	local show = lookOn and not ClientGull.lampsOff and Vector3.new(eye.X - Gull.X, 0, eye.Z - Gull.Z).Magnitude < 1100 and eye.Y > -40
	if show ~= lampsShown then
		lampsShown = show
		for _, l in lamps do
			l.beam.Enabled = show
			for _, p in { l.pool, l.pool2 } do
				p.Transparency = if show then 0.8 else 1
			end
			local light = l.b:FindFirstChildOfClass("PointLight")
			if light then
				light.Enabled = show
			end
		end
	end
	if not show then
		return
	end
	local parts, cfs = {}, {}
	for _, l in lamps do
		local u, v = Prison.lampAt(l.k, now)
		local y = if l.k <= 2 then Gull.TOP else math.max(seaY or 0, Gull.sample(Gull.X + u, Gull.Z + v).h)
		local at = Vector3.new(Gull.X + u, y + 0.34, Gull.Z + v)
		local flat = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
		table.insert(parts, l.b)
		table.insert(cfs, CFrame.new(at + Vector3.new(0, 1.4, 0)))
		table.insert(parts, l.pool)
		table.insert(cfs, flat)
		table.insert(parts, l.pool2)
		table.insert(cfs, flat + Vector3.new(0, 0.05, 0))
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ---- Mist and gulls -------------------------------------------------------------------------------------------

local MIST_NEAR = 640
type Mist = { at: Vector3, emitter: ParticleEmitter, gate: boolean }
local mists: { Mist } = {}
local function buildMist(Places: any, parent: Instance)
	local thin = if Detail.low() then 0.5 else 1
	for i, c in Places.mist() do
		local wide = c[4]
		local p = plain(parent, "SeaMist", Vector3.new(wide, 0.2, wide * 0.8), CFrame.new(c[1], c[2], c[3]), "#ffffff")
		p.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Name = "SeaMist"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.EmissionDirection = Enum.NormalId.Top
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-6, 6)
		e.LightInfluence = 1
		e.Color = ColorSequence.new(Color3.fromHex("#e6f0f5"))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.88), NumberSequenceKeypoint.new(0.65, 0.92), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7 + wide * 0.08), NumberSequenceKeypoint.new(1, 15 + wide * 0.18) })
		e.Lifetime = NumberRange.new(7, 11)
		e.Rate = 4 * c[5] * thin
		e.Speed = NumberRange.new(0.6, 1.6)
		e.SpreadAngle = Vector2.new(24, 24)
		e.Acceleration = Vector3.new(0.3, 0.03, 0.2)
		e.Enabled = false
		e.Parent = p
		table.insert(mists, { at = p.CFrame.Position, emitter = e, gate = i <= 2 })
	end
end

local BIRD_NEAR = 600
type Bird = { a: any, parts: { BasePart }, rests: { CFrame }, pieces: { any }, model: string, shown: boolean }
local birds: { Bird } = {}
local function buildBirds(Places: any, parent: Instance)
	local low = Detail.low()
	for i, a in Places.birds() do
		if low and not a.gate and i % 2 == 0 then
			continue
		end
		local pieces = Folk.pieces(a.look)
		local parts: { BasePart }, rests: { CFrame } = {}, {}
		for _, p in pieces do
			local part, cf = Farmland.makePart(p, CFrame.identity)
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
			part.CFrame = HIDDEN
			part.Parent = parent
			table.insert(parts, part)
			table.insert(rests, cf)
		end
		table.insert(birds, { a = a, parts = parts, rests = rests, pieces = pieces, model = Folk.model(a.look), shown = false })
	end
end
local function drawBirds(t: number, eye: Vector3)
	local parts, cfs = {}, {}
	for _, b in birds do
		local a = b.a
		local seen = (a.gate or lookOn) and (Vector3.new(a.x, a.y, a.z) - eye).Magnitude < BIRD_NEAR
		if seen then
			b.shown = true
			local k = a.phase + t
			local th = k * a.speed
			local s = if a.speed < 0 then -1 else 1
			local at = CFrame.new(a.x + math.cos(th) * a.r, a.y + math.sin(k * 0.7) * 1.5, a.z + math.sin(th) * a.r) * CFrame.Angles(0, math.atan2(-math.sin(th) * s, math.cos(th) * s), 0)
			local bones = AnimalMeshes.bones(b.model, 1, AnimalMeshes.flap(t, a.phase, 1.6))
			for i, part in b.parts do
				table.insert(parts, part)
				table.insert(cfs, at * AnimalMeshes.moved(b.pieces[i], b.rests[i], bones) * AnimalMeshes.turnOf(b.pieces[i]))
			end
		elseif b.shown then
			b.shown = false
			for _, part in b.parts do
				table.insert(parts, part)
				table.insert(cfs, HIDDEN)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ---- Caught by the sea -----------------------------------------------------------------------------------------

local sinking = false
-- Back on dry land behind a fade, with the car if they were in it: the landing, or the island's own
-- end of the road for someone who was already ashore.
local function rescue(Places: any, p: Vector3)
	if sinking or SandKit.moving then
		return
	end
	sinking = true
	local u, v = Gull.toIsland(p.X, p.Z)
	local ashore = Gull.onIsland(p.X, p.Z) and math.sqrt(u * u + v * v) < Gull.shore(math.atan2(v, u)) * 1.12
	local x, y, z, yaw
	if ashore then
		x, z = Gull.fromIsland(-70, 270)
		y, yaw = Gull.TOP + 0.5, -math.pi / 2
	else
		local D = Places.LANDING
		x, y, z, yaw = D.x, D.y, D.z, D.yaw
	end
	local words = "The sea came back over the road! Check the tide clock 🌊"
	if player:GetAttribute("Driving") == true and CarDrive.isActive() then
		task.spawn(function()
			local f = SandKit.flash("#0b2230", 0.35)
			task.wait(0.45)
			local character, root, humanoid = SandKit.body()
			if character and root and humanoid then
				CarDrive.place(CFrame.new(x, y + humanoid.HipHeight + root.Size.Y / 2 + 0.6, z) * CFrame.Angles(0, yaw, 0))
			end
			task.wait(0.4)
			SandKit.unflash(f)
			SandKit.toast(words)
			sinking = false
		end)
	else
		if not SandKit.move({ x = x, y = y, z = z, yaw = yaw }, { colour = "#0b2230", words = words, after = function()
			sinking = false
		end }) then
			sinking = false
		end
	end
end

local warned = 0
local function watchTide(Places: any, p: Vector3, feet: number, level: number, open: boolean, left: number)
	if feet < level - Gull.CAUGHT and p.Z < Gull.LANDING.z + 40 and p.Y > -60 then
		rescue(Places, p)
		return
	end
	-- (A word to someone still out on the road with the sea about to turn.)
	local _, s = Gull.off(Gull.ROAD, p.X, p.Z, 40)
	local on = p.Y < 24 and s > Gull.AFLOAT and s < Gull.ASHORE and Gull.near(p.X, p.Z)
	if on and open and left < 45 and warned == 0 then
		warned = 1
		SandKit.toast("The tide is turning! Get off the road 🌊")
	elseif on and open and left < 15 and warned == 1 then
		warned = 2
		SandKit.toast("The sea is coming back! 15 seconds 🌊")
	elseif not open or left > 60 then
		warned = 0
	end
end

-- ---- Each frame ---------------------------------------------------------------------------------------------------

function ClientGull.start()
	if not Gull.OPEN then
		return
	end
	local Places: any = nil
	local far: Folder? = nil -- the sea, lamps, gulls: kept once made
	local last = -math.huge
	local near = false
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		PlaceSounds.place("blackgull", function()
			return if lookOn and player:GetAttribute("InPrison") ~= true then 1 else 0
		end)
	end)
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local _, root, humanoid = SandKit.body()
		local cam = workspace.CurrentCamera
		local p = if root then root.Position elseif cam then cam.Focus.Position else nil
		if not p then
			return
		end
		local eye = if cam then cam.CFrame.Position else p
		if now - last >= 0.5 then
			last = now
			near = Gull.near(p.X, p.Z, 700)
			if near and not Places then
				Places = require(Shared:WaitForChild("PrisonPlaces")) :: any
				local f = Instance.new("Folder")
				f.Name = "Blackgull"
				f.Parent = workspace
				far = f
				root0 = f
				buildSea(f)
				buildClocks(Places, f)
				buildLamps(Places, f)
				buildMist(Places, f)
				buildBirds(Places, f)
			end
			setLook(ClientGull.inside(p))
			-- (What stands out there is built from a little further back in the tunnel.)
			local d, s = Gull.off(Gull.TUNNEL, p.X, p.Z, 24)
			Farmland.gull = lookOn or (near and d < 24 and s > INSIDE_FROM - 150 and Gull.inTunnel(p.X, p.Y, p.Z, 6))
			if Places then
				for _, m in mists do
					m.emitter.Enabled = near and (m.gate or lookOn) and (m.at - eye).Magnitude < MIST_NEAR
				end
				local G = Places.GATE
				local close = (Vector3.new(G.x, G.y, G.z) - p).Magnitude < GATE_NEAR
				if close and not gate and player:GetAttribute("Blackgull") ~= nil then
					buildGate(Places, far :: Folder)
				elseif not close and gate then
					dropGate()
				end
			end
		end
		if not near or not Places then
			return
		end
		holdClock()
		local level, open, left = ClientGull.tide()
		-- (A slow swell on it.)
		moveSea(level + math.sin(now * 0.55) * 0.16)
		drawClocks(open, left)
		drawLamps(workspace:GetServerTimeNow(), eye)
		drawBirds(now, eye)
		stepGate(dt)
		if lookOn and root and humanoid and not sinking then
			watchTide(Places, p, p.Y - root.Size.Y / 2 - humanoid.HipHeight, level, open, left)
		end
	end)
end

return ClientGull
