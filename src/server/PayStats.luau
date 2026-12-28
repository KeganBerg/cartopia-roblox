--!strict
-- What players really earn an hour at each level (Kegan, 2026-12-28: tune the pay with facts, not
-- estimates). Each server counts the coins its towns earn and spend and the time played, by level
-- (shared/PaySample), and adds them to one DataStore entry a day ("PayStats_v1", key "2026-12-28")
-- every few minutes and as it shuts down. No names or ids are kept, it never touches a player's
-- save, and admins aren't counted (they can give themselves coins). Read it with
-- tools/perf/paystats.luau. init.server hands it its store and clock, so tests/paysample can run it.

local PayStats = {}
PayStats.__index = PayStats

PayStats.STORE = "PayStats_v1"
PayStats.EVERY = 300 -- seconds between saves
PayStats.STEP = 10 -- seconds between counts of the time played

export type Deps = {
	sample: any, -- shared/PaySample
	store: any?, -- the DataStore; none in Studio, where nothing is kept
	skip: (userId: number) -> boolean, -- not counted (admins)
	clock: () -> number, -- seconds, for lengths of time
	date: () -> number, -- the time now, unix seconds
	warn: (string) -> (),
}

function PayStats.new(deps: Deps)
	return setmetatable({ deps = deps, rows = {}, paidAt = {}, last = deps.clock(), saved = deps.clock() }, PayStats)
end

-- One change to a player's town (Towns.onChange).
function PayStats.changed(self: any, userId: number, before: any, after: any)
	if (before.coins == after.coins and before.stats == after.stats) or self.deps.skip(userId) then
		return
	end
	if self.deps.sample.change(self.rows, before, after) then
		self.paidAt[userId] = self.deps.clock()
	end
end

-- The time since the last count, for every player whose town is open (their level, by user id).
-- Saves when it's time to.
function PayStats.count(self: any, levels: { [number]: number })
	local Sample = self.deps.sample
	local now = self.deps.clock()
	local dt = math.min(now - self.last, 60)
	self.last = now
	for userId, level in levels do
		local key = Sample.key(level)
		if key and not self.deps.skip(userId) then
			Sample.put(self.rows, key, "seconds", dt)
			local at = self.paidAt[userId]
			if at and now - at < Sample.BUSY then
				Sample.put(self.rows, key, "busy", dt)
			end
		end
	end
	for userId in self.paidAt do
		if levels[userId] == nil then
			self.paidAt[userId] = nil
		end
	end
	if now - self.saved >= PayStats.EVERY then
		self.saved = now
		self:keep()
	end
end

-- Adds what's been counted to the day's. What couldn't be kept waits for the next time.
function PayStats.keep(self: any)
	local Sample, store = self.deps.sample, self.deps.store
	local mine = self.rows
	self.rows = {}
	if not store or next(mine) == nil then
		return
	end
	local ok, err = pcall(function()
		store:UpdateAsync(Sample.day(self.deps.date()), function(old: any)
			return Sample.merge(old, mine)
		end)
	end)
	if not ok then
		self.rows = Sample.merge(self.rows, mine)
		self.deps.warn(`[Cartopia] what players earned wasn't kept: {err}`)
	end
end

return PayStats
