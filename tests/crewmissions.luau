-- Crew missions and crew levels (shared/CrewMissions, server/CrewMissions, shared/CrewLevels).
local Rules = require("../src/shared/CrewMissions")
local Levels = require("../src/shared/CrewLevels")
local Emblems = require("../src/shared/CrewEmblems")
local Missions = require("../src/server/CrewMissions")
local CrewHQ = require("../src/server/CrewHQ")
local Defs = require("../src/shared/EventDefs")

return function(test)
	local WEEK = "2027-01-04"
	local function world()
		local w = { now = 0, week = WEEK, crew = "c", ok = true, done = {}, grew = {} }
		w.hq = CrewHQ.new({ clock = function()
			return w.now
		end, grew = function(id, level)
			table.insert(w.grew, level)
		end })
		w.m = Missions.new({
			clock = function()
				return w.now
			end,
			hq = w.hq,
			weeks = function()
				return w.week, "2026-12-28"
			end,
			crewOf = function(id)
				return if id < 10 then w.crew else nil, w.ok
			end,
			active = function()
				return 2
			end,
			done = function(_, m, all)
				table.insert(w.done, if all then "all" else m.id)
			end,
		})
		return w
	end

	test("crew missions: Kegan's pay, one of each kind, turning each week", function()
		assert(Rules.COINS == 10000 and Rules.ALL == 20000, "his numbers")
		local stats = Defs.stats()
		local seen = {}
		for _, week in { "2027-01-04", "2027-01-11", "2027-01-18", "2027-01-25", "2027-02-01" } do
			local list = Rules.of(week)
			assert(#list == 3, "three")
			for i, m in list do
				assert(table.find(Rules.KINDS[i], m) and stats[m.stat], `{m.stat} is counted`)
				seen[m.id] = true
			end
		end
		for _, kind in Rules.KINDS do
			for _, m in kind do
				assert(seen[m.id], `{m.id} has its turn`)
			end
		end
		assert(Rules.target(Rules.of(WEEK)[1], 1) == 3 * Rules.of(WEEK)[1].each and Rules.target(Rules.of(WEEK)[1], 5) == 5 * Rules.of(WEEK)[1].each, "as big as the crew")
	end)

	test("crew missions: the crew's work adds up and each one pays the fund once", function()
		local w = world()
		local list = Rules.of(WEEK)
		local a = list[1]
		local need = Rules.target(a, 2)
		w.m:count(1, a.stat, need - 1)
		w.m:count(20, a.stat, 500)
		w.m:count(1, "nothing", 5)
		w.m:flush()
		assert(w.m:view("c", 2)[1].n == need - 1 and w.hq:get("c").fund == 0, "nearly")
		w.m:count(2, a.stat, 3)
		w.m:flush(3)
		assert(w.m:view("c", 2)[1].n == need - 1, "not theirs yet")
		w.m:flush(2)
		w.m:flush()
		local v = w.m:view("c", 2)[1]
		assert(v.n == need and v.t == need and w.hq:get("c").fund == 10000, "done, paid")
		for i = 2, 3 do
			w.m:count(1, list[i].stat, 100000)
		end
		w.m:flush()
		w.m:count(1, a.stat, 50)
		w.m:flush()
		w.now = 1000
		w.m:view("c", 2)
		assert(w.hq:get("c").fund == 50000, "30,000 and 20,000 for all three")
		assert(w.hq:get("c").xp == 3 * 100 + 200 and table.concat(w.grew, ",") == "2", "XP, and level 2")
		assert(w.done[1] == a.id and w.done[3] == "all" and #w.done == 3, "the crew hears each once")
		w.week = "2027-01-11"
		assert(w.m:view("c", 2)[1].n == 0, "a new week")
	end)

	test("crew missions: kept while the store doesn't answer", function()
		local w = world()
		local a = Rules.of(WEEK)[1]
		w.m:count(1, a.stat, 4)
		w.ok = false
		w.m:flush()
		w.ok = true
		w.m:flush()
		assert(w.m:view("c", 2)[1].n == 4, "there after all")
	end)

	test("crew levels: every look opens at one level", function()
		local last = -1
		for _, l in Levels.LEVELS do
			assert(l.xp > last, "climbing")
			last = l.xp
		end
		for _, e in Emblems.ALL do
			assert(Levels.opens("emblem", e, Emblems.FIRST), e)
		end
		for _, b in Levels.BANNERS do
			assert(Levels.opens("banner", b.id), b.id)
		end
		for _, g in Levels.GLOWS do
			assert(Levels.opens("glow", g.id), g.id)
		end
		assert(Levels.of(0) == 1 and Levels.of(299) == 1 and Levels.of(300) == 2 and Levels.of(1e9) == #Levels.LEVELS and Levels.of(nil) == 1, "levels")
		local F = Emblems.FIRST
		assert(Levels.locked({ emblem = "🔥", banner = "plain", glow = "crew" }, nil, 1, F) == nil, "from the start")
		assert(Levels.locked({ emblem = "🦁" }, nil, 1, F) == 2 and Levels.locked({ emblem = "🦁" }, nil, 2, F) == nil, "the lion at 2")
		assert(Levels.locked({ glow = "rainbow" }, { glow = "rainbow" }, 1, F) == nil, "what it has stays")
		assert(Levels.locked({ emblem = "💩" }, nil, 99, F) and Levels.locked({ glow = 5 }, nil, 99, F), "no such look")
	end)
end
