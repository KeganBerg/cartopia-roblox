--!nocheck
-- Tests for the weekly events and monthly championship (shared/EventDefs, server/Events).

local Defs = require("../src/shared/EventDefs")
local Events = require("../src/server/Events")
local Story = require("../src/shared/Story")

local MON = 1797206400 -- Mon 14 Dec 2026 00:00 UTC (Inferno Rush)

local function world(t0)
	local w = { t = t0, store = {}, boards = {}, info = {}, paid = {}, auras = {}, cars = {}, toasts = {} }
	w.ev = Events.new({
		now = function()
			return w.t
		end,
		read = function(k)
			return w.store[k]
		end,
		write = function(k, v)
			w.store[k] = Events.clean(v, w.t) and v
			return true
		end,
		setPoints = function(b, id, v)
			w.boards[b] = w.boards[b] or {}
			w.boards[b][id] = v
		end,
		top = function(b, n)
			local out = {}
			for id, v in w.boards[b] or {} do
				table.insert(out, { id = id, value = v })
			end
			table.sort(out, function(a, c)
				return a.value > c.value
			end)
			return out
		end,
		setInfo = function(id, v)
			w.info[id] = v
		end,
		getInfo = function(id)
			return w.info[id]
		end,
		pay = function(id, gift, tag)
			table.insert(w.paid, { id = id, gift = gift, tag = tag })
			return true
		end,
		aura = function(id, a)
			table.insert(w.auras, a)
			return true
		end,
		car = function(id, m)
			table.insert(w.cars, m)
			return true
		end,
		toast = function(id, t)
			table.insert(w.toasts, t)
		end,
	})
	return w
end

return function(test)
	test("events: schedule rotates weekly, months by calendar", function()
		assert(Defs.themeAt(MON).id == "inferno")
		assert(Defs.themeAt(MON + 7 * 86400).id == "storm")
		assert(Defs.themeAt(MON + 14 * 86400).id == "frost")
		assert(Defs.themeAt(MON + 21 * 86400).id == "starfall")
		assert(Defs.themeAt(MON + 28 * 86400).id == "inferno")
		assert(Defs.themeAt(MON - 1).id == "starfall", "the week before wraps round")
		assert(Defs.weekKey(MON + 6 * 86400 + 86399) == "2026-12-14")
		assert(Defs.weekKey(MON + 7 * 86400) == "2026-12-21")
		assert(Defs.lastMonthKey(MON) == "2026-11")
		assert(Defs.lastMonthKey(os.time({ year = 2027, month = 1, day = 5, hour = 0 })) == "2026-12")
		assert(Defs.monthEnd(MON) == os.time({ year = 2027, month = 1, day = 1, hour = 0 }))
	end)

	test("events: steps pay 10/25/50/100/200 then +5 each", function()
		local obj = Defs.THEMES[1].objectives[1] -- wins 1,5,10,25,50
		local _, nxt, pts = Defs.progress(obj, 0, Defs.STEP_POINTS, Defs.EXTRA)
		assert(pts == 0 and nxt == 1)
		_, nxt, pts = Defs.progress(obj, 10, Defs.STEP_POINTS, Defs.EXTRA)
		assert(pts == 85 and nxt == 25, pts)
		_, nxt, pts = Defs.progress(obj, 53, Defs.STEP_POINTS, Defs.EXTRA)
		assert(pts == 385 + 15 and nxt == nil, pts)
		assert(Defs.text(obj, 7) == "Win 10 races")
		for _, th in Defs.THEMES do
			assert(#th.objectives == 6, th.id)
			for _, o in th.objectives do
				assert(#o.steps == 5, o.id)
				for i = 2, 5 do
					assert(o.steps[i] > o.steps[i - 1], o.id)
				end
			end
		end
	end)

	test("events: counting pays milestones once and feeds the month", function()
		local w = world(MON + 3600)
		assert(w.ev:load(7, "Kay"))
		for _ = 1, 10 do
			w.ev:count(7, "wins")
		end
		w.ev:count(7, "hubGP", 1)
		local wp, mp = w.ev:points(7)
		assert(wp == 95 and mp == 95 + 50, `{wp} {mp}`) -- the month's own "win 10 races" too
		assert(#w.paid == 0)
		w.ev:count(7, "trials", 1)
		assert(#w.paid == 1 and w.paid[1].gift.rolls == 3, "100 points: 3 rolls")
		w.ev:count(7, "trials", 1)
		assert(#w.paid == 1, "paid once")
		-- A theme title at 500 and the aura at 1,500.
		for _ = 1, 40 do
			w.ev:count(7, "wins")
		end
		for _ = 1, 20 do
			w.ev:count(7, "hubGP")
			w.ev:count(7, "trials")
		end
		for _ = 1, 8 do
			w.ev:count(7, "bossRaces")
		end
		local st = w.ev:state(7)
		assert(table.find(st.titles, "Blaze"), "theme title")
		assert(st.title == "Blaze")
		assert(table.find(w.auras, "ev_inferno"), "theme aura")
		assert(st.w.points >= 1500)
		-- Stats not in this week's theme still count toward nothing this week.
		local before = w.ev:points(7)
		w.ev:count(7, "stuntRuns", 5)
		assert(w.ev:points(7) == before)
		-- Unknown stats are ignored; huge jumps are capped.
		assert(w.ev:count(7, "nope", 99) == 0)
		w.ev:count(7, "driftSec", 100000)
		assert(w.ev.recs[7].w.counts.driftSec == 30)
	end)

	test("events: different cars count once each", function()
		local w = world(MON + 60)
		w.ev:load(1)
		w.ev:count(1, "winCar", 1, "pip")
		w.ev:count(1, "winCar", 1, "pip")
		w.ev:count(1, "winCar", 1, "bug")
		assert(w.ev.recs[1].w.counts.winCars == 2)
	end)

	test("events: week rolls over, places paid after the week", function()
		local w = world(MON + 3600)
		for id = 1, 12 do
			w.ev:load(id, "P" .. id)
			for _ = 1, 13 - id do
				w.ev:count(id, "wins")
			end
			w.ev:save(id, true)
		end
		-- Monday: just over, inside the grace period: not paid yet.
		w.t = MON + 7 * 86400 + 10
		assert(w.ev:claimPlaces(1) == 0)
		w.t = MON + 7 * 86400 + Events.GRACE + 10
		w.ev.cache = {}
		w.paid = {}
		assert(w.ev:claimPlaces(1) == 1, "1st place")
		local st = w.ev:state(1)
		assert(st.theme == "storm" and st.w.points == 0, "new week starts fresh")
		local tr = st.trophies[1]
		assert(tr.k == "inferno" and tr.g == 4 and tr.p == 1)
		assert(st.trophy == 1 and st.champ == "Weekly Champion" and st.title == "Weekly Champion")
		assert(#st.reveal == 1)
		assert(w.paid[1].gift.bucks == 250)
		assert(w.ev:claimPlaces(1) == 0, "once")
		assert(w.ev:claimPlaces(2) == 1 and w.ev:state(2).trophies[1].g == 3)
		assert(w.ev:claimPlaces(4) == 1 and w.ev:state(4).trophies[1].g == 2)
		assert(w.ev:claimPlaces(11) == 1 and w.ev:state(11).trophies[1].g == 1)
		-- The month carries the week's points on.
		local _, mp = w.ev:points(1)
		assert(mp > 0)
		w.ev:seen(1)
		assert(#w.ev:state(1).reveal == 0)
	end)

	test("events: saved records come back clean", function()
		local w = world(MON + 100)
		w.ev:load(5)
		w.ev:count(5, "wins", 1)
		w.ev:leave(5)
		assert(w.store.u_5)
		w.ev:load(5)
		assert(w.ev.recs[5].w.counts.wins == 1)
		local junk = Events.clean({ w = { key = "x", counts = { wins = -4 } }, trophies = { { k = "inferno", g = 9 } }, titles = { 5 } }, MON)
		assert(#junk.trophies == 0 and #junk.titles == 0 and next(junk.w.counts) == nil)
		assert(w.ev:equip(5, 3, nil) == false)
	end)
	test("events: titles won before the city's rename are kept, in its new name, and still worn", function()
		local new = Story.CHAPTERS[5].prize.title
		local rec = Events.clean({ titles = { "Hero of Meridian", "King of Meridian", new, "Top Cop" }, title = "King of Meridian" }, MON)
		assert(#rec.titles == 3 and rec.titles[1] == Story.CHAPTERS[4].prize.title and rec.titles[2] == new and rec.titles[3] == "Top Cop")
		assert(rec.title == new, "it stays on")
	end)
	test("events: a town visit counts once a day", function()
		local w = world(MON + 60)
		w.ev:load(3)
		w.ev:visit(3, 9)
		w.ev:visit(3, 9)
		w.ev:visit(3, 10)
		w.ev:visit(3, 3)
		assert(w.ev.recs[3].w.counts.visits == 2)
	end)
	test("events: a step done says so, the +5 past the last doesn't", function()
		local w = world(MON + 60)
		w.ev:load(4)
		-- (MON's week is Inferno Rush: Win 1/5/10/25/50 races; the month counts wins too.)
		w.ev:count(4, "wins", 1)
		local n = #w.toasts
		assert(n >= 1 and string.find(w.toasts[n], "+10 event points", 1, true), w.toasts[n])
		w.ev:count(4, "wins", 2)
		assert(#w.toasts == n, "no step, no toast")
		w.ev:count(4, "wins", 47)
		local m = #w.toasts
		assert(m > n)
		w.ev:count(4, "wins", 1)
		assert(#w.toasts == m, "the +5 past the last step is quiet")
	end)
end
