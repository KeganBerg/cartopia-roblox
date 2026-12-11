--!nocheck
-- Tests for shared/Drift: drifting out in the world (client/CarDrive), with shared/CarFeel.

local CarFeel = require("../src/shared/CarFeel")
local Drift = require("../src/shared/Drift")

local DT = 1 / 60

local function forward(a)
	return -math.sin(a), -math.cos(a)
end

-- Drives for `seconds`, returning the car's state, drift, heading and where it went.
local function run(s, d, yaw, seconds, throttle, steer, held, x, z)
	x, z = x or 0, z or 0
	for _ = 1, math.floor(seconds / DT + 0.5) do
		s = CarFeel.step(s, DT, throttle, steer, false)
		local before = yaw
		yaw = yaw - s.turn * DT
		yaw, s.speed = Drift.step(d, DT, before, yaw, s.speed, steer, held)
		local fx, fz = forward(Drift.travel(d, yaw))
		x += fx * s.speed * DT
		z += fz * s.speed * DT
	end
	return s, d, yaw, x, z
end

local function atTop()
	local s = CarFeel.new()
	s.speed = CarFeel.TOP
	return s
end

return function(test)
	test("normal driving never slides", function()
		local s, d = run(atTop(), Drift.new(), 0, 3, 1, 1, false)
		assert(d.slip == 0 and not d.on, `slip {d.slip}`)
		assert(s.speed > 60, `speed {s.speed}`)
	end)

	test("holding drift in a fast turn slides the tail out, within the limit", function()
		local _, d = run(atTop(), Drift.new(), 0, 1.5, 1, 1, true)
		assert(d.on, "drifting")
		-- Turning right: the car keeps going left of its nose.
		assert(d.slip > math.rad(25), `slip {math.deg(d.slip)}`)
		assert(d.slip <= Drift.MAX_SLIP + 1e-9, `capped {math.deg(d.slip)}`)
		assert(Drift.sliding(d), "sliding")
		local _, l = run(atTop(), Drift.new(), 0, 1.5, 1, -1, true)
		assert(l.slip < -math.rad(25), `left slip {math.deg(l.slip)}`)
	end)

	test("a drift turns tighter than gripping, and keeps most of the speed", function()
		local _, _, grip = run(atTop(), Drift.new(), 0, 1.5, 1, 1, false)
		local s, d, yaw = run(atTop(), Drift.new(), 0, 1.5, 1, 1, true)
		local travel = Drift.travel(d, yaw)
		assert(math.abs(travel) > math.abs(grip) * 1.3, `drift {math.deg(travel)} vs grip {math.deg(grip)}`)
		assert(s.speed > 45, `kept speed {s.speed}`)
		assert(s.speed < CarFeel.TOP, `scrubbed {s.speed}`)
	end)

	test("letting go grips again quickly and smoothly", function()
		local s, d, yaw = run(atTop(), Drift.new(), 0, 1.5, 1, 1, true)
		local start = d.slip
		s, d, yaw = run(s, d, yaw, 0.1, 1, 0, false)
		assert(d.slip > 0 and d.slip < start, `easing {d.slip}`)
		s, d = run(s, d, yaw, 1, 1, 0, false)
		assert(d.slip == 0, `gripped {d.slip}`)
	end)

	test("counter-steering straightens a slide", function()
		local s, d, yaw = run(atTop(), Drift.new(), 0, 1.2, 1, 1, true)
		local held = d.slip
		run(s, d, yaw, 0.6, 1, -1, true)
		assert(d.slip < held * 0.6, `counter {math.deg(d.slip)} from {math.deg(held)}`)
	end)

	test("too slow to drift", function()
		local s = CarFeel.new()
		s.speed = 15
		local _, d = run(s, Drift.new(), 0, 1, 0, 1, true)
		assert(not d.on and d.slip == 0, "no drift when slow")
	end)
end
