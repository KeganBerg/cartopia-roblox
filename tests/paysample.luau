--!nocheck
-- Tests for shared/PaySample: what a town's changes count for (server/PayStats).
return function(test)
	local P = require("../src/shared/PaySample")
	local function town(level, coins, earned, jobs, races)
		return { level = level, coins = coins, stats = { coinsEarned = earned, jobs = jobs, races = races } }
	end

	test("paysample: jobs, races, gifts and spending are told apart, by level", function()
		local rows = {}
		assert(P.change(rows, town(8, 100, 0, 0, 0), town(8, 350, 250, 2, 0)))
		assert(P.change(rows, town(8, 350, 250, 2, 0), town(9, 850, 750, 2, 1))) -- (a race that levels up)
		assert(P.change(rows, town(9, 850, 750, 2, 1), town(9, 1850, 750, 2, 1)))
		assert(not P.change(rows, town(9, 1850, 750, 2, 1), town(9, 50, 750, 2, 1)))
		assert(not P.change(rows, town(9, 50, 750, 2, 1), town(9, 50, 750, 2, 1)))
		assert(rows.L8.jobs == 250 and rows.L8.done == 2 and rows.L8.races == 500 and rows.L8.other == nil)
		assert(rows.L9.other == 1000 and rows.L9.spent == 1800)
	end)

	test("paysample: a town with odd numbers can't spoil the sums", function()
		local rows = {}
		assert(not P.change(rows, { level = 5, coins = 0 }, { level = 5, coins = 10 }))
		assert(not P.change(rows, town(0 / 0, 0, 0, 0, 0), town(2, 10, 10, 1, 0)))
		P.change(rows, town(3, 0, 0, 0, 0), town(3, math.huge, 0 / 0, 0, 0))
		assert(next(rows) == nil)
	end)

	test("paysample: servers add up, and old junk is dropped", function()
		local day = P.merge(nil, { L8 = { seconds = 1000, busy = 900.4, jobs = 5000 } })
		day = P.merge(day, { L8 = { seconds = 200, busy = 900, races = 1000 }, L50 = { seconds = 60 } })
		assert(day.L8.seconds == 1200 and day.L8.busy == 1800 and day.L8.jobs == 5000 and day.L8.races == 1000)
		assert(day.L50.seconds == 60)
		assert(next(P.merge({ hello = 1, L2 = "x", Lx = {} }, {})) == nil)
		assert(P.hourly(day.L8) == 12000 and P.hourly(day.L8, "jobs") == 10000 and P.hourly(day.L50) == nil)
	end)

	test("paystats: counts time and pay, saves every five minutes, keeps what a failed save couldn't", function()
		local PayStats = require("../src/server/PayStats")
		local t, down, saves, warned = 0, false, {}, 0
		local pay = PayStats.new({
			sample = P,
			store = {
				UpdateAsync = function(_, key, fn)
					if down then
						error("down")
					end
					saves[key] = fn(saves[key])
				end,
			},
			skip = function(id)
				return id == 9
			end,
			clock = function()
				return t
			end,
			date = function()
				return 1798460000
			end,
			warn = function()
				warned += 1
			end,
		})
		pay:changed(1, town(8, 0, 0, 0, 0), town(8, 600, 600, 1, 0))
		pay:changed(9, town(8, 0, 0, 0, 0), town(8, 1e9, 0, 0, 0)) -- (an admin)
		down = true
		for _ = 1, 30 do
			t += 10
			pay:count({ [1] = 8, [2] = 8, [9] = 50 })
		end
		assert(warned == 1 and next(saves) == nil, "the failed save")
		down = false
		for _ = 1, 30 do
			t += 10
			pay:count({ [1] = 8 })
		end
		local day = saves[P.day(1798460000)]
		assert(day.L8.jobs == 600 and day.L8.seconds == 900 and day.L50 == nil, "kept once, admins out")
		assert(day.L8.busy > 100 and day.L8.busy < 200, `busy {day.L8.busy}`)
		pay:keep()
		assert(day.L8.jobs == 600)
	end)
end
