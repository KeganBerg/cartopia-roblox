--!strict
-- The Endless Depths on the server (shared/Depths lays out every floor from a run's seed; each
-- client builds and plays it, client/Depths). The server starts runs at the seal in the Hell Gate's
-- vault, keeps each player's lantern flames, checks where players are when they reach a stair, a
-- chest, an urn or a camp (against the same layout), pays floor coins and rolls the chests, and
-- keeps each player's record (best floor, camp, today's runs, this week's best) in "Depths_v1".
-- It also pays the milestones (Depths.MILESTONES, once each), keeps the Deepest Floor board up to
-- date (server/Leaders) and pays last week's top three.
--
-- Remote (ReplicatedStorage.Cartopia.Depths, a RemoteFunction), client -> server, returns a table:
--   ("info")                 { unlocked, best, weekBest, camp, runs, fullRuns }
--   ("descend", fromCamp)    starts a run for everyone on the seal (up to Depths.PARTY)
--   ("floor")                at the stair down: pays the floor, the party goes down
--   ("chest", id)            opens a chest: { loot }
--   ("urn", id)              breaks an urn: { coins }
--   ("caught", why)          a trap or a fall: one flame gone (none left: the run's over)
--   ("camp")                 rests at the camp fire: a flame back, the camp saved
--   ("solve", puzzleId)      a puzzle solved: its gate opens for the whole party
--   ("board")                the Deepest Floor board's top rows: { week, all }
--   ("leave")                back up to the vault, keeping what you found
-- And DepthsEvent (a RemoteEvent), server -> client: ({ kind = "solved" | "down" | "over" | "milestone" | "week", ... }).
-- Each player in a run carries the attribute "DepthsRun" = "<run>:<seed>:<lane>:<floor>:<flames>",
-- which client/Depths follows (built floor, card, where to stand).

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Depths = (if Shared then require(Shared:WaitForChild("Depths")) else (require :: any)("../shared/Depths")) :: any

local Server = {}

Server.STORE = "Depths_v1"
Server.ARRIVE = 1.5 -- seconds after getting to a floor before a trap can take a flame
Server.CAUGHT_GAP = 1.5 -- seconds between two flames lost
Server.SEAL_NEAR = 9 -- studs from the seal that count as standing on it

export type Deps = {
	-- Whether the player has conquered the Catacombs (shared/SideQuests cata4).
	unlocked: (userId: number) -> boolean,
	-- Pays coins and gems into the player's town; true if it went in.
	pay: (userId: number, coins: number, gems: number) -> boolean,
	-- Gives a chest's item: { potion } | { skin, skinTier } | { aura }; true if it went in.
	give: (userId: number, loot: { [string]: any }) -> boolean,
	-- The Lucky Roll's paints by tier (RollOdds.SKIN_TIERS) for the chests.
	skins: { [string]: { string } },
	-- Where the player's feet are (nil: no character).
	feet: (userId: number) -> (number?, number?, number?),
	-- The server's clock (seconds, workspace:GetServerTimeNow()).
	now: () -> number,
	day: () -> string,
	week: () -> string,
	rand: () -> number,
	-- Runs something without waiting for it (task.spawn).
	later: (fn: () -> ()) -> (),
	-- A DataStore, or nil to keep records in memory (tests).
	store: any?,
	-- Tells clients what changed.
	tell: (userId: number, msg: { [string]: any }) -> (),
	-- Shows a player's run state (the DepthsRun attribute).
	show: (userId: number, value: string?) -> (),
	-- The player's first run down (the Explorer's Book page), optional.
	found: ((userId: number) -> ())?,
	-- Pays a milestone (Depths.MILESTONES) or a week's prize ({ title, gems }) whole: true only if
	-- all of it went in (false: nothing's marked as paid, it's tried again).
	prize: ((userId: number, prize: any) -> boolean)?,
	-- Puts a floor on the Deepest Floor board (week nil: all time); true if it went up.
	post: ((week: string?, userId: number, floor: number, at: number) -> boolean)?,
	-- Last week's key, once that week's board is final (nil just after midnight on Monday).
	lastWeek: (() -> string?)?,
	-- A finished week's top players, best first, or nil if the board can't be read right now.
	top: ((week: string) -> { number }?)?,
}

-- posted, weekPosted: the floors already on the boards. paid: milestones paid ("10", "25", ...).
-- prev, prevBest: the week before's key and best floor. claimed: the last week its prize was
-- settled for.
type Record = { best: number, camp: number, day: string, runs: number, week: string, weekBest: number, bestAt: number, weekAt: number, posted: number, weekPosted: number, paid: { [string]: boolean }, prev: string, prevBest: number, claimed: string }
type Member = { flames: number, opened: { [string]: boolean }, lastCaught: number, rested: { [number]: boolean } }
type Run = { id: number, seed: number, lane: number, floor: number, started: number, members: { [number]: Member }, floorAt: number, layout: any }

export type State = {
	deps: Deps,
	records: { [number]: Record },
	dirty: { [number]: boolean },
	unread: { [number]: boolean },
	settling: { [number]: boolean },
	runs: { [number]: Run },
	runOf: { [number]: number },
	nextId: number,
}

function Server.new(deps: Deps): State
	return { deps = deps, records = {}, dirty = {}, unread = {}, settling = {}, runs = {}, runOf = {}, nextId = 1 }
end

local function clean(got: any): Record
	local t = if type(got) == "table" then got else {}
	local function num(v: any): number
		return if type(v) == "number" and v == v then math.max(0, math.floor(v)) else 0
	end
	local paid: { [string]: boolean } = {}
	for k, v in (if type(t.paid) == "table" then t.paid else {}) :: any do
		if v == true then
			paid[tostring(k)] = true
		end
	end
	return {
		best = num(t.best),
		camp = num(t.camp),
		day = if type(t.day) == "string" then t.day else "",
		runs = num(t.runs),
		week = if type(t.week) == "string" then t.week else "",
		weekBest = num(t.weekBest),
		bestAt = num(t.bestAt),
		weekAt = num(t.weekAt),
		posted = num(t.posted),
		weekPosted = num(t.weekPosted),
		paid = paid,
		prev = if type(t.prev) == "string" then t.prev else "",
		prevBest = num(t.prevBest),
		claimed = if type(t.claimed) == "string" then t.claimed else "",
	}
end

-- What's saved for a player; false if it couldn't be read.
local function read(self: State, userId: number): (boolean, any)
	if not self.deps.store then
		return true, nil
	end
	return pcall(function()
		return self.deps.store:GetAsync(`u_{userId}`)
	end)
end

-- A record that couldn't be read when they joined: read again, and what they've done since added to
-- it. Until that works nothing is saved over it and no prize is paid.
local function settled(self: State, userId: number): boolean
	if not self.unread[userId] then
		return true
	end
	local ok, got = read(self, userId)
	local r = self.records[userId]
	if not ok or not r then
		return false
	end
	local old = clean(got)
	if old.best >= r.best then
		r.best, r.bestAt = old.best, old.bestAt
	end
	r.camp = math.max(r.camp, old.camp)
	if old.day == r.day then
		r.runs += old.runs
	end
	if old.week == r.week then
		if old.weekBest >= r.weekBest then
			r.weekBest, r.weekAt = old.weekBest, old.weekAt
		end
		r.prev, r.prevBest = old.prev, old.prevBest
	elseif old.week ~= "" then
		r.prev, r.prevBest = old.week, old.weekBest
	end
	r.posted, r.weekPosted = 0, 0
	r.paid, r.claimed = old.paid, old.claimed
	self.unread[userId] = nil
	return true
end

-- A player's record (read once, then kept).
function Server.record(self: State, userId: number): Record
	local r = self.records[userId]
	if r then
		return r
	end
	local ok, got = read(self, userId)
	-- (Read by someone else while this waited.)
	if self.records[userId] then
		return self.records[userId]
	end
	r = clean(if ok then got else nil)
	self.records[userId] = r
	self.unread[userId] = if ok then nil else true
	return r
end

function Server.write(self: State, userId: number)
	local r = self.records[userId]
	if not r or not self.deps.store then
		self.dirty[userId] = nil
		return
	end
	if not settled(self, userId) then
		return
	end
	self.dirty[userId] = nil
	local ok = pcall(function()
		self.deps.store:SetAsync(`u_{userId}`, r)
	end)
	if not ok and self.records[userId] then
		self.dirty[userId] = true
	end
end

-- Today's and this week's counters, fresh if the day or week turned.
local function roll(self: State, r: Record)
	local day, week = self.deps.day(), self.deps.week()
	if r.day ~= day then
		r.day, r.runs = day, 0
	end
	if r.week ~= week then
		if r.week ~= "" then
			r.prev, r.prevBest = r.week, r.weekBest
		end
		r.week, r.weekBest, r.weekAt, r.weekPosted = week, 0, 0, 0
	end
end

-- Whatever a player is owed or the boards are missing: their new best on the Deepest Floor boards,
-- the milestones they've passed and last week's prize. Safe to call at any time: each prize is
-- marked as paid only once all of it went in, and never paid twice.
function Server.settle(self: State, userId: number)
	local d = self.deps
	if self.settling[userId] then
		return
	end
	self.settling[userId] = true
	local ok, err = pcall(function()
		local r = Server.record(self, userId)
		if not settled(self, userId) then
			return
		end
		roll(self, r)
		if d.post then
			if r.best > r.posted then
				local floor = r.best
				if (d.post :: any)(nil, userId, floor, if r.bestAt > 0 then r.bestAt else d.now()) then
					r.posted = floor
					self.dirty[userId] = true
				end
			end
			if r.weekBest > r.weekPosted then
				local floor, week = r.weekBest, r.week
				if (d.post :: any)(week, userId, floor, if r.weekAt > 0 then r.weekAt else d.now()) and r.week == week then
					r.weekPosted = floor
					self.dirty[userId] = true
				end
			end
		end
		if not d.prize then
			return
		end
		local prize = d.prize :: any
		for _, m in Depths.MILESTONES do
			local key = tostring(m.floor)
			if r.best >= m.floor and not r.paid[key] and prize(userId, m) then
				r.paid[key] = true
				self.dirty[userId] = true
				Server.write(self, userId)
				d.tell(userId, { kind = "milestone", floor = m.floor })
			end
		end
		local last = d.lastWeek and (d.lastWeek :: any)()
		if last and d.top and r.claimed ~= last then
			if r.prev ~= last or r.prevBest <= 0 then
				r.claimed = last
				return
			end
			local top = (d.top :: any)(last)
			if not top then
				return
			end
			local place = table.find(top, userId)
			local gems = place and Depths.WEEK_GEMS[place]
			if not gems or prize(userId, { title = Depths.WEEK_TITLE, gems = gems, coins = 0 }) then
				r.claimed = last
				self.dirty[userId] = true
				Server.write(self, userId)
				if gems then
					d.tell(userId, { kind = "week", place = place, gems = gems, floor = r.prevBest })
				end
			end
		end
	end)
	self.settling[userId] = nil
	if not ok then
		warn("[Cartopia] Depths prizes:", err)
	end
end

function Server.info(self: State, userId: number): { [string]: any }
	local r = Server.record(self, userId)
	roll(self, r)
	return { unlocked = self.deps.unlocked(userId), best = r.best, weekBest = r.weekBest, camp = r.camp, runs = r.runs, fullRuns = Depths.FULL_RUNS, inRun = self.runOf[userId] ~= nil }
end

local function attr(run: Run, m: Member): string
	return `{run.id}:{run.seed}:{run.lane}:{run.floor}:{m.flames}`
end

local function showAll(self: State, run: Run)
	for id, m in run.members do
		self.deps.show(id, attr(run, m))
	end
end

local function layout(run: Run): any
	if not run.layout or run.layout.n ~= run.floor then
		run.layout = Depths.floor(run.seed, run.floor, run.lane)
	end
	return run.layout
end
Server.layout = layout

local function near(self: State, userId: number, x: number, y: number?, z: number, r: number): boolean
	local fx, fy, fz = self.deps.feet(userId)
	if not fx then
		return false
	end
	if y and math.abs((fy :: number) - y) > 6 then
		return false
	end
	return (fx - x) ^ 2 + ((fz :: number) - z) ^ 2 <= r * r
end

-- Out of the run (left, ran out of flames, or left the game).
local function drop(self: State, userId: number, why: string)
	local id = self.runOf[userId]
	if not id then
		return
	end
	self.runOf[userId] = nil
	local run = self.runs[id]
	if run then
		run.members[userId] = nil
		if next(run.members) == nil then
			self.runs[id] = nil
		end
		self.deps.tell(userId, { kind = "over", why = why, floor = run.floor })
	end
	self.deps.show(userId, nil)
	if self.dirty[userId] then
		Server.write(self, userId)
	end
end
Server.drop = drop

-- Starts a run for `userId` and everyone unlocked standing on the seal with them.
function Server.descend(self: State, userId: number, fromCamp: boolean, others: { number }): { [string]: any }
	if self.runOf[userId] then
		return { ok = false, why = "inrun" }
	end
	if not self.deps.unlocked(userId) then
		return { ok = false, why = "locked" }
	end
	local s = Depths.SEAL
	if not near(self, userId, s.x, s.y, s.z, Server.SEAL_NEAR) then
		return { ok = false, why = "far" }
	end
	local party = { userId }
	for _, o in others do
		if #party >= Depths.PARTY then
			break
		end
		if o ~= userId and not self.runOf[o] and self.deps.unlocked(o) and near(self, o, s.x, s.y, s.z, Server.SEAL_NEAR) then
			table.insert(party, o)
		end
	end
	-- A lane nobody on this server is using.
	local used = {}
	for _, run in self.runs do
		used[run.lane] = true
	end
	local lane = nil
	for k = 1, Depths.LANES do
		if not used[k] then
			lane = k
			break
		end
	end
	if not lane then
		return { ok = false, why = "full" }
	end
	-- From the deepest camp everyone in the party has reached (if asked), or the top.
	local start = 1
	if fromCamp then
		local camp = math.huge
		for _, id in party do
			camp = math.min(camp, Server.record(self, id).camp)
		end
		if camp ~= math.huge and camp > 0 then
			start = camp + 1
		end
	end
	local run: Run = {
		id = self.nextId,
		seed = math.floor(self.deps.rand() * 2 ^ 30) + 1,
		lane = lane,
		floor = start,
		started = self.deps.now(),
		members = {},
		floorAt = self.deps.now(),
		layout = nil,
	}
	self.nextId += 1
	self.runs[run.id] = run
	for _, id in party do
		run.members[id] = { flames = Depths.FLAMES, opened = {}, lastCaught = 0, rested = {} }
		self.runOf[id] = run.id
		local r = Server.record(self, id)
		roll(self, r)
		r.runs += 1
		self.dirty[id] = true
	end
	showAll(self, run)
	-- (The Explorer's Book page for the Depths.)
	if self.deps.found then
		for _, id in party do
			pcall(self.deps.found :: any, id)
		end
	end
	return { ok = true, run = run.id, floor = run.floor, party = #party }
end

local function runFor(self: State, userId: number): (Run?, Member?)
	local id = self.runOf[userId]
	local run = id and self.runs[id]
	if not run then
		return nil, nil
	end
	return run, run.members[userId]
end

-- At the stair down: the floor's coins for everyone in the party, then all go down a floor.
function Server.floor(self: State, userId: number): { [string]: any }
	local run, m = runFor(self, userId)
	if not run or not m then
		return { ok = false, why = "norun" }
	end
	local fl = layout(run)
	local e = fl.exitSpot
	if not near(self, userId, e.x, e.y, e.z, Depths.REACH) then
		return { ok = false, why = "far" }
	end
	local took = self.deps.now() - run.floorAt
	if took < fl.minTime then
		return { ok = false, why = "fast" }
	end
	local n = run.floor
	local paid = {}
	for id in run.members do
		local r = Server.record(self, id)
		roll(self, r)
		local coins = Depths.floorPay(n, r.runs)
		if self.deps.pay(id, coins, 0) then
			paid[id] = coins
		end
		if n > r.best then
			r.best, r.bestAt = n, math.floor(self.deps.now())
		end
		if n > r.weekBest then
			r.weekBest, r.weekAt = n, math.floor(self.deps.now())
		end
		self.dirty[id] = true
	end
	run.floor = n + 1
	run.floorAt = self.deps.now()
	run.layout = nil
	for id, mm in run.members do
		mm.opened = {}
		self.deps.tell(id, { kind = "down", floor = run.floor, cleared = n, coins = paid[id] or 0, secs = took })
	end
	showAll(self, run)
	-- (After the new floor's shown: the prizes and the boards can take a moment.)
	for id in table.clone(run.members) do
		self.deps.later(function()
			Server.settle(self, id)
		end)
	end
	return { ok = true, floor = run.floor, coins = paid[userId] or 0 }
end

-- A chest on this floor: rolled here, given, its item returned for the card. Each player opens
-- each chest once.
function Server.chest(self: State, userId: number, id: string): { [string]: any }
	local run, m = runFor(self, userId)
	if not run or not m or type(id) ~= "string" then
		return { ok = false, why = "norun" }
	end
	local fl = layout(run)
	local chest = nil
	for _, c in fl.chests do
		if c.id == id then
			chest = c
		end
	end
	if not chest then
		return { ok = false, why = "none" }
	end
	if m.opened[id] then
		return { ok = false, why = "opened" }
	end
	if not near(self, userId, chest.x, chest.y, chest.z, Depths.REACH) then
		return { ok = false, why = "far" }
	end
	if chest.bonus and self.deps.now() - run.floorAt > fl.par then
		return { ok = false, why = "slow" }
	end
	local loot = Depths.loot(chest.tier, self.deps.rand, self.deps.skins)
	local ok
	if loot.coins or loot.gems then
		ok = self.deps.pay(userId, loot.coins or 0, loot.gems or 0)
	else
		ok = self.deps.give(userId, loot)
	end
	if not ok then
		return { ok = false, why = "busy" }
	end
	m.opened[id] = true
	loot.tier = chest.tier
	return { ok = true, loot = loot }
end

function Server.urn(self: State, userId: number, id: string): { [string]: any }
	local run, m = runFor(self, userId)
	if not run or not m or type(id) ~= "string" then
		return { ok = false, why = "norun" }
	end
	local fl = layout(run)
	local urn = nil
	for _, u in fl.urns do
		if u.id == id then
			urn = u
		end
	end
	if not urn or m.opened[id] then
		return { ok = false, why = "none" }
	end
	if not near(self, userId, urn.x, urn.y, urn.z, Depths.REACH) then
		return { ok = false, why = "far" }
	end
	local coins = Depths.urnPay(run.floor)
	if not self.deps.pay(userId, coins, 0) then
		return { ok = false, why = "busy" }
	end
	m.opened[id] = true
	return { ok = true, coins = coins }
end

-- Caught by a trap or a fall: a flame gone; none left, the run's over (what was found is kept).
function Server.caught(self: State, userId: number, why: any): { [string]: any }
	local run, m = runFor(self, userId)
	if not run or not m then
		return { ok = false, why = "norun" }
	end
	local t = self.deps.now()
	if t - m.lastCaught < Server.CAUGHT_GAP or t - run.floorAt < Server.ARRIVE then
		return { ok = true, flames = m.flames, again = true }
	end
	m.lastCaught = t
	m.flames -= 1
	if m.flames <= 0 then
		local floor = run.floor
		drop(self, userId, "flames")
		return { ok = true, flames = 0, over = true, floor = floor }
	end
	self.deps.show(userId, attr(run, m))
	return { ok = true, flames = m.flames }
end

-- Resting at the camp fire: a flame back (up to the full three) and the camp saved for next time.
function Server.camp(self: State, userId: number): { [string]: any }
	local run, m = runFor(self, userId)
	if not run or not m then
		return { ok = false, why = "norun" }
	end
	local fl = layout(run)
	if not fl.camp or not fl.campSpot then
		return { ok = false, why = "nocamp" }
	end
	local c = fl.campSpot
	if not near(self, userId, c.x, c.y, c.z, 12) then
		return { ok = false, why = "far" }
	end
	local first = not m.rested[run.floor]
	local gained = false
	if first then
		m.rested[run.floor] = true
		gained = m.flames < Depths.FLAMES
		m.flames = math.min(Depths.FLAMES, m.flames + 1)
	end
	local r = Server.record(self, userId)
	if run.floor > r.camp then
		r.camp = run.floor
		self.dirty[userId] = true
	end
	self.deps.show(userId, attr(run, m))
	return { ok = true, flames = m.flames, camp = r.camp, rested = gained }
end

-- A puzzle solved: its gate opens on every screen in the party.
function Server.solve(self: State, userId: number, id: any): { [string]: any }
	local run = runFor(self, userId)
	if not run or type(id) ~= "string" then
		return { ok = false }
	end
	local fl = layout(run)
	for _, pz in fl.puzzles do
		if pz.id == id then
			for other in run.members do
				if other ~= userId then
					self.deps.tell(other, { kind = "solved", id = id, floor = run.floor })
				end
			end
			return { ok = true }
		end
	end
	return { ok = false }
end

function Server.leave(self: State, userId: number): { [string]: any }
	local run = runFor(self, userId)
	if not run then
		return { ok = false }
	end
	local floor = run.floor
	drop(self, userId, "left")
	return { ok = true, floor = floor }
end

-- ---------------------------------------------------------------------------------------------
-- On Roblox.

function Server.start(remotes: Instance, deps: { [string]: any })
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local store = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Server.STORE)
	end)
	local event = Instance.new("RemoteEvent")
	event.Name = "DepthsEvent"
	event.Parent = remotes
	local self = Server.new({
		unlocked = deps.unlocked,
		pay = deps.pay,
		give = deps.give,
		skins = deps.skins,
		feet = function(userId: number): (number?, number?, number?)
			local player = Players:GetPlayerByUserId(userId)
			local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return nil, nil, nil
			end
			local p = root.Position
			return p.X, p.Y - 3, p.Z
		end,
		now = function(): number
			return workspace:GetServerTimeNow()
		end,
		day = function(): string
			return os.date("!%Y-%m-%d") :: string
		end,
		week = deps.week,
		rand = math.random,
		later = function(fn: () -> ())
			task.spawn(fn)
		end,
		prize = deps.prize,
		post = deps.post,
		lastWeek = deps.lastWeek,
		top = deps.top,
		store = store,
		tell = function(userId: number, msg: { [string]: any })
			local player = Players:GetPlayerByUserId(userId)
			if player then
				event:FireClient(player, msg)
			end
		end,
		show = function(userId: number, value: string?)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				player:SetAttribute("DepthsRun", value)
			end
		end,
		found = function(userId: number)
			local book = script.Parent:FindFirstChild("ExplorerBook")
			if book then
				(require(book) :: any).mark(userId, "depths.entered")
			end
		end,
	})
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Depths"
	fn.Parent = remotes
	local busy: { [number]: boolean } = {}
	fn.OnServerInvoke = function(player: Player, op: any, arg: any): any
		local id = player.UserId
		if busy[id] then
			return { ok = false, why = "busy" }
		end
		busy[id] = true
		local ok, res = pcall(function(): any
			if op == "info" then
				return Server.info(self, id)
			elseif op == "descend" then
				local others = {}
				for _, p in Players:GetPlayers() do
					table.insert(others, p.UserId)
				end
				return Server.descend(self, id, arg == true, others)
			elseif op == "floor" then
				return Server.floor(self, id)
			elseif op == "chest" then
				return Server.chest(self, id, arg)
			elseif op == "urn" then
				return Server.urn(self, id, arg)
			elseif op == "caught" then
				return Server.caught(self, id, arg)
			elseif op == "camp" then
				return Server.camp(self, id)
			elseif op == "solve" then
				return Server.solve(self, id, arg)
			elseif op == "board" then
				return if deps.board then deps.board() else { ok = false }
			elseif op == "leave" then
				return Server.leave(self, id)
			end
			return { ok = false }
		end)
		busy[id] = nil
		if not ok then
			warn("[Cartopia] Depths:", res)
			return { ok = false, why = "error" }
		end
		return res
	end
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(Server.record, self, player.UserId)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local id = player.UserId
		drop(self, id, "left")
		if self.dirty[id] then
			Server.write(self, id)
		end
		self.records[id] = nil
		self.unread[id] = nil
	end)
	-- Saves now and then (not on every floor: the DataStore's budget).
	task.spawn(function()
		while true do
			task.wait(30)
			for id in table.clone(self.dirty) do
				Server.write(self, id)
			end
			-- Prizes still owed (won before they were added, or while a save was busy), and the way
			-- back to the seal on the Warp map for everyone it's open to.
			for _, player in Players:GetPlayers() do
				Server.settle(self, player.UserId)
				if deps.pin and deps.unlocked(player.UserId) then
					pcall(deps.pin, player)
				end
			end
		end
	end)
	game:BindToClose(function()
		for id in table.clone(self.dirty) do
			Server.write(self, id)
		end
	end)
	return self
end

return Server
