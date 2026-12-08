--!strict
-- Rate My Town: players visiting someone's town give it 1 to 5 stars, once a week per town (they
-- can change their stars that week). Each week's towns are ranked by their stars, and last week's
-- top three stand in the Hall of Fame on the hub (client/HallOfFame).
--
-- A town's place uses a weighted average: every town starts as if it had PRIOR_N votes of
-- PRIOR_AVG stars, so one friend's five stars can't top a town that twenty players loved.
--
-- In Roblox each week's votes are a DataStore "TownRates_<week>" (by owner: sum, count and who
-- gave what), the ranking an OrderedDataStore "TownStars_<week>" (by owner: score x 1000), and each
-- rated town's details (owner name, town name, level, the car on show) "TownRateInfo_v1". Without
-- DataStores (tests, the emulator) everything lives in memory.

local Ratings = {}
Ratings.__index = Ratings

Ratings.PRIOR_N = 5
Ratings.PRIOR_AVG = 3
-- How many towns a player can rate in a week (changing stars doesn't count).
Ratings.PER_WEEK = 60
Ratings.TOP = 10
Ratings.HALL = 3
-- Gems for last week's 1st, 2nd and 3rd (Kegan's pick, 2026-12-08), paid once a week.
Ratings.PRIZES = { 100, 60, 30 }
local FRESH = 60

export type Backend = {
	ordered: (name: string) -> any,
	plain: (name: string) -> any,
}

export type Info = { name: string, town: string, level: number, car: any? }
export type Row = { id: number, name: string, town: string, level: number, car: any?, avg: number, n: number, place: number }

export type Ratings = typeof(setmetatable(
	{} :: {
		backend: Backend?,
		clock: () -> number,
		mem: { [string]: { [string]: any } },
		memOrdered: { [string]: { [string]: number } },
		cache: { [string]: any },
	},
	Ratings
))

-- clock: seconds (os.time), for the cache.
function Ratings.new(backend: Backend?, clock: () -> number): Ratings
	return setmetatable({ backend = backend, clock = clock, mem = {}, memOrdered = {}, cache = {} }, Ratings)
end

-- A town's score for the ranking: the weighted average, out of 5.
function Ratings.score(sum: number, n: number): number
	return (sum + Ratings.PRIOR_N * Ratings.PRIOR_AVG) / (n + Ratings.PRIOR_N)
end

function Ratings._get(self: Ratings, store: string, key: string): any
	local b = self.backend
	if not b then
		return (self.mem[store] or {})[key]
	end
	local ok, v = pcall(function()
		return b.plain(store):GetAsync(key)
	end)
	return if ok then v else nil
end

function Ratings._set(self: Ratings, store: string, key: string, value: any)
	local b = self.backend
	if not b then
		self.mem[store] = self.mem[store] or {}
		self.mem[store][key] = value
		return
	end
	pcall(function()
		b.plain(store):SetAsync(key, value)
	end)
end

function Ratings._update(self: Ratings, store: string, key: string, fn: (any) -> any): any
	local b = self.backend
	if not b then
		self.mem[store] = self.mem[store] or {}
		local v = fn(self.mem[store][key])
		if v ~= nil then
			self.mem[store][key] = v
		end
		return self.mem[store][key]
	end
	local out = nil
	local ok = pcall(function()
		b.plain(store):UpdateAsync(key, function(old)
			local v = fn(old)
			out = if v ~= nil then v else old
			return v
		end)
	end)
	return if ok then out else nil
end

function Ratings._rank(self: Ratings, week: string, owner: number, score: number)
	local name = `TownStars_{week}`
	local value = math.round(score * 1000)
	local b = self.backend
	if not b then
		self.memOrdered[name] = self.memOrdered[name] or {}
		self.memOrdered[name][tostring(owner)] = value
		return
	end
	pcall(function()
		b.ordered(name):SetAsync(tostring(owner), value)
	end)
end

-- Rates owner's town this week: "rated", or why not ("self", "bad", "limit", "no").
-- info: the town's details for the boards and the Hall of Fame.
function Ratings.rate(self: Ratings, week: string, viewer: number, owner: number, stars: number, info: Info): string
	if viewer == owner then
		return "self"
	end
	if type(stars) ~= "number" or stars ~= math.floor(stars) or stars < 1 or stars > 5 then
		return "bad"
	end
	-- How many towns the viewer has rated this week.
	local result = "no"
	local key = tostring(owner)
	local mine = self:_update(`TownRaters_{week}`, tostring(viewer), function(old: any): any
		local v = if type(old) == "table" then old else { towns = {} }
		v.towns = v.towns or {}
		if v.towns[key] == nil then
			local n = 0
			for _ in v.towns do
				n += 1
			end
			if n >= Ratings.PER_WEEK then
				result = "limit"
				return nil
			end
		end
		v.towns[key] = stars
		return v
	end)
	if result == "limit" or type(mine) ~= "table" then
		return if result == "limit" then "limit" else "no"
	end
	local town = self:_update(`TownRates_{week}`, key, function(old: any): any
		local v = if type(old) == "table" then old else { sum = 0, n = 0, by = {} }
		v.by = v.by or {}
		local was = v.by[tostring(viewer)]
		if was == stars then
			return nil
		end
		if was then
			v.sum += stars - was
		else
			v.sum += stars
			v.n += 1
		end
		v.by[tostring(viewer)] = stars
		return v
	end)
	if type(town) ~= "table" then
		return "no"
	end
	self:_rank(week, owner, Ratings.score(town.sum, town.n))
	self:_set("TownRateInfo_v1", key, { name = info.name, town = info.town, level = info.level, car = info.car })
	self.cache[`top:{week}`] = nil
	return "rated"
end

-- A town's stars this week: { avg, n, mine } (mine: the viewer's own stars, or nil).
function Ratings.stars(self: Ratings, week: string, viewer: number, owner: number): { avg: number, n: number, mine: number? }
	local v = self:_get(`TownRates_{week}`, tostring(owner))
	if type(v) ~= "table" or (v.n or 0) <= 0 then
		return { avg = 0, n = 0, mine = nil }
	end
	return { avg = v.sum / v.n, n = v.n, mine = (v.by or {})[tostring(viewer)] }
end

-- The week's best towns, best first (cached for a minute).
function Ratings.top(self: Ratings, week: string, count: number?): { Row }
	local want = count or Ratings.TOP
	local key = `top:{week}`
	local c = self.cache[key]
	local now = self.clock()
	if c and now - c.at < FRESH and c.count >= want then
		return table.move(c.value, 1, math.min(want, #c.value), 1, {})
	end
	local fetch = math.max(want, Ratings.TOP)
	local ids: { { id: number, score: number } } = {}
	local b = self.backend
	local name = `TownStars_{week}`
	if b then
		local ok, page = pcall(function()
			return b.ordered(name):GetSortedAsync(false, fetch):GetCurrentPage()
		end)
		if ok and page then
			for _, e in page do
				local id = tonumber(e.key)
				if id then
					table.insert(ids, { id = id, score = e.value })
				end
			end
		end
	else
		local board: { [string]: number } = self.memOrdered[name] or {}
		for k, v in board do
			table.insert(ids, { id = tonumber(k) :: number, score = v })
		end
		table.sort(ids, function(a, c2)
			if a.score ~= c2.score then
				return a.score > c2.score
			end
			return a.id < c2.id
		end)
	end
	local out: { Row } = {}
	for _, e in ids do
		local info = self:_get("TownRateInfo_v1", tostring(e.id))
		local v = self:_get(`TownRates_{week}`, tostring(e.id))
		if type(info) == "table" and type(v) == "table" and (v.n or 0) > 0 then
			table.insert(out, {
				id = e.id,
				name = tostring(info.name or "Driver"),
				town = tostring(info.town or "My Town"),
				level = tonumber(info.level) or 1,
				car = info.car,
				avg = v.sum / v.n,
				n = v.n,
				place = #out + 1,
			})
		end
		if #out >= fetch then
			break
		end
	end
	self.cache[key] = { at = now, value = out, count = fetch }
	return table.move(out, 1, math.min(want, #out), 1, {})
end

-- Takes a Hall of Fame prize: the gems for place (1-3) in week, once (0 when already taken or no
-- prize). Kept in "TownPrizes_v1" (by player: the weeks paid).
function Ratings.claimPrize(self: Ratings, week: string, userId: number, place: number): number
	local gems = Ratings.PRIZES[place] or 0
	if gems <= 0 then
		return 0
	end
	local paid = false
	local v = self:_update("TownPrizes_v1", tostring(userId), function(old: any): any
		local t = if type(old) == "table" then old else {}
		if t[week] then
			return nil
		end
		t[week] = place
		-- Only the last few weeks are kept.
		local weeks = {}
		for k in t do
			table.insert(weeks, k)
		end
		table.sort(weeks)
		for i = 1, #weeks - 8 do
			t[weeks[i]] = nil
		end
		paid = true
		return t
	end)
	return if paid and type(v) == "table" then gems else 0
end

-- The Hall of Fame: last week's top three.
function Ratings.hall(self: Ratings, lastWeek: string): { Row }
	return self:top(lastWeek, Ratings.HALL)
end

return Ratings
