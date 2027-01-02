--!strict
-- What players' feet do to the ground: a soft step as each foot comes down, different on road, grass, earth,
-- wood and snow (tools/audio/stepfx.py), a little dust behind a sprint, and a puff with a low thud as they
-- land a jump or pull up hard. For you and the players near you; client/AvatarMotion runs it each frame.
-- The steps follow the feet themselves, so they fit whatever walk a player wears.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Sounds = script.Parent:WaitForChild("Sounds")
local Mixer = require(Sounds:WaitForChild("Mixer")) :: any
local Sfx = require(Sounds:WaitForChild("Sfx")) :: any

local Footsteps = {}

local HEAR, HEAR_LOW = 60, 35 -- studs from the camera: whose steps are heard
local KINDS = 4 -- of each step
local GAP = 0.13 -- seconds at least between steps

type Dust = { colour: Color3, k: number } -- `k`: how much of it
-- (`loose`: a sprint kicks some up. Off a road or a lawn it was round puffs and a smoky trail: Studio, 2027-01-02.)
type Ground = { sound: string, dust: Dust, loose: boolean? }
local function dust(hex: string, k: number): Dust
	return { colour = Color3.fromHex(hex), k = k }
end
local HARD: Ground = { sound = "hard", dust = dust("#d8d4cc", 0.4) }
local GRASS: Ground = { sound = "grass", dust = dust("#b8b08a", 0.5) }
local EARTH: Ground = { sound = "earth", dust = dust("#c9b28f", 1), loose = true }
local SAND: Ground = { sound = "earth", dust = dust("#f0e2c0", 1), loose = true }
local WOOD: Ground = { sound = "wood", dust = dust("#d8ccb8", 0.3) }
local SNOW: Ground = { sound = "snow", dust = dust("#ffffff", 0.6), loose = true }
local GROUND: { [string]: Ground } = {
	Grass = GRASS,
	LeafyGrass = GRASS,
	Ground = EARTH,
	Mud = EARTH,
	Sand = SAND,
	Sandstone = SAND,
	Salt = SAND,
	Wood = WOOD,
	WoodPlanks = WOOD,
	Snow = SNOW,
	Glacier = SNOW,
}
function Footsteps.ground(material: Enum.Material): Ground
	return GROUND[material.Name] or HARD
end

export type Feet = {
	left: BasePart,
	right: BasePart,
	low: number, -- which foot's down: -1 left, 1 right, 0 not known
	last: number, -- seconds since the last step
	kind: number,
	skid: number, -- seconds until they can skid again
	part: Part?,
	emit: ParticleEmitter?,
	quiet: { { it: Sound, was: SoundGroup? } }, -- Roblox's own running and landing sounds
}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
params.RespectCanCollide = true -- (what they stand on)

function Footsteps.new(character: Model): Feet?
	local l, r = character:FindFirstChild("LeftFoot"), character:FindFirstChild("RightFoot")
	if not (l and r and l:IsA("BasePart") and r:IsA("BasePart")) then
		return nil
	end
	return { left = l, right = r, low = 0, last = 1, kind = 0, skid = 0, part = nil, emit = nil, quiet = {} }
end

-- Roblox's own steps (one plastic loop for every ground) give way to these, once these are uploaded.
local silent: SoundGroup? = nil
local function hush(f: Feet, root: BasePart)
	if #f.quiet > 0 then
		return
	end
	local ours = Sfx.find("step-hard-1")
	if not ours or ours.id == 0 then
		return
	end
	for _, name in { "Running", "Landing" } do
		local s = root:FindFirstChild(name)
		if s and s:IsA("Sound") then
			if not silent then
				local g = Instance.new("SoundGroup")
				g.Name = "OwnSteps"
				g.Volume = 0
				g.Parent = SoundService
				silent = g
			end
			table.insert(f.quiet, { it = s, was = s.SoundGroup })
			s.SoundGroup = silent
		end
	end
end
local function unhush(f: Feet)
	for _, q in f.quiet do
		if q.it.Parent then
			q.it.SoundGroup = q.was
		end
	end
	table.clear(f.quiet)
end

local function play(f: Feet, root: BasePart, name: string, volume: number, speed: number)
	local sp, at = Sfx.find(name)
	local s: Sound? = if at then Mixer.sound(sp.id, Mixer.effects, "Step") else nil
	if not s then
		return
	end
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = 70
	s.Parent = root
	Mixer.region(s, at.start, at.length)
	s.PlaybackSpeed = speed
	s.Volume = volume
	s:Play()
	task.delay(at.length / speed + 0.3, s.Destroy, s)
end

local function puff(f: Feet, at: Vector3, way: Vector3, g: Ground, n: number, size: number, low: boolean, round: boolean?)
	local part, emit = f.part, f.emit
	if not (part and emit and part.Parent) then
		local p = Instance.new("Part")
		p.Name = "StepDust"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(1.2, 0.2, 1.2)
		p.Parent = workspace
		local e = Instance.new("ParticleEmitter")
		-- (Wispy and soft all round: smokehaze's firm edges read as bubbles in Studio, 2027-01-02.)
		local pic = AuraTextures.stormpuff
		if pic and pic.id ~= 0 then
			Pictures.set(e, "Texture", pic.id)
		else
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		end
		e.Enabled = false
		-- (Toward the camera, and rising as it grows, or the ground cuts each puff off flat.)
		e.ZOffset = 2.5
		e.Shape = Enum.ParticleEmitterShape.Box
		e.EmissionDirection = Enum.NormalId.Front
		e.Lifetime = NumberRange.new(0.55, 1)
		e.Drag = 3
		e.Acceleration = Vector3.new(0, 3.5, 0)
		-- (Low and wide, and near level: turned any way up, the thin middle of the picture made rings of them.)
		e.Squash = NumberSequence.new(-0.5)
		e.Rotation = NumberRange.new(-18, 18)
		e.RotSpeed = NumberRange.new(-14, 14)
		e.LightInfluence = 1
		e.Parent = p
		part, emit = p, e
		f.part, f.emit = p, e
	end
	local p, e = part :: Part, emit :: ParticleEmitter
	p.CFrame = CFrame.lookAt(at + Vector3.new(0, 0.45, 0), at + Vector3.new(0, 0.8, 0) + way)
	-- (Out to all sides from a landing; wide enough to be seen past their own legs.)
	p.Size = if round then Vector3.new(2.6, 0.2, 2.2) else Vector3.new(1.2, 0.2, 1)
	e.Speed = if round then NumberRange.new(4, 9) else NumberRange.new(1.5, 4.5)
	e.SpreadAngle = if round then Vector2.new(180, 15) else Vector2.new(50, 20)
	e.Color = ColorSequence.new(g.dust.colour)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2 * size, 0.3 * size),
		NumberSequenceKeypoint.new(0.35, 2.5 * size, 0.5 * size),
		NumberSequenceKeypoint.new(1, 4 * size, 0.7 * size),
	})
	local clear = math.max(0.1, 1 - 0.95 * math.sqrt(g.dust.k))
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	e:Emit(math.max(1, math.round(n * (0.4 + 0.6 * g.dust.k) * (if low then 0.5 else 1))))
end

-- The ground under them, if there is some (and it isn't water).
local function under(root: BasePart, character: Model, reach: number): RaycastResult?
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params)
	return if hit and hit.Material ~= Enum.Material.Water then hit else nil
end

-- Whether they're standing on snow or ice.
function Footsteps.onSnow(character: Model, root: BasePart): boolean
	local hit = under(root, character, 6)
	return hit ~= nil and (Footsteps.ground(hit.Material) == SNOW or hit.Material == Enum.Material.Ice)
end

-- One frame of one player. `speed` along the ground, `landed` how hard they just came down (0: they didn't),
-- `push` how fast they're speeding up (studs a second a second), `away` studs from the camera.
function Footsteps.step(f: Feet, character: Model, root: BasePart, speed: number, sprint: number, landed: number, push: number, away: number, low: boolean, dt: number)
	hush(f, root)
	f.last += dt
	f.skid = math.max(0, f.skid - dt)
	local heard = away < (if low then HEAR_LOW else HEAR)
	local v = root.AssemblyLinearVelocity
	local way = if speed > 1 then Vector3.new(v.X, 0, v.Z).Unit else root.CFrame.LookVector
	local reach = math.max(5, root.Position.Y - math.min(f.left.Position.Y, f.right.Position.Y) + 1.5)
	if landed > 0 then
		local hit = under(root, character, reach)
		if hit then
			local g = Footsteps.ground(hit.Material)
			if heard then
				f.kind = f.kind % KINDS + 1
				play(f, root, `step-land-{f.kind % 2 + 1}`, 0.5 + 0.5 * landed, 1.08 - 0.16 * landed)
				play(f, root, `step-{g.sound}-{f.kind}`, 0.9, 0.9)
			end
			puff(f, hit.Position, root.CFrame.LookVector, g, 12 + 10 * landed, 1.1 + 0.5 * landed, low, true)
		end
		f.last = 0
		return
	end
	-- Pulling up hard from a run.
	if push < -60 and speed > 6 and f.skid == 0 then
		f.skid = 0.6
		local hit = under(root, character, reach)
		if hit then
			puff(f, hit.Position + way * 0.8, way, Footsteps.ground(hit.Material), 12, 1.1, low, true)
		end
	end
	if speed < 3 then
		f.low = 0
		return
	end
	-- The lower foot is the one that's down: a step is when that changes over.
	local cf = root.CFrame
	local d = cf:PointToObjectSpace(f.left.Position).Y - cf:PointToObjectSpace(f.right.Position).Y
	local margin = f.left.Size.Y * 0.25
	local now = if d < -margin then -1 elseif d > margin then 1 else f.low
	if now == f.low then
		return
	end
	local first = f.low == 0
	f.low = now
	if first or f.last < GAP then
		return
	end
	f.last = 0
	local hit = under(root, character, reach)
	if not hit then
		return
	end
	local g = Footsteps.ground(hit.Material)
	if heard then
		-- (Never the same one twice running.)
		f.kind = (f.kind + math.random(0, KINDS - 2)) % KINDS + 1
		play(f, root, `step-{g.sound}-{f.kind}`, (0.5 + 0.35 * sprint) * (0.9 + 0.2 * math.random()), 0.95 + 0.1 * math.random())
	end
	if sprint > 0.5 and g.loose then
		local foot = if now < 0 then f.left else f.right
		puff(f, Vector3.new(foot.Position.X, hit.Position.Y, foot.Position.Z), -way, g, 5, 0.75, low)
	end
end

function Footsteps.drop(f: Feet)
	unhush(f)
	local p = f.part
	if p then
		f.part, f.emit = nil, nil
		task.delay(1, p.Destroy, p)
	end
end

return Footsteps
