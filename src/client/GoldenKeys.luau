--!strict
-- Golden Keys on the client (shared/GoldenKeys; server/GoldenKeys decides when one is reached):
-- draws the keys this player hasn't found yet, spinning and bobbing with a soft glow and sparkles,
-- and when the server says one is found it bursts, plays a sound and shows "Golden Key found! 7/20".
-- The keys are made here, on this player's screen only, so a found key simply isn't drawn, and
-- they collide with nothing (the stunt park's ramps and the soccer goal stay as they are).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Keys = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GoldenKeys")) :: any
local Ui = require(script.Parent.Ui)
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Juice = require(script.Parent.Juice)
local Held = require(script.Parent.Held) :: any

local GoldenKeys = {}

local GOLD = Color3.fromHex("#ffcc33")
local GOLD_DARK = Color3.fromHex("#e89a1c")
local GEM = Color3.fromHex("#fff3b0")
local SCALE = 1.6
local SPIN = 1.6 -- radians a second
local NEAR = 600 -- only keys this close to the camera move (the rest stay still, unseen)

local player = Players.LocalPlayer
local folder: Folder? = nil
local models: { [string]: { model: Model, base: Vector3, phase: number } } = {}
local known: { [string]: boolean }? = nil

local function part(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, neon: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Reflectance = if neon then 0 else 0.12
	p.Color = color
	p.Size = size * SCALE
	p.CFrame = CFrame.new(cf.Position * SCALE) * cf.Rotation
	p.Parent = m
	return p
end

-- A chunky old-fashioned key standing upright: a round bow with a glowing gem, a shaft, two teeth.
local function build(k: any): Model
	local m = Instance.new("Model")
	m.Name = "GoldenKey_" .. k.id
	local SEGS, R = 12, 1.7
	local seg = 2 * math.pi * R / SEGS + 0.25
	for i = 0, SEGS - 1 do
		local a = (i + 0.5) / SEGS * 2 * math.pi
		part(m, "Bow", Vector3.new(seg, 0.75, 0.75), CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, R, 0), GOLD)
	end
	local gem = part(m, "Gem", Vector3.new(1.3, 1.3, 1.3), CFrame.new(0, 2.3, 0), GEM, true)
	gem.Shape = Enum.PartType.Ball
	part(m, "Collar", Vector3.new(1.4, 0.5, 1.0), CFrame.new(0, 0.35, 0), GOLD_DARK)
	local shaft = part(m, "Shaft", Vector3.new(0.75, 4.3, 0.75), CFrame.new(0, -1.9, 0), GOLD)
	part(m, "Tooth", Vector3.new(1.3, 0.5, 0.75), CFrame.new(0.9, -3.0, 0), GOLD)
	part(m, "Tooth", Vector3.new(0.9, 0.5, 0.75), CFrame.new(0.7, -3.8, 0), GOLD)
	m.PrimaryPart = shaft
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 14
	light.Brightness = 1.4
	light.Shadows = false
	light.Parent = gem
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(GEM, GOLD)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Transparency = NumberSequence.new(0.1)
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Rate = 6
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = gem
	return m
end

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function toast(text: string, big: boolean?)
	local parent = root()
	if not parent then
		return
	end
	local l = Ui.text({
		Name = "KeyToast",
		Text = text,
		TextSize = if big then 30 else 26,
		TextColor3 = Color3.fromHex("#ffd23f"),
		ZIndex = 45,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.24),
		Size = UDim2.fromOffset(700, 44),
		Stroke = 2.5,
		Shadow = 3,
		TextWrapped = true,
		Parent = parent,
	})
	task.delay(if big then 5 else 3, function()
		l:Destroy()
	end)
end

-- A found key comes up in your hand for a moment (client/Held), with a burst of sparkles; or, if you're driving,
-- flies up and fades.
local function collect(id: string)
	local entry = models[id]
	models[id] = nil
	if not entry then
		return
	end
	local m = entry.model
	local gem = m:FindFirstChild("Gem") :: BasePart?
	local sparkle = gem and gem:FindFirstChild("Sparkle") :: ParticleEmitter?
	if sparkle then
		sparkle.Speed = NumberRange.new(8, 16)
		sparkle:Emit(40)
	end
	if Held.take(m) then
		return
	end
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			TweenService:Create(p, info, { Transparency = 1, Position = p.Position + Vector3.new(0, 6, 0) }):Play()
		end
	end
	task.delay(1.6, function()
		m:Destroy()
	end)
end

local function sync()
	local text = player:GetAttribute("GoldenKeys")
	if type(text) ~= "string" then
		return -- not loaded yet
	end
	local found = Keys.decode(text)
	local f = folder
	if not f then
		f = Instance.new("Folder")
		f.Name = "GoldenKeys"
		f.Parent = workspace
		folder = f
	end
	local first = known == nil
	local fresh = {}
	for _, k in Keys.LIST do
		if found[k.id] then
			if not first and not (known :: any)[k.id] then
				table.insert(fresh, k)
			end
			if models[k.id] then
				collect(k.id)
			end
		elseif not models[k.id] then
			local x, y, z = Keys.at(k)
			local m = build(k)
			local base = Vector3.new(x, y, z)
			m:PivotTo(CFrame.new(base))
			m.Parent = f
			models[k.id] = { model = m, base = base, phase = (#k.id * 1.7) % (2 * math.pi) }
		end
	end
	known = found
	if #fresh > 0 then
		local n = Keys.count(found)
		-- Gold sparkles where the key was, and paper on screen (client/Juice).
		local spot = Juice.playerSpot()
		if spot then
			Juice.world(spot, { big = true, size = 10 })
		end
		if n >= Keys.TOTAL then
			Juice.celebrate(3)
			Sfx.key()
			task.delay(0.6, Sfx.title)
			toast(`👑 All {Keys.TOTAL} Golden Keys! You're a {Keys.TITLE}!`, true)
		else
			Juice.confetti(nil, { count = 26, power = 0.8 })
			Sfx.key()
			toast(`🔑 Golden Key found! {n} / {Keys.TOTAL}`)
		end
	end
end

-- For the preview (tools/emulate/keys.luau): draw the keys for the attribute as it is now.
GoldenKeys._sync = sync
GoldenKeys._build = build

function GoldenKeys.start()
	player:GetAttributeChangedSignal("GoldenKeys"):Connect(function()
		local ok, err = pcall(sync)
		if not ok then
			warn("GoldenKeys:", err)
		end
	end)
	task.spawn(function()
		pcall(sync)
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
				local bob = math.sin(t * 2 + e.phase) * 0.6
				e.model:PivotTo(CFrame.new(e.base + Vector3.new(0, bob, 0)) * CFrame.Angles(0, t * SPIN + e.phase, 0))
			end
		end
	end)
end

return GoldenKeys
