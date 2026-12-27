--!strict
-- The way out of the Temple of the Stone Serpent on the player's screen (shared/SerpentCoil is the
-- place, server/Serpent the judge): the Basilisk coming up through the shaft's floor, the walls that
-- shut across the road behind you, the time left, and the leap off the pyramid to the landing glade.
-- The same shape as client/SerpentTraps (which says what a room is given); client/Serpent calls it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Serpent = require(Shared:WaitForChild("Serpent")) :: any
local Rooms = require(Shared:WaitForChild("SerpentRooms")) :: any
local Places = require(Shared:WaitForChild("ValleyPlaces")) :: any
local Temple = require(Shared:WaitForChild("ValleyTemple")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Motion = require(script.Parent.Motion) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Drive = {}

local player = Players.LocalPlayer
local C = Rooms.COIL
local RISE = 3.4 -- seconds the lift takes
local DEEP = 11 -- and how far down it starts

type Api = { model: Model, frame: CFrame, uid: number, ask: (string, string?) -> (), back: (any, string) -> (), open: (string?) -> (), busy: () -> boolean }
type Gate = { list: { any }, at: CFrame, t: number }

local api: Api? = nil
local lift: { any } = {}
local car: Model? = nil
local carUp = 0 -- its middle over its wheels
local hole: Part? = nil
local prompt: ProximityPrompt? = nil
local risen: number? = nil -- how far up the lift is (nil: not started)
local gates: { [number]: Gate } = {}
local running = false
local along = 0
local timer: any = nil

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function dust(at: Vector3, colour: string, count: number, size: number)
	local a = SandKit.anchor(workspace, "TempleDust", at.X, at.Y, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex(colour))
	e.LightEmission = 0.1
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(size * 0.5, size)
	e.Lifetime = NumberRange.new(0.8, 1.5)
	e.Rate = 0
	e.Speed = NumberRange.new(6, 14)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Drag = 2
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Parent = a
	e:Emit(count)
	task.delay(2.2, function()
		a:Destroy()
	end)
end

-- ---- The lift ----------------------------------------------------------------------------------------

local function liftAt(k: number)
	local a = api
	if not a then
		return
	end
	local y = 0.08 - DEEP * (1 - ease(k))
	SandKit.shift(lift, a.frame * CFrame.new(C.CAR.u, y, C.CAR.v))
	if car then
		car:PivotTo(a.frame * CFrame.new(C.CAR.u, y + 0.05 + carUp, C.CAR.v) * CFrame.Angles(0, C.CAR.yaw, 0))
	end
	if hole and k >= 1 then
		hole:Destroy()
		hole = nil
	end
	if prompt then
		prompt.Enabled = k >= 1 and not running
	end
end

-- The Basilisk on its lift (its model may still be on its way just after joining: asked for again).
local function showCar(a: Api)
	task.spawn(function()
		for _ = 1, 40 do
			if api ~= a or running or car then
				return
			end
			local ok, m = pcall((require(script.Parent.DesertHQ) :: any).build, CFrame.identity, "basilisk")
			if ok and m then
				carUp = m:GetPivot().Position.Y
				m.Name = "Basilisk"
				m.Parent = a.model
				car = m
				local eye = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
				if eye then
					SandKit.glow(eye :: BasePart, "#6dffb8", 26, 1.4)
				end
				liftAt(risen or 0)
				return
			end
			task.wait(1.5)
		end
	end)
end

local function clearGates()
	for _, g in gates do
		for _, b in g.list do
			b.part:Destroy()
		end
	end
	table.clear(gates)
end

-- ---- The drive --------------------------------------------------------------------------------------------

local function vale(): any
	return require(script.Parent.Vale) :: any
end
local again = false -- they'd leapt it before this drive (no prize card this time, so a word instead)
local function stop()
	running = false
	if timer then
		timer = nil
		vale().hideTimer()
	end
	RaceLock.set("serpent", nil)
end
local function start()
	local a = api
	if not a then
		return
	end
	running, along = true, 0
	again = Serpent.decode(player:GetAttribute("Serpent") :: string?).out
	clearGates()
	if car then
		car:Destroy()
		car = nil
	end
	risen = 1
	liftAt(1)
	local hud = SandKit.hud()
	if hud then
		timer = vale().showTimer(hud, "THE WALLS ARE CLOSING", string.format("%.1f", C.TIME))
	end
	RaceLock.set("serpent", function()
		a.ask("leave")
	end, true) -- (straight away: no time for a question with the walls closing, and a new try is free)
	SandKit.sfx("unlock")
	SandKit.sfx("rescue.rumble")
end

-- ---- The leap ----------------------------------------------------------------------------------------------

-- The blind doorway's slabs, thrown out ahead of the car.
local function burst()
	local L = Places.LAUNCH
	local at = CFrame.new(L.x, L.y + 3, L.z) * CFrame.Angles(0, L.yaw, 0)
	dust(at.Position, "#cfc6a4", 26, 16)
	local parts = {}
	for i = 1, 9 do
		local p = Instance.new("Part")
		p.Name = "ThrownStone"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Size = Vector3.new(3 + i % 3 * 1.6, 2.4 + i % 2 * 1.8, 1.6)
		p.Color = Color3.fromHex(if i % 4 == 0 then Temple.JADE[1] else Temple.STONE[i % 4 + 1])
		p.Material = Enum.Material.Limestone
		p.Parent = workspace
		parts[i] = { p = p, v = Vector3.new((i - 7) * 5, 16 + i % 4 * 7, -44 - i % 3 * 14), s = (i % 3 - 1) * 5 + 1.5 }
	end
	local t = 0
	local c: RBXScriptConnection
	c = RunService.Heartbeat:Connect(function(dt)
		t += dt
		for _, q in parts do
			q.p.CFrame = at * CFrame.new(q.v * t + Vector3.new(0, -48 * t * t, 0)) * CFrame.Angles(q.s * t, q.s * 0.7 * t, 0)
			q.p.Transparency = math.clamp((t - 0.9) / 0.4, 0, 1)
		end
		if t > 1.3 then
			c:Disconnect()
			for _, q in parts do
				q.p:Destroy()
			end
		end
	end)
end

-- While they're in the air nothing else comes up: the prize card (Popups/SecretPrize) and the notices
-- (client/Notices) wait for this player attribute to go.
local function hush(on: boolean)
	-- (The prize card goes first: "landed" lets it up, and a moment later the notices.)
	if not on and player:GetAttribute("Leaping") == true then
		player:SetAttribute("Leaping", "landed")
		task.delay(0.6, function()
			if player:GetAttribute("Leaping") == "landed" then
				player:SetAttribute("Leaping", nil)
			end
		end)
	elseif on then
		player:SetAttribute("Leaping", true)
	end
end

local function leap(fade: Frame?)
	local _, root, humanoid = SandKit.body()
	if not root or not humanoid then
		SandKit.unflash(fade)
		hush(false)
		return
	end
	local L, B, over = Places.LAUNCH, Places.LANDING, Places.LEAP.time
	local up = humanoid.HipHeight + root.Size.Y / 2
	CarDrive.place(CFrame.new(L.x, L.y + up, L.z) * CFrame.Angles(0, L.yaw, 0))
	burst()
	SandKit.unflash(fade)
	SandKit.play("boost", 0.8, 0.35)
	SandKit.sfx("rescue.rumble")
	local t = 0
	local side = not Motion.reduced()
	local function done()
		CarDrive.showCam, CarDrive.showBlend = nil, 0
	end
	CarDrive.carry = function(dt: number, body: BasePart): boolean
		t += dt / over
		local k = math.min(t, 1)
		local x, y, z, pitch = Places.leapAt(k)
		local at = CFrame.new(x, y + up, z) * CFrame.Angles(0, L.yaw, 0)
		-- (Levelling out for the landing.)
		body.CFrame = at * CFrame.Angles(pitch * 0.8 * math.clamp((1 - k) / 0.12, 0, 1), 0, 0)
		body.AssemblyLinearVelocity = Vector3.zero
		body.AssemblyAngularVelocity = Vector3.zero
		if side then
			-- Seen from beside it, out over the river, then from behind again as it comes down.
			local eye = at * Vector3.new(34 - 8 * k, 5, -26 + 20 * k)
			CarDrive.showCam = CFrame.lookAt(eye, at.Position + Vector3.new(0, 1, 0))
			CarDrive.showBlend = 1 - ease((k - 0.6) / 0.3)
		end
		if k < 1 then
			return true
		end
		done()
		CarDrive.setSpeed(46)
		CarDrive.shake(0.7)
		dust(Vector3.new(B.x, B.y + 1, B.z), "#b9a57a", 24, 12)
		SandKit.play("step", 0.6, 0.5)
		SandKit.sfx("win")
		-- (A moment to roll to a stop, then the prize.)
		task.delay(1.4, hush, false)
		if again then
			SandKit.toast("You leapt the river again! 🐍")
		end
		return false
	end
	-- (Out of the car, or gone, half way over: nothing's left holding the camera.)
	task.delay(over + 1.5, function()
		if CarDrive.carry == nil or not CarDrive.isActive() then
			CarDrive.carry = nil
			done()
		end
	end)
end

local function won()
	hush(true)
	task.delay(12, hush, false) -- (whatever happens on the way)
	SandKit.sfx("sparkle")
	local fade = SandKit.flash("#fff6d8", 0.35)
	task.spawn(function()
		-- (The server sets the car down in the doorway under the fade.)
		local L = Places.LAUNCH
		for _ = 1, 80 do
			task.wait(0.05)
			local _, root = SandKit.body()
			if root and (root.Position - Vector3.new(L.x, L.y, L.z)).Magnitude < 60 then
				local ok, err = pcall(leap, fade)
				if not ok then
					warn("Temple: leap:", err)
					CarDrive.carry = nil
					SandKit.unflash(fade)
					hush(false)
				end
				return
			end
		end
		SandKit.unflash(fade)
		hush(false)
	end)
end

-- ---- What client/Serpent calls -------------------------------------------------------------------------------

function Drive.dress(a: Api)
	api = a
	running, risen, along = false, nil, 0
	table.clear(gates)
	lift = SandKit.parts(Rooms.coilLift(), a.frame * CFrame.new(0, -DEEP, 0), a.model)
	local h = Instance.new("Part")
	h.Name = "LiftWell"
	h.Shape = Enum.PartType.Cylinder
	h.Size = Vector3.new(0.1, 26.6, 26.6)
	h.Color = Color3.fromHex("#0c0a07")
	h.Material = Enum.Material.SmoothPlastic
	h.Anchored = true
	h.CastShadow = false
	h.CanCollide, h.CanQuery, h.CanTouch = false, false, false
	h.CFrame = a.frame * CFrame.new(C.CAR.u, 0.12, C.CAR.v) * CFrame.Angles(0, 0, math.pi / 2)
	h.Parent = a.model
	hole = h
	local w = a.frame * CFrame.new(C.CAR.u, 4, C.CAR.v)
	local p = SandKit.prompt(SandKit.anchor(a.model, "WheelSpot", w.X, w.Y, w.Z), "Take the wheel", "The Basilisk", 17)
	p.Enabled = false
	p.Triggered:Connect(function()
		if not running and not a.busy() and SandKit.afoot() then
			a.ask("wake")
		end
	end)
	prompt = p
	liftAt(0)
	showCar(a)
end

function Drive.clear()
	stop()
	api, car, hole, prompt, risen = nil, nil, nil, nil, nil
	lift = {}
	table.clear(gates)
end

function Drive.answer(action: string, _arg: string, result: string)
	if action == "wake" then
		SandKit.toast(if result == "far" then "Step up to the car first" else "It won't start. Try again")
	elseif action == "escape" then
		if result == "go" then
			start()
			return
		end
		stop()
		if result == "won" then
			won()
			return
		end
		SandKit.sfx("error")
		local fade = SandKit.flash("#17120a", 0.35)
		task.delay(1.2, function()
			clearGates()
			local a = api
			if a then
				showCar(a)
				liftAt(1)
			end
			SandKit.unflash(fade)
			SandKit.toast(if result == "late" then "The wall shut first. Take the wheel and try again" else "The Basilisk is back on its lift. Take the wheel to try again")
		end)
	end
end

function Drive.step(dt: number, u: number, y: number, v: number, now: number)
	local a = api
	if not a then
		return
	end
	-- The lift comes up as they walk in.
	if risen == nil then
		if v > 16 and (car or v > 40) then
			risen = 0
			SandKit.sfx("rescue.rumble")
			SandKit.toast("The floor is opening...")
		end
	elseif risen < 1 then
		risen = math.min(1, risen + dt / RISE)
		liftAt(risen)
		if risen >= 1 then
			SandKit.sfx("unlock")
			dust((a.frame * CFrame.new(C.CAR.u, 1, C.CAR.v)).Position, "#cfc6a4", 16, 9)
		end
	end
	if not running then
		return
	end
	local ends = player:GetAttribute("SerpentRun")
	if type(ends) ~= "number" then
		return
	end
	along = math.max(along, Rooms.coilAlong(u, y - 3, v))
	local t = now - (ends - C.TIME)
	local q = timer
	if q then
		local left = math.clamp(ends - now, 0, C.TIME)
		Ui.setText(q.time, string.format("%.1f", left))
		q.time.TextColor3 = if left < 10 then Color3.fromHex("#ff8a80") else Color3.new(1, 1, 1)
		q.big.Visible = t < 1.2
		q.fill.Size = UDim2.fromScale(math.clamp(along / C.END, 0.04, 1), 1)
	end
	-- The walls: each sliding out of the shaft's side as its time comes.
	for k = 1, C.GATES do
		local s, when = Rooms.coilGate(k)
		local e = (t - when + C.SHUT) / C.SHUT
		if e <= 0 then
			break
		end
		local g = gates[k]
		if not g then
			local gu, gy, gv, yaw = Rooms.coilRoad(s)
			local at = a.frame * CFrame.new(gu, gy - 0.4, gv) * CFrame.Angles(0, yaw, 0)
			-- (Its own +x is toward the shaft's middle: it starts out inside the wall.)
			local list = SandKit.parts(Rooms.coilWall(k), at * CFrame.new(-C.HALF * 2 - 3, 0, 0), a.model)
			for _, b in list do
				b.part.CanCollide = false
			end
			g = { list = list, at = at, t = 0 }
			gates[k] = g
			local d = math.abs(along - s)
			if d < 26 then
				SandKit.play("step", 0.45, 0.35 * (1 - d / 30))
			end
			-- (The ones far below have done their job.)
			local old = gates[k - 5]
			if old then
				for _, b in old.list do
					b.part:Destroy()
				end
				old.list = {}
			end
		end
		if g.t < 1 then
			g.t = math.min(1, e)
			SandKit.shift(g.list, g.at * CFrame.new((-C.HALF * 2 - 3) * (1 - ease(g.t)), 0, 0))
			if g.t >= 1 then
				for _, b in g.list do
					b.part.CanCollide = b.solid
				end
				if math.abs(along - s) < 14 then
					CarDrive.shake(0.3)
				end
			end
		end
	end
end

return Drive
