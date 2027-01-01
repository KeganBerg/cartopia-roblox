--!strict
-- New Year's Eve fireworks on the client (shared/Fireworks has the timetable, the show and the
-- Countdown Tower):
--   - the show over the Hub: rockets from the racks, bursts of every kind, the year spelled out
--     in sparks, drawn here from the shared program at the server's clock, so every player in a
--     server sees the same shells at the same moment; thinned on phones and slow frames;
--   - the sky turning to night round the Hub for the show (clock.forceNight, with Rave Mode's);
--   - the tower's board counting down and its glitter ball dropping in the last minute;
--   - the last ten seconds as big numbers on screen, then HAPPY NEW YEAR and who's ringing it in,
--     and the player's own midnight (whatever their time zone) as their own HAPPY NEW YEAR;
--   - the HUD pill (client/HubEvents asks Fireworks.pill) and a "come and watch" toast before a
--     show for players away from the Hub; a tap warps them to the Hub on foot.
-- Sounds are soft and far: booms arrive late with the distance, crackle is quiet.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fw = require(Shared:WaitForChild("Fireworks")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Juice = require(script.Parent.Juice) :: any
local Notices = require(script.Parent.Notices) :: any
local RaceLock = require(script.Parent.RaceLock) :: any

local Fireworks = {}

local player = Players.LocalPlayer
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"

-- ---------- Time ----------

-- The admin's test show (its midnight, s), from Workspace's LiveEvents list, or nil.
local testAt: number? = nil
local function readTest()
	testAt = nil
	local json = workspace:GetAttribute("LiveEvents")
	if type(json) ~= "string" then
		return
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(list) ~= "table" then
		return
	end
	local now = workspace:GetServerTimeNow()
	for _, e in list do
		if type(e) == "table" and e.kind == "fireworks" and type(e.from) == "number" and type(e.to) == "number" then
			local at = e.from / 1000 + Fw.TEST_LEAD
			if e.to / 1000 > now and now < at + Fw.SHOW then
				testAt = at
			end
		end
	end
end

-- Seconds this player's clock is ahead of UTC (their time zone, as the device has it).
local function localOffset(): number
	local ok, off = pcall(function()
		local now = math.floor(os.time())
		local dt = DateTime.fromUnixTimestamp(now)
		local l, u = dt:ToLocalTime(), dt:ToUniversalTime()
		local lt = os.time({ year = l.Year, month = l.Month, day = l.Day, hour = l.Hour, min = l.Minute, sec = l.Second })
		local ut = os.time({ year = u.Year, month = u.Month, day = u.Day, hour = u.Hour, min = u.Minute, sec = u.Second })
		return lt - ut
	end)
	return if ok and type(off) == "number" then off else 0
end

-- The Hub's middle, flat distance from the camera.
local function hubDistance(): number
	local cam = workspace.CurrentCamera
	if not cam then
		return math.huge
	end
	local p = cam.CFrame.Position
	return math.sqrt((p.X - Fw.HUB.x) ^ 2 + (p.Z - Fw.HUB.z) ^ 2)
end

-- ---------- Drawing the show ----------

local folder: Folder? = nil
local holder: Part? = nil
local function world(): Part
	if holder and holder.Parent then
		return holder
	end
	local f = Instance.new("Folder")
	f.Name = "FireworksShow"
	f.Parent = workspace
	folder = f
	local h = Instance.new("Part")
	h.Name = "Sky"
	h.Anchored = true
	h.CanCollide = false
	h.CanQuery = false
	h.CanTouch = false
	h.Transparency = 1
	h.Size = Vector3.new(1, 1, 1)
	h.CFrame = CFrame.new(Fw.HUB.x, 0, Fw.HUB.z)
	h.Parent = f
	holder = h
	return h
end

-- Attachments sit in the holder part (at the Hub's middle, unturned), so a world spot is just
-- its offset from it.
local function place(att: Attachment, p: Vector3)
	att.CFrame = CFrame.new(p - world().CFrame.Position)
end
local function placeCF(att: Attachment, cf: CFrame)
	att.CFrame = cf - world().CFrame.Position
end

local function seq(c: Color3, hot: number?): ColorSequence
	local white = c:Lerp(Color3.new(1, 1, 1), hot or 0.65)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, white),
		ColorSequenceKeypoint.new(0.12, c),
		ColorSequenceKeypoint.new(1, c:Lerp(Color3.new(0, 0, 0), 0.15)),
	})
end

local function fade(holdTo: number?): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(holdTo or 0.65, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function sized(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function emitter(parent: Instance, name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Rate = 0
	e.Enabled = true
	e.Texture = SPARK
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 3
	e.LockedToPart = false
	e.EmissionDirection = Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(180, 180)
	e.ZOffset = 0
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	e.Parent = parent
	return e
end

-- Burst slots: an attachment with its emitters and a flash light, reused once its sparks are out.
type Slot = { att: Attachment, main: ParticleEmitter, second: ParticleEmitter, flick: ParticleEmitter, light: PointLight, busyTo: number }
local slots: { Slot } = {}
local function slot(now: number): Slot
	for _, s in slots do
		if s.busyTo <= now and s.att.Parent then
			return s
		end
	end
	local att = Instance.new("Attachment")
	att.Name = "Burst"
	att.Parent = world()
	local light = Instance.new("PointLight")
	light.Brightness = 0
	light.Range = 120
	light.Shadows = false
	light.Parent = att
	local s: Slot = { att = att, main = emitter(att, "Main"), second = emitter(att, "Second"), flick = emitter(att, "Flicker"), light = light, busyTo = 0 }
	table.insert(slots, s)
	return s
end

-- Rockets on their way up: an attachment trailing gold sparks.
type Rocket = { att: Attachment, trail: ParticleEmitter, head: ParticleEmitter, from: Vector3, to: Vector3, t0: number, t1: number, shell: any, show: number, done: boolean }
local rockets: { Rocket } = {}
local spareRockets: { Rocket } = {}
local function rocket(shell: any, show: number): Rocket
	local r = table.remove(spareRockets)
	if not r then
		local att = Instance.new("Attachment")
		att.Name = "Rocket"
		att.Parent = world()
		local trail = emitter(att, "Trail")
		trail.Rate = 70
		trail.Speed = NumberRange.new(1, 4)
		trail.Lifetime = NumberRange.new(0.35, 0.7)
		trail.Size = sized(1.3, 0.1)
		trail.Color = seq(Color3.fromHex("#ffb347"), 0.5)
		trail.Transparency = fade(0.4)
		trail.Acceleration = Vector3.new(0, -10, 0)
		trail.Drag = 2
		trail.Brightness = 2
		local head = emitter(att, "Head")
		head.Texture = GLOW
		head.Rate = 40
		head.Speed = NumberRange.new(0)
		head.Lifetime = NumberRange.new(0.06, 0.1)
		head.Size = sized(2.4, 1.6)
		head.Color = ColorSequence.new(Color3.fromHex("#fff1c9"))
		head.Transparency = NumberSequence.new(0.1)
		r = { att = att, trail = trail, head = head, from = Vector3.zero, to = Vector3.zero, t0 = 0, t1 = 0, shell = nil, show = 0, done = false }
	end
	local h = world()
	local base = h.CFrame.Position
	if shell.from then
		-- A player's own rocket (the launch pad): from its tube, to a point in the world.
		r.from = shell.from
		r.to = Vector3.new(shell.x, shell.y, shell.z)
	else
		local rack = Fw.RACKS[shell.rack]
		r.from = Vector3.new(rack.x, base.Y + 5, rack.z)
		r.to = Vector3.new(shell.x, shell.y, shell.z) + Vector3.new(base.X, base.Y, base.Z)
	end
	-- A ripple of hot air over the mortar or tube it leaves (client/HeatHaze).
	local from = r.from
	pcall(function()
		local HeatHaze = require(script.Parent:FindFirstChild("HeatHaze") :: any) :: any
		HeatHaze.burst(from, 3, 1.4)
	end)
	r.t0 = show + shell.t - shell.rise
	r.t1 = show + shell.t
	r.shell = shell
	r.show = show
	r.done = false
	place(r.att, r.from)
	r.trail.Enabled = true
	r.head.Enabled = true
	table.insert(rockets, r)
	return r
end

local budget = 1
local function count(n: number): number
	return math.max(1, math.floor(n * budget + 0.5))
end

-- Soft, far sounds: the boom arrives after the light, by the distance.
local Sfx: any = nil
local function loadSfx()
	if Sfx == nil then
		local ok, m = pcall(function()
			return require(script.Parent.Sounds.Sfx)
		end)
		Sfx = if ok then m else false
	end
end
local function sound(name: string, at: Vector3, loud: number)
	loadSfx()
	if not Sfx then
		return
	end
	local cam = workspace.CurrentCamera
	local d = if cam then (cam.CFrame.Position - at).Magnitude else 300
	local vol = loud * math.clamp(260 / math.max(d, 1), 0.08, 1)
	task.delay(math.min(d / 1200, 2.5), function()
		pcall(Sfx.play, name, { volume = vol, speed = 0.92 + math.random() * 0.16 })
	end)
end

local function flash(s: Slot, c: Color3, strength: number)
	if budget < 0.5 then
		return
	end
	s.light.Color = c:Lerp(Color3.new(1, 1, 1), 0.4)
	-- (Gentler with Settings > Reduce flashing on.)
	s.light.Brightness = (if Motion.calmFlash() then 1.2 else 5) * strength
	TweenService:Create(s.light, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end

-- One shell's burst at `at` (world), as its kind says.
local function burst(shell: any, at: Vector3, now: number)
	local c = Color3.fromHex(shell.hex or Fw.COLORS[shell.color] or "#ffffff")
	local c2 = Color3.fromHex(shell.hex2 or Fw.COLORS[shell.color2] or "#ffffff")
	local k = shell.size or 1
	local s = slot(now)
	placeCF(s.att, CFrame.new(at))
	local main, second, flick = s.main, s.second, s.flick
	-- The defaults: a round burst falling slowly, each spark drawn as a streak along its flight.
	-- (Turned -90: at 0 Roblox lays the stretched picture across the way it flies, as in client/DriftFx.)
	for _, e in { main, second } do
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rotation = NumberRange.new(-90)
		e.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(0.35, 0.9), NumberSequenceKeypoint.new(1, 0) })
	end
	main.Texture = SPARK
	main.SpreadAngle = Vector2.new(180, 180)
	main.EmissionDirection = Enum.NormalId.Top
	main.Color = seq(c)
	main.Transparency = fade()
	main.Size = sized(3.4 * k, 0.9 * k)
	main.Speed = NumberRange.new(95 * k, 115 * k)
	main.Lifetime = NumberRange.new(1.6, 2.3)
	main.Drag = 2
	main.Acceleration = Vector3.new(0, -16, 0)
	main.Brightness = 3
	second.Texture = SPARK
	second.SpreadAngle = Vector2.new(180, 180)
	second.Color = seq(c2)
	second.Transparency = fade()
	second.Size = sized(2.2 * k, 0.4 * k)
	second.Speed = NumberRange.new(40 * k, 60 * k)
	second.Lifetime = NumberRange.new(1.4, 2)
	second.Drag = 2
	second.Acceleration = Vector3.new(0, -14, 0)
	second.Brightness = 2.5
	flick.Texture = SPARK
	flick.SpreadAngle = Vector2.new(180, 180)
	flick.Color = ColorSequence.new(Color3.fromHex("#fffbe8"))
	flick.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
	flick.Size = sized(1.6 * k, 0.2)
	flick.Speed = NumberRange.new(10, 70 * k)
	flick.Lifetime = NumberRange.new(0.12, 0.35)
	flick.Drag = 3
	flick.Acceleration = Vector3.new(0, -8, 0)
	flick.Brightness = 4
	local life = 2.6
	local kind = shell.kind
	if kind == "peony" then
		main:Emit(count(90))
	elseif kind == "chrysanthemum" then
		-- Long glittering trails: a slower, longer-lived second shell in white-gold under the first.
		main.Lifetime = NumberRange.new(2, 2.8)
		main:Emit(count(80))
		second.Color = seq(Color3.fromHex("#ffe9a8"), 0.3)
		second.Speed = NumberRange.new(70 * k, 100 * k)
		second.Lifetime = NumberRange.new(2.4, 3.2)
		second.Size = sized(1.4 * k, 0.2)
		second:Emit(count(80))
		life = 3.4
	elseif kind == "willow" then
		-- Gold strands that hang and drift down.
		local gold = Color3.fromHex("#ffc04a")
		main.Color = seq(gold, 0.5)
		main.Speed = NumberRange.new(70 * k, 90 * k)
		main.Lifetime = NumberRange.new(3.6, 4.6)
		main.Drag = 1.5
		main.Acceleration = Vector3.new(0, -13, 0)
		main.Size = sized(2.8 * k, 0.6 * k)
		main.Transparency = fade(0.75)
		main:Emit(count(110))
		second.Color = seq(Color3.fromHex("#ffdf8a"), 0.3)
		second.Speed = NumberRange.new(45 * k, 75 * k)
		second.Lifetime = NumberRange.new(3.2, 4.4)
		second.Drag = 1.6
		second.Acceleration = Vector3.new(0, -12, 0)
		second.Size = sized(1.6 * k, 0.3)
		second:Emit(count(90))
		life = 4.8
		c = gold
	elseif kind == "ring" then
		-- A flat ring, turned to face the middle of the square (and so most of the crowd): one
		-- spark at a time, the attachment's Top turned to each spoke, no spread.
		local toHub = Vector3.new(Fw.HUB.x, at.Y, Fw.HUB.z) - at
		local n = if toHub.Magnitude > 1 then toHub.Unit else Vector3.new(0, 0, 1)
		local side = n:Cross(Vector3.new(0, 1, 0)).Unit
		main.SpreadAngle = Vector2.new(0, 0)
		main.Speed = NumberRange.new(100 * k, 100 * k)
		main.Lifetime = NumberRange.new(1.8, 2.1)
		local spokes = count(64)
		for j = 1, spokes do
			local a = j * math.pi * 2 / spokes
			local dir = side * math.cos(a) + Vector3.new(0, math.sin(a), 0)
			placeCF(s.att, CFrame.fromMatrix(at, dir:Cross(n).Unit, dir))
			main:Emit(1)
		end
		placeCF(s.att, CFrame.new(at))
		second.Speed = NumberRange.new(20, 30)
		second:Emit(count(20))
	elseif kind == "double" then
		main:Emit(count(70))
		second.Speed = NumberRange.new(45 * k, 50 * k)
		second.Size = sized(2.6 * k, 0.5)
		second:Emit(count(45))
	elseif kind == "crackle" then
		-- A white burst, then the air crackles with tiny flashes a moment later.
		main.Color = seq(Color3.fromHex("#fff6d8"), 0.4)
		main.Size = sized(2.4 * k, 0.5)
		main:Emit(count(60))
		local n = count(18)
		for j = 1, 5 do
			task.delay(0.45 + j * 0.18, function()
				if not s.att.Parent then
					return
				end
				for _ = 1, n do
					local off = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 80 * k
					place(s.att, at + off)
					flick:Emit(2)
				end
				place(s.att, at)
			end)
		end
		task.delay(0.5, function()
			sound("firework-crackle", at, 0.5)
		end)
		life = 2.8
		c = Color3.fromHex("#fff6d8")
	elseif kind == "palm" then
		-- A few big comets, like the fronds of a palm.
		main.Size = sized(3.8 * k, 1 * k)
		main.Speed = NumberRange.new(85 * k, 100 * k)
		main.Lifetime = NumberRange.new(2.2, 2.8)
		main.Drag = 1.3
		main.Acceleration = Vector3.new(0, -24, 0)
		main.Color = seq(c, 0.5)
		main:Emit(count(14))
		second.Color = seq(Color3.fromHex("#ffd37a"), 0.4)
		second.Speed = NumberRange.new(30 * k, 90 * k)
		second.Size = sized(1.2, 0.2)
		second.Lifetime = NumberRange.new(1.6, 2.4)
		second:Emit(count(60))
		life = 3
	elseif kind == "strobe" then
		-- Slow white sparks that blink as they fall.
		main.Color = seq(c, 0.3)
		main.Speed = NumberRange.new(60 * k, 75 * k)
		main:Emit(count(40))
		local n = count(14)
		for j = 1, 6 do
			task.delay(0.35 + j * 0.22, function()
				if not s.att.Parent then
					return
				end
				for _ = 1, n do
					local off = Vector3.new(math.random() - 0.5, math.random() * 0.8 - 0.6, math.random() - 0.5) * 70 * k
					place(s.att, at + off)
					flick:Emit(1)
				end
				place(s.att, at)
			end)
		end
		life = 3
	elseif kind == "year" then
		main.Orientation = Enum.ParticleOrientation.FacingCamera
		main.Rotation = NumberRange.new(0)
		main.Squash = NumberSequence.new(0)
		second.Orientation = Enum.ParticleOrientation.FacingCamera
		second.Rotation = NumberRange.new(0)
		second.Squash = NumberSequence.new(0)
		-- The year in sparks, turned to face this player's camera, then a soft glitter fall.
		local cam = workspace.CurrentCamera
		local to = if cam then cam.CFrame.Position else Vector3.new(0, at.Y, 200)
		local dir = Vector3.new(to.X - at.X, 0, to.Z - at.Z)
		dir = if dir.Magnitude > 1 then dir.Unit else Vector3.new(0, 0, 1)
		local right = Vector3.new(0, 1, 0):Cross(dir).Unit
		main.Speed = NumberRange.new(1, 3)
		main.Lifetime = NumberRange.new(2.6, 3.3)
		main.Drag = 2
		main.Acceleration = Vector3.new(0, -3, 0)
		main.Size = sized(4.6, 1.6)
		main.Color = seq(c, 0.45)
		main.Transparency = fade(0.8)
		main.Size = sized(3.8, 1.2)
		-- Glitter drifting down off the letters.
		second.Speed = NumberRange.new(2, 8)
		second.Lifetime = NumberRange.new(2, 2.8)
		second.Acceleration = Vector3.new(0, -12, 0)
		second.Size = sized(1.3, 0.2)
		second.Color = seq(Color3.fromHex("#ffe9a8"), 0.3)
		local every = if budget < 0.5 then 6 else 3
		for i, p in Fw.yearPoints() do
			place(s.att, at + right * p.x * 1.15 + Vector3.new(0, p.y * 1.15, 0))
			main:Emit(1)
			if i % every == 0 then
				second:Emit(1)
			end
		end
		place(s.att, at)
		life = 3.6
	else
		main:Emit(count(80))
	end
	s.busyTo = now + life + 0.3
	flash(s, c, if kind == "year" then 1.4 else 1)
	sound("firework-boom", at, if kind == "willow" or kind == "year" then 0.8 else 0.6)
end

-- Where a rocket is at f (0..1 of its climb): fast off the rack, easing to a stop at its burst.
local function climb(r: Rocket, f: number): Vector3
	local e = 1 - (1 - f) * (1 - f)
	local p = r.from:Lerp(r.to, e)
	return p
end

-- ---------- The show's clock ----------

local programAt: number? = nil
local program: { any } = {}
local nextShell = 1

local function stepShow(t: number, show: number, near: boolean)
	if programAt ~= show then
		programAt = show
		budget = Juice.budget()
		if budget > 0 then
			budget = math.clamp(budget, 0.35, 1)
		end
		program = Fw.program(show, if budget > 0 then budget else 0.35)
		nextShell = 1
		-- Joining mid-show: skip the shells already on their way.
		while nextShell <= #program do
			local sh = program[nextShell]
			if show + sh.t - sh.rise >= t - 0.05 then
				break
			end
			nextShell += 1
		end
	end
	-- Launch what's due (only drawn near the Hub; far away, the shells just pass).
	while nextShell <= #program do
		local sh = program[nextShell]
		local launch = show + sh.t - sh.rise
		if launch > t then
			break
		end
		nextShell += 1
		if near and t - launch < 0.5 then
			rocket(sh, show)
			if math.random() < 0.5 then
				sound("firework-launch", Vector3.new(Fw.RACKS[sh.rack].x, 2, Fw.RACKS[sh.rack].z), 0.35)
			end
		end
	end
end

local function stepRockets(t: number)
	local keep = {}
	for _, r in rockets do
		if not r.done then
			local f = math.clamp((t - r.t0) / math.max(r.t1 - r.t0, 0.05), 0, 1)
			place(r.att, climb(r, f))
			if f >= 1 then
				r.done = true
				r.trail.Enabled = false
				r.head.Enabled = false
				burst(r.shell, r.to, t)
				task.delay(0.8, function()
					table.insert(spareRockets, r)
				end)
			else
				table.insert(keep, r)
			end
		end
	end
	rockets = keep
end

-- ---------- Night ----------

local nightNow = 0
local function hookNight()
	local ok = pcall(function()
		local Game = Shared:WaitForChild("Game")
		local clock = require(Game:WaitForChild("clock")) :: any
		local techno = require(Game:WaitForChild("techno")) :: any
		local rave = techno.technoNight
		clock.forceNight(function(now: number?): number
			local r = if rave then rave(now) else 0
			return math.max(r, nightNow)
		end)
	end)
	if not ok then
		warn("Fireworks: no night hook")
	end
end

-- ---------- The tower ----------

local boardAt = 0
local towerKept: Instance? = nil
local towerLooked = 0
local function stepTower(t: number, state: any)
	if t - boardAt >= 0.2 then
		boardAt = t
		local big, small = Fw.board(t, testAt)
		for _, l in CollectionService:GetTagged(Fw.BOARD_TAG) do
			if l:IsA("TextLabel") then
				local text = if l.Name == "Big" then big else small
				if l.Text ~= text then
					l.Text = text
				end
			end
		end
	end
	-- (Found once and kept: looking for it goes through every piece of the shared world, so while it's
	-- not here, as anywhere away from the Hub, that's done every couple of seconds and not each frame.)
	if towerKept and not towerKept:IsDescendantOf(workspace) then
		towerKept = nil
	end
	if not towerKept and t - towerLooked >= 2 then
		towerLooked = t
		local world = workspace:FindFirstChild("World")
		towerKept = world and world:FindFirstChild("CountdownTower", true)
	end
	local ball = towerKept and towerKept:FindFirstChild("Ball")
	if ball and ball:IsA("Model") and ball.PrimaryPart then
		local base = ball:GetAttribute("BaseY")
		if type(base) ~= "number" then
			base = ball.PrimaryPart.CFrame.Position.Y - Fw.TOWER.ballTop
			ball:SetAttribute("BaseY", base)
		end
		local y = (base :: number) + Fw.ballAt(t, state.at)
		local p = ball.PrimaryPart.CFrame.Position
		if math.abs(p.Y - y) > 0.01 then
			ball:PivotTo(CFrame.new(p.X, y, p.Z) * CFrame.Angles(0, t * 0.6 % (math.pi * 2), 0))
		end
	end
end

-- ---------- The screen: countdown and HAPPY NEW YEAR ----------

local gui: ScreenGui? = nil
local countBox: Frame? = nil
local countNum: TextLabel? = nil
local countScale: UIScale? = nil
local cheer: Frame? = nil
local cheerUntil = 0 -- when the HAPPY NEW YEAR card goes (server clock)

local function screen(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local pg = player:WaitForChild("PlayerGui")
	local g = Instance.new("ScreenGui")
	g.Name = "Fireworks"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 66
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = pg
	gui = g
	return g
end

-- Each box on the screen carries a "Fit" UIScale: the screen's size against a laptop's, so a
-- phone shows the same picture smaller.
local function fitOf(): number
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(1280, 800)
	if v.X < 2 or v.Y < 2 then
		v = Vector2.new(1280, 800)
	end
	return math.clamp(math.min(v.X / 1100, v.Y / 760), 0.5, 1)
end
local function fitScale()
	local g = gui
	if not g then
		return
	end
	for _, box in g:GetChildren() do
		local f = box:FindFirstChild("Fit")
		if f and f:IsA("UIScale") then
			f.Scale = fitOf()
		end
	end
end
local function fitBox(box: GuiObject)
	Ui.new("UIScale", { Name = "Fit", Scale = fitOf(), Parent = box })
end

local function hideCount()
	if countBox then
		countBox:Destroy()
		countBox, countNum, countScale = nil, nil, nil
	end
end

local lastShown = -1
local function showCount(n: number)
	if not countBox then
		local g = screen()
		local box = Ui.new("Frame", { Name = "Countdown", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(420, 230), Parent = g })
		fitBox(box)
		Ui.text({ Name = "Over", Text = "NEW YEAR IN", TextSize = 34, Stroke = 3, Shadow = 3, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 40), Parent = box })
		local num = Ui.text({ Name = "Num", Text = "", TextSize = 150, Stroke = 6, Shadow = 6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 140), Size = UDim2.fromOffset(420, 170), Parent = box })
		local sc = Instance.new("UIScale")
		sc.Parent = num
		countBox, countNum, countScale = box, num, sc
	end
	if n ~= lastShown and countNum and countScale then
		lastShown = n
		countNum.Text = tostring(n)
		local face = countNum:FindFirstChild("Face") :: TextLabel?
		if face then
			face.Text = countNum.Text
			-- Gold for the last three.
			face.TextColor3 = if n <= 3 then Color3.fromHex("#ffd23f") else Color3.new(1, 1, 1)
		end
		countScale.Scale = 1.35
		TweenService:Create(countScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		pcall(function()
			if Sfx then
				Sfx.play("newyear-tick", { volume = if n <= 3 then 0.55 else 0.4 })
			end
		end)
	end
end

local function showCheer(who: string?, mine: boolean)
	if cheer then
		cheer:Destroy()
	end
	local g = screen()
	local outer = Ui.new("Frame", { Name = "HappyNewYear", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(760, 300), Parent = g })
	fitBox(outer)
	cheer = outer
	local box = Ui.new("Frame", { Name = "Pop", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = outer })
	local title = Ui.text({ Name = "Title", Text = "HAPPY NEW YEAR!", TextSize = 72, Stroke = 5, Shadow = 5, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 84), Parent = box })
	local face = title:FindFirstChild("Face")
	if face then
		Ui.gradient("#ffe97a", "#ffb020").Parent = face
	end
	local year = Ui.text({ Name = "Year", Text = tostring(Fw.YEAR), TextSize = 128, Stroke = 6, Shadow = 6, Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 140), Parent = box })
	local yf = year:FindFirstChild("Face")
	if yf then
		local grad = Ui.new("UIGradient", { Rotation = 0, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#ff6fd8")),
			ColorSequenceKeypoint.new(0.35, Color3.fromHex("#ffd23f")),
			ColorSequenceKeypoint.new(0.7, Color3.fromHex("#5ee7ff")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#b98cff")),
		}) })
		grad.Parent = yf
		-- A slow shimmer across the year.
		task.spawn(function()
			local t0 = os.clock()
			while grad.Parent do
				grad.Offset = Vector2.new(math.sin((os.clock() - t0) * 1.6) * 0.25, 0)
				task.wait()
			end
		end)
	end
	local line = if mine then "IT'S 2027 WHERE YOU ARE!" elseif who then `{string.upper(who)} RING IN {Fw.YEAR}!` else "FROM EVERYONE IN CARTOPIA!"
	if who and not string.find(who, " and ") and not mine then
		line = `{string.upper(who)} RINGS IN {Fw.YEAR}!`
	end
	Ui.text({ Name = "Line", Text = line, TextSize = 30, Stroke = 3, Shadow = 3, Position = UDim2.fromOffset(0, 226), Size = UDim2.new(1, 0, 0, 40), TextScaled = true, Parent = box })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 14, Parent = (box:FindFirstChild("Line") :: Instance) })
	local sc = Instance.new("UIScale")
	sc.Scale = 0.4
	sc.Parent = box
	TweenService:Create(sc, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	pcall(function()
		Juice.confetti()
	end)
	pcall(function()
		if Sfx then
			Sfx.play("newyear-cheer", { volume = 0.55 })
		end
	end)
	cheerUntil = workspace:GetServerTimeNow() + Fw.CHEER
end

-- ---------- The pill and the toasts ----------

-- In its turn in the main screen's one spot (client/Notices): it slid in over the flashing-lights
-- warning (new-player tour, 2026-12-26). kind "tip" waits for the tutorial to end; "news" is about a
-- show starting soon. Without a kind it answers the player's own tap, drawn at once.
local function toast(text: string, kind: string?)
	if kind then
		Notices.toast(text, kind, "fireworks")
		return
	end
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(5, function()
		Motion.out(t)
	end)
end

local function placeOf(state: any): string
	if state.test then
		return "Test show"
	end
	local who = Fw.who(state.zone)
	return if who then `Midnight in {who}` else "Midnight"
end

-- What the HUD's event pill shows while a show is near or on (client/HubEvents), or nil to leave
-- it to the Hub's hourly events: { title, sub, live }.
function Fireworks.pill(t: number): { title: string, sub: string, live: boolean }?
	local s = Fw.state(t, testAt)
	local near = hubDistance() < Fw.WATCH
	if s.phase == "show" then
		return { title = "🎆 Fireworks: LIVE!", sub = if near then "Look up over the fountain!" else "Tap to watch at the Hub", live = true }
	elseif s.phase == "eve" and s.at - t <= Fw.SOON then
		return { title = `🎆 Fireworks in {Fw.clock(s.at - t)}`, sub = if near then placeOf(s) else `{placeOf(s)}   Tap to watch`, live = false }
	end
	return nil
end

-- A show is on (or its HAPPY NEW YEAR card): prize cards wait till it's over (Popups/FireworksPrize).
function Fireworks.showing(): boolean
	local s = Fw.state(workspace:GetServerTimeNow(), testAt)
	return s.phase == "show" or cheer ~= nil
end

-- A player's own rocket from the launch pad (server/FireworksWatch): climbs from the pad's tube
-- and bursts in their car's colour. Drawn only near the Hub.
local OWN_KINDS = { "peony", "chrysanthemum", "ring", "palm", "willow", "crackle" }
function Fireworks.launchOwn(from: Vector3, hex: string, seed: number)
	if hubDistance() > Fw.SEE then
		return
	end
	local rng = Random.new(seed)
	local now = workspace:GetServerTimeNow()
	local rise = 1.5
	-- Bright in the night sky, whatever the paint (a black car's rocket bursts silver).
	local hh, ss, vv = Color3.fromHex(hex):ToHSV()
	hex = Color3.fromHSV(hh, ss, math.max(vv, 0.9)):ToHex()
	local shell = {
		t = 0,
		rise = rise,
		kind = OWN_KINDS[rng:NextInteger(1, #OWN_KINDS)],
		x = from.X + rng:NextNumber(-12, 12),
		y = from.Y + rng:NextNumber(95, 120),
		z = from.Z + rng:NextNumber(-12, 12),
		from = from,
		hex = hex,
		hex2 = "#fff4d6",
		size = 0.75,
	}
	rocket(shell, now + rise)
	sound("firework-launch", from, 0.4)
end

-- Takes the player to the Hub on foot to watch (the pill's tap, the toast's hint).
function Fireworks.watch()
	if hubDistance() < Fw.WATCH then
		toast("🎆 Look up over the fountain!")
		return
	end
	local ok, Warp = pcall(function()
		return require(script.Parent.Popups.Warp)
	end)
	if ok and Warp and Warp.go("hub", "the fireworks") then
		return
	end
	toast("🎆 The fireworks are over the Hub's fountain!")
end

-- ---------- The loop ----------

local warned: { [number]: boolean } = {}
local cheered: { [number]: boolean } = {}
local mineAt: number? = nil
local teased = false

local function step()
	local t = workspace:GetServerTimeNow()
	local state = Fw.state(t, testAt)
	local dist = hubDistance()
	local near = dist < Fw.SEE
	-- The sky.
	local n = 0
	if state.phase == "show" or state.phase == "eve" then
		n = Fw.night(t, state.at)
	end
	nightNow = if near then n else 0
	stepTower(t, state)
	-- The show itself, from a few seconds before midnight (the first rockets' climb).
	if state.phase == "show" or (state.phase == "eve" and state.at - t < 4) then
		stepShow(t, state.at, near)
	end
	stepRockets(t)
	-- The big numbers, then HAPPY NEW YEAR (not over a race).
	local left = state.at - t
	if state.phase == "eve" and left <= Fw.COUNT and left > 0 and not RaceLock.active() then
		showCount(math.ceil(left))
	else
		if countBox then
			hideCount()
		end
		lastShown = -1
	end
	if state.phase == "show" and t - state.at < 2 and not cheered[state.at] then
		cheered[state.at] = true
		if not RaceLock.active() then
			local mine = mineAt ~= nil and math.abs(state.at - mineAt) < 1
			showCheer(Fw.who(state.zone), mine)
		end
	end
	if cheer and t >= cheerUntil then
		local box = cheer
		cheer = nil
		Motion.out(box)
	end
	-- This player's own midnight, when it isn't on the hour (no show then): their own cheer.
	if mineAt and not cheered[mineAt] and t >= mineAt and t - mineAt < 5 and Fw.zoneAt(mineAt) == nil then
		cheered[mineAt] = true
		if not RaceLock.active() then
			showCheer(nil, true)
		end
	end
	-- A heads-up for players away from the Hub.
	if state.phase == "eve" and left <= Fw.WARN and left > Fw.COUNT and not warned[state.at] then
		warned[state.at] = true
		if dist > Fw.WATCH then
			toast(`🎆 Fireworks over the Hub in {math.ceil(left / 60)} minutes! Watch to win an exclusive aura.`, "news")
		end
	end
	if not teased and t > 5 then
		teased = true
		task.delay(25, function()
			local s2 = Fw.state(workspace:GetServerTimeNow(), testAt)
			if s2.phase == "tease" then
				toast("🎆 Dec 31: fireworks over the Hub every hour! Watch one to win an exclusive aura.", "tip")
			elseif s2.phase == "eve" then
				local HubEv = require(Shared:WaitForChild("HubEvents")) :: any
				toast(`🎆 Fireworks over the Hub at {HubEv.localTime(s2.at)}! Watch one to win an exclusive aura.`, "tip")
			end
		end)
	end
end

function Fireworks.start()
	if os.time() > Fw.DRESS_TO then
		return
	end
	mineAt = Fw.MIDNIGHT - localOffset()
	loadSfx()
	hookNight()
	readTest()
	workspace:GetAttributeChangedSignal("LiveEvents"):Connect(readTest)
	-- Rockets from the launch pad, and the "wait" note when this player pressed too soon.
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild(Fw.LAUNCH_REMOTE, 60) :: RemoteEvent?
		if not remote then
			return
		end
		remote.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any)
			if kind == "launch" and typeof(a) == "Vector3" and type(b) == "string" and type(c) == "number" then
				pcall(Fireworks.launchOwn, a, b, c)
			elseif kind == "wait" and type(a) == "number" then
				toast(`🚀 Next rocket in {math.ceil(a)} s`)
			end
		end)
	end)
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitScale)
	end
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("Fireworks:", err)
		end
	end)
end

-- Previews (tools/emulate/fireworks.luau).
Fireworks._showCount = showCount
Fireworks._showCheer = showCheer
Fireworks._burst = burst
Fireworks._step = step
function Fireworks._setTest(at: number?)
	testAt = at
end

return Fireworks
