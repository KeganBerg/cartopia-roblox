--!strict
-- Top HQs: this week's best liked crew headquarters. Anyone inside another crew's headquarters can
-- like it, once a week each; the week's board ranks them, and when it ends the top three get coins
-- in their funds (shared/CrewHQ.TOP).
--
-- Kept in OrderedDataStores, "CrewLikes_<week>" and "CrewVisits_<week>" (crew id -> how many) and
-- "CrewHQs" (crew id -> its level, for the places nobody has liked their way into yet), and what each
-- player has liked and visited in "CrewHQ_v1" under "l:<user id>": { week, l = { [crew id] = true },
-- v = { [crew id] = true } }. Without DataStores (tests, the emulator) it all lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Shared: any = if roblox then roblox:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local Rules = (if Shared then require(Shared:WaitForChild("CrewHQ")) else (require :: any)("../shared/CrewHQ")) :: any

local TopHQs = {}
TopHQs.__index = TopHQs

TopHQs.SHOWN = 20
-- Seconds a board is good for.
TopHQs.FRESH = 45

export type Deps = {
	plain: ((name: string) -> any)?,
	ordered: ((name: string) -> any)?,
	clock: () -> number,
	hq: any, -- server/CrewHQ
	weeks: () -> (string, string), -- CrewGoals.weeks
	crew: (crewId: string) -> any?, -- Crews.crew
	-- A crew's place in last week's top three has just been paid.
	won: ((crewId: string, place: number, coins: number) -> ())?,
}

function TopHQs.new(deps: Deps): any
	return setmetatable({
		deps = deps,
		mem = {} :: { [string]: any },
		boards = {} :: { [string]: { at: number, rows: { any } } },
		mine = {} :: { [number]: any }, -- what each player here has liked and visited this week
		likes = {} :: { [string]: number }, -- a headquarters' likes as last seen
		loading = {} :: { [number]: boolean },
		busy = {} :: { [number]: boolean },
		sized = {} :: { [string]: number },
	}, TopHQs)
end

-- ---- The stores ---------------------------------------------------------------------------------

-- Adds one to a crew's line on a board. Returns the new count, or nil when the store didn't answer.
local function add(self: any, board: string, crewId: string): number?
	local ordered = self.deps.ordered
	if not ordered then
		local b = self.mem[board] or {}
		self.mem[board] = b
		b[crewId] = (b[crewId] or 0) + 1
		return b[crewId]
	end
	local ok, n = pcall(function()
		return ordered(board):IncrementAsync(crewId, 1)
	end)
	return if ok then n else nil
end

local function count(self: any, board: string, crewId: string): number?
	local ordered = self.deps.ordered
	if not ordered then
		return (self.mem[board] or {})[crewId] or 0
	end
	local ok, n = pcall(function()
		return ordered(board):GetAsync(crewId)
	end)
	return if ok then n or 0 else nil
end

-- A board's best, as { { id, n } }; nil when the store didn't answer and nothing's been seen yet.
local function top(self: any, board: string): { any }?
	local now = self.deps.clock()
	local seen = self.boards[board]
	if seen and now - seen.at < TopHQs.FRESH then
		return seen.rows
	end
	local rows: { any } = {}
	local ordered = self.deps.ordered
	if ordered then
		local ok, got = pcall(function()
			return ordered(board):GetSortedAsync(false, TopHQs.SHOWN):GetCurrentPage()
		end)
		if not ok then
			return if seen then seen.rows else nil
		end
		for i, r in got do
			rows[i] = { id = r.key, n = r.value }
		end
	else
		for id, n in self.mem[board] or {} do
			table.insert(rows, { id = id, n = n })
		end
		table.sort(rows, function(a, b)
			return if a.n ~= b.n then a.n > b.n else a.id < b.id
		end)
	end
	self.boards[board] = { at = now, rows = rows }
	return rows
end

local function blank(week: string): any
	return { week = week, l = {}, v = {} }
end

-- Changes what a player has liked and visited (their own key, so two servers can't both count them).
-- fn returns false to leave it. True when it was written, nil when the store didn't answer.
local function note(self: any, userId: number, week: string, fn: (any) -> boolean): boolean?
	local key = `l:{userId}`
	local wrote = false
	local after: any = nil
	local function turn(old: any): any
		local rec = blank(week)
		if type(old) == "table" and old.week == week then
			rec.l = if type(old.l) == "table" then old.l else {}
			rec.v = if type(old.v) == "table" then old.v else {}
		end
		wrote = fn(rec)
		after = rec
		return if wrote then rec else nil
	end
	if self.deps.plain then
		local plain = self.deps.plain
		local ok = pcall(function()
			plain("CrewHQ_v1"):UpdateAsync(key, function(old)
				return turn(old), { userId }
			end)
		end)
		if not ok then
			return nil
		end
	else
		local rec = turn(self.mem[key])
		if rec then
			self.mem[key] = rec
		end
	end
	self.mine[userId] = after
	return wrote
end

-- ---- Visiting and liking ------------------------------------------------------------------------

-- Who's a guest in whose headquarters, every second (never waits). Returns what the card on their
-- screen needs, "<likes>|<1: liked>|<name>", once it's known.
function TopHQs.guest(self: any, userId: number, crew: any?): string?
	if not crew then
		return nil
	end
	local week = self.deps.weeks()
	local rec = self.mine[userId]
	if not rec or rec.week ~= week or not rec.v[crew.id] or not self.likes[`{week}:{crew.id}`] then
		if not self.loading[userId] then
			self.loading[userId] = true
			local function load()
				local first = note(self, userId, week, function(r)
					if r.v[crew.id] then
						return false
					end
					r.v[crew.id] = true
					return true
				end)
				if first then
					add(self, `CrewVisits_{week}`, crew.id)
				end
				local n = count(self, `CrewLikes_{week}`, crew.id)
				if n then
					self.likes[`{week}:{crew.id}`] = n
				end
			end
			if roblox then
				task.spawn(function()
					pcall(load)
					task.wait(5) -- (a store that doesn't answer isn't asked every second)
					self.loading[userId] = nil
				end)
			else
				load()
				self.loading[userId] = nil
			end
		end
		rec = self.mine[userId]
		if not rec or not self.likes[`{week}:{crew.id}`] then
			return nil
		end
	end
	return `{self.likes[`{week}:{crew.id}`]}|{if rec.l[crew.id] then 1 else 0}|{crew.name}`
end

-- A like, from a guest who's inside it. True, or nil and why not.
function TopHQs.like(self: any, userId: number, crewId: string): (boolean?, string?)
	if self.busy[userId] then
		return nil, "try again"
	end
	self.busy[userId] = true
	local week = self.deps.weeks()
	local wrote = note(self, userId, week, function(r)
		if r.l[crewId] then
			return false
		end
		r.l[crewId] = true
		return true
	end)
	local n: number? = nil
	if wrote then
		for _ = 1, 3 do
			n = add(self, `CrewLikes_{week}`, crewId)
			if n then
				break
			end
		end
		if not n then
			-- (Never counted, so they may like it again.)
			note(self, userId, week, function(r)
				r.l[crewId] = nil
				return true
			end)
		end
	end
	self.busy[userId] = nil
	if wrote == nil or (wrote and not n) then
		return nil, "try again"
	elseif not wrote then
		return nil, "hq liked"
	end
	self.likes[`{week}:{crewId}`] = n
	self.boards[`CrewLikes_{week}`] = nil
	return true, nil
end

function TopHQs.forget(self: any, userId: number)
	self.mine[userId], self.loading[userId], self.busy[userId] = nil, nil, nil
end

-- ---- The board ----------------------------------------------------------------------------------

-- A headquarters as big as this: kept for the board's places nobody's been liked into.
function TopHQs.sizedUp(self: any, crewId: string, level: number)
	if level < 1 or self.sized[crewId] == level then
		return
	end
	self.sized[crewId] = level
	if self.deps.ordered then
		local ordered = self.deps.ordered
		if not pcall(function()
			ordered("CrewHQs"):SetAsync(crewId, level)
		end) then
			self.sized[crewId] = nil
		end
	else
		self.mem.CrewHQs = self.mem.CrewHQs or {}
		self.mem.CrewHQs[crewId] = level
	end
end

-- The week's board: { rows = { { id, name, tag, emblem, color, banner, level, likes, visits, shut } },
-- champ = last week's best's id }, or nil and why not. Yields.
function TopHQs.view(self: any): (any?, string?)
	local week, last = self.deps.weeks()
	local liked = top(self, `CrewLikes_{week}`)
	if not liked then
		return nil, "try again"
	end
	local visits: { [string]: number } = {}
	for _, r in top(self, `CrewVisits_{week}`) or {} do
		visits[r.id] = r.n
	end
	local rows, seen = {}, {}
	for _, list in { liked, top(self, "CrewHQs") or {} } do
		for _, r in list do
			if #rows >= TopHQs.SHOWN then
				break
			end
			if not seen[r.id] then
				seen[r.id] = true
				-- (A crew that's closed since keeps its line in the store, never on the board.)
				local c = self.deps.crew(r.id)
				local hq = c and self.deps.hq:get(r.id)
				if c and hq and hq.level >= 1 then
					table.insert(rows, {
						id = r.id,
						name = c.name,
						tag = c.tag,
						emblem = c.emblem,
						color = c.color,
						banner = c.banner,
						level = hq.level,
						likes = if list == liked then r.n else 0,
						visits = visits[r.id] or 0,
						shut = hq.door == "crew" or nil,
					})
				end
			end
		end
	end
	local was = top(self, `CrewLikes_{last}`)
	return { rows = rows, champ = if was and was[1] then was[1].id else nil }, nil
end

-- A crew's prize for last week's board, put in its fund the first time one of its drivers looks.
function TopHQs.settle(self: any, crewId: string)
	local this, last = self.deps.weeks()
	for place, r in top(self, `CrewLikes_{last}`) or {} do
		local coins = Rules.TOP[place]
		if not coins then
			break
		end
		if r.id == crewId and self.deps.hq:bonus(crewId, "top", last, { this, last }, coins) and self.deps.won then
			self.deps.won(crewId, place, coins)
		end
	end
end

return TopHQs
