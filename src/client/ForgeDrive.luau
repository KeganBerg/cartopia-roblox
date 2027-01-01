--!strict
-- The way out of the Ember Forge on the player's screen (shared/ForgeTunnel is the place, server/Forge the
-- judge): the Caldera glowing on its cradle, the lava coming up the tube behind it, the time left, the
-- leap out of the hillside over the Coast Road, and the splash that sets it to black glass.
-- The same shape as client/ForgeWorks (which says what a room is given); client/Forge calls it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Forge = require(Shared:WaitForChild("Forge")) :: any
local Rooms = require(Shared:WaitForChild("ForgeRooms")) :: any
local Places = require(Shared:WaitForChild("ForgePlaces")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Motion = require(script.Parent.Motion) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Drive = { long = true }

local player = Players.LocalPlayer
local T = Rooms.TUBE

type Api = { model: Model, frame: CFrame, uid: number, ask: (string, string?) -> (), back: (any, string) -> (), open: (string?) -> (), busy: () -> boolean }

local api: Api? = nil
local car: Model? = nil
local prompt: ProximityPrompt? = nil
local running = false
local along = 0
local timer: any = nil
local STRIPS, DEEP = 9, 11 -- the lava behind its front, in slabs this long
local lava: { { part: BasePart, back: number, ball: boolean, seed: number } } = {}
local LUMPS = 24 -- in the rolling front


local function dust(at: Vector3, colour: string, count: number, size: number, glow: number?)
	local a = SandKit.anchor(workspace, "ForgeDust", at.X, at.Y, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex(colour))
	e.LightEmission = glow or 0.1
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

-- ---- The lava behind them -------------------------------------------------------------------------------

local function pour(a: Api)
	local function part(name: string, ball: boolean, colour: string, material: Enum.Material, back: number, seed: number)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Color = Color3.fromHex(colour)
		p.Material = material
		p.CFrame = CFrame.new(0, -4000, 0)
		p.Parent = a.model
		table.insert(lava, { part = p, back = back, ball = ball, seed = seed })
		return p
	end
	for k = 0, STRIPS - 1 do
		part("FloodLava", false, Rooms.LAVA, Enum.Material.CrackedLava, k * DEEP + DEEP / 2, k)
	end
	-- (The front: broken crust and cracked melt tumbling over and over, right across the tube.)
	for k = 0, LUMPS - 1 do
		local p = part("FloodFront", true, if k % 5 == 2 then "#2f2320" elseif k % 2 == 0 then "#ff8a2c" else "#ff6a1c", if k % 5 == 2 then Enum.Material.Basalt else Enum.Material.CrackedLava, 0, k)
		local z = k * 0.618 % 1
		p.Size = Vector3.new(5 + 3 * z, 3.6 + 2.2 * (k * 0.37 % 1), 4 + 2 * (k * 0.81 % 1))
		if k % 12 == 5 then
			SandKit.glow(p, "#ff7a2a", 38, 2)
		end
		if k % 3 == 0 then
			local e = Instance.new("ParticleEmitter")
			e.Name = "Fire"
			e.Texture = "rbxasset://textures/particles/fire_main.dds"
			e.Color = ColorSequence.new(Color3.fromHex("#ffd070"), Color3.fromHex("#ff4a10"))
			e.LightEmission = 1
			e.Size = NumberSequence.new(5, 1.5)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.5, 0.9)
			e.Rate = 14
			e.Speed = NumberRange.new(5, 11)
			e.SpreadAngle = Vector2.new(35, 35)
			e.Rotation = NumberRange.new(0, 360)
			e.Parent = p
		end
	end
end
local function flood(at: number?)
	local a = api
	if not a then
		return
	end

	local now = os.clock()
	local parts, cfs = {}, {}
	for _, q in lava do
		local v = (at or -999) - q.back
		local cf = CFrame.new(0, -4000, 0)
		if at and v > -6 and v < T.LONG then
			local u, y = Rooms.tube(math.max(v, T.HALL))
			local yaw, climb = Rooms.tubeWay(math.max(v, T.HALL + 1))
			if v < T.HALL then
				u, y, yaw, climb = 0, 0, 0, 0
			end
			local half = if v < T.HALL then 40 else T.HALF + 1
			local on = a.frame * CFrame.new(u, y, v) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-climb, 0, 0)
			if q.ball then
				-- (Each rolls over and over, the heap of them never flat.)
				local x = ((q.seed + 0.5) / LUMPS * 2 - 1) * half * 0.94
				local z = q.seed * 0.618 % 1
				-- (Up out of the back, over the top, down the face and under.)
				local roll = ((now * 0.75 + q.seed * 0.381) % 1) * math.pi * 1.2
				local high = 5.6 + 2.4 * z
				cf = on * CFrame.new(x, math.sin(roll) * high - 0.4, -math.cos(roll) * 4.4 - 1) * CFrame.Angles(roll * 1.4, z * 6, z * 2)
			else
				q.part.Size = Vector3.new(half * 2 + 3, 7, DEEP / math.cos(yaw) + 3)
				cf = on * CFrame.new(0, 0.6 + math.min(q.back / DEEP, 3) * 0.8 + math.sin(now * 3 + q.seed) * 0.3, 0)
			end
		end
		table.insert(parts, q.part)
		table.insert(cfs, cf)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- The Caldera on its cradle (its model may still be on its way just after joining: asked for again).
local function showCar(a: Api)
	task.spawn(function()
		for _ = 1, 40 do
			if api ~= a or running or car then
				return
			end
			local ok, m = pcall((require(script.Parent.DesertHQ) :: any).build, CFrame.identity, "caldera")
			if ok and m then
				m:PivotTo(a.frame * CFrame.new(T.CAR.u, 0.2 + m:GetPivot().Position.Y, T.CAR.v) * CFrame.Angles(0, T.CAR.yaw, 0))
				m.Name = "Caldera"
				m.Parent = a.model
				car = m
				-- (The soft dark under it.)
				local under = SandKit.anchor(m, "CarShade", 0, 0, 0)
				under.Size = Vector3.new(24, 0.05, 15)
				under.CFrame = a.frame * CFrame.new(T.CAR.u, 0.24, T.CAR.v) * CFrame.Angles(0, T.CAR.yaw + math.pi / 2, 0)
				;(require(script.Parent.LavaFlow) :: any).shade(under)
				local eye = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
				if eye then
					SandKit.glow(eye :: BasePart, "#ff7a2a", 30, 2.4)
				end
				return
			end
			task.wait(1.5)
		end
	end)
end

-- ---- The drive --------------------------------------------------------------------------------------------

local function vale(): any
	return require(script.Parent.Vale) :: any
end
local again = false -- they'd made it out before this drive (no prize card this time, so a word instead)
local function stop()
	running = false
	if timer then
		timer = nil
		vale().hideTimer()
	end
	RaceLock.set("forge", nil)
end
local function start()
	local a = api
	if not a then
		return
	end
	running, along = true, 0
	again = Forge.decode(player:GetAttribute("Forge") :: string?).out
	flood(nil)
	if car then
		car:Destroy()
		car = nil
	end
	if prompt then
		prompt.Enabled = false
	end
	local hud = SandKit.hud()
	if hud then
		timer = vale().showTimer(hud, "THE LAVA IS COMING", string.format("%.1f", T.TIME))
	end
	RaceLock.set("forge", function()
		a.ask("leave")
	end, true) -- (straight away: no time for a question with the lava coming, and a new try is free)
	SandKit.sfx("unlock")
	SandKit.sfx("rescue.rumble")
end

-- ---- The leap ----------------------------------------------------------------------------------------------

-- The last of the rock, thrown out ahead of the car.
local function burst()
	local L = Places.LAUNCH
	local at = CFrame.new(L.x, L.y + 3, L.z) * CFrame.Angles(0, L.yaw, 0)
	dust(at.Position, "#5a4a42", 26, 16)
	dust(at.Position, "#ff8a3a", 12, 9, 0.8)
	local parts = {}
	for i = 1, 16 do
		local hot = i % 4 == 0
		local p = Instance.new("Part")
		p.Name = "ThrownRock"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Size = Vector3.new(2 + i % 3 * 1.4, 1.8 + i % 2 * 1.6, 1.8 + i % 5 * 0.5)
		p.Color = Color3.fromHex(if hot then "#ff7a1c" elseif i % 2 == 0 then "#3d3734" else "#2f2a28")
		p.Material = if hot then Enum.Material.CrackedLava else Enum.Material.Basalt
		-- (Broken lumps, not boxes.)
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = p
		p.Parent = workspace
		parts[i] = { p = p, v = Vector3.new((i - 8.5) * 4.2, 16 + i % 5 * 7, -40 - i % 3 * 15), s = (i % 3 - 1) * 5 + 1.5 }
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

-- Into the sea: water thrown up all round, then the steam off it.
local function splashDown(at: Vector3)
	for k = 1, 4 do
		local a = SandKit.anchor(workspace, "ForgeSplash", at.X + ({ -5, 5, 0, 0 })[k], at.Y + 0.6, at.Z + ({ 0, 0, -7, 7 })[k])
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#f4fbff"), Color3.fromHex("#bfe3f0"))
		e.LightEmission = 0.4
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(2.4, 7)
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Rate = 0
		e.Speed = NumberRange.new(34, 62)
		e.SpreadAngle = Vector2.new(24, 24)
		e.Acceleration = Vector3.new(0, -70, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.Parent = a
		e:Emit(18)
		local s = e:Clone()
		s.Size = NumberSequence.new(6, 20)
		s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) })
		s.Lifetime = NumberRange.new(2, 3.2)
		s.Speed = NumberRange.new(5, 11)
		s.Acceleration = Vector3.new(0, 7, 0)
		s.Rate = 12
		s.Parent = a
		task.delay(2.6, function()
			s.Enabled = false
		end)
		task.delay(6, function()
			a:Destroy()
		end)
	end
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

local ashore: () -> () = function() end -- (out of the car, onto the beach: the server does it)
local function leap(fade: Frame?)
	local _, root, humanoid = SandKit.body()
	if not root or not humanoid then
		SandKit.unflash(fade)
		hush(false)
		return
	end
	local L, B, over = Places.LAUNCH, Places.LANDING, Places.LEAP.time
	local SINK = 2.6 -- seconds in the water before they're on the beach
	local up = humanoid.HipHeight + root.Size.Y / 2
	CarDrive.place(CFrame.new(L.x, L.y + up, L.z) * CFrame.Angles(0, L.yaw, 0))
	burst()
	SandKit.unflash(fade)
	SandKit.play("boost", 0.7, 0.35)
	SandKit.sfx("rescue.rumble")
	local t, wet, hit, leaving = 0, 0, false, false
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
			-- Seen from beside it, the mountain behind, and from the sea as it comes down.
			local eye = at * Vector3.new(36 - 6 * k, 6 - 4 * k, -30 - 12 * k)
			CarDrive.showCam = CFrame.lookAt(Vector3.new(eye.X, math.max(eye.Y, 5), eye.Z), body.Position + Vector3.new(0, 1, 0))
			CarDrive.showBlend = 1
		end
		if k < 1 then
			return true
		end
		-- Down in the water: a dip, a bob, and steam while it sets.
		wet += dt
		if not hit then
			hit = true
			splashDown(Vector3.new(B.x, B.y, B.z))
			CarDrive.shake(0.7)
			SandKit.play("sweep", 0.5, 0.6)
			SandKit.sfx("rescue.rumble")
		end
		body.CFrame = CFrame.new(B.x, B.y + up - 1.4 + math.exp(-wet * 1.6) * math.sin(wet * 5) * -2.6, B.z) * CFrame.Angles(0, L.yaw, 0) * CFrame.Angles(math.sin(wet * 3) * 0.06 * math.exp(-wet * 0.6), 0, math.sin(wet * 2.2) * 0.05)
		if wet > SINK and not leaving then
			leaving = true
			local f = SandKit.flash("#e8f3f6", 0.4)
			task.delay(0.45, ashore)
			task.delay(1.1, function()
				SandKit.unflash(f)
				SandKit.sfx("win")
				task.delay(1, hush, false)
				if again then
					SandKit.toast("Splashdown! You made it out again 🌋")
				end
			end)
		end
		if wet < SINK + 1 then
			return true
		end
		done()
		return false
	end
	-- (Out of the car, or gone, half way over: nothing's left holding the camera.)
	task.delay(over + SINK + 2.5, function()
		if CarDrive.carry == nil or not CarDrive.isActive() then
			CarDrive.carry = nil
			done()
		end
	end)
end

local function won()
	hush(true)
	task.delay(14, hush, false) -- (whatever happens on the way)
	SandKit.sfx("sparkle")
	local fade = SandKit.flash("#ffe0b0", 0.35)
	task.spawn(function()
		-- (The server sets the car down on the hillside under the fade.)
		local L = Places.LAUNCH
		for _ = 1, 80 do
			task.wait(0.05)
			local _, root = SandKit.body()
			if root and (root.Position - Vector3.new(L.x, L.y, L.z)).Magnitude < 60 then
				local ok, err = pcall(leap, fade)
				if not ok then
					warn("Forge: leap:", err)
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

-- ---- What client/Forge calls -----------------------------------------------------------------------------------

function Drive.dress(a: Api)
	api = a
	running, along = false, 0
	ashore = function()
		a.ask("ashore")
	end
	pour(a)
	flood(nil)
	local w = a.frame * CFrame.new(T.CAR.u, 4, T.CAR.v)
	local p = SandKit.prompt(SandKit.anchor(a.model, "WheelSpot", w.X, w.Y, w.Z), "Take the wheel", "The Caldera", 17)
	p.Triggered:Connect(function()
		if not running and not a.busy() and SandKit.afoot() then
			-- (Gone at once, not still on the car as it says DRIVE!; back if the drive didn't start.)
			p.Enabled = false
			task.delay(4, function()
				if prompt == p and not running and car then
					p.Enabled = true
				end
			end)
			a.ask("wake")
		end
	end)
	prompt = p
	showCar(a)
end

function Drive.clear()
	stop()
	api, car, prompt = nil, nil, nil
	table.clear(lava)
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
		local fade = SandKit.flash(if result == "late" then "#ff6a1f" else "#17120a", 0.35)
		task.delay(1.2, function()
			flood(nil)
			local a = api
			if a then
				showCar(a)
				if prompt then
					prompt.Enabled = true
				end
			end
			SandKit.unflash(fade)
			SandKit.toast(if result == "late" then "The lava caught you. Take the wheel and try again" else "The Caldera is back on its cradle. Take the wheel to try again")
		end)
	end
end

function Drive.step(_dt: number, _u: number, _y: number, v: number, now: number)
	if not api or not running then
		return
	end
	local ends = player:GetAttribute("ForgeRun")
	if type(ends) ~= "number" then
		return
	end
	along = math.max(along, v)
	local at = Rooms.flood(now - (ends - T.TIME))
	flood(if at < 0 then nil else at)
	local q = timer
	if q then
		local left = math.clamp(ends - now, 0, T.TIME)
		Ui.setText(q.time, string.format("%.1f", left))
		q.time.TextColor3 = if at > along - 70 then Color3.fromHex("#ff8a80") else Color3.new(1, 1, 1)
		q.big.Visible = now < ends - T.TIME + 1.2
		q.fill.Size = UDim2.fromScale(math.clamp(along / T.END, 0.04, 1), 1)
	end
	if at > along - 26 then
		CarDrive.shake(0.12)
	end
end

return Drive
