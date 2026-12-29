--!strict
-- Fishing on the server (rules, fish, odds and prizes in shared/Fishing; the deck shared/
-- FishingDeck; the screen client/Fishing, the catch card client/Popups/Fishing).
--
-- Everything that pays is decided here, never on a screen: the screen asks (RemoteFunction "Fish"
-- in the Cartopia remotes folder) and the server checks each step against its own clock.
--
--   "rod"            from Old Pete, close by: the free Starter Rod (once).
--   "start", s, m    stand at spot s's mark m with a rod, on foot: fishing starts there (the
--                    player's "Fishing" attribute "<spot>:<mark>" lets every screen draw their rod,
--                    line and bobber; "FishCast" the bobber's power while it's out).
--   "cast", power    the bobber goes out; the server picks when a fish bites (the rod's wait) and
--                    tells the screen, so it can show the bite.
--   "hook"           tapped in time (HOOK_WINDOW after the bite, HOOK_SLACK for the trip): the
--                    fish is rolled now (rod, Perfect Cast and Lucky Potion luck; Mythics at night
--                    only) and only its rarity goes back, for the reel bar's fight.
--   "land", ok       the fight's end: landed no sooner than the rarity's reelMin, no later than
--                    REEL_MAX. The record moves on first (UpdateAsync, so two quick landings or two
--                    servers never pay one catch twice), then the coins, XP and gems are paid, the
--                    fish's Explorer's Book page marked and any milestone given.
--   "stop"           put the rod away.
--
-- Each player's record is in the "Fishing_v1" DataStore under "u_<user id>" and reaches their
-- screen in their "Fish" attribute (shared/Fishing.encode). Without DataStores (tests, the
-- emulator) it all lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Shared = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fishing"))
		else (require :: any)("../shared/Fishing")
) :: any

local Server = {}
Server.__index = Server

Server.REMOTE = "Fish"
-- Seconds between two asks by one player (the reel bar's own end comes well after this).
Server.GAP = 0.25
-- The Biggest Catch board's stores (OrderedDataStore "<BOARD>_<week>": grams; DataStore BOARD_INFO:
-- "<week>_<userId>" = { n = name, f = fish, kg }), and how long a read stays fresh (seconds).
Server.BOARD = "BiggestCatch"
Server.BOARD_INFO = "BiggestCatchInfo_v1"
Server.BOARD_FRESH = 60

export type Mods = {
	now: () -> number, -- seconds, with fractions
	random: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so a catch can be paid)
	-- Where they stand (feet), and whether they're in a car or seat; nil if no character.
	feet: (userId: number) -> (Vector3?, boolean),
	night: () -> boolean,
	potion: (userId: number) -> number, -- their Lucky Potion's luck now (1 for none)
	pay: (userId: number, coins: number, xp: number, gems: number) -> boolean,
	-- Their 2x Coins / 2x XP boost on what they earn (server/Boosts doubles visitorPrize's pay), so
	-- the card shows what actually landed; nil for none.
	boost: ((userId: number, kind: "coins" | "xp") -> number)?,
	-- Takes coins for a rod; false if they can't pay (it shows them how to get more).
	spend: ((userId: number, coins: number, what: string) -> boolean)?,
	title: (userId: number, title: string) -> (),
	book: (userId: number, key: string) -> (),
	-- A milestone's aura (MASTER ANGLER's), and whether they have it (nil: not known yet).
	aura: ((userId: number, id: string) -> boolean)?,
	hasAura: ((userId: number, id: string) -> boolean?)?,
	-- A milestone's car (MASTER ANGLER's Reel Rover): true once they own it.
	car: ((userId: number, id: string) -> boolean)?,
	changed: ((userId: number) -> ())?,
	fishing: ((userId: number, where: string?, cast: number?) -> ())?,
	-- The Biggest Catch board: this week's key ("2026-12-21"), a player's name, and (Roblox) the
	-- shared store: brag writes a player's new heaviest fish, top reads the week's heaviest.
	week: (() -> string)?,
	name: ((userId: number) -> string)?,
	brag: ((week: string, userId: number, row: BoardRow) -> ())?,
	top: ((week: string, n: number) -> { BoardRow }?)?,
	-- A catch for the Daily/Weekly Goals (server/QuestHooks stats).
	quest: ((userId: number, rarity: string) -> ())?,
	landed: ((userId: number, spot: string) -> ())?, -- anything landed at a spot (server/Fathom's token)
}

export type BoardRow = { id: number, name: string, fish: string, kg: number }

type Session = {
	spot: string,
	mark: number,
	phase: string, -- "ready" (rod out), "out" (bobber in the water), "hooked" (fighting)
	castAt: number,
	biteAt: number,
	perfect: boolean,
	hookAt: number,
	catch: { fish: string, rarity: string, kg: number }?,
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
		sessions: { [number]: Session },
		big: { week: string, rows: { [number]: BoardRow } },
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, last = {}, sessions = {}, big = { week = "", rows = {} } }, Server)
end

local function weekOf(self: Server): string
	return if self.mods.week then self.mods.week() else "always"
end

-- The Biggest Catch board (bragging only): a player's heaviest fish this week (junk doesn't count).
function Server.bigCatch(self: Server, userId: number, fishId: string, kg: number)
	local f = Shared.fish(fishId)
	if not f or f.rarity == "junk" then
		return
	end
	local week = weekOf(self)
	if self.big.week ~= week then
		self.big = { week = week, rows = {} }
	end
	local old = self.big.rows[userId]
	if old and old.kg >= kg then
		return
	end
	local row: BoardRow = { id = userId, name = if self.mods.name then self.mods.name(userId) else `Player {userId}`, fish = fishId, kg = kg }
	self.big.rows[userId] = row
	if self.mods.brag then
		self.mods.brag(week, userId, row)
	end
end

-- This week's heaviest fish, heaviest first (Shared.BOARD_TOP rows at most).
function Server.biggest(self: Server): { BoardRow }
	local week = weekOf(self)
	local n = Shared.BOARD_TOP
	if self.mods.top then
		local rows = self.mods.top(week, n)
		if rows then
			return rows
		end
	end
	local list = {}
	if self.big.week == week then
		for _, r in self.big.rows do
			table.insert(list, r)
		end
	end
	table.sort(list, function(a, b)
		if a.kg ~= b.kg then
			return a.kg > b.kg
		end
		return a.id < b.id
	end)
	local out = {}
	for i = 1, math.min(n, #list) do
		out[i] = list[i]
	end
	return out
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- (Feet as anything with X, Y and Z: a Vector3 in the game, a plain table in the tests.)
local function flat(a: any, x: number, z: number): number
	local dx, dz = a.X - x, a.Z - z
	return math.sqrt(dx * dx + dz * dz)
end

-- Reads the player's record (once per visit). Returns false if the store failed.
function Server.load(self: Server, userId: number): boolean
	if self.recs[userId] then
		return true
	end
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	self.recs[userId] = Shared.clean(raw)
	return true
end

function Server.record(self: Server, userId: number): any
	return self.recs[userId]
end

function Server.session(self: Server, userId: number): Session?
	return self.sessions[userId]
end

local function tell(self: Server, userId: number)
	if self.mods.changed then
		self.mods.changed(userId)
	end
end

local function show(self: Server, userId: number)
	local s = self.sessions[userId]
	if self.mods.fishing then
		self.mods.fishing(userId, if s then `{s.spot}:{s.mark}` else nil, nil)
	end
end

function Server.forget(self: Server, userId: number)
	self.recs[userId] = nil
	self.last[userId] = nil
	self.sessions[userId] = nil
end

local function tooSoon(self: Server, userId: number): boolean
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Server.GAP then
		return true
	end
	self.last[userId] = t
	return false
end

-- Old Pete's free rod. Returns true once they have it (now or before), or nil and why.
function Server.rod(self: Server, userId: number): (boolean?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	if self.recs[userId].rods.starter then
		return true, nil
	end
	local pos = self.mods.feet(userId)
	local P = Shared.PETE
	if not pos or flat(pos, P.x, P.z) > Shared.PETE_REACH + 2 then
		return nil, "far"
	end
	local got: any = nil
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local r = Shared.clean(old)
		r.rods.starter = true
		got = r
		return r
	end)
	if not ok or not got then
		return nil, "busy"
	end
	self.recs[userId] = got
	tell(self, userId)
	return true, nil
end

-- Buys a rod from Old Pete (shared/Fishing.RODS, its price in coins) and puts it in your hand.
-- Returns the rod's id, or nil and why ("far", "have", "coins", "busy").
function Server.buy(self: Server, userId: number, rodId: any): (string?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local rod = if type(rodId) == "string" then Shared.rod(rodId) else nil
	if not rod or rod.id ~= rodId or rod.price <= 0 or not self.mods.spend then
		return nil, "no rod"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	local rec = self.recs[userId]
	if rec.rods[rod.id] then
		return nil, "have"
	end
	-- (From Old Pete, or the RODS button while standing at a mark with the rod out.)
	local pos = self.mods.feet(userId)
	local P = Shared.PETE
	local s = self.sessions[userId]
	local atPete = pos ~= nil and flat(pos :: Vector3, P.x, P.z) <= Shared.PETE_REACH + 2
	if not atPete and not (s and s.phase == "ready") then
		return nil, "far"
	end
	if not self.mods.spend(userId, rod.price, rod.name) then
		return nil, "coins"
	end
	local got: any = nil
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local r = Shared.clean(old)
		r.rods[rod.id] = true
		r.rod = rod.id
		got = r
		return r
	end)
	if not ok or not got then
		-- (Never paid for and lost: the coins go back.)
		self.mods.pay(userId, rod.price, 0, 0)
		return nil, "busy"
	end
	self.recs[userId] = got
	tell(self, userId)
	return rod.id, nil
end

-- Takes a rod you own in hand. Returns its id, or nil and why.
function Server.equip(self: Server, userId: number, rodId: any): (string?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local rod = if type(rodId) == "string" then Shared.rod(rodId) else nil
	if not rod or rod.id ~= rodId or not self:load(userId) then
		return nil, "busy"
	end
	if not self.recs[userId].rods[rod.id] then
		return nil, "not yours"
	end
	local s = self.sessions[userId]
	if s and s.phase ~= "ready" then
		return nil, "fishing"
	end
	local got: any = nil
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local r = Shared.clean(old)
		if r.rods[rod.id] then
			r.rod = rod.id
		end
		got = r
		return r
	end)
	if not ok or not got then
		return nil, "busy"
	end
	self.recs[userId] = got
	tell(self, userId)
	return rod.id, nil
end

-- Starts fishing at a spot's mark. Returns true, or nil and why.
function Server.start(self: Server, userId: number, spotId: any, markNo: any): (boolean?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local spot = type(spotId) == "string" and Shared.spot(spotId)
	local mk = spot and type(markNo) == "number" and spot.marks[markNo]
	if not spot or not spot.open or not mk then
		return nil, "no spot"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	if not self.recs[userId].rods.starter then
		return nil, "no rod"
	end
	local pos, seated = self.mods.feet(userId)
	if not pos then
		return nil, "far"
	end
	if seated then
		return nil, "seated"
	end
	if flat(pos, mk.x, mk.z) > Shared.MARK_REACH + 1.5 or math.abs(pos.Y - mk.y) > 6 then
		return nil, "far"
	end
	self.sessions[userId] = { spot = spot.id, mark = markNo :: number, phase = "ready", castAt = 0, biteAt = 0, perfect = false, hookAt = 0, catch = nil }
	show(self, userId)
	return true, nil
end

function Server.stop(self: Server, userId: number)
	if self.sessions[userId] then
		self.sessions[userId] = nil
		show(self, userId)
	end
end

-- Still where they started (on foot, by the mark)? Ends the session if not.
local function stillThere(self: Server, userId: number, s: Session): boolean
	local spot = Shared.spot(s.spot)
	local mk = spot and spot.marks[s.mark]
	local pos, seated = self.mods.feet(userId)
	if not mk or not pos or seated or flat(pos, mk.x, mk.z) > Shared.LEAVE + 2 then
		self:stop(userId)
		return false
	end
	return true
end

-- Casts (power 0..1). Returns { wait = seconds from now to the bite }, or nil and why.
function Server.cast(self: Server, userId: number, power: any): (any, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local s = self.sessions[userId]
	if not s then
		return nil, "not fishing"
	end
	if s.phase == "hooked" then
		return nil, "reeling"
	end
	if not stillThere(self, userId, s) then
		return nil, "far"
	end
	local p = if type(power) == "number" and power == power then math.clamp(power, 0, 1) else 0
	local rec = self.recs[userId]
	local rod = Shared.rod(rec and rec.rod)
	local t = self.mods.now()
	local wait = rod.wait[1] + (rod.wait[2] - rod.wait[1]) * self.mods.random()
	s.phase, s.castAt, s.biteAt, s.catch = "out", t, t + Shared.FLY + wait, nil
	s.perfect = p >= Shared.PERFECT[1] and p <= Shared.PERFECT[2]
	if self.mods.fishing then
		self.mods.fishing(userId, `{s.spot}:{s.mark}`, p)
	end
	return { wait = Shared.FLY + wait, perfect = s.perfect }, nil
end

-- The tap when the bobber dunks. Returns { rarity, reel } for the fight, or nil and why ("early":
-- the fish was scared off; "late": it got away; both end the cast).
function Server.hook(self: Server, userId: number): (any, string?)
	local s = self.sessions[userId]
	if not s then
		return nil, "not fishing"
	end
	if s.phase ~= "out" then
		return nil, "no bite"
	end
	local t = self.mods.now()
	if t < s.biteAt - Shared.HOOK_SLACK then
		s.phase = "ready"
		return nil, "early"
	end
	if t > s.biteAt + Shared.HOOK_WINDOW + Shared.HOOK_SLACK then
		s.phase = "ready"
		return nil, "late"
	end
	if not stillThere(self, userId, s) then
		return nil, "far"
	end
	local rec = self.recs[userId]
	local luck = Shared.luck(rec and rec.rod, s.perfect, self.mods.potion(userId))
	local m = self.mods
	local catch = Shared.roll(s.spot, luck, m.night(), m.random(), m.random(), m.random())
	s.phase, s.hookAt, s.catch = "hooked", t, catch
	local r = Shared.rarity(catch.rarity)
	local rod = Shared.rod(rec and rec.rod)
	return { rarity = catch.rarity, zone = r.reel.zone + rod.zone, speed = r.reel.speed, turn = r.reel.turn, gain = r.reel.gain }, nil
end

-- The fight's end. ok: the catch ring filled. Returns the catch { fish, rarity, kg, coins, xp,
-- gems, first, best, total, spot, milestones = { {title, coins, gems} } }, or nil and why.
function Server.land(self: Server, userId: number, ok: any): (any, string?)
	local s = self.sessions[userId]
	if not s then
		return nil, "not fishing"
	end
	if s.phase ~= "hooked" or not s.catch then
		return nil, "no fish"
	end
	local catch = s.catch :: any
	local t = self.mods.now()
	s.phase, s.catch = "ready", nil
	if self.mods.fishing then
		self.mods.fishing(userId, `{s.spot}:{s.mark}`, nil)
	end
	if ok ~= true then
		return nil, "lost"
	end
	local took = t - s.hookAt
	if took < Shared.reelMin(catch.rarity) or took > Shared.REEL_MAX then
		return nil, "lost"
	end
	if not self.mods.ready(userId) then
		return nil, "town not loaded"
	end
	-- Move the record on first, from the stored copy.
	local got: any, first, best, due = nil, false, false, {}
	local stored = self.mods.update(keyOf(userId), function(old: any): any
		local r = Shared.clean(old)
		first, best = Shared.add(r, catch.fish, catch.kg)
		due = Shared.due(r)
		for _, i in due do
			r.ms[Shared.MILESTONES[i].key] = true
		end
		got = r
		return r
	end)
	if not stored or not got then
		return nil, "busy"
	end
	self.recs[userId] = got
	local pay = Shared.pay(catch.fish, s.spot)
	local won = {}
	local coins, gems = pay.coins, pay.gems
	for _, i in due do
		local ms = Shared.MILESTONES[i]
		coins += ms.coins
		gems += ms.gems
		table.insert(won, { key = ms.key, title = ms.title, coins = ms.coins, gems = ms.gems, aura = ms.aura, car = ms.car })
	end
	self.mods.pay(userId, coins, pay.xp, gems)
	local cm, xm = 1, 1
	if self.mods.boost then
		cm, xm = self.mods.boost(userId, "coins") or 1, self.mods.boost(userId, "xp") or 1
	end
	for _, w in won do
		w.coins *= cm
	end
	for _, w in won do
		self.mods.title(userId, w.title)
		if w.aura and self.mods.aura then
			pcall(self.mods.aura, userId, w.aura)
		end
		if w.car and self.mods.car then
			pcall(self.mods.car, userId, w.car)
		end
	end
	if catch.rarity ~= "junk" then
		self.mods.book(userId, Shared.flag(catch.fish))
		pcall(Server.bigCatch, self, userId, catch.fish, catch.kg)
	end
	if self.mods.quest then
		pcall(self.mods.quest, userId, catch.rarity)
	end
	if self.mods.landed then
		pcall(self.mods.landed, userId, s.spot)
	end
	tell(self, userId)
	return {
		fish = catch.fish,
		rarity = catch.rarity,
		kg = catch.kg,
		coins = pay.coins * cm,
		xp = pay.xp * xm,
		gems = pay.gems,
		first = first,
		best = best,
		total = got.total,
		spot = s.spot,
		milestones = won,
	}, nil
end

-- Hands over any milestone already marked in the record whose title they don't have (a title that
-- couldn't be given last time). Safe to call again.
function Server.catchup(self: Server, userId: number, has: (title: string) -> boolean)
	local rec = self.recs[userId]
	if not rec then
		return
	end
	for _, ms in Shared.MILESTONES do
		if rec.ms[ms.key] and not has(ms.title) then
			self.mods.title(userId, ms.title)
		end
		-- (An aura only once its owner's auras are known to lack it.)
		if rec.ms[ms.key] and ms.aura and self.mods.aura and self.mods.hasAura and self.mods.hasAura(userId, ms.aura) == false then
			pcall(self.mods.aura, userId, ms.aura)
		end
		-- (The car: mods.car does nothing when it's owned, and waits while the game has no such car.)
		if rec.ms[ms.key] and ms.car and self.mods.car then
			pcall(self.mods.car, userId, ms.car)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

export type RobloxMods = {
	ready: (userId: number) -> boolean,
	night: () -> boolean,
	potion: (userId: number) -> number,
	pay: (userId: number, coins: number, xp: number, gems: number) -> boolean,
	title: (userId: number, title: string) -> (),
	hasTitle: (userId: number, title: string) -> boolean,
	book: (userId: number, key: string) -> (),
	boost: ((userId: number, kind: "coins" | "xp") -> number)?,
	aura: ((userId: number, id: string) -> boolean)?,
	hasAura: ((userId: number, id: string) -> boolean?)?,
	car: ((userId: number, id: string) -> boolean)?,
	spend: ((userId: number, coins: number, what: string) -> boolean)?,
	landed: ((userId: number, spot: string) -> ())?,
}

function Server.roblox(remotes: Instance, mods: RobloxMods): Server
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ServerScriptService"):WaitForChild("LabFakeStore")) :: any)
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Shared.STORE)
	end)
	local memory: { [string]: any } = {}
	-- The Biggest Catch board's stores: the week's heaviest catch per player in grams (ordered), and
	-- each row's name and fish beside it.
	local EventDefs = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("EventDefs")) :: any
	local QuestHooks = require(script.Parent.QuestHooks) :: any
	local infoStore: any = nil
	pcall(function()
		infoStore = DataStoreService:GetDataStore(Server.BOARD_INFO)
	end)
	local boardCache: { week: string, at: number, rows: { BoardRow } }? = nil
	local remote = Instance.new("RemoteFunction")
	remote.Name = Server.REMOTE
	remote.Parent = remotes
	local rng = Random.new()
	local self: Server
	local function player(userId: number): Player?
		return Players:GetPlayerByUserId(userId)
	end
	self = Server.new({
		now = os.clock,
		random = function(): number
			return rng:NextNumber()
		end,
		read = function(key: string): any
			if not store then
				return memory[key]
			end
			local ok, v = pcall(function()
				return store:GetAsync(key)
			end)
			if not ok then
				return false
			end
			return v
		end,
		update = function(key: string, fn: (any) -> any): boolean
			if not store then
				local v = fn(memory[key])
				if v ~= nil then
					memory[key] = v
				end
				return true
			end
			return (pcall(function()
				store:UpdateAsync(key, fn)
			end))
		end,
		ready = mods.ready,
		feet = function(userId: number): (Vector3?, boolean)
			local p = player(userId)
			local character = p and p.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			if not p or not root or not hum then
				return nil, false
			end
			local seated = hum.Sit or hum.SeatPart ~= nil or p:GetAttribute("Driving") == true
			return root.Position - Vector3.new(0, 3, 0), seated
		end,
		night = mods.night,
		potion = mods.potion,
		pay = mods.pay,
		boost = mods.boost,
		spend = mods.spend,
		aura = mods.aura,
		hasAura = mods.hasAura,
		car = mods.car,
		title = mods.title,
		book = mods.book,
		changed = function(userId: number)
			local p = player(userId)
			local rec = self:record(userId)
			if p and rec then
				p:SetAttribute("Fish", Shared.encode(rec))
			end
		end,
		fishing = function(userId: number, where: string?, cast: number?)
			local p = player(userId)
			if p then
				p:SetAttribute("Fishing", where)
				p:SetAttribute("FishCast", cast)
			end
		end,
		week = function(): string
			return EventDefs.weekKey(os.time())
		end,
		name = function(userId: number): string
			local p = player(userId)
			return if p then p.DisplayName else "Angler"
		end,
		brag = function(week: string, userId: number, row: BoardRow)
			if not store then
				return
			end
			task.spawn(function()
				local grams = math.floor(row.kg * 1000 + 0.5)
				local better = false
				pcall(function()
					DataStoreService:GetOrderedDataStore(`{Server.BOARD}_{week}`):UpdateAsync(tostring(userId), function(old: any): any
						if type(old) == "number" and old >= grams then
							return nil
						end
						better = true
						return grams
					end)
				end)
				if better and infoStore then
					pcall(function()
						infoStore:SetAsync(`{week}_{userId}`, { n = row.name, f = row.fish, kg = row.kg })
					end)
				end
				boardCache = nil
			end)
		end,
		top = function(week: string, n: number): { BoardRow }?
			if not store then
				return nil
			end
			local c = boardCache
			if c and c.week == week and os.clock() - c.at < Server.BOARD_FRESH then
				return c.rows
			end
			local ok, page = pcall(function()
				return DataStoreService:GetOrderedDataStore(`{Server.BOARD}_{week}`):GetSortedAsync(false, n):GetCurrentPage()
			end)
			if not ok or type(page) ~= "table" then
				return if c then c.rows else nil
			end
			local rows: { BoardRow } = {}
			for _, e in page do
				local id = tonumber(e.key)
				if not id or type(e.value) ~= "number" then
					continue
				end
				local info: any = nil
				if infoStore then
					pcall(function()
						info = infoStore:GetAsync(`{week}_{id}`)
					end)
				end
				if type(info) == "table" and type(info.f) == "string" then
					table.insert(rows, { id = id, name = tostring(info.n or "Angler"), fish = info.f, kg = e.value / 1000 })
				end
			end
			boardCache = { week = week, at = os.clock(), rows = rows }
			return rows
		end,
		landed = mods.landed,
		quest = function(userId: number, rarity: string)
			QuestHooks.count(userId, "fishCaught", 1)
			if Shared.RARE_UP[rarity] then
				QuestHooks.count(userId, "fishRare", 1)
			end
		end,
	})
	-- The board by the Seaport fish market (shared/FishingDeck, built with the landscape), redrawn
	-- each minute.
	task.spawn(function()
		local FishingDeck = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("FishingDeck")) :: any
		local face: Instance? = nil
		while true do
			if not face or not face.Parent then
				local m = workspace:FindFirstChild("CatchBoard", true)
				face = m and m:FindFirstChild("BoardFace")
			end
			if face then
				local ok, rows = pcall(Server.biggest, self)
				if ok then
					pcall(FishingDeck.drawBoard, face, rows)
				end
			end
			task.wait(60)
		end
	end)

	remote.OnServerInvoke = function(p: Player, op: any, a: any, b: any): any
		local id = p.UserId
		local result: any, why: string? = nil, nil
		if op == "rod" then
			result, why = self:rod(id)
		elseif op == "buy" then
			result, why = self:buy(id, a)
		elseif op == "equip" then
			result, why = self:equip(id, a)
		elseif op == "start" then
			result, why = self:start(id, a, b)
		elseif op == "cast" then
			result, why = self:cast(id, a)
		elseif op == "hook" then
			result, why = self:hook(id)
		elseif op == "land" then
			result, why = self:land(id, a)
		elseif op == "stop" then
			self:stop(id)
			result = true
		end
		return { ok = result ~= nil, data = result, why = why }
	end

	local function join(p: Player)
		task.spawn(function()
			for _ = 1, 5 do
				if self:load(p.UserId) then
					break
				end
				task.wait(3)
			end
			if p.Parent then
				self.mods.changed(p.UserId)
				-- (Titles a milestone couldn't hand over last time: once their events have loaded.)
				task.delay(10, function()
					if p.Parent then
						self:catchup(p.UserId, function(title: string): boolean
							return mods.hasTitle(p.UserId, title)
						end)
					end
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		self:forget(p.UserId)
	end)
	return self
end

return Server
