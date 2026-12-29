--!strict
-- Cloth the sun shines through: awnings, flags, banners, tents and sails glow softly in their own
-- colour while the sun's on them, most when it's low, and not at all by night or indoors. Roblox has
-- no light through thin things, so it's a twin of the game's cloth (SurfFabric) with an emissive
-- mask, SurfSunCloth (tools/surfaces/build.mjs). One strength for all of it, set by
-- client/DayNight, so no part is touched as the day goes by. Sofas, rugs, clothes and ropes keep
-- the plain cloth.

local SunCloth = {}

SunCloth.VARIANT = "SurfSunCloth"

-- How strongly it glows with the sun high and with it low, and that light's colour.
SunCloth.HIGH, SunCloth.LOW = 0.22, 0.45
SunCloth.TINT_HIGH, SunCloth.TINT_LOW = { 1, 0.97, 0.9 }, { 1, 0.8, 0.58 }

local THIN = { "Awning", "Banner", "Flag", "Canopy", "Parasol", "Umbrella", "Pennant", "Bunting", "Tent", "Sail", "Cabana", "Windsock" }
local NOT = { "Rope", "Handle", "Floor", "Bone", "BannerBar", "Lash", "Folded", "Sailor" }

-- The variant for a piece: its name, its material's name, and `shade` when it's under a roof.
function SunCloth.of(name: string, material: string?, shade: boolean?): string?
	if material ~= "Fabric" or shade then
		return nil
	end
	for _, w in NOT do
		if string.find(name, w, 1, true) then
			return nil
		end
	end
	for _, w in THIN do
		if string.find(name, w, 1, true) then
			return SunCloth.VARIANT
		end
	end
	return nil
end

-- How strong the glow is and its colour (r, g, b) for the clock's night and dusk amounts and how
-- much the sky's covered (0 clear, 1 not a shadow).
function SunCloth.glow(night: number, dusk: number, cover: number): (number, number, number, number)
	local day = math.clamp(1 - night * 1.6, 0, 1)
	local low = math.clamp(dusk, 0, 1)
	local a, b = SunCloth.TINT_HIGH, SunCloth.TINT_LOW
	return (SunCloth.HIGH + (SunCloth.LOW - SunCloth.HIGH) * low) * day * (1 - 0.85 * math.clamp(cover, 0, 1)), a[1] + (b[1] - a[1]) * low, a[2] + (b[2] - a[2]) * low, a[3] + (b[3] - a[3]) * low
end

return SunCloth
