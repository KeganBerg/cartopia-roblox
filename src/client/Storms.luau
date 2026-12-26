--!strict
-- Storm chasing in the world (shared/Storms has the rules: every storm is worked out from the clock,
-- so every player sees the same one in the same place):
--   • the storm cloud: a dark rotating supercell over the funnel, its wall cloud lowering under
--     it, building over the forming phase and breaking up as the tornado ropes out;
--   • the funnel: rings of swirling cloud from the ground up to the wall cloud, as wide as its EF
--     rating says, leaning and wandering, a skirt of dust and debris whirling round its foot;
--   • lightning out of the cloud with its thunder (softer under Reduce flashing), rain (snow and
--     hail in winter) and a darker, greener light near it, and the town's storm sounds (Ambience);
--   • the Storm Center: Dr. Rae at her lab door (Talk), and the NEXT TORNADO board's screen.
-- Torn-up farms: client/StormWreck. The warning card, Dr. Rae's talk and the prizes:
-- client/Popups/Storms.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Storms")) :: any
local StormCenter = require(Shared:WaitForChild("StormCenter")) :: any
local Landscape = require(Shared:WaitForChild("Landscape")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Game = Shared:WaitForChild("Game")
local weather = require(Game:WaitForChild("weather")) :: any
local Detail = require(script.Parent.Detail)
local Farmland = require(script.Parent.Farmland) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local Ambience = require(script.Parent.Sounds.Ambience) :: any

local Storms = {}

local player = Players.LocalPlayer

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local RAIN = "rbxasset://textures/particles/forcefield_glow_main.dds"
local CLOUD_BASE = 230 -- studs over the ground: the wall cloud's underside
Storms.CLOUD_BASE = CLOUD_BASE

-- Called with Dr. Rae's prompt (client/Popups/Storms opens her talk card).
Storms.onRae = nil :: (() -> ())?

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function calmFlash(): boolean
	return player:GetAttribute("CalmFlashing") == true
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- An invisible part that only carries emitters (never in anyone's way).
local function carrier(name: string, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.Parent = parent
	return p
end

-- A smooth ellipsoid of cloud (a sphere mesh on a block: no edges anywhere).
local function puff(name: string, size: Vector3, colour: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = colour
	p.Size = Vector3.new(4, 4, 4)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Scale = size / 4
	m.Parent = p
	p.Parent = parent
	return p
end

local function seq(points: { { number } }): NumberSequence
	local ks = {}
	for _, p in points do
		table.insert(ks, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(ks)
end

-- ---- The pieces of the storm (made once, shown while one's on) -----------------------------------

type Ring = { part: Part, e: ParticleEmitter, k: number, spin: number, day: Color3, nightLit: number }
type Kit = {
	folder: Folder,
	cloud: { { part: Part, off: Vector3, size: Vector3, base: Color3, spin: number } },
	wall: Part,
	mist: Part,
	mistE: ParticleEmitter,
	rings: { Ring },
	dust: Part,
	dustE: ParticleEmitter,
	bits: { { part: Part, r: number, h: number, ph: number, sp: number } },
	rain: Part,
	rainE: ParticleEmitter,
	hailE: ParticleEmitter,
	boltAt: { Attachment },
	bolt: { Beam },
	anchor: Part,
	gloom: ColorCorrectionEffect,
}

local kit: Kit? = nil

local function build(): Kit
	local low = Detail.low()
	local folder = Instance.new("Folder")
	folder.Name = "Storm"
	-- The cloud: a broad flat base, lumps piled round and over it, a tail trailing off one side.
	local cloud = {}
	local function add(off: Vector3, size: Vector3, colour: string, spin: number)
		local c = Color3.fromHex(colour)
		local p = puff("Cloud", size, c, folder)
		table.insert(cloud, { part = p, off = off, size = size, base = c, spin = spin })
	end
	-- (About 1,800 studs across, as the plan has it: seen from the towns on the horizon.)
	add(Vector3.new(0, 44, 0), Vector3.new(1400, 80, 1400), "#4b525b", 0.015)
	add(Vector3.new(0, 18, 0), Vector3.new(560, 56, 560), "#3f454d", 0.05)
	local lumps = if low then 8 else 14
	for i = 1, lumps do
		local a = i / lumps * math.pi * 2
		local r = 200 + (i % 3) * 90
		local s = 260 + (i * 37) % 120
		add(Vector3.new(math.cos(a) * r, 90 + (i * 23) % 50, math.sin(a) * r), Vector3.new(s, s * 0.55, s), if i % 2 == 0 then "#5a616a" else "#666d76", 0.02)
	end
	-- The anvil's outer rim, thinner and paler, out to the edge.
	local rim = if low then 6 else 10
	for i = 1, rim do
		local a = (i + 0.5) / rim * math.pi * 2
		local r = 620 + (i % 2) * 110
		local s = 330 + (i * 53) % 110
		add(Vector3.new(math.cos(a) * r, 70 + (i * 17) % 30, math.sin(a) * r), Vector3.new(s, s * 0.35, s), "#6d747d", 0.012)
	end
	for i = 1, 4 do
		add(Vector3.new(-120 - i * 110, 30 - i * 4, (i % 2) * 40 - 20), Vector3.new(260 - i * 30, 60, 200 - i * 20), "#555c65", 0.01)
	end
	-- The wall cloud: a lowered, slowly turning skirt right over the funnel.
	local wall = puff("WallCloud", Vector3.new(280, 70, 280), Color3.fromHex("#393f47"), folder)
	-- Soft mist under the base, so its edge never reads as a hard shape.
	local mist = carrier("Mist", Vector3.new(1000, 12, 1000), folder)
	local mistE = Instance.new("ParticleEmitter")
	mistE.Texture = SMOKE
	mistE.Color = ColorSequence.new(Color3.fromHex("#4c535c"))
	mistE.Size = seq({ { 0, 70 }, { 1, 140 } })
	mistE.Transparency = seq({ { 0, 1 }, { 0.3, 0.55 }, { 0.7, 0.6 }, { 1, 1 } })
	mistE.Lifetime = NumberRange.new(6, 9)
	mistE.Rate = if low then 3 else 7
	mistE.Speed = NumberRange.new(2, 5)
	mistE.RotSpeed = NumberRange.new(-6, 6)
	mistE.Rotation = NumberRange.new(0, 360)
	mistE.LightInfluence = 1
	mistE.Shape = Enum.ParticleEmitterShape.Box
	mistE.Enabled = false
	mistE.Parent = mist
	-- The funnel: rings of swirling cloud stacked up its height, each turning (faster near the
	-- ground), their particles carried round with them.
	local rings = {}
	local n = if low then 9 else 15
	for i = 1, n do
		local k = (i - 0.5) / n
		local part = carrier(`Ring{i}`, Vector3.new(10, 10, 10), folder)
		local e = Instance.new("ParticleEmitter")
		e.Texture = SMOKE
		e.LockedToPart = true
		e.Shape = Enum.ParticleEmitterShape.Cylinder
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		e.Speed = NumberRange.new(1, 3)
		e.Lifetime = NumberRange.new(0.9, 1.5)
		e.Rate = if low then 14 else 26
		e.RotSpeed = NumberRange.new(-90, 90)
		e.Rotation = NumberRange.new(0, 360)
		e.LightInfluence = 1
		-- Dusty brown down low, cloud grey up high.
		local c = Color3.fromHex("#7a6c5c"):Lerp(Color3.fromHex("#5b626b"), smooth(0, 0.4, k))
		e.Color = ColorSequence.new(c, c:Lerp(Color3.fromHex("#6c737c"), 0.4))
		e.Transparency = seq({ { 0, 1 }, { 0.15, 0.3 }, { 0.7, 0.45 }, { 1, 1 } })
		e.Enabled = false
		e.Parent = part
		table.insert(rings, { part = part, e = e, k = k, spin = 2.6 - 1.6 * k, day = c, nightLit = -1 })
	end
	-- The dust skirt round its foot.
	local dust = carrier("Dust", Vector3.new(40, 6, 40), folder)
	local dustE = Instance.new("ParticleEmitter")
	dustE.Texture = SMOKE
	dustE.Shape = Enum.ParticleEmitterShape.Cylinder
	dustE.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	dustE.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dustE.Speed = NumberRange.new(10, 22)
	dustE.Acceleration = Vector3.new(0, 7, 0)
	dustE.Drag = 1.2
	dustE.Lifetime = NumberRange.new(1.4, 2.4)
	dustE.Rate = if low then 18 else 36
	dustE.RotSpeed = NumberRange.new(-60, 60)
	dustE.Rotation = NumberRange.new(0, 360)
	dustE.Color = ColorSequence.new(Color3.fromHex("#8a7a64"), Color3.fromHex("#a19580"))
	dustE.Transparency = seq({ { 0, 1 }, { 0.12, 0.35 }, { 0.6, 0.55 }, { 1, 1 } })
	dustE.LightInfluence = 1
	dustE.Enabled = false
	dustE.Parent = dust
	-- Debris whirling up round it: splinters of board, clods, a scrap of tin.
	local bits = {}
	local nb = if low then 14 else 30
	for i = 1, nb do
		local p = Instance.new("Part")
		p.Name = "Debris"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		local kind = i % 3
		p.Size = if kind == 0 then Vector3.new(2.6, 0.3, 0.7) elseif kind == 1 then Vector3.new(1, 1, 1) else Vector3.new(1.8, 0.1, 1.4)
		p.Color = Color3.fromHex(if kind == 0 then "#7d6a52" elseif kind == 1 then "#5a4b3a" else "#8d939a")
		p.Material = if kind == 2 then Enum.Material.Metal else Enum.Material.Wood
		p.Transparency = 1
		p.Parent = folder
		table.insert(bits, { part = p, r = 0.4 + (i * 0.37) % 0.8, h = (i * 0.61) % 1, ph = i * 2.4, sp = 1.4 + (i % 5) * 0.25 })
	end
	-- Rain round the camera (hail too in winter), from a sheet over it.
	local rain = carrier("StormRain", Vector3.new(170, 1, 170), folder)
	local rainE = Instance.new("ParticleEmitter")
	rainE.Texture = RAIN
	rainE.EmissionDirection = Enum.NormalId.Bottom
	rainE.Orientation = Enum.ParticleOrientation.VelocityParallel
	rainE.Squash = NumberSequence.new(3)
	rainE.Speed = NumberRange.new(110, 130)
	rainE.SpreadAngle = Vector2.new(12, 12)
	rainE.Lifetime = NumberRange.new(0.9, 1.1)
	rainE.Size = NumberSequence.new(0.18)
	rainE.Color = ColorSequence.new(Color3.fromHex("#c9d6e0"))
	rainE.Transparency = NumberSequence.new(0.55)
	rainE.LightInfluence = 0.6
	rainE.Rate = 0
	rainE.Parent = rain
	local hailE = Instance.new("ParticleEmitter")
	hailE.Texture = RAIN
	hailE.EmissionDirection = Enum.NormalId.Bottom
	hailE.Speed = NumberRange.new(80, 95)
	hailE.SpreadAngle = Vector2.new(8, 8)
	hailE.Lifetime = NumberRange.new(1.2, 1.5)
	hailE.Size = NumberSequence.new(0.35)
	hailE.Color = ColorSequence.new(Color3.fromHex("#f4f8fb"))
	hailE.Transparency = NumberSequence.new(0.2)
	hailE.Rate = 0
	hailE.Parent = rain
	-- Lightning: a stroke of beams from the cloud to the ground (one fork), on a part that never moves.
	local anchor = carrier("BoltAnchor", Vector3.new(1, 1, 1), folder)
	anchor.CFrame = CFrame.new()
	local boltAt, bolt = {}, {}
	for i = 1, 20 do
		local a = Instance.new("Attachment")
		a.Parent = anchor
		table.insert(boltAt, a)
	end
	for i = 1, 18 do
		local b = Instance.new("Beam")
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Segments = 1
		b.Color = ColorSequence.new(Color3.fromHex("#eaf2ff"))
		b.Enabled = false
		b.Parent = anchor
		table.insert(bolt, b)
	end
	-- The light near the storm: darker, flatter and a touch green.
	local gloom = Instance.new("ColorCorrectionEffect")
	gloom.Name = "StormGloom"
	gloom.Enabled = false
	gloom.Parent = Lighting
	folder.Parent = workspace
	return {
		folder = folder,
		cloud = cloud,
		wall = wall,
		mist = mist,
		mistE = mistE,
		rings = rings,
		dust = dust,
		dustE = dustE,
		bits = bits,
		rain = rain,
		rainE = rainE,
		hailE = hailE,
		boltAt = boltAt,
		bolt = bolt,
		anchor = anchor,
		gloom = gloom,
	}
end

local function hide(k: Kit)
	for _, c in k.cloud do
		c.part.Transparency = 1
	end
	k.wall.Transparency = 1
	k.mistE.Enabled = false
	for _, r in k.rings do
		r.e.Enabled = false
	end
	k.dustE.Enabled = false
	for _, b in k.bits do
		b.part.Transparency = 1
	end
	k.rainE.Rate = 0
	k.hailE.Rate = 0
	for _, b in k.bolt do
		b.Enabled = false
	end
	k.gloom.Enabled = false
end

-- ---- Lightning ----------------------------------------------------------------------------------

local strike = { next = 0, at = -10 }

local function placeBolt(k: Kit, foot: Vector3, top: number)
	local g = foot + Vector3.new((math.random() - 0.5) * 360, 0, (math.random() - 0.5) * 360)
	local gy = Landscape.sample(g.X, g.Z).h
	local main = 14
	local pts = {}
	for i = 0, main do
		local j = if i == 0 or i == main then 0 else 1
		local y = top + (gy - top) * (i / main)
		table.insert(pts, Vector3.new(g.X + j * (math.random() - 0.5) * 14, y, g.Z + j * (math.random() - 0.5) * 14))
	end
	for i = 1, main + 1 do
		k.boltAt[i].CFrame = CFrame.new(pts[i])
	end
	for i = 1, main do
		local b = k.bolt[i]
		b.Attachment0, b.Attachment1 = k.boltAt[i], k.boltAt[i + 1]
		b.Width0, b.Width1 = 2.2, 2.2
	end
	-- A short fork off the upper part.
	local at = pts[3 + math.random(0, 3)]
	local dir = Vector3.new((math.random() - 0.5) * 2, -2, (math.random() - 0.5) * 2).Unit
	k.boltAt[main + 2].CFrame = CFrame.new(at)
	for i = 1, 3 do
		local nxt = at + dir * 16 + Vector3.new((math.random() - 0.5) * 8, 0, (math.random() - 0.5) * 8)
		k.boltAt[main + 2 + i].CFrame = CFrame.new(nxt)
		local b = k.bolt[main + i]
		b.Attachment0, b.Attachment1 = k.boltAt[main + 1 + i], k.boltAt[main + 2 + i]
		b.Width0, b.Width1 = 1.3, 1.3
		at = nxt
	end
end

local function flashCurve(t: number): number
	if t < 0 then
		return 0
	elseif t < 0.07 then
		return 1
	elseif t < 0.13 then
		return 0.25
	elseif t < 0.2 then
		return 0.85
	end
	return math.max(0, 0.85 * (1 - (t - 0.2) / 0.45))
end

-- ---- Each frame ---------------------------------------------------------------------------------

local soundsOn = false

local function step(k: Kit, t: number, clock: number)
	local st = Rules.at(t)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	if st.cloud <= 0.001 then
		hide(k)
		if soundsOn then
			soundsOn = false
			Ambience.setWeather(nil)
		end
		return
	end
	local low = Detail.low()
	local ground = Landscape.sample(st.x, st.z).h
	local foot = Vector3.new(st.x, ground, st.z)
	local top = ground + CLOUD_BASE
	local dist = Vector2.new(eye.X - st.x, eye.Z - st.z).Magnitude
	local s = st.storm
	-- The cloud: building as it forms (lowering and darkening), turning slowly, leaning back along
	-- the way it came; breaking up as the tornado ropes out.
	local c = st.cloud
	local spinA = clock * 0.03
	local back = Vector3.new(-s.dx, 0, -s.dz)
	local centre = foot + back * 60 + Vector3.new(0, CLOUD_BASE + 20 * (1 - c), 0)
	local turn = CFrame.Angles(0, spinA, 0)
	local tail = CFrame.lookAt(Vector3.zero, back)
	for i, cl in k.cloud do
		local off = if i > #k.cloud - 4 then (tail :: CFrame):VectorToWorldSpace(Vector3.new(cl.off.Z, cl.off.Y, cl.off.X)) else turn:VectorToWorldSpace(cl.off)
		cl.part.CFrame = CFrame.new(centre + off * (0.75 + 0.25 * c))
		cl.part.Transparency = 1 - 0.97 * smooth(0, 1, c * 1.15 - (i % 4) * 0.04)
	end
	k.wall.CFrame = CFrame.new(foot + Vector3.new(0, CLOUD_BASE - 18 - 14 * c, 0)) * CFrame.Angles(0, clock * 0.25, 0)
	k.wall.Transparency = 1 - 0.95 * smooth(0.3, 1, c)
	k.mist.CFrame = CFrame.new(centre - Vector3.new(0, 30, 0))
	k.mistE.Enabled = c > 0.2 and dist < 3500
	-- The funnel: from the ground to the wall cloud, as wide as the rating (and its phase) says.
	local w = st.width
	local down = w > 0.5
	local H = CLOUD_BASE - 20
	local rope = if st.phase == "rope" then st.k else 0
	-- By night the funnel would vanish into the dark sky: it's drawn paler and lit less by the
	-- (dark) sun, as if by the storm's own lightning glow, so it still reads as a funnel.
	local hour = Lighting.ClockTime
	local night = math.max(1 - smooth(5.5, 7, hour), smooth(17.5, 19, hour))
	local nightStep = math.floor(night * 10 + 0.5) / 10
	for _, r in k.rings do
		if r.nightLit ~= nightStep then
			r.nightLit = nightStep
			r.e.LightInfluence = 1 - 0.8 * nightStep
			local c = r.day:Lerp(Color3.fromHex("#8d96a1"), 0.55 * nightStep)
			r.e.Color = ColorSequence.new(c, c:Lerp(Color3.fromHex("#9aa3ad"), 0.4))
		end
		if not down then
			r.e.Enabled = false
			continue
		end
		local kk = r.k
		local y = H * kk
		-- Narrow at the foot, flaring into the cloud; a rope thins it all and kinks it.
		local radius = (w / 2) * (0.62 + 0.5 * kk ^ 1.6) + 40 * kk ^ 3
		radius *= 1 - 0.55 * rope * (1 - kk)
		local lean = Vector3.new(s.dx, 0, s.dz) * (-28 * kk * kk) + Vector3.new(math.sin(clock * 0.4 + kk * 3), 0, math.cos(clock * 0.33 + kk * 2.4)) * (6 + 30 * rope) * kk
		local at = foot + lean + Vector3.new(0, y, 0)
		r.part.Size = Vector3.new(radius * 2, H / #k.rings * 1.3, radius * 2)
		r.part.CFrame = CFrame.new(at) * CFrame.Angles(0, clock * r.spin, 0)
		r.e.Enabled = dist < 4500
		local sz = math.clamp(radius * 0.7, 6, 60)
		r.e.Size = seq({ { 0, sz * 0.7 }, { 1, sz * 1.15 } })
		r.e.Rate = (if low then 14 else 26) * (0.6 + 0.6 * math.clamp(w / 80, 0, 1))
	end
	-- Dust and debris round its foot.
	k.dust.Size = Vector3.new(math.max(w, 10) * 1.15, 4, math.max(w, 10) * 1.15)
	k.dust.CFrame = CFrame.new(foot + Vector3.new(0, 2, 0))
	k.dustE.Enabled = down and dist < 2500
	k.dustE.Size = seq({ { 0, 8 + w * 0.08 }, { 1, 16 + w * 0.2 } })
	if down and dist < 900 then
		local moves, cfs = {}, {}
		for _, b in k.bits do
			local h = (b.h + clock * 0.08 * b.sp) % 1
			local a = b.ph + clock * b.sp * (2.2 - h)
			local rr = (w / 2) * (0.5 + b.r * 0.7) * (1 + h * 0.8)
			local p = foot + Vector3.new(math.cos(a) * rr, 2 + h * 70, math.sin(a) * rr)
			table.insert(moves, b.part)
			table.insert(cfs, CFrame.new(p) * CFrame.Angles(a * 1.3, a * 0.7, a))
			b.part.Transparency = if h > 0.9 then smooth(0.9, 1, h) else 0
		end
		workspace:BulkMoveTo(moves, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	else
		for _, b in k.bits do
			b.part.Transparency = 1
		end
	end
	-- Rain over the camera near the storm (hail as well in winter, and up close any time).
	local wet = c * (1 - smooth(500, 1400, dist))
	k.rain.CFrame = CFrame.new(eye + Vector3.new(0, 60, 0))
	local winter = Catalog.SEASON == "winter"
	k.rainE.Rate = (if low then 260 else 600) * wet * (if winter then 0.3 else 1)
	k.hailE.Rate = (if low then 30 else 70) * wet * (if winter then 1 else smooth(0.6, 1, 1 - dist / 600))
	if winter then
		k.rainE.Color = ColorSequence.new(Color3.fromHex("#f4f8fb"))
	end
	-- Lightning out of the cloud, the nearer the louder.
	local stormy = c > 0.5 and dist < 3500
	if stormy and clock > strike.next then
		strike.at = clock
		strike.next = clock + 2.5 + math.random() * 5
		placeBolt(k, foot, top)
		local far = math.clamp(dist / 3500, 0, 1)
		pcall(weather.strike, 300 + far * 2600, 1 - far * 0.65)
	end
	local calm = calmFlash()
	local f = flashCurve(clock - strike.at)
	if calm then
		f *= 0.25
	end
	local tr = 1 - math.min(1, f * 1.4)
	for _, b in k.bolt do
		b.Enabled = f > 0.01 and b.Attachment0 ~= nil
		b.Transparency = NumberSequence.new(tr)
	end
	-- The light: darker and greener the nearer, a flash on a strike.
	local near = c * (1 - smooth(400, 2000, dist))
	k.gloom.Enabled = near > 0.01 or f > 0.01
	k.gloom.Brightness = -0.12 * near + 0.18 * f * near
	k.gloom.Contrast = 0.06 * near
	k.gloom.Saturation = -0.3 * near
	k.gloom.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromHex("#dfe8d6"), near)
	-- The town's storm sounds swell as you close in.
	local loud = c * (1 - smooth(250, 1700, dist))
	if loud > 0.02 then
		soundsOn = true
		Ambience.setWeather("storm", math.clamp(loud * 1.1, 0, 1))
	elseif soundsOn then
		soundsOn = false
		Ambience.setWeather(nil)
	end
end

-- ---- The Storm Center ---------------------------------------------------------------------------

local rae: any = nil
local raePrompt: ProximityPrompt? = nil
local screens: { [Model]: { a: TextLabel, b: TextLabel, c: TextLabel } } = setmetatable({}, { __mode = "k" }) :: any
-- The CLOSEST PROBE board's rows (name, distance, rating) and the empty-week line, per model.
type ProbeRow = { frame: Frame, rank: TextLabel, name: TextLabel, ef: TextLabel, d: TextLabel }
local probeScreens: { [Model]: { rows: { ProbeRow }, empty: TextLabel, last: string? } } = setmetatable({}, { __mode = "k" }) :: any

local function label(parent: Instance, y0: number, h: number, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0, y0)
	l.Size = UDim2.fromScale(1, h)
	l.TextScaled = true
	l.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = SignText.outline(size, 5)
	stroke.Color = Color3.fromHex("#0d1b2a")
	stroke.Parent = l
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.04, 0)
	pad.PaddingBottom = UDim.new(0.04, 0)
	pad.Parent = l
	l.Parent = parent
	return l
end

-- The board's screen: what's coming and when, written on it as it's built.
local function dressBoard(model: Model)
	local screen = model:FindFirstChild("StormScreen") :: BasePart?
	if not screen then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	local px = screen.Size.Y * 24
	local a = label(gui, 0.02, 0.5, px * 0.5)
	local b = label(gui, 0.5, 0.3, px * 0.3)
	local c = label(gui, 0.78, 0.2, px * 0.2)
	gui.Parent = screen
	screens[model] = { a = a, b = b, c = c }
	-- The CLOSEST PROBE board beside the drive: up to BOARD_TOP rows.
	local ps = model:FindFirstChild("ProbeScreen") :: BasePart?
	if ps then
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 24
		g.LightInfluence = 0
		g.Brightness = 1.6
		local n = Rules.BOARD_TOP
		local rowH = 1 / n
		local tall = ps.Size.Y * 24 * rowH
		local rows: { ProbeRow } = {}
		for i = 1, n do
			local f = Instance.new("Frame")
			f.BackgroundTransparency = if i % 2 == 0 then 0.9 else 1
			f.BackgroundColor3 = Color3.new(1, 1, 1)
			f.BorderSizePixel = 0
			f.Position = UDim2.fromScale(0, (i - 1) * rowH)
			f.Size = UDim2.fromScale(1, rowH)
			f.Visible = false
			f.Parent = g
			local function cell(x: number, w: number, align: Enum.TextXAlignment, color: Color3): TextLabel
				local l = Instance.new("TextLabel")
				l.BackgroundTransparency = 1
				l.Position = UDim2.fromScale(x, 0.1)
				l.Size = UDim2.fromScale(w, 0.8)
				l.TextScaled = true
				l.TextXAlignment = align
				l.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
				l.TextColor3 = color
				l.Text = ""
				local st = Instance.new("UIStroke")
				st.Thickness = SignText.outline(tall * 0.8, 4)
				st.Color = Color3.fromHex("#0d1b2a")
				st.Parent = l
				l.Parent = f
				return l
			end
			local medal = if i == 1 then "#ffd23f" elseif i == 2 then "#d7dee6" elseif i == 3 then "#e39a5a" else "#9fb2c8"
			rows[i] = {
				frame = f,
				rank = cell(0.03, 0.08, Enum.TextXAlignment.Center, Color3.fromHex(medal)),
				name = cell(0.13, 0.5, Enum.TextXAlignment.Left, Color3.new(1, 1, 1)),
				ef = cell(0.6, 0.12, Enum.TextXAlignment.Center, Color3.new(1, 1, 1)),
				d = cell(0.73, 0.24, Enum.TextXAlignment.Right, Color3.fromHex("#7fe0a8")),
			}
			rows[i].rank.Text = tostring(i)
		end
		local empty = label(g, 0.3, 0.4, ps.Size.Y * 24 * 0.4)
		empty.Text = "No hits yet this week"
		g.Parent = ps
		probeScreens[model] = { rows = rows, empty = empty }
	end
end

-- The CLOSEST PROBE board: this week's rows from the server (server/Storms puts them on the remotes
-- folder as JSON once a minute).
local function writeProbeBoards()
	local rem = game:GetService("ReplicatedStorage"):FindFirstChild("Cartopia")
	local raw = rem and rem:GetAttribute(Rules.BOARD_ATTR)
	local text = if type(raw) == "string" then raw else "[]"
	for model, b in probeScreens do
		if not model.Parent then
			probeScreens[model] = nil
			continue
		end
		if b.last == text then
			continue
		end
		b.last = text
		local ok, list = pcall(function()
			return game:GetService("HttpService"):JSONDecode(text)
		end)
		if not ok or type(list) ~= "table" then
			list = {}
		end
		for i, row in b.rows do
			local e = list[i]
			row.frame.Visible = type(e) == "table"
			if type(e) == "table" then
				local rating = Rules.RATINGS[math.clamp(tonumber(e.ef) or 0, 0, 5) + 1]
				row.name.Text = tostring(e.n or "Chaser")
				row.ef.Text = rating.name
				row.ef.TextColor3 = Color3.fromHex(rating.color)
				row.d.Text = string.format("%.1f studs", tonumber(e.d) or 0)
			end
		end
		b.empty.Visible = #list == 0
	end
end

local function writeBoards(t: number)
	local st = Rules.at(t)
	local r = st.storm.rating
	for model, s in screens do
		if not model.Parent then
			screens[model] = nil
			continue
		end
		-- Calm: the next storm's rating and how long; forming: touchdown; down: ON THE GROUND.
		local nextStorm = if st.phase == "calm" then Rules.storm(Rules.nextIndex(t)) else st.storm
		local rr = if st.phase == "calm" then nextStorm.rating else r
		s.a.Text = rr.name
		s.a.TextColor3 = Color3.fromHex(rr.color)
		if st.phase == "tornado" or st.phase == "rope" then
			s.b.Text = "ON THE GROUND"
			s.b.TextColor3 = Color3.fromHex("#ff6b5a")
			s.c.Text = "Follow the cloud!"
		else
			s.b.Text = Rules.clock(st.next - t)
			s.b.TextColor3 = Color3.new(1, 1, 1)
			s.c.Text = rr.words
		end
	end
end

local function buildRae(folder: Instance)
	local x, y, z, yaw = StormCenter.rae()
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
	rae = QuestFolk.build("drrae", Rules.LOOKS.rae, base, folder)
	QuestFolk.setHold(rae, "clipboard")
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "RaePrompt"
	pp.ObjectText = Rules.RAE_NAME
	pp.ActionText = "Talk"
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 14
	pp.RequiresLineOfSight = false
	pp.Parent = rae.head
	pp.Triggered:Connect(function()
		if Storms.onRae then
			Storms.onRae()
		end
	end)
	raePrompt = pp
end

-- ---- Start --------------------------------------------------------------------------------------

function Storms.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach), like the farms.
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "StormCenter"
		folder.Parent = workspace
		buildRae(folder)
		Farmland.onBuilt(function(tag: string, _lod: string, model: Model)
			if tag == "stormcenter" then
				dressBoard(model)
			end
		end)
		local k = build()
		kit = k
		local lastBoard = 0
		RunService.Heartbeat:Connect(function()
			local t = now()
			local clock = os.clock()
			local ok, err = pcall(step, k, t, clock)
			if not ok then
				warn("Storms:", err)
			end
			-- Dr. Rae breathes and turns to you when you're close; the boards tick twice a second.
			local cam = workspace.CurrentCamera
			local eye = if cam then cam.CFrame.Position else nil
			if rae and eye and (eye - rae.base.Position).Magnitude < 260 then
				QuestFolk.update(rae, clock, eye)
			end
			if clock - lastBoard > 0.5 then
				lastBoard = clock
				pcall(writeBoards, t)
				pcall(writeProbeBoards)
			end
		end)
	end)
end

-- The storm's funnel foot right now and how wide (for the cards and the HUD).
function Storms.state(): any
	return Rules.at(now())
end

function Storms.raePrompt(): ProximityPrompt?
	return raePrompt
end

return Storms
