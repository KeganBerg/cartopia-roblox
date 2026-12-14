--!nocheck
-- The Cartopia Raceway: its layout (shared/Raceway), its arena in downtown Meridian (shared/Metro)
-- and the free-lap timing (server/Raceway).
return function(test)
	local R = require("../src/shared/Raceway")
	local Metro = require("../src/shared/Metro")
	local Laps = require("../src/server/Raceway")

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

	test("raceway: it stands in a walled arena on Meridian's blocks by the main avenue", function()
		local C, A = R.CITY, R.ARENA
		-- The arena agrees with the city's grid, street middle to street middle.
		assert(Metro.U_LINES[C.I0] == A.u0 and Metro.U_LINES[C.I1 + 1] == A.u1, "u matches Metro's streets")
		assert(Metro.V_LINES[C.J0] == A.v0 and Metro.V_LINES[C.J1 + 1] == A.v1, "v matches Metro's streets")
		assert(math.abs(C.yaw - Metro.YAW) < 1e-9 and C.y == Metro.Y, "same yaw and street height as Metro")
		-- Its blocks have no buildings and aren't parks or the square.
		local seen = 0
		for _, b in Metro.blocks() do
			if Metro.inArenaBlock(b.i, b.j) then
				seen += 1
				assert(b.arena and #b.lots == 0 and not b.park and not b.square, `block {b.i},{b.j} is the arena's`)
			else
				assert(not b.arena, "only the arena's blocks")
			end
		end
		assert(seen == (C.I1 - C.I0 + 1) * (C.J1 - C.J0 + 1), `{seen} arena blocks`)
		-- Everything inside the wall: the lap with its barriers, the stands, the pits, the paddock.
		for _, p in R.PATH do
			assert(R.inArena(p[1], p[2], R.BARRIER_STRAIGHT), `lap near the wall at {p[1]},{p[2]}`)
		end
		for _, a in R.AREAS do
			assert(R.inArena(a[1], a[3]) and R.inArena(a[2], a[4]), `stand outside the wall {a[1]},{a[3]}`)
		end
		local P = R.PADDOCK
		assert(R.inArena(P.x0, P.z0) and R.inArena(P.x1, P.z1), "paddock inside")
		-- Track space and the world round trip, and the start lands in the arena.
		local wx, wz = R.toWorld(R.START.x, R.START.z)
		local bx, bz = R.toLocal(wx, wz)
		assert(math.abs(bx - R.START.x) < 1e-6 and math.abs(bz - R.START.z) < 1e-6, "round trip")
		assert(Metro.inArena(wx, wz) and R.inArenaWorld(wx, wz), "the start is in the arena")
		local u, v = Metro.toCity(wx, wz)
		local cu, cv = R.toCity(R.START.x, R.START.z)
		assert(math.abs(u - cu) < 1e-6 and math.abs(v - cv) < 1e-6, "toCity agrees with Metro's")
		assert(math.abs(R.FLOOR_Y - (Metro.Y + 0.2)) < 1e-9, "the floor sits just over the streets")
	end)

	test("raceway: the streets inside the arena are closed, the ones round it stay open", function()
		local C, U, V = R.CITY, Metro.U_LINES, Metro.V_LINES
		local inner = U[C.I0 + 1]
		assert(Metro.closed("z", inner, (V[C.J0] + V[C.J1 + 1]) / 2), "inner street closed")
		assert(not Metro.closed("z", U[C.I0], (V[C.J0] + V[C.J1 + 1]) / 2), "the avenue on the wall stays open")
		assert(not Metro.closed("x", V[C.J0], (U[C.I0] + U[C.I1 + 1]) / 2), "the street on the far wall stays open")
		assert(Metro.closedStep(C.I0 + 1, C.J0 + 1, 0, 1), "inner step closed")
		assert(not Metro.closedStep(C.I0, C.J0 + 1, 0, 1), "outer step open")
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

	test("raceway: the lap is asphalt on the arena's floor", function()
		for i = 1, #R.PATH, 10 do
			local p = R.PATH[i]
			assert(R.distance(p[1], p[2]) == 0, "on the raceway's ground")
			assert(R.material(p[1], p[2]) == "Asphalt", "asphalt on the lap")
		end
	end)

	test("raceway: twelve grid slots behind the line, the pits beside the straight", function()
		assert(#R.GRID == 12)
		for _, g in R.GRID do
			assert(R.onGridLocal(g.x, g.z) and g.z < R.START.z and g.dz == 1)
			local d, _, side = R.nearest(g.x, g.z)
			assert(d < R.HALF - 4, "on the track")
		end
		assert(R.GRID[1].x < R.START.x, "pole on the infield side")
		for _, a in R.ARRIVE do
			assert(a.x > R.PIT.laneX0 and a.x < R.PIT.laneX1 and a.z > R.PIT.z0 and a.z < R.PIT.z1, "arrivals in the pit lane")
			assert(not R.onGridLocal(a.x, a.z), "not on the grid")
		end
		for k, g in R.WORLD_GRID do
			assert(R.onGrid(g.x, g.z) and R.gridDistance(g.x, g.z) == 0, `world slot {k} on the grid`)
		end
		assert(R.gridDistance(R.WORLD_ARRIVE[1].x, R.WORLD_ARRIVE[1].z) > 10, "pits off the grid")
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
			local w = R.checkpointsWorld(3)[k * per]
			assert(math.abs(w.x - R.WORLD_START.x) < 1 and math.abs(w.z - R.WORLD_START.z) < 1, "in the world too")
		end
	end)

	-- Drives a lap from just behind the line, ticking every dt.
	local function lap(L, id, t, speed, dt, count)
		local events = {}
		local s = -40
		local function at(ss)
			local x, z = R.at((ss % R.LENGTH + R.LENGTH) % R.LENGTH)
			return R.toWorld(x, z)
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
		local x, z = R.toWorld(R.at(R.LENGTH - 60))
		Laps.tick(L, 1, x, z, true, false, t + 1)
		local x2, z2 = R.toWorld(R.at(40))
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
		assert(g1 == R.WORLD_GRID[1])
		local g2 = Laps.freeSlot({ { X = g1.x, Z = g1.z } })
		assert(g2 == R.WORLD_GRID[2])
		local all = {}
		for _, g in R.WORLD_GRID do
			table.insert(all, { X = g.x, Z = g.z })
		end
		assert(Laps.freeSlot(all) == nil, "full")
		local a = Laps.freeArrive({ { X = R.WORLD_ARRIVE[1].x, Z = R.WORLD_ARRIVE[1].z } })
		assert(a == R.WORLD_ARRIVE[2])
	end)
end
