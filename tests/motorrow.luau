--!nocheck
-- Tests for Motor Row's layout (shared/MotorRow): where the forecourt and its path lie, clear of
-- the hub's square, its roads, the stunt park and Car Soccer.

local MotorRow = require("../src/shared/MotorRow")
local StuntPark = require("../src/shared/StuntPark")
local SoccerField = require("../src/shared/SoccerField")

return function(test)
	test("motor row sits in the meadow off the hub's -x, -z corner", function()
		local H = MotorRow.HALF
		-- The forecourt's corners (turned 45 degrees): the frame's corners in the world.
		local r2 = math.sqrt(0.5)
		for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			local side, back = c[1] * H, c[2] * H
			-- side runs along (-1, 0, 1)/sqrt2, back along -(1, 0, 1)/sqrt2.
			local x = MotorRow.CX - side * r2 - back * r2
			local z = MotorRow.CZ + side * r2 - back * r2
			local s2, b2 = MotorRow.localXZ(x, z)
			assert(math.abs(s2 - side) < 1e-6 and math.abs(b2 - back) < 1e-6, "localXZ inverts the frame")
			assert(x < -160 - 25 or z < -160 - 25, "off the hub's square")
			assert(x < -25 and z < -25, "off the spoke roads")
			assert(x > -700 + 25 and z > -700 + 25, "inside the ring road")
			assert(not StuntPark.inside(x, z, 20) and not SoccerField.inside(x, z, 20), "clear of the stunt park and soccer")
		end
		assert(MotorRow.inside(-380, -380), "the middle")
		assert(not MotorRow.inside(0, 0) and not MotorRow.inside(-380, 380) and not MotorRow.inside(380, -380), "not the hub, stunt park or soccer")
	end)

	test("the path runs from the hub square's corner to the forecourt", function()
		local r2 = math.sqrt(0.5)
		local function onDiagonal(d)
			return MotorRow.CX + d * r2, MotorRow.CZ + d * r2
		end
		local x, z = onDiagonal(MotorRow.PATH_FROM - 1)
		assert(MotorRow.inside(x, z), "path start")
		assert(x < -160 and z < -160, "starts outside the square")
		-- Its far corners don't reach into the square.
		local w = MotorRow.PATH_W / 2
		local cx, cz = x - w * r2, z + w * r2
		assert(cx < -160 or cz < -160, "corner off the square")
		local x2, z2 = onDiagonal(MotorRow.PATH_FROM + 5)
		assert(not MotorRow.inside(x2, z2), "stops at the square")
	end)
end
