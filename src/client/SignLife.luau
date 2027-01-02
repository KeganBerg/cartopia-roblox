--!strict
-- What the cities' shop signs do (shared/ShopSigns draws them, client/Farmland tags their pieces):
--   - after dark each sign near you lights the sidewalk in its own colour, and on a wet road that
--     colour runs towards you, as the lamps' does (client/Reflections, client/StreetShine);
--   - a neon name stutters as it comes on at dusk, and here and there one letter is on its way out,
--     buzzing off and on all night;
--   - late, some shops' OPEN turns to CLOSED (client/Interiors);
--   - a record shop's record turns over its door, a hot kitchen's hanging cup or bowl steams, and the
--     barber's stripes climb their pole.
-- Nothing on the ground by day, in races or indoors. Phones and Saver graphics get fewer lights, and no steam.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ShopSigns = require(Shared:WaitForChild("ShopSigns")) :: any
local ClockShift = require(script.Parent.ClockShift)
local Detail = require(script.Parent.Detail) :: any
local InteriorsClient = require(script.Parent.Interiors) :: any
local StreetGlow = require(script.Parent.StreetGlow)
local WindowLights = require(script.Parent.WindowLights) :: any

local SignLife = {}

-- pools, streaks: on the ground; lights: real ones, at the nearest signs.
SignLife.BUDGET = {
	high = { pools = 12, streaks = 7, lights = 2 },
	low = { pools = 4, streaks = 2, lights = 0 },
}
SignLife.POOL = { reach = 190, strength = 0.8, deep = 24, wide = 34 }
SignLife.STREAK = { strength = 0.6, thick = 5, max = 60 }
SignLife.LIGHT = { range = 20, brightness = 1.1, reach = 90 }
SignLife.NEAR = 130 -- pieces move this near

-- ---------- Light on the sidewalk ----------
type Sign = { part: BasePart, at: Vector3, color: Color3, k: number, want: boolean, level: number, pool: any, streak: any, d: number }
local signs: { [BasePart]: Sign } = {}
local idle: { any } = {}
local function put(f: any)
	if f then
		StreetGlow.show(f, 0)
		table.insert(idle, f)
	end
end
local function take(): any
	return table.remove(idle) or StreetGlow.flat("SignPool")
end

-- The signs built now that throw light (client/Farmland tags them).
function SignLife.lit(): { Instance }
	return CollectionService:GetTagged("SignGlow")
end

local function pick(eye: Vector3, most: number, on: boolean)
	for _, s in signs do
		s.want = false
	end
	if not on then
		return
	end
	local near: { { p: BasePart, d: number } } = {}
	for _, i in SignLife.lit() do
		local p = i :: BasePart
		local at = p:GetAttribute("GlowAt")
		if typeof(at) == "Vector3" and p:IsDescendantOf(workspace) then
			local d = (at - eye).Magnitude
			if d < SignLife.POOL.reach and WindowLights.nightFor(p) then
				table.insert(near, { p = p, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(#near, most) do
		local p = near[i].p
		local s = signs[p]
		if not s then
			local color = p:GetAttribute("GlowColor") :: Color3
			local _, sat = color:ToHSV()
			-- (Coloured light shows more than the white the shop's own window throws there.)
			s = { part = p, at = p:GetAttribute("GlowAt") :: Vector3, color = color, k = 0.45 + 0.55 * sat, want = true, level = 0, pool = nil, streak = nil, d = near[i].d }
			signs[p] = s
		end
		s.want = true
	end
end

local lights: { { part: Part, light: PointLight } } = {}
local function glow(eye: Vector3, budget: any, night: number, wet: number, dt: number)
	local P, S, L = SignLife.POOL, SignLife.STREAK, SignLife.LIGHT
	local list: { Sign } = {}
	local k = 1 - math.exp(-dt / 0.5)
	for p, s in signs do
		s.level += ((if s.want and p.Parent then 1 else 0) - s.level) * k
		if s.level < 0.02 and not (s.want and p.Parent) then
			put(s.pool)
			put(s.streak)
			signs[p] = nil
			continue
		end
		s.d = (s.at - eye).Magnitude
		table.insert(list, s)
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local cut = if list[budget.streaks + 1] then list[budget.streaks + 1].d else P.reach
	for i, s in list do
		local to = Vector3.new(eye.X - s.at.X, 0, eye.Z - s.at.Z)
		local flat = to.Magnitude
		local seen = s.level * s.k * night * math.clamp((P.reach - s.d) / (P.reach * 0.35), 0, 1)
		s.pool = s.pool or take()
		-- (Over the sidewalk, which stands 0.4 above the shop's floor level.)
		StreetGlow.lay(s.pool, s.at + Vector3.new(0, 0.5, 0), eye, P.deep, P.wide, s.color)
		StreetGlow.show(s.pool, P.strength * seen * math.clamp((flat - 9) / 14, 0, 1))
		if wet > 0.02 and i <= budget.streaks then
			s.streak = s.streak or take()
			local long = math.min(18 + flat * 0.35, flat * 0.85, S.max)
			local dir = if flat > 0.1 then to.Unit else Vector3.zAxis
			StreetGlow.lay(s.streak, s.at + Vector3.new(0, 0.2, 0) + dir * long * 0.4, eye, long, S.thick, s.color)
			StreetGlow.show(s.streak, S.strength * wet * seen * math.clamp((cut - s.d) / (cut * 0.3), 0, 1) * math.clamp((flat - 10) / 20, 0, 1))
		elseif s.streak then
			StreetGlow.show(s.streak, 0)
		end
	end
	for i = 1, math.max(#lights, budget.lights) do
		local s = if i <= budget.lights then list[i] else nil
		local l = lights[i]
		if not l then
			if not s then
				continue
			end
			local part, light = StreetGlow.bare("SignLight"), Instance.new("PointLight")
			light.Range, light.Shadows = L.range, false
			light.Parent = part
			part.Parent = workspace
			l = { part = part, light = light }
			lights[i] = l
		end
		local bright = 0
		if s then
			l.part.CFrame = CFrame.new(s.at + Vector3.new(0, 8, 0))
			l.light.Color = s.color
			-- (Gone by the distance of the next sign waiting for a light: two trade places without a jump.)
			local waiting = list[budget.lights + 1]
			local far = math.min(if waiting then waiting.d else L.reach, L.reach)
			bright = L.brightness * night * s.level * s.k * math.clamp((far - s.d) / (far * 0.35), 0, 1)
		end
		l.light.Brightness = bright
	end
end

-- ---------- Neon tubes ----------
-- On or off `t` seconds into coming on (a tube catches at the third try).
function SignLife.catching(t: number): boolean
	return t < 0.07 or (t > 0.24 and t < 0.3) or (t > 0.42 and t < 0.5) or t > 0.78
end
-- ... and on a tube that's on its way out: a flurry every few seconds, its own times (h: 0..1).
function SignLife.faulty(t: number, h: number): boolean
	local round = 5 + 4 * h
	local n = math.floor(t / round + h)
	local x = (t / round + h - n) * round
	local wild = math.noise(n * 1.7, h * 31) -- (some rounds it stays dark a while)
	if x < 0.9 then
		return math.noise(t * 9, h * 17) > -0.05
	end
	return not (wild > 0.1 and x < 2.4)
end
local function dim(p: BasePart, on: boolean)
	local lit = p:GetAttribute("Night")
	if typeof(lit) == "string" and (p.Material == Enum.Material.Neon) ~= on then
		local c = WindowLights.burning(Color3.fromHex(lit))
		p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = if on then c else c:Lerp(Color3.new(), 0.62)
	end
end
local catching: { [BasePart]: number } = {}

-- ---------- Pieces that move ----------
type Moving = { part: BasePart, kind: string, at: CFrame, h: number, k: number, low: boolean? }
local moving: { [BasePart]: Moving } = {}
local STRIPE, PITCH = { Color3.fromHex("#d9303a"), Color3.fromHex("#f7f4ec"), Color3.fromHex("#2b55b0") }, 0.42

local function steam(p: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Steam"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#ffffff"))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.72), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.3) })
	e.Lifetime = NumberRange.new(1.6, 2.4)
	e.Speed = NumberRange.new(0.7, 1.1)
	e.Acceleration = Vector3.new(0.15, 0.3, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-25, 25)
	e.LightInfluence = 0.8
	e.Rate = 3
	-- (Off the top of the sign, not out of its face.)
	local top = Instance.new("Attachment")
	top.Parent = p
	top.WorldCFrame = CFrame.new(p.CFrame.Position + Vector3.new(0, p.Size.Y / 2, 0))
	e.Parent = top
end

local function add(i: Instance)
	local p = i :: BasePart
	local kind = p:GetAttribute("Live")
	if type(kind) ~= "string" or not p:IsDescendantOf(workspace) then
		return
	end
	if kind == "steam" then
		if not Detail.low() and not p:FindFirstChildWhichIsA("Attachment") then
			steam(p)
		end
		return
	end
	local at = p.CFrame.Position
	moving[p] = { part = p, kind = kind, at = p.CFrame, h = (at.X * 0.137 + at.Z * 0.071) % 1, k = (p:GetAttribute("LiveK") :: any) or 0 }
end

SignLife.add = add

function SignLife.move(eye: Vector3, t: number)
	for p, m in moving do
		if not p.Parent then
			moving[p] = nil
		elseif (m.at.Position - eye).Magnitude < SignLife.NEAR then
			if m.kind == "spin" then
				p.CFrame = m.at * CFrame.Angles((t * 1.6 + m.h * 6.28) % (2 * math.pi), 0, 0)
			elseif m.kind == "barber" then
				local up = t * 0.5 / PITCH
				local n = math.floor(up)
				p.CFrame = m.at + Vector3.new(0, (up - n) * PITCH, 0)
				p.Color = STRIPE[(m.k - n) % 3 + 1]
			elseif m.kind == "faulty" and WindowLights.lit(p) and not catching[p] then
				dim(p, SignLife.faulty(t, m.h))
			end
		end
	end
	for p, from in catching do
		local done = t - from > 0.9 or t < from
		if done or not p.Parent or not WindowLights.lit(p) then
			catching[p] = nil
			if p.Parent and WindowLights.lit(p) then
				dim(p, true)
			end
		else
			dim(p, SignLife.catching(t - from))
		end
	end
end

-- ---------- Each step ----------
local looked = math.huge
function SignLife.step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye = cam.CFrame.Position
	local budget = if Detail.low() then SignLife.BUDGET.low else SignLife.BUDGET.high
	local night, wet = StreetGlow.now()
	looked += dt
	if looked >= 0.3 then
		looked = 0
		pick(eye, budget.pools, night > 0.02)
		local late = ShopSigns.late(clock.dayPhase(ClockShift.now()))
		for _, tell in InteriorsClient.hours do
			tell(late)
		end
	end
	glow(eye, budget, night, wet, dt)
	SignLife.move(eye, os.clock())
end

-- What's on now, for the emulator's check and Studio.
function SignLife.state(): any
	local out = { pools = 0, streaks = 0, lights = 0, shine = 0 }
	for _, s in signs do
		out.pools += if s.pool and s.pool.alpha > 0 then 1 else 0
		out.shine += if s.pool then s.pool.alpha else 0
		out.streaks += if s.streak and s.streak.alpha > 0 then 1 else 0
	end
	for _, l in lights do
		out.lights += if l.light.Brightness > 0.01 then 1 else 0
	end
	return out
end

function SignLife.start()
	WindowLights.tube = function(p: BasePart)
		local cam = workspace.CurrentCamera
		if cam and (p.CFrame.Position - cam.CFrame.Position).Magnitude < 260 then
			catching[p] = os.clock()
		end
	end
	CollectionService:GetInstanceAddedSignal("SignLive"):Connect(add)
	for _, p in CollectionService:GetTagged("SignLive") do
		add(p)
	end
	RunService:BindToRenderStep("SignLife", Enum.RenderPriority.Camera.Value + 5, function(dt: number)
		local ok, err = pcall(SignLife.step, math.min(dt, 0.25))
		if not ok then
			warn(`SignLife: {err}`)
			RunService:UnbindFromRenderStep("SignLife")
			for _, l in lights do
				l.part:Destroy()
			end
		end
	end)
end

return SignLife
