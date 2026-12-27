--!strict
-- How a car drives inside the cliff lab's experiments (client/LabRide): it can weigh almost
-- nothing, stick to steel up walls and over ceilings, bounce, pass through walls of its own colour
-- or fall onto the ceiling. Speed and steering are the normal car's (shared/CarFeel) with one tune
-- for every car, so a starter car has the same chance as a supercar.
--
-- The car is a point under its wheels (pos) with an up and a nose (fwd). What's round it comes
-- from `cast`, a ray into the world, so tests/labdrive.luau can drive it through rooms made of
-- plain boxes. Everything here is plain maths on `vector`s.

local env = (getfenv(1) :: any)
local CarFeel = (if env.game then require(env.script.Parent.CarFeel) else (require :: any)("./CarFeel")) :: any

local LabDrive = {}

export type Mode = "road" | "feather" | "magnet" | "bounce" | "phase" | "flip"
export type Hit = { pos: vector, normal: vector, steel: boolean? }
-- A ray from `from` along `way` (its length is how far it looks); colour: walls of it are let through.
export type Cast = (from: vector, way: vector, colour: string?) -> Hit?
export type Input = { throttle: number, steer: number, action: boolean }
export type State = {
	mode: Mode,
	pos: vector, -- what it drives on, under its middle
	lift: number, -- how far the wheels hold its middle over that, in the hollow of a curve
	up: vector,
	fwd: vector,
	head: vector, -- in the air: the way over the ground it's heading
	sky: number, -- 1: falls down as usual; -1: falls onto the ceiling (Flip Tunnel)
	rise: number, -- in the air: speed away from the ground it falls to
	grounded: boolean,
	feel: any, -- shared/CarFeel's state: speed, steering
	colour: string?, -- Phase Maze: the arch it last drove through
	top: number?, -- a top speed of its own (each stretch of the Flip Tunnel is faster)
	lead: ((s: any) -> vector?)?, -- the way the lane runs where the car is: hands off, it follows that
	held: boolean, -- the action button was down last step
	events: { string }, -- what happened this step: "land", "bounce", "bigbounce", "flip", "drop", "wall"
}

LabDrive.GRAVITY = 196.2
LabDrive.TUNES = {
	road = { top = 60, accel = 42 },
	feather = { top = 100, accel = 46 },
	magnet = { top = 82, accel = 46 },
	bounce = { top = 42, accel = 60 },
	phase = { top = 48, accel = 44 },
	flip = { top = 70, accel = 50 },
}
LabDrive.FEATHER = 0.2 -- the share of its weight a car keeps in the Feather Field
LabDrive.GLIDE = 0.6 -- and of that, while falling with the action held
LabDrive.BOUNCE = 63 -- a plain bounce: 10 studs up
LabDrive.BIG_BOUNCE = 88 -- held as it lands: 20 studs up

LabDrive.LEAD = 5 -- how quickly a car nobody's steering comes round to its lane (Magnet Mile)
LabDrive.SPIN = 2.6 -- how fast a bouncing car turns (radians a second)

local MIDDLE = 2.5 -- the car's middle over its wheels; it turns over round this
local HALF = 6 -- middle to bumper
local AXLE = 5.5 -- middle to each pair of wheels
local SIDE = 3.6 -- middle to door
local FOOT = 3 -- how far over the wheels the ground ray starts
local STEP = 1 / 60
local MAX_FALL = 160
local ROLL = 6.6 -- radians a second it turns over in the air
local STEEP = 0.6 -- a surface leaning more than this (cosine) is a wall, not a floor
local UP = vector.create(0, 1, 0)

local function unit(v: vector, fallback: vector): vector
	local m = vector.magnitude(v)
	return if m > 1e-5 then v / m else fallback
end

-- v turned round `axis` (unit) by `a` radians.
local function turned(v: vector, axis: vector, a: number): vector
	local c, s = math.cos(a), math.sin(a)
	return v * c + vector.cross(axis, v) * s + axis * (vector.dot(axis, v) * (1 - c))
end

local function onto(v: vector, normal: vector): vector
	return v - normal * vector.dot(v, normal)
end

function LabDrive.new(mode: Mode, pos: vector, fwd: vector): State
	local f = unit(onto(fwd, UP), vector.create(0, 0, -1))
	return {
		mode = mode,
		pos = pos,
		lift = 0,
		up = UP,
		fwd = f,
		head = f,
		sky = 1,
		rise = 0,
		grounded = true,
		feel = CarFeel.new(),
		colour = nil,
		top = nil,
		lead = nil,
		held = false,
		events = {},
	}
end

-- Through a gate: the car changes, keeping its speed. Its weight comes back the right way up.
function LabDrive.setMode(s: State, mode: Mode)
	s.mode = mode
	s.sky = 1
	s.colour = nil
	s.top = nil
	if vector.dot(s.up, UP) < STEEP and s.grounded then
		LabDrive.drop(s)
	end
end

-- Lets go of whatever it's driving on, keeping the way it was going.
function LabDrive.drop(s: State)
	local sky = UP * s.sky
	local flat = onto(s.fwd, sky)
	if vector.magnitude(flat) > 0.2 then
		s.head = unit(flat, s.head)
	else
		-- Nose straight up (or down) a wall: it tips back onto its wheels facing the wall (or away).
		s.head = unit(onto(s.up, sky) * -math.sign(vector.dot(s.fwd, sky)), s.head)
	end
	s.pos += s.up * s.lift
	s.lift = 0
	local v = s.fwd * s.feel.speed
	s.rise = vector.dot(v, sky)
	s.feel.speed = vector.dot(v, s.head)
	s.grounded = false
end

function LabDrive.velocity(s: State): vector
	if s.grounded then
		return s.fwd * s.feel.speed
	end
	return s.head * s.feel.speed + UP * (s.sky * s.rise)
end

local function tuneOf(s: State): any
	local t = (LabDrive.TUNES :: any)[s.mode]
	return if s.top then { top = s.top, accel = t.accel } else t
end

-- Keeps the bumpers and doors out of walls: how far the car really moves along `way` this step.
local function slide(s: State, middle: vector, nose: vector, way: vector, dt: number, cast: Cast, up: vector): vector
	local speed = vector.magnitude(way)
	local side = unit(vector.cross(nose, up), vector.create(1, 0, 0))
	if speed > 0.01 then
		local d = way / speed
		local nearest: Hit? = nil
		local far = HALF + speed * dt
		for i = -1, 1 do
			local from = middle + side * (i * SIDE * 0.7)
			local h = cast(from, d * far, s.colour)
			if h and vector.dot(h.normal, up) < STEEP and vector.dot(h.normal, d) < -0.05 then
				local gap = vector.dot(h.pos - from, d)
				if nearest == nil or gap < far then
					nearest, far = h, gap
				end
			end
		end
		if nearest then
			local n = unit(onto(nearest.normal, up), -d)
			local into = -vector.dot(d, n)
			if into > 0 then
				if into * math.abs(s.feel.speed) > 25 then
					table.insert(s.events, "wall")
				end
				way += n * (into * speed)
				s.feel.speed *= 1 - into * into
				way += n * (math.max(HALF - far, 0) * into * 10)
			end
		end
	end
	for _, q in { -1, 1 } do
		local h = cast(middle, side * (q * SIDE), s.colour)
		if h and math.abs(vector.dot(h.normal, up)) < STEEP then
			local gap = vector.dot(h.pos - middle, side * q)
			way += side * (-q * (SIDE - gap) * 12)
		end
	end
	return way
end

local function groundStep(s: State, dt: number, input: Input, cast: Cast)
	s.fwd = unit(turned(s.fwd, s.up, -s.feel.turn * dt), s.fwd)
	local lane = if s.lead and math.abs(input.steer) < 0.15 and s.feel.speed > 8 then s.lead(s) else nil
	if lane then
		-- Hands off the wheel it eases round to the lane, if it's more or less going that way.
		local want = unit(onto(lane, s.up), s.fwd)
		local a = math.atan2(vector.dot(vector.cross(s.fwd, want), s.up), vector.dot(s.fwd, want))
		if math.abs(a) < 0.7 then
			s.fwd = unit(turned(s.fwd, s.up, a * (1 - math.exp(-LabDrive.LEAD * dt))), s.fwd)
		end
	end
	local way = slide(s, s.pos + s.up * MIDDLE, s.fwd, s.fwd * s.feel.speed, dt, cast, s.up)
	s.pos += way * dt
	local sky = UP * s.sky
	-- A light car leaves a ramp's lip at once; the others hold on over small bumps.
	local reach = if s.mode == "feather" then 0.35 else 0.6 + math.abs(s.feel.speed) * dt * 0.35
	local h = cast(s.pos + s.up * FOOT, s.up * -(FOOT + reach), s.colour)
	local holds = h ~= nil and ((s.mode == "magnet" and h.steel == true) or vector.dot(h.normal, sky) > STEEP)
	if not (h and holds) then
		if vector.dot(s.up, sky) < STEEP then
			table.insert(s.events, "drop")
		end
		LabDrive.drop(s)
		return
	end
	s.pos = h.pos
	-- It stands on its front and back wheels, so on a curve it spans the hollow instead of its nose
	-- going into the steel.
	local normal, lift = h.normal, 0
	local ends = {}
	for i, q in { 1, -1 } do
		local e = cast(s.pos + s.up * (FOOT + s.lift) + s.fwd * (q * AXLE), s.up * -(FOOT * 2 + s.lift), s.colour)
		if e and vector.dot(e.normal, h.normal) > STEEP then
			ends[i] = e.pos
		end
	end
	if ends[1] and ends[2] then
		local along = unit(ends[1] - ends[2], s.fwd)
		normal = unit(onto(h.normal, along), h.normal)
		lift = math.max(vector.dot((ends[1] + ends[2]) / 2 - h.pos, normal), 0)
	end
	s.lift += (lift - s.lift) * (1 - math.exp(-40 * dt))
	s.up = unit(s.up + (normal - s.up) * (1 - math.exp(-60 * dt)), normal)
	s.fwd = unit(onto(s.fwd, s.up), s.fwd)
end

-- Turns the car over in the air until its wheels point the way it falls, round its middle.
local function level(s: State, middle: vector, dt: number)
	local sky = UP * s.sky
	local lean = math.acos(math.clamp(vector.dot(s.up, sky), -1, 1))
	if lean > 1e-3 then
		-- Upside down it rolls over sideways (nose still leading); otherwise the short way.
		local axis = if lean > 1.9 then s.fwd else unit(vector.cross(s.up, sky), s.fwd)
		local a = math.min(lean, ROLL * dt)
		s.up = unit(turned(s.up, axis, a), sky)
		s.fwd = unit(turned(s.fwd, axis, a), s.fwd)
	end
	s.fwd = unit(onto(s.fwd + (s.head - s.fwd) * (1 - math.exp(-9 * dt)), s.up), s.fwd)
	s.pos = middle - s.up * MIDDLE
end

local function airStep(s: State, dt: number, input: Input, cast: Cast)
	local sky = UP * s.sky
	s.head = unit(onto(turned(s.head, sky, -s.feel.turn * dt), sky), s.head)
	local weight = LabDrive.GRAVITY
	if s.mode == "feather" then
		weight *= LabDrive.FEATHER * (if input.action and s.rise < 0 then LabDrive.GLIDE else 1)
	end
	local before = s.rise
	s.rise = math.max(s.rise - weight * dt, -MAX_FALL)
	local climb = (before + s.rise) / 2 * dt
	local middle = s.pos + s.up * MIDDLE
	middle += slide(s, middle, s.head, s.head * s.feel.speed, dt, cast, sky) * dt
	if climb > 0 then
		local h = cast(middle, sky * (MIDDLE + 2 + climb), s.colour)
		if h then
			climb = math.max(vector.dot(h.pos - middle, sky) - MIDDLE - 2, 0)
			s.rise = 0
		end
	else
		local h = cast(middle, sky * -(MIDDLE - climb + 0.05), s.colour)
		if h and vector.dot(h.normal, sky) > STEEP then
			s.pos = h.pos
			if s.mode == "bounce" then
				-- (A bounce up never needs the wheels to stay down, so it's still in the air.)
				s.rise = if input.action then LabDrive.BIG_BOUNCE else LabDrive.BOUNCE
				table.insert(s.events, if input.action then "bigbounce" else "bounce")
				level(s, s.pos + sky * MIDDLE, dt)
				return
			end
			table.insert(s.events, "land")
			s.grounded = true
			s.rise = 0
			s.up = if vector.dot(s.up, sky) > 0.9 then s.up else sky
			s.fwd = unit(onto(s.head, s.up), s.fwd)
			return
		end
	end
	level(s, middle + sky * climb, dt)
end

local function one(s: State, dt: number, input: Input, cast: Cast)
	local tune = tuneOf(s)
	if not s.grounded and s.mode ~= "bounce" then
		-- In the air the engine does little: a touch more or less speed, and steering.
		local floaty = s.mode == "feather"
		tune = { top = tune.top, accel = if floaty then 10 else 4, brake = if floaty then 0.35 else 0.1, turn = if floaty then 0.8 else 0.5 }
	end
	local coasting = not s.grounded and math.abs(input.throttle) < 0.05
	local speed = s.feel.speed
	s.feel = CarFeel.step(s.feel, dt, input.throttle, input.steer, false, tune)
	if coasting and s.mode ~= "bounce" then
		s.feel.speed = speed
	end
	if s.mode == "bounce" then
		-- Bouncing, it spins on the spot as well as on the move, whichever way it's rolling.
		s.feel.turn += (input.steer * LabDrive.SPIN - s.feel.turn) * (1 - math.exp(-9 * dt))
	end
	local pressed = input.action and not s.held
	s.held = input.action
	if s.grounded and pressed then
		if s.mode == "flip" then
			s.sky = -s.sky
			LabDrive.drop(s)
			s.rise = 0
			table.insert(s.events, "flip")
		elseif s.mode == "magnet" and vector.dot(s.up, UP) < STEEP then
			LabDrive.drop(s)
			table.insert(s.events, "drop")
		end
	elseif s.grounded and s.mode == "bounce" then
		LabDrive.drop(s)
	end
	if s.grounded then
		groundStep(s, dt, input, cast)
	else
		airStep(s, dt, input, cast)
	end
end

-- The chase camera's own up and nose, coming round after the car's so the view turns with it: floor,
-- wall or ceiling, up on the screen is always up for the car. snap: no turning motion (Reduce motion).
function LabDrive.follow(up: vector, fwd: vector, s: State, dt: number, snap: boolean?): (vector, vector)
	if snap then
		return s.up, s.fwd
	end
	local lean = math.acos(math.clamp(vector.dot(up, s.up), -1, 1))
	if lean > 1e-4 then
		local axis = if lean > 2.6 then fwd else unit(vector.cross(up, s.up), fwd)
		local a = lean * (1 - math.exp(-7 * dt))
		up = unit(turned(up, axis, a), s.up)
		fwd = turned(fwd, axis, a)
	end
	local want = onto(s.fwd, up)
	if vector.magnitude(want) > 0.2 then
		want = unit(want, fwd)
		local flat = unit(onto(fwd, up), want)
		local a = math.atan2(vector.dot(vector.cross(flat, want), up), vector.dot(flat, want))
		fwd = turned(flat, up, a * (1 - math.exp(-4.5 * dt)))
	end
	return up, unit(onto(fwd, up), fwd)
end

-- Drives the car on by dt seconds. Long frames are taken in short steps, so it can't jump through
-- a floor when a phone stutters. s.events lists what happened.
function LabDrive.step(s: State, dt: number, input: Input, cast: Cast)
	s.events = {}
	dt = math.min(dt, 0.25)
	local n = math.max(math.ceil(dt / STEP - 0.01), 1)
	for _ = 1, n do
		one(s, dt / n, input, cast)
	end
end

return LabDrive
