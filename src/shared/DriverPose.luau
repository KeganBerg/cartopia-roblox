--!strict
-- How a driver sits at the wheel: every body part's place for an R15 avatar in a car's cabin
-- (Catalog.CABINS), hands on the wheel at ten and two and feet on the pedals. The server seats the
-- driver with it (server/Driver), and the driver's own view moves them with it as they drive
-- (client/CarDrive): hands round the wheel, head into the corner, body thrown about by the car.

local DriverPose = {}

export type Cabin = { hip: Vector3, back: number, wheel: Vector3, tilt: number, rim: number, pedals: Vector3, roof: number, tall: boolean? }

-- What driving does to them: how far the wheel's turned (radians, right positive), and how far they
-- lean over (to their left positive), tip forward and look round (to their left positive), radians.
export type Move = { wheel: number, lean: number, nod: number, look: number }

-- The most of each.
DriverPose.WHEEL = 0.95 -- (a hand that went further would have to let go)
DriverPose.LEAN = 0.13
DriverPose.NOD = 0.1
DriverPose.LOOK = 0.42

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

function DriverPose.isRig(rig: Model): boolean
	for _, n in BODY do
		if not part(rig, n) then
			return false
		end
	end
	return true
end

-- The accessory attachment a handle hangs from on the body, and the body part holding it.
function DriverPose.mount(rig: Model, handle: BasePart): (BasePart?, Attachment?, Attachment?)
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

-- What the pose needs to know of a rig, read once.
export type Rig = {
	hips: Vector3, waist: Vector3, waistUp: Vector3, neck: Vector3, neckHead: Vector3, seat: number,
	sides: { { name: string, sx: number, shoulder: Vector3, armTop: Vector3, foreTop: Vector3, wrist: Vector3, a: number, b1: number, b2: number,
		hip: Vector3, thighTop: Vector3, shinTop: Vector3, ankle: Vector3, ta: number, tb: number, footY: number, footZ: number } },
}

function DriverPose.measure(rig: Model): Rig
	local get = function(n: string): BasePart
		return assert(part(rig, n))
	end
	local lower, upper = get("LowerTorso"), get("UpperTorso")
	local sides = {}
	for _, side in { "Left", "Right" } do
		local ua, la, hand = get(side .. "UpperArm"), get(side .. "LowerArm"), get(side .. "Hand")
		local ul, ll, foot = get(side .. "UpperLeg"), get(side .. "LowerLeg"), get(side .. "Foot")
		local armTop, foreTop, wrist = att(ua, side .. "ShoulderRigAttachment"), att(la, side .. "ElbowRigAttachment"), att(hand, side .. "WristRigAttachment")
		local thighTop, shinTop, ankle = att(ul, side .. "HipRigAttachment"), att(ll, side .. "KneeRigAttachment"), att(foot, side .. "AnkleRigAttachment")
		table.insert(sides, {
			name = side,
			-- An avatar's left is the car's +X here (it faces the car's +Z).
			sx = if side == "Left" then 1 else -1,
			shoulder = att(upper, side .. "ShoulderRigAttachment"),
			armTop = armTop,
			foreTop = foreTop,
			wrist = wrist,
			a = (att(ua, side .. "ElbowRigAttachment") - armTop).Magnitude,
			b1 = (att(la, side .. "WristRigAttachment") - foreTop).Magnitude,
			b2 = (att(hand, side .. "GripAttachment") - wrist).Magnitude,
			hip = att(lower, side .. "HipRigAttachment"),
			thighTop = thighTop,
			shinTop = shinTop,
			ankle = ankle,
			ta = (att(ul, side .. "KneeRigAttachment") - thighTop).Magnitude,
			tb = (att(ll, side .. "AnkleRigAttachment") - shinTop).Magnitude,
			footY = foot.Size.Y / 2 + ankle.Y,
			footZ = foot.Size.Z,
		})
	end
	return {
		hips = (sides[1].hip + sides[2].hip) / 2,
		waist = att(lower, "WaistRigAttachment"),
		waistUp = att(upper, "WaistRigAttachment"),
		neck = att(upper, "NeckRigAttachment"),
		neckHead = att(get("Head"), "NeckRigAttachment"),
		seat = get("LeftUpperLeg").Size.Z / 2,
		sides = sides,
	}
end

-- ---------------------------------------------------------------------------------------------
-- Pose. Every position below is in the car model's own frame (+Z forward, +Y up, the car's
-- middle on the ground), then carried into the world by the car's pivot.

-- A limb of two bones from s towards t (lengths a then b), its joint pushed towards `hint`.
-- Returns the joint, and where the second bone ends (t, or as near as it reaches).
function DriverPose.ik(s: Vector3, t: Vector3, a: number, b: number, hint: Vector3): (Vector3, Vector3)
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

-- How driving at this moves them: steering -1 (full left) to 1, the pull of the corner (studs a second
-- a second, turning right positive) and of the pedals (speeding up positive).
function DriverPose.move(steer: number, side: number, ahead: number): Move
	return {
		wheel = math.clamp(steer, -1, 1) * DriverPose.WHEEL,
		-- (Thrown to the outside of the corner; forward under the brakes, back into the seat speeding up.)
		lean = math.clamp(side * 0.0016, -DriverPose.LEAN, DriverPose.LEAN),
		nod = math.clamp(-ahead * 0.0014, -DriverPose.NOD * 0.35, DriverPose.NOD),
		look = -math.clamp(steer, -1, 1) * DriverPose.LOOK,
	}
end

-- Where the hands hold the wheel at rest: how far up its rim from level (radians), as a share of its radius.
local GRIP, HOLD = math.atan2(0.57, 0.82), math.sqrt(0.57 ^ 2 + 0.82 ^ 2)

-- Where every body part goes (car-model frame), for a rig already at its seated scale.
function DriverPose.pose(m: Rig, cab: Cabin, carScale: number, lean: number?, move: Move?): { [string]: CFrame }
	local k = carScale
	local hip, wheel, pedals = cab.hip * k, cab.wheel * k, cab.pedals * k
	local out: { [string]: CFrame } = {}
	-- The body faces the car's front (an avatar faces its own -Z), leaning back with the seat.
	local back = lean or cab.back
	local face = CFrame.Angles(0, math.pi, 0) * CFrame.Angles(back, 0, 0)
	out.LowerTorso = CFrame.new(hip + Vector3.new(0, m.seat, 0)) * face * CFrame.new(-m.hips)
	local sway = if move then CFrame.Angles(-move.nod, 0, move.lean) else CFrame.new()
	out.UpperTorso = out.LowerTorso * CFrame.new(m.waist) * sway * CFrame.new(-m.waistUp)
	-- Head up, looking down the road (not at the roof), and kept nearly level as the body leans.
	local up = CFrame.Angles(-back * 0.85, 0, 0)
	if move then
		up = CFrame.Angles(0, 0, -move.lean * 0.6) * up * CFrame.Angles(0, move.look, 0)
	end
	out.Head = out.UpperTorso * CFrame.new(m.neck) * up * CFrame.new(-m.neckHead)

	-- The wheel's face: across it, and up it (tipped back towards the driver by its tilt).
	local across = Vector3.new(1, 0, 0)
	local faceUp = Vector3.new(0, math.cos(cab.tilt), math.sin(cab.tilt))
	local rim = cab.rim * k
	local turned = if move then move.wheel else 0
	for _, s in m.sides do
		local side, sx = s.name, s.sx
		-- Arms: hands on the rim at ten and two (carried round with it), elbows down and a little out.
		local shoulder = out.UpperTorso * s.shoulder
		local round = (if sx > 0 then GRIP else math.pi - GRIP) + turned
		local grip = wheel + across * (math.cos(round) * rim * HOLD) + faceUp * (math.sin(round) * rim * HOLD)
		local elbow, reached = DriverPose.ik(shoulder, grip, s.a, s.b1 + s.b2, Vector3.new(sx * 0.3, -1, -0.3))
		local fore = (reached - elbow).Unit
		out[side .. "UpperArm"] = along(shoulder, elbow - shoulder, across, s.armTop)
		out[side .. "LowerArm"] = along(elbow, fore, across, s.foreTop)
		out[side .. "Hand"] = along(elbow + fore * s.b1, fore, across, s.wrist)

		-- Legs: right foot on the throttle, left by the clutch, knees up.
		local hipJoint = out.LowerTorso * s.hip
		local ankle = Vector3.new(pedals.X + sx * rim * 0.45, pedals.Y + s.footY, pedals.Z - s.footZ * 0.25)
		local knee, heel = DriverPose.ik(hipJoint, ankle, s.ta, s.tb, Vector3.new(sx * 0.15, 1, 0.3))
		out[side .. "UpperLeg"] = along(hipJoint, knee - hipJoint, across, s.thighTop)
		out[side .. "LowerLeg"] = along(knee, heel - knee, across, s.shinTop)
		-- The foot flat on its pedal, toes forward and tipped up a little.
		out[side .. "Foot"] = CFrame.new(heel) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0.3, 0, 0) * CFrame.new(-s.ankle)
	end
	return out
end

return DriverPose
