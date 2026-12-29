--!strict
-- The sparks a held drift builds up (client/DriftFx draws them): gold as the back tyres break loose, orange
-- once it's been held a while, blue for a long one, and one last burst when it's let go. Plain maths, so
-- tests/driftsparks.luau can check it.

local DriftSparks = {}

DriftSparks.FROM = math.rad(9) -- a slide gentler than this throws up nothing
DriftSparks.FULL = math.rad(39) -- and from here it's at its thickest
DriftSparks.ORANGE = 0.95 -- seconds held
DriftSparks.BLUE = 2.1
DriftSparks.GRACE = 0.3 -- a slide that swings through the middle to the other side is still the same drift

export type Level = {
	hex: { string }, -- along each spark's life
	rate: number, -- sparks a second off a loaded tyre at a full slide
	big: number,
	fast: number, -- studs a second, the quickest
}
DriftSparks.LEVELS = {
	{ hex = { "#ffe08a", "#ffb52e", "#ff6a12" }, rate = 110, big = 1, fast = 26 },
	{ hex = { "#ffe9b0", "#ff8a22", "#ff3d12" }, rate = 150, big = 1.2, fast = 32 },
	{ hex = { "#9adcff", "#2f9bff", "#5a35ff" }, rate = 190, big = 1.4, fast = 38 },
} :: { Level }

-- 0 where a slide of `slip` radians starts to show, 1 at a full one.
function DriftSparks.strength(slip: number): number
	return math.clamp((math.abs(slip) - DriftSparks.FROM) / (DriftSparks.FULL - DriftSparks.FROM), 0, 1)
end

function DriftSparks.level(secs: number): number
	return if secs > DriftSparks.BLUE then 3 elseif secs > DriftSparks.ORANGE then 2 else 1
end

export type Run = {
	secs: number, -- how long this drift has been held
	idle: number, -- and how long since it last slid
}
function DriftSparks.new(): Run
	return { secs = 0, idle = 0 }
end

-- One frame. `held` is false once the driver has let go (nil: nobody can tell, another player's car, so the
-- slide itself says). Returns whether sparks fly this frame, and the level of the burst if the drift has just
-- ended (nil for one too short to have built up).
function DriftSparks.step(r: Run, dt: number, slip: number, held: boolean?): (boolean, number?)
	local sliding = math.abs(slip) > DriftSparks.FROM
	if held ~= false and sliding then
		r.secs += dt
		r.idle = 0
		return true, nil
	end
	if r.secs <= 0 then
		return false, nil
	end
	r.idle += dt
	if held ~= false and r.idle < DriftSparks.GRACE then
		return false, nil
	end
	local level = DriftSparks.level(r.secs)
	r.secs, r.idle = 0, 0
	return false, if level > 1 then level else nil
end

-- Which way a car sliding by `slip` (shared/Drift, +: going left of its nose) is going, and which way is the
-- outside of its bend: x and z of each in the avatar's frame, the nose towards -Z.
function DriftSparks.ways(slip: number): (number, number, number, number)
	local s, c = math.sin(slip), math.cos(slip)
	local out = if slip < 0 then -1 else 1
	return -s, -c, -c * out, s * out
end

-- How hard a back tyre at `x` (+: the avatar's right) works: the outside one carries the car.
function DriftSparks.load(x: number, slip: number): number
	if x == 0 then
		return 1 -- a motorbike's only one
	end
	return if (x < 0) == (slip >= 0) then 1 else 0.55
end

return DriftSparks
