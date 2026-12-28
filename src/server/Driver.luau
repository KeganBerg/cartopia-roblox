--!strict
-- The player at the wheel: while they drive, a copy of their own avatar (same body, clothes, hair
-- and face) sits in the driver's seat of their car, leaning back in it, hands on the wheel at ten
-- and two and feet on the pedals. Cars are drawn smaller than avatars stand, so the copy is
-- scaled to each car's cabin (Catalog.CABINS, measured off the drawing by tools/interiors): its
-- head (and hair) clear of the roof, whatever the avatar's size.
--
-- The copy is plain welded parts (no joints, no physics): it rides the car like the car's own
-- parts do (server/Drive), and the driver's own smooth copy of the car (client/CarDrive) copies
-- it with the rest. Cars with a drawn rider (bikes, racers, the closed oddballs) have no cabin,
-- so their driver stays hidden as before.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Pose = require(ReplicatedStorage.Shared:WaitForChild("DriverPose"))

local Driver = {}

-- (Their humanoid turns the torso and head solid again whatever's set here, and they'd shove the
-- hidden driver along: a group that touches nothing keeps them out of it, the client's copy too.)
Driver.GROUP = "Rider"
pcall(function()
	local Physics = game:GetService("PhysicsService")
	Physics:RegisterCollisionGroup(Driver.GROUP)
	Physics:CollisionGroupSetCollidable(Driver.GROUP, "Default", false)
	Physics:CollisionGroupSetCollidable(Driver.GROUP, Driver.GROUP, false)
end)

-- The head's top stays this far under the roof (a share of the room over the seat).
Driver.HEADROOM = 0.9
-- And this much again (studs at the car's scale 1): hair tips back with the seat and the head nods
-- while driving, and under a low, raked roof a share of the room alone left it touching.
Driver.CLEAR = 0.12
-- Never drawn smaller or bigger than this (a share of the avatar's own size).
Driver.MIN_SCALE = 0.22
-- Under a low roof the driver first leans back further (as in a racing seat), as far as this,
-- to stay at least TARGET of their size.
Driver.MAX_LEAN = 0.45
Driver.TARGET = 0.4
-- An open car's "roof" is the sky: it's measured as at most this (studs at the car's scale 1),
-- a hard-top's height, so a driver sits the same size in a roadster as in its coupe.
Driver.MAX_ROOF = 3
Driver.MAX_SCALE = 1
-- Accessories standing taller than this over the head (studs at full size: top hats, wings) are
-- left off in the car rather than shrinking the driver to fit them under the roof.
Driver.TALL_HAT = 0.8

export type Cabin = Pose.Cabin

function Driver.cabin(id: string?): Cabin?
	local all = Catalog.CABINS
	if not id or type(all) ~= "table" then
		return nil
	end
	return all[id]
end

-- ---------------------------------------------------------------------------------------------
-- The rig's measurements (from its attachments, so it needn't be standing in the world).

local function att(part: Instance?, name: string): Vector3
	local a = part and part:FindFirstChild(name)
	return if a and a:IsA("Attachment") then a.Position else Vector3.zero
end

local function part(rig: Model, name: string): BasePart?
	local p = rig:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

Driver.isRig = Pose.isRig
local mount = Pose.mount

-- How high the head (and what's on it) reaches over the hip joints, sitting up straight.
local function headTop(rig: Model): number
	local lower, upper, head = part(rig, "LowerTorso"), part(rig, "UpperTorso"), part(rig, "Head")
	assert(lower and upper and head)
	local hips = (att(lower, "LeftHipRigAttachment") + att(lower, "RightHipRigAttachment")) / 2
	local neck = att(lower, "WaistRigAttachment").Y - hips.Y + att(upper, "NeckRigAttachment").Y - att(upper, "WaistRigAttachment").Y
	local top = head.Size.Y / 2 - att(head, "NeckRigAttachment").Y
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") and d.Parent and d.Parent:IsA("Accessory") then
			local on, a, h = mount(rig, d)
			if on == head and a and h then
				-- The handle's top over the head's middle (handles hang unturned off their attachment).
				local t = a.Position.Y - h.Position.Y + d.Size.Y / 2 - (head.Size.Y / 2)
				if t <= Driver.TALL_HAT then
					top = math.max(top, head.Size.Y / 2 + t - att(head, "NeckRigAttachment").Y)
				end
			end
		end
	end
	return neck + top
end

-- The share of its own size the rig sits at in a cabin (studs at the car's scale), and how far
-- back it leans, so the head stays under the roof.
function Driver.scaleFor(rig: Model, cab: Cabin, carScale: number): (number, number)
	local thigh = part(rig, "LeftUpperLeg")
	local seat = (if thigh then thigh.Size.Z / 2 else 0.5)
	local top = headTop(rig)
	local room = ((if cab.tall then cab.roof else math.min(cab.roof, Driver.MAX_ROOF)) * Driver.HEADROOM - Driver.CLEAR) * carScale
	local lean = cab.back
	local s = room / math.max(seat + top * math.cos(lean), 1e-3)
	if s < Driver.TARGET then
		local c = math.clamp((room / Driver.TARGET - seat) / math.max(top, 1e-3), math.cos(Driver.MAX_LEAN), math.cos(cab.back))
		lean = math.acos(c)
		s = room / math.max(seat + top * c, 1e-3)
	end
	return math.clamp(s, Driver.MIN_SCALE, Driver.MAX_SCALE), lean
end

-- ---------------------------------------------------------------------------------------------
-- Pose. Every position below is in the car model's own frame (+Z forward, +Y up, the car's
-- middle on the ground), then carried into the world by the car's pivot.

-- Where every body part goes (car-model frame), for a rig already at its seated scale.
function Driver.pose(rig: Model, cab: Cabin, carScale: number, lean: number?): { [string]: CFrame }
	return Pose.pose(Pose.measure(rig), cab, carScale, lean)
end

-- Every part of the rig (accessories too) moved to its seated pose round `at` (the car's pivot).
function Driver.place(rig: Model, cab: Cabin, carScale: number, at: CFrame, lean: number?)
	local pose = Driver.pose(rig, cab, carScale, lean)
	for name, cf in pose do
		(rig:FindFirstChild(name) :: BasePart).CFrame = at * cf
	end
	-- Accessories hang off their body attachments.
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") and d.Parent and d.Parent:IsA("Accessory") then
			local on, a, h = mount(rig, d)
			if on and a and h then
				d.CFrame = on.CFrame * a.CFrame * h.CFrame:Inverse()
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Building it.

-- A seated copy of the character in `car` (already scaled and placed round its avatar, server/
-- Drive). Yields while the avatar's look loads. Returns the copy, or nil (no cabin, no R15 rig).
function Driver.seat(character: Model, car: Model, carScale: number): Model?
	local cab = Driver.cabin(car:GetAttribute("Model") :: string?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cab or not humanoid or not root then
		return nil
	end
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(humanoid:GetAppliedDescription(), Enum.HumanoidRigType.R15)
	end)
	if not ok or not rig or not Driver.isRig(rig) then
		if rig then
			rig:Destroy()
		end
		return nil
	end
	-- Things too tall for any roof come off; then it's sized to this cabin.
	local head = rig:FindFirstChild("Head")
	for _, acc in rig:GetChildren() do
		local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		if h and h:IsA("BasePart") and head and head:IsA("BasePart") then
			local on, a, ha = mount(rig, h)
			if on == head and a and ha and a.Position.Y - ha.Position.Y + h.Size.Y / 2 - head.Size.Y / 2 > Driver.TALL_HAT then
				acc:Destroy()
			end
		end
	end
	local s, lean = Driver.scaleFor(rig, cab, carScale)
	rig:ScaleTo(s)
	-- Still the same car, still driving it?
	if car.Parent ~= character then
		rig:Destroy()
		return nil
	end
	-- No joints, scripts or physics of its own: plain parts welded on like the car's.
	for _, d in rig:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	local rootPart = rig:FindFirstChild("HumanoidRootPart")
	if rootPart then
		rootPart:Destroy()
	end
	-- (Where the car is now, worked out from the avatar it's welded to as server/Drive does: it's been
	-- driven or has dropped onto the road while the look loaded, and its own pivot stays behind.)
	local feet = root.CFrame * CFrame.new(0, -(root.Size.Y / 2 + humanoid.HipHeight), 0)
	Driver.place(rig, cab, carScale, feet * CFrame.Angles(0, math.pi, 0), lean)
	for _, d in rig:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			d.CollisionGroup = Driver.GROUP
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = d
			weld.Parent = d
		end
	end
	local h = rig:FindFirstChildOfClass("Humanoid")
	if h then
		-- Kept only so the avatar's clothes draw: no name, health or state of its own.
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		h.BreakJointsOnDeath = false
		h.RequiresNeck = false
		pcall(function()
			(h :: any).EvaluateStateMachine = false
		end)
	end
	-- (How they're sat, for the driver's own view to move them from: client/CarDrive.)
	rig:SetAttribute("Lean", lean)
	rig.Name = "Driver"
	rig.Parent = car
	return rig
end

return Driver
