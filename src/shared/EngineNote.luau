--!strict
-- How a car's engine should sound while it's driven: a gearbox that runs the revs up to near the
-- redline and shifts, with the drop in revs after each shift, timed by the car's own pull (shared/
-- CarFeel: a starter car takes its time through the gears, a supercar snaps through them). Each
-- class of car (shared/Game/classes) has its own engine: how many gears, where it idles, where it
-- redlines and shifts. Electric cars have one long gear and no shifts.
--
-- client/EngineSound turns the revs into real recorded engines (shared/EngineSounds), pitched to
-- the revs. Plain arithmetic, so the tests can use it.

local EngineNote = {}

export type Profile = {
	gears: number,
	idle: number, -- rpm
	red: number, -- rpm the revs never pass
	shift: number, -- rpm it shifts up at, on full throttle
	cruise: number, -- ... and at light throttle
	drop: number, -- seconds a shift takes (the throttle is off and the revs fall)
	electric: boolean?,
}

EngineNote.PROFILES = {
	compact = { gears = 4, idle = 850, red = 6600, shift = 6200, cruise = 3000, drop = 0.22 },
	muscle = { gears = 4, idle = 700, red = 5900, shift = 5500, cruise = 2400, drop = 0.26 },
	sport = { gears = 5, idle = 950, red = 7800, shift = 7300, cruise = 3300, drop = 0.2 },
	super = { gears = 5, idle = 1100, red = 8800, shift = 8300, cruise = 3800, drop = 0.16 },
	offroad = { gears = 4, idle = 700, red = 5000, shift = 4600, cruise = 2200, drop = 0.28 },
	oddball = { gears = 4, idle = 800, red = 6000, shift = 5600, cruise = 2800, drop = 0.24 },
	electric = { gears = 1, idle = 0, red = 12000, shift = 12000, cruise = 12000, drop = 0, electric = true },
} :: { [string]: Profile }

-- The engine for a car: its class, or electric for the electric bodies.
local ELECTRIC_BODIES = { ev = true, hover = true }
function EngineNote.profileOf(class: string?, body: string?): Profile
	if body and ELECTRIC_BODIES[body] then
		return EngineNote.PROFILES.electric
	end
	return EngineNote.PROFILES[class or ""] or EngineNote.PROFILES.compact
end

-- The road speed (studs a second) at the redline in gear g of n, for a car whose top speed is top.
-- The gears step up by the same ratio each time, as a real gearbox's do: first gear runs out at
-- about half the top speed (the cars here pull hard, so the gears are long enough to hear each
-- one), and the top gear is a tall cruising gear: flat out at the top speed the engine hums at
-- about three quarters of the redline instead of screaming on it.
EngineNote.FIRST = 0.5 -- first gear's redline speed, a share of the top speed
EngineNote.CRUISE = 1.33 -- the top gear's redline speed, a share of the top speed
function EngineNote.gearTop(p: Profile, g: number, top: number): number
	local n = p.gears
	if n <= 1 then
		return top * 1.06
	end
	local k = (n - g) / (n - 1)
	return top * EngineNote.CRUISE * (EngineNote.FIRST / EngineNote.CRUISE) ^ k
end

export type State = {
	gear: number,
	rpm: number,
	shifting: number, -- seconds left of a shift (0 when not)
	load: number, -- 0 coasting .. 1 full throttle (eased)
	shifted: boolean, -- a shift began this step (for its sound)
}

function EngineNote.new(p: Profile): State
	return { gear = 1, rpm = p.idle, shifting = 0, load = 0, shifted = false }
end

-- The revs gear g would turn at this speed.
function EngineNote.rpmAt(p: Profile, g: number, speed: number, top: number): number
	local v = math.abs(speed)
	if p.electric then
		return p.red * math.clamp(v / (top * 1.06), 0, 1)
	end
	return math.max(p.idle, p.red * v / EngineNote.gearTop(p, g, top))
end

-- One step: speed (studs a second, along the nose), the car's top speed, throttle 0..1.
function EngineNote.step(s: State, p: Profile, dt: number, speed: number, top: number, throttle: number): State
	local v = math.abs(speed)
	local t = math.clamp(throttle, 0, 1)
	local load = s.load + (t - s.load) * (1 - math.exp(-dt / 0.12))
	local gear, shifting, shifted = s.gear, math.max(0, s.shifting - dt), false
	if not p.electric and shifting == 0 then
		local at = EngineNote.rpmAt(p, gear, v, top)
		-- Up: near the redline on full throttle, much sooner when cruising.
		local up = p.cruise + (p.shift - p.cruise) * t
		if gear < p.gears and at >= up then
			gear += 1
			shifting, shifted = p.drop, true
		elseif gear > 1 then
			-- Down: once the next gear down would sit comfortably under the shift point.
			local below = EngineNote.rpmAt(p, gear - 1, v, top)
			if below < p.cruise * 0.85 + (p.shift - p.cruise) * 0.4 * t and below < up * 0.9 then
				gear -= 1
				shifting = p.drop * 0.6
			end
		end
	end
	if speed < -0.5 then
		gear = 1
	end
	-- The revs: where the gear puts them, the throttle blipping them a little off the line; they
	-- follow the wheels closely but never jump (a shift lets them fall over its time).
	local want = EngineNote.rpmAt(p, gear, v, top)
	if shifting > 0 then
		-- The clutch is in: the revs fall to the next gear's and a little under, whatever the
		-- wheels are doing.
		want *= 0.94
	end
	if v < 4 and not p.electric then
		want = p.idle + (p.red * 0.45 - p.idle) * t * (1 - v / 4) + (want - p.idle) * (v / 4)
	end
	want = math.min(want, p.red)
	-- (In gear the revs are locked to the wheels; through a shift they glide down over its time,
	-- never snap: a snap is a zip in the sound.)
	local rate = if shifting > 0 then 1 / math.max(p.drop * 0.45, 0.06) else 30
	local rpm = s.rpm + (want - s.rpm) * (1 - math.exp(-dt * rate))
	return { gear = gear, rpm = rpm, shifting = shifting, load = if shifting > 0 then load * 0.35 else load, shifted = shifted }
end

-- How the revs sound: 0 at idle .. 1 at the redline.
function EngineNote.rev(p: Profile, rpm: number): number
	return math.clamp((rpm - p.idle) / (p.red - p.idle), 0, 1)
end

-- A parked car starting up (the loading screen's last moment): how loud (0..1) and how high its revs
-- are (0 idle .. 1 redline), secs after the key is turned. It catches, the revs rise softly, settle
-- to idle and fade away.
EngineNote.WAKE_S = 2.4
function EngineNote.wake(secs: number): (number, number)
	local loud = math.clamp(secs / 0.25, 0, 1) * (1 - math.clamp((secs - 1.1) / (EngineNote.WAKE_S - 1.1), 0, 1)) ^ 1.5
	local up = math.clamp(secs / 0.4, 0, 1)
	local down = math.clamp((secs - 0.4) / 0.8, 0, 1)
	return loud, 0.4 * up * up * (3 - 2 * up) * (1 - down * down * (3 - 2 * down))
end

return EngineNote
