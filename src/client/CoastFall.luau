--!strict
-- What falls on Coast to Coast's racers (client/CoastSky): rain and snow close round the car, splashes on
-- the road ahead, and a sky of cloud over it all. The town's own weather (client/TownWeather) spreads its
-- drops over half a mile, fine from above but all but nothing from a driver's seat (Studio, 2026-12-29:
-- the storm looked dry, under stars). Here they fall in the 200 studs ahead of the camera, and the
-- faster the car goes the more they come at it. Single drops were too thin to see from there as well
-- (the second look): each particle is a picture of a dozen or so (tools/auratex: coastrain, coastsnow), so
-- a couple of hundred make a downpour.
--
-- Cost: two invisible parts, six emitters and one Clouds, made when a race starts and gone when it ends.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CoastRace")) :: any
local clock = require(ReplicatedStorage.Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift)
local TownWeather = require(script.Parent.TownWeather) :: any
local Detail = require(script.Parent.Detail)
local AuraTextures = require(ReplicatedStorage.Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(ReplicatedStorage.Shared:WaitForChild("Pictures")) :: any

local CoastFall = {}

local RAINS, SNOWS = 3, 2 -- emitters: Roblox holds each to 400 a second, 100 on a phone
CoastFall.NEAR = 18 -- studs from the lens nothing comes within
-- Rain's pictures turned the way they fall, or square on to the camera and tilted with the wind.
CoastFall.FACING = false
local WIDE, TALL, DEEP = 230, 130, 200 -- the room it falls in, ahead of the camera
local RAIN_DAY, RAIN_NIGHT = Color3.fromHex("#e6eef6"), Color3.fromHex("#c0cce4")
local SNOW_DAY, SNOW_NIGHT = Color3.new(1, 1, 1), Color3.fromHex("#c3cde0")
local CLOUD_DAY, CLOUD_NIGHT = Color3.fromHex("#a7afbb"), Color3.fromHex("#596175")
local FLASH = Color3.fromHex("#dfe6ff")

export type Fall = { cframe: CFrame, size: Vector3, speed: number, life: number }

-- The plate it falls from, for a camera at `eye` looking along `ahead` (flat): down at `fall` studs a
-- second, sideways at `wind`, at the lens at `rush`. Everything it lets go stays NEAR studs clear.
function CoastFall.plate(eye: Vector3, ahead: Vector3, fall: number, wind: number, rush: number): Fall
	local right = ahead:Cross(Vector3.yAxis)
	local v = -Vector3.yAxis * fall + right * wind - ahead * rush
	local dir = v.Unit
	local sin = rush / math.sqrt(fall * fall + rush * rush)
	local cos = math.sqrt(1 - sin * sin)
	local long = TALL * cos * cos + DEEP * sin * sin -- how far each falls
	local thick = DEEP * cos * cos + TALL * sin * sin -- the plate, the way it leans
	local out = CoastFall.NEAR + long / 2 * sin + thick / 2 * cos
	local middle = eye + ahead * out + Vector3.yAxis * 18
	local top = middle - dir * (long / 2)
	-- The plate's underside faces the way they fall; its width stays square on to the camera.
	local back = right:Cross(-dir).Unit
	return {
		cframe = CFrame.fromMatrix(top, (-dir):Cross(back).Unit, -dir, back),
		size = Vector3.new(WIDE, 1, thick),
		speed = v.Magnitude,
		life = long / v.Magnitude,
	}
end

type Kit = { folder: Folder, sky: Part, road: Part, rain: { ParticleEmitter }, snow: { ParticleEmitter }, splash: ParticleEmitter, clouds: Instance? }
local kit: Kit? = nil

local function holder(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Parent = parent
	return p
end
local function emitter(name: string, parent: Instance, key: string, dir: Enum.NormalId): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	local pic = AuraTextures[key]
	if pic and pic.id ~= 0 then
		Pictures.set(e, "Texture", pic.id)
	end
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = dir
	e.Enabled = false
	e.LightInfluence = 0
	e.Parent = parent
	return e
end

local function build(): Kit
	local folder = Instance.new("Folder")
	folder.Name = "CoastFall"
	local sky, road = holder("FallSky", folder), holder("FallRoad", folder)
	local rain, snow = {}, {}
	for i = 1, RAINS do
		local e = emitter(`Rain{i}`, sky, "coastrain", Enum.NormalId.Bottom)
		e.LockedToPart = true -- (they ride along with the camera: none ever whips through the lens)
		e.Orientation = if CoastFall.FACING then Enum.ParticleOrientation.FacingCamera else Enum.ParticleOrientation.VelocityParallel
		table.insert(rain, e)
	end
	for i = 1, SNOWS do
		local e = emitter(`Snow{i}`, sky, "coastsnow", Enum.NormalId.Bottom)
		e.LockedToPart = true
		e.SpreadAngle = Vector2.new(5, 5)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-14, 14)
		table.insert(snow, e)
	end
	local splash = emitter("Splash", road, "coastsplash", Enum.NormalId.Top)
	splash.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	splash.Speed = NumberRange.new(0.01)
	splash.Lifetime = NumberRange.new(0.16, 0.26)
	splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1.9) })
	folder.Parent = workspace
	-- (Roblox's own clouds: over the stars and the moon, behind every hill.)
	local clouds: Instance? = nil
	local terrain = workspace.Terrain
	if not terrain:FindFirstChildOfClass("Clouds") then
		local c = Instance.new("Clouds")
		c.Name = "CoastClouds"
		c.Enabled = false
		c.Parent = terrain
		clouds = c
	end
	return { folder = folder, sky = sky, road = road, rain = rain, snow = snow, splash = splash, clouds = clouds }
end

local function fade(opacity: number): NumberSequence
	local o = 1 - math.clamp(opacity, 0, 1)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, o), NumberSequenceKeypoint.new(0.9, o), NumberSequenceKeypoint.new(1, 1) })
end

local rushing = 0
-- One frame: w the weather drawn (TownWeather.race, its lightning's flash on it), night 0..1, s how far along the way the car is.
function CoastFall.step(w: any, night: number, s: number, dt: number)
	local k = kit
	local cam = workspace.CurrentCamera
	if not k or not cam then
		return
	end
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	local ahead = if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, -1)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local going = if root and root:IsA("BasePart") then math.max(root.AssemblyLinearVelocity:Dot(ahead), 0) else 0
	rushing += (going - rushing) * math.min(1, dt * 3)
	local low = Detail.phone()
	local flash = w.flash or 0

	local rain, snow = math.clamp(w.rain, 0, 1), math.clamp(w.snow, 0, 1)
	local wet = rain >= snow
	-- Rain leans back by a third or so of the car's speed; the light snow streams at it.
	local f = if wet
		then CoastFall.plate(cam.CFrame.Position, ahead, 160, w.wind * 45, math.min(rushing * 0.55, 130))
		else CoastFall.plate(cam.CFrame.Position, ahead, 24, w.wind * 26, math.min(rushing * 0.7, 140))
	k.sky.CFrame, k.sky.Size = f.cframe, f.size

	for _, e in k.rain do
		e.Enabled = wet and rain > 0.02
		if e.Enabled then
			-- (So many in the air: a drizzle's 90, a storm's 260; about half on a phone.)
			e.Rate = (if low then 50 + 80 * rain else 60 + 200 * rain) / f.life / RAINS
			e.Lifetime = NumberRange.new(f.life * 0.9, f.life)
			e.Speed = NumberRange.new(f.speed)
			e.Size = NumberSequence.new(if low then 30 else 26)
			e.Color = ColorSequence.new(RAIN_DAY:Lerp(RAIN_NIGHT, night))
			e.Transparency = fade(0.5 + 0.25 * rain + 0.2 * flash)
			if CoastFall.FACING then
				e.Rotation = NumberRange.new(-math.deg(math.atan2(w.wind * 45, 160)))
			end
		end
	end
	for _, e in k.snow do
		e.Enabled = not wet and snow > 0.02
		if e.Enabled then
			e.Rate = (if low then 60 + 70 * snow else 70 + 190 * snow) / f.life / SNOWS
			e.Lifetime = NumberRange.new(f.life * 0.9, f.life)
			e.Speed = NumberRange.new(f.speed * 0.9, f.speed * 1.1)
			e.Size = NumberSequence.new(if low then 26 else 22)
			e.Color = ColorSequence.new(SNOW_DAY:Lerp(SNOW_NIGHT, night))
			e.Transparency = fade(0.92)
		end
	end

	-- Splashes on the next stretch of road.
	local e = k.splash
	e.Enabled = wet and rain > 0.1
	if e.Enabled then
		local x0, y0, z0 = C.at(s + 8, -C.LANE)
		local x1, y1, z1 = C.at(s + 150, -C.LANE)
		local a, b = Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)
		k.road.CFrame = CFrame.lookAt((a + b) / 2, b) + Vector3.new(0, 0.6, 0)
		k.road.Size = Vector3.new(44, 0.1, (b - a).Magnitude)
		e.Rate = if low then 100 else 400 * math.min(1, rain * 1.1)
		e.Color = ColorSequence.new(RAIN_DAY:Lerp(RAIN_NIGHT, night * 0.6))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) })
	end

	local clouds = k.clouds :: any
	if clouds then
		-- (Fog hides the stars too; a little short of full, so the cloud keeps its shapes.)
		local cover = math.clamp(math.max(w.cloud * 1.7, (w.mix and w.mix.fog or 0) * 0.9), 0, 0.93)
		clouds.Enabled = cover > 0.03
		clouds.Cover = cover
		clouds.Density = 0.35 + 0.6 * w.cloud
		clouds.Color = CLOUD_DAY:Lerp(CLOUD_NIGHT, night):Lerp(FLASH, math.min(flash * 0.6, 1))
	end
end

local along = 0
function CoastFall.at(s: number)
	along = s
end

function CoastFall.start()
	if kit then
		return
	end
	rushing = 0
	kit = build()
	-- (After TownWeather has worked out this frame's weather.)
	RunService:BindToRenderStep("CoastFall", Enum.RenderPriority.Camera.Value + 3, function(dt)
		local w = TownWeather.race
		if w then
			CoastFall.step(w, clock.nightAmount(clock.dayPhase(ClockShift.now())), along, dt)
		end
	end)
end

function CoastFall.stop()
	local k = kit
	if not k then
		return
	end
	kit = nil
	RunService:UnbindFromRenderStep("CoastFall")
	k.folder:Destroy()
	if k.clouds then
		k.clouds:Destroy()
	end
end

-- The parts it draws with, for the tests.
function CoastFall.kit(): any
	return kit
end

return CoastFall
