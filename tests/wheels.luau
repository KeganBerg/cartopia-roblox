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
	test("wheels: where the back wheels stand, for smoke, dust and spray", function()
		-- (Corners are in the rig's own frame, the nose towards +Z; spots come back nose towards -Z.)
		local function rig(...)
			local corners = {}
			for _, c in { ... } do
				table.insert(corners, { front = c[2] > 0, centre = { X = c[1], Y = 1, Z = c[2] } })
			end
			return { corners = corners }
		end
		local two = Wheels.backs(rig({ 2.5, 3.6 }, { -2.5, 3.6 }, { 2.6, -3.5 }, { -2.6, -3.5 }))
		assert(#two == 2 and two[1].x == -2.6 and two[2].x == 2.6, "left, then right")
		assert(two[1].z == 3.5 and two[2].z == 3.5, "behind the middle")
		local lorry = Wheels.backs(rig({ 3, 8 }, { -3, 8 }, { 3, -6 }, { -3, -6 }, { 3, -10 }, { -3, -10 }))
		assert(#lorry == 2 and lorry[1].z == 10 and lorry[2].z == 10 and lorry[1].x < 0, "a lorry's last axle")
		local bike = Wheels.backs(rig({ 0.1, 3 }, { 0.1, -3 }))
		assert(#bike == 1 and bike[1].x == 0 and bike[1].z == 3, "a motorbike's one back wheel")
		assert(#Wheels.backs(nil) == 2, "a middling car's till its wheels are known")
	end)
	test("wheels: a slide brings the front wheels round to point along it", function()
		local steer = math.rad(8)
		assert(Wheels.counter(steer, 0) == steer and Wheels.counter(steer, math.rad(5)) == steer, "no slide, no change")
		-- Turning right the car goes left of its nose, so the wheels turn left (negative).
		assert(math.abs(Wheels.counter(steer, math.rad(40)) + Wheels.MAX_LOCK) < 1e-9)
		assert(math.abs(Wheels.counter(-steer, -math.rad(40)) - Wheels.MAX_LOCK) < 1e-9)
	end)
end
