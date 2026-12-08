--!nocheck
-- Tests for shared/Landscape, the countryside past the last ring road: it fits server/World, it
-- leaves the ring road and the world's edge level, and its roads are gentle enough to drive.

local World = require("../src/server/World")
local Landscape = require("../src/shared/Landscape")

return function(test)
	test("landscape: in step with the world's plots, roads and edge", function()
		assert(Landscape.PITCH == World.PITCH, "pitch")
		assert(Landscape.OUTSKIRTS == World.OUTSKIRTS, "outskirts")
		local _, gz = World.originXZ(World.COUNT - 1)
		local ring = math.max(math.abs(gz), math.abs(select(1, World.originXZ(World.COUNT - 1)))) + World.PITCH / 2
		assert(Landscape.INNER == ring + World.ROAD_W / 2 + 3, `band starts at {Landscape.INNER}, ring kerb at {ring + World.ROAD_W / 2 + 3}`)
	end)

	test("landscape: level beside the ring road and at the world's edge", function()
		for k = 0, 199 do
			local a = k / 200 * 2 * math.pi
			local dx, dz = math.cos(a), math.sin(a)
			local m = math.max(math.abs(dx), math.abs(dz))
			-- Just past the ring road's kerb, off the roads in: flat, just under the kerb's top.
			local x, z = dx / m * (Landscape.INNER + 10), dz / m * (Landscape.INNER + 10)
			local s = Landscape.sample(x, z)
			if s.road > 40 then
				assert(math.abs(s.h - -1.2) < 0.01, `verge at {x},{z} is {s.h}`)
			end
			-- At the edge, down where the far land carries on.
			local ex, ez = dx / m * (Landscape.REACH - 1), dz / m * (Landscape.REACH - 1)
			local e = Landscape.sample(ex, ez)
			assert(e.h < 2 and e.h > -20, `edge at {ex},{ez} is {e.h}`)
		end
	end)

	test("landscape: roads climb gently and stay inside the band", function()
		for r, road in Landscape.ROADS do
			for i = 1, #road - 1 do
				local a, b = road[i], road[i + 1]
				local run = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
				if run > 1 then
					local grade = math.abs(b[3] - a[3]) / run
					assert(grade < 0.11, `road {r} point {i}: grade {grade}`)
				end
				local m = math.max(math.abs(a[1]), math.abs(a[2]))
				assert(m >= Landscape.INNER - 5 and m < Landscape.REACH - 60, `road {r} point {i} at {m}`)
			end
		end
		-- Each road in starts level with the ring road.
		for r = 2, #Landscape.ROADS do
			assert(math.abs(Landscape.ROADS[r][1][3] - -0.6) < 0.01, `road {r} starts at {Landscape.ROADS[r][1][3]}`)
		end
	end)

	test("landscape: the ground under a road is the road's top", function()
		for _, road in Landscape.ROADS do
			for i = 1, #road, 7 do
				local p = road[i]
				if not Landscape.underBridge(p[1], p[2]) then
					local s = Landscape.sample(p[1], p[2])
					assert(math.abs(s.h - p[3]) < 0.5, `road at {p[1]},{p[2]}: ground {s.h}, road {p[3]}`)
				end
			end
		end
	end)

	test("landscape: the lake is shallow over Horizon's apron and the bridge spans it", function()
		local b = Landscape.BRIDGE
		for z = b.z0, b.z1, 20 do
			for x = b.x - 500, b.x + 500, 20 do
				local s = Landscape.sample(x, z)
				assert(s.h > -20, `lake bed at {x},{z} is {s.h}`)
			end
		end
		-- The loop crosses where the water is, and lands on dry ground at both ends.
		assert(Landscape.lakeQ(b.x, (b.z0 + b.z1) / 2) < 1, "no water under the bridge's middle")
		assert(Landscape.lakeQ(b.x, b.z0 - 30) > 1 and Landscape.lakeQ(b.x, b.z1 + 30) > 1, "a bridge end in the water")
	end)

	test("landscape: trees stand clear of roads, water and each other's spot", function()
		local trees = Landscape.trees("winter")
		assert(#trees > 250 and #trees < 650, `{#trees} trees`)
		for _, t in trees do
			local d = Landscape.road(t[1], t[2])
			assert(d > 30, `tree on a road at {t[1]},{t[2]}`)
			assert(Landscape.lakeQ(t[1], t[2]) > 1.3, "tree in the lake")
			assert(Landscape.inside(t[1], t[2]), "tree outside the band")
		end
	end)
end
