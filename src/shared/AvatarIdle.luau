--!strict
-- A player standing still: they settle their weight on one leg and then the other, glance about, and in the snow
-- rub their hands, blow on them and shiver. client/AvatarMotion lays it over Roblox's own idle animation (which it leaves going).
-- Their feet stay where they are.

local AvatarIdle = {}

export type State = {
	t: number, -- seconds stood still
	on: number, -- 0 to 1: how much of it's on
	seed: number,
	lean: number, leanV: number, leanTo: number, leanAt: number, -- -1 on the left leg, 1 on the right; when next
	yaw: number, yawV: number, yawTo: number, -- where they look
	nod: number, nodV: number, nodTo: number,
	lookAt: number, -- when they next look somewhere else
	hug: number, -- 0 to 1: warming their hands
	hugTill: number, hugAt: number,
	shake: number, -- the shiver's own clock
}
-- From the pelvis's joint: a hip to the right (out, up), the legs' lengths.
export type Body = { wide: number, rise: number, thigh: number, shin: number,
	seat: number?, -- stood up, how high the pelvis's underside is over the floor
	sunk: number? } -- and how far into it their soles are

local WAIT = 1.1 -- seconds still before any of it
local IN, OUT = 1.2, 0.16 -- seconds for it to come on, and to go as they set off
local SHIFT = 0.2 -- how far the hips go over a leg, as a share of the leg's length
local DROP = 0.085 -- and the free hip drops (radians)

function AvatarIdle.new(seed: number): State
	return {
		t = 0, on = 0, seed = seed % 9973 + 1,
		lean = 0, leanV = 0, leanTo = 0, leanAt = 0, yaw = 0, yawV = 0, yawTo = 0, nod = 0, nodV = 0, nodTo = 0,
		lookAt = 0, hug = 0, hugTill = 0, hugAt = 0, shake = 0,
	}
end

-- (Each player's own run of chances: two side by side don't move as one.)
local function chance(s: State): number
	s.seed = (s.seed * 16807) % 2147483647
	return s.seed / 2147483647
end

local function spring(x: number, v: number, to: number, w: number, dt: number): (number, number)
	local f = 1 + 2 * dt * w
	local k = dt * w * w
	local nv = (v + k * (to - x)) / (f + dt * k)
	return x + dt * nv, nv
end

-- One frame. `still`: stood on their own feet with nothing else to do; `cold`: on snow.
function AvatarIdle.step(s: State, dt: number, still: boolean, cold: boolean)
	dt = math.clamp(dt, 1 / 240, 1 / 15)
	if not still then
		s.t = 0
		s.on = math.max(0, s.on - dt / OUT)
		if s.on == 0 then
			s.lean, s.leanV, s.leanTo, s.yaw, s.yawV, s.yawTo, s.nod, s.nodV, s.nodTo, s.hug = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
		end
		return
	end
	if s.t == 0 then
		s.leanAt, s.lookAt = WAIT + chance(s) * 0.6, WAIT + 1.5 + chance(s) * 2.5
		s.hugAt, s.hugTill = WAIT + 0.8 + chance(s) * 2, 0
	end
	s.t += dt
	if s.t < WAIT and s.on == 0 then
		return
	end
	s.on = math.min(1, s.on + dt / IN)
	if s.t > s.leanAt then
		-- (Onto the other leg, or from the first time on either; now and then square on both.)
		local side = if s.leanTo ~= 0 then -math.sign(s.leanTo) else (if chance(s) < 0.5 then -1 else 1)
		s.leanTo = if s.leanTo ~= 0 and chance(s) < 0.2 then 0 else side * (0.7 + 0.3 * chance(s))
		s.leanAt = s.t + 4.5 + 5 * chance(s)
	end
	if s.t > s.lookAt then
		if s.yawTo == 0 then
			s.yawTo = (if chance(s) < 0.5 then -1 else 1) * (0.3 + 0.35 * chance(s))
			s.nodTo = (chance(s) - 0.5) * 0.22
			s.lookAt = s.t + 1 + 1.4 * chance(s)
		elseif chance(s) < 0.35 then
			s.yawTo = -s.yawTo
			s.lookAt = s.t + 1 + 1.2 * chance(s)
		else
			s.yawTo, s.nodTo = 0, 0
			s.lookAt = s.t + 3 + 5 * chance(s)
		end
	end
	if cold and s.t > s.hugAt then
		s.hugTill = s.t + 3.5 + 2 * chance(s)
		s.hugAt = s.hugTill + 5 + 5 * chance(s)
	end
	local hug = if cold and s.t < s.hugTill then 1 else 0
	s.hug += math.clamp(hug - s.hug, -dt / 0.7, dt / 0.55)
	s.shake += dt
	s.lean, s.leanV = spring(s.lean, s.leanV, s.leanTo, 3.6, dt)
	s.yaw, s.yawV = spring(s.yaw, s.yawV, s.yawTo, 7, dt)
	s.nod, s.nodV = spring(s.nod, s.nodV, s.nodTo, 7, dt)
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- What their hands do meanwhile: how far along each other they're rubbed (-1 to 1), then up to be blown on (0 to 1).
local BLOW = 1.7 -- seconds of that, at the end
function AvatarIdle.warm(s: State): (number, number)
	local lift = ease((s.t - (s.hugTill - BLOW)) / 0.45)
	return math.sin(s.t * 19) * (1 - lift), lift
end

-- How far their hands are up to it (0 to 1).
function AvatarIdle.arms(s: State): number
	return ease(s.hug) * ease(s.on)
end

-- Both legs for a pelvis moved by `root` (at its joint): each ankle stays where it was, or `foot(side)` from there, its
-- leg turned to it and bent to fit, the sole flat. Put in `t`.
function AvatarIdle.legs(t: { [string]: CFrame }, root: CFrame, body: Body, foot: ((number) -> Vector3)?)
	local A = CFrame.Angles
	local long = body.thigh + body.shin
	for _, e in { -1, 1 } do
		local side = if e < 0 then "Left" else "Right"
		local from = Vector3.new(e * body.wide, body.rise, 0)
		local to = root:PointToObjectSpace(from - Vector3.new(0, long, 0) + (if foot then foot(e) else Vector3.zero)) - from
		local d = math.min(to.Magnitude, long * 0.99999)
		local a, b = body.thigh, body.shin
		-- (The knee goes forward: -Z.)
		local bend = math.pi - math.acos(math.clamp((a * a + b * b - d * d) / (2 * a * b), -1, 1))
		local lift = math.acos(math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1))
		-- The line from hip to ankle: swung fore and aft, then out to the side.
		local out = math.atan2(to.X, math.sqrt(to.Y * to.Y + to.Z * to.Z))
		local fore = math.atan2(-to.Z, -to.Y)
		local hip = A(fore, 0, 0) * A(0, 0, out) * A(lift, 0, 0)
		local knee = A(-bend, 0, 0)
		t[side .. "Hip"] = hip
		t[side .. "Knee"] = knee
		t[side .. "Ankle"] = (root * hip * knee).Rotation:Inverse()
	end
end

-- What goes on each joint, before its own animation (in the frame of the part it hangs from).
function AvatarIdle.adds(s: State, body: Body): { [string]: CFrame }
	local A = CFrame.Angles
	local k, hug = ease(s.on), ease(s.hug)
	local long = body.thigh + body.shin
	local lean = s.lean * k
	local cold = hug * k
	-- (A shiver comes and goes in bursts: two quick wobbles that don't keep step.)
	local burst = cold * (0.55 + 0.45 * math.sin(s.shake * 2.9))
	local shiver = burst * (math.sin(s.shake * 47) * 0.6 + math.sin(s.shake * 61 + 1) * 0.4)
	local over, roll = lean * SHIFT * long, lean * DROP
	local function pelvis(down: number): CFrame
		return CFrame.new(over, -down, 0) * A(0, lean * 0.05, roll)
	end
	-- Each ankle stays where it is: as the hips move, its leg turns to it and bends to fit. The hips come down just
	-- far enough for the leg they stand on to reach.
	local function toAnkle(root: CFrame, e: number): Vector3
		local hip = Vector3.new(e * body.wide, body.rise, 0)
		return root:PointToObjectSpace(hip - Vector3.new(0, long, 0)) - hip
	end
	local down = cold * 0.05 * long
	for _ = 1, 3 do
		local p = pelvis(down)
		down += math.max(0, math.max(toAnkle(p, -1).Magnitude, toAnkle(p, 1).Magnitude) - long * 0.9995)
	end
	local root = pelvis(down)
	local t: { [string]: CFrame } = {
		Root = root,
		-- (Their shoulders stay near level, back over their feet; hunched a little when they're cold.)
		Waist = A(-cold * 0.13 + shiver * 0.006, s.yaw * k * 0.22 - lean * 0.05 + shiver * 0.022, -roll * 1.35),
		Neck = A(s.nod * k - cold * 0.14, s.yaw * k * 0.78 + shiver * 0.03, roll * 0.2),
	}
	AvatarIdle.legs(t, root, body)
	for _, e in { -1, 1 } do
		local side = if e < 0 then "Left" else "Right"
		-- The arms hang straight down as the chest tips, a touch behind the move.
		t[side .. "Shoulder"] = A(shiver * 0.02, 0, roll * 0.35 - s.leanV * k * 0.02)
	end
	return t
end

return AvatarIdle
