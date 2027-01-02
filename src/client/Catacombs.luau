--!strict
-- The Catacombs on this player's screen (shared/Catacombs lays them out; shared/SideQuests cata1..4
-- are the quests; the server checks where players are and pays). Built on this client only:
--
--   - Old Silas at the Old Granite Quarry camp (a ❗ over him: walk up to start), and the shack in
--     the south-east woods (skull lanterns up to it from the road) with its chest (open once you've the rusty key), both only when near;
--   - the sealed gate at the sewer maze's far corner (shared/Sewer draws it): E opens it with the
--     Bone Key from the shack's chest, and down you go;
--   - the four levels, each a box of its own deep under the maze, built round the player a few
--     hundred parts a frame (the Bone Halls' maze only near you: it's big), with E prompts at each
--     level's way down and back up;
--   - the traps: cracked floors and slabs that shake and drop away, coffins swinging on chains,
--     spikes and fire jets on a beat (the server's clock, so everyone sees them alike), the
--     dungeon guard on his round, the lava; caught by any and the screen drops to black, putting
--     you back at the last checkpoint you reached (no dying: the ice cave's rule);
--   - the Dungeons' three levers and their portcullis, the Hellhound in the Hell Gate's vault;
--   - each level's own light (DayNight's indoor light), the place banner and the sewer's sounds.
--   Phones and low graphics leave out the extra detail (pieces marked fine).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cata = require(Shared:WaitForChild("Catacombs")) :: any
local Sewer = require(Shared:WaitForChild("Sewer")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Motion = require(script.Parent.Motion) :: any
local Ui = require(script.Parent.Ui) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Detail = require(script.Parent.Detail) :: any
local CheckpointWarp = require(script.Parent.CheckpointWarp) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local BoneMeshes = require(script.Parent.BoneMeshes) :: any
-- Uploaded pictures laid over pieces (Piece.tex: the stacked bone ends on the bone banks).
local TEXTURES: { [string]: any } = (function()
	local ok, cat = pcall(function()
		return require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
	end)
	return if ok and cat and cat.TEXTURES then cat.TEXTURES else {}
end)()

local Catacombs = {}

local BUDGET = 240 -- parts built a frame
Catacombs.INFERNO_VOLUME = 0.3 -- the Inferno's lava bed: soft, in the background (as the Hub's crowd)
local REACH1 = 84 -- the Bone Halls are built this far round you (the maze is big; fog hides past it)
local DROP1 = 40 -- and taken down this much further out
local GATE_NEAR = 160 -- the gate's prompt is made this near it, down in the sewer
local SHAKE, FALL, BACK = 1, 1.5, 4 -- a cracked floor: shakes, drops, comes back (seconds)

local player = Players.LocalPlayer

-- ---------------------------------------------------------------------------------------------
-- Pieces into parts.

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

-- Roblox's own particle pictures (no uploads needed).
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

-- Phones and low graphics (client/Detail.low, set at start): no dust motes (a hundred-odd emitters
-- in the Bone Halls, too small to see on a phone), no ember emitter beside each torch flame, and
-- the torches' light wavers 12 times a second instead of every frame (100+ lights in reach).
local lowFx = false
local FLICKER_LOW = 1 / 12

-- A torch's or brazier's flame: soft licks of fire and a few rising embers (no smoke clouds).
local function flame(part: BasePart, big: boolean)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Flame"
	e.Texture = FIRE
	e.Rate = if big then 14 else 12
	if part.Size.X > 3 then
		-- (A wide flame part, a pool's: flames licking up all over it, not from one point.)
		pcall(function()
			e.Shape = Enum.ParticleEmitterShape.Box
		end)
		e.Rate = math.floor(10 * part.Size.X * part.Size.Z / 8)
	end
	e.Lifetime = NumberRange.new(0.35, 0.6)
	e.Speed = NumberRange.new(1.5, 3)
	e.SpreadAngle = Vector2.new(8, 8)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	-- (Small flames are the torches': with no solid flame shape now, the licks make the fire.)
	local s = if big then 1.6 else 0.95
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.8), NumberSequenceKeypoint.new(0.3, s), NumberSequenceKeypoint.new(1, s * 0.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#ffd27a"), Color3.fromHex("#ff5a1a"))
	e.LightEmission = 0.8
	e.LightInfluence = 0
	e.Parent = part
	if lowFx then
		return -- (phones: the flame only, no second emitter of embers per torch)
	end
	local em = Instance.new("ParticleEmitter")
	em.Name = "Embers"
	em.Texture = SPARK
	em.Rate = if big then 3 else 1.2
	em.Lifetime = NumberRange.new(1.2, 2)
	em.Speed = NumberRange.new(2, 4)
	em.SpreadAngle = Vector2.new(25, 25)
	em.EmissionDirection = Enum.NormalId.Top
	em.Acceleration = Vector3.new(0, 1.5, 0)
	em.Size = NumberSequence.new(0.12)
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	em.Color = ColorSequence.new(Color3.fromHex("#ffb050"))
	em.LightEmission = 1
	em.LightInfluence = 0
	em.Parent = part
end

-- Woodsmoke from the shack's stovepipe: a tall grey column leaning off downwind, standing over the hill
-- between the shack and the road (about 190 studs). Five emitters, each starting where the one below
-- has got to: Roblox only runs an emitter while it's on screen, so one alone was still a smudge at the
-- roof when you first looked that way (Studio check, 2026-12-29); this way it's all there in seconds.
local function chimney(part: BasePart)
	local RISE, DRIFT = 10, Vector3.new(0.35, 0, 0.12) -- studs a second up; the wind's push
	local STEP, LEVELS = 3.8, 5 -- seconds of rise between two emitters
	local last = STEP * LEVELS + 1.4
	local function size(age: number): number
		return if age < 2 then 1.8 + age * 3.1 else 8 + (age - 2) * 1.75
	end
	for k = 0, LEVELS - 1 do
		local age = k * STEP
		local from = part
		local going = Vector3.new(0, RISE, 0) + DRIFT * age
		if k > 0 then
			from = Instance.new("Part")
			from.Name = "SmokeUp"
			from.Anchored = true
			from.CanCollide, from.CanQuery, from.CanTouch, from.CastShadow = false, false, false, false
			from.Transparency = 1
			from.Size = Vector3.new(size(age) * 0.4, 0.2, size(age) * 0.4)
			from.CFrame = CFrame.new(part.CFrame.Position + Vector3.new(0, RISE * age, 0) + DRIFT * (age * age / 2)) * CFrame.Angles(going.Z / RISE, 0, -going.X / RISE)
			from.Parent = part
		end
		local life = if k == LEVELS - 1 then last - age else STEP + 1.4
		local e = Instance.new("ParticleEmitter")
		e.Name = "Smoke"
		e.Texture = SMOKE
		e.Rate = if lowFx then 1.6 else 2.8
		e.Lifetime = NumberRange.new(life * 0.94, life)
		e.Speed = NumberRange.new(going.Magnitude * 0.95, going.Magnitude * 1.05)
		e.SpreadAngle = Vector2.new(2, 2)
		e.EmissionDirection = Enum.NormalId.Top
		e.Acceleration = DRIFT
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-9, 9)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size(age)), NumberSequenceKeypoint.new(0.4, size(age + life * 0.4)), NumberSequenceKeypoint.new(1, size(age + life)) })
		-- (Each fades in over the one below's last second, and the top one thins away.)
		local thick = 0.14 + k * 0.05
		local top = k == LEVELS - 1
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if k == 0 then 0.5 else 1),
			NumberSequenceKeypoint.new(if k == 0 then 0.08 else 0.25, thick),
			NumberSequenceKeypoint.new(if top then 0.6 else 0.75, if top then 0.72 else thick + 0.05),
			NumberSequenceKeypoint.new(1, 1),
		})
		-- (Dark: pale grey was lost against the snowy hills and the clouds; near-black looked like a house on fire up close. Studio checks, 2026-12-29.)
		local function shade(t: number): Color3
			return Color3.fromHex("#34353a"):Lerp(Color3.fromHex("#5a5b62"), math.clamp(t / last, 0, 1))
		end
		e.Color = ColorSequence.new(shade(age), shade(age + life))
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Parent = from
	end
end

-- Lava pouring down a fall: glowing licks of molten rock sliding down its face from the lip, so the
-- fall moves instead of standing as still strips (Studio check, 2026-12-21).
local function pour(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Pour"
	e.Texture = FIRE
	pcall(function()
		e.Shape = Enum.ParticleEmitterShape.Box
	end)
	e.Rate = if lowFx then 12 else 24
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Speed = NumberRange.new(15, 19)
	e.Lifetime = NumberRange.new(2.9, 3.2)
	e.SpreadAngle = Vector2.new(1, 1)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(0.5, 2.4), NumberSequenceKeypoint.new(1, 3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.3), NumberSequenceKeypoint.new(0.9, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#ffc062"), Color3.fromHex("#ff4a12"))
	e.LightEmission = 0.6
	e.LightInfluence = 0
	e.Parent = part
end

-- Water falling (the Depths' Sunken Temple, the flood's spouts): pale streaks dropping
-- from the part (the lip it pours over), `drop` studs down.
local function fall(part: BasePart, drop: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fall"
	e.Texture = SMOKE
	pcall(function()
		e.Shape = Enum.ParticleEmitterShape.Box
	end)
	e.Rate = if lowFx then 5 else 10
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Speed = NumberRange.new(9, 11)
	e.Lifetime = NumberRange.new(drop / 11, drop / 10)
	e.SpreadAngle = Vector2.new(2, 2)
	e.Rotation = NumberRange.new(0, 360)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.6), NumberSequenceKeypoint.new(0.85, 0.65), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#e4fbf6"))
	e.LightEmission = 0.15
	e.LightInfluence = 0.7
	e.Parent = part
end

-- A jet of fire (the Dungeons' grates, the Inferno's vents): flame filling the part's whole box,
-- roaring upward, embers thrown off the top. The box itself stays clear; client/Catacombs grows
-- and shrinks it with the jet's beat, and the flames go with it. (Kegan, 2026-12-21: they were
-- solid orange blobs.)
local function jetFire(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Flame"
	e.Texture = FIRE
	pcall(function()
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	end)
	local w = math.min(part.Size.X, part.Size.Z)
	local long = math.max(part.Size.X, part.Size.Z)
	e.Rate = math.floor((if lowFx then 28 else 60) * math.clamp(long / 3, 1, 3))
	e.Lifetime = NumberRange.new(0.35, 0.65)
	e.Speed = NumberRange.new(4, 9)
	e.SpreadAngle = Vector2.new(6, 6)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	local s = math.clamp(w * 0.8, 1.4, 2.6)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.7), NumberSequenceKeypoint.new(0.35, s), NumberSequenceKeypoint.new(1, s * 0.25) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.2, 0.05), NumberSequenceKeypoint.new(0.75, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#fff0b0")),
		ColorSequenceKeypoint.new(0.35, Color3.fromHex("#ffa43a")),
		ColorSequenceKeypoint.new(0.75, Color3.fromHex("#e2461a")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#5a1a0c")),
	})
	e.LightEmission = 0.6
	e.LightInfluence = 0
	e.Enabled = false
	e.Parent = part
	-- The white-hot heart of the jet: smaller, brighter flames low in the box, so the column
	-- reads hot at its root and licks out to orange at the top.
	local c = Instance.new("ParticleEmitter")
	c.Name = "FlameCore"
	c.Texture = FIRE
	pcall(function()
		c.Shape = Enum.ParticleEmitterShape.Box
		c.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	end)
	c.Rate = math.floor(e.Rate * 0.5)
	c.Lifetime = NumberRange.new(0.25, 0.45)
	c.Speed = NumberRange.new(5, 10)
	c.SpreadAngle = Vector2.new(3, 3)
	c.EmissionDirection = Enum.NormalId.Top
	c.Rotation = NumberRange.new(0, 360)
	c.RotSpeed = NumberRange.new(-120, 120)
	c.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.45), NumberSequenceKeypoint.new(0.4, s * 0.6), NumberSequenceKeypoint.new(1, s * 0.15) })
	c.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(1, 1) })
	c.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#fffbe8")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("#ffd27a")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#ff8a2a")),
	})
	c.LightEmission = 1
	c.LightInfluence = 0
	c.Enabled = false
	c.Parent = part
	if lowFx then
		return
	end
	local em = Instance.new("ParticleEmitter")
	em.Name = "Embers"
	em.Texture = SPARK
	pcall(function()
		em.Shape = Enum.ParticleEmitterShape.Box
	end)
	em.Rate = 10
	em.Lifetime = NumberRange.new(0.8, 1.6)
	em.Speed = NumberRange.new(8, 14)
	em.SpreadAngle = Vector2.new(20, 20)
	em.EmissionDirection = Enum.NormalId.Top
	em.Acceleration = Vector3.new(0, -6, 0)
	em.Size = NumberSequence.new(0.14)
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	em.Color = ColorSequence.new(Color3.fromHex("#ffc060"))
	em.LightEmission = 1
	em.LightInfluence = 0
	em.Enabled = false
	em.Parent = part
end

-- Dust motes drifting in a torch's light.
local function dust(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Dust"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 0.8
	e.Lifetime = NumberRange.new(5, 8)
	e.Speed = NumberRange.new(0.1, 0.3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -0.08, 0)
	e.Size = NumberSequence.new(0.07)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#d8c9a6"))
	e.LightEmission = 0.2
	e.LightInfluence = 1
	e.Parent = part
end

-- Spores (the Depths' Fungal Deep): small glowing specks rising slowly all through a room, in the
-- piece's own colour.
local function spores(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Spores"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 5
	e.Lifetime = NumberRange.new(6, 9)
	e.Speed = NumberRange.new(0.2, 0.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 0.04, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.06), NumberSequenceKeypoint.new(0.5, 0.14), NumberSequenceKeypoint.new(1, 0.05) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.25), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(part.Color)
	e.LightEmission = 0.8
	e.LightInfluence = 0
	e.Parent = part
end

-- Steam (the Depths' Clockwork Vaults): soft pale puffs rising off a stack or a leaking joint.
local function steam(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Steam"
	e.Texture = SMOKE
	e.Rate = 2.5
	e.Lifetime = NumberRange.new(1.8, 2.8)
	e.Speed = NumberRange.new(1, 1.8)
	e.SpreadAngle = Vector2.new(12, 12)
	e.EmissionDirection = Enum.NormalId.Top
	e.Drag = 0.5
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 2.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.72), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(part.Color)
	e.LightEmission = 0.1
	e.LightInfluence = 0.8
	e.Parent = part
end

-- Nebula (the Depths' Void): great soft clouds of colour hanging far off among the stars.
local function nebula(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Nebula"
	e.Texture = SMOKE
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 0.7
	e.Lifetime = NumberRange.new(14, 18)
	e.Speed = NumberRange.new(0, 0.3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-3, 3)
	e.Size = NumberSequence.new(28, 38)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(0.7, 0.8), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(part.Color)
	e.LightEmission = 0.8
	e.LightInfluence = 0
	e.Parent = part
	e:Emit(6)
end

-- Low mist over black water: big, faint, slow puffs.
local function mist(part: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Mist"
	e.Texture = SMOKE
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 1.2
	e.Lifetime = NumberRange.new(7, 10)
	e.Speed = NumberRange.new(0.2, 0.5)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Drag = 0.6
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-8, 8)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 7) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(0.7, 0.88), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromHex("#4f6f66"))
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Parent = part
end

-- Flames whose light wavers: { light, base, seed }.
local flickers: { { light: PointLight, base: number, seed: number } } = {}

local FONTS = {
	hand = Enum.Font.PermanentMarker,
	serif = Enum.Font.Fondamento,
}

local function make(p: any): BasePart
	-- A modelled bone, skull or skeleton (client/BoneMeshes); a plain egg until its meshes are here.
	if p.s == "Mesh" then
		local m = BoneMeshes.make(p)
		if m then
			if p.tag then
				m:SetAttribute("Tag", p.tag)
			end
			return m
		end
	end
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	elseif p.s == "Corner" then
		-- (Its point over its +X, -Z corner: four round a middle make a pyramid.)
		part = Instance.new("CornerWedgePart")
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" or p.s == "Egg" or p.s == "Mesh" then
			if p.s == "Ball" and math.abs(p.w - p.h) < 0.01 and math.abs(p.w - p.d) < 0.01 then
				q.Shape = Enum.PartType.Ball
			else
				-- An egg (a skull, a flame): a box with a sphere mesh stretched to it.
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = q
			end
		end
		part = q
	end
	part.Name = p.n
	part.Anchored = true
	part.Size = Vector3.new(p.w, p.h, p.d)
	local r = p.r
	part.CFrame = CFrame.new(p.x, p.y, p.z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = p.solid == true
	part.CanQuery = p.solid == true
	part.CanTouch = false
	part.CastShadow = false
	if p.t then
		part.Transparency = p.t
	end
	-- (A slab of bone ends whose meshes aren't here: nothing, the bank's picture shows.)
	if p.s == "Mesh" and string.sub(p.mesh or "", 1, 4) == "bank" then
		part.Transparency = 1
	end
	local tile = p.tex and TEXTURES[p.tex]
	if tile and (tile.image or 0) > 0 then
		for _, face in p.texFaces or { "Back", "Top", "Left", "Right" } do
			local tex = Instance.new("Texture")
			tex.Name = "Tile"
			Pictures.set(tex, "Texture", tile.image)
			tex.Face = (Enum.NormalId :: any)[face]
			tex.StudsPerTileU = tile.span
			tex.StudsPerTileV = tile.span
			-- (Each bank starts the picture somewhere else, so neighbours don't line up.)
			tex.OffsetStudsU = (p.x * 0.37 + p.z * 0.61) % tile.span
			if p.texColour then
				tex.Color3 = Color3.fromHex(p.texColour)
			end
			tex.Parent = part
		end
	end
	if p.text then
		local gui = Instance.new("SurfaceGui")
		gui.Face = (Enum.NormalId :: any)[p.textFace or "Front"]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = if p.tc then 0.6 else 0
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = p.text
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = if p.tc then Color3.fromHex(p.tc) else Color3.new(1, 1, 1)
		label.FontFace = Font.fromEnum((FONTS :: any)[p.font or ""] or Enum.Font.LuckiestGuy)
		local fw, fh = SignText.face(p.w, p.h, p.d, p.textFace)
		fw, fh = fw * gui.PixelsPerStud, fh * gui.PixelsPerStud
		local line = 0
		if not p.tc then
			line = SignText.outline(fh, 3)
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = line
			stroke.Color = Color3.fromHex("#140c08")
			stroke.Parent = label
		end
		-- A clear margin round the words (and their outline) for the face they're on, the
		-- capitals in its middle (shared/SignText; tools/check/signtext.mjs lays every one out).
		SignText.pad(label, fw, fh, nil, line)
		label.Parent = gui
		gui.Parent = part
		SignText.centre(label)
	end
	if p.light and p.light.surface then
		-- (The lava: one light off its whole top, wide enough to reach the cavern's rock.)
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Top
		l.Angle = 180
		l.Range = p.light.range
		l.Brightness = p.light.brightness
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l.Parent = part
	elseif p.light then
		local l = Instance.new("PointLight")
		l.Range = p.light.range
		l.Brightness = p.light.brightness
		l.Color = Color3.fromHex(p.light.colour)
		l.Shadows = false
		l.Parent = part
		if p.light.flicker then
			table.insert(flickers, { light = l, base = p.light.brightness, seed = math.random() * 100 })
		end
	end
	if p.show then
		-- (How solid a jet's piece gets at full blast: Show; the rest stays clear.)
		part:SetAttribute("Show", p.show)
	end
	if p.fx == "jet" then
		jetFire(part)
	elseif p.fx == "flame" then
		flame(part, p.w > 1.3)
	elseif p.fx == "pour" then
		pour(part)
	elseif p.fx == "dust" then
		if not lowFx then
			dust(part)
		end
	elseif p.fx == "mist" then
		mist(part)
	elseif p.fx == "spores" then
		if not lowFx then
			spores(part)
		end
	elseif p.fx == "fall" then
		fall(part, p.drop or 7)
	elseif p.fx == "nebula" then
		nebula(part)
	elseif p.fx == "chimney" then
		chimney(part)
	elseif p.fx == "steam" then
		if not lowFx then
			steam(part)
		end
	end
	if p.fx == "jet" or p.fx == "flame" then
		-- Heat shimmers over flames while they burn (client/HeatHaze).
		part:AddTag("HeatSource")
	elseif p.light and p.light.surface and part.Name == "Lava" then
		-- And over the lava all the time.
		part:SetAttribute("HeatAlways", true)
		part:AddTag("HeatSource")
	end
	if p.tag then
		part:SetAttribute("Tag", p.tag)
	end
	return part
end

-- (client/Depths builds its floors with the same parts, flames and flickering lights.)
Catacombs.make = make
Catacombs.flickers = flickers
function Catacombs.setLowFx(low: boolean)
	lowFx = low
end

-- ---------------------------------------------------------------------------------------------
-- Each level's light: no sun this deep, the torches and candles doing the lighting.

-- (Kegan, 2026-12-18: "impossible to see". About twice the old ambient, exposure up to 0, so the
-- stone, bones and floors read everywhere; the torches and candles still make warm pools, and the
-- fog only closes in far off. The Inferno's glow toned down: one red wash bloomed every pale thing.
-- 2026-12-20 Studio walk: the deeper three a step brighter again, and no sky light or sky
-- reflections this far down: the water was mirroring a daytime sky with clouds.
-- 2026-12-21 Studio phone check: bloom only for what really glows (threshold 1.9, Roblox's own
-- default is 2): at 1.4 the torches bloomed lamp-lit skin into glowing yellow hands and necks.
-- Still a glow by the torches on L2-L4 (second check), so bloom itself is low there: the flames
-- and lava are bright enough on their own.)
local LOOKS = {
	-- The Bone Halls: dusty, candle-warm, old bone and limestone.
	{ ambient = Color3.fromHex("#6e6150"), brightness = 0, exposure = 0, bloom = 0.5, threshold = 1.9, saturation = -0.02, contrast = 0.12, fog = Color3.fromHex("#17120c"), fogStart = 40, fogEnd = 150, specular = 0 },
	-- The Drowned Crypts: cold green-blue murk over black water.
	{ ambient = Color3.fromHex("#6a8a83"), brightness = 0, exposure = 0, bloom = 0.15, threshold = 1.9, saturation = -0.04, contrast = 0.12, fog = Color3.fromHex("#0e1a17"), fogStart = 50, fogEnd = 200, diffuse = 0.3, specular = 0 },
	-- The Dungeons: torchlit brick, dark between the torches but never black.
	{ ambient = Color3.fromHex("#7a7062"), brightness = 0, exposure = 0, bloom = 0.15, threshold = 1.9, saturation = -0.02, contrast = 0.14, fog = Color3.fromHex("#15110d"), fogStart = 40, fogEnd = 170, diffuse = 0.3, specular = 0 },
	-- The Inferno Gate: lava-lit, but the rock and bone keep their own colours.
	{ ambient = Color3.fromHex("#7e5a4c"), brightness = 0, exposure = 0, bloom = 0.2, threshold = 1.9, saturation = -0.05, contrast = 0.14, fog = Color3.fromHex("#22100a"), fogStart = 80, fogEnd = 340, diffuse = 0.3, specular = 0 },
}

-- ---------------------------------------------------------------------------------------------
-- Little helpers.

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

-- The screen fading to black (or a colour) while the player is moved.
local function fade(colour: string?, time: number?): Frame?
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "CataFade"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromHex(colour or "#000000")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = gui
	gui.Parent = pg
	TweenService:Create(f, TweenInfo.new(time or 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	return f
end
local function unfade(f: Frame?)
	if not f then
		return
	end
	local t = TweenService:Create(f, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 })
	t.Completed:Connect(function()
		if f.Parent then
			(f.Parent :: Instance):Destroy()
		end
	end)
	t:Play()
end

local function prompt(parent: BasePart, action: string, object: string, distance: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- An invisible anchor for a prompt at a spot.
local function anchor(parent: Instance, name: string, x: number, y: number, z: number): Part
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(2, 2, 2)
	a.CFrame = CFrame.new(x, y, z)
	a.Parent = parent
	return a
end

local function progress(id: string): number
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)[id] or 0
end

-- The ❗ over a quest giver (as client/SideQuests draws its givers) and their name.
local function giverSigns(m: Model, head: BasePart, name: string): TextLabel
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromScale(4, 4)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	sign.LightInfluence = 0
	sign.MaxDistance = 260
	sign.Adornee = head
	local mark = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.fromScale(1, 1)
	mark.FontFace = Ui.TITLE
	mark.TextScaled = true
	mark.Text = "!"
	mark.TextColor3 = Color3.fromHex("#ffd23f")
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromHex("#7a4a00")
	stroke.Parent = mark
	mark.Parent = sign
	sign.Parent = m
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(10, 1.2)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 90
	tag.Adornee = head
	local label = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Ui.HEAVY
	label.TextScaled = true
	label.Text = name
	label.TextColor3 = Color3.new(1, 1, 1)
	local s2 = Instance.new("UIStroke")
	s2.Thickness = 2
	s2.Parent = label
	label.Parent = tag
	tag.Parent = m
	return mark
end

-- ---------------------------------------------------------------------------------------------

function Catacombs.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local low = Detail.low()
		lowFx = low

		-- Tagged parts, by tag, wherever they're built.
		local tagged: { [string]: { BasePart } } = {}
		local function remember(part: BasePart)
			local tag = part:GetAttribute("Tag")
			if type(tag) == "string" then
				tagged[tag] = tagged[tag] or {}
				table.insert(tagged[tag], part)
			end
		end
		local function forget(part: BasePart)
			local tag = part:GetAttribute("Tag")
			local list = type(tag) == "string" and tagged[tag]
			if list then
				local i = table.find(list, part)
				if i then
					table.remove(list, i)
				end
			end
		end

		-- -----------------------------------------------------------------------------------
		-- Up top: Old Silas and the shack.

		local top: Model? = nil
		local topBuilding = false
		local silasMark: TextLabel? = nil
		local chestPrompt: ProximityPrompt? = nil

		local function refreshTop()
			local s = progress("cata1")
			if silasMark then
				-- (His errands too, once he offers them: shared/SideQuests "errands". A ! while
				-- either is his to give, a ? while either's under way, a tick once both are done.)
				local e = progress("errands")
				local give = s == 0 or (e == 0 and s >= Quests.byId.errands.after.step)
				local done = s >= Quests.DONE and e >= Quests.DONE
				silasMark.Text = if give then "!" elseif done then "✔" else "?"
				silasMark.TextColor3 = Color3.fromHex(if give then "#ffd23f" elseif done then "#7cf29c" else "#cfd8dc")
			end
			-- The shack's chest: shut with its padlock until you've the rusty key; open (and the
			-- padlock off) once it's been opened.
			local open = s >= 2
			-- (The light under its lid goes with the padlock: nothing left in it.)
			for _, part in tagged["chest:shut"] or {} do
				part.Transparency = if open then 1 else (part:GetAttribute("Shut") :: number? or 0)
				local light = part:FindFirstChildOfClass("PointLight")
				if light then
					light.Enabled = not open
				end
			end
			if chestPrompt then
				chestPrompt.ActionText = if open then "Look inside" else "Open"
			end
			-- The lid and all that's on it, tipped back on its hinge at the back edge.
			local h = Cata.CHEST_HINGE
			local hinge = CFrame.new(h.x, h.y, h.z) * CFrame.Angles(0, h.yaw, 0)
			for _, part in tagged["chest:lid"] or {} do
				local base = part:GetAttribute("Base") :: CFrame?
				if not base then
					part:SetAttribute("Base", part.CFrame)
					base = part.CFrame
				end
				local b = base :: CFrame
				part.CFrame = if open then hinge * CFrame.Angles(h.open, 0, 0) * hinge:Inverse() * b else b
			end
		end

		local function buildTop()
			if top or topBuilding then
				return
			end
			topBuilding = true
			local m = Instance.new("Model")
			m.Name = "CatacombsTop"
			m.Parent = workspace
			top = m
			local count = 0
			local function add(list: { any })
				for _, p in list do
					if top ~= m then
						return
					end
					if p.fine and low then
						continue
					end
					local part = make(p)
					if p.tag == "chest:shut" then
						part:SetAttribute("Shut", p.t or 0)
					end
					remember(part)
					part.Parent = m
					count += 1
					if count % BUDGET == 0 then
						task.wait()
					end
				end
			end
			add(Cata.silasPieces())
			add(Cata.shackPieces())
			add(Cata.trailPieces())
			-- The pines round the shack: the towns' own pines.
			pcall(function()
				local TownTrees = require(script.Parent.TownTrees) :: any
				for _, t in Cata.shackTrees() do
					if top ~= m then
						return
					end
					local tree = TownTrees.build("pine", t[3] / TownTrees.HEIGHT.pine, { solid = true, shadow = true })
					if tree then
						local Landscape = require(Shared:WaitForChild("Landscape")) :: any
						tree:PivotTo(CFrame.new(t[1], Landscape.sample(t[1], t[2]).h, t[2]) * CFrame.Angles(0, t[1] % 6.28, 0))
						tree.Parent = m
					end
				end
			end)
			if top ~= m then
				topBuilding = false
				return
			end
			-- Silas's signs over his head.
			local s = Cata.SILAS
			local head = anchor(m, "SilasHead", s.x, s.y + 4.4, s.z)
			silasMark = giverSigns(m, head, "Old Silas")
			-- Talking to him (Kegan, 2026-12-18: "Can't talk to him..."): E says his piece again
			-- whatever the quest's step. (Walking up to him is still what starts it: the server's
			-- SideQuests.move, which shows the same words.)
			local talk = prompt(head, "Talk", "Old Silas", 10)
			talk.Triggered:Connect(function()
				local st = progress("cata1")
				local q = Quests.byId.cata1
				local text = if st >= Quests.DONE
					then "You came back up... Elias would have liked you. Keep that Bone Key close."
					elseif st >= 2 then "So the chest opened. Follow the map's X to the sewer maze's far corner, and mind the bones."
					elseif st == 1 then `You've got my rusty key. The shack's in the pines of the south-east woods, {Cata.SHACK_WAY}. Follow the skull lanterns from the road, and look for its smoke.`
					else (q and q.giver and q.giver.say or "")
				local okSq, SideQuests = pcall(require, script.Parent.SideQuests)
				if okSq and SideQuests.say then
					SideQuests.say("cata1", text)
				else
					toast(text)
				end
				-- (Holding his key or the chest's: its card again, so you see what you carry.)
				if st == 1 or st == 2 then
					local okCp, CataPrize = pcall(require, script.Parent.Popups.CataPrize)
					if okCp and CataPrize.give then
						CataPrize.give(if st == 1 then "rusty" else "bone")
					end
				end
			end)
			-- The chest: E when you're there without the key says so (with it, the quest opens it).
			local c = Cata.CHEST
			-- (Low on its front, so the button sits under the padlock, not over it.)
			local chestAt = anchor(m, "Chest", c.x, c.y + 0.4, c.z)
			local p = prompt(chestAt, "Open", "Old chest", 8)
			chestPrompt = p
			p.Triggered:Connect(function()
				local st = progress("cata1")
				if st == 0 then
					toast("A heavy padlock, rusted shut. Someone must have its key... 🔒")
					sfx("error")
				elseif st >= 2 then
					toast("Empty now. The map's X marks the sewer maze's far corner 🗺️")
				end
			end)
			topBuilding = false
			refreshTop()
		end

		local function clearTop()
			if top then
				for _, d in top:GetDescendants() do
					if d:IsA("BasePart") then
						forget(d)
					end
				end
				top:Destroy()
			end
			top, silasMark, chestPrompt = nil, nil, nil
		end

		-- -----------------------------------------------------------------------------------
		-- The levels.

		type Built = { model: Model, chunks: { [string]: { BasePart } }, ready: boolean }
		local levels: { [number]: Built } = {}
		local building = false

		local function levelModel(level: number): Built
			local b = levels[level]
			if not b then
				local m = Instance.new("Model")
				m.Name = `Catacombs{level}`
				m.Parent = workspace
				b = { model = m, chunks = {}, ready = false }
				levels[level] = b
			end
			return b
		end

		-- Builds one chunk's pieces (or the level's big pieces: key "big").
		local function buildChunk(level: number, key: string)
			local b = levelModel(level)
			if b.chunks[key] then
				return
			end
			local parts: { BasePart } = {}
			b.chunks[key] = parts
			local list = if key == "big" then {} else Cata.chunks(level)[key] or {}
			if key == "big" then
				for _, p in Cata.pieces(level) do
					if Cata.isBig(p) then
						table.insert(list, p)
					end
				end
			end
			local count = 0
			for _, p in list do
				if levels[level] ~= b then
					return
				end
				if (p.fine and low) or (key ~= "big" and Cata.isBig(p)) then
					continue
				end
				local part = make(p)
				remember(part)
				part.Parent = b.model
				table.insert(parts, part)
				count += 1
				if count % BUDGET == 0 then
					task.wait()
				end
			end
		end

		local function dropChunk(level: number, key: string)
			local b = levels[level]
			local parts = b and b.chunks[key]
			if not parts then
				return
			end
			for _, part in parts do
				forget(part)
				part:Destroy()
			end
			b.chunks[key] = nil
		end

		local function clearLevel(level: number)
			local b = levels[level]
			if not b then
				return
			end
			for key in b.chunks do
				dropChunk(level, key)
			end
			b.model:Destroy()
			levels[level] = nil
			-- (Its pieces too, ~35 MB for the four levels: made again when it's next built.)
			Cata.release(level)
		end

		-- The chunks wanted round (x, z) on a level: all of a small level, the Bone Halls' near you.
		local function wanted(level: number, x: number, z: number, extra: number): { [string]: boolean }
			local out: { [string]: boolean } = { big = true }
			local C = Cata.CHUNK
			for key in Cata.chunks(level) do
				if level ~= 1 then
					out[key] = true
				else
					local cx, cz = string.match(key, "^(-?%d+),(-?%d+)$")
					local mx, mz = (tonumber(cx) :: number + 0.5) * C, (tonumber(cz) :: number + 0.5) * C
					if (mx - x) ^ 2 + (mz - z) ^ 2 < (REACH1 + extra + C * 0.71) ^ 2 then
						out[key] = true
					end
				end
			end
			return out
		end

		-- Brings a level up to date round (x, z): nearest chunks first. Waits until done.
		local function stream(level: number, x: number, z: number, must: boolean?)
			if building then
				if not must then
					return
				end
				-- (A move waits for the round already under way, then builds where it's going.)
				while building do
					task.wait()
				end
			end
			building = true
			local want = wanted(level, x, z, 0)
			local keys = {}
			for key in want do
				if not levelModel(level).chunks[key] then
					table.insert(keys, key)
				end
			end
			local C = Cata.CHUNK
			table.sort(keys, function(a, b)
				if a == "big" or b == "big" then
					return a == "big" and b ~= "big"
				end
				local ax, az = string.match(a, "^(-?%d+),(-?%d+)$")
				local bx, bz = string.match(b, "^(-?%d+),(-?%d+)$")
				local da = ((tonumber(ax) :: number + 0.5) * C - x) ^ 2 + ((tonumber(az) :: number + 0.5) * C - z) ^ 2
				local db = ((tonumber(bx) :: number + 0.5) * C - x) ^ 2 + ((tonumber(bz) :: number + 0.5) * C - z) ^ 2
				return da < db
			end)
			for _, key in keys do
				buildChunk(level, key)
			end
			-- The Bone Halls behind you come down again.
			if level == 1 then
				local keep = wanted(1, x, z, DROP1)
				local b = levels[1]
				if b then
					for key in b.chunks do
						if not keep[key] then
							dropChunk(1, key)
						end
					end
				end
			end
			levelModel(level).ready = true
			building = false
		end

		-- -----------------------------------------------------------------------------------
		-- State shown on the parts: the levers pulled and the portcullis, the vault's chest.

		local pulled: { [string]: boolean } = {}
		local portOpen = false
		local function leversDone(): boolean
			local n = 0
			for _ in pulled do
				n += 1
			end
			return n >= #Cata.LEVERS
		end
		local function refreshLevels()
			-- A pulled lever lies forward (its arm and knob turned on its base's pivot).
			for _, lv in Cata.LEVERS do
				for _, part in tagged[`lever:{lv.id}`] or {} do
					local base = part:GetAttribute("Base") :: CFrame?
					if not base then
						part:SetAttribute("Base", part.CFrame)
						base = part.CFrame
					end
					local pivot = CFrame.new(lv.x, lv.y + 3.2, lv.z)
					local rel = pivot:Inverse() * (base :: CFrame)
					-- (Turned about the lever's own across axis.)
					local axis = (base :: CFrame).RightVector
					part.CFrame = if pulled[lv.id] then pivot * CFrame.fromAxisAngle(pivot:VectorToObjectSpace(axis), -1.2) * rel else base :: CFrame
				end
			end
			-- The portcullis: up out of the way once all three are pulled (or the level's done).
			local open = portOpen or progress("cata3") >= Quests.DONE
			for _, part in tagged["gate:portcullis"] or {} do
				local base = part:GetAttribute("Base") :: CFrame?
				if not base then
					part:SetAttribute("Base", part.CFrame)
					base = part.CFrame
				end
				part.CFrame = if open then (base :: CFrame) + Vector3.new(0, 10.5, 0) else base :: CFrame
				if part.Name == "Portcullis" then
					part.CanCollide = not open
					part.CanQuery = not open
				end
			end
			-- Each level's prize chest (shared/Catacombs prizeChest): its lid swung back on the
			-- hinge at its back once that level's prize is claimed.
			for lv = 1, 3 do
				local claimed = progress(`cata{lv}`) >= Quests.DONE
				local list = tagged[`chest:cata{lv}`] or {}
				local hinge: CFrame? = nil
				for _, part in list do
					if part.Name == "ChestLid" then
						local base = (part:GetAttribute("Base") :: CFrame?) or part.CFrame
						hinge = base * CFrame.new(0, -0.25, -part.Size.Z / 2)
					end
				end
				if hinge then
					for _, part in list do
						local base = part:GetAttribute("Base") :: CFrame?
						if not base then
							part:SetAttribute("Base", part.CFrame)
							base = part.CFrame
						end
						part.CFrame = if claimed then (hinge :: CFrame) * CFrame.Angles(-1.9, 0, 0) * (hinge :: CFrame):Inverse() * (base :: CFrame) else base :: CFrame
					end
				end
			end
			-- The Hell Gate's chest: open once the Catacombs are conquered.
			local won = progress("cata4") >= Quests.DONE
			for _, part in tagged["chest:hell"] or {} do
				if part.Name == "ChestLid" then
					local base = part:GetAttribute("Base") :: CFrame?
					if not base then
						part:SetAttribute("Base", part.CFrame)
						base = part.CFrame
					end
					-- (Its skull's on the +z side: hinged along the back, its front comes up.)
					local hinge = CFrame.new(0, -part.Size.Y / 2, -part.Size.Z / 2)
					part.CFrame = if won then (base :: CFrame) * hinge * CFrame.Angles(-1.5, 0, 0) * hinge:Inverse() else base :: CFrame
				end
			end
		end

		-- -----------------------------------------------------------------------------------
		-- Moving: fade to black, build what's there, move, fade back.

		local moving = false
		local function move(to: any, level: number?, message: string?)
			if moving then
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (character and root and humanoid) then
				return
			end
			if player:GetAttribute("Driving") == true or humanoid.SeatPart then
				toast("Hop out of the car first 🚶")
				return
			end
			moving = true
			local f = fade("#000000", 0.35)
			sfx("step")
			task.wait(0.4)
			if level then
				stream(level, to.x, to.z, true)
				refreshLevels()
			end
			if character.Parent then
				character:PivotTo(CFrame.new(to.x, to.y, to.z) * CFrame.Angles(0, to.yaw or 0, 0))
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end
			if not level then
				-- Back up in the sewer: held still behind the black while its tunnels build round you.
				root.Anchored = true
				task.wait(1.2)
				root.Anchored = false
			end
			task.wait(0.15)
			unfade(f)
			if message then
				toast(message)
			end
			moving = false
		end
		Catacombs.move = move

		-- The ways in, down, up and out. (Each level's arrival faces into it; going up brings you
		-- out at the way down of the level above.)
		local WAYS: { { at: any, level: number, action: string, object: string, go: () -> () } } = {
			{ at = Cata.L1_OUT, level = 1, action = "Climb back up", object = "To the sewer", go = function()
				move(Cata.SEWER_BACK)
			end },
			{ at = Cata.L1_DOWN, level = 1, action = "Climb down", object = "Deeper: the Drowned Crypts", go = function()
				move(Cata.SHAFTS[2].top, 2)
			end },
			{ at = Cata.L2_OUT, level = 2, action = "Climb back up", object = "The Bone Halls", go = function()
				move(Cata.L1_DOWN, 1)
			end },
			{ at = Cata.L2_DOWN, level = 2, action = "Climb down", object = "Deeper: the Dungeons", go = function()
				move(Cata.SHAFTS[3].top, 3)
			end },
			{ at = Cata.L3_OUT, level = 3, action = "Climb back up", object = "The Drowned Crypts", go = function()
				move(Cata.L2_DOWN, 2)
			end },
			{ at = Cata.L3_DOWN, level = 3, action = "Climb down", object = "Deeper: the Inferno Gate", go = function()
				move(Cata.SHAFTS[4].top, 4)
			end },
			{ at = Cata.L4_OUT, level = 4, action = "Climb back up", object = "The Dungeons", go = function()
				move(Cata.L3_DOWN, 3)
			end },
			{ at = Cata.L4_BACK, level = 4, action = "Take the long stair up", object = "Back to the sewer", go = function()
				move(Cata.SEWER_BACK, nil, "Up the long stair, back into the sewer 🐀")
			end },
		}
		local wayParts: { [number]: Model } = {}
		local function ways(level: number)
			if wayParts[level] then
				return
			end
			local m = Instance.new("Model")
			m.Name = `CataWays{level}`
			m.Parent = workspace
			wayParts[level] = m
			for _, w in WAYS do
				if w.level == level then
					local a = anchor(m, "Way", w.at.x, w.at.y + 1, w.at.z)
					prompt(a, w.action, w.object, 10).Triggered:Connect(w.go)
				end
			end
			if level == 3 then
				for _, lv in Cata.LEVERS do
					local a = anchor(m, "Lever", lv.x, lv.y + 4, lv.z)
					local p = prompt(a, "Pull", "Rusty lever", 8)
					p.Triggered:Connect(function()
						if pulled[lv.id] then
							return
						end
						pulled[lv.id] = true
						p.Enabled = false
						local n = 0
						for _ in pulled do
							n += 1
						end
						sfx("unlock")
						if leversDone() then
							portOpen = true
							toast("Somewhere a portcullis grinds open... ⛓️")
						else
							toast(`A lever clanks down ({n}/{#Cata.LEVERS}) ⛓️`)
						end
						refreshLevels()
					end)
				end
			end
		end
		local function unways(level: number)
			local m = wayParts[level]
			if m then
				m:Destroy()
				wayParts[level] = nil
			end
		end

		-- The gate in the sewer: E with the Bone Key (cata1 past the shack's chest).
		local gateModel: Model? = nil
		local function gate(on: boolean)
			if on and not gateModel then
				local m = Instance.new("Model")
				m.Name = "CataGate"
				m.Parent = workspace
				gateModel = m
				local g = Cata.GATE_PROMPT
				local a = anchor(m, "Gate", g.x, g.y, g.z)
				local p = prompt(a, "Open the gate", "The Catacombs", 11)
				p.Triggered:Connect(function()
					if progress("cata1") < 2 then
						toast("Locked tight. The keyhole is shaped like a bone... 🦴")
						sfx("error")
						return
					end
					sfx("unlock")
					move(Cata.L1_ARRIVE, 1, "The Bone Key turns. Into the Catacombs... 💀")
				end)
			elseif not on and gateModel then
				gateModel:Destroy()
				gateModel = nil
			end
		end

		-- The Hellhound itself in the vault (for show; it's yours once you reach the chest).
		local hellCar: Model? = nil
		local function showCar(on: boolean)
			if on and not hellCar then
				local ok, err = pcall(function()
					local Kit = require(script.Parent.ArcadeKit) :: any
					local c = Cata.HELL_CAR
					local m = Kit.car({ model = c.model, color = "#1a0806" }, 2.2, 1.0, workspace)
					m:PivotTo(CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw + math.pi / 2, 0))
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							d.CastShadow = false
						end
					end
					hellCar = m
				end)
				if not ok then
					warn("Catacombs: Hellhound:", err)
				end
			elseif not on and hellCar then
				hellCar:Destroy()
				hellCar = nil
			end
		end

		player:GetAttributeChangedSignal("SideQuests"):Connect(function()
			refreshTop()
			refreshLevels()
		end)

		-- -----------------------------------------------------------------------------------
		-- Inside: checkpoints, cracked floors, the traps.

		local here: number? = nil -- the level the player's in
		local reached: { [number]: number } = {} -- the furthest checkpoint reached on each level

		-- Sound down here (Kegan, 2026-12-18): each level its own soft bed under the sewers'
		-- creeping drones (client/PlaceSounds; the town's outdoor sounds and music give way):
		-- the Bone Halls' hollow air and drips, the Drowned Crypts' water, the Dungeons' air with a
		-- rat now and then, and in the Inferno the lava's low rumble and bubbling
		-- (tools/audio/synth.mjs inferno-loop).
		do
			local mod = script.Parent:FindFirstChild("PlaceSounds")
			if mod and mod:IsA("ModuleScript") then
				pcall(function()
					local PlaceSounds = (require :: any)(mod)
					for level, name in { "catacombs", "crypts", "dungeons", "inferno" } do
						PlaceSounds.place(name, function(_p: Vector3): number
							return if here == level then 1 else 0
						end)
					end
				end)
			end
			local ok, Mixer = pcall(function()
				return (require :: any)(script.Parent.Sounds.Mixer)
			end)
			local sp, part = Sfx.find("inferno-loop")
			local s = if ok and sp and part and sp.id ~= 0 then Mixer.sound(sp.id, Mixer.town, "InfernoBed") else nil
			if s then
				Mixer.region(s, part.start, part.length, true)
				local vol, playing = 0, false
				RunService.Heartbeat:Connect(function(dt)
					local on = Mixer.settings().town.on and not Mixer.muted() and not Mixer.held()
					local want = if on and here == 4 then Catacombs.INFERNO_VOLUME else 0
					vol += (want - vol) * (1 - math.exp(-dt / 1.5))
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
		end
		local caughtNow = false

		-- The Inferno bridge's chasing fire (shared/Catacombs CHASE): it starts once you step onto the
		-- bridge, comes along it after you, and burns you if it catches you before the far shore.
		local chaseT0: number? = nil
		local chaseWall: Part? = nil
		local function chaseStop()
			chaseT0 = nil
			if chaseWall then
				chaseWall:Destroy()
				chaseWall = nil
			end
		end
		local function chaseStep(t: number)
			local c = Cata.CHASE
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not c or not root or caughtNow or moving then
				return
			end
			local p = root.Position
			local onBridge = p.X > c.x0 and p.X < c.x1 and math.abs(p.Z - c.z) < 4 and p.Y > c.y - 3
			if not chaseT0 then
				if onBridge and p.X < c.x0 + 3 then
					chaseT0 = t
				end
				return
			end
			-- (Made it over, or off the bridge some other way: the fire dies down.)
			if p.X >= c.x1 or not onBridge then
				chaseStop()
				return
			end
			local front = Cata.chaseFront(chaseT0 :: number, t)
			if not front then
				return
			end
			if not chaseWall then
				-- A wall of fire filling the bridge (an invisible box breathing flames, no hard edges).
				local w = Instance.new("Part")
				w.Name = "ChaseFire"
				w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
				w.Transparency = 1
				w.Size = Vector3.new(2, 2, 7)
				local e = Instance.new("ParticleEmitter")
				e.Name = "Wall"
				e.Texture = FIRE
				e.Shape = Enum.ParticleEmitterShape.Box
				e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
				e.Rate = 70
				e.Lifetime = NumberRange.new(0.6, 1)
				e.Speed = NumberRange.new(5, 8)
				e.SpreadAngle = Vector2.new(10, 10)
				e.EmissionDirection = Enum.NormalId.Top
				e.Rotation = NumberRange.new(0, 360)
				e.RotSpeed = NumberRange.new(-60, 60)
				e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.2), NumberSequenceKeypoint.new(1, 0.8) })
				e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
				e.Color = ColorSequence.new(Color3.fromHex("#ffd27a"), Color3.fromHex("#ff4a12"))
				e.LightEmission = 0.9
				e.LightInfluence = 0
				e.Parent = w
				flame(w, true)
				local light = Instance.new("PointLight")
				light.Color = Color3.fromHex("#ff8a3a")
				light.Range, light.Brightness = 26, 2.5
				light.Parent = w
				w.Parent = workspace
				chaseWall = w
				pcall(function()
					Sfx.play("boost", { volume = 0.3, speed = 0.7 })
				end)
			end
			(chaseWall :: Part).CFrame = CFrame.new(front, c.y + 0.5, c.z)
			if p.X < front + 1 then
				caughtNow = true
				chaseStop()
				local checks = Cata.checks(4)
				local back = checks[reached[4] or 1]
				sfx("error")
				task.spawn(function()
					local f = fade("#000000", 0.2)
					task.wait(0.25)
					if character and character.Parent then
						CheckpointWarp.place(character, CFrame.new(back.x, back.y, back.z) * CFrame.Angles(0, back.yaw or 0, 0), function()
							stream(4, back.x, back.z, true)
						end)
					end
					toast(`{Cata.CAUGHT.chase} Back to the checkpoint`)
					task.wait(0.3)
					unfade(f)
					caughtNow = false
				end)
			end
		end
		local crumbles: { [string]: { t: number, parts: { { part: BasePart, cf: CFrame, t: number, solid: boolean } } } } = {}

		local function crumble(tag: string, dt: number)
			local c = crumbles[tag]
			if not c then
				local parts = {}
				for _, part in tagged[tag] or {} do
					table.insert(parts, { part = part, cf = part.CFrame, t = part.Transparency, solid = part.CanCollide })
				end
				crumbles[tag] = { t = 0, parts = parts }
				sfx("step")
				return
			end
			local before = c.t
			c.t += dt
			if c.t < SHAKE then
				local j = 0.12 + c.t * 0.25
				for _, q in c.parts do
					if q.part.Parent then
						q.part.CFrame = q.cf * CFrame.new((math.random() - 0.5) * j, 0, (math.random() - 0.5) * j)
					end
				end
			elseif c.t < FALL then
				if before < SHAKE then
					for _, q in c.parts do
						q.part.CanCollide = false
					end
				end
				local k = (c.t - SHAKE) / (FALL - SHAKE)
				for _, q in c.parts do
					if q.part.Parent then
						q.part.CFrame = q.cf * CFrame.new(0, -k * k * 14, 0) * CFrame.Angles(k * 0.3, 0, k * 0.2)
						q.part.Transparency = q.t + (1 - q.t) * k
					end
				end
			elseif c.t >= BACK then
				for _, q in c.parts do
					q.part.CFrame = q.cf
					q.part.Transparency = q.t
					q.part.CanCollide = q.solid
				end
				crumbles[tag] = nil
			end
		end

		local function lightRing(level: number, k: number)
			local s = Cata.checks(level)[k]
			if not s then
				return
			end
			for tag, list in tagged do
				if string.sub(tag, 1, 6) == "check:" then
					for _, part in list do
						if (part.Position - Vector3.new(s.x, part.Position.Y, s.z)).Magnitude < 10 then
							-- (Only a green tint on its own colour, as clear as before: lit brighter it
							-- read as a big pale circle under the checkpoint's lamp, Studio checks
							-- 2026-12-21.)
							local own = part:GetAttribute("Colour0") :: Color3?
							if not own then
								own = part.Color
								part:SetAttribute("Colour0", own)
							end
							part.Color = (own :: Color3):Lerp(Color3.fromHex("#4f8a52"), 0.4)
						end
					end
				end
			end
		end

		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Include

		local clock = 0
		local flickerWait = 0
		RunService.Heartbeat:Connect(function(dt)
			clock += dt
			-- (Down in the Depths, client/Depths runs the traps: a frame of these checks there, before
			-- the slower loop below clears `here`, read as a fall and threw you out of your floor.)
			if not here or player:GetAttribute("InDepths") == true then
				return
			end
			local t = workspace:GetServerTimeNow()
			-- Flames waver.
			flickerWait -= dt
			local flick = flickerWait <= 0
			if flick and lowFx then
				flickerWait = FLICKER_LOW
			end
			for fi = if flick then #flickers else 0, 1, -1 do
				local f = flickers[fi]
				if f.light.Parent == nil then
					table.remove(flickers, fi)
					continue
				end
				f.light.Brightness = f.base * (0.85 + math.noise(clock * 3, f.seed) * 0.3)
			end
			for tag in crumbles do
				crumble(tag, dt)
			end
			-- The traps, on the server's clock.
			if here == 2 or here == 3 then
				for _, sw in Cata.SWINGS do
					if (sw.level or 2) ~= here then
						continue
					end
					local a = Cata.swingAngle(sw, t)
					local pivot = CFrame.new(sw.x, sw.y, sw.z)
					for _, part in tagged[`swing:{sw.id}`] or {} do
						local base = part:GetAttribute("Base") :: CFrame?
						if not base then
							part:SetAttribute("Base", part.CFrame)
							base = part.CFrame
						end
						part.CFrame = pivot * CFrame.Angles(a, 0, 0) * (pivot:Inverse() * (base :: CFrame))
					end
				end
			end
			if here == 3 then
				for _, sp in Cata.SPIKES do
					local lift = Cata.spikeLift(sp, t) * 2.1
					for _, part in tagged[`spike:{sp.id}`] or {} do
						local base = part:GetAttribute("Base") :: CFrame?
						if not base then
							part:SetAttribute("Base", part.CFrame)
							base = part.CFrame
						end
						part.CFrame = (base :: CFrame) + Vector3.new(0, lift, 0)
					end
				end
				local gx, gz, gyaw = Cata.guardAt(t)
				local g0 = Cata.GUARD.path[1]
				local from = CFrame.new(g0[1], Cata.LEVELS[3].y, g0[2])
				local to = CFrame.new(gx, Cata.LEVELS[3].y, gz) * CFrame.Angles(0, gyaw + math.pi, 0)
				-- (A little bob in his step.)
				to += Vector3.new(0, math.abs(math.sin(t * 5)) * 0.15, 0)
				for _, part in tagged.guard or {} do
					local base = part:GetAttribute("Base") :: CFrame?
					if not base then
						part:SetAttribute("Base", part.CFrame)
						base = part.CFrame
					end
					part.CFrame = to * (from:Inverse() * (base :: CFrame))
				end
			end
			if here == 4 then
				-- The falling rocks: a shadow growing where one will land, then it drops.
				for _, d in Cata.DROPS do
					local u = Cata.dropAt(d, t)
					local h = Cata.dropHeight(d, t)
					for _, part in tagged[`drop:{d.id}`] or {} do
						local base = part:GetAttribute("Base") :: CFrame?
						if not base then
							part:SetAttribute("Base", part.CFrame)
							part:SetAttribute("T0", part.Transparency)
							base = part.CFrame
						end
						part.CFrame = (base :: CFrame) + Vector3.new(0, h or 0, 0)
						part.Transparency = if h == nil then 1 else (part:GetAttribute("T0") :: number? or 0)
					end
					for _, part in tagged[`dropshadow:{d.id}`] or {} do
						part.Transparency = if u < 0.8 then 1 - 0.7 * math.clamp(u / 0.75, 0, 1) else 1
					end
				end
				-- The fire chasing you over the bridge.
				chaseStep(t)
			end
			if here == 3 or here == 4 then
				for _, j in Cata.JETS do
					if j.level == here then
						local k = Cata.jetSize(j, t)
						for _, part in tagged[`jet:{j.id}`] or {} do
							local base = part:GetAttribute("Base") :: CFrame?
							local size = part:GetAttribute("Size0") :: Vector3?
							if not base then
								part:SetAttribute("Base", part.CFrame)
								part:SetAttribute("Size0", part.Size)
								base, size = part.CFrame, part.Size
							end
							local s0 = size :: Vector3
							part.Size = Vector3.new(s0.X * (0.4 + 0.6 * k), s0.Y * math.max(0.05, k), s0.Z * (0.4 + 0.6 * k))
							part.CFrame = (base :: CFrame) - Vector3.new(0, s0.Y * (1 - math.max(0.05, k)) / 2, 0)
							part.Transparency = 1 - ((part:GetAttribute("Show") :: number?) or 0) * k
							local l = part:FindFirstChildOfClass("PointLight")
							if l then
								l.Enabled = k > 0.05
							end
							for _, e in part:GetChildren() do
								if e:IsA("ParticleEmitter") then
									e.Enabled = k > 0.25
								end
							end
						end
					end
				end
			end
			-- The player: checkpoints, cracked floors, getting caught.
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (root and humanoid) or humanoid.Health <= 0 or caughtNow or moving then
				return
			end
			local p = root.Position
			local level = here :: number
			local built = levels[level]
			if not (built and built.ready) then
				return
			end
			local checks = Cata.checks(level)
			for k, s in checks do
				if k > (reached[level] or 1) and (Vector3.new(s.x, s.y, s.z) - p).Magnitude < Cata.REACH then
					reached[level] = k
					lightRing(level, k)
					toast("Checkpoint! ✓")
					sfx("sparkle")
				end
			end
			rayParams.FilterDescendantsInstances = { built.model }
			local hit = workspace:Raycast(p, Vector3.new(0, -6, 0), rayParams)
			local tag = hit and hit.Instance:GetAttribute("Tag")
			if type(tag) == "string" and string.sub(tag, 1, 8) == "crumble:" and not crumbles[tag] then
				crumble(tag, 0)
			end
			local feet = p.Y - root.Size.Y / 2 - humanoid.HipHeight
			local why = Cata.caught(p.X, feet, p.Z, t, level)
			if why then
				caughtNow = true
				local back = checks[reached[level] or 1]
				sfx("error")
				task.spawn(function()
					local f = fade("#000000", 0.2)
					task.wait(0.25)
					if character and character.Parent then
						-- (The Bone Halls take down the chunks behind you: the checkpoint's are built
						-- again first, or you'd drop through its floor.)
						CheckpointWarp.place(character, CFrame.new(back.x, back.y, back.z) * CFrame.Angles(0, back.yaw or 0, 0), function()
							stream(level, back.x, back.z, true)
						end)
					end
					toast(`{Cata.CAUGHT[why] or "☠"} Back to the checkpoint`)
					task.wait(0.3)
					unfade(f)
					caughtNow = false
				end)
			end
		end)
		player.CharacterAdded:Connect(function()
			caughtNow = false
		end)

		-- -----------------------------------------------------------------------------------
		-- Where the player is: what to build, the light, the banner, the sounds.

		local banner: any = nil
		local placeBanner = script.Parent:FindFirstChild("PlaceBanner")
		if placeBanner then
			pcall(function()
				banner = require(placeBanner :: any)
			end)
		end
		local placeSounds = script.Parent:FindFirstChild("PlaceSounds")
		if placeSounds then
			pcall(function()
				-- (The sewer's own dripping, echoing bed, deeper down.)
				(require(placeSounds :: any) :: any).place("catacombs", function(p: Vector3): number
					return Cata.depth(p.X, p.Y, p.Z)
				end, "sewer", { "drip" })
			end)
		end
		local greeted: { [number]: boolean } = {}

		local wait = 0
		RunService.Heartbeat:Connect(function(dt)
			wait -= dt
			if wait > 0 then
				return
			end
			wait = 0.3
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local p = if root then root.Position elseif cam then cam.CFrame.Position else nil
			if not p then
				return
			end
			-- Up top.
			local s = Cata.SILAS
			local nearTop = Cata.nearShack(p.X, p.Z, Cata.SHACK_NEAR) or (p.X - s.x) ^ 2 + (p.Z - s.z) ^ 2 < Cata.NEAR * Cata.NEAR
			if nearTop and p.Y > -60 then
				if not top then
					task.spawn(buildTop)
				end
			elseif top and not (Cata.nearShack(p.X, p.Z, Cata.SHACK_NEAR + 150) or (p.X - s.x) ^ 2 + (p.Z - s.z) ^ 2 < (Cata.NEAR + 150) ^ 2) then
				clearTop()
			end
			-- The gate, down in the sewer.
			local g = Cata.GATE
			gate(Sewer.inside(p.X, p.Y - 3, p.Z) and (p.X - g.x) ^ 2 + (p.Z - g.z) ^ 2 < GATE_NEAR * GATE_NEAR)
			-- The levels.
			local level = Cata.levelAt(p.X, p.Y, p.Z, here)
			-- (Down in the Endless Depths, under level 4: client/Depths has the light and the floors.)
			local inDepths = player:GetAttribute("InDepths") == true
			if inDepths then
				level = nil
			end
			-- (Still deep under the sewer but outside every level's box, a fall or a squeeze past
			-- a wall: stay on the level you were on, its light and its floors, never the open sky.)
			if level == nil and here ~= nil and p.Y < Cata.LEVELS[1].y + 20 and not inDepths then
				level = here
			end
			if level then
				if not moving then
					task.spawn(stream, level, p.X, p.Z)
				end
				ways(level)
			end
			for k in levels do
				if k ~= level and not moving then
					clearLevel(k)
					unways(k)
				end
			end
			showCar(level == 4)
			if level ~= here then
				here = level
				-- (Leaving, only our own light goes: stepping up into the sewer, its light may be on
				-- already, and clearing it gave the sewer the town's daylight, 2026-12-21.)
				if level then
					DayNight.setIndoor(LOOKS[level])
				elseif table.find(LOOKS, DayNight.indoor) then
					DayNight.setIndoor(nil)
				end
				-- (The HUD's town buttons step aside while you explore: client/Hud EXPLORE_HIDE.)
				player:SetAttribute("ExploringCatacombs", if level then true else nil)
				if level then
					refreshLevels()
					local L = Cata.LEVELS[level]
					if banner and type(banner.show) == "function" then
						pcall(banner.show, L.name, if greeted[level] then nil else `The Catacombs, level {level}`, "💀", true)
					end
					greeted[level] = true
				end
			end
		end)
	end)
end

return Catacombs
