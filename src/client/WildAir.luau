--!strict
-- The air out in the open country and on the meadow: a few glints of blown snow, petals, pollen,
-- fireflies or leaves (shared/WildAirLook) drifting on the breeze round the player, so the land
-- isn't still between the trees. Off over streets and yards (only over the land's own Terrain),
-- under a roof, underground, in races, in the places with a season of their own, in rain and
-- snowfall, and with Reduce Motion on. A couple of dozen specks in view on a PC, a handful on phones,
-- nothing that fills the screen: they start past the camera's reach and are too small to hide a road.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local season = require(Shared:WaitForChild("Game"):WaitForChild("scene_season")) :: any
local weather = require(Shared:WaitForChild("Game"):WaitForChild("weather")) :: any
local SkyImages = require(Shared:WaitForChild("Models"):WaitForChild("SkyImages")) :: any
local Look = require(Shared:WaitForChild("WildAirLook"))
local ClockShift = require(script.Parent:WaitForChild("ClockShift")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local SkyExtras = require(script.Parent:WaitForChild("SkyExtras")) :: any

local WildAir = {}

local SPAN = 110 -- studs across the box it drifts in
local LOOK = 0.5 -- seconds between looks at where the player is
local LEAD = 0.9 -- seconds ahead of a moving camera the box sits
local HIGH = 70 -- the camera this far over the ground is looking down on the land: nothing to see

local area: Part? = nil
local emitters: { ParticleEmitter } = {}
local made: string? = nil

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true

-- Whether this player asked for less motion.
function WildAir.calm(): boolean
	local me = Players.LocalPlayer
	local pick = me and me:GetAttribute("ReduceMotion")
	if type(pick) == "boolean" then
		return pick
	end
	local ok, on = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and on == true
end

-- The open land's height under the camera, or nil where none of this belongs.
local function openLand(at: Vector3): number?
	if DayNight.desert or DayNight.tropic or DayNight.snowcrest or DayNight.indoor ~= nil or DayNight.raceFog ~= nil then
		return nil
	end
	local character = Players.LocalPlayer.Character
	ray.FilterDescendantsInstances = if character then { character } else {}
	local down = workspace:Raycast(at, Vector3.new(0, -HIGH, 0), ray)
	if not down or down.Instance ~= workspace.Terrain then
		return nil
	end
	if workspace:Raycast(at, Vector3.new(0, 80, 0), ray) then
		return nil
	end
	return down.Position.Y
end

local function build(name: string)
	local k = Look.KINDS[name]
	local id = SkyExtras.image(SkyImages.fliers and SkyImages.fliers[k.picture], true) -- (the next look tries again)
	if not id then
		return
	end
	local box = area
	if not box or not box.Parent then
		local p = Instance.new("Part")
		p.Name = "WildAir"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Parent = workspace
		area = p
		box = p
	end
	for _, e in emitters do
		-- (What's in the air already drifts on till it's gone.)
		e.Enabled = false
		task.delay(10, e.Destroy, e)
	end
	table.clear(emitters);
	(box :: Part).Size = Vector3.new(SPAN, k.top, SPAN)
	local low = Detail.low()
	for _, c in k.colours do
		local e = Instance.new("ParticleEmitter")
		e.Texture = id
		e.Color = ColorSequence.new(Color3.fromHex(c))
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(25, 25)
		e.Speed = NumberRange.new(math.abs(k.fall) * 0.7, math.abs(k.fall) * 1.3)
		e.Lifetime = NumberRange.new(k.life * 0.7, k.life)
		e.Rate = (if low then k.low else k.rate) / #k.colours
		e.Size = NumberSequence.new(k.size, k.size * 0.35)
		e.Rotation = NumberRange.new(0, 360)
		local tumble = k.tumble or 0
		e.RotSpeed = NumberRange.new(-tumble, tumble)
		e.Drag = 0.7
		e.LightInfluence = 1 - k.glow
		e.LightEmission = k.glow * 0.6
		if k.blink then
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.1),
				NumberSequenceKeypoint.new(0.35, 0.95),
				NumberSequenceKeypoint.new(0.55, 0.1),
				NumberSequenceKeypoint.new(0.75, 0.95),
				NumberSequenceKeypoint.new(0.88, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			})
		else
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.15),
				NumberSequenceKeypoint.new(0.8, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		e.Enabled = false
		e.Parent = box
		table.insert(emitters, e)
	end
	made = name
end

local lastAt: Vector3? = nil

-- One look round, `t` seconds in.
function WildAir.look(t: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local at = cam.CFrame.Position
	local before = lastAt or at
	lastAt = at
	local w = weather.weatherNow()
	local name = Look.kind(season.SEASON, clock.nightAmount(clock.dayPhase(ClockShift.now())))
	local amount = if name and not WildAir.calm() then Look.amount(w.rain, w.snow, w.haze) else 0
	local ground = if amount > 0 then openLand(at) else nil
	if name and ground and made ~= name then
		build(name)
	end
	local on = ground ~= nil and made == name
	local k = name and Look.KINDS[name]
	local box = area
	if on and box and k then
		local step = at - before
		if step.Magnitude > 200 then
			step = Vector3.zero -- (a warp, not a drive)
		end
		local flat = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		local ahead = if flat.Magnitude > 0.01 then flat.Unit * (SPAN * 0.38) else Vector3.zero
		local middle = at + ahead + step * (LEAD / LOOK)
		box.CFrame = CFrame.new(middle.X, (ground :: number) + k.top / 2 + 1, middle.Z)
		local breeze = Look.gust(t, w.wind) * k.sway
		for _, e in emitters do
			-- (Drag settles it to the wind's own speed.)
			e.Acceleration = Vector3.new(breeze, -k.fall, breeze * 0.4) * e.Drag
		end
	end
	for _, e in emitters do
		if e.Enabled ~= on then
			e.Enabled = on
		end
	end
end

function WildAir.start()
	local t, since = 0, LOOK
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		since += dt
		if since >= LOOK then
			since = 0
			WildAir.look(t)
		end
	end)
end

return WildAir
