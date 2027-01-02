--!strict
-- A car going through the ground fog stirs it (Kegan, 2027-01-02: "make sure its not to aggressive"): soft
-- curls of it peel off each side of the nose, roll outwards as they slide back past the car, and melt into the
-- bank again a length or two behind. (The car drags them along a little: left standing where they were made,
-- they'd be behind the chase camera before anyone saw them.) The bank it goes through thins a little and closes behind it (client/GroundFog's `opening`).
--
--   - Only where fog lies, and only as thick as it lies there: on clear road between the banks there's none.
--     So none in races, indoors, from above or by day in the desert, where there's no fog (DayNight.mist).
--   - Faint, and thrown out to the sides and low: never between this player's own chase camera and the road.
--   - None on a wet road: the tires' spray is there then (client/WetRoads).
--   - Everything eases. Phones and Saver graphics draw this player's own car's only, and thinner.
-- No sound.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FogLook = require(Shared:WaitForChild("FogLook")) :: any
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local GroundFog = require(script.Parent:WaitForChild("GroundFog")) :: any
local TownWeather = require(script.Parent:WaitForChild("TownWeather")) :: any

local FogWake = {}

FogWake.PEAK, FogWake.DUSK = 0.32, 0.25 -- how solid one curl is at most (a bank's puff is 0.68), and how much less at sunset, where they read as tyre smoke (Studio, 2027-01-02)
FogWake.NEAR = 170 -- another player's past this isn't drawn
FogWake.MOST = 3 -- other players' cars with one at once
local RATE, RATE_LOW = 13, 6 -- curls a second off each side at full speed
local LIFE = 1.25 -- seconds one lasts, about
local OUT, UP, BACK = 6, 1, 23 -- studs a second outwards, up, and back along the car

type Side = { part: Part, air: ParticleEmitter, x: number }
type Wake = { sides: { Side }, level: number, shown: number, rate: number, z: number, low: boolean, tint: number }
local wakes: { [string]: Wake } = {}
local folder: Folder? = nil

local function home(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = "FogWake"
	made.Parent = workspace
	folder = made
	return made
end

local function side(x: number): Side
	local p = Instance.new("Part")
	p.Name = "Curl"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.8, 1.6, 1)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fog"
	GroundFog.picture(e)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(7, 4)
	e.Speed = NumberRange.new(BACK * 0.85, BACK * 1.15)
	e.LockedToPart = true
	e.Lifetime = NumberRange.new(LIFE * 0.75, LIFE * 1.25)
	e.Rotation = NumberRange.new(0, 360)
	-- (Each side rolls its own way: outwards along the ground, and up and over.)
	e.RotSpeed = if x < 0 then NumberRange.new(28, 55) else NumberRange.new(-55, -28)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.4, 0.4),
		NumberSequenceKeypoint.new(0.4, 4.6, 0.7),
		NumberSequenceKeypoint.new(1, 7, 1),
	})
	local k = FogWake.PEAK
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 1 - k),
		NumberSequenceKeypoint.new(0.6, 1 - k * 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.ZOffset = 1 -- (a little toward the camera, or the road cuts each one in a line)
	e.LocalTransparencyModifier = 1
	e.Rate = 0
	e.Parent = p
	p.Parent = home()
	return { part = p, air = e, x = x }
end

function FogWake.drop(key: string)
	local w = wakes[key]
	if not w then
		return
	end
	wakes[key] = nil
	for _, s in w.sides do
		s.air.Rate = 0
		task.delay(LIFE * 1.25, s.part.Destroy, s.part)
	end
end

-- One car this frame: `rig` its wheels if they're known, `cf` its avatar root, `dist` from the camera.
function FogWake.car(key: string, rig: any, cf: CFrame, speed: number, dist: number, dt: number)
	local mine, low = key == "me", Detail.low()
	local fog = DayNight.mist
	local at = cf.Position
	local want = 0
	if fog > 0.05 and speed > 0 and (mine or (not low and dist < FogWake.NEAR)) then
		want = FogLook.stir(speed) * (1 - math.clamp(TownWeather.road().wet * 2, 0, 1))
		if want > 0 then
			want *= fog * FogLook.thickness(at.X, at.Z, GroundFog.t, fog)
			if not mine then
				want *= math.clamp((FogWake.NEAR - dist) / 50, 0, 1)
			end
		end
	end
	local w: Wake? = wakes[key]
	if w and (w.low ~= low or not w.sides[1].part.Parent) then
		FogWake.drop(key)
		w = nil
	end
	if not w then
		if want < 0.03 then
			return
		end
		if not mine then
			local n = 0
			for other in wakes do
				n += if other == "me" then 0 else 1
			end
			if n >= FogWake.MOST then
				return
			end
		end
		local wide, back = 0, 0
		for _, s in Wheels.backs(rig) do
			wide, back = math.max(wide, math.abs(s.x)), math.max(back, s.z)
		end
		wide = math.max(wide, 0.6) + 1
		local made: Wake = { sides = { side(-wide), side(wide) }, level = 0, shown = 1, rate = 0, z = back, low = low, tint = -1 }
		wakes[key] = made
		w = made
	end
	local o = w :: Wake
	-- (In over half a second; out slower, so what's hanging there when you brake fades, it doesn't vanish.)
	o.level += (want - o.level) * (1 - math.exp(-dt / (if want > o.level then 0.5 else 1.1)))
	if mine then
		GroundFog.opened, GroundFog.opening = at, math.clamp(o.level, 0, 1)
	end
	if want < 0.01 and o.level < 0.01 then
		if mine then
			GroundFog.opening = 0
		end
		FogWake.drop(key)
		return
	end
	local m = 1 - o.level * (if low then 0.8 else 1) * (1 - FogWake.DUSK * GroundFog.dusk)
	local write = math.abs(m - o.shown) > 0.01
	if write then
		o.shown = m
	end
	-- (Faster leaves as many over the same stretch, up to the most there may be.)
	local rate = if want < 0.01 then 0 else math.round((if low then RATE_LOW else RATE) * math.clamp(speed / FogLook.STIR_FULL, 0.45, 1))
	local c: Color3 = GroundFog.shade
	local tint = math.round(c.R * 100) * 1e6 + math.round(c.G * 100) * 1e3 + math.round(c.B * 100) + math.round(GroundFog.takes * 50) * 1e9
	for _, s in o.sides do
		-- (From just ahead of the doors, looking the way its curls go.)
		local from = cf * Vector3.new(s.x, 0.2, -o.z * 0.7)
		s.part.CFrame = CFrame.lookAt(from, from + cf:VectorToWorldSpace(Vector3.new(math.sign(s.x) * OUT, UP, BACK)))
		if write then
			s.air.LocalTransparencyModifier = m
		end
		if rate ~= o.rate then
			s.air.Rate = rate
		end
		if tint ~= o.tint then
			s.air.Color = ColorSequence.new(c)
			-- (Holding more light than the bank: this near the dark road they were lost at night.)
			s.air.LightInfluence = math.max(0.25, GroundFog.takes ^ 2)
		end
	end
	o.rate, o.tint = rate, tint
end

-- One frame for this player's own car (tools/emulate/fogwake.luau steps it by hand).
function FogWake.step(dt: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and CarDrive.isActive() then
		FogWake.car("me", CarDrive.wheels(), root.CFrame, CarDrive.speed(), 0, dt)
	elseif wakes.me then
		GroundFog.opening = 0
		FogWake.drop("me")
	end
end

-- What's on now, for the emulator's checks and Studio.
function FogWake.state(): any
	return wakes
end

function FogWake.start()
	RunService.Heartbeat:Connect(function(dt: number)
		FogWake.step(math.min(dt, 0.25))
	end)
end

return FogWake
