--!nocheck
-- Tests for the Roblox-only town fuel rebalance (shared/TownFuel, Kegan 2026-12-23): faster refills
-- at levels 5 and 10, the best Gas Station's +0.05/min a level, and the 30 + 3 per level tank, run by
-- the store's own tick inside a player's turn.

local Towns = require("../src/server/Towns")
local Js = require("../src/shared/Game/__js")
local TownFuel = require("../src/shared/TownFuel")

return function(test)
	local now = 1766491200000 -- 2025-12-23 12:00 UTC
	Js.setClock(function()
		return now
	end)
	local data = require("../src/shared/Game/data")
	local store = require("../src/shared/Game/store")
	local saved = { FUEL_RATE_STEPS = data.FUEL_RATE_STEPS, baseFuelCap = data.baseFuelCap, fuelRegenSeconds = data.fuelRegenSeconds }

	test("townfuel: Kegan's numbers", function()
		TownFuel.apply(data, store)
		assert(data.fuelPerMin(1) == 1 and data.fuelPerMin(4) == 1, "1 a minute to level 4")
		assert(data.fuelPerMin(5) == 1.25 and data.fuelPerMin(9) == 1.25, "1.25 from level 5")
		assert(data.fuelPerMin(10) == 1.5 and data.fuelPerMin(14) == 1.5, "1.5 from level 10")
		assert(data.fuelPerMin(15) == 2 and data.fuelPerMin(30) == 3, "2 at 15 and 3 at 30, as before")
		assert(data.baseFuelCap(1) == 33 and data.baseFuelCap(10) == 60, "tank 30 + 3 a level")
		assert(data.nextFuelStep(1).level == 5, "the next faster refill shown is level 5")
		assert(TownFuel.rateText(1.25) == "1.25" and TownFuel.rateText(1.3) == "1.3" and TownFuel.rateText(2) == "2", "rate text")
		TownFuel._undo(saved)
	end)

	test("townfuel: the store's tick refills at the town's own rate; only the best Gas Station counts", function()
		TownFuel.apply(data, store)
		local towns = Towns.new(store, function()
			return now
		end)
		towns:open(1, nil)
		local gas
		for _, b in towns:save(1).buildings do
			if b.def == "gas" then
				gas = b.uid
			end
		end
		towns:_with(1, function(s)
			local buildings = {}
			for _, b in s.buildings do
				table.insert(buildings, if b.uid == gas then table.clone(b) else b)
			end
			for _, b in buildings do
				if b.uid == gas then
					b.level = 3
				end
			end
			-- a second, level 1 station: doesn't add
			table.insert(buildings, { uid = "g2", def = "gas", x = 30, z = 30 })
			store.useGame.setState({ level = 5, fuel = 0, fuelUpdatedAt = now, tutorial = 99, buildings = buildings })
		end)
		local s = towns.states[1]
		assert(math.abs(TownFuel.perMin(s) - 1.4) < 1e-9, `1.25 + 3 x 0.05, got {TownFuel.perMin(s)}`)
		assert(store.fuelCap(s) == 30 + 15 + data.upgradeFuelCap(data.buildingDef("gas"), 3) + data.upgradeFuelCap(data.buildingDef("gas"), 1), "tank")
		now += 10 * 60 * 1000
		towns:tick(1)
		assert(towns.states[1].fuel == 14, `10 minutes at 1.4 a minute = 14 fuel, got {towns.states[1].fuel}`)
		TownFuel._undo(saved)
		assert(data.fuelPerMin(5) == 1 and data.baseFuelCap(1) == 17, "web numbers back")
	end)

	test("townfuel: a bigger town refills faster, three of a kind at most", function()
		assert(TownFuel.shopBonus(9) == 0 and TownFuel.shopsToGo(9) == 1 and TownFuel.shopsToGo(0) == 10, "nothing before 10 shops")
		assert(math.abs(TownFuel.shopBonus(30) - 0.5) < 1e-9 and TownFuel.shopsToGo(30) == 5, "30 shops: +0.5")
		assert(TownFuel.shopBonus(55) == 1 and TownFuel.shopBonus(200) == 1 and TownFuel.shopsToGo(55) == nil, "+1 at most, from 55")
		TownFuel.apply(data, store)
		local list = {}
		for k = 1, 60 do
			table.insert(list, { uid = `p{k}`, def = "pizza" })
			table.insert(list, { uid = `h{k}`, def = "house" })
		end
		assert(TownFuel.shops({ buildings = list }) == 3, "sixty pizza shops count as three, homes not at all")
		for _, id in { "donut", "burger", "coffee", "tacos", "diner", "tires", "motel" } do
			table.insert(list, { uid = id, def = id })
		end
		local s = { level = 20, buildings = list }
		assert(TownFuel.shops(s) == 10 and math.abs(TownFuel.perMin(s) - 2.1) < 1e-9, `ten shops at level 20: 2.1, got {TownFuel.perMin(s)}`)
		TownFuel._undo(saved)
	end)

	test("townfuel: a neighbour's full tank doesn't stop yours refilling", function()
		local towns = Towns.new(store, function()
			return now
		end)
		towns:open(1, nil)
		towns:open(2, nil)
		towns:_with(1, function()
			store.useGame.setState({ fuel = 0, fuelUpdatedAt = now, tutorial = 99 })
		end)
		towns:_with(2, function()
			store.useGame.setState({ fuel = 999, fuelUpdatedAt = now, tutorial = 99 })
		end)
		-- The server's clock: every town once a second, for five minutes.
		for _ = 1, 300 do
			now += 1000
			towns:tick(2)
			towns:tick(1)
		end
		local perMin = 60 / data.fuelRegenSeconds(towns.states[1].level)
		assert(towns.states[1].fuel == math.floor(5 * perMin + 1e-6), `five minutes' fuel beside a full tank, got {towns.states[1].fuel}`)
		-- Coming back after an hour away counts that hour, whoever else is on the server.
		local save = towns:save(1)
		towns:close(1)
		now += 3600 * 1000
		towns:tick(2)
		towns:open(1, save)
		assert(towns.states[1].fuel == store.fuelCap(towns.states[1]), `an hour away fills the tank, got {towns.states[1].fuel}`)
	end)

	test("townfuel: the driver tip shows once to each player, not once a server", function()
		local towns = Towns.new(store, function()
			return now
		end)
		for user = 1, 2 do
			towns:open(user, nil)
			towns:_with(user, function(s)
				store.useGame.setState({ tutorial = 99, coins = 10000, fuel = 30, level = 5 })
			end)
			local uid
			for _, b in towns.states[user].buildings do
				local d = data.buildingDef(b.def)
				if data.takesDriver(d) and data.isOpen(d, now) and b.jobEndsAt == nil then
					uid = b.uid
				end
			end
			if uid == nil then
				for z = -16, 40 do
					for x = -16, 40 do
						if uid == nil and store.canPlace(towns.states[user], "pizza", x, z) then
							towns:run(user, "placeBuilding", "pizza", x, z)
							uid = towns.states[user].buildings[#towns.states[user].buildings].uid
						end
					end
				end
			end
			towns:snapshot(user)
			towns:run(user, "tapBuilding", uid)
			local said = false
			for _, t in towns:snapshot(user).toasts do
				said = said or string.find(t, "give it a driver", 1, true) ~= nil
			end
			assert(said, `player {user} is told about drivers`)
		end
	end)
end
