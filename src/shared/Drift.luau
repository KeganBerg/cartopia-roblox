--!strict
-- Drifting out in the world (client/CarDrive): hold Space (the DRIFT button on phones, R1 on a
-- pad) going fast and the back steps out. The car's nose swings round faster than it is going,
-- so it slides sideways through the corner, then grips again when it's let go.
--
-- How: the car moves along `travel`, which is the nose's heading plus `slip`. Normally slip is 0
-- (the car goes exactly where its nose points, as before). While drifting, the nose turns harder
-- than the road (TURN) and the way the car is going lags behind it (slip builds), slowly lining
-- up again (SLIDE_GRIP); letting go lines it up quickly (GRIP). Steering the other way
-- (counter-steer) straightens the slide. Sliding scrubs off a little speed.
-- Plain maths, so tests/drift.luau can check it.

local env = (getfenv(1) :: any)
local Ice = (if env.game then require(env.script.Parent.Ice) else (require :: any)("./Ice")) :: any

local Drift = {}

Drift.MIN_SPEED = 24 -- slower than this, holding drift does nothing (studs a second)
Drift.TURN = 1.0 -- extra swing of the nose at full lock, radians a second
Drift.SLIDE_GRIP = 2.2 -- how fast the slide lines up while drifting (each second)
Drift.GRIP = 7 -- and once it's let go
Drift.MAX_SLIP = math.rad(52) -- the most the tail swings out
Drift.SCRUB = 12 -- speed lost each second at a full sideways slide

export type State = {
	on: boolean, -- drifting this step
	slip: number, -- radians between the nose and the way the car is going (+: going left of the nose)
	secs: number, -- how long this drift has gone on
}

function Drift.new(): State
	return { on = false, slip = 0, secs = 0 }
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- One step. `yaw` is the nose's heading after this step's normal turn (radians round Y), `before`
-- the heading at the start of the step, `speed` along the nose (studs a second), `steer` -1 left
-- to 1 right, `held` the drift key. Returns the new heading and speed; d.slip then says where the
-- car is going: the heading yaw + d.slip. grip: 1 a road, less on ice (shared/Ice).
function Drift.step(d: State, dt: number, before: number, yaw: number, speed: number, steer: number, held: boolean, grip: number?): (number, number)
	d.on = held and speed > Drift.MIN_SPEED
	local g = grip or 1
	if d.on then
		-- The nose swings into the turn harder than the road (heading goes down turning right).
		yaw = wrap(yaw - math.clamp(steer, -1, 1) * Drift.TURN * dt)
		-- The way it's going stays behind: the nose's whole turn this step becomes slide.
		d.slip = wrap(d.slip + wrap(before - yaw))
		d.slip *= math.exp(-(if g < 1 then Ice.line(g, Drift.SLIDE_GRIP) else Drift.SLIDE_GRIP) * dt)
		d.secs += dt
	elseif g < 0.99 then
		-- On ice every turn slides a little: it runs on the way it was going before it follows.
		d.slip = wrap(d.slip + wrap(before - yaw))
		d.slip *= math.exp(-Ice.line(g, Drift.GRIP) * dt)
		d.secs = 0
	else
		d.slip *= math.exp(-Drift.GRIP * dt)
		if math.abs(d.slip) < 1e-3 then
			d.slip = 0
		end
		d.secs = 0
	end
	d.slip = math.clamp(d.slip, -Drift.MAX_SLIP, Drift.MAX_SLIP)
	if speed > 0 and d.slip ~= 0 then
		speed = math.max(speed - Drift.SCRUB * math.abs(math.sin(d.slip)) * dt, 0)
	end
	return yaw, speed
end

-- The heading the car is actually going along.
function Drift.travel(d: State, yaw: number): number
	return wrap(yaw + d.slip)
end

-- Sliding enough to smoke and leave marks.
function Drift.sliding(d: State): boolean
	return math.abs(d.slip) > math.rad(9)
end

return Drift
