--!nocheck
-- GUIDE ME's way by road (shared/WorldRoute), anywhere in the world.
return function(test)
	local Route = require("../src/shared/WorldRoute")
	local Hints = require("../src/shared/MapHints")
	local Places = require("../src/shared/Places")
	local Quests = require("../src/shared/SideQuests")
	local Regions = require("../src/shared/MapRegions")

	local function length(pts)
		local n = 0
		for k = 2, #pts do
			n += math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][3] - pts[k - 1][3]) ^ 2)
		end
		return n
	end

	test("worldroute: every road joins up, but the island's", function()
		local N = Route.net()
		local seen, count = {}, 0
		for i = 1, #N.x do
			if not seen[i] then
				count += 1
				local stack = { i }
				seen[i] = true
				while #stack > 0 do
					for _, m in N.near[table.remove(stack)] do
						if not seen[m] then
							seen[m] = true
							table.insert(stack, m)
						end
					end
				end
			end
		end
		assert(count == 2, `{count} nets of roads, not two`)
	end)

	test("worldroute: readied a little at a time it's the same net, and never spoils one in use", function()
		local use = Route.net()
		local rests = 0
		Route.warm(function()
			rests += 1
		end)
		assert(rests == 0 and Route.net() == use, "built again over the one in use")
		local slow = Route._build(function()
			rests += 1
		end)
		assert(rests > 100, `only {rests} rests`)
		assert(#slow.x == #use.x and #slow.segs == #use.segs, "a different net")
	end)

	test("worldroute: from the hub there's a way to every warp, not much further than it need be", function()
		for _, s in Hints.stops(Places, function() return true end) do
			local stop, ferry = Route.stop(0, 110, s)
			local pts, cliff = Route.find(0, 110, s)
			assert(#pts >= 2, `no way to {s.to}`)
			local e = pts[#pts]
			assert(cliff or (e[1] - stop.x) ^ 2 + (e[3] - stop.z) ^ 2 < 4, `the way to {s.to} stops short`)
			assert(ferry == (Regions.at(s.x, s.z).id == "island"), `{s.to}: the ferry`)
			local crow = math.sqrt(stop.x ^ 2 + (stop.z - 110) ^ 2)
			assert(length(pts) < crow * 1.7 + 700, `the way to {s.to} is {length(pts)} for {crow}`)
		end
	end)

	test("worldroute: a clue's way stops at its circle's edge, and there's none inside it", function()
		for _, q in Quests.LIST do
			if q.secret then
				for _, h in Hints.clues({ [q.id] = 1 }, function() end) do
					local x, z = h.x + 900, h.z
					if Regions.at(x, z).id ~= h.region then
						continue
					end
					local pts, cliff = Route.find(x, z, h)
					local e = pts[#pts]
					local d = math.sqrt((e[1] - h.x) ^ 2 + (e[3] - h.z) ^ 2)
					assert(cliff or math.abs(d - h.r) < 1, `{h.id}: the way ends {d} from the middle of a circle {h.r}`)
					assert(#Route.find(h.x + h.r * 0.5, h.z, h) == 0, `{h.id}: a way inside the circle`)
				end
			end
		end
	end)

	test("worldroute: over open ground the line lies on it, and never goes up a cliff at the end", function()
		for _, s in Hints.stops(Places, function() return true end) do
			local pts = Route.find(s.x + 120, s.z + 60, s)
			for k = 3, #pts do
				assert(math.abs(pts[k][2] - pts[k - 1][2]) <= Route.CLIFF, `{s.to}: a cliff on the way`)
			end
		end
	end)

	test("worldroute: out of a town the way keeps to its streets and lane, and another town's take their place", function()
		local Link = require("../src/shared/TownLink")
		local N = Route.net()
		for _, town in { { 0, -1400 }, { 1400, 0 }, { 0, -1400 } } do
			local ox, oz = town[1], town[2]
			assert(Route.plot(ox + 100, oz - 200) == ox, "the plot's middle")
			-- A street through the middle of town, and the lane it needs out to the spur.
			local roads = {}
			for k = 0, 23 do
				table.insert(roads, `{k},11`)
				table.insert(roads, `11,{k}`)
			end
			for _, k in Link.tiles(ox, oz, roads, {}) do
				table.insert(roads, k)
			end
			Route.town(ox, oz, roads)
			local size = #N.x
			Route.town(ox, oz, roads)
			assert(#N.x == size, "the same town twice")
			local on = {}
			for _, r in roads do
				local tx, tz = string.match(r, "^(-?%d+),(-?%d+)$")
				on[`{tx},{tz}`] = true
			end
			local pts = Route.find(ox - 10, oz - 180, { x = 0, z = 110 })
			assert(#pts > 10, "no way out of town")
			for k = 3, #pts do
				local a, b = pts[k - 1], pts[k]
				for f = 0, 1, 0.1 do
					local x, z = a[1] + (b[1] - a[1]) * f - ox, a[3] + (b[3] - a[3]) * f - oz
					if math.max(math.abs(x), math.abs(z)) < Link.NEAR - 1 then
						-- (A corner rounded may brush the kerb.)
						local near = false
						for _, d in { { 0, 0 }, { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 } } do
							near = near or on[string.format("%d,%d", math.round((x + d[1]) / Link.TILE + 11.5), math.round((z + d[2]) / Link.TILE + 11.5))]
						end
						assert(near, `off the street at {x},{z}`)
						assert(math.abs(a[2] - Link.TOWN_TOP) < 0.01, "not on the street's top")
					end
				end
			end
		end
	end)

	test("worldroute: home from the island goes to the ferry's booth", function()
		local I = require("../src/shared/Island")
		local pts = Route.find(I.X + 600, I.Z + 300, { x = 0, z = 0 })
		local e = pts[#pts]
		assert(Regions.at(e[1], e[3]).id == "island", "the way leaves the island")
	end)
end
