--!strict
-- Squad up: a team of up to six drivers on this server, crewmates, friends or anyone here. Everyone
-- in it sees the others on the map (client/Popups/Warp), and its leader brings them all along with one
-- tap: a race at the raceway, a heist, the Endless Depths, or just here. Each of the others gets a card
-- that goes by itself after a few seconds, with STAY on it (client/Squads); anyone in a race, a heist or
-- a run of their own is left alone.
--
-- Nothing's saved: a squad lasts while its drivers are on the server. Each player's game reads its
-- squad from the attribute "Squad" (JSON, Squads.view). Pure Luau, so the tests can run it.

local Squads = {}
Squads.__index = Squads

Squads.MAX = 6
Squads.ASK = 60 -- seconds an invite stays open
Squads.AGAIN = 60 -- seconds before someone who said no can be asked again
Squads.CALL = 14 -- seconds a call stays open
Squads.EVERY = 8 -- seconds between two calls
Squads.KINDS = { race = true, heist = true, depths = true, me = true }

export type Squad = { id: number, list: { number }, call: { n: number, kind: string, by: number, ends: number, who: { [number]: boolean } }?, calledAt: number }

export type Deps = {
	clock: () -> number,
	name: (userId: number) -> string,
	-- Shows a player their squad and the invites waiting (nil: neither).
	show: (userId: number, view: any?) -> (),
	-- Whether a player's in something of their own, and not to be called away.
	busy: (userId: number) -> boolean,
}

function Squads.new(deps: Deps): any
	return setmetatable({
		deps = deps,
		n = 0,
		of = {} :: { [number]: Squad },
		asks = {} :: { [number]: { [number]: number } }, -- asked -> who by -> when it runs out
		no = {} :: { [string]: number },
	}, Squads)
end

function Squads.view(self: any, userId: number): any?
	local s: Squad? = self.of[userId]
	local now = self.deps.clock()
	local asks = {}
	for by, ends in self.asks[userId] or {} do
		if ends > now then
			table.insert(asks, { id = by, name = self.deps.name(by), ends = ends, n = if self.of[by] then #self.of[by].list else 1 })
		end
	end
	table.sort(asks, function(a, b)
		return a.ends > b.ends
	end)
	local sent = {}
	for to, by in self.asks do
		if (by[userId] or 0) > now then
			table.insert(sent, to)
		end
	end
	table.sort(sent)
	if not s and #asks == 0 and #sent == 0 then
		return nil
	end
	local v: any = { asks = asks, sent = sent }
	if s then
		v.list = {}
		for i, id in s.list do
			v.list[i] = { id = id, name = self.deps.name(id) }
		end
		local c = s.call
		if c and c.ends > now and c.who[userId] then
			v.call = { n = c.n, kind = c.kind, by = c.by, name = self.deps.name(c.by), ends = c.ends }
		end
	end
	return v
end

local function show(self: any, ids: { number })
	for _, id in ids do
		self.deps.show(id, self:view(id))
	end
end

function Squads.list(self: any, userId: number): { number }
	local s: Squad? = self.of[userId]
	return if s then table.clone(s.list) else { userId }
end

function Squads.together(self: any, a: number, b: number): boolean
	return self.of[a] ~= nil and self.of[a] == self.of[b]
end

-- Asks a driver into the squad; anyone in it can. True, or nil and why not.
function Squads.invite(self: any, userId: number, to: number): (boolean?, string?)
	if to == userId or self:together(userId, to) then
		return nil, "squad already"
	end
	local now = self.deps.clock()
	local s: Squad? = self.of[userId]
	if s and #s.list >= Squads.MAX then
		return nil, "squad full"
	elseif self.of[to] then
		return nil, "squad taken"
	elseif (self.no[`{userId}>{to}`] or 0) > now then
		return nil, "squad no"
	end
	local theirs = self.asks[to] or {}
	self.asks[to] = theirs
	if (theirs[userId] or 0) > now then
		return true, nil
	end
	theirs[userId] = now + Squads.ASK
	show(self, { userId, to })
	return true, nil
end

function Squads.answer(self: any, userId: number, by: number, yes: boolean): (boolean?, string?)
	local now = self.deps.clock()
	local theirs = self.asks[userId]
	local ends = theirs and theirs[by]
	if not ends then
		return nil, "squad gone"
	end
	theirs[by] = nil
	if not yes then
		self.no[`{by}>{userId}`] = now + Squads.AGAIN
		show(self, { userId, by })
		return true, nil
	end
	local s: Squad? = self.of[by]
	if ends <= now or self.of[userId] then
		show(self, { userId, by })
		return nil, "squad gone"
	elseif s and #s.list >= Squads.MAX then
		show(self, { userId, by })
		return nil, "squad full"
	end
	if not s then
		self.n += 1
		local new: Squad = { id = self.n, list = { by }, call = nil, calledAt = -math.huge }
		self.of[by] = new
		s = new
	end
	local squad = s :: Squad
	table.insert(squad.list, userId)
	self.of[userId] = squad
	-- (In a squad now: the others who asked are answered.)
	local others = {}
	for id in theirs do
		table.insert(others, id)
	end
	self.asks[userId] = nil
	show(self, squad.list)
	show(self, others)
	return true, nil
end

-- Out of the squad. The next one in leads it; a squad of one is no squad.
function Squads.leave(self: any, userId: number): boolean
	local s: Squad? = self.of[userId]
	if not s then
		return false
	end
	local i = table.find(s.list, userId)
	if i then
		table.remove(s.list, i)
	end
	self.of[userId] = nil
	if #s.list == 1 then
		self.of[s.list[1]] = nil
	end
	show(self, { userId })
	show(self, s.list)
	return true
end

-- The leader lets one go.
function Squads.kick(self: any, userId: number, who: number): (boolean?, string?)
	local s: Squad? = self.of[userId]
	if not s or s.list[1] ~= userId or who == userId or self.of[who] ~= s then
		return nil, "squad lead"
	end
	self:leave(who)
	return true, nil
end

-- Gone from the server.
function Squads.forget(self: any, userId: number)
	self:leave(userId)
	local told = {}
	for by in self.asks[userId] or {} do
		table.insert(told, by)
	end
	self.asks[userId] = nil
	for to, by in self.asks do
		if by[userId] then
			by[userId] = nil
			table.insert(told, to)
		end
	end
	for k in self.no do
		local a, b = string.match(k, "^(%-?%d+)>(%-?%d+)$")
		if tonumber(a) == userId or tonumber(b) == userId then
			self.no[k] = nil
		end
	end
	show(self, told)
end

-- The leader calls everyone along. Returns who was called, or nil and why not. can(userId): false for
-- someone who can't go there yet.
function Squads.call(self: any, userId: number, kind: string, can: ((number) -> boolean)?): ({ number }?, string?)
	local s: Squad? = self.of[userId]
	if not s then
		return nil, "squad none"
	elseif s.list[1] ~= userId then
		return nil, "squad lead"
	elseif not Squads.KINDS[kind] then
		return nil, "try again"
	end
	local now = self.deps.clock()
	if now - s.calledAt < Squads.EVERY then
		return nil, "too soon"
	end
	s.calledAt = now
	self.n += 1
	local who, out = {}, {}
	for _, id in s.list do
		if id ~= userId and not self.deps.busy(id) and (not can or can(id)) then
			who[id] = true
			table.insert(out, id)
		end
	end
	s.call = { n = self.n, kind = kind, by = userId, ends = now + Squads.CALL, who = who }
	show(self, s.list)
	return out, nil
end

-- Every second: invites and calls that have run out go.
function Squads.step(self: any)
	local now = self.deps.clock()
	local told: { [number]: boolean } = {}
	for to, by in self.asks do
		for id, ends in by do
			if ends <= now then
				by[id] = nil
				told[to], told[id] = true, true
			end
		end
		if next(by) == nil then
			self.asks[to] = nil
		end
	end
	for id, s in self.of do
		if s.call and s.call.ends <= now then
			s.call = nil
			for _, m in s.list do
				told[m] = true
			end
		end
		local _ = id
	end
	for k, t in self.no do
		if t <= now then
			self.no[k] = nil
		end
	end
	for id in told do
		self.deps.show(id, self:view(id))
	end
end

return Squads
