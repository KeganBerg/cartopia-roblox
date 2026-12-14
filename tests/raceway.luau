--!nocheck
-- The Cartopia Raceway: its layout (shared/Raceway), the ground under it (shared/Landscape) and
-- the free-lap timing (server/Raceway).
return function(test)
	local R = require("../src/shared/Raceway")
	local Landscape = require("../src/shared/Landscape")
	local Laps = require("../src/server/Raceway")
	local StuntPark = require("../src/shared/StuntPark")

	test("raceway: the lap closes on itself and is about 3,400 studs", function()
		assert(R.LENGTH > 3000 and R.LENGTH < 3800, `lap {R.LENGTH}`)
		local x0, z0 = R.at(0)
		local x1, z1 = R.at(R.LENGTH - 0.01)
		assert((x0 - x1) ^ 2 + (z0 - z1) ^ 2 < 1, "the end meets the start")
		assert(math.abs(x0 - R.START.x) < 0.5 and math.abs(z0 - R.START.z) < 0.5, "s = 0 is the start line")
		-- Smooth: no jumps between path samples.
		for i = 2, #R.PATH do
			local a, b = R.PATH[i - 1], R.PATH[i]
			assert((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 < (R.STEP * 1.2) ^ 2, `jump at {i}`)
		end
	end)

	test("raceway: it lies in the farmland's +x/+z corner, inside the world's edge and clear of the stunt park", function()
		for _, p in R.PATH do
			assert(p[1] > Landscape.COUNTRY + 300 and p[2] > Landscape.COUNTRY + 100, "past the countryside")
			assert(p[1] < Landscape.REACH - 60 and p[2] < Landscape.REACH - 60, "inside the world's edge")
		end
		if StuntPark.onPad then
			assert(not StuntPark.onPad(R.START.x, R.START.z), "not on the stunt park")
		end
	end)

	test("raceway: the lap never crosses itself (except under the bridge)", function()
		local n = #R.PATH
		for i = 1, n, 3 do
			local a = R.PATH[i]
			for j = i + 12, n, 3 do
				local b = R.PATH[j]
				local gap = math.abs(a[3] - b[3])
				gap = math.min(gap, R.LENGTH - gap)
				if gap > 200 then
					local d = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
					local nearBridge = math.abs(a[3] - R.BRIDGE_S) < 60 or math.abs(b[3] - R.BRIDGE_S) < 60
					assert(d > R.HALF * 2 + 10 or nearBridge, `the lap runs into itself at s {a[3]} / {b[3]}`)
				end
			end
		end
	end)

	test("raceway: the ground is level asphalt on the lap and eases back into the fields", function()
		for i = 1, #R.PATH, 10 do
			local p = R.PATH[i]
			assert(R.distance(p[1], p[2]) == 0, "on the raceway's ground")
			assert(R.material(p[1], p[2]) == "Asphalt", "asphalt on the lap")
			local h = Landscape.sample(p[1], p[2]).h
			assert(math.abs(h - R.GROUND) < 0.6, `level at {p[1]},{p[2]}: {h}`)
		end
		assert(Landscape.raceDistance(R.START.x, R.START.z) == 0)
		assert(Landscape.raceDistance(5000, 5000) > 100, "the farmland further in isn't the raceway's")
	end)

	test("raceway: twelve grid slots behind the line, the pits beside the straight", function()
		assert(#R.GRID == 12)
		for _, g in R.GRID do
			assert(R.onGrid(g.x, g.z) and g.z < R.START.z and g.dz == 1)
			local d, _, side = R.nearest(g.x, g.z)
			assert(d < R.HALF - 4, "on the track")
		end
		assert(R.GRID[1].x < R.START.x, "pole on the infield side")
		for _, a in R.ARRIVE do
			assert(a.x > R.PIT.laneX0 and a.x < R.PIT.laneX1 and a.z > R.PIT.z0 and a.z < R.PIT.z1, "arrivals in the pit lane")
			assert(not R.onGrid(a.x, a.z), "not on the grid")
		end
		for i = 1, R.GARAGE.count do
			local z = R.garageZ(i)
			assert(math.abs(z - R.towerZ()) > R.GARAGE.tower / 2, "garages clear of the tower")
		end
	end)

	test("raceway: checkpoints go round in order and the last of each lap is the line", function()
		local cp = R.checkpoints(3)
		local per = #cp // 3
		assert(#cp % 3 == 0 and per >= 8)
		for k = 1, 3 do
			local c = cp[k * per]
			assert(math.abs(c.x - R.START.x) < 1 and math.abs(c.z - R.START.z) < 1, "lap ends at the line")
		end
	end)

	-- Drives a lap from just behind the line, ticking every dt.
	local function lap(L, id, t, speed, dt, count)
		local events = {}
		local s = -40
		local function at(ss)
			local x, z = R.at((ss % R.LENGTH + R.LENGTH) % R.LENGTH)
			return x, z
		end
		local x, z = at(s)
		for _, e in Laps.tick(L, id, x, z, true, false, t) do
			table.insert(events, e)
		end
		while s < R.LENGTH * (count or 1) + 40 do
			s += speed * dt
			t += dt
			x, z = at(s)
			for _, e in Laps.tick(L, id, x, z, true, false, t) do
				table.insert(events, e)
			end
		end
		return events, t
	end

	test("raceway: free laps time from line to line, after every checkpoint", function()
		local L = Laps.laps()
		local e1 = lap(L, 1, 0, 80, 0.1, 2)
		assert(e1[1] and e1[1].op == "start", "the first crossing starts the clock")
		local got
		for _, e in e1 do
			if e.op == "lap" then
				got = e.ms
			end
		end
		assert(got, "a lap is timed")
		local want = R.LENGTH / 80 * 1000
		assert(math.abs(got - want) < 150, `lap {got} ms vs {want}`)
	end)

	test("raceway: no lap for cutting across, warping, too quick, or out of the car", function()
		local L = Laps.laps()
		local _, t = lap(L, 1, 0, 80, 0.1)
		-- Back over the line after a short cut: no checkpoints passed.
		local x, z = R.at(R.LENGTH - 60)
		Laps.tick(L, 1, x, z, true, false, t + 1)
		local x2, z2 = R.at(40)
		local e = Laps.tick(L, 1, x2, z2, true, false, t + 2)
		for _, v in e do
			assert(v.op ~= "lap", "a cut doesn't count")
		end
		-- Out of the car: off.
		local off = Laps.tick(L, 1, x2, z2, false, false, t + 3)
		assert(off[1] and off[1].op == "off")
		-- Too quick to be real.
		local Q = Laps.laps()
		local _, tq = lap(Q, 2, 0, R.FASTEST * 3, 0.05)
		local eq = lap(Q, 2, tq, R.FASTEST * 3, 0.05)
		for _, v in eq do
			assert(v.op ~= "lap", "too quick")
		end
	end)

	test("raceway: grid slots and pit spots go to the first free one", function()
		local g1 = Laps.freeSlot({})
		assert(g1 == R.GRID[1])
		local g2 = Laps.freeSlot({ { X = g1.x, Z = g1.z } })
		assert(g2 == R.GRID[2])
		local all = {}
		for _, g in R.GRID do
			table.insert(all, { X = g.x, Z = g.z })
		end
		assert(Laps.freeSlot(all) == nil, "full")
		local a = Laps.freeArrive({ { X = R.ARRIVE[1].x, Z = R.ARRIVE[1].z } })
		assert(a == R.ARRIVE[2])
	end)
end
