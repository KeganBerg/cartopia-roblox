--!strict
-- Fathom on this player's client (shared/Fathom, FathomGate; server/Fathom): the toll machine and the
-- shutter in the Seaport's yard, the bubbles in the harbour that lead there, the drive down the old
-- tunnel, and, while they're in the town (InFathom), its light, the floaty driving, the air in the
-- tank, and being set down by the last bubbles when it runs out.
--
-- The town itself is client/Farmland's (shared/FathomTown); what moves in it is client/FathomLife's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Gate = require(Shared:WaitForChild("FathomGate")) :: any
local Glass = require(Shared:WaitForChild("FathomGlass")) :: any
local Harbour = require(Shared:WaitForChild("Harbour")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Cards = require(script.Parent:WaitForChild("Popups"):WaitForChild("FathomCards")) :: any
local CheckpointWarp = require(script.Parent:WaitForChild("CheckpointWarp")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local PlaceBanner = require(script.Parent:WaitForChild("PlaceBanner")) :: any
local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomClient = {}

local player = Players.LocalPlayer
local DARK, SEA = "#05090b", "#0d4d66"
local FADE = 0.25
local TUNNEL = { top = 58, accel = 40 } -- how the old tunnel's driven, out of the water
local DEEP = { top = Fathom.SPEED, accel = Fathom.ACCEL, steady = true } -- (the Trench: DRIFT is the horn there)
local WATER = { top = Fathom.SPEED, accel = Fathom.ACCEL }

local event: RemoteEvent? = nil
local function send(action: string)
	if event then
		event:FireServer(action)
	end
end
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

local moving = false -- behind a fade, on the way somewhere
local ride = 3.4 -- how high their car's middle sits over the road

-- Sets the player (and the car they're in) down at `cf`, held until there's a floor under it.
local function set(cf: CFrame, ensure: (() -> ())?)
	local c = player.Character
	if not c then
		return
	end
	CarDrive.held = true
	local ok, err = pcall(CheckpointWarp.place, c, cf, ensure, 5)
	if not ok then
		warn("Fathom: moving:", err)
	end
	if driving() then
		CarDrive.place(cf)
	end
	CarDrive.held = false
end

-- ---- In the harbour -------------------------------------------------------------------------------

local GATE_AT: Vector3
local GATE_FRAME: CFrame
do
	local x, z = Gate.toWorld(0, 0)
	GATE_AT = Vector3.new(x, Gate.Y, z)
	GATE_FRAME = CFrame.new(GATE_AT) * CFrame.Angles(0, Gate.YAW, 0)
end

type Mouth = { folder: Folder, slats: { any }, lift: number, prompt: ProximityPrompt, bubbles: { ParticleEmitter }, glow: PointLight, drawn: number }
local mouth: Mouth? = nil
local told = 0

local function bubbles(parent: Instance, rate: number, high: number, spread: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Bubbles"
	e.Texture = `rbxassetid://{AuraTextures.bubble.id}`
	e.Color = ColorSequence.new(Color3.fromHex("#dff8ff"))
	e.LightEmission = 0.35
	e.LightInfluence = 0.4
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.15, 0.15), NumberSequenceKeypoint.new(0.85, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(high / 4 * 0.8, high / 4 * 1.2)
	e.Lifetime = NumberRange.new(3, 4.4)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Rotation = NumberRange.new(0, 360)
	e.Rate = rate
	e.Parent = parent
	return e
end
FathomClient.bubbles = bubbles

local function makeMouth()
	local f = Instance.new("Folder")
	f.Name = "FathomMouth"
	local M = Gate.MACHINE
	local at = GATE_FRAME * Vector3.new(M.u, 3.8, M.v - 1.4)
	local anchor = SandKit.anchor(f, "TollSpot", at.X, at.Y, at.Z)
	local prompt = SandKit.prompt(anchor, "Look", "Toll machine", Gate.REACH)
	prompt.Triggered:Connect(function()
		send("toll")
	end)
	local hu, hv = Metro.harbourBlock()
	local list = {}
	local glow: PointLight
	for i, b in Gate.BUBBLES do
		local x, z = Metro.toWorld(hu + b.u, hv + b.v)
		local a = SandKit.anchor(f, "HarbourBubbles", x, Metro.Y - 0.6 + Harbour.WATER + 0.1, z)
		a.Size = Vector3.new(5, 0.4, 5)
		local e = bubbles(a, if Detail.low() then 4 else 8, 5, 24)
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Size = NumberSequence.new(0.5, 1.3)
		table.insert(list, e)
		if i == #Gate.BUBBLES then
			glow = SandKit.glow(a, "#7ff0ff", 46, 0)
		end
	end
	f.Parent = workspace
	local lift = if state().paid then 1 else 0
	mouth = { folder = f, slats = SandKit.parts(Gate.shutter(), GATE_FRAME, f), lift = lift, prompt = prompt, bubbles = list, glow = glow :: any, drawn = -1 }
end

-- The shutter, rolled up to `lift` (0 shut to 1): slats go out of sight as they reach the roller.
local function rollUp(m: Mouth)
	if m.drawn == m.lift then
		return
	end
	m.drawn = m.lift
	local up = m.lift * Gate.LIFT
	SandKit.shift(m.slats, GATE_FRAME * CFrame.new(0, up, 0))
	for _, b in m.slats do
		local hid = b.rest.Position.Y + up > Gate.HIGH + 0.1
		b.part.Transparency = if hid then 1 else b.t
		b.part.CanCollide = b.solid and not hid and m.lift < 0.95
	end
end

local function go()
	moving = true
	local speed = CarDrive.speed()
	local root = rootOf()
	if root then
		ride = math.clamp(root.Position.Y - Gate.Y, 1, 8)
	end
	local f = SandKit.flash(DARK, FADE)
	task.delay(FADE + 0.05, function()
		send("in")
		local t0 = os.clock()
		while player:GetAttribute("InFathom") ~= true and os.clock() - t0 < 4 do
			task.wait()
		end
		if player:GetAttribute("InFathom") == true then
			local x, z = Fathom.toWorld(Fathom.WAY.start, 0)
			set(CFrame.new(x, Fathom.Y + Fathom.WAY.high + ride, z) * CFrame.Angles(0, Fathom.HOME.yaw, 0), FathomClient.makeBounds)
			-- (A breath in the dark, while the tunnel's put up round them.)
			task.wait(0.5)
			CarDrive.setSpeed(math.clamp(speed, 18, TUNNEL.top))
		end
		SandKit.unflash(f)
		moving = false
	end)
end

local function harbour(dt: number, p: Vector3)
	local far = (p - GATE_AT).Magnitude
	if far > 520 then
		if mouth and far > 600 then
			mouth.folder:Destroy()
			mouth = nil
		end
		return
	end
	if not mouth then
		makeMouth()
	end
	local m = mouth :: Mouth
	local s = state()
	if s.paid and m.lift < 1 then
		m.lift = math.min(1, m.lift + dt / 3.2)
	end
	rollUp(m)
	m.prompt.Enabled = not s.paid
	m.prompt.ActionText = if s.token then "Insert token" else "Look"
	m.glow.Brightness = if clock.isNight() then 1.8 else 0
	if not moving and s.paid and m.lift > 0.8 and Gate.inside(p.X, p.Z) then
		if driving() then
			go()
		elseif os.clock() - told > 6 then
			told = os.clock()
			SandKit.toast("It's a long way down on foot. Bring your car 🚗")
		end
	end
end

-- ---- In the town ----------------------------------------------------------------------------------

local there = false
local bounds: Folder? = nil
local shell: { roof: Part, walls: { Part } }? = nil
local gauge: any = nil
local air = Fathom.TANK
local last: string? = nil -- the last stream of bubbles they filled up in (nil: Odessa's Dome)
local wet = false
local dryness = 1
local keptGravity: number? = nil
local welcomed = false

local function town(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end

local function unseen(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

function FathomClient.makeBounds()
	if bounds then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "FathomBounds"
	for _, list in { Fathom.bounds(), Glass.bounds() } do
		for _, q in list do
			local p = unseen("FathomWall", f)
			p.Size = Vector3.new(q.w, q.h, q.d)
			p.CFrame = CFrame.new(town(q.a, q.y, q.b)) * CFrame.Angles(0, 0, -q.tilt)
			p.Transparency = 1
		end
	end
	-- The sea itself: the light on the water far overhead and, past where the blue closes in, blue
	-- all round, so none of the sky shows. It goes where the camera goes.
	local sea = Color3.fromHex(SEA)
	local function sheet(name: string, size: Vector3, colour: Color3): Part
		local p = unseen(name, f)
		p.CanCollide, p.CanQuery = false, false
		p.Material = Enum.Material.Neon
		p.Color = colour
		p.Size = size
		return p
	end
	local walls = {}
	for i = 1, 4 do
		walls[i] = sheet("SeaWall", if i <= 2 then Vector3.new(4, 700, 1804) else Vector3.new(1804, 700, 4), sea)
	end
	shell = { roof = sheet("SeaTop", Vector3.new(1804, 4, 1804), Color3.fromHex(Fathom.SURFACE)), walls = walls }
	f.Parent = workspace
	bounds = f
end

local function follow()
	local s = shell
	local cam = workspace.CurrentCamera
	if not s or not cam then
		return
	end
	local c = cam.CFrame.Position
	local y = Fathom.Y + Fathom.ROOF
	s.roof.CFrame = CFrame.new(c.X, y, c.Z)
	for i, w in s.walls do
		w.CFrame = CFrame.new(c.X + (if i == 1 then 900 elseif i == 2 then -900 else 0), y - 340, c.Z + (if i == 3 then 900 elseif i == 4 then -900 else 0))
	end
end

local lit = -1
local lamplit: any = nil
-- Somewhere under the town with its own bubbles, light and floor (client/FathomTrench): while they're in it.
-- dry: no water in it, driven as `medium` says (client/FathomEscape).
export type Room = { vent: (number, number) -> any, rest: (string?) -> any, look: any, low: number, leave: () -> (), dry: boolean?, medium: any }
FathomClient.room = nil :: Room?
local function light()
	local k = math.floor(dryness * 20 + 0.5) / 20
	-- (Somewhere of its own, the Trench: its own light.)
	local room = FathomClient.room
	local W, D = if room then room.look else Fathom.LOOK, if room then room.look else Fathom.DRY
	if k == lit and lamplit == W then
		return
	end
	lit, lamplit = k, W
	local function mix(a: number, b: number): number
		return a + (b - a) * k
	end
	DayNight.setIndoor({
		ambient = Color3.fromHex(W.ambient):Lerp(Color3.fromHex(D.ambient), k),
		brightness = 0,
		exposure = mix(W.exposure, D.exposure),
		bloom = 0.35,
		threshold = 1.4,
		saturation = 0.08,
		contrast = 0.07,
		fog = Color3.fromHex(W.fog):Lerp(Color3.fromHex(D.fog), k),
		fogStart = mix(W.from, D.from),
		fogEnd = mix(W.to, D.to),
	})
end

local function intoWater(on: boolean)
	wet = on
	local room = FathomClient.room
	CarDrive.medium = if on then WATER elseif room and room.medium then room.medium else TUNNEL
	workspace.Gravity = if on then Fathom.GRAVITY else (keptGravity or 196.2)
	-- (Through the skin of still water at the dome's door: a soft splash.)
	SandKit.play("arcade-splash", if on then 0.8 else 1, 0.35)
end

local function enter()
	there = true
	air, last, dryness, lit = Fathom.TANK, nil, 1, -1
	keptGravity = workspace.Gravity
	wet = false
	CarDrive.medium = TUNNEL
	FathomClient.makeBounds()
	light()
end

local function leave()
	there = false
	CarDrive.medium = nil
	workspace.Gravity = keptGravity or 196.2
	DayNight.setIndoor(nil)
	if gauge then
		gauge.gone()
		gauge = nil
	end
	if bounds then
		bounds:Destroy()
		bounds, shell = nil, nil
	end
end

-- Lifted to `to` (a, b, yaw; y over the roads), tank full, nothing lost. keep: the last bubbles they
-- breathed stay the ones they'd be put back at.
-- into: called behind the fade for somewhere built just then; where to set them down.
function FathomClient.lift(to: any, words: string?, keep: boolean?, into: (() -> any)?): boolean
	if moving or not there then
		return false
	end
	moving = true
	local f = SandKit.flash(SEA, 0.5)
	task.delay(0.55, function()
		if there then
			if into then
				to = into()
			elseif FathomClient.room and not to.room then
				FathomClient.room.leave()
			end
			local room = FathomClient.room
			CarDrive.medium = if room then room.medium or DEEP else WATER
			if room and room.dry then
				wet = false
				workspace.Gravity = keptGravity or 196.2
				if gauge then
					gauge.gone()
					gauge = nil
				end
			end
			dryness = 0
			light()
			set(CFrame.new(town(to.a, (to.y or 0) + (if driving() then ride else 3.2), to.b)) * CFrame.Angles(0, to.yaw, 0))
		end
		air = Fathom.TANK
		if not keep then
			last = nil
		end
		task.wait(0.2)
		SandKit.unflash(f)
		moving = false
		if words and there then
			SandKit.toast(words)
		end
	end)
	return true
end
-- Out of air, or off the edge of something: the last place they breathed.
local function rescue(words: string?)
	local room = FathomClient.room
	FathomClient.lift(if room then room.rest(last) else Fathom.rest(last), words, true)
end
-- The last bubbles they breathed at.
function FathomClient.breathed(): string?
	return last
end
-- Lantern Street: slower, for the fish behind them (nil: as usual).
function FathomClient.hold(top: number?)
	if there and wet then
		CarDrive.medium = if top then { top = top, accel = Fathom.ACCEL } else WATER
	end
end
-- Something done that the server keeps ("lamp.2").
function FathomClient.done(action: string)
	send(action)
end
-- Whether they're behind a fade, on the way somewhere.
function FathomClient.busy(): boolean
	return moving
end
-- Picked a gear up: the server says whether it's theirs, then home with it.
local homeward: any = nil
function FathomClient.take(id: string, home: any)
	homeward = home
	send("gear." .. id)
end

-- Back up the tunnel into the yard.
local function out()
	moving = true
	local f = SandKit.flash(DARK, FADE)
	task.delay(FADE + 0.05, function()
		send("out")
		local t0 = os.clock()
		while player:GetAttribute("InFathom") == true and os.clock() - t0 < 4 do
			task.wait()
		end
		if player:GetAttribute("InFathom") ~= true then
			set(GATE_FRAME * CFrame.new(Gate.OUT.u, if driving() then ride else 3.2, Gate.OUT.v))
		end
		SandKit.unflash(f)
		moving = false
	end)
end

-- By the other ways in and out of the town (client/FathomEscape): behind a fade, `action` asked of
-- the server, and set down at place(how high their car rides) once they're in it, or out of it.
function FathomClient.cross(action: string, into: boolean, place: (number) -> CFrame, after: ((boolean) -> ())?)
	if moving then
		return
	end
	moving = true
	local f = SandKit.flash(if into then DARK else "#fff3d6", FADE)
	task.delay(FADE + 0.05, function()
		send(action)
		local t0 = os.clock()
		while (player:GetAttribute("InFathom") == true) ~= into and os.clock() - t0 < 4 do
			task.wait()
		end
		local ok = (player:GetAttribute("InFathom") == true) == into
		if ok then
			set(place(if driving() then ride else 3.2), if into then FathomClient.makeBounds else nil)
		end
		SandKit.unflash(f)
		moving = false
		if after then
			after(ok)
		end
	end)
end

local function under(dt: number, p: Vector3, look: Vector3)
	local a, b = Fathom.toTown(p.X, p.Z)
	local y = p.Y - Fathom.Y
	follow()
	if moving or not Fathom.near(p.X, p.Z, 60) then
		return
	end
	local room = FathomClient.room
	local dry = if room then room.dry == true else Fathom.dry(a, y, b)
	if dry == wet then
		intoWater(not dry)
	end
	dryness += math.clamp((if dry then 1 else 0) - dryness, -dt * 0.9, dt * 0.9)
	light()
	local vent = if dry then nil elseif room then room.vent(a, b) else Fathom.vent(a, b)
	if vent then
		last = vent.id
	elseif dry then
		last = nil
	end
	air = Fathom.breathe(air, dt, dry, vent ~= nil, driving() and CarDrive.engine().boost)
	if not dry and not gauge then
		local root = SandKit.hud()
		gauge = root and Cards.gauge(root)
	elseif dry and gauge then
		gauge.gone()
		gauge = nil
	end
	if gauge then
		gauge.set(air, vent ~= nil and air < Fathom.TANK, os.clock())
	end
	if not welcomed and a > Fathom.WAY.glass + 30 then
		welcomed = true
		PlaceBanner.show("Fathom", "The town on the sea floor", "🐚", true)
	end
	if air <= 0 then
		rescue("Out of air! You're back at the last bubbles, tank full")
	elseif y < (if room then room.low else -14) and a > Fathom.WAY.foot then
		rescue(nil)
	elseif a < Fathom.WAY.start - 8 and look.X < 0 then
		out()
	end
end

-- How much air's left (seconds), for the challenges.
function FathomClient.air(): number
	return air
end
function FathomClient.spend(seconds: number)
	air = math.max(0.01, air - seconds)
end

function FathomClient.step(dt: number)
	local root = rootOf()
	if not root then
		return
	end
	if there then
		under(dt, root.Position, root.CFrame.LookVector)
	else
		harbour(dt, root.Position)
	end
end

function FathomClient.start()
	if not Fathom.OPEN then
		return
	end
	local remotes = ReplicatedStorage:WaitForChild("Cartopia")
	local e = remotes:WaitForChild("Fathom", 30) :: RemoteEvent?
	if not e then
		return
	end
	event = e
	e.OnClientEvent:Connect(function(action: string, result: string)
		if action == "toll" and result == "need" then
			SandKit.toast("It wants a brass Fathom token. Plenty of things fall in this harbour 🎣")
		elseif action == "toll" and result == "paid" then
			SandKit.sfx("coin")
			task.delay(0.5, function()
				SandKit.sfx("rescue.rumble")
			end)
			SandKit.toast("The token drops, and the shutter starts to rise")
		elseif string.sub(action, 1, 5) == "gear." and result == "ok" then
			SandKit.sfx("win")
			local root = SandKit.hud()
			if root then
				Cards.gear(root, Fathom.gears(state()))
			end
			local home = homeward
			homeward = nil
			-- (A moment with it, then lifted back to the road.)
			task.delay(2.6, function()
				if home then
					FathomClient.lift(home)
				end
			end)
		elseif action == "gate" and result == "ok" then
			-- (A moment to watch it wake, then up to the square, where something's waiting.)
			SandKit.sfx("win")
			SandKit.toast("The Sea Gate is opening! And the Sleeper is wide awake")
			task.delay(3.4, function()
				FathomClient.lift({ a = -44, b = 0, yaw = -math.pi / 2 }, "The Maelstrom! Take the wheel and get to the Sea Gate")
			end)
		elseif action == "maelstrom" and result ~= "ok" then
			SandKit.toast("She won't start just now. Your own car can make it, straight through the Sea Gate 🚗")
		elseif action == "escaped" and result == "ok" then
			SandKit.sfx("win")
		elseif action == "token" then
			SandKit.sfx("win")
			-- (After the catch card's had its moment.)
			task.delay(3.2, function()
				local root = SandKit.hud()
				if root then
					Cards.found(root)
				end
			end)
		end
	end)
	PlaceSounds.place("fathom", function(p: Vector3): number
		return if there and Fathom.near(p.X, p.Z, 40) then 1 else 0
	end)
	local function moved()
		local now = player:GetAttribute("InFathom") == true
		if now and not there then
			enter()
		elseif not now and there then
			leave()
		end
	end
	player:GetAttributeChangedSignal("InFathom"):Connect(moved)
	moved()
	RunService.Heartbeat:Connect(FathomClient.step)
end

return FathomClient
