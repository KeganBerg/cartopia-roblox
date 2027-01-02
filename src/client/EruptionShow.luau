--!strict
-- Mount Ember drawn as it is by the clock (shared/Eruption): the smoke that darkens and the lava lake
-- that climbs through the week; when it blows, the fountain, the ash and the glow over the crater, each
-- wave of lava coming over the rim and down the road behind a rolling front, the old flows past the
-- bends burning and crusting over, the rocks and their shadows; and the start gate's lamps.
-- Everything's placed from the time alone, so every player sees the same. client/Eruption steps it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Island = require(Shared:WaitForChild("Island")) :: any
local Eruption = require(Shared:WaitForChild("Eruption")) :: any
local EK = require(Shared:WaitForChild("EruptionKit")) :: any
local Detail = require(script.Parent.Detail) :: any
local LavaFlow = require(script.Parent.LavaFlow) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any

local Show = {}

local HIDDEN = CFrame.new(0, -4000, 0)
local HALF = Eruption.HALF
local V = Island.VOLCANO
local hash = (require(Shared:WaitForChild("IslandKit")) :: any).hash

local function c3(hex: string): Color3
	return Color3.fromHex(hex)
end
local WHITE_HOT, HOT, ORANGE, RED, DEAD = c3("#ffc64a"), c3("#ff7a1c"), c3("#f8420c"), c3("#a32408"), c3("#241614")
local CRUST, STONE = c3("#e0561c"), { c3("#2f2724"), c3("#3b312d"), c3("#271f1d") }

-- ---- Pieces ---------------------------------------------------------------------------------------------------

local low = false
local flows = false -- the running lava's pictures are there (client/LavaFlow); if not, it lies still, cracked
local folder: Folder? = nil
local moves: { BasePart }, cfs: { CFrame } = {}, {}
local at: { [BasePart]: CFrame } = {}
local function move(p: BasePart, cf: CFrame)
	if at[p] ~= cf then
		at[p] = cf
		table.insert(moves, p)
		table.insert(cfs, cf)
	end
end

local function part(name: string, shape: string, size: Vector3, colour: Color3, material: Enum.Material, clear: number?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	if shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "Egg" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.Color = colour
	p.Material = material
	p.Transparency = clear or 0
	p.CFrame = HIDDEN
	at[p] = HIDDEN
	p.Parent = folder
	return p
end

type Look = { texture: string, from: string, to: string, light: number, size: { number }, clear: { number }, life: { number }, rate: number, speed: { number }, spread: number, pull: Vector3?, drag: number?, turn: number?, top: boolean? }
local function emitter(parent: BasePart, name: string, o: Look): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = `rbxasset://textures/particles/{o.texture}_main.dds`
	e.Color = ColorSequence.new(c3(o.from), c3(o.to))
	e.LightEmission = o.light
	e.LightInfluence = 1 - o.light
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, o.size[1]), NumberSequenceKeypoint.new(1, o.size[2]) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, o.clear[1]), NumberSequenceKeypoint.new(0.6, o.clear[2]), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(o.life[1], o.life[2])
	e.Rate = o.rate
	e.Speed = NumberRange.new(o.speed[1], o.speed[2])
	e.SpreadAngle = Vector2.new(o.spread, o.spread)
	e.Acceleration = o.pull or Vector3.zero
	e.Drag = o.drag or 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-(o.turn or 0), o.turn or 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.LockedToPart = false
	e.Enabled = false
	e.Parent = parent
	return e
end
Show.emitter = emitter
local function on(e: ParticleEmitter, yes: boolean, rate: number?)
	if e.Enabled ~= yes then
		e.Enabled = yes
	end
	if rate and math.abs(e.Rate - rate) > 0.05 then
		e.Rate = rate
	end
end

-- Hot air rises off it (client/HeatHaze).
local function hot_(p: BasePart)
	p:SetAttribute("HeatAlways", true)
	p:AddTag("HeatSource")
end
-- A light with nothing to see but what it lights.
local function unseenLight(name: string, range: number): (BasePart, PointLight)
	local p = part(name, "Block", Vector3.one, HOT, Enum.Material.SmoothPlastic, 1)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows, l.Enabled = c3("#ff7a2f"), range, 0, false, false
	l.Parent = p
	return p, l
end
-- (Two slow beats and a quick one: fire's flicker, never a blink.)
local function flicker(unix: number, n: number): number
	return 1 + 0.1 * math.sin(unix * 2.3 + n * 2.1) + 0.06 * math.sin(unix * 5.9 + n * 4.7) + 0.03 * math.sin(unix * 13 + n)
end
local function shine(l: PointLight, much: number)
	local yes = much > 0.02
	if l.Enabled ~= yes then
		l.Enabled = yes
	end
	if yes and math.abs(l.Brightness - much) > 0.02 then
		l.Brightness = much
	end
end

-- ---- The crater ---------------------------------------------------------------------------------------------------

-- Its bowl, by height: how far out the lake reaches when it stands at y.
local FLOOR = Island.natural(V.x + V.crater * 0.5, V.z) + 0.4
local bowl: { { number } } = {}
for r = 38, 84, 2 do
	local least = math.huge
	for k = 0, 35 do
		local a = k / 36 * math.pi * 2
		least = math.min(least, Island.sample(V.x + math.cos(a) * r, V.z + math.sin(a) * r).h)
	end
	table.insert(bowl, { r, least })
end
local function reach(y: number): number
	local r = V.crater * 0.5
	for _, b in bowl do
		-- (Only to where the wall first stands clear of it all round: past that is the mountain's outside,
		-- lower again, and the lake would come out through it.)
		if b[2] >= y then
			break
		end
		r = b[1] + 2
	end
	return r
end
Show.FULL = 212 -- how high the lake stands as it blows
function Show.lake(level: number, st: any): number
	local y = FLOOR + 0.8 + (Show.FULL - 5 - FLOOR) * level ^ 1.4
	if st.phase == "warn" then
		y += (Show.FULL - y) * (1 + st.t / Eruption.WARN)
	elseif st.phase == "on" then
		y = Show.FULL
	end
	return y
end

type Crater = { lake: BasePart, crust: BasePart, heart: BasePart, glow: ParticleEmitter, plates: { BasePart }, light: PointLight, vent: BasePart, smoke: ParticleEmitter, jet: ParticleEmitter, sparks: ParticleEmitter, ash: ParticleEmitter, bombs: { BasePart }, knobs: { { { part: BasePart, at: CFrame } } }, tails: { ParticleEmitter }, spill: { { hot: BasePart, skins: { BasePart }, lumps: { BasePart }, ground: { number } } }, swirls: { { part: BasePart, decal: Decal } }, ring: { { part: BasePart, light: PointLight } }, over: any?, base: BasePart?, at: number? }
local crater: Crater? = nil
local PLATES, BOMBS = 16, 9
local WELLS = 6 -- seconds before a wave's let go that the lake starts up over the rim
local SPILL = 9 -- slabs the lava comes over the rim in

local function buildCrater(): Crater
	local lake = part("LavaPool", "Cylinder", Vector3.new(0.6, 80, 80), HOT, Enum.Material.Neon)
	local crust = part("LavaPoolSkin", "Cylinder", Vector3.new(0.6, 80, 80), CRUST, Enum.Material.CrackedLava, 0.35)
	-- (Its bright middle: soft glows welling up and fading, so there's no edge to it anywhere.)
	local heart = part("LavaPoolHeart", "Block", Vector3.new(40, 0.4, 40), WHITE_HOT, Enum.Material.SmoothPlastic, 1)
	local glow = emitter(heart, "Glow", { texture = "smoke", from = "#ffc65a", to = "#ff6a1a", light = 1, size = { 12, 30 }, clear = { 0.72, 0.8 }, life = { 3, 5 }, rate = if low then 4 else 9, speed = { 0.4, 1.2 }, spread = 20, turn = 12 })
	local plates = {}
	for i = 1, PLATES do
		local s = 5 + 7 * hash(i, 31)
		plates[i] = part("LavaPlate", "Egg", Vector3.new(s * 1.2, 1, s * (0.6 + 0.6 * hash(i, 32))), STONE[i % 3 + 1], Enum.Material.Basalt)
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = c3("#ff7a2f"), 60, 1.5, false
	light.Parent = heart
	local vent = part("EmberVent", "Block", Vector3.new(34, 1, 34), HOT, Enum.Material.SmoothPlastic, 1)
	local smoke = emitter(vent, "Smoke", { texture = "smoke", from = "#d9d6d2", to = "#a9a6a3", light = 0, size = { 24, 100 }, clear = { 0.62, 0.78 }, life = { 16, 22 }, rate = 2.4, speed = { 7, 11 }, spread = 12, pull = Vector3.new(1.6, 0.4, 0.9), drag = 0.15, turn = 6 })
	local mouth = part("EmberMouth", "Block", Vector3.new(20, 1, 20), HOT, Enum.Material.SmoothPlastic, 1)
	-- (The fountain: ropes of melt thrown up and falling back, sparks further, ash over it all.)
	local jet = emitter(mouth, "Jet", { texture = "smoke", from = "#ffd76a", to = "#ff3d08", light = 1, size = { 7, 13 }, clear = { 0.05, 0.3 }, life = { 2.4, 3.6 }, rate = 70, speed = { 62, 128 }, spread = 7, pull = Vector3.new(0, -62, 0), turn = 60 })
	local sparks = emitter(mouth, "Sparks", { texture = "sparkles", from = "#ffe08a", to = "#ff5a14", light = 1, size = { 4.5, 1 }, clear = { 0, 0.1 }, life = { 2.6, 4.4 }, rate = 60, speed = { 80, 175 }, spread = 24, pull = Vector3.new(0, -66, 0), turn = 90 })
	local ash = emitter(mouth, "Ash", { texture = "smoke", from = "#6a4a3e", to = "#3b3434", light = 0, size = { 36, 190 }, clear = { 0.06, 0.26 }, life = { 13, 18 }, rate = 9, speed = { 34, 52 }, spread = 10, pull = Vector3.new(2.6, 0.6, 1.4), drag = 0.12, turn = 9 })
	at[mouth] = nil :: any
	move(mouth, CFrame.new(V.x, Show.FULL, V.z))
	local bombs, tails, knobs = {}, {}, {}
	for i = 1, if low then 4 else BOMBS do
		local s = 3 + 3 * hash(i, 41)
		-- (A torn lump, three knobs of it, with the fire in its cracks, tumbling inside its own flames.)
		local b = part("LavaBomb", "Egg", Vector3.new(s, s * 0.75, s * 1.25), HOT, Enum.Material.CrackedLava)
		knobs[i] = {}
		for k = 1, if low then 1 else 2 do
			local z = s * (0.55 + 0.2 * hash(i, k + 44))
			knobs[i][k] = {
				part = part("LavaBomb", "Egg", Vector3.new(z, z * 0.8, z * 1.1), if k == 1 then CRUST else STONE[i % 3 + 1], if k == 1 then Enum.Material.CrackedLava else Enum.Material.Basalt),
				at = CFrame.new((if k == 1 then 0.36 else -0.3) * s, (hash(i, k + 46) - 0.4) * 0.4 * s, (if k == 1 then 0.32 else -0.42) * s) * CFrame.Angles(i, k, 0),
			}
		end
		bombs[i] = b
		emitter(b, "Fire", { texture = "fire", from = "#ffd070", to = "#ff4a10", light = 1, size = { 6, 1.5 }, clear = { 0.15, 0.4 }, life = { 0.3, 0.6 }, rate = 30, speed = { 0, 3 }, spread = 180, turn = 90 })
		tails[i] = emitter(b, "Tail", { texture = "smoke", from = "#ff8a35", to = "#4a3b38", light = 0.4, size = { 4, 11 }, clear = { 0.25, 0.6 }, life = { 0.9, 1.5 }, rate = 26, speed = { 0, 2 }, spread = 180, turn = 40 })
	end
	local spill = {}
	for i = 1, SPILL do
		local lumps = {}
		for k = 1, if low then 2 else 4 do
			local z = 5 + 3 * hash(i, k + 60)
			lumps[k] = part("LavaSwell", "Egg", Vector3.new(z * 1.3, z * 0.7, z), if k == 1 or flows and (i + k) % 4 ~= 0 then STONE[(i + k) % 3 + 1] else CRUST, if k == 1 or flows and (i + k) % 4 ~= 0 then Enum.Material.Basalt else Enum.Material.CrackedLava)
		end
		-- (Tongues of it side by side, each its own width, turned its own way and moving at its own time: no
		-- straight edge down either side.)
		local skins = {}
		for k = 1, if low then 3 else 4 do
			skins[k] = part("LavaSpillSkin", "Block", Vector3.new(7 + 3 * hash(i, k + 100), 2.6, 9), if (i + k) % 3 == 0 then CRUST else HOT, Enum.Material.CrackedLava)
		end
		spill[i] = { hot = part("LavaSpill", "Block", Vector3.new(26, 3, 9), if flows then CRUST else HOT, if flows then Enum.Material.CrackedLava else Enum.Material.Neon), skins = skins, lumps = lumps, ground = {} }
	end
	hot_(lake)
	-- The lake's skin: welling up in the middle and drifting out to the shore, where it goes under. Two of
	-- it, half a turn apart, one coming as the other goes: it never stops and never jumps.
	local swirls = {}
	for i = 1, if flows then 2 else 0 do
		local p = part("LavaSwirl", "Block", Vector3.new(1, 0.1, 1), HOT, Enum.Material.SmoothPlastic, 1)
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.ZIndex = i
		Pictures.set(d, "Texture", AuraTextures.lavalake.id)
		d.Parent = p
		swirls[i] = { part = p, decal = d }
	end
	-- Its light up the crater's walls, all round.
	local ring = {}
	for i = 1, if low then 2 else 5 do
		local p, l = unseenLight("LakeLight", 60)
		ring[i] = { part = p, light = l }
	end
	return { swirls = swirls, ring = ring, lake = lake, crust = crust, heart = heart, glow = glow, plates = plates, light = light, vent = vent, smoke = smoke, jet = jet, sparks = sparks, ash = ash, bombs = bombs, knobs = knobs, tails = tails, spill = spill }
end

local UP = CFrame.Angles(0, 0, math.pi / 2)
local function grown(p: BasePart, d: number)
	if math.abs(p.Size.Y - d) > 0.3 then
		p.Size = Vector3.new(p.Size.X, d, d)
	end
end

-- Where the lava comes over the rim: from the lake to the road's top.
local spillFrom, spillTo
local crest: { number } = {} -- the rim's height along the way
local bank: { number } = {} -- how the ground leans there: the lava lies on it, no side of it out in the air
do
	local x1, y1, z1, _, _ = Eruption.at(Eruption.LIP)
	local a = math.atan2(z1 - V.z, x1 - V.x) + 0.12
	spillFrom = Vector3.new(V.x + math.cos(a) * 62, Show.FULL - 1, V.z + math.sin(a) * 62)
	spillTo = Vector3.new(x1, y1, z1)
	for i = 0, SPILL do
		local p = spillFrom:Lerp(spillTo, i / SPILL)
		local side = Vector3.new(-(spillTo - spillFrom).Z, 0, (spillTo - spillFrom).X).Unit
		local function h(u: number): number
			return Island.sample(p.X + side.X * u, p.Z + side.Z * u).h
		end
		local l, r = h(-9), h(9)
		crest[i] = if i == SPILL then y1 + 0.9 else math.max(math.max((l + r) / 2, h(0)) + 1.2, Show.FULL - 1)
		bank[i] = if i == 0 or i == SPILL then 0 else math.atan((r - l) / 18) * (if i == SPILL - 1 then 0.6 else 1)
	end
	crest[0] = Show.FULL - 1
	local mid = spillFrom:Lerp(spillTo, 0.5)
	Show.RIM = Vector3.new(mid.X, 217, mid.Z) -- (what the cars look back at)
end

local function stepCrater(c: Crater, unix: number, st: any, level: number, near: boolean)
	local y = Show.lake(level, st)
	local r = reach(y)
	local breathe = math.sin(unix * 0.9) * 0.15
	Show.lakeY, Show.lakeR = y + breathe + 0.3, r -- (what a car comes down in: client/CraterJump)
	grown(c.lake, r * 2)
	grown(c.crust, r * 2)
	local wide = math.floor(r * (0.35 + 0.65 * level))
	if c.heart.Size.X ~= wide then
		c.heart.Size = Vector3.new(wide, 0.4, wide)
	end
	move(c.heart, CFrame.new(V.x, y + 0.6, V.z))
	on(c.glow, near)
	move(c.lake, CFrame.new(V.x, y + breathe, V.z) * UP)
	for i, s in c.swirls do
		local k = (unix / 50 + i / 2) % 1
		local w = 2 * math.min(r * (1 + 0.12 * k), 79)
		s.part.Size = Vector3.new(w, 0.1, w)
		s.decal.Transparency = 1 - math.sin(k * math.pi)
		move(s.part, CFrame.new(V.x, y + breathe + 0.32 + 0.05 * i, V.z) * CFrame.Angles(0, unix * 0.006 + i * 2.2, 0))
	end
	for i, q in c.ring do
		local a = i / #c.ring * 2 * math.pi + 0.5
		move(q.part, CFrame.new(V.x + math.cos(a) * r * 0.72, y + 7, V.z + math.sin(a) * r * 0.72))
		shine(q.light, if near then (0.9 + 1.5 * level) * flicker(unix, i) else 0)
	end
	move(c.crust, if flows then HIDDEN else CFrame.new(V.x, y + breathe + 0.22, V.z) * CFrame.Angles(0, unix * 0.02 % (2 * math.pi), 0) * UP)
	c.light.Range = 60
	c.light.Brightness = 1.2 + 2 * level
	for i, p in c.plates do
		-- (Drifting out from the middle and going under at the edge.)
		local k = (unix * (0.012 + 0.02 * level) + i * 0.618) % 1
		local a = i * 2.39996 + unix * 0.015
		local d = r * (0.18 + 0.76 * k)
		local down = math.max(0, k - 0.86) / 0.14 + math.max(0, 0.08 - k) / 0.08
		move(p, CFrame.new(V.x + math.cos(a) * d, y + 0.3 - down * 1.2 + 0.12 * math.sin(unix + i), V.z + math.sin(a) * d) * CFrame.Angles(0.03 * math.sin(unix * 0.7 + i), a + k * 2, 0.03 * math.cos(unix * 0.6 + i)))
	end
	-- The smoke: thicker, darker and faster by the day.
	move(c.vent, CFrame.new(V.x, y + 5, V.z))
	local blowing = st.phase == "on"
	local thick = if blowing then 0.4 else 0.35 + 0.65 * level
	on(c.smoke, not blowing, (if low then 1.6 else 3.2) * (0.6 + 1.9 * level))
	local shade = math.floor(level * 20 + 0.5) / 20
	if c.vent:GetAttribute("Shade") ~= shade then
		c.vent:SetAttribute("Shade", shade)
		c.smoke.Color = ColorSequence.new(c3("#d9d6d2"):Lerp(c3("#5b4d49"), shade), c3("#a9a6a3"):Lerp(c3("#4a4341"), shade))
		c.smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.72 - 0.42 * thick), NumberSequenceKeypoint.new(0.6, 0.84 - 0.34 * thick), NumberSequenceKeypoint.new(1, 1) })
		c.smoke.Size = NumberSequence.new(24 + 14 * shade, 90 + 80 * shade)
		c.smoke.Speed = NumberRange.new(7 + 9 * shade, 11 + 14 * shade)
	end
	-- The fountain: hardest as each wave's let go.
	local force = 0
	local waking = blowing or (st.phase == "warn" and st.t > -WELLS)
	if waking then
		force = if blowing then 0.35 else 0
		for _, w in Eruption.WAVES do
			local since = st.t - w
			if since >= -WELLS and since < 26 then
				force = math.max(force, if since < 0 then 0.3 + 0.7 * (1 + since / WELLS) ^ 2 else 1 - math.max(0, since - 9) / 17 * 0.65)
			end
		end
		force *= math.clamp((Eruption.OVER - 25 - st.t) / 20, 0, 1)
	end
	local many = if low then 0.45 else 1
	on(c.jet, force > 0.02, 70 * force * many)
	on(c.sparks, force > 0.02, 60 * force * many)
	on(c.ash, blowing and st.t < Eruption.OVER - 20, (2.4 + 3.2 * force) * many)
	-- Glowing bombs thrown clear, one after another.
	for i, b in c.bombs do
		local T = 5.2
		local n = (unix + i * T / #c.bombs) // T
		local t = (unix + i * T / #c.bombs) % T
		local a = hash(n, i) * 6.283
		local out, up = 18 + 24 * hash(n, i + 50), 62 + 40 * hash(n, i + 90)
		local by = y + up * t - 0.5 * 34 * t * t
		local bx, bz = V.x + math.cos(a) * out * t, V.z + math.sin(a) * out * t
		local flying = force > 0.3 and t > 0.05 and by > 214 - math.max(0, out * t - 90) * 0.8
		if flying then
			local cf = CFrame.new(bx, by, bz) * CFrame.Angles(t * 3 + i, t * 2, 0)
			move(b, cf)
			for _, k in c.knobs[i] do
				move(k.part, cf * k.at)
			end
		else
			move(b, HIDDEN)
			for _, k in c.knobs[i] do
				move(k.part, HIDDEN)
			end
		end
		on(c.tails[i], flying)
		on(b:FindFirstChild("Fire") :: ParticleEmitter, flying)
	end
	-- The lake welling up over the rim while the cars count down (they're looking back at it: client/Eruption),
	-- down to the road as the wave's let go, and pouring on while it runs.
	local pour, since, over = 0, 0, 0
	if waking then
		since = st.t - Eruption.WAVES[1]
		for _, w in Eruption.WAVES do
			if st.t >= w - WELLS then
				since = st.t - w
			end
		end
		-- (Up over the rim early, then slowly down to the road.)
		over = math.clamp((since + WELLS) / (WELLS + 1.3), 0, 1) ^ 0.6 * (SPILL + 1)
		pour = math.clamp((since + WELLS) / 1.2, 0, 1) * (1 - math.clamp((since - Eruption.REACH) / 14, 0, 1))
	end
	local along = (spillTo - spillFrom) * Vector3.new(1, 0, 1) / SPILL
	if flows and waking and not c.over then
		-- Running over the rim: a stretch to each slab, turned with the slope either side of it.
		local points, d, was = {}, 0, nil :: Vector3?
		for i = 0, SPILL do
			local function spot(k: number): Vector3
				return Vector3.new(spillFrom.X, crest[k] + 1.35, spillFrom.Z) + along * k
			end
			local p = spot(i)
			if was then
				d += (p - was).Magnitude
			end
			was = p
			table.insert(points, { d = d, cf = CFrame.lookAt(p, p + spot(math.min(SPILL, i + 1)) - spot(math.max(0, i - 1))) * CFrame.Angles(0, 0, bank[i]) })
		end
		local base = part("LavaOver", "Block", Vector3.one, HOT, Enum.Material.SmoothPlastic, 1)
		base.CFrame = CFrame.new(V.x, Show.FULL, V.z)
		at[base] = base.CFrame
		c.base, c.over = base, LavaFlow.ribbon(points, 23, base, 24)
	end
	if c.over then
		for i = 1, SPILL do
			LavaFlow.show(c.over, i, math.clamp(over - i, 0, 1) * pour > 0.5)
		end
		LavaFlow.run(c.over, 6 * math.clamp(unix - (c.at or unix), 0, 0.2), spillTo, 24)
		c.at = unix
		move(c.base :: BasePart, CFrame.new(V.x, Show.FULL - 4 * (1 - pour) + 0.15 * math.sin(unix * 2.1), V.z))
	end
	for i, q in c.spill do
		local up = math.clamp(over - i, 0, 1) * pour
		if up <= 0.02 then
			move(q.hot, HIDDEN)
			for _, l in q.skins do
				move(l, HIDDEN)
			end
			for _, l in q.lumps do
				move(l, HIDDEN)
			end
			continue
		end
		local a = Vector3.new(spillFrom.X, crest[i - 1], spillFrom.Z) + along * (i - 1)
		local b = Vector3.new(spillFrom.X, crest[i], spillFrom.Z) + along * i
		local long = (b - a).Magnitude + 2.6
		if math.abs(q.hot.Size.Z - long) > 0.2 then
			q.hot.Size = Vector3.new(17, 3, long)
			for k, l in q.skins do
				-- (Deep enough to meet the ground where it falls away at the sides.)
				l.Size = Vector3.new(l.Size.X, 7.4, long * (1.05 + 0.4 * hash(i, k + 104)))
			end
		end
		local roll = 0.35 * math.sin(unix * 2.1 - i * 1.2)
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, 0, (bank[i - 1] + bank[i]) / 2) * CFrame.new(0, -1.5 - 3 * (1 - up) + roll, 0)
		-- (The one at its front noses down into the ground, or it'd reach out over the slope.)
		local tip = math.clamp(i + 1.6 - over, 0, 1)
		if i < SPILL and tip > 0 then
			cf *= CFrame.new(0, -1.3 * tip, 0) * CFrame.Angles(-0.42 * tip, 0, 0)
		end
		move(q.hot, cf)
		for k, l in q.skins do
			local n = #q.skins
			local slide = math.sin(unix * (1.1 + 0.5 * hash(i, k + 108)) - i * 0.9 + k * 2.1)
			move(l, cf * CFrame.new(((k - 0.5) / n - 0.5) * 21 + (hash(i, k + 112) - 0.5) * 3, (if flows then -3.3 else -2.05) + (if flows then 0.25 else 0.5) * hash(i, k + 116) + (if flows then 0 else 0.35) * slide, slide * 0.8) * (if flows
				-- (Under the flowing skin, no corner of it up through that.)
				then CFrame.identity
				else CFrame.Angles((hash(i, k + 120) - 0.5) * 0.16, (hash(i, k + 124) - 0.5) * 0.5, (hash(i, k + 128) - 0.5) * 0.3)))
		end
		for k, l in q.lumps do
			local side = if k % 2 == 0 then 1 else -1
			local at = cf * CFrame.new(side * (10 + 2 * hash(i, k + 70)), -0.5 + 0.5 * hash(i, k + 75), (hash(i, k + 80) - 0.5) * 7) * CFrame.Angles(0, hash(i, k) * 3, 0)
			-- (Sat on the ground, which falls away either side of the rim: never on air.)
			local g = q.ground[k]
			if not g then
				g = if i == SPILL then math.huge else Island.sample(at.X, at.Z).h
				q.ground[k] = g
			end
			local sit = g + l.Size.Y * 0.22 - 3 * (1 - up)
			move(l, if at.Y > sit then at - Vector3.new(0, at.Y - sit, 0) else at)
		end
	end
	local _ = near
end

-- ---- The lava on the road --------------------------------------------------------------------------------------------

type Seg = { d: number, cf: CFrame, hot: BasePart, skin: BasePart?, lumps: { BasePart }, rests: { CFrame }, tints: { Color3 }, was: number }
local segs: { Seg } = {}
local head: { { part: BasePart, u: number, phase: number, r: number, size: number } } = {}
local floes: { BasePart } = {}
local front: BasePart? = nil
local frontFx: { [string]: ParticleEmitter } = {}
local stream: any, bed: BasePart? = nil, nil -- the running surface, and what it's hung on
local glows: { { part: BasePart, light: PointLight } } = {}
local glowAt: number? = nil -- how far down the road the lights are, following you
local lastUnix: number? = nil
-- The top of the lava at d, looking down the road.
local function surface(d: number): CFrame
	local x, y, z, dx, dz = Eruption.at(d)
	local _, ya = Eruption.at(d - 4)
	local _, yb = Eruption.at(d + 4)
	return CFrame.lookAt(Vector3.new(x, y + 1.22, z), Vector3.new(x + dx, y + 1.22 + (yb - ya) / 8, z + dz))
end
local LONG = 7.5 -- studs of road a segment covers
local WIDE = HALF * 2 + 2.6

local function buildLava()
	local d = Eruption.LIP
	local i = 0
	while d < Eruption.FINISH do
		i += 1
		local mid = d + LONG / 2
		local x, y, z, dx, dz = Eruption.at(mid)
		local _, ya = Eruption.at(d)
		local _, yb = Eruption.at(d + LONG)
		local ax, _, az = Eruption.at(d)
		local bx, _, bz = Eruption.at(d + LONG)
		-- (Long enough to close up round the outside of a bend.)
		local turn = math.abs(math.atan2(bz - az, bx - ax) - math.atan2(dz, dx))
		local _, _, _, tx, tz = Eruption.at(d + LONG)
		local _, _, _, sx, sz = Eruption.at(d)
		local bend = math.acos(math.clamp(tx * sx + tz * sz, -1, 1))
		local long = LONG + 1.2 + bend * (HALF + 2)
		local cf = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x + dx, y + (yb - ya) / LONG, z + dz)) * CFrame.new(0, (i % 2) * 0.02, 0)
		local h1, h2 = hash(i, 11), hash(i, 12)
		-- (On a phone the fire under it is left out and its skin is all there is: plain Neon there was a flat
		-- orange road.)
		-- (Nor under the running lava, which covers it.)
		local plain = low or flows
		local hot = part("LavaRoad", "Block", Vector3.new(WIDE + h1, 1.5, long), if plain then CRUST else ORANGE, if plain then Enum.Material.CrackedLava else Enum.Material.Neon)
		if i % 4 == 2 then
			hot_(hot)
		end
		-- (Solid: a see-through one lies double where two stretches lap, a dark stripe across the road.)
		local skin = if plain then nil else part("LavaSkin", "Block", Vector3.new(WIDE + h1 + 0.4, 1.5, long), CRUST, Enum.Material.CrackedLava)
		local lumps, rests = {}, {}
		do
			-- (Swells of it over the seam to the next stretch, each its own size and turn: laid edge to edge,
			-- the stretches showed as planks across the road.)
			for k = if low then i % 3 else 0, if flows then -1 elseif low then i % 3 else 2 do
				local z = hash(i, 90 + k)
				table.insert(lumps, part("LavaSwell", "Egg", Vector3.new(8 + 3 * z, 1.5 + 0.5 * hash(i, 93 + k), 5 + 2.5 * hash(i, 96 + k)), if k == (if low then i // 3 % 3 else i % 6) then HOT else CRUST, Enum.Material.CrackedLava))
				table.insert(rests, CFrame.new((k - 1) * WIDE * 0.31 + (z - 0.5) * 2, 0.35, -LONG / 2 + (hash(i, 99 + k) - 0.5) * 2.4) * CFrame.Angles(0, (z - 0.5) * 1.2, 0))
			end
			for _, side in { -1, 1 } do
				if hash(i, 13 + side) < (if low then 0.3 else 0.8) then
					local s = 4 + 3.5 * hash(i, 15 + side)
					-- (Beside running lava the banks have set: black rock, a hot one only here and there.)
					local stone = (i + side) % 3 == 0 or (flows and (i + side) % 7 ~= 1)
					table.insert(lumps, part("LavaBank", "Egg", Vector3.new(s, 2 + 1.4 * h2, s * 1.5), if stone then STONE[i % 3 + 1] else CRUST, if stone then Enum.Material.Basalt else Enum.Material.CrackedLava))
					table.insert(rests, CFrame.new(side * (WIDE / 2 - 0.2 + h1), 0.1, (h2 - 0.5) * 5) * CFrame.Angles(0, (h1 - 0.5) * 0.8, 0))
				end
			end
		end
		for _, p in lumps do
			p.CastShadow = not low and p.Name == "LavaBank"
		end
		local tints = {}
		for k, p in lumps do
			tints[k] = p.Color
		end
		table.insert(segs, { d = mid, cf = cf, hot = hot, skin = skin, lumps = lumps, rests = rests, tints = tints, was = -1 })
		d += LONG
		local _ = turn
	end
	if flows then
		-- The running surface: a point every other stretch, and the end.
		local points = {}
		local p = Eruption.LIP
		while true do
			local d = math.min(p, Eruption.FINISH)
			table.insert(points, { d = d, cf = surface(d) })
			if p >= Eruption.FINISH - 4 then
				break
			end
			p += LONG * 2
		end
		local base = part("LavaRun", "Block", Vector3.one, HOT, Enum.Material.SmoothPlastic, 1)
		base.CFrame = CFrame.new(V.x, 0, V.z)
		at[base] = base.CFrame
		bed, stream = base, LavaFlow.ribbon(points, WIDE + 1.4, base)
	end
	for k = 1, if low then 2 else 5 do
		local q, l = unseenLight("LavaGlow", 44)
		glows[k] = { part = q, light = l }
	end
	-- The rolling front: melt and crust tumbling over and over.
	for k = 1, if low then 12 else 26 do
		local hotOne = if flows then k % 2 == 1 else k % 3 ~= 0
		local s = 4.2 + 2.6 * hash(k, 21)
		local p = part("LavaFront", if flows then "Egg" else "Block", if flows then Vector3.new(s * 1.6, s * 1.1, s * 1.25) else Vector3.new(s * 1.25, s * 0.85, s), if hotOne then (if k % 4 < 2 then HOT else CRUST) else STONE[k % 3 + 1], if not hotOne then Enum.Material.Basalt else Enum.Material.CrackedLava)
		table.insert(head, { part = p, u = (hash(k, 22) - 0.5) * (WIDE - 1), phase = hash(k, 23), r = 3.1 + 2.4 * hash(k, 24), size = s })
	end
	for k = 1, if low then 10 else 28 do
		local s = 2.4 + 3.4 * hash(k, 25)
		floes[k] = part("LavaFloe", "Egg", Vector3.new(s * 1.5, 1.1, s * 1.1), STONE[k % 3 + 1], Enum.Material.Basalt)
	end
	local f = part("LavaBreath", "Block", Vector3.new(WIDE, 1, 4), HOT, Enum.Material.SmoothPlastic, 1)
	front = f
	hot_(f)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = c3("#ff7a2f"), 46, 3, false
	l.Parent = f
	local m = if low then 0.5 else 1
	frontFx.embers = emitter(f, "Embers", { texture = "sparkles", from = "#ffd76a", to = "#ff4a10", light = 1, size = { 0.9, 0.2 }, clear = { 0, 0.15 }, life = { 1, 2.1 }, rate = 46 * m, speed = { 9, 24 }, spread = 40, pull = Vector3.new(0, 4, 0), turn = 90 })
	frontFx.smoke = emitter(f, "Smoke", { texture = "smoke", from = "#8a5a44", to = "#4b4341", light = 0.1, size = { 7, 22 }, clear = { 0.45, 0.7 }, life = { 2.2, 3.6 }, rate = 13 * m, speed = { 8, 15 }, spread = 18, turn = 30 })
	frontFx.flames = emitter(f, "Flames", { texture = "fire", from = "#ffcf6a", to = "#ff4a10", light = 0.9, size = { 5, 1.5 }, clear = { 0.25, 0.5 }, life = { 0.5, 0.95 }, rate = 22 * m, speed = { 6, 13 }, spread = 16, turn = 40 })
end

-- What's running: which wave, how long since it was let go (nil: none on the road).
function Show.running(st: any): number?
	if st.phase ~= "on" then
		return nil
	end
	local t: number? = nil
	for _, w in Eruption.WAVES do
		if st.t >= w and st.t < w + Eruption.CLEAR then
			t = st.t - w
		end
	end
	return t
end

local function stepLava(unix: number, t: number?, eye: Vector3)
	local reached = if t then Eruption.front(t) else -math.huge
	local heat = if t then Eruption.heat(t) else 0
	for i, s in segs do
		-- (0: not there; up to 1 as it wells up behind the front.)
		local up = if t and heat > 0 then math.clamp((reached - s.d + 2) / 16, 0, 1) else 0
		if up <= 0 then
			if s.was ~= 0 then
				s.was = 0
				move(s.hot, HIDDEN)
				if s.skin then
					move(s.skin, HIDDEN)
				end
				for _, p in s.lumps do
					move(p, HIDDEN)
				end
			end
			continue
		end
		local far = (s.cf.Position - eye).Magnitude
		-- (Rolling, near enough to see it; still from afar, and when cold.)
		local roll = if not flows and far < (if low then 140 else 420) and heat > 0.5 then math.sin(unix * 1.7 + i * 0.3) * 0.22 else 0
		local lift = -1.7 + 1.9 * (1 - (1 - up) ^ 2) + roll - 1.9 * (1 - math.min(1, heat * 1.6))
		local cf = s.cf * CFrame.new(0, lift, 0)
		move(s.hot, cf)
		if s.skin then
			move(s.skin, cf * CFrame.new(0, 0.2, 0))
		end
		for k, p in s.lumps do
			move(p, cf * s.rests[k])
		end
		-- Its colour: bright behind the front, then orange, red as it cools, black.
		local age = math.clamp((reached - s.d) / 260, 0, 1)
		local tone = math.floor((age + (1 - heat) * 3) * 10) / 10
		if s.was ~= tone + 1 then
			s.was = tone + 1
			s.hot.Color = if tone <= 0.3 then WHITE_HOT:Lerp(HOT, tone / 0.3) elseif tone <= 1 then HOT:Lerp(ORANGE, (tone - 0.3) / 0.7) elseif tone < 2.4 then ORANGE:Lerp(RED, (tone - 1) / 1.4) else RED:Lerp(DEAD, math.min(1, (tone - 2.4) / 1.2))
			-- (The skin stays solid, its colour alone cooling: see-through, it lay double where two stretches
			-- lap, a dark stripe across the road at every one.)
			local cold = math.clamp((tone - 1) / 2, 0, 1)
			local warm = if tone <= 1 then HOT:Lerp(CRUST, math.max(0, tone)) else CRUST:Lerp(DEAD, cold)
			if s.skin then
				s.skin.Color = warm
			elseif low or flows then
				s.hot.Color = warm
			end
			for k, p in s.lumps do
				p.Color = s.tints[k]:Lerp(DEAD, cold)
			end
		end
	end
	local dt = math.clamp(unix - (lastUnix or unix), 0, 0.2)
	lastUnix = unix
	if stream then
		for i, p in stream.points do
			local q = stream.points[i + 1]
			if not q then
				break
			end
			local yes = t ~= nil and heat > 0.05 and reached > p.d + 1
			if yes and reached < q.d then
				LavaFlow.grow(stream, i, reached, surface(reached))
			else
				LavaFlow.grow(stream, i, nil)
			end
			LavaFlow.show(stream, i, yes)
			if yes then
				local tone = math.clamp((reached - p.d) / 260, 0, 1) + (1 - heat) * 3
				LavaFlow.cool(stream, i, math.clamp((tone - 1) / 2, 0, 1))
			end
		end
		-- (Thick and heavy: far slower than the front that rolls over the top of it, slower still once it's
		-- down, and still once it's black.)
		local down = if t then math.clamp((t - Eruption.REACH) / 4, 0, 1) else 1
		local pace = (6 - 3 * down) * heat ^ 2
		LavaFlow.run(stream, pace * dt, eye)
		move(bed :: BasePart, CFrame.new(V.x, -1.9 * (1 - math.min(1, heat * 1.6)), V.z))
	end
	-- Its light, on the stretch of it nearest you: the rock, the rail, your car.
	local near, best = nil, 130
	if t and heat > 0.05 then
		for _, s in segs do
			if s.d < reached - 4 then
				local far = (s.cf.Position - eye).Magnitude
				if far < best then
					near, best = s.d, far
				end
			end
		end
	end
	if near then
		-- (Sliding along with you; straight there if it's another leg of the road.)
		glowAt = if glowAt and math.abs(glowAt - near) < 60 then glowAt + (near - glowAt) * (1 - math.exp(-5 * dt)) else near
	end
	for k, g in glows do
		local d = (glowAt or 0) + (k - (#glows + 1) / 2) * 34
		if near and d > Eruption.LIP and d < reached - 2 then
			local age = math.clamp((reached - d) / 260, 0, 1)
			move(g.part, surface(d) * CFrame.new(0, 5, 0))
			shine(g.light, (1.9 - 0.7 * age) * heat * flicker(unix, k) * math.clamp((130 - best) / 40, 0, 1))
		else
			shine(g.light, 0)
		end
	end
	-- The front.
	local f = front :: BasePart
	local rolling = t ~= nil and t > Eruption.HOLD and reached < Eruption.FINISH - 0.5
	local settle = if t then 1 - math.clamp((t - Eruption.REACH) / 5, 0, 1) else 0
	local shown = t ~= nil and t > Eruption.HOLD and settle > 0
	local x, y, z, dx, dz = Eruption.at(math.max(reached, Eruption.LIP))
	local _, y2 = Eruption.at(math.max(reached, Eruption.LIP) + 4)
	local base = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x + dx, y + (y2 - y) / 4, z + dz))
	for _, h in head do
		if not shown then
			move(h.part, HIDDEN)
			continue
		end
		-- Up out of the back, over the top, down the face and under.
		local a = (h.phase + (if t then t else 0) * 0.62) % 1 * math.pi * 1.25
		local r = h.r * (0.35 + 0.65 * settle)
		local edge = 1 - 0.45 * (math.abs(h.u) / (WIDE / 2)) ^ 2
		move(h.part, base * CFrame.new(h.u, math.sin(a) * r * edge - 0.6, math.cos(a) * r * 1.5 + 3.4) * CFrame.Angles(-a * 1.3, h.phase * 6, 0))
	end
	if shown then
		move(f, base * CFrame.new(0, 2.6, 1))
	end
	local close = (base.Position - eye).Magnitude < 700
	on(frontFx.embers, rolling and close)
	on(frontFx.smoke, rolling and close)
	on(frontFx.flames, rolling and close)
	local l = f:FindFirstChildOfClass("PointLight")
	if l then
		l.Enabled = shown
	end
	-- Plates of crust carried down on it.
	for k, p in floes do
		local span = 300
		local s = if t then (k / #floes * span + t * 21) % span else 0
		local d = reached - 8 - (span - s)
		if t and heat > 0.6 and rolling and d > Eruption.LIP + 4 then
			local px, py, pz, ex, ez = Eruption.at(d)
			local u = (hash(k, 26) - 0.5) * (WIDE - 5) + math.sin(t * 0.7 + k) * 0.8
			move(p, CFrame.lookAt(Vector3.new(px - ez * u, py + 0.95 + 0.2 * math.sin(unix * 1.7 + k), pz + ex * u), Vector3.new(px - ez * u + ex, py + 0.86, pz + ex * u + ez)) * CFrame.Angles(0.06 * math.sin(t + k), k + t * 0.2, 0))
		else
			move(p, HIDDEN)
		end
	end
end

-- ---- The old flows past the bends ---------------------------------------------------------------------------------------

type Tongue = { flow: any?, c: any, hot: { BasePart }, crust: { BasePart }, lamp: { BasePart }, fx: ParticleEmitter, was: string }
local tongues: { Tongue } = {}
local function buildTongues()
	for _, c in Eruption.CHUTES do
		local hot, crust = {}, {}
		for i = 1, EK.TONGUE do
			local x, y, z, ry, rx, len = EK.slab(c, i, 0)
			local cf = CFrame.new(x, y, z) * CFrame.Angles(0, ry, 0) * CFrame.Angles(rx, 0, EK.lean(c, i))
			local h = part("FlowFire", "Block", Vector3.new(Eruption.CHUTE_HALF * 2 - 0.6, 0.6, len + 0.4), HOT, Enum.Material.Neon)
			local k = part("FlowSkin", "Block", Vector3.new(Eruption.CHUTE_HALF * 2 - 0.4, 0.6, len + 0.4), CRUST, Enum.Material.CrackedLava, 0.35)
			h:SetAttribute("Rest", cf * CFrame.new(0, 0.35, 0))
			k:SetAttribute("Rest", cf * CFrame.new(0, 0.5, 0))
			hot[i], crust[i] = h, k
		end
		local flow = nil
		if flows then
			-- Down the top of it: a point at each slab's end, between the two that meet there.
			local points, d = {}, 0
			for i = 0, EK.TONGUE do
				local a = (hot[math.max(1, i)]:GetAttribute("Rest") :: CFrame)
				local b = (hot[math.min(EK.TONGUE, i + 1)]:GetAttribute("Rest") :: CFrame)
				local long = hot[math.max(1, i)].Size.Z - 0.4
				local p = if i == 0 then (b * CFrame.new(0, 0.62, -long / 2)).Position else (a * CFrame.new(0, 0.62, long / 2)).Position
				local look, up = (-a.LookVector - b.LookVector).Unit, (a.UpVector + b.UpVector).Unit
				table.insert(points, { d = d, cf = CFrame.lookAt(p, p + look, up) })
				d += long
			end
			local base = part("FlowRun", "Block", Vector3.one, HOT, Enum.Material.SmoothPlastic, 1)
			base.CFrame = CFrame.new(V.x, 0, V.z)
			at[base] = base.CFrame
			flow = LavaFlow.ribbon(points, Eruption.CHUTE_HALF * 2 + 0.4, base, 24)
		end
		-- The light at its head, two lamps on a board: one lit at a time.
		local f = EK.chuteFrame(c)
		local lu, ly, lv = EK.light(c)
		local x, z = EK.world(f, lu, lv)
		local _, _, _, dx, dz = Eruption.at(c.d)
		local face = CFrame.lookAt(Vector3.new(x, ly + 7.4, z), Vector3.new(x - dx, ly + 7.4, z - dz))
		local lamp = {}
		local back = part("FlowBoard", "Block", Vector3.new(2.6, 4.6, 0.5), c3("#17191b"), Enum.Material.Metal)
		move(back, face)
		for i, y in { 1.05, -1.05 } do
			local l = part("FlowLamp", "Cylinder", Vector3.new(0.3, 1.7, 1.7), c3("#3a1512"), Enum.Material.SmoothPlastic)
			move(l, face * CFrame.new(0, y, -0.32) * CFrame.Angles(0, math.pi / 2, 0))
			lamp[i] = l
		end
		local mid = part("FlowBreath", "Block", Vector3.new(16, 1, 16), HOT, Enum.Material.SmoothPlastic, 1)
		move(mid, CFrame.new(f.x, f.y + 1, f.z))
		local fx = emitter(mid, "Embers", { texture = "sparkles", from = "#ffd76a", to = "#ff4a10", light = 1, size = { 0.8, 0.2 }, clear = { 0, 0.15 }, life = { 1, 1.8 }, rate = 16, speed = { 6, 14 }, spread = 35, pull = Vector3.new(0, 3, 0), turn = 90 })
		table.insert(tongues, { flow = flow, c = c, hot = hot, crust = crust, lamp = lamp, fx = fx, was = "" })
	end
end
local BLACK = c3("#33211c")
local tonguesAt: number? = nil
local function stepTongues(unix: number, t: number?, eye: Vector3)
	local step = math.clamp(unix - (tonguesAt or unix), 0, 0.2)
	tonguesAt = unix
	for _, g in tongues do
		local state, left = "old", 0
		if t then
			state, left = Eruption.chute(g.c, t)
		end
		for i = 1, EK.TONGUE do
			local h, k = g.hot[i], g.crust[i]
			-- (Fire runs down it from the top as the wave starts; it sinks away once the lava's cold.)
			local run = if t then math.clamp(t * 2.2 - i * 0.7, 0, 1) * math.clamp(Eruption.heat(t) * 2, 0, 1) else 0
			if g.flow then
				LavaFlow.show(g.flow, i, state == "fire" and run > 0.95)
			end
			if run <= 0 then
				move(h, HIDDEN)
				move(k, HIDDEN)
				continue
			end
			local wave = math.sin(unix * 2.4 - i * 1.1)
			-- (Well under the running lava over it: their ends stood up through it at every joint.)
			local under = if g.flow and state == "fire" then 1 else 0
			move(h, (h:GetAttribute("Rest") :: CFrame) * CFrame.new(0, -0.7 * (1 - run) - under + (if state == "fire" then 0.08 * wave else 0), 0))
			move(k, (k:GetAttribute("Rest") :: CFrame) * CFrame.new(0, -0.7 * (1 - run) - under + (if state == "fire" then 0.1 * wave else 0), 0))
			if state == "crust" then
				-- Black, with fire in its cracks; glowing through again as its time runs out.
				local go = math.clamp((0.4 - left) / 0.4, 0, 1)
				local beat = go * (0.6 + 0.4 * math.sin(unix * 9))
				k.Color = BLACK:Lerp(CRUST, beat)
				k.Transparency = 0.04 + 0.2 * beat
			else
				k.Color = CRUST:Lerp(ORANGE, 0.25 + 0.25 * wave)
				k.Transparency = 0.4
			end
		end
		if g.flow and g.was ~= "" then
			LavaFlow.run(g.flow, 5 * step, eye, 24)
		end
		on(g.fx, state == "fire")
		if g.was ~= state then
			g.was = state
			local red, green = g.lamp[1], g.lamp[2]
			red.Material = if state == "fire" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			red.Color = c3(if state == "fire" then "#ff3b2f" else "#3a1512")
			green.Material = if state ~= "fire" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			green.Color = c3(if state ~= "fire" then "#49e06a" else "#12301a")
		end
	end
end

-- ---- The rocks --------------------------------------------------------------------------------------------------------------

type Stone = { parts: { BasePart }, rests: { CFrame }, shade: BasePart, tail: ParticleEmitter, dust: ParticleEmitter, hit: number? }
local stones: { Stone } = {}
local ROCKS = 14
local function buildRocks()
	for n = 1, ROCKS do
		local parts, rests = {}, {}
		for k = 1, if low then 2 else 4 do
			local s = if k == 1 then 1 else 0.55 + 0.2 * hash(n, k)
			local core = k == 2
			parts[k] = part("LavaBoulder", "Egg", Vector3.new(1.5, 1.25, 1.4) * s * (if core then 1.62 else 1), if core then ORANGE else STONE[(n + k) % 3 + 1], if core then Enum.Material.CrackedLava else Enum.Material.Basalt)
			rests[k] = CFrame.new((hash(n, k + 5) - 0.5) * (k - 1) * 0.5, (hash(n, k + 9) - 0.4) * (k - 1) * 0.4, (hash(n, k + 13) - 0.5) * (k - 1) * 0.5) * CFrame.Angles(hash(n, k + 17) * 3, hash(n, k + 21) * 3, hash(n, k + 25) * 3)
		end
		local shade = part("RockShadow", "Cylinder", Vector3.new(0.08, 6, 6), c3("#0a0605"), Enum.Material.SmoothPlastic, 0.5)
		local tail = emitter(parts[1], "Tail", { texture = "smoke", from = "#ff8a35", to = "#4a3b38", light = 0.4, size = { 3.6, 9 }, clear = { 0.2, 0.6 }, life = { 0.6, 1.1 }, rate = 34, speed = { 0, 2 }, spread = 180, turn = 40 })
		local dust = emitter(shade, "Dust", { texture = "smoke", from = "#8a7466", to = "#5a4d47", light = 0, size = { 3, 12 }, clear = { 0.35, 0.65 }, life = { 0.8, 1.4 }, rate = 0, speed = { 10, 20 }, spread = 80, drag = 2.5, turn = 60 })
		dust.EmissionDirection = Enum.NormalId.Right
		stones[n] = { parts = parts, rests = rests, shade = shade, tail = tail, dust = dust, hit = nil }
	end
end
-- landed(x, y, z, r): called as each comes down.
Show.landed = nil :: ((Vector3, number) -> ())?
local function stepRocks(go: number?, t: number?)
	local used = 0
	if go and t then
		for i, q in Eruption.rocks(go) do
			local how, k = Eruption.rock(q, t)
			if how and used < ROCKS then
				used += 1
				-- (Its own stone all the way down: by its place in the list.)
				local s = stones[(i - 1) % ROCKS + 1]
				local x, y, z = Eruption.beside(q.d, q.u)
				local _, _, _, dx, dz = Eruption.at(q.d)
				local _, y2 = Eruption.at(q.d + 4)
				local road = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x + dx, y + (y2 - y) / 4, z + dz))
				local high = if how == "falling" then (1 - k) * 150 + (1 - k) ^ 2 * 30 else 0
				local c = road * CFrame.new(0, high + q.r * 0.42, -high * 0.22) * CFrame.Angles(q.spin + (1 - k) * 5, q.spin * 2, (1 - k) * 4)
				for n, p in s.parts do
					local w = q.r * (if n == 1 then 1.75 elseif n == 2 then 1.7 else 1.2)
					if math.abs(p.Size.X - w) > 0.05 then
						p.Size = Vector3.new(w, w * 0.84, w * 0.93)
					end
					move(p, c * CFrame.new(s.rests[n].Position * q.r) * s.rests[n].Rotation)
				end
				grown(s.shade, q.r * 2.3 * (0.35 + 0.65 * k))
				s.shade.Transparency = if how == "falling" then 0.86 - 0.44 * k else 0.42
				move(s.shade, road * CFrame.new(0, 0.12, 0) * UP)
				on(s.tail, how == "falling")
				if how == "down" and s.hit ~= q.t + go then
					s.hit = q.t + go
					if t - q.t < 0.5 then
						s.dust:Emit(if low then 7 else 16)
						if Show.landed then
							Show.landed(Vector3.new(x, y, z), q.r)
						end
					end
				end
				s.shade:SetAttribute("Used", i)
			end
		end
	end
	for n, s in stones do
		local i = s.shade:GetAttribute("Used") :: number?
		local keep = false
		if i and go and t then
			local q = Eruption.rocks(go)[i]
			keep = q ~= nil and (i - 1) % ROCKS + 1 == n and Eruption.rock(q, t) ~= nil
		end
		if not keep and at[s.shade] ~= HIDDEN then
			for _, p in s.parts do
				move(p, HIDDEN)
			end
			move(s.shade, HIDDEN)
			on(s.tail, false)
			s.shade:SetAttribute("Used", nil)
		end
	end
end

-- ---- The start gate's lamps -----------------------------------------------------------------------------------------------------

local lamps: { BasePart } = {}
local function buildLamps()
	local f = EK.road(EK.GATE_D)
	local base = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0)
	for i, u in EK.LAMPS do
		local l = part("StartLamp", "Cylinder", Vector3.new(0.2, 1.2, 1.2), c3("#3a1512"), Enum.Material.SmoothPlastic)
		move(l, base * CFrame.new(u, EK.BEAM - 2.4, -1.5) * CFrame.Angles(0, math.pi / 2, 0))
		lamps[i] = l
	end
end
local function stepLamps(unix: number)
	local go = Eruption.nextWave(unix)
	local since = math.huge
	local st = Eruption.state(unix)
	if st.phase == "on" then
		for _, w in Eruption.WAVES do
			if st.t >= w then
				since = st.t - w
			end
		end
	end
	local left = st.go - unix
	for i, l in lamps do
		local c = "#3a1512"
		if since < 4 then
			c = "#49e06a"
		elseif left > 0 and left <= #lamps + 1 - i then
			c = "#ff3b2f"
		end
		if l:GetAttribute("Lit") ~= c then
			l:SetAttribute("Lit", c)
			l.Color = c3(c)
			l.Material = if c == "#3a1512" then Enum.Material.SmoothPlastic else Enum.Material.Neon
		end
	end
	local _ = go
end

-- ---- All of it ---------------------------------------------------------------------------------------------------------------------

local onRoad = false
function Show.build(parent: Instance): Folder
	low = Detail.low()
	flows = LavaFlow.ready()
	local f = Instance.new("Folder")
	f.Name = "MountEmber"
	folder = f
	crater = buildCrater()
	buildLamps()
	buildTongues()
	f.Parent = parent
	return f
end

-- One frame at `unix`, seen from `eye`; near: they're on the island (from the mainland only the
-- mountain's smoke and fire).
function Show.step(unix: number, eye: Vector3, near: boolean)
	local c = crater
	if not c then
		return
	end
	if near then
		LavaFlow.load()
	end
	local st = Eruption.state(unix)
	-- (The lava's hundreds of parts: made the first time it's about to run.)
	if near and not onRoad and st.phase ~= "calm" then
		onRoad = true
		buildLava()
		buildRocks()
	end
	local level = if st.phase == "calm" then Eruption.level(unix) else 1
	stepCrater(c, unix, st, level, near)
	if near then
		local t = Show.running(st)
		if onRoad then
			stepLava(unix, t, eye)
			stepRocks(if t then unix - t else nil, t)
		end
		stepTongues(unix, t, eye)
		stepLamps(unix)
	end
	if #moves > 0 then
		workspace:BulkMoveTo(moves, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moves)
		table.clear(cfs)
	end
end

return Show
