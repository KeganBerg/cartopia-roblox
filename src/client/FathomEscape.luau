--!strict
-- The end of Fathom on this player's client (shared/FathomEscape, FathomExit): the Sea Gate rolling
-- aside, the Maelstrom on her stand in Town Square, the drive up the old tunnel with the sea coming
-- after them, its flood doors, and out on Mango Key's beach; and from then on the same tunnel as a
-- dry road, both ways, from a mouth in the dunes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Escape = require(Shared:WaitForChild("FathomEscape")) :: any
local Exit = require(Shared:WaitForChild("FathomExit")) :: any
local Places = require(Shared:WaitForChild("FathomPlaces")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local CarDetail = require(script.Parent:WaitForChild("CarDetail")) :: any
local Cards = require(script.Parent:WaitForChild("Popups"):WaitForChild("FathomCards")) :: any
local FathomClient = require(script.Parent:WaitForChild("Fathom")) :: any
local PlaceBanner = require(script.Parent:WaitForChild("PlaceBanner")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any

local FathomEscape = {}
local player = Players.LocalPlayer
local PI = math.pi
local ROLL = 4.2 -- seconds the Sea Gate takes to roll aside
local AHEAD, BEHIND = 430, 190 -- how much of the tunnel's up at once
local LOOK = { ambient = "#8f9aa0", exposure = 0.05, fog = "#0d1a20", from = 60, to = 420 }
local CALM = { ambient = "#c9c4b4", exposure = 0.05, fog = "#26343a", from = 90, to = 520 }
local MEDIUM = { top = Escape.TOP, accel = Escape.ACCEL }

local function state(): any
	return Fathom.decode(player:GetAttribute("FathomState"))
end
local function driving(): boolean
	return player:GetAttribute("Driving") == true
end
local function rootOf(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function at(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end

-- ---- In the town: the gate and the stand ------------------------------------------------------------

type Town = {
	folder: Folder,
	door: { any },
	roll: number, -- 0 shut to 1 aside
	sheet: { any }?,
	car: any,
	prompt: ProximityPrompt?,
	rise: number,
	gears: { any },
}
local townSet: Town? = nil
local clock = 0
local told = -10

local DOOR = CFrame.new(at(Fathom.GATE.a, Places.GATE_Y, Fathom.GATE.b)) * CFrame.Angles(0, PI / 2, 0)
-- The door `k` of the way aside: it rolls along behind the wall.
local function doorAt(k: number): CFrame
	local e = k * k * (3 - 2 * k)
	local away = 40 * e
	return DOOR * CFrame.new(away, 0, 3.4 * math.min(1, e * 6)) * CFrame.Angles(0, 0, -away / Places.GATE_R)
end

local function buildTown()
	local f = Instance.new("Folder")
	f.Name = "FathomGate"
	f.Parent = workspace
	local s = state()
	local roll = if s.open then 1 else 0
	local t: Town = { folder = f, door = SandKit.parts(Places.gateDoor(), DOOR, f), roll = -1, sheet = nil, car = nil, prompt = nil, rise = 0, gears = {} }
	-- (The dark of the tunnel behind it.)
	local dark = Instance.new("Part")
	dark.Name = "GateDark"
	dark.Anchored = true
	dark.CanTouch, dark.CastShadow = false, false
	dark.Material = Enum.Material.SmoothPlastic
	dark.Color = Color3.fromHex("#05090b")
	dark.Size = Vector3.new(1, 42, 46)
	dark.CFrame = CFrame.new(at(Fathom.GATE.a + 24, 16, Fathom.GATE.b))
	dark.Parent = f
	townSet = t
	t.roll = roll
	SandKit.shift(t.door, doorAt(roll))
	if not s.won and not s.open then
		t.sheet = SandKit.parts(Places.sheet(), CFrame.new(at(0, 0, 0)), f)
	end
end
-- The Maelstrom, uncovered, turning slowly on her stand till she's taken.
local function uncover(t: Town)
	if t.sheet then
		for _, b in t.sheet do
			b.part:Destroy()
		end
		t.sheet = nil
	end
	local model, detail = WorldLife.trafficCar(Fathom.CAR.model, nil)
	if model then
		model:PivotTo(CFrame.new(at(0, 2.1, 0)))
		model.Parent = t.folder
		t.car = { model = model, detail = detail }
	end
	local p = at(0, 5, 0)
	local spot = SandKit.anchor(t.folder, "MaelstromSpot", p.X, p.Y, p.Z)
	SandKit.sparkle(spot, "#8ff4ff", 14)
	SandKit.glow(spot, "#7ff0ff", 40, 1.6)
	local prompt = SandKit.prompt(spot, "Drive", "The Maelstrom", 22)
	prompt.Triggered:Connect(function()
		FathomClient.done("maelstrom")
	end)
	t.prompt = prompt
end
local function dropTown()
	if townSet then
		townSet.folder:Destroy()
		townSet = nil
	end
end

-- ---- The drive up -------------------------------------------------------------------------------------

type Door = { parts: { any }, s: number, down: number }
type Run = {
	folder: Folder,
	calm: boolean,
	s: number,
	u: number,
	bays: { [number]: Model },
	doors: { Door },
	wave: number,
	hold: number,
	surge: { any },
	wash: { any },
	ends: { { any } }, -- the dark past the last length built, ahead and behind
	stage: number,
	card: any,
	rumbled: number,
	jets: { any },
	over: boolean,
	mist: ParticleEmitter?,
}
local run: Run? = nil

local function frame(s: number, u: number?): CFrame
	local a, y, b, yaw = Escape.beside(s, u or 0)
	return CFrame.new(at(a, y, b)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(Escape.PITCH, 0, 0)
end

local function leave()
	local r = run
	run = nil
	FathomClient.room = nil
	if r then
		if r.card then
			r.card.gone()
		end
		r.folder:Destroy()
	end
end

-- The lengths of tunnel round s, put up and taken down as they go.
local function lay(r: Run, all: boolean?)
	local made = 0
	for i = 0, Escape.COUNT - 1 do
		local s = (i + 0.5) * Escape.STEP
		local wanted = s > r.s - BEHIND and s < r.s + AHEAD
		local had = r.bays[i]
		if wanted and not had then
			if made < 2 or all then
				made += 1
				local m = Instance.new("Model")
				m.Name = "Bay"
				SandKit.parts(Escape.bay(i, r.calm), frame(s), m)
				if not r.calm then
					for _, q in Escape.BLOCKS do
						if math.floor(q.s / Escape.STEP) == i then
							SandKit.parts(Escape.block(q), frame(q.s), m)
						end
					end
				end
				m.Parent = r.folder
				r.bays[i] = m
			end
		elseif had and not wanted then
			had:Destroy()
			r.bays[i] = nil
		end
	end
	-- (Never open sky out of the end of it: the dark stands at the last length up each way.)
	local here = math.clamp(math.floor(r.s / Escape.STEP), 0, Escape.COUNT - 1)
	for n, dark in r.ends do
		local way = if n == 1 then 1 else -1
		local i = here
		while r.bays[i + way] do
			i += way
		end
		local last = i + way < 0 or i + way >= Escape.COUNT
		SandKit.shift(dark, if last then CFrame.new(0, -5000, 0) else frame((i + 0.5 + way * 0.5) * Escape.STEP))
	end
end

local function home(s: number): any
	local a, y, b, yaw = Escape.at(s)
	return { a = a, y = y, b = b, yaw = yaw, room = true }
end

local function build(calm: boolean): any
	dropTown()
	local f = Instance.new("Folder")
	f.Name = "FathomEscape"
	f.Parent = workspace
	local s = if calm then Escape.CALM else Escape.START
	local r: Run = { folder = f, calm = calm, s = s, u = 0, bays = {}, doors = {}, wave = s - Escape.HEAD, hold = 0, surge = {}, wash = {}, ends = {}, stage = 1, card = nil, rumbled = 0, jets = {}, over = false, mist = nil }
	run = r
	for n, d in Escape.DOORS do
		SandKit.parts(Escape.frame(n, false), frame(d), f)
		if not calm then
			table.insert(r.doors, { parts = SandKit.parts(Escape.door(), frame(d) * CFrame.new(0, 16.4, 0), f), s = d, down = 0 })
		end
	end
	SandKit.parts(Escape.frame(#Escape.DOORS + 1, true), frame(Escape.OUT), f)
	SandKit.parts(Escape.mouth(), frame(Escape.LENGTH), f)
	SandKit.parts(Escape.back(), frame((if calm then Escape.CALM else Escape.START) - 22), f)
	for _ = 1, 2 do
		table.insert(r.ends, SandKit.parts(Escape.dark(calm), CFrame.new(0, -5000, 0), f))
	end
	if not calm then
		r.surge = SandKit.parts(Escape.surge(), frame(r.wave), f)
		r.wash = SandKit.parts(Escape.wash(), frame(r.wave), f)
		-- (Spray off its front.)
		local a = SandKit.anchor(f, "Spray", 0, -5000, 0)
		a.Size = Vector3.new(22, 10, 1)
		local e = FathomClient.bubbles(a, 60, 40, 40)
		e.Lifetime = NumberRange.new(0.5, 1)
		r.mist = e
	end
	lay(r, true)
	FathomClient.room = {
		dry = true,
		medium = MEDIUM,
		vent = function(): any
			return nil
		end,
		rest = function(): any
			return home(if calm then Escape.CALM else Escape.from(r.stage))
		end,
		look = if calm then CALM else LOOK,
		low = Escape.Y - 60,
		leave = leave,
	}
	return home(s)
end

local function go(calm: boolean)
	local yes = FathomClient.lift({ a = 0, b = 0, yaw = 0 }, nil, false, function(): any
		return build(calm)
	end)
	if yes and not calm then
		-- (Said while they're still at the gate, where the server looks for them.)
		FathomClient.done("run")
		task.delay(1.5, function()
			PlaceBanner.show("Outrun the sea", "Up the tunnel to Mango Key", "🌊", true)
			SandKit.sfx("rescue.rumble")
		end)
	end
end

-- The wave where it is now, its wall kept off the camera.
local function drawWave(r: Run)
	local cam = workspace.CurrentCamera
	local camS = r.s - 30
	if cam then
		local a, b = Fathom.toTown(cam.CFrame.Position.X, cam.CFrame.Position.Z)
		camS = (Escape.where(a, b, r.s))
	end
	local w = frame(Escape.wall(r.wave, r.s, camS))
	SandKit.shift(r.surge, w * CFrame.new(0, math.sin(clock * 5) * 0.35, 0))
	SandKit.shift(r.wash, frame(r.wave))
	if r.mist then
		(r.mist.Parent :: BasePart).CFrame = w * CFrame.new(0, 8, -2)
	end
end

-- Caught: put back past the last flood door they made it through, the wave held back behind it.
local function caught(r: Run)
	local s = Escape.from(r.stage)
	r.hold = 1.6
	SandKit.play("arcade-splash", 0.7, 0.4)
	FathomClient.lift(home(s), if r.stage == 1 then "The sea caught you! From the gate again" else `The sea caught you! From flood door {r.stage - 1} again`, true, function(): any
		r.s, r.wave = s, s - Escape.HEAD
		for n, d in r.doors do
			d.down = if n < r.stage then 1 else 0
			SandKit.shift(d.parts, frame(d.s) * CFrame.new(0, 16.4 * (1 - d.down), 0))
		end
		lay(r, true)
		drawWave(r)
		return home(s)
	end)
end

local function stepRun(r: Run, dt: number, root: BasePart)
	local a, b = Fathom.toTown(root.Position.X, root.Position.Z)
	if FathomClient.busy() then
		return
	end
	r.s, r.u = Escape.where(a, b, r.s)
	lay(r)
	if r.s > Escape.OUT and not r.over then
		r.over = true
		FathomClient.cross(if r.calm then "across" else "escaped", false, function(ride: number): CFrame
			local x, z = Exit.toWorld(Exit.OUT.u, Exit.OUT.v)
			return CFrame.new(x, Exit.Y + ride, z) * CFrame.Angles(0, Exit.YAW, 0)
		end, function(ok: boolean)
			if not ok then
				r.over = false
			end
		end)
		return
	elseif r.calm then
		return
	end
	r.stage = math.max(r.stage, Escape.stretch(r.s))
	-- The doors come down behind them, and hold it a moment.
	for n, d in r.doors do
		if r.stage > n and d.down < 1 then
			if d.down == 0 then
				SandKit.play("rescue-clunk", 0.6, 0.4)
				SandKit.toast(`Flood door {n} is down behind you!`)
			end
			d.down = math.min(1, d.down + dt * 1.6)
			SandKit.shift(d.parts, frame(d.s) * CFrame.new(0, 16.4 * (1 - d.down * d.down), 0))
			if d.down >= 1 then
				SandKit.play("rescue-clunk", 0.45, 0.5)
			end
		end
	end
	if r.hold > 0 then
		r.hold -= dt
	else
		local before = r.wave
		r.wave = Escape.wave(r.wave, r.s, dt)
		for _, d in r.doors do
			if before < d.s and r.wave >= d.s - 2 and before < d.s - 2 then
				r.hold = Escape.HOLD
				r.wave = d.s - 2
			end
		end
	end
	drawWave(r)
	local gap = r.s - r.wave
	if not r.card then
		local gui = SandKit.hud()
		r.card = gui and Cards.gauge(gui, "WAVE")
	end
	if r.card then
		-- (How far behind, as a tank that runs dry when it's on them.)
		r.card.set(math.clamp(gap / 2.4, 0, Fathom.TANK), false, clock)
	end
	if clock - r.rumbled > 1.9 then
		r.rumbled = clock
		CarDrive.shake(0.1 + 0.3 * math.clamp(1 - gap / 150, 0, 1))
		SandKit.play("rescue-rumble", 0.75, 0.1 + 0.22 * math.clamp(1 - gap / 170, 0, 1))
	end
	local push = Escape.push(r.s, r.u)
	if push ~= 0 then
		local _, _, _, yaw = Escape.at(r.s)
		CarDrive.nudge(math.cos(yaw) * push * dt, -math.sin(yaw) * push * dt)
	end
	if gap < 5 then
		caught(r)
	end
end

-- ---- On Mango Key -------------------------------------------------------------------------------------

local EXIT_FRAME = CFrame.new(Vector3.new((Exit.toWorld(0, 0)), Exit.Y, (select(2, Exit.toWorld(0, 0))))) * CFrame.Angles(0, Exit.YAW, 0)
local mouth: { folder: Folder, slats: { any }, lift: number, drawn: number }? = nil
local function onKey(dt: number, p: Vector3)
	local far = (p - EXIT_FRAME.Position).Magnitude
	if far > 460 then
		if mouth and far > 540 then
			mouth.folder:Destroy()
			mouth = nil
		end
		return
	end
	local won = state().won
	if not mouth then
		local f = Instance.new("Folder")
		f.Name = "FathomExit"
		mouth = { folder = f, slats = SandKit.parts(Exit.shutter(), EXIT_FRAME, f), lift = if won then 1 else 0, drawn = 0 }
		f.Parent = workspace
	end
	local m = mouth :: any
	if won and m.lift < 1 then
		m.lift = math.min(1, m.lift + dt / 3)
	end
	if m.drawn ~= m.lift then
		m.drawn = m.lift
		local up = m.lift * Exit.LIFT
		SandKit.shift(m.slats, EXIT_FRAME * CFrame.new(0, up, 0))
		for _, b in m.slats do
			local hid = b.rest.Position.Y + up > Exit.HIGH + 0.1
			b.part.Transparency = if hid then 1 else b.t
			b.part.CanCollide = b.solid and not hid and m.lift < 0.95
		end
	end
	if FathomClient.busy() then
		return
	end
	local u, v = Exit.toExit(p.X, p.Z)
	if not won then
		if math.abs(u) < 14 and v > -16 and v < 4 and clock - told > 12 then
			told = clock
			SandKit.toast("Shut from the inside. There must be another way in, over in Velora")
		end
	elseif Exit.inside(p.X, p.Z) then
		if driving() then
			FathomClient.cross("back", true, function(ride: number): CFrame
				local q = at(Fathom.GATE.a - 44, ride, Fathom.GATE.b)
				return CFrame.new(q) * CFrame.Angles(0, PI / 2, 0)
			end)
		elseif clock - told > 6 then
			told = clock
			SandKit.toast("It's a long way down on foot. Bring your car 🚗")
		end
	end
end

-- ---- All of it -----------------------------------------------------------------------------------------

local function stepTown(t: Town, dt: number, p: Vector3)
	local s = state()
	if s.open and not s.won and not t.prompt then
		uncover(t)
		t.rise = 0
	end
	if t.car then
		t.rise = math.min(1, t.rise + dt / 2.5)
		local k = 1 - (1 - t.rise) ^ 3
		local frameNow = CFrame.new(at(0, 2.1 - 5 * (1 - k), 0)) * CFrame.Angles(0, clock * 0.3 % (2 * PI), 0)
		t.car.model:PivotTo(frameNow)
		local cam = workspace.CurrentCamera
		if cam and t.car.detail then
			CarDetail.lod(t.car.detail, (frameNow.Position - cam.CFrame.Position).Magnitude)
		end
	end
	if t.prompt then
		-- (Gone from the stand while she's under them.)
		local out = player:GetAttribute("Rental") == Fathom.CAR.id or s.won
		t.prompt.Enabled = not out
		if t.car then
			t.car.model.Parent = if out then nil else t.folder
		end
	end
	if s.open and t.roll < 1 then
		-- (Rolls aside when there's somebody there to see it.)
		if (p - DOOR.Position).Magnitude < 330 then
			if t.roll == 0 then
				SandKit.play("rescue-rumble", 0.6, 0.35)
			end
			t.roll = math.min(1, t.roll + dt / ROLL)
			SandKit.shift(t.door, doorAt(t.roll))
		end
	end
	local a, b = Fathom.toTown(p.X, p.Z)
	if not FathomClient.busy() and a > Fathom.GATE.a + 8 and math.abs(b) < 20 and t.roll >= 1 then
		if driving() then
			go(s.won)
		elseif clock - told > 6 then
			told = clock
			SandKit.toast("The sea's right behind this gate. You'll want a car 🚗")
		end
	end
end

function FathomEscape.step(dt: number)
	clock += dt
	local root = rootOf()
	if not root then
		return
	end
	local inside = player:GetAttribute("InFathom") == true
	if not inside then
		dropTown()
		if run then
			leave()
		end
		onKey(dt, root.Position)
	elseif run then
		stepRun(run, dt, root)
	elseif FathomClient.room then
		dropTown()
	elseif Fathom.near(root.Position.X, root.Position.Z, 60) then
		if not townSet then
			buildTown()
		end
		stepTown(townSet :: Town, dt, root.Position)
	end
end

function FathomEscape.start()
	if not Fathom.OPEN then
		return
	end
	RunService.Heartbeat:Connect(FathomEscape.step)
end

return FathomEscape
