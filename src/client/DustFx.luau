--!strict
-- What the back wheels throw up off the road. In the Sundown Badlands: driving fast on the dirt,
-- sand or salt (the rally track, the pan) leaves a soft plume of it hanging behind the car, thicker
-- the faster it goes, tan off the desert floor and pale off the salt. Everywhere else it's lighter
-- and falls back sooner: powder off the snow, brown dust off bare earth, a thin dusting off grass,
-- sand off a beach. Nothing on asphalt or in the air. Kept thin and low, thrown out to the sides, so a driver
-- behind (or this player's own chase camera) always sees the road, as client/DriftFx's smoke.
-- Other players' cars near enough to see get it too (client/OtherCars calls DustFx.other).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local AuraTextures = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Pictures = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Pictures")) :: any

local Wheels = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Wheels")) :: any

local DustFx = {}

local FROM, FULL = 30, 130 -- studs a second: where dust starts and where it's thickest
local LOOK = 0.12 -- seconds between looks at what's under the wheels
local NEAR = 260 -- another player's dust past this isn't drawn

-- What each ground throws up.
-- (Paler than the floor itself: the sand's own colour couldn't be seen against it, Studio 2026-12-26.)
type Loose = { colours: { Color3 }, k: number, heavy: boolean? }
local TAN: Loose = { colours = { Color3.fromHex("#f4e0c0"), Color3.fromHex("#e0c299") }, k = 1 }
local LOOSE: { [Enum.Material]: Loose } = {
	[Enum.Material.Sand] = TAN,
	[Enum.Material.Mud] = TAN,
	[Enum.Material.Ground] = TAN,
	[Enum.Material.Sandstone] = TAN,
	[Enum.Material.Salt] = { colours = { Color3.fromHex("#f6f1e8"), Color3.fromHex("#e6dccb") }, k = 1 },
}

-- And outside the desert (`k`: how much of it, beside the desert's; `heavy`: it drops back to the
-- ground instead of hanging in the air).
local EARTH: Loose = { colours = { Color3.fromHex("#b9a284"), Color3.fromHex("#a08a6e") }, k = 0.6 }
local POWDER: Loose = { colours = { Color3.fromHex("#ffffff"), Color3.fromHex("#e6eef7") }, k = 0.8, heavy = true }
local GRASSY: Loose = { colours = { Color3.fromHex("#b8b08a"), Color3.fromHex("#a39d78") }, k = 0.3 }
local WILD: { [Enum.Material]: Loose } = {
	[Enum.Material.Snow] = POWDER,
	[Enum.Material.Glacier] = POWDER,
	[Enum.Material.Ground] = EARTH,
	[Enum.Material.Mud] = EARTH,
	[Enum.Material.Grass] = GRASSY,
	[Enum.Material.LeafyGrass] = GRASSY,
	[Enum.Material.Sand] = { colours = { Color3.fromHex("#f0e2c0"), Color3.fromHex("#dcc79c") }, k = 0.6, heavy = true },
}

type Plume = { parts: { Part }, emit: { ParticleEmitter }, at: number, on: Loose?, shown: Loose?, low: boolean }
local plumes: { [string]: Plume } = {}
local rayParams = RaycastParams.new()
-- (The desert's ground is terrain; anything built on it, roads' decks and floors, throws none.)
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }
rayParams.IgnoreWater = true

-- Dust strength 0..1 for a speed.
function DustFx.strength(speed: number): number
	return math.clamp((math.abs(speed) - FROM) / (FULL - FROM), 0, 1)
end

local HANGING = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 2, 0.4),
	NumberSequenceKeypoint.new(0.3, 6, 1),
	NumberSequenceKeypoint.new(1, 11, 2),
})
local FALLING = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.8, 0.3),
	NumberSequenceKeypoint.new(0.35, 2.6, 0.7),
	NumberSequenceKeypoint.new(1, 4.4, 1),
})

local function emitter(parent: Part, low: boolean): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Dust"
	local pic = AuraTextures.smokehaze
	if pic and pic.id ~= 0 then
		Pictures.set(e, "Texture", pic.id)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	end
	-- (Drawn a little toward the camera, or the ground it hangs over cuts each puff in half.)
	e.ZOffset = 2
	e.Rate = 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(24, 16)
	e.Speed = NumberRange.new(5, 10)
	e.Lifetime = if low then NumberRange.new(0.8, 1.2) else NumberRange.new(1.2, 2)
	e.Drag = 1.8
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.Rotation = NumberRange.new(-20, 20)
	e.RotSpeed = NumberRange.new(-14, 14)
	e.LightInfluence = 1
	e.LightEmission = 0.1
	e.Size = HANGING
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.08, 0.35),
		NumberSequenceKeypoint.new(0.45, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = parent
	return e
end

local function drop(key: string, after: number)
	local p = plumes[key]
	if not p then
		return
	end
	plumes[key] = nil
	for _, e in p.emit do
		e.Rate = 0
	end
	-- (What's already in the air settles first.)
	task.delay(after, function()
		for _, part in p.parts do
			part:Destroy()
		end
	end)
end

function DustFx.drop(key: string)
	drop(key, 3)
end

local function plumeFor(key: string): Plume
	local p = plumes[key]
	if p and p.parts[1].Parent then
		return p
	end
	local low = Detail.low()
	local parts, emit = {}, {}
	for i = 1, 2 do
		local part = Instance.new("Part")
		part.Name = "DustPlume"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(1.4, 0.6, 1.4)
		part.Parent = workspace
		parts[i] = part
		emit[i] = emitter(part, low)
	end
	local made: Plume = { parts = parts, emit = emit, at = 0, on = nil, shown = nil, low = low }
	plumes[key] = made
	return made
end

-- One car this frame. cf: its avatar root (it faces the car's nose, -Z).
local function plume(key: string, cf: CFrame, speed: number, rig: any)
	local me = Players.LocalPlayer
	local ground = if me and me:GetAttribute("InDesert") == true then LOOSE else WILD
	local k = DustFx.strength(speed)
	if k <= 0 then
		drop(key, 3)
		return
	end
	local p = plumeFor(key)
	local backs: { { x: number, z: number } } = Wheels.backs(rig)
	local now = os.clock()
	if now - p.at > LOOK then
		p.at = now
		local hit = workspace:Raycast((cf * CFrame.new(0, 2, backs[1].z)).Position, Vector3.new(0, -9, 0), rayParams)
		p.on = if hit then ground[hit.Material] else nil
		local on = p.on
		if on and on ~= p.shown then
			p.shown = on
			for _, e in p.emit do
				e.Color = ColorSequence.new(on.colours[1], on.colours[2])
				e.Size = if on.heavy then FALLING else HANGING
				e.Speed = if on.heavy then NumberRange.new(9, 17) else NumberRange.new(5, 10)
				e.Acceleration = Vector3.new(0, if on.heavy then -11 else 1.5, 0)
			end
		end
	end
	for i, side in { -1, 1 } do
		local e = p.emit[i]
		local wheel = backs[i]
		if p.on and wheel then
			local from = (cf * CFrame.new(wheel.x, -1.6, wheel.z)).Position
			local dir = cf:VectorToWorldSpace(Vector3.new(side * 0.8, 0.35, 0.5))
			p.parts[i].CFrame = CFrame.lookAt(from, from + dir)
			e.Rate = ((if p.low then 10 else 16) + (if p.low then 16 else 34) * k) * p.on.k
		else
			e.Rate = 0
		end
	end
end

-- Another player's car this frame, `dist` studs from the camera.
function DustFx.other(key: string, cf: CFrame, speed: number, dist: number, rig: any)
	plume(key, cf, if dist < NEAR then speed else 0, rig)
end

function DustFx.start()
	RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and CarDrive.isActive() then
			plume("me", root.CFrame, CarDrive.speed(), CarDrive.wheels())
		else
			drop("me", 3)
		end
	end)
end

return DustFx
