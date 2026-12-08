--!strict
-- The hub's two top-car stages (client/HubShow): the highest-PI car in the whole game and the
-- highest-PI car among the players in this server, from real saves.
--
-- In Roblox the game's board is an OrderedDataStore "TopCar_v1" (key: user id, value: their best
-- car's PI), with the car itself (its look, name and owner) in the DataStore "TopCarInfo_v1".
-- A player's row is written when their town saves and their best car changed. The board's top is
-- read at most once a minute. Without DataStores (tests, the emulator) it lives in memory.

local TopCars = {}
TopCars.__index = TopCars

local ORDERED = "TopCar_v1"
local INFO = "TopCarInfo_v1"
local FRESH = 60
-- The car's look, as the Meet and the Hall of Fame carry it (client Thumb.carModel).
local LOOK = { "model", "color", "finish", "stripe", "hat", "mods", "panels", "trim", "skin", "modSkin" }

export type Entry = { id: number, name: string, carName: string, pi: number, car: { [string]: any } }
export type Backend = {
	ordered: (name: string) -> any,
	plain: (name: string) -> any,
}
export type TopCars = typeof(setmetatable(
	{} :: {
		backend: Backend?,
		clock: () -> number,
		mem: { [number]: number },
		memInfo: { [number]: Entry },
		last: { [number]: string },
		cache: { at: number, entry: Entry? }?,
	},
	TopCars
))

function TopCars.new(backend: Backend?, clock: () -> number): TopCars
	return setmetatable({ backend = backend, clock = clock, mem = {}, memInfo = {}, last = {}, cache = nil }, TopCars)
end

-- A player's best car (highest PI) from their save, or nil with no cars. pi: a car's PI;
-- nameOf: a model id's display name.
function TopCars.entryOf(userId: number, name: string, save: any, pi: (any) -> number, nameOf: (string) -> string): Entry?
	local best, bestPi = nil, -1
	for _, c in (if type(save) == "table" then save.cars else nil) or {} do
		if type(c) == "table" and type(c.model) == "string" then
			local ok, p = pcall(pi, c)
			if ok and type(p) == "number" and p > bestPi then
				best, bestPi = c, p
			end
		end
	end
	if not best then
		return nil
	end
	local look = {}
	for _, k in LOOK do
		look[k] = best[k]
	end
	local ok, carName = pcall(nameOf, best.model)
	return {
		id = userId,
		name = name,
		carName = if ok and type(carName) == "string" then carName else best.model,
		pi = math.floor(bestPi),
		car = look,
	}
end

-- The best of some entries: highest PI, then the lower user id (so it doesn't flicker on ties).
function TopCars.pick(list: { Entry? }): Entry?
	local top: Entry? = nil
	for _, e in list do
		if e and (not top or e.pi > top.pi or (e.pi == top.pi and e.id < top.id)) then
			top = e
		end
	end
	return top
end

-- Puts a player's best car on the game's board (on save), only when it changed.
function TopCars.record(self: TopCars, e: Entry?)
	if not e or e.id <= 0 then
		return
	end
	local key = `{e.pi}:{e.name}:{e.carName}:{e.car.color}:{e.car.finish}:{e.car.skin}`
	if self.last[e.id] == key then
		return
	end
	self.last[e.id] = key
	local b = self.backend
	if not b then
		self.mem[e.id] = e.pi
		self.memInfo[e.id] = e
	else
		pcall(function()
			b.plain(INFO):SetAsync(tostring(e.id), e)
		end)
		pcall(function()
			b.ordered(ORDERED):SetAsync(tostring(e.id), e.pi)
		end)
	end
	-- A new best shows at once rather than at the next read.
	local c = self.cache
	if c then
		c.entry = if c.entry and c.entry.id == e.id then e else TopCars.pick({ c.entry, e })
	end
end

-- The game's top car (cached for a minute), or nil when nobody's on the board yet.
function TopCars.top(self: TopCars): Entry?
	local now = self.clock()
	local c = self.cache
	if c and now - c.at < FRESH then
		return c.entry
	end
	local entry: Entry? = nil
	local b = self.backend
	if not b then
		local best, bestPi = nil, -1
		for id, p in self.mem do
			if p > bestPi or (p == bestPi and best and id < best) then
				best, bestPi = id, p
			end
		end
		entry = if best then self.memInfo[best] else nil
	else
		local ok, page = pcall(function()
			return b.ordered(ORDERED):GetSortedAsync(false, 1):GetCurrentPage()
		end)
		local first = ok and page and page[1]
		if first then
			local got, info = pcall(function()
				return b.plain(INFO):GetAsync(first.key)
			end)
			if got and type(info) == "table" and type(info.car) == "table" then
				entry = info :: any
			elseif c then
				-- A failed read keeps what we had.
				entry = c.entry
			end
		elseif c then
			entry = c.entry
		end
	end
	self.cache = { at = now, entry = entry }
	return entry
end

-- What the hub shows: { game = Entry?, server = Entry? }. The game's top is never below this
-- server's (a new record shows before the board is read again).
function TopCars.show(self: TopCars, online: { Entry? }): { game: Entry?, server: Entry? }
	local server = TopCars.pick(online)
	return { game = TopCars.pick({ self:top(), server }), server = server }
end

return TopCars
