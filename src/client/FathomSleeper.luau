--!strict
-- The Sleeper on this player's client (shared/FathomSleeper has the rules and the drawings): the bars
-- across its cave till all four gears are in, the way down, the noise they make and how far it opens
-- its eyes at it, its lure, being swept back when it wakes, and the switch for the Sea Gate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Sleeper = require(Shared:WaitForChild("FathomSleeper")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local FathomClient = require(script.Parent:WaitForChild("Fathom")) :: any
local PlaceBanner = require(script.Parent:WaitForChild("PlaceBanner")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomSleeper = {}
local player = Players.LocalPlayer
local PI = math.pi
local MOUTH = { a = Fathom.LAIR.a + 14, b = Fathom.LAIR.b - 54, r = 13 }
local OUT = { a = MOUTH.a - 42, b = MOUTH.b, yaw = PI / 2 } -- back out, nose to the street
local AMBER = Color3.fromHex(Sleeper.AMBER)
local DULL = Color3.fromHex("#6b5a34")

type Set = {
	folder: Folder,
	lids: { { parts: { any }, upper: boolean, frame: CFrame } },
	eyes: { BasePart },
	look: { PointLight },
	lure: { any },
	lever: { any },
	prompt: ProximityPrompt,
	t: number,
	noise: number,
	open: number,
	groaned: boolean,
	pulled: number?,
	beat: number,
	awake: boolean,
	warned: number,
}
local set: Set? = nil
local bars: { folder: Folder, lamps: { BasePart }, n: number }? = nil
local told = -10

local function at(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end
local function state(): any
	return Fathom.decode(player:GetAttribute("FathomState"))
end

-- ---- The bars across the cave ---------------------------------------------------------------------

local function unbar()
	if bars then
		bars.folder:Destroy()
		bars = nil
	end
end
local function bar(n: number)
	if n >= #Fathom.GEARS then
		if bars then
			unbar()
		end
		return
	end
	local frame = CFrame.new(at(MOUTH.a, -0.3, MOUTH.b)) * CFrame.Angles(0, PI / 2, 0)
	if not bars then
		local f = Instance.new("Folder")
		f.Name = "FathomBars"
		SandKit.parts(Sleeper.grille(), frame, f)
		local lamps = {}
		for i = 1, #Fathom.GEARS do
			local p = Instance.new("Part")
			p.Name = "BarLamp"
			p.Shape = Enum.PartType.Ball
			p.Anchored = true
			p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
			p.Size = Vector3.new(1.8, 1.8, 1.8)
			local u, y, v = Sleeper.lampAt(i)
			p.CFrame = frame * CFrame.new(u, y, v)
			p.Parent = f
			lamps[i] = p
		end
		f.Parent = workspace
		bars = { folder = f, lamps = lamps, n = -1 }
	end
	local b = bars :: any
	if b.n ~= n then
		b.n = n
		for i, p in b.lamps do
			p.Material = if i <= n then Enum.Material.Neon else Enum.Material.SmoothPlastic
			p.Color = Color3.fromHex(if i <= n then "#ffd48a" else "#2c4349")
		end
	end
end

-- ---- The cavern ------------------------------------------------------------------------------------

local function leave()
	local s = set
	set = nil
	FathomClient.room = nil
	if s then
		s.folder:Destroy()
	end
end

local Y = Sleeper.FLOOR
local function pull()
	local s = set
	if not s or s.pulled or FathomClient.busy() then
		return
	end
	s.pulled = 0
	s.prompt.Enabled = false
	SandKit.play("rescue-rumble", 0.8, 0.3)
	FathomClient.done("gate")
end

local function build(): Set
	local f = Instance.new("Folder")
	f.Name = "FathomSleeper"
	f.Parent = workspace
	local origin = CFrame.new(at(0, Y, 0))
	SandKit.parts(Sleeper.cavern(), origin, f)
	local body = CFrame.new(at(Sleeper.AT.a, Y, Sleeper.AT.b))
	local eyes, look, lids = {}, {}, {}
	for _, b in SandKit.parts(Sleeper.body(), body, f) do
		if b.part.Name == "SleeperEye" then
			table.insert(eyes, b.part)
			table.insert(look, SandKit.glow(b.part, Sleeper.AMBER, 60, 0))
		end
	end
	for _, e in Sleeper.EYES do
		local frame = body * CFrame.new(e.u, e.y, e.z)
		for _, upper in { true, false } do
			table.insert(lids, { parts = SandKit.parts(Sleeper.lid(upper), frame, f), upper = upper, frame = frame })
		end
	end
	SandKit.parts(Sleeper.rod(), body, f)
	local L = Sleeper.LURE
	local lure = SandKit.parts(Sleeper.lure(), CFrame.new(at(L.a, Y + L.y, L.b)), f)
	SandKit.parts(Sleeper.landing(), CFrame.new(at(Sleeper.START.a, Y, Sleeper.START.b)), f)
	for i, v in Sleeper.VENTS do
		if i > 1 then
			local vent: { any } = {}
			;(require(Shared:WaitForChild("FathomKit")) :: any).vent(vent, 0, 0, 0)
			SandKit.parts(vent, CFrame.new(at(v.a, Y, v.b)), f)
		end
		local p = at(v.a, Y + 0.4, v.b)
		local from = SandKit.anchor(f, "VentBubbles", p.X, p.Y, p.Z)
		from.Size = Vector3.new(8, 0.4, 8)
		FathomClient.bubbles(from, 26, 26, 6)
	end
	local up = at(Sleeper.START.a, Y + 4, Sleeper.START.b)
	local way = SandKit.prompt(SandKit.anchor(f, "WayUp", up.X, up.Y, up.Z), "Go", "Back up", 15, 0.4)
	way.UIOffset = Vector2.new(0, 110) -- (over the car, not on it)
	way.Triggered:Connect(function()
		FathomClient.lift(OUT)
	end)
	local S = Sleeper.SWITCH
	local turned = CFrame.Angles(0, PI / 2, 0)
	SandKit.parts(Sleeper.switch(), CFrame.new(at(S.a, Y, S.b)) * turned, f)
	local lever = SandKit.parts(Sleeper.lever(), CFrame.new(at(S.a, Y + 6.8, S.b)) * turned, f)
	local sp = at(S.a - 4, Y + 4, S.b)
	local prompt = SandKit.prompt(SandKit.anchor(f, "SwitchSpot", sp.X, sp.Y, sp.Z), "Pull", "Sea Gate", 14)
	prompt.Triggered:Connect(pull)
	prompt.Enabled = not state().open
	return { folder = f, lids = lids, eyes = eyes, look = look, lure = lure, lever = lever, prompt = prompt, t = 0, noise = 0, open = -1, groaned = false, pulled = nil, beat = 0, awake = false, warned = -20 }
end

local function vent(a: number, b: number): any
	for _, v in Sleeper.VENTS do
		if (a - v.a) ^ 2 + (b - v.b) ^ 2 < Fathom.VENT_REACH ^ 2 then
			return v
		end
	end
	return nil
end
local function rest(id: string?): any
	local S = Sleeper.START
	for i, v in Sleeper.VENTS do
		if i > 1 and v.id == id then
			return { a = v.a, y = Y, b = v.b, yaw = S.yaw, room = true }
		end
	end
	return { a = S.a, y = Y, b = S.b, yaw = S.yaw, room = true }
end

local function down()
	local yes = FathomClient.lift({ a = 0, b = 0, yaw = 0 }, nil, false, function(): any
		unbar()
		set = build()
		FathomClient.room = { vent = vent, rest = rest, look = Sleeper.LOOK, low = Y - 14, leave = leave }
		return rest(nil)
	end)
	if yes then
		task.delay(1.6, function()
			PlaceBanner.show("The Sleeper", "Drive slowly. Very slowly", "🤫", true)
		end)
		task.delay(6, function()
			if set then
				SandKit.toast("The faster you go, the more it hears. When its eyes open, stop behind a boulder")
			end
		end)
	end
end

-- Its eyes `open` (0 to 1).
local function gaze(s: Set, open: number)
	if math.abs(open - s.open) < 0.004 then
		return
	end
	s.open = open
	for _, l in s.lids do
		local dy, dz = Sleeper.lidAt(l.upper, open)
		SandKit.shift(l.parts, l.frame * CFrame.new(0, dy, dz))
	end
	local lit = math.clamp(open * 1.6 - 0.15, 0, 1)
	for i, p in s.eyes do
		p.Material = if lit > 0.05 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = DULL:Lerp(AMBER, lit)
		s.look[i].Brightness = 2.4 * lit
	end
end

local clock = 0
local function step(dt: number)
	clock += dt
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or player:GetAttribute("InFathom") ~= true then
		return
	end
	local a, b = Fathom.toTown(root.Position.X, root.Position.Z)
	local s = set
	if not s then
		if FathomClient.room then
			return
		end
		local d = (a - MOUTH.a) ^ 2 + (b - MOUTH.b) ^ 2
		if d < 300 ^ 2 then
			bar(Fathom.gears(state()))
		elseif bars then
			unbar()
		end
		if FathomClient.busy() or math.abs(root.Position.Y - Fathom.Y) > 14 then
			return
		end
		if Fathom.gears(state()) < #Fathom.GEARS then
			if d < 26 ^ 2 and clock - told > 9 then
				told = clock
				SandKit.toast("Barred, with a lamp for each of Odessa's four gears. Find them all to get in")
			end
		elseif d < MOUTH.r ^ 2 then
			if player:GetAttribute("Driving") == true then
				down()
			elseif clock - told > 6 then
				told = clock
				SandKit.toast("It's a long way across down there. Bring your car 🚗")
			end
		end
		return
	end
	s.t += dt
	-- The lure swings a little; the lever goes over.
	local L = Sleeper.LURE
	SandKit.shift(s.lure, CFrame.new(at(L.a + math.sin(s.t * 0.7) * 0.8, Y + L.y + math.sin(s.t * 0.9) * 0.4, L.b)))
	if s.pulled then
		local was = s.pulled :: number
		s.pulled = was + dt
		local k = math.clamp((was + dt) / 0.7, 0, 1)
		local S = Sleeper.SWITCH
		SandKit.shift(s.lever, CFrame.new(at(S.a, Y + 6.8, S.b)) * CFrame.Angles(0, PI / 2, 0) * CFrame.Angles(-1.05 * k * k * (3 - 2 * k), 0, 0))
		-- (And now it's wide awake; but there's a gate to go through.)
		gaze(s, math.min(1, math.max(s.open, 0) + dt * 0.7))
		return
	end
	if FathomClient.busy() then
		return
	end
	if s.awake then
		-- (Swept back: asleep again by the time they can see.)
		s.awake, s.noise, s.t = false, 0, 0
	end
	local speed = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
	if player:GetAttribute("Driving") == true then
		speed = math.abs(CarDrive.speed())
	end
	local before = s.noise
	s.noise = Sleeper.noise(before, a, b, speed, s.t, dt)
	if Sleeper.lured(a, b) then
		s.noise = 1
	end
	local stir = Sleeper.stir(s.t)
	-- (A groan just before it has a look.)
	if stir > 0 and not s.groaned then
		s.groaned = true
		SandKit.play("rescue-rumble", 0.5, 0.26)
	elseif stir == 0 then
		s.groaned = false
	end
	if s.noise > 0.45 then
		s.beat -= dt
		if s.beat <= 0 then
			s.beat = 1 - 0.55 * s.noise
			SandKit.play("rescue-tick", 0.45, 0.12 + 0.2 * s.noise)
		end
		if before <= 0.45 and s.t - s.warned > 14 then
			s.warned = s.t
			SandKit.toast("Shhh! It's stirring")
		end
	end
	local want = math.max(stir, s.noise * 0.85)
	gaze(s, math.max(s.open, 0) + math.clamp(want - math.max(s.open, 0), -dt * 1.6, dt * 2.6))
	if s.noise >= 1 then
		s.awake = true
		gaze(s, 1)
		SandKit.play("rescue-rumble", 0.7, 0.34)
		FathomClient.lift(rest(FathomClient.breathed()), if Sleeper.lured(a, b) then "That was no stream of bubbles. That was its lure!" else "It woke up! You were swept back to the last bubbles", true)
	end
end

function FathomSleeper.start()
	if not Fathom.OPEN then
		return
	end
	player:GetAttributeChangedSignal("InFathom"):Connect(function()
		if player:GetAttribute("InFathom") ~= true then
			unbar()
			if set then
				leave()
			end
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return FathomSleeper
