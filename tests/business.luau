--!nocheck
-- Run your own business (shared/Business, shared/BizSpots, server/Business): Kegan's approved
-- ladder, pay, tips, stars, upgrades and manager (2026-12-25), where the carts and cafes stand,
-- and the server's whole shift, with the tricks a cheating screen could try.

local Rules = require("../src/shared/Business")
local BizSpots = require("../src/shared/BizSpots")
local Server = require("../src/server/Business")
local Metro = require("../src/shared/Metro")

local function V(x, z)
	return { X = x, Y = 0, Z = z }
end

-- A server with a clock, dice and a store in memory; feet at the first cart pitch's seller spot.
local function make(opts)
	opts = opts or {}
	local t = { now = 1000, wall = 1700000000, dice = {}, store = {}, paid = {}, spent = 0, coins = opts.coins or 1e9, level = opts.level or 50, ready = true, hour = 10, spots = {}, failStore = false, filter = opts.filter }
	local x, z = Server.openAt("cart", 1)
	t.feet = V(x, z)
	t.seated = false
	t.server = Server.new({
		now = function()
			return t.now
		end,
		clock = function()
			return t.wall
		end,
		random = function()
			if #t.dice > 0 then
				return table.remove(t.dice, 1)
			end
			return 0.1
		end,
		read = function(key)
			if t.failStore then
				return false
			end
			return t.store[key]
		end,
		update = function(key, fn)
			if t.failStore then
				return false
			end
			local v = fn(t.store[key])
			if v ~= nil then
				t.store[key] = v
			end
			return true
		end,
		ready = function()
			return t.ready
		end,
		feet = function(id)
			return (t.feetOf and t.feetOf[id]) or t.feet, t.seated
		end,
		level = function()
			return t.level
		end,
		pay = function(id, coins, xp, gems)
			table.insert(t.paid, { coins = coins, xp = xp, gems = gems, id = id })
			return true
		end,
		spend = function(_, coins)
			if t.coins < coins then
				return false
			end
			t.coins -= coins
			t.spent += coins
			return true
		end,
		hour = function()
			return t.hour
		end,
		treat = function(id, effect, secs)
			t.treated = { id = id, effect = effect, secs = secs }
		end,
		who = function()
			return "Kbergy"
		end,
		filter = t.filter,
		spot = function(kind, i, info)
			t.spots[`{kind}_{i}`] = info
		end,
	})
	return t
end

return function(test)
	test("business: the ladder is Kegan's table", function()
		local want = {
			{ "cart", 1, 10000, 60, 8, 8000 },
			{ "cafe", 5, 60000, 100, 12, 12000 },
			{ "wash", 10, 150000, 650, 60, 19500 },
			{ "diner", 15, 350000, 310, 25, 27900 },
			{ "garage", 22, 800000, 1900, 140, 38000 },
			{ "dealer", 30, 1500000, 8400, 550, 49600 },
		}
		assert(#Rules.KINDS == 6, "six businesses")
		for i, w in want do
			local k = Rules.KINDS[i]
			assert(k.id == w[1] and k.level == w[2] and k.price == w[3] and k.pay == w[4] and k.xp == w[5] and k.hourly == w[6], `{w[1]} matches the table`)
		end
		assert(Rules.BY_ID.dealer.gems == 6000, "the dealership can be bought with 6,000 gems")
		assert(Rules.BY_ID.cart.open and Rules.BY_ID.cafe.open and Rules.BY_ID.diner.open and Rules.BY_ID.wash.open and Rules.BY_ID.garage.open, "the cart, the cafe, the car wash, the diner and the garage are sold")
		assert(Rules.BY_ID.dealer.open and Rules.BY_ID.garage.open, "all six are sold")
		for _, id in { "cart", "cafe", "diner" } do
			local k = Rules.BY_ID[id]
			assert(#k.items == 4, `{id} has four order tiles`)
			for _, it in k.items do
				assert(it.icon ~= "" and it.name ~= "", "each tile has a picture and a name")
			end
		end
	end)

	test("business: customers come at the steady pace, quicker with decor, stars and rushes", function()
		local cart = Rules.BY_ID.cart
		local g = Rules.gap(cart, 0, 3, false)
		assert(math.abs(3600 / g * cart.pay - 8000) < 1, "3 stars and no upgrades: 8,000 coins an hour")
		assert(math.abs(Rules.gap(cart, 0, 3, true) - g / 2) < 1e-9, "rush hour: twice the customers")
		assert(math.abs(g / Rules.gap(cart, 0, 1, false) - 0.6) < 1e-9, "1 star: 60%")
		assert(math.abs(g / Rules.gap(cart, 0, 5, false) - 1.3) < 1e-9, "5 stars: 130%")
		assert(math.abs(g / Rules.gap(cart, 5, 3, false) - 1.3) < 1e-9, "DECOR 5: +30%")
		assert(Rules.rush(7) and Rules.rush(12.5) and Rules.rush(18.9), "morning, lunch and evening rushes")
		assert(not Rules.rush(10) and not Rules.rush(15) and not Rules.rush(22), "quiet hours")
	end)

	test("business: pay, tips, menu and kitchen", function()
		local cafe = Rules.BY_ID.cafe
		assert(Rules.pay(cafe, 0, 0) == 100, "base pay")
		assert(Rules.pay(cafe, 0, 1) == 150, "the whole tip is +50%")
		assert(Rules.pay(cafe, 5, 0) == 150, "MENU 5 is +50% pay")
		local _, xp = Rules.pay(cafe, 3, 0.5)
		assert(xp == 12, "XP doesn't change")
		assert(Rules.tipShare(1.5, 2, 0, true) == 1, "quick and right: the whole tip")
		assert(Rules.tipShare(1.5, 2, 0, false) == 0, "wrong: no tip")
		local least = Rules.least(2, 0)
		assert(math.abs(Rules.tipShare(least + 9, 2, 0, true) - 0.5) < 1e-9, "halfway: half the tip")
		assert(Rules.tipShare(least + 20, 2, 0, true) == 0, "slow: none")
		assert(math.abs(Rules.least(2, 5) - least * 0.6) < 1e-9, "KITCHEN 5 is 40% quicker")
		assert(Rules.rate(1, true) == 5 and Rules.rate(0.5, true) == 4 and Rules.rate(0.1, true) == 3 and Rules.rate(0, true) == 3 and Rules.rate(1, false) == 1, "each order's stars")
	end)

	test("business: stars from the last 50 orders, capped by decor", function()
		assert(Rules.stars("", 0) == 3, "a new business has 3 stars")
		assert(Rules.stars("55555", 0) == 3, "DECOR 0 stops at 3")
		assert(Rules.stars("55555", 1) == 4 and Rules.stars("55555", 2) == 5, "DECOR 1 and 2 lift the cap")
		assert(Rules.stars("11111", 5) == 1, "bad service is 1 star")
		local r = ""
		for _ = 1, 80 do
			r = Rules.remember(r, 5)
		end
		assert(#r == 50, "only the last 50 are kept")
		r = Rules.remember(r, 1)
		assert(string.sub(r, -1) == "1" and #r == 50, "the newest is last")
	end)

	test("business: upgrade costs, manager and till", function()
		local cart = Rules.BY_ID.cart
		local want = { 500, 1000, 1500, 2500, 4000 }
		for lv = 0, 4 do
			assert(Rules.upgradeCost(cart, lv) == want[lv + 1], `level {lv + 1} costs {want[lv + 1]}`)
		end
		assert(Rules.upgradeCost(cart, 5) == nil, "five levels")
		assert(Rules.managerCost(cart) == 2000 and Rules.managerCost(Rules.BY_ID.cafe) == 12000, "a manager is 20% of the price")
		assert(Rules.till(cart, 3600) == 1200, "15% of 8,000 an hour")
		assert(Rules.till(cart, 3600 * 20) == Rules.tillMost(cart) and Rules.tillMost(cart) == 9600, "at most 8 hours")
	end)

	test("business: orders and matching", function()
		local cafe = Rules.BY_ID.cafe
		local seen = {}
		local n = 0
		local dice = function()
			n += 1
			return ((n * 0.37) % 1)
		end
		for _ = 1, 50 do
			local o = Rules.order(cafe, dice)
			assert(#o >= 1 and #o <= cafe.most, "1 to 3 items")
			for _, id in o do
				seen[id] = true
			end
		end
		for _, it in cafe.items do
			assert(seen[it.id], `{it.id} gets ordered`)
		end
		assert(Rules.matches({ "boba", "coffee" }, { "coffee", "boba" }), "any order of the same items")
		assert(not Rules.matches({ "boba", "coffee" }, { "coffee", "coffee" }), "the wrong items")
		assert(not Rules.matches({ "coffee" }, { "coffee", "coffee" }), "too many")
		assert(not Rules.matches({ "coffee" }, "coffee") and not Rules.matches({ "coffee" }, { 1 }), "junk from a screen")
	end)

	test("business: names", function()
		assert(Rules.cleanName("  Kegan's   Dogs ") == "Kegan's Dogs", "spaces tidied")
		assert(Rules.cleanName("A&B Cafe!") == "A&B Cafe!", "& and ! are fine")
		assert(Rules.cleanName("") == nil and Rules.cleanName("   ") == nil and Rules.cleanName("---") == nil, "needs a letter")
		assert(Rules.cleanName(string.rep("a", 19)) == nil, "18 at most")
		assert(Rules.cleanName("<b>x</b>") == nil and Rules.cleanName("a|b") == nil, "no markup or bars")
		local d = Rules.defaultName(Rules.BY_ID.cart, "Kbergy")
		assert(d == "KBERGY'S DOGS", d)
		assert(#Rules.defaultName(Rules.BY_ID.cafe, "AVeryLongRobloxName_123") <= Rules.NAME_MAX, "a long name still fits")
		assert(#Rules.COLORS == 8, "eight sign colours")
	end)

	test("business: a broken save decodes safely", function()
		local r = Rules.decode({ owned = { cart = { name = "<x>", color = 99, kitchen = 12, menu = -3, recent = "559x1", till = 1e12 }, bogus = {} }, served = "x" }, 5000)
		local c = r.owned.cart
		assert(c and r.owned.bogus == nil, "only real kinds")
		assert(c.color == 8 and c.kitchen == 5 and c.menu == 0, "levels clamped")
		assert(c.recent == "551", "only star digits")
		assert(c.till == 5000, "a till from the future starts now")
		assert(r.served == 0, "junk counts are 0")
	end)

	test("business: pitches in every park, cafes on the list", function()
		local carts = BizSpots.list("cart")
		assert(#carts == #Metro.parks(), "one pitch per park")
		local keys = {}
		for _, s in carts do
			assert(not keys[s.key], "each pitch once")
			keys[s.key] = true
			assert(Metro.inside(s.x, s.z, 0), "inside the city")
		end
		local cafes = BizSpots.list("cafe")
		assert(#cafes == BizSpots.CAFES, "twelve cafes")
		for _, s in cafes do
			assert(s.shop and (s.shop.kind == "bagels" or s.shop.kind == "juice" or s.shop.kind == "tea"), "a cafe kind")
			local d = math.sqrt((s.ring.x - s.x) ^ 2 + (s.ring.z - s.z) ^ 2)
			assert(d > 4 and d < s.shop.w / 2 + 5, "the hoop is by its door")
		end
	end)

	test("business: buying needs the level and the coins, and a free spot", function()
		local t = make({ level = 3, coins = 70000 })
		local _, why = t.server:buy(1, "cafe")
		assert(why == "level", "the cafe needs level 5")
		t.now += 1
		local i = t.server:buy(1, "cart")
		assert(i == 1 and t.spent == 10000, "the cart: 10,000 coins, the first pitch")
		assert(t.spots.cart_1 and string.find(t.spots.cart_1, "KBERGY'S DOGS"), "its sign shows")
		t.now += 1
		_, why = t.server:buy(1, "cart")
		assert(why == "have", "one each")
		t.now += 1
		_, why = t.server:buy(1, "dealer")
		assert(why == "level", "the dealership needs level 30")
		t.level = 6
		t.coins = 100
		t.now += 1
		_, why = t.server:buy(1, "cafe")
		assert(why == "coins" and t.server:spotOf(1, "cafe") == nil, "short of coins: no spot kept")
		-- A second player gets the next pitch.
		t.now += 1
		t.coins = 1e9
		local j = t.server:buy(2, "cart")
		assert(j == 2, "the next pitch")
		-- The store fails: the coins go back.
		local u = make({ coins = 20000 })
		u.failStore = true
		local _, w2 = u.server:buy(3, "cart")
		assert(w2 == "busy", "no store, no sale")
	end)

	test("business: naming is free once, then 5,000, and filtered", function()
		local t = make({ filter = function(_, s)
			return if string.find(string.lower(s), "bad") then "###" else s
		end })
		t.server:buy(1, "cart")
		t.now += 1
		local n = t.server:name(1, "cart", "Hot Diggity", 3)
		assert(n == "Hot Diggity" and t.spent == 10000, "the first name is free")
		t.now += 20
		local _, early = t.server:name(1, "cart", "Doggo", 3)
		assert(early == "name wait 40", `one new name a minute, not {early}`)
		assert(t.spent == 10000 and t.store.u_1.owned.cart.name == "Hot Diggity", "and nothing paid or changed")
		t.now += 1
		n = t.server:name(1, "cart", "Hot Diggity", 5)
		assert(n == "Hot Diggity" and t.store.u_1.owned.cart.color == 5, "just a new colour saves any time")
		t.spent = 10000
		t.now += 60
		local _, why = t.server:name(1, "cart", "bad word", 1)
		assert(why == "filter", "the filter says no")
		t.now += 60
		t.now += 1
		_, why = t.server:name(1, "cart", "x|y", 1)
		assert(why == "name", "not a name")
		t.now += 1
		n = t.server:name(1, "cart", "Doggo", 9)
		assert(n == nil, "no ninth colour")
		t.now += 1
		n = t.server:name(1, "cart", "Doggo", 2)
		assert(n == "Doggo" and t.spent == 15000, "a rename costs 5,000")
		assert(t.store.u_1.owned.cart.name == "Doggo", "saved")
	end)

	test("business: a sign's style and symbol save with its colour, and only ones the editor has", function()
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		t.server:name(1, "cart", "Hot Diggity", { color = 3, design = "neon", symbol = "star" })
		local cart = t.store.u_1.owned.cart
		assert(cart.color == 3 and cart.design == "neon" and cart.symbol == "star", "saved")
		assert(Rules.decode(t.store.u_1, 0).owned.cart.design == "neon", "and read back")
		assert(string.find(t.server:spotInfo("cart", 1), "|neon,star|Hot Diggity$"), t.server:spotInfo("cart", 1))
		t.now += 60
		t.server:name(1, "cart", "Hot Diggity", { color = 4, design = "a|b", symbol = {} })
		cart = t.store.u_1.owned.cart
		assert(cart.color == 4 and cart.design == "neon" and cart.symbol == "star", "nonsense changes nothing")
		t.now += 60
		assert(t.server:name(1, "cart", "Hot Diggity", { design = "wood" }) == nil, "no colour, no sign")
	end)

	test("business: a shift serves the queue, pays tips and closes when you walk off", function()
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		t.seated = true
		local _, why = t.server:open(1, "cart")
		assert(why == "far", "not from a car")
		t.seated = false
		t.feet = V(t.feet.X + 40, t.feet.Z)
		t.now += 1
		_, why = t.server:open(1, "cart")
		assert(why == "far", "not from across the park")
		t.feet = V(t.feet.X - 40, t.feet.Z)
		t.now += 1
		assert(t.server:open(1, "cart"), "opens at the cart")
		local sh = t.server:shift(1)
		assert(sh.waiting == 1 and sh.order, "the first customer is at the counter with an order")
		assert(string.find(t.spots.cart_1, "|1|1|"), "every screen sees it open with one waiting")
		-- Too quick: no.
		local order = table.clone(sh.order)
		t.now += 0.1
		_, why = t.server:serve(1, order)
		assert(why == "quick", "faster than a person can tap")
		-- Quick and right: the whole tip.
		t.now += 1.5
		local r = t.server:serve(1, order)
		assert(r and r.right and r.share == 1 and r.coins == 90 and r.xp == 8, "60 coins +50% tip, 8 XP")
		assert(t.paid[#t.paid].coins == 90, "paid into the town")
		-- Customers arrive at the steady pace.
		local gap = Rules.gap(Rules.BY_ID.cart, 0, Rules.stars(t.server:record(1).owned.cart.recent, 0), false)
		t.now += gap * 2 + 0.01
		t.server:step(1)
		assert(t.server:shift(1).waiting == 2, "two more came")
		-- Wrong order: base pay, no tip.
		t.now += 3
		local o = t.server:shift(1).order
		local wrong = {}
		for _ in o do
			table.insert(wrong, "nope")
		end
		r = t.server:serve(1, wrong)
		assert(r and not r.right and r.coins == 60, "wrong: no tip")
		-- The queue fills to four and stops.
		t.now += gap * 20
		t.server:step(1)
		assert(t.server:shift(1).waiting == Rules.QUEUE, "at most four waiting")
		-- Walk off: closes AWAY_FOR seconds later.
		t.feet = V(t.feet.X + 200, t.feet.Z)
		t.now += 1
		t.server:step(1)
		assert(t.server:shift(1), "still open")
		t.now += Rules.AWAY_FOR + 1
		t.server:step(1)
		assert(t.server:shift(1) == nil, "closed by itself")
		assert(string.find(t.spots.cart_1, "|0|0|"), "shown closed")
		assert(t.store.u_1.owned.cart.served == 2, "its counts are saved when it closes")
	end)

	test("business: closing and opening again brings no one new", function()
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		t.server:open(1, "cart")
		t.now += 2
		local o = t.server:shift(1).order
		t.server:serve(1, o)
		assert(t.server:shift(1).waiting == 0, "served the only one")
		t.now += 1
		t.server:close(1)
		t.now += 1
		t.server:open(1, "cart")
		assert(t.server:shift(1).waiting == 0 and not t.server:shift(1).order, "nobody's waiting")
	end)

	test("business: upgrades, manager and till", function()
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		assert(t.server:upgrade(1, "cart", "menu") == 1 and t.spent == 10500, "MENU 1: 500")
		t.now += 1
		local _, why = t.server:upgrade(1, "cart", "wheels")
		assert(why == "busy", "no such track")
		for _ = 2, 5 do
			t.now += 1
			t.server:upgrade(1, "cart", "menu")
		end
		t.now += 1
		_, why = t.server:upgrade(1, "cart", "menu")
		assert(why == "max", "five levels")
		t.now += 1
		_, why = t.server:collect(1, "cart")
		assert(why == "none", "no manager, no till")
		t.now += 1
		assert(t.server:hire(1, "cart") and t.store.u_1.owned.cart.manager, "hired for 2,000")
		t.wall += 7200
		t.now += 1
		local coins = t.server:collect(1, "cart")
		assert(coins == 2400, "two hours: 2,400")
		t.now += 1
		_, why = t.server:collect(1, "cart")
		assert(why == "empty", "emptied")
	end)

	test("business: a player leaving frees their spot, and they keep it all", function()
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		t.server:name(1, "cart", "Doggo", 2)
		t.server:forget(1)
		assert(t.spots.cart_1 == nil, "FOR LEASE again")
		assert(t.server:load(1) and t.server:record(1).owned.cart.name == "Doggo", "back next visit")
		assert(t.server:spotOf(1, "cart") == 1, "and stood up again")
	end)

	test("business: the diner's orders come off the grill", function()
		local diner = Rules.BY_ID.diner
		for k = 1, 30 do
			local n = 0
			local o = Rules.order(diner, function()
				n += 1
				return ((k * 7 + n * 3) % 10) / 10
			end)
			local grilled = 0
			for _, id in o do
				if id == "burger" then
					grilled += 1
				end
			end
			assert(grilled == 1 and #o >= 2 and #o <= diner.most, "one burger and one or two sides")
		end
		assert(Rules.grillDone(Rules.GRILL_TIME * 0.7) and not Rules.grillDone(0.3) and not Rules.grillDone(Rules.GRILL_TIME), "done on the green only")
		-- Off the green: served, no tip.
		local t = make()
		t.server:buy(1, "diner")
		local i = t.server:spotOf(1, "diner")
		local x, z = Server.openAt("diner", i)
		t.feet = V(x, z)
		t.now += 1
		assert(t.server:open(1, "diner"), "opens at the diner")
		local o = table.clone(t.server:shift(1).order)
		t.now += 2
		local r = t.server:serve(1, o, false)
		assert(r and r.right and r.share == 0 and r.coins == 310, "a burnt patty: base pay")
		t.now += 60
		t.server:step(1)
		o = table.clone(t.server:shift(1).order)
		t.now += 2.5
		r = t.server:serve(1, o, true)
		assert(r and r.share == 1 and r.coins == 465, "done on the green, quick: the whole tip")
	end)

	test("business: stock runs out, deliveries and supply runs fill it", function()
		local cart = Rules.BY_ID.cart
		assert(Rules.deliverCost(Rules.BY_ID.cafe) == 600, "a cafe's delivery is 600 (15% of 40 x 100)")
		local t = make()
		t.server:buy(1, "cart")
		local shop = t.server:record(1).owned.cart
		assert(shop.stock == cart.stock and shop.fresh == 0, "a new business comes with a full load")
		-- Old saves (part 1) start full.
		local old = Rules.decode({ owned = { cart = { name = "OLD", color = 1 } } }, 0)
		assert(old.owned.cart.stock == cart.stock, "shops bought before stock start full")
		-- Down to 1: only one customer can wait.
		shop.stock = 1
		t.now += 1
		t.server:open(1, "cart")
		t.now += 600
		t.server:step(1)
		assert(t.server:shift(1).waiting == 1, "no one comes in for what isn't there")
		t.server:serve(1, table.clone(t.server:shift(1).order))
		assert(shop.stock == 0, "every order uses one")
		t.now += 600
		t.server:step(1)
		assert(t.server:shift(1).waiting == 0, "sold out: nobody new")
		-- A delivery: 15% of the load's worth, there in 90 s.
		t.now += 1
		local spent = t.spent
		local secs = t.server:deliver(1, "cart")
		assert(secs == Rules.DELIVER_TIME and t.spent - spent == Rules.deliverCost(cart), "paid for and on its way")
		t.now += 1
		local _, why = t.server:deliver(1, "cart")
		assert(why == "coming", "one at a time")
		t.now += Rules.DELIVER_TIME
		t.server:step(1)
		assert(t.server:record(1).owned.cart.stock == cart.stock, "landed: a full load")
		assert(t.server:view(1).owned.cart.due == nil, "nothing due")
		-- A supply run: depot kerb, back to the cart's kerb, in a car.
		t.server:close(1)
		shop = t.server:record(1).owned.cart
		shop.stock = 3
		t.now += 1
		local st = t.server:supply(1, "cart", "start")
		assert(st and st.step == "depot", "off to the depot")
		local depot, drop = BizSpots.depot(), BizSpots.drop("cart", 1)
		assert(depot and drop, "the depot and the cart's kerb")
		t.feet, t.seated = V(depot.cx, depot.cz), false
		_, why = t.server:supply(1, "cart", "load")
		assert(why == "far", "loading takes the car")
		t.seated = true
		assert(t.server:supply(1, "cart", "load").step == "drop", "loaded")
		t.feet = V(drop.cx, drop.cz)
		t.now += 2
		_, why = t.server:supply(1, "cart", "unload")
		assert(why == "quick", "not without the drive")
		t.now += Server.RUN_LEAST
		local xp0 = #t.paid
		local done = t.server:supply(1, "cart", "unload")
		assert(done and done.step == "done", "unloaded")
		shop = t.server:record(1).owned.cart
		assert(shop.stock == cart.stock and shop.fresh == Rules.FRESH, "full, and FRESH STOCK")
		assert(#t.paid == xp0 + 1 and t.paid[#t.paid].xp == Rules.SUPPLY_XP and t.paid[#t.paid].coins == 0, "25 XP")
		assert(t.store.u_1.owned.cart.fresh == Rules.FRESH, "saved")
		-- FRESH STOCK: +10% on the next 20.
		local c1 = Rules.pay(cart, 0, 0, true)
		assert(c1 == 66, "60 +10%")
	end)

	test("business: the view a screen gets", function()
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		t.server:open(1, "cart")
		local v = t.server:view(1)
		assert(v.owned.cart and v.owned.cart.spot == 1 and v.owned.cart.stars == 3, "its spot and stars")
		assert(v.shift and v.shift.kind == "cart" and v.shift.order, "the shift and its order")
	end)

	test("business: friends on shift: up to 2, more customers, each paid, owner's 10%", function()
		local cart = Rules.BY_ID.cart
		assert(Rules.HELPERS == 2 and Rules.HELP_BONUS == 0.1, "2 friends, 10% to the owner")
		assert(Rules.crew(1) == 1 and Rules.crew(2) == 1.6 and Rules.crew(3) == 2, "1.6 times with 2 working, 2 times with 3")
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		local _, why = t.server:help(2, 1)
		assert(why == "closed", "nothing to join while it's closed")
		t.server:open(1, "cart")
		t.now += 1
		assert(t.server:help(1, 1) == nil, "not on your own")
		local far = V(0, 0)
		t.feetOf = { [2] = far }
		t.now += 1
		_, why = t.server:help(2, 1)
		assert(why == "far", "at the counter")
		t.feetOf = {}
		t.now += 1
		assert(t.server:help(2, 1) == true, "joined")
		t.now += 1
		assert(t.server:help(3, 1) == true, "a second friend")
		t.now += 1
		_, why = t.server:help(4, 1)
		assert(why == "crew full", "no third")
		assert(t.server:view(1).shift.crew == 2, "the owner sees 2 friends")
		local hv = t.server:view(2)
		assert(hv and hv.shift and hv.shift.helping == 1 and hv.shift.kind == "cart" and hv.shift.spot == 1, "the friend sees the owner's shift")
		-- Customers twice as often with three working.
		local sh = t.server:shift(1)
		sh.waiting, sh.order, sh.credit = 0, nil, 0
		sh.last = t.now
		local g = Rules.gap(cart, 0, 3, false)
		t.now += g / 2 + 0.01
		t.server:step(1)
		assert(sh.waiting == 1, "a customer in half the time")
		-- A friend serves: they're paid, the owner gets 10% on top from the game.
		t.now += 30
		t.server:step(1)
		local order = table.clone(sh.order)
		local before = #t.paid
		local r = t.server:serve(2, order)
		assert(r and r.coins > 0, "served by the friend")
		local mine, bonus = t.paid[before + 1], t.paid[before + 2]
		assert(mine.id == 2 and mine.coins == r.coins, "the friend is paid for it")
		assert(bonus.id == 1 and bonus.coins == math.floor(r.coins * 0.1 + 0.5) and bonus.xp == 0, "the owner's 10%")
		assert(t.server:record(1).owned.cart.served == 1, "counts at the owner's business")
		assert(t.server:view(2).shift.earned == r.coins, "the friend's own tally")
		-- Leaving, and walking off.
		t.server:leave(3)
		assert(t.server:view(1).shift.crew == 1, "one friend left")
		t.feetOf = { [2] = far }
		t.server:step(1)
		assert(t.server:view(1).shift.crew == 0 and not (t.server:view(2) or {}).shift, "walked off: off the shift")
		t.feetOf = {}
		t.now += 1
		t.server:help(2, 1)
		t.server:close(1)
		assert(not (t.server:view(2) or {}).shift, "the owner closes: everyone's off")
		local _, w2 = t.server:serve(2, order)
		assert(w2 == "closed", "nothing to serve")
	end)

	test("business: visitors buy treats, the owner is paid by the game up to 20 a day", function()
		assert(Rules.TREAT == 250 and Rules.TREATS_DAY == 20, "250 coins, 20 a day")
		assert(Rules.TREATS.cart.effect == "Snack" and Rules.TREATS.cart.time == 600, "a Snack lasts 10 minutes")
		assert(Rules.TREATS.wash.effect == "Shine" and Rules.TREATS.wash.time == 1800, "a Shine lasts 30 minutes")
		local t = make()
		t.server:buy(1, "cart")
		t.now += 1
		local _, why = t.server:treat(2, "cart", 1)
		assert(why == "closed", "only while it's open")
		t.server:open(1, "cart")
		t.now += 1
		_, why = t.server:treat(1, "cart", 1)
		assert(why == "none", "not at your own")
		local before = #t.paid
		local spent = t.spent
		local r = t.server:treat(2, "cart", 1)
		assert(r and r.paid, "bought")
		assert(t.spent - spent == 250, "the visitor pays 250")
		assert(t.paid[before + 1].id == 1 and t.paid[before + 1].coins == 250, "the owner gets 250 from the game")
		assert(t.treated.id == 2 and t.treated.effect == "Snack" and t.treated.secs == 600, "the visitor's Snack")
		local n = t.server:view(1).shift.treat
		assert(n and n.n == 1 and n.who == "Kbergy" and n.paid, "the owner's screen hears of it")
		for _ = 2, 20 do
			t.now += 1
			t.server:treat(2, "cart", 1)
		end
		t.now += 1
		before = #t.paid
		r = t.server:treat(2, "cart", 1)
		assert(r and not r.paid and #t.paid == before, "the 21st that day pays the owner nothing")
		t.server:save(1)
		assert(t.store.u_1.treats == 20, "the day's count is saved")
		t.wall += 86400
		t.now += 1
		r = t.server:treat(2, "cart", 1)
		assert(r and r.paid, "a new day")
		t.coins = 0
		t.now += 1
		_, why = t.server:treat(2, "cart", 1)
		assert(why == "coins", "needs the coins")
	end)

	test("business: the tuning garage: a part a car, four bolts in the green for the tip", function()
		local g = Rules.BY_ID.garage
		assert(#g.items == 4 and g.most == 1, "four parts, one a car")
		for _, it in g.items do
			assert(it.bolt and it.art and it.mod, "each part is bolted on, drawn, and a real car mod")
		end
		assert(BizSpots.get("garage", 1), "its lot on Auto Row")
		-- The gauge: a sweep each way, green in the middle.
		assert(Rules.boltAt(0) == 0 and math.abs(Rules.boltAt(Rules.BOLT_SWEEP) - 1) < 1e-9 and math.abs(Rules.boltAt(Rules.BOLT_SWEEP * 1.5) - 0.5) < 1e-9, "to and fro")
		assert(Rules.boltTight(Rules.BOLT_SWEEP * 0.5) and not Rules.boltTight(0.05), "tight in the green only")
		local t = make()
		t.server:buy(1, "garage")
		local x, z = Server.openAt("garage", 1)
		t.feet = V(x, z)
		t.now += 1
		assert(t.server:open(1, "garage"), "opened at the lift")
		t.now += 600
		t.server:step(1)
		local o = table.clone(t.server:shift(1).order)
		assert(#o == 1, "one part")
		t.now += Rules.least(1, 0, g) + 0.5
		local r = t.server:serve(1, o, false)
		assert(r and r.right and r.share == 0 and r.coins == g.pay, "a loose bolt: base pay")
		t.now += 600
		t.server:step(1)
		-- (A fresh order, given now.)
		t.server:shift(1).orderAt = t.now
		o = table.clone(t.server:shift(1).order)
		t.now += Rules.least(1, 0, g) + 0.5
		r = t.server:serve(1, o, true)
		assert(r and r.share == 1 and r.coins == math.floor(g.pay * 1.5 + 0.5), "all four tight, quick: the whole tip")
	end)

	test("business: the dealership: 1.5M coins or 6,000 gems, given back if the pitch is gone", function()
		local t = make()
		local gems = 7000
		t.server.mods.spendGems = function(_, n)
			if gems < n then
				return false
			end
			gems -= n
			return true
		end
		local i = t.server:buy(1, "dealer", true)
		assert(i == 1 and gems == 1000 and t.spent == 0, "paid in gems, no coins")
		t.server:load(2)
		t.now += 1
		local _, why = t.server:buy(2, "dealer", true)
		assert(why == "gems" or why == "full", "short of gems or no lot")
		local t2 = make()
		local j = t2.server:buy(1, "dealer")
		assert(j == 1 and t2.spent == 1500000, "or 1.5M coins")
	end)

	test("business: the dealership's test drive: out to the far marker, back, then sell", function()
		local t = make()
		local cars = {}
		local inCar = false
		t.server.mods.testDrive = function(id, car, paint, x, z, yaw)
			table.insert(cars, { id = id, car = car, paint = paint })
			inCar = true
			return true
		end
		t.server.mods.endDrive = function()
			inCar = false
		end
		t.server.mods.testing = function()
			return inCar
		end
		t.server:buy(1, "dealer")
		local x, z = Server.openAt("dealer", 1)
		t.feet = V(x, z)
		t.now += 1
		assert(t.server:open(1, "dealer"), "opened at the desk")
		t.now += 600
		t.server:step(1)
		local sh = t.server:shift(1)
		sh.orderAt = t.now
		local want = sh.order[1]
		assert(want, "a buyer wants a car")
		t.now += 30
		local _, why = t.server:serve(1, { want }, true)
		assert(why == "drive", "no sale without the test drive: " .. tostring(why))
		t.now += 1
		assert(t.server:drive(1, want), "in the showroom car")
		assert(cars[1].car == Rules.BY_ID.dealer.items[1].car or #cars == 1, "built from the item")
		local marks = BizSpots.driveMarks("dealer", 1)
		assert(marks and marks.far and marks.back, "its markers")
		t.now += 1
		_, why = t.server:drive(1, want)
		assert(why == "driving", "one at a time")
		-- (Away from the desk while out on the drive doesn't close the shift.)
		t.feet = V(marks.far.x, marks.far.z)
		t.now += 40
		t.server:step(1)
		assert(t.server:shift(1), "still open")
		t.server:driveTick()
		assert(t.server:view(1).drive.leg == 2, "the far marker")
		t.feet = V(marks.back.x, marks.back.z)
		t.server:driveTick()
		local v = t.server:view(1).drive
		assert(v.done and not inCar, "back: done, car handed back")
		local r = t.server:serve(1, { "nothing" }, true)
		assert(r and r.right, "sold the car that was driven")
		assert(t.server:view(1).drive == nil, "the drive's over")
	end)

	test("business: a test drive ends if they get out or run out of time", function()
		local t = make()
		local inCar = false
		t.server.mods.testDrive = function()
			inCar = true
			return true
		end
		t.server.mods.endDrive = function()
			inCar = false
		end
		t.server.mods.testing = function()
			return inCar
		end
		t.server:buy(1, "dealer")
		local x, z = Server.openAt("dealer", 1)
		t.feet = V(x, z)
		t.now += 1
		t.server:open(1, "dealer")
		t.now += 600
		t.server:step(1)
		local want = t.server:shift(1).order[1]
		t.now += 1
		assert(t.server:drive(1, want))
		inCar = false
		for _ = 1, 7 do
			t.server:driveTick()
		end
		assert(t.server:view(1).drive == nil, "got out: over")
		t.now += 2
		assert(t.server:drive(1, want))
		t.now += Rules.DRIVE_TIME + 1
		t.server:driveTick()
		assert(t.server:view(1).drive == nil and not inCar, "out of time: over, handed back")
	end)

	test("business: a Test Drive treat: a visitor takes a showroom car round", function()
		local t = make()
		local got
		t.server.mods.testDrive = function(id, car)
			got = { id = id, car = car }
			return true
		end
		t.server.mods.endDrive = function() end
		t.server.mods.testing = function()
			return true
		end
		t.server:buy(1, "dealer")
		t.server:load(2)
		local x, z = Server.openAt("dealer", 1)
		t.feet = V(x, z)
		t.now += 1
		t.server:open(1, "dealer")
		t.now += 1
		local r = t.server:treat(2, "dealer", 1)
		assert(r and r.paid and got and got.id == 2 and got.car, "in a showroom car")
		assert(t.server:view(2).drive.treat, "theirs to drive")
		local marks = BizSpots.driveMarks("dealer", 1)
		t.feetOf = { [2] = V(marks.far.x, marks.far.z) }
		t.server:driveTick()
		t.feetOf = { [2] = V(marks.back.x, marks.back.z) }
		t.server:driveTick()
		assert(t.server:view(2) == nil or t.server:view(2).drive == nil, "round and back: over")
	end)

	test("business: a Tyre Fix waits for a flat tyre, then mends it once", function()
		local t = make()
		local flats = 0
		t.server.mods.fixFlat = function(id)
			if id == 2 and flats > 0 then
				flats -= 1
				return true
			end
			return false
		end
		t.server:buy(1, "garage")
		t.server:load(2)
		local x, z = Server.openAt("garage", 1)
		t.feet = V(x, z)
		t.now += 1
		t.server:open(1, "garage")
		t.now += 1
		local r = t.server:treat(2, "garage", 1)
		assert(r and r.paid, "bought")
		assert(t.server:record(2).tyre and t.store.u_2.tyre, "no flat yet: kept, and saved")
		t.server:tyres()
		assert(t.server:record(2).tyre, "still waiting")
		flats = 1
		t.server:tyres()
		assert(not t.server:record(2).tyre and t.store.u_2.tyre == nil, "used on the flat")
		flats = 1
		t.server:tyres()
		assert(flats == 1, "only once")
	end)

	test("business: travel to the car wash lands within reach of its kiosk", function()
		local x, z = Server.arrive("wash", 1)
		local ox, oz = Server.openAt("wash", 1)
		assert(x and math.sqrt((x - ox) ^ 2 + (z - oz) ^ 2) < Server.OPEN_REACH, "open the shift where you land")
	end)
	test("business: milestones: the first customer, coins taken, owning all six", function()
		local t = make()
		t.titles, t.auras, t.cars, t.quests = {}, {}, {}, {}
		local mods = t.server.mods
		mods.title = function(id, title)
			table.insert(t.titles, title)
		end
		mods.aura = function(id, aura)
			table.insert(t.auras, aura)
		end
		mods.car = function(id, car)
			table.insert(t.cars, car)
		end
		mods.quest = function(id, stat, n)
			t.quests[stat] = (t.quests[stat] or 0) + (n or 1)
		end
		mods.questSet = function(id, stat, n)
			t.quests[stat] = n
		end
		t.server:buy(1, "cart")
		assert(t.quests.bizOwned == 1, "the goals know they own a business")
		t.now += 1
		t.server:open(1, "cart")
		t.now += 3
		local o = t.server:shift(1).order
		t.paid = {}
		assert(t.server:serve(1, o), "served")
		assert(t.titles[1] == "Shopkeeper", "first customer: SHOPKEEPER")
		assert(bit32.band(t.server.recs[1].ms, 1) ~= 0, "marked in the record")
		assert((t.quests.bizCoins or 0) > 0, "the daily goal counts coins taken")
		local view = t.server:view(1)
		assert(view.ms == 1, "the view carries the milestones")
		-- Marked once: a second serve gives no second title.
		t.now += 30
		local o2 = t.server:shift(1).order
		if o2 then
			t.server:serve(1, o2)
		end
		assert(#t.titles == 1, "given once")
		-- 250K taken: 25K coins and 50 gems, straight from the record (as a long week would).
		t.server.recs[1].taken = 250000
		t.paid = {}
		assert(t.server:milestones(1) == 2, "250K reached")
		assert(t.paid[1].coins == 25000 and t.paid[1].gems == 50, "25K coins + 50 gems")
		assert(t.server:milestones(1) == 0, "not twice")
		-- 2.5M: 1M and the Magnate together.
		t.server.recs[1].taken = 2600000
		t.paid = {}
		assert(t.server:milestones(1) == 8 + 32, "1M and 2.5M")
		assert(t.paid[1].coins == 100000 and t.paid[1].gems == 650, "100K coins, 150 + 500 gems")
		assert(t.cars[1] == "magnate" and t.titles[#t.titles] == "Magnate", "the limo and MAGNATE")
		-- Own all six: TYCOON and the Midas aura.
		for _, k in Rules.KINDS do
			t.server.recs[1].owned[k.id] = t.server.recs[1].owned[k.id] or Rules.newShop(k, "Kbergy", t.now)
		end
		assert(t.server:milestones(1) == 16, "all six")
		assert(t.auras[1] == "midas", "the Midas aura")
		-- A rejoin: catchup gives the car and titles again only where missing.
		mods.hasTitle = function(id, title)
			return title ~= "Tycoon"
		end
		mods.hasAura = function()
			return true
		end
		local before = #t.titles
		t.server:catchup(1)
		assert(#t.titles == before + 1 and t.titles[#t.titles] == "Tycoon", "only the missing title")
		assert(#t.auras == 1, "the aura they have isn't given again")
	end)

	test("business: five stars at any business gives FIVE STAR", function()
		local r = Rules.fresh()
		r.owned.cart = Rules.newShop(Rules.BY_ID.cart, "K", 0)
		r.owned.cart.decor = 2
		r.owned.cart.recent = string.rep("5", 50)
		local have, need = Rules.goal(r, Rules.MILESTONES[3])
		assert(Rules.MILESTONES[3].key == "fivestar" and have == 5 and need == 5, "five of five")
		assert(bit32.band(Rules.reached(r), 4) ~= 0, "reached")
		r.owned.cart.decor = 0
		assert(bit32.band(Rules.reached(r), 4) == 0, "DECOR 0 caps it at 3")
	end)

	test("business: milestone numbers are the plan's", function()
		local want = {
			first = { coins = 0, gems = 0, title = "Shopkeeper" },
			taken250 = { coins = 25000, gems = 50 },
			fivestar = { coins = 0, gems = 100, title = "Five Star" },
			taken1m = { coins = 100000, gems = 150 },
			tycoon = { coins = 0, gems = 300, title = "Tycoon", aura = "midas" },
			magnate = { coins = 0, gems = 500, title = "Magnate", car = "magnate", taken = 2500000 },
		}
		for _, m in Rules.MILESTONES do
			local w = want[m.key]
			assert(w and m.coins == w.coins and m.gems == w.gems and m.title == w.title and m.aura == w.aura and m.car == w.car, `{m.key} matches the plan`)
		end
		local RollOdds = require("../src/shared/RollOdds")
		local t = RollOdds.tierOf("midas", "auras")
		assert(t and t.luck == 1.3 and t.secret, "Midas is a secret x1.3 aura")
	end)

	test("business: the TOP BUSINESS board counts this week's coins", function()
		local t = make()
		t.weekKey = "2026-W52"
		t.brags = {}
		t.server.mods.week = function()
			return t.weekKey
		end
		t.server.mods.brag = function(week, id, coins, name)
			t.brags[#t.brags + 1] = { week = week, id = id, coins = coins, name = name }
		end
		t.server:buy(1, "cart")
		t.now += 1
		t.server:open(1, "cart")
		t.now += 3
		t.server:serve(1, t.server:shift(1).order)
		local rec = t.server.recs[1]
		assert(rec.week == "2026-W52" and (rec.weekTaken or 0) > 0, "this week's coins")
		t.server:brags()
		assert(#t.brags == 1 and t.brags[1].coins == rec.weekTaken and t.brags[1].name == "Kbergy", "sent to the board")
		t.server:brags()
		assert(#t.brags == 1, "nothing new, nothing sent")
		-- A new week starts from 0.
		local first = rec.weekTaken
		t.weekKey = "2027-W01"
		t.now += 30
		local o = t.server:shift(1).order
		if o then
			t.server:serve(1, o)
			assert(t.server.recs[1].week == "2027-W01" and t.server.recs[1].weekTaken <= first + 1000, "the new week counts afresh")
		end
	end)
	test("business: arriving at an Auto Row business puts you where its shift opens", function()
		for _, kind in { "wash", "garage", "dealer" } do
			local x, z, fx, fz = Server.arrive(kind, 1)
			local ox, oz, reach = Server.openAt(kind, 1)
			assert(x and ox, `{kind} has a spot`)
			local d = math.sqrt((x - ox) ^ 2 + (z - oz) ^ 2)
			assert(d <= reach - 3, `{kind}: {d} studs from the open spot (reach {reach})`)
			assert(fx == ox and fz == oz, `{kind}: facing it`)
		end
	end)
end
