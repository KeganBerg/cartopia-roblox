--!strict
-- How a car's door swings (client/CarDoor): pushed open quickly, coming to rest against its stop with
-- a little give, and pulled shut, gathering speed until it meets the frame.

local DoorSwing = {}

DoorSwing.OPEN = 1.15 -- radians, all the way open
DoorSwing.OPENING = 0.38 -- seconds
DoorSwing.SHUTTING = 0.34

export type Swing = { at: number, from: number, t: number, mode: string, wait: number }

function DoorSwing.new(): Swing
	return { at = 0, from = 0, t = 0, mode = "still", wait = 0 }
end

function DoorSwing.open(s: Swing)
	if s.mode ~= "open" then
		s.mode, s.from, s.t, s.wait = "open", s.at, 0, 0
	end
end

-- (Already told to shut, the sooner of the two waits counts.)
function DoorSwing.shut(s: Swing, wait: number)
	if s.mode == "shut" then
		s.wait = math.min(s.wait, wait)
	else
		s.mode, s.from, s.t, s.wait = "shut", s.at, 0, wait
	end
end

function DoorSwing.angle(s: Swing): number
	return s.at * DoorSwing.OPEN
end

-- Moves it on by dt seconds. True as it meets the frame.
function DoorSwing.step(s: Swing, dt: number): boolean
	if s.mode == "still" then
		return false
	end
	if s.mode == "shut" and s.wait > 0 then
		s.wait -= dt
		-- (Told to shut before it was all the way open: it finishes opening first.)
		if s.at < 1 then
			s.at = math.min(1, s.at + dt / DoorSwing.OPENING)
		end
		s.from = s.at
		return false
	end
	if s.mode == "open" then
		s.t = math.min(1, s.t + dt / DoorSwing.OPENING)
		local u = s.t ^ 1.3 - 1 -- (a moment to get it moving)
		-- (Past its stop by a few hundredths, and back.)
		s.at = s.from + (1 - s.from) * (1 + 2.1 * u ^ 3 + 1.1 * u ^ 2)
		return false
	end
	-- (From less than all the way open there's less far to go.)
	s.t = math.min(1, s.t + dt / (DoorSwing.SHUTTING * math.max(0.35, s.from)))
	s.at = s.from * (1 - s.t ^ 2.2)
	return s.t >= 1
end

return DoorSwing
