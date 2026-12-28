--!strict
-- The Phantom of the Highway on this player's screen (shared/Phantom lays it out; shared/SideQuests
-- "phantom" keeps the steps; server/Phantom keeps the race clock; shared/QuestProps the memorials).
--
--   - At night, on or by the highway, the pale car now and then tears past and is gone (a soft
--     whoosh). The first time counts as the secret's first step: the gold SECRET FOUND banner.
--   - On a race step, at midnight (and not won tonight), it waits by Danny's memorial, glowing,
--     its headlights on, a pale start box on the road beside it: F (or the prompt) flashes your
--     lights at it.
--   - The race: client/Trials draws the countdown, rings, arrows and timer (its own events, fed in
--     here); the Phantom drives the route on the server's clock (Phantom.at), then the result card.
--   - Its car, left by the memorial once you've won all three (the last step).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ph = require(Shared:WaitForChild("Phantom")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Lantern = require(Shared:WaitForChild("Lantern")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels"))
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local Phantom = {}

local QUEST = "phantom"
local CAR_STEP = 9 -- its car by the memorial (shared/SideQuests "phantom")
local FLY_SPEED = 150 -- studs a second, tearing past
local NEAR = 900 -- the waiting car and its box within this of the box
local GLOW = Color3.fromHex(Ph.COLOR)
local LEN, WID = 2.7, 1.25 -- the car's size in web units (ArcadeKit: 10 studs each)

local player = Players.LocalPlayer

-- ---------------------------------------------------------------------------------------------
-- Little helpers.

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function toast(text: string)
	local root = hudRoot()
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

local function progress(): number
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)[QUEST] or 0
end

local function nowMs(): number
	return DateTime.now().UnixTimestampMillis
end

local function isNight(): boolean
	return clock.isNight(nowMs()) == true
end

local function isMidnight(): boolean
	local ms = nowMs()
	return clock.isNight(ms) == true and Lantern.midnight(clock.dayPhase(ms))
end

local function wonTonight(): boolean
	local n = player:GetAttribute("PhantomNight")
	return type(n) == "number" and n >= Quests.nightId(nowMs())
end

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function format(ms: number): string
	local s = ms / 1000
	return string.format("%d:%05.2f", math.floor(s / 60), s % 60)
end

-- The way a car model (ArcadeKit: facing +z) stands at p heading (dx, dz).
local function carCf(x: number, y: number, z: number, dx: number, dz: number): CFrame
	local p = Vector3.new(x, y, z)
	return CFrame.lookAt(p, p + Vector3.new(dx, 0, dz)) * CFrame.Angles(0, math.pi, 0)
end

-- ---------------------------------------------------------------------------------------------
-- The cars.

-- The Highway Phantom (its model arrives with a publish: until then the Wraith stands in).
local function makeCar(parent: Instance, ghost: boolean): Model?
	local made: Model? = nil
	local ok, err = pcall(function()
		local Kit = require(script.Parent.ArcadeKit) :: any
		local probe = Kit.library("Cars", Ph.CAR)
		local model = if probe then Ph.CAR else "wraith"
		if probe then
			probe:Destroy()
		end
		local m = Kit.car({ model = model, color = "#eef6fa" }, LEN, WID, parent)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = not ghost
				if ghost then
					-- A pale, see-through shimmer of a car.
					d.Material = Enum.Material.ForceField
					d.Color = GLOW
					d:SetAttribute("Glass", d.Transparency)
					d.Transparency = 0
				end
			end
		end
		-- (No PrimaryPart: it would move the model's pivot from under the wheels to the body's middle,
		-- and the car drove half sunk in the road, Studio 2026-12-28.)
		local cf, size = m:GetBoundingBox()
		local base = Instance.new("Part")
		base.Name = "GhostBase"
		base.Anchored = true
		base.CanCollide = false
		base.CanQuery = false
		base.CanTouch = false
		base.Transparency = 1
		base.Size = Vector3.new(1, 1, 1)
		base.CFrame = cf
		base.Parent = m
		-- Its glow and headlights; a ghost trails light behind it.
		local light = Instance.new("PointLight")
		light.Color = GLOW
		light.Range = if ghost then 26 else 16
		light.Brightness = if ghost then 1.6 else 0.8
		light.Shadows = false
		light.Parent = base
		for _, sd in { -1, 1 } do
			local a = Instance.new("Attachment")
			a.Position = Vector3.new(sd * size.X * 0.3, -size.Y * 0.1, size.Z * 0.5)
			a.Parent = base
			local spot = Instance.new("SpotLight")
			spot.Color = Color3.fromHex("#f2fbff")
			spot.Range = 60
			spot.Angle = 50
			spot.Brightness = if ghost then 3 else 1.5
			spot.Face = Enum.NormalId.Front
			spot.Parent = a
			-- (SpotLight in an attachment shines along its +z... the attachment faces the car's way.)
			a.CFrame = CFrame.new(a.Position) * CFrame.Angles(0, math.pi, 0)
		end
		if ghost then
			local hl = Instance.new("Highlight")
			hl.FillColor = GLOW
			hl.FillTransparency = 0.72
			hl.OutlineColor = Color3.fromHex("#e6fbff")
			hl.OutlineTransparency = 0.25
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Parent = m
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(-size.X * 0.4, -size.Y * 0.15, -size.Z * 0.5)
			a0.Parent = base
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(size.X * 0.4, -size.Y * 0.15, -size.Z * 0.5)
			a1.Parent = base
			local tr = Instance.new("Trail")
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Lifetime = 0.7
			tr.LightEmission = 1
			tr.Color = ColorSequence.new(Color3.fromHex("#ffffff"), GLOW)
			tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
			tr.Parent = base
		end
		-- (Weld nothing: the whole model is moved with PivotTo.)
		m:PivotTo(CFrame.new(0, -1000, 0))
		made = m
	end)
	if not ok then
		warn("Phantom: the car:", err)
	end
	return made
end

local ghost: Model? = nil
local ghostSeen = false
local function getGhost(): Model?
	if not ghost or not ghost.Parent then
		local folder = workspace:FindFirstChild("PhantomCar") or Instance.new("Folder")
		folder.Name = "PhantomCar"
		folder.Parent = workspace
		ghost = makeCar(folder, true)
	end
	return ghost
end

local function hideGhost()
	ghostSeen = false
	if ghost then
		ghost:PivotTo(CFrame.new(0, -1000, 0))
	end
end

local function placeGhost(x: number, y: number, z: number, dx: number, dz: number, dt: number?)
	local g = getGhost()
	if g then
		ghostSeen = true
		local at = carCf(x, y, z, dx, dz)
		g:PivotTo(at)
		Wheels.roll(g, nil, at, dt or 0)
	end
end

-- The whoosh as it tears past (soft, low).
local function whoosh()
	pcall(function()
		Sfx.play("boost", { volume = 0.35, speed = 0.8 })
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The race (server/Phantom), drawn by client/Trials.

local remote: RemoteEvent? = nil
local race: { k: number, goAt: number, went: boolean, ended: number? }? = nil
local card: Frame? = nil

local function trials(e: { [string]: any })
	local ok, err = pcall(function()
		local T = require(script.Parent.Trials) :: any
		T._event(e)
	end)
	if not ok then
		warn("Phantom: the race guide:", err)
	end
end

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

-- The result: you or the Phantom, both times, what's next.
local function showCard(won: boolean, k: number, ms: number?, ghostMs: number)
	closeCard()
	local parent = hudRoot()
	local r = Ph.ROUTES[k]
	if not parent or not r then
		return
	end
	local shadow, face = Ui.shadowed({
		Name = "PhantomResult",
		ZIndex = 50,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 286),
		Parent = parent,
	}, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#1f3b52", "#0d1a2b").Parent = face
	Ui.text({ Text = `👻 {string.upper(r.name)}`, TextSize = 20, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 24), TextColor3 = GLOW, Stroke = 1.5, Parent = face })
	Ui.text({ Text = if won then "YOU BEAT IT!" else "THE PHANTOM WINS", TextSize = if won then 46 else 38, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 52), TextColor3 = if won then Color3.fromHex("#7CFC6A") else Ui.WHITE, Stroke = 3, Shadow = 5, Parent = face })
	-- The two times side by side.
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(30, 102), Size = UDim2.new(1, -60, 0, 64), BackgroundTransparency = 1, Parent = face })
	local function time(x: number, label: string, t: string, c: Color3)
		Ui.text({ Text = label, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.new(x, 0, 0, 0), Size = UDim2.new(0.5, 0, 0, 20), TextColor3 = Color3.fromHex("#c6d7ee"), Parent = row })
		Ui.text({ Text = t, TextSize = 34, Position = UDim2.new(x, 0, 0, 22), Size = UDim2.new(0.5, 0, 0, 40), TextColor3 = c, Stroke = 2, Parent = row })
	end
	time(0, "YOU", if ms then format(ms) else "DNF", if won then Color3.fromHex("#7CFC6A") else Ui.WHITE)
	time(0.5, "THE PHANTOM", format(ghostMs), GLOW)
	local next = if won
		then (if k >= 3 then "It's leaving its car by Danny's memorial..." else `Race {k} of 3 won! Come back next midnight for race {k + 1}.`)
		else "Flash your lights by Danny's memorial to race again before dawn."
	Ui.text({ Text = next, TextSize = 16, Body = true, Weight = "heavy", TextWrapped = true, Position = UDim2.fromOffset(20, 170), Size = UDim2.new(1, -40, 0, 40), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(150, 40), Parent = face }, "OK", "green", closeCard)
	card = shadow
	local mine = shadow
	task.delay(15, function()
		if card == mine then
			closeCard()
		end
	end)
end

local WHY_NO = {
	night = "👻 It only races at midnight. Come back then",
	won = "👻 You beat it tonight. It races again next midnight",
	box = "👻 Stop your car in the glowing box beside it first",
	car = "👻 Get in your car to race it",
}
local WHY_CANCEL = {
	["false"] = "👻 You left the box before GO! Stop in it and flash again",
	car = "👻 Race off: you left your car",
	lost = "👻 Race off: go through the gates",
	warp = "👻 Race off",
	quit = "👻 You left the race",
}

-- (Driven through checkpoint i, as this device saw it: server/RacePasses.)
local function pass(i: number, at: number)
	if remote then
		remote:FireServer("pass", i, at)
	end
end

local function quit()
	if remote then
		remote:FireServer("quit")
	end
end

local function endRace()
	if race then
		race.ended = workspace:GetServerTimeNow()
	end
	trials({ op = "stop" })
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "count" then
		local r = Ph.ROUTES[e.k]
		if not r then
			return
		end
		closeCard()
		race = { k = e.k, goAt = e.goAt, went = false }
		trials({ op = "count", route = `phantom{e.k}`, info = { name = r.name, color = Ph.COLOR, quit = quit, radius = Ph.RADIUS, pass = pass }, points = r.cps, goAt = e.goAt })
		sfx("unlock")
	elseif e.op == "cp" then
		trials({ op = "cp", i = e.i })
	elseif e.op == "won" then
		endRace()
		showCard(true, e.k, e.ms, e.ghost)
		pcall(function()
			Sfx.win()
			local Juice = require(script.Parent.Juice) :: any
			Juice.confetti(nil, { count = 34 })
		end)
	elseif e.op == "lost" then
		endRace()
		showCard(false, e.k, e.ms, e.ghost)
		sfx("lose")
	elseif e.op == "cancel" then
		race = nil
		trials({ op = "stop" })
		hideGhost()
		toast(WHY_CANCEL[e.why] or "👻 Race off")
		if e.why == "false" then
			sfx("error")
		end
	elseif e.op == "no" then
		toast(WHY_NO[e.why] or "👻 Not now")
		sfx("error")
	end
end

-- ---------------------------------------------------------------------------------------------
-- The start box on the road and the prompt on the waiting car.

local boxModel: Model? = nil
local prompt: ProximityPrompt? = nil

local function showBox(on: boolean)
	if on and not boxModel then
		local m = Instance.new("Model")
		m.Name = "PhantomBox"
		local x, y, z = Ph.box()
		local ax, az = Ph.AHEAD[1], Ph.AHEAD[2]
		local l = math.sqrt(ax * ax + az * az)
		ax, az = ax / l, az / l
		local cf = CFrame.lookAt(Vector3.new(x, y + 0.08, z), Vector3.new(x + ax, y + 0.08, z + az))
		local half = 15
		for _, s in { { 0, -half, half * 2, 0.8 }, { 0, half, half * 2, 0.8 }, { -half, 0, 0.8, half * 2 }, { half, 0, 0.8, half * 2 } } do
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = GLOW
			p.Transparency = 0.35
			p.Size = Vector3.new(s[3], 0.1, s[4])
			p.CFrame = cf * CFrame.new(s[1], 0, s[2])
			p.Parent = m
		end
		local label = Instance.new("Part")
		label.Name = "BoxLabel"
		label.Anchored = true
		label.CanCollide = false
		label.CanQuery = false
		label.CanTouch = false
		label.Transparency = 1
		label.Size = Vector3.new(1, 1, 1)
		label.CFrame = cf * CFrame.new(0, 6, 0)
		label.Parent = m
		local b = Instance.new("BillboardGui")
		b.Size = UDim2.fromOffset(240, 60)
		b.MaxDistance = 400
		b.LightInfluence = 0
		b.Adornee = label
		b.Parent = label
		Ui.text({ Text = "STOP HERE\nFLASH YOUR LIGHTS", TextSize = 22, Size = UDim2.fromScale(1, 1), TextColor3 = GLOW, Stroke = 2.5, StrokeColor = Ui.LINE, Parent = b })
		m.Parent = workspace
		boxModel = m
	elseif not on and boxModel then
		boxModel:Destroy()
		boxModel = nil
	end
end

local function setPrompt(on: boolean)
	if on and not prompt then
		local g = getGhost()
		local base = g and g:FindFirstChild("GhostBase") :: BasePart?
		if not base then
			return
		end
		local p = Instance.new("ProximityPrompt")
		p.ActionText = "Flash your lights"
		p.ObjectText = "The Phantom"
		p.KeyboardKeyCode = Enum.KeyCode.F
		p.GamepadKeyCode = Enum.KeyCode.ButtonX
		p.HoldDuration = 0
		p.MaxActivationDistance = 46
		p.RequiresLineOfSight = false
		p.Triggered:Connect(function()
			if remote then
				remote:FireServer("flash")
			end
		end)
		p.Parent = base
		prompt = p
	elseif not on and prompt then
		prompt:Destroy()
		prompt = nil
	end
end

-- ---------------------------------------------------------------------------------------------
-- Its car, yours to take (the last step).

local prize: Model? = nil
local function showPrize(on: boolean)
	if on and not prize then
		local folder = workspace:FindFirstChild("PhantomCar") or Instance.new("Folder")
		folder.Name = "PhantomCar"
		folder.Parent = workspace
		local m = makeCar(folder, false)
		if m then
			local c = Ph.carAt()
			m:PivotTo(carCf(c.x, c.y, c.z, math.sin(c.yaw), math.cos(c.yaw)))
			-- A pale shimmer rising off it.
			local base = m:FindFirstChild("GhostBase")
			if base then
				local e = Instance.new("ParticleEmitter")
				e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				e.Color = ColorSequence.new(GLOW)
				e.LightEmission = 1
				e.Rate = 8
				e.Lifetime = NumberRange.new(1.2, 1.8)
				e.Speed = NumberRange.new(1, 2.5)
				e.SpreadAngle = Vector2.new(60, 60)
				e.Size = NumberSequence.new(0.5, 0)
				e.Acceleration = Vector3.new(0, 2, 0)
				e.Parent = base
			end
			prize = m
		end
	elseif not on and prize then
		prize:Destroy()
		prize = nil
	end
end

-- ---------------------------------------------------------------------------------------------

-- A pass down the highway: from one end to the other, in its lane, at FLY_SPEED.
local fly: { from: number, to: number, lane: number, at: number }? = nil
local nextFly = 0

local function startFly(towardCity: boolean?)
	local root = rootPart()
	local _, v = 0, Ph.MID_V
	if root then
		_, v = Metro.toCity(root.Position.X, root.Position.Z)
	end
	-- (Toward the city or Highvale: from whichever end puts it past you.)
	local up = if towardCity == nil then math.random() < 0.5 else towardCity
	local a, b = Metro.HIGHWAY_FROM - 120, Metro.V0 - 50
	local from, to = if up then a else b, if up then b else a
	if up and v < a + 60 then
		from = math.max(a - 300, v - 300)
	elseif not up and v > b - 60 then
		from = math.min(b + 80, v + 300)
	end
	fly = { from = from, to = to, lane = if up then -Ph.LANE else Ph.LANE, at = os.clock() }
	whoosh()
end

function Phantom.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local r = remotes:WaitForChild("Phantom", 60) :: RemoteEvent?
		if not r then
			return
		end
		remote = r
		r.OnClientEvent:Connect(function(e: any)
			local ok, err = pcall(onEvent, e)
			if not ok then
				warn("Phantom:", err)
			end
		end)
	end)

	-- The first sighting: the step's reached (the server's), the car tears past, the banner.
	-- (Only a change seen after the quests loaded: not a returning player's saved step.)
	local loaded = player:GetAttribute("SideQuests") ~= nil
	local last = progress()
	player:GetAttributeChangedSignal("SideQuests"):Connect(function()
		local p = progress()
		if loaded and last == 0 and p == 2 then
			startFly()
			task.delay(1.2, function()
				pcall(function()
					local PlaceBanner = require(script.Parent.PlaceBanner) :: any
					PlaceBanner.show(Ph.NAME, "A pale car on the highway at night", "👻", true)
				end)
			end)
		end
		last = p
		loaded = true
	end)

	local look = 0
	local waiting = false
	RunService.RenderStepped:Connect(function(dt: number)
		local now = workspace:GetServerTimeNow()
		-- The race: the Phantom on its route by the server's clock.
		local rc = race
		if rc then
			if not rc.went and now >= rc.goAt then
				rc.went = true
				trials({ op = "go", startAt = rc.goAt })
			end
			local r = Ph.ROUTES[rc.k]
			local t = now - rc.goAt
			if rc.ended and now - rc.ended > 2.5 then
				race = nil
				hideGhost()
			elseif t > r.time + 0.6 then
				-- (Across its line: it fades away.)
				hideGhost()
			else
				local x, y, z, dx, dz = Ph.at(rc.k, t)
				placeGhost(x, y, z, dx, dz, dt)
			end
			setPrompt(false)
			showBox(false)
			return
		end
		-- A pass down the highway.
		local f = fly
		if f then
			local d = (os.clock() - f.at) * FLY_SPEED
			local span = math.abs(f.to - f.from)
			if d > span then
				fly = nil
				hideGhost()
			else
				local v = f.from + (if f.to > f.from then d else -d)
				local x, y, z = Ph.hw(v, f.lane)
				local ax, az = Ph.AHEAD[1], Ph.AHEAD[2]
				local s = if f.to > f.from then -1 else 1
				placeGhost(x, y, z, ax * s, az * s, dt)
			end
			return
		end
		look -= dt
		if look > 0 then
			return
		end
		look = 0.5
		local root = rootPart()
		local p = progress()
		local bx, _, bz = Ph.box()
		local near = root ~= nil and (root.Position.X - bx) ^ 2 + (root.Position.Z - bz) ^ 2 < NEAR * NEAR
		-- Waiting by the memorial, at midnight, on a race step.
		local wait = near and Ph.raceFor(p) ~= nil and isMidnight() and not wonTonight()
		if wait then
			local x, y, z = Ph.waitAt()
			placeGhost(x, y, z, Ph.AHEAD[1], Ph.AHEAD[2])
			setPrompt(true)
		elseif waiting then
			hideGhost()
			setPrompt(false)
		end
		showBox(wait)
		waiting = wait
		showPrize(near and p == CAR_STEP)
		-- Now and then at night, on the highway, it tears past.
		if not wait and root and isNight() and Ph.nearHighway(root.Position.X, root.Position.Z, 160) then
			if nextFly == 0 then
				nextFly = os.clock() + 20 + math.random() * 30
			elseif os.clock() > nextFly then
				nextFly = os.clock() + 45 + math.random() * 60
				startFly()
			end
		elseif not ghostSeen then
			nextFly = 0
		end
	end)
end

-- (tools/emulate/phantom.luau puts things where a preview wants them.)
Phantom._place = placeGhost
Phantom._box = showBox
Phantom._prize = showPrize
Phantom._card = showCard
Phantom._make = makeCar

return Phantom
