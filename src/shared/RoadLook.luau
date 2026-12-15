--!strict
-- One look for every road you drive on, so a road never changes colour where one piece meets the
-- next: the towns' road tiles (server/TownView), the world roads, crossroads and every town's spur
-- (server/World), Meridian's streets and highway deck (shared/Metro), and the Terrain roads of the
-- countryside, Downtown Highvale and the suburbs (server/Landscape).
--
-- Kegan, 2026-12-14: one stretch was a flat light grey (the spur and world roads were plain
-- SmoothPlastic) and the next a dark grainy grey (the town's tiles are Asphalt): "make all roads the
-- same color". The towns' asphalt is the web game's (textures.ts asphaltTex), so everything takes it.
--
-- Car parks, pit lanes and the Raceway's track are not roads and keep their own look.

local RoadLook = {}

-- A road part's colour and material.
-- (Plain strings: shared/Metro and the tests load this in plain Luau.)
RoadLook.HEX = "#9ba1a8"
RoadLook.MATERIAL = "Asphalt"

-- The Terrain roads' colour. Terrain's Asphalt texture isn't the same picture as a part's, so if the
-- two ever look apart where a Terrain road meets a part road, tune this one (not HEX) in Studio.
RoadLook.TERRAIN_HEX = "#9ba1a8"

-- Every road part carries this attribute (true), so the weather can coat them all alike
-- (client/TownWeather: wet roads, slush).
RoadLook.ATTR = "Road"

-- Gives a part the road look.
function RoadLook.paint(p: any)
	p.Color = (Color3 :: any).fromHex(RoadLook.HEX)
	p.Material = (Enum :: any).Material[RoadLook.MATERIAL]
	p:SetAttribute(RoadLook.ATTR, true)
end

return RoadLook
