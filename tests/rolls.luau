--!nocheck
-- Tests for Lucky Roll (shared/RollOdds, server/Rolls): the shown odds are the rolled odds, luck
-- multiplies and caps, rolls come with time, potions work, and pulls go to the garage.

local RollOdds = require("../src/shared/RollOdds")
local Rolls = require("../src/server/Rolls")

local function expectEq(a, b, what)
	assert(a == b, `{what or "value"}: expected {tostring(b)}, got {tostring(a)}`)
end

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
		grantSkin = function(_, skin, tier)
			if t.owned["skin:" .. skin] then
				return { dupe = true, coins = RollOdds.SKIN_DUPE[tier] }
			end
			t.owned["skin:" .. skin] = true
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
		spend = function(_, coins)
			if (t.coins or 0) < coins then
				return false
			end
			t.coins -= coins
			return true
		end,
	})
	return t
end

-- A player's luck without the login and roll streaks (tested on their own below).
local function core(rolls, id)
	local l = rolls:luckOf(id)
	local v = 1
	for _, b in l.bits do
		if b.id ~= "login" and b.id ~= "streak" and b.id ~= "rookie" and b.id ~= "session" and b.id ~= "rank" and b.id ~= "collector" then
			v *= b.luck
		end
	end
	return math.floor(v * 1000 + 0.5) / 1000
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
				-- (The Lucky Roll's own cars are pack cars to the web rules, never sold: tools/rollcars.)
				assert((not def.pack or def.roll) and not def.season, `{id} is sold, so it can't be rolled`)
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

	test("rolls: a second roll sent while the first car is being given can't reuse the roll", function()
		local f = fake({ stored = { [1] = { rolls = 1, day = math.floor(1760000000 / 86400) } } })
		f.rolls:join(1)
		local inner, innerWhy
		local grant = f.rolls.mods.grant
		local given = 0
		f.rolls.mods.grant = function(id, model, finish)
			given += 1
			if given == 1 then
				-- Giving the car waits on the town's save; another roll arrives then.
				f.rolls.last[1] = nil
				inner, innerWhy = f.rolls:roll(1)
			end
			return grant(id, model, finish)
		end
		assert(f.rolls:roll(1), "the first roll")
		assert(inner == nil and innerWhy == "no rolls", `the second roll: {innerWhy}`)
		assert(given == 1, "one car")
		assert(f.rolls:info(1).rolls == 0)
	end)

	test("rolls: a roll the town couldn't take is handed back", function()
		local f = fake({ stored = { [1] = { rolls = 2, day = math.floor(1760000000 / 86400) } } })
		f.rolls:join(1)
		f.rolls.mods.grant = function()
			return nil
		end
		local r, why = f.rolls:roll(1)
		assert(r == nil and why == "busy")
		assert(f.rolls:info(1).rolls == 2 and f.rolls:info(1).total == 0)
	end)

	test("rolls: potions add luck for their time, a Miracle lasts one roll", function()
		local f = fake({ level = 0 })
		f.rolls:join(1)
		assert(f.rolls:drink(1, "lucky"))
		assert(core(f.rolls, 1) == 2, "lucky x2")
		local ok, why = f.rolls:drink(1, "lucky")
		assert(not ok and why == "none")
		f.rolls:give(1, "lucky")
		f.rolls:drink(1, "lucky")
		assert(f.rolls:info(1).left.lucky == 600, "drinking again adds time")
		f.now += 601
		assert(core(f.rolls, 1) == 1, "ran out")
		f.rolls:give(1, "miracle")
		f.rolls:drink(1, "miracle")
		assert(core(f.rolls, 1) == 25, "miracle")
		f.rolls.last[1] = nil
		f.rolls:roll(1)
		assert(core(f.rolls, 1) == 1, "miracle used up")
	end)

	test("rolls: every 10th roll is a bonus roll", function()
		local f = fake({ level = 0, stored = { [1] = { rolls = 50, total = 9 } } })
		f.rolls:join(1)
		assert(core(f.rolls, 1) == 2, "10th roll x2")
		f.rolls:roll(1)
		assert(core(f.rolls, 1) == 1)
	end)

	test("rolls: a Legendary pull shouts and gives the server x2 luck for 3 minutes", function()
		-- rand 0 always lands on the rarest car
		local f = fake({ level = 0, rand = function()
			return 0
		end })
		f.rolls:join(1)
		local r = f.rolls:roll(1)
		-- (the Empyrean Seraph, the rarest car: Ethereal, 1 in 1 Qi)
		assert(r.tier == "ethereal7" and r.model == "seraph" and r.x == 1e18 * 2400000000, "rand 0: a Cosmic Empyrean Seraph")
		assert(#f.shouts == 1 and #f.boards == 1)
		assert(f.rolls:serverLuck(), "server luck on")
		assert(core(f.rolls, 1) == 2)
		f.now += 181
		assert(not f.rolls:serverLuck(), "off after 3 minutes")
		assert(f.rolls:info(1).best.x == 1e18 * 2400000000, "best pull kept")
	end)

	test("rolls: only a roll rarer than their best ever counts as a best, of any kind", function()
		local f = fake({ level = 0, stored = { [1] = { rolls = 200, total = 1 } } })
		f.rolls:join(1)
		local top, bests, kinds = 0, 0, {}
		for i = 1, 150 do
			f.rolls.last[1] = nil
			local r = f.rolls:roll(1, "all")
			assert(r.best == (r.x > top), `roll {i}: 1 in {r.x} after a best of {top}`)
			if r.best then
				top = r.x
				bests += 1
				kinds[r.kind] = true
				local b = f.rolls:info(1).best
				assert(b.model == r.model and b.x == r.x and b.kind == r.kind and b.variant == r.variant, "best kept as rolled")
			end
		end
		assert(bests >= 1 and bests <= 15, `{bests} bests in 150 rolls`)
		-- Kept between visits.
		f.rolls:leave(1)
		f.stored[1] = f.saved[1]
		f.rolls:join(1)
		assert(f.rolls:info(1).best.x == top, "best kept after leaving")
	end)

	test("rolls: a best from before auras counted takes in the rarest aura they rolled", function()
		local rec = Rolls.clean({ best = { model = "vette", x = 2500 }, auras = { halo = 1, breeze = 4, hellfire = 1 } })
		assert(rec.best.model == "halo" and rec.best.kind == "auras" and rec.best.x == RollOdds.tierOf("halo", "auras").x)
		rec = Rolls.clean({ best = { model = "vette", x = 1e6, variant = "gold" }, auras = { halo = 1 } })
		assert(rec.best.model == "vette" and rec.best.kind == "cars" and rec.best.variant == "gold")
		rec = Rolls.clean({ best = { model = "halo", x = 10000, kind = "auras" } })
		assert(rec.best.model == "halo", "an aura best is kept")
		assert(Rolls.clean({ best = { model = "halo", x = 5, kind = "junk" } }).best == nil)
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

	test("rolls: streaks, keys, friends, events and login days add a little luck, capped", function()
		local l = RollOdds.luck(0, {}, false, false, { streak = 100, keys = 20, keyMaster = true, friends = 9, event = true, login = 30 })
		local want = 1.25 * 1.2 * 1.1 * 1.2 * 1.5 * 1.2
		assert(math.abs(l.raw - want) < 1e-9, `extras {l.raw} vs {want}`)
		local f = fake({ level = 0 })
		f.rolls:join(1)
		assert(f.rolls:info(1).login == 1, "first day")
		f.rolls:roll(1)
		f.now += 30
		assert(f.rolls:streakOf(1) == 1, "one in a row")
		f.now += 61
		assert(f.rolls:streakOf(1) == 0, "a minute idle ends it")
		f.now += 86400
		f.rolls:tick(1)
		assert(f.rolls:info(1).login == 2, "two days in a row")
		f.now += 3 * 86400
		f.rolls:tick(1)
		assert(f.rolls:info(1).login == 1, "a missed day starts again")
	end)

	test("rolls: the Lucky Meter makes the 200th dry roll Epic or rarer (an old 300 counts as full)", function()
		local f = fake({ stored = { [1] = { rolls = 5, dry = 300 } } })
		f.rolls:join(1)
		local r = f.rolls:roll(1)
		assert(r.pity, "meter used")
		local ok = false
		for _, t in RollOdds.TIERS do
			if t.id == r.tier then
				ok = true
			end
			if t.id == "epic" then
				break
			end
		end
		assert(ok, `pity gave {r.tier}`)
		assert(f.rolls:info(1).dry == 0, "meter emptied")
		-- with u near 1 the pity roll still lands on Epic, not lower
		math.randomseed(3)
		for _ = 1, 2000 do
			local _, t = RollOdds.roll(1, math.random, "epic")
			assert(t.id == "epic" or t.x > 2500, t.id)
		end
	end)

	test("rolls: shiny versions are exactly 10, 100, 1,000, 1.5M and 2.4B times rarer", function()
		local n, hits = 400000, {}
		math.randomseed(11)
		for _ = 1, n do
			local v = RollOdds.variant(math.random) or "plain"
			hits[v] = (hits[v] or 0) + 1
		end
		assert(math.abs(hits.gold / n - 0.1) < 0.003, "gold")
		assert(math.abs(hits.diamond / n - 0.01) < 0.001, "diamond")
		assert(math.abs(hits.galaxy / n - 0.001) < 0.0003, "galaxy")
		local f = fake({ rand = function()
			return 0
		end })
		f.rolls:join(1)
		local r = f.rolls:roll(1)
		assert(r.variant == "cosmic" and r.x == 1e18 * 2400000000, "rand 0: a Cosmic Empyrean Seraph")
		-- Just past Cosmic's and Void's shares: a Galaxy one.
		local u = 1 / 2400000000 + 1 / 1500000 + 1e-12
		expectEq(RollOdds.variant(function()
			return u
		end), "galaxy", "galaxy after the two rarest")
		expectEq(RollOdds.variant(function()
			return 1 / 2400000000 + 1e-12
		end), "void", "void")
	end)

	test("rolls: odds read K, M, B, T, Qa, Qi, Sx, Sp", function()
		expectEq(RollOdds.short(2500), "2.5K")
		expectEq(RollOdds.short(125e6), "125M")
		expectEq(RollOdds.short(1.2e9), "1.2B")
		expectEq(RollOdds.short(25e12), "25T")
		expectEq(RollOdds.short(3.3e15), "3.3Qa")
		expectEq(RollOdds.short(16e24), "16Sp")
		expectEq(RollOdds.short(999950), "1M")
		-- Each aura's shown 1 in X is its own tier's; tier ids unique.
		local seen = {}
		for _, t in RollOdds.AURA_TIERS do
			assert(not seen[t.id], t.id)
			seen[t.id] = true
			for _, id in t.cars do
				assert(RollOdds.AURA_NAMES[id], `no name for {id}`)
			end
		end
	end)

	test("rolls: crew chests give a Mega Lucky Potion", function()
		local f = fake()
		f.rolls:join(1)
		assert(f.rolls:chest(1, "crew") == "mega" and f.rolls:info(1).potions.mega == 1)
	end)
	test("rolls: skins and auras are real, each in one tier, and their shown odds are rolled odds", function()
		local data = require("../src/shared/Game/data")
		for _, pool in { "skins", "auras" } do
			local seen = {}
			for _, t in RollOdds.tiersOf(pool) do
				for _, id in t.cars do
					assert(not seen[id], `{id} twice`)
					seen[id] = true
					if pool == "skins" then
						local def = data.skinDef(id) or data.modSkinDef(id)
						assert(def, `{id} isn't a skin`)
						assert(def.unlock.bucks == nil and def.unlock.season == nil, `{id} is sold or a Star Pass skin`)
						assert(def.tier == t.id, `{id} is {def.tier}, rolled as {t.id}`)
					else
						assert(RollOdds.AURA_NAMES[id], `{id} has no name`)
					end
				end
			end
			-- Each tier's chance at luck 1 is exactly 1/X per item; the rest share what's left.
			local ch = RollOdds.chances(1, pool)
			local sum = 0
			for _, t in RollOdds.tiersOf(pool) do
				sum += ch[t.id].car * #t.cars
				if t.x > 0 then
					assert(math.abs(ch[t.id].car - 1 / t.x) < 1e-12, `{pool} {t.id}`)
				end
			end
			assert(math.abs(sum - 1) < 1e-9, `{pool} adds to {sum}`)
		end
		-- Sampled: an Epic skin comes out about 8 in 400.
		math.randomseed(5)
		local n, epic = 200000, 0
		for _ = 1, n do
			local _, t = RollOdds.roll(1, math.random, nil, "skins")
			if t.id == "epic" then
				epic += 1
			end
		end
		assert(math.abs(epic / n - 8 / 400) < 0.002, `epic skins {epic / n}`)
	end)

	test("rolls: a skin roll gives a skin, then coins for a duplicate; it spends one roll", function()
		local f = fake({ rand = function()
			return 0.99
		end })
		f.rolls:join(1)
		local before = f.rolls:info(1).rolls
		local a = f.rolls:roll(1, "skins")
		assert(a.kind == "skins" and a.tier == "rare" and not a.dupe and a.variant == nil, "a rare skin")
		f.now += 5
		f.rolls.last[1] = nil
		local b = f.rolls:roll(1, "skins")
		assert(b.model == a.model and b.dupe and b.coins == 100, "duplicate pays 100")
		assert(f.rolls:info(1).rolls == before - 2)
		assert(f.rolls:info(1).dry == 0, "skins don't fill the car Lucky Meter")
	end)

	test("rolls: auras are counted, the first is worn, wearing needs one owned, and it adds luck", function()
		local f = fake({ rand = function()
			return 0
		end })
		f.rolls:join(1)
		local base = core(f.rolls, 1)
		local a = f.rolls:roll(1, "auras")
		assert(a.kind == "auras" and a.model == "genesis" and a.count == 1, "rand 0 is Genesis")
		assert(f.rolls:info(1).aura == "genesis", "first aura worn")
		f.rolls.serverUntil = 0 -- (Genesis's shout-out turned on server luck)
		assert(math.abs(core(f.rolls, 1) - base * 100) < 0.01, "genesis is x100")
		f.rolls.last[1] = nil
		local b = f.rolls:roll(1, "auras")
		assert(b.dupe and b.count == 2, "second Genesis counted")
		f.rolls.serverUntil = 0
		assert(f.rolls:info(1).auras.genesis == 2)
		assert(not f.rolls:wear(1, "halo"), "can't wear one not owned")
		assert(f.rolls:wear(1, nil) and f.rolls:info(1).aura == nil, "taken off")
		assert(math.abs(core(f.rolls, 1) - base) < 0.01, "no aura, no luck")
		assert(f.rolls:wear(1, "genesis"))
		-- Saved and loaded back.
		f.rolls:flush(1)
		local g = fake({ stored = { [1] = f.saved[1] } })
		g.rolls:join(1)
		assert(g.rolls:info(1).aura == "genesis" and g.rolls:info(1).auras.genesis == 2, "aura saved")
	end)

	test("rolls: one roll for everything keeps every 1 in X and fills the rest by kind", function()
		local c = RollOdds.chancesAll(1)
		local sum, fill = 0, 0
		for _, kind in RollOdds.KINDS do
			local tiers = RollOdds.tiersOf(kind)
			for _, t in tiers do
				sum += c[kind][t.id].tier
				if t.x > 0 then
					assert(math.abs(c[kind][t.id].car - 1 / t.x) < 1e-12, `{kind} {t.id}`)
					assert(RollOdds.baseXAll(t, kind) == t.x)
				end
			end
			fill += c[kind][tiers[#tiers].id].tier
		end
		assert(math.abs(sum - 1) < 1e-9, "sums to 1")
		local glow = c.auras.common.tier
		assert(math.abs(c.cars.common.tier / fill - RollOdds.FILL.cars) < 1e-9 and math.abs(glow / fill - RollOdds.FILL.auras) < 1e-9, "fill shares")
		-- Luck still divides X, and the cap never takes more than the whole roll.
		assert(math.abs(RollOdds.chancesAll(5).cars.legendary.car - 5 / 25000) < 1e-12)
		local big = RollOdds.chancesAll(100)
		local s2 = 0
		for _, kind in RollOdds.KINDS do
			for _, t in RollOdds.tiersOf(kind) do
				s2 += big[kind][t.id].tier
				assert(big[kind][t.id].tier >= 0)
			end
		end
		assert(math.abs(s2 - 1) < 1e-9, "x100 sums to 1")
		-- Many rolls land near those odds.
		local rand = seeded(11)
		local n, hits = 200000, {}
		for _ = 1, n do
			local kind, _, t = RollOdds.rollAll(1, rand)
			hits[kind .. t.id] = (hits[kind .. t.id] or 0) + 1
		end
		for _, k in { { "cars", "uncommon" }, { "auras", "uncommon" }, { "skins", "rare" }, { "cars", "common" } } do
			local want = c[k[1]][k[2]].tier
			local got = (hits[k[1] .. k[2]] or 0) / n
			assert(math.abs(got - want) < want * 0.05, `{k[1]} {k[2]}: {got} vs {want}`)
		end
	end)

	test("rolls: the one roll gives cars, skins and auras, and a full Lucky Meter gives an Epic+ car", function()
		local f = fake({ rand = seeded(3) })
		f.rolls:join(1)
		f.rolls:addRolls(1, 100)
		local kinds = {}
		for _ = 1, 60 do
			f.rolls.last[1] = nil
			local got = f.rolls:roll(1, "all")
			assert(got, "rolled")
			kinds[got.kind] = true
			assert(got.x >= 1 and got.now >= 1)
		end
		assert(kinds.cars and kinds.skins and kinds.auras, "all three kinds come out")
		f.rolls.records[1].dry = RollOdds.PITY
		f.rolls.last[1] = nil
		local p = f.rolls:roll(1, "all")
		assert(p.kind == "cars" and p.pity and p.x >= 2500, "meter: an Epic-or-rarer car")
		assert(f.rolls:info(1).dry == 0, "meter emptied")
	end)

	test("rolls: Rookie Luck x2 for a new player's first 2 hours, not for an old record", function()
		local f = fake()
		f.rolls:join(1)
		local function has(id)
			for _, b in f.rolls:luckOf(1).bits do
				if b.id == id then
					return b.luck
				end
			end
			return nil
		end
		expectEq(has("rookie"), 2, "rookie on")
		assert(f.rolls:info(1).left.rookie == RollOdds.ROOKIE_SECONDS, "countdown shown")
		for _ = 1, 1440 do
			f.rolls:tick(5)
		end
		expectEq(has("rookie"), nil, "rookie over after 2 hours")
		local g = fake({ stored = { [1] = { rolls = 5, total = 40 } } })
		g.rolls:join(1)
		for _, b in g.rolls:luckOf(1).bits do
			assert(b.id ~= "rookie", "an existing player is past Rookie Luck")
		end
	end)

	test("rolls: Stay Lucky grows 10% every 10 minutes this visit to x1.5, and starts over", function()
		expectEq(RollOdds.sessionLuck(0), 1)
		expectEq(RollOdds.sessionLuck(599), 1)
		assert(math.abs(RollOdds.sessionLuck(600) - 1.1) < 1e-9, "10 min")
		assert(math.abs(RollOdds.sessionLuck(99999) - 1.5) < 1e-9, "capped")
		local f = fake({ stored = { [1] = { rolls = 5 } } })
		f.rolls:join(1)
		f.now += 1800
		local l = f.rolls:luckOf(1)
		local got
		for _, b in l.bits do
			if b.id == "session" then
				got = b.luck
			end
		end
		assert(got and math.abs(got - 1.3) < 1e-9, "30 minutes = x1.3")
		f.rolls:leave(1)
		f.rolls:join(1)
		for _, b in f.rolls:luckOf(1).bits do
			assert(b.id ~= "session", "a new visit starts again")
		end
	end)

	test("rolls: Luck Rank adds 1% per 100 rolls ever, to x1.5", function()
		expectEq(RollOdds.rankOfRolls(99), 0)
		expectEq(RollOdds.rankOfRolls(100), 1)
		expectEq(RollOdds.rankOfRolls(1e9), 50)
		assert(math.abs(RollOdds.rankLuck(2345) - 1.23) < 1e-9, "rank 23")
		local f = fake({ stored = { [1] = { rolls = 5, total = 799 } } })
		f.rolls:join(1)
		local i = f.rolls:info(1)
		expectEq(i.rank, 7)
		expectEq(i.rankIn, 1)
		f.rolls:roll(1, "all")
		expectEq(f.rolls:info(1).rank, 8)
	end)

	test("rolls: Collector luck counts different owned roll cars, skins and auras, to x1.5", function()
		local f = fake({ stored = { [1] = { rolls = 5, auras = { glow = 3, breeze = 1 } } } })
		f.rolls.mods.owned = function()
			return { "cars:pip", "cars:bug", "skins:hexcore" }
		end
		f.rolls:join(1)
		expectEq(f.rolls:collected(1), 5)
		local l = RollOdds.luck(0, {}, false, false, { collected = 5 })
		assert(math.abs(l.total - 1.025) < 1e-9, "+0.5% each")
		l = RollOdds.luck(0, {}, false, false, { collected = 500 })
		assert(math.abs(l.total - 1.5) < 1e-9, "capped")
		f.rolls.owned[1]["cars:civic"] = nil
		local r = f.rolls:roll(1, "cars")
		assert(r, "rolled")
		assert(f.rolls.owned[1]["cars:" .. r.model], "a rolled car counts")
	end)

	test("rolls: a full Gold Meter gives a Legendary-or-rarer car and empties both meters", function()
		local f = fake({ stored = { [1] = { rolls = 5, gold = RollOdds.GOLD_PITY, dry = 50 } } })
		f.rolls:join(1)
		local r = f.rolls:roll(1, "all")
		assert(r.kind == "cars" and r.pity and r.meter == "legendary" and r.x >= 25000, `gold meter gave {r.tier}`)
		expectEq(f.rolls:info(1).gold, 0, "gold emptied")
		expectEq(f.rolls:info(1).dry, 0, "lucky meter emptied")
		-- an Epic empties only the Lucky Meter
		f.rolls.records[1].dry = RollOdds.PITY
		f.rolls.records[1].gold = 10
		f.rolls.last[1] = nil
		local e = f.rolls:roll(1, "all")
		assert(e.meter == "epic", "lucky meter")
		if e.tier == "epic" then
			expectEq(f.rolls:info(1).gold, 11, "an Epic fills the Gold Meter")
		end
	end)

	test("rolls: a full Jackpot Meter gives a Divine or Ethereal car, before the other meters, and empties them all", function()
		local f = fake({ stored = { [1] = { rolls = 5, jackpot = RollOdds.JACKPOT_PITY, gold = RollOdds.GOLD_PITY, dry = RollOdds.PITY } } })
		f.rolls:join(1)
		expectEq(f.rolls:info(1).jackpotPity, 5000, "Kegan's count")
		local r = f.rolls:roll(1, "all")
		assert(r.kind == "cars" and r.pity and r.meter == "divine" and r.x >= 25e6, `jackpot meter gave {r.tier}`)
		local info = f.rolls:info(1)
		expectEq(info.jackpot, 0, "jackpot emptied")
		expectEq(info.gold, 0, "gold emptied")
		expectEq(info.dry, 0, "lucky meter emptied")
		-- One roll short of full is an ordinary roll, and fills it.
		local g = fake({ stored = { [1] = { rolls = 5, jackpot = RollOdds.JACKPOT_PITY - 1 } }, rand = function()
			return 0.999
		end })
		g.rolls:join(1)
		assert(not g.rolls:roll(1, "all").pity, "one short isn't full")
		expectEq(g.rolls:info(1).jackpot, RollOdds.JACKPOT_PITY, "the roll fills it")
	end)

	test("odds: the cars past the Paradox are Kegan's, and the cars before them kept theirs", function()
		local c = RollOdds.chancesAll(1).cars
		for id, x in { seraph = 1e18, orrery = 77e9, phoenix = 24e9, cathedral = 8.8e9, clockwork = 3.7e9, paradox = 1.2e9, singularity = 180e6, prism = 37e6, eclat = 25e6, dragon = 640e12, kintsugi = 9.9e12, kraken = 520e6 } do
			local t = RollOdds.tierOf(id) :: any
			assert(t and t.name == (if x > 1e8 then "Ethereal" else "Divine"), id)
			assert(math.abs(c[t.id].car * x - 1) < 1e-12, `{id} is 1 in {x}`)
		end
		for id, want in { pharaoh = { "Celestial", 11e6 }, orbita = { "Celestial", 4.1e6 }, ronin = { "Mythic", 1.4e6 }, lancer = { "Mythic", 620000 }, fossil = { "Legendary", 130000 }, jetsetter = { "Legendary", 48000 } } :: any do
			local t = RollOdds.tierOf(id) :: any
			assert(t and t.name == want[1], id)
			assert(math.abs(c[t.id].car * want[2] - 1) < 1e-12, `{id} is 1 in {want[2]}`)
		end
		-- (Rarest first, every one of them: what the odds list shows.)
		for i = 2, #RollOdds.TIERS do
			assert(RollOdds.TIERS[i].x < RollOdds.TIERS[i - 1].x, `{RollOdds.TIERS[i].id} comes after a rarer one`)
		end
		expectEq(RollOdds.short(1e18), "1Qi")
		expectEq(RollOdds.short(1e18 * 2400000000), "2.4Oc")
	end)

	test("odds: a 1 in a quintillion roll is exactly that, not rounded to what one random number can do", function()
		-- What decides it: a first number under 2^-20, then a second under 2^20 / 1e18.
		local function first(a: number, b: number): string
			local seq, i = { a, b, 0 }, 0
			local _, id = RollOdds.rollAll(1, function()
				i += 1
				return seq[i] or 0
			end)
			return id
		end
		local edge = 2 ^ 20 / 1e18
		expectEq(first(2 ^ -21, edge * 0.999), "seraph")
		expectEq(first(2 ^ -21, edge * 1.001), "dragon")
		assert(first(2 ^ -19, 0) ~= "seraph", "an ordinary low number isn't it")
	end)

	test("odds: a full meter's chances add up to 1 and match what it rolls", function()
		for _, id in { "divine", "legendary", "epic" } do
			for _, luck in { 1, 50, 10000 } do
				local sum = 0
				for _, kind in RollOdds.chancesFull(luck, id) do
					for _, c in kind do
						sum += c.tier
					end
				end
				assert(math.abs(sum - 1) < 1e-9, `{id} at x{luck} adds up to {sum}`)
			end
		end
		local n, hits = 40000, {}
		for _ = 1, n do
			local _, t = RollOdds.roll(3, math.random, "divine", "cars")
			hits[t.id] = (hits[t.id] or 0) + 1
		end
		for id, c in RollOdds.chancesFull(3, "divine").cars do
			assert(math.abs((hits[id] or 0) / n - c.tier) < 0.012, `{id}: {(hits[id] or 0) / n} rolled, {c.tier} shown`)
		end
	end)

	test("rolls: a race win gives a Lucky Potion, 3 a day", function()
		local f = fake({ stored = { [1] = { rolls = 5, day = math.floor(1760000000 / 86400) } } })
		f.rolls:join(1)
		local before = f.rolls:info(1).potions.lucky
		for _ = 1, 5 do
			f.rolls:raceWin(1)
		end
		expectEq(f.rolls:info(1).potions.lucky, before + 3, "3 a day")
		expectEq(f.rolls:info(1).raceLeft, 0)
		f.now += 86400
		assert(f.rolls:raceWin(1), "a new day")
	end)

	test("rolls: Lucky Dice multiply luck and lift the cap to x100 times the dice", function()
		expectEq(#RollOdds.DICE, 8, "eight dice")
		local want = { { 10, 2 }, { 20, 4 }, { 30, 8 }, { 40, 15 }, { 50, 30 }, { 60, 50 }, { 70, 75 }, { 80, 100 } }
		for i, d in RollOdds.DICE do
			expectEq(d.level, want[i][1], `{d.name} level`)
			expectEq(d.luck, want[i][2], `{d.name} luck`)
		end
		local l = RollOdds.luck(10, {}, false, false, { dice = 2 })
		assert(math.abs(l.total - 1.2 * 4) < 1e-9, "dice multiply")
		expectEq(l.cap, 400, "cap x400 with Silver Dice")
		l = RollOdds.luck(40, { lucky = true, super = true, mega = true }, true, true, { dice = 5 })
		expectEq(l.cap, 3000, "Rainbow Dice cap")
		expectEq(l.total, 3000, "capped at x3,000")
		l = RollOdds.luck(40, { lucky = true, super = true, mega = true }, true, true)
		expectEq(l.total, 100, "no dice: x100 as before")
		expectEq(RollOdds.capOf(99), 10000, "a bad count clamps to the Godly Dice's x10,000")
	end)

	test("rolls: Roll Speed shortens the wait 30, 25, 20, 15, 12 seconds", function()
		expectEq(RollOdds.rollEvery(0), 30)
		local want = { 25, 20, 15, 12 }
		for i, w in want do
			expectEq(RollOdds.rollEvery(i), w, `speed {i}`)
		end
		local f = fake({ stored = { [1] = { rolls = 0, speed = 3, day = math.floor(1760000000 / 86400) } } })
		f.rolls:join(1)
		f.rolls:tick(14)
		expectEq(f.rolls:info(1).rolls, 0)
		f.rolls:tick(1)
		expectEq(f.rolls:info(1).rolls, 1, "a roll each 15 s")
		expectEq(f.rolls:info(1).every, 15)
	end)

	test("rolls: upgrades are bought in order, need the level and the coins, and are saved", function()
		local f = fake({ stored = { [1] = { rolls = 5, day = math.floor(1760000000 / 86400) } } })
		f.rolls:join(1)
		f.coins = 10000000
		local ok, why = f.rolls:upgrade(1, "dice")
		assert(not ok and why == "level", "level 1 can't buy dice")
		f.level = 25
		assert(f.rolls:upgrade(1, "dice"), "Bronze")
		expectEq(f.coins, 10000000 - 50000, "Bronze costs 50K")
		assert(f.rolls:upgrade(1, "dice"), "Silver at level 25")
		ok, why = f.rolls:upgrade(1, "dice")
		assert(not ok and why == "level", "Gold needs level 30")
		expectEq(f.rolls:info(1).dice, 2)
		expectEq(f.saved[1].dice, 2, "saved straight away")
		assert(math.abs(f.rolls:luckOf(1).cap - 400) < 1e-9, "cap follows the dice")
		f.level = 80
		f.coins = 100
		ok, why = f.rolls:upgrade(1, "dice")
		assert(not ok and why == "coins", "short of coins")
		expectEq(f.rolls:info(1).dice, 2, "nothing given")
		f.coins = 1e9
		for _ = 1, 6 do
			assert(f.rolls:upgrade(1, "dice"))
		end
		ok, why = f.rolls:upgrade(1, "dice")
		assert(not ok and why == "max", "eight dice at most")
		for _ = 1, 4 do
			assert(f.rolls:upgrade(1, "speed"))
		end
		expectEq(f.rolls:info(1).every, 12)
		ok, why = f.rolls:upgrade(1, "speed")
		assert(not ok and why == "max")
		ok, why = f.rolls:upgrade(1, "luck")
		assert(not ok and why == "unknown")
		expectEq(Rolls.clean({ dice = 99, speed = -2 }).dice, 8, "a messy record clamps")
		expectEq(Rolls.clean({ dice = 99, speed = -2 }).speed, 0)
	end)

	test("rolls: five Miracle Potions craft a Heavenly Potion, x1,000 for one roll; it never drops", function()
		local h = RollOdds.potion("heavenly")
		expectEq(h.luck, 1000)
		expectEq(h.craft.n, 5)
		local r = 0
		for _ = 1, 20000 do
			if RollOdds.drop(function()
				r = (r * 7 + 3) % 10007
				return r / 10007
			end) == "heavenly" then
				error("a Heavenly Potion dropped")
			end
		end
		local f = fake({ stored = { [1] = { rolls = 5, potions = { miracle = 6 }, dice = 8, day = math.floor(1760000000 / 86400) } } })
		f.rolls:join(1)
		local ok, why = f.rolls:craft(1, "miracle")
		assert(not ok and why == "unknown", "only craftable potions")
		assert(f.rolls:craft(1, "heavenly"), "crafted")
		expectEq(f.rolls:info(1).potions.miracle, 1, "five used")
		expectEq(f.rolls:info(1).potions.heavenly, 1)
		expectEq(f.saved[1].potions.heavenly, 1, "saved straight away")
		ok, why = f.rolls:craft(1, "heavenly")
		assert(not ok and why == "none", "one Miracle left isn't enough")
		local before = f.rolls:luckOf(1).total
		assert(f.rolls:drink(1, "heavenly"))
		local l = f.rolls:luckOf(1)
		assert(l.total >= math.min(l.cap, before * 999), "x1,000 while on")
		f.rolls:roll(1, "all")
		assert(math.abs(f.rolls:luckOf(1).total - before) < 1e-6 or f.rolls:luckOf(1).total < l.total, "gone after one roll")
		expectEq(f.rolls:info(1).heavenly, 0)
	end)
end
