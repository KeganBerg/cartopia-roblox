--!nocheck
-- Fishing (shared/Fishing, server/Fishing): Kegan's approved odds, pay, rods and milestones (2026-12-24),
-- the deck's marks on the bridge, and the server's whole cast, bite, hook and reel, with the
-- tricks a cheating screen could try.

local Rules = require("../src/shared/Fishing")
local Server = require("../src/server/Fishing")
local Landscape = require("../src/shared/Landscape")

local function V(x, y, z)
	return { X = x, Y = y, Z = z }
end

local function close(a, b, eps)
	return math.abs(a - b) <= (eps or 1e-6)
end

-- A server with a clock, dice and a store in memory; feet at the first lake mark, on foot.
local function make(opts)
	opts = opts or {}
	local t = { now = 1000, dice = {}, store = {}, paid = {}, titles = {}, book = {}, night = opts.night == true, potion = 1, ready = true, failStore = false }
	local spot = Rules.spot("lake")
	local mk = spot.marks[1]
	t.feet = V(mk.x, mk.y, mk.z)
	t.seated = false
	t.server = Server.new({
		now = function()
			return t.now
		end,
		random = function()
			if #t.dice > 0 then
				return table.remove(t.dice, 1)
			end
			return 0.5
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
		feet = function()
			return t.feet, t.seated
		end,
		night = function()
			return t.night
		end,
		potion = function()
			return t.potion
		end,
		pay = function(_, coins, xp, gems)
			table.insert(t.paid, { coins = coins, xp = xp, gems = gems })
			return true
		end,
		spend = function(_, coins)
			if (t.coins or 0) < coins then
				return false
			end
			t.coins -= coins
			t.spent = (t.spent or 0) + coins
			return true
		end,
		boost = opts.boost and function(_, kind)
			return opts.boost[kind] or 1
		end or nil,
		title = function(_, title)
			table.insert(t.titles, title)
		end,
		book = function(_, key)
			table.insert(t.book, key)
		end,
		week = function()
			return t.week or "2026-12-21"
		end,
		name = function(id)
			return `P{id}`
		end,
		aura = function(_, id)
			t.auras = t.auras or {}
			table.insert(t.auras, id)
			return true
		end,
		hasAura = function(_, id)
			return t.auras ~= nil and table.find(t.auras, id) ~= nil
		end,
		car = function(_, id)
			-- (Like the real one: false while the game has no such car; owned stays owned.)
			t.carCalls = (t.carCalls or 0) + 1
			if t.noCar then
				return false
			end
			t.cars = t.cars or {}
			if not table.find(t.cars, id) then
				table.insert(t.cars, id)
			end
			return true
		end,
		quest = function(id, rarity)
			t.quests = t.quests or {}
			table.insert(t.quests, rarity)
		end,
	})
	return t
end

local function atPete(t)
	t.feet = V(Rules.PETE.x, Rules.PETE.y, Rules.PETE.z)
end
local function atMark(t, i)
	local mk = Rules.spot("lake").marks[i or 1]
	t.feet = V(mk.x, mk.y, mk.z)
end

-- Rod, start, cast, wait, hook (dice: the wait, then the three roll numbers), reel the shortest
-- allowed time, land.
local function catchOne(t, dice, power)
	t.now += 1
	local ok = t.server:start(1, "lake", 1)
	assert(ok or t.server:session(1), "started")
	t.now += 1
	for _, d in dice do
		table.insert(t.dice, d)
	end
	local c = t.server:cast(1, power or 0.5)
	assert(c, "cast")
	t.now += c.wait + 0.3
	local h, why = t.server:hook(1)
	assert(h, `hooked ({why})`)
	t.now += Rules.reelMin(h.rarity) + 0.1
	local got, why2 = t.server:land(1, true)
	return got, why2, h
end

return function(test)
	test("fishing: Kegan's odds add up, Mythic only at night, luck lifts Rare and up only", function()
		local want = { junk = 10, common = 45, uncommon = 25, rare = 13, epic = 5, legendary = 1.8, mythic = 0.2 }
		for _, r in Rules.RARITIES do
			assert(r.odds == want[r.id], `{r.id} odds`)
		end
		for _, night in { true, false } do
			local o = Rules.odds(1, night)
			local sum = 0
			for _, v in o do
				sum += v
			end
			assert(close(sum, 100, 1e-9), `odds sum {sum}`)
			assert((o.mythic > 0) == night, "mythic at night only")
		end
		local base, lucky = Rules.odds(1, true), Rules.odds(2, true)
		assert(close(lucky.rare, base.rare * 2) and close(lucky.mythic, base.mythic * 2), "luck doubles the rare tiers")
		assert(lucky.common < base.common and close(lucky.common / lucky.junk, base.common / base.junk), "the rest share what's left")
		assert(Rules.luck("golden", true, 25) == Rules.MAX_LUCK, "capped")
		assert(close(Rules.luck("starter", true, 1), 1.1), "a Perfect Cast is +10%")
	end)

	test("fishing: Kegan's pay, rods, spot bonuses and milestones", function()
		local pay = { junk = { 10, 0, 0 }, common = { 40, 5, 0 }, uncommon = { 100, 10, 0 }, rare = { 250, 20, 0 }, epic = { 800, 40, 2 }, legendary = { 3000, 100, 10 }, mythic = { 15000, 250, 50 } }
		for _, r in Rules.RARITIES do
			local w = pay[r.id]
			assert(r.coins == w[1] and r.xp == w[2] and r.gems == w[3], `{r.id} pay`)
		end
		assert(Rules.spot("lake").bonus == 1 and Rules.spot("snapper").bonus == 1.25 and Rules.spot("frostfall").bonus == 1.5, "spot bonuses")
		local rods = { starter = { 0, 1 }, carbon = { 25000, 1.25 }, pro = { 120000, 1.5 }, golden = { 500000, 2 } }
		for _, r in Rules.RODS do
			assert(rods[r.id] and r.price == rods[r.id][1] and r.luck == rods[r.id][2], `rod {r.id}`)
		end
		for _, m in Rules.MILESTONES do
			if m.spot then
				assert(m.coins == 15000 and m.gems == 25, `{m.key} prize`)
			end
		end
		local hooked = Rules.MILESTONES[5]
		assert(hooked.key == "hooked" and hooked.at == 100 and hooked.gems == 50 and hooked.title == "Hooked", "100 fish")
		assert(Rules.pay("mahimahi", "snapper").coins == math.floor(800 * 1.25 + 0.5) or Rules.fish("mahimahi").rarity ~= "epic", "Snapper Bay x1.25")
	end)

	test("fishing: 24 fish, six a spot, one of each rarity, every look drawable", function()
		assert(#Rules.FISH == 24, "24 fish")
		local seen = {}
		for _, spot in Rules.SPOTS do
			local list = Rules.fishAt(spot.id)
			assert(#list == 6, `{spot.id} has {#list}`)
			local tiers = {}
			for _, f in list do
				assert(not seen[f.id], `{f.id} twice`)
				seen[f.id] = true
				tiers[f.rarity] = true
				assert(f.kg[1] > 0 and f.kg[2] > f.kg[1], `{f.id} weights`)
				assert(f.look and f.look.kind and f.look.len, `{f.id} look`)
			end
			for _, r in { "common", "uncommon", "rare", "epic", "legendary", "mythic" } do
				assert(tiers[r], `{spot.id} has no {r}`)
			end
		end
		-- Every roll lands on a real fish at that spot, at a weight in its range.
		for i = 0, 40 do
			local c = Rules.roll("lake", 1, true, i / 40.001, 0.3, 0.7)
			local f = Rules.fish(c.fish)
			assert(f and (f.spot == "lake" or f.rarity == "junk"), `roll {i}: {c.fish}`)
			assert(c.kg >= f.kg[1] - 0.01 and c.kg <= f.kg[2] + 0.01, "weight in range")
		end
	end)

	test("fishing: the deck sits in the lake by the bridge, marks on it facing the water", function()
		local D = Rules.DECK
		local B = Landscape.BRIDGE
		assert(D.z - D.len / 2 > B.z0 + 50 and D.z + D.len / 2 < B.z1 - 50, "on the bridge, over the lake")
		assert(close(D.x, B.x - (Landscape.ROAD_HALF + 4.5)), "its back edge is the west rail")
		local L = Landscape.LAKE
		for i, mk in Rules.spot("lake").marks do
			assert(mk.x < D.x and mk.x > D.x - D.out and math.abs(mk.z - D.z) < D.len / 2 - 1, `mark {i} on the deck`)
			-- The bobber lands on the lake, clear of the deck, and inside the lake's oval.
			for _, p in { 0, 1 } do
				local x, y, z = Rules.landing("lake", mk, p, false)
				assert(x < D.x - D.out - 2 and y == Landscape.WATER, `mark {i} lands off the deck`)
				local dx, dz = (x - L.x) / L.a, (z - L.z) / L.b
				assert(dx * dx + dz * dz < 0.9, `mark {i} lands on the lake`)
			end
			local hx = Rules.landing("lake", mk, 0.5, true)
			assert(close(hx, mk.x - Rules.HOLE_OUT), "winter: the hole under the mark")
		end
		-- Old Pete stands on the deck by the opening.
		local P = Rules.PETE
		assert(P.x < D.x and P.x > D.x - D.out and math.abs(P.z - D.z) < D.len / 2, "Old Pete on the deck")
		-- Clear of the bridge's cables (feet 40..175 studs either side of each tower).
		local mid = (B.z0 + B.z1) / 2
		for _, tz in { mid - 230, mid + 230 } do
			for _, dir in { -1, 1 } do
				for k = 1, 3 do
					local fz = tz + dir * (40 + k * 45)
					assert(math.abs(fz - D.z) > D.len / 2 + 2, `cable foot at {fz} on the deck`)
				end
			end
		end
	end)

	test("fishing: Old Pete's rod once, only close by; no rod, no fishing", function()
		local t = make()
		atMark(t)
		local ok, why = t.server:start(1, "lake", 1)
		assert(not ok and why == "no rod", "no rod yet")
		t.now += 1
		ok, why = t.server:rod(1)
		assert(not ok and why == "far", "Pete's far away")
		atPete(t)
		t.now += 1
		assert(t.server:rod(1), "the free rod")
		assert(t.store.u_1.rods.starter, "saved")
		t.now += 1
		assert(t.server:rod(1), "asking again is fine")
	end)

	test("fishing: a whole catch pays once, saves, marks the book page", function()
		local t = make()
		atPete(t)
		t.server:rod(1)
		atMark(t)
		-- Wait die 0.5; roll: 0.3 (Common by day), fish die, weight die.
		local got, why = catchOne(t, { 0.5, 0.3, 0.1, 0.5 })
		assert(got, `landed ({why})`)
		assert(got.rarity == "common" and got.first, "a first Common")
		assert(#t.paid == 1 and t.paid[1].coins == 40 and t.paid[1].xp == 5, "paid 40 coins and 5 XP")
		assert(t.book[1] == Rules.flag(got.fish), "its page")
		assert(t.store.u_1.n[got.fish] == 1 and t.store.u_1.total == 1, "saved")
		-- Landing again pays nothing.
		local again = t.server:land(1, true)
		assert(again == nil and #t.paid == 1, "no second pay")
	end)

	test("fishing: Old Pete sells rods for their price; owned rods are equipped, never bought twice", function()
		local t = make()
		t.coins = 30000
		atPete(t)
		t.server:rod(1)
		t.now += 1
		local got, why = t.server:buy(1, "pro")
		assert(not got and why == "coins" and t.coins == 30000, "can't afford the Pro Rod")
		t.now += 1
		got = t.server:buy(1, "carbon")
		assert(got == "carbon" and t.coins == 5000 and t.spent == 25000, "the Carbon Rod for 25,000")
		local rec = t.server:record(1)
		assert(rec.rods.carbon and rec.rod == "carbon", "owned and in hand")
		t.now += 1
		got, why = t.server:buy(1, "carbon")
		assert(not got and why == "have" and t.coins == 5000, "never twice")
		t.now += 1
		assert(t.server:equip(1, "starter") == "starter" and t.server:record(1).rod == "starter", "back to the Starter Rod")
		t.now += 1
		got, why = t.server:equip(1, "golden")
		assert(not got and why == "not yours", "can't equip a rod you don't own")
		t.now += 1
		got = t.server:buy(1, "nope")
		assert(not got, "no such rod")
		-- Away from Pete, no shop.
		t.coins = 1e6
		atMark(t)
		t.now += 1
		got, why = t.server:buy(1, "golden")
		assert(not got and why == "far", "only from Old Pete, or with the rod out at a mark")
		-- The RODS button: at a mark with the rod out, buying and swapping work; mid-cast they don't.
		t.now += 1
		assert(t.server:start(1, "lake", 1), "fishing")
		t.now += 1
		assert(t.server:buy(1, "golden") == "golden" and t.server:record(1).rod == "golden", "bought at the mark")
		t.now += 1
		assert(t.server:equip(1, "carbon") == "carbon", "swapped at the mark")
		t.now += 1
		t.server:cast(1, 0.5)
		t.now += 0.5
		got, why = t.server:equip(1, "golden")
		assert(not got and why == "fishing", "not mid-cast")
	end)

	test("fishing: the Biggest Catch board keeps each player's heaviest fish this week, junk left out", function()
		local t = make()
		local sv = t.server
		sv:bigCatch(1, "perch", 1.1)
		sv:bigCatch(2, "pike", 6.4)
		sv:bigCatch(1, "bluegill", 0.8) -- lighter: P1 keeps the perch
		sv:bigCatch(3, "boot", 9) -- junk never counts
		local rows = sv:biggest()
		assert(#rows == 2, `two rows, got {#rows}`)
		assert(rows[1].id == 2 and rows[1].fish == "pike" and rows[1].name == "P2", "heaviest first")
		assert(rows[2].id == 1 and rows[2].fish == "perch" and rows[2].kg == 1.1, "P1's heaviest kept")
		sv:bigCatch(1, "goldencarp", 7.5)
		assert(sv:biggest()[1].id == 1, "a heavier fish moves you up")
		for i = 10, 20 do
			sv:bigCatch(i, "perch", i / 10)
		end
		assert(#sv:biggest() == Rules.BOARD_TOP, "top five only")
		t.week = "2026-12-28"
		assert(#sv:biggest() == 0, "a new week starts empty")
		-- A real catch goes on the board and counts for the goals.
		local t2 = make()
		atPete(t2)
		t2.server:rod(1)
		atMark(t2)
		local got = catchOne(t2, { 0.5, 0.3, 0.1, 0.5 })
		assert(got and t2.quests and t2.quests[1] == got.rarity, "the catch counts for goals")
		if got.rarity ~= "junk" then
			assert(t2.server:biggest()[1].fish == got.fish, "and goes on the board")
		end
		assert(Rules.CATCH_BOARD and Rules.RARE_UP.rare and Rules.RARE_UP.mythic and not Rules.RARE_UP.uncommon, "rare or better")
	end)

	test("fishing: a 2x boost shows on the card (the server pays base, Boosts doubles it)", function()
		local t = make({ boost = { coins = 2, xp = 2 } })
		atPete(t)
		t.server:rod(1)
		atMark(t)
		local got = catchOne(t, { 0.5, 0.3, 0.1, 0.5 })
		assert(got and got.rarity == "common", "a Common")
		assert(t.paid[1].coins == 40 and t.paid[1].xp == 5, "pays the base (Boosts doubles visitorPrize)")
		assert(got.coins == 80 and got.xp == 10, `the card shows what landed ({got.coins}, {got.xp})`)
	end)

	test("fishing: hooking too soon or too late loses it; reeling too fast is refused", function()
		local t = make()
		atPete(t)
		t.server:rod(1)
		atMark(t)
		t.now += 1
		t.server:start(1, "lake", 1)
		t.now += 1
		table.insert(t.dice, 0.5)
		local c = t.server:cast(1, 0.5)
		t.now += 0.5
		local h, why = t.server:hook(1)
		assert(not h and why == "early", "too soon")
		t.now += 1
		table.insert(t.dice, 0.5)
		c = t.server:cast(1, 0.5)
		t.now += c.wait + Rules.HOOK_WINDOW + Rules.HOOK_SLACK + 0.2
		h, why = t.server:hook(1)
		assert(not h and why == "late", "too late")
		t.now += 1
		table.insert(t.dice, 0.5)
		c = t.server:cast(1, 0.5)
		t.now += c.wait
		h = t.server:hook(1)
		assert(h, "in time")
		t.now += 0.2
		local got, why2 = t.server:land(1, true)
		assert(not got and why2 == "lost" and #t.paid == 0, "landed impossibly fast")
		-- A lost fight pays nothing either.
		t.now += 1
		table.insert(t.dice, 0.5)
		c = t.server:cast(1, 0.5)
		t.now += c.wait
		t.server:hook(1)
		t.now += 10
		got = t.server:land(1, false)
		assert(not got and #t.paid == 0, "lost")
	end)

	test("fishing: walking off or getting in a car ends it; a mark too far can't start", function()
		local t = make()
		atPete(t)
		t.server:rod(1)
		t.now += 1
		local ok, why = t.server:start(1, "lake", 1)
		assert(not ok and why == "far", "Pete's spot is far from the mark")
		atMark(t, 2)
		t.now += 1
		ok, why = t.server:start(1, "lake", 1)
		assert(not ok and why == "far", "standing at another mark")
		atMark(t, 1)
		t.now += 1
		assert(t.server:start(1, "lake", 1), "at the mark")
		t.feet = V(t.feet.X, t.feet.Y, t.feet.Z + 20)
		t.now += 1
		local c = t.server:cast(1, 0.5)
		assert(not c and t.server:session(1) == nil, "walked off")
		atMark(t, 1)
		t.seated = true
		t.now += 1
		ok, why = t.server:start(1, "lake", 1)
		assert(not ok and why == "seated", "in a car")
		t.now += 1
		ok, why = t.server:start(1, "frostfall", 1)
		assert(not ok, "a Frostfall mark from the lake")
		-- Standing at the lake, a Seaport mark is too far away.
		t.seated = false
		t.now += 1
		ok, why = t.server:start(1, "seaport", 1)
		assert(not ok, "a Seaport mark from the lake")
	end)

	test("fishing: a Perfect Cast and a Lucky Potion lift the luck; Mythics only bite at night", function()
		-- Roll die 0.999: the very top of the table.
		local t = make({ night = false })
		atPete(t)
		t.server:rod(1)
		atMark(t)
		local _, _, h = catchOne(t, { 0.5, 0.9995, 0.5, 0.5 })
		assert(h.rarity ~= "mythic", "no Mythic by day")
		local n = make({ night = true })
		atPete(n)
		n.server:rod(1)
		atMark(n)
		local got = catchOne(n, { 0.5, 0.9995, 0.5, 0.5 })
		assert(got.rarity == "mythic" and got.gems == 50 and got.coins == 15000, "a Mythic at night")
		-- A Perfect Cast is decided by the power the server was sent.
		local p = make()
		atPete(p)
		p.server:rod(1)
		atMark(p)
		p.now += 1
		p.server:start(1, "lake", 1)
		p.now += 1
		table.insert(p.dice, 0.5)
		local c = p.server:cast(1, 0.86)
		assert(c.perfect, "perfect")
		p.now += 1
		table.insert(p.dice, 0.5)
		c = p.server:cast(1, 0.5)
		assert(not c.perfect, "not perfect")
	end)

	test("fishing: all six lake fish give Lake Angler, 15,000 coins and 25 gems once", function()
		local t = make({ night = true })
		atPete(t)
		t.server:rod(1)
		atMark(t)
		local odds = Rules.odds(1, true)
		-- A die for each tier's middle.
		local cum, dieFor = 0, {}
		for _, r in Rules.RARITIES do
			dieFor[r.id] = (cum + odds[r.id] / 2) / 100
			cum += odds[r.id]
		end
		local milestones = 0
		for _, f in Rules.fishAt("lake") do
			local got = catchOne(t, { 0.5, dieFor[f.rarity], 0.5, 0.5 })
			assert(got and got.fish == f.id, `caught {f.id}`)
			milestones += #got.milestones
		end
		assert(milestones == 1 and table.find(t.titles, "Lake Angler"), "Lake Angler once")
		local last = t.paid[#t.paid]
		local mythic = Rules.rarity("mythic")
		assert(last.coins == mythic.coins + 15000 and last.gems == mythic.gems + 25, "the milestone paid with the last fish")
		local again = catchOne(t, { 0.5, dieFor.common, 0.5, 0.5 })
		assert(#again.milestones == 0, "not twice")
	end)

	test("fishing: the 24th fish gives MASTER ANGLER, the Undertow aura (x1.5) and the Reel Rover, once", function()
		local RollOdds = require("../src/shared/RollOdds")
		local tier = RollOdds.tierOf("undertow", "auras")
		assert(tier and tier.luck == 1.5 and RollOdds.AURA_NAMES.undertow == "Undertow", "Undertow x1.5")
		local t = make({ night = true })
		local r = Rules.clean(nil)
		r.rods.starter = true
		for _, f in Rules.FISH do
			if f.id ~= "perch" then
				Rules.add(r, f.id, f.kg[1])
			end
		end
		for _, k in { "spot:seaport", "spot:snapper", "spot:frostfall" } do
			r.ms[k] = true
		end
		t.store["u_1"] = r
		atMark(t)
		local odds = Rules.odds(1, true)
		local got = catchOne(t, { 0.5, odds.junk / 100 + odds.common / 200, 0.0, 0.5 })
		assert(got and got.fish == "perch", `the perch ({got and got.fish})`)
		local keys = {}
		for _, w in got.milestones do
			keys[w.key] = w
		end
		assert(keys["spot:lake"] and keys.master and keys.master.aura == "undertow", "Lake Angler and Master Angler")
		assert(table.find(t.titles, "Master Angler") and t.auras and #t.auras == 1 and t.auras[1] == "undertow", "title and aura")
		assert(keys.master.car == "reelrover" and t.cars and #t.cars == 1 and t.cars[1] == "reelrover", "the Reel Rover")
		-- A record marked done whose aura went missing gets it on the next visit; one that has it doesn't.
		t.auras = {}
		t.server:catchup(1, function()
			return true
		end)
		assert(#t.auras == 1, "aura handed over again")
		t.server:catchup(1, function()
			return true
		end)
		assert(#t.auras == 1, "not twice")
		assert(#t.cars == 1, "one Reel Rover, however often catch-up runs")
		-- Before the car is in the game data, catch-up keeps trying on each visit.
		t.cars, t.noCar = {}, true
		t.server:catchup(1, function()
			return true
		end)
		assert(#t.cars == 0, "no car yet")
		t.noCar = false
		t.server:catchup(1, function()
			return true
		end)
		assert(#t.cars == 1 and t.cars[1] == "reelrover", "the car once it exists")
	end)

	test("fishing: Frostfall Pool's holes are on the ice cave's Frozen Lake, clear of its pedestals", function()
		local IceCave = require("../src/shared/IceCave")
		local spot = Rules.spot("frostfall")
		assert(spot.open and #spot.marks == 4, "four marks")
		local l, O = IceCave.ROOMS.lake, IceCave.ORIGIN
		local cx, cz = O.x + l.x, O.z + l.z
		for i, mk in spot.marks do
			local d = math.sqrt((mk.x - cx) ^ 2 + (mk.z - cz) ^ 2)
			assert(d < IceCave.LAKE_R - 6, `mark {i} on the ice`)
			assert(math.abs(mk.y - (O.y + 1.2)) < 0.01, `mark {i} on the ice's top`)
			local hx, hy, hz = Rules.landing("frostfall", mk, 1, false)
			local hd = math.sqrt((hx - cx) ^ 2 + (hz - cz) ^ 2)
			assert(hd < d and math.abs(math.sqrt((hx - mk.x) ^ 2 + (hz - mk.z) ^ 2) - Rules.HOLE_FROST) < 0.01, `hole {i} just ahead, toward the middle`)
			assert(math.abs(hy - mk.y) < 0.2, `hole {i}'s water at the ice's top`)
			for j, other in spot.marks do
				if j ~= i then
					assert(math.sqrt((mk.x - other.x) ^ 2 + (mk.z - other.z) ^ 2) > 6, `marks {i} and {j} apart`)
				end
			end
		end
		local S = Rules.FROSTFALL_SIGN
		local sd = math.sqrt((S.x - cx) ^ 2 + (S.z - cz) ^ 2)
		assert(sd > IceCave.LAKE_R + 1 and sd < math.min(l.rx, l.rz), "the sign on the shore, inside the room")
		assert(#Rules.fishAt("frostfall") == 6, "its six fish")
	end)

	test("fishing: the record survives encode/decode and junk", function()
		local r = Rules.clean(nil)
		r.rods.starter = true
		Rules.add(r, "perch", 0.42)
		Rules.add(r, "perch", 1.1)
		Rules.add(r, "boot", 1)
		r.ms["spot:lake"] = true
		local back = Rules.decode(Rules.encode(r))
		assert(back.n.perch == 2 and back.kg.perch == 110 and back.total == 3 and back.junk == 1, "counts")
		assert(back.rods.starter and back.ms["spot:lake"], "rod and milestone")
		local bad = Rules.clean({ n = { nope = 3, perch = -1 }, rods = { golden = "yes" }, rod = "golden" })
		assert(next(bad.n) == nil and next(bad.rods) == nil and bad.rod == "starter", "junk cleaned")
	end)

	test("fishing: Seaport Quay's marks stand on the west quay behind its rail, facing the basin", function()
		local Metro = require("../src/shared/Metro")
		local Harbour = require("../src/shared/Harbour")
		local sea = Rules.spot("seaport")
		assert(sea.open and #sea.marks == 4, "four marks")
		local hu, hv = Metro.harbourBlock()
		for i, m in sea.marks do
			local u, v = Metro.toCity(m.x, m.z)
			u, v = u - hu, v - hv
			assert(u < Harbour.BASIN.u0 - 3 and u > Harbour.BASIN.u0 - 5, `mark {i} on the quay by its edge ({u})`)
			assert(v > 18 + 2 and v < 54 - 2 and math.abs(v - 36) > 3, `mark {i} clear of the bollards ({v})`)
			assert(math.abs(m.y - (Metro.Y - 0.6 + Harbour.G)) < 1e-6, "on the quay's top")
			-- Its cast lands in the basin, on the water.
			local lx, ly, lz = Rules.landing("seaport", m, 0, false)
			local lu, lv = Metro.toCity(lx, lz)
			assert(Harbour.inBasin(lu - hu, lv - hv), `mark {i}'s cast lands in the basin`)
			assert(ly == sea.water and sea.water < m.y - 2, "on the water, under the quay")
		end
		-- Its six fish are in the Fish Book.
		local Book = require("../src/shared/ExplorerBook")
		local n = 0
		for _, p in Book.PAGES do
			if p.chapter == "fish" and Rules.fish(p.fish).spot == "seaport" then
				n += 1
			end
		end
		assert(n == 6, `{n} Seaport pages`)
	end)

	test("fishing: Snapper Bay's marks stand at the jetty's walk ends, casting into open sea", function()
		local Island = require("../src/shared/Island")
		local Spots = require("../src/shared/IslandSpots")
		local sb = Rules.spot("snapper")
		assert(sb.open and #sb.marks == 4 and sb.bonus == 1.25, "four marks, x1.25 coins")
		local F = Spots.frame("snapperbay")
		for i, m in sb.marks do
			local u, v = Spots.toLocal(F, m.x, m.z)
			assert(math.abs(math.abs(u) - 55.5) < 0.01 and (math.abs(v - 186) < 0.01 or math.abs(v - 226) < 0.01), `mark {i} at a walk's end`)
			assert(math.abs(m.y - 2.4) < 1e-6, "on the jetty's boards")
			for _, power in { 0, 0.5, 1 } do
				local lx, ly, lz = Rules.landing("snapper", m, power, false)
				assert(Island.sample(lx, lz).h < ly - 1, `mark {i}'s cast lands on water ({power})`)
				local lu = Spots.toLocal(F, lx, lz)
				assert(math.abs(lu) > 60, `mark {i} casts out past the walk's end`)
			end
		end
	end)

	test("fishing: players can find it (map pin, Warp spot on the bridge, banner, book page)", function()
		local Places = require("../src/shared/Places")
		local Book = require("../src/shared/ExplorerBook")
		local p = Places.get("fishing")
		assert(p and p.pin and p.warp, "a pin and a Warp row")
		local at = Places.at(p.x, p.z)
		assert(at and at.id == "fishing", "its pin is in it")
		local D = Rules.DECK
		for _, m in Rules.SPOTS[1].marks do
			assert(Places.inside("fishing", m.x, m.z), "every mark is in it")
		end
		local s = Places.spot("fishing")
		assert(s and not Places.inside("fishing", s.x, s.z), "the Warp spot is short of it")
		assert(Places.inside("fishing", s.x + s.dx * 80, s.z + s.dz * 80), "driving on reaches it")
		assert(math.abs(s.y - D.top) < 1e-6 and math.abs(s.x - Landscape.BRIDGE.x) < Landscape.ROAD_HALF, "on the bridge's road")
		local page = false
		for _, pg in Book.PAGES do
			if pg.id == "place:fishing" then
				page = true
			end
		end
		assert(page, "an Explorer's Book page")
	end)
end
