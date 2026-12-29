--!strict
-- The story's street races on this player's screen (shared/StoryRace lays them out; server/StoryRace
-- keeps the clock; shared/Story's mission holds the step):
--   - On the race's step, the rival's car (Jett's purple Kitsune) waits beside a start box on the
--     road, glowing in the Chrome Kings' purple, with "STOP HERE / RACE" over the box. Stopped in
--     the box, F (or the prompt on their car) starts the countdown.
--   - The race: client/Trials draws the countdown, rings, arrows and timer (fed in here); the rival
--     drives the route on the server's clock (StoryRace.at); then the result card.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SR = require(Shared:WaitForChild("StoryRace")) :: any
local RivalDriver = require(Shared:WaitForChild("RivalDriver"))
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels"))
local Story = require(Shared:WaitForChild("Story")) :: any
local Raceway = require(Shared:WaitForChild("Raceway")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local StoryRace = {}

local NEAR = 700 -- the waiting car and its box within this of the box
local SIDE = 5.5 -- the rival races a lane left of the line (CityRoute.LANE)
local LEN, WID = 2.7, 1.25 -- a car's size in web units (ArcadeKit: 10 studs each)
local KINGS = Color3.fromHex(Story.KINGS)

local player = Players.LocalPlayer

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

local function format(ms: number): string
	local s = ms / 1000
	return string.format("%d:%05.2f", math.floor(s / 60), s % 60)
end

local function carCf(x: number, y: number, z: number, dx: number, dz: number, slope: number?, body: any?): CFrame
	local p = Vector3.new(x, y, z)
	local lean = if body then CFrame.Angles(body.pitch, 0, body.roll) else CFrame.identity
	return CFrame.lookAt(p, p + Vector3.new(dx, slope or 0, dz)) * lean * CFrame.Angles(0, math.pi, 0)
end

-- The race whose step the player is on, or nil (progress: shared/SideQuests' quest id -> step).
local function raceNow(progress: { [string]: number }): any
	for _, r in SR.LIST do
		local q = Quests.byId[r.quest]
		local st = q and q.steps[progress[r.quest] or 0]
		if st and st.needs == SR.key(r) then
			return r
		end
	end
	return nil
end

-- A Chrome Kings car: the model in their purple, a soft purple glow under it and its headlights.
function StoryRace.makeCar(parent: Instance, model: string, color: string): Model?
	local made: Model? = nil
	local ok, err = pcall(function()
		local Kit = require(script.Parent.ArcadeKit) :: any
		local m = Kit.car({ model = model, color = color }, LEN, WID, parent)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		-- (No PrimaryPart: it would move the model's pivot from under the wheels to the body's middle,
		-- and the car drove half sunk in the road, Studio 2026-12-28.)
		local cf, size = m:GetBoundingBox()
		local base = Instance.new("Part")
		base.Name = "KingsBase"
		base.Anchored = true
		base.CanCollide = false
		base.CanQuery = false
		base.CanTouch = false
		base.Transparency = 1
		base.Size = Vector3.new(1, 1, 1)
		base.CFrame = cf
		base.Parent = m
		-- (Underglow: the Kings' purple on the road under it.)
		local glow = Instance.new("PointLight")
		glow.Color = KINGS
		glow.Range = 12
		glow.Brightness = 1.2
		glow.Shadows = false
		glow.Parent = base
		for _, sd in { -1, 1 } do
			local a = Instance.new("Attachment")
			a.Position = Vector3.new(sd * size.X * 0.3, -size.Y * 0.1, size.Z * 0.5)
			a.Parent = base
			local spot = Instance.new("SpotLight")
			spot.Color = Color3.fromHex("#fff6e8")
			spot.Range = 50
			spot.Angle = 50
			spot.Brightness = 1.2
			spot.Face = Enum.NormalId.Front
			spot.Parent = a
			a.CFrame = CFrame.new(a.Position) * CFrame.Angles(0, math.pi, 0)
		end
		m:PivotTo(CFrame.new(0, -1000, 0))
		made = m
	end)
	if not ok then
		warn("StoryRace: the car:", err)
	end
	return made
end

local folder: Folder? = nil
local function holder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "StoryRace"
		f.Parent = workspace
		folder = f
	end
	return folder :: Folder
end

local rival: Model? = nil
local rivalFor: string? = nil
local function getRival(r: any): Model?
	if rivalFor ~= r.id or not rival or not rival.Parent then
		if rival then
			rival:Destroy()
		end
		rival = StoryRace.makeCar(holder(), r.car, r.color)
		rivalFor = r.id
	end
	return rival
end
local function hideRival()
	if rival then
		rival:Destroy()
		rival, rivalFor = nil, nil
	end
end

-- ---------------------------------------------------------------------------------------------
-- The race (server/StoryRace), drawn by client/Trials.

local remote: RemoteEvent? = nil
local race: { id: string, goAt: number, went: boolean, ended: number?, body: any?, flow: ((number, number) -> number)? }? = nil
local card: Frame? = nil

local function trials(e: { [string]: any })
	local ok, err = pcall(function()
		local T = require(script.Parent.Trials) :: any
		T._event(e)
	end)
	if not ok then
		warn("StoryRace: the race guide:", err)
	end
end

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

-- The result: you and the rival, both times, the rival's face.
local function showCard(won: boolean, id: string, ms: number?, rivalMs: number)
	closeCard()
	local parent = hudRoot()
	local r = SR.byId[id]
	if not parent or not r then
		return
	end
	local cast = Story.CAST[r.rival]
	local shadow, face = Ui.shadowed({
		Name = "StoryRaceResult",
		ZIndex = 50,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 276),
		Parent = parent,
	}, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#3a2163", "#170d2b").Parent = face
	Ui.text({ Text = string.upper(r.name), TextSize = 20, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 24), TextColor3 = Color3.fromHex("#c9a6ff"), Stroke = 1.5, Parent = face })
	local head = Ui.text({ Text = if won then "YOU WIN!" else `{string.upper(cast.name)} WINS`, TextSize = 46, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 52), TextColor3 = if won then Color3.fromHex("#7CFC6A") else Ui.WHITE, Stroke = 3, Shadow = 5, Parent = face })
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(30, 104), Size = UDim2.new(1, -60, 0, 64), BackgroundTransparency = 1, Parent = face })
	local function time(x: number, label: string, t: string, c: Color3)
		Ui.text({ Text = label, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.new(x, 0, 0, 0), Size = UDim2.new(0.5, 0, 0, 20), TextColor3 = Color3.fromHex("#d8c8f0"), Parent = row })
		Ui.text({ Text = t, TextSize = 34, Position = UDim2.new(x, 0, 0, 22), Size = UDim2.new(0.5, 0, 0, 40), TextColor3 = c, Stroke = 2, Parent = row })
	end
	local function show(v: number?): string
		if r.kind == "drift" then
			return string.format("%.1fs", (v or 0) / 1000)
		end
		return if v then format(v) else "DNF"
	end
	time(0, "YOU", show(ms), if won then Color3.fromHex("#7CFC6A") else Ui.WHITE)
	time(0.5, string.upper(cast.name), show(rivalMs), Color3.fromHex("#c9a6ff"))
	if not won then
		-- (Too slow a car for this rival: say which PI wins, play-test 3.)
		local car = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("Car")
		local pi = car and tonumber(car:GetAttribute("PI")) or 0
		local slow = r.need ~= nil and pi < r.need
		Ui.text({ Text = if slow then `Bring a PI {r.need}+ car and race again!` elseif r.kind == "drift" then "Stop in the box and drift again!" else "Stop in the box and race again!", TextSize = 17, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 176), Size = UDim2.new(1, -40, 0, 24), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	end
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(150, 42), Parent = face }, "OK", "green", closeCard)
	card = shadow
	Motion.pop(shadow)
	;(require(script.Parent.WinScreen) :: any).reveal(face, { head = { head } })
	local mine = shadow
	task.delay(if won then 6 else 12, function()
		if card == mine then
			closeCard()
		end
	end)
end

-- A drift duel's card in the top stack (client/RacewayHud): the countdown, then your drifting
-- against the rival's on one bar and the clock.
local drift: { frame: Frame, fill: Frame, secs: TextLabel, clock: TextLabel, big: TextLabel, r: any }? = nil
local function closeDrift()
	if drift then
		drift.frame:Destroy()
		drift = nil
	end
end
local function openDrift(r: any)
	closeDrift()
	local parent = hudRoot()
	if not parent then
		return
	end
	local W, H = 420, 128
	local shadow, face = Ui.shadowed({
		Name = "StoryDrift",
		ZIndex = 40,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(W, H),
		Parent = parent,
	}, { radius = 18, stroke = 3, drop = 5, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#3a2163", "#170d2b").Parent = face
	Ui.text({ Text = string.upper(r.name), TextSize = 22, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(0.6, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("#c9a6ff"), Stroke = 1.5, Parent = face })
	local clock = Ui.text({ Text = `⏱ {r.duration}`, TextSize = 26, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 8), Size = UDim2.fromOffset(90, 30), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Ui.WHITE, Stroke = 2, Parent = face })
	-- The bar: your drifting fills it; the rival's mark at its end (beat it to win).
	local bar = Ui.new("Frame", { Position = UDim2.fromOffset(18, 48), Size = UDim2.new(1, -36, 0, 26), BackgroundColor3 = Color3.fromHex("#120a22"), Parent = face })
	Ui.round().Parent = bar
	local fill = Ui.new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.fromHex("#7CFC6A"), Parent = bar })
	Ui.round().Parent = fill
	Ui.gradient("#b8ff9a", "#3fcf4a").Parent = fill
	local secs = Ui.text({ Text = "0.0s", TextSize = 28, Position = UDim2.fromOffset(18, 82), Size = UDim2.new(0.5, -18, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("#7CFC6A"), Stroke = 2, Parent = face })
	Ui.text({ Text = `{string.upper(Story.CAST[r.rival].name)} {string.format("%.1f", r.target)}s`, TextSize = 28, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 82), Size = UDim2.new(0.5, -18, 0, 34), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromHex("#c9a6ff"), Stroke = 2, Parent = face })
	-- The countdown, big over the card until GO.
	local big = Ui.text({ Text = "", TextSize = 64, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(200, 70), TextColor3 = Ui.WHITE, Stroke = 4, Shadow = 5, Parent = face })
	drift = { frame = shadow, fill = fill, secs = secs, clock = clock, big = big, r = r }
	Motion.pop(shadow)
end
local function setDrift(secs: number)
	if not drift then
		return
	end
	local r = drift.r
	drift.secs.Text = string.format("%.1fs", secs)
	drift.fill.Size = UDim2.new(math.clamp(secs / r.target, 0, 1), 0, 1, 0)
end

local WHY_NO = {
	box = "Stop your car in the purple box first",
	car = "Get in your car to race",
	night = "🌙 Steele only races after dark. Come back at night!",
}
local WHY_CANCEL = {
	["false"] = "You left the box before GO! Stop in it and race again",
	car = "Race off: you left your car",
	lost = "Race off: go through the gates",
	warp = "Race off",
	quit = "You left the race",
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
	closeDrift()
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "count" then
		local r = SR.byId[e.id]
		if not r then
			return
		end
		closeCard()
		race = { id = e.id, goAt = e.goAt, went = false }
		-- (Onto the line at the box's middle, facing the way the race goes, camera behind: you may
		-- have stopped anywhere in the box, or come out of the tunnel facing back. Play-test 3.)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local b = r.box
			local at = Vector3.new(b.x, root.Position.Y, b.z)
			require(script.Parent.CarDrive).place(CFrame.lookAt(at, at + Vector3.new(b.dx, 0, b.dz)))
		end
		if r.kind == "drift" then
			openDrift(r)
			-- (His streets are clear to slide round; the "stop" at its end lets the traffic back.)
			pcall(function()
				(require(script.Parent.Trials) :: any).clearRoads(Vector3.new(r.box.x, r.box.y, r.box.z), r.cps)
			end)
		else
			trials({ op = "count", route = `story:{e.id}`, info = { name = r.name, color = Story.KINGS, quit = quit, radius = SR.RADIUS, pass = pass, half = if r.where == "raceway" then Raceway.HALF + 6 else nil }, points = r.cps, goAt = e.goAt })
		end
		sfx("unlock")
	elseif e.op == "drift" then
		setDrift(tonumber(e.secs) or 0)
	elseif e.op == "cp" then
		trials({ op = "cp", i = e.i })
	elseif e.op == "won" then
		endRace()
		showCard(true, e.id, e.ms, e.rival)
		pcall(function()
			Sfx.win()
		end)
	elseif e.op == "lost" then
		endRace()
		showCard(false, e.id, e.ms, e.rival)
		sfx("lose")
	elseif e.op == "cancel" then
		race = nil
		trials({ op = "stop" })
		closeDrift()
		toast(WHY_CANCEL[e.why] or "Race off")
		if e.why == "false" then
			sfx("error")
		end
	elseif e.op == "no" then
		toast(WHY_NO[e.why] or "Not now")
		sfx("error")
	end
end

-- ---------------------------------------------------------------------------------------------
-- The start box on the road and the prompt on the waiting car.

local boxModel: Model? = nil
local boxFor: string? = nil
local prompt: ProximityPrompt? = nil

local function showBox(r: any?)
	if boxModel and (not r or boxFor ~= r.id) then
		boxModel:Destroy()
		boxModel, boxFor = nil, nil
	end
	if not r or boxModel then
		return
	end
	local m = Instance.new("Model")
	m.Name = "StoryBox"
	local b = r.box
	local cf = CFrame.lookAt(Vector3.new(b.x, b.y + 0.08, b.z), Vector3.new(b.x + b.dx, b.y + 0.08, b.z + b.dz))
	-- A soft painted box: four rounded-off strips (no hard neon), the Kings' purple.
	local half, long = 6, 11
	for _, s in { { 0, -long, half * 2, 0.9 }, { 0, long, half * 2, 0.9 }, { -half, 0, 0.9, long * 2 }, { half, 0, 0.9, long * 2 } } do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = KINGS
		p.Transparency = 0.15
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
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 64)
	bb.MaxDistance = 300
	bb.LightInfluence = 0
	bb.Adornee = label
	bb.Parent = label
	Ui.text({ Text = if r.kind == "drift" then "STOP HERE\nDRIFT" else "STOP HERE\nRACE", TextSize = 24, Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromHex("#d9c2ff"), Stroke = 2.5, StrokeColor = Ui.LINE, Parent = bb })
	m.Parent = holder()
	boxModel, boxFor = m, r.id
end

local function setPrompt(r: any?)
	if prompt and (not r or prompt:GetAttribute("Race") ~= r.id) then
		prompt:Destroy()
		prompt = nil
	end
	if not r or prompt then
		return
	end
	local car = getRival(r)
	local base = car and car:FindFirstChild("KingsBase") :: BasePart?
	if not base then
		return
	end
	local p = Instance.new("ProximityPrompt")
	p.ActionText = if r.kind == "drift" then "Drift" else "Race"
	p.ObjectText = Story.CAST[r.rival].name
	p.KeyboardKeyCode = Enum.KeyCode.F
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = 30
	p.RequiresLineOfSight = false
	p:SetAttribute("Race", r.id)
	p.Triggered:Connect(function()
		if remote then
			remote:FireServer("race", r.id)
		end
	end)
	p.Parent = base
	prompt = p
end

function StoryRace.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local rem = remotes:WaitForChild("StoryRace", 60) :: RemoteEvent?
		if not rem then
			return
		end
		remote = rem
		rem.OnClientEvent:Connect(function(e: any)
			local ok, err = pcall(onEvent, e)
			if not ok then
				warn("StoryRace:", err)
			end
		end)
	end)

	local look = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local now = workspace:GetServerTimeNow()
		local rc = race
		if rc then
			local r = SR.byId[rc.id]
			if not rc.went and now >= rc.goAt then
				rc.went = true
				if r.kind ~= "drift" then
					trials({ op = "go", startAt = rc.goAt })
				end
			end
			local t = now - rc.goAt
			if drift and drift.r == r then
				if t < 0 then
					drift.big.Text = tostring(math.ceil(-t))
				elseif t < 1 then
					drift.big.Text = "GO!"
				else
					drift.big.Text = ""
				end
				drift.clock.Text = `⏱ {math.max(0, math.ceil(r.duration - math.max(0, t)))}`
			end
			if rc.ended and now - rc.ended > 2.5 then
				race = nil
			else
				local car = getRival(r)
				if car then
					local flow = rc.flow or RivalDriver.clock()
					rc.flow = flow
					local x, y, z, dx, dz, slope, speed, pull = SR.at(r, flow(t, dt))
					rc.body = rc.body or { pitch = 0, roll = 0 }
					RivalDriver.lean(rc.body, math.atan2(dz, dx), speed, pull, dt)
					-- (A little left of the line, so he never sits in your camera. SR.at has him pull
					-- out from beside you; this eases in as that eases out, so it's never both.)
					local k = math.clamp(t / 3, 0, 1)
					local off = SIDE * k * k * (3 - 2 * k)
					car:PivotTo(carCf(x + dz * off, y, z - dx * off, dx, dz, slope, rc.body))
					-- (The body leans over its wheels: they stay flat on the road.)
					Wheels.roll(car, car:GetAttribute("WheelsOf") :: string?, carCf(x + dz * off, y, z - dx * off, dx, dz, slope), dt)
				end
			end
			setPrompt(nil)
			showBox(nil)
			return
		end
		look -= dt
		if look > 0 then
			return
		end
		look = 0.5
		local progress = Quests.decode(player:GetAttribute("SideQuests") :: string?)
		local r = raceNow(progress)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local near = r ~= nil and root ~= nil and (root.Position.X - r.box.x) ^ 2 + (root.Position.Z - r.box.z) ^ 2 < NEAR * NEAR
		if near then
			local car = getRival(r)
			if car then
				local c = r.carAt
				car:PivotTo(carCf(c.x, c.y, c.z, c.dx, c.dz))
			end
			setPrompt(r)
			showBox(r)
		else
			setPrompt(nil)
			showBox(nil)
			hideRival()
		end
	end)
end

-- (tools/emulate/story.luau puts things where a preview wants them.)
StoryRace._card = showCard
StoryRace._box = showBox
StoryRace._drift = function(r: any, secs: number, left: number)
	openDrift(r)
	setDrift(secs)
	if drift then
		drift.clock.Text = `⏱ {left}`
	end
end

return StoryRace
