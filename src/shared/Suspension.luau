--!strict
-- A car's suspension: the wheels stay on the ground and the body rides over them on springs. It
-- lies along the hill it's on, squats pulling away, dives on the brakes, rolls out of a bend, floats
-- over a crest and sinks onto its springs when it lands. A motorbike leans into its bends instead.
--
-- Only how the car is drawn (client/CarDrive, client/OtherCars): how it drives is shared/CarFeel's.
-- Plain arithmetic, so tests/suspension.luau can drive it.
--
-- Everything is in the avatar's way round: X to the right, the nose towards -Z, measured from the
-- spot on the ground under the car's middle.

local Suspension = {}

-- The springs: how stiff (a second squared) and how quickly they settle (a second). About two
-- bobs a second, gone in a bob and a half.
local STIFF, DAMP = 150, 11.5
-- How far the body tips (radians) for each stud a second squared, and at most.
local ROLL, ROLL_MOST = 0.0009, 0.05
local PITCH, SQUAT_MOST, DIVE_MOST = 0.0009, 0.03, 0.045
-- The body never sits lower over a wheel than this (studs: the room in the wheel arches), nor
-- higher over it than this.
Suspension.BUMP = 0.22
Suspension.DROOP = 0.32
-- The steepest ground a car lies along (radians), and how far below or above its middle a wheel
-- still looks for the ground (studs): past that it hangs.
Suspension.STEEP = 0.6
Suspension.REACH = 4
-- A wheel follows the ground this fast (a second): a kerb is climbed, not jumped onto.
local FOLLOW = 26
-- A motorbike leans until its weight balances the bend (studs a second squared), as far as this.
local WEIGHT, LEAN_MOST = 150, 0.55

export type Drive = {
	ahead: number, -- how hard it's pulling away (studs a second squared, negative braking)
	side: number, -- and how hard it's being turned, positive to the right
	y: number, -- how high the spot under its middle is
}

export type Wheel = { x: number, z: number }

export type State = {
	wheels: { Wheel },
	bike: boolean,
	high: { number }, -- each wheel's ground, over the middle's spot
	-- The plane its wheels stand on, and how fast that's moving.
	y: number,
	pitch: number,
	roll: number,
	vy: number,
	vPitch: number,
	vRoll: number,
	last: number?, -- the middle's height last step
	-- The body on its springs, over that plane.
	h: number,
	hv: number,
	p: number,
	pv: number,
	r: number,
	rv: number,
	lean: number, -- a motorbike's, wheels and all
	lift: { number }, -- each wheel over that plane
}

-- A car standing still, its wheels at these spots (none known: a middling car's).
function Suspension.new(wheels: { Wheel }?): State
	local list: { Wheel } = if wheels and #wheels >= 2 then wheels else { { x = -3, z = -5 }, { x = 3, z = -5 }, { x = -3, z = 5 }, { x = 3, z = 5 } }
	local left, right = math.huge, -math.huge
	for _, w in list do
		left, right = math.min(left, w.x), math.max(right, w.x)
	end
	return {
		wheels = list,
		bike = right - left < 1.5,
		high = table.create(#list, 0),
		y = 0,
		pitch = 0,
		roll = 0,
		vy = 0,
		vPitch = 0,
		vRoll = 0,
		last = nil,
		h = 0,
		hv = 0,
		p = 0,
		pv = 0,
		r = 0,
		rv = 0,
		lean = 0,
		lift = table.create(#list, 0),
	}
end

-- A knock (a crash, a bump): how hard, in studs a second, along the car and across it.
function Suspension.jolt(s: State, ahead: number, side: number)
	s.pv += math.clamp(ahead * 0.012, -0.5, 0.5)
	s.rv += math.clamp(side * 0.014, -0.6, 0.6)
	s.hv += math.clamp((math.abs(ahead) + math.abs(side)) * 0.03, 0, 1.5)
end

-- Somebody getting in (or out): the car sinks a little towards their side (the driver's, the left).
function Suspension.board(s: State)
	s.hv -= 1.1
	s.rv += 0.4
end

local function spring(x: number, v: number, target: number, dt: number): (number, number)
	v += (target - x) * STIFF * dt
	v *= math.exp(-DAMP * dt)
	return x + v * dt, v
end

-- One step. `under[i]` is how high the ground is under wheel i over the middle's spot (nil: none
-- there, it hangs); no `under` at all: flat ground.
function Suspension.step(s: State, dt: number, d: Drive, under: { number? }?)
	if dt <= 0 then
		return
	end
	-- The wheels on their ground. In the air they hang a little under the body.
	local k = 1 - math.exp(-FOLLOW * dt)
	local flying = under ~= nil
	local mean = 0
	local n = #s.wheels
	local mx, mz = 0, 0
	for i, w in s.wheels do
		mx += w.x / n
		mz += w.z / n
		if under and under[i] then
			flying = false
		end
	end
	for i in s.wheels do
		local g = if under then under[i] else 0
		if g then
			s.high[i] += (g - s.high[i]) * k
		elseif flying then
			s.high[i] += (0 - s.high[i]) * (1 - math.exp(-3 * dt))
		end
		-- (One wheel over an edge stays level with where it was.)
		mean += s.high[i] / n
	end
	-- The plane nearest all of them.
	local xx, zz, xh, zh = 0, 0, 0, 0
	for i, w in s.wheels do
		local x, z, h = w.x - mx, w.z - mz, s.high[i] - mean
		xx += x * x
		zz += z * z
		xh += x * h
		zh += z * h
	end
	local across = if xx > 0.5 and not s.bike then xh / xx else 0
	local along = if zz > 0.5 then zh / zz else 0
	local pitch = math.clamp(math.atan(-along), -Suspension.STEEP, Suspension.STEEP)
	local roll = math.clamp(math.atan(across), -Suspension.STEEP, Suspension.STEEP)
	local y = mean - across * mx - along * mz

	-- However the ground moves the wheels, the body is late to follow: that's what its springs are.
	local rise = if s.last then d.y - s.last else 0
	s.last = d.y
	if math.abs(rise) > 12 then
		-- (Moved somewhere else.)
		rise = 0
		s.vy = 0
	end
	local vy = (rise + y - s.y) / dt
	local vPitch, vRoll = (pitch - s.pitch) / dt, (roll - s.roll) / dt
	s.hv = math.clamp(s.hv - (vy - s.vy), -9, 9)
	s.pv = math.clamp(s.pv - (vPitch - s.vPitch), -1.5, 1.5)
	s.rv = math.clamp(s.rv - (vRoll - s.vRoll), -1.5, 1.5)
	s.y, s.pitch, s.roll, s.vy, s.vPitch, s.vRoll = y, pitch, roll, vy, vPitch, vRoll

	local wantR = if s.bike then 0 else math.clamp(d.side * ROLL, -ROLL_MOST, ROLL_MOST)
	s.h, s.hv = spring(s.h, s.hv, if flying then Suspension.DROOP * 0.8 else 0, dt)
	s.p, s.pv = spring(s.p, s.pv, math.clamp(d.ahead * PITCH, -DIVE_MOST, SQUAT_MOST), dt)
	s.r, s.rv = spring(s.r, s.rv, wantR, dt)
	if s.bike then
		local want = math.clamp(math.atan(d.side / WEIGHT), -LEAN_MOST, LEAN_MOST)
		s.lean += (want - s.lean) * (1 - math.exp(-7 * dt))
	end

	-- The springs only have so far to go: the body never drops onto a tyre, nor lifts off its wheels.
	s.p = math.clamp(s.p, -DIVE_MOST * 1.4, DIVE_MOST * 1.4)
	s.r = math.clamp(s.r, -ROLL_MOST * 1.3, ROLL_MOST * 1.3)
	local low, top = math.huge, -math.huge
	for i, w in s.wheels do
		s.lift[i] = if s.bike then 0 else math.clamp(s.high[i] - (y + across * w.x + along * w.z), -0.25, 0.25)
		local room = s.h + s.r * w.x - s.p * w.z - s.lift[i]
		low, top = math.min(low, room), math.max(top, room)
	end
	local span = Suspension.BUMP + Suspension.DROOP
	if top - low > span then
		-- (Tipped further than they can reach: a little less of everything.)
		local f = span / (top - low)
		s.p *= f
		s.r *= f
		for i in s.lift do
			s.lift[i] *= f
		end
		low, top = s.h + (low - s.h) * f, s.h + (top - s.h) * f
	end
	if low < -Suspension.BUMP then
		s.h += -Suspension.BUMP - low
		s.hv = math.max(s.hv, 0)
	elseif top > Suspension.DROOP then
		s.h -= top - Suspension.DROOP
		s.hv = math.min(s.hv, 0)
	end
end

-- Where the wheels' plane is, from the spot on the ground under the car's middle. (A bike leans the
-- way it's turning, wheels and all: right side down.)
function Suspension.ground(s: State): CFrame
	return CFrame.new(0, s.y, 0) * CFrame.Angles(s.pitch, 0, 0) * CFrame.Angles(0, 0, s.roll - s.lean)
end

-- And where the body is on its springs, from that plane.
function Suspension.body(s: State): CFrame
	return CFrame.new(0, s.h, 0) * CFrame.Angles(s.p, 0, 0) * CFrame.Angles(0, 0, s.r)
end

return Suspension
