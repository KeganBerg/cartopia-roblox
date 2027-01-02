--!nocheck
-- Tests for Town Ranks (shared/TownRanks, Kegan 2027-01-02): his numbers, what each rank asks for,
-- the claim through the real server town, the shops' boosted pay, and the free land.

local Towns = require("../src/server/Towns")
local Js = require("../src/shared/Game/__js")
local TownRanks = require("../src/shared/TownRanks")

return function(test)
	local now = 1766491200000
	Js.setClock(function()
		return now
	end)
	local data = require("../src/shared/Game/data")
	local store = require("../src/shared/Game/store")

	-- The first n kinds of shop, and homes, as a town's buildings.
	local function built(kinds: number, homes: number, upgraded: number, at: number): { any }
		local list = {}
		for _, d in data.BUILDINGS do
			if #list < kinds and TownRanks.isShop(d) and not d.event then
				table.insert(list, { uid = `s{#list}`, def = d.id, x = 0, z = 0, level = if #list < upgraded then at else 1 })
			end
		end
		for i = 1, homes do
			table.insert(list, { uid = `h{i}`, def = "house", x = 0, z = 0, level = 1 })
		end
		return list
	end
	local function townFor(rank: number): any
		local r = TownRanks.LIST[rank]
		return { level = r.level, stats = {}, buildings = built(r.kinds, r.homes, r.upgraded, r.at) }
	end
	local function opened(patch: any): any
		local towns = Towns.new(store, function()
			return now
		end)
		towns:open(1, nil)
		towns:_with(1, function(s)
			patch.tutorial = 99
			patch.stats = s.stats
			store.useGame.setState(patch)
		end)
		return towns
	end

	test("townranks: Kegan's numbers", function()
		local want = {
			{ "Village", 3, 4, 2, 0, 0, 0.1, 50 },
			{ "Small Town", 5, 7, 4, 1, 3, 0.2, 75 },
			{ "Town", 8, 10, 6, 3, 4, 0.35, 100 },
			{ "Big Town", 12, 14, 8, 5, 5, 0.55, 150 },
			{ "City", 15, 17, 10, 5, 6, 0.8, 250 },
			{ "Grand City", 20, 21, 12, 7, 7, 1.1, 400 },
			{ "Metropolis", 28, 26, 14, 5, 10, 1.5, 600 },
		}
		assert(TownRanks.TOP == #want, "seven ranks after Roadside")
		for i, w in want do
			local r = TownRanks.LIST[i]
			local got = { r.name, r.level, r.kinds, r.homes, r.upgraded, r.at, r.pay, r.gems }
			for k, v in w do
				assert(got[k] == v, `{w[1]} #{k}: {got[k]}, want {v}`)
			end
		end
		assert(TownRanks.payText(6) == "+110%" and TownRanks.name(0) == "Roadside", "words")
	end)

	test("townranks: every rank's shops can be built by its level", function()
		TownRanks.apply(data, store)
		for _, r in TownRanks.LIST do
			local n = 0
			for _, d in data.BUILDINGS do
				if TownRanks.isShop(d) and not d.event and not d.bucks and not d.nightOnly and d.unlockLevel <= r.level then
					n += 1
				end
			end
			assert(n >= r.kinds, `{r.name} asks for {r.kinds} kinds, {n} are for sale for coins by level {r.level}`)
		end
		TownRanks._undo()
	end)

	test("townranks: needs count kinds once, homes apart, and ranks come in turn", function()
		TownRanks.apply(data, store)
		local list = built(2, 1, 0, 0)
		for i = 1, 9 do
			table.insert(list, { uid = `x{i}`, def = list[1].def, level = 1 })
		end
		local c = TownRanks.count({ buildings = list })
		assert(c.kinds == 2 and c.homes == 1 and #c.levels == 11, `{c.kinds} kinds, {c.homes} homes, {#c.levels} shops`)
		for i, r in TownRanks.LIST do
			local s = townFor(i)
			assert(TownRanks.met(s, i), `{r.name}: met with exactly what it asks for`)
			s.level -= 1
			assert(not TownRanks.met(s, i), `{r.name}: not a level early`)
			local short = townFor(i)
			table.remove(short.buildings)
			assert(not TownRanks.met(short, i), `{r.name}: not a home short`)
		end
		assert(TownRanks.ready(townFor(3)) == 3, "a town from before ranks gets all it has earned")
		assert(TownRanks.ready({ level = 99, stats = { townRank = 7 }, buildings = {} }) == 7, "nothing past the top; never goes down")
		assert(TownRanks.progress({ level = 99, stats = { townRank = 7 }, buildings = {} }) == 1, "full at the top")
		TownRanks._undo()
	end)

	test("townranks: the claim pays once, through the server's own check", function()
		TownRanks.apply(data, store)
		assert(Towns.check("claimTownRank", {}, 0), "an allowed action")
		assert(not Towns.check("claimTownRank", { 7 }, 1), "it can't name a rank")
		local t = townFor(3)
		local towns = opened({ level = t.level, buildings = t.buildings, bucks = 10 })
		local got = towns:run(1, "claimTownRank")
		assert(got and got.from == 0 and got.to == 3, "from Roadside to Town")
		assert(towns.states[1].bucks == 10 + 50 + 75 + 100, `gems for all three, got {towns.states[1].bucks}`)
		assert(towns:run(1, "claimTownRank") == nil and towns.states[1].bucks == 235, "nothing the second time")
		-- Kept in the save, and back after loading it, even with the shops gone.
		local save = towns:save(1)
		save.buildings = {}
		local again = Towns.new(store, function()
			return now
		end)
		again:open(2, save)
		assert(TownRanks.rank(again.states[2]) == 3, "the rank is saved with the town")
		TownRanks._undo()
	end)

	test("townranks: shops pay the rank's boost, only in that player's town", function()
		TownRanks.apply(data, store)
		local d = data.buildingDef("pizza")
		local plain = data.upgradePayout(d, 1)
		local towns = opened({ level = 12, buildings = {} })
		towns:open(2, nil)
		towns:_with(1, function(s)
			local stats = table.clone(s.stats)
			stats.townRank = 4
			store.useGame.setState({ stats = stats })
		end)
		local function pays(id: number): number
			return towns:_with(id, function()
				return data.driverPayout(d, 1)
			end)
		end
		assert(pays(1) == math.floor(plain * 1.55 + 0.5), `+55% at Big Town, got {pays(1)} on {plain}`)
		assert(pays(2) == plain, "a neighbour's Roadside town pays as before")
		TownRanks._undo()
		assert(data.driverPayout(d, 1) == plain, "web numbers back")
	end)

	test("townranks: a free plot costs nothing and doesn't raise the next price", function()
		TownRanks.apply(data, store)
		local towns = opened({ coins = 20000, level = 5 })
		local function price(): number
			return towns:_with(1, function(s)
				return data.plotPrice(#s.land - #data.START_LAND)
			end)
		end
		local function buy()
			local p = store.buyablePlots(towns.states[1].land)[1]
			towns:run(1, "buyPlot", p[1], p[2])
		end
		assert(price() == 5000, "the web's first plot")
		towns:_with(1, function(s)
			local stats = table.clone(s.stats)
			stats.townRank = 2
			store.useGame.setState({ stats = stats })
		end)
		assert(price() == 0 and TownRanks.freeLand(towns.states[1]) == 2, "two free plots")
		towns:run(1, "buyPlot", 50, 50)
		assert(TownRanks.freeLand(towns.states[1]) == 2, "a plot that can't be bought uses nothing")
		buy()
		buy()
		assert(towns.states[1].coins == 20000 and #towns.states[1].land == #data.START_LAND + 2, "both placed for free")
		assert(price() == 5000, `the next is still the first price, got {price()}`)
		buy()
		assert(towns.states[1].coins == 15000 and price() == 7500, `then it goes up as ever, got {price()}`)
		TownRanks._undo()
	end)

	test("townranks: City gives its car once, and a City from before it gets it too", function()
		TownRanks.apply(data, store)
		assert(data.carDef("marshal") and TownRanks.LIST[5].car == "marshal", "City's car is the Grand Marshal")
		local function marshals(s: any): number
			local n = 0
			for _, c in s.cars do
				n += if c.model == "marshal" then 1 else 0
			end
			return n
		end
		local t = townFor(5)
		local towns = opened({ level = t.level, buildings = t.buildings, bucks = 0 })
		local before = #towns.states[1].cars
		local got = towns:run(1, "claimTownRank")
		assert(got and got.to == 5 and marshals(towns.states[1]) == 1 and #towns.states[1].cars == before + 1, "given with the rank")
		-- Traded away: it doesn't come back, here or after loading.
		towns:_with(1, function()
			store.useGame.setState({ cars = {} })
		end)
		assert(towns:run(1, "claimTownRank") == nil, "not a second time")
		local again = Towns.new(store, function()
			return now
		end)
		again:open(2, towns:save(1))
		assert(again:run(2, "claimTownRank") == nil and marshals(again.states[2]) == 0, "nor after loading")
		-- A Grand City from before the car was made.
		local old = opened({ level = 20, buildings = {}, bucks = 7 })
		old:_with(1, function(s)
			local stats = table.clone(s.stats)
			stats.townRank = 6
			store.useGame.setState({ stats = stats })
		end)
		assert(TownRanks.waiting(old.states[1]), "it's waiting")
		got = old:run(1, "claimTownRank")
		assert(got and got.from == 6 and got.to == 6 and marshals(old.states[1]) == 1, "only the car")
		assert(old.states[1].bucks == 7 and TownRanks.rank(old.states[1]) == 6, "no gems again, same rank")
		assert(old:run(1, "claimTownRank") == nil, "once")
		-- Below City: nothing owed.
		assert(not TownRanks.waiting({ level = 1, stats = { townRank = 4 }, buildings = {} }), "not at Big Town")
		TownRanks._undo()
	end)
end
