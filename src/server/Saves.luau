--!strict
-- Player saves in a DataStore, with session locking so two servers never write the same town.
--
-- Each key holds { save = <the web game's SaveState>, lock = { job, at } | nil, version, receipts, seen, boosts }.
-- boosts: the Robux boosts' seconds left (server/Boosts), written with the receipts for the same reason.
-- receipts: the Robux purchases (PurchaseIds) already in this save, written in the same UpdateAsync
-- as the save itself, so a purchase is either in both or in neither (see Purchases). seen: when the
-- save was last written, which is about when the player was last here. Loading
-- takes the lock in the same UpdateAsync that reads the save; every write checks this server still
-- holds it, and releasing clears it. A lock that hasn't been refreshed for LOCK_TTL seconds belongs
-- to a server that crashed, so it can be taken over at once. A fresher one is waited on: a player is
-- only ever in one server, so a server that still has their lock after TAKE_AFTER seconds, without
-- writing once in that time, crashed too, and its lock is taken over then.
--
-- The DataStore, job id and clock are passed in, so the tests can run this outside Studio.

local Saves = {}
Saves.__index = Saves

-- Roblox's warn, or print where there's none (the tests run in plain Luau).
local warn: (...any) -> () = (warn :: any) or print

Saves.LOCK_TTL = 30 * 60
-- A save still locked by the server the player just left (its last write, which lets the lock go,
-- is often a moment behind them) is tried again every RETRY_WAIT seconds, for about 50 in all.
-- (Every 6 seconds before 2026-12-09, which added up to 6-12 s to a quick rejoin.)
Saves.RETRIES = 26
Saves.RETRY_WAIT = 2
-- A lock seen unchanged for this long while its player waits is a crashed server's (as ProfileStore's
-- SESSION_STEAL). Before, that player was kicked, and kept out until LOCK_TTL: up to half an hour.
-- If that server is alive after all, its next write finds the lock gone and leaves the save alone.
Saves.TAKE_AFTER = 40
-- A write that the DataStore turns down (throttled, or a hiccup) is tried again a couple of times:
-- a leaving player's last write is the one that lets their lock go, and if it's lost they can't
-- get back in on another server until the lock goes stale (LOCK_TTL).
-- So the last write goes on being tried, less and less often, for RELEASE_FOR seconds.
Saves.WRITE_TRIES = 3
Saves.WRITE_WAIT = 2
Saves.RELEASE_FOR = 120
Saves.RELEASE_WAIT_MAX = 16

export type Record = { save: any?, lock: { job: string, at: number }?, version: number?, receipts: { string }?, seen: number?, boosts: any? }
export type Store = {
	UpdateAsync: (self: any, key: string, fn: (old: Record?) -> Record?) -> any,
	GetAsync: ((self: any, key: string) -> any)?,
}
-- What this version's saves are made of (Saves.carry): each key it writes, with true, or for a table
-- the same again for what's inside it, or a function saying whether it knows an id in there.
export type Knows = { [string]: any }
export type Options = { store: Store, job: string, now: () -> number, wait: ((seconds: number) -> ())?, knows: { save: Knows?, boosts: Knows? }? }

export type Saves = typeof(setmetatable(
	{} :: { knows: { save: Knows?, boosts: Knows? }, store: Store, job: string, now: () -> number, wait: (number) -> (), held: { [string]: boolean }, seen: { [string]: number }, writes: { [string]: number }, releasing: { [string]: number }, boosts: { [string]: any } },
	Saves
))

function Saves.new(opts: Options): Saves
	return setmetatable({
		store = opts.store,
		knows = opts.knows or {},
		job = opts.job,
		now = opts.now,
		wait = opts.wait or function(s: number)
			task.wait(s)
		end,
		held = {},
		seen = {},
		writes = {},
		releasing = {},
		boosts = {},
	}, Saves)
end

local function keyOf(userId: number): string
	return `town_{userId}`
end

-- Servers keep running the version they started with, so a player can hop from a newer one to an
-- older one. What the newer one saved that this one has never heard of isn't in the town it writes
-- back: this returns new with those parts of old put back in. Something this version does know, and
-- left out, stays out: it was cleared.
function Saves.carry(new: any, old: any, knows: Knows?): any
	if not knows or type(new) ~= "table" or type(old) ~= "table" then
		return new
	end
	local out = table.clone(new)
	for key, was in old do
		local known = knows[key]
		if known == nil then
			if out[key] == nil then
				out[key] = was
			end
		elseif type(known) == "table" then
			out[key] = if out[key] == nil then was else Saves.carry(out[key], was, known)
		elseif type(known) == "function" and type(was) == "table" and type(out[key]) == "table" then
			local inside = table.clone(out[key])
			for id, v in was do
				if inside[id] == nil and not known(id) then
					inside[id] = v
				end
			end
			out[key] = inside
		end
	end
	return out
end

-- The job a Studio play test holds locks as (server/init). A Studio test is often stopped or
-- closed without saving, which left its lock behind and kept the owner out of the live game
-- ("still open on another server") for up to LOCK_TTL. So a live server takes a Studio lock over
-- at once; the Studio test then can't write (it no longer holds the lock) and the live copy wins.
Saves.STUDIO_JOB = "studio"

local function lockedByOther(self: Saves, record: Record?): boolean
	local lock = record and record.lock
	if lock == nil or lock.job == self.job then
		return false
	end
	if lock.job == Saves.STUDIO_JOB then
		return false
	end
	return self.now() - lock.at < Saves.LOCK_TTL
end

-- Why a load failed: another server holds the lock, or the DataStore itself failed. "off" is a
-- DataStore that will never answer (Studio without API access, or an unpublished place), so it
-- isn't retried.
export type LoadError = { reason: "locked" | "failed" | "off", message: string }

local function isOff(err: string): boolean
	return string.find(err, "API Services", 1, true) ~= nil
		or string.find(err, "403", 1, true) ~= nil
		or string.find(err, "must publish", 1, true) ~= nil
end

-- Takes the lock and returns the save (nil for a new player) and its receipts. When it can't, it errors with a
-- LoadError, and the caller should not give the player a blank town that would overwrite theirs.
function Saves.load(self: Saves, userId: number): (any?, { string })
	local key = keyOf(userId)
	local failure: LoadError = { reason = "locked", message = "locked by another server" }
	-- The lock being waited on, and since when it has looked like that (a write in between moves its `at`).
	local waitJob: string?, waitAt: number?, waitSince = nil, nil, 0
	for attempt = 1, Saves.RETRIES do
		-- Back on the server they just left, with that visit's last write still being tried: it has to
		-- land first, or this would open the town from before it.
		if self.releasing[key] then
			if attempt < Saves.RETRIES then
				self.wait(Saves.RETRY_WAIT)
			end
			continue
		end
		local busy = false
		local save: any? = nil
		local seen: number? = nil
		local receipts: { string } = {}
		local boosts: any = nil
		local ok, err = pcall(function()
			self.store:UpdateAsync(key, function(old: Record?): Record?
				if lockedByOther(self, old) then
					local lock = (old :: Record).lock :: { job: string, at: number }
					if lock.job ~= waitJob or lock.at ~= waitAt then
						waitJob, waitAt, waitSince = lock.job, lock.at, self.now()
					end
					-- (Never by a Studio test: the owner may well be playing the live game meanwhile.)
					if self.job == Saves.STUDIO_JOB or self.now() - waitSince < Saves.TAKE_AFTER then
						busy = true
						return nil -- leave it untouched
					end
				end
				busy = false
				local record: Record = old or { version = 0 }
				record.lock = { job = self.job, at = self.now() }
				save = record.save
				seen = record.seen
				receipts = record.receipts or {}
				boosts = record.boosts
				return record
			end)
		end)
		if ok and not busy then
			self.tries = self.tries or {}
			;(self.tries :: any)[key] = attempt
			self.held[key] = true
			self.seen[key] = seen
			self.boosts[key] = boosts
			local fixed = Saves._repair(self, key, save, seen)
			if fixed then
				save = fixed
				self.seen[key] = nil
			end
			return save, receipts
		end
		if ok then
			failure = { reason = "locked", message = `{key} is locked by another server` }
		else
			local message = tostring(err)
			failure = { reason = if isOff(message) then "off" else "failed", message = `loading {key}: {message}` }
			if failure.reason == "off" then
				break
			end
		end
		if attempt < Saves.RETRIES then
			self.wait(Saves.RETRY_WAIT)
		end
	end
	error(failure)
end

-- 2026-12-09, about 05:26 to 06:00 UTC (#215, undone in #221): a town that waited too long to
-- open was left as the blank starting town, and that blank town could be saved over the real one.
-- A save written in that window that is behind the last one written before it (a lower level, or
-- fewer cars) gets that earlier save back, from the DataStore's own version history. Roblox only
-- (the tests' stores have no ListVersionsAsync). Once repaired it's written as usual, so a later
-- load is past the window and leaves it alone.
Saves.BAD_FROM = 1796793600 -- 2026-12-09 05:20 UTC (s)
Saves.BAD_UNTIL = 1796803200 -- 2026-12-09 08:00 UTC (s)
-- Roblox keeps one version per key per UTC hour, holding that hour's LAST write, so the 05:00 hour's
-- version may already be the blank town: the save comes from a version made before 05:00.
Saves.GOOD_BEFORE = 1796792400 -- 2026-12-09 05:00 UTC (s)

local function behind(now: any, before: any): boolean
	if type(before) ~= "table" then
		return false
	end
	if type(now) ~= "table" then
		return true
	end
	local lvNow, lvBefore = tonumber(now.level) or 1, tonumber(before.level) or 1
	local carsNow = if type(now.cars) == "table" then #now.cars else 0
	local carsBefore = if type(before.cars) == "table" then #before.cars else 0
	return lvBefore > lvNow or carsBefore > carsNow
end
Saves._behind = behind

function Saves._repair(self: Saves, key: string, save: any, seen: number?): any?
	local store = self.store :: any
	local okHas, list = pcall(function(): any
		return store.ListVersionsAsync
	end)
	if not okHas or list == nil then
		return nil
	end
	if not seen or seen < Saves.BAD_FROM or seen > Saves.BAD_UNTIL then
		return nil
	end
	local ok, found = pcall(function(): any
		-- The newest version made before the window's hour.
		local pages = store:ListVersionsAsync(key, if (getfenv(1) :: any).Enum then (getfenv(1) :: any).Enum.SortDirection.Descending else "Descending", nil, Saves.GOOD_BEFORE * 1000, 10)
		for _, v in pages:GetCurrentPage() do
			if not v.IsDeleted then
				local record = store:GetVersionAsync(key, v.Version)
				if type(record) == "table" and type(record.save) == "table" then
					return record.save
				end
			end
		end
		return nil
	end)
	if not ok then
		warn(`[Cartopia] checking {key}'s history: {found}`)
		return nil
	end
	if found and behind(save, found) then
		warn(`[Cartopia] {key}: put back the save from before 2026-12-09 05:00 UTC (level {found.level})`)
		return found
	end
	return nil
end

-- Writes the save and refreshes the lock (release = true lets it go). Returns false without
-- writing when this server no longer holds the lock, e.g. another server took it over after this
-- one stalled; that server's copy is the real one now. receipts, when given, replaces the stored list.
function Saves.write(self: Saves, userId: number, save: any, release: boolean?, receipts: { string }?, boosts: any?): boolean
	local key = keyOf(userId)
	if not self.held[key] then
		return false
	end
	-- (A write made while the last one is still being tried takes its place, so it lets the lock go too.)
	release = release or self.releasing[key] ~= nil
	-- Each write's number: a retry gives way to any newer write, which carries a newer town.
	local seq = (self.writes[key] or 0) + 1
	self.writes[key] = seq
	local wrote = false
	local ok, err
	local started, pause, attempt = self.now(), Saves.WRITE_WAIT, 0
	if release then
		self.releasing[key] = seq
	end
	while true do
		attempt += 1
		if attempt > 1 and self.writes[key] ~= seq then
			if self.releasing[key] == seq then
				self.releasing[key] = nil
			end
			return false
		end
		ok, err = pcall(function()
			self.store:UpdateAsync(key, function(old: Record?): Record?
				local lock = old and old.lock
				if not lock or lock.job ~= self.job then
					wrote = false
					return nil
				end
				wrote = true
				local record = old :: Record
				record.save = Saves.carry(save, record.save, self.knows.save)
				record.version = (record.version or 0) + 1
				record.seen = self.now()
				if receipts then
					record.receipts = receipts
				end
				if boosts then
					record.boosts = Saves.carry(boosts, record.boosts, self.knows.boosts)
				end
				record.lock = if release then nil else { job = self.job, at = self.now() }
				return record
			end)
		end)
		if ok or (attempt >= Saves.WRITE_TRIES and not (release and self.now() - started < Saves.RELEASE_FOR)) then
			break
		end
		self.wait(pause)
		if release then
			pause = math.min(pause * 2, Saves.RELEASE_WAIT_MAX)
		end
	end
	if self.releasing[key] == seq then
		self.releasing[key] = nil
	end
	if not ok then
		warn(`[Cartopia] saving {key} failed: {err}`)
		return false
	end
	if not wrote or release then
		self.held[key] = nil
	end
	return wrote
end

-- The Robux boosts (server/Boosts) saved with the record the last load read (nil for none).
function Saves.boostsOf(self: Saves, userId: number): any?
	return self.boosts[keyOf(userId)]
end

-- Lets this server's lock on a save go without writing it (a save that couldn't be opened).
function Saves.release(self: Saves, userId: number)
	local key = keyOf(userId)
	self.held[key] = nil
	self.store:UpdateAsync(key, function(old: Record?): Record?
		if old and old.lock and old.lock.job == self.job then
			old.lock = nil
			return old
		end
		return nil
	end)
end

-- How many reads the last load of this player's save took (1 when it wasn't locked).
function Saves.triesOf(self: Saves, userId: number): number?
	local t = (self :: any).tries
	return if t then t[keyOf(userId)] else nil
end

-- When the save loaded last was written before (the clock's units), or nil for a new player or
-- an older save: how long they were away, for the welcome back.
function Saves.lastSeen(self: Saves, userId: number): number?
	return self.seen[keyOf(userId)]
end

-- Reads a player's save without taking its lock (nil for a player who never played), for showing
-- their town to visitors while they're away (server/AwayTowns). Never written back.
-- A plain GetAsync: no UpdateAsync, no lock, nothing written, ever.
function Saves.peek(self: Saves, userId: number): any?
	local store = self.store :: any
	local record = store:GetAsync(keyOf(userId))
	return if type(record) == "table" then record.save else nil
end

function Saves.holds(self: Saves, userId: number): boolean
	return self.held[keyOf(userId)] == true
end

return Saves
