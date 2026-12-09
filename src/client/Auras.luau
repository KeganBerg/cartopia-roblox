--!strict
-- Auras from Lucky Roll (server/Rolls, odds in shared/RollOdds): the one a player wears is drawn
-- around them, behind their car while they drive, with its name over their head. Every player's
-- worn aura is their "Aura" attribute, so everyone sees everyone's.
--
-- Kept light for phones: a handful of particles each (a dozen or two alive at once), other
-- players' auras only when they're near, and Saver graphics (or a slow frame rate) thins them
-- and drops other players' trails. Roblox's own textures only, nothing to upload.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Auras = {}

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"

-- How near another player must be for their aura to be drawn (studs; Saver: NEAR_SAVER).
local NEAR = 140
local NEAR_SAVER = 60

-- One emitter: where on the body (from the root, studs), what it throws and how.
export type Emit = {
	at: Vector3,
	tex: string,
	rate: number,
	life: { number },
	speed: { number },
	spread: number?,
	size: { number },
	accel: Vector3?,
	light: number?,
	spin: number?,
	drag: number?,
	colors: { string }?,
	locked: boolean?,
}
-- A glowing ring round the body (y from the root, radius), as two curved beams.
export type Ring = { y: number, r: number, width: number, colors: { string }, speed: number? }
export type Look = {
	colors: { string }, -- for the menu's swatch and the name tag (first, last)
	blurb: string,
	emit: { Emit },
	ring: Ring?,
	trail: { width: number, life: number, colors: { string } }?,
}

local V = Vector3.new
Auras.LOOKS = {
	glow = {
		colors = { "#fff6c8", "#ffe082" },
		blurb = "A soft warm glow",
		emit = { { at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 1.4, 1.8 }, speed = { 0, 0 }, size = { 5, 6.5 }, light = 0.4, colors = { "#fff3c4" }, locked = true } },
	},
	breeze = {
		colors = { "#d9fbff", "#7fd8ff" },
		blurb = "Wisps of wind swirling round you",
		emit = { { at = V(0, -1.5, 0), tex = SMOKE, rate = 8, life = { 1, 1.4 }, speed = { 3, 5 }, spread = 180, size = { 0.8, 1.8 }, accel = V(0, 3, 0), spin = 160, colors = { "#e9fcff" }, drag = 2 } },
		trail = { width = 2, life = 0.5, colors = { "#e9fcff", "#7fd8ff" } },
	},
	leaves = {
		colors = { "#ffb347", "#c0392b" },
		blurb = "Autumn leaves drifting down",
		emit = { { at = V(0, 4, 0), tex = SPARK, rate = 8, life = { 2, 2.6 }, speed = { 1, 2 }, spread = 70, size = { 0.6, 0.5 }, accel = V(0, -3, 0), spin = 120, colors = { "#ff9f1c", "#e85d04", "#c0392b" } } },
		trail = { width = 2, life = 0.6, colors = { "#ffb347", "#c0392b" } },
	},
	ember = {
		colors = { "#ffd166", "#ff4d00" },
		blurb = "Glowing embers rising off you",
		emit = { { at = V(0, -2, 0), tex = SPARK, rate = 14, life = { 1, 1.6 }, speed = { 2, 4 }, spread = 35, size = { 0.45, 0.15 }, accel = V(0, 4, 0), light = 0.6, colors = { "#ffd166", "#ff4d00" } } },
		trail = { width = 2.4, life = 0.6, colors = { "#ffd166", "#ff4d00" } },
	},
	frost = {
		colors = { "#ffffff", "#7ec8ff" },
		blurb = "Snowflakes and a frosty breath",
		emit = {
			{ at = V(0, 3, 0), tex = SPARK, rate = 10, life = { 1.6, 2.2 }, speed = { 1, 2 }, spread = 90, size = { 0.5, 0.35 }, accel = V(0, -2, 0), spin = 90, light = 0.3, colors = { "#ffffff", "#bfe6ff" } },
			{ at = V(0, -2.6, 0), tex = SMOKE, rate = 3, life = { 1.4, 1.8 }, speed = { 1, 1.5 }, spread = 180, size = { 1, 2.2 }, colors = { "#dff3ff" }, drag = 2 },
		},
		trail = { width = 2.4, life = 0.7, colors = { "#ffffff", "#7ec8ff" } },
	},
	bubbles = {
		colors = { "#bdf3ff", "#ff9de6" },
		blurb = "Bubbles floating up and popping",
		emit = { { at = V(0, -1, 0), tex = GLOW, rate = 8, life = { 1.6, 2.2 }, speed = { 1.5, 2.5 }, spread = 60, size = { 0.6, 1 }, accel = V(0, 1.5, 0), light = 0.2, colors = { "#bdf3ff", "#ff9de6", "#b9ffcc" } } },
		trail = { width = 2.4, life = 0.7, colors = { "#bdf3ff", "#ff9de6" } },
	},
	thunder = {
		colors = { "#fff59d", "#5c6bff" },
		blurb = "Crackling sparks of lightning",
		emit = {
			{ at = V(0, 0, 0), tex = SPARK, rate = 16, life = { 0.3, 0.5 }, speed = { 5, 9 }, spread = 180, size = { 0.9, 0.1 }, light = 0.8, colors = { "#fffbe0", "#8fa8ff" } },
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 0.6, 0.9 }, speed = { 0, 0 }, size = { 5, 6 }, light = 0.5, colors = { "#7d8cff" }, locked = true },
		},
		ring = { y = -2.8, r = 2.4, width = 0.25, colors = { "#fff59d", "#5c6bff" }, speed = 3 },
		trail = { width = 2.8, life = 0.5, colors = { "#fff59d", "#5c6bff" } },
	},
	flamering = {
		colors = { "#ffe066", "#ff2d00" },
		blurb = "A ring of fire at your feet",
		emit = {
			{ at = V(2.2, -2.8, 0), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
			{ at = V(-2.2, -2.8, 0), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
			{ at = V(0, -2.8, 2.2), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
			{ at = V(0, -2.8, -2.2), tex = FIRE, rate = 6, life = { 0.6, 0.9 }, speed = { 2, 3 }, spread = 10, size = { 1.4, 0.3 }, light = 0.7, colors = { "#ffcf40", "#ff3d00" } },
		},
		ring = { y = -2.9, r = 2.2, width = 0.5, colors = { "#ffe066", "#ff2d00" }, speed = 2 },
		trail = { width = 3, life = 0.8, colors = { "#ffe066", "#ff2d00" } },
	},
	halo = {
		colors = { "#fffbe6", "#ffd54f" },
		blurb = "A golden halo and soft light",
		emit = { { at = V(0, 2.9, 0), tex = SPARK, rate = 8, life = { 1, 1.4 }, speed = { 0.5, 1 }, spread = 180, size = { 0.4, 0.05 }, light = 0.6, colors = { "#fff3b0" } } },
		ring = { y = 2.9, r = 1.1, width = 0.22, colors = { "#fffbe6", "#ffd54f" }, speed = 1 },
		trail = { width = 3, life = 0.9, colors = { "#fffbe6", "#ffd54f" } },
	},
	blossom = {
		colors = { "#ffd1e8", "#ff5fa2" },
		blurb = "A swirling storm of petals",
		emit = {
			{ at = V(0, 1, 0), tex = SPARK, rate = 16, life = { 1.6, 2.2 }, speed = { 3, 5 }, spread = 180, size = { 0.5, 0.4 }, accel = V(0, -1.5, 0), spin = 200, drag = 1.5, colors = { "#ffd1e8", "#ff8cc6", "#ffffff" } },
		},
		ring = { y = -2.6, r = 2.6, width = 0.2, colors = { "#ffd1e8", "#ff5fa2" }, speed = 1.5 },
		trail = { width = 3.2, life = 1, colors = { "#ffd1e8", "#ff5fa2" } },
	},
	galaxy = {
		colors = { "#b388ff", "#1a237e" },
		blurb = "Stars and a nebula orbiting you",
		emit = {
			{ at = V(0, 0, 0), tex = SPARK, rate = 18, life = { 1.4, 2 }, speed = { 0.5, 1.5 }, spread = 180, size = { 0.45, 0.05 }, light = 0.8, colors = { "#ffffff", "#b3e5fc" } },
			{ at = V(0, 0, 0), tex = SMOKE, rate = 3, life = { 2, 2.6 }, speed = { 0.4, 0.8 }, spread = 180, size = { 3, 5 }, light = 0.8, colors = { "#b388ff", "#536dfe" }, locked = true },
		},
		ring = { y = 0, r = 3, width = 0.22, colors = { "#e1bee7", "#536dfe" }, speed = 2 },
		trail = { width = 3.4, life = 1.1, colors = { "#b388ff", "#1a237e" } },
	},
	supernova = {
		colors = { "#ffffff", "#ff6d00" },
		blurb = "A blazing star, bursting with light",
		emit = {
			{ at = V(0, 0, 0), tex = GLOW, rate = 3, life = { 0.8, 1.1 }, speed = { 0, 0 }, size = { 5, 9 }, light = 0.5, colors = { "#fff3e0", "#ff6d00" }, locked = true },
			{ at = V(0, 0, 0), tex = SPARK, rate = 16, life = { 0.6, 1 }, speed = { 8, 12 }, spread = 180, size = { 0.7, 0.05 }, light = 0.8, drag = 3, colors = { "#ffffff", "#ffab40" } },
		},
		ring = { y = -0.5, r = 3.2, width = 0.35, colors = { "#ffffff", "#ff6d00" }, speed = 4 },
		trail = { width = 3.6, life = 1.2, colors = { "#ffffff", "#ff6d00" } },
	},
	crown = {
		colors = { "#ff5252", "#7c4dff" },
		blurb = "A rainbow crown and a trail of every colour",
		emit = {
			{ at = V(0, 2.7, 0), tex = SPARK, rate = 10, life = { 1, 1.4 }, speed = { 1, 2 }, spread = 180, size = { 0.45, 0.05 }, light = 0.6, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
			{ at = V(0, -1, 0), tex = SPARK, rate = 12, life = { 1.4, 1.8 }, speed = { 2, 3 }, spread = 180, size = { 0.45, 0.05 }, accel = V(0, 2, 0), light = 0.6, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
		},
		ring = { y = 2.55, r = 0.8, width = 0.3, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" }, speed = 2 },
		trail = { width = 4, life = 1.4, colors = { "#ff5252", "#ffd740", "#69f0ae", "#40c4ff", "#e040fb" } },
	},
} :: { [string]: Look }

local function seq(colors: { string }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(Color3.fromHex(colors[1]))
	end
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), Color3.fromHex(c)))
	end
	return ColorSequence.new(keys)
end
Auras.seq = seq

local function fade(): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.2), NumberSequenceKeypoint.new(0.75, 0.35), NumberSequenceKeypoint.new(1, 1) })
end

local function attach(root: BasePart, name: string, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = at
	a.Parent = root
	return a
end

-- Builds an aura on a body's root part (and its trail on `car`, when given). `thin` (0..1] scales
-- the particle rates. Everything made sits in one Folder-like list, returned for clearing.
function Auras.build(id: string, root: BasePart, head: BasePart?, thin: number, name: string?, tierColor: string?): { Instance }
	local look = Auras.LOOKS[id]
	local made: { Instance } = {}
	if not look then
		return made
	end
	for i, e in look.emit do
		local a = attach(root, `Aura{i}`, e.at)
		table.insert(made, a)
		local p = Instance.new("ParticleEmitter")
		p.Name = `Aura_{id}_{i}`
		p.Texture = e.tex
		p.Rate = math.max(1, e.rate * thin)
		p.Lifetime = NumberRange.new(e.life[1], e.life[2])
		p.Speed = NumberRange.new(e.speed[1], e.speed[2])
		p.SpreadAngle = Vector2.new(e.spread or 0, e.spread or 0)
		-- Sparks and embers drawn a little bigger than listed so they read on a phone screen.
		local k = if e.locked then 1 else 2.2
		p.Size = NumberSequence.new(e.size[1] * k, e.size[2] * k)
		p.Transparency = fade()
		p.Color = seq(e.colors or look.colors)
		p.LightEmission = e.light or 0
		p.Acceleration = e.accel or Vector3.zero
		p.Drag = e.drag or 0
		p.LockedToPart = e.locked == true
		p.EmissionDirection = Enum.NormalId.Top
		if e.spin then
			p.RotSpeed = NumberRange.new(-e.spin, e.spin)
			p.Rotation = NumberRange.new(0, 360)
		end
		p.Parent = a
	end
	local ring = look.ring
	if ring then
		-- A circle as two half-circles: each beam bends out along the attachments' X axis (turned
		-- to point along Z), 4/3 of the radius, the cubic curve's nearest match to a half-circle.
		local k = ring.r * 4 / 3
		local turn = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis)
		local a0 = attach(root, "AuraRing0", Vector3.new(-ring.r, ring.y, 0))
		local a1 = attach(root, "AuraRing1", Vector3.new(ring.r, ring.y, 0))
		a0.CFrame = CFrame.new(a0.Position) * turn
		a1.CFrame = CFrame.new(a1.Position) * turn
		table.insert(made, a0)
		table.insert(made, a1)
		-- Each half twice: a solid bright core and a wide faint glow round it.
		for half = 0, 1 do
			local s = if half == 0 then 1 else -1
			for layer = 0, 1 do
				local b = Instance.new("Beam")
				b.Name = if layer == 0 then `AuraRing{half}` else `AuraRingGlow{half}`
				b.Attachment0, b.Attachment1 = a0, a1
				b.CurveSize0, b.CurveSize1 = k * s, -k * s
				local w = if layer == 0 then ring.width else ring.width * 2.2
				b.Width0, b.Width1 = w, w
				b.Segments = 16
				b.FaceCamera = true
				b.Color = seq(ring.colors)
				-- A little light on the core keeps its colour (full light turns it white in daylight).
				b.LightEmission = if layer == 0 then 0.3 else 1
				b.Transparency = NumberSequence.new(if layer == 0 then 0 else 0.8)
				b.Parent = a0
			end
		end
	end
	-- The name over their head, in the tier's colour, close up only.
	if head and name then
		local g = Instance.new("BillboardGui")
		g.Name = "AuraName"
		g.Size = UDim2.fromOffset(160, 22)
		g.StudsOffset = Vector3.new(0, 3.4, 0)
		g.MaxDistance = 70
		g.LightInfluence = 0
		g.AlwaysOnTop = false
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = "✨ " .. name
		t.TextColor3 = Color3.fromHex(tierColor or look.colors[1])
		t.TextStrokeTransparency = 0.3
		t.Parent = g
		g.Parent = head
		table.insert(made, g)
	end
	return made
end

-- The trail behind a car (on its seat), removed with the rest.
function Auras.trail(id: string, seat: BasePart): { Instance }
	local look = Auras.LOOKS[id]
	local made: { Instance } = {}
	if not look or not look.trail then
		return made
	end
	local tr = look.trail
	local a0 = attach(seat, "AuraTrail0", Vector3.new(-tr.width / 2, -1.2, 1))
	local a1 = attach(seat, "AuraTrail1", Vector3.new(tr.width / 2, -1.2, 1))
	local t = Instance.new("Trail")
	t.Name = "AuraTrail"
	t.Attachment0, t.Attachment1 = a0, a1
	t.Lifetime = tr.life
	t.MinLength = 0.5
	t.Color = seq(tr.colors)
	t.LightEmission = 0.8
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
	t.FaceCamera = false
	t.Parent = a0
	table.insert(made, a0)
	table.insert(made, a1)
	return made
end

-- ── Who wears what ─────────────────────────────────────────────────────────────────────────────

type Worn = { id: string, root: BasePart, seat: BasePart?, thin: number, made: { Instance }, trail: { Instance } }
local worn: { [Player]: Worn } = {}

local function clear(list: { Instance })
	for _, i in list do
		i:Destroy()
	end
	table.clear(list)
end

local function drop(p: Player)
	local w = worn[p]
	if w then
		clear(w.made)
		clear(w.trail)
		worn[p] = nil
	end
end

local tierOf: ((string) -> any)? = nil
local names: { [string]: string } = {}

local function saver(): boolean
	local me = Players.LocalPlayer
	return me ~= nil and me:GetAttribute("Graphics") == "saver"
end

-- Brings one player's aura up to date: drawn, changed, or gone.
local slowFrames = false
local function update(p: Player, eye: Vector3?)
	local id = p:GetAttribute("Aura")
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local me = p == Players.LocalPlayer
	local low = saver() or slowFrames
	local near = me
		or (root ~= nil and root:IsA("BasePart") and eye ~= nil and (root.Position - eye).Magnitude < (if low then NEAR_SAVER else NEAR))
	if type(id) ~= "string" or not Auras.LOOKS[id] or not root or not root:IsA("BasePart") or not near then
		drop(p)
		return
	end
	local thin = if low then 0.4 else 1
	local w = worn[p]
	if w and (w.id ~= id or w.root ~= root or w.thin ~= thin) then
		drop(p)
		w = nil
	end
	if not w then
		local head = char and char:FindFirstChild("Head")
		local tier = if tierOf then tierOf(id) else nil
		w = {
			id = id,
			root = root,
			thin = thin,
			made = Auras.build(id, root, if head and head:IsA("BasePart") then head else nil, thin, names[id], tier and tier.color),
			trail = {},
		}
		worn[p] = w
	end
	assert(w)
	-- The car trail: theirs on any graphics, others' only off Saver.
	local seat = hum and hum.SeatPart
	if seat ~= w.seat then
		clear(w.trail)
		w.seat = seat
		if seat and (me or not low) then
			w.trail = Auras.trail(id, seat)
		end
	end
end

function Auras.start()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
	names = RollOdds.AURA_NAMES
	tierOf = function(id: string): any
		return RollOdds.tierOf(id, "auras")
	end
	local frame = 1 / 60
	RunService.Heartbeat:Connect(function(dt: number)
		frame = frame * 0.95 + dt * 0.05
	end)
	Players.PlayerRemoving:Connect(drop)
	local function watch(p: Player)
		p:GetAttributeChangedSignal("Aura"):Connect(function()
			local cam = workspace.CurrentCamera
			update(p, cam and cam.CFrame.Position)
		end)
		p.CharacterAdded:Connect(function()
			drop(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	task.spawn(function()
		while true do
			slowFrames = frame > 1 / 28
			local cam = workspace.CurrentCamera
			local eye = cam and cam.CFrame.Position
			for _, p in Players:GetPlayers() do
				local ok, err = pcall(update, p, eye)
				if not ok then
					warn(`[Cartopia] aura: {err}`)
				end
			end
			task.wait(0.5)
		end
	end)
end

return Auras
