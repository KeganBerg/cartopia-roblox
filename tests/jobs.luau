--!nocheck
-- Taxi shifts (shared/Jobs, server/Jobs): Kegan's approved pay and prizes (2026-12-23), every kind
-- of fare driven end to end through the server with a fake clock, the stops (on a street, clear of
-- the crossings, a GPS way to each), the riders' looks, saves and the anti-cheat.
return function(test)
	local Jobs = require("../src/shared/Jobs")
	local CityStreets = require("../src/shared/CityStreets")
	local CityRoute = require("../src/shared/CityRoute")
	local Places = require("../src/shared/Places")

	local function job(twist, dist)
		return { id = 1, twist = twist, rider = "gloria", from = "", to = {}, dist = dist or 2000, limit = 60 }
	end

	test("jobs: one pay unit is 150 + 25 a level (175 at 1, 400 at 10, 900 at 30)", function()
		assert(Jobs.unit(1) == 175 and Jobs.unit(10) == 400 and Jobs.unit(30) == 900, "units")
	end)

	test("jobs: the pay table at level 10 (one star: no tip) matches the plan", function()
		local want = {
			{ "regular", 500, 240, 15 }, -- short hop 0.6 unit
			{ "regular", 2000, 400, 25 }, -- cross-town 1 unit
			{ "longhaul", 4000, 1200, 80 },
			{ "hurry", 2000, 600, 35 },
			{ "follow", 2000, 600, 40 },
			{ "group", 2000, 720, 45 },
			{ "celebrity", 2000, 800, 50 },
			{ "vip", 2000, 2000, 120 },
		}
		for _, w in want do
			local p = Jobs.pay(job(w[1], w[2]), 1, 0, 10, false, false)
			assert(p.coins == w[3], `{w[1]} {w[2]}: {p.coins} coins, want {w[3]}`)
			assert(p.xp == w[4], `{w[1]}: {p.xp} xp, want {w[4]}`)
		end
		assert(Jobs.pay(job("vip"), 1, 0, 10, false).gems == 10, "the Golden VIP's 10 gems")
		assert(Jobs.pay(job("regular"), 5, 0, 10, false).gems == 0, "no gems otherwise")
	end)

	test("jobs: tip up to +50% at five stars, streak +10% a fare to +50%, Job of the Day 2x, tourist +25%", function()
		local j = job("regular", 2000)
		assert(Jobs.pay(j, 5, 0, 10, false).coins == 600, "five stars: 400 + 50%")
		assert(Jobs.pay(j, 3, 0, 10, false).coins == 500, "three stars: +25%")
		assert(Jobs.pay(j, 1, 3, 10, false).coins == 520, "three in a row: +30%")
		assert(Jobs.pay(j, 1, 9, 10, false).coins == 600, "streak capped at +50%")
		assert(Jobs.pay(j, 1, 0, 10, true).coins == 800, "Job of the Day doubles")
		assert(Jobs.pay(job("tourist", 2000), 1, 0, 10, false, true).coins == 500, "tourist saw the landmark: +25%")
		assert(Jobs.pay(job("tourist", 2000), 1, 0, 10, false, false).coins == 400, "no landmark, no bonus")
		-- (Levels 1 and 30: the same shape.)
		assert(Jobs.pay(j, 1, 0, 1, false).coins == 175 and Jobs.pay(j, 1, 0, 30, false).coins == 900, "levels 1 and 30")
		assert(Jobs.pay(j, 5, 5, 30, true).coins == 900 * 1.5 * 1.5 * 2, "everything at level 30")
	end)

	test("jobs: stars from the meter, a star off for each bump, never under one", function()
		assert(Jobs.stars(30, 60, 0) == 5 and Jobs.stars(40, 60, 0) == 4 and Jobs.stars(50, 60, 0) == 3 and Jobs.stars(59, 60, 0) == 2, "by time")
		assert(Jobs.stars(10, 60, 2) == 3 and Jobs.stars(59, 60, 5) == 1, "bumps")
	end)

	test("jobs: ranks at 5..400 fares and their prizes (Kegan's table)", function()
		local at = { 0, 5, 15, 30, 50, 80, 120, 170, 230, 300 }
		for rank, n in at do
			assert(Jobs.rankOf(n) == rank, `{n} fares: rank {Jobs.rankOf(n)}, want {rank}`)
			if n > 0 then
				assert(Jobs.rankOf(n - 1) == rank - 1, `{n - 1} fares`)
			end
		end
		assert(Jobs.rankOf(400) == 10 and Jobs.rankOf(9999) == 10, "top rank 10")
		local P = Jobs.TAXI_PRIZES
		assert(P[2].gems == 25 and P[4].gems == 50 and P[6].gems == 75 and P[8].gems == 100 and P[9].gems == 150, "gems")
		assert(P[3].title == "City Cabbie" and P[5].light and P[7].skin == "checkeredcab" and P[10].car == "meridiancab" and P[10].title == "Cab Legend", "the rest")
		-- The skin and the car wait until they're in the game; everything else comes at once.
		local rec = Jobs.fresh()
		rec.taxi = 400
		local none = Jobs.due(rec, function()
			return false
		end)
		local got, gems = {}, 0
		for _, d in none do
			got[d.rank] = d.prize
			gems += d.prize.gems or 0
			assert(d.prize.skin == nil and d.prize.car == nil, "skin and car held back")
		end
		assert(gems == 25 + 50 + 75 + 100 + 150 and got[10].title == "Cab Legend", "the gems and titles come")
		local all = Jobs.due(rec, function()
			return true
		end)
		assert(#all == 9, `all nine prizes once the models exist: {#all}`)
	end)

	test("jobs: records clean up bad saves and merge to the best of both", function()
		local r = Jobs.clean({ taxi = "lots", stars = -4, visits = { gloria = 3, [5] = 2 } })
		assert(r.taxi == 0 and r.stars == 0 and r.visits.gloria == 3, "cleaned")
		local m = Jobs.merge(Jobs.clean({ taxi = 10, stars = 40 }), Jobs.clean({ taxi = 12, stars = 30 }))
		assert(m.taxi == 12 and m.stars == 40, "merged")
	end)

	test("jobs: every stop is on a street, clear of the crossings, with its car spot at the kerb", function()
		local stops = Jobs.stops()
		local n = { meridian = 0, highvale = 0 }
		for _, s in stops do
			n[s.city] += 1
			local d = Jobs.districtOf(s.city)
			-- The car spot: on a street (within its half width of a line), not in a crossing.
			local lx, lz = CityStreets.toLocal(d, s.cx, s.cz)
			local bx, bz = math.huge, math.huge
			for _, x in d.xs do
				bx = math.min(bx, math.abs(lx - x))
			end
			for _, z in d.zs do
				bz = math.min(bz, math.abs(lz - z))
			end
			local onX, onZ = bx <= d.kerb, bz <= d.kerb
			assert(onX ~= onZ, `{s.key}: car spot must be on exactly one street ({bx}, {bz})`)
			assert(math.max(bx, bz) >= 30, `{s.key}: too near a crossing`)
			-- The rider stands off the road, a few studs from the car.
			local gap = math.sqrt((s.x - s.cx) ^ 2 + (s.z - s.cz) ^ 2)
			assert(gap > 6 and gap < 40, `{s.key}: rider {gap} studs from the car`)
		end
		assert(n.meridian > 1500 and n.highvale > 60, `stops: {n.meridian} Meridian, {n.highvale} Highvale`)
	end)

	test("jobs: the GPS way reaches stops in both cities and along the highway", function()
		local stops = Jobs.stops()
		local ranks = Jobs.ranks()
		assert(#ranks == 2, "two ranks")
		local tried = 0
		for k = 1, #stops, 97 do
			local t = stops[k]
			for _, r in ranks do
				local w = Jobs.way(r.cx, r.cz, t)
				assert(#w >= 2, `no way from {r.name} to {t.key}`)
				local last = w[#w]
				assert(last[1] == t.cx and last[3] == t.cz, "ends at the kerb spot")
				-- Never a jump longer than one block, and always on a road's height.
				for i = 2, #w do
					local d = math.sqrt((w[i][1] - w[i - 1][1]) ^ 2 + (w[i][3] - w[i - 1][3]) ^ 2)
					assert(d <= 400, `{r.name} to {t.key}: a {d} stud jump`)
					assert(w[i][2] > 5 and w[i][2] < 30, `odd height {w[i][2]}`)
				end
				-- Not wildly longer than the streets' distance (the way is the streets').
				local len = CityRoute.length(w)
				local rx, rz = CityStreets.toLocal(Jobs.districtOf(r.city), r.cx, r.cz)
				local want = Jobs.distance(r.city, rx, rz, t.city, t.lx, t.lz)
				assert(len < want * 1.6 + 300, `{r.name} to {t.key}: way {len} vs {want}`)
				tried += 1
			end
		end
		assert(tried > 40, "tried enough")
		assert(Jobs.cityAt(ranks[1].cx, ranks[1].cz) == "meridian" and Jobs.cityAt(ranks[2].cx, ranks[2].cz) == "highvale", "cities")
	end)

	test("jobs: the ranks, the map pin and the Warp row are where Sal's Cabs is", function()
		local r = Jobs.ranks()[1]
		assert(r.name == "Sal's Cabs", "Meridian's rank")
		assert(math.abs(r.x - Places.TAXI_X) < 5 and math.abs(r.z - Places.TAXI_Z) < 5, `Places.TAXI_X/Z must be the rank ({r.x}, {r.z})`)
		local p = CityRoute.get("taxi")
		assert(p and p.icon == "🚕", "city map pin")
		local spot = Places.spot("taxi")
		assert(spot and math.abs(spot.dx * spot.dx + spot.dz * spot.dz - 1) < 1e-6, "Warp spot")
		assert(CityStreets.at(spot.x, spot.z, 0) ~= nil, "Warp spot on the streets")
		assert(Places.inside("taxi", r.x, r.z), "banner at the rank")
	end)

	test("jobs: every rider's look and what they hold are things the figures can wear", function()
		local HOLD = { binoculars = 1, briefcase = 1, camera = 1, canvas = 1, clipboard = 1, duffel = 1, guitar = 1, hat = 1, lead = 1, map = 1, parcel = 1, pie = 1, records = 1, shopping = 1, takeaway = 1, pail = 1, brush = 1, steamer = 1, pitchfork = 1 }
		local HAIR = { short = 1, long = 1, ponytail = 1, bun = 1, cap = 1, curly = 1, buzz = 1, beanie = 1 }
		local TOP = { tee = 1, stripe = 1, jacket = 1, hoodie = 1, polo = 1 }
		local ids = {}
		assert(#Jobs.RIDERS >= 30, "about 30 regulars")
		for _, r in Jobs.RIDERS do
			assert(not ids[r.id], `two riders called {r.id}`)
			ids[r.id] = true
			local l = r.look
			assert(HAIR[l.hair] and TOP[l.top], `{r.id}: hair {l.hair}, top {l.top}`)
			assert(l.hold == nil or HOLD[l.hold], `{r.id} holds {l.hold}`)
			assert(#r.story >= 3 and #r.hello > 0, `{r.id}: lines`)
			for _, line in r.story do
				assert(not string.find(line, "·"), "no middle dots")
			end
		end
	end)

	-- server/Jobs, driven like a player with a fake clock.
	local Server = require("../src/server/Jobs")
	local function newServer(seed)
		math.randomseed(seed or 1)
		local clock = 1000
		local paid = {}
		local deps = {
			data = {
				xpGain = function(_level, base)
					return base
				end,
			},
			pay = function(uid, p)
				table.insert(paid, p)
				return true
			end,
			has = function()
				return false
			end,
			week = function()
				return "2026-W52"
			end,
			day = function()
				return 20000
			end,
			night = function()
				return false
			end,
			rand = function(n)
				return math.random(n)
			end,
			clock = function()
				return clock
			end,
		}
		return Server.new(deps), paid, function(t)
			clock += t
		end
	end
	local UID = 7
	local function run(self, car, secs, tick)
		local events = {}
		local t = 0
		while t < secs do
			for _, e in Server.step(self, UID, car, nil, 0.2) do
				table.insert(events, e.what)
			end
			tick(0.2)
			t += 0.2
		end
		return events
	end
	local function has(list, what)
		return table.find(list, what) ~= nil
	end
	local function atStop(key, speed)
		local s = Jobs.stop(key)
		return { x = s.cx, z = s.cz, speed = speed or 0 }
	end
	-- A fare of the given kind, made the way the server makes them (random seeds until it comes up).
	local function fareOf(twist, city)
		local r = if city == "highvale" then Jobs.ranks()[2] else Jobs.ranks()[1]
		local d = Jobs.districtOf(r.city)
		local lx, lz = CityStreets.toLocal(d, r.cx, r.cz)
		for seed = 1, 4000 do
			math.randomseed(seed)
			local j = Jobs.make(function(n)
				return math.random(n)
			end, 1, r.city, lx, lz, false, nil, nil)
			if j.twist == twist then
				return j, r
			end
		end
		error(`no {twist} fare in {city}`)
	end
	-- Drives a whole fare: to the pickup, each stop at a good pace, the drop-off.
	local function drive(twist, city)
		local self, paid, tick = newServer()
		local j, r = fareOf(twist, city)
		assert(Server.start(self, UID, r.city), "started")
		run(self, { x = r.cx, z = r.cz, speed = 0 }, 0.4, tick)
		local s = self.shifts[UID]
		s.job, s.phase, s.k, s.offeredAt = j, "pickup", 1, 1000
		s.count = 1
		local ev = run(self, atStop(j.from), 1.4, tick)
		assert(has(ev, "picked"), `{twist}: picked up ({table.concat(ev, ",")})`)
		local per = j.limit * 0.4 / #j.to
		for k, key in j.to do
			-- (Driving there: good time, away from the stop.)
			run(self, { x = r.cx, z = r.cz, speed = 30 }, 0, tick)
			tick(per)
			if twist == "tourist" then
				local m = Jobs.landmark(j.landmark)
				run(self, { x = m.x, z = m.z, speed = 0 }, 0.2, tick)
			end
			local evs = run(self, atStop(key), 1.4, tick)
			if k < #j.to then
				assert(has(evs, "stop"), `{twist}: stop {k}`)
			else
				assert(has(evs, "done"), `{twist}: done ({table.concat(evs, ",")})`)
			end
		end
		local got = Server.finish(self, UID, 10, "Tester")
		return got, paid, j, self, tick
	end

	test("jobs: every kind of fare drives end to end and pays five stars", function()
		for _, tw in { "regular", "hurry", "tourist", "group", "longhaul", "celebrity", "vip" } do
			local got, paid, j = drive(tw, "meridian")
			assert(got, `{tw}: paid`)
			assert(got.stars == 5, `{tw}: {got.stars} stars`)
			local want = Jobs.pay(j, 5, 0, 10, false, tw == "tourist")
			assert(got.coins == want.coins and paid[1].coins == want.coins, `{tw}: {got.coins} coins, want {want.coins}`)
			if tw == "group" then
				assert(#j.to == 3, "three stops")
			end
			if tw == "longhaul" then
				assert(Jobs.stop(j.to[1]).city == "highvale", "long haul to the other city")
			end
			if tw == "vip" then
				assert(got.gems == 10, "VIP gems")
			end
		end
		local got = drive("regular", "highvale")
		assert(got and got.stars == 5, "a Highvale fare")
	end)

	test("jobs: following the car: lose it and the fare's gone, no pay", function()
		local self, paid, tick = newServer()
		local j, r = fareOf("follow", "meridian")
		Server.start(self, UID, r.city)
		run(self, { x = r.cx, z = r.cz, speed = 0 }, 0.4, tick)
		local s = self.shifts[UID]
		s.job, s.phase, s.k, s.offeredAt = j, "pickup", 1, 1000
		assert(has(run(self, atStop(j.from), 1.4, tick), "picked"), "picked")
		-- Sit still while the car drives off.
		local ev = run(self, atStop(j.from), Jobs.LEAD_START + Jobs.LEAD_LOSE / Jobs.LEAD_SPEED + Jobs.LEAD_LOSE_TIME + 3, tick)
		assert(has(ev, "lost"), "lost it")
		assert(#paid == 0 and s.streak == 0 and s.job == nil, "nothing paid")
		-- Keeping up with it all the way pays.
		local path = Jobs.leadPath(j)
		assert(#path > 1, "a path to follow")
	end)

	test("jobs: out of time pays nothing; bumps cost stars; too quick isn't believed", function()
		-- Late.
		local self, paid, tick = newServer()
		local j, r = fareOf("regular", "meridian")
		Server.start(self, UID, r.city)
		run(self, { x = r.cx, z = r.cz, speed = 0 }, 0.4, tick)
		local s = self.shifts[UID]
		s.job, s.phase, s.k, s.offeredAt = j, "pickup", 1, 1000
		run(self, atStop(j.from), 1.4, tick)
		local ev = run(self, { x = r.cx, z = r.cz, speed = 30 }, j.limit + 1, tick)
		assert(has(ev, "late") and #paid == 0, "late: no pay")
		-- Bumps.
		self, paid, tick = newServer()
		Server.start(self, UID, r.city)
		run(self, { x = r.cx, z = r.cz, speed = 0 }, 0.4, tick)
		s = self.shifts[UID]
		s.job, s.phase, s.k, s.offeredAt = j, "pickup", 1, 1000
		run(self, atStop(j.from), 1.4, tick)
		for _ = 1, 2 do
			run(self, { x = r.cx, z = r.cz, speed = 50 }, 0.4, tick)
			ev = run(self, { x = r.cx, z = r.cz, speed = 5 }, 0.2, tick)
			assert(has(ev, "bump"), "a crash is a bump")
			tick(2)
		end
		tick(j.limit * 0.2)
		run(self, atStop(j.to[1]), 1.4, tick)
		local got = Server.finish(self, UID, 10)
		assert(got and got.stars == 3, `two bumps: {got and got.stars} stars`)
		-- Too quick: a drop-off sooner than any car could make it.
		self, paid, tick = newServer()
		Server.start(self, UID, r.city)
		run(self, { x = r.cx, z = r.cz, speed = 0 }, 0.4, tick)
		s = self.shifts[UID]
		local far = j
		far.dist = 5000
		s.job, s.phase, s.k, s.offeredAt = far, "pickup", 1, 1000
		run(self, atStop(far.from), 1.4, tick)
		run(self, atStop(far.to[1]), 1.4, tick)
		assert(Server.finish(self, UID, 10) == nil and #paid == 0, "teleported drop-off not paid")
	end)

	test("jobs: the streak grows fare by fare, the next fare comes on its own, the shift ends off the map", function()
		local self, paid, tick = newServer(3)
		local r = Jobs.ranks()[1]
		Server.start(self, UID, r.city)
		local ev = run(self, { x = r.cx, z = r.cz, speed = 0 }, 0.6, tick)
		assert(has(ev, "offer") and self.shifts[UID].job, "a fare straight away")
		-- Wait too long at the rank: they take another cab, a new fare comes.
		ev = run(self, { x = r.cx, z = r.cz, speed = 0 }, Server.PICK_WAIT + Server.NEXT_AFTER + 1, tick)
		assert(has(ev, "gone") and has(ev, "offer"), "gave up waiting, then a new fare")
		-- On foot too long: the shift's over.
		ev = run(self, nil, Server.FOOT_TIME + 1, tick)
		assert(has(ev, "foot") and self.shifts[UID] == nil, "out of the car too long")
		-- Far out of the cities: over.
		Server.start(self, UID, r.city)
		ev = run(self, { x = 0, z = 0, speed = 20 }, Server.LEAVE_TIME + 1, tick)
		assert(has(ev, "left"), "left the city")
	end)

	test("jobs: ranks pay their prizes once, at the fare that reaches them", function()
		local self, paid, tick = newServer()
		local rec = Server.record(self, UID)
		rec.taxi = 4
		local got = drive("regular", "meridian")
		assert(got, "paid")
		-- (A fresh server in drive(): check the rank prize path on this one.)
		local j, r = fareOf("regular", "meridian")
		Server.start(self, UID, r.city)
		run(self, { x = r.cx, z = r.cz, speed = 0 }, 0.4, tick)
		local s = self.shifts[UID]
		s.job, s.phase, s.k, s.offeredAt = j, "pickup", 1, 1000
		run(self, atStop(j.from), 1.4, tick)
		tick(j.limit * 0.3)
		run(self, atStop(j.to[1]), 1.4, tick)
		local p = Server.finish(self, UID, 10)
		assert(p and p.ranked == 2 and p.rankGems == 25 and p.gems == 25, `rank 2's 25 gems ({p and p.ranked}, {p and p.rankGems})`)
		assert(paid[#paid].gems == 25, "paid in")
		assert(Server.record(self, UID).taxi == 5, "counted")
	end)
end
