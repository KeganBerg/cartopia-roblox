--!nocheck
-- Tests for car trades (server/Trades): which cars can be traded, requests and answers, offers
-- that un-ready both, the countdown before Confirm, the swap, and that nothing swaps on a no.

local Trades = require("../src/server/Trades")
local Purchases = require("../src/server/Purchases")

local DEFS = {
	beetle = { id = "beetle", price = 3000 },
	vette = { id = "vette", price = 40000 },
	packcar = { id = "packcar", price = 0, pack = true },
	gemcar = { id = "gemcar", price = 0, bucks = 50 },
	nightfall = { id = "nightfall", price = 24000, season = 1 },
	hyper = { id = "hyper", price = 250000 },
	hover = { id = "hover", price = 280000 },
}
local PI = { beetle = 30, vette = 63, packcar = 70, gemcar = 75, nightfall = 75, hyper = 91, hover = 91 }

local function fake()
	local t = { clock = 100, sent = {}, gone = {}, commits = {} }
	t.garage = {
		[1] = { { uid = "a1", model = "beetle", color = "#ff0000" }, { uid = "a2", model = "vette", color = "#00ff00", finish = "gold" }, { uid = "a3", model = "packcar" } },
		[2] = { { uid = "b1", model = "beetle" }, { uid = "b2", model = "gemcar" }, { uid = "b3", model = "nightfall" } },
		[3] = { { uid = "c1", model = "beetle" }, { uid = "c2", model = "hyper" } },
	}
	t.best = {}
	t.trades = Trades.new({
		clock = function()
			return t.clock
		end,
		send = function(id, payload)
			t.sent[id] = t.sent[id] or {}
			table.insert(t.sent[id], payload)
		end,
		here = function(id)
			return t.garage[id] ~= nil and not t.gone[id]
		end,
		cars = function(id)
			return t.garage[id]
		end,
		def = function(model)
			return DEFS[model]
		end,
		pi = function(c)
			return PI[c.model] + (c.tune or 0)
		end,
		best = function(id)
			return t.best[id]
		end,
		name = function(id)
			return "P" .. id
		end,
		commit = function(a, aGive, b, bGive)
			table.insert(t.commits, { a, aGive, b, bGive })
			return t.commitResult ~= false, nil
		end,
	})
	function t.last(id)
		local list = t.sent[id] or {}
		return list[#list]
	end
	return t
end

-- Opens a trade between 1 and 2 (or `a` and `b`) and returns it.
local function open(t, a, b)
	local id = assert(t.trades:request(a or 1, b or 2))
	assert(t.trades:answer(b or 2, id, true))
	return t.trades:tradeOf(a or 1)
end

return function(test)
	test("only earned cars can be traded", function()
		assert(Trades.tradable(DEFS.beetle))
		assert(Trades.tradable({ price = 100 }))
		local ok, why = Trades.tradable(DEFS.packcar)
		assert(not ok and why == "pack")
		ok, why = Trades.tradable(DEFS.gemcar)
		assert(not ok and why == "gems")
		ok, why = Trades.tradable(DEFS.nightfall)
		assert(not ok and why == "pass")
		ok, why = Trades.tradable(nil)
		assert(not ok and why == "unknown")
	end)

	test("a request pops up for the other player and a yes opens the trade for both", function()
		local t = fake()
		local id = assert(t.trades:request(1, 2))
		assert(t.last(2).kind == "invite" and t.last(2).name == "P1")
		assert(#t.trades:invitesFor(2) == 1)
		assert(t.trades:answer(2, id, true))
		assert(t.last(1).kind == "trade" and t.last(2).kind == "trade")
		assert(t.last(1).them.name == "P2")
		local _, why = t.trades:request(3, 1)
		assert(why == "they're trading")
		_, why = t.trades:request(1, 1)
		assert(why == "no")
	end)

	test("a no tells the asker and stops asking again for a bit", function()
		local t = fake()
		local id = assert(t.trades:request(1, 2))
		assert(t.trades:answer(2, id, false))
		assert(t.last(1).kind == "declined")
		assert(t.trades:tradeOf(1) == nil)
		local _, why = t.trades:request(1, 2)
		assert(why == "wait")
		t.clock += Trades.ASK_AGAIN + 1
		t.trades:tick()
		assert(t.trades:request(1, 2))
	end)

	test("requests run out", function()
		local t = fake()
		local id = assert(t.trades:request(1, 2))
		t.clock += Trades.INVITE + 1
		local ok, why = t.trades:answer(2, id, true)
		assert(not ok and why == "expired")
	end)

	test("offers must be the player's own tradable cars, up to MAX", function()
		local t = fake()
		open(t)
		local ok, why = t.trades:offer(1, { "a3" })
		assert(not ok and why == "pack")
		ok, why = t.trades:offer(1, { "b1" })
		assert(not ok and why == "gone")
		ok, why = t.trades:offer(1, { "a1", "a1" })
		assert(not ok and why == "bad")
		ok, why = t.trades:offer(1, { "a1", "a2", "a1", "a2", "a1" })
		assert(not ok and why == "too many")
		ok, why = t.trades:offer(2, { "b3" })
		assert(not ok and why == "pass")
		assert(t.trades:offer(1, { "a1", "a2" }))
		local v = t.last(2)
		assert(#v.them.offer == 2 and v.them.offer[2].finish == "gold")
	end)

	test("ready needs a car, both ready counts down, then both confirm swaps", function()
		local t = fake()
		open(t)
		local ok, why = t.trades:setReady(1, true)
		assert(not ok and why == "add a car")
		assert(t.trades:offer(1, { "a2" }))
		assert(t.trades:offer(2, { "b1" }))
		assert(t.trades:setReady(1, true))
		assert(t.trades:tradeOf(1).stage == "pick")
		assert(t.trades:setReady(2, true))
		assert(t.trades:tradeOf(1).stage == "count")
		ok, why = t.trades:confirm(1)
		assert(not ok and why == "not yet")
		t.clock += Trades.COUNTDOWN
		t.trades:tick()
		assert(t.trades:tradeOf(1).stage == "confirm")
		assert(t.trades:confirm(1))
		assert(#t.commits == 0)
		assert(t.trades:confirm(2))
		assert(#t.commits == 1)
		local c = t.commits[1]
		assert(c[1] == 1 and c[2][1] == "a2" and c[3] == 2 and c[4][1] == "b1")
		assert(t.last(1).kind == "done" and t.last(1).got == 1)
		assert(t.trades:tradeOf(1) == nil and t.trades:tradeOf(2) == nil)
		-- A wait before the next trade.
		local _, why2 = t.trades:request(1, 3)
		assert(why2 == "trade wait")
	end)

	test("changing an offer un-readies both, even in the countdown", function()
		local t = fake()
		open(t)
		assert(t.trades:offer(1, { "a2" }))
		assert(t.trades:offer(2, { "b1" }))
		assert(t.trades:setReady(1, true))
		assert(t.trades:setReady(2, true))
		assert(t.trades:offer(1, { "a1" }))
		local tr = t.trades:tradeOf(1)
		assert(tr.stage == "pick" and not tr.ready[1] and not tr.ready[2])
	end)

	test("a car that left the garage stops the swap", function()
		local t = fake()
		open(t)
		assert(t.trades:offer(1, { "a2" }))
		assert(t.trades:offer(2, { "b1" }))
		assert(t.trades:setReady(1, true))
		assert(t.trades:setReady(2, true))
		t.clock += Trades.COUNTDOWN
		t.trades:tick()
		table.remove(t.garage[1], 2) -- sold a2
		assert(t.trades:confirm(1))
		local ok, why = t.trades:confirm(2)
		assert(not ok and why == "gone")
		assert(#t.commits == 0)
		assert(t.last(1).kind == "closed")
	end)

	test("a failed save closes the trade without a swap message", function()
		local t = fake()
		t.commitResult = false
		open(t)
		assert(t.trades:offer(1, { "a1" }))
		assert(t.trades:offer(2, { "b1" }))
		t.trades:setReady(1, true)
		t.trades:setReady(2, true)
		t.clock += Trades.COUNTDOWN
		t.trades:tick()
		t.trades:confirm(1)
		local ok = t.trades:confirm(2)
		assert(not ok)
		assert(t.last(1).kind == "closed" and t.last(1).why == "failed")
		assert(t.trades:tradeOf(1) == nil)
	end)

	test("leaving cancels and tells the other player", function()
		local t = fake()
		open(t)
		t.trades:leave(2)
		assert(t.trades:tradeOf(1) == nil)
		assert(t.last(1).kind == "closed" and t.last(1).why == "cancelled" and t.last(1).name == "P2")
	end)

	test("idle trades close", function()
		local t = fake()
		open(t)
		t.clock += Trades.IDLE + 1
		t.trades:tick()
		assert(t.trades:tradeOf(1) == nil and t.last(2).why == "timeout")
	end)

	test("PI limit: a car can't go to a player whose own top PI is far under it", function()
		local t = fake()
		t.garage[2] = { { uid = "b1", model = "beetle" } }
		assert(t.trades:limit(2) == 30 + Trades.STEP)
		assert(t.trades:limit(3) == 91 + Trades.STEP)
		open(t, 3, 2)
		local ok, why = t.trades:offer(3, { "c2" })
		assert(not ok and why == "too fast")
		assert(#t.trades:tradeOf(3).offers[3] == 0)
		assert(t.trades:offer(3, { "c1" }))
		-- Down is fine: the fast player may take any car under their own limit.
		assert(t.trades:offer(2, { "b1" }))
		local v = t.last(2)
		assert(v.me.max == 30 + Trades.STEP and v.them.max == 91 + Trades.STEP)
		assert(v.them.offer[1].pi == 30)
	end)

	test("PI limit: exactly at the limit is fine, one over isn't, and tuning counts", function()
		local t = fake()
		t.garage[2] = { { uid = "b1", model = "beetle" } }
		t.garage[1] = { { uid = "a1", model = "beetle", tune = Trades.STEP }, { uid = "a2", model = "beetle", tune = Trades.STEP + 1 } }
		open(t)
		assert(t.trades:offer(1, { "a1" }))
		local ok, why = t.trades:offer(1, { "a2" })
		assert(not ok and why == "too fast")
	end)

	test("PI limit: cars got in trades never raise it, so trades can't be chained upwards", function()
		local t = fake()
		t.garage[2] = {
			{ uid = "b1", model = "beetle" },
			{ uid = "b2", model = "vette", traded = true },
			{ uid = "t0123456789abcd", model = "hyper" }, -- traded before cars were marked
		}
		assert(t.trades:limit(2) == 30 + Trades.STEP)
		-- A Top Towns prize car has the same kind of uid, but was won.
		table.insert(t.garage[2], { uid = "t0123456789abce", model = "hover" })
		assert(t.trades:limit(2) == 91 + Trades.STEP)
	end)

	test("PI limit: trading a top car away keeps the limit it earned", function()
		local t = fake()
		t.garage[2] = { { uid = "x", model = "vette", traded = true } }
		t.best[2] = 63
		assert(t.trades:limit(2) == 63 + Trades.STEP)
		t.garage[2], t.best[2] = {}, nil
		assert(t.trades:limit(2) == Trades.FLOOR + Trades.STEP)
	end)

	test("PI limit: checked again at the swap (the top car sold, or a car tuned up)", function()
		for _, how in { "sold", "tuned" } do
			local t = fake()
			t.garage[2] = { { uid = "b1", model = "beetle" }, { uid = "b2", model = "vette" } }
			open(t)
			assert(t.trades:offer(1, { "a2" }))
			assert(t.trades:offer(2, { "b1" }))
			t.trades:setReady(1, true)
			t.trades:setReady(2, true)
			t.clock += Trades.COUNTDOWN
			t.trades:tick()
			if how == "sold" then
				table.remove(t.garage[2], 2)
			else
				t.garage[1][2].tune = Trades.STEP + 1
			end
			assert(t.trades:confirm(1))
			local ok, why = t.trades:confirm(2)
			assert(not ok and why == "too fast" and #t.commits == 0)
			assert(t.last(1).kind == "closed" and t.last(1).why == "too fast")
		end
	end)

	test("the town's own store keeps the traded mark through paint and a save", function()
		local store = require("../src/shared/Game/store")
		local cars = { { uid = "tq", model = "civic", color = "#112233", upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 }, traded = true } }
		local g = store.useGame
		local before = g.getState()
		g.setState({ cars = cars, coins = 1e6, parts = 1e4, level = 20, stats = { tradePi = 63 } })
		g.getState().upgradeCar("tq", "engine")
		local c = g.getState().cars[1]
		assert(c.upgrades.engine == 1 and c.traded == true, "upgrading dropped the mark")
		assert(g.getState().stats.tradePi == 63)
		g.setState(before, true)
	end)

	test("apply moves cars out of buildings, the showcase and the race car slot", function()
		local state = {
			cars = { { uid = "a1", model = "beetle" }, { uid = "a2", model = "vette" } },
			buildings = { { def = "house", car = "a2" }, { def = "shop" } },
			showcase = { "a2", "a1" },
			raceCar = "a2",
			selectedCar = "a2",
			coins = 5,
			tick = function() end,
		}
		local got = { { uid = "tnew", model = "beetle", upgrades = { engine = 2 } } }
		local n = Trades.apply(state, { "a2" }, got)
		assert(#n.cars == 2 and n.cars[1].uid == "a1" and n.cars[2].uid == "tnew")
		assert(n.cars[2] ~= got[1] and n.cars[2].upgrades.engine == 2)
		assert(n.buildings[1].car == nil and n.buildings[1].def == "house" and n.buildings[2].def == "shop")
		assert(#n.showcase == 1 and n.showcase[1] == "a1")
		assert(n.raceCar == "a1")
		assert(n.selectedCar == nil)
		assert(n.coins == 5 and n.tick == state.tick)
		-- The old state is untouched, and applying again changes nothing.
		assert(#state.cars == 2 and state.buildings[1].car == "a2")
		local again = Trades.apply(n, { "a2" }, got)
		assert(#again.cars == 2)
	end)

	test("trade marks ride with the save's receipts and never push out purchases", function()
		local p = setmetatable({ receipts = {} }, Purchases)
		p:load(7, { "pass:1", "buy:abc" })
		p:mark(7, "trade:x")
		assert(p:has(7, "trade:x") and not p:has(7, "trade:y"))
		for i = 1, Purchases.TRADE_KEEP + 5 do
			p:mark(7, "trade:" .. i)
		end
		local list = p:toSave(7)
		local marks = 0
		for _, id in list do
			if id:sub(1, 6) == "trade:" then
				marks += 1
			end
		end
		assert(marks == Purchases.TRADE_KEEP)
		assert(p:has(7, "pass:1") and p:has(7, "buy:abc") and not p:has(7, "trade:x"))
		assert(p:has(7, "trade:" .. (Purchases.TRADE_KEEP + 5)))
	end)
end
