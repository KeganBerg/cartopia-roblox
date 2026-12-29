-- shared/TownFinish: what a building's plain pieces are made of.
return function(test)
	local material = require("../src/shared/TownFinish").material

	test("town finish: doors are wood, trim is stone, caps are metal, footings and walls concrete", function()
		assert(material("5d4037", 3, 6, 0.2) == "Wood")
		assert(material("f5f1e8", 35, 1, 12) == "Limestone")
		assert(material("78909c", 38, 1, 26) == "Metal")
		assert(material("37474f", 30, 18, 2) == "Concrete")
	end)

	test("town finish: pale walls are plaster, or what that colour already is on the building", function()
		assert(material("ffe0b2", 22, 16, 13) == "Plaster")
		assert(material("fce4ec", 12, 6, 8, "WoodPlanks") == "WoodPlanks")
	end)

	test("town finish: bright paint, window frames and thin rails stay smooth", function()
		assert(material("ef5350", 35, 1, 16) == nil)
		assert(material("eceff1", 0.3, 6, 5) == nil)
		assert(material("5d4037", 0.4, 6, 0.4) == nil)
	end)
end
