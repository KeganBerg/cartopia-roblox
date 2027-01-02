--!strict
-- The Crew Headquarters' desk: what players ask for from the HEADQUARTERS page (server/CrewHQ keeps
-- the headquarters, shared/CrewHQ the rules). Coins leave the player's town here, prizes come in.
--
-- A player's own part is saved inside the record's boosts table, under "hq" (as server/Homes' is):
--   got    { ["1"] = true }: the level prizes they've had, once ever in any crew; c4 the car of
--          level 4's, which waits until the car can be handed over
--   hang   the day (UTC, "2027-01-02") they last had the hanging-out prize
--   duel   the day they last had coins for a crew showdown, and how many times: "2027-01-02|2"
--   owed   { id, n, crew, item? }: a chip-in on its way from their town to the fund (item: the gem
--          piece n gems of theirs are buying the crew instead). It's saved with the
--          town the coins left, so if the server dies in between, the next one they join either
--          finds it in the fund or hands the coins back.

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Rules = (if Shared then require(Shared:WaitForChild("CrewHQ")) else (require :: any)("../shared/CrewHQ")) :: any
local Duel = (if Shared then require(Shared:WaitForChild("Showdown")) else (require :: any)("../shared/Showdown")) :: any
local Decor = (if Shared then require(Shared:WaitForChild("CrewDecor")) else (require :: any)("../shared/CrewDecor")) :: any

local Desk = {}
Desk.__index = Desk

-- The parts of "hq" this version knows (Saves.carry).
Desk.KNOWS = { got = true, owed = true, hang = true, duel = true }

export type Deps = {
	hq: any, -- server/CrewHQ
	mine: (userId: number) -> (any?, string?), -- Crews.mine
	towns: any,
	store: any,
	save: (userId: number) -> (),
	newId: () -> string,
	-- This week's and last week's names (CrewGoals.weeks).
	weeks: () -> (string, string),
	-- { goal = { [week] = true }, war = { [week] = true } }: what the crew has reached and won.
	earned: (userId: number, crewId: string) -> any,
	-- Something everyone should see changed (a level, a car, the door).
	changed: ((crewId: string) -> ())?,
	opened: ((userId: number, crew: any, level: any) -> ())?,
	-- A member gave the crew a gem piece.
	gave: ((userId: number, crew: any, item: any) -> ())?,
	-- A garage car's look, or nil when it isn't theirs.
	look: (userId: number, uid: string) -> any?,
	-- Puts a prize car in their garage; false when it can't yet.
	car: ((userId: number, model: string, crewId: string) -> boolean)?,
}

function Desk.new(deps: Deps): any
	return setmetatable({ deps = deps, states = {} :: { [number]: any }, raw = {} :: { [number]: any }, busy = {} :: { [number]: boolean } }, Desk)
end

-- ---- Saving -------------------------------------------------------------------------------------

function Desk.load(self: any, userId: number, saved: any)
	self.raw[userId] = saved
	local got = {}
	local owed = nil
	local hang, duel = nil, nil
	if type(saved) == "table" then
		for k, v in (if type(saved.got) == "table" then saved.got else {}) :: any do
			if v == true then
				got[tostring(k)] = true
			end
		end
		hang = if type(saved.hang) == "string" then saved.hang else nil
		duel = if type(saved.duel) == "string" then saved.duel else nil
		local o = saved.owed
		if type(o) == "table" and type(o.id) == "string" and type(o.crew) == "string" and type(o.n) == "number" then
			owed = { id = o.id, crew = o.crew, n = o.n, item = if type(o.item) == "string" then o.item else nil }
		end
	end
	self.states[userId] = { got = got, owed = owed, hang = hang, duel = duel }
end

function Desk.toSave(self: any, userId: number): any
	local s = self.states[userId]
	if not s then
		return self.raw[userId]
	end
	if next(s.got) == nil and not s.owed and not s.hang and not s.duel then
		return nil
	end
	return { got = table.clone(s.got), owed = if s.owed then table.clone(s.owed) else nil, hang = s.hang, duel = s.duel }
end

function Desk.forget(self: any, userId: number)
	self.states[userId], self.raw[userId], self.busy[userId] = nil, nil, nil
end

-- The title a level prize gave them: the best one.
function Desk.title(self: any, userId: number): string?
	local s = self.states[userId]
	local best = nil
	for n, l in Rules.LEVELS do
		if s and l.title and s.got[tostring(n)] then
			best = l.title
		end
	end
	return best
end

-- ---- Coins and prizes ---------------------------------------------------------------------------

-- Hands back a chip-in that never reached the fund.
local function giveBack(self: any, userId: number, s: any)
	local owed = s.owed
	if not owed or not self.deps.towns:isOpen(userId) then
		return
	end
	self.deps.towns:_with(userId, function(st: any)
		s.owed = nil
		if owed.item then
			self.deps.store.useGame.setState({ bucks = (st.bucks or 0) + owed.n })
			st.toast(`💎 {owed.n} back: the HQ didn't answer`)
		else
			self.deps.store.useGame.setState({ coins = (st.coins or 0) + owed.n })
			st.toast(`💰 {owed.n} back: the crew fund didn't answer`)
		end
	end)
	self.deps.save(userId)
end

-- A chip-in left hanging by the last server they were on: in the fund, or back to them. Waits for
-- the store, so never inside a town turn.
function Desk.settle(self: any, userId: number)
	local s = self.states[userId]
	if not s or not s.owed or self.busy[userId] then
		return
	end
	self.busy[userId] = true
	local hq = self.deps.hq:get(s.owed.crew, true)
	if hq and self.states[userId] == s then
		if table.find(hq.ids, s.owed.id) then
			s.owed = nil
		else
			giveBack(self, userId, s)
		end
	end
	self.busy[userId] = nil
end

-- Pays a member every level prize they've earned and never had. Returns the levels paid.
function Desk.pay(self: any, userId: number, crewId: string): { number }
	local s = self.states[userId]
	local hq = self.deps.hq:get(crewId)
	if not s or not hq or not self.deps.towns:isOpen(userId) then
		return {}
	end
	local due = Rules.due(hq, userId, s.got)
	if #due == 0 then
		self:_cars(userId, s, crewId)
		return {}
	end
	local gems = 0
	for _, n in due do
		gems += Rules.LEVELS[n].gems
	end
	self.deps.towns:_with(userId, function(st: any)
		self.deps.store.useGame.setState({ bucks = (st.bucks or 0) + gems })
		for _, n in due do
			s.got[tostring(n)] = true
		end
	end)
	if not self:_cars(userId, s, crewId) then
		self.deps.save(userId)
	end
	return due
end

-- The cars of the prizes they've had, handed over once each. True when one was.
function Desk._cars(self: any, userId: number, s: any, crewId: string): boolean
	local any = false
	for n, l in Rules.LEVELS do
		if l.car and s.got[tostring(n)] and not s.got[`c{n}`] and self.deps.car and self.deps.car(userId, l.car, crewId) then
			s.got[`c{n}`] = true
			any = true
		end
	end
	if any then
		self.deps.save(userId)
	end
	return any
end

-- Whether today's hanging-out prize is still to be had, and paying it. True when it was paid.
function Desk.canHang(self: any, userId: number, day: string): boolean
	local s = self.states[userId]
	return s ~= nil and s.hang ~= day
end
function Desk.hung(self: any, userId: number, day: string): boolean
	if not self:canHang(userId, day) or not self.deps.towns:isOpen(userId) then
		return false
	end
	local s = self.states[userId]
	local H = Rules.HANG
	self.deps.towns:_with(userId, function(st: any)
		s.hang = day
		self.deps.store.useGame.setState({ coins = (st.coins or 0) + H.coins, bucks = (st.bucks or 0) + H.gems })
		st.toast("🏠 Good times at the HQ! 5,000 coins and 25 gems")
	end)
	self.deps.save(userId)
	return true
end

-- Coins for finishing a crew showdown (shared/Showdown.PAY), the first few a day. Returns what was paid.
function Desk.dueled(self: any, userId: number, day: string, won: boolean): number
	local s = self.states[userId]
	if not s or not self.deps.towns:isOpen(userId) then
		return 0
	end
	local last, n = string.match(s.duel or "", "^(.-)|(%d+)$")
	local had = if last == day then tonumber(n) :: number else 0
	if had >= Duel.PAY.daily then
		return 0
	end
	local coins = if won then Duel.PAY.won else Duel.PAY.lost
	self.deps.towns:_with(userId, function(st: any)
		s.duel = `{day}|{had + 1}`
		self.deps.store.useGame.setState({ coins = (st.coins or 0) + coins })
	end)
	self.deps.save(userId)
	return coins
end

-- ---- What players ask for -----------------------------------------------------------------------

-- The game's share for goals and wars, added the first time anyone looks. Waits for the store.
function Desk.share(self: any, userId: number, crewId: string)
	local this, last = self.deps.weeks()
	local ok, earned = pcall(self.deps.earned, userId, crewId)
	if ok and earned then
		for _, kind in { "goal", "war" } do
			for week in earned[kind] or {} do
				if week == this or week == last then
					self.deps.hq:bonus(crewId, kind, week, { this, last })
				end
			end
		end
	end
end

local function view(self: any, userId: number, mine: any): (any?, string?)
	local c = mine.crew
	self:share(userId, c.id)
	local paid = self:pay(userId, c.id)
	local v = self.deps.hq:view(c.id, userId, c.members)
	if not v then
		return nil, "try again"
	end
	v.role = mine.role
	v.paid = paid
	local s = self.states[userId]
	v.got = if s then table.clone(s.got) else {}
	return v, nil
end

local function whole(n: any): number?
	return if type(n) == "number" and n == n and n >= 1 and n < 1e12 and n == math.floor(n) then n else nil
end

-- A headquarters in short: { level, fund, xp }, or nil when the store doesn't answer.
function Desk.short(self: any, crewId: string): any?
	local ok, hq = pcall(self.deps.hq.get, self.deps.hq, crewId)
	return if ok and hq then { level = hq.level, fund = hq.fund, xp = hq.xp } else nil
end

-- op: "hq" the page; "hqChip" coins; "hqOpen" the level they see; "hqCar" a car's uid, or false to
-- take it home; "hqDoor" "open" or "crew"; "hqGive" a gem piece's id. Each answers with the page as it
-- is now. Decorating (shared/CrewDecor.change has what each takes) answers with CrewHQ.decor instead:
-- "hqDecor" just that, "hqPlace", "hqMove", "hqPaint", "hqStore" and "hqSell" after the change.
local DECORATE: { [string]: string } = { hqPlace = "place", hqMove = "move", hqPaint = "paint", hqStore = "store", hqSell = "sell" }
function Desk.handle(self: any, userId: number, op: string, arg: any): (any?, string?)
	local s = self.states[userId]
	if not s or not self.deps.towns:isOpen(userId) then
		return nil, "try again"
	end
	local mine, no = self.deps.mine(userId)
	if not mine then
		return nil, no or "no crew"
	end
	local crew, officer = mine.crew, Rules.officer(mine.role)
	if op == "hq" then
		return view(self, userId, mine)
	elseif op == "hqDecor" then
		local d = self.deps.hq:decor(crew.id)
		return d, if d then nil else "try again"
	end
	if self.busy[userId] then
		return nil, "try again"
	end
	self.busy[userId] = true
	local ran, ok, why = pcall(function(): (any, string?)
		if op == "hqChip" then
			local n = whole(arg)
			if not n or s.owed then
				return nil, "try again"
			end
			local id = self.deps.newId()
			-- The coins and the note that they're on their way change in the same turn.
			local took = self.deps.towns:_with(userId, function(st: any)
				if (st.coins or 0) < n then
					return false
				end
				s.owed = { id = id, crew = crew.id, n = n }
				self.deps.store.useGame.setState({ coins = st.coins - n })
				return true
			end)
			if not took then
				return nil, "coins"
			end
			if not self.deps.hq:chip(crew.id, userId, n, id) then
				giveBack(self, userId, s)
				return nil, "try again"
			end
			s.owed = nil
			self.deps.save(userId)
			return true, nil
		elseif op == "hqOpen" then
			if not officer then
				return nil, "rank"
			end
			local up, bad = self.deps.hq:open(crew.id, tonumber(arg) or -1)
			if not up then
				return nil, bad
			end
			if self.deps.opened then
				self.deps.opened(userId, crew, up)
			end
		elseif op == "hqCar" then
			local car = nil
			if arg ~= false then
				car = if type(arg) == "string" and #arg <= 64 then self.deps.look(userId, arg) else nil
				if not car then
					return nil, "no car"
				end
			end
			local me = crew.members[tostring(userId)]
			local parked, bad = self.deps.hq:park(crew.id, userId, me.name, car, crew.members)
			if not parked then
				return nil, bad
			end
		elseif op == "hqGive" then
			local it = Decor.item(arg)
			if not it or not it.gems or s.owed then
				return nil, "try again"
			end
			local hq = self.deps.hq:get(crew.id)
			if not hq or hq.level < 1 then
				return nil, if hq then "hq closed" else "try again"
			end
			local id = self.deps.newId()
			local took = self.deps.towns:_with(userId, function(st: any)
				if (st.bucks or 0) < it.gems then
					return false
				end
				s.owed = { id = id, crew = crew.id, n = it.gems, item = it.id }
				self.deps.store.useGame.setState({ bucks = st.bucks - it.gems })
				return true
			end)
			if not took then
				return nil, "gems"
			end
			if not self.deps.hq:give(crew.id, it.id, id) then
				giveBack(self, userId, s)
				return nil, "try again"
			end
			s.owed = nil
			self.deps.save(userId)
			if self.deps.gave then
				self.deps.gave(userId, crew, it)
			end
			return true, nil
		elseif DECORATE[op] then
			if not officer then
				return nil, "rank"
			end
			local done, bad = self.deps.hq:decorate(crew.id, DECORATE[op], arg)
			if not done then
				return nil, bad
			end
		elseif op == "hqDoor" and (arg == "open" or arg == "crew") then
			if not officer then
				return nil, "rank"
			end
			local done, bad = self.deps.hq:door(crew.id, arg)
			if not done then
				return nil, bad
			end
		else
			return nil, "try again"
		end
		if self.deps.changed then
			self.deps.changed(crew.id)
		end
		return true, nil
	end)
	self.busy[userId] = nil
	if not ran then
		error(ok, 0)
	end
	if not ok then
		return nil, why
	end
	if DECORATE[op] then
		return self.deps.hq:decor(crew.id), nil
	end
	return view(self, userId, mine)
end

return Desk
