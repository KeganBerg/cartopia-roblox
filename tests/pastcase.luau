--!nocheck
-- The 1955 mystery's clues (shared/PastCase, server/PastCase): each has one answer that
-- can be worked out from what's shown, and the server takes no other, from no one who isn't there.
return function(test)
	local Case = require("../src/shared/PastCase")
	local Server = require("../src/server/PastCase")
	local USERS = { 1, 2, 7, 122354997, 1335440123, 987654321 }

	local function text(order)
		local out = {}
		for i, k in order do
			out[i] = tostring(k)
		end
		return table.concat(out)
	end

	test("pastcase: twelve trucks, no two marks alike, one bay each, and only one that matches", function()
		assert(#Case.TRUCKS == 12)
		local marks, bays = {}, {}
		for k, t in Case.TRUCKS do
			local m = `{t.mark.tread} {t.mark.wide} {t.mark.nick}`
			local bay = `{t.su} {t.sv} {t.bay}`
			assert(not marks[m], `{t.name}: another truck leaves the same mark`)
			assert(not bays[bay], `{t.name}: another truck's in its bay`)
			assert(table.find(Case.TREADS, t.mark.tread) and table.find(Case.NICKS, t.mark.nick))
			assert(t.bay >= 0 and t.bay <= 13 and t.bay ~= 6 and t.bay ~= 7, `{t.name}: that's no bay`)
			marks[m], bays[bay] = true, true
			assert((Case.wrongAbout(k) == nil) == (k == Case.RIGHT_TRUCK), t.name)
		end
	end)

	test("pastcase: the server knows each place by where it stands, and no other", function()
		local Past, Places, Life = require("../src/shared/Past"), require("../src/shared/PastPlaces"), require("../src/shared/PastLife")
		for _, what in { "dottie", "jukebox", "reel", "darkroom", "switchboard", "aerial", "tape", "safe" } do
			local a, b, y = Places.clue(what)
			local x, z = Past.toWorld(a, b)
			assert(Server.at(what, nil, x + 5, Past.Y + y + 3, z), what)
			assert(not Server.at(what, nil, x + 30, Past.Y + y + 3, z), what)
		end
		local a, b, y = Places.clue("reel")
		local x, z = Past.toWorld(a, b)
		assert(not Server.at("reel", nil, x, Past.Y + 4, z), "not from the seats under it")
		for _, t in Life.parked() do
			if t.truck then
				local tx, tz = Past.toWorld(t.a, t.b)
				assert(Server.at("truck", t.truck, tx + 6, Past.Y + 3, tz))
			end
		end
		assert(not Server.at("nowhere", nil, 0, 0, 0))
	end)

	test("pastcase: the slips say which songs and in what order", function()
		for _, id in USERS do
			local his, seen = {}, {}
			for _, s in Case.slips(id) do
				assert(not seen[s.song], "no song's on two slips")
				seen[s.song] = true
				local taken = table.concat(s.items, " and ") == "Black coffee and Cherry pie"
				assert(taken == s.his, "how he takes it is on his slips and nobody else's")
				if taken then
					table.insert(his, s)
				end
			end
			assert(#his == 3)
			table.sort(his, function(p, q)
				return p.time < q.time
			end)
			assert(Case.songsRight(id, `{his[1].song}-{his[2].song}-{his[3].song}`) == true)
			assert(Case.songsRight(id, `{his[2].song}-{his[1].song}-{his[3].song}`) == false)
		end
		assert(Case.songsRight(1, "1-2") == nil and Case.songsRight(1, 5) == nil)
	end)

	test("pastcase: the reel and the prints start muddled and only one order's right", function()
		for _, id in USERS do
			assert(Case.reelRight(text(Case.reel(id))) == false)
			assert(Case.photosRight(text(Case.prints(id))) == false)
		end
		assert(Case.reelRight("123456") == true and Case.photosRight("123456") == true)
		assert(Case.reelRight("123455") == nil and Case.reelRight("12345") == nil and Case.reelRight("12345x") == nil)
		-- Every frame's further on than the last, and every picture later: the light alone says so.
		for k = 2, Case.FRAMES do
			local p, q = Case.frame(k - 1), Case.frame(k)
			assert(q.float - p.float > 0.1 and q.balloon - p.balloon > 0.1)
			assert((q.truck ~= nil) == (k >= Case.TELL))
		end
		for k = 2, #Case.PHOTOS do
			local p, q = Case.PHOTOS[k - 1], Case.PHOTOS[k]
			assert(p.sun - q.sun > 0.1 or (q.moon or 0) - (p.moon or 0) > 0.2, q.what)
		end
		assert(Case.developed(1) == "early" and Case.developed(5) == "ready" and Case.developed(9) == "late")
	end)

	test("pastcase: the switchboard speeds up, and lets two mistakes by but never his call", function()
		for k = 2, Case.CALLS do
			assert(Case.patience(k) < Case.patience(k - 1))
		end
		assert(Case.patience(Case.CALLS) >= 2.5, "time enough to read and tap on a phone")
		for seed = 1, 40 do
			local want = Case.board(seed)
			for k, n in want do
				assert(n >= 1 and n <= #Case.LINES and n ~= want[k - 1])
			end
			local function with(lost)
				local got = table.clone(want)
				for _, k in lost do
					got[k] = 0
				end
				return Case.boardRight(seed, text(got))
			end
			assert(with({}) == true and with({ 1, 2 }) == true)
			assert(with({ 1, 2, 3 }) == false and with({ Case.CALLS }) == false)
		end
		assert(Case.boardRight(1, "12") == nil)
	end)

	test("pastcase: up the mast, a slip always lands on the deck below, and calm outlasts the wind", function()
		local Clues = require("../src/shared/PastClues")
		local M = Clues.MAST
		for k = 1, #M.decks do
			local L = Clues.ladder(k)
			assert((L.to - L.from) % 2 == 0, "a truss is a whole number of twos high")
			assert(L.out > Clues.mastHalf(L.from) + 1, "clear of the mast's legs")
			if k > 1 then
				-- (A climber hangs about 1.5 off the ladder and drifts 2.6 studs a second for the fall.)
				local D = Clues.deck(k - 1)
				local v = L.side * (L.out + 1.5)
				local drift = L.side * 2.6 * math.sqrt(2 * (L.to - L.from) / 196.2)
				for _, x in { v, v + drift } do
					assert(x > D.v0 + 0.5 and x < D.v1 - 0.5, `ladder {k}: over the edge`)
				end
			end
			-- Whatever deck's over a ladder is out of its climber's way.
			for j = k + 1, #M.decks do
				local D = Clues.deck(j)
				assert(D.y > L.to + 8)
			end
		end
		local w = Case.WIND
		assert(w.every - w.gust - w.warn > w.gust + w.warn)
		assert(Case.wind(0) == "calm" and Case.wind(w.every - w.gust - 0.1) == "warn" and Case.wind(w.every - 0.1) == "gust")
	end)

	test("pastcase: the safe's numbers are the player's own, and each well away from the last", function()
		local seen = {}
		for id = 1, 200 do
			local c = Case.combo(id)
			local last = 0
			for _, n in c do
				assert(n >= 0 and n < Case.DIAL and Case.dialOff(n, last) >= 8, "too close to tell apart")
				assert(Case.tick(n, n) == 1 and Case.tick(n + 1, n) < 0.9 and Case.tick(n + 12, n) == 0)
				last = n
			end
			seen[table.concat(c, "-")] = true
		end
		local kinds = 0
		for _ in seen do
			kinds += 1
		end
		assert(kinds > 150, "a friend's numbers are no use")
	end)

	-- ---- Steele Mansion -------------------------------------------------------------------------

	local Manor = require("../src/shared/PastManor")
	local solids = {}
	do
		local out = {}
		Manor.shell(out, "#ffffff", "#ffffff")
		Manor.rooms(out)
		for _, p in out do
			if p.solid then
				table.insert(solids, p)
			end
		end
	end
	-- Whether a straight line from p to q (u, y, v) meets piece b, `fat` studs bigger each way.
	local function meets(b, p, q, fat)
		local c, s = math.cos(b.ry or 0), math.sin(b.ry or 0)
		local half = { b.w / 2, b.h / 2, b.d / 2 }
		if (b.rz or 0) ~= 0 then
			half = { b.h / 2, b.w / 2, b.d / 2 } -- (a post, its length along its own x)
		end
		local function own(o)
			local du, dv = o[1] - b.u, o[3] - b.v
			return { du * c - dv * s, o[2] - b.y, du * s + dv * c }
		end
		local a, z = own(p), own(q)
		local t0, t1 = 0, 1
		for i = 1, 3 do
			local h, d = half[i] + (if i == 2 then 0 else fat), z[i] - a[i]
			if math.abs(d) < 1e-9 then
				if math.abs(a[i]) > h then
					return false
				end
			else
				local x, y = (-h - a[i]) / d, (h - a[i]) / d
				t0, t1 = math.max(t0, math.min(x, y)), math.min(t1, math.max(x, y))
			end
		end
		return t0 < t1
	end
	local function clear(p, q, fat)
		for _, b in solids do
			if meets(b, p, q, fat) then
				return false, b.n
			end
		end
		return true
	end
	local F1, F2, G = Manor.F1, Manor.F2, Manor.Y
	-- From the gate, round the west side, in at the kitchen, over the hall, up and into the study.
	local WAY = {
		{ 0, G, -44 }, { -62, G, -44 }, { -62, G, 56 }, { -34, G, 56 }, { -27, G, 52 }, { -20.4, G, 42 }, { -20.4, F1, 31.4 },
		{ -14, F1, 31 }, { -14, F1, 14 }, { -15, F1, 8 }, { -10.4, F1, 8 }, { -10.4, F1, 29.6 }, { 10.6, F2, 29.6 }, { 10.6, F2, 19.7 }, { 15, F2, 19.7 }, { 31, F2, 17 },
	}
	local STEP = 1.6 -- studs of the way in each 0.1 s: a walk
	local spots = {}
	for i = 2, #WAY do
		local p, q = WAY[i - 1], WAY[i]
		local n = math.ceil(math.sqrt((q[1] - p[1]) ^ 2 + (q[3] - p[3]) ^ 2) / STEP)
		for k = 0, n - 1 do
			local x = k / n
			table.insert(spots, { p[1] + (q[1] - p[1]) * x, p[2] + (q[2] - p[2]) * x, p[3] + (q[3] - p[3]) * x })
		end
	end
	local function seen(s, t)
		for _, g in Manor.GUARDS do
			if Manor.lit(g, t, s[1], s[2], s[3]) then
				local u, v = Manor.guardAt(g, t)
				for _, h in { 3.4, 4.6 } do
					if clear({ u, g.y + 4.4, v }, { s[1], s[2] + h, s[3] }, 0) then
						return g.name
					end
				end
			end
		end
		return nil
	end

	test("pastcase: the mansion's rooms join up, and its guards walk clear of the furniture", function()
		for i = 2, #WAY do
			local p, q = WAY[i - 1], WAY[i]
			if p[2] == q[2] then
				local ok, n = clear({ p[1], p[2] + 2.5, p[3] }, { q[1], q[2] + 2.5, q[3] }, 0.9)
				assert(ok, `the way in, leg {i}: {n}`)
			end
		end
		for _, g in Manor.GUARDS do
			local ok, n = clear({ g.a[1], g.y + 2.5, g.a[2] }, { g.b[1], g.y + 2.5, g.b[2] }, 0.9)
			assert(ok, `{g.name}: walks into {n}`)
			-- No jumps as he turns or starts his round again.
			local u0, v0, a0 = Manor.guardAt(g, 0)
			for k = 1, math.ceil(Manor.round(g) * 20) + 5 do
				local u, v, a = Manor.guardAt(g, k / 20)
				local turn = math.abs((a - a0 + math.pi) % (2 * math.pi) - math.pi)
				assert(math.abs(u - u0) + math.abs(v - v0) < 0.8 and turn < 0.6, `{g.name} jumps at {k / 20}`)
				u0, v0, a0 = u, v, a
			end
		end
	end)

	test("pastcase: it can be done whenever you come, but not by just running through", function()
		local caught = 0
		for start = 0, 55, 5 do
			-- Every spot of the way that can be stood on unseen, a tenth of a second at a time.
			local here = { [1] = true }
			local done
			for k = 1, 1200 do
				local t = start + k / 10
				local near = {}
				for i in here do
					near[i], near[math.max(1, i - 1)], near[math.min(#spots, i + 1)] = true, true, true
				end
				here = {}
				for i in near do
					if not seen(spots[i], t) then
						here[i] = true
					end
				end
				if here[#spots] then
					done = k / 10
					break
				end
			end
			assert(done, `from {start} s: no way through`)
			assert(done < 90, `from {start} s: {done} s of waiting about`)
			for i, s in spots do
				if seen(s, start + i / 10) then
					caught += 1
					break
				end
			end
		end
		assert(caught >= 8, `only {caught} of 12 blind runs are caught`)
	end)

	test("pastcase: played through in order, from where each thing is, and kept", function()
		local quests = { state = { [7] = {} }, loaded = { [7] = true } }
		function quests:mark(id, key, value)
			self.state[id][key] = value
		end
		local where = "dottie"
		local s = Server.new({
			sideQuests = quests,
			at = function(what, k)
				return where == if k then `{what}{k}` else what
			end,
		})
		local now = 100
		local function act(action, a)
			return s:act(7, action, a, 0, 0, 0, now)
		end
		assert(Case.nextLine(Case.decode(s:encode(7))) == Case.NEXT.met)
		where = "truck5"
		assert(act("truck", 5) == nil, "Dottie first")
		where = "dottie"
		assert(act("met") == "ok" and act("met") == nil)
		assert(act("truck", 5) == nil, "not from across town")
		where = "truck4"
		assert(act("truck", 4) == "wrong" and act("truck", 99) == nil)
		where = "jukebox"
		local songs = table.concat(Case.songs(7), "-")
		assert(act("songs", songs) == nil, "not before the truck")
		where = "truck5"
		assert(act("truck", 5) == "right" and act("truck", 5) == nil)
		where = "jukebox"
		assert(act("songs", "1-1-1") == "wrong" and act("songs", songs) == "right")
		where = "reel"
		assert(act("reel", "213456") == "wrong" and act("reel", "123456") == "right")
		where = "darkroom"
		assert(act("prints", "213456") == "wrong" and act("prints", "123456") == "right")
		where = "switchboard"
		assert(act("board", string.rep("1", Case.CALLS)) == nil, "not without sitting down")
		local ok, seed = act("sit")
		assert(ok == "ok")
		assert(act("board", text(Case.board(seed))) == "wrong", "nobody's that quick")
		local _, again = act("sit")
		assert(again ~= seed, "other calls the next time")
		now += Case.BOARD_TIME + 1
		assert(act("board", text(Case.board(again))) == "right")
		assert(act("mend") == nil, "not from the switchboard")
		where = "aerial"
		assert(act("mend") == "right" and act("mend") == nil)
		where = "tape"
		assert(act("air", "3-4-5-10") == "wrong" and act("air", "4-5-9") == nil and act("air", "4-5-9-10") == "right")
		where = "safe"
		local combo = Case.combo(7)
		assert(act("safe", "1-1-1") == "wrong" and act("safe", "x") == nil)
		assert(act("safe", table.concat(combo, "-")) == "right")
		-- The truck: from Steele's gates, and no quicker than it drives.
		local Run = require("../src/shared/PastRun")
		where = "gates"
		assert(act("trailed") == nil and act("trail") == "ok")
		where = "trailed"
		now += 10
		assert(act("trailed") == nil, "it's not there yet")
		now += Run.TRAIL_TIME
		assert(act("trailed") == "right")
		assert(act("wake") == nil and act("raced") == nil)
		where = "tomorrow"
		assert(act("run") == nil and act("wake") == "right")
		-- The race: not in a flash, not after midnight, and as many goes as it takes.
		where = "square"
		now += 5
		assert(act("raced") == "wrong", "nobody's that quick")
		assert(act("run") == "ok")
		now += Run.TIME + Run.GRACE + 1
		assert(act("raced") == "wrong", "too late")
		assert(act("run") == "ok")
		now += Run.TIME - 5
		s.opts.riding = function()
			return false
		end
		assert(act("raced") == nil, "only in the Tomorrow")
		s.opts.riding = nil
		assert(act("raced") == "right" and not s:home(7))
		where = "stage"
		assert(act("accuse", "3:1-2-4") == "wrong" and act("accuse", "1:1-2-3") == "wrong" and act("accuse", "3:1-1-2") == nil and act("accuse", "3:1-2") == nil)
		assert(act("accuse", "3:3-1-2") == "right")
		assert(act("ride") == nil)
		where = "start"
		assert(act("ride") == "ok" and act("ride") == "ok", "as many tries as they like")
		assert(s:home(7) and not s:home(7), "home once")
		local have = Case.decode(s:encode(7))
		for _, id in Case.KEYS do
			assert(have[id], id)
			-- (Waking the engine goes straight into the race, and the end's today's to tell.)
			assert(id == "free" or id == "home" or (Case.SAYS[id] and #Case.SAYS[id] >= 2), `{id}: someone says what it means`)
		end
		assert(Case.nextLine(have) == nil and Case.at(quests.state[7]) == #Case.STEPS + 1)
		s:forget(7)
		quests.loaded[7] = false
		assert(act("met") == nil and s:encode(7) == nil, "nothing until their save's in")
	end)

	test("pastcase: the truck's way and the race keep to the roads, clear of what stands there", function()
		local Run, Town, Life, Places = require("../src/shared/PastRun"), require("../src/shared/PastTown"), require("../src/shared/PastLife"), require("../src/shared/PastPlaces")
		for name, w in { trail = Run.TRAIL, race = Run.RACE } do
			for s = 0, w.length, 3 do
				local a, b, yaw = Run.point(w, s)
				local a2, b2, yaw2 = Run.point(w, s + 3)
				assert(math.abs((yaw2 - yaw + math.pi) % (2 * math.pi) - math.pi) < 0.45, `{name}: a kink at {s}`)
				for _, p in Life.parked() do
					assert((p.a - a) ^ 2 + (p.b - b) ^ 2 > 8 ^ 2, `{name}: a parked car in the way at {s}`)
				end
			end
		end
		local a, b, yaw = Run.point(Run.RACE, Run.RACE.length)
		local sa, sb = Places.clue("square")
		assert((a - sa) ^ 2 + (b - sb) ^ 2 < 30 and math.cos(yaw) > 0.95, "it ends before the square, facing it")
		assert(Run.GATES[#Run.GATES] < Run.RACE.length)
		-- Flat out it can't be done in a flash; at a steady 50 it's well before midnight.
		assert(Run.RACE.length / 50 < Run.TIME * 0.8 and Run.LEAST > 8)
	end)

	test("pastcase: following the truck: hang back and it leads you there, crowd it or lose it and it doesn't", function()
		local Run = require("../src/shared/PastRun")
		-- Someone who keeps `gap` studs behind (or as near as a car doing 60 can).
		local function chase(gap, look)
			local st = Run.trail()
			local behind = 100
			local t = 0
			while t < 200 do
				t += 1 / 30
				local want = if st.look > 0 or st.waiting then look or gap else gap
				behind += math.clamp(want - behind, -30 / 30, 30 / 30)
				local what = Run.follow(st, 1 / 30, behind, 1)
				if what == "there" or what == "seen" or what == "lost" then
					return what, t, st
				end
			end
			return "nothing", t, st
		end
		local what, t = chase(85)
		assert(what == "there" and t > Run.TRAIL_TIME * 0.85 and t < 110, `{what} after {t}`)
		assert(chase(42) == "seen", "too close when he looks round")
		assert(chase(42, 80) == "there", "close behind, but dropping back for his looks")
		assert(chase(24, 60) == "seen")
		local lost, _, st = chase(260)
		assert(lost == "lost" and st.waiting, "too far back")
		assert(Run.follow(st, 5, 260, 1) == nil and st.waiting, "he waits for someone to follow")
		-- Seen at his second stop: he's back where he last looked round, waiting.
		st = Run.trail()
		st.waiting = false
		while st.looked < 2 or st.look > 0 do
			Run.follow(st, 1 / 30, 90, 1)
		end
		local from = st.from
		for _ = 1, 90 do
			if Run.follow(st, 1 / 30, 10, 1) == "seen" then
				break
			end
		end
		assert(st.waiting and st.s == from and st.looked == 2 and st.v == 0)
		assert(Run.follow(st, 2, 20, 1) == nil and st.waiting, "not with you on his bumper")
		assert(Run.follow(st, 2, 80, 1) == "off")
		-- Their cars in the race: always some way back of someone at speed, on top of someone who isn't.
		assert(Run.chaser(38, 70, 1) < 70 and Run.chaser(10, 20, 1) < 20 and Run.chaser(200, 0, 1) > 60)
	end)
end
