--!nocheck
-- Tests for shared/Landscape, the countryside past the last ring road: it fits server/World, it
-- leaves the ring road and the world's edge level, and its roads are gentle enough to drive.

local World = require("../src/server/World")
local Landscape = require("../src/shared/Landscape")

return function(test)
	test("landscape: in step with the world's plots, roads and edge", function()
		assert(Landscape.PITCH == World.PITCH, "pitch")
		assert(Landscape.OUTSKIRTS == World.OUTSKIRTS, "outskirts")
		assert(Landscape.FARMLAND == World.FARMLAND, "farmland")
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
		for r = 2, Landscape.FARM_ROAD - 1 do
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

	test("landscape: farmland past the mountains, with farms on level yards off the Farm Loop", function()
		assert(#Landscape.ROADS == Landscape.FARM_ROAD + 4, `{#Landscape.ROADS} roads`)
		-- Each gorge road joins the Country Loop to the Farm Loop.
		for r = Landscape.FARM_ROAD + 1, #Landscape.ROADS do
			local g = Landscape.ROADS[r]
			local a, b = g[1], g[#g]
			assert(math.max(math.abs(a[1]), math.abs(a[2])) < Landscape.COUNTRY - 400, `gorge {r} starts at {a[1]},{a[2]}`)
			assert(math.max(math.abs(b[1]), math.abs(b[2])) > Landscape.COUNTRY + 400, `gorge {r} ends at {b[1]},{b[2]}`)
		end
		-- Fields lie low: no mountains past the foot.
		for k = 0, 99 do
			local a = k / 100 * 2 * math.pi
			local dx, dz = math.cos(a), math.sin(a)
			local m = math.max(math.abs(dx), math.abs(dz))
			for _, out in { 300, 800, 1300 } do
				local x, z = dx / m * (Landscape.COUNTRY + out), dz / m * (Landscape.COUNTRY + out)
				local s = Landscape.sample(x, z)
				assert(s.h > -4 and s.h < 40, `field at {x},{z} is {s.h}`)
			end
		end
		local farms = Landscape.FARMS
		assert(#farms > 40 and #farms < 90, `{#farms} farms`)
		local kinds = {}
		for _, f in farms do
			kinds[f.kind] = true
			-- The yard is level at the road's top, clear of the roads, inside the farmland.
			for _, c in { { 0, 0 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
				local x = f.x + f.ax * c[1] * (Landscape.YARD_W / 2 - 2) + f.ox * c[2] * (Landscape.YARD_D / 2 - 2)
				local z = f.z + f.az * c[1] * (Landscape.YARD_W / 2 - 2) + f.oz * c[2] * (Landscape.YARD_D / 2 - 2)
				local s = Landscape.sample(x, z)
				assert(math.abs(s.h - f.y) < 0.5, `farm {f.seed} yard at {x},{z}: {s.h} vs {f.y}`)
				assert(s.road > Landscape.SHOULDER, `farm {f.seed} yard on a road`)
				local m = math.max(math.abs(x), math.abs(z))
				assert(m > Landscape.COUNTRY + 100 and m < Landscape.REACH - 60, `farm {f.seed} at {m}`)
			end
		end
		for _, k in { "barn", "dairy", "windmill", "orchard", "hay" } do
			assert(kinds[k], `no {k} farm`)
		end
		-- Two farms never share ground.
		for i = 1, #farms do
			for j = i + 1, #farms do
				local d = math.sqrt((farms[i].x - farms[j].x) ^ 2 + (farms[i].z - farms[j].z) ^ 2)
				assert(d > Landscape.YARD_W + 30, `farms {i} and {j} overlap`)
			end
		end
	end)

	test("landscape: each farm's pieces stand in its yard, with a simple far shape and few parts", function()
		local FarmProps = require("../src/shared/FarmProps")
		for _, kind in { "barn", "dairy", "windmill", "orchard", "hay" } do
			for _, season in { "winter", "summer" } do
				local near, mid = 0, 0
				for _, p in FarmProps.pieces(kind, 7, season) do
					assert(p.w > 0 and p.h > 0 and p.d > 0, `{kind} {p.n} has no size`)
					assert(math.abs(p.u) < Landscape.YARD_W / 2 + 5, `{kind} {p.n} off the yard at u {p.u}`)
					assert(p.v > -(Landscape.YARD_GAP + Landscape.YARD_D / 2) + Landscape.SHOULDER and p.v < Landscape.YARD_D / 2 + 5, `{kind} {p.n} off the yard at v {p.v}`)
					if p.lod ~= "mid" then
						near += 1
					end
					if p.lod ~= "near" then
						mid += 1
					end
				end
				assert(near > 30 and near < 120, `{kind}: {near} near parts`)
				assert(mid >= 3 and mid < 16, `{kind}: {mid} far parts`)
			end
		end
	end)

	test("landscape: the fields' trees and animals stay off the roads, with a sane part count", function()
		local FarmProps = require("../src/shared/FarmProps")
		local C = FarmProps.CELL
		local total, animals, cells = 0, 0, 0
		for ix = -16, 15 do
			for _, iz in { -15, -14, -13, 12, 13, 14 } do
				local pieces, herd = FarmProps.cell(Landscape, ix, iz, "summer")
				cells += 1
				total += #pieces
				animals += #herd
				assert(#pieces < 140, `cell {ix},{iz}: {#pieces} pieces`)
				for _, p in pieces do
					if not p.a then
						assert(Landscape.road(p.u, p.v) > 24, `{p.n} on a road at {p.u},{p.v}`)
					end
				end
				for _, a in herd do
					assert(Landscape.road(a.x, a.z) > 30, `{a.kind} on a road`)
				end
			end
		end
		assert(animals > cells / 2, `only {animals} animals in {cells} cells`)
		assert(total / cells < 70, `{total / cells} pieces a cell`)
	end)
end
