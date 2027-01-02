--!strict
-- Near a tornado, on foot: they lean into the wind with their knees bent and an arm up across their face, more the
-- nearer it is, and the gusts rock them. client/AvatarMotion lays it on everyone you see; client/StormChase says
-- how strong the wind is, and from where.

local AvatarIdle = require("./AvatarIdle")

local WindBrace = {}

export type State = {
	on: number, -- how far braced (0 to 1), and how fast that's changing
	onV: number,
	yaw: number, -- where the wind's from, round from straight ahead (radians, left positive)
	arm: number, -- how far that arm's up (0 to 1)
	side: number, -- which arm (1 right, -1 left)
	still: number, -- 1 stood, 0 on the move
	t: number,
}

function WindBrace.new(seed: number?): State
	return { on = 0, onV = 0, yaw = 0, arm = 0, side = 1, still = 1, t = seed or 0 }
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local FRONT = 1.75 -- radians off straight ahead: wind from further round than this isn't in their face

-- One frame. `wind` 0 (none) to 1 (at the funnel's edge); `from` the way to it, as the body faces (-Z is ahead);
-- `speed` studs a second; `free` whether their arms are.
function WindBrace.step(s: State, dt: number, wind: number, from: Vector3, speed: number, free: boolean)
	dt = math.clamp(dt, 1 / 240, 1 / 15)
	-- (Felt well before it's strong, and steady at any frame rate.)
	local want = if wind > 0.02 then 0.18 + 0.82 * math.min(1, wind * 1.1) else 0
	local w = 4.5
	local f = 1 + 2 * dt * w
	local v = (s.onV + dt * w * w * (want - s.on)) / (f + dt * dt * w * w)
	s.on, s.onV = s.on + dt * v, v
	if want == 0 and s.on < 0.004 then
		s.on, s.onV, s.arm = 0, 0, 0
		return
	end
	s.t += dt
	if want > 0 and from.X * from.X + from.Z * from.Z > 0.01 then
		local yaw = math.atan2(-from.X, -from.Z)
		local by = (yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi
		s.yaw = (s.yaw + by * (1 - math.exp(-dt * 7)) + math.pi) % (2 * math.pi) - math.pi
	end
	local facing = math.abs(s.yaw) < FRONT
	-- (The arm on the side it's from; only changed once it's down.)
	local side = if s.yaw > 0.5 then -1 elseif s.yaw < -0.5 then 1 else s.side
	local up = free and facing and want > 0 and side == s.side
	if s.arm == 0 then
		s.side = side
	end
	s.arm = math.clamp(s.arm + (if up then dt / 0.4 else -dt / 0.35), 0, 1)
	s.still += ((if speed < 1 then 1 else 0) - s.still) * (1 - math.exp(-dt * 9))
end

-- How strongly the gusts have them, about 1.
local function gust(s: State): number
	return 1 + 0.16 * math.sin(s.t * 2.3) + 0.1 * math.sin(s.t * 5.9 + 1)
end

-- How far up the shielding arm is (0 to 1).
function WindBrace.arm(s: State): number
	return ease(s.arm) * math.min(1, s.on * 1.9)
end

-- Where that hand goes, from the middle of the head and as the chest faces; `head` the head's size, `clear` how far
-- out it has to be to be clear of it and what's worn on it.
function WindBrace.hand(s: State, head: Vector3, clear: number): Vector3
	local yaw = math.clamp(s.yaw, -0.7, 0.7)
	local out = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	return out * (clear + head.Y * 0.1) + Vector3.new(s.side * head.X * 0.06, head.Y * (0.24 + 0.02 * math.sin(s.t * 6.5)), 0)
end

-- What goes on each joint, before its own animation.
function WindBrace.adds(s: State, body: AvatarIdle.Body): { [string]: CFrame }
	local A = CFrame.Angles
	local long = body.thigh + body.shin
	local k = s.on * gust(s)
	local sway = s.on * (0.02 * math.sin(s.t * 3.7) + 0.012 * math.sin(s.t * 8.3 + 2))
	-- (A lean toward it, whichever way that is from how they face; less over backwards.)
	local toward, across = math.cos(s.yaw), math.sin(s.yaw)
	local fore = k * (if toward > 0 then toward * 0.56 else toward * 0.2)
	local over = k * across * 0.3 + sway
	local still = s.still
	-- Stood: hips low and forward, a foot back to brace on. Moving: their own steps, and the lean alone.
	local root = CFrame.new(-across * 0.1 * long * s.on * still, -0.09 * long * s.on * still, -toward * 0.07 * long * s.on * still) * A(-fore * 0.36, 0, over * 0.4)
	local t: { [string]: CFrame } = {
		Root = root,
		Waist = A(-fore * 0.6, 0, over * 0.55),
		-- (Chin down behind the arm, eyes on it.)
		Neck = A(fore * 0.42 - 0.08 * s.on, math.clamp(s.yaw, -0.9, 0.9) * 0.55 * math.min(1, s.on * 2), -over * 0.5),
	}
	if still > 0.01 then
		local legs: { [string]: CFrame } = {}
		AvatarIdle.legs(legs, root, body, function(e: number): Vector3
			local back = e == s.side
			return Vector3.new(e * 0.07, if back then 0.02 else 0, if back then 0.3 else -0.14) * long * s.on
		end)
		for n, cf in legs do
			t[n] = CFrame.identity:Lerp(cf, ease(still))
		end
	end
	-- The other arm out a little from their side for balance.
	local other = if s.side < 0 then "Right" else "Left"
	t[other .. "Shoulder"] = A(-0.3 * k, 0, -s.side * 0.35 * k)
	t[other .. "Elbow"] = A(0.5 * k, 0, 0)
	return t
end

return WindBrace
