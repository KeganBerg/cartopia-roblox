--!strict
-- The crater jump on the player's own screen (shared/CraterJump has the track, shared/IslandJump draws it):
-- off the kicker at the car's own speed, over the lava and down the far track, or short of it into the lake.
-- Any car that goes in the lake, however it got there, melts (client/CarMelt); the real one is already whole
-- in the car park by then, and that's where they drive on from.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jump = require(Shared:WaitForChild("CraterJump")) :: any
local Eruption = require(Shared:WaitForChild("Eruption")) :: any
local Island = require(Shared:WaitForChild("Island")) :: any
local Temple = require(Shared:WaitForChild("IslandTemple")) :: any
local Melt = require(Shared:WaitForChild("CarMelt")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local CarMelt = require(script.Parent.CarMelt) :: any
local EruptionShow = require(script.Parent.EruptionShow) :: any
local Motion = require(script.Parent.Motion) :: any
local SandKit = require(script.Parent.SandKit) :: any

local CraterJump = {}

local player = Players.LocalPlayer
local V = Island.VOLCANO
local LIP = Jump.LIP
local AHEAD = Vector3.new(LIP.tx, 0, LIP.tz)
local LIP_AT = Vector3.new(LIP.x, LIP.y, LIP.z)
local ACROSS = Vector3.new(LIP.tz, 0, -LIP.tx)

local HIGH = AHEAD * -19 + Vector3.new(0, 19, 0) -- where the camera is as it lands

-- At p, looking along `way`.
local function facing(p: Vector3, way: Vector3): CFrame
	return CFrame.lookAt(p, p + way)
end

local busy = false
local kit: any = nil -- the copy that'll melt, got ready on the run-up
local kitOf: Model? = nil
local before: number? = nil -- how far past the lip the car was last frame

local function drop()
	if kit then
		CarMelt.finish(kit)
		kit, kitOf = nil, nil
	end
end

-- Under the wheels of what the player's in, facing its way (nil: not driving).
local function stand(): (CFrame?, BasePart?, number)
	local _, root, humanoid = SandKit.body()
	if not root or not humanoid or not CarDrive.isActive() then
		return nil, nil, 0
	end
	local up = humanoid.HipHeight + root.Size.Y / 2
	return root.CFrame * CFrame.new(0, -up, 0), root, up
end

local function getReady()
	local drawn = CarDrive.drawn()
	if drawn and kitOf ~= drawn then
		drop()
		local at = stand()
		if at then
			kit, kitOf = CarMelt.ready(drawn, at), drawn
		end
	end
end

local function done()
	CarDrive.showCam, CarDrive.showBlend = nil, 0
end

-- Notices wait till it's over (client/Notices, as for the other leaps).
local function hush(on: boolean)
	if on then
		player:SetAttribute("Leaping", true)
	elseif player:GetAttribute("Leaping") == true then
		player:SetAttribute("Leaping", nil)
	end
end

local function over()
	busy = false
	before = nil
	done()
	drop()
	hush(false)
end

-- Into the lake, the car's nose down at `from`, going `ahead` and falling at `down` studs a second.
local function sink(from: CFrame, ahead: number, down: number, short: boolean)
	busy = true
	hush(true)
	getReady()
	local melting = kit
	local _, root, up = stand()
	local lake = EruptionShow.lakeY or from.Y
	local look = Vector3.new(from.LookVector.X, 0, from.LookVector.Z)
	look = if look.Magnitude > 0.05 then look.Unit else AHEAD
	-- (Kept off the crater's wall: it goes on a few lengths from here.)
	local at = facing(Vector3.new(from.X, lake, from.Z), look)
	local cars = {}
	for _, p in Players:GetPlayers() do
		local r = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			table.insert(cars, { x = r.Position.X, z = r.Position.Z })
		end
	end
	local x, y, z, dx, dz = Eruption.parking(Eruption.parkAt(cars))
	local home = facing(Vector3.new(x, y + up, z), Vector3.new(dx, 0, dz))
	if not melting or not root then
		CarDrive.place(home)
		over()
		return
	end
	local big = CarMelt.begin(melting, at, math.clamp(ahead, 8, 120), math.clamp(down, 12, 70)).big
	CarDrive.place(home)
	SandKit.sfx("rescue.rumble")
	SandKit.play("boost", 0.45, 0.4)
	CarDrive.shake(math.min(1, 0.55 * big))
	local t, left = 0, false
	local still = Motion.reduced()
	local far = math.max(0.9, melting.long / 17)
	CarDrive.carry = function(dt: number, body: BasePart): boolean
		t += dt
		body.CFrame = home
		body.AssemblyLinearVelocity = Vector3.zero
		body.AssemblyAngularVelocity = Vector3.zero
		local s = CarMelt.step(melting, at, t)
		-- Round it slowly from its nose, closer as it goes, always from the crater's open side.
		local k = if still then 0.5 else Melt.smooth(0, Melt.TIME, t)
		local middle = at * CFrame.new(0, 0, -Melt.at(melting.hit, t))
		local inward = at:VectorToObjectSpace(Vector3.new(V.x, 0, V.z) - Vector3.new(at.X, 0, at.Z))
		local side = if inward.X >= 0 then 1 else -1
		local a = side * (1.15 - 0.75 * k)
		local r = (27 - 5 * k) * far
		local eye = middle * Vector3.new(math.sin(a) * r, 7 + 2.5 * k, -math.cos(a) * r)
		CarDrive.showCam = CFrame.lookAt(eye, Vector3.new(middle.X, lake + 1.6, middle.Z) + Vector3.new(0, math.max(0, s.Y - lake) * 0.3, 0))
		CarDrive.showBlend = 1
		if t > Melt.TIME - 0.45 and not left then
			left = true
			local fade = SandKit.flash("#1a0d08", 0.4)
			task.delay(0.75, function()
				SandKit.unflash(fade)
			end)
		end
		if t < Melt.TIME + 0.1 then
			return true
		end
		over()
		SandKit.toast(if short then "Too slow! Hit it faster 🔥" else "Your car melted! Here it is, good as new 🔥")
		return false
	end
	task.spawn(function()
		-- (Out of the car half way: nothing's left behind.)
		while busy do
			task.wait(0.3)
			if busy and (CarDrive.carry == nil or not CarDrive.isActive()) then
				CarDrive.carry = nil
				over()
			end
		end
	end)
end

-- Off the lip.
local function leap(speed: number)
	local _, root, up = stand()
	if not root then
		return
	end
	busy = true
	hush(true)
	local f = Jump.flight(speed)
	local clears = Jump.clears(speed)
	local off = (root.CFrame.Position - LIP_AT):Dot(ACROSS)
	local side = not Motion.reduced()
	SandKit.play("boost", 0.8, 0.35)
	local t = 0
	CarDrive.carry = function(dt: number, body: BasePart): boolean
		t = math.min(t + dt, f.time)
		local x, y, z, pitch = Jump.flightAt(f, t)
		-- (Eased in to the middle of the far track on the way over.)
		local o = off * (if clears then 1 - 0.6 * Melt.smooth(0, 1, t / f.time) else 1)
		local p = Vector3.new(x, y, z) + ACROSS * o
		local stood = facing(p, AHEAD) * CFrame.Angles(pitch * 0.75, 0, 0)
		body.CFrame = stood * CFrame.new(0, up, 0)
		body.AssemblyLinearVelocity = Vector3.zero
		body.AssemblyAngularVelocity = Vector3.zero
		if side then
			-- From beside it and above, the lava under it, and behind again as it comes down.
			local k = t / f.time
			local eye = p + ACROSS * (25 - 4 * k) + AHEAD * (22 - 32 * k) + Vector3.new(0, 15 - 2 * k + 20 * math.sin(math.pi * k), 0)
			if clears then
				eye = eye:Lerp(p + HIGH, Melt.smooth(0.55, 1, k))
			end
			CarDrive.showCam = CFrame.lookAt(eye, p)
			CarDrive.showBlend = Melt.smooth(0, 0.14, k)
		end
		if t < f.time then
			return true
		end
		if not clears then
			CarDrive.carry = nil
			sink(stood, f.along, -(f.vy - Jump.PULL * t), true)
			return true
		end
		-- (Kept high behind it down the far track, which the chase camera would be under, till it's on the road.)
		local since = 0
		local c: RBXScriptConnection
		c = RunService.RenderStepped:Connect(function(step)
			since += step
			local now = stand()
			if since > 1.7 or not now or busy or not side then
				c:Disconnect()
				if not busy then
					done()
				end
				return
			end
			CarDrive.showCam = CFrame.lookAt(now.Position + HIGH, now.Position)
			CarDrive.showBlend = 1 - Melt.smooth(0.7, 1.7, since)
		end)
		CarDrive.setSpeed(math.max(40, speed * 0.8))
		CarDrive.shake(0.7)
		SandKit.play("step", 0.6, 0.5)
		SandKit.sfx("win")
		busy, before = false, nil
		drop()
		hush(false)
		SandKit.toast("You jumped the volcano! 🌋")
		return false
	end
	task.delay(f.time + 1.5, function()
		if busy and CarDrive.carry == nil and not CarDrive.isActive() then
			over()
		end
	end)
end

function CraterJump._step()
	if busy then
		return
	end
	local at = stand()
	if not at or CarDrive.carry or math.abs(at.X - V.x) > 200 or math.abs(at.Z - V.z) > 200 then
		before = nil
		if kit then
			drop()
		end
		return
	end
	local p = at.Position - LIP_AT
	local along, across = p:Dot(AHEAD), p:Dot(ACROSS)
	local speed = CarDrive.speed()
	local on = math.abs(across) < Jump.WIDE + 1 and math.abs(p.Y) < 7
	if on and before and before < 0 and along >= 0 and along < 25 and speed > 3 then
		leap(speed)
		return
	end
	before = if on then along else nil
	-- On the run-up: the melting copy's made now, while there's time.
	if on and along > -75 or (at.Y > Island.EMBER_PARK.y + 4 and along < 0 and along > -140 and math.abs(across) < 90) then
		getReady()
	end
	-- Or in the lake by any other way.
	local lake, r = EruptionShow.lakeY, EruptionShow.lakeR
	if lake and at.Y < lake + 1.2 and at.Y > lake - 6 and (at.X - V.x) ^ 2 + (at.Z - V.z) ^ 2 < (r - 3) ^ 2 and not Temple.inShaft(at.X, at.Y + 3, at.Z) then
		local _, root = SandKit.body()
		sink(at, speed, if root then -root.AssemblyLinearVelocity.Y else 20, false)
	end
end

function CraterJump.start()
	RunService.Heartbeat:Connect(CraterJump._step)
end

return CraterJump
