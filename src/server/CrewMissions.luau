--!strict
-- The crews' weekly missions (shared/CrewMissions) as they're done. What each player here does waits
-- in memory and goes into their crew's record a minute at a time: "m:<crewId>" in "CrewHQ_v1",
-- { week, t = targets, n = counts }, its targets set by whoever counts first in the week. A mission
-- done pays the headquarters fund through CrewHQ.bonus, which gives each one once.

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Rules = (if Shared then require(Shared:WaitForChild("CrewMissions")) else (require :: any)("../shared/CrewMissions")) :: any

local Missions = {}
Missions.__index = Missions

local STORE = "CrewHQ_v1"
Missions.FRESH = 20

export type Deps = {
	plain: ((name: string) -> any)?,
	clock: () -> number,
	hq: any, -- server/CrewHQ
	weeks: () -> (string, string), -- CrewGoals.weeks
	-- Their crew's id (nil, false: the store didn't answer), and its active drivers.
	crewOf: (userId: number) -> (string?, boolean),
	active: (crewId: string) -> number?,
	-- A mission's done: the crew hears it. all: the third one.
	done: ((crewId: string, mission: any, all: boolean) -> ())?,
}

function Missions.new(deps: Deps): any
	return setmetatable({ deps = deps, mem = {} :: { [string]: any }, seen = {} :: { [string]: any }, waiting = {} :: { [number]: { [string]: number } } }, Missions)
end

-- Something a player did. Never waits.
function Missions.count(self: any, userId: number, stat: string, n: number)
	if not Rules.counts(stat) or n ~= n or n <= 0 then
		return
	end
	local w = self.waiting[userId] or {}
	self.waiting[userId] = w
	w[stat] = (w[stat] or 0) + n
end

local function read(raw: any, week: string): any
	if type(raw) == "table" and raw.week == week and type(raw.n) == "table" and type(raw.t) == "table" then
		return raw
	end
	return { week = week, n = { 0, 0, 0 }, t = {} }
end

-- Pays whatever's done and not yet paid (again after a store error too: the bonus counts once).
local function pay(self: any, crewId: string, rec: any, list: { any })
	local this, last = self.deps.weeks()
	local done = 0
	for i in list do
		if rec.t[i] and rec.n[i] >= rec.t[i] then
			done += 1
		end
	end
	for i, m in list do
		if rec.t[i] and rec.n[i] >= rec.t[i] then
			if self.deps.hq:bonus(crewId, `m{i}`, rec.week, { this, last }, Rules.COINS) and self.deps.done then
				pcall(self.deps.done, crewId, m, done == #list)
			end
		end
	end
	if done == #list then
		self.deps.hq:bonus(crewId, "all", rec.week, { this, last }, Rules.ALL)
	end
end

-- Puts what these players did in a crew's record. False when the store didn't take it.
function Missions._add(self: any, crewId: string, by: { [string]: number }): boolean
	local week = self.deps.weeks()
	local list = Rules.of(week)
	local any = false
	for _, m in list do
		any = any or (by[m.stat] or 0) > 0
	end
	if not any then
		return true
	end
	local active = self.deps.active(crewId)
	if not active then
		return false
	end
	local rec: any = nil
	local function step(old: any): any
		rec = read(old, week)
		for i, m in list do
			rec.t[i] = rec.t[i] or Rules.target(m, active)
			rec.n[i] = math.min((rec.n[i] or 0) + math.floor(by[m.stat] or 0), rec.t[i])
		end
		return rec
	end
	local key = `m:{crewId}`
	local plain = self.deps.plain
	local ok = true
	if plain then
		ok = pcall(function()
			plain(STORE):UpdateAsync(key, step)
		end)
	else
		self.mem[key] = step(self.mem[key])
	end
	if not ok then
		return false
	end
	self.seen[crewId] = { at = self.deps.clock(), rec = rec }
	pay(self, crewId, rec, list)
	return true
end

-- Writes what's waiting: everyone's, or one player's (they're leaving). Waits for the store.
function Missions.flush(self: any, only: number?)
	local crews: { [string]: { who: { number }, by: { [string]: number } } } = {}
	for userId, w in table.clone(self.waiting) do
		if only and only ~= userId then
			continue
		end
		local id, ok = self.deps.crewOf(userId)
		if not ok then
			continue -- (Kept for the next time.)
		end
		self.waiting[userId] = nil
		if id then
			local c = crews[id] or { who = {}, by = {} }
			crews[id] = c
			for stat, n in w do
				c.by[stat] = (c.by[stat] or 0) + n
			end
			table.insert(c.who, userId)
		end
	end
	for id, c in crews do
		if not self:_add(id, c.by) then
			for stat, n in c.by do
				self:count(c.who[1], stat, n)
			end
		end
	end
end

-- The Crew page's: { left?, { icon, name, n, t, done } x3 }, or nil when the store doesn't answer.
function Missions.view(self: any, crewId: string, active: number): { any }?
	local week = self.deps.weeks()
	local list = Rules.of(week)
	local seen = self.seen[crewId]
	local rec
	if seen and seen.rec.week == week and self.deps.clock() - seen.at < Missions.FRESH then
		rec = seen.rec
	else
		local plain = self.deps.plain
		local ok, v = true, self.mem[`m:{crewId}`]
		if plain then
			ok, v = pcall(function()
				return plain(STORE):GetAsync(`m:{crewId}`)
			end)
		end
		if not ok then
			return nil
		end
		rec = read(v, week)
		self.seen[crewId] = { at = self.deps.clock(), rec = rec }
		pay(self, crewId, rec, list)
	end
	local out = {}
	for i, m in list do
		local t = rec.t[i] or Rules.target(m, active)
		out[i] = { id = m.id, n = math.min(rec.n[i] or 0, t), t = t }
	end
	return out
end

return Missions
