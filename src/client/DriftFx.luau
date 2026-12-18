--!strict
-- What a drift looks like (client/CarDrive, shared/Drift): tyre smoke from both back wheels and
-- dark skid marks left on the road that fade away after a few seconds, plus a tyre squeal. Only
-- while the car is really sliding. Other players' drifts get the same smoke and marks (no
-- squeal) through DriftFx.other, which client/OtherCars calls for cars near enough to see.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any

local DriftFx = {}

local player = Players.LocalPlayer

local BACK = 8.5 -- back wheels, studs behind the car's middle
local SIDE = 4 -- and either side of it
local MARK_STEP = 1.6 -- a new piece of skid mark every this many studs
local MARK_WIDTH = 1.1
local MARK_LIFE = 5 -- seconds a mark stays dark
local MARK_FADE = 2.5 -- then fades away over this long
local MAX_MARKS = 180
local SQUEAL_EVERY = 1.1

local folder: Folder? = nil
type Mark = { part: Part, born: number }
local marks: { Mark } = {}
local nextMark = 1
-- Per car ("me" for this player's, a user id for another player's), per back wheel.
local last: { [string]: Vector3? } = {}
local smokes: { [string]: ParticleEmitter } = {}
local smokeParts: { [string]: Part } = {}
local squealAt = 0
local wasSliding = false

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "DriftMarks"
	f.Parent = workspace
	folder = f
	return f
end

local function smokeFor(i: string): (Part, ParticleEmitter)
	local p = smokeParts[i]
	if p and p.Parent then
		return p, smokes[i]
	end
	p = Instance.new("Part")
	p.Name = "DriftSmoke"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(2, 1, 2)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#eef1f5"))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 10) })
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(1.5, 4)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Acceleration = Vector3.new(0, 2.5, 0)
	e.Drag = 1.5
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Rotation = NumberRange.new(0, 360)
	e.Rate = 0
	e.LightInfluence = 0.7
	e.Parent = p
	p.Parent = getFolder()
	smokeParts[i] = p
	smokes[i] = e
	return p, e
end

-- A flat dark strip on the road from `a` to `b`, sitting just above `normal`'s surface.
local function lay(a: Vector3, b: Vector3, normal: Vector3, strength: number)
	local m = marks[nextMark]
	if not m or not m.part.Parent then
		local p = Instance.new("Part")
		p.Name = "SkidMark"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromHex("#1c1d20")
		p.Parent = getFolder()
		m = { part = p, born = 0 }
		marks[nextMark] = m
	end
	local mark = m :: Mark
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local up = if normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	local along = (b - a).Unit
	-- Lifted a little off the road so it never flickers into it.
	mark.part.Size = Vector3.new(MARK_WIDTH, 0.05, len + 0.3)
	mark.part.CFrame = CFrame.lookAt(mid + up * 0.12, mid + up * 0.12 + along, up)
	mark.part.Transparency = 0.55 - 0.3 * strength
	mark.part:SetAttribute("Base", mark.part.Transparency)
	mark.born = os.clock()
	nextMark = nextMark % MAX_MARKS + 1
end

local function ground(from: Vector3): RaycastResult?
	return workspace:Raycast(from + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), rayParams)
end

local function quiet(key: string)
	for i = 1, 2 do
		local e = smokes[`{key}{i}`]
		if e then
			e.Rate = 0
		end
		last[`{key}{i}`] = nil
	end
end

-- Smoke and marks under one car's back wheels this frame. root: the car's avatar root (it faces
-- the car's nose, -Z); strength 0..1.
local function trail(key: string, root: BasePart, strength: number)
	for i, side in { -SIDE, SIDE } do
		local k = `{key}{i}`
		-- The avatar faces -Z, so the back of the car is +Z.
		local wheel = (root.CFrame * CFrame.new(side, 0, BACK)).Position
		local hit = ground(wheel)
		local p, e = smokeFor(k)
		if hit then
			local at = hit.Position
			p.CFrame = CFrame.new(at + Vector3.new(0, 0.8, 0))
			e.Rate = 20 + 40 * strength
			local prev = last[k]
			if prev and (at - prev).Magnitude > 12 then
				prev = nil -- jumped (respawn, a ramp): start a fresh mark
			end
			if not prev then
				last[k] = at
			elseif (at - prev).Magnitude >= MARK_STEP then
				lay(prev, at, hit.Normal, strength)
				last[k] = at
			end
		else
			-- In the air: no smoke, and the mark starts again where it lands.
			e.Rate = 0
			last[k] = nil
		end
	end
end

-- How strong a slide of `slip` radians looks (0 at the 9 degrees where marks start).
local function strengthOf(slip: number): number
	return math.clamp((math.abs(slip) - math.rad(9)) / math.rad(30), 0, 1)
end

-- What the ground rays skip: every driver's avatar and car, our driven copy and the marks.
local function filter()
	local list: { Instance } = { getFolder() }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	local driven = workspace:FindFirstChild("DrivenCar")
	if driven then
		table.insert(list, driven)
	end
	rayParams.FilterDescendantsInstances = list
end

local function step(_dt: number)
	local now = os.clock()
	-- Old marks fade, then hide.
	for _, m in marks do
		local age = now - m.born
		if age > MARK_LIFE and m.part.Transparency < 1 then
			local base = m.part:GetAttribute("Base")
			local b = if type(base) == "number" then base else 0.4
			local t = math.clamp((age - MARK_LIFE) / MARK_FADE, 0, 1)
			-- Eased out, so it melts away rather than stepping.
			m.part.Transparency = b + (1 - b) * (t * t * (3 - 2 * t))
		end
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local slip = CarDrive.slip()
	local sliding = root ~= nil and CarDrive.isActive() and math.abs(slip) > math.rad(9) and math.abs(CarDrive.speed()) > 10
	if not sliding or not root then
		quiet("me")
		wasSliding = false
		return
	end
	filter()
	if not wasSliding or now >= squealAt then
		Sfx.arcade.squeal()
		squealAt = now + SQUEAL_EVERY
	end
	wasSliding = true
	trail("me", root, strengthOf(slip))
end

-- Another player's car this frame: `slip` is how far it's sliding (radians, 0 when it isn't),
-- worked out by client/OtherCars from how it moves. No squeal: their drift is in the background.
function DriftFx.other(key: string, root: BasePart, slip: number)
	if math.abs(slip) <= math.rad(9) then
		quiet(key)
		return
	end
	filter()
	trail(key, root, strengthOf(slip))
end

-- A player who left or got out: their smoke goes.
function DriftFx.drop(key: string)
	for i = 1, 2 do
		local k = `{key}{i}`
		local p = smokeParts[k]
		if p then
			p:Destroy()
		end
		smokeParts[k], smokes[k], last[k] = nil, nil, nil
	end
end

function DriftFx.start()
	RunService.Heartbeat:Connect(step)
end

return DriftFx
