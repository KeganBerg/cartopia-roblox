--!strict
-- The sense of speed out driving, as plain arithmetic (tests/speedfeel.luau):
--   - what the chase camera does with it (client/CarDrive): it falls back as the car pulls away and
--     sits further back the faster it goes, comes in and dips when the brakes go on, and leans into a
--     drift. Everything eases in and out with no bounce, stays small, and never changes where the
--     camera is aimed, so steering is what it was;
--   - what the car drags along behind it (client/SpeedWake): leaves, petals, snow and road dust.

local SpeedFeel = {}

-- The camera, in studs and radians.
SpeedFeel.FAST = 105 -- studs a second: as far back as speed alone takes it
SpeedFeel.BACK = 10 -- how much further back it sits by then
SpeedFeel.SURGE = 4 -- and how far it's left behind under a hard pull
SpeedFeel.PULL = 40 -- what counts as one, studs a second squared
SpeedFeel.CLOSE = 4 -- how far it comes in on full brakes
SpeedFeel.DIP = 2.6 -- how far it drops then
SpeedFeel.NOD = math.rad(2.6) -- and how far it looks down
SpeedFeel.BRAKING = 70 -- full brakes, studs a second squared
SpeedFeel.LEAN = math.rad(3) -- how far it leans into a full slide
SpeedFeel.SLIDE = math.rad(34) -- what counts as one
SpeedFeel.ROLL = math.rad(1) -- and into a hard corner on grip
SpeedFeel.CORNER = 100 -- what counts as one, studs a second squared to the side

export type Cam = {
	accel: number, -- the pedals' pull, smoothed (on or off in one step on a keyboard)
	back: number, backV: number, -- studs further back than standing still
	dip: number, dipV: number, -- 0 to 1, on the brakes
	lean: number, leanV: number, -- radians, + to the right
}

function SpeedFeel.new(): Cam
	return { accel = 0, back = 0, backV = 0, dip = 0, dipV = 0, lean = 0, leanV = 0 }
end

-- A spring that never overshoots, the same at any frame rate: x and its speed v, toward `to`.
local function ease(x: number, v: number, to: number, rate: number, dt: number): (number, number)
	local d = x - to
	local n = (v + rate * d) * dt
	local e = math.exp(-rate * dt)
	return to + (d + n) * e, (v - rate * n) * e
end

-- One frame. speed: along the nose; accel: its change (shared/CarFeel); side: the pull round a bend, +
-- to the right; slip: the slide (shared/Drift), + in a right-hand one. calm: Settings > Reduce motion,
-- or something else has the car: the camera goes back to its plain place and stays there.
function SpeedFeel.step(c: Cam, dt: number, speed: number, accel: number, side: number, slip: number, calm: boolean)
	if dt <= 0 then
		return
	end
	c.accel += ((if calm then 0 else accel) - c.accel) * (1 - math.exp(-6 * dt))
	-- (Rolling only: pushing against a wall isn't pulling away.)
	local rolling = math.clamp(math.abs(speed) / 15, 0, 1)
	local forward = math.max(speed, 0)
	local t = math.clamp(forward / SpeedFeel.FAST, 0, 1)
	local back, dip, lean = 0, 0, 0
	if not calm then
		dip = if speed > 0 then math.clamp(-c.accel / SpeedFeel.BRAKING, 0, 1) * rolling else 0
		-- (Coasting isn't braking.)
		dip = math.clamp((dip - 0.25) / 0.75, 0, 1)
		back = SpeedFeel.BACK * t * (1.35 - 0.35 * t) + SpeedFeel.SURGE * math.clamp(c.accel / SpeedFeel.PULL, 0, 1) * rolling - SpeedFeel.CLOSE * dip
		lean = SpeedFeel.LEAN * math.clamp(slip / SpeedFeel.SLIDE, -1, 1) + SpeedFeel.ROLL * math.clamp(side / SpeedFeel.CORNER, -1, 1)
		lean *= math.clamp(forward / 40, 0, 1)
	end
	c.back, c.backV = ease(c.back, c.backV, back, 4, dt)
	c.dip, c.dipV = ease(c.dip, c.dipV, dip, 7, dt)
	c.lean, c.leanV = ease(c.lean, c.leanV, lean, 4.5, dt)
end

-- ---- What it drags along behind it.

SpeedFeel.FROM, SpeedFeel.FULL = 38, 105 -- studs a second: where it starts, and where there's most of it

-- How much, 0 to 1.
function SpeedFeel.wake(speed: number): number
	local t = math.clamp((speed - SpeedFeel.FROM) / (SpeedFeel.FULL - SpeedFeel.FROM), 0, 1)
	return t * t * (3 - 2 * t)
end

export type Bits = {
	picture: string, -- one of Models/SkyImages.fliers
	colours: { string }, -- one for the left of the car, one for the right
	rate: number, -- a second at full speed, both sides together
	size: number, -- studs
	fall: number, -- how hard it drops, studs a second squared
	tumble: number, -- degrees a second it turns over
	dry: boolean, -- lies flat in rain or falling snow
}
export type Wake = { bits: { Bits }, dust: { string } }

local function leaves(a: string, b: string, rate: number): Bits
	return { picture = "leaf", colours = { a, b }, rate = rate, size = 0.5, fall = 9, tumble = 420, dry = true }
end
local function powder(rate: number): Bits
	return { picture = "flake", colours = { "#ffffff", "#eaf3ff" }, rate = rate, size = 0.22, fall = 5, tumble = 0, dry = false }
end
local ROAD = { "#d8d3ca", "#c3beb5" }
local SNOWY = { "#ffffff", "#e6eef7" }
local WAKES: { [string]: Wake } = {
	winter = { bits = { powder(34), leaves("#a8693a", "#c08a4c", 16) }, dust = SNOWY },
	spring = { bits = { { picture = "petal", colours = { "#f8bbd0", "#fff4f8" }, rate = 34, size = 0.4, fall = 6, tumble = 320, dry = true }, leaves("#8fbf5a", "#b5d17a", 10) }, dust = ROAD },
	summer = { bits = { leaves("#7fae4b", "#c7b65a", 30) }, dust = ROAD },
	fall = { bits = { leaves("#e07a2a", "#d9a441", 28), leaves("#b5532c", "#c98a35", 20) }, dust = ROAD },
	desert = { bits = {}, dust = { "#f4e0c0", "#e0c299" } }, -- (nothing grows there to blow about)
	island = { bits = { leaves("#6fae4f", "#d6c25e", 26) }, dust = { "#f0e2c0", "#dcc79c" } },
	snow = { bits = { powder(46) }, dust = SNOWY },
}

-- What there is to stir up: the place's own, or the season's.
function SpeedFeel.wakeOf(season: string, place: string?): Wake
	return (place and WAKES[place]) or WAKES[season] or WAKES.summer
end

-- The air curls round in two rolls behind a car, in under it and up the middle, then out over the top.
-- Where a roll's rim is at angle a (0 at the bottom, going round) and which way it's moving there, for
-- the right-hand one (side 1) or its mirror on the left (-1): x to the right, y up.
SpeedFeel.ROLL_X, SpeedFeel.ROLL_Y, SpeedFeel.ROLL_R = 2.3, 1.7, 1.2 -- its middle and size, studs
SpeedFeel.ROLL_RATE = 8 -- radians a second
function SpeedFeel.roll(a: number, side: number): (number, number, number, number)
	local r = SpeedFeel.ROLL_R
	local x, y = SpeedFeel.ROLL_X - r * math.sin(a), SpeedFeel.ROLL_Y - r * math.cos(a)
	return side * x, y, -side * math.cos(a), math.sin(a)
end

return SpeedFeel
