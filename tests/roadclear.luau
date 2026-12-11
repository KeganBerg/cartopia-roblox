--!nocheck
-- Tests for shared/RoadClear (where nothing may grow): it matches server/World's road grid, it
-- covers every road, crossroads, spoke and countryside road, and the countryside's trees keep
-- their whole crowns off the roads. tools/emulate/treeroads.luau checks the real built world.

local World = require("../src/server/World")
local RoadClear = require("../src/shared/RoadClear")
local Landscape = require("../src/shared/Landscape")
local TownLink = require("../src/shared/TownLink")
local HubEvents = require("../src/shared/HubEvents")

return function(test)
	test("roadclear: in step with the world's roads", function()
		assert(RoadClear.PITCH == World.PITCH, "pitch")
		assert(RoadClear.ROAD_W == World.ROAD_W, "road width")
		assert(RoadClear.HUB == World.HUB, "hub")
		assert(#RoadClear.LINES == 6, "road lines")
	end)

	test("roadclear: every road, crossroads and spoke is blocked; the land between is not", function()
		-- Along every road line, right across it, both ways.
		for _, l in RoadClear.LINES do
			for s = -3500, 3500, 50 do
				for _, off in { -24, 0, 24 } do
					assert(RoadClear.blocked(s, l + off), `road along x at z={l} s={s}`)
					assert(RoadClear.blocked(l + off, s), `road along z at x={l} s={s}`)
				end
			end
		end
		-- The spokes out of the hub, and the hub's square.
		for s = 0, 700, 25 do
			assert(RoadClear.blocked(10, s) and RoadClear.blocked(s, -10) and RoadClear.blocked(-10, -s) and RoadClear.blocked(-s, 10), `spoke at {s}`)
		end
		-- A tree 12 studs round, 20 studs past the kerb (a verge tree's nearest), is near enough.
		assert(RoadClear.blocked(700 + 25 + 8, 1800, 12), "crown over a kerb")
		assert(not RoadClear.blocked(700 + 25 + 13, 1800, 12), "clear past the kerb")
		-- The middle of a plot's meadow and the countryside away from roads are clear.
		assert(not RoadClear.blocked(1400, 1400 + 600, 5), "plot meadow")
		assert(not RoadClear.blocked(1400, 300, 5), "a town's land")
	end)

	test("roadclear: countryside roads, town spurs and the hub's car parks are blocked", function()
		for _, road in Landscape.ROADS do
			for i = 1, #road, 3 do
				local p = road[i]
				assert(RoadClear.blocked(p[1], p[2]), `country road at {p[1]},{p[2]}`)
			end
		end
		for i = 0, World.COUNT - 1 do
			local ox, oz = World.originXZ(i)
			local x0, x1, z0, z1 = TownLink.rectXZ(ox, oz)
			assert(RoadClear.blocked((x0 + x1) / 2, (z0 + z1) / 2), `town {i}'s spur`)
		end
		assert(RoadClear.blocked(HubEvents.LOT.x, HubEvents.LOT.z), "the Car Meet lot")
		local S = HubEvents.SPUR
		assert(RoadClear.blocked((S.x0 + S.x1) / 2, S.z), "the Car Meet lot's road in")
	end)

	test("roadclear: countryside trees keep their crowns off every road", function()
		for _, season in { "winter", "summer" } do
			for _, t in Landscape.trees(season) do
				local reach = Landscape.CROWN * t[5]
				assert(not RoadClear.blocked(t[1], t[2], reach), `{season} tree at {math.floor(t[1])},{math.floor(t[2])} reaches a road`)
			end
		end
	end)
end
