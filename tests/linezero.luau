--!nocheck
-- Tests for the Citywide Mystery "Line Zero" (shared/LineZero, server/LineZero; Kegan's approved
-- plan and prizes, 2026-12-27): the calendar, that every player's four puzzles can be solved one way
-- from what's on their screen, that nothing on the screen gives an answer away, where things stand,
-- and the server: right place, right answer, a wait after a wrong one, each clue paid once.

local LineZero = require("../src/shared/LineZero")
local Server = require("../src/server/LineZero")
local LostCarriage = require("../src/shared/LostCarriage")
local CaseBoard = require("../src/shared/CaseBoard")
local SignalBox = require("../src/shared/SignalBox")
local MetroEdge = require("../src/shared/MetroEdge")
local Metro = require("../src/shared/Metro")
local Landscape = require("../src/shared/Landscape")
local RoadClear = require("../src/shared/RoadClear")

local MON = LineZero.START
local DAY = 86400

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

local function server(st, clock, opts)
	opts = opts or {}
	local paid, pages, titles, potions = {}, {}, {}, {}
	local s = Server.new({
		now = function()
			return clock.t
		end,
		seed = function()
			return opts.seed or 4242
		end,
		read = st.read,
		update = st.update,
		ready = function()
			return opts.closed ~= true
		end,
		night = function()
			return opts.day ~= true
		end,
		pay = function(userId, k)
			if opts.broke then
				return false
			end
			table.insert(paid, k)
			return true
		end,
		solved = function(_, k)
			table.insert(pages, k)
		end,
		title = function(_, name)
			table.insert(titles, name)
			return true
		end,
		potion = function(_, id)
			if opts.broke then
				return false
			end
			table.insert(potions, id)
			return true
		end,
	})
	return s, paid, pages, titles, potions
end

local P = LineZero.places()

return function(test)
	test("line zero: a clue every Monday 00:00 UTC, the station on a Saturday evening", function()
		assert(os.date("!%A %H:%M %Y-%m-%d", MON) == "Monday 00:00 2027-01-04")
		assert(os.date("!%A %H:%M %Y-%m-%d", LineZero.OPENING) == "Saturday 18:00 2027-01-30")
		assert(LineZero.live(MON - 1) == 0 and LineZero.live(MON) == 1)
		assert(LineZero.live(MON + 7 * DAY - 1) == 1 and LineZero.live(MON + 7 * DAY) == 2)
		assert(LineZero.live(MON + 60 * DAY) == math.min(LineZero.BUILT, 4), "old clues stay open")
		assert(LineZero.untilNext(MON - 60) == 60)
		assert(LineZero.hintLevel(1, MON) == 1 and LineZero.hintLevel(1, MON + 2 * DAY) == 2 and LineZero.hintLevel(1, MON + 4 * DAY) == 3)
		for k = 1, LineZero.BUILT do
			local c = LineZero.CLUES[k]
			assert(#c.hints == 3 and c.evidence ~= "" and c.story ~= "", c.id)
		end
		assert(LineZero.wait(6 * DAY + 4 * 3600) == "6d 4h" and LineZero.wait(4 * 3600 + 720) == "4h 12m" and LineZero.wait(729) == "12:09")
	end)

	test("line zero: every seed's letters spell the station in time order, and fakes run before midnight", function()
		for seed = 1, 400 do
			local d = LineZero.dots(seed * 7717)
			assert(#d.order == #LineZero.WORD and d.order[1] == LineZero.FIRST and d.minutes[LineZero.FIRST] == 0)
			local real = {}
			for n, st in d.order do
				assert(not real[st])
				real[st] = true
				assert(d.letters[st] == string.sub(LineZero.WORD, n, n))
				assert(n == 1 or d.minutes[st] > d.minutes[d.order[n - 1]])
			end
			assert(d.minutes[d.order[#d.order]] > 60, "ends past one o'clock")
			local times = {}
			for st = 1, LineZero.STATIONS do
				if not real[st] then
					assert(d.minutes[st] < 0 and not string.find(LineZero.WORD, d.letters[st]), "a fake letter")
				end
				local c = LineZero.clock(d.minutes[st])
				assert(not times[c], "two trains at one time")
				times[c] = true
			end
			assert(LineZero.spells(seed * 7717, d.order))
			local swapped = table.clone(d.order)
			swapped[2], swapped[3] = swapped[3], swapped[2]
			assert(not LineZero.spells(seed * 7717, swapped))
		end
		assert(not LineZero.spells(1, nil) and not LineZero.spells(1, { 1 }))
	end)

	test("line zero: every seed's hatch has one code, four different seats", function()
		local codes = {}
		local kinds = 0
		for seed = 1, 400 do
			local code = LineZero.hatchCode(seed * 7717)
			local seen = {}
			for _, n in code do
				assert(n >= 1 and n <= LineZero.SEATS and not seen[n])
				seen[n] = true
			end
			assert(LineZero.opensHatch(seed * 7717, code))
			local key = table.concat(code)
			if not codes[key] then
				codes[key] = true
				kinds += 1
			end
		end
		assert(kinds > 300, "codes differ from player to player")
		assert(#LostCarriage.SEATS == LineZero.SEATS and #LostCarriage.CASES == #LineZero.CASES)
	end)

	test("line zero: a screen only knows what its player has seen", function()
		local rec = LineZero.clean({ seed = 99, read = { true } })
		local before = LineZero.view(rec, MON - 5)
		assert(before.live == 0 and before.letters == nil and before.times == nil and before.luggage == nil)
		local v = LineZero.view(rec, MON)
		assert(v.letters[1] ~= "" and v.letters[2] == "" and v.luggage == nil and v.seed == nil)
		assert(LineZero.current(v) == 1)
		assert(LineZero.view(rec, MON + 7 * DAY).luggage ~= nil)
		-- Rubbish in a record comes out clean.
		local c = LineZero.clean({ seed = "x", solved = 3, read = { 1, "a" }, seen = 99 })
		assert(c.seed == 0 and #c.solved == 4 and c.solved[1] == 0 and not c.read[1] and c.seen == 5 and c.bonus == false)
	end)

	test("line zero: the board, the maps and the carriage stand on open ground", function()
		assert(#P.maps == LineZero.STATIONS and #Metro.stations() == LineZero.STATIONS)
		assert(Metro.stations()[LineZero.FIRST].name == "Velora Square")
		assert((P.board.x - P.nora.x) ^ 2 + (P.board.z - P.nora.z) ^ 2 < 14 ^ 2)
		local S = LostCarriage.SITE
		assert(Landscape.FARMS[S.farm], "its farm")
		for u = -26, 26, 4 do
			for v = -10, 10, 5 do
				assert(math.abs(Landscape.sample(S.x + u, S.z + v).h - S.y) < 1.2, "level ground")
				assert(not RoadClear.onGrid(S.x + u, S.z + v, 6) and not RoadClear.onCountry(S.x + u, S.z + v, 6), "off the road")
			end
		end
		local out = {}
		CaseBoard.pieces(out, 0, true)
		assert(#out > 30)
		for _, p in LostCarriage.pieces("winter", function()
			return 0
		end) do
			assert(p.w == nil or (p.w > 0 and p.h > 0 and p.d > 0), p.n)
		end
	end)

	test("line zero server: read every map, spell the word at the board, paid once", function()
		local st, clock = store(), { t = MON - 10 }
		local s, paid, pages = server(st, clock)
		assert(s:load(7))
		local _, early = s:look(7, 6, P.maps[6])
		assert(early == "early")
		clock.t = MON
		local d = LineZero.dots(s:record(7).seed)
		-- The right word before the maps are read is still wrong, and jams.
		local ok, why, wait = s:word(7, d.order, P.board)
		assert(not ok and why == "wrong" and wait == LineZero.JAM[1])
		for k = 1, 10 do
			local _, far = s:look(7, k, P.maps[k % 10 + 1])
			assert(far == "far")
			assert(s:look(7, k, P.maps[k]) == true)
			assert(s:look(7, k, P.maps[k]) == false)
		end
		assert(select(2, s:look(7, 11, P.maps[1])) == "bad" and select(2, s:look(7, "1", P.maps[1])) == "bad")
		assert(select(2, s:word(7, d.order, P.board)) == "jam")
		clock.t += LineZero.JAM[1]
		assert(select(2, s:word(7, d.order, P.hatch)) == "far")
		assert(s:word(7, d.order, P.board))
		assert(select(2, s:word(7, d.order, P.board)) == "done")
		assert(#paid == 1 and #pages == 1 and s:view(7).solved[1])
	end)

	test("line zero server: two servers can't pay one clue twice", function()
		local st, clock = store(), { t = MON + 8 * DAY }
		local a, paidA = server(st, clock)
		assert(a:load(7))
		local b, paidB = server(st, clock)
		assert(b:load(7))
		local code = LineZero.hatchCode(a:record(7).seed)
		assert(b:record(7).seed == a:record(7).seed)
		assert(a:hatch(7, code, P.hatch))
		assert(select(2, b:hatch(7, code, P.hatch)) == "done")
		assert(#paidA == 1 and #paidB == 0)
	end)

	test("line zero server: the hatch waits its week, a wrong code jams it, an unpaid solve is taken back", function()
		local st, clock = store(), { t = MON + DAY }
		local opts = {}
		local s, paid = server(st, clock, opts)
		s:load(3)
		local code = LineZero.hatchCode(s:record(3).seed)
		assert(select(2, s:hatch(3, code, P.hatch)) == "early")
		clock.t = MON + 7 * DAY
		assert(select(2, s:hatch(3, { 0, 0, 0, 0 }, P.hatch)) == "wrong")
		assert(select(2, s:hatch(3, code, P.hatch)) == "jam")
		clock.t += LineZero.JAM[2]
		opts.closed = true
		assert(select(2, s:hatch(3, code, P.hatch)) == "town")
		opts.closed, opts.broke = false, true
		assert(select(2, s:hatch(3, code, P.hatch)) == "town" and not s:view(3).solved[2])
		opts.broke = false
		assert(s:hatch(3, code, P.hatch) and #paid == 1 and s:view(3).solved[2])
		assert(s:seen(3, 2) and not s:seen(3, 1) and not s:seen(3, 3) and not s:seen(3, 1.5))
		s:forget(3)
		assert(s:view(3) == nil)
	end)

	test("line zero server: a failed store never makes a second seed", function()
		local st, clock = store(), { t = MON }
		local s = server(st, clock)
		s:load(5)
		local seed = st.data.u_5.seed
		local down = server({
			read = function()
				return false
			end,
			update = function()
				return false
			end,
		}, clock)
		assert(not down:load(5) and down:view(5) == nil)
		local other = server(st, clock, { seed = 77 })
		assert(other:load(5) and other:record(5).seed == seed)
	end)

	test("line zero: every seed's tune is ten keys, never one twice running", function()
		local kinds, seen = 0, {}
		for seed = 1, 300 do
			local t = LineZero.tune(seed * 7717)
			assert(#t == 10)
			for i, k in t do
				assert(k >= 1 and k <= #LineZero.KEYS and k ~= t[i - 1])
			end
			assert(LineZero.playsTune(seed * 7717, t))
			local key = table.concat(t)
			if not seen[key] then
				seen[key] = true
				kinds += 1
			end
			t[10] = t[10] % 5 + 1
			assert(not LineZero.playsTune(seed * 7717, t))
		end
		assert(kinds > 290 and not LineZero.playsTune(1, nil) and not LineZero.playsTune(1, { 1 }))
	end)

	test("line zero: every seed's track boards have one answer, and it's not the way they start", function()
		for seed = 1, 60 do
			for n, B in LineZero.BOARDS do
				local t = LineZero.track(seed * 7717, n)
				local all = LineZero.answers(t)
				assert(#all == 1 and all[1] ~= 0, `seed {seed} board {n}: {#all} answers`)
				assert(#t.switches >= B.cols and t.levers == B.levers and #t.gaps > 0)
				local on, used = {}, {}
				for _, s in t.switches do
					used[s.lever] = true
					for _, l in { s.lane, s.lane + 1 } do
						assert(l >= 1 and l <= t.lanes and not on[s.c * 10 + l], "two switches on one rail")
						on[s.c * 10 + l] = true
					end
				end
				for i = 1, t.levers do
					assert(used[i], "a lever that does nothing")
				end
				local path, home = LineZero.run(t, {})
				assert(not home and path[1] == t.from and #path <= t.cols + 1)
			end
		end
	end)

	test("line zero: the five phones are the city's own, and each can be reached in time", function()
		local found = {}
		for _, s in Metro.spots("winter", true) do
			local near = false
			for _, p in P.phones do
				near = near or (s.x - p.x) ^ 2 + (s.z - p.z) ^ 2 < 420 ^ 2
			end
			if near then
				local c, sn = math.cos(s.yaw), math.sin(s.yaw)
				for _, q in s.make() do
					-- (Whole from wherever its post shows: at its block's edge the "fine" pieces never
					-- did, and a player stood at a bare post. Studio, 2026-12-27.)
					assert(not string.find(q.n or "", "^Phone") or q.lod == "near", `{q.n} isn't drawn with its post`)
					if q.n == "PhoneRoof" or q.n == "PhoneBack" then
						local x, z = s.x + q.u * c + q.v * sn, s.z - q.u * sn + q.v * c
						for i, p in P.phones do
							-- (In the phone's own frame: its back behind its front.)
							local dx, dz = x - p.x, z - p.z
							local ahead = -dx * math.sin(p.yaw) - dz * math.cos(p.yaw)
							if dx * dx + dz * dz < 2 then
								found[i] = found[i] or {}
								found[i][q.n] = ahead
							end
						end
					end
				end
			end
		end
		for i = 1, #P.phones do
			assert(found[i] and found[i].PhoneRoof and found[i].PhoneBack, `phone {i} has gone from its corner`)
			assert(found[i].PhoneRoof > found[i].PhoneBack + 0.3, `phone {i} faces the other way`)
		end
		for n = 2, 5 do
			assert(LineZero.ringFor(n) >= 45 and LineZero.ringFor(n) <= 90)
		end
	end)

	test("line zero: the signal box stands clear beside the highway", function()
		local A = SignalBox.AT
		for u = -26, 10, 4 do
			for v = -22, 18, 4 do
				local x, z = Metro.toWorld(A.u - u, A.v + v)
				assert(math.abs(MetroEdge.sample(x, z).h - P.signal.y) < 1.4, "level ground")
			end
		end
		assert(math.abs(A.u) - 26 > Metro.HIGHWAY_HALF, "off the highway")
		for _, l in MetroEdge.lots() do
			assert((l.u - A.u) ^ 2 + (l.v - A.v) ^ 2 > 60 ^ 2, "a lot on top of it")
		end
		for _, p in MetroEdge.props() do
			assert((p.x - P.signal.x) ^ 2 + (p.z - P.signal.z) ^ 2 > 32 ^ 2, `{p.name} in the way`)
		end
		for _, season in { "winter", "summer" } do
			for _, p in SignalBox.pieces(season) do
				assert(p.w > 0 and p.h > 0 and p.d > 0, p.n)
			end
		end
		assert(math.abs(P.levers.y - P.signal.y - SignalBox.FLOOR) < 0.01)
	end)

	test("line zero server: five phones after dark, each in its time, then the tune", function()
		local st, clock, opts = store(), { t = MON + 14 * DAY }, { day = true }
		local s, paid = server(st, clock, opts)
		s:load(9)
		local tune = LineZero.tune(s:record(9).seed)
		assert(select(2, s:call(9, 1, P.phones[1])) == "day")
		opts.day = false
		assert(select(2, s:call(9, 1, P.phones[2])) == "far")
		assert(select(2, s:call(9, 2, P.phones[2])) == "quiet", "out of turn")
		assert(select(2, s:call(9, 6, P.phones[1])) == "bad" and select(2, s:call(9, "1", P.phones[1])) == "bad")
		local call = s:call(9, 1, P.phones[1])
		assert(call.n == 1 and call.notes[1] == tune[1] and call.notes[2] == tune[2] and call.secs == LineZero.ringFor(2))
		assert(s:view(9).tune == nil)
		-- Too late for the second: back to the first.
		clock.t += call.secs + Server.LATE + 1
		assert(select(2, s:call(9, 2, P.phones[2])) == "late")
		assert(select(2, s:call(9, 2, P.phones[2])) == "quiet")
		assert(select(2, s:tune(9, tune, P.phones[5])) == "wrong", "not heard yet")
		s:call(9, 1, P.phones[1])
		opts.day = true -- (a run that's started goes on past dawn)
		for n = 2, 5 do
			clock.t += LineZero.ringFor(n)
			local got = s:call(9, n, P.phones[n])
			assert(got and got.notes[1] == tune[n * 2 - 1] and (got.secs == nil) == (n == 5))
		end
		assert(#s:view(9).tune == 10 and st.data.u_9.heard == true)
		assert(select(2, s:call(9, 1, P.phones[1])) == "done")
		assert(select(2, s:tune(9, tune, P.phones[1])) == "far")
		assert(s:tune(9, tune, P.phones[5]) and #paid == 1 and paid[1] == 3)
	end)

	test("line zero server: three boards in turn, the third pays once", function()
		local st, clock = store(), { t = MON + 20 * DAY }
		local s, paid = server(st, clock)
		s:load(4)
		local seed = s:record(4).seed
		local function pulled(n)
			local t = LineZero.track(seed, n)
			local a, out = LineZero.answers(t)[1], {}
			for i = 1, t.levers do
				out[i] = a // 2 ^ (i - 1) % 2 == 1
			end
			return out
		end
		assert(select(2, s:track(4, 1, pulled(1), P.levers)) == "early" and s:view(4).track == nil)
		clock.t = MON + 21 * DAY
		assert(s:view(4).boards == 0 and s:view(4).track.cols == LineZero.BOARDS[1].cols)
		assert(select(2, s:track(4, 3, pulled(3), P.levers)) == "wrong", "not that one yet")
		clock.t += LineZero.JAM[4]
		assert(select(2, s:track(4, 1, {}, P.levers)) == "wrong")
		assert(select(2, s:track(4, 1, pulled(1), P.levers)) == "jam")
		clock.t += LineZero.JAM[4]
		assert(select(2, s:track(4, 1, pulled(1), P.hatch)) == "far")
		assert(select(2, s:track(4, 1, "x", P.levers)) == "bad")
		for n = 1, 2 do
			local ok, why = s:track(4, n, pulled(n), P.levers)
			assert(ok and why == "next" and s:view(4).boards == n and #paid == 0)
		end
		local ok, why = s:track(4, 3, pulled(3), P.levers)
		assert(ok and why == nil and #paid == 1 and paid[1] == 4)
		assert(s:view(4).track == nil and s:view(4).boards == 3 and s:view(4).solved[4])
		assert(select(2, s:track(4, 3, pulled(3), P.levers)) == "done")
	end)

	test("line zero: the power meter's target comes from the first week's solves", function()
		assert(LineZero.powerTarget(0) == LineZero.POWER.least and LineZero.powerTarget(4) == LineZero.POWER.least)
		assert(LineZero.powerTarget(101) == 253)
		assert(LineZero.POWER.from == MON + 7 * DAY)
		local rec = LineZero.clean({ solved = { 0, 0, 0, 0 } })
		assert(not LineZero.early(rec, true) and not LineZero.early(rec, false), "no clue solved")
		rec.solved = { LineZero.OPENING - 5, 0, 0, 0 }
		assert(not LineZero.early(rec, true) and LineZero.early(rec, false), "one in time")
		rec.solved = { LineZero.OPENING, LineZero.OPENING + 9, 0, 0 }
		assert(not LineZero.early(rec, true) and not LineZero.early(rec, false), "both too late")
		rec.solved = { MON, MON, MON, LineZero.OPENING - 1 }
		assert(LineZero.early(rec, true))
		rec.solved[4] = LineZero.OPENING
		assert(not LineZero.early(rec, true) and LineZero.early(rec, false), "the last one too late")
	end)

	test("line zero server: the full meter's potion once, First Passenger for all four in time", function()
		local st, clock, opts = store(), { t = LineZero.OPENING - 60 }, {}
		local s, _, _, titles, potions = server(st, clock, opts)
		s:load(8)
		s:load(9)
		s:record(8).solved = { MON, MON, MON, MON }
		assert(s:first(8) and titles[1] == LineZero.FIRST_TITLE and not s:first(9) and #titles == 1)
		assert(not s:bonus(8), "not before the opening")
		clock.t = LineZero.OPENING
		assert(not s:bonus(9) and #potions == 0, "solved nothing")
		-- One that couldn't be handed over is still owed.
		opts.broke = true
		assert(not s:bonus(8) and not s:record(8).bonus)
		opts.broke = false
		assert(s:bonus(8) and #potions == 1 and potions[1] == LineZero.POWER.potion)
		assert(not s:bonus(8) and #potions == 1, "once")
	end)

	test("line zero: Nora's look is her own (a second one by the same key would dress her as them)", function()
		local look = require("../src/shared/SideQuests").LOOKS[LineZero.CAST.nora.look]
		assert(look and look.hold == "lens" and look.hat == "fedora")
	end)
end
