--!strict
-- How much of each part of the world a player has found (Kegan, 2026-12-28), for the button in the big
-- map's corner (client/Popups/FoundList): "Velora City 7 / 41". It counts the Explorer's Book's own
-- pages (shared/ExplorerBook), each in the area it's found in: places, secrets, side quests, golden
-- keys and the story. The Lucky Roll's ranks, the fish and the weekly cases aren't at one place, so
-- they stay in the book.
--
-- A new page finds its own area: a place by where it is, a quest or a secret by who gives it (or its
-- first step), a key by where it floats. tests/foundareas checks every one of them has one.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local Regions = shared("MapRegions")

local Areas = {}

export type Area = {
	id: string,
	name: string,
	icon: string,
	region: string, -- the map it's on (shared/MapRegions)
	x: number, -- what the map looks at when it's picked
	z: number,
	zoom: number,
}
export type Count = { got: number, total: number }

Areas.LIST = {
	{ id = "hub", name = "The Hub", icon = "⛲", region = "main", x = 0, z = 0, zoom = 3 },
	{ id = "country", name = "Countryside", icon = "🌾", region = "main", x = 0, z = 0, zoom = 1 },
	{ id = "highvale", name = "Downtown Highvale", icon = "🏬", region = "main", x = -5363, z = -5300, zoom = 3.2 },
	{ id = "velora", name = "Velora City", icon = "🏙️", region = "main", x = -7900, z = -7500, zoom = 2.4 },
	{ id = "desert", name = "Sundown Badlands", icon = "🌵", region = "desert", x = 0, z = 0, zoom = 1 },
	{ id = "snow", name = "Snowcrest Peaks", icon = "⛷️", region = "snow", x = 0, z = 0, zoom = 1 },
	{ id = "island", name = "Mango Key", icon = "🏝️", region = "island", x = 0, z = 0, zoom = 1 },
} :: { Area }

local HUB = 2100 -- the Hub, its corners and the Stunt Park: this far from the middle, each way
local HIGHVALE_X, HIGHVALE_Z, HIGHVALE_R = -5400, -5350, 700
local VELORA = 8600 -- this far out along the highway (its way is the -x -z diagonal), it's Velora's

function Areas.at(x: number, z: number): string
	local land = Regions.at(x, z).id
	if land ~= "main" then
		return land
	elseif math.max(math.abs(x), math.abs(z)) <= HUB then
		return "hub"
	elseif (x - HIGHVALE_X) ^ 2 + (z - HIGHVALE_Z) ^ 2 <= HIGHVALE_R ^ 2 then
		return "highvale"
	elseif -(x + z) * math.sqrt(0.5) >= VELORA then
		return "velora"
	end
	return "country"
end

local COUNTED = { places = true, secrets = true, quests = true, keys = true, story = true }

-- The area page p is found in (nil: not one that's counted).
function Areas.of(p: any): string?
	if not COUNTED[p.chapter] or p.bonus then
		return nil
	end
	local kind, key = p.how.kind, p.how.key
	if kind == "place" then
		local e = shared("Places").get(key)
		return if e then Areas.at(e.x, e.z) else nil
	elseif kind == "quest" then
		local q = shared("SideQuests").byId[key]
		local s = q and (q.giver or q.steps[1])
		return if s then Areas.at(s.x, s.z) else nil
	elseif kind == "key" then
		local k = shared("GoldenKeys").byId[key]
		return if k then Areas.at(k.x, k.z) else nil
	elseif p.id == "secret:depths" then
		return "velora" -- (Under the Catacombs, under the city.)
	end
	return nil
end

-- { [area id] = { got, total } }: how many of its pages are in the book `pages` (ExplorerBook.decode).
local areaOf: { [string]: string }? = nil
function Areas.counts(pages: { [string]: any }): { [string]: Count }
	local Book = shared("ExplorerBook")
	local where = areaOf
	if not where then
		where = {}
		for _, p in Book.PAGES do
			local a = Areas.of(p)
			if a then
				(where :: any)[p.id] = a
			end
		end
		areaOf = where
	end
	local out: { [string]: Count } = {}
	for _, a in Areas.LIST do
		out[a.id] = { got = 0, total = 0 }
	end
	for id, a in where :: { [string]: string } do
		out[a].total += 1
		if pages[id] then
			out[a].got += 1
		end
	end
	return out
end

-- What one map's areas add up to.
function Areas.onMap(counts: { [string]: Count }, region: string): Count
	local sum = { got = 0, total = 0 }
	for _, a in Areas.LIST do
		if a.region == region then
			sum.got += counts[a.id].got
			sum.total += counts[a.id].total
		end
	end
	return sum
end

return Areas
