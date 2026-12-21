--!strict
-- Top Towns (Kegan's rework, 2026-12-14): every town earns Town Points on its own, from its level,
-- its buildings' levels, its cars (rarer cars count for more), Golden Keys and Side Quests (POINTS,
-- CAR_POINTS). Each week's towns are ranked by the points they GAINED that week, plus the week's
-- social points: stars from visitors, different players who came to visit, and towns they rated.
-- Last week's top ten win PRIZES (paid once, when the owner is here), and the top three stand in
-- the Hall of Fame on the hub (client/HallOfFame).
--
-- Rate My Town stays as it was: players visiting someone's town give it 1 to 5 stars, once a week
-- per town (they can change their stars that week). Each star is worth POINTS.star to the town.
-- (Ratings.score, the weighted star average from before the rework, is kept for the old boards.)
--
-- A town's week is a DataStore "TownWeek_<week>" (by owner: base = their Town Points when first
-- seen that week, now = their Town Points now, stars received, visitors and who, towns rated), and
-- the week's ranking an OrderedDataStore "TownPoints_<week>" (by owner: the week's points).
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
-- How deep the board is read to find a town's place (the rest show as "100+").
Ratings.DEPTH = 100

-- Town Points (Kegan's OK, 2026-12-14): what each thing is worth.
Ratings.POINTS = {
	level = 100, -- each town level
	building = 10, -- each building level (a level 4 building is 40)
	key = 150, -- each Golden Key found
	quest = 250, -- each Side Quest finished
	star = 20, -- each star visitors give the town this week
	visitor = 50, -- each different player who visits this week
	rated = 40, -- each town the owner rates this week
}
-- Each different car model owned, by its rarity (shared/RollOdds tier names; everyday cars Common,
-- gem cars Legendary).
Ratings.CAR_POINTS = {
	Common = 5,
	Uncommon = 10,
	Rare = 25,
	Epic = 60,
	Legendary = 150,
	Mythic = 400,
	Celestial = 1000,
	Divine = 2500,
	Ethereal = 5000,
}

-- Last week's prizes by place ("OP" table, Kegan's OK 2026-12-14), paid once a week. bucks: gems;
-- car: a car given (or carBucks gems if they own it already); crates: free crates by crate id;
-- title: the "Town of the Week" title over their head for the week. 1st also keeps (Kegan
-- 2026-12-21) the Town Crown aura (RollOdds.SECRET_AURAS), the Top Town Trophy (EventDefs.SPECIAL)
-- and the "Top Town Champion" title (server/Events titles), each given once for good.
export type Prize = { bucks: number, car: string?, carBucks: number?, crates: { [string]: number }?, title: boolean?, aura: string?, trophy: string?, keep: string? }
local REST: Prize = { bucks = 750, car = "hover", carBucks = 750, crates = { gold = 2 } }
Ratings.PRIZES = {
	{ bucks = 5000, car = "singularity", carBucks = 5000, crates = { diamond = 3 }, title = true, aura = "towncrown", trophy = "toptown", keep = "Top Town Champion" },
	{ bucks = 3000, car = "prism", carBucks = 3000, crates = { diamond = 2 } },
	{ bucks = 2000, car = "orbita", carBucks = 2000, crates = { diamond = 1 } },
	REST,
	REST,
	REST,
	REST,
	REST,
	REST,
	REST,
} :: { Prize }
-- Every other town that gained at least JOIN_POINTS last week gets JOIN (taking part). Off (nil)
-- until Kegan OKs it; proposed: 1,000 points for a Gold Crate and 100 gems.
Ratings.JOIN_POINTS = 1000
Ratings.JOIN = nil :: Prize?
Ratings.PAID = #Ratings.PRIZES
local FRESH = 60
-- A town's own points are written at most once a minute (the social ones at once).
local WRITE_GAP = 60

export type Backend = {
	ordered: (name: string) -> any,
	plain: (name: string) -> any,
}

export type Info = { name: string, town: string, level: number, car: any? }
export type Row = { id: number, name: string, town: string, level: number, car: any?, points: number, place: number }
-- What a town's Town Points are made of (Ratings.parts).
export type Parts = { level: number, buildings: number, cars: number, carPoints: number, keys: number, quests: number }
export type Week = { base: number?, now: number?, stars: number?, visitors: number?, by: { [string]: boolean }?, rated: number? }

export type Ratings = typeof(setmetatable(
	{} :: {
		backend: Backend?,
		clock: () -> number,
		mem: { [string]: { [string]: any } },
		memOrdered: { [string]: { [string]: number } },
		cache: { [string]: any },
		last: { [number]: { at: number, key: string } },
		seen: { [string]: boolean },
	},
	Ratings
))

-- clock: seconds (os.time), for the cache.
function Ratings.new(backend: Backend?, clock: () -> number): Ratings
	return setmetatable({ backend = backend, clock = clock, mem = {}, memOrdered = {}, cache = {}, last = {}, seen = {} }, Ratings)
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

function Ratings._rank(self: Ratings, week: string, owner: number, points: number)
	local name = `TownPoints_{week}`
	local value = math.max(0, math.floor(points))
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
	self:_set("TownRateInfo_v1", key, { name = info.name, town = info.town, level = info.level, car = info.car })
	-- The town's stars and the rater's towns rated count for this week's points.
	local sum = town.sum
	self:_week(week, owner, function(w: Week)
		w.stars = sum
	end)
	local rated = 0
	for _ in mine.towns do
		rated += 1
	end
	self:_week(week, viewer, function(w: Week)
		w.rated = rated
	end)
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

-- A town's Town Points from its parts.
function Ratings.townPoints(p: Parts): number
	local P = Ratings.POINTS
	return p.level * P.level + p.buildings * P.building + p.carPoints + p.keys * P.key + p.quests * P.quest
end

-- The points for a garage: each different model once, by its rarity name (rarityOf: model -> a
-- CAR_POINTS name, or nil for Common). Returns how many different models and their points.
function Ratings.carPoints(models: { string }, rarityOf: (string) -> string?): (number, number)
	local seen: { [string]: boolean } = {}
	local n, pts = 0, 0
	for _, m in models do
		if type(m) == "string" and not seen[m] then
			seen[m] = true
			n += 1
			pts += Ratings.CAR_POINTS[rarityOf(m) or "Common"] or Ratings.CAR_POINTS.Common
		end
	end
	return n, pts
end

-- A town's points this week (from its TownWeek record).
function Ratings.weekPoints(w: Week?): number
	if type(w) ~= "table" then
		return 0
	end
	local P = Ratings.POINTS
	local gain = if w.base and w.now then math.max(0, w.now - w.base) else 0
	return gain + (w.stars or 0) * P.star + (w.visitors or 0) * P.visitor + (w.rated or 0) * P.rated
end

-- Changes a town's week record and puts its new points on the board. Returns the record.
function Ratings._week(self: Ratings, week: string, owner: number, fn: (Week) -> ()): Week?
	local w = self:_update(`TownWeek_{week}`, tostring(owner), function(old: any): any
		local v = if type(old) == "table" then old else {}
		fn(v)
		return v
	end)
	if type(w) == "table" then
		self:_rank(week, owner, Ratings.weekPoints(w))
		self.cache[`top:{week}`] = nil
	end
	return w
end

-- Puts a town's own Town Points on this week's board (on save): the first time it's seen in a week
-- they're its base. force skips the once-a-minute limit. Returns the week's record, or nil if
-- nothing was written.
function Ratings.progress(self: Ratings, week: string, owner: number, points: number, info: Info, force: boolean?): Week?
	if owner <= 0 then
		return nil
	end
	local key = `{week}:{points}:{info.name}:{info.town}:{info.level}`
	local now = self.clock()
	local last = self.last[owner]
	if last and last.key == key then
		return nil
	end
	if last and not force and now - last.at < WRITE_GAP and string.sub(last.key, 1, #week + 1) == week .. ":" then
		return nil
	end
	self.last[owner] = { at = now, key = key }
	self:_set("TownRateInfo_v1", tostring(owner), { name = info.name, town = info.town, level = info.level, car = info.car })
	return self:_week(week, owner, function(w: Week)
		if w.base == nil then
			w.base = points
		end
		w.now = points
	end)
end

-- A player has been visiting owner's town: a new visitor this week counts for the town. True if
-- they were new.
function Ratings.visit(self: Ratings, week: string, owner: number, viewer: number): boolean
	if viewer == owner or viewer <= 0 or owner <= 0 then
		return false
	end
	local k = `{week}:{owner}:{viewer}`
	if self.seen[k] then
		return false
	end
	self.seen[k] = true
	local fresh = false
	self:_week(week, owner, function(w: Week)
		w.by = w.by or {}
		local by = w.by :: { [string]: boolean }
		if not by[tostring(viewer)] then
			by[tostring(viewer)] = true
			w.visitors = (w.visitors or 0) + 1
			fresh = true
		end
	end)
	return fresh
end

-- A town's week: { points, visitors } (0s before anything happened).
function Ratings.mine(self: Ratings, week: string, owner: number): { points: number, visitors: number }
	local w = self:_get(`TownWeek_{week}`, tostring(owner))
	return { points = Ratings.weekPoints(w), visitors = if type(w) == "table" then w.visitors or 0 else 0 }
end

-- The week's board as { id, points } best first, up to DEPTH (cached for a minute).
function Ratings._sorted(self: Ratings, week: string): { { id: number, points: number } }
	local key = `top:{week}`
	local c = self.cache[key]
	local now = self.clock()
	if c and now - c.at < FRESH then
		return c.value
	end
	local ids: { { id: number, points: number } } = {}
	local b = self.backend
	local name = `TownPoints_{week}`
	if b then
		local ok, page = pcall(function()
			return b.ordered(name):GetSortedAsync(false, Ratings.DEPTH):GetCurrentPage()
		end)
		if ok and page then
			for _, e in page do
				local id = tonumber(e.key)
				if id and (tonumber(e.value) or 0) > 0 then
					table.insert(ids, { id = id, points = e.value })
				end
			end
		else
			-- Not cached: try again next time.
			return ids
		end
	else
		local board: { [string]: number } = self.memOrdered[name] or {}
		for k, v in board do
			if v > 0 then
				table.insert(ids, { id = tonumber(k) :: number, points = v })
			end
		end
		table.sort(ids, function(a, c2)
			if a.points ~= c2.points then
				return a.points > c2.points
			end
			return a.id < c2.id
		end)
		while #ids > Ratings.DEPTH do
			table.remove(ids)
		end
	end
	self.cache[key] = { at = now, value = ids, rows = {} }
	return ids
end

-- A town's place on the week's board (1 = best), or nil if it isn't in the top DEPTH.
function Ratings.place(self: Ratings, week: string, owner: number): number?
	for i, e in self:_sorted(week) do
		if e.id == owner then
			return i
		end
	end
	return nil
end

-- The week's best towns, best first, with their details.
function Ratings.top(self: Ratings, week: string, count: number?): { Row }
	local want = count or Ratings.TOP
	local ids = self:_sorted(week)
	local c = self.cache[`top:{week}`]
	local rows: { [number]: Row } = if c then c.rows else {}
	local out: { Row } = {}
	for i, e in ids do
		if i > want then
			break
		end
		local row = rows[e.id]
		if not row or row.points ~= e.points then
			local info = self:_get("TownRateInfo_v1", tostring(e.id))
			info = if type(info) == "table" then info else {}
			row = {
				id = e.id,
				name = tostring(info.name or "Driver"),
				town = tostring(info.town or "My Town"),
				level = tonumber(info.level) or 1,
				car = info.car,
				points = e.points,
				place = i,
			}
			rows[e.id] = row :: Row
		end
		local r = table.clone(row :: Row)
		r.place = i
		table.insert(out, r)
	end
	return out
end

-- The prize for a place (nil past PAID).
function Ratings.prizeOf(place: number): Prize?
	return Ratings.PRIZES[place]
end

-- Takes last week's prize for place (1-PAID, or 0 for taking part) in week, once: the prize, or nil when it was already
-- taken or there's no prize. Kept in "TownPrizes_v1" (by player: the weeks paid).
function Ratings.claimPrize(self: Ratings, week: string, userId: number, place: number): Prize?
	local prize: Prize? = if place == 0 then Ratings.JOIN else Ratings.PRIZES[place]
	if not prize then
		return nil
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
	return if paid and type(v) == "table" then prize else nil
end

-- The Hall of Fame: last week's top three.
function Ratings.hall(self: Ratings, lastWeek: string): { Row }
	return self:top(lastWeek, Ratings.HALL)
end

return Ratings
