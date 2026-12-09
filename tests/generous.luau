--!nocheck
-- Tests for the Roblox-only gift boost (shared/Generous): the boosted odds are the ones rolled and
-- shown, level ups drop free Street Crates, and a free crate only opens the crate it's for.
-- Runs last: apply() changes the web game's tables for the rest of the run.

local Generous = require("../src/shared/Generous")
local Crates = require("../src/server/Crates")
local Towns = require("../src/server/Towns")
local Js = require("../src/shared/Game/__js")

local NOW = 1760000000000
Js.setClock(function()
	return NOW
end)

local G = "../src/shared/Game/"
local function need(n)
	return require(G .. n)
end

return function(test)
	Generous.apply(need)
	local crates = need("crates")
	local store = need("store")

	test("generous: crate odds, pity and the shown odds use the boosted numbers", function()
		for _, c in crates.CRATES do
			local b = Generous.CRATES[c.id]
			assert(b, `boost for {c.id}`)
			assert(c.odds.car == b.odds.car and c.odds.skin == b.odds.skin, `{c.id} odds`)
			if b.pity then
				assert(c.pity.every == b.pity, `{c.id} pity`)
			end
			local o = crates.crateOddsShown(c, 1, true, true)
			local sum = o.coins + o.hat + o.card + o.mod + o.car + o.skin
			assert(math.abs(sum - 100) <= 3, `{c.id} shown odds add up to ~100 ({sum})`)
		end
		assert(crates.crateOddsShown(crates.crateDef("diamond"), 1).skin == 22, "diamond skins 22%")
	end)

	test("generous: daily spin, level gems and chest pay", function()
		local wheel = need("wheel")
		local total = 0
		for _, s in wheel.WHEEL do
			assert(s.weight == Generous.WHEEL[s.id], `slice {s.id}`)
			total += s.weight
		end
		assert(total == 100, "spin weights add to 100")
		local data = need("data")
		assert(data.LEVEL_GEMS == 25, "level gems")
		assert(data.QUEST_PAY.daily.chest.coins == 600 and data.QUEST_PAY.weekly.chest.bucks == 60, "chests")
		assert(data.QUEST_PAY.daily.task.xp == 20, "untouched fields stay")
	end)

	test("generous: gift sources open a Street Crate; others keep the web's crate", function()
		local cups = need("cups")
		assert(cups.freeCrateOf("gift:lv4") == "street")
		assert(cups.freeCrateOf("arcade:x") == "gold")
		assert(cups.freeCrateOf("cup:rookie") == "garage")
		assert(#Generous.levelGifts(3, 5) == 2 and Generous.levelGifts(3, 5)[2] == "gift:lv5")
		assert(#Generous.levelGifts(1, 30) == 0, "a big jump gives none")
	end)

	test("towns: a turn that waits (a DataStore read) can't come back to another town's state", function()
		local towns = Towns.new(store, function()
			return NOW
		end)
		towns:open(1, nil)
		towns:open(2, nil)
		towns:_with(1, function()
			store.useGame.setState({ coins = 111, townName = "One" })
		end)
		towns:_with(2, function()
			store.useGame.setState({ coins = 222, townName = "Two" })
		end)
		-- Town 1's turn waits in the middle (as a race mode's board read does in Roblox).
		local first = coroutine.create(function()
			towns:_with(1, function()
				coroutine.yield()
				local s = store.useGame.getState()
				store.useGame.setState({ coins = s.coins + 5 })
			end)
		end)
		assert(coroutine.resume(first))
		-- Town 2's turn comes meanwhile: it waits for town 1's (the wait lets town 1 finish).
		towns.wait = function()
			assert(coroutine.resume(first))
			return 0.1
		end
		towns:_with(2, function()
			local s = store.useGame.getState()
			store.useGame.setState({ coins = s.coins + 1 })
		end)
		local one, two = towns:snapshot(1).save, towns:snapshot(2).save
		assert(one.townName == "One" and one.coins == 116, `town 1 kept: {one.townName} {one.coins}`)
		assert(two.townName == "Two" and two.coins == 223, `town 2 kept: {two.townName} {two.coins}`)
		-- Without a way to wait, the second turn is refused rather than mixed up.
		local second = coroutine.create(function()
			towns:_with(1, function()
				coroutine.yield()
			end)
		end)
		assert(coroutine.resume(second))
		towns.wait = nil
		local ok = pcall(towns._with, towns, 2, function() end)
		assert(not ok, "refused")
		assert(coroutine.resume(second))
		assert(towns:snapshot(2).save.coins == 223)
	end)

	test("generous: a level up adds a free Street Crate, loading a save doesn't", function()
		local towns = Towns.new(store, function()
			return NOW
		end)
		towns.onLevelUp = function(game, from, to)
			local have = table.clone(game.getState().freeCrates or {})
			for _, g in Generous.levelGifts(from, to) do
				table.insert(have, g)
			end
			game.setState({ freeCrates = have })
		end
		towns:open(1, nil)
		local lv = towns:snapshot(1).save.level
		assert(#(towns:snapshot(1).save.freeCrates or {}) == 0, "no gift on open")
		towns:_with(1, function()
			store.useGame.setState({ level = lv + 1 })
		end)
		local free = towns:snapshot(1).save.freeCrates or {}
		assert(#free == 1 and free[1] == `gift:lv{lv + 1}`, "one gift crate")

		local c = Crates.new(towns, store, crates)
		c.cups = need("cups")
		local _, why = c:open(1, "diamond", free[1], 1)
		assert(why == "bad free crate", "a gift can't open a Diamond Crate")
		local opens, why2 = c:open(1, "street", free[1], 1)
		assert(opens and #opens == 1, `gift opens a Street Crate: {why2}`)
		assert(#(towns:snapshot(1).save.freeCrates or {}) == 0, "gift used up")
	end)
end
