--!strict
-- How skis and a snowboard handle (client/Skiing moves the player with it; tests/skifeel skis a bot
-- down every run). The slope pulls you, a tuck cuts the wind, turning and the snowplough scrub speed
-- off, deep snow off the runs drags. Jumps carry the speed you leave the ground with.
--
-- Plain arithmetic: the ground is handed in as a function. Headings are world yaws, the way a
-- Roblox root faces: forward is (-sin yaw, -cos yaw).

local Feel = {}

-- How hard a slope pulls (studs a second, a second, straight down). Gentle slopes pull more than
-- their share (GENTLE below 1), so the long easy stretches keep moving.
Feel.PULL = 44
Feel.GENTLE = 0.66
Feel.CLIMB = 52 -- and uphill, against you
Feel.GLIDE = 0.8 -- the snow's own drag
Feel.WIND = 0.0095 -- the wind's, standing up; and in a tuck
Feel.WIND_TUCK = 0.0052
Feel.POWDER = 7 -- off the groomed snow
Feel.PLOUGH = 26 -- the snowplough
Feel.CARVE = 0.16 -- speed lost to a hard turn, a second (a share of it)
Feel.PUSH, Feel.PUSH_TOP = 16, 15 -- poling along on the flat, up to this fast
Feel.STEP_UP = 5 -- and stepping up a bank
Feel.TOP = 92
Feel.GRAVITY = 74
Feel.HOP = 25 -- the hop from Space
Feel.POP = 1.4 -- and the pop a kicker's lip gives
Feel.SLAM = 66 -- coming down harder than this onto the snow: a fall
Feel.STICK = 9 -- how hard skis hold to a falling-away slope before they leave it

export type State = {
	x: number,
	y: number, -- the skis' height
	z: number,
	yaw: number,
	speed: number,
	vy: number,
	air: boolean,
	steer: number, -- eased (-1 left .. 1 right)
	airTime: number,
	grade: number, -- the slope under the skis the way they point (+: uphill)
	landed: number, -- how hard it last came down (0 but for the step it lands)
}
export type Input = { steer: number, tuck: boolean, brake: boolean, jump: boolean, push: boolean }

function Feel.new(x: number, y: number, z: number, yaw: number): State
	return { x = x, y = y, z = z, yaw = yaw, speed = 0, vy = 0, air = false, steer = 0, airTime = 0, grade = 0, landed = 0 }
end

-- How quickly it turns (radians a second), full stick, at a speed: a board a little lazier.
function Feel.turnRate(speed: number, board: boolean?): number
	local r = 2.5 - 1.05 * math.clamp(speed / 65, 0, 1)
	return if board then r * 0.93 else r
end

-- One step. ground(x, z): the snow's height there. off: how far off the groomed run (0: on it).
function Feel.step(s: State, input: Input, dt: number, ground: (number, number) -> number, off: number, board: boolean?)
	s.landed = 0
	s.steer += (math.clamp(input.steer, -1, 1) - s.steer) * (1 - math.exp(-9 * dt))
	s.yaw -= s.steer * Feel.turnRate(s.speed, board) * dt * (if s.air then 0.45 else 1)
	local fx, fz = -math.sin(s.yaw), -math.cos(s.yaw)
	local here = ground(s.x, s.z)
	if not s.air then
		-- The slope the way it points, over a ski's length.
		local ahead = ground(s.x + fx * 2.5, s.z + fz * 2.5)
		local behind = ground(s.x - fx * 2.5, s.z - fz * 2.5)
		s.grade = (ahead - behind) / 5
		local sin = s.grade / math.sqrt(1 + s.grade * s.grade)
		local a = if sin < 0 then Feel.PULL * (-sin) ^ Feel.GENTLE else -Feel.CLIMB * sin
		local v = s.speed
		local tuck = input.tuck and v > Feel.PUSH_TOP * 0.8
		a -= (if tuck then Feel.WIND_TUCK else Feel.WIND) * v * v
		a -= if v > 0.05 then Feel.GLIDE else 0
		a -= Feel.CARVE * v * math.abs(s.steer) * (if tuck then 1.5 else 1)
		if off > 0 then
			a -= Feel.POWDER * math.clamp(off / 6, 0, 1) * math.clamp(v / 12, 0, 1)
		end
		if input.brake then
			a -= Feel.PLOUGH
		elseif (input.push or input.tuck) and v < Feel.PUSH_TOP then
			a += Feel.PUSH * (1 - v / Feel.PUSH_TOP) * (if s.grade > 0.6 then 0 else 1) + math.clamp(-a, 0, 24)
		end
		s.speed = math.clamp(v + a * dt, 0, Feel.TOP)
		-- Stepping up a bank too steep to pole up, so nobody's ever stuck at the foot of one.
		if input.push and not input.brake and s.speed < Feel.STEP_UP and s.grade < 2 then
			s.speed = math.min(Feel.STEP_UP, math.max(s.speed, v) + 20 * dt)
		end
	end
	s.x += fx * s.speed * dt
	s.z += fz * s.speed * dt
	local g = ground(s.x, s.z)
	if s.air then
		s.airTime += dt
		s.vy -= Feel.GRAVITY * dt
		s.y += s.vy * dt
		if s.y <= g then
			-- How hard: its fall against the slope it lands on.
			s.landed = math.max(0, (g - here) / math.max(dt, 1e-3) - s.vy)
			s.y, s.air, s.vy = g, false, 0
		end
		return
	end
	local rise = (g - s.y) / math.max(dt, 1e-3)
	if input.jump then
		s.air, s.airTime = true, 0
		s.vy = Feel.HOP + math.clamp(rise, -20, 40)
		s.y = math.max(g, s.y) + s.vy * dt
		return
	end
	-- Off a lip: carrying on as it was going would leave the ground behind.
	if s.speed > 18 and rise < s.vy - Feel.GRAVITY * dt - Feel.STICK then
		s.air, s.airTime = true, 0
		s.vy = math.clamp(if s.vy > 2 then s.vy * Feel.POP else s.vy, -30, 46)
		s.y = math.max(g, s.y + s.vy * dt)
		return
	end
	s.vy = s.vy + (rise - s.vy) * (1 - math.exp(-40 * dt))
	s.y = g
end

return Feel
