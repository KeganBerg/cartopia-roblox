-- shared/Surfaces: which pieces wear the game's own surfaces.
return function(test)
	local SurfaceSet = require("../src/shared/SurfaceSet")
	local Surfaces = require("../src/shared/Surfaces")
	local was = SurfaceSet.ready

	test("surfaces: stock materials until every picture is uploaded", function()
		SurfaceSet.ready = false
		assert(Surfaces.variant("Fabric", "Block") == nil)
		local part = { MaterialVariant = "" }
		Surfaces.wear(part, "Fabric", "Block")
		assert(part.MaterialVariant == "")
		SurfaceSet.ready = was
	end)

	test("surfaces: each on its own material, leaves on bushes but not on lawns", function()
		SurfaceSet.ready = true
		assert(Surfaces.variant("Fabric", "Block") == "SurfFabric")
		assert(Surfaces.variant("RoofShingles", "Wedge") == "SurfShingles")
		assert(Surfaces.variant("Grass", "Ball") == "SurfLeaves" and Surfaces.variant("Grass", "Egg") == "SurfLeaves")
		assert(Surfaces.variant("Grass", "Block") == nil, "a lawn covered in leaves")
		assert(Surfaces.variant("Glass", "Block") == nil and Surfaces.variant("Brick", "Block") == nil)
		assert(Surfaces.variant(nil, "Block", "Ledge") == "SurfTrim" and Surfaces.variant("SmoothPlastic", "Block", "Core") == nil)
		local part = { MaterialVariant = "" }
		Surfaces.wear(part, nil, "Block")
		assert(part.MaterialVariant == "")
		local bush = { MaterialVariant = "", Size = { X = 5, Y = 4, Z = 5 } }
		Surfaces.wear(bush, "Grass", "Ball")
		assert(bush.MaterialVariant == "SurfLeaves")
		local hill = { MaterialVariant = "", Size = { X = 90, Y = 30, Z = 90 } }
		Surfaces.wear(hill, "Grass", "Ball")
		assert(hill.MaterialVariant == "", "a hill covered in leaves")
		SurfaceSet.ready = was
	end)

	test("surfaces: all of 1955 wears them", function()
		for _, s in require("../src/shared/PastTown").spots() do
			assert(s.surf == true)
		end
	end)
end
