-- shared/TownFinish: what a building's plain pieces are made of.
return function(test)
	local material = require("../src/shared/TownFinish").material

	test("town finish: doors are wood, trim is stone, footings and lots concrete", function()
		assert(material("5d4037", 3, 6, 0.2, 3) == "Wood")
		assert(material("8d6e63", 1, 7, 38, 4) == "WoodPlanks")
		assert(material("f5f1e8", 35, 1, 12, 12) == "Limestone")
		assert(material("b0bec5", 33, 1, 15, 1) == "Concrete")
	end)

	test("town finish: a plain wall is what its colour already is on the building", function()
		assert(material("fce4ec", 12, 6, 8, 10, "WoodPlanks") == "WoodPlanks")
		assert(material("fce4ec", 3.6, 6.6, 1.2, 4, "WoodPlanks") == "WoodPlanks")
		assert(material("fce4ec", 12, 1, 8, 10, "WoodPlanks") == nil)
	end)

	test("town finish: paint, pale walls, grey caps, logs and thin rails stay smooth", function()
		assert(material("ef5350", 35, 1, 16, 16) == nil)
		assert(material("ffe0b2", 22, 16, 13, 8) == nil)
		assert(material("78909c", 38, 1, 26, 17) == nil)
		assert(material("37474f", 30, 18, 2, 14) == nil)
		assert(material("a06744", 11, 1.3, 1.3, 2) == nil)
		assert(material("5d4037", 0.4, 6, 0.4, 3) == nil)
	end)
end
