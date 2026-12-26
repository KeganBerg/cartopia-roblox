--!nocheck
-- Tests for shared/Models/Wheels: how far the front wheels are drawn turned.

local Wheels = require("../src/shared/Models/Wheels")
local CarFeel = require("../src/shared/CarFeel")

return function(test)
	test("wheels: a turn never swings the tyres out of their arches", function()
		-- 12 degrees was checked clean on every car (tyres clip their fenders past it).
		assert(math.abs(Wheels.MAX_LOCK - math.rad(12)) < 1e-6)
		local r = { radius = 1, angle = 0, steer = 0 }
		Wheels.turn(r, 1 / 60, 10, math.rad(38))
		assert(math.abs(r.steer - Wheels.MAX_LOCK) < 1e-9, "held at the lock")
		Wheels.turn(r, 1 / 60, 10, -math.rad(90))
		assert(math.abs(r.steer + Wheels.MAX_LOCK) < 1e-9, "both ways")
		Wheels.turn(r, 1 / 60, 10, math.rad(5))
		assert(math.abs(r.steer - math.rad(5)) < 1e-9, "a small turn is kept as it is")
	end)
	test("wheels: the driven car's drawn lock stays inside the arches", function()
		assert(CarFeel.STEER_SLOW <= Wheels.MAX_LOCK + 1e-9)
		assert(CarFeel.STEER_FAST <= CarFeel.STEER_SLOW and CarFeel.STEER_FAST > 0)
	end)
	test("wheels: the spin that motion blur reads", function()
		local r = { radius = 2, angle = 0, steer = 0 }
		Wheels.turn(r, 1 / 60, 40, 0)
		assert(math.abs(r.spin - 20) < 1e-9, "spin is radians a second")
		Wheels.turn(r, 1 / 60, -10, 0)
		assert(math.abs(r.spin + 5) < 1e-9, "backwards too")
		assert(Wheels.placed == nil, "no hook outside the client")
	end)
end
