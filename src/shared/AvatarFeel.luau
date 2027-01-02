--!strict
-- The weight in a player's own moves (client/AvatarMotion puts it on, over Roblox's own animations): they lean
-- into a turn and look where it goes, lean forward into a sprint with their elbows tucked, rock as they set off
-- and pull up, and sink at the knees when they land. All worked out from how they move, so nothing's sent.

local AvatarFeel = {}

export type State = {
	heading: number?, -- which way they were going (radians)
	speed: number,
	turn: number, -- radians a second, smoothed
	roll: number,
	rollV: number,
	pitch: number,
	pitchV: number,
	push: number, -- studs a second a second, smoothed
	sprint: number, -- 0 to 1
	fall: number, -- how fast they were falling
	dip: number, -- 0 (standing) to 1
	dipV: number,
	landed: number, -- just came down, 0 (no) to 1 (from high up)
}
export type Body = { hip: number, thigh: number, shin: number } -- the pelvis over the soles, and the legs' lengths

local WALK, SPRINT = 16, 26
local GRAVITY = 196.2
local MAX_ROLL = 0.19
local FALL = 24 -- studs a second down: less is a kerb or a step
AvatarFeel.FAST = 45 -- faster than anyone runs: carried, thrown or driving

function AvatarFeel.new(): State
	return { heading = nil, speed = 0, turn = 0, roll = 0, rollV = 0, pitch = 0, pitchV = 0, push = 0, sprint = 0, fall = 0, dip = 0, dipV = 0, landed = 0 }
end

local function spring(x: number, v: number, to: number, w: number, damp: number, dt: number): (number, number)
	-- (Implicit: steady at any frame rate.)
	local f = 1 + 2 * dt * damp * w
	local k = dt * w * w
	local det = f + dt * k
	local nv = (v + k * (to - x)) / det
	return x + dt * nv, nv
end

-- One frame: `v` their velocity, `dt` seconds. `on`: on their feet (not swimming, climbing or sat down).
function AvatarFeel.step(s: State, v: Vector3, dt: number, on: boolean)
	dt = math.clamp(dt, 1 / 240, 1 / 15)
	local flat = math.sqrt(v.X * v.X + v.Z * v.Z)
	if flat > AvatarFeel.FAST then
		on = false
	end
	local soft = 1 - math.exp(-dt * 9)
	local turn, push = 0, 0
	if on then
		if flat > 3 then
			local h = math.atan2(-v.X, -v.Z)
			if s.heading then
				local by = (h - s.heading + math.pi) % (2 * math.pi) - math.pi
				-- (Turned right round at once: a new way to go, not a bend.)
				turn = if math.abs(by) > 1.2 then 0 else math.clamp(by / dt, -7, 7)
			end
			s.heading = h
		else
			s.heading = nil
		end
		push = math.clamp((flat - s.speed) / dt, -140, 140)
	else
		s.heading = nil
	end
	s.speed = if on then flat else 0
	s.turn += (turn - s.turn) * soft
	s.push += (push - s.push) * soft
	local air = math.abs(v.Y) > 12
	s.sprint += ((if on and not air then math.clamp((flat - WALK - 2) / (SPRINT - WALK - 2), 0, 1) else 0) - s.sprint) * (1 - math.exp(-dt * 7))
	local roll = if on and not air then math.clamp(flat * s.turn / GRAVITY * 1.1, -MAX_ROLL, MAX_ROLL) else 0
	s.roll, s.rollV = spring(s.roll, s.rollV, roll, 13, 0.9, dt)
	local pitch = if on and not air then s.sprint * 0.13 + math.clamp(s.push / 900, -0.13, 0.1) else 0
	s.pitch, s.pitchV = spring(s.pitch, s.pitchV, pitch, 13, 0.8, dt)
	-- Landing.
	s.landed = 0
	if not on then
		s.fall = 0
	elseif v.Y < -FALL then
		s.fall = math.max(s.fall, -v.Y)
	elseif s.fall > 0 and v.Y > -10 then
		-- (Running on, they roll through it.)
		local hard = math.clamp((s.fall - 10) / 90, 0, 1)
		s.landed = math.max(0.05, hard)
		s.dipV += (6 + 20 * hard) * (1 - 0.45 * math.clamp(flat / SPRINT, 0, 1))
		s.fall = 0
	end
	s.dip, s.dipV = spring(s.dip, s.dipV, 0, 13, 0.85, dt)
	s.dip = math.clamp(s.dip, -0.06, 0.8)
end

-- At rest: nothing to put on.
function AvatarFeel.still(s: State): boolean
	return math.abs(s.roll) < 0.002 and math.abs(s.pitch) < 0.002 and math.abs(s.dip) < 0.002 and s.sprint < 0.01 and math.abs(s.turn) < 0.05
end

-- What goes on each joint, before its own animation (in the frame of the part it hangs from).
function AvatarFeel.adds(s: State, body: Body): { [string]: CFrame }
	local A = CFrame.Angles
	-- The knees: the shins lean so that the feet stay under them.
	local hip = math.max(0, s.dip) * 1.15
	local ankle = math.asin(math.clamp(body.thigh * math.sin(hip) / body.shin, -0.95, 0.95))
	local down = body.thigh * (1 - math.cos(hip)) + body.shin * (1 - math.cos(ankle)) + math.min(0, s.dip) * 0.5
	local foot = CFrame.new(0, -body.hip, 0)
	-- (Half the lean from the feet, the rest from the waist, so a sprinter isn't a plank.)
	local t: { [string]: CFrame } = {
		-- (Up a hair in a turn, so the inside foot isn't in the ground.)
		Root = CFrame.new(0, math.abs(s.roll) * body.thigh * 0.3 - down, 0) * foot * A(-s.pitch * 0.55, 0, s.roll) * foot:Inverse(),
		Waist = A(-s.pitch * 0.45 - math.max(0, s.dip) * 0.55, 0, -s.roll * 0.35),
		-- (Eyes level, and on where the turn's going.)
		Neck = A(s.pitch * 0.8 + math.max(0, s.dip) * 0.4, math.clamp(s.turn * 0.09, -0.4, 0.4), -s.roll * 0.45),
	}
	for _, e in { -1, 1 } do
		local side = if e < 0 then "Left" else "Right"
		if hip > 0 then
			t[side .. "Hip"] = A(hip, 0, 0)
			t[side .. "Knee"] = A(-(hip + ankle), 0, 0)
			t[side .. "Ankle"] = A(ankle, 0, 0)
		end
		-- Arms out a little to take the landing, and tucked in to sprint.
		t[side .. "Shoulder"] = A(0, 0, e * math.max(0, s.dip) * 0.5)
		t[side .. "Elbow"] = A(s.sprint * 0.45 + math.max(0, s.dip) * 0.4, 0, 0)
	end
	return t
end

return AvatarFeel
