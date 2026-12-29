--!strict
-- Per-car motion blur (Kegan, 2026-12-26: "Per object motion blur"). Roblox has no motion blur of
-- its own (its post effects are Blur, Bloom, Depth of Field, Sun Rays and Colour Correction, all
-- whole-screen), so it's drawn here, on the cars themselves:
--
--   - Wheels: once a wheel spins fast its spokes would strobe (or seem to turn backwards), so a
--     soft disc in the rim's colour fades in over its face, with a darker hub disc in the middle,
--     the way a fast wheel looks in a photo. Every car whose wheels turn gets it, the player's own
--     too.
--   - Fast cars: a car moving fast ACROSS THE SCREEN leaves a short soft streak off its back edge,
--     in its paint. Each streak is a camera-facing Beam wearing a round
--     soft glow picture, its middle at the car's edge, so it fades out every way with no edge
--     anywhere, and the half inside the car is hidden by the car. (See-through copies of the car
--     were tried first: up close they always read as steps, Studio 2026-12-26.) It goes by the
--     car's motion relative to the camera, as real motion blur does, so a car driving alongside
--     the player stays sharp and an oncoming one streaks. The player's own driven car never does
--     (it stays crisp in front of the camera), and parked cars don't either.
--
-- Phones and low graphics get the wheel blur only (see-through streaks cost the most there).
--
-- It hangs off shared/Models/Wheels: every time a car's wheels are put in place (Wheels.into, for
-- traffic, other players, rivals and the driven car alike) Wheels.placed tells this module where
-- the car stands, and the discs go with its wheels there and then. How strong they are, and the
-- streaks, are worked out once a frame (RenderPriority.Last).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Paint = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Paint"))
local Wheels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Wheels"))
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local MotionBlur = {}

-- Wheels: how fast a wheel spins (radians a second) before its disc starts to show, and when it's
-- fully blurred. 14 is about 25 studs a second on a usual wheel; 42 is where five spokes start to
-- strobe at 60 frames a second.
local SPIN_FROM, SPIN_FULL = 14, 42
local RIM_MAX = 0.55 -- the rim disc's opacity when fully blurred (the spokes still show through)
local HUB_MAX = 0.6
local RIM_SHARE = 0.68 -- the rim's radius, a share of the tyre's, when it can't be measured
local RIM_FIT = 0.8 -- the disc against the rim's own size, so the tyre round it stays clear
local HUB_SHARE = 0.42 -- the hub disc, a share of the rim's radius

-- Fast cars.
local SHUTTER = 0.035 -- seconds of motion the smear covers (a fast oncoming car: about 4 studs)
local SMEAR_MAX = 6 -- studs, never longer
local SMEAR_MIN = 0.4 -- shorter than this isn't worth drawing
local ACROSS_FROM, ACROSS_FULL = 35, 95 -- studs a second across the screen: starts, full
local MOVE_FROM, MOVE_FULL = 25, 50 -- and the car's own speed (a parked car never smears)
local NEAR = 260 -- studs from the camera
local MAX_CARS = 6 -- the nearest this many get streaks
-- The streaks up the car: how far up it (0 ground, 1 roof), how tall (a share of its height) and
-- how solid each is at its middle. They overlap, so together they read as one.
-- (Kept low: a car's tail is lower than its roof, and a streak up there floats over the boot.)
local BANDS = {
	{ at = 0.2, tall = 0.55, alpha = 0.35 },
	{ at = 0.34, tall = 0.7, alpha = 0.5 },
	{ at = 0.46, tall = 0.5, alpha = 0.3 },
}
-- How long (times the car's motion) and how solid (times the bands') the streaks are. In Studio,
-- workspace attribute BlurLook = 1, 2 or 3 turns them on at that strength.
local LOOKS = { { long = 2.4, solid = 0.8 }, { long = 3.2, solid = 1 }, { long = 4, solid = 1.2 } }
-- The strength players see: 2 shows on a passing car but stays in the background (checked on moving
-- cars in Studio, 2026-12-26). 0 turns the streaks off.
local LOOK = 2
-- A soft round puff. (forcefield_glow_main.dds draws nothing at all on a Beam.)
local SOFT = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local FRESH = 3 -- frames since a car was last placed that it still counts as on show
local STALE = 2 -- seconds after which a car not placed any more is forgotten

type Disc = { rim: Part, hub: Part, out: number, front: boolean, centre: Vector3, outward: number }
type Streak = { holder: Part, from: { Attachment }, to: { Attachment }, beams: { Beam }, low: Vector3, high: Vector3 }
type Entry = {
	base: CFrame,
	seen: number,
	frame: number, -- the frame it was last placed in
	discs: { Disc }?,
	discsOn: boolean,
	rimRadius: number,
	rimColour: Color3,
	streak: Streak?,
	streakOn: boolean,
	lastLocal: Vector3?,
	lastPos: Vector3?,
	across: Vector3, -- smoothed motion across the screen, studs a second, in world space
	speed: number, -- smoothed speed through the world
	dir: Vector3?, -- the way it last really moved, in world space
}

local entries: { [any]: Entry } = {}
local frame = 0
local folder: Folder? = nil
local started = false
local okStudio, inStudio = pcall(function()
	return RunService:IsStudio()
end)
local studio = okStudio and inStudio == true
local lowAt, lowNow = -math.huge, false

local function getFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "MotionBlur"
	nf.Parent = workspace
	folder = nf
	return nf
end

local function low(): boolean
	local now = os.clock()
	if now - lowAt > 2 then
		lowAt = now
		local ok, v = pcall(Detail.low)
		lowNow = ok and v == true
	end
	return lowNow
end

-- 0 below a, 1 above b, eased between (no hard step as a car crosses a threshold).
local function ease(x: number, a: number, b: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How far a part reaches along an axis of the rig's frame, either side of its middle.
local function reach(rel: CFrame, size: Vector3, axis: string): number
	local x, y, z = rel.XVector, rel.YVector, rel.ZVector
	local ax = (x :: any)[axis] :: number
	local ay = (y :: any)[axis] :: number
	local az = (z :: any)[axis] :: number
	return math.abs(ax) * size.X / 2 + math.abs(ay) * size.Y / 2 + math.abs(az) * size.Z / 2
end

local function luminance(c: Color3): number
	return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
end

local function newDisc(colour: Color3, radius: number): Part
	local p = Instance.new("Part")
	p.Name = "WheelBlur"
	p.Shape = Enum.PartType.Cylinder -- its round faces look along X, the wheel's axle
	p.Size = Vector3.new(0.05, radius * 2, radius * 2)
	p.Material = Enum.Material.SmoothPlastic
	p.Color = colour
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = getFolder()
	return p
end

-- The discs for a car's wheels: one per corner, on the tyre's outside face.
local function makeDiscs(r: Wheels.Rig, e: Entry): { Disc }
	local discs: { Disc } = {}
	local rimR, rimColour, measured = 0, Color3.fromHex("#9aa0a8"), false
	for _, corner in r.corners do
		local c = corner :: any
		local outward = if c.centre.X >= 0 then 1 else -1
		local face = 0
		-- The tyre is the corner's biggest piece; the brightest of the rest is the rim.
		local big, bigSize = 0, -1
		for k, i in c.index do
			local p = r.parts[i]
			if p and p.Size.Magnitude > bigSize then
				big, bigSize = k, p.Size.Magnitude
			end
		end
		local bright = -1
		for k, i in c.index do
			local p = r.parts[i]
			if not p then
				continue
			end
			local rel = c.rel[k] :: CFrame
			local out = outward * (rel.Position.X - c.centre.X) + reach(rel, p.Size, "X")
			face = math.max(face, out)
			if k ~= big then
				local l = luminance(p.Color)
				if l > bright then
					bright = l
					rimColour = p.Color
					local rr = math.max(reach(rel, p.Size, "Y"), reach(rel, p.Size, "Z"))
					rimR = math.max(rimR, rr)
					measured = true
				end
			end
		end
		-- A wheel on the car's middle line (a motorbike's) shows a face both sides.
		local sides: { number } = if math.abs(c.centre.X) < 0.3 then { 1, -1 } else { outward }
		for _, side in sides do
			table.insert(discs, {
				rim = nil :: any,
				hub = nil :: any,
				out = side * (face + 0.03),
				front = c.front == true,
				centre = c.centre,
				outward = side,
			})
		end
	end
	local radius = r.radius
	rimR = if measured then math.clamp(rimR, radius * 0.45, radius * 0.86) else radius * RIM_SHARE
	rimR *= RIM_FIT
	-- A spinning rim is its spokes and the dark gaps between them mixed: never a plain pale plate.
	rimColour = rimColour:Lerp(Color3.new(0.08, 0.08, 0.09), 0.35)
	e.rimRadius = rimR
	e.rimColour = rimColour
	local hubColour = rimColour:Lerp(Color3.new(0.08, 0.08, 0.09), 0.45)
	for _, d in discs do
		d.rim = newDisc(rimColour, rimR)
		d.hub = newDisc(hubColour, rimR * HUB_SHARE)
	end
	return discs
end

local function hideDiscs(e: Entry)
	if e.discsOn and e.discs then
		for _, d in e.discs do
			d.rim.Transparency = 1
			d.hub.Transparency = 1
		end
	end
	e.discsOn = false
end

-- A car's streaks: one Beam per band, in its paint.
local function makeStreak(r: Wheels.Rig, base: CFrame): Streak?
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local paint: Color3? = nil
	local first: Color3? = nil
	local biggest = -1
	for _, p in r.parts do
		if not p.Parent or p.Transparency > 0.9 then
			continue
		end
		local rel = base:ToObjectSpace(p.CFrame)
		local half = Vector3.new(reach(rel, p.Size, "X"), reach(rel, p.Size, "Y"), reach(rel, p.Size, "Z"))
		low, high = low:Min(rel.Position - half), high:Max(rel.Position + half)
		if p:GetAttribute("Paint") then
			paint = Paint.look(p)
		end
		if half.X * half.Y * half.Z > biggest then
			biggest = half.X * half.Y * half.Z
			first = p.Color
		end
	end
	-- The car's paint (its biggest piece, on a car with none).
	local colour = paint or first
	if not colour then
		return nil
	end
	local holder = Instance.new("Part")
	holder.Name = "Smear"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	local streak: Streak = { holder = holder, from = {}, to = {}, beams = {}, low = low, high = high }
	local height = high.Y - low.Y
	for _, band in BANDS do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = holder, holder
		local beam = Instance.new("Beam")
		beam.Texture = SOFT
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0, beam.Width1 = height * band.tall, height * band.tall
		beam.Color = ColorSequence.new(colour)
		beam.LightEmission = 0
		beam.LightInfluence = 1 -- lit like the car, so it never glows at night
		beam.Transparency = NumberSequence.new(1)
		beam.Enabled = false
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Parent = holder
		table.insert(streak.from, a)
		table.insert(streak.to, b)
		table.insert(streak.beams, beam)
	end
	holder.Parent = getFolder()
	return streak
end

local function hideStreak(e: Entry)
	if e.streakOn and e.streak then
		for _, b in e.streak.beams do
			b.Enabled = false
		end
	end
	e.streakOn = false
end

local function forget(e: Entry)
	if e.discs then
		for _, d in e.discs do
			d.rim:Destroy()
			d.hub:Destroy()
		end
	end
	e.discs = nil
	if e.streak then
		e.streak.holder:Destroy()
	end
	e.streak = nil
	e.streakOn = false
end

-- A ghost car (a race's see-through rival, a kart hidden by its phantom shroud): solid discs would
-- show through it.
local function seeThrough(r: Wheels.Rig): boolean
	local c = r.corners[1] :: any
	local p = c and r.parts[c.index[1]]
	return p ~= nil and (p.Material == Enum.Material.ForceField or p.Transparency >= 0.5 or p.LocalTransparencyModifier >= 0.5)
end

-- Puts a car's discs over its wheels. Done the moment its wheels are (onPlaced), not later in the
-- frame: traffic moves after this module's own step, so discs placed there trailed a frame behind,
-- beside the door and the bumper on a fast car (Studio, 2026-12-29).
local function seat(r: Wheels.Rig, e: Entry)
	local moved: { BasePart } = {}
	local cfs: { CFrame } = {}
	local swing = CFrame.Angles(0, -r.steer, 0)
	for _, d in e.discs :: { Disc } do
		local at = e.base * CFrame.new(d.centre)
		if d.front then
			at *= swing
		end
		table.insert(moved, d.rim)
		table.insert(cfs, at * CFrame.new(d.out, 0, 0))
		table.insert(moved, d.hub)
		table.insert(cfs, at * CFrame.new(d.out + d.outward * 0.02, 0, 0))
	end
	workspace:BulkMoveTo(moved, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function onPlaced(r: Wheels.Rig, base: CFrame)
	if seeThrough(r) then
		return -- (Not placed for a few frames, it's drawn without: see step.)
	end
	local e = entries[r]
	if not e then
		e = {
			base = base,
			seen = 0,
			frame = 0,
			discs = nil,
			discsOn = false,
			rimRadius = 0,
			rimColour = Color3.new(),
			streak = nil,
			streakOn = false,
			lastLocal = nil,
			lastPos = nil,
			across = Vector3.zero,
			speed = 0,
			dir = nil,
		}
		entries[r] = e
	end
	e.base = base
	e.seen = os.clock()
	e.frame = frame
	if e.discsOn and e.discs then
		seat(r, e)
	end
end

-- The discs over each wheel, faded in by how fast the wheels spin.
local function wheels(r: Wheels.Rig, e: Entry)
	local a = ease(math.abs(r.spin or 0), SPIN_FROM, SPIN_FULL)
	if a <= 0.01 then
		hideDiscs(e)
		return
	end
	local discs = e.discs or makeDiscs(r, e)
	e.discs = discs
	if not e.discsOn then
		-- (Hidden till now, they stayed where they were last seen.)
		seat(r, e)
	end
	local rimT, hubT = 1 - RIM_MAX * a, 1 - HUB_MAX * a
	for _, d in discs do
		if math.abs(d.rim.Transparency - rimT) > 0.01 then
			d.rim.Transparency = rimT
			d.hub.Transparency = hubT
		end
	end
	e.discsOn = true
end

-- How the car moves across the screen and through the world, smoothed.
local function track(e: Entry, cam: CFrame, eyeStep: Vector3, dt: number)
	local pos = e.base.Position
	local here = cam:PointToObjectSpace(pos)
	local lastLocal, lastPos = e.lastLocal, e.lastPos
	e.lastLocal, e.lastPos = here, pos
	if not lastLocal or not lastPos or dt <= 0 or (pos - lastPos).Magnitude > 60 then
		e.across, e.speed = Vector3.zero, 0
		return
	end
	-- Only the part of its motion across the view (towards or away from the camera doesn't smear).
	local d = here - lastLocal
	local across = cam:VectorToWorldSpace(Vector3.new(d.X, d.Y, 0)) / dt
	-- Looking round quickly swings every car across the screen: a smear is never longer than the
	-- car's real movement past the camera, so turning the view doesn't smear the traffic.
	local past = ((pos - lastPos) - eyeStep).Magnitude / dt
	if across.Magnitude > past then
		across = if past > 1e-3 then across.Unit * past else Vector3.zero
	end
	local k = math.min(1, dt * 12)
	e.across = e.across:Lerp(across, k)
	e.speed += ((pos - lastPos).Magnitude / dt - e.speed) * k
	if (pos - lastPos).Magnitude > 0.01 then
		e.dir = pos - lastPos
	end
end

local function smear(r: Wheels.Rig, e: Entry, strength: number)
	local length = math.min(e.across.Magnitude * SHUTTER, SMEAR_MAX)
	local look = LOOKS[LOOK] or { long = 0, solid = 0 }
	if studio then
		local pick = workspace:GetAttribute("BlurLook")
		if type(pick) == "number" then
			look = LOOKS[pick] or { long = 0, solid = 0 }
		end
	end
	length *= look.long
	if length < SMEAR_MIN or strength <= 0.01 then
		hideStreak(e)
		return
	end
	local streak = e.streak or makeStreak(r, e.base)
	e.streak = streak
	if not streak then
		return
	end
	-- Straight back along the car's own path. (Along its motion across the view, a car coming at an
	-- angle had its streak tilted up, floating over the boot.)
	local back = -(e.dir or e.across).Unit
	-- How far the car's own edge is from its middle, that way.
	local way = e.base:VectorToObjectSpace(back)
	local low, high = streak.low, streak.high
	local edge = math.abs(way.X) * (high.X - low.X) / 2 + math.abs(way.Z) * (high.Z - low.Z) / 2
	streak.holder.CFrame = CFrame.new(e.base.Position)
	for n, band in BANDS do
		local mid = Vector3.new((low.X + high.X) / 2, low.Y + (high.Y - low.Y) * band.at, (low.Z + high.Z) / 2)
		local at = e.base * mid + back * (edge * 0.92)
		streak.from[n].WorldPosition = at - back * length
		streak.to[n].WorldPosition = at + back * length
		local beam = streak.beams[n]
		beam.Transparency = NumberSequence.new(1 - math.min(1, band.alpha * look.solid * strength))
		beam.Enabled = true
	end
	e.streakOn = true
end

local lastStep = os.clock()
local countAt = 0
local lastEye: Vector3? = nil

local function step()
	local now = os.clock()
	local dt = math.min(now - lastStep, 0.1)
	lastStep = now
	frame += 1
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local cam = camera.CFrame
	local eye = cam.Position
	local isLow = low()
	local eyeStep = eye - (lastEye or eye)
	lastEye = eye
	-- The view cut to somewhere else (a warp, another race camera): nothing smears across the cut.
	local cut = eyeStep.Magnitude > 60
	type Cand = { r: any, e: Entry, strength: number, dist: number }
	local cands: { Cand } = {}
	for r, e in entries do
		local first = (r :: Wheels.Rig).parts[1]
		if now - e.seen > STALE or not first or not first.Parent then
			forget(e)
			entries[r] = nil
			continue
		end
		if frame - e.frame > FRESH or not first:IsDescendantOf(workspace) then
			-- Not being moved now (too far off to turn its wheels, parked, or put away): nothing drawn.
			hideDiscs(e)
			hideStreak(e)
			e.lastLocal, e.lastPos = nil, nil
			continue
		end
		wheels(r, e)
		if (r :: Wheels.Rig).own or isLow then
			hideStreak(e)
			continue
		end
		if cut then
			e.lastLocal, e.lastPos = nil, nil
		end
		track(e, cam, eyeStep, dt)
		local dist = (e.base.Position - eye).Magnitude
		-- (Fading out over the last 60 studs, so a smear never pops off at the edge.)
		local strength = ease(e.across.Magnitude, ACROSS_FROM, ACROSS_FULL)
			* ease(e.speed, MOVE_FROM, MOVE_FULL)
			* (1 - ease(dist, NEAR - 60, NEAR))
		if strength > 0.01 then
			table.insert(cands, { r = r, e = e, strength = strength, dist = dist })
		else
			hideStreak(e)
		end
	end
	table.sort(cands, function(a: Cand, b: Cand): boolean
		return a.dist < b.dist
	end)
	for n, c in cands do
		if n <= MAX_CARS then
			smear(c.r, c.e, c.strength)
		else
			hideStreak(c.e)
		end
	end
	-- What's on show, on the folder, for checking in Studio (cars, blurred wheels, smeared cars,
	-- and whether this player's own driven car is among them).
	if now - countAt > 0.5 and folder then
		countAt = now
		local cars, spun, smeared, own = 0, 0, 0, false
		for r, e in entries do
			cars += 1
			spun += if e.discsOn then 1 else 0
			smeared += if e.streakOn then 1 else 0
			own = own or ((r :: Wheels.Rig).own == true and frame - e.frame <= FRESH)
		end
		local f = folder :: Folder
		f:SetAttribute("Cars", cars)
		f:SetAttribute("Spinning", spun)
		f:SetAttribute("Smeared", smeared)
		f:SetAttribute("OwnCar", own)
	end
end

-- Studio only: setting workspace attribute BlurDemo to true (from false or nil) sends a copy of a nearby car across the view
-- at 100 studs a second, four times, so the smear can be checked without waiting for traffic.
local function demo()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	-- The nearest car with wheels to turn, copied.
	type Found = { m: Model, dist: number }
	local found: { Found } = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name ~= "DrivenCar" and d.Name ~= "BlurDemoCar" then
			local id = d:GetAttribute("Build") or d:GetAttribute("Model")
			if type(id) == "string" and d:FindFirstChildWhichIsA("BasePart") then
				table.insert(found, { m = d, dist = (d:GetPivot().Position - eye).Magnitude })
			end
		end
	end
	table.sort(found, function(a: Found, b: Found): boolean
		return a.dist < b.dist
	end)
	local copy: Model? = nil
	local rig: Wheels.Rig? = nil
	for n = 1, math.min(#found, 25) do
		local c = found[n].m:Clone()
		c.Name = "BlurDemoCar"
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
			elseif d:IsA("WeldConstraint") or d:IsA("JointInstance") or d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		c.Parent = workspace
		local id = c:GetAttribute("Build") or c:GetAttribute("Model")
		rig = Wheels.rig(c, id :: string, c:GetPivot())
		if rig then
			copy = c
			break
		end
		c:Destroy()
	end
	if not copy then
		warn("BlurDemo: no car with wheels to copy")
		return
	end
	local car = copy :: Model
	local passes, x, SPEED, HALF = 0, -70, 100, 70
	RunService:BindToRenderStep("MotionBlurDemo", Enum.RenderPriority.Camera.Value + 5, function(dt: number)
		local cam = camera.CFrame
		x += SPEED * dt
		if x > HALF then
			x, passes = -HALF, passes + 1
			if rig then
				rig.last = nil
			end
		end
		if passes >= 4 then
			RunService:UnbindFromRenderStep("MotionBlurDemo")
			car:Destroy()
			return
		end
		-- 30 studs in front of the camera, on the ground under its gaze, driving left to right.
		local look = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z).Unit
		local right = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z).Unit
		local at = Vector3.new(eye.X, eye.Y - 6, eye.Z) + look * 30 + right * x
		local pivot = CFrame.lookAt(at, at - right) -- (car models face +Z)
		car:PivotTo(pivot)
		if rig then
			Wheels.follow(rig, car, pivot, dt)
		end
	end)
end

function MotionBlur.start()
	if started then
		return
	end
	started = true
	Wheels.placed = onPlaced
	-- (pcall: the preview emulator has no render steps.)
	pcall(function()
		RunService:BindToRenderStep("MotionBlur", Enum.RenderPriority.Last.Value, step)
	end)
	if studio then
		workspace:GetAttributeChangedSignal("BlurDemo"):Connect(function()
			if workspace:GetAttribute("BlurDemo") == true then
				task.spawn(demo)
			end
		end)
	end
end

-- For previews and tests: draw one frame's blur now.
MotionBlur._step = step
MotionBlur._entries = entries

return MotionBlur
