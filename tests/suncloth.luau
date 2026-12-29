--!nocheck
-- Cloth the sun shines through (shared/SunCloth): which pieces have it, and how strong it is.
local SunCloth = require("../src/shared/SunCloth")
local clock = require("../src/shared/Game/clock")

return function(test)
	test("sun cloth: awnings, flags and sails have it; ropes, rugs, clothes and shaded banners don't", function()
		for _, n in { "Awning", "StallAwning", "Flag", "GateBanner", "Sail", "TentSide", "CartUmbrellaTier" } do
			assert(SunCloth.of(n, "Fabric") == SunCloth.VARIANT, n)
		end
		for _, n in { "FlagRope", "TentFloor", "Rug", "Sofa", "Shirt", "GateBannerBar", "SailorBody", "ParasolFolded" } do
			assert(SunCloth.of(n, "Fabric") == nil, n)
		end
		assert(SunCloth.of("Awning", "Metal") == nil and SunCloth.of("Awning", nil) == nil)
		assert(SunCloth.of("Banner", "Fabric", true) == nil, "under a roof")
	end)
	test("sun cloth: glows by day, most with the sun low, never at night, and never jumps", function()
		local function at(p, cover)
			return (SunCloth.glow(clock.nightAmount(p), clock.duskAmount(p), cover or 0))
		end
		assert(at(0) > 0.1 and at(0.22) > at(0), "strongest as the sun goes down")
		for i = 35, 65 do
			assert(at(i / 100) == 0, `phase {i / 100}`)
		end
		for i = 0, 999 do
			assert(math.abs(at(i / 1000) - at((i + 1) / 1000 % 1)) < 0.02, `phase {i / 1000}`)
		end
		assert(at(0, 1) < at(0) * 0.2, "hardly any under cloud")
	end)
end
