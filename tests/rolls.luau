--!nocheck
-- Tests for Lucky Roll (shared/RollOdds, server/Rolls): the shown odds are the rolled odds, luck
-- multiplies and caps, rolls come with time, potions work, and pulls go to the garage.

local RollOdds = require("../src/shared/RollOdds")
local Rolls = require("../src/server/Rolls")

local function seeded(seed: number)
	math.randomseed(seed)
	return function()
		return math.random()
	end
end

local function fake(opts: any?)
	local o = opts or {}
	local t = { now = 1760000000, saved = {}, stored = o.stored or {}, level = o.level or 1, owned = {}, shouts = {}, boards = {}, changes = 0 }
	t.rolls = Rolls.new({
		now = function()
			return t.now
		end,
		rand = o.rand or seeded(1),
		load = function(id)
			if o.down then
				return false
			end
			return t.stored[id]
		end,
		save = function(id, rec)
			t.saved[id] = rec
		end,
		level = function()
			return t.level
		end,
		grant = function(_, model)
			if t.owned[model] then
				return { dupe = true, coins = 10 }
			end
			t.owned[model] = true
			return { dupe = false }
		end,
		shout = function(id, model, x)
			table.insert(t.shouts, { id, model, x })
		end,
		board = function(id, model, x)
			table.insert(t.boards, { id, model, x })
		end,
		changed = function()
			t.changes += 1
		end,
	})
	return t
end

return function(test)
	test("rolls: every machine car is a real car, in one tier only, and no paid car is in it", function()
		local data = require("../src/shared/Game/data")
		local seen = {}
		for _, t in RollOdds.TIERS do
			for _, id in t.cars do
				assert(not seen[id], `{id} twice`)
				seen[id] = true
				local def
				for _, c in data.CARS do
					if c.id == id then
						def = c
					end
				end
				assert(def, `{id} is a car`)
				assert(not def.pack and not def.season, `{id} is sold, so it can't be rolled`)
			end
		end
	end)

	test("rolls: the shown base odds are exact and add up to the whole roll", function()
		local c = RollOdds.chances(1)
		local sum = 0
		for _, t in RollOdds.TIERS do
			sum += c[t.id].tier
			if t.x > 0 then
				assert(math.abs(c[t.id].car - 1 / t.x) < 1e-12, t.id)
				assert(RollOdds.baseX(t) == t.x, t.id)
			end
		end
		assert(math.abs(sum - 1) < 1e-9, "sums to 1")
		assert(RollOdds.baseX(RollOdds.TIERS[#RollOdds.TIERS]) == 12, "Commons are 1 in 12 each")
		-- luck divides X
		local c2 = RollOdds.chances(5)
		assert(math.abs(c2.legendary.car - 5 / 25000) < 1e-12, "luck x5")
	end)

	test("rolls: rolling many times lands near the shown odds", function()
		local rand = seeded(7)
		local n, hits = 200000, {}
		for _ = 1, n do
			local _, t = RollOdds.roll(1, rand)
			hits[t.id] = (hits[t.id] or 0) + 1
		end
		local c = RollOdds.chances(1)
		for _, id in { "common", "uncommon", "rare" } do
			local got = (hits[id] or 0) / n
			assert(math.abs(got - c[id].tier) < c[id].tier * 0.05, `{id}: {got} vs {c[id].tier}`)
		end
	end)

	test("rolls: luck multiplies, includes level, and caps at x100", function()
		local l = RollOdds.luck(10, {}, false, false)
		assert(math.abs(l.total - 1.2) < 1e-9, "level 10 = x1.2")
		l = RollOdds.luck(40, { lucky = true, super = true }, true, true)
		assert(math.abs(l.raw - 1.8 * 2 * 5 * 2 * 2) < 1e-9, "stacks")
		l = RollOdds.luck(40, { lucky = true, super = true, miracle = true }, true, true)
		assert(l.total == 100, "capped")
	end)

	test("rolls: a new player gets 10 rolls and today's Lucky Potion; time adds rolls up to 200", function()
		local f = fake()
		assert(f.rolls:join(1))
		local info = f.rolls:info(1)
		assert(info.rolls == 10 and info.potions.lucky == 1, "start")
		f.rolls:tick(29)
		assert(f.rolls:info(1).rolls == 10)
		f.rolls:tick(1)
		assert(f.rolls:info(1).rolls == 11, "a roll each 30 s")
		f.rolls:tick(30 * 500)
		assert(f.rolls:info(1).rolls == 200, "capped at 200")
		-- the next day: one more Lucky Potion
		f.now += 86400
		f.rolls:tick(1)
		assert(f.rolls:info(1).potions.lucky == 2, "daily potion")
		f.rolls:leave(1)
		assert(f.saved[1] and f.saved[1].rolls == 200, "saved on leave")
		-- back again the same day: no extra potion, the stash kept
		assert(f.rolls:join(1) == true)
		f.stored[1] = f.saved[1]
	end)

	test("rolls: a store that can't be read doesn't load (no free reset)", function()
		local f = fake({ down = true })
		assert(f.rolls:join(1) == false)
		assert(f.rolls:roll(1) == nil)
	end)

	test("rolls: rolling spends a roll, gives the car, and duplicates pay back", function()
		local f = fake({ stored = { [1] = { rolls = 3, day = math.floor(1760000000 / 86400) } } })
		f.rolls:join(1)
		local seen = {}
		for i = 1, 3 do
			f.rolls.last[1] = nil -- skip the reel's wait
			local r = f.rolls:roll(1)
			assert(r and r.model, `roll {i}`)
			assert(r.dupe == (seen[r.model] == true), "dupe flag")
			seen[r.model] = true
		end
		f.rolls.last[1] = nil
		local r, why = f.rolls:roll(1)
		assert(r == nil and why == "no rolls", "empty stash")
		assert(f.rolls:info(1).total == 3)
	end)

	test("rolls: rolling too fast is refused", function()
		local f = fake()
		f.rolls:join(1)
		assert(f.rolls:roll(1))
		local r, why = f.rolls:roll(1)
		assert(r == nil and why == "slow")
	end)

	test("rolls: potions add luck for their time, a Miracle lasts one roll", function()
		local f = fake({ level = 0 })
		f.rolls:join(1)
		assert(f.rolls:drink(1, "lucky"))
		assert(f.rolls:luckOf(1).total == 2, "lucky x2")
		local ok, why = f.rolls:drink(1, "lucky")
		assert(not ok and why == "none")
		f.rolls:give(1, "lucky")
		f.rolls:drink(1, "lucky")
		assert(f.rolls:info(1).left.lucky == 600, "drinking again adds time")
		f.now += 601
		assert(f.rolls:luckOf(1).total == 1, "ran out")
		f.rolls:give(1, "miracle")
		f.rolls:drink(1, "miracle")
		assert(f.rolls:luckOf(1).total == 25, "miracle")
		f.rolls.last[1] = nil
		f.rolls:roll(1)
		assert(f.rolls:luckOf(1).total == 1, "miracle used up")
	end)

	test("rolls: every 10th roll is a bonus roll", function()
		local f = fake({ level = 0, stored = { [1] = { rolls = 50, total = 9 } } })
		f.rolls:join(1)
		assert(f.rolls:luckOf(1).total == 2, "10th roll x2")
		f.rolls:roll(1)
		assert(f.rolls:luckOf(1).total == 1)
	end)

	test("rolls: a Legendary pull shouts and gives the server x2 luck for 3 minutes", function()
		-- rand 0 always lands on the rarest car
		local f = fake({ level = 0, rand = function()
			return 0
		end })
		f.rolls:join(1)
		local r = f.rolls:roll(1)
		assert(r.tier == "divine" and r.x == 25000000)
		assert(#f.shouts == 1 and #f.boards == 1)
		assert(f.rolls:serverLuck(), "server luck on")
		assert(f.rolls:luckOf(1).total == 2)
		f.now += 181
		assert(not f.rolls:serverLuck(), "off after 3 minutes")
		assert(f.rolls:info(1).best.x == 25000000, "best pull kept")
	end)

	test("rolls: level ups and chests give potions", function()
		assert(table.concat(RollOdds.levelPotions(9, 10), ",") == "super,miracle")
		assert(table.concat(RollOdds.levelPotions(10, 14), ",") == "")
		assert(#RollOdds.levelPotions(40, 50) == 2, "50 and 45 give Supers, no Miracle past 40")
		local f = fake()
		f.rolls:join(1)
		f.rolls:levelUp(1, 4, 5)
		assert(f.rolls:info(1).potions.super == 1)
		assert(f.rolls:chest(1, "daily") == "lucky" and f.rolls:chest(1, "weekly") == "super")
		assert(f.rolls:info(1).potions.lucky == 2 and f.rolls:info(1).potions.super == 2)
	end)

	test("rolls: a messy saved record is cleaned", function()
		local rec = Rolls.clean({ rolls = 1e9, potions = { lucky = -3, super = "x" }, best = { model = "nope", x = 5 }, miracle = 0 / 0 })
		assert(rec.rolls == 200 and rec.potions.lucky == 0 and rec.potions.super == 0 and rec.best == nil and rec.miracle == 0)
	end)
end
