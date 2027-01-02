--!strict
-- Team heists on the server (shared/Heists has the rules; client/Heist and client/Popups/Heist draw
-- them; server/HeistProps builds the bank's heist props). The server runs every crew: the lobby at
-- The Hideout's planning table, the roll-out to the bank, the jobs (the alarm panel's wires, the
-- vault drill and its heat), the bags carried out to the getaway van, the alarm, and who's wanted
-- when. It judges every step itself from where each crew member is (it sees every player: they're
-- avatars), so nothing a client says can open a vault or load a bag. The police chase is
-- server/Chase's and client/Police's, forced on at the heist's stars for each crew member; its
-- escape or bust comes back here (Server.escaped / Server.busted) and pays the WHOLE take to every
-- crew member who gets away (Kegan's plan, 2026-12-24: no split). Each player's record is in the
-- "Heists_v1" DataStore; a crew member who drops out is owed their take if the crew gets away, paid
-- when they're next in.
--
-- Player attributes for the client:
--   Heist       the crew as this member sees it, JSON (Server.view), nil out of a crew
--   HeistStars  the wanted stars the alarm brought them (client/Police chases at them), nil else
--   HeistBag    true while carrying a bag (walks slower)
--   HeistPrize  "<n>|<json>" after the heist ends for them (Server.escaped's Paid, or busted/lost)
--   HeistNote   "<n>|<what>" for the card: "jam", "alarm", "open", "busy", "cool", "full", "wait",
--               "owed" ...
-- Remote (ReplicatedStorage.Cartopia.Heist, a RemoteEvent):
--   client -> server: ("plan", heistId), ("join", crewId), ("start") the planner rolls out now,
--                     ("leave"), ("hack") the wires matched, ("cool") the drill cooled
--   server -> client: ("table", info) the planning table's card (Server.tableInfo)

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Heists = (if Shared then require(Shared:WaitForChild("Heists")) else (require :: any)("../shared/Heists")) :: any

local Server = {}

Server.STORE = "Heists_v1"

export type Deps = {
	-- Pays coins, XP and gems into the player's town; true if it went in.
	pay: (userId: number, p: { coins: number, xp: number, gems: number }) -> boolean,
	xpGain: ((level: number, xp: number) -> number)?,
	clock: () -> number, -- seconds, steady (the server's time)
	now: () -> number, -- os.time(): the cooldowns and the corner bank's hour
	plain: ((name: string) -> any)?,
	-- This week's BIGGEST SCORE board (part 4): the week's key, and the OrderedDataStores.
	week: (() -> string)?,
	ordered: ((name: string) -> any)?,
	carDef: ((id: string) -> boolean)?, -- whether the game has a car (the Bullion)
}

export type Pos = { x: number, y: number, z: number, driving: boolean }
type P3 = { x: number, y: number, z: number }

export type Bag = { at: string, by: number? } -- at: "vault" | "carried" | "van"

export type Crew = {
	id: number,
	heist: string,
	leader: number,
	members: { number },
	phase: string, -- "lobby" | "inside" | "done"
	lobbyUntil: number,
	startedAt: number,
	alarmAt: number,
	alarm: boolean,
	alarmedAt: number,
	bank: any,
	-- The spots in the world (from Heists.spots in the bank's frame).
	door: P3,
	panel: P3,
	drillAt: P3,
	bagAt: { P3 },
	van: P3 & { r: number },
	monitors: P3?, -- the Reserve's security screens (LOOP)
	loopUntil: number, -- the cameras show a loop till then
	seen: { [number]: number }, -- seconds each member's been in sight (the Reserve)
	seenBy: string?, -- "guard" | "camera" | "laser": what tripped the alarm early
	scored: boolean?, -- its take's on this week's board
	keys: { P3 }?, -- the Diamond Exchange's key switches (no drill: both turned together open it)
	turned: { [number]: { uid: number, at: number } }, -- each key's last turn
	last: { [number]: { a: number, l: number, rh: number } }, -- each member's last spot (the lasers)
	wires: number, -- the panel's sockets' seed
	hacked: boolean,
	hackOpen: { [number]: number },
	drillOn: boolean,
	progress: number,
	heat: number,
	vault: string, -- "closed" | "open"
	bags: { Bag },
	loaded: number,
	out: { [number]: string }, -- "escaped" | "busted" | "left" | "lost"
	wanted: { [number]: boolean },
	owedDone: boolean,
	names: { [number]: string },
}

export type Event = { crew: Crew, what: string, uid: number?, k: number? }

export type State = {
	deps: Deps,
	crews: { [number]: Crew },
	byPlayer: { [number]: number },
	records: { [number]: any },
	nextId: number,
	-- The board: in memory when there are no DataStores (tests), names, a cached read.
	mem: { [string]: { [number]: number } },
	names: { [number]: string },
	cache: { at: number, week: string, rows: { BoardRow } }?,
}

export type BoardRow = { id: number, name: string, coins: number, crew: number }

function Server.new(deps: Deps): State
	return { deps = deps, crews = {}, byPlayer = {}, records = {}, nextId = 0, mem = {}, names = {}, cache = nil }
end

local function key(userId: number): string
	return `u_{userId}`
end

function Server.record(self: State, userId: number): any
	local r = self.records[userId]
	if r then
		return r
	end
	local raw = nil
	local plain = self.deps.plain
	if plain then
		pcall(function()
			raw = plain(Server.STORE):GetAsync(key(userId))
		end)
	end
	r = Heists.clean(raw)
	self.records[userId] = r
	return r
end

local function write(self: State, userId: number, r: any)
	self.records[userId] = r
	local plain = self.deps.plain
	if not plain then
		return
	end
	pcall(function()
		plain(Server.STORE):UpdateAsync(key(userId), function(old: any): any
			return Heists.merge(Heists.clean(old), r)
		end)
	end)
end

-- A dropped crew member's take, written to their record even though they're gone.
local function owe(self: State, userId: number, id: string, heist: string, bags: number)
	local t = self.deps.now()
	local mine = self.records[userId]
	local plain = self.deps.plain
	if mine or not plain then
		-- (No DataStore, the tests: kept in memory for when they're back.)
		self.records[userId] = Heists.owe(mine or Heists.fresh(), id, heist, bags, t)
	end
	if not plain then
		return
	end
	pcall(function()
		plain(Server.STORE):UpdateAsync(key(userId), function(old: any): any
			return Heists.owe(Heists.clean(old), id, heist, bags, t)
		end)
	end)
end

local function dist(a: P3, x: number, y: number, z: number): number
	return math.sqrt((a.x - x) ^ 2 + (a.y - y) ^ 2 + (a.z - z) ^ 2)
end

local function flat(a: P3, x: number, z: number): number
	return math.sqrt((a.x - x) ^ 2 + (a.z - z) ^ 2)
end

local function crewOf(self: State, uid: number): Crew?
	local id = self.byPlayer[uid]
	return if id then self.crews[id] else nil
end
Server.crewOf = crewOf

-- In the heist still (rolled out, not got away, busted or gone).
local function active(c: Crew, uid: number): boolean
	return c.phase == "inside" and table.find(c.members, uid) ~= nil and c.out[uid] == nil
end

local function carrying(c: Crew, uid: number): number?
	for k, b in c.bags do
		if b.at == "carried" and b.by == uid then
			return k
		end
	end
	return nil
end
Server.carrying = carrying

---------------------------------------------------------------------------------------------------
-- The planning table.

-- The bank a heist would hit now (the corner bank for "corner").
function Server.bankFor(self: State, heist: string): any
	return Heists.site(heist, self.deps.now())
end

-- Why this player can't plan or join heist `heist` now (nil: they can).
function Server.why(self: State, uid: number, heist: string): string?
	local d = Heists.BY_ID[heist]
	if not d then
		return "none"
	end
	local rec = Server.record(self, uid)
	if not Heists.unlocked(rec, d) then
		return "locked"
	end
	if Heists.cooldown(rec, heist, self.deps.now()) > 0 then
		return "wait"
	end
	if self.byPlayer[uid] then
		return "crew"
	end
	return nil
end

-- What the planning table's card shows this player: each heist offered (its bank, its take at
-- their level, their cooldown), and the crews waiting in the lobby they could join.
function Server.tableInfo(self: State, uid: number, level: number): any
	local rec = Server.record(self, uid)
	local t = self.deps.now()
	local list = {}
	for _, d in Heists.LIST do
		if not d.ready then
			continue
		end
		local take = Heists.take(d, level)
		local bank = Server.bankFor(self, d.id)
		local busy = false
		for _, c in self.crews do
			if c.heist == d.id and c.phase == "inside" and bank and c.bank.key == bank.key then
				busy = true
			end
		end
		table.insert(list, {
			id = d.id,
			-- (The corner bank's shop; the Reserve is its own building, so its street instead.)
			bank = if bank and (bank.site == "reserve" or bank.site == "exchange") then "Park Street" elseif bank then bank.name else nil,
			nextBank = if d.id == "corner" then Heists.nextBank(t) else nil,
			coins = take.coins,
			xp = take.xp,
			gems = take.gems,
			wait = Heists.cooldown(rec, d.id, t),
			locked = not Heists.unlocked(rec, d),
			-- (What it waits on: so many escapes from another heist.)
			need = Heists.need(rec, d),
			busy = busy,
		})
	end
	local lobbies = {}
	for _, c in self.crews do
		if c.phase == "lobby" then
			table.insert(lobbies, { id = c.id, heist = c.heist, leader = c.names[c.leader] or "Crew", count = #c.members, max = Heists.BY_ID[c.heist].crewMax, untilAt = c.lobbyUntil })
		end
	end
	table.sort(lobbies, function(a, b)
		return a.id < b.id
	end)
	return { heists = list, lobbies = lobbies, crew = self.byPlayer[uid] }
end

-- Plans heist `heist` with this player as the planner: a new crew in the lobby. Returns it, or nil
-- and why not.
function Server.plan(self: State, uid: number, heist: string, name: string?): (Crew?, string?)
	local why = Server.why(self, uid, heist)
	if why then
		return nil, why
	end
	local bank = Server.bankFor(self, heist)
	if not bank then
		return nil, "none"
	end
	for _, c in self.crews do
		if c.heist == heist and c.phase == "inside" and c.bank.key == bank.key then
			return nil, "busy"
		end
	end
	self.nextId += 1
	local now = self.deps.clock()
	local d = Heists.BY_ID[heist]
	local spots = Heists.spotsAt(bank, d.bags)
	local function at(a: number, y: number, b: number): P3
		local x, wy, z = Heists.toWorld(bank, a, y, b)
		return { x = x, y = wy, z = z }
	end
	local bagAt = {}
	for _, b in spots.bags do
		table.insert(bagAt, at(b.a, (spots.floor or 0) + 0.9, b.b))
	end
	local bags = {}
	for _ = 1, d.bags do
		table.insert(bags, { at = "vault" })
	end
	local c: Crew = {
		id = self.nextId,
		heist = heist,
		leader = uid,
		members = { uid },
		phase = "lobby",
		lobbyUntil = now + Heists.LOBBY,
		startedAt = 0,
		alarmAt = 0,
		alarm = false,
		alarmedAt = 0,
		bank = bank,
		door = at(spots.door.a, (spots.door.y or 0) + 3, spots.door.b),
		panel = at(spots.panel.a, spots.panel.y, spots.panel.b),
		drillAt = at(spots.drill.a, spots.drill.y, spots.drill.b),
		bagAt = bagAt,
		van = { x = bank.cx, y = bank.cy, z = bank.cz, r = 22 },
		monitors = if spots.monitors then at(spots.monitors.a, spots.monitors.y, spots.monitors.b) else nil,
		loopUntil = 0,
		seen = {},
		seenBy = nil,
		keys = if spots.keys then (function()
			local list = {}
			for _, k in spots.keys :: any do
				table.insert(list, at(k.a, k.y, k.b))
			end
			return list
		end)() else nil,
		turned = {},
		last = {},
		wires = (bank.seed * 31 + self.nextId * 7919) % 100003,
		hacked = false,
		hackOpen = {},
		drillOn = false,
		progress = 0,
		heat = 0,
		vault = "closed",
		bags = bags,
		loaded = 0,
		out = {},
		wanted = {},
		owedDone = false,
		names = { [uid] = name or "Crew" },
	}
	self.crews[c.id] = c
	self.byPlayer[uid] = c.id
	return c, nil
end

-- Joins a crew in the lobby. False and why not.
function Server.join(self: State, uid: number, crewId: number, name: string?): (boolean, string?)
	local c = self.crews[crewId]
	if not c or c.phase ~= "lobby" then
		return false, "gone"
	end
	local why = Server.why(self, uid, c.heist)
	if why then
		return false, why
	end
	if #c.members >= Heists.BY_ID[c.heist].crewMax then
		return false, "full"
	end
	table.insert(c.members, uid)
	c.names[uid] = name or "Crew"
	self.byPlayer[uid] = c.id
	return true, nil
end

-- Rolls the crew out: the heist starts (each member's cooldown with it). The crew's members.
function Server.roll(self: State, crewId: number): { number }?
	local c = self.crews[crewId]
	if not c or c.phase ~= "lobby" then
		return nil
	end
	local d = Heists.BY_ID[c.heist]
	if #c.members < d.crewMin then
		return nil
	end
	for _, other in self.crews do
		if other ~= c and other.heist == c.heist and other.phase == "inside" and other.bank.key == c.bank.key then
			return nil
		end
	end
	local now = self.deps.clock()
	c.phase = "inside"
	c.startedAt = now
	c.alarmAt = now + Heists.ALARM
	local t = self.deps.now()
	for _, uid in c.members do
		write(self, uid, Heists.rolled(Server.record(self, uid), c.heist, t))
	end
	return c.members
end

local function finish(self: State, c: Crew, events: { Event })
	if c.phase == "done" then
		return
	end
	c.phase = "done"
	for _, uid in c.members do
		if self.byPlayer[uid] == c.id then
			self.byPlayer[uid] = nil
		end
	end
	table.insert(events, { crew = c, what = "done" })
end

-- Leaves the crew: out of the lobby (the planner's place goes to the next in; nobody left, no
-- crew), or out of the heist (their bag goes back where it was).
function Server.leave(self: State, uid: number): { Event }
	local events: { Event } = {}
	local c = crewOf(self, uid)
	if not c then
		return events
	end
	self.byPlayer[uid] = nil
	if c.phase == "lobby" then
		local i = table.find(c.members, uid)
		if i then
			table.remove(c.members, i)
		end
		if #c.members == 0 then
			self.crews[c.id] = nil
			table.insert(events, { crew = c, what = "disband" })
		elseif c.leader == uid then
			c.leader = c.members[1]
		end
		return events
	end
	if c.phase == "inside" then
		local k = carrying(c, uid)
		if k then
			c.bags[k] = { at = "vault" }
			table.insert(events, { crew = c, what = "dropped", uid = uid, k = k })
		end
		if c.out[uid] == nil then
			c.out[uid] = "left"
		end
		c.wanted[uid] = nil
		local left = false
		for _, m in c.members do
			if c.out[m] == nil then
				left = true
			end
		end
		if not left then
			finish(self, c, events)
		end
	end
	return events
end

---------------------------------------------------------------------------------------------------
-- The jobs.

-- The panel's prompt: the wires come up on this member's card. False if not here.
function Server.hackOpen(self: State, uid: number, p: Pos): boolean
	local c = crewOf(self, uid)
	if not c or not active(c, uid) or c.hacked or dist(c.panel, p.x, p.y, p.z) > Heists.NEAR then
		return false
	end
	c.hackOpen[uid] = self.deps.clock()
	return true
end

-- The wires matched: the panel's cut (the drill can start). False if it isn't believed.
function Server.hack(self: State, uid: number, p: Pos): boolean
	local c = crewOf(self, uid)
	if not c or not active(c, uid) or c.hacked then
		return false
	end
	local opened = c.hackOpen[uid]
	local now = self.deps.clock()
	if not opened or now - opened < Heists.HACK_MIN or now - opened > 90 or dist(c.panel, p.x, p.y, p.z) > Heists.NEAR + 4 then
		return false
	end
	c.hacked = true
	c.hackOpen = {}
	return true
end

-- The drill set up on the vault door (after the panel's cut).
function Server.drillStart(self: State, uid: number, p: Pos): boolean
	local c = crewOf(self, uid)
	if not c or c.keys or not active(c, uid) or not c.hacked or c.drillOn or c.vault ~= "closed" or dist(c.drillAt, p.x, p.y, p.z) > Heists.NEAR then
		return false
	end
	c.drillOn = true
	return true
end

-- Key k (1 or 2) turned at the Diamond Exchange (after the panel's cut). "open" if the other key
-- was turned by someone else less than KEY_WINDOW ago (the cage's gate goes up), "turned" if it's
-- waiting on the other, nil if it can't be turned (too far, not yet, no keys).
function Server.key(self: State, uid: number, k: number, p: Pos): string?
	local c = crewOf(self, uid)
	local K = c and c.keys
	if not c or not K or not K[k] or not active(c, uid) or not c.hacked or c.vault ~= "closed" or p.driving then
		return nil
	end
	if dist(K[k], p.x, p.y, p.z) > Heists.NEAR then
		return nil
	end
	local now = self.deps.clock()
	c.turned[k] = { uid = uid, at = now }
	local other = c.turned[3 - k]
	if other and other.uid ~= uid and now - other.at <= Heists.KEY_WINDOW then
		c.vault = "open"
		c.turned = {}
		return "open"
	end
	return "turned"
end

-- COOL: the drill's heat back to nothing, once it's red.
function Server.cool(self: State, uid: number, p: Pos): boolean
	local c = crewOf(self, uid)
	if not c or not active(c, uid) or not c.drillOn or not Heists.canCool(c.heat) or dist(c.drillAt, p.x, p.y, p.z) > Heists.NEAR + 4 then
		return false
	end
	c.heat = 0
	return true
end

-- LOOP at the Reserve's security screens: the cameras show a loop for a while (not once the
-- alarm's gone). False if not here.
function Server.loop(self: State, uid: number, p: Pos): boolean
	local c = crewOf(self, uid)
	local m = c and c.monitors
	if not c or not m or not active(c, uid) or c.alarm or p.driving or dist(m, p.x, p.y, p.z) > Heists.NEAR then
		return false
	end
	c.loopUntil = self.deps.clock() + Heists.LOOP_TIME
	return true
end

-- Picks up bag k from the vault floor.
function Server.grab(self: State, uid: number, k: number, p: Pos): boolean
	local c = crewOf(self, uid)
	if not c or not active(c, uid) or c.vault ~= "open" or p.driving or carrying(c, uid) then
		return false
	end
	local b = c.bags[k]
	local at = c.bagAt[k]
	if not b or not at or b.at ~= "vault" or dist(at, p.x, p.y, p.z) > Heists.BAG_NEAR then
		return false
	end
	c.bags[k] = { at = "carried", by = uid }
	return true
end

-- Throws the bag on your back into the van. The bag's number, or nil.
function Server.load(self: State, uid: number, p: Pos): number?
	local c = crewOf(self, uid)
	if not c or not active(c, uid) then
		return nil
	end
	local k = carrying(c, uid)
	if not k or flat(c.van, p.x, p.z) > c.van.r then
		return nil
	end
	c.bags[k] = { at = "van" }
	c.loaded += 1
	return k
end

---------------------------------------------------------------------------------------------------
-- The clock: the lobby, the drill, the alarm, who's wanted, the end.

function Server.step(self: State, dt: number, pos: { [number]: Pos }): { Event }
	local events: { Event } = {}
	local now = self.deps.clock()
	local ids = {}
	for id in self.crews do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local c = self.crews[id]
		if c.phase == "lobby" then
			if now >= c.lobbyUntil then
				if Server.roll(self, c.id) then
					table.insert(events, { crew = c, what = "roll" })
				else
					-- (Too few, or the bank's taken: the lobby's off.)
					for _, uid in c.members do
						self.byPlayer[uid] = nil
					end
					self.crews[c.id] = nil
					table.insert(events, { crew = c, what = "disband" })
				end
			end
			continue
		end
		if c.phase == "done" then
			continue
		end
		local d = Heists.BY_ID[c.heist]
		-- The drill, while anyone in the heist is at it.
		if c.drillOn and c.vault == "closed" then
			local manned = false
			for _, uid in c.members do
				local p = pos[uid]
				if p and active(c, uid) and not p.driving and dist(c.drillAt, p.x, p.y, p.z) <= Heists.NEAR + 6 then
					manned = true
				end
			end
			if manned then
				local was = c.heat
				c.progress, c.heat = Heists.drill(c.progress, c.heat, dt)
				if was < 1 and c.heat >= 1 then
					table.insert(events, { crew = c, what = "jam" })
				end
				if c.progress >= 1 then
					c.vault = "open"
					c.drillOn = false
					c.heat = 0
					table.insert(events, { crew = c, what = "open" })
				end
			end
		end
		-- Getting in a car with a bag on your back: the bag's left where you stood (back on the pile).
		for _, uid in c.members do
			local p = pos[uid]
			local k = carrying(c, uid)
			if k and p and p.driving then
				c.bags[k] = { at = "vault" }
				table.insert(events, { crew = c, what = "dropped", uid = uid, k = k })
			end
		end
		-- The Reserve's guards and cameras: in sight too long, the alarm goes now.
		if c.bank.site == "reserve" and not c.alarm then
			local t = now - c.startedAt
			local looped = now < c.loopUntil
			for _, uid in c.members do
				local p = pos[uid]
				if p and active(c, uid) and not p.driving then
					local a, l = Heists.blockOf(p.x, p.z)
					local by = if p.y - c.bank.y < 12 then Heists.watched(t, a, l, looped) else nil
					local was = c.seen[uid] or 0
					if by then
						c.seen[uid] = was + dt
						if c.seen[uid] >= Heists.SEEN_TIME and now < c.alarmAt then
							c.alarmAt = now
							c.seenBy = by
							table.insert(events, { crew = c, what = "spotted", uid = uid })
						end
					else
						c.seen[uid] = math.max(0, was - dt * 2)
					end
				end
			end
		end
		-- The Diamond Exchange's lasers: a body through a beam that's on, the alarm goes now.
		if c.bank.site == "exchange" and not c.alarm and c.vault == "closed" then
			local t = now - c.startedAt
			local floor = c.bank.y + (Heists.spotsAt(c.bank, 0).floor or 0)
			for _, uid in c.members do
				local p = pos[uid]
				if p and active(c, uid) and not p.driving then
					local a, l = Heists.toBank(c.bank, p.x, p.z)
					local rh = p.y - floor
					local was = c.last[uid]
					c.last[uid] = { a = a, l = l, rh = rh }
					if was and Heists.laserHit(t, was.a, was.l, was.rh, a, l, rh) and now < c.alarmAt then
						c.alarmAt = now
						c.seenBy = "laser"
						table.insert(events, { crew = c, what = "spotted", uid = uid })
					end
				end
			end
		end
		-- The alarm: when its clock runs out, or someone drives off from the bank.
		if not c.alarm then
			local rolled = false
			for _, uid in c.members do
				local p = pos[uid]
				if p and active(c, uid) and p.driving and flat(c.door, p.x, p.z) > Heists.ROLL_OFF then
					rolled = true
				end
			end
			if now >= c.alarmAt or rolled then
				c.alarm = true
				c.alarmedAt = now
				table.insert(events, { crew = c, what = "alarm" })
			end
		end
		-- Wanted: at once at the wheel, or when the police get there on foot.
		if c.alarm then
			for _, uid in c.members do
				local p = pos[uid]
				if active(c, uid) and not c.wanted[uid] and p and (p.driving or now - c.alarmedAt >= Heists.FOOT_GRACE) then
					c.wanted[uid] = true
					table.insert(events, { crew = c, what = "wanted", uid = uid, k = d.stars })
				end
			end
		end
		-- The end: everyone's out, or it's gone on too long.
		local still = false
		for _, uid in c.members do
			if c.out[uid] == nil then
				still = true
			end
		end
		if still and now - c.startedAt > Heists.END_AFTER then
			for _, uid in c.members do
				if c.out[uid] == nil then
					c.out[uid] = "lost"
					c.wanted[uid] = nil
					table.insert(events, { crew = c, what = "lost", uid = uid })
				end
			end
			still = false
		end
		if not still then
			finish(self, c, events)
		end
	end
	-- (Crews long done are let go.)
	for id, c in self.crews do
		if c.phase == "done" and now - c.startedAt > Heists.END_AFTER + 120 then
			self.crews[id] = nil
		end
	end
	return events
end

---------------------------------------------------------------------------------------------------
-- How it ends for each member (from the police chase: server/Chase's escape and bust).

export type Paid = { heist: string, bags: number, total: number, coins: number, xp: number, gems: number, crew: number, escaped: boolean, best: boolean, title: string?, badge: boolean?, car: string? }

-- Got away: the whole take for the bags in the van, at their level. Nil if they weren't wanted in
-- a heist (or the pay didn't go in).
-- (`p`, where they are: still by the bank, they haven't got away, GETAWAY.)
function Server.escaped(self: State, uid: number, level: number, p: Pos?): (Paid?, { Event })
	local events: { Event } = {}
	local c = crewOf(self, uid)
	if not c or not active(c, uid) or not c.wanted[uid] then
		return nil, events
	end
	if p and flat(c.door, p.x, p.z) < Heists.GETAWAY then
		return nil, events
	end
	local d = Heists.BY_ID[c.heist]
	local pay = Heists.pay(d, c.loaded, level)
	local rec = Server.record(self, uid)
	local after = if c.loaded > 0 then Heists.escape(rec, c.heist, pay.coins, c.leader == uid) else rec
	-- The Bullion, on the twentieth getaway (if the game has the car).
	local car: string? = nil
	local carDef = self.deps.carDef
	if c.loaded > 0 and Heists.carDue(after) and (not carDef or carDef(Heists.CAR)) then
		car = Heists.CAR
	end
	if pay.coins > 0 and not self.deps.pay(uid, { coins = pay.coins, xp = pay.xp, gems = pay.gems, car = car }) then
		return nil, events
	end
	c.out[uid] = "escaped"
	c.wanted[uid] = nil
	local best = false
	local title: string? = nil
	local badge = false
	if c.loaded > 0 then
		best = pay.coins > rec.best
		title = Heists.newTitle(rec, after)
		badge = Heists.badge(after) and not Heists.badge(rec)
		if car then
			after.car = true
		end
		write(self, uid, after)
		-- (This week's BIGGEST SCORE board: the crew's take, once, under the planner's name.)
		if not c.scored then
			c.scored = true
			Server.score(self, c.leader, c.names[c.leader] or "Crew", #c.members, pay.coins)
		end
	end
	-- A crew member who dropped out is owed the take (once, when the first of the crew gets away).
	if c.loaded > 0 and not c.owedDone then
		c.owedDone = true
		for _, m in c.members do
			if c.out[m] == "left" then
				owe(self, m, `{c.id}_{c.startedAt}_{m}`, c.heist, c.loaded)
			end
		end
	end
	local xpGain = self.deps.xpGain
	local paid: Paid = {
		heist = c.heist,
		bags = c.loaded,
		total = d.bags,
		coins = pay.coins,
		xp = if xpGain and pay.xp > 0 then xpGain(level, pay.xp) else pay.xp,
		gems = pay.gems,
		crew = #c.members,
		escaped = true,
		best = best,
		title = title,
		badge = if badge then true else nil,
		car = car,
	}
	local left = false
	for _, m in c.members do
		if c.out[m] == nil then
			left = true
		end
	end
	if not left then
		finish(self, c, events)
	end
	return paid, events
end

-- Caught: the heist's take is gone for them (only that).
function Server.busted(self: State, uid: number): (boolean, { Event })
	local events: { Event } = {}
	local c = crewOf(self, uid)
	if not c or not active(c, uid) or not c.wanted[uid] then
		return false, events
	end
	c.out[uid] = "busted"
	c.wanted[uid] = nil
	local k = carrying(c, uid)
	if k then
		c.bags[k] = { at = "vault" }
		table.insert(events, { crew = c, what = "dropped", uid = uid, k = k })
	end
	write(self, uid, Heists.bust(Server.record(self, uid)))
	local left = false
	for _, m in c.members do
		if c.out[m] == nil then
			left = true
		end
	end
	if not left then
		finish(self, c, events)
	end
	return true, events
end

-- Pays what a player's owed from a crew that got away after they dropped out. The pay that went in.
function Server.settle(self: State, uid: number, level: number): { Paid }
	local rec = Server.record(self, uid)
	local out = {}
	if next(rec.owed) == nil then
		return out
	end
	local r, list = Heists.payOwed(rec, self.deps.now())
	local xpGain = self.deps.xpGain
	for _, o in list do
		local d = Heists.BY_ID[o.heist]
		local pay = Heists.pay(d, o.bags, level)
		if pay.coins > 0 and not self.deps.pay(uid, { coins = pay.coins, xp = pay.xp, gems = pay.gems }) then
			-- (Not paid: kept owed for next time.)
			return out
		end
		table.insert(out, { heist = o.heist, bags = o.bags, total = d.bags, coins = pay.coins, xp = if xpGain and pay.xp > 0 then xpGain(level, pay.xp) else pay.xp, gems = pay.gems, crew = 0, escaped = true, best = false })
	end
	write(self, uid, r)
	return out
end

-- What a crew member's card shows (JSON for the "Heist" attribute).
function Server.view(self: State, uid: number): any
	local c = crewOf(self, uid)
	if not c then
		return nil
	end
	local d = Heists.BY_ID[c.heist]
	local names = {}
	local gold = {}
	for _, m in c.members do
		table.insert(names, c.names[m] or "Crew")
		table.insert(gold, Heists.badge(Server.record(self, m)))
	end
	local vaultBags = 0
	for _, b in c.bags do
		if b.at == "vault" then
			vaultBags += 1
		end
	end
	return {
		id = c.id,
		heist = c.heist,
		phase = c.phase,
		leader = c.leader == uid,
		crew = #c.members,
		max = d.crewMax,
		names = names,
		gold = gold,
		lobbyUntil = c.lobbyUntil,
		alarmAt = c.alarmAt,
		alarm = c.alarm,
		alarmedAt = c.alarmedAt,
		bank = c.bank.name,
		seed = c.bank.seed,
		hacked = c.hacked,
		hacking = if c.hackOpen[uid] then c.wires else nil,
		drill = c.drillOn,
		progress = math.floor(c.progress * 100 + 0.5) / 100,
		heat = math.floor(c.heat * 100 + 0.5) / 100,
		vault = c.vault,
		loaded = c.loaded,
		left = vaultBags,
		bags = d.bags,
		carrying = carrying(c, uid) ~= nil,
		wanted = c.wanted[uid] == true,
		out = c.out[uid],
		site = c.bank.site,
		t0 = c.startedAt,
		loopUntil = if c.monitors then c.loopUntil else nil,
		seen = if c.monitors then math.floor(math.min(1, (c.seen[uid] or 0) / Heists.SEEN_TIME) * 100 + 0.5) / 100 else nil,
		seenBy = c.seenBy,
		keys = if c.keys then (function()
			local now = self.deps.clock()
			local t1, t2 = c.turned[1], c.turned[2]
			return { t1 ~= nil and now - t1.at <= Heists.KEY_WINDOW, t2 ~= nil and now - t2.at <= Heists.KEY_WINDOW }
		end)() else nil,
	}
end

---------------------------------------------------------------------------------------------------
-- This week's BIGGEST SCORE board at The Hideout: each planner's biggest crew take this week
-- (bragging rights only, no prize). Kept in OrderedDataStores by week, in memory in tests.

Server.TOP = 8
local FRESH = 30 -- seconds a read of the board is kept

local function boardName(week: string): string
	return `BiggestScore_{week}`
end

local function weekOf(self: State): string
	local w = self.deps.week
	return if w then w() else "now"
end

-- A crew's take on the board, under its planner (kept only if it's their biggest this week; the
-- crew size goes with it, as coins * 10 + crew so one number holds both).
function Server.score(self: State, leader: number, name: string, crew: number, coins: number)
	local week = weekOf(self)
	local value = math.floor(coins) * 10 + math.clamp(crew, 1, 9)
	self.names[leader] = name
	local ordered, plain = self.deps.ordered, self.deps.plain
	if ordered and plain then
		pcall(function()
			ordered(boardName(week)):UpdateAsync(tostring(leader), function(old: any): any
				if type(old) == "number" and old >= value then
					return nil
				end
				return value
			end)
		end)
		pcall(function()
			plain("BiggestScoreNames_v1"):SetAsync(tostring(leader), name)
		end)
	else
		self.mem[week] = self.mem[week] or {}
		local m = self.mem[week]
		m[leader] = math.max(m[leader] or 0, value)
	end
	self.cache = nil
end

-- The board's rows, biggest first.
function Server.top(self: State): { BoardRow }
	local week = weekOf(self)
	local c = self.cache
	if c and c.week == week and self.deps.clock() - c.at < FRESH then
		return c.rows
	end
	local list: { { id: number, v: number } } = {}
	local ordered, plain = self.deps.ordered, self.deps.plain
	if ordered then
		local ok, page = pcall(function()
			return ordered(boardName(week)):GetSortedAsync(false, Server.TOP):GetCurrentPage()
		end)
		if ok and type(page) == "table" then
			for _, e in page do
				local id = tonumber(e.key)
				if id and type(e.value) == "number" then
					table.insert(list, { id = id, v = e.value })
				end
			end
		end
	else
		local m: { [number]: number } = self.mem[week] or {}
		for id, v in m do
			table.insert(list, { id = id, v = v })
		end
		table.sort(list, function(a, b)
			if a.v ~= b.v then
				return a.v > b.v
			end
			return a.id < b.id
		end)
	end
	local rows: { BoardRow } = {}
	for i, e in list do
		if i > Server.TOP then
			break
		end
		local name = self.names[e.id]
		if not name and plain then
			pcall(function()
				local v = plain("BiggestScoreNames_v1"):GetAsync(tostring(e.id))
				if type(v) == "string" then
					name = v
					self.names[e.id] = v
				end
			end)
		end
		table.insert(rows, { id = e.id, name = name or "Crew", coins = e.v // 10, crew = e.v % 10 })
	end
	self.cache = { at = self.deps.clock(), week = week, rows = rows }
	return rows
end

function Server.forget(self: State, uid: number): { Event }
	local events = Server.leave(self, uid)
	self.records[uid] = nil
	return events
end

---------------------------------------------------------------------------------------------------
-- Roblox: the remote, the planning table, the props, the clock, the police.

export type Chase = {
	force: (player: Player, stars: number) -> (),
	clear: (player: Player) -> (),
	hook: (fn: (player: Player, how: string) -> ()) -> (),
}

-- The heist title over the player's head (shared/HeadTitles "HeistTitle"): the rarest earned.
local TITLE_COLORS = {
	Safecracker = { "#ffd54a", "#3a2600" },
	Mastermind = { "#b9f6ca", "#0b3a1e" },
	["Diamond Hands"] = { "#a8ecff", "#0a2f4a" },
}
local function showTitle(player: Player, name: string?)
	player:SetAttribute("HeistTitle", name)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("HeistTitle") :: BillboardGui?
	if not name then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "HeistTitle"
		g.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Text = ""
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
		gui = g
	end
	local label = (gui :: any):FindFirstChild("Text") :: TextLabel?
	if label then
		local c = TITLE_COLORS[name] or TITLE_COLORS.Safecracker
		label.Text = `{if name == "Diamond Hands" then "💎" else "💰"} {string.upper(name)}`
		label.TextColor3 = Color3.fromHex(c[1])
		label.TextStrokeColor3 = Color3.fromHex(c[2])
	end
	pcall(function()
		(require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HeadTitles")) :: any).stack(head)
	end)
end

function Server.attach(self: State, remotes: Instance, world: Instance?, chase: Chase?, extra: any?)
	local Players = game:GetService("Players")
	local HttpService = game:GetService("HttpService")
	local Props = require(script.Parent:WaitForChild("HeistProps")) :: any
	local event = Instance.new("RemoteEvent")
	event.Name = "Heist"
	event.Parent = remotes
	local parent = world or workspace
	local notes = 0
	local function level(uid: number): number
		local f = extra and extra.level
		return if f then f(uid) else 1
	end
	local function note(player: Player?, what: string)
		if player then
			notes += 1
			player:SetAttribute("HeistNote", `{notes}|{what}`)
		end
	end
	local function playerOf(uid: number): Player?
		return Players:GetPlayerByUserId(uid)
	end
	local function posOf(player: Player): Pos?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local p = root.Position
		return { x = p.X, y = p.Y, z = p.Z, driving = player:GetAttribute("Driving") == true }
	end
	local lastView: { [number]: string } = {}
	-- The Velora Reserve heist on every screen (client/ReserveHeist: the guards on their routes,
	-- the cameras' sweep, the roll-up and vault doors, the sirens): the world's "ReserveHeist".
	local lastSite: string? = nil
	local lastEx: string? = nil
	local function site(c: Crew)
		if c.bank.site == "exchange" then
			-- (The Diamond Exchange's: client/ExchangeHeist's lasers, roll-up door, cage gate, sirens.)
			local raw = nil
			if c.phase == "inside" then
				raw = HttpService:JSONEncode({ id = c.id, t0 = c.startedAt, hacked = c.hacked, vault = c.vault, alarm = c.alarm })
			end
			if raw ~= lastEx then
				lastEx = raw
				parent:SetAttribute("ExchangeHeist", raw)
			end
			return
		end
		if c.bank.site ~= "reserve" then
			return
		end
		local raw = nil
		if c.phase == "inside" then
			raw = HttpService:JSONEncode({ id = c.id, t0 = c.startedAt, loop = c.loopUntil, hacked = c.hacked, vault = c.vault, alarm = c.alarm })
		end
		if raw ~= lastSite then
			lastSite = raw
			parent:SetAttribute("ReserveHeist", raw)
		end
	end
	local function publish(c: Crew)
		site(c)
		for _, uid in c.members do
			local player = playerOf(uid)
			if player then
				local v = Server.view(self, uid)
				local raw = if v then HttpService:JSONEncode(v) else nil
				if raw ~= lastView[uid] then
					lastView[uid] = raw
					player:SetAttribute("Heist", raw)
				end
				player:SetAttribute("HeistBag", if v and v.carrying then true else nil)
			end
		end
	end
	local function clearPlayer(player: Player)
		lastView[player.UserId] = nil
		player:SetAttribute("Heist", nil)
		player:SetAttribute("HeistBag", nil)
		if player:GetAttribute("HeistStars") ~= nil then
			player:SetAttribute("HeistStars", nil)
			player:SetAttribute("HeistFrom", nil)
			if chase then
				pcall(chase.clear, player)
			end
		end
		Props.dropBag(player)
	end
	-- Each crew's props at its bank (server/HeistProps).
	local built: { [number]: any } = {}
	local function propsFor(c: Crew): any
		local b = built[c.id]
		if b then
			return b
		end
		local ok, made = pcall(Props.build, c, parent, {
			panel = function(player: Player)
				local p = posOf(player)
				if p and Server.hackOpen(self, player.UserId, p) then
					publish(c)
				end
			end,
			drill = function(player: Player)
				local p = posOf(player)
				if not p then
					return
				end
				if Server.drillStart(self, player.UserId, p) then
					Props.setDrill(built[c.id], true)
					publish(c)
				elseif not c.hacked then
					note(player, "panel")
				elseif Server.cool(self, player.UserId, p) then
					note(player, "cool")
					publish(c)
				end
			end,
			grab = function(player: Player, k: number)
				local p = posOf(player)
				if p and Server.grab(self, player.UserId, k, p) then
					Props.carry(built[c.id], k, player)
					publish(c)
				end
			end,
			load = function(player: Player)
				local p = posOf(player)
				local k = p and Server.load(self, player.UserId, p)
				if k then
					Props.loaded(built[c.id], k, player)
					publish(c)
				end
			end,
			key = function(player: Player, k: number)
				local p = posOf(player)
				local got = p and Server.key(self, player.UserId, k, p)
				if got == "open" then
					local props = built[c.id]
					if props then
						Props.setVault(props, "open")
					end
					for _, m in c.members do
						note(playerOf(m), "open")
					end
					publish(c)
				elseif got == "turned" then
					note(player, "key")
					publish(c)
					-- (The card's key lamp goes out again once the window's past.)
					task.delay(Heists.KEY_WINDOW + 0.1, function()
						publish(c)
					end)
				elseif not c.hacked then
					note(player, "panel")
				end
			end,
			loop = function(player: Player)
				local p = posOf(player)
				if p and Server.loop(self, player.UserId, p) then
					for _, m in c.members do
						note(playerOf(m), "loop")
					end
					publish(c)
				end
			end,
			getIn = function(player: Player)
				if active(c, player.UserId) and not player:GetAttribute("Driving") and not carrying(c, player.UserId) then
					Props.getIn(built[c.id], player, extra and extra.bestPI)
				end
			end,
		})
		if not ok then
			warn(`[Cartopia] heist props: {made}`)
			return nil
		end
		built[c.id] = made
		return made
	end
	local function handle(events: { Event })
		for _, e in events do
			local c = e.crew
			if e.what == "roll" then
				local props = propsFor(c)
				for i, uid in c.members do
					local player = playerOf(uid)
					if player then
						Props.arrive(c, player, i)
						note(player, "roll")
					end
				end
				if props then
					Props.setVault(props, "closed")
				end
				publish(c)
			elseif e.what == "disband" then
				for _, uid in c.members do
					local player = playerOf(uid)
					if player then
						clearPlayer(player)
						note(player, "disband")
					end
				end
			elseif e.what == "spotted" then
				for _, uid in c.members do
					note(playerOf(uid), if c.seenBy == "camera" then "camera" elseif c.seenBy == "laser" then "laser" else "guard")
				end
			elseif e.what == "jam" then
				for _, uid in c.members do
					note(playerOf(uid), "jam")
				end
			elseif e.what == "open" then
				local props = built[c.id]
				if props then
					Props.setDrill(props, false)
					Props.setVault(props, "open")
				end
				for _, uid in c.members do
					note(playerOf(uid), "open")
				end
				publish(c)
			elseif e.what == "dropped" then
				local props = built[c.id]
				local player = e.uid and playerOf(e.uid)
				if props and e.k then
					Props.putBack(props, e.k)
				end
				if player then
					Props.dropBag(player)
				end
				publish(c)
			elseif e.what == "alarm" then
				local props = built[c.id]
				if props then
					Props.alarm(props)
				end
				for _, uid in c.members do
					note(playerOf(uid), "alarm")
				end
				publish(c)
			elseif e.what == "wanted" then
				local player = e.uid and playerOf(e.uid)
				if player and e.k then
					player:SetAttribute("HeistStars", e.k)
					player:SetAttribute("HeistFrom", Vector3.new(c.door.x, c.door.y, c.door.z))
					if chase then
						pcall(chase.force, player, e.k)
					end
				end
				publish(c)
			elseif e.what == "lost" then
				local player = e.uid and playerOf(e.uid)
				if player then
					notes += 1
					player:SetAttribute("HeistPrize", `{notes}|{HttpService:JSONEncode({ heist = c.heist, lost = true })}`)
					clearPlayer(player)
				end
			elseif e.what == "done" then
				if c.bank.site == "reserve" and lastSite then
					lastSite = nil
					parent:SetAttribute("ReserveHeist", nil)
				end
				if c.bank.site == "exchange" and lastEx then
					lastEx = nil
					parent:SetAttribute("ExchangeHeist", nil)
				end
				for _, uid in c.members do
					local player = playerOf(uid)
					if player then
						clearPlayer(player)
					end
				end
				local props = built[c.id]
				built[c.id] = nil
				if props then
					task.delay(25, function()
						pcall(Props.destroy, props)
					end)
				end
			end
		end
	end
	-- The planning table in The Hideout: E opens the card. (So do the crew headquarters' own tables:
	-- server/CrewRow, through extra.tables.)
	local function plan(player: Player)
		local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
		if GetIn.racing(player) then
			return
		end
		local uid = player.UserId
		task.spawn(function()
			local info = Server.tableInfo(self, uid, level(uid))
			event:FireClient(player, "table", info)
		end)
	end
	if extra and extra.tables then
		extra.tables(plan)
	end
	task.spawn(function()
		local ok, prompt = pcall(Props.table, parent)
		if not ok or not prompt then
			warn(`[Cartopia] heist table: {prompt}`)
			return
		end
		prompt.Triggered:Connect(plan)
	end)
	-- This week's BIGGEST SCORE board on The Hideout's wall: redrawn every minute.
	task.spawn(function()
		local ok, face = pcall(Props.board, parent)
		if not ok or not face then
			warn(`[Cartopia] heist board: {face}`)
			return
		end
		while face.Parent do
			pcall(Props.drawBoard, face, Server.top(self))
			task.wait(60)
		end
	end)
	-- The police: an escape or a bust in a heist's chase comes back here.
	if chase then
		chase.hook(function(player: Player, how: string)
			local uid = player.UserId
			local c = crewOf(self, uid)
			if not c then
				return
			end
			if how == "escape" then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local at = root and { x = root.Position.X, y = root.Position.Y, z = root.Position.Z, driving = false } or nil
				local k = player:GetAttribute("HeistStars")
				if at and c.wanted[uid] and flat(c.door, at.x, at.z) < Heists.GETAWAY then
					-- Still by the bank: not got away. The chase starts again (client/Police
					-- starts a heist chase when HeistStars comes back).
					player:SetAttribute("HeistStars", nil)
					task.delay(0.5, function()
						if c.wanted[uid] and player.Parent then
							player:SetAttribute("HeistStars", k)
							if chase then
								pcall(chase.force, player, k)
							end
						end
					end)
					return
				end
				local paid, events = Server.escaped(self, uid, level(uid), at)
				if paid then
					if paid.title then
						showTitle(player, Heists.titleOf(Server.record(self, uid)))
					end
					notes += 1
					player:SetAttribute("HeistPrize", `{notes}|{HttpService:JSONEncode(paid)}`)
					player:SetAttribute("HeistStars", nil)
					player:SetAttribute("HeistFrom", nil)
					publish(c)
					clearPlayer(player)
					if extra and extra.counted then
						pcall(extra.counted, uid, paid)
					end
				end
				handle(events)
			elseif how == "busted" then
				local ok, events = Server.busted(self, uid)
				if ok then
					notes += 1
					player:SetAttribute("HeistPrize", `{notes}|{HttpService:JSONEncode({ heist = c.heist, busted = true, bags = c.loaded, total = c.bags and #c.bags or 0 })}`)
					player:SetAttribute("HeistStars", nil)
					player:SetAttribute("HeistFrom", nil)
					clearPlayer(player)
				end
				handle(events)
			end
		end)
	end
	-- Every crew, five times a second.
	task.spawn(function()
		local beat = 0
		while true do
			local dt = task.wait(0.2)
			local pos: { [number]: Pos } = {}
			for _, player in Players:GetPlayers() do
				if self.byPlayer[player.UserId] then
					pos[player.UserId] = posOf(player) :: any
				end
			end
			local ok, events = pcall(Server.step, self, dt, pos)
			if not ok then
				warn(`[Cartopia] heists: {events}`)
				continue
			end
			handle(events)
			beat += dt
			-- (The drill's progress and heat on the cards, while it runs.)
			if beat >= 0.4 then
				beat = 0
				for _, c in self.crews do
					if c.phase == "inside" then
						publish(c)
						local props = built[c.id]
						if props then
							Props.tick(props, c)
						end
					end
				end
			end
		end
	end)
	event.OnServerEvent:Connect(function(player: Player, op: any, arg: any)
		local uid = player.UserId
		if op == "plan" and type(arg) == "string" then
			local c, why = Server.plan(self, uid, arg, player.DisplayName)
			if c then
				publish(c)
			else
				note(player, why or "none")
			end
		elseif op == "join" and type(arg) == "number" then
			local ok, why = Server.join(self, uid, arg, player.DisplayName)
			if ok then
				local c = crewOf(self, uid)
				if c then
					publish(c)
				end
			else
				note(player, why or "gone")
			end
		elseif op == "start" then
			local c = crewOf(self, uid)
			if c and c.phase == "lobby" and c.leader == uid then
				if Server.roll(self, c.id) then
					handle({ { crew = c, what = "roll" } })
				else
					note(player, "busy")
				end
			end
		elseif op == "leave" then
			local c = crewOf(self, uid)
			local events = Server.leave(self, uid)
			clearPlayer(player)
			if c then
				publish(c)
			end
			handle(events)
		elseif op == "hack" then
			local c = crewOf(self, uid)
			local p = posOf(player)
			if c and p and Server.hack(self, uid, p) then
				local props = built[c.id]
				if props then
					Props.hacked(props)
				end
				for _, m in c.members do
					note(playerOf(m), if c.monitors then "hackedLoop" elseif c.keys then "hackedKeys" else "hacked")
				end
				publish(c)
			end
		elseif op == "cool" then
			local c = crewOf(self, uid)
			local p = posOf(player)
			if c and p and Server.cool(self, uid, p) then
				publish(c)
			end
		end
	end)
	local function join(player: Player)
		task.spawn(function()
			Server.record(self, player.UserId)
			showTitle(player, Heists.titleOf(Server.record(self, player.UserId)))
			player.CharacterAdded:Connect(function()
				task.wait(1)
				showTitle(player, Heists.titleOf(Server.record(self, player.UserId)))
			end)
			if not player.Parent then
				return
			end
			-- (Pay a crew's take owed from a heist they dropped out of.)
			local paid = Server.settle(self, player.UserId, level(player.UserId))
			if #paid > 0 then
				task.wait(8)
				for _, p in paid do
					notes += 1
					local copy = table.clone(p) :: any
					copy.owed = true
					player:SetAttribute("HeistPrize", `{notes}|{HttpService:JSONEncode(copy)}`)
					task.wait(1)
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local c = crewOf(self, player.UserId)
		local events = Server.forget(self, player.UserId)
		lastView[player.UserId] = nil
		Props.dropBag(player)
		if c then
			publish(c)
		end
		handle(events)
	end)
	return event
end

function Server.start_(remotes: Instance, world: Instance?, deps: Deps, chase: Chase?, extra: any?): State
	local self = Server.new(deps)
	Server.attach(self, remotes, world, chase, extra)
	return self
end

return Server
