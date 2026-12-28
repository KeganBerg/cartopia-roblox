--!strict
-- The game's own surfaces: brick, stone, asphalt, wood, metal, cloth, leaves and shingles with grain
-- you can see in the light (tools/surfaces draws their pictures, MaterialService holds them), laid
-- over the plain Roblox material a piece already has. A piece keeps its colour.
--
-- Places take them on one at a time (client/Farmland: a spot with `surf`), 1955's Main Street first.

local SurfaceSet = require(script.Parent.SurfaceSet)

local Surfaces = {}

-- Which of our surfaces a piece of this material and shape wears, or nil for none. Leaves only go on
-- round bushes and hedges: Grass laid flat is a lawn.
function Surfaces.variant(material: string, shape: string?): string?
	if not SurfaceSet.ready then
		return nil
	end
	if material == "Grass" and shape ~= "Ball" and shape ~= "Egg" then
		return nil
	end
	return SurfaceSet.variants[material]
end

-- Dresses a part made from a piece (shared/Props' shapes), if there's a surface for it.
function Surfaces.wear(part: BasePart, material: string?, shape: string?)
	local v = material and Surfaces.variant(material, shape)
	if v then
		part.MaterialVariant = v
	end
end

return Surfaces
