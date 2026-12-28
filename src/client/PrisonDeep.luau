--!strict
-- The hidden places under Blackgull on this player's client (shared/PrisonDeep draws them, shared/Prison
-- has the rules): the gap between the walls, the Lockdown corridor, the foghorn's stairs and Vane's
-- garage. Each is built as you go in behind a fade and cleared once you've left it. And, up on the
-- island, the doors to them: the press line, the control room's door, the coal store, the foghorn, and
-- the warden's portrait, whose eyes follow you. client/Prison builds, steps and clears it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Prison = require(Shared:WaitForChild("Prison")) :: any
local Rooms = require(Shared:WaitForChild("PrisonRooms")) :: any
local Places = require(Shared:WaitForChild("PrisonPlaces")) :: any
local Insides = require(Shared:WaitForChild("PrisonInsides")) :: any
local Deep = require(Shared:WaitForChild("PrisonDeep")) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Client = {}

local player = Players.LocalPlayer
local DARK = "#0d0f16"
local RED = Color3.fromHex("#ff5a4a")

local ask: (string, string?) -> () = function() end
local state: () -> any = function() end
local begin: () -> () = function() end -- a room begun: its name comes up (client/Prison's)

local room: string? = nil
local model: Model? = nil
local frame = CFrame.identity
local gone = 0 -- how long they've been out of the room it's built for

-- How the light is in each.
Client.LOOKS = {
	walls = { ambient = "#5b5148", fog = "#1c1713" },
	lockdown = { ambient = "#6b7074", fog = "#20262b" },
	horn = { ambient = "#8a8272", fog = "#2a2620" },
	garage = { ambient = "#7a7064", fog = "#221d18" },
} :: { [string]: any }
for id, l in Client.LOOKS do
	-- (Vane's car is white: under the garage's lamps it glared, its lines lost, Studio 2026-12-28.)
	local soft = id == "garage"
	Client.LOOKS[id] = {
		ambient = Color3.fromHex(l.ambient),
		brightness = 0,
		exposure = if soft then -0.1 else 0.05,
		bloom = if soft then 0.1 else 0.3,
		threshold = if soft then 2.4 else 1.4,
		saturation = 0.04,
		contrast = 0.08,
		fog = Color3.fromHex(l.fog),
		fogStart = 160,
		fogEnd = 620,
	}
end
function Client.room(): string?
	return room
end

local function popup(): any
	local folder = script.Parent:FindFirstChild("Popups")
	local card = folder and folder:FindFirstChild("PrisonCards")
	return if card then (require(card :: any) :: any) else nil
end
local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function spot(m: Instance, name: string, q: any, up: number, action: string, object: string, reach: number?, hold: number?): ProximityPrompt
	local p = (frame * CFrame.new(q.u, q.y + up, q.v)).Position
	return SandKit.prompt(SandKit.anchor(m, name, p.X, p.Y, p.Z), action, object, reach or 10, hold)
end

-- ---- In and out -----------------------------------------------------------------------------------------------

local builders: { [string]: (Model) -> () } = {}
-- Between the walls the camera sees through the ledges, ladders and ceilings in its way, rather than
-- squeezing up against the player under each one (Studio 2026-12-28). A script may not change the
-- player's own camera setting (it's an error, and it left the next room empty), so what's solid there
-- is an unseen copy, which the camera passes, and what's seen fades while it's in the way.
type Veil = { part: BasePart, half: Vector3, k: number }
local veils: { Veil } = {}
local VEIL = 0.82 -- how faded it goes
local VEILS = { GapSlab = true, HoleBeam = true, LadderSide = true, LadderRung = true, Ledge = true, LedgeStep = true, LedgePipe = true, PipeFlange = true, Joist = true, Rubble = true, CampBlanket = true, CampPillow = true, CampCandle = true, CampFlame = true, GapBulb = true, BulbBase = true, BulbCable = true }
local function veil(m: Model, list: { any })
	for _, b in list do
		local part = b.part :: BasePart
		if VEILS[part.Name] and part.Transparency < 1 then
			if part.CanCollide then
				local solid = part:Clone()
				solid.Name = "Solid"
				solid.Transparency = 1
				solid.Parent = m
				part.CanCollide = false
			end
			table.insert(veils, { part = part, half = part.Size / 2, k = 0 })
		end
	end
end
local function stepVeils(dt: number)
	local cam = workspace.CurrentCamera
	local _, root = SandKit.body()
	if not cam or not root then
		return
	end
	local eye, head = cam.CFrame.Position, root.Position + Vector3.new(0, 1.5, 0)
	for i = #veils, 1, -1 do
		local v = veils[i]
		if not v.part.Parent then
			table.remove(veils, i)
			continue
		end
		local a, b = v.part.CFrame:PointToObjectSpace(eye), v.part.CFrame:PointToObjectSpace(head)
		local to = if Deep.between(v.half, a, b, 0.6) then VEIL else 0
		if v.k ~= to then
			-- (Out in a sixth of a second, and back.)
			v.k = if to > v.k then math.min(to, v.k + dt * 5) else math.max(to, v.k - dt * 5)
			v.part.LocalTransparencyModifier = v.k
		end
	end
end
local function drop()
	if model then
		model:Destroy()
	end
	model, room, gone = nil, nil, 0
	veils = {}
	Client.stopRun()
end
local function build(id: string)
	drop()
	local R = Deep.ROOMS[id]
	frame = CFrame.new(R.x, R.y, R.z)
	room = id
	local m = Instance.new("Model")
	m.Name = "PrisonDeep"
	m.Parent = workspace
	model = m
	builders[id](m)
end
-- Into a room, at `at` or where its way in is.
local function enter(id: string, at: any?, words: string?)
	local q = at or Deep.IN[id]
	local w = Deep.at(id, q.u, q.y + 0.2, q.v)
	SandKit.move({ x = w.x, y = w.y, z = w.z, yaw = q.yaw or math.pi }, {
		colour = DARK,
		words = words,
		ensure = function()
			if room ~= id then
				build(id)
			end
		end,
		after = begin,
	})
end
Client.enter = enter
-- And back up onto the island: (u, v) of its frame, y the world's.
local function leave(u: number, y: number, v: number, yaw: number, words: string?)
	local x, z = Gull.fromIsland(u, v)
	SandKit.move({ x = x, y = y + 0.2, z = z, yaw = yaw }, { colour = DARK, words = words, after = drop })
end
-- Back to somewhere in the room they're in.
local function back(q: any, words: string)
	local id = room
	if id and not SandKit.moving then
		SandKit.sfx("error")
		local w = Deep.at(id, q.u, q.y + 0.2, q.v)
		SandKit.move({ x = w.x, y = w.y, z = w.z, yaw = q.yaw or math.pi }, { colour = DARK, fade = 0.2, words = words })
	end
end

-- ---- Between the walls ------------------------------------------------------------------------------------------

local bulbs: { any } = {}
local bulbLit = 1
local plugs: { [number]: { left: number, list: { any }, prompt: ProximityPrompt? } } = {}
local dug: { [number]: number } = {} -- swings still to go, kept while they're in the game

local function crumble(at: Vector3)
	local a = SandKit.anchor(workspace, "RubbleDust", at.X, at.Y, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#b9a48e"))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(1.6, 4)
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Rate = 0
	e.Speed = NumberRange.new(2, 6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -10, 0)
	e.Parent = a
	e:Emit(10)
	task.delay(1.4, function()
		a:Destroy()
	end)
end
local function heard(i: number)
	-- (Hargreave on the other side: back down to the foot of this climb. The digging's kept.)
	local C = Deep.CLIMBS[i]
	local u = if i == 1 then Deep.IN.walls.u else Deep.CLIMBS[i - 1].hole + (if C.hole < 0 then -6 else 6)
	back({ u = math.clamp(u, -15, 15), y = (i - 1) * Deep.LIFT, v = 6 }, "Officer Hargreave heard you! Only dig while the foghorn sounds 📢")
end
local function plugAt(i: number): CFrame
	return frame * CFrame.new(Deep.CLIMBS[i].hole, i * Deep.LIFT, Deep.DEEP / 2)
end
local function drawPlug(m: Model, i: number)
	local p = plugs[i]
	for _, b in p.list do
		b.part:Destroy()
	end
	p.list = if p.left > 0 then SandKit.parts(Deep.plug(i, p.left), plugAt(i), m) else {}
	veil(m, p.list)
end
builders.walls = function(m: Model)
	local open = state().done >= 4
	bulbs, plugs = {}, {}
	local built = SandKit.parts(Deep.wallsPieces(), frame, m, 260)
	veil(m, built)
	for _, b in built do
		if b.tag == "bulb" then
			table.insert(bulbs, { part = b.part, light = b.part:FindFirstChildOfClass("PointLight"), full = 0 })
		end
	end
	for _, b in bulbs do
		b.full = if b.light then b.light.Brightness else 0
	end
	spot(m, "BackSpot", Deep.IN.walls, 3, "Climb back", "Cell 313", 8).Triggered:Connect(function()
		local C = Rooms.cell(Prison.block(player.UserId).cell)
		leave(C.u, C.y, C.v, if C.out > 0 then math.pi else 0)
	end)
	for i, C in Deep.CLIMBS do
		plugs[i] = { left = if open then 0 else (dug[i] or Prison.DIG.swings), list = {}, prompt = nil }
		drawPlug(m, i)
		if plugs[i].left > 0 then
			local p = spot(m, "DigSpot", { u = C.hole, y = i * Deep.LIFT - 5, v = Deep.DEEP / 2 }, 0, "Dig", "Loose Rubble", 8.5, Prison.DIG.each)
			plugs[i].prompt = p
			p.PromptButtonHoldBegan:Connect(function()
				if SandKit.moving then
					return
				end
				SandKit.play("prison-spoon", 1, 0.5)
				if Prison.heard(workspace:GetServerTimeNow()) then
					heard(i)
				end
			end)
			p.Triggered:Connect(function()
				if SandKit.moving or plugs[i].left <= 0 then
					return
				end
				plugs[i].left -= 1
				dug[i] = plugs[i].left
				drawPlug(m, i)
				crumble(plugAt(i).Position - Vector3.new(0, 2, 0))
				if plugs[i].left == 0 then
					p:Destroy()
					plugs[i].prompt = nil
					SandKit.sfx("rescue.rumble")
					SandKit.toast(if i < #Deep.CLIMBS then "You're through! Keep climbing" else "You're through! There's a grating at the top")
				end
			end)
		end
	end
	local out = spot(m, "GrateSpot", Deep.WALLS_OUT, 3, "Climb out", "Grating", 9)
	out.Triggered:Connect(function()
		if state().done >= 4 then
			Client.surface()
		else
			out.Enabled = false
			ask("walls")
			task.delay(2, function()
				if out.Parent then
					out.Enabled = true
				end
			end)
		end
	end)
	if not open then
		ask("in", "walls")
	end
end
-- Out of the grating, into the Plate Shop.
function Client.surface()
	local G = Insides.GRATE
	leave(G.u, G.y, G.v, math.pi, if state().done == 4 then "The Plate Shop! Vane pressed the car's panels here" else nil)
end
local function stepWalls(now: number)
	-- (The bulbs say when the horn's coming, and burn steady while it sounds.)
	local on, warn = Prison.horn(now)
	local k = if on then 1 elseif warn then (if math.sin(now * 34) > 0 then 1 else 0.15) else 0.6
	if k ~= bulbLit then
		bulbLit = k
		for _, b in bulbs do
			if b.light then
				b.light.Brightness = b.full * k
			end
			b.part.Transparency = (1 - k) * 0.5
		end
	end
end

-- ---- Lockdown ------------------------------------------------------------------------------------------------------

local corridor: any = nil
local gates: { { list: { any }, at: CFrame, k: number, open: boolean } } = {}
local lamps: { any } = {}
local arm: { list: { any }, at: CFrame, k: number }? = nil
local leverPrompt: ProximityPrompt? = nil
local dials: { number } = { 5, 10, 15, 20 }
local times: { number }? = nil
type RunNow = { real: boolean, t: number, passed: number, times: { number }, wait: number }
local run: RunNow? = nil
local hud: any = nil
local red = 0 -- the alarm's lamps

function Client.stopRun()
	run = nil
	if hud then
		hud = nil;
		(require(script.Parent.Vale) :: any).hideTimer()
	end
end
local function gateAt(g: any): CFrame
	return g.at * CFrame.new(0, 14.8 * ease(g.k), 0)
end
local function showDials()
	local pop = popup()
	if pop and not run then
		pop.dials({
			dials = dials,
			times = times,
			practise = function()
				Client.go(false)
			end,
		})
	end
end
-- (What the dials say, for tools/emulate/prisonrun.)
function Client.dialsNow(): any
	return if times then { dials = dials, times = times } else nil
end
-- The lever pulled: a practice run, every gate open, or the real thing.
function Client.go(real: boolean)
	if run or SandKit.moving or room ~= "lockdown" then
		return
	end
	if real then
		for i = 2, #dials do
			if dials[i] <= dials[i - 1] then
				SandKit.sfx("error")
				SandKit.toast(`Gate {i} has to open after gate {i - 1}. Check the dials`)
				return
			end
		end
		local text = {}
		for i, d in dials do
			text[i] = tostring(d)
		end
		ask("lever", table.concat(text, "|"))
	end
	run = { real = real, t = 0, passed = 0, times = {}, wait = 0 }
	local root = SandKit.hud()
	if root then
		local h = (require(script.Parent.Vale) :: any).showTimer(root, if real then "LOCKDOWN" else "PRACTICE RUN", "0.0")
		h.big.Text = "RUN!"
		hud = h
	end
	SandKit.play("rescue-clunk", 0.8, 0.6)
end
local function alarm(words: string)
	Client.stopRun()
	red = 1.6
	back(Deep.IN.lockdown, words)
end
builders.lockdown = function(m: Model)
	local done = state().done >= 6
	corridor = Deep.corridor(player.UserId)
	lamps, gates, red = {}, {}, 0
	for _, b in SandKit.parts(Deep.lockPieces(player.UserId), frame, m, 260) do
		if b.tag == "lamp" then
			table.insert(lamps, { part = b.part, light = b.part:FindFirstChildOfClass("PointLight"), colour = b.part.Color })
		end
	end
	for i, v in corridor.gates do
		local at = frame * CFrame.new(0, 0, v)
		gates[i] = { list = {}, at = at, k = 1, open = true }
		gates[i].list = SandKit.parts(Deep.lockGate(), gateAt(gates[i]), m)
	end
	local L = Deep.LEVER
	local a = { list = {}, at = frame * CFrame.new(L.u, L.y + 3.4, L.v), k = 0 }
	a.list = SandKit.parts(Rooms.lever(), a.at * CFrame.Angles(-0.55, 0, 0), m)
	arm = a
	spot(m, "BackSpot", { u = 0, y = 0, v = -26 }, 3, "Go back", "Control Room", 7).Triggered:Connect(function()
		local D = Insides.LOCK_DOOR
		leave(D.u, D.y, D.v + 5, math.pi)
	end)
	spot(m, "LastSpot", { u = 0, y = 0, v = corridor.finish + 14 }, 4, "Go in", "Vane's Garage", 11).Triggered:Connect(function()
		if state().done >= 6 then
			enter("garage")
		end
	end)
	if done then
		return
	end
	spot(m, "DialSpot", Deep.DIALS, 4.4, "Set the dials", "Gate Timers", 10).Triggered:Connect(showDials)
	local p = spot(m, "LeverSpot", L, 4.6, "Practice run", "Lever", 9)
	p.Triggered:Connect(function()
		Client.go(times ~= nil)
	end)
	leverPrompt = p
end
local function stepLockdown(dt: number, v: number)
	local r = run
	if leverPrompt then
		leverPrompt.Enabled = r == nil and state().done == 5
		leverPrompt.ActionText = if times then "Start the lockdown" else "Practice run"
	end
	local a = arm
	if a then
		local want = if r then 1 else 0
		if a.k ~= want then
			a.k = if want > a.k then math.min(1, a.k + dt / 0.25) else math.max(0, a.k - dt / 0.25)
			SandKit.shift(a.list, a.at * CFrame.Angles((a.k - 0.5) * 1.1, 0, 0))
		end
	end
	for i, g in gates do
		g.open = not r or not r.real or Prison.lockOpen(dials[i], r.t)
		local want = if g.open then 1 else 0
		-- (Never down on somebody's head.)
		if want == 0 and math.abs(v - corridor.gates[i]) < 3 then
			want = g.k
		end
		if g.k ~= want then
			local first = g.k == 0 or g.k == 1
			g.k = if want > g.k then math.min(1, g.k + dt / 0.3) else math.max(0, g.k - dt / 0.45)
			SandKit.shift(g.list, gateAt(g))
			if first and math.abs(v - corridor.gates[i]) < 60 then
				SandKit.play("prison-gate", 1, 0.45)
			end
		end
	end
	if red > 0 then
		red = math.max(0, red - dt)
		for _, l in lamps do
			local c = if red > 0 and math.floor(red * 5) % 2 == 0 then RED else l.colour
			l.part.Color = c
			if l.light then
				l.light.Color = c
			end
		end
	end
	if not r then
		return
	end
	r.t += dt
	if hud then
		Ui.setText(hud.time, string.format("%.1f", r.t))
		hud.big.Visible = r.t < 1
		hud.fill.Size = UDim2.fromScale(math.clamp(v / corridor.finish, 0.04, 1), 1)
	end
	if SandKit.moving then
		return
	end
	local n = r.passed + 1
	if n <= #corridor.gates then
		local at = corridor.gates[n]
		if v > at + 1.6 then
			r.passed = n
			r.times[n] = r.t
			r.wait = 0
			SandKit.play("bell", 1 + n * 0.08, 0.25)
			if r.real and n == #corridor.gates then
				SandKit.toast("Keep running! Straight through the last door")
			end
		elseif r.real then
			if r.t > dials[n] + Prison.LOCK.window + 0.4 and v < at then
				alarm(`Gate {n} shut before you got there. Set it a little later`)
				return
			end
			r.wait = if v > at - 9 and r.t < dials[n] then r.wait + dt else 0
			if r.wait > Prison.LOCK_WAIT then
				alarm(`You waited too long at gate {n} and the alarm heard you. Set it sooner`)
				return
			end
		elseif r.t > 60 then
			Client.stopRun()
			SandKit.toast("Pull the lever to start your practice run again")
			return
		end
	end
	if r.passed == #corridor.gates then
		if not r.real then
			times = r.times
			Client.stopRun()
			-- (Back to the dials with their own times on them.)
			local D = Deep.DIALS
			local w = Deep.at("lockdown", D.u, 0.2, D.v - 5)
			SandKit.move({ x = w.x, y = w.y, z = w.z, yaw = math.pi }, { colour = DARK, after = showDials })
		elseif v > corridor.finish then
			Client.stopRun()
			ask("lockdown")
		elseif r.t > dials[#dials] + Prison.LOCK.window + 7 then
			alarm("You stopped before the last door and the alarm caught you. Keep running")
		end
	end
end

-- ---- Vane's garage ---------------------------------------------------------------------------------------------------

local parts: { [string]: { list: { any }, at: CFrame, prompt: ProximityPrompt?, on: boolean } } = {}
local chassis: { any } = {}
local car: Model? = nil
local wheelPrompt: ProximityPrompt? = nil
local sent = false

local function plinth(): CFrame
	return frame * CFrame.new(Deep.CAR.u, Deep.CAR.y, Deep.CAR.v) * CFrame.Angles(0, Deep.CAR.yaw, 0)
end
-- Its two searchlight headlamps, lit: bright glass over the lens and a beam out to the doors. (The
-- lenses are one mesh, part 11 of its model in Catalog: known here by its shape, and each lamp by
-- where tools/rollcars/geo/contraband.ts stands it.)
local LENSES = Vector3.new(7.006, 1.668, 6.29)
local function headlamps(made: Model)
	local lens: BasePart? = nil
	local near = 0.02
	for _, d in made:GetDescendants() do
		if d:IsA("BasePart") and d.Size.Magnitude > 0 then
			local off = (d.Size.Unit - LENSES.Unit).Magnitude
			if off < near then
				lens, near = d, off
			end
		end
	end
	if not lens then
		return
	end
	-- (Its front is -Z: a built car's meshes stand turned half round, Studio 2026-12-28.)
	local size = lens.Size
	for _, s in { -1, 1 } do
		local p = Instance.new("Part")
		p.Name = "HeadlampGlow"
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromHex("#ffc766")
		p.Size = Vector3.new(0.05, size.X * 0.16, size.X * 0.16)
		p.CFrame = lens.CFrame * CFrame.new(s * size.X * 0.4168, -size.Y * 0.1505, -size.Z / 2 - 0.02) * CFrame.Angles(0, math.pi / 2, 0)
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Right
		beam.Color = Color3.fromHex("#ffe2a8")
		beam.Angle, beam.Range, beam.Brightness = 50, 46, 1.4
		beam.Shadows = false
		beam.Parent = p
		p.Parent = made
	end
end
-- The finished car on the platform (its model may still be on its way just after joining).
local function showCar(m: Model)
	task.spawn(function()
		for _ = 1, 40 do
			if model ~= m or car then
				return
			end
			local ok, made = pcall((require(script.Parent.DesertHQ) :: any).build, CFrame.identity, "contraband")
			if ok and made then
				local up = made:GetPivot().Position.Y
				made.Name = "Contraband"
				-- (Its nose to the big doors, as the bare car's was: a built car's pivot faces that way.)
				made:PivotTo(plinth() * CFrame.new(0, up, 0))
				headlamps(made)
				made.Parent = m
				car = made
				for _, b in chassis do
					b.part:Destroy()
				end
				chassis = {}
				for _, p in parts do
					for _, b in p.list do
						b.part:Destroy()
					end
					p.list = {}
				end
				return
			end
			task.wait(1.5)
		end
	end)
end
local function finished()
	local m = model
	if not m or room ~= "garage" then
		return
	end
	local f = SandKit.flash("#fff1c8", 0.3)
	task.delay(0.5, function()
		showCar(m)
		task.wait(0.35)
		SandKit.unflash(f)
		SandKit.play("prison-start", 1, 0.5)
		SandKit.toast("Vane's Contraband is finished! Take the wheel 🚗")
	end)
end
local function fitted(): number
	local n = 0
	for _, p in parts do
		n += if p.on then 1 else 0
	end
	return n
end
local function fit(id: string)
	local p = parts[id]
	if not p or p.on then
		return
	end
	p.on = true
	if p.prompt then
		p.prompt:Destroy()
		p.prompt = nil
	end
	local F = Deep.FITS[id]
	local to = plinth() * CFrame.new(F[1], F[2], F[3]) * CFrame.Angles(0, F[4], 0)
	local from = p.at
	local small = F[5]
	local rests, sizes = {}, {}
	for i, b in p.list do
		rests[i], sizes[i] = b.rest, b.part.Size
	end
	local goes = if id == "panels" then Deep.PANELS else nil
	SandKit.play("step", 1.2, 0.4)
	local v = Instance.new("NumberValue")
	v.Changed:Connect(function(k: number)
		-- (Over in an arc, shrinking to the size it is on the car.)
		local s = 1 + (small - 1) * k
		for i, b in p.list do
			local q = goes and goes[i]
			b.rest = if q then rests[i]:Lerp(CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0, q[4], 0) * CFrame.Angles(q[5], 0, 0), k) else CFrame.new(rests[i].Position * s) * rests[i].Rotation
			b.part.Size = sizes[i] * s
		end
		SandKit.shift(p.list, from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 7, 0))
	end)
	local t = TweenService:Create(v, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = 1 })
	t.Completed:Connect(function()
		v:Destroy()
		SandKit.play("prison-ratchet", 1, 0.5)
		local n = fitted()
		if n < #Prison.STAGES then
			SandKit.toast(`{n} of {#Prison.STAGES} parts on 🔧`)
		elseif not sent then
			sent = true
			local m = model
			task.spawn(function()
				-- (Asked again till it's answered: with all six on there's nothing left here to press.)
				while model == m and room == "garage" and not state().car do
					ask("car")
					task.wait(3)
				end
				sent = false
			end)
		end
	end)
	t:Play()
end
builders.garage = function(m: Model)
	parts, chassis, car, sent = {}, {}, nil, false
	SandKit.parts(Deep.garagePieces(), frame, m, 260)
	spot(m, "LadderSpot", { u = -30, y = 0, v = -1 }, 4, "Climb up", "Coal Store", 9).Triggered:Connect(function()
		local C = Places.COAL
		leave(C.u, Gull.TOP, C.v + 26, math.pi)
	end)
	local w = spot(m, "WheelSpot", Deep.CAR, 4, "Take the wheel", "Contraband", 17)
	w.Enabled = state().car
	w.Triggered:Connect(function()
		if SandKit.afoot() and not SandKit.moving then
			w.Enabled = false
			ask("drive")
			task.delay(4, function()
				if w.Parent then
					w.Enabled = true
				end
			end)
		end
	end)
	wheelPrompt = w
	if state().car then
		showCar(m)
		return
	end
	chassis = SandKit.parts(Deep.chassis(), plinth(), m)
	for i, s in Prison.STAGES do
		local q = Deep.STANDS[i]
		local at = frame * CFrame.new(q[1], 3.8, q[2]) * CFrame.Angles(0, if q[1] < 0 then math.pi / 2 else -math.pi / 2, 0)
		parts[s.part] = { list = SandKit.parts(Deep.part(s.part), at, m), at = at, prompt = nil, on = false }
		local p = spot(m, "PartSpot", { u = q[1] * 0.9, y = 0, v = q[2] }, 4.6, "Bolt it on", s.partName, 10, 0.4)
		p.Triggered:Connect(function()
			fit(s.part)
		end)
		parts[s.part].prompt = p
	end
end

-- ---- The foghorn's stairs ----------------------------------------------------------------------------------------------

builders.horn = function(m: Model)
	SandKit.parts(Deep.hornPieces(), frame, m, 260)
	spot(m, "FootSpot", Deep.HORN_DOOR, 3, "Go out", "Foghorn", 8).Triggered:Connect(function()
		local D = Places.FOGDOOR
		leave(D.u, D.y, D.v, math.pi)
	end)
	spot(m, "DeckSpot", { u = Deep.HORN_OUT.u * 1.3, y = Deep.HORN_OUT.y, v = Deep.HORN_OUT.v * 1.3 }, 3, "Step out", "Foghorn Deck", 7).Triggered:Connect(function()
		local D = Places.FOGDECK
		leave(D.u, D.y, D.v, math.pi, "You can see the whole island from up here")
	end)
end

-- ---- Up on the island ----------------------------------------------------------------------------------------------------

local top: Model? = nil
local prompts: { { p: ProximityPrompt, on: (any) -> boolean } } = {}
local eyes: { { part: Part, at: Vector3 } } = {}
function Client.build(parent: Instance, api: any)
	ask, state, begin = api.ask, api.state, api.begin
	local m = Instance.new("Model")
	m.Name = "PrisonDoors"
	m.Parent = parent
	top, prompts, eyes = m, {}, {}
	local function door(name: string, u: number, y: number, v: number, action: string, object: string, reach: number, on: (any) -> boolean, go: () -> ())
		local x, z = Gull.fromIsland(u, v)
		local p = SandKit.prompt(SandKit.anchor(m, name, x, y, z), action, object, reach)
		p.Triggered:Connect(function()
			if SandKit.afoot() and not SandKit.moving then
				go()
			end
		end)
		table.insert(prompts, { p = p, on = on })
	end
	local function always(): boolean
		return true
	end
	local L = Insides.LINE
	door("LineSpot", L.u, L.y + 4, L.v, "Use the press line", "Plate Shop", 11, function(s)
		return s.done == 4
	end, function()
		local pop = popup()
		if pop then
			pop.press(Client.made, ask)
		end
	end)
	local D = Insides.LOCK_DOOR
	door("LockSpot", D.u, D.y + 4, D.v + 2, "Go in", "Lockdown", 9, always, function()
		if state().done >= 5 then
			enter("lockdown")
		else
			SandKit.sfx("error")
			SandKit.toast("It's locked. Vane's car needs its panels first")
		end
	end)
	local C = Places.COAL
	door("CoalSpot", C.u, Gull.TOP + 4, C.v + 22.4, "Climb down", "Vane's Garage", 11, function(s)
		return s.done >= 6
	end, function()
		enter("garage", { u = -30, y = 0, v = 4 })
	end)
	local F, K = Places.FOGDOOR, Places.FOGDECK
	door("FogSpot", F.u, F.y + 3, F.v - 2, "Go in", "Foghorn", 9, always, function()
		enter("horn")
	end)
	door("DeckSpot", K.u, K.y + 3, K.v - 2.4, "Go in", "Foghorn", 8, always, function()
		enter("horn", { u = Deep.HORN_OUT.u * 1.1, y = Deep.HORN_TOP, v = Deep.HORN_OUT.v * 1.1, yaw = 0 })
	end)
	-- The first warden's eyes.
	local P = Insides.PORTRAIT
	for _, s in { -1, 1 } do
		local x, z = Gull.fromIsland(P.u - 0.14, P.v + s * 0.55)
		local e = Instance.new("Part")
		e.Name = "PortraitPupil"
		e.Shape = Enum.PartType.Ball
		e.Anchored = true
		e.CanCollide, e.CanTouch, e.CanQuery, e.CastShadow = false, false, false, false
		e.Size = Vector3.new(0.26, 0.26, 0.26)
		e.Color = Color3.fromHex("#17130f")
		e.Material = Enum.Material.SmoothPlastic
		e.CFrame = CFrame.new(x, P.y + 1.2, z)
		e.Parent = m
		table.insert(eyes, { part = e, at = e.CFrame.Position })
	end
end
function Client.clear()
	if top then
		top:Destroy()
	end
	top, prompts, eyes = nil, {}, {}
end
Client.made = 0 -- how many of Vane's panels they've pressed (kept by the server till they leave the game)

-- The server's answer.
function Client.answer(action: string, arg: string, result: string)
	if action == "walls" and result == "open" then
		Client.surface()
	elseif action == "plate" then
		if result == "made" then
			Client.made = math.min(Client.made + 1, #Prison.PANELS - 1)
		end
		local pop = popup()
		if pop then
			pop.pressed(result)
		end
	elseif action == "lockdown" then
		if result == "open" then
			SandKit.sfx("unlock")
			SandKit.toast("All four gates! Vane's garage is through the last door")
		else
			alarm("The alarm caught you. Run it once more without stopping")
		end
	elseif action == "car" and result == "open" then
		finished()
	end
end

-- p: where they are. (Every frame, on the island or under it.)
function Client.step(dt: number, now: number, p: Vector3)
	local s = state()
	for _, q in prompts do
		local on = q.on(s)
		if q.p.Enabled ~= on then
			q.p.Enabled = on
		end
	end
	if eyes[1] and (eyes[1].at - p).Magnitude < 60 then
		for _, e in eyes do
			local d = p + Vector3.new(0, 1.5, 0) - e.at
			e.part.CFrame = CFrame.new(e.at + Vector3.new(0, math.clamp(d.Y * 0.02, -0.1, 0.1), math.clamp(d.Z * 0.016, -0.17, 0.17)))
		end
	end
	local id = room
	if not id then
		return
	end
	if Deep.where(p.X, p.Y, p.Z) ~= id then
		gone += dt
		if gone > 1.5 and not SandKit.moving then
			drop()
		end
		return
	end
	gone = 0
	local R = Deep.ROOMS[id]
	if id == "walls" then
		stepWalls(now)
		stepVeils(dt)
	elseif id == "lockdown" then
		stepLockdown(dt, p.Z - R.z)
	elseif id == "garage" and wheelPrompt and not sent then
		if wheelPrompt.Enabled and not s.car then
			wheelPrompt.Enabled = false
		elseif not wheelPrompt.Enabled and s.car and car then
			wheelPrompt.Enabled = true
		end
	end
end
Client.drop = drop

return Client
