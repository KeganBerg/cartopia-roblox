-- shared/Surfaces: which pieces wear the game's own surfaces.
return function(test)
	local SurfaceSet = require("../src/shared/SurfaceSet")
	local Surfaces = require("../src/shared/Surfaces")
	local was = SurfaceSet.ready

	test("surfaces: stock materials until every picture is uploaded", function()
		SurfaceSet.ready = false
		local part = { MaterialVariant = "" }
		Surfaces.wear(part, "Fabric")
		assert(part.MaterialVariant == "")
		SurfaceSet.ready = was
	end)

	test("surfaces: cloth wears ours, everything else stays Roblox's own", function()
		SurfaceSet.ready = true
		local part = { MaterialVariant = "" }
		Surfaces.wear(part, "Brick")
		Surfaces.wear(part, nil)
		assert(part.MaterialVariant == "")
		Surfaces.wear(part, "Fabric")
		assert(part.MaterialVariant == "SurfFabric")
		SurfaceSet.ready = was
	end)

	test("surfaces: all of 1955 wears them", function()
		for _, s in require("../src/shared/PastTown").spots() do
			assert(s.surf == true)
		end
	end)
end
