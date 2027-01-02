--!strict
-- Crew showdowns and squad races at the Cartopia Raceway (shared/Showdown has the rules). One at a time
-- on a server: a driver asks another crew that's here, anyone in that crew says yes, both crews get a
-- card with GO to the grid, and the race is the Grand Prix's own (server/HubRace), with the same
-- countdown, rings and result card (client/Trials). A squad race (server/Squads) is the same race with
-- no sides and no prizes.
--
-- Everyone in both crews sees it through their attribute "Showdown" (JSON, Showdown.view).

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Rules = (if Shared then require(Shared:WaitForChild("Showdown")) else (require :: any)("../shared/Showdown")) :: any

local Showdown = {}
Showdown.__index = Showdown

export type Deps = {
	clock: () -> number, -- the server's time
	race: any, -- a HubRace of its own on the raceway
	-- The drivers of a crew who are here, and the crew as others see it: { id, name, tag, emblem, color }.
	here: (crewId: string) -> { number },
	crewOf: (userId: number) -> any?,
	name: (userId: number) -> string,
	-- Puts a player in their car on a free place on the grid: true, or false and why not.
	grid: (userId: number) -> (boolean, string?),
	-- Why the raceway can't be used now, or nil.
	taken: () -> string?,
	-- Shows a player how it stands (nil: take it away).
	show: (userId: number, view: any?) -> (),
	-- Coins for a driver who finished; what was really paid (0 once they've had today's).
	pay: (userId: number, won: boolean) -> number,
	-- A showdown's over.
	over: (won: any, lost: any, score: { a: number, b: number }, winners: { number }) -> (),
}

type Cur = {
	kind: string, -- "crew" or "squad"
	phase: string, -- "ask", "grid", "race", "done"
	a: any?,
	b: any?,
	by: number,
	ends: number, -- when this phase is over (the race: its time limit)
	side: { [number]: string }, -- who's in it
	sizes: { a: number, b: number },
	list: { number }?, -- a squad race's squad
	winner: string?,
	paid: { [number]: number },
	seen: { [number]: boolean },
}

function Showdown.new(deps: Deps): any
	return setmetatable({ deps = deps, cur = nil :: Cur?, no = {} :: { [string]: number } }, Showdown)
end

-- Everyone it concerns.
local function people(self: any, c: Cur): { [number]: string }
	local out: { [number]: string } = {}
	if c.kind == "squad" then
		for _, uid in c.list :: { number } do
			out[uid] = "a"
		end
		return out
	end
	for _, side in { "a", "b" } do
		for _, uid in self.deps.here((c :: any)[side].id) do
			out[uid] = side
		end
	end
	return out
end

local function places(self: any, c: Cur): { string }
	local out = {}
	for _, f in self.deps.race.finished do
		table.insert(out, c.side[f.id] or "a")
	end
	return out
end

-- What a player on this side sees.
function Showdown.view(self: any, userId: number, side: string): any
	local c = self.cur :: any
	local function of(s: string): any
		local n = 0
		for _, x in c.side do
			n += if x == s then 1 else 0
		end
		return { name = c[s].name, tag = c[s].tag, emblem = c[s].emblem, color = c[s].color, n = n }
	end
	local v: any = { kind = c.kind, phase = c.phase, ends = c.ends, by = self.deps.name(c.by), mine = c.by == userId, on = c.side[userId] ~= nil }
	if c.kind == "crew" then
		local other = if side == "a" then "b" else "a"
		v.us, v.them = of(side), of(other)
		v.asked = side == "b"
		if c.phase == "race" or c.phase == "done" then
			local s = Rules.score(places(self, c), c.sizes) :: any
			v.us.pts, v.them.pts = s[side], s[other]
		end
		if c.phase == "done" then
			v.won = c.winner == side
			v.coins = c.paid[userId]
		end
	end
	return v
end

local function show(self: any)
	local c: Cur? = self.cur
	if not c then
		return
	end
	local now = people(self, c)
	for uid in c.seen do
		if not now[uid] then
			c.seen[uid] = nil
			self.deps.show(uid, nil)
		end
	end
	for uid, side in now do
		c.seen[uid] = true
		self.deps.show(uid, self:view(uid, side))
	end
end
Showdown.refresh = show

local function clear(self: any): { [number]: { any } }
	local c: Cur? = self.cur
	self.cur = nil
	if c then
		for uid in c.seen do
			self.deps.show(uid, nil)
		end
	end
	return self.deps.race:close("time")
end

local function opening(self: any, c: Cur)
	local now = self.deps.clock()
	c.phase, c.ends = "grid", now + Rules.GRID
	self.deps.race.info.name = if c.kind == "squad" then "Squad Race" else "Crew Showdown"
	self.deps.race:open({ start = now, goAt = c.ends, stop = c.ends + self.deps.race.run })
end

local function pair(a: string, b: string): string
	return `{a}>{b}`
end

-- A driver asks another crew here to race theirs. True, or nil and why not.
function Showdown.ask(self: any, userId: number, rival: any): (boolean?, string?)
	local mine = self.deps.crewOf(userId)
	if not mine then
		return nil, "no crew"
	elseif not rival or rival.id == mine.id or #self.deps.here(rival.id) == 0 then
		return nil, "showdown gone"
	elseif self.cur then
		return nil, "showdown on"
	end
	local why = self.deps.taken()
	if why then
		return nil, why
	end
	local now = self.deps.clock()
	if (self.no[pair(mine.id, rival.id)] or 0) > now then
		return nil, "showdown no"
	end
	self.cur = { kind = "crew", phase = "ask", a = mine, b = rival, by = userId, ends = now + Rules.ASK, side = {}, sizes = { a = 0, b = 0 }, paid = {}, seen = {} }
	show(self)
	return true, nil
end

-- The asked crew's answer, from any of its drivers; or the one who asked taking it back.
function Showdown.answer(self: any, userId: number, yes: boolean): (boolean?, string?)
	local c: Cur? = self.cur
	if not c or c.phase ~= "ask" then
		return nil, "showdown gone"
	end
	local crew = self.deps.crewOf(userId)
	if not yes then
		if c.by == userId or (crew and crew.id == (c.b :: any).id) then
			if c.by ~= userId then
				self.no[pair((c.a :: any).id, (c.b :: any).id)] = self.deps.clock() + Rules.AGAIN
			end
			clear(self)
			return true, nil
		end
		return nil, "showdown gone"
	end
	if not crew or crew.id ~= (c.b :: any).id then
		return nil, "showdown gone"
	end
	opening(self, c)
	-- (The two who set it up go straight to the grid; the others have the card.)
	self:join(userId)
	self:join(c.by)
	show(self)
	return true, nil
end

-- A race for a squad: everyone in `list` may join. True, or nil and why not.
function Showdown.squad(self: any, userId: number, list: { number }): (boolean?, string?)
	if self.cur then
		return nil, "showdown on"
	end
	local why = self.deps.taken()
	if why then
		return nil, why
	end
	local c: Cur = { kind = "squad", phase = "grid", by = userId, ends = 0, side = {}, sizes = { a = 0, b = 0 }, list = table.clone(list), paid = {}, seen = {} }
	self.cur = c
	opening(self, c)
	local ok, no = self:join(userId)
	if not ok then
		clear(self)
		return nil, no
	end
	show(self)
	return true, nil
end

-- GO on the card: onto the grid.
function Showdown.join(self: any, userId: number): (boolean?, string?)
	local c: Cur? = self.cur
	local side = if c then people(self, c)[userId] else nil
	if not c or c.phase ~= "grid" or not side or self.deps.clock() > c.ends - 2 then
		return nil, "showdown gone"
	end
	if c.side[userId] then
		return true, nil
	end
	local n = 0
	for _, s in c.side do
		n += if s == side then 1 else 0
	end
	if n >= (if c.kind == "squad" then Rules.SIDE * 2 else Rules.SIDE) then
		return nil, "showdown full"
	end
	c.side[userId] = side
	local ok, why = self.deps.grid(userId)
	if self.cur ~= c then
		return nil, "showdown gone"
	end
	if not ok then
		c.side[userId] = nil
		return nil, why or "try again"
	end
	show(self)
	return true, nil
end

function Showdown.running(self: any, userId: number): boolean
	return self.deps.race:running(userId)
end

function Showdown.leave(self: any, userId: number)
	self.deps.race:leave(userId)
	local c: Cur? = self.cur
	if c then
		-- (Whoever's finished still counts for their crew.)
		local home = false
		for _, f in self.deps.race.finished do
			home = home or f.id == userId
		end
		if not home then
			c.side[userId] = nil
		end
		c.seen[userId] = nil
	end
end

local function settle(self: any, c: Cur)
	local order = places(self, c)
	local now = self.deps.clock()
	if c.kind == "squad" or #order == 0 then
		clear(self)
		return
	end
	c.winner = Rules.winner(order, c.sizes)
	c.phase, c.ends = "done", now + Rules.SHOWN
	local winners = {}
	for _, f in self.deps.race.finished do
		local won = c.side[f.id] == c.winner
		if won then
			table.insert(winners, f.id)
		end
		c.paid[f.id] = self.deps.pay(f.id, won)
	end
	local other = if c.winner == "a" then "b" else "a"
	self.deps.over((c :: any)[c.winner :: string], (c :: any)[other], Rules.score(order, c.sizes), winners)
	show(self)
end

-- Ten times a second. at(userId) says where a racer's car is: x, z, speed, driving (nil: not there).
-- Returns what to send each racer's game ({ [user id] = HubRace events }).
function Showdown.step(self: any, at: (userId: number) -> (number?, number?, number?, boolean?)): { [number]: { any } }
	local c: Cur? = self.cur
	if not c then
		return {}
	end
	local now = self.deps.clock()
	if c.phase == "ask" then
		if now >= c.ends or #self.deps.here((c.b :: any).id) == 0 then
			clear(self)
		end
		return {}
	elseif c.phase == "done" then
		if now >= c.ends then
			return clear(self)
		end
		return {}
	end
	local race = self.deps.race
	local out: { [number]: { any } } = {}
	local before = #race.finished
	for uid in c.side do
		local x, z, speed, driving = at(uid)
		local events = race:tick(uid, self.deps.name(uid), x or 0, z or 0, speed or 0, driving == true and x ~= nil, now, "")
		if #events > 0 then
			out[uid] = events
		end
	end
	if c.phase == "grid" then
		if now < c.ends then
			return out
		end
		-- GO: whoever's on the grid races. One crew alone: it's off.
		c.sizes = { a = 0, b = 0 }
		for uid, side in table.clone(c.side) do
			if race:running(uid) then
				(c.sizes :: any)[side] += 1
			else
				c.side[uid] = nil
			end
		end
		if c.sizes.a == 0 or (c.kind == "crew" and c.sizes.b == 0) then
			for uid, events in clear(self) do
				for _, e in events do
					e.why = "alone"
				end
				out[uid] = out[uid] or {}
				table.move(events, 1, #events, #out[uid] + 1, out[uid])
			end
			return out
		end
		c.phase, c.ends = "race", now + race.run
		show(self)
		return out
	end
	if #race.finished ~= before then
		if before == 0 then
			race.heat.stop = math.min(race.heat.stop, now + Rules.LATE)
		end
		show(self)
	end
	if next(race.racers) == nil then
		settle(self, c)
	end
	return out
end

return Showdown
