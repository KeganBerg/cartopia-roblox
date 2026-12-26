--!nocheck
-- Storm chasing (shared/Storms, shared/StormCenter, server/Storms): Kegan's approved plan
-- (2026-12-25): four storms a day at random times (2026-12-26), the same everywhere, rated EF0 to EF5 at his odds; its path
-- keeps to the farmland band, off the camps, the Storm Center, the border cliffs and Highvale, and
-- always tears through a farm; what it breaks lands off the roads and comes back 15 minutes after;
-- the Storm Center's lot is level and off the road; and the server pays his numbers for probes,
-- photos and core punches exactly once, never in a race or from too far, with a store that fails.

local Rules = require("../src/shared/Storms")
local RollOdds = require("../src/shared/RollOdds")
local StormCenter = require("../src/shared/StormCenter")
local Landscape = require("../src/shared/Landscape")
local Places = require("../src/shared/Places")
local Server = require("../src/server/Storms")

local function V(x, y, z)
	return { X = x, Y = y, Z = z }
end

local FIRST = 2000000 -- a storm number far from 0 (server time ~ 1.8e9 s)

-- A server with a clock, a store in memory and one player we place by hand.
local function make(boost)
	local t = { now = 0, store = {}, paid = {}, spent = {}, coins = 1e9, later = {}, told = {}, pods = {}, podDone = {}, failStore = false }
	t.pos, t.seated, t.busy = V(0, 0, 0), true, false
	t.server = Server.new({
		now = function()
			return t.now
		end,
		read = function(key)
			if t.failStore then
				return false
			end
			return t.store[key]
		end,
		update = function(key, fn)
			if t.failStore then
				return false
			end
			local v = fn(t.store[key])
			if v ~= nil then
				t.store[key] = table.clone(v)
			end
			return true
		end,
		where = function()
			return t.pos, t.seated, t.busy
		end,
		pay = function(userId, coins, xp, gems)
			table.insert(t.paid, { coins = coins, xp = xp, gems = gems })
			return true
		end,
		spend = function(userId, coins, what)
			if t.coins < coins then
				return false
			end
			t.coins -= coins
			table.insert(t.spent, { coins = coins, what = what })
			return true
		end,
		boost = boost and function(_, kind)
			return boost[kind] or 1
		end,
		later = function(seconds, fn)
			table.insert(t.later, { at = t.now + seconds, fn = fn })
		end,
		tell = function(userId, n)
			table.insert(t.told, n)
		end,
		pod = function(id, at, userId, storm)
			t.pods[id] = { at = at, storm = storm }
		end,
		podDone = function(id, result)
			t.podDone[id] = result
		end,
	})
	t.server:load(1)
	-- Runs every later() due by now.
	function t.run()
		table.sort(t.later, function(a, b)
			return a.at < b.at
		end)
		while t.later[1] and t.later[1].at <= t.now do
			table.remove(t.later, 1).fn()
		end
	end
	return t
end

-- A storm whose funnel is down, and a time a little into it.
local function downAt(i)
	local s = Rules.storm(i)
	return s, s.touch + 30
end

return function(test)
	test("storms: four a day at random times, 7 minutes long, the same on every machine", function()
		assert(Rules.FORM == 120 and Rules.TORNADO == 240 and Rules.ROPE == 60)
		assert(Rules.LENGTH == Rules.FORM + Rules.TORNADO + Rules.ROPE)
		local s = Rules.storm(FIRST)
		assert(s.start == Rules.startOf(FIRST) and s.touch == s.start + Rules.FORM and s.lift == s.touch + Rules.TORNADO and s.ends == s.start + Rules.LENGTH)
		-- Worked out again from nothing (another server, another client): the same storm.
		local a = Rules.at(s.touch + 77)
		assert(a.phase == "tornado" and a.i == FIRST)
		assert(Rules.at(s.start + 5).phase == "form" and Rules.at(s.lift + 5).phase == "rope" and Rules.at(s.ends + 5).phase == "calm")
		assert(Rules.active(s.start + 1) and not Rules.active(s.ends + 1))
		-- Four in every day, an hour or more apart, at times that really differ from day to day.
		local early, late = math.huge, 0
		for day = 0, 199 do
			local midnight = (FIRST / 4 + day) * 86400
			local n = 0
			for i = Rules.nextIndex(midnight - 1), Rules.nextIndex(midnight + 86400 - 1) - 1 do
				n += 1
				local at, after = Rules.startOf(i), Rules.startOf(i + 1)
				assert(at >= midnight and at < midnight + 86400)
				assert(after - at >= 3600 and after - at <= 11 * 3600, `{after - at} s apart`)
				early, late = math.min(early, at % Rules.SLOT), math.max(late, at % Rules.SLOT)
				-- Between them: calm, and the countdown runs to the next one's touchdown.
				local st = Rules.at(after - 100)
				assert(st.phase == "calm" and st.i == i and st.k >= 0 and st.k <= 1 and st.next == after + Rules.FORM)
				assert(Rules.index(after) == i + 1)
			end
			assert(n == 4, `{n} storms in a day`)
		end
		assert(early < 1800 and late > 4.5 * 3600, "spread over the slot")
	end)

	test("storms: a countdown of hours reads in hours", function()
		assert(Rules.clock(125) == "2:05" and Rules.clock(3599) == "59:59")
		assert(Rules.clock(3600) == "1h 00m" and Rules.clock(5 * 3600 + 5 * 60 + 20) == "5h 05m")
	end)

	test("storms: the EF scale at Kegan's odds, widths and pay", function()
		local want = { { 30, 1, 25 }, { 28, 1.25, 40 }, { 20, 1.5, 60 }, { 12, 2, 80 }, { 7, 2.5, 100 }, { 3, 3.5, 120 } }
		for ef = 0, 5 do
			local r = Rules.RATINGS[ef + 1]
			assert(r.ef == ef and r.name == "EF" .. ef, r.name)
			assert(r.odds == want[ef + 1][1] and r.pay == want[ef + 1][2] and r.width == want[ef + 1][3], r.name)
		end
		local count = { 0, 0, 0, 0, 0, 0 }
		local N = 1000
		for i = FIRST, FIRST + N - 1 do
			local ef = Rules.storm(i).rating.ef
			count[ef + 1] += 1
		end
		for ef = 0, 5 do
			local got = count[ef + 1] / N * 100
			assert(math.abs(got - want[ef + 1][1]) < 5, `EF{ef}: {got}%`)
		end
	end)

	test("storms: every path keeps to the farmland band, clear of camps, the Storm Center, cliffs and Highvale", function()
		local need = Rules.CAMP_CLEAR
		local C = Rules.CENTER
		for i = FIRST, FIRST + 199 do
			local s = Rules.storm(i)
			assert(#s.xs == Rules.N + 1)
			for k = 1, #s.xs, 4 do
				local x, z = s.xs[k], s.zs[k]
				local m = math.max(math.abs(x), math.abs(z))
				assert(m > Rules.BAND[1] - 200 and m < Rules.BAND[2] + 200, `storm {i}: {m} out`)
				assert(math.sqrt((x - C.x) ^ 2 + (z - C.z) ^ 2) >= need + s.width / 2 + Rules.CENTER_W / 2 - 1, `storm {i} hits the Storm Center`)
				for _, c in Landscape.CAMPS do
					assert(math.sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2) >= need + s.width / 2 - 1, `storm {i} hits a camp`)
				end
				assert(Landscape.rimDepth(x, z) >= Landscape.RIM + s.width / 2, `storm {i} on the cliffs`)
				assert(Landscape.cityDistance(x, z) >= 400 + s.width - 1, `storm {i} in Highvale`)
			end
		end
	end)

	test("storms: every storm tears through at least one farm, and what it breaks lands off the roads", function()
		local landing = function(x, z)
			local d = Landscape.road(x, z)
			return d == nil or d > 20
		end
		local flown = 0
		for i = FIRST, FIRST + 59 do
			local s = Rules.storm(i)
			local hits = Rules.farmHits(i)
			assert(#hits >= 1, `storm {i} misses every farm`)
			local f = hits[1].farm
			for n, name in { "Roof", "Board", "Bale", "Crate", "Fence", "Shingle", "Door", "Barrel" } do
				for k = 0, 3 do
					local fate = Rules.fate(s, f.seed, name, f.x + k * 7 - 10, 6, f.z + n * 3 - 12, landing)
					if fate and fate.how == "fly" then
						flown += 1
						assert(landing(fate.lx, fate.lz), `storm {i}: a {name} lands on a road`)
					end
				end
			end
		end
		assert(flown > 50, `only {flown} pieces flew`)
	end)

	test("storms: a wrecked farm comes back 15 minutes after the storm ends", function()
		local i = FIRST + 3
		local hits = Rules.farmHits(i)
		local h = hits[1]
		local seed = (h.farm and h.farm.seed) or h.seed
		local s = Rules.storm(i)
		local chain, back = Rules.wrecked(seed, s.ends + 60)
		assert(#chain >= 1, "not wrecked after the storm")
		assert(math.abs(back - (s.ends + Rules.REBUILD)) < 1 or back >= s.ends + Rules.REBUILD, `back at {back}`)
		local chain2 = Rules.wrecked(seed, back + 5)
		local still = false
		for _, c in chain2 do
			if c.i == i then
				still = true
			end
		end
		assert(not still, "still wrecked after the rebuild")
	end)

	test("storms: the Storm Center's lot is level, off the road, and detailed", function()
		local L = Landscape.STORM
		local C = Rules.CENTER
		for _, u in { -L.w / 2 + 2, 0, L.w / 2 - 2 } do
			for _, v in { -L.d / 2 + 2, 0, L.d / 2 - 2 } do
				local x, z = Rules.centerPoint(u, v)
				local h = Landscape.sample(x, z).h
				assert(math.abs(h - C.y) < 0.6, `lot not level at {u},{v}: {h} vs {C.y}`)
				local d = Landscape.road(x, z)
				assert(d == nil or d > 10, `lot on the road at {u},{v}`)
				assert(Rules.atCenter(x, z))
			end
		end
		assert(not Rules.atCenter(C.x + 400, C.z + 400))
		local pieces = StormCenter.pieces("summer", function(x, z)
			return Landscape.sample(x, z).h
		end)
		assert(#pieces > 400, `only {#pieces} pieces`)
		local signs = 0
		for _, p in pieces do
			if p.text then
				signs += 1
			end
		end
		assert(signs >= 3, "no signs")
		local x, y, z = StormCenter.rae()
		assert(Rules.atCenter(x, z) and y ~= nil)
		-- No telephone pole on the lot (one stood in front of the board: play-test 2026-12-25).
		local FarmProps = require("../src/shared/FarmProps")
		for _, p in FarmProps.poles(Landscape) do
			assert(Landscape.stormLot(p.x, p.z) > 4, "a pole on the Storm Center's lot")
		end
		-- The places list finds it, on the road by its drive.
		local sp = Places.spot("stormcenter")
		assert(sp and Landscape.stormLot(sp.x, sp.z) < 150, "places spot far from the lot")
	end)

	test("storms: the warning's GO drops you on the Farm Loop behind the storm", function()
		for i = FIRST, FIRST + 39 do
			local s, t = downAt(i)
			local sp = Rules.chaseSpot(t)
			assert(sp, `storm {i}: no chase spot`)
			local st = Rules.at(t)
			local d = math.sqrt((sp.x - st.x) ^ 2 + (sp.z - st.z) ^ 2)
			assert(d > s.width / 2 + 100, `storm {i}: GO drops you in the funnel ({d})`)
			assert(d < 2500, `storm {i}: GO drops you {d} studs away`)
			assert(math.abs(sp.dx ^ 2 + sp.dz ^ 2 - 1) < 1e-6)
		end
		assert(Rules.chaseSpot(Rules.storm(FIRST).ends + 10) == nil)
	end)

	test("storms: Kegan's pay by rating (rounded to 5)", function()
		local p = Rules.payFor("hit", 0)
		assert(p.coins == 400 and p.xp == 20 and p.gems == 0)
		p = Rules.payFor("direct", 3)
		assert(p.coins == 1800 and p.xp == 80 and p.gems == 0)
		p = Rules.payFor("photo", 1, 3)
		assert(p.coins == 1125, p.coins)
		p = Rules.payFor("photo", 0, 1)
		assert(p.coins == 200)
		p = Rules.payFor("core", 2)
		assert(p.coins == 1800 and p.gems == 5)
		p = Rules.payFor("core", 4)
		assert(p.gems == 15)
		p = Rules.payFor("core", 5)
		assert(p.coins == 4200 and p.gems == 15)
		assert(Rules.photoStars(100, 5) == 3 and Rules.photoStars(300, 10) == 2 and Rules.photoStars(800, 25) == 1)
		assert(Rules.photoStars(1000, 5) == 0 and Rules.photoStars(200, 60) == 0)
		assert(Rules.probesFor(0) == 3)
		assert(Rules.KIT_BY.probe4.price == 15000 and Rules.KIT_BY.probe5.price == 60000 and Rules.KIT_BY.radar.price == 40000 and Rules.KIT_BY.plating.price == 100000)
	end)

	test("storms: a record survives its attribute and a new storm starts fresh", function()
		local r = Rules.clean({ hits = 4, directs = 1, cores = 2, photos = 3, seen = 5, kit = 3, hello = true, storm = 9, used = 2, photo = 3, core = true, ms = 5 })
		local back = Rules.decode(Rules.encode(r))
		for k, v in r do
			assert(back[k] == v, k)
		end
		Rules.onStorm(back, 10)
		assert(back.used == 0 and back.photo == 0 and back.core == false and back.hits == 4)
		local junk = Rules.clean({ hits = -3, kit = 0 / 0, hello = "yes" })
		assert(junk.hits == 0 and junk.kit == 0 and junk.hello == false)
	end)

	test("server: a probe in its path pays once, at the moment the funnel passes", function()
		local t = make()
		local i = FIRST + 7
		local s, tt = downAt(i)
		t.now = tt
		-- Right where the funnel will be in 20 s, in a car.
		local x, z = Rules.pathAt(s, Rules.progress(s, tt + 20))
		t.pos = V(x, 0, z)
		local r, why = t.server:probe(1)
		assert(r, why)
		assert(r.left == 2)
		assert(t.pods[1] and t.pods[1].storm == i)
		assert(#t.paid == 0, "paid before it passed")
		t.now = r.at + 0.1
		t.run()
		assert(#t.paid == 1, "not paid")
		local want = Rules.payFor("direct", s.rating.ef)
		assert(t.paid[1].coins == want.coins and t.paid[1].xp == want.xp, `{t.paid[1].coins} vs {want.coins}`)
		assert(t.podDone[1] == "direct")
		local rec = t.server:record(1)
		assert(rec.hits == 1 and rec.directs == 1 and rec.used == 1)
		assert(bit32.band(rec.seen, 2 ^ s.rating.ef) ~= 0)
	end)

	test("server: probes need a car, the storm close, none left over, nothing busy", function()
		local t = make()
		local s, tt = downAt(FIRST + 11)
		t.now = tt
		local st = Rules.at(tt)
		t.pos = V(st.x + 50, 0, st.z)
		t.seated = false
		local r, why = t.server:probe(1)
		assert(not r and why == "need a car")
		t.seated = true
		t.busy = true
		r, why = t.server:probe(1)
		assert(not r and why == "busy")
		t.busy = false
		t.pos = V(st.x + Rules.NEAR + 50, 0, st.z)
		r, why = t.server:probe(1)
		assert(not r and why == "too far")
		local ax, az = Rules.pathAt(s, Rules.progress(s, tt + 45)) -- (in front of it)
		t.pos = V(ax, 0, az)
		for n = 1, 3 do
			t.server.last[1] = nil
			r, why = t.server:probe(1)
			assert(r, `probe {n}: {why}`)
		end
		t.server.last[1] = nil
		r, why = t.server:probe(1)
		assert(not r and why == "no probes")
		-- Calm: no storm.
		t.now = s.ends + 30
		t.server.last[1] = nil
		r, why = t.server:probe(1)
		assert(not r and why == "no storm")
		-- A miss far off its path pays nothing.
		t.now = s.lift + 1
		t.run()
		for _, p in t.paid do
			assert(p.coins > 0)
		end
	end)

	test("server: photos score by distance and aim; a better one pays the difference", function()
		local t = make()
		local s, tt = downAt(FIRST + 5)
		t.now = tt
		t.seated = false
		local st = Rules.at(tt)
		-- 150 studs off, looking right at it: 3 stars.
		t.pos = V(st.x + 150, 0, st.z)
		local eye = V(st.x + 150, 5, st.z)
		local function aim(dx)
			local tx, ty, tz = st.x + dx - eye.X, 60 - 5, st.z - eye.Z
			local l = math.sqrt(tx * tx + ty * ty + tz * tz)
			return V(tx / l, ty / l, tz / l)
		end
		-- Off target first (looking away): nothing.
		local r = t.server:photo(1, eye, V(1, 0, 0))
		assert(r and r.stars == 0 and #t.paid == 0)
		t.server.last[1] = nil
		-- From 400 studs: 2 stars.
		t.pos = V(st.x + 400, 0, st.z)
		eye = V(st.x + 400, 5, st.z)
		r = t.server:photo(1, eye, aim(0))
		assert(r and r.stars == 2, r and r.stars)
		local two = Rules.payFor("photo", s.rating.ef, 2).coins
		assert(t.paid[1].coins == two)
		-- The same again pays nothing.
		t.server.last[1] = nil
		r = t.server:photo(1, eye, aim(0))
		assert(r.stars == 2 and #t.paid == 1)
		-- 3 stars from close: the difference.
		t.server.last[1] = nil
		t.pos = V(st.x + 150, 0, st.z)
		eye = V(st.x + 150, 5, st.z)
		r = t.server:photo(1, eye, aim(0))
		assert(r.stars == 3)
		local three = Rules.payFor("photo", s.rating.ef, 3).coins
		assert(t.paid[2].coins == three - two)
		assert(t.server:record(1).photos == 1)
		-- From the car: no.
		t.server.last[1] = nil
		t.seated = true
		local r2, why = t.server:photo(1, eye, aim(0))
		assert(not r2 and why == "on foot")
		-- A camera far from the player: no.
		t.seated = false
		t.server.last[1] = nil
		r2, why = t.server:photo(1, V(st.x, 5, st.z + 80), aim(0))
		assert(not r2 and why == "bad camera")
	end)

	test("server: five seconds in the core ring pays the core punch once a storm", function()
		local t = make()
		local s, tt = downAt(FIRST + 2)
		t.now = tt
		local function ring()
			local st = Rules.at(t.now)
			t.pos = V(st.x + st.width / 2 + 10, 0, st.z)
		end
		local paid = {}
		for _ = 1, 9 do
			ring()
			local got = t.server:tick(0.5)
			for _, u in got do
				table.insert(paid, u)
			end
			t.now += 0.5
		end
		assert(#paid == 0, "paid before 5 s")
		for _ = 1, 4 do
			ring()
			for _, u in t.server:tick(0.5) do
				table.insert(paid, u)
			end
			t.now += 0.5
		end
		assert(#paid == 1, `paid {#paid}`)
		local want = Rules.payFor("core", s.rating.ef)
		assert(t.paid[1].coins == want.coins and t.paid[1].gems == want.gems)
		-- Again this storm: never.
		for _ = 1, 20 do
			ring()
			assert(#t.server:tick(0.5) == 0)
			t.now += 0.5
		end
		-- On foot or busy: never counts.
		local t2 = make()
		t2.now = tt
		t2.seated = false
		for _ = 1, 20 do
			local st = Rules.at(t2.now)
			t2.pos = V(st.x + st.width / 2 + 10, 0, st.z)
			assert(#t2.server:tick(0.5) == 0)
			t2.now += 0.5
		end
	end)

	-- Kegan 2026-12-26 ("Fix it: pay 2x, as the card says"): it used to be counted twice, here and
	-- again as server/Boosts put it into the town.
	test("server: with 2x Coins and 2x XP the card shows double, and the plain pay goes to Boosts to double", function()
		local t = make({ coins = 2, xp = 2 })
		local s, at = downAt(FIRST)
		t.now = at
		for _ = 1, 13 do
			local st = Rules.at(t.now)
			t.pos = V(st.x + st.width / 2 + 10, 0, st.z)
			t.server:tick(0.5)
			t.now += 0.5
		end
		local base = Rules.payFor("core", s.rating.ef)
		assert(#t.paid == 1 and t.paid[1].coins == base.coins and t.paid[1].xp == base.xp and t.paid[1].gems == base.gems, "the town gets the plain pay")
		local pay = t.told[1].pay
		assert(pay.coins == base.coins * 2 and pay.xp == base.xp * 2 and pay.gems == base.gems, "the card shows what lands")
	end)

	test("server: swept away by the funnel, out of the chase for 60 seconds, then back in the same storm", function()
		local t = make()
		local s, tt = downAt(FIRST + 2)
		t.now = tt
		-- A probe down in its path first: that still scores.
		local px, pz = Rules.pathAt(s, Rules.progress(s, tt + 40))
		t.pos = V(px, 0, pz)
		assert(t.server:probe(1), "no probe")
		-- Not from across the field, nor in a job.
		assert(not t.server:swept(1))
		local st = Rules.at(t.now)
		t.pos = V(st.x + 3, 0, st.z)
		assert(Rules.caught(st, 3) and not Rules.caught(st, st.width / 2 + 1))
		t.busy = true
		assert(not t.server:swept(1))
		t.busy = false
		assert(t.server:swept(1), "not swept")
		assert(not t.server:swept(1), "swept twice")
		assert(Rules.decode(Rules.encode(t.server:record(1))).out == tt + Rules.OUT, "out till when")
		t.server.last[1] = nil
		local _, why = t.server:probe(1)
		assert(why == "out", why)
		t.server.last[1] = nil
		t.seated = false
		_, why = t.server:photo(1, V(st.x + 3, 5, st.z), V(-1, 0.4, 0))
		assert(why == "out", why)
		t.seated = true
		for _ = 1, 14 do
			local a = Rules.at(t.now)
			t.pos = V(a.x + a.width / 2 + 10, 0, a.z)
			assert(#t.server:tick(0.5) == 0, "core punch after being swept away")
			t.now += 0.5
		end
		-- The probe already down pays.
		t.now = tt + 60
		t.run()
		assert(#t.paid == 1 and t.server:record(1).hits == 1, "its probe didn't score")
		-- 60 seconds on: back in, and what's used of this storm stays used.
		local function drop(at)
			t.now = at
			t.server.last[1] = nil
			local ax, az = Rules.pathAt(s, Rules.progress(s, at + 20))
			t.pos = V(ax, 0, az)
			return t.server:probe(1)
		end
		local early, no = drop(tt + Rules.OUT - 1)
		assert(not early and no == "out", "back in too soon")
		assert(drop(tt + Rules.OUT), "still out after 60 seconds")
		assert(t.server:record(1).used == 2, "its probes were handed back")
		-- Swept away again: out again.
		local a2 = Rules.at(t.now)
		t.pos = V(a2.x + 3, 0, a2.z)
		assert(t.server:swept(1), "not swept the second time")
		_, no = drop(tt + Rules.OUT + 5)
		assert(no == "out", no)
		-- Too near its end to get back in: out till it's gone, and the countdown is to the next one.
		local late = s.lift - 30
		assert(Rules.outUntil(s, late) == s.ends)
		local again, same = Rules.chaseAgain(s, s.ends, late)
		assert(not same and again == Rules.startOf(Rules.nextIndex(late)) + Rules.FORM, "next chase when")
		again, same = Rules.chaseAgain(s, tt + Rules.OUT, tt + 5)
		assert(same and again == tt + Rules.OUT)
		-- The next storm: chasing again.
		local s2, t2 = downAt(FIRST + 3)
		t.now = t2
		t.server.last[1] = nil
		local ax, az = Rules.pathAt(s2, Rules.progress(s2, t2 + 30))
		t.pos = V(ax, 0, az)
		assert(t.server:probe(1), "still out the next storm")
		assert(t.server:record(1).out == 0 and s2.i == s.i + 1)
		-- (A save from when it was true or false.)
		assert(Rules.clean({ out = true }).out == 0 and Rules.clean({ out = false }).out == 0)
	end)

	test("server: a probe behind the tornado isn't wasted", function()
		local t = make()
		local s, tt = downAt(FIRST + 2)
		t.now = tt + 60
		local st = Rules.at(t.now)
		local bx, bz = Rules.pathAt(s, Rules.progress(s, tt + 60) - 0.08)
		local ex, ez = bx - st.x, bz - st.z
		local l = math.sqrt(ex * ex + ez * ez)
		t.pos = V(st.x + ex / l * 200, 0, st.z + ez / l * 200)
		local r, why = t.server:probe(1)
		assert(r == nil and why == "behind", why)
		assert(t.server:record(1).used == 0, "it cost a probe")
	end)

	test("server: the Storm Kit costs coins, once, in order", function()
		local t = make()
		t.now = Rules.storm(FIRST).start
		local ok, why = t.server:buy(1, "probe5")
		assert(not ok and why == "needs probe4")
		t.server.last[1] = nil
		ok = t.server:buy(1, "probe4")
		assert(ok and t.spent[1].coins == 15000)
		t.server.last[1] = nil
		ok, why = t.server:buy(1, "probe4")
		assert(not ok and why == "got it")
		t.server.last[1] = nil
		ok = t.server:buy(1, "probe5")
		assert(ok)
		assert(Rules.probesFor(t.server:record(1).kit) == 5)
		t.coins = 10
		t.server.last[1] = nil
		ok, why = t.server:buy(1, "plating")
		assert(not ok and why == "coins")
		assert(not Rules.hasKit(t.server:record(1).kit, "plating"))
		ok = t.server:hello(1)
		assert(ok and t.server:record(1).hello)
		assert(not t.server:hello(1))
	end)

	test("server: a store that fails pays nothing and spends no probe", function()
		local t = make()
		local s, tt = downAt(FIRST + 9)
		t.now = tt
		local x, z = Rules.pathAt(s, Rules.progress(s, tt + 20))
		t.pos = V(x, 0, z)
		t.failStore = true
		local r, why = t.server:probe(1)
		assert(not r and why == "store")
		assert(#t.later == 0 and next(t.pods) == nil)
		-- And a player who can't be read isn't loaded at all.
		local t2 = make()
		t2.failStore = true
		t2.server:forget(1)
		assert(not t2.server:load(1))
		local r2, why2 = t2.server:probe(1)
		assert(not r2 and why2 == "not loaded")
	end)

	test("milestones: Kegan's four, reached once each, in order", function()
		local by = {}
		for _, m in Rules.MILESTONES do
			by[m.key] = m
		end
		assert(by.chaser.hits == 10 and by.chaser.title == "Storm Chaser" and by.chaser.gems == 50)
		assert(by.witness.seenAll and by.witness.title == "EF5 Witness" and by.witness.gems == 100)
		assert(by.eye.cores == 25 and by.eye.aura == "stormeye" and by.eye.gems == 250)
		assert(by.legend.hits == 100 and by.legend.title == "Tornado Legend" and by.legend.gems == 500 and by.legend.car == "doppler")
		local aura = RollOdds.tierOf("stormeye", "auras")
		assert(aura and aura.secret and aura.luck == 1.3 and RollOdds.AURA_NAMES.stormeye == "Eye of the Storm", "Eye of the Storm x1.3")
		local r = Rules.clean({ hits = 9, cores = 24, seen = 31 })
		assert(#Rules.due(r) == 0)
		r.hits = 10
		local due = Rules.due(r)
		assert(#due == 1 and Rules.MILESTONES[due[1]].key == "chaser")
		r.ms = 1
		r.seen = Rules.ALL_SEEN
		r.cores = 25
		r.hits = 100
		local have, need = Rules.goal(r, by.witness)
		assert(have == 6 and need == 6)
		assert(#Rules.due(r) == 3)
		r.ms = 15
		assert(#Rules.due(r) == 0)
	end)

	test("server: the 10th hit gives STORM CHASER and 50 gems once, after the hit's card", function()
		local t = make()
		local titles, auras, cars = {}, {}, {}
		t.server.mods.title = function(_, title)
			table.insert(titles, title)
		end
		t.server.mods.aura = function(_, id)
			table.insert(auras, id)
			return true
		end
		t.server.mods.car = function(_, id)
			table.insert(cars, id)
			return true
		end
		t.store.u_1 = { hits = 9 }
		t.server:load(1)
		local i = FIRST + 7
		local s, tt = downAt(i)
		t.now = tt
		local x, z = Rules.pathAt(s, Rules.progress(s, tt + 20))
		t.pos = V(x, 0, z)
		local r = t.server:probe(1)
		t.now = r.at + 0.1
		t.run()
		assert(#titles == 1 and titles[1] == "Storm Chaser", "title")
		assert(#t.paid == 2 and t.paid[2].gems == 50 and t.paid[2].coins == 0, "50 gems")
		assert(t.told[1].kind == "probe" and t.told[2].kind == "milestone" and t.told[2].key == "chaser", "cards in order")
		assert(bit32.band(t.server:record(1).ms, 1) ~= 0)
		-- The next hit gives nothing more.
		t.server.last[1] = nil
		local r2 = t.server:probe(1)
		t.now = r2.at + 0.1
		t.run()
		assert(#titles == 1 and #t.paid == 3)
		assert(#auras == 0 and #cars == 0)
	end)

	test("server: catch-up hands over a milestone's title, aura and car it couldn't give", function()
		local t = make()
		local titles, auras, cars = {}, {}, {}
		t.server.mods.title = function(_, title)
			table.insert(titles, title)
		end
		t.server.mods.aura = function(_, id)
			table.insert(auras, id)
			return true
		end
		t.server.mods.hasAura = function()
			return false
		end
		t.server.mods.car = function(_, id)
			table.insert(cars, id)
			return true
		end
		t.store.u_1 = { hits = 100, cores = 25, ms = 13 }
		t.server:load(1)
		t.server:catchup(1, function(title)
			return title == "Storm Chaser"
		end)
		assert(#titles == 1 and titles[1] == "Tornado Legend")
		assert(#auras == 1 and auras[1] == "stormeye")
		assert(#cars == 1 and cars[1] == "doppler")
	end)

	test("server: the Closest Probe board keeps each player's closest hit this week", function()
		local t = make()
		local week = "w1"
		t.server.mods.week = function()
			return week
		end
		t.server.mods.name = function(id)
			return `P{id}`
		end
		t.server:brag(1, 12.34, 2)
		t.server:brag(2, 3.06, 4)
		t.server:brag(1, 20, 1) -- worse: kept at 12.3
		local rows = t.server:closest()
		assert(#rows == 2 and rows[1].id == 2 and rows[1].d == 3.1 and rows[1].ef == 4)
		assert(rows[2].d == 12.3 and rows[2].name == "P1")
		for k = 3, 10 do
			t.server:brag(k, 30 + k, 0)
		end
		assert(#t.server:closest() == Rules.BOARD_TOP)
		week = "w2"
		assert(#t.server:closest() == 0, "a new week starts empty")
	end)

	test("extra storms: the owner's tornado starts now, at the strength picked, and gives the sky back", function()
		Rules.clearExtras()
		local slot = FIRST + 40
		local after = Rules.startOf(slot + 1)
		local from = after - 200 -- in the calm before the next one, ending past its start
		local plain = Rules.storm(slot + 1).rating.ef
		Rules.addExtra(from + 0.4, 5)
		Rules.addExtra(from + 0.4, 5) -- (every reading of the list hands it over again)
		local at = Rules.at(from + Rules.FORM + 5)
		assert(at.storm.start == from and at.storm.rating.ef == 5 and at.phase == "tornado" and at.i ~= math.floor(at.i))
		assert(Rules.index(from - 1) == slot and Rules.active(from + 1) and not Rules.active(from - 1))
		assert(#Rules.farmHits(at.i) >= 1, "it tears through a farm like any other")
		-- The next slot's storm sits out; the one after is the timetable's own again.
		assert(Rules.nextIndex(from) == slot + 2)
		assert(not Rules.active(after + Rules.LENGTH + 1))
		assert(not table.find(Rules.recent(after + 900, 3), slot + 1) and table.find(Rules.recent(after + 900, 3), at.i))
		assert(Rules.index(Rules.startOf(slot + 2) + 1) == slot + 2)
		-- What it broke is down after it and back later.
		local seed = Rules.farmHits(at.i)[1].farm.seed
		assert(#Rules.wrecked(seed, from + Rules.LENGTH + 60) >= 1)
		-- A player's record of it survives saving.
		local r = Rules.clean({ storm = at.i, used = 1 })
		assert(Rules.decode(Rules.encode(r)).storm == at.i)
		Rules.clearExtras()
		assert(Rules.index(after + 1) == slot + 1 and Rules.storm(slot + 1).rating.ef == plain)
	end)

	test("extra storms: one early in a quiet gap makes no storm sit out", function()
		Rules.clearExtras()
		local base = Rules.startOf(FIRST + 60)
		local from = base + Rules.LENGTH + 10
		Rules.addExtra(from, 0)
		assert(Rules.nextIndex(from) == FIRST + 61 and Rules.storm(Rules.index(from)).rating.ef == 0)
		assert(Rules.index(from + Rules.LENGTH + 1) == FIRST + 60, "the sky is the timetable's again")
		Rules.clearExtras()
	end)
end
