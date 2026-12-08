--!nocheck
-- Tests for codes and like goals (server/Codes) and the admin panel's calls to them: each code
-- pays once per player, odd input is turned away, goals pay only once reached, and only the
-- owner can change them.

local Codes = require("../src/server/Codes")
local Admin = require("../src/server/Admin")

local OWNER = 122354997

local function setup(opts)
	opts = opts or {}
	local clock = { t = 1760000000000 }
	local box = { stored = {}, paid = {}, shown = nil, likes = opts.likes, down = false, reached = 0 }
	local codes = Codes.new({
		now = function()
			return clock.t
		end,
		read = function(key)
			if box.down then
				return nil
			end
			local v = box.stored[key]
			return if v == nil then false else v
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
		fetchLikes = function()
			return box.likes
		end,
		pay = function(userId, reward, why)
			table.insert(box.paid, { userId = userId, reward = reward, why = why })
			return true
		end,
		show = function(likes, goals)
			box.shown = { likes = likes, goals = goals }
		end,
		reached = function()
			box.reached += 1
		end,
	})
	codes:refresh()
	return codes, clock, box
end

return function(test)
	test("codes: a new store starts with the approved code and goals", function()
		local codes, _, box = setup()
		assert(box.stored.config, "seeded")
		assert(codes.config.codes.CARTOPIA, "CARTOPIA")
		assert(#codes.config.goals == #Codes.START_GOALS)
	end)

	test("codes: a code pays once per player, typed any way", function()
		local codes, _, box = setup()
		local r, why = codes:redeem(1, " cartopia ")
		assert(r and not why, why)
		assert(#box.paid == 1 and box.paid[1].reward.coins == 1000)
		local r2, why2 = codes:redeem(1, "CARTOPIA")
		assert(r2 == nil and why2 == "used", why2)
		local r3 = codes:redeem(2, "Car-topia!")
		assert(r3, "another player can use it")
		assert(#box.paid == 2)
	end)

	test("codes: unknown, empty and too long codes are turned away", function()
		local codes, _, box = setup()
		assert(select(2, codes:redeem(1, "NOPE")) == "unknown")
		assert(select(2, codes:redeem(1, "   ")) == "bad")
		assert(select(2, codes:redeem(1, 42)) == "bad")
		assert(select(2, codes:redeem(1, string.rep("A", 30))) == "bad")
		assert(#box.paid == 0)
	end)

	test("codes: guessing is slowed down", function()
		local codes, clock = setup()
		for _ = 1, Codes.TRIES do
			codes:redeem(5, "WRONG")
		end
		assert(select(2, codes:redeem(5, "CARTOPIA")) == "slow")
		clock.t += Codes.TRY_EVERY * 1000
		assert(codes:redeem(5, "CARTOPIA"))
	end)

	test("codes: a code with an end date stops working", function()
		local codes, clock = setup()
		assert(codes:setCode("weekend", { coins = 500 }, 2))
		assert(codes:redeem(1, "WEEKEND"))
		clock.t += 2 * 86400000
		assert(select(2, codes:redeem(2, "WEEKEND")) == "expired")
	end)

	test("codes: nothing is paid when the store can't be reached", function()
		local codes, _, box = setup()
		box.down = true
		assert(select(2, codes:redeem(1, "CARTOPIA")) == "busy")
		assert(#box.paid == 0)
	end)

	test("codes: rewards are checked and capped", function()
		local codes = setup()
		assert(not codes:setCode("BIG", { bucks = 99999 }), "over the gem limit")
		assert(not codes:setCode("NONE", {}), "empty reward")
		assert(not codes:setCode("HALF", { coins = 1.5 }), "whole numbers only")
		assert(not codes:setCode("LONG", { coins = 1 }, 999), "days within a year")
		assert(codes:setCode("ok", { coins = 10, sneaky = 5 }))
		assert(codes.config.codes.OK.reward.sneaky == nil)
		assert(Codes.describe({ coins = 1000, bucks = 25, crates = 2 }) == "1,000 coins, 25 gems and 2 Gold Crates")
	end)

	test("like goals: gifts only once reached, once each", function()
		local codes, _, box = setup({ likes = 120 })
		codes:poll()
		assert(box.shown.likes == 120)
		assert(box.reached >= 1, "reached callback")
		assert(codes:waiting(7) == 1)
		local r, why = codes:claim(7, 250)
		assert(r == nil and why == "locked", why)
		assert(codes:claim(7, 100))
		assert(select(2, codes:claim(7, 100)) == "used")
		assert(select(2, codes:claim(7, 333)) == "unknown")
		assert(codes:waiting(7) == 0)
		local info = codes:info(7)
		assert(info.goals[1].claimed and info.goals[1].reached and not info.goals[2].reached)
	end)

	test("like goals: the owner's floor lifts the count, and a failed read keeps the last one", function()
		local codes, _, box = setup({ likes = 10 })
		codes:poll()
		assert(codes:setFloor(600))
		assert(codes:count() == 600)
		assert(codes:waiting(1) == 3)
		box.likes = nil
		codes:poll()
		assert(codes.likes == 10)
		assert(codes:setFloor(0))
		assert(codes:count() == 10)
	end)

	test("like goals: the owner adds, changes and removes goals", function()
		local codes = setup()
		assert(codes:setGoal(2000, { bucks = 100 }))
		assert(codes:setGoal(100, { coins = 50 }))
		assert(#codes.config.goals == 5)
		assert(codes.config.goals[1].reward.coins == 50)
		assert(codes.config.goals[5].likes == 2000)
		assert(codes:removeGoal(2000))
		assert(not codes:removeGoal(12345))
	end)

	test("codes: only the owner reaches them through the admin panel", function()
		local codes = setup()
		local admin = Admin.new({ codes = codes, now = function() return 0 end, players = function() return {} end })
		local ok, why = admin:run({ UserId = 555 }, "codes", "set", "FREE", { reward = { bucks = 1000 } })
		assert(not ok and why == "not allowed")
		assert(codes.config.codes.FREE == nil)
		assert(admin:run({ UserId = OWNER }, "codes", "set", "FREE", { reward = { bucks = 10 }, days = 0 }))
		assert(codes.config.codes.FREE.reward.bucks == 10)
		local ok2, list = admin:run({ UserId = OWNER }, "codes", "list")
		assert(ok2 and #list.codes == 2)
		assert(admin:run({ UserId = OWNER }, "codes", "remove", "free"))
		assert(codes.config.codes.FREE == nil)
	end)
end
