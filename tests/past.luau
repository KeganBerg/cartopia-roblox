--!nocheck
-- Velora in 1955: its evening (shared/Past), who and what moves in it (shared/PastLife), the road in
-- (shared/Route55) and the trip there and back (shared/PastTrip, server/Past).
return function(test)
	local Past = require("../src/shared/Past")
	local Life = require("../src/shared/PastLife")
	local Town = require("../src/shared/PastTown")
	local Places = require("../src/shared/PastPlaces")
	local Kit = require("../src/shared/PastKit")
	local Route55 = require("../src/shared/Route55")
	local Trip = require("../src/shared/PastTrip")
	local Metro = require("../src/shared/Metro")
	local Server = require("../src/server/Past")

	test("past: the evening runs from seven to midnight and starts over, the same for everyone", function()
		assert(Past.clock(0) == "7:00 PM", Past.clock(0))
		assert(Past.clock(Past.LOOP / 2) == "9:30 PM", Past.clock(Past.LOOP / 2))
		assert(Past.clock(Past.LOOP) == "7:00 PM")
		local last = 0
		for t = 0, Past.LOOP - 1, 5 do
			local p = Past.phase(t)
			assert(p > last and p > 0.2 and p <= 0.5, `the sky only gets later: {p}`)
			last = p
		end
	end)

	test("past: it's shut, so nothing of it shows in today's world", function()
		if Past.OPEN then
			return
		end
		assert(#Route55.spots() == 0 and Route55.carve(3970, 11000, 200) == 200)
	end)

	test("past: the canyon's slopes run all the way back into the hills, never cut short in a sheer step", function()
		-- (Hills far higher than any there. The bend's outer side: nothing of the road is nearer.)
		local function outer(s, off)
			local u, v, tu, tv = Route55.point(s)
			return Route55.carve(u - tv * off, v + tu * off, 600)
		end
		for s = 100, Route55.LENGTH, 20 do
			assert(outer(s, 180) < 600, `cut short at {s}`)
			assert(outer(s, 196) == 600, `the hills are whole again at {s}`)
		end
		local u, v = Route55.point(Route55.LENGTH)
		assert(Route55.carve(u, v - 180, 600) < 600 and Route55.carve(u, v - 196, 600) == 600)
	end)

	-- ---- The streets ---------------------------------------------------------------------------

	local HL, HW = 8.2, 3.6
	local function hit(p, q)
		local da, db = q[1] - p[1], q[2] - p[2]
		if da * da + db * db > 330 then
			return false
		end
		for _, y in { p[3], q[3] } do
			for k = 0, 1 do
				local ax, az = math.sin(y + k * math.pi / 2), math.cos(y + k * math.pi / 2)
				local function reach(o)
					local fx, fz = math.sin(o[3]), math.cos(o[3])
					return HL * math.abs(fx * ax + fz * az) + HW * math.abs(fz * ax - fx * az)
				end
				if math.abs(da * ax + db * az) > reach(p) + reach(q) then
					return false
				end
			end
		end
		return true
	end

	test("past: no two cars ever meet, all evening long", function()
		for i = 0, 239 do
			local t = i / 240 * Past.LOOP / Life.LAPS
			local at = {}
			for k, c in Life.CARS do
				local a, b, yaw = Life.carAt(c, t)
				at[k] = { a, b, yaw }
				for j = 1, k - 1 do
					assert(not hit(at[j], at[k]), `cars {j} and {k} touch at {math.floor(a)}, {math.floor(b)}`)
				end
			end
		end
	end)

	test("past: cars drive smoothly, never faster than a town's traffic, back where they began", function()
		for k, c in Life.CARS do
			local a0, b0 = Life.carAt(c, 0)
			for i = 1, 300 do
				local a, b = Life.carAt(c, i * 0.25)
				local d = math.sqrt((a - a0) ^ 2 + (b - b0) ^ 2)
				assert(d < 40 * 0.25, `car {k} jumps {d}`)
				a0, b0 = a, b
			end
			local a, b = Life.carAt(c, Past.LOOP - 0.001)
			local a1, b1 = Life.carAt(c, Past.LOOP)
			assert(math.abs(a - a1) < 1 and math.abs(b - b1) < 1, `car {k} is where it began when the evening starts over`)
		end
	end)

	-- Everything solid enough to bump into, by where it stands.
	local grid = {}
	for _, s in Town.spots() do
		if s.kind ~= "ground" then
			local cy, sy = math.cos(s.yaw), math.sin(s.yaw)
			for _, p in s.make() do
				if not p.wire and (p.w or p.tree) then
					local a = s.x - Past.X + p.u * cy + p.v * sy
					local b = s.z - Past.Z - p.u * sy + p.v * cy
					local base = s.y - Past.Y - 0.6
					local lo, hi = base + (p.y or 0) - (p.h or 1) / 2, base + (p.y or 0) + (p.h or 1) / 2
					local w, d = p.w, p.d
					if p.tree then
						lo, hi, w, d = 0, 20, 2, 2
					end
					if hi > 1.3 and lo < 5.5 and w < 60 and d < 60 and not p.t then
						local q = { a, b, s.yaw + (p.ry or 0), w / 2, d / 2, p.n, s.kind }
						local key = `{math.floor(a / 10)}:{math.floor(b / 10)}`
						grid[key] = grid[key] or {}
						table.insert(grid[key], q)
					end
				end
			end
		end
	end
	local function blocked(a, b, r)
		for i = -3, 3 do
			for j = -3, 3 do
				for _, q in grid[`{math.floor(a / 10) + i}:{math.floor(b / 10) + j}`] or {} do
					local da, db = a - q[1], b - q[2]
					local c, s = math.cos(q[3]), math.sin(q[3])
					if math.abs(da * c - db * s) < q[4] + r and math.abs(da * s + db * c) < q[5] + r then
						return q
					end
				end
			end
		end
		return nil
	end

	test("past: the streets are clear for its cars, and nothing's parked in the way of them", function()
		for i = 1, 5 do
			local w = Life.way(i)
			for k = 1, w.n do
				for _, o in { -2, 0, 2 } do
					local a, b = w.a[k] + math.cos(w.yaw[k]) * o, w.b[k] - math.sin(w.yaw[k]) * o
					local q = blocked(a, b, 1)
					assert(not q, `way {i} runs into {q and q[6]} at {math.floor(a)}, {math.floor(b)}`)
				end
				for _, p in Life.parked() do
					assert(not hit({ w.a[k], w.b[k], w.yaw[k] }, { p.a, p.b, p.yaw }), `way {i} clips the car parked at {math.floor(p.a)}, {math.floor(p.b)}`)
				end
			end
		end
	end)

	test("past: the way after the truck, the race and its way in are clear, with room to steer wide", function()
		local Run = require("../src/shared/PastRun")
		local found, list = {}, {}
		for name, w in { trail = Run.TRAIL, race = Run.RACE, leadIn = Run.LEAD_IN } do
			for s = 0, w.length, 2 do
				local a, b, yaw = Run.point(w, s)
				for o = -4, 4, 2 do
					local q = blocked(a + math.cos(yaw) * o, b - math.sin(yaw) * o, 1.5)
					if q and not found[`{name}{q[1]}{q[2]}`] then
						found[`{name}{q[1]}{q[2]}`] = true
						table.insert(list, `{name} at {math.floor(s)}: {q[6]} ({q[7]}) at {math.floor(q[1])}, {math.floor(q[2])}, {o} off its middle`)
					end
				end
			end
		end
		assert(#list == 0, table.concat(list, "\n"))
	end)

	test("past: every parked car has its own room, on the ground", function()
		local list = Life.parked()
		for i, p in list do
			for _, o in { -5.5, 0, 5.5 } do
				local q = blocked(p.a + math.sin(p.yaw) * o, p.b + math.cos(p.yaw) * o, 2.6)
				assert(not q, `car {i} is parked in {q and q[6]} ({q and q[7]}) at {math.floor(p.a)}, {math.floor(p.b)}`)
			end
			for j = 1, i - 1 do
				assert(not hit({ p.a, p.b, p.yaw }, { list[j].a, list[j].b, list[j].yaw }), `cars {j} and {i} are parked in each other`)
			end
		end
	end)

	test("past: everyone out walking has a clear way, and nobody walks into anybody", function()
		for i, w in Life.WALKERS do
			for t = 0, Past.LOOP / w.laps, 0.5 do
				local a, b = Life.walkerAt(w, t)
				local q = blocked(a, b, 0.45)
				assert(not q, `walker {i} walks into {q and q[6]} ({q and q[7]}) at {math.floor(a)}, {math.floor(b)}`)
			end
		end
		for t = 0, Past.LOOP / 4, 3 do
			local at = {}
			for i, w in Life.WALKERS do
				local a, b = Life.walkerAt(w, t)
				for j, o in at do
					assert((a - o[1]) ^ 2 + (b - o[2]) ^ 2 > 1.4 ^ 2, `walkers {i} and {j} meet`)
				end
				at[i] = { a, b }
			end
		end
	end)

	test("past: the ones standing about have room, hours and something to do", function()
		for i, s in Life.STANDERS do
			if not s.seat then
				local q = blocked(s.a, s.b, 0.5)
				assert(not q, `stander {i} is stood in {q and q[6]}`)
			end
			assert(Life.present(s, if s.from then s.from + 0.1 else 19.5) == 1, `stander {i} comes`)
			if s.to then
				assert(Life.present(s, s.to + 0.01) == 0, `stander {i} goes`)
			end
		end
	end)

	test("past: the crowd for the drive home stands along the kerbs, off the road and in nobody's way", function()
		local phone = 0
		for i, s in Life.CROWD do
			local q = blocked(s.a, s.b, 0.5)
			assert(not q, `crowd {i} is stood in {q and q[6]} at {math.floor(s.a)}, {s.b}`)
			assert(math.abs(s.b) > Town.MAIN + 1.2 and s.a > 90 and s.a < Town.RA, `crowd {i} is off the kerb`)
			phone += if s.phone then 1 else 0
			for j = 1, i - 1 do
				local o = Life.CROWD[j]
				assert((o.a - s.a) ^ 2 + (o.b - s.b) ^ 2 > 2 ^ 2, `crowd {j} and {i}`)
			end
		end
		assert(#Life.CROWD >= 40 and phone >= 10 and phone <= 20, `{#Life.CROWD} of them, {phone} on a phone`)
	end)

	-- ---- The trip ------------------------------------------------------------------------------

	test("past: you step out clear of everything, by the cars you can borrow", function()
		assert(not blocked(Trip.ARRIVE.a, Trip.ARRIVE.b, 2), "room to stand")
		for _, l in Trip.LOANS do
			for _, o in { -5, 0, 5 } do
				local q = blocked(l.a + math.sin(l.yaw) * o, l.b + math.cos(l.yaw) * o, 2.6)
				assert(not q, `{l.name} is parked in {q and q[6]}`)
			end
			local a, b = Trip.start(l)
			assert(math.abs(b) < Town.MAIN and not blocked(a, b, 3), `{l.name} is set down on the road`)
			assert(math.abs(l.a - Trip.ARRIVE.a) < 90, "they're close by")
			assert(Trip.loan(l.id) == l)
		end
		assert(Trip.atGate(Trip.GATE.a + 10, 0) and not Trip.atGate(0, 0) and not Trip.atGate(Trip.GATE.a + 10, 60))
		assert(Places.GATE.a > Trip.GATE.a - 1 and Places.GATE.a < Past.EAST)
	end)

	test("past: the ring's rim closes and its arms stay inside it", function()
		local still, turning = Kit.ring()
		for _, p in still do
			assert(math.sqrt(p.u ^ 2 + p.y ^ 2) <= Kit.RING + 0.01)
		end
		for _, p in turning do
			assert(math.sqrt(p.u ^ 2 + p.y ^ 2) + p.w / 2 < Kit.RING, "an arm pokes through the rim")
		end
	end)

	-- Drives the straight at `v` studs a second and asks to go through at the end of it.
	local function run(server, id, v, from)
		local wasOpen = Past.OPEN
		Past.OPEN = true -- (as it'll be once the secret's ready)
		local t = 100
		local s = from or Route55.STRAIGHT
		while s < Route55.LINE + 10 do
			local u, w = Route55.point(s)
			local x, z = Metro.toWorld(u, w)
			server:watch(id, x, z, true, t)
			t += 1 / 30
			s += v / 30
		end
		Past.OPEN = wasOpen
		return server:act(id, "go", "", 0, 0, t), t
	end

	test("past: 155 opens the wall, and only for someone who really drove it", function()
		local server = Server.new()
		local need = Route55.NEED / Route55.MPH
		assert(run(server, 1, need + 1) == "ok", "a run at 155")
		assert(run(server, 2, need * 0.7) == "no", "a run at 108")
		assert(server:act(3, "go", "", 0, 0, 10) == "no", "never on the road")
		assert(run(server, 4, 4000, Route55.LINE - 500) == "no", "a jump down the road")
		assert(server:act(3, "in", "", 0, 0, 10) == "no", "and no way in without it")
		local yes, mph = Route55.passed(Route55.LINE - 1, Route55.LINE + 1, need)
		assert(yes == true and mph == 155)
		assert(Route55.passed(Route55.LINE - 1, Route55.LINE + 1, need - 2) == false)
		assert(Route55.passed(Route55.LINE - 9, Route55.LINE - 1, need) == nil)
		assert(string.find(Trip.short(152), "So close") and string.find(Trip.short(130), "130 MPH") and string.find(Trip.short(60), "155"))
	end)

	test("past: there, borrow a car close by, home again only by the road out", function()
		local server = Server.new()
		local _, t = run(server, 1, 110)
		assert(server:act(1, "borrow", "past1", 0, 0, t) == nil, "not in 1955 yet")
		assert(server:act(1, "in", "", 0, 0, t + 1) == "ok")
		assert(server:act(1, "in", "", 0, 0, t + 1) == "no", "once per run")
		assert(server:act(1, "go", "", 0, 0, t + 1) == nil, "already there")
		local l = Trip.LOANS[1]
		local x, z = Past.toWorld(l.a, l.b + 5)
		assert(server:act(1, "borrow", l.id, x, z, t + 2) == "ok")
		assert(server:act(1, "borrow", l.id, x, z, t + 3) == nil, "not two at once")
		assert(server:act(1, "borrow", "nope", x, z, t + 9) == nil)
		assert(server:act(1, "borrow", l.id, Past.toWorld(0, 0), Past.Z, t + 9) == "far")
		assert(server:act(1, "back", "", x, z, t + 9) == "far")
		local gx, gz = Past.toWorld(Trip.GATE.a + 10, 0)
		assert(server:act(1, "back", "", gx, gz, t + 9) == "ok")
		assert(server:act(1, "back", "", gx, gz, t + 9) == nil, "gone home")
		-- Down Main Street flat out it's a fast one (server/PastCase: the end of the mystery).
		for _, pace in { 80, 108 } do
			local _, t2 = run(server, 1, 110)
			assert(server:act(1, "in", "", 0, 0, t2 + 1) == "ok")
			for k = 0, 60 do
				server:watch(1, Past.toWorld(300, 5) + pace * k / 10, Past.Z + 5, true, t2 + 2 + k / 10)
			end
			assert(server:act(1, "back", "", gx, gz, t2 + 9) == if pace > 100 then "fast" else "ok")
		end
	end)

	test("past: warping off counts as leaving, a slow landing doesn't", function()
		local server = Server.new()
		local _, t = run(server, 1, 110)
		server:act(1, "in", "", 0, 0, t)
		assert(not server:gone(1, 0, 0, t + 1) and not server:gone(1, 0, 0, t + 3))
		local x, z = Past.toWorld(0, 0)
		assert(not server:gone(1, x, z, t + 4), "landed")
		assert(not server:gone(1, 0, 0, t + 20) and server:gone(1, 0, 0, t + 25), "warped away")
		server:forget(1)
		assert(not server:gone(1, 0, 0, t + 40))
	end)

	test("past: every car lent in 1955, the Tomorrow too, has the paint and speed it's built with", function()
		local all = { Trip.TOMORROW :: any }
		for _, l in Trip.LOANS do
			table.insert(all, l)
		end
		for _, l in all do
			assert(type(l.color) == "string" and #l.color == 7, `{l.name}: no color`)
			assert(l.pi > 0 and l.model ~= "", l.name)
		end
	end)
end
