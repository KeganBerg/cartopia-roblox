--!strict
-- What a fast car stirs up behind it: the season's leaves, petals or blown snow curling round in the
-- air it drags along, and a thin haze of dust off the road (shared/SpeedFeel says what and how much).
-- It starts at a brisk pace and builds with the speed. The bits are flung out to the sides and slip
-- away under this player's chase camera, small and thin, so the road is always there to see, for a
-- driver behind too. Off the road, client/DustFx throws up the ground itself and only the bits show.
--
-- Not indoors, in tunnels, under the sea or in the air; leaves and dust lie flat in the wet. Phones
-- and low graphics get fewer, and only for their own car. Nothing with Reduce Motion on.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local SkyImages = require(Shared:WaitForChild("Models"):WaitForChild("SkyImages")) :: any
local SpeedFeel = require(Shared:WaitForChild("SpeedFeel"))
local season = require(Shared:WaitForChild("Game"):WaitForChild("scene_season")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Motion = require(script.Parent:WaitForChild("Motion"))
local SkyExtras = require(script.Parent:WaitForChild("SkyExtras")) :: any
local TownWeather = require(script.Parent:WaitForChild("TownWeather")) :: any

local SpeedWake = {}

local TAIL = 6.5 -- studs from a car's middle to just past its back end
local LOOK = 0.2 -- seconds between looks at what's under and over the car
local NEAR = 150 -- another player's car past this stirs up nothing here
local ROOF = 26 -- studs: a ceiling lower than this is a tunnel or a garage
local DRAG = 0.62 -- how much of the car's speed the air behind it has

type Stream = { e: ParticleEmitter, rate: number, dry: boolean, dust: boolean }
type Wake = { parts: { Part }, streams: { Stream }, what: SpeedFeel.Wake, at: number, turn: number, on: boolean, road: boolean, low: boolean }
local wakes: { [string]: Wake } = {}

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true
ray.IgnoreWater = false

-- Whether loose, dry things lie flat here just now (rain, wet roads or falling snow).
local function damp(): (boolean, boolean)
	if DayNight.desert or DayNight.tropic or DayNight.raceFog ~= nil then
		return false, false
	end
	local w = TownWeather.last and TownWeather.last.weather
	if not w then
		return false, false
	end
	local wet = (tonumber(w.rain) or 0) > 0.05 or (tonumber(w.wet) or 0) > 0.25
	return wet, wet or (tonumber(w.snow) or 0) > 0.05
end

local function place(): string?
	return if DayNight.desert then "desert" elseif DayNight.tropic then "island" elseif DayNight.snowcrest then "snow" else nil
end

local function base(parent: Part): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Front
	e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence = 1
	e.LightEmission = 0
	e.Parent = parent
	return e
end

local function bits(parent: Part, k: SpeedFeel.Bits, i: number): ParticleEmitter?
	-- (Not till its picture is known: it's tried again.)
	local id = SkyExtras.image(SkyImages.fliers and SkyImages.fliers[k.picture], true)
	if not id then
		return nil
	end
	local e = base(parent)
	e.Name = k.picture
	e.Texture = id
	e.Color = ColorSequence.new(Color3.fromHex(k.colours[i]))
	e.Size = NumberSequence.new(k.size, k.size * 0.7)
	e.SpreadAngle = Vector2.new(13, 13)
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Drag = 1.3
	e.Acceleration = Vector3.new(0, -k.fall, 0)
	e.RotSpeed = NumberRange.new(-k.tumble, k.tumble)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	return e
end

local function dust(parent: Part, colours: { string }): ParticleEmitter
	local e = base(parent)
	e.Name = "RoadDust"
	-- (stormpuff is soft all round; smokehaze's lit rim shows as pale ovals on the road.)
	local pic = AuraTextures.stormpuff
	if pic and pic.id ~= 0 then
		Pictures.set(e, "Texture", pic.id)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	end
	e.ZOffset = 1
	e.Color = ColorSequence.new(Color3.fromHex(colours[1]), Color3.fromHex(colours[2]))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8, 0.2),
		NumberSequenceKeypoint.new(1, 2.4, 0.4),
	})
	e.SpreadAngle = Vector2.new(10, 10)
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Drag = 1.8
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.9),
		NumberSequenceKeypoint.new(0.6, 0.93),
		NumberSequenceKeypoint.new(1, 1),
	})
	return e
end

-- Whatever's in the air already lives out its moment.
function SpeedWake.drop(key: string)
	local w = wakes[key]
	if not w then
		return
	end
	wakes[key] = nil
	for _, s in w.streams do
		s.e.Rate = 0
	end
	task.delay(1.5, function()
		for _, p in w.parts do
			p:Destroy()
		end
	end)
end

local function make(key: string, what: SpeedFeel.Wake): Wake?
	local parts: { Part }, streams: { Stream } = {}, {}
	local low = Detail.low()
	for i = 1, 2 do
		local p = Instance.new("Part")
		p.Name = "SpeedWake"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(0.6, 0.6, 0.6)
		parts[i] = p
		for _, k in what.bits do
			local e = bits(p, k, i)
			if not e then
				for _, made in parts do
					made:Destroy()
				end
				return nil
			end
			table.insert(streams, { e = e, rate = k.rate / 2 * (if low then 0.45 else 1), dry = k.dry, dust = false })
		end
		table.insert(streams, { e = dust(p, what.dust), rate = if low then 12 else 28, dry = false, dust = true })
	end
	for _, p in parts do
		p.Parent = workspace
	end
	local w: Wake = { parts = parts, streams = streams, what = what, at = -math.huge, turn = 0, on = false, road = false, low = low }
	wakes[key] = w
	return w
end

-- One car this frame. cf: its avatar's root (its nose along -Z); going: the way it's moving.
local function stir(key: string, cf: CFrame, going: Vector3, speed: number, dt: number, own: { Instance })
	local much = SpeedFeel.wake(speed)
	if much <= 0 or DayNight.indoor ~= nil or CarDrive.medium ~= nil or Motion.reduced() then
		SpeedWake.drop(key)
		return
	end
	local what = SpeedFeel.wakeOf(season.SEASON, place())
	local w = wakes[key]
	if w and (w.what ~= what or w.low ~= Detail.low() or not w.parts[1].Parent) then
		SpeedWake.drop(key)
		w = nil
	end
	w = w or make(key, what)
	if not w then
		return
	end
	local now = os.clock()
	if now - w.at > LOOK then
		w.at = now
		ray.FilterDescendantsInstances = own
		local down = workspace:Raycast(cf.Position, Vector3.new(0, -8, 0), ray)
		w.on = down ~= nil and down.Material ~= Enum.Material.Water and workspace:Raycast(cf.Position, Vector3.new(0, ROOF, 0), ray) == nil
		w.road = down ~= nil and down.Instance ~= workspace.Terrain
		local wet, lying = damp()
		for _, s in w.streams do
			local shown = w.on and not wet and not (s.dry and lying) and (w.road or not s.dust)
			s.e.Rate = if shown then s.rate * much else 0
			local v = speed * DRAG
			s.e.Speed = NumberRange.new(v * 0.8, v * 1.15)
		end
	end
	if not w.on then
		return
	end
	w.turn = (w.turn + SpeedFeel.ROLL_RATE * dt) % (2 * math.pi)
	-- (The root rides about 3 studs up.)
	local behind = cf.Position - cf.LookVector * TAIL - Vector3.new(0, 2.6, 0)
	local tail = CFrame.lookAt(behind, behind + going)
	local spin = 5 + 6 * much
	for i, side in { -1, 1 } do
		-- (Half a turn apart, so the two sides don't beat together.)
		local x, y, vx, vy = SpeedFeel.roll(w.turn + (if side > 0 then math.pi * 0.7 else 0), side)
		local from = tail * Vector3.new(x, y, 0)
		local move = tail:VectorToWorldSpace(Vector3.new(vx * spin + side * 3, vy * spin + 2, -speed * DRAG))
		w.parts[i].CFrame = CFrame.lookAt(from, from + move)
	end
end

-- Another player's car this frame, `dist` studs from the camera (client/OtherCars).
function SpeedWake.other(key: string, cf: CFrame, vel: Vector3, dist: number, dt: number, character: Instance)
	local speed = vel.Magnitude
	if dist > NEAR or speed < SpeedFeel.FROM or Detail.low() then
		SpeedWake.drop(key)
		return
	end
	stir(key, cf, vel / speed, speed, dt, { character })
end

-- This player's own car, one frame.
function SpeedWake.step(dt: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and root and CarDrive.isActive()) then
		SpeedWake.drop("me")
		return
	end
	-- (Carried round a loop or up a wall, there's no road to stir.)
	local cf = root.CFrame
	local speed = if cf.UpVector.Y > 0.8 then CarDrive.speed() else 0
	stir("me", cf, (CFrame.Angles(0, CarDrive.slip(), 0) * cf.LookVector), speed, dt, { character })
end

function SpeedWake.start()
	RunService.Heartbeat:Connect(SpeedWake.step)
end

return SpeedWake
