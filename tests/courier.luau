--!nocheck
-- Deliveries (shared/Courier, server/Jobs' courier shifts; jobs build 2): Kegan's approved pay and
-- courier prizes (2026-12-23), the depots, the farm roads, every kind of delivery driven end to end
-- through the server with a fake clock (drive-through pickups, any-order parcel routes, fragile
-- cracks, hot food cooling, a route that runs out of time), saves and the anti-cheat.
return function(test)
	local Jobs = require("../src/shared/Jobs")
	local Courier = require("../src/shared/Courier")
	local CityStreets = require("../src/shared/CityStreets")
	local CityServices = require("../src/shared/CityServices")
	local Places = require("../src/shared/Places")

	local function job(twist, to)
		return { id = 1, kind = "courier", twist = twist, rider = "", from = "", to = to or { "a" }, dist = 2000, limit = 60 }
	end

	test("courier: the pay table at level 10 (one star: no tip) matches the plan", function()
		local function coins(j, x)
			return Courier.pay(j, 1, 0, 10, false, x).coins
		end
		assert(coins(job("parcel", { 1, 2, 3, 4, 5 }), { drops = 5, ontime = true }) == 900, "parcel route: 900 for 5 drops on time")
		assert(coins(job("parcel", { 1, 2, 3, 4, 5 }), { drops = 5, ontime = false }) == 700, "late: 0.35 a drop, no bonus")
		assert(coins(job("parcel", { 1, 2, 3, 4, 5 }), { drops = 3, ontime = false }) == 420, "three of five made")
		assert(coins(job("food"), { heat = 0 }) == 320 and coins(job("food"), { heat = 1 }) == 480, "hot food 320 to 480")
		assert(coins(job("fragile"), { cracks = 0 }) == 480 and coins(job("fragile"), { cracks = 2 }) == 240, "fragile 480, 0.3 off a crack")
		assert(coins(job("express")) == 280, "express 280")
		assert(coins(job("farm")) == 1000, "farm run 1,000")
		assert(coins(job("freight")) == 480, "seaport freight 480")
		assert(Courier.pay(job("parcel", { 1, 2, 3, 4, 5 }), 1, 0, 10, false, { drops = 5 }).xp == 50, "10 XP a drop")
		assert(Courier.pay(job("farm"), 1, 0, 10, false).xp == 60 and Courier.pay(job("food"), 1, 0, 10, false).xp == 20, "XP")
		-- Tip, streak, Job of the Day: the taxi's.
		local five = Courier.pay(job("express"), 5, 5, 10, true)
		assert(five.coins == math.floor(280 * 1.5 * 1.5 * 2 + 0.5), `five stars, streak 5, daily: {five.coins}`)
		-- Hot food: piping for the first quarter of the clock, cold at the end.
		assert(Courier.heat(10, 100) == 1 and Courier.heat(100, 100) == 0 and math.abs(Courier.heat(62.5, 100) - 0.5) < 1e-6, "heat")
	end)

	test("courier: ranks at 5..400 deliveries and their prizes (Kegan's table)", function()
		local p = Jobs.COURIER_PRIZES
		assert(p[2].gems == 25 and p[4].gems == 50 and p[6].gems == 75 and p[8].gems == 100 and p[9].gems == 150, "gems")
		assert(p[3].title == "Parcel Pro" and p[10].title == "Courier King", "titles")
		assert(p[5].light and p[7].skin == "expressstripe" and p[10].car == "parcelrocket", "gold rack, skin, van")
		assert(Jobs.titleOf(3, "courier") == "Parcel Pro" and Jobs.titleOf(10, "courier") == "Courier King" and Jobs.titleOf(3) == "City Cabbie", "titles by kind")
		local rec = Jobs.fresh()
		rec.courier = 50
		local due = Jobs.due(rec, function()
			return false
		end, "courier")
		local gems, title, light = 0, nil, nil
		for _, d in due do
			gems += d.prize.gems or 0
			title = d.prize.title or title
			light = d.prize.light or light
			assert(not d.prize.skin and not d.prize.car, "no skin or van before they're in the game")
		end
		assert(gems == 75 and title == "Parcel Pro" and light, `ranks 2-5: {gems} gems`)
		assert(#Jobs.due(rec, function()
			return false
		end, "taxi") == 0, "taxi prizes untouched")
	end)

	test("courier: records keep taxi and courier counts apart, and old saves load", function()
		local old = Jobs.clean({ taxi = 12, stars = 50, paid = 3 })
		assert(old.courier == 0 and old.cpaid == 1 and old.taxi == 12, "an old taxi-only save")
		local a = Jobs.clean({ taxi = 3, courier = 9, cstars = 40, cpaid = 2, cskin = true })
		local b = Jobs.clean({ taxi = 5, courier = 4, cstars = 60, cbest = 7 })
		local m = Jobs.merge(a, b)
		assert(m.taxi == 5 and m.courier == 9 and m.cstars == 60 and m.cpaid == 2 and m.cskin == true and m.cbest == 7, "merged")
		assert(Jobs.clean({ courier = -5, cpaid = 99 }).courier == 0 and Jobs.clean({ cpaid = 99 }).cpaid == 10, "clamped")
	end)

	test("courier: the depots stand at the post office and on Highvale's square, their kerbs on the street", function()
		local ds = Courier.depots()
		assert(#ds == 2 and ds[1].city == "meridian" and ds[2].city == "highvale", "two depots")
		local po
		for _, b in CityServices.buildings() do
			if b.id == "postoffice" then
				po = b
			end
		end
		local m = ds[1]
		-- (In front of the post office's door, facing out to the avenue, its kerb a few studs into the street.)
		local fx, fz = require("../src/shared/Metro").toWorld(po.u + po.front, po.v)
		assert(math.sqrt((m.x - fx) ^ 2 + (m.z - fz) ^ 2) < 8, "out of the post office's door")
		assert(CityStreets.at(m.cx, m.cz, 0), "Meridian's kerb spot is on the street")
		-- (The kerb spot's in front of the sign post, where the prompt is.)
		local ox, oz = math.sin(m.yaw), math.cos(m.yaw)
		local px, pz = m.x + oz * m.layout.post + ox * Jobs.POST_V, m.z - ox * m.layout.post + oz * Jobs.POST_V
		local kerbToPost = math.sqrt((m.cx - px) ^ 2 + (m.cz - pz) ^ 2)
		assert(kerbToPost > 3 and kerbToPost < 25, `kerb {kerbToPost} from the sign post`)
		-- (Inside the post office's lot, along its front: the board too.)
		for _, u in { m.layout.post, m.layout.board, m.layout.cage, m.layout.stack } do
			local wx, wz = m.x + oz * u, m.z - ox * u
			local _, wv = require("../src/shared/Metro").toCity(wx, wz)
			assert(math.abs(wv - po.v) < 163 - 3, `furniture at {u} inside the block`)
		end
		local h = ds[2]
		local cab = Jobs.ranks()[2]
		assert(math.sqrt((h.cx - cab.cx) ^ 2 + (h.cz - cab.cz) ^ 2) > 120, "away from Highvale's cab rank")
		assert(CityStreets.at(h.cx, h.cz, 0), "Highvale's kerb spot is on the street")
		-- The Warp row and the banner's place: at the depot.
		local p = Places.get("parcel")
		assert(p and p.warp, "a Warp row")
		assert(math.sqrt((p.x - m.x) ^ 2 + (p.z - m.z) ^ 2) < 3, "the place is at the depot")
		assert(Places.inside("parcel", m.x, m.z), "its banner covers the depot")
		local spot = Places.spot("parcel")
		assert(spot and CityStreets.at(spot.x, spot.z, 0), "the Warp spot's on the street")
	end)

	test("courier: the farms are on the Farm Loop and the GPS way reaches them and back", function()
		local farms = Jobs.farmStops()
		assert(#farms >= 2, `farms: {#farms}`)
		for _, f in farms do
			assert(Jobs.cityAt(f.cx, f.cz) == "farm", `{f.key} on the farm roads`)
			assert(Jobs.stop(f.key) == f, "found by key")
			-- From Highvale's depot and from Meridian's, out to the farm.
			for _, d in Courier.depots() do
				local w = Jobs.way(d.cx, d.cz, f)
				assert(#w > 10, `way {d.id} -> {f.key}: {#w}`)
				local last = w[#w]
				assert(math.abs(last[1] - f.cx) < 1 and math.abs(last[3] - f.cz) < 1, "ends at the farm's spot")
				-- (No jumps: the line runs along roads.)
				for k = 2, #w - 1 do
					local gap = math.sqrt((w[k][1] - w[k - 1][1]) ^ 2 + (w[k][3] - w[k - 1][3]) ^ 2)
					assert(gap < 420, `{d.id} -> {f.key}: a {math.floor(gap)} stud jump at {k}`)
				end
			end
			-- And back to a Highvale shop.
			local back = Jobs.way(f.cx, f.cz, Courier.depots()[2] :: any)
			assert(#back > 5, `back from {f.key}`)
		end
	end)

	local function rand(seed)
		local x = seed
		return function(n)
			x = (x * 1103515245 + 12345) % 2147483648
			return (x // 65536) % n + 1
		end
	end

	test("courier: every kind of delivery comes from the right place in both cities", function()
		local seen = {}
		for _, d in Courier.depots() do
			local r = rand(d.city == "meridian" and 5 or 9)
			for i = 1, 160 do
				local j = Courier.make(r, i, d.city, d.lx, d.lz, nil, nil)
				seen[`{d.city}:{j.twist}`] = true
				local from = Jobs.stop(j.from)
				assert(from, `{j.twist}: pickup {j.from}`)
				assert(j.limit > 0 and j.dist > 0 and j.item ~= "", `{j.twist}: clock, way and item`)
				if j.twist == "food" then
					assert(table.find(Courier.FOOD_KINDS, from.kind), `food from {from.kind}`)
					-- (Play-test 2026-12-24: burgers went from one burger bar to another.)
					assert(not table.find(Courier.FOOD_KINDS, Jobs.stop(j.to[1]).kind), `food to a {Jobs.stop(j.to[1]).kind}`)
				elseif j.twist == "freight" then
					assert(from.district == "seaport", "freight from the Seaport")
				elseif j.twist == "farm" then
					assert(from.city == "farm" and d.city == "highvale", "farm runs from a farm, on Highvale shifts")
					assert(table.find(Courier.MARKET_KINDS, Jobs.stop(j.to[1]).kind), "to the market")
				elseif j.twist == "parcel" then
					assert(#j.to >= 4 and #j.to <= 6 and j.any, `{#j.to} drops, any order`)
					local keys = {}
					for _, k in j.to do
						assert(not keys[k] and k ~= j.from, "different doors")
						keys[k] = true
					end
				else
					assert(#j.to == 1, "one drop")
				end
				for _, k in j.to do
					assert(Jobs.stop(k) and Jobs.stop(k).city ~= "farm", "drops are city doors")
				end
			end
		end
		for _, k in { "meridian:parcel", "meridian:food", "meridian:fragile", "meridian:express", "meridian:freight", "highvale:parcel", "highvale:food", "highvale:farm" } do
			assert(seen[k], `never made {k}`)
		end
		assert(not seen["highvale:freight"] and not seen["meridian:farm"], "freight is Meridian's, farm runs Highvale's")
	end)

	-- server/Jobs, driven like a player with a fake clock.
	local Server = require("../src/server/Jobs")
	local function newServer()
		local clock = 1000
		local paid = {}
		local r = rand(3)
		local deps = {
			data = {
				xpGain = function(_level, base)
					return base
				end,
			},
			pay = function(_uid, p)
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
			rand = r,
			clock = function()
				return clock
			end,
		}
		return Server.new(deps), paid, function(t)
			clock += t
		end
	end
	local UID = 9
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
	local function deliveryOf(kind, city)
		local d = if city == "highvale" then Courier.depots()[2] else Courier.depots()[1]
		for seed = 1, 3000 do
			local j = Courier.make(rand(seed), 1, d.city, d.lx, d.lz, nil, nil)
			if j.twist == kind then
				return j, d
			end
		end
		error(`no {kind} delivery in {city}`)
	end
	-- Starts a courier shift with this delivery handed out, picked up by driving through.
	local function begin(kind, city)
		local self, paid, tick = newServer()
		local j, d = deliveryOf(kind, city)
		assert(Server.start(self, UID, d.city, "courier"), "started")
		run(self, { x = d.cx, z = d.cz, speed = 0 }, 0.4, tick)
		local s = self.shifts[UID]
		assert(s.kind == "courier" and s.job and s.job.kind == "courier", "a delivery straight away")
		s.job, s.phase, s.k, s.offeredAt, s.done = j, "pickup", 1, 1000, {}
		-- (Through the spot at speed: grabbed.)
		local ev = run(self, atStop(j.from, 40), 0.2, tick)
		assert(has(ev, "picked"), `{kind}: grabbed driving through ({table.concat(ev, ",")})`)
		-- (Easing off after the grab, not a crash.)
		run(self, { x = d.cx, z = d.cz, speed = 20 }, 0.2, tick)
		run(self, { x = d.cx, z = d.cz, speed = 8 }, 0.2, tick)
		return self, paid, tick, j, d
	end
	local function dropAll(self, tick, j, order)
		local per = j.limit * 0.3 / #j.to
		local evs = {}
		for n, k in order or j.to do
			run(self, { x = 0, z = 0, speed = 30 }, 0, tick)
			tick(per)
			evs = run(self, atStop(k), 1.4, tick)
			if n < #j.to then
				assert(has(evs, "stop"), `{j.twist}: drop {n}`)
			end
		end
		return evs
	end

	test("courier: every kind of delivery drives end to end and pays five stars", function()
		for _, e in { { "parcel", "meridian" }, { "food", "meridian" }, { "fragile", "meridian" }, { "express", "meridian" }, { "freight", "meridian" }, { "farm", "highvale" }, { "parcel", "highvale" } } do
			local self, paid, tick, j = begin(e[1], e[2])
			local evs = dropAll(self, tick, j)
			assert(has(evs, "done"), `{e[1]}: done ({table.concat(evs, ",")})`)
			local got = Server.finish(self, UID, 10, "Tester")
			assert(got and got.kind == "courier", `{e[1]}: paid`)
			assert(got.stars == 5, `{e[1]}: {got.stars} stars ({got.took} of {j.limit} s, {#j.to} drops)`)
			assert(got.item == j.item, "the item on the prize card")
			local want = Courier.pay(j, 5, 0, 10, false, { drops = #j.to, ontime = true, heat = got.heat, cracks = 0 })
			assert(got.coins == want.coins and paid[1].coins == want.coins, `{e[1]}: {got.coins}, want {want.coins}`)
			assert(Server.record(self, UID).courier == 1 and Server.record(self, UID).taxi == 0, "counted as a delivery")
			if e[1] == "food" then
				assert(got.heat and got.heat > 0.6, `arrived hot: {got.heat}`)
			end
		end
	end)

	test("courier: a parcel route's drops go in any order", function()
		local self, _, tick, j = begin("parcel", "meridian")
		local rev = {}
		for k = #j.to, 1, -1 do
			table.insert(rev, j.to[k])
		end
		local evs = dropAll(self, tick, j, rev)
		assert(has(evs, "done"), "done in reverse order")
		local got = Server.finish(self, UID, 10)
		assert(got and got.drops == #j.to and got.of == #j.to and not got.late, "all drops, on time")
		-- The same door twice doesn't count twice.
		self, _, tick, j = begin("parcel", "meridian")
		run(self, atStop(j.to[1]), 1.4, tick)
		run(self, { x = 0, z = 0, speed = 30 }, 0.4, tick)
		local ev = run(self, atStop(j.to[1]), 1.4, tick)
		assert(not has(ev, "stop") and not has(ev, "done"), "a drop's made once")
	end)

	test("courier: a route out of time pays the drops made; others out of time pay nothing", function()
		local self, paid, tick, j, d = begin("parcel", "meridian")
		tick(j.limit * 0.3)
		run(self, atStop(j.to[1]), 1.4, tick)
		run(self, { x = 0, z = 0, speed = 30 }, 0.4, tick)
		tick(j.limit * 0.3)
		run(self, atStop(j.to[2]), 1.4, tick)
		local ev = run(self, { x = d.cx, z = d.cz, speed = 30 }, j.limit, tick)
		assert(has(ev, "done") and not has(ev, "late"), "ran out: paid for the drops made")
		local got = Server.finish(self, UID, 10)
		assert(got and got.late and got.drops == 2 and got.stars == 1, "two drops, one star")
		assert(got.coins == Courier.pay(j, 1, 0, 10, false, { drops = 2, ontime = false }).coins, "0.35 a drop, no bonus")
		assert(self.shifts[UID].streak == 0, "the streak's gone")
		-- Express out of time: nothing.
		self, paid, tick, j, d = begin("express", "meridian")
		ev = run(self, { x = d.cx, z = d.cz, speed = 30 }, j.limit + 1, tick)
		assert(has(ev, "late") and #paid == 0, "express late: no pay")
	end)

	test("courier: a fragile load cracks with each bump and breaks at the third", function()
		local self, paid, tick, j = begin("fragile", "meridian")
		local ev = {}
		for n = 1, 3 do
			run(self, { x = 0, z = 0, speed = 50 }, 0.4, tick)
			ev = run(self, { x = 0, z = 0, speed = 5 }, 0.2, tick)
			assert(has(ev, "bump"), `crack {n}`)
			if n < 3 then
				assert(not has(ev, "broke"), "not broken yet")
				tick(2)
			end
		end
		assert(has(ev, "broke") and self.shifts[UID].job == nil and #paid == 0, "broken: no pay")
		-- Two cracks: paid less.
		self, paid, tick, j = begin("fragile", "meridian")
		for _ = 1, 2 do
			run(self, { x = 0, z = 0, speed = 50 }, 0.4, tick)
			run(self, { x = 0, z = 0, speed = 5 }, 0.2, tick)
			tick(2)
		end
		tick(j.limit * 0.2)
		run(self, atStop(j.to[1]), 1.4, tick)
		local got = Server.finish(self, UID, 10)
		assert(got and got.cracks == 2 and got.stars == 3, `two cracks: {got and got.stars} stars`)
		assert(got.coins == Courier.pay(j, 3, 0, 10, false, { cracks = 2 }).coins, "0.6 units off")
	end)

	test("courier: cold food pays less; pickups wait for you; a teleported drop isn't believed", function()
		local self, _, tick, j = begin("food", "meridian")
		tick(j.limit * 0.9)
		run(self, atStop(j.to[1]), 1.4, tick)
		local got = Server.finish(self, UID, 10)
		assert(got and got.heat < 0.2, `cold: {got and got.heat}`)
		-- A parcel doesn't get tired of waiting.
		local self2, _, tick2 = newServer()
		local d = Courier.depots()[1]
		Server.start(self2, UID, d.city, "courier")
		run(self2, { x = d.cx, z = d.cz, speed = 0 }, 0.4, tick2)
		local ev = run(self2, { x = d.cx, z = d.cz, speed = 0 }, Server.PICK_WAIT + 5, tick2)
		assert(not has(ev, "gone") and self2.shifts[UID].phase == "pickup", "still waiting")
		-- Too quick.
		local self3, paid3, tick3, j3 = begin("express", "meridian")
		j3.dist = 6000
		run(self3, atStop(j3.to[1]), 1.4, tick3)
		assert(Server.finish(self3, UID, 10) == nil and #paid3 == 0, "too quick: not paid")
	end)

	test("courier: rank 2's gems at the fifth delivery, the TOP COURIER board apart from TOP CABBIE", function()
		local self, paid, tick, j = begin("express", "meridian")
		local rec = Server.record(self, UID)
		rec.courier = 4
		tick(j.limit * 0.3)
		run(self, atStop(j.to[1]), 1.4, tick)
		local got = Server.finish(self, UID, 10, "Parcel Pat")
		assert(got and got.ranked == 2 and got.rankGems == 25 and paid[#paid].gems == 25, "rank 2: 25 gems")
		assert(Server.record(self, UID).courier == 5 and Server.record(self, UID).cpaid == 2 and Server.record(self, UID).paid == 1, "courier rank paid, taxi's untouched")
		local top = Server.top(self, "courier")
		assert(#top == 1 and top[1].name == "Parcel Pat" and top[1].stars == got.stars, "on TOP COURIER")
		assert(#Server.top(self) == 0, "not on TOP CABBIE")
	end)
end
