--!nocheck
-- Tests for Car Soccer's rules (shared/SoccerField): goals, kicks, and where the pitch sits.

local SoccerField = require("../src/shared/SoccerField")
local StuntPark = require("../src/shared/StuntPark")

return function(test)
	test("soccer: a ball over a goal line scores for the other side", function()
		local x0, x1 = SoccerField.rectXZ()
		local y = SoccerField.TOP + SoccerField.BALL / 2
		assert(SoccerField.goalAt(x0 - SoccerField.BALL, y, SoccerField.CZ) == "orange", "west goal is Blue's")
		assert(SoccerField.goalAt(x1 + SoccerField.BALL, y, SoccerField.CZ) == "blue", "east goal is Orange's")
		assert(SoccerField.goalAt(x0 + 1, y, SoccerField.CZ) == nil, "on the line isn't in")
		assert(SoccerField.goalAt(x0 - SoccerField.BALL, y, SoccerField.CZ + SoccerField.GOAL_W) == nil, "wide of the post")
		assert(SoccerField.goalAt(x0 - SoccerField.BALL, SoccerField.TOP + SoccerField.GOAL_H + 5, SoccerField.CZ) == nil, "over the bar")
	end)
	test("soccer: driving into the ball knocks it the way you hit it", function()
		local ball = { x = 0, y = 9, z = 0 }
		local out = SoccerField.kick({ x = -15, y = 3, z = 0 }, { x = 60, y = 0, z = 0 }, ball, 10)
		assert(out and out.x > 60 and math.abs(out.z) < 0.01 and out.y > 0, "forward and up")
		assert(SoccerField.kick({ x = -15, y = 3, z = 0 }, { x = -60, y = 0, z = 0 }, ball, 10) == nil, "backing away")
		assert(SoccerField.kick({ x = -40, y = 3, z = 0 }, { x = 60, y = 0, z = 0 }, ball, 10) == nil, "too far off")
		assert(SoccerField.kick({ x = -15, y = 3, z = 0 }, { x = 2, y = 0, z = 0 }, ball, 10) == nil, "barely moving")
	end)
	test("soccer: the pitch keeps off the hub's square and the stunt park", function()
		local x0, x1, z0, z1 = SoccerField.rectXZ()
		assert(x0 - SoccerField.GOAL_D > 160 + 10, "clear of the hub square")
		assert(x1 + SoccerField.GOAL_D < 700 - 25, "inside the ring road's kerb")
		assert(z1 < -160 - 10 and z0 > -700 + 25, "between the hub and the ring road")
		for _, c in { { x0, z0 }, { x1, z1 }, { x0, z1 }, { x1, z0 } } do
			assert(not StuntPark.inside(c[1], c[2], 20), "not on the stunt park")
		end
	end)
end
