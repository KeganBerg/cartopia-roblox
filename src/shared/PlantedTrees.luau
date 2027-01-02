--!strict
-- The leafy trees and pines everything plants (client/TownTrees, client/CityProps, client/TrialScenery,
-- server/Landscape): shared/Nature's own models, in this season's colours. The web game's tree@1 and
-- pine@1 (a pole with smooth balls on it, stacked cones) stood for them before (Kegan, 2027-01-02:
-- "Trees look awful") and still do until these models' meshes are in the Catalog.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Nature = require(Shared:WaitForChild("Nature")) :: any

local PlantedTrees = {}

PlantedTrees.KIND = { ["tree@1"] = "oak", ["pine@1"] = "pine" } :: { [string]: string }

-- Whether the kit's model for this one exists (else plant the web's).
function PlantedTrees.has(kind: string, salt: number, season: string?, far: boolean?): boolean
	local name = Nature.planted(kind, salt, season, far)
	return Builder.has(name)
end

-- Whether every model this season plants is here.
function PlantedTrees.ready(season: string?): boolean
	for _, kind in { "oak", "pine", "street" } do
		for salt = 1, 12 do
			for _, far in { false, true } do
				local name = Nature.planted(kind, salt, season, far)
				if Builder.has(name) and not Builder.complete(name) then
					return false
				end
			end
		end
	end
	return true
end

-- Which of the kit's colours a part came in.
local BASE: { [string]: Color3 } = {}
for _, hex in Nature.TREE_BASE do
	BASE[hex] = Color3.fromHex(hex)
end
local function baseOf(c: Color3): string
	local best, least = "", math.huge
	for hex, b in BASE do
		local d = (c.R - b.R) ^ 2 + (c.G - b.G) ^ 2 + (c.B - b.B) ^ 2
		if d < least then
			best, least = hex, d
		end
	end
	return best
end

-- The tree, its foot at its pivot, not parented; nil while its meshes are on their way (or not made yet:
-- PlantedTrees.has).
function PlantedTrees.build(kind: string, salt: number, season: string?, far: boolean?): Model?
	local name, paint, drop = Nature.planted(kind, salt, season, far)
	if not Builder.has(name) or not Builder.complete(name) then
		return nil
	end
	local m = Builder.build(name) :: Model?
	if not m then
		return nil
	end
	if Builder.boxed(m) then
		m:Destroy()
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local base = baseOf(d.Color)
			if base == drop then
				d:Destroy()
			elseif paint[base] then
				d.Color = Color3.fromHex(paint[base])
			end
		end
	end
	return m
end

return PlantedTrees
