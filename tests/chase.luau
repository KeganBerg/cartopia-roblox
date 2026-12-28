--!nocheck
-- shared/Chase: police chases' rules and prizes (Kegan's approved numbers, 2026-12-23) and the
-- police cars' streets and routes in Velora City and Downtown Highvale.
return function(test)
	local Chase = require("../src/shared/Chase")
	local CityStreets = require("../src/shared/CityStreets")

	test("chase: the prizes are Kegan's table at level 10, and grow with level like the side quests", function()
		local want = { { 400, 30, 0 }, { 1000, 50, 0 }, { 1800, 90, 0 }, { 3200, 140, 0 }, { 6000, 220, 15 } }
		for stars, w in want do
			local p = Chase.pay(stars, 10)
			assert(p.coins == w[1], `{stars} stars: {p.coins} coins, want {w[1]}`)
			assert(p.xp == w[2], `{stars} stars: {p.xp} xp`)
			assert(p.gems == w[3], `{stars} stars: {p.gems} gems`)
		end
		assert(Chase.pay(1, 1).coins < Chase.pay(1, 10).coins and Chase.pay(1, 10).coins < Chase.pay(1, 30).coins, "grows with level")
		-- (Out of range is clamped, never more than five stars' worth.)
		assert(Chase.pay(9, 10).coins == 6000 and Chase.pay(0, 10).coins == 400, "clamped")
	end)

	test("chase: titles come at the first three- and five-star escapes, the Vandal after ten fives", function()
		local r = Chase.fresh()
		local got
		r, got = Chase.escape(r, 2, 0)
		assert(got == nil and r.title == 0, "two stars: no title")
		r, got = Chase.escape(r, 3, 0)
		assert(got == 1 and Chase.TITLES[r.title] == "Getaway Driver", "three stars: Getaway Driver")
		r, got = Chase.escape(r, 4, 0)
		assert(got == nil, "nothing new at four")
		r, got = Chase.escape(r, 5, 72)
		assert(got == 2 and Chase.TITLES[Chase.titleOf(r)] == "Most Wanted" and r.best5 == 72, "five stars: Most Wanted")
		r, got = Chase.escape(r, 3, 0)
		assert(got == nil and r.title == 2, "a lower title never replaces a higher one")
		for _ = 1, 8 do
			assert(not Chase.carDue(r), "not yet")
			r = Chase.escape(r, 5, 10)
		end
		assert(r.fives == 9 and not Chase.carDue(r), "nine fives")
		r = Chase.escape(r, 5, 10)
		assert(Chase.carDue(r), "ten fives: the Vandal")
		r.car = true
		assert(not Chase.carDue(r), "only once")
		assert(r.escapes == 14 and r.best5 == 72, "counts")
	end)

	test("chase: records are cleaned", function()
		local r = Chase.clean({ escapes = -3, fives = "x", busts = 2.7, title = 99, best5 = 1e12, car = "yes" })
		assert(r.escapes == 0 and r.fives == 0 and r.busts == 2 and r.title == #Chase.TITLES and r.best5 == 86400 and r.car == nil, "cleaned")
		assert(Chase.clean(nil).escapes == 0, "nil")
	end)

	test("chase: stars can't come faster than the server allows", function()
		assert(Chase.mostStars(0) == 1, "one at the start")
		assert(Chase.mostStars(Chase.MIN_STAR * 2) == 3, "a star per MIN_STAR")
		assert(Chase.mostStars(1000) == Chase.MAX, "never past five")
		assert(Chase.cops(5, true) == Chase.PHONE_MOST and Chase.cops(5, false) == 5 and Chase.cops(1, true) == 1, "cops")
		assert(Chase.copTop(100, 1) > 100 and Chase.copTop(100, 5) < 150, "a boost gets you away")
	end)

	-- How many seconds of being held fill the bar at `stars`.
	local function seconds(stars: number, foot: boolean): number
		local f, t = 0, 0
		while f < 1 do
			f = Chase.bust(f, true, stars, foot, 0.1)
			t += 0.1
		end
		return t
	end

	test("chase: a bust takes an officer holding you for seconds, and breaking free empties the bar", function()
		for stars = 1, Chase.MAX do
			local car, foot = seconds(stars, false), seconds(stars, true)
			assert(car >= 4 and foot >= 2.5 and foot < car, `{stars} stars: {car} s in the car, {foot} s on foot`)
			assert(stars == 1 or car < seconds(stars - 1, false), "quicker with each star")
		end
		local f = Chase.bust(0.9, false, 5, true, Chase.BREAK_TIME / 2)
		assert(f < 0.5 and Chase.bust(f, false, 5, true, Chase.BREAK_TIME) == 0, "breaking free empties it in about a second")
		assert(Chase.BUST_GRACE >= 5 and Chase.BUST_TIME >= 5, "never straight away, by the police or a player cop")
	end)

	test("chase: officers outrun a walk (16) but never a sprint (26)", function()
		for stars = 1, Chase.MAX do
			local v = Chase.officerSpeed(stars)
			assert(v > 16 and v < 26, `{stars} stars: {v}`)
		end
	end)

	test("chase: more stars take longer to lose, and a searching police car sees ahead, not behind", function()
		assert(Chase.loseTime(1) == Chase.LOSE_TIME and Chase.loseTime(5) == Chase.LOSE_TIME + 4 * Chase.LOSE_MORE, "lose times")
		assert(Chase.spots(0, 150, 0, 1), "150 studs ahead: seen")
		assert(not Chase.spots(0, -150, 0, 1) and not Chase.spots(150, 0, 0, 1), "behind and to the side: not")
		assert(Chase.spots(0, -30, 0, 1), "right behind it: seen")
		assert(not Chase.spots(0, Chase.SEARCH_SEE + 5, 0, 1), "too far ahead: not")
	end)

	test("chase: every street point is on a street, and toStreet always lands on one", function()
		for _, d in CityStreets.ALL do
			local hits = 0
			local x0, x1, z0, z1 = d.xs[1] - 200, d.xs[#d.xs] + 200, d.zs[1] - 200, d.zs[#d.zs] + 200
			for k = 1, 400 do
				local x = x0 + (x1 - x0) * ((k * 0.6180339) % 1)
				local z = z0 + (z1 - z0) * ((k * 0.4142135) % 1)
				local sx, sz = Chase.toStreet(d, x, z)
				assert(Chase.onStreet(d, sx, sz), `{d.name}: ({x}, {z}) -> ({sx}, {sz}) not on a street`)
				if Chase.onStreet(d, x, z) then
					hits += 1
					assert(sx == x and sz == z, "a street point stays put")
				end
			end
			assert(hits > 10 and hits < 390, `{d.name}: streets and blocks both found ({hits})`)
			-- A block's middle is never on a street.
			local bx, bz = CityStreets.block(d, 2, 2)
			assert(not Chase.onStreet(d, bx, bz), `{d.name}: a block's middle isn't a street`)
		end
	end)

	test("chase: routes run crossing to crossing along open streets and end at the goal", function()
		for _, d in CityStreets.ALL do
			local x0, z0 = d.xs[1], d.zs[1]
			local x1, z1 = d.xs[#d.xs], d.zs[#d.zs]
			local r = Chase.route(d, x0, z0, x1 - 40, z1)
			assert(#r >= 2, `{d.name}: a route`)
			local last = r[#r]
			assert(math.abs(last[1] - (x1 - 40)) < 1 and math.abs(last[2] - z1) < 1, `{d.name}: ends at the goal`)
			-- Each leg runs along one street (shares x or z with the next), and every point is on one.
			for k = 1, #r - 1 do
				local a, b = r[k], r[k + 1]
				assert(math.abs(a[1] - b[1]) < 1 or math.abs(a[2] - b[2]) < 1, `{d.name}: leg {k} runs along a street`)
				assert(Chase.onStreet(d, a[1], a[2]), `{d.name}: point {k} on a street`)
				-- (Its middle too: no leg crosses a block.)
				assert(Chase.onStreet(d, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2), `{d.name}: leg {k}'s middle on a street`)
			end
		end
	end)

	test("chase: from a street across the way, the route turns at the crossing first", function()
		local d = CityStreets.MERIDIAN
		local x0, z0 = d.xs[10] - 87, d.zs[2] + 9
		local r = Chase.route(d, x0, z0, d.xs[10] + 6, d.zs[3] + 140)
		assert(r[1][1] == d.xs[10] and r[1][2] == d.zs[2], `turns at the crossing first, not {r[1][1]},{r[1][2]}`)
	end)

	-- server/Chase: what it takes from the client, and what it pays.
	local Server = require("../src/server/Chase")
	local function newServer()
		local clock = 0
		local paid = {}
		local deps = {
			towns = nil,
			data = {
				carDef = function(id)
					return if id == "vandal" or id == "pdcruiser" then { colors = { "#111111" } } else nil
				end,
				xpGain = function(_level, base)
					return base
				end,
			},
			pay = function(userId, p)
				table.insert(paid, { userId = userId, p = p })
				return true
			end,
			week = function()
				return "2026-W52"
			end,
			clock = function()
				return clock
			end,
		}
		return Server.new(deps), paid, function(t)
			clock += t
		end
	end
	-- A point on Velora's streets.
	local M = CityStreets.MERIDIAN
	local mx, mz = CityStreets.toWorld(M, M.xs[3], M.zs[3])

	test("chase server: stars come one at a time, never faster than the rules", function()
		local s, _, wait = newServer()
		assert(not Server.start(s, 1, 0, 0) or CityStreets.at(0, 0, Chase.GIVE_UP), "only in or by a city")
		assert(Server.start(s, 1, mx, mz), "starts on Velora's streets")
		assert(not Server.star(s, 1, 2), "no second star straight away")
		wait(Chase.MIN_STAR)
		assert(Server.star(s, 1, 2), "a second star after MIN_STAR")
		assert(not Server.star(s, 1, 4), "never skipping a star")
		assert(not Server.star(s, 1, 2), "nor the same one again")
	end)

	test("chase server: an escape pays the stars' bounty once, a quick one or a repeat pays nothing", function()
		local s, paid, wait = newServer()
		Server.start(s, 7, mx, mz)
		wait(3)
		assert(Server.escape(s, 7, 10, "A") == nil, "too quick to have lost them")
		wait(Chase.MIN_STAR * 2)
		Server.star(s, 7, 2)
		wait(Chase.LOSE_TIME)
		local got = Server.escape(s, 7, 10, "A")
		assert(got and got.stars == 2 and got.coins == 1000 and got.xp == 50 and got.gems == 0, "two stars at level 10")
		assert(#paid == 1 and paid[1].p.coins == 1000, "paid once")
		assert(Server.escape(s, 7, 10, "A") == nil, "no chase, no second pay")
		Server.start(s, 7, mx, mz)
		wait(Chase.LOSE_TIME)
		assert(Server.escape(s, 7, 10, "A") == nil, "escapes are ESCAPE_GAP apart")
	end)

	test("chase server: busted pays nothing and counts; first three and five star escapes give titles", function()
		local s, paid, wait = newServer()
		Server.start(s, 9, mx, mz)
		wait(20)
		Server.busted(s, 9)
		assert(#paid == 0 and Server.record(s, 9).busts == 1, "busted: nothing paid, counted")
		Server.start(s, 9, mx, mz)
		for n = 2, 3 do
			wait(Chase.MIN_STAR)
			assert(Server.star(s, 9, n), `star {n}`)
		end
		wait(Chase.LOSE_TIME + Chase.ESCAPE_GAP)
		local got = Server.escape(s, 9, 10, "B")
		assert(got and got.title == "Getaway Driver", "first three star escape: GETAWAY DRIVER")
		wait(Chase.ESCAPE_GAP)
		Server.start(s, 9, mx, mz)
		for n = 2, 5 do
			wait(Chase.MIN_STAR)
			assert(Server.star(s, 9, n), `star {n}`)
		end
		wait(30)
		got = Server.escape(s, 9, 10, "B")
		assert(got and got.title == "Most Wanted" and got.gems == 15 and got.coins == 6000, "five stars: MOST WANTED, 15 gems")
		assert(got and math.floor(got.five) == 30, "30 s at five stars")
		local top = Server.top(s)
		assert(#top == 1 and top[1].name == "B" and top[1].secs == 30, "on this week's board")
	end)

	test("chase server: the Vandal comes with the tenth five star escape, once", function()
		local s, paid, wait = newServer()
		local cars = 0
		for i = 1, 11 do
			wait(Chase.ESCAPE_GAP + 1)
			Server.start(s, 5, mx, mz)
			for n = 2, 5 do
				wait(Chase.MIN_STAR)
				Server.star(s, 5, n)
			end
			wait(Chase.LOSE_TIME)
			local got = Server.escape(s, 5, 10, "C")
			assert(got, `escape {i}`)
			if got.car then
				cars += 1
				assert(i == 10 and got.car == "vandal", `the Vandal on the tenth, not the {i}th`)
			end
		end
		assert(cars == 1, "once")
		assert(paid[10].p.car == "vandal" and paid[11].p.car == nil, "paid with the tenth only")
	end)

	test("chase: a police car driving into the player isn't their crime", function()
		assert(Chase.own(0, 0, 10, 0, 90) == 0, "parked, and hit")
		assert(Chase.own(-60, 0, 10, 0, 40) == 0, "hit from behind, driving away from it")
		assert(Chase.crime("cop", Chase.own(18, 0, 10, 0, 100)) == 0, "a head-on that was nearly all theirs")
		assert(Chase.crime("cop", Chase.own(75, 0, 10, 0, 119)) == 1, "driving flat out into one is")
		assert(Chase.own(75, 0, 10, 0, 30) == 30, "never more than the bump was")
	end)

	test("chase: the police let knocks go and only come for real crimes", function()
		assert(Chase.crime("ram", 45) == 0 and Chase.crime("walker", 20) == 0 and Chase.crime("cop", 15) == 0, "knocks are nothing")
		for _, kind in { "ram", "walker" } do
			assert(Chase.crime(kind, 200) < 1, `one {kind} is never enough`)
			assert(Chase.crime(kind, 100) * 3 - Chase.CALM * 10 >= 1, `three {kind}s in ten seconds are`)
		end
		assert(Chase.crime("cop", 30) == 0.5 and Chase.crime("cop", 60) == 1, "ramming a police car hard is")
		assert(Chase.crime("redlight", 100) == 0, "anything else isn't one")
	end)

	-- A wanted player's car and a cop's, `gap` studs apart.
	local function cars(gap: number, speed: number)
		return { { id = 1, x = mx + gap, z = mz, speed = 30 } }, { { id = 2, x = mx, z = mz, speed = speed } }
	end

	test("chase server: a player cop busts a wanted player who stops beside them, for half the bounty", function()
		local s, paid, wait = newServer()
		assert(Server.duty(s, 1, true), "on duty")
		Server.start(s, 2, mx, mz)
		for n = 2, 3 do
			wait(Chase.MIN_STAR)
			Server.star(s, 2, n)
		end
		wait(Chase.ARREST_MIN)
		local cops, wanted = cars(10, 40)
		assert(#Server.watch(s, cops, wanted, 1) == 0 and not s.busting[2], "driving fast: no bar")
		cops, wanted = cars(Chase.BUST_NEAR + 5, 0)
		assert(#Server.watch(s, cops, wanted, 1) == 0 and not s.busting[2], "too far: no bar")
		cops, wanted = cars(10, 2)
		local done = {}
		for _ = 1, math.ceil(Chase.BUST_TIME / 0.5) + 1 do
			for _, d in Server.watch(s, cops, wanted, 0.5) do
				table.insert(done, d)
			end
		end
		assert(#done == 1 and done[1].cop == 1 and done[1].target == 2, "busted once the bar fills")
		local got = Server.arrest(s, 1, 2, 10, "Robber")
		assert(got and got.paid and got.coins == 900 and got.stars == 3 and got.gems == 0, "half of 1,800 at level 10")
		assert(got and got.xp == 45, "half the XP")
		assert(#paid == 1 and paid[1].userId == 1, "the game pays the cop")
		assert(s.live[2] == nil and Server.record(s, 2).busts == 1, "the wanted player's chase ends busted")
		assert(Server.record(s, 1).arrests == 1, "counted for the cop")
	end)

	test("chase server: cops only bust wanted players, can't go on duty wanted, and farming pays once", function()
		local s, paid, wait = newServer()
		Server.start(s, 1, mx, mz)
		assert(not Server.duty(s, 1, true), "no duty while wanted")
		Server.stop(s, 1)
		assert(Server.duty(s, 1, true), "on duty")
		local cops, wanted = cars(5, 0)
		assert(#Server.watch(s, cops, wanted, 5) == 0, "not wanted: never busted")
		Server.start(s, 2, mx, mz)
		assert(#Server.watch(s, cops, wanted, 5) == 0, "a chase only just begun can't be busted yet")
		wait(Chase.ARREST_MIN)
		assert(#Server.watch(s, cops, wanted, 5) == 1, "now it can")
		assert(Server.arrest(s, 1, 2, 10, "A").paid, "paid")
		wait(Chase.ARREST_GAP + 1)
		Server.start(s, 2, mx, mz)
		wait(Chase.ARREST_MIN)
		local again = Server.arrest(s, 1, 2, 10, "A")
		assert(again and not again.paid and s.live[2] == nil, "the same player again soon: busted, not paid")
		assert(#paid == 1, "paid once")
		Server.duty(s, 1, false)
		Server.start(s, 3, mx, mz)
		wait(Chase.ARREST_MIN)
		assert(Server.arrest(s, 1, 3, 10, "B") == nil, "off duty: no bust")
	end)

	test("chase server: TOP COP at the tenth bust, the Velora PD Cruiser at the 25th, once", function()
		local s, paid, wait = newServer()
		Server.duty(s, 1, true)
		local titles, cruisers = 0, 0
		for i = 1, 26 do
			local robber = 100 + i
			Server.start(s, robber, mx, mz)
			wait(Chase.ARREST_GAP + 1)
			local got = Server.arrest(s, 1, robber, 10, "R")
			assert(got and got.paid, `bust {i} paid`)
			if got.title then
				titles += 1
				assert(i == Chase.COP_TITLE_AT and got.title == "Top Cop", "TOP COP on the tenth")
			end
			if got.car then
				cruisers += 1
				assert(i == Chase.CRUISER_AT and got.car == "pdcruiser", "the cruiser on the 25th")
			end
		end
		assert(titles == 1 and cruisers == 1, "each once")
		assert(Chase.clean(Server.record(s, 1)).arrests == 26 and Chase.clean({ arrests = 3, topCop = true }).topCop, "kept in the record")
	end)
end
