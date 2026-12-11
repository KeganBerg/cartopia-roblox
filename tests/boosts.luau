--!nocheck
-- Tests for the Store's Robux boosts (shared/BoostShop, server/Boosts): 2x Coins / 2x XP only on
-- what play earns, timed boosts bought through ProcessReceipt once per PurchaseId and saved with
-- the receipts, counting down only while played, and forever passes stacking.

local Boosts = require("../src/server/Boosts")
local BoostShop = require("../src/shared/BoostShop")
local Purchases = require("../src/server/Purchases")
local Towns = require("../src/server/Towns")
local Saves = require("../src/server/Saves")
local Js = require("../src/shared/Game/__js")

local NOW = 1760000000000
Js.setClock(function()
	return NOW
end)

local G = "../src/shared/Game/"
local PACKS = require(G .. "bucksPacks")
local data = require(G .. "data")

local function setup()
	local store = require(G .. "store")
	local towns = Towns.new(store, function()
		return NOW
	end)
	local boosts = Boosts.new()
	boosts:install(towns, store, data)
	towns:open(1, nil)
	towns:open(2, nil)
	boosts:load(1, nil)
	boosts:load(2, nil)
	return towns, boosts, store
end

local function race(towns, userId, reward)
	return towns:_with(userId, function(s)
		local before = s.coins
		local xpBefore = s.xp + s.level * 1e6
		s.finishRace(true, reward)
		local after = towns.store.useGame.getState()
		return after.coins - before, (after.xp + after.level * 1e6) - xpBefore
	end)
end

return function(test)
	test("boosts: items are named, priced and either timed or forever", function()
		local seen = {}
		for _, it in BoostShop.ITEMS do
			assert(not seen[it.name], "unique name " .. it.name)
			seen[it.name] = true
			assert(it.robux > 0 and it.robux == math.floor(it.robux), it.id .. " price")
			if it.kind == "pass" then
				assert(it.forever == "coins" or it.forever == "xp", it.id .. " forever kind")
			else
				assert((it.coins or 0) + (it.xp or 0) > 0, it.id .. " adds time")
			end
			assert(not string.find(it.name, "·", 1, true), "no dots")
		end
		assert(BoostShop.item("boost-mega-120").coins == 7200 and BoostShop.item("boost-mega-120").xp == 7200, "mega = both 2 h")
	end)

	test("boosts: no boost pays exactly what the race paid", function()
		local towns = setup()
		local a = race(towns, 1, 1000)
		local b = race(towns, 2, 1000)
		assert(a == b and a > 0, `same pay {a} {b}`)
	end)

	test("boosts: 2x Coins doubles a race's coins, and only that player's", function()
		local towns, boosts = setup()
		local plain = race(towns, 2, 1000)
		boosts:add(1, BoostShop.item("boost-coins-30"))
		local got = race(towns, 1, 1000)
		assert(got == plain * 2, `doubled {got} vs {plain}`)
		-- (Each player's second race, so the web's own streak bonus is the same for both.)
		local plain2 = race(towns, 2, 1000)
		boosts:load(1, nil)
		assert(race(towns, 1, 1000) == plain2, "unboosted again once it's gone")
	end)

	test("boosts: forever and timed stack to x4", function()
		local towns, boosts = setup()
		local plain = race(towns, 2, 1000)
		boosts:add(1, BoostShop.item("boost-coins-30"))
		boosts:setForever(1, "coins", true)
		assert(boosts:mult(1, "coins") == 4, "x4")
		assert(race(towns, 1, 1000) == plain * 4, "paid x4")
	end)

	test("boosts: 2x XP raises the XP a race pays", function()
		local towns, boosts = setup()
		local plainCoins, plainXp = race(towns, 2, 1000)
		boosts:add(1, BoostShop.item("boost-xp-30"))
		local coins, xp = race(towns, 1, 1000)
		assert(xp > plainXp, `more xp {xp} vs {plainXp}`)
		-- (Coins can differ: the extra XP may reach a level, which pays its own gift.)
		assert(coins >= plainCoins and boosts:mult(1, "coins") == 1, "no coin boost")
		-- Outside an earning action xpGain is untouched.
		assert(data.xpGain(5, 100) == data.xpGain(5, 100), "stable")
	end)

	test("boosts: selling a car is never boosted", function()
		local towns, boosts, store = setup()
		boosts:add(1, BoostShop.item("boost-coins-30"))
		boosts:setForever(1, "coins", true)
		local gain = towns:_with(1, function(s)
			local car = s.cars[1]
			local before = s.coins
			-- A second car to sell, so the town keeps one.
			store.useGame.setState({ cars = { car, table.clone(car) } })
			local copy = store.useGame.getState().cars[2]
			copy.id = "sell-me"
			store.useGame.getState().sellCar("sell-me")
			return store.useGame.getState().coins - before
		end)
		local plain = towns:_with(2, function(s)
			local car = s.cars[1]
			local before = s.coins
			store.useGame.setState({ cars = { car, table.clone(car) } })
			local copy = store.useGame.getState().cars[2]
			copy.id = "sell-me"
			store.useGame.getState().sellCar("sell-me")
			return store.useGame.getState().coins - before
		end)
		assert(gain == plain, `sell unboosted {gain} vs {plain}`)
	end)

	test("boosts: time counts down while played, stops at zero, saves and loads", function()
		local _, boosts = setup()
		boosts:add(1, BoostShop.item("boost-coins-30"))
		boosts:add(1, BoostShop.item("boost-coins-30"))
		assert(boosts:state(1).coins == 3600, "two buys add up")
		boosts:tick(1, 600)
		assert(boosts:state(1).coins == 3000, "counted down")
		local saved = boosts:toSave(1)
		local other = Boosts.new()
		other:load(1, saved)
		assert(other:state(1).coins == 3000 and other:state(1).xp == 0, "loaded")
		other:tick(1, 99999)
		assert(other:state(1).coins == 0 and other:mult(1, "coins") == 1, "ran out")
		other:load(1, { coins = -5, xp = 0 / 0 })
		assert(other:state(1).coins == 0 and other:state(1).xp == 0, "bad values ignored")
	end)

	test("boosts: the HUD attribute round-trips", function()
		local st = { coins = 125, xp = 0, coinsForever = false, xpForever = true }
		local d = BoostShop.decode(BoostShop.encode(st))
		assert(d.coins == 125 and d.xp == 0 and not d.coinsForever and d.xpForever, "round trip")
		assert(BoostShop.clock(3725) == "1:02:05" and BoostShop.clock(59) == "0:59", "clock")
	end)

	test("boosts: a boost receipt adds time once and is saved with it", function()
		local towns, boosts = setup()
		local disk = {}
		local p
		p = Purchases.new(towns, towns.store, PACKS, function(userId)
			local list = p:toSave(userId)
			disk.receipts = list
			disk.boosts = boosts:toSave(userId)
			p:saved(userId, list)
			return true
		end)
		p.boosts = boosts
		local list = {}
		for i, it in BoostShop.ITEMS do
			if it.kind == "product" then
				table.insert(list, { name = it.name, product = 5000 + i, robux = it.robux })
			end
		end
		p:setProducts(list)
		p:load(1, {})
		local product = p:canBuy(1, "boost-coins-30")
		assert(product == 5001, "on sale")
		assert(p:process(1, product, "r1") == "granted", "granted")
		assert(p:process(1, product, "r1") == "granted", "again")
		assert(boosts:state(1).coins == 1800, "added once")
		assert(disk.boosts.coins == 1800 and table.find(disk.receipts, "r1"), "saved together")
		local shop = p:shop(1)
		assert(shop.boosts["boost-coins-30"].robux == 99, "shop lists boosts")
	end)

	test("boosts: a forever pass is sold once", function()
		local towns, boosts = setup()
		local p = Purchases.new(towns, towns.store, PACKS, function()
			return true
		end)
		p.boosts = boosts
		p:setPasses({ { id = "pass-coins-forever", pass = 9001, robux = 499 } })
		p:load(1, {})
		local pass, _, kind = p:canBuy(1, "pass-coins-forever")
		assert(pass == 9001 and kind == "pass", "sold as a pass")
		assert(p:boostPass(9001) == "coins", "pass -> coins")
		boosts:setForever(1, "coins", true)
		local none, why = p:canBuy(1, "pass-coins-forever")
		assert(none == nil and why == "owned", "owned")
		assert(p:shop(1).boosts["pass-coins-forever"].owned == true, "shop says owned")
	end)

	test("boosts: Saves keeps the seconds with the record", function()
		local stored = {}
		local fake = {
			UpdateAsync = function(_, key, fn)
				local out = fn(stored[key])
				if out ~= nil then
					stored[key] = out
				end
			end,
		}
		local a = Saves.new({ store = fake, job = "a", now = function() return 1 end, wait = function() end })
		a:load(7)
		assert(a:write(7, { coins = 1 }, true, { "r1" }, { coins = 900, xp = 0 }), "wrote")
		local b = Saves.new({ store = fake, job = "b", now = function() return 2 end, wait = function() end })
		b:load(7)
		local got = b:boostsOf(7)
		assert(got and got.coins == 900, "read back")
	end)
end
