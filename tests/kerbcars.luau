--!nocheck
-- Tests for shared/KerbCars (which of your cars are parked along the loading screen's kerb).

local KerbCars = require("../src/shared/KerbCars")

local PRICES = { a = 1, b = 5, c = 3, d = 9, e = 2, f = 7, g = 4, h = 8 }
local function price(id)
	return PRICES[id] or 0
end
local function all()
	return true
end

return function(test)
	test("kerb cars: the dearest first, one of each, never the one in the road, six at most", function()
		local cars = {}
		for id in PRICES do
			table.insert(cars, { model = id, color = "#00000" .. #cars })
			table.insert(cars, { model = id, color = "#ffffff" })
		end
		local got = {}
		for id in string.gmatch(KerbCars.pick(cars, "d", price, all), "([%w_]+)=") do
			table.insert(got, id)
		end
		assert(table.concat(got) == "hfbgce", table.concat(got))
	end)
	test("kerb cars: a car without a picture or a paint, and an empty garage", function()
		local function pictured(id)
			return id ~= "b"
		end
		assert(KerbCars.pick({ { model = "b" }, { model = "a" }, {} }, "d", price, pictured) == "a=")
		assert(KerbCars.pick({}, "d", price, all) == "")
		assert(KerbCars.pick({ { model = "d" } }, "d", price, all) == "")
	end)
end
