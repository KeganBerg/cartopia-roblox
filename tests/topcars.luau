--!nocheck
-- Tests for the hub's top-car stages (server/TopCars): picking a player's best car, the server's
-- best, and the game's board.

local TopCars = require("../src/server/TopCars")

local function pi(c)
	return c.power
end
local function nameOf(model)
	return "The " .. model
end
local function save(cars)
	return { cars = cars }
end

return function(test)
	test("topcars: a player's best car is their highest PI, with its look", function()
		local e = TopCars.entryOf(7, "Ana", save({
			{ uid = "a", model = "hatch", power = 120, color = "#fff" },
			{ uid = "b", model = "gt", power = 480.6, color = "#e53950", finish = "gloss", mods = { "wing" } },
			{ uid = "c", model = "van", power = 300 },
		}), pi, nameOf)
		assert(e and e.id == 7 and e.name == "Ana", "who")
		assert(e.car.model == "gt" and e.pi == 480 and e.carName == "The gt", "which car")
		assert(e.car.color == "#e53950" and e.car.finish == "gloss" and e.car.mods[1] == "wing", "its look")
		assert(e.car.uid == nil and e.car.power == nil, "only the look goes up")
		assert(TopCars.entryOf(7, "Ana", save({}), pi, nameOf) == nil, "no cars")
		assert(TopCars.entryOf(7, "Ana", {}, pi, nameOf) == nil, "no garage")
	end)
	test("topcars: the server's best is the highest PI, ties to the lower id", function()
		local a = { id = 9, pi = 500, name = "A", carName = "x", car = {} }
		local b = { id = 3, pi = 500, name = "B", carName = "y", car = {} }
		local c = { id = 1, pi = 200, name = "C", carName = "z", car = {} }
		assert(TopCars.pick({ a, b, c }) == b, "tie")
		assert(TopCars.pick({ c, nil, a }) == a, "skips holes")
		assert(TopCars.pick({}) == nil, "empty")
	end)
	test("topcars: the game's top car comes from the board and never trails the server", function()
		local now = 0
		local t = TopCars.new(nil, function()
			return now
		end)
		assert(t:show({}).game == nil, "empty board")
		local far = { id = 5, pi = 900, name = "Far", carName = "Rocket", car = { model = "rocket" } }
		t:record(far)
		local here = { id = 6, pi = 400, name = "Here", carName = "Hatch", car = { model = "hatch" } }
		local shown = t:show({ here })
		assert(shown.game == far and shown.server == here, "board's best vs this server's")
		-- A faster car here shows at once as the game's best, before the board is read again.
		local fast = { id = 6, pi = 950, name = "Here", carName = "Jet", car = { model = "jet" } }
		shown = t:show({ fast })
		assert(shown.game == fast, "new record")
		t:record(fast)
		now = 120
		assert(t:show({}).game.id == 6, "from the board")
		t:record({ id = 0, pi = 9999, name = "Test", carName = "x", car = {} })
		now = 240
		assert(t:show({}).game.id == 6, "test accounts stay off")
	end)
end
