--!strict
-- Rave Mode going wild, around the player (Roblox only; client/Rave calls it every frame of a
-- rave and once a frame after, so it fades out instead of cutting off):
--   - the screen: a colour grade that takes the beat's colour, more saturation and contrast, and a
--     soft bloom that swells on the kick and the drop; the camera nudges on each kick (a hair of
--     zoom and roll, never a jolt);
--   - the world: laser towers in a ring round the player sweeping beams across the ground and up
--     into the sky, wide searchlights fanning over the far town, coloured lights circling and
--     washing the ground, and glitter drifting down out of the night.
-- Everything moves on the music's own beat (Rave.beatNow) and every change of colour slides
-- (RaveTime.slide): no hard cuts and no full-screen strobe. Reduce flashing (CalmFlashing) keeps
-- only a slow colour wash and gentle lights; Roblox's reduced motion drops the camera nudge and
-- the sweeps. While another screen has the camera (a race, an arcade game, a scene) the world
-- part and the camera nudge stand down; the grade fades to nothing there too.
--
--   RaveFx.step(info)   info = nil once the rave's over (it fades out, then tidies away), or
--     { b = techno.technoBeat(...), hue = degrees, colour = Color3 (the club colour, slid),
--       toDrop = ms to the drop, t = seconds on the music's clock since the drop,
--       calm = Reduce flashing, still = reduced motion, away = another screen has the camera }

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RaveFx = {}

export type Info = {
	b: any,
	hue: number,
	colour: Color3,
	toDrop: number,
	t: number,
	calm: boolean,
	still: boolean,
	away: boolean,
}

local TOWERS = 6
local TOWER_R = 72
local TOWER_H = 46
local SEARCH = 4
local SEARCH_R = 170
local ORBS = 4
local ORB_R = 24
local GLITTER = "rbxasset://textures/particles/sparkles_main.dds"

-- CSS hsl(h 100% l%) as a Color3.
local function hsl(h: number, l: number): Color3
	local function f(n: number): number
		local k = (n + h / 30) % 12
		local a = math.min(l, 1 - l)
		return l - a * math.max(-1, math.min(k - 3, 9 - k, 1))
	end
	return Color3.new(f(0), f(8), f(4))
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- A sweep back and forth, period p seconds, eased at each end (no snap at the turn).
local function sweep(t: number, p: number, phase: number): number
	local u = ((t / p) + phase) % 2
	return smooth(if u < 1 then u else 2 - u) * 2 - 1
end

-- How much of the effect is showing (eased in and out), and the world part on its own.
local live = 0
local world = 0
-- The clock the fades run on (the preview steps its own).
RaveFx.clock = os.clock
local lastClock = os.clock()

-- ---------- The screen ----------
local grade: ColorCorrectionEffect? = nil
local bloom: BloomEffect? = nil

local function screenFx()
	if not grade or not grade.Parent then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = "RaveGrade"
		g.Parent = Lighting
		grade = g
	end
	if not bloom or not bloom.Parent then
		local b = Instance.new("BloomEffect")
		b.Name = "RaveBloom"
		b.Size = 40
		b.Threshold = 0.85
		b.Intensity = 0
		b.Parent = Lighting
		bloom = b
	end
end

-- The camera nudge: added after every camera script has placed the camera, and taken back off at
-- the start of the next frame (only if nobody has moved the camera since), so it never builds up.
local nudge = { cf = CFrame.identity, fov = 0, setCf = nil :: CFrame?, setFov = nil :: number? }
local want = { cf = CFrame.identity, fov = 0 }
local bound = false
local function bindCamera()
	if bound then
		return
	end
	bound = true
	RunService:BindToRenderStep("RaveFxUndo", Enum.RenderPriority.First.Value, function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if nudge.setCf and cam.CFrame == nudge.setCf then
			cam.CFrame = cam.CFrame * nudge.cf:Inverse()
		end
		if nudge.setFov and math.abs(cam.FieldOfView - nudge.setFov) < 1e-3 then
			cam.FieldOfView -= nudge.fov
		end
		nudge.setCf, nudge.setFov, nudge.cf, nudge.fov = nil, nil, CFrame.identity, 0
	end)
	RunService:BindToRenderStep("RaveFxNudge", Enum.RenderPriority.Last.Value, function()
		local cam = workspace.CurrentCamera
		if not cam or (want.fov == 0 and want.cf == CFrame.identity) then
			return
		end
		nudge.cf, nudge.fov = want.cf, want.fov
		cam.CFrame = cam.CFrame * want.cf
		cam.FieldOfView = math.clamp(cam.FieldOfView + want.fov, 1, 120)
		nudge.setCf, nudge.setFov = cam.CFrame, cam.FieldOfView
	end)
end
local function unbindCamera()
	if not bound then
		return
	end
	bound = false
	want.cf, want.fov = CFrame.identity, 0
	-- By now the nudge has been nothing for the whole fade-out, so there's nothing left to undo.
	pcall(RunService.UnbindFromRenderStep, RunService, "RaveFxNudge")
	pcall(RunService.UnbindFromRenderStep, RunService, "RaveFxUndo")
end

-- ---------- The world rig ----------
type Rig = {
	folder: Folder,
	base: Part,
	sky: Part,
	lasers: { { beam: Beam, at: Attachment, tower: number, up: boolean } },
	search: { { beam: Beam, at: Attachment, foot: Attachment } },
	orbs: { { at: Attachment, light: PointLight } },
	glitter: ParticleEmitter,
}
local rig: Rig? = nil
local focus: Vector3? = nil

local function part(name: string, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function beam(a0: Attachment, a1: Attachment, w0: number, w1: number, parent: Instance): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = w0
	b.Width1 = w1
	b.FaceCamera = true
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Brightness = 3
	b.Segments = 1
	b.Transparency = NumberSequence.new(1)
	b.Parent = parent
	return b
end

local function buildRig(): Rig
	local folder = Instance.new("Folder")
	folder.Name = "RaveRig"
	local base = part("Base", Vector3.new(1, 1, 1), folder)
	local sky = part("Sky", Vector3.new(140, 1, 140), folder)
	local lasers = {}
	for i = 1, TOWERS do
		local a = (i - 1) / TOWERS * math.pi * 2
		local top = Instance.new("Attachment")
		top.Name = `Tower{i}`
		top.Position = Vector3.new(math.cos(a) * TOWER_R, TOWER_H, math.sin(a) * TOWER_R)
		top.Parent = base
		-- Two beams from each tower: one sweeping the ground across the ring, one fanning skyward.
		for _, up in { false, true } do
			local at = Instance.new("Attachment")
			at.Name = `Aim{i}{if up then "Up" else "Down"}`
			at.Parent = base
			table.insert(lasers, { beam = beam(top, at, 0.45, if up then 1.4 else 0.9, folder), at = at, tower = i, up = up })
		end
	end
	local search = {}
	for i = 1, SEARCH do
		local foot = Instance.new("Attachment")
		foot.Name = `Search{i}`
		local a = (i - 0.5) / SEARCH * math.pi * 2
		foot.Position = Vector3.new(math.cos(a) * SEARCH_R, 0, math.sin(a) * SEARCH_R)
		foot.Parent = base
		local at = Instance.new("Attachment")
		at.Name = `SearchAim{i}`
		at.Parent = base
		table.insert(search, { beam = beam(foot, at, 7, 30, folder), at = at, foot = foot })
	end
	local orbs = {}
	for i = 1, ORBS do
		local at = Instance.new("Attachment")
		at.Name = `Orb{i}`
		at.Parent = base
		local light = Instance.new("PointLight")
		light.Range = 42
		light.Brightness = 0
		light.Shadows = false
		light.Parent = at
		table.insert(orbs, { at = at, light = light })
	end
	local glitter = Instance.new("ParticleEmitter")
	glitter.Name = "Glitter"
	glitter.Texture = GLITTER
	glitter.EmissionDirection = Enum.NormalId.Bottom
	glitter.Lifetime = NumberRange.new(3, 4.5)
	glitter.Speed = NumberRange.new(5, 9)
	glitter.SpreadAngle = Vector2.new(25, 25)
	glitter.Rotation = NumberRange.new(0, 360)
	glitter.RotSpeed = NumberRange.new(-90, 90)
	glitter.LightEmission = 1
	glitter.LightInfluence = 0
	glitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(1, 0) })
	glitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) })
	glitter.Rate = 0
	glitter.Parent = sky
	folder.Parent = workspace
	return { folder = folder, base = base, sky = sky, lasers = lasers, search = search, orbs = orbs, glitter = glitter }
end

-- Where the show stands: round the player (walking or driving), else what the camera looks at.
local function where(): Vector3?
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position - Vector3.new(0, 3, 0)
	end
	local cam = workspace.CurrentCamera
	return if cam then cam.Focus.Position else nil
end

local function drawRig(R: Rig, info: Info, amt: number, dt: number)
	local spot = where()
	if spot then
		-- Follows the player smoothly (and jumps after a teleport).
		if not focus or (spot - focus).Magnitude > 200 then
			focus = spot
		else
			focus = (focus :: Vector3):Lerp(spot, 1 - math.exp(-dt / 0.4))
		end
	end
	if not focus then
		return
	end
	local f = focus :: Vector3
	R.base.CFrame = CFrame.new(f)
	R.sky.CFrame = CFrame.new(f + Vector3.new(0, 34, 0))
	local b = info.b
	local tk = if info.calm then 0.25 else b.kick
	local t = info.t
	-- In the build-up the lasers wake slowly; the sweeps run on two-bar (3.2 s) swings.
	local moving = not info.still
	local swing = if moving then 1 else 0
	for i, L in R.lasers do
		local a = (L.tower - 1) / TOWERS * math.pi * 2
		local beamOn = not info.calm
		L.beam.Enabled = beamOn and amt > 0.01
		if L.beam.Enabled then
			local s = sweep(t, 3.2, (L.tower % 2) * 0.5 + (if L.up then 0.25 else 0)) * swing
			local aim: Vector3
			if L.up then
				-- Up into the sky, leaning out and fanning side to side.
				local yaw = a + s * 0.9
				aim = Vector3.new(math.cos(a) * TOWER_R + math.cos(yaw) * 120, 260, math.sin(a) * TOWER_R + math.sin(yaw) * 120)
			else
				-- Across the ground on the far side of the ring, through the middle.
				local yaw = a + math.pi + s * 0.75
				aim = Vector3.new(math.cos(yaw) * TOWER_R * 1.6, 0, math.sin(yaw) * TOWER_R * 1.6)
			end
			L.at.Position = aim
			L.beam.Color = ColorSequence.new(hsl((info.hue + i * 37) % 360, 0.6))
			local o = math.clamp((0.3 + 0.5 * tk + 0.3 * b.drop) * amt, 0, 0.92)
			L.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - o), NumberSequenceKeypoint.new(0.8, 1 - o * 0.7), NumberSequenceKeypoint.new(1, 1) })
		end
	end
	for i, S in R.search do
		S.beam.Enabled = amt > 0.01
		local a = (i - 0.5) / SEARCH * math.pi * 2
		-- Slow, wide sweeps: four bars a swing, half of that with Reduce flashing on (calmer still).
		local s = if moving then sweep(t, if info.calm then 12.8 else 6.4, i * 0.5) else 0
		local lean = a + math.pi + s * 0.6
		S.at.Position = S.foot.Position + Vector3.new(math.cos(lean) * 140, 420, math.sin(lean) * 140)
		S.beam.Color = ColorSequence.new(hsl((info.hue + 180 + i * 50) % 360, 0.65))
		local o = math.clamp((0.18 + 0.12 * tk) * amt, 0, 0.5)
		S.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - o), NumberSequenceKeypoint.new(1, 1) })
	end
	for i, O in R.orbs do
		-- Circling the player, two one way and two the other, washing the ground in colour.
		local dir = if i % 2 == 0 then -1 else 1
		local a = (i - 1) / ORBS * math.pi * 2 + dir * t * (if moving then 0.9 else 0.2)
		O.at.Position = Vector3.new(math.cos(a) * ORB_R, 11, math.sin(a) * ORB_R)
		O.light.Color = hsl((info.hue + i * 90) % 360, 0.55)
		O.light.Brightness = (1.2 + 2.2 * tk) * amt
	end
	local g = R.glitter
	g.Rate = (if info.calm then 12 else 45 + 35 * b.drop) * amt
	g.Color = ColorSequence.new(hsl(info.hue, 0.7), hsl((info.hue + 120) % 360, 0.7))
end

local function hideRig(R: Rig)
	for _, L in R.lasers do
		L.beam.Enabled = false
	end
	for _, S in R.search do
		S.beam.Enabled = false
	end
	for _, O in R.orbs do
		O.light.Brightness = 0
	end
	R.glitter.Rate = 0
end

local function tidy()
	if rig then
		rig.folder:Destroy()
		rig = nil
	end
	focus = nil
	if grade then
		grade:Destroy()
		grade = nil
	end
	if bloom then
		bloom:Destroy()
		bloom = nil
	end
	unbindCamera()
end

-- The last frame's info, so the fade-out keeps the colours it had.
local lastInfo: Info? = nil

function RaveFx.step(info: Info?)
	local c = RaveFx.clock()
	local dt = math.clamp(c - lastClock, 0, 0.25)
	lastClock = c
	-- Fades in through the build-up's last seconds; fades out over a second or so once it's over.
	local target = 0
	if info then
		target = if info.toDrop > 0 then 0.35 + 0.65 * smooth(1 - info.toDrop / 10000) else 1
		lastInfo = info
	end
	live += (target - live) * (1 - math.exp(-dt / 0.5))
	local wTarget = if info and not info.away then target else 0
	world += (wTarget - world) * (1 - math.exp(-dt / 0.35))
	local use = info or lastInfo
	if not use or (not info and live < 0.01) then
		if live < 0.01 or not use then
			live, world = 0, 0
			lastInfo = nil
			tidy()
		end
		return
	end
	local I = use :: Info
	local b = I.b
	local tk = if I.calm then 0.2 + 0.1 * math.sin((b.n / 32) * math.pi) else b.kick
	local drop = if I.calm then 0 else b.drop

	-- The screen.
	screenFx()
	local G = grade :: ColorCorrectionEffect
	local away = if I.away then 0.4 else 1
	local a = live * away
	G.TintColor = Color3.new(1, 1, 1):Lerp(I.colour, (0.12 + 0.1 * tk) * a)
	G.Saturation = (0.28 + 0.12 * tk) * a
	G.Contrast = (0.08 + 0.06 * tk) * a
	G.Brightness = (if I.calm then 0 else 0.03 * tk + 0.04 * drop) * a
	local B = bloom :: BloomEffect
	-- Saver graphics turn the town's glow off (Prefs); this one follows it.
	local glow = Lighting:FindFirstChild("Glow")
	B.Enabled = not (glow and glow:IsA("BloomEffect") and not glow.Enabled)
	B.Intensity = (0.2 + (if I.calm then 0.1 else 0.45 * tk + 0.5 * drop)) * a

	-- The camera: a hair of zoom and roll on each kick, a little more on the drop.
	if not I.calm and not I.still and not I.away and info then
		bindCamera()
		local side = b.side or 1
		want.fov = -(1.1 * tk + 2.5 * drop) * live
		want.cf = CFrame.Angles(0, 0, math.rad(0.35 * tk * side) * live)
	else
		want.cf, want.fov = CFrame.identity, 0
	end

	-- The world.
	if world > 0.01 then
		rig = rig or buildRig()
		drawRig(rig :: Rig, I, world, dt)
	elseif rig then
		hideRig(rig)
	end
end

return RaveFx
