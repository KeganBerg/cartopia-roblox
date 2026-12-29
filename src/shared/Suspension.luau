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

-- The springs: how stiff (a second squared) and how quickly they settle (a second): a soft bob and a
-- half a second, that comes back past level once or twice before it's gone.
local STIFF, DAMP = 105, 6.8
-- How far the body tips (radians) for each stud a second squared, and at most: far enough to see from
-- the chase camera. (It tips up off the far springs more than down onto the near ones: BUMP, DROOP.)
local ROLL, ROLL_MOST = 0.0013, 0.088
local SQUAT, SQUAT_MOST, DIVE, DIVE_MOST = 0.0018, 0.055, 0.0013, 0.075
-- The body never sits lower over a wheel than this (studs: the room in the wheel arches), nor
-- higher over it than this. It's slowed into either end over SOFT studs, not stopped dead.
Suspension.BUMP = 0.26
Suspension.DROOP = 0.45
local SOFT = 0.16
-- The steepest ground a car lies along (radians), and how far below or above its middle a wheel
-- still looks for the ground (studs): past that it hangs.
Suspension.STEEP = 0.6
Suspension.REACH = 4
-- A wheel follows the ground this fast (a second; quicker the faster it's going): a kerb is climbed, not
-- jumped onto.
local FOLLOW = 26
-- Ground that drops away quicker than this under a wheel (studs) has left it hanging: the wheel falls
-- after it (studs a second squared) as the car carries on the way it was pointing.
local LEFT, FALL = 0.4, 60
-- And how fast it tips over an edge, at most (radians a second).
local SWING = 1.3
-- In the air the nose comes round to the way the car's flying: this much of it, at most.
local ARC, ARC_MOST = 0.35, 0.15
-- The road's own small roughness, felt from a crawl up: how high (studs), and how long a ripple is.
local ROUGH, RIPPLE = 0.022, 7.3
-- A motorbike leans until its weight balances the bend (studs a second squared), as far as this.
local WEIGHT, LEAN_MOST = 150, 0.55

export type Drive = {
	ahead: number, -- how hard it's pulling away (studs a second squared, negative braking)
	side: number, -- and how hard it's being turned, positive to the right
	y: number, -- how high the spot under its middle is
	speed: number?, -- studs a second (for the feel of the road)
}

export type Wheel = { x: number, z: number, y: number? } -- (y: how high its hub is)

export type State = {
	wheels: { Wheel },
	hub: number, -- how high the hubs are: what the body tilts about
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
	flying: boolean, -- no wheel on anything
	hang: { number }, -- how fast each wheel's falling after ground that's gone (0: it's on it)
	gone: number, -- how far it's driven
	-- The body on its springs, over that plane, and how fast it's moving.
	bh: number,
	hv: number,
	bp: number,
	pv: number,
	br: number,
	rv: number,
	-- Where it's drawn: that, eased into the ends of the springs' travel.
	h: number,
	p: number,
	r: number,
	lean: number, -- a motorbike's, wheels and all
	lift: { number }, -- each wheel over that plane
}

-- A car standing still, its wheels at these spots (none known: a middling car's).
function Suspension.new(wheels: { Wheel }?): State
	local list: { Wheel } = if wheels and #wheels >= 2 then wheels else { { x = -3, z = -5 }, { x = 3, z = -5 }, { x = -3, z = 5 }, { x = 3, z = 5 } }
	local left, right = math.huge, -math.huge
	local hub = 0
	for _, w in list do
		hub += (w.y or 1.3) / #list
		left, right = math.min(left, w.x), math.max(right, w.x)
	end
	return {
		wheels = list,
		hub = hub,
		bike = right - left < 1.5,
		high = table.create(#list, 0),
		y = 0,
		pitch = 0,
		roll = 0,
		vy = 0,
		vPitch = 0,
		vRoll = 0,
		last = nil,
		flying = false,
		hang = table.create(#list, 0),
		gone = 0,
		bh = 0,
		hv = 0,
		bp = 0,
		pv = 0,
		br = 0,
		rv = 0,
		h = 0,
		p = 0,
		r = 0,
		lean = 0,
		lift = table.create(#list, 0),
	}
end

-- Stands it on the ground its wheels have now (s.high), as if it always had.
function Suspension.rest(s: State)
	local n, mx, mz, mean = #s.wheels, 0, 0, 0
	for i, w in s.wheels do
		mx += w.x / n
		mz += w.z / n
		mean += s.high[i] / n
	end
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
	s.pitch = math.clamp(math.atan(-along), -Suspension.STEEP, Suspension.STEEP)
	s.roll = math.clamp(math.atan(across), -Suspension.STEEP, Suspension.STEEP)
	s.y = mean - across * mx - along * mz
end

-- A knock (a crash, a bump): how hard, in studs a second, along the car and across it.
function Suspension.jolt(s: State, ahead: number, side: number)
	s.pv += math.clamp(ahead * 0.014, -0.6, 0.6)
	s.rv += math.clamp(side * 0.014, -0.6, 0.6)
	s.hv += math.clamp((math.abs(ahead) + math.abs(side)) * 0.03, 0, 1.5)
end

-- Somebody getting in (or out): the car sinks a little towards their side (the driver's, the left).
function Suspension.board(s: State)
	s.hv -= 1.5
	s.rv += 0.5
end

local function spring(x: number, v: number, target: number, dt: number): (number, number)
	v += (target - x) * STIFF * dt
	v *= math.exp(-DAMP * dt)
	return x + v * dt, v
end

-- The smaller of two, rounded off where they meet (over `m`).
local function softMin(a: number, b: number, m: number): number
	local k = math.max(m - math.abs(a - b), 0) / m
	return math.min(a, b) - k * k * m / 4
end

-- `x` held inside `most` either way, closing on it gently.
local function within(x: number, most: number): number
	return most * math.tanh(x / most)
end

-- The road's ripple at `d` studs along, this far out to the side.
local function ripple(d: number, x: number): number
	local a = d / RIPPLE + x * 1.7
	return (math.sin(a) + math.sin(a * 2.27 + 1.3) * 0.6 + math.sin(a * 0.41 + x) * 0.8) / 2.4
end

-- One step. `under[i]` is how high the ground is under wheel i over the middle's spot (nil: none
-- there, it hangs); no `under` at all: flat ground.
function Suspension.step(s: State, dt: number, d: Drive, under: { number? }?)
	if dt <= 0 then
		return
	end
	local rise = if s.last then d.y - s.last else 0
	s.last = d.y
	if math.abs(rise) > 12 then
		-- (Moved somewhere else.)
		rise = 0
		s.vy = 0
	end
	local speed = d.speed or 0
	s.gone += speed * dt

	-- The wheels on their ground, or falling after it where it's dropped away: the car itself goes on
	-- the way it was pointing.
	local k = 1 - math.exp(-(FOLLOW + math.abs(speed) * 0.6) * dt)
	local n = #s.wheels
	local mx, mz = 0, 0
	for _, w in s.wheels do
		mx += w.x / n
		mz += w.z / n
	end
	local across, along = if s.bike then 0 else math.tan(s.roll), -math.tan(s.pitch)
	local flying = under ~= nil
	local held: { number? } = {}
	for i, w in s.wheels do
		local g = if under then under[i] else 0
		-- (Where the car standing as it was has this wheel now.)
		local was = s.y - (if s.flying then 0 else rise) + across * w.x + along * w.z
		if g and g > was - LEFT - s.hang[i] * dt then
			flying = false
			s.hang[i] = 0
		else
			held[i] = was
		end
	end
	if flying then
		-- All of them off: it flies as it left, nose coming round to the way it's going, over the spot
		-- it's really at.
		local ease = 1 - math.exp(-3.2 * dt)
		local way = math.atan2(rise / dt, math.max(math.abs(speed), 25)) * (if speed < -1 then -1 else 1)
		local nose = math.clamp(way * ARC, -ARC_MOST, ARC_MOST)
		across += (0 - across) * ease
		along += (-math.tan(nose) - along) * ease
		local y = (s.y - (if s.flying then 0 else rise)) * math.exp(-14 * dt)
		for i, w in s.wheels do
			s.high[i] = y + across * w.x + along * w.z
			s.hang[i] = 0
		end
	else
		for i in s.wheels do
			local h = held[i]
			if h then
				s.hang[i] = math.min(s.hang[i] + FALL * dt, 30)
				s.high[i] = math.max(h - s.hang[i] * dt, (under and under[i]) or -Suspension.REACH)
			else
				local g: number = (under and under[i]) or 0
				s.high[i] += (g - s.high[i]) * k
			end
		end
	end
	s.flying = flying
	local mean = 0
	for i in s.wheels do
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
	across = if xx > 0.5 and not s.bike then xh / xx else 0
	along = if zz > 0.5 then zh / zz else 0
	local pitch = math.clamp(math.atan(-along), -Suspension.STEEP, Suspension.STEEP)
	local roll = math.clamp(math.atan(across), -Suspension.STEEP, Suspension.STEEP)
	if flying or next(held) ~= nil then
		-- (Coming off an edge it swings over; it doesn't flick.)
		pitch = s.pitch + math.clamp(pitch - s.pitch, -SWING * dt, SWING * dt)
		roll = s.roll + math.clamp(roll - s.roll, -SWING * dt, SWING * dt)
		across, along = if s.bike then 0 else math.tan(roll), -math.tan(pitch)
	end
	local y = mean - across * mx - along * mz

	-- However the ground moves the wheels, the body is late to follow: that's what its springs are.
	local vy = (rise + y - s.y) / dt
	local vPitch, vRoll = (pitch - s.pitch) / dt, (roll - s.roll) / dt
	s.hv = math.clamp(s.hv - (vy - s.vy) * (if flying then 0.15 else 0.6), -11, 9)
	s.pv = math.clamp(s.pv - (vPitch - s.vPitch) * 0.7, -1.5, 1.5)
	s.rv = math.clamp(s.rv - (vRoll - s.vRoll) * 0.7, -1.5, 1.5)
	s.y, s.pitch, s.roll, s.vy, s.vPitch, s.vRoll = y, pitch, roll, vy, vPitch, vRoll

	local wantR = if s.bike then 0 else within(d.side * ROLL, ROLL_MOST)
	local wantP = if d.ahead > 0 then within(d.ahead * SQUAT, SQUAT_MOST) else within(d.ahead * DIVE, DIVE_MOST)
	s.bh, s.hv = spring(s.bh, s.hv, if flying then Suspension.DROOP * 0.6 else 0, dt)
	s.bp, s.pv = spring(s.bp, s.pv, if flying then 0 else wantP, dt)
	s.br, s.rv = spring(s.br, s.rv, if flying then 0 else wantR, dt)
	if s.bike then
		local want = math.clamp(math.atan(d.side / WEIGHT), -LEAN_MOST, LEAN_MOST)
		s.lean += (want - s.lean) * (1 - math.exp(-7 * dt))
	end

	-- Each wheel off that plane: the ground's own shape, and the road rippling under them.
	local rough = if flying or s.bike then 0 else ROUGH * math.clamp(math.abs(speed) / 45, 0, 1)
	for i, w in s.wheels do
		s.lift[i] = if s.bike then 0 else math.clamp(s.high[i] - (y + across * w.x + along * w.z), -0.2, 0.2) + rough * ripple(s.gone - w.z, w.x)
	end

	-- The springs only have so far to go: the body never drops onto a tyre, nor lifts off its wheels.
	-- (It's slowed to a stop at the ends, so nothing knocks.)
	local h, p, r = s.bh, within(s.bp, DIVE_MOST * 1.5), within(s.br, ROLL_MOST * 1.5)
	local low, top = math.huge, -math.huge
	for i, w in s.wheels do
		local room = r * w.x - p * w.z - s.lift[i]
		low, top = math.min(low, room), math.max(top, room)
	end
	local span = (Suspension.BUMP + Suspension.DROOP) * 0.96
	if top - low > span then
		-- (Tipped further than they can reach: a little less of everything.)
		local f = span / (top - low)
		p *= f
		r *= f
		for i in s.lift do
			s.lift[i] *= f
		end
		low *= f
		top *= f
	end
	local least, most = -Suspension.BUMP - low, Suspension.DROOP - top
	local ease = math.min(SOFT, (most - least) * 0.5)
	-- (Drawn as deep as BUMP at the very most.)
	h = -softMin(-h, -least, ease)
	h = math.clamp(softMin(h, most, ease), least, most)
	s.h, s.p, s.r = h, p, r
end

-- Where the wheels' plane is, from the spot on the ground under the car's middle. (A bike leans the
-- way it's turning, wheels and all: right side down.)
function Suspension.ground(s: State): CFrame
	return CFrame.new(0, s.y, 0) * CFrame.Angles(s.pitch, 0, 0) * CFrame.Angles(0, 0, s.roll - s.lean)
end

-- And where the body is on its springs, from that plane. (It tilts about the hubs: about the ground,
-- the arches would swing out sideways through the wheels.)
function Suspension.body(s: State): CFrame
	return CFrame.new(0, s.h + s.hub, 0) * CFrame.Angles(s.p, 0, 0) * CFrame.Angles(0, 0, s.r) * CFrame.new(0, -s.hub, 0)
end

return Suspension
