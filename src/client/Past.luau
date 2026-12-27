--!strict
-- The trip to Velora in 1955 on this player's client (shared/PastTrip, server/Past): Route 55's
-- board reads their speed; over the line at 155 a ring of light opens at the end of the road and
-- takes them through, and any slower the sand stops them. Then, while they're there (InPast): the
-- evening's own sky, unseen walls round the town, their own car steaming in the barn, three cars to
-- borrow by the road, and the ring at the far end that leads home.
--
-- The town itself is client/Farmland's and client/Interiors', its people and traffic client/PastLife's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local OldTown = require(Shared:WaitForChild("OldTown")) :: any
local PastKit = require(Shared:WaitForChild("PastKit")) :: any
local Route55 = require(Shared:WaitForChild("Route55")) :: any
local Trip = require(Shared:WaitForChild("PastTrip")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local CheckpointWarp = require(script.Parent:WaitForChild("CheckpointWarp")) :: any
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Farmland = require(script.Parent:WaitForChild("Farmland")) :: any
local PastFilm = require(script.Parent:WaitForChild("PastFilm")) :: any
local PlaceBanner = require(script.Parent:WaitForChild("PlaceBanner")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any

local PastClient = {}

local player = Players.LocalPlayer
local LIGHT = "#ffeccb" -- the light they go through
local GO_FADE = 0.28

local event: RemoteEvent? = nil
local function send(action: string, id: string?)
	if event then
		event:FireServer(action, id or "")
	end
end

-- ---- A ring of light ------------------------------------------------------------------------------

type Ring = { folder: Folder, still: { any }, turning: { any }, frame: CFrame, size: number, t: number }

-- The ring at `frame` (its middle; +z out of it towards whoever's coming), opening from nothing.
local function ring(frame: CFrame): Ring
	local f = Instance.new("Folder")
	f.Name = "TimeRing"
	local still, turning = PastKit.ring()
	local r: Ring = { folder = f, still = SandKit.parts(still, frame, f), turning = SandKit.parts(turning, frame, f), frame = frame, size = 0, t = 0 }
	for _, list in { r.still, r.turning } do
		for _, b in list do
			b.part:SetAttribute("Full", b.part.Size)
		end
	end
	local heart = SandKit.anchor(f, "RingHeart", frame.X, frame.Y, frame.Z)
	SandKit.glow(heart, LIGHT, 60, 1.4)
	if not Detail.low() then
		local e = SandKit.sparkle(heart, LIGHT, 40)
		e.Speed = NumberRange.new(10, 22)
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Size = NumberSequence.new(1.4, 0)
	end
	f.Parent = workspace
	return r
end

local function stepRing(r: Ring, dt: number, open: number)
	r.t += dt
	r.size += (open - r.size) * (1 - math.exp(-dt * 5))
	local k = math.max(r.size, 0.02)
	for _, list in { r.still, r.turning } do
		local spin = if list == r.turning then CFrame.Angles(0, 0, r.t * 1.5) else CFrame.Angles(0, 0, -r.t * 0.25)
		local parts, cfs = {}, {}
		for i, b in list do
			parts[i] = b.part
			cfs[i] = r.frame * spin * CFrame.new(b.rest.Position * k) * b.rest.Rotation
			if math.abs(r.size - open) > 0.004 then
				b.part.Size = (b.part:GetAttribute("Full") :: Vector3) * k
			end
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function closeRing(r: Ring?)
	if r then
		r.folder:Destroy()
	end
end

-- ---- Route 55 -------------------------------------------------------------------------------------

local lastS: number? = nil
local figures: TextLabel? = nil
local figuresAt = 0
local opened: { at: number, ring: Ring, ok: boolean? }? = nil
local jumping = false
local told = 0

local function rootOf(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The board's figures: the speed as the speedometer has it, a few times a second.
local function board(mph: number, now: number)
	if now - figuresAt < 0.1 then
		return
	end
	figuresAt = now
	if not (figures and figures.Parent and figures:IsDescendantOf(workspace)) then
		figures = nil
		local live = Farmland.live["route55:speed"]
		local model = live and (live.near or live.mid)
		local part = model and model:FindFirstChild("SpeedFigures", true)
		figures = part and part:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel?
	end
	if figures then
		figures.Text = tostring(mph)
		figures.TextColor3 = Color3.fromHex(if mph >= Route55.NEED then "#8dffb0" else "#ffcf6a")
	end
end

local function roadFrame(s: number, y: number): CFrame
	local u, v, tu, tv = Route55.point(s)
	local x, z = Metro.toWorld(u, v)
	local x2, z2 = Metro.toWorld(u - tu, v - tv)
	return CFrame.new(x, Route55.Y + y, z) * CFrame.Angles(0, math.atan2(x2 - x, z2 - z), 0)
end

-- ---- In 1955 --------------------------------------------------------------------------------------

local bounds: Folder? = nil
local loans: { [string]: { model: Model?, prompt: ProximityPrompt } } = {}
local homeRing: Ring? = nil
local keptClock: number? = nil
local there = false
local lastThrough = 0
local leaving = 0
local ownCar: Model? = nil -- a copy of what they came in

local function town(a: number, b: number, y: number, yaw: number): CFrame
	local x, z = Past.toWorld(a, b)
	return CFrame.new(x, Past.Y + y, z) * CFrame.Angles(0, yaw, 0)
end

-- An unseen floor under the whole town and walls round it: there before they land, whatever's
-- still being built.
local function makeBounds()
	if bounds then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "PastBounds"
	local w, d = Past.EAST - Past.WEST, Past.SOUTH - Past.NORTH
	local ca, cb = (Past.EAST + Past.WEST) / 2, (Past.SOUTH + Past.NORTH) / 2
	local function wall(a: number, b: number, y: number, size: Vector3)
		local p = Instance.new("Part")
		p.Name = "PastWall"
		p.Size = size
		p.CFrame = town(a, b, y, 0)
		p.Transparency = 1
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = f
	end
	-- (A hair under the roads' own tops, so nobody drops while they're still going down.)
	wall(ca, cb, -2.06, Vector3.new(w + 40, 4, d + 40))
	wall(Past.WEST - 5, cb, 40, Vector3.new(10, 90, d + 40))
	wall(Past.EAST + 5, cb, 40, Vector3.new(10, 90, d + 40))
	wall(ca, Past.NORTH - 5, 40, Vector3.new(w + 40, 90, 10))
	wall(ca, Past.SOUTH + 5, 40, Vector3.new(w + 40, 90, 10))
	f.Parent = workspace
	bounds = f
end

-- Their own car as it stood, to leave in the barn (taken before the server puts them on foot).
local function copyCar(): Model?
	local c = player.Character
	local car = c and c:FindFirstChild("Car")
	if not (car and car:IsA("Model")) then
		return nil
	end
	local m = car:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("LuaSourceContainer") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		end
	end
	return m
end

local function steam(parent: Instance, at: CFrame)
	local vent = SandKit.anchor(parent, "CoolingSteam", at.X, at.Y, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#f4efe6"))
	e.LightInfluence = 1
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.7), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(1.2, 4)
	e.Lifetime = NumberRange.new(2, 3.4)
	e.Rate = 7
	e.Speed = NumberRange.new(1.5, 2.6)
	e.SpreadAngle = Vector2.new(14, 14)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = vent
end

local function parkOwn(f: Folder)
	local m = ownCar
	ownCar = nil
	if not m then
		return
	end
	m.Name = "OwnCar"
	local C = Trip.COOL
	local floor = town(C.a, C.b, C.y, C.yaw)
	m:PivotTo(floor)
	-- (On its wheels, nose out, whatever its pivot was in the player's hands.)
	local cf, size = m:GetBoundingBox()
	local long = if size.X > size.Z * 1.2 then math.pi / 2 else 0
	m:PivotTo(floor * CFrame.Angles(0, long, 0) * CFrame.new(0, floor.Y - (cf.Y - size.Y / 2), 0))
	m.Parent = f
	steam(f, floor * CFrame.new(0, 3.2, 5.5))
	local block = Instance.new("Part")
	block.Name = "OwnCarBlock"
	block.Size = Vector3.new(6, 4, 14)
	block.CFrame = floor * CFrame.new(0, 2, 0)
	block.Transparency = 1
	block.Anchored = true
	block.CastShadow = false
	block.Parent = f
end

local function makeLoans(f: Folder)
	table.clear(loans)
	for _, l in Trip.LOANS do
		local at = town(l.a, l.b, 0, l.yaw)
		-- (nil until the model's been through its first publish: the prompt still stands there.)
		local m = WorldLife.trafficCar(l.model, l.color)
		if m then
			m.Name = `Loan{l.id}`
			m:PivotTo(at)
			m.Parent = f
		end
		local anchor = SandKit.anchor(f, "LoanSpot", at.X, at.Y + 4, at.Z)
		local prompt = SandKit.prompt(anchor, "Borrow", l.name, Trip.LOAN_REACH)
		prompt.Triggered:Connect(function()
			send("borrow", l.id)
		end)
		loans[l.id] = { model = m, prompt = prompt }
	end
end

-- The one they're driving isn't parked there too.
local function showLoans()
	local mine = player:GetAttribute("Rental")
	local driving = player:GetAttribute("Driving") == true
	for id, l in loans do
		local out = driving and mine == id
		if l.model then
			l.model.Parent = if out then nil else bounds
		end
		l.prompt.Enabled = not driving
	end
end

local function enter()
	there = true
	lastThrough = -1
	leaving = 0
	makeBounds()
	local f = bounds :: Folder
	parkOwn(f)
	makeLoans(f)
	keptClock = ClockShift.frozen
	-- (Always a clear summer's evening there, as on Mango Key: no snow, rain or today's fireworks.)
	DayNight.tropic = true
end

local function leave()
	there = false
	ClockShift.frozen = keptClock
	keptClock = nil
	DayNight.tropic = player:GetAttribute("OnIsland") == true
	closeRing(homeRing)
	homeRing = nil
	table.clear(loans)
	if bounds then
		bounds:Destroy()
		bounds = nil
	end
end

local SUMMER = 200 * 86400000 -- a day in July, for the sky's own calendar

-- Sets the player down at `cf` (a character's: facing -z) once the server has them on foot, behind
-- the light `f`; `after` once it clears.
local function land(cf: CFrame, f: Frame?, ensure: (() -> ())?, after: () -> ())
	task.spawn(function()
		local t0 = os.clock()
		while player:GetAttribute("Driving") == true and os.clock() - t0 < 3 do
			task.wait()
		end
		local c = player.Character
		if c then
			local ok, err = pcall(CheckpointWarp.place, c, cf, ensure, 5)
			if not ok then
				warn("Velora 1955: landing:", err)
			end
			local cam = workspace.CurrentCamera
			if cam then
				cam.CFrame = cf * CFrame.new(0, 4, 13)
			end
		end
		task.wait(0.35)
		SandKit.unflash(f)
		jumping = false
		after()
	end)
end

local flashFrame: Frame? = nil
local quick = 0 -- how fast they've just been going, in the Tomorrow
local function go()
	jumping = true
	SandKit.sfx("sparkle")
	flashFrame = SandKit.flash(LIGHT, GO_FADE)
	task.delay(GO_FADE + 0.05, function()
		ownCar = copyCar()
		send("in")
		-- (No word back: clear the light and leave them on the road.)
		task.delay(4, function()
			if jumping and player:GetAttribute("InPast") ~= true then
				SandKit.unflash(flashFrame)
				flashFrame = nil
				jumping = false
			end
		end)
	end)
end

local function arrived()
	local A = Trip.ARRIVE
	local cf = town(A.a, A.b, A.y + 3.2, A.yaw + math.pi)
	local f = flashFrame
	flashFrame = nil
	land(cf, f, makeBounds, function()
		PlaceBanner.show("Velora, 1955", Past.clock(PastClient._now()), "🕰️", true)
		task.delay(5, function()
			if there and player:GetAttribute("Driving") ~= true then
				SandKit.toast("Your car needs to cool down. Borrow one of these to look round town 🚗")
			end
		end)
		-- (Something to come back for, once its mystery's solved: client/PastCards.)
		task.delay(12, function()
			if there and player:GetAttribute("PastCardsOut") == true then
				local Cards = require(Shared:WaitForChild("PastCards")) :: any
				local n = Cards.count(Cards.decode(player:GetAttribute(Cards.ATTR)))
				if n < Cards.TOTAL then
					SandKit.toast(if n == 0 then `{Cards.TOTAL} vintage postcards are hidden round town ✉️` elseif n == Cards.TOTAL - 1 then "One last postcard is hidden round town ✉️" else `{Cards.TOTAL - n} more postcards are hidden round town ✉️`)
				end
			end
		end)
	end)
end

-- Home in the Tomorrow at 155, the mystery solved: by the statue in Old Town, and what else has
-- changed pointed out.
local solved = false
local function homeSolved()
	local x, y, z, yaw = OldTown.home()
	land(CFrame.new(x, y + 3.2, z) * CFrame.Angles(0, yaw + math.pi, 0), flashFrame, nil, function()
		PlaceBanner.show("Velora, today", "The Tomorrow never vanished", "✨", true)
	end)
	flashFrame = nil
end

local function home()
	if solved then
		solved = false
		homeSolved()
		return
	end
	local at = roadFrame(Trip.HOME, 3.6)
	land(at, flashFrame, nil, function()
		SandKit.toast("Back in today's Velora. Your car's yours again: call it whenever you like 🚗")
	end)
	flashFrame = nil
end

PastClient._now = function(): number
	return workspace:GetServerTimeNow()
end

-- ---- Each frame -----------------------------------------------------------------------------------

local function drive(dt: number, now: number)
	local root = rootOf()
	if not root then
		return
	end
	local u, v = Metro.toCity(root.Position.X, root.Position.Z)
	local driving = player:GetAttribute("Driving") == true
	if not Route55.inside(u, v, 20) then
		lastS = nil
		if opened then
			closeRing(opened.ring)
			opened = nil
		end
		return
	end
	local s = Route55.where(u, v) :: number
	local speed = if driving then math.abs(CarDrive.speed()) else 0
	local before = lastS
	lastS = s
	if s > Route55.SIGN - 700 then
		board(math.floor(speed * Route55.MPH + 0.5), now)
	end
	if driving and before and not opened and not jumping then
		local fast, mph = Route55.passed(before, s, speed)
		if fast then
			opened = { at = now, ring = ring(roadFrame(Route55.RING, 17)) }
			send("go")
			SandKit.sfx("rescue.rumble")
		elseif fast == false and now - told > 6 then
			told = now
			SandKit.toast(Trip.short(mph))
		end
	end
	local o = opened
	if o then
		stepRing(o.ring, dt, 1)
		if o.ok == false then
			closeRing(o.ring)
			opened = nil
		elseif s > Route55.RING - 14 and o.ok and not jumping then
			go()
		elseif now - o.at > 8 and not jumping then
			closeRing(o.ring)
			opened = nil
		end
	elseif driving and s > Route55.SAND then
		CarDrive.setSpeed(CarDrive.speed() * Route55.drag(s) ^ dt)
	end
end

local function evening(dt: number)
	local t = PastClient._now()
	local through = Past.through(t)
	-- (Five to midnight for someone at the end of the mystery, whatever the hour: client/PastRun.)
	local late = player:GetAttribute("PastLate") == true
	ClockShift.frozen = clock.nextPhaseAt(Past.phase(if late then Past.LOOP * 0.99 else t), SUMMER)
	if through < lastThrough - 0.5 and not jumping and not late then
		-- Midnight: the evening starts over, behind a breath of the same light.
		local f = SandKit.flash(LIGHT, 0.6)
		task.delay(0.8, function()
			SandKit.unflash(f)
			SandKit.toast("The evening starts over: it's 7 o'clock again 🕖")
		end)
	end
	lastThrough = through
	showLoans()
	PastFilm.step(t)
	local root = rootOf()
	if not root or jumping then
		return
	end
	local a, b = Past.toTown(root.Position.X, root.Position.Z)
	-- The ring under BACK TO TODAY, turning whenever they're near enough to see it.
	local near = math.abs(a - Trip.GATE.a) < 320
	if near and not homeRing then
		homeRing = ring(town(Trip.GATE.a + 14, 0, 17, -math.pi / 2))
	elseif homeRing and a < Trip.GATE.a - 360 then
		closeRing(homeRing)
		homeRing = nil
	end
	if homeRing then
		stepRing(homeRing, dt, 1)
	end
	-- (In the Tomorrow it only opens at speed: the best of the last moments, as the server sees it.)
	local herself = player:GetAttribute("Rental") == Trip.TOMORROW.id and player:GetAttribute("Driving") == true
	quick = if herself then math.max(CarDrive.speed(), quick - 40 * dt) else 0
	local open = Trip.atGate(a, b) and a > Trip.GATE.a + 6 and os.clock() - leaving > 3
	if open and herself and quick * Route55.MPH < Route55.NEED then
		leaving = os.clock()
		SandKit.toast(Trip.slow(math.floor(quick * Route55.MPH + 0.5)))
	elseif open then
		leaving = os.clock()
		jumping = true
		SandKit.sfx("sparkle")
		flashFrame = SandKit.flash(LIGHT, GO_FADE)
		task.delay(GO_FADE + 0.05, function()
			send("back")
			task.delay(4, function()
				if jumping and there then
					SandKit.unflash(flashFrame)
					flashFrame = nil
					jumping = false
				end
			end)
		end)
	end
end

function PastClient.step(dt: number)
	if player:GetAttribute("InPast") == true then
		if there then
			evening(dt)
		end
	else
		drive(dt, os.clock())
	end
end

function PastClient.start()
	if not Past.OPEN then
		return
	end
	local remotes = ReplicatedStorage:WaitForChild("Cartopia")
	local e = remotes:WaitForChild("Past", 30) :: RemoteEvent?
	if not e then
		return
	end
	event = e
	e.OnClientEvent:Connect(function(action: string, _id: string, result: string)
		if action == "go" and opened then
			opened.ok = result == "ok"
		elseif action == "borrow" and result == "far" then
			SandKit.toast("Come a little closer to the car 🚗")
		elseif action == "back" and result == "home" then
			solved = true
		elseif action == "back" and result ~= "ok" then
			SandKit.unflash(flashFrame)
			flashFrame = nil
			jumping = false
		end
	end)
	local function moved()
		local now = player:GetAttribute("InPast") == true
		if now and not there then
			if opened then
				closeRing(opened.ring)
				opened = nil
			end
			enter()
			arrived()
		elseif not now and there then
			local through = jumping
			leave()
			if through then
				home()
			end
		end
	end
	Farmland.onBuilt(function(tag: string, _lod: string, model: Model)
		local screen = tag == "past:drivein" and model:FindFirstChild("ScreenFace", true)
		if screen and screen:IsA("BasePart") then
			PastFilm.attach(screen)
		end
	end)
	player:GetAttributeChangedSignal("InPast"):Connect(moved)
	moved()
	RunService.Heartbeat:Connect(PastClient.step)
end

return PastClient
