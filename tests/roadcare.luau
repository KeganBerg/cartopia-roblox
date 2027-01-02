-- shared/RoadCare: how a town's roads age and are repaved; server/RoadCare: what's kept, and when not.
return function(test)
	local Care = require("../src/shared/RoadCare")
	local Road = require("../src/shared/RoadDetail")
	local TODAY = 20800

	local function town(n)
		local out = {}
		for x = 1, n do
			for z = 1, n do
				table.insert(out, `{x},{z}`)
			end
		end
		return out
	end
	local function count(r, roads, want, day)
		local n = 0
		for _, k in roads do
			if Care.look(r, k, day) == want then
				n += 1
			end
		end
		return n
	end

	test("road care: a new town's roads are clean, then used, then about one in three cracks", function()
		local roads = town(20)
		local r = Care.start(1, TODAY)
		assert(count(r, roads, Care.CLEAN, TODAY) == 400)
		assert(count(r, roads, Care.USED, TODAY + 3) == 400)
		assert(count(r, roads, Care.WORN, TODAY + 4) == 0)
		local ten, all = count(r, roads, Care.WORN, TODAY + 10), count(r, roads, Care.WORN, TODAY + 21)
		assert(ten > 20 and ten < all, `{ten} {all}`)
		assert(all > 100 and all < 170, `{all}`)
		-- (No more after that.)
		assert(count(r, roads, Care.WORN, TODAY + 400) == all)
		-- A town from before this has its wear from the start.
		assert(count(Care.start(12, TODAY), roads, Care.WORN, TODAY) > 90)
	end)

	test("road care: repaving makes worn stretches fresh, then they age again", function()
		local roads = town(12)
		local r = Care.start(20, TODAY)
		local worn = count(r, roads, Care.WORN, TODAY)
		local first
		for _, k in roads do
			first = first or (Care.look(r, k, TODAY) == Care.WORN and k or nil)
		end
		assert(#Care.repave(r, roads, first, TODAY) == 1 and Care.look(r, first, TODAY) == Care.FRESH)
		assert(#Care.repave(r, roads, first, TODAY) == 0)
		assert(#Care.repave(r, roads, nil, TODAY) == worn - 1)
		assert(count(r, roads, Care.WORN, TODAY) == 0 and count(r, roads, Care.FRESH, TODAY) == worn)
		assert(Care.look(r, first, TODAY + 2) == Care.CLEAN and Care.look(r, first, TODAY + 3) == Care.USED)
		-- (A stretch that isn't worn, or isn't theirs, can't be.)
		assert(#Care.repave(r, roads, "99,99", TODAY) == 0)
		assert(Care.look(nil, first, TODAY) == Care.USED)
	end)

	test("road care: new stretches are clean, ones taken up are forgotten", function()
		local r = Care.start(20, TODAY)
		local changed, known = Care.sync(r, { "1,1", "1,2" }, nil, TODAY)
		assert(not changed and next(r.laid) == nil)
		changed, known = Care.sync(r, { "1,1", "1,3" }, known, TODAY)
		assert(changed and r.laid["1,3"] == TODAY and Care.look(r, "1,3", TODAY) == Care.CLEAN)
		changed, known = Care.sync(r, { "1,1" }, known, TODAY)
		assert(changed and next(r.laid) == nil)
	end)

	test("road care: a broken record is made safe", function()
		assert(Care.clean(nil, TODAY) == nil and Care.clean({ since = "x" }, TODAY) == nil)
		local r = Care.clean({ since = TODAY + 50, laid = { ["1,2"] = -TODAY - 9, ["bad"] = 3, ["3,4"] = "x" } }, TODAY)
		assert(r.since == TODAY and r.laid["1,2"] == -TODAY and r.laid.bad == nil and r.laid["3,4"] == nil)
	end)

	test("road care: the words on a tile carry its look", function()
		local words = Road.write({ x = -3, z = 14, arms = { true, true, false, false }, xing = { false, false, false, false }, oneWay = -1, drains = { false, false, true, true }, manhole = false })
		local t = Road.read(Road.aged(words, 3, 41))
		assert(t.look == 3 and t.seed == 41 and t.x == -3 and t.z == 14 and t.oneWay == -1)
	end)

	-- A server with one player in it, whose store can be made to fail.
	local function server(raw, level, fails)
		local Keep = require("../src/server/RoadCare")
		local s = { time = TODAY * 86400 + 100, saved = raw, writes = 0, redrawn = 0, later = {}, fails = fails, player = { UserId = 7, Parent = true } }
		s.view = { last = { level = level, roads = town(12) }, ageRoads = function()
			s.redrawn += 1
		end }
		s.keeper = Keep.keeper({
			GetAsync = function()
				assert(not s.fails, "down")
				return s.saved
			end,
			SetAsync = function(_, id, v)
				assert(not s.fails and id == "7", "down")
				s.writes += 1
				s.saved = { since = v.since, laid = table.clone(v.laid) }
			end,
		}, function()
			return s.view
		end, { now = function()
			return s.time
		end, wait = function() end, delay = function(_, f)
			table.insert(s.later, f)
		end })
		s.looks = function()
			return Keep.looks(7, s.view.last.roads)
		end
		s.keeper.join(s.player)
		return s
	end

	test("road care, server: a visit's repaving is kept for the next one", function()
		local s = server(nil, 20)
		assert(s.redrawn == 1 and #s.later == 1)
		s.later[1]()
		assert(s.writes == 1)
		local worn = count(Care.start(20, TODAY), s.view.last.roads, Care.WORN, TODAY)
		local done = s.keeper.ask(s.player, nil)
		assert(#done == worn and worn > 5 and s.looks()(done[1]) == Care.FRESH and s.redrawn == 2)
		-- (Too soon after the last; nothing left to do; not a stretch at all.)
		assert(s.keeper.ask(s.player, nil) == nil)
		s.time += 1
		assert(#s.keeper.ask(s.player, nil) == 0)
		assert(s.keeper.ask(s.player, 5) == nil and s.keeper.ask(s.player, string.rep("1", 40)) == nil)
		s.keeper.leave(s.player)
		assert(s.writes == 2 and s.looks() == nil)
		local again = server(s.saved, 20)
		assert(again.looks()(done[1]) == Care.FRESH and #again.later == 0)
	end)

	test("road care, server: a store that's down costs nobody anything kept", function()
		local s = server({ since = TODAY - 9, laid = {} }, 20, true)
		-- (Couldn't be read: plain roads, no repaving, nothing written over it.)
		assert(s.looks() == nil and s.keeper.ask(s.player, nil) == nil)
		s.fails = false
		s.keeper.leave(s.player)
		s.keeper.close()
		assert(s.writes == 0)
		-- A write that fails is tried again as the server closes.
		s = server(nil, 20)
		s.fails = true
		s.later[1]()
		assert(s.writes == 0)
		s.fails = false
		s.keeper.close()
		assert(s.writes == 1 and s.keeper.writing == 0)
	end)
end
