--!nocheck
-- Build-your-own tracks on the server (server/TrackLab): the store, slots, stages and lap timing.
local TrackKit = require("../src/shared/TrackKit")
local Server = require("../src/server/TrackLab")

local function fresh(failRead: boolean?)
	local mem = {}
	local pubs = {}
	local boards = {}
	local clock = 0
	local friends = {}
	local s = Server.new({
		pubRead = function(code)
			return pubs[code]
		end,
		pubUpdate = function(code, fn)
			local v = fn(pubs[code])
			if v ~= nil then
				pubs[code] = v
			end
			return true
		end,
		rank = function(board, code, value)
			boards[board] = boards[board] or {}
			boards[board][code] = value
		end,
		ranks = function(board, n)
			local out = {}
			for k, v in boards[board] or {} do
				table.insert(out, { key = k, value = v })
			end
			table.sort(out, function(a, b)
				return a.value > b.value
			end)
			while #out > n do
				table.remove(out)
			end
			return out
		end,
		friends = function(id)
			return friends[id] or {}
		end,
		clock = function()
			return 1800000000 + clock
		end,
		now = function()
			clock += 1
			return clock
		end,
		read = function(key)
			if failRead then
				return false
			end
			return mem[key]
		end,
		update = function(key, fn)
			local v = fn(mem[key])
			if v ~= nil then
				mem[key] = v
			end
			return true
		end,
	})
	return s, mem, pubs, boards, friends
end

-- Drives the test lap at `speed` studs a second from the grid: returns what step said, in order.
local function drive(s, id, laps, speed, skipFrom, skipTo)
	local line = s.tests[id].line
	local out = {}
	local t = 0
	local dt = 0.1
	local start = -12
	local dist = start
	while dist < line.length * laps + 20 do
		local d = dist
		if skipFrom and d % line.length > skipFrom and d % line.length < skipTo then
			-- (A cut: straight across, far off the road.)
			d = skipTo
			dist = math.floor(dist / line.length) * line.length + skipTo
		end
		local x, y, z = TrackKit.at(line, d)
		local what, ms = s:step(id, x, y, z, t)
		if what then
			table.insert(out, { what, ms })
		end
		t += dt
		dist += speed * dt
	end
	return out
end

return function(test)
	test("tracklab: a failed load never saves over the record", function()
		local s, mem = fresh(true)
		assert(s:load(7) == false)
		local rec, why = s:save(7, 1, TrackKit.encode(TrackKit.sample()), 1, 1, "raceway")
		assert(rec == nil and why == "store", tostring(why))
		assert(next(mem) == nil, "nothing written")
	end)

	test("tracklab: save, rename, bin, slot limit", function()
		local s, mem = fresh()
		assert(s:load(7))
		local p = TrackKit.encode(TrackKit.sample())
		local rec = assert(s:save(7, 1, p, 3, 4, "snow"))
		assert(rec.slots[1].p == p and rec.slots[1].th == "snow" and not rec.slots[1].ok)
		assert(mem.u_7.slots[1].a == 3)
		local _, why = s:save(7, 4, p, 1, 1, "raceway")
		assert(why == "slot", "4th slot needs the extra slots")
		_, why = s:save(7, 2, p, 99, 1, "raceway")
		assert(why == "name")
		_, why = s:save(7, 2, p, 1, 1, "lava")
		assert(why == "theme")
		_, why = s:save(7, 2, "zzzz", 1, 1, "raceway")
		assert(why == "pieces")
		rec = assert(s:bin(7, 1))
		assert(rec.slots[1] == nil)
		-- A record from the store is cleaned: junk slots dropped.
		local clean = Server.clean({ extra = true, slots = { { p = p, a = 2, b = 2, th = "neon", ok = true, best = 41000 }, "junk", { p = "S000S000" } } })
		assert(clean.extra and clean.slots[1].ok and clean.slots[1].best == 41000)
		assert(clean.slots[2] == nil and clean.slots[3] == nil, "two starts on one square isn't a track")
		assert(Server.slotCount(clean) == TrackKit.SLOTS + TrackKit.EXTRA_SLOTS)
	end)

	test("tracklab: stages are one per player", function()
		local s = fresh()
		local seen = {}
		for id = 1, TrackKit.STAGES do
			local i = s:stage(id)
			assert(i and not seen[i])
			seen[i] = true
		end
		assert(s:stage(999) == nil, "all taken")
		s:freeStage(3)
		assert(s:stage(999) ~= nil, "a freed stage is given out again")
		assert(s:stage(1) == s:stage(1), "same stage kept")
	end)

	test("tracklab: a clean lap is timed and marks the slot", function()
		local s, mem = fresh()
		s:load(7)
		local p = TrackKit.encode(TrackKit.sample())
		s:save(7, 1, p, 1, 1, "raceway")
		local go = assert(s:test(7, 1))
		assert(go.grid and go.stage)
		local line = s.tests[7].line
		local speed = 60
		local out = drive(s, 7, 2, speed)
		assert(out[1][1] == "line", `first the line, got {out[1] and out[1][1]}`)
		assert(out[2][1] == "lap", "then a lap")
		local want = line.length / speed * 1000
		assert(math.abs(out[2][2] - want) < 250, `lap {out[2][2]} vs {want}`)
		assert(mem.u_7.slots[1].ok == true and mem.u_7.slots[1].best == out[2][2])
		-- Changing the pieces takes the clean lap away again.
		s:stop(7)
		local pieces = TrackKit.sample()
		table.insert(pieces, { k = "trees", x = 0, z = 0, r = 0 })
		s:save(7, 1, TrackKit.encode(pieces), 1, 1, "raceway")
		assert(mem.u_7.slots[1].ok == false and mem.u_7.slots[1].best == nil)
	end)

	test("tracklab: cutting the lap or driving too fast doesn't count", function()
		local s, mem = fresh()
		s:load(7)
		s:save(7, 1, TrackKit.encode(TrackKit.sample()), 1, 1, "raceway")
		s:test(7, 1)
		local line = s.tests[7].line
		local out = drive(s, 7, 2, 60, line.length * 0.3, line.length * 0.7)
		for _, o in out do
			assert(o[1] ~= "lap", "a cut lap isn't a lap")
		end
		assert(not mem.u_7.slots[1].ok)
		s:stop(7)
		s:test(7, 1)
		out = drive(s, 7, 2, TrackKit.FASTEST * 1.5)
		for _, o in out do
			assert(o[1] ~= "lap", "quicker than any car")
		end
	end)

	test("tracklab: open tracks can't be driven", function()
		local s = fresh()
		s:load(7)
		local pieces = TrackKit.sample()
		table.remove(pieces, 3)
		s:save(7, 1, TrackKit.encode(pieces), 1, 1, "raceway")
		local go, why = s:test(7, 1)
		assert(go == nil and why == "open", tostring(why))
	end)
	test("tracklab: no Hub Circuit tree grows in the Lab or its forecourt", function()
		local HC = require("../src/shared/HubCircuit")
		local Lab = require("../src/shared/TrackLab")
		for _, t in HC.trees() do
			assert(not Lab.inside(t[1], t[2], 6), `tree at {t[1]}, {t[2]}`)
		end
	end)
	-- A clean lap on slot 1 of player id's sample track (so it can be shared).
	local function cleanLap(s, id)
		s:load(id)
		s:save(id, 1, TrackKit.encode(TrackKit.sample()), 2, 3, "desert")
		s:test(id, 1)
		drive(s, id, 2, 60)
		s:stop(id)
	end

	test("tracklab: share needs a clean lap, keeps its code and the maker's ghost", function()
		local s, mem, pubs, boards = fresh()
		s:load(7)
		s:save(7, 1, TrackKit.encode(TrackKit.sample()), 2, 3, "desert")
		local code, why = s:share(7, 1, "Kegan")
		assert(code == nil and why == "lap", tostring(why))
		cleanLap(s, 7)
		code = assert(s:share(7, 1, "Kegan"))
		assert(Server.isCode(code), code)
		assert(mem.u_7.slots[1].code == code)
		local pub = pubs[code]
		assert(pub.u == 7 and pub.n == "Kegan" and pub.th == "desert" and pub.a == 2)
		local ghost = assert(Server.ghostRead(pub.g), "a ghost")
		assert(#ghost.points > 20 and ghost.ms > 0)
		assert(boards.new[code])
		-- Shared again: the same code.
		assert(s:share(7, 1, "Kegan") == code)
		local mine = Server.card(code, pub, 7)
		assert(not Server.card(code, pub, 8).mine)
		assert(mine.mine and mine.name == TrackKit.name(2, 3))
	end)

	test("tracklab: gallery lists, races, Best Lap board and stars", function()
		local s, _, pubs, boards, friends = fresh()
		cleanLap(s, 7)
		local code = assert(s:share(7, 1, "Maker"))
		s:load(8)
		local list = assert(s:list(8, "new"))
		assert(#list == 1 and list[1].code == code and not list[1].mine)
		friends[8] = { 7 }
		list = assert(s:list(8, "friends"))
		assert(#list == 1 and list[1].maker == "Maker")
		assert(#assert(s:list(7, "mine")) == 1)
		-- Stars only after racing it, never on your own.
		local _, why = s:rate(8, code, 5)
		assert(why == "race", tostring(why))
		local res = assert(s:raced(8, "Racer", code, true, 21.5))
		assert(res.pay and not res.mine)
		assert(pubs[code].plays == 1 and pubs[code].best[1].ms == 21500 and pubs[code].best[1].n == "Racer")
		assert(boards[s:hotBoard()][code] == 1)
		assert(math.abs(assert(s:rate(8, code, 4)) - 4) < 1e-9)
		assert(math.abs(assert(s:rate(8, code, 2)) - 2) < 1e-9, "stars changed, not added")
		assert(pubs[code].cnt == 1)
		s:raced(7, "Maker", code, true, 20)
		_, why = s:rate(7, code, 5)
		assert(why == "mine")
		-- Own track never pays; a better lap moves up the board.
		assert(pubs[code].best[1].n == "Maker")
		local again = assert(s:raced(7, "Maker", code, true, 19))
		assert(not again.pay and again.mine)
	end)

	test("tracklab: ten paid wins a day on others' tracks", function()
		local s = fresh()
		cleanLap(s, 7)
		local code = assert(s:share(7, 1, "Maker"))
		s:load(8)
		local paid = 0
		for _ = 1, 14 do
			if assert(s:raced(8, "Racer", code, true, 30)).pay then
				paid += 1
			end
		end
		assert(paid == Server.WINS_A_DAY, `paid {paid}`)
		assert(not assert(s:raced(8, "Racer", code, false, 30)).pay, "a loss isn't a paid win")
	end)

	test("tracklab: a shared track has its own race stage, apart from builders' stages", function()
		local s = fresh()
		local a = assert(s:raceStage("BCDFG"))
		assert(s:raceStage("BCDFG") == a, "the same track shares its stage")
		local b = assert(s:raceStage("BCDFH"))
		assert(a ~= b)
		s:load(3)
		local mine = assert(s:stage(3))
		assert(mine ~= a and mine ~= b)
	end)
	-- ── Part 3: what makers earn ──
	-- Money mocks: what's owed (its own store), coins and gems paid, gems in each game.
	local function money(s)
		local owed, paid, gems = {}, {}, {}
		s.mods.owedUpdate = function(id, fn)
			local v = fn(owed[id])
			if v ~= nil then
				owed[id] = v
			end
			return true
		end
		s.mods.pay = function(id, c, g)
			paid[id] = paid[id] or { coins = 0, gems = 0 }
			paid[id].coins += c
			paid[id].gems += g
			gems[id] = (gems[id] or 0) + g
			return true
		end
		s.mods.spend = function(id, g)
			if (gems[id] or 0) < g then
				return false
			end
			gems[id] -= g
			return true
		end
		return owed, paid, gems
	end

	test("tracklab: makers earn 25 a finisher up to 1,000 a day, paid when they're on", function()
		local s = fresh()
		local owed, paid = money(s)
		cleanLap(s, 7)
		local code = assert(s:share(7, 1, "Maker"))
		-- The maker's own races earn nothing.
		s:raced(7, "Maker", code, true, 20)
		assert(owed[7] == nil or owed[7].c == 0, "own races pay nothing")
		for i = 1, 45 do
			s:raced(100 + i, "Racer", code, i % 2 == 0, 30)
		end
		assert(owed[7].c == Server.MAKER_CAP and owed[7].n == 45, `capped {owed[7].c}`)
		local got = assert(s:claim(7))
		assert(got.coins == Server.MAKER_CAP and paid[7].coins == Server.MAKER_CAP and owed[7].c == 0)
		-- Nothing more to pay: nothing written, nothing paid.
		assert(s:claim(7).coins == 0 and paid[7].coins == Server.MAKER_CAP)
		-- A game that isn't open keeps it owed.
		s:raced(200, "Racer", code, false, 30)
		s.mods.pay = function()
			return false
		end
		local none = s:claim(7)
		assert(none and none.coins == 0 and owed[7].c == 0, "the day's cap is spent")
	end)

	test("tracklab: the Blueprint wrap at 1,000 races, given once, kept if the grant fails", function()
		local s = fresh()
		local owed = money(s)
		local given, ok = {}, false
		s.mods.grantSkin = function(id, skin)
			if not ok then
				return false
			end
			table.insert(given, { id, skin })
			return true
		end
		-- (Straight onto the record: 1,000 races by others.)
		owed[7] = { c = 0, g = 0, day = 0, dc = 0, n = Server.WRAP_AT - 1, wk = {} }
		local got = assert(s:claim(7))
		assert(not got.wrap and #given == 0)
		owed[7].n = Server.WRAP_AT
		-- The garage wasn't open: not marked given, tried again next time.
		got = assert(s:claim(7))
		assert(not got.wrap and #given == 0 and owed[7].bp == false, "kept for later")
		ok = true
		got = assert(s:claim(7))
		assert(got.wrap and #given == 1 and given[1][2] == "blueprint" and owed[7].bp == true)
		got = assert(s:claim(7))
		assert(not got.wrap and #given == 1, "only once")
		assert(Server.cleanOwed({ bp = true }).bp == true and Server.cleanOwed({ bp = "yes" }).bp == false)
	end)

	test("tracklab: BUILDER at 100 races, Track of the Week once with 50 gems", function()
		local s, _, pubs, boards = fresh()
		local owed, paid = money(s)
		cleanLap(s, 7)
		local code = assert(s:share(7, 1, "Maker"))
		assert(s:title(7) == nil)
		for i = 1, Server.BUILDER_AT do
			s:raced(1000 + i, "Racer", code, false, 30)
		end
		assert(s:title(7) == "Builder", tostring(s:title(7)))
		-- Twenty ratings this week put it on the week's board.
		for i = 1, Server.WEEK_MIN do
			s:load(1000 + i)
			assert(s:rate(1000 + i, code, 4 + i % 2))
		end
		local wk = math.floor(s.mods.clock() / 604800)
		assert(boards[`wk_{wk}`][code], "on the week's board")
		-- The next week: it's Track of the Week, its maker owed 50 gems once.
		local clock = s.mods.clock
		s.mods.clock = function()
			return clock() + 604800
		end
		local champ = assert(s:weekly())
		assert(champ.code == code and champ.u == 7 and pubs[`w_{wk}`].code == code)
		assert(owed[7].g == Server.WEEK_GEMS and table.find(owed[7].wk, wk))
		s.weekDone = {}
		s:weekly()
		assert(owed[7].g == Server.WEEK_GEMS, "gems once")
		assert(s:title(7) == "Track Architect")
		s:claim(7)
		assert(paid[7].gems == Server.WEEK_GEMS)
		-- A week with no track rated enough: no winner.
		s.mods.clock = function()
			return clock() + 3 * 604800
		end
		s.champ = nil
		assert(s:weekly() == nil)
	end)

	test("tracklab: three more slots for 100 gems", function()
		local s, mem = fresh()
		local _, _, gems = money(s)
		s:load(7)
		assert(Server.slotCount(assert(s:record(7))) == TrackKit.SLOTS)
		local _, why = s:buySlots(7)
		assert(why == "gems", tostring(why))
		gems[7] = 150
		local rec = assert(s:buySlots(7))
		assert(rec.extra and gems[7] == 50 and mem.u_7.extra == true)
		assert(Server.slotCount(rec) == TrackKit.SLOTS + TrackKit.EXTRA_SLOTS)
		_, why = s:buySlots(7)
		assert(why == "have" and gems[7] == 50, "only once")
		assert(Server.view(rec).count == 6)
	end)

end
