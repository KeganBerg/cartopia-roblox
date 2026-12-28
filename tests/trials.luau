--!nocheck
-- Tests for shared/TrialRoutes and server/Trials: the time trial, a half-mile street race down
-- Park Street in Velora (shared/Metro.RACE), kept in memory.

local TrialRoutes = require("../src/shared/TrialRoutes")
local Trials = require("../src/server/Trials")
local Metro = require("../src/shared/Metro")
local World = require("../src/server/World")

local function expectEq(a, b, what)
	if a ~= b then
		error(`{what}: expected {tostring(b)}, got {tostring(a)}`, 2)
	end
end

local function expect(c, what)
	if not c then
		error(what, 2)
	end
end

local PITCH = World.PITCH
local ROUTE = TrialRoutes.LIST[1]
local ID = ROUTE.id

-- A point `back` studs behind the start arch (inside the start box for 0..BOX_BACK), `side`
-- studs right of the street's middle.
local function behind(t, back, side)
	local g = t.gates[ID]
	return g.x - g.dx * back - g.dz * (side or 0), g.z - g.dz * back + g.dx * (side or 0)
end

local function car(id, x, z, speed, driving)
	return { id = id, name = `P{id}`, x = x, z = z, speed = speed or 0, driving = driving ~= false }
end

-- One step; returns the events by player.
local function step(t, cars, now)
	return t:step(cars, now)
end

local function ops(list)
	local out = {}
	for _, e in list or {} do
		table.insert(out, e.op)
	end
	return table.concat(out, ",")
end

-- Two (or more) drivers stop in the box and wait out the countdown. Returns the time after GO.
local function launch(t, ids, now)
	local cars = {}
	for k, id in ids do
		local x, z = behind(t, 20 + 10 * k, if k % 2 == 0 then 8 else -8)
		table.insert(cars, car(id, x, z))
	end
	local ev = step(t, cars, now)
	for _, id in ids do
		expect(string.find(ops(ev[id]), "count"), `{id} counts down ({ops(ev[id])})`)
	end
	now += Trials.COUNT + 0.05
	ev = step(t, cars, now)
	for _, id in ids do
		expectEq(ops(ev[id]), "go", `{id} goes`)
	end
	return now, cars
end

-- Drives every car along the checkpoints at its own speed (studs a second), ticking every 0.1 s,
-- until all are past the finish. Returns every event by player, and the time.
local function race(t, cars, speeds, now)
	local out = {}
	local targets = t.points[ID]
	local nextOf = {}
	for _, c in cars do
		nextOf[c.id] = 1
		out[c.id] = {}
	end
	for _ = 1, 20000 do
		now += 0.1
		local moving = false
		for _, c in cars do
			local k = nextOf[c.id]
			local goal = targets[math.min(k, #targets)]
			local gx, gz = goal.x + (if k > #targets then goal.dx * 40 else 0), goal.z + (if k > #targets then goal.dz * 40 else 0)
			local dx, dz = gx - c.x, gz - c.z
			local d = math.sqrt(dx * dx + dz * dz)
			local s = speeds[c.id] * 0.1
			if d <= s then
				c.x, c.z = gx, gz
				nextOf[c.id] = k + 1
			else
				c.x, c.z = c.x + dx / d * s, c.z + dz / d * s
			end
			c.speed = speeds[c.id]
			if nextOf[c.id] <= #targets + 1 then
				moving = true
			end
		end
		for id, list in step(t, cars, now) do
			for _, e in list do
				table.insert(out[id], e)
			end
		end
		if not moving then
			break
		end
	end
	return out, now
end

local function find(list, op)
	for _, e in list do
		if e.op == op then
			return e
		end
	end
	return nil
end

return function(test)
	test("trials: the race runs half a mile down Park Street, by the city's tallest towers", function()
		expectEq(#TrialRoutes.LIST, 1, "one route: the street race")
		local R = Metro.RACE
		local cs = TrialRoutes.corners(ROUTE)
		expectEq(#cs, 2, "a straight dash")
		-- Half a mile, at the game's own 4,000 studs to the mile.
		expect(math.abs(TrialRoutes.length(ROUTE) - 4000 * ROUTE.miles) < 1e-6, "half a mile")
		expectEq(ROUTE.miles, 0.5, "0.5 miles")
		for _, c in cs do
			local u, v = Metro.toCity(c[1], c[2])
			expect(math.abs(v - R.v) < 1e-6, "on Park Street's middle line")
			expect(u > R.u0 + 60 and u < R.u1 - 60, "inside the wide stretch, clear of its end crossings")
			for _, l in Metro.U_LINES do
				expect(math.abs(u - l) > 60, `arch clear of the crossing at u = {l}`)
			end
		end
		expectEq(Metro.STREETS[R.j], "PARK ST", "Park Street")
		-- The start box stops short of the crossing behind it.
		local u0 = Metro.toCity(cs[1][1], cs[1][2])
		local crossBehind = -math.huge
		for _, l in Metro.U_LINES do
			if l < u0 then
				crossBehind = math.max(crossBehind, l)
			end
		end
		expect(u0 - TrialRoutes.BOX_BACK > crossBehind + Metro.KERB + 30, "box clear of the crossing behind it")
		-- The street runs past the tallest building in the city.
		local tallest, tallestJ = 0, 0
		for _, b in Metro.blocks() do
			for _, l in b.lots do
				if l.h > tallest then
					tallest, tallestJ = l.h, b.j
				end
			end
		end
		expect(tallestJ == R.j - 1 or tallestJ == R.j, `the tallest tower (block row {tallestJ}) is on Park Street`)
		-- Checkpoints close together, the last the finish arch.
		local g = TrialRoutes.start(ROUTE)
		local pts = TrialRoutes.checkpoints(ROUTE)
		local px, pz = g.x, g.z
		for _, p in pts do
			local d = math.sqrt((p.x - px) ^ 2 + (p.z - pz) ^ 2)
			expect(d <= TrialRoutes.STEP + 1e-6 and d > TrialRoutes.RADIUS * 2, "checkpoints spaced")
			px, pz = p.x, p.z
		end
		expect(math.abs(pts[#pts].x - cs[2][1]) < 1e-6 and math.abs(pts[#pts].z - cs[2][2]) < 1e-6, "finish at the finish arch")
		-- The box: behind the arch, kerb to kerb.
		local t = Trials.new(nil, PITCH)
		local x, z = behind(t, 30, 0)
		expect(TrialRoutes.inBox(ROUTE, x, z), "middle of the box")
		x, z = behind(t, 30, R.half - 3)
		expect(TrialRoutes.inBox(ROUTE, x, z), "by the kerb")
		x, z = behind(t, 30, R.half + 2)
		expect(not TrialRoutes.inBox(ROUTE, x, z), "on the sidewalk")
		x, z = behind(t, -20, 0)
		expect(not TrialRoutes.inBox(ROUTE, x, z), "past the arch")
		x, z = behind(t, TrialRoutes.BOX_BACK + 10, 0)
		expect(not TrialRoutes.inBox(ROUTE, x, z), "behind the box")
		expectEq(t.points[ID][1].y, Metro.Y, "rings on the street's top")
		expectEq(TrialRoutes.format(62350), "1:02.35", "format")
		expectEq(TrialRoutes.format(4100), "4.10", "format short")
	end)

	test("trials: one driver waits; a second starts the countdown; places by who finishes first", function()
		local t = Trials.new(nil, PITCH)
		local x, z = behind(t, 30, -8)
		local ev = step(t, { car(1, x, z) }, 10)
		expectEq(ops(ev[1]), "wait", "alone: waits")
		expectEq(ev[1][1].have, 1, "1 in the box")
		expectEq(ev[1][1].need, 2, "needs 2")
		expectEq(t:running(1), nil, "not racing yet")
		-- Still alone a while later: no countdown yet, nothing new to say.
		ev = step(t, { car(1, x, z) }, 10 + ROUTE.solo - 3)
		expectEq(ev[1], nil, "no repeat")
		-- Driving past the box at speed, or on foot in it, doesn't count.
		local x2, z2 = behind(t, 40, 8)
		ev = step(t, { car(1, x, z), car(2, x2, z2, 60) }, 22.5)
		expectEq(ev[2], nil, "passing by")
		ev = step(t, { car(1, x, z), car(2, x2, z2, 0, false) }, 23)
		expectEq(ev[2], nil, "on foot")
		-- A second driver stops in the box: both count down.
		local now, cars = launch(t, { 1, 2 }, 24)
		expectEq(t:running(1), ID, "racing")
		local events, done = race(t, cars, { [1] = 100, [2] = 90 }, now)
		local f1, f2 = find(events[1], "finish"), find(events[2], "finish")
		expect(f1 and f2, "both finish")
		expectEq(f1.place, 1, "faster car first")
		expectEq(f2.place, 2, "second")
		expectEq(f1.of, 2, "of two")
		-- (From 30 studs back in the box.)
		local expected = (TrialRoutes.length(ROUTE) + 30) / 100 * 1000
		expect(math.abs(f1.ms - expected) < 250, `time about distance/speed ({f1.ms} vs {expected})`)
		local cps = 0
		for _, e in events[1] do
			if e.op == "cp" then
				cps += 1
				expectEq(e.i, cps, "checkpoints in order")
			end
		end
		expectEq(cps, #t.points[ID] - 1, "every checkpoint")
		expectEq(#f2.rows, 2, "the race's finishers so far")
		expect(f2.rows[2].me and f2.rows[1].name == "P1", "rows")
		expectEq(t:running(1), nil, "race over")
		expectEq(#t.heats, 0, "heat cleared")
		-- The done card: the race's place, the all-time board.
		local d = Trials.raceDone(t:finish(1, "P1", ID, f1.ms, done), f1)
		expect(d.race and d.allTime, "a race, all-time board")
		expectEq(d.place, 1, "race place")
		expectEq(d.allPlace, 1, "all-time place")
		expect(d.pb and d.first, "first time is a best")
		expectEq(d.all[1].name, "P1", "all-time board")
	end)

	test("trials: a driver alone in the box races the clock after a wait", function()
		local t = Trials.new(nil, PITCH)
		local x, z = behind(t, 30, -8)
		local ev = step(t, { car(1, x, z) }, 10)
		expectEq(ev[1][1].soloAt, 10 + ROUTE.solo, "told when")
		-- Driving off starts the wait over.
		local gx, gz = behind(t, 200, -8)
		expectEq(ops(step(t, { car(1, gx, gz, 40) }, 20)[1]), "unwait", "drove off")
		expectEq(step(t, { car(1, x, z) }, 24)[1][1].soloAt, 24 + ROUTE.solo, "the wait starts over")
		expectEq(step(t, { car(1, x, z) }, 24 + ROUTE.solo - 0.1)[1], nil, "not yet")
		local now, cars = launch(t, { 1 }, 24 + ROUTE.solo)
		local events = race(t, cars, { [1] = 100 }, now)
		local f = find(events[1], "finish")
		expect(f and f.place == 1 and f.of == 1, "finishes, alone in it")
		-- Still in reach of a second driver before GO: a race of two.
		t = Trials.new(nil, PITCH)
		step(t, { car(1, x, z) }, 0)
		expect(find(step(t, { car(1, x, z) }, ROUTE.solo)[1], "count"), "counting down alone")
		local x2, z2 = behind(t, 50, 8)
		ev = step(t, { car(1, x, z), car(2, x2, z2) }, ROUTE.solo + 1)
		expectEq(find(ev[2], "count").of, 2, "a second driver joins")
		-- ...who drives off again before GO: the first races on, alone in it.
		local x3, z3 = behind(t, -60, 8)
		step(t, { car(1, x, z), car(2, x3, z3, 40) }, ROUTE.solo + 2)
		expectEq(t:running(1), ID, "the countdown goes on")
		expectEq(t.heats[1].of, 1, "a race of one")
	end)

	test("trials: up to four race; others wait for the next; joining before GO", function()
		local t = Trials.new(nil, PITCH)
		local cars = {}
		for id = 1, 2 do
			local x, z = behind(t, 12 + 11 * id, if id % 2 == 0 then 8 else -8)
			table.insert(cars, car(id, x, z))
		end
		local ev = step(t, cars, 0)
		expect(find(ev[1], "count") and find(ev[2], "count"), "two start it")
		local goAt = find(ev[1], "count").goAt
		-- Three more stop in the box a second later: two join (four in all), one waits.
		for id = 3, 5 do
			local x, z = behind(t, 12 + 11 * id, if id % 2 == 0 then 8 else -8)
			table.insert(cars, car(id, x, z))
		end
		ev = step(t, cars, 1)
		expectEq(find(ev[3], "count").goAt, goAt, "3 joins the same countdown")
		expect(find(ev[4], "count"), "4 joins")
		expectEq(ops(ev[5]), "wait", "5 waits for the next race")
		expectEq(find(ev[4], "count").of, 4, "four racing")
		-- Too late to join: within a second of GO.
		local t2 = Trials.new(nil, PITCH)
		local a, b = behind(t2, 30, -8)
		local c, d = behind(t2, 50, 8)
		step(t2, { car(1, a, b), car(2, c, d) }, 0)
		local e, f = behind(t2, 40, 0)
		ev = step(t2, { car(1, a, b), car(2, c, d), car(3, e, f) }, Trials.COUNT - 0.5)
		expectEq(ops(ev[3]), "wait", "too late: waits")
	end)

	test("trials: a false start, and the other driver goes back to waiting", function()
		local t = Trials.new(nil, PITCH)
		local a, b = behind(t, 30, -8)
		local c, d = behind(t, 50, 8)
		step(t, { car(1, a, b), car(2, c, d) }, 0)
		-- 2 drives off through the arch before GO.
		local gx, gz = behind(t, -60, 8)
		local ev = step(t, { car(1, a, b), car(2, gx, gz, 40) }, 1)
		expectEq(ev[2][1].why, "false", "false start")
		expectEq(ev[1][1].why, "few", "countdown off")
		expectEq(ev[1][2].op, "wait", "1 waits again")
		-- 2 can't start again until it's left the box: back in it now, it's let in (it left).
		ev = step(t, { car(1, a, b), car(2, c, d) }, 2)
		expect(find(ev[1], "count") and find(ev[2], "count"), "a new countdown")
	end)

	test("trials: leaving the car, warps, quitting and getting lost", function()
		for _, case in { "car", "warp", "quit", "lost" } do
			local t = Trials.new(nil, PITCH)
			local now, cars = launch(t, { 1, 2 }, 0)
			local ev
			if case == "car" then
				cars[1].driving = false
				ev = step(t, cars, now + 0.1)
			elseif case == "warp" then
				cars[1].x += 2000
				ev = step(t, cars, now + 0.1)
			elseif case == "quit" then
				ev = { [1] = t:quit(1) }
			else
				ev = step(t, cars, now + Trials.LOST + 1)
			end
			expectEq(ev[1][1].why, case, case)
			expectEq(t:running(1), nil, `{case}: out`)
			if case ~= "lost" then
				expectEq(t:running(2), ID, `{case}: the other races on`)
			end
		end
	end)

	test("trials: an impossible time doesn't count", function()
		local t = Trials.new(nil, PITCH)
		local now, cars = launch(t, { 1, 2 }, 0)
		-- Far faster than any car (the rings ticked off a few studs at a time, never a warp).
		local events = race(t, cars, { [1] = 3500, [2] = 3500 }, now)
		local last = events[1][#events[1]]
		expectEq(last.op, "cancel", "called off")
		expectEq(last.why, "warp", "as a warp")
	end)

	test("trials: best times keep the fastest, boards rank fastest first", function()
		local t = Trials.new(nil, PITCH)
		t:finish(1, "Ann", ID, 90000, 0)
		local d = t:finish(1, "Ann", ID, 95000, 0)
		expect(not d.pb, "slower is no best")
		expectEq(d.best, 90000, "best kept")
		d = t:finish(2, "Bo", ID, 80000, 0)
		expectEq(d.all[1].name, "Bo", "Bo first")
		expectEq(d.all[2].ms, 90000, "Ann second with her best")
		d = t:finish(1, "Ann", ID, 70000, 0)
		expect(d.pb, "faster is a best")
		expectEq(d.all[1].name, "Ann", "Ann back on top at once")
		expectEq(#d.all, 2, "one row each")
		expectEq(t:pb(1, ID), 70000, "pb")
	end)
end
