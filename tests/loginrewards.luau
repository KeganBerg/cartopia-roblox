--!nocheck
-- Tests for Daily Rewards (the 7-day login streak): shared/LoginRewards (steps, missed days,
-- after Day 7, the menu's view) and server/LoginRewards (one claim a day, two servers, the store
-- failing, the town not loaded).

local Shared = require("../src/shared/LoginRewards")
local Server = require("../src/server/LoginRewards")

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
		-- Miss a day after Day 3.
		rec = { day = d, step = 3, run = 3, total = 3 }
		s, run = Shared.nextOf(rec, d + 2)
		assert(s == 1 and run == 1, "missed day resets")
		-- The view.
		local v = Shared.view({ day = d, step = 3, run = 3, total = 3 }, d)
		assert(v.claimed and v.done == 3 and v.step == 3 and v.run == 3, "claimed today view")
		v = Shared.view({ day = d, step = 3, run = 3, total = 3 }, d + 1)
		assert(not v.claimed and v.done == 3 and v.step == 4 and v.run == 3, "tomorrow's view")
		v = Shared.view({ day = d, step = 3, run = 3, total = 3 }, d + 2)
		assert(not v.claimed and v.done == 0 and v.step == 1 and v.run == 0, "after a miss")
		-- Attribute round trip.
		local back = Shared.decode(Shared.encode({ day = 20500, step = 6, run = 13, total = 40 }))
		assert(back.day == 20500 and back.step == 6 and back.run == 13, "encode/decode")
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
end
