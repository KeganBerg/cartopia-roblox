--!strict
-- Every crew's headquarters (shared/CrewHQ), in one DataStore of its own, "CrewHQ_v1", changed with
-- UpdateAsync: "h:<crewId>". Nothing here is ever in a town's save. Without DataStores (tests, the
-- emulator) everything lives in memory.
--
-- Coins leave a player's town before they go in the fund, and each chip-in has its own id, so one
-- that's tried again after a store error can't count twice, and one that never got in is handed
-- back (init's crewChip).

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Rules = (if Shared then require(Shared:WaitForChild("CrewHQ")) else (require :: any)("../shared/CrewHQ")) :: any
local Decor = (if Shared then require(Shared:WaitForChild("CrewDecor")) else (require :: any)("../shared/CrewDecor")) :: any
local Levels = (if Shared then require(Shared:WaitForChild("CrewLevels")) else (require :: any)("../shared/CrewLevels")) :: any

local CrewHQ = {}
CrewHQ.__index = CrewHQ

local STORE = "CrewHQ_v1"
-- A headquarters as last read is good this many seconds (other servers change it too).
CrewHQ.FRESH = 20
-- Times a chip-in is tried before the coins go back.
CrewHQ.TRIES = 3

export type Mods = {
	plain: ((name: string) -> any)?,
	clock: () -> number,
	wait: ((number) -> ())?,
	-- A crew reached a level.
	grew: ((crewId: string, level: number) -> ())?,
}

export type CrewHQ = typeof(setmetatable(
	{} :: {
		mods: Mods,
		mem: { [string]: any },
		seen: { [string]: { at: number, hq: any } },
	},
	CrewHQ
))

function CrewHQ.new(mods: Mods): CrewHQ
	return setmetatable({ mods = mods, mem = {}, seen = {} }, CrewHQ)
end

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end

-- A crew's headquarters, and whether the store answered (nil, false: it didn't, which isn't the
-- same as a crew without one). fresh: read again even if it was read a moment ago.
function CrewHQ.get(self: CrewHQ, crewId: string, fresh: boolean?): (any?, boolean)
	local seen = self.seen[crewId]
	local now = self.mods.clock()
	if seen and not fresh and now - seen.at < CrewHQ.FRESH then
		return seen.hq, true
	end
	local plain = self.mods.plain
	local ok, v = true, nil :: any
	if plain then
		ok, v = pcall(function()
			return plain(STORE):GetAsync(`h:{crewId}`)
		end)
	else
		v = copy(self.mem[`h:{crewId}`])
	end
	if not ok then
		return nil, false
	end
	local hq = Rules.load(v)
	self.seen[crewId] = { at = now, hq = hq }
	return hq, true
end

-- Changes a headquarters in one step. fn gets it loaded and returns true to write it. Returns it as
-- written (nil: fn left it, or the store failed) and whether the store answered.
function CrewHQ.change(self: CrewHQ, crewId: string, fn: (any) -> boolean): (any?, boolean)
	local key = `h:{crewId}`
	local wrote: any = nil
	local function step(old: any): any
		wrote = nil
		local hq = Rules.load(old)
		if not fn(hq) then
			return nil
		end
		wrote = hq
		return hq
	end
	local plain = self.mods.plain
	local ok = true
	if plain then
		ok = pcall(function()
			plain(STORE):UpdateAsync(key, step)
		end)
	else
		local v = step(copy(self.mem[key]))
		if v ~= nil then
			self.mem[key] = copy(v)
		end
	end
	if not ok then
		return nil, false
	end
	if wrote then
		self.seen[crewId] = { at = self.mods.clock(), hq = wrote }
	end
	return wrote, true
end

-- Puts coins (already out of the member's town) in the fund. True when they're in: false means they
-- must go back. id: this chip-in's own id.
function CrewHQ.chip(self: CrewHQ, crewId: string, userId: number, amount: number, id: string): boolean
	for try = 1, CrewHQ.TRIES do
		local _, ok = self:change(crewId, function(hq)
			return Rules.chip(hq, userId, amount, id)
		end)
		if ok then
			return true
		end
		if self.mods.wait then
			self.mods.wait(try)
		end
	end
	-- (A write that said it failed may still have gone in.)
	local hq = self:get(crewId, true)
	return hq ~= nil and table.find(hq.ids, id) ~= nil
end

-- Adds the game's share for a weekly goal or a war won, once for each. True when it went in now.
function CrewHQ.bonus(self: CrewHQ, crewId: string, kind: string, week: string, keep: { string }, coins: number?): boolean
	local hq = self:get(crewId)
	if hq and hq.bonus[`{kind}:{week}`] then
		return false
	end
	local had = 0
	local wrote = self:change(crewId, function(h)
		had = h.xp
		return Rules.addBonus(h, kind, week, keep, coins)
	end)
	-- (Every bonus is XP for the crew's level too: shared/CrewLevels.)
	if wrote and self.mods.grew then
		local was, now = Levels.of(had), Levels.of(wrote.xp)
		if now > was then
			local grew = self.mods.grew
			if roblox then
				task.spawn(grew, crewId, now)
			else
				grew(crewId, now)
			end
		end
	end
	return wrote ~= nil
end

-- Opens the next level: what opened, or nil and why not. from: the level the player saw, so two
-- officers pressing at once open one level, not two.
function CrewHQ.open(self: CrewHQ, crewId: string, from: number): (any?, string?)
	local up, no = nil :: any, nil :: string?
	local _, ok = self:change(crewId, function(hq)
		up, no = nil, nil
		if hq.level ~= from then
			no = "hq opened"
			return false
		end
		up, no = Rules.open(hq)
		if up then
			-- (Its new rooms may be where furniture stood: that goes to the crew's storage.)
			Decor.settle(hq)
		end
		return up ~= nil
	end)
	if not ok then
		return nil, "try again"
	end
	return up, no
end

-- Parks a member's show car (nil: takes it away). Returns true, or nil and why not.
function CrewHQ.park(self: CrewHQ, crewId: string, userId: number, name: string, car: any?, members: { [string]: any }): (boolean?, string?)
	local no: string? = nil
	local key = tostring(userId)
	local _, ok = self:change(crewId, function(hq)
		no = nil
		-- (Cars of drivers who have left the crew go as soon as anyone parks.)
		for k in hq.cars do
			if not members[k] then
				hq.cars[k] = nil
			end
		end
		if not car then
			hq.cars[key] = nil
			return true
		end
		local old = hq.cars[key]
		local n = 0
		for _ in hq.cars do
			n += 1
		end
		if hq.level < 1 then
			no = "hq closed"
			return false
		elseif not old and n >= Rules.spaces(hq) then
			no = "hq spaces"
			return false
		end
		hq.cars[key] = { car = car, uid = car.uid, name = name, at = if old then old.at else self.mods.clock() }
		return true
	end)
	if not ok then
		return nil, "try again"
	end
	return if no then nil else true, no
end

-- One change to the furniture (shared/CrewDecor.change). Returns true, or nil and why not.
function CrewHQ.decorate(self: CrewHQ, crewId: string, op: string, arg: any): (boolean?, string?)
	local done, no = false, nil :: string?
	local _, ok = self:change(crewId, function(hq)
		if hq.level < 1 then
			done, no = false, "hq closed"
			return false
		end
		done, no = Decor.change(hq, op, arg, Rules.room(hq))
		return done
	end)
	if not ok then
		return nil, "try again"
	end
	return if done then true else nil, no
end

-- A gem piece (already paid for with the member's own gems) into the crew's storage. As chip: false
-- means the gems must go back.
function CrewHQ.give(self: CrewHQ, crewId: string, item: string, id: string): boolean
	for try = 1, CrewHQ.TRIES do
		local _, ok = self:change(crewId, function(hq)
			return Rules.give(hq, item, id)
		end)
		if ok then
			return true
		end
		if self.mods.wait then
			self.mods.wait(try)
		end
	end
	local hq = self:get(crewId, true)
	return hq ~= nil and table.find(hq.ids, id) ~= nil
end

-- A new crew photo on the wall (shared/CrewHQ.photo).
function CrewHQ.hang(self: CrewHQ, crewId: string, photo: any): boolean
	local _, ok = self:change(crewId, function(hq)
		hq.photo = photo
		return true
	end)
	return ok
end

-- Who may come in: "open" or "crew".
function CrewHQ.door(self: CrewHQ, crewId: string, door: string): (boolean?, string?)
	local _, ok = self:change(crewId, function(hq)
		hq.door = if door == "crew" then "crew" else "open"
		return true
	end)
	return if ok then true else nil, if ok then nil else "try again"
end

-- The crew is gone: so is its headquarters.
function CrewHQ.close(self: CrewHQ, crewId: string)
	self.seen[crewId] = nil
	self.mem[`h:{crewId}`] = nil
	local plain = self.mods.plain
	if plain then
		pcall(function()
			plain(STORE):RemoveAsync(`h:{crewId}`)
		end)
	end
end

-- What the Crew page shows one member.
function CrewHQ.view(self: CrewHQ, crewId: string, userId: number, members: { [string]: any }): any?
	local hq = self:get(crewId)
	if not hq then
		return nil
	end
	local top = {}
	for key, g in hq.gave do
		if members[key] and type(g) == "table" and (g.t or 0) > 0 then
			table.insert(top, { id = tonumber(key), name = members[key].name, coins = g.t })
		end
	end
	table.sort(top, function(a, b)
		if a.coins ~= b.coins then
			return a.coins > b.coins
		end
		return a.id < b.id
	end)
	local g = hq.gave[tostring(userId)] or {}
	return {
		level = hq.level,
		fund = hq.fund,
		-- What this member has put towards the next level (its prize needs a minimum).
		mine = g[tostring(hq.level + 1)] or 0,
		gave = g.t or 0,
		top = top,
		cars = Rules.parked(hq, members),
		spaces = Rules.spaces(hq),
		door = hq.door,
		done = table.clone(hq.done),
		items = #hq.decor,
	}
end

-- What decorating it needs: the furniture, where it stands, and what's left to spend.
function CrewHQ.decor(self: CrewHQ, crewId: string): any?
	local hq = self:get(crewId)
	return if hq then { decor = copy(hq.decor), items = table.clone(hq.items), fund = hq.fund, level = hq.level, cap = Rules.room(hq) } else nil
end

return CrewHQ
