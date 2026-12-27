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
		for _, what in { "dottie", "jukebox", "reel", "darkroom", "switchboard", "aerial", "tape" } do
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
		local have = Case.decode(s:encode(7))
		for _, id in Case.KEYS do
			assert(have[id], id)
			assert(Case.SAYS[id] and #Case.SAYS[id] >= 2, `{id}: someone says what it means`)
		end
		assert(Case.nextLine(have) == nil and Case.at(quests.state[7]) == #Case.STEPS + 1)
		s:forget(7)
		quests.loaded[7] = false
		assert(act("met") == nil and s:encode(7) == nil, "nothing until their save's in")
	end)
end
