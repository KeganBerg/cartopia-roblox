--!strict
-- The Breakaway on this player's screen (shared/Breakaway has its rules and its ways; server/Breakaway
-- drives it, one for everyone here; Popups/Breakaway draws the chase's bar and buttons).
--
--   - The car: from ten looks a second, rolled along the same way the server drives it, over the
--     ditches and the canyon, spinning round on the Country Loop, sliding on the ice. The end of its
--     chain throws sparks; its tyres smoke when it bolts.
--   - Its trail: two fat black tyre marks and the chain's bright scratch between them, along the ground
--     it's been over, darker the fresher they are.
--   - The chase: KEEP UP! with its tank and your links; a card for a link won.
--   - The last one: LEAP IN beside it (E, X on a gamepad, or the button), a leap across, and it bucks
--     under you until you've held it on the road for fifteen seconds or it's thrown you.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local B = require(Shared:WaitForChild("Breakaway")) :: any
local Crash = require(Shared:WaitForChild("Crash")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels")) :: any
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Crashes = require(script.Parent.Crashes) :: any
local Detail = require(script.Parent.Detail) :: any
local DriftFx = require(script.Parent.DriftFx) :: any
local DustFx = require(script.Parent.DustFx) :: any
local Motion = require(script.Parent.Motion) :: any
local Notices = require(script.Parent.Notices) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Mixer = require(script.Parent.Sounds.Mixer) :: any
local Hud = require(script.Parent.Popups.Breakaway) :: any

local Client = {}

Client.SHOW = 1500 -- studs: the car's drawn this near
Client.SHOW_PHONE = 950
local PAINT = Color3.fromHex("#a3170e")
local SCALE = 0.8 -- server/Drive.SCALE: the size every car's driven at
local HL, HW = 6.9, 3.9 -- half its length and width
local AXLE = 4.5 -- its wheels, ahead of its middle and behind it
local FAR = CFrame.new(0, -9000, 0)

local player = Players.LocalPlayer

local function now(): number
	return workspace:GetServerTimeNow()
end

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function state(): { [string]: number }
	return B.decode(player:GetAttribute("Breakaway"))
end

-- Where it was last seen, for the maps and the trail (server/Breakaway's folder of attributes).
function Client.info(): Instance?
	return ReplicatedStorage:FindFirstChild("Breakaway")
end

-- ---- The ground under it ---------------------------------------------------------------------------

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true
local skipAt = -1
-- (And whether that's Terrain, which is drawn a little over where a ray finds it.)
local function ground(x: number, y: number, z: number): (number, Vector3, boolean)
	if os.clock() - skipAt > 1 then
		skipAt = os.clock()
		local skip: { Instance } = {}
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(skip, p.Character)
			end
		end
		for _, name in { "Breakaway", "DrivenCar", "RoadTraffic", "DriftMarks" } do
			local f = workspace:FindFirstChild(name)
			if f then
				table.insert(skip, f)
			end
		end
		params.FilterDescendantsInstances = skip
	end
	local hit = workspace:Raycast(Vector3.new(x, y + 5, z), Vector3.new(0, -10, 0), params)
	if hit and hit.Normal.Y > 0.7 and math.abs(hit.Position.Y - y) < 2.6 then
		return hit.Position.Y, hit.Normal, hit.Instance == workspace.Terrain
	end
	return y, Vector3.yAxis, false
end

-- ---- The car ---------------------------------------------------------------------------------------

local folder: Folder? = nil
local function getFolder(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "Breakaway"
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

type Look = { model: Model, base: BasePart, sparks: { ParticleEmitter }, glow: PointLight, beam: SpotLight, sound: Sound? }
local look: Look? = nil
local triedAt = -math.huge

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

-- The chain's end dragging on the road: long hot sparks thrown back and up, and finer ones that hang.
local function sparksOn(parent: Attachment, low: boolean): { ParticleEmitter }
	local out = {}
	for i = 1, if low then 1 else 2 do
		local e = Instance.new("ParticleEmitter")
		e.Name = "ChainSparks"
		local pic = AuraTextures[if i == 1 then "spark" else "ember"]
		if pic and pic.id ~= 0 then
			Pictures.set(e, "Texture", pic.id)
		else
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		end
		e.Rate = 0
		e.LightEmission = 0.25 -- (more and they wash out to white on a bright road or the ice)
		e.LightInfluence = 0
		e.EmissionDirection = Enum.NormalId.Back -- (its tail: the attachment's -Z is the way it's going)
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#ff7a10")),
			ColorSequenceKeypoint.new(0.3, Color3.fromHex("#ff5206")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#d92e02")),
		})
		e.Transparency = seq({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } })
		if i == 1 then
			e.Orientation = Enum.ParticleOrientation.VelocityParallel
			e.Lifetime = NumberRange.new(0.3, 0.7)
			e.Speed = NumberRange.new(14, 34)
			e.SpreadAngle = Vector2.new(26, 34)
			e.Size = seq({ { 0, 1 }, { 1, 0.25 } })
			e.Squash = NumberSequence.new(-1.6) -- (drawn out along its flight, as client/CardFilm's are)
			e.Acceleration = Vector3.new(0, -40, 0)
		else
			e.Lifetime = NumberRange.new(0.7, 1.3)
			e.Speed = NumberRange.new(4, 12)
			e.SpreadAngle = Vector2.new(50, 50)
			e.Size = seq({ { 0, 0.45 }, { 1, 0.1 } })
			e.Acceleration = Vector3.new(0, -9, 0)
			e.Drag = 2
		end
		e.Parent = parent
		table.insert(out, e)
	end
	return out
end

-- Its engine, a low pull you hear before you see it (Pro Sound Effects, the game's own engine clip,
-- shared/EngineSounds): one long recording, eased down before its end and up again from its start, so
-- there's never a seam.
local ENGINE, ENGINE_VOLUME = 9112734734, 0.34
local function engineOn(parent: BasePart): Sound
	local s = Instance.new("Sound")
	s.Name = "Engine"
	s.SoundId = `rbxassetid://{ENGINE}`
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 26
	s.RollOffMaxDistance = 420
	s.SoundGroup = Mixer.effects
	s.Parent = parent
	return s
end

local function hum(s: Sound, speed: number, dt: number)
	if not s.IsPlaying then
		s.TimePosition = 2
		s:Play()
	end
	local left = s.TimeLength - s.TimePosition
	if s.TimeLength > 8 and left < 0.6 then
		s.TimePosition = 2
	end
	local ends = if s.TimeLength > 8 then math.clamp(math.min(left - 0.7, s.TimePosition - 2) / 1.4, 0, 1) else 1
	local want = ENGINE_VOLUME * ends
	s.Volume += (want - s.Volume) * math.min(1, dt * 6)
	s.PlaybackSpeed += (0.95 + 0.75 * math.clamp(speed / 150, 0, 1) - s.PlaybackSpeed) * math.min(1, dt * 4)
end

local function make(): Look?
	if os.clock() - triedAt < 2 then
		return nil
	end
	triedAt = os.clock()
	local m = Builder.build(B.CAR, PAINT) :: Model?
	if not m then
		return nil
	end
	m.Name = "BreakawayCar"
	m:ScaleTo(SCALE)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local low = Detail.low()
	local base = Instance.new("Part")
	base.Name = "Holder"
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.CastShadow = false
	base.Transparency = 1
	base.Size = Vector3.one
	base.CFrame = m:GetPivot() * CFrame.new(0, 1, 0)
	base.Parent = m
	-- (The car's nose is +Z: attachments here are turned to face it.)
	local chain = Instance.new("Attachment")
	chain.CFrame = CFrame.new(-0.18, -0.85, -8.7) * CFrame.Angles(0, math.pi, 0)
	chain.Parent = base
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromHex("#ffa030")
	glow.Range = 15
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = chain
	local nose = Instance.new("Attachment")
	nose.CFrame = CFrame.new(0, 0.6, HL) * CFrame.Angles(0, math.pi, 0)
	nose.Parent = base
	local beam = Instance.new("SpotLight")
	beam.Color = Color3.fromHex("#ffe9c0")
	beam.Range = 60
	beam.Angle = 62
	beam.Brightness = 0
	beam.Shadows = false
	beam.Parent = nose
	m:PivotTo(FAR)
	m.Parent = getFolder()
	return { model = m, base = base, sparks = sparksOn(chain, low), glow = glow, beam = beam, sound = engineOn(base) }
end

-- The last look from the server, and what's drawn: eased along between them.
local seen: { t: number, k: number, s: number, v: number, dir: number, mode: string, from: number, side: number? }? = nil
local drawn: { k: number, s: number, side: number, lean: number?, dir: number, mode: string, spinAt: number, y: number?, roll: number, heading: number? }? = nil
local at: CFrame? = nil -- the car as drawn (its nose -Z here), while it's there to see
local pace = 0 -- and how fast it's going

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function wayOf(d: { [string]: any }): any
	return if d.mode == "travel" then B.road(d.k, if seen then seen.from else 0) else B.way(d.k)
end

-- The line its marks run along at s: the bend itself, not the corner points it's drawn between, or both
-- marks would break at each.
function Client.bend(w: any, s: number): (number, number, number, number, number)
	local x, y, z, dx, dz = B.at(w, s)
	local ax, _, az = B.at(w, s - 5)
	local bx, _, bz = B.at(w, s + 5)
	local l = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	if l > 1 then
		return (ax + 2 * x + bx) / 4, y, (az + 2 * z + bz) / 4, (bx - ax) / l, (bz - az) / l
	end
	return x, y, z, dx, dz
end

-- Where a car s along way w (going dir) stands: on the ground, weaving, over what it leaps, its nose
-- the way it's going.
function Client.stand(k: number, w: any, s: number, dir: number, mode: string): (Vector3, Vector3, number, number)
	local x, y, z, dx, dz, dy = B.at(w, s)
	-- (The bend's own direction, not one straight piece's: from a little behind to a little ahead.)
	local ax, _, az = B.at(w, s - 5)
	local bx, _, bz = B.at(w, s + 5)
	if (bx - ax) ^ 2 + (bz - az) ^ 2 > 1 then
		local l = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		dx, dz = (bx - ax) / l, (bz - az) / l
	end
	local up, slip, climb = 0, 0, dy
	if mode ~= "travel" then
		local side, turn = B.weave(k, w, s)
		x, z = x - dz * side, z + dx * side
		slip = turn
		local h, steep = B.hop(w, s, dir)
		up = h
		climb += steep * dir
	end
	return Vector3.new(x, y, z), Vector3.new(dx * dir, climb * dir, dz * dir), up, slip * dir
end

local function hideCar()
	at = nil
	if Client.dropTip then
		Client.dropTip()
	end
	local l = look
	if l and l.model:GetAttribute("Out") ~= true then
		l.model:SetAttribute("Out", true)
		l.model:PivotTo(FAR)
		for _, e in l.sparks do
			e.Rate = 0
		end
		l.glow.Brightness = 0
		l.beam.Brightness = 0
		if l.sound then
			l.sound:Stop()
			l.sound.Volume = 0
		end
		DriftFx.drop("breakaway")
		DustFx.drop("breakaway")
	end
end

local nightAt, night = -1, false
local function isNight(): boolean
	if os.clock() - nightAt > 2 then
		nightAt = os.clock()
		night = clock.isNight(DateTime.now().UnixTimestampMillis) == true
	end
	return night
end

local function drawCar(dt: number)
	local p = seen
	local cam = workspace.CurrentCamera
	if not p or not cam or now() - p.t > 2.5 or p.mode == "held" or p.mode == "gone" then
		drawn = nil
		hideCar()
		return
	end
	local ahead = p.s + p.v * p.dir * math.clamp(now() - p.t, 0, 0.6)
	local d = drawn
	if not d or d.k ~= p.k or (d.mode == "travel") ~= (p.mode == "travel") or math.abs(ahead - d.s) > 160 then
		d = { k = p.k, s = ahead, side = p.side or 0, dir = p.dir, mode = p.mode, spinAt = -1, roll = 0 }
		drawn = d
	end
	local c = d :: any
	if c.dir ~= p.dir then
		c.dir = p.dir
		c.spinAt = os.clock()
	end
	c.mode = p.mode
	c.s += p.v * p.dir * dt
	c.s += (ahead - c.s) * math.min(1, dt * 5)
	c.side += ((p.side or 0) - c.side) * math.min(1, dt * 9)
	pace = p.v
	local w = wayOf(c)
	local pos, dir, up, slip = Client.stand(c.k, w, c.s, c.dir, c.mode)
	-- (Pulled over for a car coming at it.)
	pos += Vector3.new(-dir.Z, 0, dir.X) * c.dir * c.side
	local far = (pos - cam.CFrame.Position).Magnitude
	if far > (if Detail.phone() then Client.SHOW_PHONE else Client.SHOW) then
		hideCar()
		return
	end
	local l = look
	if not l or not l.model.Parent then
		look = make()
		l = look
	end
	-- On the ground it's over, eased (a kerb isn't a step), or over what it's leaping.
	-- (Near, under its front wheels and its back ones, so it lies along the ground.)
	local y, lean = pos.Y, -math.atan(dir.Y)
	if up <= 0 and far < 260 then
		local f = Vector3.new(dir.X, 0, dir.Z).Unit * AXLE
		local front = ground(pos.X + f.X, pos.Y, pos.Z + f.Z)
		local back = ground(pos.X - f.X, pos.Y, pos.Z - f.Z)
		y, lean = (front + back) / 2, -math.atan((front - back) / (2 * AXLE))
	elseif up <= 0 and far < 500 then
		y = ground(pos.X, pos.Y, pos.Z)
	end
	c.lean = if c.lean then c.lean + (lean - c.lean) * math.min(1, dt * 12) else lean
	c.y = if c.y and math.abs(c.y - y) < 6 then c.y + (y - c.y) * math.min(1, dt * 14) else y
	local flat = Vector3.new(dir.X, 0, dir.Z)
	local heading = math.atan2(flat.X, flat.Z)
	-- Its lean: into its bends, as hard as it's turning.
	local turn = if c.heading then ((heading - c.heading + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-3) else 0
	c.heading = heading
	if c.spinAt < 0 then
		c.roll += (math.clamp(turn * p.v * 0.0011, -0.09, 0.09) - c.roll) * math.min(1, dt * 6)
	end
	-- Doubling back: all the way round to face the other way, sliding.
	local round = 0
	if c.spinAt >= 0 then
		local f = (os.clock() - c.spinAt) / 1.25
		if f >= 1 then
			c.spinAt = -1
		else
			round = math.pi * (1 - smooth(f))
		end
	end
	local yaw = heading + round - slip
	local pitch = if up > 0 then -math.atan(dir.Y) else c.lean
	-- (Built with its nose along +Z, as every car here is.)
	local cf = CFrame.new(pos.X, c.y + up, pos.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, c.roll)
	at = CFrame.lookAt(cf.Position, cf.Position + flat)
	if not l then
		return
	end
	l.model:SetAttribute("Out", nil)
	l.model:PivotTo(cf)
	if far < 420 then
		Wheels.roll(l.model, B.CAR, cf, dt)
	end
	if up <= 0.2 and far < 260 and p.mode ~= "travel" then
		-- (Under its back wheels wherever its slide's swung them.)
		local nose = Vector3.new(cf.ZVector.X, 0, cf.ZVector.Z).Unit
		local back = cf.Position - nose * AXLE
		local x, _, z, dx, dz = Client.bend(w, c.s - c.dir * AXLE)
		local over = (back.Z - z) * dx - (back.X - x) * dz - B.weave(c.k, w, c.s - c.dir * AXLE)
		Client.tip(c.k, w, c.s, c.dir, over)
	else
		Client.dropTip()
	end
	-- Its chain, its smoke, its dust, its lamps, its engine.
	local low = Detail.low()
	local down = up <= 0.2
	local dragging = if down and far < 700 then math.clamp(p.v / 70, 0.3, 1.5) else 0
	for i, e in l.sparks do
		e.Rate = dragging * (if i == 1 then (if low then 34 else 70) else 26)
	end
	l.glow.Brightness = if dragging > 0 and not low then 0.7 + 0.5 * math.noise(os.clock() * 9) else 0
	l.beam.Brightness = if isNight() then 2.2 else 0
	local slide = if c.spinAt >= 0 then 1 elseif math.abs(slip) > 0.16 then slip else 0
	if far < 420 then
		DriftFx.at("breakaway", CFrame.new(cf.Position + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, yaw + math.pi, 0), slide, true)
		DustFx.other("breakaway", at :: CFrame, if down then p.v else 0, far)
	else
		DriftFx.drop("breakaway")
		DustFx.drop("breakaway")
	end
	if l.sound then
		if far < 420 then
			hum(l.sound, p.v, dt)
		elseif l.sound.IsPlaying then
			l.sound:Stop()
			l.sound.Volume = 0
		end
	end
end

-- ---- Its trail -------------------------------------------------------------------------------------

local PIECE = 9 -- studs of its way to a piece of the marks
local TRACK = 3 -- each tyre's from the middle
local BLACK = Color3.fromHex("#1d191c")
local BRIGHT = Color3.fromHex("#dfe4ea")
type Piece = { parts: { Part }, i: number, s: number }
local pieces: { [number]: Piece } = {}
local spare: { { Part } } = {}
local trailK = 0
local trailS: number? = nil
local looked = 0
-- How far over it was as its back wheels went by the start of each piece (pulled over for a car).
local sides: { [number]: number } = {}
local tip: { Part }? = nil -- the piece it's laying just now, up to its back wheels
local tipAt: number? = nil

local function strip(color: Color3): Part
	local p = Instance.new("Part")
	p.Name = "BreakawayMark"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	return p
end

local function drop(i: number)
	local p = pieces[i]
	if p then
		pieces[i] = nil
		for _, part in p.parts do
			part.Parent = nil
		end
		table.insert(spare, p.parts)
	end
end

function Client.clearTrail()
	for i in pieces do
		drop(i)
	end
end

-- Where the marks run s along the way: on the ground, off to its side by o.
local function spot(k: number, w: any, s: number, o: number): Vector3
	local x, y, z, dx, dz = Client.bend(w, s)
	local side = B.weave(k, w, s) + o
	return Vector3.new(x - dz * side, y, z + dx * side)
end

local function wobble(s: number): number
	return math.sin(s * 0.06) * 0.9 + math.sin(s * 0.13) * 0.35
end

-- Lays the three strips from a to b along its way, each end over by its own side. On Terrain, which is
-- lumpy, each strip's in three, following it. (parts goes left, right, scratch, left, right, scratch...)
local function lay(parts: { Part }, k: number, w: any, a: number, b: number, sa: number, sb: number)
	local m = spot(k, w, (a + b) / 2, (sa + sb) / 2)
	local _, _, soft = ground(m.X, m.Y, m.Z)
	-- (Round a bend it's in short ones as well, or it'd go round in corners.)
	local _, _, _, ax, az = Client.bend(w, a)
	local _, _, _, bx, bz = Client.bend(w, b)
	local bent = ax * bx + az * bz < 0.996
	local cuts = if soft or bent then math.clamp(math.ceil((b - a) / (if bent then 2 else 3)), 1, 9) else 1
	-- (Where the land's level enough along it, one long strip each does: a third of the parts to draw.)
	if cuts > 1 and not bent then
		local bump = 0
		for _, side in { -TRACK, TRACK } do
			local y = {}
			for c = 0, cuts do
				local f = c / cuts
				local q = spot(k, w, a + (b - a) * f, sa + (sb - sa) * f + side)
				y[c] = ground(q.X, q.Y, q.Z)
			end
			for c = 1, cuts - 1 do
				bump = math.max(bump, math.abs(y[c] - (y[0] + (y[cuts] - y[0]) * c / cuts)))
			end
		end
		if bump < 0.05 then
			cuts = 1
		end
	end
	for n = 1, 3 do
		local p, pn = nil :: any, nil :: any
		for c = 0, cuts do
			local f = c / cuts
			-- (The loop's end is its start: its weave's a little off there.)
			local s = if c == cuts and b == w.len then 0 else a + (b - a) * f
			local o = sa + (sb - sa) * f + (if n == 1 then -TRACK elseif n == 2 then TRACK else wobble(s))
			local q = spot(k, w, s, o)
			local qy, qn = ground(q.X, q.Y, q.Z)
			q = Vector3.new(q.X, qy, q.Z)
			if c > 0 then
				local j = (c - 1) * 3 + n
				local part = parts[j]
				if not part then
					part = strip(if n == 3 then BRIGHT else BLACK)
					parts[j] = part
				end
				local up = (pn + qn).Unit
				local mid = (p + q) / 2 + up * ((if n == 3 then 0.09 else 0.06) + (if soft then 0.19 else 0))
				part.Size = Vector3.new(if n == 3 then 0.3 else 1.6, 0.05, (q - p).Magnitude + (if bent then 0.12 else 0.01))
				part.CFrame = CFrame.lookAt(mid, mid + (q - p), up)
				part.Parent = getFolder()
			end
			p, pn = q, qn
		end
	end
	for j = cuts * 3 + 1, #parts do
		parts[j].Parent = nil
	end
end

local function fade(parts: { Part }, clear: number)
	for j, part in parts do
		local want = if j % 3 == 0 then math.min(1, clear + 0.08) else clear
		if math.abs(part.Transparency - want) > 0.008 then
			part.Transparency = want
		end
	end
end

local function blank(): { Part }
	return table.remove(spare) or { strip(BLACK), strip(BLACK), strip(BRIGHT) }
end

function Client.piece(k: number, w: any, i: number): boolean
	local count = math.floor(w.len / PIECE)
	-- (The last one's longer, up to where the loop begins again.)
	local a, b = i * PIECE, if i == count - 1 then w.len else (i + 1) * PIECE
	if B.hop(w, a, 1) > 0 or B.hop(w, b, 1) > 0 then
		return false -- (it was in the air, or on the old bridge)
	end
	local parts = blank()
	lay(parts, k, w, a, b, sides[i] or 0, sides[(i + 1) % count] or 0)
	pieces[i] = { parts = parts, i = i, s = a }
	return true
end

function Client.dropTip()
	local t = tip
	if t then
		tip = nil
		for _, part in t do
			part.Parent = nil
		end
		table.insert(spare, t)
	end
end

-- The piece under its back wheels, every frame while it's near: from where the last whole one ends to
-- the wheels themselves. s: its middle along its way; side: how far over it is.
function Client.tip(k: number, w: any, s: number, dir: number, side: number)
	local count = math.floor(w.len / PIECE)
	local axle = (s - dir * AXLE) % w.len
	local i = math.min(math.floor(axle / PIECE), count - 1)
	local a, b = i * PIECE, axle
	if dir < 0 then
		a, b = axle, if i == count - 1 then w.len else (i + 1) * PIECE
	end
	-- (Its line where it went by this piece's near end, and by any it's gone past since the last frame; the
	-- ones behind it are whole now, laid afresh so their ends meet, and this one's laid as it goes.)
	local from = if dir > 0 then i else (i + 1) % count
	if tipAt ~= i then
		local gone = if tipAt then ((i - tipAt) * dir) % count else 1
		if gone > 8 then
			gone = 1
		end
		local first = (from - dir * gone) % count
		local was = sides[first] or side
		for n = 1, gone do
			sides[(first + dir * n) % count] = was + (side - was) * n / gone
		end
		sides[first] = was
		tipAt = i
		drop(i)
		for n = 1, gone do
			local last = (i - dir * n) % count
			drop(last)
			if trailK == k and Client.piece(k, w, last) then
				fade(pieces[last].parts, 0.12)
			end
		end
	end
	if trailK ~= k or pieces[i] or b - a < 0.3 or B.hop(w, a, 1) > 0 or B.hop(w, b, 1) > 0 then
		Client.dropTip()
		return
	end
	local parts = tip or blank()
	tip = parts
	local at0 = sides[from] or side
	lay(parts, k, w, a, b, if dir > 0 then at0 else side, if dir > 0 then side else at0)
	fade(parts, 0.12)
end

local function drawTrail()
	local cam = workspace.CurrentCamera
	local info = Client.info()
	if not cam or not info then
		return
	end
	local k = info:GetAttribute("Place") :: number
	local mode = info:GetAttribute("Mode")
	if mode == "travel" or not B.PLACES[k] then
		Client.clearTrail()
		trailK = 0
		return
	end
	if k ~= trailK then
		Client.clearTrail()
		table.clear(sides)
		trailK, trailS = k, nil
	end
	local w = B.way(k)
	local eye = cam.CFrame.Position
	local d, s = B.nearest(w, eye.X, eye.Z, trailS, if trailS then 500 else nil)
	local reach = if Detail.phone() then 170 else 270
	if d > reach then
		Client.clearTrail()
		-- (Looked for all along the way again, but only every few seconds.)
		trailS = if os.clock() - looked > 3 then nil else (trailS or s)
		if not trailS then
			looked = os.clock()
		end
		return
	end
	trailS = s
	local p = seen
	local fresh = p ~= nil and now() - p.t < 2 and p.k == k and p.mode ~= "travel"
	-- (Right up to its back wheels as it's drawn, where it is.)
	local c = drawn
	local here = if fresh and c and c.k == k then c.s elseif fresh and p then p.s else info:GetAttribute("S") :: number
	local lo = math.min(info:GetAttribute("Lo") :: number, here)
	local hi = math.max(info:GetAttribute("Hi") :: number, here)
	-- (Its far side's its near side again round the loop: pieces are counted round it.)
	local count = math.floor(w.len / PIECE)
	local mid, span = math.floor(s / PIECE), math.floor(reach / PIECE)
	local want: { [number]: number } = {}
	for n = -span, span do
		local i = (mid + n) % count
		local age = B.marks(w, i * PIECE + 4, here, lo, hi)
		if age then
			want[i] = age
		end
	end
	for i in pieces do
		if not want[i] then
			drop(i)
		end
	end
	local made = 0
	local near = if fresh and c and c.k == k and tip then c.s % w.len else nil
	for n = 0, span do
		for _, i in { (mid + n) % count, (mid - n) % count } do
			local age = want[i]
			-- (Not the one under it: Client.tip's laying that. Nor the next ones on: the server's a moment
			-- ahead of where it's drawn.)
			local ahead = if near then ((i + 0.5) * PIECE - near + w.len / 2) % w.len - w.len / 2 else -math.huge
			if age and not pieces[i] and made < 12 and math.abs(ahead) > PIECE * 1.2 and (not c or ahead * c.dir < 0 or ahead * c.dir > 150 or sides[i]) then
				made += 1
				if not Client.piece(k, w, i) then
					continue
				end
			end
			local piece = pieces[i]
			if age and piece then
				local clear = 0.12 + 0.8 * age ^ 0.7
				fade(piece.parts, clear)
			end
		end
	end
end

-- ---- The chase -------------------------------------------------------------------------------------

local remote: RemoteEvent? = nil
local chase: { what: string, k: number, fuel: number, far: number, dry: number?, said: string?, until_: number }? = nil
local seat: { at: number, t: number, bad: boolean, going: boolean }? = nil
local leaping = false

local function sfx(name: string, volume: number?, speed: number?)
	pcall(function()
		Sfx.play(name, { volume = volume, speed = speed })
	end)
end

local function links(): number
	return B.links(state())
end

local function after(on: boolean)
	player:SetAttribute("WildChase", if on then true else nil)
end

local function say(text: string, key: string)
	Notices.toast(text, "activity", key)
end

-- Whether somebody else is in its seat just now.
local function taken(): boolean
	return seen ~= nil and seen.mode == "held" and now() - seen.t < 2 and not leaping and seat == nil
end

local function drawChase()
	local c, h = chase, seat
	if h then
		Hud.show("hold", h.t, links(), if h.bad then "BACK ON THE ROAD!" else "HOLD IT ON THE ROAD!", h.bad)
	elseif c then
		local word, alarm = "KEEP UP!", false
		if taken() then
			word = "SOMEONE'S IN ITS SEAT!"
		elseif c.dry then
			word = "GET BESIDE IT!"
		elseif c.far > 0.12 then
			word, alarm = "IT'S GETTING AWAY!", true
		elseif c.said and os.clock() < c.until_ then
			word = c.said
		end
		-- (Its tank out, it's slowly catching its breath: the bar fills again until you leap.)
		local left = if c.dry then (1 - c.dry) * 2 / 3 else 1 - c.fuel
		Hud.show("fuel", left, links(), word, alarm)
	else
		Hud.hide()
	end
end

local function stop()
	chase = nil
	after(seat ~= nil)
	Hud.leap(nil, nil, function() end)
	drawChase()
end

-- Every place whose link they still need, as words: "Velora or Snowcrest".
local function missing(st: { [string]: number }): string
	-- (The next it comes to, going round: one name, so the message stays on one line.)
	local here = if seen then seen.k else 0
	for n = 1, #B.PLACES do
		local k = (here + n - 1) % #B.PLACES + 1
		if not st[B.linkKey(k)] then
			return B.PLACES[k].name
		end
	end
	return B.PLACES[1].name
end

local function tryLeap()
	local c = chase
	if not c or not c.dry or leaping or seat or taken() or not remote then
		return
	end
	leaping = true
	task.delay(1.5, function()
		leaping = false
	end)
	remote:FireServer("leap")
end

-- The driver across the gap: a copy of the figure at your wheel, thrown from your seat to its.
local function flyAcross(tx: CFrame)
	local mine = CarDrive.drawn() :: Model?
	local driver = mine and mine:FindFirstChild("Driver")
	if not mine or not driver or Motion.reduced() then
		return
	end
	local ok, copy = pcall(function(): Model
		return (driver :: Model):Clone()
	end)
	if not ok or not copy then
		return
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Humanoid") then
			d:Destroy()
		end
	end
	for _, d in driver:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 1
		end
	end
	copy.Parent = getFolder()
	local from = copy:GetPivot()
	local began = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local f = (os.clock() - began) / 0.55
		if f >= 1 or not copy.Parent then
			conn:Disconnect()
			copy:Destroy()
			return
		end
		-- (Both cars are rolling on: from where your seat is now to where its is.)
		local a = if driver.Parent then (driver :: Model):GetPivot() else from
		local wild = at
		local b = if wild then wild * CFrame.new(0, 3, 0) else tx
		local e = smooth(f)
		local pos = a.Position:Lerp(b.Position, e) + Vector3.new(0, 9 * 4 * f * (1 - f) / 1.4, 0)
		copy:PivotTo(CFrame.new(pos) * a.Rotation * CFrame.Angles(-0.5 * math.sin(f * math.pi), 0, 0))
	end)
end

-- Your own car, left to roll to a stop behind you and fade.
local function leaveMine(speed: number)
	local mine = CarDrive.drawn() :: Model?
	if not mine then
		return
	end
	local ok, copy = pcall(function(): Model
		return mine:Clone()
	end)
	if not ok or not copy then
		return
	end
	local driver = copy:FindFirstChild("Driver")
	if driver then
		driver:Destroy()
	end
	local fades: { BasePart } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.LocalTransparencyModifier = 0
			table.insert(fades, d)
		elseif d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
	copy.Name = "LeftBehind"
	copy.Parent = getFolder()
	local r = rootPart()
	local way = if r then r.CFrame.LookVector else Vector3.zAxis
	local pivot = copy:GetPivot()
	local gone, began = 0, os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock() - began
		if t > 1.8 or not copy.Parent then
			conn:Disconnect()
			copy:Destroy()
			return
		end
		gone += speed * math.max(0, 1 - t / 1.8) * dt
		copy:PivotTo(pivot + Vector3.new(way.X, 0, way.Z) * gone)
		if t > 1.1 then
			for _, p in fades do
				p.LocalTransparencyModifier = (t - 1.1) / 0.7
			end
		end
	end)
end

local function takeSeat(e: any)
	local began = os.clock()
	leaveMine(math.min(CarDrive.speed(), 60))
	-- (The server's put you in it: its copy's here within a moment.)
	while player:GetAttribute("Rental") ~= B.CAR and os.clock() - began < 2 do
		task.wait()
	end
	local root = rootPart()
	if root and CarDrive.isActive() then
		local p = root.Position
		CarDrive.place(CFrame.lookAt(p, p + Vector3.new(e.dx, 0, e.dz)))
		CarDrive.setSpeed(B.LEAP_PACE)
		CarDrive.shake(0.6)
	end
	seat = { at = os.clock(), t = 0, bad = false, going = true }
	chase = nil
	after(true)
	Hud.leap(nil, nil, function() end)
	sfx("boost", 0.35, 0.8)
	drawChase()
end

local function outOfSeat()
	seat = nil
	CarDrive.pull = 0
	after(chase ~= nil)
	drawChase()
end

local shook = 0
local function buck()
	local h = seat
	if not h then
		return
	end
	if player:GetAttribute("Rental") ~= B.CAR then
		if os.clock() - h.at > 1 then
			outOfSeat()
		end
		return
	end
	local t = os.clock() - h.at
	CarDrive.pull = B.buck(t)
	if t - shook > 1.1 or shook > t then
		shook = t
		CarDrive.shake(0.25 + 0.2 * h.t)
	end
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "start" then
		chase = { what = e.what, k = e.k, fuel = 0, far = 0, until_ = 0 }
		after(true)
		Hud.dropWon()
		say(`🔗 {B.PLACES[e.k].trick}`, "breakaway")
		sfx("boost", 0.35, 0.8)
		drawChase()
	elseif e.op == "run" then
		local c = chase
		if not c then
			c = { what = e.what, k = if seen then seen.k else 1, fuel = 0, far = 0, until_ = 0 }
			chase = c
			after(true)
		end
		local r = c :: any
		r.fuel, r.far, r.dry = e.fuel, e.far, e.dry
		drawChase()
	elseif e.op == "spin" then
		local c = chase
		if c then
			c.said, c.until_ = "IT'S DOUBLING BACK!", os.clock() + 2.5
			drawChase()
		end
	elseif e.op == "dry" then
		sfx("unlock", 0.5)
		say("🔗 Tank's dry! Get beside it and leap in.", "breakaway")
	elseif e.op == "fuel" then
		say("🔗 It got its breath back! Run it dry.", "breakaway")
	elseif e.op == "away" then
		stop()
		say("🔗 It got away! Follow its tyre marks.", "breakaway")
	elseif e.op == "off" then
		seat = nil
		CarDrive.pull = 0
		stop()
		if e.why == "caught" then
			say("🔗 Someone caught it! Loose in a minute.", "breakaway")
		end
	elseif e.op == "link" then
		stop()
		sfx("reward", 0.6)
		local n = e.n
		Notices.card("breakaway", function()
			return Hud.won(n)
		end, { rank = 1 })
	elseif e.op == "no" then
		if e.why == "today" then
			say("🔗 Today's link won! Next one tomorrow.", "breakaway")
		elseif e.why == "have" then
			say(`🔗 Got this link! Next: {missing(state())}.`, "breakaway")
		elseif e.why == "again" then
			say("🔗 Caught it today! Race it again tomorrow.", "breakaway")
		end
	elseif e.op == "leap" then
		sfx("boost", 0.35, 0.95)
		flyAcross(CFrame.new(e.x, e.y + 3, e.z))
	elseif e.op == "miss" then
		leaping = false
	elseif e.op == "hold" then
		task.spawn(takeSeat, e)
	elseif e.op == "held" then
		local h = seat
		if h then
			h.t, h.bad = e.t, e.bad == true
			drawChase()
		end
	elseif e.op == "thrown" then
		outOfSeat()
		CarDrive.shake(0.8)
		sfx("lose", 0.4)
		say("🔗 It threw you! Leap in again.", "breakaway")
	elseif e.op == "won" then
		outOfSeat()
		stop()
		sfx("win", 0.6)
		if not e.first then
			say("🔗 Caught again! 💰2,500 💎10", "breakaway")
		end
	end
end

-- LEAP IN beside it, while it's near enough.
local function leapButton()
	local c = chase
	local cam = workspace.CurrentCamera
	local root = rootPart()
	local a = at
	if c and c.dry and not seat and not taken() and a and root and cam and (a.Position - root.Position).Magnitude < B.LEAP + 6 then
		local p, on = cam:WorldToViewportPoint(a.Position + Vector3.new(0, 11, 0))
		local v = cam.ViewportSize
		Hud.leap(if on then p.X / v.X else 0.5, if on then p.Y / v.Y else 0.45, tryLeap)
	else
		Hud.leap(nil, nil, tryLeap)
	end
end

function Client.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local r = remotes:WaitForChild("Breakaway", 60) :: RemoteEvent?
		local pose = remotes:WaitForChild("BreakawayPose", 60) :: any
		if not r or not pose then
			return
		end
		remote = r
		r.OnClientEvent:Connect(function(e: any)
			local ok, err = pcall(onEvent, e)
			if not ok then
				warn("Breakaway:", err)
			end
		end)
		pose.OnClientEvent:Connect(function(t: any, k: any, s: any, v: any, dir: any, mode: any, from: any, side: any)
			-- (Looks can come out of order: an older one's dropped.)
			if type(t) == "number" and B.PLACES[k] and type(s) == "number" and (not seen or t > seen.t) then
				seen = { t = t, k = k, s = s, v = v, dir = dir, mode = mode, from = from, side = if type(side) == "number" then side else 0 }
			end
		end)
	end)

	-- The first sight of it: the gold banner.
	local loaded, knew = player:GetAttribute("Breakaway") ~= nil, state()[B.SEEN_KEY] ~= nil
	player:GetAttributeChangedSignal("Breakaway"):Connect(function()
		local know = state()[B.SEEN_KEY] ~= nil
		if loaded and know and not knew then
			pcall(function()
				local PlaceBanner = require(script.Parent.PlaceBanner) :: any
				PlaceBanner.show(B.NAME, "The car nobody can catch", "🔗", true)
			end)
		end
		loaded, knew = true, know
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, taken: boolean)
		if not taken and (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX) then
			tryLeap()
		end
	end)

	-- The traffic it goes through is shoved aside, as by any other car.
	-- (Never a wall you're stuck against: still touching after a moment, it goes on through you.)
	local since, through = 0, 0
	Crashes.wild = function(): { any }
		local cf, me = at, rootPart()
		if not cf or pace <= 0 or os.clock() < through then
			return {}
		end
		local p = if me then cf:PointToObjectSpace(me.Position) else nil
		if p and math.abs(p.X) < HW + 5 and math.abs(p.Z) < HL + 8 then
			since = if since > 0 then since else os.clock()
			if os.clock() - since > 0.8 then
				since, through = 0, os.clock() + 1.5
				return {}
			end
		else
			since = 0
		end
		local f = cf.LookVector
		return {
			{
				box = Crash.box(cf.X, cf.Z, f.X, f.Z, HL, HW),
				body = { vx = f.X * pace, vz = f.Z * pace, w = 0, m = Crash.mass(HL, HW), i = math.huge },
				at = cf.Position,
				floor = cf.Y,
			},
		}
	end

	local slow, said = 0, 0
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(function()
			drawCar(dt)
			buck()
			leapButton()
			slow += dt
			local near = at ~= nil and (at.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 260
			if slow > (if near then 0.05 else 0.15) then
				slow = 0
				drawTrail()
			end
		end)
		if not ok and os.clock() - said > 10 then
			said = os.clock()
			warn("Breakaway:", err)
		end
	end)
end

-- (tools/emulate puts things where a preview wants them.)
Client._event = onEvent
Client._pose = function(p: any)
	seen = p
end
Client._draw = drawCar
Client._trail = drawTrail
Client._button = leapButton

return Client
