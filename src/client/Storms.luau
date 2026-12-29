--!strict
-- Storm chasing in the world (shared/Storms has the rules: every storm is worked out from the clock,
-- so every player sees the same one in the same place):
--   • the storm cloud: a dark rotating supercell over the funnel, its wall cloud lowering under
--     it, building over the forming phase and breaking up as the tornado ropes out;
--   • the funnel: a turning column of cloud (camera-facing beams, tools/auratex's pictures) let
--     down out of the wall cloud to the ground, as wide as its EF rating says, leaning and
--     wandering, dust rolling out and debris whirling round its foot, drawn back up at the end;
--   • lightning out of the cloud with its thunder (softer under Reduce flashing), curtains of rain
--     behind it and rain round you (snow and hail in winter), a darker, greener light near it, and
--     the town's storm sounds (Ambience);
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
local clockRules = require(Game:WaitForChild("clock")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Detail = require(script.Parent.Detail)
local ClockShift = require(script.Parent.ClockShift) :: any
local Farmland = require(script.Parent.Farmland) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local Ambience = require(script.Parent.Sounds.Ambience) :: any
local Mixer = require(script.Parent.Sounds.Mixer) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local Storms = {}

local player = Players.LocalPlayer

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local RAIN = "rbxasset://textures/particles/forcefield_glow_main.dds"
local CLOUD_BASE = 230 -- studs over the ground: the wall cloud's underside
Storms.CLOUD_BASE = CLOUD_BASE
local SEGS = 4 -- stretches the funnel's body is drawn in
local FAR_FROM = 650 -- studs off, past which the funnel's drawn whole (Kit.fars)
local LAP = 0.3 -- how far (of a stretch) each reaches into the next, one melting into the other
-- Dust puffs a second at its foot. They're the storm's dearest thing to draw (each a big see-through
-- picture over the last, close up): few and thick, not many and thin.
local DUST_RATE, DUST_LOW = 22, 14
local DROP = 22 -- seconds before touchdown the funnel starts down out of the cloud
Storms.SPIN = 0.34 -- turns a second its bands go round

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

-- How far into the night it is (0 .. 1), from the game's own clock: Lighting.ClockTime never gets
-- past the afternoon (client/DayNight keeps the light up at night and gives it the moon's colour).
local function nightNow(): number
	return clockRules.nightAmount(clockRules.dayPhase(ClockShift.now()))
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

type Ring = { part: Part, e: ParticleEmitter, k: number, spin: number, day: Color3, nightLit: number, r: number }
-- A stretch of the funnel: its body and the wisps round it, each a camera-facing beam between the
-- same two attachments.
type Seg = { body: Beam, wisp: Beam, a0: Attachment, a1: Attachment, b0: Attachment, b1: Attachment }
type Bit = { part: Part, r: number, h: number, ph: number, sp: number, on: boolean }
type Kit = {
	folder: Folder,
	banks: { { beam: Beam, a0: Attachment, a1: Attachment, w: number, h: number, y: number, deep: number, color: Color3 } },
	cloud: { { part: Part, off: Vector3, base: Color3 } },
	wall: Part,
	wallE: ParticleEmitter,
	unders: { { part: Part, decal: Decal, y: number, spin: number, color: Color3, clear: number } },
	mist: Part,
	mistE: ParticleEmitter,
	rim: Part,
	rimE: ParticleEmitter,
	segs: { Seg },
	-- The funnel from far off (FAR_FROM): Roblox draws a far beam as one flat piece, with only its two
	-- ends' see-through and width, so the lapped stretches would vanish. These run the whole way.
	fars: { { beam: Beam, a0: Attachment, a1: Attachment, up: number, clear: number } },
	rings: { Ring },
	dust: Part,
	dustE: ParticleEmitter,
	litterE: ParticleEmitter,
	bits: { Bit },
	shafts: { { beam: Beam, top: Attachment, foot: Attachment, back: number, side: number, w: number } },
	rain: Part,
	rainE: ParticleEmitter,
	hailE: ParticleEmitter,
	boltAt: { Attachment },
	bolt: { Beam },
	glow: { Beam },
	anchor: Part,
	gloom: ColorCorrectionEffect,
	hidden: boolean,
}

local kit: Kit? = nil

-- The storm's own drawn pictures (tools/auratex): true once `key` is uploaded and set.
local function picture(inst: Instance, key: string): boolean
	local pic = AuraTextures[key]
	if pic and pic.id ~= 0 then
		if inst:IsA("ParticleEmitter") and pic.grid == 4 then
			inst.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			inst.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		end
		Pictures.set(inst, "Texture", pic.id)
		return true
	end
	return false
end

local function uploaded(key: string): boolean
	local pic = AuraTextures[key]
	return pic ~= nil and pic.id ~= 0
end

-- Its puffs of cloud (the drift smoke's thin one till they're uploaded).
local PUFF = if uploaded("stormpuff") then "stormpuff" else "smokehaze"

local WINTER = Catalog.SEASON == "winter"
-- What it lifts: brown earth, or snow with the earth under it.
local DUST = Color3.fromHex(if WINTER then "#c4bdb4" else "#a08d74")
local DUST_PALE = Color3.fromHex(if WINTER then "#dfdcd8" else "#b8a990")
local BODY_FOOT = DUST:Lerp(Color3.fromHex("#8a7a66"), 0.35)
local BODY_MID = Color3.fromHex("#8d929a")
local BODY_TOP = Color3.fromHex("#6b727b")
local NIGHT = Color3.fromHex("#a3acb7")
local FAR = Color3.fromHex("#4a515b")

local function bodyColor(kk: number): Color3
	return BODY_FOOT:Lerp(BODY_MID, smooth(0, 0.38, kk)):Lerp(BODY_TOP, smooth(0.6, 1, kk))
end

local function beam(anchor: Part, a0: Attachment, a1: Attachment, name: string): Beam
	local b = Instance.new("Beam")
	b.Name = name
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera = true
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = 1
	b.TextureSpeed = 0
	b.LightEmission = 0
	b.LightInfluence = 1
	b.Enabled = false
	b.Parent = anchor
	return b
end

local function build(): Kit
	local low = Detail.low()
	local folder = Instance.new("Folder")
	folder.Name = "Storm"
	-- (Everything held up on attachments hangs on a part that never moves.)
	local anchor = carrier("StormAnchor", Vector3.new(1, 1, 1), folder)
	anchor.CFrame = CFrame.new()
	local function att(): Attachment
		local a = Instance.new("Attachment")
		a.Parent = anchor
		return a
	end
	-- The cloud from the side: two thunderheads heaped on a flat dark base, one behind the other,
	-- turned to face you. (About 1,800 studs across, as the plan has it: seen from the towns on the
	-- horizon.) Till its picture is uploaded: smooth lumps of cloud.
	local banks, cloud = {}, {}
	if uploaded("stormbank") then
		for i, u in { { w = 2300, h = 560, y = 178, deep = 330, color = "#9aa2ad" }, { w = 1750, h = 380, y = 112, deep = -300, color = "#8a929d" } } do
			local a0, a1 = att(), att()
			local b = beam(anchor, a0, a1, "Bank")
			b.Segments = 1
			b.Width0, b.Width1 = u.w, u.w
			b.ZOffset = -40 * i
			picture(b, "stormbank")
			table.insert(banks, { beam = b, a0 = a0, a1 = a1, w = u.w, h = u.h, y = u.y, deep = u.deep, color = Color3.fromHex(u.color) })
		end
	else
		local function add(off: Vector3, size: Vector3, colour: string)
			local c = Color3.fromHex(colour)
			table.insert(cloud, { part = puff("Cloud", size, c, folder), off = off, base = c })
		end
		add(Vector3.new(0, 44, 0), Vector3.new(1400, 80, 1400), "#4b525b")
		add(Vector3.new(0, 18, 0), Vector3.new(560, 56, 560), "#3f454d")
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			local r = 200 + (i % 3) * 90
			local s = 260 + (i * 37) % 120
			add(Vector3.new(math.cos(a) * r, 90 + (i * 23) % 50, math.sin(a) * r), Vector3.new(s, s * 0.55, s), if i % 2 == 0 then "#5a616a" else "#666d76")
		end
	end
	-- The cloud's underside, as you see it from the ground: arms of cloud winding in over the
	-- funnel, three sheets turning at their own pace (faster the nearer the middle).
	local unders = {}
	for _, u in
		{
			{ d = 1900, y = -4, spin = 0.03, color = "#7d8590", clear = 0.05 },
			{ d = 1000, y = -16, spin = 0.075, color = "#6c747f", clear = 0.1 },
			{ d = 460, y = -28, spin = 0.2, color = "#5d646e", clear = 0.1 },
		}
	do
		local p = carrier("Under", Vector3.new(u.d, 1, u.d), folder)
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Bottom
		decal.Transparency = 1
		if picture(decal, "stormcloud") then
			decal.Parent = p
			table.insert(unders, { part = p, decal = decal, y = u.y, spin = u.spin, color = Color3.fromHex(u.color), clear = u.clear })
		else
			p:Destroy()
		end
	end
	-- Soft mist under the base, so its edge never reads as a hard shape.
	local mist = carrier("Mist", Vector3.new(1000, 12, 1000), folder)
	local mistE = Instance.new("ParticleEmitter")
	mistE.Texture = SMOKE
	picture(mistE, PUFF)
	mistE.Color = ColorSequence.new(Color3.fromHex("#565d66"))
	mistE.Size = seq({ { 0, 80 }, { 1, 160 } })
	mistE.Transparency = seq({ { 0, 1 }, { 0.3, 0.42 }, { 0.7, 0.48 }, { 1, 1 } })
	mistE.Lifetime = NumberRange.new(6, 9)
	mistE.Rate = if low then 2 else 4
	mistE.Speed = NumberRange.new(2, 5)
	mistE.RotSpeed = NumberRange.new(-6, 6)
	mistE.Rotation = NumberRange.new(-25, 25)
	mistE.LightInfluence = 1
	mistE.Shape = Enum.ParticleEmitterShape.Box
	mistE.Enabled = false
	mistE.Parent = mist
	-- The wall cloud: a lowered collar of dark cloud boiling and turning round the funnel's top.
	local wall = carrier("WallCloud", Vector3.new(210, 34, 210), folder)
	local wallE = Instance.new("ParticleEmitter")
	wallE.Texture = SMOKE
	picture(wallE, PUFF)
	wallE.Shape = Enum.ParticleEmitterShape.Cylinder
	wallE.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	wallE.LockedToPart = true
	wallE.Color = ColorSequence.new(Color3.fromHex("#656c77"), Color3.fromHex("#747b86"))
	wallE.Size = seq({ { 0, 80 }, { 1, 125 } })
	wallE.Transparency = seq({ { 0, 1 }, { 0.35, 0.36 }, { 0.65, 0.4 }, { 1, 1 } })
	wallE.Lifetime = NumberRange.new(5, 7)
	wallE.Rate = if low then 6 else 11
	wallE.Speed = NumberRange.new(1, 3)
	wallE.RotSpeed = NumberRange.new(-8, 8)
	wallE.Rotation = NumberRange.new(-25, 25)
	wallE.LightInfluence = 1
	wallE.Enabled = false
	wallE.Parent = wall
	-- Puffs of cloud all round its rim: from far off it breaks up like cloud, not a smooth pebble.
	local rim = carrier("Rim", Vector3.new(1500, 70, 1500), folder)
	local rimE = Instance.new("ParticleEmitter")
	rimE.Texture = SMOKE
	picture(rimE, PUFF)
	rimE.Shape = Enum.ParticleEmitterShape.Cylinder
	rimE.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	rimE.LockedToPart = true
	rimE.Color = ColorSequence.new(Color3.fromHex("#717983"), Color3.fromHex("#7a828c"))
	rimE.Size = seq({ { 0, 220 }, { 1, 330 } })
	rimE.Transparency = seq({ { 0, 1 }, { 0.25, 0.48 }, { 0.7, 0.53 }, { 1, 1 } })
	rimE.Lifetime = NumberRange.new(9, 13)
	rimE.Rate = if low then 2 else 4
	rimE.Speed = NumberRange.new(1, 4)
	rimE.RotSpeed = NumberRange.new(-3, 3)
	rimE.Rotation = NumberRange.new(-20, 20)
	rimE.LightInfluence = 1
	rimE.Enabled = false
	rimE.Parent = rim
	-- The funnel's body: a column of turning cloud from the ground into the wall cloud, in
	-- stretches that bend smoothly into each other, with wisps streaming round outside it.
	local segs: { Seg } = {}
	if uploaded("stormfunnel") then
		for i = 1, SEGS do
			local a0, a1, b0, b1 = att(), att(), att(), att()
			local body = beam(anchor, a0, a1, "Funnel")
			local wisp = beam(anchor, b0, b1, "FunnelWisp")
			body.Segments, wisp.Segments = 10, 10
			-- (In front of the cloud's underside, so its top melts into the cloud instead of being cut
			-- off by it.)
			body.ZOffset, wisp.ZOffset = 45, 46
			picture(body, "stormfunnel")
			picture(wisp, "stormswirl")
			segs[i] = { body = body, wisp = wisp, a0 = a0, a1 = a1, b0 = b0, b1 = b1 }
		end
	end
	local fars = {}
	if #segs > 0 then
		for i, u in { { 1, 0.5 }, { 1, 1 }, { 0.8, 1 } } do
			local a0, a1 = att(), att()
			local b = beam(anchor, a0, a1, "FunnelFar")
			b.Segments = 1
			b.ZOffset = 46 + i
			b.TextureLength = 2
			picture(b, "stormfunnel")
			fars[i] = { beam = b, a0 = a0, a1 = a1, up = u[1], clear = u[2] }
		end
	end
	-- Cloud boiling off its sides, carried round with it (the whole funnel, till the pictures of its
	-- body are uploaded).
	local bodied = #segs > 0
	local rings = {}
	local n = if bodied then (if low then 5 else 8) else (if low then 9 else 15)
	for i = 1, n do
		local k = (i - 0.5) / n
		local part = carrier(`Ring{i}`, Vector3.new(10, 10, 10), folder)
		local e = Instance.new("ParticleEmitter")
		e.Texture = SMOKE
		if bodied then
			picture(e, PUFF)
		end
		e.LockedToPart = true
		e.Shape = Enum.ParticleEmitterShape.Cylinder
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		e.Speed = NumberRange.new(1, 3)
		e.Lifetime = NumberRange.new(0.9, 1.5)
		e.Rate = if low then 14 else 26
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Rotation = NumberRange.new(0, 360)
		e.LightInfluence = 1
		local c = bodyColor(k)
		e.Color = ColorSequence.new(c, c:Lerp(Color3.fromHex("#8b929b"), 0.4))
		e.Transparency = if bodied then seq({ { 0, 1 }, { 0.25, 0.55 }, { 0.7, 0.65 }, { 1, 1 } }) else seq({ { 0, 1 }, { 0.15, 0.3 }, { 0.7, 0.45 }, { 1, 1 } })
		e.Enabled = false
		e.Parent = part
		table.insert(rings, { part = part, e = e, k = k, spin = 2.6 - 1.6 * k, day = c, nightLit = -1, r = -1 })
	end
	-- The dust it kicks up, rolling out along the ground and up its foot.
	local dust = carrier("Dust", Vector3.new(40, 4, 40), folder)
	local dustE = Instance.new("ParticleEmitter")
	dustE.Texture = SMOKE
	picture(dustE, "smoke")
	dustE.Shape = Enum.ParticleEmitterShape.Cylinder
	dustE.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	dustE.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dustE.Speed = NumberRange.new(8, 20)
	dustE.Acceleration = Vector3.new(0, 5, 0)
	dustE.Drag = 1.2
	dustE.Lifetime = NumberRange.new(1.8, 3)
	dustE.Rate = if low then DUST_LOW else DUST_RATE
	dustE.RotSpeed = NumberRange.new(-25, 25)
	dustE.Rotation = NumberRange.new(-20, 20)
	dustE.Color = ColorSequence.new(DUST, DUST_PALE)
	dustE.Transparency = seq({ { 0, 1 }, { 0.12, 0.06 }, { 0.6, 0.28 }, { 1, 1 } })
	dustE.LightInfluence = 1
	dustE.Enabled = false
	dustE.Parent = dust
	-- Leaves and straw caught up in it.
	local litterE = Instance.new("ParticleEmitter")
	picture(litterE, "leaf")
	litterE.LockedToPart = true
	litterE.Shape = Enum.ParticleEmitterShape.Cylinder
	litterE.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	litterE.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	litterE.Speed = NumberRange.new(4, 14)
	litterE.Acceleration = Vector3.new(0, 12, 0)
	litterE.Lifetime = NumberRange.new(2, 3.4)
	litterE.Rate = if low then 10 else 26
	litterE.Size = NumberSequence.new(1.6)
	litterE.RotSpeed = NumberRange.new(-260, 260)
	litterE.Rotation = NumberRange.new(0, 360)
	litterE.Color = ColorSequence.new(Color3.fromHex("#8f7a4e"), Color3.fromHex("#6b5638"))
	litterE.Transparency = seq({ { 0, 1 }, { 0.1, 0 }, { 0.85, 0 }, { 1, 1 } })
	litterE.LightInfluence = 1
	litterE.Enabled = false
	litterE.Parent = dust
	-- Debris whirling up round it: barn boards, sheets of roofing tin, posts, branches, hay bales.
	local bits: { Bit } = {}
	local nb = if low then 16 else 36
	for i = 1, nb do
		local p = Instance.new("Part")
		p.Name = "Debris"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local kind = i % 6
		local s = 0.85 + (i * 0.29) % 0.6
		if kind == 0 or kind == 3 then
			p.Size = Vector3.new(5.5, 0.28, 0.9) * s
			p.Color = Color3.fromHex(if kind == 0 then "#8f3a2e" else "#8a7459")
			p.Material = Enum.Material.WoodPlanks
		elseif kind == 1 then
			p.Size = Vector3.new(4.2, 0.12, 2.6) * s
			p.Color = Color3.fromHex("#9aa1a8")
			p.Material = Enum.Material.CorrodedMetal
		elseif kind == 2 then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(6, 0.45, 0.45) * s
			p.Color = Color3.fromHex("#5f4a36")
			p.Material = Enum.Material.Wood
		elseif kind == 4 then
			p.Size = Vector3.new(1.7, 0.16, 1.3) * s
			p.Color = Color3.fromHex("#4d5157")
			p.Material = Enum.Material.Slate
		else
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(2.6, 3, 3) * s
			p.Color = Color3.fromHex("#c9a554")
			p.Material = Enum.Material.Grass
		end
		p.Transparency = 1
		p.Parent = folder
		table.insert(bits, { part = p, r = 0.95 + (i * 0.37) % 0.7, h = (i * 0.61) % 1, ph = i * 2.4, sp = 1.4 + (i % 5) * 0.25, on = false })
	end
	-- Curtains of rain (snow in winter) hanging under the cloud behind it, seen for miles.
	local shafts = {}
	if uploaded("stormrain") then
		for i, s in { { 380, -260, 420 }, { 520, 40, 520 }, { 400, 330, 400 }, { 90, 560, 330 }, { 60, -540, 360 } } do
			if low and i > 3 then
				break
			end
			local topA, footA = att(), att()
			local b = beam(anchor, topA, footA, "RainShaft")
			b.Segments = 10
			b.Width0, b.Width1 = s[3], s[3] * 1.12
			b.ZOffset = -600 -- (behind all the cloud, which hides its top edge)
			b.Color = ColorSequence.new(Color3.fromHex(if WINTER then "#75808d" else "#6f7a87"))
			picture(b, "stormrain")
			table.insert(shafts, { beam = b, top = topA, foot = footA, back = s[1], side = s[2], w = s[3] })
		end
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
	rainE.Color = ColorSequence.new(Color3.fromHex(if WINTER then "#f4f8fb" else "#c9d6e0"))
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
	-- Lightning: a stroke of beams from the cloud to the ground (one fork), each with a soft glow
	-- round it.
	local boltAt, bolt, glow = {}, {}, {}
	for i = 1, 20 do
		boltAt[i] = att()
	end
	for i = 1, 18 do
		for layer = 1, 2 do
			local b = Instance.new("Beam")
			b.Name = if layer == 1 then "Bolt" else "BoltGlow"
			b.FaceCamera = true
			b.LightEmission = 1
			b.LightInfluence = 0
			b.Segments = 1
			b.Color = ColorSequence.new(Color3.fromHex(if layer == 1 then "#f3f7ff" else "#a9c4ff"))
			b.Enabled = false
			if layer == 1 or picture(b, "stormglow") then
				b.TextureMode = Enum.TextureMode.Stretch
				b.Parent = anchor
				table.insert(if layer == 1 then bolt else glow, b)
			end
		end
	end
	-- The light near the storm: darker, flatter and a touch green.
	local gloom = Instance.new("ColorCorrectionEffect")
	gloom.Name = "StormGloom"
	gloom.Enabled = false
	gloom.Parent = Lighting
	folder.Parent = workspace
	return {
		folder = folder,
		banks = banks,
		cloud = cloud,
		wall = wall,
		wallE = wallE,
		unders = unders,
		mist = mist,
		mistE = mistE,
		rim = rim,
		rimE = rimE,
		segs = segs,
		fars = fars,
		rings = rings,
		dust = dust,
		dustE = dustE,
		litterE = litterE,
		bits = bits,
		shafts = shafts,
		rain = rain,
		rainE = rainE,
		hailE = hailE,
		boltAt = boltAt,
		bolt = bolt,
		glow = glow,
		anchor = anchor,
		gloom = gloom,
		hidden = false,
	}
end

local function hideBits(k: Kit)
	for _, b in k.bits do
		if b.on then
			b.on = false
			b.part.Transparency = 1
		end
	end
end

local function hide(k: Kit)
	if k.hidden then
		return
	end
	k.hidden = true
	for _, c in k.cloud do
		c.part.Transparency = 1
	end
	for _, b in k.banks do
		b.beam.Enabled = false
	end
	k.wallE.Enabled = false
	for _, u in k.unders do
		u.decal.Transparency = 1
	end
	k.mistE.Enabled = false
	k.rimE.Enabled = false
	for _, s in k.segs do
		s.body.Enabled = false
		s.wisp.Enabled = false
	end
	for _, u in k.fars do
		u.beam.Enabled = false
	end
	for _, r in k.rings do
		r.e.Enabled = false
	end
	k.dustE.Enabled = false
	k.litterE.Enabled = false
	hideBits(k)
	for _, s in k.shafts do
		s.beam.Enabled = false
	end
	k.rainE.Rate = 0
	k.hailE.Rate = 0
	for _, list in { k.bolt, k.glow } do
		for _, b in list do
			b.Enabled = false
		end
	end
	k.gloom.Enabled = false
end

-- ---- Lightning ----------------------------------------------------------------------------------

local strike = { next = 0, at = -10 }

local function placeBolt(k: Kit, foot: Vector3, top: number, eye: Vector3)
	-- (Round the funnel, not through it.)
	local a, r = math.random() * math.pi * 2, 150 + math.random() * 190
	local g = foot + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	local gy = Landscape.sample(g.X, g.Z).h
	-- (Drawn a little thicker far off, so it still reads as a bolt from miles away.)
	local fat = 1 + (eye - g).Magnitude / 900
	local main = 14
	local pts = {}
	local dx, dz = 0, 0
	for i = 0, main do
		-- (It wanders as it comes down, rather than shaking about a straight line.)
		if i > 0 then
			dx += (math.random() - 0.5) * 20
			dz += (math.random() - 0.5) * 20
		end
		table.insert(pts, Vector3.new(g.X + dx, top + (gy - top) * (i / main), g.Z + dz))
	end
	local function stroke(i: number, a0: Attachment, a1: Attachment, w0: number, w1: number)
		local b, h = k.bolt[i], k.glow[i]
		b.Attachment0, b.Attachment1 = a0, a1
		b.Width0, b.Width1 = w0, w1
		if h then
			h.Attachment0, h.Attachment1 = a0, a1
			h.Width0, h.Width1 = w0 * 9, w1 * 9
		end
	end
	for i = 1, main + 1 do
		k.boltAt[i].CFrame = CFrame.new(pts[i])
	end
	for i = 1, main do
		stroke(i, k.boltAt[i], k.boltAt[i + 1], fat * (2 - 0.9 * (i - 1) / main), fat * (2 - 0.9 * i / main))
	end
	-- A short fork off the upper part.
	local at = pts[3 + math.random(0, 3)]
	local dir = Vector3.new((math.random() - 0.5) * 2, -1.4, (math.random() - 0.5) * 2).Unit
	k.boltAt[main + 2].CFrame = CFrame.new(at)
	for i = 1, 3 do
		local nxt = at + dir * 22 + Vector3.new((math.random() - 0.5) * 12, 0, (math.random() - 0.5) * 12)
		k.boltAt[main + 2 + i].CFrame = CFrame.new(nxt)
		stroke(main + i, k.boltAt[main + 1 + i], k.boltAt[main + 2 + i], fat * (1.2 - 0.3 * (i - 1)), fat * (1.2 - 0.3 * i))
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

-- ---- The funnel's shape --------------------------------------------------------------------------

export type Shape = {
	w: number, -- how wide it is at the ground (or would be)
	tip: number, -- how far up its foot is: 0 on the ground .. 1 up in the cloud
	clear: number, -- how see-through it's got (0 .. 1)
	rope: number,
}

-- The funnel as it's drawn at time t: let down out of the wall cloud over the last DROP seconds
-- before touchdown, and drawn back up into it at the very end. nil when there's none to draw.
function Storms.shape(st: any, t: number): Shape?
	local s = st.storm
	if st.phase == "form" then
		local d = (t - (s.touch - DROP)) / DROP
		if d <= 0 then
			return nil
		end
		return { w = s.width * 0.3, tip = 1 - smooth(0, 1, d), clear = 0.35 * (1 - d), rope = 0 }
	elseif st.phase == "tornado" then
		return { w = st.width, tip = 0, clear = 0, rope = 0 }
	elseif st.phase == "rope" then
		local k = st.k
		return { w = s.width * (0.25 + 0.75 * (1 - smooth(0, 0.6, k))), tip = smooth(0.42, 0.9, k), clear = smooth(0.6, 0.92, k), rope = smooth(0, 0.7, k) }
	end
	return nil
end

-- Its half width kk (0 ground .. 1 cloud) of the way up.
function Storms.radius(sh: Shape, kk: number): number
	-- Narrow at the foot, flaring into the cloud; a rope thins it all the way up.
	local r = (sh.w / 2) * (0.62 + 0.5 * kk ^ 1.6) + 72 * kk ^ 3
	r *= 1 - 0.5 * sh.rope * (1 - kk)
	-- Off the ground it comes to a point.
	if sh.tip > 0 then
		local q = math.clamp((kk - sh.tip) / math.max(1 - sh.tip, 0.05), 0, 1)
		local point = 0.06 + 0.94 * math.sin(q * math.pi / 2)
		r *= 1 + (point - 1) * smooth(0, 0.12, sh.tip)
	end
	return math.max(r, 0.6)
end

-- Where its middle is kk of the way up, over its foot: leaning back along its way, swaying, and
-- snaking about as it ropes out.
function Storms.lean(s: any, sh: Shape, kk: number, clock: number): Vector3
	local sway = (6 + 30 * sh.rope) * kk
	return Vector3.new(s.dx * -34 * kk * kk + math.sin(clock * 0.4 + kk * 3) * sway, 0, s.dz * -34 * kk * kk + math.cos(clock * 0.33 + kk * 2.4) * sway)
end

-- ---- Each frame ---------------------------------------------------------------------------------

local soundsOn = false
-- How far under the storm the camera is (0 .. 1): what the sun and the air do there (light()).
local under = 0
local flashNow = 0

local function drawFunnel(k: Kit, st: any, t: number, clock: number, foot: Vector3, dist: number)
	local sh = Storms.shape(st, t)
	local H = CLOUD_BASE - 20
	-- By night the funnel would vanish into the dark sky: it's drawn paler and lit less by the
	-- (dark) sun, as if by the storm's own lightning glow, so it still reads as a funnel.
	local nightStep = math.floor(nightNow() * 10 + 0.5) / 10
	local lit = 1 - 0.5 * nightStep
	if not sh or dist > 6000 then
		for _, s in k.segs do
			s.body.Enabled, s.wisp.Enabled = false, false
		end
		for _, u in k.fars do
			u.beam.Enabled = false
		end
		for _, r in k.rings do
			r.e.Enabled = false
		end
		return sh
	end
	local s = st.storm
	local function at(kk: number): Vector3
		return foot + Storms.lean(s, sh, kk, clock) + Vector3.new(0, H * kk - 5 * (1 - kk), 0)
	end
	local span = 1 - sh.tip
	local n = #k.segs
	-- (How it turns: the picture's bands climb as they go round.)
	local turn = (clock * Storms.SPIN * math.clamp(1.25 - s.width / 200, 0.6, 1.2)) % 1
	local turnW = (clock * Storms.SPIN * 1.7) % 1
	local flash = 0.35 * flashNow
	-- (Far off it's dark against the sky and reaches right into the cloud; close to, its top melts away
	-- sooner, into the cloud's underside over you.)
	local far = smooth(400, 1500, dist)
	local function colour(kk: number): Color3
		return bodyColor(kk):Lerp(FAR, 0.55 * far * (1 - nightStep)):Lerp(NIGHT, 0.4 * nightStep):Lerp(Color3.fromHex("#e6eeff"), flash)
	end
	-- (Come in over the stretches as you draw away, before those go.)
	local whole = smooth(FAR_FROM - 200, FAR_FROM, dist)
	for i, u in k.fars do
		u.beam.Enabled = whole > 0.01
		if whole > 0.01 then
			local k1 = sh.tip + span * u.up
			u.a0.CFrame, u.a1.CFrame = CFrame.new(at(sh.tip) - Vector3.new(0, if sh.tip < 0.02 then 14 else 0, 0)), CFrame.new(at(k1))
			-- (Not flaring as much as the stretches do: one flat piece would drag the picture askew.)
			local w0, w1 = Storms.radius(sh, sh.tip) * 2.5, Storms.radius(sh, k1) * 2.36
			u.beam.Width0, u.beam.Width1 = w0, math.max(math.min(w1, w0 * 2.4), w1 * 0.6)
			u.beam.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, colour(sh.tip)), ColorSequenceKeypoint.new(1, colour(k1)) })
			u.beam.LightInfluence = lit
			local show = whole * (1 - sh.clear)
			-- (Its top's gone by its end wherever you'd see that end against the cloud's underside; miles
			-- off, side on to the cloud, some of it is left to join them up.)
			local gone = 1 - (1 - u.clear) * smooth(1400, 2000, dist)
			u.beam.Transparency = seq({ { 0, 1 - show }, { 1, 1 - show * (1 - gone) } })
			u.beam:SetTextureOffset((i * 0.4 - turn) % 1)
		end
	end
	for i, g in k.segs do
		if dist > FAR_FROM + 60 then
			g.body.Enabled, g.wisp.Enabled = false, false
			continue
		end
		-- (The stretches lap over each other: ends that only met would show as thin lines across it.)
		local j0, j1 = sh.tip + span * (i - 1) / n, sh.tip + span * i / n
		local lap = span / n * LAP
		local k0, k1 = if i > 1 then j0 - lap else j0, if i < n then j1 + lap else j1
		local p0, p1 = at(k0), at(k1)
		local e = 0.01
		local t0, t1 = (at(k0 + e) - at(k0 - e)).Unit, (at(k1 + e) - at(k1 - e)).Unit
		local len = (p1 - p0).Magnitude
		-- (A beam bends along its attachments' X axes.)
		local f0 = CFrame.fromMatrix(p0, t0, t0:Cross(Vector3.zAxis).Unit)
		local f1 = CFrame.fromMatrix(p1, t1, t1:Cross(Vector3.zAxis).Unit)
		g.a0.CFrame, g.a1.CFrame, g.b0.CFrame, g.b1.CFrame = f0, f1, f0, f1
		local r0, r1 = Storms.radius(sh, k0), Storms.radius(sh, k1)
		local cs = ColorSequence.new({ ColorSequenceKeypoint.new(0, colour(k0)), ColorSequenceKeypoint.new(1, colour(k1)) })
		-- (The wisps' picture is far paler than the body's: tinted down, so they're cloud round it and not
		-- pale slashes across it.)
		local ws = ColorSequence.new({ ColorSequenceKeypoint.new(0, colour(k0):Lerp(Color3.new(), 0.3)), ColorSequenceKeypoint.new(1, colour(k1):Lerp(Color3.new(), 0.3)) })
		-- (Its very foot and the last of it into the cloud melt away.)
		local function clear(kk: number): number
			return math.max(sh.clear, smooth(0.45 + 0.35 * far, 0.95 + 0.05 * far, kk), if sh.tip > 0.02 then 0.8 * (1 - smooth(0, 0.2, (kk - sh.tip) / math.max(span, 0.05))) else 0)
		end
		for layer, b in { g.body, g.wisp } do
			b.Enabled = true
			b.CurveSize0, b.CurveSize1 = len / 3, len / 3
			local m = if layer == 1 then 2.36 else 2.75
			b.Width0, b.Width1 = r0 * m, r1 * m
			b.Color = if layer == 1 then cs else ws
			b.LightInfluence = lit
			local keys = {}
			for q = 0, 8 do
				local kk = k0 + (k1 - k0) * q / 8
				local c = clear(kk)
				if layer == 2 then
					c = math.min(1, 0.4 + c + 0.85 * smooth(0.5, 0.8, kk))
				end
				-- (One of any two is whole wherever they lap, so it never thins there.)
				local show = 1
				if i > 1 then
					show = math.min(show, (kk - k0) / lap)
				end
				if i < n then
					show = math.min(show, (k1 - kk) / lap)
				end
				keys[q + 1] = { q / 8, 1 - (1 - c) * math.clamp(show, 0, 1) }
			end
			b.Transparency = seq(keys)
			-- (A rising offset slides a picture back toward the beam's first end, the foot.)
			b:SetTextureOffset((if layer == 1 then -turn else -turnW) % 1)
		end
	end
	for _, r in k.rings do
		if r.nightLit ~= nightStep then
			r.nightLit = nightStep
			r.e.LightInfluence = lit
			local c = r.day:Lerp(NIGHT, 0.4 * nightStep)
			r.e.Color = ColorSequence.new(c, c:Lerp(Color3.fromHex("#9aa3ad"), 0.4))
		end
		local kk = sh.tip + span * r.k
		local radius = Storms.radius(sh, kk)
		r.part.CFrame = CFrame.new(at(kk)) * CFrame.Angles(0, clock * r.spin, 0)
		r.e.Enabled = dist < 4500 and sh.clear < 0.5
		-- (Only as its width really changes: a new size is new sequences.)
		if math.abs(radius - r.r) > r.r * 0.04 then
			r.r = radius
			r.part.Size = Vector3.new(radius * 2, H / #k.rings * 1.2, radius * 2)
			local sz = math.clamp(radius * (if n > 0 then 0.8 else 0.7), 4, 60)
			r.e.Size = seq({ { 0, sz * 0.7 }, { 1, sz * 1.15 } })
			r.e.Rate = (if Detail.low() then 14 else 26) * (0.6 + 0.6 * math.clamp(sh.w / 80, 0, 1)) * (if n > 0 then 0.6 else 1)
		end
	end
	return sh
end

local dustW = -1

local function drawFoot(k: Kit, st: any, sh: Shape?, clock: number, foot: Vector3, dist: number)
	local down = sh ~= nil and sh.tip < 0.12
	local w = if sh then sh.w else 0
	local wide = math.max(w, 10) * 1.1
	k.dust.CFrame = CFrame.new(foot + Vector3.new(0, 1, 0)) * CFrame.Angles(0, clock * 2.2, 0)
	k.dustE.Enabled = down and dist < 3000
	k.dustE.LightInfluence = 1 - 0.35 * nightNow()
	k.litterE.Enabled = down and dist < 700 and k.litterE.Texture ~= ""
	if math.abs(w - dustW) > 1.5 then
		dustW = w
		k.dust.Size = Vector3.new(wide, 4, wide)
		k.dustE.Size = seq({ { 0, 12 + w * 0.16 }, { 1, 26 + w * 0.42 } })
		k.dustE.Rate = (if Detail.low() then DUST_LOW else DUST_RATE) * (0.7 + 0.6 * math.clamp(w / 100, 0, 1))
	end
	if not (sh and down and dist < 1400) then
		hideBits(k)
		return
	end
	local moves, cfs = {}, {}
	local s = st.storm
	-- The stronger the storm, the higher it carries things.
	local reach = 55 + 14 * s.rating.ef
	for _, b in k.bits do
		-- (Round the way the funnel turns: anticlockwise from above. Up it goes, over and over: `turns` climbs so far, h of the way up this one. It circles faster
		-- low down, 2.2 - h of its pace: a is that added up over the climbs.)
		local rise = b.h + clock * 0.07 * b.sp
		local turns = math.floor(rise)
		local h = rise - turns
		local a = b.ph + (turns * 1.7 + 2.2 * h - h * h / 2) / 0.07
		local kk = h * reach / (CLOUD_BASE - 20)
		local rr = Storms.radius(sh, kk) * b.r + 3 + 10 * h
		local p = foot + Storms.lean(s, sh, kk, clock) + Vector3.new(math.cos(a) * rr, 1.5 + h * reach, -math.sin(a) * rr)
		table.insert(moves, b.part)
		table.insert(cfs, CFrame.new(p) * CFrame.Angles(a * 1.3, a * 0.7, a))
		b.on = true
		b.part.Transparency = math.max(smooth(0.88, 1, h), 1 - smooth(0, 0.06, h))
	end
	workspace:BulkMoveTo(moves, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Coast to Coast's own tornado (client/CoastSky), on this player's screen only while they race: a state as
-- shared/Storms.at's, drawn instead of the real storm's.
Storms.race = nil :: any

local function step(k: Kit, t: number, clock: number)
	local st = Storms.race or Rules.at(t)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	if st.phase == "calm" then
		Storms.near = 0
		under, flashNow = 0, 0
		hide(k)
		if soundsOn then
			soundsOn = false
			Ambience.setWeather(nil)
		end
		return
	end
	k.hidden = false
	local low = Detail.low()
	local ground = Landscape.sample(st.x, st.z).h
	local foot = Vector3.new(st.x, ground, st.z)
	local top = ground + CLOUD_BASE
	local dist = Vector2.new(eye.X - st.x, eye.Z - st.z).Magnitude
	local s = st.storm
	-- How much of the cloud there is: it holds together till the funnel's drawn up into it, then
	-- breaks up.
	local c = if st.phase == "rope" then 1 - smooth(0.55, 1, st.k) else st.cloud
	-- Lightning out of the cloud, the nearer the louder.
	if c > 0.5 and dist < 3500 and clock > strike.next then
		strike.at = clock
		strike.next = clock + 2.5 + math.random() * 5
		placeBolt(k, foot, top, eye)
		local far = math.clamp(dist / 3500, 0, 1)
		pcall(weather.strike, 300 + far * 2600, 1 - far * 0.65)
	end
	local f = flashCurve(clock - strike.at)
	if calmFlash() then
		f *= 0.25
	end
	flashNow = f
	local tr = 1 - math.min(1, f * 1.4)
	for layer, list in { k.bolt, k.glow } do
		for _, b in list do
			b.Enabled = f > 0.01 and b.Attachment0 ~= nil
			if b.Enabled then
				b.Transparency = NumberSequence.new(if layer == 1 then tr else 0.45 + 0.55 * tr)
			end
		end
	end
	-- The cloud: building as it forms (lowering and darkening), turning slowly, leaning back along
	-- the way it came; breaking up as the tornado ropes out.
	local spinA = clock * 0.03
	local back = Vector3.new(-s.dx, 0, -s.dz)
	local centre = foot + back * 60 + Vector3.new(0, CLOUD_BASE + 20 * (1 - c), 0)
	local turn = CFrame.Angles(0, spinA, 0)
	local bright = Color3.fromHex("#dfe8ff")
	for i, cl in k.cloud do
		cl.part.CFrame = CFrame.new(centre + turn:VectorToWorldSpace(cl.off) * (0.75 + 0.25 * c))
		cl.part.Transparency = 1 - 0.97 * smooth(0, 1, c * 1.15 - (i % 4) * 0.04)
	end
	local flatTo = Vector3.new(centre.X - eye.X, 0, centre.Z - eye.Z)
	local away = if flatTo.Magnitude > 1 then flatTo.Unit else Vector3.zAxis
	-- (From right underneath, the sheets below are all there is to see of it.)
	local seen = smooth(0.1, 0.95, c) * smooth(350, 1000, dist)
	for _, b in k.banks do
		b.beam.Enabled = seen > 0.01
		if seen > 0.01 then
			local mid = centre + away * b.deep + Vector3.new(0, b.y, 0)
			-- (A picture's top is at a beam's first end: so it's hung from the top down, as wide as the
			-- storm.)
			local half = Vector3.new(0, b.h / 2, 0)
			b.a0.CFrame, b.a1.CFrame = CFrame.new(mid + half), CFrame.new(mid - half)
			b.beam.Width0, b.beam.Width1 = b.w * (0.8 + 0.2 * c), b.w * (0.8 + 0.2 * c)
			b.beam.Transparency = NumberSequence.new(1 - 0.98 * seen)
			b.beam.LightInfluence = 1 - 0.35 * f
			b.beam.Color = ColorSequence.new(b.color:Lerp(bright, 0.4 * f))
		end
	end
	-- (A strike lights the cloud up from inside.)
	k.wall.CFrame = CFrame.new(foot + Vector3.new(0, CLOUD_BASE - 14 - 8 * c, 0)) * CFrame.Angles(0, clock * 0.25, 0)
	k.wallE.Enabled = c > 0.4 and dist < 6000
	for i, u in k.unders do
		local mid = if i == #k.unders then foot + Vector3.new(0, CLOUD_BASE - 16 - 12 * c, 0) else centre + Vector3.new(0, u.y, 0)
		u.part.CFrame = CFrame.new(mid) * CFrame.Angles(0, clock * u.spin, 0)
		u.decal.Transparency = 1 - (1 - u.clear) * smooth(0.15, 0.9, c)
		u.decal.Color3 = u.color:Lerp(bright, 0.45 * f)
	end
	k.mist.CFrame = CFrame.new(centre - Vector3.new(0, 30, 0))
	k.mistE.Enabled = c > 0.2 and dist < 3500
	k.rim.CFrame = CFrame.new(centre + Vector3.new(0, 34, 0)) * turn
	k.rimE.Enabled = c > 0.35 and dist < 9000
	-- Curtains of rain behind it, thinning away as you come into one.
	local side = Vector3.new(-s.dz, 0, s.dx)
	for i, sh in k.shafts do
		local mid = foot + back * sh.back + side * sh.side
		local d = Vector2.new(eye.X - mid.X, eye.Z - mid.Z).Magnitude
		local a = 0.88 * smooth(0.55, 1, c) * smooth(sh.w * 0.45, sh.w * 1.1, d)
		sh.beam.Enabled = a > 0.01
		if a > 0.01 then
			sh.top.CFrame = CFrame.new(mid + Vector3.new(0, CLOUD_BASE + 20, 0))
			sh.foot.CFrame = CFrame.new(mid + back * 40 + Vector3.new(0, -30, 0))
			-- (It thins away before the ground, so it never ends in a line along it. Far off a beam's only
			-- got its ends, see Kit.fars: so there it reaches the ground.)
			local f = 1 - a * (0.3 * smooth(780, 900, d) + 0.7 * smooth(1200, 2000, d))
			sh.beam.Transparency = seq({ { 0, 1 }, { 0.14, 1 - a }, { 0.55, 1 - a * 0.9 }, { 0.86, f }, { 1, f } })
			sh.beam:SetTextureOffset(-(clock * 0.35 + i * 0.37) % 1)
		end
	end
	local shape = drawFunnel(k, st, t, clock, foot, dist)
	drawFoot(k, st, shape, clock, foot, dist)
	-- Rain over the camera near the storm (hail as well in winter, and up close any time).
	local wet = c * (1 - smooth(500, 1400, dist))
	k.rain.CFrame = CFrame.new(eye + Vector3.new(0, 60, 0))
	k.rainE.Rate = (if low then 260 else 600) * wet * (if WINTER then 0.3 else 1)
	k.hailE.Rate = (if low then 30 else 70) * wet * (if WINTER then 1 else smooth(0.6, 1, 1 - dist / 600))
	-- The light: darker and greener the nearer, a flash on a strike.
	local near = c * (1 - smooth(400, 2000, dist))
	under = c * (1 - smooth(500, 1300, dist))
	k.gloom.Enabled = near > 0.01
	k.gloom.Brightness = -0.06 * near + 0.18 * f * near
	k.gloom.Contrast = 0.06 * near
	k.gloom.Saturation = -0.22 * near
	k.gloom.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromHex("#dfe8d6"), near)
	-- The funnel's roar, once it's down: from about 900 studs off, full right beside it.
	Storms.near = if st.phase == "tornado" or st.phase == "rope" then (1 - smooth(st.width / 2 + 30, 900, dist)) * c else 0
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

-- Under the cloud there's no sun: the light client/DayNight has just set for this frame, dimmed
-- (day only: a night's already dark), and the air thick and grey with rain.
local function light()
	if under < 0.01 or Lighting:FindFirstChild("Air") == nil then
		return
	end
	local u = under * (1 - nightNow())
	Lighting.Brightness *= 1 - 0.72 * u
	local air = Lighting:FindFirstChild("Air") :: Atmosphere
	air.Color = air.Color:Lerp(Color3.fromHex("#8a949c"), 0.7 * u)
	air.Decay = air.Decay:Lerp(Color3.fromHex("#6a757d"), 0.7 * u)
	air.Glare *= 1 - 0.9 * u
	local rays = Lighting:FindFirstChild("Rays") :: SunRaysEffect?
	if rays then
		rays.Intensity *= 1 - u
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
	SignText.mark(l)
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
				SignText.mark(l)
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

Storms.ROAR = 0.6 -- the tornado's roar right beside it (soft: the engine and music stay on top)
Storms.near = 0 -- 0 (can't be heard) .. 1 (beside it)

-- The tornado's roar (tools/audio/synth.mjs tornado-loop), eased with how near it is.
local function roar()
	local sp, part = Sfx.find("tornado-loop")
	local s = if sp and part and sp.id ~= 0 then Mixer.sound(sp.id, Mixer.town, "TornadoRoar") else nil
	if not s then
		return
	end
	Mixer.region(s, part.start, part.length, true)
	local vol, playing = 0, false
	RunService.Heartbeat:Connect(function(dt: number)
		if Storms.near <= 0 and not playing then
			return
		end
		local on = Mixer.settings().town.on and not Mixer.muted() and not Mixer.held()
		local want = if on then Storms.ROAR * Storms.near ^ 1.6 * (1 - Mixer.under()) else 0
		vol += (want - vol) * (1 - math.exp(-dt / 0.8))
		if vol < 0.002 then
			if playing then
				s:Pause()
				playing = false
			end
			return
		end
		if not playing then
			playing = true
			if s.IsPaused then
				s:Resume()
			else
				s:Play()
			end
		end
		s.Volume = vol
	end)
end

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
		roar()
		Farmland.onBuilt(function(tag: string, _lod: string, model: Model)
			if tag == "stormcenter" then
				dressBoard(model)
			end
		end)
		local k = build()
		kit = k
		local lastBoard = 0
		-- (After client/DayNight and client/TownWeather have set this frame's light.)
		RunService:BindToRenderStep("StormLight", Enum.RenderPriority.Camera.Value + 3, light)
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

-- (The previews draw the storm at any moment: tools/emulate/stormfx.luau.)
Storms._build = build
Storms._step = step

-- The storm's funnel foot right now and how wide (for the cards and the HUD).
function Storms.state(): any
	return Rules.at(now())
end

function Storms.raePrompt(): ProximityPrompt?
	return raePrompt
end

return Storms
