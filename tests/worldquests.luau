--!nocheck
-- Tests for the world quests mixed into Daily and Weekly Goals (shared/WorldQuests, Kegan's pick
-- 2026-12-09): 2 town + 1 world a day, 1 town + 2 world a week, progress from s.stats, the key
-- quest only while keys are left, and quests rolled before the mix drawn again. Runs after
-- ./generous (which applies it).

local Generous = require("../src/shared/Generous")
local WorldQuests = require("../src/shared/WorldQuests")
local GoldenKeys = require("../src/shared/GoldenKeys")
local Towns = require("../src/server/Towns")
local Js = require("../src/shared/Game/__js")

local NOW = 1765250000000 -- 2025-12-09
Js.setClock(function()
	return NOW
end)

local G = "../src/shared/Game/"
local function need(n)
	return require(G .. n)
end

local function count(slots)
	local town, world = 0, 0
	for _, t in slots do
		if WorldQuests.isWorld(t.id) then
			world += 1
		else
			town += 1
		end
	end
	return town, world
end

return function(test)
	Generous.apply(need)
	local data = need("data")
	local store = need("store")

	test("worldquests: the key total matches shared/GoldenKeys", function()
		assert(WorldQuests.KEYS_TOTAL == GoldenKeys.TOTAL, `{WorldQuests.KEYS_TOTAL} vs {GoldenKeys.TOTAL}`)
	end)

	test("worldquests: 2 town + 1 world a day, 1 town + 2 world a week, every day of a month", function()
		local owned = function()
			return true
		end
		for d = 1, 31 do
			local day = string.format("2026-12-%02d", d)
			for _, lv in { 1, 5, 20 } do
				local daily = data.drawTasks(data.DAILY_TASKS, day, lv, owned)
				local t, w = count(daily)
				assert(#daily == 3 and t == 2 and w == 1, `daily {day} lv{lv}: {t}+{w}`)
				local weekly = data.drawTasks(data.WEEKLY_TASKS, day, lv, owned)
				t, w = count(weekly)
				assert(#weekly == 3 and t == 1 and w == 2, `weekly {day} lv{lv}: {t}+{w}`)
				local seen = {}
				for _, s in weekly do
					assert(not seen[s.id], "no repeats")
					seen[s.id] = true
					assert(store.taskDef("weekly", s.id), `def for {s.id}`)
				end
			end
		end
	end)

	test("worldquests: texts and targets as Kegan approved", function()
		local function text(period, id)
			local d = store.taskDef(period, id)
			return store.taskText(period, { id = id, n = d.n(1) })
		end
		assert(text("daily", "w_roll") == "Do 25 Lucky Rolls", text("daily", "w_roll"))
		assert(text("daily", "w_stunt") == "Land a 2,500+ stunt run")
		assert(text("weekly", "w_roll") == "Do 250 Lucky Rolls")
		assert(text("weekly", "w_soccer") == "Score 15 Car Soccer goals")
		assert(text("weekly", "w_boss") == "Beat the weekly boss")
		assert(text("weekly", "w_events") == "Join 2 hourly Hub events")
		assert(text("daily", "w_fish") == "Catch 5 fish")
		assert(text("weekly", "w_fishrare") == "Catch a Rare or better fish")
	end)

	test("worldquests: progress comes from s.stats; the key quest goes once every key's found", function()
		local towns = Towns.new(store, function()
			return NOW
		end)
		towns:open(7, nil)
		towns:tick(7)
		local q = towns:snapshot(7).save.quests
		assert(q and q.wq == WorldQuests.VERSION, "rolled with the mix")
		local t, w = count(q.daily)
		assert(t == 2 and w == 1, "daily mix in a real town")
		local slot = nil
		for _, s in q.daily do
			if WorldQuests.isWorld(s.id) then
				slot = s
			end
		end
		local def = store.taskDef("daily", slot.id)
		towns:_with(7, function(s)
			local stats = table.clone(s.stats or {})
			stats[def.stat] = (stats[def.stat] or 0) + slot.n
			store.useGame.setState({ stats = stats })
		end)
		local s = towns:snapshot(7).save
		assert(store.taskDone(s, "daily", slot), "world quest done from its stat")
		-- No key quest for a Key Master.
		local master = { stats = { goldenKeysAll = GoldenKeys.TOTAL } }
		local keyDef = store.taskDef("weekly", "w_key")
		assert(not WorldQuests.open(keyDef, master), "no key quest with every key found")
		assert(WorldQuests.open(keyDef, { stats = { goldenKeysAll = 3 } }), "key quest with keys left")
	end)

	test("worldquests: quests rolled before the mix are drawn again unless something's claimed", function()
		local day, week = data.dayKey(NOW), data.weekKey(NOW)
		local old = {
			day = day, daily = { { id = "races", n = 3 }, { id = "wins", n = 2 }, { id = "build", n = 1 } }, dayBase = {}, dayDone = {}, dayChest = false,
			week = week, weekly = { { id = "wins", n = 15 }, { id = "build", n = 5 }, { id = "upgrade", n = 8 } }, weekBase = {}, weekDone = { "wins" }, weekChest = false,
		}
		local s = { quests = old, stats = {}, level = 5, buildings = {} }
		local q = store.rolledQuests(s, NOW)
		assert(q and q.wq == WorldQuests.VERSION, "marked")
		local _, w = count(q.daily)
		assert(w == 1, "today's goals get a world quest")
		assert(q.weekly == old.weekly, "a week with a claim is left alone")
		s.quests = q
		assert(store.rolledQuests(s, NOW) == nil, "nothing more to do")
	end)
end
