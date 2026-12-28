--!nocheck
-- Tests for shared/HubCircuit (the Hub Circuit's layout), server/HubCircuit (getting there) and its
-- Grand Prix grid (shared/HubEvents.RACE2, VENUES, raceHint).

local HC = require("../src/shared/HubCircuit")
local Server = require("../src/server/HubCircuit")
local Ev = require("../src/shared/HubEvents")
local HubRace = require("../src/server/HubRace")
local Places = require("../src/shared/Places")
local Raceway = require("../src/shared/Raceway")
local TownSquare = require("../src/shared/TownSquare")
local World = require("../src/server/World")
local Laps = require("../src/server/Raceway")

local PITCH = 1400

local function V(x, z)
	return { X = x, Y = 0, Z = z }
end

return function(test)
	test("hubcircuit: the lap fits its spare cell, its bends never come near each other", function()
		assert(TownSquare.spare(-1, 1), "cell (-1, 1) is spare")
		local C = HC.CELL
		local half = World.PITCH / 2
		assert(math.abs(C.x0 - (-PITCH - half + World.ROAD_W / 2 + 3)) < 1e-6, "out to the west road's kerb")
		assert(HC.LENGTH > 4000 and HC.LENGTH < 5000, `a long lap ({HC.LENGTH})`)
		local path = HC.lap.path
		for _, p in path do
			for _, side in { -1, 1 } do
				local x, z = p[1] + -p[5] * side * (HC.BARRIER + 4), p[2] + p[4] * side * (HC.BARRIER + 4)
				assert(HC.covers(x, z, -20), `the barriers stay in the cell ({x}, {z})`)
			end
		end
		-- Parts of the lap more than 400 apart round it are at least 200 apart on the ground.
		for i = 1, #path, 4 do
			for j = 1, #path, 4 do
				local ds = math.abs(path[i][3] - path[j][3])
				ds = math.min(ds, HC.LENGTH - ds)
				if ds > 400 then
					local d = math.sqrt((path[i][1] - path[j][1]) ^ 2 + (path[i][2] - path[j][2]) ^ 2)
					assert(d > 2 * HC.BARRIER + 80, `bends too close ({d})`)
				end
			end
		end
	end)

	test("hubcircuit: no braking board stands in the gravel, inside the barriers", function()
		for _, p in HC.PIECES do
			if p.kind == "arc" and p.r <= 80 then
				for i, b in HC.brakeSpots(p) do
					local d, s = HC.nearest(b.x, b.z)
					local wall = if HC.trap(s, b.side) then HC.BARRIER + 3.9 else HC.BARRIER_STRAIGHT
					assert(d > wall + 1, `a board {i} at {b.x}, {b.z} is {d} off the middle, the wall {wall}`)
				end
			end
		end
	end)

	test("hubcircuit: stands, pits, paddock and the way in keep off the track", function()
		for _, st in HC.STANDS do
			local b = HC.standBox(st)
			assert(HC.covers(b[1], b[3], -2) and HC.covers(b[2], b[4], -2), `{st.name} stand in the cell`)
			for x = b[1], b[2], 4 do
				for z = b[3], b[4], 4 do
					assert(HC.nearest(x, z) > HC.EDGE + 10, `{st.name} stand clear of the track at {x}, {z}`)
				end
			end
		end
		for _, r in HC.paved() do
			for x = r[1], r[2], 4 do
				for z = r[3], r[4], 4 do
					assert(HC.nearest(x, z) >= HC.EDGE - 0.01, `paving off the asphalt at {x}, {z}`)
				end
			end
		end
		-- The way in meets the ring road through an opening in its kerb.
		local g = HC.kerbGaps()[1]
		assert(g[1] == 1 and g[2] < HC.WAY.x and g[3] > HC.WAY.x, "kerb gap round the way in")
		-- Seats face the track.
		for _, st in HC.STANDS do
			local seats = HC.seats(st)
			assert(#seats > 100, `{st.name}: {#seats} seats`)
			local s = seats[1]
			local d0 = HC.nearest(s[1], s[3])
			local d1 = HC.nearest(s[1] + s[4] * 10, s[3] + s[5] * 10)
			assert(d1 < d0, `{st.name} faces the track`)
		end
	end)

	test("hubcircuit: trees stand clear of the track, the paving, the stands and the way in", function()
		local trees = HC.trees()
		assert(#trees > 150, `{#trees} trees`)
		for _, t in trees do
			assert(HC.treeClear(t[1], t[2], 6.6 * t[4]), `tree at {t[1]}, {t[2]}`)
			assert(t[3] == "pine" or t[3] == "oak")
		end
	end)

	test("hubcircuit: the grid is twelve slots on the main straight behind the line", function()
		assert(#HC.GRID == 12)
		for _, g in HC.GRID do
			assert(HC.onGrid(g.x, g.z), "each slot is on the grid")
			assert(g.x > HC.START.x and math.abs(g.z - HC.MAIN_Z) < HC.HALF, "behind the line, on the asphalt")
		end
		assert(not HC.onGrid(HC.START.x - 20, HC.MAIN_Z), "past the line isn't")
		-- Free slots skip cars; a full grid sends you to the pit lane.
		local taken = {}
		for i = 1, 3 do
			table.insert(taken, V(HC.GRID[i].x, HC.GRID[i].z))
		end
		assert(Server.freeSlot(taken) == HC.GRID[4], "the first free slot")
		taken = {}
		for _, g in HC.GRID do
			table.insert(taken, V(g.x, g.z))
		end
		assert(Server.freeSlot(taken) == nil, "all twelve full")
		local a = Server.freeArrive({})
		assert(a.z > HC.PIT.lane0 and a.z < HC.PIT.lane1 and a.x > HC.PIT.x0 and a.x < HC.PIT.x1, "arrive in the pit lane")
	end)

	test("hubcircuit: a Grand Prix here counts down, races 3 laps and finishes", function()
		assert(Ev.RACE2.laps == 3 and #Ev.RACE2.points % 3 == 0, "3 laps of checkpoints")
		local last = Ev.RACE2.points[#Ev.RACE2.points]
		assert(math.abs(last.x - HC.START.x) < 1 and math.abs(last.z - HC.MAIN_Z) < 1, "the finish is the start line")
		local race = HubRace.new(Ev.RACE2, PITCH, Ev.onGrid2)
		race:open({ start = 0, closeAt = 600 })
		local g = HC.GRID[1]
		race:tick(1, "Ann", g.x, g.z, 0, true, 5, "d")
		local goAt = race.heat.goAt
		assert(goAt == 5 + HubRace.COUNT, "Ann's stop starts the countdown")
		race:tick(1, "Ann", g.x, g.z, 0, true, goAt, "d")
		local x, z, t = g.x, g.z, goAt
		local done = nil
		for _, p in race.points do
			local dx, dz = p.x - x, p.z - z
			local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / 9))
			for k = 1, steps do
				t += 0.1
				for _, e in race:tick(1, "Ann", x + dx * k / steps, z + dz * k / steps, 90, true, t, "d") do
					if e.op == "done" then
						done = e
					end
				end
			end
			x, z = p.x, p.z
		end
		assert(done and done.place == 1, "Ann finishes first")
		-- The raceway's grid isn't this one.
		local rg = Raceway.WORLD_GRID[1]
		assert(not Ev.onGrid2(rg.x, rg.z) and not Ev.onGrid(g.x, g.z), "two separate grids")
	end)

	test("hubcircuit: the banner near its grid talks about the Hub Circuit's heat", function()
		local g = HC.GRID[1]
		local live = { id = "race", phase = "live", heats = { raceway = { open = true }, hub = { open = true, goAt = 110 } } }
		local text, where = Ev.raceHint(live, g.x, g.z, true, false, 100)
		assert(text and string.find(text, "GO in 10"), "its own countdown")
		assert(where and string.find(where, "Hub Circuit") and string.find(where, "Winner"), "says where and what you win")
		local v, d = Ev.nearestVenue(g.x, g.z)
		assert(v.key == "hub" and d == 0)
		assert(Ev.venue("raceway").route == Ev.RACE and Ev.venue("hub").route == Ev.RACE2)
		-- Old servers' info (only `heat`) still reads as the raceway's.
		assert(Ev.heatOf({ heat = { open = true } }, "raceway").open == true)
		assert(Ev.heatOf({ heat = { open = true } }, "hub") == nil)
	end)

	test("hubcircuit: Warp row, arrival banner and its spot under the arch", function()
		local p = Places.get("hubcircuit")
		assert(p and p.warp and p.name == HC.NAME, "a Warp row")
		assert(Places.inside("hubcircuit", -1400, 1400), "the banner's test")
		local s = Places.spot("hubcircuit")
		assert(s and Places.inside("hubcircuit", s.x, s.z) and s.dz > 0, "arrive inside, facing in")
		assert(HC.nearest(s.x, s.z) > HC.EDGE, "not on the track")
	end)
	-- Drives the Hub Circuit from just behind the line, ticking every dt.
	local function drive(L, id, t, speed, dt, count)
		local events = {}
		local s = -40
		local function at(ss)
			local x, z = HC.at((ss % HC.LENGTH + HC.LENGTH) % HC.LENGTH)
			return x, z
		end
		local x, z = at(s)
		for _, e in Laps.tick(L, id, x, z, true, false, t) do
			table.insert(events, e)
		end
		while s < HC.LENGTH * (count or 1) + 40 do
			s += speed * dt
			t += dt
			x, z = at(s)
			for _, e in Laps.tick(L, id, x, z, true, false, t) do
				table.insert(events, e)
			end
		end
		return events, t
	end

	test("hubcircuit: free laps are timed line to line, cuts, quick laps and walking don't count", function()
		local L = Laps.laps(HC)
		local e1, t = drive(L, 1, 0, 80, 0.1, 2)
		assert(e1[1] and e1[1].op == "start", "the first crossing starts the clock")
		local got
		for _, e in e1 do
			if e.op == "lap" then
				got = e.ms
			end
		end
		assert(got, "a lap is timed")
		local want = HC.LENGTH / 80 * 1000
		assert(math.abs(got - want) < 150, `lap {got} ms vs {want}`)
		-- A short cut back over the line: no lap.
		local x, z = HC.at(HC.LENGTH - 60)
		Laps.tick(L, 1, x, z, true, false, t + 1)
		local x2, z2 = HC.at(40)
		for _, v in Laps.tick(L, 1, x2, z2, true, false, t + 2) do
			assert(v.op ~= "lap", "a cut doesn't count")
		end
		local off = Laps.tick(L, 1, x2, z2, false, false, t + 3)
		assert(off[1] and off[1].op == "off", "out of the car: off")
		-- In a race (busy): no lap timing.
		local B = Laps.laps(HC)
		local x3, z3 = HC.at(HC.LENGTH - 30)
		Laps.tick(B, 3, x3, z3, true, true, 0)
		local x4, z4 = HC.at(30)
		assert(#Laps.tick(B, 3, x4, z4, true, true, 1) == 0, "busy: nothing")
		local Q = Laps.laps(HC)
		local _, tq = drive(Q, 2, 0, HC.FASTEST * 3, 0.05)
		for _, v in drive(Q, 2, tq, HC.FASTEST * 3, 0.05) do
			assert(v.op ~= "lap", "too quick")
		end
	end)
end
