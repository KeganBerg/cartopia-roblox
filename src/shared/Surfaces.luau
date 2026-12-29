--!strict
-- The game's own surfaces: concrete, stone, wood, metal, cloth, leaves, plaster and shingles with
-- grain you can see in the light (tools/surfaces draws their pictures, MaterialService holds them), laid
-- over the plain Roblox material a piece already has. A piece keeps its colour. Brick, asphalt and
-- paving stay Roblox's own, which look better.
--
-- Places take them on one at a time (client/Farmland: a spot with `surf`), 1955's Main Street first, then Velora.

local SurfaceSet = require("./SurfaceSet")

local Surfaces = {}

-- Pieces left as plain SmoothPlastic that are stone or render on a real building: Velora's ledges,
-- copings and tower corners. (Its walls keep their window pictures.)
local TRIM: { [string]: boolean } = { Ledge = true, RowCoping = true, Corner = true }

-- Which of our surfaces a piece of this material, shape and name wears, or nil for none. Leaves only go on
-- round bushes and hedges: Grass laid flat is a lawn.
function Surfaces.variant(material: string?, shape: string?, name: string?): string?
	if not SurfaceSet.ready then
		return nil
	end
	if material == nil or material == "SmoothPlastic" then
		return if name and TRIM[name] then "SurfTrim" else nil
	end
	if material == "Grass" and shape ~= "Ball" and shape ~= "Egg" then
		return nil
	end
	return SurfaceSet.variants[material]
end

-- A green ball this big is a hill, not a bush.
local HILL = 14

-- Dresses a part made from a piece (shared/Props' shapes), if there's a surface for it.
function Surfaces.wear(part: BasePart, material: string?, shape: string?, name: string?)
	local v = Surfaces.variant(material, shape, name)
	if v and not (material == "Grass" and math.max(part.Size.X, part.Size.Y, part.Size.Z) > HILL) then
		part.MaterialVariant = v
	end
end

return Surfaces
