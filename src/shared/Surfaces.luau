--!strict
-- The game's own surfaces: cloth with a weave you can see in the light and its true colour, where
-- Roblox's own draws it nearly black (tools/surfaces draws the pictures, MaterialService holds them),
-- laid over the plain Roblox material a piece already has.
--
-- Places take them on one at a time (client/Farmland: a spot with `surf`), 1955's Main Street first,
-- then Velora.

local SurfaceSet = require("./SurfaceSet")

local Surfaces = {}

-- Which of our surfaces a piece of this material wears, or nil for none.
function Surfaces.variant(material: string?): string?
	return if SurfaceSet.ready and material then SurfaceSet.variants[material] else nil
end

-- Dresses a part made from a piece (shared/Props' shapes), if there's a surface for it.
function Surfaces.wear(part: BasePart, material: string?)
	local v = Surfaces.variant(material)
	if v then
		part.MaterialVariant = v
	end
end

return Surfaces
