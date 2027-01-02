--!nocheck
-- Town Ranks (Roblox only; Kegan's "Build it all as shown", 2027-01-02): a town grows from Roadside
-- to Metropolis. Each rank asks for a level, different shops, homes and upgraded shops, and pays for
-- good: every shop in the town earns more coins, a plot of land is free, and there are gems.
--
-- The numbers are Kegan's; don't change them without asking. `pay` is the whole boost at that rank,
-- not added to the one before.
--
-- Three numbers in the town's stats hold it, so they save with the town: townRank (1 = Village),
-- townLand (free plots used so far) and rankCar (1 once City's car has been given: a town that was a
-- City before the car was made gets it then, and nobody gets it twice by trading it away). A rank never goes down, even if the shops are sold.
-- apply() adds the boost to the web's data module and the claim to its store, on the server and the
-- client, before any town loads.

local TownRanks = {}

TownRanks.START = "Roadside"
TownRanks.LIST = {
	{ id = "village", name = "Village", level = 3, kinds = 4, homes = 2, upgraded = 0, at = 0, pay = 0.1, gems = 50 },
	{ id = "smalltown", name = "Small Town", level = 5, kinds = 7, homes = 4, upgraded = 1, at = 3, pay = 0.2, gems = 75 },
	{ id = "town", name = "Town", level = 8, kinds = 10, homes = 6, upgraded = 3, at = 4, pay = 0.35, gems = 100 },
	{ id = "bigtown", name = "Big Town", level = 12, kinds = 14, homes = 8, upgraded = 5, at = 5, pay = 0.55, gems = 150 },
	{ id = "city", name = "City", level = 15, kinds = 17, homes = 10, upgraded = 5, at = 6, pay = 0.8, gems = 250, car = "marshal" },
	{ id = "grandcity", name = "Grand City", level = 20, kinds = 21, homes = 12, upgraded = 7, at = 7, pay = 1.1, gems = 400 },
	{ id = "metropolis", name = "Metropolis", level = 28, kinds = 26, homes = 14, upgraded = 5, at = 10, pay = 1.5, gems = 600, title = "Mayor" },
}
TownRanks.TOP = #TownRanks.LIST

local data: any = nil
local function D(): any
	if data == nil then
		data = require((script :: any).Parent:WaitForChild("Game"):WaitForChild("data")) :: any
	end
	return data
end

local function whole(v: any): number
	return if type(v) == "number" and v == v then math.max(0, math.floor(v)) else 0
end

-- The town's rank: 0 (Roadside) to TOP.
function TownRanks.rank(s: any): number
	return math.min(TownRanks.TOP, whole(s and s.stats and s.stats.townRank))
end

function TownRanks.name(rank: number): string
	local r = TownRanks.LIST[rank]
	return if r then r.name else TownRanks.START
end

-- What every shop earns on top at this rank: 0.55 is +55%.
function TownRanks.pay(rank: number): number
	local r = TownRanks.LIST[rank]
	return if r then r.pay else 0
end

function TownRanks.payText(rank: number): string
	return `+{math.floor(TownRanks.pay(rank) * 100 + 0.5)}%`
end

-- Free plots still to place (one a rank).
function TownRanks.freeLand(s: any): number
	return math.max(0, TownRanks.rank(s) - whole(s and s.stats and s.stats.townLand))
end

function TownRanks.isShop(d: any): boolean
	return d ~= nil and d.jobSeconds ~= nil and (d.kind == "business" or d.kind == "parts")
end

-- What the town has standing: different shops, homes, and every shop's level.
function TownRanks.count(s: any): { kinds: number, homes: number, levels: { number } }
	local seen: { [string]: boolean } = {}
	local out = { kinds = 0, homes = 0, levels = {} }
	for _, b in (s and s.buildings) or {} do
		local d = D().buildingDef(b.def)
		if TownRanks.isShop(d) then
			table.insert(out.levels, D().buildingLevel(b))
			if not seen[b.def] then
				seen[b.def] = true
				out.kinds += 1
			end
		elseif d and d.kind == "house" then
			out.homes += 1
		end
	end
	return out
end

export type Need = { id: string, have: number, want: number, at: number?, done: boolean }

-- What a rank asks for and how far along the town is, in the order the page shows them.
function TownRanks.needs(s: any, rank: number): { Need }
	local r = TownRanks.LIST[rank]
	if not r then
		return {}
	end
	local c = TownRanks.count(s)
	local out: { Need } = {}
	local function add(id: string, have: number, want: number, at: number?)
		table.insert(out, { id = id, have = math.min(have, want), want = want, at = at, done = have >= want })
	end
	add("kinds", c.kinds, r.kinds)
	add("homes", c.homes, r.homes)
	if r.upgraded > 0 then
		local n = 0
		for _, level in c.levels do
			if level >= r.at then
				n += 1
			end
		end
		add("upgraded", n, r.upgraded, r.at)
	end
	add("level", (s and s.level) or 1, r.level)
	return out
end

function TownRanks.met(s: any, rank: number): boolean
	if not TownRanks.LIST[rank] then
		return false
	end
	for _, n in TownRanks.needs(s, rank) do
		if not n.done then
			return false
		end
	end
	return true
end

-- The rank the town could claim now: each one's needs in turn (its own rank when nothing's ready).
function TownRanks.ready(s: any): number
	local rank = TownRanks.rank(s)
	while TownRanks.met(s, rank + 1) do
		rank += 1
	end
	return rank
end

-- The car a town at this rank has been given by, or nil before City.
function TownRanks.car(rank: number): string?
	for i = 1, math.min(rank, TownRanks.TOP) do
		if TownRanks.LIST[i].car then
			return TownRanks.LIST[i].car
		end
	end
	return nil
end

-- Whether the town is a City or more and never got its car.
function TownRanks.owesCar(s: any): boolean
	return TownRanks.car(TownRanks.rank(s)) ~= nil and whole(s.stats and s.stats.rankCar) == 0
end

-- Whether there's anything to collect.
function TownRanks.waiting(s: any): boolean
	return TownRanks.ready(s) > TownRanks.rank(s) or TownRanks.owesCar(s)
end

-- How far to the next rank, 0 to 1 (1 at the top).
function TownRanks.progress(s: any): number
	local needs = TownRanks.needs(s, TownRanks.rank(s) + 1)
	if #needs == 0 then
		return 1
	end
	local sum = 0
	for _, n in needs do
		sum += n.have / n.want
	end
	return sum / #needs
end

-- The gems for every rank above `from` up to `to`.
function TownRanks.gems(from: number, to: number): number
	local n = 0
	for i = from + 1, to do
		n += TownRanks.LIST[i].gems
	end
	return n
end

-- The stats key another system may read: not a goal, just kept with the town.
local function setStats(s: any, patch: { [string]: number }): any
	local stats = table.clone(s.stats or {})
	for k, v in patch do
		stats[k] = v
	end
	return stats
end

local saved: any = nil
-- dataModule, store: the web game's modules (Shared.Game.data and .store).
function TownRanks.apply(dataModule: any, store: any)
	if saved then
		return
	end
	data = dataModule
	local game = store.useGame
	local first = game.getState()
	saved = { driverPayout = data.driverPayout, plotPrice = data.plotPrice, store = store, buyPlot = first.buyPlot }

	-- Every coin a shop pays goes through here, and every place that shows its pay.
	data.driverPayout = function(...)
		local pay = saved.driverPayout(...)
		local more = TownRanks.pay(TownRanks.rank(game.getState()))
		return if more > 0 then math.floor(pay * (1 + more) + 0.5) else pay
	end
	-- A free plot costs nothing, and doesn't make the next one dearer.
	data.plotPrice = function(bought)
		local s = game.getState()
		if TownRanks.freeLand(s) > 0 then
			return 0
		end
		return saved.plotPrice(math.max(0, bought - whole(s.stats and s.stats.townLand)))
	end
	game.setState({
		buyPlot = function(px, pz)
			local before = game.getState()
			local free = TownRanks.freeLand(before) > 0
			local out = saved.buyPlot(px, pz)
			local s = game.getState()
			if free and #s.land > #before.land then
				game.setState({ stats = setStats(s, { townLand = whole(s.stats and s.stats.townLand) + 1 }) })
			end
			return out
		end,
		-- Takes every rank the town has earned at once (a town from before ranks may have several).
		-- Returns the rank before and after (the same when only the car was owed), or nil when there's
		-- nothing to collect.
		claimTownRank = function()
			local s = game.getState()
			local from, to = TownRanks.rank(s), TownRanks.ready(s)
			if not TownRanks.waiting(s) then
				return nil
			end
			local patch: any = { bucks = (s.bucks or 0) + TownRanks.gems(from, to) }
			local car = TownRanks.car(to)
			if car and whole(s.stats and s.stats.rankCar) == 0 then
				local cars = table.clone(s.cars or {})
				table.insert(cars, {
					uid = string.format("rk%x%06x", os.time(), math.random(0, 0xffffff)),
					model = car,
					color = data.carDef(car).colors[1],
					upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 },
				})
				patch.cars = cars
				patch.stats = setStats(s, { townRank = to, rankCar = 1 })
			else
				patch.stats = setStats(s, { townRank = to })
			end
			game.setState(patch)
			return { from = from, to = to }
		end,
	})
end

-- For tests: takes the web's own functions back.
function TownRanks._undo()
	if saved then
		data.driverPayout, data.plotPrice = saved.driverPayout, saved.plotPrice
		saved.store.useGame.setState({ buyPlot = saved.buyPlot })
		saved = nil
	end
end

return TownRanks
