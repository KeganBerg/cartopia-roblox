--!strict
-- Lucky Roll on the server (the odds are shared/RollOdds): each player's stash of free rolls,
-- their potions and timers, the roll itself, and what a pull gives.
--
--   * A roll every 30 seconds in the game (up to 200 saved), a Lucky Potion on the first visit of
--     each day, potions from goal chests, level ups and drops (see RollOdds).
--   * Rolling needs a roll; a new car goes into the town's garage, a car they already have pays
--     back 5% of its price.
--   * Anyone pulling Legendary or better gives the whole server x2 luck for 3 minutes, with a
--     shout-out.
--
-- Each player's record is kept in its own DataStore key, read on join and written on leave (and
-- every few minutes). Without DataStores (tests, the emulator) it lives in memory.

local RollOdds = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RollOdds"))
	else (require :: any)("../shared/RollOdds")) :: any

local Rolls = {}
Rolls.__index = Rolls

export type Record = {
	rolls: number, -- in the stash
	total: number, -- ever rolled (every 10th is a bonus roll)
	potions: { [string]: number }, -- not drunk yet
	ends: { [string]: number }, -- when a drunk timed potion runs out (os.time)
	miracle: number, -- rolls left on a drunk Miracle Potion
	heavenly: number, -- rolls left on a drunk Heavenly Potion
	day: number?, -- the last day (days since the epoch) their daily Lucky Potion was given
	-- Their rarest pull ever, of any kind: a roll that beats it is the only one the machine
	-- celebrates (`best` on the roll). kind is "cars", "skins" or "auras"; variant a car's finish.
	best: { model: string, x: number, kind: string?, variant: string? }?,
	tick: number, -- seconds played toward the next roll
	dry: number, -- rolls in a row with nothing Epic or rarer (the Lucky Meter)
	login: number, -- days in a row played (counting today)
	auras: { [string]: number }, -- auras rolled (how many of each)
	aura: string?, -- the one worn
	gold: number, -- rolls in a row with no Legendary-or-rarer car (the Gold Meter)
	jackpot: number, -- rolls in a row with no Divine or Ethereal car (the Jackpot Meter)
	played: number, -- seconds played, for Rookie Luck (counted only up to ROOKIE_SECONDS)
	raceDay: number?, -- the day of the race-win potions below
	raceWins: number, -- Lucky Potions from race wins that day
	paid: { [string]: number }, -- Robux luck-pack potions already put in `potions` (claimPaid)
	dice: number, -- Lucky Dice bought (RollOdds.DICE, in order; 0 = none)
	speed: number, -- Roll Speed upgrades bought (RollOdds.SPEEDS, in order)
}

export type Grant = { dupe: boolean, coins: number?, bucks: number?, color: string? }

export type Mods = {
	now: () -> number, -- seconds (os.time)
	rand: () -> number,
	load: (userId: number) -> any, -- the stored record, nil for none, or false if the store failed
	save: (userId: number, record: Record) -> (),
	level: (userId: number) -> number,
	-- Puts the car in the town, in its shiny finish if any (or pays the duplicate). nil if the
	-- town isn't open.
	grant: (userId: number, model: string, finish: string?) -> Grant?,
	-- Puts a skin in the town (or pays the duplicate). nil if the town isn't open.
	grantSkin: (userId: number, skin: string, tier: string) -> Grant?,
	-- Luck from outside the machine: Golden Keys, friends here, a hub event on.
	extras: ((userId: number) -> { keys: number?, keyMaster: boolean?, friends: number?, event: boolean? })?,
	-- The cars and skins from the roll the player owns now ("cars:<model>", "skins:<id>"), for
	-- Collector luck. Read when they join; what they roll after is added here.
	owned: ((userId: number) -> { string })?,
	-- A Legendary-or-better pull, for the shout-out and the board.
	shout: (userId: number, model: string, x: number, variant: string?) -> (),
	-- A Rare-or-better pull, for this week's rarest-pulls board.
	board: (userId: number, model: string, x: number, variant: string?) -> (),
	-- The stash or potions changed (for the HUD badge).
	changed: (userId: number, record: Record) -> (),
	-- Takes coins for a Lucky Dice or Roll Speed upgrade; false if they can't pay (the game shows
	-- them how to get more).
	spend: ((userId: number, coins: number, what: string) -> boolean)?,
}

export type Rolls = typeof(setmetatable(
	{} :: {
		mods: Mods,
		records: { [number]: Record },
		last: { [number]: number },
		serverUntil: number,
		dirty: { [number]: boolean },
		streak: { [number]: { n: number, at: number } },
		joined: { [number]: number },
		owned: { [number]: { [string]: boolean } },
	},
	Rolls
))

local function count(v: any, hi: number): number
	return if type(v) == "number" and v == v and v >= 0 then math.min(math.floor(v), hi) else 0
end

-- A stored record, cleaned (anything odd is dropped).
function Rolls.clean(raw: any): Record
	local t = if type(raw) == "table" then raw else {}
	local potions, ends = {}, {}
	for _, p in RollOdds.POTIONS do
		potions[p.id] = count(type(t.potions) == "table" and t.potions[p.id], 9999)
		if p.seconds and type(t.ends) == "table" and type(t.ends[p.id]) == "number" then
			ends[p.id] = t.ends[p.id]
		end
	end
	local auras = {}
	if type(t.auras) == "table" then
		for id, n in t.auras do
			if type(id) == "string" and RollOdds.tierOf(id, "auras") then
				local c = count(n, 1e9)
				if c > 0 then
					auras[id] = c
				end
			end
		end
	end
	local best = nil
	if type(t.best) == "table" and type(t.best.model) == "string" and type(t.best.x) == "number" then
		local kind = if type(t.best.kind) == "string" then t.best.kind else "cars"
		if table.find(RollOdds.KINDS, kind) and RollOdds.tierOf(t.best.model, kind) then
			best = { model = t.best.model, x = t.best.x, kind = kind, variant = if RollOdds.shiny(t.best.variant) then t.best.variant else nil }
		end
	end
	-- A record from when only cars counted: the rarest aura they've rolled may beat its best.
	-- (Event and secret auras are given, not rolled: their tiers have no odds.)
	if type(t.best) ~= "table" or t.best.kind == nil then
		for id in auras do
			local tier = RollOdds.tierOf(id, "auras")
			if tier.x > 0 and (not best or tier.x > best.x) then
				best = { model = id, x = tier.x, kind = "auras" }
			end
		end
	end
	return {
		rolls = count(t.rolls, RollOdds.MAX_ROLLS),
		total = count(t.total, 2 ^ 40),
		potions = potions,
		ends = ends,
		miracle = count(t.miracle, 99),
		heavenly = count(t.heavenly, 99),
		day = if type(t.day) == "number" then t.day else nil,
		best = best,
		tick = count(t.tick, RollOdds.ROLL_EVERY),
		dice = count(t.dice, #RollOdds.DICE),
		speed = count(t.speed, #RollOdds.SPEEDS),
		dry = count(t.dry, RollOdds.PITY),
		login = count(t.login, 9999),
		auras = auras,
		aura = if type(t.aura) == "string" and auras[t.aura] then t.aura else nil,
		gold = count(t.gold, RollOdds.GOLD_PITY),
		jackpot = count(t.jackpot, RollOdds.JACKPOT_PITY),
		-- A record from before Rookie Luck belongs to someone who has played already.
		played = if t.played == nil and raw ~= nil then RollOdds.ROOKIE_SECONDS else count(t.played, RollOdds.ROOKIE_SECONDS),
		raceDay = if type(t.raceDay) == "number" then t.raceDay else nil,
		raceWins = count(t.raceWins, RollOdds.RACE_POTIONS),
		paid = (function()
			local paid = {}
			for _, p in RollOdds.POTIONS do
				paid[p.id] = count(type(t.paid) == "table" and t.paid[p.id], 1e9)
			end
			return paid
		end)(),
	}
end

function Rolls.new(mods: Mods): Rolls
	return setmetatable({ mods = mods, records = {}, last = {}, serverUntil = 0, dirty = {}, streak = {}, joined = {}, owned = {} }, Rolls)
end

local function today(now: number): number
	return math.floor(now / 86400)
end

-- A player joins: their record is read (a new player starts with 10 rolls to try it).
-- Returns false if the store couldn't be read (they'll be tried again later).
function Rolls.join(self: Rolls, userId: number): boolean
	local raw = self.mods.load(userId)
	if raw == false then
		return false
	end
	local rec = Rolls.clean(raw)
	if raw == nil then
		rec.rolls = 10
	end
	self.records[userId] = rec
	self.joined[userId] = self.mods.now()
	local owned = {}
	local get = self.mods.owned
	if get then
		local ok, list = pcall(get, userId)
		if ok and type(list) == "table" then
			for _, key in list do
				if type(key) == "string" then
					owned[key] = true
				end
			end
		end
	end
	self.owned[userId] = owned
	self:_daily(userId)
	self.mods.changed(userId, rec)
	return true
end

-- The daily Lucky Potion, once per day (on join, or at midnight while playing).
function Rolls._daily(self: Rolls, userId: number)
	local rec = self.records[userId]
	local d = today(self.mods.now())
	if rec and rec.day ~= d then
		rec.login = if rec.day == d - 1 then rec.login + 1 else 1
		rec.day = d
		rec.potions.lucky += 1
		self.dirty[userId] = true
	end
end

function Rolls.has(self: Rolls, userId: number): boolean
	return self.records[userId] ~= nil
end

-- Writes a player's record (if it changed).
function Rolls.flush(self: Rolls, userId: number)
	local rec = self.records[userId]
	if rec and self.dirty[userId] then
		self.dirty[userId] = nil
		self.mods.save(userId, rec)
	end
end

function Rolls.leave(self: Rolls, userId: number)
	self:flush(userId)
	self.records[userId] = nil
	self.last[userId] = nil
	self.dirty[userId] = nil
	self.streak[userId] = nil
	self.joined[userId] = nil
	self.owned[userId] = nil
end

-- Time played: `dt` seconds for each player here. A roll every ROLL_EVERY seconds (less with
-- Roll Speed upgrades).
function Rolls.tick(self: Rolls, dt: number)
	for userId, rec in self.records do
		self:_daily(userId)
		if rec.played < RollOdds.ROOKIE_SECONDS then
			rec.played = math.min(RollOdds.ROOKIE_SECONDS, rec.played + dt)
			self.dirty[userId] = true
		end
		if rec.rolls >= RollOdds.MAX_ROLLS then
			rec.tick = 0
		else
			rec.tick += dt
			local every = RollOdds.rollEvery(rec.speed)
			local n = math.floor(rec.tick / every)
			if n > 0 then
				rec.tick -= n * every
				rec.rolls = math.min(RollOdds.MAX_ROLLS, rec.rolls + n)
				self.dirty[userId] = true
				self.mods.changed(userId, rec)
			end
		end
	end
end

-- Gives potions (level ups, goal chests). Returns false if the player isn't loaded.
function Rolls.give(self: Rolls, userId: number, id: string, n: number?): boolean
	local rec = self.records[userId]
	if not rec or not RollOdds.potion(id) then
		return false
	end
	rec.potions[id] += n or 1
	self.dirty[userId] = true
	self.mods.changed(userId, rec)
	return true
end

-- Gives an aura that isn't rolled (the weekly events' auras, RollOdds.EVENT_AURAS); a first aura
-- is worn straight away. Returns false if the player isn't loaded.
function Rolls.grantAura(self: Rolls, userId: number, id: string): boolean
	local rec = self.records[userId]
	if not rec or not RollOdds.tierOf(id, "auras") then
		return false
	end
	rec.auras[id] = (rec.auras[id] or 0) + 1
	if not rec.aura then
		rec.aura = id
	end
	self.dirty[userId] = true
	self.mods.changed(userId, rec)
	return true
end

-- Potions bought with Robux (server/Boosts keeps every one ever bought, by potion id, with the
-- town's save and its receipts): hands over the ones this record hasn't had yet. What was handed
-- over is kept in the same record as the potions, so each is given exactly once, even across
-- servers. Returns how many were given (0 if the player isn't loaded).
function Rolls.claimPaid(self: Rolls, userId: number, bought: { [string]: number }?): number
	local rec = self.records[userId]
	if not rec or type(bought) ~= "table" then
		return 0
	end
	local given = 0
	for _, p in RollOdds.POTIONS do
		local total = bought[p.id]
		if type(total) == "number" and total > (rec.paid[p.id] or 0) then
			local n = math.floor(total) - (rec.paid[p.id] or 0)
			rec.potions[p.id] = math.min(rec.potions[p.id] + n, 9999)
			rec.paid[p.id] = math.floor(total)
			given += n
		end
	end
	if given > 0 then
		self.dirty[userId] = true
		self:flush(userId)
		self.mods.changed(userId, rec)
	end
	return given
end

-- A race won: a Lucky Potion, up to RACE_POTIONS a day. Returns true if one was given.
function Rolls.raceWin(self: Rolls, userId: number): boolean
	local rec = self.records[userId]
	if not rec then
		return false
	end
	local d = today(self.mods.now())
	if rec.raceDay ~= d then
		rec.raceDay, rec.raceWins = d, 0
	end
	if rec.raceWins >= RollOdds.RACE_POTIONS then
		return false
	end
	rec.raceWins += 1
	return self:give(userId, "lucky")
end

-- How many different cars, skins and auras from the roll the player has (Collector luck).
function Rolls.collected(self: Rolls, userId: number): number
	local rec = self.records[userId]
	if not rec then
		return 0
	end
	local n = 0
	local owned: { [string]: boolean } = self.owned[userId] or {}
	for _ in owned do
		n += 1
	end
	for _ in rec.auras do
		n += 1
	end
	return n
end

-- Puts free rolls in the stash (the Advent Calendar), up to the stash's cap. Returns false if
-- the player isn't loaded.
function Rolls.addRolls(self: Rolls, userId: number, n: number): boolean
	local rec = self.records[userId]
	if not rec or type(n) ~= "number" or n <= 0 then
		return false
	end
	rec.rolls = math.min(RollOdds.MAX_ROLLS, rec.rolls + math.floor(n))
	self.dirty[userId] = true
	self.mods.changed(userId, rec)
	return true
end

-- Which potions are working right now.
function Rolls._active(self: Rolls, rec: Record): { [string]: boolean }
	local now = self.mods.now()
	local on = {}
	for _, p in RollOdds.POTIONS do
		if p.seconds then
			on[p.id] = (rec.ends[p.id] or 0) > now
		else
			on[p.id] = if p.id == "heavenly" then rec.heavenly > 0 else rec.miracle > 0
		end
	end
	return on
end

function Rolls.serverLuck(self: Rolls): boolean
	return self.serverUntil > self.mods.now()
end

-- The luck the player's next roll will have.
function Rolls.luckOf(self: Rolls, userId: number): any
	local rec = self.records[userId]
	if not rec then
		return nil
	end
	local bonus = (rec.total + 1) % RollOdds.BONUS_EVERY == 0
	local get = self.mods.extras
	local extra: any = if get then table.clone(get(userId) or {}) else {}
	extra.streak = self:streakOf(userId)
	extra.login = rec.login
	extra.aura = rec.aura
	extra.rookie = rec.played < RollOdds.ROOKIE_SECONDS
	extra.session = self.mods.now() - (self.joined[userId] or self.mods.now())
	extra.rolled = rec.total
	extra.collected = self:collected(userId)
	extra.dice = rec.dice
	return RollOdds.luck(self.mods.level(userId), self:_active(rec), bonus, self:serverLuck(), extra)
end

-- Rolls in a row so far (0 once STREAK_GAP has passed since the last).
function Rolls.streakOf(self: Rolls, userId: number): number
	local st = self.streak[userId]
	if not st or self.mods.now() - st.at > RollOdds.STREAK_GAP then
		return 0
	end
	return st.n
end

-- What the menu shows: the stash, potions, timers, luck and best pull.
function Rolls.info(self: Rolls, userId: number): any
	local rec = self.records[userId]
	if not rec then
		return nil
	end
	local now = self.mods.now()
	local left = {}
	for id, at in rec.ends do
		if at > now then
			left[id] = at - now
		end
	end
	if rec.played < RollOdds.ROOKIE_SECONDS then
		left.rookie = RollOdds.ROOKIE_SECONDS - rec.played
	end
	return {
		rolls = rec.rolls,
		max = RollOdds.MAX_ROLLS,
		nextIn = if rec.rolls >= RollOdds.MAX_ROLLS then nil else math.max(0, RollOdds.rollEvery(rec.speed) - rec.tick),
		every = RollOdds.rollEvery(rec.speed),
		dice = rec.dice,
		speed = rec.speed,
		total = rec.total,
		bonusIn = RollOdds.BONUS_EVERY - (rec.total % RollOdds.BONUS_EVERY),
		potions = table.clone(rec.potions),
		left = left,
		miracle = rec.miracle,
		heavenly = rec.heavenly,
		luck = self:luckOf(userId),
		server = if self:serverLuck() then self.serverUntil - now else nil,
		best = rec.best,
		level = self.mods.level(userId),
		dry = rec.dry,
		pity = RollOdds.PITY,
		gold = rec.gold,
		goldPity = RollOdds.GOLD_PITY,
		jackpot = rec.jackpot,
		jackpotPity = RollOdds.JACKPOT_PITY,
		rank = RollOdds.rankOfRolls(rec.total),
		rankTop = RollOdds.rankOfRolls(math.huge),
		rankIn = RollOdds.RANK_STEP - (rec.total % RollOdds.RANK_STEP),
		collected = self:collected(userId),
		raceLeft = if rec.raceDay == today(now) then RollOdds.RACE_POTIONS - rec.raceWins else RollOdds.RACE_POTIONS,
		streak = self:streakOf(userId),
		login = rec.login,
		auras = table.clone(rec.auras),
		aura = rec.aura,
	}
end

-- Crafts a potion from others (RollOdds.POTIONS craft: five Miracle Potions make a Heavenly
-- Potion). Returns true, or false and why: "unknown", "none" (not enough to craft), "not loaded".
function Rolls.craft(self: Rolls, userId: number, id: any): (boolean, string?)
	local rec = self.records[userId]
	if not rec then
		return false, "not loaded"
	end
	local p = type(id) == "string" and RollOdds.potion(id)
	if not p or not p.craft then
		return false, "unknown"
	end
	local from, n = p.craft.from, p.craft.n
	if (rec.potions[from] or 0) < n then
		return false, "none"
	end
	rec.potions[from] -= n
	rec.potions[p.id] = math.min((rec.potions[p.id] or 0) + 1, 9999)
	self.dirty[userId] = true
	self:flush(userId)
	self.mods.changed(userId, rec)
	return true, nil
end

-- Buys the next Lucky Dice (what = "dice") or Roll Speed upgrade (what = "speed") with coins.
-- Returns true, or false and why: "unknown", "max", "level" (not high enough yet), "coins",
-- "not loaded".
function Rolls.upgrade(self: Rolls, userId: number, what: any): (boolean, string?)
	local rec = self.records[userId]
	if not rec then
		return false, "not loaded"
	end
	if what ~= "dice" and what ~= "speed" then
		return false, "unknown"
	end
	local list: { any } = if what == "dice" then RollOdds.DICE else RollOdds.SPEEDS
	local have = if what == "dice" then rec.dice else rec.speed
	local step = list[have + 1]
	if not step then
		return false, "max"
	end
	if self.mods.level(userId) < step.level then
		return false, "level"
	end
	local name = if what == "dice" then step.name else `Roll Speed {step.every}s`
	if not self.mods.spend or not self.mods.spend(userId, step.price, name) then
		return false, "coins"
	end
	if what == "dice" then
		rec.dice = have + 1
	else
		rec.speed = have + 1
		-- (Time already counted toward the next roll carries over.)
		rec.tick = math.min(rec.tick, step.every)
	end
	-- Coins are gone: written now, not at the next autosave.
	self.dirty[userId] = true
	self:flush(userId)
	self.mods.changed(userId, rec)
	return true, nil
end

-- Drinks a potion. Timed ones add their time to any left; a Miracle Potion lasts the next roll.
-- Returns true, or false and why: "none", "unknown", "not loaded".
function Rolls.drink(self: Rolls, userId: number, id: any): (boolean, string?)
	local rec = self.records[userId]
	if not rec then
		return false, "not loaded"
	end
	local p = type(id) == "string" and RollOdds.potion(id)
	if not p then
		return false, "unknown"
	end
	if rec.potions[p.id] < 1 then
		return false, "none"
	end
	rec.potions[p.id] -= 1
	if p.seconds then
		local now = self.mods.now()
		rec.ends[p.id] = math.max(rec.ends[p.id] or 0, now) + p.seconds
	else
		if p.id == "heavenly" then
			rec.heavenly += p.rolls or 1
		else
			rec.miracle += p.rolls or 1
		end
	end
	self.dirty[userId] = true
	self.mods.changed(userId, rec)
	return true, nil
end

-- One roll. Returns what came out, or nil and why: "no rolls", "slow", "not loaded", "busy"
-- (the town couldn't take the car; the roll isn't spent).
-- kind: "all" (one roll for a car, a skin or an aura: the machine's), or only "cars" (the
-- default), "skins" or "auras".
function Rolls.roll(self: Rolls, userId: number, kind: any): (any, string?)
	local all = kind == "all"
	local pool = if kind == "skins" or kind == "auras" then kind else "cars"
	local rec = self.records[userId]
	if not rec then
		return nil, "not loaded"
	end
	local now = os.clock()
	if self.last[userId] and now - self.last[userId] < RollOdds.ROLL_GAP - 0.05 then
		return nil, "slow"
	end
	if rec.rolls < 1 then
		return nil, "no rolls"
	end
	local luck = self:luckOf(userId)
	-- The Lucky Meter and shiny versions are for cars only: a full meter rolls an Epic-or-rarer car.
	-- The Jackpot Meter (Divine or Ethereal) comes before the Gold Meter (a Legendary-or-rarer
	-- car), and that before the Lucky Meter (Epic or rarer).
	local carRoll = all or pool == "cars"
	local pityTier = if carRoll then RollOdds.fullMeter(rec.jackpot, rec.gold, rec.dry) else nil
	local pity = pityTier ~= nil
	local model, tier
	if all and not pity then
		pool, model, tier = RollOdds.rollAll(luck.total, self.mods.rand)
	else
		if pity then
			pool = "cars"
		end
		model, tier = RollOdds.roll(luck.total, self.mods.rand, pityTier, pool)
	end
	local cars = pool == "cars"
	local variant = if cars then RollOdds.variant(self.mods.rand) else nil
	-- The roll is spent before the car is given: giving it saves the town, which waits on the
	-- DataStore, and a second roll sent meanwhile must not find the same roll still there (one roll,
	-- many cars). It's handed back if the town couldn't take the car.
	self.last[userId] = now
	rec.rolls -= 1
	local grant: Grant?
	if pool == "skins" then
		grant = self.mods.grantSkin(userId, model, tier.id)
	elseif pool == "auras" then
		local had = rec.auras[model] or 0
		rec.auras[model] = had + 1
		-- A first aura is worn straight away.
		if not rec.aura then
			rec.aura = model
		end
		grant = { dupe = had > 0 }
	else
		grant = self.mods.grant(userId, model, variant)
	end
	if not grant then
		if self.records[userId] == rec then
			rec.rolls = math.min(RollOdds.MAX_ROLLS, rec.rolls + 1)
		end
		self.last[userId] = nil
		return nil, "busy"
	end
	rec.total += 1
	if rec.miracle > 0 then
		rec.miracle -= 1
	end
	if rec.heavenly > 0 then
		rec.heavenly -= 1
	end
	local shiny = RollOdds.shiny(variant)
	local x = (if all then RollOdds.baseXAll(tier, pool) else RollOdds.baseX(tier, pool)) * (if shiny then shiny.times else 1)
	-- The Lucky Meter: an Epic-or-rarer car empties it; on the one roll every other roll fills it.
	if cars or all then
		-- Tiers run rarest first: a car at or above a meter's tier empties it.
		local function atLeast(id: string): boolean
			if not cars then
				return false
			end
			for _, t in RollOdds.TIERS do
				if t.id == tier.id then
					return true
				end
				if t.id == id then
					return false
				end
			end
			return false
		end
		local rareEnough, goldEnough, jackpot = atLeast(RollOdds.PITY_TIER), atLeast(RollOdds.GOLD_TIER), atLeast(RollOdds.JACKPOT_TIER)
		rec.dry = if rareEnough then 0 else math.min(RollOdds.PITY, rec.dry + 1)
		rec.gold = if goldEnough then 0 else math.min(RollOdds.GOLD_PITY, rec.gold + 1)
		rec.jackpot = if jackpot then 0 else math.min(RollOdds.JACKPOT_PITY, rec.jackpot + 1)
	end
	-- Collector: a new car, skin or aura counts from now on.
	local owned = self.owned[userId]
	if owned and pool ~= "auras" then
		owned[pool .. ":" .. model] = true
	end
	-- The streak: this roll counts if it came soon enough after the last.
	self.streak[userId] = { n = self:streakOf(userId) + 1, at = self.mods.now() }
	local drop = RollOdds.drop(self.mods.rand)
	if drop then
		rec.potions[drop] += 1
	end
	local best = false
	if not rec.best or x > rec.best.x then
		rec.best = { model = model, x = x, kind = pool, variant = variant }
		best = true
	end
	self.dirty[userId] = true
	if x >= RollOdds.SERVER_FROM then
		self.serverUntil = self.mods.now() + RollOdds.SERVER_SECONDS
		self.mods.shout(userId, model, x, if cars then variant else pool)
	end
	if x >= 250 then
		self.mods.board(userId, model, x, if cars then variant else pool)
	end
	self.mods.changed(userId, rec)
	local chance = (if pityTier then RollOdds.chancesFull(luck.total, pityTier)[pool] elseif all then RollOdds.chancesAll(luck.total)[pool] else RollOdds.chances(luck.total, pool))[tier.id].car / (if shiny then shiny.times else 1)
	return {
		kind = pool,
		model = model,
		tier = tier.id,
		variant = variant,
		color = grant.color,
		pity = pity,
		meter = pityTier,
		x = x,
		now = RollOdds.oneIn(chance),
		luck = luck.total,
		bonus = (rec.total % RollOdds.BONUS_EVERY) == 0,
		dupe = grant.dupe,
		coins = grant.coins,
		bucks = grant.bucks,
		drop = drop,
		best = best,
		count = if pool == "auras" then rec.auras[model] else nil,
	},
		nil
end

-- Wears an aura the player has (or none, with nil). Returns true, or false and why.
function Rolls.wear(self: Rolls, userId: number, id: any): (boolean, string?)
	local rec = self.records[userId]
	if not rec then
		return false, "not loaded"
	end
	if id ~= nil and (type(id) ~= "string" or not rec.auras[id]) then
		return false, "none"
	end
	rec.aura = id
	self.dirty[userId] = true
	self.mods.changed(userId, rec)
	return true, nil
end

-- Level ups: a Super Lucky Potion every 5th level, a Miracle Potion at 10, 20, 30 and 40.
function Rolls.levelUp(self: Rolls, userId: number, from: number, to: number): { string }
	local got = RollOdds.levelPotions(from, to)
	for _, id in got do
		self:give(userId, id)
	end
	return got
end

-- A daily goal chest gives a Lucky Potion, a weekly one a Super Lucky Potion, a crew chest a
-- Mega Lucky Potion.
function Rolls.chest(self: Rolls, userId: number, period: string): string?
	local id = if period == "daily" then "lucky" elseif period == "weekly" then "super" elseif period == "crew" then "mega" else nil
	if id and self:give(userId, id) then
		return id
	end
	return nil
end

return Rolls
