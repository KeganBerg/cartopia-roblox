--!nocheck
-- Tests for Car of the Night at the After Dark meet (shared/CarOfTheNight, server/CarOfTheNight):
-- a car goes on show only at the meet, driven, stopped in the turntable's middle, one at a time;
-- the night's first show pays Kegan's show-off prize once; one 🔥 a player a night, never their own
-- car, only cars shown tonight; at dawn the most 🔥 wins (a tie: the car shown first; no 🔥: no
-- winner) and its owner is paid once, even if they've left; the fifth win brings SHOWSTOPPER;
-- every stand is clear of the meet's show cars and crowd.

local AD = require("../src/shared/AfterDark")
local COTN = require("../src/shared/CarOfTheNight")
local Server = require("../src/server/CarOfTheNight")

local function memoryStore()
	local saved = {}
	return {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, fn)
			saved[key] = fn(saved[key])
			return saved[key]
		end,
		saved = saved,
	}
end

local function newServer(store)
	local paid, titles = {}, {}
	local open = { town = true, events = true }
	store = store or memoryStore()
	local s = Server.new({
		plain = function()
			return store
		end,
		pay = function(uid, p)
			if not open.town then
				return false
			end
			table.insert(paid, { uid = uid, coins = p.coins, xp = p.xp, gems = p.gems })
			return true
		end,
		title = function(uid, name)
			if not open.events then
				return false
			end
			table.insert(titles, { uid = uid, name = name })
			return true
		end,
	})
	return s, paid, titles, store, open
end

-- A car stopped on tonight's turntable.
local function onStand(spot, dx, model)
	local x, z = COTN.standAt(spot, AD.layout(spot))
	return { x = x + (dx or 0), z = z, speed = 0, driving = true, model = model or "scatto", color = "#ff0000" }
end

return function(test)
	test("carofthenight: Kegan's prizes and rules", function()
		assert(COTN.SHOW.coins == 300 and COTN.SHOW.xp == 25, "show-off prize 300 coins + 25 XP")
		assert(COTN.WIN.coins == 1500 and COTN.WIN.xp == 100 and COTN.WIN.gems == 50, "winner 1,500 coins + 100 XP + 50 gems")
		assert(COTN.SHOWSTOPPER_AT == 5 and COTN.SPIN == 20, "5 wins; 20 s on show")
		assert(COTN.TITLE == "CAR OF THE NIGHT", "the title")
	end)

	test("carofthenight: a show only at the meet, driven, stopped in the middle, one at a time", function()
		local spot = AD.SPOTS[1]
		local s, paid = newServer()
		assert(s:show(1, "A", onStand(spot), 0, false, spot, 10).why == "closed", "not by day")
		local walk = onStand(spot)
		walk.driving = false
		assert(s:show(1, "A", walk, 0, true, spot, 10).why == "car", "driving")
		assert(s:show(1, "A", onStand(spot, AD.STAND_R), 0, true, spot, 10).why == "stand", "on the turntable's middle")
		local fast = onStand(spot)
		fast.speed = 30
		assert(s:show(1, "A", fast, 0, true, spot, 10).why == "moving", "stopped")
		local e, pays = s:show(1, "A", onStand(spot), 100, true, spot, 10)
		assert(e.op == "go" and pays, "on show, and the first show pays")
		assert(e.ends == 100 + COTN.SPIN, "for 20 s")
		assert(#paid == 0, "paid by settle")
		s:settle(1)
		assert(#paid == 1 and paid[1].coins == 300 and paid[1].xp == 25 and paid[1].gems == 0, "show-off prize")
		assert(s:show(2, "B", onStand(spot), 105, true, spot, 10).why == "busy", "one car at a time")
		local e2, pays2 = s:show(2, "B", onStand(spot), 121, true, spot, 10)
		assert(e2.op == "go" and pays2, "the next car after")
		assert(s:show(1, "A", onStand(spot), 142, true, spot, 10).why == "again", "a wait before showing again")
		local e3, pays3 = s:show(1, "A", onStand(spot), 170, true, spot, 10)
		assert(e3.op == "go" and not pays3, "shown again tonight: no pay")
		local _, pays4 = s:show(1, "A", onStand(spot), 99999, true, spot, 11)
		assert(pays4, "a new night pays again")
	end)

	test("carofthenight: one 🔥 a night, not your own, only cars shown tonight", function()
		local spot = AD.SPOTS[2]
		local s = newServer()
		s:show(1, "A", onStand(spot), 0, true, spot, 10)
		assert(s:vote(1, 1, 10).why == "own", "not your own")
		assert(s:vote(2, 3, 10).why == "shown", "only cars on show")
		assert(s:vote(2, "1", 10).why == "shown", "a number")
		assert(s:vote(2, 1, 10).op == "voted", "a 🔥")
		assert(s:vote(2, 1, 10).why == "voted", "one a night")
		local b = s:board(10, 1)
		assert(#b.rows == 1 and b.rows[1][1] == 1 and b.rows[1][5] == 1, "the board's 🔥")
		assert(b.showing and b.showing.uid == 1, "on show now")
		assert(s:board(10, 50).showing == nil, "the show over")
	end)

	test("carofthenight: dawn crowns the most 🔥, tie to the first shown, none without 🔥", function()
		local spot = AD.SPOTS[3]
		local s, paid, titles = newServer()
		-- No 🔥: no winner.
		s:show(1, "A", onStand(spot), 0, true, spot, 10)
		assert(s:dawn(10) == nil, "no 🔥, no winner")
		-- A tie: the first shown.
		s:show(1, "A", onStand(spot), 100, true, spot, 11)
		s:show(2, "B", onStand(spot), 200, true, spot, 11)
		s:vote(3, 2, 11)
		s:vote(4, 1, 11)
		assert(COTN.winner(s.t) == 1, "a tie goes to the car shown first")
		s:vote(5, 2, 11)
		assert(s:dawn(11) == 2, "the most 🔥")
		local won = s:settle(2)
		assert(#won == 1 and won[1][1] == 1 and not won[1][2], "the win paid")
		local got = nil
		for _, p in paid do
			if p.uid == 2 and p.gems == 50 then
				got = p
			end
		end
		assert(got and got.coins == 1500 and got.xp == 100, "Kegan's winner prize")
		assert(#s:settle(2) == 0, "paid once")
		assert(s:titled(2, 12) and not s:titled(2, 13) and not s:titled(1, 12), "the title till the next dawn")
		assert(#titles == 0, "no SHOWSTOPPER yet")
		-- Four more wins: SHOWSTOPPER with the fifth, once.
		for n = 12, 15 do
			s:show(2, "B", onStand(spot), n * 10000, true, spot, n)
			s:vote(9, 2, n)
			assert(s:dawn(n) == 2, "won night " .. n)
			s:settle(2)
		end
		assert(#titles == 1 and titles[1].name == COTN.SHOWSTOPPER and titles[1].uid == 2, "SHOWSTOPPER at 5 wins")
		s:show(2, "B", onStand(spot), 160000, true, spot, 16)
		s:vote(9, 2, 16)
		s:dawn(16)
		s:settle(2)
		assert(#titles == 1, "SHOWSTOPPER once")
	end)

	test("carofthenight: a win waits for a town that isn't open, and for a player who left", function()
		local spot = AD.SPOTS[1]
		local store = memoryStore()
		local s, paid, _, _, open = newServer(store)
		s:show(1, "A", onStand(spot), 0, true, spot, 10)
		s:vote(2, 1, 10)
		open.town = false
		s:dawn(10)
		assert(#s:settle(1) == 0 and #paid == 0, "not paid while the town's closed")
		-- (Another server reads the record: the win still owed.)
		local s2, paid2 = newServer(store)
		local won = s2:settle(1)
		assert(#won == 0, "no record read yet")
		s2:record(1)
		won = s2:settle(1)
		assert(#won == 1 and paid2[1].gems == 50, "paid when they're next in a server")
		open.town = true
		local s3 = newServer(store)
		s3:record(1)
		assert(#s3:settle(1) == 0, "and never twice")
	end)

	test("carofthenight: the stands clear of the show cars, the crowd and each other", function()
		for _, spot in AD.SPOTS do
			local lay = AD.layout(spot)
			assert(lay.stand and lay.stand.r == AD.STAND_R, spot.id .. ": a stand")
			local su, sv = lay.stand.u, lay.stand.v
			for _, c in lay.cars do
				local d = math.sqrt((c[1] - su) ^ 2 + (c[2] - sv) ^ 2)
				assert(d > AD.STAND_R + 7, `{spot.id}: a show car on the turntable ({c[1]}, {c[2]})`)
			end
			local watchers = 0
			for _, p in lay.people do
				local d = math.sqrt((p[1] - su) ^ 2 + (p[2] - sv) ^ 2)
				assert(d > AD.STAND_R + 1.5, `{spot.id}: someone standing on the turntable ({p[1]}, {p[2]})`)
				if d < AD.STAND_R + 5 then
					watchers += 1
				end
			end
			assert(watchers == 4, spot.id .. ": four watching round it")
			-- The stand in the world and on it.
			local x, z, _, r = COTN.standAt(spot, lay)
			assert(r == AD.STAND_R, "radius")
			assert(COTN.onStand(spot, lay, x + 2, z - 2), "the middle counts")
			assert(not COTN.onStand(spot, lay, x + r, z), "the rim doesn't")
			assert(AD.at(spot, x, z), spot.id .. ": the stand's at the meet")
		end
	end)

	test("carofthenight: a record made safe", function()
		local r = COTN.clean({ wins = -3, shown = "x", won = 2.7 })
		assert(r.wins == 0 and r.shown == 0 and r.won == 2, "clean")
		assert(COTN.clean(nil).wins == 0, "nothing")
	end)
end
