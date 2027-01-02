--!strict
-- Run your own business on the server (rules and Kegan's numbers in shared/Business; where each
-- one stands shared/BizSpots; the screen client/Business, the menu client/Panels/Business).
--
-- Everything that pays is decided here, never on a screen: the screen asks (RemoteFunction "Biz"
-- in the Cartopia remotes folder) and the server checks each step against its own clock.
--
--   "buy", kind            pay the price (level high enough): it's yours, standing at the first
--                          free spot of its kind in this server.
--   "name", kind, s, c     its sign's name (Roblox's text filter) and colour, or c = { color, design,
--                          symbol } (shared/ShopSigns' style and hanging symbol): free the first
--                          time, RENAME coins after.
--   "open", kind           at your business, on foot: the shift starts. Customers queue up (one
--                          every Business.gap seconds, up to QUEUE), the front one with an order.
--   "serve", picks         the front customer's order: right or wrong, no sooner than the
--                          order's least time. Pays its coins (and the tip) and XP.
--   "close"                the shift ends (and by itself AWAY_FOR seconds after you walk off).
--   "upgrade", kind, track KITCHEN / MENU / DECOR, one level.
--   "hire", kind           a manager: the till fills while you're away.
--   "collect", kind        empty the till.
--
-- Each player's businesses are in the "Business_v1" DataStore under "u_<user id>". Their own
-- screen reads them in their "Biz" attribute; every screen reads each spot's sign, owner and queue
-- in the "BizSpots" folder's attributes (one per spot, "<kind>_<i>"). Orders don't write the store
-- each time: the coins go straight into the town (saved with it), and the business's own counts
-- follow within a minute, or when the shift ends or they leave. Without DataStores (tests, the
-- emulator) it all lives in memory.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("../shared/" .. name)
end
local Rules = shared("Business")
local BizSpots = shared("BizSpots")
local ShopSigns = shared("ShopSigns")
local NameWait = shared("NameWait")
local Guard: any = if roblox then (require :: any)((script :: any).Parent.Guard) else (require :: any)("./Guard")

local Server = {}
Server.__index = Server

Server.REMOTE = "Biz"
Server.BOARD = "TopBusiness" -- the TOP BUSINESS board's stores (Server.roblox)
Server.BOARD_INFO = "TopBusinessInfo_v1"
Server.GAP = 0.2 -- seconds between two asks by one player (serving is quicker than any order)
Server.SAVE_EVERY = 60 -- seconds between saves of a running business's counts
Server.OPEN_REACH = 14 -- how near a cart's seller spot you must stand to open it
Server.SHOP_REACH = 22 -- ... and a shop's middle

export type Mods = {
	now: () -> number, -- seconds, with fractions
	clock: (() -> number)?, -- seconds since 1970 (the till's), defaults to now
	random: () -> number,
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so they can be paid)
	feet: (userId: number) -> (any, boolean), -- where they stand (X, Z), and seated or driving
	level: (userId: number) -> number,
	pay: (userId: number, coins: number, xp: number, gems: number) -> boolean,
	spend: (userId: number, coins: number, what: string) -> boolean,
	hour: () -> number, -- the game's clock, 0 to 24 (rush hours)
	who: ((userId: number) -> string)?, -- a player's name (the first name on their sign)
	filter: ((userId: number, text: string) -> string?)?, -- Roblox's text filter (nil: failed)
	boost: ((userId: number, kind: "coins" | "xp") -> number)?,
	changed: ((userId: number) -> ())?, -- their record or shift moved on
	spot: ((kind: string, i: number, info: string?) -> ())?, -- a spot's sign, owner and queue
	served: ((userId: number, kind: string, coins: number, xp: number, share: number) -> ())?,
	treat: ((userId: number, effect: string, seconds: number) -> ())?, -- a visitor's treat takes effect
	fixFlat: ((userId: number) -> boolean)?, -- a Tyre Fix: mends a flat tyre in their town, if there is one
	spendGems: ((userId: number, gems: number, what: string) -> boolean)?, -- the dealership's other price
	-- The dealership's test drive: the player put in a showroom car at (x, z) facing yaw; and
	-- handed back (their own car, or on foot). (Nil: no test drives here, the tests.)
	testDrive: ((userId: number, car: string, paint: string, x: number, z: number, yaw: number) -> boolean)?,
	endDrive: ((userId: number) -> ())?,
	testing: ((userId: number) -> boolean)?, -- still in the showroom car (nil: seated counts)
	-- Daily and Weekly Goals' stats (shared/WorldQuests): counted, or set.
	quest: ((userId: number, stat: string, n: number) -> ())?,
	questSet: ((userId: number, stat: string, v: number) -> ())?,
	-- Milestones: a title, the Midas aura and the Magnate (whether they have them: nil, not known).
	title: ((userId: number, title: string) -> ())?,
	hasTitle: ((userId: number, title: string) -> boolean)?,
	aura: ((userId: number, id: string) -> boolean)?,
	hasAura: ((userId: number, id: string) -> boolean?)?,
	car: ((userId: number, id: string) -> boolean)?,
	-- The TOP BUSINESS board: this week's key, a player's total going on it, and the top rows.
	week: (() -> string)?,
	brag: ((week: string, userId: number, coins: number, name: string) -> ())?,
	top: ((week: string, n: number) -> { any }?)?,
}

type Shift = {
	kind: string,
	last: number,
	credit: number,
	waiting: number,
	order: { string }?,
	orderAt: number,
	away: number?, -- when they walked off
	served: number,
	earned: number,
	crew: { [number]: number }?, -- friends helping: their user ids -> what they've made on it
}

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
		typed: any, -- the minute between new names (Guard.typed)
		shifts: { [number]: Shift },
		queues: { [number]: { [string]: { credit: number, waiting: number } } },
		spots: { [string]: { [number]: number } }, -- kind -> spot -> userId
		dirty: { [number]: boolean },
		saved: { [number]: number },
		runs: { [number]: { kind: string, loaded: number? } }, -- supply runs under way
		helping: { [number]: number }, -- a helper's id -> the owner whose shift they're on
		news: { [number]: { who: string, n: number, paid: boolean } }, -- the last visitor's treat at each owner's
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, last = {}, typed = Guard.typed(), shifts = {}, queues = {}, spots = {}, dirty = {}, saved = {}, runs = {}, helping = {}, news = {}, drives = {}, bragDue = {} }, Server) :: any
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

local function clock(self: Server): number
	return if self.mods.clock then self.mods.clock() else self.mods.now()
end

local function flat(a: any, x: number, z: number): number
	local dx, dz = a.X - x, a.Z - z
	return math.sqrt(dx * dx + dz * dz)
end

local function tooSoon(self: Server, userId: number): boolean
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Server.GAP then
		return true
	end
	self.last[userId] = t
	return false
end

-- ---- Spots -------------------------------------------------------------------------------------

-- Which spot of a kind this player's business stands at in this server (nil: none yet).
function Server.spotOf(self: Server, userId: number, kind: string): number?
	for i, id in self.spots[kind] or {} do
		if id == userId then
			return i
		end
	end
	return nil
end

-- What a spot's attribute says: "<userId>|<colour>|<open>|<waiting>|<order>|<stars>|<name>"
-- (order: its item ids joined by commas). nil: free (FOR LEASE).
function Server.spotInfo(self: Server, kind: string, i: number): string?
	local userId = (self.spots[kind] or {})[i]
	local rec = userId and self.recs[userId]
	local shop = rec and rec.owned[kind]
	if not userId or not shop then
		return nil
	end
	local sh = self.shifts[userId]
	local open = sh ~= nil and sh.kind == kind
	local stars = Rules.stars(shop.recent, shop.decor)
	return `{userId}|{shop.color}|{if open then 1 else 0}|{if open then sh.waiting else 0}|{if open and sh.order then table.concat(sh.order, ",") else ""}|{stars}|{shop.design or ""},{shop.symbol or ""}|{shop.name}`
end

local function showSpot(self: Server, kind: string, i: number?)
	if i and self.mods.spot then
		self.mods.spot(kind, i, self:spotInfo(kind, i))
	end
end

local function weekOf(self: Server): string
	return if self.mods.week then (self.mods.week :: any)() else "always"
end

-- Coins taken at their businesses this week (the board's), and the goals' stat.
local function takeCoins(self: Server, userId: number, coins: number)
	local rec = self.recs[userId]
	if not rec or coins <= 0 then
		return
	end
	local week = weekOf(self)
	if rec.week ~= week then
		rec.week, rec.weekTaken = week, 0
	end
	rec.weekTaken = (rec.weekTaken or 0) + coins
	self.bragDue[userId] = true
	if self.mods.quest then
		pcall(self.mods.quest :: any, userId, "bizCoins", coins)
	end
end

local function tell(self: Server, userId: number)
	if self.mods.changed then
		self.mods.changed(userId)
		-- (Friends on this shift see it move on too.)
		local sh = self.shifts[userId]
		if sh and sh.crew then
			for helper in sh.crew do
				self.mods.changed(helper)
			end
		end
	end
end

-- Gives this player's business of a kind a spot (the first free one) if it has none. Returns it.
local function place(self: Server, userId: number, kind: string): number?
	local have = self:spotOf(userId, kind)
	if have then
		return have
	end
	self.spots[kind] = self.spots[kind] or {}
	for i = 1, #BizSpots.list(kind) do
		if self.spots[kind][i] == nil then
			self.spots[kind][i] = userId
			return i
		end
	end
	return nil
end

-- Reads the player's record (once per visit) and stands their businesses. False if the store failed.
function Server.load(self: Server, userId: number): boolean
	if self.recs[userId] then
		return true
	end
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	self.recs[userId] = Rules.decode(raw, clock(self))
	for kind in self.recs[userId].owned do
		showSpot(self, kind, place(self, userId, kind))
	end
	return true
end

function Server.record(self: Server, userId: number): any
	return self.recs[userId]
end

function Server.shift(self: Server, userId: number): Shift?
	return self.shifts[userId]
end

-- Writes a record's counts (stars, orders, coins taken) to the store.
function Server.save(self: Server, userId: number): boolean
	local rec = self.recs[userId]
	if not rec or not self.dirty[userId] then
		return true
	end
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		-- (The purchases are already in the store: only the counts move on here, never back.)
		local r = Rules.decode(old, clock(self))
		for kind, mine in rec.owned do
			local s = r.owned[kind]
			if s then
				s.recent = mine.recent
				s.served = math.max(s.served, mine.served)
				s.taken = math.max(s.taken, mine.taken)
				s.stock, s.fresh, s.due = mine.stock, mine.fresh, mine.due
			end
		end
		r.served = math.max(r.served, rec.served)
		r.taken = math.max(r.taken, rec.taken)
		r.ms = bit32.bor(r.ms or 0, rec.ms or 0)
		if rec.week then
			r.weekTaken = if r.week == rec.week then math.max(r.weekTaken or 0, rec.weekTaken or 0) else rec.weekTaken
			r.week = rec.week
		end
		if rec.treatDay and (r.treatDay or 0) <= rec.treatDay then
			r.treatDay, r.treats = rec.treatDay, math.max(if r.treatDay == rec.treatDay then r.treats or 0 else 0, rec.treats or 0)
		end
		return r
	end)
	if ok then
		self.dirty[userId] = nil
		self.saved[userId] = self.mods.now()
	end
	return ok
end

-- A purchase: the record moved on in the store first (UpdateAsync), then here.
local function change(self: Server, userId: number, fn: (r: any) -> boolean): boolean
	local rec = self.recs[userId]
	local got: any = nil
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local r = Rules.decode(old, clock(self))
		-- (Counts this server has and the store hasn't yet.)
		for kind, mine in rec.owned do
			local s = r.owned[kind]
			if s then
				s.recent = mine.recent
				s.served = math.max(s.served, mine.served)
				s.taken = math.max(s.taken, mine.taken)
				s.stock, s.fresh, s.due = mine.stock, mine.fresh, mine.due
			end
		end
		r.served = math.max(r.served, rec.served)
		r.taken = math.max(r.taken, rec.taken)
		r.ms = bit32.bor(r.ms or 0, rec.ms or 0)
		if rec.week then
			r.weekTaken = if r.week == rec.week then math.max(r.weekTaken or 0, rec.weekTaken or 0) else rec.weekTaken
			r.week = rec.week
		end
		if rec.treatDay and (r.treatDay or 0) <= rec.treatDay then
			r.treatDay, r.treats = rec.treatDay, math.max(if r.treatDay == rec.treatDay then r.treats or 0 else 0, rec.treats or 0)
		end
		if not fn(r) then
			return nil
		end
		got = r
		return r
	end)
	if not ok or not got then
		return false
	end
	self.recs[userId] = got
	self.dirty[userId] = nil
	return true
end

function Server.forget(self: Server, userId: number)
	self.drives[userId] = nil
	if self.helping[userId] then
		self:leave(userId)
	end
	if self.shifts[userId] then
		self:close(userId)
	end
	self:save(userId)
	for kind, list in self.spots do
		for i, id in list do
			if id == userId then
				list[i] = nil
				showSpot(self, kind, i)
			end
		end
	end
	self.recs[userId] = nil
	self.runs[userId] = nil
	self.last[userId] = nil
	self.queues[userId] = nil
	self.news[userId] = nil
	self.dirty[userId] = nil
	self.saved[userId] = nil
end

-- ---- Buying ------------------------------------------------------------------------------------

-- Buys a business (coins). Returns its spot, or nil and why ("level", "have", "soon", "full",
-- "coins", "busy").
function Server.buy(self: Server, userId: number, kindId: any, withGems: any): (number?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	if not kind then
		return nil, "no business"
	end
	if not kind.open then
		return nil, "soon"
	end
	if not self:load(userId) then
		return nil, "busy"
	end
	local rec = self.recs[userId]
	if rec.owned[kind.id] then
		return nil, "have"
	end
	if self.mods.level(userId) < kind.level then
		return nil, "level"
	end
	local i = place(self, userId, kind.id)
	if not i then
		return nil, "full"
	end
	-- (The dealership can be paid for in gems instead.)
	local gems = if withGems == true and kind.gems and self.mods.spendGems then kind.gems else nil
	if gems then
		if not (self.mods.spendGems :: any)(userId, gems, kind.name) then
			self.spots[kind.id][i] = nil
			return nil, "gems"
		end
	elseif not self.mods.spend(userId, kind.price, kind.name) then
		self.spots[kind.id][i] = nil
		return nil, "coins"
	end
	local who = if self.mods.who then self.mods.who(userId) else ""
	local now = clock(self)
	local ok = change(self, userId, function(r: any): boolean
		if r.owned[kind.id] then
			return false
		end
		r.owned[kind.id] = Rules.newShop(kind, who, now)
		return true
	end)
	if not ok then
		-- (Never paid for and lost: the coins (or gems) go back.)
		if gems then
			self.mods.pay(userId, 0, 0, gems)
		else
			self.mods.pay(userId, kind.price, 0, 0)
		end
		self.spots[kind.id][i] = nil
		return nil, "busy"
	end
	tell(self, userId)
	showSpot(self, kind.id, i)
	if self.mods.questSet then
		pcall(self.mods.questSet :: any, userId, "bizOwned", Rules.count(self.recs[userId]))
	end
	Server.milestones(self, userId)
	return i, nil
end

-- Names a business and picks its sign's colour. Free the first time; RENAME coins after. Returns
-- the name as the sign shows it, or nil and why ("name", "filter", "coins", "busy", NameWait's "name wait <seconds>").
function Server.name(self: Server, userId: number, kindId: any, text: any, color: any): (string?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	if not kind or not self:load(userId) then
		return nil, "busy"
	end
	local shop = self.recs[userId].owned[kind.id]
	if not shop then
		return nil, "none"
	end
	local name = Rules.cleanName(text)
	local design, symbol = shop.design, shop.symbol
	if type(color) == "table" then
		local d, m = ShopSigns.cleanLook(color.design, color.symbol)
		design, symbol, color = d or design, m or symbol, color.color
	end
	local c = if type(color) == "number" and Rules.COLORS[color] and math.floor(color) == color then color else nil
	if not name or not c then
		return nil, "name"
	end
	-- (Just a new colour: the name on the sign has been through this already.)
	if self.mods.filter and name ~= shop.name then
		-- One new name a minute (Guard.typed).
		local left = self.typed.take(userId, "sign", name, self.mods.now())
		if left > 0 then
			return nil, NameWait.why(left)
		end
		local f = self.mods.filter(userId, name)
		-- (Roblox blanks out what it won't allow with #: that won't do on a sign.)
		if not f or string.find(f, "#") then
			return nil, "filter"
		end
		name = f
	end
	local cost = if shop.named then Rules.RENAME else 0
	if cost > 0 and not self.mods.spend(userId, cost, "New sign") then
		return nil, "coins"
	end
	local ok = change(self, userId, function(r: any): boolean
		local s = r.owned[kind.id]
		if not s then
			return false
		end
		s.name, s.color, s.named = name, c, true
		s.design, s.symbol = design, symbol
		return true
	end)
	if not ok then
		if cost > 0 then
			self.mods.pay(userId, cost, 0, 0)
		end
		return nil, "busy"
	end
	tell(self, userId)
	showSpot(self, kind.id, self:spotOf(userId, kind.id))
	return name, nil
end

-- One level of KITCHEN, MENU or DECOR. Returns the new level, or nil and why.
function Server.upgrade(self: Server, userId: number, kindId: any, track: any): (number?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	if not kind or (track ~= "kitchen" and track ~= "menu" and track ~= "decor") or not self:load(userId) then
		return nil, "busy"
	end
	local shop = self.recs[userId].owned[kind.id]
	if not shop then
		return nil, "none"
	end
	local level = shop[track]
	local cost = Rules.upgradeCost(kind, level)
	if not cost then
		return nil, "max"
	end
	if not self.mods.spend(userId, cost, `{kind.name} {string.upper(track)}`) then
		return nil, "coins"
	end
	local ok = change(self, userId, function(r: any): boolean
		local s = r.owned[kind.id]
		if not s or s[track] ~= level then
			return false
		end
		s[track] = level + 1
		return true
	end)
	if not ok then
		self.mods.pay(userId, cost, 0, 0)
		return nil, "busy"
	end
	tell(self, userId)
	showSpot(self, kind.id, self:spotOf(userId, kind.id))
	return level + 1, nil
end

-- Hires a manager. Returns true, or nil and why.
function Server.hire(self: Server, userId: number, kindId: any): (boolean?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	if not kind or not self:load(userId) then
		return nil, "busy"
	end
	local shop = self.recs[userId].owned[kind.id]
	if not shop then
		return nil, "none"
	end
	if shop.manager then
		return nil, "have"
	end
	local cost = Rules.managerCost(kind)
	if not self.mods.spend(userId, cost, `{kind.name} manager`) then
		return nil, "coins"
	end
	local now = clock(self)
	local ok = change(self, userId, function(r: any): boolean
		local s = r.owned[kind.id]
		if not s or s.manager then
			return false
		end
		s.manager, s.till = true, now
		return true
	end)
	if not ok then
		self.mods.pay(userId, cost, 0, 0)
		return nil, "busy"
	end
	tell(self, userId)
	return true, nil
end

-- Orders a delivery of a full load (DELIVER_SHARE of what it sells for), landing DELIVER_TIME
-- seconds from now. Returns the seconds, or nil and why.
function Server.deliver(self: Server, userId: number, kindId: any): (number?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	if not kind or not self:load(userId) then
		return nil, "busy"
	end
	local shop = self.recs[userId].owned[kind.id]
	if not shop then
		return nil, "none"
	end
	if shop.due then
		return nil, "coming"
	end
	if shop.stock >= kind.stock then
		return nil, "full"
	end
	local run = self.runs[userId]
	if run and run.kind == kind.id then
		return nil, "running"
	end
	local cost = Rules.deliverCost(kind)
	if not self.mods.spend(userId, cost, `{kind.name} delivery`) then
		return nil, "coins"
	end
	local due = self.mods.now() + Rules.DELIVER_TIME
	local ok = change(self, userId, function(r: any): boolean
		local s = r.owned[kind.id]
		if not s or s.due then
			return false
		end
		s.due = due
		return true
	end)
	if not ok then
		self.mods.pay(userId, cost, 0, 0)
		return nil, "busy"
	end
	tell(self, userId)
	return Rules.DELIVER_TIME, nil
end

-- A supply run: "start" (the depot and the drop, for the GPS), "load" (the car stopped at the
-- depot's kerb), "unload" (stopped at the business's kerb: a full load, FRESH STOCK and the XP),
-- "cancel". Returns the run's state, or nil and why.
Server.RUN_LEAST = 15 -- seconds at the least from loading to unloading (a real drive)
function Server.supply(self: Server, userId: number, kindId: any, step: any): (any, string?)
	local kind = Rules.kind(kindId)
	if not kind or not self:load(userId) then
		return nil, "busy"
	end
	local shop = self.recs[userId].owned[kind.id]
	local i = self:spotOf(userId, kind.id)
	if not shop or not i then
		return nil, "none"
	end
	local run = self.runs[userId]
	local now = self.mods.now()
	local depot = BizSpots.depot(kind.id)
	local drop = BizSpots.drop(kind.id, i)
	if not depot or not drop then
		return nil, "busy"
	end
	local function near(st: any): boolean
		local pos, seated = self.mods.feet(userId)
		return pos ~= nil and seated == true and flat(pos, st.cx, st.cz) <= BizSpots.LOAD_REACH
	end
	if step == "cancel" then
		self.runs[userId] = nil
		tell(self, userId)
		return { kind = kind.id, step = "off" }, nil
	elseif step == "start" then
		if shop.stock >= kind.stock then
			return nil, "full"
		end
		if shop.due then
			return nil, "coming"
		end
		self.runs[userId] = { kind = kind.id, loaded = nil }
		tell(self, userId)
		return { kind = kind.id, step = "depot" }, nil
	end
	if not run or run.kind ~= kind.id then
		return nil, "none"
	end
	if step == "load" then
		if run.loaded then
			return { kind = kind.id, step = "drop" }, nil
		end
		if not near(depot) then
			return nil, "far"
		end
		run.loaded = now
		tell(self, userId)
		return { kind = kind.id, step = "drop" }, nil
	elseif step == "unload" then
		if not run.loaded then
			return nil, "empty"
		end
		if now - run.loaded < Server.RUN_LEAST then
			return nil, "quick"
		end
		if not near(drop) then
			return nil, "far"
		end
		self.runs[userId] = nil
		shop.stock = kind.stock
		shop.fresh = Rules.FRESH
		shop.due = nil
		self.dirty[userId] = true
		self.mods.pay(userId, 0, Rules.SUPPLY_XP, 0)
		if self.mods.quest then
			pcall(self.mods.quest :: any, userId, "supplyRuns", 1)
		end
		self:save(userId)
		tell(self, userId)
		if self.shifts[userId] then
			showSpot(self, kind.id, i)
		end
		return { kind = kind.id, step = "done", xp = Rules.SUPPLY_XP }, nil
	end
	return nil, "busy"
end

-- Empties a manager's till into the town. Returns the coins, or nil and why.
function Server.collect(self: Server, userId: number, kindId: any): (number?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	if not kind or not self:load(userId) then
		return nil, "busy"
	end
	local shop = self.recs[userId].owned[kind.id]
	if not shop or not shop.manager then
		return nil, "none"
	end
	if not self.mods.ready(userId) then
		return nil, "busy"
	end
	local now = clock(self)
	local coins = 0
	local ok = change(self, userId, function(r: any): boolean
		local s = r.owned[kind.id]
		if not s or not s.manager then
			return false
		end
		coins = Rules.till(kind, now - s.till)
		if coins <= 0 then
			return false
		end
		s.till = now
		s.taken += coins
		r.taken += coins
		return true
	end)
	if not ok then
		return nil, if coins <= 0 then "empty" else "busy"
	end
	self.mods.pay(userId, coins, 0, 0)
	takeCoins(self, userId, coins)
	Server.milestones(self, userId)
	tell(self, userId)
	return coins, nil
end

-- ---- Shifts ------------------------------------------------------------------------------------

-- Where to stand to open a spot: (x, z) and how near.
function Server.openAt(kind: string, i: number): (number?, number?, number)
	local s = BizSpots.get(kind, i)
	if not s then
		return nil, nil, 0
	end
	if kind == "cart" then
		local x, z = BizSpots.out(s.x, s.z, s.yaw, BizSpots.CART_SELLER[1], BizSpots.CART_SELLER[2])
		return x, z, Server.OPEN_REACH
	end
	local row = BizSpots.ROW[kind]
	if row then
		local x, z = BizSpots.out(s.x, s.z, s.yaw, row.stand[1], row.stand[2])
		return x, z, Server.OPEN_REACH
	end
	local x, z = BizSpots.out(s.x, s.z, s.yaw, 0, 15)
	return x, z, Server.SHOP_REACH
end

-- Opens a shift at your business (on foot, standing at it). Returns true, or nil and why.
function Server.open(self: Server, userId: number, kindId: any): (boolean?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	if not kind or not self:load(userId) then
		return nil, "busy"
	end
	if not self.recs[userId].owned[kind.id] then
		return nil, "none"
	end
	local i = self:spotOf(userId, kind.id)
	if not i then
		return nil, "full"
	end
	local x, z, reach = Server.openAt(kind.id, i)
	local pos, seated = self.mods.feet(userId)
	if not pos or not x or seated or flat(pos, x :: number, z :: number) > reach then
		return nil, "far"
	end
	if self.helping[userId] then
		self:leave(userId)
	end
	local old = self.shifts[userId]
	if old and old.kind == kind.id then
		return true, nil
	end
	if old then
		self:close(userId)
	end
	-- (The queue keeps from one shift to the next in a visit: closing and opening again brings no
	-- one new. The first shift of a visit opens with one customer at the counter.)
	self.queues[userId] = self.queues[userId] or {}
	local q = self.queues[userId][kind.id] or { credit = 0, waiting = 1 }
	local now = self.mods.now()
	self.shifts[userId] = { kind = kind.id, last = now, credit = q.credit, waiting = q.waiting, order = nil, orderAt = now, away = nil, served = 0, earned = 0 }
	self:step(userId)
	tell(self, userId)
	showSpot(self, kind.id, i)
	return true, nil
end

-- Ends the shift. Returns what it earned: { served, earned }.
function Server.close(self: Server, userId: number): any
	local sh = self.shifts[userId]
	if not sh then
		return { served = 0, earned = 0 }
	end
	self.shifts[userId] = nil
	-- (A test drive under way goes on to its end; a finished one with nobody to sell to is dropped.)
	local d = self.drives[userId]
	if d and d.done then
		self.drives[userId] = nil
	end
	-- (Its friends are off too.)
	for helper in sh.crew or {} do
		self.helping[helper] = nil
		tell(self, helper)
	end
	self.queues[userId] = self.queues[userId] or {}
	self.queues[userId][sh.kind] = { credit = sh.credit, waiting = sh.waiting }
	self:save(userId)
	tell(self, userId)
	showSpot(self, sh.kind, self:spotOf(userId, sh.kind))
	return { served = sh.served, earned = sh.earned }
end

-- Joins a friend's open shift (standing at their counter). Returns true, or nil and why.
function Server.help(self: Server, userId: number, ownerId: any): (boolean?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	if type(ownerId) ~= "number" or ownerId == userId then
		return nil, "none"
	end
	local sh = self.shifts[ownerId]
	if not sh then
		return nil, "closed"
	end
	if self.helping[userId] == ownerId then
		return true, nil
	end
	local n = 0
	for _ in sh.crew or {} do
		n += 1
	end
	if n >= Rules.HELPERS then
		return nil, "crew full"
	end
	local i = self:spotOf(ownerId, sh.kind)
	local x, z
	if i then
		x, z = Server.openAt(sh.kind, i)
	end
	local pos, seated = self.mods.feet(userId)
	if not pos or not x or seated or flat(pos, x :: number, z :: number) > Rules.HELP_REACH then
		return nil, "far"
	end
	-- (Off any shift of their own, or any other friend's, first.)
	if self.shifts[userId] then
		self:close(userId)
	end
	if self.helping[userId] then
		self:leave(userId)
	end
	sh.crew = sh.crew or {}
	;(sh.crew :: any)[userId] = 0
	self.helping[userId] = ownerId
	tell(self, ownerId)
	return true, nil
end

-- Steps off a friend's shift.
function Server.leave(self: Server, userId: number): any
	local ownerId = self.helping[userId]
	self.helping[userId] = nil
	local sh = ownerId and self.shifts[ownerId]
	if sh and sh.crew then
		sh.crew[userId] = nil
		tell(self, ownerId :: number)
	end
	tell(self, userId)
	return { served = 0, earned = 0 }
end

-- Buys a visitor's treat at someone's open business (standing at it). The owner is paid the same
-- from the game, up to TREATS_DAY a day. Returns { treat, paid }, or nil and why.
function Server.treat(self: Server, userId: number, kindId: any, i: any): (any, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local kind = Rules.kind(kindId)
	local t = kind and Rules.TREATS[kind.id]
	if not kind or not t or type(i) ~= "number" then
		return nil, "none"
	end
	local ownerId = self.spots[kind.id] and self.spots[kind.id][i]
	if not ownerId or ownerId == userId then
		return nil, "none"
	end
	if t.effect == "TestDrive" and (self.drives[userId] or not self.mods.testDrive) then
		return nil, "busy"
	end
	local sh = self.shifts[ownerId]
	if not sh or sh.kind ~= kind.id then
		return nil, "closed"
	end
	local x, z = Server.openAt(kind.id, i)
	local pos = self.mods.feet(userId)
	if not pos or not x or flat(pos, x :: number, z :: number) > Rules.TREAT_REACH then
		return nil, "far"
	end
	if not self.mods.ready(userId) then
		return nil, "busy"
	end
	if not self.mods.spend(userId, Rules.TREAT, "business treat") then
		return nil, "coins"
	end
	-- (The owner's pay, from the game, counted per day.)
	local rec = self.recs[ownerId]
	local day = math.floor(clock(self) / 86400)
	local paid = false
	if rec then
		if rec.treatDay ~= day then
			rec.treatDay, rec.treats = day, 0
		end
		if (rec.treats or 0) < Rules.TREATS_DAY then
			rec.treats = (rec.treats or 0) + 1
			paid = true
			self.mods.pay(ownerId, Rules.TREAT, 0, 0)
			sh.earned += Rules.TREAT
			self.dirty[ownerId] = true
		end
	end
	if t.effect == "TyreFix" then
		-- (Kept on their record till a flat tyre comes along: Server.tyres.)
		if not (self.mods.fixFlat and self.mods.fixFlat(userId)) and self.recs[userId] then
			if change(self, userId, function(r: any): boolean
				r.tyre = true
				return true
			end) then
				self.recs[userId].tyre = true
			end
		end
	elseif t.effect == "TestDrive" then
		-- (A showroom car of the dice's choosing, from the owner's forecourt; nothing to win.)
		local it = kind.items[1 + math.floor(self.mods.random() * #kind.items) % #kind.items]
		Server.startDrive(self, userId, kind.id, i, it, true)
	elseif self.mods.treat then
		self.mods.treat(userId, t.effect, t.time)
	end
	-- (The owner's screen says who bought one.)
	local old = self.news[ownerId]
	self.news[ownerId] = { who = if self.mods.who then self.mods.who(userId) else "", n = (if old then old.n else 0) + 1, paid = paid }
	tell(self, ownerId)
	return { treat = kind.id, paid = paid }, nil
end

local function needsGrill(kind: Rules.Kind, order: { string }): boolean
	for _, it in kind.items do
		if (it.grill or it.bolt) and table.find(order, it.id) then
			return true
		end
	end
	return false
end

-- ---- Milestones and the TOP BUSINESS board --------------------------------------------------------

-- Gives what milestones (bits) won: their coins and gems, titles, aura and car. (The card is the
-- client's, when its view's ms gains the bit.)
local function award(self: Server, userId: number, bits: number)
	local coins, gems = 0, 0
	for _, m in Rules.MILESTONES do
		if bit32.band(bits, m.bit) ~= 0 then
			coins += m.coins
			gems += m.gems
			if m.title and self.mods.title then
				pcall(self.mods.title :: any, userId, m.title)
			end
			if m.aura and self.mods.aura then
				pcall(self.mods.aura :: any, userId, m.aura)
			end
			if m.car and self.mods.car then
				pcall(self.mods.car :: any, userId, m.car)
			end
		end
	end
	if coins > 0 or gems > 0 then
		self.mods.pay(userId, coins, 0, gems)
	end
end

-- Marks and gives any milestone newly reached (store first, so it's given once). Returns the bits.
function Server.milestones(self: Server, userId: number): number
	local rec = self.recs[userId]
	if not rec or bit32.band(Rules.reached(rec), bit32.bnot(rec.ms or 0)) == 0 then
		return 0
	end
	local won = 0
	local ok = change(self, userId, function(r: any): boolean
		won = bit32.band(Rules.reached(r), bit32.bnot(r.ms or 0))
		if won == 0 then
			return false
		end
		r.ms = bit32.bor(r.ms or 0, won)
		return true
	end)
	if not ok or won == 0 then
		return 0
	end
	award(self, userId, won)
	tell(self, userId)
	return won
end

-- Hands over what milestones already marked didn't manage to give (a title before the events
-- loaded, the aura, the Magnate before a publish put it in the game). Safe to call again.
function Server.catchup(self: Server, userId: number)
	local rec = self.recs[userId]
	if not rec then
		return
	end
	for _, m in Rules.MILESTONES do
		if bit32.band(rec.ms or 0, m.bit) == 0 then
			continue
		end
		if m.title and self.mods.title and self.mods.hasTitle and not (self.mods.hasTitle :: any)(userId, m.title) then
			pcall(self.mods.title :: any, userId, m.title)
		end
		if m.aura and self.mods.aura and self.mods.hasAura and (self.mods.hasAura :: any)(userId, m.aura) == false then
			pcall(self.mods.aura :: any, userId, m.aura)
		end
		if m.car and self.mods.car then
			pcall(self.mods.car :: any, userId, m.car)
		end
	end
end

-- This week's totals that moved on go to the board's store.
function Server.brags(self: Server)
	local week = weekOf(self)
	for userId in self.bragDue do
		self.bragDue[userId] = nil
		local rec = self.recs[userId]
		if rec and rec.week == week and (rec.weekTaken or 0) > 0 and self.mods.brag then
			pcall(self.mods.brag :: any, week, userId, rec.weekTaken, if self.mods.who then self.mods.who(userId) else `Player {userId}`)
		end
	end
end

-- The board's rows: this week's most coins taken, most first (BOARD_TOP rows at most).
function Server.board(self: Server): { any }
	local week = weekOf(self)
	if self.mods.top then
		local rows = (self.mods.top :: any)(week, Rules.BOARD_TOP)
		if rows then
			return rows
		end
	end
	local list = {}
	for userId, rec in self.recs do
		if rec.week == week and (rec.weekTaken or 0) > 0 then
			table.insert(list, { id = userId, name = if self.mods.who then self.mods.who(userId) else `Player {userId}`, coins = rec.weekTaken })
		end
	end
	table.sort(list, function(a, b)
		return a.coins > b.coins
	end)
	while #list > Rules.BOARD_TOP do
		table.remove(list)
	end
	return list
end

-- ---- The dealership's test drive -----------------------------------------------------------------

-- Puts a player in a showroom car on the forecourt of dealership spot i and starts the drive's
-- clock. treat: a visitor's spin (no order to sell). True if they're in the car.
function Server.startDrive(self: Server, userId: number, kindId: string, i: number, it: any, treat: boolean): boolean
	local marks = BizSpots.driveMarks(kindId, i)
	if not marks or not self.mods.testDrive or self.drives[userId] then
		return false
	end
	if not self.mods.testDrive(userId, it.car, it.paint or "#ffffff", marks.start.x, marks.start.z, marks.start.yaw) then
		return false
	end
	self.drives[userId] = { kind = kindId, spot = i, car = it.id, t0 = self.mods.now(), leg = 1, done = false, treat = treat, out = 0 }
	tell(self, userId)
	return true
end

-- The owner takes the buyer on a test drive in showroom car `carId` (standing at the showroom, the
-- shift open, a buyer waiting). True, or nil and why.
function Server.drive(self: Server, userId: number, carId: any): (boolean?, string?)
	if tooSoon(self, userId) then
		return nil, "slow down"
	end
	local sh = self.shifts[userId]
	if not sh or self.helping[userId] then
		return nil, "closed"
	end
	local kind = Rules.kind(sh.kind) :: Rules.Kind
	if not sh.order then
		return nil, "none"
	end
	local it = nil
	for _, x in kind.items do
		if x.id == carId and x.car then
			it = x
		end
	end
	if not it then
		return nil, "none"
	end
	local d = self.drives[userId]
	if d then
		return nil, if d.done then "done" else "driving"
	end
	local i = self:spotOf(userId, kind.id)
	local x, z = Server.openAt(kind.id, i :: number)
	local pos = self.mods.feet(userId)
	if not pos or not x or flat(pos, x :: number, z :: number) > Rules.AWAY then
		return nil, "far"
	end
	if not self.mods.ready(userId) then
		return nil, "busy"
	end
	if not Server.startDrive(self, userId, kind.id, i :: number, it, false) then
		return nil, "busy"
	end
	return true, nil
end

-- Every test drive moved on: the far marker, then back on the forecourt (done: the car's handed
-- back, and the owner can sell it). Out of the car for a few seconds or out of time: it's over.
function Server.driveTick(self: Server)
	local now = self.mods.now()
	for userId, d in self.drives do
		if d.done then
			continue
		end
		local marks = BizSpots.driveMarks(d.kind, d.spot)
		local pos, seated = self.mods.feet(userId)
		if self.mods.testing then
			seated = self.mods.testing(userId)
		end
		local over = not marks or not pos or now - d.t0 > Rules.DRIVE_TIME
		if not over and not seated then
			d.out += 1
			over = d.out > 6
		else
			d.out = 0
		end
		if over then
			self.drives[userId] = nil
			if self.mods.endDrive then
				pcall(self.mods.endDrive, userId)
			end
			tell(self, userId)
		elseif d.leg == 1 and flat(pos, marks.far.x, marks.far.z) <= Rules.DRIVE_REACH then
			d.leg = 2
			tell(self, userId)
		elseif d.leg == 2 and flat(pos, marks.back.x, marks.back.z) <= Rules.DRIVE_REACH then
			if self.mods.endDrive then
				pcall(self.mods.endDrive, userId)
			end
			if d.treat or not self.shifts[userId] then
				self.drives[userId] = nil
			else
				d.done = true
			end
			tell(self, userId)
		end
	end
end

-- Tyre Fixes waiting for a flat tyre: any that finds one mends it, and is used up.
function Server.tyres(self: Server)
	if not self.mods.fixFlat then
		return
	end
	for userId, rec in self.recs do
		if rec.tyre and self.mods.fixFlat(userId) then
			rec.tyre = nil
			change(self, userId, function(r: any): boolean
				r.tyre = nil
				return true
			end)
		end
	end
end

-- A delivery that's due lands. Returns whether it did.
local function landed(self: Server, userId: number, kindId: string): boolean
	local rec = self.recs[userId]
	local shop = rec and rec.owned[kindId]
	local kind = Rules.kind(kindId)
	if shop and kind and shop.due and self.mods.now() >= shop.due then
		shop.due = nil
		shop.stock = kind.stock
		self.dirty[userId] = true
		return true
	end
	return false
end

-- Moves a shift on to now: customers arrive, the front one orders, and a shift whose owner walked
-- off closes. Returns whether anything a screen shows changed.
function Server.step(self: Server, userId: number): boolean
	local sh = self.shifts[userId]
	local rec = self.recs[userId]
	if not sh or not rec then
		return false
	end
	local kind = Rules.kind(sh.kind) :: Rules.Kind
	local shop = rec.owned[sh.kind]
	if not shop then
		self.shifts[userId] = nil
		return true
	end
	local now = self.mods.now()
	local dt = math.max(0, now - sh.last)
	sh.last = now
	local changed = false
	-- (Walked off: closes AWAY_FOR seconds later, unless they come back.)
	local i = self:spotOf(userId, sh.kind)
	local x, z
	if i then
		x, z = Server.openAt(sh.kind, i)
	end
	local pos = self.mods.feet(userId)
	-- (Out on the dealership's test drive isn't walking off.)
	local driving = self.drives[userId] ~= nil
	if not driving and (not pos or not x or flat(pos, x :: number, z :: number) > Rules.AWAY) then
		sh.away = sh.away or now
		if now - (sh.away :: number) >= Rules.AWAY_FOR then
			self:close(userId)
			return true
		end
	else
		sh.away = nil
	end
	if landed(self, userId, sh.kind) then
		changed = true
		tell(self, userId)
	end
	-- (A friend who walks off is off the shift.)
	local workers = 1
	for helper in sh.crew or {} do
		local hp = self.mods.feet(helper)
		if not hp or not x or flat(hp, x :: number, z :: number) > Rules.AWAY or self.helping[helper] ~= userId then
			(sh.crew :: any)[helper] = nil
			if self.helping[helper] == userId then
				self.helping[helper] = nil
			end
			tell(self, helper)
			changed = true
		else
			workers += 1
		end
	end
	-- (No one new comes in for what isn't in stock: those waiting can still be served.)
	if sh.waiting < Rules.QUEUE and sh.waiting < shop.stock then
		local stars = Rules.stars(shop.recent, shop.decor)
		local gap = Rules.gap(kind, shop.decor, stars, Rules.rush(self.mods.hour())) / Rules.crew(workers)
		sh.credit += dt / gap
		while sh.credit >= 1 and sh.waiting < Rules.QUEUE and sh.waiting < shop.stock do
			sh.waiting += 1
			sh.credit -= 1
			changed = true
		end
	end
	if sh.waiting >= Rules.QUEUE or sh.waiting >= shop.stock then
		sh.credit = 0
	end
	if sh.waiting > shop.stock then
		sh.waiting = shop.stock
		changed = true
	end
	if sh.waiting > 0 and not sh.order then
		sh.order = Rules.order(kind, self.mods.random)
		sh.orderAt = now
		changed = true
	end
	if changed then
		showSpot(self, sh.kind, i)
	end
	return changed
end

-- Serves the front customer. Returns { coins, xp, share (of the tip), right, stars } or nil and
-- why ("closed", "none", "quick").
function Server.serve(self: Server, who: number, picks: any, done: any): (any, string?)
	-- (A friend on someone's shift serves that shift's customer, and is paid for it.)
	local userId = self.helping[who] or who
	local sh = self.shifts[userId]
	if not sh then
		return nil, "closed"
	end
	self:step(userId)
	sh = self.shifts[userId]
	if who ~= userId and not (sh and sh.crew and sh.crew[who]) then
		return nil, "closed"
	end
	if not sh or not sh.order then
		return nil, if sh then "none" else "closed"
	end
	local rec = self.recs[userId]
	local kind = Rules.kind(sh.kind) :: Rules.Kind
	local shop = rec.owned[sh.kind]
	local order = sh.order :: { string }
	local now = self.mods.now()
	local took = now - sh.orderAt
	if took < Rules.least(#order, shop.kitchen, kind) then
		return nil, "quick"
	end
	if not self.mods.ready(who) then
		return nil, "busy"
	end
	-- (The dealership: only once the test drive's done, and only the car that was driven.)
	local drove = self.drives[userId]
	if kind.id == "dealer" then
		if who ~= userId or not drove or not drove.done then
			return nil, "drive"
		end
		picks = { drove.car }
		self.drives[userId] = nil
	end
	local right = Rules.matches(order, picks)
	local share = Rules.tipShare(took, #order, shop.kitchen, right, kind)
	-- (Off the grill's green, or a test drive that came back with a knock: served, but no tip.)
	if (needsGrill(kind, order) or kind.id == "dealer") and done ~= true then
		share = 0
	end
	local fresh = shop.fresh > 0
	local coins, xp = Rules.pay(kind, shop.menu, share, fresh)
	shop.stock = math.max(0, shop.stock - 1)
	if fresh then
		shop.fresh -= 1
	end
	local stars = Rules.rate(share, right)
	sh.order = nil
	sh.waiting = math.max(0, sh.waiting - 1)
	-- (What lands, with any 2x boost: the shift's tally shows that; the milestones count base pay.)
	local cm, xm = 1, 1
	if self.mods.boost then
		cm, xm = self.mods.boost(who, "coins") or 1, self.mods.boost(who, "xp") or 1
	end
	sh.served += 1
	if who == userId then
		sh.earned += coins * cm
	elseif sh.crew then
		sh.crew[who] = (sh.crew[who] or 0) + coins * cm
	end
	shop.recent = Rules.remember(shop.recent, stars)
	shop.served += 1
	shop.taken += coins
	rec.served += 1
	rec.taken += coins
	self.dirty[userId] = true
	self.mods.pay(who, coins, xp, 0)
	if who ~= userId then
		-- (The owner's share of a friend's order, from the game.)
		local bonus = math.floor(coins * Rules.HELP_BONUS + 0.5)
		if bonus > 0 then
			self.mods.pay(userId, bonus, 0, 0)
			sh.earned += bonus
		end
	end
	if self.mods.served then
		self.mods.served(who, sh.kind, coins * cm, xp * xm, share)
	end
	takeCoins(self, userId, coins)
	Server.milestones(self, userId)
	-- (The next customer steps up.)
	self:step(userId)
	if (self.saved[userId] or 0) + Server.SAVE_EVERY < now then
		self.saved[userId] = now
		self:save(userId)
	end
	tell(self, userId)
	showSpot(self, sh.kind, self:spotOf(userId, sh.kind))
	return { coins = coins * cm, xp = xp * xm, share = share, right = right, fresh = fresh, stars = Rules.stars(shop.recent, shop.decor) }, nil
end

-- What a player's own screen gets (their "Biz" attribute): each business they own with its spot,
-- stars, upgrades, till, and the shift running.
function Server.view(self: Server, userId: number): any
	local rec = self.recs[userId]
	if not rec and not self.helping[userId] and not self.drives[userId] then
		return nil
	end
	rec = rec or Rules.fresh()
	local now = clock(self)
	local out: any = { owned = {}, served = rec.served, taken = rec.taken, ms = rec.ms or 0 }
	for id, s in rec.owned do
		local kind = Rules.kind(id) :: Rules.Kind
		out.owned[id] = {
			name = s.name,
			color = s.color,
			design = s.design,
			symbol = s.symbol,
			named = s.named,
			kitchen = s.kitchen,
			menu = s.menu,
			decor = s.decor,
			manager = s.manager,
			till = if s.manager then Rules.till(kind, now - s.till) else 0,
			stars = Rules.stars(s.recent, s.decor),
			served = s.served,
			taken = s.taken,
			spot = self:spotOf(userId, id),
			stock = s.stock,
			fresh = s.fresh,
			due = if s.due then math.max(0, math.ceil(s.due - self.mods.now())) else nil,
		}
	end
	local run = self.runs[userId]
	if run then
		local i = self:spotOf(userId, run.kind)
		local depot, drop = BizSpots.depot(run.kind), i and BizSpots.drop(run.kind, i)
		out.run = { kind = run.kind, loaded = run.loaded ~= nil, depot = depot and depot.key, drop = drop and drop.key, spot = i }
	end
	local sh = self.shifts[userId]
	if sh then
		local crew = 0
		for _ in sh.crew or {} do
			crew += 1
		end
		out.shift = { kind = sh.kind, waiting = sh.waiting, order = sh.order, served = sh.served, earned = sh.earned, away = sh.away ~= nil, crew = crew }
	end
	local d = self.drives[userId]
	if d then
		-- (The test drive: which car, which leg, done, and where the markers are.)
		local marks = BizSpots.driveMarks(d.kind, d.spot)
		out.drive = { car = d.car, leg = d.leg, done = d.done, treat = d.treat, left = math.max(0, Rules.DRIVE_TIME - (self.mods.now() - d.t0)), far = marks and { marks.far.x, marks.far.z }, back = marks and { marks.back.x, marks.back.z } }
	end
	if sh and self.news[userId] then
		out.shift.treat = self.news[userId]
	end
	-- (On a friend's shift: theirs, with whose it is and where.)
	local ownerId = self.helping[userId]
	local osh = ownerId and self.shifts[ownerId]
	if osh then
		local orec = self.recs[ownerId :: number]
		local oshop = orec and orec.owned[osh.kind]
		out.shift = { kind = osh.kind, waiting = osh.waiting, order = osh.order, served = osh.served, earned = if osh.crew then osh.crew[userId] or 0 else 0, away = false, helping = ownerId, owner = if oshop then oshop.name else "", spot = self:spotOf(ownerId :: number, osh.kind), stock = if oshop then oshop.stock else nil, kitchen = if oshop then oshop.kitchen else 0 }
	end
	return out
end

-- Where to arrive when you travel to a spot (the Warp menu's MY BUSINESS): (x, z) on foot just
-- in front of it, and the point to face.
Server.ARRIVE_NEAR = 7
function Server.arrive(kind: string, i: number): (number?, number?, number?, number?)
	local s = BizSpots.get(kind, i)
	if not s then
		return nil, nil, nil, nil
	end
	if kind == "cart" then
		local x, z = BizSpots.out(s.x, s.z, s.yaw, 0, 11)
		return x, z, s.x, s.z
	end
	if BizSpots.ROW[kind] and s.ring then
		-- (Auto Row: at its hoop, a step from where the shift opens (the wash's kiosk, the garage's
		-- lift), facing it.)
		-- (At most ARRIVE_NEAR from it on the way to the hoop: the garage's and dealership's hoops
		-- stand 16-17 studs off, past where a shift opens. Studio play-test 2026-12-25.)
		local fx, fz = Server.openAt(kind, i)
		local dx, dz = s.ring.x - (fx :: number), s.ring.z - (fz :: number)
		local d = math.sqrt(dx * dx + dz * dz)
		local k = if d > Server.ARRIVE_NEAR then Server.ARRIVE_NEAR / d else 1
		return (fx :: number) + dx * k, (fz :: number) + dz * k, fx, fz
	end
	local x, z = BizSpots.out(s.x, s.z, s.yaw, 0, -7)
	local fx, fz = BizSpots.out(s.x, s.z, s.yaw, 0, 5)
	return x, z, fx, fz
end

-- The running server (server/init's Warp travel asks it where your business is).
Server.live = nil :: Server?

-- ---- On Roblox ---------------------------------------------------------------------------------

export type RobloxMods = {
	ready: (userId: number) -> boolean,
	level: (userId: number) -> number,
	pay: (userId: number, coins: number, xp: number, gems: number) -> boolean,
	spend: (userId: number, coins: number, what: string) -> boolean,
	hour: () -> number,
	boost: ((userId: number, kind: "coins" | "xp") -> number)?,
}

function Server.roblox(remotes: Instance, mods: RobloxMods): Server
	local Players = game:GetService("Players")
	local DataStoreService = game:GetService("DataStoreService")
	local HttpService = game:GetService("HttpService")
	local TextService = game:GetService("TextService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Rules.STORE)
	end)
	local memory: { [string]: any } = {}
	local remote = Instance.new("RemoteFunction")
	remote.Name = Server.REMOTE
	remote.Parent = remotes
	-- Every spot's sign, owner and queue, for every screen.
	local board = Instance.new("Folder")
	board.Name = "BizSpots"
	board.Parent = ReplicatedStorage
	local rng = Random.new()
	local boardCache: { week: string, at: number, rows: { any } }? = nil
	local names: { [string]: boolean } = {}
	local self: Server
	local function player(userId: number): Player?
		return Players:GetPlayerByUserId(userId)
	end
	self = Server.new({
		now = os.clock,
		clock = os.time,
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
		level = mods.level,
		pay = mods.pay,
		spend = mods.spend,
		treat = mods.treat,
		fixFlat = mods.fixFlat,
		spendGems = mods.spendGems,
		testDrive = mods.testDrive,
		endDrive = mods.endDrive,
		quest = mods.quest,
		questSet = mods.questSet,
		title = mods.title,
		hasTitle = mods.hasTitle,
		aura = mods.aura,
		hasAura = mods.hasAura,
		car = mods.car,
		week = function(): string
			local EventDefs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventDefs")) :: any
			return EventDefs.weekKey(os.time())
		end,
		-- (OrderedDataStore "<BOARD>_<week>": coins taken this week, most first; BOARD_INFO
		-- "<week>_<id>" = their name.)
		brag = function(week: string, userId: number, coins: number, name: string)
			task.spawn(function()
				pcall(function()
					DataStoreService:GetOrderedDataStore(`{Server.BOARD}_{week}`):SetAsync(tostring(userId), math.floor(coins))
				end)
				if not names[`{week}_{userId}`] then
					names[`{week}_{userId}`] = true
					pcall(function()
						DataStoreService:GetDataStore(Server.BOARD_INFO):SetAsync(`{week}_{userId}`, { n = name })
					end)
				end
				boardCache = nil
			end)
		end,
		top = function(week: string, n: number): { any }?
			local c = boardCache
			if c and c.week == week and os.clock() - c.at < 60 then
				return c.rows
			end
			local ok, page = pcall(function()
				return DataStoreService:GetOrderedDataStore(`{Server.BOARD}_{week}`):GetSortedAsync(false, n):GetCurrentPage()
			end)
			if not ok or type(page) ~= "table" then
				return if c then c.rows else nil
			end
			local rows = {}
			for _, e in page do
				local id = tonumber(e.key)
				if not id or type(e.value) ~= "number" then
					continue
				end
				local info: any = nil
				pcall(function()
					info = DataStoreService:GetDataStore(Server.BOARD_INFO):GetAsync(`{week}_{id}`)
				end)
				table.insert(rows, { id = id, name = if type(info) == "table" then tostring(info.n or "Owner") else "Owner", coins = e.value })
			end
			boardCache = { week = week, at = os.clock(), rows = rows }
			return rows
		end,
		testing = function(userId: number): boolean
			local p = player(userId)
			local c = p and p.Character and p.Character:FindFirstChild("Car")
			return c ~= nil and c:GetAttribute("TestDrive") ~= nil
		end,
		hour = mods.hour,
		boost = mods.boost,
		feet = function(userId: number): (any, boolean)
			local p = player(userId)
			local character = p and p.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			if not p or not root or not hum then
				return nil, false
			end
			local seated = hum.SeatPart ~= nil or p:GetAttribute("Driving") == true
			return root.Position, seated
		end,
		who = function(userId: number): string
			local p = player(userId)
			return if p then p.DisplayName else ""
		end,
		filter = function(userId: number, text: string): string?
			local ok, out = pcall(function()
				local r = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
				return r:GetNonChatStringForBroadcastAsync()
			end)
			return if ok and type(out) == "string" then out else nil
		end,
		changed = function(userId: number)
			local p = player(userId)
			local v = self:view(userId)
			if p and v then
				p:SetAttribute("Biz", HttpService:JSONEncode(v))
			elseif p and string.find(tostring(p:GetAttribute("Biz") or ""), '"helping"', 1, true) then
				-- (Off a friend's shift before their own record loaded: nothing to show.)
				p:SetAttribute("Biz", nil)
			end
		end,
		spot = function(kind: string, i: number, info: string?)
			board:SetAttribute(`{kind}_{i}`, info)
		end,
	})

	remote.OnServerInvoke = function(p: Player, op: any, a: any, b: any, c: any): any
		local id = p.UserId
		local result: any, why: string? = nil, nil
		if op == "buy" then
			result, why = self:buy(id, a, b)
		elseif op == "name" then
			result, why = self:name(id, a, b, c)
		elseif op == "upgrade" then
			result, why = self:upgrade(id, a, b)
		elseif op == "hire" then
			result, why = self:hire(id, a)
		elseif op == "collect" then
			result, why = self:collect(id, a)
		elseif op == "open" then
			result, why = self:open(id, a)
		elseif op == "close" then
			result = if self.helping[id] then self:leave(id) else self:close(id)
		elseif op == "help" then
			result, why = self:help(id, a)
		elseif op == "drive" then
			result, why = self:drive(id, a)
		elseif op == "treat" then
			result, why = self:treat(id, a, b)
		elseif op == "serve" then
			result, why = self:serve(id, a, b)
		elseif op == "deliver" then
			result, why = self:deliver(id, a)
		elseif op == "supply" then
			result, why = self:supply(id, a, b)
		end
		return { ok = result ~= nil, data = result, why = why }
	end

	-- Every shift moves on twice a second; the till and stars on each owner's screen each minute.
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(0.5)
			tick += 1
			for userId in self.shifts do
				local ok, moved = pcall(Server.step, self, userId)
				if ok and moved then
					self.mods.changed(userId)
				end
			end
			if tick % 4 == 0 then
				for userId, rec in self.recs do
					for id in rec.owned do
						if landed(self, userId, id) then
							self.mods.changed(userId)
						end
					end
				end
			end
			if tick % 40 == 0 then
				pcall(Server.tyres, self)
			end
			if tick % 120 == 0 then
				-- (The board: this minute's totals to its store, its rows for every screen.)
				task.spawn(function()
					pcall(Server.brags, self)
					local ok, rows = pcall(Server.board, self)
					if ok then
						local out = {}
						for k, r in rows do
							out[k] = { n = r.name, c = r.coins }
						end
						pcall(function()
							remotes:SetAttribute(Rules.BOARD_ATTR, HttpService:JSONEncode(out))
						end)
					end
				end)
			end
			local okD, errD = pcall(Server.driveTick, self)
			if not okD then
				warn("[Business] drives: " .. tostring(errD))
			end
			if tick % 120 == 0 then
				for userId in self.recs do
					if self.dirty[userId] and not self.shifts[userId] then
						task.spawn(Server.save, self, userId)
					end
					self.mods.changed(userId)
				end
			end
		end
	end)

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
			end
			-- Once their town (and titles) are in: milestones reached before they came in or
			-- before this update, what earlier ones didn't manage to give, and the goals' stat.
			for _ = 1, 30 do
				if not p.Parent or (self.recs[p.UserId] and self.mods.ready(p.UserId)) then
					break
				end
				task.wait(2)
			end
			task.wait(5)
			local rec = self.recs[p.UserId]
			if p.Parent and rec and self.mods.ready(p.UserId) then
				pcall(Server.milestones, self, p.UserId)
				pcall(Server.catchup, self, p.UserId)
				if self.mods.questSet and Rules.count(rec) > 0 then
					pcall(self.mods.questSet :: any, p.UserId, "bizOwned", Rules.count(rec))
				end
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
	Server.live = self
	game:BindToClose(function()
		for userId in self.recs do
			pcall(Server.save, self, userId)
		end
	end)
	return self
end

return Server
