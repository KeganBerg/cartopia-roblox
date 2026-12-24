--!nocheck
-- Tests for "a reason to win races" (shared/RaceUnlocks): each Campaign chapter's boss, the trophy
-- a player earns (bronze for clearing it, silver at 10 stars, gold at all 15), the boss's car for
-- sale only once beaten (at its showroom price, once), and which boss is next and known.

local data = require("../src/shared/Game/data")
local RU = require("../src/shared/RaceUnlocks")

-- A campaign save with `stars` in each of chapter ci's races (0 = not won).
local function save(ci, stars, into)
	local c = into or {}
	local ch = data.CAMPAIGN[ci]
	for i = 0, data.CAMPAIGN_RACES - 1 do
		c[data.campaignRaceId(ch, i)] = if type(stars) == "table" then stars[i + 1] else stars
	end
	return c
end

return function(test)
	test("race unlocks: one boss per Campaign chapter, each with a real car, a price and a trophy", function()
		assert(#RU.BOSSES == #data.CAMPAIGN, `{#RU.BOSSES} bosses for {#data.CAMPAIGN} chapters`)
		local titles = {}
		for ci, b in RU.BOSSES do
			assert(b.chapter == data.CAMPAIGN[ci].id, `chapter {ci} is {data.CAMPAIGN[ci].id}`)
			assert(RU.chapterOf(b.kind) == ci, `trophy kind {b.kind}`)
			local name, model, carName = RU.boss(data, ci)
			assert(type(name) == "string" and name ~= "", "the boss has a name")
			assert(data.carDef(model), `the boss's car {model} is a real car`)
			assert(carName ~= model, `{model} shows its name`)
			assert(RU.price(data, ci) > 0, `{model} has a showroom price`)
			local title = RU.carTitle(data, ci)
			assert(string.find(title, name, 1, true) and string.find(title, b.short, 1, true), title)
			assert(not titles[title], `two chapters sell {title}`)
			titles[title] = true
			for _, hex in { b.paint, b.color, b.dark } do
				assert(string.match(hex, "^#%x%x%x%x%x%x$"), `{b.kind} colour {hex}`)
			end
			-- What the prize card shows: the exact trophy, car and paint.
			local p = RU.prizes(data, ci)
			assert(p.kind == b.kind and p.model == model and p.paint == b.paint and p.car == title, "prize card")
		end
		assert(RU.chapterOf("chapter0") == nil and RU.chapterOf("chapter8") == nil and RU.chapterOf("crate") == nil, "not a trophy")
	end)

	test("race unlocks: no trophy until the chapter is cleared; bronze, silver at 10 stars, gold at 15", function()
		assert(RU.grade(data, {}, 1) == 0 and RU.grade(data, nil, 1) == 0, "nothing raced")
		-- Every race won but one: not cleared, no trophy, however many stars.
		assert(RU.grade(data, save(1, { 3, 3, 3, 3, 0 }), 1) == 0, "one race left")
		assert(RU.grade(data, save(1, 1), 1) == 1, "cleared with 5 stars: bronze")
		assert(RU.stars(data, save(1, 1), 1) == 5)
		assert(RU.grade(data, save(1, 2), 1) == 2, "10 stars: silver")
		assert(RU.grade(data, save(1, { 3, 3, 3, 3, 2 }), 1) == 2, "14 stars: still silver")
		assert(RU.grade(data, save(1, 3), 1) == 3, "all 15: gold")
		-- (A save can't count more than 3 stars a race.)
		assert(RU.stars(data, save(1, 9), 1) == 15, "stars capped at 3 a race")
		-- Clearing chapter 1 gives chapter 1's trophy only.
		assert(RU.grade(data, save(1, 3), 2) == 0, "chapter 2 untouched")
	end)

	test("race unlocks: the boss's car is for sale once beaten, once, for its price in coins", function()
		local price = RU.price(data, 1)
		local s = { campaign = {}, cars = {}, coins = price * 10 }
		local ok, why = RU.canBuy(data, s, 1)
		assert(not ok and why == "beat", "not before the boss is beaten")
		s.campaign = save(1, 1)
		ok, why = RU.canBuy(data, s, 1)
		assert(ok and why == nil, "beaten: on sale")
		s.coins = price - 1
		ok, why = RU.canBuy(data, s, 1)
		assert(not ok and why == "coins", "one coin short")
		s.coins = price
		assert(RU.canBuy(data, s, 1), "exactly enough")
		s.cars = { { rival = "c1" } }
		ok, why = RU.canBuy(data, s, 1)
		assert(not ok and why == "owned", "only once")
		assert(RU.owned(s.cars, 1) and not RU.owned(s.cars, 2), "owned is per chapter")
		ok, why = RU.canBuy(data, s, 99)
		assert(not ok and why == "beat", "no such chapter")
	end)

	test("race unlocks: the next boss is the first unbeaten; bosses past it stay a mystery", function()
		assert(RU.nextBoss(data, {}) == 1, "a new player faces chapter 1's boss")
		assert(RU.known(data, {}, 1) and not RU.known(data, {}, 2), "only the next boss is shown")
		local c = save(1, 1)
		save(2, 2, c)
		assert(RU.nextBoss(data, c) == 3, "two cleared: chapter 3 next")
		assert(RU.known(data, c, 1) and RU.known(data, c, 3) and not RU.known(data, c, 4), "known")
		for ci = 1, #data.CAMPAIGN do
			save(ci, 1, c)
		end
		assert(RU.nextBoss(data, c) == nil, "all beaten")
		for ci = 1, #data.CAMPAIGN do
			assert(RU.known(data, c, ci), `chapter {ci} known`)
		end
	end)
end
