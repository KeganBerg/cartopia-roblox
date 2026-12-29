--!strict
-- How a crate and what's in it move as it opens (client/CrateScene): every pose is worked out from
-- the time alone, in metres and radians, so it's the same at any frame rate and never jitters.
-- Things have weight here: sides swing down and settle, lids are thrown and land, and the prize
-- leaps out, comes down on the turntable and rocks to a stop.

local CrateMotion = {}

-- Gravity for thrown things: a touch heavier than life, so nothing hangs in the air.
CrateMotion.G = 14

-- A side swung all the way down: past flat, so its top edge rests over the lift's rim.
CrateMotion.OPEN = 1.63
CrateMotion.SWING = 0.38

-- A bounce that starts at 0, tops out at `amp` halfway through `len` and is back at 0 after it.
local function hop(t: number, amp: number, len: number): number
	return if t > 0 and t < len then 4 * amp * (t / len) * (1 - t / len) else 0
end

-- How far a side has swung open `at` seconds after it lets go: slow at first, then falling, then
-- two small bounces off the floor.
function CrateMotion.side(at: number): number
	if at <= 0 then
		return 0
	end
	local x = at / CrateMotion.SWING
	if x < 1 then
		return CrateMotion.OPEN * (0.3 * x + 0.7 * x * x)
	end
	local t = at - CrateMotion.SWING
	return CrateMotion.OPEN - hop(t, 0.13, 0.24) - hop(t - 0.24, 0.035, 0.14)
end

-- A treasure chest's lid: how far it has swung back from shut. It's thrown open, checks at the end
-- of its hinge, and then goes over with the back as that falls, to lie tipped up behind.
CrateMotion.LID_REST = 2.62
function CrateMotion.chestLid(at: number): number
	if at <= 0 then
		return 0
	end
	local x = math.min(1, at / 0.3)
	local a = 1.85 * x * (2 - x)
	local k = math.clamp((at - 0.26) / 0.46, 0, 1)
	a += (CrateMotion.LID_REST - a) * k * k
	local t = at - 0.72
	return a - hop(t, 0.1, 0.26) - hop(t - 0.26, 0.03, 0.16)
end

-- A lid blown off a crate: thrown up from height `from` at `vy` metres a second to come down flat on
-- the floor at (x, z) after one somersault, bounce twice, slide a little and stop. Gives where its
-- underside's middle is, how far over it has turned and how far it's still tipped.
export type Thrown = { x: number, y: number, z: number, turn: number, tip: number }
function CrateMotion.thrown(at: number, from: number, vy: number, x: number, z: number): Thrown
	local G = CrateMotion.G
	if at <= 0 then
		return { x = 0, y = from, z = 0, turn = 0, tip = 0 }
	end
	local flight = (vy + math.sqrt(vy * vy + 2 * G * from)) / G
	-- It touches down four fifths of the way out and slides the rest.
	if at < flight then
		local k = at / flight
		return { x = x * 0.8 * k, y = from + vy * at - G * at * at / 2, z = z * 0.8 * k, turn = 2 * math.pi * k, tip = 0 }
	end
	local t = at - flight
	local up = (G * flight - vy) * 0.24
	local len = 2 * up / G
	local slide = 0.8 + 0.2 * (1 - math.exp(-t * 4.5))
	local y = hop(t, up * up / (2 * G), len) + hop(t - len, up * up / (2 * G) * 0.12, len * 0.35)
	-- The far edge kicks up on the first bounce, then slaps flat.
	return { x = x * slide, y = y, z = z * slide, turn = 2 * math.pi, tip = hop(t, 0.16, len) + hop(t - len, 0.04, len * 0.35) }
end

-- The prize's leap out of the crate: `t` seconds into it, `len` seconds long, `apex` metres high.
-- `y` is its height over the turntable, `size` how much of its size it has, `pitch` its nose and
-- `turned` how much of its spin is behind it. After `len` it bounces on its tyres and rocks.
export type Leap = { y: number, size: number, pitch: number, turned: number, landed: number }
function CrateMotion.leap(t: number, len: number, apex: number): Leap
	if t <= 0 then
		return { y = 0, size = 0, pitch = 0, turned = 0, landed = -1 }
	end
	local x = math.min(1, t / len)
	local grow = math.min(1, x / 0.45)
	local size = 0.45 + 0.55 * grow * grow * (3 - 2 * grow)
	local turned = 1 - (1 - x) ^ 3
	if x < 1 then
		return { y = 4 * apex * x * (1 - x), size = size, pitch = 0.16 * math.sin(2 * math.pi * x) * (1 - x * 0.5), turned = turned, landed = -1 }
	end
	local d = t - len
	local h = math.min(0.09, apex * 0.08)
	return {
		y = hop(d, h, 0.27) + hop(d - 0.27, h * 0.22, 0.13),
		size = 1,
		pitch = -0.07 * math.exp(-5.5 * d) * math.sin(15 * d),
		turned = 1,
		landed = d,
	}
end

-- What's inside shaking the crate: how far it rocks (about x and z) and how hard its lid jumps,
-- `k` from 0 (still) to 1 (about to burst). Rocking lifts it, so it never sinks into the lift.
export type Shake = { rx: number, rz: number, lid: number }
function CrateMotion.rattle(t: number, k: number): Shake
	local a = 0.007 + 0.05 * k * k
	return {
		rx = a * 0.6 * math.sin(t * 47 + 1),
		rz = a * math.sin(t * 38),
		lid = (0.01 + 0.07 * k * k) * math.abs(math.sin(t * 29)),
	}
end

-- Waiting to be opened, the crate stands still, then something inside gives it a knock every few
-- seconds: a small jump with a tip to one side. `hop` in metres.
CrateMotion.KNOCK_EVERY = 3.6
function CrateMotion.knock(t: number): { hop: number, rz: number, lid: number }
	local at = t % CrateMotion.KNOCK_EVERY - 1.4
	local side = if math.floor(t / CrateMotion.KNOCK_EVERY) % 2 == 0 then 1 else -1
	local h = hop(at, 0.07, 0.24) + hop(at - 0.24, 0.018, 0.13)
	return {
		hop = h,
		rz = if at > 0 and at < 0.55 then side * 0.045 * math.sin(at / 0.55 * 3 * math.pi) * (1 - at / 0.55) else 0,
		lid = hop(at - 0.05, 0.06, 0.2),
	}
end

-- How rare the glow says the prize is, `t` seconds into the opening: it starts as the commonest and
-- steps up a colour with each jump the crate makes, only as far as the prize's own tier, so a rare
-- one builds up instead of being given away at the start.
function CrateMotion.tease(t: number, hops: { number }, tier: number): number
	if #hops == 0 then
		return tier
	end
	local level = 1
	for i, h in hops do
		if t >= h then
			level = i + 1
		end
	end
	return math.min(level, tier)
end

-- A car on show set down on its plinth `t` seconds after it lets go: how far over its place it still
-- is (metres), and whether it has come to rest.
function CrateMotion.setDown(t: number): (number, boolean)
	local len = 0.42
	if t < len then
		local x = math.max(0, t) / len
		return 2.6 * (1 - x * x), false
	end
	local d = t - len
	return hop(d, 0.07, 0.24) + hop(d - 0.24, 0.018, 0.13), d > 0.4
end

-- A won car driving away, `t` seconds after it's sent off from the lift facing `from` (radians, 0
-- towards the camera). The turntable sinks and swings it round to face the way out on the left; its
-- lamps come on, it squats on its back wheels and pulls away, bending further left. Where it is and
-- how far it has gone in metres; `spin` is how much further its wheels have turned than it has gone.
export type Away = { x: number, z: number, heading: number, gone: number, spin: number, steer: number, squat: number, sink: number, lamps: boolean }
CrateMotion.AWAY_TURN = 0.55
-- When the next crate starts to drop: as the car pulls out, so it lands just behind its tail and the
-- lift never stands empty.
CrateMotion.AWAY_CLEAR = 0.7
-- How far it goes before it's out of any screen's picture.
CrateMotion.AWAY_OUT = 11
local OUT_FROM, OUT_BEND, OUT_PULL = -0.95, -0.075, 9.5
function CrateMotion.away(t: number, from: number): Away
	local x = math.clamp(t / CrateMotion.AWAY_TURN, 0, 1)
	local k = x * x * (3 - 2 * x)
	local turn = (OUT_FROM - from + math.pi) % (2 * math.pi) - math.pi
	local d = math.max(0, t - CrateMotion.AWAY_TURN + 0.05)
	-- (It eases on to the throttle, so it never starts with a jerk.)
	local ease = math.min(1, d / 0.25)
	local gone = OUT_PULL / 2 * d * d * (0.35 + 0.65 * ease)
	-- An arc: the heading bends by OUT_BEND a metre.
	local h0, h1 = OUT_FROM, OUT_FROM + OUT_BEND * gone
	return {
		x = (math.cos(h0) - math.cos(h1)) / OUT_BEND,
		z = (math.sin(h1) - math.sin(h0)) / OUT_BEND,
		heading = if gone > 0 then h1 else from + turn * k,
		gone = gone,
		spin = 0.5 * (1 - math.exp(-6 * d)),
		steer = -0.12 * math.min(1, d / 0.3),
		squat = 0.05 * math.min(1, d / 0.18) * math.exp(-2.2 * math.max(0, d - 0.18)),
		sink = k,
		lamps = t >= CrateMotion.AWAY_TURN * 0.6,
	}
end

-- The camera's knock at a burst or a landing: a quick shudder that dies away.
function CrateMotion.jar(t: number, amount: number): number
	return if t > 0 and t < 1 then amount * math.exp(-8 * t) * math.sin(36 * t) else 0
end

-- Words arriving, `t` seconds into it and `len` long: `alpha` is how much of them shows (in over the
-- first two thirds) and `glide` how much of the way they still have to go, slowing all the way in.
function CrateMotion.arrive(t: number, len: number): { alpha: number, glide: number }
	local x = math.clamp(t / len, 0, 1)
	local a = math.min(1, x / 0.65)
	return { alpha = a * a * (3 - 2 * a), glide = (1 - x) ^ 4 }
end

return CrateMotion
