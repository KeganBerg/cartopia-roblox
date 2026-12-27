--!strict
-- Which models a town is drawn with, read from its save, so a new server can fetch their 3D shapes
-- first and draw the town as soon as they're in, instead of once every shape in the game is
-- (server/init claim, shared/Models/Builder.fetchFirst). It may name a few the town turns out not to
-- use: one more pack costs next to nothing, one too few is a stand-in box until the rest are in.
-- Plain Luau, so tests/townneeds can run it.

local TownNeeds = {}

-- What every town has: its sidewalks, kerbs, lawn and what stands along its streets.
TownNeeds.STREET = { "walk:", "curb:", "fillet:", "tuft:", "rock:", "prop:", "season:", "heap", "mushroom", "parked@1" }

TownNeeds.TOP = 10 -- Game/data.MAX_BUILDING_LEVEL

-- A new player's town (Game/store's first save), as much of it as names() reads: fetched before
-- anyone's save has been read.
TownNeeds.STARTER = {
	buildings = { { def = "showroom" }, { def = "garage" }, { def = "gas" }, { def = "pizza" }, { def = "house" }, { def = "tree" } },
	cars = { { model = "pip" }, { model = "civic" } },
}

-- Names to match in Catalog.MODELS: one ending in ":" stands for everything that starts with it, any
-- other for itself and its laid-out variants ("shop@2" also for "shop@2/2x1x1").
-- levelOf: a building's level as it's drawn (Game/data.buildingLevel).
function TownNeeds.names(save: any, levelOf: (building: any) -> number): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	local function add(name: string)
		if not seen[name] then
			seen[name] = true
			table.insert(out, name)
		end
	end
	for _, name in TownNeeds.STREET do
		add(name)
	end
	if type(save) ~= "table" then
		return out
	end
	for _, b in save.buildings or {} do
		if b.stored or type(b.def) ~= "string" then
			continue
		end
		-- (A level without a design of its own is drawn as the nearest one under it.)
		local level = levelOf(b)
		for l = 1, level do
			add(`{b.def}@{l}`)
		end
		-- (Houses at the top level may have merged into a landmark: Game/merge.isLandmark.)
		if b.def == "house" and level >= TownNeeds.TOP then
			add("landmark:")
		end
	end
	for _, car in save.cars or {} do
		if type(car.model) == "string" then
			add(car.model)
			add(`stripe:{car.model}`)
			if car.hat then
				add("hat:")
			end
		end
	end
	return out
end

-- Whether a model is one of those names (as a set, see above).
function TownNeeds.has(want: { [string]: boolean }, model: string): boolean
	if want[model] then
		return true
	end
	local kind = string.match(model, "^[^:/]+:")
	if kind and want[kind] then
		return true
	end
	local base = string.match(model, "^([^/]+)/")
	return base ~= nil and want[base] == true
end

return TownNeeds
