--!nocheck
-- Tests for race licences (shared/Licence, Kegan's pick 2026-12-15): a car races from its
-- Showroom level, paid cars (gems, Robux car packs) race at any level, and the Lucky Roll no
-- longer holds the three secret resto-mods.

local Licence = require("../src/shared/Licence")
local RollOdds = require("../src/shared/RollOdds")
local data = require("../src/shared/Game/data")
local raceCar = require("../src/shared/Game/raceCar")

local STOCK = { engine = 0, turbo = 0, tires = 0, weight = 0 }
local function car(uid, model)
	return { uid = uid, model = model, upgrades = STOCK, mods = {} }
end

return function(test)
	test("licence: cars race from their Showroom level", function()
		assert(Licence.need(data, "pip") == nil, "starter races at any level")
		assert(Licence.need(data, "monoposto") == 30, "monoposto at 30")
		assert(not Licence.ok(data, "monoposto", 29) and Licence.ok(data, "monoposto", 30), "monoposto lock")
		assert(Licence.label(data, "monoposto", 5) == "RACE AT LV 30", "label")
		assert(Licence.label(data, "monoposto", 40) == nil, "no label once licensed")
	end)

	test("licence: rescue-only cars race from their first Rusty spot's level", function()
		assert(Licence.need(data, "gullwing") == 24, "Silver Wing (Epic roll, PI 74) at 24")
		assert(Licence.need(data, "lemans") == 15 and Licence.need(data, "speedster") == 15, "desert cars at 15")
		assert(Licence.need(data, "cruiser") == 9 and Licence.need(data, "bandit") == 9, "downtown cars at 9")
		assert(Licence.need(data, "bug") == nil, "suburbs cars at any level")
	end)

	test("licence: paid cars race at any level, rolled cars don't", function()
		assert(Licence.ok(data, "lambo", 1), "gem car")
		assert(Licence.ok(data, "vanta", 1), "Robux car pack")
		assert(Licence.need(data, "hover") == data.carDef("hover").unlockLevel, "Lucky Roll car is licensed")
	end)

	test("licence: the race car is the picked one if licensed, else the best licensed", function()
		local cars = { car("a", "pip"), car("b", "rally"), car("c", "monoposto") }
		assert(raceCar.raceCarOf(cars, "c").uid == "c", "web picks the Mythic")
		assert(Licence.raceCarOf(data, raceCar, cars, "c", 5).uid == "a", "level 5: rally (lv 10) and monoposto locked")
		assert(Licence.raceCarOf(data, raceCar, cars, nil, 12).uid == "b", "level 12: best licensed is rally")
		assert(Licence.raceCarOf(data, raceCar, cars, "c", 30).uid == "c", "level 30: the Mythic races")
		assert(Licence.bestCar(data, raceCar, cars, 12).uid == "b", "best licensed")
	end)

	test("licence: pin points the save at the licensed car", function()
		local state = { cars = { car("a", "pip"), car("c", "monoposto") }, raceCar = "c", level = 3 }
		local store = { useGame = { setState = function(t)
			for k, v in t do
				state[k] = v
			end
		end } }
		local got = Licence.pin(data, raceCar, store, state)
		assert(got.uid == "a" and state.raceCar == "a", "pinned to the starter")
	end)

	test("licence: the Lucky Roll has no secret resto-mods", function()
		for _, t in RollOdds.TIERS do
			for _, id in t.cars do
				assert(not data.carDef(id).secret, `{id} is a secret car in {t.id}`)
			end
		end
		assert(RollOdds.DUPE_SHARE == 0.02, "duplicates pay 2%")
	end)
end
