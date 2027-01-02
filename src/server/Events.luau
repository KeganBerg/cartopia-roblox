--!strict
-- The weekly events and the monthly championship on the server (rules and every number in
-- shared/EventDefs; the menu is client/Panels/Events, the board Social > Leaderboards > Events).
--
-- Each player's progress lives in the "Events_v1" DataStore under "u_<user id>":
--   w        this week:  { key, counts = { stat = n }, cars = { [model] = true }, paid = { [i] = true } }
--   m        this month: { key, counts, days = { [day] = true }, fromWeeks, weeks = { [week] = true }, paid }
--   trophies every trophy won: { k = theme id or "void", g = grade 1..4, at = week or month key, p = place }
--   titles   event titles kept for good; champ = { text, til } a champion title for a while
--   trophy / title  what they show (a trophies index; a title, "" for none)
--   ranks    the past weeks and months already looked up for a prize: { [key] = place or 0 }
--   reveal   trophies won but not shown yet (the reveal pop-up), oldest first
-- Counts come in through Events.count from wherever the thing happens (server/QuestHooks, the town's
-- changes, the drive and drift trackers); the week's points are worked out from the counts, and
-- every point a week gains is added to the month too. Points go up on two OrderedDataStores,
-- "EventPts_W_<week>" and "EventPts_M_<month>", with each row's name/trophy/title in "EventInfo".
-- A week's or month's places are paid once it's over (+ GRACE seconds, so last-minute points land),
-- the next time the player is in a server.
-- Without DataStores (tests, the emulator) everything lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Defs = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("EventDefs"))
		else (require :: any)("../shared/EventDefs")
) :: any

local Events = {}
Events.__index = Events

Events.STORE = "Events_v1"
-- Seconds between two writes of a player's points to the boards (and of their record).
Events.WRITE_GAP = 60
-- Seconds after a week or month ends before its places are paid.
Events.GRACE = 300
-- Seconds a board read is kept.
Events.FRESH = 60
-- How long champion titles last: the week (month) after the win.
Events.CHAMP_WEEK = 7 * 86400
Events.CHAMP_MONTH = 31 * 86400
-- Most of one count a single call may add (a cheat or a bug can't jump a week in one go).
Events.MAX_STEP = { driftSec = 30, miles = 2, snowHits = 3, luckyRolls = 100, collects = 50 }

local STATS = Defs.stats()

export type Mods = {
	now: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	write: (key: string, value: any) -> boolean,
	-- The ordered boards: set a value, and the top n { id, value } best first (nil if it failed).
	setPoints: (board: string, userId: number, value: number) -> (),
	top: (board: string, n: number) -> { { id: number, value: number } }?,
	setInfo: (userId: number, info: any) -> (),
	getInfo: (userId: number) -> any,
	-- Pays a gift (Daily Rewards' shape: bucks, rolls, crate, potion). False if it couldn't.
	pay: (userId: number, gift: any, tag: string) -> boolean,
	aura: (userId: number, id: string) -> boolean,
	car: ((userId: number, monthKey: string) -> boolean)?,
	-- Something the player sees changed (their record, a new title): refresh them.
	changed: ((userId: number) -> ())?,
	toast: ((userId: number, text: string) -> ())?,
	-- Anything counted (the crews' missions count the same things: server/CrewMissions).
	counted: ((userId: number, stat: string, n: number) -> ())?,
}

export type Events = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		names: { [number]: string },
		dirty: { [number]: number },
		wrote: { [number]: number },
		cache: { [string]: { at: number, rows: any } },
	},
	Events
))

function Events.new(mods: Mods): Events
	return setmetatable({ mods = mods, recs = {}, names = {}, dirty = {}, wrote = {}, cache = {} }, Events)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

local function num(v: any): number
	return if type(v) == "number" and v == v and v >= 0 and v < 1e12 then math.floor(v) else 0
end

local function counts(raw: any): { [string]: number }
	local out = {}
	if type(raw) == "table" then
		for k, v in raw do
			if type(k) == "string" and STATS[k] then
				out[k] = num(v)
			end
		end
	end
	return out
end

local function set(raw: any, max: number?): { [string]: boolean }
	local out, n = {}, 0
	if type(raw) == "table" then
		for k, v in raw do
			if (type(k) == "string" or type(k) == "number") and v then
				out[k] = true
				n += 1
				if max and n >= max then
					break
				end
			end
		end
	end
	return out
end

-- Titles whose words changed when the big city was renamed (it was Meridian until 2026-12-26):
-- players who'd won one keep it, reading as it does now.
local RENAMED: { [string]: string } = {
	["Hero of Meridian"] = "Hero of Velora",
	["King of Meridian"] = "King of Velora",
}

-- A clean record from whatever the store held, rolled on to the week and month of t.
function Events.clean(raw: any, t: number): any
	raw = if type(raw) == "table" then raw else {}
	local wk, mk = Defs.weekKey(t), Defs.monthKey(t)
	local w = if type(raw.w) == "table" and raw.w.key == wk then raw.w else {}
	local m = if type(raw.m) == "table" and raw.m.key == mk then raw.m else {}
	local rec: any = {
		w = { key = wk, counts = counts(w.counts), cars = set(w.cars, 64), paid = set(w.paid) },
		m = { key = mk, counts = counts(m.counts), days = set(m.days, 31), fromWeeks = num(m.fromWeeks), weeks = set(m.weeks, 6), paid = set(m.paid) },
		trophies = {},
		titles = {},
		ranks = {},
		reveal = {},
	}
	if type(raw.trophies) == "table" then
		for _, tr in raw.trophies do
			if type(tr) == "table" and type(tr.k) == "string" and type(tr.g) == "number" and tr.g >= 1 and tr.g <= 4 then
				table.insert(rec.trophies, { k = tr.k, g = math.floor(tr.g), at = tostring(tr.at or ""), p = num(tr.p) })
			end
		end
	end
	if type(raw.titles) == "table" then
		for _, s in raw.titles do
			local now = RENAMED[s] or s
			if type(now) == "string" and #now <= 40 and not table.find(rec.titles, now) then
				table.insert(rec.titles, now)
			end
		end
	end
	if type(raw.ranks) == "table" then
		for k, v in raw.ranks do
			if type(k) == "string" then
				rec.ranks[k] = num(v)
			end
		end
	end
	if type(raw.reveal) == "table" then
		for _, r in raw.reveal do
			if type(r) == "number" and rec.trophies[r] then
				table.insert(rec.reveal, r)
			end
		end
	end
	if type(raw.champ) == "table" and type(raw.champ.text) == "string" and num(raw.champ.til) > t then
		rec.champ = { text = raw.champ.text, til = num(raw.champ.til) }
	end
	rec.trophy = if type(raw.trophy) == "number" and rec.trophies[raw.trophy] then raw.trophy else nil
	rec.title = if type(raw.title) == "string" and #raw.title <= 40 then RENAMED[raw.title] or raw.title else nil
	return rec
end

-- Reads the player's record (once per visit). Returns false if the store failed.
function Events.load(self: Events, userId: number, name: string?): boolean
	if name then
		self.names[userId] = name
	end
	if self.recs[userId] then
		return true
	end
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	self.recs[userId] = Events.clean(raw, self.mods.now())
	self:_today(userId)
	return true
end

function Events.loaded(self: Events, userId: number): boolean
	return self.recs[userId] ~= nil
end

-- Keeps the record on the week and month that are on now (a player online over midnight Sunday).
function Events._roll(self: Events, userId: number): any
	local rec = self.recs[userId]
	if not rec then
		return nil
	end
	local t = self.mods.now()
	if rec.w.key ~= Defs.weekKey(t) or rec.m.key ~= Defs.monthKey(t) then
		self:save(userId, true)
		local fresh = Events.clean(rec, t)
		self.recs[userId] = fresh
		rec = fresh
		self:_today(userId)
	end
	return rec
end

-- Counts today as a day played this month.
function Events._today(self: Events, userId: number)
	local rec = self.recs[userId]
	local day = os.date("!%Y-%m-%d", self.mods.now()) :: string
	if rec and not rec.m.days[day] then
		rec.m.days[day] = true
		local n = 0
		for _ in rec.m.days do
			n += 1
		end
		rec.m.counts.days = n
		self.dirty[userId] = self.dirty[userId] or self.mods.now()
	end
end

-- The week's and month's points.
function Events.points(self: Events, userId: number): (number, number)
	local rec = self.recs[userId]
	if not rec then
		return 0, 0
	end
	local th = Defs.themeAt(self.mods.now())
	local w = Defs.points(th.objectives, rec.w.counts)
	return w, rec.m.fromWeeks + Defs.points(Defs.MONTH.objectives, rec.m.counts, true)
end

-- How many steps of stat's objectives (this week's theme and the month's) are done.
function Events._steps(th: any, rec: any, stat: string): number
	local n = 0
	for _, ob in th.objectives do
		if ob.stat == stat then
			n += (Defs.progress(ob, rec.w.counts[stat] or 0, Defs.STEP_POINTS))
		end
	end
	for _, ob in Defs.MONTH.objectives do
		if ob.stat == stat then
			n += (Defs.progress(ob, rec.m.counts[stat] or 0, Defs.MONTH_STEP_POINTS))
		end
	end
	return n
end

-- Something happened: n more of stat. car: the car a race was won in (for "different cars").
-- Pays any milestone reached. Returns the points gained this week.
function Events.count(self: Events, userId: number, stat: string, n: number?, car: string?): number
	if not STATS[stat] and stat ~= "winCar" then
		return 0
	end
	local rec = self:_roll(userId)
	if not rec then
		return 0
	end
	self:_today(userId)
	local th = Defs.themeAt(self.mods.now())
	local before = Defs.points(th.objectives, rec.w.counts)
	local by = math.max(0, math.floor(tonumber(n) or 1))
	local cap = Events.MAX_STEP[stat]
	if cap then
		by = math.min(by, cap)
	end
	if by > 0 and self.mods.counted then
		self.mods.counted(userId, stat, by)
	end
	if stat == "winCar" then
		if type(car) ~= "string" or #car > 64 or rec.w.cars[car] then
			return 0
		end
		rec.w.cars[car] = true
		stat, by = "winCars", 1
	end
	if by <= 0 then
		return 0
	end
	local monthBefore = Defs.points(Defs.MONTH.objectives, rec.m.counts, true)
	local stepsBefore = Events._steps(th, rec, stat)
	rec.w.counts[stat] = (rec.w.counts[stat] or 0) + by
	rec.m.counts[stat] = (rec.m.counts[stat] or 0) + by
	local after = Defs.points(th.objectives, rec.w.counts)
	local gained = after - before
	-- A step done (not just the +5 past the last one): say so, with the points it paid.
	local got = gained + Defs.points(Defs.MONTH.objectives, rec.m.counts, true) - monthBefore
	if got > 0 and Events._steps(th, rec, stat) > stepsBefore and self.mods.toast then
		self.mods.toast(userId, `🔥 +{got} event points! Tap 🔥 to see your rewards`)
	end
	if gained > 0 then
		rec.m.fromWeeks += gained
		-- 2,000 points in a week counts once toward the month's "weekly events" objective.
		if after >= 2000 and not rec.m.weeks[rec.w.key] then
			rec.m.weeks[rec.w.key] = true
			rec.m.counts.weeks2k = (rec.m.counts.weeks2k or 0) + 1
		end
	end
	self.dirty[userId] = self.dirty[userId] or self.mods.now()
	self:_milestones(userId)
	return gained
end

-- A visit to someone's town: each town counts once a day.
function Events.visit(self: Events, userId: number, host: number): number
	local rec = self.recs[userId]
	if not rec or host == userId then
		return 0
	end
	local key = `{host}:{os.date("!%Y-%m-%d", self.mods.now())}`
	rec.visited = rec.visited or {}
	if rec.visited[key] then
		return 0
	end
	rec.visited[key] = true
	return self:count(userId, "visits", 1)
end

-- Pays every milestone the player has reached and not been paid for.
function Events._milestones(self: Events, userId: number)
	local rec = self.recs[userId]
	local t = self.mods.now()
	local th = Defs.themeAt(t)
	local wp, mp = self:points(userId)
	local paidAny = false
	local function pay(list: any, got: number, paid: any, tag: string)
		for i, ms in list do
			if got >= ms.at and not paid[i] then
				paid[i] = true
				paidAny = true
				if ms.gift then
					self.mods.pay(userId, ms.gift, `{tag}-{i}`)
				elseif ms.title then
					local text = if ms.title == "theme" then th.title else ms.title
					if not table.find(rec.titles, text) then
						table.insert(rec.titles, text)
					end
					rec.title = text
					if self.mods.toast then
						self.mods.toast(userId, `🏷️ New title: {text}!`)
					end
				elseif ms.aura then
					self.mods.aura(userId, th.aura)
					if self.mods.toast then
						self.mods.toast(userId, `✨ New aura: {th.auraName}!`)
					end
				elseif ms.car then
					-- (Not paid yet if it couldn't be given now, e.g. the town not open: tried again later.)
					if self.mods.car and not self.mods.car(userId, rec.m.key, false) then
						paid[i] = nil
					end
				end
			end
		end
	end
	pay(Defs.WEEK_MILESTONES, wp, rec.w.paid, `ev-{rec.w.key}`)
	pay(Defs.MONTH_MILESTONES, mp, rec.m.paid, `evm-{rec.m.key}`)
	if paidAny then
		-- Paid: write now, so a crash can't pay it twice.
		self:save(userId, true)
		if self.mods.changed then
			self.mods.changed(userId)
		end
	end
end

-- What a row on the boards shows of this player.
function Events.info(self: Events, userId: number): any
	local rec = self.recs[userId]
	local tr = rec and rec.trophy and rec.trophies[rec.trophy]
	return {
		name = self.names[userId] or "Player",
		trophy = if tr then Defs.trophyId(tr.k, tr.g) else nil,
		title = if rec then self:titleOf(userId) else nil,
	}
end

-- The title they show: their pick, else an active champion title, else their newest.
function Events.titleOf(self: Events, userId: number): string?
	local rec = self.recs[userId]
	if not rec then
		return nil
	end
	local champ = rec.champ and rec.champ.til > self.mods.now() and rec.champ.text or nil
	if rec.title == "" then
		return nil
	end
	if rec.title and (table.find(rec.titles, rec.title) or rec.title == champ) then
		return rec.title
	end
	return champ or rec.titles[#rec.titles]
end

-- Writes the record and the boards (at most once a WRITE_GAP unless now).
function Events.save(self: Events, userId: number, now: boolean?)
	local rec = self.recs[userId]
	if not rec then
		return
	end
	local t = self.mods.now()
	if not now and (not self.dirty[userId] or t - (self.wrote[userId] or 0) < Events.WRITE_GAP) then
		return
	end
	self.dirty[userId] = nil
	self.wrote[userId] = t
	self.mods.write(keyOf(userId), rec)
	local wp, mp = self:points(userId)
	if wp > 0 then
		self.mods.setPoints(`EventPts_W_{rec.w.key}`, userId, wp)
	end
	if mp > 0 then
		self.mods.setPoints(`EventPts_M_{rec.m.key}`, userId, mp)
	end
	self.mods.setInfo(userId, self:info(userId))
end

function Events.leave(self: Events, userId: number)
	if self.recs[userId] then
		self:save(userId, true)
	end
	self.recs[userId] = nil
	self.dirty[userId] = nil
	self.wrote[userId] = nil
	self.names[userId] = nil
end

-- A board's rows, best first, with names and trophies: { id, value, name, trophy, title }.
function Events.board(self: Events, board: string): { any }?
	local t = self.mods.now()
	local c = self.cache[board]
	if c and t - c.at < Events.FRESH then
		return c.rows
	end
	local top = self.mods.top(board, Defs.TOP)
	if not top then
		return if c then c.rows else nil
	end
	local rows = {}
	for _, e in top do
		if e.value > 0 then
			local info = if self.recs[e.id] then self:info(e.id) else self.mods.getInfo(e.id)
			info = if type(info) == "table" then info else {}
			table.insert(rows, { id = e.id, value = e.value, name = info.name or "Player", trophy = info.trophy, title = info.title })
		end
	end
	self.cache[board] = { at = t, rows = rows }
	return rows
end

-- Pays last week's and last month's places, once each, when they're over. Returns the trophies won.
function Events.claimPlaces(self: Events, userId: number): number
	local rec = self:_roll(userId)
	if not rec then
		return 0
	end
	local t = self.mods.now()
	local won = 0
	local function check(key: string, ended: number, board: string, ranks: any, kind: string, champFor: number)
		if rec.ranks[key] ~= nil or t < ended + Events.GRACE then
			return
		end
		local rows = self:board(board)
		if not rows then
			return -- try again later
		end
		local place = 0
		for i, r in rows do
			if r.id == userId then
				place = i
				break
			end
		end
		rec.ranks[key] = place
		local prize = if place > 0 then Defs.prizeFor(ranks, place) else nil
		if prize then
			table.insert(rec.trophies, { k = kind, g = prize.grade, at = key, p = place })
			table.insert(rec.reveal, #rec.trophies)
			-- A first trophy goes on show at once; a better one replaces it.
			local cur = rec.trophy and rec.trophies[rec.trophy]
			if not cur or prize.grade >= cur.g then
				rec.trophy = #rec.trophies
			end
			if prize.bucks > 0 then
				self.mods.pay(userId, { bucks = prize.bucks }, `evr-{key}`)
			end
			-- The month's #1: the month's car in its champion paint.
			if kind == "void" and place == 1 and self.mods.car then
				self.mods.car(userId, key, true)
			end
			if prize.title then
				rec.champ = { text = prize.title, til = t + champFor }
				rec.title = nil
			end
			won += 1
		end
		self:save(userId, true)
	end
	local lastWeek = Defs.lastWeekKey(t)
	local wStart = Defs.weekStart(t)
	check(lastWeek, wStart, `EventPts_W_{lastWeek}`, Defs.WEEK_RANKS, Defs.themeAt(wStart - 1).id, Events.CHAMP_WEEK)
	local lastMonth = Defs.lastMonthKey(t)
	local d = os.date("!*t", t) :: any
	local mStart = os.time({ year = d.year, month = d.month, day = 1, hour = 0, min = 0, sec = 0 })
	check(lastMonth, mStart, `EventPts_M_{lastMonth}`, Defs.MONTH_RANKS, "void", Events.CHAMP_MONTH)
	if won > 0 and self.mods.changed then
		self.mods.changed(userId)
	end
	return won
end

-- Gives a one-of-a-kind trophy won outside the events (EventDefs.SPECIAL: the Catacombs' Iron
-- Skull and Hellfire, the Top Town Trophy), once, and puts it on show; with title, that title too
-- (kept, and worn). Its own prize card shows them (no reveal pop-up).
function Events.award(self: Events, userId: number, kind: string, title: string?): boolean
	local rec = self:_roll(userId)
	if not rec or not Defs.SPECIAL[kind] then
		return false
	end
	if title and not table.find(rec.titles, title) then
		table.insert(rec.titles, title)
		rec.title = title
		self.dirty[userId] = self.dirty[userId] or self.mods.now()
		self:save(userId, true)
		if self.mods.changed then
			self.mods.changed(userId)
		end
	end
	for _, tr in rec.trophies do
		if tr.k == kind then
			return true
		end
	end
	table.insert(rec.trophies, { k = kind, g = 4, at = Defs.SPECIAL[kind].at, p = 0 })
	rec.trophy = #rec.trophies
	self.dirty[userId] = self.dirty[userId] or self.mods.now()
	self:save(userId, true)
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return true
end

-- Gives a title won outside the events (shared/Fireworks: "Class of 2027" for watching a New
-- Year's Eve show), once: kept and worn. False if the record isn't loaded; true if it's theirs.
function Events.giveTitle(self: Events, userId: number, title: string): boolean
	local rec = self:_roll(userId)
	if not rec or title == "" or #title > 40 then
		return false
	end
	if table.find(rec.titles, title) then
		return true
	end
	table.insert(rec.titles, title)
	rec.title = title
	self.dirty[userId] = self.dirty[userId] or self.mods.now()
	self:save(userId, true)
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return true
end

-- Shows a trophy (index into trophies, nil for none) and a title ("" for none, nil for automatic).
function Events.equip(self: Events, userId: number, trophy: any, title: any): (boolean, string?)
	local rec = self.recs[userId]
	if not rec then
		return false, "not loaded"
	end
	if trophy ~= nil and (type(trophy) ~= "number" or not rec.trophies[trophy]) then
		return false, "no such trophy"
	end
	if title ~= nil and type(title) ~= "string" then
		return false, "no such title"
	end
	local champ = rec.champ and rec.champ.til > self.mods.now() and rec.champ.text or nil
	if type(title) == "string" and title ~= "" and not table.find(rec.titles, title) and title ~= champ then
		return false, "no such title"
	end
	rec.trophy = trophy
	rec.title = title
	self.dirty[userId] = self.dirty[userId] or self.mods.now()
	self:save(userId, true)
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return true
end

-- The reveal pop-up was shown: drop the trophies it showed.
function Events.seen(self: Events, userId: number)
	local rec = self.recs[userId]
	if rec and #rec.reveal > 0 then
		rec.reveal = {}
		self.dirty[userId] = self.dirty[userId] or self.mods.now()
	end
end

-- Everything the Events menu shows.
function Events.state(self: Events, userId: number): any
	local rec = self:_roll(userId)
	if not rec then
		return nil
	end
	local t = self.mods.now()
	local th = Defs.themeAt(t)
	local wp, mp = self:points(userId)
	local paidW, paidM = {}, {}
	for i in rec.w.paid do
		table.insert(paidW, i)
	end
	for i in rec.m.paid do
		table.insert(paidM, i)
	end
	local reveal = {}
	for _, i in rec.reveal do
		table.insert(reveal, i)
	end
	return {
		now = t,
		theme = th.id,
		week = rec.w.key,
		weekEnds = Defs.weekStart(t) + Defs.WEEK,
		month = rec.m.key,
		monthEnds = Defs.monthEnd(t),
		w = { points = wp, counts = rec.w.counts, paid = paidW },
		m = { points = mp, counts = rec.m.counts, paid = paidM },
		trophies = rec.trophies,
		trophy = rec.trophy,
		titles = rec.titles,
		champ = if rec.champ and rec.champ.til > t then rec.champ.text else nil,
		title = self:titleOf(userId),
		reveal = reveal,
	}
end

-- Roblox: DataStores, the player's attributes ("EventTrophy", "EventTitle") and the head title.
function Events.roblox(mods: { pay: any, aura: any, car: any?, toast: any?, counted: any? }): Events
	local DataStoreService = game:GetService("DataStoreService")
	local Players = game:GetService("Players")
	local store, info = nil, nil
	pcall(function()
		store = DataStoreService:GetDataStore(Events.STORE)
		info = DataStoreService:GetDataStore("EventInfo")
	end)
	local ordered: { [string]: any } = {}
	local function board(name: string): any
		if not ordered[name] then
			local ok, s = pcall(function()
				return DataStoreService:GetOrderedDataStore(name)
			end)
			ordered[name] = if ok then s else false
		end
		return ordered[name] or nil
	end
	local self: Events
	self = Events.new({
		now = os.time,
		read = function(key: string): any
			if not store then
				return nil
			end
			local ok, v = pcall(function()
				return (store :: any):GetAsync(key)
			end)
			if not ok then
				return false
			end
			return v
		end,
		write = function(key: string, value: any): boolean
			if not store then
				return true
			end
			local ok = pcall(function()
				(store :: any):SetAsync(key, value)
			end)
			return ok
		end,
		setPoints = function(name: string, userId: number, value: number)
			local b = board(name)
			if b then
				pcall(function()
					b:SetAsync(tostring(userId), value)
				end)
			end
		end,
		top = function(name: string, n: number): any
			local b = board(name)
			if not b then
				return {}
			end
			local ok, page = pcall(function()
				return b:GetSortedAsync(false, n):GetCurrentPage()
			end)
			if not ok then
				return nil
			end
			local out = {}
			for _, e in page do
				local id = tonumber(e.key)
				if id and type(e.value) == "number" then
					table.insert(out, { id = id, value = e.value })
				end
			end
			return out
		end,
		setInfo = function(userId: number, v: any)
			if info then
				pcall(function()
					(info :: any):SetAsync(tostring(userId), v)
				end)
			end
		end,
		getInfo = function(userId: number): any
			if not info then
				return nil
			end
			local ok, v = pcall(function()
				return (info :: any):GetAsync(tostring(userId))
			end)
			return if ok then v else nil
		end,
		pay = mods.pay,
		aura = mods.aura,
		car = mods.car,
		toast = mods.toast,
		counted = mods.counted,
		changed = function(userId: number)
			local p = Players:GetPlayerByUserId(userId)
			if p then
				Events.show(self, p)
			end
		end,
	})
	return self
end

-- Puts the player's shown trophy and title on them (attributes the clients draw: client/EventBadge).
function Events.show(self: Events, player: Player)
	local rec = self.recs[player.UserId]
	if not rec then
		return
	end
	local tr = rec.trophy and rec.trophies[rec.trophy]
	player:SetAttribute("EventTrophy", if tr then Defs.trophyId(tr.k, tr.g) else nil)
	player:SetAttribute("EventTitle", self:titleOf(player.UserId))
	-- Every trophy they've won, best first (one-of-a-kind ones, then by grade, newest first), for
	-- the Trophy Case in their home (client/HomeView): "id,id,...", at most 12.
	local all = {}
	for i, t in rec.trophies do
		table.insert(all, { id = Defs.trophyId(t.k, t.g), special = Defs.SPECIAL[t.k] ~= nil, g = t.g, i = i })
	end
	table.sort(all, function(a, b)
		if a.special ~= b.special then
			return a.special
		elseif a.g ~= b.g then
			return a.g > b.g
		end
		return a.i > b.i
	end)
	local ids = {}
	for i = 1, math.min(#all, 12) do
		table.insert(ids, all[i].id)
	end
	player:SetAttribute("EventTrophies", if #ids > 0 then table.concat(ids, ",") else nil)
	local wp = self:points(player.UserId)
	player:SetAttribute("EventPoints", wp)
end

return Events
