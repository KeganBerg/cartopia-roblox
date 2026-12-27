--!strict
-- Car trades between two players in this server (Roblox only; the menu is client/Panels/Trade, the
-- booth shared/TradingPost). Kegan's rules (2026-12-09):
--
--   * Cars for cars only: each side puts in 1 to MAX cars. No coins, gems or Robux, and no text.
--   * Tradable: cars won from Lucky Roll (shinies too), bought with coins, from crates or rescued.
--     Never Robux pack cars, gem cars or Star Pass (season) cars (Trades.tradable).
--   * A trade is asked for and answered (INVITE seconds). In the trade both see both offers. Any
--     change to an offer un-readies both. Both Ready starts a COUNTDOWN, then each must Confirm.
--   * COOLDOWN seconds between a player's trades.
--   * A PI limit on what a player can GET (Kegan, 2026-12-27: "so new players can't just get the best
--     cars immediately ... based on their TOP PI"): the top PI of the cars they got themselves, plus
--     STEP. Tuning counts, as on the garage's PI. Cars that came from a trade (car.traded) never
--     raise it, so trades can't be chained up to the best cars, nor one lent to lift a friend's
--     limit; and trading their own top car away doesn't lower it (stats.tradePi, server/init).
--
-- The swap itself (mods.commit) is done by server/init: it writes a journal of the trade for both
-- players before changing either town, so a server that stops between the two saves can't copy or
-- lose a car (the journal is applied again when they next join, unless their save already has
-- it). This module is the rules and the state; it never touches a DataStore, so tests can run it.

local Trades = {}
Trades.__index = Trades

Trades.MAX = 4 -- cars on each side
Trades.INVITE = 30 -- seconds a trade request stays open
Trades.COUNTDOWN = 5 -- seconds from both Ready to Confirm opening
Trades.COOLDOWN = 30 -- seconds between a player's trades
Trades.ASK_AGAIN = 20 -- seconds before asking the same player again after a no
Trades.IDLE = 300 -- a trade nobody touches for this long closes
Trades.STEP = 5 -- how far over their own top PI a car they get may be
Trades.FLOOR = 30 -- the top PI of a player with no car of their own (about the starter cars')

export type Mods = {
	clock: () -> number,
	-- Sends one player's game a message.
	send: (userId: number, payload: any) -> (),
	-- In this server with their town open (and their journal checked).
	here: (userId: number) -> boolean,
	-- The player's cars (the town's save.cars), or nil.
	cars: (userId: number) -> { any }?,
	-- A car's catalog entry (data.carDef).
	def: (model: string) -> any?,
	-- A car's PI, with its tuning, or nil if it can't be worked out (then it can't be traded).
	pi: (car: any) -> number?,
	-- The top PI of their own cars at their last trade (stats.tradePi), or nil.
	best: (userId: number) -> number?,
	name: (userId: number) -> string,
	-- Swaps the cars and saves both towns. Yields.
	commit: (a: number, aGive: { string }, b: number, bGive: { string }) -> (boolean, string?),
}

type Invite = { id: string, from: number, to: number, at: number }
type Trade = {
	id: string,
	a: number,
	b: number,
	offers: { [number]: { string } },
	ready: { [number]: boolean },
	confirm: { [number]: boolean },
	stage: string, -- "pick" | "count" | "confirm" | "commit"
	countAt: number?,
	at: number, -- last change
}

export type Trades = typeof(setmetatable(
	{} :: {
		mods: Mods,
		seq: number,
		invites: { [string]: Invite },
		trades: { [string]: Trade },
		of: { [number]: string },
		cool: { [number]: number },
		asked: { [string]: number },
	},
	Trades
))

function Trades.new(mods: Mods): Trades
	return setmetatable({ mods = mods, seq = 0, invites = {}, trades = {}, of = {}, cool = {}, asked = {} }, Trades)
end

-- Whether a car of this catalog entry may be traded, and why not.
function Trades.tradable(def: any): (boolean, string?)
	if type(def) ~= "table" then
		return false, "unknown"
	end
	-- (The Lucky Roll's own cars are pack cars to the web rules, so nothing sells them, but they
	-- trade like any other rolled car.)
	-- (A Sparkplug Customs build is the player's own: never traded.)
	if def.custom then
		return false, "custom"
	end
	if def.pack and not def.roll then
		return false, "pack"
	end
	if type(def.bucks) == "number" and def.bucks > 0 then
		return false, "gems"
	end
	if def.season then
		return false, "pass"
	end
	if def.parked then
		return false, "parked"
	end
	return true, nil
end

-- The Top Towns prize cars (server/Ratings), whose uids look like a traded car's.
local PRIZES = { singularity = true, prism = true, orbita = true, hover = true }

-- Whether a car came from a trade. (Cars traded before 2026-12-27 have no mark, only the uid
-- server/init's commit gives them: "t" and 14 hex digits.)
function Trades.wasTraded(car: any): boolean
	if car.traded then
		return true
	end
	local uid = car.uid
	return type(uid) == "string" and #uid == 15 and string.match(uid, "^t%x+$") ~= nil and not PRIZES[car.model]
end

-- The top PI of the cars a player got themselves (`best`: what it was at their last trade).
function Trades.topPi(cars: { any }?, pi: (any) -> number?, best: number?): number
	local top = math.max(Trades.FLOOR, best or 0)
	for _, c in (cars or {}) :: { any } do
		if not Trades.wasTraded(c) then
			top = math.max(top, pi(c) or 0)
		end
	end
	return top
end

local function deepClone(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepClone(x)
	end
	return out
end
Trades.deepClone = deepClone

-- The town's state after giving away the cars with uids `give` and getting the cars `get`: the
-- whole state, for setState(next, true) (so fields can be cleared). Cars given away leave the
-- garage, any building they were parked at, the showcase and the race car slot.
function Trades.apply(state: any, give: { string }, get: { any }): any
	local drop: { [string]: boolean } = {}
	for _, uid in give do
		drop[uid] = true
	end
	local have: { [string]: boolean } = {}
	local cars = {}
	for _, c in state.cars or {} do
		if not drop[c.uid] then
			table.insert(cars, c)
			have[c.uid] = true
		end
	end
	for _, c in get do
		if not have[c.uid] then
			table.insert(cars, deepClone(c))
			have[c.uid] = true
		end
	end
	local nextState = table.clone(state)
	nextState.cars = cars
	local buildings = {}
	for _, b in state.buildings or {} do
		if type(b) == "table" and b.car and drop[b.car] then
			local nb = table.clone(b)
			nb.car = nil
			table.insert(buildings, nb)
		else
			table.insert(buildings, b)
		end
	end
	nextState.buildings = buildings
	if state.showcase then
		local show = {}
		for _, u in state.showcase do
			if not drop[u] then
				table.insert(show, u)
			end
		end
		nextState.showcase = show
	end
	if state.raceCar and drop[state.raceCar] then
		nextState.raceCar = if cars[1] then cars[1].uid else nil
	end
	if state.selectedCar and drop[state.selectedCar] then
		nextState.selectedCar = nil
	end
	return nextState
end

function Trades._prune(self: Trades)
	local now = self.mods.clock()
	for id, inv in self.invites do
		if now - inv.at > Trades.INVITE then
			self.invites[id] = nil
		end
	end
end

local function carById(list: { any }?, uid: string): any?
	for _, c in (list or {}) :: { any } do
		if c.uid == uid then
			return c
		end
	end
	return nil
end

-- The highest PI this player may be given in a trade.
function Trades.limit(self: Trades, userId: number): number
	return Trades.topPi(self.mods.cars(userId), self.mods.pi, self.mods.best(userId)) + Trades.STEP
end

-- What the menu shows of one side's offer.
function Trades._offerView(self: Trades, userId: number, uids: { string }): { any }
	local out = {}
	local cars = self.mods.cars(userId)
	for _, uid in uids do
		local c = carById(cars, uid)
		if c then
			table.insert(out, { uid = c.uid, model = c.model, color = c.color, finish = c.finish, skin = c.skin, trim = c.trim, upgrades = c.upgrades, pi = self.mods.pi(c) })
		end
	end
	return out
end

function Trades.view(self: Trades, t: Trade, me: number): any
	local them = if t.a == me then t.b else t.a
	local left = nil
	if t.stage == "count" and t.countAt then
		left = math.max(0, Trades.COUNTDOWN - (self.mods.clock() - t.countAt))
	end
	return {
		kind = "trade",
		id = t.id,
		stage = t.stage,
		left = left,
		me = { max = self:limit(me), offer = self:_offerView(me, t.offers[me]), ready = t.ready[me] == true, confirm = t.confirm[me] == true },
		them = { id = them, name = self.mods.name(them), max = self:limit(them), offer = self:_offerView(them, t.offers[them]), ready = t.ready[them] == true, confirm = t.confirm[them] == true },
	}
end

function Trades._push(self: Trades, t: Trade)
	for _, u in { t.a, t.b } do
		self.mods.send(u, self:view(t, u))
	end
end

function Trades._close(self: Trades, t: Trade, why: string, by: number?)
	self.trades[t.id] = nil
	if self.of[t.a] == t.id then
		self.of[t.a] = nil
	end
	if self.of[t.b] == t.id then
		self.of[t.b] = nil
	end
	for _, u in { t.a, t.b } do
		if u ~= by then
			self.mods.send(u, { kind = "closed", id = t.id, why = why, name = if by then self.mods.name(by) else nil })
		end
	end
end

-- The trade this player is in, or nil.
function Trades.tradeOf(self: Trades, userId: number): Trade?
	local id = self.of[userId]
	return if id then self.trades[id] else nil
end

-- Asks another player here to trade. Returns the request's id, or nil and why.
function Trades.request(self: Trades, from: number, to: number): (string?, string?)
	self:_prune()
	local now = self.mods.clock()
	if from == to then
		return nil, "no"
	end
	if not self.mods.here(from) then
		return nil, "town not loaded"
	end
	if not self.mods.here(to) then
		return nil, "not here"
	end
	if self.of[from] then
		return nil, "in a trade"
	end
	if self.of[to] then
		return nil, "they're trading"
	end
	if (self.cool[from] or 0) > now then
		return nil, "trade wait"
	end
	if (self.asked[`{from}:{to}`] or 0) > now then
		return nil, "wait"
	end
	for id, inv in self.invites do
		if inv.from == from and inv.to == to then
			return id, nil
		end
	end
	self.seq += 1
	local id = `q{self.seq}`
	self.invites[id] = { id = id, from = from, to = to, at = now }
	self.mods.send(to, { kind = "invite", id = id, from = from, name = self.mods.name(from), left = Trades.INVITE })
	return id, nil
end

-- The requests waiting for this player (for a menu opened after the popup went).
function Trades.invitesFor(self: Trades, userId: number): { any }
	self:_prune()
	local now = self.mods.clock()
	local out = {}
	for id, inv in self.invites do
		if inv.to == userId and self.mods.here(inv.from) then
			table.insert(out, { id = id, from = inv.from, name = self.mods.name(inv.from), left = math.ceil(Trades.INVITE - (now - inv.at)) })
		end
	end
	return out
end

-- Answers a request: yes opens the trade for both.
function Trades.answer(self: Trades, userId: number, id: string, yes: boolean): (boolean, string?)
	self:_prune()
	local inv = self.invites[id]
	if not inv or inv.to ~= userId then
		return false, "expired"
	end
	self.invites[id] = nil
	if not yes then
		self.asked[`{inv.from}:{inv.to}`] = self.mods.clock() + Trades.ASK_AGAIN
		self.mods.send(inv.from, { kind = "declined", name = self.mods.name(userId) })
		return true, nil
	end
	if not (self.mods.here(inv.from) and self.mods.here(userId)) then
		return false, "not here"
	end
	if self.of[inv.from] then
		return false, "they're trading"
	end
	if self.of[userId] then
		return false, "in a trade"
	end
	self.seq += 1
	local t: Trade = {
		id = `t{self.seq}`,
		a = inv.from,
		b = userId,
		offers = { [inv.from] = {}, [userId] = {} },
		ready = {},
		confirm = {},
		stage = "pick",
		at = self.mods.clock(),
	}
	self.trades[t.id] = t
	self.of[t.a] = t.id
	self.of[t.b] = t.id
	-- Any other requests between them are done with.
	for qid, q in self.invites do
		if q.to == t.a or q.to == t.b or q.from == t.a or q.from == t.b then
			self.invites[qid] = nil
		end
	end
	self:_push(t)
	return true, nil
end

-- Checks one side's offer against what they own now, and the PI limit of the player `to` who'd get
-- it. Returns why not, or nil.
function Trades._check(self: Trades, userId: number, uids: any, to: number): string?
	if type(uids) ~= "table" then
		return "bad"
	end
	if #uids > Trades.MAX then
		return "too many"
	end
	local cars = self.mods.cars(userId)
	if not cars then
		return "town not loaded"
	end
	local limit = self:limit(to)
	local seen: { [string]: boolean } = {}
	for i, uid in uids do
		if type(i) ~= "number" or type(uid) ~= "string" or seen[uid] then
			return "bad"
		end
		seen[uid] = true
		local c = carById(cars, uid)
		if not c then
			return "gone"
		end
		local ok, why = Trades.tradable(self.mods.def(c.model))
		if not ok then
			return why
		end
		local pi = self.mods.pi(c)
		if not pi or pi > limit then
			return "too fast"
		end
	end
	return nil
end

-- Sets this player's offer (the uids of their cars). Un-readies both.
function Trades.offer(self: Trades, userId: number, uids: any): (boolean, string?)
	local t = self:tradeOf(userId)
	if not t then
		return false, "no trade"
	end
	if t.stage == "commit" then
		return false, "busy"
	end
	local why = self:_check(userId, uids, if t.a == userId then t.b else t.a)
	if why then
		return false, why
	end
	local list = {}
	for _, uid in uids do
		table.insert(list, uid)
	end
	t.offers[userId] = list
	t.ready, t.confirm = {}, {}
	t.stage, t.countAt = "pick", nil
	t.at = self.mods.clock()
	self:_push(t)
	return true, nil
end

-- Ready (or not). Both ready starts the countdown.
function Trades.setReady(self: Trades, userId: number, on: boolean): (boolean, string?)
	local t = self:tradeOf(userId)
	if not t then
		return false, "no trade"
	end
	if t.stage == "commit" then
		return false, "busy"
	end
	if on and #t.offers[userId] == 0 then
		return false, "add a car"
	end
	t.ready[userId] = if on then true else nil :: any
	t.confirm = {}
	t.at = self.mods.clock()
	local other = if t.a == userId then t.b else t.a
	if t.ready[userId] and t.ready[other] and #t.offers[other] > 0 then
		t.stage, t.countAt = "count", self.mods.clock()
	else
		t.stage, t.countAt = "pick", nil
	end
	self:_push(t)
	return true, nil
end

-- Moves countdowns on, closes idle trades and drops old requests. Call every second or so.
function Trades.tick(self: Trades)
	self:_prune()
	local now = self.mods.clock()
	for _, t in self.trades do
		if t.stage == "count" and t.countAt and now - t.countAt >= Trades.COUNTDOWN then
			t.stage = "confirm"
			t.at = now
			self:_push(t)
		elseif t.stage ~= "commit" and now - t.at > Trades.IDLE then
			self:_close(t, "timeout")
		end
	end
	for key, untilAt in self.asked do
		if untilAt <= now then
			self.asked[key] = nil
		end
	end
end

-- Confirms the trade. When both have, the cars swap (this yields while it saves).
function Trades.confirm(self: Trades, userId: number): (boolean, string?)
	local t = self:tradeOf(userId)
	if not t then
		return false, "no trade"
	end
	if t.stage ~= "confirm" then
		return false, "not yet"
	end
	t.confirm[userId] = true
	local other = if t.a == userId then t.b else t.a
	if not t.confirm[other] then
		self:_push(t)
		return true, nil
	end
	-- Both: check again against what they own right now, then swap.
	for _, u in { t.a, t.b } do
		local why = if self.mods.here(u) then self:_check(u, t.offers[u], if t.a == u then t.b else t.a) else "not here"
		if why or #t.offers[u] == 0 then
			self:_close(t, why or "add a car")
			return false, why or "add a car"
		end
	end
	t.stage = "commit"
	self:_push(t)
	local ok, res, why = pcall(self.mods.commit, t.a, t.offers[t.a], t.b, t.offers[t.b])
	if not ok then
		why = tostring(res)
	end
	local done = ok and res == true
	self.trades[t.id] = nil
	if self.of[t.a] == t.id then
		self.of[t.a] = nil
	end
	if self.of[t.b] == t.id then
		self.of[t.b] = nil
	end
	if done then
		local now = self.mods.clock()
		self.cool[t.a], self.cool[t.b] = now + Trades.COOLDOWN, now + Trades.COOLDOWN
		for _, u in { t.a, t.b } do
			local them = if t.a == u then t.b else t.a
			self.mods.send(u, { kind = "done", id = t.id, name = self.mods.name(them), gave = #t.offers[u], got = #t.offers[them] })
		end
		return true, nil
	end
	for _, u in { t.a, t.b } do
		self.mods.send(u, { kind = "closed", id = t.id, why = "failed" })
	end
	return false, if type(why) == "string" then why else "failed"
end

-- Leaves the trade (or the menu was closed). The other player is told.
function Trades.cancel(self: Trades, userId: number): boolean
	local t = self:tradeOf(userId)
	if not t or t.stage == "commit" then
		return false
	end
	self:_close(t, "cancelled", userId)
	return true
end

-- A player left the server.
function Trades.leave(self: Trades, userId: number)
	self:cancel(userId)
	for id, inv in self.invites do
		if inv.from == userId or inv.to == userId then
			self.invites[id] = nil
		end
	end
	self.cool[userId] = nil
end

return Trades
