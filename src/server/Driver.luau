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

export type Cabin = { hip: Vector3, back: number, wheel: Vector3, tilt: number, rim: number, pedals: Vector3, roof: number, tall: boolean? }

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

local BODY = {
	"LowerTorso", "UpperTorso", "Head",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
}

function Driver.isRig(rig: Model): boolean
	for _, n in BODY do
		if not part(rig, n) then
			return false
		end
	end
	return true
end

-- The accessory attachment a handle hangs from on the body, and the body part holding it.
local function mount(rig: Model, handle: BasePart): (BasePart?, Attachment?, Attachment?)
	for _, a in handle:GetChildren() do
		if a:IsA("Attachment") then
			for _, n in BODY do
				local p = part(rig, n)
				local b = p and p:FindFirstChild(a.Name)
				if p and b and b:IsA("Attachment") then
					return p, b, a
				end
			end
		end
	end
	return nil
end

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

-- A limb of two bones from s towards t (lengths a then b), its joint pushed towards `hint`.
-- Returns the joint, and where the second bone ends (t, or as near as it reaches).
function Driver.ik(s: Vector3, t: Vector3, a: number, b: number, hint: Vector3): (Vector3, Vector3)
	local d = t - s
	local len = d.Magnitude
	local dir = if len > 1e-6 then d / len else Vector3.new(0, -1, 0)
	local reach = math.clamp(len, math.abs(a - b) + 1e-4, a + b - 1e-4)
	local along = (a * a - b * b + reach * reach) / (2 * reach)
	local up = math.sqrt(math.max(a * a - along * along, 0))
	local side = hint - dir * hint:Dot(dir)
	side = if side.Magnitude > 1e-6 then side.Unit else Vector3.new(0, 1, 0):Cross(dir).Unit
	local joint = s + dir * along + side * up
	return joint, joint + (s + dir * reach - joint).Unit * b
end

-- A part turned so that its own -Y runs along `dir` (top joint to bottom), its X along `across`,
-- with its attachment `top` at `at`.
local function along(at: Vector3, dir: Vector3, across: Vector3, top: Vector3): CFrame
	local y = -dir.Unit
	local x = (across - y * across:Dot(y))
	x = if x.Magnitude > 1e-6 then x.Unit else y:Cross(Vector3.new(0, 0, 1)).Unit
	local z = x:Cross(y)
	return CFrame.fromMatrix(at, x, y, z) * CFrame.new(-top)
end

-- Where every body part goes (car-model frame), for a rig already at its seated scale.
function Driver.pose(rig: Model, cab: Cabin, carScale: number, lean: number?): { [string]: CFrame }
	local k = carScale
	local hip, wheel, pedals = cab.hip * k, cab.wheel * k, cab.pedals * k
	local get = function(n: string): BasePart
		return assert(part(rig, n))
	end
	local lower, upper, head = get("LowerTorso"), get("UpperTorso"), get("Head")
	local out: { [string]: CFrame } = {}
	-- The body faces the car's front (an avatar faces its own -Z), leaning back with the seat.
	local back = lean or cab.back
	local face = CFrame.Angles(0, math.pi, 0) * CFrame.Angles(back, 0, 0)
	local hipsAt = (att(lower, "LeftHipRigAttachment") + att(lower, "RightHipRigAttachment")) / 2
	local seatUp = get("LeftUpperLeg").Size.Z / 2
	out.LowerTorso = CFrame.new(hip + Vector3.new(0, seatUp, 0)) * face * CFrame.new(-hipsAt)
	out.UpperTorso = out.LowerTorso * CFrame.new(att(lower, "WaistRigAttachment")) * CFrame.new(-att(upper, "WaistRigAttachment"))
	-- Head up, looking down the road (not at the roof).
	out.Head = out.UpperTorso * CFrame.new(att(upper, "NeckRigAttachment")) * CFrame.Angles(-back * 0.85, 0, 0) * CFrame.new(-att(head, "NeckRigAttachment"))

	-- The wheel's face: across it, and up it (tipped back towards the driver by its tilt).
	local across = Vector3.new(1, 0, 0)
	local faceUp = Vector3.new(0, math.cos(cab.tilt), math.sin(cab.tilt))
	local rim = cab.rim * k
	-- An avatar's left is the car's +X here (it faces the car's +Z).
	for _, side in { "Left", "Right" } do
		local sx = if side == "Left" then 1 else -1
		-- Arms: hands on the rim at ten and two, elbows down and a little out.
		local ua, la, hand = get(side .. "UpperArm"), get(side .. "LowerArm"), get(side .. "Hand")
		local shoulder = out.UpperTorso * att(upper, side .. "ShoulderRigAttachment")
		local grip = wheel + across * (sx * rim * 0.82) + faceUp * (rim * 0.57)
		local a = (att(ua, side .. "ElbowRigAttachment") - att(ua, side .. "ShoulderRigAttachment")).Magnitude
		local b1 = (att(la, side .. "WristRigAttachment") - att(la, side .. "ElbowRigAttachment")).Magnitude
		local b2 = (att(hand, side .. "GripAttachment") - att(hand, side .. "WristRigAttachment")).Magnitude
		local elbow, reached = Driver.ik(shoulder, grip, a, b1 + b2, Vector3.new(sx * 0.3, -1, -0.3))
		local fore = (reached - elbow).Unit
		out[side .. "UpperArm"] = along(shoulder, elbow - shoulder, across, att(ua, side .. "ShoulderRigAttachment"))
		out[side .. "LowerArm"] = along(elbow, fore, across, att(la, side .. "ElbowRigAttachment"))
		out[side .. "Hand"] = along(elbow + fore * b1, fore, across, att(hand, side .. "WristRigAttachment"))

		-- Legs: right foot on the throttle, left by the clutch, knees up.
		local ul, ll, foot = get(side .. "UpperLeg"), get(side .. "LowerLeg"), get(side .. "Foot")
		local hipJoint = out.LowerTorso * att(lower, side .. "HipRigAttachment")
		local ankleUp = (foot.Size.Y / 2 + att(foot, side .. "AnkleRigAttachment").Y)
		local ankle = Vector3.new(pedals.X + sx * rim * 0.45, pedals.Y + ankleUp, pedals.Z - foot.Size.Z * 0.25)
		local ta = (att(ul, side .. "KneeRigAttachment") - att(ul, side .. "HipRigAttachment")).Magnitude
		local tb = (att(ll, side .. "AnkleRigAttachment") - att(ll, side .. "KneeRigAttachment")).Magnitude
		local knee, heel = Driver.ik(hipJoint, ankle, ta, tb, Vector3.new(sx * 0.15, 1, 0.3))
		out[side .. "UpperLeg"] = along(hipJoint, knee - hipJoint, across, att(ul, side .. "HipRigAttachment"))
		out[side .. "LowerLeg"] = along(knee, heel - knee, across, att(ll, side .. "KneeRigAttachment"))
		-- The foot flat on its pedal, toes forward and tipped up a little.
		out[side .. "Foot"] = CFrame.new(heel) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0.3, 0, 0) * CFrame.new(-att(foot, side .. "AnkleRigAttachment"))
	end
	return out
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
	rig.Name = "Driver"
	rig.Parent = car
	return rig
end

return Driver
