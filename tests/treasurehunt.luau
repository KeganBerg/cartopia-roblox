--!nocheck
-- Tests for the Daily Treasure Hunt (shared/TreasureHunt, shared/TreasureSpots, server/
-- TreasureHunt; Kegan's approved plan and prizes, 2026-12-23): every dig spot is open ground
-- (never a road, rock, water, a building, a secret's way in or a hub attraction) and reachable on
-- foot, the same spot for everyone each day with no repeat for 60 days, the circle always holds the
-- spot, the chest odds and the 7-day streak, the once-ever milestones, and the server's dig: on
-- foot and close only, one chest a day even across two servers, the record moved before paying.

local Hunt = require("../src/shared/TreasureHunt")
local Spots = require("../src/shared/TreasureSpots")
local Server = require("../src/server/TreasureHunt")
local Landscape = require("../src/shared/Landscape")
local Places = require("../src/shared/Places")
local RoadClear = require("../src/shared/RoadClear")
local MeadowLand = require("../src/shared/MeadowLand")

local DAY0 = Hunt.dayOf(os.time())

-- An in-memory DataStore shared by "servers" (UpdateAsync-style: fn sees the stored copy).
local function store()
	local data = {}
	return {
		data = data,
		read = function(key)
			return data[key]
		end,
		update = function(key, fn)
			local new = fn(data[key])
			if new ~= nil then
				data[key] = new
			end
			return true
		end,
	}
end

local function server(st, clock, rolls)
	local paid = {}
	local caught = {}
	local s = Server.new({
		now = function()
			return clock.t
		end,
		random = function()
			return table.remove(rolls, 1) or 0
		end,
		read = st.read,
		update = st.update,
		ready = function()
			return true
		end,
		pay = function(userId, gift, tag, tier)
			table.insert(paid, { userId = userId, gift = gift, tag = tag, tier = tier.id })
			return true
		end,
		catchup = function(userId, rec)
			table.insert(caught, rec.total)
		end,
	})
	return s, paid, caught
end

return function(test)
	test("60 dig spots, each id once, with both clues", function()
		assert(#Spots == 60, `60 spots, got {#Spots}`)
		local seen = {}
		local kinds = {}
		for _, s in Spots do
			assert(type(s.id) == "string" and not seen[s.id], `id once: {s.id}`)
			seen[s.id] = true
			kinds[s.kind] = (kinds[s.kind] or 0) + 1
			assert(type(s.x) == "number" and type(s.y) == "number" and type(s.z) == "number", `${s.id} position`)
			assert(type(s.clue1) == "string" and #s.clue1 > 10 and type(s.clue2) == "string" and #s.clue2 > 10, `{s.id} clues`)
			assert(not string.find(s.clue1 .. s.clue2, "·", 1, true), `{s.id}: no middle dots`)
		end
		-- Spread over the world: farms, fields, the lake, camps, the Hub's meadow, the cities.
		for _, k in { "farm", "field", "lake", "camp", "meadow", "park", "highvale" } do
			assert((kinds[k] or 0) >= 2, `some {k} spots: {kinds[k] or 0}`)
		end
	end)

	test("every countryside spot is open ground, every farm spot clear of the yard's things", function()
		local farms = {}
		for _, f in Landscape.FARMS do
			farms[f.seed] = f
		end
		for _, s in Spots do
			if s.kind == "lake" or s.kind == "camp" or s.kind == "field" then
				assert(Hunt.openGround(s.x, s.z), `{s.id} open ground`)
			elseif s.kind == "farm" then
				assert(Hunt.openGround(s.x, s.z, true), `{s.id} open ground in its yard`)
				local f = farms[s.farm]
				assert(f, `{s.id}: its farm`)
				local dx, dz = s.x - f.x, s.z - f.z
				local u, v = dx * f.ax + dz * f.az, dx * f.ox + dz * f.oz
				assert(Hunt.farmClear(f, u, v), `{s.id} clear of the farm's things`)
			elseif s.kind == "meadow" then
				assert(Hunt.meadowClear(s.x, s.z), `{s.id} open meadow`)
				assert(not RoadClear.blocked(s.x, s.z, 6), `{s.id} off every road and hub attraction`)
			end
			-- Never underground, never in a tunnel, never by a secret's way in.
			assert(not Places.underground(s.x, s.y, s.z), `{s.id} above ground`)
			for _, sec in Places.SECRETS do
				local ok, at = pcall(Places.secretSpot, sec.id)
				if ok and at and not (sec.deep or sec.plain) then
					assert((at.x - s.x) ^ 2 + (at.z - s.z) ^ 2 >= 200 * 200, `{s.id} away from {sec.id}`)
				end
			end
			-- Not on Captain Ivy's stand.
			assert(not Hunt.standCovers(s.x, s.z, 20), `{s.id} off the stand`)
		end
	end)

	test("the countryside spots stand on the land's own ground (y), above the lake", function()
		for _, s in Spots do
			if not s.city and s.kind ~= "meadow" then
				local g = Landscape.sample(s.x, s.z)
				assert(math.abs(g.h - s.y) < 1.5, `{s.id}: y {s.y} vs ground {g.h}`)
				assert(g.lake >= 1.15, `{s.id} out of the water`)
			end
		end
	end)

	test("the same spot for everyone each day, each spot once in 60 days", function()
		local seen = {}
		for d = DAY0, DAY0 + 59 do
			local s = Hunt.spotFor(d)
			assert(s == Hunt.spotFor(d), "same spot")
			assert(not seen[s.id], `{s.id} twice in 60 days`)
			seen[s.id] = true
		end
		assert(Hunt.spotFor(DAY0) == Hunt.spotFor(DAY0 + 60), "the cycle repeats after 60 days")
		-- No two days in a row in the same area kind of place... at least not the same spot.
		for d = DAY0, DAY0 + 200 do
			assert(Hunt.spotFor(d) ~= Hunt.spotFor(d + 1), "a new spot every day")
		end
	end)

	test("today's circle (and the smaller one) always holds the spot, not at its middle", function()
		for d = DAY0, DAY0 + 59 do
			local s = Hunt.spotFor(d)
			for _, small in { false, true } do
				local cx, cz, r = Hunt.area(d, small)
				local dist = math.sqrt((cx - s.x) ^ 2 + (cz - s.z) ^ 2)
				assert(dist <= r * 0.65, `{s.id} inside its circle: {dist} of {r}`)
				assert(dist >= r * 0.2, `{s.id} not at the middle: {dist}`)
				assert(Hunt.inArea(d, s.x, s.z, small), "inArea")
			end
			local _, _, big = Hunt.area(d)
			local _, _, little = Hunt.area(d, true)
			assert(little < big, "the hint's circle is smaller")
		end
	end)

	test("the days turn at midnight UTC, the clock reads well", function()
		local t = DAY0 * 86400
		assert(Hunt.dayOf(t) == DAY0 and Hunt.dayOf(t - 1) == DAY0 - 1, "midnight")
		assert(Hunt.untilNext(t + 3600) == 86400 - 3600, "till the next map")
		assert(Hunt.clock(65) == "1:05", `clock: {Hunt.clock(65)}`)
		assert(Hunt.compass(0, -10) == "north" and Hunt.compass(10, 0) == "east" and Hunt.compass(-5, 5) == "south-west", "compass")
	end)

	test("chest odds are Kegan's 60/28/10/2, a 7th day in a row is Gold or better", function()
		local sum = 0
		for _, t in Hunt.TIERS do
			sum += t.chance
		end
		assert(sum == 100, "chances add to 100")
		assert(Hunt.tier("wooden").chance == 60 and Hunt.tier("silver").chance == 28 and Hunt.tier("gold").chance == 10 and Hunt.tier("diamond").chance == 2, "the table")
		local n = { wooden = 0, silver = 0, gold = 0, diamond = 0 }
		for i = 0, 9999 do
			n[Hunt.rollTier(i / 10000, 1).id] += 1
		end
		assert(n.wooden == 6000 and n.silver == 2800 and n.gold == 1000 and n.diamond == 200, "exact split")
		for i = 0, 99 do
			local t = Hunt.rollTier(i / 100, 7)
			assert(t.id == "gold" or t.id == "diamond", `streak day: {t.id}`)
			assert(Hunt.rollTier(i / 100, 14).id ~= "wooden", "every 7th")
		end
		assert(Hunt.rollTier(0.99, 7).id == "diamond", "a Diamond stays Diamond")
		assert(Hunt.streakDay(7) and Hunt.streakDay(21) and not Hunt.streakDay(6), "streak days")
		-- The prizes as approved.
		local g = Hunt.tier("diamond").gift
		assert(g.crate == "gold" and g.potion == "super" and g.rolls == 10 and g.bucks == 75, "Diamond's gift")
		g = Hunt.tier("gold").gift
		assert(g.crate == "garage" and g.potion == "lucky" and g.bucks == 25, "Gold's gift")
	end)

	test("runs of days, milestones once each, the record round trip", function()
		local rec = Hunt.clean(nil)
		assert(rec.day == -1 and rec.total == 0, "fresh")
		assert(Hunt.nextRun(rec, DAY0) == 1, "first day")
		rec.day, rec.run = DAY0 - 1, 6
		assert(Hunt.nextRun(rec, DAY0) == 7, "a day in a row")
		rec.day = DAY0 - 2
		assert(Hunt.nextRun(rec, DAY0) == 1, "a missed day starts again")
		rec.day = DAY0
		assert(Hunt.nextRun(rec, DAY0) == nil and not Hunt.canToday(rec, DAY0), "dug today")
		local won, ms = Hunt.newMilestones(Hunt.clean({ total = 6, ms = 0 }), 7)
		assert(#won == 1 and won[1] == 1, "7 chests: the title")
		local again = Hunt.newMilestones(Hunt.clean({ total = 7, ms = ms }), 8)
		assert(#again == 0, "never twice")
		won = Hunt.newMilestones(Hunt.clean({ total = 49, ms = 3 }), 50)
		assert(#won == 1 and Hunt.MILESTONES[won[1]].car == "goldrush", "50: the car")
		local r = Hunt.clean({ day = DAY0, run = 3, best = 9, total = 40, ms = 3, open = DAY0, openAt = 12345 })
		local back = Hunt.decode(Hunt.encode(r))
		assert(back.day == DAY0 and back.run == 3 and back.best == 9 and back.total == 40 and back.open == DAY0 and back.openAt == 12345, "encode/decode")
		assert(Hunt.decode("nonsense") == nil or Hunt.decode("nonsense").total == 0, "bad text")
	end)

	test("the server digs only on foot, close, once a day, and pays once across two servers", function()
		local st = store()
		local clock = { t = DAY0 * 86400 + 3600 }
		local a, paidA = server(st, clock, { 0.1, 0.1, 0.1 })
		local b, paidB = server(st, clock, { 0.1 })
		local s = Hunt.spotFor(DAY0)
		local uid = 77
		assert(a:open(uid), "first open today")
		clock.t += 95
		local res, why = a:dig(uid, s.x + 30, s.y, s.z, false)
		assert(res == nil and why == "far", `far: {why}`)
		clock.t += 2
		res, why = a:dig(uid, s.x + 2, s.y, s.z + 2, true)
		assert(res == nil and why == "seated", `seated: {why}`)
		clock.t += 2
		res, why = a:dig(uid, s.x + 2, s.y + 20, s.z + 2, false)
		assert(res == nil and why == "far", "on a bridge over it")
		clock.t += 2
		res, why = a:dig(uid, s.x + 3, s.y + 1, s.z - 2, false)
		assert(res and not why, `dug: {why}`)
		assert(res.tier == "wooden" and res.run == 1 and res.total == 1, "a Wooden chest, day 1")
		assert(res.seconds and res.seconds >= 100 and res.seconds < 110, `Fastest Finders time: {res.seconds}`)
		assert(#paidA == 1 and paidA[1].gift.rolls == 3, "paid once")
		clock.t += 2
		res, why = a:dig(uid, s.x, s.y, s.z, false)
		assert(res == nil and why == "dug", "not twice")
		-- The same player on another server the same day (its record read fresh): nothing paid.
		clock.t += 2
		res, why = b:dig(uid, s.x, s.y, s.z, false)
		assert(res == nil and why == "dug", `second server: {why}`)
		assert(#paidB == 0, "never paid twice")
		-- Too quick in a row.
		local c = server(st, clock, {})
		c:dig(5, 0, 0, 0, false)
		local _, slow = c:dig(5, 0, 0, 0, false)
		assert(slow == "slow down", "a gap between digs")
	end)

	test("a 7-day run makes the 7th chest Gold, the 7th chest the title", function()
		local st = store()
		local clock = { t = DAY0 * 86400 + 600 }
		local rolls = {}
		for _ = 1, 20 do
			table.insert(rolls, 0.05) -- always a Wooden roll
		end
		local s, paid, caught = server(st, clock, rolls)
		local uid = 9
		local got
		for d = 0, 6 do
			local day = DAY0 + d
			clock.t = day * 86400 + 600
			s.recs[uid] = nil -- (a new visit each day)
			local sp = Hunt.spotFor(day)
			got = s:dig(uid, sp.x, sp.y, sp.z, false)
			assert(got, `day {d + 1} dug`)
		end
		assert(got.run == 7 and got.streak and got.tier == "gold", `7th day: {got.tier}`)
		assert(paid[7].tier == "gold" and paid[6].tier == "wooden", "paid a Gold chest on the 7th")
		assert(#got.milestones == 1 and Hunt.MILESTONES[got.milestones[1]].title == "Treasure Hunter", "the title")
		assert(caught[7] == 7, "milestone prizes handed over")
		-- A missed day starts the run again.
		local day = DAY0 + 8
		clock.t = day * 86400 + 600
		local sp = Hunt.spotFor(day)
		got = s:dig(uid, sp.x, sp.y, sp.z, false)
		assert(got.run == 1 and got.total == 8, "run starts again, total keeps")
	end)

	test("ten minutes inside the circle earns the smaller circle", function()
		local st = store()
		local clock = { t = DAY0 * 86400 + 600 }
		local s = server(st, clock, {})
		local uid = 3
		s:open(uid)
		local cx, cz = Hunt.area(DAY0)
		local earned = false
		for _ = 1, Hunt.HINT_AFTER / 2 + 1 do
			clock.t += 2
			if s:tick(uid, cx, cz, 2) then
				earned = true
			end
		end
		assert(earned and s:hinted(uid), "hinted")
		-- Outside it, time doesn't count.
		local s2 = server(store(), clock, {})
		s2:open(4)
		for _ = 1, Hunt.HINT_AFTER do
			assert(not s2:tick(4, cx + 5000, cz, 2), "outside doesn't count")
		end
	end)

	test("Captain Ivy's stand is kept clear of the meadow's things and off the roads", function()
		local st = Hunt.STAND
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, 0 } } do
			local x, z = st.x + c[1] * st.halfW, st.z + c[2] * st.halfD
			assert(not RoadClear.onGrid(x, z, 4) and not RoadClear.onCountry(x, z, 4), "off the roads")
			assert(MeadowLand.pathDistance(x, z, 40) > MeadowLand.PATH_HALF + 4, "off the paths")
			assert(RoadClear.blocked(x, z, 0), "kept clear by RoadClear")
		end
		for ix = 0, 3 do
			for iz = -1, 2 do
				for _, p in MeadowLand.cell(ix, iz, "winter") do
					assert(not Hunt.standCovers(p.x, p.z, 3), `{p.kind} on the stand`)
				end
			end
		end
		for _, s in MeadowLand.SPOTS do
			assert((s.x - st.x) ^ 2 + (s.z - st.z) ^ 2 > 60 * 60, `{s.kind} spot clear of the stand`)
		end
	end)
end
