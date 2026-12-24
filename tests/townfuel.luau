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
end
