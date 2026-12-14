--!strict
-- Scoring for the hub's stunt park (client/StuntPark, server/Stunts): what each trick is worth,
-- how tricks chain into a run, and when a landing counts. Points are score only: they go on the
-- park's top-runs board and nowhere else (no coins, gems or XP).
--
-- A run is a chain of tricks, each landed within CHAIN seconds of the last. Every trick after the
-- first raises the chain's multiplier by STEP (up to MAX_MULT), so linking a jump into the loop
-- into a drift scores far more than the same tricks one at a time. A crash loses the whole chain.
-- Plain maths, so tests/stunts.luau can check it.

local StuntScore = {}

StuntScore.AIR_MIN = 0.35 -- seconds off the ground before it counts as a jump
StuntScore.AIR = 120 -- points a second in the air
StuntScore.SPIN = 150 -- each half turn round (180, 360, 540...)
StuntScore.FLIP = 400 -- each full flip, front or back
StuntScore.LOOP = 500
StuntScore.DRIFT = 90 -- points a second of drifting at full speed
StuntScore.DRIFT_MIN = 0.8 -- seconds of sliding before a drift counts
StuntScore.LAND_SLACK = math.rad(55) -- how far off a full flip a landing can be and still count
StuntScore.CHAIN = 3.5 -- seconds after a trick to link the next one
StuntScore.STEP = 0.5
StuntScore.MAX_MULT = 5
-- The most a run can score (server/Stunts throws away anything above it): 12 tricks at their
-- best with the full multiplier is under this.
StuntScore.MAX_RUN = 60000
-- The most tricks a run sends (server/Stunts turns down more; a longer chain sends this many).
StuntScore.MAX_TRICKS = 60

export type Trick = { name: string, points: number }
export type Chain = { sum: number, count: number, last: number, tricks: { Trick } }

function StuntScore.new(): Chain
	return { sum = 0, count = 0, last = 0, tricks = {} }
end

-- The multiplier for a chain of n tricks.
function StuntScore.mult(n: number): number
	if n <= 1 then
		return 1
	end
	return math.min(1 + (n - 1) * StuntScore.STEP, StuntScore.MAX_MULT)
end

function StuntScore.total(c: Chain): number
	return math.floor(c.sum * StuntScore.mult(c.count) + 0.5)
end

function StuntScore.add(c: Chain, trick: Trick, now: number)
	if trick.points <= 0 then
		return
	end
	c.sum += trick.points
	c.count += 1
	c.last = now
	table.insert(c.tricks, trick)
end

-- True once the chain has run out of time (and has something in it to bank).
function StuntScore.done(c: Chain, now: number): boolean
	return c.count > 0 and now - c.last >= StuntScore.CHAIN
end

-- Whole flips in an angle (radians, either way), and whether the car is near enough upright to
-- land on its wheels.
function StuntScore.flips(angle: number): (number, boolean)
	local turns = math.abs(angle) / (2 * math.pi)
	local whole = math.floor(turns + 0.5)
	local off = math.abs(turns - whole) * 2 * math.pi
	return whole, off <= StuntScore.LAND_SLACK
end

-- Where a flip let go of in the air comes to rest (radians, a whole number of turns): past a
-- quarter turn it carries on round the way it was going (dir: +1 back, -1 front), short of that it
-- tips back; with no way yet, the nearest whole turn.
function StuntScore.restFlip(angle: number, dir: number): number
	local tau = 2 * math.pi
	local turns = angle / tau
	local whole = if dir > 0 then math.ceil(turns - 0.25) elseif dir < 0 then math.floor(turns + 0.25) else math.floor(turns + 0.5)
	return whole * tau
end

local function times(n: number, one: string): string
	if n == 1 then
		return one
	elseif n == 2 then
		return `Double {one}`
	elseif n == 3 then
		return `Triple {one}`
	end
	return `{n}x {one}`
end

-- The tricks in one jump: air seconds, how far the car turned round (yaw, radians, either way)
-- and flipped (pitch, radians; positive = nose up, a backflip). Returns the tricks, or nil for a
-- crash (landed on its roof or side).
function StuntScore.jump(air: number, spin: number, flip: number): { Trick }?
	local whole, upright = StuntScore.flips(flip)
	if not upright then
		return nil
	end
	local out: { Trick } = {}
	if air >= StuntScore.AIR_MIN then
		table.insert(out, { name = `Air {string.format("%.1f", air)}s`, points = math.floor(air * StuntScore.AIR) })
	end
	local halves = math.floor(math.abs(spin) / math.pi + 0.25)
	if halves > 0 then
		table.insert(out, { name = `{halves * 180} Spin`, points = halves * StuntScore.SPIN })
	end
	if whole > 0 then
		table.insert(out, { name = times(whole, if flip > 0 then "Backflip" else "Frontflip"), points = whole * StuntScore.FLIP })
	end
	return out
end

-- A drift: seconds sliding and the points built up (driftPoints each step). Nil if too short.
function StuntScore.drift(seconds: number, points: number): Trick?
	if seconds < StuntScore.DRIFT_MIN then
		return nil
	end
	return { name = `Drift {string.format("%.1f", seconds)}s`, points = math.floor(points) }
end

-- The drift points for one step of dt seconds at speed (studs a second; top speed 70).
function StuntScore.driftPoints(dt: number, speed: number): number
	return StuntScore.DRIFT * dt * math.clamp(math.abs(speed) / 70, 0.5, 1.5)
end

function StuntScore.loop(): Trick
	return { name = "Loop", points = StuntScore.LOOP }
end

return StuntScore
