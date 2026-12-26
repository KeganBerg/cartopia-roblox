--!strict
-- Storm chasing on the server (rules, storms and Kegan's approved pay in shared/Storms; the storm,
-- the Storm Center and the torn-up farms are drawn on each client from the same rules: client/
-- Storms, client/StormWreck; the buttons and pods: client/StormChase; the cards: Popups/Storms).
--
-- The server only checks and pays, always from where it sees the player:
--   probe   in a car, within Storms.NEAR of the funnel (or where it will touch down), probes left:
--           a pod is set down there for everyone to see; when the funnel's middle passes closest
--           to it, within HIT studs it pays (DIRECT: more), and the pod shows how it went.
--   photo   on foot, the funnel down, within PHOTO_REACH, the camera on it: 1 to 3 stars; the
--           storm's best photo pays (a better one pays the difference).
--   core    looked at twice a second: CORE_SECS in a car in the ring just outside the funnel pays
--           once a storm.
--   swept   caught by the funnel: no more probes, photos or core punch this storm (what's earned is
--           kept, and probes already down still score).
--   buy     a Storm Kit upgrade for coins.  hello: Dr. Rae's hello heard.
-- Each player's record is in the "Storms_v1" DataStore under "u_<user id>", moved on with
-- UpdateAsync BEFORE anything is paid, so nothing pays twice (another server included). Their
-- client reads it from their "Storm" attribute (Storms.encode). Without DataStores it lives in
-- memory (tests, the emulator).

local roblox: any = (getfenv(1) :: any).game
local Rules = (
	if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Storms")) else (require :: any)("../shared/Storms")
) :: any

local Server = {}
Server.__index = Server

-- (Plain numbers here, no Vector3 maths: the tests run this outside Roblox.)
local function flat(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

Server.STORE = "Storms_v1"
Server.REMOTE = "Storm" -- RemoteFunction: (op, ...) -> result
Server.EVENT = "StormNews" -- RemoteEvent server -> client: a probe's result
Server.GAP = 0.8 -- seconds between two probes or photos by one player
Server.CAUGHT_ROOM = 60 -- studs past the funnel's edge a "swept" is still believed
Server.PODS = "StormPods" -- the folder of everyone's probe pods (workspace)
-- The Closest Probe board's stores (OrderedDataStore "<BOARD>_<week>": tenths of a stud, lowest
-- first; DataStore BOARD_INFO: "<week>_<id>" = { n = name, d, ef }).
Server.BOARD = "ClosestProbe"
Server.BOARD_INFO = "ClosestProbeInfo_v1"
Server.BOARD_FRESH = 60

export type Mods = {
	now: () -> number, -- server time ((workspace:GetServerTimeNow() + ((workspace:GetAttribute("StormShift") :: any) or 0)))
	read: (key: string) -> any, -- nil for none, false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean,
	-- Where the player is (their feet), whether they're in a car, and whether they're busy (a race,
	-- a job, a story mission: no probes, no core punch).
	where: (userId: number) -> (Vector3?, boolean, boolean),
	pay: (userId: number, coins: number, xp: number, gems: number) -> boolean,
	spend: (userId: number, coins: number, what: string) -> boolean,
	boost: ((userId: number, kind: string) -> number)?,
	later: (seconds: number, fn: () -> ()) -> (),
	changed: ((userId: number) -> ())?,
	tell: ((userId: number, news: any) -> ())?,
	-- A pod set down (id, where, whose, which storm), and how it went ("hit" | "direct" | "miss").
	pod: ((id: number, at: Vector3, userId: number, storm: number) -> ())?,
	podDone: ((id: number, result: string) -> ())?,
	-- Milestones: a title into the events' list, an aura (and whether they have it: nil, not known
	-- yet), a car into their garage (true once they own it).
	title: ((userId: number, title: string) -> ())?,
	aura: ((userId: number, id: string) -> boolean)?,
	hasAura: ((userId: number, id: string) -> boolean?)?,
	car: ((userId: number, id: string) -> boolean)?,
	-- The Closest Probe board: this week's key, a player's name, and (Roblox) the stores behind it.
	week: (() -> string)?,
	name: ((userId: number) -> string)?,
	brag: ((week: string, userId: number, row: BoardRow) -> ())?,
	top: ((week: string, n: number) -> { BoardRow }?)?,
}

-- A row of the Closest Probe board: who, how close the funnel's middle passed their probe (studs,
-- tenths), and the storm's rating.
export type BoardRow = { id: number, name: string, d: number, ef: number }

export type Server = typeof(setmetatable(
	{} :: {
		mods: Mods,
		recs: { [number]: any },
		last: { [number]: number },
		ring: { [number]: number },
		pods: number,
		close: { week: string, rows: { [number]: BoardRow } },
	},
	Server
))

function Server.new(mods: Mods): Server
	return setmetatable({ mods = mods, recs = {}, last = {}, ring = {}, pods = 0, close = { week = "", rows = {} } }, Server)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

function Server.load(self: Server, userId: number): boolean
	local raw = self.mods.read(keyOf(userId))
	if raw == false then
		return false
	end
	self.recs[userId] = Rules.clean(raw)
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return true
end

function Server.record(self: Server, userId: number): any
	return self.recs[userId]
end

function Server.forget(self: Server, userId: number)
	self.recs[userId] = nil
	self.last[userId] = nil
	self.ring[userId] = nil
end

-- Moves the record on with fn (given a fresh copy of the stored one, moved onto storm i): fn
-- returns false to change nothing. True once it's saved.
-- Any milestone the change reaches is marked in the same save (won: their indexes in MILESTONES),
-- so none is given twice; award() hands them over.
local function change(self: Server, userId: number, i: number, fn: (r: any) -> boolean): (boolean, any, { number })
	local done, out, won = false, nil, {}
	local ok = self.mods.update(keyOf(userId), function(old: any): any
		local r = Rules.onStorm(Rules.clean(old), i)
		if not fn(r) then
			done = false
			return nil
		end
		won = Rules.due(r)
		for _, k in won do
			r.ms = bit32.bor(r.ms, Rules.MILESTONES[k].bit)
		end
		done, out = true, r
		return r
	end)
	if ok and done then
		self.recs[userId] = out
		if self.mods.changed then
			self.mods.changed(userId)
		end
		return true, out, won
	end
	return false, nil, {}
end

-- Gives what milestones won (indexes in MILESTONES): their gems, titles, aura and car, and a card
-- for each.
local function award(self: Server, userId: number, won: { number })
	if #won == 0 then
		return
	end
	local gems = 0
	for _, k in won do
		gems += Rules.MILESTONES[k].gems
	end
	if gems > 0 then
		self.mods.pay(userId, 0, 0, gems)
	end
	for _, k in won do
		local m = Rules.MILESTONES[k]
		if m.title and self.mods.title then
			pcall(self.mods.title, userId, m.title)
		end
		if m.aura and self.mods.aura then
			pcall(self.mods.aura, userId, m.aura)
		end
		if m.car and self.mods.car then
			pcall(self.mods.car, userId, m.car)
		end
		if self.mods.tell then
			self.mods.tell(userId, { kind = "milestone", key = m.key })
		end
	end
end
Server._award = award

-- Hands over what milestones already marked in the record didn't manage to give (a title before
-- the events loaded, an aura, the Doppler before a publish put it in the game data). Safe to call
-- again: has(title) says whether they have a title.
function Server.catchup(self: Server, userId: number, has: (title: string) -> boolean)
	local rec = self.recs[userId]
	if not rec then
		return
	end
	for _, m in Rules.MILESTONES do
		if bit32.band(rec.ms, m.bit) == 0 then
			continue
		end
		if m.title and self.mods.title and not has(m.title) then
			pcall(self.mods.title, userId, m.title)
		end
		if m.aura and self.mods.aura and self.mods.hasAura and self.mods.hasAura(userId, m.aura) == false then
			pcall(self.mods.aura, userId, m.aura)
		end
		if m.car and self.mods.car then
			pcall(self.mods.car, userId, m.car)
		end
	end
end

-- ---- The Closest Probe board (bragging only) ------------------------------------------------------

local function weekOf(self: Server): string
	return if self.mods.week then self.mods.week() else "always"
end

-- A probe hit d studs from the funnel's middle: their closest this week goes on the board.
function Server.brag(self: Server, userId: number, d: number, ef: number)
	local week = weekOf(self)
	if self.close.week ~= week then
		self.close = { week = week, rows = {} }
	end
	local tenths = math.floor(d * 10 + 0.5) / 10
	local old = self.close.rows[userId]
	if old and old.d <= tenths then
		return
	end
	local row: BoardRow = { id = userId, name = if self.mods.name then self.mods.name(userId) else `Player {userId}`, d = tenths, ef = ef }
	self.close.rows[userId] = row
	if self.mods.brag then
		self.mods.brag(week, userId, row)
	end
end

-- This week's closest probe hits, closest first (Rules.BOARD_TOP rows at most).
function Server.closest(self: Server): { BoardRow }
	local week = weekOf(self)
	local n = Rules.BOARD_TOP
	if self.mods.top then
		local rows = self.mods.top(week, n)
		if rows then
			return rows
		end
	end
	local list = {}
	if self.close.week == week then
		for _, r in self.close.rows do
			table.insert(list, r)
		end
	end
	table.sort(list, function(a, b)
		if a.d ~= b.d then
			return a.d < b.d
		end
		return a.id < b.id
	end)
	local out = {}
	for i = 1, math.min(n, #list) do
		out[i] = list[i]
	end
	return out
end

local function tooSoon(self: Server, userId: number): boolean
	local t = os.clock()
	local last = self.last[userId]
	if last and t - last < Server.GAP then
		return true
	end
	self.last[userId] = t
	return false
end

-- What a pay comes to on their card, with their 2x Coins and 2x XP. (mods.pay takes the plain pay:
-- server/Boosts multiplies it as it goes into the town, so paying this would count a boost twice.)
local function boosted(self: Server, userId: number, p: any): any
	local b = self.mods.boost
	local cm = if b then b(userId, "coins") else 1
	local xm = if b then b(userId, "xp") else 1
	return { coins = math.floor(p.coins * cm + 0.5), xp = math.floor(p.xp * xm + 0.5), gems = p.gems }
end

local function seenBit(ef: number): number
	return 2 ^ ef
end

-- Swept away by storm i already?
function Server.isOut(self: Server, userId: number, i: number): boolean
	local rec = self.recs[userId]
	return rec ~= nil and rec.storm == i and rec.out
end

-- The funnel's caught them (their client says so as it lifts them: it knows about races and the
-- like, and only ever gives something up by it). True once their chase of this storm is over.
function Server.swept(self: Server, userId: number): boolean
	local rec = self.recs[userId]
	local pos, _, busy = self.mods.where(userId)
	if not rec or not pos or busy then
		return false
	end
	local st = Rules.at(self.mods.now())
	-- (Some room round it: they're already being whirled off by the time this gets here.)
	if st.phase ~= "tornado" or flat(pos.X, pos.Z, st.x, st.z) > st.width / 2 + Server.CAUGHT_ROOM then
		return false
	end
	local i = st.storm.i
	if self:isOut(userId, i) then
		return false
	end
	self.ring[userId] = nil
	return (change(self, userId, i, function(r: any): boolean
		if r.out then
			return false
		end
		r.out = true
		return true
	end))
end

-- Drops a probe where the player is. Returns { left, at (when it'll be decided) } or nil, why.
function Server.probe(self: Server, userId: number): (any, string?)
	local rec = self.recs[userId]
	if not rec then
		return nil, "not loaded"
	end
	local pos, seated, busy = self.mods.where(userId)
	if not pos then
		return nil, "no body"
	end
	if not seated then
		return nil, "need a car"
	end
	if busy then
		return nil, "busy"
	end
	local t = self.mods.now()
	local st = Rules.at(t)
	if st.phase ~= "form" and st.phase ~= "tornado" then
		return nil, "no storm"
	end
	local s = st.storm
	if flat(pos.X, pos.Z, st.x, st.z) > Rules.NEAR then
		return nil, "too far"
	end
	if tooSoon(self, userId) then
		return nil, "too soon"
	end
	if self:isOut(userId, s.i) then
		return nil, "out"
	end
	-- Dropped behind it, it could only miss (it's as near now as it'll ever be): kept, and you're told
	-- to get in front.
	local d, when = Rules.closestAfter(s, pos.X, pos.Z, t)
	if d > Rules.HIT and when <= math.max(t, s.touch) then
		return nil, "behind"
	end
	local most = Rules.probesFor(rec.kit)
	local ok, r = change(self, userId, s.i, function(r: any): boolean
		if r.used >= most or r.out then
			return false
		end
		r.used += 1
		return true
	end)
	if not ok then
		return nil, if Rules.onStorm(Rules.clean(rec), s.i).used >= most then "no probes" else "store"
	end
	local result = if d <= Rules.DIRECT then "direct" elseif d <= Rules.HIT then "hit" else "miss"
	self.pods += 1
	local id = self.pods
	if self.mods.pod then
		self.mods.pod(id, pos, userId, s.i)
	end
	local wait = math.max(0, (if d == math.huge then s.lift else when) - t)
	self.mods.later(wait, function()
		if self.mods.podDone then
			self.mods.podDone(id, result)
		end
		if result == "miss" then
			if self.mods.tell and self.recs[userId] then
				self.mods.tell(userId, { kind = "probe", result = "miss", ef = s.rating.ef })
			end
			return
		end
		-- Left the server before it scored: lost (Kegan's plan: unscored probes go with you).
		if not self.recs[userId] then
			return
		end
		local paid, _, won = change(self, userId, s.i, function(r2: any): boolean
			r2.hits += 1
			if result == "direct" then
				r2.directs += 1
			end
			r2.seen = bit32.bor(r2.seen, seenBit(s.rating.ef))
			return true
		end)
		if not paid then
			return
		end
		local base = Rules.payFor(result, s.rating.ef)
		local pay = boosted(self, userId, base)
		self.mods.pay(userId, base.coins, base.xp, base.gems)
		if self.mods.tell then
			self.mods.tell(userId, { kind = "probe", result = result, ef = s.rating.ef, pay = pay, d = math.floor(d + 0.5) })
		end
		pcall(Server.brag, self, userId, d, s.rating.ef)
		award(self, userId, won)
	end)
	return { left = most - r.used, at = t + wait }, nil
end

-- A photo: look is where the camera points (a unit vector), from the camera at eye. Returns
-- { stars, pay (what this photo paid: a better one pays the difference), best } or nil, why.
function Server.photo(self: Server, userId: number, eye: Vector3, look: Vector3): (any, string?)
	local rec = self.recs[userId]
	if not rec then
		return nil, "not loaded"
	end
	local pos, seated = self.mods.where(userId)
	if not pos then
		return nil, "no body"
	end
	if seated then
		return nil, "on foot"
	end
	-- (The camera is near the player: a client can't take its photo from somewhere else.)
	local lookLen = math.sqrt(look.X ^ 2 + look.Y ^ 2 + look.Z ^ 2)
	if math.sqrt((eye.X - pos.X) ^ 2 + (eye.Y - pos.Y) ^ 2 + (eye.Z - pos.Z) ^ 2) > 40 or lookLen < 0.5 then
		return nil, "bad camera"
	end
	local t = self.mods.now()
	local st = Rules.at(t)
	if (st.phase ~= "tornado" and st.phase ~= "rope") or st.width < 1 then
		return nil, "no funnel"
	end
	if tooSoon(self, userId) then
		return nil, "too soon"
	end
	local s = st.storm
	if self:isOut(userId, s.i) then
		return nil, "out"
	end
	-- Aimed at the funnel's middle, about 60 studs up.
	local tx, ty, tz = st.x - eye.X, pos.Y + 60 - eye.Y, st.z - eye.Z
	local toLen = math.max(1e-6, math.sqrt(tx * tx + ty * ty + tz * tz))
	local dist = math.sqrt(tx * tx + tz * tz)
	local dot = (tx * look.X + ty * look.Y + tz * look.Z) / (toLen * lookLen)
	local angle = math.deg(math.acos(math.clamp(dot, -1, 1)))
	local stars = Rules.photoStars(dist, angle)
	if stars == 0 then
		return { stars = 0, pay = { coins = 0, xp = 0, gems = 0 }, best = Rules.onStorm(Rules.clean(rec), s.i).photo }, nil
	end
	local before = 0
	local ok, _, won = change(self, userId, s.i, function(r: any): boolean
		before = r.photo
		if stars <= r.photo then
			return false
		end
		if r.photo == 0 then
			r.photos += 1
		end
		r.photo = stars
		r.seen = bit32.bor(r.seen, seenBit(s.rating.ef))
		return true
	end)
	if not ok then
		return { stars = stars, pay = { coins = 0, xp = 0, gems = 0 }, best = math.max(before, Rules.onStorm(Rules.clean(rec), s.i).photo) }, nil
	end
	local full = Rules.payFor("photo", s.rating.ef, stars)
	local had = if before > 0 then Rules.payFor("photo", s.rating.ef, before).coins else 0
	local base = { coins = full.coins - had, xp = 0, gems = 0 }
	local pay = boosted(self, userId, base)
	self.mods.pay(userId, base.coins, base.xp, base.gems)
	-- (The milestone cards come after the photo card: it is the remote's answer.)
	if #won > 0 then
		self.mods.later(0.5, function()
			award(self, userId, won)
		end)
	end
	return { stars = stars, pay = pay, best = stars, ef = s.rating.ef }, nil
end

-- Looked at twice a second (dt: seconds since the last look) for every player loaded: the core
-- punch. Returns the user ids paid for one now (for tests).
function Server.tick(self: Server, dt: number): { number }
	local t = self.mods.now()
	local st = Rules.at(t)
	local paid = {}
	for userId, rec in self.recs do
		if st.phase ~= "tornado" or st.width < 1 then
			self.ring[userId] = nil
			continue
		end
		local pos, seated, busy = self.mods.where(userId)
		local inRing = false
		if pos and seated and not busy then
			local d = flat(pos.X, pos.Z, st.x, st.z)
			inRing = d >= st.width / 2 - 4 and d <= st.width / 2 + Rules.CORE_RING
		end
		if not inRing then
			self.ring[userId] = nil
			continue
		end
		local s = st.storm
		if self:isOut(userId, s.i) then
			self.ring[userId] = nil
			continue
		end
		local held = (self.ring[userId] or 0) + dt
		self.ring[userId] = held
		if held >= Rules.CORE_SECS and not Rules.onStorm(Rules.clean(rec), s.i).core then
			self.ring[userId] = nil
			local ok, _, won = change(self, userId, s.i, function(r: any): boolean
				if r.core or r.out then
					return false
				end
				r.core = true
				r.cores += 1
				r.seen = bit32.bor(r.seen, seenBit(s.rating.ef))
				return true
			end)
			if ok then
				local base = Rules.payFor("core", s.rating.ef)
				local pay = boosted(self, userId, base)
				self.mods.pay(userId, base.coins, base.xp, base.gems)
				table.insert(paid, userId)
				if self.mods.tell then
					self.mods.tell(userId, { kind = "core", ef = s.rating.ef, pay = pay })
				end
				award(self, userId, won)
			end
		end
	end
	return paid
end

-- Buys a Storm Kit upgrade. True once it's theirs.
function Server.buy(self: Server, userId: number, id: string): (boolean, string?)
	local rec = self.recs[userId]
	local k = Rules.KIT_BY[id]
	if not rec or not k then
		return false, "no such thing"
	end
	if Rules.hasKit(rec.kit, id) then
		return false, "got it"
	end
	if k.needs and not Rules.hasKit(rec.kit, k.needs) then
		return false, "needs " .. k.needs
	end
	if tooSoon(self, userId) then
		return false, "too soon"
	end
	if not self.mods.spend(userId, k.price, k.name) then
		return false, "coins"
	end
	local ok = change(self, userId, rec.storm, function(r: any): boolean
		r.kit = bit32.bor(r.kit, k.bit)
		return true
	end)
	return ok, if ok then nil else "store"
end

function Server.hello(self: Server, userId: number): boolean
	local rec = self.recs[userId]
	if not rec or rec.hello then
		return false
	end
	return (change(self, userId, rec.storm, function(r: any): boolean
		if r.hello then
			return false
		end
		r.hello = true
		return true
	end))
end

-- ---- In the game ---------------------------------------------------------------------------------

export type RobloxMods = {
	pay: (userId: number, coins: number, xp: number, gems: number) -> boolean,
	spend: (userId: number, coins: number, what: string) -> boolean,
	boost: ((userId: number, kind: string) -> number)?,
	busy: (player: Player) -> boolean,
	title: (userId: number, title: string) -> (),
	hasTitle: (userId: number, title: string) -> boolean,
	aura: (userId: number, id: string) -> boolean,
	hasAura: (userId: number, id: string) -> boolean?,
	car: (userId: number, id: string) -> boolean,
}

function Server.roblox(remotes: Instance, mods: RobloxMods): Server
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("StormFakeStore")) :: any)
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Server.STORE)
	end)
	local memory: { [string]: any } = {}
	local remote = Instance.new("RemoteFunction")
	remote.Name = Server.REMOTE
	remote.Parent = remotes
	local news = Instance.new("RemoteEvent")
	news.Name = Server.EVENT
	news.Parent = remotes
	local folder = Instance.new("Folder")
	folder.Name = Server.PODS
	folder.Parent = workspace
	local podParts: { [number]: BasePart } = {}
	local EventDefs = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("EventDefs")) :: any
	local infoStore: any = nil
	pcall(function()
		infoStore = DataStoreService:GetDataStore(Server.BOARD_INFO)
	end)
	local boardCache: { week: string, at: number, rows: { BoardRow } }? = nil
	local self: Server
	self = Server.new({
		now = function(): number
			return (workspace:GetServerTimeNow() + ((workspace:GetAttribute("StormShift") :: any) or 0))
		end,
		read = function(key: string): any
			if not store then
				return memory[key]
			end
			local ok, v = pcall(function()
				return store:GetAsync(key)
			end)
			return if ok then v else false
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
		where = function(userId: number): (Vector3?, boolean, boolean)
			local p = Players:GetPlayerByUserId(userId)
			local character = p and p.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			if not p or not root or not hum then
				return nil, false, false
			end
			local seated = hum.Sit or hum.SeatPart ~= nil or p:GetAttribute("Driving") == true
			return root.Position - Vector3.new(0, 3, 0), seated, mods.busy(p)
		end,
		pay = mods.pay,
		spend = mods.spend,
		boost = mods.boost,
		later = function(seconds: number, fn: () -> ())
			task.delay(seconds, function()
				local ok, err = pcall(fn)
				if not ok then
					warn("[Cartopia] storm probe:", err)
				end
			end)
		end,
		changed = function(userId: number)
			local p = Players:GetPlayerByUserId(userId)
			local rec = self:record(userId)
			if p and rec then
				p:SetAttribute("Storm", Rules.encode(rec))
			end
		end,
		tell = function(userId: number, n: any)
			local p = Players:GetPlayerByUserId(userId)
			if p then
				news:FireClient(p, n)
			end
		end,
		pod = function(id: number, at: Vector3, userId: number, storm: number)
			local part = Instance.new("Part")
			part.Name = `Pod{id}`
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Transparency = 1
			part.Size = Vector3.new(1, 1, 1)
			part.CFrame = CFrame.new(at)
			part:SetAttribute("Owner", userId)
			part:SetAttribute("Storm", storm)
			part.Parent = folder
			podParts[id] = part
			-- (Gone a minute after its storm ends.)
			local s = Rules.storm(storm)
			task.delay(math.max(10, s.ends + 60 - (workspace:GetServerTimeNow() + ((workspace:GetAttribute("StormShift") :: any) or 0))), function()
				podParts[id] = nil
				part:Destroy()
			end)
		end,
		podDone = function(id: number, result: string)
			local part = podParts[id]
			if part then
				part:SetAttribute("Result", result)
			end
		end,
		title = mods.title,
		aura = mods.aura,
		hasAura = mods.hasAura,
		car = mods.car,
		week = function(): string
			return EventDefs.weekKey(os.time())
		end,
		name = function(userId: number): string
			local p = Players:GetPlayerByUserId(userId)
			return if p then p.DisplayName else "Chaser"
		end,
		brag = function(week: string, userId: number, row: BoardRow)
			if not store then
				return
			end
			task.spawn(function()
				local tenths = math.floor(row.d * 10 + 0.5)
				local better = false
				pcall(function()
					DataStoreService:GetOrderedDataStore(`{Server.BOARD}_{week}`):UpdateAsync(tostring(userId), function(old: any): any
						if type(old) == "number" and old <= tenths then
							return nil
						end
						better = true
						return tenths
					end)
				end)
				if better and infoStore then
					pcall(function()
						infoStore:SetAsync(`{week}_{userId}`, { n = row.name, d = row.d, ef = row.ef })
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
				return DataStoreService:GetOrderedDataStore(`{Server.BOARD}_{week}`):GetSortedAsync(true, n):GetCurrentPage()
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
				local ef = if type(info) == "table" and type(info.ef) == "number" then info.ef else 0
				table.insert(rows, { id = id, name = if type(info) == "table" then tostring(info.n or "Chaser") else "Chaser", d = e.value / 10, ef = ef })
			end
			boardCache = { week = week, at = os.clock(), rows = rows }
			return rows
		end,
	})
	-- The board's rows for every client (client/Storms writes them on the Closest Probe board),
	-- looked up each minute.
	task.spawn(function()
		local HttpService = game:GetService("HttpService")
		while true do
			local ok, rows = pcall(Server.closest, self)
			if ok then
				local out = {}
				for i, r in rows do
					out[i] = { n = r.name, d = r.d, ef = r.ef }
				end
				pcall(function()
					remotes:SetAttribute(Rules.BOARD_ATTR, HttpService:JSONEncode(out))
				end)
			end
			task.wait(60)
		end
	end)
	remote.OnServerInvoke = function(player: Player, op: any, a: any, b: any): any
		local userId = player.UserId
		if not self.recs[userId] then
			return { ok = false, why = "not loaded" }
		end
		if op == "probe" then
			local r, why = self:probe(userId)
			return { ok = r ~= nil, why = why, left = r and r.left, at = r and r.at }
		elseif op == "photo" then
			if typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" then
				return { ok = false, why = "bad camera" }
			end
			local r, why = self:photo(userId, a, b)
			return { ok = r ~= nil, why = why, stars = r and r.stars, pay = r and r.pay, best = r and r.best, ef = r and r.ef }
		elseif op == "buy" and type(a) == "string" then
			local ok, why = self:buy(userId, a)
			return { ok = ok, why = why }
		elseif op == "swept" then
			return { ok = self:swept(userId) }
		elseif op == "hello" then
			return { ok = self:hello(userId) }
		end
		return { ok = false, why = "no such op" }
	end
	local function join(p: Player)
		task.spawn(function()
			for _ = 1, 5 do
				if self:load(p.UserId) or not p.Parent then
					break
				end
				task.wait(5)
			end
			-- (What milestones couldn't hand over last time: once their events have loaded.)
			task.delay(10, function()
				if p.Parent then
					self:catchup(p.UserId, function(title: string): boolean
						return mods.hasTitle(p.UserId, title)
					end)
				end
			end)
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		self:forget(p.UserId)
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(self.tick, self, 0.5)
			if not ok then
				warn("[Cartopia] storm core:", err)
			end
		end
	end)
	return self
end

return Server
