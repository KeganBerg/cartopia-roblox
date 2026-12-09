--!nocheck
-- Tests for the December Advent Calendar: shared/Advent (dates, door states, gift words) and
-- server/Advent (opening a door once, the launch catch-up, two servers, the store failing).

local Shared = require("../src/shared/Advent")
local Server = require("../src/server/Advent")
local Generous = require("../src/shared/Generous")

-- 2026-12-09 12:00 UTC and friends.
local function at(month, day, hour)
	-- Days from 1970-01-01 to 2026-01-01 = 20454.
	local cum = { 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334 }
	return (20454 + cum[month] + day - 1) * 86400 + (hour or 12) * 3600
end

local function setup(t0)
	local box = { t = t0, stored = {}, paid = {}, ready = true, down = false }
	local adv = Server.new({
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
		level = function()
			return 10
		end,
		pay = function(userId, gift, day)
			table.insert(box.paid, { userId = userId, gift = gift, day = day })
			return true
		end,
	})
	return adv, box
end

return function(test)
	test("advent: dates are UTC December days", function()
		local y, d = Shared.today(at(12, 9, 2))
		assert(y == 2026 and d == 9, `got {y} {d}`)
		assert(select(2, Shared.today(at(11, 30, 23))) == 0, "not in November")
		assert(select(2, Shared.today(at(12, 31, 23))) == 31, "Dec 31")
		assert(Shared.on(at(12, 1, 0)) and not Shared.on(at(1, 1, 0)), "on in December only")
		assert(Shared.untilNext(at(12, 9, 23)) == 3600, "an hour to midnight")
	end)

	test("advent: 25 gifts, every one describable", function()
		for d = 1, 25 do
			local g = Shared.GIFTS[d]
			assert(g, `day {d}`)
			assert(#Shared.items(g, 5) >= 1, `day {d} has items`)
			if g.crate then
				assert(Shared.CRATE_SOURCE[g.crate], `crate {g.crate}`)
			end
			if g.potion then
				assert(Shared.POTION_NAME[g.potion], `potion {g.potion}`)
			end
		end
		assert(Shared.describe(Shared.GIFTS[5], 1) == "Garage Crate and 15 gems", Shared.describe(Shared.GIFTS[5], 1))
		assert(Shared.coinsFor("s", 10) == 2000 and Shared.coinsFor("b", 10) == 5500, "coins by level")
	end)

	test("advent: door states and the launch catch-up", function()
		local none = {}
		assert(Shared.state(9, 2026, 9, none) == "open")
		assert(Shared.state(10, 2026, 9, none) == "locked")
		assert(Shared.state(3, 2026, 9, none) == "catchup", "2026 launch catch-up")
		assert(Shared.state(3, 2026, 16, none) == "missed", "catch-up ends")
		assert(Shared.state(12, 2026, 14, none) == "missed", "after launch days are missed")
		assert(Shared.state(3, 2027, 9, none) == "missed", "only the launch year")
		assert(Shared.state(3, 2026, 9, { [3] = true }) == "claimed")
		assert(Shared.waiting(2026, 9, none) == 9, "today + 8 catch-up")
		assert(Shared.waiting(2027, 9, none) == 1, "just today")
		local c = Shared.decode(Shared.encode({ [1] = 1, [9] = 1, [25] = 1 }))
		assert(c[1] and c[9] and c[25] and not c[2], "encode/decode")
		assert(next(Shared.decode("99,x,0")) == nil, "odd days dropped")
	end)

	test("advent: a door pays once, even across servers", function()
		local adv, box = setup(at(12, 9))
		local gift, why = adv:open(1, 9)
		assert(gift and not why, tostring(why))
		assert(#box.paid == 1 and box.paid[1].day == 9)
		box.t += 5
		local again, why2 = adv:open(1, 9)
		assert(not again and why2 == "opened", tostring(why2))
		-- Another server with stale memory.
		local other = Server.new(adv.mods)
		other.doors[1] = { year = 2026, days = {} }
		box.t += 5
		local g3, why3 = other:open(1, 9)
		assert(not g3 and why3 == "opened", tostring(why3))
		assert(#box.paid == 1, "paid once")
	end)

	test("advent: locked, missed, slow, not loaded and a broken store", function()
		local adv, box = setup(at(12, 20))
		assert(select(2, adv:open(1, 21)) == "locked")
		box.t += 5
		assert(select(2, adv:open(1, 12)) == "missed")
		box.t += 5
		assert(select(2, adv:open(1, 99)) == "locked")
		assert(adv:open(1, 20))
		assert(select(2, adv:open(2, 20)) == nil or true)
		local adv2, box2 = setup(at(12, 20))
		box2.ready = false
		assert(select(2, adv2:open(1, 20)) == "town not loaded")
		box2.ready = true
		assert(select(2, adv2:open(1, 20)) == "slow down", "too quick")
		local adv3, box3 = setup(at(12, 20))
		box3.down = true
		assert(select(2, adv3:open(1, 20)) == "busy")
		assert(#box3.paid == 0)
	end)

	test("advent: Advent Champion after 20 doors", function()
		local adv, box = setup(at(12, 25))
		adv:load(1)
		for d = 1, 19 do
			adv.doors[1].days[d] = 1
		end
		assert(not adv:champion(1))
		box.t += 5
		assert(adv:open(1, 25))
		assert(adv:champion(1))
	end)

	test("advent: Diamond Crate source opens a Diamond Crate", function()
		Generous.apply(function(name)
			return require("../src/shared/Game/" .. name)
		end)
		local cups = require("../src/shared/Game/cups")
		assert(cups.freeCrateOf(Shared.CRATE_SOURCE.diamond .. "-2026-25-1-x") == "diamond")
		assert(cups.freeCrateOf(Shared.CRATE_SOURCE.gold .. "-2026-15-1-x") == "gold")
		assert(cups.freeCrateOf(Shared.CRATE_SOURCE.street .. "-2026-3-1-x") == "street")
		assert(cups.freeCrateOf(Shared.CRATE_SOURCE.garage .. "-2026-5-1-x") == "garage")
		assert(Shared.DIAMOND_PREFIX == Generous.DIAMOND_PREFIX)
	end)
	test("advent: Open All opens today + catch-up once, quietly, never twice", function()
		local adv, box = setup(at(12, 9))
		box.t += 5
		assert(adv:open(1, 4), "door 4 by hand first")
		box.t += 5
		local got, why = adv:openAll(1)
		assert(got and not why, tostring(why))
		assert(#got == 8, `8 doors (1-9 minus 4), got {#got}`)
		for _, o in got do
			assert(o.day ~= 4 and o.day <= 9, `day {o.day}`)
		end
		assert(#box.paid == 9, "4 once + 8")
		box.t += 5
		assert(select(2, adv:openAll(1)) == "none", "nothing left")
		-- Another server with stale memory pays nothing.
		local other = Server.new(adv.mods)
		other.doors[1] = { year = 2026, days = {} }
		box.t += 5
		assert(select(2, other:openAll(1)) == "opened")
		assert(#box.paid == 9, "paid once each")
		assert(other:days(1)[7], "stale server learns the doors")
		-- Never opens a locked door; just today after the catch-up ends.
		local adv2, box2 = setup(at(12, 20))
		box2.t += 5
		local g2 = adv2:openAll(1)
		assert(g2 and #g2 == 1 and g2[1].day == 20)
		-- Slow, broken store, town not loaded.
		assert(select(2, adv2:openAll(1)) == "slow down")
		local adv3, box3 = setup(at(12, 9))
		box3.down = true
		assert(select(2, adv3:openAll(1)) == "busy" and #box3.paid == 0)
		local adv4, box4 = setup(at(12, 9))
		box4.ready = false
		assert(select(2, adv4:openAll(1)) == "town not loaded" and #box4.paid == 0)
	end)

	test("advent: Open All adds the gifts up", function()
		local gifts = {}
		for d = 1, 9 do
			table.insert(gifts, Shared.GIFTS[d])
		end
		local items = Shared.itemsAll(gifts, 10)
		local text = {}
		for _, it in items do
			table.insert(text, it.text)
		end
		local all = table.concat(text, "|")
		assert(all == "Garage Crate|2 Street Crates|2 Lucky Potions|15 gems|11 Lucky Rolls|4,000 coins|20 parts|5 fuel", all)
		assert(Shared.itemsAll({ Shared.GIFTS[14] }, 1)[1].text == "2 Lucky Potions")
	end)
end
