--!strict
-- What a town's Town Points are made of (server/Ratings.townPoints, the Top Towns board): its
-- level, its buildings' levels, its different cars by rarity, Golden Keys found and Side Quests
-- finished. Keys and quests come from the player's own attributes (server/GoldenKeys and
-- server/SideQuests keep them up to date while they're here).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
local Keys = require(Shared:WaitForChild("GoldenKeys")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Ratings = require(script.Parent.Ratings)

local TownScore = {}

-- How many Golden Keys and Side Quests there are (the Your Town tiles show "7/20").
TownScore.KEYS = Keys.TOTAL
-- (The story's missions, shared/Story, aren't Side Quests: not on the tile.)
TownScore.QUESTS = 0
for _, q in Quests.LIST do
	if not q.story then
		TownScore.QUESTS += 1
	end
end

-- A car's rarity name (Ratings.CAR_POINTS): the Lucky Roll's tier, Legendary for a gem car, else
-- Common.
function TownScore.rarityOf(data: any, model: string): string?
	local tier = RollOdds.tierOf(model)
	if tier then
		return tier.name
	end
	local def = data.carDef(model)
	if def and (def.legendary or (tonumber(def.bucks) or 0) > 0) then
		return "Legendary"
	end
	return nil
end

-- The parts of a town (save: the town's state; player: its owner, for keys and quests, or nil).
function TownScore.parts(save: any, player: Player?, data: any): Ratings.Parts
	local buildings = 0
	for _, b in save.buildings or {} do
		if type(b) == "table" then
			buildings += math.max(1, math.floor(tonumber(b.level) or 1))
		end
	end
	local models = {}
	for _, c in save.cars or {} do
		if type(c) == "table" and type(c.model) == "string" then
			table.insert(models, c.model)
		end
	end
	local cars, carPoints = Ratings.carPoints(models, function(m: string): string?
		return TownScore.rarityOf(data, m)
	end)
	local keys, quests = 0, 0
	if player then
		local k = player:GetAttribute("GoldenKeys")
		keys = Keys.count(Keys.decode(if type(k) == "string" then k else nil))
		local q = player:GetAttribute("SideQuests")
		for id, step in Quests.decode(if type(q) == "string" then q else nil) do
			local def = Quests.byId[id]
			if step >= Quests.DONE and def and not def.story then
				quests += 1
			end
		end
	end
	return {
		level = math.max(1, math.floor(tonumber(save.level) or 1)),
		buildings = buildings,
		cars = cars,
		carPoints = carPoints,
		keys = keys,
		quests = quests,
	}
end

return TownScore
