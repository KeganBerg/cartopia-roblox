--!strict
-- While Mount Ember erupts (shared/Eruption) the whole of Mango Key feels it: soft grey ash drifting down
-- round you, and the sky gone a dark, smoky orange (client/DayNight: `ash` for the air and the sun, its
-- place grade for the colours). In over the first seconds of an eruption, out as the road clears. Not
-- under a roof or underground, and a third of the flakes on phones. client/Eruption steps it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number } }
local Eruption = require(Shared:WaitForChild("Eruption")) :: any
local Places = require(Shared:WaitForChild("Places")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Detail = require(script.Parent.Detail) :: any

local Ash = {}
Ash.RATE, Ash.RATE_LOW = 75, 25
local GRADE = { tint = Color3.fromHex("#ffd9bf"), saturation = -0.06 }
local UP, WIDE = 24, 110
local IN, OUT = 14, 22 -- seconds

-- How much of it's in the air, 0 to 1.
function Ash.amount(unix: number): number
	local st = Eruption.state(unix)
	if st.phase ~= "on" then
		return 0
	end
	local k = math.clamp(st.t / IN, 0, 1) * math.clamp((Eruption.OVER - 2 - st.t) / OUT, 0, 1)
	return k * k * (3 - 2 * k)
end

local cloud: BasePart? = nil
local flakes: ParticleEmitter? = nil
local function build(): ParticleEmitter
	local p = Instance.new("Part")
	p.Name = "AshFall"
	p.Size = Vector3.new(WIDE, 1, WIDE)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Name = "Ash"
	local own = AuraTextures.ashflake
	if own and own.id ~= 0 then
		Pictures.set(e, "Texture", own.id)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	end
	e.Color = ColorSequence.new(Color3.fromHex("#b9b1aa"), Color3.fromHex("#8d8580"))
	e.LightEmission, e.LightInfluence = 0, 0.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34, 0.16), NumberSequenceKeypoint.new(1, 0.34, 0.16) })
	-- (Turning over as it comes down: now broad, now edge on.)
	e.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, -0.9), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(0.75, -0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.15), NumberSequenceKeypoint.new(0.85, 0.15), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(7, 9)
	e.Speed = NumberRange.new(3.5, 5.5)
	e.SpreadAngle = Vector2.new(24, 24)
	e.Acceleration = Vector3.new(0.25, 0, 0.15)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-50, 50)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.LockedToPart = false
	e.Enabled = false
	e.Parent = p
	p.Parent = workspace
	cloud, flakes = p, e
	return e
end

local player = Players.LocalPlayer
local looked, covered = 0, false
local shown, graded = 0, false
-- near: they're on the island. Every frame there, now and then off it.
function Ash.step(unix: number, near: boolean)
	local cam = workspace.CurrentCamera
	local k = if near and cam then Ash.amount(unix) else 0
	if k <= 0 and shown <= 0 then
		return
	end
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	if k > 0 and os.clock() - looked > 0.5 then
		looked = os.clock()
		local filter = RaycastParams.new()
		filter.FilterType = Enum.RaycastFilterType.Exclude
		filter.FilterDescendantsInstances = if player.Character then { player.Character } else {}
		covered = DayNight.indoor ~= nil or Places.underground(eye.X, eye.Y, eye.Z) or workspace:Raycast(eye, Vector3.new(0, 60, 0), filter) ~= nil
	end
	shown = k
	DayNight.ash = k
	if graded ~= (k > 0.25) then
		graded = k > 0.25
		DayNight.setPlace("eruption", if graded then GRADE else nil)
	end
	local e = flakes or build()
	local yes = k > 0.05 and not covered
	if e.Enabled ~= yes then
		e.Enabled = yes
	end
	if yes then
		local rate = math.round((if Detail.low() then Ash.RATE_LOW else Ash.RATE) * k)
		if e.Rate ~= rate then
			e.Rate = rate
		end
		-- (Out ahead of where they're looking: most of it falls in view.)
		local look = (cam :: Camera).CFrame.LookVector * Vector3.new(1, 0, 1)
		local ahead = if look.Magnitude > 0.05 then look.Unit * (WIDE * 0.3) else Vector3.zero;
		(cloud :: BasePart).CFrame = CFrame.new(eye + ahead + Vector3.new(0, UP, 0))
	end
end

return Ash
