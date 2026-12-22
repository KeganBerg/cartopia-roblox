--!nocheck
-- Tests for Daily Rewards (the 7-day login streak): shared/LoginRewards (steps, missed days,
-- after Day 7, the menu's view) and server/LoginRewards (one claim a day, two servers, the store
-- failing, the town not loaded).

local Shared = require("../src/shared/LoginRewards")
local Server = require("../src/server/LoginRewards")
local Reminders = require("../src/server/Reminders")

local DAY = 86400
local T0 = 20500 * DAY + 12 * 3600

local function setup()
	local box = { t = T0, stored = {}, paid = {}, ready = true, down = false }
	local srv = Server.new({
		now = function()
			return box.t
		end,
		read = function(key)
			if box.down then
				return false
			end
			return box.stored[key]
		end,
		update = function(key, fn)
			if box.down then
				return false
			end
			local v = fn(box.stored[key])
			if v ~= nil then
				box.stored[key] = v
			end
			return true
		end,
		ready = function()
			return box.ready
		end,
		pay = function(userId, gift, step, day)
			table.insert(box.paid, { userId = userId, gift = gift, step = step, day = day })
			return true
		end,
	})
	return srv, box
end

return function(test)
	test("loginrewards: 7 gifts as approved, every one describable", function()
		assert(#Shared.GIFTS == 7, "7 days")
		local gems = 0
		for step = 1, 7 do
			gems += Shared.GIFTS[step].bucks or 0
			assert(Shared.describe(step, 10) ~= "a gift", `day {step} has words`)
			assert(#Shared.chips(step, 10) > 0, `day {step} has chips`)
		end
		assert(gems == 50, `50 gems a run, got {gems}`)
		local g7 = Shared.GIFTS[7]
		assert(g7.crate == "gold" and g7.rolls == 10 and g7.bucks == 35 and g7.big, "Day 7 prize")
		assert(Shared.RESET_ON_MISS, "a missed day goes back to Day 1")
	end)

	test("loginrewards: steps, missed days and after Day 7", function()
		local rec = Shared.clean(nil)
		local d = 1000
		assert(Shared.nextOf(rec, d) == 1, "first claim is Day 1")
		for step = 1, 7 do
			local s, run = Shared.nextOf(rec, d)
			assert(s == step and run == step, `day {step}: got {s} {run}`)
			rec = { day = d, step = s, run = run, total = rec.total + 1 }
			assert(Shared.nextOf(rec, d) == nil, "claimed today")
			d += 1
		end
		local s, run = Shared.nextOf(rec, d)
		assert(s == 1 and run == 8, `after Day 7 back to Day 1, run goes on: {s} {run}`)
		-- Miss two days after Day 3: back to Day 1, shield or not.
		rec = Shared.clean({ day = d, step = 3, run = 3, total = 3 })
		s, run = Shared.nextOf(rec, d + 3)
		assert(s == 1 and run == 1, "two missed days reset")
		-- Miss one day with a shield this week: saved, the run goes on.
		local saved
		s, run, saved = Shared.nextOf(rec, d + 2)
		assert(s == 4 and run == 4 and saved, `shield saves one missed day: {s} {run} {saved}`)
		-- The shield already spent this week: one missed day resets.
		rec = Shared.clean({ day = d, step = 3, run = 3, total = 3, shield = Shared.weekOf(d + 2) })
		s, run, saved = Shared.nextOf(rec, d + 2)
		assert(s == 1 and run == 1 and not saved, "no second shield in a week")
		-- The view.
		local v = Shared.view({ day = d, step = 3, run = 3, total = 3 }, d)
		assert(v.claimed and v.done == 3 and v.step == 3 and v.run == 3, "claimed today view")
		v = Shared.view({ day = d, step = 3, run = 3, total = 3 }, d + 1)
		assert(not v.claimed and v.done == 3 and v.step == 4 and v.run == 3, "tomorrow's view")
		v = Shared.view(Shared.clean({ day = d, step = 3, run = 3, total = 3 }), d + 3)
		assert(not v.claimed and v.done == 0 and v.step == 1 and v.run == 0, "after a miss")
		v = Shared.view(Shared.clean({ day = d, step = 3, run = 3, total = 3 }), d + 2)
		assert(not v.claimed and v.saved and v.step == 4 and v.run == 3, "saved view")
		-- Attribute round trip.
		local back = Shared.decode(Shared.encode(Shared.clean({ day = 20500, step = 6, run = 13, total = 40, best = 20, ms = 3, shield = 2930 })))
		assert(back.day == 20500 and back.step == 6 and back.run == 13 and back.best == 20 and back.ms == 3 and back.shield == 2930, "encode/decode")
		local old = Shared.decode("20500,6,13")
		assert(old and old.run == 13 and old.best == 13 and old.ms == 0, "old attribute still reads")
		assert(Shared.decode("1,2,3,4") == nil, "half a new attribute")
		assert(Shared.decode("junk") == nil and Shared.decode(nil) == nil, "bad attribute")
	end)

	test("loginrewards: one claim a day, even across servers", function()
		local a, box = setup()
		local got = a:claim(1)
		assert(got and got.step == 1 and #box.paid == 1, "day 1 paid")
		box.t += 5
		local again, why = a:claim(1)
		assert(again == nil and why == "claimed" and #box.paid == 1, "no second pay today")
		-- Another server with a stale copy (loaded before the claim).
		local b = Server.new(a.mods)
		b.recs[1] = Shared.clean(nil)
		local other, why2 = b:claim(1)
		assert(other == nil and why2 == "claimed" and #box.paid == 1, `other server didn't pay: {why2}`)
		-- Next day, day 2.
		box.t += DAY
		got = a:claim(1)
		assert(got and got.step == 2 and got.run == 2 and #box.paid == 2, "day 2")
		assert(box.stored.u_1.total == 2, "total kept")
	end)

	test("loginrewards: weeks start Monday, streak prizes once ever, shield across servers", function()
		-- 2026-12-21 was a Monday (day 20808); Sunday 20807 is the week before.
		assert(Shared.weekOf(20808) == Shared.weekOf(20814) and Shared.weekOf(20807) == Shared.weekOf(20808) - 1, "Monday weeks")
		assert(#Shared.MILESTONES == 3 and Shared.MILESTONES[1].at == 7 and Shared.MILESTONES[2].at == 14 and Shared.MILESTONES[3].at == 30, "7, 14, 30")
		assert(Shared.MILESTONES[2].aura == "streakflame" and Shared.MILESTONES[3].crate == "diamond", "Kegan's prizes")
		for i = 1, 3 do
			assert(#Shared.milestoneItems(i) > 0, `milestone {i} has rows`)
		end
		local a, box = setup()
		local won = {}
		a.mods.milestone = function(_, i)
			table.insert(won, i)
		end
		-- 30 days in a row (one shield on day 10).
		for day = 1, 31 do
			if day == 10 then
				box.t += DAY -- skip a day
			end
			local got = a:claim(1)
			assert(got, `day {day} claimed`)
			assert(got.saved == (day == 10), `shield only on day 10 (day {day})`)
			box.t += DAY
		end
		assert(#won == 3 and won[1] == 1 and won[2] == 2 and won[3] == 3, `each prize once: {#won}`)
		local rec = box.stored.u_1
		assert(rec.run == 31 and rec.best == 31 and rec.ms == 7, `run {rec.run} best {rec.best} ms {rec.ms}`)
		assert(Shared.titleOf(rec) == "legend", "best title")
		-- Streak broken and rebuilt: no prize twice.
		box.t += 3 * DAY
		for _ = 1, 8 do
			a:claim(1)
			box.t += DAY
		end
		assert(#won == 3, "prizes never twice")
		assert(box.stored.u_1.best == 31, "best kept")
	end)

	test("loginrewards: slow, not loaded and a broken store", function()
		local a, box = setup()
		box.ready = false
		local got, why = a:claim(1)
		assert(got == nil and why == "town not loaded" and #box.paid == 0, "town not loaded")
		box.ready = true
		local _, slow = a:claim(1)
		assert(slow == "slow down", "too quick")
		box.t += 2
		box.down = true
		local b = Server.new(a.mods)
		local _, busy = b:claim(1)
		assert(busy == "busy" and #box.paid == 0, "store down, nothing paid")
		box.down = false
		box.t += 2
		got = b:claim(1)
		assert(got and got.step == 1 and #box.paid == 1, "works once the store is back")
	end)
	test("loginrewards: daily reminder lands tomorrow, before the streak breaks", function()
		for _, h in { 0.1, 1, 6, 12, 18, 23, 23.9 } do
			local now = 20808 * DAY + math.floor(h * 3600)
			local t = Reminders.when(now)
			local tomorrow = 20809 * DAY
			assert(t >= tomorrow + 1800, `after tomorrow's gift unlocks ({h}h)`)
			assert(t < tomorrow + DAY, `before the streak breaks ({h}h)`)
			assert(t > now + 3600, `in the future ({h}h)`)
		end
		local b = Reminders.body(20809 * DAY + 3600, 5)
		assert(b.payload.scheduleTime == "2026-12-22T01:00:00Z", b.payload.scheduleTime)
		assert(b.payload.parameters.days.stringValue == "5", "streak days")
		assert(b.source.universe == "universes/10771588518", "Cartopia's universe")
		-- A claim tells the reminder hook the streak length.
		local seen
		local srv = Server.new({ now = function() return T0 end, read = function() return nil end, update = function(_, fn) fn(nil) return true end, ready = function() return true end, pay = function() return true end, claimed = function(u, run) seen = { u, run } end })
		local got = srv:claim(7)
		assert(got and seen and seen[1] == 7 and seen[2] == 1, "claimed hook")
	end)
end
