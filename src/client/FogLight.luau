--!strict
-- Light standing in the fog, which is what makes it look like a body of air and not a picture laid on
-- the ground (Kegan, 2026-12-29: "Volumetric fog"). Roblox has no volumetric fog of its own, so the
-- light is drawn where it would hang, only while there is fog there to catch it (client/GroundFog's
-- amount, DayNight.mist, and FogLook.thickness for the bank rolling through):
--
--   - under each street lamp near you at night, a soft cone of its own colour down to the ground;
--   - ahead of your own car's headlights at night, two soft beams;
--   - at sunrise and sunset, slanting shafts of low sun, best where a building or a hill's shadow
--     leaves off, brighter the nearer you look to the sun.
--
-- All of it is one soft picture (AuraTextures.foglight) on camera-facing Beams: no rings, no edges.
-- Everything eases, fades before you reach it, and stands down with the fog: in races, indoors,
-- underground and in wind. Phones and Saver graphics get fewer cones and no shafts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local FogLook = require(Shared:WaitForChild("FogLook")) :: any
local SunPath = require(Shared:WaitForChild("SunPath")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Reflections = require(script.Parent:WaitForChild("Reflections")) :: any

local FogLight = {}

-- How strong each is in the thickest fog (1 = solid light). Kegan's rule: no glow blobs, nothing washed out.
-- (Studio 2026-12-29: at 0.8 the street's cones could hardly be seen from the road; under 10 studs up they lit the post and not the air.)
FogLight.LAMP = { strength = 1, bright = 1.7, reach = 160, low = 10, high = 60, count = 8, countLow = 3 }
-- (Studio: 17 wide at the far end, from behind the car they stood up over its roof like two puffs.)
FogLight.HEAD = { strength = 0.6, length = 80, from = 1.8, to = 9 }
-- (Studio: hard to make out at 1; at 1.5 one was a pale smudge across a building.)
FogLight.SUN = { strength = 1.2, count = 12, near = 40, far = 220, long = 210, wide = 26, open = 0.75 }
local WARM = Color3.fromHex("#ffcf98")

type Ray = { part: Part, a0: Attachment, a1: Attachment, beam: Beam, alpha: number }
local folder: Folder? = nil

local function ray(name: string): Ray
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.zero, Vector3.zero
	a0.Parent, a1.Parent = p, p
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.FaceCamera = true
	b.Segments = 10
	Pictures.set(b, "Texture", AuraTextures.foglight.id)
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureLength = 1
	b.TextureSpeed = 0.03 -- (the billows drift through the light)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Enabled = false
	b.Parent = p
	p.Parent = folder
	return { part = p, a0 = a0, a1 = a1, beam = b, alpha = 0 }
end

-- How strongly a light shows: nothing at either end, full at `inn` along it, less than half at `out`.
local function show(r: Ray, alpha: number, inn: number, out: number)
	-- (In steps of a two-hundredth, so nothing is written on frames that change nothing you could see.)
	alpha = math.round(math.clamp(alpha, 0, 1) * 200) / 200
	if alpha == r.alpha then
		return
	end
	r.alpha = alpha
	r.beam.Enabled = alpha > 0
	if alpha > 0 then
		r.beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(inn, 1 - alpha),
			NumberSequenceKeypoint.new(out, 1 - alpha * 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- ---------- Street lamps ----------
-- (Each keeps its own cone while it's among the nearest, so none hops from lamp to lamp.)
local cones: { [BasePart]: { ray: Ray, level: number } } = {}
local spare: { Ray } = {}

local function stepLamps(eye: Vector3, fog: number, t: number, dt: number)
	local L = FogLight.LAMP
	local lamps, night = Reflections.lamps()
	local most = if Detail.low() then L.countLow else L.count
	local keep: { [BasePart]: number } = {}
	if fog > 0.02 and night > 0.02 then
		local n = 0
		for _, p in lamps do
			if n >= most then
				break
			end
			-- (Not a lantern hung on a post or an arch: at Snowcrest's gate its cone lit up the woodwork, Studio 2026-12-29.)
			local g = if string.find(string.lower(p.Name), "lantern", 1, true) then nil else Reflections.ground(p)
			local h = if g then p.Position.Y - g else 0
			if h > L.low and h < L.high then
				n += 1
				keep[p] = h
			end
		end
	end
	local k = 1 - math.exp(-dt / 0.7)
	for p, h in keep do
		if not cones[p] then
			local r = table.remove(spare) or ray("LampCone")
			local s = p.Size
			local top = p.Position - Vector3.new(0, s.Y * 0.3, 0)
			r.part.CFrame = CFrame.new(top)
			r.a0.Position = Vector3.new(0, 0.6, 0)
			r.a1.Position = Vector3.new(0, -h * 0.97, 0)
			r.beam.Width0 = math.clamp(math.max(s.X, s.Z) * 1.6, 2, 6)
			r.beam.Width1 = math.clamp(h * 1.15, 8, 30)
			r.beam.Color = ColorSequence.new(p.Color)
			r.beam.Brightness = L.bright
			cones[p] = { ray = r, level = 0 }
		end
	end
	for p, c in cones do
		c.level += ((if keep[p] then 1 else 0) - c.level) * k
		if not p.Parent or (not keep[p] and c.level < 0.02) then
			show(c.ray, 0, 0.1, 0.6)
			table.insert(spare, c.ray)
			cones[p] = nil
		else
			local at = p.Position
			local d = eye - at
			local seen = FogLook.coneSeen(math.sqrt(d.X * d.X + d.Z * d.Z), d.Y, L.reach)
			-- (Some light always hangs under a lamp in fog; a bank rolling by doubles it.)
			local thick = 0.45 + 0.55 * FogLook.thickness(at.X, at.Z, t, fog)
			show(c.ray, L.strength * smooth(0, 0.7, fog) * thick * night * seen * c.level, 0.1, 0.6)
		end
	end
end

-- ---------- Your headlights ----------
local heads: { Ray } = {}
local headLevel = 0

local function stepHeads(fog: number, t: number, dt: number)
	local H = FogLight.HEAD
	local char = Players.LocalPlayer.Character
	-- (client/Reflections hangs this at the nose of the car you drive, at night.)
	local lamp = char and char:FindFirstChild("Headlights") :: BasePart?
	local _, night = Reflections.lamps()
	local want = if lamp then smooth(0, 0.7, fog) * night else 0
	headLevel += (want - headLevel) * (1 - math.exp(-dt / 0.5))
	if not lamp or headLevel < 0.01 then
		for _, r in heads do
			show(r, 0, 0.05, 0.4)
		end
		return
	end
	local cf = (lamp :: BasePart).CFrame
	-- Level with the road, not dipped like the lamp itself: the light hangs in the air ahead.
	local look = (cf * CFrame.Angles(math.rad(8), 0, 0)).LookVector
	local thick = 0.6 + 0.4 * FogLook.thickness(cf.X, cf.Z, t, fog)
	for i = 1, 2 do
		local r = heads[i]
		if not r then
			r = ray("HeadBeam")
			r.beam.Color = ColorSequence.new(Reflections.HEAD.color)
			r.beam.Width0, r.beam.Width1 = H.from, H.to
			heads[i] = r
		end
		local side = if i == 1 then -1 else 1
		local from = cf.Position + cf.RightVector * side * 2.2
		r.part.CFrame = CFrame.lookAt(from, from + look)
		r.a1.Position = Vector3.new(side * 2, -0.4, -H.length)
		show(r, H.strength * headLevel * thick, 0.05, 0.4)
	end
end

-- ---------- The low sun's shafts ----------
type Shaft = { ray: Ray, born: number, life: number, at: Vector3, edge: number, on: boolean }
local shafts: { Shaft } = {}
local lastTry = -math.huge
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

-- Finds a spot for one ahead of you: on the ground, in the sun; `edge` is 1 where a shadow ends right
-- beside it (a building's or a hill's), less in the open, where only a gap in the cloud makes one.
local function spot(eye: Vector3, look: Vector3, sun: Vector3): (Vector3?, number)
	local S = FogLight.SUN
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		return nil, 0
	end
	local a = math.atan2(flat.Z, flat.X) + (math.random() - 0.5) * 1.5
	local r = S.near + (S.far - S.near) * math.random()
	local hit = workspace:Raycast(Vector3.new(eye.X + math.cos(a) * r, eye.Y + 40, eye.Z + math.sin(a) * r), Vector3.new(0, -160, 0), rayParams)
	if not hit or hit.Normal.Y < 0.7 then
		return nil, 0
	end
	local g = hit.Position + Vector3.new(0, 2, 0)
	if workspace:Raycast(g, sun * 500, rayParams) then
		return nil, 0
	end
	local across = Vector3.yAxis:Cross(sun).Unit * 16
	local edge = workspace:Raycast(g + across, sun * 500, rayParams) or workspace:Raycast(g - across, sun * 500, rayParams)
	return g, if edge then 1 else S.open
end

local function stepSun(cam: CFrame, fog: number, t: number, phase: number)
	local S = FogLight.SUN
	local night, dusk = clock.nightAmount(phase), clock.duskAmount(phase)
	-- (Gone before the moon takes the sun's place, as DayNight's sun rays are.)
	local low = dusk * math.clamp((0.45 - night) / 0.2, 0, 1) * (1 - 0.8 * DayNight.cover)
	local on = if Detail.low() then 0 else low * smooth(0, 0.7, fog)
	local sx, sy, sz = SunPath.towards(phase, night)
	local sun = Vector3.new(sx, sy, sz)
	local eye = cam.Position
	local free: Shaft? = nil
	for _, s in shafts do
		if s.on then
			local age = t - s.born
			local to = s.at + sun * (S.long * 0.3) - eye
			local d = to.Magnitude
			if age >= s.life or on <= 0.01 or d > S.far * 1.6 then
				s.on = false
				show(s.ray, 0, 0.55, 0.85)
			else
				-- (Seen end on, one is a bright smudge in the sky and not a shaft: gone before that.)
				local side = smooth(0.32, 0.62, to.Unit:Cross(sun).Magnitude)
				local shine = 0.5 + 0.5 * FogLook.scatter(to.Unit:Dot(sun))
				local thick = 0.4 + 0.6 * FogLook.thickness(s.at.X, s.at.Z, t, fog)
				local seen = smooth(30, 90, d) * (1 - smooth(S.far * 1.1, S.far * 1.6, d))
				show(s.ray, S.strength * on * FogLook.breath(age, s.life) * shine * thick * seen * side * s.edge, 0.55, 0.85)
			end
		end
		if not s.on then
			free = free or s
		end
	end
	if on > 0.05 and t - lastTry > 0.2 then
		lastTry = t
		if not free and #shafts < S.count then
			local r = ray("SunShaft")
			r.beam.Color = ColorSequence.new(WARM)
			free = { ray = r, born = 0, life = 1, at = Vector3.zero, edge = 0, on = false }
			table.insert(shafts, free :: Shaft)
		end
		local s = free
		if s then
			rayParams.FilterDescendantsInstances = { folder :: any, Players.LocalPlayer.Character :: any }
			local at, edge = spot(eye, cam.LookVector, sun)
			if at then
				s.at, s.edge, s.born, s.life, s.on = at, edge, t, 11 + 7 * math.random(), true
				local wide = S.wide * (0.7 + 0.8 * math.random())
				s.ray.part.CFrame = CFrame.new(at)
				-- From the sky down to the ground, as the light falls.
				s.ray.a0.Position = sun * S.long
				s.ray.a1.Position = -sun * 1
				s.ray.beam.Width0, s.ray.beam.Width1 = wide * 0.8, wide * 1.15
			end
		end
	end
end

function FogLight.step(now: number, t: number, dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "FogLight"
		f.Parent = workspace
		folder = f
	end
	local fog = DayNight.mist
	local eye = cam.CFrame.Position
	stepLamps(eye, fog, t, dt)
	stepHeads(fog, t, dt)
	stepSun(cam.CFrame, fog, t, clock.dayPhase(now))
end

-- What's on now, for the emulator's checks and Studio.
function FogLight.state(): any
	local function lit(name: string): number
		local n = 0
		for _, p in if folder then folder:GetChildren() else {} do
			local b = p:FindFirstChildOfClass("Beam")
			if p.Name == name and b and b.Enabled then
				n += 1
			end
		end
		return n
	end
	return { lamps = lit("LampCone"), heads = lit("HeadBeam"), shafts = lit("SunShaft") }
end

function FogLight.start()
	local at = os.clock()
	-- (After GroundFog has set how much fog there is.)
	RunService:BindToRenderStep("FogLight", Enum.RenderPriority.Camera.Value + 4, function(dt: number)
		local ok, err = pcall(FogLight.step, ClockShift.now(), os.clock() - at, math.min(dt, 0.25))
		if not ok then
			warn(`FogLight: {err}`)
			RunService:UnbindFromRenderStep("FogLight")
			if folder then
				folder:Destroy()
			end
		end
	end)
end

return FogLight
