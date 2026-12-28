--!nocheck
-- Tests for shared/DriverPose: which way driving moves the driver, and how far.

local Pose = require("../src/shared/DriverPose")

return function(test)
	test("driver: still at the wheel when nothing's happening", function()
		local m = Pose.move(0, 0, 0)
		assert(m.wheel == 0 and m.lean == 0 and m.nod == 0 and m.look == 0)
	end)
	test("driver: turning right, the wheel goes right, they look right and are thrown left", function()
		local m = Pose.move(1, 60, 0)
		assert(m.wheel > 0 and m.look < 0 and m.lean > 0)
		local o = Pose.move(-1, -60, 0)
		assert(o.wheel == -m.wheel and o.look == -m.look and o.lean == -m.lean)
	end)
	test("driver: tips forward under the brakes, back a little speeding up", function()
		local brake, go = Pose.move(0, 0, -60).nod, Pose.move(0, 0, 60).nod
		assert(brake > 0 and go < 0 and -go < brake)
	end)
	test("driver: never thrown further than they'd bend", function()
		local m = Pose.move(9, 9999, -9999)
		assert(m.wheel <= Pose.WHEEL and m.lean <= Pose.LEAN and m.nod <= Pose.NOD and -m.look <= Pose.LOOK)
	end)
end
