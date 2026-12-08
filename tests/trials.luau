--!nocheck
-- Tests for shared/TrialRoutes and server/Trials: time trials on the world's roads, kept in memory.

local TrialRoutes = require("../src/shared/TrialRoutes")
local Trials = require("../src/server/Trials")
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

-- Whether (x, z) lies on one of the world's roads: the grid lines between plots, or a hub spoke.
local function onRoad(x, z)
	local function line(v)
		local k = v / PITCH + 0.5
		return math.abs(k - math.floor(k + 0.5)) < 1e-6
	end
	return line(x) or line(z) or math.abs(x) < 1e-6 or math.abs(z) < 1e-6
end

-- Drives a car along route's checkpoints from its gate in small steps at `speed`, ticking every
-- 0.1 s. Returns every event.
local function drive(t, userId, id, speed, from)
	local out = {}
	local now = from
	local g = t.gates[id]
	local x, z = g.x, g.z
	local targets = t.points[id]
	for _, c in targets do
		while true do
			local dx, dz = c.x - x, c.z - z
			local d = math.sqrt(dx * dx + dz * dz)
			local step = speed * 0.1
			if d <= step then
				x, z = c.x, c.z
			else
				x, z = x + dx / d * step, z + dz / d * step
			end
			now += 0.1
			for _, e in t:tick(userId, x, z, speed, true, now) do
				table.insert(out, e)
			end
			if d <= step then
				break
			end
		end
	end
	-- One more tick just past the end.
	now += 0.1
	for _, e in t:tick(userId, x + 1, z + 1, speed, true, now) do
		table.insert(out, e)
	end
	return out, now
end

-- Stops under a gate and waits out the countdown. Returns the time after GO.
local function launch(t, userId, id, now)
	local g = t.gates[id]
	local ev = t:tick(userId, g.x, g.z, 0, true, now)
	expectEq(ev[1] and ev[1].op, "count", "countdown starts")
	now += Trials.COUNT + 0.05
	ev = t:tick(userId, g.x, g.z, 0, true, now)
	expectEq(ev[1] and ev[1].op, "go", "go")
	return now
end

return function(test)
	test("trials: every route runs along the world's roads, checkpoints close together", function()
		expect(#TrialRoutes.LIST >= 3, "three routes")
		for _, r in TrialRoutes.LIST do
			local cs = TrialRoutes.corners(r, PITCH)
			for i = 2, #cs do
				local a, b = cs[i - 1], cs[i]
				expect(a[1] == b[1] or a[2] == b[2], `{r.id}: leg {i} runs along x or z`)
				-- Both ends of the leg on the same road line.
				if a[1] == b[1] then
					expect(onRoad(a[1], 1e9) or math.abs(a[1]) < 1e-6, `{r.id}: leg {i} on a road (x = {a[1]})`)
				else
					expect(onRoad(1e9, a[2]) or math.abs(a[2]) < 1e-6, `{r.id}: leg {i} on a road (z = {a[2]})`)
				end
			end
			for _, c in cs do
				expect(math.abs(c[1]) <= 3 * PITCH / 2 and math.abs(c[2]) <= 3 * PITCH / 2, `{r.id}: inside the outer ring road`)
			end
			local pts = TrialRoutes.checkpoints(r, PITCH)
			local g = TrialRoutes.start(r, PITCH)
			local px, pz = g.x, g.z
			for _, p in pts do
				local d = math.sqrt((p.x - px) ^ 2 + (p.z - pz) ^ 2)
				expect(d <= TrialRoutes.STEP + 1e-6, `{r.id}: checkpoints at most {TrialRoutes.STEP} apart`)
				expect(d > TrialRoutes.RADIUS * 2, `{r.id}: checkpoints far enough apart`)
				px, pz = p.x, p.z
			end
			local last = pts[#pts]
			if r.loop then
				expect(math.abs(last.x - g.x) < 1e-6 and math.abs(last.z - g.z) < 1e-6, `{r.id}: a loop ends at its gate`)
			end
			local len = TrialRoutes.length(r, PITCH)
			expect(len > 3000 and len < 12000, `{r.id}: a sensible length ({len})`)
		end
		expectEq(TrialRoutes.format(62350), "1:02.35", "format")
		expectEq(TrialRoutes.format(4100), "4.10", "format short")
	end)

	test("trials: stop under a gate, count down, drive the rings, get a time", function()
		local t = Trials.new(nil, PITCH)
		local now = launch(t, 1, "halo", 100)
		local events, done = drive(t, 1, "halo", 90, now)
		local cps, fin = 0, nil
		for _, e in events do
			if e.op == "cp" then
				cps += 1
				expectEq(e.i, cps, "checkpoints in order")
			elseif e.op == "finish" then
				fin = e
			end
		end
		expectEq(cps, #t.points.halo - 1, "every checkpoint")
		expect(fin, "finished")
		local expected = TrialRoutes.length(TrialRoutes.get("halo"), PITCH) / 90 * 1000
		expect(math.abs(fin.ms - expected) < 250, `time about distance/speed ({fin.ms} vs {expected})`)
		expectEq(t:running(1), nil, "run over")
		-- Sitting at the gate after a loop doesn't start another until they've left it.
		expectEq(#t:tick(1, t.gates.halo.x, t.gates.halo.z, 0, true, done + 1), 0, "no restart in place")
		local d = t:finish(1, "Ann", "halo", fin.ms, done)
		expectEq(d.op, "done", "done")
		expect(d.pb and d.first, "first time is a best")
		expectEq(d.all[1].name, "Ann", "all-time board")
		expectEq(d.server[1].ms, fin.ms, "server board")
		expectEq(d.place, 1, "place")
	end)

	test("trials: best times keep the fastest, boards rank fastest first", function()
		local t = Trials.new(nil, PITCH)
		t:finish(1, "Ann", "comet", 90000, 0)
		local d = t:finish(1, "Ann", "comet", 95000, 0)
		expect(not d.pb, "slower is no best")
		expectEq(d.best, 90000, "best kept")
		d = t:finish(2, "Bo", "comet", 80000, 0)
		expectEq(d.all[1].name, "Bo", "Bo first")
		expectEq(d.all[2].ms, 90000, "Ann second with her best")
		d = t:finish(1, "Ann", "comet", 70000, 0)
		expect(d.pb, "faster is a best")
		expectEq(d.all[1].name, "Ann", "Ann back on top at once")
		expectEq(#d.all, 2, "one row each")
		expectEq(t:pb(1, "comet"), 70000, "pb")
	end)

	test("trials: false starts, leaving the car, warps, quitting and getting lost", function()
		local t = Trials.new(nil, PITCH)
		local g = t.gates.comet
		-- Driving past at speed starts nothing.
		expectEq(#t:tick(1, g.x, g.z, 60, true, 0), 0, "passing by")
		-- On foot starts nothing.
		expectEq(#t:tick(2, g.x, g.z, 0, false, 0), 0, "on foot")
		-- Driving off before GO: a false start.
		t:tick(1, g.x, g.z, 0, true, 1)
		local ev = t:tick(1, g.x + g.dx * 80, g.z + g.dz * 80, 40, true, 2)
		expectEq(ev[1].why, "false", "false start")
		-- Back under the gate (after leaving it) starts again.
		t:tick(1, g.x + g.dx * 200, g.z + g.dz * 200, 0, true, 3)
		local now = launch(t, 1, "comet", 4)
		ev = t:tick(1, g.x, g.z, 0, false, now + 0.1)
		expectEq(ev[1].why, "car", "left the car")
		t:tick(1, g.x + g.dx * 200, g.z + g.dz * 200, 0, true, now + 1)
		now = launch(t, 1, "comet", now + 2)
		ev = t:tick(1, g.x + 2000, g.z, 50, true, now + 0.1)
		expectEq(ev[1].why, "warp", "warped")
		t:tick(1, g.x + g.dx * 200, g.z + g.dz * 200, 0, true, now + 1)
		now = launch(t, 1, "comet", now + 2)
		ev = t:quit(1)
		expectEq(ev[1].why, "quit", "quit")
		t:tick(1, g.x + g.dx * 200, g.z + g.dz * 200, 0, true, now + 1)
		now = launch(t, 1, "comet", now + 2)
		ev = t:tick(1, g.x, g.z, 0, true, now + Trials.LOST + 1)
		expectEq(ev[1].why, "lost", "lost")
	end)

	test("trials: an impossible time doesn't count", function()
		local t = Trials.new(nil, PITCH)
		local now = launch(t, 1, "switchback", 0)
		-- Far faster than any car (the rings ticked off a few studs at a time, never a warp).
		local events = drive(t, 1, "switchback", 3500, now)
		local last = events[#events]
		expectEq(last.op, "cancel", "called off")
		expectEq(last.why, "warp", "as a warp")
	end)
end
