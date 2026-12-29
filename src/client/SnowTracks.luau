--!strict
-- Tracks in the snow. Wherever the ground is snow, a car's back wheels press two tyre tracks into
-- it and everyone walking leaves boot prints, and the snow slowly fills them in again. None on a
-- cleared road, a floor, ice or in the air, and none under skis or a snowboard (client/SkiGear
-- draws its own). Other players' cars and feet near enough to see leave them too: client/OtherCars
-- calls SnowTracks.car for theirs.
--
-- A tyre track is one Trail lying on the ground per back wheel, its tread a drawn picture
-- (tools/auratex "tyretrack"; a plain pressed strip till that's uploaded). A boot print is the
-- modelled print of shared/Nature (its sole and the snow pushed up round it), from a pool that's
-- used over again, the oldest first. Phones and low graphics keep fewer and see less far.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Nature = require(Shared:WaitForChild("Nature")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local AnimalMeshes = require(script.Parent:WaitForChild("AnimalMeshes")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local SnowTracks = {}

local FLIP = CFrame.Angles(0, math.pi, 0) -- car models face +Z, avatars -Z
-- Tyre tracks.
local WHEELS = { Vector3.new(-2.7, 0, -3.9), Vector3.new(2.7, 0, -3.9) } -- a car whose wheels aren't known
local WIDE = 2.1 -- the picture's width: a tyre's, with the snow pushed up on either side
local LASTS = 20 -- seconds till it's filled in (the longest a Trail can live)
local LONG, LONG_LOW = 420, 160 -- studs of track kept behind each wheel
local CAR_NEAR, CAR_NEAR_LOW = 240, 110
local LIFT = 0.14 -- over the ground, so it never flickers into it
local JUMP = 40 -- a car that moves this far in a frame was placed there, not driven
-- Boot prints.
local FEET, FEET_LOW = 72, 30 -- how many there are at once
local FEET_NEAR, FEET_NEAR_LOW = 110, 55
local FEET_LAST = 26 -- seconds a print stays as it was made
local FEET_FILL = 9 -- then fills in over this long
local SOLE = 1.25 -- studs, a boot's length
local APART = 0.55 -- each foot, off to its side
local LOOK = 0.05 -- seconds between looks at who's taken a step

-- ---- The ground ----------------------------------------------------------------------------------

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true
ray.IgnoreWater = false

local function leaveOutPeople()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	ray.FilterDescendantsInstances = list
end

-- The snow under `at` (within `reach` studs down), or nil: open land, or a lawn or field laid as a
-- part; not the snow on a bench or a fence.
local function snowUnder(at: Vector3, reach: number): RaycastResult?
	local hit = workspace:Raycast(at, Vector3.new(0, -reach, 0), ray)
	if not hit or hit.Material ~= Enum.Material.Snow or hit.Normal.Y < 0.7 then
		return nil
	end
	local on = hit.Instance
	if on ~= workspace.Terrain and on:IsA("BasePart") and math.min(on.Size.X, on.Size.Z) < 10 then
		return nil
	end
	return hit
end

local lowAt, lowWas = -math.huge, false
local function isLow(): boolean
	local now = os.clock()
	if now - lowAt > 2 then
		lowAt, lowWas = now, Detail.low()
	end
	return lowWas
end

local folder: Folder? = nil
local function getFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = "SnowTracks"
	made.Parent = workspace
	folder = made
	return made
end

-- ---- Tyre tracks ---------------------------------------------------------------------------------

type Track = { part: Part, trail: Trail }
type CarTracks = { tracks: { Track }, last: Vector3, low: boolean }
local cars: { [string]: CarTracks } = {}

local function track(low: boolean): Track
	local part = Instance.new("Part")
	part.Name = "TyreTrack"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(WIDE, 0.05, 0.2)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(-WIDE / 2, 0, 0), Vector3.new(WIDE / 2, 0, 0)
	a0.Parent, a1.Parent = part, part
	local t = Instance.new("Trail")
	t.Name = "Track"
	t.Attachment0, t.Attachment1 = a0, a1
	local pic = AuraTextures.tyretrack
	if pic and pic.id ~= 0 then
		Pictures.set(t, "Texture", pic.id)
		t.TextureMode = Enum.TextureMode.Static
		t.TextureLength = WIDE * 2
	else
		-- (The tyre's own width, in the snow's shade.)
		t.WidthScale = NumberSequence.new(0.6)
		t.Color = ColorSequence.new(Color3.fromHex("#c3d1e0"))
	end
	t.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.55, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	t.LightInfluence = 1
	t.LightEmission = 0
	t.Lifetime = LASTS
	t.MinLength = 0.5
	t.MaxLength = if low then LONG_LOW else LONG
	t.FaceCamera = false
	t.Enabled = false
	t.Parent = part
	part.Parent = getFolder()
	return { part = part, trail = t }
end

-- Lets a car's tracks lie where they are till they've filled in.
function SnowTracks.drop(key: string)
	local c = cars[key]
	if not c then
		return
	end
	cars[key] = nil
	for _, t in c.tracks do
		t.trail.Enabled = false
		task.delay(LASTS + 1, t.part.Destroy, t.part)
	end
end

-- One car this frame: `rig` its wheels (shared/Models/Wheels) if they're known, `cf` its avatar root.
function SnowTracks.car(key: string, rig: any, cf: CFrame, dist: number)
	local low = isLow()
	if dist > (if low then CAR_NEAR_LOW else CAR_NEAR) then
		SnowTracks.drop(key)
		return
	end
	local c = cars[key]
	if c and (c.low ~= low or not c.tracks[1].part.Parent or (cf.Position - c.last).Magnitude > JUMP) then
		SnowTracks.drop(key)
		c = nil
	end
	local frame = cf * FLIP
	local spots: { Vector3 } = {}
	if rig then
		for _, corner in rig.corners do
			if not corner.front then
				table.insert(spots, corner.centre)
			end
		end
	end
	if #spots ~= 2 then
		spots = WHEELS
	end
	for i = 1, 2 do
		local at = frame * spots[i]
		local hit = snowUnder(at + Vector3.new(0, 2, 0), 7)
		if hit and not c then
			-- (Made the first time a wheel's on snow: most drives never leave the road.)
			local made: CarTracks = { tracks = { track(low), track(low) }, last = cf.Position, low = low }
			cars[key] = made
			c = made
		end
		local t = c and c.tracks[i]
		if t then
			if hit then
				local up = hit.Normal
				local nose = cf.LookVector - up * cf.LookVector:Dot(up)
				local spot = hit.Position + up * LIFT
				if nose.Magnitude > 0.05 then
					t.part.CFrame = CFrame.lookAt(spot, spot + nose, up)
				end
			end
			if t.trail.Enabled ~= (hit ~= nil) then
				t.trail.Enabled = hit ~= nil
			end
		end
	end
	if c then
		c.last = cf.Position
	end
end

-- ---- Boot prints ---------------------------------------------------------------------------------

type Print = { parts: { BasePart }, rest: { CFrame }, born: number, on: boolean, side: number }
local prints: { [number]: { Print } } = { [-1] = {}, [1] = {} } -- left and right
local nextPrint = { [-1] = 1, [1] = 1 }
type Walker = { at: Vector3, side: number }
local walkers: { [Player]: Walker } = {}

local AWAY = CFrame.new(0, -4000, 0)

-- Whether the prints' meshes are here (till then nobody leaves any).
local here = false
local function ready(): boolean
	here = here or (Builder.has("nature:printR:rim") and Builder.complete("nature:printL:sole") and Builder.complete("nature:printL:rim") and Builder.complete("nature:printR:sole") and Builder.complete("nature:printR:rim"))
	return here
end

local function newPrint(side: number): Print
	local pieces: { any } = {}
	Nature.print(pieces, "SnowPrint", 0, 0, 0, SOLE, 0, side < 0)
	local parts, rest = {}, {}
	for _, p in pieces do
		local at = CFrame.new(p.u, p.y, p.v)
		local part = AnimalMeshes.make(p, at) :: BasePart
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Parent = getFolder()
		table.insert(parts, part)
		table.insert(rest, part.CFrame) -- (with the mesh's own turn)
	end
	return { parts = parts, rest = rest, born = 0, on = false, side = side }
end

local function press(hit: RaycastResult, way: Vector3, side: number, low: boolean)
	local pool = prints[side]
	local i = nextPrint[side]
	local p = pool[i]
	if not p or not p.parts[1].Parent then
		p = newPrint(side)
		pool[i] = p
	end
	nextPrint[side] = i % ((if low then FEET_LOW else FEET) // 2) + 1
	local up = hit.Normal
	local along = way - up * way:Dot(up)
	-- (The print's toe is its +Z.)
	local foot = CFrame.lookAt(hit.Position + up * 0.03, hit.Position + up * 0.03 + along, up) * FLIP
	for k, part in p.parts do
		part.CFrame = foot * p.rest[k]
		part.Transparency = 0
	end
	p.born, p.on = os.clock(), true
end

-- One look at everyone on foot.
function SnowTracks.walk()
	local cam = workspace.CurrentCamera
	if not cam or not ready() then
		return
	end
	local eye = cam.CFrame.Position
	local low = isLow()
	local near = if low then FEET_NEAR_LOW else FEET_NEAR
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if
			not (character and root and human)
			or (root.Position - eye).Magnitude > near
			or human.Sit
			or human.FloorMaterial ~= Enum.Material.Snow
			or character:FindFirstChild("Car")
			or player:GetAttribute("Ski") ~= nil
		then
			walkers[player] = nil
			continue
		end
		local at = root.Position
		local w = walkers[player]
		if not w then
			walkers[player] = { at = at, side = 1 }
			continue
		end
		local gone = (at - w.at) * Vector3.new(1, 0, 1)
		-- (A longer stride the faster they go, as the walk's own.)
		local v = root.AssemblyLinearVelocity
		local stride = 1.7 + math.clamp(Vector2.new(v.X, v.Z).Magnitude / 32, 0, 1) * 1.7
		if gone.Magnitude > 12 then
			w.at = at
		elseif gone.Magnitude > stride then
			local way = gone.Unit
			local out = Vector3.new(-way.Z, 0, way.X) * w.side * APART
			local hit = snowUnder(at + out, 6)
			if hit then
				press(hit, way, w.side, low)
			end
			w.at, w.side = at, -w.side
		end
	end
	for player in walkers do
		if player.Parent ~= Players then
			walkers[player] = nil
		end
	end
end

-- The prints filling in.
local function fill()
	local now = os.clock()
	for _, pool in prints do
		for _, p in pool do
			if p.on then
				local t = (now - p.born - FEET_LAST) / FEET_FILL
				if t >= 1 then
					p.on = false
				end
				if t > 0 then
					for _, part in p.parts do
						part.Transparency = math.min(t, 1)
						if t >= 1 then
							part.CFrame = AWAY
						end
					end
				end
			end
		end
	end
end

-- ----------------------------------------------------------------------------------------------------

function SnowTracks.start()
	local since, slow = 0, 0
	leaveOutPeople()
	RunService.Heartbeat:Connect(function(dt)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and CarDrive.isActive() then
			SnowTracks.car("me", CarDrive.wheels(), root.CFrame, 0)
		else
			SnowTracks.drop("me")
		end
		since += dt
		slow += dt
		if since >= LOOK then
			since = 0
			SnowTracks.walk()
		end
		if slow >= 0.5 then
			slow = 0
			leaveOutPeople()
			fill()
		end
	end)
end

return SnowTracks
