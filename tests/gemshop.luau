--!nocheck
-- Tests for the Store's Gem Shop (shared/GemShop): Kegan's approved packs and gem prices, coins at
-- the web game's gem rate for the player's level, and paying only with enough gems.

local GemShop = require("../src/shared/GemShop")
local BoostShop = require("../src/shared/BoostShop")
local RollOdds = require("../src/shared/RollOdds")
local packs = require("../src/shared/Game/bucksPacks")

return function(test)
	test("gem shop: Kegan's packs and prices (2026-12-13)", function()
		local want = {
			["gem-coins-25"] = 25,
			["gem-coins-100"] = 100,
			["gem-coins-250"] = 250,
			["gem-boost-coins"] = 200,
			["gem-boost-xp"] = 150,
			["gem-luck-lucky"] = 25,
			["gem-luck-super"] = 100,
			["gem-luck-mega"] = 400,
		}
		local n = 0
		for _, it in GemShop.ITEMS do
			n += 1
			assert(want[it.id] == it.gems, `{it.id} costs {it.gems}`)
		end
		assert(n == 8, `{n} items`)
	end)

	test("gem shop: coins follow the web's gem rate and the bonuses", function()
		for _, l in { 1, 10, 37 } do
			assert(GemShop.coinsPerGem(l) == packs.gemCoins(l), `rate at {l}`)
		end
		assert(GemShop.coinsFor(GemShop.item("gem-coins-25"), 10) == 3300)
		assert(GemShop.coinsFor(GemShop.item("gem-coins-100"), 10) == 14300)
		assert(GemShop.coinsFor(GemShop.item("gem-coins-250"), 10) == 39000)
		assert(GemShop.coinsFor(GemShop.item("gem-boost-xp"), 10) == 0)
		assert(GemShop.commas(39000) == "39,000")
	end)

	test("gem shop: boosts match the Robux 30-minute ones, potions are real ones", function()
		assert(GemShop.item("gem-boost-coins").coins == BoostShop.item("boost-coins-30").coins)
		assert(GemShop.item("gem-boost-xp").xp == BoostShop.item("boost-xp-30").xp)
		local ids = {}
		for _, p in RollOdds.POTIONS do
			ids[p.id] = true
		end
		for _, it in GemShop.ITEMS do
			for id in it.potions or {} do
				assert(ids[id], `unknown potion {id}`)
			end
		end
	end)

	test("gem shop: pays only with enough gems", function()
		local it = GemShop.item("gem-coins-100")
		local after, why = GemShop.pay(it, 99, 500, 10)
		assert(after == nil and why == "gems")
		after = GemShop.pay(it, 100, 500, 10)
		assert(after.bucks == 0 and after.coins == 14800)
		local boost = GemShop.item("gem-boost-xp")
		after = GemShop.pay(boost, 400, 500, 10)
		assert(after.bucks == 250 and after.coins == 500)
		assert((GemShop.pay(it, nil, 0, 1)) == nil)
	end)
end
