--!strict
-- Lamplight standing in the fog (Kegan, 2026-12-29: "Volumetric fog"). Roblox has no volumetric fog of
-- its own, so the fog that a street lamp would light is really there: billows of it drifting through
-- the lamplight, from the ground to just over each lamp near you at night, in the lamp's own colour,
-- among the cool, dark banks of client/GroundFog. (Fog sinking from the lamp itself read as steam.)
--
--   - Only while there's fog (GroundFog's amount, DayNight.mist), and swelling as a bank rolls through
--     (FogLook.thickness). So it stands down with the fog: in races, indoors, underground, in wind.
--   - Everything eases and is gone before you walk into it or look down on it.
--   - Phones and Saver graphics get it under fewer lamps, and thinner.
--
-- (Before this, Beams stood in for the lit fog: white cones, headlight streaks and sun shafts. Kegan:
-- "Looks awful". A flat picture of light has no fog in it.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FogLook = require(Shared:WaitForChild("FogLook")) :: any
local DayNight = require(script.Parent:WaitForChild("DayNight")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local GroundFog = require(script.Parent:WaitForChild("GroundFog")) :: any
local Reflections = require(script.Parent:WaitForChild("Reflections")) :: any

local FogLight = {}

-- peak: how solid one billow is; live: how many hang under each lamp; low, high: a lamp's height over the ground, for it to have any
-- (a floor lamp or a tower's has none); count: lamps lit at once.
FogLight.LAMP = { peak = 0.45, reach = 230, low = 8, high = 60, count = 9, countLow = 3, live = 14, liveLow = 6 }
local LIFE = 9 -- seconds a billow lasts, about

type Glow = { part: Part, air: ParticleEmitter, level: number, shown: number }
local folder: Folder? = nil
local lit: { [BasePart]: Glow } = {}
local spare: { Glow } = {}

local function make(): Glow
	local p = Instance.new("Part")
	p.Name = "LampFog"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(22, 1, 22)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fog"
	GroundFog.picture(e)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(180, 0)
	e.Speed = NumberRange.new(0.6, 1.6)
	e.Lifetime = NumberRange.new(LIFE * 0.85, LIFE * 1.15)
	e.Rotation = NumberRange.new(-25, 25)
	e.RotSpeed = NumberRange.new(-1, 1)
	-- (Wide rolls, like the banks it's part of.)
	e.Squash = NumberSequence.new(-0.3)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12, 2), NumberSequenceKeypoint.new(1, 18, 2) })
	local k = FogLight.LAMP.peak
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 1 - k),
		NumberSequenceKeypoint.new(0.6, 1 - k * 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.ZOffset = 0
	e.LightInfluence = 0
	e.LightEmission = 0.2
	e.LocalTransparencyModifier = 1
	e.Enabled = false
	e.Parent = p
	p.Parent = folder
	return { part = p, air = e, level = 0, shown = 1 }
end

function FogLight.step(t: number, dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "FogLight"
		f.Parent = workspace
		folder = f
	end
	local L = FogLight.LAMP
	local fog, eye, low = DayNight.mist, cam.CFrame.Position, Detail.low()
	local lamps, night = Reflections.lamps()
	local keep: { [BasePart]: number } = {}
	if fog > 0.02 and night > 0.02 then
		local n = 0
		for _, p in lamps do
			if n >= (if low then L.countLow else L.count) then
				break
			end
			-- (Not the small lanterns hung on posts and arches: at Snowcrest's gate it lit up the
			-- woodwork, Studio 2026-12-29. "LanternGlass" is the old town's own street lamp.)
			local hung = p.Name ~= "LanternGlass" and string.find(string.lower(p.Name), "lantern", 1, true)
			local g = if hung then nil else Reflections.ground(p)
			local h = if g then p.Position.Y - g else 0
			if h > L.low and h < L.high then
				n += 1
				keep[p] = h
			end
		end
	end
	for p, h in keep do
		if not lit[p] then
			local o = table.remove(spare) or make()
			-- (From the ground to just over the lamp.)
			o.part.Size = Vector3.new(22, h, 22)
			o.part.CFrame = CFrame.new(p.Position - Vector3.new(0, h * 0.45, 0))
			o.air.Color = ColorSequence.new(p.Color)
			o.air.Rate = (if low then L.liveLow else L.live) / LIFE
			o.level, o.shown = 0, 1
			lit[p] = o
		end
	end
	local k = 1 - math.exp(-dt / 0.9)
	for p, o in lit do
		o.level += ((if keep[p] then 1 else 0) - o.level) * k
		if not p.Parent or (not keep[p] and o.level < 0.02) then
			o.air.Enabled = false
			o.air:Clear()
			table.insert(spare, o)
			lit[p] = nil
		else
			local at = p.Position
			local d = eye - at
			local seen = FogLook.coneSeen(math.sqrt(d.X * d.X + d.Z * d.Z), d.Y, L.reach)
			-- (Some fog always hangs under a lamp on a foggy night; a bank rolling by doubles it.)
			local thick = 0.55 + 0.45 * FogLook.thickness(at.X, at.Z, t, fog)
			local m = 1 - FogLook.lampLit(fog) * thick * night * seen * o.level
			if math.abs(m - o.shown) > 0.004 then
				o.shown = m
				o.air.LocalTransparencyModifier = m
			end
			local on = m < 0.99
			if on ~= o.air.Enabled then
				o.air.Enabled = on
				if on then
					o.air:Emit(2)
				end
			end
		end
	end
end

-- What's on now, for the emulator's checks and Studio.
function FogLight.state(): any
	local n = 0
	for _, o in lit do
		n += if o.air.Enabled then 1 else 0
	end
	return { lamps = n, list = lit }
end

function FogLight.start()
	local at = os.clock()
	-- (After GroundFog has set how much fog there is.)
	RunService:BindToRenderStep("FogLight", Enum.RenderPriority.Camera.Value + 4, function(dt: number)
		local ok, err = pcall(FogLight.step, os.clock() - at, math.min(dt, 0.25))
		if not ok then
			warn(`FogLight: {err}`)
			RunService:UnbindFromRenderStep("FogLight")
			if folder then
				folder:Destroy()
			end
		end
	end)
end

return FogLight
