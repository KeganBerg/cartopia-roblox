--!strict
-- A player's arm going out to what they open: how the shoulder and elbow bend to put the hand on a place, and
-- how the move comes and goes. client/Reach says when.

local ArmReach = {}

ArmReach.IN, ArmReach.OUT = 0.2, 0.35 -- seconds to get there, and back

-- From the shoulder's joint to the elbow's, and from there to the palm, hanging straight. (Not plumb: Roblox's
-- shoulders are joined at the inner side of the arm.)
export type Arm = { upper: Vector3, fore: Vector3 }

local MOST = 2.5 -- as far as an elbow bends
local STRETCH = 0.97 -- never quite straight

function ArmReach.long(arm: Arm): number
	return arm.upper.Magnitude + arm.fore.Magnitude
end

local function between(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local s = axis.Magnitude
	if s < 1e-4 then
		return CFrame.new()
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, a:Dot(b)))
end

-- The shoulder's and the elbow's turns that put the palm at `at` (from the shoulder, in the chest's frame), or as
-- near as the arm goes. The elbow stays low, as people's do.
function ArmReach.solve(arm: Arm, at: Vector3): (CFrame, CFrame)
	local u, f = arm.upper, arm.fore
	local d = math.min(at.Magnitude, STRETCH * ArmReach.long(arm))
	-- The bend that leaves the palm `d` from the shoulder: u . (f turned by it) = want.
	local want = (d * d - u:Dot(u) - f:Dot(f)) / 2 - u.X * f.X
	local a, b = u.Y * f.Y + u.Z * f.Z, u.Z * f.Y - u.Y * f.Z
	local bend = math.atan2(b, a) + math.acos(math.clamp(want / math.max(1e-4, math.sqrt(a * a + b * b)), -1, 1))
	local elbow = CFrame.Angles(math.clamp(bend, 0, MOST), 0, 0)
	return between((u + elbow:VectorToWorldSpace(f)).Unit, at.Unit), elbow
end

-- Which hand, for something at `at` in the chest's own frame (1 right, -1 left), and whether they'd reach for it at
-- all: not for what's behind them, or a good way off.
function ArmReach.hand(at: Vector3, arm: Arm): number?
	local long = ArmReach.long(arm)
	if at.Z > 0.25 * long or at.Magnitude > 2.6 * long then
		return nil
	end
	return if at.X < -0.35 * long then -1 else 1
end

-- Lays the hand flat on something: its fingers along `along`, its palm turned to `flat` (both in the chest's frame;
-- `arm` is the forearm's turn in it, `side` which hand). What to turn the forearm about its own length, which takes
-- most of it as a real one does, and the wrist.
function ArmReach.flat(arm: CFrame, side: number, along: Vector3, flat: Vector3): (CFrame, CFrame)
	local up = -along.Unit
	local palm = (flat - up * flat:Dot(up)).Unit
	-- (Hanging down, a palm faces the body.)
	local right = palm * -side
	local want = CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
	local turn = arm.Rotation:Inverse() * want
	local _, twist = turn:ToEulerAnglesYXZ()
	local share = CFrame.Angles(0, twist * 0.7, 0)
	return share, share:Inverse() * turn
end

local BOW, TURN = 0.62, 0.5 -- how far they bend for what's out of reach (radians), and turn, as a share of it

-- How much further they've to bend for the hand to get there: `at` from the shoulder, as they're bent now (`bow`).
function ArmReach.bow(bow: number, arm: Arm, at: Vector3, dt: number): number
	local long = ArmReach.long(arm)
	local short = (at.Magnitude - STRETCH * long) / long
	-- (A good way past that they'd not get there by bending either.)
	local want = if short > 1.1 then 0 else math.clamp(bow + short * 1.2, 0, BOW)
	return bow + (want - bow) * (1 - math.exp(-14 * dt))
end

-- That bend: at the waist, its reaching shoulder forward, and the eyes kept up a little.
function ArmReach.bent(bow: number, side: number): (CFrame, CFrame)
	return CFrame.Angles(-bow, 0, 0) * CFrame.Angles(0, side * bow * TURN, 0), CFrame.Angles(bow * 0.35, -side * bow * TURN * 0.5, 0)
end

-- How far into the move: `t` seconds since it began, `off` seconds since it was let go (nil: still held).
function ArmReach.weight(t: number, off: number?): number
	local function ease(u: number): number
		u = math.clamp(u, 0, 1)
		return u * u * (3 - 2 * u)
	end
	return ease(t / ArmReach.IN) * (if off then 1 - ease(off / ArmReach.OUT) else 1)
end

return ArmReach
