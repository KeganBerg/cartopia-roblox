--!strict
-- Mango Key's seashells on the client (shared/IslandShells; server/IslandShells decides when one is
-- reached):
--   - draws the shells this player hasn't found yet while they're on the island (client/Island sets
--     OnIsland): pearly scallops and pink-lipped conches, standing up, turning slowly and bobbing,
--     with a soft light and a few sparkles so they catch the eye from a distance;
--   - when the server says one is found it bursts, plays a soft sparkle and shows "🐚 7 / 30";
--   - the 🐚 counter: a small pill in the top-centre stack (client/RacewayHud.layout), only while
--     on the island (no HUD button of its own: Kegan, 2026-12-23); tapping it opens the tracker
--     (client/Panels/Shells). Popups/Shells shows the prize card for all 30.
-- The shells are made on this player's screen only, so a found one simply isn't drawn, and they
-- collide with nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shells = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IslandShells")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion) :: any
local Juice = require(script.Parent.Juice)

local IslandShells = {}

local SPIN = 0.9 -- radians a second
local NEAR = 500 -- only shells this close to the camera move
local PEARL = Color3.fromHex("#fff6ee")

local player = Players.LocalPlayer
local folder: Folder? = nil
local models: { [string]: { model: Model, base: Vector3, phase: number } } = {}
local known: { [string]: boolean }? = nil
local pill: { holder: Frame, count: TextLabel }? = nil

local function part(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mesh: Vector3?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Reflectance = 0.06
	p.Color = color
	p.Size = if mesh then size * mesh else size
	p.CFrame = cf
	if mesh then
		-- (A sphere mesh fills the part's box, so it stretches into an egg or a flat dome: a Ball part
		-- is always round.)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
	end
	p.Parent = m
	return p
end

-- A scallop standing on its hinge, tipped back a little: a fluted fan of overlapping ribs in coral
-- and cream, the two little ears at the hinge, and a pearl in front.
local function scallop(m: Model): Part
	local hinge = CFrame.new(0, -0.95, 0) * CFrame.Angles(math.rad(-16), 0, 0)
	local body = part(m, "Body", Vector3.new(1, 1, 1), hinge * CFrame.new(0, 0.95, -0.12), Color3.fromHex("#ff9f86"), Vector3.new(3.0, 2.0, 0.42))
	local RIBS = 9
	for i = 0, RIBS - 1 do
		local a = math.rad(-64 + i * (128 / (RIBS - 1)))
		local c = if i % 2 == 0 then Color3.fromHex("#ff7f73") else Color3.fromHex("#ffe9dc")
		local len = 2.05 - math.abs(i - (RIBS - 1) / 2) * 0.05
		part(m, "Rib", Vector3.new(1, 1, 1), hinge * CFrame.Angles(0, 0, -a) * CFrame.new(0, len / 2, 0.02), c, Vector3.new(0.66, len, 0.34))
	end
	for _, sx in { -1, 1 } do
		part(m, "Ear", Vector3.new(1, 1, 1), hinge * CFrame.new(sx * 0.4, 0.08, 0.06), Color3.fromHex("#ff9c86"), Vector3.new(0.6, 0.36, 0.26))
	end
	part(m, "Pearl", Vector3.new(0.5, 0.5, 0.5), hinge * CFrame.new(0, 0.32, 0.36), PEARL, Vector3.new(1, 1, 1), Enum.Material.Glass)
	body.Reflectance = 0.1
	return body
end

-- A conch lying on its side: a cream spiral of swelling whorls with brown bands, a pointed spire,
-- and a wide pink lip curling out of its mouth.
local function conch(m: Model): Part
	local base = CFrame.Angles(0, 0, math.rad(-12))
	local whorls = {
		{ 0.0, 1.6, 1.35 },
		{ 0.85, 1.25, 1.05 },
		{ 1.45, 0.9, 0.78 },
		{ 1.85, 0.6, 0.52 },
		{ 2.12, 0.36, 0.32 },
	}
	local body: Part? = nil
	for i, w in whorls do
		local c = if i % 2 == 0 then Color3.fromHex("#e8c9a0") else Color3.fromHex("#f7e7cf")
		local p = part(m, "Whorl", Vector3.new(1, 1, 1), base * CFrame.new(w[1] - 0.9, 0, 0), c, Vector3.new(w[2] * 1.05, w[3], w[3]))
		body = body or p
		-- A brown band round each whorl's middle.
		part(m, "Band", Vector3.new(1, 1, 1), base * CFrame.new(w[1] - 0.9 + w[2] * 0.12, 0, 0), Color3.fromHex("#b07850"), Vector3.new(w[2] * 0.22, w[3] * 1.02, w[3] * 1.02))
	end
	part(m, "Spire", Vector3.new(1, 1, 1), base * CFrame.new(1.38, 0, 0), Color3.fromHex("#d9b48a"), Vector3.new(0.42, 0.16, 0.16))
	-- Little knobs along the shoulder.
	for i = 0, 3 do
		part(m, "Knob", Vector3.new(0.26, 0.26, 0.26), base * CFrame.new(-0.6 + i * 0.5, 0.62 - i * 0.08, 0), Color3.fromHex("#f3dcc0"), Vector3.new(1, 1, 1))
	end
	part(m, "Lip", Vector3.new(1, 1, 1), base * CFrame.new(-0.7, -0.18, 0.46) * CFrame.Angles(0, math.rad(-18), 0), Color3.fromHex("#ff8fa6"), Vector3.new(1.5, 1.05, 0.26))
	part(m, "Mouth", Vector3.new(1, 1, 1), base * CFrame.new(-0.72, -0.16, 0.56) * CFrame.Angles(0, math.rad(-18), 0), Color3.fromHex("#ffd6de"), Vector3.new(0.95, 0.6, 0.1))
	return body :: Part
end

local function build(s: any): Model
	local m = Instance.new("Model")
	m.Name = "Seashell_" .. s.id
	local core = if s.kind == "conch" then conch(m) else scallop(m)
	m.PrimaryPart = core
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#ffe2d0")
	light.Range = 10
	light.Brightness = 1.1
	light.Shadows = false
	light.Parent = core
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(PEARL, Color3.fromHex("#ffb3c6"))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Transparency = NumberSequence.new(0.15)
	sparkle.Lifetime = NumberRange.new(0.8, 1.3)
	sparkle.Rate = 4
	sparkle.Speed = NumberRange.new(0.6, 2)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = core
	return m
end

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function found(): { [string]: boolean }?
	local text = player:GetAttribute("IslandShells")
	if type(text) ~= "string" then
		return nil
	end
	return Shells.decode(text)
end

-- ---- The 🐚 counter ------------------------------------------------------------------------------

local function refreshPill()
	local p = pill
	local have = found()
	if p and have then
		local n = Shells.count(have)
		Ui.setText(p.count, `{n} / {Shells.TOTAL}`)
		Ui.setColor(p.count, if n >= Shells.TOTAL then Color3.fromHex("#ffd23f") else Ui.WHITE)
	end
end

local function showPill(on: boolean)
	local RacewayHud = require(script.Parent.RacewayHud) :: any
	if not on then
		if pill then
			pill.holder:Destroy()
			pill = nil
			RacewayHud.layout()
		end
		return
	end
	if pill then
		return
	end
	local parent = root()
	if not parent then
		return
	end
	local shadow, face = Ui.pill({
		Name = "ShellPill",
		ZIndex = 38,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(150, 44),
		Parent = parent,
	}, 22)
	Ui.emojiIcon({ Text = "🐚", TextSize = 26, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(34, 44), Parent = face })
	local count = Ui.text({ Name = "Count", Text = "", TextSize = 24, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -54, 1, 0), Stroke = 2, Parent = face })
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Text = ""
	tap.BackgroundTransparency = 1
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = face.ZIndex + 5
	tap.Parent = face
	Ui.onTap(tap, function()
		local Hud = require(script.Parent:WaitForChild("Hud")) :: any
		if Hud.open then
			Hud.open("shells")
		end
	end)
	pill = { holder = shadow, count = count }
	refreshPill()
	pcall(Motion.pop, shadow)
	RacewayHud.layout()
end

-- ---- The shells in the world ---------------------------------------------------------------------

-- A found shell flies up, grows and fades, with a burst of sparkles.
local function collect(id: string)
	local entry = models[id]
	models[id] = nil
	if not entry then
		return
	end
	local m = entry.model
	local core = m.PrimaryPart
	local sparkle = core and core:FindFirstChild("Sparkle") :: ParticleEmitter?
	if sparkle then
		sparkle.Speed = NumberRange.new(6, 12)
		sparkle:Emit(30)
	end
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			TweenService:Create(p, info, { Transparency = 1, Position = p.Position + Vector3.new(0, 5, 0) }):Play()
		end
	end
	task.delay(1.4, function()
		m:Destroy()
	end)
end

local function clear()
	for id, e in models do
		e.model:Destroy()
		models[id] = nil
	end
end

local function onIsland(): boolean
	return player:GetAttribute("OnIsland") == true
end

local function sync()
	local have = found()
	if not have then
		return -- not loaded yet
	end
	local first = known == nil
	local fresh = 0
	for _, s in Shells.LIST do
		if have[s.id] then
			if not first and not (known :: any)[s.id] then
				fresh += 1
			end
			if models[s.id] then
				collect(s.id)
			end
		end
	end
	known = have
	refreshPill()
	if not onIsland() then
		clear()
		return
	end
	local f = folder
	if not f then
		f = Instance.new("Folder")
		f.Name = "IslandShells"
		f.Parent = workspace
		folder = f
	end
	for _, s in Shells.LIST do
		if not have[s.id] and not models[s.id] then
			local m = build(s)
			local base = Vector3.new(s.x, s.y, s.z)
			m:PivotTo(CFrame.new(base))
			m.Parent = f
			models[s.id] = { model = m, base = base, phase = (#s.id * 1.3) % (2 * math.pi) }
		end
	end
	if fresh > 0 then
		local n = Shells.count(have)
		local spot = Juice.playerSpot()
		if spot then
			Juice.world(spot, { size = 7 })
		end
		local Sfx = require(script.Parent.Sounds.Sfx) :: any
		Sfx.sparkle()
		local parent = root()
		if parent and n < Shells.TOTAL then
			local Hud = require(script.Parent:WaitForChild("Hud")) :: any
			if Hud.toast then
				Hud.toast(`🐚 {n} / {Shells.TOTAL}`)
			end
		end
	end
end

-- For the previews (tools/emulate/shells.luau).
IslandShells._sync = sync
IslandShells._pill = showPill
IslandShells._build = build

function IslandShells.start()
	local function island()
		local on = onIsland()
		pcall(showPill, on)
		local ok, err = pcall(sync)
		if not ok then
			warn("IslandShells:", err)
		end
	end
	player:GetAttributeChangedSignal("IslandShells"):Connect(function()
		local ok, err = pcall(sync)
		if not ok then
			warn("IslandShells:", err)
		end
	end)
	player:GetAttributeChangedSignal("OnIsland"):Connect(island)
	task.spawn(island)
	-- In a race (or a heist, a job...) the counter steps out of the stack and comes back after.
	task.spawn(function()
		local RaceLock = require(script.Parent.RaceLock) :: any
		while true do
			task.wait(0.5)
			local p = pill
			if p then
				local busy = RaceLock.active and RaceLock.active() == true
				if p.holder.Visible == busy then
					p.holder.Visible = not busy
					local RacewayHud = require(script.Parent.RacewayHud) :: any
					RacewayHud.layout()
				end
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam or next(models) == nil then
			return
		end
		local at = cam.CFrame.Position
		local t = os.clock()
		for _, e in models do
			if (e.base - at).Magnitude < NEAR then
				local bob = math.sin(t * 1.6 + e.phase) * 0.35
				e.model:PivotTo(CFrame.new(e.base + Vector3.new(0, bob, 0)) * CFrame.Angles(0, t * SPIN + e.phase, 0))
			end
		end
	end)
end

return IslandShells
