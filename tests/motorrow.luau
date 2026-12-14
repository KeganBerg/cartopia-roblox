--!nocheck
-- Tests for Motor Row's layout (shared/MotorRow): the forecourt and its car park front the hub's
-- -x road, clear of the hub's square, the stunt park and Car Soccer, joined to the road by two
-- drives and to the hub's square by a sidewalk.

local MotorRow = require("../src/shared/MotorRow")
local StuntPark = require("../src/shared/StuntPark")
local SoccerField = require("../src/shared/SoccerField")
local HubEvents = require("../src/shared/HubEvents")
local Places = require("../src/shared/Places")

local ROAD_EDGE = 25 -- the spoke roads' kerbs' outer edge from their middle (server/World: 22 + 3)
local HUB_HALF = 160 -- the hub's square (server/World.HUB / 2)

return function(test)
	test("motor row: frame and world agree both ways", function()
		for _, q in { { 0, 0 }, { 50, -20 }, { -105, 105 }, { 30, -167 } } do
			local x, z = MotorRow.worldXZ(q[1], q[2])
			local a, b = MotorRow.localXZ(x, z)
			assert(math.abs(a - q[1]) < 1e-6 and math.abs(b - q[2]) < 1e-6, "round trip")
		end
	end)

	test("motor row: the car park meets the -x road's kerb, the forecourt stands back from it", function()
		local x0, x1, z0, z1 = MotorRow.lotRect()
		-- Its road side lies on the kerb's outer edge, along the road (constant z).
		local ax, az = MotorRow.worldXZ(x0, z0)
		local bx, bz = MotorRow.worldXZ(x1, z0)
		assert(math.abs(az - bz) < 1e-6 and math.abs(math.abs(az) - ROAD_EDGE) < 1e-6, "lot edge on the kerb")
		assert(ax < -HUB_HALF and bx < -HUB_HALF, "past the hub's square")
		-- The forecourt and shops on the far side of the lot from the road.
		local _, fz = MotorRow.worldXZ(0, MotorRow.HALF)
		assert(math.abs(fz) > math.abs(az) + MotorRow.lotDepth(), "forecourt behind the car park")
		local _ = z1
	end)

	test("motor row: clear of the hub's square, its roads and the other hub features", function()
		for side = -MotorRow.HALF - 16, MotorRow.HALF + 16, 8 do
			for back = -MotorRow.HALF - MotorRow.lotDepth(), MotorRow.HALF + 16, 8 do
				local x, z = MotorRow.worldXZ(side, back)
				assert(not (math.abs(x) < HUB_HALF and math.abs(z) < HUB_HALF), "on the square")
				assert(math.abs(z) >= ROAD_EDGE - 1e-6 and math.abs(x) >= ROAD_EDGE, "on a spoke road")
				assert(not StuntPark.inside(x, z, 10), "on the stunt park")
				assert(not SoccerField.covers(x, z, 10), "on Car Soccer")
				assert(not HubEvents.onLot(x, z, 10) and not HubEvents.nearArch(x, z), "on the Meet Lot or the Raceway gate")
			end
		end
		assert(not MotorRow.inside(0, 0) and not MotorRow.inside(-380, 380) and not MotorRow.inside(380, -380), "not the hub, stunt park or soccer")
	end)

	test("motor row: the sidewalk runs from the car park to the hub's square", function()
		local a, b, c, d = MotorRow.walkRect()
		local ax, az = MotorRow.worldXZ(a, c)
		local bx, bz = MotorRow.worldXZ(b, d)
		local near = math.min(math.abs(ax), math.abs(bx))
		assert(math.abs(near - HUB_HALF) < 1e-6, `the sidewalk stops {near} from the hub's middle`)
		assert(MotorRow.inside((ax + bx) / 2, (az + bz) / 2), "the sidewalk counts as Motor Row")
	end)

	test("motor row: two drives open the road's kerb, inside the car park's ends", function()
		local gaps = MotorRow.kerbGaps()
		assert(#gaps == 2, "two drives")
		for _, g in gaps do
			-- Each reaches from the lot's edge into the kerb (22..25 off the road's middle).
			assert(math.max(math.abs(g[3]), math.abs(g[4])) >= ROAD_EDGE and math.min(math.abs(g[3]), math.abs(g[4])) <= 22, "into the kerb")
			assert(g[2] - g[1] == MotorRow.DRIVE_HALF * 2, "drive width")
		end
		for _, x in MotorRow.DRIVES do
			assert(math.abs(x) + MotorRow.DRIVE_HALF < MotorRow.HALF, "drive inside the lot")
			assert(math.abs(x) - MotorRow.DRIVE_HALF > MotorRow.CROSS_HALF, "drive clear of the crossing")
		end
	end)

	test("motor row: the Warp spot is on its road, heading for the way in", function()
		local s = Places.spot("motorrow")
		assert(s, "no spot")
		assert(math.abs(s.z) < 22 and s.z ~= 0, "on the road, off its middle line")
		assert(math.abs(s.dx * s.dx + s.dz * s.dz - 1) < 1e-3, "unit way")
		-- 90 studs on is the drive in.
		local tx, tz = s.x + s.dx * 90, s.z + s.dz * 90
		local side = MotorRow.localXZ(tx, tz)
		assert(math.abs(side - MotorRow.DRIVES[1]) < 1, "drive in ahead")
		assert(not MotorRow.inside(s.x, s.z), "starts on the road")
		local p = Places.at(MotorRow.CX, MotorRow.CZ)
		assert(p and p.id == "motorrow", "the forecourt is the Motor Row place")
	end)
end
